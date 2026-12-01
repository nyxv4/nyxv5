run(function()
	local httpService         = httpService
	local playersService      = playersService
	local replicatedStorage   = replicatedStorage
	local runService          = runService
	local inputService        = inputService
	local tweenService        = tweenService
	local collectionService   = collectionService
	local guiService          = guiService
	local teleportService     = game:GetService('TeleportService')
	local obj                 = debug
	local currentCamera       = gameCamera
	local localPlayer         = lplr
	local entity              = entitylib
	local getfontbounds       = getfontsize
	local getvapeasset        = getcustomasset

	local replayModule      = nil
	local sampleRateSlider  = nil
	local saveOnEndToggle   = nil
	local replayDropdown    = nil
	local playbackSpeedSlider = nil
	local freeCameraToggle  = nil
	local cameraSpeedSlider = nil
	local recordEntitiesToggle = nil
	local animationsToggle  = nil
	local armorToggle       = nil
	local damageEffectsToggle = nil
	local soundsToggle      = nil
	local soundVolumeSlider = nil
	local infoUiToggle      = nil
	local gameHealthBarToggle = nil
	local updateModeDropdown  = nil
	local loadAvatarsToggle   = nil

	local currentReplay = nil
	local replayGui     = nil
	local freeCamera    = nil
	local recorder      = nil
	local originalPlayAudio = nil
	local recordAccumulator = 0
	local muteRecording = false
	local originalMatchState = nil

	local ITEM_LOOKUP      = {}
	local LOADOUT_LOOKUP   = {}
	local ARMOR_LOOKUP     = {}
	local ANIM_LOOKUP      = {}
	local SOUND_LOOKUP     = {}
	local DAMAGE_TYPE_LOOKUP = {}

	local rigCache      = setmetatable({}, {__mode = "k"})
	local rigRetryAt    = setmetatable({}, {__mode = "k"})
	local npcNames      = setmetatable({}, {__mode = "k"})
	local dropIds       = setmetatable({}, {__mode = "k"})
	local digWatchers   = {}
	local dropPositions = {}
	local nextDropId    = 0
	local nextNpcIndex  = 0

	local FRAME_STRIDE = 13
	local HEADER_STRIDE = 8
	local ANIM_STRIDE = 4
	local SOUND_STRIDE = 5
	local DAMAGE_STRIDE = 6
	local DROP_STRIDE = 7
	local HOTBAR_STRIDE = 19
	local BLOCK_STRIDE = 6
	local WORLD_STRIDE = 8

	local WORLD_OFFSET = Vector3.new(0, 1500, 0)

	local frameAccumulator = 0

	local PLAYBACK_UPDATE_MODES = { "PreRender", "Heartbeat", "RenderStepped", "PreSimulation" }

	if not isfolder("ElevateV4/replays") then
		makefolder("ElevateV4/replays")
	end

	local DEFAULT_ANIMATIONS = {
		Idle = "rbxassetid://507766666",
		Walk = "rbxassetid://507777826",
		Run  = "rbxassetid://507767714",
		Fall = "rbxassetid://507767968",
	}

	local RIG_BONE_GROUPS = {
		Head          = 1,
		UpperTorso    = 2,
		LowerTorso    = 2,
		LeftUpperArm  = 3,
		LeftLowerArm  = 3,
		LeftHand      = 3,
		RightUpperArm = 4,
		RightLowerArm = 4,
		RightHand     = 4,
		LeftUpperLeg  = 5,
		LeftLowerLeg  = 5,
		LeftFoot      = 5,
		RightUpperLeg = 6,
		RightLowerLeg = 6,
		RightFoot     = 6,
	}

	local BODY_COLOR_PROPS = {
		"HeadColor3",
		"TorsoColor3",
		"LeftArmColor3",
		"RightArmColor3",
		"LeftLegColor3",
		"RightLegColor3",
	}

	local COLOR_LOOKUP = {
		{ "white",   Color3.fromRGB(236, 236, 236) },
		{ "black",   Color3.fromRGB(38,  38,  42)  },
		{ "grey",    Color3.fromRGB(130, 130, 134) },
		{ "gray",    Color3.fromRGB(130, 130, 134) },
		{ "red",     Color3.fromRGB(196, 62,  56)  },
		{ "orange",  Color3.fromRGB(226, 132, 48)  },
		{ "yellow",  Color3.fromRGB(226, 202, 62)  },
		{ "lime",    Color3.fromRGB(140, 210, 70)  },
		{ "green",   Color3.fromRGB(84,  158, 74)  },
		{ "cyan",    Color3.fromRGB(78,  190, 196) },
		{ "blue",    Color3.fromRGB(66,  112, 196) },
		{ "purple",  Color3.fromRGB(134, 78,  186) },
		{ "magenta", Color3.fromRGB(196, 84,  168) },
		{ "pink",    Color3.fromRGB(226, 148, 186) },
		{ "brown",   Color3.fromRGB(122, 84,  56)  },
		{ "wood",    Color3.fromRGB(158, 116, 74)  },
		{ "plank",   Color3.fromRGB(168, 128, 82)  },
		{ "sand",    Color3.fromRGB(214, 198, 146) },
		{ "stone",   Color3.fromRGB(126, 126, 130) },
		{ "marble",  Color3.fromRGB(214, 212, 206) },
		{ "obsidian",Color3.fromRGB(52,  44,  68)  },
		{ "ice",     Color3.fromRGB(170, 210, 232) },
		{ "glass",   Color3.fromRGB(198, 222, 232) },
		{ "grass",   Color3.fromRGB(96,  158, 72)  },
		{ "dirt",    Color3.fromRGB(122, 92,  62)  },
		{ "gold",    Color3.fromRGB(226, 186, 68)  },
		{ "iron",    Color3.fromRGB(186, 186, 190) },
		{ "emerald", Color3.fromRGB(72,  196, 118) },
		{ "diamond", Color3.fromRGB(110, 214, 220) },
	}

	local function materialToColor(name, fallback)
		local lower = tostring(name):lower()

		for _, entry in COLOR_LOOKUP do
			if lower:find(entry[1], 1, true) then
				return entry[2]
			end
		end

		return fallback
	end

	local function colorToRgb(color)
		return {
			math.floor(color.R * 255),
			math.floor(color.G * 255),
			math.floor(color.B * 255),
		}
	end

	local function round1(value) return math.floor(value * 10 + 0.5) / 10 end
	local function round2(value) return math.floor(value * 100 + 0.5) / 100 end
	local function round3(value) return math.floor(value * 1000 + 0.5) / 1000 end

	local function getMatchStartTime()
		local gameState = bedwars.Store:getState().Game
		gameState = gameState and gameState.startTime or 0
		return gameState > 0 and gameState or 0
	end

	local function buildMatchId(timestamp)
		return (("%* %*"):format(
			tostring(game.JobId):gsub("%-", ""):sub(1, 8),
			os.date("%Y-%m-%d %H-%M", timestamp > 0 and timestamp or os.time())
		))
	end

	local function matchTimestamp(name)
		local match = name:match("(%d%d%d%d%-%d%d%-%d%d %d%d%-%d%d)")
		if match then
			return match
		end
		local num = tonumber(name:match("_(%d+)%-"))
		return num and os.date("%Y-%m-%d %H-%M", num) or ""
	end

	local function internString(container, cache, value)
		local id = cache[value]

		if not id then
			table.insert(container, value)
			id = #container
			cache[value] = id
		end

		return id
	end

	local function internItem(name)
		return internString(ITEM_LOOKUP, LOADOUT_LOOKUP, name)
	end

	local function currentRecordTime()
		return round3(os.clock() - recorder.Start)
	end

	local function getBlockHealth(part)
		local blockPosition = part:GetAttribute("BlockPosition")

		if not blockPosition and part:IsA("BasePart") then
			local ok, result = pcall(bedwars.BlockController.getBlockPosition, bedwars.BlockController, part.Position)
			blockPosition = ok and result or nil
		end

		if blockPosition then
			local ok, result = pcall(function()
				return bedwars.BlockController:getStore():getBlockData(blockPosition)
			end)

			ok = ok and result and (result:GetAttribute("1") or result:GetAttribute("Health"))
			if ok then
				return ok
			end
		end

		return part:GetAttribute("Health") or 0
	end

	local function internLoadout(plr)
		local inventory = plr == localPlayer and store.inventory.inventory or store.inventories[plr] or {}
		local items     = {}
		local rawItems  = inventory.items or {}

		for _, item in rawItems do
			if item.itemType then
				table.insert(items, { item.itemType, item.amount or 1 })
			end
		end

		table.sort(items, function(a, b)
			return a[1] < b[1]
		end)

		local parts = {}
		for _, item in items do
			table.insert(parts, ("%*:%*"):format(item[1], item[2]))
		end

		local key = table.concat(parts, ",")
		local id  = LOADOUT_LOOKUP[key]

		if not id then
			local flattened = {}
			for _, item in items do
				table.insert(flattened, internItem(item[1]))
				table.insert(flattened, item[2])
			end

			table.insert(recorder.Loadouts, flattened)
			id = #recorder.Loadouts
			LOADOUT_LOOKUP[key] = id
		end

		return id
	end

	local function detectNpcModel(character, fallback)
		local assets = replicatedStorage:FindFirstChild("Assets")
		assets = assets and assets:FindFirstChild("Misc")
		if not assets then
			return nil
		end

		if fallback and assets:FindFirstChild(fallback.Name) then
			return fallback.Name
		end

		local stripped = character.Name:gsub(" ", "")
		return assets:FindFirstChild(stripped) and stripped or nil
	end

	local function findNpcRig(character, rootPart)
		local cached = rigCache[character]
		local parent = cached and cached.Parent

		if parent then
			parent = (cached:GetPivot().Position - rootPart.Position).Magnitude <= 3
		end

		if parent then
			return cached
		end

		local now = os.clock()
		if (rigRetryAt[character] or 0) > now then
			return nil
		end
		rigRetryAt[character] = now + 1
		local bestDistance = 3
		local bestRig      = nil

		for _, child in workspace:GetChildren() do
			if child ~= character and child:IsA("Model") and child:FindFirstChildWhichIsA("AnimationController") then
				local distance = (child:GetPivot().Position - rootPart.Position).Magnitude

				if distance < bestDistance then
					bestDistance = distance
					bestRig      = child
				end
			end
		end

		rigCache[character] = bestRig
		return bestRig
	end

	local function captureBodyColors(character)
		local bodyColors = character:FindFirstChildWhichIsA("BodyColors")
		if not bodyColors then
			return nil
		end
		local colors = {}

		for _, prop in BODY_COLOR_PROPS do
			table.insert(colors, colorToRgb(bodyColors[prop]))
		end

		return colors
	end

	local function internArmor(character)
		local pieces = {}

		for i = 0, 2 do
			local value = character:FindFirstChild(("ArmorInvItem_%*"):format(i))
			value = value and value.Value
			table.insert(pieces, internItem(value and value.Name or ""))
		end

		local key = table.concat(pieces, ",")
		local id  = ARMOR_LOOKUP[key]

		if not id then
			table.insert(recorder.Armors, pieces)
			id = #recorder.Armors
			ARMOR_LOOKUP[key] = id
		end

		return id
	end

	local function clearDigWatches()
		for _, watch in digWatchers do
			watch.Connection:Disconnect()
		end
		table.clear(digWatchers)
	end

	local function pushAnim(entry, playing, animId, speed)
		if not recorder then
			return
		end
		table.insert(entry.Anims, currentRecordTime())
		table.insert(entry.Anims, playing)
		table.insert(entry.Anims, internString(recorder.AnimIds, ANIM_LOOKUP, animId))
		table.insert(entry.Anims, round2(speed))
	end

	local function bindAnimator(character, entry, npcRig)
		local rig     = npcRig or character
		local humanoid = rig and (rig:FindFirstChildWhichIsA("Humanoid") or rig:FindFirstChildWhichIsA("AnimationController"))
		humanoid = humanoid and humanoid:FindFirstChildWhichIsA("Animator")
		local existing = digWatchers[character]

		if not humanoid or existing and existing.Animator == humanoid then
			return
		end

		if existing then
			existing.Connection:Disconnect()
		end

		digWatchers[character] = {
			Animator   = humanoid,
			Connection = humanoid.AnimationPlayed:Connect(function(anim)
				local animId = recorder and animationsToggle.Enabled and anim.Animation and anim.Animation.AnimationId or ""
				if animId == "" then
					return
				end
				pushAnim(entry, 1, animId, anim.Speed)

				anim.Stopped:Once(function()
					pushAnim(entry, 0, animId, anim.Speed)
				end)
			end),
		}
	end

	local function captureSound(soundId, opts)
		if not recorder or not soundsToggle.Enabled or muteRecording or type(soundId) ~= "string" then
			return
		end
		opts = type(opts) == "table" and opts or {}
		local position = typeof(opts.position) == "Vector3" and opts.position or nil
		local stream = recorder.SoundStream
		table.insert(stream, currentRecordTime())
		table.insert(stream, internString(recorder.SoundIds, SOUND_LOOKUP, soundId))
		table.insert(stream, position and round2(position.X) or 0)
		table.insert(stream, position and round2(position.Y) or 0)
		table.insert(stream, position and round2(position.Z) or 0)
		table.insert(stream, round2(opts.volumeMultiplier or 1))
		table.insert(stream, position and 1 or 0)
	end

	local function captureDamage(payload)
		if not recorder or not damageEffectsToggle.Enabled or payload.disableDamageHighlight then
			return
		end
		local entityInstance = payload.entityInstance
		if typeof(entityInstance) ~= "Instance" then
			return
		end
		local owner = playersService:GetPlayerFromCharacter(entityInstance)
		local entry = recorder.Tracks[owner and owner.Name or npcNames[entityInstance] or ""]
		if not entry then
			return
		end
		entry.Hits = entry.Hits or {}
		table.insert(entry.Hits, currentRecordTime())
		table.insert(entry.Hits, round1(payload.damage or 0))
		table.insert(entry.Hits, internString(recorder.DamageTypes, DAMAGE_TYPE_LOOKUP, tostring(payload.damageType or "")))
	end

	local function captureDrop(action, dropId, itemName, cframe)
		local drops = recorder.Drops
		table.insert(drops, currentRecordTime())
		table.insert(drops, action)
		table.insert(drops, dropId)
		table.insert(drops, itemName and internItem(itemName) or 1)
		table.insert(drops, cframe and round2(cframe.X) or 0)
		table.insert(drops, cframe and round2(cframe.Y) or 0)
		table.insert(drops, cframe and round2(cframe.Z) or 0)
		table.insert(drops, cframe and round2(math.deg(select(2, cframe:ToOrientation()))) or 0)
	end

	local function captureItemDrops()
		local itemDrops = workspace:FindFirstChild("ItemDrops")
		if not itemDrops then
			return
		end
		local live = {}

		for _, part in itemDrops:GetChildren() do
			if part:IsA("BasePart") then
				local id = dropIds[part]

				if not id then
					nextDropId += 1
					id = nextDropId
					dropIds[part] = id
				end

				live[id] = true
				local cframe = part.CFrame
				local last   = dropPositions[id]

				if not last or (last - cframe.Position).Magnitude > 0.2 then
					dropPositions[id] = cframe.Position
					captureDrop(1, id, part.Name, cframe)
				end
			end
		end

		for id in dropPositions do
			if not live[id] then
				dropPositions[id] = nil
				captureDrop(0, id)
			end
		end
	end

	local function captureFrame()
		local timestamp = currentRecordTime()

		if recorder.StartTime == 0 then
			local matchStart = getMatchStartTime()

			if matchStart > 0 then
				recorder.StartTime = matchStart
				recorder.MatchId   = buildMatchId(matchStart)
			end
		end

		local function captureEntity(ent)
			if not ent.RootPart or not ent.Character then
				return
			end
			local player = ent.Player
			local isNpc  = not player
			if isNpc and not recordEntitiesToggle.Enabled then
				return
			end
			local name = player and player.Name or npcNames[ent.Character]

			if not name then
				nextNpcIndex += 1
				name = ("%* #%*"):format(ent.Character.Name, nextNpcIndex)
				npcNames[ent.Character] = name
			end

			isNpc = isNpc and findNpcRig(ent.Character, ent.RootPart) or nil
			local track = recorder.Tracks[name]

			if not track then
				local color = entity.getEntityColor(ent) or Color3.new(1, 1, 1)

				track = {
					UserId   = player and player.UserId or 0,
					NPC      = player == nil or nil,
					Model    = player == nil and detectNpcModel(ent.Character, isNpc) or nil,
				}

				track.Color     = colorToRgb(color)
				track.MaxHealth = round1(ent.MaxHealth or 100)
				track.Rig       = captureBodyColors(ent.Character)
				track.Data      = {}
				track.Anims     = {}
				recorder.Tracks[name] = track
			end

			bindAnimator(ent.Character, track, isNpc)
			local data = track.Data
			if #data >= FRAME_STRIDE and data[#data - FRAME_STRIDE - 1] == timestamp then
				return
			end
			local hand = player == localPlayer and store.hand

			if not hand then
				hand = (player and store.inventories[player] or {}).hand
			end

			local heldName = hand and hand.tool and hand.tool.Name or ""
			local cframe   = ent.RootPart.CFrame
			local pitch, yaw = (isNpc and isNpc:GetPivot() or cframe):ToOrientation()
			local velocity = ent.RootPart.AssemblyLinearVelocity
			table.insert(data, timestamp)
			table.insert(data, round2(cframe.X))
			table.insert(data, round2(cframe.Y))
			table.insert(data, round2(cframe.Z))
			table.insert(data, round2(math.deg(yaw)))
			table.insert(data, round2(math.deg(pitch)))
			table.insert(data, round2(velocity.X))
			table.insert(data, round2(velocity.Y))
			table.insert(data, round2(velocity.Z))
			table.insert(data, round1(ent.Health))
			table.insert(data, internItem(heldName))
			table.insert(data, internLoadout(player))
			table.insert(data, internArmor(ent.Character))
			local inventory = player == localPlayer and store.inventory or store.inventories[player]
			inventory = inventory and inventory.hotbar
			if not inventory then
				return
			end
			track.Hotbar = track.Hotbar or {}
			local hotbar    = track.Hotbar
			local changed   = #hotbar < HOTBAR_STRIDE
			local newSlots  = {}

			for i = 1, 9 do
				local item = inventory[i] and inventory[i].item
				table.insert(newSlots, item and internItem(item.itemType) or 0)
				table.insert(newSlots, item and round1(item.amount or 1) or 0)

				if not changed and (hotbar[#hotbar - HOTBAR_STRIDE - 1 + i * 2 - 1] ~= newSlots[i * 2 - 1]
					or hotbar[#hotbar - HOTBAR_STRIDE - 1 + i * 2] ~= newSlots[i * 2]) then
					changed = true
				end
			end

			if changed then
				table.insert(hotbar, timestamp)

				for _, slot in newSlots do
					table.insert(hotbar, slot)
				end
			end
		end

		if entity.isAlive then
			captureEntity(entity.character)
		end

		for _, ent in entity.List do
			captureEntity(ent)
		end

		captureItemDrops()

		if recorder.Beds then
			for _, bed in collectionService:GetTagged("bed") do
				local bedEntry = recorder.Beds[tostring(bed:GetAttribute("Id") or bed:GetAttribute("id") or bed.Name)]

				if bedEntry and bedEntry.Data[#bedEntry.Data - 3] ~= timestamp then
					table.insert(bedEntry.Data, timestamp)
					table.insert(bedEntry.Data, round1(getBlockHealth(bed)))
					table.insert(bedEntry.Data, round1(bed:GetAttribute("MaxHealth") or 1))
					table.insert(bedEntry.Data, round1(bed:GetAttribute("BedPlatingAmount") or 0))
				end
			end
		end
	end

	local function resetRecorder()
		local matchStart = getMatchStartTime()

		recorder = {
			Version     = 2,
			Stride      = FRAME_STRIDE,
			MatchId     = buildMatchId(matchStart),
			StartTime   = matchStart,
			JobId       = game.JobId,
			Map         = store.map and store.map.Name or "Unknown",
			Queue       = store.queueType,
			Date        = os.time(),
			Rate        = sampleRateSlider.Value,
			Items       = { "" },
			AnimIds     = {},
			SoundIds    = {},
			DamageTypes = {},
			Tracks      = {},
			Blocks      = {},
			Drops       = {},
			Loadouts    = {},
			Armors      = {},
			Events      = {},
			SoundStream = {},
			Start       = os.clock(),
		}

		clearDigWatches()
		table.clear(ITEM_LOOKUP)
		table.clear(LOADOUT_LOOKUP)
		table.clear(ARMOR_LOOKUP)
		table.clear(ANIM_LOOKUP)
		table.clear(SOUND_LOOKUP)
		table.clear(DAMAGE_TYPE_LOOKUP)
		table.clear(dropPositions)
		ITEM_LOOKUP[""] = 1
	end

	local function captureWorld()
		local map = workspace:FindFirstChild("Map")
		map = map and map:FindFirstChild("Worlds")
		map = map and map:GetChildren()[1]
		local blocks = map and map:FindFirstChild("Blocks")
		if not blocks then
			return
		end
		local palette     = {}
		local paletteIds  = {}
		local world       = {}

		local function capturePart(part)
			local variant = ""

			pcall(function()
				variant = part.MaterialVariant
			end)

			local key = ("%*|%*|%*|%*|%*|%*"):format(
				part.Name, part.BrickColor.Number, part.Material.Name, variant, part.Transparency, part.ClassName
			)
			local id  = paletteIds[key]

			if not id then
				table.insert(palette, {
					part.Name,
					math.floor(part.Color.R * 255),
					math.floor(part.Color.G * 255),
					math.floor(part.Color.B * 255),
					part.Material.Name,
					variant,
					round2(part.Transparency),
					part.ClassName,
				})
				id = #palette
				paletteIds[key] = id
			end

			table.insert(world, round1(part.Position.X))
			table.insert(world, round1(part.Position.Y))
			table.insert(world, round1(part.Position.Z))
			table.insert(world, round3(part.Size.X))
			table.insert(world, round3(part.Size.Y))
			table.insert(world, round3(part.Size.Z))
			table.insert(world, id)
			local yaw, pitch, roll = part.CFrame:ToEulerAnglesYXZ()
			table.insert(
				world,
				math.round(math.deg(yaw) / 90) % 4 * 16
					+ math.round(math.deg(pitch) / 90) % 4 * 4
					+ math.round(math.deg(roll) / 90) % 4
			)
		end

		for _, part in blocks:GetChildren() do
			if part:IsA("BasePart") then
				capturePart(part)

				for _, child in part:GetChildren() do
					if child:IsA("BasePart") and child.Transparency < 1 then
						capturePart(child)
					end
				end
			end
		end

		local props = {}

		local function captureProp(kind, name, cframe)
			table.insert(props, kind)
			table.insert(props, internItem(name))

			for _, v in { cframe:GetComponents() } do
				table.insert(props, round1(v))
			end
		end

		for _, tag in { "chest", "team-crate" } do
			for _, inst in collectionService:GetTagged(tag) do
				captureProp(1, inst.Name, inst:IsA("BasePart") and inst.CFrame or inst:GetPivot())
			end
		end

		recorder.Beds = {}

		for _, bed in collectionService:GetTagged("bed") do
			local id = tostring(bed:GetAttribute("Id") or bed:GetAttribute("id") or bed.Name)
			local cframe = bed:IsA("BasePart") and bed.CFrame or bed:GetPivot()
			local comps = {}

			for _, v in { cframe:GetComponents() } do
				table.insert(comps, round1(v))
			end

			local colors = {}

			if bed:IsA("BasePart") then
				colors.Root = colorToRgb(bed.Color)
			end

			for _, child in bed:GetDescendants() do
				if child:IsA("BasePart") then
					colors[child.Name] = colorToRgb(child.Color)
				end
			end

			local teamId = bed:GetAttribute("TeamId") or tonumber(id:match("^(%d+)"))
			local teams  = bedwars.Store:getState().Game.teams or {}
			local teamName = ""

			for _, team in teams do
				if type(team) == "table" and tostring(team.id) == tostring(teamId) then
					teamName = tostring(team.name)
				end
			end

			recorder.Beds[id] = { Name = bed.Name, Team = teamName, Colors = colors, CFrame = comps, Data = {} }
		end

		recorder.World     = world
		recorder.Props     = props
		recorder.Palette   = palette
		recorder.MapStride = WORLD_STRIDE

		if recorder.Map == "Unknown" then
			recorder.Map = map.Name
		end
	end

	local function nameOf(value)
		if typeof(value) == "Instance" then
			return value.Name
		end

		if typeof(value) == "string" then
			return value
		end

		if type(value) == "table" then
			return tostring(value.Name or value.name or value.displayName or "")
		end

		return ""
	end

	local function pushEvent(text)
		if not recorder or text == "" then
			return
		end
		table.insert(recorder.Events, currentRecordTime())
		table.insert(recorder.Events, text)
	end

	local function pushBlock(action, position, itemName)
		if not recorder or typeof(position) ~= "Vector3" then
			return
		end
		local blocks = recorder.Blocks
		table.insert(blocks, currentRecordTime())
		table.insert(blocks, action)
		table.insert(blocks, position.X)
		table.insert(blocks, position.Y)
		table.insert(blocks, position.Z)
		table.insert(blocks, internItem(itemName or ""))
	end

	local function saveReplay()
		if not recorder or not next(recorder.Tracks) then
			return nil
		end
		local mapPrefix = tostring(recorder.Map):match("^([^_]+)_")
		local filename  = ("%*%*.json"):format(mapPrefix and mapPrefix .. "_" or "", recorder.MatchId)

		return pcall(function()
			writefile(("%*/%*"):format("ElevateV4/replays", filename), httpService:JSONEncode(recorder))
		end) and filename or nil
	end

	local function refreshReplayList()
		local files = {}

		for _, path in listfiles("ElevateV4/replays") do
			local name = path:match("([^/\\]+)$")

			if name and name:sub(-5) == ".json" then
				table.insert(files, name)
			end
		end

		table.sort(files, function(a, b)
			local ta = matchTimestamp(a)
			local tb = matchTimestamp(b)
			if ta ~= tb then
				return ta > tb
			end
			return a > b
		end)

		if #files == 0 then
			table.insert(files, "None")
		end

		replayDropdown:Change(files)
		return files
	end

	local color = Color3.fromRGB

	local BAR_STYLES = {
		Health = {
			Icon     = "BED_HEALTH_ICON",
			Tint     = Color3.fromRGB(53, 238, 49),
			Gradient = ColorSequence.new(Color3.fromRGB(33, 161, 45), color(53, 238, 49)),
		},
		Plating = {
			Icon     = "BED_PLATING_ICON",
			Tint     = Color3.fromRGB(88, 213, 253),
			Gradient = ColorSequence.new(Color3.fromRGB(59, 125, 196), color(88, 213, 253)),
		},
	}

	local function buildBar(parent, style, size, position)
		local container = Instance.new("Frame")
		container.Name = "BarContainer"
		container.Size = size
		container.Position = position
		container.BackgroundTransparency = 1
		container.Parent = parent
		local wrapper = Instance.new("Frame")
		wrapper.Name = "BarWrapper"
		wrapper.Size = UDim2.fromScale(0.88, 1)
		wrapper.AnchorPoint = Vector2.new(0, 0.5)
		wrapper.Position = UDim2.fromScale(0, 0.5)
		wrapper.BackgroundTransparency = 1
		wrapper.Parent = container
		local progressContainer = Instance.new("Frame")
		progressContainer.Name = "ProgressBarContainer"
		progressContainer.Size = UDim2.fromScale(1, 0.8)
		progressContainer.AnchorPoint = Vector2.new(0, 0.5)
		progressContainer.Position = UDim2.fromScale(0, 0.5)
		progressContainer.BackgroundTransparency = 1
		progressContainer.Parent = wrapper
		local background = Instance.new("Frame")
		background.Name = "ProgressBarBackground"
		background.Size = UDim2.fromScale(1, 1)
		background.BackgroundColor3 = Color3.new()
		background.BorderSizePixel = 0
		background.Parent = progressContainer
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.1)
		corner.Parent = background
		local fill = Instance.new("Frame")
		fill.Name = "ProgressBar"
		fill.Size = UDim2.fromScale(1, 1)
		fill.AnchorPoint = Vector2.new(0, 0.5)
		fill.Position = UDim2.fromScale(0, 0.5)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		fill.BorderSizePixel = 0
		fill.Parent = background
		local fillCorner = Instance.new("UICorner")
		fillCorner.CornerRadius = UDim.new(0.1)
		fillCorner.Parent = fill
		local gradient = Instance.new("UIGradient")
		gradient.Color = style.Gradient
		gradient.Parent = fill
		local highlight = Instance.new("Frame")
		highlight.Name = "BarHighlight"
		highlight.Size = UDim2.new(1, -2, 1, -4)
		highlight.AnchorPoint = Vector2.new(0, 0.5)
		highlight.Position = UDim2.fromScale(0, 0.5)
		highlight.BackgroundTransparency = 1
		highlight.ZIndex = 4
		highlight.Parent = fill
		local highlightCorner = Instance.new("UICorner")
		highlightCorner.CornerRadius = UDim.new(0.1)
		highlightCorner.Parent = highlight
		local stroke = Instance.new("UIStroke")
		stroke.Transparency = 0.55
		stroke.Thickness = 2
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Parent = highlight
		local icon = Instance.new("ImageLabel")
		icon.Name = "BarIcon"
		icon.Size = UDim2.fromScale(1, 1)
		icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0, 0.5)
		icon.BackgroundTransparency = 1
		icon.Image = bedwars.ImageList[style.Icon] or ""
		icon.ImageColor3 = style.Tint
		icon.ZIndex = 6
		icon.Parent = container
		return fill
	end

	local function createRig(name, color3)
		local model = Instance.new("Model")
		model.Name = ("Replay_%*"):format(name)
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Size = Vector3.new(2, 5, 1)
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = false
		body.Material = Enum.Material.SmoothPlastic
		body.Color = color3
		body.TopSurface = Enum.SurfaceType.Smooth
		body.BottomSurface = Enum.SurfaceType.Smooth
		body.Parent = model
		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.fromOffset(200, 66)
		billboard.StudsOffset = Vector3.new(0, 3.9, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = body
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = uipallet.Main
		frame.BackgroundTransparency = 0.1
		frame.BorderSizePixel = 0
		frame.Parent = billboard
		local frameCorner = Instance.new("UICorner")
		frameCorner.CornerRadius = UDim.new(0, 5)
		frameCorner.Parent = frame
		local frameStroke = Instance.new("UIStroke")
		frameStroke.Color = color.Light(uipallet.Main, 0.034)
		frameStroke.Parent = frame
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(0.48, 0, 0, 14)
		nameLabel.Position = UDim2.fromOffset(7, 4)
		nameLabel.BackgroundTransparency = 1
		nameLabel.TextColor3 = uipallet.Text
		nameLabel.TextSize = 12
		nameLabel.FontFace = uipallet.Font
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Text = name
		nameLabel.Parent = frame
		local healthBackground = Instance.new("Frame")
		healthBackground.Size = UDim2.new(1, -156, 0, 10)
		healthBackground.Position = UDim2.fromOffset(104, 7)
		healthBackground.BackgroundColor3 = color.Dark(uipallet.Main, 0.02)
		healthBackground.BorderSizePixel = 0
		healthBackground.Parent = frame
		local healthCorner = Instance.new("UICorner")
		healthCorner.CornerRadius = UDim.new(1, 0)
		healthCorner.Parent = healthBackground
		local healthStroke = Instance.new("UIStroke")
		healthStroke.Color = color.Light(uipallet.Main, 0.04)
		healthStroke.Parent = healthBackground
		local healthPadding = Instance.new("UIPadding")
		healthPadding.PaddingTop = UDim.new(0, 2)
		healthPadding.PaddingBottom = UDim.new(0, 2)
		healthPadding.PaddingLeft = UDim.new(0, 2)
		healthPadding.PaddingRight = UDim.new(0, 2)
		healthPadding.Parent = healthBackground
		local healthFill = Instance.new("Frame")
		healthFill.Size = UDim2.fromScale(1, 1)
		healthFill.BackgroundColor3 = Color3.fromRGB(126, 211, 90)
		healthFill.BorderSizePixel = 0
		healthFill.Parent = healthBackground
		local healthFillCorner = Instance.new("UICorner")
		healthFillCorner.CornerRadius = UDim.new(1, 0)
		healthFillCorner.Parent = healthFill
		local healthText = Instance.new("TextLabel")
		healthText.Size = UDim2.fromOffset(30, 12)
		healthText.AnchorPoint = Vector2.new(1, 0)
		healthText.Position = UDim2.new(1, -8, 0, 6)
		healthText.BackgroundTransparency = 1
		healthText.TextColor3 = color.Dark(uipallet.Text, 0.1)
		healthText.TextSize = 11
		healthText.FontFace = uipallet.Font
		healthText.TextXAlignment = Enum.TextXAlignment.Right
		healthText.Text = "100"
		healthText.Parent = frame
		local iconRow = Instance.new("Frame")
		iconRow.Size = UDim2.new(1, -14, 0, 24)
		iconRow.Position = UDim2.fromOffset(7, 21)
		iconRow.BackgroundTransparency = 1
		iconRow.Parent = frame
		local iconLayout = Instance.new("UIListLayout")
		iconLayout.FillDirection = Enum.FillDirection.Horizontal
		iconLayout.SortOrder = Enum.SortOrder.LayoutOrder
		iconLayout.Padding = UDim.new(0, 3)
		iconLayout.Parent = iconRow
		local heldLabel = Instance.new("TextLabel")
		heldLabel.Size = UDim2.new(1, -14, 0, 13)
		heldLabel.Position = UDim2.fromOffset(7, 48)
		heldLabel.BackgroundTransparency = 1
		heldLabel.TextColor3 = color.Dark(uipallet.Text, 0.16)
		heldLabel.TextSize = 11
		heldLabel.FontFace = uipallet.Font
		heldLabel.TextXAlignment = Enum.TextXAlignment.Left
		heldLabel.Text = ""
		heldLabel.Parent = frame
		model.Parent = workspace
		billboard.Enabled = infoUiToggle.Enabled

		if gameHealthBarToggle.Enabled then
			healthBackground.Visible = false
			healthFill = buildBar(frame, BAR_STYLES.Health, healthBackground.Size, healthBackground.Position)
		end

		return {
			Model      = model,
			Body       = body,
			Info       = billboard,
			NameLabel  = nameLabel,
			HealthFill = healthFill,
			HealthText = healthText,
			Icons      = iconRow,
			HeldLabel  = heldLabel,
			IconPool   = {},
			Playing    = {},
			AnimSpeeds = {},
			ArmorPieces = {},
		}
	end

	local function refreshLoadout(entry, loadoutId, items)
		if entry.LoadoutId == loadoutId then
			return
		end
		entry.LoadoutId = loadoutId

		for _, icon in entry.IconPool do
			icon.Frame:Destroy()
		end

		table.clear(entry.IconPool)
		if type(loadoutId) ~= "table" then
			return
		end
		local armor, weapons, rest = {}, {}, {}

		for i = 1, #loadoutId - 1, 2 do
			local itemName = items[loadoutId[i]]
			local meta     = itemName and bedwars.ItemMeta[itemName] or nil

			if meta and meta.image then
				local entryData = { Type = itemName, Amount = loadoutId[i + 1], Image = meta.image }

				if meta.armor then
					table.insert(armor, entryData)
				elseif meta.sword or meta.breakBlock then
					table.insert(weapons, entryData)
				elseif meta.projectileSource or entryData.Amount > 1 then
					table.insert(rest, entryData)
				end
			end
		end

		local order = 0

		for _, group in { armor, weapons, rest } do
			for _, entryData in group do
				if order >= 7 then
					break
				end
				order += 1
				local frame = Instance.new("Frame")
				frame.Size = UDim2.fromOffset(24, 24)
				frame.BackgroundColor3 = color.Dark(uipallet.Main, 0.02)
				frame.BorderSizePixel = 0
				frame.LayoutOrder = order
				frame.Parent = entry.Icons
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 4)
				corner.Parent = frame
				local stroke = Instance.new("UIStroke")
				stroke.Color = color.Light(uipallet.Main, 0.04)
				stroke.Parent = frame
				local image = Instance.new("ImageLabel")
				image.Size = UDim2.fromOffset(18, 18)
				image.Position = UDim2.fromOffset(3, 3)
				image.BackgroundTransparency = 1
				image.Image = entryData.Image
				image.Parent = frame

				if entryData.Amount > 1 then
					local amount = Instance.new("TextLabel")
					amount.Size = UDim2.fromOffset(22, 10)
					amount.Position = UDim2.fromOffset(0, 13)
					amount.BackgroundTransparency = 1
					amount.TextColor3 = uipallet.Text
					amount.TextStrokeTransparency = 0.4
					amount.TextSize = 10
					amount.FontFace = uipallet.Font
					amount.TextXAlignment = Enum.TextXAlignment.Right
					amount.Text = tostring(entryData.Amount)
					amount.Parent = frame
				end

				table.insert(entry.IconPool, { Frame = frame })
			end
		end
	end

	local itemLookupCache = {}

	local function getItemHandle(itemName)
		local cached = itemLookupCache[itemName]
		if cached ~= nil then
			return cached
		end
		local items = replicatedStorage:FindFirstChild("Items")
		items = items and items:FindFirstChild(itemName)
		items = items and items:FindFirstChild("Handle")

		if items and items:IsA("BasePart") then
			local data = { Color = items.Color, Material = items.Material, Textures = {} }

			for _, child in items:GetChildren() do
				if child:IsA("Texture") then
					table.insert(data.Textures, child)
				end
			end

			cached = data
		else
			cached = false
		end

		itemLookupCache[itemName] = cached
		return cached
	end

	local materialLookup = {}
	for _, mat in Enum.Material:GetEnumItems() do
		materialLookup[mat.Name] = mat
	end

	local specialClasses = { CornerWedgePart = true, WedgePart = true, TrussPart = true }

	local function applyLook(part, itemName, color3, materialName, materialVariant, transparency)
		if materialLookup[materialName] then
			part.Color = color3
			part.Material = materialLookup[materialName]
			part.MaterialVariant = materialVariant or ""
			part.Transparency = transparency or 0
			return
		end

		local data = getItemHandle(itemName)

		if not data then
			part.Color = materialToColor(itemName, color3)
			part.Material = Enum.Material.SmoothPlastic
			return
		end

		part.Color = data.Color
		part.Material = data.Material

		for _, texture in data.Textures do
			texture:Clone().Parent = part
		end
	end

	local function buildWorld(replayData)
		local world   = replayData.World
		local palette = replayData.Palette
		if type(world) ~= "table" or type(palette) ~= "table" then
			return nil, 0
		end
		local folder = Instance.new("Folder")
		folder.Name = "ReplayWorld"
		folder.Parent = workspace
		currentReplay.World = folder
		local looks = {}

		for _, entry in palette do
			if not looks[entry[1]] then
				looks[entry[1]] = entry
			end
		end

		replayData.Looks = looks
		local stride = replayData.MapStride or 7
		local count  = 0
		local minBound = Vector3.new(9e9, 9e9, 9e9)
		local maxBound = Vector3.new(-9e9, -9e9, -9e9)

		for i = 1, #world - stride - 1, stride do
			local entry = palette[world[i + 6]]

			if entry then
				local instance = Instance.new(specialClasses[entry[8]] and entry[8] or "Part")
				instance.Name = tostring(entry[1])
				instance.Anchored = true
				instance.CanCollide = false
				instance.CanQuery = false
				instance.Size = Vector3.new(world[i + 3], world[i + 4], world[i + 5])
				local rotation = stride > 7 and world[i + 7] or 0
				instance.CFrame = CFrame.new(Vector3.new(world[i], world[i + 1], world[i + 2]) + WORLD_OFFSET)
					* CFrame.fromEulerAnglesYXZ(
						math.rad(math.floor(rotation / 16) * 90),
						math.rad(math.floor(rotation / 4) % 4 * 90),
						math.rad(rotation % 4 * 90)
					)
				instance.TopSurface = Enum.SurfaceType.Smooth
				instance.BottomSurface = Enum.SurfaceType.Smooth
				applyLook(instance, entry[1], Color3.fromRGB(entry[2], entry[3], entry[4]), entry[5], entry[6], entry[7])
				instance.Parent = folder
				count += 1
				minBound = minBound:Min(instance.Position)
				maxBound = maxBound:Max(instance.Position)
			end

			if count % 250 == 0 then
				task.wait()
				if not currentReplay then
					folder:Destroy()
					return nil, 0
				end
			end
		end

		local props = replayData.Props
		local assets = replicatedStorage:FindFirstChild("Assets")
		assets = assets and assets:FindFirstChild("Blocks")

		if type(props) == "table" then
			for i = 1, #props - 13, 14 do
				local kind = props[i]
				local name = replayData.Items[props[i + 1]] or ""
				local cframe = CFrame.new(
					props[i + 2], props[i + 3], props[i + 4],
					props[i + 5], props[i + 6], props[i + 7],
					props[i + 8], props[i + 9], props[i + 10],
					props[i + 11], props[i + 12], props[i + 13]
				) + WORLD_OFFSET
				local asset = kind == 1 and assets and assets:FindFirstChild(name) or nil

				if asset then
					local clone = asset:Clone()

					for _, child in clone:GetDescendants() do
						if child:IsA("BasePart") then
							child.Anchored = true
							child.CanCollide = false
							child.CanQuery = false
						elseif child:IsA("BaseScript") then
							child:Destroy()
						end
					end

					clone.Parent = folder
					clone:PivotTo(cframe)
				else
					local part = Instance.new("Part")
					part.Name = name
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.Size = kind == 2 and Vector3.one or Vector3.new(3, 3, 3)
					part.CFrame = cframe
					applyLook(part, name, Color3.fromRGB(200, 200, 200))
					part.Parent = folder
				end

				count += 1
			end
		end

		if count == 0 then
			return folder, 0
		end
		return folder, count, (minBound + maxBound) * 0.5, (maxBound - minBound).Magnitude
	end

	local function updateHeldItem(entry, heldName)
		if entry.HeldName == heldName then
			return
		end
		entry.HeldName = heldName

		if entry.Held then
			entry.Held:Destroy()
			entry.Held = nil
		end

		if heldName == "" then
			return
		end
		local items = replicatedStorage:FindFirstChild("Items")
		items = items and items:FindFirstChild(heldName)
		items = items and items:FindFirstChild("Handle")
		if not items then
			return
		end
		local clone = items:Clone()
		clone.Name = "HeldItem"
		clone.CanCollide = false
		clone.CanQuery = false
		clone.Massless = true

		for _, child in clone:GetChildren() do
			if child:IsA("TouchTransmitter") or child:IsA("BaseScript") then
				child:Destroy()
			end
		end

		local avatar = entry.Avatar
		local rightHand = avatar and (avatar:FindFirstChild("RightHand") or avatar:FindFirstChild("Right Arm"))

		if rightHand then
			local grip      = rightHand:FindFirstChild("RightGripAttachment")
			local itemGrip  = clone:FindFirstChild("RightGripAttachment")
			clone.Anchored = false
			local weld = Instance.new("Weld")
			weld.Part0 = rightHand
			weld.Part1 = clone
			weld.C0 = grip and grip.CFrame or CFrame.new(0, -0.15, 0)
			weld.C1 = itemGrip and itemGrip.CFrame or CFrame.new()
			weld.Parent = clone
			clone.Parent = avatar
		else
			clone.Anchored = true
			entry.HeldOffset = CFrame.new(1.4, -0.4, -(math.max(clone.Size.X, clone.Size.Y, clone.Size.Z) * 0.25))
				* CFrame.Angles(-1.7453292519943295, 0, 0.17453292519943295)
			clone.Parent = entry.Model
		end

		entry.Held = clone
	end

	local function isRigComplete(character)
		return character and character:FindFirstChild("UpperTorso") and character:FindFirstChild("HumanoidRootPart") and true or false
	end

	local function safeClone(inst)
		local archivable = inst.Archivable
		inst.Archivable = true
		local clone = inst:Clone()
		inst.Archivable = archivable
		return clone
	end

	local function buildAvatarFromCharacter(name)
		local playerChar = playersService:FindFirstChild(name)
		playerChar = playerChar and playerChar.Character
		local complete = isRigComplete(playerChar)
		local isFallback = not complete

		if isFallback then
			playerChar = isRigComplete(localPlayer.Character) and localPlayer.Character or nil

			if not playerChar then
				for _, plr in playersService:GetPlayers() do
					if isRigComplete(plr.Character) then
						playerChar = plr.Character
						break
					end
				end
			end
		end

		if not playerChar then
			return nil, false
		end
		local clone = safeClone(playerChar)
		if not clone then
			return nil, false
		end

		for _, child in clone:GetDescendants() do
			if child:IsA("Tool")
				or child:IsA("ObjectValue")
				or child:IsA("BillboardGui")
				or child:IsA("ParticleEmitter")
				or child:IsA("Highlight")
				or child:IsA("ForceField")
				or child:IsA("Accessory") and bedwars.ItemMeta[child.Name]
				or not complete and (child:IsA("Accessory") or child.Name == "3DClothing") then
				child:Destroy()
			end
		end

		if isFallback then
			for _, child in clone:GetDescendants() do
				if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
					child.Transparency = 0
					child.LocalTransparencyModifier = 0
				end
			end
		end

		return clone, complete
	end

	local function applyBodyColors(character, colors)
		local bodyColors = character:FindFirstChildWhichIsA("BodyColors")

		for boneName, group in RIG_BONE_GROUPS do
			local bone  = character:FindFirstChild(boneName)
			local color = colors[group]

			if bone and color then
				bone.Color = Color3.fromRGB(color[1], color[2], color[3])

				if bodyColors then
					bodyColors[BODY_COLOR_PROPS[group]] = bone.Color
				end
			end
		end
	end

	local function buildAvatarFromModel(entry, modelName)
		local assets = replicatedStorage:FindFirstChild("Assets")
		assets = assets and assets:FindFirstChild("Misc")
		assets = assets and assets:FindFirstChild(modelName)
		if not entry or not entry.Model or not assets then
			return
		end
		local clone = assets:Clone()
		local root   = clone:FindFirstChild("RootPart") or clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
		if not root then
			clone:Destroy()
			return
		end

		for _, child in clone:GetDescendants() do
			if child:IsA("BaseScript") then
				child:Destroy()
			end
		end

		local weldedParts = {}

		for _, child in clone:GetDescendants() do
			if child:IsA("Motor6D") and child.Part1 then
				weldedParts[child.Part1] = true
			end
		end

		for _, child in clone:GetDescendants() do
			if child:IsA("BasePart") then
				child.CanCollide = false
				child.CanQuery   = false
				child.Massless   = true
				child.Anchored   = child == root

				if child ~= root and not weldedParts[child] then
					local constraint = Instance.new("WeldConstraint")
					constraint.Part0 = root
					constraint.Part1 = child
					constraint.Parent = root
				end
			end
		end

		local humanoid = clone:FindFirstChildWhichIsA("Humanoid") or clone:FindFirstChildWhichIsA("AnimationController")

		if not humanoid then
			humanoid = Instance.new("AnimationController")
			humanoid.Parent = clone
		end

		local animator = humanoid:FindFirstChildWhichIsA("Animator")

		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end

		entry.Animator = animator
		entry.Anims    = entry.Anims or {}
		clone.PrimaryPart = root
		clone.Name = "Avatar"
		clone.Parent = entry.Model
		entry.Avatar = clone
	end

	local function buildAvatarFromUserId(entry, name, userId, rigData, npc)
		if not entry then
			return
		end

		task.spawn(function()
			local avatar   = nil
			local complete = false

			if rigData then
				avatar, complete = buildAvatarFromCharacter(name)
			end

			if avatar then
				if not complete then
					applyBodyColors(avatar, rigData)
				end
			else
				if npc then
					return
				end

				if not userId or userId <= 0 then
					local plr = playersService:FindFirstChild(name)

					if plr then
						userId = plr.UserId
					else
						local ok, result = pcall(function()
							return playersService:GetUserIdFromNameAsync(name)
						end)

						userId = ok and result or nil
					end
				end

				if not userId or not currentReplay then
					return
				end
				local ok

				ok, avatar = pcall(function()
					return playersService:CreateHumanoidModelFromUserId(userId)
				end)

				if not ok or not avatar then
					return
				end
			end

			if not currentReplay or not entry.Model then
				avatar:Destroy()
				return
			end
			local humanoidRootPart = avatar:FindFirstChild("HumanoidRootPart")

			for _, child in avatar:GetDescendants() do
				if child:IsA("BasePart") then
					child.CanCollide = false
					child.CanQuery   = false
					child.Massless   = true
				elseif child:IsA("BaseScript") then
					child:Destroy()
				end
			end

			avatar.PrimaryPart = humanoidRootPart or avatar.PrimaryPart
			avatar.Name = "Avatar"
			avatar.Parent = entry.Model

			for _, child in avatar:GetDescendants() do
				if child:IsA("AnimationConstraint") and child.Attachment0 and child.Attachment1 then
					local motor = Instance.new("Motor6D")
					motor.Name = child.Name
					motor.Part0 = child.Attachment0.Parent
					motor.Part1 = child.Attachment1.Parent
					motor.C0 = child.Attachment0.CFrame
					motor.C1 = child.Attachment1.CFrame
					motor.Parent = child.Attachment1.Parent
					child:Destroy()
				end
			end

			for _, child in avatar:GetDescendants() do
				if child:IsA("RigidConstraint") and child:FindFirstAncestorWhichIsA("Accessory")
					and child.Attachment0 and child.Attachment1 then
					local weld = Instance.new("Weld")
					weld.Name = "AccessoryWeld"
					weld.Part0 = child.Attachment1.Parent
					weld.Part1 = child.Attachment0.Parent
					weld.C0 = child.Attachment1.CFrame
					weld.C1 = child.Attachment0.CFrame
					weld.Parent = child.Attachment0.Parent
				end
			end

			for _, child in avatar:GetDescendants() do
				if child:IsA("BallSocketConstraint") or child:IsA("RigidConstraint") then
					child:Destroy()
				end
			end

			local humanoid = avatar:FindFirstChildWhichIsA("Humanoid")

			if humanoid then
				humanoid.DisplayName = ""
				humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

				for _, state in {
					Enum.HumanoidStateType.FallingDown,
					Enum.HumanoidStateType.Ragdoll,
					Enum.HumanoidStateType.Physics,
				} do
					pcall(humanoid.SetStateEnabled, humanoid, state, false)
				end

				local animator = humanoid:FindFirstChildWhichIsA("Animator")

				if not animator then
					animator = Instance.new("Animator")
					animator.Parent = humanoid
				end

				entry.Animator = animator
				entry.Anims    = {}

				for stateName, assetId in DEFAULT_ANIMATIONS do
					local animation = Instance.new("Animation")
					animation.AnimationId = assetId
					local ok, result = pcall(animator.LoadAnimation, animator, animation)

					if ok and result then
						result.Looped   = true
						result.Priority = Enum.AnimationPriority.Core
						entry.Anims[stateName] = result
					end
				end
			end

			if humanoidRootPart then
				humanoidRootPart.Anchored = true
			end

			local neck = avatar:FindFirstChild("Neck", true)

			if neck and neck:IsA("Motor6D") then
				entry.Neck     = neck
				entry.NeckBase = neck.C0
			end

			entry.Avatar = avatar
			entry.Body.Transparency = 1

			if entry.Held then
				entry.Held:Destroy()
				entry.Held = nil
			end

			entry.HeldName = nil
			entry.ArmorId  = nil
		end)
	end

	local function formatTime(seconds)
		local s = math.max(math.floor(seconds), 0)
		return string.format("%d:%02d", s // 60, s % 60)
	end

	local function refreshTimeline()
		if not replayGui or not currentReplay then
			return
		end
		local duration = math.max(currentReplay.Duration, 0.01)
		replayGui.Fill.Size = UDim2.fromScale(math.clamp(currentReplay.Clock / duration, 0, 1), 1)
		replayGui.Knob.Position = UDim2.new(math.clamp(currentReplay.Clock / duration, 0, 1), 0, 0.5, 0)
		replayGui.Time.Text = ("%* / %*"):format(formatTime(currentReplay.Clock), formatTime(duration))
		replayGui.PlayLabel.Text = currentReplay.Paused and "▶" or "❚❚"
	end

	local function createTextButton(parent, text, width, layoutOrder)
		local button = Instance.new("TextButton")
		button.Size = UDim2.fromOffset(width, 28)
		button.LayoutOrder = layoutOrder
		button.BackgroundColor3 = color.Dark(uipallet.Main, 0.02)
		button.BorderSizePixel = 0
		button.AutoButtonColor = false
		button.Text = text
		button.TextColor3 = color.Dark(uipallet.Text, 0.1)
		button.TextSize = 12
		button.FontFace = uipallet.Font
		button.Parent = parent
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = button
		local stroke = Instance.new("UIStroke")
		stroke.Color = color.Light(uipallet.Main, 0.04)
		stroke.Parent = button

		button.MouseEnter:Connect(function()
			tweenService:Tween(button, uipallet.Tween, { BackgroundColor3 = color.Light(uipallet.Main, 0.034) })
		end)

		button.MouseLeave:Connect(function()
			tweenService:Tween(button, uipallet.Tween, { BackgroundColor3 = color.Dark(uipallet.Main, 0.02) })
		end)

		return button
	end

	local function destroyTimeline()
		if not replayGui then
			return
		end
		replayGui.Gui:Destroy()
		replayGui = nil
	end

	local hiddenGuis        = setmetatable({}, { __mode = "k" })
	local guiHideConnection = nil
	local hotbarTemplate    = nil

	local function toggleGuis(visible)
		if not visible then
			if guiHideConnection then
				guiHideConnection:Disconnect()
				guiHideConnection = nil
			end

			for gui, enabled in hiddenGuis do
				if gui.Parent then
					gui.Enabled = enabled
				end
			end

			table.clear(hiddenGuis)
			return
		end

		local function tryHide(child)
			if not child:IsA("ScreenGui")
				or child == vape.gui
				or child.Name == "ReplayTimeline"
				or child.Name == "hotbar"
				or hiddenGuis[child] ~= nil then
				return
			end
			hiddenGuis[child] = child.Enabled
			child.Enabled = false
		end

		for _, child in localPlayer.PlayerGui:GetChildren() do
			tryHide(child)
		end

		guiHideConnection = localPlayer.PlayerGui.ChildAdded:Connect(tryHide)
	end

	local function buildTimeline()
		destroyTimeline()
		local screenGui = Instance.new("ScreenGui")
		screenGui.Name = "ReplayTimeline"
		screenGui.ResetOnSpawn = false
		screenGui.IgnoreGuiInset = true
		screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		screenGui.DisplayOrder = 50
		screenGui.Parent = localPlayer.PlayerGui
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromOffset(540, 94)
		frame.Position = UDim2.new(0.5, -270, 1, -240)
		frame.BackgroundColor3 = uipallet.Main
		frame.BorderSizePixel = 0
		frame.Parent = screenGui
		local frameCorner = Instance.new("UICorner")
		frameCorner.CornerRadius = UDim.new(0, 5)
		frameCorner.Parent = frame
		local frameStroke = Instance.new("UIStroke")
		frameStroke.Color = color.Light(uipallet.Main, 0.034)
		frameStroke.Parent = frame
		local titleLabel = Instance.new("TextLabel")
		titleLabel.Size = UDim2.new(1, -10, 0, 20)
		titleLabel.Position = UDim2.fromOffset(10, 4)
		titleLabel.BackgroundTransparency = 1
		titleLabel.TextColor3 = uipallet.Text
		titleLabel.TextSize = 13
		titleLabel.FontFace = uipallet.Font
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		titleLabel.Text = "Replay"
		titleLabel.Parent = frame
		local divider = Instance.new("Frame")
		divider.Size = UDim2.new(1, 0, 0, 1)
		divider.Position = UDim2.fromOffset(0, 26)
		divider.BackgroundColor3 = color.Light(uipallet.Main, 0.04)
		divider.BorderSizePixel = 0
		divider.Parent = frame
		local seekBar = Instance.new("TextButton")
		seekBar.Size = UDim2.new(1, -24, 0, 8)
		seekBar.Position = UDim2.fromOffset(12, 36)
		seekBar.BackgroundColor3 = color.Dark(uipallet.Main, 0.02)
		seekBar.BorderSizePixel = 0
		seekBar.Text = ""
		seekBar.AutoButtonColor = false
		seekBar.Parent = frame
		local seekCorner = Instance.new("UICorner")
		seekCorner.CornerRadius = UDim.new(1, 0)
		seekCorner.Parent = seekBar
		local seekStroke = Instance.new("UIStroke")
		seekStroke.Color = color.Light(uipallet.Main, 0.04)
		seekStroke.Parent = seekBar
		local seekFill = Instance.new("Frame")
		seekFill.Size = UDim2.fromScale(0, 1)
		seekFill.BackgroundColor3 = Color3.fromRGB(126, 211, 90)
		seekFill.BorderSizePixel = 0
		seekFill.Parent = seekBar
		local fillCorner = Instance.new("UICorner")
		fillCorner.CornerRadius = UDim.new(1, 0)
		fillCorner.Parent = seekFill
		local seekKnob = Instance.new("Frame")
		seekKnob.Size = UDim2.fromOffset(12, 12)
		seekKnob.AnchorPoint = Vector2.new(0.5, 0.5)
		seekKnob.Position = UDim2.fromScale(0, 0.5)
		seekKnob.BackgroundColor3 = uipallet.Text
		seekKnob.BorderSizePixel = 0
		seekKnob.Parent = seekBar
		local knobCorner = Instance.new("UICorner")
		knobCorner.CornerRadius = UDim.new(1, 0)
		knobCorner.Parent = seekKnob
		local controls = Instance.new("Frame")
		controls.Size = UDim2.new(1, -24, 0, 30)
		controls.Position = UDim2.fromOffset(12, 54)
		controls.BackgroundTransparency = 1
		controls.Parent = frame
		local controlsLayout = Instance.new("UIListLayout")
		controlsLayout.FillDirection = Enum.FillDirection.Horizontal
		controlsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		controlsLayout.SortOrder = Enum.SortOrder.LayoutOrder
		controlsLayout.Padding = UDim.new(0, 6)
		controlsLayout.Parent = controls
		local rewindBtn  = createTextButton(controls, "« 10s", 62, 1)
		local playBtn    = createTextButton(controls, "❚❚",    44, 2)
		local forwardBtn = createTextButton(controls, "10s »", 62, 3)
		local prevPlayer = createTextButton(controls, "◀",     28, 5)
		local spectateLabel = Instance.new("TextLabel")
		spectateLabel.Size = UDim2.fromOffset(130, 28)
		spectateLabel.LayoutOrder = 6
		spectateLabel.BackgroundTransparency = 1
		spectateLabel.TextColor3 = uipallet.Text
		spectateLabel.TextSize = 12
		spectateLabel.FontFace = uipallet.Font
		spectateLabel.TextTruncate = Enum.TextTruncate.AtEnd
		spectateLabel.Text = "Free camera"
		spectateLabel.Parent = controls
		local nextPlayer = createTextButton(controls, "▶", 28, 7)
		local timeLabel  = Instance.new("TextLabel")
		timeLabel.Size = UDim2.fromOffset(110, 28)
		timeLabel.LayoutOrder = 4
		timeLabel.BackgroundTransparency = 1
		timeLabel.TextColor3 = color.Dark(uipallet.Text, 0.1)
		timeLabel.TextSize = 12
		timeLabel.FontFace = uipallet.Font
		timeLabel.TextXAlignment = Enum.TextXAlignment.Left
		timeLabel.Text = "0:00 / 0:00"
		timeLabel.Parent = controls
		local killFeed = Instance.new("Frame")
		killFeed.Name = "KillFeed"
		killFeed.Size = UDim2.fromOffset(280, 150)
		killFeed.Position = UDim2.fromOffset(16, 110)
		killFeed.BackgroundTransparency = 1
		killFeed.Parent = screenGui
		local feedLayout = Instance.new("UIListLayout")
		feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
		feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		feedLayout.Padding = UDim.new(0, 2)
		feedLayout.Parent = killFeed
		replayGui = {
			Gui        = screenGui,
			Fill       = seekFill,
			Knob       = seekKnob,
			Time       = timeLabel,
			PlayLabel  = playBtn,
			Spectate   = spectateLabel,
			Feed       = killFeed,
		}

		local function cycleSpectate(offset)
			if not currentReplay then
				return
			end
			local names = {}

			for name in currentReplay.Rigs do
				table.insert(names, name)
			end

			table.sort(names)
			table.insert(names, 1, "")
			local index = (table.find(names, currentReplay.Spectate or "") or 1) + offset

			if #names < index then
				index = 1
			elseif index < 1 then
				index = #names
			end

			currentReplay.Spectate = names[index] ~= "" and names[index] or nil
			spectateLabel.Text = currentReplay.Spectate or "Free camera"
		end

		prevPlayer.MouseButton1Click:Connect(function()
			cycleSpectate(-1)
		end)

		nextPlayer.MouseButton1Click:Connect(function()
			cycleSpectate(1)
		end)

		local function seekTo(fraction)
			if not currentReplay then
				return
			end
			currentReplay.Clock = math.clamp(fraction, 0, 1) * currentReplay.Duration
			refreshTimeline()
		end

		seekBar.MouseButton1Down:Connect(function()
			local x = seekBar.AbsolutePosition.X
			seekTo((inputService:GetMouseLocation().X - x) / math.max(seekBar.AbsoluteSize.X, 1))
		end)

		rewindBtn.MouseButton1Click:Connect(function()
			if currentReplay then
				currentReplay.Clock = math.max(currentReplay.Clock - 10, 0)
				refreshTimeline()
			end
		end)

		forwardBtn.MouseButton1Click:Connect(function()
			if currentReplay then
				currentReplay.Clock = math.min(currentReplay.Clock + 10, currentReplay.Duration)
				refreshTimeline()
			end
		end)

		playBtn.MouseButton1Click:Connect(function()
			if currentReplay then
				currentReplay.Paused = not currentReplay.Paused
				refreshTimeline()
			end
		end)
	end

	local function getPlayerControls()
		local ok, result = pcall(function()
			return require(localPlayer.PlayerScripts:WaitForChild("PlayerModule", 5)):GetControls()
		end)

		return ok and result or nil
	end

	local function disableFreeCamera()
		if not freeCamera then
			return
		end

		for _, connection in freeCamera.Connections do
			connection:Disconnect()
		end

		if freeCamera.Controls then
			freeCamera.Controls:Enable()
		end

		currentCamera.CameraType    = freeCamera.OldType
		currentCamera.CameraSubject = freeCamera.OldSubject
		inputService.MouseBehavior  = freeCamera.OldBehavior
		freeCamera = nil
	end

	local function enableFreeCamera()
		disableFreeCamera()
		local pitch, yaw = currentCamera.CFrame:ToOrientation()

		freeCamera = {
			Position    = currentCamera.CFrame.Position,
			Pitch       = pitch,
			Yaw         = yaw,
			Keys        = {},
			Connections = {},
			Controls    = getPlayerControls(),
			OldType     = currentCamera.CameraType,
			OldSubject  = currentCamera.CameraSubject,
			OldBehavior = inputService.MouseBehavior,
		}

		if freeCamera.Controls then
			freeCamera.Controls:Disable()
		end

		currentCamera.CameraType = Enum.CameraType.Scriptable

		table.insert(freeCamera.Connections, inputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			freeCamera.Keys[input.KeyCode] = true

			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				freeCamera.Looking = true
				inputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			end
		end))

		table.insert(freeCamera.Connections, inputService.InputEnded:Connect(function(input)
			freeCamera.Keys[input.KeyCode] = nil

			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				freeCamera.Looking = false
				inputService.MouseBehavior = Enum.MouseBehavior.Default
			end
		end))

		table.insert(freeCamera.Connections, inputService.InputChanged:Connect(function(input)
			if freeCamera.Looking and input.UserInputType == Enum.UserInputType.MouseMovement then
				freeCamera.Yaw   = freeCamera.Yaw - input.Delta.X * 0.005
				freeCamera.Pitch = math.clamp(freeCamera.Pitch - input.Delta.Y * 0.005, -1.4, 1.4)
			end
		end))

		table.insert(freeCamera.Connections, runService.RenderStepped:Connect(function(deltaTime)
			local spectate = currentReplay and currentReplay.Spectate and currentReplay.Rigs[currentReplay.Spectate]

			if spectate and spectate.Body.Parent then
				local targetPos = spectate.Body.Position + Vector3.new(0, 1.5, 0)
				local rotation  = CFrame.Angles(0, freeCamera.Yaw, 0) * CFrame.Angles(freeCamera.Pitch, 0, 0)
				currentCamera.CFrame = CFrame.new(targetPos) * rotation * CFrame.new(0, 0, 12)
				freeCamera.Position = currentCamera.CFrame.Position
				return
			end

			local rotation = CFrame.Angles(0, freeCamera.Yaw, 0) * CFrame.Angles(freeCamera.Pitch, 0, 0)
			local keys     = freeCamera.Keys
			local move     = Vector3.zero

			if keys[Enum.KeyCode.W] then move += Vector3.new(0, 0, -1) end
			if keys[Enum.KeyCode.S] then move += Vector3.new(0, 0, 1) end
			if keys[Enum.KeyCode.A] then move += Vector3.new(-1, 0, 0) end
			if keys[Enum.KeyCode.D] then move += Vector3.new(1, 0, 0) end
			if keys[Enum.KeyCode.E] then move += Vector3.new(0, 1, 0) end
			if keys[Enum.KeyCode.Q] then move += Vector3.new(0, -1, 0) end

			if move.Magnitude > 0 then
				freeCamera.Position = freeCamera.Position
					+ (rotation * CFrame.new(
						move.Unit * cameraSpeedSlider.Value * (keys[Enum.KeyCode.LeftShift] and 3 or 1) * deltaTime
					)).Position
					- rotation.Position
			end

			currentCamera.CFrame = CFrame.new(freeCamera.Position) * rotation
		end))
	end

	local function createBedHealthBar(adornee, hasShield)
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "BedHealth"
		billboard.Size = UDim2.fromScale(8, 2)
		billboard.MaxDistance = 150
		billboard.LightInfluence = 0
		billboard.Adornee = adornee
		billboard.Parent = adornee
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.Parent = billboard
		local healthBar = buildBar(frame, BAR_STYLES.Health, UDim2.fromScale(1, 0.4), UDim2.fromScale(0, 0.4))
		local shieldBar = nil

		if hasShield then
			shieldBar = buildBar(frame, BAR_STYLES.Plating, UDim2.fromScale(1, 0.4), UDim2.fromScale(0, 0))
		end

		return healthBar, shieldBar or nil
	end

	local function createBedHealthPanel(parent, text)
		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.fromOffset(249, 102)
		billboard.StudsOffset = Vector3.new(0, 2.5, 0)
		billboard.MaxDistance = 120
		billboard.AlwaysOnTop = true
		billboard.Parent = parent
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromOffset(160, 50)
		frame.Position = UDim2.fromOffset(44, 32)
		frame.BackgroundColor3 = Color3.new()
		frame.BackgroundTransparency = 0.5
		frame.BorderSizePixel = 0
		frame.Parent = billboard
		local frameCorner = Instance.new("UICorner")
		frameCorner.CornerRadius = UDim.new(0, 5)
		frameCorner.Parent = frame
		local blur = Instance.new("ImageLabel")
		blur.Size = UDim2.new(1, 89, 1, 52)
		blur.Position = UDim2.fromOffset(-48, -31)
		blur.BackgroundTransparency = 1
		blur.Image = getvapeasset("ElevateV4/assets/new/blur.png")
		blur.ScaleType = Enum.ScaleType.Slice
		blur.SliceCenter = Rect.new(52, 31, 261, 502)
		blur.Parent = frame
		local shadow = Instance.new("TextLabel")
		shadow.Size = UDim2.fromOffset(145, 14)
		shadow.Position = UDim2.fromOffset(13, 12)
		shadow.BackgroundTransparency = 1
		shadow.Text = text
		shadow.TextXAlignment = Enum.TextXAlignment.Left
		shadow.TextYAlignment = Enum.TextYAlignment.Top
		shadow.TextColor3 = Color3.new()
		shadow.TextScaled = true
		shadow.Font = Enum.Font.Arial
		shadow.ZIndex = 2
		shadow.Parent = frame
		local label = shadow:Clone()
		label.Position = UDim2.fromOffset(12, 11)
		label.TextColor3 = color.Dark(uipallet.Text, 0.16)
		label.ZIndex = 3
		label.Parent = frame
		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.fromOffset(138, 4)
		barBg.Position = UDim2.fromOffset(12, 32)
		barBg.BackgroundColor3 = uipallet.Main
		barBg.BorderSizePixel = 0
		barBg.Parent = frame
		local barCorner = Instance.new("UICorner")
		barCorner.CornerRadius = UDim.new(1, 0)
		barCorner.Parent = barBg
		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(1, 1)
		barFill.BackgroundColor3 = Color3.fromHSV(0.4, 0.89, 0.75)
		barFill.BorderSizePixel = 0
		barFill.Parent = barBg
		local fillCorner = Instance.new("UICorner")
		fillCorner.CornerRadius = UDim.new(1, 0)
		fillCorner.Parent = barFill
		return barFill
	end

	local function buildBeds(replayData, parent)
		local beds = {}
		local assets = replicatedStorage:FindFirstChild("Assets")
		assets = assets and assets:FindFirstChild("Blocks")
		if type(replayData.Beds) ~= "table" then
			return beds
		end

		for id, bed in replayData.Beds do
			local cframe = bed.CFrame or {}

			if #cframe >= 12 then
				local worldCFrame = CFrame.new(
					cframe[1], cframe[2], cframe[3],
					cframe[4], cframe[5], cframe[6],
					cframe[7], cframe[8], cframe[9],
					cframe[10], cframe[11], cframe[12]
				) + WORLD_OFFSET
				local asset = assets and assets:FindFirstChild(bed.Name or "bed") or assets
				local colors = bed.Colors or {}
				local model = nil

				if asset then
					model = asset:Clone()

					for _, child in model:GetDescendants() do
						if child:IsA("BasePart") then
							child.Anchored = true
							child.CanCollide = false
							child.CanQuery = false
							local color = colors[child.Name]

							if color then
								child.Color = Color3.fromRGB(color[1], color[2], color[3])
							end
						elseif child:IsA("BaseScript") then
							child:Destroy()
						end
					end

					model.Parent = parent
					model:PivotTo(worldCFrame)
				end

				local anchor = Instance.new("Part")
				anchor.Name = "BedAnchor"
				anchor.Size = Vector3.one
				anchor.Transparency = 1
				anchor.Anchored = true
				anchor.CanCollide = false
				anchor.CanQuery = false
				anchor.CFrame = worldCFrame
				anchor.Parent = parent
				local meta = bedwars.ItemMeta[bed.Name or "bed"]
				local displayName = meta and meta.displayName or "Bed"

				if bed.Team and bed.Team ~= "" then
					displayName = ("%* Bed"):format(bed.Team)
				end

				local data = bed.Data or {}
				local healthBar, shieldBar = nil, nil

				if gameHealthBarToggle.Enabled then
					healthBar, shieldBar = createBedHealthBar(anchor, (data[4] or 0) > 0)
				end

				beds[id] = {
					Model      = model,
					Anchor     = anchor,
					Fill       = healthBar or createBedHealthPanel(anchor, displayName),
					Shield     = shieldBar,
					Tint       = healthBar == nil,
					Data       = data,
					Cursor     = 1,
					PlateMax   = data[4] or 0,
					HealthMax  = math.max(data[3] or 1, 1),
					Last       = data[#data - 3] or 0,
				}
			end
		end

		return beds
	end

	local function updateEventFeed(feedTime)
		local feed = replayGui and replayGui.Feed
		local events = currentReplay.Events
		if not feed or type(events) ~= "table" then
			return
		end
		local cursor = currentReplay.EventCursor or 1

		if feedTime < (currentReplay.FeedTime or 0) then
			for _, child in feed:GetChildren() do
				if child:IsA("TextLabel") then
					child:Destroy()
				end
			end

			cursor = 1
		end

		currentReplay.FeedTime = feedTime

		while cursor + 1 <= #events and events[cursor] <= feedTime do
			local label = Instance.new("TextLabel")
			label.Size = UDim2.new(1, 0, 0, 16)
			label.BackgroundTransparency = 1
			label.TextColor3 = uipallet.Text
			label.TextStrokeTransparency = 0.5
			label.TextSize = 12
			label.FontFace = uipallet.Font
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.LayoutOrder = cursor
			label.Text = tostring(events[cursor + 1])
			label.Parent = feed
			local children = feed:GetChildren()

			if #children > 7 then
				for _, child in children do
					if child:IsA("TextLabel") and child.LayoutOrder < cursor - 6 then
						child:Destroy()
					end
				end
			end

			cursor += 2
		end

		currentReplay.EventCursor = cursor
	end

	local function playReplaySound(soundId, position, volume)
		if not soundId then
			return
		end
		muteRecording = true

		pcall(function()
			bedwars.AudioManager:playAudio(soundId, {
				position = position,
				volumeMultiplier = volume * soundVolumeSlider.Value,
			})
		end)

		muteRecording = false
	end

	local function updateBeds(bedTime)
		local rewound = bedTime < (currentReplay.BedTime or 0)
		currentReplay.BedTime = bedTime

		for _, bed in currentReplay.Beds do
			local data = bed.Data

			if #data >= 4 then
				local cursor = bed.Cursor

				if bedTime < data[cursor] then
					cursor = 1
				end

				while cursor + 4 <= #data and data[cursor + 4] <= bedTime do
					cursor += 4
				end

				bed.Cursor = cursor
				local health = data[cursor + 1]
				local plate  = data[cursor + 3]
				local alive  = health > 0 and bedTime <= bed.Last + 0.5

				if bed.Alive ~= alive then
					if bed.Alive and not alive and health <= 0 and not rewound and soundsToggle.Enabled then
						playReplaySound(bedwars.SoundList.BED_BREAK, bed.Anchor.Position, 1)
					end

					bed.Alive = alive
				end

				if bed.Tint then
					local ratio = bed.PlateMax > 0
							and math.clamp(plate / bed.PlateMax, 0, 1)
						or math.clamp(health / bed.HealthMax, 0, 1)
					bed.Fill.Size = UDim2.fromScale(ratio, 1)
					bed.Fill.BackgroundColor3 = Color3.fromHSV(math.clamp(ratio / 2.5, 0, 1), 0.89, 0.75)
				else
					bed.Fill.Size = UDim2.fromScale(math.clamp(health / bed.HealthMax, 0, 1), 1)

					if bed.Shield then
						bed.Shield.Size = UDim2.fromScale(math.clamp(plate / bed.PlateMax, 0, 1), 1)
					end
				end

				bed.Anchor.Parent = alive and currentReplay.World or nil

				if bed.Model then
					bed.Model.Parent = alive and currentReplay.World or nil
				end
			end
		end
	end

	local function stopPlayback()
		if not currentReplay then
			return
		end

		for _, rig in currentReplay.Rigs do
			for _, armorPiece in rig.ArmorPieces do
				armorPiece:Destroy()
			end

			rig.Model:Destroy()
		end

		for _, block in currentReplay.Blocks do
			block:Destroy()
		end

		if currentReplay.World then
			currentReplay.World:Destroy()
		end

		currentReplay = nil
		destroyTimeline()
		local hotbar = localPlayer.PlayerGui:FindFirstChild("hotbar")
		local hotbarRoot = hotbar and hotbar:FindFirstChild("1") and hotbar["1"]:FindFirstChild("ItemsHotbar")
		hotbarRoot = hotbarRoot and hotbarRoot:GetChildren() or {}

		for _, slot in hotbarRoot do
			local inner = slot:FindFirstChild("1")
			inner = inner and inner:FindFirstChild("3")

			if inner then
				if inner:GetAttribute("ReplayClone") then
					inner:Destroy()
				else
					inner.Visible = true
				end
			end
		end

		if hotbarTemplate then
			hotbarTemplate:Destroy()
			hotbarTemplate = nil
		end

		if hotbar then
			hotbar.Enabled = true
		end

		toggleGuis(false)
		disableFreeCamera()
	end

	local function updateBlocks(blockTime)
		local stream = currentReplay.BlockStream
		local blocks = currentReplay.Blocks

		if blockTime < (currentReplay.BlockTime or 0) then
			for id, part in blocks do
				part:Destroy()
				blocks[id] = nil
			end

			currentReplay.BlockCursor = 1
		end

		currentReplay.BlockTime = blockTime
		local cursor = currentReplay.BlockCursor

		while cursor + BLOCK_STRIDE - 1 <= #stream and stream[cursor] <= blockTime do
			local action   = stream[cursor + 1]
			local position = Vector3.new(stream[cursor + 2], stream[cursor + 3], stream[cursor + 4]) * 3
			local key      = ("%*_%*_%*"):format(position.X, position.Y, position.Z)

			if action == 1 then
				if not blocks[key] then
					local itemName = currentReplay.Data.Items[stream[cursor + 5]] or ""
					local part = Instance.new("Part")
					part.Name = itemName ~= "" and itemName or "ReplayBlock"
					part.Size = Vector3.new(3, 3, 3)
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.TopSurface = Enum.SurfaceType.Smooth
					part.BottomSurface = Enum.SurfaceType.Smooth
					part.Position = position + WORLD_OFFSET
					local look = currentReplay.Data.Looks and currentReplay.Data.Looks[itemName]
					applyLook(
						part,
						itemName,
						look and Color3.fromRGB(look[2], look[3], look[4]) or Color3.fromRGB(235, 235, 235),
						look and look[5],
						look and look[6],
						look and look[7]
					)
					part.Parent = currentReplay.World or workspace
					blocks[key] = part
				end
			elseif blocks[key] then
				blocks[key]:Destroy()
				blocks[key] = nil
			end

			cursor += BLOCK_STRIDE
		end

		currentReplay.BlockCursor = cursor
	end

	local function createDropInstance(itemName)
		local items = replicatedStorage:FindFirstChild("Items")
		items = items and items:FindFirstChild(itemName)
		items = items and items:FindFirstChild("Handle")
		local clone

		if items and items:IsA("BasePart") then
			clone = items:Clone()

			for _, child in clone:GetDescendants() do
				if child:IsA("TouchTransmitter") or child:IsA("BaseScript") then
					child:Destroy()
				elseif child:IsA("BasePart") then
					child.Anchored = false
					child.CanCollide = false
					child.CanQuery = false
					child.Massless = true
				end
			end
		else
			clone = Instance.new("Part")
			clone.Size = Vector3.one
			applyLook(clone, itemName, Color3.fromRGB(200, 200, 200))
		end

		clone.Name = itemName ~= "" and itemName or "ReplayDrop"
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanQuery = false
		clone.Massless = true
		clone.Parent = currentReplay.World or workspace
		return clone
	end

	local function updateDrops(dropTime)
		local stream = currentReplay.DropStream
		local drops  = currentReplay.Drops
		if #stream < DROP_STRIDE then
			return
		end

		if dropTime < (currentReplay.DropTime or 0) then
			for id, drop in drops do
				drop:Destroy()
				drops[id] = nil
			end

			currentReplay.DropCursor = 1
		end

		currentReplay.DropTime = dropTime
		local cursor = currentReplay.DropCursor

		while cursor + DROP_STRIDE - 1 <= #stream and stream[cursor] <= dropTime do
			local id = stream[cursor + 2]

			if stream[cursor + 1] == 1 then
				local drop = drops[id]

				if not drop then
					drop = createDropInstance(currentReplay.Data.Items[stream[cursor + 3]] or "")
				end

				drop.CFrame = CFrame.new(Vector3.new(stream[cursor + 4], stream[cursor + 5], stream[cursor + 6]) + WORLD_OFFSET)
					* CFrame.Angles(0, math.rad(stream[cursor + 7]), 0)
				drops[id] = drop
			elseif drops[id] then
				drops[id]:Destroy()
				drops[id] = nil
			end

			cursor += DROP_STRIDE
		end

		currentReplay.DropCursor = cursor
	end

	local function updateArmor(entry, armorId)
		if entry.ArmorId == armorId then
			return
		end
		entry.ArmorId = armorId

		for _, piece in entry.ArmorPieces do
			piece:Destroy()
		end

		table.clear(entry.ArmorPieces)
		local avatar = entry.Avatar
		if not avatar or not armorToggle.Enabled or type(armorId) ~= "table" then
			return
		end
		local existing = {}

		for _, child in avatar:GetChildren() do
			if child:IsA("Accessory") then
				existing[child] = true
			end
		end

		local items = replicatedStorage:FindFirstChild("Items")

		for _, itemId in armorId do
			local itemName = currentReplay.Data.Items[itemId] or ""
			local asset    = itemName ~= "" and items and items:FindFirstChild(itemName) or nil

			if asset then
				local clone = asset:Clone()

				for _, child in clone:GetDescendants() do
					if child:IsA("BasePart") then
						child.CanCollide = false
						child.CanQuery   = false
						child.Massless   = true
					elseif child:IsA("BaseScript") then
						child:Destroy()
					end
				end

				clone.Parent = avatar

				pcall(function()
					bedwars.WeldTable:weldAccessory(avatar, clone)
					bedwars.WeldTable:weldCharacterAccessories(avatar, clone)
				end)
			end
		end

		for _, child in avatar:GetChildren() do
			if child:IsA("Accessory") and not existing[child] then
				table.insert(entry.ArmorPieces, child)
			end
		end
	end

	local function hermite(p0, m0, p1, m1, t, dt)
		local t2 = t * t
		local t3 = t2 * t
		return (2 * t3 - 3 * t2 + 1) * p0
			+ (t3 - 2 * t2 + t) * dt * m0
			+ (3 * t2 - 2 * t3) * p1
			+ (t3 - t2) * dt * m1
	end

	local function wrapAngle(from, to)
		return (to - from + 180) % 360 - 180
	end

	local function updateSounds(soundTime)
		local stream = currentReplay.SoundStream
		if not soundsToggle.Enabled or #stream < SOUND_STRIDE then
			return
		end

		if soundTime < (currentReplay.SoundTime or 0) then
			currentReplay.SoundCursor = 1
		end

		currentReplay.SoundTime = soundTime
		local cursor = currentReplay.SoundCursor

		while cursor + SOUND_STRIDE - 1 <= #stream and stream[cursor] <= soundTime do
			local soundId = currentReplay.Data.SoundIds[stream[cursor + 1]]

			if soundId and soundId ~= bedwars.SoundList.BED_BREAK and soundTime - stream[cursor] < 0.35 then
				playReplaySound(
					soundId,
					stream[cursor + 6] == 1
							and Vector3.new(stream[cursor + 2], stream[cursor + 3], stream[cursor + 4]) + WORLD_OFFSET
						or nil,
					stream[cursor + 5]
				)
			end

			cursor += SOUND_STRIDE
		end

		currentReplay.SoundCursor = cursor
	end

	local function updateAnimations(entry, track, animTime)
		local anims = track.Anims

		if animTime < (entry.AnimTime or 0) then
			for _, anim in entry.Playing do
				if anim then
					anim:Stop(0.1)
				end
			end

			entry.AnimCursor = 1
		end

		entry.AnimTime = animTime
		local cursor = entry.AnimCursor or 1

		while cursor + ANIM_STRIDE - 1 <= #anims and anims[cursor] <= animTime do
			local animId = currentReplay.Data.AnimIds[anims[cursor + 2]]
			local loaded = animId and entry.Playing[animId]

			if animId and loaded == nil then
				local animation = Instance.new("Animation")
				animation.AnimationId = animId
				local ok
				ok, loaded = pcall(entry.Animator.LoadAnimation, entry.Animator, animation)
				loaded = ok and loaded or false
				entry.Playing[animId] = loaded
			end

			if loaded then
				if anims[cursor + 1] == 1 then
					entry.AnimSpeeds[animId] = anims[cursor + 3]
					entry.AnimScale = nil
					loaded:Play(0.1)
				else
					loaded:Stop(0.1)
				end
			end

			cursor += ANIM_STRIDE
		end

		entry.AnimCursor = cursor
		local scale = currentReplay.Paused and 0 or playbackSpeedSlider.Value

		if entry.AnimScale ~= scale then
			entry.AnimScale = scale

			for animId, loaded in entry.Playing do
				if loaded then
					loaded:AdjustSpeed((entry.AnimSpeeds[animId] or 1) * scale)
				end
			end
		end
	end

	local function updateHits(entry, track, hitTime, cframe)
		local hits = track.Hits

		if hitTime < (entry.HitTime or 0) then
			if entry.Highlight then
				entry.Highlight.Enabled = false
			end

			entry.HitFlash  = nil
			entry.HitCursor = 1
		end

		entry.HitTime = hitTime
		local cursor = entry.HitCursor or 1

		while cursor + DAMAGE_STRIDE - 1 <= #hits and hits[cursor] <= hitTime do
			if hitTime - hits[cursor] < 0.35 then
				if not entry.Highlight then
					entry.Highlight = Instance.new("Highlight")
					entry.Highlight.Name = "_DamageHighlight_"
					entry.Highlight.FillColor = Color3.fromRGB(255, 0, 0)
					entry.Highlight.FillTransparency = 0.4
					entry.Highlight.OutlineTransparency = 1
					entry.Highlight.DepthMode = Enum.HighlightDepthMode.Occluded
					entry.Highlight.Parent = entry.Model
				end

				entry.Highlight.Enabled = true
				entry.HitFlash = hitTime + 0.2
				bedwars.DamageIndicatorController:spawnDamageIndicator(
					cframe.Position + Vector3.new(0, 2.5, 0),
					hits[cursor + 1],
					{
						damageType = currentReplay.Data.DamageTypes[hits[cursor + 2]],
						infiniteRange = true,
					}
				)
			end

			cursor += DAMAGE_STRIDE
		end

		entry.HitCursor = cursor

		if entry.HitFlash and hitTime >= entry.HitFlash then
			entry.HitFlash = nil
			entry.Highlight.Enabled = false
		end
	end

	local function updateHotbarSlot(parent, itemName, amount)
		local icon = parent:FindFirstChild("3")

		if itemName == "" then
			if icon then
				icon.Visible = false
			end

			return
		end

		if not icon and hotbarTemplate then
			icon = hotbarTemplate:Clone()
			icon:SetAttribute("ReplayClone", true)
			icon.Parent = parent
		end

		if not icon then
			return
		end
		icon.Visible = true
		local meta = bedwars.ItemMeta[itemName]
		local image = icon:FindFirstChild("1")

		if image then
			image.Image = meta and meta.image or ""
		end

		local amountLabel = icon:FindFirstChild("2")

		if amountLabel then
			amountLabel.Text = tostring(amount)
			amountLabel.Visible = amount > 1
		end
	end

	local function updateHotbar(time)
		local hotbar = localPlayer.PlayerGui:FindFirstChild("hotbar")
		if not hotbar then
			return
		end
		local spectate = currentReplay.Spectate and currentReplay.Data.Tracks[currentReplay.Spectate]
		if not spectate then
			hotbar.Enabled = false
			return
		end
		hotbar.Enabled = true
		local root = hotbar:FindFirstChild("1")
		local itemsHotbar = root and root:FindFirstChild("ItemsHotbar")
		local hotbarTrack = spectate.Hotbar

		if itemsHotbar and not hotbarTemplate then
			for _, slot in itemsHotbar:GetChildren() do
				local icon = slot:FindFirstChild("1") and slot["1"]:FindFirstChild("3")
				if icon and icon:FindFirstChild("1") and icon:FindFirstChild("2") and not icon:GetAttribute("ReplayClone") then
					hotbarTemplate = icon:Clone()
					break
				end
			end
		end

		if itemsHotbar and type(hotbarTrack) == "table" and #hotbarTrack >= HOTBAR_STRIDE then
			local index = 1

			for i = 1, #hotbarTrack - HOTBAR_STRIDE - 1, 19 do
				if not (time < hotbarTrack[i]) then
					index = i
					continue
				end
				break
			end

			for i = 1, 9 do
				local slot = itemsHotbar:FindFirstChild(tostring(i))
				slot = slot and slot:FindFirstChild("1")

				if slot then
					updateHotbarSlot(
						slot,
						currentReplay.Data.Items[hotbarTrack[index + i * 2 - 1]] or "",
						hotbarTrack[index + i * 2] or 0
					)
				end
			end
		end

		root = root and root:FindFirstChild("HotbarHealthbarContainer")
		local spectateHealth = currentReplay.SpectateHealth or 0
		local healthLabel = root and root:FindFirstChild("1")

		if healthLabel then
			healthLabel.Text = math.floor(spectateHealth) .. " "
		end

		root = root and root:FindFirstChild("HealthbarProgressWrapper")
		root = root and root:FindFirstChild("1")

		if root then
			root.Size = UDim2.fromScale(
				math.clamp(spectateHealth / (currentReplay.SpectateMaxHealth or 100), 0, 1),
				root.Size.Y.Scale
			)
		end
	end

	local function stepPlayback(time)
		local data    = currentReplay.Data
		local stride  = currentReplay.Stride
		local compact = stride == HEADER_STRIDE
		updateBlocks(time)
		updateDrops(time)

		if currentReplay.Beds then
			updateBeds(time)
		end

		updateEventFeed(time)
		updateSounds(time)
		local complete = true

		for name, track in data.Tracks do
			local rig    = currentReplay.Rigs[name]
			local frames = track.Data
			local cursor = track.Cursor

			if time < frames[cursor] then
				cursor = 1
			end

			while cursor + stride <= #frames and frames[cursor + stride] <= time do
				cursor += stride
			end

			track.Cursor = cursor
			local nextIndex = cursor + stride

			while nextIndex + stride - 1 <= #frames and frames[nextIndex] <= frames[cursor] do
				nextIndex += stride
			end

			local hasNext = nextIndex + stride - 1 <= #frames
			local health  = frames[cursor + (compact and 5 or 9)]
			local visible = time >= frames[1] and time <= track.Last and health > 0

			if hasNext then
				complete = false
			end

			if rig.Visible ~= visible then
				rig.Visible = visible
				rig.Model.Parent = visible and workspace or nil
			end

			if visible then
				local px = frames[cursor + 1]
				local py = frames[cursor + 2]
				local pz = frames[cursor + 3]
				local yaw    = frames[cursor + 4]
				local pitch  = compact and 0 or frames[cursor + 5]
				local vx, vy = 0, 0

				if hasNext then
					local t0    = frames[cursor]
					local delta = frames[nextIndex] - t0
					local alpha = delta > 0 and math.clamp((time - t0) / delta, 0, 1) or 0
					local nx = frames[nextIndex + 1]
					local ny = frames[nextIndex + 2]
					local nz = frames[nextIndex + 3]

					if compact then
						if delta > 0 then
							vx = Vector3.new(nx - px, 0, nz - pz).Magnitude / delta
							vy = (ny - py) / delta
						end

						local prevIdx = cursor - stride
						local nextIdx = nextIndex + stride
						local ax = prevIdx >= 1 and frames[prevIdx + 1] or px - (nx - px)
						local ay = prevIdx >= 1 and frames[prevIdx + 2] or py - (ny - py)
						local az = prevIdx >= 1 and frames[prevIdx + 3] or pz - (nz - pz)
						local bx = nextIdx + stride - 1 <= #frames and frames[nextIdx + 1] or nx + (nx - px)
						local by = nextIdx + stride - 1 <= #frames and frames[nextIdx + 2] or ny + (ny - py)
						local bz = nextIdx + stride - 1 <= #frames and frames[nextIdx + 3] or nz + (nz - pz)
						local a2 = alpha * alpha
						local a3 = a2 * alpha

						local function cubic(a, b, c, d)
							return 0.5 * (2 * b + (-a + c) * alpha + (2 * a - 5 * b + 4 * c - d) * a2 + (-a + 3 * b - 3 * c + d) * a3)
						end

						px = cubic(ax, px, nx, bx)
						py = cubic(ay, py, ny, by)
						pz = cubic(az, pz, nz, bz)
					else
						local velX = frames[cursor + 6]
						local velY = frames[cursor + 7]
						local velZ = frames[cursor + 8]
						local nextVelX = frames[nextIndex + 6]
						local nextVelY = frames[nextIndex + 7]
						local nextVelZ = frames[nextIndex + 8]
						local nx2 = hermite(px, velX, nx, nextVelX, alpha, delta)
						local ny2 = hermite(py, velY, ny, nextVelY, alpha, delta)
						local nz2 = hermite(pz, velZ, nz, nextVelZ, alpha, delta)
						vx = Vector3.new(velX + (nextVelX - velX) * alpha, 0, velZ + (nextVelZ - velZ) * alpha).Magnitude
						vy = velY + (nextVelY - velY) * alpha
						pitch += wrapAngle(pitch, frames[nextIndex + 5]) * alpha
						px = nx2
						py = ny2
						pz = nz2
					end

					yaw += wrapAngle(yaw, frames[nextIndex + 4]) * alpha
				end

				local worldCFrame = CFrame.new(Vector3.new(px, py, pz) + WORLD_OFFSET)
					* CFrame.Angles(0, math.rad(yaw), 0)
				rig.Body.CFrame = worldCFrame * CFrame.new(0, -0.5, 0)
				rig.Body.Transparency = rig.Avatar and 1 or 0

				if rig.Avatar and rig.Avatar.PrimaryPart then
					rig.Avatar.PrimaryPart.CFrame = worldCFrame

					if rig.Neck then
						rig.Neck.C0 = rig.NeckBase * CFrame.Angles(math.rad(pitch), 0, 0)
					end

					local trackAnims = animationsToggle.Enabled and rig.Animator

					if trackAnims then
						trackAnims = #(track.Anims or {}) >= ANIM_STRIDE
					end

					if trackAnims then
						updateAnimations(rig, track, time)
					elseif rig.Anims then
						local state

						if vy < -24 then
							state = "Fall"
						elseif vx > 19 then
							state = "Run"
						elseif vx > 1 then
							state = "Walk"
						else
							state = "Idle"
						end

						if rig.AnimState ~= state then
							local oldAnim = rig.AnimState and rig.Anims[rig.AnimState]

							if oldAnim then
								oldAnim:Stop(0.15)
							end

							if rig.Anims[state] then
								rig.Anims[state]:Play(0.15)
							end

							rig.AnimState = state
						end
					end

					if not compact then
						updateArmor(rig, (data.Armors or {})[frames[cursor + 12]])
					end
				end

				local hitEnabled = damageEffectsToggle.Enabled

				if hitEnabled then
					hitEnabled = #(track.Hits or {}) >= DAMAGE_STRIDE
				end

				if hitEnabled then
					updateHits(rig, track, time, worldCFrame)
				end

				local heldName = data.Items[frames[cursor + (compact and 6 or 10)]] or ""
				updateHeldItem(rig, heldName)

				if rig.Held and rig.Held.Anchored then
					rig.Held.CFrame = worldCFrame * rig.HeldOffset
				end

				local maxHealth = track.MaxHealth or data.MaxHealth or 100
				rig.HealthFill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
				rig.HealthText.Text = tostring(math.floor(health))

				if name == currentReplay.Spectate then
					currentReplay.SpectateHealth    = health
					currentReplay.SpectateMaxHealth = maxHealth
				end

				rig.HeldLabel.Text = heldName
				refreshLoadout(
					rig,
					(data.Loadouts or {})[frames[cursor + (compact and 7 or 11)]],
					data.Items
				)
			end
		end

		updateHotbar(time)
		return complete
	end

	local function playReplay()
		stopPlayback()
		local selection = replayDropdown.Value
		local path      = ("%*/%*"):format("ElevateV4/replays", selection)
		if selection == "None" or not isfile(path) then
			notif("ReplayMod", "No replay selected", 5, "alert")
			return
		end

		local ok, result = pcall(function()
			return httpService:JSONDecode(readfile(path))
		end)

		if not ok or type(result) ~= "table" or type(result.Tracks) ~= "table" then
			notif("ReplayMod", "That replay is corrupted", 5, "alert")
			return
		end
		local stride = result.Stride or 8
		local rigs   = {}
		local count  = 0
		local duration = 0

		for name, track in result.Tracks do
			track.Cursor = 1
			track.Last   = track.Data[#track.Data - stride - 1] or 0
			local longest = math.max(duration, track.Last)
			local color   = track.Color or { 255, 255, 255 }
			local rig     = createRig(name, Color3.fromRGB(color[1], color[2], color[3]))
			rig.Visible = true
			rigs[name] = rig
			count += 1
			duration = longest
		end

		local blocks = result.Blocks or {}
		local totalDuration

		if not (BLOCK_STRIDE <= #blocks) then
			totalDuration = duration
		else
			totalDuration = math.max(duration, blocks[#blocks - BLOCK_STRIDE - 1])
		end

		result.DamageTypes = result.DamageTypes or {}

		currentReplay = {
			Data         = result,
			Stride       = stride,
			Rigs         = rigs,
			Blocks       = {},
			BlockStream  = blocks,
			BlockCursor  = 1,
			Drops        = {},
			DropStream   = result.Drops or {},
			DropCursor   = 1,
			SoundStream  = result.SoundStream or {},
			SoundCursor  = 1,
			Clock        = 0,
			Duration     = totalDuration,
		}

		local world, worldCount, center, radius = buildWorld(result)
		if not currentReplay then
			return
		end
		currentReplay.World = world
		currentReplay.Beds  = buildBeds(result, world)
		currentReplay.Events = result.Events or {}

		if freeCameraToggle.Enabled then
			enableFreeCamera()

			if center then
				freeCamera.Position = center + Vector3.new(0, radius * 0.35, radius * 0.6)
				freeCamera.Pitch = -0.5
				freeCamera.Yaw = 0
			end
		end

		if rigs[localPlayer.Name] then
			currentReplay.Spectate = localPlayer.Name
		end

		if loadAvatarsToggle.Enabled then
			for name, track in result.Tracks do
				if track.Model then
					buildAvatarFromModel(rigs[name], track.Model)
				else
					buildAvatarFromUserId(rigs[name], name, track.UserId, track.Rig, track.NPC)
				end
			end
		end

		buildTimeline()
		toggleGuis(true)

		if replayGui then
			replayGui.Spectate.Text = currentReplay.Spectate or "Free camera"
		end

		refreshTimeline()
		notif("ReplayMod", ("Playing %* (%* players, %* blocks, %*s)"):format(
			selection, count, worldCount, math.floor(totalDuration)
		), 8)
	end

	local function seekPercent(percent)
		if not currentReplay then
			return
		end
		currentReplay.Clock = (currentReplay.Duration or 0) * percent / 100
	end

	replayModule = vape.Categories.Utility:CreateModule({
		Name = "ReplayMod",
		Tags = { "paid" },
		Function = function(enabled)
			if enabled then
				resetRecorder()
				recordAccumulator = 0
				local matchState = store.matchState
				originalPlayAudio = originalPlayAudio or bedwars.AudioManager.playAudio

				bedwars.AudioManager.playAudio = function(soundId, opts, ...)
					captureSound(soundId, opts)
					local fn = originalPlayAudio
					local pack = table.pack(...)
					pack.n = 4 + pack.n - 1
					table.move(pack, 1, pack.n, 4, pack)
					pack[1] = soundId
					pack[2] = opts
					return fn(table.unpack(pack, 1, pack.n))
				end

				replayModule:Clean(runService.PostSimulation:Connect(function(deltaTime)
					if store.matchState ~= matchState then
						if store.matchState == 1 then
							resetRecorder()
							recordAccumulator = 0
						end

						matchState = store.matchState
					end

					if recorder then
						if not recorder.World then
							captureWorld()
						end

						local interval = 1 / sampleRateSlider.Value
						recordAccumulator += deltaTime

						if interval <= recordAccumulator then
							recordAccumulator -= interval
							captureFrame()
						end
					end
				end))

				local function advancePlayback(deltaTime)
					if currentReplay then
						if not currentReplay.Paused then
							currentReplay.Clock = math.clamp(
								currentReplay.Clock + deltaTime * playbackSpeedSlider.Value,
								0,
								currentReplay.Duration
							)
						end

						if stepPlayback(currentReplay.Clock) and not currentReplay.Paused then
							currentReplay.Paused = true
						end

						refreshTimeline()
					end
				end

				for _, mode in PLAYBACK_UPDATE_MODES do
					replayModule:Clean(runService[mode]:Connect(function(deltaTime)
						if updateModeDropdown.Value == mode then
							advancePlayback(deltaTime)
						end
					end))
				end

				replayModule:Clean(vapeEvents.PlaceBlockEvent.Event:Connect(function(payload)
					local blockPos = payload.blockRef and payload.blockRef.blockPosition
					local placed   = blockPos and getPlacedBlock(blockPos * 3) or nil
					pushBlock(1, blockPos, placed and placed.Name or "")
				end))

				replayModule:Clean(vapeEvents.BreakBlockEvent.Event:Connect(function(payload)
					pushBlock(0, payload.blockRef and payload.blockRef.blockPosition, "")
				end))

				replayModule:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(payload)
					if type(payload) ~= "table" then
						return
					end
					captureDamage(payload)
				end))

				replayModule:Clean(vapeEvents.EntityDeathEvent.Event:Connect(function(payload)
					if type(payload) ~= "table" then
						return
					end
					local victim = nameOf(payload.entityInstance or payload.entity)
					local killer = nameOf(payload.killerEntity or payload.fromEntity or payload.killer)
					if victim == "" then
						return
					end
					pushEvent(killer ~= "" and ("%* killed %*"):format(killer, victim) or ("%* died"):format(victim))
				end))

				replayModule:Clean(vapeEvents.BedwarsBedBreak.Event:Connect(function(payload)
					local breaker = type(payload) == "table" and nameOf(payload.player) or ""
					pushEvent(breaker ~= "" and ("%* broke a bed"):format(breaker) or "A bed was broken")
				end))

				replayModule:Clean(vapeEvents.MatchEndEvent.Event:Connect(function()
					if saveOnEndToggle.Enabled then
						local filename = saveReplay()

						if filename then
							notif("ReplayMod", ("Saved %*"):format(filename), 8)
							refreshReplayList()
						end

						resetRecorder()
					end
				end))
			else
				if originalPlayAudio then
					bedwars.AudioManager.playAudio = originalPlayAudio
					originalPlayAudio = nil
				end

				clearDigWatches()
				stopPlayback()
				recorder = nil
			end
		end,
		Tooltip = 'Records the match and plays it back',
	})

	sampleRateSlider = replayModule:CreateSlider({
		Name = "Sample rate",
		Min = 5,
		Max = 60,
		Default = 20,
		Suffix = "hz",
		Tooltip = 'Samples per second, higher is smoother',
	})

	saveOnEndToggle = replayModule:CreateToggle({ Name = "Save on match end", Default = true })

	replayModule:CreateButton({
		Name = "Save replay now",
		Function = function()
			local filename = saveReplay()

			if filename then
				notif("ReplayMod", ("Saved %*"):format(filename), 8)
				refreshReplayList()
			else
				notif("ReplayMod", "Nothing recorded yet", 5, "alert")
			end
		end,
	})

	replayDropdown = replayModule:CreateDropdown({ Name = "Replay", List = { "None" } })
	playbackSpeedSlider = replayModule:CreateSlider({
		Name = "Playback speed",
		Min = 0.25,
		Max = 4,
		Decimal = 100,
		Default = 1,
		Suffix = "x",
	})

	loadAvatarsToggle = replayModule:CreateToggle({
		Name = "Load avatars",
		Default = true,
		Tooltip = 'Rebuilds players as their characters, off is faster',
	})

	infoUiToggle = replayModule:CreateToggle({
		Name = "Information UI",
		Default = true,
		Function = function(enabled)
			if not currentReplay then
				return
			end

			for _, rig in currentReplay.Rigs do
				if rig.Info then
					rig.Info.Enabled = enabled
				end
			end
		end,
		Tooltip = 'Shows name, health and inventory above each entity',
	})

	gameHealthBarToggle = replayModule:CreateToggle({
		Name = "Game health bar",
		Default = true,
		Tooltip = 'Uses the game\'s health bar instead of the custom one',
	})

	updateModeDropdown = replayModule:CreateDropdown({
		Name = "Update mode",
		List = PLAYBACK_UPDATE_MODES,
		Tooltip = "Which loop drives playback movement",
	})

	local recordList = replayModule:CreateMultiDropdown({
		Name = "Record",
		List = {"Entities", "Animations", "Armor", "Damage effects", "Sounds"},
		Default = {"Entities", "Animations", "Armor", "Damage effects", "Sounds"},
		Tooltip = 'What to record',
	})
	local function recordFlag(name)
		return setmetatable({}, {__index = function(_, key)
			if key == "Enabled" then
				return recordList:Has(name)
			end
		end})
	end
	recordEntitiesToggle = recordFlag("Entities")
	animationsToggle = recordFlag("Animations")
	armorToggle = recordFlag("Armor")
	damageEffectsToggle = recordFlag("Damage effects")
	soundsToggle = recordFlag("Sounds")

	soundVolumeSlider = replayModule:CreateSlider({
		Name = "Sound volume",
		Min = 0,
		Max = 2,
		Default = 1,
		Decimal = 100,
		Darker = true,
		Suffix = "x",
		Visible = function() return recordList:Has("Sounds") end,
	})

	freeCameraToggle = replayModule:CreateToggle({
		Name = "Free camera",
		Default = true,
		Function = function(arg)
			if not arg then
				disableFreeCamera()
			elseif currentReplay then
				enableFreeCamera()
			end
		end,
		Tooltip = 'Lets you fly the camera around during playback',
	})

	cameraSpeedSlider = replayModule:CreateSlider({
		Name = "Camera speed",
		Min = 10,
		Max = 250,
		Default = 60,
		Darker = true,
		Suffix = "studs",
	})

	replayModule:CreateSlider({
		Name = "Seek",
		Min = 0,
		Max = 100,
		Default = 0,
		Suffix = "%",
		Function = seekPercent,
		Tooltip = "Jumps to a point in the replay while it is playing",
	})

	replayModule:CreateButton({ Name = "Play replay", Function = playReplay })
	replayModule:CreateButton({ Name = "Stop playback", Function = stopPlayback })

	replayModule:CreateButton({
		Name = "Refresh list",
		Function = function()
			local files = refreshReplayList()
			notif("ReplayMod", ("Found %* replays"):format(files[1] == "None" and 0 or #files), 5)
		end,
	})

	replayModule:CreateButton({
		Name = "Delete replay",
		Function = function()
			local selection = replayDropdown.Value
			local path      = ("%*/%*"):format("ElevateV4/replays", selection)

			if selection ~= "None" and isfile(path) then
				delfile(path)
				notif("ReplayMod", ("Deleted %*"):format(selection), 5)
				refreshReplayList()
			end
		end,
	})

	task.spawn(refreshReplayList)
end)

