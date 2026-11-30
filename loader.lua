shared.ElevateV4Base = 'https://raw.githubusercontent.com/nyxv4/nyxv5/'
shared.ElevateV4Api = 'https://api.github.com/repos/nyxv4/nyxv5/'
shared.ElevateV4Loading = {}

makefolder('ElevateV4')
makefolder('ElevateV4/profiles')

local commitFile = 'ElevateV4/profiles/commit.txt'
local latest = 'main'
pcall(function()
	latest = game:HttpGet('https://api.github.com/repos/nyxv4/nyxv5/commits/main', true):match('"sha"%s*:%s*"(%x+)"') or 'main'
end)

local installed = ''
pcall(function()
	installed = isfile(commitFile) and readfile(commitFile):gsub('%s+', '') or ''
end)

if installed ~= latest then
	for _, folder in {'ElevateV4/games', 'ElevateV4/guis', 'ElevateV4/libraries', 'ElevateV4/assets'} do
		if delfolder then
			pcall(delfolder, folder)
		elseif isfolder and isfolder(folder) then
			for _, f in listfiles(folder) do
				if isfile(f) and not f:find('profiles') then pcall(delfile, f) end
			end
		end
		if makefolder then pcall(makefolder, folder) end
	end
	pcall(writefile, commitFile, latest)
end

loadstring(game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv5/main/main.lua', true), 'main')()
