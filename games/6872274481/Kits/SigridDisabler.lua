run(function()
	local SigridDisabler
	local elkCtrl = nil
	local modMaid = nil
	local sentMount = false

	local function getElk()
		local ok, Knit = pcall(function()
			return require(game.ReplicatedStorage.rbxts_include.node_modules['@easy-games'].knit.src).KnitClient
		end)
		if not ok or not Knit then return nil end
		return Knit.Controllers.ElkMasterController
	end

	SigridDisabler = vape.Categories.Kits:CreateModule({
		Name = 'Sigrid Disabler',
		Function = function(callback)
			if callback then
				elkCtrl = getElk()
				if not elkCtrl then
					notif('Sigrid Disabler', 'u aint on sigrid gng', 5, 'alert')
					task.defer(function()
						if SigridDisabler.Enabled then
							SigridDisabler:Toggle()
						end
					end)
					return
				end

				sentMount = false
				pcall(function()
					local Knit = require(game.ReplicatedStorage.rbxts_include.node_modules['@easy-games'].knit.src).KnitClient
					local Maid = require(game.ReplicatedStorage.rbxts_include.node_modules['@rbxts'].maid.Maid)
					modMaid = Maid.new()
					modMaid:GiveTask(Knit.Controllers.SprintController:getMovementStatusModifier():addModifier({
						blockSprint = false,
						moveSpeedMultiplier = 1.5
					}))
					modMaid:GiveTask(Knit.Controllers.JumpHeightController:getJumpModifier():addModifier({
						jumpHeightMultiplier = 1.6
					}))
				end)

				local lastForce = 0
				SigridDisabler:Clean(runService.Heartbeat:Connect(function()
					if not elkCtrl or not SigridDisabler.Enabled then return end
					if (tick() - lastForce) < 0.25 then return end
					lastForce = tick()
					pcall(function()
						elkCtrl.isMounted = true
						if elkCtrl.summonAbilityMaid then
							elkCtrl.summonAbilityMaid:DoCleaning()
							elkCtrl.summonAbilityMaid = nil
						end
						local Knit = require(game.ReplicatedStorage.rbxts_include.node_modules['@easy-games'].knit.src).KnitClient
						Knit.Controllers.BlockPlacementController:enableBlockPlacer()
					end)
				end))

				task.spawn(function()
					repeat
						if entitylib.isAlive and store.equippedKit == 'elk_master' then
							if not sentMount then
								sentMount = true
								pcall(function()
									bedwars.Client:Get('ElkKitMounted'):SendToServer()
								end)
							end
						else
							sentMount = false
						end
						task.wait(0.5)
					until not SigridDisabler.Enabled
				end)
			else
				sentMount = false
				if modMaid then
					pcall(function() modMaid:DoCleaning() end)
					modMaid = nil
				end
				if elkCtrl then
					pcall(function() elkCtrl.isMounted = false end)
					pcall(function()
						if elkCtrl.summonAbilityMaid then
							elkCtrl.summonAbilityMaid:DoCleaning()
							elkCtrl.summonAbilityMaid = nil
						end
						if elkCtrl.playerModifierMaid then
							elkCtrl.playerModifierMaid:DoCleaning()
							elkCtrl.playerModifierMaid = nil
						end
					end)
					pcall(function()
						local Knit = require(game.ReplicatedStorage.rbxts_include.node_modules['@easy-games'].knit.src).KnitClient
						Knit.Controllers.SwordController:toggleSwordSwing(false)
						Knit.Controllers.BlockPlacementController:enableBlockPlacer()
					end)
					pcall(function()
						local MountType = require(game.ReplicatedStorage.TS.mount['mount-type']).MountType
						bedwars.Client:Get('Dismount'):SendToServer({mountType = MountType.ELK})
					end)
					pcall(function()
						bedwars.Client:Get('Dismount'):SendToServer({mountType = 'elk'})
					end)
				end
				elkCtrl = nil
			end
		end
	})
end)

