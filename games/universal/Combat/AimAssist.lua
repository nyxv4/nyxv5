run(function()
    local AimAssist
    local Targets
    local Part
    local FOV
    local Speed
    local CircleColor
    local CircleTransparency
    local CircleFilled
    local CircleThickness
    local CircleObject
    local RangeCircle
    local circleLibrary = vape.Libraries and vape.Libraries.fovcircle
    local RightClick
    local ShowTarget
    local ShakeToggle
    local ShakeStartDistance
    local ShakeMaxDistance
    local ShakeStrength
    local ShakeSpeed
    local ShakeSmoothness
    local ShakeFadeSpeed
    local moveConst = Vector2.new(1, 0.77) * math.rad(0.5)
    local shakeLevel = 0
    local shakeClock = 0
    local shakeScreen = nil
    local shakeSeed = Random.new():NextNumber() * 1000

    local function wrapAngle(num)
	num = num % math.pi
	num -= num >= (math.pi / 2) and math.pi or 0
	num += num < -(math.pi / 2) and math.pi or 0
	return num
    end

    local function shakeProximityTarget()
	if not shakeScreen then return 0 end
	local mousePos = inputService.TouchEnabled and (gameCamera.ViewportSize / 2) or inputService:GetMouseLocation()
	local dist = (shakeScreen - mousePos).Magnitude
	local inner = math.min(ShakeStartDistance.Value, ShakeMaxDistance.Value)
	local outer = math.max(ShakeStartDistance.Value, ShakeMaxDistance.Value)
	if outer <= 0 or dist >= outer then return 0 end
	if inner <= 0 or dist <= inner or outer <= inner then return 1 end
	return (outer - dist) / (outer - inner)
    end

    AimAssist = vape.Categories.Combat:CreateModule({
	Name = 'AimAssist',    Function = function(callback)
		if callback then
			shakeLevel = 0
			shakeClock = 0
			shakeScreen = nil
			if type(mousemoverel) ~= 'function' then
				notif('AimAssist', 'Your executor has no mousemoverel, so AimAssist cannot move your aim here.', 6, 'warning')
				AimAssist:Toggle()
				return
			end
			local ent
			local rightClicked = not RightClick.Enabled or inputService:IsMouseButtonPressed(1)
			AimAssist:Clean(runService.RenderStepped:Connect(function(dt)
				shakeScreen = nil
				shakeClock += dt
				if rightClicked and not vape.gui.ScaledGui.ClickGui.Visible then
					ent = entitylib.EntityMouse({
						Range = FOV.Value,
						Part = Part.Value,
						Players = Targets.Players.Enabled,
						Priority = Targets.Priority and Targets.Priority.Value,
						NPCs = Targets.NPCs.Enabled,
						Wallcheck = Targets.Walls.Enabled,
						Origin = gameCamera.CFrame.Position,
					})

					if ent then
						local facing = gameCamera.CFrame.LookVector
						local new = (ent[Part.Value].Position - gameCamera.CFrame.Position).Unit
						new = new == new and new or Vector3.zero

						if ShowTarget.Enabled then
							targetinfo.Targets[ent] = tick() + 1
						end

						local shakeViewport, shakeOnScreen = gameCamera:WorldToViewportPoint(ent[Part.Value].Position)
						shakeScreen = (shakeOnScreen and shakeViewport.Z > 0) and Vector2.new(shakeViewport.X, shakeViewport.Y) or nil

						if new ~= Vector3.zero then
							local diffYaw = wrapAngle(math.atan2(facing.X, facing.Z) - math.atan2(new.X, new.Z))
							local diffPitch = math.asin(facing.Y) - math.asin(new.Y)
							local angle = Vector2.new(diffYaw, diffPitch)
								// (moveConst * UserSettings():GetService('UserGameSettings').MouseSensitivity)

							angle *= math.min(Speed.Value * dt, 1)
							if shakeLevel > 0.001 then
								local t = shakeClock * (ShakeSpeed and ShakeSpeed.Value or 2.5)
								local px = (ShakeStrength and ShakeStrength.Value or 0) * shakeLevel * 2
								angle += Vector2.new(math.noise(t, shakeSeed, 0), math.noise(shakeSeed, t * 0.9, 0)) * px
							end
							mousemoverel(angle.X, angle.Y)
						end
					end
				end
					local shakeTarget = (ShakeToggle and ShakeToggle.Enabled and ShakeStartDistance and ShakeMaxDistance) and shakeProximityTarget() or 0
					local shakeRate = (shakeTarget > shakeLevel)
						and (ShakeSmoothness and ShakeSmoothness.Value or 8)
						or (ShakeFadeSpeed and ShakeFadeSpeed.Value or 10)
					shakeLevel += (shakeTarget - shakeLevel) * (1 - math.exp(-shakeRate * dt))
					if shakeLevel < 0.001 and shakeTarget == 0 then shakeLevel = 0 end
			end))

			if RightClick.Enabled then
				AimAssist:Clean(inputService.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton2 then
						ent = nil
						rightClicked = true
					end
				end))

				AimAssist:Clean(inputService.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton2 then
						rightClicked = false
					end
				end))
			end
		end
	end,
	Tooltip = 'Smoothly aims at the closest target',
    })
    Targets = AimAssist:CreateTargets({ Players = true })
    Part = AimAssist:CreateDropdown({
	Name = 'Part',
	List = { 'RootPart', 'Head' },
    })
    FOV = AimAssist:CreateSlider({
	Name = 'FOV',
	Min = 0,
	Max = 1000,
	Default = 100,
	Function = function(val)
		if CircleObject then
			CircleObject.Radius = val
		end
	end,
    })
    Speed = AimAssist:CreateSlider({
	Name = 'Speed',
	Min = 0,
	Max = 30,
	Default = 15,
    })    RangeCircle = AimAssist:CreateGroup({
		Name = 'Range Circle',
		Function = function(callback)
			if CircleObject then
				CircleObject:Destroy()
				CircleObject = nil
			end
			if callback and circleLibrary and circleLibrary.New then
				CircleObject = circleLibrary.New({
					Name = 'AimAssistFOV',
					Parent = vape.gui,
					Visible = function()
						return AimAssist.Enabled and RangeCircle.Enabled and not vape.gui.ScaledGui.ClickGui.Visible
					end,
					Radius = function()
						return FOV.Value
					end,
					Colour = function()
						return Color3.fromHSV(CircleColor.Hue, CircleColor.Sat, CircleColor.Value)
					end,
					Thickness = function()
						return CircleThickness.Value
					end,
					Transparency = function()
						return CircleTransparency.Value
					end,
					Filled = function()
						return CircleFilled.Enabled
					end
				})
			end
		end,
    })
    CircleColor = RangeCircle:CreateColorSlider({
		Name = 'Circle Colour',
		Function = function() end,
		Darker = true,
    })
    CircleTransparency = RangeCircle:CreateSlider({
		Name = 'Transparency',
		Min = 0,
		Max = 1,
		Decimal = 10,
		Default = 0.5,
		Darker = true,
    })
    CircleFilled = RangeCircle:CreateToggle({
		Name = 'Circle Filled',
		Darker = true,
    })
    CircleThickness = RangeCircle:CreateSlider({
		Name = 'Circle thickness',
		Min = 1,
		Max = 8,
		Default = 1,
		Darker = true,
		Tooltip = 'Width of the ring in pixels'
    })
    RightClick = AimAssist:CreateToggle({
	Name = 'Require right click',
	Function = function()
		if AimAssist.Enabled then
			AimAssist:Toggle()
			AimAssist:Toggle()
		end
	end,
    })
    ShowTarget = AimAssist:CreateToggle({
	Name = 'Show target info',
    })
    ShakeGroup = AimAssist:CreateGroup({
	Name = 'Proximity Shake',
	Default = true,
    })
    ShakeToggle = ShakeGroup:CreateToggle({
	Name = 'Enabled',
	Default = true,
	Darker = true,
    })
    ShakeStartDistance = ShakeGroup:CreateSlider({
	Name = 'Start distance',
	Min = 0,
	Max = 500,
	Default = 50,
	Darker = true,
	Tooltip = 'Screen distance (px) where shake is at full strength'
    })
    ShakeMaxDistance = ShakeGroup:CreateSlider({
	Name = 'Max distance',
	Min = 0,
	Max = 1500,
	Default = 300,
	Darker = true,
	Tooltip = 'Screen distance (px) where shake turns off'
    })
    ShakeStrength = ShakeGroup:CreateSlider({
	Name = 'Strength',
	Min = 0,
	Max = 10,
	Default = 2,
	Darker = true,
	Tooltip = 'Overall shake intensity, 0 disables'
    })
    ShakeSpeed = ShakeGroup:CreateSlider({
	Name = 'Speed',
	Min = 0.1,
	Max = 20,
	Default = 2.5,
	Decimal = 10,
	Darker = true,
	Tooltip = 'Frequency of the shake'
    })
    ShakeSmoothness = ShakeGroup:CreateSlider({
	Name = 'Smoothness',
	Min = 0.5,
	Max = 20,
	Default = 8,
	Decimal = 10,
	Darker = true,
	Tooltip = 'How quickly shake fades in'
    })
    ShakeFadeSpeed = ShakeGroup:CreateSlider({
	Name = 'Fade speed',
	Min = 0.5,
	Max = 30,
	Default = 12,
	Decimal = 10,
	Darker = true,
	Tooltip = 'How quickly shake fades out'
    })
end)
