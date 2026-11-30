if shared.vape then shared.vape.Place = 71480482338212 end
local run = function(func)
	local success, result = xpcall(func, debug and debug.traceback or tostring)
	if not success then
		warn('[NYX] Skipped a BedFight module during startup: '..tostring(result))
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
local lightingService = cloneref(game:GetService('Lighting'))
local tweenService = cloneref(game:GetService('TweenService'))
local runService = shared.vape.Libraries.profiler and shared.vape.Libraries.profiler.RunService or cloneref(game:GetService('RunService'))
local task = shared.vape.Libraries.profiler and shared.vape.Libraries.profiler.Task or task

local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer

local vape = shared.vape
local entitylib = vape.Libraries.entity
local targetinfo = vape.Libraries.targetinfo
local sessioninfo = vape.Libraries.sessioninfo
local whitelist = vape.Libraries.whitelist
local prediction = vape.Libraries.prediction

local bedfight, remotes = {}, {}
local store = {
	inventory = {},
	tools = {},
	anticheat = {Tables = {}, Blocked = {}, Armed = true}
}

local function notif(...)
	return vape:CreateNotification(...)
end
local function disarmAnticheat(disarm)
	local ac = store.anticheat
	if not getloadedmodules then
		return nil
	end

	for _, v in getloadedmodules() do
		if v.Name == 'ClientModule' then
			local ok, mod = pcall(require, v)
			if ok and type(mod) == 'table' and not ac.Tables[mod] then
				local catch = rawget(mod, 'Catch')
				if type(catch) == 'function' then
					ac.Tables[mod] = catch
					if debug.getupvalue then
						for i = 1, 8 do
							local oku, value = pcall(debug.getupvalue, catch, i)
							if not oku then break end
							if value == true then
								ac.Tripped = true
								break
							end
						end
					end
				end
			end
		end
	end

	local count = 0
	for tab, catch in ac.Tables do
		count += 1
		if not (isreadonly and isreadonly(tab)) then
			rawset(tab, 'Catch', disarm and function(reason)
				reason = tostring(reason)
				ac.Blocked[reason] = (ac.Blocked[reason] or 0) + 1
				vapeEvents.AnticheatBlocked:Fire(reason)
			end or catch)
		end
	end

	ac.Armed = not disarm
	ac.Found = count
	return count
end
disarmAnticheat(true)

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

local function fireRemote(name, ...)
	local remote = remotes[name]
	if not (remote and remote.Parent) then return false end
	remote:FireServer(...)
	return true
end
do
	local filters, hooked, original = {}, nil, nil
	local function listener()
		local list = getconnections(remotes.Knockback.OnClientEvent)
		for _, v in list do
			local ok, source = pcall(debug.info, v.Function, 's')
			if ok and type(source) == 'string' and source:find('KnockbackScript') then
				return v
			end
		end
		return #list == 1 and list[1] or nil
	end
	store.knockbackFilter = function(name, fn)
		filters[name] = fn
		if fn and not original then
			if not (hookfunction and getconnections and remotes.Knockback) then return false end
			local connection = listener()
			if not (connection and connection.Function) then return false end
			hooked = connection.Function
			original = hookfunction(hooked, function(part, velocity, ...)
				local wait = 0
				if typeof(velocity) == 'Vector3' then
					for _, filter in filters do
						local ok, changed, delay = pcall(filter, velocity)
						if ok then
							if changed == nil then return end
							velocity, wait = changed, math.max(wait, delay or 0)
						end
					end
				end
				if wait > 0 then
					task.delay(wait, original, part, velocity, ...)
					return
				end
				return original(part, velocity, ...)
			end)
		elseif not next(filters) and original then
			hookfunction(hooked, original)
			hooked, original = nil, nil
		end
		return original ~= nil
	end
end

local function getItem(name)
	return store.inventory[name]
end
local function heldTool()
	local character = lplr.Character
	if character then
		for _, v in character:GetChildren() do
			if v:IsA('Model') and v:HasTag('Tool') then
				return v
			end
		end
	end
end

local function heldName()
	local tool = heldTool()
	return tool and tool.Name or nil
end
local function serverTool()
	local value = lplr:FindFirstChild('EquippedTool')
	return value and value.Value ~= '' and value.Value or nil
end
local function sentRecently()
	return store.sentTool ~= nil and store.sentAt ~= nil and tick() - store.sentAt < math.clamp(lplr:GetNetworkPing() * 1.5 + 0.1, 0.2, 1)
end
local function equipServer(name, owner)
	store.toolOwner = owner
	local shown = serverTool() == name
	if sentRecently() then
		if store.sentTool == name then return shown end
	elseif shown then
		return true
	end
	store.sentTool, store.sentAt = name, tick()
	store.toolDirty = true
	fireRemote('EquipTool', name)
	return false
end
local function syncTool(owner)
	if not store.toolDirty then return end
	if owner and store.toolOwner and store.toolOwner ~= owner then return end
	store.toolDirty = nil
	store.toolOwner = nil
	local held = heldName()
	local holding = serverTool()
	if sentRecently() then
		holding = store.sentTool or nil
	end
	if holding ~= held then
		store.sentTool, store.sentAt = held or false, tick()
		fireRemote('EquipTool', held)
	end
end

local function getSword()
	local best, rate, damage = nil, 0, 0
	for name in store.inventory do
		local data = bedfight.SwordsData and bedfight.SwordsData[name]
		if type(data) == 'table' and data.Damage then
			local dps = data.Damage / math.max(data.DamageCooldown or 0.3, 0.05)
			if dps > rate or (dps == rate and data.Damage > damage) then
				best, rate, damage = name, dps, data.Damage
			end
		end
	end
	return best
end
local function getTool(blockName)
	local best, damage = nil, 0
	for name in store.inventory do
		local data = bedfight.MiningData and bedfight.MiningData[name]
		if type(data) == 'table' and data.Cooldown then
			local hit = data.Damages and data.Damages[blockName] or data.DefaultDamage or 0
			if hit > damage then
				best, damage = name, hit
			end
		end
	end
	return best, damage
end
local function getBlock()
	local best, amount = nil, 0
	for name, count in store.inventory do
		local data = bedfight.ItemsData and bedfight.ItemsData[name]
		local template = data and data.Class == 'Blocks' and bedfight.Blocks:FindFirstChild(name)
		if template and template:IsA('BasePart') and not name:find('TNT') and count > amount then
			best, amount = name, count
		end
	end
	return best
end

local function snap(vec)
	return Vector3.new(math.round(vec.X / 3) * 3, math.round(vec.Y / 3) * 3, math.round(vec.Z / 3) * 3)
end
store.blockId = 800000
function store.placeBlock(name, position)
	local template = bedfight.Blocks and bedfight.Blocks:FindFirstChild(name)
	local container = workspace:FindFirstChild('FakeBlocksContainer')
	if not (template and container and bedfight.Block) then return false end
	store.blockId += 1
	local id, queue = store.blockId, bedfight.Block.BlocksInQueue
	local fake = template:Clone()
	fake:PivotTo(CFrame.new(position))
	fake.Parent = container
	queue[id] = {Block = fake, LastTime = time()}
	fireRemote('PlaceBlock', name, id, position)
	task.delay(3, function()
		if queue[id] then
			queue[id] = nil
		end
		fake:Destroy()
	end)
	return fake
end
function store.buildable(position)
	local ok, info = bedfight.Block.GetBuildResult(nil, position, 3)
	return ok and info and not info.InsideAntiBuild and info.InBounds ~= false, info
end
store.catchOrder = {'Wool$', '^Wood Plank$', '^Stone Brick$', '^Blastproof Ceramic$', '^Obsidian$', '^Fake Block$'}
function store.catchBlock(owner, lead)
	if not entitylib.isAlive or store.split then return false end
	local name
	for _, pattern in store.catchOrder do
		for item, count in store.inventory do
			if count > 0 and item:find(pattern) and bedfight.Blocks:FindFirstChild(item) then
				name = item
				break
			end
		end
		if name then break end
	end
	if not name then return false, 'none' end
	local root = entitylib.character.RootPart
	local feet = root.Position.Y - entitylib.character.HipHeight - root.Size.Y / 2 + math.min(root.AssemblyLinearVelocity.Y, 0) * (lead or 0.05)
	local cell = Vector3.new(math.round(root.Position.X / 3) * 3, math.floor((feet - 1.5) / 3) * 3, math.round(root.Position.Z / 3) * 3)
	local _, info = store.buildable(cell)
	if info and info.Collided then return true, cell end
	equipServer(name, owner)
	return store.placeBlock(name, cell) and true or false, cell
end

local function mapBlocks()
	local info = bedfight.GameInfo and bedfight.GameInfo:FindFirstChild('MapInfo')
	local value = info and info:FindFirstChild('BlocksContainer')
	return value and value.Value or nil
end
local blockRay = RaycastParams.new()
blockRay.FilterType = Enum.RaycastFilterType.Include
local function blockParams()
	local list = {}
	for _, name in {'PlayersBlocksContainer', 'BedsContainer'} do
		local container = workspace:FindFirstChild(name)
		if container then
			table.insert(list, container)
		end
	end
	local map = mapBlocks()
	if map then
		table.insert(list, map)
	end
	blockRay.FilterDescendantsInstances = list
	return blockRay
end

local function canFight()
	return entitylib.isAlive and lplr:GetAttribute('PVP') == true
end

local function inMatch()
	return lplr.Team ~= nil and lplr.Team.Name ~= 'Spectators'
end
local split
local function bodyRoot()
	return entitylib.character.RootPart
end

local function realRoot()
	return split and split.Real or entitylib.character.RootPart
end

local function splitJoints(state, part)
	for _, joint in state.Joints do
		if joint[3] then
			local attachment = part:FindFirstChild(joint[3])
			if attachment then
				joint[1][joint[2]] = attachment
			end
		else
			joint[1][joint[2]] = part
		end
	end
end

local function mergeRoot(owner, force)
	if not split then return end
	if owner then
		split.Owners[owner] = nil
	end
	if not force and next(split.Owners) then return end
	local state = split
	split = nil
	store.split = nil
	local real, clone, character = state.Real, state.Clone, state.Character
	if entitylib.character and entitylib.character.RootPart == clone then
		entitylib.character.RootPart = real
		entitylib.character.HumanoidRootPart = real
	end
	if real.Parent and clone.Parent and character.Parent then
		local cf, velocity = clone.CFrame, clone.AssemblyLinearVelocity
		character.Parent = replicatedStorage
		real.Parent = character
		splitJoints(state, real)
		clone:Destroy()
		character.PrimaryPart = real
		character.Parent = state.Home
		real.CanCollide = true
		if isnetworkowner(real) then
			real.CFrame = cf
			real.AssemblyLinearVelocity = velocity
		end
	else
		pcall(clone.Destroy, clone)
	end
end

local function splitRoot(owner)
	if split then
		split.Owners[owner] = true
		return split.Real
	end
	if not entitylib.isAlive then return nil end
	local character = lplr.Character
	local real = entitylib.character.RootPart
	local home = character and character.Parent
	if not (home and home:IsDescendantOf(workspace) and real and real.Parent == character and isnetworkowner(real)) then return nil end

	local joints = {}
	for _, v in character:GetDescendants() do
		if v:IsA('Constraint') then
			for _, prop in {'Attachment0', 'Attachment1'} do
				local ok, attachment = pcall(function()
					return v[prop]
				end)
				if ok and attachment and attachment.Parent == real then
					table.insert(joints, {v, prop, attachment.Name})
				end
			end
		elseif v:IsA('JointInstance') and v.Parent ~= real and v.Name ~= 'HitboxMotor' then
			if v.Part0 == real then
				table.insert(joints, {v, 'Part0'})
			elseif v.Part1 == real then
				table.insert(joints, {v, 'Part1'})
			end
		end
	end
	if #joints == 0 then return nil end

	local velocity = real.AssemblyLinearVelocity
	character.Parent = replicatedStorage
	local clone = real:Clone()
	clone.Parent = character
	real.Parent = workspace
	split = {Real = real, Clone = clone, Character = character, Home = home, Joints = joints, Owners = {[owner] = true}, GoalAt = 0}
	splitJoints(split, clone)
	character.PrimaryPart = clone
	character.Parent = home
	clone.AssemblyLinearVelocity = velocity
	real.CanCollide = false
	entitylib.character.RootPart = clone
	entitylib.character.HumanoidRootPart = clone
	store.split = split
	return real
end
local function sendRoot(cframe)
	if not split then return end
	split.Goal, split.GoalAt = cframe, tick()
	if isnetworkowner(split.Real) then
		split.Real.CFrame = cframe
		split.Real.AssemblyLinearVelocity = Vector3.zero
	end
end

run(function()
	entitylib.targetCheck = function(ent)
		if ent.TeamCheck then
			return ent:TeamCheck()
		end
		if ent.NPC then return true end
		if isFriend(ent.Player) then return false end
		if not select(2, whitelist:get(ent.Player)) then return false end
		if not vape.Categories.Main.Options['Teams by server'].Enabled then return true end
		local mine, theirs = lplr.Team, ent.Player.Team
		if not mine or not theirs or mine ~= theirs then return true end
		return mine.Name == 'Spectators'
	end

	entitylib.isVulnerable = function(ent)
		if ent.Health <= 0 or ent.Character:GetAttribute('Forcefield') then return false end
		return ent.NPC or ent.Player:GetAttribute('PVP') == true
	end

	entitylib.getUpdateConnections = function(ent)
		local hum = ent.Humanoid
		return {
			hum:GetPropertyChangedSignal('Health'),
			hum:GetPropertyChangedSignal('MaxHealth'),
			{
				Connect = function()
					ent.Friend = ent.Player and isFriend(ent.Player) or nil
					ent.Target = ent.Player and isTarget(ent.Player) or nil
					return {Disconnect = function() end}
				end
			}
		}
	end

	entitylib.getEntityColor = function(ent)
		ent = ent.Player
		if not (ent and vape.Categories.Main.Options['Use team color'].Enabled) then return end
		if isFriend(ent, true) then
			return Color3.fromHSV(vape.Categories.Friends.Options['Friends color'].Hue, vape.Categories.Friends.Options['Friends color'].Sat, vape.Categories.Friends.Options['Friends color'].Value)
		end
		return ent.Team and ent.Team.Name ~= 'Spectators' and ent.TeamColor.Color or nil
	end
end)
entitylib.start()

run(function()
	local started = tick()

	local function gameRequire(module)
		local deadline = tick() + 10
		repeat
			local known = false
			if getloadedmodules then
				local ok, list = pcall(getloadedmodules)
				if ok and type(list) == 'table' then
					known = true
					if table.find(list, module) then break end
				end
			end
			if not known and tick() - started > 5 then break end
			task.wait(0.1)
		until tick() > deadline
		return require(module)
	end

	local function child(parent, ...)
		for _, name in {...} do
			parent = parent and parent:WaitForChild(name, 20)
		end
		return parent or error('BedFight is missing '..table.concat({...}, '.'))
	end

	local folder = child(replicatedStorage, 'Remotes')
	local items = child(folder, 'ItemsRemotes')
	for _, name in {'SwordHit', 'EquipTool', 'ShootProjectile', 'PlaceBlock', 'MineBlock', 'Eat', 'DeployBalloon', 'PopBalloon', 'DropItem'} do
		remotes[name] = child(items, name)
	end
	for _, name in {'Queue', 'Knockback', 'PutItemInChest', 'TakeItemFromChest', 'PurchaseItemShopItem', 'TeamUpgrade', 'PlayEmote', 'QueueToOpenServer', 'UpdateLeaderboardRanking', 'DamageIndicator', 'VoteMap'} do
		remotes[name] = child(folder, name)
	end
	remotes.Join = child(folder, 'GameRemotes', 'Join')
	pcall(function()
		local kits = folder:FindFirstChild('KitsRemotes')
		local jet = kits and kits:FindFirstChild('Jetpack')
		if jet then remotes.Jetpack = jet end
	end)

	local modules = child(replicatedStorage, 'Modules')
	local data = child(modules, 'DataModules')
	local handlers = child(replicatedStorage, 'ToolHandlers')
	bedfight = {
		GameInfo = child(replicatedStorage, 'GameInfo'),
		Blocks = child(replicatedStorage, 'Blocks'),
		Capes = child(replicatedStorage, 'Capes'),
		TeamUpgrades = child(replicatedStorage, 'TeamUpgrades'),
		TeamChests = child(replicatedStorage, 'TeamChestsStorage'),
		Lobby = child(replicatedStorage, 'LobbyObject'),
		ItemsData = gameRequire(child(data, 'ItemsData')),
		SwordsData = gameRequire(child(data, 'SwordsData')),
		RangedData = gameRequire(child(data, 'RangedData')),
		ProjectilesData = gameRequire(child(data, 'ProjectilesData')),
		BlocksData = gameRequire(child(data, 'BlocksData')),
		MiningData = gameRequire(child(data, 'MiningData')),
		ItemShopData = gameRequire(child(data, 'ItemShopData')),
		TeamUpgradesData = gameRequire(child(data, 'TeamUpgradesData')),
		CapesData = gameRequire(child(data, 'CapesData')),
		EmotesData = gameRequire(child(data, 'EmotesData')),
		RanksData = gameRequire(child(data, 'RanksData')),
		InventoryHandler = gameRequire(child(modules, 'InventoryHandler')),
		ProjectilesController = gameRequire(child(modules, 'ProjectilesController')),
		PlayerConfig = gameRequire(child(modules, 'PlayerConfigurations')),
		ViewModelHandler = gameRequire(child(modules, 'ViewModelHandler')),
		VelocityUtils = gameRequire(child(modules, 'VelocityUtils')),
		JetpackState = gameRequire(child(modules, 'JetpackState')),
		ButtonProperties = gameRequire(child(modules, 'ButtonProperties')),
		Signals = gameRequire(child(modules, 'Signals')),
		Sword = gameRequire(child(handlers, 'Sword')),
		Ranged = gameRequire(child(handlers, 'Ranged')),
		Block = gameRequire(child(handlers, 'Block'))
	}

	local inventory = child(lplr, 'Inventory')
	local function refresh()
		table.clear(store.inventory)
		for _, v in inventory:GetChildren() do
			if v:IsA('NumberValue') and v.Name ~= '' then
				store.inventory[v.Name] = v.Value
			end
		end
		store.tools.sword = getSword()
		vapeEvents.InventoryChanged:Fire()
	end
	local function watch(v)
		if not v:IsA('NumberValue') then return end
		v:GetPropertyChangedSignal('Value'):Connect(refresh)
		v:GetPropertyChangedSignal('Name'):Connect(refresh)
	end
	vape:Clean(inventory.ChildAdded:Connect(function(v)
		watch(v)
		refresh()
	end))
	vape:Clean(inventory.ChildRemoved:Connect(refresh))
	for _, v in inventory:GetChildren() do
		watch(v)
	end
	refresh()

	local kills = sessioninfo:AddItem('Kills')
	local beds = sessioninfo:AddItem('Beds')
	local function count(value, item)
		if not value then return end
		local last = value.Value
		vape:Clean(value:GetPropertyChangedSignal('Value'):Connect(function()
			if value.Value > last then
				item:Increment()
			end
			last = value.Value
		end))
	end
	task.spawn(function()
		local stats = lplr:WaitForChild('leaderstats', 20)
		count(stats and stats:WaitForChild('Kills', 5), kills)
		local gameStats = lplr:WaitForChild('GameStats', 20)
		count(gameStats and gameStats:WaitForChild('Beds Broken', 5), beds)
	end)

	local gui = lplr:FindFirstChildOfClass('PlayerGui')
	if gui then
		vape:Clean(gui.ChildAdded:Connect(function(v)
			if v:IsA('LayerCollector') or store.anticheat.Armed then return end
			task.delay(1, function()
				if not store.anticheat.Armed then
					disarmAnticheat(true)
				end
			end)
		end))
	end

	vape:Clean(entitylib.Events.LocalAdded:Connect(function()
		store.sentTool, store.toolDirty, store.toolOwner = nil, nil, nil
	end))

	if type(vape.SetGameInfo) == 'function' then
		vape:SetGameInfo({
			Name = 'BedFight',
			GetKit = function()
				local kit = lplr:FindFirstChild('Kit')
				return kit and kit.Value ~= '' and kit.Value or nil
			end
		})
	end

	vape:Clean(function()
		disarmAnticheat(false)
		for _, v in vapeEvents do
			v:Destroy()
		end
		table.clear(vapeEvents)
		table.clear(remotes)
		table.clear(bedfight)
		table.clear(store)
	end)
end)

run(function()
	local fov = vape.Libraries.fovcircle
	local history = setmetatable({}, {__mode = 'k'})
	local floorRay = RaycastParams.new()
	floorRay.FilterType = Enum.RaycastFilterType.Exclude
	floorRay.RespectCanCollide = true

	store.sortList = {'Distance', 'Cursor', 'Angle', 'Lowest Health', 'Highest Health'}

	store.targets = function(opts)
		local found = {}
		if not entitylib.isAlive then return found end
		local origin = opts.Origin or entitylib.character.RootPart.Position
		local look = gameCamera.CFrame.LookVector
		local sort = opts.Sort or 'Distance'
		local list = {}
		for _, ent in entitylib.List do
			if ent.Player and not opts.Players then continue end
			if ent.NPC and not opts.NPCs then continue end
			if not (ent.Targetable and ent.RootPart and entitylib.isVulnerable(ent)) then continue end
			local delta = ent.RootPart.Position - origin
			local distance = delta.Magnitude
			if distance > opts.Range then continue end
			local pixels = 0
			if fov and (opts.FOV or sort == 'Cursor') then
				local inside, away = fov.ContainsEntity(ent, opts.FOV or math.huge)
				if opts.FOV and not inside then continue end
				pixels = away
			end
			local key = distance
			if sort == 'Cursor' then
				key = pixels
			elseif sort == 'Angle' then
				key = distance > 0.1 and math.acos(math.clamp(look:Dot(delta.Unit), -1, 1)) or 0
			elseif sort == 'Lowest Health' then
				key = ent.Health
			elseif sort == 'Highest Health' then
				key = -ent.Health
			end
			table.insert(list, {Entity = ent, Key = ent.Target and -math.huge or key, Distance = distance})
		end
		table.sort(list, function(a, b)
			if a.Key == b.Key then
				return a.Distance < b.Distance
			end
			return a.Key < b.Key
		end)
		for _, v in list do
			if opts.Walls and entitylib.Wallcheck(opts.WallOrigin or origin, v.Entity.RootPart.Position) then continue end
			table.insert(found, v.Entity)
			if #found >= (opts.Limit or 1) then break end
		end
		return found
	end

	local function motion(ent)
		local root = ent.RootPart
		local now = os.clock()
		local list = history[ent]
		if not list or now - list[#list].At > 0.5 then
			list = {}
			history[ent] = list
		end
		table.insert(list, {At = now, Position = root.Position})
		while #list > 2 and now - list[2].At >= 0.2 do
			table.remove(list, 1)
		end
		local first = list[1]
		if now - first.At < 0.1 then
			return root.AssemblyLinearVelocity
		end
		return (root.Position - first.Position) / (now - first.At)
	end
	store.motion = motion

	store.aimPoint = function(origin, speed, gravity, ent, part, scale)
		local root = ent.RootPart
		local velocity = motion(ent)
		local sideways, upwards = scale and scale.Horizontal or 1, scale and scale.Vertical or 1
		local flat = Vector3.new(velocity.X, 0, velocity.Z) * sideways
		local airborne = ent.Humanoid and ent.Humanoid.FloorMaterial == Enum.Material.Air
		local offset = part.Position - root.Position
		local pull = Vector3.new(0, -gravity, 0)

		local floor
		if airborne then
			floorRay.FilterDescendantsInstances = {workspace:FindFirstChild('PlayersContainer') or ent.Character, gameCamera}
			local ground = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), floorRay)
			floor = ground and ground.Position.Y + (ent.HipHeight or 3)
		end
		local function at(t)
			local position = root.Position + flat * t
			if airborne then
				local y = root.Position.Y + velocity.Y * t - workspace.Gravity * t * t / 2
				if floor then
					y = math.max(y, floor)
				end
				position = Vector3.new(position.X, root.Position.Y + (y - root.Position.Y) * upwards, position.Z)
			end
			return position + offset
		end

		local lead = math.clamp(lplr:GetNetworkPing() + 0.05, 0, 0.4)
		local t = (at(lead) - origin).Magnitude / speed
		local aim
		for _ = 1, 8 do
			aim = at(lead + t) - pull * (t * t / 2)
			t = (aim - origin).Magnitude / speed
		end
		aim = at(lead + t) - pull * (t * t / 2)
		if aim ~= aim then return nil end
		return aim
	end

	store.ring = function(module, name, tooltip)
		local api = {}
		local circle, Show, Colour, Thickness

		function api.Update(state)
			if circle then
				circle:Destroy()
				circle = nil
			end
			if state == nil then
				state = module.Enabled
			end
			if state and Show.Enabled and fov and fov.New then
				circle = fov.New({
					Name = name,
					Parent = vape.gui,
					Visible = function()
						return module.Enabled and Show.Enabled
					end,
					Radius = function()
						return api.Radius and api.Radius() or 0
					end,
					Colour = function()
						return Color3.fromHSV(Colour.Hue, Colour.Sat, Colour.Value)
					end,
					Thickness = function()
						return Thickness.Value
					end
				})
			end
		end

		Show = module:CreateGroup({
			Name = 'FOV Circle',
			Tooltip = tooltip,
			Function = function(callback)
				api.Update()
			end
		})
		Colour = Show:CreateColorSlider({
			Name = 'Circle colour',
			Darker = true
		})
		Thickness = Show:CreateSlider({
			Name = 'Circle thickness',
			Min = 1,
			Max = 8,
			Default = 1,
			Darker = true,
			Tooltip = 'Width of the ring in pixels'
		})
		api.Show = Show
		return api
	end

	local voidState = {Map = nil, Floor = nil, Scanning = false}
	local VOID_MARGIN = 6
	function store.voidFloor()
		local map = mapBlocks()
		if map ~= voidState.Map then
			voidState.Map, voidState.Floor = map, nil
			if map and not voidState.Scanning then
				voidState.Scanning = true
				task.spawn(function()
					local low, started = math.huge, os.clock()
					for _, v in map:GetDescendants() do
						if v:IsA('BasePart') then
							local bottom = v.Position.Y - v.Size.Y / 2
							if bottom < low then low = bottom end
						end
						if os.clock() - started > 0.002 then
							task.wait()
							started = os.clock()
							if voidState.Map ~= map then break end
						end
					end
					if voidState.Map == map and low < math.huge then
						voidState.Floor = low - VOID_MARGIN
					end
					voidState.Scanning = false
				end)
			end
		end
		return voidState.Floor
	end
	function store.inVoid(root, lead)
		local floor = store.voidFloor()
		if not floor then return false end
		root = root or bodyRoot()
		local vy = math.min(root.AssemblyLinearVelocity.Y, 0)
		if root.Position.Y + vy * (lead or 0.3) >= floor then return false end
		return workspace:Raycast(root.Position, Vector3.new(0, -math.max(root.Position.Y - floor, 0) - 50, 0), blockParams()) == nil
	end

	store.inCombat = function()
		if not entitylib.isAlive then return false end
		local health = entitylib.character.Humanoid.Health
		if store.seenHealth and health < store.seenHealth - 0.5 then
			store.hurtAt = tick()
		end
		store.seenHealth = health
		if tick() - (store.hurtAt or 0) < 5 or tick() - (store.melee or 0) < 3 then return true end
		return #store.targets({Range = 20, Players = true, NPCs = true}) > 0
	end
end)

run(function()
	vape:Clean(entitylib.Events.LocalRemoved:Connect(function()
		if split then
			local hum = split.Character.Parent and split.Character:FindFirstChildOfClass('Humanoid')
			if hum and hum.Health > 0 and lplr.Character == split.Character then
				mergeRoot(nil, true)
				return
			end
			local clone = split.Clone
			split = nil
			store.split = nil
			pcall(clone.Destroy, clone)
		end
	end))
	vape:Clean(runService.Heartbeat:Connect(function()
		if not split then return end
		local real, clone = split.Real, split.Clone
		if not (entitylib.isAlive and real.Parent and clone.Parent) then
			mergeRoot(nil, true)
			return
		end
		if not isnetworkowner(real) then return end
		if split.GoalAt > tick() - 0.1 then
			real.CFrame = split.Goal
		else
			real.CFrame = clone.CFrame
		end
		real.AssemblyLinearVelocity = Vector3.zero
	end))
	vape:Clean(function()
		mergeRoot(nil, true)
	end)
end)

if not bedfight.Sword then
	notif('NYX', 'BedFight did not start because the game was still loading. Reinject in a moment.', 15, 'alert')
elseif store.anticheat.Tripped then
	notif('NYX', 'The game\'s anticheat had already flagged this session before NYX loaded, so nothing you do reaches the server. Rejoin and load NYX before any other script.', 30, 'alert')
end

for _, v in {
	'Killaura', 'Reach', 'Speed', 'Fly', 'HitBoxes', 'SilentAim', 'Disabler', 'MurderMystery', 'AutoObby', 'MotionBlur'
} do
	vape:Remove(v)
end

run(function()
	local Booster
	local Subs
	local InfiniteFuel, FloatBypass, NoFallDamage, AntiVoid, AntiHit
	local MinFall
	local BobHeight
	local VoidDrop, VoidHeight
	local HitRange, HitHeight, HitKeep, HitDodge
	local FLAT = Vector3.new(1, 0, 1)
	local REASSERT = 0.5
	local TAP_LEAD = 0.15
	local BOB_PERIOD, BOB_RISE, BOB = 0.3, 0.4, 1
	local MIN_PHASE = 0.06
	local LEAD, HOLD = 0.18, 0.08
	local STRIKE_UP, STRIKE_REACH = 9, 12.5
	local jet = {On = false, SentAt = 0, Lv = nil, Told = false, Reassert = nil, FilterAt = 0, Game = nil, Owned = false, SearchAt = 0, Spoof = false, PushFrames = 0, UserBoost = false}
	local fall = {Peak = nil, Fired = false, Until = 0}
	local ctl = {Active = false, Owner = nil, V = 0, Push = false, SwitchAt = 0, Goal = 0}
	local void = {Active = false, Since = 0, Ground = nil}
	local hit = {Lifted = false, Idle = 0, Resting = false, RestAt = 0, ReleasedAt = 0, Struck = 0, Seen = nil, GateSince = nil, GateAt = 0, ManagedAt = 0, ReachOf = nil, ReachSince = nil, Up = STRIKE_UP, Sent = 0, Landed = 0, WindowAt = 0, Gate = nil}
	local dangers = {}

	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	local function filter(now)
		if now - jet.FilterAt < 1 then return end
		jet.FilterAt = now
		local list = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
		for _, name in {'FakeBlocksContainer', 'ProjectilesContainer', 'DroppedItemsContainer'} do
			local found = workspace:FindFirstChild(name)
			if found then table.insert(list, found) end
		end
		if lplr.Character then table.insert(list, lplr.Character) end
		rayCheck.FilterDescendantsInstances = list
	end

	local function floorBelow(position, depth)
		local result = workspace:Raycast(position, Vector3.new(0, -depth, 0), rayCheck)
		if result and result.Instance.Transparency < 1 then return result end
	end

	local function wave(t, amp)
		local phase = (t % BOB_PERIOD) / BOB_PERIOD
		if phase < BOB_RISE then
			return amp * phase / BOB_RISE, true
		end
		return amp * (1 - (phase - BOB_RISE) / (1 - BOB_RISE)), false
	end

	local function equipped()
		local value = lplr:FindFirstChild('EquippedBackpack')
		return value ~= nil and value.Value == 'Jetpack'
	end

	local function jetState()
		local state = bedfight.JetpackState
		return type(state) == 'table' and state or nil
	end

	local function gameFuelRunning()
		local gui = lplr:FindFirstChild('PlayerGui')
		gui = gui and gui:FindFirstChild('JetpackFuelGui')
		return gui ~= nil and gui.Enabled
	end

	local function send(on)
		jet.On = on
		jet.SentAt = tick()
		if remotes.Jetpack and remotes.Jetpack.Parent then
			pcall(function()
				remotes.Jetpack:FireServer(on)
			end)
		end
	end

	local function upvalue(fn, index)
		local a, b = debug.getupvalue(fn, index)
		if type(a) == 'string' and b ~= nil then return b end
		return a
	end

	local function findGame()
		local g = jet.Game
		if g then
			if g.Hum.Parent and g.Hum.Parent == lplr.Character then return g end
			jet.Game, jet.Owned = nil, false
		end
		local now = tick()
		if now < jet.SearchAt or not (getconnections and debug.getupvalues and debug.getupvalue and debug.setupvalue and bedfight.ButtonProperties) then return nil end
		jet.SearchAt = now + 2
		local trigger
		pcall(function()
			local signal = bedfight.ButtonProperties.new('Jump').Active:GetPropertyChangedSignal('Value')
			for _, conn in getconnections(signal) do
				local fn = conn.Function
				if type(fn) == 'function' then
					for _, up in debug.getupvalues(fn) do
						if type(up) == 'function' and debug.info(up, 'n') == 'Trigger' then
							trigger = up
							break
						end
					end
				end
				if trigger then break end
			end
		end)
		if not trigger then return nil end
		g = {Trigger = trigger}
		for i, up in debug.getupvalues(trigger) do
			if g.State == nil and type(up) == 'boolean' then g.State = i end
			if typeof(up) == 'Instance' then
				if up:IsA('Humanoid') then
					g.Hum, g.HumIndex = up, i
				elseif up:IsA('LinearVelocity') then
					g.Lv = up
				end
			end
		end
		if not (g.State and g.Hum and g.Lv) or g.Hum.Parent ~= lplr.Character then return nil end
		local hum = g.Hum
		g.Proxy = setmetatable({}, {__index = function(_, key)
			if key == 'FloorMaterial' and jet.Spoof then return Enum.Material.Air end
			return hum[key]
		end})
		jet.Game = g
		return g
	end

	local function gameOn(g)
		return upvalue(g.Trigger, g.State) == true
	end

	local function trigger(g, on)
		if on then
			jet.Spoof = true
			pcall(debug.setupvalue, g.Trigger, g.HumIndex, g.Proxy)
		end
		pcall(g.Trigger, on)
		if on then
			pcall(debug.setupvalue, g.Trigger, g.HumIndex, g.Hum)
			jet.Spoof = false
		end
		jet.SentAt = tick()
	end

	local function boosting()
		return jet.UserBoost == true
	end

	local function hold(wants)
		local g = findGame()
		if not g then
			if wants then
				if not jet.On or tick() - jet.SentAt >= REASSERT or (jet.Reassert and tick() >= jet.Reassert) then
					jet.Reassert = nil
					send(true)
				end
			elseif jet.On then
				send(false)
			end
			return false
		end
		if wants then
			if not gameOn(g) then
				g.Lv.Enabled = false
				trigger(g, true)
				if gameOn(g) and not g.Lv.Enabled then
					pcall(debug.setupvalue, g.Trigger, g.State, false)
				end
				jet.Owned = gameOn(g)
			end
		elseif jet.Owned then
			jet.Owned = false
			if gameOn(g) and not boosting() then trigger(g, false) end
		end
		jet.On = gameOn(g)
		return true
	end

	local function template()
		local scripts = lplr:FindFirstChild('PlayerScripts')
		local manager = scripts and scripts:FindFirstChild('KitsManagerScript')
		local booster = manager and manager:FindFirstChild('Booster')
		return booster and booster:FindFirstChild('LinearVelocity')
	end

	local function setForce(speed)
		if not speed then
			if jet.Lv then jet.Lv.Enabled = false end
			return
		end
		local root = bodyRoot()
		local character = lplr.Character
		if not (root and character) then return end
		local lv = jet.Lv
		if not (lv and lv.Parent == character) then
			local source = template()
			lv = source and source:Clone() or Instance.new('LinearVelocity')
			lv.Name = 'AetherBooster'
			lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
			lv.LineDirection = Vector3.new(0, 1, 0)
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
			lv.MaxForce = 1000000
			lv.Enabled = false
			lv.Parent = character
			jet.Lv = lv
		end
		local attachment = root:FindFirstChild('RootAttachment')
		if not attachment then return end
		if lv.Attachment0 ~= attachment then lv.Attachment0 = attachment end
		if lv.LineVelocity ~= speed then lv.LineVelocity = speed end
		if not lv.Enabled then lv.Enabled = true end
	end

	local function airborne(hip)
		if store.split then
			local real = realRoot()
			return not floorBelow(real.Position, hip + 0.75)
		end
		return entitylib.character.Humanoid.FloorMaterial == Enum.Material.Air
	end

	local function releaseHit()
		if hit.Lifted then
			hit.Lifted = false
			hit.ReleasedAt = tick()
			if store.antiHit == 'booster' then store.antiHit = nil end
			mergeRoot('BoosterAntiHit')
		end
		hit.ReachOf, hit.ReachSince = nil, nil
	end

	local function shut()
		releaseHit()
		if jet.Owned or jet.On then hold(false) end
		setForce(nil)
		fall.Peak, fall.Fired, fall.Until = nil, false, 0
		void.Active = false
		ctl.Active = false
	end

	local function cooldown()
		local data = store.tools.sword and bedfight.SwordsData and bedfight.SwordsData[store.tools.sword]
		return type(data) == 'table' and data.DamageCooldown or 0.3
	end

	local function room(y, now)
		local least = math.huge
		for _, shot in dangers do
			if now >= shot.From then
				least = math.min(least, math.abs(shot.Y - y) - shot.Need)
			end
		end
		return least
	end

	local function stepFall(now, body, hum, hip)
		if not NoFallDamage.Enabled or store.split or store.flyOn or store.dashOn or hum.FloorMaterial ~= Enum.Material.Air then
			fall.Peak, fall.Fired = nil, false
			return now < fall.Until
		end
		local y = body.Position.Y
		fall.Peak = math.max(fall.Peak or y, y)
		local vy = body.AssemblyLinearVelocity.Y
		if not fall.Fired and vy < -15 then
			local speed = -vy
			local below = floorBelow(body.Position, hip + speed * 0.3 + 6)
			if below and fall.Peak - hip - below.Position.Y >= MinFall.Value then
				local drop = math.max(y - hip - below.Position.Y, 0)
				local g = workspace.Gravity
				local t = (-speed + math.sqrt(speed * speed + 2 * g * drop)) / g
				if t <= math.clamp(14 / speed, 0.08, TAP_LEAD) + 1 / 60 then
					fall.Fired = true
					fall.Until = now + t + 0.05
					jet.PushFrames = 1
				end
			end
		end
		return now < fall.Until
	end

	local function manual()
		if jet.UserBoost or inputService:GetFocusedTextBox() then return jet.UserBoost == true end
		return inputService:IsKeyDown(Enum.KeyCode.Space) or inputService:IsKeyDown(Enum.KeyCode.LeftShift)
	end

	local function level(dt, body, goal)
		local y, g = body.Position.Y, workspace.Gravity
		local source = jet.Game and jet.Game.Lv or template()
		local lift = source and source.LineVelocity or 50
		local up = math.max((source and source.MaxForce or 7000) / math.max(body.AssemblyMass, 1) - g, 60)
		local band = BobHeight.Value / 2
		local now = tick()
		local v = ctl.V
		if ctl.Push then
			if v > 0 and y + v * dt + v * v / (2 * g) >= goal + band then
				ctl.Push = false
			end
		elseif v < 0 and y + v * dt - v * v / (2 * up) <= goal - band and now - ctl.SwitchAt >= MIN_PHASE then
			ctl.Push, ctl.SwitchAt = true, now
		end
		ctl.V = ctl.Push and math.min(v + up * dt, lift) or math.max(v - g * dt, -lift * 3)
		return ctl.V, ctl.Push
	end

	local function stepLevel(dt, body, hum)
		local y = body.Position.Y
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		local owner
		if grounded then
			void.Ground = y
			void.Active = false
		elseif AntiVoid.Enabled and void.Ground and not store.split then
			if not void.Active and body.AssemblyLinearVelocity.Y < -5 and y < void.Ground - VoidDrop.Value and not floorBelow(body.Position, 400) then
				void.Active = true
				releaseHit()
			end
			if void.Active and floorBelow(body.Position, math.max(y - void.Ground, 0) + 30) then
				void.Active = false
			end
			if void.Active then owner = 'void' end
		else
			void.Active = false
		end
		if not owner and FloatBypass.Enabled and not grounded and not store.split and not floorBelow(body.Position, 400) then
			owner = 'float'
		end
		if not owner or store.dashOn or manual() then
			ctl.Active = false
			return nil, false
		end
		if not ctl.Active or ctl.Owner ~= owner then
			ctl.Active, ctl.Owner = true, owner
			ctl.V = math.clamp(body.AssemblyLinearVelocity.Y, -150, 50)
			ctl.Push, ctl.SwitchAt = false, 0
			ctl.Goal = y
		end
		return level(dt, body, owner == 'void' and void.Ground + VoidHeight.Value or ctl.Goal)
	end

	local function stepHit(now, body, hip, fuel, infinite)
		if not AntiHit.Enabled or store.flyOn or store.dashOn or void.Active then
			releaseHit()
			return false
		end
		local regular = vape.Modules.AntiHit
		if regular and regular.Enabled then
			releaseHit()
			if not jet.Told then
				jet.Told = true
				notif('Booster', 'AntiHit is on, so the Booster AntiHit waits until you turn it off.', 5, 'warning')
			end
			return false
		end
		for i = #dangers, 1, -1 do
			if dangers[i].To < now then table.remove(dangers, i) end
		end
		local danger = dangers[1]
		local threat = canFight() and store.targets({Range = HitRange.Value, Players = true, NPCs = true, Limit = 1})[1]
		if threat or danger then
			hit.Idle = now
		elseif now - hit.Idle > 0.6 then
			releaseHit()
			return false
		end
		local under = floorBelow(body.Position, HitHeight.Value + hip + 20)
		if not under then
			releaseHit()
			return false
		end
		if not hit.Lifted then
			if store.split or store.antiHit or not splitRoot('BoosterAntiHit') then return false end
			hit.Lifted = true
			store.antiHit = 'booster'
		end

		if store.struckAt ~= hit.Seen then
			hit.Seen = store.struckAt
			hit.Struck = now
			hit.GateSince = nil
			hit.Sent += 1
		elseif hit.GateSince and now - hit.GateAt > 0.15 then
			hit.GateSince = nil
		end
		if now - hit.WindowAt >= 1 + lplr:GetNetworkPing() then
			if hit.Sent >= 3 then
				if hit.Landed == 0 then
					hit.Up = math.max(hit.Up - 2.5, 0)
				elseif hit.Up < STRIKE_UP then
					hit.Up = math.min(hit.Up + 0.25, STRIKE_UP)
				end
			end
			hit.Sent, hit.Landed, hit.WindowAt = 0, 0, now
		end

		if not store.strikeGate then store.strikeGate = hit.Gate end
		if not infinite then
			if fuel <= 0.08 and not hit.Resting then
				hit.Resting, hit.RestAt = true, now
			elseif hit.Resting and fuel >= 0.6 then
				hit.Resting = false
			end
		else
			hit.Resting = false
		end

		local spot = Vector3.new(body.Position.X, under.Position.Y + hip, body.Position.Z)
		local top = spot.Y + HitHeight.Value
		store.antiHitAt = now
		hit.ManagedAt = now

		local fighting = now - (store.melee or 0) < 0.4
		local target = HitKeep.Enabled and fighting and store.meleeTarget or nil
		if target and not (target.RootPart and target.RootPart.Parent) then target = nil end
		local reach = math.min(store.meleeRange or 14, 14)
		local strikeY
		if target then
			local far = math.min(reach - 0.75, STRIKE_REACH)
			local aimed = target.RootPart.Position
			local flat = ((aimed - spot) * FLAT).Magnitude
			strikeY = math.clamp(aimed.Y + math.min(far > flat and math.sqrt(far * far - flat * flat) or 0, hit.Up), spot.Y, top)
		end
		local due = target and math.max(store.meleeDue or now, hit.Struck + cooldown()) or nil
		local strike = due and ((due - now <= LEAD and now - due < 0.3) or now - hit.Struck < HOLD)

		hit.WaveStart = hit.WaveStart or now
		local off, rising = wave(now - hit.WaveStart, BOB)
		local y
		if hit.Resting then
			y, rising = spot.Y, false
		elseif strike then
			y = math.max(strikeY - BOB + off, spot.Y)
		else
			y = top - BOB + off
		end
		if danger and room(y, now) < 0 then
			local best, most = y, room(y, now)
			local try = top
			while try >= spot.Y do
				local space = room(try, now)
				if space > most + 0.5 then
					best, most = try, space
				end
				try -= 3
			end
			if room(spot.Y, now) > most + 0.5 then best = spot.Y end
			y = best
		end

		local at = Vector3.new(spot.X, y, spot.Z)
		if target and (at - target.RootPart.Position).Magnitude <= reach - 0.25 then
			if hit.ReachOf ~= target or not hit.ReachSince then
				hit.ReachOf, hit.ReachSince = target, now
			end
		else
			hit.ReachOf, hit.ReachSince = nil, nil
		end
		sendRoot(CFrame.new(at) * body.CFrame.Rotation)
		return y - spot.Y > 0.75 and rising or (hit.Resting and now - hit.RestAt < 0.2)
	end

	local function drive(dt)
		if not entitylib.isAlive or not equipped() then
			shut()
			return
		end
		local now = tick()
		filter(now)
		local body, hum, hip = bodyRoot(), entitylib.character.Humanoid, entitylib.character.HipHeight
		local state = jetState()
		local infinite = InfiniteFuel.Enabled
		if infinite and state then state.Fuel = 1 end
		local fuel = state and state.Fuel or 1

		local force, pushing = stepLevel(dt, body, hum)
		local tapping = stepFall(now, body, hum, hip)
		local bobbing = stepHit(now, body, hip, fuel, infinite)
		local wants = pushing or bobbing or tapping or now - hit.ReleasedAt < 0.4

		if not infinite and fuel <= 0 then
			wants, force = false, nil
			ctl.Active = false
		end
		local native = hold(wants)
		if not native and state and not infinite then
			if wants then
				state.Fuel = math.max(fuel - dt / 3, 0)
			elseif fuel < 1 and not gameFuelRunning() and not airborne(hip) then
				state.Fuel = math.min(fuel + dt / 10, 1)
			end
		end
		setForce(force)
	end

	Booster = vape.Categories.Kits:CreateModule({
		Name = 'Booster',
		Category = 'Ability',
		Tags = {'Experimental'},
		Function = function(callback)
			if callback then
				jet.Told, jet.On, jet.FilterAt = false, false, 0
				hit.Up, hit.Sent, hit.Landed, hit.WindowAt = STRIKE_UP, 0, 0, tick()
				if not equipped() then
					notif('Booster', 'No Jetpack equipped. Buy it in the Booster kit shop, nothing here works until then.', 7, 'warning')
				end

				hit.Gate = function(ent)
					local now = tick()
					if not HitKeep.Enabled or now - hit.ManagedAt > 0.1 then return true end
					hit.GateAt = now
					hit.GateSince = hit.GateSince or now
					if now - hit.GateSince > 0.45 then return true end
					if now - hit.Struck < cooldown() - 0.02 then return false end
					return hit.ReachOf == ent and hit.ReachSince ~= nil and now - hit.ReachSince >= LEAD
				end
				if not store.strikeGate then store.strikeGate = hit.Gate end

				jet.Game, jet.Owned, jet.SearchAt = nil, false, 0
				Booster:Clean(runService.PreSimulation:Connect(function()
					local g = jet.Game
					if not (g and jet.Owned) then return end
					local state = jetState()
					local push = (boosting() or jet.PushFrames > 0) and (not state or state.Fuel > 0)
					if jet.PushFrames > 0 then jet.PushFrames -= 1 end
					if g.Lv.Enabled ~= push then g.Lv.Enabled = push end
				end))
				Booster:Clean(entitylib.Events.LocalAdded:Connect(function()
					jet.Lv, jet.On = nil, false
					jet.Game, jet.Owned, jet.SearchAt = nil, false, 0
					hit.Lifted = false
					if store.antiHit == 'booster' then store.antiHit = nil end
					fall.Peak, fall.Fired, fall.Until = nil, false, 0
					void.Active, void.Ground = false, nil
					table.clear(dangers)
				end))
				Booster:Clean(inputService.InputBegan:Connect(function(input, processed)
					if processed or not entitylib.isAlive then return end
					if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonX then
						jet.UserBoost = entitylib.character.Humanoid.FloorMaterial == Enum.Material.Air
					end
				end))
				Booster:Clean(inputService.InputEnded:Connect(function(input)
					if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonX then
						jet.Reassert = tick() + 0.06
						jet.UserBoost = false
					end
				end))
				if remotes.DamageIndicator then
					Booster:Clean(remotes.DamageIndicator.OnClientEvent:Connect(function(victim)
						local target = store.meleeTarget
						if hit.Lifted and target and victim == target.Character then
							hit.Landed += 1
						end
					end))
				end
				local remote = replicatedStorage:FindFirstChild('Remotes')
				remote = remote and remote:FindFirstChild('ReplicateProjectile')
				if remote then
					Booster:Clean(remote.OnClientEvent:Connect(function(userId, _, name, origin, speed, unit)
						if not (AntiHit.Enabled and HitDodge.Enabled) or userId == lplr.UserId or not entitylib.isAlive then return end
						if typeof(origin) ~= 'Vector3' or typeof(unit) ~= 'Vector3' or type(speed) ~= 'number' then return end
						local data = bedfight.ProjectilesData and bedfight.ProjectilesData[name]
						if type(data) ~= 'table' then return end
						local shooter = playersService:GetPlayerByUserId(userId)
						if shooter and lplr.Team and shooter.Team == lplr.Team and lplr.Team.Name ~= 'Spectators' then return end
						local body = bodyRoot().Position
						local velocity = unit * speed
						local across = velocity * FLAT
						if across.Magnitude < 1 then return end
						local t = ((body - origin) * FLAT):Dot(across) / across.Magnitude ^ 2
						if t <= 0 or t > math.min(data.LifeTime or 5, 4) then return end
						local gravity = typeof(data.Gravity) == 'Vector3' and data.Gravity or Vector3.zero
						local at = origin + velocity * t + gravity * (t * t / 2)
						local blast = data.BlastRadius or 0
						if ((at - body) * FLAT).Magnitude > blast + 8 or #dangers >= 24 then return end
						local now = tick()
						table.insert(dangers, {From = now, To = now + t + 0.35 + math.min(lplr:GetNetworkPing(), 0.4), Y = at.Y, Need = math.max(5, blast + 3)})
					end))
				end
				Booster:Clean(runService.Heartbeat:Connect(drive))
			else
				shut()
				if store.strikeGate == hit.Gate then store.strikeGate = nil end
				table.clear(dangers)
			end
		end,
		Tooltip = 'Experimental: the Booster kit jetpack, split into modules you can use together'
	})

	Subs = Booster:CreateSubModules({Name = 'Booster modules'})
	Booster.SubModules = Subs

	InfiniteFuel = Subs:Create({
		Name = 'InfiniteFuel',
		Default = true,
		Tooltip = 'Keeps your jetpack fuel full',
		Function = function() end
	})

	FloatBypass = Subs:Create({
		Name = 'FloatBypass',
		Tooltip = 'Over the void, presses and releases the jetpack like a player would, so you hover almost level and are not flagged for floating',
		Function = function() end
	})
	BobHeight = FloatBypass:CreateSlider({
		Name = 'Bob height',
		Min = 0.5,
		Max = 3,
		Default = 1,
		Decimal = 10,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How far you rise and fall between presses while hovering'
	})

	NoFallDamage = Subs:Create({
		Name = 'NoFallDamage',
		Tooltip = 'Taps the jetpack once just before you land from a fall that would hurt, like a quick press of Space',
		Function = function(callback)
			if not callback then fall.Peak, fall.Fired, fall.Until = nil, false, 0 end
		end
	})
	MinFall = NoFallDamage:CreateSlider({
		Name = 'Minimum fall',
		Min = 10,
		Max = 30,
		Default = 18,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'Falls shorter than this are left alone'
	})

	AntiVoid = Subs:Create({
		Name = 'AntiVoid',
		Tooltip = 'Holds the jetpack to fly you back up when you fall into the void, then hovers until there is ground below you',
		Function = function(callback)
			if not callback then
				void.Active = false
				setForce(nil)
			end
		end
	})
	VoidDrop = AntiVoid:CreateSlider({
		Name = 'Fall distance',
		Min = 2,
		Max = 30,
		Default = 6,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How far below where you last stood you fall, with only void under you, before it lifts you'
	})
	VoidHeight = AntiVoid:CreateSlider({
		Name = 'Lift to',
		Min = 0,
		Max = 20,
		Default = 5,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How far above where you last stood it lifts you'
	})

	AntiHit = Subs:Create({
		Name = 'AntiHit',
		Tooltip = 'Lifts your hitbox out of sword reach while enemies are close, with the jetpack keeping it up',
		Function = function(callback)
			if not callback then releaseHit() end
		end
	})
	HitRange = AntiHit:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 40,
		Default = 22,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How close an enemy must be before your hitbox lifts'
	})
	HitHeight = AntiHit:CreateSlider({
		Name = 'Hover height',
		Min = 12,
		Max = 24,
		Default = 17,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How high above the ground your hitbox waits'
	})
	HitKeep = AntiHit:CreateToggle({
		Name = 'Keep your hits',
		Default = true,
		Tooltip = 'Brings your hitbox into reach as Killaura lands each hit'
	})
	HitDodge = AntiHit:CreateToggle({
		Name = 'Dodge projectiles',
		Default = true,
		Tooltip = 'Moves your hitbox out of the way of incoming shots'
	})
end)

run(function()
	local AntiBanwave
	local Notify
	local warned = {}
	local userOff = false

	AntiBanwave = vape.Categories.Utility:CreateModule({
		Name = 'AntiBanwave',
		Function = function(callback)
			if callback then
				userOff = false
				local found = disarmAnticheat(true)
				if found == nil then
					notif('AntiBanwave', 'Your executor cannot reach the game\'s anticheat (no getloadedmodules). Capes, bed visuals and speed changes can get this session flagged.', 15, 'alert')
				elseif store.anticheat.Tripped then
					notif('AntiBanwave', 'The anticheat already went off this session, so your actions no longer reach the server. Rejoin to fix it.', 15, 'alert')
				elseif found == 0 and vape.Loaded then
					notif('AntiBanwave', 'The anticheat was not found yet. It is checked again whenever the game sends a new copy.', 8, 'warning')
				end

				AntiBanwave:Clean(vapeEvents.AnticheatBlocked.Event:Connect(function(reason)
					if Notify.Enabled and not warned[reason] then
						warned[reason] = true
						notif('AntiBanwave', 'Stopped a detection: '..reason, 8, 'warning')
					end
				end))
			else
				table.clear(warned)
				if vape.Loaded then
					userOff = true
					disarmAnticheat(false)
					notif('AntiBanwave', 'The anticheat is live again. One detection now cuts you off from the server until you rejoin.', 10, 'alert')
				end
			end
		end,
		ExtraText = function()
			local total = 0
			for _, v in store.anticheat.Blocked do
				total += v
			end
			return total > 0 and total..' stopped' or ''
		end,
		Tooltip = 'Stops the game\'s client check from flagging you'
	})
	Notify = AntiBanwave:CreateToggle({
		Name = 'Notify',
		Default = true,
		Tooltip = 'Tells you what the anticheat tried to flag'
	})

	task.spawn(function()
		repeat task.wait(0.5) until vape.Loaded ~= false
		task.wait(1)
		if vape.Loaded and not userOff and not AntiBanwave.Enabled then
			AntiBanwave:Toggle()
		end
	end)
end)

run(function()
	local AntiHit
	local Range
	local Height
	local Hits
	local Dodge
	local filtered
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	local UP, DOWN, EARLY = 0.75, 0.13, 0.35
	local MAX_DROP = 18
	local SWING, CLEAR = 14.5, 17.5
	local LEAD, HOLD = 0.18, 0.08
	local STRIKE_UP, STRIKE_REACH = 9, 12.5
	local FLAT = Vector3.new(1, 0, 1)
	local strikeUp, sentHits, landedHits, windowAt = STRIKE_UP, 0, 0, 0

	local idle, lastDraw = 0, 0
	local groundAt, downUntil, standing = 0, 0, false
	local peak, lastSpot, stepped
	local managedAt, gateSince, gateAt = 0, nil, 0
	local reachOf, reachSince
	local struckAt, seenStruck = 0, nil
	local dangers = {}

	local function release()
		if store.antiHit then
			store.antiHit = nil
			mergeRoot('AntiHit')
		end
		reachOf, reachSince, peak, lastSpot, stepped = nil, nil, nil, nil, nil
	end

	local function reach()
		return math.min(store.meleeRange or 14, 14)
	end

	local function cooldown()
		local data = store.tools.sword and bedfight.SwordsData and bedfight.SwordsData[store.tools.sword]
		return type(data) == 'table' and data.DamageCooldown or 0.3
	end

	local function incoming(now)
		for i = #dangers, 1, -1 do
			if dangers[i].To < now then
				table.remove(dangers, i)
			end
		end
		return dangers[1]
	end

	local function room(y, now)
		local least = math.huge
		for _, shot in dangers do
			if now >= shot.From then
				least = math.min(least, math.abs(shot.Y - y) - shot.Need)
			end
		end
		return least
	end

	AntiHit = vape.Categories.Blatant:CreateModule({
		Name = 'AntiHit',
		Function = function(callback)
			if callback then
				store.strikeGate = function(ent)
					local now = tick()
					if not Hits.Enabled or now - managedAt > 0.1 then return true end
					gateAt = now
					gateSince = gateSince or now
					if now - gateSince > 0.45 then return true end
					if now - struckAt < cooldown() - 0.02 then return false end
					return reachOf == ent and reachSince ~= nil and now - reachSince >= LEAD
				end

				AntiHit:Clean(entitylib.Events.LocalRemoved:Connect(function()
					store.antiHit = nil
					table.clear(dangers)
				end))

				strikeUp, sentHits, landedHits, windowAt = STRIKE_UP, 0, 0, tick()
				if remotes.DamageIndicator then
					AntiHit:Clean(remotes.DamageIndicator.OnClientEvent:Connect(function(victim)
						local target = store.meleeTarget
						if target and victim == target.Character then
							landedHits += 1
						end
					end))
				end

				local remote = replicatedStorage:FindFirstChild('Remotes')
				remote = remote and remote:FindFirstChild('ReplicateProjectile')
				if remote then
					AntiHit:Clean(remote.OnClientEvent:Connect(function(userId, _, name, origin, speed, unit)
						if not Dodge.Enabled or userId == lplr.UserId or not entitylib.isAlive then return end
						if typeof(origin) ~= 'Vector3' or typeof(unit) ~= 'Vector3' or type(speed) ~= 'number' then return end
						local data = bedfight.ProjectilesData and bedfight.ProjectilesData[name]
						if type(data) ~= 'table' then return end
						local shooter = playersService:GetPlayerByUserId(userId)
						if shooter and lplr.Team and shooter.Team == lplr.Team and lplr.Team.Name ~= 'Spectators' then return end
						local body = bodyRoot().Position
						local velocity = unit * speed
						local across = velocity * FLAT
						if across.Magnitude < 1 then return end
						local t = ((body - origin) * FLAT):Dot(across) / across.Magnitude ^ 2
						if t <= 0 or t > math.min(data.LifeTime or 5, 4) then return end
						local gravity = typeof(data.Gravity) == 'Vector3' and data.Gravity or Vector3.zero
						local at = origin + velocity * t + gravity * (t * t / 2)
						local blast = data.BlastRadius or 0
						if ((at - body) * FLAT).Magnitude > blast + 8 then return end
						if #dangers >= 24 then return end
						local now = tick()
						local late = math.min(lplr:GetNetworkPing(), 0.4)
						table.insert(dangers, {From = now, To = now + t + 0.35 + late, Y = at.Y, Need = math.max(5, blast + 3)})
					end))
				end

				AntiHit:Clean(runService.Heartbeat:Connect(function()
					if not entitylib.isAlive or store.flyOn or store.dashOn then
						release()
						return
					end
					local now = tick()
					local danger = incoming(now)
					local threat = canFight() and store.targets({Range = Range.Value, Players = true, NPCs = true, Limit = 1})[1]
					if threat or danger then
						idle = now
					elseif now - idle > 0.6 then
						release()
						return
					end
					if not store.antiHit then
						if not ((threat or danger) and splitRoot('AntiHit')) then return end
						store.antiHit = true
						groundAt, downUntil, standing = now, 0, false
					end
					if store.struckAt ~= seenStruck then
						seenStruck = store.struckAt
						struckAt = now
						gateSince = nil
						sentHits += 1
					elseif gateSince and now - gateAt > 0.15 then
						gateSince = nil
					end
					if now - windowAt >= 1 + lplr:GetNetworkPing() then
						if sentHits >= 3 then
							if landedHits == 0 then
								strikeUp = math.max(strikeUp - 2.5, 0)
							elseif strikeUp < STRIKE_UP then
								strikeUp = math.min(strikeUp + 0.25, STRIKE_UP)
							end
						end
						sentHits, landedHits, windowAt = 0, 0, now
					end

					local fighting = now - (store.melee or 0) < 0.4
					local held = inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and heldName()
					if held then
						if bedfight.RangedData and bedfight.RangedData[held] then
							lastDraw = now
						elseif Hits.Enabled and not fighting and threat and bedfight.SwordsData and bedfight.SwordsData[held] and (threat.RootPart.Position - bodyRoot().Position).Magnitude < SWING + 2 then
							lastDraw = now
						end
					end
					local body = bodyRoot()
					local hip = entitylib.character.HipHeight
					local container = workspace:FindFirstChild('PlayersContainer') or lplr.Character
					if filtered ~= container then
						filtered = container
						rayCheck.FilterDescendantsInstances = {container, gameCamera}
					end
					local under = now - lastDraw >= 0.3 and workspace:Raycast(body.Position, Vector3.new(0, -(MAX_DROP + hip + 2), 0), rayCheck)
					if not under then
						if entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
							groundAt, peak = now, nil
						end
						standing, downUntil = false, 0
						reachOf, reachSince = nil, nil
						return
					end
					local spot = Vector3.new(body.Position.X, under.Position.Y + hip, body.Position.Z)
					store.antiHitAt = now
					managedAt = now

					local stand = spot
					if peak and peak - spot.Y > MAX_DROP + 1.5 then
						if lastSpot and not stepped and ((lastSpot - spot) * FLAT).Magnitude < 12 then
							stand = lastSpot
						end
					else
						lastSpot, stepped = spot, nil
					end

					if standing and now >= downUntil then
						standing = false
						groundAt = now
						peak = stand.Y
						if stand ~= spot then
							stepped = true
							stand = spot
						end
					end

					local top = spot.Y + Height.Value
					local target = Hits.Enabled and fighting and store.meleeTarget or nil
					if target and not (target.RootPart and target.RootPart.Parent) then
						target = nil
					end
					local strikeY, grounded
					if target then
						local far = math.min(reach() - 0.75, STRIKE_REACH)
						local aimed = target.RootPart.Position
						local flat = ((aimed - spot) * FLAT).Magnitude
						strikeY = math.clamp(aimed.Y + math.min(far > flat and math.sqrt(far * far - flat * flat) or 0, strikeUp), spot.Y, top)
						grounded = (aimed - spot).Magnitude <= far
					end
					local due = target and math.max(store.meleeDue or now, struckAt + cooldown()) or nil
					local strike = due and ((due - now <= LEAD and now - due < 0.3) or now - struckAt < HOLD)
					local since = now - groundAt
					local clear = not threat or (threat.RootPart.Position - spot).Magnitude > CLEAR

					local hold = danger and since < 0.85 and room(stand.Y, now) < 0
					local y
					if standing and not hold then
						y = stand.Y
					elseif standing then
						standing, downUntil = false, 0
						y = top
					elseif not hold and (stand ~= spot or since >= UP) then
						standing, downUntil = true, now + DOWN
						y = stand.Y
					elseif since >= EARLY and clear and (not danger or room(stand.Y, now) >= 0) then
						standing, downUntil = true, now + DOWN
						y = stand.Y
					elseif strike then
						y = strikeY
					else
						y = top
					end
					if danger and not standing and room(y, now) < 0 then
						local best, most = y, room(y, now)
						local try = top
						while try >= spot.Y + 3 do
							local space = room(try, now)
							if space > most + 0.5 then
								best, most = try, space
							end
							try -= 3
						end
						y = best
					end
					if standing and strike and grounded and now + HOLD > downUntil then
						downUntil = now + HOLD
					end

					local at = Vector3.new(stand.X, y, stand.Z)
					peak = math.max(peak or y, y)
					if target and (at - target.RootPart.Position).Magnitude <= reach() - 0.25 then
						if reachOf ~= target or not reachSince then
							reachOf, reachSince = target, now
						end
					else
						reachOf, reachSince = nil, nil
					end
					sendRoot(CFrame.new(at) * body.CFrame.Rotation)
				end))
			else
				store.strikeGate = nil
				table.clear(dangers)
				release()
			end
		end,
		Tooltip = 'Lifts your hitbox out of sword reach while enemies are close'
	})
	Range = AntiHit:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 40,
		Default = 22,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How close an enemy must be before your hitbox lifts'
	})
	Height = AntiHit:CreateSlider({
		Name = 'Hover height',
		Min = 12,
		Max = 18,
		Default = 17,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How high above the ground your hitbox waits'
	})
	Hits = AntiHit:CreateToggle({
		Name = 'Keep your hits',
		Default = true,
		Tooltip = 'Brings your hitbox into reach as Killaura lands each hit'
	})
	Dodge = AntiHit:CreateToggle({
		Name = 'Dodge projectiles',
		Default = true,
		Tooltip = 'Moves your hitbox out of the way of incoming shots'
	})
end)

run(function()
	local AntiVoid
	local Mode
	local Drop
	local Notify
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true
	local SPACING, KEEP, SAMPLE = 3, 80, 0.1
	local STEP, SPEED = 12, 300

	local function filter()
		local list = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
		local fake = workspace:FindFirstChild('FakeBlocksContainer')
		if fake then table.insert(list, fake) end
		rayCheck.FilterDescendantsInstances = list
	end

	local function floorAt(position, depth)
		local hit = workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -(depth + 1), 0), rayCheck)
		if hit and hit.Instance.Transparency < 1 then return hit end
	end

	local function settle(position, height)
		local hit = floorAt(position - Vector3.new(0, height - 1, 0), 3)
		if not hit then return end
		local goal = position
		local part = hit.Instance
		if not part:IsA('Terrain') then
			local half = part.Size / 2
			local at = part.CFrame:PointToObjectSpace(hit.Position)
			local top = part.CFrame:PointToWorldSpace(Vector3.new(
				half.X > 1.5 and math.clamp(at.X, 1.5 - half.X, half.X - 1.5) or 0,
				at.Y,
				half.Z > 1.5 and math.clamp(at.Z, 1.5 - half.Z, half.Z - 1.5) or 0
			))
			goal = Vector3.new(top.X, hit.Position.Y + height, top.Z)
			if not floorAt(goal - Vector3.new(0, height - 1, 0), 3) then return end
		end
		if workspace:Raycast(goal, Vector3.new(0, 3, 0), rayCheck) then return end
		return goal
	end

	AntiVoid = vape.Categories.Blatant:CreateModule({
		Name = 'AntiVoid',
		Function = function(callback)
			if callback then
				local trail, sampled, moving, latest = {}, 0, false, nil
				local tried, told = 0, false
				AntiVoid:Clean(entitylib.Events.LocalAdded:Connect(function()
					table.clear(trail)
					latest = nil
				end))

				local function remember(position)
					local last = trail[#trail]
					if last and (last - position).Magnitude < SPACING then return end
					for i = #trail, 1, -1 do
						if (trail[i] - position).Magnitude < SPACING then
							table.remove(trail, i)
						end
					end
					table.insert(trail, position)
					if #trail > KEEP then table.remove(trail, 1) end
				end

				local function lastFooting(height)
					local spot = latest and settle(latest, height)
					if spot then return spot end
					for i = #trail, math.max(#trail - 15, 1), -1 do
						spot = settle(trail[i], height)
						if spot then return spot end
					end
				end

				local function bringBack(root, spot)
					moving = true
					task.spawn(function()
						local goal = CFrame.new(spot + Vector3.new(0, 0.5, 0)) * root.CFrame.Rotation
						while entitylib.isAlive and AntiVoid.Enabled and root.Parent do
							local gap = goal.Position - root.Position
							local step = SPEED * runService.Heartbeat:Wait()
							root.AssemblyLinearVelocity = Vector3.zero
							if gap.Magnitude <= math.max(step, STEP) then
								root.CFrame = goal
								break
							end
							root.CFrame = CFrame.new(root.Position + gap.Unit * step) * goal.Rotation
						end
						if root.Parent then root.AssemblyLinearVelocity = Vector3.zero end
						moving = false
					end)
				end

				local held
				local function release()
					held = nil
					mergeRoot('AntiVoid')
				end
				AntiVoid:Clean(release)

				local function hitbox(hum, root, height)
					if held then
						if not (store.split and store.split.Owners.AntiVoid) then
							held = nil
							return true
						end
						sendRoot(held)
						if hum.FloorMaterial ~= Enum.Material.Air then
							release()
						elseif held.Position.Y - root.Position.Y > Drop.Value and not workspace:Raycast(root.Position, Vector3.new(0, -400, 0), rayCheck) then
							root.CFrame = held
							root.AssemblyLinearVelocity = Vector3.zero
							release()
							if Notify.Enabled then
								notif('AntiVoid', 'Put you back on your hitbox.', 3)
							end
						end
						return true
					end
					if hum.FloorMaterial ~= Enum.Material.Air or store.flyOn or store.split or not latest then return false end
					if not isnetworkowner(realRoot()) then return false end
					if workspace:Raycast(root.Position, Vector3.new(0, -400, 0), rayCheck) then return false end
					local spot = lastFooting(height)
					if spot and splitRoot('AntiVoid') then
						held = CFrame.new(spot) * root.CFrame.Rotation
						sendRoot(held)
					end
					return true
				end

				AntiVoid:Clean(runService.Heartbeat:Connect(function()
					if moving or not entitylib.isAlive then return end
					local hum, root = entitylib.character.Humanoid, bodyRoot()
					local height = entitylib.character.HipHeight + root.Size.Y / 2
					filter()
					if hum.FloorMaterial ~= Enum.Material.Air then
						if tick() - sampled >= SAMPLE then
							sampled = tick()
							local below = floorAt(root.Position, height + 1.5)
							if below then
								latest = Vector3.new(root.Position.X, below.Position.Y + height, root.Position.Z)
								remember(latest)
							end
						end
						if not held then
							return
						end
					end
					if Mode.Value == 'Hitbox' then
						hitbox(hum, root, height)
						return
					end
					if store.flyOn or store.dashOn or not latest then return end
					if root.AssemblyLinearVelocity.Y > -5 then return end
					if latest.Y - root.Position.Y < Drop.Value then return end
					if not isnetworkowner(realRoot()) then return end
					if workspace:Raycast(root.Position, Vector3.new(0, -400, 0), rayCheck) then return end

					if Mode.Value == 'Block' then
						if tick() - tried < 0.15 then return end
						tried = tick()
						local placed, why = store.catchBlock('AntiVoid', 0.1)
						task.delay(0.3, function()
							if tick() - tried >= 0.3 then
								syncTool('AntiVoid')
							end
						end)
						if placed then
							told = false
							return
						end
						if why ~= 'none' then return end
						if not told and Notify.Enabled then
							told = true
							notif('AntiVoid', 'No blocks left, so you are taken back instead.', 3, 'warning')
						end
					end
					local spot = lastFooting(height)
					if not spot then return end
					bringBack(root, spot)
					if Notify.Enabled then
						notif('AntiVoid', 'Put you back where you last stood.', 3)
					end
				end))
			end
		end,
		Tooltip = 'Prevents you from falling into the void'
	})
	Mode = AntiVoid:CreateDropdown({
		Name = 'Mode',
		List = {'Hitbox', 'Teleport', 'Block'},
		Default = 'Hitbox',
		Tooltip = 'Hitbox - keeps your hitbox on the ground\nTeleport - takes you back to the ground\nBlock - puts a block under you'
	})
	Drop = AntiVoid:CreateSlider({
		Name = 'Fall distance',
		Min = 4,
		Max = 40,
		Default = 10,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How far you fall before it brings you back'
	})
	Notify = AntiVoid:CreateToggle({
		Name = 'Notify',
		Default = true
	})
end)

run(function()
	local NoFallDamage
	local Trigger
	local Lethal
	local Notify
	local FREE = 18
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	NoFallDamage = vape.Categories.Blatant:CreateModule({
		Name = 'NoFallDamage',
		Function = function(callback)
			if not callback then return end
			local peak, tried, told = nil, 0, false
			NoFallDamage:Clean(runService.Heartbeat:Connect(function()
				if not entitylib.isAlive or store.flyOn or store.dashOn or store.split then
					peak = nil
					return
				end
				local hum, root = entitylib.character.Humanoid, entitylib.character.RootPart
				local y = root.Position.Y
				if hum.FloorMaterial ~= Enum.Material.Air then
					peak = y
					return
				end
				peak = math.max(peak or y, y)
				local fallen = peak - y
				if fallen < Trigger.Value or root.AssemblyLinearVelocity.Y > -10 or tick() - tried < 0.15 then return end
				rayCheck.FilterDescendantsInstances = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
				local hit = workspace:Raycast(root.Position, Vector3.new(0, -400, 0), rayCheck)
				if not hit then return end
				local height = entitylib.character.HipHeight + root.Size.Y / 2
				local drop = peak - (hit.Position.Y + height)
				if drop <= FREE then return end
				if Lethal.Enabled and (drop - 20) * 2 < entitylib.character.Humanoid.Health then return end
				if root.Position.Y - height - hit.Position.Y < 1.5 then return end
				tried = tick()
				local placed, why = store.catchBlock('NoFallDamage')
				if placed then
					told = false
				elseif why == 'none' and not told and Notify.Enabled then
					told = true
					notif('NoFallDamage', 'You have no blocks to land on.', 3, 'warning')
				end
				task.delay(0.3, function()
					if tick() - tried >= 0.3 then
						syncTool('NoFallDamage')
					end
				end)
			end))
		end,
		Tooltip = 'Prevents fall damage by placing a block under you'
	})
	Trigger = NoFallDamage:CreateSlider({
		Name = 'Catch after',
		Min = 4,
		Max = 16,
		Default = 12,
		Suffix = 'studs',
		Tooltip = 'How far you fall before a block is placed under you'
	})
	Lethal = NoFallDamage:CreateToggle({
		Name = 'Only lethal falls',
		Tooltip = 'Only catches a fall that would kill you'
	})
	Notify = NoFallDamage:CreateToggle({
		Name = 'Notify',
		Default = true
	})
end)

run(function()
	local TPGlide
	local Direction
	local StopBed
	local BedRange
	local Rest
	local Notify
	local LINE = Color3.fromRGB(211, 120, 255)
	local RAY = Color3.fromRGB(80, 220, 255)
	local NEXT = Color3.fromRGB(99, 220, 130)
	local HOP_SPEED = 300
	local BODY_RATE, BODY_SPEED = 3, 160
	local LANES = {3, 8, 14}
	local MAX_HOP, MAX_UP, MAX_DOWN, MAX_CHECKS = 100, 30, 18, 60
	local ANGLES = {0, 20, -20, 40, -40, 60, -60, 80, -80}
	local ONWARD = {0, 30, -30}
	local BEHIND = {100, -100, 120, -120, 140, -140, 160, -160, 180}
	local RINGS = {100, 88, 76, 64, 52, 40, 28, 16, 8}
	local LEVELS = {0, 6, -6, 12, -12, 18, -18}
	local GOAL_RINGS = {4, 6, 8, 10, 12, 14}
	local CORNERS = {Vector3.new(1.2, 0, 1.2), Vector3.new(1.2, 0, -1.2), Vector3.new(-1.2, 0, 1.2), Vector3.new(-1.2, 0, -1.2)}
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true
	local boxCheck = OverlapParams.new()
	boxCheck.FilterType = Enum.RaycastFilterType.Exclude
	boxCheck.RespectCanCollide = true
	local st

	local function tell(key, text)
		if not st or st.Told[key] then return end
		st.Told[key] = true
		if Notify.Enabled and not st.Goal then
			notif('TPGlide', text, 3, 'warning')
		end
	end

	local function castDown(origin)
		local from = origin
		for _ = 1, 3 do
			local hit = workspace:Raycast(from, Vector3.new(0, -1500, 0), rayCheck)
			if not hit then return nil end
			if hit.Instance.Transparency < 1 then return hit end
			from = hit.Position - Vector3.new(0, 0.1, 0)
		end
		return nil
	end

	local function clear(x, feet, z)
		return #workspace:GetPartBoundsInBox(CFrame.new(x, feet + 2.9, z), Vector3.new(1.6, 4.6, 1.6), boxCheck) == 0
	end

	local function groundNear(x, feet, z)
		local hit = workspace:Raycast(Vector3.new(x, feet + MAX_UP + 3, z), Vector3.new(0, -(MAX_UP + MAX_DOWN + 3), 0), rayCheck)
		if hit and hit.Normal.Y > 0.7 and hit.Instance.Transparency < 1 then
			return hit
		end
		return nil
	end

	local function firm(x, y, z)
		for _, c in CORNERS do
			local hit = workspace:Raycast(Vector3.new(x + c.X, y + 1.5, z + c.Z), Vector3.new(0, -5, 0), rayCheck)
			if not (hit and hit.Instance.Transparency < 1) then return false end
		end
		return true
	end

	local function cellAt(x, feet, z)
		return Vector3.new(math.round(x / 3) * 3, math.round((feet - 1.5) / 3) * 3, math.round(z / 3) * 3)
	end

	local function blockName()
		for _, pattern in store.catchOrder do
			for item, count in store.inventory do
				if count > 0 and item:find(pattern) and bedfight.Blocks:FindFirstChild(item) then
					return item
				end
			end
		end
		return nil
	end

	local function placeStone(t, now)
		local name = blockName()
		if not name then
			tell('blocks', 'You have no blocks for the next step, so your hitbox is waiting')
			return false
		end
		st.Told.blocks = nil
		equipServer(name, 'TPGlide')
		store.placeBlock(name, t.Cell)
		t.At, t.Tries = now, t.Tries + 1
		st.PlacedAt = now
		task.delay(0.4, function()
			if st and tick() - st.PlacedAt >= 0.39 then
				syncTool('TPGlide')
			end
		end)
		return true
	end

	local function ready(t)
		if not t.Cell then return true end
		local top = t.Pos.Y
		local hit = workspace:Raycast(Vector3.new(t.Pos.X, top + 1, t.Pos.Z), Vector3.new(0, -2, 0), rayCheck)
		return hit ~= nil and math.abs(hit.Position.Y - top) < 0.3
	end

	local function enemyBeds()
		local list = {}
		local container = workspace:FindFirstChild('BedsContainer')
		local team = lplr.Team and lplr.Team.Name
		for _, bed in container and container:GetChildren() or {} do
			if bed:GetAttribute('Team') ~= team then
				local box = bed:FindFirstChild('BedHitbox')
				if box then
					table.insert(list, box.Position)
				end
			end
		end
		return list
	end

	local function nearBed(beds, position)
		for _, bed in beds do
			if (bed - position).Magnitude <= (st.Near or BedRange.Value) then
				return true
			end
		end
		return false
	end

	local function heading(beds)
		if st.Goal then
			local flat = Vector3.new(st.Goal.X - st.Pos.X, 0, st.Goal.Z - st.Pos.Z)
			if flat.Magnitude > 1 then
				st.Dir = flat.Unit
			end
			return st.Dir
		end
		if Direction.Value == 'Nearest enemy bed' then
			local best, most = nil, math.huge
			for _, bed in beds do
				local flat = Vector3.new(bed.X - st.Pos.X, 0, bed.Z - st.Pos.Z)
				if flat.Magnitude > 1 and flat.Magnitude < most then
					best, most = flat.Unit, flat.Magnitude
				end
			end
			if best then
				st.Dir = best
				return best
			end
		end
		local look = gameCamera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			st.Dir = flat.Unit
		end
		return st.Dir
	end

	local function onward(option, dir, hop)
		for _, angle in ONWARD do
			local way = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(dir)
			for _, share in {0.6, 1} do
				local p = option.Pos + way * hop * share
				if groundNear(p.X, option.Pos.Y, p.Z) then return true end
			end
		end
		return false
	end

	local function visitedPenalty(x, z, hop)
		for _, spot in st.Visited do
			if (spot.X - x) ^ 2 + (spot.Z - z) ^ 2 < 144 then
				return hop * 0.6
			end
		end
		return 0
	end

	local function tryAngles(angles, options, dir, hop, stones, beds)
		local pos, feet = st.Pos, st.Feet
		for _, angle in angles do
			local way = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(dir)
			local covered, seen = 0, 0
			for i = #RINGS, 1, -1 do
				local d = RINGS[i]
				if d <= hop then
					local x, z = pos.X + way.X * d, pos.Z + way.Z * d
					local hit = groundNear(x, feet, z)
					seen += 1
					if hit then
						covered += 1
						local size = hit.Instance.Size
						if math.max(size.X, size.Y, size.Z) <= 3.1 then
							x, z = hit.Instance.Position.X, hit.Instance.Position.Z
						end
						local y = hit.Position.Y
						local dx, dy, dz = x - pos.X, y - feet, z - pos.Z
						local ahead = dx * dir.X + dz * dir.Z
						if (ahead >= 3 or st.Stuck) and dx * dx + dy * dy + dz * dz <= hop * hop and dx * dx + dz * dz > 4 then
							local side = math.abs(dx * dir.Z - dz * dir.X)
							local landing = Vector3.new(x, y, z)
							local score = ahead + covered / seen * hop * 0.35 - math.abs(dy) * 0.5 - side * 0.1 - visitedPenalty(x, z, hop)
							if #beds > 0 and nearBed(beds, landing) then
								score += hop
							end
							local goal = st.Goal
							if goal and (x - goal.X) ^ 2 + (z - goal.Z) ^ 2 < 1600 then
								score -= math.abs(y - goal.Y) * 0.5
							end
							table.insert(options, {Pos = landing, Dist = d, Score = score})
						end
					elseif stones and d >= 6 and (math.abs(angle) <= 20 or st.Stuck) then
						table.insert(options, {
							X = x,
							Z = z,
							Dist = d,
							Stone = true,
							Score = d * way:Dot(dir) - hop * 0.5 - (angle ~= 0 and 6 or 0) - visitedPenalty(x, z, hop)
						})
					end
				end
			end
		end
	end

	local function free(a, b)
		return workspace:Spherecast(a, 1.3, b - a, rayCheck) == nil
	end

	local function route(a, b)
		local top = math.max(a.Y, b.Y)
		for _, lift in LANES do
			local y = top + lift
			if y - b.Y <= 20 then
				local p1, p2 = Vector3.new(a.X, y, a.Z), Vector3.new(b.X, y, b.Z)
				if free(a, p1) and free(p1, p2) and free(p2, b) then
					return {a, p1, p2, b}
				end
			end
		end
		if st.Through then
			return {a, b}
		end
		return nil
	end

	local exposed

	local function landNear(goal, hop)
		local from = Vector3.new(st.Pos.X, st.Feet, st.Pos.Z)
		local best, bestScore, bestRoute
		for _, r in GOAL_RINGS do
			for i = 0, 11 do
				local a = i * math.pi / 6
				local x, z = goal.X + math.cos(a) * r, goal.Z + math.sin(a) * r
				local hit = workspace:Raycast(Vector3.new(x, goal.Y + 3.5, z), Vector3.new(0, -16, 0), rayCheck)
				if hit and hit.Normal.Y > 0.7 and hit.Instance.Transparency < 1 and (not st.Open or exposed(Vector3.new(x, hit.Position.Y + 2, z), goal)) then
					local y = hit.Position.Y
					local spot = Vector3.new(x, y, z)
					local length = (spot - from).Magnitude
					if length <= hop + 2 and math.abs(y - goal.Y) <= 7 and math.abs(y - st.Feet) <= 24 and clear(x, y, z) and firm(x, y, z) then
						local score = r * 1.5 + length * 0.2
						if not bestScore or score < bestScore then
							local pts = route(st.Pos, spot + Vector3.new(0, st.Offset, 0))
							if pts then
								best, bestScore, bestRoute = spot, score, pts
							end
						end
					end
				end
			end
			if best and r >= 6 then break end
		end
		return best, bestRoute
	end

	function exposed(from, goal)
		return workspace:Raycast(from, goal - from, rayCheck) == nil
	end

	local DIRS = {
		{1, 0, 0, 1}, {-1, 0, 0, 1}, {0, 0, 1, 1}, {0, 0, -1, 1}, {0, 1, 0, 1.2}, {0, -1, 0, 1.2},
		{1, 0, 1, 1.41}, {1, 0, -1, 1.41}, {-1, 0, 1, 1.41}, {-1, 0, -1, 1.41}
	}

	local function gridPlan(goal, hop)
		local offset = st.Offset
		local grid = st.Grid
		if not grid or tick() - grid.At > 2 then
			grid = {Cache = {}, At = tick()}
			st.Grid = grid
		end
		local cache = grid.Cache
		local function open(i, j, k)
			local key = (i + 512) * 1048576 + (j + 512) * 1024 + (k + 512)
			local v = cache[key]
			if v == nil then
				v = #workspace:GetPartBoundsInBox(CFrame.new(i * 3, j * 3, k * 3), Vector3.new(2.6, 2.6, 2.6), boxCheck) == 0
				cache[key] = v
			end
			return v
		end
		local function body(i, j, k)
			return open(i, j, k) and open(i, j + 1, k)
		end
		local function feetAt(i, j, k)
			return Vector3.new(i * 3, j * 3 - 1.5, k * 3)
		end
		local si, sj, sk = math.round(st.Pos.X / 3), math.round((st.Feet + 1.5) / 3), math.round(st.Pos.Z / 3)
		local gi, gj, gk = math.round(goal.X / 3), math.round((goal.Y + 1.5) / 3), math.round(goal.Z / 3)
		local loI, hiI = math.min(si, gi) - 8, math.max(si, gi) + 8
		local loJ, hiJ = math.min(sj, gj) - 8, math.max(sj, gj) + 8
		local loK, hiK = math.min(sk, gk) - 8, math.max(sk, gk) + 8
		local radius = math.max(st.Near or 6, 6)

		local nodes, heap, size = {}, {}, 0
		local function push(node)
			size += 1
			local at = size
			heap[at] = node
			while at > 1 do
				local up = at // 2
				if heap[up].F <= node.F then break end
				heap[at], heap[up] = heap[up], node
				at = up
			end
		end
		local function pop()
			local top = heap[1]
			local last = heap[size]
			heap[size] = nil
			size -= 1
			if size > 0 then
				heap[1] = last
				local at = 1
				while true do
					local l = at * 2
					if l > size then break end
					local r = l + 1
					local c = (r <= size and heap[r].F < heap[l].F) and r or l
					if heap[c].F >= last.F then break end
					heap[at], heap[c] = heap[c], last
					at = c
				end
			end
			return top
		end
		local function heur(i, j, k)
			local dx, dy, dz = i - gi, j - gj, k - gk
			return math.sqrt(dx * dx + dy * dy + dz * dz)
		end

		local start = {I = si, J = sj, K = sk, G = 0, F = heur(si, sj, sk)}
		nodes[(si + 512) * 1048576 + (sj + 512) * 1024 + (sk + 512)] = start
		push(start)
		local ending, fallback, fallbackDistance
		local t0, count = os.clock(), 0
		while size > 0 and count < 1500 and os.clock() - t0 < 0.03 do
			local node = pop()
			if not node.Closed then
				node.Closed = true
				count += 1
				local i, j, k = node.I, node.J, node.K
				if (node == start or body(i, j, k)) and not open(i, j - 1, k) then
					local feet = feetAt(i, j, k)
					local d = (feet + Vector3.new(0, 2, 0) - goal).Magnitude
					if d <= radius and math.abs(feet.Y - goal.Y) <= 7 and (not st.Open or exposed(feet + Vector3.new(0, 2, 0), goal)) then
						ending = node
						break
					end
					if not fallbackDistance or d < fallbackDistance - 0.5 then
						fallback, fallbackDistance = node, d
					end
				end
				for _, dir in DIRS do
					local ni, nj, nk = i + dir[1], j + dir[2], k + dir[3]
					if ni >= loI and ni <= hiI and nj >= loJ and nj <= hiJ and nk >= loK and nk <= hiK and body(ni, nj, nk)
						and (dir[1] == 0 or dir[3] == 0 or (body(i + dir[1], j, k) and body(i, j, k + dir[3]))) then
						local key = (ni + 512) * 1048576 + (nj + 512) * 1024 + (nk + 512)
						local g = node.G + dir[4]
						local other = nodes[key]
						if not other then
							other = {I = ni, J = nj, K = nk, G = g, F = g + heur(ni, nj, nk), Parent = node}
							nodes[key] = other
							push(other)
						elseif not other.Closed and g < other.G then
							other.G, other.F, other.Parent = g, g + heur(ni, nj, nk), node
							push(other)
						end
					end
				end
			end
		end
		ending = ending or fallback
		if not ending or ending == start then return nil end

		local path = {}
		local at = ending
		while at do
			table.insert(path, 1, at)
			at = at.Parent
		end
		local points = {st.Pos}
		for n = 2, #path do
			local f = feetAt(path[n].I, path[n].J, path[n].K)
			points[n] = f + Vector3.new(0, offset, 0)
		end
		local reach = {0}
		for n = 2, #points do
			reach[n] = reach[n - 1] + (points[n] - points[n - 1]).Magnitude
		end

		local tried = 0
		for n = #path, 2, -1 do
			local node = path[n]
			if reach[n] <= hop * 1.6 and not open(node.I, node.J - 1, node.K) and body(node.I, node.J, node.K) then
				local feet = feetAt(node.I, node.J, node.K)
				local rise = feet.Y - st.Feet
				if rise <= MAX_UP and rise >= -MAX_DOWN then
					tried += 1
					local out = {points[1]}
					local a = 1
					local peak = points[1].Y
					while a < n do
						local b = n
						while b > a + 1 and not free(points[a], points[b]) do
							b = a + math.ceil((b - a) / 2)
						end
						table.insert(out, points[b])
						peak = math.max(peak, points[b].Y)
						a = b
					end
					local length = 0
					for m = 2, #out do
						length += (out[m] - out[m - 1]).Magnitude
					end
					if length <= hop + 2 and peak - points[n].Y <= 20 then
						return {Pos = feet, Dist = length, Route = out}
					end
					if tried >= 8 then break end
				end
			end
		end
		return nil
	end

	local function plan()
		local feet = st.Feet
		local goal = st.Goal
		local beds = goal and {goal} or (StopBed.Enabled or Direction.Value == 'Nearest enemy bed') and enemyBeds() or {}
		local dir = heading(beds)
		local hop = math.min(MAX_HOP, st.MaxHop, st.HopCap or math.huge)
		local stones = blockName() ~= nil
		local options = {}
		local scored = (goal or StopBed.Enabled) and beds or {}
		if goal then
			local left = Vector3.new(goal.X - st.Pos.X, 0, goal.Z - st.Pos.Z).Magnitude
			if left <= hop + GOAL_RINGS[#GOAL_RINGS] then
				local spot, pts = landNear(goal, hop)
				if spot then
					return {Pos = spot, Dist = (spot - Vector3.new(st.Pos.X, feet, st.Pos.Z)).Magnitude, Route = pts}
				end
				local inside = gridPlan(goal, hop)
				if inside then
					return inside
				end
			end
			hop = math.min(hop, math.max(left + 2, 8))
		end
		tryAngles(ANGLES, options, dir, hop, stones, scored)
		if st.Stuck then
			tryAngles(BEHIND, options, dir, hop, stones, scored)
		end
		local function best(a, b)
			return a.Score > b.Score
		end
		table.sort(options, best)
		local looked = 0
		for _, option in options do
			if looked >= 4 then break end
			if not option.Stone then
				looked += 1
				if onward(option, dir, hop) then
					option.Score += hop * 0.25
				end
			end
		end
		table.sort(options, best)
		local checks = 0
		for _, option in options do
			if checks >= MAX_CHECKS then break end
			if option.Stone then
				for _, level in LEVELS do
					checks += 1
					local at = feet + level
					if clear(option.X, at, option.Z) then
						local cell = cellAt(option.X, at, option.Z)
						if not st.Bad[tostring(cell)] then
							local _, info = store.buildable(cell)
							if info and not info.Collided and not info.InsideAntiBuild and info.InBounds ~= false then
								local pos = Vector3.new(cell.X, cell.Y + 1.5, cell.Z)
								local pts = route(st.Pos, pos + Vector3.new(0, st.Offset, 0))
								if pts then
									return {Pos = pos, Cell = cell, Tries = 0, Dist = option.Dist, Route = pts}
								end
							end
						end
					end
				end
			else
				checks += 1
				if clear(option.Pos.X, option.Pos.Y, option.Pos.Z) and firm(option.Pos.X, option.Pos.Y, option.Pos.Z) then
					local pts = route(st.Pos, option.Pos + Vector3.new(0, st.Offset, 0))
					if pts then
						return {Pos = option.Pos, Dist = option.Dist, Route = pts}
					end
				end
			end
		end
		if goal then
			local left = Vector3.new(goal.X - st.Pos.X, 0, goal.Z - st.Pos.Z)
			local aim = left.Magnitude > 45 and Vector3.new(st.Pos.X + left.Unit.X * 45, goal.Y, st.Pos.Z + left.Unit.Z * 45) or goal
			local around = gridPlan(aim, hop)
			if around then
				return around
			end
		end
		if not stones then
			local wanted = {}
			tryAngles(ANGLES, wanted, dir, hop, true, scored)
			for _, option in wanted do
				if option.Stone then
					tell('blocks', 'You have no blocks for the next step, so your hitbox is waiting')
					break
				end
			end
		end
		return nil
	end

	local function stop()
		if st and st.Conn then
			st.Conn:Disconnect()
		end
		if st then
			store.flyOn = nil
			syncTool('TPGlide')
		end
		st = nil
	end

	local function merge()
		if store.split and store.split.Owners.TPGlide and entitylib.isAlive then
			local body = bodyRoot()
			body.CFrame = CFrame.new(st.Real.Position) * body.CFrame.Rotation
			body.AssemblyLinearVelocity = Vector3.zero
			mergeRoot('TPGlide')
		end
		stop()
	end

	local function catch(now)
		local gy = st.Ray and st.Ray.Position.Y
		if gy and math.abs(st.Feet - gy) <= 0.6 then
			st.Feet, st.StandSince, st.Catch = gy, now, nil
			return
		end
		local c = st.Catch
		if c and ready(c) then
			st.Feet, st.StandSince, st.Catch = c.Pos.Y, now, nil
			st.Pos = Vector3.new(c.Pos.X, c.Pos.Y + st.Offset, c.Pos.Z)
			return
		end
		if not c then
			local cell = cellAt(st.Pos.X, st.Feet, st.Pos.Z)
			c = {Pos = Vector3.new(cell.X, cell.Y + 1.5, cell.Z), Cell = cell, Tries = 0}
			st.Catch = c
		end
		if not c.At or now - c.At > 1 + lplr:GetNetworkPing() then
			placeStone(c, now)
		end
	end

	local function atGoal()
		local goal = st.Goal
		return goal and (Vector3.new(goal.X - st.Pos.X, 0, goal.Z - st.Pos.Z).Magnitude <= st.Near and math.abs(goal.Y - st.Pos.Y) < 8 or (goal - st.Pos).Magnitude <= st.Near)
	end

	local function moveBody(now)
		local dt = math.min(now - (st.BodyAt or now), 0.1)
		st.BodyAt = now
		local body = bodyRoot()
		local from = body.Position
		local trail = st.Trail
		local target = trail[1] or st.Pos
		if trail[1] and (target - from).Magnitude < 1.5 then
			table.remove(trail, 1)
			target = trail[1] or st.Pos
		end
		local gap = target - from
		local dist = gap.Magnitude
		local speed = (trail[1] or dist > 8) and BODY_SPEED or math.min(dist * BODY_RATE, BODY_SPEED)
		local step = math.min(dist, speed * dt)
		local flat = Vector3.new(gap.X, 0, gap.Z)
		local rotation = body.CFrame.Rotation
		if flat.Magnitude > 1 then
			rotation = rotation:Lerp(CFrame.lookAt(Vector3.zero, flat.Unit), math.min(dt * 8, 1))
		end
		body.CFrame = CFrame.new(dist > 0.05 and from + gap.Unit * step or target) * rotation
		body.AssemblyLinearVelocity = Vector3.zero
	end

	local function frame()
		if not (st and entitylib.isAlive and store.split and store.split.Owners.TPGlide) then
			stop()
			if TPGlide.Enabled then
				TPGlide:Toggle()
			end
			return
		end
		local real, now = st.Real, tick()
		if st.Goal then
			moveBody(now)
		end
		if not isnetworkowner(real) then
			st.Pulled, st.Leg, st.Target, st.Catch = true, nil, nil, nil
			return
		end
		if st.Pulled then
			st.Pulled = false
			st.Pos = real.Position
			table.clear(st.Trail)
			st.Feet = st.Pos.Y - st.Offset
			st.StandSince = nil
			st.Rest = math.min(st.Rest + 0.4, 4)
			st.MaxHop = math.max(st.MaxHop - 10, 40)
			st.Good = 0
			st.Told.pulled = nil
			tell('pulled', ('Your hitbox was pulled back, now resting %.1fs and hopping %d studs at most'):format(st.Rest, st.MaxHop))
		end

		local leg = st.Leg
		if leg then
			local a = math.min((now - leg.T0) / leg.Dur, 1)
			local along, pts = a * leg.Length, leg.Points
			local at = pts[#pts]
			for i = 2, #pts do
				local seg = (pts[i] - pts[i - 1]).Magnitude
				if along <= seg then
					at = pts[i - 1]:Lerp(pts[i], seg > 0 and along / seg or 1)
					break
				end
				along -= seg
			end
			st.Pos = at
			sendRoot(CFrame.new(st.Pos) * st.Rot)
			if a >= 1 then
				st.Leg = nil
				st.Fails = 0
				st.Feet = leg.Feet
				st.StandSince = now
				st.HopCap = nil
				table.clear(st.Bad)
				table.insert(st.Visited, 1, st.Pos)
				st.Visited[9] = nil
				st.Good += 1
				if st.Good >= 3 then
					st.Good = 0
					st.MaxHop = math.min(st.MaxHop + 10, MAX_HOP)
					st.Rest = math.max(st.Rest - 0.2, Rest.Value)
				end
				if st.Stopping then
					return merge()
				end
			end
			return
		end

		sendRoot(CFrame.new(st.Pos) * st.Rot)
		st.Ray = castDown(st.Pos)
		if StopBed.Enabled and TPGlide.Enabled and now >= (st.BedAt or 0) then
			st.BedAt = now + 0.1
			if nearBed(enemyBeds(), st.Pos) then
				if Notify.Enabled then
					notif('TPGlide', 'Reached an enemy bed', 3)
				end
				TPGlide:Toggle()
				return
			end
		end
		if not st.StandSince then
			catch(now)
			if st.Stopping then
				return merge()
			end
			return
		end
		if st.Stopping then
			return merge()
		end
		if atGoal() then
			st.Target = nil
			return
		end

		if not (st.Target and st.Target.At) and now >= (st.PlanAt or 0) then
			st.Target = plan()
			st.PlanAt = now + 0.5
			if st.Target then
				st.Told.blocked = nil
				st.Told.blocks = nil
				st.Fails, st.Through = 0, false
			else
				st.Fails = (st.Fails or 0) + 1
				if st.Fails >= 8 and not st.Through then
					st.Through = true
					tell('walled', 'No open route, so the next hop may cross blocks')
				end
				st.HopCap = nil
				if st.Stuck then
					tell('blocked', 'Nowhere to land around you, so your hitbox is waiting')
				else
					st.Stuck, st.PlanAt = true, now
				end
			end
		end
		local t = st.Target
		if not t then return end
		local stood = now - st.StandSince
		if t.Cell and not ready(t) then
			local ping = lplr:GetNetworkPing()
			if stood >= st.Rest - 0.4 - ping and (not t.At or now - t.At > 1 + ping) then
				if t.Tries >= 3 then
					st.Bad[tostring(t.Cell)] = true
					st.Target = nil
					st.HopCap = t.Dist - 9
					tell('refused', 'A stepping block was refused, trying a shorter hop')
				else
					placeStone(t, now)
				end
			end
			return
		end
		if stood >= st.Rest then
			local to = t.Pos + Vector3.new(0, st.Offset, 0)
			local flat = Vector3.new(to.X - st.Pos.X, 0, to.Z - st.Pos.Z)
			if flat.Magnitude > 0.5 then
				st.Rot = CFrame.lookAt(Vector3.zero, flat.Unit)
			end
			local pts = t.Route or {st.Pos, to}
			local length = 0
			for i = 2, #pts do
				length += (pts[i] - pts[i - 1]).Magnitude
				if st.Goal then
					table.insert(st.Trail, pts[i])
				end
			end
			st.Leg = {Points = pts, Length = length, T0 = now, Dur = math.max(length / HOP_SPEED, 1 / 60), Feet = t.Pos.Y}
			st.Target, st.StandSince, st.Stuck = nil, nil, false
		end
	end

	local function part(name, size, color)
		local p = Instance.new('Part')
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Size = size
		p.Parent = gameCamera
		TPGlide:Clean(p)
		return p
	end

	local function outline(color, adornee)
		local box = Instance.new('SelectionBox')
		box.Color3 = color
		box.SurfaceColor3 = color
		box.SurfaceTransparency = 0.8
		box.LineThickness = 0.04
		box.Adornee = adornee
		box.Parent = gameCamera
		TPGlide:Clean(box)
		return box
	end

	local function makeVisuals()
		local v = {}
		v.Line = part('TPGlideLine', Vector3.new(0.25, 0.25, 0.1), LINE)
		v.Marker = part('TPGlideMarker', Vector3.new(0.2, 2.5, 2.5), LINE)
		v.Marker.Shape = Enum.PartType.Cylinder
		v.Beam = part('TPGlideRay', Vector3.new(0.12, 1, 0.12), RAY)
		v.Cell = part('TPGlideCell', Vector3.new(3, 3, 3), RAY)
		v.Cell.Transparency = 1
		v.NextCell = part('TPGlideNext', Vector3.new(3, 3, 3), NEXT)
		v.NextCell.Transparency = 1
		local board = Instance.new('BillboardGui')
		board.Size = UDim2.fromOffset(120, 24)
		board.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
		board.AlwaysOnTop = true
		local label = Instance.new('TextLabel')
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextColor3 = LINE
		label.TextStrokeTransparency = 0.4
		label.Font = Enum.Font.GothamBold
		label.TextSize = 14
		label.Text = '0 studs'
		label.Parent = board
		board.Parent = v.Marker
		v.Label = label
		v.Box = outline(RAY)
		v.NextBox = outline(NEXT)
		return v
	end

	local function render()
		if not (st and st.Visuals and entitylib.isAlive) then return end
		local v = st.Visuals
		local b, hb = bodyRoot().Position, st.Pos
		local a = Vector3.new(b.X, st.BaseY, b.Z)
		local c = Vector3.new(hb.X, st.BaseY, hb.Z)
		local len = (c - a).Magnitude
		v.Line.Size = Vector3.new(0.25, 0.25, math.max(len, 0.05))
		v.Line.CFrame = len > 0.05 and CFrame.lookAt((a + c) / 2, c) or CFrame.new(a)
		v.Marker.CFrame = CFrame.new(c) * CFrame.Angles(0, 0, math.pi / 2)
		local travelled = math.floor(Vector3.new(hb.X - st.Start.X, 0, hb.Z - st.Start.Z).Magnitude)
		if travelled ~= st.Shown then
			st.Shown = travelled
			v.Label.Text = travelled .. ' studs'
		end

		local hit = st.Ray
		local drop = hit and hb.Y - hit.Position.Y or 400
		v.Beam.Size = Vector3.new(0.12, math.max(drop, 0.05), 0.12)
		v.Beam.CFrame = CFrame.new(hb.X, hb.Y - drop / 2, hb.Z)

		local target
		if hit then
			local inst = hit.Instance
			local s = inst.Size
			if math.max(s.X, s.Y, s.Z) <= 12 then
				target = inst
			else
				local p = hit.Position - hit.Normal * 1.5
				local cell = Vector3.new(math.round(p.X / 3) * 3, math.round(p.Y / 3) * 3, math.round(p.Z / 3) * 3)
				if cell ~= st.CellAt then
					st.CellAt = cell
					v.Cell.CFrame = CFrame.new(cell)
				end
				target = v.Cell
			end
		end
		if target ~= st.Under then
			st.Under = target
			v.Box.Adornee = target
		end

		local t = st.Target
		local nextAt = t and (t.Cell or cellAt(t.Pos.X, t.Pos.Y, t.Pos.Z))
		if nextAt ~= st.NextAt then
			st.NextAt = nextAt
			if nextAt then
				v.NextCell.CFrame = CFrame.new(nextAt)
			end
			v.NextBox.Adornee = nextAt and v.NextCell or nil
		end
	end

	local function begin(real, grounded, dir, goal, near)
		store.flyOn = true
		local list = {gameCamera, real}
		for _, name in {'PlayersContainer', 'FakeBlocksContainer', 'DroppedItemsContainer'} do
			local container = workspace:FindFirstChild(name)
			if container then
				table.insert(list, container)
			end
		end
		if lplr.Character then
			table.insert(list, lplr.Character)
		end
		rayCheck.FilterDescendantsInstances = list
		boxCheck.FilterDescendantsInstances = list
		local offset = entitylib.character.HipHeight
		local feet = real.Position.Y - offset
		local now = tick()
		st = {
			Real = real,
			Pos = real.Position,
			Start = real.Position,
			Offset = offset,
			Feet = feet,
			BaseY = feet,
			Dir = dir,
			Rot = CFrame.lookAt(Vector3.zero, dir),
			Rest = Rest.Value,
			MaxHop = MAX_HOP,
			Good = 0,
			Visited = {},
			Bad = {},
			StandSince = grounded and now - Rest.Value * 0.5 or nil,
			PlacedAt = 0,
			Told = {},
			Goal = goal,
			Near = near,
			Trail = {},
			Fails = 0
		}
		st.Conn = runService.PreSimulation:Connect(frame)
		vape:Clean(st.Conn)
	end

	store.glide = {
		Active = function()
			return st ~= nil and st.Goal ~= nil
		end,
		Start = function(goal, near, open)
			if st then
				if st.Goal and st.Stopping then
					st.Stopping = false
					st.Goal, st.Near, st.Open = goal, near, open
					return true
				end
				return false
			end
			if store.dashOn or not entitylib.isAlive then return false end
			if store.split then
				if store.antiHit and not store.flyOn then
					store.flyOn = 'glide'
				end
				return false
			end
			if store.flyOn and store.flyOn ~= 'glide' then return false end
			local body = entitylib.character.RootPart
			local look = body.CFrame.LookVector
			local dir = Vector3.new(goal.X - body.Position.X, 0, goal.Z - body.Position.Z)
			if dir.Magnitude < 1 then
				dir = Vector3.new(look.X, 0, look.Z)
			end
			if dir.Magnitude < 0.05 then
				dir = Vector3.new(0, 0, -1)
			end
			local grounded = entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air
			local real = splitRoot('TPGlide')
			if not real then
				if store.flyOn == 'glide' then
					store.flyOn = nil
				end
				return false
			end
			begin(real, grounded, dir.Unit, goal, near)
			st.Open = open
			return true
		end,
		Goal = function(goal, near, open)
			if st and st.Goal then
				st.Goal, st.Near, st.Open = goal, near, open
			end
		end,
		Settled = function()
			return st ~= nil and st.Goal ~= nil and not st.Leg and st.StandSince ~= nil and atGoal() and (bodyRoot().Position - st.Pos).Magnitude < 3
		end,
		Action = function()
			if not st then return nil end
			if st.Leg then return 'Hopping' end
			if st.Told.blocks then return 'Out of blocks' end
			if st.Told.blocked then return 'Nowhere to land' end
			if st.Target and st.Target.Cell then return 'Placing a block' end
			return 'Resting'
		end,
		Stop = function()
			if store.flyOn == 'glide' then
				store.flyOn = nil
			end
			if not (st and st.Goal) then return end
			if store.split and store.split.Owners.TPGlide and entitylib.isAlive then
				st.Stopping = true
			else
				stop()
			end
		end
	}

	TPGlide = vape.Categories.Blatant:CreateModule({
		Name = 'TPGlide',
		Function = function(callback)
			if callback then
				if st and st.Stopping and not st.Goal then
					st.Stopping = false
					st.Under, st.CellAt, st.Shown, st.NextAt = nil, nil, nil, nil
					st.Visuals = makeVisuals()
					TPGlide:Clean(runService.RenderStepped:Connect(render))
					return
				end
				local function cancel(text)
					if Notify.Enabled then
						notif('TPGlide', text, 3)
					end
					task.defer(function()
						if TPGlide.Enabled then
							TPGlide:Toggle()
						end
					end)
				end
				if not entitylib.isAlive then return cancel('You need to be alive') end
				if store.split or store.flyOn or store.dashOn then return cancel('Another module is using your hitbox right now') end
				local body = entitylib.character.RootPart
				local look = gameCamera.CFrame.LookVector
				local dir = Vector3.new(look.X, 0, look.Z)
				if dir.Magnitude < 0.05 then
					look = body.CFrame.LookVector
					dir = Vector3.new(look.X, 0, look.Z)
				end
				dir = dir.Unit
				local grounded = entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air
				local real = splitRoot('TPGlide')
				if not real then return cancel('Could not split your hitbox right now') end
				begin(real, grounded, dir)
				st.Visuals = makeVisuals()
				TPGlide:Clean(runService.RenderStepped:Connect(render))
			elseif st and st.Goal then
				return
			else
				if st and store.split and store.split.Owners.TPGlide and entitylib.isAlive then
					st.Stopping, st.Visuals = true, nil
				else
					stop()
				end
			end
		end,
		Tooltip = 'Hops your hitbox across the map, placing blocks only when needed. Turning off brings you to it'
	})
	Direction = TPGlide:CreateDropdown({
		Name = 'Direction',
		List = {'Camera', 'Nearest enemy bed'},
		Tooltip = 'Camera - hops where you look\nNearest enemy bed - heads for the closest bed'
	})
	StopBed = TPGlide:CreateGroup({
		Name = 'Stop near enemy bed',
		Default = true,
		Tooltip = 'Stops once your hitbox is close to an enemy bed'
	})
	BedRange = StopBed:CreateSlider({
		Name = 'Bed range',
		Min = 6,
		Max = 40,
		Default = 15,
		Suffix = 'studs',
		Tooltip = 'How close the hitbox has to get to the bed'
	})
	Rest = TPGlide:CreateSlider({
		Name = 'Rest',
		Min = 1.5,
		Max = 4,
		Default = 1.6,
		Decimal = 10,
		Suffix = 's',
		Tooltip = 'How long your hitbox rests between hops'
	})
	Notify = TPGlide:CreateToggle({
		Name = 'Notify',
		Default = true
	})
end)

run(function()
	local Killaura
	local Targets
	local AttackRange
	local AngleCheck
	local Mouse
	local Limit
	local Swing
	local Face
	local BoxColor
	local TargetColor
	local BoxAnimation
	local BoxStart
	local BoxEnd
	local SwingRange
	local AirChance
	local MaxTargets
	local Sort
	local ContinueSwing
	local AFK
	local GUICheck
	local ParticleTexture
	local ParticleBegin
	local ParticleEnd
	local ParticleSize
	local boxes, shown = {}, {}
	local particles, emitting = {}, {}
	local rng = Random.new()
	local lastInput = tick()
	local nextAnim, continueUntil = 0, 0
	local Custom
	local AttackSpeed
	local Reset
	local SwingOnly
	local Animation
	local AnimationMode
	local AnimationSpeed
	local AnimationTween
	local AnimTween
	local Attacking = false
	local animId = 0
	local anims = vape.Libraries.auraanims
	local pose = Instance.new('Motor6D')
	local VIEW = CFrame.new(2.5, -3, -4) * CFrame.fromOrientation(math.rad(15), 0, 0)
	local tracks, viewTracks = {}, {}
	local nextSwing = 0
	local combo = 1
	local FASTEST, BURST = 1 / 60, 0.08
	local FLAT = Vector3.new(1, 0, 1)
	local burstUntil, turn = 0, 0
	local rolls = setmetatable({}, {__mode = 'k'})

	local function play(cache, animator, anim)
		if not (anim and animator) then return end
		if cache.Animator ~= animator then
			table.clear(cache)
			cache.Animator = animator
		end
		cache[anim] = cache[anim] or animator:LoadAnimation(anim)
		cache[anim]:Play()
	end

	local function swing(sword)
		local data = bedfight.SwordsData[sword]
		if type(data) ~= 'table' then return end
		local set = data.Animations or bedfight.SwordsData.DefaultAnimation
		local anim = set and set.Swing
		if data.AnimationCombo and set then
			anim = set[combo] or anim
			combo = (combo + 2) % data.AnimationCombo + 1
		end
		if not anim then return end
		play(tracks, entitylib.character.Humanoid:FindFirstChildOfClass('Animator'), anim.Animation)
		if heldName() == sword then
			play(viewTracks, bedfight.ViewModelHandler.ViewModelAnimator, anim.ViewModel)
		end
	end

	local function swordCooldown(sword)
		local data = sword and bedfight.SwordsData[sword]
		return type(data) == 'table' and data.DamageCooldown or 0.3
	end

	local function swingPace(sword)
		if Custom.Enabled then
			local data = bedfight.SwordsData[sword]
			return math.max(AttackSpeed.Value, type(data) == 'table' and data.AnimationCooldown or 0.1)
		end
		return swordCooldown(sword)
	end

	local function legitReach(sword)
		local data = sword and bedfight.SwordsData[sword]
		if type(data) ~= 'table' or not data.Range then return 10.5 end
		return data.Range + (data.HitboxSize and data.HitboxSize.Z / 2 or 2.5) + 2.75
	end

	local function guiOpen()
		local gui = lplr:FindFirstChildOfClass('PlayerGui')
		for _, name in {'ItemShopGui', 'TeamUpgradesGui', 'TeamChestGui', 'SettingsGui', 'KitsGui', 'LockerGui'} do
			local screen = gui and gui:FindFirstChild(name)
			if screen and screen:IsA('LayerCollector') and screen.Enabled then
				return true
			end
		end
		return false
	end

	local function particleColor()
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(ParticleBegin.Hue, ParticleBegin.Sat, ParticleBegin.Value)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(ParticleEnd.Hue, ParticleEnd.Sat, ParticleEnd.Value))
		})
	end

	local function airPass(ent, sword, now)
		if not (ent.Humanoid and ent.Humanoid.FloorMaterial == Enum.Material.Air) then return true end
		local roll = rolls[ent]
		if not roll then
			roll = {At = -1, Pass = true}
			rolls[ent] = roll
		end
		if now - roll.At >= swordCooldown(sword) then
			roll.At = now
			roll.Pass = rng:NextNumber(0, 100) <= AirChance:GetRandomValue()
		end
		return roll.Pass
	end

	local function getSwordName()
		if Limit.Enabled then
			local held = heldName()
			return held and type(bedfight.SwordsData[held]) == 'table' and held or nil
		end
		return store.tools.sword
	end

	Killaura = vape.Categories.Blatant:CreateModule({
		Name = 'Killaura',
		Function = function(callback)
			if callback then
				lastInput = tick()
				Killaura:Clean(inputService.InputChanged:Connect(function()
					lastInput = tick()
				end))
				Killaura:Clean(inputService.InputBegan:Connect(function(input, processed)
					lastInput = tick()
					if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
					local held = heldName()
					if held and type(bedfight.SwordsData[held]) == 'table' then
						store.swung = tick()
					end
				end))

				if Animation.Enabled then
					local name = 'AetherAuraPose'
					runService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
						if pose.C0 == CFrame.identity then return end
						local handler = bedfight.ViewModelHandler
						local model = handler and handler.Visible and handler.CurrentViewModel
						local root = model and model.PrimaryPart
						if root then
							root.CFrame = gameCamera.CFrame * VIEW * pose.C0
						end
					end)
					Killaura:Clean(function()
						runService:UnbindFromRenderStep(name)
					end)
					animId += 1
					local id = animId
					task.spawn(function()
						local started = false
						repeat
							if Attacking then
								local first = not started
								started = true
								if AnimationMode.Value == 'Random' then
									anims.Random = {{CFrame = CFrame.Angles(math.rad(math.random(1, 360)), math.rad(math.random(1, 360)), math.rad(math.random(1, 360))), Time = 0.12}}
								end
								for _, v in anims[AnimationMode.Value] or anims.Normal do
									AnimTween = tweenService:Create(pose, TweenInfo.new(first and (AnimationTween.Enabled and 0.001 or 0.1) or v.Time / math.max(AnimationSpeed.Value, 0.05), Enum.EasingStyle.Linear), {
										C0 = v.CFrame
									})
									AnimTween:Play()
									AnimTween.Completed:Wait()
									first = false
									if (not Killaura.Enabled) or (not Attacking) or id ~= animId then break end
								end
							elseif started then
								started = false
								AnimTween = tweenService:Create(pose, TweenInfo.new(AnimationTween.Enabled and 0.001 or 0.3, Enum.EasingStyle.Exponential), {
									C0 = CFrame.identity
								})
								AnimTween:Play()
							end

							if not started then
								task.wait(1 / 60)
							end
						until (not Killaura.Enabled) or (not Animation.Enabled) or id ~= animId
					end)
				end

				repeat
					local list = {}
					local fighting = false
					local sword = canFight() and getSwordName()
					local idle = not sword
						or (Mouse.Enabled and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
						or (SwingOnly.Enabled and tick() - (store.swung or 0) > 0.35)
						or (AFK.Enabled and tick() - lastInput > 30)
						or (GUICheck.Enabled and guiOpen())
					if not idle then
						local root = entitylib.character.RootPart
						local managed = store.antiHit and tick() - (store.antiHitAt or 0) < 0.1
						local from = managed and root.Position or realRoot().Position
						local lead = managed and 0 or math.clamp(lplr:GetNetworkPing() + 0.05, 0, 0.45)
						local reach = AttackRange.Value
						local plrs = store.targets({
							Range = math.max(SwingRange.Value, reach + lead * 40),
							Walls = Targets.Walls.Enabled,
							Players = Targets.Players.Enabled,
							NPCs = Targets.NPCs.Enabled,
							Sort = Sort.Value,
							Limit = 10
						})
						local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
						local hits = {}

						for _, v in plrs do
							local pos = v.RootPart.Position
							local delta = (pos - root.Position) * FLAT
							if AngleCheck.Value < 360 and delta.Magnitude > 0.5 and facing.Magnitude > 0.01 then
								local angle = math.acos(math.clamp(facing.Unit:Dot(delta.Unit), -1, 1))
								if angle > math.rad(AngleCheck.Value) / 2 then continue end
							end
							local close = (pos - from).Magnitude <= reach
							if lead > 0 then
								local ahead = pos + store.motion(v) * FLAT * lead
								close = close or (ahead - from).Magnitude <= reach
							end
							if not close and (pos - root.Position).Magnitude > SwingRange.Value then continue end
							table.insert(list, {Entity = v, Check = close and BoxColor or TargetColor})
							if close then
								table.insert(hits, v)
							end
							targetinfo.Targets[v] = tick() + 1
							if #list >= MaxTargets.Value then break end
						end

						if hits[1] then
							fighting = true
							store.melee = tick()
							store.meleeTarget, store.meleeRange = hits[1], reach
							if targetinfo.Focus then
								targetinfo.Focus[hits[1]] = tick() + 1
							end

							local now = os.clock()
							equipServer(sword, 'Killaura')
							local wait = math.max(Custom.Enabled and AttackSpeed.Value or managed and swordCooldown(sword) or 0, FASTEST)
							store.meleeDue = tick() + nextSwing - now
							local fire = now < burstUntil
							if not fire and now >= nextSwing and (not store.strikeGate or store.strikeGate(hits[1])) then
								store.struckAt = tick()
								nextSwing = now - nextSwing > wait and now + wait or nextSwing + wait
								burstUntil = managed and now + BURST or 0
								fire = true
							end
							if fire then
								local all = managed or wait > 1 / 30
								turn += 1
								for i, v in hits do
									if (all or (turn - 1) % #hits + 1 == i) and airPass(v, sword, now) then
										fireRemote('SwordHit', v.Character, sword)
									end
								end
							end
						end

						if list[1] and Face.Enabled then
							local pos = list[1].Entity.RootPart.Position
							root.CFrame = CFrame.lookAt(root.Position, Vector3.new(pos.X, root.Position.Y, pos.Z))
						end
					end

					if list[1] then
						continueUntil = tick() + ContinueSwing:GetRandomValue() / 1000
					end
					if sword and (list[1] or tick() < continueUntil) and tick() >= nextAnim and not Swing.Enabled and not SwingOnly.Enabled and entitylib.isAlive then
						nextAnim = tick() + swingPace(sword)
						swing(sword)
					end

					Attacking = list[1] ~= nil
					if not fighting and tick() - (store.melee or 0) > 0.25 then
						syncTool('Killaura')
					end
					for i, v in boxes do
						local entry = list[i]
						if entry and not shown[v] then
							v.Size = Vector3.zero
							tweenService:Create(v, TweenInfo.new(BoxStart.Value, Enum.EasingStyle[BoxAnimation.Value]), {Size = Vector3.new(3, 5, 3)}):Play()
						elseif shown[v] and not entry then
							tweenService:Create(v, TweenInfo.new(BoxEnd.Value, Enum.EasingStyle[BoxAnimation.Value]), {Size = Vector3.zero}):Play()
						end
						shown[v] = entry and true or nil
						if entry then
							v.Adornee = entry.Entity.RootPart
							v.Color3 = Color3.fromHSV(entry.Check.Hue, entry.Check.Sat, entry.Check.Value)
							v.Transparency = 1 - entry.Check.Opacity
						end
					end
					for i, v in particles do
						local entry = list[i]
						if entry then
							v.Position = entry.Entity.RootPart.Position
							if not emitting[v] then
								v.Parent = gameCamera
								emitting[v] = true
							end
						elseif emitting[v] then
							v.Parent = nil
							emitting[v] = nil
						end
					end

					runService.Heartbeat:Wait()
				until not Killaura.Enabled
			else
				Attacking = false
				if AnimTween then
					AnimTween:Cancel()
				end
				pose.C0 = CFrame.identity
				syncTool('Killaura')
				for _, v in boxes do
					v.Adornee = nil
					v.Size = Vector3.zero
					shown[v] = nil
				end
				for _, v in particles do
					v.Parent = nil
					emitting[v] = nil
				end
			end
		end,
		Tooltip = 'Attacks players around you without aiming'
	})
	Targets = Killaura:CreateTargets({Players = true})
	SwingRange = Killaura:CreateSlider({
		Name = 'Swing range',
		Min = 1,
		Max = 22,
		Default = 14,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How close someone must be before you start swinging'
	})
	AttackRange = Killaura:CreateSlider({
		Name = 'Attack range',
		Min = 1,
		Max = 14,
		Default = 14,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How far away a target can be'
	})
	Killaura:CreateButton({
		Name = 'Sync to legit ranges',
		Function = function()
			local reach = math.clamp(math.floor(legitReach(store.tools.sword) * 10) / 10, 1, 14)
			SwingRange:SetValue(reach)
			AttackRange:SetValue(reach)
		end,
		Tooltip = 'Limits the range to what the game allows'
	})
	AngleCheck = Killaura:CreateSlider({
		Name = 'Max angle',
		Min = 1,
		Max = 360,
		Default = 360
	})
	AirChance = Killaura:CreateTwoSlider({
		Name = 'Air hit chance',
		Min = 0,
		Max = 100,
		DefaultMin = 100,
		DefaultMax = 100,
		Tooltip = 'Chance to attack a target that is in the air'
	})
	MaxTargets = Killaura:CreateSlider({
		Name = 'Max targets',
		Min = 1,
		Max = 5,
		Default = 1,
		Tooltip = 'How many targets to hit at once'
	})
	Sort = Killaura:CreateDropdown({
		Name = 'Target Mode',
		List = store.sortList,
		Tooltip = 'Who to prefer when several targets are in range'
	})
	Custom = Killaura:CreateGroup({
		Name = 'Custom Attack Speed',
		Function = function(callback)
			nextSwing, nextAnim = 0, 0
		end,
		Tooltip = 'Sets how often hits are sent'
	})
	AttackSpeed = Custom:CreateSlider({
		Name = 'Time between hits',
		Min = 0,
		Max = 1,
		Default = 0.3,
		Decimal = 100,
		Suffix = 's',
		Darker = true,
		Function = function()
			nextSwing, nextAnim = 0, 0
		end,
		Tooltip = 'Time between hits, 0 is as fast as possible'
	})
	Reset = Custom:CreateButton({
		Name = 'Reset to default',
		Function = function()
			AttackSpeed:SetValue(swordCooldown(store.tools.sword))
		end,
		Darker = true,
		Tooltip = 'Sets it back to your sword\'s cooldown'
	})
	ContinueSwing = Killaura:CreateTwoSlider({
		Name = 'Continue swing',
		Min = 0,
		Max = 1000,
		DefaultMin = 0,
		DefaultMax = 0,
		Tooltip = 'Keeps the swing animation going briefly after you stop targeting'
	})
	Mouse = Killaura:CreateToggle({Name = 'Require mouse down'})
	AFK = Killaura:CreateToggle({
		Name = 'AFK check',
		Tooltip = 'Stops attacking while you are away from your keyboard and mouse'
	})
	GUICheck = Killaura:CreateToggle({
		Name = 'GUI check',
		Tooltip = 'Stops attacking while a menu is open'
	})
	Limit = Killaura:CreateToggle({
		Name = 'Limit to items',
		Tooltip = 'Only works while holding the item it uses'
	})
	Swing = Killaura:CreateToggle({Name = 'No Swing'})
	SwingOnly = Killaura:CreateToggle({
		Name = 'Swing only',
		Tooltip = 'Only attacks while swinging manually'
	})
	Animation = Killaura:CreateGroup({
		Name = 'Custom Animation',
		Function = function(callback)
			if Killaura.Enabled then
				Killaura:Toggle()
				Killaura:Toggle()
			end
		end,
		Tooltip = 'Animates your first person arms while attacking'
	})
	local animnames = {}
	for name in anims do
		if name ~= 'Normal' then
			table.insert(animnames, name)
		end
	end
	table.sort(animnames)
	table.insert(animnames, 1, 'Normal')
	AnimationMode = Animation:CreateDropdown({
		Name = 'Animation Mode',
		List = animnames,
		Darker = true
	})
	AnimationSpeed = Animation:CreateSlider({
		Name = 'Animation Speed',
		Min = 0,
		Max = 2,
		Default = 1,
		Decimal = 10,
		Darker = true
	})
	AnimationTween = Animation:CreateToggle({
		Name = 'No Tween',
		Darker = true
	})
	Face = Killaura:CreateToggle({
		Name = 'Face target',
		Tooltip = 'Turns your character toward the target'
	})
	local ShowTargetGroup = Killaura:CreateGroup({
		Name = 'Show target',
		Function = function(callback)
			if callback then
				for i = 1, 5 do
					local box = Instance.new('BoxHandleAdornment')
					box.AlwaysOnTop = true
					box.Size = Vector3.zero
					box.CFrame = CFrame.new(0, -0.5, 0)
					box.ZIndex = 0
					box.Parent = vape.gui
					boxes[i] = box
				end
			else
				for _, v in boxes do
					v:Destroy()
				end
				table.clear(boxes)
				table.clear(shown)
			end
		end
	})
	local easings = {'Bounce'}
	for _, v in Enum.EasingStyle:GetEnumItems() do
		if not table.find(easings, v.Name) then
			table.insert(easings, v.Name)
		end
	end
	BoxAnimation = ShowTargetGroup:CreateDropdown({
		Name = 'Box Animation',
		List = easings,
		Darker = true
	})
	BoxStart = ShowTargetGroup:CreateSlider({
		Name = 'Start Animation Speed',
		Min = 0,
		Max = 10,
		Default = 0.9,
		Decimal = 30,
		Darker = true
	})
	BoxEnd = ShowTargetGroup:CreateSlider({
		Name = 'End Animation Speed',
		Min = 0,
		Max = 10,
		Default = 1.4,
		Decimal = 30,
		Darker = true
	})
	TargetColor = ShowTargetGroup:CreateColorSlider({
		Name = 'Target Color',
		Darker = true,
		DefaultHue = 0.6,
		DefaultOpacity = 0.5
	})
	BoxColor = ShowTargetGroup:CreateColorSlider({
		Name = 'Attack Color',
		Darker = true,
		DefaultOpacity = 0.5
	})
	local TargetParticlesGroup = Killaura:CreateGroup({
		Name = 'Target particles',
		Function = function(callback)
			if callback then
				for i = 1, 5 do
					local part = Instance.new('Part')
					part.Size = Vector3.new(2, 4, 2)
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.Transparency = 1
					local emitter = Instance.new('ParticleEmitter')
					emitter.Brightness = 1.5
					emitter.Size = NumberSequence.new(ParticleSize.Value)
					emitter.Shape = Enum.ParticleEmitterShape.Sphere
					emitter.Texture = ParticleTexture.Value
					emitter.Transparency = NumberSequence.new(0)
					emitter.Lifetime = NumberRange.new(0.4)
					emitter.Speed = NumberRange.new(16)
					emitter.Rate = 128
					emitter.Drag = 16
					emitter.ShapePartial = 1
					emitter.Color = particleColor()
					emitter.Parent = part
					particles[i] = part
				end
			else
				for _, v in particles do
					v:Destroy()
				end
				table.clear(particles)
				table.clear(emitting)
			end
		end
	})
	ParticleTexture = TargetParticlesGroup:CreateTextBox({
		Name = 'Texture',
		Function = function()
			for _, v in particles do
				v.ParticleEmitter.Texture = ParticleTexture.Value
			end
		end,
		Default = 'rbxassetid://14736249347',
		Darker = true
	})
	ParticleBegin = TargetParticlesGroup:CreateColorSlider({
		Name = 'Color Begin',
		Function = function()
			if not ParticleEnd then return end
			for _, v in particles do
				v.ParticleEmitter.Color = particleColor()
			end
		end,
		Darker = true
	})
	ParticleEnd = TargetParticlesGroup:CreateColorSlider({
		Name = 'Color End',
		Function = function()
			for _, v in particles do
				v.ParticleEmitter.Color = particleColor()
			end
		end,
		Darker = true
	})
	ParticleSize = TargetParticlesGroup:CreateSlider({
		Name = 'Size',
		Min = 0,
		Max = 1,
		Decimal = 100,
		Function = function(val)
			for _, v in particles do
				v.ParticleEmitter.Size = NumberSequence.new(val)
			end
		end,
		Default = 0.2,
		Darker = true
	})
end)

run(function()
	local ProjectileAimbot
	local Targets
	local Sort
	local TargetPart
	local FOV
	local Range
	local Horizontal
	local Vertical
	local AutoCharge
	local OtherProjectiles
	local Blacklist
	local ring
	local old, wrapper
	local oldFire, fireWrapper

	local function wanted(name)
		for _, v in Blacklist.ListEnabled do
			if v:lower() == name:lower() then
				return false
			end
		end
		return OtherProjectiles.Enabled or name == 'Bow' or name == 'Crossbow'
	end

	local function solve(self, root, projData)
		if not (entitylib.isAlive and projData and projData.Speed and self.Charge and wanted(self.Name)) then return end
		local origin = bedfight.Ranged.GetFireOrigin(root, self.Data.Offset)
		local ent = store.targets({
			Origin = origin,
			Range = Range.Value,
			FOV = FOV.Value,
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Walls = Targets.Walls.Enabled,
			Sort = Sort.Value
		})[1]
		if not ent then return end

		local charge = AutoCharge.Enabled and 1 or self.Charge.Value
		local speed = math.map(charge, 0, 1, projData.Speed.Min, projData.Speed.Max)
		local part = ent[TargetPart.Value] or ent.RootPart
		local scale = {Horizontal = Horizontal.Value, Vertical = Vertical.Value}
		local point = store.aimPoint(origin, speed, math.abs(projData.Gravity.Y), ent, part, scale)
		if not point or (point - origin).Magnitude < 0.1 then return end
		origin = root.Position + CFrame.lookAlong(gameCamera.CFrame.Position, (point - origin).Unit):VectorToWorldSpace(self.Data.Offset)
		point = store.aimPoint(origin, speed, math.abs(projData.Gravity.Y), ent, part, scale)
		if not point or (point - origin).Magnitude < 0.1 then return end
		targetinfo.Targets[ent] = tick() + 1
		return (point - origin).Unit * speed
	end

	ProjectileAimbot = vape.Categories.Blatant:CreateModule({
		Name = 'ProjectileAimbot',
		Function = function(callback)
			ring.Update(callback)
			if callback then
				if wrapper then return end
				old = bedfight.Ranged.UpdateBeam
				wrapper = function(self, root, projData, ...)
					local data = self.TrajectoryData
					local ok, velocity = pcall(function()
						return ProjectileAimbot.Enabled and data and solve(self, root, projData)
					end)
					if not (ok and velocity) then
						if data then
							rawset(data, 'Aimed', nil)
						end
						return old(self, root, projData, ...)
					end

					local curve = data.CurveBeam
					rawset(data, 'CurveBeam', function(traj, ...)
						traj.Velocity = velocity
						return curve(traj, ...)
					end)
					local results = table.pack(pcall(old, self, root, projData, ...))
					rawset(data, 'CurveBeam', nil)
					if not results[1] then
						error(results[2], 0)
					end
					data.Velocity = velocity
					rawset(data, 'Aimed', velocity)
					return table.unpack(results, 2, results.n)
				end
				bedfight.Ranged.UpdateBeam = wrapper

				oldFire = bedfight.Ranged.Fire
				fireWrapper = function(self, ...)
					local data = self.TrajectoryData
					local velocity = ProjectileAimbot.Enabled and self.Activated and data and data.Aimed
					if not velocity then
						return oldFire(self, ...)
					end
					local real = gameCamera.CFrame
					gameCamera.CFrame = CFrame.lookAlong(real.Position, velocity.Unit)
					local results = table.pack(pcall(oldFire, self, ...))
					gameCamera.CFrame = real
					if not results[1] then
						error(results[2], 0)
					end
					return table.unpack(results, 2, results.n)
				end
				bedfight.Ranged.Fire = fireWrapper
			else
				if wrapper and bedfight.Ranged.UpdateBeam == wrapper then
					bedfight.Ranged.UpdateBeam = old
					old, wrapper = nil, nil
				end
				if fireWrapper and bedfight.Ranged.Fire == fireWrapper then
					bedfight.Ranged.Fire = oldFire
					oldFire, fireWrapper = nil, nil
				end
			end
		end,
		Tooltip = 'Silently aims your shots at enemies'
	})
	Targets = ProjectileAimbot:CreateTargets({
		Players = true,
		Walls = true
	})
	Sort = ProjectileAimbot:CreateDropdown({
		Name = 'Target mode',
		List = store.sortList,
		Default = 'Cursor',
		Tooltip = 'Who to prefer when several targets are in range'
	})
	TargetPart = ProjectileAimbot:CreateDropdown({
		Name = 'Part',
		List = {'RootPart', 'Head'}
	})
	FOV = ProjectileAimbot:CreateSlider({
		Name = 'FOV',
		Min = 1,
		Max = 1000,
		Default = 250,
		Tooltip = 'How far from your cursor a target can be'
	})
	Range = ProjectileAimbot:CreateSlider({
		Name = 'Range',
		Min = 30,
		Max = 500,
		Default = 500,
		Suffix = 'studs',
		Tooltip = 'How far away a target can be'
	})
	ring = store.ring(ProjectileAimbot, 'BFPAFOVCircle', 'Shows the range around your cursor')
	ring.Radius = function()
		return FOV.Value
	end
	Horizontal = ProjectileAimbot:CreateSlider({
		Name = 'Horizontal prediction',
		Min = 0,
		Max = 2,
		Default = 1,
		Decimal = 100,
		Tooltip = 'How far ahead of a moving target to aim'
	})
	Vertical = ProjectileAimbot:CreateSlider({
		Name = 'Vertical prediction',
		Min = 0,
		Max = 2,
		Default = 1,
		Decimal = 100,
		Tooltip = 'How far ahead to aim at a target rising or falling'
	})
	AutoCharge = ProjectileAimbot:CreateToggle({
		Name = 'Auto Charge',
		Tooltip = 'Fires bows at full charge however long you draw'
	})
	OtherProjectiles = ProjectileAimbot:CreateGroup({
		Name = 'Other Projectiles',
		Default = true,
		Tooltip = 'Also aims fireballs and other projectiles'
	})
	Blacklist = OtherProjectiles:CreateTextList({
		Name = 'Blacklist',
		Darker = true,
		Default = {'Teleorb'},
		Placeholder = 'weapon name',
		Tooltip = 'Weapons that are never bent'
	})
end)

run(function()
	local ProjectileAura
	local Targets
	local Range
	local List
	local Delay
	local Sort
	local Part
	local FOV
	local ring
	local nextShot = {}

	local function getWeapon()
		for name in store.inventory do
			local data = bedfight.RangedData[name]
			if type(data) == 'table' and table.find(List.ListEnabled, name) and (nextShot[name] or 0) < tick() then
				for _, projectile in data.ProjectileOrder or {data.Projectile} do
					local meta = bedfight.ProjectilesData[projectile]
					if meta and (store.inventory[meta.Projectile or projectile] or 0) > 0 then
						return name, data, projectile, meta
					end
				end
			end
		end
	end

	local function launch(projectile, meta, origin, velocity)
		local container = workspace:FindFirstChild('ProjectilesContainer')
		if not container then return nil end
		local shot = bedfight.ProjectilesController.new(nil, velocity, meta)
		shot:AddProjectile(meta.Projectile or projectile)
		shot.ProjectileRoot.CFrame = CFrame.lookAlong(origin, velocity.Unit)
		shot.UpdatedVelocity = velocity
		shot.Projectile.Parent = container
		return shot:Play()
	end

	ProjectileAura = vape.Categories.Blatant:CreateModule({
		Name = 'ProjectileAura',
		Function = function(callback)
			ring.Update(callback)
			if callback then
				local switched = false
				repeat
					local fired = false
					if canFight() and tick() - (store.melee or 0) > 0.5 then
						local weapon, data, projectile, meta = getWeapon()
						local ent = weapon and store.targets({
							Range = Range.Value,
							FOV = ring.Show.Enabled and FOV.Value or nil,
							Players = Targets.Players.Enabled,
							NPCs = Targets.NPCs.Enabled,
							Walls = Targets.Walls.Enabled,
							Sort = Sort.Value
						})[1]

						if ent then
							local root = realRoot()
							local origin = bedfight.Ranged.GetFireOrigin(root, data.Offset)
							local speed = meta.Speed.Max
							local point = store.aimPoint(origin, speed, math.abs(meta.Gravity.Y), ent, ent[Part.Value] or ent.RootPart)

							if point and (point - origin).Magnitude > 1 then
								fired = true
								switched = true
								targetinfo.Targets[ent] = tick() + 1
								if equipServer(weapon, 'ProjectileAura') or (store.sentAt and tick() - store.sentAt > 0.6) then
									local velocity = (point - origin).Unit * speed
									local ok, id = pcall(launch, projectile, meta, origin, velocity)
									if ok and id then
										nextShot[weapon] = tick() + math.max(data.Cooldown or 0, Delay.Value)
										fireRemote('ShootProjectile', id, weapon, velocity.Unit, velocity, CFrame.lookAt(gameCamera.CFrame.Position, point))
									end
								end
							end
						end
					end

					if switched and not fired then
						switched = false
						syncTool('ProjectileAura')
					end
					task.wait(0.05)
				until not ProjectileAura.Enabled
			else
				syncTool('ProjectileAura')
			end
		end,
		Tooltip = 'Shoots enemies around you'
	})
	Targets = ProjectileAura:CreateTargets({
		Players = true,
		Walls = true
	})
	Sort = ProjectileAura:CreateDropdown({
		Name = 'Target mode',
		List = store.sortList,
		Tooltip = 'Who to prefer when several targets are in range'
	})
	Part = ProjectileAura:CreateDropdown({
		Name = 'Part',
		List = {'RootPart', 'Head'},
		Tooltip = 'Where on the body shots aim'
	})
	List = ProjectileAura:CreateMultiDropdown({
		Name = 'Weapons',
		List = {'Bow', 'Crossbow', 'Fireball', 'Teleorb', 'Hotdog'},
		Default = {'Bow', 'Crossbow'},
		Tooltip = 'Which ranged weapons it fires'
	})
	Delay = ProjectileAura:CreateSlider({
		Name = 'Fire delay',
		Min = 0.2,
		Max = 3,
		Default = 0.8,
		Decimal = 10,
		Suffix = 's',
		Tooltip = 'Time between shots'
	})
	Range = ProjectileAura:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 150,
		Default = 80,
		Suffix = 'studs'
	})
	ring = store.ring(ProjectileAura, 'BFPAuraFOVCircle', 'Shows the range around your cursor')
	ring.Radius = function()
		return FOV.Value
	end
	FOV = ProjectileAura:CreateSlider({
		Name = 'FOV',
		Min = 1,
		Max = 1000,
		Default = 300,
		Darker = true,
		Visible = function()
			return ring.Show.Enabled
		end,
		Tooltip = 'How far from your cursor a target can be'
	})
end)

run(function()
	local AutoChargeProj
	local Percentage
	local old, wrapper

	AutoChargeProj = vape.Categories.Blatant:CreateModule({
		Name = 'AutoChargeProj',
		Function = function(callback)
			if callback then
				if wrapper then return end
				old = bedfight.Ranged.UpdateBeam
				wrapper = function(self, ...)
					if AutoChargeProj.Enabled then
						pcall(function()
							local range, value = self.Data.ChargeRange, self.Charge
							if range and value and self.Activated then
								local wanted = range.Min + (range.Max - range.Min) * Percentage.Value / 100
								if value.Value < wanted then
									value.Value = wanted
								end
							end
						end)
					end
					return old(self, ...)
				end
				bedfight.Ranged.UpdateBeam = wrapper
			elseif wrapper and bedfight.Ranged.UpdateBeam == wrapper then
				bedfight.Ranged.UpdateBeam = old
				old, wrapper = nil, nil
			end
		end,
		Tooltip = 'Instantly charges projectile items to the set charge'
	})
	Percentage = AutoChargeProj:CreateSlider({
		Name = 'Percentage',
		Min = 0,
		Max = 100,
		Default = 50,
		Suffix = '%'
	})
end)

run(function()
	local Speed
	local Mode
	local Value
	local AutoJump
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true

	Speed = vape.Categories.Blatant:CreateModule({
		Name = 'Speed',
		Function = function(callback)
			if callback then
				Speed:Clean(runService.PreSimulation:Connect(function(dt)
					if not entitylib.isAlive or store.flyOn or store.dashOn then return end
					local hum, root = entitylib.character.Humanoid, entitylib.character.RootPart
					local dir = hum.MoveDirection
					if dir.Magnitude < 0.05 or hum:GetState() == Enum.HumanoidStateType.Climbing then return end

					if Mode.Value == 'CFrame' then
						local extra = dir * math.max(Value.Value - hum.WalkSpeed, 0) * dt
						rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
						if not workspace:Raycast(root.Position, extra + dir * 1.5, rayCheck) then
							root.CFrame += extra
						end
					else
						root.AssemblyLinearVelocity = Vector3.new(dir.X * Value.Value, root.AssemblyLinearVelocity.Y, dir.Z * Value.Value)
					end

					if AutoJump.Enabled and hum.FloorMaterial ~= Enum.Material.Air then
						hum:ChangeState(Enum.HumanoidStateType.Jumping)
					end
				end))
			end
		end,
		ExtraText = function()
			return Mode.Value
		end,
		Tooltip = 'Increases your movement speed'
	})
	Mode = Speed:CreateDropdown({
		Name = 'Mode',
		List = {'Velocity', 'CFrame'},
		Tooltip = 'How your speed is raised'
	})
	Value = Speed:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 30,
		Default = 24,
		Suffix = 'studs',
		Tooltip = 'How fast you move'
	})
	AutoJump = Speed:CreateToggle({Name = 'AutoJump'})
end)

run(function()
	local Fly
	local Value
	local Vertical
	local AirTime
	local Extend
	local GroundCheck
	local ShowUI
	local gui, bar, label
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true

	local function setBar(fraction, text)
		if not gui then return end
		gui.Visible = ShowUI.Enabled
		bar.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		label.Text = text
	end

	Fly = vape.Categories.Blatant:CreateModule({
		Name = 'Fly',
		Function = function(callback)
			store.flyOn = callback or nil
			if callback then
				local air, phase, returnY, landY = 0, 'fly', 0, 0

				Fly:Clean(runService.PreSimulation:Connect(function(dt)
					if not entitylib.isAlive then return end
					local hum, root = entitylib.character.Humanoid, entitylib.character.RootPart
					rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
					local ground = workspace:Raycast(root.Position, Vector3.new(0, -500, 0), rayCheck)
					local height = entitylib.character.HipHeight
					local grounded = ground and ground.Distance <= height + 0.4

					local vertical = 0
					if not inputService:GetFocusedTextBox() then
						vertical = (inputService:IsKeyDown(Enum.KeyCode.Space) and Vertical.Value or 0) - (inputService:IsKeyDown(Enum.KeyCode.LeftShift) and Vertical.Value or 0)
					end

					if phase == 'down' then
						air += dt
						if air >= 0.15 or not ground then
							root.CFrame += Vector3.new(0, returnY - root.Position.Y, 0)
							phase, air = 'fly', 0
						else
							root.CFrame += Vector3.new(0, landY - root.Position.Y, 0)
							vertical = 0
						end
					else
						air = grounded and 0 or air + dt
						if air >= math.min(AirTime.Value, 0.9) then
							if Extend.Enabled and ground and ground.Distance - height <= 15 then
								phase, air, returnY, landY = 'down', 0, root.Position.Y, ground.Position.Y + height
							elseif air >= 0.9 and GroundCheck.Enabled then
								notif('Fly', 'No ground close enough to touch, landing before the server pulls you back.', 4)
								Fly:Toggle()
								return
							end
						end
					end

					local move = hum.MoveDirection * Value.Value
					root.AssemblyLinearVelocity = Vector3.new(move.X, vertical + workspace.Gravity * dt / 2, move.Z)
					local limit = Extend.Enabled and math.min(AirTime.Value, 0.9) or 0.9
					setBar(phase == 'down' and 0 or 1 - air / limit, string.format('%.1fs', phase == 'down' and 0 or math.max(limit - air, 0)))
				end))
			elseif gui then
				gui.Visible = false
			end
		end,
		Tooltip = 'Lets you fly'
	})
	Value = Fly:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 30,
		Default = 24,
		Suffix = 'studs',
		Tooltip = 'How fast you move'
	})
	Vertical = Fly:CreateSlider({
		Name = 'Vertical speed',
		Min = 1,
		Max = 30,
		Default = 24,
		Suffix = 'studs'
	})
	AirTime = Fly:CreateSlider({
		Name = 'Air time',
		Min = 0.5,
		Max = 0.9,
		Default = 0.8,
		Decimal = 10,
		Suffix = 's',
		Tooltip = 'How long you stay up between ground touches'
	})
	Extend = Fly:CreateToggle({
		Name = 'Touch ground',
		Default = true,
		Tooltip = 'Touches the ground briefly so you can keep flying'
	})
	GroundCheck = Fly:CreateToggle({
		Name = 'Disable without ground',
		Default = true,
		Tooltip = 'Turns Fly off when there is no ground close enough to touch'
	})
	ShowUI = Fly:CreateToggle({
		Name = 'Show UI',
		Default = true
	})

	gui = Instance.new('Frame')
	gui.Size = UDim2.fromOffset(220, 12)
	gui.Position = UDim2.new(0.5, -110, 0.72, 0)
	gui.BackgroundColor3 = Color3.new()
	gui.BackgroundTransparency = 0.5
	gui.BorderSizePixel = 0
	gui.Visible = false
	gui.Parent = vape.gui
	bar = Instance.new('Frame')
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = Color3.fromRGB(211, 120, 255)
	bar.BorderSizePixel = 0
	bar.Parent = gui
	label = Instance.new('TextLabel')
	label.Size = UDim2.new(1, 0, 0, 16)
	label.Position = UDim2.fromOffset(0, -18)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = ''
	label.Parent = gui
	for _, v in {gui, bar} do
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = v
	end
	vape:Clean(gui)
end)

run(function()
	local InfiniteFly
	local Value
	local Vertical
	local Notify
	local state
	local landing = false
	local active = false
	local lastHop = 0
	local strict = false
	local logged = false
	local LOG = 'newvape/profiles/infiniteflylog.txt'
	local filtered
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	local WALK = 22
	local HOP, HOP_SPEED, REST = 100, 450, 2
	local SAFE = HOP - 4
	local STROLL = 0.5
	local FREE_DROP = 18
	local STEP_UP = 4
	local SIDES = {Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)}

	local function tell(text, kind)
		if Notify.Enabled then
			notif('InfiniteFly', text, 6, kind)
		end
	end

	local function log(text)
		if not (writefile and appendfile and isfile and readfile) then return end
		pcall(function()
			local line = os.date('%H:%M:%S ') .. text .. '\n'
			if not logged then
				logged = true
				if not (isfile(LOG) and #readfile(LOG) < 30000) then
					writefile(LOG, line)
					return
				end
			end
			appendfile(LOG, line)
		end)
	end

	local function aim()
		local container = workspace:FindFirstChild('PlayersContainer') or lplr.Character
		if filtered ~= container then
			filtered = container
			rayCheck.FilterDescendantsInstances = {container, gameCamera}
		end
	end

	local function floor(position, depth)
		return workspace:Raycast(position, Vector3.new(0, -depth, 0), rayCheck)
	end

	local function walkable(st, point, height)
		local feet = (height or st.Root.Position.Y) - st.Hip
		local hit = floor(Vector3.new(point.X, feet + STEP_UP, point.Z), STEP_UP + FREE_DROP)
		if not hit or hit.Instance.Transparency >= 1 then return nil end
		return hit.Position.Y + st.Hip
	end

	local function below(position, depth)
		for _ = 1, 4 do
			if depth <= 0 then return nil end
			local hit = workspace:Raycast(position, Vector3.new(0, -depth, 0), rayCheck)
			if not hit then return nil end
			if hit.Instance.Transparency < 1 then return hit end
			depth -= position.Y - hit.Position.Y + 0.1
			position = hit.Position - Vector3.new(0, 0.1, 0)
		end
		return nil
	end

	local function landable(st, point, top)
		local from = st.Root.Position
		local depth = top - (from.Y - st.Hip - FREE_DROP) + 1
		local y
		for i, side in SIDES do
			local hit = below(Vector3.new(point.X, top, point.Z) + side, depth)
			if not hit then return nil, nil, i == 1 and 'none' or 'edge' end
			if i == 1 then
				y = hit.Position.Y
			elseif math.abs(hit.Position.Y - y) > 3 then
				return nil, nil, 'edge'
			end
		end
		local spot = Vector3.new(point.X, y + st.Hip, point.Z)
		local near = (spot - from).Magnitude <= HOP + 0.5
		return spot, near, not near and 'far' or nil
	end

	local function touchdown(st, position)
		local from = st.Root.Position
		local line = (from - position) * Vector3.new(1, 0, 1)
		local length = line.Magnitude
		local top = math.max(position.Y, from.Y) + 6
		local why
		for back = 0, length, 3 do
			local spot, near, reason = landable(st, back > 0 and position + line.Unit * back or position, back == 0 and position.Y or top)
			if spot and near then
				return spot, back, why
			end
			why = why or reason
		end
		return from, length, why
	end

	local function owned(st, now)
		if not isnetworkowner(realRoot()) then
			st.HeldAt = st.HeldAt or now
			st.Leg = nil
			return false
		elseif st.HeldAt then
			st.HeldAt = nil
			st.Root = CFrame.new(realRoot().Position) * st.Root.Rotation
			st.Still = now
			st.Pulls = (st.Pulls or 0) + 1
			tell('The server moved your hitbox back. It carries on from there.', 'warning')
		end
		return true
	end

	local function park(st)
		local now = tick()
		if owned(st, now) then
			st.Still = st.Still or now
			st.Blocked = nil
		end
	end


	local function due(st, length)
		local stand = strict and REST or REST - math.max(HOP - length, 0) / st.Rate
		return math.max(st.Still + stand, lastHop + REST)
	end

	local function leap(st, to, final, now)
		local from = st.Root.Position
		local length = (to - from).Magnitude
		st.Leg = {From = from, To = to, Time = math.max(length, 25) / HOP_SPEED, Alpha = 0, Final = final}
		st.Early = now - st.Still < REST
		st.Jumps = (st.Jumps or 0) + 1
		st.Note ..= string.format(', jump %d studs %.2fs after landing, stood %.2fs', length, now - st.Landed, now - st.Still)
		lastHop = now + st.Leg.Time
	end

	local function landSafe(st)
		landing = true
		st.Landing = true
		aim()
		local body = bodyRoot()
		local now = tick()
		local goal, back, why = touchdown(st, body.Position)
		if back > 2 then
			local home = (goal - st.Root.Position).Magnitude < 0.5
			local reason = 'There is no firm ground under you'
			if why == 'far' then
				reason = 'That spot is more than one jump from your hitbox'
			elseif why == 'none' then
				local deep = below(body.Position, 700)
				if deep then
					reason = string.format('The ground there is %d studs below your hitbox and the server counts more than 18 as a fall', st.Root.Position.Y - st.Hip - deep.Position.Y)
				end
			end
			tell(reason .. (home and ', so you are back where your hitbox stands.' or string.format(', so you landed %d studs back.', back)), 'warning')
		end
		st.Still = st.Still or now
		st.Landed = now
		st.Jumps, st.Early = nil, nil
		st.Note = string.format('flight %.2fs, hitbox %d studs off%s', now - st.Took, (goal - st.Root.Position).Magnitude, back > 2 and string.format(', landed %d back (%s)', back, tostring(why)) or '')
		body.CFrame = CFrame.new(goal) * body.CFrame.Rotation
		body.AssemblyLinearVelocity = Vector3.zero

		local done, outcome, air = false, nil, nil
		local function release()
			outcome, done = 'again', true
		end
		st.Release = release
		local conn
		conn = runService.Heartbeat:Connect(function(dt)
			if done then return end
			if not (entitylib.isAlive and store.split) then
				outcome, done = 'gone', true
				return
			end
			local now = tick()
			store.antiHitAt = now
			if not owned(st, now) then
				outcome, done = 'pulled', true
				return
			end
			local target = bodyRoot().Position
			local grounded = entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air
			air = not grounded and (air or now) or nil
			local leg = st.Leg
			if leg then
				if leg.Final and grounded and (target - leg.From).Magnitude <= HOP + 0.5 then
					leg.To = target
				end
				leg.Alpha = math.min(leg.Alpha + dt / leg.Time, 1)
				st.Root = CFrame.new(leg.From:Lerp(leg.To, leg.Alpha)) * st.Root.Rotation
				if leg.Alpha >= 1 then
					st.Leg = nil
					st.Still = now
				end
			else
				local from = st.Root.Position
				local offset = target - from
				local length = offset.Magnitude
				local flat = offset * Vector3.new(1, 0, 1)
				local distance = flat.Magnitude
				if length < 1.5 then
					outcome, done = 'joined', true
					return
				end
				local y
				if distance > 0.05 and distance <= WALK * STROLL then
					aim()
					local point = from + flat.Unit * math.min(WALK * dt, distance)
					y = walkable(st, point)
					if y then
						st.Root = CFrame.new(point.X, y, point.Z) * st.Root.Rotation
						st.Still = now
					end
				end
				if y or not grounded then
					if air and now - air > 1.5 then
						outcome, done = 'fell', true
						return
					end
				elseif length <= HOP + 0.5 then
					if now >= due(st, length) then
						leap(st, target, true, now)
					end
				elseif now >= due(st, HOP) and distance > 1 then
					aim()
					local top = math.max(from.Y, target.Y) + 6
					for reach = HOP - 4, 20, -8 do
						local spot, near = landable(st, from + flat.Unit * reach, top)
						if spot and near then
							leap(st, spot, false, now)
							break
						end
					end
					if not st.Leg then
						outcome, done = 'stuck', true
						return
					end
				end
				if now - st.Landed > 15 then
					outcome, done = 'late', true
					return
				end
			end
			sendRoot(st.Root)
		end)
		repeat task.wait() until done
		conn:Disconnect()
		if st.Release == release then
			st.Release = nil
		end
		if outcome == 'again' then
			log('took off again: ' .. st.Note)
			return
		end

		local early = st.Early
		if store.split and entitylib.isAlive and outcome ~= 'joined' then
			local real = realRoot()
			local clone = bodyRoot()
			clone.CFrame = isnetworkowner(real) and st.Root or real.CFrame
			clone.AssemblyLinearVelocity = Vector3.zero
			if outcome == 'fell' then
				tell('You fell before your hitbox got to you, so you are back where it stands.', 'warning')
			elseif outcome == 'pulled' then
				tell(st.Jumps and 'The server refused the jump, so you are back where your hitbox stood. It lets go of you after about four seconds.' or 'The server took your hitbox, so you are back where it stands. It lets go of you after about four seconds.', 'warning')
			else
				tell('Your hitbox could not get to you, so you are back where it stands.', 'warning')
			end
		end
		mergeRoot('InfiniteFly')
		store.flyOn = nil
		active = false
		landing = false
		state = nil

		if outcome == 'joined' and st.Jumps then
			local stop = tick() + 1.2
			repeat
				task.wait()
				if state or not entitylib.isAlive then break end
				if not isnetworkowner(entitylib.character.RootPart) then
					outcome = 'pulled after joining'
					tell('The server refused the jump and put you back. It lets go of you after about four seconds.', 'warning')
					break
				end
			until tick() > stop
		end
		if early and not strict and (outcome == 'pulled' or outcome == 'pulled after joining') then
			strict = true
			tell('Landings now wait until the hitbox has stood for two seconds, for the rest of this session.')
		end
		log(string.format('%s: %s%s, rate %d, ping %dms%s', outcome, st.Note, early and ' (early)' or '', st.Rate, lplr:GetNetworkPing() * 1000, strict and ', strict' or ''))
	end

	InfiniteFly = vape.Categories.Blatant:CreateModule({
		Name = 'InfiniteFly',
		Function = function(callback)
			if callback then
				local st = state
				if landing and st and st.Release and store.split and entitylib.isAlive then
					st.Release()
					landing = false
					st.Landing = nil
					if st.Leg then
						st.Leg.Final = nil
					end
				else
					if landing or not entitylib.isAlive or store.flyOn or store.dashOn then
						task.defer(function()
							if InfiniteFly.Enabled then
								InfiniteFly:Toggle()
							end
						end)
						return
					end
					aim()
					local body = bodyRoot()
					local hip = entitylib.character.HipHeight
					local under = floor(body.Position, FREE_DROP + hip + 2)
					local pace = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
					local real = under and splitRoot('InfiniteFly')
					if not real then
						tell(under and 'Could not take off right now.' or 'Take off from the ground, or from less than 18 studs above it.', 'warning')
						task.defer(function()
							if InfiniteFly.Enabled then
								InfiniteFly:Toggle()
							end
						end)
						return
					end

					local speed = vape.Modules.Speed
					local option = speed and speed.Enabled and speed.Options and speed.Options.Speed
					st = {
						Root = CFrame.new(body.Position.X, under.Position.Y + hip, body.Position.Z) * body.CFrame.Rotation,
						Hip = hip,
						Still = tick(),
						Took = tick(),
						Rate = math.clamp(math.max(pace, option and option.Value or 0), WALK, 60)
					}
				end
				state = st
				store.flyOn = true
				active = true
				InfiniteFly:Clean(runService.PreSimulation:Connect(function(dt)
					if not (entitylib.isAlive and store.split) then
						if state == st then
							state = nil
						end
						InfiniteFly:Toggle()
						return
					end
					store.antiHitAt = tick()
					local hum, clone = entitylib.character.Humanoid, bodyRoot()
					if not st.Leg then
						park(st)
					end
					sendRoot(st.Root)

					local vertical = 0
					if not inputService:GetFocusedTextBox() then
						vertical = (inputService:IsKeyDown(Enum.KeyCode.Space) and Vertical.Value or 0) - (inputService:IsKeyDown(Enum.KeyCode.LeftShift) and Vertical.Value or 0)
					end
					local move = hum.MoveDirection * Value.Value
					local ahead = (clone.Position - st.Root.Position) * Vector3.new(1, 0, 1)
					local gone = ahead.Magnitude
					if gone > 0.1 then
						local out = ahead.Unit
						local along = move:Dot(out)
						local now = tick()
						if now - (st.Looked or 0) > 0.1 then
							st.Looked = now
							aim()
							local spot = landable(st, clone.Position, clone.Position.Y)
							st.Level = spot and spot.Y - st.Root.Position.Y or nil
						end
						local level = st.Level or 0
						local room = math.sqrt(math.max(SAFE * SAFE - level * level, 0)) - gone
						local pace = math.max(room, 0) * 4
						if room < 3 and along > pace then
							st.Capped = now
							st.CappedSince = st.CappedSince or now
							if not st.LimitTold and now - st.CappedSince > 1.5 then
								st.LimitTold = true
								tell(string.format('You can fly up to %d studs from where you took off, so the landing is instant.', SAFE))
							end
						else
							st.CappedSince = nil
						end
						if along > pace then
							move -= out * (along - pace)
						end
					end
					clone.AssemblyLinearVelocity = Vector3.new(move.X, vertical + workspace.Gravity * dt / 2, move.Z)
				end))
			else
				local st = state
				if st and not st.Landing and store.split and entitylib.isAlive then
					task.spawn(landSafe, st)
				elseif active and not landing then
					mergeRoot('InfiniteFly')
					store.flyOn = nil
					active = false
					state = nil
				end
			end
		end,
		ExtraText = function()
			local st = state
			if not (st and store.split and entitylib.isAlive) then return '' end
			local behind = ((bodyRoot().Position - st.Root.Position) * Vector3.new(1, 0, 1)).Magnitude
			if st.Landing then
				return 'landing'
			end
			if st.Capped and tick() - st.Capped < 0.3 then
				return string.format('%d out, limit', behind)
			end
			return string.format(st.Looked and not st.Level and '%d out, no landing' or '%d out', behind)
		end,
		Tooltip = 'Flies freely and lands you safely when switched off'
	})
	Value = InfiniteFly:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 150,
		Default = 40,
		Suffix = 'studs',
		Tooltip = 'How fast you fly'
	})
	Vertical = InfiniteFly:CreateSlider({
		Name = 'Vertical speed',
		Min = 1,
		Max = 150,
		Default = 40,
		Suffix = 'studs'
	})
	Notify = InfiniteFly:CreateToggle({
		Name = 'Notify',
		Default = true,
		Tooltip = 'Tells you when something goes wrong'
	})
end)

run(function()
	local LongJump
	local Value
	local Duration
	local Slope
	local VoidCheck
	local readyAt = 0
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true
	local MAX_FALL = 30

	local function ground(point)
		return workspace:Raycast(point + Vector3.new(0, 3, 0), Vector3.new(0, -(MAX_FALL + 3), 0), rayCheck) ~= nil
	end

	local function plan(start, dir, flat, distance, void)
		local wall = workspace:Raycast(start, dir * (distance + 2), rayCheck)
		if wall then
			distance = math.max(wall.Distance - 2, 0)
		end
		if not void then
			return distance, wall ~= nil
		end
		local travelled = distance
		while travelled >= 4 do
			local point = start + dir * travelled
			if ground(point) and ground(point - flat * 2) then
				return travelled, wall ~= nil, travelled < distance - 0.5
			end
			travelled -= 2
		end
		return nil
	end

	LongJump = vape.Categories.Blatant:CreateModule({
		Name = 'LongJump',
		Function = function(callback)
			if callback then
				if tick() < readyAt then
					if not store.longJumpForce then
						notif('LongJump', string.format('Ready in %.1fs.', readyAt - tick()), 2)
					end
					store.longJumpForce = nil
					LongJump:Toggle()
					return
				end
				if not entitylib.isAlive then
					LongJump:Toggle()
					return
				end

				local forced = store.longJumpForce
				store.longJumpForce = nil
				local look = (forced and forced.Dir or gameCamera.CFrame.LookVector) * Vector3.new(1, 0, 1)
				if look.Magnitude < 0.01 then
					look = entitylib.character.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
				end
				local flat = look.Unit
				local angle = math.rad(Slope.Value)
				local dir = flat * math.cos(angle) + Vector3.new(0, math.sin(angle), 0)
				local startPos = entitylib.character.RootPart.Position
				rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera, workspace:FindFirstChild('PlayersContainer')}

				local distance, walled, shortened = plan(startPos, dir, flat, Value.Value * Duration.Value, VoidCheck.Enabled or forced ~= nil)
				if not distance or distance < 1 then
					if forced then
						LongJump:Toggle()
						return
					end
					notif('LongJump', distance and 'A wall is in the way.' or 'Nothing to land on that way.', 3, 'warning')
					LongJump:Toggle()
					return
				end
				local reason = shortened and 'Stopped over the last ground' or walled and 'Stopped at a wall' or 'Ended'
				local travelled = 0
				store.dashOn = true

				LongJump:Clean(runService.PreSimulation:Connect(function(dt)
					if not entitylib.isAlive then
						LongJump:Toggle()
						return
					end
					local root = entitylib.character.RootPart
					local length = math.min(Value.Value * dt, distance - travelled)
					local step = dir * length
					if workspace:Raycast(root.Position, step + dir * 2, rayCheck) then
						reason = 'Hit a wall'
						LongJump:Toggle()
						return
					end
					travelled += length
					root.CFrame += step
					root.AssemblyLinearVelocity = Vector3.zero
					if travelled >= distance - 0.01 then
						LongJump:Toggle()
					end
				end))

				LongJump:Clean(function()
					store.dashOn = nil
					if entitylib.isAlive then
						local root = entitylib.character.RootPart
						root.AssemblyLinearVelocity = Vector3.zero
						local dist = ((root.Position - startPos) * Vector3.new(1, 0, 1)).Magnitude
						readyAt = tick() + math.clamp((dist / 50) ^ 2.5, 1, 3)
					end
					notif('LongJump', reason..'.', 2)
				end)
			end
		end,
		Tooltip = 'Dashes the way you face, then switches off'
	})
	Value = LongJump:CreateSlider({
		Name = 'Speed',
		Min = 20,
		Max = 300,
		Default = 300,
		Suffix = 'studs'
	})
	Duration = LongJump:CreateSlider({
		Name = 'Duration',
		Min = 0.1,
		Max = 2,
		Default = 0.2,
		Decimal = 100,
		Suffix = 's'
	})
	Slope = LongJump:CreateSlider({
		Name = 'Slope angle',
		Min = 0,
		Max = 10,
		Default = 5,
		Suffix = 'deg'
	})
	VoidCheck = LongJump:CreateToggle({
		Name = 'Void check',
		Tooltip = 'Only dashes as far as the last ground on the way'
	})
end)

run(function()
	local Knockback
	local Power
	local Duration
	local Direction

	Knockback = vape.Categories.Blatant:CreateModule({
		Name = 'Knockback',
		Function = function(callback)
			if not callback then return end
			if entitylib.isAlive then
				local root = entitylib.character.RootPart
				local look = gameCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
				look = look.Magnitude > 0.01 and look.Unit or root.CFrame.LookVector
				local dir = Direction.Value == 'Forward' and (look + Vector3.new(0, 0.3, 0)).Unit
					or Direction.Value == 'Up' and Vector3.yAxis
					or (-look + Vector3.new(0, 0.35, 0)).Unit
				bedfight.VelocityUtils.Create(root, dir * Power.Value, Duration.Value)
				task.wait(Duration.Value)
				if root.Parent then
					root.AssemblyLinearVelocity = Vector3.zero
				end
			end
			if Knockback.Enabled then
				Knockback:Toggle()
			end
		end,
		Tooltip = 'Launches you with knockback once, then switches off'
	})
	Direction = Knockback:CreateDropdown({
		Name = 'Direction',
		List = {'Backward', 'Forward', 'Up'}
	})
	Power = Knockback:CreateSlider({
		Name = 'Power',
		Min = 10,
		Max = 300,
		Default = 80
	})
	Duration = Knockback:CreateSlider({
		Name = 'Duration',
		Min = 0.05,
		Max = 1,
		Default = 0.15,
		Decimal = 100,
		Suffix = 's'
	})
end)

run(function()
	local NoSlowdown

	local function normalSpeed(hum)
		local sprint = bedfight.ButtonProperties.new('Sprint')
		local speed = (hum:GetAttribute('DefaultSpeed') or 16) + (hum:GetAttribute('SpeedBoost') or 0) + (sprint.Active.Value and 4 or 0)
		return math.min(speed, 24)
	end

	NoSlowdown = vape.Categories.Blatant:CreateModule({
		Name = 'NoSlowdown',
		Function = function(callback)
			if callback then
				local function hook(ent)
					local hum = ent.Humanoid
					NoSlowdown:Clean(hum:GetPropertyChangedSignal('WalkSpeed'):Connect(function()
						if hum:GetAttribute('SpeedLock') and hum.WalkSpeed < normalSpeed(hum) then
							hum.WalkSpeed = normalSpeed(hum)
						end
					end))
				end
				NoSlowdown:Clean(entitylib.Events.LocalAdded:Connect(hook))
				if entitylib.isAlive then
					hook(entitylib.character)
				end
			end
		end,
		Tooltip = 'Stops items and weapons slowing you down'
	})
end)

run(function()
	local BoxAura
	local Targets
	local Sort
	local Range
	local Prediction
	local Size
	local Grounded
	local WoolOnly
	local Suffocate
	local Notify
	local boxed = setmetatable({}, {__mode = 'k'})
	local follow = setmetatable({}, {__mode = 'k'})
	local pending = {}
	local warnedAt = 0
	local SIDES = {Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3)}
	local ORDER = {'Wool$', '^Wood Plank$', '^Stone Brick$', '^Blastproof Ceramic$', '^Obsidian$'}

	local function blockName(count)
		for i, pattern in ORDER do
			if WoolOnly.Enabled and i > 1 then break end
			for item, amount in store.inventory do
				if amount >= count and item:find(pattern) and bedfight.Blocks:FindFirstChild(item) then
					return item
				end
			end
		end
	end

	local function landTime()
		return math.clamp(lplr:GetNetworkPing() * 1.5 + 0.1, 0.15, 0.7)
	end

	local function predicted(ent)
		local position = ent.RootPart.Position
		local velocity = store.motion(ent) * Vector3.new(1, 0, 1)
		if velocity.Magnitude > 40 then
			velocity = velocity.Unit * 40
		end
		if Prediction.Enabled then
			position += velocity * landTime()
		end
		return position, velocity.Magnitude
	end

	local function filled(cell)
		if (pending[cell] or 0) > tick() then return true end
		local _, info = store.buildable(cell)
		return info and info.Collided and true or false
	end

	local function insideCells(position, wide)
		local legsY = math.round((position.Y - 1.5) / 3) * 3
		local xs, zs
		if wide then
			local x, z = math.floor(position.X / 3) * 3, math.floor(position.Z / 3) * 3
			xs, zs = {x, x + 3}, {z, z + 3}
		else
			xs, zs = {math.round(position.X / 3) * 3}, {math.round(position.Z / 3) * 3}
		end
		local cells = {}
		for _, x in xs do
			for _, z in zs do
				table.insert(cells, Vector3.new(x, legsY, z))
			end
		end
		return cells
	end

	local function boxCells(inside)
		local set = {}
		for _, cell in inside do
			set[cell] = true
		end
		local cells, seen = {}, {}
		local function add(cell)
			if not seen[cell] and not set[cell] then
				seen[cell] = true
				if not filled(cell) then
					table.insert(cells, cell)
				end
			end
		end
		for _, cell in inside do
			add(cell - Vector3.new(0, 3, 0))
			for _, side in SIDES do
				if not set[cell + side] then
					add(cell + side)
					add(cell + side + Vector3.new(0, 3, 0))
				end
			end
			add(cell + Vector3.new(0, 6, 0))
		end
		return cells
	end

	local function grounded(inside)
		for _, cell in inside do
			if filled(cell - Vector3.new(0, 3, 0)) then return true end
		end
		return false
	end

	local function place(name, cells)
		local now = tick()
		local hold = math.clamp(lplr:GetNetworkPing() * 2 + 0.3, 0.4, 1.2)
		equipServer(name, 'BoxAura')
		for _, cell in cells do
			local _, info = store.buildable(cell)
			if info and not info.Collided and not info.InsideAntiBuild then
				store.placeBlock(name, cell)
				pending[cell] = now + hold
			end
		end
	end

	local function suffocate(now)
		for character, job in follow do
			if job.At > now then continue end
			follow[character] = nil
			local root = character.Parent and character:FindFirstChild('HumanoidRootPart')
			if not root then continue end
			local cells = {}
			for _, cell in job.Inside do
				local offset = root.Position - cell
				if math.abs(offset.X) <= 3 and math.abs(offset.Z) <= 3 then
					for _, inner in {cell, cell + Vector3.new(0, 3, 0)} do
						if not filled(inner) then
							table.insert(cells, inner)
						end
					end
				end
			end
			local name = #cells > 0 and blockName(#cells)
			if name then
				place(name, cells)
				return true
			end
		end
		return false
	end

	local function step()
		if not entitylib.isAlive then return end
		local now = tick()
		if suffocate(now) then return end
		local list = store.targets({
			Origin = realRoot().Position,
			Range = Range.Value,
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Sort = Sort.Value,
			Limit = 4
		})
		for _, ent in list do
			local character = ent.Character
			if not character or boxed[character] then continue end
			local position, speed = predicted(ent)
			local wide = Size.Value == '2x2' or (Size.Value == 'Auto' and speed > 3)
			local inside = insideCells(position, wide)
			if Grounded.Enabled and not grounded(inside) then continue end
			local cells = boxCells(inside)
			local name = blockName(#cells)
			if not name and wide and Size.Value == 'Auto' then
				inside = insideCells(position, false)
				cells = boxCells(inside)
				name = blockName(#cells)
			end
			if #cells == 0 then
				boxed[character] = true
				continue
			end
			if not name then
				if Notify.Enabled and now > warnedAt then
					warnedAt = now + 10
					notif('BoxAura', string.format('You need %d blocks to box %s.', #cells, ent.Player and ent.Player.Name or 'them'), 4, 'warning')
				end
				continue
			end
			place(name, cells)
			boxed[character] = true
			if Suffocate.Enabled then
				follow[character] = {At = now + math.clamp(lplr:GetNetworkPing() * 2 + 0.2, 0.35, 1.2), Inside = inside}
			end
			return
		end
		if not next(follow) then
			syncTool('BoxAura')
		end
	end

	BoxAura = vape.Categories.Blatant:CreateModule({
		Name = 'BoxAura',
		Function = function(callback)
			if callback then
				repeat
					step()
					for cell, untilAt in pending do
						if untilAt < tick() then
							pending[cell] = nil
						end
					end
					task.wait(0.05)
				until not BoxAura.Enabled
			else
				table.clear(boxed)
				table.clear(follow)
				table.clear(pending)
				syncTool('BoxAura')
			end
		end,
		Tooltip = 'Traps nearby enemies in a box of blocks'
	})
	Targets = BoxAura:CreateTargets({Players = true})
	Sort = BoxAura:CreateDropdown({
		Name = 'Target Mode',
		List = store.sortList,
		Tooltip = 'Which enemy is boxed first'
	})
	Range = BoxAura:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 60,
		Default = 20,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'How far away a block can be placed'
	})
	Prediction = BoxAura:CreateToggle({
		Name = 'Prediction',
		Default = true,
		Tooltip = 'Builds where the enemy is heading'
	})
	Size = BoxAura:CreateDropdown({
		Name = 'Box size',
		List = {'Auto', '1x1', '2x2'},
		Tooltip = 'How wide the box is. Auto makes it wider around moving enemies'
	})
	Grounded = BoxAura:CreateToggle({
		Name = 'Only on ground',
		Default = true,
		Tooltip = 'Only boxes enemies standing on a block'
	})
	Suffocate = BoxAura:CreateToggle({
		Name = 'Suffocate',
		Tooltip = 'Also fills the space the player is standing in'
	})
	WoolOnly = BoxAura:CreateToggle({
		Name = 'Wool only',
		Default = true,
		Tooltip = 'Only uses wool'
	})
	Notify = BoxAura:CreateToggle({
		Name = 'Notify',
		Default = true,
		Tooltip = 'Tells you when you carry too few blocks'
	})
end)

run(function()
	local AutoClicker
	local Attack
	local CPS
	local Place
	local BlockCPS = {Object = {}}

	local function canClick()
		if inputService:GetFocusedTextBox() then return false end
		local menu = vape.gui:FindFirstChild('ScaledGui')
		menu = menu and menu:FindFirstChild('ClickGui')
		return not (menu and menu.Visible)
	end

	local function heldKind()
		local name = heldName()
		if not name then return nil end
		if type(bedfight.SwordsData[name]) == 'table' then
			return Attack.Enabled and 'sword' or nil
		end
		local data = bedfight.ItemsData and bedfight.ItemsData[name]
		if data and data.Class == 'Blocks' then
			return Place.Enabled and 'block' or nil
		end
		return nil
	end

	AutoClicker = vape.Categories.Combat:CreateModule({
		Name = 'AutoClicker',
		Function = function(callback)
			if callback then
				local nextClick
				repeat
					local kind = entitylib.isAlive and inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and canClick() and heldKind()
					if kind then
						local now = os.clock()
						local cps = math.max((kind == 'block' and BlockCPS or CPS):GetRandomValue(), 1)
						if not nextClick then
							nextClick = now + 1 / cps
						elseif now >= nextClick then
							nextClick = now + 1 / cps
							local signals = bedfight.Signals
							if kind == 'sword' then
								store.swung = tick()
								if signals and signals.MobileSword then
									signals.MobileSword:Fire()
								end
							elseif signals and signals.MobileBuild then
								signals.MobileBuild:Fire()
							end
						end
					else
						nextClick = nil
					end
					task.wait()
				until not AutoClicker.Enabled
			end
		end,
		Tooltip = 'Clicks for you while you hold the attack button'
	})
	Attack = AutoClicker:CreateGroup({
		Name = 'Attack',
		Default = true,
		Tooltip = 'Swings your sword while you hold attack'
	})
	CPS = Attack:CreateTwoSlider({
		Name = 'CPS',
		Min = 1,
		Max = 20,
		DefaultMin = 9,
		DefaultMax = 9
	})
	Place = AutoClicker:CreateGroup({
		Name = 'Place Blocks',
		Function = function(callback)
			if BlockCPS.Object then
			end
		end,
		Tooltip = 'Places blocks while you hold attack'
	})
	BlockCPS = Place:CreateTwoSlider({
		Name = 'Block CPS',
		Min = 1,
		Max = 20,
		DefaultMin = 12,
		DefaultMax = 12,
		Darker = true
	})
end)

run(function()
	local Reach
	local Range
	local Width
	local Place
	local PlaceRange
	local Break
	local BreakRange
	local original = {}
	local placeOld
	local mineOld = {}
	local INFINITE, MAP, FALLBACK, BREAK_MAX = 99, 3000, 99, 21
	local wrapped = {}

	local function writable(data)
		if not table.isfrozen(data) then return true end
		if not setreadonly then return false end
		setreadonly(data, false)
		return true
	end

	local function placeRange()
		return PlaceRange.Value >= INFINITE and MAP or PlaceRange.Value
	end

	local function wrapFallbacks(enabled)
		local block = bedfight.Block
		if type(block) ~= 'table' then return end
		for _, name in {'GetNextBlockPosInDirection', 'GetPredictedBlockPosInRadius'} do
			local entry = wrapped[name]
			if enabled and not entry and type(block[name]) == 'function' then
				local old = block[name]
				entry = {Old = old}
				if name == 'GetNextBlockPosInDirection' then
					entry.New = function(a, b, c, range, ...)
						return old(a, b, c, Reach.Enabled and type(range) == 'number' and math.min(range, FALLBACK) or range, ...)
					end
				else
					entry.New = function(a, range, ...)
						return old(a, Reach.Enabled and type(range) == 'number' and math.min(range, FALLBACK) or range, ...)
					end
				end
				block[name] = entry.New
				wrapped[name] = entry
			elseif not enabled and entry and block[name] == entry.New then
				block[name] = entry.Old
				wrapped[name] = nil
			end
		end
	end

	local function apply(enabled)
		for name, data in bedfight.SwordsData do
			if type(data) ~= 'table' or not (data.Range and data.HitboxSize) then continue end
			if not writable(data) then continue end
			original[name] = original[name] or {data.Range, data.HitboxSize}
			local range, size = original[name][1], original[name][2]
			if enabled then
				data.Range = Range.Value / 2
				data.HitboxSize = Vector3.new(math.max(size.X, Width.Value), math.max(size.Y, Width.Value), Range.Value)
			else
				data.Range, data.HitboxSize = range, size
			end
		end

		local place = bedfight.BlocksData and bedfight.BlocksData.Default
		if type(place) == 'table' and place.Range and writable(place) then
			placeOld = placeOld or place.Range
			place.Range = enabled and Place.Enabled and placeRange() or placeOld
		end
		wrapFallbacks(enabled and Place.Enabled)
		for name, data in bedfight.MiningData do
			if type(data) == 'table' and data.Range and writable(data) then
				mineOld[name] = mineOld[name] or data.Range
				data.Range = enabled and Break.Enabled and math.min(BreakRange.Value, BREAK_MAX) or mineOld[name]
			end
		end
	end

	local function refresh()
		if Reach.Enabled and BreakRange then
			apply(true)
		end
	end

	Reach = vape.Categories.Combat:CreateModule({
		Name = 'Reach',
		Function = function(callback)
			apply(callback)
		end,
		Tooltip = 'Lets you hit, place and mine from further away'
	})
	Range = Reach:CreateSlider({
		Name = 'Range',
		Min = 10.5,
		Max = 14,
		Default = 14,
		Decimal = 10,
		Suffix = 'studs',
		Function = refresh,
		Tooltip = 'How far away a target can be'
	})
	Width = Reach:CreateSlider({
		Name = 'Width',
		Min = 4,
		Max = 12,
		Default = 4,
		Decimal = 10,
		Suffix = 'studs',
		Function = refresh,
		Tooltip = 'How far from your cursor a swing can land'
	})
	Place = Reach:CreateGroup({
		Name = 'Place',
		Function = function(callback)
			refresh()
		end,
		Tooltip = 'Lets you place blocks from further away'
	})
	PlaceRange = Place:CreateSlider({
		Name = 'Place range',
		Min = 1,
		Max = INFINITE,
		Default = INFINITE,
		Suffix = 'studs',
		Darker = true,
		Format = function(value)
			return value >= INFINITE and 'Infinite' or nil
		end,
		Function = refresh,
		Tooltip = 'How far away a block can be placed'
	})
	Break = Reach:CreateGroup({
		Name = 'Break',
		Function = function(callback)
			refresh()
		end,
		Tooltip = 'Lets you mine from further away'
	})
	BreakRange = Break:CreateSlider({
		Name = 'Break range',
		Min = 18,
		Max = BREAK_MAX,
		Default = BREAK_MAX,
		Decimal = 2,
		Suffix = 'studs',
		Darker = true,
		Function = function(value)
			if value > BREAK_MAX then
				BreakRange:SetValue(BREAK_MAX)
				return
			end
			refresh()
		end,
		Tooltip = 'How far away a block can be mined'
	})
end)

run(function()
	local Velocity
	local Horizontal
	local Vertical
	local Chance
	local Targeting
	local attribute
	local rand = Random.new()

	local function scaled(velocity)
		if rand:NextNumber(0, 100) > Chance.Value then return velocity end
		if Targeting.Enabled and not entitylib.EntityPosition({Range = 50, Part = 'RootPart', Players = true}) then return velocity end
		local hort, vert = Horizontal.Value / 100, Vertical.Value / 100
		if hort == 0 and vert == 0 then return nil end
		return Vector3.new(velocity.X * hort, velocity.Y * vert, velocity.Z * hort)
	end

	Velocity = vape.Categories.Combat:CreateModule({
		Name = 'Velocity',
		Function = function(callback)
			if callback then
				if store.knockbackFilter('Velocity', scaled) then return end

				notif('Velocity', 'Your executor cannot hook the knockback handler, so knockback is removed completely instead of scaled.', 8, 'warning')
				attribute = true
				repeat
					if entitylib.isAlive and not entitylib.character.Humanoid:GetAttribute('KnockbackDisabled') then
						entitylib.character.Humanoid:SetAttribute('KnockbackDisabled', true)
					end
					task.wait(0.2)
				until not Velocity.Enabled
			else
				store.knockbackFilter('Velocity', nil)
				if attribute then
					attribute = nil
					if entitylib.isAlive then
						entitylib.character.Humanoid:SetAttribute('KnockbackDisabled', nil)
					end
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
	Chance = Velocity:CreateSlider({
		Name = 'Chance',
		Min = 0,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
	Targeting = Velocity:CreateToggle({Name = 'Only when targeting'})
end)

run(function()
	local SilentAim
	local Targets
	local TargetPart
	local Sort
	local Prediction
	local FOV
	local Range
	local HeadChance
	local TorsoChance
	local OtherProjectiles
	local Blacklist
	local AutoCharge
	local ChargePercent
	local Debug
	local ring
	local oldFire, wrapper
	local rng = Random.new()
	local gameFire = bedfight.Ranged.Fire
	local slot

	local function upvalues(fn)
		if debug.getupvalues then
			local ok, list = pcall(debug.getupvalues, fn)
			if ok and type(list) == 'table' then
				return list
			end
		end
		local list = {}
		for i = 1, 40 do
			local ok, value = pcall(debug.getupvalue, fn, i)
			if not ok then break end
			list[i] = value
		end
		return list
	end

	local function findSlot(fn, depth)
		local folder = remotes.ShootProjectile and remotes.ShootProjectile.Parent
		if not (folder and debug.setupvalue and debug.getupvalue and type(fn) == 'function') then return nil end
		local list = upvalues(fn)
		for i, v in list do
			if v == folder then
				gameFire = fn
				return i
			end
		end
		if depth < 3 then
			for _, v in list do
				if type(v) == 'function' then
					local found = findSlot(v, depth + 1)
					if found then
						return found
					end
				end
			end
		end
		return nil
	end

	local function report(text)
		if Debug.Enabled then
			notif('SilentAim', text, 4)
		end
	end

	local function wanted(name)
		if name == 'Bow' or name == 'Crossbow' then return true end
		if not OtherProjectiles.Enabled then return false end
		for _, v in Blacklist.ListEnabled do
			if v:lower() == name:lower() then
				return false
			end
		end
		return true
	end

	local function pickPart(ent)
		local mode = TargetPart.Value
		if mode == 'Head' then
			return ent.Head or ent.RootPart
		elseif mode == 'Closest' then
			local fov = vape.Libraries.fovcircle
			local head = ent.Head
			if fov and head then
				local _, toHead = fov.ContainsPoint(head.Position, math.huge)
				local _, toRoot = fov.ContainsPoint(ent.RootPart.Position, math.huge)
				return toHead < toRoot and head or ent.RootPart
			end
		elseif mode == 'Randomize' then
			local roll = rng:NextNumber(0, 100)
			if roll < HeadChance.Value then
				return ent.Head or ent.RootPart
			elseif roll < HeadChance.Value + TorsoChance.Value then
				return ent.Character:FindFirstChild('UpperTorso') or ent.RootPart
			end
		end
		return ent.RootPart
	end

	local function plan(self)
		local data = self.TrajectoryData
		if not (entitylib.isAlive and self.Activated and data and data.Velocity) then return nil end
		if rawget(data, 'Aimed') then return nil end
		if not wanted(self.Name) then
			report(self.Name..' is not a weapon SilentAim bends')
			return nil
		end
		local meta = bedfight.ProjectilesData[data.ProjectileName] or data.ProjectileData
		if not (meta and meta.Speed and meta.Gravity) then return nil end

		local root = realRoot()
		local offset = self.Data.Offset
		local eye = gameCamera.CFrame.Position
		local origin = root.Position + gameCamera.CFrame:VectorToWorldSpace(offset)
		local ent = store.targets({
			Origin = origin,
			Range = Range.Value,
			FOV = FOV.Value,
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Walls = Targets.Walls.Enabled,
			Sort = Sort.Value
		})[1]
		if not ent then
			report('Nobody inside the FOV, the shot went where you aimed')
			return nil
		end

		local speed = data.Velocity.Magnitude
		if AutoCharge.Enabled then
			local range = self.Data.ChargeRange
			local charge = math.clamp(ChargePercent.Value / 100, range and range.Min or 0, range and range.Max or 1)
			speed = math.map(charge, 0, 1, meta.Speed.Min, meta.Speed.Max)
		end
		if speed < 1 then return nil end

		local part = pickPart(ent)
		local gravity = math.abs(meta.Gravity.Y)
		local scale = {Horizontal = Prediction.Value, Vertical = Prediction.Value}
		local point = store.aimPoint(origin, speed, gravity, ent, part, scale)
		if not point or (point - origin).Magnitude < 0.1 then return nil end
		origin = root.Position + CFrame.lookAlong(eye, (point - origin).Unit):VectorToWorldSpace(offset)
		point = store.aimPoint(origin, speed, gravity, ent, part, scale)
		if not point or (point - origin).Magnitude < 0.1 then return nil end

		local velocity = (point - origin).Unit * speed
		targetinfo.Targets[ent] = tick() + 1
		report('Sent to '..(ent.Player and ent.Player.Name or ent.Character.Name)..' ('..part.Name..', '..math.floor((point - origin).Magnitude)..' studs)')
		return velocity, CFrame.lookAlong(eye, velocity.Unit)
	end

	SilentAim = vape.Categories.Combat:CreateModule({
		Name = 'SilentAim',
		Function = function(callback)
			ring.Update(callback)
			if callback then
				slot = slot or findSlot(gameFire, 0)
				if not slot then
					notif('SilentAim', 'Your executor cannot reach the game\'s shoot call (no debug.setupvalue), so SilentAim cannot work here. ProjectileAimbot still does.', 10, 'alert')
					task.defer(function()
						if SilentAim.Enabled then
							SilentAim:Toggle()
						end
					end)
					return
				end
				if wrapper then return end
				oldFire = bedfight.Ranged.Fire
				wrapper = function(self, ...)
					local ok, velocity, camera
					if SilentAim.Enabled then
						ok, velocity, camera = pcall(plan, self)
					end
					if not (ok and velocity) then
						return oldFire(self, ...)
					end

					local folder = remotes.ShootProjectile.Parent
					local shoot = remotes.ShootProjectile
					local restored = false
					local function restore()
						if not restored then
							restored = true
							debug.setupvalue(gameFire, slot, folder)
						end
					end
					debug.setupvalue(gameFire, slot, setmetatable({
						ShootProjectile = {
							FireServer = function(_, id, name)
								restore()
								shoot:FireServer(id, name, velocity.Unit, velocity, camera)
							end
						}
					}, {
						__index = function(_, key)
							return folder[key]
						end
					}))
					local results = table.pack(pcall(oldFire, self, ...))
					restore()
					if not results[1] then
						error(results[2], 0)
					end
					return table.unpack(results, 2, results.n)
				end
				bedfight.Ranged.Fire = wrapper
			elseif wrapper and bedfight.Ranged.Fire == wrapper then
				bedfight.Ranged.Fire = oldFire
				oldFire, wrapper = nil, nil
			end
		end,
		Tooltip = 'Silently aims your shots at enemies'
	})
	Targets = SilentAim:CreateTargets({
		Players = true,
		Walls = true
	})
	TargetPart = SilentAim:CreateDropdown({
		Name = 'Part',
		List = {'RootPart', 'Head', 'Closest', 'Randomize'},
		Default = 'RootPart',
		Tooltip = 'Where on the body shots aim'
	})
	HeadChance = SilentAim:CreateSlider({
		Name = 'Head Chance',
		Min = 0,
		Max = 100,
		Default = 50,
		Suffix = '%',
		Darker = true,
		Visible = function()
			return TargetPart.Value == 'Randomize'
		end
	})
	TorsoChance = SilentAim:CreateSlider({
		Name = 'Torso Chance',
		Min = 0,
		Max = 100,
		Default = 50,
		Suffix = '%',
		Darker = true,
		Visible = function()
			return TargetPart.Value == 'Randomize'
		end,
		Tooltip = 'Chance to aim at the torso'
	})
	Sort = SilentAim:CreateDropdown({
		Name = 'Sort Method',
		List = store.sortList,
		Default = 'Cursor',
		Tooltip = 'Who to prefer when several targets are in range'
	})
	Prediction = SilentAim:CreateSlider({
		Name = 'Prediction',
		Min = 0.1,
		Max = 2,
		Default = 1,
		Decimal = 10,
		Tooltip = 'How far ahead of a moving target to aim'
	})
	FOV = SilentAim:CreateSlider({
		Name = 'FOV',
		Min = 1,
		Max = 1000,
		Default = 300,
		Tooltip = 'How far from your cursor a target can be'
	})
	Range = SilentAim:CreateSlider({
		Name = 'Range',
		Min = 30,
		Max = 500,
		Default = 500,
		Suffix = 'studs',
		Tooltip = 'How far away a target can be'
	})
	ring = store.ring(SilentAim, 'BFSAFOVCircle', 'Shows the range around your cursor')
	ring.Radius = function()
		return FOV.Value
	end
	OtherProjectiles = SilentAim:CreateGroup({
		Name = 'Other Projectiles',
		Default = true,
		Tooltip = 'Also aims fireballs and other projectiles'
	})
	Blacklist = OtherProjectiles:CreateTextList({
		Name = 'Blacklist',
		Darker = true,
		Default = {'Teleorb'},
		Placeholder = 'weapon name'
	})
	AutoCharge = SilentAim:CreateGroup({
		Name = 'AutoCharge',
		Tooltip = 'Fires at the set charge however long you draw'
	})
	ChargePercent = AutoCharge:CreateSlider({
		Name = 'Charge Percent',
		Min = 1,
		Max = 100,
		Default = 100,
		Suffix = '%',
		Darker = true
	})
	Debug = SilentAim:CreateToggle({
		Name = 'Debug',
		Tooltip = 'Logs what it does'
	})
end)

run(function()
	local Sprint

	Sprint = vape.Categories.Combat:CreateModule({
		Name = 'Sprint',
		Function = function(callback)
			if callback then
				local sprint = bedfight.ButtonProperties.new('Sprint')
				repeat
					if entitylib.isAlive and entitylib.character.Humanoid.MoveDirection.Magnitude > 0 then
						if not sprint.Active.Value and sprint.Priority == 0 then
							sprint:Set(true, nil, true)
						end
					end
					task.wait(0.1)
				until not Sprint.Enabled
			end
		end,
		Tooltip = 'Keeps you sprinting while you move'
	})
end)

run(function()
	local AutoBuy
	local Buy
	local BlockAmount
	local ArrowAmount
	local GUI
	local SmartCheck
	local Upgrades
	local Custom, CustomPost = {}, {}
	local tried = {}
	local TIERED = {Swords = true, Armor = true, Pickaxes = true}

	local function prompt(tag)
		local best, dist = nil, 10
		for _, v in collectionService:GetTagged(tag) do
			if v:IsA('BasePart') and v:IsDescendantOf(workspace) then
				local mag = (v.Position - entitylib.character.RootPart.Position).Magnitude
				if mag <= dist then
					best, dist = v, mag
				end
			end
		end
		return best
	end

	local function buyResult(name, data)
		local gui = lplr.PlayerGui:FindFirstChild('ItemShopGui')
		local module = gui and gui:FindFirstChild('ItemShopHandler')
		if not module then return nil end
		local ok, handler = pcall(require, module)
		if not ok then return nil end
		local okr, result = pcall(handler.GetBuyResult, name, data)
		return okr and result or nil
	end

	local function count(pattern)
		local total = 0
		for name, amount in store.inventory do
			if name:find(pattern) then
				total += amount
			end
		end
		return total
	end

	local function screenOpen(name)
		local gui = lplr.PlayerGui:FindFirstChild(name)
		return gui ~= nil and gui:IsA('LayerCollector') and gui.Enabled
	end

	local function shop(stand)
		local kit = lplr:FindFirstChild('Kit')
		local list = bedfight.ItemShopData.GetItemShop(false, kit and kit.Value or '')
		local function try(category, name, data, want, have)
			local last = tried[name]
			if last and last.Until > tick() and not (have and last.Expect and have >= last.Expect) then return end
			if buyResult(name, data) ~= 'Buy' then return end
			local per = data.Amount or 1
			local n = want and have and math.ceil((want - have) / per) or 1
			for currency, price in data.Price or {} do
				if type(price) == 'number' and price > 0 then
					n = math.min(n, math.floor((getItem(currency) or 0) / price))
				end
			end
			n = math.clamp(n, 1, 4)
			tried[name] = {Until = tick() + 1.5, Expect = have and have + n * per}
			for _ = 1, n do
				fireRemote('PurchaseItemShopItem', stand, category, name)
			end
			return true
		end

		local function extras(entries)
			for _, want in entries do
				for _, entry in list do
					for _, data in entry.List do
						if data.Name:lower() == want.Name then
							local have = data.ReplaceName and count(data.Name..'$') or getItem(data.Name) or 0
							if have < want.Amount and try(entry.Category, data.Name, data, want.Amount, have) then return true end
						end
					end
				end
			end
			return false
		end
		if extras(Custom) then return true end

		local saving = {}

		local function blocked(data)
			for currency in data.Price or {} do
				if saving[currency] then return true end
			end
			return false
		end

		local function reserve(data)
			if SmartCheck.Enabled and data then
				for currency in data.Price or {} do
					saving[currency] = true
				end
			end
		end

		for _, key in Buy.List do
			if Buy:Has(key) then
				for _, entry in list do
					local category = entry.Category
					if TIERED[key] and category == key then
						local nextTier
						for _, data in entry.List do
							if data.Max == 1 and not data.Kit then
								local result = buyResult(data.Name, data)
								if result == 'Max' then
									nextTier = nil
								elseif result == 'Not Enough' and not nextTier then
									nextTier = data
								end
							end
						end
						for i = #entry.List, 1, -1 do
							local data = entry.List[i]
							if data.Max == 1 then
								if not data.Kit and buyResult(data.Name, data) == 'Max' then
									break
								end
								if not blocked(data) and try(category, data.Name, data) then return true end
							end
						end
						reserve(nextTier)
					elseif not TIERED[key] then
						for i = #entry.List, 1, -1 do
							local data = entry.List[i]
							if (key == 'Bow' or key == 'Crossbow') and category == 'Ranged' and data.Name == key and data.Max == 1 then
								if not blocked(data) and try(category, data.Name, data) then return true end
								if not getItem(key) and buyResult(data.Name, data) == 'Not Enough' then
									reserve(data)
								end
							elseif key == 'Wool' and data.Name == 'Wool' then
								local have = count('Wool$')
								if have < BlockAmount.Value and not blocked(data) and try(category, data.Name, data, BlockAmount.Value, have) then return true end
							elseif key == 'Arrows' and data.Name == 'Arrow' and (getItem('Bow') or getItem('Crossbow')) then
								local have = count('^Arrow$')
								if have < ArrowAmount.Value then
									if not blocked(data) and try(category, data.Name, data, ArrowAmount.Value, have) then return true end
									if buyResult(data.Name, data) == 'Not Enough' then
										reserve(data)
									end
								end
							end
						end
					end
				end
			end
		end
		return extras(CustomPost)
	end

	local function upgrade(stand)
		local folder = bedfight.TeamUpgrades:FindFirstChild(lplr.Team.Name)
		if not folder then return end
		for index, name in bedfight.TeamUpgradesData.UpgradesOrder do
			local value, meta = folder:FindFirstChild(name), bedfight.TeamUpgradesData.Upgrades[name]
			local price = Upgrades and Upgrades:Has(name) and value and meta and meta.Prices[value.Value + 1]
			if price then
				local afford = true
				for currency, amount in price do
					if (getItem(currency) or 0) < amount then
						afford = false
					end
				end
				if afford then
					fireRemote('TeamUpgrade', stand, index)
					return
				end
			end
		end
	end

	AutoBuy = vape.Categories.Inventory:CreateModule({
		Name = 'AutoBuy',
		Function = function(callback)
			if callback then
				repeat
					local bought = false
					if entitylib.isAlive and inMatch() then
						local stand = prompt('ItemShopPrompt')
						if stand and (not GUI.Enabled or screenOpen('ItemShopGui')) then
							bought = shop(stand)
						end
						stand = prompt('TeamUpgradePrompt')
						if stand and (not GUI.Enabled or screenOpen('TeamUpgradesGui')) then
							upgrade(stand)
						end
					end
					task.wait(bought and 0.1 or 0.35)
				until not AutoBuy.Enabled
			end
		end,
		Tooltip = 'Buys gear and upgrades as soon as you can afford them near a shop'
	})
	Buy = AutoBuy:CreateMultiDropdown({
		Name = 'Buy',
		List = {'Swords', 'Armor', 'Pickaxes', 'Bow', 'Crossbow', 'Arrows', 'Wool'},
		Default = {'Swords', 'Armor'},
		Tooltip = 'What it buys, in this order of priority'
	})
	ArrowAmount = AutoBuy:CreateSlider({
		Name = 'Keep arrows',
		Min = 8,
		Max = 64,
		Default = 16,
		Darker = true,
		Visible = function() return Buy:Has('Arrows') end
	})
	BlockAmount = AutoBuy:CreateSlider({
		Name = 'Keep wool',
		Min = 8,
		Max = 128,
		Default = 32,
		Darker = true,
		Visible = function() return Buy:Has('Wool') end
	})
	GUI = AutoBuy:CreateToggle({
		Name = 'GUI check',
		Tooltip = 'Only buys while a shop screen is open'
	})
	SmartCheck = AutoBuy:CreateToggle({
		Name = 'Smart check',
		Default = true,
		Tooltip = 'Saves resources for higher priority items instead of buying cheaper ones first'
	})
	AutoBuy:CreateTextList({
		Name = 'Item',
		Placeholder = 'priority/item/amount/after',
		Tooltip = 'Extra items to keep in stock, such as 1/Fireball/2',
		Function = function(list)
			table.clear(Custom)
			table.clear(CustomPost)
			for _, entry in list do
				local tab = entry:split('/')
				local priority, amount = tonumber(tab[1]), tonumber(tab[3])
				if priority and tab[2] and amount then
					table.insert(tab[4] and CustomPost or Custom, {Priority = priority, Name = tab[2]:lower(), Amount = amount})
				end
			end
			for _, tab in {Custom, CustomPost} do
				table.sort(tab, function(a, b)
					return a.Priority < b.Priority
				end)
			end
		end
	})
	Upgrades = AutoBuy:CreateMultiDropdown({
		Name = 'Team upgrades',
		List = table.clone(bedfight.TeamUpgradesData.UpgradesOrder),
		Default = {'Team Generator'},
		Tooltip = 'Team upgrades to buy'
	})
end)

run(function()
	local ChestSteal
	local Chests

	local function chestInRange(team)
		if not entitylib.isAlive then return false end
		for _, v in collectionService:GetTagged('TeamChest') do
			if v.Name == team and v:IsDescendantOf(workspace) then
				return (v:GetPivot().Position - entitylib.character.RootPart.Position).Magnitude <= 24
			end
		end
		return false
	end

	local function lootChests()
		local mine = inMatch() and lplr.Team.Name or nil
		if not mine then return end
		for _, storage in bedfight.TeamChests:GetChildren() do
			local own = storage.Name == mine
			if (Chests.Value == 'Own team' and not own) or (Chests.Value == 'Enemy teams' and own) then continue end
			if not chestInRange(storage.Name) then continue end
			for _, slot in storage:GetChildren() do
				local index, item = tonumber(slot.Name), slot:GetAttribute('Name')
				if index and item and item ~= '' and not (own and ((store.bankSlots and store.bankSlots[index]) or (store.lobbySlots and store.lobbySlots[index]))) then
					fireRemote('TakeItemFromChest', storage.Name, index, item)
					task.wait(0.1)
					if not ChestSteal.Enabled then return end
				end
			end
		end
	end

	ChestSteal = vape.Categories.Inventory:CreateModule({
		Name = 'ChestSteal',
		Function = function(callback)
			if callback then
				repeat
					if entitylib.isAlive and inMatch() then
						lootChests()
					end
					task.wait(0.3)
				until not ChestSteal.Enabled
			end
		end,
		Tooltip = 'Takes items from team chests you are standing next to'
	})
	Chests = ChestSteal:CreateDropdown({
		Name = 'Chests',
		List = {'All teams', 'Enemy teams', 'Own team'},
		Tooltip = 'Which team chests to take from'
	})
end)

run(function()
	local AutoBank
	local Whitelist
	local Custom
	local LowHP
	local Void
	local Withdraw
	local Rubberband
	local Notify
	local banked = {}
	local bankedAt = 0
	local sent = {}
	local safeSince, lastGround, lostSince
	local spawnedAt = 0

	local function tell(text)
		if Notify.Enabled then
			notif('AutoBank', text, 3)
		end
	end

	local function storage()
		return inMatch() and bedfight.TeamChests:FindFirstChild(lplr.Team.Name) or nil
	end

	local NAMES = {
		Emerald = '^Emerald$',
		Diamond = '^Diamond$',
		Iron = '^Iron$',
		Telepearl = '^Teleorb$',
		Arrow = 'Arrow$',
		Wool = 'Wool$'
	}
	local GROUPS = {'Emerald', 'Diamond', 'Iron', 'Telepearl', 'Arrow', 'Wool'}

	local function matches(group, name)
		return name:find(NAMES[group]) ~= nil
	end

	local function wanted(name)
		for _, group in GROUPS do
			if Whitelist:Has(group) and matches(group, name) then return true end
		end
		local lower = name:lower()
		for _, entry in Custom.ListEnabled do
			if lower == entry:lower() then return true end
		end
		return false
	end

	local function storable(name)
		local data = bedfight.ItemsData and bedfight.ItemsData[name]
		return type(data) == 'table' and data.CanStoreInChest == true
	end

	local function falling(root)
		if entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
			lastGround = root.Position.Y
			return false
		end
		if root.AssemblyLinearVelocity.Y > -10 or (lastGround and root.Position.Y > lastGround - 6) then return false end
		return store.inVoid(root, 0.5)
	end

	local function rubberbanding()
		if not isnetworkowner then return false end
		local real = realRoot()
		if tick() - spawnedAt < 3 or not (real and real.Parent) or isnetworkowner(real) then
			lostSince = nil
			return false
		end
		lostSince = lostSince or tick()
		return tick() - lostSince > 0.5
	end

	local function bank(all)
		local chest = storage()
		if not chest then return end
		local used, count = {}, 0
		for slot in banked do
			used[slot] = true
		end
		for name, amount in store.inventory do
			if amount > 0 and amount ~= math.huge and (wanted(name) or (all and storable(name))) and (sent[name] or 0) < tick() then
				local index
				for i = 1, 20 do
					local slot = chest:FindFirstChild(tostring(i))
					if slot and slot:GetAttribute('Name') == name then
						index = i
						break
					end
				end
				if not index then
					for i = 1, 20 do
						if not used[i] and not chest:FindFirstChild(tostring(i)) then
							index = i
							break
						end
					end
				end
				if index then
					used[index] = true
					banked[index] = name
					sent[name] = tick() + 1
					count += 1
					fireRemote('PutItemInChest', name, lplr.Team.Name, index)
				end
			end
		end
		if count > 0 then
			bankedAt = tick()
			tell(string.format('Put %d %s in your team chest.', count, count == 1 and 'stack' or 'stacks'))
		end
	end

	local function withdraw()
		local chest = storage()
		if not chest or not next(banked) then return end
		local count = 0
		for index, name in banked do
			local slot = chest:FindFirstChild(tostring(index))
			if slot and slot:GetAttribute('Name') == name then
				fireRemote('TakeItemFromChest', lplr.Team.Name, index, name)
				count += 1
			end
		end
		table.clear(banked)
		if count > 0 then
			tell(string.format('Took %d %s back out of your team chest.', count, count == 1 and 'stack' or 'stacks'))
		end
	end

	local function nearShop(root)
		for _, v in collectionService:GetTagged('ItemShopPrompt') do
			if v:IsA('BasePart') and v:IsDescendantOf(workspace) and (v.Position - root.Position).Magnitude <= 10 then
				return true
			end
		end
		return false
	end

	AutoBank = vape.Categories.Inventory:CreateModule({
		Name = 'AutoBank',
		Function = function(callback)
			if callback then
				store.bankSlots = banked
				spawnedAt = tick()
				AutoBank:Clean(entitylib.Events.LocalAdded:Connect(function()
					safeSince, lastGround, lostSince = nil, nil, nil
					spawnedAt = tick()
				end))
				repeat
					if entitylib.isAlive and inMatch() and not store.lobbyBusy then
						local root = entitylib.character.RootPart
						local health = entitylib.character.Humanoid.Health
						local pulled = Rubberband.Enabled and rubberbanding()
						local danger = pulled or health > 0 and health <= LowHP.Value or (Void.Enabled and falling(root))
						if danger then
							safeSince = nil
							bank(pulled)
						elseif next(banked) and tick() - bankedAt > 1 then
							if Withdraw.Value == 'At shop' then
								if nearShop(root) then
									withdraw()
								end
							elseif entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air and health > LowHP.Value + 10 then
								safeSince = safeSince or tick()
								if tick() - safeSince > 1 then
									withdraw()
								end
							else
								safeSince = nil
							end
						end
					end
					task.wait(0.1)
				until not AutoBank.Enabled
			else
				if store.bankSlots == banked then
					store.bankSlots = nil
				end
			end
		end,
		Tooltip = 'Stores your items in your team chest when in danger'
	})
	Whitelist = AutoBank:CreateMultiDropdown({
		Name = 'Whitelist',
		List = GROUPS,
		Default = {'Emerald', 'Diamond', 'Iron'},
		Tooltip = 'Items to put in the chest'
	})
	Custom = AutoBank:CreateTextList({
		Name = 'Custom Whitelist',
		Placeholder = 'item name',
		Tooltip = 'Extra item names to bank, such as Fireball'
	})
	LowHP = AutoBank:CreateSlider({
		Name = 'Low HP',
		Min = 5,
		Max = 90,
		Default = 30,
		Tooltip = 'Health to act at, in hit points'
	})
	Void = AutoBank:CreateToggle({
		Name = 'While falling',
		Default = true,
		Tooltip = 'Also banks while you are falling into the void'
	})
	Rubberband = AutoBank:CreateToggle({
		Name = 'While rubberbanding',
		Tooltip = 'Banks everything you carry while the server is pulling you back'
	})
	Withdraw = AutoBank:CreateDropdown({
		Name = 'Take back',
		List = {'When safe', 'At shop'},
		Tooltip = 'When safe - once you are safe again\nAt shop - only when near a shop'
	})
	Notify = AutoBank:CreateToggle({
		Name = 'Notify',
		Default = true,
		Tooltip = 'Tells you when it banks and takes items back'
	})
end)

run(function()
	local ShopTierBypass
	local hooked = setmetatable({}, {__mode = 'k'})

	local function handler()
		local gui = lplr.PlayerGui:FindFirstChild('ItemShopGui')
		local module = gui and gui:FindFirstChild('ItemShopHandler')
		if not module then return nil end
		local ok, result = pcall(require, module)
		return ok and type(result) == 'table' and result or nil
	end

	local function hook(module)
		if hooked[module] or type(module.GetBuyResult) ~= 'function' then return end
		local original = module.GetBuyResult
		hooked[module] = original
		module.GetBuyResult = function(name, data, ...)
			local result = original(name, data, ...)
			if result ~= 'Locked' or not ShopTierBypass.Enabled or type(data) ~= 'table' or not (bedfight.SwordsData and bedfight.SwordsData[name]) then
				return result
			end
			local copy = table.clone(data)
			copy.RequiredItems, copy.ExcludedFromItems, copy.ExcludedFromClasses = nil, nil, nil
			return original(name, copy, ...)
		end
	end

	local function unhook()
		for module, original in hooked do
			if module.GetBuyResult ~= original then
				module.GetBuyResult = original
			end
		end
		table.clear(hooked)
	end

	ShopTierBypass = vape.Categories.Inventory:CreateModule({
		Name = 'ShopTierBypass',
		Function = function(callback)
			if not callback then
				unhook()
				return
			end
			repeat
				local module = handler()
				if module then
					hook(module)
				end
				task.wait(1)
			until not ShopTierBypass.Enabled
		end,
		Tooltip = 'Lets you buy any sword without the tier before it'
	})
end)

run(function()
	local ArmorHUD
	local Sword
	local Background
	local icons = {}
	local holder

	local function image(name)
		local data = name and name ~= '' and bedfight.ItemsData[name]
		return data and data.Image or nil
	end

	local function update()
		local info = lplr:FindFirstChild('EquippedArmorInfo')
		local list = {}
		for _, slot in {'Helmet', 'Chestplate', 'Pants'} do
			local value = info and info:FindFirstChild(slot)
			table.insert(list, image(value and value.Value) or false)
		end
		table.insert(list, Sword.Enabled and image(store.tools.sword) or false)
		for i, icon in icons do
			icon.Image = list[i] or ''
			icon.Visible = list[i] ~= false
		end
	end

	ArmorHUD = vape.Categories.Legit:CreateModule({
		Name = 'ArmorHUD',
		Category = 'Hud',
		Function = function(callback)
			if callback then
				ArmorHUD:Clean(vapeEvents.InventoryChanged.Event:Connect(update))
				local info = lplr:FindFirstChild('EquippedArmorInfo')
				for _, v in info and info:GetChildren() or {} do
					if v:IsA('StringValue') then
						ArmorHUD:Clean(v:GetPropertyChangedSignal('Value'):Connect(update))
					end
				end
				update()
			end
		end,
		Size = UDim2.fromOffset(48, 184),
		Tooltip = 'Shows the armor you wear and your best sword'
	})
	Sword = ArmorHUD:CreateToggle({
		Name = 'Sword',
		Default = true,
		Function = function()
			if ArmorHUD.Enabled then
				update()
			end
		end
	})
	Background = ArmorHUD:CreateColorSlider({
		Name = 'Colour',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			holder.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
			holder.BackgroundTransparency = 1 - opacity
		end
	})

	holder = Instance.new('Frame')
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundColor3 = Color3.new()
	holder.BackgroundTransparency = 0.5
	holder.Parent = ArmorHUD.Children
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = holder
	local layout = Instance.new('UIListLayout')
	layout.Padding = UDim.new(0, 4)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	for i = 1, 4 do
		local icon = Instance.new('ImageLabel')
		icon.Size = UDim2.fromOffset(40, 40)
		icon.BackgroundTransparency = 1
		icon.ScaleType = Enum.ScaleType.Fit
		icon.LayoutOrder = i
		icon.Visible = false
		icon.Parent = holder
		icons[i] = icon
	end
end)

run(function()
	local UICleanup
	local groups = {
		Popups = {'KitPopupsGui', 'AnnouncementGui', 'NotificationGui', 'AchievementGui', 'OfflineRewardsGui', 'GiftedKitGui', 'GroupVerificationGui', 'UpdateLogGui'},
		['Purchase effects'] = {'PurchaseEffectGui', 'PurchasingEffectGui2'},
		['Damage flash'] = {'DamageScreenEffectGui'},
		['Shift lock icon'] = {'ShiftlockDisplayGui'}
	}
	local toggles = {}
	local TopBar
	local saved = {}

	local function hide(obj, prop)
		if obj[prop] then
			saved[obj] = saved[obj] or prop
			obj[prop] = false
		end
	end

	local function restore(filter)
		for obj, prop in saved do
			if not filter or filter(obj) then
				saved[obj] = nil
				pcall(function()
					obj[prop] = true
				end)
			end
		end
	end

	UICleanup = vape.Categories.Legit:CreateModule({
		Name = 'UICleanup',
		Function = function(callback)
			if callback then
				repeat
					local gui = lplr:FindFirstChildOfClass('PlayerGui')
					if gui then
						for group, names in groups do
							if toggles[group].Enabled then
								for _, name in names do
									local screen = gui:FindFirstChild(name)
									if screen and screen:IsA('ScreenGui') then
										hide(screen, 'Enabled')
									end
								end
							end
						end
						if TopBar.Enabled then
							local list = gui:FindFirstChild('TopbarButtonsGui') and gui.TopbarButtonsGui:FindFirstChild('ButtonsList')
							for _, name in {'UpdateLog', 'Codes'} do
								local button = list and list:FindFirstChild(name)
								if button and button:IsA('GuiObject') then
									hide(button, 'Visible')
								end
							end
						end
					end
					task.wait(0.25)
				until not UICleanup.Enabled
			else
				restore()
			end
		end,
		Tooltip = 'Keeps popups and extra buttons off your screen'
	})
	for group in groups do
		toggles[group] = UICleanup:CreateToggle({
			Name = group,
			Default = true,
			Function = function(callback)
				if not callback then
					restore(function(obj)
						return table.find(groups[group], obj.Name) ~= nil
					end)
				end
			end
		})
	end
	TopBar = UICleanup:CreateToggle({
		Name = 'Top bar buttons',
		Default = true,
		Function = function(callback)
			if not callback then
				restore(function(obj)
					return obj.Name == 'UpdateLog' or obj.Name == 'Codes'
				end)
			end
		end,
		Tooltip = 'The update log and codes buttons'
	})
end)

run(function()
	local BedESP
	local EnemyOnly
	local Fill
	local ShowName
	local ShowDistance
	local Reference = {}
	local folder = Instance.new('Folder')
	folder.Parent = vape.gui
	vape:Clean(folder)

	local function teamColor(name)
		local team = game:GetService('Teams'):FindFirstChild(tostring(name))
		return team and team.TeamColor.Color or Color3.fromRGB(220, 60, 60)
	end

	local function added(bed)
		if Reference[bed] then return end
		local hitbox = bed:IsA('Model') and bed:WaitForChild('BedHitbox', 5)
		if not hitbox or Reference[bed] or not BedESP.Enabled then return end
		local color = teamColor(bed:GetAttribute('Team'))
		local box = Instance.new('BoxHandleAdornment')
		box.Adornee = hitbox
		box.Size = hitbox.Size + Vector3.new(0.2, 0.2, 0.2)
		box.AlwaysOnTop = true
		box.ZIndex = 0
		box.Color3 = color
		box.Transparency = 1 - Fill.Value
		box.Parent = folder
		local billboard = Instance.new('BillboardGui')
		billboard.Adornee = hitbox
		billboard.AlwaysOnTop = true
		billboard.Size = UDim2.fromOffset(160, 18)
		billboard.StudsOffset = Vector3.new(0, 4, 0)
		billboard.Parent = folder
		local label = Instance.new('TextLabel')
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextSize = 13
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.4
		label.Parent = billboard
		Reference[bed] = {Box = box, Billboard = billboard, Label = label, Hitbox = hitbox}
	end

	local function removed(bed)
		local ref = Reference[bed]
		if ref then
			Reference[bed] = nil
			ref.Box:Destroy()
			ref.Billboard:Destroy()
		end
	end

	BedESP = vape.Categories.Render:CreateModule({
		Name = 'BedESP',
		Function = function(callback)
			if callback then
				local function watch(container)
					BedESP:Clean(container.ChildAdded:Connect(function(bed)
						task.spawn(added, bed)
					end))
					BedESP:Clean(container.ChildRemoved:Connect(removed))
					for _, bed in container:GetChildren() do
						task.spawn(added, bed)
					end
				end
				BedESP:Clean(workspace.ChildAdded:Connect(function(v)
					if v.Name == 'BedsContainer' then
						watch(v)
					end
				end))
				if workspace:FindFirstChild('BedsContainer') then
					watch(workspace.BedsContainer)
				end

				repeat
					local mine = lplr.Team and lplr.Team.Name
					for bed, ref in Reference do
						local team = bed:GetAttribute('Team')
						local shown = not (EnemyOnly.Enabled and team == mine)
						ref.Box.Visible = shown
						ref.Box.Transparency = 1 - Fill.Value
						ref.Billboard.Enabled = shown and (ShowName.Enabled or ShowDistance.Enabled)
						if ref.Billboard.Enabled then
							local text = ShowName.Enabled and tostring(team)..' Bed' or ''
							if ShowDistance.Enabled and entitylib.isAlive then
								text ..= string.format(' [%d]', (ref.Hitbox.Position - entitylib.character.RootPart.Position).Magnitude)
							end
							ref.Label.Text = text
						end
					end
					task.wait(0.2)
				until not BedESP.Enabled
			else
				for bed in table.clone(Reference) do
					removed(bed)
				end
			end
		end,
		Tooltip = 'Shows beds through walls'
	})
	EnemyOnly = BedESP:CreateToggle({
		Name = 'Enemy only',
		Default = true
	})
	Fill = BedESP:CreateSlider({
		Name = 'Opacity',
		Min = 0.1,
		Max = 1,
		Default = 0.5,
		Decimal = 10
	})
	ShowName = BedESP:CreateToggle({
		Name = 'Team name',
		Default = true
	})
	ShowDistance = BedESP:CreateToggle({
		Name = 'Distance',
		Default = true
	})
end)

run(function()
	local BedPlates
	local Background
	local Color
	local Counter
	local Reach
	local Reference = {}
	local folder = Instance.new('Folder')
	folder.Parent = vape.gui
	vape:Clean(folder)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include

	local function scan(hitbox)
		local container = workspace:FindFirstChild('PlayersBlocksContainer')
		if not container then return {} end
		overlap.FilterDescendantsInstances = {container}
		local reach = Reach.Value * 3 * 2
		local counts, seen = {}, {}
		for _, part in workspace:GetPartBoundsInBox(hitbox.CFrame, hitbox.Size + Vector3.new(reach, reach, reach), overlap) do
			local node = part
			while node.Parent and node.Parent.Parent ~= container and node.Parent ~= container do
				node = node.Parent
			end
			local kind = node.Parent and node.Parent ~= container and node.Parent.Name or node.Name
			if not seen[node] then
				seen[node] = true
				counts[kind] = (counts[kind] or 0) + 1
			end
		end
		local list = {}
		for kind, amount in counts do
			table.insert(list, {kind, amount})
		end
		table.sort(list, function(a, b)
			return a[2] == b[2] and a[1] < b[1] or a[2] > b[2]
		end)
		return list
	end

	local function refresh(billboard)
		local frame = billboard.Frame
		local list = scan(billboard.Adornee)
		local key = ''
		for _, entry in list do
			key ..= entry[1]..entry[2]..';'
		end
		if frame:GetAttribute('Shown') == key then return end
		frame:SetAttribute('Shown', key)
		for _, obj in frame:GetChildren() do
			if obj:IsA('ImageLabel') or obj:IsA('TextLabel') then
				obj:Destroy()
			end
		end
		billboard.Enabled = #list > 0
		for index, entry in list do
			if index > 6 then break end
			local data = bedfight.ItemsData and bedfight.ItemsData[entry[1]]
			local image = Instance.new('ImageLabel')
			image.Size = UDim2.fromOffset(32, 32)
			image.BackgroundTransparency = 1
			image.Image = data and data.Image or ''
			image.Parent = frame
			local amount = Instance.new('TextLabel')
			amount.Name = 'Amount'
			amount.Size = UDim2.fromScale(1, 1)
			amount.BackgroundTransparency = 1
			amount.Text = (data and data.Image) and (Counter.Enabled and tostring(entry[2]) or '') or entry[1]:sub(1, 6)
			amount.TextColor3 = Color3.new(1, 1, 1)
			amount.TextSize = (data and data.Image) and 16 or 10
			amount.TextStrokeTransparency = 0.3
			amount.Font = Enum.Font.Arial
			amount.Parent = image
		end
	end

	local function added(bed)
		if Reference[bed] then return end
		local hitbox = bed:IsA('Model') and bed:WaitForChild('BedHitbox', 5)
		if not hitbox or Reference[bed] or not BedPlates.Enabled then return end
		local billboard = Instance.new('BillboardGui')
		billboard.Name = 'bed'
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
		billboard.Size = UDim2.fromOffset(36, 36)
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		billboard.Adornee = hitbox
		local frame = Instance.new('Frame')
		frame.Name = 'Frame'
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		frame.BackgroundTransparency = 1 - (Background.Enabled and Color.Opacity or 0)
		frame.Parent = billboard
		local layout = Instance.new('UIListLayout')
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Padding = UDim.new(0, 4)
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
			billboard.Size = UDim2.fromOffset(math.max(layout.AbsoluteContentSize.X + 4, 36), 36)
		end)
		layout.Parent = frame
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = frame
		billboard.Parent = folder
		Reference[bed] = billboard
		refresh(billboard)
	end

	local function removed(bed)
		if Reference[bed] then
			Reference[bed]:Destroy()
			Reference[bed] = nil
		end
	end

	local function watch(container)
		BedPlates:Clean(container.ChildAdded:Connect(function(bed)
			task.spawn(added, bed)
		end))
		BedPlates:Clean(container.ChildRemoved:Connect(removed))
		for _, bed in container:GetChildren() do
			task.spawn(added, bed)
		end
	end

	BedPlates = vape.Categories.Render:CreateModule({
		Name = 'BedPlates',
		Function = function(callback)
			if callback then
				if workspace:FindFirstChild('BedsContainer') then
					watch(workspace.BedsContainer)
				end
				BedPlates:Clean(workspace.ChildAdded:Connect(function(v)
					if v.Name == 'BedsContainer' then
						watch(v)
					end
				end))
				repeat
					for bed, billboard in Reference do
						if bed.Parent and billboard.Adornee and billboard.Adornee.Parent then
							refresh(billboard)
						else
							removed(bed)
						end
					end
					task.wait(1)
				until not BedPlates.Enabled
			else
				for bed in Reference do
					removed(bed)
				end
			end
		end,
		Tooltip = 'Shows which blocks surround each bed'
	})
	Reach = BedPlates:CreateSlider({
		Name = 'Layers',
		Min = 1,
		Max = 5,
		Default = 3,
		Tooltip = 'How many blocks out from the bed to count'
	})
	Counter = BedPlates:CreateToggle({
		Name = 'Block count',
		Default = true,
		Function = function()
			for _, billboard in Reference do
				billboard.Frame:SetAttribute('Shown', nil)
			end
		end
	})
	Background = BedPlates:CreateGroup({
		Name = 'Background',
		Function = function(callback)
			for _, billboard in Reference do
				billboard.Frame.BackgroundTransparency = 1 - (callback and Color.Opacity or 0)
			end
		end,
		Default = true
	})
	Color = Background:CreateColorSlider({
		Name = 'Background Color',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			for _, billboard in Reference do
				billboard.Frame.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
				billboard.Frame.BackgroundTransparency = 1 - (Background.Enabled and opacity or 0)
			end
		end,
		Darker = true
	})
end)

run(function()
	local CapeChanger
	local Cape
	local before

	local function set(name)
		local value = lplr:FindFirstChild('Cape')
		if value and (name == '' or bedfight.CapesData[name]) then
			value.Value = name
		end
	end

	CapeChanger = vape.Categories.Render:CreateModule({
		Name = 'CapeChanger',
		Function = function(callback)
			local value = lplr:FindFirstChild('Cape')
			if callback then
				before = before or (value and value.Value) or ''
				set(Cape.Value)
			elseif before then
				set(before)
				before = nil
			end
		end,
		Tooltip = 'Wears any cape on your screen, only you can see it'
	})
	local list = {}
	for name in bedfight.CapesData do
		if type(name) == 'string' and bedfight.Capes:FindFirstChild(name) then
			table.insert(list, name)
		end
	end
	table.sort(list)
	Cape = CapeChanger:CreateDropdown({
		Name = 'Cape',
		List = list,
		Function = function(val)
			if CapeChanger.Enabled then
				set(val)
			end
		end
	})
end)

run(function()
	local FirstPerson
	local Body

	FirstPerson = vape.Categories.Render:CreateModule({
		Name = 'FirstPerson',
		Function = function(callback)
			local flag = bedfight.PlayerConfig.InFirstPerson
			if callback then
				flag.Value = true
				FirstPerson:Clean(flag.Changed:Connect(function(val)
					if not val then
						task.defer(function()
							if FirstPerson.Enabled then
								flag.Value = true
							end
						end)
					end
				end))
				FirstPerson:Clean(runService.RenderStepped:Connect(function()
					if Body.Enabled and lplr.Character then
						for _, v in lplr.Character:GetChildren() do
							if v:IsA('BasePart') and v.Name ~= 'HumanoidRootPart' and v.Name ~= 'Hitbox' then
								v.LocalTransparencyModifier = 0
							end
						end
					end
				end))
			else
				local root = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
				flag.Value = root ~= nil and root.LocalTransparencyModifier > 0.9
			end
		end,
		Tooltip = 'Keeps your arms and held item on screen at any zoom'
	})
	Body = FirstPerson:CreateToggle({
		Name = 'Show body',
		Tooltip = 'Keeps your own character visible while zoomed all the way in'
	})
end)

run(function()
	local ItemESP
	local MaxDistance
	local ShowAmount
	local ShowDistance
	local Resources
	local Reference = {}
	local colors = {
		Emerald = Color3.fromRGB(50, 220, 80),
		Diamond = Color3.fromRGB(60, 200, 220),
		Iron = Color3.new(1, 1, 1)
	}
	local folder = Instance.new('Folder')
	folder.Parent = vape.gui
	vape:Clean(folder)

	local function itemName(drop)
		return drop:GetAttribute('Name') or drop.Name:match('^(.-)_%d+$') or drop.Name
	end

	local function added(drop)
		if Reference[drop] or not drop:IsA('Model') or not ItemESP.Enabled then return end
		local part = drop:FindFirstChild('Hitbox') or drop:FindFirstChildWhichIsA('BasePart')
		if not part then return end
		local name = itemName(drop)
		if Resources.Enabled and not colors[name] then return end
		local billboard = Instance.new('BillboardGui')
		billboard.Adornee = part
		billboard.AlwaysOnTop = true
		billboard.Size = UDim2.fromOffset(170, 16)
		billboard.StudsOffset = Vector3.new(0, 2.5, 0)
		billboard.Parent = folder
		local label = Instance.new('TextLabel')
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextSize = 12
		label.TextColor3 = colors[name] or Color3.fromRGB(255, 220, 120)
		label.TextStrokeTransparency = 0.4
		label.Parent = billboard
		Reference[drop] = {Billboard = billboard, Label = label, Part = part, Name = name}
	end

	local function removed(drop)
		local ref = Reference[drop]
		if ref then
			Reference[drop] = nil
			ref.Billboard:Destroy()
		end
	end

	ItemESP = vape.Categories.Render:CreateModule({
		Name = 'ItemESP',
		Function = function(callback)
			if callback then
				local container = workspace:FindFirstChild('DroppedItemsContainer')
				if not container then
					notif('ItemESP', 'This server has no dropped item folder yet.', 5, 'warning')
					return
				end
				ItemESP:Clean(container.ChildAdded:Connect(function(drop)
					task.defer(added, drop)
				end))
				ItemESP:Clean(container.ChildRemoved:Connect(removed))
				for _, drop in container:GetChildren() do
					added(drop)
				end

				repeat
					local origin = entitylib.isAlive and entitylib.character.RootPart.Position or gameCamera.CFrame.Position
					for drop, ref in Reference do
						local dist = (ref.Part.Position - origin).Magnitude
						ref.Billboard.Enabled = dist <= MaxDistance.Value
						if ref.Billboard.Enabled then
							local text = ref.Name
							local amount = drop:GetAttribute('Amount')
							if ShowAmount.Enabled and type(amount) == 'number' and amount > 1 then
								text ..= ' x'..amount
							end
							if ShowDistance.Enabled then
								text ..= string.format(' [%d]', dist)
							end
							ref.Label.Text = text
						end
					end
					task.wait(0.2)
				until not ItemESP.Enabled
			else
				for drop in table.clone(Reference) do
					removed(drop)
				end
			end
		end,
		Tooltip = 'Shows dropped items and their count through walls'
	})
	Resources = ItemESP:CreateToggle({
		Name = 'Resources only',
		Function = function()
			if ItemESP.Enabled then
				ItemESP:Toggle()
				ItemESP:Toggle()
			end
		end,
		Tooltip = 'Only iron, diamonds and emeralds'
	})
	MaxDistance = ItemESP:CreateSlider({
		Name = 'Max distance',
		Min = 20,
		Max = 600,
		Default = 150,
		Suffix = 'studs'
	})
	ShowAmount = ItemESP:CreateToggle({
		Name = 'Amount',
		Default = true
	})
	ShowDistance = ItemESP:CreateToggle({
		Name = 'Distance',
		Default = true
	})
end)

run(function()
	local StreamerMode
	local Name
	local FakeName
	local Rank
	local RankName
	local Board
	local BoardRank
	local BoardScore
	local changed = {}

	local function rankImage()
		for _, v in bedfight.RanksData.Ranks do
			if v.Name == RankName.Value then
				return v.Image
			end
		end
	end

	local function ownTag()
		local gui = lplr.PlayerGui:FindFirstChild('PlayersNameTagGui')
		local head = lplr.Character and lplr.Character:FindFirstChild('Head')
		for _, tag in gui and head and gui:GetChildren() or {} do
			if tag:IsA('BillboardGui') and tag.Adornee == head then
				return tag:FindFirstChild('BottomFrame')
			end
		end
	end

	local function set(obj, prop, value)
		if obj[prop] == value then return end
		changed[obj] = changed[obj] or {}
		if changed[obj][prop] == nil then
			changed[obj][prop] = obj[prop]
		end
		obj[prop] = value
	end

	local function isOwnName(text)
		return text == lplr.Name or text == lplr.DisplayName or text == '@'..lplr.Name
	end

	local function boards()
		local lobby = bedfight.Lobby.Value
		local folder = lobby and lobby:FindFirstChild('Leaderboards')
		local list = {}
		for _, kind in folder and folder:GetChildren() or {} do
			for _, board in kind:GetChildren() do
				local frame = board:FindFirstChild('Bottom') and board.Bottom:FindFirstChild('BottomGui') and board.Bottom.BottomGui:FindFirstChild('Frame')
				if frame then
					table.insert(list, frame)
				end
			end
		end
		return list
	end

	StreamerMode = vape.Categories.Render:CreateModule({
		Name = 'StreamerMode',
		Function = function(callback)
			if callback then
				StreamerMode:Clean(lplr.PlayerGui.DescendantAdded:Connect(function(v)
					if not v:IsA('TextLabel') or not Name.Enabled or v:IsDescendantOf(vape.gui) then return end
					task.defer(function()
						if StreamerMode.Enabled and v.Parent and isOwnName(v.Text) then
							set(v, 'Text', FakeName.Value)
						end
					end)
				end))

				repeat
					local tag = ownTag()
					if tag then
						local label, icon = tag:FindFirstChild('NameLabel'), tag:FindFirstChild('RankIcon')
						if label and Name.Enabled and FakeName.Value ~= '' then
							set(label, 'Text', FakeName.Value)
						end
						local image = icon and Rank.Enabled and rankImage()
						if image then
							set(icon, 'Image', image)
						end
					end
					if Board.Enabled then
						for _, frame in boards() do
							local text, value = frame:FindFirstChild('TextLabel'), frame:FindFirstChild('ValueLabel')
							if text and value then
								set(text, 'Text', '#'..BoardRank.Value..' You:')
								set(value, 'Text', tostring(BoardScore.Value))
							end
						end
					end
					task.wait(0.25)
				until not StreamerMode.Enabled
			else
				for obj, props in changed do
					for prop, value in props do
						pcall(function()
							obj[prop] = value
						end)
					end
				end
				table.clear(changed)
			end
		end,
		Tooltip = 'Hides who you are on your screen'
	})
	Name = StreamerMode:CreateGroup({
		Name = 'Hide name',
		Default = true,
	})
	FakeName = Name:CreateTextBox({
		Name = 'Shown name',
		Default = 'Player',
		Darker = true
	})
	Rank = StreamerMode:CreateGroup({
		Name = 'Change rank icon',
	})
	local ranks = {}
	for _, v in bedfight.RanksData.Ranks do
		table.insert(ranks, v.Name)
	end
	RankName = Rank:CreateDropdown({
		Name = 'Rank',
		List = ranks,
		Darker = true
	})
	Board = StreamerMode:CreateGroup({
		Name = 'Change leaderboard row',
		Function = function(callback)
			if BoardRank then
			end
		end,
		Tooltip = 'Your own row under the lobby leaderboards'
	})
	BoardRank = Board:CreateSlider({
		Name = 'Position',
		Min = 1,
		Max = 100,
		Default = 1,
		Darker = true
	})
	BoardScore = Board:CreateSlider({
		Name = 'Score',
		Min = 0,
		Max = 9999,
		Default = 9999,
		Darker = true
	})
end)

run(function()
	local TNTDetector
	local MaxDistance
	local Color
	local Reference = {}
	local fuses = {
		TNT = 4.3,
		['Mega TNT'] = 5.5,
		['Smoke TNT'] = 1.8,
		Bomb = 3.5
	}
	local folder = Instance.new('Folder')
	folder.Parent = vape.gui
	vape:Clean(folder)

	local function added(obj, kind)
		if Reference[obj] or not TNTDetector.Enabled then return end
		local part = obj:IsA('BasePart') and obj or obj:IsA('Model') and (obj.PrimaryPart or obj:FindFirstChildWhichIsA('BasePart'))
		if not part then return end
		local box = Instance.new('BoxHandleAdornment')
		box.Adornee = part
		box.Size = part.Size + Vector3.new(0.2, 0.2, 0.2)
		box.AlwaysOnTop = true
		box.ZIndex = 0
		box.Transparency = 0.55
		box.Parent = folder
		local billboard = Instance.new('BillboardGui')
		billboard.Adornee = part
		billboard.AlwaysOnTop = true
		billboard.Size = UDim2.fromOffset(170, 18)
		billboard.StudsOffset = Vector3.new(0, 3.5, 0)
		billboard.Parent = folder
		local label = Instance.new('TextLabel')
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextSize = 13
		label.TextStrokeTransparency = 0.4
		label.Parent = billboard
		Reference[obj] = {Box = box, Billboard = billboard, Label = label, Part = part, Kind = kind, Placed = tick()}
	end

	local function removed(obj)
		local ref = Reference[obj]
		if ref then
			Reference[obj] = nil
			ref.Box:Destroy()
			ref.Billboard:Destroy()
		end
	end

	TNTDetector = vape.Categories.Render:CreateModule({
		Name = 'TNTDetector',
		Function = function(callback)
			if callback then
				local container = workspace:FindFirstChild('PlayersBlocksContainer')
				if not container then
					notif('TNTDetector', 'This server has no placed block folder yet.', 5, 'warning')
					return
				end
				local function watch(kind)
					if not fuses[kind.Name] then return end
					TNTDetector:Clean(kind.ChildAdded:Connect(function(obj)
						added(obj, kind.Name)
					end))
					TNTDetector:Clean(kind.ChildRemoved:Connect(removed))
					for _, obj in kind:GetChildren() do
						added(obj, kind.Name)
					end
				end
				TNTDetector:Clean(container.ChildAdded:Connect(watch))
				for _, kind in container:GetChildren() do
					watch(kind)
				end

				repeat
					local origin = entitylib.isAlive and entitylib.character.RootPart.Position or gameCamera.CFrame.Position
					local color = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
					for obj, ref in table.clone(Reference) do
						if not obj.Parent then
							removed(obj)
							continue
						end
						local dist = (ref.Part.Position - origin).Magnitude
						local left = math.max(fuses[ref.Kind] - (tick() - ref.Placed), 0)
						local shown = dist <= MaxDistance.Value
						ref.Box.Visible = shown
						ref.Box.Color3 = color
						ref.Billboard.Enabled = shown
						ref.Label.TextColor3 = Color3.fromHSV(math.clamp(left / fuses[ref.Kind], 0, 1) / 3, 0.9, 1)
						ref.Label.Text = string.format('%s %.1fs [%d]', ref.Kind, left, dist)
					end
					task.wait(0.05)
				until not TNTDetector.Enabled
			else
				for obj in table.clone(Reference) do
					removed(obj)
				end
			end
		end,
		Tooltip = 'Marks placed TNT and bombs with the time left until they go off'
	})
	Color = TNTDetector:CreateColorSlider({
		Name = 'Color',
		DefaultValue = 0
	})
	MaxDistance = TNTDetector:CreateSlider({
		Name = 'Max distance',
		Min = 20,
		Max = 400,
		Default = 200,
		Suffix = 'studs'
	})
end)

run(function()
	local AutoQueue
	local Join
	local Hop
	local Ranked
	local RankedDelay
	local TRIES, RETRY = 3, 5

	AutoQueue = vape.Categories.Utility:CreateModule({
		Name = 'AutoQueue',
		Function = function(callback)
			if callback then
				local sent = 0
				local endedAt, tries, queued
				AutoQueue:Clean(remotes.Queue.OnClientEvent:Connect(function(state)
					if state == true or state == 'Found' then
						queued = true
					end
				end))
				repeat
					local status, timer = bedfight.GameInfo:FindFirstChild('Status'), bedfight.GameInfo:FindFirstChild('Timer')
					local mode = bedfight.GameInfo:FindFirstChild('GameMode')
					if Ranked.Enabled and status and status.Value == 'Ended' and mode and tostring(mode.Value):find('Ranked', 1, true) then
						if not endedAt then
							endedAt, tries, queued = tick(), 0, false
						end
						if not queued and tries < TRIES and tick() - endedAt >= RankedDelay.Value + tries * RETRY then
							tries += 1
							fireRemote('Queue', 'Queue Again')
						end
					else
						endedAt = nil
					end
					if not inMatch() and status and timer and status.Value == 'Started' and tick() - sent > 8 then
						if timer.Value <= 180 then
							if Join.Enabled and lplr:GetAttribute('CanJoinGame') then
								sent = tick()
								fireRemote('Join')
							end
						elseif Hop.Enabled then
							sent = tick()
							fireRemote('QueueToOpenServer')
						end
					end
					task.wait(1)
				until not AutoQueue.Enabled
			end
		end,
		Tooltip = 'Queues for the next match from the lobby or while spectating'
	})
	Join = AutoQueue:CreateToggle({
		Name = 'Join running match',
		Default = true,
		Tooltip = 'Joins a running match if it has only just started'
	})
	Hop = AutoQueue:CreateToggle({
		Name = 'Find open server',
		Default = true,
		Tooltip = 'Finds a server with an open match when this one closes'
	})
	Ranked = AutoQueue:CreateGroup({
		Name = 'Play again after ranked',
		Default = true,
		Tooltip = 'Plays again after a ranked match'
	})
	RankedDelay = Ranked:CreateSlider({
		Name = 'Play again delay',
		Min = 0,
		Max = 15,
		Default = 1,
		Suffix = 's',
		Tooltip = 'How long to wait after the match'
	})
end)

run(function()
	local StaffDetector
	local Mode
	local Profile
	local Users
	local GROUP, STAFF_RANK = 35136865, 200
	local uninjecting = false
	local checked = setmetatable({}, {__mode = 'k'})

	local function rankOf(plr)
		for _ = 1, 3 do
			local ok, rank = pcall(plr.GetRankInGroup, plr, GROUP)
			if ok then return rank end
			task.wait(1)
		end
		return 0
	end

	local function detected(plr, reason)
		notif('StaffDetector', 'Staff Detected ('..reason..'): '..plr.Name, 60, 'alert')
		if Mode.Value == 'Uninject' then
			if uninjecting then return end
			uninjecting = true
			task.spawn(function()
				vape:Uninject()
			end)
			game:GetService('StarterGui'):SetCore('SendNotification', {
				Title = 'StaffDetector',
				Text = 'Staff Detected\n'..plr.Name,
				Duration = 60
			})
		elseif Mode.Value == 'Leave' then
			task.wait(1)
			lplr:Kick('StaffDetector: '..plr.Name..' joined')
		elseif Mode.Value == 'Profile' then
			if vape.Profile ~= Profile.Value then
				vape.Save = function() end
				vape:Load(true, Profile.Value)
			end
		elseif Mode.Value == 'AutoConfig' then
			vape.Save = function() end
			for _, v in vape.Modules do
				if v.Enabled and v ~= StaffDetector then
					v:Toggle()
				end
			end
			for _, v in vape.Kits.Modules do
				if v.Enabled then
					v:Toggle()
				end
			end
		end
	end

	local function check(plr)
		if plr == lplr or checked[plr] then return end
		checked[plr] = true
		if not vape.Loaded then
			repeat
				task.wait()
			until vape.Loaded or vape.Loaded == nil
		end
		if not vape.Loaded or uninjecting then return end
		local listed = table.find(Users.ListEnabled, tostring(plr.UserId))
		local staff = listed or rankOf(plr) >= STAFF_RANK
		if staff and StaffDetector.Enabled and not uninjecting then
			detected(plr, listed and 'blacklisted_user' or 'staff_role')
		end
	end

	StaffDetector = vape.Categories.Utility:CreateModule({
		Name = 'StaffDetector',
		Function = function(callback)
			if callback then
				table.clear(checked)
				StaffDetector:Clean(playersService.PlayerAdded:Connect(check))
				for _, plr in playersService:GetPlayers() do
					task.spawn(check, plr)
				end
			end
		end,
		Tooltip = 'Detects staff in your server'
	})
	Mode = StaffDetector:CreateDropdown({
		Name = 'Mode',
		List = {'Uninject', 'Leave', 'Profile', 'AutoConfig', 'Notify'},
		Function = function(val)
			if Profile and Profile.Object then
				Profile.Object.Visible = val == 'Profile'
			end
		end
	})
	Profile = StaffDetector:CreateTextBox({
		Name = 'Profile',
		Default = 'default',
		Darker = true,
		Visible = false
	})
	Users = StaffDetector:CreateTextList({
		Name = 'Users',
		Placeholder = 'player (userid)'
	})
end)

run(function()
	local AutoWin
	local Health
	local Recover
	local Engage
	local Carry
	local Gear
	local Beds
	local Helpers
	local Override
	local Status
	local Requeue
	local Awake
	local uipallet = vape.Libraries.uipallet
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	local filtered = {}
	local st
	local owned = {}
	local panel, label, shown = nil, nil, ''

	local MAX_DROP = 12
	local SHOP_RANGE = 8
	local WALK_RANGE = 14
	local BRIDGE = {'Wool$', '^Wood Plank$', '^Stone Brick$', '^Blastproof Ceramic$', '^Obsidian$'}
	local KEYS = {Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space}
	local PAUSE = {'Speed', 'Fly', 'InfiniteFly', 'LongJump', 'TPGlide'}
	local paused = {}

	local function aim()
		local players = workspace:FindFirstChild('PlayersContainer')
		local fake = workspace:FindFirstChild('FakeBlocksContainer')
		local drops = workspace:FindFirstChild('DroppedItemsContainer')
		local character = lplr.Character
		if filtered[1] ~= players or filtered[2] ~= fake or filtered[3] ~= drops or filtered[4] ~= character then
			filtered = {players, fake, drops, character}
			local list = {gameCamera}
			for i = 1, 4 do
				if filtered[i] then
					table.insert(list, filtered[i])
				end
			end
			rayCheck.FilterDescendantsInstances = list
		end
	end

	local function below(position, depth)
		for _ = 1, 4 do
			if depth <= 0 then return nil end
			local hit = workspace:Raycast(position, Vector3.new(0, -depth, 0), rayCheck)
			if not hit then return nil end
			if hit.Instance.Transparency < 1 then return hit end
			depth -= position.Y - hit.Position.Y + 0.1
			position = hit.Position - Vector3.new(0, 0.1, 0)
		end
		return nil
	end

	local function flat(vec)
		return Vector3.new(vec.X, 0, vec.Z)
	end

	local function feetY()
		return entitylib.character.RootPart.Position.Y - entitylib.character.HipHeight
	end

	local function groundAt(point)
		local top = feetY()
		local hit = below(Vector3.new(point.X, top + 3.5, point.Z), 3.5 + MAX_DROP)
		return hit and hit.Position.Y or nil
	end

	local function team()
		return lplr.Team and lplr.Team.Name or nil
	end

	local function bedList()
		local list = {}
		local container = workspace:FindFirstChild('BedsContainer')
		if not container then return list end
		for _, bed in container:GetChildren() do
			local hitbox = bed:FindFirstChild('BedHitbox')
			if hitbox and hitbox:IsA('BasePart') then
				table.insert(list, {Model = bed, Hitbox = hitbox, Team = bed:GetAttribute('Team')})
			end
		end
		return list
	end

	local function ownBed()
		local mine = team()
		for _, bed in bedList() do
			if bed.Team == mine then
				return bed
			end
		end
	end

	local function pivot(obj)
		if obj:IsA('BasePart') then
			return obj.Position
		elseif obj:IsA('Model') then
			return obj:GetPivot().Position
		end
	end

	local function generator()
		local info = bedfight.GameInfo and bedfight.GameInfo:FindFirstChild('MapInfo')
		local value = info and info:FindFirstChild('Generators')
		local folder = value and value.Value and value.Value:FindFirstChild('TeamGenerators')
		local gen = folder and team() and folder:FindFirstChild(team())
		return gen and pivot(gen) or nil
	end

	local function home()
		return generator() or (ownBed() and ownBed().Hitbox.Position) or st.spawn
	end

	local function shopStand()
		local base = home()
		if not base then return nil end
		local best, dist = nil, math.huge
		for _, v in collectionService:GetTagged('ItemShopPrompt') do
			if v:IsA('BasePart') and v:IsDescendantOf(workspace) then
				local mag = (v.Position - base).Magnitude
				if mag < dist then
					best, dist = v, mag
				end
			end
		end
		return dist < 120 and best or nil
	end

	local function shopNear(point)
		local best, dist = nil, math.huge
		for _, v in collectionService:GetTagged('ItemShopPrompt') do
			if v:IsA('BasePart') and v:IsDescendantOf(workspace) then
				local mag = (v.Position - point).Magnitude
				if mag < dist then
					best, dist = v, mag
				end
			end
		end
		return best, dist
	end

	local function food()
		for name, amount in store.inventory do
			local data = bedfight.ItemsData and bedfight.ItemsData[name]
			if amount > 0 and type(data) == 'table' and data.Class == 'Food' then
				return name
			end
		end
	end

	local function count(pattern)
		local total = 0
		for name, amount in store.inventory do
			if name:find(pattern) then
				total += amount
			end
		end
		return total
	end

	local function blockCount()
		local total = 0
		for _, pattern in BRIDGE do
			if pattern ~= '^Obsidian$' then
				total += count(pattern)
			end
		end
		return total
	end

	local function jump(now)
		local hum = entitylib.character.Humanoid
		if hum.FloorMaterial ~= Enum.Material.Air and now - st.jumpedAt > 0.45 then
			st.jumpedAt = now
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end

	local function overridden()
		if not Override.Enabled or inputService:GetFocusedTextBox() then return false end
		for _, key in KEYS do
			if inputService:IsKeyDown(key) then
				return true
			end
		end
		return false
	end

	local function setStatus(goal, action)
		st.goal, st.action = goal, action
	end

	local function helper(name, on)
		local module = vape.Modules[name]
		if not module then return end
		if on and not module.Enabled then
			module:Toggle()
			owned[name] = true
		elseif not on and owned[name] then
			owned[name] = nil
			if module.Enabled then
				module:Toggle()
			end
		end
	end

	local function pauseMovement(on)
		if on then
			for _, name in PAUSE do
				local module = vape.Modules[name]
				if module and module.Enabled then
					paused[name] = true
					module:Toggle()
				end
			end
		else
			for name in paused do
				local module = vape.Modules[name]
				if module and not module.Enabled then
					module:Toggle()
				end
			end
			table.clear(paused)
		end
	end

	local function warnOptions()
		local list = {}
		local function check(module, option, want)
			local mod = vape.Modules[module]
			local opt = mod and mod.Options and mod.Options[option]
			if opt and opt.Enabled ~= want then
				table.insert(list, module..' '..option..(want and ' is off' or ' is on'))
			end
		end
		check('Killaura', 'Require mouse down', false)
		check('Killaura', 'AFK check', false)
		check('Killaura', 'Limit to items', false)
		if Beds.Enabled then
			check('Breaker', 'Break Bed', true)
			check('Breaker', 'Limit to items', false)
		end
		if #list > 0 then
			notif('AutoWin', table.concat(list, ', ')..'. AutoWin needs those to fight and break beds for you.', 10, 'warning')
		end
	end

	local function walkClear(from, to)
		local gap = flat(to - from)
		local length = gap.Magnitude
		if math.abs(to.Y - from.Y) > 8 then return false end
		if length < 1 then return true end
		local dir = gap.Unit
		local top = from.Y - entitylib.character.HipHeight
		for distance = 2, length, 3 do
			local point = from + dir * distance
			if not below(Vector3.new(point.X, top + 3.5, point.Z), 3.5 + MAX_DROP) then
				return false
			end
		end
		return true
	end

	local function arrived(goal, pos)
		if typeof(st.goalKey) == 'Instance' and (goal - pos).Magnitude <= st.stopAt + 2 then return true end
		return flat(goal - pos).Magnitude <= st.stopAt and math.abs(goal.Y - pos.Y) < 8
	end

	local function drive()
		if not (st and entitylib.isAlive) then return end
		local now = tick()
		if overridden() then
			st.manualAt = now
			store.glide.Stop()
			return
		end
		if now - st.manualAt < 0.5 then return end
		if store.glide.Active() then
			lplr:Move(Vector3.zero, false)
			return
		end
		if not st.target then return end
		aim()
		local root = entitylib.character.RootPart
		local hum = entitylib.character.Humanoid
		local pos = root.Position
		local goal = st.target
		local move = Vector3.zero

		if hum.FloorMaterial == Enum.Material.Air and root.AssemblyLinearVelocity.Y < -25 and not below(pos, 40) then
			if store.catchBlock('AutoWin', 0.05) then
				st.placedAt = now
			end
			lplr:Move(Vector3.zero, false)
			return
		end

		if st.walk and not arrived(goal, pos) then
			local dir = flat(goal - pos)
			if dir.Magnitude > 0.1 then
				dir = dir.Unit
				if groundAt(pos + dir * 2.5) then
					move = dir
					local wall = workspace:Raycast(Vector3.new(pos.X, feetY() + 1.2, pos.Z), dir * 2.5, rayCheck)
					if wall and wall.Instance.Transparency < 1 then
						jump(now)
					end
				end
			end
		end
		lplr:Move(move, false)
	end

	local function healthPct()
		local hum = entitylib.character.Humanoid
		return hum.Health / math.max(hum.MaxHealth, 1) * 100
	end

	local function shop(stand, now)
		if now - st.boughtAt < 0.4 then return end
		local gui = lplr.PlayerGui:FindFirstChild('ItemShopGui')
		local module = gui and gui:FindFirstChild('ItemShopHandler')
		if not module then return end
		local ok, handler = pcall(require, module)
		if not ok then return end
		local kit = lplr:FindFirstChild('Kit')
		local okl, list = pcall(bedfight.ItemShopData.GetItemShop, false, kit and kit.Value or '')
		if not okl or type(list) ~= 'table' then return end
		local function try(category, data)
			local okr, result = pcall(handler.GetBuyResult, data.Name, data)
			if okr and result == 'Buy' then
				st.boughtAt = now
				fireRemote('PurchaseItemShopItem', stand, category, data.Name)
				return true
			end
		end
		local have = blockCount()
		local want = st.needBlocks and (st.stockTarget or 1) + Carry.Value or 0
		if have < want and (have ~= st.woolCount or now - (st.woolAt or 0) > 1.5) then
			for _, entry in list do
				if entry.Category == 'Blocks' then
					for _, data in entry.List do
						if data.Name == 'Wool' and try(entry.Category, data) then
							st.woolAt, st.woolCount = now, have
							return
						end
					end
				end
			end
		end
		if not Gear.Enabled then return end
		for _, entry in list do
			if entry.Category == 'Swords' or entry.Category == 'Armor' then
				for i = #entry.List, 1, -1 do
					local data = entry.List[i]
					if data.Max == 1 then
						local okr, result = pcall(handler.GetBuyResult, data.Name, data)
						if okr and result == 'Max' then break end
						if okr and result == 'Buy' and try(entry.Category, data) then return end
					end
				end
			end
		end
	end

	local function gearWanted()
		local gui = lplr.PlayerGui:FindFirstChild('ItemShopGui')
		local module = gui and gui:FindFirstChild('ItemShopHandler')
		if not module then return false end
		local ok, handler = pcall(require, module)
		if not ok then return false end
		local kit = lplr:FindFirstChild('Kit')
		local okl, list = pcall(bedfight.ItemShopData.GetItemShop, false, kit and kit.Value or '')
		if not okl or type(list) ~= 'table' then return false end
		for _, entry in list do
			if entry.Category == 'Swords' or entry.Category == 'Armor' then
				for i = #entry.List, 1, -1 do
					local data = entry.List[i]
					if data.Max == 1 then
						local okr, result = pcall(handler.GetBuyResult, data.Name, data)
						if okr and result == 'Max' then break end
						if okr and result == 'Buy' then return true end
					end
				end
			end
		end
		return false
	end

	local function stonesBetween(a, b)
		local gap = flat(b - a)
		local length = gap.Magnitude
		if length < 1 then return 0 end
		local dir = gap.Unit
		local top = math.max(a.Y, b.Y) + 40
		local stones, run = 0, 0
		for distance = 0, length, 6 do
			local point = a + dir * distance
			if below(Vector3.new(point.X, top, point.Z), 140) then
				if run > 0 then
					stones += math.max(math.ceil((run + 6) / 90) - 1, 0)
					run = 0
				end
			else
				run += 6
			end
		end
		return stones
	end

	local function think(now)
		if Helpers.Enabled and now - (st.helperAt or 0) > 3 then
			st.helperAt = now
			helper('Killaura', true)
			helper('AntiVoid', true)
			helper('AntiHit', true)
			helper('AntiSuffocate', true)
			if Beds.Enabled then
				helper('Breaker', true)
			end
		end
		local hopping = store.glide.Active()
		local pos = hopping and realRoot().Position or entitylib.character.RootPart.Position
		local hp = healthPct()
		if hp < Health.Value then
			st.retreating = true
		elseif st.retreating and hp >= math.max(Recover.Value, Health.Value + 10) then
			st.retreating = false
		end

		local target, goal, stopAt, key, live = nil, nil, 2, nil, false
		local enemy = store.targets({Origin = pos, Range = Engage.Value, Players = true})[1]
		local blocks = blockCount()
		local base = home()
		local stand = base and shopStand()
		local atHome = base and flat(base - pos).Magnitude < 45
		local nearby, nearDist = shopNear(pos)
		if nearby and nearDist <= SHOP_RANGE then
			shop(nearby, now)
		end
		local buyAt = now >= (st.noShop or 0) and (nearby and nearDist < 60 and nearby or stand) or nil

		if st.needBlocks then
			if blocks >= (st.stockTarget or 1) + Carry.Value then
				st.needBlocks, st.stockTarget = false, nil
			end
		elseif hopping and store.glide.Action() == 'Out of blocks' then
			st.needBlocks, st.stockTarget = true, nil
		end
		local enemyPct = enemy and enemy.Health / math.max(enemy.MaxHealth or 100, 1) * 100 or 100
		local finish = enemy and enemyPct <= 25 and (enemy.RootPart.Position - pos).Magnitude < 8
		local crowd = #store.targets({Origin = pos, Range = 26, Players = true, Limit = 4})
		local danger = crowd >= 3 and hp < 85
		local worth = enemy and (hp >= math.min(Health.Value + 30, 90) or enemyPct < hp) and (crowd <= 2 or hp >= 85)
		if Gear.Enabled and now - (st.gearAt or 0) > 2 then
			st.gearAt = now
			st.gearWant = gearWanted()
		end
		if hp < 75 and now - (st.ateAt or 0) > 3 and not (enemy and (enemy.RootPart.Position - pos).Magnitude < 12) then
			local snack = food()
			if snack then
				st.ateAt = now
				st.placedAt = now + 1.6
				equipServer(snack, 'AutoWin')
				fireRemote('Eat', true, snack)
			end
		end

		if st.retreating and base and not finish then
			target, goal, key = base, 'Retreating home', 'home'
		elseif danger and base and not finish then
			target, goal, key = base, 'Avoiding a crowd', 'home'
		elseif enemy and math.abs(enemy.RootPart.Position.Y - pos.Y) < 12 and (worth or finish) then
			target, goal, stopAt, key, live = enemy.RootPart.Position, 'Fighting '..enemy.Player.Name, 2.5, 'fight', true
		elseif base and st.needBlocks then
			local iron = count('^Iron$')
			if not st.stockTarget and buyAt then
				local from = buyAt.Position
				local to = st.destination or (st.target and st.target ~= buyAt.Position and st.target) or from
				st.stockTarget = math.max(stonesBetween(from, to), 1)
			end
			local need = math.ceil(math.max((st.stockTarget or 1) + Carry.Value - blocks, 0) / 8) * 4
			local waited = st.goalKey == 'gen' and now - st.since > 12
			if buyAt and iron >= 4 and (iron >= need or waited or st.goalKey == 'shop') then
				target, goal, stopAt, key = buyAt.Position, 'Buying blocks', SHOP_RANGE - 2, 'shop'
			else
				target, goal, stopAt, key = generator() or base, 'Collecting iron', 1.5, 'gen'
			end
		elseif base and Gear.Enabled and st.gearWant and not enemy and hp >= 60 and buyAt and (atHome or (nearDist and nearDist < 60)) then
			target, goal, stopAt, key = buyAt.Position, 'Upgrading gear', SHOP_RANGE - 2, 'shop'
		else
			local bed, best = nil, math.huge
			if Beds.Enabled then
				local mine = team()
				local current
				for _, v in bedList() do
					if v.Team ~= mine and not (st.failed[v.Model] and st.failed[v.Model] > now) then
						local mag = (v.Hitbox.Position - pos).Magnitude
						if v.Model == st.bed then
							current = v
						end
						if mag < best then
							bed, best = v, mag
						end
					end
				end
				if current and bed ~= current and best > (current.Hitbox.Position - pos).Magnitude * 0.6 then
					bed = current
				end
				st.bed = bed and bed.Model or nil
			end
			if bed then
				local spot = bed.Hitbox.Position
				target, goal, stopAt, key = spot, 'Breaking the '..tostring(bed.Team)..' bed', 12, bed.Model
			else
				local hunt = store.targets({Origin = pos, Range = 2000, Players = true})[1]
				if hunt then
					target, goal, stopAt, key, live = hunt.RootPart.Position, 'Hunting '..hunt.Player.Name, 2.5, 'hunt', true
				elseif base then
					target, goal, stopAt, key = generator() or base, 'Waiting at base', 2, 'idle'
				end
			end
		end

		if target and (key == 'fight' or key == 'hunt' or typeof(key) == 'Instance') then
			st.destination = target
		end
		if key ~= st.goalKey then
			st.goalKey, st.since = key, now
			st.progress, st.progressAt, st.stuck = math.huge, now, 0
		end
		st.target, st.stopAt, st.goal = target, stopAt, goal
		if not target then
			st.walk = false
			store.glide.Stop()
			return
		end

		local distance = (target - pos).Magnitude
		local there = arrived(target, pos)
		local reach = live and math.max(Engage.Value + 6, WALK_RANGE) or WALK_RANGE
		local clear = now >= (st.hopUntil or 0) and flat(target - pos).Magnitude <= reach and walkClear(pos, target)
		local near = clear and reach or stopAt
		st.walk = clear and not hopping

		if hopping then
			store.glide.Goal(target, near, live)
			if store.glide.Settled() then
				store.glide.Stop()
			end
			st.action = store.glide.Action() or 'Hopping'
		elseif not there and not clear and now - st.manualAt >= 0.5 and entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
			if store.glide.Start(target, near, live) then
				st.action = 'Resting'
			else
				st.action = 'Waiting for your hitbox'
			end
		elseif there then
			st.action = key == 'fight' and 'Fighting' or typeof(key) == 'Instance' and 'Mining' or key == 'shop' and 'Shopping' or 'Waiting'
		else
			st.action = live and 'Chasing' or 'Walking'
		end

		if there then
			st.progress, st.progressAt = distance, now
			return
		end
		if distance < st.progress - 2 then
			st.progress, st.progressAt, st.stuck = distance, now, 0
		elseif now - st.progressAt > 6 then
			st.progress, st.progressAt = distance, now
			st.stuck += 1
			if not hopping then
				st.hopUntil = now + 5
			end
			if st.stuck >= 2 and key == 'shop' then
				st.noShop = now + 45
			end
			if st.stuck >= 2 and typeof(key) == 'Instance' then
				st.failed[key] = now + 20
			end
		end
	end

	local function closeStatus()
		if panel then
			panel:Destroy()
		end
		panel, label, shown = nil, nil, ''
	end

	local function openStatus()
		closeStatus()
		panel = Instance.new('Frame')
		panel.Name = 'AutoWinStatus'
		panel.Size = UDim2.fromOffset(260, 70)
		panel.Position = UDim2.new(0.5, -130, 0, 46)
		panel.BackgroundColor3 = uipallet.Main
		panel.BackgroundTransparency = 0.15
		panel.BorderSizePixel = 0
		panel.Parent = vape.gui
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 5)
		corner.Parent = panel
		label = Instance.new('TextLabel')
		label.Size = UDim2.new(1, -16, 1, -12)
		label.Position = UDim2.fromOffset(8, 6)
		label.BackgroundTransparency = 1
		label.Text = 'AutoWin is starting'
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextColor3 = uipallet.Text
		label.TextSize = 13
		label.FontFace = uipallet.Font
		label.Parent = panel
	end

	local function updateStatus()
		if not label then return end
		local lines = {
			'Goal: '..tostring(st.goal or 'nothing to do'),
			'Doing: '..tostring(st.action or 'thinking')..'   blocks '..blockCount(),
			(entitylib.isAlive and 'Health: '..math.floor(healthPct())..'%'..(st.retreating and '   retreating' or '') or 'Dead')
		}
		local text = table.concat(lines, '\n')
		if text ~= shown then
			shown = text
			label.Text = text
		end
	end

	AutoWin = vape.Categories.Utility:CreateModule({
		Name = 'AutoWin',
		Function = function(callback)
			if callback then
				st = {
					failed = {}, manualAt = 0, jumpedAt = 0, placedAt = 0, boughtAt = 0,
					progress = math.huge, progressAt = 0, stuck = 0, stopAt = 2
				}
				if Helpers.Enabled then
					helper('Killaura', true)
					helper('AntiVoid', true)
					helper('AntiHit', true)
					helper('AntiSuffocate', true)
					if Beds.Enabled then
						helper('Breaker', true)
					end
				end
				pauseMovement(true)
				if Requeue.Enabled then
					helper('AutoQueue', true)
				end
				if Awake.Enabled then
					helper('Anti-AFK', true)
				end
				warnOptions()
				if Status.Enabled then
					openStatus()
				end
				AutoWin:Clean(entitylib.Events.LocalAdded:Connect(function()
					task.defer(function()
						if st and entitylib.isAlive then
							st.spawn = entitylib.character.RootPart.Position
							st.spawnAt = tick()
						end
					end)
				end))
				if entitylib.isAlive then
					st.spawn = entitylib.character.RootPart.Position
				end
				runService:BindToRenderStep('AetherAutoWin', Enum.RenderPriority.Camera.Value, function()
					local ok, err = pcall(drive)
					if not ok and st and not st.warned then
						st.warned = true
						warn('[NYX] AutoWin: '..tostring(err))
					end
				end)
				AutoWin:Clean(function()
					pcall(function()
						runService:UnbindFromRenderStep('AetherAutoWin')
					end)
				end)

				local lastStatus = 0
				repeat
					local now = tick()
					if entitylib.isAlive and inMatch() then
						aim()
						local ok, err = pcall(think, now)
						if not ok and st and not st.warned then
							st.warned = true
							warn('[NYX] AutoWin: '..tostring(err))
						end
						if now - st.placedAt > 0.6 then
							syncTool('AutoWin')
						end
					else
						st.target, st.goalKey, st.walk = nil, nil, false
						st.spawnAt = now
						store.glide.Stop()
						setStatus(entitylib.isAlive and 'Waiting for a match' or 'Waiting to respawn', nil)
					end
					if now - lastStatus > 0.25 then
						lastStatus = now
						updateStatus()
					end
					task.wait(0.2)
				until not AutoWin.Enabled
			else
				syncTool('AutoWin')
				store.glide.Stop()
				for name in owned do
					helper(name, false)
				end
				pauseMovement(false)
				closeStatus()
				st = nil
			end
		end,
		Tooltip = 'Plays the match for you'
	})
	Health = AutoWin:CreateSlider({
		Name = 'Health',
		Min = 1,
		Max = 100,
		Default = 40,
		Suffix = '%',
		Tooltip = 'Retreats below this health'
	})
	Recover = AutoWin:CreateSlider({
		Name = 'Recover health',
		Min = 1,
		Max = 100,
		Default = 80,
		Suffix = '%',
		Tooltip = 'Health to reach before it stops retreating'
	})
	Engage = AutoWin:CreateSlider({
		Name = 'Engage range',
		Min = 5,
		Max = 60,
		Default = 24,
		Suffix = 'studs',
		Tooltip = 'Enemies this close are fought before anything else'
	})
	Carry = AutoWin:CreateSlider({
		Name = 'Extra blocks',
		Min = 0,
		Max = 20,
		Default = 0,
		Tooltip = 'Blocks to buy on top of the fewest the trip needs'
	})
	Beds = AutoWin:CreateToggle({
		Name = 'Break beds',
		Default = true,
		Tooltip = 'Goes after enemy beds'
	})
	Gear = AutoWin:CreateToggle({
		Name = 'Buy gear',
		Default = true,
		Tooltip = 'Buys the best sword and armour you can afford'
	})
	Helpers = AutoWin:CreateToggle({
		Name = 'Switch on helpers',
		Default = true,
		Tooltip = 'Turns on the modules it needs while it runs'
	})
	Override = AutoWin:CreateToggle({
		Name = 'Manual override',
		Default = true,
		Tooltip = 'Lets you steer with your movement keys'
	})
	Status = AutoWin:CreateToggle({
		Name = 'Show status',
		Default = true,
		Function = function(callback)
			if not AutoWin.Enabled then return end
			if callback then
				openStatus()
			else
				closeStatus()
			end
		end,
		Tooltip = 'Shows what it is doing at the top of the screen'
	})
	Requeue = AutoWin:CreateToggle({
		Name = 'Requeue',
		Default = true,
		Tooltip = 'Queues for the next match when one ends'
	})
	Awake = AutoWin:CreateToggle({
		Name = 'Keep awake',
		Default = true,
		Tooltip = 'Stops you being kicked for being idle while it runs'
	})
end)

run(function()
	local AutoToxic
	local GG, GGDelay
	local TrollTriggers
	local trollCooldown = 0
	local dead = false
	local Toggles, Actions, Lists, Emotes, Delays, said = {}, {}, {}, {}, {}, {}
	local textChatService = cloneref(game:GetService('TextChatService'))

	local function doSend(text, delay)
		if not text or text == '' then return end
		local wait = delay and delay.Value or 0
		local function push()
			if textChatService.ChatVersion == Enum.ChatVersion.TextChatService then
				textChatService.ChatInputBarConfiguration.TargetTextChannel:SendAsync(text)
			else
				replicatedStorage.DefaultChatSystemChatEvents.SayMessageRequest:FireServer(text, 'All')
			end
		end
		if wait > 0 then
			task.delay(wait, function() pcall(push) end)
		else
			pcall(push)
		end
	end

	local function emoteList()
		local list = {'None'}
		local folder = lplr:FindFirstChild('EmoteWheel')
		for _, slot in folder and folder:GetChildren() or {} do
			if slot:IsA('StringValue') and slot.Value ~= '' and not table.find(list, slot.Value) then
				table.insert(list, slot.Value)
			end
		end
		return list
	end
	local function playEmote(name)
		local folder = lplr:FindFirstChild('EmoteWheel')
		for _, slot in folder and folder:GetChildren() or {} do
			if slot:IsA('StringValue') and slot.Value == name then
				bedfight.Signals.PlayEmote:Fire(slot.Name)
				fireRemote('PlayEmote', tonumber(slot.Name) or slot.Name)
				return
			end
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

	local function bedOf(team)
		local container = workspace:FindFirstChild('BedsContainer')
		for _, bed in container and container:GetChildren() or {} do
			if bed:GetAttribute('Team') == team then
				return bed
			end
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

				local folder = replicatedStorage:FindFirstChild('Remotes')
				local killLog = folder and folder:FindFirstChild('KillLog')
				local bedBroken = folder and folder:FindFirstChild('OnBedBroken')
				local winning = folder and folder:FindFirstChild('GameRemotes') and folder.GameRemotes:FindFirstChild('OnWinningTeam')

				if killLog then
					AutoToxic:Clean(killLog.OnClientEvent:Connect(function(first, second)
						if type(first) ~= 'string' or type(second) ~= 'string' then return end
						if second == lplr.Name then
							if not dead and first ~= lplr.Name then
								dead = true
								local killer = playersService:FindFirstChild(first)
								trigger('Death', killer and killer.DisplayName or first, 'my gaming chair subscription expired :( | <obj>')
							end
						elseif first == lplr.Name then
							local killed = playersService:FindFirstChild(second)
							local final = killed and killed.Team and not bedOf(killed.Team.Name)
							local name = killed and killed.DisplayName or second
							if final and Toggles.FinalKill.Enabled then
								trigger('FinalKill', name, 'sit down | <obj>')
							else
								trigger('Kill', name, 'vxp on top | <obj>')
							end
						end
					end))
				end

				if bedBroken then
					AutoToxic:Clean(bedBroken.OnClientEvent:Connect(function()
						trigger('BedDestroyed', '', 'how dare you >:(')
					end))
				end

				local function watchBeds(container)
					AutoToxic:Clean(container.ChildRemoved:Connect(function(bed)
						if not (Toggles.BedBreak.Enabled and entitylib.isAlive and bed:IsA('Model')) then return end
						local team = bed:GetAttribute('Team')
						if not team or (lplr.Team and team == lplr.Team.Name) then return end
						local ok, pivot = pcall(bed.GetPivot, bed)
						if ok and (pivot.Position - entitylib.character.RootPart.Position).Magnitude <= 24 then
							trigger('BedBreak', tostring(team):lower(), 'nice bed lul | <obj>')
						end
					end))
				end
				if workspace:FindFirstChild('BedsContainer') then
					watchBeds(workspace.BedsContainer)
				end
				AutoToxic:Clean(workspace.ChildAdded:Connect(function(v)
					if v.Name == 'BedsContainer' then
						watchBeds(v)
					end
				end))

				if winning then
					AutoToxic:Clean(winning.OnClientEvent:Connect(function(info)
						if GG.Enabled then
							doSend('gg', GGDelay)
						end
						local winner = type(info) == 'table' and tostring(info.WinningTeam)
						if winner and lplr.Team and lplr.Team.Name == winner then
							trigger('Win', nil, 'yall garbage')
						end
					end))
				end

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
	event('FinalKill', 'Final Kill', 'When you kill someone whose bed is gone')
	event('BedBreak', 'Bed Break', 'When you break a bed')
	event('BedDestroyed', 'Bed Destroyed', 'When your own bed is destroyed')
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
end)

run(function()
	local AutoVoidDrop
	local PearlCheck
	local BalloonCheck
	local resources

	local orbRay = RaycastParams.new()
	orbRay.RespectCanCollide = true
	orbRay.FilterType = Enum.RaycastFilterType.Exclude

	local function voidItems()
		if not resources then
			resources = {}
			for name, data in bedfight.ItemsData do
				if type(data) == 'table' and data.Class == 'Resources' and data.CanDrop ~= false then
					table.insert(resources, name)
				end
			end
		end
		return resources
	end

	local function orbLands(shot, floor)
		local root = shot.ProjectileRoot
		local velocity = shot.UpdatedVelocity
		local gravity = shot.ProjectileData and shot.ProjectileData.Gravity
		if not (root and root.Parent and typeof(velocity) == 'Vector3' and typeof(gravity) == 'Vector3') then return false end
		local position = root.Position
		orbRay.FilterDescendantsInstances = {lplr.Character, gameCamera, workspace:FindFirstChild('PlayersContainer'), workspace:FindFirstChild('ProjectilesContainer')}
		local step = 0.05
		for _ = 1, 120 do
			local nextPosition = position + velocity * step
			local result = workspace:Raycast(position, nextPosition - position, orbRay)
			if result then
				return result.Position.Y > floor
			end
			if nextPosition.Y < floor then return false end
			position = nextPosition
			velocity += gravity * step
		end
		return false
	end

	local function orbWillSave(floor)
		local mine = '^'..lplr.UserId..'_'
		for key, shot in bedfight.ProjectilesController.PlayingProjectiles do
			if type(key) == 'string' and key:find(mine) and shot.ProjectileName == 'Teleorb' and orbLands(shot, floor) then
				return true
			end
		end
		return false
	end

	local function floating()
		local amount = lplr:FindFirstChild('BalloonsAmount')
		return (amount and amount.Value or 0) > 0 or (store.inventory.Balloon or 0) > 0 or (store.inventory['Skull Balloon'] or 0) > 0
	end

	AutoVoidDrop = vape.Categories.Utility:CreateModule({
		Name = 'AutoVoidDrop',
		Function = function(callback)
			if callback then
				local dropped = 0
				repeat
					local floor = inMatch() and store.voidFloor() or nil
					if floor and entitylib.isAlive and tick() - dropped > 1 then
						local root = bodyRoot()
						if store.inVoid(root, 0.2) and not workspace:Raycast(root.Position, Vector3.new(0, -500, 0), blockParams()) then
							local saved = (BalloonCheck.Enabled and floating()) or (PearlCheck.Enabled and orbWillSave(floor))
							if not saved then
								for _, name in voidItems() do
									if (store.inventory[name] or 0) > 0 then
										fireRemote('DropItem', name, 'All')
										dropped = tick()
									end
								end
							end
						end
					end
					task.wait(0.1)
				until not AutoVoidDrop.Enabled
			end
		end,
		Tooltip = 'Drops your resources when falling into the void'
	})
	PearlCheck = AutoVoidDrop:CreateToggle({
		Name = 'Pearl check',
		Default = true,
		Tooltip = 'Keeps your items while your thrown orb can save you'
	})
	BalloonCheck = AutoVoidDrop:CreateToggle({
		Name = 'Balloon check',
		Default = true,
		Tooltip = 'Keeps your items while you have a balloon'
	})
end)

run(function()
	local LobbyExploit
	local Notify
	local stash = {}
	local gen = 0

	local function storable(name)
		local data = bedfight.ItemsData and bedfight.ItemsData[name]
		return type(data) == 'table' and data.CanStoreInChest == true
	end

	local function tell(text, kind)
		if Notify.Enabled then
			notif('LobbyExploit', text, 5, kind)
		end
	end

	local function stashAll(chest, team)
		local used = {}
		for _, slot in chest:GetChildren() do
			local index = tonumber(slot.Name)
			if index then used[index] = true end
		end
		local kept, lost = {}, {}
		for name, amount in store.inventory do
			if amount > 0 and amount ~= math.huge then
				if storable(name) then
					local index
					for i = 1, 20 do
						if not used[i] then
							index = i
							break
						end
					end
					if index then
						used[index] = true
						stash[index] = name
						table.insert(kept, name)
						fireRemote('PutItemInChest', name, team, index)
					else
						table.insert(lost, name)
					end
				elseif name ~= 'Wooden Sword' then
					table.insert(lost, name)
				end
			end
		end
		return kept, lost
	end

	local function takeBack(team, chest)
		local left = 0
		for index, name in stash do
			local slot = chest:FindFirstChild(tostring(index))
			if slot and slot:GetAttribute('Name') == name then
				fireRemote('TakeItemFromChest', team, index, name)
				left += 1
			end
		end
		return left
	end

	local function carry(team)
		gen += 1
		local my = gen
		table.clear(stash)
		store.lobbyBusy = true
		local chest = bedfight.TeamChests:FindFirstChild(team) or bedfight.TeamChests:WaitForChild(team, 2)
		if not chest or my ~= gen then
			store.lobbyBusy = nil
			return
		end
		local kept, lost = stashAll(chest, team)
		if #kept == 0 then
			store.lobbyBusy = nil
			if #lost > 0 then tell('Nothing the team chest takes. Lost: '..table.concat(lost, ', '), 'warning') end
			return
		end
		local inventory = lplr:FindFirstChild('Inventory')
		local watch = {}
		for _, name in lost do watch[name] = true end
		local blind = next(watch) == nil
		local stripped = false
		local conn
		if inventory and not blind then
			conn = inventory.ChildRemoved:Connect(function(child)
				if watch[child.Name] then stripped = true end
			end)
		end
		local started = tick()
		repeat
			task.wait(0.05)
		until stripped or tick() - started > (blind and 3 or 8) or my ~= gen or not LobbyExploit.Enabled
		if conn then conn:Disconnect() end
		if my ~= gen then return end
		task.wait(0.4 + math.min(lplr:GetNetworkPing(), 0.6))
		for _ = 1, 3 do
			if takeBack(team, chest) == 0 then break end
			task.wait(1 + math.min(lplr:GetNetworkPing(), 0.6))
		end
		table.clear(stash)
		store.lobbyBusy = nil
		tell('Kept '..table.concat(kept, ', ')..(#lost > 0 and ('. Lost: '..table.concat(lost, ', ')) or ''))
	end

	LobbyExploit = vape.Categories.Utility:CreateModule({
		Name = 'LobbyExploit',
		Tags = {'Experimental'},
		Function = function(callback)
			if callback then
				store.lobbySlots = stash
				local last = lplr.Team and lplr.Team.Name
				LobbyExploit:Clean(lplr:GetPropertyChangedSignal('Team'):Connect(function()
					local team = lplr.Team and lplr.Team.Name
					local from = last
					last = team
					if (from == nil or from == 'Spectators') and team and team ~= 'Spectators' then
						task.spawn(carry, team)
					end
				end))
			else
				gen += 1
				store.lobbyBusy = nil
				if store.lobbySlots == stash then store.lobbySlots = nil end
			end
		end,
		Tooltip = 'Experimental: carries your lobby items into the match through your team chest'
	})
	Notify = LobbyExploit:CreateToggle({
		Name = 'Notify',
		Default = true,
		Tooltip = 'Tells you what was kept and what was lost'
	})
end)

run(function()
	local GhostDetector
	local seen = {}

	GhostDetector = vape.Categories.Utility:CreateModule({
		Name = 'GhostDetector',
		Function = function(callback)
			if callback then
				local function check(plr)
					if plr ~= lplr and plr:GetAttribute('Ghost') == true and not seen[plr] then
						seen[plr] = true
						notif('GhostDetector', plr.Name..' is watching this server as an invisible ghost.', 20, 'alert')
					end
				end
				local function watch(plr)
					GhostDetector:Clean(plr:GetAttributeChangedSignal('Ghost'):Connect(function()
						check(plr)
					end))
					check(plr)
				end
				GhostDetector:Clean(playersService.PlayerAdded:Connect(watch))
				for _, plr in playersService:GetPlayers() do
					watch(plr)
				end
			else
				table.clear(seen)
			end
		end,
		Tooltip = 'Warns you when someone becomes a hidden spectator'
	})
end)

run(function()
	local PearlTP
	local Limit
	local ITEM = 'Teleorb'
	local lastThrow = 0

	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	local function getMouseTarget(mousePosition)
		rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera, workspace:FindFirstChild('PlayersContainer'), workspace:FindFirstChild('ProjectilesContainer')}
		local ray = gameCamera:ViewportPointToRay(mousePosition.X, mousePosition.Y)
		local result = workspace:Raycast(ray.Origin, ray.Direction * 2048, rayCheck)
		return result and result.Position
	end

	local function solve(origin, target, speed, gravity)
		local delta = target - origin
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local distance = flat.Magnitude
		if distance < 0.5 then
			return Vector3.new(0, delta.Y >= 0 and speed or -speed, 0)
		end
		if gravity <= 0 then
			return delta.Unit * speed
		end
		local root = speed ^ 4 - gravity * (gravity * distance * distance + 2 * delta.Y * speed * speed)
		if root < 0 then return nil end
		local angle = math.atan((speed * speed - math.sqrt(root)) / (gravity * distance))
		return flat.Unit * (math.cos(angle) * speed) + Vector3.new(0, math.sin(angle) * speed, 0)
	end

	local function getPathObstacle(origin, velocity, gravity, target)
		local flight = ((target - origin) * Vector3.new(1, 0, 1)).Magnitude / math.max((velocity * Vector3.new(1, 0, 1)).Magnitude, 1)
		local steps = math.clamp(math.ceil(flight / 0.05), 1, 120)
		local previous = origin
		for i = 1, steps do
			local t = flight * i / steps
			local point = origin + velocity * t + Vector3.new(0, -gravity * t * t / 2, 0)
			if (point - target).Magnitude <= 1.5 then break end
			local segment = point - previous
			if segment.Magnitude > 0 then
				local hit = workspace:Raycast(previous, segment, rayCheck)
				if hit and (hit.Position - target).Magnitude > 1.5 then
					return hit
				end
			end
			previous = point
		end
		return nil
	end

	local function throwPearl(target, owner)
		local quiet = owner ~= nil and owner ~= 'PearlTP'
		owner = owner or 'PearlTP'
		local function say(text, time)
			if not quiet then notif('PearlTP', text, time, 'warning') end
		end
		if not entitylib.isAlive then say('Character missing.', 3) return false end
		if (store.inventory[ITEM] or 0) <= 0 then say('No teleorb available.', 3) return false end
		if not quiet and Limit.Enabled and heldName() ~= ITEM then
			notif('PearlTP', 'Hold a teleorb first.', 3, 'warning')
			return false
		end
		local data = bedfight.RangedData[ITEM]
		local meta = data and bedfight.ProjectilesData[data.Projectile or ITEM]
		if not (meta and meta.Speed) then
			say('Teleorb projectile data unavailable.', 3)
			return false
		end
		local ok, abilities = pcall(function()
			return require(replicatedStorage.Modules.AbilitiesManager)
		end)
		if ok and type(abilities) == 'table' and abilities.Enabled == false then
			say('Abilities are switched off right now.', 3)
			return false
		end
		if tick() - lastThrow < (data.Cooldown or 0.2) then return false end

		local speed, gravity = meta.Speed.Max, math.abs(meta.Gravity.Y)
		local root = realRoot()
		local camera = CFrame.lookAt(gameCamera.CFrame.Position, target)
		local origin, velocity
		for _ = 1, 2 do
			origin = root.Position + camera:VectorToWorldSpace(data.Offset)
			velocity = solve(origin, target, speed, gravity)
			if not velocity then
				say('Target is too far away for the teleorb.', 4)
				return false
			end
			camera = CFrame.lookAlong(gameCamera.CFrame.Position, velocity.Unit)
		end

		local obstacle = getPathObstacle(origin, velocity, gravity, target)
		if obstacle and obstacle.Instance then
			say('Obstacle in the way of the teleorb ('..obstacle.Instance.Name..')', 4)
			return false
		end

		local container = workspace:FindFirstChild('ProjectilesContainer')
		if not container then return false end
		local made, id = pcall(function()
			local shot = bedfight.ProjectilesController.new(nil, velocity, meta)
			shot:AddProjectile(meta.Projectile or data.Projectile or ITEM)
			shot.ProjectileRoot.CFrame = CFrame.lookAlong(origin, velocity.Unit)
			shot.UpdatedVelocity = velocity
			shot.Projectile.Parent = container
			return shot:Play()
		end)
		if not (made and id) then return false end

		lastThrow = tick()
		equipServer(ITEM, owner)
		fireRemote('ShootProjectile', id, ITEM, velocity.Unit, velocity, camera)
		task.delay(0.4, syncTool, owner)
		return true
	end
	store.throwTeleorb = throwPearl
	store.teleorbSpeed = function()
		local data = bedfight.RangedData[ITEM]
		local meta = data and bedfight.ProjectilesData[data.Projectile or ITEM]
		return meta and meta.Speed and meta.Speed.Max, meta and meta.Gravity and math.abs(meta.Gravity.Y), data and data.Cooldown
	end

	PearlTP = vape.Categories.Utility:CreateModule({
		Name = 'PearlTP',
		Function = function(callback)
			if not callback then return end
			local target = entitylib.isAlive and getMouseTarget(inputService:GetMouseLocation())
			if not target then
				notif('PearlTP', 'No valid position under the mouse.', 3, 'warning')
				PearlTP:Toggle()
				return
			end
			throwPearl(target)
			PearlTP:Toggle()
		end,
		Tooltip = 'Throws a teleorb to the spot under your cursor'
	})

	Limit = PearlTP:CreateToggle({Name = 'Limit to item', Tooltip = 'Only works while holding the item it uses'})
end)

run(function()
	local AutoPearl
	local FallSpeed
	local Search
	local Cooldown
	local nextThrow = 0
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true
	local DIRECTIONS = {Vector3.xAxis, Vector3.zAxis, -Vector3.xAxis, -Vector3.zAxis, Vector3.new(0.7, 0, 0.7), Vector3.new(-0.7, 0, 0.7), Vector3.new(0.7, 0, -0.7), Vector3.new(-0.7, 0, -0.7)}

	local function filter()
		local list = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
		for _, name in {'ProjectilesContainer', 'FakeBlocksContainer', 'DroppedItemsContainer'} do
			local folder = workspace:FindFirstChild(name)
			if folder then table.insert(list, folder) end
		end
		rayCheck.FilterDescendantsInstances = list
	end

	local function groundNear(origin)
		for step = 3, Search.Value, 3 do
			for _, direction in DIRECTIONS do
				local hit = workspace:Raycast(origin + direction * step + Vector3.new(0, 3, 0), Vector3.new(0, -80, 0), rayCheck)
				if hit and hit.Instance.Transparency < 1 then
					return hit.Position + Vector3.new(0, 0.5, 0)
				end
			end
		end
	end

	AutoPearl = vape.Categories.Utility:CreateModule({
		Name = 'AutoPearl',
		Function = function(callback)
			if callback then
				local lastGround
				repeat
					if entitylib.isAlive and tick() >= nextThrow and not store.flyOn and (store.inventory.Teleorb or 0) > 0 and store.throwTeleorb then
						local root = bodyRoot()
						filter()
						if entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
							lastGround = root.Position
						elseif store.inVoid(root, 0.7) and root.AssemblyLinearVelocity.Y < -FallSpeed.Value then
							local spot = groundNear(root.Position + Vector3.new(0, 30, 0)) or (lastGround and groundNear(lastGround + Vector3.new(0, 5, 0)))
							if spot and store.throwTeleorb(spot, 'AutoPearl') then
								nextThrow = tick() + Cooldown.Value
							end
						end
					end
					task.wait(0.05)
				until not AutoPearl.Enabled
			end
		end,
		Tooltip = 'Throws a teleorb onto nearby ground when falling into the void'
	})
	FallSpeed = AutoPearl:CreateSlider({
		Name = 'Fall speed',
		Min = 10,
		Max = 150,
		Default = 50,
		Suffix = 'studs a second',
		Tooltip = 'How fast you must be falling before it acts'
	})
	Search = AutoPearl:CreateSlider({
		Name = 'Search range',
		Min = 6,
		Max = 90,
		Default = 45,
		Suffix = function(val) return val == 1 and 'stud' or 'studs' end,
		Tooltip = 'How far it looks for ground to land on'
	})
	Cooldown = AutoPearl:CreateSlider({
		Name = 'Cooldown',
		Min = 0.5,
		Max = 10,
		Default = 2,
		Decimal = 10,
		Suffix = 's'
	})
end)

run(function()
	local AutoPearlAggro
	local MaxDistance
	local MinHealth
	local Cooldown
	local nextThrow = 0
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	local function filter()
		local list = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
		for _, name in {'ProjectilesContainer', 'FakeBlocksContainer', 'DroppedItemsContainer'} do
			local folder = workspace:FindFirstChild(name)
			if folder then table.insert(list, folder) end
		end
		rayCheck.FilterDescendantsInstances = list
	end

	local function landing(origin, velocity, gravity, life)
		local previous = origin
		for t = 0.05, life, 0.05 do
			local point = origin + velocity * t + gravity * (t * t / 2)
			local hit = workspace:Raycast(previous, point - previous, rayCheck)
			if hit then
				return hit.Instance.Transparency < 1 and hit.Position or nil
			end
			if point.Y < -500 then return nil end
			previous = point
		end
	end

	local function healthy()
		local hum = entitylib.isAlive and entitylib.character.Humanoid
		return hum and hum.MaxHealth > 0 and hum.Health / hum.MaxHealth * 100 >= MinHealth.Value
	end

	AutoPearlAggro = vape.Categories.Utility:CreateModule({
		Name = 'AutoPearlAggro',
		Function = function(callback)
			if not callback then return end
			local remote = replicatedStorage:FindFirstChild('Remotes')
			remote = remote and remote:FindFirstChild('ReplicateProjectile')
			if not remote then
				notif('AutoPearlAggro', 'The projectile event was not found.', 5, 'warning')
				return
			end
			AutoPearlAggro:Clean(remote.OnClientEvent:Connect(function(userId, _, name, origin, speed, unit)
				if name ~= 'Teleorb' or userId == lplr.UserId or tick() < nextThrow then return end
				if typeof(origin) ~= 'Vector3' or typeof(unit) ~= 'Vector3' or type(speed) ~= 'number' then return end
				if not (canFight() and healthy() and store.throwTeleorb) or (store.inventory.Teleorb or 0) <= 0 then return end
				local shooter = playersService:GetPlayerByUserId(userId)
				if shooter and lplr.Team and shooter.Team == lplr.Team and lplr.Team.Name ~= 'Spectators' then return end
				local data = bedfight.ProjectilesData and bedfight.ProjectilesData.Teleorb
				local gravity = data and typeof(data.Gravity) == 'Vector3' and data.Gravity or Vector3.new(0, -100, 0)
				filter()
				local spot = landing(origin, unit * speed, gravity, math.min(data and data.LifeTime or 10, 10))
				if not spot then return end
				local mine = bodyRoot().Position
				if (spot - mine).Magnitude > MaxDistance.Value or (spot - mine).Magnitude < (origin - mine).Magnitude then return end
				if store.throwTeleorb(spot + Vector3.new(0, 1, 0), 'AutoPearlAggro') then
					nextThrow = tick() + Cooldown.Value
				end
			end))
		end,
		Tooltip = 'Throws your teleorb to where an enemy\'s will land'
	})
	MaxDistance = AutoPearlAggro:CreateSlider({
		Name = 'Max distance',
		Min = 10,
		Max = 200,
		Default = 120,
		Suffix = function(val) return val == 1 and 'stud' or 'studs' end,
		Tooltip = 'How far away an enemy orb can land and still be followed'
	})
	MinHealth = AutoPearlAggro:CreateSlider({
		Name = 'Min health',
		Min = 0,
		Max = 100,
		Default = 30,
		Suffix = '%',
		Tooltip = 'Does not follow below this health'
	})
	Cooldown = AutoPearlAggro:CreateSlider({
		Name = 'Cooldown',
		Min = 0.5,
		Max = 15,
		Default = 3,
		Decimal = 10,
		Suffix = 's'
	})
end)

run(function()
	local KnockbackDelay
	local Delay
	local Chance
	local rand = Random.new()

	local function delayed(velocity)
		if rand:NextNumber(0, 100) > Chance.Value then return velocity, 0 end
		return velocity, Delay.Value / 1000
	end

	KnockbackDelay = vape.Categories.Utility:CreateModule({
		Name = 'KnockbackDelay',
		Function = function(callback)
			if callback then
				if not store.knockbackFilter('KnockbackDelay', delayed) then
					store.knockbackFilter('KnockbackDelay', nil)
					notif('KnockbackDelay', 'Your executor cannot hook the knockback handler.', 6, 'warning')
					KnockbackDelay:Toggle()
				end
			else
				store.knockbackFilter('KnockbackDelay', nil)
			end
		end,
		Tooltip = 'Delays the knockback you take'
	})
	Delay = KnockbackDelay:CreateSlider({
		Name = 'Delay',
		Min = 0,
		Max = 500,
		Default = 150,
		Suffix = 'ms'
	})
	Chance = KnockbackDelay:CreateSlider({
		Name = 'Chance',
		Min = 0,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
end)

run(function()
	local AutoVote
	local Maps
	local Anyway
	local rand = Random.new()

	local function choices()
		local list = {}
		local values = bedfight.GameInfo:FindFirstChild('MapVoteValues')
		for _, entry in values and values:GetChildren() or {} do
			local voter = entry:FindFirstChild('MapVoter')
			local pad = voter and voter.Value
			local vote = pad and pad:FindFirstChild('MapVote')
			local map = vote and vote.Value
			if map and map.Name ~= '' then
				table.insert(list, map)
			end
		end
		return list
	end

	local function pick()
		local list = choices()
		for _, wanted in Maps.ListEnabled do
			wanted = wanted:lower()
			for _, map in list do
				if map.Name:lower():find(wanted, 1, true) then
					return map
				end
			end
		end
		return Anyway.Enabled and list[1] or nil
	end

	AutoVote = vape.Categories.Utility:CreateModule({
		Name = 'AutoVote',
		Function = function(callback)
			if not callback then return end
			local status = bedfight.GameInfo:FindFirstChild('Status')
			if not status then
				notif('AutoVote', 'Map voting was not found.', 5, 'warning')
				return
			end
			local voted = false
			local function check()
				if status.Value ~= 'Voting' then
					voted = false
					return
				end
				if voted then return end
				voted = true
				task.delay(rand:NextNumber(0.6, 1.4), function()
					if not (AutoVote.Enabled and status.Value == 'Voting') then return end
					local map = pick()
					if map then
						fireRemote('VoteMap', map)
					else
						voted = false
					end
				end)
			end
			AutoVote:Clean(status:GetPropertyChangedSignal('Value'):Connect(check))
			check()
		end,
		Tooltip = 'Votes for your map when voting opens'
	})
	Maps = AutoVote:CreateTextList({
		Name = 'Maps',
		Placeholder = 'map name',
		Tooltip = 'Maps in order of preference'
	})
	Anyway = AutoVote:CreateToggle({
		Name = 'Vote anyway',
		Tooltip = 'Votes for the first map on offer when none of yours is'
	})
end)

run(function()
	local CheatDetector
	local SelfTest
	local toggles = {}
	local CheatersFlagged = {}
	local httpService = cloneref(game:GetService('HttpService'))

	local SAMPLE_STEP = 0.05
	local HISTORY_TIME = 3
	local FLAG_SCORE = 70
	local SCORE_DECAY = 1
	local REASON_LIFE = 25
	local REASON_COOLDOWN = 5
	local LIVE_DELAY = 5
	local SPAWN_GRACE = 3
	local TEAM_GRACE = 4
	local HIT_GRACE = 1.5

	local SPEED_LIMIT = 28
	local SPEED_TIME = 1
	local SPEED_SPAN = 0.6
	local MAX_VERTICAL_SPEED = 25
	local FLY_HEIGHT = 9
	local FLY_TIME = 1.6
	local FLY_VERTICAL = 2
	local TELEPORT_DISTANCE = 14
	local DASH_DISTANCE = 30
	local MAX_GAP = 0.6
	local BOUNCE_MIN = 8
	local BOUNCE_FLAT = 6
	local BOUNCE_PAIR = 1.5
	local BOUNCE_WINDOW = 6
	local UNDER_MAP_DROP = 25
	local UNDER_MAP_WINDOW = 2
	local ORB_WINDOW = 12.5
	local ORB_AFTER = 2.5

	local SPEED_KITS = {hacker = true, rhino = true, smasher = true, specter = true, booster = true}
	local FLY_KITS = {booster = true, ninja = true}

	local tips = {
		Speed = 'Flags players moving faster than the game allows',
		Fly = 'Flags players floating in the air',
		AntiDeaths = 'Flags players teleporting, including out of a fall into the void',
		Hitbox = 'Flags players whose hitbox bounces up and down to dodge hits'
	}

	local history = {}
	local meta = {}
	local score = {}
	local flagged = {}
	local airTime = {}
	local speedTime = {}
	local antiTracks = {}
	local bounce = {}
	local orb = {}
	local shots = {}
	local liveSince = 0

	local function resetPlayer(plr)
		history[plr] = nil
		meta[plr] = nil
		score[plr] = nil
		airTime[plr] = nil
		speedTime[plr] = nil
		antiTracks[plr] = nil
		bounce[plr] = nil
		orb[plr.UserId] = nil
	end

	local function resetAll()
		table.clear(history)
		table.clear(meta)
		table.clear(score)
		table.clear(flagged)
		table.clear(airTime)
		table.clear(speedTime)
		table.clear(antiTracks)
		table.clear(bounce)
		table.clear(orb)
		table.clear(shots)
	end

	local function isOn(name)
		local t = toggles[name]
		return t and t.Enabled
	end

	local function whitelisted(plr)
		local ok, targetable = pcall(function()
			return select(2, whitelist:get(plr))
		end)
		return ok and targetable == false
	end

	local function ignored(plr)
		if not plr or not plr.Parent then return true end
		if plr == lplr and not (SelfTest and SelfTest.Enabled) then return true end
		if CheatersFlagged[plr] then return true end
		if isFriend(plr) then return true end
		if whitelisted(plr) then return true end
		return false
	end

	local function getEntities()
		if SelfTest and SelfTest.Enabled and entitylib.character then
			local list = table.clone(entitylib.List)
			table.insert(list, entitylib.character)
			return list
		end
		return entitylib.List
	end

	local function kitOf(plr)
		local value = plr:FindFirstChild('Kit')
		local name = value and value.Value
		if type(name) ~= 'string' then return '' end
		return (name:lower():gsub('_%d+$', ''))
	end

	local function matchLive()
		local info = bedfight.GameInfo
		local status = info and info:FindFirstChild('Status')
		return status ~= nil and status.Value == 'Started' and os.clock() - liveSince >= LIVE_DELAY
	end

	local function persist(plr, reason)
		pcall(function()
			if isfolder and not isfolder('NYX') then makefolder('NYX') end
			local path = 'newvape/exploiters.json'
			local decoded = {}
			if isfile and isfile(path) then
				local body = select(2, pcall(readfile, path))
				local parsed = body and select(2, pcall(httpService.JSONDecode, httpService, body))
				if type(parsed) == 'table' then decoded = parsed end
			end
			table.insert(decoded, {name = plr.Name, userId = plr.UserId, reason = reason, at = os.time()})
			pcall(writefile, path, httpService:JSONEncode(decoded))
		end)
	end

	local function flagPlayer(plr, reasons)
		local key = tostring(plr)
		local now = os.clock()
		if flagged[key] and now < flagged[key] then return end
		flagged[key] = now + 20

		CheatersFlagged[plr] = true
		pcall(function()
			whitelist.customtags[plr.Name] = {{text = 'CHEATER', color = Color3.fromRGB(235, 60, 60)}}
		end)
		persist(plr, reasons)
		notif('CheatDetector', (plr.DisplayName or plr.Name)..' is probably cheating: '..reasons, 12, 'alert')
	end

	local function addScore(plr, amount, reason, label, cooldown)
		if not plr or ignored(plr) then return end
		local now = os.clock()
		local s = score[plr]
		if not s then
			s = {value = 0, seen = {}, labels = {}}
			score[plr] = s
		end
		if s.seen[reason] and now - s.seen[reason] < (cooldown or REASON_COOLDOWN) then return end
		s.seen[reason] = now
		s.labels[reason] = label
		s.value = s.value + amount
		if s.value >= FLAG_SCORE then
			local list = {}
			for r in s.labels do
				list[#list + 1] = s.labels[r]
			end
			table.sort(list)
			flagPlayer(plr, table.concat(list, ' + '))
			s.value = 0
			table.clear(s.seen)
			table.clear(s.labels)
		end
	end

	local function pushSample(plr, ent)
		local root = ent.RootPart
		if not root then return end
		local h = history[plr]
		if not h then
			h = {}
			history[plr] = h
		end
		local cf = root.CFrame
		local last = h[#h]
		if last and (cf.Position - last.pos).Magnitude < 0.01 then return end
		local now = os.clock()
		h[#h + 1] = {t = now, pos = cf.Position, vel = root.AssemblyLinearVelocity}
		while h[3] and now - h[1].t > HISTORY_TIME do
			table.remove(h, 1)
		end
	end

	local function trackMeta(plr, ent)
		local now = os.clock()
		local m = meta[plr]
		if not m then
			m = {spawn = now, lastDamaged = 0, char = ent.Character, team = plr.Team}
			meta[plr] = m
		end
		if m.char ~= ent.Character then
			m.char = ent.Character
			m.spawn = now
			history[plr] = nil
			airTime[plr] = nil
			speedTime[plr] = nil
			antiTracks[plr] = nil
			bounce[plr] = nil
		end
		if m.team ~= plr.Team then
			m.team = plr.Team
			m.grace = now + TEAM_GRACE
			history[plr] = nil
		end
		return m
	end

	local function getHumanoid(ent)
		if ent.Humanoid then return ent.Humanoid end
		return ent.Character and ent.Character:FindFirstChildOfClass('Humanoid')
	end

	local function settled(plr, ent)
		if not matchLive() then return false end
		local char, root = ent.Character, ent.RootPart
		if not char or not root or not char.Parent or not root.Parent then return false end
		local m = meta[plr]
		if not m then return false end
		local now = os.clock()
		if now - m.spawn < SPAWN_GRACE or now < (m.grace or 0) then return false end
		if now < (orb[plr.UserId] or 0) then return false end
		if plr.Team and plr.Team.Name == 'Spectators' then return false end
		if plr:GetAttribute('PVP') ~= true then return false end
		if char:GetAttribute('Forcefield') == true then return false end
		local hum = getHumanoid(ent)
		if not hum or hum.Health <= 0 then return false end
		local balloons = plr:FindFirstChild('BalloonsAmount')
		if balloons and balloons.Value > 0 then return false end
		if now - m.lastDamaged < HIT_GRACE then return false end
		if lplr:GetNetworkPing() > 0.4 then return false end
		return true
	end

	local function checkFly(plr, ent, dt, rayParams)
		if not isOn('Fly') or FLY_KITS[kitOf(plr)] then
			airTime[plr] = 0
			return
		end
		local root = ent.RootPart
		local ignore = {ent.Character, gameCamera}
		if lplr.Character then table.insert(ignore, lplr.Character) end
		rayParams.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -250, 0), rayParams)
		local groundDist = hit and (root.Position.Y - hit.Position.Y) or 250
		local vertical = root.AssemblyLinearVelocity.Y
		if groundDist > FLY_HEIGHT and math.abs(vertical) < FLY_VERTICAL then
			airTime[plr] = (airTime[plr] or 0) + dt
			if airTime[plr] >= FLY_TIME then
				airTime[plr] = 0
				addScore(plr, 50, 'fly', 'floating '..math.floor(groundDist)..' studs off the ground')
			end
		else
			airTime[plr] = 0
		end
	end

	local function checkSpeed(plr, ent, dt)
		if not isOn('Speed') or SPEED_KITS[kitOf(plr)] then
			speedTime[plr] = 0
			return
		end
		local h = history[plr]
		if not h or #h < 6 then
			speedTime[plr] = 0
			return
		end
		local now = os.clock()
		local newest, oldest, prev
		local maxStep = 0
		for i = #h, 1, -1 do
			local s = h[i]
			if now - s.t > 1 then break end
			if not newest then newest = s end
			if prev then
				local step = ((prev.pos - s.pos) * Vector3.new(1, 0, 1)).Magnitude
				if step > maxStep then maxStep = step end
			end
			prev = s
			oldest = s
		end
		if not newest or not oldest or now - newest.t > 0.3 then
			speedTime[plr] = 0
			return
		end
		local span = newest.t - oldest.t
		if span < SPEED_SPAN or maxStep > 8 or math.abs(newest.vel.Y) > MAX_VERTICAL_SPEED then
			speedTime[plr] = 0
			return
		end
		local speed = ((newest.pos - oldest.pos) * Vector3.new(1, 0, 1)).Magnitude / span
		if speed > SPEED_LIMIT then
			speedTime[plr] = (speedTime[plr] or 0) + dt
			if speedTime[plr] >= SPEED_TIME then
				speedTime[plr] = 0
				addScore(plr, 45, 'speed', 'moving at '..math.floor(speed)..' studs a second')
			end
		else
			speedTime[plr] = 0
		end
	end

	local function checkJump(plr, ent)
		local h = history[plr]
		if not h or #h < 2 then return end
		local latest, previous = h[#h], h[#h - 1]
		if latest.done then return end
		latest.done = true
		local dt = latest.t - previous.t
		if dt <= 0 then return end
		local rest = previous.vel.Magnitude < 2
		if dt > MAX_GAP and not rest then return end
		if not settled(plr, ent) then return end
		local kit = kitOf(plr)
		local delta = latest.pos - previous.pos
		local unexplained = delta - previous.vel * math.min(dt, MAX_GAP)
		local size = unexplained.Magnitude
		local flat = Vector3.new(unexplained.X, 0, unexplained.Z).Magnitude
		local vertical = unexplained.Y
		if math.abs(vertical) >= BOUNCE_MIN and flat < BOUNCE_FLAT and isOn('Hitbox') then
			if SPEED_KITS[kit] then return end
			local b = bounce[plr]
			if not b then
				b = {last = nil, pairs = {}}
				bounce[plr] = b
			end
			local sign = vertical > 0 and 1 or -1
			if b.last and b.last.sign ~= sign and latest.t - b.last.t <= BOUNCE_PAIR then
				table.insert(b.pairs, latest.t)
				b.last = nil
			else
				b.last = {t = latest.t, sign = sign}
			end
			while b.pairs[1] and latest.t - b.pairs[1] > BOUNCE_WINDOW do
				table.remove(b.pairs, 1)
			end
			if #b.pairs >= 2 then
				table.clear(b.pairs)
				addScore(plr, 70, 'hitbox', 'hitbox bouncing '..math.floor(math.abs(vertical))..' studs up and down')
			end
			return
		end
		if not isOn('AntiDeaths') or size < (SPEED_KITS[kit] and DASH_DISTANCE or TELEPORT_DISTANCE) + (dt > MAX_GAP and 8 or 0) then return end
		addScore(plr, 40, 'teleport', 'teleporting '..math.floor(size)..' studs at once', 3)
		if delta.Y <= -UNDER_MAP_DROP then
			antiTracks[plr] = {time = latest.t, depth = -delta.Y}
		elseif delta.Y >= UNDER_MAP_DROP then
			local under = antiTracks[plr]
			if under and latest.t - under.time <= UNDER_MAP_WINDOW then
				addScore(plr, 45, 'undermap', 'dropped '..math.floor(under.depth)..' studs and came straight back')
				antiTracks[plr] = nil
			end
		end
	end

	local function decayScores(dt)
		local now = os.clock()
		for plr, s in score do
			s.value = math.max(0, s.value - SCORE_DECAY * dt)
			for reason, t in s.seen do
				if now - t > REASON_LIFE then
					s.seen[reason] = nil
					s.labels[reason] = nil
				end
			end
			if s.value <= 0 and not next(s.seen) then
				score[plr] = nil
			end
		end
	end

	CheatDetector = vape.Categories.Utility:CreateModule({
		Name = 'CheatDetector',
		Tooltip = 'Flags possible cheaters',
		Function = function(callback)
			if callback then
				resetAll()
				liveSince = 0

				local info = bedfight.GameInfo
				local status = info and info:FindFirstChild('Status')
				if status then
					CheatDetector:Clean(status:GetPropertyChangedSignal('Value'):Connect(function()
						liveSince = os.clock()
						resetAll()
					end))
				end

				CheatDetector:Clean(playersService.PlayerRemoving:Connect(function(plr)
					resetPlayer(plr)
					flagged[tostring(plr)] = nil
				end))

				if remotes.DamageIndicator then
					CheatDetector:Clean(remotes.DamageIndicator.OnClientEvent:Connect(function(victim)
						local plr = typeof(victim) == 'Instance' and playersService:GetPlayerFromCharacter(victim)
						local m = plr and meta[plr]
						if m then m.lastDamaged = os.clock() end
					end))
				end

				if remotes.ReplicateProjectile then
					CheatDetector:Clean(remotes.ReplicateProjectile.OnClientEvent:Connect(function(userId, key, name)
						if type(name) == 'string' and (name:lower():find('orb', 1, true) or name:lower():find('pearl', 1, true)) and type(userId) == 'number' then
							shots[key] = userId
							orb[userId] = os.clock() + ORB_WINDOW
						end
					end))
				end

				if remotes.DestroyProjectile then
					CheatDetector:Clean(remotes.DestroyProjectile.OnClientEvent:Connect(function(key)
						local userId = shots[key]
						if userId then
							shots[key] = nil
							orb[userId] = os.clock() + ORB_AFTER
						end
					end))
				end

				CheatDetector:Clean(task.spawn(function()
					local rayParams = RaycastParams.new()
					rayParams.FilterType = Enum.RaycastFilterType.Exclude
					rayParams.RespectCanCollide = true
					local last = os.clock()
					local decayAccum = 0
					repeat
						local now = os.clock()
						local dt = now - last
						last = now
						decayAccum = decayAccum + dt

						for _, ent in getEntities() do
							local plr = ent.Player
							if plr and not ignored(plr) and ent.RootPart and ent.Character then
								trackMeta(plr, ent)
								pushSample(plr, ent)
								if settled(plr, ent) then
									checkFly(plr, ent, dt, rayParams)
									checkSpeed(plr, ent, dt)
								else
									airTime[plr] = 0
									speedTime[plr] = 0
								end
								checkJump(plr, ent)
							end
						end

						if decayAccum >= 1 then
							decayScores(decayAccum)
							decayAccum = 0
						end

						task.wait(SAMPLE_STEP)
					until not CheatDetector.Enabled
					resetAll()
				end))
			else
				resetAll()
			end
		end
	})

	SelfTest = CheatDetector:CreateToggle({
		Name = 'Self',
		Default = false,
		Tooltip = 'Test on yourself'
	})

	for _, name in {'Speed', 'Fly', 'AntiDeaths', 'Hitbox'} do
		toggles[name] = CheatDetector:CreateToggle({
			Name = name,
			Default = true,
			Tooltip = tips[name]
		})
	end
end)

run(function()
	local ProjectileDodger
	local Range
	local Strength
	local EdgeCheck
	local dodgeUntil, dodgeDirection = 0, Vector3.zero
	local FLAT = Vector3.new(1, 0, 1)
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	local function hasGround(position)
		if not EdgeCheck.Enabled then return true end
		rayCheck.FilterDescendantsInstances = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
		local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), rayCheck)
		return hit ~= nil and hit.Instance.Transparency < 1
	end

	local function safeSide(root, direction)
		local side = direction:Cross(Vector3.yAxis) * FLAT
		side = side.Magnitude > 0.01 and side.Unit or root.CFrame.RightVector
		if hasGround(root.Position + side * 6) then return side end
		if hasGround(root.Position - side * 6) then return -side end
	end

	ProjectileDodger = vape.Categories.Blatant:CreateModule({
		Name = 'ProjectileDodger',
		Function = function(callback)
			if callback then
				local remote = replicatedStorage:FindFirstChild('Remotes')
				remote = remote and remote:FindFirstChild('ReplicateProjectile')
				if remote then
					ProjectileDodger:Clean(remote.OnClientEvent:Connect(function(userId, _, name, origin, speed, unit)
						if userId == lplr.UserId or not entitylib.isAlive or store.antiHit or store.flyOn then return end
						if typeof(origin) ~= 'Vector3' or typeof(unit) ~= 'Vector3' or type(speed) ~= 'number' then return end
						local data = bedfight.ProjectilesData and bedfight.ProjectilesData[name]
						if type(data) ~= 'table' or name == 'Teleorb' then return end
						local shooter = playersService:GetPlayerByUserId(userId)
						if shooter and lplr.Team and shooter.Team == lplr.Team and lplr.Team.Name ~= 'Spectators' then return end
						local root = bodyRoot()
						if (origin - root.Position).Magnitude > Range.Value + 120 then return end
						local velocity = unit * speed
						local across = velocity * FLAT
						if across.Magnitude < 1 then return end
						local t = ((root.Position - origin) * FLAT):Dot(across) / across.Magnitude ^ 2
						if t <= 0 or t > math.min(data.LifeTime or 5, 3) then return end
						local gravity = typeof(data.Gravity) == 'Vector3' and data.Gravity or Vector3.zero
						local at = origin + velocity * t + gravity * (t * t / 2)
						if (at - root.Position).Magnitude > (data.BlastRadius or 0) + 6 then return end
						local side = safeSide(root, velocity.Unit)
						if side then
							dodgeDirection = side
							dodgeUntil = os.clock() + math.clamp(t + 0.15, 0.25, 0.6)
						end
					end))
				end

				ProjectileDodger:Clean(runService.PostSimulation:Connect(function(dt)
					if os.clock() >= dodgeUntil or not entitylib.isAlive or store.antiHit or store.flyOn then return end
					local root = bodyRoot()
					local movement = dodgeDirection * Strength.Value * dt
					if not hasGround(root.Position + movement * 4) then
						dodgeUntil = 0
						return
					end
					root.CFrame += movement
				end))
			else
				dodgeUntil, dodgeDirection = 0, Vector3.zero
			end
		end,
		Tooltip = 'Dodges incoming projectiles without stepping off edges'
	})
	Range = ProjectileDodger:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 80,
		Default = 45,
		Suffix = ' studs'
	})
	Strength = ProjectileDodger:CreateSlider({
		Name = 'Dodge Strength',
		Min = 10,
		Max = 30,
		Default = 24,
		Suffix = ' studs a second',
		Tooltip = 'How fast you step aside'
	})
	EdgeCheck = ProjectileDodger:CreateToggle({
		Name = 'Edge Check',
		Default = true
	})
end)

run(function()
	local AutoRelease
	local Percentage
	local Delay
	local old, wrapper
	local reachedAt = setmetatable({}, {__mode = 'k'})

	AutoRelease = vape.Categories.Utility:CreateModule({
		Name = 'AutoRelease',
		Function = function(callback)
			if callback then
				if wrapper then return end
				old = bedfight.Ranged.UpdateBeam
				wrapper = function(self, ...)
					local results = table.pack(old(self, ...))
					if AutoRelease.Enabled then
						pcall(function()
							local range, value = self.Data.ChargeRange, self.Charge
							if not (range and value and self.Activated) then
								reachedAt[self] = nil
								return
							end
							local wanted = range.Min + (range.Max - range.Min) * Percentage.Value / 100
							if value.Value + 1e-3 < wanted then
								reachedAt[self] = nil
								return
							end
							reachedAt[self] = reachedAt[self] or tick()
							if tick() - reachedAt[self] >= Delay.Value / 1000 then
								reachedAt[self] = nil
								task.defer(function()
									if self.Activated then self:Fire() end
								end)
							end
						end)
					end
					return table.unpack(results, 1, results.n)
				end
				bedfight.Ranged.UpdateBeam = wrapper
			elseif wrapper and bedfight.Ranged.UpdateBeam == wrapper then
				bedfight.Ranged.UpdateBeam = old
				old, wrapper = nil, nil
			end
		end,
		Tooltip = 'Releases your shot at the set charge'
	})
	Percentage = AutoRelease:CreateSlider({
		Name = 'Percentage',
		Min = 1,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
	Delay = AutoRelease:CreateSlider({
		Name = 'Release delay',
		Min = 0,
		Max = 500,
		Default = 0,
		Suffix = 'ms',
		Tooltip = 'How long it holds the charge before letting go'
	})
end)

run(function()
	local AutoBalloon
	local FallSpeed
	local PopAboveLand
	local ITEM = 'Balloon'
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	local function count()
		local amount = lplr:FindFirstChild('BalloonsAmount')
		return amount and amount.Value or 0
	end

	AutoBalloon = vape.Categories.Utility:CreateModule({
		Name = 'AutoBalloon',
		Function = function(callback)
			if callback then
				local nextDeploy = 0
				repeat
					if entitylib.isAlive then
						local root = bodyRoot()
						rayCheck.FilterDescendantsInstances = {workspace:FindFirstChild('PlayersContainer') or lplr.Character, gameCamera}
						local ground = workspace:Raycast(root.Position, Vector3.new(0, -400, 0), rayCheck)
						if ground then
							if PopAboveLand.Enabled and count() > 0 and entitylib.character.Humanoid.FloorMaterial == Enum.Material.Air then
								fireRemote('PopBalloon')
								task.wait(0.15)
							end
						elseif root.AssemblyLinearVelocity.Y < -FallSpeed.Value and count() < 3 and (store.inventory[ITEM] or 0) > 0 and tick() >= nextDeploy then
							nextDeploy = tick() + 0.12
							equipServer(ITEM, 'AutoBalloon')
							fireRemote('DeployBalloon', ITEM)
							task.delay(0.5, syncTool, 'AutoBalloon')
						end
					end
					task.wait(0.05)
				until not AutoBalloon.Enabled
			else
				syncTool('AutoBalloon')
			end
		end,
		Tooltip = 'Blows up your balloons when you fall into the void'
	})
	FallSpeed = AutoBalloon:CreateSlider({
		Name = 'Fall speed',
		Min = 5,
		Max = 150,
		Default = 30,
		Suffix = 'studs a second',
		Tooltip = 'How fast you must be falling before it acts'
	})
	PopAboveLand = AutoBalloon:CreateToggle({
		Name = 'Pop when above land',
		Tooltip = 'Pops the balloons as soon as there is ground underneath you again'
	})
end)

run(function()
	local PlayEmote
	local Emote
	local Loop
	local Others
	local Mute
	local sounds = {}

	local function wheel()
		local folder, list = lplr:FindFirstChild('EmoteWheel'), {}
		for _, v in folder and folder:GetChildren() or {} do
			if v:IsA('StringValue') and v.Value ~= '' then
				table.insert(list, v)
			end
		end
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
		return list
	end

	local function play()
		for _, slot in wheel() do
			if slot.Value == Emote.Value then
				bedfight.Signals.PlayEmote:Fire(slot.Name)
				if Others.Enabled then
					fireRemote('PlayEmote', tonumber(slot.Name) or slot.Name)
				end
				return
			end
		end
	end

	local function mute(enabled)
		for _, emote in bedfight.EmotesData do
			if type(emote) == 'table' and type(emote.FrameConfigs) == 'table' then
				for _, frame in emote.FrameConfigs do
					for _, config in frame do
						if type(config) == 'table' and config.Id then
							sounds[config] = sounds[config] or config.Id
							config.Id = enabled and 'rbxassetid://0' or sounds[config]
						end
					end
				end
			end
		end
	end

	PlayEmote = vape.Categories.Utility:CreateModule({
		Name = 'PlayEmote',
		Function = function(callback)
			mute(callback and Mute.Enabled)
			if callback then
				repeat
					play()
					task.wait(3.1)
				until not (PlayEmote.Enabled and Loop.Enabled)
			end
		end,
		Tooltip = 'Plays an emote from your wheel without opening it'
	})
	local names = {}
	for _, slot in wheel() do
		table.insert(names, slot.Value)
	end
	Emote = PlayEmote:CreateDropdown({
		Name = 'Emote',
		List = names
	})
	Loop = PlayEmote:CreateToggle({
		Name = 'Loop',
		Tooltip = 'Keeps playing it'
	})
	Others = PlayEmote:CreateToggle({
		Name = 'Show to others',
		Default = true
	})
	Mute = PlayEmote:CreateToggle({
		Name = 'Mute',
		Function = function(callback)
			if PlayEmote.Enabled then
				mute(callback)
			end
		end,
		Tooltip = 'Mutes emote sounds'
	})
end)

run(function()
	local Scaffold
	local Expand
	local Tower
	local Downwards
	local Diagonal
	local LimitItem
	local Mouse
	local FillColor
	local OutlineColor
	local label, visualBlock, visualTween, visualPos
	local nextId = 500000
	local lastPlace = 0
	local lastpos = Vector3.zero

	local function place(name, position)
		local template = bedfight.Blocks:FindFirstChild(name)
		local container = workspace:FindFirstChild('FakeBlocksContainer')
		if not (template and container) then return end
		nextId += 1
		local id, queue = nextId, bedfight.Block.BlocksInQueue
		local fake = template:Clone()
		fake:PivotTo(CFrame.new(position))
		fake.Parent = container
		queue[id] = {Block = fake, LastTime = time()}
		fireRemote('PlaceBlock', name, id, position)
		task.delay(3, function()
			if queue[id] then
				queue[id] = nil
			end
			fake:Destroy()
		end)
	end

	local function buildable(position)
		local ok, info = bedfight.Block.GetBuildResult(nil, position, 3)
		if not info then return false, info end
		if not inMatch() then
			return not info.Collided and not info.InsideAntiBuild, info
		end
		return ok and not info.InsideAntiBuild and info.InBounds ~= false, info
	end

	local function clearVisual()
		if visualTween then
			visualTween:Cancel()
			visualTween = nil
		end
		if visualBlock then
			visualBlock.Parent = nil
		end
		visualPos = nil
	end

	local function showVisual(position)
		if not visualBlock or visualPos == position then return end
		if visualTween then
			visualTween:Cancel()
			visualTween = nil
		end
		if visualBlock.Parent == gameCamera then
			visualTween = tweenService:Create(visualBlock, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {CFrame = CFrame.new(position)})
			visualTween:Play()
		else
			visualBlock.CFrame = CFrame.new(position)
			visualBlock.Parent = gameCamera
		end
		visualPos = position
	end

	Scaffold = vape.Categories.Utility:CreateModule({
		Name = 'Scaffold',
		ExtraText = function()
			return tostring(Expand.Value)
		end,
		Function = function(callback)
			if label then
				label.Visible = callback
			end
			if callback then
				local switched = false
				repeat
					local placed = false
					local amount = 0
					if canFight() then
						local held = heldName()
						local block = LimitItem.Enabled and (held and bedfight.Blocks:FindFirstChild(held) and getItem(held) and held) or (not LimitItem.Enabled and getBlock())
						amount = block and getItem(block) or 0
						if block and Mouse.Enabled and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
							block = nil
						end
						if block then
							local hum, root = entitylib.character.Humanoid, entitylib.character.RootPart
							local sneak = Downwards.Enabled and inputService:IsKeyDown(Enum.KeyCode.LeftShift) and not inputService:GetFocusedTextBox()
							if Tower.Enabled and inputService:IsKeyDown(Enum.KeyCode.Space) and not inputService:GetFocusedTextBox() and hum.MoveDirection.Magnitude < 0.1 then
								root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 32, root.AssemblyLinearVelocity.Z)
							end

							local feet = root.Position - Vector3.new(0, entitylib.character.HipHeight + (sneak and 4.5 or 1.5), 0)
							local move = hum.MoveDirection
							for i = 0, Expand.Value - 1 do
								local position = snap(feet + move * (i * 3))
								local previous = lastpos
								if i == 0 then
									if Diagonal.Enabled and move.Magnitude > 0.1 and math.abs(math.round(math.deg(math.atan2(-move.X, -move.Z)) / 45) * 45) % 90 == 45 then
										local dt = lastpos - position
										if ((dt.X == 0 and dt.Z ~= 0) or (dt.X ~= 0 and dt.Z == 0)) and ((lastpos - root.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5 then
											position = lastpos
										end
									end
									lastpos = position
									showVisual(position)
								end

								local ok, info = buildable(position)
								if not ok and i == 0 and info and not info.Collided and not info.Connected and previous.Y == position.Y then
									for _, filler in {Vector3.new(previous.X, position.Y, position.Z), Vector3.new(position.X, position.Y, previous.Z)} do
										if filler ~= position and buildable(filler) then
											position, ok = filler, true
											break
										end
									end
								end
								if ok then
									placed = true
									switched = true
									if tick() - lastPlace >= bedfight.BlocksData.Default.Cooldown and (equipServer(block, 'Scaffold') or (store.sentAt and tick() - store.sentAt > 0.6)) then
										lastPlace = tick()
										place(block, position)
									end
									break
								end
							end
						else
							clearVisual()
						end
					else
						clearVisual()
					end

					if label then
						label.Text = amount..' <font color="rgb(170, 170, 170)">(Scaffold)</font>'
						label.TextColor3 = Color3.fromHSV(math.clamp(amount / 128, 0, 1) / 2.8, 0.86, 1)
					end
					if switched and not placed and tick() - lastPlace > 0.4 then
						switched = false
						syncTool('Scaffold')
					end
					task.wait(0.03)
				until not Scaffold.Enabled
				clearVisual()
			else
				syncTool('Scaffold')
				clearVisual()
			end
		end,
		Tooltip = 'Places blocks under you as you walk'
	})
	Expand = Scaffold:CreateSlider({
		Name = 'Expand',
		Min = 1,
		Max = 5,
		Default = 1,
		Tooltip = 'How many blocks ahead it builds'
	})
	Tower = Scaffold:CreateToggle({
		Name = 'Tower',
		Default = true,
		Tooltip = 'Hold Space while standing still to build straight up'
	})
	Downwards = Scaffold:CreateToggle({
		Name = 'Downwards',
		Default = true,
		Tooltip = 'Hold Shift to build one block lower'
	})
	Diagonal = Scaffold:CreateToggle({
		Name = 'Diagonal',
		Tooltip = 'Builds a straight diagonal line instead of a staircase'
	})
	LimitItem = Scaffold:CreateToggle({
		Name = 'Limit to items',
		Tooltip = 'Only works while holding the item it uses'
	})
	Mouse = Scaffold:CreateToggle({Name = 'Require mouse down'})
	local VisualGroup = Scaffold:CreateGroup({
		Name = 'Visual',
		Function = function(callback)
			if callback then
				visualBlock = Instance.new('Part')
				visualBlock.Size = Vector3.new(3, 3, 3)
				visualBlock.Anchored = true
				visualBlock.CanCollide = false
				visualBlock.CanQuery = false
				visualBlock.CanTouch = false
				visualBlock.CastShadow = false
				visualBlock.Transparency = 1
				local selection = Instance.new('SelectionBox')
				selection.Adornee = visualBlock
				selection.LineThickness = 0.04
				selection.Color3 = Color3.fromHSV(OutlineColor.Hue, OutlineColor.Sat, OutlineColor.Value)
				selection.Transparency = 1 - OutlineColor.Opacity
				selection.SurfaceColor3 = Color3.fromHSV(FillColor.Hue, FillColor.Sat, FillColor.Value)
				selection.SurfaceTransparency = 1 - FillColor.Opacity
				selection.Parent = visualBlock
			else
				clearVisual()
				if visualBlock then
					visualBlock:Destroy()
					visualBlock = nil
				end
			end
		end,
		Tooltip = 'Shows where the next block will go'
	})
	FillColor = VisualGroup:CreateColorSlider({
		Name = 'Fill colour',
		DefaultSat = 0,
		DefaultOpacity = 0.4,
		Darker = true,
		Function = function(hue, sat, val, opacity)
			if visualBlock then
				visualBlock.SelectionBox.SurfaceColor3 = Color3.fromHSV(hue, sat, val)
				visualBlock.SelectionBox.SurfaceTransparency = 1 - opacity
			end
		end
	})
	OutlineColor = VisualGroup:CreateColorSlider({
		Name = 'Outline colour',
		DefaultValue = 0,
		Darker = true,
		Function = function(hue, sat, val, opacity)
			if visualBlock then
				visualBlock.SelectionBox.Color3 = Color3.fromHSV(hue, sat, val)
				visualBlock.SelectionBox.Transparency = 1 - opacity
			end
		end
	})
	Scaffold:CreateToggle({
		Name = 'Block Count',
		Function = function(callback)
			if callback then
				label = Instance.new('TextLabel')
				label.Size = UDim2.fromOffset(100, 20)
				label.Position = UDim2.new(0.5, 6, 0.5, 60)
				label.BackgroundTransparency = 1
				label.AnchorPoint = Vector2.new(0.5, 0)
				label.Text = '0'
				label.TextColor3 = Color3.new(0, 1, 0)
				label.TextSize = 18
				label.RichText = true
				label.Font = Enum.Font.Arial
				label.Visible = Scaffold.Enabled
				label.Parent = vape.gui
			elseif label then
				label:Destroy()
				label = nil
			end
		end
	})
end)

run(function()
	local ShopClicker
	local HoldDelay
	local CPS
	local guiService = cloneref(game:GetService('GuiService'))
	local holding = false
	local clickThread
	local shopList, shopKit

	local function shopGui()
		local gui = lplr.PlayerGui:FindFirstChild('ItemShopGui')
		return gui and gui:IsA('LayerCollector') and gui.Enabled and gui or nil
	end

	local function getHoveredItem(gui)
		local list = gui:FindFirstChild('ItemsListFrame', true)
		if not list then return nil end
		local mouse = inputService:GetMouseLocation() - guiService:GetGuiInset()
		for _, v in lplr.PlayerGui:GetGuiObjectsAtPosition(mouse.X, mouse.Y) do
			local obj = v
			while obj and obj ~= gui do
				local category = obj.Parent
				if category and category.Parent == list then
					return obj.Name
				end
				obj = category
			end
		end
		return nil
	end

	local function find(name)
		local value = lplr:FindFirstChild('Kit')
		local kit = value and value.Value or ''
		if not shopList or shopKit ~= kit then
			shopList, shopKit = bedfight.ItemShopData.GetItemShop(false, kit), kit
		end
		for _, entry in shopList do
			for _, data in entry.List do
				if data.Name == name then
					return entry.Category, data
				end
			end
		end
	end

	local function stand(gui)
		local module = gui:FindFirstChild('InfoFrameHandler')
		local ok, handler = pcall(function()
			return module and require(module)
		end)
		local part = ok and type(handler) == 'table' and handler.Prompt
		if typeof(part) == 'Instance' and part:IsDescendantOf(workspace) then
			return part
		end
		local best, dist = nil, 10
		for _, v in collectionService:GetTagged('ItemShopPrompt') do
			if v:IsA('BasePart') and v:IsDescendantOf(workspace) then
				local mag = (v.Position - entitylib.character.RootPart.Position).Magnitude
				if mag <= dist then
					best, dist = v, mag
				end
			end
		end
		return best
	end

	local function purchase(gui, name)
		if not entitylib.isAlive then return end
		local category, data = find(name)
		if not category then return end
		local module = gui:FindFirstChild('ItemShopHandler')
		local ok, result = pcall(function()
			return require(module).GetBuyResult(name, data)
		end)
		if not ok or result ~= 'Buy' then return end
		local part = stand(gui)
		if part then
			fireRemote('PurchaseItemShopItem', part, category, name)
		end
	end

	local function startClicking(name)
		if clickThread then
			task.cancel(clickThread)
		end
		clickThread = task.spawn(function()
			repeat
				local gui = shopGui()
				if gui then
					purchase(gui, name)
				end
				task.wait(1 / CPS.Value)
			until not holding
			clickThread = nil
		end)
	end

	ShopClicker = vape.Categories.Utility:CreateModule({
		Name = 'ShopClicker',
		Function = function(callback)
			if callback then
				ShopClicker:Clean(inputService.InputBegan:Connect(function(input)
					if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
					local gui = shopGui()
					local name = gui and getHoveredItem(gui)
					if not name then return end

					holding = true
					task.delay(HoldDelay.Value, function()
						local open = shopGui()
						if holding and open and getHoveredItem(open) == name then
							startClicking(name)
						end
					end)
				end))

				ShopClicker:Clean(inputService.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						holding = false
					end
				end))
			else
				holding = false
				if clickThread then
					task.cancel(clickThread)
					clickThread = nil
				end
			end
		end,
		Tooltip = 'Hold on a shop item to rapidly buy it'
	})
	HoldDelay = ShopClicker:CreateSlider({
		Name = 'Hold Delay',
		Min = 0,
		Max = 1,
		Default = 0.15,
		Decimal = 20,
		Suffix = 'seconds'
	})
	CPS = ShopClicker:CreateSlider({
		Name = 'CPS',
		Min = 1,
		Max = 20,
		Default = 20,
		Darker = true
	})
end)

run(function()
	local AntiSuffocate
	local Mode
	local Notify
	local hintAt = 0
	local lastHit, lastMove = 0, 0
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include

	local function containers()
		local list = {}
		local placed = workspace:FindFirstChild('PlayersBlocksContainer')
		if placed then
			table.insert(list, placed)
		end
		local map = mapBlocks()
		if map then
			table.insert(list, map)
		end
		return list
	end

	local function inside(root, wide)
		overlap.FilterDescendantsInstances = containers()
		local size = wide and Vector3.new(1.6, 4.6, 1.6) or Vector3.new(1.2, 4.2, 1.2)
		local found = {}
		for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, -0.3, 0), size, overlap) do
			if part.CanCollide and part.Transparency < 1 then
				table.insert(found, part)
			end
		end
		return found
	end

	local function cellFull(cell)
		local _, info = store.buildable(cell)
		return info and info.Collided and true or false
	end

	local function climb(root)
		local cell = snap(root.Position - Vector3.new(0, 1.5, 0))
		for _ = 1, 20 do
			if not cellFull(cell) and not cellFull(cell + Vector3.new(0, 3, 0)) then
				return cell
			end
			cell += Vector3.new(0, 3, 0)
		end
		return nil
	end

	local function teleport(root)
		if tick() - lastMove < 0.5 then return end
		local cell = climb(root)
		if not cell then return end
		lastMove = tick()
		local goal = CFrame.new(root.Position.X, cell.Y + 1.5, root.Position.Z) * root.CFrame.Rotation
		local body = bodyRoot()
		body.CFrame = goal
		body.AssemblyLinearVelocity = Vector3.zero
		if store.split then
			sendRoot(goal)
		end
		if Notify.Enabled then
			notif('AntiSuffocate', string.format('Moved you %d studs up out of the blocks.', goal.Y - root.Position.Y), 2)
		end
	end

	local function mine(parts)
		local placed = workspace:FindFirstChild('PlayersBlocksContainer')
		local from = gameCamera.CFrame.Position
		for _, part in parts do
			if not (placed and part:IsDescendantOf(placed)) then continue end
			local object = part.Parent:IsA('Model') and part.Parent or part
			local kind = object.Parent and object.Parent.Name
			local tool = kind and getTool(kind)
			if not tool then continue end
			local cooldown = bedfight.MiningData[tool].Cooldown or 0.3
			if tick() - lastHit < cooldown then return end
			lastHit = tick()
			equipServer(tool, 'AntiSuffocate')
			fireRemote('MineBlock', tool, object, snap(part.Position), from, (part.Position - from).Unit)
			return true
		end
	end

	AntiSuffocate = vape.Categories.Utility:CreateModule({
		Name = 'AntiSuffocate',
		Function = function(callback)
			if callback then
				AntiSuffocate:Clean(remotes.DamageIndicator.OnClientEvent:Connect(function(victim, amount)
					if victim == lplr.Character and type(amount) == 'number' and math.abs(amount - 5) < 0.5 then
						hintAt = tick()
					end
				end))
				local mining = false
				repeat
					local busy = false
					if entitylib.isAlive and not store.flyOn then
						local root = realRoot()
						local parts = inside(root, tick() - hintAt < 1)
						if #parts > 0 then
							if Mode.Value == 'Blatant' then
								teleport(root)
							else
								busy = mine(parts) or mining
							end
						end
					end
					if mining and not busy then
						syncTool('AntiSuffocate')
					end
					mining = busy
					task.wait(0.1)
				until not AntiSuffocate.Enabled
			else
				syncTool('AntiSuffocate')
			end
		end,
		ExtraText = function()
			return Mode.Value
		end,
		Tooltip = 'Gets you out when you are stuck inside blocks'
	})
	Mode = AntiSuffocate:CreateDropdown({
		Name = 'Mode',
		List = {'Blatant', 'Legit'},
		Tooltip = 'Blatant - moves you on top of the blocks\nLegit - mines the blocks you are stuck in'
	})
	Notify = AntiSuffocate:CreateToggle({
		Name = 'Notify',
		Tooltip = 'Tells you when it moves you'
	})
end)

run(function()
	local Breaker
	local BreakerType
	local BreakChance
	local CombatOnly
	local Angle
	local Range
	local UpdateRate
	local Custom
	local Bed
	local SelfBreak
	local AutoTool
	local LimitItem
	local Animation
	local box
	local lock, lostAt, lastLine
	local lastHit, jitter = 0, 0
	local confirmed, warned = false, false
	local rng = Random.new()
	local tracks, viewTracks = {}, {}
	local skip = setmetatable({}, {__mode = 'k'})
	local left = setmetatable({}, {__mode = 'k'})
	local full = {}
	local httpService = cloneref(game:GetService('HttpService'))
	local HEALTH_FILE = 'newvape/profiles/bedfightblocks.json'
	local fullSaved = 0
	pcall(function()
		if isfile and isfile(HEALTH_FILE) then
			for kind, health in httpService:JSONDecode(readfile(HEALTH_FILE)) do
				if type(health) == 'number' and health > 0 then full[kind] = health end
			end
		end
	end)
	local function saveHealth()
		if not writefile or tick() - fullSaved < 5 then return end
		fullSaved = tick()
		pcall(writefile, HEALTH_FILE, httpService:JSONEncode(full))
	end
	local SIDE, DOWN, UP = 5, 2, 4
	local NEIGHBOURS = {
		{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}
	}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	local routeAt = 0
	local FACES = {
		Vector3.zero,
		Vector3.new(1.35, 0, 0), Vector3.new(-1.35, 0, 0),
		Vector3.new(0, 1.35, 0), Vector3.new(0, -1.35, 0),
		Vector3.new(0, 0, 1.35), Vector3.new(0, 0, -1.35)
	}

	local function isLegit()
		return BreakerType.Value == 'Legit'
	end

	local function unlock()
		lock, lostAt = nil, nil
	end

	local function placedBlock(part)
		local placed = workspace:FindFirstChild('PlayersBlocksContainer')
		if not (placed and part:IsDescendantOf(placed)) then return nil end
		local object = part.Parent:IsA('Model') and part.Parent or part
		return object, object.Parent.Name
	end

	local function toolFor(kind)
		local held = heldName()
		local data = held and bedfight.MiningData[held]
		local holding = type(data) == 'table' and data.Cooldown ~= nil
		if (LimitItem.Enabled or not AutoTool.Enabled) and not holding then return nil end
		if AutoTool.Enabled then
			return getTool(kind)
		end
		return held, data.Damages and data.Damages[kind] or data.DefaultDamage or 0
	end

	local function hitsFor(object, kind)
		local tool, damage = toolFor(kind)
		if not tool or (damage or 0) <= 0 then return math.huge end
		return math.ceil((left[object] or full[kind] or 30) / damage)
	end

	local function probes(hitbox, from)
		local cf, size = hitbox.CFrame, hitbox.Size
		local long = size.X > size.Z and Vector3.new(size.X / 4, 0, 0) or Vector3.new(0, 0, size.Z / 4)
		local half = size / 2 - Vector3.new(0.3, 0.3, 0.3)
		local near = cf:PointToObjectSpace(from)
		return {
			cf * Vector3.new(math.clamp(near.X, -half.X, half.X), math.clamp(near.Y, -half.Y, half.Y), math.clamp(near.Z, -half.Z, half.Z)),
			hitbox.Position,
			cf * long,
			cf * -long
		}
	end

	local function trace(from, point, bed, params)
		local list = {}
		local origin = from
		for _ = 1, 10 do
			local ray = point - origin
			if ray.Magnitude < 0.05 then
				return list
			end
			local hit = workspace:Raycast(origin, ray, params)
			if not hit then
				return list
			end
			if hit.Instance:IsDescendantOf(bed) then
				return list, hit
			end
			local object, kind = placedBlock(hit.Instance)
			if not object then return nil end
			table.insert(list, {Object = object, Part = hit.Instance, Kind = kind})
			origin = hit.Position + ray.Unit * 0.1
		end
		return nil
	end

	local function visible(from, part, params)
		for _, offset in FACES do
			local point = part.Position + offset
			local hit = workspace:Raycast(from, point - from, params)
			if hit and hit.Instance == part then
				return hit, point
			end
		end
	end

	local function cellId(x, y, z)
		return (x + 8) * 256 + (y + 8) * 16 + (z + 8)
	end

	local function route(bed, hitbox, body, reach, from, params, prefer)
		local placed = workspace:FindFirstChild('PlayersBlocksContainer')
		local centre = snap(hitbox.Position)
		local list = {}
		if placed then
			table.insert(list, placed)
		end
		local map = mapBlocks()
		if map then
			table.insert(list, map)
		end
		overlap.FilterDescendantsInstances = list

		local grid = {}
		local size = Vector3.new(SIDE * 2 + 1, DOWN + UP + 1, SIDE * 2 + 1) * 3
		local middle = centre + Vector3.new(0, (UP - DOWN) * 1.5, 0)
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(middle), size, overlap) do
			if not part.CanCollide then continue end
			local offset = part.Position - centre
			if placed and part:IsDescendantOf(placed) then
				local object, kind = placedBlock(part)
				local x, y, z = math.round(offset.X / 3), math.round(offset.Y / 3), math.round(offset.Z / 3)
				if object and math.abs(x) <= SIDE and math.abs(z) <= SIDE and y >= -DOWN and y <= UP then
					grid[cellId(x, y, z)] = {Object = object, Part = part, Kind = kind}
				end
			else
				local cf, half = part.CFrame, part.Size / 2
				local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
				local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z - 1
				local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z - 1
				local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z - 1
				for x = math.max(-SIDE, math.ceil((offset.X - ex) / 3)), math.min(SIDE, math.floor((offset.X + ex) / 3)) do
					for y = math.max(-DOWN, math.ceil((offset.Y - ey) / 3)), math.min(UP, math.floor((offset.Y + ey) / 3)) do
						for z = math.max(-SIDE, math.ceil((offset.Z - ez) / 3)), math.min(SIDE, math.floor((offset.Z + ez) / 3)) do
							grid[cellId(x, y, z)] = false
						end
					end
				end
			end
		end

		local long = hitbox.Size.X > hitbox.Size.Z and Vector3.new(hitbox.Size.X / 4, 0, 0) or Vector3.new(0, 0, hitbox.Size.Z / 4)
		local dist, prev, where, isBed = {}, {}, {}, {}
		local buckets = {[0] = {}}
		for _, point in {hitbox.CFrame * long, hitbox.CFrame * -long} do
			local offset = snap(point) - centre
			local x, y, z = math.round(offset.X / 3), math.round(offset.Y / 3), math.round(offset.Z / 3)
			local id = cellId(x, y, z)
			if not isBed[id] then
				isBed[id] = true
				dist[id] = 0
				where[id] = {x, y, z}
				table.insert(buckets[0], id)
			end
		end

		local goals, edges = {}, {}
		local rays = 0
		local cost, highest = 0, 0
		while cost <= highest and #goals == 0 and not (#edges > 0 and cost > dist[edges[1]] + 6) do
			local bucket = buckets[cost]
			local index = 1
			while bucket and index <= #bucket do
				local id = bucket[index]
				index += 1
				if dist[id] ~= cost then continue end
				local at = where[id]
				local x, y, z = at[1], at[2], at[3]
				if not isBed[id] and not grid[id] then
					local point = centre + Vector3.new(x, y, z) * 3
					if from and rays < 250 and (point - body).Magnitude <= reach + 3 then
						rays += 1
						if not workspace:Raycast(from, point - from, params) then
							table.insert(goals, id)
							continue
						end
					end
					if math.abs(x) == SIDE or math.abs(z) == SIDE or y == UP then
						table.insert(edges, id)
						continue
					end
				end
				for _, step in NEIGHBOURS do
					local nx, ny, nz = x + step[1], y + step[2], z + step[3]
					if math.abs(nx) > SIDE or math.abs(nz) > SIDE or ny < -DOWN or ny > UP then continue end
					local nid = cellId(nx, ny, nz)
					if isBed[nid] then continue end
					local cell = grid[nid]
					local extra = 0
					if cell == false then
						continue
					elseif cell then
						if (cell.Part.Position - body).Magnitude > reach or (skip[cell.Object] or 0) > tick() then continue end
						extra = hitsFor(cell.Object, cell.Kind)
						if extra == math.huge then continue end
					end
					local total = cost + extra
					if total < (dist[nid] or math.huge) then
						dist[nid] = total
						prev[nid] = id
						where[nid] = {nx, ny, nz}
						buckets[total] = buckets[total] or {}
						table.insert(buckets[total], nid)
						highest = math.max(highest, total)
					end
				end
			end
			cost += 1
		end
		local seen = #goals > 0
		if not seen then goals = edges end
		if #goals == 0 then return nil end

		local function world(id)
			local at = where[id]
			return centre + Vector3.new(at[1], at[2], at[3]) * 3
		end
		local function entry(goal)
			local open, id = goal, prev[goal]
			while id do
				if isBed[id] then
					local side, to = world(open), world(id)
					return {Object = bed, Part = hitbox, Kind = 'Bed', Bed = bed, Cell = to, From = side, Direction = (to - side).Unit, Routed = true, BedCell = to, Face = seen and (side + to) / 2 or nil}
				end
				local cell = grid[id]
				if cell then
					local side = world(open)
					return {Object = cell.Object, Part = cell.Part, Kind = cell.Kind, Bed = bed, Cell = snap(cell.Part.Position), From = side, Direction = (cell.Part.Position - side).Unit, Routed = true, Face = seen and (side + cell.Part.Position) / 2 or nil}
				end
				open, id = id, prev[id]
			end
		end
		local best, bestScore, seen = nil, math.huge, {}
		for _, goal in goals do
			local found = entry(goal)
			if found and not seen[found.Object] then
				seen[found.Object] = true
				local score = (found.Part.Position - body).Magnitude
				if found.Object == prefer then
					score -= 2000
				elseif from and visible(from, found.Part, params) then
					score -= 1000
				end
				if score < bestScore then
					best, bestScore = found, score
				end
			end
		end
		if not best then return nil end
		return dist[goals[1]], best
	end

	local function play(cache, animator, anim)
		if not (anim and animator) then return end
		if cache.Animator ~= animator then
			table.clear(cache)
			cache.Animator = animator
		end
		cache[anim] = cache[anim] or animator:LoadAnimation(anim)
		cache[anim]:Play()
	end

	local function swing(tool)
		local data = bedfight.MiningData[tool]
		local anims = data.Animations or bedfight.MiningData.DefaultAnimation
		local anim = anims and anims.Mine
		if not anim then return end
		play(tracks, entitylib.character.Humanoid:FindFirstChildOfClass('Animator'), anim.Animation)
		if heldName() == tool then
			play(viewTracks, bedfight.ViewModelHandler.ViewModelAnimator, anim.ViewModel)
		end
	end

	local function strike(target)
		local tool = toolFor(target.Kind)
		if not tool then return end
		local now = tick()
		local legit = isLegit()
		local cooldown = bedfight.MiningData[tool].Cooldown or 0.3
		if now - lastHit < cooldown + (legit and jitter or 0) then return end
		lastHit, jitter = now, rng:NextNumber(0, 0.05)
		if legit and BreakChance.Value < 100 and (not CombatOnly.Enabled or store.inCombat()) and rng:NextNumber(0, 100) >= BreakChance.Value then return end
		target.Sent = (target.Sent or 0) + 1
		equipServer(tool, 'Breaker')
		fireRemote('MineBlock', tool, target.Object, target.Cell, target.From, target.Direction)
		if Animation.Enabled then
			pcall(swing, tool)
		end
	end

	local function step()
		local legit = isLegit()
		local body = entitylib.character.RootPart.Position
		local from = legit and gameCamera.CFrame.Position or body + Vector3.new(0, 1.5, 0)
		local look = gameCamera.CFrame.LookVector
		local reach = Range.Value
		local params = blockParams()
		local team = lplr.Team.Name

		local function allowed(position)
			if (position - body).Magnitude > reach then return false end
			if legit and Angle.Value < 360 then
				local dir = position - from
				if dir.Magnitude > 0.5 and math.deg(math.acos(math.clamp(look:Dot(dir.Unit), -1, 1))) > Angle.Value / 2 then return false end
			end
			return true
		end

		local target, candidate, score = nil, nil, math.huge
		local reachable = {}
		local beds = Bed.Enabled and workspace:FindFirstChild('BedsContainer')
		for _, bed in beds and beds:GetChildren() or {} do
			local hitbox = bed:FindFirstChild('BedHitbox')
			if not hitbox or bed:GetAttribute('Team') == team or (hitbox.Position - body).Magnitude > reach + 4 then continue end
			table.insert(reachable, {bed, hitbox})
			for index, point in probes(hitbox, from) do
				local list, hit = trace(from, point, bed, params)
				if not list then continue end
				if #list == 0 then
					local cell = hit and snap(hit.Position - hit.Normal * 1.5) or snap(point)
					if allowed(cell) and toolFor('Bed') then
						target = {Object = bed, Part = hitbox, Kind = 'Bed', Cell = cell, From = from, Direction = (point - from).Unit}
						break
					end
				elseif legit and not lock then
					local first = list[1]
					if not allowed(first.Part.Position) or (skip[first.Object] or 0) > tick() then continue end
					local cost = (first.Part.Position - body).Magnitude + #list * 3
					if lastLine and lastLine[1] == bed and lastLine[2] == index then
						cost -= 1000
					end
					if cost < score then
						first.Bed, first.Line = bed, index
						candidate, score = first, cost
					end
				end
			end
			if target then break end
		end

		if not target then
			if lock then
				local gone = not lock.Object.Parent or not lock.Part.Parent or (lock.Bed and not (lock.Bed.Parent and Bed.Enabled))
				if gone or (lock.Part.Position - body).Magnitude > reach or not toolFor(lock.Kind) then
					unlock()
				elseif confirmed and (lock.Sent or 0) >= 6 and tick() - (lock.Progress or lock.Since) > 2.5 then
					skip[lock.Object] = tick() + 4
					unlock()
				end
			end

			if not legit and (not lock or lock.Routed) and tick() - routeAt > (lock and 0.5 or 0.2) then
				routeAt = tick()
				local best = math.huge
				for _, v in reachable do
					local cost, found = route(v[1], v[2], body, reach, from, params, lock and lock.Object)
					if cost and toolFor(found.Kind) and (cost < best or (cost == best and lock and found.Object == lock.Object)) then
						best, candidate = cost, found
					end
				end
				if lock and candidate then
					if candidate.Object == lock.Object then
						lock.Cost, lock.CostSent = best, lock.Sent or 0
						lock.Face = candidate.Face or lock.Face
						candidate = nil
					elseif best < (lock.Cost or math.huge) - ((lock.Sent or 0) - (lock.CostSent or 0)) then
						unlock()
					else
						candidate = nil
					end
				end
				if candidate then
					candidate.Cost, candidate.CostSent = best, 0
				end
			end
			if not lock and candidate then
				lock = candidate
				lock.Since = tick()
				if candidate.Line then
					lastLine = {candidate.Bed, candidate.Line}
				end
			end

			if not lock and #Custom.ListEnabled > 0 then
				local placed = workspace:FindFirstChild('PlayersBlocksContainer')
				local own = team..' Wool'
				local found = {}
				for _, folder in placed and placed:GetChildren() or {} do
					local wanted = false
					for _, name in Custom.ListEnabled do
						if name:lower() == folder.Name:lower() then
							wanted = true
							break
						end
					end
					if not wanted then continue end
					for _, object in folder:GetChildren() do
						local part = object:IsA('BasePart') and object or object:FindFirstChildWhichIsA('BasePart', true)
						if part and (SelfBreak.Enabled or object.Name ~= own) and (skip[object] or 0) <= tick() and allowed(part.Position) then
							table.insert(found, {Object = object, Part = part, Kind = folder.Name, Distance = (part.Position - body).Magnitude})
						end
					end
				end
				table.sort(found, function(a, b)
					return a.Distance < b.Distance
				end)
				for i = 1, math.min(#found, 6) do
					if toolFor(found[i].Kind) and (not legit or visible(from, found[i].Part, params)) then
						lock = found[i]
						lock.Since = tick()
						break
					end
				end
			end

			if lock and not target then
				local hit, point = visible(from, lock.Part, params)
				if not hit and lock.Face then
					local ray = workspace:Raycast(from, (lock.Face - from) * 1.05, params)
					if ray and ray.Instance == lock.Part then
						hit, point = ray, lock.Face
					end
				end
				local blocker
				if not hit and not legit and not lock.Routed then
					local ray = workspace:Raycast(from, lock.Part.Position - from, params)
					local object, kind = ray and placedBlock(ray.Instance)
					if object and object ~= lock.Object and (ray.Instance.Position - body).Magnitude <= reach and toolFor(kind) then
						blocker = {Object = object, Part = ray.Instance, Kind = kind, Cell = snap(ray.Position - ray.Normal * 1.5), From = from, Direction = (ray.Position - from).Unit}
					end
				end
				if blocker then
					lostAt = nil
					target = blocker
				elseif legit and not (hit and allowed(lock.Part.Position)) then
					lostAt = lostAt or tick()
					if tick() - lostAt > 1.5 then
						unlock()
					end
				elseif lock.Routed and not hit then
					lostAt = nil
					lock.Side = lock.Side or {lock.From, lock.Direction}
					if (lock.Sent or 0) % 6 < 3 then
						lock.From, lock.Direction = lock.Side[1], lock.Side[2]
					else
						lock.From, lock.Direction = from, (lock.Part.Position - from).Unit
					end
					lock.Cell = lock.BedCell or snap(lock.Part.Position)
					target = lock
				else
					lostAt = nil
					point = point or lock.Part.Position
					lock.Cell = hit and snap(hit.Position - hit.Normal * 1.5) or snap(lock.Part.Position)
					lock.From, lock.Direction = from, (point - from).Unit
					target = lock
				end
			end
		end

		if target then
			strike(target)
		end
		return target, lock ~= nil
	end

	Breaker = vape.Categories.World:CreateModule({
		Name = 'Breaker',
		Function = function(callback)
			if callback then
				local display = replicatedStorage:FindFirstChild('Remotes') and replicatedStorage.Remotes:FindFirstChild('DisplayBlockHealth')
				if display then
					Breaker:Clean(display.OnClientEvent:Connect(function(object, _, health, max)
						if typeof(object) ~= 'Instance' or type(health) ~= 'number' then return end
						left[object] = health
						if type(max) == 'number' and object.Parent and object.Parent.Parent == workspace:FindFirstChild('PlayersBlocksContainer') then
							if full[object.Parent.Name] ~= max then
								full[object.Parent.Name] = max
								saveHealth()
							end
						end
						if lock and lock.Object == object then
							lock.Progress = tick()
							confirmed = true
						end
					end))
				end

				local switched = false
				repeat
					local target, busy
					if canFight() and inMatch() then
						local ok, a, b = pcall(step)
						if ok then
							target, busy = a, b
						elseif not warned then
							warned = true
							warn('[NYX] Breaker: '..tostring(a))
						end
					else
						unlock()
					end

					if target then
						switched = true
					elseif switched and not busy then
						switched = false
						syncTool('Breaker')
					end
					if box then
						box.Adornee = target and target.Part or nil
						if target then
							box.Size = target.Part.Size + Vector3.new(0.1, 0.1, 0.1)
						end
					end
					task.wait(1 / UpdateRate.Value)
				until not Breaker.Enabled
			else
				unlock()
				syncTool('Breaker')
				if box then
					box.Adornee = nil
				end
			end
		end,
		ExtraText = function()
			return BreakerType.Value
		end,
		Tooltip = 'Breaks enemy beds around you'
	})
	BreakerType = Breaker:CreateDropdown({
		Name = 'Breaker Type',
		List = {'Blatant', 'Legit'},
		Default = 'Blatant',
		Tooltip = 'Blatant - the fastest way in, through walls\nLegit - only blocks you could reach yourself',
		Function = function()
			unlock()
		end
	})
	BreakChance = Breaker:CreateSlider({
		Name = 'Break Chance',
		Min = 1,
		Max = 100,
		Default = 100,
		Suffix = '%',
		Darker = true,
		Visible = function()
			return BreakerType.Value == 'Legit'
		end,
		Tooltip = 'Chance that each mining hit is sent'
	})
	CombatOnly = Breaker:CreateToggle({
		Name = 'Only while in combat',
		Darker = true,
		Visible = function()
			return BreakerType.Value == 'Legit'
		end,
		Tooltip = 'Only applies Break Chance during fights'
	})
	Angle = Breaker:CreateSlider({
		Name = 'Max angle',
		Min = 1,
		Max = 360,
		Default = 120,
		Darker = true,
		Visible = function()
			return BreakerType.Value == 'Legit'
		end,
		Tooltip = 'How far from your view a block can be'
	})
	Range = Breaker:CreateSlider({
		Name = 'Break range',
		Min = 1,
		Max = 18,
		Default = 18,
		Suffix = 'studs',
		Tooltip = 'How far away a block can be mined'
	})
	UpdateRate = Breaker:CreateSlider({
		Name = 'Update rate',
		Min = 1,
		Max = 120,
		Default = 60,
		Suffix = 'hz'
	})
	Custom = Breaker:CreateTextList({
		Name = 'Custom',
		Placeholder = 'block name',
		Tooltip = 'Extra blocks to mine when in range'
	})
	Bed = Breaker:CreateToggle({
		Name = 'Break Bed',
		Default = true
	})
	Animation = Breaker:CreateToggle({
		Name = 'Animation',
		Tooltip = 'Plays the mining swing'
	})
	SelfBreak = Breaker:CreateToggle({
		Name = 'Self Break',
		Tooltip = 'Also mines your own blocks'
	})
	AutoTool = Breaker:CreateToggle({
		Name = 'Auto Tool',
		Default = true,
		Tooltip = 'Uses the best tool you own for each block'
	})
	LimitItem = Breaker:CreateToggle({
		Name = 'Limit to items',
		Tooltip = 'Only works while holding the item it uses'
	})
	Breaker:CreateToggle({
		Name = 'Show target',
		Default = true,
		Function = function(callback)
			if callback then
				box = Instance.new('BoxHandleAdornment')
				box.AlwaysOnTop = true
				box.ZIndex = 0
				box.Color3 = Color3.fromRGB(255, 80, 80)
				box.Transparency = 0.6
				box.Parent = vape.gui
			elseif box then
				box:Destroy()
				box = nil
			end
		end
	})
end)

run(function()
	local AntiBedBreak
	local Targets
	local Mode
	local Range
	local WoolOnly
	local lastHit = 0
	local pending = {}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	local ORDER = {'Wool$', '^Wood Plank$', '^Stone Brick$', '^Blastproof Ceramic$', '^Obsidian$'}

	local function blockName(count)
		for i, pattern in ORDER do
			if WoolOnly.Enabled and i > 1 then break end
			for item, amount in store.inventory do
				if amount >= count and item:find(pattern) and bedfight.Blocks:FindFirstChild(item) then
					return item
				end
			end
		end
	end

	local function lodged(root, placed)
		overlap.FilterDescendantsInstances = {placed}
		return workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, -0.4, 0), Vector3.new(1.6, 4.6, 1.6), overlap)
	end

	local function enemies(body)
		return store.targets({
			Origin = body,
			Range = Range.Value + 4,
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Limit = 6
		})
	end

	local function mine(body, placed)
		local from = body + Vector3.new(0, 1.5, 0)
		local best, bestDistance
		for _, ent in enemies(body) do
			for _, part in lodged(ent.RootPart, placed) do
				local object = part.Parent:IsA('Model') and part.Parent or part
				local kind = object.Parent and object.Parent.Name
				local distance = (part.Position - body).Magnitude
				if kind and distance <= Range.Value and (not bestDistance or distance < bestDistance) and getTool(kind) then
					best, bestDistance = {Object = object, Part = part, Kind = kind}, distance
				end
			end
		end
		if not best then return false end
		local tool = getTool(best.Kind)
		if tick() - lastHit < (bedfight.MiningData[tool].Cooldown or 0.3) then return true end
		lastHit = tick()
		equipServer(tool, 'AntiBedBreak')
		fireRemote('MineBlock', tool, best.Object, snap(best.Part.Position), from, (best.Part.Position - from).Unit)
		return true
	end

	local function suffocate(body, placed)
		local now = tick()
		for _, ent in enemies(body) do
			if #lodged(ent.RootPart, placed) == 0 then continue end
			local legs = snap(ent.RootPart.Position - Vector3.new(0, 1.5, 0))
			local cells = {}
			for _, cell in {legs, legs + Vector3.new(0, 3, 0)} do
				if (pending[cell] or 0) < now and (cell - body).Magnitude <= Range.Value then
					local _, info = store.buildable(cell)
					if info and not info.Collided and not info.InsideAntiBuild then
						table.insert(cells, cell)
					end
				end
			end
			local name = #cells > 0 and blockName(#cells)
			if name then
				equipServer(name, 'AntiBedBreak')
				for _, cell in cells do
					store.placeBlock(name, cell)
					pending[cell] = now + math.clamp(lplr:GetNetworkPing() * 2 + 0.3, 0.4, 1.2)
				end
				return true
			end
		end
		return false
	end

	AntiBedBreak = vape.Categories.World:CreateModule({
		Name = 'AntiBedBreak',
		Function = function(callback)
			if callback then
				local busy = false
				repeat
					local acted = false
					local placed = workspace:FindFirstChild('PlayersBlocksContainer')
					if placed and canFight() and inMatch() then
						local body = realRoot().Position
						if Mode.Value == 'Mine' then
							acted = mine(body, placed)
						else
							acted = suffocate(body, placed)
						end
					end
					for cell, untilAt in pending do
						if untilAt < tick() then
							pending[cell] = nil
						end
					end
					if busy and not acted then
						syncTool('AntiBedBreak')
					end
					busy = acted
					task.wait(0.05)
				until not AntiBedBreak.Enabled
			else
				table.clear(pending)
				syncTool('AntiBedBreak')
			end
		end,
		ExtraText = function()
			return Mode.Value
		end,
		Tooltip = 'Stops enemies hiding from your hits inside blocks'
	})
	Targets = AntiBedBreak:CreateTargets({Players = true})
	Mode = AntiBedBreak:CreateDropdown({
		Name = 'Mode',
		List = {'Mine', 'Suffocate'},
		Function = function(val)
			if WoolOnly then
				WoolOnly.Object.Visible = val == 'Suffocate'
			end
		end,
		Tooltip = 'Mine - mines the blocks they stand in\nSuffocate - fills the space they stand in'
	})
	Range = AntiBedBreak:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 18,
		Default = 18,
		Suffix = 'studs',
		Tooltip = 'How far away a block can be mined'
	})
	WoolOnly = AntiBedBreak:CreateToggle({
		Name = 'Wool only',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'Only uses wool'
	})
end)

run(function()
	local BedAssist
	local TNT
	local TNTRange
	local Fireball
	local FireballRange
	local DefenceCheck
	local LimitItem
	local tntAt, shotAt, searchAt = 0, 0, 0
	local busyUntil = 0
	local TNT_ITEMS = {'TNT', 'Mega TNT'}
	local TNT_WAIT = 4
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	local bedRay = RaycastParams.new()
	bedRay.FilterType = Enum.RaycastFilterType.Include

	local function enemyBed(part)
		local beds = workspace:FindFirstChild('BedsContainer')
		local model = part
		while model and model.Parent ~= beds do
			model = model.Parent
		end
		if model and model:GetAttribute('Team') ~= lplr.Team.Name then
			return model, model:FindFirstChild('BedHitbox')
		end
	end

	local function covered(hitbox)
		local placed = workspace:FindFirstChild('PlayersBlocksContainer')
		if not placed then return false end
		overlap.FilterDescendantsInstances = {placed}
		return #workspace:GetPartBoundsInBox(hitbox.CFrame, hitbox.Size + Vector3.new(3, 3, 3), overlap) > 0
	end

	local function tntItem()
		local held = heldName()
		for _, name in TNT_ITEMS do
			if (getItem(name) or 0) > 0 and (not LimitItem.Enabled or held == name) then
				return name
			end
		end
	end

	local function tntCell(hitbox, body)
		local centre = snap(hitbox.Position)
		local cells = {}
		for x = -3, 3 do
			for y = -1, 3 do
				for z = -3, 3 do
					local cell = centre + Vector3.new(x * 3, y * 3, z * 3)
					if (cell - body).Magnitude <= TNTRange.Value then
						table.insert(cells, {cell, (cell - hitbox.Position).Magnitude})
					end
				end
			end
		end
		table.sort(cells, function(a, b)
			return a[2] < b[2]
		end)
		for i = 1, math.min(#cells, 40) do
			local ok, info = store.buildable(cells[i][1])
			if ok and not info.Collided then
				return cells[i][1]
			end
		end
	end

	local function placeTNT(body)
		if tick() - tntAt < TNT_WAIT or tick() - searchAt < 0.5 then return false end
		local name = tntItem()
		local beds = name and workspace:FindFirstChild('BedsContainer')
		if beds then
			searchAt = tick()
		end
		for _, bed in beds and beds:GetChildren() or {} do
			local hitbox = bed:FindFirstChild('BedHitbox')
			if not hitbox or bed:GetAttribute('Team') == lplr.Team.Name then continue end
			if (hitbox.Position - body).Magnitude > TNTRange.Value + 6 then continue end
			if DefenceCheck.Enabled and not covered(hitbox) then continue end
			local cell = tntCell(hitbox, body)
			if cell then
				tntAt = tick()
				equipServer(name, 'BedAssist')
				store.placeBlock(name, cell)
				return true
			end
		end
		return false
	end

	local function launch(meta, projectile, origin, velocity)
		local container = workspace:FindFirstChild('ProjectilesContainer')
		if not container then return nil end
		local shot = bedfight.ProjectilesController.new(nil, velocity, meta)
		shot:AddProjectile(meta.Projectile or projectile)
		shot.ProjectileRoot.CFrame = CFrame.lookAlong(origin, velocity.Unit)
		shot.UpdatedVelocity = velocity
		shot.Projectile.Parent = container
		return shot:Play()
	end

	local function throwFireball()
		if (getItem('Fireball') or 0) <= 0 or (LimitItem.Enabled and heldName() ~= 'Fireball') then return false end
		local data = bedfight.RangedData.Fireball
		local projectile = data and (data.Projectile or (data.ProjectileOrder and data.ProjectileOrder[1])) or 'Fireball'
		local meta = bedfight.ProjectilesData[projectile]
		if not (meta and meta.Speed) or tick() - shotAt < math.max(data.Cooldown or 0.55, 0.3) then return false end
		local beds = workspace:FindFirstChild('BedsContainer')
		if not beds then return false end
		bedRay.FilterDescendantsInstances = {beds}
		local mouse = inputService:GetMouseLocation()
		local ray = gameCamera:ViewportPointToRay(mouse.X, mouse.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * (FireballRange.Value + 20), bedRay)
		local bed, hitbox = hit and enemyBed(hit.Instance)
		if not (bed and hitbox) then return false end
		if DefenceCheck.Enabled and not covered(hitbox) then return false end
		local origin = bedfight.Ranged.GetFireOrigin(realRoot(), data.Offset)
		local point = hit.Position
		local distance = (point - origin).Magnitude
		if distance > FireballRange.Value or distance < 1 then return false end
		local speed = meta.Speed.Max
		local gravity = meta.Gravity and math.abs(meta.Gravity.Y) or 0
		local t = distance / speed
		local velocity = (point + Vector3.new(0, gravity * t * t / 2, 0) - origin).Unit * speed
		local ok, id = pcall(launch, meta, projectile, origin, velocity)
		if not (ok and id) then return false end
		shotAt = tick()
		equipServer('Fireball', 'BedAssist')
		fireRemote('ShootProjectile', id, 'Fireball', velocity.Unit, velocity, CFrame.lookAt(gameCamera.CFrame.Position, point))
		return true
	end

	BedAssist = vape.Categories.World:CreateModule({
		Name = 'BedAssist',
		Function = function(callback)
			if callback then
				repeat
					if canFight() and inMatch() then
						local body = realRoot().Position
						local acted = false
						if TNT.Enabled then
							acted = placeTNT(body)
						end
						if not acted and Fireball.Enabled then
							acted = throwFireball()
						end
						if acted then
							busyUntil = tick() + 0.4
						end
					end
					if busyUntil ~= 0 and tick() > busyUntil then
						busyUntil = 0
						syncTool('BedAssist')
					end
					task.wait(0.05)
				until not BedAssist.Enabled
			else
				busyUntil = 0
				syncTool('BedAssist')
			end
		end,
		Tooltip = 'Uses TNT and fireballs on enemy beds'
	})
	TNT = BedAssist:CreateGroup({
		Name = 'TNT',
		Default = true,
		Tooltip = 'Places TNT against an enemy bed in range'
	})
	TNTRange = TNT:CreateSlider({
		Name = 'TNT range',
		Min = 1,
		Max = 60,
		Default = 18,
		Suffix = 'studs',
		Darker = true,
		Tooltip = 'How far away a block can be placed'
	})
	Fireball = BedAssist:CreateGroup({
		Name = 'Fireball',
		Default = true,
		Tooltip = 'Throws a fireball when you aim at an enemy bed'
	})
	FireballRange = Fireball:CreateSlider({
		Name = 'Fireball range',
		Min = 5,
		Max = 150,
		Default = 60,
		Suffix = 'studs',
		Darker = true
	})
	DefenceCheck = BedAssist:CreateToggle({
		Name = 'Bed Defence Check',
		Default = true,
		Tooltip = 'Only goes ahead when blocks are actually covering the bed'
	})
	LimitItem = BedAssist:CreateToggle({
		Name = 'Limit to items',
		Tooltip = 'Only works while holding the item it uses'
	})
end)

run(function()
	local InfiniteBedDefence
	local Layers
	local Order
	local STRONG = {'^Obsidian$', '^Blastproof Ceramic$', '^Stone Brick$', '^Wood Plank$', 'Wool$'}
	local RETRY = 1.5
	local STUCK, STUCK_RETRY = 4, 10

	local function stock()
		local counts, ranks = {}, {}
		for name, count in store.inventory do
			if count > 0 and bedfight.Blocks:FindFirstChild(name) then
				for i, pattern in STRONG do
					if name:find(pattern) then
						counts[name], ranks[name] = count, i
						break
					end
				end
			end
		end
		return counts, ranks
	end

	local function pickBlock(counts, ranks)
		local best
		for name, count in counts do
			if count > 0 then
				local better = not best
				if best then
					if Order.Value == 'Most first' then
						better = count > counts[best]
					elseif Order.Value == 'Strongest first' then
						better = ranks[name] < ranks[best]
					else
						better = ranks[name] > ranks[best]
					end
				end
				if better then best = name end
			end
		end
		return best
	end

	local function ownBed()
		local container = workspace:FindFirstChild('BedsContainer')
		local team = lplr.Team and lplr.Team.Name
		if not (container and team) then return end
		for _, bed in container:GetChildren() do
			local hitbox = bed:GetAttribute('Team') == team and bed:FindFirstChild('BedHitbox')
			if hitbox then return bed, hitbox end
		end
	end

	local function plan(hitbox, layers)
		local size = hitbox.Size
		local beds = {snap(hitbox.Position)}
		if math.max(size.X, size.Z) > 4 then
			local axis = size.X >= size.Z and hitbox.CFrame.RightVector or hitbox.CFrame.LookVector
			beds = {snap(hitbox.Position + axis * 1.5), snap(hitbox.Position - axis * 1.5)}
		end
		local base = beds[1].Y
		local cells, rings, seen = {}, {}, {}
		for _, bed in beds do
			seen[tostring(bed)] = true
		end
		for layer = 1, layers do
			rings[layer] = {}
		end
		for _, bed in beds do
			for dx = -layers, layers do
				for dy = 0, layers do
					for dz = -layers, layers do
						local cell = bed + Vector3.new(dx, dy, dz) * 3
						local key = tostring(cell)
						if not seen[key] and cell.Y >= base then
							local steps = math.huge
							for _, other in beds do
								local d = (cell - other) / 3
								steps = math.min(steps, math.round(math.abs(d.X) + math.abs(d.Y) + math.abs(d.Z)))
							end
							if steps <= layers then
								seen[key] = true
								cells[key] = {Cell = cell, Layer = steps}
								table.insert(rings[steps], key)
							end
						end
					end
				end
			end
		end
		for _, ring in rings do
			table.sort(ring, function(a, b)
				local ca, cb = cells[a].Cell, cells[b].Cell
				if ca.Y ~= cb.Y then return ca.Y < cb.Y end
				return a < b
			end)
		end
		return cells, rings
	end

	local function isOpen(cell)
		local _, info = store.buildable(cell)
		return info and not info.Collided and not info.InsideAntiBuild and info.InBounds ~= false
	end

	InfiniteBedDefence = vape.Categories.World:CreateModule({
		Name = 'InfiniteBedDefence',
		Function = function(callback)
			if not callback then
				syncTool('InfiniteBedDefence')
				return
			end
			local cells, rings, planned = {}, {}, nil
			local sent, tries, committed, warned = {}, {}, {}, {}
			local lastPlace, told = 0, false

			local function ready()
				return canFight() and inMatch()
			end

			local function stuck(key)
				return (tries[key] or 0) >= STUCK
			end

			local function pending(key)
				local s = sent[key]
				return s ~= nil and tick() - s.At < (stuck(key) and STUCK_RETRY or RETRY)
			end

			local function place(list, counts, ranks)
				local equipped
				for _, key in list do
					local block = pickBlock(counts, ranks)
					if not block then
						if not told then
							told = true
							notif('InfiniteBedDefence', 'You have no blocks left to patch your bed defence with.', 4, 'warning')
						end
						return
					end
					if equipped ~= block then
						equipped = block
						equipServer(block, 'InfiniteBedDefence')
					end
					if store.placeBlock(block, cells[key].Cell) then
						told = false
						counts[block] -= 1
						sent[key] = {At = tick(), Block = block}
						tries[key] = (tries[key] or 0) + 1
						lastPlace = tick()
					end
				end
			end

			local function scan()
				local counts, ranks = stock()
				local work, spare, inner = {}, 0, true
				for layer = 1, #rings do
					local open, need, waiting = {}, 0, 0
					for _, key in rings[layer] do
						if not committed[layer] and not inner then break end
						if isOpen(cells[key].Cell) then
							if pending(key) then
								local block = sent[key].Block
								if counts[block] then
									counts[block] = math.max(counts[block] - 1, 0)
								end
								if not stuck(key) then
									waiting += 1
								end
							else
								table.insert(open, key)
								if not stuck(key) then
									need += 1
								end
							end
						else
							sent[key], tries[key] = nil, nil
						end
					end
					if not committed[layer] then
						if not inner then break end
						spare = 0
						for _, count in counts do
							spare += count
						end
						for _, key in work do
							if not stuck(key) then
								spare -= 1
							end
						end
						if need > spare then
							if not warned[layer] then
								warned[layer] = true
								notif('InfiniteBedDefence', string.format('Layer %d needs %d blocks and you have %d. It starts once you have enough.', layer, need, math.max(spare, 0)), 5, 'warning')
							end
							break
						end
						committed[layer], warned[layer] = true, nil
					end
					for _, key in open do
						table.insert(work, key)
					end
					inner = inner and need == 0 and waiting == 0
				end
				if #work > 0 then
					place(work, counts, ranks)
				end
			end

			local function watch(container)
				InfiniteBedDefence:Clean(container.DescendantRemoving:Connect(function(part)
					if not part:IsA('BasePart') or not ready() then return end
					local key = tostring(snap(part.Position))
					local data = cells[key]
					if data and committed[data.Layer] then
						sent[key] = nil
						place({key}, stock())
					end
				end))
			end
			local placed = workspace:FindFirstChild('PlayersBlocksContainer')
			if placed then
				watch(placed)
			else
				InfiniteBedDefence:Clean(workspace.ChildAdded:Connect(function(child)
					if child.Name == 'PlayersBlocksContainer' then
						watch(child)
					end
				end))
			end

			repeat
				if ready() then
					local _, hitbox = ownBed()
					if hitbox then
						local key = tostring(hitbox.Position)..Layers.Value
						if planned ~= key then
							planned = key
							cells, rings = plan(hitbox, Layers.Value)
							table.clear(sent)
							table.clear(tries)
							table.clear(committed)
							table.clear(warned)
						end
						scan()
					else
						planned, cells, rings = nil, {}, {}
						table.clear(committed)
					end
				end
				if lastPlace > 0 and tick() - lastPlace > 0.4 then
					lastPlace = 0
					syncTool('InfiniteBedDefence')
				end
				task.wait(0.5)
			until not InfiniteBedDefence.Enabled
		end,
		Tooltip = 'Covers your bed in blocks from anywhere and repairs them when broken'
	})
	Layers = InfiniteBedDefence:CreateSlider({
		Name = 'Layers',
		Min = 1,
		Max = 4,
		Default = 2,
		Tooltip = 'How many layers of blocks to build'
	})
	Order = InfiniteBedDefence:CreateDropdown({
		Name = 'Blocks',
		List = {'Strongest first', 'Cheapest first', 'Most first'},
		Default = 'Strongest first',
		Tooltip = 'Which of your blocks to use first'
	})
end)
