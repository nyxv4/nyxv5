run(function()
	local util = vape.Libraries.bedwarsutil

	local AutoRefill
	local Whitelist
	local Fighting

	local SLIDER_MAX = 256

	local sliders = {}
	local order = {}
	local active = {}

	local defaults = {
		arrow = {Min = 16, Target = 32},
		wool = {Min = 16, Target = 64},
	}
	local fallback = {Min = 16, Target = 32}

	local function refillPass(shopId)
		local currencytable = {}
		local bought = false
		for _, family in order do
			local slider = sliders[family]
			if active[family] and slider then
				local minimum = tonumber(slider.ValueMin) or 0
				local target = tonumber(slider.ValueMax) or 0
				if minimum > 0 and util.Refill.Held(family) < minimum then
					if util.Refill.TopUp(family, target, shopId, currencytable, 'AutoRefill') then
						bought = true
					end
				end
			end
		end
		return bought
	end

	local function syncItems()
		local list = Whitelist and Whitelist.List or {}
		local enabled = Whitelist and Whitelist.ListEnabled or {}
		table.clear(active)

		for _, raw in list do
			local family = util.Families.Name(raw)
			if family then
				if not table.find(order, family) then
					table.insert(order, family)
				end
				if not sliders[family] then
					local preset = defaults[family] or fallback
					sliders[family] = AutoRefill:CreateTwoSlider({
						Name = util.Families.Label(family),
						Min = 0,
						Max = SLIDER_MAX,
						Decimal = 1,
						DefaultMin = preset.Min,
						DefaultMax = preset.Target,
						Darker = true,
						Tooltip = 'Buys up to the upper amount when you drop below the lower one'
					})
				end
				if table.find(enabled, raw) then
					active[family] = true
				end
			end
		end

		for family, slider in sliders do
			if slider.Object then
				slider.Object.Visible = active[family] and true or false
			end
		end
	end

	AutoRefill = vape.Categories.Inventory:CreateModule({
		Name = 'AutoRefill',
		Function = function(callback)
			if not callback then return end

			if not util.Queue.Await(AutoRefill) then return end
			util.Refill.ResolveConflict('AutoRefill')

			local nextPass = 0
			repeat
				local fighting = Fighting.Enabled and util.Utils.InCombat()
				local store = getgenv().store
				local blocked = util.Refill.BlockedBy('AutoRefill')
				if not blocked and util.Utils.Alive() and store and store.shopLoaded and store.matchState ~= 2 and not fighting and nextPass <= tick() then
					local shopId = util.Shop.Id('item')
					if shopId then
						local bought = refillPass(shopId)
						if bought then
							util.Refill.Claim('AutoRefill')
						end
						nextPass = tick() + 0.75
					end
				end
				task.wait(util.PollInterval)
			until not AutoRefill.Enabled
		end,
		Tooltip = 'Buys items you are running low on near a shop'
	})

	Whitelist = AutoRefill:CreateTextList({
		Name = 'Whitelist',
		Placeholder = 'Item name...',
		Default = {'arrow', 'wool'},
		Function = function()
			syncItems()
		end,
		Tooltip = 'Items to keep topped up'
	})

	syncItems()

	Fighting = AutoRefill:CreateToggle({
		Name = 'Ignore while fighting',
		Default = true,
		Tooltip = 'Stops refilling during fights'
	})
end)

