run(function()
	local v2 = httpService
	local v3 = playersService
	local v4 = replicatedStorage
	local v5 = runService
	local v6 = inputService
	local v7 = tweenService
	local v8 = collectionService
	local v9 = guiService
	local v10 = game:GetService('TeleportService')
	local obj = debug
	local currentCamera = gameCamera
	local localPlayer = lplr
	local entity = entitylib
	local getfontbounds = getfontsize
	local getvapeasset = getcustomasset
	local v11 = replicatesignal and (clonefunction and clonefunction(replicatesignal) or replicatesignal) or nil

		local v12 = nil

		local function fn5(arg)
			local tbl3 = {}

			for _, v13 in { Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1) }, nil, nil do
				for i = 1, 18 do
					local hit = workspace:Raycast(arg + Vector3.new(0, 500, 0) + v13 * i, Vector3.new(0, -1000, 0), store.airRay)

					if hit then
						table.insert(tbl3, hit.Position)
					end
				end
			end

			table.sort(tbl3, function(arg2, arg3)
				return (Vector3.new(arg.X, arg2.Y, arg.Z) - arg2).Magnitude < (Vector3.new(arg.X, arg3.Y, arg.Z) - arg3).Magnitude
			end)

			return tbl3[1]
		end

		v12 = vape.Categories.Blatant:CreateModule({
			Name = "AntiVoidFlag",
			Tooltip = 'Keeps you safe when you are pulled back over the void',
			Function = function(arg)
				if arg and v11 then
					local seat
					pcall(function()
						seat = v4.Assets.Effects.snowball_rider.Handle.Seat
					end)
					if not seat then return end
					local flag = false

					local function fn6()
						while true do
							if entity.isAlive then
								local humanoidRootPart = localPlayer.Character:FindFirstChild("HumanoidRootPart")
								local humanoid = localPlayer.Character:FindFirstChildOfClass("Humanoid")

								if humanoidRootPart and humanoid and not isnetworkowner(humanoidRootPart) and not workspace:Raycast(humanoidRootPart.Position, Vector3.new(0, -1000, 0), store.airRay) then
									humanoidRootPart.AssemblyLinearVelocity = Vector3.zero
									flag = true
									humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
									v11(seat.RemoteCreateSeatWeld, humanoid)
								elseif humanoidRootPart and isnetworkowner(humanoidRootPart) and flag or not humanoidRootPart and flag then
									if humanoidRootPart then
										local v13 = fn5(humanoidRootPart.Position)

										if v13 then
											notif("AntiVoidFlag", "Teleported.", 8, "info")
											humanoidRootPart.AssemblyLinearVelocity = Vector3.new(0, 2.5, 0)
											humanoidRootPart.CFrame = CFrame.lookAlong(v13 + Vector3.new(0, 2.5, 0), humanoidRootPart.CFrame.LookVector)
										end
									end

									v11(seat.RemoteDestroySeatWeld)
									flag = false
								end
							elseif flag then
								v11(seat.RemoteDestroySeatWeld)
								flag = false
							end

							task.wait()
							if v12.Enabled then
								continue
							end
							break
						end

						if flag then
							v11(seat.RemoteDestroySeatWeld)
						end
					end

					fn6()
				end
			end,
		})
	end)

