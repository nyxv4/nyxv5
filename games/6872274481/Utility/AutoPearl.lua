run(function()
	local Entity = entitylib
	local GetHotbar = getHotbar
	local GetItem = getItem
	local HotbarSwitch = hotbarSwitch
	local PredictionLib = prediction
	local ReplicatedStorage = replicatedStorage
	local Store = store
	local SwitchItem = switchItem
	local AutoPearl
	local Legit
	local Back
	local Check
	local LandCheck
	local BackDelay
	local Limit
	local ClutchRange
	local Cooldown
	local LastThrow: number = 0
	local Attempted: boolean = false
	local InFlight

	local RayCheck: RaycastParams = RaycastParams.new()
	RayCheck.RespectCanCollide = true
	RayCheck.FilterType = Enum.RaycastFilterType.Include

	local function GetLaunch(From: Vector3, Spot: Vector3): Vector3?
		local Meta = bedwars.ProjectileMeta.telepearl
		local AimPosition: Vector3? = PredictionLib.SolveTrajectory(From, Meta.launchVelocity, Meta.gravitationalAcceleration or 196.2, Spot, Vector3.zero, workspace.Gravity, 0, 0, nil, false, nil, nil, nil, true)
		return AimPosition and CFrame.lookAt(From, AimPosition).LookVector * Meta.launchVelocity or nil
	end

	local function CanReach(From: Vector3, Spot: Vector3): boolean
		local Meta = bedwars.ProjectileMeta.telepearl
		local Speed: number = Meta.launchVelocity
		local Gravity: number = Meta.gravitationalAcceleration or 196.2
		local Offset: Vector3 = Spot - From
		local Flat: number = Vector2.new(Offset.X, Offset.Z).Magnitude
		return Speed ^ 4 - Gravity * (Gravity * Flat ^ 2 + 2 * Offset.Y * Speed ^ 2) >= 0
	end

	local function FirePearl(Spot: Vector3, Item): boolean
		if not Entity.isAlive or not GetLaunch(Entity.character.RootPart.Position, Spot) then
			return false
		end

		local Hotbar, OldHand = GetHotbar(Item.tool), Store.hand
		local PreviousThrow: number = LastThrow
		local ThrowUntil: number = tick() + Cooldown.Value
		LastThrow = ThrowUntil

		SwitchItem(Item.tool)
		if Legit.Enabled and Hotbar then
			HotbarSwitch(Hotbar)
		end

		local Position: Vector3 = Entity.character.RootPart.Position
		local Direction: Vector3? = Entity.isAlive and GetLaunch(Position, Spot) or nil
		local Landed: boolean = false

		if Direction then
			local Meta = bedwars.ProjectileMeta.telepearl
			local Id: string = bedwars.IdUtil.generateId(8)
			local ShotData = bedwars.getShotData("telepearl")
			local Projectile = bedwars.ProjectileController:createLocalProjectile(Meta, "telepearl", "telepearl", Position, Id, Direction, ShotData)
			InFlight = Projectile
			local Tracked = Projectile
			local Pending: boolean = Projectile == nil

			bedwars.Handler:Get("ProjectileFire"):Fire("CallServerAsync",
				Item.tool,
				"telepearl",
				"telepearl",
				Position,
				Position,
				Direction,
				Id,
				ShotData,
				workspace:GetServerTimeNow() - 0.045
			):andThen(function(Result)
				Pending = false
				if type(Result) == "table" and Result.accepted then
					if Projectile == nil and typeof(Result.model) == "Instance" then
						Tracked, InFlight = Result.model, Result.model
					elseif Result.model then
						Result.model.Parent = ReplicatedStorage
					end
					return
				end

				if LastThrow == ThrowUntil then
					LastThrow = PreviousThrow
				end
				if InFlight == Projectile then
					InFlight = nil
				end
				Attempted = false
			end)

			task.spawn(function()
				local Timeout: number = tick() + 10
				repeat
					task.wait()
				until not AutoPearl.Enabled or tick() >= Timeout or (not Pending and (not Tracked or not Tracked.Parent))
				Landed = true
			end)
		else
			if LastThrow == ThrowUntil then
				LastThrow = PreviousThrow
			end
			Landed = true
		end

		if Back.Enabled and LandCheck.Enabled then
			repeat
				task.wait()
			until Landed or not AutoPearl.Enabled
		end

		if Back.Enabled and OldHand and OldHand.tool then
			task.wait(BackDelay:GetRandomValue())
			SwitchItem(OldHand.tool)
			if Legit.Enabled and GetHotbar(OldHand.tool) then
				HotbarSwitch(GetHotbar(OldHand.tool))
			end
		end

		return Direction ~= nil
	end

	local function FindNearGround(Origin: Vector3, From: Vector3): Vector3?
		for Radius: number = 2, ClutchRange.Value, 3 do
			local Count: number = math.max(8, math.ceil(2 * math.pi * Radius / 6))
			for i: number = 1, Count do
				local Angle: number = 2 * math.pi * i / Count
				local Start: Vector3 = Origin + Vector3.new(math.cos(Angle) * Radius, 3, math.sin(Angle) * Radius)
				local Ray: RaycastResult? = workspace:Raycast(Start, Vector3.new(0, -60, 0), RayCheck)
				if Ray and CanReach(From, Ray.Position) and GetLaunch(From, Ray.Position) then
					return Ray.Position
				end
			end
		end

		return nil
	end

	AutoPearl = vape.Categories.Utility:CreateModule({
		Name = "AutoPearl",
		Function = function(Callback: boolean)
			if Callback then
				local Connection = bedwars.SyncEvents.ProjectileLaunched:connect(function(Event)
					if Event.projectileType ~= "telepearl" or typeof(Event.projectile) ~= "Instance" or not Event.projectile:IsA("PVInstance") or not Entity.isAlive then
						return
					end
					if Event.shooter == Entity.character.Character then
						InFlight = Event.projectile
					end
				end)

				AutoPearl:Clean(function()
					Connection:Destroy()
				end)

				local LastGround: Vector3?
				repeat
					if Store.map then
						RayCheck.FilterDescendantsInstances = {Store.map}
						RayCheck.CollisionGroup = Entity.isAlive and Entity.character.RootPart.CollisionGroup or ""

						local Item
						if Entity.isAlive and tick() >= LastThrow and not (Check.Enabled and InFlight and InFlight.Parent) and not (Limit.Enabled and not (Store.hand.tool and Store.hand.tool.Name == "telepearl")) then
							Item = GetItem("telepearl")
						end

						local Root = Entity.isAlive and Entity.character.RootPart
						if Root and Entity.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
							LastGround = Root.Position
						end

						if Item and Root and Root.AssemblyLinearVelocity.Y < -100 and not workspace:Raycast(Root.Position, Vector3.new(0, -200, 0), RayCheck) then
							if not Attempted then
								Attempted = true
								local Ground: Vector3? = FindNearGround(Root.Position + Vector3.new(0, 40, 0), Root.Position) or FindNearGround(LastGround and LastGround + Vector3.new(0, 5, 0) or Root.Position, Root.Position)
								if Ground and not FirePearl(Ground, Item) then
									Attempted = false
								end
							end
						else
							Attempted = false
						end
					end

					task.wait(0.1)
				until not AutoPearl.Enabled
			else
				InFlight = nil
				Attempted = false
			end
		end,
		Tooltip = 'Throws a pearl onto nearby ground when falling into the void'
	})

	Legit = AutoPearl:CreateToggle({
		Name = "Legit Switch",
		Tooltip = 'Visibly switches items on your hotbar',
		Default = true
	})
	Back = AutoPearl:CreateGroup({
		Name = "Switch back",
		Default = true,
		Tooltip = 'Switches back to your last item afterwards'
	})
	LandCheck = Back:CreateToggle({
		Name = "Only after landed",
		Tooltip = "Only switches back after your pearl landed",
		Darker = true
	})
	Check = AutoPearl:CreateToggle({
		Name = "Pearl check",
		Default = true,
		Tooltip = 'Does not throw while one of yours is in the air'
	})
	BackDelay = Back:CreateTwoSlider({
		Name = "Switch Back Delay",
		Min = 0,
		Max = 2,
		DefaultMin = 0.1,
		DefaultMax = 0.2,
		Darker = true
	})
	ClutchRange = AutoPearl:CreateSlider({
		Name = "Clutch range",
		Min = 10,
		Max = 100,
		Default = 24,
		Suffix = "studs",
		Tooltip = 'How far away ground can be for a void save'
	})
	Cooldown = AutoPearl:CreateSlider({
		Name = "Cooldown",
		Min = 0,
		Max = 5,
		Default = 1,
		Decimal = 10,
		Suffix = "seconds",
		Tooltip = "Minimum gap between two throws"
	})
	Limit = AutoPearl:CreateToggle({
		Name = "Limit to item",
		Tooltip = 'Only works while holding the item it uses'
	})
end)

