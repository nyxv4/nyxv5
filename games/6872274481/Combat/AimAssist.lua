run(function()
	local AimAssist
	local AimMode
	local Mode
	local Targets
	local Sort
	local AimPart
	local AimSpeed
	local Smoothness
	local Shake
	local Distance
	local AngleSlider
	local StrafeIncrease
	local BlockBreak
	local KillauraTarget
	local ClickAim
	local Mouse
	local Limit
	local Debug
	
	local cache = setmetatable({}, {__mode = 'k'})
	
	local function getAim(ent)
		if AimPart.Value == 'Closest' then
			local cached = cache[ent.Character]
			if not cached or tick() - cached.t > 0.5 then
				cached = {parts = ent.Character:GetChildren(), t = tick()}
				cache[ent.Character] = cached
			end
			local localPosition, magnitude, part = inputService.TouchEnabled and gameCamera.ViewportSize / 2 or inputService:GetMouseLocation(), 9e9, nil
			for _, v in cached.parts do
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
	
	local started, lasttarget, nextsearch, shakeClock, lastShakeYaw = 0, nil, 0, 0, 0
	local DebugAt = 0
	local function shakeSample(dt)
		if Shake.Value <= 0 then return 0, 0 end
		shakeClock += dt
		local s = math.sin(shakeClock * 18)
		return s * Shake.Value * 0.005, s * math.rad(Shake.Value * 0.035)
	end
	local function aimError(localcframe, targetPos)
		local toTarget = targetPos - localcframe.Position
		local flatTo = Vector3.new(toTarget.X, 0, toTarget.Z)
		local flatLook = Vector3.new(localcframe.LookVector.X, 0, localcframe.LookVector.Z)
		if flatTo.Magnitude <= 0.001 or flatLook.Magnitude <= 0.001 then return 0 end
		return math.acos(math.clamp(flatLook.Unit:Dot(flatTo.Unit), -1, 1))
	end
	local aimfuncs = {
		Simple = function(localcframe, ent, fps)
			local ox, yaw = shakeSample(fps)
			local bodyPos = getAim(ent)
			local dist = math.max((bodyPos - localcframe.Position).Magnitude, 0.5)
			yaw += math.atan(ox / dist)
			local speed = (AimSpeed.Value + (StrafeIncrease.Enabled and (inputService:IsKeyDown(Enum.KeyCode.A) or inputService:IsKeyDown(Enum.KeyCode.D)) and 10 or 0)) / Smoothness.Value
			speed = speed * math.clamp(0.65 + aimError(localcframe, bodyPos) * 1.2, 0.65, 1.5)
			local cframe = localcframe:Lerp(CFrame.lookAt(localcframe.p, bodyPos), speed * fps)
			return cframe * CFrame.Angles(0, yaw, 0), speed, yaw
		end,
		Adaptive = function(localcframe, ent, fps)
			local ox, yaw = shakeSample(fps)
			local bodyPos = getAim(ent)
			local dist = math.max((bodyPos - localcframe.Position).Magnitude, 0.5)
			yaw += math.atan(ox / dist)
			local t = math.min(tick() - started, 1)
			local prog = t < 0.5 and 4 * t * t * t or 1 - math.pow(-2 * t + 2, 3) / 2
			local speed = ((AimSpeed.Value * 0.1 * prog) + (1 - prog) + (StrafeIncrease.Enabled and (inputService:IsKeyDown(Enum.KeyCode.A) or inputService:IsKeyDown(Enum.KeyCode.D)) and 10 or 5)) / Smoothness.Value
			local cframe = localcframe:Lerp(CFrame.lookAt(localcframe.p, bodyPos), speed * fps)
			return cframe * CFrame.Angles(0, yaw, 0), speed, yaw
		end
	}
	
	AimAssist = vape.Categories.Combat:CreateModule({
		Name = 'AimAssist',
		ExtraText = function() return Mode.Value end,
		Function = function(callback)
			if callback then
				local rotate = 0
				shakeClock = 0
				local bindName = 'NYXAimAssist'..httpService:GenerateGUID(false)
				local function update(dt)
					dt = dt or 1 / 60
					local blocked, ent
					if entitylib.isAlive then
						entitylib.character.Humanoid.AutoRotate = tick() > rotate
	
						blocked = Mouse.Enabled and not inputService:IsMouseButtonPressed(0) and (tick() - bedwars.SwordController.lastSwing) > 0.15
						blocked = blocked or (ClickAim.Enabled and (tick() - bedwars.SwordController.lastSwing) > 0.3)
						blocked = blocked or (BlockBreak.Enabled and (tick() - store.lastHit) < 0.3)
						blocked = blocked or (Limit.Enabled and store.hand.toolType ~= 'sword')
	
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
								lastShakeYaw = 0
								local viewport = gameCamera:WorldToViewportPoint(getAim(ent))
								local pos = (Vector2.new(viewport.X, viewport.Y) - inputService:GetMouseLocation()) * (speed / 15)
								mousemoverel(pos.X, pos.Y)
							elseif perspective == 'First person' or (perspective == 'Dynamic' and firstPerson) then
								if not firstPerson then return end
								local cframe, _, yaw = aimfuncs[Mode.Value](gameCamera.CFrame * CFrame.Angles(0, -lastShakeYaw, 0), ent, dt)
								lastShakeYaw = yaw
								gameCamera.CFrame = cframe
							elseif perspective == 'Third person' or (perspective == 'Dynamic' and not firstPerson) then
								if firstPerson then return end
								lastShakeYaw = 0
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

					if Debug.Enabled and tick() - DebugAt > 1.5 then
						DebugAt = tick()
						local fp = entitylib.isAlive and entitylib.character.Head.LocalTransparencyModifier == 1
						local branch = not entitylib.isAlive and 'dead'
							or blocked and 'blocked'
							or not ent and 'no target'
							or AimMode.Value == 'Mouse' and 'mouse'
							or (AimMode.Value == 'First person' or (AimMode.Value == 'Dynamic' and fp)) and (fp and 'camera' or 'camera(skip:third person)')
							or 'root'
						print(string.format('[NYX aim] branch=%s mode=%s ent=%s dist=%s aim=%.1f/%.1f shake=%.0f',
							branch, Mode.Value,
							ent and (ent.Player and ent.Player.Name or 'npc') or '-',
							ent and tostring(math.floor((ent.RootPart.Position - entitylib.character.RootPart.Position).Magnitude)) or '-',
							AimSpeed.Value, Smoothness.Value, Shake.Value))
					end
				end
				runService:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value, update)
				AimAssist:Clean(function()
					runService:UnbindFromRenderStep(bindName)
				end)
			else
				lasttarget = nil
				shakeClock = 0
				lastShakeYaw = 0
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
		Default = 8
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
	Shake = AimAssist:CreateSlider({
		Name = 'Shake',
		Min = 0,
		Max = 100,
		Default = 30,
		Tooltip = 'Adds random jitter to look more human'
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
	Debug = AimAssist:CreateToggle({
		Name = 'Debug',
		Darker = true,
		Tooltip = 'Prints aim pipeline state to the console'
	})
end)
