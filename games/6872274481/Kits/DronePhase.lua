run(function()
    local DronePhase
    local modified = {}

    DronePhase = vape.Categories.Kits:CreateModule({
        Name = 'DronePhase',
        Function = function(callback)
            if callback then
                local lastDroneScan = 0
                DronePhase:Clean(runService.Stepped:Connect(function()
                    local now = os.clock()
                    if now - lastDroneScan < 0.25 then return end
                    lastDroneScan = now
                    local myDrone
                    for _, drone in collectionService:GetTagged('Drone') do
                        if drone:GetAttribute('PlayerUserId') == lplr.UserId then
                            myDrone = drone
                            break
                        end
                    end

                    for part in modified do
                        if not myDrone or not part:IsDescendantOf(myDrone) then
                            modified[part] = nil
                            part.CanCollide = true
                        end
                    end

                    if myDrone then
                        for _, part in myDrone:GetDescendants() do
                            if part:IsA('BasePart') and part.CanCollide then
                                modified[part] = true
                                part.CanCollide = false
                            end
                        end
                    end
                end))
            else
                for part in modified do
                    part.CanCollide = true
                end
                table.clear(modified)
            end
        end,
        Tooltip = 'allows you to phase through walls',
    })
end)

