run(function()
    local Breaker
    local Range
    local Angle
    local AutoTool
    local UpdateRate
    local Custom
    local Targets
    local Effect
    local CustomHealth = {}
    local Animation
    local SelfBreak
    local LimitItem
    local BreakerType
    local BreakChance
    local CombatOnly
    local LEGIT_RANGE = 18
    local rng = Random.new()
    local losFilter
    local customlist, parts = {}, {}

    
    
    
    
    
    local function makeMaid()
        local tasks = {}
        return {
            GiveTask = function(_, item)
                table.insert(tasks, item)
                return item
            end,
            DoCleaning = function()
                for _, item in tasks do
                    if typeof(item) == 'function' then
                        pcall(item)
                    elseif typeof(item) == 'RBXScriptConnection' then
                        item:Disconnect()
                    elseif typeof(item) == 'Instance' then
                        item:Destroy()
                    elseif type(item) == 'table' and item.DoCleaning then
                        item:DoCleaning()
                    end
                end
                table.clear(tasks)
            end
        }
    end

    local function customHealthbar(self, blockRef, health, maxHealth, changeHealth, block)
        
        self.healthbarMaid = self.healthbarMaid or makeMaid()
        self.healthbarProgressRef = self.healthbarProgressRef or bedwars.Roact.createRef()
        if not self.healthbarPart or not self.healthbarBlockRef or self.healthbarBlockRef.blockPosition ~= blockRef.blockPosition then
            self.healthbarMaid:DoCleaning()
            self.healthbarBlockRef = blockRef
            local create = bedwars.Roact.createElement
            local percent = math.clamp(health / maxHealth, 0, 1)
            local cleanCheck = true
            local part = Instance.new('Part')
            part.Size = Vector3.one
            part.CFrame = CFrame.new(bedwars.BlockController:getWorldPosition(blockRef.blockPosition))
            part.Transparency = 1
            part.Anchored = true
            part.CanCollide = false
            part.Parent = workspace
            self.healthbarPart = part
            bedwars.QueryUtil:setQueryIgnored(self.healthbarPart, true)

            local mounted = bedwars.Roact.mount(create('BillboardGui', {
                Size = UDim2.fromOffset(249, 102),
                StudsOffset = Vector3.new(0, 2.5, 0),
                Adornee = part,
                MaxDistance = 40,
                AlwaysOnTop = true
            }, {
                create('Frame', {
                    Size = UDim2.fromOffset(160, 50),
                    Position = UDim2.fromOffset(44, 32),
                    BackgroundColor3 = Color3.new(),
                    BackgroundTransparency = 0.5
                }, {
                    create('UICorner', {CornerRadius = UDim.new(0, 5)}),
                    create('ImageLabel', {
                        Size = UDim2.new(1, 89, 1, 52),
                        Position = UDim2.fromOffset(-48, -31),
                        BackgroundTransparency = 1,
                        Image = getcustomasset('ElevateV4/assets/new/blur.png'),
                        ScaleType = Enum.ScaleType.Slice,
                        SliceCenter = Rect.new(52, 31, 261, 502)
                    }),
                    create('TextLabel', {
                        Size = UDim2.fromOffset(145, 14),
                        Position = UDim2.fromOffset(13, 12),
                        BackgroundTransparency = 1,
                        Text = bedwars.ItemMeta[block.Name].displayName or block.Name,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextYAlignment = Enum.TextYAlignment.Top,
                        TextColor3 = Color3.new(),
                        TextScaled = true,
                        Font = Enum.Font.Arial
                    }),
                    create('TextLabel', {
                        Size = UDim2.fromOffset(145, 14),
                        Position = UDim2.fromOffset(12, 11),
                        BackgroundTransparency = 1,
                        Text = bedwars.ItemMeta[block.Name].displayName or block.Name,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextYAlignment = Enum.TextYAlignment.Top,
                        TextColor3 = color.Dark(uipallet.Text, 0.16),
                        TextScaled = true,
                        Font = Enum.Font.Arial
                    }),
                    create('Frame', {
                        Size = UDim2.fromOffset(138, 4),
                        Position = UDim2.fromOffset(12, 32),
                        BackgroundColor3 = uipallet.Main
                    }, {
                        create('UICorner', {CornerRadius = UDim.new(1, 0)}),
                        create('Frame', {
                            [bedwars.Roact.Ref] = self.healthbarProgressRef,
                            Size = UDim2.fromScale(percent, 1),
                            BackgroundColor3 = Color3.fromHSV(math.clamp(percent / 2.5, 0, 1), 0.89, 0.75)
                        }, {create('UICorner', {CornerRadius = UDim.new(1, 0)})})
                    })
                })
            }), part)

            self.healthbarMaid:GiveTask(function()
                cleanCheck = false
                self.healthbarBlockRef = nil
                bedwars.Roact.unmount(mounted)
                if self.healthbarPart then
                    self.healthbarPart:Destroy()
                end
                self.healthbarPart = nil
            end)

            bedwars.RuntimeLib.Promise.delay(5):andThen(function()
                if cleanCheck then
                    self.healthbarMaid:DoCleaning()
                end
            end)
        end

        local newpercent = math.clamp((health - changeHealth) / maxHealth, 0, 1)
        tweenService:Create(self.healthbarProgressRef:getValue(), TweenInfo.new(0.3), {
            Size = UDim2.fromScale(newpercent, 1), BackgroundColor3 = Color3.fromHSV(math.clamp(newpercent / 2.5, 0, 1), 0.89, 0.75)
        }):Play()
    end

    
    
    losFilter = RaycastParams.new()
    losFilter.FilterType = Enum.RaycastFilterType.Exclude
    losFilter.RespectCanCollide = false
    losFilter.IgnoreWater = true

    local function refreshFilter()
        losFilter.FilterDescendantsInstances = {lplr.Character, gameCamera}
    end

    local VISIBILITY_PROBES = {
        Vector3.zero,
        Vector3.new(1.35, 0, 0), Vector3.new(-1.35, 0, 0),
        Vector3.new(0, 1.35, 0), Vector3.new(0, -1.35, 0),
        Vector3.new(0, 0, 1.35), Vector3.new(0, 0, -1.35)
    }

    local function isVisible(worldPos)
        local eye = gameCamera.CFrame.Position
        for _, offset in VISIBILITY_PROBES do
            local probe = worldPos + offset
            local ray = probe - eye
            local hit = workspace:Raycast(eye, ray, losFilter)
            if not hit or (hit.Position - eye).Magnitude >= ray.Magnitude - 1.5 then
                return true
            end
        end
        return false
    end

    local function isLegit()
        return BreakerType.Value == 'Legit'
    end

    local function breakRange()
        return isLegit() and math.min(Range.Value, LEGIT_RANGE) or Range.Value
    end

    local function heldTool()
        local tool = store.hand and store.hand.tool
        local meta = tool and bedwars.ItemMeta[tool.Name]
        return meta and meta.breakBlock and tool or nil
    end

    local function heldOnly()
        return not AutoTool.Enabled and (LimitItem.Enabled or isLegit())
    end

    local function heldHits(block, pos)
        return breakmethods.Health(block, pos, true)
    end

    local function inCombat()
        local combat = vape.Libraries.combat
        return combat ~= nil and combat:IsInCombat() == true
    end

    local function cellsOf(block)
        local handler = bedwars.BlockController:getHandlerRegistry():getHandler(block.Name)
        return handler and handler:getContainedPositions(block) or {block.Position / 3}
    end

    local function breakable(v, localPosition, reach)
        return v.Parent ~= nil
            and (v.Position - localPosition).Magnitude < reach
            and bedwars.BlockController:isBlockBreakable({blockPosition = v.Position / 3}, lplr)
            and (SelfBreak.Enabled or v:GetAttribute('PlacedByUserId') ~= lplr.UserId)
            and (v:GetAttribute('BedShieldEndTime') or 0) <= workspace:GetServerTimeNow()
    end

    local function nearest(tab, localPosition, reach, limit)
        local found = {}
        for _, v in tab do
            if breakable(v, localPosition, reach) then
                table.insert(found, v)
            end
        end
        table.sort(found, function(a, b)
            return (a.Position - localPosition).Magnitude < (b.Position - localPosition).Magnitude
        end)
        for index = #found, limit + 1, -1 do
            found[index] = nil
        end
        return found
    end

    local lockedTarget, lockedBlock, lockedPos, lostAt = nil, nil, nil, nil

    local function unlock()
        lockedTarget, lockedBlock, lockedPos, lostAt = nil, nil, nil, nil
    end

    local function drawPath(target, path, endpos)
        if not path then return end
        local currentnode = target
        for _, part in parts do
            part.Position = currentnode or Vector3.zero
            if currentnode then
                part.BoxHandleAdornment.Color3 = currentnode == endpos and Color3.new(1, 0.2, 0.2) or currentnode == target and Color3.new(0.2, 0.2, 1) or Color3.new(0.2, 1, 0.2)
            end
            currentnode = path[currentnode]
        end
    end

    local function strike(v, direct)
        local legit = isLegit()
        local only = heldOnly()
        return bedwars.breakBlock(
            v,
            Effect.Enabled,
            Animation.Enabled,
            CustomHealth.Enabled and customHealthbar or nil,
            AutoTool.Enabled,
            only and heldHits or breakmethods.Health,
            legit and (ViewAngle and ViewAngle.Value or Angle.Value) or 360,
            legit and isVisible or nil,
            {Legit = legit, HeldOnly = only, Direct = direct, Range = breakRange()}
        )
    end

    local function swing(v, direct)
        local delay = 0.25
        if isLegit() then
            delay = 0.3 + rng:NextNumber(0, 0.05)
            local roll = BreakChance.Value < 100 and (not CombatOnly.Enabled or inCombat())
            if roll and rng:NextNumber(0, 100) >= BreakChance.Value then
                task.wait(delay)
                return true
            end
        end
        local target, path, endpos = strike(v, direct)
        if not target then return false end
        drawPath(target, path, endpos)
        task.wait(delay)
        return true
    end

    local function legitEntry(v, localPosition, reach)
        local best, bestScore, bestCost = nil, math.huge, math.huge
        local only = heldOnly()
        for _, cell in cellsOf(v) do
            local pos, cost, _, depth = bedwars.calculateBreakPath(v, cell * 3, only and heldHits or breakmethods.Health, Angle.Value, isVisible, {Legit = true, HeldOnly = only, Range = reach})
            if pos then
                local score = (pos - localPosition).Magnitude + (depth or 0) * 3
                if score < bestScore or (score == bestScore and cost < bestCost) then
                    best, bestScore, bestCost = pos, score, cost
                end
            end
        end
        if best then
            return getPlacedBlock(best), best
        end
    end

    local function legitStep(lists, localPosition)
        local reach = breakRange()
        if (LimitItem.Enabled or not AutoTool.Enabled) and not heldTool() then return false end

        if lockedBlock then
            local held = lockedBlock.Parent ~= nil
                and getPlacedBlock(lockedPos) == lockedBlock
                and (lockedPos - localPosition).Magnitude <= reach
                and breakable(lockedTarget, localPosition, reach + 9)
            local listed = false
            for _, tab in lists do
                if tab and table.find(tab, lockedTarget) then
                    listed = true
                    break
                end
            end
            if held and listed then
                if isVisible(lockedPos) then
                    lostAt = nil
                    return swing(lockedBlock, lockedPos)
                end
                lostAt = lostAt or tick()
                if tick() - lostAt < 1 then return true end
            end
            unlock()
        end

        for _, tab in lists do
            if not tab then continue end
            for _, v in nearest(tab, localPosition, reach + 9, 4) do
                local block, pos = legitEntry(v, localPosition, reach)
                if block then
                    lockedTarget, lockedBlock, lockedPos = v, block, pos
                    return swing(block, pos)
                end
            end
        end
        return false
    end

    local function blatantStep(tab, localPosition)
        if not tab then return false end
        if LimitItem.Enabled and not heldTool() then return false end
        local reach = breakRange()
        local only = heldOnly()
        local method = only and heldHits or breakmethods.Health
        local best, bestCost = nil, math.huge
        for _, v in nearest(tab, localPosition, reach, 6) do
            for _, cell in cellsOf(v) do
                local pos, cost = bedwars.calculateBreakPath(v, cell * 3, method, 360, nil, {Legit = false, HeldOnly = only, Range = reach})
                if pos and cost < bestCost then
                    best, bestCost = v, cost
                end
            end
        end
        return best ~= nil and swing(best)
    end

    Breaker = vape.Categories.Minigames:CreateModule({
        Name = 'Breaker',
        Function = function(callback)
            if callback then
                for _ = 1, 30 do
                    local part = Instance.new('Part')
                    part.Anchored = true
                    part.CanQuery = false
                    part.CanCollide = false
                    part.Transparency = 1
                    part.Parent = gameCamera
                    local highlight = Instance.new('BoxHandleAdornment')
                    highlight.Size = Vector3.one
                    highlight.AlwaysOnTop = true
                    highlight.ZIndex = 1
                    highlight.Transparency = 0.5
                    highlight.Adornee = part
                    highlight.Parent = part
                    table.insert(parts, part)
                end

                local beds = collection('bed', Breaker)
                local luckyblock = collection('LuckyBlock', Breaker)
                local ironores = collection('iron_ore_mesh_block', Breaker)
                local teslas = collection('tesla-trap', Breaker, function(tab, obj)
				task.delay(0.1, function()
					local player = playersService:GetPlayerByUserId(obj:GetAttribute('PlacedByUserId'))
					if player and player:GetAttribute('Team') ~= lplr:GetAttribute('Team') then
						table.insert(tab, obj)
					end
				end)
			end)
			local hives = collection('beehive', Breaker, function(tab, obj)
				task.delay(0.1, function()
					local player = playersService:GetPlayerByUserId(obj:GetAttribute('PlacedByUserId'))
					if player and player:GetAttribute('Team') ~= lplr:GetAttribute('Team') then
						table.insert(tab, obj)
					end
				end)
			end)

                customlist = collection('block', Breaker, function(tab, obj)
                    if table.find(Custom.ListEnabled, obj.Name) then
                        table.insert(tab, obj)
                    end
                end)

                repeat
                    task.wait(math.max(1 / UpdateRate.Value, (BreakSpeed and BreakSpeed.Value) or 0))
                    if not Breaker.Enabled then break end
                    if entitylib.isAlive then
                        local localPosition = entitylib.character.RootPart.Position

                        local lists = {Targets:Has('Bed') and beds, Targets:Has('Tesla') and teslas, Targets:Has('Hive') and hives, customlist, Targets:Has('Lucky Block') and luckyblock, Targets:Has('Iron Ore') and ironores}
                        local handled = false
                        if isLegit() then
                            refreshFilter()
                            handled = legitStep(lists, localPosition)
                        else
                            for index = 1, 6 do
                                if blatantStep(lists[index], localPosition) then
                                    handled = true
                                    break
                                end
                            end
                        end
                        if handled then continue end

                        for _, v in parts do
                            v.Position = Vector3.zero
                        end
                    end
                until not Breaker.Enabled
            else
                unlock()
                for _, v in parts do
                    v:ClearAllChildren()
                    v:Destroy()
                end
                table.clear(parts)
            end
        end,
        Tooltip = 'Breaks blocks around you',
        ExtraText = function()
            return BreakerType.Value
        end
    })
    BreakerType = Breaker:CreateDropdown({
        Name = 'Breaker Type',
        List = {'Blatant', 'Legit'},
        Default = 'Blatant',
        Tooltip = 'Blatant - the fastest way in, through walls\nLegit - only blocks you could reach yourself',
        Function = function(val)
            unlock()
            if val == 'Legit' and Range and Range.Value > LEGIT_RANGE then
                Range:SetValue(LEGIT_RANGE)
            end
        end
    })
    BreakChance = Breaker:CreateSlider({
        Name = 'Break Chance',
        Min = 1,
        Max = 100,
        Default = 100,
        Suffix = '%',
        Darker = true,
        Visible = function()
            return BreakerType.Value == 'Legit'
        end,
        Tooltip = 'Chance that each mining hit is sent'
    })
    CombatOnly = Breaker:CreateToggle({
        Name = 'Only while in combat',
        Darker = true,
        Visible = function()
            return BreakerType.Value == 'Legit'
        end,
        Tooltip = 'Only applies Break Chance during fights'
    })
    Angle = Breaker:CreateSlider({
        Name = 'Max angle',
        Min = 1,
        Max = 360,
        Default = 120,
        Darker = true,
        Visible = function()
            return BreakerType.Value == 'Legit'
        end,
        Tooltip = 'How far from your view a block can be'
    })
    Range = Breaker:CreateSlider({
        Name = 'Break range',
        Min = 1,
        Max = 30,
        Default = 30,
        Suffix = function(val)
            return val == 1 and 'stud' or 'studs'
        end,
        Function = function(val)
            if val > LEGIT_RANGE and BreakerType.Value == 'Legit' then
                Range:SetValue(LEGIT_RANGE)
            end
        end,
        Tooltip = 'How far away a block can be mined'
    })
    Breaker:CreateButton({
        Name = 'Reset to legit range',
        Tooltip = 'Sets the range back to the game\'s default',
        Function = function()
            Range:SetValue(LEGIT_RANGE)
        end
    })
    UpdateRate = Breaker:CreateSlider({
        Name = 'Update rate',
        Min = 1,
        Max = 120,
        Default = 60,
        Suffix = 'hz'
    })
    Custom = Breaker:CreateTextList({
        Name = 'Custom',
        Function = function()
            if not customlist then return end
            table.clear(customlist)
            for _, obj in store.blocks do
                if table.find(Custom.ListEnabled, obj.Name) then
                    table.insert(customlist, obj)
                end
            end
        end
    })
    Targets = Breaker:CreateMultiDropdown({
        Name = 'Break',
        List = {'Bed', 'Tesla', 'Hive', 'Lucky Block', 'Iron Ore'},
        Default = {'Bed', 'Tesla', 'Hive', 'Lucky Block', 'Iron Ore'},
        Tooltip = 'What it breaks'
    })
    Effect = Breaker:CreateGroup({
        Name = 'Show Healthbar & Effects',
        Function = function(callback)
            if CustomHealth and CustomHealth.Object then
            end
        end,
        Default = true
    })
    CustomHealth = Effect:CreateToggle({
        Name = 'Custom Healthbar',
        Default = true,
        Darker = true
    })
    Animation = Breaker:CreateToggle({Name = 'Animation'})
    SelfBreak = Breaker:CreateToggle({Name = 'Self Break'})
    AutoTool = Breaker:CreateToggle({
        Name = 'Auto Tool',
        Tooltip = 'Uses the best tool you own for each block'
    })

    ClosestBreak = Breaker:CreateToggle({
        Name = 'Closest break',
        Default = false,
        Tooltip = 'Always pick the block nearest your crosshair (through players)'
    })
    SmartBreak = Breaker:CreateToggle({
        Name = 'Smart Break',
        Default = true,
        Tooltip = 'Prioritize low health blocks and visible beds'
    })
    ViewAngle = Breaker:CreateSlider({
        Name = 'View angle',
        Min = 5,
        Max = 180,
        Default = 60,
        Suffix = 'degrees',
        Darker = true,
        Tooltip = 'How far off crosshair a block can sit in legit mode'
    })
    BreakSpeed = Breaker:CreateSlider({
        Name = 'Break speed',
        Min = 0,
        Max = 0.3,
        Default = 0.15,
        Decimal = 100,
        Tooltip = 'Wait between hits (lower = faster)'
    })
    PlayerCheck = Breaker:CreateToggle({
        Name = 'Player check',
        Default = false,
        Tooltip = 'Skip blocks when a player is near them'
    })
    -- extra block types Motion had
    if Targets and Targets.List then
        pcall(function()
            for _, extra in {'Snow', 'Pinata', 'Crops'} do
                if not table.find(Targets.List, extra) then
                    table.insert(Targets.List, extra)
                end
            end
        end)
    end

    LimitItem = Breaker:CreateToggle({
        Name = 'Limit to items',
        Tooltip = 'Only works while holding the item it uses'
    })

end)


