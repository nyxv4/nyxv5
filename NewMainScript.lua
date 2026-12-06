local isfile = isfile or function(file)
	local suc, res = pcall(function()
		return readfile(file)
	end)
	return suc and res ~= nil and res ~= ''
end
local delfile = delfile or function(file)
	writefile(file, '')
end

local function downloadFile(path, func)
	if not isfile(path) then
		local suc, res = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv5/'..readfile('newvape/profiles/commit.txt')..'/'..select(1, path:gsub('newvape/', '')), true)
		end)
		if not suc or res == '404: Not Found' then
			error(res)
		end
		if path:find('.lua') then
			res = '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n'..res
		end
		writefile(path, res)
	end
	return (func or readfile)(path)
end

local function wipeFolder(path)
	if not isfolder(path) then return end
	for _, file in listfiles(path) do
		if file:find('loader') then continue end
		if isfile(file) and select(1, readfile(file):find('--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.')) == 1 then
			delfile(file)
		end
	end
end

for _, folder in {'newvape', 'newvape/games', 'newvape/profiles', 'newvape/assets', 'newvape/libraries', 'newvape/guis'} do
	if not isfolder(folder) then
		makefolder(folder)
	end
end

if not shared.VapeDeveloper then
	local suc, subbed = pcall(function()
		return game:HttpGet('https://github.com/nyxv4/nyxv5')
	end)
	local commit
	if suc and type(subbed) == 'string' then
		local pos = subbed:find('currentOid')
		local candidate = pos and subbed:sub(pos + 13, pos + 52) or nil
		if candidate and #candidate == 40 then
			commit = candidate
		end
	end
	-- On fetch failure reuse the last known good commit instead of 'main',
	-- so a transient error doesn't wipe the cache and force re-downloads.
	local stored = (isfile('newvape/profiles/commit.txt') and readfile('newvape/profiles/commit.txt')) or ''
	if not commit then
		commit = stored ~= '' and stored or 'main'
	end
	if stored ~= commit then
		wipeFolder('newvape')
		wipeFolder('newvape/games')
		wipeFolder('newvape/guis')
		wipeFolder('newvape/libraries')
	end
	writefile('newvape/profiles/commit.txt', commit)
end

local Chunk, LoadError = loadstring(downloadFile('newvape/main.lua'), 'main')
if not Chunk then
	error(LoadError or 'Failed to load main', 0)
end
return Chunk()
