run(function()
	local InfiniteKrystal
	local Momentum
	local Mode
	local Freeze
	local Old
	local bound = false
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

	local function stop()
		if Old then
			bedwars.GlacialSkaterController.updateMomentum = Old
			Old = nil
		end
		if bound then
			bound = false
			runService:UnbindFromRenderStep('InfiniteKrystalMovement')
			release()
		end
	end

	local function start()
		if not Momentum.Enabled then return end
		if Mode.Value == 'Method 2' then
			local last = 0
			bound = true
			runService:BindToRenderStep('InfiniteKrystalMovement', Enum.RenderPriority.Character.Value + 2, function()
				if store.equippedKit ~= 'glacial_skater' then
					release()
					return
				end
				local now = tick()
				if now - last < 0.016 then return end
				last = now
				local controller = bedwars.GlacialSkaterController
				if controller then
					driving = true
					pcall(controller.updateMomentum, controller, 100, 'newValue')
				end
			end)
		else
			Old = bedwars.GlacialSkaterController.updateMomentum
			bedwars.GlacialSkaterController.updateMomentum = function(self, ...)
				self.momentum = 1000
				self.lastMomentumReport = workspace:GetServerTimeNow()
				return Old(self, ...)
			end
		end
	end

	local function getBed()
		local localPosition = entitylib.character.RootPart.Position
		for _, v in collectionService:GetTagged('bed') do
			if (localPosition - v.Position).Magnitude <= 22 and not v:GetAttribute(`Team{lplr:GetAttribute('Team') or -1}NoBreak`) then
				return v
			end
		end
	end

	local function defended(bed)
		for _, v in workspace:GetPartBoundsInRadius(bed.Position, 20) do
			if v ~= bed and v:GetAttribute('PlacedByUserId') then
				return true
			end
		end
		return false
	end

	InfiniteKrystal = vape.Categories.Kits:CreateModule({
		Name = 'InfiniteKrystal',
		Category = 'Ability',
		Function = function(callback)
			stop()
			if callback then
				start()
				repeat
					if Freeze.Enabled and entitylib.isAlive and store.equippedKit == 'glacial_skater' and bedwars.AbilityController:canUseAbility('skating_freeze', {disableBlockedAbilityAlert = true}) then
						local bed = getBed()
						if bed and defended(bed) then
							bedwars.AbilityController:useAbility('skating_freeze')
						end
					end
					task.wait(0.1)
				until not InfiniteKrystal.Enabled
			end
		end,
		Tooltip = 'Never run out of momentum'
	})
	Momentum = InfiniteKrystal:CreateGroup({
		Name = 'Infinite momentum',
		Default = true,
		Function = function(callback)
			if InfiniteKrystal.Enabled then
				stop()
				start()
			end
		end
	})
	Mode = Momentum:CreateDropdown({
		Name = 'Mode',
		List = {'Method 1', 'Method 2'},
		Darker = true,
		Function = function()
			if InfiniteKrystal.Enabled then
				stop()
				start()
			end
		end,
		Tooltip = 'Which way of keeping momentum full to use'
	})
	Freeze = InfiniteKrystal:CreateToggle({
		Name = 'Freeze bed defense',
		Default = false,
		Tooltip = 'Freezes enemy bed defenses when you are next to them'
	})
end)

