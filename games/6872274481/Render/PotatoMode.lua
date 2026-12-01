run(function()
	local PotatoMode
	local Lighting = game:GetService('Lighting')
	local Terrain = workspace:FindFirstChildOfClass('Terrain')
	local saved = {}

	PotatoMode = vape.Categories.Render:CreateModule({
		Name = 'PotatoMode',
		Function = function(callback)
			if callback then
				saved.QualityLevel = settings().Rendering.QualityLevel
				saved.MeshPartDetailLevel = settings().Rendering.MeshPartDetailLevel
				saved.EagerBulkExecution = settings().Rendering.EagerBulkExecution
				pcall(function()
					settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
					settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
					settings().Rendering.EagerBulkExecution = true
				end)
				pcall(function()
					Lighting.GlobalShadows = false
					Lighting.FogEnd = 9e9
					if Terrain then
						Terrain.Decoration = false
					end
				end)
				for _, v in Lighting:GetChildren() do
					if v:IsA('PostEffect') or v:IsA('BloomEffect') or v:IsA('BlurEffect') or v:IsA('SunRaysEffect') or v:IsA('ColorCorrectionEffect') or v:IsA('DepthOfFieldEffect') then
						saved[v] = v.Enabled
						v.Enabled = false
					end
				end
			else
				pcall(function()
					if saved.QualityLevel then settings().Rendering.QualityLevel = saved.QualityLevel end
					if saved.MeshPartDetailLevel then settings().Rendering.MeshPartDetailLevel = saved.MeshPartDetailLevel end
				end)
				for inst, en in pairs(saved) do
					if typeof(inst) == 'Instance' then pcall(function() inst.Enabled = en end) end
				end
				table.clear(saved)
			end
		end,
		Tooltip = 'lowest graphics for max fps'
	})
end)

