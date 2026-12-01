run(function()
	local WhiteHits
	local Color
	local Size
	local Lifetime
	local active = {}

	local function spawnHit(pos)
		local p = Instance.new('Part')
		p.Name = 'WhiteHit'
		p.Anchored = true
		p.CanCollide = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.new(1, 1, 1)
		p.Size = Vector3.new(Size.Value, Size.Value, Size.Value)
		p.CFrame = CFrame.new(pos)
		p.Parent = workspace
		table.insert(active, p)
		task.delay(Lifetime.Value, function()
			p:Destroy()
		end)
	end

	WhiteHits = vape.Categories.Render:CreateModule({
		Name = 'WhiteHitMarker',
		Function = function(callback)
			if callback then
				WhiteHits:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(data)
					if type(data) ~= 'table' or not data.entityInstance or data.fromEntity ~= lplr.Character then return end
					local character = data.entityInstance
					local root = character:FindFirstChild('HumanoidRootPart') or character.PrimaryPart or character:FindFirstChildWhichIsA('BasePart')
					if root then spawnHit(root.Position) end
				end))
			else
				for _, p in active do pcall(function() p:Destroy() end) end
				table.clear(active)
			end
		end,
		Tooltip = 'Shows a white marker when your hit registers'
	})
	Size = WhiteHits:CreateSlider({Name = 'Size', Min = 0.2, Max = 3, Default = 0.8, Decimal = 10})
	Lifetime = WhiteHits:CreateSlider({Name = 'Lifetime', Min = 0.05, Max = 1, Default = 0.25, Decimal = 100})
end)

