run(function()
    local Runtime = AetherMatchRuntime
    local Value
    local VerticalValue
    local WallCheck
    local PopBalloons
    local AutoDisable
    local DisableAfter
    local NotifyAbility
    local PingAdapt
    local rebouncedcon
    local RayCheck: RaycastParams = RaycastParams.new()
    RayCheck.RespectCanCollide = true
    local Up, Down, Old = 0, 0
    local DeflateHook
    local FastFly

    if Runtime and Runtime.Movement and aetherPortAddMovementOwner then
        aetherPortAddMovementOwner('FastFly')
    end

    FastFly = vape.Categories.Blatant:CreateModule({
        Name = "FastFly",
        Function = function(Callback: boolean)
            if Callback and FastFly.Enabled then
                pcall(function()
                    replicatedStorage["events-@easy-games/game-core:shared/game-core-networking@getEvents.Events"].useAbility:FireServer("CAT_POUNCE", {direction = Vector3.new(9e9, 9e9, 9e9)})
                end)
            end

            frictionTable.FastFly = Callback or nil
            updateVelocity()
            if Callback then
                if FastFly.Enabled then
                    if PingAdapt.Enabled then
                        local rebounced = false
                        rebouncedcon = replicatedStorage["events-@easy-games/game-core:shared/game-core-networking@getEvents.Events"].abilityUsed.OnClientEvent:Connect(function()
                            rebounced = true
                            rebouncedcon:Disconnect()
                            rebouncedcon = nil
                        end)
                        repeat task.wait() until rebounced
                        task.wait(lplr:GetNetworkPing())
                    end

                    if NotifyAbility.Enabled then
                        task.spawn(function()
                            task.wait(5)
                            notif("FastFly", "Ability Recharged", 3, "info")
                        end)
                    end

                    if AutoDisable.Enabled then
                        task.spawn(function()
                            task.wait(DisableAfter.Value)
                            if not FastFly.Enabled then return end
                            notif("FastFly", 'Hit Auto Disable time, <font color="#f75454">Disabling</font>!', 2, "info")
                            FastFly:Toggle()
                        end)
                    end

                    if entitylib.character.Humanoid.FloorMaterial ~= Enum.Material.Air then
                        entitylib.character.RootPart.CFrame = CFrame.new(entitylib.character.RootPart.CFrame.Position.X, entitylib.character.RootPart.CFrame.Position.Y+5, entitylib.character.RootPart.CFrame.Position.Z) * (entitylib.character.RootPart.CFrame - entitylib.character.RootPart.Position)
                    end
                end

                Up, Down = 0, 0
                if not DeflateHook then
                    Old = bedwars.BalloonController.deflateBalloon
                    DeflateHook = function(...)
                        if FastFly.Enabled then return end
                        return Old(...)
                    end
                    bedwars.BalloonController.deflateBalloon = DeflateHook
                end

                if lplr.Character and (lplr.Character:GetAttribute("InflatedBalloons") or 0) == 0 and getItem("balloon") then
                    bedwars.BalloonController:inflateBalloon()
                end
                FastFly:Clean(vapeEvents.AttributeChanged.Event:Connect(function(AttributeName: string)
                    if AttributeName == "InflatedBalloons" and (lplr.Character:GetAttribute("InflatedBalloons") or 0) == 0 and getItem("balloon") then
                        bedwars.BalloonController:inflateBalloon()
                    end
                end))
                FastFly:Clean(runService.PreSimulation:Connect(function(Delta: number)
                    local movement = Runtime and Runtime.Movement
                    if movement and not movement:CanWrite('FastFly') then return end
                    if entitylib.isAlive and isnetworkowner(entitylib.character.RootPart) then
                        local FlyAllowed: boolean = (lplr.Character:GetAttribute("InflatedBalloons") or 0) > 0 or store.matchState == 2
                        local Mass: number = (-0.02 + (FlyAllowed and 6 or 0) * (tick() % 0.4 < 0.2 and -1 or 1)) + ((Up + Down) * VerticalValue.Value)
                        local Root, MoveDirection = entitylib.character.RootPart, entitylib.character.Humanoid.MoveDirection
                        local CurrentSpeed: number = getSpeed()
                        local Destination: Vector3 = MoveDirection * math.max(Value.Value - CurrentSpeed, 0) * Delta
                        RayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera, AntiFallPart}
                        RayCheck.CollisionGroup = Root.CollisionGroup

                        if WallCheck.Enabled then
                            local WallRay: RaycastResult? = workspace:Raycast(Root.Position, Destination, RayCheck)
                            if WallRay then
                                Destination = (WallRay.Position + WallRay.Normal) - Root.Position
                            end
                        end

                        Root.CFrame += Destination
                        Root.AssemblyLinearVelocity = (MoveDirection * CurrentSpeed) + Vector3.new(0, Mass, 0)
                    end
                end))
                FastFly:Clean(inputService.InputBegan:Connect(function(Input: InputObject)
                    if not inputService:GetFocusedTextBox() then
                        if Input.KeyCode == Enum.KeyCode.Space or Input.KeyCode == Enum.KeyCode.ButtonA then
                            Up = 1
                        elseif Input.KeyCode == Enum.KeyCode.LeftShift or Input.KeyCode == Enum.KeyCode.ButtonL2 then
                            Down = -1
                        end
                    end
                end))
                FastFly:Clean(inputService.InputEnded:Connect(function(Input: InputObject)
                    if Input.KeyCode == Enum.KeyCode.Space or Input.KeyCode == Enum.KeyCode.ButtonA then
                        Up = 0
                    elseif Input.KeyCode == Enum.KeyCode.LeftShift or Input.KeyCode == Enum.KeyCode.ButtonL2 then
                        Down = 0
                    end
                end))
                if inputService.TouchEnabled then
                    pcall(function()
                        local JumpButton: ImageButton = lplr.PlayerGui.TouchGui.TouchControlFrame.JumpButton
                        FastFly:Clean(JumpButton:GetPropertyChangedSignal("ImageRectOffset"):Connect(function()
                            Up = JumpButton.ImageRectOffset.X == 146 and 1 or 0
                        end))
                    end)
                end
            else
                if DeflateHook and bedwars.BalloonController.deflateBalloon == DeflateHook then
                    bedwars.BalloonController.deflateBalloon = Old
                    DeflateHook = nil
                end
                if PopBalloons.Enabled and entitylib.isAlive and (lplr.Character:GetAttribute("InflatedBalloons") or 0) > 0 then
                    for _ = 1, 3 do
                        bedwars.BalloonController:deflateBalloon()
                    end
                end
                if rebouncedcon then
                    rebouncedcon:Disconnect()
                    rebouncedcon = nil
                end
            end
        end,
        ExtraText = function()
            return "Heatseeker"
        end,
        Tooltip = "Makes you fly fast with Yamini"
    })

    Value = FastFly:CreateSlider({
        Name = "Speed",
        Min = 1,
        Max = 150,
        Default = 75,
        Suffix = function(Val: number)
            return Val == 1 and "stud" or "studs"
        end
    })
    VerticalValue = FastFly:CreateSlider({
        Name = "Vertical Speed",
        Min = 1,
        Max = 150,
        Default = 50,
        Suffix = function(Val: number)
            return Val == 1 and "stud" or "studs"
        end
    })
    WallCheck = FastFly:CreateToggle({
        Name = "Wall Check",
        Default = true
    })
    PopBalloons = FastFly:CreateToggle({
        Name = "Pop Balloons",
        Default = true
    })

    AutoDisable = FastFly:CreateToggle({
        Name = "Auto Disable",
        Default = true,
    })

    DisableAfter = FastFly:CreateSlider({
        Name = "Disable After:",
        Min = 0.1,
        Max = 1.2,
        Default = 0.9,
        Decimal = 100,
        Darker = true,
        Suffix = function(Val: number)
            return "seconds"
        end
    })
    NotifyAbility = FastFly:CreateToggle({
        Name = "Notify Ability",
        Default = true
    })
    PingAdapt = FastFly:CreateToggle({
        Name = "Ping Adapt",
        Default = true,
    })
end)

