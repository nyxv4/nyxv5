run(function()
	local Extra = {Navigation = nil, Hook = {}, Connections = {}, Shown = ''}
	local AutoWin
	local Boost
	local FlyTime
	local Health
	local Recover
	local StrafeRange
	local DefendRange
	local Reserve
	local BreakBed
	local CoverBed
	local AerialFight
	local LongJump
	local SkyTravel
	local Speedrun
	local Debug
	local Settings = {}
	local Agent
	local Senses
	local Brain
	local World
	local Motion
	local Routing
	
	local Planar: Vector3 = Vector3.new(1, 0, 1)
	local Pool, Parked = {}, 0
	local PlacedMemo, Snapshot = {}, {}
	local Gait, Leap, Flight, Build = {}, {}, {}, {}
	local PathModel: Model = Instance.new("Model")
	PathModel.Name = "pathModel"
	PathModel.Parent = workspace.Terrain
	vape:Clean(function()
		PathModel:Destroy()
	end)
	
	local FallbackPath: Path = cloneref(game:GetService("PathfindingService")):CreatePath({
		AgentRadius = 1,
		AgentHeight = 5,
		AgentCanClimb = true,
		WaypointSpacing = 5,
		Costs = {
			Air = 0,
			Fabric = 0
		}
	})
	
	local Tuning = {
		ObserveInterval = 0.25,
		ThinkFloor = 0.2,
		SummaryInterval = 3,
		PositionDecay = 6,
		GearDecay = 45,
		SwitchMargin = 12,
		CommitMargin = 25,
		ProgressBonus = 20,
		ContinueBonus = 5,
		BreakBonus = 30,
		OscillationWindow = 12,
		OscillationDecay = 15,
		FailureWeight = 18,
		FailureLifetime = 60,
		SuccessWeight = 5,
		TimeWeight = 1,
		BlockWeight = 0.8,
		ShortWeight = 15,
		GuessedShort = 0.3,
		VoidWeight = 0.12,
		ThreatWeight = 0.35,
		OpportunityWeight = 0.2,
		BedValue = 100,
		KillValue = 25,
		FinalKillValue = 80,
		EliminationValue = 115,
		VictoryValue = 160,
		DefenderValue = 18,
		IntruderValue = 45,
		WeakValue = 35,
		CorneredValue = 30,
		CorneredTime = 4,
		ContestMargin = 4,
		ContestOdds = 0.3,
		HoldOdds = 0.18,
		FinishHits = 2,
		DuelLead = 0.5,
		DuelSlack = 1.5,
		DuelDelay = 1.5,
		DuelEdge = 1.6,
		RefugeClear = 70,
		RefugeInterval = 1,
		EscapeFloor = 0.15,
		PillarEscape = 0.5,
		MissingGrace = 2,
		HitMemory = 1.5,
		Leash = 20,
		ReleaseCooldown = 3,
		GrudgeTime = 90,
		ScoutValue = 20,
		DeathCost = 40,
		EliminationCost = 320,
		Edge = 1.35,
		LedgerPrior = 4,
		LedgerRate = 0.5,
		LedgerMin = 0.4,
		LedgerMax = 3,
		LedgerHalfLife = 120,
		LongReach = 19,
		ReachCap = 40,
		FarHits = 2,
		OutrangedFactor = 0.55,
		LossFactor = 0.6,
		LossLifetime = 120,
		UnknownDamage = 25,
		UnknownArmor = 0.2,
		WorstDamage = 42,
		WorstArmor = 0.32,
		BestDamage = 20,
		AttackInterval = 0.4,
		EngageRange = 26,
		DisengageRange = 34,
		ContactRange = 30,
		HazardCells = 6,
		PlacementTimeout = 1,
		BreakReach = 8,
		BreakRange = 26,
		BreakStall = 12,
		StanceWatch = 40,
		StanceRings = {8, 14, 19},
		StanceReach = 19,
		StanceTravel = 0.25,
		StanceChecks = 12,
		StanceGain = 3,
		StanceClear = 12,
		StanceInterval = 0.3,
		StanceStall = 5,
		ChaseTimeout = 14,
		ChaseStall = 5,
		ChasePatience = 10,
		ChaseDecay = 0.5,
		ChaseMemory = 90,
		IdleWeight = 2,
		IdleLimit = 100,
		FinalIdleLimit = 200,
		FarmRange = 90,
		MobMemory = 3,
		MobClearance = 20,
		FightStall = 8,
		GapStall = 2.5,
		GapDwell = 0.4,
		MeleeReach = 11.4,
		StrikeMargin = 1.5,
		SwordLock = 0.35,
		TightenTime = 3,
		TightenStep = 4,
		MinOrbit = 6,
		OrbitLead = 0.3,
		RunningSpeed = 12,
		ChargingSpeed = 8,
		StrafeFlip = 0.9,
		StrafeJitter = 0.9,
		DirectSpacing = 3,
		PredictionLimit = 1.4,
		CollectWait = 15,
		ClusterRange = 36,
		CampLead = 8,
		CampRadius = 18,
		CampPatience = 4,
		CampReach = 60,
		HuntWindow = 8,
		EmeraldBounty = 12,
		DiamondBounty = 4,
		BountyLimit = 60,
		DenyValue = 25,
		DenyRange = 24,
		DiamondArmor = 0.7,
		PurchaseTimeout = 1.5,
		PurchaseGrace = 1.5,
		SpendLag = 2,
		WaitLimit = 4,
		RetreatLimit = 45,
		RetreatClearance = 22,
		RetreatClear = 60,
		PillarHeight = 7,
		PillarConfirm = 0.8,
		PillarSafe = 18,
		PursuitSpeed = 16,
		CollisionLookahead = 0.5,
		CollisionShrink = Vector3.new(0.4, 0.4, 0.4),
		KneeHeight = 1.2,
		HeadHeight = 2.4,
		BodyWidth = 1.6,
		HoverWidth = 2.4,
		StuckTime = 3,
		StuckDistance = 3,
		CoastDrop = 4.5,
		CoastClearance = 10,
		CoastAngles = {0, 45, -45, 90, -90},
		CoastLock = 0.6,
		SkipRange = 6,
		ThinkStuck = 12,
		RouteStuck = 20,
		StallTime = 10,
		ReportInterval = 5,
		ReplanFactor = 1.5,
		ProgressStep = 1.5,
		RouteRetry = 0.75,
		RouteFaults = 3,
		ProfileLifetime = 30,
		Detour = 1.15,
		DetourLimit = 2.5,
		DetourSample = 40,
		ShortfallLifetime = 30,
		Timeouts = {DESTROY_BED = 50, ELIMINATE_PLAYER = 30, DEFEND_BED = 25, PROTECT_BED = 20, COLLECT_RESOURCE = 30, BUY_UPGRADE = 15, RETREAT = 25, SCOUT = 20, WAIT = 8, CAMP_SPAWN = 15},
		Commit = {DESTROY_BED = 5, ELIMINATE_PLAYER = 3, DEFEND_BED = 3, PROTECT_BED = 3, COLLECT_RESOURCE = 4, BUY_UPGRADE = 3, RETREAT = 3, SCOUT = 2, WAIT = 0, CAMP_SPAWN = 3},
		Resumable = {DESTROY_BED = true, PROTECT_BED = true, COLLECT_RESOURCE = true, BUY_UPGRADE = true, SCOUT = true},
		Urgency = {Survival = 2, Combat = 1},
		Rates = {iron = 1.2, diamond = 0.035, emerald = 0.018},
		Cargo = {iron = 0.05, diamond = 3, emerald = 8},
		Utility = {parity = 90, now = 60, invest = 60, armor = 55, soon = 35, cover = 35, upgrade = 30, nice = 12},
		InvestOdds = 0.4,
		SaveUrgency = 55,
		UnarmedFactor = 0.6,
		Phases = {
			OPENING = {bed = 1.15, kill = 0.8, resource = 1.2},
			PRESSURE = {bed = 1.1, kill = 0.9, resource = 1},
			MIDGAME = {bed = 1, kill = 1, resource = 1},
			ENDGAME = {bed = 1.15, kill = 1.2, resource = 0.6},
			FINAL = {bed = 1.2, kill = 1.35, resource = 0.35},
			VICTORY = {bed = 0, kill = 0, resource = 0}
		},
		Sides = {
			{Name = "east", Offset = Vector3.new(6, 0, 0)},
			{Name = "west", Offset = Vector3.new(-6, 0, 0)},
			{Name = "south", Offset = Vector3.new(0, 0, 6)},
			{Name = "north", Offset = Vector3.new(0, 0, -6)},
			{Name = "top", Offset = Vector3.new(0, 4.5, 0)}
		},
		Swords = {"wood_sword", "stone_sword", "iron_sword", "diamond_sword", "emerald_sword"},
		Armors = {"leather_chestplate", "iron_chestplate", "diamond_chestplate", "emerald_chestplate"},
		TeamUpgrades = {"TEAM_GENERATOR", "ARMOR", "DAMAGE"},
		EconomyWindow = 240,
		BaseRadius = 80,
		ShieldWait = 20,
		Cover = {Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(0, 0, 2), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0), Vector3.new(0, 1, 1)},
		CoverPhase = {OPENING = 2, PRESSURE = 1.6, MIDGAME = 1, ENDGAME = 0.8, FINAL = 0.5, VICTORY = 0},
		CoverValue = 70,
		CoverMinimum = 3,
		CoverRange = 9,
		CoverReach = 16,
		CoverTimeout = 8,
		CoverStall = 1.5,
		CoverBlocks = {"stone_brick", "wood_plank_oak"},
		ShellValue = 45,
		CoverBatch = 16,
		SnipeRange = 20,
		SnipeMemory = 6,
		HarassMemory = 3,
		HarassRange = 50,
		SightMemory = 12,
		EyeHeight = 1.5,
		SightPoints = {0, 1.5},
		SightMargin = 1,
		AimCone = 0.97,
		ShelterRings = {0, 3, 6, 9, 13, 18},
		ShelterSpacing = 3,
		ShelterStep = 4.5,
		ShelterRange = 18,
		ShelterShift = 4,
		ShelterArrive = 1.5,
		ShelterInterval = 0.5,
		PickupRange = 6,
		PickupMargin = 2,
		PinnedRisk = 0.3,
		BarricadeBlocks = 6,
		SkyHealth = 12,
		BarricadeTime = 2,
		BarricadeCooldown = 6,
		SkyHeight = 22,
		SafeDrop = 21,
		SkyMinimum = 16,
		SkyHold = 1.2,
		SkyRest = 0.3,
		SkyGrace = 0.4,
		SkyWatch = 45,
		SkyClear = 30,
		SkyLand = 20,
		SkyDrop = 60,
		SkyTrigger = 26,
		EnemyReach = 14.4,
		AerialMargin = 2.5,
		AerialTilt = 0.25,
		AerialSteep = 0.08,
		AerialHold = 0.8,
		AerialDrop = 6,
		AerialRest = 0.12,
		SiteGuard = 24,
		SiteRisk = 0.5,
		MenaceRange = 40,
		PursuitRisk = 0.8,
		OutmatchedOdds = 0.5,
		PursuitMemory = 3,
		RespawnDelay = 5,
		RespawnLead = 2.5,
		RespawnGrace = 4,
		RespawnGear = 10,
		RecoveryGear = 150,
		RespawnDanger = 0.6,
		RespawnRadius = 30,
		Blocked = {collision = 40, obstructed = 40, stuck = 40, suffocation = 60},
		ObstacleScan = 4,
		LearnTime = 30,
		ObstacleProbe = Vector3.new(2.6, 2.6, 2.6),
		PassageStep = 1.5,
		EscapeHeight = 30,
		SkyRetry = 0.25,
		AerialScan = 0.1,
		AerialPause = 0.4,
		AerialSlack = 4,
		AerialEntry = 6,
		FocusMargin = 30,
		ChaseFocus = 12,
		DriftRate = 0.4,
		RaidRange = 20,
		RaidValue = 35,
		GearPlan = {{at = 0, item = "stone_sword"}, {at = 40, item = "leather_chestplate"}, {at = 80, item = "iron_chestplate"}, {at = 130, item = "iron_sword"}},
		GearMargin = 0.05,
		PlanGrace = 20,
		BehindFactor = 0.75,
		HomeWait = 0.6,
		ArrowFloor = 8,
		ArrowCap = 64,
		ArrowAccuracy = 0.55,
		ArrowDamage = 18,
		GaitResponse = 12,
		GaitThreshold = 0.75,
		GaitFade = 0.2,
		LeapMinimum = 40,
		LeapInterval = 0.5,
		LeapLift = 3,
		LeapArm = 1.5,
		LeapFuse = 4,
		LeapMargin = 0.9,
		LeapHealth = 60,
		LeapChecks = 10,
		LeapGrace = 0.3,
		LeapSnap = 10,
		RecoilRange = 50,
		FlightMinimum = 45,
		FlightInterval = 0.5,
		FlightMemory = 20,
		FlightLaunch = 150,
		FlightDescent = 30,
		FlightSettle = 20,
		FlightSpring = 4,
		FlightClearance = 8,
		FlightRaise = 9,
		FlightRaises = 3,
		FlightSample = 3,
		FlightScan = 120,
		FlightVoidSpan = 90,
		SurveySample = 6,
		SurveyLifetime = 8,
		SurveyShift = 20,
		PerchMargin = 6,
		FlightHold = 1.4,
		FlightAir = 2.1,
		FlightRest = 0.35,
		FlightTouch = 0.25,
		FlightSnap = 10,
		FlightRetarget = 0.5,
		FlightDrift = 6,
		FlightLookahead = 24,
		FlightArrive = 2,
		FlightOverhead = 2,
		FlightSlack = 6,
		RushBed = 1.25,
		ShotSurvival = 0.15,
		BurstSurvival = 0.15,
		BurstLoss = 0.35,
		BurstWindow = 1.5,
		BurstMemory = 3,
		WallRaise = 3,
		WallWatch = 60,
		ArcherRange = 100,
		WallRings = {3, 6, 9},
		WallArrive = 1,
		TowerReach = 16,
		TowerGap = 4.5,
		TowerRing = 2,
		TowerRetries = 3,
		InsideRange = 15,
		InsideWalls = 6,
		InsideElevation = 1,
		DescendRange = 30,
		DescendClearance = 1.5,
		RescueInterval = 0.5,
		GroundStep = 6,
		ErrorBurst = 3,
		ErrorWindow = 1
	}
	
	local function Reset()
		Brain = {revision = 0, epoch = 0, history = {}, oscillation = 0, oscillationAt = 0, retreating = false, retreatAt = 0, nextObserve = 0, nextThink = 0, thoughtAt = -math.huge, nextSummary = 0, candidates = {}, active = false, thinking = false}
		World = {self = {resources = {}, armorSlots = {}, samples = {}, ratio = 1}, teams = {}, enemies = {}, teammates = {}, broken = {}, homes = {}, spawns = {}, respawns = {}, rates = table.clone(Tuning.Rates), match = {peakTeams = 0, peakBeds = 0, peakPlayers = 0, contacts = 0, strikes = 0, began = os.clock(), phase = "OPENING", elapsed = 0}}
		Motion = {velocity = Vector3.zero, nextPlace = 0, nextBreak = 0, nextAttack = 0, nextClimb = 0, nextLand = 0, controlledAt = -math.huge}
		Routing = {at = -math.huge, retryAt = 0, profiles = {}, shortfalls = {}, flightless = {}, surveys = {}, bought = {}, spent = {}, stock = {}, evaluating = false, detour = Tuning.Detour}
		
		table.clear(Snapshot)
	end
	
	local function TravelSpeed()
		return getSpeed() + Boost.Value
	end
	
	local function Traversal()
		return {
			Mover = "Glide",
			MaxAirTime = FlyTime.Value,
			Rise = 13,
			Instant = true
		}
	end
	
	local function Assisted()
		local Killaura = vape.Modules and vape.Modules.Killaura
		return Killaura ~= nil and Killaura.Enabled == true
	end
	
	local function Reach()
		local Killaura = vape.Modules and vape.Modules.Killaura
		local Range = Assisted() and Killaura.Options and Killaura.Options["Attack range"]
		if Range then
			return Range.Value
		end
		local Sword = store.tools.sword
		local Meta = Sword and Sword.tool and bedwars.ItemMeta[Sword.tool.Name]
		return Meta and Meta.sword and Meta.sword.attackRange or Tuning.MeleeReach
	end
	
	local function Fallback(From: Vector3, To: Vector3)
		if pcall(FallbackPath.ComputeAsync, FallbackPath, From, To) and FallbackPath.Status == Enum.PathStatus.Success then
			local Points: {Vector3} = {}
			for _, v: PathWaypoint in FallbackPath:GetWaypoints() do
				table.insert(Points, v.Position)
			end
			return Points
		end
		return nil
	end
	
	local function NewAgent()
		return Extra.Navigation.newAgent({
			Config = {
				LowHealth = Health.Value / 100,
				RecoverHealth = math.min(math.max(Recover.Value, Health.Value + 10) / 100, 1),
				BlockReserve = Reserve.Value,
				BedThreatRadius = DefendRange.Value
			},
			Context = {
				Player = lplr,
				Players = playersService,
				Collection = collectionService,
				Entity = entitylib,
				Store = store,
				bedwars = bedwars,
				PathModel = PathModel,
				PlacedBlock = getPlacedBlock,
				Wool = getWool,
				Item = getItem,
				Hotbar = getHotbar,
				CanPlace = function() return not bedwars.BlockPlacementController.disabled and not isCasting() end,
				CanSwing = canSwing,
				Projectiles = getProjectiles,
				FireProjectile = fireProjectile,
				BreakEnabled = function()
					return BreakBed.Enabled
				end,
				DebugEnabled = function()
					return Debug.Enabled
				end
			},
			Fallback = Fallback
		})
	end
	
	local function HideBlocks()
		for i: number, v: Part in Pool do
			if i > Parked then
				break
			end
			v.CFrame = CFrame.new(9e9, 9e9, 9e9)
		end
		Parked = 0
	end
	
	local function ShowBlocks(Plan)
		HideBlocks()
		for _, v: any in Plan and Plan.Waypoints or {} do
			for _, Block: any in v.Blocks or {} do
				if Parked >= 3000 then
					return
				end
				Parked += 1
				local Part: Part? = Pool[Parked]
				if not Part then
					Part = Instance.new("Part")
					Part.Size = Vector3.new(3, 3, 3)
					Part.Material = Enum.Material.Air
					Part.Anchored = true
					Part.Transparency = 0.5
					Part.CanCollide = true
					Part.Color = Color3.fromRGB(140, 140, 140)
					Part.Parent = PathModel
					Pool[Parked] = Part
				end
				Part.Position = Block.Position
			end
		end
	end
	
	local function PlanOptions(Channel: string?, Avoid, From: Vector3?)
		local Wool, Amount = getWool()
		return {
			Channel = Channel or "autowin",
			Mode = "Blatant",
			Avoid = Avoid,
			Costs = if From and Flight.Inside(From) then {Elevation = Tuning.InsideElevation} else nil,
			BlocksBudget = math.max((Wool and Amount or 0) - Reserve.Value, 0),
			Debug = Debug.Enabled,
			Label = true,
			Agent = {
				WalkSpeed = TravelSpeed(),
				MaxDrop = Tuning.SafeDrop
			},
			Traversal = Traversal(),
			Search = {
				MaxSteps = 25000,
				WalkSteps = 8000,
				BridgeWeight = 1.25,
				Fallback = 3,
				Quick = true,
				Smooth = false
			}
		}
	end
	
	local function MarkDirty(Reason: string)
		Brain.dirty = Brain.dirty or Reason
		Brain.nextObserve = 0
	end
	
	local function Penalty(Key: string?, Now: number)
		if not Key then
			return 0
		end
		local Failed, Succeeded = Agent.Memory.failures[Key], Agent.Memory.successes[Key]
		local Value: number = 0
		if Failed then
			Value += Tuning.FailureWeight * Failed.count * math.max(1 - (Now - Failed.timestamp) / Tuning.FailureLifetime, 0)
		end
		if Succeeded then
			Value -= Tuning.SuccessWeight * math.min(Succeeded.count, 3) * math.max(1 - (Now - Succeeded.timestamp) / Tuning.FailureLifetime, 0)
		end
		return Value
	end
	
	local function Suppressed(Key: string, Now: number)
		local Failed = Agent.Memory.failures[Key]
		return Failed ~= nil and Now - Failed.timestamp < math.min(4 * Failed.count, 30)
	end
	
	local function RecordFailure(Key: string, Reason: string, Now: number)
		local Root = entitylib.isAlive and entitylib.character.RootPart
		Agent.Memory:Failure(Key, Reason, Now, Root and Root.Position or nil)
		Brain.failure = `{Key} {Reason}`
	end
	
	local function Aversion(Ratio: number)
		local Knee: number = Health.Value / 100
		local Weight: number = math.clamp((Knee + 0.3 - Ratio) / 0.45, 0, 1)
		return 1 + 3 * Weight ^ 1.6
	end
	
	local function DeathCost()
		local Cargo: number = 0
		for Resource: string, v: number in Tuning.Cargo do
			Cargo += (World.self.resources[Resource] or 0) * v
		end
		return (World.match.ownBed and Tuning.DeathCost or Tuning.EliminationCost) + Cargo
	end
	
	local function RootOf(Record)
		local Root = Record.root
		if Root and Root.Parent then
			return Root
		end
		return nil
	end
	
	local function Clear(Position: Vector3, Width: number?)
		local Bottom, Top = Position.Y - entitylib.character.HipHeight + Tuning.KneeHeight, Position.Y + Tuning.HeadHeight
		local Size: number = Width or Tuning.BodyWidth
		return #workspace:GetPartBoundsInBox(CFrame.new(Position.X, (Bottom + Top) / 2, Position.Z), Vector3.new(Size, Top - Bottom, Size), Senses.Overlap) == 0
	end
	
	local function Passage(From: Vector3, To: Vector3)
		local Offset: Vector3 = To - From
		if Offset.Magnitude < 0.05 then
			return true
		end
		local Steps: number = math.ceil(Offset.Magnitude / Tuning.PassageStep)
		for i: number = 1, Steps do
			if not Clear(From + Offset * (i / Steps), Tuning.HoverWidth) then
				return false
			end
		end
		return true
	end
	
	local function Hop(From: Vector3, To: Vector3)
		local Height: number = math.max(From.Y, To.Y)
		local Raised: Vector3 = Vector3.new(From.X, Height, From.Z)
		local Over: Vector3 = Vector3.new(To.X, Height, To.Z)
		return Passage(From, Raised) and Passage(Raised, Over) and Passage(Over, To)
	end
	
	local function Headroom(From: Vector3, Limit: number)
		local Rise: number = 0
		while Rise + Tuning.PassageStep <= Limit and Clear(From + Vector3.new(0, Rise + Tuning.PassageStep, 0), Tuning.HoverWidth) do
			Rise += Tuning.PassageStep
		end
		return Rise
	end
	
	local function Ascent(From: Vector3)
		for Rise: number = Tuning.PassageStep, Tuning.EscapeHeight, Tuning.PassageStep do
			local Point: Vector3 = From + Vector3.new(0, Rise, 0)
			if Clear(Point, Tuning.HoverWidth) then
				return Point
			end
		end
		return nil
	end
	
	local function Touchdown(Stand: Vector3, Ceiling: number)
		local Landing: Vector3? = if Clear(Stand) then Stand else Ascent(Stand)
		return if Landing and Landing.Y <= Ceiling then Landing else nil
	end
	
	local function Stride(From: Vector3, Direction: Vector3, Step: number, Lowest: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Moved: Vector3 = From + Direction * Step
		local Floor: RaycastResult? = workspace:Raycast(Moved + Vector3.new(0, 3, 0), Vector3.new(0, -70, 0), Senses.Params)
		if not Floor or Floor.Position.Y < Lowest then
			return nil, "void"
		end
		if workspace:Blockcast(CFrame.new(From), Vector3.new(Root.Size.X, HipHeight + Root.Size.Y / 2, Root.Size.X), Direction * (Step + 1.5), Senses.Params) then
			return nil
		end
		local Position: Vector3 = Vector3.new(Moved.X, Floor.Position.Y + HipHeight, Moved.Z)
		return Clear(Position) and Position or nil
	end
	
	local function Direct(From: Vector3, To: Vector3)
		local Flat: Vector3 = (To - From) * Planar
		local Length: number = Flat.Magnitude
		if Length < 0.1 then
			return true
		end
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Lowest: number = math.min(From.Y, To.Y) - HipHeight - Tuning.CoastDrop
		for Step: number = Tuning.DirectSpacing, Length, Tuning.DirectSpacing do
			local Floor: RaycastResult? = workspace:Raycast(From + Flat.Unit * Step + Vector3.new(0, 3, 0), Vector3.new(0, -70, 0), Senses.Params)
			if not Floor or Floor.Position.Y < Lowest then
				return false
			end
		end
		return not workspace:Blockcast(CFrame.new(From), Vector3.new(Root.Size.X, HipHeight + Root.Size.Y / 2, Root.Size.X) - Tuning.CollisionShrink, Flat, Senses.Params)
	end
	
	local function LivePosition(Record)
		local Root = RootOf(Record)
		return Root and Root.Position or Record.position
	end
	
	local function Attacking(Record, Now: number)
		return Record.hitAt ~= nil and Now - Record.hitAt < Tuning.HitMemory and Record.hitAt > (Record.releasedAt or -math.huge)
	end
	
	local function Visible(Record)
		local Origin: Vector3 = World.self.position
		return not workspace:Raycast(Origin, LivePosition(Record) - Origin, Senses.Params)
	end
	
	local function Confidence(Record, Now: number)
		return Record.alive and math.exp(-(Now - Record.seenAt) / Tuning.PositionDecay) or 0
	end
	
	local function NearestEnemy(Position: Vector3)
		local Best, Found = math.huge, nil
		for _, v: any in World.enemies do
			if v.alive then
				local Distance: number = (LivePosition(v) - Position).Magnitude
				if Distance < Best then
					Best, Found = Distance, v
				end
			end
		end
		for _, v: any in World.respawns do
			local Distance: number = (v.position - Position).Magnitude
			if Distance < Best then
				Best, Found = Distance, v.record
			end
		end
		return Best, Found
	end
	
	local function ThreatNear(Position: Vector3, Radius: number, Now: number, Except)
		local Threat, Count = 0, 0
		for _, v: any in World.enemies do
			if v ~= Except and v.alive then
				local Distance: number = (v.position - Position).Magnitude
				if Distance <= Radius then
					Threat += (1 - Distance / Radius) * (v.gearAt and v.sword > 0 and v.sword or Tuning.UnknownDamage) * Confidence(v, Now)
					Count += 1
				end
			end
		end
		for _, v: any in World.respawns do
			local Distance: number = (v.position - Position).Magnitude
			if v.record ~= Except and Distance <= Radius then
				Threat += (1 - Distance / Radius) * (v.record.gearAt and v.record.sword > 0 and v.record.sword or Tuning.UnknownDamage)
				Count += 1
			end
		end
		return Threat, Count
	end
	
	local function ThreatPositions(Range: number)
		local List, Origin = {}, World.self.position
		for _, v: any in World.enemies do
			local Position = v.alive and LivePosition(v)
			if Position and (Position - Origin).Magnitude <= Range then
				table.insert(List, Position)
			end
		end
		for _, v: any in World.respawns do
			if (v.position - Origin).Magnitude <= Range then
				table.insert(List, v.position)
			end
		end
		return List
	end
	
	local function Sightlines(Now: number)
		local List: {Vector3} = {}
		for _, v: any in World.enemies do
			local Position: Vector3? = v.alive and LivePosition(v)
			if Position and Now - math.max(v.shotAt or -math.huge, v.aimedAt or -math.huge) < Tuning.SightMemory then
				table.insert(List, Position + Vector3.new(0, Tuning.EyeHeight, 0))
			end
		end
		return List
	end
	
	local function Exposed(Stand: Vector3, Lines: {Vector3}, Margin: number?)
		for _, Eye: Vector3 in Lines do
			local Flat: Vector3 = (Stand - Eye) * Planar
			local Side: Vector3 = if Flat.Magnitude > 0.1 then Vector3.new(-Flat.Z, 0, Flat.X).Unit else Vector3.zero
			for _, Height: number in Tuning.SightPoints do
				for _, Offset: number in if Margin then {0, -Margin, Margin} else {0} do
					local Point: Vector3 = Stand + Vector3.new(0, Height, 0) + Side * Offset
					if not workspace:Raycast(Eye, Point - Eye, Senses.Params) then
						return true
					end
				end
			end
		end
		return false
	end
	
	local function Shelter(Anchor: Vector3, Radius: number, Lines: {Vector3})
		local HipHeight: number = entitylib.character.HipHeight
		local Away: Vector3 = Vector3.zero
		for _, Eye: Vector3 in Lines do
			Away += (Anchor - Eye) * Planar
		end
		local Heading: number = if Away.Magnitude > 0.1 then math.atan2(Away.Z, Away.X) else 0
		for _, Ring: number in Tuning.ShelterRings do
			if Ring > Radius then
				break
			end
			local Count: number = if Ring == 0 then 1 else math.max(math.floor(2 * math.pi * Ring / Tuning.ShelterSpacing), 8)
			for i: number = 0, Count - 1 do
				local Theta: number = Heading + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * 2 * math.pi / Count
				local Point: Vector3 = Anchor + Vector3.new(math.cos(Theta), 0, math.sin(Theta)) * Ring
				local Floor: RaycastResult? = workspace:Raycast(Point + Vector3.new(0, Tuning.ShelterStep, 0), Vector3.new(0, -2 * Tuning.ShelterStep - HipHeight, 0), Senses.Params)
				local Stand: Vector3? = Floor and Vector3.new(Point.X, Floor.Position.Y + HipHeight, Point.Z)
				if Stand and Clear(Stand) and not Senses.Surface(Stand).nearVoid and not Exposed(Stand, Lines, Tuning.SightMargin) then
					return Stand
				end
			end
		end
		return nil
	end
	
	local function Pickup()
		local Module = vape.Modules and vape.Modules.PickupRange
		local Range = Module and Module.Enabled and Module.Options and Module.Options.Range
		return (if Range then Range.Value else Tuning.PickupRange) - Tuning.PickupMargin
	end
	
	local function Pinned(Position: Vector3, Now: number)
		local Lines: {Vector3} = Sightlines(Now)
		if #Lines == 0 or World.self.blocks >= Tuning.BarricadeBlocks or Shelter(Position, Pickup(), Lines) then
			return 0
		end
		return Tuning.PinnedRisk
	end
	
	local function Escape(Now: number)
		local Me = World.self
		local Odds: number = 1
		for _, v: any in World.enemies do
			if v.alive and Attacking(v, Now) then
				local Offset: Vector3 = (Me.position - LivePosition(v)) * Planar
				if Offset.Magnitude <= Reach() + Tuning.ContestMargin then
					local Closing: number = Offset.Magnitude > 0.1 and ((v.velocity or Vector3.zero) * Planar):Dot(Offset.Unit) or 0
					local Pace: number = math.max(Closing, Tuning.PursuitSpeed)
					Odds = math.min(Odds, math.clamp(1 - Pace / math.max(Me.speed, 1), Tuning.EscapeFloor, 1))
				end
			end
		end
		if Odds < 1 and Me.blocks >= 4 then
			Odds = math.max(Odds, Tuning.PillarEscape)
		end
		return Odds
	end
	
	local function Faded(Record, Now: number)
		local Fade: number = 0.5 ^ ((Now - (Record.ledgerAt or Now)) / Tuning.LedgerHalfLife)
		return (Record.dealt or 0) * Fade, (Record.taken or 0) * Fade
	end
	
	local function Tally(Record, Dealt: boolean, Damage: number?, Now: number)
		local Me = World.self
		Record.dealt, Record.taken = Faded(Record, Now)
		Record.ledgerAt = Now
		if Dealt then
			Record.dealt += 1
		else
			Record.taken += 1
		end
		if not Damage or not Record.gearAt then
			return
		end
		local Predicted: number = if Dealt then math.max(Me.sword, 12) * (1 - (Record.armor or 0)) else (Record.sword > 0 and Record.sword or Tuning.UnknownDamage) * (1 - Me.armor)
		if Predicted > 0 then
			local Field: string = Dealt and "soak" or "harm"
			Record[Field] = math.clamp((Record[Field] or 1) * (1 - Tuning.LedgerRate) + Damage / Predicted * Tuning.LedgerRate, Tuning.LedgerMin, Tuning.LedgerMax)
		end
	end
	
	local function Duel(Record, Damage: number, Armor, Count: number, Support: number, Now: number)
		local Me = World.self
		local Dealt, Taken = Faded(Record, Now)
		local Rate: number = (Dealt + (Assisted() and Tuning.Edge or 1) * Tuning.LedgerPrior) / (Taken + Tuning.LedgerPrior)
		local Kill: number = math.max(math.ceil((Record.health or 100) / (math.max(Me.sword, 12) * (1 - Armor) * (Record.soak or 1))), 1)
		local Survive: number = math.max(math.ceil(Me.health / (Damage * (1 - Me.armor) * (Record.harm or 1) * (1 + Count))), 1)
		local Ratio: number = Survive / (Kill * (1 + Count)) * (1 + 0.6 * Support) * Rate
		if Record.position and Record.position.Y - Me.position.Y > 6 then
			Ratio *= 0.8
		end
		return Ratio ^ 2.2 / (1 + Ratio ^ 2.2), Kill
	end
	
	local function Outranged(Record)
		return (Record.far or 0) >= Tuning.FarHits and (Record.reach or 0) > Reach() - 0.5
	end
	
	local function CombatEstimate(Record, Location: Vector3, Now: number)
		local Count, Support = 0, 0
		for _, v: any in World.enemies do
			if v ~= Record and v.alive and (v.position - Location).Magnitude <= 20 then
				Count += 1
			end
		end
		for _, v: Vector3 in World.teammates do
			if (v - Location).Magnitude <= 24 then
				Support += 1
			end
		end
	
		local Chance, Kill
		if Record.gearAt and Now - Record.gearAt < Tuning.GearDecay then
			Chance, Kill = Duel(Record, Record.sword > 0 and Record.sword or Tuning.UnknownDamage, Record.armor, Count, Support, Now)
		else
			local Low, High
			Low, Kill = Duel(Record, Tuning.WorstDamage, Tuning.WorstArmor, Count, Support, Now)
			High = Duel(Record, Tuning.BestDamage, 0, Count, Support, Now)
			Chance = (Low + High) / 2
		end
		Chance *= Tuning.LossFactor ^ (Record.combatFailures * math.max(1 - (Now - Record.lostAt) / Tuning.LossLifetime, 0))
		if Outranged(Record) then
			local Dealt, Taken = Faded(Record, Now)
			if Taken > Dealt then
				Chance *= Tuning.OutrangedFactor
			end
		end
		if Senses.Surface(Location).nearVoid then
			Chance -= 0.1
		end
		return math.clamp(Chance, 0.02, 0.98), Count, Support, Kill
	end
	
	local function SiteRisk(Position: Vector3, Now: number)
		local Risk: number = 0
		for _, v: any in World.enemies do
			local Distance: number = v.alive and v.position and (v.position - Position).Magnitude or math.huge
			if Distance <= Tuning.MenaceRange then
				local Odds: number = CombatEstimate(v, Position, Now)
				if Distance <= Tuning.SiteGuard or Odds < Tuning.ContestOdds then
					Risk = math.max(Risk, (1 - Odds) * Tuning.SiteRisk)
				end
			end
		end
		return Risk
	end
	
	local function Pursuit(Now: number)
		local Me = World.self
		local Risk: number = 0
		if World.match.ownBed then
			return Risk
		end
		for _, v: any in World.enemies do
			if v.alive and v.position and not v.protected then
				local Offset: Vector3 = (Me.position - v.position) * Planar
				local Distance: number = Offset.Magnitude
				local Closing: number = Distance > 0.1 and ((v.velocity or Vector3.zero) * Planar):Dot(Offset.Unit) or 0
				local Chasing: boolean = Closing > Tuning.ChargingSpeed or Attacking(v, Now)
				local Range: number = if Now - (v.shotAt or -math.huge) < Tuning.HarassMemory then math.max(Tuning.MenaceRange, Tuning.HarassRange) else Tuning.MenaceRange
				if Now - (v.pursuedAt or -math.huge) < Tuning.PursuitMemory then
					Range = math.max(Range, Tuning.RetreatClear)
				end
				if Distance <= Tuning.SiteGuard or Distance <= Range and (Chasing or Now - (v.pursuedAt or -math.huge) < Tuning.PursuitMemory) then
					local Odds: number = CombatEstimate(v, v.position, Now)
					if Odds < Tuning.OutmatchedOdds then
						Risk = math.max(Risk, (1 - Odds) * Tuning.PursuitRisk)
						if Chasing or Distance <= Tuning.SiteGuard then
							v.pursuedAt = Now
						end
					end
				end
			end
		end
		return Risk
	end
	
	local function Intercept(Record)
		local Root: BasePart = entitylib.character.RootPart
		local LiveRoot: BasePart? = RootOf(Record)
		local Position: Vector3 = LiveRoot and LiveRoot.Position or Record.position
		local Velocity: Vector3 = (LiveRoot and LiveRoot.AssemblyLinearVelocity or Record.velocity or Vector3.zero) * Planar
		local Lead: number = math.min((Position - Root.Position).Magnitude / math.max(TravelSpeed(), 1), Tuning.PredictionLimit) * (1 - Record.volatility)
		if Velocity.Magnitude < 3 or Lead <= 0.05 then
			return Position
		end
	
		for i: number = 4, 1, -1 do
			local Point: Vector3 = Position + Velocity * (Lead * i / 4)
			if workspace:Raycast(Point + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), Senses.Params) then
				return Point
			end
		end
		return Position
	end
	
	local function Hazards(Now: number, Except)
		local Avoid = {}
		local Config = Agent.Memory.Config
		for Key: number, v: any in Agent.Memory.routes do
			if Now - v.timestamp < Config.AvoidLifetime then
				Avoid[Key] = v.count * (Tuning.Blocked[v.reason] or Config.AvoidPenalty)
			end
		end
		for _, v: any in World.enemies do
			if v ~= Except and v.alive and v.position then
				local Odds: number = CombatEstimate(v, v.position, Now)
				if Odds < 0.6 then
					local Grid: Vector3 = Extra.Navigation.WorldToGrid(v.position - Vector3.new(0, 1.5, 0))
					local Weight: number = (0.6 - Odds) * 10
					for X: number = -Tuning.HazardCells, Tuning.HazardCells do
						for Z: number = -Tuning.HazardCells, Tuning.HazardCells do
							local Spread: number = math.sqrt(X * X + Z * Z)
							if Spread <= Tuning.HazardCells then
								for Y: number = -1, 1 do
									local Key = Extra.Navigation.CellKey(Grid.X + X, Grid.Y + Y, Grid.Z + Z)
									Avoid[Key] = (Avoid[Key] or 0) + Weight * (1 - Spread / (Tuning.HazardCells + 1))
								end
							end
						end
					end
				end
			end
		end
		return next(Avoid) and Avoid or nil
	end
	
	local function Elapsed(Now: number)
		local State = bedwars.Store and bedwars.Store:getState()
		local Started = State and State.Game and State.Game.startTime
		if Started and Started > 0 then
			return math.max(workspace:GetServerTimeNow() - Started, 0)
		end
		return Now - World.match.began
	end
	
	local function InferPhase()
		local Me, Match = World.self, World.match
		if Match.enemyTeams == 0 then
			return "VICTORY"
		elseif Match.enemyPlayers <= 1 and (Match.beds == 0 or Match.peakPlayers > 1) then
			return "FINAL"
		elseif Match.beds == 0 or Match.enemyTeams < Match.peakTeams and Match.enemyTeams <= 2 then
			return "ENDGAME"
		elseif Match.developed or Match.beds < Match.peakBeds or next(World.broken) ~= nil or Me.sword > 25 or Me.armor >= 0.3 or Match.elapsed > 420 then
			return "MIDGAME"
		elseif Match.elapsed < 45 then
			return "OPENING"
		end
		return "PRESSURE"
	end
	
	local function Remember(Entry, Now: number)
		local Record = World.enemies[Entry.id]
		if not Record then
			Record = {id = Entry.id, player = Entry.player, name = Entry.player.Name, seenAt = 0, volatility = 0, chaseFailures = 0, combatFailures = 0, lostAt = -math.huge, lastInteraction = 0}
			World.enemies[Entry.id] = Record
		end
	
		Record.team, Record.present = Entry.team, Now
		if Entry.alive and Record.deathAt and Entry.root == Record.corpse and Now - Record.deathAt < 3 then
			return Record
		end
		if Entry.alive then
			if not Record.alive and Record.respawnAt then
				Record.respawnedAt = Now
				World.spawns[Entry.team] = Entry.position
				if World.broken[Entry.team] then
					Record.huntUntil = Now + Tuning.HuntWindow
				end
			end
			Record.respawnAt = nil
			local Flat: Vector3 = Entry.velocity * Planar
			Record.drift = if Record.drift then Record.drift:Lerp(Flat, Tuning.DriftRate) else Flat
			if Flat.Magnitude > 4 then
				local Turned: boolean = Record.heading ~= nil and Record.heading:Dot(Flat.Unit) < 0.5
				Record.volatility = math.clamp(Record.volatility * 0.85 + (Turned and 0.25 or 0), 0, 0.9)
				Record.heading = Flat.Unit
			else
				Record.volatility *= 0.9
			end
			Record.alive, Record.deathAt, Record.corpse, Record.absent = true, nil, nil, nil
			Record.root, Record.position, Record.velocity, Record.seenAt = Entry.root, Entry.position, Entry.velocity, Now
			Record.health, Record.maxHealth = Entry.health, math.max(Entry.maxHealth, 1)
			Record.protected = Entry.protected
			Record.falling = Entry.velocity.Y < -40 and not workspace:Raycast(Entry.position, Vector3.new(0, -80, 0), Senses.Params)
		else
			if Record.alive then
				Record.absent = Entry.health > 0
			end
			Record.alive, Record.root = false, nil
			Record.deathAt = Record.deathAt or Now
		end
		local Unloaded: boolean = Entry.sword == 0 and (Record.sword or 0) > 0 and (not Entry.alive or Now - (Record.respawnedAt or -math.huge) < Tuning.RespawnGear)
		if Entry.gearKnown and not Unloaded then
			Record.sword, Record.armor, Record.ranged, Record.gearAt = Entry.sword, Entry.armor, Entry.ranged, Now
			Record.emeralds, Record.diamonds = Entry.emeralds or 0, Entry.diamonds or 0
		end
		return Record
	end
	
	local function Observe(Now: number)
		local Me, Match = World.self, World.match
		local Character: Model? = lplr.Character
		Me.position, Me.team = entitylib.character.RootPart.Position, tostring(lplr:GetAttribute("Team"))
		Me.health = Character:GetAttribute("Health") or 0
		Me.maxHealth = math.max(Character:GetAttribute("MaxHealth") or 100, 1)
		Me.ratio = math.clamp(Me.health / Me.maxHealth, 0, 1)
		Me.speed = TravelSpeed()
		local Samples = Me.samples
		table.insert(Samples, {at = Now, health = Me.health})
		while Now - Samples[1].at > Tuning.BurstWindow do
			table.remove(Samples, 1)
		end
		local Peak: number = Me.health
		for _, v: any in Samples do
			Peak = math.max(Peak, v.health)
		end
		if Peak - Me.health >= Tuning.BurstLoss * Me.maxHealth then
			if Now - (Brain.burstAt or -math.huge) > Tuning.BurstMemory then
				MarkDirty("Losing health fast")
			end
			Brain.burstAt = Now
		end
		local Wool, Amount = getWool()
		Me.wool, Me.blocks = Wool, Wool and Amount or 0
		local Sword, Armor = Senses.Gear(store.inventory.inventory)
		Me.sword, Me.armor, Me.armorSlots = Sword, 0, Armor
		for _, v: number in Armor do
			Me.armor += v
		end
		Me.armor = math.clamp(Me.armor, 0, 0.9)
		table.clear(Me.resources)
		for _, v: any in store.inventory.inventory.items do
			Me.resources[v.itemType] = (Me.resources[v.itemType] or 0) + v.amount
		end
	
		local Teams = World.teams
		table.clear(Teams)
		table.clear(World.teammates)
		for _, v: any in Senses.Beds() do
			Teams[v.team] = {id = v.team, bed = not World.broken[v.team] and v or nil, members = 0, alive = 0}
			World.homes[v.team] = v.position
		end
	
		local Contacts, Strikes, Striking = 0, 0, Reach() + Tuning.ContestMargin
		for _, v: any in Senses.Roster() do
			local Team = Teams[v.team]
			if not Team then
				Team = {id = v.team, members = 0, alive = 0}
				Teams[v.team] = Team
			end
			Team.members += 1
			Team.alive += v.alive and 1 or 0
			if v.enemy then
				local Record = Remember(v, Now)
				local Distance: number = Record.alive and (Record.position - Me.position).Magnitude or math.huge
				if Distance <= Tuning.ContactRange then
					Contacts += 1
				end
				if Distance <= Striking then
					Strikes += 1
				end
			elseif v.alive then
				table.insert(World.teammates, v.position)
			end
		end
		for Id: string, v: any in World.enemies do
			if Now - v.present > 2 then
				World.enemies[Id] = nil
			end
		end
		table.clear(World.respawns)
		for _, v: any in World.enemies do
			local At: number? = v.respawnAt
			local Spawn: Vector3? = At and not v.alive and (World.spawns[v.team] or World.homes[v.team]) or nil
			if Spawn and At - Now <= Tuning.RespawnLead and Now - At <= Tuning.RespawnGrace then
				table.insert(World.respawns, {record = v, position = Spawn, at = At})
			end
		end
		local Root: BasePart = entitylib.character.RootPart
		local Head: BasePart? = lplr.Character:FindFirstChild("Head")
		if Senses.Ground(Root.Position) and Head and #workspace:GetPartBoundsInBox(Head.CFrame, Head.Size, Senses.Overlap) == 0 then
			Me.safe = Root.Position
		end
	
		local Own = Teams[Me.team]
		Match.ownBed = Own ~= nil and Own.bed ~= nil
		Match.enemyTeams, Match.enemyPlayers, Match.beds = 0, 0, 0
		for TeamId: string, v: any in Teams do
			if TeamId ~= Me.team and v.members > 0 then
				Match.enemyTeams += 1
				Match.enemyPlayers += v.members
				Match.beds += v.bed and 1 or 0
			end
		end
		Match.peakTeams = math.max(Match.peakTeams, Match.enemyTeams)
		Match.peakBeds = math.max(Match.peakBeds, Match.beds)
		Match.peakPlayers = math.max(Match.peakPlayers, Match.enemyPlayers)
		Match.elapsed = Elapsed(Now)
		Match.phase = InferPhase()
		Match.developed = Match.developed or Match.phase ~= "OPENING" and Match.phase ~= "PRESSURE"
		if Contacts > Match.contacts then
			MarkDirty("Enemy contact")
		end
		if Strikes > Match.strikes then
			MarkDirty("Enemy in striking range")
		end
		Match.contacts, Match.strikes = Contacts, Strikes
		if Brain.thoughtRatio and Me.ratio < Brain.thoughtRatio - 0.2 then
			MarkDirty("Health dropped")
		end
	end
	
	local function Exposure(From: Vector3, To: Vector3, Except, Now: number)
		local Threat, Line = 0, To - From
		local Length: number = Line.Magnitude
		for _, v: any in World.enemies do
			if v ~= Except and v.alive and (v.position - To).Magnitude > 12 then
				local Along: number = Length > 0 and math.clamp((v.position - From):Dot(Line) / (Length * Length), 0, 1) or 0
				local Distance: number = (From + Line * Along - v.position).Magnitude
				if Distance < 18 then
					Threat += (1 - Distance / 18) * (v.gearAt and v.sword > 0 and v.sword or Tuning.UnknownDamage) * Confidence(v, Now)
				end
			end
		end
		return Threat
	end
	
	local function EstimateTo(Candidate, Cost: number?, Now: number)
		local Me = World.self
		local Speed: number = math.max(Me.speed, 1)
		local Goal = Brain.goal
		local Key: string = Candidate.approach or Candidate.key
		local Cached = Routing.profiles[Key]
		local Profile, Remembered
		if Goal and Goal.route and Goal.key == Candidate.key and Goal.approach == Candidate.approach then
			Profile = Goal.route
		elseif Cached and Now - Cached.at < Tuning.ProfileLifetime then
			if (Cached.origin - Me.position).Magnitude < 12 then
				Profile = Cached.profile
			else
				Remembered = Cached.profile and Cached.profile.Blocks or 64
			end
		end
	
		local Distance: number = (Candidate.position - Me.position).Magnitude
		local Threat: number = Exposure(Me.position, Candidate.position, Candidate.record, Now)
		if SkyTravel.Enabled and ((Candidate.position - Me.position) * Planar).Magnitude >= Tuning.FlightMinimum and not Flight.Barred(Candidate, Now) and Flight.Viable(Candidate, Now) then
			return {distance = Distance, blocks = 0, void = 0, threat = Threat, time = Distance / math.max(TravelSpeed(), 1) + Tuning.FlightOverhead, verified = true}
		end
		if Profile == false then
			return {distance = Distance, blocks = 64, void = Distance, threat = Threat, time = Distance / Speed + 20, verified = true}
		elseif Profile then
			return {distance = Profile.Length, blocks = Profile.Blocks, void = Profile.Void, threat = Threat, time = Profile.Length / Speed + Profile.Blocks * 0.125 + Profile.Gaps * 0.2, verified = true}
		end
	
		local Void: number = (Cost or 0) * 3
		local Crossing: number = Speed * FlyTime.Value
		local Blocks: number = math.max(math.ceil((Void - Crossing) / 3), 0)
		local Short = Routing.shortfalls[Candidate.key]
		local Known: boolean = Short ~= nil and Now - Short.at < Tuning.ShortfallLifetime
		if Remembered then
			Blocks, Known = Remembered, true
		end
		if Short and Now - Short.at < Tuning.ShortfallLifetime then
			Blocks = math.max(Blocks, Short.blocks)
		end
		return {distance = Distance, blocks = Blocks, void = Void, threat = Threat, time = Distance * Routing.detour / Speed + Blocks * 0.125, verified = Known}
	end
	
	local function Estimate(List, From: number, Now: number)
		local Positions, Owners = {}, {}
		for i: number = From, #List do
			local Candidate = List[i]
			if Candidate.position then
				table.insert(Positions, Candidate.position)
				table.insert(Owners, Candidate)
			end
		end
		local Costs = Extra.Navigation.World and #Positions > 0 and Extra.Navigation:GetBlockCosts(World.self.position, Positions, {Mode = "Blatant"}) or {}
		for i: number, v: any in Owners do
			v.estimate = EstimateTo(v, Costs[i], Now)
		end
	end
	
	local function Appraise(Candidate, Now: number)
		local Me = World.self
		local Estimate = Candidate.estimate
		local Fear: number = Aversion(Me.ratio)
		local Blocks: number = Estimate and Estimate.blocks or 0
		local Short: number = math.max(Blocks - math.max(Me.blocks - Reserve.Value, 0), 0)
		local Time: number = (Estimate and Estimate.time or 0) + (Candidate.extra or 0)
		local Risk: number = Candidate.risk or 0
		if Candidate.kind ~= "RETREAT" and not Candidate.record then
			Risk = math.max(Risk, Brain.pursuit or 0)
		end
		Candidate.short, Candidate.time = Short, Time
		Candidate.expected = Candidate.value * (Candidate.chance or 1)
		Candidate.cost = Time * Tuning.TimeWeight + Blocks * Tuning.BlockWeight + Short * Tuning.ShortWeight * ((Estimate and Estimate.verified or Candidate.open) and 1 or Tuning.GuessedShort)
			+ (Estimate and Estimate.void or 0) * Tuning.VoidWeight * Fear
			+ Risk * math.min(DeathCost(), Candidate.stake or math.huge) * Fear
			+ ((Candidate.threat or 0) + (Estimate and Estimate.threat or 0)) * Tuning.ThreatWeight * Fear
			+ Penalty(Candidate.key, Now) + Penalty(Candidate.approach, Now)
		Candidate.score = Candidate.expected - Candidate.cost
		return Candidate
	end
	
	local function Shortage(List, From: number)
		local Needed: number = 0
		for i: number = From, #List do
			local Candidate = List[i]
			if Candidate.short and Candidate.short > 0 and (Candidate.estimate.verified or Candidate.open) and Candidate.score + Candidate.short * Tuning.ShortWeight > 0 then
				Needed = math.max(Needed, math.min(Candidate.estimate.blocks, 64))
			end
		end
		return Needed
	end
	
	local function AddBeds(List, Now: number)
		local Me, Match = World.self, World.match
		local Phase = Tuning.Phases[Match.phase]
		for _, Team: any in World.teams do
			local Bed = Team.bed
			local Shield: number = Bed and math.max(Bed.shield - workspace:GetServerTimeNow(), 0) or 0
			if Team.id == Me.team or not Bed or Bed.locked or Team.members == 0 or Shield > Tuning.ShieldWait then
				continue
			end
	
			local Value: number = Tuning.BedValue * Phase.bed * (1 + 0.15 * math.max(Team.members - 1, 0)) * (Match.enemyTeams == 1 and 1.2 or 1) * (if Brain.rushing then Tuning.RushBed elseif Brain.unarmed then Tuning.UnarmedFactor elseif Brain.behind then Tuning.BehindFactor else 1)
			local Cover = Senses.Cover(Bed.position)
			local Threat, Count = ThreatNear(Bed.position, DefendRange.Value, Now)
			local Odds, Helping, Guards = 1, 0, 0
			for _, v: any in World.enemies do
				local Grudge: boolean = v.killedAt ~= nil and Now - v.killedAt < Tuning.GrudgeTime
				if v.team == Team.id and (v.alive and v.position and (v.position - Bed.position).Magnitude <= DefendRange.Value or Grudge) then
					Odds = math.min(Odds, (CombatEstimate(v, Bed.position, Now)))
					Guards += Grudge and 1 or 0
				end
			end
			Count = math.max(Count, Guards)
			for _, v: Vector3 in World.teammates do
				if (v - Bed.position).Magnitude <= 12 then
					Helping += 1
				end
			end
	
			local Reason: string = `{Cover == 0 and "exposed" or `{Cover} cover`} bed, {Count} defender{Count == 1 and "" or "s"}{Helping > 0 and ", teammate already there" or ""}{Brain.unarmed and ", outsworded" or ""}{Brain.behind and ", outarmored" or ""}`
			for _, Side: {Name: string, Offset: Vector3} in Tuning.Sides do
				local Position: Vector3 = Bed.position + Side.Offset
				table.insert(List, {
					kind = "DESTROY_BED",
					key = `bed:{Team.id}`,
					approach = `bed:{Team.id}:{Side.Name}`,
					label = `team {Team.id} bed ({Side.Name})`,
					team = Team.id,
					bed = Bed,
					position = Position,
					value = Value * (Helping > 0 and 0.85 or 1),
					chance = Count > 0 and 0.35 + 0.65 * Odds or 1,
					risk = Count > 0 and (1 - Odds) * 0.7 or 0,
					threat = Threat * 0.5 + (ThreatNear(Position, 18, Now)),
					extra = 1.5 + Cover * 0.7 + Shield,
					reason = Reason
				})
			end
		end
	end
	
	local function Contender(Record)
		local Diamond = bedwars.ItemMeta.diamond_sword
		if (Record.sword or 0) >= (Diamond and Diamond.sword.damage or 42) or (Record.armor or 0) >= Tuning.DiamondArmor then
			return false
		end
		for _, Site: any in Senses.Sites().Generators do
			if Site.resource == "emerald" and (Site.position - Record.position).Magnitude <= Tuning.DenyRange then
				return true
			end
		end
		return false
	end
	
	local function AddKills(List, Now: number)
		local Me, Match = World.self, World.match
		local Phase = Tuning.Phases[Match.phase]
		local Goal, Own = Brain.goal, World.teams[Me.team]
		local Cornering: number = Escape(Now)
		local Focus = Goal and Goal.record
		for _, Record: any in World.enemies do
			if not Record.alive or not Record.position or Record.falling then
				continue
			end
	
			local Team = World.teams[Record.team]
			local Bedless: boolean = not (Team and Team.bed)
			local Value: number = Tuning.KillValue
			if Bedless then
				Value = Match.enemyPlayers <= 1 and Tuning.VictoryValue or Team and Team.members <= 1 and Tuning.EliminationValue or Tuning.FinalKillValue
			end
			Value += (1 - math.clamp(Record.health / Record.maxHealth, 0, 1)) * Tuning.WeakValue
			local Loot: number = (Record.emeralds or 0) * Tuning.EmeraldBounty + (Record.diamonds or 0) * Tuning.DiamondBounty
			local Contending: boolean = Contender(Record)
			Value += math.min(Loot, Tuning.BountyLimit) + (Contending and Tuning.DenyValue or 0)
			if Goal and Goal.kind == "DESTROY_BED" and Goal.team == Record.team and (Record.position - Goal.bed.part.Position).Magnitude <= DefendRange.Value then
				Value += Tuning.DefenderValue
			end
	
			local Kind: string = "ELIMINATE_PLAYER"
			local Intrusion: number = Own and Own.bed and (Record.position - Own.bed.position).Magnitude or math.huge
			if Intrusion <= DefendRange.Value and not Brain.rushing then
				Kind = "DEFEND_BED"
				Value += Tuning.IntruderValue + (if Intrusion <= Tuning.RaidRange then Tuning.RaidValue else 0)
			end
			local Distance: number = (Record.position - Me.position).Magnitude
			local Cornered: boolean = Now - (Brain.corneredAt or -math.huge) < Tuning.CorneredTime and Distance <= 25
			if Cornered then
				Value += Tuning.CorneredValue
			end
			local Chance, Count, _, Hits = CombatEstimate(Record, Record.position, Now)
			if Brain.retreating and not Cornered and Hits > 1 then
				continue
			end
			Value *= Phase.kill * (Record.protected and 0.4 or 1)
			local Anchored: boolean = not Goal or Goal.kind == "WAIT" or Goal.subgoal == "BREAK" or Goal.subgoal == "COLLECT" or Goal.subgoal == "BUY" or Goal.subgoal == "COVER" or Goal.kind == "DESTROY_BED" and (Goal.bed.position - Me.position).Magnitude <= Tuning.BreakRange
			local Current: boolean = Goal ~= nil and Goal.record == Record
			local Rival: boolean = Focus ~= nil and Focus ~= Record and Focus.alive == true
			local Engaged: boolean = Current and Distance <= Tuning.EngageRange
			local Hitting: boolean = Attacking(Record, Now)
			local Offset: Vector3 = (Record.position - Me.position) * Planar
			local Away: number = Offset.Magnitude > 0.1 and (Record.velocity * Planar):Dot(Offset.Unit) or 0
			local Drift: number = Offset.Magnitude > 0.1 and ((Record.drift or Record.velocity) * Planar):Dot(Offset.Unit) or 0
			local Close: boolean = Distance <= math.min(Reach(), Tuning.Leash - Tuning.ContestMargin) and Now - (Record.releasedAt or -math.huge) > Tuning.ReleaseCooldown
			local Striking: boolean = Hitting and Distance <= Reach() + Tuning.ContestMargin or Close and Visible(Record)
			local Charging: boolean = Close and Away < -Tuning.ChargingSpeed
			local Objective = Goal and (Goal.resume or (Tuning.Resumable[Goal.kind] or Goal.bedless) and Goal)
			local Kiting: boolean = Goal ~= nil and Goal.subgoal == "BREAK" and not Goal.close
			local Harassed: boolean = Distance <= Tuning.HarassRange and Now - (Record.shotAt or -math.huge) < Tuning.HarassMemory
			local Contested: boolean = not Brain.retreating and not Record.protected and Chance >= (if Engaged or Harassed then Tuning.HoldOdds else Tuning.ContestOdds) and (Engaged or Harassed or Striking and (Hitting or not Rival and not Kiting and (Anchored or Charging)))
			local Avoidable: number = Hitting and Distance <= Reach() + Tuning.ContestMargin and Cornering or 1
			local Hunted: boolean = not Rival and not Brain.retreating and not Record.protected and Now < (Record.huntUntil or 0) and Chance >= Tuning.ContestOdds
	
			local Closing: number = Me.speed - math.max(Drift, 0)
			local CatchTime: number = Distance <= Tuning.EngageRange and 0 or Closing > 1 and math.min(Distance / Closing, 30) or 30
			local Catchable: number = (Distance <= Tuning.EngageRange or Closing > 1 or Current) and 1 or 0.3
			local Evasive: number = if Current or Distance <= Tuning.EngageRange then 1 else Tuning.ChaseDecay ^ (Record.chaseFailures * math.max(1 - (Now - (Record.chaseFailedAt or -math.huge)) / Tuning.ChaseMemory, 0))
			local Reason: string = `win {math.floor(Chance * 100)}%, {Hits} hit{Hits == 1 and "" or "s"}, {Bedless and "bedless" or "bed alive"}`
			if Count > 0 then
				Reason ..= `, {Count} nearby`
			end
			if Contending then
				Reason ..= ", contesting emeralds"
			end
			if Outranged(Record) then
				Reason ..= `, outranges us at {math.floor(Record.reach)} studs`
			end
			if (Record.emeralds or 0) > 0 then
				Reason ..= `, carrying {Record.emeralds} emerald{Record.emeralds == 1 and "" or "s"}`
			end
			if Contested then
				Reason ..= Hitting and ", hitting us" or ", in striking range"
			end
			table.insert(List, {
				kind = Kind,
				key = `kill:{Record.id}`,
				label = Record.name,
				record = Record,
				bedless = Bedless,
				urgent = Cornered or Contested or Hunted,
				cornered = Cornered,
				resume = Contested and Objective or nil,
				position = Intercept(Record),
				value = Value,
				chance = Chance * Catchable * Evasive,
				odds = Chance,
				risk = (1 - Chance) * 0.8 * Avoidable,
				threat = Count * 12,
				extra = math.max(CatchTime - Distance / math.max(Me.speed, 1), 0) + Hits * Settings.CombatRate.Value + 1.5,
				reason = Reason
			})
		end
	end
	
	local function AddCamps(List, Now: number)
		local Me, Match = World.self, World.match
		local Phase = Tuning.Phases[Match.phase]
		for _, Record: any in World.enemies do
			local Team = World.teams[Record.team]
			local Spawn: Vector3? = World.spawns[Record.team] or World.homes[Record.team]
			local At: number? = Record.respawnAt
			local Shielded: boolean = Record.alive and Record.protected and Now < (Record.huntUntil or 0)
			if not Spawn or Team and Team.bed or not Shielded and (Record.alive or not At or At - Now > Tuning.CampLead) then
				continue
			end
			local Toward: Vector3 = (Me.position - Spawn) * Planar
			local Stand: Vector3 = Spawn + (Toward.Magnitude > 0.1 and Toward.Unit or Vector3.new(1, 0, 0)) * math.min(Tuning.CampRadius, Toward.Magnitude)
			local Health: number = Record.health
			Record.health = Record.maxHealth or 100
			local Chance: number = CombatEstimate(Record, Spawn, Now)
			Record.health = Health
			table.insert(List, {
				kind = "CAMP_SPAWN",
				key = `camp:{Record.id}`,
				label = Record.name,
				camper = Record,
				position = Stand,
				value = (Match.enemyPlayers <= 1 and Tuning.VictoryValue or Team and Team.members <= 1 and Tuning.EliminationValue or Tuning.FinalKillValue) * Phase.kill,
				chance = Chance,
				odds = Chance,
				urgent = Chance >= Tuning.ContestOdds and (Me.position - Spawn).Magnitude <= Tuning.CampReach,
				risk = (1 - Chance) * 0.8,
				extra = At and math.max(At - Now, 0) or 0,
				reason = `waiting for {Record.name} to respawn without a bed, win {math.floor(Chance * 100)}%`
			})
		end
	end
	
	local function OuterShell()
		local Taken: {[string]: boolean} = {["0,0,0"] = true, ["0,0,1"] = true}
		for _, v: Vector3 in Tuning.Cover do
			Taken[`{v.X},{v.Y},{v.Z}`] = true
		end
		local Cells: {Vector3} = {}
		for _, v: Vector3 in Tuning.Cover do
			for _, Side: Vector3 in {Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0)} do
				local Cell: Vector3 = v + Side
				local Key: string = `{Cell.X},{Cell.Y},{Cell.Z}`
				if not Taken[Key] then
					Taken[Key] = true
					table.insert(Cells, Cell)
				end
			end
		end
		return Cells
	end
	
	local Shell: {Vector3} = OuterShell()
	
	local function CoverBlock(Strong: boolean)
		for _, v: string in Tuning.CoverBlocks do
			local Item = getItem(v)
			if Item and (Item.amount or 0) > 0 then
				return v, Item.amount
			end
		end
		if Strong then
			return nil, 0
		end
		local Wool, Amount = getWool()
		return Wool, Wool and Amount or 0
	end
	
	local function Uncovered(Bed: BasePart, Cells: {Vector3}?)
		local Open: {Vector3} = {}
		for _, v: Vector3 in Cells or Tuning.Cover do
			local Position: Vector3 = (Bed.CFrame * CFrame.new(v * 3)).Position
			if not getPlacedBlock(Position) then
				table.insert(Open, Position)
			end
		end
		return Open
	end
	
	local function AddProtect(List, Now: number)
		local Me, Match = World.self, World.match
		local Own = World.teams[Me.team]
		Brain.coverOpen = 0
		if not CoverBed.Enabled or Brain.rushing or not Own or not Own.bed or not Own.bed.part.Parent then
			return
		end
		local Open = Uncovered(Own.bed.part)
		Brain.coverOpen, Brain.shellOpen = #Open, 0
		if #Open == 0 then
			local Outer = Uncovered(Own.bed.part, Shell)
			local Strong, Amount = CoverBlock(true)
			Brain.shellOpen = #Outer
			if Strong and #Outer >= Tuning.CoverMinimum and not Suppressed("reinforce", Now) then
				table.insert(List, {
					kind = "PROTECT_BED",
					key = "reinforce",
					label = "own bed (outer layer)",
					bed = Own.bed,
					shell = true,
					open = #Outer,
					position = Own.bed.position,
					value = Tuning.ShellValue * (Tuning.CoverPhase[Match.phase] or 1) * math.min(#Outer, Amount) / #Shell,
					chance = 1,
					threat = (ThreatNear(Own.bed.position, 20, Now)),
					extra = #Outer * 0.15,
					reason = `{#Outer} open cells in the outer layer, {Amount} {Strong} carried`
				})
			end
			return
		end
		if #Open < Tuning.CoverMinimum or Suppressed("protect", Now) then
			return
		end
		table.insert(List, {
			kind = "PROTECT_BED",
			key = "protect",
			label = "own bed",
			bed = Own.bed,
			open = #Open,
			position = Own.bed.position,
			value = Tuning.CoverValue * (Tuning.CoverPhase[Match.phase] or 1) * #Open / #Tuning.Cover,
			chance = 1,
			threat = (ThreatNear(Own.bed.position, 20, Now)),
			extra = #Open * 0.15,
			reason = `{#Open} open cells around our bed`
		})
	end
	
	local function AddScout(List, Now: number)
		for _, Team: any in World.teams do
			if Team.id == World.self.team or Team.members == 0 or Team.alive > 0 or Team.bed then
				continue
			end
			local Last
			for _, v: any in World.enemies do
				if v.team == Team.id and v.position and (not Last or v.seenAt > Last.seenAt) then
					Last = v
				end
			end
			if Last and not (Last.deathAt and Now - Last.deathAt < 8) then
				table.insert(List, {
					kind = "SCOUT",
					key = `scout:{Team.id}`,
					label = `team {Team.id}`,
					position = Last.position,
					value = Tuning.ScoutValue * Tuning.Phases[World.match.phase].kill,
					chance = 1,
					reason = "Enemy location unknown, checking where they were last seen"
				})
			end
		end
	end
	
	local function Offer(Item: string)
		local ShopItem = bedwars.Shop.getShopItem(Item, lplr)
		if not ShopItem or ShopItem.disabled or ShopItem.lockedByForge or ShopItem.ignoredByKit and table.find(ShopItem.ignoredByKit, store.equippedKit) then
			return nil
		end
		local Upgrade = ShopItem.require and ShopItem.require.teamUpgrade
		if Upgrade and bedwars.Store then
			local Upgrades = bedwars.Store:getState().Bedwars.teamUpgrades
			if (Upgrades[Upgrade.upgradeId] or -1) < Upgrade.lowestTierIndex then
				return nil
			end
		end
		return {item = Item, currency = ShopItem.currency, price = ShopItem.price, cost = ShopItem.price, amount = ShopItem.amount, tiered = ShopItem.tiered}
	end
	
	local function TeamOffer(Item: string)
		local Meta = bedwars.TeamUpgradeMeta and bedwars.TeamUpgradeMeta[Item]
		if not Meta or not bedwars.Store or Meta.disabledInQueue and table.find(Meta.disabledInQueue, store.queueType) then
			return nil
		end
		local Upgrades = bedwars.Store:getState().Bedwars.teamUpgrades[lplr:GetAttribute("Team")] or {}
		local Index: number = (Upgrades[Item] or 0) + 1
		local Tier = Meta.tiers[Index]
		if not Tier or Tier.availableOnlyInQueue and not table.find(Tier.availableOnlyInQueue, store.queueType) then
			return nil
		end
		return {item = Item, upgrade = true, currency = "diamond", price = Tier.cost, cost = Tier.cost, tier = Index}
	end
	
	local function NextTier(Chain: {string}, Current: number, Field: string)
		for _, v: string in Chain do
			local Meta = bedwars.ItemMeta[v]
			local Value = Meta and Meta[Field] and (Meta[Field].damage or Meta[Field].damageReductionMultiplier)
			if Value and Value > Current then
				return v
			end
		end
		return nil
	end
	
	local function Home()
		local Me = World.self
		local Team = World.teams[Me.team]
		if Team and Team.bed then
			return Team.bed.position
		end
		for _, v: any in Senses.Sites().Generators do
			if v.owner == Me.team then
				return v.position
			end
		end
		return nil
	end
	
	local function Worth(Item: string)
		local Meta = bedwars.ItemMeta[Item]
		return Meta and (Meta.sword and Meta.sword.damage or Meta.armor and Meta.armor.damageReductionMultiplier) or 0
	end
	
	local function Scheduled(Field: string, Elapsed: number)
		local Best: number = 0
		for _, v: any in Tuning.GearPlan do
			local Meta = bedwars.ItemMeta[v.item]
			if Elapsed >= v.at and Meta and Meta[Field] then
				Best = math.max(Best, Worth(v.item))
			end
		end
		return Best
	end
	
	local function Outfit()
		local Me = World.self
		local Sword, Armor = 0, 0
		for _, v: any in World.enemies do
			if v.gearAt then
				Sword, Armor = math.max(Sword, v.sword or 0), math.max(Armor, v.armor or 0)
			end
		end
		local Chest = bedwars.ItemMeta[Tuning.Armors[1]]
		local Plate: number = Chest and Me.armorSlots[Chest.armor.slot] or 0
		local Blade: string? = NextTier(Tuning.Swords, Me.sword, "sword")
		local Vest: string? = Chest and NextTier(Tuning.Armors, Plate, "armor") or nil
		local Elapsed: number = World.match.elapsed
		local Late: number = Elapsed - Tuning.PlanGrace
		local Outsworded: boolean = Blade ~= nil and (Sword > Me.sword or Scheduled("sword", Late) > Me.sword)
		local Exposed: boolean = Vest ~= nil and (Armor > Me.armor + Tuning.GearMargin or Scheduled("armor", Late) > Plate)
		return {
			blade = Blade,
			vest = Vest,
			sword = Outsworded or Blade ~= nil and Scheduled("sword", Elapsed) > Me.sword,
			armor = Exposed or Vest ~= nil and Scheduled("armor", Elapsed) > Plate,
			outsworded = Outsworded,
			exposed = Exposed
		}
	end
	
	local function Archery()
		for _, v: any in store.inventory.inventory.items do
			local Meta = bedwars.ItemMeta[v.itemType]
			local Source = Meta and Meta.projectileSource
			if Source and Source.ammoItemTypes and table.find(Source.ammoItemTypes, "arrow") then
				return true
			end
		end
		return false
	end
	
	local function Quiver()
		local Meta = bedwars.ProjectileMeta and bedwars.ProjectileMeta.arrow
		local Damage: number = Meta and Meta.combat and Meta.combat.damage or Tuning.ArrowDamage
		local Goal = Brain.goal
		local Focus = Goal and Goal.record
		local Shots: number = 0
		for _, v: any in World.enemies do
			if v == Focus or not Focus and (v.alive or v.respawnAt) then
				local Armor: number = if v.gearAt then v.armor or 0 else Tuning.UnknownArmor
				Shots = math.max(Shots, (v.maxHealth or 100) / math.max(Damage * (1 - Armor), 1) / Tuning.ArrowAccuracy)
			end
		end
		return math.clamp(math.ceil(Shots / 8) * 8, Tuning.ArrowFloor, Tuning.ArrowCap)
	end
	
	local function Needs()
		local Me, List = World.self, {}
		local Spare, Required = Me.blocks - Reserve.Value, Brain.blocksNeeded or 0
		local Covering: number = if CoverBed.Enabled and not Brain.rushing then Brain.coverOpen or 0 else 0
		if Covering >= Tuning.CoverMinimum and Spare < Covering then
			local Worth: number = Tuning.CoverValue * (Tuning.CoverPhase[World.match.phase] or 1) * Covering / #Tuning.Cover
			table.insert(List, {item = "wool_white", urgency = "now", blocks = math.max(Required, Covering) - Spare, worth = Worth})
		elseif Spare < Required then
			table.insert(List, {item = "wool_white", urgency = "now", blocks = Required - Spare})
		elseif Me.blocks < Reserve.Value then
			table.insert(List, {item = "wool_white", urgency = "nice", affordable = true})
		end
		local Gear = Brain.gear or {}
		local Outmatched: boolean = Brain.odds ~= nil and Brain.odds < Tuning.InvestOdds
		if Gear.blade then
			local ShopItem = bedwars.Shop.getShopItem(Gear.blade, lplr)
			local Urgency: string = if Gear.sword then "parity" elseif Outmatched or ShopItem and ShopItem.currency == "emerald" then "soon" else "nice"
			table.insert(List, {item = Gear.blade, urgency = Urgency, affordable = Urgency == "nice"})
		end
		if Gear.vest then
			local Urgency: string = if Gear.armor then (if Brain.recovering or not World.match.ownBed and Gear.exposed then "parity" else "armor") elseif Outmatched then "soon" else "nice"
			table.insert(List, {item = Gear.vest, urgency = Urgency, affordable = Urgency == "nice"})
		end
		local Behind: boolean = Gear.sword or Gear.armor or Outmatched
		local Chest = bedwars.ItemMeta[Tuning.Armors[1]]
		local Plate: number = Chest and Me.armorSlots[Chest.armor.slot] or 0
		local Armed: boolean = Worth("iron_sword") > 0 and Me.sword >= Worth("iron_sword") and Worth("iron_chestplate") > 0 and Plate >= Worth("iron_chestplate")
		if Settings.BuyBow.Enabled and Armed then
			if not Archery() then
				table.insert(List, {item = "wood_bow", urgency = "soon", affordable = true})
			else
				local Arrows = getItem("arrow")
				local Held: number = Arrows and Arrows.amount or 0
				local Wanted: number = Quiver()
				if Held < Wanted then
					local Short: boolean = Held < Tuning.ArrowFloor or Behind and Held < Wanted / 2
					table.insert(List, {item = "arrow", urgency = if Short then "soon" else "nice", affordable = true})
				end
			end
		end
		if Brain.rushing then
			return List
		end
		for _, v: string in Tuning.TeamUpgrades do
			if v == "TEAM_GENERATOR" and (Brain.recovering or not World.match.ownBed) and Behind then
				continue
			end
			local Urgency: string = if v == "ARMOR" then "armor" elseif v == "TEAM_GENERATOR" and World.match.elapsed < Tuning.EconomyWindow then "invest" else "upgrade"
			table.insert(List, {item = v, urgency = Urgency, team = true})
		end
		if CoverBed.Enabled and (Brain.shellOpen or 0) >= Tuning.CoverMinimum and select(2, CoverBlock(true)) < math.min(Brain.shellOpen, Tuning.CoverBatch) then
			table.insert(List, {item = Tuning.CoverBlocks[1], urgency = "cover"})
		end
		return List
	end
	
	local function AddEconomy(List, Now: number)
		local Me = World.self
		local Phase = Tuning.Phases[World.match.phase]
		local Sites = Senses.Sites()
		local Stock = Senses.Stock(Routing.stock)
		local Base = Home()
		local Invest: number = math.max(Phase.resource, 1 - (Brain.odds or 1))
		local Wanted = Needs()
		local Saving: {[string]: number} = {}
		local Armor: string? = Me.armor == 0 and Me.sword >= Worth("stone_sword") and Brain.gear and Brain.gear.vest or nil
		table.sort(Wanted, function(A, B)
			local Left, Right = Tuning.Utility[A.urgency], Tuning.Utility[B.urgency]
			if Left == Right and Armor then
				return A.item == Armor and B.item ~= Armor
			end
			return Left > Right
		end)
		for _, Need: any in Wanted do
			local Deal = if Need.team then TeamOffer(Need.item) else Offer(Need.item)
			local Meta = bedwars.ItemMeta[Need.item]
			local Unique: boolean = Need.team == true or Meta ~= nil and (Meta.sword or Meta.armor or Meta.projectileSource) ~= nil
			if not Deal or Suppressed(`buy:{Need.item}`, Now) or Unique and Now - (Routing.bought[Need.item] or -math.huge) < Tuning.PurchaseGrace then
				continue
			end
			if Need.blocks and Deal.amount then
				Deal.cost = Deal.price * math.max(math.ceil(Need.blocks / Deal.amount), 1)
			end
	
			local Value: number = math.max(Need.worth or 0, Tuning.Utility[Need.urgency] * ((Need.urgency == "now" or Need.urgency == "parity") and 1 or Need.urgency == "cover" and (Tuning.CoverPhase[World.match.phase] or 1) or Invest))
			if Brain.recovering and Need.urgency == "parity" then
				Value = math.max(Value, Tuning.RecoveryGear)
			end
			local Have: number = Me.resources[Deal.currency] or 0
			local Spend = Routing.spent[Deal.currency]
			if Spend and Now - Spend.at < Tuning.SpendLag and Have >= Spend.before then
				Have -= Spend.price
			end
			local Reserved: number = if Need.urgency == "now" then 0 else Saving[Deal.currency] or 0
			if Tuning.Utility[Need.urgency] >= Tuning.SaveUrgency then
				Saving[Deal.currency] = (Saving[Deal.currency] or 0) + Deal.cost
			end
			Deal.cost += Reserved
			if Have >= Deal.cost then
				for _, Site: any in Deal.upgrade and Sites.Upgrades or Sites.Shops do
					if Site.target.Parent and (not Deal.upgrade or Base and (Site.position - Base).Magnitude <= Tuning.BaseRadius) then
						table.insert(List, {
							kind = "BUY_UPGRADE",
							key = `buy:{Need.item}`,
							approach = `buy:{Need.item}:{Site.id}`,
							label = Need.item,
							site = Site,
							purchase = Deal,
							position = Site.position,
							value = Value,
							chance = 1,
							threat = (ThreatNear(Site.position, 20, Now)),
							risk = SiteRisk(Site.position, Now),
							reason = `{Need.urgency} purchase, {Deal.price} {Deal.currency} on hand`
						})
					end
				end
			elseif not Need.affordable and (not Brain.rushing or Need.urgency == "now") then
				local Missing: number = Deal.cost - Have
				for _, Site: any in Sites.Generators do
					local Owner = Site.owner and World.teams[Site.owner]
					if Site.resource == Deal.currency and Site.target.Parent and (Site.owner == Me.team or not Owner or Owner.members == 0 or not Owner.bed) and not Suppressed(`collect:{Site.id}`, Now) then
						local Pooled, Rate = 0, 0
						for _, Other: any in Sites.Generators do
							if Other.resource == Site.resource and Other.target.Parent and (Other.position - Site.position).Magnitude <= Tuning.ClusterRange then
								local Cooldown: number? = Other.target:GetAttribute("Cooldown")
								Pooled += Stock[Other.id] or 0
								Rate += if Cooldown and Cooldown > 0 then 1 / Cooldown else World.rates[Deal.currency]
							end
						end
						local Ready: number = math.min((Stock[Site.id] or 0) > 0 and Pooled or 0, Missing)
						table.insert(List, {
							kind = "COLLECT_RESOURCE",
							key = `collect:{Site.id}`,
							label = Site.id,
							site = Site,
							purchase = Deal,
							need = Deal.cost,
							currency = Deal.currency,
							position = Site.position,
							value = Value * 0.85,
							chance = 1,
							threat = (ThreatNear(Site.position, 20, Now)),
							risk = math.max(SiteRisk(Site.position, Now), Pinned(Site.position, Now)),
							extra = (Missing - Ready) / math.max(Rate, World.rates[Deal.currency]) * (if Site.owner == Me.team then Tuning.HomeWait else 1),
							reason = `{Need.urgency}: {Missing} {Deal.currency} short for {Need.item}, {Ready} waiting there`
						})
					end
				end
			end
		end
	end
	
	local function FarmSpot(Now: number)
		local Me = World.self
		local Lines: {Vector3} = Sightlines(Now)
		local Reach: number = Pickup()
		local Best, Stand, Distance = nil, nil, Tuning.FarmRange
		for _, Site: any in Senses.Sites().Generators do
			local Owner = Site.owner and World.teams[Site.owner]
			if Site.resource == "iron" and Site.target.Parent and (Site.owner == Me.team or not Owner or Owner.members == 0 or not Owner.bed) and not Suppressed(`farm:{Site.id}`, Now) then
				local Gap: number = (Site.position - Me.position).Magnitude
				if Gap < Distance and ThreatNear(Site.position, Tuning.CoastClearance * 2, Now) == 0 and SiteRisk(Site.position, Now) == 0 then
					local Spot: Vector3? = Site.position
					if #Lines > 0 then
						Spot = if ((Me.position - Site.position) * Planar).Magnitude <= Reach and not Exposed(Me.position, Lines) then Me.position else Shelter(Site.position, Reach, Lines)
					end
					if Spot then
						Best, Stand, Distance = Site, Spot, Gap
					end
				end
			end
		end
		return Best, Stand, #Lines > 0
	end
	
	local function Hideout(Now: number)
		local Lines: {Vector3} = Sightlines(Now)
		local Me = World.self
		if #Lines == 0 or not Exposed(Me.position, Lines) then
			return nil
		end
		return Shelter(Me.position, Tuning.ShelterRange, Lines)
	end
	
	local function AddRetreat(List, Now: number)
		local Me = World.self
		local Nearest: number = NearestEnemy(Me.position)
		if Nearest > 60 and not Brain.retreating then
			return
		end
	
		local Incoming, Danger, Spawning = 0, 0, 0
		for _, v: any in World.enemies do
			if v.alive and (v.position - Me.position).Magnitude <= 20 then
				Incoming += (v.gearAt and v.sword > 0 and v.sword or Tuning.UnknownDamage) * (1 - Me.armor) / Tuning.AttackInterval
				Danger = math.max(Danger, 1 - (CombatEstimate(v, v.position, Now)))
			end
		end
		for _, v: any in World.respawns do
			if (v.position - Me.position).Magnitude <= Tuning.RespawnRadius then
				Incoming += (v.record.gearAt and v.record.sword > 0 and v.record.sword or Tuning.UnknownDamage) * (1 - Me.armor) / Tuning.AttackInterval
				Danger = math.max(Danger, Tuning.RespawnDanger)
				Spawning += 1
			end
		end
		local Fear: number = Aversion(Me.ratio)
		local Exposed: boolean = Spawning > 0 and Me.ratio < math.min(math.max(Recover.Value, Health.Value + 10) / 100, 1)
		local Chased: number = (Brain.pursuit or 0) / Tuning.PursuitRisk
		Danger = math.max(Danger * math.clamp(Incoming * 2.5 / math.max(Me.health, 1), 0, 1) * Escape(Now), Chased)
		local Value: number = Danger * DeathCost() * (Fear - 0.6) * 0.8 + ((Brain.retreating or Exposed) and 35 * Fear or 0)
		if Value <= 0 then
			return
		end
		table.insert(List, {
			kind = "RETREAT",
			key = "retreat",
			label = "safety",
			value = Value,
			chance = 1,
			extra = 4,
			urgent = (Brain.retreating and Nearest <= 60 or Exposed) and Now - (Brain.corneredAt or -math.huge) >= Tuning.CorneredTime,
			reason = Brain.retreating and `health {math.floor(Me.ratio * 100)}%, healing before re-engaging` or Spawning > 0 and `{Spawning} enem{Spawning == 1 and "y" or "ies"} about to respawn here` or Chased >= Danger and `outmatched enemy closing in, {math.floor(Chased * 100)}% to lose that fight` or `{math.floor(Danger * 100)}% lethal pressure nearby`
		})
	end
	
	local function Measure(Goal, Root: BasePart)
		local Subgoal: string = Goal.subgoal
		if Subgoal == "BREAK" then
			return Goal.cover or 0
		elseif Subgoal == "TOWER" then
			return (Goal.bed.part.Position - Root.Position).Magnitude
		elseif Subgoal == "COVER" then
			return Goal.open or 0
		elseif Subgoal == "FIGHT" then
			return Goal.record.health or 0
		elseif Subgoal == "COLLECT" then
			return -(World.self.resources[Goal.currency] or 0)
		elseif Subgoal == "HOLD" or Subgoal == "BUY" or Subgoal == "PERCH" then
			return 0
		elseif Goal.kind == "RETREAT" then
			return -math.min((NearestEnemy(Root.Position)), 60)
		end
		return Goal.position and (Goal.position - Root.Position).Magnitude or 0
	end
	
	local function Progress(Goal)
		local Subgoal: string = Goal.subgoal
		if Subgoal == "BREAK" or Subgoal == "TOWER" or Subgoal == "FIGHT" or Subgoal == "COLLECT" or Subgoal == "BUY" or Subgoal == "COVER" then
			return 0.8
		end
		local Initial: number = Goal.initial or 0
		return Initial > 0 and math.clamp(1 - (Goal.best or Initial) / Initial, 0, 1) * 0.7 or 0
	end
	
	local function CancelRoute()
		if Routing.request then
			Routing.request.Cancelled = true
			Routing.request = nil
		end
		Routing.retryAt = 0
	end
	
	local function Descend()
		local State = Motion.aerial
		Motion.aerial = nil
		if not State or not State.up or not entitylib.isAlive then
			return
		end
		local Root: BasePart = entitylib.character.RootPart
		local Floor: RaycastResult? = workspace:Raycast(Root.Position, Vector3.new(0, -((State.lift or 0) + Tuning.SkyDrop), 0), Senses.Params)
		local Stand: Vector3? = Floor and Touchdown(Vector3.new(Root.Position.X, Floor.Position.Y + entitylib.character.HipHeight, Root.Position.Z), Root.Position.Y)
		if Stand then
			Root.CFrame = Extra.Ease(Root, CFrame.new(Stand) * Root.CFrame.Rotation)
			Root.AssemblyLinearVelocity = Vector3.zero
			Motion.written = Root.Position
		elseif State.stand then
			local Across: Vector3 = Vector3.new(State.stand.X, Root.Position.Y, State.stand.Z)
			local Speed: number = math.max(TravelSpeed(), 1)
			Motion.glide, Motion.leg = {across = Across, final = State.stand, speed = Speed, deadline = os.clock() + (Across - Root.Position).Magnitude / Speed + 1}, nil
		end
	end
	
	local function Retarget()
		CancelRoute()
		Descend()
		local Root = entitylib.isAlive and entitylib.character.RootPart
		if Motion.leg and Root and not Senses.Ground(Root.Position) then
			Motion.commit = Motion.leg
		end
		Motion.leg, Motion.orbit = nil, nil
		Agent:Invalidate("Objective changed")
	end
	
	local function Report(Text: string)
		if Debug.Enabled then
			warn(`[ElevateV4] AutoWin {Text}`)
		end
	end
	
	local function Fault(Kind: string, Text: string)
		if Agent and not Agent:Throttle(`fault:{Kind}`, Tuning.ReportInterval) then
			return
		end
		local Goal = Brain and Brain.goal
		local Context: string = Goal and `{Goal.kind} {Goal.label} ({Goal.subgoal})` or "no goal"
		warn(`[ElevateV4] AutoWin {Kind}: {Text} | {Context} | last failure: {Brain and tostring(Brain.failure) or "none"}`)
	end
	
	local function SetGoal(Candidate, Now: number)
		local Previous = Brain.goal
		local Root: BasePart = entitylib.character.RootPart
		if Previous and not Candidate.resume and (Candidate.kind == "BUY_UPGRADE" or Candidate.kind == "COLLECT_RESOURCE") then
			local Objective = Previous.resume or Previous.kind == "DESTROY_BED" and Previous or nil
			if Objective and Objective.kind == "DESTROY_BED" then
				Candidate.resume = Objective
			end
		end
		Brain.revision += 1
		Candidate.revision = Brain.revision
		Candidate.createdAt, Candidate.lastProgressAt, Candidate.stage, Candidate.faults = Now, Now, 0, 0
		Candidate.post = Candidate.resume and Root.Position or nil
		Candidate.subgoal = Candidate.kind == "RETREAT" and "PATH" or Candidate.kind == "WAIT" and not Candidate.position and "HOLD" or "APPROACH"
		Candidate.commitUntil = Now + (Tuning.Commit[Candidate.kind] or 2) * (1 + 0.5 * Brain.oscillation)
		Candidate.initial = Measure(Candidate, Root)
		Candidate.best, Candidate.measured = Candidate.initial, Candidate.subgoal
		Brain.goal = Candidate
		if Candidate.kind == "WAIT" then
			Brain.idleAt = Brain.idleAt or Now
		elseif (Candidate.score or 0) > 0 or Candidate.urgent then
			Brain.idleAt = nil
		end
		if Previous then
			Brain.previous = {key = Previous.key, ended = Now}
			if Candidate.kind == "RETREAT" and Previous.kind ~= "RETREAT" and Previous.kind ~= "WAIT" then
				RecordFailure(Previous.key, "Driven off", Now)
				if Previous.resume then
					RecordFailure(Previous.resume.key, "Driven off", Now)
				end
				if Previous.record and Previous.subgoal == "FIGHT" then
					Previous.record.combatFailures += 1
					Previous.record.lostAt = Now
				end
			end
		end
	
		local History = Brain.history
		table.insert(History, {key = Candidate.key, at = Now, urgent = Candidate.urgent})
		if #History > 8 then
			table.remove(History, 1)
		end
		local Count: number = #History
		if Count >= 3 and not History[Count].urgent and not History[Count - 1].urgent and History[Count].key == History[Count - 2].key and History[Count - 1].key ~= History[Count].key and Now - History[Count - 2].at < Tuning.OscillationWindow then
			Brain.oscillation = math.min(Brain.oscillation + 1, 3)
			Brain.oscillationAt = Now
		end
	
		Retarget()
		local Alternative = Brain.alternative
		Report(`-> {Candidate.kind} {Candidate.label} | score {string.format("%.1f", Candidate.score or 0)} | alt {Alternative and Alternative.kind or "none"} {Alternative and Alternative.label or ""} = {string.format("%.1f", Alternative and Alternative.score or 0)} | {Candidate.reason}`)
	end
	
	local function Valid(Goal)
		if Goal.kind == "DESTROY_BED" then
			local Team = World.teams[Goal.team]
			return not World.broken[Goal.team] and Team ~= nil and Team.bed ~= nil and Team.bed.part == Goal.bed.part and Goal.bed.part.Parent ~= nil
		elseif Goal.kind == "PROTECT_BED" then
			return CoverBed.Enabled and Goal.bed.part.Parent ~= nil and not World.broken[World.self.team]
		elseif Goal.record then
			local Record = Goal.record
			local Present: boolean = Record.alive or Record.absent == true and os.clock() - (Record.deathAt or 0) < Tuning.MissingGrace
			return Present and World.enemies[Record.id] == Record
		elseif Goal.camper then
			local Record = Goal.camper
			return World.enemies[Record.id] == Record and (not Record.alive and Record.respawnAt ~= nil or Record.alive and Record.protected and os.clock() < (Record.huntUntil or 0))
		elseif Goal.site then
			return Goal.site.target.Parent ~= nil
		end
		return true
	end
	
	local function Resume(Objective, Now: number, Reason: string)
		if not Objective or Brain.goal or Brain.retreating or not entitylib.isAlive or not Valid(Objective) then
			return
		end
		Brain.revision += 1
		Objective.revision, Objective.subgoal, Objective.measured = Brain.revision, "APPROACH", nil
		Objective.lastProgressAt, Objective.stage, Objective.faults, Objective.anchor = Now, 0, 0, nil
		Objective.commitUntil = Now + (Tuning.Commit[Objective.kind] or 2)
		Brain.goal, Brain.idleAt = Objective, nil
		table.insert(Brain.history, {key = Objective.key, at = Now, urgent = true})
		if #Brain.history > 8 then
			table.remove(Brain.history, 1)
		end
		Report(`resumed {Objective.kind} {Objective.label} ({Reason})`)
	end
	
	local function Finish(Goal, Now: number, Success: boolean, Reason: string)
		if Brain.goal ~= Goal then
			return
		end
		if Success and Goal.kind ~= "WAIT" then
			Agent.Memory:Success(Goal.key, Now)
			if Goal.approach then
				Agent.Memory:Success(Goal.approach, Now)
			end
		end
		Brain.goal, Brain.reason = nil, Reason
		Brain.previous = {key = Goal.key, ended = Now}
		Retarget()
		MarkDirty(Reason)
		Report(`{Success and "done" or "dropped"} {Goal.kind} {Goal.label} ({Reason})`)
		Resume(Goal.resume, Now, Reason)
	end
	
	local function Fail(Goal, Now: number, Reason: string)
		RecordFailure(Goal.key, Reason, Now)
		if Goal.approach then
			RecordFailure(Goal.approach, Reason, Now)
		end
		Finish(Goal, Now, false, Reason)
	end
	
	local function Refresh(Goal, Candidate)
		Goal.score, Goal.value, Goal.expected, Goal.cost, Goal.chance, Goal.time = Candidate.score, Candidate.value, Candidate.expected, Candidate.cost, Candidate.chance, Candidate.time
		Goal.reason, Goal.estimate = Candidate.reason, Candidate.estimate
		if Candidate.kind == "DESTROY_BED" then
			Goal.bed = Candidate.bed
			if Goal.subgoal == "APPROACH" and (Candidate.position - Goal.position).Magnitude > 6 then
				Goal.position, Goal.approach, Goal.label = Candidate.position, Candidate.approach, Candidate.label
			end
		elseif Candidate.kind == "WAIT" and Candidate.position and (not Goal.position or Candidate.covered and not Goal.covered or (Candidate.position - Goal.position).Magnitude > Tuning.ShelterShift) then
			Goal.position, Goal.label, Goal.covered, Goal.subgoal, Goal.approach = Candidate.position, Candidate.label, Candidate.covered, "APPROACH", Candidate.approach
		end
	end
	
	local function Rank(List)
		local Best, Ranked, Goal = {}, {}, Brain.goal
		local Kept: string? = Goal and Goal.approach and not Agent.Memory.failures[Goal.approach] and Goal.approach or nil
		for _, v: any in List do
			local Held = Best[v.key]
			local Locked: boolean = Held ~= nil and Kept ~= nil and Held.approach == Kept
			local Preferred: boolean = Kept ~= nil and v.approach == Kept
			if not Held or not Locked and (Preferred or v.score > Held.score) then
				Best[v.key] = v
			end
		end
		for _, v: any in Best do
			table.insert(Ranked, v)
		end
	
		local First, Second = 0, 0
		for _, v: any in Ranked do
			v.rate = math.max(v.score, 0) / (v.time + 5)
			if v.rate > First then
				First, Second = v.rate, First
			elseif v.rate > Second then
				Second = v.rate
			end
		end
	
		for _, v: any in Ranked do
			v.score -= Tuning.OpportunityWeight * v.time * (v.rate == First and Second or First)
			if Goal and v.key == Goal.key then
				v.score += Tuning.ContinueBonus + Tuning.ProgressBonus * Progress(Goal) + ((Goal.subgoal == "BREAK" or Goal.subgoal == "TOWER") and Tuning.BreakBonus or 0)
			end
		end
		table.sort(Ranked, function(A, B)
			if A.score ~= B.score then
				return A.score > B.score
			end
			return A.key < B.key
		end)
		return Ranked
	end
	
	local function Evaluate(Candidate, Best, Force: boolean?)
		if Routing.evaluating or not Candidate or not Candidate.position or Candidate.estimate and Candidate.estimate.verified or not Force and Best.score - Candidate.score > Tuning.SwitchMargin * 1.5 then
			return
		end
	
		Routing.evaluating = true
		local From, Key = World.self.position, Candidate.approach or Candidate.key
		local Avoid = Hazards(os.clock(), Candidate.record)
		task.spawn(function()
			local Options = PlanOptions("autowineval", Avoid, From)
			Options.Label = false
			local Success, Plan = pcall(Agent.Draft, Agent, From, Candidate.position, Options, nil, Candidate.key)
			Routing.evaluating = false
			if not Success then
				Fault("route probe failed", tostring(Plan))
			end
			local Profile = Success and Plan ~= nil and not Plan.Result.Partial and Plan:Profile(From) or false
			Routing.profiles[Key] = {at = os.clock(), origin = From, profile = Profile}
		end)
	end
	
	local function Urgency(Candidate)
		if not Candidate.urgent then
			return 0
		end
		return (Candidate.kind == "RETREAT" or Candidate.cornered) and Tuning.Urgency.Survival or Tuning.Urgency.Combat
	end
	
	local function Choose(Ranked, Now: number)
		local Viable = {}
		for _, v: any in Ranked do
			if Valid(v) then
				table.insert(Viable, v)
			end
		end
		Ranked = Viable
		local Best, Goal = Ranked[1], Brain.goal
		local Level: number = 0
		for _, v: any in Ranked do
			local Value: number = Urgency(v)
			if Value > Level then
				Best, Level = v, Value
			end
		end
		if Level == Tuning.Urgency.Combat and Best.record and (Best.odds or 1) < Tuning.OutmatchedOdds then
			for _, v: any in Ranked do
				if v.kind == "RETREAT" and v.score > 0 and v.score > Best.score + Tuning.SwitchMargin then
					Best = v
					break
				end
			end
		end
		local Held
		local Standing: boolean = Goal ~= nil and Valid(Goal)
		if Standing then
			for _, v: any in Ranked do
				if v.key == Goal.key then
					Held = v
					break
				end
			end
		end
		if Held then
			Goal.missingAt = nil
		elseif Standing and Level == 0 and Goal.record and not Brain.retreating then
			Goal.missingAt = Goal.missingAt or Now
			if Now - Goal.missingAt < Tuning.MissingGrace then
				Brain.candidates = Ranked
				return
			end
		end
		if Held and Held ~= Best and Urgency(Held) >= Level then
			local Focused: number = if not Held.record or Best.record == Held.record then 0 elseif Goal.subgoal == "FIGHT" then Tuning.FocusMargin elseif Goal.subgoal == "CHASE" then Tuning.ChaseFocus else 0
			local Margin: number = Tuning.SwitchMargin * (1 + 0.75 * Brain.oscillation) + (Now < Goal.commitUntil and Tuning.CommitMargin or 0) + Focused
			local Unproven: boolean = Level == 0 and Best.kind == Held.kind and not Best.record and Best.estimate ~= nil and not Best.estimate.verified and Held.estimate ~= nil and Held.estimate.verified
			if Best.score <= Held.score + Margin then
				Best = Held
			elseif Unproven then
				Evaluate(Best, Held, true)
				Best = Held
			end
		end
		if Urgency(Best) == 0 and Best.record and (Best.odds or 1) < Tuning.ContestOdds and Best.score <= 0 then
			for _, v: any in Ranked do
				if v.kind == "WAIT" then
					Best = v
					break
				end
			end
		end
	
		Brain.candidates = Ranked
		Brain.alternative = Ranked[1] ~= Best and Ranked[1] or Ranked[2]
		if Goal and Best.key == Goal.key then
			Refresh(Goal, Best)
		elseif Goal and Goal.resume and Best.key == Goal.resume.key then
			Finish(Goal, Now, false, "The interrupted objective outranks this")
			if Brain.goal and Brain.goal.key == Best.key then
				Refresh(Brain.goal, Best)
			else
				SetGoal(Best, Now)
			end
		else
			SetGoal(Best, Now)
		end
	
		local Probe, Promise = nil, Best.kind == "WAIT" and 0 or Best.score + Tuning.SwitchMargin
		for _, v: any in Ranked do
			local Estimate = v.estimate
			if Estimate and not Estimate.verified and v.kind ~= "BUY_UPGRADE" then
				local Unguessed: number = v.score + v.short * Tuning.ShortWeight * Tuning.GuessedShort + Estimate.blocks * Tuning.BlockWeight
				if Unguessed > Promise then
					Probe, Promise = v, Unguessed
				end
			end
		end
		if Probe then
			Evaluate(Probe, Best, true)
		else
			Evaluate(Brain.alternative, Best)
		end
	end
	
	local function Decide(Now: number)
		local Me = World.self
		local Epoch: number = Brain.epoch
		Brain.thoughtAt, Brain.thoughtRatio, Brain.nextThink, Brain.dirty = Now, Me.ratio, Now + Settings.TargetRate.Value, nil
		Agent.Memory:Expire(Now)
		if Brain.oscillation > 0 and Now - Brain.oscillationAt > Tuning.OscillationDecay then
			Brain.oscillation -= 1
			Brain.oscillationAt = Now
		end
	
		local Goal = Brain.goal
		local Plan = Agent:Current()
		if Goal and Plan and Plan.TargetId == Goal.key and not Plan.Expired then
			Goal.route = Plan:Profile(Me.position)
		end
	
		local List = {}
		local Gear = Outfit()
		local Blade = if Gear.outsworded then Offer(Gear.blade) else nil
		local Vest = if Gear.exposed then Offer(Gear.vest) else nil
		Brain.gear = Gear
		Brain.unarmed = Blade ~= nil and Blade.currency == "iron"
		Brain.behind = Vest ~= nil and Vest.currency == "iron"
		Brain.pursuit = Pursuit(Now)
		Brain.recovering = false
		if Gear.sword or Gear.armor then
			for _, v: any in World.enemies do
				if v.alive and Now - math.max(v.killedAt or -math.huge, v.lostAt) < Tuning.LossLifetime then
					Brain.recovering = true
					break
				end
			end
		end
		Brain.rushing = Speedrun.Enabled and not Brain.recovering and World.match.ownBed ~= false and World.match.beds > 0
		AddBeds(List, Now)
		AddKills(List, Now)
		AddCamps(List, Now)
		AddScout(List, Now)
		AddProtect(List, Now)
		Estimate(List, 1, Now)
		if Brain.epoch ~= Epoch then
			return
		end
		for _, v: any in List do
			if v.kind == "PROTECT_BED" and not v.shell and v.estimate then
				v.estimate.blocks += v.open
			end
		end
	
		local Odds
		for _, v: any in List do
			Appraise(v, Now)
			if v.odds then
				Odds = math.max(Odds or 0, v.odds)
			end
		end
		Brain.odds = Odds
		Brain.blocksNeeded = math.max(Shortage(List, 1), Brain.economyBlocks or 0)
	
		local Count: number = #List
		AddEconomy(List, Now)
		AddRetreat(List, Now)
		Estimate(List, Count + 1, Now)
		if Brain.epoch ~= Epoch or not entitylib.isAlive then
			return
		end
		local Healthy: boolean = Me.ratio >= math.min(math.max(Recover.Value, Health.Value + 10) / 100, 1)
		local Idle: number = Healthy and Brain.idleAt and math.min((Now - Brain.idleAt) * Tuning.IdleWeight, World.match.phase == "FINAL" and Tuning.FinalIdleLimit or Tuning.IdleLimit) or 0
		local Farm, Stand, Covered = nil, nil, false
		if not Brain.retreating then
			Farm, Stand, Covered = FarmSpot(Now)
		end
		local Hidden: Vector3? = if Farm then nil else Hideout(Now)
		table.insert(List, {kind = "WAIT", key = "wait", approach = if Farm then `farm:{Farm.id}` else nil, label = if Farm then `farming at {Farm.id}` elseif Hidden then "in cover" else "idle", position = Stand or Hidden, covered = Covered or Hidden ~= nil, value = -Idle, chance = 1, reason = Idle > 0 and `Nothing has positive expected value, idle for {math.floor(Now - Brain.idleAt)}s` or "Nothing has positive expected value"})
		for i: number = Count + 1, #List do
			Appraise(List[i], Now)
		end
		Brain.economyBlocks = Shortage(List, Count + 1)
		Choose(Rank(List), Now)
	end
	
	local function Think(Now: number)
		if Brain.thinking then
			return
		end
		local Token = {at = Now}
		Brain.thinking = Token
		Brain.nextThink = Now + Settings.TargetRate.Value
		task.spawn(function()
			local Success, Error = xpcall(Decide, debug.traceback, Now)
			if Brain.thinking == Token then
				Brain.thinking = false
			end
			if not Success then
				Brain.failure = tostring(Error)
				Fault("decision failed", tostring(Error))
			end
		end)
	end
	
	local function Breakout(Target: Vector3, Now: number)
		local Root: BasePart = entitylib.character.RootPart
		local Feet: Vector3 = Extra.Navigation.WorldToGrid(Root.Position - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0))
		local Flat: Vector3 = (Target - Root.Position) * Planar
		local Best, Score = nil, -math.huge
		for _, v: Vector3 in {Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)} do
			local Open: boolean = true
			for Y: number = 0, 1 do
				local Grid: Vector3 = Feet + v + Vector3.new(0, Y, 0)
				local Placed = Senses.Block(Grid)
				if Placed or Extra.Navigation.World and Extra.Navigation.World:Solid(Grid.X, Grid.Y, Grid.Z) then
					Open = false
				end
				if Placed then
					local Value: number = Flat.Magnitude > 0.1 and Flat.Unit:Dot(v) or 0
					if Value > Score then
						Best, Score = Grid, Value
					end
				end
			end
			if Open then
				return false
			end
		end
		if not Best then
			return false
		end
	
		Motion.breaking = {grid = Best, deadline = Now + 3}
		Brain.failure = "Boxed in, breaking toward the objective"
		return true
	end
	
	local function RouteFault(Goal, Reason: string, Now: number)
		Brain.failure = Reason
		local Plan = Agent:Current()
		if Plan and not Plan.Expired and Plan.TargetId == Goal.key and Plan.Cursor <= #Plan.Waypoints then
			Routing.softFaults = (Routing.softFaults or 0) + 1
			Routing.retryAt = Now + math.min(Routing.softFaults, 4) * Tuning.RouteRetry
			return
		end
		Goal.faults = (Goal.faults or 0) + 1
		Routing.retryAt = Now + math.min(Goal.faults, 4) * Tuning.RouteRetry
		if entitylib.isAlive and (Flight.Down(Goal, Now) or Breakout(Goal.position or World.self.position, Now)) then
			return
		end
		if Goal.faults >= Tuning.RouteFaults then
			if Goal.kind == "RETREAT" then
				MarkDirty(Reason)
			else
				Fail(Goal, Now, Reason)
			end
		end
	end
	
	local function Intercepted(Plan, From: Vector3)
		local Speed, Travelled, Previous = math.max(TravelSpeed(), 1), 0, From
		local Margin: number = math.min(NearestEnemy(From) - 2, Tuning.RetreatClearance)
		for _, v: any in Plan.Waypoints do
			Travelled += (v.Position - Previous).Magnitude
			Previous = v.Position
			local Elapsed: number = Travelled / Speed
			for _, Enemy: any in World.enemies do
				if Enemy.alive then
					local Offset: Vector3 = (From - LivePosition(Enemy)) * Planar
					local Closing: number = Offset.Magnitude > 0.1 and ((Enemy.velocity or Vector3.zero) * Planar):Dot(Offset.Unit) or 0
					local Pace: number = Closing > 4 and math.max(Closing, Tuning.PursuitSpeed) or ((Enemy.velocity or Vector3.zero) * Planar).Magnitude
					if (v.Position - LivePosition(Enemy)).Magnitude - Pace * Elapsed < Margin then
						return true
					end
				end
			end
		end
		return false
	end
	
	local function Skip(Plan, Position: Vector3)
		local Points = Plan.Waypoints
		while Plan.Cursor < #Points do
			local Here, Following = Points[Plan.Cursor], Points[Plan.Cursor + 1]
			local Along: Vector3 = (Following.Position - Here.Position) * Planar
			local Behind: Vector3 = (Here.Position - Position) * Planar
			if Here.Type ~= "Walk" or Here.Blocks or Following.Blocks or Following.AirTime or Along.Magnitude < 0.1 or Behind.Magnitude > Tuning.SkipRange or math.abs(Here.Position.Y - Position.Y) > 2 or Behind:Dot(Along) > 0 then
				break
			end
			Plan.Cursor += 1
		end
	end
	
	local function Receive(Goal, Plan, Result, Position: Vector3, Now: number)
		local Root = entitylib.isAlive and entitylib.character.RootPart
		if not Root then
			return
		end
		if not Plan then
			RouteFault(Goal, Result and Result.Reason or "Navigation is unavailable", Now)
			return
		end
	
		if Plan.Result.Partial and Plan.Kind ~= "Retreat" then
			local Ending: Vector3 = Plan.Waypoints[#Plan.Waypoints].Position
			local Gain: number = (Position - Root.Position).Magnitude - (Position - Ending).Magnitude
			if Gain < 12 or Goal.partial and (Goal.partial - Ending).Magnitude < 6 then
				local Spare: number = World.self.blocks - Reserve.Value
				if Spare < 24 then
					Routing.shortfalls[Goal.key] = {blocks = math.max(Spare + 8, Goal.estimate and Goal.estimate.blocks or 0), at = Now}
				end
				RouteFault(Goal, "Route cannot reach the objective with the blocks available", Now)
				return
			end
			Goal.partial = Ending
		end
	
		if Goal.kind == "RETREAT" and Intercepted(Plan, Root.Position) then
			Goal.flee = not Goal.flee
			RouteFault(Goal, "Retreat route can be cut off by a pursuer", Now)
			Routing.retryAt = Now
			return
		end
	
		local _, Carried = getWool()
		local Pending = Plan:Pending()
		if Pending > (Carried or 0) then
			Routing.shortfalls[Goal.key] = {blocks = Pending, at = Now}
			RouteFault(Goal, `Route needs {Pending} blocks, carrying {Carried or 0}`, Now)
			return
		end
	
		local Airborne: boolean = Motion.leg ~= nil and not Senses.Ground(Root.Position)
		local Current, Adopted = Agent:Adopt(Plan, {position = Root.Position, velocity = Motion.velocity, airborne = Airborne}, Now)
		if Adopted then
			if Airborne then
				Motion.commit = Motion.leg
			else
				Skip(Current, Root.Position)
			end
			Motion.leg = nil
			table.clear(PlacedMemo)
			Senses.Clear()
			ShowBlocks(Current)
			if Debug.Enabled and Plan.Result.Decisions and Agent:Throttle("decisions") then
				for _, v: any in Plan.Result.Decisions do
					warn(`[ElevateV4] AutoWin {v.Summary}`)
				end
			end
		end
		Routing.softFaults = 0
		Goal.route = Current:Profile(Root.Position)
		Routing.profiles[Goal.approach or Goal.key] = {at = Now, origin = Root.Position, profile = Goal.route}
		local Straight: number = (Position - Root.Position).Magnitude
		if Straight > Tuning.DetourSample and not Goal.route.Partial then
			Routing.detour = math.clamp(Routing.detour * 0.7 + Goal.route.Length / Straight * 0.3, Tuning.Detour, Tuning.DetourLimit)
		end
	end
	
	local function RequestRoute(Goal, Position: Vector3?, Threats: {Vector3}?, Now: number)
		CancelRoute()
		local Request = {Cancelled = false}
		local From: Vector3 = entitylib.character.RootPart.Position
		local Avoid = Hazards(Now, Goal.record)
		Routing.request, Routing.at, Routing.replace = Request, Now, nil
		task.spawn(function()
			local Began: number = os.clock()
			local Success, Plan, Result = pcall(Agent.Draft, Agent, From, Position, PlanOptions("autowin", Avoid, From), Threats, Goal.key, Request)
			if Routing.request ~= Request then
				return
			end
			Routing.request, Routing.took = nil, os.clock() - Began
			if Brain.goal ~= Goal then
				return
			end
			if not Success then
				Fault("route failed", tostring(Plan))
				RouteFault(Goal, tostring(Plan), os.clock())
				return
			end
			Receive(Goal, Plan, Result, Position or World.self.position, os.clock())
		end)
	end
	
	local function Dodge(Speed: number, Delta: number, Velocity: Vector3)
		local Root: BasePart = entitylib.character.RootPart
		local Projectile = Senses.Projectile(Root.Position, Velocity)
		local Side = Projectile and Vector3.new(-Projectile.velocity.Z, 0, Projectile.velocity.X)
		if not Side or Side.Magnitude < 0.1 then
			return false
		end
	
		local Direction, Floor
		for _, v: Vector3 in {Side.Unit, -Side.Unit} do
			local Hit: RaycastResult? = workspace:Raycast(Root.Position + v * Speed * Delta + Vector3.new(0, 3, 0), Vector3.new(0, -70, 0), Senses.Params)
			if Hit and Hit.Position.Y >= Root.Position.Y - entitylib.character.HipHeight - 4 and not workspace:Blockcast(CFrame.new(Root.Position), Vector3.new(Root.Size.X, entitylib.character.HipHeight + (Root.Size.Y / 2), Root.Size.X), v * (Speed * Delta + 1.5), Senses.Params) and (not Direction or not Senses.Projectile(Root.Position + v * Speed * Delta, v * Speed)) then
				Direction, Floor = v, Hit
			end
		end
	
		if not Direction then
			return false
		end
	
		local Position: Vector3 = Root.Position + Direction * Speed * Delta
		Position = Vector3.new(Position.X, Floor.Position.Y + entitylib.character.HipHeight, Position.Z)
		if not Clear(Position) then
			return false
		end
		Root.CFrame = Extra.Ease(Root, CFrame.new(Position) * Root.CFrame.Rotation)
		Root.AssemblyLinearVelocity = Vector3.zero
		return true
	end
	
	local function Hold(Now: number, DeltaTime: number)
		if Motion.leg and not Senses.Ground(entitylib.character.RootPart.Position) then
			Motion.commit = Motion.leg
		end
		Motion.leg, Motion.orbit = nil, nil
		if not Motion.commit then
			Dodge(TravelSpeed(), DeltaTime, Vector3.zero)
		end
	end
	
	local function Coast(Toward: Vector3?, Now: number, DeltaTime: number, Guard)
		local Root: BasePart = entitylib.character.RootPart
		local Flat: Vector3 = Toward and (Toward - Root.Position) * Planar or Vector3.zero
		if Flat.Magnitude < 1 or Motion.commit or not Senses.Ground(Root.Position) then
			Hold(Now, DeltaTime)
			return false
		end
	
		local Step: number = math.min(TravelSpeed() * DeltaTime, Flat.Magnitude)
		local Lowest: number = Root.Position.Y - entitylib.character.HipHeight - Tuning.CoastDrop
		local Heading: Vector3 = Flat.Unit
		local Side: number = Motion.coastSide or 1
		local Locked: boolean = Now < (Motion.coastUntil or 0)
		local Edge: boolean = false
		for _, Angle: number in Tuning.CoastAngles do
			if Locked and Angle < 0 or Edge and math.abs(Angle) > 45 then
				continue
			end
			local Theta: number = math.rad(Angle * Side)
			local Direction: Vector3 = Vector3.new(Heading.X * math.cos(Theta) - Heading.Z * math.sin(Theta), 0, Heading.X * math.sin(Theta) + Heading.Z * math.cos(Theta))
			local Position, Blocked = Stride(Root.Position, Direction, Step, Lowest)
			Edge = Edge or Angle == 0 and Blocked == "void"
			if Position and not (Guard and ThreatNear(Position, Tuning.CoastClearance, Now, Guard.record) > 0) then
				if Angle ~= 0 then
					Motion.coastSide, Motion.coastUntil = Side * math.sign(Angle), Now + Tuning.CoastLock
				end
				Motion.leg, Motion.orbit = nil, nil
				Root.CFrame = Extra.Ease(Root, CFrame.lookAlong(Position, Direction))
				Root.AssemblyLinearVelocity = Vector3.zero
				Motion.written, Motion.velocity, Motion.controlledAt = Root.Position, Direction * TravelSpeed(), Now
				return true
			end
		end
		Hold(Now, DeltaTime)
		return false
	end
	
	local function Glide(Across: Vector3, Final: Vector3?, Speed: number, Now: number)
		local Root: BasePart = entitylib.character.RootPart
		Motion.glide = {across = Across, final = Final, speed = math.max(Speed, 1), deadline = Now + (Across - Root.Position).Magnitude / math.max(Speed, 1) + 1}
		Motion.leg = nil
	end
	
	local function StepGlide(Now: number, DeltaTime: number)
		local Maneuver = Motion.glide
		local Root: BasePart = entitylib.character.RootPart
		local Offset: Vector3 = Maneuver.across - Root.Position
		if Offset.Magnitude < 1 or Now > Maneuver.deadline then
			local Final: Vector3? = Maneuver.final and ((Root.Position - Maneuver.across) * Planar).Magnitude < 2 and Touchdown(Maneuver.final, Root.Position.Y) or nil
			if Final then
				Root.CFrame = Extra.Ease(Root, CFrame.new(Final))
			end
			Root.AssemblyLinearVelocity = Vector3.zero
			Motion.glide, Motion.written = nil, Root.Position
			return
		end
		local Position: Vector3 = Root.Position + Offset.Unit * math.min(Maneuver.speed * DeltaTime, Offset.Magnitude)
		if not Clear(Position, Tuning.HoverWidth) then
			Motion.glide = nil
			return
		end
		Root.CFrame = Extra.Ease(Root, CFrame.new(Position))
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written, Motion.controlledAt = Root.Position, Now
	end
	
	local function Land(Now: number)
		if Now < Motion.nextLand then
			return false
		end
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local From: Vector3 = Root.Position
		local Best = Senses.Landing(Root, HipHeight, function(Top: Vector3)
			local Goal: Vector3 = Vector3.new(Top.X, Top.Y + HipHeight + 0.5, Top.Z)
			local Raised: Vector3 = Vector3.new(From.X, math.max(From.Y, Goal.Y), From.Z)
			return Clear(Raised, Tuning.HoverWidth) and Hop(From, Goal)
		end)
		if not Best then
			Motion.nextLand = Now + 0.25
			return false
		end
	
		local Goal: Vector3 = Vector3.new(Best.X, Best.Y + HipHeight + 0.5, Best.Z)
		local Height: number = math.max(Root.Position.Y, Goal.Y)
		Root.CFrame = Extra.Ease(Root, CFrame.new(Root.Position.X, Height, Root.Position.Z))
		Root.AssemblyLinearVelocity = Vector3.zero
		Glide(Vector3.new(Goal.X, Height, Goal.Z), Goal, TravelSpeed(), Now)
		Agent:Invalidate("Recovered onto nearby ground")
		return true
	end
	
	local function Perch(Now: number)
		if Now < Motion.nextClimb then
			return nil
		end
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local From: Vector3 = Root.Position
		local Best = Senses.Perch(Root, HipHeight, entitylib.AllPosition({
			Range = 60,
			Part = "RootPart",
			Players = true
		}), function(Top: Vector3)
			return Hop(From, Vector3.new(Top.X, Top.Y + HipHeight + 0.5, Top.Z))
		end)
		if not Best then
			Motion.nextClimb = Now + 0.5
			return nil
		end
	
		local Goal: Vector3 = Vector3.new(Best.X, Best.Y + HipHeight + 0.5, Best.Z)
		local Climb: number = Goal.Y - Root.Position.Y
		Root.CFrame = Extra.Ease(Root, CFrame.new(Root.Position.X, Goal.Y, Root.Position.Z))
		Root.AssemblyLinearVelocity = Vector3.zero
		Glide(Goal, nil, getSpeed(), Now)
		Agent:Invalidate("Climbed away from a fight")
		Report(`climbing {math.floor(Climb)} studs to break contact`)
		return Goal
	end
	
	local function Rise(Now: number)
		Motion.nextLand = 0
		if Land(Now) then
			return true
		end
		Motion.nextClimb = 0
		return Perch(Now) ~= nil
	end
	
	function Leap.Kit()
		local Module = vape.Modules and vape.Modules.LongJump
		return Module and not Module.Enabled and Module.Launch or nil
	end
	
	function Leap.Stop()
		local State = Motion and Motion.leap
		if not State then
			return
		end
		Motion.leap, Motion.nextLeap = nil, os.clock() + Tuning.LeapInterval
		for _, v: RBXScriptConnection in State.connections do
			v:Disconnect()
		end
	end
	
	function Leap.Range(Kit, Name: string)
		local Speed, Duration = Kit.Scaled(Name)
		if not Speed then
			return Tuning.RecoilRange
		end
		return Speed * math.min(Duration - Kit.Coast, FlyTime.Value) * Tuning.LeapMargin
	end
	
	function Leap.Launcher(Kit)
		local Best, Range = nil, 0
		for Name: string, Method: (...any) -> ...any in Kit.Methods do
			local Item = getItem(Name, nil, true)
			local Recoil: boolean = Kit.Scaled(Name) == nil
			if (Item or store.equippedKit == Name) and (not Recoil or World.self.health >= Tuning.LeapHealth) and Kit.Ready(Name, Item) then
				local Reach: number = Leap.Range(Kit, Name)
				if Reach > Range then
					Best, Range = {name = Name, item = Item, method = Method, recoil = Recoil}, Reach
				end
			end
		end
		return Best, Range
	end
	
	function Leap.Sweep(From: Vector3, To: Vector3)
		local Bottom: number = Tuning.KneeHeight - entitylib.character.HipHeight
		local Size: Vector3 = Vector3.new(Tuning.HoverWidth, Tuning.HeadHeight - Bottom, Tuning.HoverWidth)
		local Lift: Vector3 = Vector3.new(0, (Bottom + Tuning.HeadHeight) / 2, 0)
		return workspace:Blockcast(CFrame.new(From + Lift), Size, To - From, Senses.Params) == nil
	end
	
	function Leap.Spot(Plan, Range: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Checked: number = 0
		for i: number = #Plan.Waypoints, Plan.Cursor, -1 do
			local Waypoint = Plan.Waypoints[i]
			local Distance: number = ((Waypoint.Center - Root.Position) * Planar).Magnitude
			if Distance >= Tuning.LeapMinimum and Distance <= Range and not Waypoint.Blocks and Waypoint.Type ~= "Wait" then
				Checked += 1
				if Checked > Tuning.LeapChecks then
					return nil
				end
	
				local Floor: RaycastResult? = workspace:Raycast(Waypoint.Center + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), Senses.Params)
				if Floor then
					local Stand: Vector3 = Vector3.new(Waypoint.Center.X, Floor.Position.Y + HipHeight, Waypoint.Center.Z)
					local Cruise: number = math.max(Root.Position.Y, Stand.Y) + Tuning.LeapLift
					local Raised: Vector3 = Vector3.new(Root.Position.X, Cruise, Root.Position.Z)
					local Over: Vector3 = Vector3.new(Stand.X, Cruise, Stand.Z)
					local Landing: Vector3? = if Cruise - Stand.Y <= Tuning.SafeDrop then Touchdown(Stand, Cruise) else nil
					if Landing and Passage(Root.Position, Raised) and Clear(Over, Tuning.HoverWidth) and Leap.Sweep(Raised, Over) then
						return i, Landing, Cruise
					end
				end
			end
		end
		return nil
	end
	
	function Leap.Propel(State, Speed: number, Duration: number)
		local Kit = Leap.Kit()
		if Motion.leap ~= State or State.phase ~= "arming" or not Kit or not entitylib.isAlive then
			return
		end
		local Root: BasePart = entitylib.character.RootPart
		local Point: Vector3 = Vector3.new(Root.Position.X, State.cruise, Root.Position.Z)
		local Over: Vector3 = Vector3.new(State.landing.X, State.cruise, State.landing.Z)
		local Window: number = math.min(Duration - Kit.Coast, FlyTime.Value)
		if Speed * Window < (Over - Point).Magnitude or not Passage(Root.Position, Point) then
			Leap.Stop()
			Report(`long jump boost of {math.floor(Speed)} studs/s cannot reach the landing, walking instead`)
			return
		end
		State.phase, State.speed, State.point, State.over, State.flightEnd = "flying", Speed, Point, Over, os.clock() + Window
	end
	
	function Leap.Recoil(DamageTable)
		local State, Kit = Motion.leap, Leap.Kit()
		if not State or not State.recoil or not Kit then
			return false
		end
		local Speed, Duration = Kit.Knockback(DamageTable)
		if not Speed then
			return false
		end
		Leap.Propel(State, Speed, Duration)
		return true
	end
	
	function Leap.Try(Goal, Plan, Now: number)
		if not LongJump.Enabled or Motion.leap or Now < (Motion.nextLeap or 0) then
			return false
		end
		Motion.nextLeap = Now + Tuning.LeapInterval
		local Kit = Leap.Kit()
		local Root: BasePart = entitylib.character.RootPart
		if not Kit or not Senses.Ground(Root.Position) then
			return false
		end
		local Choice, Range = Leap.Launcher(Kit)
		if not Choice then
			return false
		end
		local Index, Landing, Cruise = Leap.Spot(Plan, Range)
		if not Index then
			return false
		end
	
		local Heading: Vector3 = ((Landing - Root.Position) * Planar).Unit
		local State = {
			goal = Goal,
			name = Choice.name,
			recoil = Choice.recoil,
			phase = "arming",
			heading = Heading,
			anchor = Root.Position,
			landing = Landing,
			cruise = Cruise,
			plan = Plan,
			index = Index,
			deadline = Now + (Choice.recoil and Tuning.LeapFuse or Tuning.LeapArm),
			connections = {}
		}
		Motion.leg, Motion.orbit, Motion.leap = nil, nil, State
		Root.CFrame = Extra.Ease(Root, CFrame.lookAlong(Root.Position, Heading))
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written, Motion.controlledAt = Root.Position, Now
	
		task.spawn(Choice.method, Choice.item, Root.Position, Heading, {
			Active = function(): boolean
				return Motion.leap == State
			end,
			Propel = function(_, Speed: number, Duration: number)
				Leap.Propel(State, Speed, Duration)
			end,
			Anchor = function(Position: Vector3)
				State.anchor = Position
			end,
			Clean = function(Connection: RBXScriptConnection)
				table.insert(State.connections, Connection)
			end
		})
		Report(`long jumping {math.floor(((Landing - Root.Position) * Planar).Magnitude)} studs with {Choice.name}`)
		return true
	end
	
	function Leap.Step(Now: number, DeltaTime: number)
		local State = Motion.leap
		local Root: BasePart = entitylib.character.RootPart
		if State.phase == "arming" then
			if Now > State.deadline or Brain.goal ~= State.goal then
				Leap.Stop()
				Report(`long jump with {State.name} did not launch`)
				return
			end
			Root.CFrame = Extra.Ease(Root, CFrame.lookAlong(State.anchor, State.heading))
			Root.AssemblyLinearVelocity = Vector3.zero
			Motion.written, Motion.controlledAt = Root.Position, Now
			return
		end
	
		local Offset: Vector3 = State.over - State.point
		local Next: Vector3 = if Offset.Magnitude > State.speed * DeltaTime then State.point + Offset.Unit * State.speed * DeltaTime else State.over
		local Snapped: boolean = Motion.written ~= nil and (Root.Position - Motion.written).Magnitude > Tuning.LeapSnap
		if Snapped or Now > State.flightEnd + Tuning.LeapGrace or not Clear(Next, Tuning.HoverWidth) then
			Leap.Stop()
			Agent:Invalidate(if Snapped then "Position corrected by the server during a long jump" else "Long jump cut short")
			Motion.nextLand = 0
			Land(Now)
			return
		end
		State.point = Next
		Root.CFrame = Extra.Ease(Root, CFrame.lookAlong(Next, State.heading))
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written, Motion.controlledAt = Root.Position, Now
		if Next ~= State.over then
			return
		end
	
		Leap.Stop()
		local Landing: Vector3? = Touchdown(State.landing, State.cruise)
		if not Landing then
			Agent:Invalidate("Long jump landing is blocked")
			Motion.nextLand = 0
			Land(Now)
			return
		end
		Root.CFrame = Extra.Ease(Root, CFrame.lookAlong(Landing, State.heading))
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written = Root.Position
		if Agent:IsCurrent(State.plan) then
			State.plan.Cursor = State.index + 1
		end
		Report(`long jump with {State.name} landed`)
		Build.Landed(Now)
	end
	
	function Flight.Stop()
		local State = Motion and Motion.flight
		if not State then
			return
		end
		Motion.flight, Motion.nextFlight = nil, os.clock() + Tuning.FlightInterval
		if entitylib.isAlive then
			local Root: BasePart = entitylib.character.RootPart
			Root.AssemblyLinearVelocity = Vector3.new(0, math.max(Root.AssemblyLinearVelocity.Y, -Tuning.FlightSettle), 0)
		end
	end
	
	function Flight.Claim(Active: boolean)
		if Active and not vape.MovementOwner then
			vape.MovementOwner = "AutoWin"
		elseif not Active and vape.MovementOwner == "AutoWin" then
			vape.MovementOwner = nil
		end
	end
	
	function Flight.Floor(Point: Vector3, Top: number, Depth: number)
		return workspace:Raycast(Vector3.new(Point.X, Top, Point.Z), Vector3.new(0, -Depth, 0), Senses.Params)
	end
	
	function Flight.Inside(Position: Vector3)
		local Walls: number = 0
		for i: number = 0, 7 do
			local Theta: number = i * math.pi / 4
			if workspace:Raycast(Position, Vector3.new(math.cos(Theta), 0, math.sin(Theta)) * Tuning.InsideRange, Senses.Params) then
				Walls += 1
			end
		end
		return Walls >= Tuning.InsideWalls
	end
	
	function Flight.Survey(From: Vector3, To: Vector3, Sample: number)
		local Flat: Vector3 = (To - From) * Planar
		local Top: number = math.max(From.Y, To.Y) + Tuning.FlightScan
		local Depth: number = Top - math.min(From.Y, To.Y) + Tuning.FlightScan
		local Highest, Span, Longest = -math.huge, 0, 0
		local Tops: {number | boolean} = {}
		for Distance: number = 0, Flat.Magnitude, Sample do
			local Hit: RaycastResult? = Flight.Floor(From + Flat.Unit * Distance, Top, Depth)
			table.insert(Tops, if Hit then Hit.Position.Y else false)
			if Hit then
				Highest, Span = math.max(Highest, Hit.Position.Y), 0
			else
				Span += Sample
				Longest = math.max(Longest, Span)
			end
		end
		return Tops, Highest, Longest, Flight.Floor(To, Top, Depth)
	end
	
	function Flight.Gap(Tops: {number | boolean}, Sample: number, Clearance: number?)
		local Window: number = math.floor(Tuning.FlightLookahead / Sample)
		local Lift: number = Clearance or Tuning.FlightClearance
		local Level, Peak = nil, -math.huge
		local Run, Longest, Worst, Last = 0, 0, 0, 1
		for i: number = 1, #Tops do
			local Ahead: number = -math.huge
			for j: number = i, math.min(i + Window, #Tops) do
				local Other = Tops[j]
				if Other then
					Ahead = math.max(Ahead, Other)
				end
			end
			if Ahead > -math.huge then
				Level = Ahead
			end
			Peak = math.max(Peak, Level or -math.huge)
			local Top = Tops[i]
			if i == 1 or Top and Peak + Lift - Top <= Tuning.SafeDrop then
				Run, Worst, Last, Peak = 0, Longest, i, Level or -math.huge
			else
				Run += Sample
				Longest = math.max(Longest, Run)
			end
		end
		return Worst, Last
	end
	
	function Flight.Span()
		return (Tuning.FlightAir - Tuning.FlightRest) * math.max(TravelSpeed(), 1)
	end
	
	function Flight.Viable(Candidate, Now: number)
		local From: Vector3 = World.self.position
		local Cached = Routing.surveys[Candidate.key]
		if Cached and Now - Cached.at < Tuning.SurveyLifetime and (Cached.from - From).Magnitude < Tuning.SurveyShift and (Cached.to - Candidate.position).Magnitude < Tuning.SurveyShift then
			return Cached.viable
		end
		local Tops, _, _, Ground = Flight.Survey(From, Candidate.position, Tuning.SurveySample)
		local Viable: boolean = Ground ~= nil and Ground.Position.Y + entitylib.character.HipHeight - Candidate.position.Y <= Tuning.SafeDrop + Tuning.PerchMargin and (Flight.Gap(Tops, Tuning.SurveySample)) <= Flight.Span()
		Routing.surveys[Candidate.key] = {at = Now, from = From, to = Candidate.position, viable = Viable}
		return Viable
	end
	
	function Flight.Grounded(Goal, Now: number)
		local State = {at = Now, distance = ((Goal.position - entitylib.character.RootPart.Position) * Planar).Magnitude}
		Routing.flightless[Goal.key] = State
		if Goal.approach then
			Routing.flightless[Goal.approach] = State
		end
	end
	
	function Flight.Barred(Candidate, Now: number)
		for _, Key: string? in {Candidate.key, Candidate.approach} do
			local State = Key and Routing.flightless[Key]
			if State and Now - State.at <= Tuning.FlightMemory and State.distance - ((Candidate.position - entitylib.character.RootPart.Position) * Planar).Magnitude < Tuning.FlightMinimum / 2 then
				return true
			end
		end
		return false
	end
	
	function Flight.Line(From: Vector3, To: Vector3, Clearance: number?, Limit: number?)
		local HipHeight: number = entitylib.character.HipHeight
		local Flat: Vector3 = (To - From) * Planar
		if Flat.Magnitude < 1 then
			return nil
		end
		local Tops, Highest, Longest, Ground = Flight.Survey(From, To, Tuning.FlightSample)
		local Gap, Last = Flight.Gap(Tops, Tuning.FlightSample, Clearance)
		if not Ground or Ground.Position.Y + HipHeight - To.Y > Tuning.SafeDrop + Tuning.PerchMargin or Gap > (Limit or Flight.Span()) then
			return nil
		end
		local Floor: number = Ground.Position.Y
		if Last < #Tops and not Limit then
			local Length: number = (Last - 1) * Tuning.FlightSample
			local Perch = Tops[Last]
			if Length < Tuning.FlightMinimum / 2 or not Perch or Perch - Floor > Tuning.SafeDrop + Tuning.PerchMargin then
				return nil
			end
			To, Floor, Highest = From + Flat.Unit * Length, Perch, -math.huge
			for i: number = #Tops, Last + 1, -1 do
				table.remove(Tops, i)
			end
			for _, Top in Tops do
				if Top then
					Highest = math.max(Highest, Top)
				end
			end
		end
	
		local Stand: Vector3 = Vector3.new(To.X, Floor + HipHeight, To.Z)
		local Cruise: number = math.max(Highest + HipHeight + (Clearance or Tuning.FlightClearance), From.Y, Stand.Y)
		for _ = 0, Tuning.FlightRaises do
			local Raised: Vector3 = Vector3.new(From.X, Cruise, From.Z)
			local Over: Vector3 = Vector3.new(Stand.X, Cruise, Stand.Z)
			local Landing: Vector3? = Touchdown(Stand, Cruise)
			if Landing and Passage(From, Raised) and Leap.Sweep(Raised, Over) and Passage(Over, Landing) then
				return {cruise = Cruise, landing = Landing, span = Longest, tops = Tops, origin = From, heading = Flat.Unit}
			end
			Cruise += Tuning.FlightRaise
		end
		return nil
	end
	
	function Flight.Adopt(State, Line)
		State.cruise, State.landing, State.tops, State.origin, State.heading = Line.cruise, Line.landing, Line.tops, Line.origin, Line.heading
		return State
	end
	
	function Flight.Level(State, Position: Vector3)
		local Along: number = ((Position - State.origin) * Planar):Dot(State.heading)
		local First: number = math.clamp(math.floor(Along / Tuning.FlightSample) + 1, 1, #State.tops)
		local Last: number = math.clamp(math.floor((Along + Tuning.FlightLookahead) / Tuning.FlightSample) + 1, 1, #State.tops)
		local Highest: number? = nil
		for i: number = First, Last do
			local Top = State.tops[i]
			if Top then
				Highest = math.max(Highest or -math.huge, Top)
			end
		end
		if Highest then
			State.level = Highest + entitylib.character.HipHeight + (State.clearance or Tuning.FlightClearance)
		end
		return State.level
	end
	
	function Flight.Exposure(State, Position: Vector3)
		local Tops = State.tops
		if #Tops == 0 then
			return 0
		end
		local Along: number = ((Position - State.origin) * Planar):Dot(State.heading)
		local Window: number = math.floor(Tuning.FlightLookahead / Tuning.FlightSample)
		local Lift: number = State.clearance or Tuning.FlightClearance
		local Peak: number = State.apex - entitylib.character.HipHeight - Lift
		local Run: number = 0
		for i: number = math.max(math.floor(Along / Tuning.FlightSample) + 2, 1), #Tops do
			local Top = Tops[i]
			local Highest: number = Peak
			for j: number = i, math.min(i + Window, #Tops) do
				local Other = Tops[j]
				if Other then
					Highest = math.max(Highest, Other)
				end
			end
			if Top and Highest + Lift - Top <= Tuning.SafeDrop then
				break
			end
			Run += Tuning.FlightSample
		end
		return Run
	end
	
	function Flight.Launch(Goal, Line, Now: number, Extra)
		local Root: BasePart = entitylib.character.RootPart
		local Distance: number = ((Line.landing - Root.Position) * Planar).Magnitude
		Motion.leg, Motion.commit, Motion.orbit, Motion.glide = nil, nil, nil, nil
		local State = Flight.Adopt({
			goal = Goal,
			target = Line.landing,
			phase = "cruise",
			grounded = Now,
			apex = Root.Position.Y,
			last = Root.Position,
			lineAt = Now,
			level = Root.Position.Y,
			label = Goal and Goal.label or "safe ground",
			deadline = Now + Distance / math.max(TravelSpeed(), 1) * 1.5 + Tuning.FlightSlack
		}, Line)
		for Key: string, v: any in Extra or {} do
			State[Key] = v
		end
		Motion.flight, Motion.controlledAt = State, Now
		return State
	end
	
	function Flight.Try(Goal, Position: Vector3, Now: number)
		if not SkyTravel.Enabled or Motion.flight or Motion.leap or Now < (Motion.nextFlight or 0) or Flight.Barred(Goal, Now) then
			return false
		end
		local Root: BasePart = entitylib.character.RootPart
		if not Senses.Ground(Root.Position) then
			return false
		end
		local Distance: number = ((Position - Root.Position) * Planar).Magnitude
		if Distance < Tuning.FlightMinimum then
			return false
		end
		Motion.nextFlight = Now + Tuning.FlightInterval
		if Flight.Inside(Root.Position) then
			return false
		end
		local Line = Flight.Line(Root.Position, Position)
		if not Line then
			Flight.Grounded(Goal, Now)
			return false
		end
	
		Routing.flightless[Goal.key] = nil
		if Goal.approach then
			Routing.flightless[Goal.approach] = nil
		end
		CancelRoute()
		Flight.Launch(Goal, Line, Now, {target = Position, phase = "ground", height = Root.Position.Y, resume = Now + Tuning.FlightRest})
		Report(`flying {math.floor(Distance)} studs to {Goal.label}, cruising {math.floor(Line.cruise - Root.Position.Y)} studs up`)
		return true
	end
	
	function Flight.Ground(Origin: Vector3, Toward: Vector3?, Below: number?, Range: number, Rise: number)
		local HipHeight: number = entitylib.character.HipHeight
		for Radius: number = Tuning.GroundStep, Range, Tuning.GroundStep do
			local Best, Score = nil, math.huge
			local Count: number = math.max(math.floor(2 * math.pi * Radius / Tuning.GroundStep), 8)
			for i: number = 0, Count - 1 do
				local Theta: number = 2 * math.pi * i / Count
				local Point: Vector3 = Origin + Vector3.new(math.cos(Theta), 0, math.sin(Theta)) * Radius
				local Floor: RaycastResult? = Flight.Floor(Point, Origin.Y + Rise, Rise + Tuning.SkyDrop + Tuning.FlightScan)
				if Floor and Floor.Normal.Y > 0.65 and (not Below or Floor.Position.Y <= Below) then
					local Stand: Vector3 = Vector3.new(Point.X, Floor.Position.Y + HipHeight, Point.Z)
					local Distance: number = if Toward then ((Toward - Stand) * Planar).Magnitude else 0
					if Distance < Score and Clear(Stand) and not Senses.Surface(Stand).nearVoid then
						Best, Score = Stand, Distance
					end
				end
			end
			if Best then
				return Best
			end
		end
		return nil
	end
	
	function Flight.Down(Goal, Now: number)
		if Motion.flight or Motion.leap or Now < (Motion.nextDescent or 0) then
			return false
		end
		Motion.nextDescent = Now + Tuning.RescueInterval
		local Root: BasePart = entitylib.character.RootPart
		local Feet: number = Root.Position.Y - entitylib.character.HipHeight
		if not Senses.Ground(Root.Position) or not Goal.position or Goal.position.Y >= Feet then
			return false
		end
		local Stand: Vector3? = Flight.Ground(Root.Position, Goal.position, Feet - Tuning.SafeDrop, Tuning.DescendRange, Tuning.PassageStep)
		local Line = Stand and Flight.Line(Root.Position, Stand, Tuning.DescendClearance, Tuning.FlightVoidSpan)
		if not Line then
			return false
		end
	
		CancelRoute()
		Flight.Launch(Goal, Line, Now, {fixed = true, clearance = Tuning.DescendClearance})
		Report(`no route down, flying {math.floor(Root.Position.Y - Line.landing.Y)} studs down toward {Goal.label}`)
		return true
	end
	
	function Flight.Rescue(Now: number)
		if Motion.flight or Now < (Motion.nextRescue or 0) then
			return false
		end
		Motion.nextRescue = Now + Tuning.RescueInterval
		local Root: BasePart = entitylib.character.RootPart
		if workspace:Raycast(Root.Position, Vector3.new(0, -Tuning.SkyDrop, 0), Senses.Params) then
			return false
		end
		local Safe: Vector3? = World.self.safe
		local Stand: Vector3? = if Safe and ((Safe - Root.Position) * Planar).Magnitude <= Tuning.FlightVoidSpan then Safe else Flight.Ground(Root.Position, nil, nil, Tuning.FlightVoidSpan, Tuning.EscapeHeight)
		local Line = Stand and Flight.Line(Root.Position, Stand, Tuning.DescendClearance, Tuning.FlightVoidSpan)
		if not Line then
			return false
		end
	
		CancelRoute()
		Flight.Launch(Brain.goal, Line, Now, {fixed = true, rescue = true, clearance = Tuning.DescendClearance, label = "safe ground"})
		Agent:Invalidate("Flying back to safe ground")
		Report(`stranded over the void, flying {math.floor(((Line.landing - Root.Position) * Planar).Magnitude)} studs back to safe ground`)
		return true
	end
	
	function Flight.Abort(Now: number, Reason: string)
		Flight.Stop()
		Agent:Invalidate(Reason)
		Report(`flight stopped: {Reason}`)
		Motion.nextLand = 0
		Land(Now)
	end
	
	function Flight.Touch(State, Now: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Floor: RaycastResult? = workspace:Raycast(Root.Position, Vector3.new(0, -(Tuning.SafeDrop + HipHeight), 0), Senses.Params)
		local Stand: Vector3? = Floor and Touchdown(Vector3.new(Root.Position.X, Floor.Position.Y + HipHeight, Root.Position.Z), Root.Position.Y)
		if not Stand or math.max(Root.Position.Y, State.apex or Root.Position.Y) - Stand.Y > Tuning.SafeDrop then
			return false
		end
		State.phase, State.height, State.resume = "touch", Root.Position.Y, Now + Tuning.FlightTouch
		Root.CFrame = Extra.Ease(Root, CFrame.new(Stand) * Root.CFrame.Rotation)
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written = Root.Position
		return true
	end
	
	function Flight.Landed(State, Now: number)
		local Root: BasePart = entitylib.character.RootPart
		if State.goal and ((State.target - State.landing) * Planar).Magnitude > Tuning.FlightArrive then
			Flight.Grounded(State.goal, Now)
		end
		Flight.Stop()
		Root.AssemblyLinearVelocity = Vector3.zero
		Agent:Invalidate("Landed after flying")
		Report(`flight landed at {State.label}`)
		Build.Landed(Now)
	end
	
	function Flight.Step(Now: number, DeltaTime: number)
		local State = Motion.flight
		local Root: BasePart = entitylib.character.RootPart
		local Position: Vector3 = Root.Position
		Motion.controlledAt = Now
		if State.phase == "touch" or State.phase == "ground" then
			if State.phase == "ground" and not Senses.Ground(Position) then
				Flight.Abort(Now, "Lost support before takeoff")
				return
			end
			Root.AssemblyLinearVelocity = Vector3.zero
			if Now < State.resume then
				return
			end
			local Back: Vector3 = Vector3.new(Position.X, State.height, Position.Z)
			if Passage(Position, Back) then
				Root.CFrame = Extra.Ease(Root, CFrame.new(Back) * Root.CFrame.Rotation)
			end
			State.phase, State.grounded, State.last, State.apex = "cruise", Now, Root.Position, Root.Position.Y
			return
		end
	
		State.apex = math.max(State.apex or Position.Y, Position.Y)
		if ((Position - State.last) * Planar).Magnitude > TravelSpeed() * DeltaTime + Tuning.FlightSnap then
			Flight.Abort(Now, "Position corrected by the server during a flight")
			return
		elseif Now > State.deadline then
			Flight.Abort(Now, "Flight took too long")
			return
		elseif not State.rescue and Now - State.grounded > Tuning.FlightAir and ((State.landing - Position) * Planar).Magnitude > Tuning.FlightArrive and not Senses.Ground(Position) then
			Flight.Abort(Now, "Flight ran out of air time without a safe touchdown")
			return
		end
	
		if not State.fixed then
			local Goal = Brain.goal
			local Target: Vector3? = Goal and Goal.position
			if not Target then
				Flight.Abort(Now, "Flight lost its objective")
				return
			end
			if Goal.record and ((Target - Position) * Planar).Magnitude <= Reach() then
				Flight.Stop()
				return
			end
			if Goal ~= State.goal or (Target - State.target).Magnitude > Tuning.FlightDrift and Now - State.lineAt >= Tuning.FlightRetarget then
				State.goal, State.lineAt, State.label = Goal, Now, Goal.label
				local Line = Flight.Line(Position, Target)
				if Line then
					State.target = Target
					Flight.Adopt(State, Line)
					State.deadline = math.max(State.deadline, Now + ((Target - Position) * Planar).Magnitude / math.max(TravelSpeed(), 1) * 1.5 + Tuning.FlightSlack)
				elseif (Target - State.target).Magnitude > Tuning.FlightMinimum then
					Flight.Abort(Now, "Flight objective moved out of reach")
					return
				end
			end
		end
	
		local Landing: Vector3 = State.landing
		local Flat: Vector3 = (Landing - Position) * Planar
		local Over: boolean = Flat.Magnitude <= Tuning.FlightArrive
		if Senses.Ground(Position) then
			State.grounded = Now
			if Over and math.abs(Position.Y - Landing.Y) <= 3 then
				Flight.Landed(State, Now)
				return
			end
		end
		local Speed: number = TravelSpeed()
		local Ahead: Vector3 = Position + State.heading * (Tuning.FlightSample + Speed * DeltaTime)
		local Aloft: number = Now - State.grounded
		if not Over and Aloft > Tuning.FlightRest and (Aloft > Tuning.FlightHold or Aloft + Flight.Exposure(State, Ahead) / math.max(Speed, 1) > Tuning.FlightAir - Tuning.FlightRest) and Flight.Touch(State, Now) then
			return
		end
	
		local Horizontal: Vector3 = if Over then Flat * math.min(Tuning.FlightSpring, 1 / math.max(DeltaTime, 0.001)) else Flat.Unit * Speed
		local Vertical: number = math.clamp(((if Over then Landing.Y else Flight.Level(State, Position)) - Position.Y) * Tuning.FlightSpring, -Tuning.FlightDescent, Tuning.FlightLaunch)
		if Over and Position.Y - Landing.Y < Tuning.FlightClearance then
			Vertical = math.max(Vertical, -Tuning.FlightSettle)
		end
		if State.blocked and (Position - State.blockedPosition).Magnitude >= Tuning.StuckDistance then
			State.blocked, State.blockedPosition = nil, nil
		end
		if not Clear(Position + (Horizontal + Vector3.new(0, Vertical, 0)) * DeltaTime, Tuning.HoverWidth) then
			Horizontal, Vertical = Vector3.zero, if Over then 0 else math.max(Vertical, Tuning.FlightSettle)
			local Rising: boolean = Vertical > 0 and Position.Y < State.cruise + Tuning.FlightRaise and Clear(Position + Vector3.new(0, Vertical * DeltaTime, 0), Tuning.HoverWidth)
			if not Rising then
				Vertical = 0
			end
			State.blocked, State.blockedPosition = State.blocked or Now, State.blockedPosition or Position
		end
		if State.blocked and Now - State.blocked > 1 then
			if State.goal then
				Flight.Grounded(State.goal, Now)
			end
			Flight.Abort(Now, "Flight path is blocked")
			return
		end
		if Horizontal.Magnitude > 0.01 then
			Root.CFrame += Horizontal * DeltaTime
		end
		Root.AssemblyLinearVelocity = Vector3.new(0, Vertical, 0)
		State.last, Motion.velocity = Root.Position, Horizontal
	end
	
	local function Pillar(Now: number, Levels: number, Reason: string?)
		local _, Amount = getWool()
		if Motion.pillar or not Amount or Amount < 2 then
			return false
		end
		local Root: BasePart = entitylib.character.RootPart
		if not Build.Allowed(Extra.Navigation.WorldToGrid(Root.Position - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0))) then
			return false
		end
		local Room: number = math.min(math.floor(Headroom(Root.Position, Levels * 3) / 3), Levels, Amount)
		if Room < 2 then
			return false
		end
	
		Motion.pillar = {remaining = Room, deadline = Now + Room + 2}
		Motion.leg, Motion.orbit, Motion.raisedAt = nil, nil, Now
		Agent:Invalidate("Pillaring up")
		Report(Reason or `pillaring {Room} blocks up to break contact`)
		return true
	end
	
	local function StepPillar(Now: number)
		local State = Motion.pillar
		local Root: BasePart = entitylib.character.RootPart
		if State.grid then
			if Senses.Block(State.grid) then
				State.grid = nil
			elseif Now - State.placed > Tuning.PillarConfirm then
				Motion.pillar = nil
				Brain.failure = "Pillar block was not confirmed"
				return
			end
		end
		if State.hold then
			Root.CFrame = Extra.Ease(Root, CFrame.new(State.hold) * Root.CFrame.Rotation)
			Root.AssemblyLinearVelocity = Vector3.zero
			Motion.written, Motion.controlledAt = Root.Position, Now
		end
		if State.grid then
			return
		end
		if State.remaining <= 0 or Now > State.deadline then
			Motion.pillar = nil
			return
		end
	
		local Wool = getWool()
		if not Wool then
			Motion.pillar = nil
			return
		end
		if workspace:GetServerTimeNow() < Motion.nextPlace then
			return
		end
		local Feet: Vector3 = Extra.Navigation.WorldToGrid(Root.Position - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0))
		if not Build.Allowed(Feet) then
			Motion.pillar = nil
			Brain.failure = "Pillar placement is not allowed here"
			return
		end
		if not Passage(Root.Position, Root.Position + Vector3.new(0, 3, 0)) then
			Motion.pillar = nil
			Brain.failure = "Pillar blocked above"
			return
		end
		State.hold = Root.Position + Vector3.new(0, 3, 0)
		Root.CFrame = Extra.Ease(Root, CFrame.new(State.hold) * Root.CFrame.Rotation)
		Root.AssemblyLinearVelocity = Vector3.zero
		State.grid, State.placed, State.remaining = Feet, Now, State.remaining - 1
		Motion.nextPlace = workspace:GetServerTimeNow() + 1 / (bedwars.SharedConstants.BLOCK_PLACE_CPS or 12)
		Motion.written, Motion.controlledAt = Root.Position, Now
		task.spawn(bedwars.placeBlock, Feet * 3, Wool, false)
	end
	
	local function Sniped(Now: number)
		for _, v: any in World.enemies do
			if v.alive and Now - (v.shotAt or -math.huge) < Tuning.SnipeMemory then
				return true
			end
		end
		return false
	end
	
	local function Aimed(Event)
		local Shooter: Player? = Event.shooter and playersService:GetPlayerFromCharacter(Event.shooter)
		local Record = Shooter and World.enemies[tostring(Shooter.UserId)]
		if not Record or not entitylib.isAlive or typeof(Event.origin) ~= "Vector3" or typeof(Event.launchVelocity) ~= "Vector3" then
			return
		end
		local Offset: Vector3 = (entitylib.character.RootPart.Position - Event.origin) * Planar
		local Heading: Vector3 = Event.launchVelocity * Planar
		if Offset.Magnitude > Tuning.SnipeRange and Heading.Magnitude > 1 and Heading.Unit:Dot(Offset.Unit) >= Tuning.AimCone then
			Record.aimedAt = os.clock()
		end
	end
	
	local function Skyward(Now: number)
		if World.self.health < Tuning.SkyHealth or Sniped(Now) or Now < (Motion.nextSky or 0) then
			return false
		end
		local Root: BasePart = entitylib.character.RootPart
		local Height: number = Headroom(Root.Position, Tuning.SkyHeight)
		if Height < Tuning.SkyMinimum then
			Motion.nextSky = Now + Tuning.SkyRetry
			return false
		end
		local Hover: Vector3 = Root.Position + Vector3.new(0, Height, 0)
		Motion.leg, Motion.orbit, Motion.commit = nil, nil, nil
		Motion.sky = {hover = Hover, lift = Height, deadline = Now + Tuning.SkyHold, resting = false}
		Root.CFrame = Extra.Ease(Root, CFrame.new(Hover) * Root.CFrame.Rotation)
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written, Motion.controlledAt = Root.Position, Now
		Agent:Invalidate("Escaped upward")
		Report(`escaping {math.floor(Height)} studs straight up`)
		return true
	end
	
	local function StepSky(Now: number, DeltaTime: number)
		local State = Motion.sky
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Threats = ThreatPositions(Tuning.SkyWatch)
		if State.resting then
			Motion.controlledAt = Now
			if Now < State.deadline then
				return
			end
			local Chased: boolean = false
			for _, v: Vector3 in Threats do
				Chased = Chased or ((v - Root.Position) * Planar).Magnitude <= Tuning.SkyClear
			end
			if not Chased or not Skyward(Now) then
				Motion.sky = nil
				Agent:Invalidate("Landed after escaping upward")
			end
			return
		end
	
		local Clearance: number = Tuning.SkyLand
		for _, v: any in World.enemies do
			if v.alive and (LivePosition(v) - Root.Position).Magnitude <= Tuning.SkyWatch then
				Clearance = math.max(Clearance, (v.reach or 0) + Tuning.ContestMargin)
			end
		end
		local function Crowded(Point: Vector3)
			for _, v: Vector3 in Threats do
				if ((v - Point) * Planar).Magnitude <= Clearance then
					return true
				end
			end
			return false
		end
	
		local Sum, Count = Vector3.zero, 0
		for _, v: Vector3 in Threats do
			Sum += v
			Count += 1
		end
		local Away: Vector3 = Count > 0 and (State.hover - Sum / Count) * Planar or Vector3.zero
		if Away.Magnitude > 0.1 then
			local Heading: Vector3 = Away.Unit
			for _, Angle: number in Tuning.CoastAngles do
				local Theta: number = math.rad(Angle * (State.side or 1))
				local Direction: Vector3 = Vector3.new(Heading.X * math.cos(Theta) - Heading.Z * math.sin(Theta), 0, Heading.X * math.sin(Theta) + Heading.Z * math.cos(Theta))
				local Next: Vector3 = State.hover + Direction * TravelSpeed() * DeltaTime
				local Below: RaycastResult? = workspace:Raycast(Next, Vector3.new(0, -(State.lift + Tuning.SkyDrop), 0), Senses.Params)
				if Below and Next.Y - Below.Position.Y - HipHeight <= State.lift + Tuning.PassageStep and Clear(Next, Tuning.HoverWidth) then
					if Angle ~= 0 then
						State.side = (State.side or 1) * math.sign(Angle)
					end
					State.hover = Next
					break
				end
			end
		end
		Root.CFrame = Extra.Ease(Root, CFrame.new(State.hover) * Root.CFrame.Rotation)
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written, Motion.controlledAt = Root.Position, Now
	
		local Forced: boolean = Now >= State.deadline + Tuning.SkyGrace
		if Now >= State.deadline and (Forced or not Crowded(State.hover)) then
			local Floor: RaycastResult? = workspace:Raycast(State.hover, Vector3.new(0, -(State.lift + Tuning.SkyDrop), 0), Senses.Params)
			local Stand: Vector3? = Floor and Touchdown(Vector3.new(State.hover.X, Floor.Position.Y + HipHeight, State.hover.Z), State.hover.Y)
			if Stand then
				Root.CFrame = Extra.Ease(Root, CFrame.new(Stand) * Root.CFrame.Rotation)
				Root.AssemblyLinearVelocity = Vector3.zero
				Motion.written = Root.Position
				State.resting, State.deadline = true, Now + Tuning.SkyRest
				if Crowded(Root.Position) and Pillar(Now, Tuning.PillarHeight) then
					Motion.sky = nil
				end
			elseif Forced then
				Motion.sky = nil
				Land(Now)
			end
		end
	end
	
	function Build.Allowed(Grid: Vector3)
		if lplr:GetAttribute("DenyBlockPlace") then
			return false
		end
		local Map = bedwars.MapController
		if not Map then
			return true
		end
		local Checked, Denied = pcall(Map.isInDenyRegion, Map, Grid)
		if Checked and Denied then
			return false
		end
		Checked, Denied = pcall(Map.isOutOfBounds, Map, Grid)
		return not (Checked and Denied)
	end
	
	function Build.Wall(Stand: Vector3, Shooter: Vector3)
		local Flat: Vector3 = (Shooter - Stand) * Planar
		if Flat.Magnitude < 1 then
			return nil
		end
		local Feet: Vector3 = Extra.Navigation.WorldToGrid(Stand - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0))
		local Forward: Vector3 = math.abs(Flat.X) > math.abs(Flat.Z) and Vector3.new(math.sign(Flat.X), 0, 0) or Vector3.new(0, 0, math.sign(Flat.Z))
		local Side: Vector3 = Vector3.new(Forward.Z, 0, Forward.X)
		local Height: number = if Shooter.Y - Stand.Y > Tuning.WallRaise then 3 else 2
		local Cells: {Vector3} = {}
		for Y: number = 0, Height - 1 do
			for Offset: number = -1, 1 do
				table.insert(Cells, Feet + Forward + Side * Offset + Vector3.new(0, Y, 0))
			end
		end
		return Cells
	end
	
	function Build.Open(Cells: {Vector3})
		for _, Grid: Vector3 in Cells do
			if not Senses.Block(Grid) and not (Extra.Navigation.World and Extra.Navigation.World:Solid(Grid.X, Grid.Y, Grid.Z)) and not Build.Allowed(Grid) then
				return false
			end
		end
		return true
	end
	
	function Build.Spot(Origin: Vector3, Shooter: Vector3)
		local HipHeight: number = entitylib.character.HipHeight
		for _, Ring: number in Tuning.WallRings do
			local Count: number = math.max(math.floor(2 * math.pi * Ring / Tuning.ShelterSpacing), 8)
			for i: number = 0, Count - 1 do
				local Theta: number = 2 * math.pi * i / Count
				local Point: Vector3 = Origin + Vector3.new(math.cos(Theta), 0, math.sin(Theta)) * Ring
				local Floor: RaycastResult? = workspace:Raycast(Point + Vector3.new(0, Tuning.ShelterStep, 0), Vector3.new(0, -2 * Tuning.ShelterStep - HipHeight, 0), Senses.Params)
				local Stand: Vector3? = Floor and Vector3.new(Point.X, Floor.Position.Y + HipHeight, Point.Z)
				local Cells = Stand and Build.Wall(Stand, Shooter)
				if Cells and Clear(Stand) and not Senses.Surface(Stand).nearVoid and Build.Open(Cells) and Direct(Origin, Stand) then
					return Stand, Cells
				end
			end
		end
		return nil
	end
	
	function Build.Barricade(Shooter: Vector3, Now: number)
		if Motion.barricade or Now < (Motion.barricadeAt or 0) or not getWool() then
			return false
		end
		local Root: BasePart = entitylib.character.RootPart
		if not Senses.Ground(Root.Position) then
			return false
		end
		local Stand: Vector3? = Root.Position
		local Cells = Build.Wall(Root.Position, Shooter)
		if not Cells then
			return false
		end
		local Moved: boolean = not Build.Open(Cells)
		if Moved then
			Stand, Cells = Build.Spot(Root.Position, Shooter)
			if not Stand then
				Motion.barricadeAt = Now + Tuning.BarricadeCooldown
				Report("the map does not allow a wall against the archer anywhere close")
				return false
			end
		end
	
		local Travel: number = ((Stand - Root.Position) * Planar).Magnitude
		Motion.barricade = {cells = Cells, next = 1, stand = if Moved then Stand else nil, deadline = Now + Tuning.BarricadeTime + Travel / math.max(TravelSpeed(), 1)}
		Motion.barricadeAt = Now + Tuning.BarricadeCooldown
		Report(`walling off an archer {math.floor(((Shooter - Stand) * Planar).Magnitude)} studs away, {#Cells // 3} blocks high{if Moved then `, {math.floor(Travel)} studs over where the map allows building` else ""}`)
		return true
	end
	
	function Build.Walk(Now: number, DeltaTime: number)
		local State = Motion.barricade
		local Root: BasePart = entitylib.character.RootPart
		if Now > State.deadline then
			Motion.barricade = nil
		elseif ((State.stand - Root.Position) * Planar).Magnitude <= Tuning.WallArrive then
			State.stand = nil
			Hold(Now, DeltaTime)
		elseif not Coast(State.stand, Now, DeltaTime) then
			Motion.barricade = nil
		end
	end
	
	function Build.StepBarricade(Now: number)
		local State = Motion.barricade
		if Now > State.deadline or State.next > #State.cells then
			Motion.barricade = nil
			return
		end
		if State.stand or workspace:GetServerTimeNow() < Motion.nextPlace then
			return
		end
		local Wool = getWool()
		if not Wool then
			Motion.barricade = nil
			return
		end
		while State.next <= #State.cells do
			local Grid: Vector3 = State.cells[State.next]
			State.next += 1
			if not Senses.Block(Grid) and not (Extra.Navigation.World and Extra.Navigation.World:Solid(Grid.X, Grid.Y, Grid.Z)) then
				Motion.nextPlace = workspace:GetServerTimeNow() + 1 / (bedwars.SharedConstants.BLOCK_PLACE_CPS or 12)
				task.spawn(bedwars.placeBlock, Grid * 3, Wool, false)
				return
			end
		end
	end
	
	function Build.Screen(Now: number)
		if Motion.barricade or Now < (Motion.screenAt or 0) then
			return false
		end
		Motion.screenAt = Now + Tuning.ShelterInterval
		local Root: BasePart = entitylib.character.RootPart
		for _, Eye: Vector3 in Sightlines(Now) do
			if Exposed(Root.Position, {Eye}) then
				return Build.Barricade(Eye, Now)
			end
		end
		return false
	end
	
	function Build.Archers(Now: number, Range: number)
		local Origin: Vector3 = entitylib.character.RootPart.Position
		local Lines: {Vector3} = Sightlines(Now)
		for _, v: any in World.enemies do
			local Position: Vector3? = v.alive and v.ranged and LivePosition(v)
			if Position and (Position - Origin).Magnitude <= Range then
				local Inventory = store.inventories[v.player]
				local Held = Inventory and Inventory.hand and Inventory.hand.tool
				local Meta = Held and bedwars.ItemMeta[Held.Name]
				if not Meta or not Meta.sword then
					table.insert(Lines, Position + Vector3.new(0, Tuning.EyeHeight, 0))
				end
			end
		end
		return Lines
	end
	
	function Build.Nearest(Lines: {Vector3})
		local Root: BasePart = entitylib.character.RootPart
		local Best, Nearest = nil, math.huge
		for _, Eye: Vector3 in Lines do
			local Distance: number = (Eye - Root.Position).Magnitude
			if Distance < Nearest and Exposed(Root.Position, {Eye}) then
				Best, Nearest = Eye, Distance
			end
		end
		return Best
	end
	
	function Build.Landed(Now: number)
		if not entitylib.isAlive or Motion.barricade then
			return
		end
		local Best: Vector3? = Build.Nearest(Build.Archers(Now, Tuning.WallWatch))
		if Best then
			Motion.barricadeAt = nil
			Build.Barricade(Best, Now)
		end
	end
	
	function Build.Hide(Goal, Archers: {Vector3}, Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		if Now >= (Goal.shelterAt or 0) then
			Goal.shelterAt = Now + Tuning.ShelterInterval
			Goal.cover = if Exposed(Root.Position, Archers) then Shelter(Root.Position, Tuning.ShelterRange, Archers) else nil
		end
		if Goal.cover and ((Goal.cover - Root.Position) * Planar).Magnitude > Tuning.ShelterArrive and Coast(Goal.cover, Now, DeltaTime) then
			Goal.haven = Root.Position
			return true
		end
		local Eye: Vector3? = Build.Nearest(Archers)
		if Eye and not Motion.barricade and not Build.Barricade(Eye, Now) then
			return false
		end
		Hold(Now, DeltaTime)
		return true
	end
	
	function Build.Needed(Bed: Vector3, From: Vector3)
		local Rise: number = Bed.Y - From.Y
		return Rise > 0 and (Bed - From).Magnitude > Tuning.StanceReach and Tuning.StanceReach ^ 2 - Rise ^ 2 < Tuning.TowerGap ^ 2
	end
	
	function Build.Height(Bed: Vector3, Stand: Vector3)
		local Across: number = ((Bed - Stand) * Planar).Magnitude
		local Height: number = Bed.Y - math.sqrt(math.max(Tuning.TowerReach ^ 2 - Across ^ 2, 0))
		return math.max(math.ceil((Height - Stand.Y) / 3), 0)
	end
	
	function Build.Column(Bed: Vector3, From: Vector3)
		local HipHeight: number = entitylib.character.HipHeight
		local Center: Vector3 = Extra.Navigation.WorldToGrid(Bed)
		local Best, Score = nil, math.huge
		for X: number = -Tuning.TowerRing, Tuning.TowerRing do
			for Z: number = -Tuning.TowerRing, Tuning.TowerRing do
				if X == 0 and Z == 0 then
					continue
				end
				local Point: Vector3 = (Center + Vector3.new(X, 0, Z)) * 3
				local Floor: RaycastResult? = Flight.Floor(Point, Bed.Y + 3, Bed.Y + 3 - From.Y + Tuning.SafeDrop)
				if not Floor or Floor.Normal.Y < 0.65 then
					continue
				end
				local Stand: Vector3 = Vector3.new(Point.X, Floor.Position.Y + HipHeight, Point.Z)
				local Needed: number = Build.Height(Bed, Stand)
				local Feet: Vector3 = Extra.Navigation.WorldToGrid(Stand - Vector3.new(0, HipHeight - 1.5, 0))
				local Usable: boolean = Clear(Stand) and Headroom(Stand, Needed * 3) >= Needed * 3
				for i: number = 0, Needed - 1 do
					Usable = Usable and Build.Allowed(Feet + Vector3.new(0, i, 0))
				end
				local Cost: number = Needed * 3 + ((Stand - From) * Planar).Magnitude * 0.25
				if Usable and Cost < Score then
					Best, Score = {stand = Stand, needed = Needed}, Cost
				end
			end
		end
		return Best
	end
	
	function Build.Tower(Goal, Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		local Bed: Vector3 = Goal.bed.part.Position
		if (Bed - Root.Position).Magnitude <= Tuning.TowerReach + 1 then
			Goal.subgoal, Goal.towered, Goal.breakAt, Goal.tower = "BREAK", true, Now, nil
			Hold(Now, DeltaTime)
			return
		end
		local Tower = Goal.tower
		if not Tower then
			Tower = Build.Column(Bed, Root.Position)
			if not Tower then
				Fail(Goal, Now, "No room to build a bed tower")
				return
			end
			Tower.deadline = Now + Tuning.BreakStall
			Goal.tower = Tower
			Report(`bed is out of reach from the ground, building a {Tower.needed} block tower next to it`)
		end
		if Now > Tower.deadline then
			Fail(Goal, Now, "Bed tower took too long")
			return
		end
	
		local Offset: Vector3 = Tower.stand - Root.Position
		if (Offset * Planar).Magnitude > 1 then
			if Offset.Y > Tuning.PassageStep and (Offset * Planar).Magnitude <= Tuning.TowerGap and Hop(Root.Position, Tower.stand) then
				Root.CFrame = Extra.Ease(Root, CFrame.new(Tower.stand) * Root.CFrame.Rotation)
				Root.AssemblyLinearVelocity = Vector3.zero
				Motion.written, Motion.controlledAt = Root.Position, Now
			else
				Coast(Tower.stand, Now, DeltaTime)
			end
			return
		end
	
		local Needed: number = Build.Height(Bed, Root.Position)
		Goal.towers = (Goal.towers or 0) + 1
		if Needed == 0 then
			Goal.subgoal, Goal.towered, Goal.breakAt, Goal.tower = "BREAK", true, Now, nil
		elseif Goal.towers > Tuning.TowerRetries or not Pillar(Now, math.max(Needed, 2), `building a {Needed} block bed tower`) then
			Fail(Goal, Now, if getWool() then "Bed tower could not be built" else "Out of blocks for the bed tower")
		end
	end
	
	local function Suffocating(Now: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Feet: Vector3 = Extra.Navigation.WorldToGrid(Root.Position - Vector3.new(0, HipHeight - 1.5, 0))
		for Y: number = 0, 1 do
			local Cell: Vector3 = Feet + Vector3.new(0, Y, 0)
			Agent.Memory:Route(Cell, "suffocation", Now)
			Agent.Memory:Route(Cell, "suffocation", Now)
			if Extra.Navigation.World then
				Extra.Navigation.World:Invalidate(Cell.X, Cell.Y, Cell.Z)
			end
		end
		Agent:Invalidate("Suffocating inside geometry")
		Brain.failure = "Suffocating inside geometry"
		Motion.leg, Motion.commit, Motion.orbit, Motion.sky, Motion.glide, Motion.aerial = nil, nil, nil, nil, nil, nil
		Leap.Stop()
		Flight.Stop()
	
		local Exit: Vector3? = Ascent(Root.Position)
		if Exit then
			local Lift: number = Exit.Y - Root.Position.Y
			Root.CFrame = Extra.Ease(Root, CFrame.new(Exit) * Root.CFrame.Rotation)
			Root.AssemblyLinearVelocity = Vector3.zero
			Motion.written, Motion.controlledAt = Exit, Now
			Report(`suffocating, rising {math.floor(Lift + 0.5)} studs to open air`)
		elseif not Rise(Now) then
			Pillar(Now, 2)
		end
	
		local Goal = Brain.goal
		if Goal then
			RouteFault(Goal, "Suffocating inside geometry", Now)
		end
	end
	
	local function Clutch()
		local Root: BasePart = entitylib.character.RootPart
		local Wool, Amount = getWool()
		if not Extra.Navigation.World or workspace:GetServerTimeNow() < Motion.nextPlace then
			return false
		end
	
		local Result = Extra.Navigation:FindClutch({
			Position = Root.Position, 
			Velocity = 
			Root.AssemblyLinearVelocity, 
			Grounded = false
		}, {
			Channel = "autowinclutch",
			Mode = "Blatant",
			BlocksAvailable = Amount,
			Clutch = {Void = true}
		})
		if Result.Success and Result.BridgePath[1] then
			Motion.nextPlace = workspace:GetServerTimeNow() + 1 / (bedwars.SharedConstants.BLOCK_PLACE_CPS or 12)
			task.spawn(bedwars.placeBlock, Result.BridgePath[1].Position, Wool, false)
			return true
		end
		return false
	end
	
	local function Scaffold(Position: Vector3, Plan, Index: number, Now: number)
		local Block = Plan:NextBlock(Index)
		return Block and (Position - Block.Position).Magnitude <= 18 and (PlacedMemo[tostring(Block.Position)] or 0) <= Now and Block.Position or nil
	end
	
	local function BeginLeg(Plan, Index: number, Now: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Waypoint = Plan.Waypoints[Index]
		if Waypoint.Blocks and not getWool() then
			return nil, "Out of blocks for the planned bridge"
		end
		if Waypoint.Gap and not Extra.Navigation:EvaluateGap(math.max(Waypoint.Gap, ((Waypoint.Center - Root.Position) * Planar).Magnitude - 4.5), Waypoint.Rise * 3, {Speed = TravelSpeed(), Traversal = Traversal()}).Crossable then
			return nil, "Gap is no longer crossable at this speed"
		end
	
		local Ground: RaycastResult? = workspace:Raycast(Waypoint.Center + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), Senses.Params)
		local Destination: Vector3 = Ground and Vector3.new(Waypoint.Center.X, Ground.Position.Y + HipHeight, Waypoint.Center.Z) or Waypoint.Blocks and Waypoint.Center + Vector3.new(0, HipHeight - 1.5, 0) or Waypoint.Center + Vector3.new(0, 3, 0)
		if not Ground and #workspace:GetPartBoundsInBox(CFrame.new(Waypoint.Center + Vector3.new(0, 1.5, 0)), Vector3.new(1, 2, 1), Senses.Overlap) > 0 then
			Destination += Vector3.new(0, 3, 0)
		end
		if Destination.Y > Root.Position.Y and Passage(Root.Position, Vector3.new(Root.Position.X, Destination.Y, Root.Position.Z)) then
			Root.CFrame = Extra.Ease(Root, CFrame.new(Root.Position.X, Destination.Y, Root.Position.Z))
		end
		local Heading: Vector3 = (Destination - Root.Position) * Planar
		local Climb: Vector3? = if Destination.Y - Root.Position.Y > Tuning.PassageStep and Heading.Magnitude > 0.1 then Heading.Unit else nil
	
		local Drop: boolean = Root.Position.Y - Destination.Y > (Waypoint.Type == "Jump" and 0.1 or 4) and not workspace:Raycast(Vector3.new(Destination.X, Root.Position.Y, Destination.Z), Vector3.new(0, Destination.Y - Root.Position.Y, 0), Senses.Params)
		local Leg = {
			plan = Plan,
			index = Index,
			grid = Waypoint.Grid,
			point = Root.Position,
			destination = Destination,
			target = Drop and Vector3.new(Destination.X, Root.Position.Y, Destination.Z) or Destination,
			drop = Drop,
			ground = Ground ~= nil,
			bridging = Waypoint.Blocks ~= nil,
			climb = Climb,
			deadline = Now + (Root.Position - Destination).Magnitude / math.max(TravelSpeed(), 1) + 3
		}
		Motion.leg, Motion.written = Leg, Root.Position
	
		return Leg
	end
	
	local function MarkObstacle(Cell: Vector3, Along: Vector3, Now: number)
		local Across: Vector3 = Vector3.new(-Along.Z, 0, Along.X)
		local Step: Vector3 = math.abs(Across.X) > math.abs(Across.Z) and Vector3.new(math.sign(Across.X), 0, 0) or Vector3.new(0, 0, math.sign(Across.Z))
		
		for Offset: number = -Tuning.ObstacleScan, Tuning.ObstacleScan do
			local Grid: Vector3 = Cell + Step * Offset
			for Y: number = 0, 1 do
				if #workspace:GetPartBoundsInBox(CFrame.new((Grid + Vector3.new(0, Y, 0)) * 3), Tuning.ObstacleProbe, Senses.Overlap) > 0 then
					Agent.Memory:Route(Grid, "collision", Now)
					if Extra.Navigation.World and Extra.Navigation.World.Learn then
						Extra.Navigation.World:Learn(Grid.X, Grid.Y + Y, Grid.Z, Tuning.LearnTime)
					end
					break
				end
			end
		end
	end
	
	local function StepLeg(Leg, Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		if Motion.written and (Root.Position - Motion.written).Magnitude > 10 then
			if Leg.grid then
				Agent.Memory:Route(Leg.grid, "lagback", Now)
			end
			Agent:Invalidate("Position corrected by the server")
			Motion.written = nil
			return "blocked", "Position corrected by the server"
		end
	
		local Speed: number = TravelSpeed()
		if Leg.bridging then
			local PlaceRate: number = bedwars.SharedConstants.BLOCK_PLACE_CPS or 12
			Speed = math.min(Speed, PlaceRate * 3)
			if workspace:GetServerTimeNow() >= Motion.nextPlace then
				local Wool = getWool()
				local Block = Wool and Scaffold(Root.Position, Leg.plan, Leg.index, Now)
				if Block then
					Motion.nextPlace = workspace:GetServerTimeNow() + 1 / PlaceRate
					PlacedMemo[tostring(Block)] = Now + 1
					task.spawn(bedwars.placeBlock, Block, Wool, false)
				end
			end
		end
	
		local Box: Vector3 = Vector3.new(Root.Size.X, entitylib.character.HipHeight + Root.Size.Y / 2, Root.Size.X)
		if Senses.Obstructed(Root.Position, Leg.target, Box) then
			if Leg.grid then
				Agent.Memory:Route(Leg.grid, "obstructed", Now)
			end
			Agent:Invalidate("Enemy block across the route")
			return "blocked", "Enemy block across the route"
		end
		
		local Across: Vector3 = (Leg.target - Leg.point) * Planar
		local Ahead = Leg.ground and Across.Magnitude > 0.05 and Across.Unit * math.min(TravelSpeed() * DeltaTime + Tuning.CollisionLookahead, Across.Magnitude)
		local Contact = Ahead and workspace:Blockcast(CFrame.new(Root.Position), Box - Tuning.CollisionShrink, Ahead, Senses.Params)
		if Contact then
			local Cell: Vector3 = Extra.Navigation.WorldToGrid(Root.Position + Across.Unit * 3 - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0))
			Cell = Vector3.new(Cell.X, Leg.grid and Leg.grid.Y or Cell.Y, Cell.Z)
			for i: number, v: Vector3 in {Cell, Leg.grid} do
				Agent.Memory:Route(v, i == 1 and "collision" or "detour", Now)
				if Extra.Navigation.World then
					Extra.Navigation.World:Invalidate(v.X, v.Y, v.Z)
					Extra.Navigation.World:Invalidate(v.X, v.Y + 1, v.Z)
				end
			end
			MarkObstacle(Cell, Across.Unit, Now)
			local Hit: Instance = Contact.Instance
			local Reason: string = `Collided with {Hit.Parent and Hit.Parent.Name or "?"}.{Hit.Name}, which the route did not expect`
			Agent:Invalidate(Reason)
			return "blocked", Reason
		end
	
		local Offset: Vector3 = Leg.target - Leg.point
		local Distance: number = Offset.Magnitude
		local Direction: Vector3 = Distance > 0 and Offset / Distance or Vector3.zero
		local Step: number = math.min(Speed * DeltaTime, Distance)
		if Leg.bridging and not Leg.plan:Placed(Leg.plan.Waypoints[Leg.index]) and not Senses.Ground(Leg.point + Direction * Step) then
			Leg.waiting = Leg.waiting or Now
			Leg.deadline = math.max(Leg.deadline, Now + 1)
			if Now - Leg.waiting > Tuning.PlacementTimeout then
				if Leg.grid then
					Agent.Memory:Route(Leg.grid, "placement", Now)
				end
				Agent:Invalidate("Block placement was not confirmed")
				return "blocked", "Block placement was not confirmed"
			end
			Step = 0
		else
			Leg.waiting = nil
		end
		Leg.point += Direction * Step
		local Flat: Vector3 = Direction * Planar
		local Velocity: Vector3 = Direction * Speed
		if Leg.ground and not Leg.bridging and not Clear(Leg.point) and Clear(Root.Position) then
			Leg.point = Root.Position
			local Cell: Vector3 = Extra.Navigation.WorldToGrid(Root.Position + (Across.Magnitude > 0.05 and Across.Unit * 3 or Vector3.zero) - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0))
			Agent.Memory:Route(Vector3.new(Cell.X, Leg.grid and Leg.grid.Y or Cell.Y, Cell.Z), "collision", Now)
			if Across.Magnitude > 0.05 then
				MarkObstacle(Vector3.new(Cell.X, Leg.grid and Leg.grid.Y or Cell.Y, Cell.Z), Across.Unit, Now)
			end
			Agent:Invalidate("Next step would enter solid geometry")
			return "blocked", "Next step would enter solid geometry"
		end
		if not Leg.ground and not Leg.bridging and not Clear(Leg.point, Tuning.HoverWidth) and Clear(Root.Position, Tuning.HoverWidth) then
			Leg.point = Root.Position
			if Leg.grid then
				Agent.Memory:Route(Leg.grid, "collision", Now)
			end
			Agent:Invalidate("Air leg would enter solid geometry")
			return "blocked", "Air leg would enter solid geometry"
		end
	
		local Lifted = Senses.Projectile(Leg.point, Velocity) and not Senses.Projectile(Leg.point + Vector3.new(0, 8, 0), Velocity) and Passage(Leg.point, Leg.point + Vector3.new(0, 8, 0))
		local Position: Vector3 = Lifted and Leg.point + Vector3.new(0, 8, 0) or Leg.point
		Root.CFrame = Extra.Ease(Root, Flat.Magnitude > 0.1 and CFrame.lookAlong(Position, Flat) or CFrame.new(Position) * Root.CFrame.Rotation)
		Root.AssemblyLinearVelocity = Leg.ground and Vector3.zero or Vector3.new(0, 2.5, 0)
		Motion.written, Motion.velocity, Motion.controlledAt = Root.Position, Velocity, Now
	
		if (Leg.target - Leg.point).Magnitude < 0.05 or Now > Leg.deadline then
			local Landing: Vector3? = Leg.drop and Touchdown(Leg.destination, Root.Position.Y) or nil
			if Landing then
				Root.CFrame = Extra.Ease(Root, CFrame.new(Landing))
				Root.AssemblyLinearVelocity = Vector3.zero
				Motion.written = Root.Position
			end
			return "arrived"
		end
		return "moving"
	end
	
	local function Travel(Plan, Now: number, DeltaTime: number)
		if Plan.Cursor > #Plan.Waypoints then
			Motion.leg = nil
			return "end"
		end
	
		local Leg = Motion.leg
		if not Leg or Leg.plan ~= Plan or Leg.index ~= Plan.Cursor then
			local Reason
			Leg, Reason = BeginLeg(Plan, Plan.Cursor, Now)
			if not Leg then
				Agent:Invalidate(Reason)
				return "blocked", Reason
			end
		end
	
		local Status, Reason = StepLeg(Leg, Now, DeltaTime)
		if Status == "arrived" then
			Motion.leg = nil
			if Agent:IsCurrent(Plan) then
				Plan.Cursor = Leg.index + 1
			end
			return "moving"
		elseif Status == "blocked" then
			Motion.leg = nil
		end
		
		return Status, Reason
	end
	
	local function Near(Position: Vector3, Radius: number, Vertical: number?)
		local Offset: Vector3 = Position - entitylib.character.RootPart.Position
		return (Offset * Planar).Magnitude <= Radius and math.abs(Offset.Y) <= (Vertical or 6)
	end
	
	local function Supported(Plan)
		for i: number = Plan.Cursor, math.min(Plan.Cursor + 2, #Plan.Waypoints) do
			local Waypoint = Plan.Waypoints[i]
			if Waypoint.Ground and not Waypoint.Blocks and not workspace:Raycast(Waypoint.Center + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), Senses.Params) then
				return false
			end
		end
		return true
	end
	
	local function Approach(Goal, Position: Vector3, Radius: number, Now: number, DeltaTime: number, Vertical: number?)
		if Near(Position, Radius, Vertical) then
			Motion.leg = nil
			return "arrived"
		end
		if Flight.Try(Goal, Position, Now) then
			return "moving"
		end
	
		local Root: BasePart = entitylib.character.RootPart
		local Plan = Agent:Current()
		local Owned = Plan ~= nil and not Plan.Expired and Plan.TargetId == Goal.key
		if Owned and Plan.Cursor > #Plan.Waypoints then
			Motion.leg = nil
			return "end"
		end
		if Owned and not Motion.leg and Plan:Stale() then
			if Supported(Plan) then
				Routing.replace = Routing.replace or "Route support changed"
			else
				Agent:Invalidate("Route support changed")
				Owned = false
			end
		end
		if not Owned then
			if not Routing.request and Now >= Routing.retryAt then
				RequestRoute(Goal, Position, nil, Now)
			end
			Coast(Position, Now, DeltaTime, Goal)
			return "routing"
		end
	
		local Settle: number = math.max(0.5, (Routing.took or 0) * Tuning.ReplanFactor)
		local Drifted: boolean = Now - Routing.at >= Settle and Plan.Target ~= nil and (Position - Plan.Target).Magnitude > math.clamp((Position - Root.Position).Magnitude * 0.25, 6, 30)
		if not Routing.request and Now >= Routing.retryAt and (Routing.replace or Drifted) then
			RequestRoute(Goal, Position, nil, Now)
		end
		if Motion.commit or not Agent:IsCurrent(Plan) or Plan.Expired then
			return "routing"
		end
		if Leap.Try(Goal, Plan, Now) then
			return "moving"
		end
	
		local Status, Reason = Travel(Plan, Now, DeltaTime)
		if Status == "blocked" then
			RouteFault(Goal, Reason or "Route blocked", Now)
		end
	
		return Status
	end
	
	local function ShortEnd(Goal, Now: number)
		Agent:Invalidate("Route ended short of the objective")
		RouteFault(Goal, "Route ends short of the objective", Now)
	end
	
	local function Strike(Record, Distance: number, Now: number)
		if Assisted() or Now < Motion.nextAttack or not Record.root or Distance > Reach() then
			return
		end
		
		Motion.nextAttack = Now + Settings.CombatRate.Value
		Senses.Attack({target = Record.root, player = Record.player, owner = Record.team})
	end
	
	local function OrbitRadius(Goal)
		local Limit: number = math.max(math.min(StrafeRange.Value, Reach() - Tuning.StrikeMargin), Tuning.MinOrbit)
		Goal.radius = math.min(Goal.radius or Limit, Limit)
	
		return Goal.radius
	end
	
	local function Orbit(Record, Target: BasePart, Now: number, DeltaTime: number, Range: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local State = Motion.orbit
		if not State or State.record ~= Record then
			State = {record = Record, spin = 1, flipAt = Now + Tuning.StrafeFlip, last = Root.Position}
			Motion.orbit = State
		end
		Motion.leg = nil
		Motion.controlledAt = Now
	
		local Delta: number = math.max(DeltaTime, 1 / 240)
		local LocalPosition, TargetPosition = Root.Position, Target.Position
		local Velocity: Vector3 = (LocalPosition - State.last) / Delta
		State.last = LocalPosition
		if Dodge(TravelSpeed(), Delta, Velocity * Planar) then
			State.last = Root.Position
			return
		end
	
		local Speed: number = TravelSpeed() * Delta
		local Moving: Vector3 = Target.AssemblyLinearVelocity * Planar
		local Toward: Vector3 = (TargetPosition - LocalPosition) * Planar
		local Away: number = Toward.Magnitude > 0.1 and Moving:Dot(Toward.Unit) or 0
		local Running: boolean = Away > Tuning.RunningSpeed
		local Charging: boolean = Away < -Tuning.ChargingSpeed
		local Lead: number = Running and Toward.Magnitude > Range + 3 and math.min(Toward.Magnitude / math.max(TravelSpeed(), 1), Tuning.OrbitLead) * (1 - Record.volatility) or 0
		local Center: Vector3 = Vector3.new(TargetPosition.X, LocalPosition.Y, TargetPosition.Z) + Moving * Lead
		local Offset: Vector3 = (LocalPosition - Center) * Planar
		local Outward: Vector3 = Offset.Magnitude > 0.1 and Offset.Unit or Toward.Magnitude > 0.1 and -Toward.Unit or Vector3.new(1, 0, 0)
		local Slack: number = (Running and math.max(Range - 3, Tuning.MinOrbit) or Range) - Offset.Magnitude
		local Lowest: number = math.min(TargetPosition.Y - HipHeight - 9, LocalPosition.Y - HipHeight - Tuning.CoastDrop)
		if State.free and Now >= State.flipAt and math.abs(Slack) < 2 then
			State.spin, State.flipAt = -State.spin, Now + Tuning.StrafeFlip + (Now * 7.3) % 1 * Tuning.StrafeJitter
		end
	
		local Radial: number = math.clamp(Slack - Away * Delta, -Speed, Speed)
		local Side: number = math.sqrt(math.max(Speed * Speed - Radial * Radial, 0))
		if Charging then
			Radial, Side = math.clamp(Slack, -1, 1) * Speed * 0.6, Speed * 0.8
		end
		local Tangent: Vector3 = Vector3.new(-Outward.Z, 0, Outward.X)
		local Position: Vector3? = nil
		State.free = false
		local Inward: boolean = Offset.Magnitude > Tuning.MinOrbit
		for i: number = 1, 8 do
			local Spin: number = if i % 2 == 1 then State.spin else -State.spin
			local Step: Vector3 = if i <= 2 then Outward * Radial + Tangent * (Side * Spin) elseif i <= 4 then Tangent * (Speed * Spin) elseif i == 5 then Outward * Radial elseif not Inward then Vector3.zero elseif i <= 7 then (Tangent * (0.8 * Spin) - Outward * 0.6) * Speed else -Outward * Speed
			
			if Step.Magnitude > 0.01 then
				Position = Stride(LocalPosition, Step.Unit, Step.Magnitude, Lowest)
				if Position then
					State.free = i == 1
					if Spin ~= State.spin then
						State.spin, State.flipAt = Spin, Now + Tuning.StrafeFlip
					end
					break
				end
			end
		end
	
		local Footing: RaycastResult? = workspace:Raycast(LocalPosition, Vector3.new(0, -70, 0), Senses.Params)
		if Footing and Footing.Position.Y < Lowest then
			Footing = nil
		end
	
		local Recovery: Vector3 = TargetPosition - LocalPosition
		if not Footing and Recovery.Magnitude > 0.1 then
			local Moved: Vector3 = LocalPosition + (Recovery.Unit * math.min(Speed, Recovery.Magnitude))
			if Clear(Moved) then
				Root.CFrame = Extra.Ease(Root, (TargetPosition - Moved).Magnitude > 0.1 and CFrame.lookAt(Moved, TargetPosition) or CFrame.new(Moved) * Root.CFrame.Rotation)
			end
		elseif Position then
			Root.CFrame = Extra.Ease(Root, ((TargetPosition - Position) * Planar).Magnitude > 0.1 and CFrame.lookAt(Position, Vector3.new(TargetPosition.X, Position.Y, TargetPosition.Z)) or CFrame.new(Position) * Root.CFrame.Rotation)
		elseif Footing then
			local Standing: Vector3 = Vector3.new(LocalPosition.X, Footing.Position.Y + HipHeight, LocalPosition.Z)
			Root.CFrame = Extra.Ease(Root, Toward.Magnitude > 0.1 and CFrame.lookAt(Standing, Vector3.new(TargetPosition.X, Standing.Y, TargetPosition.Z)) or CFrame.new(Standing) * Root.CFrame.Rotation)
		end
	
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.written = Root.Position
	end
	
	local function EnemyReach(Record)
		local Inventory = store.inventories[Record.player]
		local Held = Inventory and Inventory.hand and Inventory.hand.tool
		local Meta = Held and bedwars.ItemMeta[Held.Name]
		return Meta and Meta.sword and Meta.sword.attackRange or store.swordDistance or Tuning.EnemyReach
	end
	
	local function AerialSpot(Target: BasePart, Distance: number, First: number)
		local HipHeight: number = entitylib.character.HipHeight
		local Center: Vector3 = Target.Position
		local Look: Vector3 = Target.CFrame.LookVector * Planar
		Look = Look.Magnitude > 0.01 and Look.Unit or Vector3.new(0, 0, 1)
	
		local Side: Vector3 = Vector3.new(Look.Z, 0, -Look.X)
		local Tilts: {Vector3} = {-Look * Tuning.AerialTilt, Side * Tuning.AerialTilt, -Side * Tuning.AerialTilt, Look * Tuning.AerialTilt, -Look * Tuning.AerialSteep, Side * Tuning.AerialSteep}
		local Rejected: {string} = {}
		for i: number = 0, #Tilts - 1 do
			local Index: number = (First + i - 1) % #Tilts + 1
			local Direction: Vector3 = (Vector3.new(0, 1, 0) + Tilts[Index]).Unit
			local Ceiling: RaycastResult? = workspace:Raycast(Center, Direction * Distance, Senses.Params)
			local Point: Vector3 = Center + Direction * (Ceiling and math.max((Ceiling.Position - Center).Magnitude - 2, 0) or Distance)
			local Ground: RaycastResult? = workspace:Raycast(Point, Vector3.new(0, -(Distance + 12), 0), Senses.Params)
			local Reason: string
			if (Point - Center).Magnitude < Tuning.MinOrbit then
				Reason = "ceiling"
			elseif not Clear(Point, Tuning.HoverWidth) then
				Reason = "blocked"
			elseif not Ground then
				Reason = "void"
			elseif Ground.Position.Y < Center.Y - HipHeight - Tuning.AerialDrop then
				Reason = "drop"
			elseif Senses.Surface(Ground.Position + Vector3.new(0, HipHeight, 0)).nearVoid then
				Reason = "edge"
			elseif not Passage(Point, Vector3.new(Point.X, Ground.Position.Y + HipHeight, Point.Z)) then
				Reason = "column"
			else
				return Point - Center, Index, nil
			end
	
			table.insert(Rejected, Reason)
		end
		
		return nil, nil, table.concat(Rejected, ",")
	end
	
	local function Aerial(Record, Target: BasePart, Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		local HipHeight: number = entitylib.character.HipHeight
		local Center: Vector3 = Target.Position
		local State = Motion.aerial
		local Fresh: boolean = not State or State.record ~= Record
		if Fresh or Now >= State.scanAt then
			local Offset, Index, Rejected = AerialSpot(Target, math.clamp(EnemyReach(Record) + Tuning.AerialMargin, Tuning.MinOrbit, Reach() - 1), if Fresh then 1 else State.tilt)
			if not Offset then
				Motion.aerialFail = `no hover spot ({Rejected})`
				return false
			end
			if Fresh then
				State = {record = Record, up = true, since = Now, at = Root.Position, lift = 0}
				Motion.aerial = State
			end
			State.offset, State.tilt, State.scanAt = Offset, Index, Now + Tuning.AerialScan
		end
		if State.up and Now - State.since >= Tuning.AerialHold then
			State.up, State.since = false, Now
		elseif not State.up and Now - State.since >= Tuning.AerialRest then
			State.up, State.since = true, Now
		end
	
		local Spot: Vector3 = Center + State.offset
		local Shift: Vector3 = (Spot - State.at) * Planar
		local Limit: number = TravelSpeed() * math.max(DeltaTime, 1 / 240)
		local Hover: Vector3 = if Shift.Magnitude > Limit then Vector3.new(State.at.X, Spot.Y, State.at.Z) + Shift.Unit * Limit else Spot
		local Below: RaycastResult? = workspace:Raycast(Hover, Vector3.new(0, -(Hover.Y - Center.Y + HipHeight + Tuning.SkyDrop), 0), Senses.Params)
		if not Below then
			Motion.aerialFail = "void below the hover path"
			return false
		end
		local Stand: Vector3 = Vector3.new(Hover.X, Below.Position.Y + HipHeight, Hover.Z)
		if Hover.Y - Stand.Y > Tuning.SafeDrop then
			Motion.aerialFail = "unsafe drop below the hover path"
			return false
		end
		local Exposed: boolean = ((Center - Hover) * Planar).Magnitude <= EnemyReach(Record) + Tuning.AerialMargin
		local Rising: boolean = State.up and (Exposed or ((Spot - Hover) * Planar).Magnitude <= Tuning.AerialEntry)
		local Goal: Vector3 = if Rising then Hover else Stand
		if not Passage(Root.Position, Goal) then
			Motion.aerialFail = if Rising then "blocked on the way up" elseif State.up then "blocked approaching on the ground" else "blocked on the way down"
			return false
		end
		State.at, State.stand, State.lift = Goal, Stand, Hover.Y - Below.Position.Y
		Root.CFrame = Extra.Ease(Root, CFrame.lookAt(Goal, Center))
		Root.AssemblyLinearVelocity = Vector3.zero
		Motion.leg, Motion.orbit = nil, nil
		Motion.written, Motion.controlledAt = Root.Position, Now
		
		return true
	end
	
	local function Demolish(Goal, Now: number)
		local Bed: BasePart = Goal.bed.part
		if not BreakBed.Enabled or (Bed.Position - entitylib.character.RootPart.Position).Magnitude > Tuning.BreakRange then
			return false
		end
		if Now >= Motion.nextBreak and (Bed:GetAttribute("BedShieldEndTime") or 0) <= workspace:GetServerTimeNow() then
			Motion.nextBreak = Now + Settings.BedRate.Value
			task.spawn(bedwars.breakBlock, Bed, true, true, nil, true)
		end
		return true
	end
	
	local function Engage(Goal, Now: number, DeltaTime: number)
		local Record = Goal.record
		local Target: BasePart? = RootOf(Record)
		if not Target then
			Hold(Now, DeltaTime)
			return
		end
	
		local Root: BasePart = entitylib.character.RootPart
		local Distance: number = (Target.Position - Root.Position).Magnitude
		local Fighting: boolean = Goal.subgoal == "FIGHT"
		local Radius: number = OrbitRadius(Goal)
		local Aloft: boolean = Motion.aerial ~= nil and Motion.aerial.record == Record
		local Open: boolean = if Aloft then Goal.sight ~= false else Goal.direct ~= false or Distance <= Radius + (Fighting and 6 or 3) and Goal.sight ~= false
		if Fighting and (not Open or Distance > (if Aloft then Reach() + Tuning.AerialSlack else Radius + 8)) then
			Goal.gapAt = Goal.gapAt or Now
			if not Open and Now - Goal.gapAt > Tuning.GapDwell or Now - Goal.gapAt > Tuning.GapStall then
				Goal.routed, Goal.gapAt = true, nil
			end
		else
			Goal.gapAt = nil
		end
		if Goal.routed and Open and Distance <= Tuning.EngageRange then
			Goal.routed = nil
		end
	
		local Objective = Goal.resume
		local Swinging: boolean = bedwars.SwordController ~= nil and workspace:GetServerTimeNow() - bedwars.SwordController.lastAttack < Tuning.SwordLock
		if Objective and Objective.kind == "DESTROY_BED" and Assisted() and Swinging and Valid(Objective) then
			Demolish(Objective, Now)
		end
	
		if not Goal.routed and (Fighting and Distance <= Tuning.DisengageRange or not Fighting and Open and Distance <= Tuning.EngageRange) then
			if not Fighting then
				Goal.subgoal, Goal.startRatio = "FIGHT", World.self.ratio
				CancelRoute()
				if Motion.leg and not Senses.Ground(Root.Position) then
					Motion.commit, Motion.leg = Motion.leg, nil
					Strike(Record, Distance, Now)
					return
				end
			end
			local Lifted: boolean = false
			if AerialFight.Enabled and not Record.protected and Now >= (Motion.aerialPause or 0) then
				Lifted = Aerial(Record, Target, Now, DeltaTime)
				if not Lifted then
					Motion.aerialPause = Now + Tuning.AerialPause
				end
			end
			if not Lifted then
				Descend()
				if not Motion.glide then
					Orbit(Record, Target, Now, DeltaTime, Radius)
				end
			end
			Strike(Record, Distance, Now)
			return
		end
	
		Descend()
		if Motion.glide then
			return
		end
		if Goal.subgoal ~= "CHASE" then
			Goal.subgoal, Goal.chaseAt, Goal.closest, Goal.closestAt, Goal.startDistance = "CHASE", Now, Distance, Now, Distance
			Motion.orbit = nil
		end
		local Status: string = Approach(Goal, Goal.position or Target.Position, 3, Now, DeltaTime)
		Strike(Record, Distance, Now)
		if Status == "end" then
			local Plan = Agent:Current()
			if Plan and Plan.Target and (Plan.Target - Target.Position).Magnitude < 6 then
				ShortEnd(Goal, Now)
			else
				Agent:Invalidate("Target moved past the end of the route")
			end
		end
	end
	
	local function StancePoint(Bed: Vector3, From: Vector3, Threats: {Vector3})
		local HipHeight: number = entitylib.character.HipHeight
		local function Safety(Point: Vector3)
			local Nearest: number = Tuning.StanceWatch
			for _, v: Vector3 in Threats do
				Nearest = math.min(Nearest, ((v - Point) * Planar).Magnitude)
			end
			return Nearest
		end
	
		local Options = {}
		for _, Radius: number in Tuning.StanceRings do
			for Angle: number = 0, 330, 30 do
				local Theta: number = math.rad(Angle)
				local Point: Vector3 = Bed + Vector3.new(math.cos(Theta) * Radius, 0, math.sin(Theta) * Radius)
				table.insert(Options, {point = Point, score = Safety(Point) - ((Point - From) * Planar).Magnitude * Tuning.StanceTravel})
			end
		end
		table.sort(Options, function(A, B)
			return A.score > B.score
		end)
	
		local function Passage(To: Vector3)
			local Line: Vector3 = (To - From) * Planar
			local Length: number = Line.Magnitude
			local Nearest: number = math.huge
			for _, v: Vector3 in Threats do
				local Offset: Vector3 = (v - From) * Planar
				local Along: number = Length > 0.1 and math.clamp(Offset:Dot(Line) / (Length * Length), 0, 1) or 0
				Nearest = math.min(Nearest, (Offset - Line * Along).Magnitude)
			end
			return Nearest
		end
	
		local Standing: number = Safety(From)
		local Margin: number = math.min(Standing, Tuning.StanceClear) * 0.9
		local Checked: number = 0
		for _, v: any in Options do
			if Checked >= Tuning.StanceChecks or v.score <= Standing + Tuning.StanceGain then
				break
			end
			if Passage(v.point) >= Margin then
				Checked += 1
				local Floor: RaycastResult? = workspace:Raycast(v.point + Vector3.new(0, 10, 0), Vector3.new(0, -24, 0), Senses.Params)
				if Floor and Floor.Normal.Y > 0.65 then
					local Stand: Vector3 = Vector3.new(v.point.X, Floor.Position.Y + HipHeight, v.point.Z)
					if (Stand - Bed).Magnitude <= Tuning.StanceReach and not Senses.Surface(Stand).nearVoid and Clear(Stand) and Direct(From, Stand) then
						return Stand
					end
				end
			end
		end
		return nil
	end
	
	local function Stance(Goal, Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		local Threats = ThreatPositions(Tuning.StanceWatch)
		if #Threats == 0 then
			local Bed: Vector3 = Goal.bed.part.Position
			Goal.stance = nil
			if not (((Bed - Root.Position) * Planar).Magnitude > Tuning.StanceReach and Coast(Bed, Now, DeltaTime)) then
				Hold(Now, DeltaTime)
			end
			return
		end
		if Now >= (Goal.stanceAt or 0) then
			Goal.stanceAt = Now + Tuning.StanceInterval
			Goal.stance = StancePoint(Goal.bed.part.Position, Root.Position, Threats) or Goal.stance
		end
		if Goal.stance and ((Goal.stance - Root.Position) * Planar).Magnitude > 1.5 then
			if not Coast(Goal.stance, Now, DeltaTime) then
				Goal.stance, Goal.stanceAt = nil, 0
			end
		else
			Hold(Now, DeltaTime)
		end
	end
	
	local function AttackBed(Goal, Now: number, DeltaTime: number)
		local Bed: BasePart = Goal.bed.part
		local Root: BasePart = entitylib.character.RootPart
		local BedDistance: number = (Bed.Position - Root.Position).Magnitude
		if Goal.subgoal == "APPROACH" then
			local Status: string = Approach(Goal, Goal.position, 3, Now, DeltaTime)
			local Ranged: boolean = not Goal.close and BreakBed.Enabled and BedDistance <= Tuning.BreakRange and not Motion.commit and Senses.Ground(Root.Position) and not Senses.Surface(Root.Position).nearVoid
			if Status == "arrived" or BedDistance <= Tuning.BreakReach or Ranged or Status == "end" and BedDistance <= Tuning.BreakRange then
				Goal.subgoal, Goal.breakAt = "BREAK", Now
				Motion.leg = nil
			elseif Status == "end" then
				ShortEnd(Goal, Now)
				return
			end
		elseif Goal.subgoal == "TOWER" then
			Build.Tower(Goal, Now, DeltaTime)
		elseif BedDistance > Tuning.BreakRange then
			Goal.subgoal, Goal.towered = "APPROACH", nil
		elseif Goal.towered and BedDistance <= Tuning.StanceReach then
			Hold(Now, DeltaTime)
		elseif Settings.BedTower.Enabled and BreakBed.Enabled and Senses.Ground(Root.Position) and Build.Needed(Bed.Position, Root.Position) then
			Goal.subgoal, Goal.tower, Goal.towered = "TOWER", nil, nil
		elseif not Goal.close and BedDistance > Tuning.BreakReach and (Bed:GetAttribute("BedShieldEndTime") or 0) <= workspace:GetServerTimeNow() and Now - math.max(Goal.breakAt or Now, Goal.lastProgressAt) > Tuning.StanceStall then
			Goal.subgoal, Goal.close, Goal.stance = "APPROACH", true, nil
			Report(`bed is not breaking from {math.floor(BedDistance)} studs, moving in`)
		else
			Stance(Goal, Now, DeltaTime)
		end
	
		if BedDistance <= Tuning.BreakRange and not Demolish(Goal, Now) and Goal.subgoal == "BREAK" and Now - Goal.breakAt > Tuning.BreakStall then
			Finish(Goal, Now, true, "Held the bed for another breaker")
		end
	end
	
	local function Collect(Goal, Now: number, DeltaTime: number)
		local Item = getItem(Goal.currency)
		local Amount: number = Item and Item.amount or 0
		local function Learn()
			local Gained: number = Amount - (Goal.startAmount or Amount)
			local Spent: number = Now - (Goal.collectAt or Now)
			if Gained > 0 and Spent > 1 then
				World.rates[Goal.currency] = World.rates[Goal.currency] * 0.5 + Gained / Spent * 0.5
			end
		end
	
		if Amount >= Goal.need then
			Learn()
			Finish(Goal, Now, true, `Collected {Goal.need} {Goal.currency}`)
			return
		end
		if Goal.subgoal == "APPROACH" then
			local Status: string = Approach(Goal, Goal.site.position, 3, Now, DeltaTime)
			if Status == "arrived" then
				Goal.subgoal, Goal.collectAt, Goal.startAmount = "COLLECT", Now, Amount
			elseif Status == "end" then
				ShortEnd(Goal, Now)
			end
			return
		end
		if not Near(Goal.site.position, 12) then
			Goal.subgoal = "APPROACH"
			return
		end
		if Now >= (Goal.shelterAt or 0) then
			Goal.shelterAt = Now + Tuning.ShelterInterval
			local Lines: {Vector3} = Sightlines(Now)
			Goal.stand = if #Lines > 0 and Exposed(entitylib.character.RootPart.Position, Lines) then Shelter(Goal.site.position, Pickup(), Lines) else nil
		end
		if Goal.stand then
			Coast(Goal.stand, Now, DeltaTime)
		else
			Hold(Now, DeltaTime)
			Build.Screen(Now)
		end
		if Now >= (Goal.stockAt or 0) then
			Goal.stockAt = Now + 0.5
			local Stock = Senses.Stock(Routing.stock)
			if (Stock[Goal.site.id] or 0) == 0 then
				for _, Other: any in Senses.Sites().Generators do
					if Other ~= Goal.site and Other.resource == Goal.site.resource and (Stock[Other.id] or 0) > 0 and (Other.position - Goal.site.position).Magnitude <= Tuning.ClusterRange then
						Learn()
						Finish(Goal, Now, true, `Moving on to {Other.id}`)
						return
					end
				end
			end
		end
		if Now - Goal.collectAt > Tuning.CollectWait then
			Learn()
			Finish(Goal, Now, false, "Generator wait expired")
		end
	end
	
	local function Buy(Goal, Now: number, DeltaTime: number)
		if Goal.subgoal == "APPROACH" then
			local Status: string = Approach(Goal, Goal.site.position, 3, Now, DeltaTime, 3.5)
			if Status == "arrived" then
				Goal.subgoal = "BUY"
			elseif Status == "end" then
				ShortEnd(Goal, Now)
			end
			return
		end
	
		Hold(Now, DeltaTime)
		local Pending = Goal.pending
		if not Pending then
			Pending = {started = Now, before = World.self.resources[Goal.purchase.currency] or 0}
			Goal.pending = Pending
			local Deal = Goal.purchase
			Senses.Buy({target = Goal.site.target, position = Goal.site.position, shopId = Goal.site.shopId}, Deal, function(Success: boolean)
				Pending.done, Pending.success = true, Success
				if Success then
					Routing.bought[Deal.item] = os.clock()
					Routing.spent[Deal.currency] = {at = os.clock(), price = Deal.price, before = Pending.before}
				end
				if Success and not Deal.upgrade then
					bedwars.AudioManager:playAudio(bedwars.SoundList.BEDWARS_PURCHASE_ITEM)
					bedwars.Store:dispatch({
						type = "BedwarsAddItemPurchased",
						itemType = Deal.item
					})
					if Deal.tiered and bedwars.BedwarsShopController then
						bedwars.BedwarsShopController.alreadyPurchasedMap[Deal.item] = true
					end
				end
			end)
		elseif Pending.done then
			if Pending.success then
				Finish(Goal, Now, true, `Bought {Goal.purchase.item}`)
			elseif (World.self.resources[Goal.purchase.currency] or 0) < Goal.purchase.price then
				Finish(Goal, Now, false, "The resources were spent before the purchase went through")
			else
				Fail(Goal, Now, "Shop rejected the purchase")
			end
		elseif Now - Pending.started > Tuning.PurchaseTimeout then
			Fail(Goal, Now, "Purchase was not acknowledged")
		end
	end
	
	local function Protect(Goal, Now: number, DeltaTime: number)
		if Goal.subgoal == "APPROACH" then
			local Status: string = Approach(Goal, Goal.position, Tuning.CoverRange, Now, DeltaTime)
			if Status == "arrived" or Status == "end" and Near(Goal.position, Tuning.CoverReach) then
				Goal.subgoal, Goal.coverAt, Goal.placedAt = "COVER", Now, Now
				Motion.leg = nil
			elseif Status == "end" then
				ShortEnd(Goal, Now)
			end
			return
		end
	
		local Root: BasePart = entitylib.character.RootPart
		local Open = Uncovered(Goal.bed.part, Goal.shell and Shell or Tuning.Cover)
		Goal.open = #Open
		if #Open == 0 then
			Finish(Goal, Now, true, "Covered our bed")
			return
		end
		if Now - Goal.coverAt > Tuning.CoverTimeout then
			Fail(Goal, Now, "Bed cover could not be placed")
			return
		end
		local Block = CoverBlock(Goal.shell == true)
		if not Block then
			Finish(Goal, Now, false, "Out of blocks for the bed cover")
			return
		end
	
		local Target: Vector3? = nil
		for _, v: Vector3 in Open do
			local Offset: Vector3 = v - Root.Position
			if ((Offset * Planar).Magnitude > 2.5 or math.abs(Offset.Y) > 4) and Offset.Magnitude <= Tuning.CoverReach and (PlacedMemo[tostring(v)] or 0) <= Now then
				Target = v
				break
			end
		end
		if not Target then
			if Now - Goal.placedAt > Tuning.CoverStall then
				Coast(Goal.position, Now, DeltaTime)
			else
				Hold(Now, DeltaTime)
			end
			return
		end
		Hold(Now, DeltaTime)
		if workspace:GetServerTimeNow() < Motion.nextPlace then
			return
		end
		Goal.placedAt = Now
		Motion.nextPlace = workspace:GetServerTimeNow() + 1 / (bedwars.SharedConstants.BLOCK_PLACE_CPS or 12)
		PlacedMemo[tostring(Target)] = Now + 1
		task.spawn(bedwars.placeBlock, Target, Block, false)
	end
	
	function Flight.Refuge(Now: number)
		local Me = World.self
		local Threats: {Vector3} = ThreatPositions(math.huge)
		local Options: {Vector3} = {}
		local Base: Vector3? = Home()
		if Base then
			table.insert(Options, Base)
		end
		for _, Site: any in Senses.Sites().Generators do
			local Owner = Site.owner and World.teams[Site.owner]
			if Site.target.Parent and (Site.owner == Me.team or not Owner or Owner.members == 0) then
				table.insert(Options, Site.position)
			end
		end
		local Best, Nearest = nil, math.huge
		for _, Option: Vector3 in Options do
			local Distance: number = ((Option - Me.position) * Planar).Magnitude
			local Safe: boolean = Distance >= Tuning.FlightMinimum and Distance < Nearest
			for _, v: Vector3 in Threats do
				Safe = Safe and (v - Option).Magnitude > Tuning.RefugeClear
			end
			if Safe and Flight.Viable({key = "retreat", position = Option}, Now) then
				Best, Nearest = Option, Distance
			end
		end
		return Best
	end
	
	local function FleePoint()
		local Root: BasePart = entitylib.character.RootPart
		local Sum, Count = Vector3.zero, 0
		for _, v: Vector3 in ThreatPositions(60) do
			Sum += v
			Count += 1
		end
		if Count == 0 then
			return nil
		end
		local Away: Vector3 = (Root.Position - Sum / Count) * Planar
		Away = Away.Magnitude > 0.1 and Away.Unit or Root.CFrame.LookVector * Planar
		for _, Distance: number in {36, 24, 12} do
			for _, Angle: number in {0, 45, -45, 90, -90, 135, -135, 180} do
				local Theta: number = math.rad(Angle)
				local Point: Vector3 = Root.Position + Vector3.new(Away.X * math.cos(Theta) - Away.Z * math.sin(Theta), 0, Away.X * math.sin(Theta) + Away.Z * math.cos(Theta)) * Distance
				local Ground: RaycastResult? = workspace:Raycast(Point + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), Senses.Params)
				if Ground then
					return Vector3.new(Point.X, Ground.Position.Y + entitylib.character.HipHeight, Point.Z)
				end
			end
		end
		return nil
	end
	
	local function Withdraw(Goal, Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		local Nearest, Enemy = NearestEnemy(Root.Position)
		local Healed: boolean = World.self.ratio >= math.min(math.max(Recover.Value, Health.Value + 10) / 100, 1)
		if not Brain.retreating and Nearest > (if Healed then 40 else Tuning.RetreatClear) and (Brain.pursuit or 0) == 0 and not Sniped(Now) then
			Finish(Goal, Now, true, "Out of danger")
			return
		end
		if Goal.subgoal == "PERCH" or Goal.subgoal == "PILLAR" or Goal.subgoal == "SKY" then
			if Motion.glide or Motion.pillar or Motion.sky then
				return
			end
			Goal.subgoal, Goal.haven, Goal.raised = "HOLD", Root.Position, Goal.subgoal == "PILLAR" or Now - (Motion.raisedAt or -math.huge) < Tuning.PillarConfirm + Tuning.PillarHeight
		end
		local Archers: {Vector3} = Build.Archers(Now, Tuning.ArcherRange)
		if Goal.subgoal == "PATH" and #Archers > 0 and Nearest > math.max(Tuning.SkyClear, (Enemy and Enemy.reach or 0) + Tuning.ContestMargin) then
			Build.Screen(Now)
		end
		local Pending: boolean = Enemy ~= nil and not Enemy.alive
		if Nearest <= 60 and (Pending or Nearest > Tuning.SkyTrigger and Goal.subgoal ~= "HOLD") and not Healed and SkyTravel.Enabled and #Archers == 0 then
			if not Goal.position and Now >= (Goal.refugeAt or 0) then
				Goal.refugeAt = Now + Tuning.RefugeInterval
				Goal.position = Flight.Refuge(Now)
				if Goal.position then
					Report(`evacuating {math.floor((Goal.position - Root.Position).Magnitude)} studs to heal`)
				end
			end
			if Goal.position then
				Goal.subgoal = "EVACUATE"
				local Status: string = Approach(Goal, Goal.position, 6, Now, DeltaTime)
				if Status == "arrived" or Status == "end" then
					Goal.subgoal, Goal.haven, Goal.position = "HOLD", Root.Position, nil
				end
				return
			end
		end
		if Nearest > 60 or Goal.subgoal == "HOLD" and Goal.haven and (Root.Position - Goal.haven).Magnitude < 6 and Nearest > (Goal.raised and Tuning.PillarSafe or Tuning.ContactRange) then
			Goal.subgoal = "HOLD"
			if #Archers > 0 then
				if Build.Hide(Goal, Archers, Now, DeltaTime) then
					return
				end
			else
				Hold(Now, DeltaTime)
				return
			end
		end
		if Nearest <= Tuning.SkyTrigger and #Archers == 0 then
			local Spot: Vector3? = Nearest <= 18 and Perch(Now)
			if Spot then
				Goal.subgoal, Goal.haven = "PERCH", Spot
				return
			end
			if Skyward(Now) then
				Goal.subgoal = "SKY"
				return
			end
			if Nearest <= 18 and not World.match.ownBed and Pillar(Now, Tuning.PillarHeight) then
				Goal.subgoal = "PILLAR"
				return
			end
		end
	
		Goal.subgoal = "PATH"
		local Plan = Agent:Current()
		if not Plan or Plan.Expired or Plan.TargetId ~= Goal.key or Plan.Cursor > #Plan.Waypoints then
			if not Routing.request and Now >= Routing.retryAt and Now - Routing.at >= 0.5 then
				local Flee = Goal.flee and FleePoint()
				if Flee then
					RequestRoute(Goal, Flee, nil, Now)
				elseif Goal.flee and Nearest <= 25 and Pillar(Now, Tuning.PillarHeight) then
					Goal.subgoal = "PILLAR"
					return
				else
					if Goal.flee and Nearest <= 25 then
						Brain.corneredAt = Now
						MarkDirty("Cornered with no safe escape")
					end
					RequestRoute(Goal, nil, ThreatPositions(80), Now)
				end
			end
			if not Goal.escapeAt or Now - Goal.escapeAt > Tuning.ObserveInterval then
				Goal.escape, Goal.escapeAt = FleePoint(), Now
			end
			Coast(Goal.escape, Now, DeltaTime)
			return
		end
		if Plan.Kind == "Retreat" and Plan.Target and (Plan.Target - Root.Position).Magnitude < 6 and Nearest <= 25 then
			if Pillar(Now, Tuning.PillarHeight) then
				Goal.subgoal = "PILLAR"
				return
			end
			Brain.corneredAt = Now
			MarkDirty("Cornered with no safe escape")
		end
		Goal.haven = Plan.Target
		Travel(Plan, Now, DeltaTime)
	end
	
	local function Scout(Goal, Now: number, DeltaTime: number)
		local Status: string = Approach(Goal, Goal.position, 6, Now, DeltaTime)
		if Status == "arrived" then
			Finish(Goal, Now, true, "Reached the last known position")
		elseif Status == "end" then
			ShortEnd(Goal, Now)
		end
	end
	
	local function Idle(Goal, Now: number, DeltaTime: number)
		if Goal.subgoal == "APPROACH" then
			local Status: string = Approach(Goal, Goal.position, if Goal.covered then Tuning.ShelterArrive else 3, Now, DeltaTime)
			if Status == "arrived" or Status == "end" then
				Goal.subgoal, Goal.createdAt = "HOLD", Now
			end
			return
		end
		local Mob = Brain.mobHit
		if Mob and Now - Mob.at < Tuning.MobMemory then
			local Root: BasePart = entitylib.character.RootPart
			local Away: Vector3 = (Root.Position - Mob.position) * Planar
			Coast(Root.Position + (Away.Magnitude > 0.1 and Away.Unit or Root.CFrame.LookVector * Planar) * Tuning.MobClearance, Now, DeltaTime)
		elseif Goal.covered and Goal.position then
			Coast(Goal.position, Now, DeltaTime)
			Build.Screen(Now)
		else
			Hold(Now, DeltaTime)
			Build.Screen(Now)
		end
		if Now - Goal.createdAt >= Tuning.WaitLimit then
			Finish(Goal, Now, true, "Wait elapsed")
		end
	end
	
	local function Camp(Goal, Now: number, DeltaTime: number)
		if Goal.subgoal == "APPROACH" then
			local Status: string = Approach(Goal, Goal.position, 4, Now, DeltaTime)
			if Status == "arrived" or Status == "end" then
				Goal.subgoal = "HOLD"
			end
			return
		end
		Hold(Now, DeltaTime)
		local Record = Goal.camper
		if Record.alive and not Record.protected then
			Finish(Goal, Now, true, `{Record.name} respawned`)
		elseif not Record.alive and Now > (Record.respawnAt or Now) + Tuning.CampPatience then
			Finish(Goal, Now, false, "The respawn did not show up")
		end
	end
	
	local Handlers = {
		DESTROY_BED = AttackBed,
		ELIMINATE_PLAYER = Engage,
		DEFEND_BED = Engage,
		PROTECT_BED = Protect,
		COLLECT_RESOURCE = Collect,
		BUY_UPGRADE = Buy,
		RETREAT = Withdraw,
		SCOUT = Scout,
		WAIT = Idle,
		CAMP_SPAWN = Camp
	}
	
	local function Finishing(Now: number)
		local Me = World.self
		local Goal = Brain.goal
		local Stood = if Brain.stand and Now - Brain.stoodAt < Tuning.DuelDelay then Brain.stand else nil
		local Record = Goal and Goal.subgoal == "FIGHT" and Goal.record or Stood
		if not Record then
			local Nearest: number = Reach()
			for _, v: any in World.enemies do
				local Distance: number = if v.alive and v.position then (LivePosition(v) - Me.position).Magnitude else math.huge
				if Distance <= Nearest then
					Record, Nearest = v, Distance
				end
			end
		end
		local Root: BasePart? = Record and Record.alive and not Record.protected and RootOf(Record)
		if not Root or (Root.Position - Me.position).Magnitude > (if Stood == Record then Tuning.EngageRange else Reach()) or #World.respawns > 0 then
			return false
		end
		local Body: Instance? = Root.Parent
		Record.health = Body and Body:GetAttribute("Health") or Record.health
		local _, Count, _, Kill = CombatEstimate(Record, Record.position, Now)
		if Count > 0 then
			return false
		end
		local Health: number = lplr.Character and lplr.Character:GetAttribute("Health") or Me.health
		local Damage: number = (Record.gearAt and Record.sword > 0 and Record.sword or Tuning.UnknownDamage) * (1 - Me.armor)
		if Kill <= Tuning.FinishHits and math.ceil(Health / Damage) > Kill then
			return true
		end
		local Dealt, Taken = Faded(Record, Now)
		local Pace: number = math.clamp((Dealt + (if Assisted() then Tuning.DuelEdge else 1) * Tuning.LedgerPrior) / (Taken + Tuning.LedgerPrior), 0.5, 2.5)
		local Lead: number = (if World.match.ownBed == false then Tuning.DuelLead else -Tuning.DuelLead) - (if Stood == Record then Tuning.DuelSlack else 0)
		if math.ceil(Health / (Damage * (Record.harm or 1))) * Pace - Kill < Lead then
			return false
		end
		Brain.stand, Brain.stoodAt = Record, Now
		return true
	end
	
	local function Gate(Now: number)
		local Me = World.self
		local RecoverRatio: number = math.min(math.max(Recover.Value, Health.Value + 10) / 100, 1)
		local Shot: number = if Now - (Brain.shotAt or -math.huge) < Tuning.SnipeMemory then Tuning.ShotSurvival else 0
		local Burst: number = if Now - (Brain.burstAt or -math.huge) < Tuning.BurstMemory then Tuning.BurstSurvival else 0
		local Knee: number = math.min(Health.Value / 100 + math.max(Shot, Burst), RecoverRatio - 0.05)
		if World.match.ownBed == false then
			Knee = math.max(Knee, RecoverRatio - 0.05)
		end
		local Nearest: number = NearestEnemy(Me.position)
		local WasRetreating: boolean = Brain.retreating
		if not WasRetreating and Me.ratio <= Knee and Nearest <= 60 and not Finishing(Now) then
			Brain.retreating, Brain.retreatAt = true, Now
		elseif WasRetreating and (Me.ratio >= RecoverRatio or Nearest > 60 and Now - Brain.retreatAt > Tuning.RetreatLimit or Now - Brain.retreatAt > Tuning.DuelDelay and Escape(Now) < 1 and Finishing(Now)) then
			Brain.retreating = false
		end
		if WasRetreating ~= Brain.retreating then
			MarkDirty(Brain.retreating and "Health at or below the retreat threshold" or "Recovered")
		end
	end
	
	local function Unstick(Goal, Now: number)
		local Root: BasePart = entitylib.character.RootPart
		Goal.stage += 1
		Goal.anchorAt = Now
		local Toward: Vector3 = Goal.position or Root.Position
		Brain.failure = `stalled, recovery stage {Goal.stage}`
		if Goal.stage == 1 then
			Agent:Invalidate("Stalled, replanning")
		elseif Goal.stage == 2 then
			local Flat: Vector3 = (Toward - Root.Position) * Planar
			local Ahead: Vector3 = Root.Position + (Flat.Magnitude > 0.1 and Flat.Unit * 3 or Vector3.zero) - Vector3.new(0, entitylib.character.HipHeight - 1.5, 0)
			Agent.Memory:Route(Extra.Navigation.WorldToGrid(Ahead), "stuck", Now)
			Agent:Invalidate("Stalled again, avoiding the cell ahead")
		elseif Goal.stage == 3 then
			if not Breakout(Toward, Now) then
				Agent:Invalidate("Stalled with nothing to break")
			end
		elseif Goal.stage == 4 then
			if not Rise(Now) and not Pillar(Now, 2) then
				Agent:Invalidate("Stalled with no vertical escape")
			end
		else
			Fail(Goal, Now, "Stalled through every recovery stage")
			return
		end
		Motion.leg = nil
	end
	
	local function Monitor(Now: number)
		Gate(Now)
		local Goal = Brain.goal
		if not Goal then
			return
		end
		if not Valid(Goal) then
			Finish(Goal, Now, false, "Objective no longer exists")
			return
		end
	
		local Root: BasePart = entitylib.character.RootPart
		if Goal.kind == "DESTROY_BED" then
			Goal.cover = Senses.Cover(Goal.bed.part.Position)
		end
		if not Goal.anchor or (Root.Position - Goal.anchor).Magnitude > Tuning.StuckDistance then
			Goal.anchor, Goal.anchorAt = Root.Position, Now
		end
		if Goal.subgoal ~= Goal.measured then
			Goal.measured, Goal.best, Goal.lastProgressAt = Goal.subgoal, Measure(Goal, Root), Now
		else
			local Value: number = Measure(Goal, Root)
			if Value < Goal.best - Tuning.ProgressStep then
				Goal.best, Goal.lastProgressAt, Goal.faults, Goal.stage = Value, Now, 0, 0
			end
		end
	
		if Goal.kind == "DESTROY_BED" then
			if Goal.subgoal == "BREAK" and Now - Goal.lastProgressAt > Tuning.BreakStall then
				Fail(Goal, Now, "Bed is not breaking")
				return
			end
		elseif Goal.record then
			local Record = Goal.record
			local Distance: number = (LivePosition(Record) - Root.Position).Magnitude
			local Aloft: boolean = Motion.aerial ~= nil and Motion.aerial.record == Record
			Goal.position = Intercept(Record)
			Goal.direct = if Distance <= Tuning.DisengageRange and not Aloft then Direct(Root.Position, LivePosition(Record)) else nil
			Goal.sight = if Goal.direct == false or Aloft then Visible(Record) else nil
			local Post: Vector3? = Goal.post
			local Hitting: boolean = Attacking(Record, Now)
			local Pressing: boolean = Hitting and Distance <= Reach() + Tuning.ContestMargin
			if Post and not Pressing and (((Root.Position - Post) * Planar).Magnitude > Tuning.Leash or not Hitting and (Distance > Tuning.EngageRange or ((LivePosition(Record) - Post) * Planar).Magnitude > Tuning.Leash)) then
				Record.releasedAt = Now
				Finish(Goal, Now, false, "Threat left combat range")
				return
			end
			if Goal.subgoal == "CHASE" then
				if Distance < Goal.closest - 3 then
					Goal.closest, Goal.closestAt = Distance, Now
				end
				if Record.falling then
					Finish(Goal, Now, false, "Target is falling into the void")
					return
				end
				local Patience: number = Tuning.ChaseStall + math.min(Goal.startDistance / math.max(World.self.speed, 1), Tuning.ChasePatience)
				if Now - Goal.closestAt > Patience or Now - Goal.chaseAt > Tuning.ChaseTimeout + Patience - Tuning.ChaseStall and Distance > Goal.startDistance * 0.6 then
					Record.chaseFailures, Record.chaseFailedAt = Record.chaseFailures + 1, Now
					Fail(Goal, Now, "Chase is not closing the distance")
					return
				end
			elseif Goal.subgoal == "FIGHT" then
				local Chance: number = CombatEstimate(Record, Record.position, Now)
				Goal.chance = Chance
				if Chance >= 0.5 then
					Goal.commitUntil = math.max(Goal.commitUntil, Now + 1)
				elseif Chance < 0.3 and World.self.ratio < (Goal.startRatio or 1) - 0.25 then
					MarkDirty("Fight turning against us")
				end
				if not Aloft and Now - Goal.lastProgressAt > Tuning.TightenTime and Now - (Goal.tightenedAt or 0) > Tuning.TightenTime and Goal.radius and Goal.radius > Tuning.MinOrbit then
					Goal.radius = math.max(Goal.radius - Tuning.TightenStep, Tuning.MinOrbit)
					Goal.tightenedAt = Now
					Report(`no damage landing, tightening orbit to {Goal.radius} studs`)
				end
				if Now - Goal.lastProgressAt > Tuning.FightStall then
					Record.combatFailures += 1
					Record.lostAt = Now
					Fail(Goal, Now, "Fight made no progress")
					return
				end
			end
		end
	
		local Moving: boolean = Goal.subgoal == "APPROACH" or Goal.subgoal == "CHASE" or Goal.subgoal == "PATH" and Goal.best > -50
		if Moving and not Routing.request and not Motion.glide and not Motion.breaking and not Motion.leap and not Motion.flight and Now - Goal.anchorAt > Tuning.StuckTime then
			Unstick(Goal, Now)
		elseif Now - Goal.lastProgressAt > (Tuning.Timeouts[Goal.kind] or 20) then
			Fail(Goal, Now, "Watchdog, no progress")
		end
	end
	
	local function Emergency(Now: number, DeltaTime: number)
		local Root: BasePart = entitylib.character.RootPart
		if Motion.flight then
			Flight.Step(Now, DeltaTime)
			return true
		end
		if Motion.leap then
			Leap.Step(Now, DeltaTime)
			return true
		end
		if Motion.sky then
			StepSky(Now, DeltaTime)
			return true
		end
		if Motion.glide then
			StepGlide(Now, DeltaTime)
			return true
		end
		if Motion.pillar then
			StepPillar(Now)
			return true
		end
		if Motion.barricade and Motion.barricade.stand then
			Build.Walk(Now, DeltaTime)
			return true
		end
		if Motion.breaking then
			local Breaking = Motion.breaking
			if not Senses.Block(Breaking.grid) or Now > Breaking.deadline then
				Motion.breaking = nil
				Agent:Invalidate("Obstruction handled")
			elseif Now >= Motion.nextBreak then
				Motion.nextBreak = Now + Tuning.AttackInterval
				Senses.Break(Breaking.grid)
			end
			return true
		end
		if Motion.commit then
			if StepLeg(Motion.commit, Now, DeltaTime) ~= "moving" then
				Motion.commit = nil
				if not Senses.Ground(Root.Position) then
					Motion.nextLand = 0
					Land(Now)
				end
				local Plan = Agent:Current()
				if Plan and not Plan.Expired then
					Plan:Resume(Root.Position, Motion.velocity, true)
				end
			end
			return true
		end
	
		local Airborne, Falling = Senses.Drop(Root, entitylib.character.Humanoid)
		local Stranded: boolean = not Airborne and not Senses.Ground(Root.Position) and (entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air or not workspace:Raycast(Root.Position, Vector3.new(0, -Tuning.SkyDrop, 0), Senses.Params))
		if Falling and getWool() and Clutch() then
			return true
		elseif (Airborne or Stranded) and Now - Motion.controlledAt > 0.1 then
			return Land(Now) or Flight.Rescue(Now)
		end
		return false
	end
	
	local function Describe(Now: number)
		local Goal, Me, Plan = Brain.goal, World.self, Agent:Current()
		local Alternative = Brain.alternative
		Snapshot.Goal = Goal and Goal.kind or "NONE"
		Snapshot.Target = Goal and Goal.label or nil
		Snapshot.Action = Goal and Goal.subgoal or nil
		Snapshot.Score = Goal and Goal.score or 0
		Snapshot.Alternative = Alternative and `{Alternative.kind} {Alternative.label} = {string.format("%.1f", Alternative.score or 0)}` or nil
		Snapshot.Suspended = Goal and Goal.resume and `{Goal.resume.kind} {Goal.resume.label}` or nil
		Snapshot.Health = math.floor((Me.ratio or 0) * 100)
		Snapshot.Threat = Me.position and (ThreatNear(Me.position, Tuning.ContactRange, Now)) or 0
		Snapshot.RouteCost = Plan and Plan.Cost or 0
		Snapshot.BuildCost = Plan and Plan:Pending() or 0
		Snapshot.Progress = Goal and math.floor(Progress(Goal) * 100) or 0
		Snapshot.PlanRevision = Agent.PlanRevision
		Snapshot.GoalRevision = Brain.revision
		Snapshot.Phase = World.match.phase
		Snapshot.Oscillation = Brain.oscillation
		Snapshot.Retreating = Brain.retreating
		Snapshot.LastFailure = Brain.failure
		Snapshot.Reason = Goal and Goal.reason or Brain.reason
		return Snapshot
	end
	
	local function Summarize(Now: number)
		if Now < Brain.nextSummary then
			return
		end
		Brain.nextSummary = Now + Tuning.SummaryInterval
		local State = Describe(Now)
		if Debug.Enabled then
			warn(string.format("[ElevateV4] AutoWin goal=%s target=%s action=%s score=%.1f alt=%s health=%d%% threat=%.0f route=%.1f blocks=%d progress=%d%% revision=%d/%d phase=%s failure=%s reason=%s",
				State.Goal, tostring(State.Target), tostring(State.Action), State.Score, tostring(State.Alternative), State.Health, State.Threat, State.RouteCost, State.BuildCost,
				State.Progress, State.PlanRevision, State.GoalRevision, State.Phase, tostring(State.LastFailure), tostring(State.Reason)))
		end
	end
	
	local function Watch(Now: number)
		local Thinking = Brain.thinking
		if type(Thinking) == "table" and Now - Thinking.at > Tuning.ThinkStuck then
			Brain.thinking, Brain.epoch = false, Brain.epoch + 1
			Fault("decision stalled", `no decision for {math.floor(Now - Thinking.at)}s, restarting it`)
		end
		if Routing.request and Now - Routing.at > Tuning.RouteStuck then
			CancelRoute()
			Fault("route stalled", `route request open for {math.floor(Now - Routing.at)}s, cancelled it`)
		end
	
		local Root: BasePart = entitylib.character.RootPart
		if not Brain.still or (Root.Position - Brain.still).Magnitude > Tuning.StuckDistance then
			Brain.still, Brain.stillAt = Root.Position, Now
			return
		end
		if Now - Brain.stillAt < Tuning.StallTime then
			return
		end
		Brain.stillAt = Now
		local Goal = Brain.goal
		if Goal and (Goal.kind == "RETREAT" or Goal.kind == "WAIT" and Goal.position or Goal.subgoal == "BREAK" or Goal.subgoal == "COLLECT" or Goal.subgoal == "BUY" or Goal.subgoal == "COVER") then
			return
		end
		local Plan = Agent:Current()
		local Options: {string} = {}
		for i: number = 1, math.min(#Brain.candidates, 3) do
			local v = Brain.candidates[i]
			table.insert(Options, `{v.kind} {v.label} {string.format("%.1f", v.score or 0)}`)
		end
		local Flags: {string} = {}
		for _, v: string in {"leg", "commit", "glide", "pillar", "breaking", "orbit", "sky", "leap", "flight"} do
			if Motion[v] then
				table.insert(Flags, v)
			end
		end
		local Route: string = Plan and `{Plan.Cursor}/{#Plan.Waypoints}{Plan.Expired and " expired" or ""}{Goal and Plan.TargetId ~= Goal.key and " other" or ""}` or "none"
		Fault("stalled", `no movement for {Tuning.StallTime}s | route {Route} | request {Routing.request and "open" or "none"} | thinking {Brain.thinking and "yes" or "no"} | motion {#Flags > 0 and table.concat(Flags, ",") or "none"} | top {table.concat(Options, "; ")}`)
	end
	
	function Gait.Stop()
		if Gait.walk and Gait.walk.IsPlaying then
			Gait.walk:Stop(Tuning.GaitFade)
			Gait.run:Stop(Tuning.GaitFade)
		end
	end
	
	function Gait.Release()
		Gait.Stop()
		local Walk, Run = Gait.walk, Gait.run
		if Walk and Run then
			task.delay(Tuning.GaitFade, function()
				Walk:Destroy()
				Run:Destroy()
			end)
		end
		Gait.humanoid, Gait.walk, Gait.run, Gait.dampening, Gait.last, Gait.speed = nil, nil, nil, nil, nil, nil
	end
	
	function Gait.Load(Humanoid: Humanoid)
		local Animator: Animator? = Humanoid:FindFirstChildOfClass("Animator")
		local Animate: Instance? = Humanoid.Parent and Humanoid.Parent:FindFirstChild("Animate")
		local Walk: Instance? = Animate and Animate:FindFirstChild("walk")
		local Run: Instance? = Animate and Animate:FindFirstChild("run")
		local WalkAnimation: Animation? = Walk and Walk:FindFirstChildOfClass("Animation")
		local RunAnimation: Animation? = Run and Run:FindFirstChildOfClass("Animation")
		if not Animator or not WalkAnimation or not RunAnimation then
			return
		end
	
		local WalkLoaded, WalkTrack = pcall(Animator.LoadAnimation, Animator, WalkAnimation)
		local RunLoaded, RunTrack = pcall(Animator.LoadAnimation, Animator, RunAnimation)
		if not WalkLoaded or not RunLoaded then
			return
		end
	
		Gait.Release()
		WalkTrack.Priority, RunTrack.Priority = Enum.AnimationPriority.Movement, Enum.AnimationPriority.Movement
		Gait.humanoid, Gait.walk, Gait.run, Gait.speed = Humanoid, WalkTrack, RunTrack, 0
		Gait.dampening = Animate:FindFirstChild("ScaleDampeningPercent")
	end
	
	function Gait.Blend(Speed: number, Humanoid: Humanoid)
		local Dampening: NumberValue? = Gait.dampening
		local Height: number = if not Humanoid.AutomaticScalingEnabled then 1 elseif Dampening then 1 + (Humanoid.HipHeight - 2) * Dampening.Value / 2 else Humanoid.HipHeight / 2
		local Pace: number = Speed / 16 * 1.25 / Height
		if Pace <= 0.5 then
			return 1, 0.0001, Pace / 0.5, Pace
		elseif Pace < 1 then
			local Mix: number = (Pace - 0.5) / 0.5
			return 1 - Mix, Mix, 1, 1
		end
		return 0.0001, 1, Pace / 0.5, Pace
	end
	
	function Gait.Step(DeltaTime: number)
		local Humanoid: Humanoid? = entitylib.isAlive and entitylib.character.Humanoid or nil
		if not Humanoid or not Brain.active then
			Gait.Stop()
			Gait.last, Gait.speed = nil, 0
			return
		end
		if Gait.humanoid ~= Humanoid then
			Gait.Load(Humanoid)
			if Gait.humanoid ~= Humanoid then
				return
			end
		end
	
		local Root: BasePart = entitylib.character.RootPart
		local Measured: number = Gait.last and ((Root.Position - Gait.last) * Planar).Magnitude / math.max(DeltaTime, 1 / 240) or 0
		Gait.last = Root.Position
		if Measured <= TravelSpeed() * 2 then
			Gait.speed += (Measured - Gait.speed) * math.min(DeltaTime * Tuning.GaitResponse, 1)
		end
	
		if Gait.speed <= Tuning.GaitThreshold or not Senses.Ground(Root.Position) then
			Gait.Stop()
			return
		end
	
		local WalkWeight, RunWeight, WalkSpeed, RunSpeed = Gait.Blend(Gait.speed, Humanoid)
		if Gait.walk.IsPlaying then
			Gait.walk:AdjustWeight(WalkWeight)
			Gait.run:AdjustWeight(RunWeight)
			Gait.walk:AdjustSpeed(WalkSpeed)
			Gait.run:AdjustSpeed(RunSpeed)
		else
			Gait.walk:Play(Tuning.GaitFade, WalkWeight, WalkSpeed)
			Gait.run:Play(Tuning.GaitFade, RunWeight, RunSpeed)
		end
	end
	
	local function Step(Now: number, DeltaTime: number)
		local Character: Model? = lplr.Character
		local Root = entitylib.isAlive and entitylib.character.RootPart
		local Alive: boolean = if Root and Character then (Character:GetAttribute("Health") or 0) > 0 else false
		local Owned: boolean = Root and isnetworkowner(Root) or false
		if Alive and not Owned and store.matchState == 1 and Brain.active then
			if not Motion.foreign then
				Motion.foreign = Now
				Fault("server control", "the server is moving the character, holding the objective until control returns")
			end
			return
		end
		if Motion.foreign and Alive and Owned then
			Motion.foreign = nil
			Motion.leg, Motion.commit, Motion.orbit, Motion.written, Motion.sky, Motion.aerial = nil, nil, nil, nil, nil, nil
			Leap.Stop()
			Flight.Stop()
			local Plan = Agent:Current()
			if Plan and not Plan.Expired then
				Plan:Resume(Root.Position, Root.AssemblyLinearVelocity, not Senses.Ground(Root.Position))
			end
		end
		if store.matchState == 0 or store.matchState == 2 or not Alive or not Owned then
			if Brain.active then
				Brain.active, Motion.foreign = false, nil
				local Goal = Brain.goal
				if Goal and not Alive then
					Fail(Goal, Now, "Died during the objective")
				elseif Goal then
					Brain.goal = nil
					Report(`paused {Goal.kind} {Goal.label}`)
				end
				Brain.epoch += 1
				CancelRoute()
				Motion.leg, Motion.commit, Motion.glide, Motion.orbit, Motion.breaking, Motion.pillar, Motion.sky, Motion.barricade, Motion.aerial = nil, nil, nil, nil, nil, nil, nil, nil, nil
				Leap.Stop()
				Flight.Stop()
				Flight.Claim(false)
				AutoWin.Climb = nil
			end
			return
		end
		if not Brain.active then
			Brain.active = true
			Brain.epoch += 1
			Motion.written = nil
			MarkDirty("Resumed control")
		end
	
		Senses.Filter()
		if Now >= Brain.nextObserve then
			Brain.nextObserve = Now + Tuning.ObserveInterval
			local Tracked, Problem = xpcall(Observe, debug.traceback, Now)
			if Tracked then
				Tracked, Problem = xpcall(Monitor, debug.traceback, Now)
			end
			if not Tracked then
				Fault("tracking failed", tostring(Problem))
			end
			Tracked, Problem = xpcall(Watch, debug.traceback, Now)
			if not Tracked then
				Fault("watchdog failed", tostring(Problem))
			end
		end
		if not Brain.thinking and (Brain.dirty and Now - Brain.thoughtAt >= Tuning.ThinkFloor or Now >= Brain.nextThink) then
			Think(Now)
		end
		if not Emergency(Now, DeltaTime) then
			local Goal = Brain.goal
			if Goal then
				Handlers[Goal.kind](Goal, Now, DeltaTime)
			else
				Hold(Now, DeltaTime)
			end
		end
		if Motion.barricade then
			Build.StepBarricade(Now)
		end
		AutoWin.Climb = if Motion.leg then Motion.leg.climb else nil
		Flight.Claim(Motion.flight ~= nil or Motion.leap ~= nil or Motion.glide ~= nil or Motion.sky ~= nil or Motion.pillar ~= nil or Motion.aerial ~= nil and Motion.aerial.up == true)
		Summarize(Now)
	end
	
	function Extra.Prepare()
		if not Extra.Navigation then
			local ok, lib = pcall(function()
				return loadstring(downloadFile('ElevateV4/libraries/navigation.lua'), 'navigation')()
			end)
			if not ok or type(lib) ~= 'table' then
				return false, tostring(lib)
			end
			Extra.Navigation = lib
		end
		local nav = Extra.Navigation
		local blockStore = bedwars.BlockController:getStore()
		local map = workspace:FindFirstChild('Map')
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local solids, solidTags = {}, {'BedwarsItemShop', 'TeamUpgradeShopkeeper'}
		local function refreshSolids()
			table.clear(solids)
			table.insert(solids, map or workspace.Terrain)
			for _, tag in solidTags do
				for _, v in collectionService:GetTagged(tag) do
					table.insert(solids, v)
				end
			end
			params.FilterDescendantsInstances = solids
		end
		refreshSolids()
		for _, tag in solidTags do
			table.insert(Extra.Connections, collectionService:GetInstanceAddedSignal(tag):Connect(function()
				refreshSolids()
				if nav.World then nav.World:Touch() end
			end))
		end
		nav:SetWorld(nav.newWorld({
			GetBlocks = function()
				return blockStore:getAllBlockPositions()
			end,
			GetBlock = function(x, y, z)
				return blockStore:getBlockAt(Vector3.new(x, y, z))
			end,
			IsSolid = function(x, y, z)
				if not map then
					map = workspace:FindFirstChild('Map')
					refreshSolids()
				end
				return #workspace:GetPartBoundsInBox(CFrame.new(x * 3, y * 3, z * 3), nav.CellBounds, params) > 0
			end
		}))
		local hook = Extra.Hook
		if not hook.Fn then
			hook.Store, hook.Old = blockStore, blockStore.setBlock
			hook.Fn = function(self, position, block)
				if hook.Active and nav.World then
					nav.World:Invalidate(position.X, position.Y, position.Z)
				end
				return hook.Old(self, position, block)
			end
			blockStore.setBlock = hook.Fn
		end
		hook.Active = true
		return true
	end

	function Extra.Release()
		local hook = Extra.Hook
		hook.Active = false
		if hook.Store and hook.Store.setBlock == hook.Fn then
			hook.Store.setBlock = hook.Old
			hook.Store, hook.Old, hook.Fn = nil, nil, nil
		end
		for _, connection in Extra.Connections do connection:Disconnect() end
		table.clear(Extra.Connections)
		if Extra.Navigation then pcall(Extra.Navigation.SetWorld, Extra.Navigation, nil) end
	end

	function Extra.Ease(root, target)
		if not (Extra.SmoothToggle and Extra.SmoothToggle.Enabled) then return target end
		local now = os.clock()
		local dt = math.clamp(now - (Extra.EasedAt or now), 0, 0.1)
		Extra.EasedAt = now
		local current = root.CFrame
		local position = target.Position
		local delta = position - current.Position
		if delta.Magnitude < 12 and delta.Y > -4 then
			position = current.Position + delta * (1 - math.exp(-18 * dt))
		end
		local wanted = target.Rotation
		if wanted == CFrame.identity then
			return CFrame.new(position) * current.Rotation
		end
		return CFrame.new(position) * current.Rotation:Lerp(wanted, 1 - math.exp(-14 * dt))
	end

	function Extra.WriteState(enabled)
		pcall(function()
			writefile('ElevateV4/profiles/autowin.json', httpService:JSONEncode({
				enabled = enabled,
				resume = Extra.ResumeInLobby and Extra.ResumeInLobby.Enabled or false,
				queue = store.queueType,
				fallback = store.queueType,
				stamp = os.time()
			}))
		end)
	end

	function Extra.CloseStatus()
		if Extra.Panel then Extra.Panel:Destroy() end
		Extra.Panel, Extra.Label, Extra.Shown = nil, nil, ''
	end

	function Extra.OpenStatus()
		Extra.CloseStatus()
		local panel = Instance.new('Frame')
		panel.Name = 'AutoWinStatus'
		panel.Size = UDim2.fromOffset(260, 86)
		panel.Position = UDim2.new(0.5, -130, 0, 46)
		panel.BackgroundColor3 = uipallet.Main
		panel.BackgroundTransparency = 0.15
		panel.BorderSizePixel = 0
		panel.Parent = vape.gui
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 5)
		corner.Parent = panel
		local label = Instance.new('TextLabel')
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
		Extra.Panel, Extra.Label = panel, label
	end

	function Extra.UpdateStatus()
		if not Extra.Label then return end
		local snap = AutoWin.Snapshot or {}
		local goal = tostring(snap.Goal or 'NONE'):lower():gsub('_', ' ')
		local lines = {
			'Goal: '..goal..(snap.Target and ' ('..tostring(snap.Target)..')' or ''),
			'Doing: '..tostring(snap.Action or 'thinking')..'   '..tostring(snap.Progress or 0)..'%',
			'Health: '..tostring(snap.Health or 0)..'%'..(snap.Retreating and '   retreating' or '')
		}
		if snap.Reason then table.insert(lines, tostring(snap.Reason):sub(1, 44)) end
		local text = table.concat(lines, '\n')
		if text ~= Extra.Shown then
			Extra.Shown = text
			Extra.Label.Text = text
		end
	end

	function Extra.JoinQueue()
		local ok, state = pcall(function() return bedwars.Store:getState() end)
		if not ok or type(state) ~= 'table' then return end
		local match, party = state.Game, state.Party
		if type(party) ~= 'table' or (type(match) == 'table' and match.customMatch) then return end
		if not (party.leader and party.leader.userId == lplr.UserId) or party.queueState ~= 0 then return end
		if store.queueType then
			pcall(bedwars.QueueController.joinQueue, bedwars.QueueController, store.queueType)
		end
	end

	AutoWin = vape.Categories.Utility:CreateModule({
		Name = "AutoWin",
		Function = function(Callback: boolean)
			Extra.WriteState(Callback)
			if Callback then
				local ready, problem = Extra.Prepare()
				if not ready then
					notif('AutoWin', 'The route planner could not load: '..tostring(problem), 8, 'alert')
					task.defer(function()
						if AutoWin.Enabled then AutoWin:Toggle() end
					end)
					return
				end
				AutoWin:Clean(Extra.Release)
				Extra.EasedAt = nil
				if Extra.ShowStatus.Enabled then Extra.OpenStatus() end
				AutoWin:Clean(Extra.CloseStatus)
				AutoWin:Clean(task.spawn(function()
					repeat
						Extra.UpdateStatus()
						task.wait(0.25)
					until not AutoWin.Enabled
				end))
				local awake = vape.Modules['Anti-AFK']
				if Extra.KeepAwake.Enabled and awake and not awake.Enabled then
					awake:Toggle()
					Extra.AwakeOwned = true
				end
				AutoWin:Clean(vapeEvents.MatchEndEvent.Event:Connect(function()
					local play = vape.Modules.AutoPlay
					if Extra.Requeue.Enabled and not (play and play.Enabled) then
						task.delay(1, function()
							if AutoWin.Enabled then Extra.JoinQueue() end
						end)
					end
				end))
				Reset()
				Agent = NewAgent()
				Senses = Agent.Interface
				AutoWin.Brain, AutoWin.Agent, AutoWin.World, AutoWin.Snapshot, AutoWin.Motion = Brain, Agent, World, Snapshot, Motion
	
				local Launched = bedwars.SyncEvents.ProjectileLaunched:connect(function(Event)
					Senses.Track(Event)
					Aimed(Event)
				end)
				AutoWin:Clean(function()
					Launched:Destroy()
				end)
				AutoWin:Clean(vapeEvents.PlaceBlockEvent.Event:Connect(function(BlockTable)
					if BlockTable.player ~= lplr then
						Senses.Obstacle(BlockTable.blockRef.blockPosition * 3)
					end
				end))
				AutoWin:Clean(vapeEvents.BedwarsBedBreak.Event:Connect(function(BedTable)
					local Now: number = os.clock()
					local Team = type(BedTable) == "table" and BedTable.brokenBedTeam and tostring(BedTable.brokenBedTeam.id)
					if Team then
						World.broken[Team] = Now
					end
					Senses.Mark("beds")
					local Goal = Brain.goal
					if Goal and Goal.kind == "DESTROY_BED" and (Team == Goal.team or not Goal.bed.part.Parent) then
						Finish(Goal, Now, true, "Bed destroyed")
					end
					MarkDirty("Bed destroyed")
				end))
				AutoWin:Clean(vapeEvents.EntityDeathEvent.Event:Connect(function(DeathTable)
					local Now: number = os.clock()
					if DeathTable.entityInstance == lplr.Character then
						local Killer: Player? = DeathTable.fromEntity and playersService:GetPlayerFromCharacter(DeathTable.fromEntity)
						local Culprit = Killer and World.enemies[tostring(Killer.UserId)]
						if Culprit then
							Culprit.killedAt = Now
						end
						if Brain.goal then
							Fail(Brain.goal, Now, "Died during the objective")
						end
						if World.self.position then
							Agent.Memory:Route(Extra.Navigation.WorldToGrid(World.self.position - Vector3.new(0, 1.5, 0)), "death", Now)
						end
						Brain.epoch += 1
						return
					end
	
					local Killed: Player? = DeathTable.entityInstance and playersService:GetPlayerFromCharacter(DeathTable.entityInstance)
					local Record = Killed and World.enemies[tostring(Killed.UserId)]
					if not Record then
						return
					end
					Record.alive, Record.corpse, Record.root, Record.deathAt, Record.lastInteraction, Record.absent = false, Record.root, nil, Now, Now, false
					Record.respawnAt = not DeathTable.finalKill and Now + (tonumber(DeathTable.respawnDuration) or Tuning.RespawnDelay) or nil
					local Goal = Brain.goal
					if Goal and Goal.record == Record then
						Finish(Goal, Now, true, DeathTable.fromEntity == lplr.Character and "Killed the target" or "Target died")
					end
					MarkDirty("Enemy died")
				end))
				AutoWin:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(DamageTable)
					local Now: number = os.clock()
					local Melee: boolean = bedwars.DamageType == nil or DamageTable.damageType == bedwars.DamageType.SWORD
					if DamageTable.fromEntity == lplr.Character and DamageTable.entityInstance ~= lplr.Character then
						local Victim: Player? = DamageTable.entityInstance and playersService:GetPlayerFromCharacter(DamageTable.entityInstance)
						local Target = Victim and World.enemies[tostring(Victim.UserId)]
						if Target and Melee then
							Tally(Target, true, tonumber(DamageTable.damage), Now)
						end
						return
					end
					if DamageTable.entityInstance ~= lplr.Character or not entitylib.isAlive or not Brain.active then
						return
					end
					if Leap.Recoil(DamageTable) then
						return
					end
					if bedwars.DamageType and DamageTable.damageType == bedwars.DamageType.SUFFOCATE then
						if Now >= (Motion.suffocatedAt or 0) then
							Motion.suffocatedAt = Now + 0.5
							Suffocating(Now)
						end
						return
					end
	
					local Source: Instance? = DamageTable.fromEntity
					local Attacker: Player? = Source and playersService:GetPlayerFromCharacter(Source)
					local Record = Attacker and World.enemies[tostring(Attacker.UserId)]
					if Record then
						local Fresh: boolean = not Attacking(Record, Now)
						local Harm: number = Record.harm or 1
						Record.hitAt = Now
						if Melee then
							local Where: Vector3? = LivePosition(Record)
							local Gap: number = Where and (Where - entitylib.character.RootPart.Position).Magnitude or math.huge
							Tally(Record, false, tonumber(DamageTable.damage), Now)
							if Gap <= Tuning.ReachCap then
								Record.reach = math.max(Record.reach or 0, Gap)
								Record.far = (Record.far or 0) + (Gap > Tuning.LongReach and 1 or 0)
							end
						end
						if Fresh then
							MarkDirty("Under attack")
						elseif (Record.harm or 1) > Harm * 1.25 then
							MarkDirty("Hits harder than its gear")
						end
						if bedwars.DamageType and DamageTable.damageType == bedwars.DamageType.PROJECTILE then
							Brain.shotAt = Now
						end
						local Shooter: Vector3? = LivePosition(Record)
						if Shooter and not Melee and (Shooter - entitylib.character.RootPart.Position).Magnitude > Tuning.SnipeRange then
							local Goal = Brain.goal
							local Subgoal: string? = Goal and Goal.subgoal
							Record.shotAt = Now
							local Projectile: boolean = bedwars.DamageType ~= nil and DamageTable.damageType == bedwars.DamageType.PROJECTILE
							if Projectile and (not Goal or Goal.kind == "WAIT" or Subgoal == "HOLD" or Subgoal == "COLLECT" or Subgoal == "BUY" or Subgoal == "BREAK" or Subgoal == "COVER") then
								Build.Barricade(Shooter + Vector3.new(0, Tuning.EyeHeight, 0), Now)
							end
						end
					elseif Source and not Attacker and (Source:IsA("Model") or Source:IsA("BasePart")) then
						Brain.mobHit = {at = Now, position = Source:IsA("Model") and Source:GetPivot().Position or Source.Position}
					end
				end))
				AutoWin:Clean(vapeEvents.GrapplingHookFunctions.Event:Connect(function(DataTable)
					local State, Kit = Motion.leap, Leap.Kit()
					if State and Kit then
						local Speed, Duration = Kit.Transit(DataTable)
						if Speed then
							Leap.Propel(State, Speed, Duration)
						end
					end
				end))
				AutoWin:Clean(vapeEvents.InventoryAmountChanged.Event:Connect(function()
					local Goal = Brain.goal
					local Leg = Motion.leg or Motion.commit
					if (not Goal or Goal.kind ~= "COLLECT_RESOURCE" and Goal.subgoal ~= "COVER") and not (Leg and Leg.bridging) and not Motion.pillar then
						MarkDirty("Inventory changed")
					end
				end))
				if entitylib.Events then
					AutoWin:Clean(entitylib.Events.LocalAdded:Connect(function()
						MarkDirty("Respawned")
					end))
				end
	
				while AutoWin.Enabled do
					local DeltaTime: number = task.wait()
					if not AutoWin.Enabled then
						break
					end
					local Now: number = os.clock()
					local Success, Error = xpcall(Step, debug.traceback, Now, DeltaTime)
					if not Success then
						Fault("step failed", tostring(Error))
						Brain.errors = if Now - (Brain.erroredAt or -math.huge) < Tuning.ErrorWindow then (Brain.errors or 0) + 1 else 1
						Brain.erroredAt = Now
						if Brain.errors >= 2 then
							Motion.leg, Motion.commit, Motion.glide, Motion.orbit, Motion.breaking, Motion.pillar, Motion.sky, Motion.barricade, Motion.aerial = nil, nil, nil, nil, nil, nil, nil, nil, nil
							Leap.Stop()
							Flight.Stop()
							Flight.Claim(false)
							AutoWin.Climb = nil
							pcall(Agent.Invalidate, Agent, "Recovering from an error")
						end
						if Brain.errors >= Tuning.ErrorBurst and Brain.goal then
							Brain.errors = 0
							pcall(Fail, Brain.goal, Now, "Kept erroring, dropped it to recover")
						end
					end
					Success, Error = xpcall(Gait.Step, debug.traceback, DeltaTime)
					if not Success then
						Fault("walk animation failed", tostring(Error))
					end
				end
			else
				local awake = vape.Modules['Anti-AFK']
				if Extra.AwakeOwned and awake and awake.Enabled then awake:Toggle() end
				Extra.AwakeOwned = false
				Gait.Release()
				Leap.Stop()
				Flight.Stop()
				Flight.Claim(false)
				if Agent then
					Agent:Destroy()
				end
				if Routing then
					CancelRoute()
				end
				HideBlocks()
				table.clear(PlacedMemo)
				if Brain then
					Brain.goal, Brain.epoch = nil, Brain.epoch + 1
				end
				AutoWin.Brain, AutoWin.Agent, AutoWin.World, AutoWin.Motion, AutoWin.Climb = nil, nil, nil, nil, nil
			end
		end,
		Tooltip = 'Plays the match for you'
	})
	
	Boost = AutoWin:CreateSlider({
		Name = "Move boost",
		Min = 2,
		Max = 40,
		Default = 2,
		Suffix = function(Val: number)
			return Val == 1 and "stud" or "studs"
		end,
		Tooltip = 'Extra walk speed while travelling'
	})
	FlyTime = AutoWin:CreateSlider({
		Name = "Fly time",
		Min = 0,
		Max = 2,
		Default = 1.75,
		Decimal = 100,
		Suffix = function(Val: number)
			return Val == 1 and "second" or "seconds"
		end,
		Tooltip = 'How long it flies over a gap before bridging instead'
	})
	Health = AutoWin:CreateSlider({
		Name = "Health",
		Min = 1,
		Max = 100,
		Default = 40,
		Suffix = "%",
		Tooltip = 'Retreats below this health'
	})
	Recover = AutoWin:CreateSlider({
		Name = "Recover health",
		Min = 1,
		Max = 100,
		Default = 70,
		Suffix = "%",
		Tooltip = 'Health to reach before it stops retreating'
	})
	StrafeRange = AutoWin:CreateSlider({
		Name = "Strafe range",
		Min = 1,
		Max = 30,
		Default = 18,
		Suffix = function(Val: number)
			return Val == 1 and "stud" or "studs"
		end,
		Tooltip = "Distance kept while circling an opponent"
	})
	DefendRange = AutoWin:CreateSlider({
		Name = "Defend range",
		Min = 0,
		Max = 100,
		Default = 40,
		Suffix = function(Val: number)
			return Val == 1 and "stud" or "studs"
		end,
		Tooltip = 'Enemies this close to a bed count as its defenders, or as intruders at yours'
	})
	Reserve = AutoWin:CreateSlider({
		Name = "Block reserve",
		Min = 0,
		Max = 32,
		Default = 8,
		Tooltip = 'Blocks kept aside for clutching'
	})
	Settings.TargetRate = AutoWin:CreateSlider({
		Name = "Target Recheck Rate",
		Min = 0.5,
		Max = 5,
		Default = 1.5,
		Decimal = 10,
		Suffix = function(Val: number)
			return Val == 1 and "second" or "seconds"
		end,
		Tooltip = 'Time between full rechecks'
	})
	Settings.CombatRate = AutoWin:CreateSlider({
		Name = "Combat Update Rate",
		Min = 0.1,
		Max = 1,
		Default = 0.4,
		Decimal = 100,
		Suffix = function(Val: number)
			return Val == 1 and "second" or "seconds"
		end,
		Tooltip = 'Time between swings when Killaura is off'
	})
	Settings.BedRate = AutoWin:CreateSlider({
		Name = "Bed Update Rate",
		Min = 0.05,
		Max = 1,
		Default = 0.1,
		Decimal = 100,
		Suffix = function(Val: number)
			return Val == 1 and "second" or "seconds"
		end,
		Tooltip = 'Time between hits on a bed'
	})
	BreakBed = AutoWin:CreateToggle({
		Name = "Break bed",
		Default = true,
		Tooltip = 'Breaks the bed when it gets there'
	})
	Settings.BedTower = AutoWin:CreateToggle({
		Name = "Bed Tower",
		Default = true,
		Tooltip = 'Builds a pillar next to a bed that is too high to break from the ground'
	})
	CoverBed = AutoWin:CreateToggle({
		Name = "Cover bed",
		Default = true,
		Tooltip = 'Covers your bed\'s open sides with blocks'
	})
	AerialFight = AutoWin:CreateToggle({
		Name = "Aerial fight",
		Default = true,
		Tooltip = 'Fights from above and behind, outside the target\'s reach'
	})
	LongJump = {Enabled = false}
	SkyTravel = AutoWin:CreateToggle({
		Name = "Sky travel",
		Default = true,
		Tooltip = 'Flies to distant targets while avoiding flags and fall damage'
	})
	Speedrun = AutoWin:CreateToggle({
		Name = "Speedrun",
		Default = true,
		Tooltip = 'Rushes enemy beds before anything else'
	})
	Settings.BuyBow = AutoWin:CreateToggle({
		Name = "Buy Bow & Arrows",
		Default = true,
		Tooltip = 'Buys a bow and arrows with spare iron'
	})
	Debug = AutoWin:CreateToggle({
		Name = "Debug",
		Tooltip = 'Logs what it does'
	})
	Extra.SmoothToggle = AutoWin:CreateToggle({
		Name = 'Smooth',
		Default = true,
		Tooltip = 'Smooths its movement and turns you where you are going'
	})
	Extra.ShowStatus = AutoWin:CreateToggle({
		Name = 'Show status',
		Default = true,
		Function = function(callback)
			if not AutoWin.Enabled then return end
			if callback then Extra.OpenStatus() else Extra.CloseStatus() end
		end,
		Tooltip = 'Shows what it is doing at the top of the screen'
	})
	Extra.Requeue = AutoWin:CreateToggle({
		Name = 'Requeue',
		Default = true,
		Tooltip = 'Queues for the next match when one ends'
	})
	Extra.ResumeInLobby = AutoWin:CreateToggle({
		Name = 'Resume in lobby',
		Default = true,
		Function = function()
			if AutoWin.Enabled then Extra.WriteState(true) end
		end,
		Tooltip = 'Keeps queueing when you return to the lobby'
	})
	Extra.KeepAwake = AutoWin:CreateToggle({
		Name = 'Keep awake',
		Default = true,
		Tooltip = 'Stops you being kicked for being idle while it runs'
	})
end)

