run(function()
	local Main = vape.Libraries.mergedModule(kits, {
		Name = 'TrixieDisabler',
		Category = 'Ability',
		Tooltip = 'Controls your clone while warping, warps onto targets and removes the cooldown'
	})

run(function()
	local TrixieDisabler
	local KeepClose, CloseDistance
	local STALL_TIMEOUT = 3
	local previousClonePosition
	local realRoot, character, humanoid, clone
	local diedConnection
	local savedHipHeight, savedTransparency, savedCanCollide, savedCanQuery, savedQueryIgnored
	local warping, awaitingRewind, rewindRequested, rewinding = false, false, false, false
	local warpTimeout, phaseEnd, nextAction, rewindReadyAt = 0, 0, 0, 0

	local function snapToClone()
		local target = clone.CFrame
		local offset = target.Position - realRoot.Position
		if offset.Magnitude > 100 then
			target = CFrame.new(realRoot.Position + offset.Unit * 100) * target.Rotation
		end
		realRoot.CFrame = target
	end

	local function release(moveToClone)
		if not realRoot then return end
		if diedConnection then
			diedConnection:Disconnect()
			diedConnection = nil
		end

		if realRoot.Parent and character.Parent then
			local velocity = realRoot.AssemblyLinearVelocity
			character.Parent = replicatedStorage
			realRoot.Parent = character
			if clone then
				if moveToClone then
					snapToClone()
					velocity = clone.AssemblyLinearVelocity
				end
				clone:Destroy()
			end
			character.PrimaryPart = realRoot
			character.Parent = workspace
			realRoot.Transparency = savedTransparency
			realRoot.CanCollide = savedCanCollide
			bedwars.QueryUtil:setQueryIgnored(realRoot, savedQueryIgnored)
			realRoot.CanQuery = savedCanQuery
			if humanoid.Parent then
				humanoid.HipHeight = savedHipHeight
			end
			realRoot.AssemblyLinearVelocity = velocity
			local entity = entitylib.character
			if entity and entity.Character == character then
				entity.HumanoidRootPart = realRoot
				entity.RootPart = realRoot
			end
		else
			if clone then clone:Destroy() end
			if realRoot.Parent then realRoot:Destroy() end
		end

		if store.rootpart == realRoot then
			store.rootpart = nil
		end
		realRoot, character, clone, humanoid = nil, nil, nil, nil
		previousClonePosition = nil
		warping, awaitingRewind, rewindRequested, rewinding = false, false, false, false
		warpTimeout, phaseEnd, nextAction, rewindReadyAt = 0, 0, 0, 0
	end

	local function capture()
		if realRoot or store.rootpart or vape.MovementOwner or not entitylib.isAlive or store.equippedKit ~= 'void_walker' then
			return false
		end
		local char = lplr.Character
		if not char or not char.Parent or entitylib.character.Character ~= char or entitylib.character.Humanoid.Health <= 0 then
			return false
		end
		local controller = bedwars.VoidWalkerKitController
		if controller.playerWarpDataMap[lplr] or controller.playerBeamOriginOverrideMap[lplr]
			or not bedwars.AbilityController:canUseAbility('void_walker_warp', {disableBlockedAbilityAlert = true}) then
			return false
		end
		local root = entitylib.character.Humanoid.RootPart
		if not root or root.Parent ~= char then
			return false
		end

		character, realRoot, humanoid = char, root, entitylib.character.Humanoid
		savedTransparency = realRoot.Transparency
		savedHipHeight = humanoid.HipHeight
		savedCanQuery = realRoot.CanQuery
		savedCanCollide = realRoot.CanCollide
		savedQueryIgnored = bedwars.QueryUtil:isQueryIgnored(realRoot)

		character.Parent = replicatedStorage
		clone = realRoot:Clone()
		clone.Parent = character
		realRoot.Transparency = 1
		realRoot.Parent = workspace
		clone.AssemblyLinearVelocity = realRoot.AssemblyLinearVelocity
		realRoot.AssemblyLinearVelocity = Vector3.zero
		realRoot.AssemblyAngularVelocity = Vector3.zero
		store.rootpart = realRoot
		character.PrimaryPart = clone
		character.Parent = workspace
		bedwars.QueryUtil:setQueryIgnored(clone, true)
		bedwars.QueryUtil:setQueryIgnored(realRoot, true)

		diedConnection = humanoid.Died:Connect(function()
			if character == char then
				release()
			end
		end)
		return true
	end

	TrixieDisabler = Main:Part({
		Label = 'Disabler',
		Name = 'TrixieDisabler',
		Category = 'Ability',
		Function = function(callback)
			if not callback then return end

			local controller = bedwars.VoidWalkerKitController
			local balance = require(replicatedStorage.TS.games.bedwars.kit.kits['void-walker']['void-walker-kit-balance']).VoidWalkerKitBalance
			local gameWorldUtil = require(replicatedStorage.TS.util['game-world-util']).GameWorldUtil
			local warpRemote = bedwars.Client:Get('VoidWalker_ClientUsedWarpAbility')
			local old = {
				teleportPlayer = controller.teleportPlayer,
				useWarpAbility = controller.useWarpAbility,
				createPortal = controller.createPortal,
				playPortalOpenSound = controller.playPortalOpenSound,
				playPortalCloseSound = controller.playPortalCloseSound,
				enableBeam = controller.enableBeam,
				onAbilityUsed = controller.onAbilityUsed
			}
			local oldAddAbilityButton = bedwars.AbilityController.addAbilityButton
			local damageBuff = require(replicatedStorage.TS['status-effect']['status-effect-meta']).StatusEffectMeta.void_walker_damage_buff
			local oldNoDisplay = damageBuff and damageBuff.noDisplay
			local active = true
			local hiddenPortals, hiddenCount = {}, 0

			local function ownPortal(position)
				if not realRoot or typeof(position) ~= 'Vector3' then return false end
				if realRoot.Parent and (position - realRoot.Position).Magnitude <= balance.WARP_DISTANCE + 5 then
					return true
				end
				return clone ~= nil and clone.Parent ~= nil and (position - clone.Position).Magnitude <= 15
			end

			TrixieDisabler:Clean(function()
				active = false
				for name, fn in old do controller[name] = fn end
				table.clear(hiddenPortals)
				if damageBuff then damageBuff.noDisplay = oldNoDisplay end
				bedwars.AbilityController.addAbilityButton = oldAddAbilityButton
				local rewind = bedwars.AbilityController:getEnabledAbility('void_walker_rewind')
				if rewind then
					oldAddAbilityButton(bedwars.AbilityController, rewind)
				end
				release(humanoid and humanoid.Health > 0 and lplr.Character == character)
			end)

			if damageBuff then damageBuff.noDisplay = true end

			bedwars.AbilityController.addAbilityButton = function(self, ability, ...)
				if ability.abilityId == 'void_walker_rewind' then return end
				return oldAddAbilityButton(self, ability, ...)
			end
			if controller.rewindUIMaid then
				controller.rewindUIMaid:DoCleaning()
			end
			for _, object in lplr.PlayerGui:GetDescendants() do
				if object.Name == 'void_walker_rewind' and object:IsA('GuiObject') then
					local visible = object.Visible
					object.Visible = false
					TrixieDisabler:Clean(function()
						if object.Parent then object.Visible = visible end
					end)
				end
			end

			controller.onAbilityUsed = function(self, player, data, ...)
				if active and realRoot and type(data) == 'table' and data.ability == 'void_walker_warp' then return end
				return old.onAbilityUsed(self, player, data, ...)
			end
			controller.createPortal = function(self, position, ...)
				if active and ownPortal(position) then
					if hiddenCount >= 32 then
						table.clear(hiddenPortals)
						hiddenCount = 0
					end
					hiddenPortals[position] = true
					hiddenCount += 1
					return Instance.new('Model')
				end
				return old.createPortal(self, position, ...)
			end
			controller.playPortalOpenSound = function(self, position, ...)
				if active and (hiddenPortals[position] or ownPortal(position)) then return end
				return old.playPortalOpenSound(self, position, ...)
			end
			controller.playPortalCloseSound = function(self, position, ...)
				if active and (hiddenPortals[position] or ownPortal(position)) then return end
				return old.playPortalCloseSound(self, position, ...)
			end
			controller.enableBeam = function(self, beam, ...)
				if active and realRoot and beam == self.playerBeamMap[lplr] then return end
				return old.enableBeam(self, beam, ...)
			end
			for _, portal in controller.portals do
				if portal.Parent then portal.Parent = replicatedStorage end
			end
			controller.teleportPlayer = function(self, player, a, b, delay, skip, ...)
				if active and realRoot and lplr.Character == character and player == lplr then
					if not skip then
						warping, awaitingRewind = true, true
						phaseEnd = os.clock() + math.max(delay, 0) + 0.2
						warpTimeout = phaseEnd + STALL_TIMEOUT
					end
					return
				end
				return old.teleportPlayer(self, player, a, b, delay, skip, ...)
			end
			controller.useWarpAbility = function(self, player, ...)
				local ownClone = active and player == lplr and lplr.Character == character and clone
				local velocity = ownClone and ownClone.AssemblyLinearVelocity
				local result = old.useWarpAbility(self, player, ...)
				if active and player == lplr and self.rewindUIMaid then
					self.rewindUIMaid:DoCleaning()
				end
				if ownClone and ownClone == clone and ownClone.Parent then
					ownClone.AssemblyLinearVelocity = velocity
				end
				return result
			end

			TrixieDisabler:Clean(bedwars.Client:Get('VoidWalker_Rewind'):Connect(function(data)
				if active and warping and rewindRequested and realRoot and lplr.Character == character and data.player == lplr then
					rewinding = true
					phaseEnd = os.clock() + math.max(data.endTime - workspace:GetServerTimeNow(), 0)
					rewindReadyAt = data.endTime + balance.REWIND_COOLDOWN
					warpTimeout = phaseEnd + STALL_TIMEOUT
				end
			end))
			TrixieDisabler:Clean(lplr.CharacterRemoving:Connect(function(char)
				if active and character == char then release() end
			end))

			TrixieDisabler:Clean(runService.Heartbeat:Connect(function()
				if not active then return end
				if not realRoot then
					capture()
					return
				end
				if lplr.Character ~= character or not character.Parent or not realRoot.Parent or not clone.Parent
					or humanoid.Health <= 0 or store.equippedKit ~= 'void_walker' or vape.MovementOwner then
					release()
					return
				end
				realRoot.AssemblyLinearVelocity = Vector3.zero
				realRoot.AssemblyAngularVelocity = Vector3.zero
				local now = os.clock()

				local clonePosition = clone.Position
				if KeepClose.Enabled and previousClonePosition then
					local offset = clonePosition - realRoot.Position
					local flat = Vector3.new(offset.X, 0, offset.Z)
					local excess = flat.Magnitude - CloseDistance.Value
					if excess > 0 then
						local away = flat.Unit
						local moved = clonePosition - previousClonePosition
						local outward = moved:Dot(away)
						if outward > 0 and outward < 50 then
							local keep = math.clamp(1 - excess / CloseDistance.Value, 0.35, 1)
							clone.CFrame -= away * outward * (1 - keep)
							clonePosition = clone.Position
						end
					end
				end
				previousClonePosition = clonePosition

				if rewinding and now >= phaseEnd then
					controller:disablePlayerBeam(lplr)
					warping, awaitingRewind, rewindRequested, rewinding = false, false, false, false
					nextAction = now
				end
				if warping and now >= warpTimeout then
					warping, awaitingRewind, rewindRequested, rewinding = false, false, false, false
					nextAction = now + 0.1
					return
				end

				if not awaitingRewind and not rewinding then
					if not warping and controller.playerWarpDataMap[lplr] then
						warping, awaitingRewind = true, true
						phaseEnd, warpTimeout = now, now + STALL_TIMEOUT
					elseif now >= nextAction and not controller.playerWarpDataMap[lplr] and not controller.playerBeamOriginOverrideMap[lplr]
						and bedwars.AbilityController:canUseAbility('void_walker_warp', {disableBlockedAbilityAlert = true}) then
						local camera = workspace.CurrentCamera
						if not camera then return end
						local origin = realRoot.Position
						local offset = clone.Position - origin
						local direction = offset.Magnitude > 0.1 and offset.Unit or camera.CFrame.LookVector
						local distance = math.clamp(offset.Magnitude, 1, balance.WARP_DISTANCE)
						local hit = gameWorldUtil.raycastWithOnlyWorldCollision(origin, direction, distance)
						if not warping then warpTimeout = now + STALL_TIMEOUT end
						warping = true
						nextAction = now + 0.1
						warpRemote:SendToServer({
							clientStartPosition = origin,
							direction = direction,
							clientDestinationPosition = hit and hit.Position or origin + direction * distance
						})
					end
				elseif awaitingRewind and not rewinding and now >= phaseEnd and workspace:GetServerTimeNow() >= rewindReadyAt
					and (not rewindRequested or now >= nextAction)
					and bedwars.AbilityController:getEnabledAbility('void_walker_rewind')
					and bedwars.AbilityController:canUseAbility('void_walker_rewind', {disableBlockedAbilityAlert = true}) then
					if not rewindRequested then warpTimeout = now + STALL_TIMEOUT end
					rewindRequested = true
					nextAction = now + 0.1
					bedwars.AbilityController:useAbility('void_walker_rewind')
				end
			end))

			capture()
		end,
		Tooltip = 'Repeats Warp and Rewind so you can move freely as your clone'
	})
	KeepClose = TrixieDisabler:CreateGroup({
		Name = 'Keep close',
		Default = true,
		Tooltip = 'Slows your clone so your camera stays close'
	})
	CloseDistance = KeepClose:CreateSlider({
		Name = 'Close distance',
		Min = 10,
		Max = 100,
		Default = 30,
		Suffix = 'studs',
		Tooltip = 'How far your clone can get ahead before slowing down'
	})
end)

run(function()

	local util = vape.Libraries.bedwarsutil
	local AutoTrixie
	local Targets
	local Warp
	local WarpRange
	local Rewind
	local Health
	local nextAbility = 0

	AutoTrixie = Main:Part({
		Label = 'Auto warp',
		Name = 'AutoTrixie',
		Function = function(callback)
			if callback then
				nextAbility = 0

				repeat
					if entitylib.isAlive and store.equippedKit == 'void_walker' and tick() >= nextAbility then
						local humanoid = entitylib.character.Humanoid

						if Rewind.Enabled and humanoid.Health <= (humanoid.MaxHealth * (Health.Value / 100)) and bedwars.AbilityController:canUseAbility('void_walker_rewind', {disableBlockedAbilityAlert = true}) then
							nextAbility = tick() + 1
							bedwars.AbilityController:useAbility('void_walker_rewind')
						elseif Warp.Enabled and bedwars.AbilityController:canUseAbility('void_walker_warp', {disableBlockedAbilityAlert = true}) then
							local target = entitylib.EntityPosition({
								Range = WarpRange.Value,
								Part = 'RootPart',
								Players = Targets.Players.Enabled,
								NPCs = Targets.NPCs.Enabled,
								Wallcheck = Targets.Walls.Enabled,
								Sort = sortmethods.Distance
							})

							if target then
								local root = entitylib.character.RootPart
								root.CFrame = CFrame.lookAlong(root.Position, (target.RootPart.Position - root.Position) * Vector3.new(1, 0, 1))
								nextAbility = tick() + 1
								bedwars.AbilityController:useAbility('void_walker_warp')
							end
						end
					end
					task.wait(0.1)
				until not AutoTrixie.Enabled
			end
		end,
		Tooltip = 'Warps you onto your target and back out when in danger'
	})

	Targets = AutoTrixie:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})
	Warp = AutoTrixie:CreateGroup({
		Name = 'Warp to target',
		Default = true,
		Tooltip = 'Faces the closest enemy before warping'
	})
	WarpRange = Warp:CreateSlider({
		Name = 'Warp range',
		Min = 5,
		Max = 80,
		Default = 40,
		Suffix = util.Studs
	})
	Rewind = AutoTrixie:CreateGroup({
		Name = 'Rewind on low health',
		Default = true,
	})
	Health = Rewind:CreateSlider({
		Name = 'Health',
		Min = 1,
		Max = 100,
		Default = 40,
		Suffix = '%'
	})
end)

run(function()
	local InfiniteTrixie
	local oldSetOnCooldown
	local oldUseAbility

	InfiniteTrixie = Main:Part({
		Label = 'No warp cooldown',
		Name = 'InfiniteTrixie',
		Category = 'Ability',
		Function = function(callback)
			local abilities = bedwars.AbilityController
			if callback then
				local cooldowns = abilities.cooldownController
				oldSetOnCooldown = cooldowns.setOnCooldown
				cooldowns.setOnCooldown = function(self, ability, ...)
					if ability == 'void_walker_warp' then return end
					return oldSetOnCooldown(self, ability, ...)
				end

				oldUseAbility = abilities.useAbility
				abilities.useAbility = function(self, ability, ...)
					if ability == 'void_walker_warp' then
						if lplr.Character and self:canUseAbility(ability) then
							bedwars.SyncEvents.AbilityUsed:fire(lplr.Character, ability, ...)
						end
						return
					end
					return oldUseAbility(self, ability, ...)
				end

				cooldowns:removeCooldown('void_walker_warp')
			else
				if oldSetOnCooldown then abilities.cooldownController.setOnCooldown = oldSetOnCooldown end
				if oldUseAbility then abilities.useAbility = oldUseAbility end
				oldSetOnCooldown, oldUseAbility = nil, nil
			end
		end,
		Tooltip = 'Removes Rift Warp\'s cooldown'
	})
end)

end)

