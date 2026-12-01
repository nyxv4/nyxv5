run(function()
	local Entity = entitylib
	local CollectionService = collectionService
	local LocalPlayer = lplr
	local RunService = runService
	local Camera = gameCamera
	local Players = playersService

	local AutoHalloween
	local Event
	local Class
	local Pick
	local Fight
	local Archery
	local Debug

	local PathfindingService: PathfindingService = cloneref(game:GetService("PathfindingService"))
	local Planar: Vector3 = Vector3.new(1, 0, 1)

	local Queues = {
		halloween_event = "Marrow",
		halloween_2025_event_pve = "Arachne"
	}

	local Classes = {
		Nazar = "nazar",
		Silas = "rebellion_leader",
		Kaida = "summoner",
		["Death Adder"] = "sorcerer",
		Melody = "melody"
	}

	local Brain = {Token = 0, Scene = nil, Assets = nil, Found = {}, Dug = {}, Gate = 0, Hold = 0, Bridge = false, Health = 100, Warned = 0}
	local Walk = {Dir = Vector3.zero, Jump = false, Active = false, Bound = false, Costs = nil, Bunny = false}
	local Combat = {Bow = false, NPCs = false, Heal = false, Owned = false, Original = {}, Saved = {}}
	local SceneCombat = {
		halloween_obby = "none",
		skeleton_boss = "bow",
		halloween_2025_stage_2 = "both",
		halloween_2024_stage_3 = "both"
	}
	local Tuning = {
		Killaura = {["AFK check"] = false, ["Swing only"] = false, ["Limit to items"] = false, ["Require mouse down"] = false, ["GUI check"] = false, ["Max angle"] = 360},
		ProjectileAura = {["AFK check"] = false}
	}
	local Handlers: {[string]: (number, Instance) -> ()} = {}

	local Course = {
		Start = "-21, 13, 55, -11, 12, 55, -1, 10, 55, 4, 14, 55, 9, 10, 55, 14, 14, 55, 19, 8, 55, 24, 13, 54, 29, 7, 54, 34, 12, 54, 41, 12, 54, 51, 12, 55, 60, 8, 53",
		Bridge = "206, 15, 50, 216, 21, 50, 221, 16, 50, 225, 21, 48, 228, 17, 44, 231, 22, 40, 234, 17, 36, 241, 18, 29, 249, 22, 28, 259, 19, 29, 268, 17, 28, 277, 17, 27, 285, 17, 27, 295, 20, 27, 305, 17, 26",
		Finish = "320, 21, 28, 330, 21, 30, 340, 21, 32, 347, 21, 34, 353, 26, 41, 356, 21, 45, 359, 26, 49, 363, 21, 50, 374, 26, 51, 384, 30, 52, 389, 23, 52, 394, 28, 53, 404, 27, 53, 409, 32, 54, 418, 30, 54, 425, 31, 49, 428, 35, 46, 432, 38, 42, 441, 37, 38, 451, 37, 37, 456, 42, 36, 463, 45, 32, 467, 50, 29, 474, 52, 22, 478, 47, 21, 483, 52, 21, 488, 48, 19, 497, 49, 14, 506, 49, 10, 515, 47, 12, 524, 47, 12, 534, 46, 15, 540, 46, 14, 547, 46, 14, 552, 48, 11, 560, 46, 16, 561, 50, 21, 562, 40, 26, 561, 45, 30, 559, 41, 35, 555, 39, 44, 552, 39, 54, 552, 42, 59, 558, 41, 66, 567, 46, 71, 576, 45, 75, 582, 48, 81, 593, 51, 81, 598, 47, 81, 603, 52, 81, 608, 47, 81, 613, 52, 82, 619, 48, 82, 624, 56, 85, 630, 60, 93, 636, 64, 100, 638, 60, 104, 636, 64, 109, 634, 67, 118, 634, 62, 123, 635, 67, 128, 638, 69, 138, 640, 73, 142, 649, 75, 146, 654, 71, 147, 661, 69, 152, 664, 69, 160, 667, 69, 168, 673, 74, 176, 676, 69, 181, 678, 74, 185, 680, 69, 190, 682, 74, 195, 684, 69, 199, 685, 74, 204, 686, 69, 209"
	}

	local function Unpack(Text: string): {Vector3}
		local Numbers = {}
		for Number in string.gmatch(Text, "%-?%d+") do
			table.insert(Numbers, tonumber(Number))
		end
		local List = {}
		for i: number = 1, #Numbers - 2, 3 do
			table.insert(List, Vector3.new(Numbers[i], Numbers[i + 1], Numbers[i + 2]))
		end
		return List
	end

	local function GetRoot(): BasePart?
		if Entity.isAlive and Entity.character and Entity.character.RootPart then
			return Entity.character.RootPart
		end
		return nil
	end

	local function GetHumanoid(): Humanoid?
		return Entity.isAlive and Entity.character and Entity.character.Humanoid or nil
	end

	local function Log(Message: string)
		if Debug and Debug.Enabled then
			print(`[AutoHalloween] {Message}`)
			pcall(appendfile, "halloween-log.txt", `{os.date("%H:%M:%S")} {Message}\n`)
		end
	end

	local function Current(Token: number): boolean
		return AutoHalloween.Enabled and Token == Brain.Token
	end

	local function Describe(Item: Instance, Root: Instance): string
		local Parts = {`{Item:GetFullName():sub(#Root:GetFullName() + 2)} [{Item.ClassName}]`}
		if Item:IsA("BasePart") then
			local Position: Vector3 = Item.Position
			local Size: Vector3 = Item.Size
			table.insert(Parts, `at {math.floor(Position.X * 10) / 10},{math.floor(Position.Y * 10) / 10},{math.floor(Position.Z * 10) / 10}`)
			table.insert(Parts, `sz {math.floor(Size.X * 10) / 10},{math.floor(Size.Y * 10) / 10},{math.floor(Size.Z * 10) / 10}`)
			table.insert(Parts, `cc {Item.CanCollide} tr {math.floor(Item.Transparency * 100) / 100}`)
		end
		for Key, Value in Item:GetAttributes() do
			table.insert(Parts, `@{Key}={tostring(Value)}`)
		end
		local Tags = CollectionService:GetTags(Item)
		if #Tags > 0 then
			table.insert(Parts, `#{table.concat(Tags, ",")}`)
		end
		if Item:IsA("ProximityPrompt") then
			table.insert(Parts, `prompt {Item.ActionText} hold {Item.HoldDuration}`)
		end
		return table.concat(Parts, " ")
	end

	local function DumpTree(Root: Instance?, File: string, Summary: boolean?)
		if not Root or not (Debug and Debug.Enabled) then
			return
		end
		local Lines = {}
		for _, Item in Root:GetDescendants() do
			if not Summary or Item:IsA("Folder") or Item:IsA("Model") or Item:IsA("ProximityPrompt") or #CollectionService:GetTags(Item) > 0 or next(Item:GetAttributes()) ~= nil then
				table.insert(Lines, Describe(Item, Root))
			end
			if #Lines >= 3000 then
				break
			end
		end
		pcall(writefile, File, table.concat(Lines, "\n"))
		Log(`dump {File}: {#Lines} lines`)
	end

	local function Mode(): string?
		if Event.Value == "Marrow's Madness" then
			return "Marrow"
		elseif Event.Value == "Arachne's Lair" then
			return "Arachne"
		end
		return Queues[store.queueType]
	end

	local function Planarize(Vec: Vector3): Vector3
		return Vec * Planar
	end

	function Walk.Bind()
		if Walk.Bound then
			return
		end
		Walk.Bound = true
		RunService:BindToRenderStep("AutoHalloweenMove", Enum.RenderPriority.Last.Value + 5, function()
			local Humanoid: Humanoid? = GetHumanoid()
			if not Humanoid or not Walk.Active then
				return
			end
			Humanoid:Move(Walk.Dir, false)
			if Walk.Jump then
				Walk.Jump = false
				Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end)
	end

	function Walk.Unbind()
		if Walk.Bound then
			Walk.Bound = false
			pcall(function()
				RunService:UnbindFromRenderStep("AutoHalloweenMove")
			end)
		end
		Walk.Active, Walk.Dir, Walk.Jump, Walk.Bunny = false, Vector3.zero, false, false
	end

	function Walk.Stop()
		Walk.Dir, Walk.Jump, Walk.Active = Vector3.zero, false, false
		local Humanoid: Humanoid? = GetHumanoid()
		if Humanoid then
			Humanoid:Move(Vector3.zero, false)
		end
	end

	function Walk.Plan(From: Vector3, To: Vector3, Radius: number?): ({PathWaypoint}?, string)
		local Path = PathfindingService:CreatePath({AgentRadius = Radius or 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 5, Costs = Walk.Costs})
		local Success, Err = pcall(function()
			Path:ComputeAsync(From, To)
		end)
		if not Success then
			return nil, tostring(Err)
		end
		if Path.Status ~= Enum.PathStatus.Success then
			return nil, tostring(Path.Status)
		end
		return Path:GetWaypoints(), "ok"
	end

	function Walk.To(Target: Vector3, Radius: number, Timeout: number, Token: number, Abort: (() -> boolean)?, Vertical: number?): (boolean, string)
		Walk.Bind()
		local Started: number = os.clock()
		local Waypoints: {PathWaypoint} = {}
		local Index: number = 2
		local Replan: number = 0
		local Jumped: {[number]: boolean} = {}
		local Root: BasePart? = GetRoot()
		local Anchor: Vector3 = Root and Root.Position or Vector3.zero
		local Moved: number = os.clock()
		local Faults: number = 0
		local Skipped: number = 0
		local Result: string = "timeout"
		Walk.Active = true
		while os.clock() - Started < Timeout do
			if not Current(Token) then
				Result = "cancel"
				break
			end
			Root = GetRoot()
			if not Root then
				Result = "dead"
				break
			end
			if Abort and Abort() then
				Result = "abort"
				break
			end
			local Position: Vector3 = Root.Position
			if Planarize(Target - Position).Magnitude <= Radius and math.abs(Target.Y - Position.Y) <= (Vertical or 9) then
				Result = "arrived"
				break
			end
			if #Waypoints == 0 or os.clock() >= Replan then
				local Planned, Reason = Walk.Plan(Position, Target, Faults >= 2 and 1.2 or 2)
				if Planned and #Planned > 1 then
					Waypoints, Index, Jumped = Planned, 2, {}
				else
					Waypoints = {}
					Faults += 1
					if Faults >= 5 then
						Result = `nopath {Reason}`
						break
					end
				end
				Replan = os.clock() + (#Waypoints > 0 and 4 or 1)
			end
			local Waypoint: PathWaypoint? = Waypoints[Index]
			if Waypoint then
				local Flat: Vector3 = Planarize(Waypoint.Position - Position)
				if Flat.Magnitude < 3 and math.abs(Waypoint.Position.Y - Position.Y) < 7 then
					Index += 1
				else
					Walk.Dir = Flat.Magnitude > 0.01 and Flat.Unit or Vector3.zero
					if Walk.Bunny and Flat.Magnitude > 7 then
						local Body: Humanoid? = GetHumanoid()
						if Body and Body.FloorMaterial ~= Enum.Material.Air and os.clock() - Skipped > 0.45 then
							Skipped = os.clock()
							Walk.Jump = true
						end
					end
					if Waypoint.Action == Enum.PathWaypointAction.Jump and Flat.Magnitude < 6 and not Jumped[Index] then
						Jumped[Index] = true
						Walk.Jump = true
					end
				end
			else
				local Flat: Vector3 = Planarize(Target - Position)
				Walk.Dir = Flat.Magnitude > 0.01 and Flat.Unit or Vector3.zero
				Waypoints = {}
			end
			if (Position - Anchor).Magnitude > 1.2 then
				Anchor, Moved = Position, os.clock()
			elseif os.clock() - Moved > 1.1 then
				Walk.Jump = true
				Moved = os.clock()
				Faults += 1
				if Faults % 2 == 0 then
					Replan = 0
				end
			end
			task.wait()
		end
		Walk.Stop()
		return Result == "arrived", Result
	end

	function Walk.Hop(Goal: Vector3, Scene: Instance, Token: number): (boolean, string)
		local Root: BasePart? = GetRoot()
		if not Root then
			return false, "dead"
		end
		local Origin: Vector3 = Root.Position
		local Heading: Vector3 = Planarize(Goal - Origin)
		if Heading.Magnitude < 1 then
			return false, "here"
		end
		Heading = Heading.Unit
		local Candidates = {}
		for _, Item in Scene:GetDescendants() do
			if Item:IsA("BasePart") and Item.CanCollide and Item.Size.Y < 40 and Item.Size.X > 3 and Item.Size.Z > 3 then
				local Top: Vector3 = Item.Position + Vector3.new(0, Item.Size.Y / 2 + 3, 0)
				local Ahead: number = Planarize(Top - Origin):Dot(Heading)
				if Ahead > 12 and Ahead < 150 and math.abs(Top.Y - Origin.Y) < 30 then
					table.insert(Candidates, {Top = Top, Left = Planarize(Goal - Top).Magnitude})
				end
			end
		end
		table.sort(Candidates, function(A, B)
			return A.Left < B.Left
		end)
		for i: number = 1, math.min(#Candidates, 10) do
			if not Current(Token) then
				return false, "cancel"
			end
			local Planned = Walk.Plan(Origin, Candidates[i].Top)
			if Planned and #Planned > 1 then
				local Reached, Reason = Walk.To(Candidates[i].Top, 5, 30, Token, nil, 10)
				return Reached, `hop {Reason}`
			end
		end
		return false, `no hop in {#Candidates}`
	end

	local function Nudge(Root: BasePart, Target: Vector3)
		local Gap: Vector3 = Planarize(Target - Root.Position)
		local Spot: Vector3 = Target
		if Gap.Magnitude > 24 then
			Spot = Vector3.new(Root.Position.X + Gap.Unit.X * 24, Target.Y, Root.Position.Z + Gap.Unit.Z * 24)
		end
		Root.CFrame = CFrame.new(Spot + Vector3.new(0, 2, 0))
		Root.AssemblyLinearVelocity = Vector3.zero
	end

	function Walk.Follow(Route: {Vector3}, First: number, Token: number, Limit: number, Recover: boolean?, Radius: number?, Evade: ((BasePart, Vector3, Vector3) -> boolean)?): (boolean, number, string)
		Walk.Bind()
		Walk.Active = true
		local Index: number = First
		local Started: number = os.clock()
		local Anchor: Vector3 = Vector3.zero
		local Moved: number = os.clock()
		local Report: number = 0
		local Hopped: number = 0
		local Recoveries: number = 0
		local Reach: number = Radius or 4.5
		local Result: string = "timeout"
		while Current(Token) and os.clock() - Started < Limit do
			local Root: BasePart? = GetRoot()
			local Humanoid: Humanoid? = GetHumanoid()
			if not Root or not Humanoid then
				Result = "dead"
				break
			end
			local Position: Vector3 = Root.Position
			while Index <= #Route and Planarize(Route[Index] - Position).Magnitude < Reach do
				Index += 1
			end
			if Index > #Route then
				Result = "done"
				break
			end
			local Flat: Vector3 = Planarize(Route[Index] - Position)
			if Evade and Evade(Root, Position, Flat.Unit) then
				Walk.Dir = Vector3.zero
				Anchor, Moved = Root.Position, os.clock()
				task.wait()
				continue
			end
			Walk.Dir = Flat.Unit
			if Humanoid.FloorMaterial ~= Enum.Material.Air and os.clock() - Hopped > 0.45 then
				Hopped = os.clock()
				Walk.Jump = true
			end
			if Recover and Recoveries < 14 and Humanoid.Health > 0 and (Position.Y < Route[Index].Y - 18 or Root.AssemblyLinearVelocity.Y < -58 and Position.Y < Route[Index].Y - 10) then
				Recoveries += 1
				Nudge(Root, Route[Index])
				Anchor, Moved = Root.Position, os.clock()
				Log(`recover fall {Index}/{#Route}`)
			end
			if os.clock() - Report > 3 then
				Report = os.clock()
				Log(`follow {Index}/{#Route} at {math.floor(Position.X)},{math.floor(Position.Y)},{math.floor(Position.Z)} hp {math.floor(Humanoid.Health)}`)
			end
			if Planarize(Position - Anchor).Magnitude > 2.5 then
				Anchor, Moved = Position, os.clock()
			elseif Recover and Recoveries < 14 and Humanoid.Health > 0 and os.clock() - Moved > 1.6 then
				Recoveries += 1
				Nudge(Root, Route[Index])
				Anchor, Moved = Root.Position, os.clock()
				Log(`recover stuck {Index}/{#Route}`)
			elseif os.clock() - Moved > 3 then
				Result = "stuck"
				Log(`stuck ws {Humanoid.WalkSpeed} md {Humanoid.MoveDirection.Magnitude} state {tostring(Humanoid:GetState())} plat {tostring(Humanoid.PlatformStand)} sit {tostring(Humanoid.Sit)} vel {math.floor(Root.AssemblyLinearVelocity.Magnitude)} anch {tostring(Root.Anchored)} dir {Walk.Dir.Magnitude}`)
				break
			end
			task.wait()
		end
		Walk.Stop()
		return Result == "done", Index, Result
	end

	local function Nearest(Route: {Vector3}, Position: Vector3): number
		local Best: number = 1
		local Distance: number = math.huge
		for i: number, Point: Vector3 in Route do
			local Gap: number = Planarize(Point - Position).Magnitude
			if Gap < Distance then
				Best, Distance = i, Gap
			end
		end
		return Best
	end

	local function Travel(Target: Vector3, Radius: number, Limit: number, Token: number, Scene: Instance, Vertical: number?, Abort: (() -> boolean)?): boolean
		local Started: number = os.clock()
		local Failed: number = 0
		while Current(Token) and os.clock() - Started < Limit do
			local Reached, Reason = Walk.To(Target, Radius, 25, Token, Abort, Vertical)
			if Reached then
				return true
			end
			if Reason == "dead" or Reason == "cancel" or Reason == "abort" then
				return false
			end
			Log(`travel {Reason}`)
			local Hopped, HopReason = Walk.Hop(Target, Scene, Token)
			if not Hopped then
				Log(`hop {HopReason}`)
				Failed += 1
				if Failed >= 2 then
					return false
				end
				task.wait(0.5)
			end
		end
		return false
	end

	function Combat.Tune()
		for Name, Wanted in Tuning do
			local Module = vape.Modules[Name]
			local Options = Module and Module.Options
			if Options then
				for Option, Value in Wanted do
					local Component = Options[Option]
					if Component and type(Value) == "boolean" and Component.Enabled ~= nil and Component.Enabled ~= Value then
						if Combat.Saved[Component] == nil then
							Combat.Saved[Component] = Component.Enabled
						end
						Component:Toggle()
						Log(`tuned {Name} {Option} {tostring(Value)}`)
					elseif Component and type(Value) == "number" and Component.Value ~= nil and Component.Value ~= Value then
						if Combat.Saved[Component] == nil then
							Combat.Saved[Component] = Component.Value
						end
						Component:SetValue(Value)
						Log(`tuned {Name} {Option} {Value}`)
					end
				end
			end
		end
	end

	function Combat.Untune()
		for Component, Original in Combat.Saved do
			if type(Original) == "boolean" then
				if Component.Enabled ~= Original then
					Component:Toggle()
				end
			else
				Component:SetValue(Original)
			end
		end
		table.clear(Combat.Saved)
	end

	function Combat.Own()
		if Combat.Owned then
			return
		end
		Combat.Owned = true
		for _, Name in {"Killaura", "ProjectileAura"} do
			local Module = vape.Modules[Name]
			if Module then
				Combat.Original[Name] = Module.Enabled
				if Module.Enabled then
					Module:Toggle()
					Log(`auto disabled {Name}`)
				end
			end
		end
	end

	function Combat.Ensure()
		if not Fight.Enabled or not Mode() then
			return
		end
		Combat.Own()
		local Style: string = SceneCombat[Brain.Scene or ""] or "melee"
		local Melee: boolean = Style == "melee" or Style == "both"
		local Bow: boolean = (Style == "bow" or Style == "both") and Archery.Enabled
		local Aura = vape.Modules.Killaura
		if Aura and Aura.Enabled ~= Melee then
			Aura:Toggle()
			Log(`built-in killaura {Melee and "on" or "off"} for {tostring(Brain.Scene)}`)
		end
		if Bow then
			Combat.Shoot()
		elseif Combat.Bow or Combat.NPCs then
			Combat.Unshoot()
			Log(`built-in projectileaura off for {tostring(Brain.Scene)}`)
		end
		Combat.Tune()
		local Consume = vape.Modules.AutoConsume
		if Consume and not Consume.Enabled then
			Combat.Heal = true
			Consume:Toggle()
			Log("enabled AutoConsume")
		end
	end

	function Combat.Release()
		Combat.Unshoot()
		Combat.Untune()
		for Name, Original in Combat.Original do
			local Module = vape.Modules[Name]
			if Module and Module.Enabled ~= Original then
				Module:Toggle()
			end
		end
		table.clear(Combat.Original)
		Combat.Owned = false
		local Consume = vape.Modules.AutoConsume
		if Combat.Heal and Consume and Consume.Enabled then
			Consume:Toggle()
		end
		Combat.Heal = false
	end

	function Combat.Shoot()
		local Aura = vape.Modules.ProjectileAura
		if not Aura then
			return
		end
		local Targets = Aura.Options and Aura.Options.Targets
		if Targets and Targets.NPCs and not Targets.NPCs.Enabled then
			Targets.NPCs:Toggle()
			Combat.NPCs = true
		end
		if not Aura.Enabled then
			Aura:Toggle()
			Combat.Bow = true
		end
	end

	function Combat.Unshoot()
		local Aura = vape.Modules.ProjectileAura
		if not Aura then
			return
		end
		if Combat.Bow and Aura.Enabled then
			Aura:Toggle()
		end
		local Targets = Aura.Options and Aura.Options.Targets
		if Combat.NPCs and Targets and Targets.NPCs and Targets.NPCs.Enabled then
			Targets.NPCs:Toggle()
		end
		Combat.Bow, Combat.NPCs = false, false
	end

	local function Quiet()
		for _, Name in {"Speed", "Fly", "InfiniteFly", "AutoMiner", "Breaker"} do
			local Other = vape.Modules[Name] or vape.Kits and vape.Kits.Modules[Name]
			if Other and Other.Enabled then
				Other:Toggle()
				Log(`disabled {Name}`)
			end
		end
	end

	local function GetGraveyardRemote(Name: string)
		return bedwars.Client:GetNamespace("HalloweenGraveyard"):Get(Name)
	end

	local function SymbolSet(Text: string?): string
		local List = {}
		for Symbol in string.gmatch(Text or "", "[^,%s]+") do
			table.insert(List, Symbol)
		end
		table.sort(List)
		return table.concat(List, ",")
	end

	local function PartPosition(Object: Instance?): Vector3?
		if not Object then
			return nil
		end
		if Object:IsA("BasePart") then
			return Object.Position
		elseif Object:IsA("Model") then
			return Object:GetPivot().Position
		end
		return nil
	end

	local function GroundAt(Position: Vector3): Vector3
		local Params = RaycastParams.new()
		Params.FilterType = Enum.RaycastFilterType.Exclude
		Params.FilterDescendantsInstances = {Camera, LocalPlayer.Character}
		local Hit = workspace:Raycast(Position + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), Params)
		return Hit and Hit.Position + Vector3.new(0, 3, 0) or Position
	end

	local function FloorBelow(Position: Vector3, Height: number?): Vector3
		local Params = RaycastParams.new()
		Params.FilterType = Enum.RaycastFilterType.Exclude
		Params.FilterDescendantsInstances = {Camera, LocalPlayer.Character}
		local Hit = workspace:Raycast(Position, Vector3.new(0, -(Height or 80), 0), Params)
		return Hit and Hit.Position + Vector3.new(0, 3, 0) or Position
	end

	local function PromptPosition(Prompt: ProximityPrompt): Vector3?
		local Parent: Instance? = Prompt.Parent
		if Parent and Parent:IsA("Attachment") then
			return Parent.WorldPosition
		end
		while Parent and not Parent:IsA("BasePart") do
			Parent = Parent.Parent
		end
		return Parent and Parent.Position
	end

	local function OpenGate(Namespace: string, Button: BasePart?, Token: number)
		local Remotes = bedwars.Client:GetNamespace(Namespace)
		local GateOpened: boolean = false
		local Requests: number = 0
		AutoHalloween:Clean(Remotes:Get("GateOpenSuccess"):Connect(function()
			GateOpened = true
		end))
		while Current(Token) and Button and not GateOpened and Requests < 3 do
			local Reached = Walk.To(GroundAt(Button.Position), 5, 60, Token, function()
				return GateOpened
			end)
			if Reached and Current(Token) then
				Remotes:Get("GateOpenRequest"):SendToServer()
				Requests += 1
				Log("gate requested")
				local Waited: number = os.clock()
				while Current(Token) and not GateOpened and os.clock() - Waited < 5 do
					task.wait(0.2)
				end
			else
				task.wait(1)
			end
		end
	end

	Handlers.halloween_graveyard_2023 = function(Token: number, Assets: Instance)
		local Scene = Assets:FindFirstChild("Assets")
		if not Scene then
			return
		end
		local Remotes = bedwars.Client:GetNamespace("HalloweenGraveyard2023")
		local Button = Scene:FindFirstChild("GateButton") and Scene.GateButton:FindFirstChild("Button")
		local Solved: boolean = false
		local Found: number = 0
		AutoHalloween:Clean(Remotes:Get("PuzzleSolved"):Connect(function()
			Solved = true
			Log("altar solved")
		end))
		AutoHalloween:Clean(Remotes:Get("CandleDiscovered"):Connect(function(Data)
			Found = type(Data) == "table" and Data.candleCount or Found + 1
			Log(`candle discovered {Found}`)
		end))
		OpenGate("HalloweenGraveyard2023", Button, Token)
		task.wait(3)

		local Altar = Scene:FindFirstChild("Altar")
		if not Altar or not Altar:FindFirstChild("Candles") or not Altar:FindFirstChild("Points") then
			return
		end
		local Candles = Altar.Candles
		local Points = Altar.Points:GetChildren()

		local function Wrong(Point: Instance): boolean
			return Point:GetAttribute("CandleColor") ~= Point:GetAttribute("Color")
		end

		local function Collected(): number
			local Count: number = 0
			for _, Candle in Candles:GetChildren() do
				if Candle:GetAttribute("Collected") == true then
					Count += 1
				end
			end
			return Count
		end

		local Visited = {}
		Walk.Bunny = true
		while Current(Token) and not Solved do
			local Root = GetRoot()
			if not Root then
				task.wait(0.5)
				continue
			end
			local Pending = {}
			if Collected() < #Points then
				for _, Candle in Candles:GetChildren() do
					if Candle:GetAttribute("Collected") ~= true and os.clock() - (Visited[Candle] or -math.huge) > 25 then
						table.insert(Pending, Candle)
					end
				end
			end
			if #Pending > 0 then
				table.sort(Pending, function(A, B)
					local PositionA, PositionB = PartPosition(A), PartPosition(B)
					return PositionA and PositionB and (PositionA - Root.Position).Magnitude < (PositionB - Root.Position).Magnitude or false
				end)
				local Candle = Pending[1]
				Visited[Candle] = os.clock()
				local Position = PartPosition(Candle)
				if Position then
					Log(`candle at {math.floor(Position.X)},{math.floor(Position.Y)},{math.floor(Position.Z)}, collected {Collected()}/{#Points}`)
					local Prompt = Candle:FindFirstChildWhichIsA("ProximityPrompt", true)
					local Fired: number = 0
					local Reached: boolean = Travel(GroundAt(Position), 4, 18, Token, Assets, 14, function()
						if Collected() >= #Points or Candle:GetAttribute("Collected") == true then
							return true
						end
						local Body = GetRoot()
						if Prompt and Body and (Position - Body.Position).Magnitude <= 10.5 and os.clock() - Fired > 0.4 then
							Fired = os.clock()
							pcall(fireproximityprompt, Prompt)
						end
						return false
					end)
					local Body = GetRoot()
					for _ = 1, 4 do
						if not Prompt or not Body or Candle:GetAttribute("Collected") == true or (Position - Body.Position).Magnitude > 11.5 then
							break
						end
						pcall(fireproximityprompt, Prompt)
						task.wait(0.4)
					end
					if Candle:GetAttribute("Collected") == true then
						Log("candle collected by us")
					elseif not Reached then
						Visited[Candle] = os.clock() + 70
					end
					task.wait(0.4)
				end
				continue
			end
			local Target: Instance?
			local Candle: Instance?
			for _, Point in Points do
				if Wrong(Point) then
					for _, Item in Candles:GetChildren() do
						if tostring(Item:GetAttribute("AltarPoint")) == Point.Name then
							Target, Candle = Point, Item
							break
						end
					end
					if Target then
						break
					end
				end
			end
			if Target and Candle then
				local Prompt = Candle:FindFirstChildWhichIsA("ProximityPrompt", true)
				local Position = PartPosition(Candle)
				if Prompt and Position and Travel(GroundAt(Position), 7, 60, Token, Assets, 14) then
					Log(`point {Target.Name} wants {tostring(Target:GetAttribute("Color"))} has {tostring(Target:GetAttribute("CandleColor"))}`)
					for _ = 1, 9 do
						if not Current(Token) or not Wrong(Target) then
							break
						end
						pcall(fireproximityprompt, Prompt)
						task.wait(0.4)
					end
				else
					task.wait(1)
				end
				continue
			end
			local AllRight: boolean = Collected() >= #Points
			for _, Point in Points do
				AllRight = AllRight and not Wrong(Point)
			end
			local Skull = Altar:FindFirstChild("Model") and Altar.Model:FindFirstChild("Skull")
			local Prayer = Skull and Skull:FindFirstChildWhichIsA("ProximityPrompt")
			local Position = Skull and PartPosition(Skull)
			if AllRight and Prayer and Position and Travel(GroundAt(Position), 6, 90, Token, Assets, 14) then
				Log("praying")
				pcall(fireproximityprompt, Prayer)
				local Waited: number = os.clock()
				while Current(Token) and not Solved and os.clock() - Waited < 5 do
					task.wait(0.3)
				end
			else
				task.wait(1)
			end
		end
		Walk.Bunny = false
	end

	Handlers.halloween_graveyard = function(Token: number, Assets: Instance)
		local Graveyard = Assets:FindFirstChild("Assets")
		if not Graveyard then
			return
		end
		local Button = Graveyard:FindFirstChild("GateButton") and Graveyard.GateButton:FindFirstChild("Button")
		local Clues = {}
		for _, Clue in Graveyard.Clues:GetChildren() do
			local Symbol = Clue:GetAttribute("Symbol")
			if type(Symbol) == "string" and Symbol ~= "" then
				table.insert(Clues, Clue)
			end
		end
		Log(`graveyard: {#Clues} clues`)

		OpenGate("HalloweenGraveyard", Button, Token)

		local Symbols = {}
		for _, Clue in Clues do
			local Symbol: string = Clue:GetAttribute("Symbol")
			if not Symbols[Symbol] and Current(Token) then
				GetGraveyardRemote("FoundClue"):SendToServer(Symbol)
				Symbols[Symbol] = true
				Log(`clue {Symbol}`)
				task.wait(0.3)
			end
		end

		local List = {}
		for Symbol in Symbols do
			table.insert(List, Symbol)
		end
		local Wanted: string = SymbolSet(table.concat(List, ","))
		local Grave
		for _, Candidate in Graveyard.Graveyard:GetChildren() do
			if SymbolSet(Candidate:GetAttribute("Symbols")) == Wanted then
				Grave = Candidate
				break
			end
		end
		if not Grave then
			Log(`no grave matches {Wanted}`)
			return
		end
		Log(`grave {Wanted}`)
		local Dug: boolean = false
		AutoHalloween:Clean(GetGraveyardRemote("GraveDigResult"):Connect(function(Data)
			if type(Data) == "table" and Data.success then
				Dug = true
			end
		end))
		local Spot = PartPosition(Grave)
		local Remote: number = 0
		while Current(Token) and Spot and Grave.Parent and not Dug do
			if Remote < 2 then
				Remote += 1
				GetGraveyardRemote("GraveDigRequest"):SendToServer({grave = Grave})
				Log("dig requested remotely")
				local Waited: number = os.clock()
				while Current(Token) and not Dug and Grave.Parent and os.clock() - Waited < 3 do
					task.wait(0.2)
				end
				continue
			end
			local Reached = Walk.To(GroundAt(Spot), 6, 60, Token)
			if Reached and Current(Token) then
				GetGraveyardRemote("GraveDigRequest"):SendToServer({grave = Grave})
				Log("dig requested")
				task.wait(6)
			else
				task.wait(1)
			end
		end
	end

	Handlers.halloween_maze = function(Token: number, Assets: Instance)
		local Maze = Assets:FindFirstChild("Maze")
		if not Maze then
			return
		end
		local Exit = Maze:FindFirstChild("ExitBlocker")
		local Blocks = {}
		local function Clear()
			for _, Block in Blocks do
				Block:Destroy()
			end
			table.clear(Blocks)
			Walk.Costs = nil
		end
		AutoHalloween:Clean(Clear)
		local function Guard(Radius: number)
			Clear()
			if Radius <= 0 then
				return
			end
			for _, Spot in CollectionService:GetTagged("ActiveMazeBoss") do
				if Spot:IsA("BasePart") and Spot:IsDescendantOf(Assets) then
					local Block = Instance.new("Part")
					Block.Anchored = true
					Block.CanCollide = false
					Block.CanQuery = true
					Block.CanTouch = false
					Block.Transparency = 1
					Block.Size = Vector3.new(Radius * 2, 30, Radius * 2)
					Block.Position = Spot.Position
					local Modifier = Instance.new("PathfindingModifier")
					Modifier.Label = "Trap"
					Modifier.Parent = Block
					Block.Parent = workspace
					table.insert(Blocks, Block)
				end
			end
			Walk.Costs = {Trap = math.huge}
		end
		local function Illuminate()
			local Origin: Vector3 = Maze.PrimaryPart and Maze.PrimaryPart.Position or Maze:GetPivot().Position
			local Send = bedwars.Client:Get("SendFlashlightPositionToServer")
			local Toggle = bedwars.Client:Get("ToggleFlashlight")
			pcall(function()
				Toggle:SendToServer(true)
			end)
			local Target = GroundAt(Vector3.new(Exit.Position.X + 63, Exit.Position.Y - 9, Exit.Position.Z))
			local Start = Vector3.new(-143, -108, -23)
			for _, Radius in {48, 44, 40, 36} do
				Guard(Radius)
				if Walk.Plan(Start, Target) then
					Log(`light guide radius {Radius}`)
					break
				end
			end
			Log(`illuminator origin {math.floor(Origin.X)},{math.floor(Origin.Z)}`)
			local Path = {}
			local Planned: number = 0
			local Sent: number = 0
			while Current(Token) do
				local Lead: Vector3?
				local Gap: number = math.huge
				for _, Player in Players:GetPlayers() do
					local Role = Player:GetAttribute("MazeRole")
					local Body = Player.Character
					local Root = Body and Body:FindFirstChild("HumanoidRootPart")
					local Humanoid = Body and Body:FindFirstChildOfClass("Humanoid")
					if Player ~= LocalPlayer and type(Role) == "string" and Role:find("runner") and Root and Humanoid and Humanoid.Health > 0 then
						local Left: number = Planarize(Target - Root.Position).Magnitude
						if Left < Gap then
							Lead, Gap = Root.Position, Left
						end
					end
				end
				if Lead then
					if os.clock() - Planned > 1.5 then
						Planned = os.clock()
						local Waypoints = Walk.Plan(Lead, Target)
						if not Waypoints then
							local Saved = Walk.Costs
							Walk.Costs = nil
							Waypoints = Walk.Plan(Lead, Target)
							Walk.Costs = Saved
						end
						if Waypoints then
							Path = Waypoints
						end
					end
					local Spot: Vector3 = Lead
					local Nearest: number = 1
					local Best: number = math.huge
					for i: number, Waypoint: PathWaypoint in Path do
						local Away: number = Planarize(Waypoint.Position - Lead).Magnitude
						if Away < Best then
							Nearest, Best = i, Away
						end
					end
					local Travelled: number = 0
					for i: number = Nearest, #Path - 1 do
						Travelled += (Path[i + 1].Position - Path[i].Position).Magnitude
						Spot = Path[i + 1].Position
						if Travelled >= 32 then
							break
						end
					end
					if Gap < 45 then
						Spot = Vector3.new(Exit.Position.X + 17, Exit.Position.Y - 9, Exit.Position.Z)
					end
					Send:SendToServer(Vector2.new(math.clamp((Spot.X - Origin.X) * 0.01, -2.5, 2.5), math.clamp((Spot.Z - Origin.Z) * 0.01, -2.5, 2.5)))
					if os.clock() - Sent > 5 then
						Sent = os.clock()
						Log(`light at {math.floor(Spot.X)},{math.floor(Spot.Z)} lead {math.floor(Lead.X)},{math.floor(Lead.Z)}`)
					end
				end
				task.wait(0.12)
			end
		end
		while Current(Token) do
			local Role = LocalPlayer:GetAttribute("MazeRole")
			if Role == "illuminator" and Exit and GetRoot() then
				Illuminate()
				Clear()
				return
			end
			if type(Role) == "string" and Role:find("runner") and Exit and GetRoot() then
				local Reached: number = 0
				for _, Offset in {27, 63} do
					for _, Radius in {48, 44, 40, 36, 0} do
						Guard(Radius)
						local Root = GetRoot()
						local Target = GroundAt(Vector3.new(Exit.Position.X + Offset, Exit.Position.Y - 9, Exit.Position.Z))
						local Planned = Root and Walk.Plan(Root.Position, Target)
						Log(`maze trap {Radius} exit {Offset}: {Planned and "path" or "no path"}`)
						if Planned then
							local Done, Reason = Walk.To(Target, Offset == 27 and 2.5 or 8, 200, Token)
							Log(`maze trap {Radius} walk: {Reason}`)
							if Done then
								Reached = Offset
								break
							end
							if not Current(Token) then
								Clear()
								return
							end
						end
					end
					if Reached > 0 then
						break
					end
				end
				if Reached == 27 and Current(Token) then
					Walk.Bind()
					Walk.Active = true
					Walk.Dir = Vector3.new(-1, 0, 0)
					task.wait(3)
					Walk.Stop()
					Log("maze finish pushed")
				end
				Clear()
				if Reached > 0 then
					while Current(Token) do
						task.wait(1)
					end
					return
				end
			end
			task.wait(1)
		end
		Clear()
	end

	Handlers.halloween_obby = function(Token: number, Assets: Instance)
		local Remotes = bedwars.Client:GetNamespace("HalloweenObby")
		local Gate = Assets:FindFirstChild("EntryGate")
		local Prompt = Gate and Gate:FindFirstChild("OpenGatePrompt", true)
		local Started: boolean = false
		Brain.Bridge = false
		AutoHalloween:Clean(Remotes:Get("ObbyActivatedScene"):Connect(function()
			Started = true
		end))
		AutoHalloween:Clean(Remotes:Get("BridgeTestSuccess"):Connect(function()
			Brain.Bridge = true
			Log("bridge gates opened")
		end))
		local Entry = Gate and Gate:FindFirstChild("EntryTeleportPoint")
		local function AtEntry(): boolean
			local Root = GetRoot()
			return Root ~= nil and Entry ~= nil and (Root.Position - Entry.Position).Magnitude < 8
		end
		local Pen = {Vector3.new(-132, 56, 58), Vector3.new(-111, 45, 58), Vector3.new(-86, 34, 56), Vector3.new(-70, 27, 54), Vector3.new(-49, 16, 56), Vector3.new(-38, 13, 55)}
		while Current(Token) and Prompt and not Started and not AtEntry() do
			local Body = GetRoot()
			if Body and Body.Position.X < -55 then
				Walk.Follow(Pen, Nearest(Pen, Body.Position), Token, 25)
			end
			local Position = Entry and Entry.Position + Vector3.new(-17, 2, 0) or PartPosition(Prompt.Parent)
			local Reached = Position and Walk.To(Position, 5, 60, Token, function()
				return Started or AtEntry()
			end)
			if Reached and Current(Token) and not AtEntry() then
				Remotes:Get("ActivateObbyScene"):SendToServer()
				Log("obby start requested")
				task.wait(3)
			else
				task.wait(1)
			end
		end

		local Waited: number = os.clock()
		while Current(Token) and Entry and os.clock() - Waited < 45 do
			local Root = GetRoot()
			if Root and (Root.Position - Entry.Position).Magnitude < 25 then
				break
			end
			task.wait(0.3)
		end
		task.wait(5)
		Log("obby run")
		DumpTree(Assets:FindFirstChild("BridgeTestSection"), "halloween-bridge.txt")
		DumpTree(Assets:FindFirstChild("FakeOutParkourSection"), "halloween-fakeout.txt")
		DumpTree(Assets:FindFirstChild("FadingParkourSection"), "halloween-fading.txt")
		DumpTree(Assets:FindFirstChild("WinningRoom"), "halloween-winning.txt")

		local Bridge = Assets:FindFirstChild("BridgeTestSection")
		local Rope = Assets:FindFirstChild("WinningRoom") and Assets.WinningRoom:FindFirstChild("Rope")
		local Start, Approach, Finish = Unpack(Course.Start), Unpack(Course.Bridge), Unpack(Course.Finish)

		local function Rocks(): ({Vector3}, number)
			local Real: {BasePart} = {}
			local Fake: {BasePart} = {}
			local Section = Assets:FindFirstChild("FakeOutParkourSection")
			if not Section then
				return {}, 0
			end
			for _, Item in Section:GetChildren() do
				if Item:IsA("Folder") then
					for _, Rock in Item:GetChildren() do
						if Rock:IsA("BasePart") then
							table.insert(Rock:FindFirstChildWhichIsA("ParticleEmitter") and Fake or Real, Rock)
						end
					end
				elseif Item:IsA("BasePart") and Item.Position.X > 440 and Item.Size.X > 10 then
					table.insert(Real, Item)
				end
			end
			table.sort(Real, function(A, B)
				return A.Position.X < B.Position.X
			end)
			local Nodes: {{Vector3}} = {}
			for _, Rock in Real do
				local Top: Vector3 = Rock.Position + Vector3.new(0, Rock.Size.Y / 2 + 3, 0)
				local X: number, Z: number = math.max(Rock.Size.X / 2 - 2, 0), math.max(Rock.Size.Z / 2 - 2, 0)
				local List = {}
				for _, Step in {{0, 0}, {1, 1}, {-1, 1}, {1, -1}, {-1, -1}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}} do
					table.insert(List, Top + Vector3.new(Step[1] * X, 0, Step[2] * Z))
				end
				table.insert(Nodes, List)
			end
			local function Distance(Point: Vector3): number
				local Nearest: number = math.huge
				for _, Rock in Fake do
					local DX: number = math.max(math.abs(Point.X - Rock.Position.X) - Rock.Size.X / 2, 0)
					local DZ: number = math.max(math.abs(Point.Z - Rock.Position.Z) - Rock.Size.Z / 2, 0)
					Nearest = math.min(Nearest, math.sqrt(DX * DX + DZ * DZ))
				end
				return Nearest
			end
			local function Exposure(From: Vector3, To: Vector3): number
				local Total: number = 0
				local Length: number = Planarize(To - From).Magnitude
				for _, Rock in Fake do
					local Box = {X = {Rock.Position.X - Rock.Size.X / 2 + 1, Rock.Position.X + Rock.Size.X / 2 - 1}, Z = {Rock.Position.Z - Rock.Size.Z / 2 + 1, Rock.Position.Z + Rock.Size.Z / 2 - 1}}
					local Near: number, Far: number = 0, 1
					for _, Axis in {"X", "Z"} do
						local Start: number = From[Axis]
						local Delta: number = To[Axis] - Start
						if math.abs(Delta) < 1e-6 then
							if Start < Box[Axis][1] or Start > Box[Axis][2] then
								Near = 2
							end
						else
							local Enter: number, Leave: number = (Box[Axis][1] - Start) / Delta, (Box[Axis][2] - Start) / Delta
							Near = math.max(Near, math.min(Enter, Leave))
							Far = math.min(Far, math.max(Enter, Leave))
						end
					end
					if Near <= Far then
						Total += (Far - Near) * Length
					end
				end
				return Total
			end
			local function Cost(From: Vector3, To: Vector3): number
				return Planarize(To - From).Magnitude + math.abs(To.Y - From.Y) * 0.5 + Exposure(From, To) * 6 + math.max(0, 6 - Distance(To)) * 8
			end
			local Count: number = #Nodes
			local Costs: {{number}} = {}
			local Paths: {{{Vector3}}} = {}
			for i: number = 1, Count do
				local Entry: {number} = {}
				local Trail: {{Vector3}} = {}
				for n: number, Node: Vector3 in Nodes[i] do
					Entry[n] = math.huge
					Trail[n] = {}
					if i == 1 then
						Entry[n], Trail[n] = math.max(0, 6 - Distance(Node)) * 8, {Node}
					else
						for m: number, Previous: Vector3 in Nodes[i - 1] do
							if Planarize(Node - Previous).Magnitude <= 22 and Costs[i - 1][m] + Cost(Previous, Node) < Entry[n] then
								Entry[n] = Costs[i - 1][m] + Cost(Previous, Node)
								Trail[n] = table.clone(Paths[i - 1][m])
								table.insert(Trail[n], Node)
							end
						end
					end
				end
				local Settled: {number} = table.clone(Entry)
				local Routes: {{Vector3}} = table.clone(Trail)
				for n: number, Node: Vector3 in Nodes[i] do
					for m: number, Other: Vector3 in Nodes[i] do
						if m ~= n and Entry[m] < math.huge and Entry[m] + Cost(Other, Node) < Settled[n] then
							Settled[n] = Entry[m] + Cost(Other, Node)
							Routes[n] = table.clone(Trail[m])
							table.insert(Routes[n], Node)
						end
					end
				end
				Costs[i], Paths[i] = Settled, Routes
			end
			local Result: {Vector3} = {}
			if Count > 0 then
				local Best: number = math.huge
				for n: number = 1, #Nodes[Count] do
					if Costs[Count][n] < Best then
						Best = Costs[Count][n]
						Result = Paths[Count][n]
					end
				end
			end
			if #Result == 0 then
				for _, Group in Nodes do
					table.insert(Result, Group[1])
				end
				Log("fakeout detour search failed")
			end
			return Result, Count
		end
		local Real, Count = Rocks()
		Log(`fakeout real rocks {Count} points {#Real}`)
		if Count >= 5 then
			local Merged = {}
			for _, Point in Finish do
				if Point.X < 372 then
					table.insert(Merged, Point)
				end
			end
			for _, Point in Real do
				table.insert(Merged, Point)
			end
			for _, Point in Finish do
				if Point.X >= 452 then
					table.insert(Merged, Point)
				end
			end
			Finish = Merged
		end

		local Lift = {Active = false, Origin = Vector3.zero, Since = 0}
		local function Clearance(Position: Vector3, Velocity: Vector3, Horizon: number, List: {{Position: Vector3, Velocity: Vector3}}): number
			local Worst: number = math.huge
			for _, Rock in List do
				local Offset: Vector3 = Rock.Position - Position
				local Closing: Vector3 = Rock.Velocity - Velocity
				local Square: number = Closing:Dot(Closing)
				local Time: number = Square > 1 and math.clamp(-Offset:Dot(Closing) / Square, 0, Horizon) or 0
				Worst = math.min(Worst, (Offset + Closing * Time).Magnitude)
			end
			return Worst
		end
		local function Evade(Root: BasePart, Position: Vector3, Direction: Vector3): boolean
			local List = {}
			if Lift.Active or (Position.X > 470 and Position.X < 720) then
				for _, Item in CollectionService:GetTagged("ActiveRollingObject") do
					local Part = Item:IsA("Model") and (Item.PrimaryPart or Item:FindFirstChild("Boulder")) or Item
					if Part and Part:IsA("BasePart") then
						table.insert(List, {Position = Part.Position, Velocity = Part.AssemblyLinearVelocity})
					end
				end
			end
			if Lift.Active then
				local Held: number = os.clock() - Lift.Since
				local Threat: boolean = #List > 0 and Clearance(Lift.Origin, Vector3.zero, 0.5, List) < 26
				if Held > 2.2 or Held > 0.4 and not Threat then
					Root.CFrame = CFrame.new(Lift.Origin) * Root.CFrame.Rotation
					Root.AssemblyLinearVelocity = Vector3.zero
					Lift.Active = false
					Log(`boulder lift done after {math.floor(Held * 100) / 100}`)
					return false
				end
				Root.CFrame = CFrame.new(Lift.Origin + Vector3.new(0, 30, 0)) * Root.CFrame.Rotation
				Root.AssemblyLinearVelocity = Vector3.zero
				return true
			end
			if #List > 0 and Position.X > 470 and Position.X < 720 and Clearance(Position, Direction * 17, 0.6, List) < 22 then
				Lift.Active, Lift.Origin, Lift.Since = true, Position, os.clock()
				Root.CFrame = CFrame.new(Position + Vector3.new(0, 30, 0)) * Root.CFrame.Rotation
				Root.AssemblyLinearVelocity = Vector3.zero
				Log(`boulder lift at {math.floor(Position.X)},{math.floor(Position.Y)},{math.floor(Position.Z)} rocks {#List}`)
				return true
			end
			return false
		end

		local function Run(Route: {Vector3}, First: number, Label: string, Limit: number, Recover: boolean?, Guard: boolean?): boolean
			local Index: number = First
			for _ = 1, 6 do
				local Done, Next, Result = Walk.Follow(Route, Index, Token, Limit, Recover, nil, Guard and Evade or nil)
				Index = Next
				Log(`{Label} {Result} at {Index}/{#Route}`)
				if Done or Result == "dead" or not Current(Token) then
					return Done
				end
				task.wait(0.5)
			end
			return false
		end

		Run(Start, 1, "start route", 30, true)

		local Fading = Assets:FindFirstChild("FadingParkourSection") and Assets.FadingParkourSection:FindFirstChild("Paths")
		local Platforms: {BasePart} = {}
		if Fading then
			for Pair: number = 1, 9 do
				local Folder = Fading:FindFirstChild(tostring(Pair))
				local Real: BasePart?
				if Folder then
					for _, Child in Folder:GetChildren() do
						if Child:IsA("BasePart") and Child.CanCollide then
							Real = Child
						end
					end
				end
				if Real then
					table.insert(Platforms, Real)
				end
			end
		end
		Log(`fading real platforms {#Platforms}`)
		if #Platforms >= 8 then
			local Path = {}
			local function Top(Part: BasePart): Vector3
				return Part.Position + Vector3.new(0, Part.Size.Y / 2 + 3, 0)
			end
			local function Bounds(Part: BasePart): (number, number, number, number)
				return Part.Position.X - Part.Size.X / 2, Part.Position.X + Part.Size.X / 2, Part.Position.Z - Part.Size.Z / 2, Part.Position.Z + Part.Size.Z / 2
			end
			for i: number, Part: BasePart in Platforms do
				local X0, _, Z0, Z1 = Bounds(Part)
				if i == 1 then
					local Lane: number = math.clamp(53, Z0 + 2, Z1 - 2)
					table.insert(Path, Vector3.new(X0 - 2.5, Top(Part).Y, Lane))
					table.insert(Path, Vector3.new(X0 + 2.5, Top(Part).Y, Lane))
				else
					local _, PreviousX1, PreviousZ0, PreviousZ1 = Bounds(Platforms[i - 1])
					local Low: number = math.max(Z0, PreviousZ0)
					local High: number = math.min(Z1, PreviousZ1)
					local Lane: number = (Low + High) / 2
					if High - Low < 0.5 then
						Lane = math.clamp(Lane, Z0 + 1, Z1 - 1)
					end
					table.insert(Path, Vector3.new((PreviousX1 + X0) / 2, math.max(Top(Part).Y, Top(Platforms[i - 1]).Y), Lane))
				end
				table.insert(Path, Top(Part))
			end
			local Started: number = os.clock()
			local Index: number = 1
			for Attempt: number = 1, 3 do
				local Done, Next, Result = Walk.Follow(Path, Index, Token, 14, true, 2.5)
				Index = Next
				Log(`fading {Result} at {Index}/{#Path}`)
				if Done or Result == "dead" or not Current(Token) or os.clock() - Started > 40 then
					break
				end
				task.wait(0.3)
			end
		end

		local Root = GetRoot()
		if Root and Root.Position.X < 195 then
			Log(`fading fallback from {math.floor(Root.Position.X)}`)
			for _ = 1, 8 do
				Root = GetRoot()
				if not Root or Root.Position.X >= 195 then
					break
				end
				Nudge(Root, Approach[1])
				task.wait(0.7)
			end
			Root = GetRoot()
		end
		local First: number = Root and Nearest(Approach, Root.Position) or 1
		local function Visible(Model: Instance?): number
			local Total: number = 0
			local Symbols = Model and Model:FindFirstChild("PlayerSymbols")
			if Symbols then
				for _, Symbol in Symbols:GetChildren() do
					if Symbol:IsA("BasePart") then
						Total += 1 - Symbol.Transparency
					end
				end
			end
			return Total
		end
		local Bridges = Bridge and Bridge:FindFirstChild("Bridges")
		local LeftBridge, RightBridge = Bridges and Bridges:FindFirstChild("StoneBridgeLeft"), Bridges and Bridges:FindFirstChild("StoneBridgeRight")
		local Peak = {0, 0}
		local Sampling: boolean = true
		task.spawn(function()
			local Stamp: number = 0
			while Sampling and Current(Token) do
				local A: number, B: number = Visible(LeftBridge), Visible(RightBridge)
				Peak[1], Peak[2] = math.max(Peak[1], A), math.max(Peak[2], B)
				if os.clock() - Stamp > 1 then
					Stamp = os.clock()
					Log(`symbols left {math.floor(A * 100) / 100} right {math.floor(B * 100) / 100}`)
				end
				task.wait(0.1)
			end
		end)
		Run(Approach, First, "approach", 40, true)
		local Left: number, Right: number = Visible(LeftBridge), Visible(RightBridge)
		local Settle: number = os.clock()
		while Current(Token) and math.abs(math.max(Left, Peak[1]) - math.max(Right, Peak[2])) < 0.3 and os.clock() - Settle < 4 do
			task.wait(0.2)
			Left, Right = Visible(LeftBridge), Visible(RightBridge)
		end
		Sampling = false
		Left, Right = math.max(Left, Peak[1]), math.max(Right, Peak[2])
		local Side: number = 1
		Log(`bridge symbols left {math.floor(Left * 100) / 100} right {math.floor(Right * 100) / 100}`)

		local function GatePrompts()
			local List = {}
			for _, Item in (Bridge or Assets):GetDescendants() do
				if Item:IsA("ProximityPrompt") and Item.ActionText == "Open Gate" then
					table.insert(List, Item)
				end
			end
			table.sort(List, function(A, B)
				local PositionA, PositionB = PromptPosition(A), PromptPosition(B)
				return (PositionA and PositionA.Z or 0) < (PositionB and PositionB.Z or 0)
			end)
			return List
		end

		local Tried: number = 0
		local Began: number = os.clock()
		local Chosen = Side == 1 and LeftBridge or RightBridge
		local Prompts = GatePrompts()
		local Choice = Prompts[Side]
		local Position = Choice and PromptPosition(Choice)
		if not Position then
			Log("no gate prompt")
		else
			local Stand = FloorBelow(Vector3.new(Position.X - 7, 32, Position.Z), 60)
			Log(`bridge stand {math.floor(Stand.X)},{math.floor(Stand.Y)},{math.floor(Stand.Z)} side {Side}`)
			Travel(Stand, 4, 60, Token, Assets, 12)
			local Last: number = 0
			local Report: number = 0
			while Current(Token) and not Brain.Bridge and os.clock() - Began < 75 do
				local Sum: number = Visible(Chosen)
				if os.clock() - Report > 1 then
					Report = os.clock()
					Log(`gate symbols {math.floor(Sum * 100) / 100} other {math.floor(Visible(Side == 1 and RightBridge or LeftBridge) * 100) / 100}`)
				end
				if (Sum >= 1.4 and os.clock() - Last > 1.2) or os.clock() - Last > 6 then
					Last = os.clock()
					Tried += 1
					Remotes:Get("EvaluateBridgeTest"):CallServerAsync():andThen(function(Passed)
						Log(`bridge evaluate {tostring(Passed)} at symbols {math.floor(Sum * 100) / 100}`)
						if Passed then
							Brain.Bridge = true
						end
					end)
				end
				task.wait(0.1)
			end
		end
		if not Brain.Bridge then
			Log("bridge gate stayed locked")
		end

		Root = GetRoot()
		local Resume: number = 1
		if Root and Root.Position.X < 335 then
			task.wait(2)
			Root = GetRoot()
		end
		if Root and Root.Position.Z > 45 then
			for i: number, Point: Vector3 in Finish do
				if Point.X >= 345 then
					Resume = i
					break
				end
			end
			Travel(Finish[Resume], 6, 40, Token, Assets, 20)
		end
		Run(Finish, Resume, "finish route", 120, true, true)

		if not Rope then
			return
		end
		while Current(Token) do
			Remotes:Get("AttemptEscapeObby"):CallServerAsync():andThen(function(Escaped)
				Log(`escape {tostring(Escaped)}`)
			end)
			task.wait(2)
		end
	end

	Handlers.halloween_2024_stage_1 = function(Token: number, Assets: Instance)
		Combat.Ensure()
		Log("stage 1")
		local function Progress(): number
			return Assets:GetAttribute("CrystalsBroken") or 0
		end
		local function Crystals()
			local List = {}
			for _, Block in CollectionService:GetTagged("block") do
				if Block.Name == "halloween_crystal_block" and Block.Parent then
					table.insert(List, Block)
				end
			end
			return List
		end
		local function Danger(Position: Vector3): number
			local Penalty: number = 0
			for _, Guard in CollectionService:GetTagged("SpearGuard") do
				local Spot = PartPosition(Guard)
				if Spot and (Spot - Position).Magnitude < 55 then
					Penalty += 400
				end
			end
			return Penalty
		end
		while Current(Token) and Progress() < 6 do
			local Root = GetRoot()
			local List = Crystals()
			if not Root or #List == 0 then
				task.wait(1)
				continue
			end
			table.sort(List, function(A, B)
				return (A.Position - Root.Position).Magnitude + Danger(A.Position) < (B.Position - Root.Position).Magnitude + Danger(B.Position)
			end)
			local Block = List[1]
			Log(`crystal {math.floor(Block.Position.X)},{math.floor(Block.Position.Z)} progress {Progress()}`)
			local Reached = Walk.To(Block.Position + Vector3.new(0, -2, 0), 12, 90, Token, function()
				return not Block.Parent
			end, 12)
			local Deadline: number = os.clock() + 25
			while Current(Token) and Block.Parent and os.clock() < Deadline do
				pcall(bedwars.breakBlock, Block, false, nil, nil, true, false, nil, false, false, nil, 0)
				task.wait(0.15)
			end
			if not Reached then
				task.wait(0.5)
			end
		end
		Walk.Stop()
	end

	Handlers.skeleton_boss = function(Token: number, Assets: Instance)
		Combat.Ensure()
		local Remotes = bedwars.Client:GetNamespace("Halloween2025Remotes")
		local Hazards = {}
		local Skulls = {}
		local Bones = {}
		local Lifted = nil
		AutoHalloween:Clean(workspace.DescendantAdded:Connect(function(Item)
			if Item.Name == "Bone" and Item:IsA("BasePart") and not Item:FindFirstAncestor("WallModel") then
				local Boss = CollectionService:GetTagged("SkeletonBoss")[1]
				if not (Boss and Item:IsDescendantOf(Boss)) then
					Bones[Item] = {Position = Item.Position, Time = os.clock(), Logged = false}
				end
			end
		end))
		local Low: Vector3, High: Vector3 = Vector3.new(-75, 0, 70), Vector3.new(190, 0, 350)

		local function Clamp(Position: Vector3): Vector3
			return Vector3.new(math.clamp(Position.X, Low.X, High.X), Position.Y, math.clamp(Position.Z, Low.Z, High.Z))
		end

		local function Add(Center: Vector3, Radius: number, Delay: number, Length: number)
			local Now: number = os.clock()
			table.insert(Hazards, {Center = Center, Radius = Radius, From = Now + Delay, To = Now + Delay + Length})
		end

		AutoHalloween:Clean(Remotes:Get("SkeletonBossAction"):Connect(function(Data)
			if type(Data) ~= "table" or type(Data.actionData) ~= "table" then
				return
			end
			local Info = Data.actionData
			if Data.action == 0 and Info.state == "reassemble" and Lifted then
				Lifted.Reassembled = true
			end
			if Data.action == 0 and Info.state == "dissassemble" then
				local Body = GetRoot()
				if Body then
					Add(Body.Position, 70, 0, 4)
					Log("head bounce coming, running")
				end
			elseif Data.action == 0 and Info.state == "launch" and type(Info.launch) == "table" and Info.launch.landingPosition then
				Add(Info.launch.landingPosition, (Info.launch.radius or 60) + 6, 0, (Info.launch.duration or 3.25) + 1.2)
				local Body = GetRoot()
				local Spot = Info.launch.landingPosition
				Log(`head bounce landing {math.floor(Spot.X)},{math.floor(Spot.Z)} radius {Info.launch.radius} me {Body and math.floor(Planarize(Body.Position - Spot).Magnitude) or "?"} away`)
				task.delay(math.max((Info.launch.duration or 3.25) - 0.4, 0.2), function()
					local Now = GetRoot()
					if Now and Current(Token) and not Lifted and Planarize(Now.Position - Spot).Magnitude < (Info.launch.radius or 60) + 8 then
						Lifted = {Origin = Now.Position, Until = os.clock() + 3.4, Reassembled = false, Clear = 0}
						Now.CFrame = CFrame.new(Now.Position + Vector3.new(0, 75, 0)) * Now.CFrame.Rotation
						Now.AssemblyLinearVelocity = Vector3.zero
						Log("head bounce lift")
					end
				end)
			elseif Data.action == 5 and type(Info.positions) == "table" then
				for _, Position in Info.positions do
					Add(Position, 12, 0, 3)
				end
				Log("grasping hands")
			elseif Data.action == 6 and Info.state == "throw" and type(Info.waypoints) == "table" and Info.startTime then
				table.insert(Skulls, {Points = Info.waypoints, Start = Info.startTime})
				Log("skull toss")
			end
		end))
		AutoHalloween:Clean(workspace.ChildAdded:Connect(function(Child)
			if Child.Name == "WallModel" then
				task.spawn(function()
					local Part = Child:WaitForChild("WallPart", 2)
					if Part then
						Part.CanTouch = false
					end
				end)
			end
		end))

		local function SkullAt(Skull): Vector3?
			local Travelled: number = 38 * (workspace:GetServerTimeNow() - Skull.Start)
			if Travelled < -2 or Travelled > 38 * 7 then
				return nil
			end
			local Points = Skull.Points
			for i: number = 1, #Points - 1 do
				local Length: number = (Points[i + 1] - Points[i]).Magnitude
				if Travelled <= Length then
					return Points[i]:Lerp(Points[i + 1], math.max(Travelled, 0) / math.max(Length, 0.01))
				end
				Travelled -= Length
			end
			return Points[#Points]
		end

		local function Active(): {{Center: Vector3, Radius: number}}
			local Now: number = os.clock()
			local List = {}
			for i: number = #Hazards, 1, -1 do
				local Hazard = Hazards[i]
				if Now > Hazard.To then
					table.remove(Hazards, i)
				elseif Now >= Hazard.From then
					table.insert(List, Hazard)
				end
			end
			for i: number = #Skulls, 1, -1 do
				local Position = SkullAt(Skulls[i])
				if Position then
					table.insert(List, {Center = Position, Radius = 11})
				elseif workspace:GetServerTimeNow() - Skulls[i].Start > 8 then
					table.remove(Skulls, i)
				end
			end
			local Clock: number = os.clock()
			for Bone, Info in Bones do
				if not Bone.Parent then
					Bones[Bone] = nil
				else
					local Position: Vector3 = Bone.Position
					local Velocity: Vector3 = Bone.AssemblyLinearVelocity
					if Clock - Info.Time > 0.03 then
						Velocity = (Position - Info.Position) / (Clock - Info.Time)
						Info.Position, Info.Time = Position, Clock
					end
					if Velocity.Magnitude > 6 and Velocity.Magnitude < 150 then
						if not Info.Logged then
							Info.Logged = true
							Log(`bone speed {math.floor(Velocity.Magnitude)} at {math.floor(Position.X)},{math.floor(Position.Y)},{math.floor(Position.Z)}`)
						end
						table.insert(List, {Center = Position, Radius = 12})
						table.insert(List, {Center = Position + Velocity * 0.4, Radius = 12})
						table.insert(List, {Center = Position + Velocity * 0.8, Radius = 12})
					end
				end
			end
			for _, Cloud in CollectionService:GetTagged("SkeletonBossGasCloud") do
				local Position = PartPosition(Cloud)
				if Position then
					table.insert(List, {Center = Position, Radius = (Cloud:IsA("BasePart") and math.max(Cloud.Size.X, Cloud.Size.Z) / 2 or 14) + 4})
				end
			end
			return List
		end

		Walk.Bind()
		Walk.Active = true
		local Last: number = 0
		local Hopping: number = 0
		while Current(Token) do
			local Root = GetRoot()
			if not Root then
				task.wait(0.5)
				continue
			end
			if Lifted then
				local Wave = workspace:FindFirstChild("BlockStompShockwave")
				if Lifted.Reassembled and not Wave then
					Lifted.Clear = Lifted.Clear == 0 and os.clock() or Lifted.Clear
				end
				if Wave and os.clock() - (Lifted.Logged or 0) > 0.5 then
					Lifted.Logged = os.clock()
					Log(`shockwave size {math.floor(Wave.Size.X)},{math.floor(Wave.Size.Y)},{math.floor(Wave.Size.Z)} at {math.floor(Wave.Position.X)},{math.floor(Wave.Position.Z)}`)
				end
				if os.clock() < Lifted.Until and (Lifted.Clear == 0 or os.clock() - Lifted.Clear < 0.35) then
					Walk.Dir = Vector3.zero
					Root.CFrame = CFrame.new(Lifted.Origin + Vector3.new(0, 75, 0)) * Root.CFrame.Rotation
					Root.AssemblyLinearVelocity = Vector3.zero
					task.wait()
					continue
				end
				Root.CFrame = CFrame.new(Lifted.Origin) * Root.CFrame.Rotation
				Root.AssemblyLinearVelocity = Vector3.zero
				Lifted = nil
				Log("head bounce lift done")
			end
			local Position: Vector3 = Root.Position
			local List = Active()
			local Inside: boolean = false
			for _, Hazard in List do
				if Planarize(Position - Hazard.Center).Magnitude < Hazard.Radius then
					Inside = true
					break
				end
			end
			local Dir: Vector3 = Vector3.zero
			if Inside then
				local Best: number = -math.huge
				for Step: number = 0, 15 do
					local Angle: number = Step * math.pi / 8
					local Candidate = Vector3.new(math.cos(Angle), 0, math.sin(Angle))
					local Point: Vector3 = Clamp(Position + Candidate * 16)
					local Score: number = 0
					for _, Hazard in List do
						local Gap: number = Planarize(Point - Hazard.Center).Magnitude - Hazard.Radius
						Score += Gap < 0 and Gap * 2 or math.min(Gap, 20) * 0.1
					end
					if Score > Best then
						Best = Score
						Dir = Candidate
					end
				end
				if os.clock() - Last > 1 then
					Last = os.clock()
					Log(`dodge {#List} hazards at {math.floor(Position.X)},{math.floor(Position.Z)}`)
				end
			else
				local Boss = CollectionService:GetTagged("SkeletonBoss")[1]
				local BossPosition = Boss and PartPosition(Boss)
				if BossPosition then
					local Offset: Vector3 = Planarize(BossPosition - Position)
					if Offset.Magnitude > 42 then
						Dir = Offset.Unit
					elseif Offset.Magnitude < 30 and Offset.Magnitude > 0.1 then
						Dir = -Offset.Unit
					end
				end
			end
			Walk.Dir = Dir
			Walk.Jump = false
			if Inside then
				local Body: Humanoid? = GetHumanoid()
				if Body and Body.FloorMaterial ~= Enum.Material.Air and os.clock() - Hopping > 0.45 then
					Hopping = os.clock()
					Walk.Jump = true
				end
			end
			task.wait()
		end
		Walk.Stop()
	end

	local function PickKit()
		if Mode() ~= "Arachne" then
			return
		end
		local Current = LocalPlayer:GetAttribute("HalloweenKit")
		if Current and Current ~= "none" then
			return
		end
		bedwars.Client:GetNamespace("Halloween2025Remotes"):Get("PlayerSelectKit"):SendToServer({kitSelected = Classes[Class.Value] or "nazar"})
		Log(`class {Class.Value}`)
	end

	local function PickUpgrade(Data)
		if type(Data) ~= "table" then
			return
		end
		local Options = {}
		for _, Key in {"ability1", "ability2"} do
			if type(Data[Key]) == "string" then
				table.insert(Options, Data[Key])
			end
		end
		local Chosen: string? = Options[1]
		local Wanted: string = Pick.Value == "Health" and "health" or "damage"
		for _, Option in Options do
			if Option:find(Wanted) then
				Chosen = Option
				break
			end
		end
		if Chosen then
			bedwars.Client:GetNamespace("Halloween2025Remotes"):Get("RequestSkillUpgrade"):SendToServer({halloweenUpgradeType = Chosen, level = Data.level})
			Log(`upgrade {Chosen} at level {Data.level}`)
		end
	end

	local function FindScene(): (string?, Instance?)
		for _, Controller in bedwars.Knit.Controllers do
			if type(Controller) == "table" and rawget(Controller, "sceneKey") ~= nil and rawget(Controller, "active") == true and rawget(Controller, "sceneAssets") then
				return Controller.sceneKey, Controller.sceneAssets
			end
		end
		return nil, nil
	end

	AutoHalloween = vape.Categories.Utility:CreateModule({
		Name = "AutoHalloween",
		Tags = {"Experimental"},
		Function = function(Callback: boolean)
			if Callback then
				Brain.Token += 1
				Brain.Scene, Brain.Assets = nil, nil
				Quiet()
				Combat.Ensure()
				AutoHalloween:Clean(bedwars.Client:GetNamespace("Halloween2025Remotes"):Get("PlayerLevelUp"):Connect(PickUpgrade))
				pcall(function()
					AutoHalloween:Clean(bedwars.Client:Get("GravekeeperDeath"):Connect(function(Data)
						if type(Data) == "table" and Data.target == LocalPlayer then
							Brain.Hold = os.clock() + 20
							Log("keeper targets us, self death blocked")
						end
					end))
				end)
				store.deathHold = function(): boolean
					return os.clock() < Brain.Hold
				end
				store.deathLog = function(Kind: any, Trace: string)
					Log(`self death {tostring(Kind)} {(Trace:gsub("\n", " | "))}`)
				end
				pcall(function()
					local Damage = bedwars.Knit.Controllers.DamageController
					local Old = Damage.requestSelfDeath
					local function Hook(self, Kind, ...)
						if AutoHalloween.Enabled then
							if store.deathLog then
								store.deathLog(Kind, debug.traceback())
							end
							if store.deathHold and store.deathHold() then
								return
							end
						end
						return Old(self, Kind, ...)
					end
					Damage.requestSelfDeath = Hook
					AutoHalloween:Clean(function()
						if Damage.requestSelfDeath == Hook then
							Damage.requestSelfDeath = Old
						end
					end)
				end)
				task.spawn(function()
					local Warned: boolean = false
					while AutoHalloween.Enabled do
						local Active = Mode()
						if not Active then
							if not Warned then
								Warned = true
								vape:CreateNotification("AutoHalloween", "Only works in Marrow's Madness and Arachne's Lair", 6, "warning")
							end
							task.wait(2)
							continue
						end
						local Combined, Trouble = pcall(Combat.Ensure)
						if not Combined and os.clock() - Brain.Warned > 5 then
							Brain.Warned = os.clock()
							Log(`combat failed: {tostring(Trouble)}`)
						end
						PickKit()
						local Vital = GetHumanoid()
						if Vital then
							if Brain.Health - Vital.Health >= 25 then
								local Root = GetRoot()
								local Near = {}
								for _, Entity in CollectionService:GetTagged("entity") do
									local Spot = PartPosition(Entity)
									if Root and Spot and Entity ~= LocalPlayer.Character and (Spot - Root.Position).Magnitude < 40 then
										table.insert(Near, `{Entity.Name}:{math.floor((Spot - Root.Position).Magnitude)}`)
									end
								end
								Log(`hp drop {math.floor(Brain.Health)} -> {math.floor(Vital.Health)} at {Root and `{math.floor(Root.Position.X)},{math.floor(Root.Position.Y)},{math.floor(Root.Position.Z)}` or "?"} near {table.concat(Near, ",", 1, math.min(#Near, 8))}`)
							end
							Brain.Health = Vital.Health
						end
						local Key, Assets = FindScene()
						if Key ~= Brain.Scene or Assets ~= Brain.Assets then
							Brain.Token += 1
							Brain.Scene, Brain.Assets = Key, Assets
							Walk.Stop()
							Log(`scene {tostring(Key)}`)
							local Handler = Key and Handlers[Key]
							if not Handler and Key and Assets then
								task.spawn(DumpTree, Assets, `halloween-scene-{Key}.txt`, true)
							end
							if Handler and Assets then
								local Token: number = Brain.Token
								task.spawn(function()
									local Success, Err = pcall(Handler, Token, Assets)
									if not Success then
										Log(`handler {Key} failed: {Err}`)
									end
								end)
							end
						end
						task.wait(0.25)
					end
				end)
			else
				Brain.Token += 1
				Brain.Hold = 0
				store.deathHold = nil
				store.deathLog = nil
				Walk.Unbind()
				Combat.Release()
			end
		end,
		Tooltip = "Plays Marrow's Madness and Arachne's Lair for you"
	})

	Event = AutoHalloween:CreateDropdown({
		Name = "Event",
		List = {"Auto", "Marrow's Madness", "Arachne's Lair"},
		Default = "Auto",
		Tooltip = "Auto follows the queue you joined"
	})
	Class = AutoHalloween:CreateDropdown({
		Name = "Class",
		List = {"Nazar", "Silas", "Kaida", "Death Adder", "Melody"},
		Default = "Nazar",
		Tooltip = 'Class to pick in Arachne\'s Lair'
	})
	Pick = AutoHalloween:CreateDropdown({
		Name = "Upgrades",
		List = {"Damage", "Health"},
		Default = "Damage",
		Tooltip = "Which level up upgrade to take first"
	})
	Fight = AutoHalloween:CreateToggle({
		Name = "Killaura",
		Default = true,
		Tooltip = 'Fights enemies during the event'
	})
	Archery = AutoHalloween:CreateToggle({
		Name = "ProjectileAura",
		Default = true,
		Tooltip = 'Shoots enemies during the event'
	})
	Debug = AutoHalloween:CreateToggle({
		Name = "Debug",
		Tooltip = 'Logs what it does'
	})
end)

