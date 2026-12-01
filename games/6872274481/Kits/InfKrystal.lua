run(function()
	local InfKrystal
	local KeepMomentum
	InfKrystal = vape.Categories.Kits:CreateModule({
		Name = 'InfKrystal',
		Function = function(callback)
			if callback then
				runService:BindToRenderStep('InfiniteKrystalMovement', Enum.RenderPriority.Character.Value + 2, function()
					if store.equippedKit ~= 'glacial_skater' and store.equippedKit ~= 'krystal' then return end
					if not entitylib.isAlive then return end
					if not bedwars.GlacialSkaterController then return end
					store.lastKrystalUpdateCheck = tick()
					pcall(function()
						bedwars.GlacialSkaterController:updateMomentum(100, "newValue")
					end)
				end)
			else
				runService:UnbindFromRenderStep('InfiniteKrystalMovement')
				store.lastKrystalUpdateCheck = tick() + 0.015
				if not (KeepMomentum and KeepMomentum.Enabled) then
					local suc, res = pcall(function()
						bedwars.GlacialSkaterController:updateMomentum(0, "newValue")
					end)
				end
			end
		end
	})
	KeepMomentum = InfKrystal:CreateToggle({
		Name = 'Keep Momentum',
		Tooltip = 'when u turn off inf krystal ur bar stays full n drains normal instead of dropping to 0',
		Default = false
	})
end)



