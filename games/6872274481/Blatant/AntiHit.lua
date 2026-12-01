run(function()
	local v4 = replicatedStorage
	local v5 = runService
	local entity = entitylib
	local localPlayer = lplr
	local v11 = nil
	local humanoidRootPart = nil
	local character = nil
	local clone = nil
	local hipHeight = nil
	local vector = Vector3.new(1, 0, 1)
	local tbl3 = {}
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.RespectCanCollide = true
	local map = nil
	local n = 0

	local tbl4 = {
		EngageRange = 18,
		NearRange = 8,
		ReleaseRange = 26,
		Lead = 1,
		EnemyReach = 14.4,
		Margin = 2.5,
		MinDistance = 6,
		Tilt = 0.25,
		Steep = 0.08,
		Hold = 1.7,
		Rest = 0.15,
		Scan = 0.1,
		Drop = 6,
		Entry = 6,
		Depth = 60,
		HoverWidth = 2.4,
		KneeHeight = 1.2,
		HeadHeight = 2.4,
		PassageStep = 1.5,
		ReturnReach = 3,
		ReturnTime = 1.5,
		Retry = 1,
		Offsets = { Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3) },
	}

	local function fn6()
		table.clear(tbl3)
		if not humanoidRootPart then
			return false
		end
		local flag

		if humanoidRootPart.Parent and character and character.Parent then
			local assemblyLinearVelocity = humanoidRootPart.AssemblyLinearVelocity
			character.Parent = v4
			humanoidRootPart.Parent = character

			if clone then
				humanoidRootPart.CFrame = clone.CFrame
				assemblyLinearVelocity = clone.AssemblyLinearVelocity
				clone:Destroy()
			end

			character.PrimaryPart = humanoidRootPart
			character.Parent = workspace
			humanoidRootPart.CanCollide = true
			local humanoid = character:FindFirstChildOfClass("Humanoid")

			if humanoid then
				humanoid.HipHeight = hipHeight
			end

			humanoidRootPart.AssemblyLinearVelocity = assemblyLinearVelocity
			flag = true
		else
			flag = false

			if clone then
				clone:Destroy()
			end
		end

		humanoidRootPart = nil
		character = nil
		clone = nil
		store.rootpart = nil
		return flag
	end

	local function fn7()
		local killaura = vape.Modules.Killaura
		local attackRange = killaura and killaura.Enabled and killaura.Options["Attack range"]
		attackRange = attackRange and attackRange.Value
		local v12

		if attackRange then
			v12 = attackRange
		else
			v12 = getReach(store.tools.sword and store.tools.sword.tool)
		end

		return v12
	end

	local function fn8(arg)
		local hand = (store.inventories[arg.Player] or {}).hand
		local tool = hand and hand.tool and bedwars.ItemMeta[hand.tool.Name]
		return tool and tool.sword and tool.sword.attackRange or store.swordDistance or tbl4.EnemyReach
	end

	local function fn9(arg)
		if map ~= store.map then
			map = store.map
			overlapParams.FilterDescendantsInstances = { map }
		end

		local n2 = arg.Y - entity.character.HipHeight + tbl4.KneeHeight
		local n3 = arg.Y + tbl4.HeadHeight
		return #workspace:GetPartBoundsInBox(CFrame.new(arg.X, (n2 + n3) / 2, arg.Z), Vector3.new(tbl4.HoverWidth, n3 - n2, tbl4.HoverWidth), overlapParams) == 0
	end

	local function fn10(arg, arg2)
		local n2 = arg2 - arg
		local v12 = math.ceil(n2.Magnitude / tbl4.PassageStep)

		for i = 1, v12 do
			if not fn9(arg + n2 * i / v12) then
				return false
			end
		end

		return true
	end

	local function fn11(arg)
		local vector2 = Vector3.new(0, -entity.character.HipHeight - 2, 0)
		local hit = workspace:Raycast(arg + Vector3.new(0, 1, 0), vector2, store.airRay)
		if not hit or hit.Normal.Y <= 0.65 then
			return true
		end
		local n2 = 0

		for _, v12 in tbl4.Offsets, nil, nil do
			local hit2 = workspace:Raycast(arg + v12 + Vector3.new(0, 1, 0), vector2, store.airRay)

			if hit2 and hit2.Normal.Y > 0.65 and math.abs(hit2.Position.Y - hit.Position.Y) < 1 then
				n2 += 1
			end
		end

		return n2 < 2
	end

	local function fn12(arg, arg2, arg3)
		local position = arg.Position
		local hipHeight2 = entity.character.HipHeight
		local n2 = arg.CFrame.LookVector * vector
		local unit = n2.Magnitude > 0.01 and n2.Unit or Vector3.new(0, 0, 1)
		local vector2 = Vector3.new(unit.Z, 0, -unit.X)
		local tbl5 = { -unit * tbl4.Tilt, vector2 * tbl4.Tilt, -vector2 * tbl4.Tilt, unit * tbl4.Tilt, -unit * tbl4.Steep, vector2 * tbl4.Steep }

		for i = 0, #tbl5 - 1 do
			local n3 = (arg3 + i - 1) % #tbl5 + 1
			local unit2 = (Vector3.new(0, 1, 0) + tbl5[n3]).Unit
			local hit = workspace:Raycast(position, unit2 * arg2, store.airRay)
			local n4 = position + unit2 * (hit and math.max((hit.Position - position).Magnitude - 2, 0) or arg2)
			local airRay = store.airRay
			local hit2 = workspace:Raycast(n4, Vector3.new(0, -(arg2 + 12), 0), airRay)
			if (n4 - position).Magnitude >= tbl4.MinDistance and fn9(n4) and hit2 and hit2.Position.Y >= position.Y - hipHeight2 - tbl4.Drop and not fn11(hit2.Position + Vector3.new(0, hipHeight2, 0)) and fn10(n4, Vector3.new(n4.X, hit2.Position.Y + hipHeight2, n4.Z)) then
				return n4 - position, n3
			end
		end

		return nil, nil
	end

	local function fn13(at, arg)
		local n2 = (arg - at) * vector
		tbl3.at = at
		local v12 = humanoidRootPart
		local cframe

		if n2.Magnitude > 0.1 then
			cframe = CFrame.lookAlong(at, n2)
		else
			local rotation = humanoidRootPart.CFrame.Rotation
			cframe = CFrame.new(at) * rotation
		end

		v12.CFrame = cframe
		humanoidRootPart.AssemblyLinearVelocity = Vector3.new(0, 2.5, 0)
	end

	local function fn14(ent, arg, since, arg2)
		local hipHeight2 = entity.character.HipHeight
		local position = ent.RootPart.Position

		if tbl3.ent ~= ent then
			local v12 = tbl3
			local v13 = tbl3
			local v14 = tbl3
			local v15 = tbl3
			tbl3.ent = ent

			if tbl3.up == nil then
				v12.up = true
				v13.since = since
			end

			v14.tilt = 1
			v15.scanAt = 0
		end

		if tbl3.scanAt <= since then
			local v12, tilt = fn12(ent.RootPart, arg, tbl3.tilt)
			local v13 = tbl3
			local v14 = tbl3
			local v15 = tbl3
			tilt = tilt or tbl3.tilt
			local scanAt = since + tbl4.Scan
			v13.offset = v12
			v14.tilt = tilt
			v15.scanAt = scanAt
		end

		if not tbl3.offset then
			return false
		end
		local killaura = vape.Modules.Killaura
		local hitreg = killaura and killaura.Options["Max Hitreg"]
		local attacking = killaura and killaura.Enabled and hitreg and hitreg.Enabled and store.attacking or false
		local lastAttack = bedwars.SwordController.lastAttack
		local n2 = workspace:GetServerTimeNow() - lastAttack
		local n3 = math.clamp(arg2 * 1.5, 0.05, 0.1)

		if tbl3.up and since - tbl3.since >= tbl4.Hold and (not attacking or n2 <= n3 or n2 > 0.4) then
			local v12 = tbl3
			tbl3.up = false
			v12.since = since
		elseif not tbl3.up and since - tbl3.since >= tbl4.Rest then
			local v12 = tbl3
			tbl3.up = true
			v12.since = since
		end

		local n4 = position + tbl3.offset
		local n5 = (n4 - tbl3.at) * vector
		local n6 = getSpeed() * math.max(arg2, 0.0041666666666666666)
		local n7

		if not (n6 < n5.Magnitude) then
			n7 = n4
		else
			local n8 = n5.Unit * n6
			n7 = Vector3.new(tbl3.at.X, n4.Y, tbl3.at.Z) + n8
		end

		local airRay = store.airRay
		local hit = workspace:Raycast(n7, Vector3.new(0, -(n7.Y - position.Y + hipHeight2 + tbl4.Depth), 0), airRay)
		if not hit then
			return false
		end
		local vector2 = Vector3.new(n7.X, hit.Position.Y + hipHeight2, n7.Z)
		local margin = tbl4.Margin
		local flag = ((position - n7) * vector).Magnitude <= fn8(ent) + margin

		if not (tbl3.up and (flag or ((n4 - n7) * vector).Magnitude <= tbl4.Entry)) then
			n7 = vector2
		elseif ((n4 - n7) * vector).Magnitude > tbl4.Entry then
			local flat = math.max(((position - n7) * vector).Magnitude - tbl4.Lead, 0)
			local shell = Vector3.new(n7.X, math.clamp(position.Y + math.sqrt(math.max(arg * arg - flat * flat, 0)), vector2.Y, math.max(n7.Y, vector2.Y)), n7.Z)

			if fn10(humanoidRootPart.Position, shell) then
				n7 = shell
			end
		end

		if not fn10(humanoidRootPart.Position, n7) then
			return false
		end
		tbl3.home = nil
		fn13(n7, position)
		return true
	end

	local function fn15(arg, arg2)
		tbl3.home = tbl3.home or arg
		local position = clone and clone.Position
		local at = tbl3.at or humanoidRootPart.Position
		local vector2 = position and (position - at) * vector or Vector3.zero

		if not position or vector2.Magnitude <= tbl4.ReturnReach or arg - tbl3.home > tbl4.ReturnTime then
			n = arg + tbl4.Retry
			fn6()
			return
		end

		local magnitude = vector2.Magnitude
		local n2 = at + vector2.Unit * math.min(getSpeed() * math.max(arg2, 0.0041666666666666666), magnitude)
		local z = n2.Z
		local airRay = store.airRay
		local hit = workspace:Raycast(Vector3.new(n2.X, math.max(at.Y, position.Y) + 3, z), Vector3.new(0, -tbl4.Depth, 0), airRay)
		hit = hit and Vector3.new(n2.X, hit.Position.Y + entity.character.HipHeight, n2.Z)

		if not hit or not fn10(humanoidRootPart.Position, hit) then
			n = arg + tbl4.Retry
			fn6()
			return
		end

		fn13(hit, position)
	end

	local function walkable(from, to)
		local delta = (to - from) * vector
		local steps = math.ceil(delta.Magnitude / 3)
		local top = math.max(from.Y, to.Y) + 3
		local reach = Vector3.new(0, -(math.abs(from.Y - to.Y) + 12), 0)

		for i = 1, steps - 1 do
			local at = from + delta * i / steps

			if not workspace:Raycast(Vector3.new(at.X, top, at.Z), reach, store.airRay) then
				return false
			end
		end

		return true
	end

	v11 = vape.Categories.Blatant:CreateModule({
		Name = "AntiHit",
		Function = function(arg)
			if arg then
				local flag = nil
				local minDistance = tbl4.MinDistance

				v11:Clean(v5.PreSimulation:Connect(function(deltaTime)
					if not entity.isAlive or not humanoidRootPart or not humanoidRootPart.Parent or vape.MovementOwner or not isnetworkowner(humanoidRootPart) then
						return
					end
					local now = os.clock()
					if flag and flag.RootPart and fn14(flag, minDistance, now, deltaTime) then
						return
					end
					fn15(now, deltaTime)
				end))

				while true do
					if vape.MovementOwner then
						flag = nil
						fn6()
					elseif entity.isAlive and store.matchState == 1 then
						local position = (localPlayer.Character and localPlayer.Character.PrimaryPart or entity.character.RootPart).Position

						if flag and (flag.Health <= 0 or not flag.Character.Parent or (flag.RootPart.Position - position).Magnitude > tbl4.ReleaseRange) then
							flag = nil
						end

						if not flag then
							local killauraTarget = store.KillauraTarget

							flag = killauraTarget and killauraTarget.Health > 0 and (killauraTarget.RootPart.Position - position).Magnitude <= tbl4.EngageRange and killauraTarget or entity.EntityPosition({
								Origin = position,
								Range = tbl4.EngageRange,
								Players = true,
								NPCs = true,
								Sort = sortmethods.Distance,
								Part = "RootPart",
							})

							if flag and not (humanoidRootPart and humanoidRootPart.Parent) and (flag.RootPart.Position - position).Magnitude > tbl4.NearRange and not walkable(position, flag.RootPart.Position) then
								flag = nil
							end
						end

						if humanoidRootPart and humanoidRootPart.Parent and not isnetworkowner(humanoidRootPart) then
							flag = nil
							fn6()
						elseif flag then
							local margin = tbl4.Margin
							local minDistance2 = tbl4.MinDistance
							local max = math.max
							local minDistance3 = tbl4.MinDistance
							minDistance = math.clamp(fn8(flag) + margin, minDistance2, max(fn7() - 1, minDistance3))
							local flag2 = os.clock() >= n and not store.rootpart and entity.isAlive and entity.character.Humanoid.Health > 0

							if flag2 then
								flag2 = not (humanoidRootPart and humanoidRootPart.Parent)
							end

							if flag2 and localPlayer.Character.Parent then
								character = localPlayer.Character
								humanoidRootPart = entity.character.HumanoidRootPart
								hipHeight = entity.character.Humanoid.HipHeight
								character.Parent = v4
								clone = humanoidRootPart:Clone()
								clone.Parent = character
								humanoidRootPart.Transparency = 1
								humanoidRootPart.Parent = workspace
								clone.AssemblyLinearVelocity = humanoidRootPart.AssemblyLinearVelocity
								store.rootpart = humanoidRootPart
								character.PrimaryPart = clone
								character.Parent = workspace
								if bedwars.QueryUtil then
									bedwars.QueryUtil:setQueryIgnored(clone, true)
									bedwars.QueryUtil:setQueryIgnored(humanoidRootPart, true)
								end
								table.clear(tbl3)
								tbl3.at = humanoidRootPart.Position
							end
						end
					end

					task.wait(0.1)
					if v11.Enabled then
						continue
					end
					break
				end
			else
				fn6()
			end
		end,
		Tooltip = 'Lifts your hitbox out of enemy reach while you can still hit them',
	})
end)

