run(function()
	local InfiniteMana
	local manaLoop

	InfiniteMana = vape.Categories.Kits:CreateModule({
		Name = 'InfWhim',
		Tooltip = 'Locks your client-side mana bar to max',
		Function = function(callback)
			if callback then
				manaLoop = task.spawn(function()
					while InfiniteMana.Enabled do
						if lplr then
							pcall(function()
								lplr:SetAttribute("Mana", 100)
							end)
						end
						task.wait(0.05)
					end
				end)
			else
				if manaLoop then
					pcall(task.cancel, manaLoop)
					manaLoop = nil
				end
			end
		end
	})
end)

