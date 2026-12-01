run(function()
	local FlyingBackpackDisabler
	local AirDelay
	local Leeway
	local BlockJump
	local FLAP_COST = 10
	local WINDOW = 3.65
	local RESEND = 0.3
	local HANDBACK = 0.8
	local jumpHook
	local refusedAt = 0
	local lastFlap = 0
	local lastSent = 0
	local retryAt = 0
	local backoffUntil = 0
	local warned = false

	local function backpack()
		local inventory = store.inventory and store.inventory.inventory
		local pack = inventory and inventory.backpack
		if type(pack) == 'table' and pack.itemType == 'flying_backpack' then
			return pack.tool or true
		end
		local slot = lplr.Character and lplr.Character:FindFirstChild('BedWarsBackpackSlot')
		local tool = slot and slot.Value
		return tool and tool.Name == 'flying_backpack' and tool or nil
	end

	local function ready(tool)
		if tick() - lastSent < RESEND or tick() < retryAt then return false end
		local energy = typeof(tool) == 'Instance' and tool:GetAttribute('Energy')
		if type(energy) == 'number' and energy < FLAP_COST then return false end
		return workspace:GetServerTimeNow() >= (tonumber(lplr:GetAttribute('NextFlapReadyTime')) or 0)
	end

	local function flap()
		local sent = tick()
		lastSent = sent
		task.spawn(function()
			local ok, accepted = pcall(function()
				return bedwars.Client:Get('FlyingBackpackFlap'):CallServer()
			end)
			if ok and accepted then
				lastFlap = math.max(lastFlap, sent)
			else
				retryAt = tick() + 0.3
			end
		end)
	end

	local function setJumpBlock(enabled)
		local controller = bedwars.FlyingBackpackController
		if type(controller) ~= 'table' then return end
		if enabled then
			if not jumpHook then
				jumpHook = function() return nil end
				controller.flapWings = jumpHook
			end
		elseif jumpHook then
			if rawget(controller, 'flapWings') == jumpHook then
				controller.flapWings = nil
			end
			jumpHook = nil
		end
	end

	FlyingBackpackDisabler = vape.Categories.Blatant:CreateModule({
		Name = 'FlyingBackpackDisabler',
		Function = function(callback)
			vape.FloatExempt = nil
			setJumpBlock(callback and BlockJump.Enabled)
			if not callback then return end

			warned = false
			lastFlap, lastSent, retryAt, backoffUntil, refusedAt = 0, 0, 0, 0, 0
			FlyingBackpackDisabler:Clean(lplr:GetAttributeChangedSignal('LastTeleported'):Connect(function()
				if not vape.FloatExempt then return end
				backoffUntil = tick() + 10
				vape.FloatExempt = nil
				notif('FlyingBackpackDisabler', 'The server still pulled you back, so TP Down is back on for 10 seconds.', 6, 'warning')
			end))
			FlyingBackpackDisabler:Clean(function()
				vape.FloatExempt = nil
				setJumpBlock(false)
			end)

			local airSince
			repeat
				local tool = entitylib.isAlive and backpack() or nil
				local covered = false
				if not tool then
					airSince = nil
					if entitylib.isAlive and not warned then
						warned = true
						notif('FlyingBackpackDisabler', 'Equip a Flying Backpack. This starts working as soon as one is on your back.', 6, 'warning')
					end
				elseif entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
					airSince = nil
				else
					airSince = airSince or tick()
					local age = tick() - lastFlap
					if tick() - airSince >= AirDelay.Value and age >= WINDOW - math.max(Leeway.Value, HANDBACK + 0.2) and ready(tool) then
						flap()
					end
					covered = age < WINDOW - HANDBACK and tick() >= backoffUntil
					if not covered and vape.FloatExempt and tick() - refusedAt > 15 then
						refusedAt = tick()
						notif('FlyingBackpackDisabler', 'The server stopped accepting flaps here (too high up or out of energy), so TP Down has taken over.', 6, 'warning')
					end
				end
				vape.FloatExempt = covered or nil
				task.wait(0.05)
			until not FlyingBackpackDisabler.Enabled
		end,
		ExtraText = function()
			return vape.FloatExempt and 'Covered' or 'Waiting'
		end,
		Tooltip = 'Uses a Flying Backpack to stay in the air safely'
	})
	AirDelay = FlyingBackpackDisabler:CreateSlider({
		Name = 'Air time',
		Min = 0.2,
		Max = 1.8,
		Default = 1,
		Decimal = 10,
		Suffix = function(val)
			return val == 1 and 'second' or 'seconds'
		end,
		Tooltip = 'How long you are airborne before the first flap'
	})
	Leeway = FlyingBackpackDisabler:CreateSlider({
		Name = 'Leeway',
		Min = 1,
		Max = 2.5,
		Default = 1.2,
		Decimal = 10,
		Suffix = function(val)
			return val == 1 and 'second' or 'seconds'
		end,
		Tooltip = 'How early to send the next flap'
	})
	BlockJump = FlyingBackpackDisabler:CreateToggle({
		Name = 'Block jump flaps',
		Default = true,
		Function = function(callback)
			setJumpBlock(callback and FlyingBackpackDisabler.Enabled)
		end,
		Tooltip = 'Stops mid-air jumps from flapping and using energy'
	})
end)

