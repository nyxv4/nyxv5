run(function()
    local Runtime = assert(AetherMatchRuntime, 'Aether BedWars runtime is unavailable')
    local ctx = AetherRuntimeContext
    local Ports = AetherPortContext
    local safe = aetherPortSafe
    local notify = aetherPortNotify
    local rootOfLocal = aetherPortRoot
    local matchRunning = aetherPortMatchRunning
    local equippedKit = aetherPortEquippedKit
    local horizontalUnit = aetherPortHorizontalUnit
    local moduleByName = aetherPortModule
    local register = aetherPortRegister
    local abilityController = aetherPortAbilityController
    local canUseAbility = aetherPortCanUseAbility
    local useAbility = aetherPortUseAbility
    local nearestTarget = aetherPortNearestTarget
    local waitCancelable = aetherPortWait
    local addMovementOwner = aetherPortAddMovementOwner
    local createDecoy = aetherPortCreateDecoy
    local workspaceService = workspace
    addMovementOwner('AutoDodge')


local AutoDodge
local autoDodgeCreated
local AutoDodgeOptions = {}
local autoDodgeGeneration = 0
local autoDodgeDecoy
local autoDodgeLease
local autoDodgeHop
local HOLD, REST, MARGIN, MIN_RISE = 1.7, 0.15, 2.5, 3
local RISE_RATE, FALL_RATE, BASE_RATE, VELOCITY_RATE = 14, 22, 18, 8
local DEAD_BAND, LAND_AT, HOP_LIMIT, SWITCH = 0.6, 0.35, 2.15, 3
local flat = Vector3.new(1, 0, 1)
local smoothed = setmetatable({}, {__mode = 'k'})

local function ease(current, goal, rate, dt)
    return current + (goal - current) * (1 - math.exp(-rate * dt))
end

local function enemyReach(target)
    local hand = target.Player and (store.inventories[target.Player] or {}).hand
    local meta = hand and hand.tool and bedwars.ItemMeta[hand.tool.Name]
    return meta and meta.sword and meta.sword.attackRange or store.swordDistance or 14.4
end

local function ownReach()
    local killaura = vape.Modules.Killaura
    local range = killaura and killaura.Enabled and killaura.Options['Attack range']
    return range and range.Value or getReach(store.tools.sword and store.tools.sword.tool)
end

local function autoDodgeCleanup()
    local hop = autoDodgeHop
    autoDodgeHop = nil
    if hop then
        local root = rootOfLocal()
        if root and not store.rootpart and isnetworkowner(root) then
            local velocity = root.AssemblyLinearVelocity
            root.CFrame = CFrame.new(root.Position.X, hop.Ground, root.Position.Z) * root.CFrame.Rotation
            root.AssemblyLinearVelocity = Vector3.new(velocity.X, 0, velocity.Z)
        end
    end
    if autoDodgeDecoy then autoDodgeDecoy:Destroy(); autoDodgeDecoy = nil end
    if autoDodgeLease then autoDodgeLease:Release(); autoDodgeLease = nil end
end

AutoDodge, autoDodgeCreated = register('Blatant', 'AutoDodge', {
    Tooltip = 'Lifts you out of sword reach during fights while your camera stays steady',
    Function = function(callback)
        autoDodgeGeneration = autoDodgeGeneration + 1
        local generation = autoDodgeGeneration
        if not callback then autoDodgeCleanup(); return end
        AutoDodge:Clean(autoDodgeCleanup)
        local target, scanAt, groundSince, settle, lostAt = nil, 0, nil, 0, nil
        AutoDodge:Clean(runService.PreSimulation:Connect(function(dt)
            if generation ~= autoDodgeGeneration then return end
            dt = math.clamp(dt or 1 / 60, 0, 0.1)
            local now = os.clock()
            local root, _, humanoid = rootOfLocal()
            local params = store.blockRaycast
            local movement = Runtime.Movement
            if not root or not humanoid or not params or not entitylib.isAlive or not matchRunning() or store.rootpart or not isnetworkowner(root) or (autoDodgeLease and not autoDodgeLease:Renew(1.5)) then
                autoDodgeCleanup()
                groundSince = nil
                return
            end

            local pos = root.Position
            if now >= scanAt then
                scanAt = now + 0.05
                local found = nearestTarget(AutoDodgeOptions.Range.Value, AutoDodgeOptions.Targets)
                local current = target and target.RootPart and target.RootPart.Parent and target.Health ~= 0 and target or nil
                if found and current and found ~= current then
                    local keep = ((current.RootPart.Position - pos) * flat).Magnitude
                    local other = ((found.RootPart.Position - pos) * flat).Magnitude
                    if other + SWITCH > keep and keep <= AutoDodgeOptions.Range.Value then found = current end
                end
                target = found
            end

            local hop = autoDodgeHop
            local hip = entitylib.character.HipHeight
            local velocity = root.AssemblyLinearVelocity

            if hop then
                local below = workspace:Raycast(pos, Vector3.new(0, -(pos.Y - hop.Ground + hip + 8), 0), params)
                if below then hop.Ground = below.Position.Y + hip end
                hop.Base = ease(hop.Base, hop.Ground, BASE_RATE, dt)
            elseif humanoid.FloorMaterial ~= Enum.Material.Air then
                groundSince = groundSince or now
            elseif now > settle then
                groundSince = nil
            end

            local ground = hop and hop.Ground or pos.Y
            local rise = 0
            if target and target.RootPart and target.RootPart.Parent then
                local part = target.RootPart
                local filtered = smoothed[target] or part.AssemblyLinearVelocity
                filtered = filtered:Lerp(part.AssemblyLinearVelocity, 1 - math.exp(-VELOCITY_RATE * dt))
                smoothed[target] = filtered
                local tpos = part.Position + filtered * math.clamp(lplr:GetNetworkPing(), 0, 0.2)
                local reach = math.clamp(enemyReach(target) + MARGIN, 6, math.max(ownReach() - 1, 6))
                local distance = ((tpos - pos) * flat).Magnitude
                rise = tpos.Y + math.sqrt(math.max(reach * reach - distance * distance, 0)) - ground
                local ceiling = rise >= MIN_RISE and workspace:Raycast(Vector3.new(pos.X, ground, pos.Z), Vector3.new(0, rise + 4, 0), params)
                if ceiling then rise = math.min(rise, ceiling.Position.Y - 4 - ground) end
            end
            if rise < MIN_RISE then rise = 0 end

            if hop then
                lostAt = rise > 0 and now or lostAt
                if rise <= 0 or now - hop.Since >= HOLD then hop.Landing = true end
                local goal = hop.Landing and 0 or rise
                if hop.Landing or math.abs(goal - hop.Goal) > DEAD_BAND then hop.Goal = goal end
                hop.Height = ease(hop.Height, hop.Goal, hop.Landing and FALL_RATE or RISE_RATE, dt)
                if (hop.Landing and hop.Height <= LAND_AT) or now - hop.Since >= HOP_LIMIT then
                    autoDodgeHop = nil
                    root.CFrame = CFrame.new(pos.X, hop.Ground, pos.Z) * root.CFrame.Rotation
                    root.AssemblyLinearVelocity = Vector3.new(velocity.X, 0, velocity.Z)
                    groundSince, settle = now, now + 0.3
                    if autoDodgeDecoy and autoDodgeDecoy.Root then
                        autoDodgeDecoy.Root.CFrame = root.CFrame
                    end
                else
                    root.CFrame = CFrame.new(pos.X, hop.Base + hop.Height, pos.Z) * root.CFrame.Rotation
                    root.AssemblyLinearVelocity = Vector3.new(velocity.X, 0, velocity.Z)
                    if autoDodgeDecoy and autoDodgeDecoy.Root then
                        autoDodgeDecoy.Root.CFrame = CFrame.new(pos.X, hop.Base, pos.Z) * root.CFrame.Rotation
                    end
                end
            elseif rise > 0 and groundSince and now - groundSince >= REST then
                if not autoDodgeLease and movement then
                    autoDodgeLease = movement:Acquire('AutoDodge', movement.Priorities.Emergency, 1.5, nil, true)
                    if not autoDodgeLease then return end
                end
                autoDodgeDecoy = autoDodgeDecoy or createDecoy(true)
                autoDodgeHop = {Ground = pos.Y, Base = pos.Y, Since = now, Height = 0, Goal = rise}
                lostAt = now
                root.AssemblyLinearVelocity = Vector3.new(velocity.X, 0, velocity.Z)
            elseif (autoDodgeDecoy or autoDodgeLease) and rise <= 0 and now - (lostAt or 0) > 0.5 then
                autoDodgeCleanup()
            end
        end))
    end
})
if autoDodgeCreated then
    AutoDodgeOptions.Targets = AutoDodge:CreateTargets({
        Players = true,
        Tooltip = 'Who triggers a dodge, and who is picked when several are close'
    })
    AutoDodgeOptions.Range = AutoDodge:CreateSlider({Name = 'Range', Min = 1, Max = 20, Default = 20, Suffix = ' studs'})
end


end)

