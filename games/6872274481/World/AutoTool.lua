run(function()
    local AutoTool
    local old, hook, event

    local function switchHotbarItem(block)
        if not block then return false end
        if block:GetAttribute('NoBreak') then return false end
        if block:GetAttribute('Team'..(lplr:GetAttribute('Team') or 0)..'NoBreak') then return false end

        local meta = bedwars.ItemMeta and bedwars.ItemMeta[block.Name]
        local blockMeta = meta and meta.block
        if not blockMeta or not blockMeta.breakType then return false end

        local tool, slot = getBreakTool(blockMeta.breakType), nil
        if tool then
            for i, v in store.inventory.hotbar do
                if v.item and v.item.itemType == tool.itemType then slot = i - 1 break end
            end

            if slot == nil or (store.inventory and store.inventory.hotbarSlot == slot) then return false end

            if hotbarSwitch(slot) then
                if inputService:IsMouseButtonPressed(0) and event then
                    event:Fire()
                end
                return true
            end
        end
        return false
    end

    local function hookBreak()
        if hook then return end
        if type(bedwars.BlockBreaker) ~= 'table' or type(bedwars.BlockBreaker.hitBlock) ~= 'function' then return end
        old = bedwars.BlockBreaker.hitBlock
        hook = function(self, maid, raycastparams, ...)
            if not AutoTool.Enabled then
                return old(self, maid, raycastparams, ...)
            end
            local ok, swapped = pcall(function()
                local selector = self.clientManager and self.clientManager:getBlockSelector()
                local block = selector and selector:getMouseInfo(1, {ray = raycastparams, range = self.range})
                return switchHotbarItem(block and block.target and block.target.blockInstance or nil)
            end)
            if ok and swapped then return end
            return old(self, maid, raycastparams, ...)
        end
        bedwars.BlockBreaker.hitBlock = hook
    end

    local function unhookBreak()
        if not hook then return end
        if bedwars.BlockBreaker.hitBlock == hook then
            bedwars.BlockBreaker.hitBlock = old
            hook, old = nil, nil
        end
    end

    AutoTool = vape.Categories.World:CreateModule({
        Name = 'AutoTool',
        Function = function(callback)
            if callback then
                event = Instance.new('BindableEvent')
                AutoTool:Clean(event)
                AutoTool:Clean(event.Event:Connect(function()
                    contextActionService:CallFunction('block-break', Enum.UserInputState.Begin, newproxy(true))
                end))
                hookBreak()
            else
                unhookBreak()
                event = nil
            end
        end,
        Tooltip = 'Selects the right tool for what you are mining'
    })
end)

