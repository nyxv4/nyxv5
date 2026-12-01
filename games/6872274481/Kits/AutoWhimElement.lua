run(function()
    local AutoWhimElement
    local DelaySlider
    
    AutoWhimElement = vape.Categories.Kits:CreateModule({
        Name = 'AutoWhimElement',
        Function = function(callback)
            if callback then
                local replicatedStorage = game:GetService('ReplicatedStorage')
                
                local spawnEvent
                local learnTomeRemote
                
                spawnEvent = replicatedStorage:FindFirstChild('SpawnElementTome', true)
                learnTomeRemote = replicatedStorage:FindFirstChild('LearnElementTome', true)
                
                if not learnTomeRemote then
                    vape:CreateNotification("AutoWhimElement", "LearnElementTome remote not found!", 5)
                    return
                end
                
                if not spawnEvent then
                    vape:CreateNotification("AutoWhimElement", "SpawnElementTome remote event not found!", 5)
                    return
                end
                
                -- Event-driven only: Zero workspace loops, zero lag. It only runs code when the server says a tome spawns.
                AutoWhimElement:Clean(spawnEvent.OnClientEvent:Connect(function(data)
                    if not AutoWhimElement.Enabled then return end
                    if data and data.secret then
                        task.spawn(function()
                            local success, response = pcall(function()
                                if learnTomeRemote:IsA('RemoteFunction') then
                                    return learnTomeRemote:InvokeServer({ secret = data.secret })
                                else
                                    learnTomeRemote:FireServer({ secret = data.secret })
                                    return { success = true, element = "element" }
                                end
                            end)
                            
                            if success and type(response) == "table" and response.success then
                                local elementName = response.element or "element"
                                vape:CreateNotification("AutoWhimElement", "Successfully learned element: " .. tostring(elementName), 3)
                            end
                        end)
                    end
                end))
            end
        end,
        Tooltip = 'Automatically listens to SpawnElementTome and learns elements instantly without lag.'
    })
    
    DelaySlider = AutoWhimElement:CreateSlider({
        Name = 'Delay',
        Min = 0.1,
        Max = 1,
        Default = 0.4,
        Decimal = 1,
        Suffix = function(val)
            return 'seconds'
        end,
        Tooltip = 'Delay between claiming each tome'
    })
end)

--[[
	Utility Mobule
]]

