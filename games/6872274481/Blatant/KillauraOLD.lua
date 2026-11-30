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
	local function handlerRateLimit(handler)
		if type(handler.GetRateLimit) == 'function' then
			local ok, value = pcall(handler.GetRateLimit, handler)
			if ok and tonumber(value) then return tonumber(value) end
		end
		return 60 / 0.289
	end
	local furyBalance
	local function furyMultiplier()
		if furyBalance then return furyBalance.FURY_POTION_ATTACK_SPEED_MULTIPLIER or 1 end
		local balance = bedwars.BlackMarketeerBalance
		if balance then
			furyBalance = balance
			return balance.FURY_POTION_ATTACK_SPEED_MULTIPLIER or 1
		end
		return 0.5
	end
	local function watchProjectile() end

		local v12 = nil
		local v13 = nil
		local v14 = nil
		local v15 = nil
		local v16 = nil
		local v19 = nil
		local v20 = nil
		local v21 = nil
		local v22 = nil
		local v23 = nil
		local v24 = nil
		local v25 = nil
		local v26 = nil
		local v27 = nil
		local tbl3 = nil
		local v28 = nil
		local v29 = nil
		local v30 = nil
		local v31 = nil
		local v32 = nil
		local v33 = nil
		local v34 = nil
		local v35 = nil
		local v36 = nil
		local v37 = nil
		local v38 = nil
		local v39 = nil
		local v40 = nil
		local v41 = nil
		local v42 = nil
		local v43 = nil
		local v44 = nil
		local v45 = nil
		local v46 = nil
		local v47 = nil
		local v48 = nil
		local v49 = nil
		local v50 = nil
		local v51 = nil
		local v52 = nil
		local v53 = nil
		local v54 = nil
		local v55 = nil
		local v56 = nil
		local v57 = nil
		local v58 = nil
		local tbl4 = {}
		local tbl5 = {}
		local v59 = Random.new()
		local n = 0
		local n2 = 0
		local n3 = 0
		local v60 = nil
		local playSwordEffect = nil
		local n4 = 0
		local n5 = 0
		local n6 = 0
		local n7 = 0
		local n8 = 0
		local tbl6 = {}
		local tbl7 = {}
		local u4 = 1
		local n9 = 0
		local n10 = nil
		local v61 = nil
		local auraanims = vape.Libraries.auraanims
		local now, tween, c0 = tick()
		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude

		local tbl8 = { FireServer = function()
		end }

		local tbl9 = { FireServer = function()
		end }

		local ProjectileFire = bedwars.Handler:Get("ProjectileFire")
		local flag = nil
		local n11 = 0
		local n12 = 0.28
		local n13 = 0.2
		local n14 = 0.296
		local n15 = 0.285
		local n16 = 0.2915
		local tbl10 = { [0.21] = 0.229, [0.25] = 0.249, [0.35] = 0.345, [0.4] = 0.341, [0.6] = 0.63 }
		local n17 = 0.03
		local n18 = bedwars.CombatConstant.REGION_SWORD_CHARACTER_DISTANCE - 0.1
		local n19 = 0
		local n20 = 0
		local n21 = 1 - furyMultiplier() - 1
		local playSwordEffect2 = getmetatable(bedwars.SwordController).__index.playSwordEffect

		local function viewmodelVisible()
			local controller = bedwars and bedwars.ViewmodelController
			if controller and type(controller.isVisible) == 'function' then
				local ok, visible = pcall(controller.isVisible, controller)
				if ok then return visible == true end
			end
			local camera = currentCamera or workspace.CurrentCamera
			local character = localPlayer.Character
			local head = character and character:FindFirstChild('Head')
			if not camera or not head then return false end
			if localPlayer.CameraMode == Enum.CameraMode.LockFirstPerson then return true end
			return (camera.CFrame.Position - head.Position).Magnitude < 1.5
		end

		task.spawn(function()
			tbl8 = bedwars.Handler:Get("SwordHit")
			tbl9 = bedwars.Handler:Get("SwordSwingMiss")
				n13 = 60 / handlerRateLimit(tbl8)
		end)

		local tbl11 = {}

		v12 = vape.Categories.Blatant:CreateModule({
			Name = "KillauraOLD",
			Function = function(arg)
				if arg then
					local newAura = vape.Modules.Killaura
					if newAura and newAura.Enabled then
						newAura:Toggle()
					end

					local playSwordEffect3 = bedwars.SwordController.playSwordEffect
					v60 = playSwordEffect3

					playSwordEffect = function(arg2, arg3, arg4, arg5)
						if not v12.Enabled then
							return playSwordEffect3(arg2, arg3, arg4, arg5)
						end

						if not v55.Enabled and (tick() - n3 < 0.4 or tick() - now < 0.4) and tick() - n2 < math.max(v23.Value, 0.11) then
							return
						end
						n2 = tick()
						return playSwordEffect3(arg2, arg3, arg4, arg5)
					end

					bedwars.SwordController.playSwordEffect = playSwordEffect

					v12:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(arg2)
						if arg2.fromEntity == localPlayer.Character and arg2.damageType == 0 and arg2.entityInstance then
							local attribute = arg2.entityInstance:GetAttribute("LastDamageTakenTime")

							if type(attribute) == "number" then
								local exitTo = nil
								local v62

								for i = #tbl7, 1, -1 do
									v62 = tbl7[i]
									if v62.target == arg2.entityInstance and attribute >= v62.clock and attribute - v62.clock < 1 then
										exitTo = 1
										break
									end
								end

								if exitTo == 1 then
									local n22 = attribute - v62.clock
									n10 = math.min(n10 and n10 + 0.001 or n22, n22)
									local min = math.min
									local n23 = v61 and v61 + 0.001

									if not n23 then
										local sent = v62.sent
										n23 = tick() - sent
									end

									local sent = v62.sent
									v61 = min(n23, tick() - sent)
									n9 = math.max(n9, v62.sent + v62.gap + math.clamp(n22 - n10, 0, 0.075))

									for i = 1, u4 do
										table.remove(tbl7, 1)
									end
								end
							end
						end

						if arg2.fromEntity == localPlayer.Character and tbl6[1] then
							table.remove(tbl6, 1)
						end
					end))

					if v50.Enabled then
						local knit = bedwars.Knit
						local tbl12 = setmetatable({
							Controllers = setmetatable({
								ViewmodelController = setmetatable({
									isVisible = function()
										return viewmodelVisible() and (v55.Enabled or not store.attacking)
									end,
									playAnimation = function(_, ...)
										if viewmodelVisible() and (v55.Enabled or not store.attacking) and bedwars.ViewmodelController then
											return bedwars.ViewmodelController:playAnimation(...)
										end
									end,
								}, {__index = bedwars.ViewmodelController}),
							}, {__index = knit and knit.Controllers}),
						}, {__index = knit})

						obj.setupvalue(playSwordEffect2, 7, tbl12)
						if bedwars.ScytheController and bedwars.ScytheController.playLocalAnimation then
							obj.setupvalue(bedwars.ScytheController.playLocalAnimation, 3, tbl12)
						end

						task.spawn(function()
							local flag2 = false

							while true do
								if store.attacking and viewmodelVisible() then
									if not c0 then
										c0 = currentCamera.Viewmodel.RightHand.RightWrist.C0
									end

									local flag3 = not flag2

									if v51.Value == "Random" then
										local rad = math.rad
										local random = math.random

										auraanims.Random = {
											{
												CFrame = CFrame.Angles(math.rad(math.random(1, 360)), math.rad(math.random(1, 360)), rad(random(1, 360))),
												Time = 0.12,
											},
										}
									end

									for _, v62 in auraanims[v51.Value], nil, nil do
										local v63 = v7
										local create = v63.Create
										local rightWrist = currentCamera.Viewmodel.RightHand.RightWrist
										local tweenInfo = TweenInfo.new
										flag3 = flag3 and (v53.Enabled and 0.001 or 0.1) or v62.Time / v52.Value
										local tbl13 = { C0 = c0 * v62.CFrame }
										tween = create(v63, rightWrist, tweenInfo(flag3, Enum.EasingStyle.Linear), tbl13)
										tween:Play()
										tween.Completed:Wait()
										local flag4 = not v12.Enabled or not store.attacking
										local flag5 = false
										flag3 = false
										if flag4 then
											break
										end
									end

									flag2 = true
								elseif flag2 then
									tween = v7:Create(currentCamera.Viewmodel.RightHand.RightWrist, TweenInfo.new(v53.Enabled and 0.001 or 0.3, Enum.EasingStyle.Exponential), { C0 = c0 })
									tween:Play()
									flag2 = false
								end

								if not flag2 then
									task.wait()
								end

								if not (not v12.Enabled or not v50.Enabled) then
									continue
								end
								break
							end
						end)
					end

					local tbl12 = {}
					local n22 = 0
					local now2 = tick()
					local n23 = v25.Enabled and v5.Heartbeat:Wait() or 0.0041666666666666666
					if not v12.Enabled then
						return
					end
					local n24 = 0
					local n25 = 0
					local n26 = 1

					local function fn5()
						while true do
							local tbl13 = {}
							n22 += 1

							if tick() - now2 >= 0.25 then
								n23 += ((tick() - now2) / n22 - n23) * 0.1
								local now3 = tick()
								n22 = 0
								now2 = now3
							end

							local flag2 = v33.Enabled and not v6:IsMouseButtonPressed(0)

							if not flag2 and v34.Enabled and isAfk() then
								flag2 = true
							end

							if not flag2 and v39.Enabled and bedwars.AppController:isLayerOpen(bedwars.UILayers.MAIN) then
								flag2 = true
							end

							if not flag2 and v35.Enabled then
								flag2 = not entity.isAlive

								if not flag2 then
									flag2 = (localPlayer.Character:GetAttribute("StunnedUntilTime") or 0) > workspace:GetServerTimeNow()
								end

								flag2 = flag2 or localPlayer.Character:FindFirstChild("elk") ~= nil or bedwars.StatusEffectUtil:isActive(localPlayer.Character, "frozen")
							end

							local hand = nil
							local v62 = nil

							if not flag2 then
								hand = v54.Enabled and store.hand or store.tools.sword

								if not hand or not hand.tool then
									hand = nil
									v62 = nil
								elseif v54.Enabled and (store.hand.toolType ~= "sword" or (bedwars.DaoController and bedwars.DaoController.chargingMaid)) then
									hand = nil
									v62 = nil
								else
									local enabled = v55.Enabled

									if enabled then
										local lastSwing = bedwars.SwordController.lastSwing
										enabled = tick() - lastSwing > 0.2
									end

									if enabled then
										hand = nil
										v62 = nil
									else
										v62 = bedwars.ItemMeta[hand.tool.Name]
									end
								end
							end

							store.attacking = false
							store.KillauraTarget = nil

							if hand then
								local primaryPart = localPlayer.Character and localPlayer.Character.PrimaryPart or entity.character.RootPart

								local v63 = entity.AllPosition({
									Origin = primaryPart.Position,
									Range = v19.Value,
									Wallcheck = v13.Walls.Enabled or nil,
									Part = "RootPart",
									Players = v13.Players.Enabled,
									NPCs = v13.NPCs.Enabled,
									Priority = v13.Priority.Value,
									Limit = v32.Value,
									Sort = sortmethods[v14.Value],
								})

								if #v63 > 0 then
									switchItem(hand.tool, 0)
									local position = primaryPart.Position
									local position2 = store.rootpart and store.rootpart.Position or position
									local n27 = primaryPart.CFrame.LookVector * Vector3.new(1, 0, 1)
									local displayName = v62 and v62.displayName or ""
									local pos = displayName:find(" Chainsaw")
									local attribute = v37.Enabled and localPlayer.Character:GetAttribute("StatusEffect_fury_potion") and n21 or 1
									local attackSpeed = v62 and v62.sword and v62.sword.attackSpeed or 0.3
									local flag3 = attackSpeed == 0.3
									local n28 = (flag3 and n14 or tbl10[attackSpeed] or attackSpeed + n17) * attribute
									local n29 = n28 / (flag3 and n14 or 0.296)
									local n30 = n29 < 1 and n16 * n29 or n15 * n29
									local n31

									if flag3 and v25.Enabled and tbl3.Value ~= "Burst" then
										n31 = math.max(n30, n16 * attribute, n13, v24.Value, n4)
									else
										n31 = n30
									end

									local n32 = (v25.Enabled and 0.29411764705882354 or 0.30303030303030304) * n29
									local n33 = math.max(v25.Enabled and 0.2857142857142857 or 0.29411764705882354, 0.2925) * n29
									local n34 = math.floor(n32 / n23)

									if flag3 and math.ceil(n28 / n23) * n23 > n32 and n34 * n23 >= n33 then
										n28 = math.max(n34 * n23 - n23 * 0.5, n16 * n29)
									end

									local n35 = math.clamp(store.ping.total or 0, 0, 0.2)
									local v64 = getReach(hand.tool)

									for _, v65 in v63, nil, nil do
										local n36 = v65.RootPart.Position - position
										local n37 = n36 * Vector3.new(1, 0, 1)

										if not (n37.Magnitude > 0.001 and math.acos(math.clamp(n27:Dot(n37.Unit), -1, 1)) > math.rad(v30.Value) / 2) then
											local primaryPart2 = v65.Character.PrimaryPart
											local position3 = primaryPart2 and primaryPart2.Position + v65.RootPart.AssemblyLinearVelocity * n35 or v65.RootPart.Position
											local n38 = position3 - position2
											local flag4 = n37.Magnitude <= v21.Value

											if flag4 then
												local value = v22.Value
												flag4 = math.abs(n36.Y) <= value
											end

											primaryPart2 = flag4 and primaryPart2 and n36.Magnitude <= v20.Value and n38.Magnitude <= v64 + 3.7
											table.insert(tbl13, { Entity = v65, Check = primaryPart2 and v41 or v40 })
											targetinfo.Targets[v65] = tick() + 1
											local flag5 = false

											if not store.attacking then
												store.attacking = true
												store.KillauraTarget = v65
												if targetinfo.Focus then
													targetinfo.Focus[v65] = tick() + 1
												end
												local flag6 = not v36.Enabled and now < tick() and not v55.Enabled
												flag5 = false

												if flag6 then
													now = tick() + math.max(v23.Value, 0.11)

													if pos and localPlayer.Character:FindFirstChild("tinker") then
														now = tick() + math.max(v23.Value, 0.35)
														bedwars.AudioManager:playAudio(bedwars.SoundList.DRILL_ATTACK_1)
														if bedwars.MountAnimationController then
															bedwars.MountAnimationController:playAnimationInMount(localPlayer.Character.tinker, bedwars.AnimationType.TINKER_ATTACK, 1.85)
														end
													else
														bedwars.swingEffect(v62, { itemSkin = hand.itemSkin })

														if displayName:find(" Scythe") and bedwars.ScytheController then
															bedwars.ScytheController:playLocalAnimation()
														end
													end

													flag5 = true

													if vape.ThreadFix then
														setthreadidentity(8)
														flag5 = true
													end
												end
											end

											if not primaryPart2 then
												if flag5 then
													tbl9:Fire("SendToServer", { weapon = hand.tool, chargeRatio = 0 })
												end
											else
												local n39 = attackSpeed * attribute - 0.015211999922513961
												local n40 = tbl3.Value == "Burst" and math.max(n4, v24.Value, n20) or math.max(n4, n13, n28, v24.Value, math.max(bedwars.SwordController.lastAttack + n39 - workspace:GetServerTimeNow(), 0))
												local n41 = math.max(n24 + n40, n25 + n31)
												local flag6 = flag3 and v25.Enabled and tbl3.Value ~= "Burst" and localPlayer:GetNetworkPing() >= 0.12 and type(v65.Character:GetAttribute("LastDamageTakenTime")) == "number"
												local flag7 = false

												if flag6 then
													local n42 = math.max(n41, n9)
													local v66 = tbl7[#tbl7]
													local flag8 = v66 and #tbl7 < 3 and v61 and v61 + n23 < n40 and v66.sent == n25
													flag7 = false

													if flag8 then
														n41 = math.max(n42, n25 + n40 + 0.04)
														flag7 = true
													else
														n41 = n42
													end
												end

												local n42 = n41 - tick()

												if flag3 and v25.Enabled and tbl3.Value ~= "Burst" and not flag7 and n23 > 0.016666666666666666 and n42 > 0 and n42 < math.min(n23, 0.075) then
													task.wait(n42)
												end

												if n41 <= tick() then
													local flag8 = not (v65.Humanoid and v65.Humanoid.FloorMaterial == Enum.Material.Air or math.abs(v65.RootPart.AssemblyLinearVelocity.Y) > 0.01) or v59:NextNumber(0, 100) <= v31:GetRandomValue()
													local unit = n38.Magnitude > 0.001 and n38.Unit or Vector3.new(0, -1, 0)
													local n43 = position2 + unit * math.max(n38.Magnitude - math.min(v64 - 0.001, n18), 0)
													bedwars.SwordController.lastAttack = workspace:GetServerTimeNow()
													n3 = tick()
													store.attackReach = n36.Magnitude * 100 // 1 / 100
													store.attackReachUpdate = tick() + 1
													n24 = math.max(n24 + n40, tick() - (flag3 and v25.Enabled and tbl3.Value ~= "Burst" and math.min(n23, n40 - n15 * n29) or 0))
													n25 = tick()

													if tbl3.Value == "Burst" then
														n19 += 1

														if v28.Value <= n19 then
															n19 = 0
															n20 = math.max(v29.Value / 1000, v28.Value * n13 - (v28.Value - 1) * math.max(n4, v24.Value, 0.03))
														else
															n20 = math.max(n4, v24.Value, 0.03)
														end
													end

													if flag8 then
														if flag6 then
															while true do
																local flag9 = tbl7[1]

																if flag9 then
																	local sent = tbl7[1].sent
																	flag9 = tick() - sent > 1 or #tbl7 >= 8
																end

																if flag9 then
																	table.remove(tbl7, 1)
																	continue
																end
																break
															end

															table.insert(tbl7, {
																target = v65.Character,
																sent = n25,
																clock = workspace:GetServerTimeNow(),
																gap = n12 * n29,
															})
														end

														if v26.Enabled then
															table.insert(tbl6, tick() + 0.3 + (store.ping.total or 0))
														end

														tbl8:Fire("SendToServer", {
															weapon = hand.tool,
															chargedAttack = { chargeRatio = 0 },
															entityInstance = v65.Character,
															validate = {
																raycast = {
																	cameraPosition = { value = n43 },
																	cursorDirection = { value = unit },
																},
																targetPosition = { value = position3 },
																selfPosition = { value = n43 },
															},
														})

														if v15.Enabled and not flag and tick() > n11 then
															local v66 = getProjectiles(v56.ListEnabled, v16:Has("Sophia"), v16:Has("Whim"), v16:Has("Nazar"))

															if #v66 > 0 then
																n26 += 1

																if not v66[n26] then
																	n26 = 1
																end

																local value, v67, v68, v69 = unpack(v66[n26])
																local v70 = bedwars.ProjectileMeta[v68]

																if tick() > (tbl11[value.itemType] or 0) and v70 and type(v70.launchVelocity) == "number" then
																	local launchVelocity = v70.launchVelocity
																	local gravitationalAcceleration = v70.gravitationalAcceleration or 196.2
																	local hotbarSlot = store.inventory.hotbarSlot
																	local tool = store.hand.tool
																	local v71 = getHotbar(value.tool)

																	if v71 then
																		switchItem(value.tool, 0.1)

																		if v57.Enabled then
																			hotbarSwitch(v71)
																		end
																	end

																	local position4 = v65.RootPart.Position
																	local position5 = (CFrame.new(position2, position4) * CFrame.new(Vector3.new(-bedwars.BowConstantsTable.RelX, -bedwars.BowConstantsTable.RelY, -bedwars.BowConstantsTable.RelZ))).Position
																	local v72, v73, v74 = prediction.SolveTrajectory(position5, launchVelocity, gravitationalAcceleration, position4, v65.RootPart.AssemblyLinearVelocity, workspace.Gravity, v65.HipHeight, v65.Jumping and 42.6 or nil, nil, v65.Humanoid.FloorMaterial == Enum.Material.Air or math.abs(v65.RootPart.AssemblyLinearVelocity.Y) > 0.01, v65.RootPart.Position, v65.RootPart, nil, true)
																	local v75 = v72 and v74
																	local flag9 = false

																	if v75 then
																		local filterDescendantsInstances = { currentCamera, localPlayer.Character }

																		for _, v76 in entity.List, nil, nil do
																			if v76.Character then
																				table.insert(filterDescendantsInstances, v76.Character)
																			end
																		end

																		raycastParams.FilterDescendantsInstances = filterDescendantsInstances
																		flag9 = prediction.IsTrajectoryClear(position5, v72 - position5, gravitationalAcceleration, v74, raycastParams)
																	end

																	if v72 and flag9 then
																		local lookVector = CFrame.lookAt(position5, v72).LookVector
																		local v76 = v2:GenerateGUID(true)
																		flag = true
																		watchProjectile(v76, position5, lookVector * launchVelocity, gravitationalAcceleration, v65, v70.lifetimeSec)
																		prediction.trackShot(v65.RootPart)
																		tbl11[value.itemType] = tick() + (v69.fireDelaySec or 0.1)
																		local value2 = v58.Value
																		n11 = tick() + value2

																		task.spawn(function()
																			local CallServer = ProjectileFire:Fire("CallServer", value.tool, v67, v68, position5, position2, lookVector * launchVelocity, v76, { drawDurationSeconds = 1, shotId = v2:GenerateGUID(false) }, workspace:GetServerTimeNow() - (store.ping.total or 0) / 10)
																			flag = false

																			if CallServer and typeof(CallServer) == "Instance" and CallServer.Parent then
																				local launchSound = v69.launchSound
																				launchSound = launchSound and launchSound[math.random(1, #launchSound)] or nil

																				if launchSound then
																					bedwars.AudioManager:playAudio(launchSound)
																				end
																			end
																		end)
																	end

																	if tool then
																		switchItem(tool)
																	end

																	task.spawn(function()
																		if v57.Enabled then
																			hotbarSwitch(hotbarSlot)
																		end
																	end)
																end
															end
														end
													else
														tbl9:Fire("SendToServer", { weapon = hand.tool, chargeRatio = 0 })
													end
												end
											end
										end
									end
								end
							end

							if v26.Enabled then
								local flag3 = false

								if #tbl13 == 0 then
									table.clear(tbl6)
									flag3 = false
								end

								while true do
									local flag4 = tbl6[1]

									if flag4 then
										local v63 = tbl6[1]
										flag4 = tick() > v63
									end

									if flag4 then
										table.remove(tbl6, 1)
										flag3 = true
										continue
									end

									break
								end

								if flag3 then
									n7 = (tick() < n8 and n7 or 0) + 1
									n8 = tick() + 5

									if n7 > 1 and tick() > n6 then
										n6 = tick() + 1
										n5 = tick() + 10
										n4 = math.min(n4 + v27.Value / 1000, 0.1)
									end
								elseif n4 > 0 and tick() > n5 then
									n5 = tick() + 10
									n4 = math.max(n4 - v27.Value / 1000, 0)
								end
							end

							if #tbl13 > 0 then
								n = tick() + v38:GetRandomValue() / 1000
							elseif hand and v62 and tick() < n and now < tick() and not v36.Enabled and not v55.Enabled then
								now = tick() + math.max(v23.Value, 0.11)
								bedwars.swingEffect(v62, { itemSkin = hand.itemSkin })
								tbl9:Fire("SendToServer", { weapon = hand.tool, chargeRatio = 0 })
							end

							for k, v63 in tbl5, nil, nil do
								if tbl12[v63] == nil and tbl13[k] then
									v63.Size = Vector3.zero
									v7:Create(v63, TweenInfo.new(v43.Value, Enum.EasingStyle[v42.Value]), { Size = Vector3.new(4, 6, 4) }):Play()
								elseif tbl12[v63] and not tbl13[k] then
									v7:Create(v63, TweenInfo.new(v44.Value, Enum.EasingStyle[v42.Value]), { Size = Vector3.zero }):Play()
								end

								tbl12[v63] = tbl13[k] or nil

								if tbl13[k] then
									v63.Adornee = tbl13[k].Entity.RootPart
									v63.Color3 = Color3.fromHSV(tbl13[k].Check.Hue, tbl13[k].Check.Sat, tbl13[k].Check.Value)
									v63.Transparency = 1 - tbl13[k].Check.Opacity
								end
							end

							for k, v63 in tbl4, nil, nil do
								v63.Position = tbl13[k] and tbl13[k].Entity.RootPart.Position or Vector3.new(9e9, 9e9, 9e9)
								v63.Parent = tbl13[k] and currentCamera or nil
							end

							if v49.Enabled and tbl13[1] then
								local primaryPart = localPlayer.Character and localPlayer.Character.PrimaryPart or entity.character.RootPart
								local n27 = tbl13[1].Entity.RootPart.Position * Vector3.new(1, 0, 1)
								primaryPart.CFrame = CFrame.lookAt(primaryPart.Position, Vector3.new(n27.X, primaryPart.Position.Y + 0.001, n27.Z))
							end

							task.wait()
							if v12.Enabled then
								continue
							end
							break
						end
					end

					fn5()
				else
					store.KillauraTarget = nil
					table.clear(tbl6)
					table.clear(tbl7)
					n9 = 0
					n10 = nil
					v61 = nil

					for _, v62 in tbl5, nil, nil do
						v62.Adornee = nil
						v62.Size = Vector3.zero
					end

					for _, v62 in tbl4, nil, nil do
						v62.Parent = nil
					end

					obj.setupvalue(playSwordEffect2, 7, bedwars.Knit)
					if bedwars.ScytheController and bedwars.ScytheController.playLocalAnimation then
						obj.setupvalue(bedwars.ScytheController.playLocalAnimation, 3, bedwars.Knit)
					end

					if bedwars.SwordController.playSwordEffect == playSwordEffect then
						bedwars.SwordController.playSwordEffect = v60
					end

					v60 = nil
					playSwordEffect = nil
					n3 = 0
					store.attacking = false

					if c0 then
						tween = v7:Create(currentCamera.Viewmodel.RightHand.RightWrist, TweenInfo.new(v53.Enabled and 0.001 or 0.3, Enum.EasingStyle.Exponential), { C0 = c0 })
						tween:Play()
					end
				end
			end,
			Tooltip = 'Older Killaura. Attacks players around you without aiming',
		})

		v13 = v12:CreateTargets({ Players = true, NPCs = true })
		local tbl12 = { "Damage", "Distance" }

		for _, v62 in sortlist, nil, nil do
			if not table.find(tbl12, v62) then
				table.insert(tbl12, v62)
			end
		end

		v19 = v12:CreateSlider({
			Name = "Swing range",
			Min = 1,
			Max = 28,
			Default = 28,
			Suffix = function(arg)
				return arg == 1 and "stud" or "studs"
			end,
		})

		v20 = v12:CreateSlider({
			Name = "Attack range",
			Min = 1,
			Max = 18.1,
			Default = 18.1,
			Suffix = function(arg)
				return arg == 1 and "stud" or "studs"
			end,
		})

		v21 = v12:CreateSlider({
			Name = "Horizontal range",
			Min = 1,
			Max = 28,
			Default = 28,
			Decimal = 10,
			Suffix = function(arg)
				return arg == 1 and "stud" or "studs"
			end,
			Tooltip = 'How far to the side a target can be',
		})

		v22 = v12:CreateSlider({
			Name = "Vertical range",
			Min = 1,
			Max = 28,
			Default = 28,
			Decimal = 10,
			Suffix = function(arg)
				return arg == 1 and "stud" or "studs"
			end,
			Tooltip = 'How far above or below you a target can be',
		})

		v12:CreateButton({
			Name = "Sync to legit ranges",
			Function = function()
				local v62 = getReach((store.hand and store.hand.tool) or (store.tools.sword and store.tools.sword.tool))
				v19:SetValue(v62)
				v20:SetValue(v62)
				v21:SetValue(v62)
				v22:SetValue(v62)
			end,
			Tooltip = 'Limits the range to what the game allows',
		})

		v30 = v12:CreateSlider({ Name = "Max angle", Min = 1, Max = 360, Default = 360 })

		v31 = v12:CreateTwoSlider({
			Name = "Air hit chance",
			Min = 0,
			Max = 100,
			DefaultMin = 100,
			DefaultMax = 100,
			Tooltip = 'Chance to attack a target that is in the air',
		})

		v23 = v12:CreateSlider({
			Name = "Swing time",
			Min = 0.11,
			Max = 2,
			Decimal = 100,
			Default = 0.11,
			Suffix = function(arg)
				return arg == 1 and "second" or "seconds"
			end,
		})

		v24 = v12:CreateSlider({
			Name = "Attack speed",
			Min = 0,
			Max = 1,
			Decimal = 100,
			Default = 0,
			Suffix = function(arg)
				return arg == 1 and "second" or "seconds"
			end,
		})

		v25 = v12:CreateToggle({
			Name = "High hitreg",
			Function = function(arg)
				n14 = arg and 0.2925 or 0.296
				table.clear(tbl7)
				n9 = 0
				n10 = nil
				v61 = nil

				if arg then
					notif("KillauraOLD", "High hitreg uses extra CPU for precise timing at low FPS and can still ghost hits", 12, "warning")
				end
			end,
			Tooltip = 'Times your hits more precisely',
		})

		v37 = v12:CreateToggle({
			Name = "Fury speed",
			Tooltip = 'Attacks faster while a fury potion is active',
		})

		tbl3 = { Value = "Stable" }

		v26 = v12:CreateGroup({
			Name = "Dynamic delay",
			Function = function(visible)

				n4 = 0
				n5 = 0
				n6 = 0
				n7 = 0
				table.clear(tbl6)
			end,
			Tooltip = 'Slows down when hits stop landing, for bad connections',
		})

		v27 = v26:CreateSlider({
			Name = "Delay step",
			Min = 1,
			Max = 100,
			Default = 3,
			Darker = true,
			Suffix = "ms",
			Tooltip = 'How much the delay changes as hits fail or land',
		})

		v32 = v12:CreateSlider({ Name = "Max targets", Min = 1, Max = 5, Default = 5 })
		v14 = v12:CreateDropdown({ Name = "Target Mode", List = tbl12 })

		v15 = v12:CreateGroup({
			Name = "Fast Hits",
			Default = false,
			Tooltip = 'Mixes projectiles in with your hits for more damage',
		})

		v56 = v15:CreateTextList({
			Name = "Projectiles",
			Default = { "arrow", "snowball" },
			Darker = true,
			Tooltip = 'Projectiles to use',
		})

		v16 = v15:CreateMultiDropdown({
			Name = "Also use",
			List = { "Sophia", "Whim", "Nazar" },
			Default = {},
			Darker = true,
			Tooltip = 'Kit weapons to fire as well',
		})

		v57 = v15:CreateToggle({ Name = "Legit Switch", Darker = true })

		v58 = v15:CreateSlider({
			Name = "Fire rate",
			Suffix = "seconds",
			Min = 0,
			Max = 2,
			Decimal = 100,
			Darker = true,
			Default = 0.05,
		})

		v38 = v12:CreateTwoSlider({
			Name = "Continue swing",
			Min = 0,
			Max = 1000,
			DefaultMin = 0,
			DefaultMax = 0,
			Darker = true,
			Tooltip = 'Keeps the swing animation going briefly after you stop targeting',
		})

		v33 = v12:CreateToggle({ Name = "Require mouse down" })

		v34 = v12:CreateToggle({
			Name = "AFK check",
			Tooltip = 'Stops attacking while you are away from your keyboard and mouse',
		})

		v35 = v12:CreateToggle({ Name = "Attackable check" })
		v36 = v12:CreateToggle({ Name = "No Swing" })
		v39 = v12:CreateToggle({ Name = "GUI check" })

		local ShowTargetGroup = v12:CreateGroup({
			Name = "Show target",
			Function = function(visible)

				if visible then
					for i = 1, 10 do
						local boxHandleAdornment = Instance.new("BoxHandleAdornment")
						boxHandleAdornment.Adornee = nil
						boxHandleAdornment.AlwaysOnTop = true
						boxHandleAdornment.Size = Vector3.zero
						boxHandleAdornment.CFrame = CFrame.new(0, -0.5, 0)
						boxHandleAdornment.ZIndex = 0
						boxHandleAdornment.Parent = vape.gui
						tbl5[i] = boxHandleAdornment
					end
				else
					for _, v62 in tbl5, nil, nil do
						v62:Destroy()
					end

					table.clear(tbl5)
				end
			end,
		})

		local tbl13 = { "Bounce" }

		for _, v62 in Enum.EasingStyle:GetEnumItems() do
			if not table.find(tbl13, v62.Name) then
				table.insert(tbl13, v62.Name)
			end
		end

		v42 = ShowTargetGroup:CreateDropdown({ Name = "Box Animation", List = tbl13, Darker = true })

		v43 = ShowTargetGroup:CreateSlider({
			Name = "Start Animation Speed",
			Min = 0,
			Max = 10,
			Default = 0.9,
			Decimal = 30,
			Darker = true,
		})

		v44 = ShowTargetGroup:CreateSlider({
			Name = "End Animation Speed",
			Min = 0,
			Max = 10,
			Default = 1.4,
			Decimal = 30,
			Darker = true,
		})

		v40 = ShowTargetGroup:CreateColorSlider({ Name = "Target Color", Darker = true, DefaultHue = 0.6, DefaultOpacity = 0.5 })
		v41 = ShowTargetGroup:CreateColorSlider({ Name = "Attack Color", Darker = true, DefaultOpacity = 0.5 })

		local TargetParticlesGroup = v12:CreateGroup({
			Name = "Target particles",
			Function = function(visible)

				if visible then
					for i = 1, 10 do
						local part = Instance.new("Part")
						part.Size = Vector3.new(2, 4, 2)
						part.Anchored = true
						part.CanCollide = false
						part.Transparency = 1
						part.CanQuery = false
						part.Parent = v12.Enabled and currentCamera or nil
						local particleEmitter = Instance.new("ParticleEmitter")
						particleEmitter.Brightness = 1.5
						particleEmitter.Size = NumberSequence.new(v48.Value)
						particleEmitter.Shape = Enum.ParticleEmitterShape.Sphere
						particleEmitter.Texture = v45.Value
						particleEmitter.Transparency = NumberSequence.new(0)
						particleEmitter.Lifetime = NumberRange.new(0.4)
						particleEmitter.Speed = NumberRange.new(16)
						particleEmitter.Rate = 128
						particleEmitter.Drag = 16
						particleEmitter.ShapePartial = 1
						local new = ColorSequenceKeypoint.new
						local color = Color3.fromHSV
						local hue = v47.Hue
						local sat = v47.Sat
						local value = v47.Value

						particleEmitter.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromHSV(v46.Hue, v46.Sat, v46.Value)),
							new(1, color(hue, sat, value)),
						})

						particleEmitter.Parent = part
						tbl4[i] = part
					end
				else
					for _, v62 in tbl4, nil, nil do
						v62:Destroy()
					end

					table.clear(tbl4)
				end
			end,
		})

		v45 = TargetParticlesGroup:CreateTextBox({
			Name = "Texture",
			Function = function()
				for _, v62 in tbl4, nil, nil do
					v62.ParticleEmitter.Texture = v45.Value
				end
			end,
			Default = "rbxassetid://14736249347",
			Darker = true,
		})

		v46 = TargetParticlesGroup:CreateColorSlider({
			Name = "Color Begin",
			Function = function(arg, arg2, arg3)
				for _, v62 in tbl4, nil, nil do
					local new = ColorSequenceKeypoint.new
					local color = Color3.fromHSV
					local hue = v47.Hue
					local sat = v47.Sat
					local value = v47.Value
					v62.ParticleEmitter.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHSV(arg, arg2, arg3)), new(1, color(hue, sat, value)) })
				end
			end,
			Darker = true,
		})

		v47 = TargetParticlesGroup:CreateColorSlider({
			Name = "Color End",
			Function = function(arg, arg2, arg3)
				for _, v62 in tbl4, nil, nil do
					local new = ColorSequenceKeypoint.new
					local color = Color3.fromHSV

					v62.ParticleEmitter.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromHSV(v46.Hue, v46.Sat, v46.Value)),
						new(1, color(arg, arg2, arg3)),
					})
				end
			end,
			Darker = true,
		})

		v48 = TargetParticlesGroup:CreateSlider({
			Name = "Size",
			Min = 0,
			Max = 1,
			Decimal = 100,
			Function = function(arg)
				for _, v62 in tbl4, nil, nil do
					v62.ParticleEmitter.Size = NumberSequence.new(arg)
				end
			end,
			Default = 0.2,
			Darker = true,
		})

		v49 = v12:CreateToggle({ Name = "Face target" })

		v50 = v12:CreateGroup({
			Name = "Custom Animation",
			Function = function(visible)

				if v12.Enabled then
					v12:Toggle()
					v12:Toggle()
				end
			end,
		})

		local tbl14 = {}

		for k in auraanims, nil, nil do
			if k ~= "Normal" then
				table.insert(tbl14, k)
			end
		end

		table.sort(tbl14)
		table.insert(tbl14, 1, "Normal")
		v51 = v50:CreateDropdown({ Name = "Animation Mode", List = tbl14, Darker = true })

		v52 = v50:CreateSlider({
			Name = "Animation Speed",
			Min = 0,
			Max = 2,
			Default = 1,
			Decimal = 10,
			Darker = true,
		})

		v53 = v50:CreateToggle({ Name = "No Tween", Darker = true })

		v54 = v12:CreateToggle({
			Name = "Limit to items",
			Function = function(visible)
				if v6.TouchEnabled and v12.Enabled then
					pcall(function()
						localPlayer.PlayerGui.MobileUI["2"].Visible = visible
					end)
				end
			end,
			Tooltip = 'Only works while holding the item it uses',
		})

		v55 = v12:CreateToggle({ Name = "Swing only", Tooltip = "Only attacks while swinging manually" })
	end)
