local BASE = "https://raw.githubusercontent.com/nyxv4/nyxv5/"
shared.NYXBase = BASE
shared.NYXApi = "https://api.github.com/repos/nyxv4/nyxv5/"
shared.NYXKey = (getgenv and getgenv().script_key) or nil

local commit = "main"
pcall(function()
	local res = game:HttpGet("https://api.github.com/repos/nyxv4/nyxv5/commits/main", true)
	local sha = type(res) == "string" and res:match('"sha"%s*:%s*"([0-9a-f]+)"')
	if sha then commit = sha end
end)
shared.NYXCommit = commit

local function wipePath(path)
	pcall(function()
		if isfolder and isfolder(path) then
			if listfiles then
				for _, file in ipairs(listfiles(path)) do
					pcall(delfile, file)
				end
			end
			if delfolder then delfolder(path) end
		elseif isfile and isfile(path) and delfile then
			delfile(path)
		end
	end)
end

pcall(function()
	if not isfolder("NYX") then makefolder("NYX") end
	if not isfolder("NYX/profiles") then makefolder("NYX/profiles") end
	local previous = ""
	if isfile("NYX/profiles/commit.txt") then
		previous = tostring(readfile("NYX/profiles/commit.txt") or ""):gsub("%s+", "")
	end
	if previous ~= "" and previous ~= commit then
		for _, name in ipairs({"assets", "games", "guis", "libraries", "main", "init.lua", "main.lua", "loader.lua", "NewMainScript.lua"}) do
			wipePath("NYX/" .. name)
		end
	end
	writefile("NYX/profiles/commit.txt", commit)
end)

local ok, src = pcall(function()
	return game:HttpGet(BASE .. "main/main.lua", true)
end)
if not ok or type(src) ~= "string" or src == "" then
	error("[NYX] failed to download main.lua")
end
local chunk, err = loadstring(src, "NYX/main")
if not chunk then
	error("[NYX] main.lua compile: " .. tostring(err))
end
chunk()
