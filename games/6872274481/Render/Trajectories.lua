run(function()
	local Trajectories
	local LineColor
	local MaxLength
	local Landing
	local HideGame
	local HighlightTarget
	local latest
	local holder, beam, a0, a1, marker, highlight
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.RespectCanCollide = true
	local entityParams = RaycastParams.new()
	entityParams.FilterType = Enum.RaycastFilterType.Include
	entityParams.RespectCanCollide = false
	local entityModels = {}
	local entityCount = 0
	local filterAt, filterChar, entityAt = 0, nil, 0
	local SEGMENT = 5
	local MAX_STEPS = 240
	local NEAR = 8
	local REUSE = 0.25
	local roots, trace = {}, {Roots = {}}
	local STALE = 0.25
	local PLAYER_COLOR = Color3.fromRGB(255, 60, 60)
	local UP = Vector3.new(0, 1, 0)

	local function offsets()
		local bow = bedwars.BowConstantsTable
		return Vector3.new(tonumber(bow and bow.RelX) or 0.8, tonumber(bow and bow.RelY) or -0.6, tonumber(bow and bow.RelZ) or 0)
	end

	local function refreshFilter()
		local now = os.clock()
		if now - filterAt < 1 and filterChar == lplr.Character then return end
		filterAt, filterChar = now, lplr.Character
		local list = {gameCamera}
		if lplr.Character then table.insert(list, lplr.Character) end
		local controller = bedwars.ProjectileController
		local folder = controller and rawget(controller, 'projectileTargetingFolder')
		if folder then table.insert(list, folder) end
		for _, v in collectionService:GetTagged('DontBlockProjectileRaycast') do
			table.insert(list, v)
		end
		rayParams.FilterDescendantsInstances = list
	end

	local function refreshEntities()
		local now = os.clock()
		if now - entityAt < 0.25 then return end
		entityAt = now
		table.clear(entityModels)
		local list = {}
		for _, ent in entitylib.List do
			local character = ent.Character
			if character and character ~= lplr.Character and character.Parent then
				entityModels[character] = ent
				table.insert(list, character)
			end
		end
		entityCount = #list
		entityParams.FilterDescendantsInstances = list
	end

	local function entityOf(instance)
		local model = instance and instance:FindFirstAncestorOfClass('Model')
		for _ = 1, 4 do
			if not model then return nil end
			if entityModels[model] then return model end
			model = model:FindFirstAncestorOfClass('Model')
		end
		return nil
	end

	local function lifetimeOf(handler)
		local ok, meta = pcall(function()
			return handler:getProjectileMeta()
		end)
		if not ok or type(meta) ~= 'table' then
			meta = bedwars.ProjectileMeta[handler.projectile] or {}
		end
		local life = tonumber(meta.lifetimeSec)
		if type(meta.getProjectileOverridesFunction) == 'function' then
			local good, over = pcall(meta.getProjectileOverridesFunction, lplr)
			if good and type(over) == 'table' and tonumber(over.lifetimeOverride) then
				life = tonumber(over.lifetimeOverride)
			end
		end
		return life or 10
	end

	local function nearEntity(roots, count, last, point, length)
		local mid = (last + point) * 0.5
		local reach = length * 0.5 + NEAR
		for i = 1, count do
			if (roots[i] - mid).Magnitude <= reach then
				return true
			end
		end
		return false
	end

	local function simulate(origin, velocity, gravity, lifetime, roots, count)
		local last, travelled, t = origin, 0, 0
		local step = math.clamp(SEGMENT / math.max(velocity.Magnitude, 1), 1 / 240, 1 / 15)
		for _ = 1, MAX_STEPS do
			if t >= lifetime then break end
			t = math.min(t + step, lifetime)
			local point = Vector3.new(origin.X + velocity.X * t, origin.Y + velocity.Y * t - 0.5 * gravity * t * t, origin.Z + velocity.Z * t)
			local segment = point - last
			local result = workspace:Raycast(last, segment, rayParams)
			if count > 0 and nearEntity(roots, count, last, point, segment.Magnitude) then
				local hit = workspace:Raycast(last, segment, entityParams)
				if hit and (not result or (hit.Position - last).Magnitude < (result.Position - last).Magnitude) then
					result = hit
				end
			end
			if result then
				local along = (result.Position - last).Magnitude / math.max(segment.Magnitude, 1e-4)
				return t - step * (1 - along), result
			end
			travelled += segment.Magnitude
			if travelled >= MaxLength.Value then
				return t, nil
			end
			last = point
		end
		return t, nil
	end

	local function setEndpoint(attachment, position, direction)
		local axis = direction.Magnitude <= 0.001 and Vector3.new(1, 0, 0) or direction.Unit
		local side = axis:Cross(math.abs(axis.Y) > 0.99 and Vector3.new(0, 0, 1) or UP).Unit
		attachment.WorldCFrame = CFrame.fromMatrix(position, axis, side:Cross(axis), side)
	end

	local function draw(start, middle, finish)
		local control = middle * 2 - (start + finish) * 0.5
		local c0 = control * (2 / 3) + start * (1 / 3)
		local c1 = control * (2 / 3) + finish * (1 / 3)
		setEndpoint(a0, start, c0 - start)
		setEndpoint(a1, finish, finish - c1)
		beam.CurveSize0 = (c0 - start).Magnitude
		beam.CurveSize1 = (c1 - finish).Magnitude
	end

	local function hide()
		if beam and beam.Enabled then beam.Enabled = false end
		if marker and marker.Transparency ~= 1 then marker.Transparency = 1 end
		if highlight and highlight.Enabled then highlight.Enabled = false end
		trace.At, trace.Result = nil, nil
	end

	local function hiding()
		return Trajectories.Enabled and HideGame.Enabled
	end

	local function hideGameLine()
		local ok, mod = pcall(function()
			return require(lplr.PlayerScripts.TS.controllers.global.combat.projectile['projectile-preview-beam'])
		end)
		local class = ok and type(mod) == 'table' and mod.ProjectilePreviewBeam
		if type(class) == 'table' and type(class.update) == 'function' then
			local original = class.update
			local wrapper = function(self, ...)
				local a, b = original(self, ...)
				if hiding() and self.beam then
					self.beam.Enabled = false
				end
				return a, b
			end
			class.update = wrapper
			Trajectories:Clean(function()
				if class.update == wrapper then
					class.update = original
				end
			end)
		end
		local controller = bedwars.ProjectileController
		if controller and type(controller.showHitIndicator) == 'function' then
			local own = rawget(controller, 'showHitIndicator')
			local original = controller.showHitIndicator
			local wrapper = function(self, ...)
				if hiding() then
					local part = rawget(self, 'hitIndicatorPart')
					if part and part.Transparency ~= 1 then part.Transparency = 1 end
					return
				end
				return original(self, ...)
			end
			controller.showHitIndicator = wrapper
			Trajectories:Clean(function()
				if rawget(controller, 'showHitIndicator') == wrapper then
					controller.showHitIndicator = own
				end
			end)
		end
	end

	local function build()
		holder = workspace.Terrain
		a0 = Instance.new('Attachment')
		a0.Name = 'TrajectoryStart'
		a0.Parent = holder
		a1 = Instance.new('Attachment')
		a1.Name = 'TrajectoryEnd'
		a1.Parent = holder
		beam = Instance.new('Beam')
		beam.Name = 'Trajectory'
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Segments = 120
		beam.Width0, beam.Width1 = 0.1, 0.1
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Enabled = false
		beam.Parent = holder
		marker = Instance.new('Part')
		marker.Name = 'TrajectoryLanding'
		marker.Shape = Enum.PartType.Ball
		marker.Size = Vector3.new(1, 1, 1)
		marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.CastShadow = true, false, false, false, false
		marker.Material = Enum.Material.Neon
		marker.Transparency = 1
		marker.Parent = gameCamera
		highlight = Instance.new('Highlight')
		highlight.Name = 'TrajectoryTarget'
		highlight.FillColor = PLAYER_COLOR
		highlight.FillTransparency = 0.55
		highlight.OutlineColor = Color3.new(1, 1, 1)
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Enabled = false
		highlight.Parent = gameCamera
		filterAt, entityAt = 0, 0
	end

	local function teardown()
		for _, v in {beam, a0, a1, marker, highlight} do
			if v then v:Destroy() end
		end
		beam, a0, a1, marker, highlight, holder = nil, nil, nil, nil, nil, nil
		latest = nil
		trace.At, trace.Result = nil, nil
		table.clear(roots)
		table.clear(trace.Roots)
		table.clear(entityModels)
		entityCount = 0
	end

	local lastColour, lastOpacity
	local function update()
		local controller = bedwars.ProjectileController
		if not (latest and entitylib.isAlive and controller and controller.isTargeting) or os.clock() - latest.At > STALE then
			return hide()
		end
		local origin, velocity, gravity = latest.From, latest.Velocity, latest.Gravity
		if velocity.Magnitude < 0.01 then return hide() end
		refreshFilter()
		refreshEntities()
		local count = 0
		for _, ent in entityModels do
			local root = ent.RootPart
			if root and root.Parent then
				count += 1
				roots[count] = root.Position
			end
		end
		local t1, result
		local now = os.clock()
		local same = trace.At and now - trace.At < REUSE and trace.Count == count and trace.Gravity == gravity
			and trace.Length == MaxLength.Value and trace.Life == latest.Life
			and (trace.Origin - origin).Magnitude < 0.25 and (trace.Velocity - velocity).Magnitude < velocity.Magnitude * 0.002
		if same then
			for i = 1, count do
				if (trace.Roots[i] - roots[i]).Magnitude > 0.05 then
					same = false
					break
				end
			end
		end
		if same then
			t1, result = trace.T, trace.Result
		else
			t1, result = simulate(origin, velocity, gravity, latest.Life, roots, count)
			trace.At, trace.Count, trace.Gravity, trace.Length, trace.Life = now, count, gravity, MaxLength.Value, latest.Life
			trace.Origin, trace.Velocity, trace.T, trace.Result = origin, velocity, t1, result
			for i = 1, count do
				trace.Roots[i] = roots[i]
			end
		end
		if t1 <= 0.01 then return hide() end
		local function at(t)
			return Vector3.new(origin.X + velocity.X * t, origin.Y + velocity.Y * t - 0.5 * gravity * t * t, origin.Z + velocity.Z * t)
		end
		local finish = result and result.Position or at(t1)
		local shift = (CFrame.lookAt(origin, origin + velocity) * CFrame.new(offsets())).Position - origin
		draw(origin + shift, at(t1 / 2) + shift * 0.5, finish)
		local opacity = LineColor.Opacity or 1
		if lastColour ~= LineColor.Hue + LineColor.Sat * 2 + LineColor.Value * 4 or lastOpacity ~= opacity then
			lastColour, lastOpacity = LineColor.Hue + LineColor.Sat * 2 + LineColor.Value * 4, opacity
			beam.Color = ColorSequence.new(Color3.fromHSV(LineColor.Hue, LineColor.Sat, LineColor.Value))
			beam.Transparency = NumberSequence.new(1 - math.clamp(opacity, 0.05, 1))
		end
		if not beam.Enabled then beam.Enabled = true end
		local target = result and entityOf(result.Instance)
		if HighlightTarget.Enabled and target then
			if highlight.Adornee ~= target then highlight.Adornee = target end
			if not highlight.Enabled then highlight.Enabled = true end
		elseif highlight.Enabled then
			highlight.Enabled = false
		end
		if Landing.Enabled and result then
			marker.Color = target and PLAYER_COLOR or Color3.fromHSV(LineColor.Hue, LineColor.Sat, LineColor.Value)
			marker.CFrame = CFrame.new(result.Position)
			if marker.Transparency ~= 0.25 then marker.Transparency = 0.25 end
		elseif marker.Transparency ~= 1 then
			marker.Transparency = 1
		end
	end

	Trajectories = vape.Categories.Render:CreateModule({
		Name = 'Trajectories',
		Function = function(callback)
			if callback then
				build()
				hideGameLine()
				Trajectories:Clean(bedwars.ProjectileLaunchHook:Add('Trajectories', 1, function(nextLaunch, self, handler, preview, ...)
					local result = nextLaunch(self, handler, preview, ...)
					if preview and type(result) == 'table' and typeof(result.positionFrom) == 'Vector3' and typeof(result.initialVelocity) == 'Vector3' then
						latest = latest or {}
						latest.From = result.positionFrom
						latest.Velocity = result.initialVelocity
						latest.Gravity = tonumber(result.gravitationalAcceleration) or 196.2
						if latest.Handler ~= handler then
							latest.Handler = handler
							latest.Life = lifetimeOf(handler)
						end
						latest.At = os.clock()
					end
					return result
				end))
				runService:BindToRenderStep('AetherTrajectories', Enum.RenderPriority.Camera.Value + 2, update)
				Trajectories:Clean(function()
					runService:UnbindFromRenderStep('AetherTrajectories')
				end)
				Trajectories:Clean(teardown)
			end
		end,
		Tooltip = 'Shows the path of your shot and where it lands'
	})
	LineColor = Trajectories:CreateColorSlider({
		Name = 'Colour',
		DefaultValue = 1,
		DefaultSat = 0,
		DefaultOpacity = 0.85
	})
	MaxLength = Trajectories:CreateSlider({
		Name = 'Max length',
		Min = 20,
		Max = 1000,
		Default = 400,
		Suffix = 'studs'
	})
	Landing = Trajectories:CreateToggle({
		Name = 'Landing marker',
		Default = true,
		Tooltip = 'Marks where the shot lands'
	})
	HighlightTarget = Trajectories:CreateToggle({
		Name = 'Highlight target',
		Default = true,
		Tooltip = 'Highlights the player or mob the shot will hit'
	})
	HideGame = Trajectories:CreateToggle({
		Name = 'Hide game line',
		Default = true,
		Tooltip = 'Hides the game\'s aim line and hit marker'
	})
end)

