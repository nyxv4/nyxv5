run(function()
    local AutoBank
    local Whitelist
    local ChestRange
    local Withdraw
    local OnlyWhenLow
    local LowHealth

    local util = vape.Libraries.bedwarsutil
    local cooldowns = {}
    local banked = 0

    local function matches(name)
        if not name then return false end
        local lower = tostring(name):lower()
        for _, entry in Whitelist.ListEnabled do
            local wanted = tostring(entry):lower()
            if wanted == lower or (wanted == 'wool' and lower:find('wool', 1, true)) then
                return true
            end
        end
        return false
    end

    local function bankable(item)
        local name = item and (item.itemType or (item.tool and item.tool.Name))
        if not name or not item.tool then return nil end
        local meta = bedwars.ItemMeta and bedwars.ItemMeta[name]
        if meta and (meta.armor or meta.sword or meta.breakBlock) then return nil end
        return matches(name) and name or nil
    end

    local function atChest()
        return util.Shop.ChestScreenOpen() or util.Chest.InRange(ChestRange.Value)
    end

    local function lowEnough()
        if not OnlyWhenLow.Enabled then return true end
        local health = util.Health.Current()
        return not health or health <= LowHealth.Value
    end

    local function deposit(folder)
        local wanted = {}
        local now = os.clock()
        for _, item in store.inventory.inventory.items do
            local name = bankable(item)
            if name and (cooldowns[name] or 0) < now then
                table.insert(wanted, {Name = name, Tool = item.tool})
            end
        end
        if #wanted == 0 then return end
        util.Chest.Observe(folder, function()
            for _, entry in wanted do
                if not AutoBank.Enabled then break end
                if not util.Chest.Give(folder, entry.Tool) then
                    cooldowns[entry.Name] = os.clock() + 5
                end
            end
        end)
    end

    local function withdraw(folder)
        local wanted = {}
        for _, entry in util.Chest.Entries(folder) do
            if matches(entry.Name) then
                table.insert(wanted, entry)
            end
        end
        if #wanted == 0 then return false end
        util.Chest.Observe(folder, function()
            for index, entry in wanted do
                if not AutoBank.Enabled or index > 8 then break end
                if entry.Parent then util.Chest.Take(folder, entry) end
            end
        end)
        return true
    end

    local function count(folder)
        local total = 0
        for _, entry in util.Chest.Entries(folder) do
            if matches(entry.Name) then
                total += entry:GetAttribute('Amount') or 1
            end
        end
        return total
    end

    AutoBank = vape.Categories.Inventory:CreateModule({
        Name = 'AutoBank',
        Function = function(callback)
            if not callback then
                banked = 0
                return
            end
            if not util.Queue.Await(AutoBank) then return end
            local redeposit = false
            repeat
                local folder = util.Chest.OwnFolder()
                if folder then
                    banked = count(folder)
                    if entitylib.isAlive and store.matchState ~= 2 and atChest() then
                        if util.Shop.BuyScreenOpen() then
                            if Withdraw.Enabled and withdraw(folder) then
                                redeposit = true
                            end
                        elseif redeposit or lowEnough() then
                            deposit(folder)
                            redeposit = false
                        end
                    end
                end
                task.wait(0.1)
            until not AutoBank.Enabled
        end,
        ExtraText = function()
            return banked > 0 and tostring(banked) or 'Chest'
        end,
        Tooltip = 'Keeps resources in your personal chest and takes them out at shops'
    })
    Whitelist = AutoBank:CreateTextList({
        Name = 'Whitelist',
        Default = {'emerald', 'diamond', 'iron'},
        Tooltip = 'Items to bank'
    })
    ChestRange = AutoBank:CreateSlider({
        Name = 'Chest range',
        Min = 1,
        Max = 30,
        Default = util.Chest.Range,
        Suffix = util.Studs,
        Tooltip = 'How close to your personal chest you need to be'
    })
    Withdraw = AutoBank:CreateToggle({
        Name = 'Withdraw at shop',
        Default = true,
        Tooltip = 'Takes items out of the chest while a shop is open'
    })
    OnlyWhenLow = AutoBank:CreateGroup({
        Name = 'Only when low',
        Tooltip = 'Only banks once your health drops to Low HP'
    })
    LowHealth = OnlyWhenLow:CreateSlider({
        Name = 'Low HP',
        Min = 1,
        Max = 100,
        Default = 30,
        Darker = true
    })
end)

