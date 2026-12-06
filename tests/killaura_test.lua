-- Offline unit tests for libraries/killaura.lua.
-- Run:  luau tests/killaura_test.lua   (from the repo root)
-- No Roblox APIs are used; everything runs on plain Luau.

local ka = require("../libraries/killaura")

local passed, failed = 0, 0
local function check(name, cond)
	if cond then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. name)
	end
end
local function near(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-6)
end

---------------------------------------------------------------------------
-- Hitbox closest-point distance
---------------------------------------------------------------------------

-- Axis-aligned box helper: identity rotation, given center/size.
local function aabox(px, py, pz, sx, sy, sz)
	return ka.setBox({}, px, py, pz,
		1, 0, 0,   -- right  (+X)
		0, 1, 0,   -- up     (+Y)
		0, 0, 1,   -- look   (+Z forward)
		sx, sy, sz)
end

-- Point 5 studs away on +X from a 2x2x2 box centered at origin:
-- surface at x=1, so distance = 4.
local b1 = aabox(0, 0, 0, 2, 2, 2)
check("axis box +X distance", near(ka.closestPointDistance(5, 0, 0, b1), 4))
check("axis box inside = 0", near(ka.closestPointDistance(0.5, 0, 0, b1), 0))
check("axis box corner", near(ka.closestPointDistance(4, 4, 0, b1), math.sqrt(18)))
check("axis box -Z face", near(ka.closestPointDistance(0, 0, -3, b1), 2))

-- Rotated box: a 4x1x1 beam whose long axis is world +X is made by
-- rotating a Z-long box 90 deg about Y. Instead of hand-computing a
-- rotation, verify the math invariant: distance to a rotated box equals
-- distance to the same box in its local frame. Build a box whose
-- RightVector is world +Z (i.e. rotated -90 about Y):
--   right = (0,0,-1)? Use look=(1,0,0) forward, up=(0,1,0), right=up x back.
-- Simpler: right=(0,0,1), up=(0,1,0), look=(-1,0,0) is a valid frame
-- (right x up = look? check: right=(0,0,1), up=(0,1,0) -> right x up =
-- (0*0-1*1, 1*0-0*0, 0*1-0*0)=(-1,0,0)=look. Consistent.)
local rb = ka.setBox({}, 0, 0, 0,
	0, 0, 1,    -- right = +Z
	0, 1, 0,    -- up    = +Y
	-1, 0, 0,   -- look  = -X
	2, 2, 10)   -- long axis along local Z => world -X/+X? local z maps to -look=+X
-- The box's long axis (local Z, half=5) maps to world +X (since back=-look=+X).
-- Point at (8,0,0): closest point on surface x=5 -> distance 3.
check("rotated box long axis", near(ka.closestPointDistance(8, 0, 0, rb), 3))
-- Point at (0,0,8): local z of that offset = dot(d, back=(1,0,0)) = 0;
-- local x = dot(d,right=(0,0,1)) = 8 -> clamped to hx=1; world offset of
-- closest point: right*1 = (0,0,1) -> closest (0,0,1); distance |8-1|=7.
check("rotated box thin axis", near(ka.closestPointDistance(0, 0, 8, rb), 7))

-- hitboxDistance picks the min over multiple boxes.
local boxes = {aabox(0, 0, 0, 2, 2, 2), aabox(10, 0, 0, 2, 2, 2)}
local hd, hi = ka.hitboxDistance(8, 0, 0, boxes)
check("hitboxDistance min", near(hd, 1) and hi == 2)

---------------------------------------------------------------------------
-- Latency compensation
---------------------------------------------------------------------------

check("leadTime adds", near(ka.leadTime(0.1, 0.1), 0.2))
check("leadTime clamps negative", ka.leadTime(-0.5, -0.5) == 0)
check("leadTime nil-safe", ka.leadTime(nil, nil) == 0)

local off, raw = ka.predictOffset(10, 0, 0, 0.2, 3)
check("predict basic", near(off.x, 2) and near(off.y, 0) and near(off.z, 0))
check("predict raw unclamped", near(raw, 2))
local off2, raw2 = ka.predictOffset(100, 0, 0, 0.2, 3)
check("predict clamps", near(off2.x, 3) and near(raw2, 20))
local off3 = ka.predictOffset(0, 0, 0, 0.2, 3)
check("predict zero vel", off3.x == 0 and off3.y == 0 and off3.z == 0)

-- predictOffsetInto reuses the table (no alloc contract).
local scratch = ka.newVec()
ka.predictOffsetInto(scratch, 4, 0, 0, 0.5, 3)
check("predictInto", near(scratch.x, 2))

---------------------------------------------------------------------------
-- Scheduler
---------------------------------------------------------------------------

local s = ka.newScheduler()
check("scheduler not due initially", not ka.schedulerDue(s, 0))
ka.schedulerPrime(s, 0, 0.1)
check("scheduler primed not due", not ka.schedulerDue(s, 0.05))
check("scheduler due at time", ka.schedulerDue(s, 0.1))
local seq = ka.schedulerFire(s, 0.1, 0.1)
check("scheduler seq", seq == 1)
-- nextAt should be ~0.2; firing again at 0.15 must NOT be due.
check("scheduler no early fire", not ka.schedulerDue(s, 0.15))
check("scheduler on time", ka.schedulerDue(s, 0.2))
-- Drift: at t=1.0 (8 intervals late) it resyncs instead of bursting.
ka.schedulerFire(s, 1.0, 0.1)
check("scheduler resync", near(s.nextAt, 1.1, 1e-6))
-- Min interval clamp: CPS=1000 -> interval 0.001 clamped to 0.02.
ka.schedulerPrime(s, 0, 0.001)
ka.schedulerFire(s, 0.02, 0.001)
check("scheduler min interval", near(s.nextAt - 0.02, 0.02, 1e-6))
ka.schedulerReset(s)
check("scheduler reset", s.nextAt == nil)

---------------------------------------------------------------------------
-- Selection / hysteresis
---------------------------------------------------------------------------

local function cand(name, dist, hp, ang)
	return {entity = name, distance = dist, health = hp, angle = ang}
end

local list = {cand('a', 5, 100, 10), cand('b', 3, 50, 80), cand('c', 8, 20, 5)}
ka.rankCandidates(list, 'Distance')
check("rank distance", list[1].entity == 'b' and near(list[1].score, 3))
ka.rankCandidates(list, 'Health')
check("rank health", list[1].entity == 'c' and near(list[1].score, 20))
ka.rankCandidates(list, 'Angle')
check("rank angle", list[1].entity == 'c' and near(list[1].score, 5))

-- Hysteresis: current 'a' at dist 5; challenger 'b' at 4.5 (margin 1)
-- must NOT steal; at 3.5 it must.
local cur = cand('a', 5, 100, 10)
local function frame(bestDist)
	local cs = {cand('a', 5, 100, 10), cand('b', bestDist, 50, 80)}
	ka.rankCandidates(cs, 'Distance')
	return ka.selectPrimary(cs, cur, 1)
end
check("hysteresis holds", frame(4.5).entity == 'a')
check("hysteresis switches", frame(3.5).entity == 'b')
check("hysteresis no current", ka.selectPrimary({cand('x', 1, 1, 1)}, nil, 1).entity == 'x')
check("hysteresis empty", ka.selectPrimary({}, cur, 1) == nil)
-- Current target gone -> immediate switch.
local cs2 = {cand('b', 9, 50, 80)}
ka.rankCandidates(cs2, 'Distance')
check("hysteresis target lost", ka.selectPrimary(cs2, cur, 1).entity == 'b')

---------------------------------------------------------------------------
-- Calibration CSV
---------------------------------------------------------------------------

local row = ka.formatCalibrationRow({
	time = 123.4567, seq = 42, userId = 12345, name = 'some,name"x',
	dist = 7.25, predOffset = 0.5, speed = 16.0, ping = 0.087, hp = 100
})
check("csv header exists", type(ka.CalibrationHeader) == 'string' and ka.CalibrationHeader:find('distStuds') ~= nil)
check("csv row format", row == '123.457,42,12345,"some,name""x",7.2500,0.5000,16.0000,87,100.0\n')

---------------------------------------------------------------------------
-- Validation helpers
---------------------------------------------------------------------------

check("plausible number", ka.plausible(5) and not ka.plausible(0/0))
check("plausible bounds", ka.plausible(5, 1, 10) and not ka.plausible(50, 1, 10))
check("plausible inf", not ka.plausible(math.huge) and not ka.plausible(-math.huge))
check("plausible pos", ka.plausiblePosition(1, 2, 3) and not ka.plausiblePosition(0/0, 0, 0))
check("plausible pos bound", not ka.plausiblePosition(2e5, 0, 0))

---------------------------------------------------------------------------

print(string.format("killaura tests: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("test failures", 0)
end
