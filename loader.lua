shared.ElevateV4Base = 'https://raw.githubusercontent.com/nyxv4/nyxv5/'
shared.ElevateV4Api = 'https://api.github.com/repos/nyxv4/nyxv5/'
shared.ElevateV4Loading = {}

makefolder('ElevateV4')
makefolder('ElevateV4/profiles')

loadstring(game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv5/main/main.lua', true), 'main')()
