-- KillAura shared math / config library.
--
-- Pure Luau: this file intentionally uses NO Roblox APIs so the same code
-- runs inside the executor (loaded via loadstring like the other libraries)
-- and in the offline unit tests (tests/killaura_test.lua, run with luau).
--
-- Coordinate system (Roblox world space):
--   * Units: studs.
--   * Up axis: +Y.
--   * Each hitbox is an oriented box described by a position and the
--     orthonormal basis RightVector / UpVector / LookVector taken from the
--     part's CFrame. LookVector is the part's forward direction.
--
-- Build-dependent / unmeasured values live in M.Config only. A value of
-- nil means UNKNOWN / unset and is distinguishable from a real 0.

local M = {}

M.Config = {
	-- Server-accepted reach in studs. UNKNOWN: must be measured with the
	-- calibration logger (see CalibrationFile) before it can be set.
	-- nil = unmeasured; the user's AttackRange slider is used as-is.
	ServerAcceptedReach = nil,

	-- Extra studs added to the acquisition sweep so targets whose hitbox
	-- edge is in range but whose RootPart center is outside SwingRange are
	-- still considered. Covers the largest expected character half-extent.
	BroadphasePadding = 4,

	-- Latency compensation. Ping is read live from
	-- Players.LocalPlayer:GetNetworkPing() when available; this is the
	-- fallback when it is not. InterpDelay is UNCALIBRATED: Roblox
	-- interpolates replicated character positions; 0.1s is a conservative
	-- default until measured via the calibration CSV.
	LatencyFallback = 0.15,
	PredictionInterpDelay = 0.1,

	-- Maximum distance (studs) a target may be predicted to move for one
	-- attack. Prevents wild extrapolation on bogus velocity reads.
	MaxPredictStuds = 3,

	-- Hard floor (seconds) between attack volleys. The CPS slider is
	-- UNCALIBRATED against any specific game's server cooldown; this only
	-- stops a misconfigured slider from exceeding sane rates.
	MinAttackInterval = 0.02,

	-- Target priority sort key: 'Distance' | 'Health' | 'Angle'.
	Priority = 'Distance',

	-- Hysteresis: the current primary target is only replaced when the
	-- best candidate beats it by more than this margin on the active
	-- priority's score (studs for Distance, hp for Health, degrees for
	-- Angle). Prevents flicker between two similar candidates.
	HysteresisMargin = 1,

	-- Calibration logging (CSV). Written by the game script, formatted
	-- here so the format is unit-testable.
	CalibrationFile = 'newvape/killaura_cal.csv',
	CalibrationEnabled = false,
}

---------------------------------------------------------------------------
-- vec3 helpers. All math uses plain {x=,y=,z=} tables so no Roblox types
-- are required. Hot paths use scalar locals to avoid per-part allocation.
---------------------------------------------------------------------------

local function newVec(x, y, z)
	return {x = x or 0, y = y or 0, z = z or 0}
end
M.newVec = newVec

local function dot(ax, ay, az, bx, by, bz)
	return ax * bx + ay * by + az * bz
end

---------------------------------------------------------------------------
-- Hitbox (oriented box) closest-point distance.
--
-- A box is a plain table:
--   box.px,py,pz    center position (studs, world space)
--   box.rx,ry,rz    RightVector  (unit)
--   box.ux,uy,uz    UpVector     (unit)
--   box.lx,ly,lz    LookVector   (unit, forward)
--   box.hx,hy,hz    half extents (Size / 2)
--
-- M.setBox fills a caller-provided table so the per-frame loop can reuse a
-- single scratch box and allocate nothing per part.
---------------------------------------------------------------------------

function M.setBox(box, px, py, pz, rx, ry, rz, ux, uy, uz, lx, ly, lz, sx, sy, sz)
	box.px, box.py, box.pz = px, py, pz
	box.rx, box.ry, box.rz = rx, ry, rz
	box.ux, box.uy, box.uz = ux, uy, uz
	box.lx, box.ly, box.lz = lx, ly, lz
	box.hx, box.hy, box.hz = sx * 0.5, sy * 0.5, sz * 0.5
	return box
end

-- Squared distance from point (ox,oy,oz) to the closest point on box.
-- Returns two values: squared distance and the distance.
function M.closestPointDistanceSq(ox, oy, oz, box)
	-- World-space offset from box center to the point.
	local dx, dy, dz = ox - box.px, oy - box.py, oz - box.pz

	-- Box-local coordinates. Back axis = -LookVector.
	local lx = dot(dx, dy, dz, box.rx, box.ry, box.rz)
	local ly = dot(dx, dy, dz, box.ux, box.uy, box.uz)
	local lz = -dot(dx, dy, dz, box.lx, box.ly, box.lz)

	-- Clamp to the box extents -> closest point in local space.
	local cx = math.clamp(lx, -box.hx, box.hx)
	local cy = math.clamp(ly, -box.hy, box.hy)
	local cz = math.clamp(lz, -box.hz, box.hz)

	-- Closest point in world space = center + right*cx + up*cy + back*cz.
	-- back = -look, so the look term is subtracted.
	local qx = box.px + box.rx * cx + box.ux * cy - box.lx * cz - ox
	local qy = box.py + box.ry * cx + box.uy * cy - box.ly * cz - oy
	local qz = box.pz + box.rz * cx + box.uz * cy - box.lz * cz - oz

	local dsq = qx * qx + qy * qy + qz * qz
	return dsq, math.sqrt(dsq)
end

function M.closestPointDistance(ox, oy, oz, box)
	local _, d = M.closestPointDistanceSq(ox, oy, oz, box)
	return d
end

-- Minimum closest-point distance from a point to a list of boxes.
-- boxes: array of box tables (see M.setBox). Returns distance and index.
function M.hitboxDistance(ox, oy, oz, boxes)
	local best, bestIndex = math.huge, nil
	for i = 1, #boxes do
		local _, d = M.closestPointDistanceSq(ox, oy, oz, boxes[i])
		if d < best then
			best, bestIndex = d, i
		end
	end
	return best, bestIndex
end

---------------------------------------------------------------------------
-- Latency compensation.
--
-- The server evaluates hits at a later time than the client observes the
-- target, so we predict where the target will be:
--   predicted = position + velocity * (latency + interpolation delay)
-- The displacement is clamped to Config.MaxPredictStuds.
---------------------------------------------------------------------------

-- leadTime = ping + interpDelay, both in seconds; result >= 0.
function M.leadTime(ping, interpDelay)
	local t = (tonumber(ping) or 0) + (tonumber(interpDelay) or 0)
	return t > 0 and t or 0
end

-- Fills `out` ({x,y,z}) with the clamped prediction offset
-- velocity * leadTime. Returns the raw (unclamped) offset magnitude.
function M.predictOffsetInto(out, vx, vy, vz, leadTime, maxOffset)
	local dx, dy, dz = vx * leadTime, vy * leadTime, vz * leadTime
	local raw = math.sqrt(dx * dx + dy * dy + dz * dz)
	local max = tonumber(maxOffset) or 0
	if raw > max and raw > 0 then
		local s = max / raw
		dx, dy, dz = dx * s, dy * s, dz * s
	end
	out.x, out.y, out.z = dx, dy, dz
	return raw
end

function M.predictOffset(vx, vy, vz, leadTime, maxOffset)
	local out = newVec()
	local raw = M.predictOffsetInto(out, vx, vy, vz, leadTime, maxOffset)
	return out, raw
end

---------------------------------------------------------------------------
-- Fixed-timestep attack scheduler.
--
-- Replaces sleep-based "fire, then wait 1/cps" loops. The schedule is
-- absolute (nextAt), so frame-time jitter does not accumulate drift, and
-- a long stall resyncs instead of bursting.
---------------------------------------------------------------------------

function M.newScheduler()
	return {nextAt = nil, seq = 0}
end

-- Returns true when an attack volley is due at time `now` (os.clock()).
function M.schedulerDue(sched, now)
	return sched.nextAt ~= nil and now >= sched.nextAt
end

-- Call exactly once per emitted volley. `interval` is seconds between
-- volleys (1 / attacks-per-second). Returns the volley sequence number.
-- Drift correction: nextAt advances by `interval` from the previous
-- schedule; if the scheduler fell more than 4 intervals behind (stall,
-- toggle hiccup) it resyncs to now + interval instead of bursting.
function M.schedulerFire(sched, now, interval)
	sched.seq += 1
	interval = tonumber(interval) or 0
	local min = M.Config.MinAttackInterval or 0
	if interval < min then interval = min end
	if sched.nextAt == nil or sched.nextAt < now - interval * 4 then
		sched.nextAt = now + interval
	else
		sched.nextAt = sched.nextAt + interval
		if sched.nextAt <= now then
			sched.nextAt = now + interval
		end
	end
	return sched.seq
end

-- Prime the schedule without firing (call when the aura starts or when
-- the first valid target appears, so the first hit is not instant).
function M.schedulerPrime(sched, now, interval)
	local min = M.Config.MinAttackInterval or 0
	interval = math.max(tonumber(interval) or 0, min)
	sched.nextAt = now + interval
end

function M.schedulerReset(sched)
	sched.nextAt = nil
end

---------------------------------------------------------------------------
-- Target selection.
--
-- Candidates are plain tables:
--   { entity = <anything>, distance = n, health = n, angle = n (degrees),
--     score = n }
-- `score` is the active priority's sort key (lower is better).
---------------------------------------------------------------------------

function M.candidateScore(cand, priority)
	if priority == 'Health' then return cand.health end
	if priority == 'Angle' then return cand.angle end
	return cand.distance
end

-- Sort candidates best-first in place, then stamp .score.
function M.rankCandidates(cands, priority)
	for _, c in cands do
		c.score = M.candidateScore(c, priority)
	end
	table.sort(cands, function(a, b)
		if a.score == b.score then
			return a.distance < b.distance
		end
		return a.score < b.score
	end)
	return cands
end

-- Hysteresis-stabilized primary target.
-- `current` is the previously selected candidate table (or nil).
-- Returns the candidate table to use as primary this frame.
function M.selectPrimary(cands, current, margin)
	if #cands == 0 then return nil end
	local best = cands[1]
	if not current then return best end
	if best.entity == current.entity then return best end
	-- Current target still present? Only switch if the challenger is
	-- better by more than the hysteresis margin.
	for _, c in cands do
		if c.entity == current.entity then
			if best.score < c.score - (margin or 0) then
				return best
			end
			return c
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Calibration CSV.
--
-- One row per attack per target. Health is logged at attack time; the
-- offline analyzer detects hit rate vs. distance by watching for health
-- drops between consecutive rows for the same target.
---------------------------------------------------------------------------

M.CalibrationHeader = 'time,seq,userId,name,distStuds,predOffsetStuds,targetSpeed,pingMs,hp\n'

-- Pure formatter: returns one CSV line (no trailing newline handling
-- beyond the single \n). Numbers are formatted with %.4f / %d.
function M.formatCalibrationRow(row)
	return string.format('%.3f,%d,%s,%s,%.4f,%.4f,%.4f,%d,%.1f\n',
		row.time or 0,
		row.seq or 0,
		tostring(row.userId or ''),
		-- CSV-escape commas/quotes in names.
		('"' .. tostring(row.name or ''):gsub('"', '""') .. '"'),
		row.dist or 0,
		row.predOffset or 0,
		row.speed or 0,
		math.floor((row.ping or 0) * 1000 + 0.5),
		row.hp or 0)
end

---------------------------------------------------------------------------
-- Validation helpers (ground rule 4): reject implausible reads before use.
---------------------------------------------------------------------------

-- True when v is a finite number inside [min, max] (defaults: any finite).
function M.plausible(v, min, max)
	if type(v) ~= 'number' or v ~= v or v == math.huge or v == -math.huge then
		return false
	end
	if min and v < min then return false end
	if max and v > max then return false end
	return true
end

-- Sanity bounds for world positions: Roblox places are nowhere near
-- 1e6 studs from origin; reject NaN/huge coordinates.
function M.plausiblePosition(x, y, z, bound)
	bound = bound or 100000
	return M.plausible(x, -bound, bound)
		and M.plausible(y, -bound, bound)
		and M.plausible(z, -bound, bound)
end

return M
