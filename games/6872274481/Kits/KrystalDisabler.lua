run(function()
	local KrystalDisabler
	local UPDATE_INTERVAL = 0.016
	local lastUpdateTime = 0
	local renderStepName = 'KrystalDisablerMovement'
	local driving = false

	local function release()
		if not driving then return end
		driving = false
		pcall(function()
			if store.equippedKit == 'glacial_skater' then
				bedwars.GlacialSkaterController:updateMomentum(0, 'newValue')
			else
				bedwars.SprintController:getMovementStatusModifier():updateModifiers()
			end
		end)
	end

	KrystalDisabler = kits:CreateModule({
		Name = 'KrystalDisabler',
		Category = 'Ability',
		Tooltip = 'Keeps Krystal\'s momentum full and stops its speed checks',
		Function = function(callback)
			if callback then
				lastUpdateTime = 0
				runService:BindToRenderStep(renderStepName, Enum.RenderPriority.Character.Value + 2, function()
					if store.equippedKit ~= 'glacial_skater' then
						release()
						return
					end
					local currentTime = tick()
					if currentTime - lastUpdateTime < UPDATE_INTERVAL then return end
					lastUpdateTime = currentTime
					local controller = bedwars.GlacialSkaterController
					if controller then
						driving = true
						pcall(controller.updateMomentum, controller, 100, 'newValue')
					end
				end)
			else
				runService:UnbindFromRenderStep(renderStepName)
				release()
			end
		end
	})
end)

