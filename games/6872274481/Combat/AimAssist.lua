run(function()
	local AimAssist
	local AimMode
	local Mode
	local Targets
	local Sort
	local AimPart
	local AimSpeed
	local Smoothness
	local ShakeToggle
	local ShakeGroup
	local ShakeStartDistance
	local ShakeMaxDistance
	local ShakeStrength
	local ShakeSpeed
	local ShakeSmoothness
	local ShakeFadeSpeed
	local Distance
	local AngleSlider
	local StrafeIncrease
	local BlockBreak
	local KillauraTarget
	local ClickAim
	local Mouse
	local Limit
	
	local rng = Random.new()
	local cache = setmetatable({}, {__mode = 'k'})
	local shakeLevel = 0
	local shakeClock = 0
	local shakeSeed = rng:NextNumber() * 1000

	local function shakeJitter()
		if shakeLevel <= 0.001 or not ShakeStrength or ShakeStrength.Value <= 0 then return Vector3.zero end
		local t = shakeClock * (ShakeSpeed and ShakeSpeed.Value or 2.5)
		local fine = t * 3.7
		local s = ShakeStrength.Value * shakeLevel * 3
		return Vector3.new(
			math.noise(t, shakeSeed, 0) * 0.65 + math.noise(fine, shakeSeed * 1.31, 0) * 0.35,
			math.noise(shakeSeed, t * 0.9, 0) * 0.65 + math.noise(shakeSeed * 1.17, fine * 0.9, 0) * 0.35,
			math.noise(t * 0.7, shakeSeed * 0.7, 0)
		) * s
	end
	
	local function getAim(ent)
		if AimPart.Value == 'Closest' then
			if not cache[ent.Character] then
				cache[ent.Character] = ent.Character:GetChildren()
			end
			local localPosition, magnitude, part = inputService.TouchEnabled and gameCamera.ViewportSize / 2 or inputService:GetMouseLocation(), 9e9, nil
			for _, v in cache[ent.Character] do
				if v and v.Parent and v:IsA('BasePart') then
					local position, vis = gameCamera:WorldToViewportPoint(v.Position)
					if vis then
						local mag = (localPosition - Vector2.new(position.X, position.Y)).Magnitude
						if mag < magnitude then
							magnitude = mag
							part = v
						end
					end
				end
			end
			if part then
				return part.Position
			end
		end
		return ent.RootPart.Position
	end
	
	local started, lasttarget, nextsearch = 0, nil, 0
	local aimfuncs = {
		Simple = function(localcframe, ent, fps)
			local speed = (AimSpeed.Value + (StrafeIncrease.Enabled and (inputService:IsKeyDown(Enum.KeyCode.A) or inputService:IsKeyDown(Enum.KeyCode.D)) and 10 or 0)) / Smoothness.Value
			return localcframe:Lerp(CFrame.lookAt(localcframe.p, getAim(ent) + shakeJitter() * fps), speed * fps), speed
		end,
		Adaptive = function(localcframe, ent, fps)
			local t = math.min(tick() - started, 1)
			local prog = t < 0.5 and 4 * t * t * t or 1 - math.pow(-2 * t + 2, 3) / 2
			local speed = ((AimSpeed.Value * 0.1 * prog) + (1 - prog) + (StrafeIncrease.Enabled and (inputService:IsKeyDown(Enum.KeyCode.A) or inputService:IsKeyDown(Enum.KeyCode.D)) and 10 or 5)) / Smoothness.Value
			return localcframe:Lerp(CFrame.lookAt(localcframe.p, getAim(ent) + shakeJitter() * fps), speed * fps), speed
		end
	}
	
	AimAssist = vape.Categories.Combat:CreateModule({
		Name = 'AimAssist',
		ExtraText = function() return Mode.Value end,
		Function = function(callback)
			if callback then
				local rotate = 0
				shakeLevel = 0
				shakeClock = 0
				local shakeBindName = 'nyxAimAssistShake'
				AimAssist:Clean(function()
					pcall(function() runService:UnbindFromRenderStep(shakeBindName) end)
				end)
				runService:BindToRenderStep(shakeBindName, Enum.RenderPriority.Camera.Value + 2, function(dt)
					dt = math.min(dt, 1 / 30)
					shakeClock += dt
					local target = 0
					if ShakeToggle and ShakeToggle.Enabled and ShakeStartDistance and ShakeMaxDistance and entitylib.isAlive and entitylib.List then
						local inner = math.min(ShakeStartDistance.Value, ShakeMaxDistance.Value)
						local outer = math.max(ShakeStartDistance.Value, ShakeMaxDistance.Value)
						local mousePos = inputService.TouchEnabled and (gameCamera.ViewportSize / 2) or inputService:GetMouseLocation()
						local bestDist = math.huge
						for _, ent in entitylib.List do
							local part = ent and ent.RootPart
							if part and part.Parent and ent.Targetable and entitylib.targetCheck(ent) and entitylib.isVulnerable(ent)
								and (not ent.Player or (Targets and Targets.Players and Targets.Players.Enabled))
								and (not ent.NPC or (Targets and Targets.NPCs and Targets.NPCs.Enabled)) then
								local vp, onScr = gameCamera:WorldToViewportPoint(part.Position)
								if onScr and vp.Z > 0 then
									local dist = (Vector2.new(vp.X, vp.Y) - mousePos).Magnitude
									if dist < bestDist then bestDist = dist end
								end
							end
						end
						if bestDist < outer then
							target = (inner <= 0 or bestDist <= inner or outer <= inner) and 1 or (outer - bestDist) / (outer - inner)
						end
					end
					local rate = (target > shakeLevel)
						and (ShakeSmoothness and ShakeSmoothness.Value or 8)
						or (ShakeFadeSpeed and ShakeFadeSpeed.Value or 10)
					shakeLevel += (target - shakeLevel) * (1 - math.exp(-rate * dt))
					if shakeLevel < 0.001 and target == 0 then shakeLevel = 0 end
					if shakeLevel <= 0.001 or not ShakeStrength or ShakeStrength.Value <= 0 then return end
					local t = shakeClock * (ShakeSpeed and ShakeSpeed.Value or 2.5)
					local fine = t * 3.7
					local amp = math.rad(ShakeStrength.Value * 0.5 * shakeLevel)
					local yaw = (math.noise(t, shakeSeed, 0) * 0.65 + math.noise(fine, shakeSeed * 1.31, 0) * 0.35) * amp
					local pitch = (math.noise(shakeSeed, t * 0.9, 0) * 0.65 + math.noise(shakeSeed * 1.17, fine * 0.9, 0) * 0.35) * amp
					local roll = math.noise(t * 0.7, shakeSeed * 0.7, 0) * amp * 0.4
					gameCamera.CFrame = gameCamera.CFrame * CFrame.Angles(pitch, yaw, roll)
				end)
				AimAssist:Clean(runService.PostSimulation:Connect(function(dt)
					if entitylib.isAlive then
						entitylib.character.Humanoid.AutoRotate = tick() > rotate
	
						local blocked = Mouse.Enabled and not inputService:IsMouseButtonPressed(0) and (tick() - bedwars.SwordController.lastSwing) > 0.15
						blocked = blocked or (ClickAim.Enabled and (tick() - bedwars.SwordController.lastSwing) > 0.3)
						blocked = blocked or (BlockBreak.Enabled and (tick() - store.lastHit) < 0.3)
						blocked = blocked or (Limit.Enabled and store.hand.toolType ~= 'sword')
	
						local ent
						if not blocked then
							if entitylib.isAlive and lasttarget and lasttarget.Character and lasttarget.Character.Parent and lasttarget.RootPart and lasttarget.RootPart.Parent and lasttarget.Targetable and entitylib.isVulnerable(lasttarget) and (entitylib.character.RootPart.Position - lasttarget.RootPart.Position).Magnitude <= Distance.Value and not (Targets.Walls.Enabled and entitylib.Wallcheck(entitylib.character.RootPart.Position, lasttarget.RootPart.Position, Targets.Walls.Enabled, lasttarget)) and tick() < nextsearch then
								ent = lasttarget
							else
								local target = store.KillauraTarget
								ent = KillauraTarget.Enabled and entitylib.isAlive and target and target.Character and target.Character.Parent and target.RootPart and target.RootPart.Parent and target.Targetable and entitylib.isVulnerable(target) and (entitylib.character.RootPart.Position - target.RootPart.Position).Magnitude <= Distance.Value and not (Targets.Walls.Enabled and entitylib.Wallcheck(entitylib.character.RootPart.Position, target.RootPart.Position, Targets.Walls.Enabled, target)) and target or entitylib.EntityPosition({
									Range = Distance.Value,
									Part = 'RootPart',
									Wallcheck = Targets.Walls.Enabled,
									Players = Targets.Players.Enabled,
									NPCs = Targets.NPCs.Enabled,
									Priority = Targets.Priority.Value,
									Sort = sortmethods[Sort.Value]
								})
								if ent ~= lasttarget then
									started = tick()
								end
								lasttarget = ent
								nextsearch = tick() + 1
							end
						end
	
						if ent then
							local root = entitylib.character.RootPart
							local delta = (ent.RootPart.Position - root.Position)
							local localfacing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
							local horizontal = delta * Vector3.new(1, 0, 1)
							local angle = localfacing.Magnitude > 0 and horizontal.Magnitude > 0 and math.acos(math.clamp(localfacing.Unit:Dot(horizontal.Unit), -1, 1)) or 0
							if angle >= (math.rad(AngleSlider.Value) / 2) then
								return
							end
							targetinfo.Targets[ent] = tick() + 1
	
							local firstPerson = entitylib.character.Head.LocalTransparencyModifier == 1
							local perspective = AimMode.Value
							if perspective == 'Mouse' then
								local cframe, speed = aimfuncs[Mode.Value](gameCamera.CFrame, ent, dt)
								local viewport = gameCamera:WorldToViewportPoint(cframe.Position)
								local pos = (Vector2.new(viewport.X, viewport.Y) - inputService:GetMouseLocation()) * (speed / 15)
								mousemoverel(pos.X, pos.Y)
							elseif perspective == 'First person' or (perspective == 'Dynamic' and firstPerson) then
								if not firstPerson then return end
								local cframe = aimfuncs[Mode.Value](gameCamera.CFrame, ent, dt)
								gameCamera.CFrame = cframe
							elseif perspective == 'Third person' or (perspective == 'Dynamic' and not firstPerson) then
								if firstPerson then return end
								local cframe = aimfuncs[Mode.Value](root.CFrame, ent, dt)
								local direction = cframe.LookVector * Vector3.new(1, 0, 1)
								if direction.Magnitude > 0 then
									entitylib.character.Humanoid.AutoRotate = false
									root.CFrame = CFrame.lookAlong(root.Position, direction)
									rotate = tick() + 0.1
								end
							end
						end
					else
						lasttarget = nil
					end
				end))
			else
				lasttarget = nil
				shakeLevel = 0
				shakeClock = 0
				if entitylib.isAlive then
					entitylib.character.Humanoid.AutoRotate = true
				end
			end
		end,
		Tooltip = 'Smoothly aims at the closest target while holding a sword'
	})
	Targets = AimAssist:CreateTargets({
		Players = true,
		Walls = true
	})
	
	AimMode = AimAssist:CreateDropdown({
		Name = 'Aim perspective',
		Tooltip = 'How your aim is moved: camera, character, mouse or picked by your view',
		List = {'First person', 'Third person', 'Dynamic'},
		Default = 'First person'
	})
	Mode = AimAssist:CreateDropdown({
		Name = 'Mode',
		List = {'Simple', 'Adaptive'},
		Tooltip = 'Simple - smooth aiming\nAdaptive - tracks targets more closely',
		Default = 'Simple'
	})
	local methods = {'Angle', 'Damage', 'Distance'}
	for _, v in sortlist do
		if not table.find(methods, v) then
			table.insert(methods, v)
		end
	end
	ClickAim = AimAssist:CreateToggle({
		Name = 'Click aim',
		Default = true
	})
	Mouse = AimAssist:CreateToggle({Name = 'Require mouse down'})
	StrafeIncrease = AimAssist:CreateToggle({Name = 'Strafe increase'})
	BlockBreak = AimAssist:CreateToggle({Name = 'Check block break'})
	KillauraTarget = AimAssist:CreateToggle({Name = 'Use killaura target'})
	AimSpeed = AimAssist:CreateSlider({
		Name = 'Aim speed',
		Min = 1,
		Max = 20,
		Default = 6
	})
	Smoothness = AimAssist:CreateSlider({
		Name = 'Smoothness',
		Min = 1,
		Max = 20,
		Default = 1,
		Decimal = 10,
		Tooltip = 'Softens the aim, 1 leaves it unchanged'
	})
	Distance = AimAssist:CreateSlider({
		Name = 'Distance',
		Min = 1,
		Max = 30,
		Default = 30,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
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
	AngleSlider = AimAssist:CreateSlider({
		Name = 'Max angle',
		Min = 1,
		Max = 360,
		Default = 70
	})
	Limit = AimAssist:CreateToggle({
		Name = 'Limit to items',
		Tooltip = 'Only works while holding the item it uses'
	})
	Sort = AimAssist:CreateDropdown({
		Name = 'Target mode',
		List = methods,
		Default = 'Angle',
		Tooltip = TARGET_MODE_TOOLTIP
	})
	AimPart = AimAssist:CreateDropdown({
		Name = 'Target area',
		List = {'Center', 'Closest'},
		Default = 'Center'
	})
end)
