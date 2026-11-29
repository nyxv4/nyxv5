local BASE = "https://raw.githubusercontent.com/nyxv4/nyxv5/"
shared.NYXBase = BASE
shared.NYXKey = (getgenv and getgenv().script_key) or nil

local commit = "main"
pcall(function()
	local res = game:HttpGet("https://api.github.com/repos/nyxv4/nyxv5/commits/main", true)
	local sha = type(res) == "string" and res:match('"sha"%s*:%s*"([0-9a-f]+)"')
	if sha then commit = sha end
end)
shared.NYXCommit = commit

pcall(function()
	if not isfolder("NYX") then makefolder("NYX") end
	if not isfolder("NYX/profiles") then makefolder("NYX/profiles") end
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
