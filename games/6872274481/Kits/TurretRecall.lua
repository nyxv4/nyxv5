run(function()
	local TurretRecall
	local HPThreshold
	local recalled = {}
	local takeBackRemote = game:GetService('ReplicatedStorage'):WaitForChild('rbxts_include'):WaitForChild('node_modules'):WaitForChild('@rbxts'):WaitForChild('net'):WaitForChild('out'):WaitForChild('_NetManaged'):WaitForChild('TakeBackCameraTurret')

	local function getMaxHealth(turret)
		local ok, result = pcall(function()
			return bedwars.ItemMeta[turret.Name].block.health
		end)
		return (ok and result) or turret:GetAttribute('MaxHealth') or 50
	end

	local function getCurrentHealth(turret)
		local blockpos = bedwars.BlockController:getBlockPosition(turret.Position)
		local blockdata = bedwars.BlockController:getStore():getBlockData(blockpos)
		return (blockdata and (blockdata:GetAttribute('1') or blockdata:GetAttribute('Health'))) or turret:GetAttribute('Health') or 0
	end

	local function recallTurret(turret)
		if recalled[turret] then return end
		recalled[turret] = true
		local blockPos = bedwars.BlockController:getBlockPosition(turret.Position)
		pcall(function()
			takeBackRemote:FireServer({turretBlockPos = blockPos})
		end)
	end

	local function watchTurret(turret)
		if not (TurretRecall and TurretRecall.Enabled) then return end
		if turret:GetAttribute('PlacedByUserId') ~= lplr.UserId then return end
		local maxHp = getMaxHealth(turret)
		task.spawn(function()
			while turret and turret.Parent do
				task.wait(0.1)
				if not TurretRecall.Enabled then continue end
				local hp = getCurrentHealth(turret)
				local threshold = (HPThreshold.Value / 100) * maxHp
				if hp <= threshold then
					recallTurret(turret)
					break
				end
			end
		end)
		turret.AncestryChanged:Connect(function()
			if not turret.Parent then
				recalled[turret] = nil
			end
		end)
	end

	collectionService:GetInstanceAddedSignal('Turret'):Connect(watchTurret)
	for _, v in collectionService:GetTagged('Turret') do
		watchTurret(v)
	end

	TurretRecall = vape.Categories.Kits:CreateModule({
		Name = 'TurretRecall',
		Tooltip = 'picks up your turrent based off hp threshold'
	})
	HPThreshold = TurretRecall:CreateSlider({
		Name = 'HP Threshold',
		Min = 1,
		Max = 50,
		Default = 20,
		Suffix = function(v) return '%' end
	})
end)

