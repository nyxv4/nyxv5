run(function()
	local LocalPlayer = lplr
	local Entity = entitylib
	local Camera = gameCamera
	local TweenService = tweenService
	local RunService = runService
	local UserInputService = inputService
	local Prediction = prediction
	local TargetInfo = targetinfo
	local getTinkerMount = bedwars.getTinkerMount
	local watchProjectile = bedwars.watchProjectile
	if not bedwars.playLaunchSound then
		bedwars.playLaunchSound = function(Item, Source)
			pcall(function()
				local Meta = Item and bedwars.ItemMeta[Item.itemType]
				Source = Source or Meta and Meta.projectileSource
				if not Source then return end
				local Config = Source.launchSoundConfig
				local Launch = Source.launchSound
				if Launch and #Launch > 0 then
					local Pitch = Config and Config.pitch
					bedwars.AudioManager:playAudio(Launch[math.random(1, #Launch)], {
						playbackSpeedMultiplier = Pitch and (math.random() * (Pitch.Max - Pitch.Min) + Pitch.Min) or nil,
						volumeMultiplier = Config and Config.volumeMultiplier or 1
					})
				end
				local Overlay = Source.launchOverlaySound
				if Overlay and Overlay ~= "" then
					bedwars.AudioManager:playAudio(Overlay)
				end
			end)
		end
	end
	local SwordTiming = vape.Libraries.swordtiming
	local Killaura
	local Targets
	local Sort
	local FastHits
	local UseSophia
	local UseWhim
	local UseNazar
	local UseUmeko
	local UseLasso
	local SwingRange
	local AttackRange
	local SwingTime
	local AttackSpeed
	local HighHitreg
	local Hitreg
	local HitregDebug
	local DebugAt: number = 0
	local BurstHits
	local BurstDelay
	local AngleSlider
	local AirHits
	local MaxTargets
	local Mouse
	local AFKCheck
	local Attackable
	local Swing
	local ContinueSwing
	local GUI
	local BoxSwingColor
	local BoxAttackColor
	local BoxAttackTween
	local BoxAttackSpeed
	local BoxAttackSpeedEnd
	local ParticleTexture
	local ParticleColor1
	local ParticleColor2
	local ParticleSize
	local Face
	local Animation
	local AnimationMode
	local AnimationSpeed
	local AnimationTween
	local Limit
	local LegitAura
	local Whitelist
	local Legit
	local FireRate
	local Particles, Boxes = {}, {}
	local HitRandom: Random = Random.new()
	local ContinueUntil: number = 0
	local SwingGap: number = 0.11
	local LastEffect, LastAttack, OldSwing, SwingHook = 0, 0, nil, nil
	local EffectSwing: number = 0
	local Session = nil
	local GhostDelay, GhostHold, GhostStep = 0, 0, 0
	local GhostCount, GhostWindow = 0, 0
	local GhostPending: {number} = {}
	local HitPending = {}
	local HitDeadline, TransitMin, ConfirmMin = 0, nil, nil
	local RetryAt, RetryUntil: number = 0, 0
	local TransitSamples: {number} = {}
	local TransitRecent: {number} = {}
	local TargetStamps = setmetatable({}, {__mode = "k"})
	local OutlierStreak: number = 0
	local HitregTiming = {
	    Window = 8,
	    FloorWindow = 32,
	    ExcessCap = 0.25,
	    FloorSlack = 0.01,
	    RetryMargin = 0.05,
	    RetryCap = 0,
	    RetryBudget = 0.8,
	    RetryHold = 1.5,
	    HoldCap = 0.18,
	    OutlierSamples = 4,
	    OutlierGap = 0.1,
	    Spread = 0,
	    Noise = 0.03,
	    Margin = 0,
	    AlignFrames = false,
	    MatchTransit = true,
	    Peak = 0,
	    PeakUntil = 0,
	    MarginHold = 2,
	    MinimumMargin = 0,
	    ColdMargin = 0,
	    BootSamples = 0,
	    FrameBootSamples = 2,
	    LatencyScale = 1,
	    RecoveryCap = 0.02,
	    RecoveryStep = 0.015,
	    LockTick = 1 / 60,
	    LockDrift = 0.004,
	    LockNudge = 0.0005,
	    LockPhase = 0.0085,
	    LockEdge = 0.0035,
	    LockFloor = 0.25,
	    LockGhost = 0.12,
	    LockPing = 0.2
	}
	local FixedSpeeds: {[string]: number} = {
	    frosty_hammer = 0.3
	}
	local LockFrame: number = 0
	local LockOffset: number?
	local LockTarget: number = 0
	local LockSpace: number = 0
	local LockSent: number = 0
	local LockStamp: number = 0
	local LockSends: {{Srv: number, Done: boolean}} = {}
	local LockSearch: boolean = true
	local function GetHitLifetime(): number
	    return math.max(2, LocalPlayer:GetNetworkPing() * 2 + 0.3, (ConfirmMin or 0) + HitregTiming.Spread + 0.5)
	end
	
	local Animations, AnimDelay, AnimTween, ArmC0 = vape.Libraries.auraanims, tick()
	local ArmWrist: Motor6D?
	local ArcCheck: RaycastParams = RaycastParams.new()
	ArcCheck.FilterType = Enum.RaycastFilterType.Exclude
	local AttackRemote = {FireServer = function() end}
	local SwordSwingMiss = {FireServer = function() end}
	local RemotesReady = false
	local DebugShots, DebugWhiffs, DebugAborts = 0, 0, 0
	local DebugWhy = "boot"
	local ProjectileRemote = bedwars.Handler:Get("ProjectileFire")
	local FastHitPending, LastShot = nil, 0
	local ArrivalFloor: number = SwordTiming.ArrivalFloor
	local HitBudget, HitFloor, GapFloor = 0.2, SwordTiming.HitFloor, SwordTiming.GapFloor
	local CleanFloor: number = SwordTiming.HighSpacing
	local TargetLag: number = 0.12
	local SelfLag: number = 0.09
	local SelfLagLow: number = 0.07
	local SelfLagHigh: number = 0.11
	local ClaimLag: number = 0.05
	local ServerReach: number = 3.6
	local RangeMargin: number = 0.4
	local ClaimMargin: number = 1
	local LagCap: number = 8
	local TrailLength: number = 0.3
	local TrailTimes: {number} = {}
	local TrailPositions: {Vector3} = {}
	local SelfReference = {Low = Vector3.zero, High = Vector3.zero, Claim = Vector3.zero}
	local BurstShots, BurstWait = 0, 0
	local FuryScale: number = 1 - (bedwars.BlackMarketeerBalance.FURY_POTION_ATTACK_SPEED_MULTIPLIER - 1)
	local SwordEffect: (...any) -> ...any = rawget(rawget(getmetatable(bedwars.SwordController), "__index"), "playSwordEffect")
	local ScanInterval: number = 1 / 75
	local FlatScale: Vector3 = Vector3.new(1, 0, 1)
	local ParkedPosition: Vector3 = Vector3.new(9e9, 9e9, 9e9)
	local ParticleShown: {[Part]: boolean} = setmetatable({}, {__mode = "k"})
	
	local function IsCombatTarget(Ent): boolean
	    local Character: Instance? = Ent.Character
	    local Drops: Instance? = workspace:FindFirstChild("ItemDrops")
	    return Character ~= nil and Character:IsA("Model") and Character.Parent ~= nil
	        and Ent.RootPart ~= nil and Ent.RootPart:IsDescendantOf(Character)
	        and Ent.Health > 0 and Ent.Targetable and Entity.isVulnerable(Ent)
	        and not Character:HasTag("ItemDrop") and not Ent.RootPart:HasTag("ItemDrop")
	        and not (Drops and Character:IsDescendantOf(Drops))
	end
	
	local function TrackTrail(Position: Vector3, Now: number)
	    local Count: number = #TrailTimes
	    if Count > 0 and Now - TrailTimes[Count] > 0.25 then
	        table.clear(TrailTimes)
	        table.clear(TrailPositions)
	    end
	    table.insert(TrailTimes, Now)
	    table.insert(TrailPositions, Position)
	    while #TrailTimes > 2 and Now - TrailTimes[2] >= TrailLength do
	        table.remove(TrailTimes, 1)
	        table.remove(TrailPositions, 1)
	    end
	end
	
	local function GetTrailPosition(Moment: number, Fallback: Vector3): Vector3
	    local Count: number = #TrailTimes
	    if Count == 0 then
	        return Fallback
	    end
	    if Moment <= TrailTimes[1] then
	        return TrailPositions[1]
	    end
	    for i: number = Count, 2, -1 do
	        if TrailTimes[i - 1] <= Moment then
	            local Span: number = TrailTimes[i] - TrailTimes[i - 1]
	            local Alpha: number = Span > 0 and (Moment - TrailTimes[i - 1]) / Span or 1
	            return TrailPositions[i - 1]:Lerp(TrailPositions[i], math.clamp(Alpha, 0, 1))
	        end
	    end
	    return TrailPositions[Count]
	end
	
	local function UpdateSelfReference(Now: number, Fallback: Vector3)
	    SelfReference.Low = GetTrailPosition(Now - SelfLagLow, Fallback)
	    SelfReference.High = GetTrailPosition(Now - SelfLagHigh, Fallback)
	    SelfReference.Claim = GetTrailPosition(Now - SelfLag, Fallback)
	end
	
	local function GetLagOffset(Velocity: Vector3, Lag: number): Vector3
	    local Offset: Vector3 = Velocity * Lag
	    return Offset.Magnitude > LagCap and Offset.Unit * LagCap or Offset
	end
	
	local function GetTargetState(Seen: Vector3, Velocity: Vector3): (Vector3, number)
	    local Reference: Vector3 = Seen - GetLagOffset(Velocity, TargetLag)
	    local Distance: number = math.max(
	        (Seen - SelfReference.Low).Magnitude,
	        (Seen - SelfReference.High).Magnitude,
	        (Reference - SelfReference.Low).Magnitude,
	        (Reference - SelfReference.High).Magnitude
	    )
	    return Seen - GetLagOffset(Velocity, ClaimLag), Distance
	end
	
	local function GetSelfClaim(Claim: Vector3, Reach: number): (Vector3, Vector3)
	    local Delta: Vector3 = Claim - SelfReference.Claim
	    local Direction: Vector3 = Delta.Magnitude > 0.001 and Delta.Unit or Vector3.new(0, -1, 0)
	    return Claim - Direction * math.min(Delta.Magnitude, Reach - ClaimMargin), Direction
	end
	
	local function GetRangeLimit(Reach: number): number
	    return math.min(AttackRange.Value, Reach + ServerReach - RangeMargin)
	end
	
	task.spawn(function()
	    for _ = 1, 240 do
	        local okA, attack = pcall(function() return bedwars.Handler:Get("SwordHit") end)
	        local okM, miss = pcall(function() return bedwars.Handler:Get("SwordSwingMiss") end)
	        if okA and attack and attack.Remote and okM and miss and miss.Remote then
	            AttackRemote, SwordSwingMiss = attack, miss
	            RemotesReady = true
	            break
	        end
	        task.wait(0.5)
	    end
	    if RemotesReady then
	        local lim = AttackRemote:GetRateLimit() or 210
	        HitBudget = math.clamp(60 / math.max(lim, 1), 0.05, 0.30)
	    else
	        warn("[NYX V5] Killaura: SwordHit/SwordSwingMiss remotes never resolved - attacks disabled")
	    end
	end)
	
	local FireRates: {[string]: number} = {}
	
	local function GetShots(): {{any}}
	    local Shots: {{any}} = getProjectiles(Whitelist.ListEnabled, UseSophia.Enabled, UseWhim.Enabled, UseNazar.Enabled, UseUmeko.Enabled)
	    local Lasso = UseLasso.Enabled and getItem("lasso") or nil
	    local Source = Lasso and bedwars.ItemMeta.lasso.projectileSource or nil
	    if not Source then
	        return Shots
	    end
	
	    for _, v: {any} in Shots do
	        if v[1].itemType == "lasso" then
	            return Shots
	        end
	    end
	    table.insert(Shots, {Lasso, "lasso", Source.projectileType("lasso"), Source})
	    return Shots
	end
	
	local function UpdateVisuals(Attacked: {any}, BoxData: {[BoxHandleAdornment]: any})
	    for i: number, v: BoxHandleAdornment in Boxes do
	        if BoxData[v] == nil and Attacked[i] then
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Size = Vector3.zero
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            local Tween = TweenService:Create(v, TweenInfo.new(BoxAttackSpeed.Value, Enum.EasingStyle[BoxAttackTween.Value]), {
	                Size = Vector3.new(4, 6, 4)
	            })
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            Tween:Play()
	        elseif BoxData[v] and not Attacked[i] then
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            local Tween = TweenService:Create(v, TweenInfo.new(BoxAttackSpeedEnd.Value, Enum.EasingStyle[BoxAttackTween.Value]), {
	                Size = Vector3.zero
	            })
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            Tween:Play()
	        end
	        BoxData[v] = Attacked[i] or nil
	
	        if Attacked[i] then
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Adornee = Attacked[i].Entity.RootPart
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Color3 = Color3.fromHSV(Attacked[i].Check.Hue, Attacked[i].Check.Sat, Attacked[i].Check.Value)
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Transparency = 1 - Attacked[i].Check.Opacity
	        end
	    end
	
	    for i: number, v: Part in Particles do
	        if Attacked[i] then
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Position = Attacked[i].Entity.RootPart.Position
	            if not ParticleShown[v] then
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                v.Parent = Camera
	                ParticleShown[v] = true
	            end
	        elseif ParticleShown[v] ~= false then
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Position = ParkedPosition
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.Parent = nil
	            ParticleShown[v] = false
	        end
	    end
	end
	
	Killaura = vape.Categories.Blatant:CreateModule({
	    Name = "Killaura",
	    Function = function(Callback: boolean)
	        if Callback then
	            local PreviousSwing = bedwars.SwordController.playSwordEffect
	            local Current = {}
	            local Hook
	            Session = Current
	            GhostDelay, GhostHold, GhostStep, GhostCount, GhostWindow = 0, 0, 0, 0, 0
	            RetryAt, RetryUntil = 0, 0
	            table.clear(GhostPending)
	            table.clear(TransitSamples)
	            table.clear(TransitRecent)
	            HitregTiming.Spread = 0
	            HitregTiming.Peak = 0
	            HitregTiming.PeakUntil = 0
	            OldSwing = PreviousSwing
	            Hook = function(self, SwordMeta, Charged, Config)
	                if not Killaura.Enabled or SwingHook ~= Hook then
	                    return PreviousSwing(self, SwordMeta, Charged, Config)
	                end
	                if Config and Config.playAnimation == false then
	                    return PreviousSwing(self, SwordMeta, Charged, Config)
	                end
	                if LegitAura.Enabled then
	                    local Clicked: number = bedwars.SwordController.lastSwing
	                    if (tick() - LastAttack) < 0.4 and Clicked == EffectSwing then
	                        return
	                    end
	                    EffectSwing = Clicked
	                    return PreviousSwing(self, SwordMeta, Charged, Config)
	                end
	                if ((tick() - LastAttack) < 0.4 or (tick() - AnimDelay) < 0.4) and (tick() - LastEffect) < SwingGap then
	                    return
	                end
	                LastEffect = tick()
	                SwingGap = math.max(SwingTime:GetRandomValue(), 0.11)
	                return PreviousSwing(self, SwordMeta, Charged, Config)
	            end
	            SwingHook = Hook
	            bedwars.SwordController.playSwordEffect = SwingHook
	
	            LockTarget, LockSent, LockStamp, LockSearch, LockOffset = 0, 0, 0, true, nil
	            LockSpace = HitregTiming.LockTick * 17 + HitregTiming.LockDrift
	            table.clear(LockSends)
	
	            Killaura:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(DamageTable)
	                if DamageTable.fromEntity == LocalPlayer.Character and DamageTable.damageType == 0 and DamageTable.entityInstance then
	                    local Stamp: any = DamageTable.entityInstance:GetAttribute("LastDamageTakenTime")
	                    if type(Stamp) == "number" and Stamp > LockStamp then
	                        for Index: number, Send in LockSends do
	                            if not Send.Done and Stamp >= Send.Srv - 0.05 and Stamp <= Send.Srv + 0.24 then
	                                Send.Done = true
	                                local Previous = LockSends[Index - 1]
	                                local Extra: number = 0
	                                if Previous and Previous.Done and LockStamp > 0 then
	                                    Extra = math.round((Stamp - LockStamp) / HitregTiming.LockTick) - math.round((Send.Srv - Previous.Srv) / HitregTiming.LockTick)
	                                end
	                                local Offset: number = Stamp - Send.Srv
	                                local Spike: boolean = LockSearch and Extra == 1 and LockOffset ~= nil and (LockOffset - HitregTiming.LockDrift + HitregTiming.LockTick - Offset) > HitregTiming.LockEdge
	                                LockOffset = Offset - (LockSearch and Extra > 0 and Extra * HitregTiming.LockTick or 0)
	                                if Extra == 1 and LockSearch and not Spike then
	                                    LockSearch = false
	                                    LockSpace = HitregTiming.LockTick * 17
	                                    LockTarget += HitregTiming.LockTick - HitregTiming.LockDrift * 0.5 - HitregTiming.LockPhase
	                                elseif Extra >= 1 and Extra <= 45 then
	                                    LockTarget += Extra * HitregTiming.LockTick - (LockSearch and 0 or HitregTiming.LockNudge)
	                                end
	                                LockStamp = Stamp
	                                break
	                            end
	                        end
	                    end
	                end
	                if DamageTable.fromEntity == LocalPlayer.Character and DamageTable.damageType == 0 and DamageTable.entityInstance then
	                    local Stamp = DamageTable.entityInstance:GetAttribute("LastDamageTakenTime")
	                    if type(Stamp) == "number" and Stamp == Stamp then
	                        local Selected: number?
	                        local Received: number = os.clock()
	                        if HitregTiming.MatchTransit then
	                            local Lifetime: number = GetHitLifetime()
	                            local Center: number = TransitMin and (TransitMin + HitregTiming.Spread * 0.5) or 0
	                            local Best: number = math.huge
	                            local Lowest: number = TransitMin and (TransitMin - HitregTiming.FloorSlack) or -math.huge
	                            for Pass: number = 1, 2 do
	                                for Index: number, Entry: any in HitPending do
	                                    local Elapsed: number = Received - Entry.timer
	                                    local Implied: number = Stamp - Entry.clock
	                                    if Entry.target == DamageTable.entityInstance and Elapsed >= 0 and Elapsed < Lifetime and (Pass == 2 or Implied >= Lowest) then
	                                        local Difference: number = TransitMin and math.abs(Implied - Center) or Index - 1
	                                        if Difference < Best then
	                                            Selected, Best = Index, Difference
	                                        end
	                                    end
	                                end
	                                if Selected then
	                                    break
	                                end
	                            end
	                        else
	                            for Index: number = #HitPending, 1, -1 do
	                                local Entry = HitPending[Index]
	                                if Entry.target == DamageTable.entityInstance and Stamp >= Entry.clock and (Stamp - Entry.clock) < 1 then
	                                    Selected = Index
	                                    break
	                                end
	                            end
	                        end
	                        local Previous: number? = TargetStamps[DamageTable.entityInstance]
	                        TargetStamps[DamageTable.entityInstance] = Stamp
	                        if Selected then
	                            local Entry = HitPending[Selected]
	                            local Transit: number = Stamp - Entry.clock
	                            local Confirmation: number = HitregTiming.MatchTransit and (Received - Entry.timer) or (tick() - Entry.sent)
	                            local Usable: boolean = not (Previous and Stamp <= Previous)
	                            if Usable and #TransitRecent >= HitregTiming.OutlierSamples then
	                                local Sorted: {number} = table.clone(TransitRecent)
	                                table.sort(Sorted)
	                                if Transit < Sorted[(#Sorted + 1) // 2] - HitregTiming.OutlierGap then
	                                    OutlierStreak += 1
	                                    if OutlierStreak > 2 then
	                                        OutlierStreak = 0
	                                        table.clear(TransitRecent)
	                                        table.clear(TransitSamples)
	                                        TransitMin = nil
	                                    else
	                                        Usable = false
	                                    end
	                                else
	                                    OutlierStreak = 0
	                                end
	                            end
	                            if not Usable then
	                                for _ = 1, Selected do
	                                    table.remove(HitPending, 1)
	                                end
	                                Selected = nil
	                            end
	                        end
	                        if Selected then
	                            local Entry = HitPending[Selected]
	                            local Transit: number = Stamp - Entry.clock
	                            local Confirmation: number = HitregTiming.MatchTransit and (Received - Entry.timer) or (tick() - Entry.sent)
	                            table.insert(TransitSamples, Transit)
	                            if #TransitSamples > HitregTiming.Window then
	                                table.remove(TransitSamples, 1)
	                            end
	                            table.insert(TransitRecent, Transit)
	                            if #TransitRecent > HitregTiming.FloorWindow then
	                                table.remove(TransitRecent, 1)
	                            end
	                            local TransitFloor: number = Transit
	                            for _, Recent: number in TransitRecent do
	                                TransitFloor = math.min(TransitFloor, Recent)
	                            end
	                            local Minimum, Maximum = Transit, Transit
	                            for _, Delay: number in TransitSamples do
	                                Minimum = math.min(Minimum, Delay)
	                                Maximum = math.max(Maximum, Delay)
	                            end
	                            HitregTiming.Spread = Maximum - Minimum
	                            if HitregTiming.MarginHold > 0 and HitregTiming.Spread > HitregTiming.Noise then
	                                HitregTiming.Peak = math.max(tick() < HitregTiming.PeakUntil and HitregTiming.Peak or 0, HitregTiming.Spread)
	                                HitregTiming.PeakUntil = tick() + HitregTiming.MarginHold
	                            end
	                            TransitMin = math.min(TransitMin and (TransitMin + 0.001) or Transit, Transit)
	                            ConfirmMin = math.min(ConfirmMin and (ConfirmMin + 0.001) or Confirmation, Confirmation)
	                            HitDeadline = math.max(HitDeadline, Entry.sent + Entry.gap + math.clamp(Transit - TransitFloor, 0, HitregTiming.ExcessCap))
	                            for _ = 1, Selected do
	                                table.remove(HitPending, 1)
	                            end
	                        end
	                    end
	                end
	                if DamageTable.fromEntity == LocalPlayer.Character and DamageTable.damageType == 0 and GhostPending[1] then
	                    table.remove(GhostPending, 1)
	                end
	            end))
	
	            if Animation.Enabled then
	                local FakeKnit = {
	                    Controllers = {
	                        ViewmodelController = {
	                            isVisible = function()
	                                return bedwars.ViewmodelController:isVisible()
	                            end,
	                            playAnimation = function(...)
	                                if LegitAura.Enabled or not store.attacking or not (ArmWrist and ArmWrist.Parent) then
	                                    bedwars.ViewmodelController:playAnimation(select(2, ...))
	                                end
	                            end
	                        }
	                    }
	                }
	                debug.setupvalue(SwordEffect, 7, FakeKnit)
	                debug.setupvalue(bedwars.ScytheController.playLocalAnimation, 3, FakeKnit)
	
	                task.spawn(function()
	                    local Started: boolean = false
	                    repeat
	                        local Viewmodel: Instance? = Camera:FindFirstChild("Viewmodel")
	                        local Hand: Instance? = Viewmodel and Viewmodel:FindFirstChild("RightHand")
	                        local Wrist: Motor6D? = Hand and Hand:FindFirstChild("RightWrist")
	                        if not Wrist then
	                            ArmWrist, ArmC0 = nil, nil
	                            Started = false
	                            task.wait()
	                            continue
	                        end
	                        if ArmWrist ~= Wrist then
	                            ArmWrist, ArmC0 = Wrist, Wrist.C0
	                            Started = false
	                        end
	                        if store.attacking then
	                            local First: boolean = not Started
	                            Started = true
	
	                            if AnimationMode.Value == "Random" then
	                                Animations.Random = {{CFrame = CFrame.Angles(math.rad(math.random(1, 360)), math.rad(math.random(1, 360)), math.rad(math.random(1, 360))), Time = 0.12}}
	                            end
	
	                            for _, v: {CFrame: CFrame, Time: number} in Animations[AnimationMode.Value] do
	                                AnimTween = TweenService:Create(ArmWrist, TweenInfo.new(First and (AnimationTween.Enabled and 0.001 or 0.1) or v.Time / AnimationSpeed.Value, Enum.EasingStyle.Linear), {
	                                    C0 = ArmC0 * v.CFrame
	                                })
	                                AnimTween:Play()
	                                AnimTween.Completed:Wait()
	                                First = false
	                                if (not Killaura.Enabled) or (not store.attacking) or Session ~= Current or not ArmWrist.Parent then
	                                    break
	                                end
	                            end
	                        elseif Started then
	                            Started = false
	                            AnimTween = TweenService:Create(ArmWrist, TweenInfo.new(AnimationTween.Enabled and 0.001 or 0.3, Enum.EasingStyle.Exponential), {
	                                C0 = ArmC0
	                            })
	                            AnimTween:Play()
	                        end
	
	                        if not Started then
	                            task.wait()
	                        end
	                    until (not Killaura.Enabled) or (not Animation.Enabled) or Session ~= Current
	                end)
	            end
	
	            local BoxData = {}
	            local FrameCount, FrameWindow, FrameTime = 0, tick(), HighHitreg.Enabled and RunService.Heartbeat:Wait() or 1 / 240
	            local FrameStep: number = FrameTime
	            if not Killaura.Enabled or Session ~= Current then
	                return
	            end
	            Killaura:Clean(RunService.Heartbeat:Connect(function(Delta: number)
	                FrameStep = Delta
	                LockFrame = Delta
	            end))
	
	            local Entities, ScanClock = {}, 0
	            local function Rescan()
	                ScanClock = 0
	            end
	            Killaura:Clean(Entity.Events.EntityAdded:Connect(Rescan))
	            Killaura:Clean(Entity.Events.EntityRemoved:Connect(Rescan))
	
	            local Attacked, SwingOnly, AttackedPool = {}, {}, {}
	            local SwingCooldown, LastHit, ProjectileIndex = 0, 0, 1
	            (function()
	                repeat
	                    if vape.ThreadFix then
	                        setthreadidentity(8)
	                    end
	
	                    local Sword, SwordMeta, SwordWhy = nil, nil, nil
	                    table.clear(Attacked)
	                    FrameCount += 1
	                    if (tick() - FrameWindow) >= 0.25 then
	                        FrameTime += (((tick() - FrameWindow) / FrameCount) - FrameTime) * 0.1
	                        FrameCount, FrameWindow = 0, tick()
	                    end
	
	                    local BlockWhy = "ok"
	                    local Blocked: boolean = Mouse.Enabled and not UserInputService:IsMouseButtonPressed(0)
	                    if Blocked then
	                        BlockWhy = "mouse"
	                    end
	                    if not Blocked and AFKCheck.Enabled and isAfk() then
	                        Blocked = true
	                        BlockWhy = "afk"
	                    end
	                    if not Blocked and GUI.Enabled and bedwars.AppController:isLayerOpen(bedwars.UILayers.MAIN) then
	                        Blocked = true
	                        BlockWhy = "gui"
	                    end
	                    if not Blocked and Attackable.Enabled then
	                        Blocked = not Entity.isAlive
	                            or (LocalPlayer.Character:GetAttribute("StunnedUntilTime") or 0) > workspace:GetServerTimeNow()
	                            or LocalPlayer.Character:FindFirstChild("elk") ~= nil
	                            or bedwars.StatusEffectUtil:isActive(LocalPlayer.Character, "frozen")
	                        if Blocked then
	                            BlockWhy = "incapacitated"
	                        end
	                    end
	                    DebugWhy = BlockWhy
	
	                    if not Blocked then
	                        Sword = Limit.Enabled and store.hand or store.tools.sword
	                        if not Sword or not Sword.tool or (typeof(Sword.tool) == 'Instance' and Sword.tool.Parent == nil) then
	                            Sword = nil
	                            SwordWhy = "no sword (empty)"
	                        elseif Limit.Enabled and (store.hand.toolType ~= "sword" or bedwars.DaoController.chargingMaid) then
	                            Sword = nil
	                            SwordWhy = store.hand.toolType ~= "sword" and "no sword (limit)" or "no sword (charging)"
	                        elseif LegitAura.Enabled and (tick() - bedwars.SwordController.lastSwing) > 0.2 then
	                            Sword = nil
	                            SwordWhy = "no sword (swing)"
	                        else
	                            SwordMeta = bedwars.ItemMeta[Sword.tool.Name]
	                        end
	                    end
	                    if not Blocked then
	                        if not Sword then
	                            DebugWhy = SwordWhy or "no sword"
	                        elseif not RemotesReady then
	                            DebugWhy = "no remote"
	                        end
	                    end
	
	                    store.attacking = false
	                    store.KillauraTarget = nil
	                    if Sword and RemotesReady then
	                        local Root: BasePart = LocalPlayer.Character and LocalPlayer.Character.PrimaryPart or Entity.character.RootPart
	                        TrackTrail((store.rootpart or Root).Position, os.clock())
	                        local PingEstimate: number = LocalPlayer:GetNetworkPing()
	                        TargetLag = math.clamp(0.06 + PingEstimate * 0.5, 0.12, 0.4)
	                        SelfLag = math.clamp(0.05 + PingEstimate * 0.4, 0.09, 0.3)
	                        SelfLagLow = math.clamp(SelfLag - 0.02, 0.05, SelfLag)
	                        SelfLagHigh = math.clamp(SelfLag + 0.02, SelfLag, 0.35)
	                        ClaimLag = math.clamp(0.03 + PingEstimate * 0.3, 0.05, 0.25)
	                        if not Entity.isAlive or (os.clock() - ScanClock) >= ScanInterval then
	                            Entities = Entity.AllPosition({
	                                Origin = Root.Position,
	                                Range = SwingRange.Value,
	                                Wallcheck = Targets.Walls.Enabled or nil,
	                                Part = "RootPart",
	                                Players = Targets.Players.Enabled,
	                                NPCs = Targets.NPCs.Enabled,
	                                Priority = Targets.Priority.Value,
	                                Sort = sortmethods[Sort.Value]
	                            })
	                            ScanClock = os.clock()
	                        end
	                        if #Entities == 0 then
	                            DebugWhy = "no targets"
	                        end
	
	                        if #Entities > 0 then
	                            if not getgenv().Healing then
	                                switchItem(Sword.tool, 0)
	                            end
	                            
	                            local SelfPosition: Vector3 = Root.Position
	                            local SendPosition: Vector3 = store.rootpart and store.rootpart.Position or SelfPosition
	                            UpdateSelfReference(os.clock(), SendPosition)
	                            local LocalFacing: Vector3 = Root.CFrame.LookVector * FlatScale
	                            local DisplayName: string = SwordMeta and SwordMeta.displayName or ""
	                            local FuryMultiplier: number = bedwars.StatusEffectUtil:isActive(LocalPlayer.Character, "fury_potion") and FuryScale or 1
	                            local SwordSpeed: number = FixedSpeeds[Sword.tool.Name] or SwordMeta and SwordMeta.sword and SwordMeta.sword.attackSpeed or 0.3
	                            local Spacing, SpeedScale, GapMin, AttackCooldown, Stock = SwordTiming.Calculate(SwordSpeed, FuryMultiplier, HighHitreg.Enabled, HitBudget, (HighHitreg.Enabled or Hitreg.Enabled) and 36 or nil)
	                            local Quantized: boolean = false -- frame quantize was stretching 0.285 -> 0.3 at 60fps (33 hits)
	                            local Variation: number = 0
	                            local Margin: number = 0
	                            -- HARD 36: interval must stay at/under 10/35; never let ghost/margin inflate it
	                            if Stock and HighHitreg.Enabled and Hitreg.Value ~= "Burst" then
	                                local Target36: number = 10 / 35
	                                Spacing = math.min(Spacing, Target36)
	                                GapMin = math.min(math.max(GapMin, AttackSpeed.Value), Target36)
	                                GhostDelay = math.min(GhostDelay, 0.002)
	                                Margin = 0
	                            elseif Stock and HighHitreg.Enabled then
	                                GapMin = math.max(math.min(GapMin, 10 / 35), AttackSpeed.Value)
	                            end
	                            local Band: number = (HighHitreg.Enabled and 10 / 35 or 10 / 34) * SpeedScale
	                            local BandFloor: number = math.max(HighHitreg.Enabled and 10 / 35 or 10 / 34, CleanFloor) * SpeedScale
	                            -- do not ceil-align spacing to frames (that alone drops 36 -> 33 on 60fps)
	                            local Precise: boolean = Stock and HighHitreg.Enabled and Hitreg.Value ~= "Burst" and not Quantized
	                            local Reach: number = getReach(Sword.tool)
	                            local RangeLimit: number = GetRangeLimit(Reach)
	
	                            table.clear(SwingOnly)
	                            for _, v: any in Entities do
	                                if not IsCombatTarget(v) then
	                                    continue
	                                end
	
	                                local Delta: Vector3 = (v.RootPart.Position - SelfPosition)
	                                local Flat: Vector3 = Delta * FlatScale
	                                if Flat.Magnitude > 0.001 and math.acos(math.clamp(LocalFacing:Dot(Flat.Unit), -1, 1)) > (math.rad(AngleSlider.Value) / 2) then
	                                    continue
	                                end
	
	                                local ActualRoot: BasePart? = v.Character.PrimaryPart
	                                local _, ServerDistance = GetTargetState(ActualRoot and ActualRoot.Position or v.RootPart.Position, v.RootPart.AssemblyLinearVelocity)
	                                local Hittable: boolean = ActualRoot ~= nil and ServerDistance <= RangeLimit
	                                local Count: number = #Attacked + #SwingOnly + 1
	                                local Target = AttackedPool[Count]
	                                if not Target then
	                                    Target = {}
	                                    AttackedPool[Count] = Target
	                                end
	                                Target.Entity = v
	                                Target.Delta = Delta
	                                Target.Hittable = Hittable
	                                Target.Check = Hittable and BoxAttackColor or BoxSwingColor
	                                table.insert(Hittable and Attacked or SwingOnly, Target)
	                                if #Attacked >= MaxTargets.Value then
	                                    break
	                                end
	                            end
	
	                            for _, Target: any in SwingOnly do
	                                if #Attacked >= MaxTargets.Value then
	                                    break
	                                end
	                                table.insert(Attacked, Target)
	                            end
	
	                            if #Attacked == 0 then
	                                DebugWhy = "out of range/fov"
	                            else
	                                DebugWhy = "active"
	                            end
	
	                            for _, Target: any in Attacked do
	                                local v: any = Target.Entity
	                                local Delta: Vector3 = Target.Delta
	                                TargetInfo.Targets[v] = tick() + 1
	
	                                local Swung: boolean = false
	                                if not store.attacking then
	                                    store.attacking = true
	                                    store.KillauraTarget = v
	                                    if not Swing.Enabled and AnimDelay < tick() and not LegitAura.Enabled then
	                                        local SwingDelay: number = math.max(SwingTime:GetRandomValue(), 0.11)
	                                        AnimDelay = tick() + SwingDelay
	                                        Swung = true
	                                        local Mount: Model? = getTinkerMount()
	                                        if Mount then
	                                            AnimDelay = tick() + math.max(SwingDelay, 0.35)
	                                            bedwars.AudioManager:playAudio(bedwars.SoundList.DRILL_ATTACK_1)
	                                            bedwars.MountAnimationController:playAnimationInMount(Mount, bedwars.AnimationType.TINKER_ATTACK, 1.85)
	                                        else
	                                            bedwars.SwordController:playSwordEffect(SwordMeta, false, {itemSkin = Sword.itemSkin})
	                                            if DisplayName:find(" Scythe") then
	                                                bedwars.ScytheController:playLocalAnimation()
	                                            end
	                                        end
	                                        SwingGap = SwingDelay
	                                        if vape.ThreadFix then
	                                            setthreadidentity(8)
	                                        end
	                                    end
	                                end
	
	                                if not Target.Hittable then
	                                    if Swung then
	                                        SwordSwingMiss:Fire("SendToServer", {
	                                            weapon = Sword.tool,
	                                            chargeRatio = 0
	                                        })
	                                        DebugWhiffs += 1
	                                    end
	                                    continue
	                                end
	
	                                local GameCooldown: number = math.max((bedwars.SwordController.lastAttack + AttackCooldown) - workspace:GetServerTimeNow(), 0)
	                                local HitDelay: number = Hitreg.Value == "Burst" and math.max(GhostDelay, AttackSpeed.Value, BurstWait) or (HighHitreg.Enabled and math.max(math.min(Spacing, 10/35), AttackSpeed.Value, GameCooldown) or math.max(HitBudget, Spacing + GhostDelay + Margin, AttackSpeed.Value, GameCooldown))
	                                local Deadline: number = math.max(SwingCooldown + HitDelay, LastHit + GapMin, tick() + GameCooldown)
	                                local Tracked: boolean = Hitreg.Value ~= "Burst" and type(v.Character:GetAttribute("LastDamageTakenTime")) == "number"
	                                local PingNow: number = LocalPlayer:GetNetworkPing()
	                                local LatencyGuard, Waiting = Tracked and PingNow >= 0.12 and (PingNow >= 0.2 or (Stock and HighHitreg.Enabled)), false
	                                if Tracked then
	                                    Deadline = math.max(Deadline, math.min(HitDeadline, LastHit + HitDelay + HitregTiming.HoldCap))
	                                end
	                                local Locked: boolean = Stock and HighHitreg.Enabled and Hitreg.Value ~= "Burst" and LocalPlayer:GetNetworkPing() < HitregTiming.LockPing
	                                if Locked then
	                                    local Latest = LockSends[#LockSends]
	                                    if Latest and not Latest.Done and os.clock() - LockSent > 0.25 + LockFrame * 2 then
	                                        Latest.Done = true
	                                        LockStamp = 0
	                                        LockOffset = nil
	                                        LockSearch = true
	                                        LockSpace = HitregTiming.LockTick * 17 + HitregTiming.LockDrift
	                                        LockTarget = LockSent + HitregTiming.LockGhost
	                                    end
	                                    if LockTarget > 0 and os.clock() - LockTarget > 0.05 then
	                                        if os.clock() - LockTarget < 10 then
	                                            LockTarget += math.ceil((os.clock() - LockTarget) / HitregTiming.LockTick) * HitregTiming.LockTick
	                                        else
	                                            LockTarget, LockStamp, LockSearch, LockOffset = 0, 0, true, nil
	                                            LockSpace = HitregTiming.LockTick * 17 + HitregTiming.LockDrift
	                                        end
	                                    end
	                                    Deadline = math.max(LastHit + HitregTiming.LockFloor, tick() + LockTarget - os.clock())
	                                end
	                                local Retry: boolean = false
	                                if RetryAt > 0 and tick() >= RetryAt then
	                                    local Unconfirmed: any = HitPending[#HitPending]
	                                    if not Unconfirmed or Unconfirmed.sent ~= LastHit then
	                                        RetryAt = 0
	                                    elseif Unconfirmed.target == v.Character then
	                                        RetryAt = 0
	                                        Retry = Tracked and (AttackRemote.GetCurrentRequests == nil or AttackRemote:GetCurrentRequests() < AttackRemote:GetRateLimit() * HitregTiming.RetryBudget)
	                                        if Retry then
	                                            Deadline = tick()
	                                            RetryUntil = tick() + HitregTiming.RetryHold
	                                        end
	                                    end
	                                end
	                                if LatencyGuard then
	                                    local Pending = HitPending[#HitPending]
	                                    if Pending and #HitPending < 3 and ConfirmMin and (ConfirmMin + FrameTime) < HitDelay and Pending.sent == LastHit then
	                                        Deadline = math.max(Deadline, LastHit + HitDelay + 0.04)
	                                        Waiting = true
	                                    end
	                                end
	                                local Remaining: number = Deadline - tick()
	                                if Precise and not Waiting and Remaining > 0 and Remaining < math.min(Locked and math.max(FrameTime, FrameStep) or math.min(FrameTime, FrameStep), 0.25) then
	                                    local Finish: number = os.clock() + Remaining
	                                    repeat until os.clock() >= Finish
	                                end
	                                if tick() >= Deadline then
	                                    local CurrentRoot: BasePart? = LocalPlayer.Character and LocalPlayer.Character.PrimaryPart
	                                    if not Entity.isAlive or CurrentRoot ~= Root or not IsCombatTarget(v) then
	                                        DebugAborts += 1
	                                        continue
	                                    end
	                                    local ActualRoot: BasePart? = v.Character.PrimaryPart
	                                    if not ActualRoot then
	                                        DebugAborts += 1
	                                        continue
	                                    end
	                                    SendPosition = store.rootpart and store.rootpart.Position or CurrentRoot.Position
	                                    UpdateSelfReference(os.clock(), SendPosition)
	                                    Delta = v.RootPart.Position - CurrentRoot.Position
	                                    local TargetPosition, ServerDistance = GetTargetState(ActualRoot.Position, v.RootPart.AssemblyLinearVelocity)
	                                    local Flat: Vector3 = Delta * FlatScale
	                                    if ServerDistance > RangeLimit or Flat.Magnitude > 0.001 and math.acos(math.clamp((CurrentRoot.CFrame.LookVector * FlatScale):Dot(Flat.Unit), -1, 1)) > (math.rad(AngleSlider.Value) / 2) then
	                                        DebugAborts += 1
	                                        continue
	                                    end
	                                    local Airborne: boolean = (v.Humanoid and v.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(v.RootPart.AssemblyLinearVelocity.Y) > 0.01
	                                    local Hit: boolean = (not Airborne) or HitRandom:NextNumber(0, 100) <= AirHits:GetRandomValue()
	                                    local HitPosition, Direction = GetSelfClaim(TargetPosition, Reach)
	                                    bedwars.SwordController.lastAttack = workspace:GetServerTimeNow()
	                                    LastAttack = tick()
	                                    store.attackReach = (Delta.Magnitude * 100) // 1 / 100
	                                    store.attackReachUpdate = tick() + 1
	                                    SwingCooldown = Retry and SwingCooldown or math.max(SwingCooldown + HitDelay, tick() - (Stock and HighHitreg.Enabled and Hitreg.Value ~= "Burst" and math.min(FrameTime, HitDelay - HitFloor * SpeedScale) or 0))
	                                    LastHit = tick()
	                                    if Hitreg.Value == "Burst" then
	                                        BurstShots += 1
	                                        if BurstShots >= BurstHits.Value then
	                                            BurstShots = 0
	                                            BurstWait = math.max(BurstDelay.Value / 1000, (BurstHits.Value * HitBudget) - ((BurstHits.Value - 1) * math.max(GhostDelay, AttackSpeed.Value, 0.03)))
	                                        else
	                                            BurstWait = math.max(GhostDelay, AttackSpeed.Value, 0.03)
	                                        end
	                                    end
	                                    if Hit then
	                                        if Tracked then
	                                            local Lifetime: number = HitregTiming.MatchTransit and GetHitLifetime() or 1
	                                            local PendingLimit: number = HitregTiming.MatchTransit and math.max(8, math.ceil(Lifetime / Spacing) + 2) or 8
	                                            while HitPending[1] and ((HitregTiming.MatchTransit and (os.clock() - HitPending[1].timer) or (tick() - HitPending[1].sent)) > Lifetime or #HitPending >= PendingLimit) do
	                                                table.remove(HitPending, 1)
	                                            end
	                                            table.insert(HitPending, {target = v.Character, sent = LastHit, timer = os.clock(), clock = workspace:GetServerTimeNow(), gap = ArrivalFloor * SpeedScale})
	                                        end
	                                        if Tracked then
	                                            local Timeout: number = math.max(0.3 + (store.ping.total or 0), LocalPlayer:GetNetworkPing() * 2 + 0.3)
	                                            if HitregTiming.MatchTransit and not ConfirmMin then
	                                                Timeout = math.max(Timeout, GetHitLifetime())
	                                            end
	                                            if Stock and HighHitreg.Enabled and Hitreg.Value ~= "Burst" and HitregTiming.RecoveryCap > 0 then
	                                                Timeout = math.max(Timeout, FrameTime * 2 + 0.1, (ConfirmMin or 0) + HitregTiming.Spread + FrameTime + 0.1)
	                                            end
	                                            table.insert(GhostPending, tick() + Timeout)
	                                        end
	                                        if Locked then
	                                            local Now: number = os.clock()
	                                            if LockTarget == 0 or math.abs(Now - LockTarget) > 0.05 then
	                                                LockTarget = Now
	                                            end
	                                            LockTarget += LockSpace
	                                            LockSent = Now
	                                            table.insert(LockSends, {Srv = workspace:GetServerTimeNow(), Done = false})
	                                            if #LockSends > 6 then
	                                                table.remove(LockSends, 1)
	                                            end
	                                        end
	                                        AttackRemote:Fire("SendToServer", {
	                                            weapon = Sword.tool,
	                                            chargedAttack = {chargeRatio = 0},
	                                            entityInstance = v.Character,
	                                            validate = {
	                                                raycast = {
	                                                    cameraPosition = {value = HitPosition},
	                                                    cursorDirection = {value = Direction}
	                                                },
	                                                targetPosition = {value = TargetPosition},
	                                                selfPosition = {value = HitPosition}
	                                            }
	                                        })
	                                        DebugShots += 1
	                                        RetryAt = 0
	                                        if Tracked and not Retry and Stock and HighHitreg.Enabled and ConfirmMin and tick() < RetryUntil then
	                                            local RetryWait: number = ConfirmMin + HitregTiming.Spread + HitregTiming.RetryMargin
	                                            RetryAt = RetryWait <= HitregTiming.RetryCap and tick() + RetryWait or 0
	                                        end
	                                        if FastHits.Enabled and not FastHitPending and tick() > LastShot then
	                                            local Projectiles = GetShots()
	                                            if #Projectiles > 0 then
	                                                ProjectileIndex += 1
	                                                if not Projectiles[ProjectileIndex] then
	                                                    ProjectileIndex = 1
	                                                end
	
	                                                local Item, Ammo, Projectile, ItemMeta = unpack(Projectiles[ProjectileIndex])
	                                                local ProjectileMeta = bedwars.ProjectileMeta[Projectile]
	                                                if tick() > (FireRates[Item.itemType] or 0) and ProjectileMeta and type(ProjectileMeta.launchVelocity) == "number" then
	                                                    local ProjectileSpeed, Gravity = ProjectileMeta.launchVelocity, ProjectileMeta.gravitationalAcceleration or 196.2
	                                                    local OldHotbar, OldTool = store.inventory.hotbarSlot, store.hand.tool
	                                                    local Hotbar = getHotbar(Item.tool)
	                                                    if Hotbar then
	                                                        switchItem(Item.tool, 0.1)
	                                                        if Legit.Enabled then
	                                                            hotbarSwitch(Hotbar)
	                                                        end
	                                                    end
	
	                                                    local RootPosition: Vector3 = v.RootPart.Position
	                                                    local ShootPosition: Vector3 = (CFrame.new(SendPosition, RootPosition) * CFrame.new(Vector3.new(-bedwars.BowConstantsTable.RelX, -bedwars.BowConstantsTable.RelY, -bedwars.BowConstantsTable.RelZ))).Position
	                                                    local AimPosition, _, TravelTime = Prediction.SolveTrajectory(ShootPosition, ProjectileSpeed, Gravity, RootPosition, v.RootPart.AssemblyLinearVelocity, workspace.Gravity, v.HipHeight, v.Jumping and 42.6 or nil, nil, v.Humanoid.FloorMaterial == Enum.Material.Air or math.abs(v.RootPart.AssemblyLinearVelocity.Y) > 0.01, v.RootPart.Position, v.RootPart, nil, true)
	                                                    local Clear: boolean = false
	                                                    if AimPosition and TravelTime then
	                                                        local IgnoreList: {Instance} = {Camera, LocalPlayer.Character}
	                                                        for _, Ent: any in Entity.List do
	                                                            if Ent.Character then
	                                                                table.insert(IgnoreList, Ent.Character)
	                                                            end
	                                                        end
	                                                        ArcCheck.FilterDescendantsInstances = IgnoreList
	                                                        Clear = Prediction.IsTrajectoryClear(ShootPosition, AimPosition - ShootPosition, Gravity, TravelTime, ArcCheck)
	                                                    end
	                                                    if AimPosition and Clear then
	                                                        local ShotDirection, ShotId = CFrame.lookAt(ShootPosition, AimPosition).LookVector, bedwars.IdUtil.generateId(8)
	
	                                                        FastHitPending = true
	                                                        watchProjectile(ShotId, ShootPosition, ShotDirection * ProjectileSpeed, Gravity, v, ProjectileMeta.lifetimeSec)
	                                                        Prediction.trackShot(v.RootPart)
	                                                        FireRates[Item.itemType] = tick() + (ItemMeta.fireDelaySec or 0.1)
	                                                        LastShot = tick() + FireRate.Value
	                                                        task.spawn(function()
	                                                            local Response = ProjectileRemote:Fire("CallServer",
	                                                                Item.tool,
	                                                                Ammo,
	                                                                Projectile,
	                                                                ShootPosition,
	                                                                SendPosition,
	                                                                ShotDirection * ProjectileSpeed,
	                                                                ShotId,
	                                                                bedwars.getShotData(Item.itemType),
	                                                                workspace:GetServerTimeNow() - ((store.ping.total or 0) / 10)
	                                                            )
	                                                            FastHitPending = false
	                                                            if type(Response) == "table" and Response.accepted then
	                                                                bedwars.playLaunchSound(Item, ItemMeta)
	                                                            end
	                                                        end)
	                                                    end
	                                                    if OldTool then
	                                                        switchItem(OldTool)
	                                                    end
	                                                    task.spawn(function()
	                                                        if Legit.Enabled then
	                                                            hotbarSwitch(OldHotbar)
	                                                        end
	                                                    end)
	                                                end
	                                            end
	                                        end
	                                    else
	                                        SwordSwingMiss:Fire("SendToServer", {
	                                            weapon = Sword.tool,
	                                            chargeRatio = 0
	                                        })
	                                        DebugWhiffs += 1
	                                    end
	                                end
	                            end
	                        end
	                    else
	                        ScanClock = 0
	                    end
	
	                    do
	                        local Ghosted: boolean = false
	                        local Recovery: boolean = HighHitreg.Enabled and Hitreg.Value ~= "Burst" and SwordMeta and SwordMeta.sword and SwordMeta.sword.attackSpeed == 0.3 and HitregTiming.RecoveryCap > 0 or false
	                        if #Attacked == 0 then
	                            table.clear(GhostPending)
	                        end
	                        while GhostPending[1] and tick() > GhostPending[1] do
	                            table.remove(GhostPending, 1)
	                            Ghosted = true
	                        end
	
	                        if Ghosted then
	                            RetryUntil = tick() + HitregTiming.RetryHold
	                            GhostCount = (tick() < GhostWindow and GhostCount or 0) + 1
	                            GhostWindow = tick() + 5
	                            if GhostCount > (Recovery and 0 or 1) and tick() > GhostStep then
	                                GhostStep = tick() + 1
	                                GhostHold = tick() + (Recovery and HitregTiming.MarginHold or HighHitreg.Enabled and 2 or 10)
	                                GhostDelay = math.min(GhostDelay + (Recovery and HitregTiming.RecoveryStep or HighHitreg.Enabled and 0.001 or 0.003), Recovery and HitregTiming.RecoveryCap or HighHitreg.Enabled and (10 / 35 - CleanFloor) or 0.1)
	                            end
	                        elseif GhostDelay > 0 and tick() > GhostHold then
	                            GhostHold = tick() + (Recovery and HitregTiming.MarginHold or HighHitreg.Enabled and 2 or 10)
	                            GhostDelay = math.max(GhostDelay - (HighHitreg.Enabled and 0.001 or 0.003), 0)
	                        end
	                    end
	
	                    if #Attacked > 0 then
	                        ContinueUntil = tick() + (ContinueSwing:GetRandomValue() / 1000)
	                    elseif Sword and SwordMeta and tick() < ContinueUntil and AnimDelay < tick() and not Swing.Enabled and not LegitAura.Enabled then
	                        local SwingDelay: number = math.max(SwingTime:GetRandomValue(), 0.11)
	                        AnimDelay = tick() + SwingDelay
	                        local Mount: Model? = getTinkerMount()
	                        if Mount then
	                            AnimDelay = tick() + math.max(SwingDelay, 0.35)
	                            bedwars.AudioManager:playAudio(bedwars.SoundList.DRILL_ATTACK_1)
	                            bedwars.MountAnimationController:playAnimationInMount(Mount, bedwars.AnimationType.TINKER_ATTACK, 1.85)
	                        else
	                            bedwars.SwordController:playSwordEffect(SwordMeta, false, {itemSkin = Sword.itemSkin})
	                        end
	                        SwingGap = SwingDelay
	                        SwordSwingMiss:Fire("SendToServer", {
	                            weapon = Sword.tool,
	                            chargeRatio = 0
	                        })
	                        DebugWhiffs += 1
	                    end
	
	                    UpdateVisuals(Attacked, BoxData)

                    if HitregDebug.Enabled and tick() - DebugAt > 1.5 then
                        DebugAt = tick()
                        local WeaponState = string.format("%s/%s",
                            store.hand and store.hand.toolType or "-",
                            store.tools and store.tools.sword and store.tools.sword.itemType or "-")
                        print(string.format("[NYX hitreg] ping=%.0fms lag=%.2f/%.2f/%.2f transit=%s confirm=%s spread=%.3f ghost=%.3f pend=%d/%d frame=%.1fms shots=%d whiffs=%d ready=%s why=%s abort=%d weapon=%s",
                            LocalPlayer:GetNetworkPing() * 1000, TargetLag, SelfLag, ClaimLag,
                            TransitMin and string.format("%.3f", TransitMin) or "n/a",
                            ConfirmMin and string.format("%.3f", ConfirmMin) or "n/a",
                            HitregTiming.Spread, GhostDelay, #HitPending, #GhostPending, FrameTime * 1000,
                            DebugShots, DebugWhiffs, RemotesReady and "yes" or "no", DebugWhy, DebugAborts, WeaponState))
                    end
	
	                    if Face.Enabled and Attacked[1] then
	                        local Facing: BasePart = LocalPlayer.Character and LocalPlayer.Character.PrimaryPart or Entity.character.RootPart
	                        local FlatPosition: Vector3 = Attacked[1].Entity.RootPart.Position * FlatScale
	                        Facing.CFrame = CFrame.lookAt(Facing.Position, Vector3.new(FlatPosition.X, Facing.Position.Y + 0.001, FlatPosition.Z))
	                    end
	
	                    task.wait()
	                until not Killaura.Enabled or Session ~= Current
	            end)()
	        else
	            store.KillauraTarget = nil
	            table.clear(GhostPending)
	            table.clear(HitPending)
	            table.clear(TransitSamples)
	            table.clear(TransitRecent)
	            HitregTiming.Spread = 0
	            HitregTiming.Peak = 0
	            HitregTiming.PeakUntil = 0
	            HitDeadline, TransitMin, ConfirmMin = 0, nil, nil
	            for _, v: BoxHandleAdornment in Boxes do
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                v.Adornee = nil
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                v.Size = Vector3.zero
	            end
	            for _, v: Part in Particles do
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                v.Parent = nil
	                ParticleShown[v] = false
	            end
	            debug.setupvalue(SwordEffect, 7, bedwars.Knit)
	            debug.setupvalue(bedwars.ScytheController.playLocalAnimation, 3, bedwars.Knit)
	            if bedwars.SwordController.playSwordEffect == SwingHook then
	                bedwars.SwordController.playSwordEffect = OldSwing
	            end
	            OldSwing = nil
	            SwingHook = nil
	            LastAttack = 0
	            store.attacking = false
	            if ArmC0 and ArmWrist and ArmWrist.Parent then
	                AnimTween = TweenService:Create(ArmWrist, TweenInfo.new(AnimationTween.Enabled and 0.001 or 0.3, Enum.EasingStyle.Exponential), {
	                    C0 = ArmC0
	                })
	                AnimTween:Play()
	            end
	
	            if UserInputService.TouchEnabled then
	                pcall(function()
	                    LocalPlayer.PlayerGui.MobileUI["2"].Visible = true
	                end)
	            end
	        end
	    end,
	    Tooltip = "Attack players around you\nwithout aiming at them."
	})
	
	Targets = Killaura:CreateTargets({
	    Players = true,
	    NPCs = true
	})
	local Methods: {string} = {"Damage", "Distance"}
	for _, v: string in sortlist do
	    if not table.find(Methods, v) then
	        table.insert(Methods, v)
	    end
	end
	SwingRange = Killaura:CreateSlider({
	    Name = "Swing range",
	    Min = 1,
	    Max = 28,
	    Default = 28,
	    Suffix = function(Val: number)
	        return Val == 1 and "stud" or "studs"
	    end
	})
	AttackRange = Killaura:CreateSlider({
	    Name = "Attack range",
	    Min = 1,
	    Max = 18.1,
	    Default = 18.1,
	    Suffix = function(Val: number)
	        return Val == 1 and "stud" or "studs"
	    end,
	    Tooltip = "Maximum distance to attack a target, including targets above or below you\nMeasured where the server sees both of you, so a target running at you has less reach than one running away"
	})
	Killaura:CreateButton({
	    Name = "Sync to legit ranges",
	    Function = function()
	        local Reach: number = getReach(store.tools.sword and store.tools.sword.tool)
	        SwingRange:SetValue(Reach)
	        AttackRange:SetValue(Reach)
	    end,
	    Tooltip = "Drops every range down to what the sword in your toolset actually reaches"
	})
	AngleSlider = Killaura:CreateSlider({
	    Name = "Max angle",
	    Min = 1,
	    Max = 360,
	    Default = 360
	})
	AirHits = Killaura:CreateTwoSlider({
	    Name = "Air hit chance",
	    Min = 0,
	    Max = 100,
	    DefaultMin = 100,
	    DefaultMax = 100,
	    Tooltip = "Chance to land a hit while the target is off the ground, rolled fresh between the two values on every swing"
	})
	SwingTime = Killaura:CreateTwoSlider({
	    Name = "Swing time",
	    Min = 0.11,
	    Max = 2,
	    DefaultMin = 0.11,
	    DefaultMax = 0.11,
	    Decimal = 100,
	    Tooltip = "Seconds between swing animations, rolled fresh between the two values on every swing"
	})
	AttackSpeed = Killaura:CreateSlider({
	    Name = "Attack speed",
	    Min = 0,
	    Max = 1,
	    Decimal = 100,
	    Default = 0,
	    Suffix = function(Val: number)
	        return Val == 1 and "second" or "seconds"
	    end
	})
	HighHitreg = Killaura:CreateToggle({
	    Name = "Max Hitreg",
	    Default = true,
	    Function = function(Callback: boolean)
	        GhostDelay, GhostHold, GhostStep, GhostCount, GhostWindow = 0, 0, 0, 0, 0
	        RetryAt, RetryUntil = 0, 0
	        table.clear(GhostPending)
	        table.clear(HitPending)
	        table.clear(TransitSamples)
	        table.clear(TransitRecent)
	        HitregTiming.Spread = 0
	        HitregTiming.Peak = 0
	        HitregTiming.PeakUntil = 0
	        HitDeadline, TransitMin, ConfirmMin = 0, nil, nil
	    end,
	    Tooltip = "Adapts sword timing to reduce ghost hits"
	})
	local LoadHighHitreg, SaveHighHitreg = HighHitreg.Load, HighHitreg.Save
	function HighHitreg:Load(Data)
	    if Data.Version ~= 1 then
	        Data = table.clone(Data)
	        Data.Enabled = true
	    end
	
	    LoadHighHitreg(self, Data)
	end
	
	function HighHitreg:Save(Data)
	    SaveHighHitreg(self, Data)
	    Data[self.Name].Version = 1
	end
	Hitreg = HighHitreg
	Hitreg.Value = "Stable" -- Stable = continuous 36; Burst handled elsewhere
	HitregDebug = Killaura:CreateToggle({
	    Name = "Hitreg debug",
	    Default = false,
	    Tooltip = "Prints measured ping, lag compensation, transit and confirm timings to the console"
	})
	MaxTargets = Killaura:CreateSlider({
	    Name = "Max targets",
	    Min = 1,
	    Max = 5,
	    Default = 5
	})
	Sort = Killaura:CreateDropdown({
	    Name = "Target Mode",
	    List = Methods
	})
	FastHits = Killaura:CreateToggle({
	    Name = "Fast Hits",
	    Function = function(Callback: boolean)
	        Legit.Object.Visible = Callback
	        FireRate.Object.Visible = Callback
	        Whitelist.Object.Visible = Callback
	        UseSophia.Object.Visible = Callback
	        UseWhim.Object.Visible = Callback
	        UseNazar.Object.Visible = Callback
	        UseUmeko.Object.Visible = Callback
	        UseLasso.Object.Visible = Callback
	    end,
	    Default = false,
	    Tooltip = "Deals more damage quicker using projectiles"
	})
	Whitelist = Killaura:CreateTextList({
	    Name = "Projectiles",
	    Default = {"arrow", "snowball"},
	    Darker = true,
	    Visible = false,
	    Tooltip = "Projectiles to use for fasthits"
	})
	UseSophia = Killaura:CreateToggle({
	    Name = "Use sophia",
	    Darker = true,
	    Visible = false,
	    Tooltip = "Also shoots sophia's frost staff, swapping it out of mist mode on its own"
	})
	UseWhim = Killaura:CreateToggle({
	    Name = "Use whim",
	    Darker = true,
	    Visible = false,
	    Tooltip = "Also casts whim's magic book, follows whatever element you have cycled"
	})
	UseNazar = Killaura:CreateToggle({
	    Name = "Use nazar",
	    Darker = true,
	    Visible = false,
	    Tooltip = "Also shoots nazar's life bow, crossbow and headhunter"
	})
	UseUmeko = Killaura:CreateToggle({
	    Name = "Use umeko",
	    Darker = true,
	    Visible = false,
	    Tooltip = "Also throws umeko's chakram, waiting for it to come back between throws"
	})
	UseLasso = Killaura:CreateToggle({
	    Name = "Use Lasso",
	    Darker = true,
	    Visible = false,
	    Tooltip = "Also throws lassy's lasso, waiting out its cooldown between throws"
	})
	Legit = Killaura:CreateToggle({
	    Name = "Legit Switch",
	    Darker = true,
	    Visible = false
	})
	FireRate = Killaura:CreateSlider({
	    Name = "Fire rate",
	    Suffix = "seconds",
	    Min = 0,
	    Max = 2,
	    Decimal = 100,
	    Darker = true,
	    Visible = false,
	    Default = 0.05
	})
	ContinueSwing = Killaura:CreateTwoSlider({
	    Name = "Continue swing",
	    Min = 0,
	    Max = 1000,
	    DefaultMin = 0,
	    DefaultMax = 0,
	    Darker = true,
	    Tooltip = "Keeps playing the swing animation for a random amount of ms after you stop targeting"
	})
	Mouse = Killaura:CreateToggle({Name = "Require mouse down"})
	AFKCheck = Killaura:CreateToggle({
	    Name = "AFK check",
	    Tooltip = "Stops attacking once you have not touched your mouse or keyboard for 30 seconds"
	})
	Attackable = Killaura:CreateToggle({Name = "Attackable check"})
	Swing = Killaura:CreateToggle({Name = "No Swing"})
	GUI = Killaura:CreateToggle({Name = "GUI check"})
	Killaura:CreateToggle({
	    Name = "Show target",
	    Function = function(Callback: boolean)
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        BoxSwingColor.Object.Visible = Callback
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        BoxAttackColor.Object.Visible = Callback
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        BoxAttackTween.Object.Visible = Callback
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        BoxAttackSpeed.Object.Visible = Callback
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        BoxAttackSpeedEnd.Object.Visible = Callback
	        if Callback then
	            for i: number = 1, 10 do
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                local Box: BoxHandleAdornment = Instance.new("BoxHandleAdornment")
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Box.Adornee = nil
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Box.AlwaysOnTop = true
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Box.Size = Vector3.zero
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Box.CFrame = CFrame.new(0, -0.5, 0)
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Box.ZIndex = 0
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Box.Parent = vape.gui
	                Boxes[i] = Box
	            end
	        else
	            for _, v: BoxHandleAdornment in Boxes do
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                v:Destroy()
	            end
	            table.clear(Boxes)
	        end
	    end
	})
	local EasingStyles: {string} = {"Bounce"}
	for _, v: EnumItem in Enum.EasingStyle:GetEnumItems() do
	    if not table.find(EasingStyles, v.Name) then
	        table.insert(EasingStyles, v.Name)
	    end
	end
	BoxAttackTween = Killaura:CreateDropdown({
	    Name = "Box Animation",
	    List = EasingStyles,
	    Darker = true,
	    Visible = false
	})
	BoxAttackSpeed = Killaura:CreateSlider({
	    Name = "Start Animation Speed",
	    Min = 0,
	    Max = 10,
	    Default = 0.9,
	    Decimal = 30,
	    Darker = true,
	    Visible = false
	})
	BoxAttackSpeedEnd = Killaura:CreateSlider({
	    Name = "End Animation Speed",
	    Min = 0,
	    Max = 10,
	    Default = 1.4,
	    Decimal = 30,
	    Darker = true,
	    Visible = false
	})
	BoxSwingColor = Killaura:CreateColorSlider({
	    Name = "Target Color",
	    Darker = true,
	    DefaultHue = 0.6,
	    DefaultOpacity = 0.5,
	    Visible = false
	})
	BoxAttackColor = Killaura:CreateColorSlider({
	    Name = "Attack Color",
	    Darker = true,
	    DefaultOpacity = 0.5,
	    Visible = false
	})
	Killaura:CreateToggle({
	    Name = "Target particles",
	    Function = function(Callback: boolean)
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        ParticleTexture.Object.Visible = Callback
	        ParticleColor1.Object.Visible = Callback
	        ParticleColor2.Object.Visible = Callback
	        ParticleSize.Object.Visible = Callback
	        if Callback then
	            for i: number = 1, 10 do
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                local Part: Part = Instance.new("Part")
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Part.Size = Vector3.new(2, 4, 2)
	                Part.Anchored = true
	                Part.CanCollide = false
	                Part.Transparency = 1
	                Part.CanQuery = false
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Part.Parent = Killaura.Enabled and Camera or nil
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                local Emitter: ParticleEmitter = Instance.new("ParticleEmitter")
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Emitter.Brightness = 1.5
	                Emitter.Size = NumberSequence.new(ParticleSize.Value)
	                Emitter.Shape = Enum.ParticleEmitterShape.Sphere
	                Emitter.Texture = ParticleTexture.Value
	                Emitter.Transparency = NumberSequence.new(0)
	                Emitter.Lifetime = NumberRange.new(0.4)
	                Emitter.Speed = NumberRange.new(16)
	                Emitter.Rate = 128
	                Emitter.Drag = 16
	                Emitter.ShapePartial = 1
	                Emitter.Color = ColorSequence.new({
	                    ColorSequenceKeypoint.new(0, Color3.fromHSV(ParticleColor1.Hue, ParticleColor1.Sat, ParticleColor1.Value)),
	                    ColorSequenceKeypoint.new(1, Color3.fromHSV(ParticleColor2.Hue, ParticleColor2.Sat, ParticleColor2.Value))
	                })
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                Emitter.Parent = Part
	                Particles[i] = Part
	            end
	        else
	            for _, v: Part in Particles do
	                if vape.ThreadFix then
	                    setthreadidentity(8)
	                end
	                v:Destroy()
	            end
	            table.clear(Particles)
	        end
	    end
	})
	ParticleTexture = Killaura:CreateTextBox({
	    Name = "Texture",
	    Function = function()
	        for _, v: Part in Particles do
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.ParticleEmitter.Texture = ParticleTexture.Value
	        end
	    end,
	    Default = "rbxassetid://14736249347",
	    Darker = true,
	    Visible = false
	})
	ParticleColor1 = Killaura:CreateColorSlider({
	    Name = "Color Begin",
	    Function = function(Hue: number, Sat: number, Val: number)
	        for _, v: Part in Particles do
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.ParticleEmitter.Color = ColorSequence.new({
	                ColorSequenceKeypoint.new(0, Color3.fromHSV(Hue, Sat, Val)),
	                ColorSequenceKeypoint.new(1, Color3.fromHSV(ParticleColor2.Hue, ParticleColor2.Sat, ParticleColor2.Value))
	            })
	        end
	    end,
	    Darker = true,
	    Visible = false
	})
	ParticleColor2 = Killaura:CreateColorSlider({
	    Name = "Color End",
	    Function = function(Hue: number, Sat: number, Val: number)
	        for _, v: Part in Particles do
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.ParticleEmitter.Color = ColorSequence.new({
	                ColorSequenceKeypoint.new(0, Color3.fromHSV(ParticleColor1.Hue, ParticleColor1.Sat, ParticleColor1.Value)),
	                ColorSequenceKeypoint.new(1, Color3.fromHSV(Hue, Sat, Val))
	            })
	        end
	    end,
	    Darker = true,
	    Visible = false
	})
	ParticleSize = Killaura:CreateSlider({
	    Name = "Size",
	    Min = 0,
	    Max = 1,
	    Decimal = 100,
	    Function = function(Val: number)
	        for _, v: Part in Particles do
	            if vape.ThreadFix then
	                setthreadidentity(8)
	            end
	            v.ParticleEmitter.Size = NumberSequence.new(Val)
	        end
	    end,
	    Default = 0.2,
	    Darker = true,
	    Visible = false
	})
	Face = Killaura:CreateToggle({Name = "Face target"})
	Animation = Killaura:CreateToggle({
	    Name = "Custom Animation",
	    Function = function(Callback: boolean)
	        if vape.ThreadFix then
	            setthreadidentity(8)
	        end
	        AnimationMode.Object.Visible = Callback
	        AnimationTween.Object.Visible = Callback
	        AnimationSpeed.Object.Visible = Callback
	        if Killaura.Enabled then
	            Killaura:Toggle()
	            Killaura:Toggle()
	        end
	    end
	})
	local AnimationNames: {string} = {}
	for Name: string in Animations do
	    if Name ~= "Normal" then
	        table.insert(AnimationNames, Name)
	    end
	end
	table.sort(AnimationNames)
	table.insert(AnimationNames, 1, "Normal")
	AnimationMode = Killaura:CreateDropdown({
	    Name = "Animation Mode",
	    List = AnimationNames,
	    Darker = true,
	    Visible = false
	})
	AnimationSpeed = Killaura:CreateSlider({
	    Name = "Animation Speed",
	    Min = 0,
	    Max = 2,
	    Default = 1,
	    Decimal = 10,
	    Darker = true,
	    Visible = false
	})
	AnimationTween = Killaura:CreateToggle({
	    Name = "No Tween",
	    Darker = true,
	    Visible = false
	})
	Limit = Killaura:CreateToggle({
	    Name = "Limit to items",
	    Function = function(Callback: boolean)
	        if UserInputService.TouchEnabled and Killaura.Enabled then
	            pcall(function()
	                LocalPlayer.PlayerGui.MobileUI["2"].Visible = Callback
	            end)
	        end
	    end,
	    Tooltip = "Only attacks when the sword is held"
	})
	LegitAura = Killaura:CreateToggle({
	    Name = "Swing only",
	    Tooltip = "Only attacks while swinging manually"
	})
end)


run(function()
    local Value
    local CameraDir
    local LimitItems
    local ChangeDir
    local AutoDisable
    local DisableAfter
    local start
    local JumpTick, JumpSpeed, Direction = tick(), 0
    local jumpWasActive = false
    local arcStart, arcEnd
	local function horizontalDirection(direction)
		local flat = direction and Vector3.new(direction.X, 0, direction.Z) or Vector3.zero
		if flat.Magnitude > 0.001 then return flat.Unit end
		local look = entitylib.isAlive and entitylib.character.RootPart.CFrame.LookVector or Vector3.zAxis
		flat = Vector3.new(look.X, 0, look.Z)
		return flat.Magnitude > 0.001 and flat.Unit or Vector3.zAxis
	end
    local projectileRemote = {InvokeServer = function() end}
    task.spawn(function()
        projectileRemote = bedwars.Client:Get(remotes.FireProjectile).instance
    end)

    local function launchProjectile(item, pos, proj, speed, dir)
        if not pos then return end

        pos = pos - dir * 0.1
        local shootPosition = (CFrame.lookAlong(pos, Vector3.new(0, -speed, 0)) * CFrame.new(Vector3.new(-bedwars.BowConstantsTable.RelX, -bedwars.BowConstantsTable.RelY, -bedwars.BowConstantsTable.RelZ)))
        switchItem(item.tool, 0)
        task.wait(0.1)
        bedwars.ProjectileController:createLocalProjectile(bedwars.ProjectileMeta[proj], proj, proj, shootPosition.Position, '', shootPosition.LookVector * speed, {drawDurationSeconds = 1})
        if projectileRemote:InvokeServer(item.tool, proj, proj, shootPosition.Position, pos, shootPosition.LookVector * speed, httpService:GenerateGUID(true), {drawDurationSeconds = 1}, workspace:GetServerTimeNow() - 0.045) then
			local itemMeta = bedwars.ItemMeta[item.itemType]
			local source = itemMeta and itemMeta.projectileSource
			local shoot = source and type(source.launchSound) == 'table' and #source.launchSound > 0 and source.launchSound or nil
			shoot = shoot and shoot[math.random(1, #shoot)] or nil
            if shoot then
                bedwars.SoundManager:playSound(shoot)
            end
        end
    end

    local LongJumpMethods = {
        cannon = function(_, pos, dir)
            pos = pos - Vector3.new(0, (entitylib.character.HipHeight + (entitylib.character.RootPart.Size.Y / 2)) - 3, 0)
            local rounded = Vector3.new(math.round(pos.X / 3) * 3, math.round(pos.Y / 3) * 3, math.round(pos.Z / 3) * 3)
            bedwars.placeBlock(rounded, 'cannon', false)

            task.delay(0, function()
                local block, blockpos = getPlacedBlock(rounded)
                if block and block.Name == 'cannon' and (entitylib.character.RootPart.Position - block.Position).Magnitude < 20 then
                    local breaktype = bedwars.ItemMeta[block.Name].block.breakType
                    local tool = getBreakTool(breaktype)
                    if tool then
                        switchItem(tool.tool)
                    end

                    bedwars.Client:Get(remotes.CannonAim):SendToServer({
                        cannonBlockPos = blockpos,
                        lookVector = dir
                    })

                    local broken = 0.1
                    if bedwars.BlockController:calculateBlockDamage(lplr, {blockPosition = blockpos}) < block:GetAttribute('Health') then
                        broken = 0.4
                        bedwars.breakBlock(block, true, true)
                    end

                    task.delay(broken, function()
                        for _ = 1, 3 do
                            local call = bedwars.Client:Get(remotes.CannonLaunch):CallServer({cannonBlockPos = blockpos})
                            if call then
                                bedwars.breakBlock(block, true, true)
                                JumpSpeed = 5.25 * Value.Value
                                JumpTick = tick() + 2.3
								Direction = horizontalDirection(dir)
                                break
                            end
                            task.wait(0.1)
                        end
                    end)
                end
            end)
        end,
        cat = function(_, _, dir)
            LongJump:Clean(vapeEvents.CatPounce.Event:Connect(function()
                JumpSpeed = 4 * Value.Value
                JumpTick = tick() + 2.5
				Direction = horizontalDirection(dir)
                entitylib.character.RootPart.Velocity = Vector3.zero
            end))

            
            
            
            
            if bedwars.CatController and typeof(bedwars.CatController.leap) == 'function' then
                local controller = bedwars.CatController
                local original = controller.leap
                local hook
                hook = function(...)
                    vapeEvents.CatPounce:Fire()
                    return original(...)
                end
                controller.leap = hook
                LongJump:Clean(function()
                    if controller.leap == hook then
                        controller.leap = original
                    end
                end)
            end

            if not bedwars.AbilityController:canUseAbility('CAT_POUNCE') then
                repeat task.wait() until bedwars.AbilityController:canUseAbility('CAT_POUNCE') or not LongJump.Enabled
            end

            if bedwars.AbilityController:canUseAbility('CAT_POUNCE') and LongJump.Enabled then
                bedwars.AbilityController:useAbility('CAT_POUNCE')
            end
        end,
        fireball = function(item, pos, dir)
            launchProjectile(item, pos, 'fireball', 60, dir)
        end,
        grappling_hook = function(item, pos, dir)
            launchProjectile(item, pos, 'grappling_hook_projectile', 140, dir)
        end,
        jadeHammer = function(item, _, dir)
            local jade = AetherMatchRuntime and AetherMatchRuntime.Jade
            if jade then
                local result = jade:ActivateForTraversal('LongJump', dir, function()
                    return not LongJump.Enabled
                end)
                if not result.confirmed or not LongJump.Enabled then return end
                JumpSpeed = 1.4 * Value.Value
                JumpTick = tick() + 2.5
				Direction = horizontalDirection(dir)
                return
            end

            local ability = getJadeAbility(item)
            if not bedwars.AbilityController:canUseAbility(ability) then
                repeat
                    task.wait()
                    ability = getJadeAbility(item)
                until bedwars.AbilityController:canUseAbility(ability) or not LongJump.Enabled
            end
            if bedwars.AbilityController:canUseAbility(ability) and LongJump.Enabled then
                if not activateJadeTool(item) then bedwars.AbilityController:useAbility(ability) end
                local deadline = tick() + 0.75
                repeat
                    task.wait()
                until not bedwars.AbilityController:canUseAbility(ability) or tick() >= deadline or not LongJump.Enabled
                if not LongJump.Enabled or bedwars.AbilityController:canUseAbility(ability) then return end
                JumpSpeed = 1.4 * Value.Value
                JumpTick = tick() + 2.5
				Direction = horizontalDirection(dir)
            end
        end,
        tnt = function(item, pos, dir)
            pos = pos - Vector3.new(0, (entitylib.character.HipHeight + (entitylib.character.RootPart.Size.Y / 2)) - 3, 0)
            local rounded = Vector3.new(math.round(pos.X / 3) * 3, math.round(pos.Y / 3) * 3, math.round(pos.Z / 3) * 3)
            start = Vector3.new(rounded.X, start.Y, rounded.Z) + (dir * (item.itemType == 'pirate_gunpowder_barrel' and 2.6 or 0.2))
            bedwars.placeBlock(rounded, item.itemType, false)
        end,
        wood_dao = function(item, pos, dir)
            if (lplr.Character:GetAttribute('CanDashNext') or 0) > workspace:GetServerTimeNow() or not bedwars.AbilityController:canUseAbility('dash') then
                repeat task.wait() until (lplr.Character:GetAttribute('CanDashNext') or 0) < workspace:GetServerTimeNow() and bedwars.AbilityController:canUseAbility('dash') or not LongJump.Enabled
            end

            if LongJump.Enabled then
                bedwars.SwordController.lastAttack = workspace:GetServerTimeNow()
                switchItem(item.tool, 0.1)
                replicatedStorage['events-@easy-games/game-core:shared/game-core-networking@getEvents.Events'].useAbility:FireServer('dash', {
                    direction = dir,
                    origin = pos,
                    weapon = item.itemType
                })
                JumpSpeed = 4.5 * Value.Value
                JumpTick = tick() + 2.4
				Direction = horizontalDirection(dir)
            end
        end
    }
    for _, v in {'stone_dao', 'iron_dao', 'diamond_dao', 'emerald_dao'} do
        LongJumpMethods[v] = LongJumpMethods.wood_dao
    end
    for _, hammer in jadeHammerNames do
        LongJumpMethods[hammer] = LongJumpMethods.jadeHammer
    end
    LongJumpMethods.void_axe = LongJumpMethods.jadeHammer
    LongJumpMethods.siege_tnt = LongJumpMethods.tnt
    LongJumpMethods.pirate_gunpowder_barrel = LongJumpMethods.tnt

	local function heldLongJumpMethod()
		local hand = store.hand
		local handValue = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
		local tool = handValue and handValue.Value or nil
		local itemType
		if tool then
			itemType = tool.Name
		else
			tool = hand and hand.tool
			itemType = hand and hand.itemType
		end
		if not tool then return nil end
		local raw = itemType or tool.Name
		local normalized = tostring(raw):lower():gsub('[%s%-]+', '_')
		local method = LongJumpMethods[raw] or LongJumpMethods[normalized]
		local jadeName = isJadeHammerName(normalized)
		if jadeName then method = LongJumpMethods.jadeHammer end
		if not method then return nil end
		local item = getItem(raw) or getItem(normalized)
		if jadeName and AetherMatchRuntime and AetherMatchRuntime.Jade then
			item = AetherMatchRuntime.Jade:GetBestHammer() or item
		end
		item = item or {itemType = normalized, tool = tool, amount = hand and hand.amount or 1}
		return method, item, normalized
	end

    LongJump = vape.Categories.Blatant:CreateModule({
        Name = 'LongJump',
        Function = function(callback)
            frictionTable.LongJump = callback or nil
            updateVelocity()
            if callback then
                if AutoDisable.Enabled then
                    task.spawn(function()
                        task.wait(DisableAfter.Value)
                        if not LongJump.Enabled then return end
                        notif('LongJump', 'Hit Auto Disable time, <font color="#f75454">Disabling</font>!', 2, 'info')
                        LongJump:Toggle()
                    end)
                end
				if LimitItems and LimitItems.Enabled and not heldLongJumpMethod() then
                    frictionTable.LongJump = nil
                    updateVelocity()
                    notif('LongJump', 'Hold a long-jump item to use it (Limit to items is on).', 4)
                    return task.spawn(function() if LongJump.Enabled then LongJump:Toggle() end end)
                end
                LongJump:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
                    
                    if LimitItems and LimitItems.Enabled then return end
                    if damageTable.entityInstance == lplr.Character and damageTable.fromEntity == lplr.Character and (not damageTable.knockbackMultiplier or not damageTable.knockbackMultiplier.disabled) then
                        local knockbackBoost = bedwars.KnockbackUtil.calculateKnockbackVelocity(Vector3.one, 1, {
                            vertical = 0,
                            horizontal = (damageTable.knockbackMultiplier and damageTable.knockbackMultiplier.horizontal or 1)
                        }).Magnitude * 1.1

                        if knockbackBoost >= JumpSpeed then
                            local pos = damageTable.fromPosition and Vector3.new(damageTable.fromPosition.X, damageTable.fromPosition.Y, damageTable.fromPosition.Z) or damageTable.fromEntity and damageTable.fromEntity.PrimaryPart.Position
                            if not pos then return end
                            local vec = (entitylib.character.RootPart.Position - pos)
                            JumpSpeed = knockbackBoost
                            JumpTick = tick() + 2.5
                            Direction = Vector3.new(vec.X, 0, vec.Z).Unit
                        end
                    end
                end))
                LongJump:Clean(vapeEvents.GrapplingHookFunctions.Event:Connect(function(dataTable)
                    if dataTable.hookFunction == 'PLAYER_IN_TRANSIT' then
                        local vec = entitylib.character.RootPart.CFrame.LookVector
                        JumpSpeed = 2.5 * Value.Value
                        JumpTick = tick() + 2.5
                        Direction = Vector3.new(vec.X, 0, vec.Z).Unit
                    end
                end))

                start = entitylib.isAlive and entitylib.character.RootPart.Position or nil
                LongJump:Clean(runService.PreSimulation:Connect(function(dt)
                    local root = entitylib.isAlive and entitylib.character.RootPart or nil

                    if root and isnetworkowner(root) then
                        if JumpTick > tick() then
                            if not jumpWasActive then
                                jumpWasActive = true
                                longJumpActivation:Fire(root.AssemblyLinearVelocity)
                            end
                            
                            
                            
                            
                            if ChangeDir and ChangeDir.Enabled and Direction then
                                local steer = entitylib.character.Humanoid.MoveDirection
                                steer = Vector3.new(steer.X, 0, steer.Z)
                                if steer.Magnitude < 0.1 and CameraDir and CameraDir.Enabled then
                                    local look = gameCamera.CFrame.LookVector
                                    steer = Vector3.new(look.X, 0, look.Z)
                                end
                                if steer.Magnitude > 0.1 then
                                    Direction = steer.Unit
                                end
                            end
                            root.AssemblyLinearVelocity = Direction * (getSpeed() + ((JumpTick - tick()) > 1.1 and JumpSpeed or 0)) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
                            if entitylib.character.Humanoid.FloorMaterial == Enum.Material.Air and not start then
                                if arcEnd ~= JumpTick then
                                    arcStart, arcEnd = tick(), JumpTick
                                end
                                local total = math.max(arcEnd - arcStart, 0.1)
                                local rise = (16 / total) * (1 - 2 * math.clamp((tick() - arcStart) / total, 0, 1))
                                root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, rise + dt * workspace.Gravity, root.AssemblyLinearVelocity.Z)
                            else
                                root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 15, root.AssemblyLinearVelocity.Z)
                            end
                            start = nil
                        else
                            jumpWasActive = false
                            if start then
                                root.CFrame = CFrame.lookAlong(start, root.CFrame.LookVector)
                            end
                            root.AssemblyLinearVelocity = Vector3.zero
                            JumpSpeed = 0
                        end
                    else
                        start = nil
                    end
                end))

				local heldMethod, heldItem = heldLongJumpMethod()
				if heldMethod then
					task.spawn(heldMethod, heldItem, start, (CameraDir.Enabled and gameCamera or entitylib.character.RootPart).CFrame.LookVector)
                    return
                end

                
                
                if LimitItems and LimitItems.Enabled then return end

                for i, v in LongJumpMethods do
                    local item = getItem(i)
                    if item or store.equippedKit == i then
                        task.spawn(v, item, start, (CameraDir.Enabled and gameCamera or entitylib.character.RootPart).CFrame.LookVector)
                        break
                    end
                end
            else
                JumpTick = tick()
                jumpWasActive = false
                Direction = nil
                JumpSpeed = 0
            end
        end,
        ExtraText = function()
            return 'Heatseeker'
        end,
        Tooltip = 'Lets you jump farther'
    })
    Value = LongJump:CreateSlider({
        Name = 'Speed',
        Min = 1,
        Max = 37,
        Default = 37,
        Suffix = function(val)
            return val == 1 and 'stud' or 'studs'
        end
    })
    CameraDir = LongJump:CreateToggle({
        Name = 'Camera Direction'
    })
    LimitItems = LongJump:CreateToggle({
        Name = 'Limit to items',
        Tooltip = 'Only works while holding the item it uses'
    })
    ChangeDir = LongJump:CreateToggle({
        Name = 'Change direction mid-air',
        Tooltip = 'Lets you steer the boost with your movement keys'
    })
    AutoDisable = LongJump:CreateToggle({
        Name = 'Auto Disable',
        Default = false,
        Tooltip = 'Turns itself off after a set time'
    })
    DisableAfter = LongJump:CreateSlider({
        Name = 'Disable After:',
        Min = 0.1,
        Max = 5,
        Default = 1.5,
        Decimal = 100,
        Darker = true,
        Suffix = function(val)
            return 'seconds'
        end
    })

    local api = {
        Module = LongJump,
        Methods = LongJumpMethods,
        GetHeldMethod = heldLongJumpMethod,
        GetJumpTick = function() return JumpTick end
    }
    shared.AetherLongJumpRuntime = api
    vape:Clean(function() if shared.AetherLongJumpRuntime == api then shared.AetherLongJumpRuntime = nil end end)
end)

