run(function()
	local Main = vape.Libraries.mergedModule(kits, {
		Name = 'ZephyrDisabler',
		Category = 'Ability',
		Tooltip = 'Raises your speed with the Zephyr kit and air jumps before TP Down'
	})

run(function()
	local Speed
	local Value
	local WallCheck
	local AlwaysJump
	local measuredSpeed = 0
	local lastPosition, engineSpeed, lastPush = nil, 0, 0
	local ZephyrSpeeds = {}

	local function zephyrSpeed(stacks)
		stacks = math.floor(tonumber(stacks) or 0)
		if stacks < 1 then return nil end
		local option = ZephyrSpeeds[math.min(stacks, 5)]
		return option and option.Value or nil
	end

	local function movementSpeed()
		if not entitylib.isAlive then return Value.Value end
		local equipped = store.equippedKit
		if equipped == nil or equipped == '' then
			equipped = lplr:GetAttribute('PlayingAsKit') or lplr:GetAttribute('PlayingAsKits')
		end
		local kit = string.lower(tostring(equipped or ''))
		if kit:find('wind_walker', 1, true) or kit:find('zephyr', 1, true) then
			local speed = zephyrSpeed(type(getWindStacks) == 'function' and getWindStacks() or 0)
			if speed then return speed end
		end
		return Value.Value
	end

	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true

	Speed = Main:Part({
		Label = 'Speed',
		Name = 'ZephyrDisabler',
		Category = 'Ability',
		Function = function(callback)
			frictionTable.ZephyrDisabler = callback or nil
			updateVelocity()
			local speedModule = vape.Modules.Speed
			local speedBlatant = speedModule and speedModule.Enabled and speedModule.Options.Mode and speedModule.Options.Mode.Value == 'Blatant'
			pcall(function()
				debug.setconstant(bedwars.WindWalkerController.updateSpeed, 7, (callback or speedBlatant) and 'constantSpeedMultiplier' or 'moveSpeedMultiplier')
			end)
			if not callback and not speedBlatant then
				pcall(function()
					bedwars.StatefulEntityKnockbackController.lastImpulseTime = time()
				end)
			end

			if callback then
				lastPosition, engineSpeed, lastPush, measuredSpeed = nil, 0, 0, 0
				Speed:Clean(runService.PreSimulation:Connect(function(dt)
					bedwars.StatefulEntityKnockbackController.lastImpulseTime = math.huge
					if not entitylib.isAlive then return end
					if (Fly and Fly.Enabled) or (LongJump and LongJump.Enabled) then return end

					local root = entitylib.character.RootPart
					local position = root.Position
					local travelled = lastPosition and (position - lastPosition) or Vector3.zero
					lastPosition = position
					local achieved = math.min(Vector3.new(travelled.X, 0, travelled.Z).Magnitude / math.max(dt, 1e-4), 500)
					engineSpeed = engineSpeed + (math.max(achieved - lastPush, 0) - engineSpeed) * 0.5
					lastPush = 0
					measuredSpeed = engineSpeed

					local target = movementSpeed()
					bedwars.SprintController:setSpeed(math.min(target, 20))

					local state = entitylib.character.Humanoid:GetState()
					if state == Enum.HumanoidStateType.Climbing then return end

					local moveDirection = AntiFallDirection or entitylib.character.Humanoid.MoveDirection
					local destination = moveDirection * math.max(target - engineSpeed, 0) * dt

					if WallCheck.Enabled and destination.Magnitude > 1e-4 then
						rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
						rayCheck.CollisionGroup = root.CollisionGroup
						local skin = (math.max(root.Size.X, root.Size.Z) / 2) + 0.4
						local half = root.Size.Y / 2

						for _ = 1, 3 do
							local step = destination.Magnitude
							if step <= 1e-4 then break end
							local direction = destination.Unit
							local back = root.Position - direction * skin
							local distance, normal
							for _, height in {0, half * 0.8, -half * 0.8} do
								local origin = back + Vector3.new(0, height, 0)
								local hit = workspace:Raycast(origin, direction * (step + skin * 6), rayCheck)
								if hit and (not distance or hit.Distance < distance) then
									distance, normal = hit.Distance, hit.Normal
								end
							end
							if not distance then break end
							local approach = -direction:Dot(normal)
							if approach <= 1e-4 then break end
							local into = -destination:Dot(normal)
							local allowed = (distance - skin) * approach - skin
							if into <= allowed then break end
							destination += normal * (into - allowed)
						end
					end

					root.CFrame += destination
					lastPush = destination.Magnitude / math.max(dt, 1e-4)
					measuredSpeed = engineSpeed + lastPush

					if AlwaysJump.Enabled and (state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed) and moveDirection ~= Vector3.zero then
						entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
					end
				end))
			else
				bedwars.SprintController:setSpeed(bedwars.SprintController:isSprinting() and 20 or 14)
			end
		end,
		ExtraText = function()
			return math.floor(measuredSpeed) .. ' studs/s'
		end,
		Tooltip = 'Raises your speed with the Zephyr kit'
	})

	Value = Speed:CreateSlider({
		Name = 'Base Speed',
		Min = 1,
		Max = 80,
		Default = 23,
		Suffix = ' studs/s',
		Tooltip = 'Speed with zero wind stacks'
	})

	for index = 1, 5 do
		ZephyrSpeeds[index] = Speed:CreateSlider({
			Name = 'Zephyr ' .. index .. ' stack',
			Min = 1,
			Max = 80,
			Default = 21 + index,
			Suffix = ' studs/s'
		})
	end

	WallCheck = Speed:CreateToggle({
		Name = 'Wall Check',
		Default = true
	})
	AlwaysJump = Speed:CreateToggle({
		Name = 'Always Jump'
	})
	Speed:CreateButton({
		Name = 'Reset to Legit Speeds',
		Function = function()
			Value:SetValue(20)
			for index = 1, 5 do
				ZephyrSpeeds[index]:SetValue(21 + index)
			end
		end,
	})
end)

run(function()
	local AutoZephyr
	local Lead
	
	local TeleportLimits: {[string]: number} = {
	    Fly = 2,
	    InfiniteJump = 2
	}
	
	local function GetPullIn(): number?
	    if vape.FloatExempt then
	        return nil
	    end
	    local TPDown = vape.Modules.TPDown
	    if TPDown and TPDown.Enabled then
	        return TPDown.PullIn
	    end
	
	    local AirTime: number = tick() - (entitylib.character.AirTime or tick())
	    for Name: string, Limit: number in TeleportLimits do
	        local Module = vape.Modules[Name]
	        local Option = Module and Module.Options["TP Down"]
	        if Module and Module.Enabled and Option and Option.Enabled then
	            return Limit - AirTime
	        end
	    end
	    return nil
	end
	
	AutoZephyr = Main:Part({
		Label = 'Auto air jump',
	    Name = "AutoZephyr",
	    Category = "Ability",
	    Function = function(Callback: boolean)
	        if Callback then
	            local Humanoid: Humanoid? = nil
	            local StateConnection: RBXScriptConnection? = nil
	            local Used: number = 0
	            local NextJump: number = 0
	
	            AutoZephyr:Clean(function()
	                if StateConnection then
	                    StateConnection:Disconnect()
	                    StateConnection = nil
	                end
	            end)
	
	            AutoZephyr:Clean(runService.PreSimulation:Connect(function()
	                if not entitylib.isAlive or vape.MovementOwner then
	                    return
	                end
	
	                if entitylib.character.Humanoid ~= Humanoid then
	                    if StateConnection then
	                        StateConnection:Disconnect()
	                    end
	                    Humanoid = entitylib.character.Humanoid
	                    Used = 0
	                    StateConnection = entitylib.character.Humanoid.StateChanged:Connect(function(Old: Enum.HumanoidStateType, New: Enum.HumanoidStateType)
	                        if New == Enum.HumanoidStateType.Landed then
	                            Used = 0
	                        elseif Old == Enum.HumanoidStateType.Freefall and New == Enum.HumanoidStateType.Jumping then
	                            Used += 1
	                        end
	                    end)
	                end
	
	                if entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air or NextJump > tick() then
	                    return
	                end
	
	                local Controller = bedwars.JumpHeightController
	                local Allowed: number = Controller and Controller.allowedAirJumps or 0
	                local PullIn: number? = GetPullIn()
	                if Used < Allowed and PullIn and PullIn <= Lead.Value then
	                    NextJump = tick() + 0.25
	                    pcall(function() bedwars.Client:Get("NotifyAirJump"):SendToServer() end)
	                    entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	                    entitylib.character.AirTime = tick()
	                end
	            end))
	        end
	    end,
	    Tooltip = 'Uses an air jump before a TP Down pulls you down'
	})
	
	Lead = AutoZephyr:CreateSlider({
	    Name = "Lead",
	    Min = 0.05,
	    Max = 0.5,
	    Default = 0.15,
	    Decimal = 100,
	    Suffix = function(Val: number)
	        return Val == 1 and "second" or "seconds"
	    end,
	    Tooltip = 'How long before the pull down to jump'
	})
end)

run(function()
    local old, hook

    local function setEffect(visible)
        local zephyreffect = lplr.PlayerGui:FindFirstChild('WindWalkerEffect', true)
        if zephyreffect then
            zephyreffect.Visible = visible
        end
    end

    Main:Part({
		Label = 'Hide status indicator',
        Name = 'CleanKit',
        Function = function(callback)
            local controller = bedwars.WindWalkerController
            if callback then
                if not hook then
                    old = controller.spawnOrb
                    hook = function() end
                    controller.spawnOrb = hook
                end
                setEffect(false)
            else
                if hook and controller.spawnOrb == hook then
                    controller.spawnOrb = old
                end
                hook, old = nil, nil
                setEffect(true)
            end
        end,
        Tooltip = 'Removes the Zephyr status display',
        Category = 'Hud'
    })
end)

end)

