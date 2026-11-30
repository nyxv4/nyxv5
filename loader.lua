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
		if path:find('%.lua') then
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

local UPDATE_CHECK_INTERVAL = 0
local function unixTime()
	local ok, t = pcall(function()
		return os.time()
	end)
	return ok and t or 0
end

local function latestCommit()
	local cached = isfile('newvape/profiles/latest.txt') and readfile('newvape/profiles/latest.txt') or ''
	local lastCheck = tonumber(isfile('newvape/profiles/lastcheck.txt') and readfile('newvape/profiles/lastcheck.txt') or '') or 0
	local now = unixTime()
	if now > 0 and #cached == 40 and cached:match('^%x+$') and now - lastCheck < UPDATE_CHECK_INTERVAL then
		return cached
	end

	local ok, res = pcall(function()
		return game:HttpGet('https://api.github.com/repos/nyxv4/nyxv5/commits/main', true)
	end)
	local commit = ok and type(res) == 'string' and res:match('"sha"%s*:%s*"(%x+)"')
	if commit and #commit == 40 then
		writefile('newvape/profiles/latest.txt', commit)
		writefile('newvape/profiles/lastcheck.txt', tostring(now))
		return commit
	end

	return 'main'
end

if not shared.VapeDeveloper then
	local commit = latestCommit()
	if commit == 'main' or (isfile('newvape/profiles/commit.txt') and readfile('newvape/profiles/commit.txt') or '') ~= commit then
		wipeFolder('newvape')
		wipeFolder('newvape/games')
		wipeFolder('newvape/guis')
		wipeFolder('newvape/libraries')
		if isfolder('newvape/assets') then
			for _, file in listfiles('newvape/assets') do
				if isfile(file) then delfile(file) end
			end
		end
		if isfile('newvape/init.lua') then delfile('newvape/init.lua') end
		if isfile('newvape/main.lua') then delfile('newvape/main.lua') end
		if isfile('newvape/loader.lua') then delfile('newvape/loader.lua') end
		if isfile('newvape/NewMainScript.lua') then delfile('newvape/NewMainScript.lua') end
	end
	writefile('newvape/profiles/commit.txt', commit)
end

return loadstring(downloadFile('newvape/main.lua'), 'main')()
