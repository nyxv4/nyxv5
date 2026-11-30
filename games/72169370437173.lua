if shared.vape then shared.vape.Place = 72169370437173 end
local run = function(func)
	local success, result = xpcall(func, debug and debug.traceback or tostring)
	if not success then
		warn('[NYX] Skipped a Tribes module during startup: '..tostring(result))
	end
	return success
end
local cloneref = cloneref or function(obj)
	return obj
end
local vapeEvents = setmetatable({}, {
	__index = function(self, index)
		self[index] = Instance.new('BindableEvent')
		return self[index]
	end
})

local playersService = cloneref(game:GetService('Players'))
local inputService = cloneref(game:GetService('UserInputService'))
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local collectionService = cloneref(game:GetService('CollectionService'))
local textChatService = cloneref(game:GetService('TextChatService'))
local runService = shared.vape.Libraries.profiler and shared.vape.Libraries.profiler.RunService or cloneref(game:GetService('RunService'))
local task = shared.vape.Libraries.profiler and shared.vape.Libraries.profiler.Task or task

local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer

local vape = shared.vape
local entitylib = vape.Libraries.entity
local targetinfo = vape.Libraries.targetinfo
local sessioninfo = vape.Libraries.sessioninfo
local whitelist = vape.Libraries.whitelist

local tribes = {}
local store = {}

local function notif(...)
	return vape:CreateNotification(...)
end

local function isFriend(plr, recolor)
	if vape.Categories.Friends.Options['Use friends'].Enabled then
		local friend = table.find(vape.Categories.Friends.ListEnabled, plr.Name) and true
		if recolor then
			friend = friend and vape.Categories.Friends.Options['Recolor visuals'].Enabled
		end
		return friend
	end
	return nil
end

local function isTarget(plr)
	return table.find(vape.Categories.Targets.ListEnabled, plr.Name) and true
end

local function matchOf(model)
	local id = model and model:GetAttribute('MatchId')
	return type(id) == 'string' and id or ''
end
local function isEnemy(model, npc)
	local mine = lplr.Character
	if not (model and mine and model ~= mine) then return false end
	local match = matchOf(mine)
	if match == '' then
		return npc == true and matchOf(model) == ''
	end
	if matchOf(model) ~= match then return false end
	local a, b = mine:GetAttribute('Team'), model:GetAttribute('Team')
	return a ~= nil and b ~= nil and a ~= b
end

local function inMatch()
	return matchOf(lplr.Character) ~= ''
end
local function canAct()
	if tribes.Util then
		local ok, res = pcall(tribes.Util.CanAct)
		if ok then return res end
	end
	return entitylib.isAlive
end

run(function()
	entitylib.targetCheck = function(ent)
		if ent.TeamCheck then
			return ent:TeamCheck()
		end
		if ent.NPC then
			return isEnemy(ent.Character, true)
		end
		if isFriend(ent.Player) then return false end
		if not select(2, whitelist:get(ent.Player)) then return false end
		return isEnemy(ent.Character)
	end

	entitylib.getUpdateConnections = function(ent)
		local hum = ent.Humanoid
		return {
			hum:GetPropertyChangedSignal('Health'),
			hum:GetPropertyChangedSignal('MaxHealth'),
			{
				Connect = function()
					if ent.Player then
						ent.Friend = isFriend(ent.Player) or nil
						ent.Target = isTarget(ent.Player) or nil
					end
					return ent.Character.AttributeChanged:Connect(function(key)
						if key == 'Team' or key == 'MatchId' then
							ent.Targetable = entitylib.targetCheck(ent)
						end
					end)
				end
			}
		}
	end

	local function retarget()
		for _, ent in entitylib.List do
			ent.Targetable = entitylib.targetCheck(ent)
		end
	end

	local function addBot(model)
		if not model:IsA('Model') or playersService:GetPlayerFromCharacter(model) then return end
		entitylib.addEntity(model, nil)
	end

	local oldstart = entitylib.start
	entitylib.start = function()
		oldstart()
		if not entitylib.Running then return end
		for _, tag in {'Bot', 'TrainingDummy', 'Combatant'} do
			for _, model in collectionService:GetTagged(tag) do
				addBot(model)
			end
			table.insert(entitylib.Connections, collectionService:GetInstanceAddedSignal(tag):Connect(addBot))
			table.insert(entitylib.Connections, collectionService:GetInstanceRemovedSignal(tag):Connect(function(model)
				if not playersService:GetPlayerFromCharacter(model) then
					entitylib.removeEntity(model)
				end
			end))
		end
		local function watchLocal(char)
			table.insert(entitylib.Connections, char.AttributeChanged:Connect(function(key)
				if key == 'Team' or key == 'MatchId' then
					retarget()
				end
			end))
		end
		if lplr.Character then
			watchLocal(lplr.Character)
		end
		table.insert(entitylib.Connections, lplr.CharacterAdded:Connect(function(char)
			watchLocal(char)
			task.defer(retarget)
		end))
	end
end)
entitylib.start()

run(function()
	local ps = lplr:WaitForChild('PlayerScripts', 15)
	local combat = ps and ps:WaitForChild('Combat', 15)
	local sharedFolder = replicatedStorage:WaitForChild('Shared', 15)
	local handlers = combat and combat:FindFirstChild('Handlers')
	local ui = ps and ps:FindFirstChild('UI')
	local wanted = {
		Controller = combat and combat:WaitForChild('Controller', 15),
		Util = combat and combat:FindFirstChild('Util'),
		Combat = sharedFolder and sharedFolder:FindFirstChild('Combat'),
		Weapons = sharedFolder and sharedFolder:FindFirstChild('Weapons'),
		Economy = ui and ui:FindFirstChild('Economy'),
		Effects = combat and combat:FindFirstChild('Effects'),
		Hud = combat and combat:FindFirstChild('Hud'),
		Poses = combat and combat:FindFirstChild('Poses'),
		Melee = handlers and handlers:FindFirstChild('Melee'),
		Bow = handlers and handlers:FindFirstChild('Bow'),
		Throw = handlers and handlers:FindFirstChild('Throw'),
		Gun = handlers and handlers:FindFirstChild('Gun'),
		Net = sharedFolder and sharedFolder:FindFirstChild('Net'),
		Simulation = sharedFolder and sharedFolder:FindFirstChild('Simulation'),
		Camera = sharedFolder and sharedFolder:FindFirstChild('Camera'),
		UIState = ui and ui:FindFirstChild('State'),
		UIRemotes = ui and ui:FindFirstChild('Remotes')
	}
	local deadline = tick() + 20
	repeat
		local loaded = {}
		for _, module in getloadedmodules and getloadedmodules() or {} do
			loaded[module] = true
		end
		local missing = false
		local core = {Controller = true, Util = true, Combat = true, Weapons = true, Economy = true}
		for name, module in wanted do
			if not tribes[name] then
				if module and (not getloadedmodules or loaded[module]) then
					local ok, res = pcall(require, module)
					if ok then
						tribes[name] = res
					end
				elseif core[name] then
					missing = true
				end
			end
		end
		if not missing then break end
		task.wait(0.5)
	until tick() > deadline

	if tribes.Controller then
		for i = 1, 6 do
			local ok, value = pcall(debug.getupvalue, tribes.Controller.State, i)
			if ok and type(value) == 'table' and rawget(value, 'speed') and rawget(value, 'pressed') then
				tribes.State = value
				break
			end
		end
	end
end)

run(function()
	local kills = sessioninfo:AddItem('Kills')
	local deaths = sessioninfo:AddItem('Deaths')
	local games = sessioninfo:AddItem('Games')
	local wins = sessioninfo:AddItem('Wins')
	local myId = 'p'..lplr.UserId

	local remotes = replicatedStorage:WaitForChild('Remotes', 15)
	for _, name in {'CombatFX', 'CombatFXU'} do
		local fx = remotes and remotes:FindFirstChild(name)
		if fx then
			vape:Clean(fx.OnClientEvent:Connect(function(kind, data)
				if kind ~= 'Projectile' or type(data) ~= 'table' then return end
				if typeof(data.origin) ~= 'Vector3' or typeof(data.velocity) ~= 'Vector3' then return end
				local shooter = data.shooter
				if typeof(shooter) == 'Instance' and shooter:IsA('Player') then
					shooter = shooter.Character
				end
				if typeof(shooter) ~= 'Instance' or shooter == lplr.Character then return end
				vapeEvents.EnemyShot:Fire(shooter, data.origin, data.velocity, tonumber(data.gravity) or 0, data.key)
			end))
		end
	end

	local event = remotes and remotes:WaitForChild('MatchEvent', 15)
	if not event then return end
	vape:Clean(event.OnClientEvent:Connect(function(name, data)
		if type(data) ~= 'table' then data = {} end
		if name == 'MatchStart' then
			games:Increment()
		elseif name == 'MatchEnd' then
			local you = type(data.you) == 'table' and data.you or {}
			local won
			if you.won ~= nil then
				won = you.won == true
			else
				won = data.winnerTeam ~= nil and data.winnerTeam == (lplr.Character and lplr.Character:GetAttribute('Team') or lplr:GetAttribute('Team'))
			end
			if won then
				wins:Increment()
			end
			vapeEvents.MatchEnded:Fire(won, data)
		elseif name == 'Elimination' then
			if data.killerId == myId and data.victimId ~= myId then
				kills:Increment()
			elseif data.victimId == myId then
				deaths:Increment()
			end
			vapeEvents.Elimination:Fire(data)
		end
	end))
end)

run(function()
	store.KIND = {
		Fists = 'Melee', Sword = 'Melee', Axe = 'Melee', Spear = 'Melee', Dagger = 'Melee', Club = 'Melee',
		Shield = 'Melee', Gauntlets = 'Melee', Scythe = 'Melee', Katana = 'Melee', Hatchets = 'Melee',
		Bow = 'Bow', Crossbow = 'Gun', Musket = 'Gun', Pistol = 'Gun', Blunderbuss = 'Gun',
		Knives = 'Throw', Javelin = 'Throw', Sling = 'Throw', Bomb = 'Throw',
		Herbs = 'Use', Trap = 'Use', Horn = 'Use'
	}

	function store.handler()
		local state = tribes.State
		if not (state and state.handler and type(state.handler.tuning) == 'table') then return nil end
		return state.handler, store.KIND[state.kind] or 'Melee', state.kind
	end

	function store.tools()
		local list = {}
		for _, holder in {lplr.Character, lplr:FindFirstChildOfClass('Backpack')} do
			for _, tool in holder and holder:GetChildren() or {} do
				local id = tool:IsA('Tool') and tool:GetAttribute('WeaponId')
				if type(id) == 'string' then
					local ok, kind = pcall(tribes.Combat.Kind, id)
					kind = ok and kind or nil
					table.insert(list, {Tool = tool, Id = id, Kind = kind, Class = store.KIND[kind] or 'Melee', Held = holder == lplr.Character})
				end
			end
		end
		return list
	end

	function store.heldClass(model)
		local tool = model and model:FindFirstChildOfClass('Tool')
		local id = tool and tool:GetAttribute('WeaponId')
		if type(id) ~= 'string' then return nil end
		local ok, kind = pcall(tribes.Combat.Kind, id)
		return ok and store.KIND[kind] or nil
	end

	local params, paramsAt = nil, 0
	function store.worldParams()
		if not params or tick() - paramsAt > 0.5 then
			paramsAt = tick()
			local ok, res = pcall(function()
				return tribes.Util.WorldParams(tribes.Util.Targets())
			end)
			params = ok and res or RaycastParams.new()
		end
		return params
	end

	function store.equip(tool)
		if not (tribes.Controller and tool) then return false end
		local ok, res = pcall(tribes.Controller.Equip, tool)
		return ok and res
	end

	local history = setmetatable({}, {__mode = 'k'})
	local sampled = 0
	vape:Clean(runService.Heartbeat:Connect(function()
		local now = tick()
		if now - sampled < 0.1 then return end
		sampled = now
		for _, ent in entitylib.List do
			local h = history[ent]
			if not h then
				h = {}
				history[ent] = h
			end
			h.Old, h.OldAt = h.Pos, h.At
			h.Pos, h.At = ent.RootPart.Position, now
		end
	end))

	function store.velocityOf(ent)
		local h = history[ent]
		if not (h and h.Old) or h.At - h.OldAt <= 0 then return Vector3.zero end
		return (h.Pos - h.Old) / (h.At - h.OldAt)
	end

	function store.solve(origin, speed, gravity, pos, vel)
		local lead = lplr:GetNetworkPing() + 0.05
		local t = (pos - origin).Magnitude / speed
		local dir
		for _ = 1, 4 do
			local delta = pos + vel * (t + lead) - origin
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local x, y = flat.Magnitude, delta.Y
			if gravity <= 0.01 or x < 0.5 then
				dir = delta.Unit
				t = delta.Magnitude / speed
			else
				local v2 = speed * speed
				local disc = v2 * v2 - gravity * (gravity * x * x + 2 * y * v2)
				if disc < 0 then return nil end
				local angle = math.atan((v2 - math.sqrt(disc)) / (gravity * x))
				dir = flat.Unit * math.cos(angle) + Vector3.yAxis * math.sin(angle)
				t = x / (speed * math.cos(angle))
			end
		end
		return dir, t
	end

	function store.ballistics(handler, class)
		local tuning = handler.tuning
		local started = class == 'Throw' and handler.start or handler.drawStart
		local charge = started and math.clamp((os.clock() - started) / (tuning.drawTime or (class == 'Throw' and 0.5 or 1)), 0, 1) or 1
		local speed
		if class == 'Bow' or (class == 'Throw' and handler.winds) then
			speed = select(2, tribes.Combat.DrawnShot(tuning, charge))
		else
			speed = tribes.Combat.ShotSpeed(tuning)
		end
		return speed, math.abs(tuning.gravity or (class == 'Gun' and 0 or 60))
	end

	local LIFT = {Bomb = 0.16, Sling = 0.05, Javelin = 0.04}
	function store.aimAt(origin, ent)
		local handler, class = store.handler()
		if not (handler and ent and (class == 'Bow' or class == 'Gun' or class == 'Throw')) then return nil end
		local speed, gravity = store.ballistics(handler, class)
		if not speed or speed <= 0 then return nil end
		local dir = store.solve(origin, speed, gravity, ent.RootPart.Position, store.velocityOf(ent))
		if dir and class == 'Throw' then
			dir = (dir - Vector3.new(0, LIFT[handler.kind] or 0.01, 0)).Unit
		end
		return dir
	end

	if tribes.Util and type(tribes.Util.AimDirection) == 'function' then
		local old = tribes.Util.AimDirection
		local wrapper
		wrapper = function(origin, ...)
			local ent = store.forcedTarget
			if not ent and store.aimPicker then
				local ok, picked = pcall(store.aimPicker, origin)
				ent = ok and picked or nil
			end
			if ent and typeof(origin) == 'Vector3' then
				local ok, dir = pcall(store.aimAt, origin, ent)
				if ok and dir then
					targetinfo.Targets[ent] = tick() + 1
					return dir
				end
			end
			return old(origin, ...)
		end
		tribes.Util.AimDirection = wrapper
		vape:Clean(function()
			if tribes.Util.AimDirection == wrapper then
				tribes.Util.AimDirection = old
			end
		end)
	end

	function store.press(handler, down, ent)
		store.forcedTarget = ent
		local ok, err = pcall(handler.Input, handler, 'Primary', down)
		store.forcedTarget = nil
		return ok, err
	end
end)

run(function()
	local OWNERS = {AutoWin = 3, AntiHit = 1}
	local goals = {}
	store.pulls = 0

	function store.move(owner, position)
		goals[owner] = {Pos = position, At = tick()}
	end

	function store.lift(owner, y)
		goals[owner] = {Y = y, At = tick()}
	end

	function store.release(owner)
		goals[owner] = nil
	end

	function store.mover()
		local best, rank = nil, 0
		local now = tick()
		for owner, goal in goals do
			if now - goal.At < 0.15 and (OWNERS[owner] or 0) > rank then
				best, rank = owner, OWNERS[owner] or 0
			end
		end
		return best
	end

	function store.outranked(owner)
		local top = store.mover()
		return top ~= nil and top ~= owner
	end

	local restore
	vape:Clean(runService.PostSimulation:Connect(function()
		local owner = store.mover()
		store.moving = owner
		restore = nil
		if not (owner and entitylib.isAlive) then return end
		local root, goal = entitylib.character.RootPart, goals[owner]
		if goal.Pos then
			root.CFrame = CFrame.new(goal.Pos) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
		else
			restore = root.CFrame
			root.CFrame = restore + Vector3.new(0, goal.Y - restore.Y, 0)
		end
	end))
	runService:BindToRenderStep('AetherTribesHitbox', Enum.RenderPriority.First.Value, function()
		if restore and entitylib.isAlive then
			entitylib.character.RootPart.CFrame = restore
		end
		restore = nil
	end)
	vape:Clean(function()
		runService:UnbindFromRenderStep('AetherTribesHitbox')
	end)

	function store.body()
		return restore and restore.Position or entitylib.character.RootPart.Position
	end

	function store.hitbox()
		local root = entitylib.character.RootPart
		local owner = store.mover()
		local goal = owner and goals[owner]
		if goal and goal.Y then
			return Vector3.new(root.Position.X, goal.Y, root.Position.Z)
		end
		return root.Position
	end

	local function watch(ent)
		local root = ent.RootPart
		vape:Clean(root:GetAttributeChangedSignal('STp'):Connect(function()
			store.pulls += 1
			store.pulledAt = tick()
			vapeEvents.Pulled:Fire(store.moving)
		end))
	end
	vape:Clean(entitylib.Events.LocalAdded:Connect(watch))
	if entitylib.isAlive then
		watch(entitylib.character)
	end
end)
local gameapi = {Options = {}, Shot = {charge = 0, at = 0}}
run(function()
	local combat, util, controller = tribes.Combat, tribes.Util, tribes.Controller
	local options = gameapi.Options
	local patches = {}

	function gameapi.Patch(tab, key, factory)
		if type(tab) ~= 'table' or type(tab[key]) ~= 'function' then return false end
		local old = tab[key]
		local replacement = factory(old)
		local ok = pcall(function()
			tab[key] = replacement
		end)
		if not ok or tab[key] ~= replacement then return false end
		table.insert(patches, {Table = tab, Key = key, Old = old, New = replacement})
		return true
	end
	vape:Clean(function()
		if gameapi.ReleasePrimary then
			gameapi.ReleasePrimary()
		end
		for i = #patches, 1, -1 do
			local patch = patches[i]
			pcall(function()
				if patch.Table[patch.Key] == patch.New then
					patch.Table[patch.Key] = patch.Old
				end
			end)
		end
		table.clear(patches)
	end)

	function gameapi.Tool()
		if not (controller and combat) then return end
		local char = lplr.Character
		local tool = char and char:FindFirstChildOfClass('Tool')
		local ok, state = pcall(controller.State)
		if not ok or type(state) ~= 'table' or state.equipPending then return end
		if tool and state.tool ~= tool.Name then return end
		local id = tool and tool:GetAttribute('WeaponId') or combat.FISTS_ID
		if type(id) ~= 'string' then return end
		local def = tribes.Weapons and tribes.Weapons.Get(id)
		local kind = def and def.kind or (not tool and 'Fists')
		if kind ~= state.kind then return end
		return tool, id, kind, combat.Tuning(id), state
	end

	function gameapi.Valid(model, targets)
		if typeof(model) ~= 'Instance' or not model:IsA('Model') then return false end
		if model == lplr.Character or not model:IsDescendantOf(workspace) then return false end
		local player = playersService:GetPlayerFromCharacter(model)
		if targets then
			if player and not targets.Players.Enabled then return false end
			if not player and not targets.NPCs.Enabled then return false end
		end
		if player and (isFriend(player) or not select(2, whitelist:get(player))) then return false end
		local humanoid = model:FindFirstChildOfClass('Humanoid')
		return humanoid ~= nil and humanoid.Health > 0 and util.CanPredictHit(model)
	end

	function gameapi.Enemy(model, targets)
		return gameapi.Valid(model, targets) and not util.IsTeammate(model)
	end

	function gameapi.Cursor()
		local camera = workspace.CurrentCamera
		if not camera then return Vector2.zero end
		return inputService.TouchEnabled and camera.ViewportSize * 0.5 or inputService:GetMouseLocation()
	end

	function gameapi.Clear(origin, point, model)
		if combat.SmokeBlocks and combat.SmokeBlocks(origin, point) then return false end
		local hit = workspace:Raycast(origin, point - origin, store.worldParams())
		return hit == nil or hit.Instance:IsDescendantOf(model)
	end

	local history = setmetatable({}, {__mode = 'k'})
	function gameapi.TargetVelocity(model, root)
		local now = os.clock()
		local raw = root.AssemblyLinearVelocity
		local record = history[model]
		if not record then
			history[model] = {Position = root.Position, Velocity = raw, Time = now}
			return raw
		end
		local dt = now - record.Time
		if dt < 0.035 then return record.Velocity end
		local displacement = root.Position - record.Position
		if displacement.Magnitude > 15 or dt > 0.4 then
			record.Velocity = raw
		else
			local measured = displacement / math.max(dt, 0.001)
			local candidate = measured.Magnitude < 90 and raw:Lerp(measured, 0.3) or raw
			local response = (candidate - record.Velocity).Magnitude > 12 and 0.85 or 0.6
			record.Velocity = record.Velocity:Lerp(candidate, response)
		end
		record.Position, record.Time = root.Position, now
		return record.Velocity
	end

	function gameapi.TrajectoryClear(origin, velocity, gravity, flight)
		local ballistics = combat.Ballistics
		if not ballistics then return true end
		local params = store.worldParams()
		local projectile = ballistics.new(origin, velocity, gravity)
		local elapsed = 0
		while elapsed < flight - 0.025 do
			local dt = math.min(0.06, flight - elapsed - 0.025)
			if dt <= 0 then break end
			local position, displacement = ballistics.Advance(projectile, dt)
			if ballistics.Cast(position, displacement, 0, params) then return false end
			elapsed += dt
		end
		return true
	end

	local FALL_GRAVITY_SCALE = 1.3
	function gameapi.Aim(origin, target, speed, gravity, checkWalls)
		if typeof(origin) ~= 'Vector3' or not (target and target:IsA('BasePart')) then return nil end
		if type(speed) ~= 'number' or speed <= 0 then return nil end
		gravity = tonumber(gravity) or 0
		local model = target:FindFirstAncestorOfClass('Model')
		local root = model and model:FindFirstChild('HumanoidRootPart')
		local humanoid = model and model:FindFirstChildOfClass('Humanoid')
		local velocity = root and gameapi.TargetVelocity(model, root) or target.AssemblyLinearVelocity
		local airborne = (humanoid and humanoid.FloorMaterial == Enum.Material.Air) or math.abs(velocity.Y) > 1
		local latency = math.clamp(lplr:GetNetworkPing() * 0.65, 0, 0.09)
		local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
		if horizontal.Magnitude > 85 then
			horizontal = horizontal.Unit * 85
		end
		local groundHeight
		if airborne and root and humanoid then
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -24, 0), store.worldParams())
			if hit and root.Position.Y - hit.Position.Y < 16 then
				groundHeight = hit.Position.Y + humanoid.HipHeight + root.Size.Y * 0.5 + (target.Position.Y - root.Position.Y)
			end
		end
		local speedSquared = speed * speed
		local lifetime = math.min(combat.Ballistics and combat.Ballistics.MAX_LIFETIME or 5, 5)

		local function evaluate(t)
			local ahead = t + latency
			local displacement = horizontal * ahead
			local point = target.Position + displacement
			if airborne then
				local rise = workspace.Gravity
				local fall = rise * FALL_GRAVITY_SCALE
				local vy = velocity.Y
				local vertical
				if vy > 0 then
					local apex = vy / rise
					if ahead <= apex then
						vertical = vy * ahead - rise * ahead * ahead * 0.5
					else
						local down = ahead - apex
						vertical = vy * apex - rise * apex * apex * 0.5 - fall * down * down * 0.5
					end
				else
					vertical = vy * ahead - fall * ahead * ahead * 0.5
				end
				local predictedY = target.Position.Y + vertical
				if groundHeight and displacement.Magnitude < 10 then
					predictedY = math.max(predictedY, groundHeight)
				end
				point = Vector3.new(point.X, predictedY, point.Z)
			end
			local offset = point - origin + Vector3.new(0, gravity * t * t * 0.5, 0)
			return offset:Dot(offset) - speedSquared * t * t, offset
		end

		local previous = 0
		for t = 0.025, lifetime, 0.025 do
			if evaluate(t) <= 0 then
				local low, high = previous, t
				for _ = 1, 24 do
					local middle = (low + high) * 0.5
					if evaluate(middle) > 0 then
						low = middle
					else
						high = middle
					end
				end
				local flight = (low + high) * 0.5
				local _, vector = evaluate(flight)
				if vector.Magnitude < 0.001 then return nil end
				local direction = vector.Unit
				if checkWalls and not gameapi.TrajectoryClear(origin, direction * speed, gravity, flight) then
					return nil
				end
				return direction, flight
			end
			previous = t
		end
		return nil
	end

	function gameapi.ShotSpeed(tool, kind, tuning)
		if not tuning then return nil end
		if combat.IsDrawn(kind) then
			local snap = gameapi.Shot
			local charge = snap.tool == tool and os.clock() - snap.at < 0.35 and snap.charge or nil
			if type(charge) == 'number' then
				local ok, _, speed = pcall(combat.DrawnShot, tuning, charge)
				if ok then return speed end
			end
			return nil
		end
		local ok, speed = pcall(combat.ShotSpeed, tuning)
		return ok and speed or nil
	end

	function gameapi.ShotProfile(tool, kind, tuning, speed)
		if not tuning or not kind then return nil end
		speed = tonumber(speed) or gameapi.ShotSpeed(tool, kind, tuning) or tonumber(tuning.speedMax) or tonumber(tuning.speed)
		if not speed or speed <= 0 then return nil end
		local gravity = tonumber(tuning.gravity)
		if gravity == nil then
			gravity = (combat.IsDrawn(kind) or kind == 'Javelin' or kind == 'Knives' or kind == 'Sling' or kind == 'Bomb') and 60 or 0
		end
		return {speed = speed, gravity = gravity}
	end

	function gameapi.Dispatch(action, pressed)
		local ok, state = pcall(controller.State)
		if not ok or type(state) ~= 'table' or state.equipPending or not util.CanAct() then return false end
		if pressed and util.IsMouseUnlocked() then return false end
		return pcall(controller.Dispatch, action, pressed)
	end

	local primaryOwner
	function gameapi.Primary(owner, pressed)
		if pressed then
			if primaryOwner == owner then return true end
			if primaryOwner ~= nil then return false end
			if inputService:GetFocusedTextBox() or lplr:GetAttribute('MenuOpen') == true then return false end
			if not gameapi.Dispatch('Primary', true) then return false end
			primaryOwner = owner
			return true
		end
		if primaryOwner ~= owner then return false end
		primaryOwner = nil
		return pcall(controller.Dispatch, 'Primary', false)
	end

	function gameapi.ReleasePrimary()
		if primaryOwner then
			primaryOwner = nil
			pcall(controller.Dispatch, 'Primary', false)
		end
	end

	for _, handler in {tribes.Bow, tribes.Throw} do
		gameapi.Patch(handler, 'Charge', function(original)
			return function(self, ...)
				local value = original(self, ...)
				gameapi.Shot = {tool = self.ctx and self.ctx.tool, charge = value, at = os.clock()}
				return value
			end
		end)
	end
	options.AutoKilling = false
end)

if not (tribes.State and tribes.Util and tribes.Combat) then
	notif('NYX', 'Tribes did not finish loading before NYX did, so combat modules will do nothing. Reinject in a moment.', 15, 'alert')
end

for _, v in {'Reach', 'TriggerBot', 'Jesus', 'AutoRejoin', 'Disabler', 'MurderMystery', 'Parkour', 'Wallhop', 'AutoObby'} do
	vape:Remove(v)
end

run(function()
	local Killaura
	local Targets
	local Range
	local Max
	local FaceTarget
	local GuardCheck
	local AutoBlock
	local BlockMelee
	local BlockProjectiles
	local util, combat = tribes.Util, tribes.Combat
	local focus, attackAt, blocking = nil, 0, false
	local guardUntil, guardPosition = 0, nil
	local previousHumanoid, previousRotate
	local projectiles = {}
	local rand = Random.new()

	local function restoreRotate()
		if previousHumanoid and previousHumanoid.Parent then
			previousHumanoid.AutoRotate = previousRotate
		end
		previousHumanoid, previousRotate = nil, nil
	end

	local function setGuard(enabled)
		if blocking == enabled then return end
		gameapi.Dispatch('Secondary', enabled)
		blocking = enabled
	end

	local function findTargets(root, reach, count)
		local list = {}
		local char = lplr.Character
		local head = char and char:FindFirstChild('Head')
		local source = head and head.Position or root.Position
		local center = gameapi.Cursor()
		local world = store.worldParams()
		for _, model in util.Targets() do
			local guarded = GuardCheck.Enabled and model:GetAttribute('Blocking') == true
			if not guarded and gameapi.Enemy(model, Targets) then
				local part = model:FindFirstChild('HumanoidRootPart')
				if part then
					local delta = part.Position - root.Position
					if delta.Magnitude <= reach and math.abs(delta.Y) < 8 and (not Targets.Walls.Enabled or not workspace:Raycast(source, part.Position - source, world)) then
						local point, visible = gameCamera:WorldToViewportPoint(part.Position)
						table.insert(list, {
							Model = model,
							Part = part,
							Distance = delta.Magnitude,
							Score = visible and point.Z > 0 and (Vector2.new(point.X, point.Y) - center).Magnitude or math.huge
						})
					end
				end
			end
		end
		table.sort(list, function(a, b)
			if math.abs(a.Distance - b.Distance) < 0.1 then
				return a.Score < b.Score
			end
			return a.Distance < b.Distance
		end)
		for i = count + 1, #list do
			list[i] = nil
		end
		return list
	end

	local function sanitize(cf)
		local y, x, z = cf:ToEulerAnglesYXZ()
		return CFrame.Angles(math.clamp(y, -1.3962634015954636, 1.361356816555577), x, z).LookVector
	end

	local function swing(handler, list, root)
		local tuning, preset = handler.tuning, handler.preset or {}
		local now = os.clock()
		local oneHanded = handler:OneHanded()
		local comboTable = oneHanded and (tuning.oneHanded and tuning.oneHanded.combo or {1}) or (tuning.combo or {1})
		local animations = oneHanded and preset.oneSwings or preset.swings or {}
		if now - (handler.lastSwing or 0) <= (tuning.comboWindow or 1) then
			handler.combo = ((handler.combo or 0) % #comboTable) + 1
		else
			handler.combo = 1
		end
		handler.lastSwing = now
		local finisher = #comboTable > 2 and handler.combo == #comboTable
		local hitDelay = preset.hitDelay or 0.1
		pcall(util.PlayAnim, handler.ctx.animator, animations[((handler.combo - 1) % math.max(1, #animations)) + 1], (preset.swingSpeed or 1) * (finisher and 0.95 or 1), 0.05)
		handler.ctx.emit('Swing', {step = handler.combo, finisher = finisher, hitDelay = hitDelay, oneHanded = oneHanded})
		local hits = {}
		for _, entry in list do
			table.insert(hits, entry.Model)
		end
		handler.ctx.send('Swing', {
			dir = sanitize(CFrame.lookAt(root.Position + Vector3.new(0, 1.5, 0), list[1].Part.Position)),
			tool = handler.ctx.tool,
			hits = hits,
			k = math.floor((hitDelay + rand:NextNumber() * 0.03) * 1000),
			w = math.floor(os.clock() * 1000) % 9973
		})
		return handler:Cooldown() + hitDelay
	end

	local function combatEvent(action, payload)
		if not (Killaura.Enabled and AutoBlock.Enabled and type(payload) == 'table') then return end
		if action == 'Swing' and BlockMelee.Enabled then
			local attacker = payload.attacker
			if typeof(attacker) ~= 'Instance' then return end
			if attacker:IsA('Player') then attacker = attacker.Character end
			if not gameapi.Enemy(attacker, Targets) then return end
			local root = entitylib.isAlive and entitylib.character.RootPart
			local enemyRoot = attacker:FindFirstChild('HumanoidRootPart')
			if not (root and enemyRoot) then return end
			local held = attacker:FindFirstChildOfClass('Tool')
			local id = held and held:GetAttribute('WeaponId')
			local tune = type(id) == 'string' and combat.Tuning(id)
			local displacement = root.Position - enemyRoot.Position
			if displacement.Magnitude > (tonumber(tune and tune.range) or 8) + 2 then return end
			local horizontal = displacement * Vector3.new(1, 0, 1)
			local facing = enemyRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
			if horizontal.Magnitude < 0.1 or (facing.Magnitude > 0.1 and facing.Unit:Dot(horizontal.Unit) < 0.1) then return end
			guardPosition = enemyRoot.Position
			guardUntil = math.max(guardUntil, os.clock() + 0.18)
		elseif action == 'Projectile' and BlockProjectiles.Enabled then
			if typeof(payload.origin) ~= 'Vector3' or typeof(payload.velocity) ~= 'Vector3' or payload.velocity.Magnitude < 1 then return end
			local attacker = payload.shooter
			if typeof(attacker) ~= 'Instance' then return end
			if attacker:IsA('Player') then attacker = attacker.Character end
			if not gameapi.Enemy(attacker, Targets) then return end
			local key = type(payload.key) == 'string' and payload.key or tostring(os.clock())
			projectiles[key] = {Start = payload.origin, Velocity = payload.velocity, Gravity = tonumber(payload.gravity) or 0, Seen = os.clock()}
		end
	end

	local function approachingProjectile(root)
		local now = os.clock()
		local body = root.Position + Vector3.new(0, 1, 0)
		for key, shot in projectiles do
			local age = now - shot.Seen
			if age > 2 or age < 0 then
				projectiles[key] = nil
			else
				local current = shot.Start + shot.Velocity * age - Vector3.new(0, shot.Gravity * age * age * 0.5, 0)
				local motion = shot.Velocity - Vector3.new(0, shot.Gravity * age, 0)
				local t = (body - current):Dot(motion) / math.max(motion:Dot(motion), 1)
				if t > 0 and t < 0.3 then
					local impact = current + motion * t - Vector3.new(0, shot.Gravity * t * t * 0.5, 0)
					local moved = body + root.AssemblyLinearVelocity * math.min(t, 0.12)
					if (impact - moved).Magnitude <= 4 and not workspace:Raycast(current, impact - current, store.worldParams()) then
						guardPosition = current
						guardUntil = math.max(guardUntil, now + t + 0.07)
						return true
					end
				end
			end
		end
		return false
	end

	local function step()
		local handler, class = store.handler()
		local root = entitylib.isAlive and entitylib.character.RootPart
		if gameapi.Options.AutoKilling or not canAct() or class ~= 'Melee' or not (handler and handler.ctx and handler.ctx.tool and root) then
			focus, store.meleeTarget, store.strikeAt = nil, nil, nil
			setGuard(false)
			return
		end
		local tuning = handler.tuning
		local limit = math.max(1, math.min(math.floor(Max.Value), tuning.maxTargets or 1))
		local list = findTargets(root, Range.Value, limit)
		local first = list[1]
		local now = os.clock()
		local ready = attackAt <= now

		if AutoBlock.Enabled and tuning.block then
			if BlockProjectiles.Enabled and (tonumber(tuning.block.ranged) or 0) > 0 then
				approachingProjectile(root)
			end
			if now < guardUntil and (not first or not ready) then
				setGuard(true)
				return
			end
		end

		focus = first and first.Part
		local ent = first and entitylib.getEntity(first.Model)
		store.meleeTarget = ent
		store.strikeAt = first and tick() + math.max(attackAt - now, 0) or nil
		for _, entry in list do
			local target = entitylib.getEntity(entry.Model)
			if target then
				targetinfo.Targets[target] = tick() + 1
			end
		end
		if ent and targetinfo.Focus then
			targetinfo.Focus[ent] = tick() + 1
		end

		if first and ready then
			setGuard(false)
			local ok, wait = pcall(swing, handler, list, root)
			attackAt = now + (ok and wait or 0.3)
			if vape.ThreadFix then
				setthreadidentity(8)
			end
		end
	end

	Killaura = vape.Categories.Blatant:CreateModule({
		Name = 'Killaura',
		Function = function(callback)
			if callback then
				local net = tribes.Net
				if net then
					for _, name in {'Event', 'UnreliableEvent'} do
						local ok, remote = pcall(net[name], name == 'Event' and 'CombatFX' or 'CombatFXU')
						if ok and remote then
							Killaura:Clean(remote.OnClientEvent:Connect(combatEvent))
						end
					end
				end
				Killaura:Clean(runService.RenderStepped:Connect(function()
					local hum = entitylib.isAlive and entitylib.character.Humanoid
					local root = entitylib.isAlive and entitylib.character.RootPart
					local position = blocking and guardPosition or (FaceTarget.Enabled and focus and focus.Parent and focus.Position)
					if not (hum and root and position) or gameapi.Options.AutoKilling then
						restoreRotate()
						return
					end
					if previousHumanoid ~= hum then
						restoreRotate()
						previousHumanoid, previousRotate = hum, hum.AutoRotate
					end
					hum.AutoRotate = false
					local flat = Vector3.new(position.X, root.Position.Y, position.Z)
					if (flat - root.Position).Magnitude > 0.1 then
						root.CFrame = CFrame.lookAt(root.Position, flat)
					end
				end))
				repeat
					local ok, err = pcall(step)
					if not ok then
						focus = nil
						setGuard(false)
						warn('[NYX] Killaura: '..tostring(err))
					end
					task.wait()
				until not Killaura.Enabled
			else
				setGuard(false)
				focus, store.meleeTarget, store.strikeAt = nil, nil, nil
				guardUntil, guardPosition = 0, nil
				table.clear(projectiles)
				restoreRotate()
			end
		end,
		Tooltip = 'Attacks players around you without aiming'
	})
	Targets = Killaura:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})
	Range = Killaura:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 14,
		Default = 14,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Max = Killaura:CreateSlider({
		Name = 'Max targets',
		Min = 1,
		Max = 10,
		Default = 10,
		Tooltip = 'How many targets to hit at once'
	})
	FaceTarget = Killaura:CreateToggle({
		Name = 'Face target',
		Default = true
	})
	GuardCheck = Killaura:CreateToggle({
		Name = 'Guard check',
		Tooltip = 'Waits for enemies to drop their block before swinging at them'
	})
	AutoBlock = Killaura:CreateGroup({
		Name = 'AutoBlock',
		Function = function(callback)
			if BlockMelee then
			end
			if not callback then
				guardUntil, guardPosition = 0, nil
				setGuard(false)
				table.clear(projectiles)
			end
		end,
		Tooltip = 'Blocks while your next swing is not ready'
	})
	BlockMelee = AutoBlock:CreateToggle({
		Name = 'Melee',
		Default = true,
		Darker = true
	})
	BlockProjectiles = AutoBlock:CreateToggle({
		Name = 'Projectiles',
		Default = true,
		Darker = true
	})
end)

run(function()
	local AntiHit
	local Melee
	local Range
	local Height
	local Dodge
	local DodgeHeight
	local MaxAir
	local KeepHits
	local shots = {}
	local airSince, restUntil = nil, 0
	local SAFE = 8.3
	local REST = 0.2

	local function pathAt(shot, t)
		return shot.Origin + shot.Velocity * t - Vector3.new(0, 0.5 * shot.Gravity * t * t, 0)
	end

	local function closest(shot, pos)
		local best, at = math.huge, nil
		for i = 0, 40 do
			local t = i * 0.05
			local d = (pathAt(shot, t) - pos).Magnitude
			if d < best then
				best, at = d, t
			end
		end
		return best, at
	end

	AntiHit = vape.Categories.Blatant:CreateModule({
		Name = 'AntiHit',
		Function = function(callback)
			if callback then
				AntiHit:Clean(vapeEvents.EnemyShot.Event:Connect(function(shooter, origin, velocity, gravity)
					if not (Dodge.Enabled and entitylib.isAlive and isEnemy(shooter)) then return end
					table.insert(shots, {Origin = origin, Velocity = velocity, Gravity = gravity, Born = tick() - lplr:GetNetworkPing()})
				end))
				AntiHit:Clean(runService.Heartbeat:Connect(function()
					if not (entitylib.isAlive and inMatch() and canAct()) or store.outranked('AntiHit') then
						store.release('AntiHit')
						airSince = nil
						return
					end
					local now = tick()
					local pos = store.body()
					local goal

					if Melee.Enabled then
						for _, ent in entitylib.List do
							if ent.Targetable and ent.Health > 0 then
								local delta = ent.RootPart.Position - pos
								if Vector3.new(delta.X, 0, delta.Z).Magnitude <= Range.Value and store.heldClass(ent.Character) == 'Melee' then
									goal = math.max(goal or -math.huge, ent.RootPart.Position.Y + math.max(Height.Value, SAFE))
								end
							end
						end
					end

					for i = #shots, 1, -1 do
						local shot = shots[i]
						local age = now - shot.Born
						if age > 2 then
							table.remove(shots, i)
						else
							local dist, at = closest(shot, pos)
							if dist < 4 and at and at - age < 0.35 and at - age > -0.1 then
								goal = math.max(goal or -math.huge, pathAt(shot, at).Y + DodgeHeight.Value)
							end
						end
					end

					if goal and KeepHits.Enabled and store.strikeAt and now >= store.strikeAt - 0.08 and now <= store.strikeAt + 0.1 then
						goal = nil
					end

					if goal and MaxAir.Value > 0 then
						airSince = airSince or now
						if now < restUntil then
							goal = nil
						elseif now - airSince > MaxAir.Value then
							restUntil, airSince = now + REST, nil
							goal = nil
						end
					elseif not goal then
						airSince = nil
					end

					if goal and goal > pos.Y - 0.5 then
						store.lift('AntiHit', goal)
					else
						store.release('AntiHit')
					end
				end))
			else
				store.release('AntiHit')
				table.clear(shots)
				airSince = nil
			end
		end,
		Tooltip = 'Moves your hitbox out of reach of enemy weapons and shots'
	})
	Melee = AntiHit:CreateToggle({
		Name = 'Melee',
		Default = true,
		Tooltip = 'Raises your hitbox above close enemies with melee weapons'
	})
	Range = AntiHit:CreateSlider({
		Name = 'Range',
		Min = 4,
		Max = 25,
		Default = 14,
		Suffix = 'studs',
		Tooltip = 'How close an enemy must be before your hitbox lifts'
	})
	Height = AntiHit:CreateSlider({
		Name = 'Height',
		Min = 8.3,
		Max = 14,
		Default = 9,
		Decimal = 10,
		Suffix = 'studs',
		Tooltip = 'How far above the target you stay'
	})
	Dodge = AntiHit:CreateToggle({
		Name = 'Dodge projectiles',
		Default = true,
		Tooltip = 'Moves your hitbox out of the way of incoming shots'
	})
	DodgeHeight = AntiHit:CreateSlider({
		Name = 'Dodge height',
		Min = 3,
		Max = 10,
		Default = 5,
		Suffix = 'studs',
		Tooltip = 'How far above a passing shot you rise'
	})
	KeepHits = AntiHit:CreateToggle({
		Name = 'Keep your hits',
		Default = true,
		Tooltip = 'Brings your hitbox into reach as Killaura lands each hit'
	})
	MaxAir = AntiHit:CreateSlider({
		Name = 'Max air time',
		Min = 0,
		Max = 5,
		Default = 0,
		Decimal = 10,
		Suffix = 's',
		Tooltip = 'How long to stay up before coming down, 0 to stay up'
	})
end)

run(function()
	local NoSlowdown
	local simulation = tribes.Simulation
	local humanoid, attributeConnection
	local applying = false
	local INPUTS = {Aim = true, Charge = true, Block = true, Reload = true, Use = true}

	gameapi.Patch(tribes.Combat, 'MoveSpeed', function(original)
		return function(id, aiming, charging, blocking, reloading, using)
			if not NoSlowdown or not NoSlowdown.Enabled then
				return original(id, aiming, charging, blocking, reloading, using)
			end
			return math.max(1, tonumber((original(id, false, false, false, false, false))) or 1), false
		end
	end)

	gameapi.Patch(simulation, 'SetInput', function(original)
		return function(name, value, ...)
			if NoSlowdown and NoSlowdown.Enabled and INPUTS[name] then
				return original(name, false, ...)
			end
			return original(name, value, ...)
		end
	end)

	local function neutralize()
		if not (NoSlowdown.Enabled and humanoid and humanoid.Parent) or applying then return end
		applying = true
		for name, value in humanoid:GetAttributes() do
			if name:sub(1, 9) == 'SpeedMult' and type(value) == 'number' and value >= 0 and value < 1 then
				humanoid:SetAttribute(name, 1)
			end
		end
		applying = false
	end

	local function detach()
		if attributeConnection then
			attributeConnection:Disconnect()
			attributeConnection = nil
		end
		humanoid = nil
	end

	local function attach(ent)
		detach()
		humanoid = ent and ent.Humanoid
		if not humanoid then return end
		attributeConnection = humanoid.AttributeChanged:Connect(neutralize)
		neutralize()
	end

	NoSlowdown = vape.Categories.Blatant:CreateModule({
		Name = 'NoSlowdown',
		Function = function(callback)
			if callback then
				if simulation then
					for name in INPUTS do
						pcall(simulation.SetInput, name, false)
					end
				end
				NoSlowdown:Clean(entitylib.Events.LocalAdded:Connect(attach))
				if entitylib.isAlive then
					attach(entitylib.character)
				end
			else
				detach()
			end
		end,
		Tooltip = 'Stops items and weapons slowing you down'
	})
end)

run(function()
	local ProjectileAura
	local Targets
	local Range
	local Charge
	local Walls
	local mine = false

	local function find(origin)
		local best, dist
		for _, ent in entitylib.List do
			if ent.Targetable and ent.Health > 0 and ((ent.Player and Targets.Players.Enabled) or (ent.NPC and Targets.NPCs.Enabled)) then
				local d = (ent.RootPart.Position - origin).Magnitude
				if d <= Range.Value and (not dist or d < dist) then
					if not Walls.Enabled or not workspace:Raycast(origin, ent.RootPart.Position - origin, store.worldParams()) then
						best, dist = ent, d
					end
				end
			end
		end
		return best
	end

	ProjectileAura = vape.Categories.Blatant:CreateModule({
		Name = 'ProjectileAura',
		Function = function(callback)
			if callback then
				ProjectileAura:Clean(runService.Heartbeat:Connect(function()
					local handler, class = store.handler()
					if not (handler and entitylib.isAlive and canAct()) or not (class == 'Bow' or class == 'Gun' or class == 'Throw') then
						mine = false
						return
					end
					local origin = store.body() + Vector3.new(0, 1.5, 0)
					local ent = find(origin)
					if not ent or not store.aimAt(origin, ent) then
						if mine and (handler.drawing or handler.winding) then
							pcall(handler.Input, handler, 'Primary', false)
						end
						mine = false
						return
					end
					if class == 'Gun' then
						if not handler.reloading and (handler.ammo or 0) > 0 then
							store.press(handler, true, ent)
							store.press(handler, false, ent)
						end
					elseif class == 'Bow' or (class == 'Throw' and handler.winds) then
						if handler.drawing or handler.winding then
							if handler:Charge() >= Charge.Value / 100 then
								store.press(handler, false, ent)
								mine = false
							end
						else
							store.press(handler, true)
							mine = handler.drawing or handler.winding
						end
					else
						store.press(handler, true, ent)
						store.press(handler, false, ent)
					end
				end))
			else
				local handler = store.handler()
				if mine and handler and (handler.drawing or handler.winding) then
					pcall(handler.Input, handler, 'Primary', false)
				end
				mine = false
			end
		end,
		Tooltip = 'Shoots enemies around you'
	})
	Targets = ProjectileAura:CreateTargets({
		Players = true,
		NPCs = true
	})
	Range = ProjectileAura:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 400,
		Default = 120,
		Suffix = 'studs'
	})
	Charge = ProjectileAura:CreateSlider({
		Name = 'Charge',
		Min = 10,
		Max = 100,
		Default = 100,
		Suffix = '%',
		Tooltip = 'How far to charge before firing'
	})
	Walls = ProjectileAura:CreateToggle({
		Name = 'Wall check',
		Default = true,
		Tooltip = 'Skips enemies behind walls'
	})
end)

run(function()
	local Speed
	local Mode
	local MoveMethod
	local Value
	local WallCheck
	local TPFrequency
	local PulseLength
	local PulseDelay
	local AutoJump
	local CustomJump
	local JumpPower
	local Intermission
	local state = tribes.UIState
	local nextTeleport = 0
	local initialHumanoid, initialWalkSpeed
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.RespectCanCollide = true
	local PAUSED = {Intro = true, PreRound = true, RoundEnd = true, MatchEnd = true}

	local function restoreWalkSpeed()
		if initialHumanoid and initialHumanoid.Parent and initialWalkSpeed and initialHumanoid.WalkSpeed == Value.Value then
			initialHumanoid.WalkSpeed = initialWalkSpeed
		end
		initialHumanoid, initialWalkSpeed = nil, nil
	end

	local function directMove()
		if inputService:GetFocusedTextBox() then return Vector3.zero end
		local x = (inputService:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (inputService:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
		local z = (inputService:IsKeyDown(Enum.KeyCode.W) and 1 or 0) - (inputService:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
		local look = gameCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local right = gameCamera.CFrame.RightVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.01 or right.Magnitude < 0.01 then return Vector3.zero end
		local vector = look.Unit * z + right.Unit * x
		return vector.Magnitude > 1 and vector.Unit or vector
	end

	local function moveCFrame(root, hum, direction, dt)
		local offset = direction * math.max(Value.Value - hum.WalkSpeed, 0) * dt
		if offset.Magnitude <= 0.0001 then return end
		if WallCheck.Enabled then
			rayParams.FilterDescendantsInstances = {lplr.Character, gameCamera}
			rayParams.CollisionGroup = root.CollisionGroup
			local hit = workspace:Raycast(root.Position, offset, rayParams)
			if hit then
				local stepTo = hit.Position - root.Position - offset.Unit * 0.4
				if stepTo:Dot(offset) <= 0 then return end
				offset = stepTo
			end
		end
		root.CFrame += offset
	end

	local function setVisible()
		if not (Mode and WallCheck and TPFrequency and PulseLength and PulseDelay) then return end
		local mode = Mode.Value
		WallCheck.Object.Visible = mode == 'CFrame' or mode == 'TP'
		TPFrequency.Object.Visible = mode == 'TP'
		PulseLength.Object.Visible = mode == 'Pulse'
		PulseDelay.Object.Visible = mode == 'Pulse'
	end

	local function update(dt)
		local modules = vape.Modules
		if gameapi.Options.AutoKilling or (modules.PlayerAttach and modules.PlayerAttach.Enabled) or (modules.Fly and modules.Fly.Enabled) or (modules.LongJump and modules.LongJump.Enabled) then return end
		if Intermission.Enabled and state and state.InMatch() then
			local phase = state.Phase() or state.PhaseClock()
			if PAUSED[phase] then
				restoreWalkSpeed()
				return
			end
		end
		if not entitylib.isAlive then return end
		local root, hum = entitylib.character.RootPart, entitylib.character.Humanoid
		local current = hum:GetState()
		if current == Enum.HumanoidStateType.Climbing or current == Enum.HumanoidStateType.Seated then return end

		local direction = (MoveMethod.Value == 'Direct' and directMove() or hum.MoveDirection) * Vector3.new(1, 0, 1)
		if direction.Magnitude > 1 then
			direction = direction.Unit
		end
		local mode = Mode.Value
		local vertical = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local targetVelocity = direction * Value.Value
		if mode == 'Velocity' then
			root.AssemblyLinearVelocity = targetVelocity + vertical
		elseif mode == 'Impulse' then
			local difference = (targetVelocity - root.AssemblyLinearVelocity) * Vector3.new(1, 0, 1)
			if difference.Magnitude > (direction == Vector3.zero and 10 or 2) then
				root:ApplyImpulse(difference * root.AssemblyMass)
			end
		elseif mode == 'CFrame' then
			moveCFrame(root, hum, direction, dt)
		elseif mode == 'TP' then
			if os.clock() >= nextTeleport then
				nextTeleport = os.clock() + TPFrequency.Value
				moveCFrame(root, hum, direction, 1)
			end
		elseif mode == 'WalkSpeed' then
			if initialHumanoid ~= hum then
				initialHumanoid, initialWalkSpeed = hum, hum.WalkSpeed
			end
			if hum.WalkSpeed ~= Value.Value then
				hum.WalkSpeed = Value.Value
			end
		elseif mode == 'Pulse' then
			local length = math.max(0.05, PulseLength.Value)
			local phase = (os.clock() % (length + math.max(0, PulseDelay.Value))) / length
			local bonus = math.max(Value.Value - hum.WalkSpeed, 0) * (1 - math.min(phase, 1))
			root.AssemblyLinearVelocity = direction * (hum.WalkSpeed + bonus) + vertical
		end

		if AutoJump.Enabled and direction.Magnitude > 0.05 and hum.FloorMaterial ~= Enum.Material.Air then
			if CustomJump.Enabled then
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(v.X, JumpPower.Value, v.Z)
			else
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
	end

	Speed = vape.Categories.Blatant:CreateModule({
		Name = 'Speed',
		Function = function(callback)
			if callback then
				nextTeleport = 0
				Speed:Clean(runService.PreSimulation:Connect(update))
			else
				restoreWalkSpeed()
			end
		end,
		ExtraText = function()
			return Mode.Value
		end,
		Tooltip = 'Increases your movement speed'
	})
	Mode = Speed:CreateDropdown({
		Name = 'Mode',
		List = {'Velocity', 'Impulse', 'CFrame', 'TP', 'WalkSpeed', 'Pulse'},
		Function = function()
			restoreWalkSpeed()
			setVisible()
		end,
		Tooltip = 'How your speed is raised'
	})
	MoveMethod = Speed:CreateDropdown({
		Name = 'Move mode',
		List = {'MoveDirection', 'Direct'},
		Tooltip = 'How your movement direction is read'
	})
	Value = Speed:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 150,
		Default = 50,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	WallCheck = Speed:CreateToggle({
		Name = 'Wall check',
		Default = true,
		Darker = true,
		Visible = false
	})
	TPFrequency = Speed:CreateSlider({
		Name = 'TP frequency',
		Min = 0,
		Max = 1,
		Decimal = 100,
		Default = 0.3,
		Suffix = 's',
		Darker = true,
		Visible = false
	})
	PulseLength = Speed:CreateSlider({
		Name = 'Pulse length',
		Min = 0.05,
		Max = 1,
		Decimal = 100,
		Default = 0.3,
		Suffix = 's',
		Darker = true,
		Visible = false
	})
	PulseDelay = Speed:CreateSlider({
		Name = 'Pulse delay',
		Min = 0,
		Max = 1,
		Decimal = 100,
		Default = 0.3,
		Suffix = 's',
		Darker = true,
		Visible = false
	})
	AutoJump = Speed:CreateGroup({
		Name = 'AutoJump',
		Function = function(callback)
			if CustomJump then
				JumpPower.Object.Visible = callback and CustomJump.Enabled
			end
		end
	})
	CustomJump = AutoJump:CreateToggle({
		Name = 'Custom jump',
		Darker = true,
		Function = function(callback)
			if JumpPower then
				JumpPower.Object.Visible = callback and AutoJump.Enabled
			end
		end
	})
	JumpPower = Speed:CreateSlider({
		Name = 'Jump power',
		Min = 1,
		Max = 50,
		Default = 30,
		Darker = true,
		Visible = false
	})
	Intermission = Speed:CreateToggle({
		Name = 'Intermission',
		Default = true,
		Tooltip = 'Waits for the round to start before speeding you up'
	})
	setVisible()
end)

run(function()
	local PlayerAttach
	local Range
	local util, combat = tribes.Util, tribes.Combat
	local target
	local nextScan = 0

	local function closest(root)
		local selected, nearest = nil, Range.Value
		for _, model in util.Targets() do
			if gameapi.Enemy(model) then
				local part = model:FindFirstChild('HumanoidRootPart')
				local distance = part and (part.Position - root.Position).Magnitude
				if distance and distance <= nearest then
					nearest, selected = distance, model
				end
			end
		end
		return selected
	end

	local function active()
		return PlayerAttach.Enabled and target and gameapi.Enemy(target) and not gameapi.Options.AutoKilling
	end

	gameapi.Patch(util, 'GetAimRay', function(original)
		return function(...)
			local ray = original(...)
			if not (PlayerAttach and active()) then return ray end
			local _, _, kind = gameapi.Tool()
			local part = target:FindFirstChild('HumanoidRootPart')
			if not (kind and combat.IsMelee(kind) and part) then return ray end
			local direction = part.Position - ray.Origin
			return direction.Magnitude > 0.01 and Ray.new(ray.Origin, direction.Unit) or ray
		end
	end)
	gameapi.Patch(util, 'FaceCamera', function(original)
		return function(...)
			if PlayerAttach and active() then return end
			return original(...)
		end
	end)

	PlayerAttach = vape.Categories.Blatant:CreateModule({
		Name = 'PlayerAttach',
		Function = function(callback)
			if callback then
				PlayerAttach:Clean(runService.Heartbeat:Connect(function()
					if gameapi.Options.AutoKilling or not (entitylib.isAlive and util.CanAct()) then
						target = nil
						return
					end
					local root = entitylib.character.RootPart
					if target and not gameapi.Enemy(target) then
						target, nextScan = nil, 0
					end
					if not target and os.clock() >= nextScan then
						nextScan = os.clock() + 0.15
						target = closest(root)
					end
					local enemyRoot = target and target:FindFirstChild('HumanoidRootPart')
					if not enemyRoot then return end
					local flat = enemyRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
					if flat.Magnitude <= 0.01 then return end
					local back = enemyRoot.Position - flat.Unit * 2.8
					local position = Vector3.new(back.X, enemyRoot.Position.Y, back.Z)
					root.CFrame = CFrame.lookAt(position, Vector3.new(enemyRoot.Position.X, position.Y, enemyRoot.Position.Z))
				end))
			else
				target, nextScan = nil, 0
			end
		end,
		Tooltip = 'Sticks you to the nearest target'
	})
	Range = PlayerAttach:CreateSlider({
		Name = 'Range',
		Min = 5,
		Max = 150,
		Default = 45,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
end)

run(function()
	local SilentAim
	local Targets
	local Range
	local Fov
	local ShowFov
	local AutoShoot
	local Hold
	local Headshot
	local util, combat, controller = tribes.Util, tribes.Combat, tribes.Controller
	local guiService = game:GetService('GuiService')
	local holding, holdTool, holdKind, heldAt = false, nil, nil, 0
	local nextFire, nextCheck = 0, 0
	local chosenDirection, chosenAt = nil, 0
	local firing, canceling = false, false
	local THROWN = {Knives = true, Sling = true, Javelin = true, Bomb = true}
	local GUNS = {Crossbow = true, Musket = true, Pistol = true, Blunderbuss = true}
	local VISIBLE = {
		'Head', 'UpperTorso', 'Torso', 'LowerTorso', 'LeftUpperArm', 'RightUpperArm', 'LeftLowerArm', 'RightLowerArm',
		'Left Arm', 'Right Arm', 'LeftUpperLeg', 'RightUpperLeg', 'LeftLowerLeg', 'RightLowerLeg', 'Left Leg', 'Right Leg'
	}

	local overlay = Instance.new('ScreenGui')
	overlay.Name = 'AetherSilentAimFov'
	overlay.IgnoreGuiInset = true
	overlay.ResetOnSpawn = false
	overlay.DisplayOrder = 500
	overlay.Enabled = false
	overlay:SetAttribute('NYX', true)
	overlay.Parent = lplr.PlayerGui
	vape:Clean(overlay)
	local circle = Instance.new('Frame')
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.BackgroundTransparency = 1
	circle.Parent = overlay
	Instance.new('UICorner', circle).CornerRadius = UDim.new(1, 0)
	local outline = Instance.new('UIStroke')
	outline.Color = Color3.new(1, 1, 1)
	outline.Parent = circle

	local function cursorPosition()
		if inputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			return gameCamera.ViewportSize * 0.5
		end
		return gameapi.Cursor()
	end

	local function weapon()
		local tool, id, kind, tuning = gameapi.Tool()
		if tool and kind and combat.FiresProjectile(kind) then
			return tool, id, kind, tuning
		end
	end

	local function handler()
		local state = tribes.State
		local active = state and state.handler
		if type(active) ~= 'table' or type(active.Input) ~= 'function' then return nil end
		if active.ctx and active.ctx.tool and active.ctx.tool.Parent ~= lplr.Character then return nil end
		return active
	end

	local function inputPrimary(pressed, kind)
		local active = handler()
		if active then
			local previous = active.lastShot
			if not pcall(active.Input, active, 'Primary', pressed) then return false end
			if not pressed then return true end
			if combat.IsDrawn(kind) then return active.drawing == true end
			if kind == 'Javelin' or kind == 'Bomb' then return active.winding == true end
			return active.lastShot ~= previous or active.holding == true or active.m1Down == true
		end
		return gameapi.Dispatch('Primary', pressed)
	end

	local function targetVisible(origin, point, model)
		local delta = point - origin
		if delta.Magnitude < 0.1 or (combat.SmokeBlocks and combat.SmokeBlocks(origin, point)) then return false end
		if not Targets.Walls.Enabled then return true end
		local hit = workspace:Raycast(origin, delta, util.WorldParams())
		return hit == nil or hit.Instance:IsDescendantOf(model)
	end

	local function insideFov(cursor, part)
		local projected = gameCamera:WorldToViewportPoint(part.Position)
		if projected.Z <= 0 then return nil end
		local focal = gameCamera.ViewportSize.Y / (2 * math.tan(math.rad(gameCamera.FieldOfView) * 0.5))
		local radius = part.Size.Magnitude * 0.5 * focal / math.max(projected.Z, 0.1)
		local edge = math.max(0, (Vector2.new(projected.X, projected.Y) - cursor).Magnitude - radius)
		return edge <= Fov.Value and edge or nil
	end

	local function pick(origin, maxDistance, shot)
		if not SilentAim.Enabled or typeof(origin) ~= 'Vector3' then return nil end
		local cursor = cursorPosition()
		local limit = math.min(Range.Value, maxDistance or Range.Value)
		local ranked = {}
		for _, model in util.Targets() do
			if gameapi.Enemy(model, Targets) then
				local root = model:FindFirstChild('HumanoidRootPart')
				if root and (root.Position - origin).Magnitude <= limit + 5 then
					local edge
					for _, name in VISIBLE do
						local part = model:FindFirstChild(name)
						local score = part and part:IsA('BasePart') and insideFov(cursor, part)
						if score and (not edge or score < edge) then
							edge = score
						end
					end
					if edge then
						table.insert(ranked, {Model = model, Score = edge})
					end
				end
			end
		end
		table.sort(ranked, function(a, b)
			return a.Score < b.Score
		end)

		for _, entry in ranked do
			local model = entry.Model
			local head = model:FindFirstChild('Head')
			local torso = model:FindFirstChild('UpperTorso') or model:FindFirstChild('Torso') or model:FindFirstChild('LowerTorso') or model:FindFirstChild('HumanoidRootPart')
			local parts = {}
			if Headshot.Enabled then
				if head and head:IsA('BasePart') then
					table.insert(parts, head)
				end
			else
				if torso and torso:IsA('BasePart') then
					table.insert(parts, torso)
				end
				for _, name in VISIBLE do
					local part = model:FindFirstChild(name)
					if part and part:IsA('BasePart') and part ~= torso and part ~= head then
						table.insert(parts, part)
					end
				end
				if #parts == 0 and head then
					table.insert(parts, head)
				end
			end
			for _, part in parts do
				if (part.Position - origin).Magnitude <= limit then
					for _, point in {part.Position, part.Position + Vector3.new(0, part.Size.Y * 0.15, 0), part.Position - Vector3.new(0, part.Size.Y * 0.15, 0)} do
						if targetVisible(origin, point, model) then
							local delta = point - origin
							if delta.Magnitude > 0.1 then
								local ent = entitylib.getEntity(model)
								if ent then
									targetinfo.Targets[ent] = tick() + 1
								end
								if shot then
									local predicted = gameapi.Aim(origin, part, shot.speed, shot.gravity, false)
									if predicted then
										return predicted, model, part
									end
								end
								return delta.Unit, model, part
							end
						end
					end
				end
			end
		end
	end

	gameapi.Patch(util, 'AssistDirection', function(original)
		return function(origin, direction, flat)
			local normal = original(origin, direction, flat)
			if not SilentAim.Enabled then return normal end
			local tool, _, kind, tuning = weapon()
			if not tool or THROWN[kind] then return normal end
			local direct = pick(origin, tonumber(tuning and tuning.range), gameapi.ShotProfile(tool, kind, tuning))
			if direct then return direct end
			if firing and chosenDirection and os.clock() - chosenAt <= 0.2 then
				return chosenDirection
			end
			return normal
		end
	end)

	gameapi.Patch(tribes.Throw, 'Launch', function(original)
		return function(self, charge, assisted)
			local origin, direction, speed = original(self, charge, assisted)
			if not SilentAim.Enabled then return origin, direction, speed end
			local tuning = self.tuning
			local limit = tuning and tuning.returns and tonumber(tuning.returns.range) or nil
			local direct = pick(origin, limit, tuning and {speed = speed, gravity = tonumber(tuning.gravity) or 60} or nil)
			if direct then return origin, direct, speed end
			if firing and chosenDirection and os.clock() - chosenAt <= 0.2 then
				return origin, chosenDirection, speed
			end
			return origin, direction, speed
		end
	end)

	local function release(cancel)
		if cancel then
			chosenDirection = nil
		end
		if not holding then return end
		canceling, firing = cancel == true, not cancel
		inputPrimary(false, holdKind)
		firing, canceling, holding = false, false, false
		holdTool, holdKind = nil, nil
	end

	gameapi.Patch(tribes.Bow, 'Fire', function(original)
		return function(self, ...)
			if canceling and self.drawing then
				self:CancelDraw()
				return
			end
			return original(self, ...)
		end
	end)
	gameapi.Patch(tribes.Throw, 'Throw', function(original)
		return function(self, ...)
			if canceling and self.winding then
				self:Cancel()
				return
			end
			return original(self, ...)
		end
	end)

	local function ammoReady(tool, kind, tuning)
		if not tool or not tuning or tool:GetAttribute('Reloading') == true then return false end
		if tuning.ammo and util.AmmoLeft(lplr.Character, tuning.ammo) <= 0 then return false end
		local charges = tool:GetAttribute('Charges')
		if (tonumber(tuning.charges) or 0) > 0 and type(charges) == 'number' and charges <= 0 then return false end
		if GUNS[kind] then
			local magazine = tool:GetAttribute('Ammo')
			if type(magazine) == 'number' and magazine <= 0 then return false end
		end
		return true
	end

	local function autoUpdate()
		if not AutoShoot.Enabled or gameapi.Options.AutoKilling or not util.CanAct() or guiService.MenuIsOpen or lplr:GetAttribute('MenuOpen') == true or inputService:GetFocusedTextBox() or inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			release(true)
			return
		end
		local tool, id, kind, tuning = weapon()
		if not tool or not ammoReady(tool, kind, tuning) then
			release(true)
			return
		end
		if holding and tool ~= holdTool then
			release(true)
			return
		end
		local thrown = THROWN[kind]
		local origin = util.ShotOrigin(tool, thrown and 'Tip' or 'Muzzle')
		if thrown and (kind == 'Sling' or id == 'bolas') and util.InFirstPerson() then
			origin = util.ShotOrigin(nil)
		end
		if typeof(origin) ~= 'Vector3' then return end

		local now = os.clock()
		local charged = combat.IsDrawn(kind) or kind == 'Javelin' or kind == 'Bomb'
		local precharge = id == 'longbow' and Hold.Enabled
		if precharge and not holding and now >= nextFire and inputPrimary(true, kind) then
			holding, holdTool, holdKind, heldAt = true, tool, kind, now
		end
		local direction = pick(origin, tonumber(tuning and tuning.range), gameapi.ShotProfile(tool, kind, tuning))
		if not direction then
			if not precharge and holding and now - heldAt > 1.2 then
				release(true)
			end
			return
		end
		chosenDirection, chosenAt = direction, now

		if charged then
			if not holding then
				if now >= nextFire and inputPrimary(true, kind) then
					holding, holdTool, holdKind, heldAt = true, tool, kind, now
				end
			else
				local duration = math.max(0.1, tonumber(tuning.drawTime) or 0.5)
				local required = duration * (Hold.Enabled and 1 or math.max(0.25, tonumber(tuning.minCharge) or 0.35))
				if now - heldAt >= required and now >= nextFire then
					nextFire = now + math.max(0.18, tonumber(tuning.cooldown) or 0.25)
					release(false)
				end
			end
		elseif now >= nextFire then
			firing = true
			local success = inputPrimary(true, kind)
			firing = false
			if success then
				nextFire = now + math.max(0.13, tonumber(tuning.fireInterval) or tonumber(tuning.cooldown) or 0.3)
				task.defer(inputPrimary, false, kind)
			else
				nextFire = now + 0.08
			end
		end
	end

	SilentAim = vape.Categories.Combat:CreateModule({
		Name = 'SilentAim',
		Function = function(callback)
			overlay.Enabled = callback and ShowFov.Enabled
			if callback then
				SilentAim:Clean(runService.Heartbeat:Connect(function()
					local now = os.clock()
					if now >= nextCheck then
						nextCheck = now + 0.04
						autoUpdate()
					end
				end))
				SilentAim:Clean(runService.RenderStepped:Connect(function()
					local visible = overlay.Enabled and weapon() ~= nil
					if circle.Visible ~= visible then
						circle.Visible = visible
					end
					if visible then
						local point = cursorPosition()
						circle.Position = UDim2.fromOffset(point.X, point.Y)
						circle.Size = UDim2.fromOffset(Fov.Value * 2, Fov.Value * 2)
					end
				end))
			else
				release(true)
			end
		end,
		Tooltip = 'Silently aims your shots at enemies'
	})
	Targets = SilentAim:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})
	Range = SilentAim:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 1000,
		Default = 300,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Fov = SilentAim:CreateSlider({
		Name = 'FOV',
		Min = 20,
		Max = 500,
		Default = 140,
		Suffix = 'px'
	})
	ShowFov = SilentAim:CreateToggle({
		Name = 'Show FOV',
		Default = true,
		Function = function(callback)
			overlay.Enabled = callback and SilentAim.Enabled
		end
	})
	Headshot = SilentAim:CreateToggle({
		Name = 'Headshot'
	})
	AutoShoot = SilentAim:CreateGroup({
		Name = 'Auto shoot',
		Function = function(callback)
			if not callback then
				release(true)
			end
		end,
		Tooltip = 'Fires by itself whenever a target is inside the circle'
	})
	Hold = AutoShoot:CreateToggle({
		Name = 'Hold',
		Default = true,
		Darker = true,
		Tooltip = 'Draws charged weapons fully before firing'
	})
end)

run(function()
	local TriggerBot
	local Targets
	local Range
	local Melees
	local Projectiles
	local Cps
	local util, combat = tribes.Util, tribes.Combat
	local releaseAt, firedAt = 0, 0
	local held, currentTool = false, nil

	local function stop()
		if held then
			gameapi.Primary('TriggerBot', false)
			held = false
		end
		currentTool, releaseAt = nil, 0
	end

	local function aimedTarget(maxDistance)
		local ok, ray = pcall(util.GetAimRay)
		if not ok or typeof(ray) ~= 'Ray' or ray.Direction.Magnitude < 0.001 then return nil end
		local hit = workspace:Raycast(ray.Origin, ray.Direction.Unit * maxDistance, util.WorldParams())
		if not hit then return nil end
		local model = hit.Instance:FindFirstAncestorOfClass('Model')
		while model and not model:FindFirstChildOfClass('Humanoid') do
			model = model.Parent and model.Parent:FindFirstAncestorOfClass('Model')
		end
		return model and gameapi.Enemy(model, Targets) and model or nil
	end

	TriggerBot = vape.Categories.Combat:CreateModule({
		Name = 'TriggerBot',
		Function = function(callback)
			stop()
			if callback then
				repeat
					local now = os.clock()
					local tool, _, kind, tuning = gameapi.Tool()
					local melee = kind and combat.IsMelee(kind)
					local compatible = kind and tuning and ((melee and Melees.Enabled) or (not melee and Projectiles.Enabled and combat.FiresProjectile(kind)))
					if held and (now >= releaseAt or tool ~= currentTool or not compatible or not util.CanAct()) then
						stop()
					end
					if compatible and util.CanAct() and not gameapi.Options.AutoKilling and not held and now >= firedAt and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and aimedTarget(Range.Value) then
						local waiting = math.max(1 / math.max(Cps.Value, 1), tonumber(tuning.cooldown) or tonumber(tuning.fireInterval) or 0.2)
						local duration = (combat.IsDrawn(kind) or kind == 'Javelin' or kind == 'Bomb') and math.max(0.12, tonumber(tuning.drawTime) or 0.5) + 0.04 or 0.055
						if gameapi.Primary('TriggerBot', true) then
							held, currentTool = true, tool
							releaseAt = now + duration
							firedAt = now + math.max(waiting, duration)
						end
					end
					task.wait(0.025)
				until not TriggerBot.Enabled
				stop()
			end
		end,
		Tooltip = 'Attacks or fires when your cursor is on an enemy'
	})
	Targets = TriggerBot:CreateTargets({
		Players = true,
		NPCs = true
	})
	Range = TriggerBot:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 300,
		Default = 80,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Melees = TriggerBot:CreateToggle({
		Name = 'Melee',
		Default = true
	})
	Projectiles = TriggerBot:CreateToggle({
		Name = 'Projectiles',
		Default = true
	})
	Cps = TriggerBot:CreateSlider({
		Name = 'CPS',
		Min = 1,
		Max = 15,
		Default = 5
	})
end)

run(function()
	local AutoRelease
	local Charge

	AutoRelease = vape.Categories.Combat:CreateModule({
		Name = 'AutoRelease',
		Function = function(callback)
			if callback then
				AutoRelease:Clean(runService.Heartbeat:Connect(function()
					local handler, class = store.handler()
					if not handler or not (class == 'Bow' or (class == 'Throw' and handler.winds)) then return end
					if (handler.drawing or handler.winding) and handler:Charge() >= Charge.Value / 100 then
						store.press(handler, false)
					end
				end))
			end
		end,
		Tooltip = 'Releases your shot at the set charge'
	})
	Charge = AutoRelease:CreateSlider({
		Name = 'Charge',
		Min = 10,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
end)

run(function()
	local AutoReload
	local Range
	local clearSince

	AutoReload = vape.Categories.Combat:CreateModule({
		Name = 'AutoReload',
		Function = function(callback)
			if callback then
				repeat
					local handler, class = store.handler()
					if handler and class == 'Gun' and entitylib.isAlive and not handler.reloading and type(handler.ammo) == 'number' and handler.ammo < (handler.magazine or 0) then
						local near = false
						local pos = store.body()
						for _, ent in entitylib.List do
							if ent.Targetable and ent.Health > 0 and (ent.RootPart.Position - pos).Magnitude <= Range.Value then
								near = true
								break
							end
						end
						if handler.ammo <= 0 or not near then
							clearSince = clearSince or tick()
							if handler.ammo <= 0 or tick() - clearSince > 0.75 then
								pcall(handler.RequestReload, handler)
								clearSince = nil
							end
						else
							clearSince = nil
						end
					else
						clearSince = nil
					end
					task.wait(0.1)
				until not AutoReload.Enabled
			end
		end,
		Tooltip = 'Reloads your gun when it is empty, or when no enemy is near'
	})
	Range = AutoReload:CreateSlider({
		Name = 'Safe range',
		Min = 0,
		Max = 100,
		Default = 35,
		Suffix = 'studs',
		Tooltip = 'Only reloads a part-used magazine with no enemy this close'
	})
end)

run(function()
	local Velocity
	local Horizontal
	local Vertical
	local writing = false

	local function watch(ent)
		local root = ent.RootPart
		Velocity:Clean(root:GetAttributeChangedSignal('NKb'):Connect(function()
			if writing then return end
			local kb = root:GetAttribute('NKb')
			if typeof(kb) ~= 'Vector3' then return end
			local h, v = Horizontal.Value / 100, Vertical.Value / 100
			writing = true
			if h <= 0 and v <= 0 then
				root:SetAttribute('NKb', nil)
			else
				root:SetAttribute('NKb', Vector3.new(kb.X * h, kb.Y * v, kb.Z * h))
			end
			writing = false
		end))
		for _, key in {'SKb', 'SKbF', 'SKbN'} do
			Velocity:Clean(root:GetAttributeChangedSignal(key):Connect(function()
				if Horizontal.Value <= 0 and Vertical.Value <= 0 and root:GetAttribute(key) ~= nil then
					root:SetAttribute(key, nil)
				end
			end))
		end
	end

	Velocity = vape.Categories.Combat:CreateModule({
		Name = 'Velocity',
		Function = function(callback)
			if callback then
				Velocity:Clean(entitylib.Events.LocalAdded:Connect(watch))
				if entitylib.isAlive then
					watch(entitylib.character)
				end
			end
		end,
		Tooltip = 'Reduces knockback taken'
	})
	Horizontal = Velocity:CreateSlider({
		Name = 'Horizontal',
		Min = 0,
		Max = 100,
		Default = 0,
		Suffix = '%'
	})
	Vertical = Velocity:CreateSlider({
		Name = 'Vertical',
		Min = 0,
		Max = 100,
		Default = 0,
		Suffix = '%'
	})
end)

run(function()
	local Aimbot
	local Targets
	local Range
	local Fov
	local ShowFov
	local AimSpeed
	local Melee
	local Projectiles
	local PriorityMode
	local util, combat = tribes.Util, tribes.Combat
	local cameraApi = (util and util.Camera and util.Camera()) or tribes.Camera
	local locked
	local lookLocked = false
	local BIND = 'AetherTribesAimbot'

	local overlay = Instance.new('ScreenGui')
	overlay.Name = 'AetherAimbotFov'
	overlay.IgnoreGuiInset = true
	overlay.ResetOnSpawn = false
	overlay.DisplayOrder = 501
	overlay:SetAttribute('NYX', true)
	overlay.Parent = lplr.PlayerGui
	vape:Clean(overlay)
	local circle = Instance.new('Frame')
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.BackgroundTransparency = 1
	circle.Visible = false
	circle.Parent = overlay
	Instance.new('UICorner', circle).CornerRadius = UDim.new(1, 0)
	Instance.new('UIStroke', circle).Color = Color3.new(1, 1, 1)

	local function eligible(model, root, center)
		if not gameapi.Enemy(model, Targets) then return nil end
		local head = model:FindFirstChild('Head')
		if not (head and head:IsA('BasePart')) or (head.Position - root.Position).Magnitude > Range.Value then return nil end
		local screen, visible = gameCamera:WorldToViewportPoint(head.Position)
		if not visible or screen.Z <= 0 then return nil end
		local pixels = (Vector2.new(screen.X, screen.Y) - center).Magnitude
		if pixels > Fov.Value then return nil end
		if Targets.Walls.Enabled and not gameapi.Clear(gameCamera.CFrame.Position, head.Position, model) then return nil end
		return head, pixels
	end

	local function releaseLook()
		if lookLocked then
			pcall(cameraApi.PopLookLock, BIND)
			lookLocked = false
		end
	end

	local function update(dt)
		local center = inputService.MouseBehavior == Enum.MouseBehavior.LockCenter and gameCamera.ViewportSize * 0.5 or gameapi.Cursor()
		circle.Visible = ShowFov.Enabled
		circle.Position = UDim2.fromOffset(center.X, center.Y)
		circle.Size = UDim2.fromOffset(Fov.Value * 2, Fov.Value * 2)
		local root = entitylib.isAlive and entitylib.character.RootPart
		local tool, _, kind, tuning = gameapi.Tool()
		local allowed = kind and ((Melee.Enabled and combat.IsMelee(kind)) or (Projectiles.Enabled and combat.FiresProjectile(kind)))
		if gameapi.Options.AutoKilling or not root or not allowed then
			locked = nil
			releaseLook()
			return
		end

		local head
		if PriorityMode.Enabled and locked then
			head = eligible(locked, root, center)
		end
		if not head then
			locked = nil
			local closest = Fov.Value
			for _, model in util.Targets() do
				local part, pixels = eligible(model, root, center)
				if part and pixels < closest then
					closest, locked, head = pixels, model, part
				end
			end
		end
		if not head then
			releaseLook()
			return
		end
		if not lookLocked then
			pcall(cameraApi.PushLookLock, BIND)
			lookLocked = true
		end
		local ent = entitylib.getEntity(locked)
		if ent then
			targetinfo.Targets[ent] = tick() + 1
		end

		local current = gameCamera.CFrame
		local aimPoint = head.Position
		if tool and combat.FiresProjectile(kind) then
			local origin = util.ShotOrigin(tool, 'Muzzle')
			local shot = gameapi.ShotProfile(tool, kind, tuning)
			local predicted = typeof(origin) == 'Vector3' and shot and gameapi.Aim(origin, head, shot.speed, shot.gravity, false)
			if predicted then
				aimPoint = origin + predicted * (head.Position - origin).Magnitude
			end
		end
		if (aimPoint - current.Position).Magnitude < 0.01 then return end
		local alpha = 1 - math.exp(-AimSpeed.Value * math.clamp(dt, 0, 0.1) * 4.5)
		local result = current:Lerp(CFrame.lookAt(current.Position, aimPoint), alpha)
		gameCamera.CFrame = result
		local direction = result.LookVector
		pcall(cameraApi.SetLook, math.atan2(-direction.X, -direction.Z), math.asin(math.clamp(direction.Y, -1, 1)))
	end

	Aimbot = vape.Categories.Combat:CreateModule({
		Name = 'Aimbot',
		Function = function(callback)
			runService:UnbindFromRenderStep(BIND)
			locked = nil
			releaseLook()
			circle.Visible = false
			if callback then
				if not cameraApi then
					notif('Aimbot', 'The game camera was not found.', 5, 'warning')
					return
				end
				runService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 2, update)
				Aimbot:Clean(function()
					runService:UnbindFromRenderStep(BIND)
					releaseLook()
					circle.Visible = false
				end)
			end
		end,
		Tooltip = 'Turns your aim onto enemy heads near the crosshair'
	})
	Targets = Aimbot:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})
	Range = Aimbot:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 150,
		Default = 100,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Fov = Aimbot:CreateSlider({
		Name = 'FOV',
		Min = 10,
		Max = 500,
		Default = 120,
		Suffix = 'px'
	})
	AimSpeed = Aimbot:CreateSlider({
		Name = 'Aim speed',
		Min = 1,
		Max = 20,
		Default = 8
	})
	ShowFov = Aimbot:CreateToggle({
		Name = 'Show FOV',
		Default = true
	})
	PriorityMode = Aimbot:CreateToggle({
		Name = 'Priority mode',
		Function = function()
			locked = nil
		end,
		Tooltip = 'Stays on one enemy until they die or leave the circle'
	})
	Melee = Aimbot:CreateToggle({
		Name = 'Melee',
		Default = true
	})
	Projectiles = Aimbot:CreateToggle({
		Name = 'Projectiles',
		Default = true
	})
end)

run(function()
	local GunMods
	local util, combat = tribes.Util, tribes.Combat
	local cameraApi = (util and util.Camera and util.Camera()) or tribes.Camera
	local activeShot

	local Remove

	local function active(option)
		return GunMods and GunMods.Enabled and Remove and Remove:Has(option)
	end

	local function resetRecoil()
		if not active('Recoil') or type(cameraApi) ~= 'table' then return end
		local spring = cameraApi.SlowRecoil
		if type(spring) == 'table' and type(spring.Snap) == 'function' then
			pcall(spring.Snap, spring, Vector3.zero)
		end
		pcall(function()
			cameraApi.SlowRecoilStay = Vector3.zero
		end)
	end

	local function block(tab, key, option)
		gameapi.Patch(tab, key, function(original)
			return function(...)
				if active(option()) then return end
				return original(...)
			end
		end)
	end
	block(util, 'Recoil', function() return 'Recoil' end)
	block(util, 'RecoilSlow', function() return 'Recoil' end)
	block(util, 'Shake', function() return 'Shake' end)
	block(tribes.Hud, 'Kick', function() return 'Recoil' end)
	gameapi.Patch(tribes.Poses, 'Kick', function(original)
		return function(char, ...)
			if active('Recoil') and char == lplr.Character then return end
			return original(char, ...)
		end
	end)

	local function compensate(spread, goal, degrees, seed)
		if typeof(goal) ~= 'Vector3' or goal.Magnitude < 0.001 then return nil end
		goal = goal.Unit
		local candidate = goal
		for _ = 1, 14 do
			local result = spread(candidate, degrees, seed, 0)
			if typeof(result) ~= 'Vector3' then return nil end
			if result:Dot(goal) >= 0.9999999 then return candidate end
			local adjusted = candidate + (goal - result)
			if adjusted.Magnitude < 0.001 then return nil end
			candidate = adjusted.Unit
		end
		return nil
	end

	gameapi.Patch(combat, 'SpreadDir', function(original)
		return function(direction, degrees, seed, index)
			local shot = activeShot
			if shot and index == 0 and type(degrees) == 'number' and degrees > 0 and typeof(direction) == 'Vector3' then
				local corrected = compensate(original, direction, degrees, seed)
				if corrected then
					shot.Original, shot.Corrected, shot.Seed = direction, corrected, seed
					return original(corrected, degrees, seed, index)
				end
			end
			return original(direction, degrees, seed, index)
		end
	end)

	gameapi.Patch(tribes.Gun, 'Fire', function(original)
		return function(self, ...)
			local ctx = self and self.ctx
			if not active('Spread') or self.kind == 'Blunderbuss' or self.kind == 'Crossbow' or type(ctx) ~= 'table' or type(ctx.send) ~= 'function' then
				return original(self, ...)
			end
			local shot = {}
			local nativeSend = ctx.send
			local function send(action, packet, ...)
				if action == 'Shoot' and shot.Corrected and type(packet) == 'table' and type(packet.id) == 'number' and typeof(packet.dir) == 'Vector3' and packet.dir:Dot(shot.Original) >= 0.999999 then
					local nonce = ctx.char and ctx.char:GetAttribute('ShotNonce')
					if combat.SeedFor(packet.id, type(nonce) == 'number' and nonce or 0) == shot.Seed then
						local fixed = table.clone(packet)
						fixed.dir = shot.Corrected
						return nativeSend(action, fixed, ...)
					end
				end
				return nativeSend(action, packet, ...)
			end
			if not pcall(function()
				ctx.send = send
			end) or ctx.send ~= send then
				return original(self, ...)
			end
			local previous = activeShot
			activeShot = shot
			local result = table.pack(pcall(original, self, ...))
			activeShot = previous
			if ctx.send == send then
				ctx.send = nativeSend
			end
			if not result[1] then
				error(result[2], 0)
			end
			return table.unpack(result, 2, result.n)
		end
	end)

	GunMods = vape.Categories.Combat:CreateModule({
		Name = 'GunMods',
		Function = function(callback)
			if callback then
				resetRecoil()
			end
		end,
		Tooltip = 'Removes recoil, shake and spread from guns'
	})
	Remove = GunMods:CreateMultiDropdown({
		Name = 'Remove',
		List = {'Recoil', 'Shake', 'Spread'},
		Default = {'Recoil', 'Shake', 'Spread'},
		Function = function()
			resetRecoil()
		end,
		Tooltip = 'What it removes from guns'
	})
end)

run(function()
	local AutoUpgrade
	local attempted = {}

	AutoUpgrade = vape.Categories.Inventory:CreateModule({
		Name = 'AutoUpgrade',
		Function = function(callback)
			if callback then
				repeat
					local economy = tribes.Economy
					if economy and not inMatch() and economy.ReadyList then
						local ok, ready = pcall(economy.ReadyList)
						if ok and type(ready) == 'table' then
							local now = os.clock()
							for _, item in ready do
								if type(item) == 'string' and now >= (attempted[item] or 0) then
									attempted[item] = now + 1.5
									pcall(economy.Upgrade, item)
									break
								end
							end
						end
					end
					task.wait(0.3)
				until not AutoUpgrade.Enabled
			else
				table.clear(attempted)
			end
		end,
		Tooltip = 'Upgrades your gear in the lobby when ready'
	})
end)

run(function()
	local AutoWeapon
	local MeleeRange
	local RangedRange
	local switchedAt = 0
	local RANGED = {Bow = true, Gun = true, Throw = true}

	local function first(want)
		for _, item in store.tools() do
			if want(item) then return item end
		end
	end

	AutoWeapon = vape.Categories.Inventory:CreateModule({
		Name = 'AutoWeapon',
		Function = function(callback)
			if callback then
				repeat
					local handler, class = store.handler()
					local busy = handler and (handler.drawing or handler.winding or handler.blocking)
					if handler and entitylib.isAlive and inMatch() and canAct() and not busy and tick() - switchedAt > 1 then
						local pos = store.body()
						local dist
						for _, ent in entitylib.List do
							if ent.Targetable and ent.Health > 0 then
								local d = (ent.RootPart.Position - pos).Magnitude
								dist = math.min(dist or d, d)
							end
						end
						local item
						if dist and dist <= MeleeRange.Value and class ~= 'Melee' then
							item = first(function(v) return v.Class == 'Melee' and v.Kind ~= 'Fists' end)
						elseif dist and dist > MeleeRange.Value and dist <= RangedRange.Value and class == 'Melee' then
							item = first(function(v) return RANGED[v.Class] end)
						end
						if item and not item.Held and store.equip(item.Tool) then
							switchedAt = tick()
						end
					end
					task.wait(0.2)
				until not AutoWeapon.Enabled
			end
		end,
		Tooltip = 'Picks melee for close enemies and ranged for far ones'
	})
	MeleeRange = AutoWeapon:CreateSlider({
		Name = 'Melee range',
		Min = 5,
		Max = 30,
		Default = 14,
		Suffix = 'studs',
		Tooltip = 'Uses your melee weapon within this range'
	})
	RangedRange = AutoWeapon:CreateSlider({
		Name = 'Ranged range',
		Min = 20,
		Max = 400,
		Default = 150,
		Suffix = 'studs',
		Tooltip = 'Between the melee range and this you hold your ranged weapon'
	})
end)

run(function()
	local AutoHeal
	local Health
	local Safe
	local SafeRange
	local SwitchBack
	local healingUntil = 0

	local function healer()
		for _, item in store.tools() do
			if item.Kind == 'Herbs' then return item end
		end
	end

	AutoHeal = vape.Categories.Inventory:CreateModule({
		Name = 'AutoHeal',
		Function = function(callback)
			if callback then
				repeat
					local hum = entitylib.isAlive and entitylib.character.Humanoid
					if hum and tick() > healingUntil and inMatch() and canAct() and hum.MaxHealth > 0 and hum.Health / hum.MaxHealth * 100 < Health.Value then
						local clear = true
						if Safe.Enabled then
							local pos = store.body()
							for _, ent in entitylib.List do
								if ent.Targetable and ent.Health > 0 and (ent.RootPart.Position - pos).Magnitude <= SafeRange.Value then
									clear = false
									break
								end
							end
						end
						local item = clear and healer()
						if item then
							local before = not item.Held and tribes.State.tool
							if not item.Held then
								store.equip(item.Tool)
							end
							local deadline = tick() + 1.5
							local handler, class, kind
							repeat
								task.wait(0.05)
								handler, class, kind = store.handler()
							until kind == 'Herbs' or tick() > deadline
							if kind == 'Herbs' then
								pcall(handler.Input, handler, 'Primary', true)
								pcall(handler.Input, handler, 'Primary', false)
								local time = (handler.tuning.healTime or 3) + 0.3
								healingUntil = tick() + time
								if SwitchBack.Enabled and before then
									task.delay(time, function()
										if before.Parent then
											store.equip(before)
										end
									end)
								end
							else
								healingUntil = tick() + 1
							end
						end
					end
					task.wait(0.25)
				until not AutoHeal.Enabled
			end
		end,
		Tooltip = 'Uses your herbs when your health drops'
	})
	Health = AutoHeal:CreateSlider({
		Name = 'Health',
		Min = 5,
		Max = 95,
		Default = 50,
		Suffix = '%',
		Tooltip = 'Heals below this much health'
	})
	Safe = AutoHeal:CreateGroup({
		Name = 'Only when safe',
		Default = true,
		Tooltip = 'Waits until no enemy is close',
	})
	SafeRange = Safe:CreateSlider({
		Name = 'Safe range',
		Min = 5,
		Max = 60,
		Default = 20,
		Suffix = 'studs',
		Darker = true
	})
	SwitchBack = AutoHeal:CreateToggle({
		Name = 'Switch back',
		Default = true,
		Tooltip = 'Switches back to your last item afterwards'
	})
end)

run(function()
	local RingESP
	local Warn
	local holder, ring
	local outside = false

	local function arena()
		local arenas = workspace:FindFirstChild('Arenas')
		local id = lplr.Character and lplr.Character:GetAttribute('MatchId')
		return arenas and type(id) == 'string' and id ~= '' and arenas:FindFirstChild(id)
	end

	RingESP = vape.Categories.Render:CreateModule({
		Name = 'RingESP',
		Function = function(callback)
			if callback then
				holder = Instance.new('Part')
				holder.Anchored = true
				holder.CanCollide = false
				holder.CanQuery = false
				holder.CanTouch = false
				holder.Transparency = 1
				holder.Size = Vector3.one
				holder.Parent = gameCamera
				ring = Instance.new('CylinderHandleAdornment')
				ring.Height = 40
				ring.AlwaysOnTop = false
				ring.Transparency = 0.6
				ring.Adornee = holder
				ring.Parent = holder
				repeat
					local a = arena()
					local radius = a and a:GetAttribute('RingRadius')
					if type(radius) == 'number' and radius > 1 and entitylib.isAlive then
						local centre = Vector3.new(a:GetAttribute('RingCenterX') or 0, store.body().Y, a:GetAttribute('RingCenterZ') or 0)
						holder.CFrame = CFrame.new(centre) * CFrame.Angles(math.rad(90), 0, 0)
						if ring.Radius ~= radius then
							ring.Radius = radius
							ring.InnerRadius = math.max(0, radius - 0.6)
						end
						local flat = (store.body() - centre) * Vector3.new(1, 0, 1)
						local out = flat.Magnitude > radius
						ring.Color3 = out and Color3.fromRGB(255, 70, 70) or Color3.fromRGB(255, 170, 60)
						ring.Visible = true
						if out and not outside and Warn.Enabled then
							notif('RingESP', 'You are outside the ring', 3, 'warning')
						end
						outside = out
					else
						ring.Visible = false
						outside = false
					end
					task.wait(0.2)
				until not RingESP.Enabled
			else
				if holder then
					holder:Destroy()
				end
				holder, ring, outside = nil, nil, false
			end
		end,
		Tooltip = 'Shows the ring of fire and warns you when outside it'
	})
	Warn = RingESP:CreateToggle({
		Name = 'Warn outside',
		Default = true
	})
end)

run(function()
	local ProjectileESP
	local Color
	local Danger
	local pool, live = {}, {}
	local SEGMENTS = 12
	local STEP = 0.1

	local function line()
		local seg = table.remove(pool)
		if not seg then
			seg = Instance.new('LineHandleAdornment')
			seg.Thickness = 3
			seg.AlwaysOnTop = true
			seg.ZIndex = 0
			seg.Adornee = workspace.Terrain
		end
		seg.Parent = vape.gui
		return seg
	end

	local function free(shot)
		for _, seg in shot.Lines do
			seg.Parent = nil
			table.insert(pool, seg)
		end
		table.clear(shot.Lines)
	end

	ProjectileESP = vape.Categories.Render:CreateModule({
		Name = 'ProjectileESP',
		Function = function(callback)
			if callback then
				ProjectileESP:Clean(vapeEvents.EnemyShot.Event:Connect(function(shooter, origin, velocity, gravity)
					if not isEnemy(shooter) or #live >= 20 then return end
					local shot = {Lines = {}, Until = tick() + SEGMENTS * STEP}
					local close = false
					local body = entitylib.isAlive and store.body()
					local last = origin
					for i = 1, SEGMENTS do
						local t = i * STEP
						local point = origin + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
						if body and (point - body).Magnitude < 5 then
							close = true
						end
						local seg = line()
						local dir = point - last
						seg.CFrame = CFrame.lookAt(last, point)
						seg.Length = dir.Magnitude
						table.insert(shot.Lines, seg)
						last = point
					end
					local hue = close and Danger or Color
					for _, seg in shot.Lines do
						seg.Color3 = Color3.fromHSV(hue.Hue, hue.Sat, hue.Value)
					end
					table.insert(live, shot)
				end))
				repeat
					local now = tick()
					for i = #live, 1, -1 do
						if now > live[i].Until then
							free(live[i])
							table.remove(live, i)
						end
					end
					task.wait(0.1)
				until not ProjectileESP.Enabled
			else
				for _, shot in live do
					free(shot)
				end
				table.clear(live)
			end
		end,
		Tooltip = 'Shows the path of enemy shots'
	})
	Color = ProjectileESP:CreateColorSlider({
		Name = 'Colour',
		DefaultHue = 0.12
	})
	Danger = ProjectileESP:CreateColorSlider({
		Name = 'Danger colour',
		DefaultHue = 0
	})
end)

run(function()
	local NameTags
	local Targets
	local Color
	local Background
	local Stroke
	local DisplayName
	local Health
	local Distance
	local Equipment
	local DrawingToggle
	local Scale
	local FontOption
	local Teammates
	local DistanceCheck
	local DistanceLimit
	local getfontsize = vape.Libraries.getfontsize
	local Strings, Sizes, Reference = {}, {}, {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	vape:Clean(Folder)
	local methodused
	local weaponIcon, weaponRedraw

	local function removeTags(str)
		str = str:gsub('<br%s*/>', '\n')
		return (str:gsub('<[^<>]->', ''))
	end

	local function iconDrawer()
		if weaponIcon then return weaponIcon, weaponRedraw end
		pcall(function()
			local module = lplr.PlayerScripts.UI.WeaponIcon
			if getloadedmodules and not table.find(getloadedmodules(), module) then return end
			local init = require(module).Init
			weaponIcon = debug.getupvalue(init, 5)
			weaponRedraw = debug.getupvalue(debug.getupvalue(weaponIcon, 3), 8)
		end)
		return weaponIcon, weaponRedraw
	end

	local function getInventory(entity, match)
		local id = type(entity) == 'string' and entity or entity.Character:GetAttribute('CombatantId')
		match = match or (tribes.UIState and tribes.UIState.Match)
		if not (match and match.teams) then return nil end
		for _, team in match.teams do
			for _, member in team.members do
				if member.id == id and member.loadout then
					local items = table.clone(member.loadout.items or {})
					if member.loadout.armor then
						table.insert(items, 1, member.loadout.armor)
					end
					return items
				end
			end
		end
	end

	local function sameList(a, b)
		if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
		if #a ~= #b then return false end
		for i = 1, #a do
			if a[i] ~= b[i] then return false end
		end
		return true
	end

	local function nameOf(entity, rich)
		local text = entity.Player and whitelist:tag(entity.Player, true, rich)..(DisplayName.Enabled and entity.Player.DisplayName or entity.Player.Name) or entity.Character.Name
		if Health.Enabled then
			if rich then
				local healthColor = Color3.fromHSV(math.clamp(entity.Health / entity.MaxHealth, 0, 1) / 2.5, 0.89, 0.75)
				text ..= ' <font color="#'..healthColor:ToHex()..'">'..math.round(entity.Health)..'</font>'
			else
				text ..= ' '..math.round(entity.Health)
			end
		end
		if Distance.Enabled then
			text = (rich and '<font color="#55ff55">[</font><font color="#ffffff">%s</font><font color="#55ff55">]</font> ' or '[%s] ')..text
		end
		return text
	end

	local function skip(entity)
		if not Targets.Players.Enabled and entity.Player then return true end
		if not Targets.NPCs.Enabled and entity.NPC then return true end
		return Teammates.Enabled and not entity.Targetable and not entity.Friend
	end

	local Added = {
		Normal = function(entity)
			if skip(entity) then return end
			if vape.ThreadFix then
				setthreadidentity(8)
			end
			Strings[entity] = nameOf(entity, true)
			local nametag = Instance.new('TextLabel')
			nametag.TextSize = 14 * Scale.Value
			nametag.FontFace = FontOption.Value
			local size = getfontsize(removeTags(Strings[entity]), nametag.TextSize, nametag.FontFace, Vector2.new(100000, 100000))
			nametag.Name = entity.Player and entity.Player.Name or entity.Character.Name
			nametag.Size = UDim2.fromOffset(size.X + 8, size.Y + 7)
			nametag.AnchorPoint = Vector2.new(0.5, 1)
			nametag.BackgroundColor3 = Color3.new()
			nametag.BackgroundTransparency = Background.Value
			nametag.TextStrokeTransparency = Stroke.Value
			nametag.BorderSizePixel = 0
			nametag.Visible = false
			nametag.Text = Strings[entity]
			nametag.TextColor3 = entitylib.getEntityColor(entity) or Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
			nametag.RichText = true
			nametag.Parent = Folder

			local inv = Equipment.Enabled and getInventory(entity)
			local drawer, redraw = iconDrawer()
			if inv and drawer and redraw then
				pcall(function()
					local old = debug.getupvalue(redraw, 1)
					debug.setupvalue(redraw, 1, {})
					local holder = Instance.new('Frame')
					holder.AnchorPoint = Vector2.new(0.5, 0)
					holder.BackgroundTransparency = 1
					holder.Position = UDim2.fromScale(0.5, 0)
					holder.Size = UDim2.fromOffset(#inv * 30, 0)
					holder.Parent = nametag
					for i, item in inv do
						local icon = Instance.new('Frame')
						icon.BackgroundTransparency = 1
						icon.Position = UDim2.fromOffset(-30 + i * 30, -30)
						icon.Size = UDim2.fromOffset(30, 30)
						icon.Parent = workspace
						drawer(icon, {id = item, opts = {glow = false, outline = false}})
						task.defer(function()
							icon.Parent = holder
						end)
					end
					debug.setupvalue(redraw, 1, old)
				end)
				if vape.ThreadFix then
					setthreadidentity(8)
				end
			end
			Reference[entity] = nametag
		end,
		Drawing = function(entity)
			if skip(entity) then return end
			local nametag = {}
			nametag.BG = Drawing.new('Square')
			nametag.BG.Filled = true
			nametag.BG.Transparency = 1 - Background.Value
			nametag.BG.Color = Color3.new()
			nametag.BG.ZIndex = 1
			nametag.Text = Drawing.new('Text')
			nametag.Text.Size = 15 * Scale.Value
			nametag.Text.Font = 0
			nametag.Text.ZIndex = 2
			Strings[entity] = nameOf(entity, false)
			nametag.Text.Text = Strings[entity]
			nametag.Text.Color = entitylib.getEntityColor(entity) or Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
			nametag.BG.Size = Vector2.new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
			Reference[entity] = nametag
		end
	}

	local Removed = {
		Normal = function(entity)
			local v = Reference[entity]
			if v then
				Reference[entity], Strings[entity], Sizes[entity] = nil, nil, nil
				v:Destroy()
			end
		end,
		Drawing = function(entity)
			local v = Reference[entity]
			if v then
				Reference[entity], Strings[entity], Sizes[entity] = nil, nil, nil
				for _, obj in v do
					pcall(function()
						obj.Visible = false
						obj:Remove()
					end)
				end
			end
		end
	}

	local Updated = {
		Normal = function(entity)
			local nametag = Reference[entity]
			if not nametag then return end
			Sizes[entity] = nil
			Strings[entity] = nameOf(entity, true)
			local size = getfontsize(removeTags(Strings[entity]), nametag.TextSize, nametag.FontFace, Vector2.new(100000, 100000))
			nametag.Size = UDim2.fromOffset(size.X + 8, size.Y + 7)
			nametag.Text = Strings[entity]
		end,
		Drawing = function(entity)
			local nametag = Reference[entity]
			if not nametag then return end
			Sizes[entity] = nil
			Strings[entity] = nameOf(entity, false)
			nametag.Text.Text = Distance.Enabled and entitylib.isAlive and string.format(Strings[entity], math.floor((entitylib.character.RootPart.Position - entity.RootPart.Position).Magnitude)) or Strings[entity]
			nametag.BG.Size = Vector2.new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
			nametag.Text.Color = entitylib.getEntityColor(entity) or Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		end
	}

	local ColorFunc = {
		Normal = function(hue, sat, val)
			local color = Color3.fromHSV(hue, sat, val)
			for entity, v in Reference do
				v.TextColor3 = entitylib.getEntityColor(entity) or color
			end
		end,
		Drawing = function(hue, sat, val)
			local color = Color3.fromHSV(hue, sat, val)
			for entity, v in Reference do
				v.Text.Color = entitylib.getEntityColor(entity) or color
			end
		end
	}

	local function outOfRange(entity)
		if not DistanceCheck.Enabled then return false end
		local distance = entitylib.isAlive and (entitylib.character.RootPart.Position - entity.RootPart.Position).Magnitude or math.huge
		return distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax
	end

	local Loop = {
		Normal = function()
			for entity, nametag in Reference do
				local headPos, headVis = gameCamera:WorldToViewportPoint(entity.RootPart.Position + Vector3.new(0, entity.HipHeight + 1, 0))
				headVis = headVis and not outOfRange(entity)
				if nametag.Visible ~= headVis then
					nametag.Visible = headVis
				end
				if headVis then
					if Distance.Enabled then
						local mag = entitylib.isAlive and math.floor((entitylib.character.RootPart.Position - entity.RootPart.Position).Magnitude) or 0
						if Sizes[entity] ~= mag then
							nametag.Text = string.format(Strings[entity], mag)
							local size = getfontsize(removeTags(nametag.Text), nametag.TextSize, nametag.FontFace, Vector2.new(100000, 100000))
							nametag.Size = UDim2.fromOffset(size.X + 8, size.Y + 7)
							Sizes[entity] = mag
						end
					end
					nametag.Position = UDim2.fromOffset(headPos.X, headPos.Y)
				end
			end
		end,
		Drawing = function()
			for entity, nametag in Reference do
				local headPos, headVis = gameCamera:WorldToViewportPoint(entity.RootPart.Position + Vector3.new(0, entity.HipHeight + 1, 0))
				headVis = headVis and not outOfRange(entity)
				nametag.Text.Visible = headVis
				nametag.BG.Visible = headVis
				if headVis then
					if Distance.Enabled then
						local mag = entitylib.isAlive and math.floor((entitylib.character.RootPart.Position - entity.RootPart.Position).Magnitude) or 0
						if Sizes[entity] ~= mag then
							nametag.Text.Text = string.format(Strings[entity], mag)
							nametag.BG.Size = Vector2.new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
							Sizes[entity] = mag
						end
					end
					nametag.BG.Position = Vector2.new(headPos.X - nametag.BG.Size.X / 2, headPos.Y - nametag.BG.Size.Y)
					nametag.Text.Position = nametag.BG.Position + Vector2.new(4, 3)
				end
			end
		end
	}

	local function rebuild()
		if NameTags.Enabled then
			NameTags:Toggle()
			NameTags:Toggle()
		end
	end

	NameTags = vape.Categories.Render:CreateModule({
		Name = 'NameTags',
		Function = function(callback)
			if callback then
				methodused = DrawingToggle.Enabled and 'Drawing' or 'Normal'
				NameTags:Clean(entitylib.Events.EntityRemoved:Connect(Removed[methodused]))
				local function add(entity)
					if Reference[entity] then
						Removed[methodused](entity)
					end
					Added[methodused](entity)
				end
				for _, entity in entitylib.List do
					add(entity)
				end
				NameTags:Clean(entitylib.Events.EntityAdded:Connect(add))

				local remote = Equipment.Enabled and replicatedStorage:FindFirstChild('Remotes') and replicatedStorage.Remotes:FindFirstChild('MatchState')
				if remote then
					local match = tribes.UIState and tribes.UIState.Match
					NameTags:Clean(remote.OnClientEvent:Connect(function(newMatch)
						if match and match.teams then
							for _, team in match.teams do
								for _, member in team.members do
									if not sameList(getInventory(member.id, match), getInventory(member.id, newMatch)) then
										for _, entity in entitylib.List do
											if entity.Character:GetAttribute('CombatantId') == member.id then
												add(entity)
												break
											end
										end
									end
								end
							end
						end
						match = newMatch
					end))
				end

				NameTags:Clean(entitylib.Events.EntityUpdated:Connect(Updated[methodused]))
				for _, entity in entitylib.List do
					Updated[methodused](entity)
				end
				NameTags:Clean(vape.Categories.Friends.ColorUpdate.Event:Connect(function()
					ColorFunc[methodused](Color.Hue, Color.Sat, Color.Value)
				end))
				NameTags:Clean(runService.RenderStepped:Connect(Loop[methodused]))
			elseif methodused then
				for entity in table.clone(Reference) do
					Removed[methodused](entity)
				end
			end
		end,
		Tooltip = 'Shows nametags through walls, with each player\'s loadout'
	})
	Targets = NameTags:CreateTargets({
		Players = true,
		Function = rebuild
	})
	FontOption = NameTags:CreateFont({
		Name = 'Font',
		Blacklist = 'Arial',
		Function = rebuild
	})
	Color = NameTags:CreateColorSlider({
		Name = 'Player Color',
		Function = function(hue, sat, val)
			if NameTags.Enabled and ColorFunc[methodused] then
				ColorFunc[methodused](hue, sat, val)
			end
		end
	})
	Scale = NameTags:CreateSlider({
		Name = 'Scale',
		Function = rebuild,
		Default = 1,
		Min = 0.1,
		Max = 1.5,
		Decimal = 10
	})
	Background = NameTags:CreateSlider({
		Name = 'Transparency',
		Function = rebuild,
		Default = 0.5,
		Min = 0,
		Max = 1,
		Decimal = 10
	})
	Stroke = NameTags:CreateSlider({
		Name = 'Stroke Transparency',
		Function = rebuild,
		Default = 1,
		Min = 0,
		Max = 1,
		Decimal = 10
	})
	Health = NameTags:CreateToggle({
		Name = 'Health',
		Function = rebuild
	})
	Distance = NameTags:CreateToggle({
		Name = 'Distance',
		Function = rebuild
	})
	Equipment = NameTags:CreateToggle({
		Name = 'Equipment',
		Function = rebuild,
		Tooltip = 'Shows the armour and weapons each player brought to the match'
	})
	DisplayName = NameTags:CreateToggle({
		Name = 'Use Displayname',
		Function = rebuild,
		Default = true
	})
	Teammates = NameTags:CreateToggle({
		Name = 'Priority Only',
		Function = rebuild,
		Default = true,
		Tooltip = 'Hides teammates and anyone you cannot target'
	})
	DrawingToggle = NameTags:CreateToggle({
		Name = 'Drawing',
		Function = rebuild
	})
	DistanceCheck = NameTags:CreateGroup({
		Name = 'Distance Check',
	})
	DistanceLimit = DistanceCheck:CreateTwoSlider({
		Name = 'Player Distance',
		Min = 0,
		Max = 256,
		DefaultMin = 0,
		DefaultMax = 64,
		Darker = true
	})
end)

run(function()
	local TrapESP
	local FillColor
	local FillTransparency
	local Walls
	local Reference = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	vape:Clean(Folder)

	local function added(obj)
		if Reference[obj] then return end
		if vape.ThreadFix then
			setthreadidentity(8)
		end
		local mine = lplr.Character and lplr.Character:GetAttribute('Team') or lplr:GetAttribute('Team')
		if mine ~= nil and obj:GetAttribute('Team') == mine then return end
		local box = Instance.new('BoxHandleAdornment')
		box.AlwaysOnTop = Walls.Enabled
		box.Adornee = obj
		box.Size = Vector3.new(3, 1, 3)
		box.ZIndex = 0
		box.Transparency = FillTransparency.Value
		box.Color3 = Color3.fromHSV(FillColor.Hue, FillColor.Sat, FillColor.Value)
		box.Parent = Folder
		Reference[obj] = box
	end

	local function removed(obj)
		local box = Reference[obj]
		if box then
			Reference[obj] = nil
			box:Destroy()
		end
	end

	TrapESP = vape.Categories.Render:CreateModule({
		Name = 'TrapESP',
		Function = function(callback)
			if callback then
				TrapESP:Clean(collectionService:GetInstanceAddedSignal('BearTrap'):Connect(added))
				TrapESP:Clean(collectionService:GetInstanceRemovedSignal('BearTrap'):Connect(removed))
				for _, obj in collectionService:GetTagged('BearTrap') do
					task.spawn(added, obj)
				end
			else
				Folder:ClearAllChildren()
				table.clear(Reference)
			end
		end,
		Tooltip = 'Shows enemy traps through walls'
	})
	FillColor = TrapESP:CreateColorSlider({
		Name = 'Color',
		Function = function(hue, sat, val)
			local color = Color3.fromHSV(hue, sat, val)
			for _, box in Reference do
				box.Color3 = color
			end
		end
	})
	FillTransparency = TrapESP:CreateSlider({
		Name = 'Transparency',
		Min = 0,
		Max = 1,
		Default = 0.5,
		Decimal = 10,
		Function = function(val)
			for _, box in Reference do
				box.Transparency = val
			end
		end
	})
	Walls = TrapESP:CreateToggle({
		Name = 'Render Walls',
		Default = true,
		Function = function(callback)
			for _, box in Reference do
				box.AlwaysOnTop = callback
			end
		end
	})
end)

run(function()
	local AntiSmoke

	gameapi.Patch(tribes.Effects, 'SmokeCloud', function(original)
		return function(...)
			if AntiSmoke and AntiSmoke.Enabled then return end
			return original(...)
		end
	end)
	gameapi.Patch(tribes.Combat, 'SmokeBlocks', function(original)
		return function(...)
			if AntiSmoke and AntiSmoke.Enabled then return false end
			return original(...)
		end
	end)

	AntiSmoke = vape.Categories.Render:CreateModule({
		Name = 'AntiSmoke',
		Function = function(callback)
			if callback then
				local fx = workspace:FindFirstChild('FX')
				for _, object in fx and fx:GetChildren() or {} do
					if object:IsA('BasePart') and object.Name == 'PuffFX' and object:FindFirstChild('Body') and object:FindFirstChild('Low') then
						object:Destroy()
					end
				end
			end
		end,
		Tooltip = 'Hides smoke clouds so you can see through them'
	})
end)

run(function()
	local FreeCursor
	local util = tribes.Util
	local cameraApi = (util and util.Camera and util.Camera()) or tribes.Camera
	local hud = tribes.Hud
	local guiService = game:GetService('GuiService')
	local REASON = 'AetherFreeCursor'
	local CROSSHAIRS = {'Melee', 'Bow', 'Gun', 'Spread', 'Throw', 'Use', 'Dot'}

	local function cursorReady()
		return FreeCursor and FreeCursor.Enabled and not guiService.MenuIsOpen and lplr:GetAttribute('MenuOpen') ~= true and not inputService:GetFocusedTextBox()
	end

	local function updateCrosshair(restore)
		local gui = lplr.PlayerGui:FindFirstChild('CombatHUD')
		local center = gui and gui:FindFirstChild('Center')
		if not (center and hud) then return end
		local style = hud.GetStyle()
		local show = restore or not cursorReady()
		for _, name in CROSSHAIRS do
			local item = center:FindFirstChild(name)
			local visible = show and name == style
			if item and item.Visible ~= visible then
				item.Visible = visible
			end
		end
	end

	gameapi.Patch(util, 'IsMouseUnlocked', function(original)
		return function(...)
			if cursorReady() then return false end
			return original(...)
		end
	end)
	gameapi.Patch(cameraApi, 'GetAimRay', function(original)
		return function(...)
			if cursorReady() then
				local position = inputService:GetMouseLocation()
				return gameCamera:ViewportPointToRay(position.X, position.Y)
			end
			return original(...)
		end
	end)
	gameapi.Patch(hud, 'SetStyle', function(original)
		return function(...)
			local result = original(...)
			if cursorReady() then
				updateCrosshair(false)
			end
			return result
		end
	end)

	local function setUnlocked(enabled)
		if not cameraApi then return end
		if enabled then
			pcall(cameraApi.PushMouseUnlock, REASON)
			updateCrosshair(false)
		else
			pcall(cameraApi.PopMouseUnlock, REASON)
			updateCrosshair(true)
		end
	end

	FreeCursor = vape.Categories.Render:CreateModule({
		Name = 'FreeCursor',
		Function = function(callback)
			setUnlocked(callback)
			if callback then
				FreeCursor:Clean(runService.RenderStepped:Connect(function()
					if cursorReady() then
						updateCrosshair(false)
					end
				end))
				FreeCursor:Clean(inputService.InputBegan:Connect(function(input)
					if input.KeyCode == Enum.KeyCode.V and not inputService:GetFocusedTextBox() then
						pcall(cameraApi.ToggleFirstPerson)
					end
				end))
				FreeCursor:Clean(inputService.InputChanged:Connect(function(input)
					if input.UserInputType ~= Enum.UserInputType.MouseMovement or not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
					pcall(cameraApi.SetLook, cameraApi.GetYaw() - input.Delta.X * 0.003, cameraApi.GetPitch() - input.Delta.Y * 0.003)
				end))
			end
		end,
		Tooltip = 'Frees your cursor from the middle of the screen'
	})
end)

run(function()
	local function statSpoof(name, attribute, includeCharacter)
		local module, slider
		local saved = setmetatable({}, {__mode = 'k'})
		local watched = setmetatable({}, {__mode = 'k'})

		local function apply()
			if not (module and module.Enabled and slider) then return end
			for _, object in {lplr, includeCharacter and lplr.Character or nil} do
				if not saved[object] then
					saved[object] = {Value = object:GetAttribute(attribute)}
				end
				if object:GetAttribute(attribute) ~= slider.Value then
					object:SetAttribute(attribute, slider.Value)
				end
			end
		end

		local function watch(object)
			if not object or watched[object] then return end
			watched[object] = true
			module:Clean(object:GetAttributeChangedSignal(attribute):Connect(function()
				task.defer(apply)
			end))
		end

		module = vape.Categories.Render:CreateModule({
			Name = name,
			Function = function(callback)
				if callback then
					watch(lplr)
					if includeCharacter then
						watch(lplr.Character)
						module:Clean(lplr.CharacterAdded:Connect(function(char)
							watch(char)
							task.defer(apply)
						end))
					end
					apply()
				else
					table.clear(watched)
					for object, record in saved do
						pcall(function()
							if object.Parent and object:GetAttribute(attribute) == slider.Value then
								object:SetAttribute(attribute, record.Value)
							end
						end)
						saved[object] = nil
					end
				end
			end,
			Tooltip = 'Shows a different '..attribute:lower()..' on your own screen only'
		})
		slider = module:CreateSlider({
			Name = 'Value',
			Min = 0,
			Max = 9999,
			Default = 100,
			Function = apply
		})
	end

	statSpoof('StreakSpoof', 'Streak', false)
	statSpoof('LevelSpoof', 'Level', true)
end)

run(function()
	local MatchInfo
	local label

	local function arena()
		local arenas = workspace:FindFirstChild('Arenas')
		local id = lplr.Character and lplr.Character:GetAttribute('MatchId')
		return arenas and type(id) == 'string' and id ~= '' and arenas:FindFirstChild(id)
	end

	MatchInfo = vape.Categories.Legit:CreateModule({
		Name = 'MatchInfo',
		Category = 'Hud',
		Function = function(callback)
			if callback then
				repeat
					local a = arena()
					local text = 'Lobby'
					if a then
						local team = lplr.Character:GetAttribute('Team') == 2 and 2 or 1
						local mine, theirs = a:GetAttribute('Score'..team) or 0, a:GetAttribute('Score'..(3 - team)) or 0
						local left = math.floor(math.max(0, (a:GetAttribute('PhaseEndsAt') or 0) - workspace:GetServerTimeNow()))
						text = string.format('Round %d  %d - %d  %s %d:%02d', math.floor(a:GetAttribute('Round') or 0), math.floor(mine), math.floor(theirs), tostring(a:GetAttribute('Phase') or ''), left // 60, left % 60)
					end
					if label.Text ~= text then
						label.Text = text
					end
					task.wait(0.25)
				until not MatchInfo.Enabled
			end
		end,
		Size = UDim2.fromOffset(220, 41),
		Tooltip = 'Shows the round, the score and the time left'
	})
	MatchInfo:CreateFont({
		Name = 'Font',
		Blacklist = 'Gotham',
		Function = function(val)
			label.FontFace = val
		end
	})
	MatchInfo:CreateColorSlider({
		Name = 'Colour',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			label.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
			label.BackgroundTransparency = 1 - opacity
		end
	})
	label = Instance.new('TextLabel')
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.5
	label.TextSize = 15
	label.Font = Enum.Font.Gotham
	label.Text = 'Lobby'
	label.TextColor3 = Color3.new(1, 1, 1)
	label.BackgroundColor3 = Color3.new()
	label.Parent = MatchInfo.Children
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = label
end)

run(function()
	local EnemyList
	local label

	EnemyList = vape.Categories.Legit:CreateModule({
		Name = 'EnemyList',
		Category = 'Hud',
		Function = function(callback)
			if callback then
				repeat
					local lines = {}
					for _, ent in entitylib.List do
						if ent.Targetable and ent.Character.Parent then
							local char = ent.Character
							local tool = char:FindFirstChildOfClass('Tool')
							local name = ent.Player and ent.Player.DisplayName or char.Name
							table.insert(lines, string.format('%s  %d hp  %d armour  %s', name, math.ceil(ent.Health), char:GetAttribute('Armor') or 0, tool and tool.Name or '-'))
						end
					end
					table.sort(lines)
					local text = #lines > 0 and table.concat(lines, '\n') or 'No enemies'
					if label.Text ~= text then
						label.Text = text
					end
					task.wait(0.25)
				until not EnemyList.Enabled
			end
		end,
		Size = UDim2.fromOffset(260, 66),
		Tooltip = 'Lists each enemy with their health, armour and weapon'
	})
	EnemyList:CreateFont({
		Name = 'Font',
		Blacklist = 'Gotham',
		Function = function(val)
			label.FontFace = val
		end
	})
	EnemyList:CreateColorSlider({
		Name = 'Colour',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			label.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
			label.BackgroundTransparency = 1 - opacity
		end
	})
	label = Instance.new('TextLabel')
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.5
	label.TextSize = 14
	label.Font = Enum.Font.Gotham
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = 'No enemies'
	label.TextColor3 = Color3.new(1, 1, 1)
	label.BackgroundColor3 = Color3.new()
	label.Parent = EnemyList.Children
	local padding = Instance.new('UIPadding')
	padding.PaddingLeft = UDim.new(0, 6)
	padding.Parent = label
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = label
end)

run(function()
	local AutoQueue
	local Delay
	local Notification

	AutoQueue = vape.Categories.Utility:CreateModule({
		Name = 'AutoQueue',
		Function = function(callback)
			if callback then
				AutoQueue:Clean(vapeEvents.MatchEnded.Event:Connect(function()
					if Notification.Enabled and Delay.Value > 0 then
						notif('AutoQueue', string.format('Playing again in %.1f seconds', Delay.Value), Delay.Value)
					end
					task.delay(Delay.Value, function()
						if not AutoQueue.Enabled then return end
						local remote = replicatedStorage:FindFirstChild('Remotes') and replicatedStorage.Remotes:FindFirstChild('QueueAction')
						if remote then
							pcall(remote.InvokeServer, remote, 'PlayAgain')
						end
					end)
				end))
			end
		end,
		Tooltip = 'Queues for the next match when one ends'
	})
	Delay = AutoQueue:CreateSlider({
		Name = 'Delay',
		Min = 0,
		Max = 10,
		Default = 1,
		Decimal = 10,
		Suffix = 's'
	})
	Notification = AutoQueue:CreateToggle({
		Name = 'Notification',
		Default = true
	})
end)

run(function()
	local AutoSkip
	local Words
	local Delay
	local buttons = setmetatable({}, {__mode = 'k'})
	local pressedAt = setmetatable({}, {__mode = 'k'})
	local playerGui = lplr:WaitForChild('PlayerGui', 10)

	local function matches(button)
		local texts = {button.Name}
		if button:IsA('TextButton') then
			table.insert(texts, button.Text)
		end
		for _, child in button:GetChildren() do
			if child:IsA('TextLabel') then
				table.insert(texts, child.Text)
			end
		end
		for _, text in texts do
			local lower = string.lower(text)
			for _, word in Words.ListEnabled do
				if word ~= '' and lower:find(string.lower(word), 1, true) then
					return true
				end
			end
		end
		return false
	end

	local function shown(button)
		local node = button
		while node and node ~= playerGui do
			if node:IsA('GuiObject') and not node.Visible then return false end
			if node:IsA('LayerCollector') and not node.Enabled then return false end
			node = node.Parent
		end
		return node == playerGui
	end

	local function press(button)
		local fired = false
		if getconnections then
			for _, signal in {button.Activated, button.MouseButton1Click, button.MouseButton1Down} do
				local ok, conns = pcall(getconnections, signal)
				for _, conn in ok and conns or {} do
					if pcall(conn.Fire, conn) then
						fired = true
					end
				end
				if fired then return true end
			end
		end
		if firesignal then
			fired = pcall(firesignal, button.Activated) or pcall(firesignal, button.MouseButton1Click)
		end
		return fired
	end

	local function consider(obj)
		if not obj:IsA('GuiButton') or obj:IsDescendantOf(vape.gui) then return end
		if matches(obj) then
			buttons[obj] = true
		end
	end

	AutoSkip = vape.Categories.Utility:CreateModule({
		Name = 'AutoSkip',
		Function = function(callback)
			if callback then
				if not playerGui then return end
				table.clear(buttons)
				for _, obj in playerGui:GetDescendants() do
					consider(obj)
				end
				AutoSkip:Clean(playerGui.DescendantAdded:Connect(function(obj)
					if obj:IsA('GuiButton') then
						task.defer(consider, obj)
					elseif obj:IsA('TextLabel') and obj.Parent and obj.Parent:IsA('GuiButton') then
						task.defer(consider, obj.Parent)
					end
				end))
				repeat
					local now = tick()
					for button in buttons do
						if not button.Parent then
							buttons[button] = nil
						elseif shown(button) and now - (pressedAt[button] or 0) > 0.5 then
							pressedAt[button] = now
							task.delay(Delay.Value, function()
								if AutoSkip.Enabled and button.Parent and shown(button) then
									press(button)
								end
							end)
						end
					end
					task.wait(0.2)
				until not AutoSkip.Enabled
			end
		end,
		Tooltip = 'Skips the chest screens after a match'
	})
	Words = AutoSkip:CreateTextList({
		Name = 'Words',
		Default = {'skip'},
		Tooltip = 'Text to look for on buttons',
		Function = function()
			if AutoSkip.Enabled and playerGui then
				table.clear(buttons)
				for _, obj in playerGui:GetDescendants() do
					consider(obj)
				end
			end
		end
	})
	Delay = AutoSkip:CreateSlider({
		Name = 'Delay',
		Min = 0,
		Max = 3,
		Default = 0.3,
		Decimal = 10,
		Suffix = 's',
		Tooltip = 'How long a skip button is shown before it is pressed'
	})
end)

run(function()
	local AutoToxic
	local GG, GGDelay
	local TrollTriggers
	local trollCooldown = 0
	local dead = false
	local Toggles, Actions, Lists, Emotes, Delays, said = {}, {}, {}, {}, {}, {}
	local presets = {}
	local myId = 'p'..lplr.UserId

	local function doSend(text, delay)
		if not text or text == '' then return end
		local wait = delay and delay.Value or 0
		local function push()
			local channel = textChatService.ChatInputBarConfiguration.TargetTextChannel
			if not channel then return end
			local ok, free = pcall(textChatService.CanUserChatAsync, textChatService, lplr.UserId)
			if not ok or free then
				channel:SendAsync(text)
			elseif presets[text] or presets[text == 'gg' and 'Good game' or 'So close'] then
				channel:SendPresetAsync(presets[text] or presets[text == 'gg' and 'Good game' or 'So close'])
			end
		end
		if wait > 0 then
			task.delay(wait, function() pcall(push) end)
		else
			task.spawn(pcall, push)
		end
	end

	local DEFAULT_EMOTES = {'wave', 'point', 'dance', 'dance2', 'dance3', 'laugh', 'cheer'}
	local function emoteList()
		local list = {'None'}
		pcall(function()
			local hum = lplr.Character and lplr.Character:FindFirstChildOfClass('Humanoid')
			local description = hum and hum:FindFirstChildOfClass('HumanoidDescription')
			for name in description and description:GetEmotes() or {} do
				table.insert(list, name)
			end
		end)
		for _, name in DEFAULT_EMOTES do
			if not table.find(list, name) then
				table.insert(list, name)
			end
		end
		return list
	end
	local function playEmote(name)
		local character = lplr.Character
		local hum = character and character:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then return end
		local ok, played = pcall(hum.PlayEmote, hum, name)
		if ok and played then return end
		local animate = character:FindFirstChild('Animate')
		local bindable = animate and animate:FindFirstChild('PlayEmote')
		if bindable then
			pcall(bindable.Invoke, bindable, name)
		end
	end

	local function emote(name)
		local choice = Emotes[name] and Emotes[name].Value
		if not choice or choice == 'None' then return end
		task.delay(Delays[name].Value, function()
			local deadline = tick() + 10
			while not entitylib.isAlive and tick() < deadline do
				task.wait(0.25)
			end
			pcall(playEmote, choice)
		end)
	end

	local function message(name, obj, default)
		local tab = Lists[name].ListEnabled
		local custommsg = #tab > 0 and tab[math.random(1, #tab)] or default
		if not custommsg then return end
		for _ = 1, #tab > 1 and 8 or 0 do
			if custommsg ~= said[name] then break end
			custommsg = tab[math.random(1, #tab)]
		end
		said[name] = custommsg
		doSend((custommsg:gsub('<obj>', obj or '')), Delays[name])
	end

	local function trigger(name, obj, default)
		if not Toggles[name].Enabled then return end
		local action = Actions[name].Value
		if action ~= 'Emote' then
			message(name, obj, default)
		end
		if action ~= 'Message' then
			emote(name)
		end
	end

	AutoToxic = vape.Categories.Utility:CreateModule({
		Name = 'AutoToxic',
		Function = function(callback)
			if callback then
				dead = false
				AutoToxic:Clean(entitylib.Events.LocalAdded:Connect(function()
					dead = false
				end))

				AutoToxic:Clean(vapeEvents.Elimination.Event:Connect(function(data)
					if data.victimId == myId then
						if not dead and data.killerId and data.killerId ~= myId then
							dead = true
							trigger('Death', data.killerName, 'my gaming chair subscription expired :( | <obj>')
						end
					elseif data.killerId == myId then
						trigger('Kill', data.victimName, 'vxp on top | <obj>')
					end
				end))
				AutoToxic:Clean(vapeEvents.MatchEnded.Event:Connect(function(won)
					if GG.Enabled then
						doSend('gg', GGDelay)
					end
					if won then
						trigger('Win', nil, 'yall garbage')
					end
				end))

				local function handleIncoming(speakerName, text, speakerUserId)
					if not Toggles.Troll.Enabled or not text or text == '' then return end
					if speakerUserId and speakerUserId == lplr.UserId then return end
					if speakerName and speakerName == lplr.Name then return end
					if tick() < trollCooldown then return end
					local lower = text:lower()
					for _, phrase in TrollTriggers.ListEnabled do
						if phrase ~= '' and lower:find(phrase:lower(), 1, true) then
							trollCooldown = tick() + 6
							task.spawn(trigger, 'Troll', speakerName, 'mad cause bad | <obj>')
							break
						end
					end
				end

				if textChatService.ChatVersion == Enum.ChatVersion.TextChatService then
					AutoToxic:Clean(textChatService.MessageReceived:Connect(function(msg)
						local src = msg.TextSource
						handleIncoming(src and src.Name, msg.Text, src and src.UserId)
					end))
				else
					pcall(function()
						AutoToxic:Clean(replicatedStorage.DefaultChatSystemChatEvents.OnMessageDoneFiltering.OnClientEvent:Connect(function(data)
							if type(data) == 'table' then
								handleIncoming(data.FromSpeaker, data.Message, nil)
							end
						end))
					end)
				end
			end
		end,
		Tooltip = 'Sends a message or plays an emote after a certain action'
	})

	local function refresh(key)
		local toggle, action = Toggles[key], Actions[key]
		local on = toggle and toggle.Enabled
		local value = action and action.Value or 'Message'
		if action then action.Object.Visible = on end
		if Lists[key] then Lists[key].Object.Visible = on and value ~= 'Emote' end
		if Emotes[key] then Emotes[key].Object.Visible = on and value ~= 'Message' end
		if Delays[key] then Delays[key].Object.Visible = on end
		if key == 'Troll' and TrollTriggers then TrollTriggers.Object.Visible = on end
	end

	local function event(key, label, tooltip, extra)
		Toggles[key] = AutoToxic:CreateToggle({
			Name = label..' ',
			Tooltip = tooltip,
			Function = function()
				refresh(key)
			end
		})
		if extra then extra() end
		Actions[key] = AutoToxic:CreateDropdown({
			Name = label..' Action',
			List = {'Message', 'Emote', 'Both'},
			Default = 'Message',
			Darker = true,
			Visible = false,
			Tooltip = 'Message - sends a random line from the list\nEmote - plays the chosen emote\nBoth - does both',
			Function = function()
				refresh(key)
			end
		})
		Emotes[key] = AutoToxic:CreateDropdown({
			Name = label..' Emote',
			List = emoteList(),
			Default = 'None',
			Darker = true,
			Visible = false,
			Tooltip = 'Emote to play when this happens'
		})
		Lists[key] = AutoToxic:CreateTextList({
			Name = key == 'Troll' and 'Troll Replies' or label,
			Tooltip = key == 'Troll' and 'Replies to send, <obj> is the accuser\'s name' or 'One of these is picked at random, <obj> is the other player or team',
			Default = key == 'Troll' and {'mad cause bad | <obj>', 'skill issue <obj>', 'cry about it <obj>', 'not my fault youre bad', 'imagine losing to a "hacker" lol'} or nil,
			Darker = true,
			Visible = false
		})
		Delays[key] = AutoToxic:CreateSlider({
			Name = label..' Delay',
			Min = key == 'Troll' and 0.5 or 0,
			Max = 10,
			Default = key == 'Troll' and 1.5 or 0,
			Decimal = 10,
			Suffix = 's',
			Darker = true,
			Visible = false,
			Tooltip = 'How long to wait before acting, 0 for instant'
		})
		refresh(key)
	end

	GG = AutoToxic:CreateToggle({
		Name = 'AutoGG',
		Default = true,
		Tooltip = 'Says gg when the match ends, won or lost',
		Function = function(callback)
			if GGDelay then GGDelay.Object.Visible = callback end
		end
	})
	GGDelay = AutoToxic:CreateSlider({
		Name = 'AutoGG Delay',
		Min = 0,
		Max = 10,
		Default = 0,
		Decimal = 10,
		Suffix = 's',
		Darker = true,
		Tooltip = 'How long to wait before saying gg, 0 for instant'
	})
	GGDelay.Object.Visible = GG.Enabled
	event('Kill', 'Kill', 'When you kill someone')
	event('Win', 'Win', 'When your team wins the match')
	event('Death', 'Death', 'When someone kills you')
	event('Troll', 'Troll', 'Replies when someone calls you a hacker or cheater in chat', function()
		TrollTriggers = AutoToxic:CreateTextList({
			Name = 'Troll Triggers',
			Tooltip = 'Phrases that trigger a reply, matched anywhere in their message',
			Default = {'hacker', 'hacks', 'hacking', 'hax', 'cheater', 'cheating', 'cheat', 'exploiter', 'exploiting', 'aimbot'},
			Darker = true,
			Visible = false
		})
	end)

	task.spawn(pcall, function()
		for _, group in textChatService:GetPresetsAsync().categoryGroups do
			for _, category in group.categories do
				for _, msg in category.messages do
					presets[msg.value] = msg.presetId
				end
			end
		end
	end)
end)

run(function()
	local AutoWin
	local Requeue
	local util, combat, controller = tribes.Util, tribes.Combat, tribes.Controller
	local state, queueApi = tribes.UIState, tribes.UIRemotes
	local options = gameapi.Options
	local target
	local held = false
	local fighting = false
	local generation = 0
	local nextEquip, equippedReadyAt, nextSearch = 0, 0, 0
	local oldHumanoid, oldAutoRotate
	local lastQueueAt, lastQueueKey = -math.huge, nil
	local queueBusy, matchFinished, replayWaitUntil = false, false, 0

	local function attack(enabled)
		if held == enabled then return end
		if enabled then
			held = gameapi.Primary('AutoWin', true)
		else
			gameapi.Primary('AutoWin', false)
			held = false
		end
	end

	local function enemy(model)
		return model and gameapi.Enemy(model)
	end

	local function nearest(root)
		local best, bestDistance
		for _, model in util.Targets() do
			if enemy(model) then
				local part = model:FindFirstChild('HumanoidRootPart')
				if part then
					local distance = (part.Position - root.Position).Magnitude
					if not bestDistance or distance < bestDistance then
						best, bestDistance = model, distance
					end
				end
			end
		end
		return best
	end

	local function strongest()
		local best, bestScore
		for _, container in {lplr.Character, lplr:FindFirstChildOfClass('Backpack')} do
			for _, item in container and container:GetChildren() or {} do
				local id = item:IsA('Tool') and item:GetAttribute('WeaponId')
				local kind = type(id) == 'string' and combat.Kind(id)
				if kind and combat.IsMelee(kind) then
					local tuning = combat.Tuning(id)
					local damage = tonumber(tuning and tuning.damage) or 0
					local delay = math.max(tonumber(tuning and tuning.cooldown) or 0.5, 0.15)
					local score = damage * (tonumber(tuning and tuning.backstabMult) or 1) / delay
					if not bestScore or score > bestScore then
						best, bestScore = item, score
					end
				end
			end
		end
		return best
	end

	local function restoreRotate()
		if oldHumanoid and oldHumanoid.Parent then
			oldHumanoid.AutoRotate = oldAutoRotate
		end
		oldHumanoid, oldAutoRotate = nil, nil
	end

	local function setFighting(enabled)
		if fighting == enabled then return end
		fighting = enabled
		options.AutoKilling = enabled
		if not enabled then
			attack(false)
			target = nil
			restoreRotate()
		end
	end

	gameapi.Patch(util, 'GetAimRay', function(original)
		return function(...)
			local ray = original(...)
			if not (fighting and enemy(target)) then return ray end
			local _, _, kind = gameapi.Tool()
			local part = target:FindFirstChild('HumanoidRootPart')
			if not (kind and combat.IsMelee(kind) and part) then return ray end
			local aim = part.Position + part.AssemblyLinearVelocity * 0.04 - ray.Origin
			return aim.Magnitude > 0.01 and Ray.new(ray.Origin, aim.Unit) or ray
		end
	end)
	gameapi.Patch(util, 'FaceCamera', function(original)
		return function(...)
			if fighting and enemy(target) then return end
			return original(...)
		end
	end)
	gameapi.Patch(tribes.Melee, 'Detect', function(original)
		return function(self, nativeRange, nativeArc, maxTargets)
			if not fighting then
				return original(self, nativeRange, nativeArc, maxTargets)
			end
			if not (enemy(target) and self.ctx and self.ctx.root) then return {} end
			local part = target:FindFirstChild('HumanoidRootPart')
			if not part then return {} end
			local root = self.ctx.root
			local delta = part.Position - root.Position
			if delta.Magnitude > (tonumber(nativeRange) or 8) + 1.2 or math.abs(delta.Y) >= 8 then return {} end
			local head = self.ctx.char and self.ctx.char:FindFirstChild('Head')
			local origin = head and head.Position or root.Position
			if workspace:Raycast(origin, part.Position - origin, store.worldParams()) then return {} end
			return {target}
		end
	end)

	local function follow()
		if not fighting then return end
		local char = lplr.Character
		local root = char and char:FindFirstChild('HumanoidRootPart')
		local humanoid = char and char:FindFirstChildOfClass('Humanoid')
		if not (root and humanoid and humanoid.Health > 0 and util.CanAct()) then
			target = nil
			attack(false)
			restoreRotate()
			return
		end
		if not (enemy(target) and target:FindFirstChild('HumanoidRootPart')) then
			target = nil
			attack(false)
			if os.clock() >= nextSearch then
				nextSearch = os.clock() + 0.15
				target = nearest(root)
			end
		end
		local part = target and target:FindFirstChild('HumanoidRootPart')
		if not part then
			restoreRotate()
			return
		end
		if oldHumanoid ~= humanoid then
			restoreRotate()
			oldHumanoid, oldAutoRotate = humanoid, humanoid.AutoRotate
		end
		humanoid.AutoRotate = false
		local look = part.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.01 then return end
		local back = part.Position - look.Unit * 2.8
		local position = Vector3.new(back.X, part.Position.Y, back.Z)
		root.CFrame = CFrame.lookAt(position, Vector3.new(part.Position.X, position.Y, part.Position.Z))
		local ent = entitylib.getEntity(target)
		if ent then
			targetinfo.Targets[ent] = tick() + 1
		end
	end

	local function fight()
		local char = lplr.Character
		local root = char and char:FindFirstChild('HumanoidRootPart')
		local humanoid = char and char:FindFirstChildOfClass('Humanoid')
		local part = target and target:FindFirstChild('HumanoidRootPart')
		local best = strongest()
		if not (root and humanoid and humanoid.Health > 0 and util.CanAct() and part and enemy(target) and best) then
			attack(false)
			return
		end
		local equipped, _, kind, tuning, held2 = gameapi.Tool()
		if equipped ~= best then
			attack(false)
			local ok, current = pcall(controller.State)
			if ok and current and not current.equipPending and os.clock() >= nextEquip then
				nextEquip = os.clock() + 0.5
				pcall(controller.Equip, best)
				equippedReadyAt = os.clock() + 0.2
			end
			return
		end
		if not (kind and combat.IsMelee(kind) and tuning) or (held2 and held2.equipPending) or os.clock() < equippedReadyAt then
			attack(false)
			return
		end
		attack((part.Position - root.Position).Magnitude <= (tonumber(tuning.range) or 8) + 0.7)
	end

	local function queue(action, key, token)
		local now = os.clock()
		if queueBusy or now - lastQueueAt < 8 then return end
		if key == lastQueueKey and now - lastQueueAt < 15 then return end
		if state.Get('Queued') == true or lplr:GetAttribute('Teleporting') == true then return end
		queueBusy, lastQueueAt = true, now
		task.spawn(function()
			local ok, transport, accepted = pcall(queueApi.Invoke, 'QueueAction', action)
			queueBusy = false
			if AutoWin.Enabled and generation == token and ok and transport == true and accepted == true then
				lastQueueKey = key
			end
		end)
	end

	local function endMatch(token)
		if not AutoWin.Enabled or generation ~= token then return end
		setFighting(false)
		matchFinished = true
		replayWaitUntil = os.clock() + 12
		if not Requeue.Enabled then return end
		local match = state.Match
		local id = match and match.matchId or state.SeenMatchId()
		task.delay(0.25, function()
			if AutoWin.Enabled and generation == token then
				queue('PlayAgain', 'play:'..tostring(id or 'last'), token)
			end
		end)
	end

	AutoWin = vape.Categories.Utility:CreateModule({
		Name = 'AutoWin',
		Function = function(callback)
			generation += 1
			local token = generation
			matchFinished, replayWaitUntil = false, 0
			if not callback then
				setFighting(false)
				return
			end
			if not (state and queueApi and controller and util and combat) then
				notif('AutoWin', 'Tribes has not finished loading. Reinject in a moment.', 6, 'warning')
				return
			end
			local remotes = replicatedStorage:FindFirstChild('Remotes')
			local matchEvent = remotes and remotes:FindFirstChild('MatchEvent')
			if matchEvent then
				AutoWin:Clean(matchEvent.OnClientEvent:Connect(function(event)
					if event == 'MatchEnd' then
						endMatch(token)
					end
				end))
			end
			AutoWin:Clean(runService.Heartbeat:Connect(follow))

			repeat
				local ok, err = pcall(function()
					local phase = state.PhaseClock()
					local alive = state.IsAlive()
					if phase == 'MatchEnd' then
						if not matchFinished then
							endMatch(token)
						end
						setFighting(false)
					elseif matchFinished then
						setFighting(false)
						if state.InMatch() and phase == 'PreRound' then
							matchFinished = false
						end
					elseif state.InMatch() then
						setFighting(alive and (phase == 'Live' or phase == 'Overtime'))
						if fighting then
							fight()
						end
					else
						setFighting(false)
						if Requeue.Enabled and state.GetPlayerState() == 'Lobby' and state.Get('Queued') ~= true and os.clock() >= replayWaitUntil then
							queue('Queue', 'lobby:'..tostring(state.SeenMatchId()), token)
						end
					end
				end)
				if not ok then
					attack(false)
					warn('[NYX] AutoWin: '..tostring(err))
				end
				task.wait(fighting and 0.04 or 0.2)
			until not AutoWin.Enabled or generation ~= token
			setFighting(false)
		end,
		Tooltip = 'Plays the match for you'
	})
	Requeue = AutoWin:CreateToggle({
		Name = 'Requeue',
		Default = true,
		Tooltip = 'Queues for the next match when one ends'
	})
end)

run(function()
	local StaffDetector
	local Leave
	local GROUP = 776581204
	local STAFF = {Mod = true, Admin = true, Dev = true, Analytics = true, Artist = true}
	local checked = setmetatable({}, {__mode = 'k'})

	local function check(plr)
		if plr == lplr or checked[plr] then return end
		checked[plr] = true
		task.spawn(function()
			local ok, role = pcall(plr.GetRoleInGroup, plr, GROUP)
			if not (ok and STAFF[role]) or not StaffDetector.Enabled then return end
			notif('StaffDetector', plr.DisplayName..' (@'..plr.Name..') is '..role..' staff and is in your server', 15, 'alert')
			if Leave.Enabled then
				task.wait(1)
				lplr:Kick('StaffDetector: '..role..' '..plr.Name..' joined')
			end
		end)
	end

	StaffDetector = vape.Categories.Utility:CreateModule({
		Name = 'StaffDetector',
		Function = function(callback)
			if callback then
				table.clear(checked)
				for _, plr in playersService:GetPlayers() do
					check(plr)
				end
				StaffDetector:Clean(playersService.PlayerAdded:Connect(check))
			end
		end,
		Tooltip = 'Detects staff in your server'
	})
	Leave = StaffDetector:CreateToggle({
		Name = 'Leave',
		Tooltip = 'Leaves the game when one is found'
	})
end)
