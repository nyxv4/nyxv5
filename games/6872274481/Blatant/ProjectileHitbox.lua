run(function()
	local LocalPlayer = lplr
	local Entity = entitylib
	local ProjectileHitbox
	local Expand
	local Objects, Shots = setmetatable({}, {__mode = "k"}), 0
	
	ProjectileHitbox = vape.Categories.Blatant:CreateModule({
	    Name = "ProjectileHitbox",
	    Function = function(Callback: boolean)
	        if Callback then
	            local Launched = bedwars.SyncEvents.ProjectileLaunched:connect(function(Event)
	                if Event.shooter ~= LocalPlayer.Character then
	                    return
	                end
	
	                for _, v: any in Entity.List do
	                    if v.Targetable and v.Player and not Objects[v] then
	                        local Hitbox: Part = Instance.new("Part")
	                        Hitbox.Size = Vector3.new(3, 6, 3) + Vector3.one * Expand.Value
	                        Hitbox.Position = v.RootPart.Position
	                        Hitbox.CanCollide = false
	                        Hitbox.Massless = true
	                        Hitbox.Transparency = 1
	                        Hitbox.Parent = v.Character
	                        local Weld: Motor6D = Instance.new("Motor6D")
	                        Weld.Part0 = Hitbox
	                        Weld.Part1 = v.RootPart
	                        Weld.Parent = Hitbox
	                        Objects[v] = Hitbox
	                    end
	                end
	
	                Shots += 1
	                local Current: number = Shots
	                task.delay(bedwars.ProjectileMeta[Event.projectileType] and bedwars.ProjectileMeta[Event.projectileType].lifetimeSec or 3, function()
	                    if Shots == Current then
	                        for _, v: Part in Objects do
	                            v:Destroy()
	                        end
	                        table.clear(Objects)
	                    end
	                end)
	            end)
	            ProjectileHitbox:Clean(function()
	                Launched:Destroy()
	            end)
	        else
	            for _, v: Part in Objects do
	                v:Destroy()
	            end
	            table.clear(Objects)
	        end
	    end,
	    Tooltip = "Expands the hitbox your projectiles check against, only while one of ur projectiles is in the air"
	})
	
	Expand = ProjectileHitbox:CreateSlider({
	    Name = "Expand amount",
	    Min = 0,
	    Max = 20,
	    Decimal = 10,
	    Function = function(Val: number)
	        for _, v: Part in Objects do
	            v.Size = Vector3.new(3, 6, 3) + Vector3.one * Val
	        end
	    end,
	    Default = 8,
	    Suffix = function(Val: number)
	        return Val == 1 and "stud" or "studs"
	    end
	})
	ProjectileHitbox:CreateButton({
	    Name = "Sync to legit hitbox",
	    Function = function()
	        Expand:SetValue(0)
	    end
	})
end)

