run(function()
	local AutoAlchemist
	local PotionSelect
	local BrewDelay

	local RECIPES = {
		['Heal Potion']   = { ingredients = { wild_flower = 3 } },
		['Sleep Potion']  = { ingredients = { mushrooms = 3 } },
		['Poison Potion'] = { ingredients = { thorns = 1, mushrooms = 2 } },
		['Big Shield']    = { ingredients = { thorns = 2, wild_flower = 1 } },
	}

	local INGREDIENT_NAMES = {
		wild_flower = 'Wild Flower',
		mushrooms   = 'Mushrooms',
		thorns      = 'Thorns',
	}

	local ABILITY_MAP = {
		wild_flower = 'alchemist_add_flower',
		mushrooms   = 'alchemist_add_mushrooms',
		thorns      = 'alchemist_add_thorns',
	}

	-- Find the useAbility RemoteEvent from ReplicatedStorage
	local useAbilityRemote
	task.spawn(function()
		for _, desc in replicatedStorage:GetDescendants() do
			if desc.Name == 'useAbility' and desc:IsA('RemoteEvent') then
				useAbilityRemote = desc
				break
			end
		end
		if not useAbilityRemote then
			replicatedStorage.DescendantAdded:Connect(function(desc)
				if desc.Name == 'useAbility' and desc:IsA('RemoteEvent') then
					useAbilityRemote = desc
				end
			end)
		end
	end)

	local lplr = game:GetService('Players').LocalPlayer

	local function getItemCount(itemType)
		if not store or not store.inventory or not store.inventory.inventory then return 0 end
		local count = 0
		for _, item in store.inventory.inventory.items do
			if item.itemType == itemType then
				count += (item.quantity or 1)
			end
		end
		return count
	end

	local function isHoldingFlask()
		if not store or not store.inventory then return false end
		local inv = store.inventory.inventory or store.inventory.observedInventory and store.inventory.observedInventory.inventory
		if not inv then return false end
		local hand = inv.hand
		return hand and hand.itemType == 'alchemist_flask'
	end

	local function getStagedCount(ingredient)
		local attr = lplr:GetAttribute('AlchemistFlaskBrewStage')
		if type(attr) ~= 'string' or attr == '' then return 0 end
		local count = 0
		for t in attr:gmatch('[^,]+') do
			if t:lower() == ingredient then count += 1 end
		end
		return count
	end

	local function fireAbility(abilityId)
		local ok = pcall(function()
			bedwars.AbilityController:useAbility(abilityId)
		end)
		if not ok and useAbilityRemote then
			pcall(function()
				useAbilityRemote:FireServer(abilityId, {})
			end)
		end
	end

	AutoAlchemist = vape.Categories.Kits:CreateModule({
		Name = 'AutoAlchemist',
		Function = function(callback)
			if callback then
				repeat
					task.wait(BrewDelay and BrewDelay.Value or 0.5)
					if not entitylib.isAlive then continue end
					if not isHoldingFlask() then continue end

					local selectedPotion = PotionSelect and PotionSelect.Value or 'Heal Potion'
					local recipe = RECIPES[selectedPotion]
					if not recipe then continue end

					-- Check for missing ingredients
					local missing = {}
					for ingredient, needed in pairs(recipe.ingredients) do
						local staged = getStagedCount(ingredient)
						local have = getItemCount(ingredient)
						local stillNeeded = math.max(0, needed - staged)
						if have < stillNeeded then
							table.insert(missing, (stillNeeded - have) .. 'x ' .. INGREDIENT_NAMES[ingredient])
						end
					end

					if #missing > 0 then
						vape.Notify({
							Title = 'AutoAlchemist',
							Description = 'Missing: ' .. table.concat(missing, ', '),
							Duration = 3
						})
						continue
					end

					-- Stage each ingredient that still needs to be added
					for ingredient, needed in pairs(recipe.ingredients) do
						local toAdd = math.max(0, needed - getStagedCount(ingredient))
						for _ = 1, toAdd do
							fireAbility(ABILITY_MAP[ingredient])
							task.wait(0.2)
						end
					end

				until not AutoAlchemist.Enabled
			end
		end,
		Tooltip = 'Auto brews selected potions with the Alchemist flask. Notifies on missing ingredients.'
	})

	PotionSelect = AutoAlchemist:CreateDropdown({
		Name = 'Potion',
		List = {'Heal Potion', 'Sleep Potion', 'Poison Potion', 'Big Shield'},
		Default = 'Heal Potion',
		Tooltip = 'Potion to auto brew'
	})

	BrewDelay = AutoAlchemist:CreateSlider({
		Name = 'Brew Delay',
		Min = 0.1,
		Max = 2,
		Default = 0.5,
		Decimal = 10,
		Tooltip = 'Delay between brew cycles'
	})
end)

