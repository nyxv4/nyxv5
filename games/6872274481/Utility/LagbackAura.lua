run(function()
	local LagbackAura
	local Targets
	local Sort
	local remoteCache = {}

	local function remote(name)
		local found = remoteCache[name]
		if found and found.Parent then return found end
		for _, v in replicatedStorage:GetDescendants() do
			if v.Name == name and (v:IsA('RemoteEvent') or v:IsA('RemoteFunction')) then
				remoteCache[name] = v
				return v
			end
		end
	end

	local function fire(name, ...)
		local r = remote(name)
		if not r then return end
		if r:IsA('RemoteEvent') then
			r:FireServer(...)
		else
			local args = table.pack(...)
			task.spawn(function()
				pcall(r.InvokeServer, r, table.unpack(args, 1, args.n))
			end)
		end
	end

	LagbackAura = vape.Categories.Utility:CreateModule({
		Name = 'LagbackAura',
		Tags = {'Experimental'},
		Function = function(callback)
			if callback then
				repeat
					task.wait(0.5)
					if not entitylib.isAlive then continue end

					local plrs = entitylib.AllPosition({
						Range = 30,
						Wallcheck = Targets.Walls.Enabled or nil,
						Part = 'RootPart',
						Players = Targets.Players.Enabled,
						NPCs = Targets.NPCs.Enabled,
						Limit = 1,
						Sort = sortmethods[Sort.Value]
					})

					if #plrs > 0 and plrs[1].Player then
						local actionBar = lplr.PlayerGui:FindFirstChild('ActionBarScreenGui')
						actionBar = actionBar and actionBar:FindFirstChild('ActionBar')
						local progBar = actionBar and actionBar:FindFirstChild('ProgressBarContainer')
						local bar = progBar and progBar:FindFirstChild('ProgressBar')
						if not bar or bar.Size.X.Scale < 0.33 then continue end

						fire('useAbility', 'elk_summon')
						task.wait(0.1)
						fire('SigridBeginChargeRequest', {player = plrs[1].Player})
						task.wait(1)
						fire('Dismount', {mountType = 'elk'})
						task.wait(7)
					end
				until not LagbackAura.Enabled
			end
		end,
		Tooltip = 'Charges the nearest player with the Sigrid elk to lag them back'
	})
	Targets = LagbackAura:CreateTargets({
		Players = true,
		NPCs = true
	})
	Sort = LagbackAura:CreateDropdown({
		Name = 'Target Mode',
		List = sortlist
	})
end)

