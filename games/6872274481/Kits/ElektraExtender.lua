run(function()
    local ElektraExtender
    local ExtensionSlider
    local InstantToggle

    local netManaged = game:GetService("ReplicatedStorage"):WaitForChild("rbxts_include"):WaitForChild("node_modules"):WaitForChild("@rbxts"):WaitForChild("net"):WaitForChild("out"):WaitForChild("_NetManaged")
    local electricDashRemote = netManaged:FindFirstChild("ElectricDash")
    local tweenTeleportRemote = netManaged:FindFirstChild("TweenTeleport")

    local oldInvoke
    local oldFireSignal

    ElektraExtender = vape.Categories.Kits:CreateModule({
        Name = 'ElektraExtender',
        Function = function(callback)
            if callback then
                -- Hook ElectricDash InvokeServer for range extension
                if electricDashRemote then
                    oldInvoke = hookmetamethod(game, "__namecall", function(self, ...)
                        local args = {...}
                        local method = getnamecallmethod()

                        if self == electricDashRemote and (method == "InvokeServer" or method == "invokeServer") and args[1] then
                            local data = args[1]
                            if data.startCFrame and data.destCFrame then
                                local direction = (data.destCFrame.Position - data.startCFrame.Position).Unit
                                local distance = (data.destCFrame.Position - data.startCFrame.Position).Magnitude + ExtensionSlider.Value
                                
                                local newDestPos = data.startCFrame.Position + (direction * distance)
                                data.destCFrame = CFrame.new(newDestPos) * (data.destCFrame - data.destCFrame.Position)
                            end
                        end

                        return oldInvoke(self, ...)
                    end)
                end

                -- Hook firesignal / client event handling to override tween time BEFORE client receives it
                if firesignal then
                    oldFireSignal = hookfunction(firesignal, function(signal, ...)
                        local args = {...}
                        if InstantToggle.Enabled and signal == tweenTeleportRemote.OnClientEvent and typeof(args[1]) == "table" then
                            args[1].time = 0.1 -- Forces instant execution
                        end
                        return oldFireSignal(signal, unpack(args))
                    end)
                end
            else
                if oldInvoke then
                    hookmetamethod(game, "__namecall", oldInvoke)
                    oldInvoke = nil
                end
                if oldFireSignal then
                    hookfunction(firesignal, oldFireSignal)
                    oldFireSignal = nil
                end
            end
        end,
        Tooltip = 'Extends Elektra dash distance and removes teleport delay'
    })

    ExtensionSlider = ElektraExtender:CreateSlider({
        Name = 'Extra Studs',
        Min = 0,
        Max = 13,
        Default = 5,
        Suffix = function(val)
            return val == 1 and 'stud' or 'studs'
        end,
        Tooltip = 'Additional distance added to your ElectricDash (Max 13)'
    })

    InstantToggle = ElektraExtender:CreateToggle({
        Name = 'Instant Teleport',
        Default = true,
        Tooltip = 'Forces TweenTeleport duration from 0.3s to 0.01s'
    })
end)

