run(function()
	local Main = vape.Libraries.mergedModule(kits, {
		Name = 'JadeInstantKill',
		Category = 'Ability',
		Tooltip = 'Launches you above a target and slams just before landing'
	})

run(function()
	local AutoJade
	local Targets
	local Range
	local Height
	local SlamMultiplier
	local Cooldown
	local Follow
	local lastUse = 0
	local MAX_SLAM_TIME = 4

	local function canUse()
		if not entitylib.isAlive then
			return false
		end
		if store.equippedKit ~= 'jade' then
			return false
		end
		if (store.matchState or 0) ~= 1 then
			return false
		end
		return bedwars.AbilityController:canUseAbility('jade_hammer_jump', {
			disableBlockedAbilityAlert = true,
		})
	end

	local function getTarget()
		if not entitylib.isAlive then
			return nil
		end
		return entitylib.EntityPosition({
			Origin = entitylib.character.RootPart.Position,
			Range = Range.Value,
			Part = 'RootPart',
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Wallcheck = Targets.Walls.Enabled or nil,
			Sort = sortmethods.Distance,
		})
	end

	local function followTarget(root, target)
		if not (Follow.Enabled and target and target.RootPart and target.RootPart.Parent) then return end
		local goal = target.RootPart.Position
		local position = root.Position
		root.CFrame = root.CFrame.Rotation + Vector3.new(goal.X, position.Y, goal.Z)
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
	end

	local function grounded()
		local humanoid = entitylib.isAlive and entitylib.character.Humanoid
		return humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	end

	local function execute(root, target)
		if tick() - lastUse < Cooldown.Value then
			return
		end
		if not canUse() then
			return
		end

		lastUse = tick()
		local start = root.CFrame

		root.CFrame = start + Vector3.new(0, Height.Value, 0)
		followTarget(root, target)
		local hold = tick() + 0.15
		repeat
			runService.Heartbeat:Wait()
			if not AutoJade.Enabled or not root.Parent then
				return
			end
			followTarget(root, target)
		until tick() >= hold

		bedwars.AbilityController:useAbility('jade_hammer_jump')

		local began = tick()
		local conn
		conn = runService.Heartbeat:Connect(function()
			local elapsed = tick() - began
			if not AutoJade.Enabled or not root.Parent or elapsed > MAX_SLAM_TIME or (elapsed > 0.2 and grounded()) then
				if conn then
					conn:Disconnect()
				end
				return
			end
			followTarget(root, target)
			if elapsed < 0.05 then return end
			local vel = root.AssemblyLinearVelocity
			if vel.Y < 0 then
				root.AssemblyLinearVelocity = Vector3.new(
					vel.X,
					vel.Y * SlamMultiplier.Value,
					vel.Z
				)
			end
		end)

		AutoJade:Clean(conn)
	end

	AutoJade = Main:Part({
		Label = 'Instant kill',
		Name = 'JadeInstantKill',
		Category = 'Ability',
		Function = function(callback)
			if not callback then
				return
			end

			AutoJade:Clean(runService.Heartbeat:Connect(function()
				if not AutoJade.Enabled then
					return
				end
				if not entitylib.isAlive then
					return
				end
				if not canUse() then
					return
				end

				local target = getTarget()
				if not target then
					return
				end

				local root = entitylib.character.RootPart
				if not root or not isnetworkowner(root) then
					return
				end

				execute(root, target)
			end))
		end,
		Tooltip = 'Launches you up for a big slam on landing',
	})

	Targets = AutoJade:CreateTargets({
		Players = true,
		NPCs = false,
	})
	Range = AutoJade:CreateSlider({
		Name = 'Range',
		Min = 1,
		Max = 30,
		Default = 18,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
	})
	Height = AutoJade:CreateSlider({
		Name = 'Height',
		Min = 20,
		Max = 200,
		Default = 80,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
	})
	SlamMultiplier = AutoJade:CreateSlider({
		Name = 'Slam Multiplier',
		Min = 1,
		Max = 10,
		Default = 2.5,
		Decimal = 10,
		Suffix = 'x',
	})
	Follow = AutoJade:CreateToggle({
		Name = 'Follow target',
		Default = true,
		Tooltip = 'Keeps you above the target until you land',
	})
	Cooldown = AutoJade:CreateSlider({
		Name = 'Cooldown',
		Min = 0.5,
		Max = 5,
		Default = 1.5,
		Decimal = 10,
		Suffix = 's',
	})
end)

run(function()
	local v2 = httpService
	local v3 = playersService
	local v4 = replicatedStorage
	local v5 = runService
	local v6 = inputService
	local v7 = tweenService
	local v8 = collectionService
	local v9 = guiService
	local v10 = game:GetService('TeleportService')
	local obj = debug
	local currentCamera = gameCamera
	local localPlayer = lplr
	local entity = entitylib
	local getfontbounds = getfontsize
	local getvapeasset = getcustomasset

		local v12 = nil
		local v13 = nil
		local v14 = nil
		local v15 = nil
		local tbl3 = {}
		local v16 = nil
		local n = 0

		local function fn5(arg)
			if store.hand.tool ~= arg.tool then
				if v15.Enabled then
					hotbarSwitch(getHotbar(arg.tool))
				else
					switchItem(arg.tool, 0)
				end

				task.wait(tbl3.Value)
			end

			if v12.Enabled and entity.isAlive and bedwars.AbilityController:canUseAbility("jade_hammer_jump", { disableBlockedAbilityAlert = true }) then
				bedwars.JadeHammerController:useJadeHammer()
			end
		end

		v12 = Main:Part({
		Label = 'Auto slam',
			Name = "AutoJade",
			Function = function(arg)
				if arg then
					n = 0

					v12:Clean(v5.Heartbeat:Connect(function()
						if not entity.isAlive or store.equippedKit ~= "jade" or tick() < n or not bedwars.JadeHammerController then
							return
						end
						local rootPart = entity.character.RootPart
						if -v14.Value < rootPart.AssemblyLinearVelocity.Y then
							return
						end

						if not bedwars.AbilityController:canUseAbility("jade_hammer_jump", { disableBlockedAbilityAlert = true }) then
							return
						end
						local airRay = store.airRay
						if not workspace:Raycast(rootPart.Position, Vector3.new(0, -v13.Value, 0), airRay) then
							return
						end
						local hand

						if store.hand.tool and isJadeHammerName(store.hand.tool.Name) then
							hand = store.hand
						else
							hand = nil

							if not v16.Enabled then
								hand = nil

								for _, v17 in store.inventory.inventory.items, nil, nil do
									if isJadeHammerName(v17.itemType) then
										hand = v17
										break
									else
										hand = nil
									end
								end
							end
						end

						if not hand then
							return
						end
						local hammerCooldown = ((bedwars.JadeBalance and bedwars.JadeBalance.HAMMER_COOLDOWN) or 6)
						n = tick() + hammerCooldown
						task.spawn(fn5, hand)
					end))
				end
			end,
			Tooltip = "Slams the Jade hammer down right before you land",
		})

		v13 = v12:CreateSlider({
			Name = "Slam height",
			Min = 3,
			Max = 60,
			Default = 15,
			Suffix = function(arg)
				return arg <= 1 and "stud" or "studs"
			end,
			Tooltip = "Slams once the ground is this close beneath you",
		})

		v14 = v12:CreateSlider({
			Name = "Slam fall speed",
			Min = 0,
			Max = 100,
			Default = 10,
			Tooltip = "Only slams once you are dropping this fast",
		})

		v15 = v12:CreateGroup({
			Name = "Slam legit switch",
			Function = function(visible)
				if tbl3.Object then
				end
			end,
			Tooltip = 'Visibly switches items on your hotbar',
		})

		tbl3 = v15:CreateSlider({
			Name = "Slam switch delay",
			Min = 0,
			Max = 1,
			Decimal = 100,
			Default = 0.05,
			Darker = true,
			Suffix = "seconds",
		})

		v16 = v12:CreateToggle({ Name = "Slam limit to items", Tooltip = 'Only works while holding the item it uses' })
	end)

end)

