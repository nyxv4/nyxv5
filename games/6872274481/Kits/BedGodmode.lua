run(function()
	local BedGodmode

	local function fetchBedfromPos(bed, position)
		local ok, cells = pcall(function()
			return bedwars.BlockController:getHandlerRegistry():getHandler(bed.Name):getContainedPositions(bed)
		end)
		for _, cell in (ok and cells) or {} do
			if cell ~= position then return cell end
		end
	end

	local function plant(position, seed)
		pcall(function()
			bedwars.Client:Get('RequestPlaceSpiritGardenerFlower'):CallServer(position, seed)
		end)
	end

	BedGodmode = kits:CreateModule({
		Name = 'BedGodmode',
		Category = 'Ability',
		Tooltip = 'Makes your bed indestructible. Needs the Spirit Gardener kit',
		Function = function(callback)
			if callback then
				task.spawn(function()
					local team = lplr:GetAttribute('Team')
					for _, bed in collectionService:GetTagged('bed') do
						local position = bed:GetAttribute('BlockPosition')
						local own = bed:GetAttribute('TeamId') == team or (team ~= nil and bed:GetAttribute('Team'..team..'NoBreak'))
						if own and typeof(position) == 'Vector3' then
							plant(position * 3, 'tearbloom_seed')
							local extra = fetchBedfromPos(bed, position)
							if extra then
								plant(extra * 3, 'soulvine_seed')
							end
						end
					end
				end)
				BedGodmode:Toggle()
			end
		end
	})
end)

