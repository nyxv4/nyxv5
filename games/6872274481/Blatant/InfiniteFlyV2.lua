run(function()
	local InfiniteFlyV2
	local HiddenPart
	local Conn
	local saved
	local landing, armedAt, told
	local settle = 0
	local TOP, BOTTOM, ARM_TIME = 210, -75, 0.1
	local oldTransparency = setmetatable({}, {__mode = 'k'})
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Exclude
	rayCheck.RespectCanCollide = true

	local function hideCharacter()
		if not entitylib.isAlive then return end
		for _, v in entitylib.character.Character:GetDescendants() do
			if v:IsA('BasePart') and v.Transparency < 1 and oldTransparency[v] == nil then
				oldTransparency[v] = v.Transparency
				v.Transparency = 1
			end
		end
	end

	local function revertCharacter()
		for part, value in oldTransparency do
			if part.Parent and part.Transparency >= 1 then
				part.Transparency = value
			end
		end
		table.clear(oldTransparency)
	end

	local function saveNoFall()
		local module = vape.Modules.NoFallDamage
		if not module then return end
		if not saved then
			saved = {Enabled = module.Enabled, Mode = module.Options.Mode.Value}
		end
		if module.Enabled then
			module:Toggle()
		end
		armedAt = nil
	end

	local function armNoFall(on)
		local module = vape.Modules.NoFallDamage
		if not module then
			armedAt = armedAt or 0
			return
		end
		if on and module.Options.Mode.Value ~= 'Blatant' then
			module.Options.Mode:SetValue('Blatant')
		end
		if module.Enabled ~= on then
			module:Toggle()
		end
		if on then
			armedAt = armedAt or tick()
		else
			armedAt = nil
		end
	end

	local function restoreNoFall()
		local module, state = vape.Modules.NoFallDamage, saved
		saved, armedAt = nil, nil
		if not (module and state) then return end
		if module.Enabled and not state.Enabled then
			module:Toggle()
		end
		if module.Options.Mode.Value ~= state.Mode then
			module.Options.Mode:SetValue(state.Mode)
		end
		if state.Enabled and not module.Enabled then
			module:Toggle()
		end
	end

	local function teardown()
		if Conn then
			Conn:Disconnect()
			Conn = nil
		end
		if HiddenPart then
			HiddenPart:Destroy()
			HiddenPart = nil
		end
		revertCharacter()
		landing, told = false, false
		if entitylib.isAlive then
			gameCamera.CameraSubject = entitylib.character.Humanoid
		end
	end

	local function touchDown(root, y)
		root.CFrame = CFrame.new(root.Position.X, y + 0.1, root.Position.Z) * root.CFrame.Rotation
		root.AssemblyLinearVelocity = Vector3.zero
		teardown()
		settle += 1
		local id = settle
		task.spawn(function()
			local waited = 0
			repeat
				waited += task.wait()
			until settle ~= id or waited > 1 or not entitylib.isAlive or entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air
			task.wait(0.5)
			if settle == id then
				restoreNoFall()
			end
		end)
	end

	local function step()
		if shared.vape ~= vape or vape.Loaded == nil then
			teardown()
			return
		end
		if not entitylib.isAlive then
			if InfiniteFlyV2.Enabled then
				InfiniteFlyV2:Toggle()
			else
				teardown()
				restoreNoFall()
			end
			return
		end
		local root = entitylib.character.RootPart
		local pos = root.Position
		HiddenPart.CFrame = CFrame.new(pos.X, HiddenPart.Position.Y, pos.Z)
		if pos.Y < BOTTOM then
			root.CFrame = CFrame.new(pos.X, TOP, pos.Z)
			return
		end

		local hip = entitylib.character.HipHeight
		local fall = math.max(-root.AssemblyLinearVelocity.Y, 0)
		local near = math.max(30, fall * 0.25)
		rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera, HiddenPart, AntiFallPart}

		if not landing then
			armNoFall(workspace:Raycast(pos, Vector3.new(0, -(near + hip), 0), rayCheck) ~= nil)
			return
		end

		local from = Vector3.new(pos.X, HiddenPart.Position.Y + 3, pos.Z)
		local ground = workspace:Raycast(from, Vector3.new(0, -1000, 0), rayCheck)
		if not ground then
			armNoFall(false)
			if not told then
				told = true
				notif('InfiniteFlyV2', 'No ground under you yet, landing as soon as there is', 3, 'warning')
			end
			return
		end
		local floor = ground.Position.Y + hip
		local gap = pos.Y - floor
		if gap > near then
			armNoFall(false)
			return
		end
		armNoFall(true)
		if tick() - armedAt >= ARM_TIME and gap <= math.max(5, fall * 0.1) then
			touchDown(root, floor)
		end
	end

	InfiniteFlyV2 = vape.Categories.Blatant:CreateModule({
		Name = 'InfiniteFlyV2',
		Tags = {'Experimental'},
		Function = function(callback)
			if callback then
				settle += 1
				if Conn then
					landing, told = false, false
					return
				end
				if not entitylib.isAlive then
					InfiniteFlyV2:Toggle()
					return
				end

				saveNoFall()

				HiddenPart = Instance.new('Part')
				HiddenPart.Transparency = 1
				HiddenPart.CanQuery = false
				HiddenPart.CanTouch = false
				HiddenPart.CanCollide = false
				HiddenPart.Anchored = true
				HiddenPart.CFrame = entitylib.character.Head.CFrame
				HiddenPart.Parent = workspace

				hideCharacter()
				gameCamera.CameraSubject = HiddenPart

				local root = entitylib.character.RootPart
				root.CFrame = CFrame.new(root.Position.X, TOP, root.Position.Z)

				Conn = runService.RenderStepped:Connect(step)
			elseif Conn then
				if entitylib.isAlive and vape.Loaded ~= nil then
					landing = true
				else
					teardown()
					restoreNoFall()
				end
			end
		end,
		ExtraText = function()
			return 'Heatseeker'
		end,
		Tooltip = 'Flies your character high up while your camera stays behind'
	})
end)

