run(function()
	local function buildTextureLibrary()
local band, bor, bxor, lshift, rshift = bit32.band, bit32.bor, bit32.bxor, bit32.lshift, bit32.rshift
local httpService = game:GetService('HttpService')

local mc = {Root = 'ElevateV4/assets/minecraft/vanilla/', Build = '4'}
local MANIFEST = 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'
local SIGNATURE = '\137PNG\r\n\26\n'

local resumeAt = 0
local function pause()
	if os.clock() > resumeAt then
		task.wait()
		resumeAt = os.clock() + 0.02
	end
end

local crcTable = {}
for i = 0, 255 do
	local c = i
	for _ = 1, 8 do
		c = band(c, 1) == 1 and bxor(0xEDB88320, rshift(c, 1)) or rshift(c, 1)
	end
	crcTable[i] = c
end

local function crc32(text)
	local c = 0xFFFFFFFF
	for i = 1, #text do
		c = bxor(crcTable[band(bxor(c, text:byte(i)), 255)], rshift(c, 8))
	end
	return bxor(c, 0xFFFFFFFF)
end

local function fetch(url)
	if request then
		local ok, res = pcall(request, {Url = url, Method = 'GET'})
		if ok and type(res) == 'table' and type(res.Body) == 'string' and (res.StatusCode == 200 or res.Success == true) then
			return res.Body
		end
	end
	return game:HttpGet(url, true)
end

local function findEnd(data, from)
	local eocd
	while true do
		local found = string.find(data, 'PK\5\6', from, true)
		if not found then break end
		eocd, from = found, found + 1
	end
	if not eocd then error('the Minecraft file is not a zip', 0) end
	return string.unpack('<I2I4I4', data, eocd + 10)
end

local function zipIndex(data, entries, offset)
	if not entries then
		local _
		entries, _, offset = findEnd(data, math.max(1, #data - 65557))
	end
	local index, p = {}, offset + 1
	for _ = 1, entries do
		local sig, _, _, _, method, _, _, _, csize, _, nlen, xlen, clen, _, _, _, loff = string.unpack('<I4I2I2I2I2I2I2I4I4I4I2I2I2I2I2I4I4', data, p)
		if sig ~= 0x02014b50 then break end
		local name = data:sub(p + 46, p + 45 + nlen)
		if name:sub(1, 26) == 'assets/minecraft/textures/' then
			index[name:sub(27)] = {Method = method, Size = csize, Offset = loff}
		end
		p += 46 + nlen + xlen + clen
	end
	return index
end

local function fetchRange(url, from, to)
	local ok, res = pcall(request, {Url = url, Method = 'GET', Headers = {Range = 'bytes='..from..'-'..to}})
	if ok and type(res) == 'table' and res.StatusCode == 206 and type(res.Body) == 'string' and #res.Body == to - from + 1 then
		return res.Body
	end
end

local WANTED_PREFIXES = {'gui/sprites/hud/', 'gui/sprites/container/slot', 'gui/icons.', 'gui/widgets.', 'gui/container/inventory.',
	'font/ascii.', 'items/potion_overlay', 'item/potion_overlay', 'items/empty_armor_slot_'}

local function wantedPath(path, specs)
	if specs[path] then return true end
	for _, prefix in WANTED_PREFIXES do
		if path:sub(1, #prefix) == prefix then return true end
	end
	return false
end

local function openRanged(client, specs)
	if not request then return end
	local url, size = client.url, client.size
	local tailFrom = math.max(0, size - 65557)
	local tail = fetchRange(url, tailFrom, size - 1)
	if not tail then return end
	local entries, cdSize, cdOffset = findEnd(tail, 1)
	local central
	if cdOffset >= tailFrom and cdOffset + cdSize <= size then
		central = tail:sub(cdOffset - tailFrom + 1, cdOffset - tailFrom + cdSize)
	else
		central = fetchRange(url, cdOffset, cdOffset + cdSize - 1)
	end
	if not central or #central ~= cdSize then return end
	local index = zipIndex(central, entries, 0)
	local list = {}
	for path, entry in index do
		if wantedPath(path, specs) then
			entry.Path = path
			table.insert(list, entry)
		end
	end
	table.sort(list, function(a, b) return a.Offset < b.Offset end)
	local ranges = {}
	for _, entry in list do
		local from = entry.Offset
		local to = math.min(size - 1, from + 30 + 26 + #entry.Path + 1024 + entry.Size)
		local last = ranges[#ranges]
		if last and from - last[2] < 65536 then
			last[2] = math.max(last[2], to)
		else
			table.insert(ranges, {from, to})
		end
	end
	local left, failed = #ranges, false
	for _, range in ranges do
		task.spawn(function()
			local body = fetchRange(url, range[1], range[2])
			if body then range[3] = body else failed = true end
			left -= 1
		end)
	end
	local started = os.clock()
	while left > 0 and os.clock() - started < 60 do task.wait() end
	if left > 0 or failed then return end
	local function read(p, n)
		local at = p - 1
		for _, range in ranges do
			if at >= range[1] and at + n - 1 <= range[2] then
				return range[3]:sub(at - range[1] + 1, at - range[1] + n)
			end
		end
		error('missing range', 0)
	end
	return index, read
end

local function newImage(w, h)
	return {W = w, H = h, P = table.create(w * h * 4, 0)}
end

local function decodePng(text, codec)
	if text:sub(1, 8) ~= SIGNATURE then error('not a png', 0) end
	local p, w, h, depth, ctype, compression, filterMethod, interlace = 9
	local idat, plte, trns = {}, nil, nil
	while p + 8 <= #text do
		local len = string.unpack('>I4', text, p)
		local kind = text:sub(p + 4, p + 7)
		local body = text:sub(p + 8, p + 7 + len)
		if kind == 'IHDR' then
			w, h, depth, ctype, compression, filterMethod, interlace = string.unpack('>I4I4BBBBB', body)
		elseif kind == 'PLTE' then
			plte = body
		elseif kind == 'tRNS' then
			trns = body
		elseif kind == 'IDAT' then
			table.insert(idat, body)
		elseif kind == 'IEND' then
			break
		end
		p += 12 + len
	end
	local channels = ({[0] = 1, [2] = 3, [3] = 1, [4] = 2, [6] = 4})[ctype]
	if not channels or compression ~= 0 or filterMethod ~= 0 or interlace ~= 0 or depth > 8 or (depth < 8 and ctype ~= 0 and ctype ~= 3) then error('unsupported png', 0) end
	local raw = codec.InflateRaw(table.concat(idat):sub(3))
	local bits = channels * depth
	local bpp = math.max(1, bits // 8)
	local stride = (w * bits + 7) // 8
	local prev, rows = table.create(stride, 0), {}
	local pos = 1
	for y = 1, h do
		local filter = raw:byte(pos)
		local cur = {raw:byte(pos + 1, pos + stride)}
		pos += stride + 1
		for i = 1, stride do
			local a = i > bpp and cur[i - bpp] or 0
			local b = prev[i]
			local c = i > bpp and prev[i - bpp] or 0
			local x = cur[i]
			if filter == 1 then
				x += a
			elseif filter == 2 then
				x += b
			elseif filter == 3 then
				x += (a + b) // 2
			elseif filter == 4 then
				local pa, pb, pc = math.abs(b - c), math.abs(a - c), math.abs(a + b - 2 * c)
				x += (pa <= pb and pa <= pc) and a or (pb <= pc and b or c)
			end
			cur[i] = x % 256
		end
		rows[y] = cur
		prev = cur
		pause()
	end
	local keyGray, keyR, keyG, keyB
	if trns and ctype == 0 and #trns >= 2 then
		keyGray = string.unpack('>I2', trns)
	elseif trns and ctype == 2 and #trns >= 6 then
		keyR, keyG, keyB = string.unpack('>I2I2I2', trns)
	end
	local img = newImage(w, h)
	local P = img.P
	for y = 1, h do
		local row = rows[y]
		for x = 0, w - 1 do
			local r, g, b, a
			if depth < 8 then
				local bit = x * depth
				local byte = row[bit // 8 + 1]
				local v = band(rshift(byte, 8 - depth - bit % 8), lshift(1, depth) - 1)
				if ctype == 3 then
					r, g, b = plte:byte(v * 3 + 1, v * 3 + 3)
					a = trns and trns:byte(v + 1) or 255
				else
					a = v == keyGray and 0 or 255
					v = v * 255 // (lshift(1, depth) - 1)
					r, g, b = v, v, v
				end
			else
				local i = x * channels + 1
				if ctype == 6 then
					r, g, b, a = row[i], row[i + 1], row[i + 2], row[i + 3]
				elseif ctype == 2 then
					r, g, b = row[i], row[i + 1], row[i + 2]
					a = (r == keyR and g == keyG and b == keyB) and 0 or 255
				elseif ctype == 4 then
					r, g, b, a = row[i], row[i], row[i], row[i + 1]
				elseif ctype == 0 then
					r, g, b, a = row[i], row[i], row[i], row[i] == keyGray and 0 or 255
				else
					local v = row[i]
					r, g, b = plte:byte(v * 3 + 1, v * 3 + 3)
					a = trns and trns:byte(v + 1) or 255
				end
			end
			local o = ((y - 1) * w + x) * 4
			P[o + 1], P[o + 2], P[o + 3], P[o + 4] = r or 0, g or 0, b or 0, a or 255
		end
	end
	return img
end

local function encodePng(img, codec)
	local w, h, P = img.W, img.H, img.P
	local rows = table.create(h)
	for y = 0, h - 1 do
		local t = table.create(w * 4 + 1)
		t[1] = 0
		local base = y * w * 4
		for i = 1, w * 4 do t[i + 1] = P[base + i] end
		rows[y + 1] = string.char(table.unpack(t))
	end
	local function chunk(kind, body)
		return string.pack('>I4', #body)..kind..body..string.pack('>I4', crc32(kind..body))
	end
	return SIGNATURE..chunk('IHDR', string.pack('>I4I4BBBBB', w, h, 8, 6, 0, 0, 0))..chunk('IDAT', codec.Zlib(table.concat(rows)))..chunk('IEND', '')
end

local function crop(img, x0, y0, w, h)
	local out = newImage(w, h)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local s, d = ((y0 + y) * img.W + x0 + x) * 4, (y * w + x) * 4
			for k = 1, 4 do out.P[d + k] = img.P[s + k] or 0 end
		end
	end
	return out
end

local function scale(img, k)
	local w, h = img.W * k, img.H * k
	local out = newImage(w, h)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local s, d = ((y // k) * img.W + x // k) * 4, (y * w + x) * 4
			for c = 1, 4 do out.P[d + c] = img.P[s + c] end
		end
	end
	return out
end

local function over(dst, src, ox, oy, tint)
	for y = 0, src.H - 1 do
		for x = 0, src.W - 1 do
			local dx, dy = ox + x, oy + y
			if dx >= 0 and dy >= 0 and dx < dst.W and dy < dst.H then
				local s, d = (y * src.W + x) * 4, (dy * dst.W + dx) * 4
				local a = src.P[s + 4] / 255
				if a > 0 then
					for c = 1, 3 do
						local v = src.P[s + c] * (tint and tint[c] or 255) / 255
						dst.P[d + c] = math.floor(v * a + dst.P[d + c] * (1 - a) + 0.5)
					end
					dst.P[d + 4] = math.floor(src.P[s + 4] + dst.P[d + 4] * (1 - a) + 0.5)
				end
			end
		end
	end
	return dst
end

local function emerald(img)
	local out = newImage(img.W, img.H)
	for i = 0, img.W * img.H - 1 do
		local o = i * 4
		local r, g, b, a = img.P[o + 1], img.P[o + 2], img.P[o + 3], img.P[o + 4]
		local h, s, v = Color3.fromRGB(r, g, b):ToHSV()
		if a > 0 and h >= 0.38 and h <= 0.62 and s > 0.15 then
			local c = Color3.fromHSV(0.37, math.min(1, s * 1.1), v)
			r, g, b = math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)
		end
		out.P[o + 1], out.P[o + 2], out.P[o + 3], out.P[o + 4] = r, g, b, a
	end
	return out
end

local function shade(img, f)
	local out = newImage(img.W, img.H)
	for i = 1, #img.P, 4 do
		out.P[i], out.P[i + 1], out.P[i + 2], out.P[i + 3] = math.floor(img.P[i] * f), math.floor(img.P[i + 1] * f), math.floor(img.P[i + 2] * f), img.P[i + 3]
	end
	return out
end

local function iso(top, side, size)
	local left, right = shade(side, 0.8), shade(side, 0.62)
	local hw = size * 29 / 64
	local q = hw / 2
	local s = hw * 1.155
	local ox, oy = size / 2, (size - (2 * q + s)) / 2
	local T, L, R, C = {ox, oy}, {ox - hw, oy + q}, {ox + hw, oy + q}, {ox, oy + 2 * q}
	local faces = {
		{T, {R[1] - T[1], R[2] - T[2]}, {L[1] - T[1], L[2] - T[2]}, top},
		{L, {C[1] - L[1], C[2] - L[2]}, {0, s}, left},
		{C, {R[1] - C[1], R[2] - C[2]}, {0, s}, right},
	}
	local out = newImage(size, size)
	for _, f in faces do
		local O, A, B, tex = f[1], f[2], f[3], f[4]
		local det = A[1] * B[2] - A[2] * B[1]
		for y = 0, size - 1 do
			for x = 0, size - 1 do
				local px, py = x + 0.5 - O[1], y + 0.5 - O[2]
				local u = (px * B[2] - py * B[1]) / det
				local v = (A[1] * py - A[2] * px) / det
				if u >= 0 and u < 1 and v >= 0 and v < 1 then
					local s0 = (math.floor(v * tex.H) * tex.W + math.floor(u * tex.W)) * 4
					if tex.P[s0 + 4] > 0 then
						local d = (y * size + x) * 4
						for c = 1, 4 do out.P[d + c] = tex.P[s0 + c] end
					end
				end
			end
		end
		pause()
	end
	return out
end

local WOOL = {white = 'white', black = 'black', blue = 'blue', brown = 'brown', cyan = 'cyan', gray = 'gray', green = 'lime',
	orange = 'orange', pink = 'pink', purple = 'purple', red = 'red', yellow = 'yellow'}
local CLAY = {black = 'black', blue = 'blue', dark_brown = 'brown', dark_green = 'green', gray = 'gray', green = 'lime',
	light_brown = false, light_green = 'lime', orange = 'orange', pink = 'pink', purple = 'purple', red = 'red', tan = false,
	white = 'white', yellow = 'yellow'}

local ITEMS = {
	wood_sword = {'items/wood_sword', 'item/wooden_sword'}, stone_sword = {'items/stone_sword', 'item/stone_sword'},
	iron_sword = {'items/iron_sword', 'item/iron_sword'}, diamond_sword = {'items/diamond_sword', 'item/diamond_sword'},
	emerald_sword = {'items/diamond_sword', 'item/diamond_sword', 'emerald'},
	wood_pickaxe = {'items/wood_pickaxe', 'item/wooden_pickaxe'}, stone_pickaxe = {'items/stone_pickaxe', 'item/stone_pickaxe'},
	iron_pickaxe = {'items/iron_pickaxe', 'item/iron_pickaxe'}, diamond_pickaxe = {'items/diamond_pickaxe', 'item/diamond_pickaxe'},
	wood_axe = {'items/wood_axe', 'item/wooden_axe'}, stone_axe = {'items/stone_axe', 'item/stone_axe'},
	iron_axe = {'items/iron_axe', 'item/iron_axe'}, diamond_axe = {'items/diamond_axe', 'item/diamond_axe'},
	shears = {'items/shears', 'item/shears'}, iron = {'items/iron_ingot', 'item/iron_ingot'}, diamond = {'items/diamond', 'item/diamond'},
	emerald = {'items/emerald', 'item/emerald'}, gold = {'items/gold_ingot', 'item/gold_ingot'},
	leather_helmet = {'items/leather_helmet', 'item/leather_helmet', 'leather'}, leather_chestplate = {'items/leather_chestplate', 'item/leather_chestplate', 'leather'},
	leather_boots = {'items/leather_boots', 'item/leather_boots', 'leather'},
	iron_helmet = {'items/iron_helmet', 'item/iron_helmet'}, iron_chestplate = {'items/iron_chestplate', 'item/iron_chestplate'}, iron_boots = {'items/iron_boots', 'item/iron_boots'},
	diamond_helmet = {'items/diamond_helmet', 'item/diamond_helmet'}, diamond_chestplate = {'items/diamond_chestplate', 'item/diamond_chestplate'},
	diamond_boots = {'items/diamond_boots', 'item/diamond_boots'},
	emerald_helmet = {'items/diamond_helmet', 'item/diamond_helmet', 'emerald'}, emerald_chestplate = {'items/diamond_chestplate', 'item/diamond_chestplate', 'emerald'},
	emerald_boots = {'items/diamond_boots', 'item/diamond_boots', 'emerald'},
	wood_bow = {'items/bow_standby', 'item/bow'}, wood_crossbow = {'items/bow_standby', 'item/crossbow_standby'}, arrow = {'items/arrow', 'item/arrow'},
	telepearl = {'items/ender_pearl', 'item/ender_pearl'}, fireball = {'items/fireball', 'item/fire_charge'}, apple = {'items/apple', 'item/apple'},
	golden_apple = {'items/apple_golden', 'item/golden_apple'}, snowball = {'items/snowball', 'item/snowball'},
	speed_potion = {'items/potion_bottle_drinkable', 'item/potion', 'potion'},
}

local BLOCKS = {
	wood_plank_oak = {'blocks/planks_oak', 'block/oak_planks'}, wood_plank_birch = {'blocks/planks_birch', 'block/birch_planks'},
	wood_plank_spruce = {'blocks/planks_spruce', 'block/spruce_planks'}, wood_plank_maple = {'blocks/planks_big_oak', 'block/dark_oak_planks'},
	wood_plank_hickory = {'blocks/planks_jungle', 'block/jungle_planks'}, stone_brick = {'blocks/stonebrick', 'block/stone_bricks'},
	stone = {'blocks/stone', 'block/stone'}, obsidian = {'blocks/obsidian', 'block/obsidian'}, ceramic = {'blocks/end_stone', 'block/end_stone'},
	sandstone = {'blocks/sandstone_normal', 'block/sandstone', 'blocks/sandstone_top', 'block/sandstone_top'},
	slime_block = {'blocks/slime', 'block/slime_block'}, tnt = {'blocks/tnt_side', 'block/tnt_side', 'blocks/tnt_top', 'block/tnt_top'},
	glass = {'blocks/glass', 'block/glass', Icon = true},
}
for team, colour in WOOL do
	BLOCKS['wool_'..team] = {'blocks/wool_colored_'..colour, 'block/'..colour..'_wool'}
end
for team, colour in CLAY do
	BLOCKS['clay_'..team] = colour and {'blocks/hardened_clay_stained_'..(colour == 'gray' and 'gray' or colour), 'block/'..colour..'_terracotta'}
		or {'blocks/hardened_clay', 'block/terracotta'}
end
mc.Items, mc.Blocks = ITEMS, BLOCKS


-- Built-in zlib codec used when the GUI does not provide ConfigCode.
local Codec = {}
do
	local lbase = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
	local lext = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0}
	local dbase = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
	local dext = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13}
	local order = {16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}

	local function build(lengths, count)
		local counts, symbols, offs = {}, {}, {}
		for i = 0, 15 do counts[i] = 0 end
		for i = 0, count - 1 do counts[lengths[i]] += 1 end
		offs[1] = 0
		for i = 1, 14 do offs[i + 1] = offs[i] + counts[i] end
		for i = 0, count - 1 do
			local l = lengths[i]
			if l ~= 0 then
				symbols[offs[l]] = i
				offs[l] += 1
			end
		end
		return {counts = counts, symbols = symbols}
	end

	local fixedLit, fixedDist
	local function fixed()
		if fixedLit then return fixedLit, fixedDist end
		local l = {}
		for i = 0, 143 do l[i] = 8 end
		for i = 144, 255 do l[i] = 9 end
		for i = 256, 279 do l[i] = 7 end
		for i = 280, 287 do l[i] = 8 end
		fixedLit = build(l, 288)
		local d = {}
		for i = 0, 29 do d[i] = 5 end
		fixedDist = build(d, 30)
		return fixedLit, fixedDist
	end

	function Codec.InflateRaw(data)
		local pos, bitbuf, bitcnt = 1, 0, 0
		local out, n = {}, 0

		local function bits(need)
			while bitcnt < need do
				local b = data:byte(pos)
				if not b then error('inflate: out of data', 0) end
				pos += 1
				bitbuf = bor(bitbuf, lshift(b, bitcnt))
				bitcnt += 8
			end
			local v = band(bitbuf, lshift(1, need) - 1)
			bitbuf = rshift(bitbuf, need)
			bitcnt -= need
			return v
		end

		local function decode(h)
			local code, first, index = 0, 0, 0
			for len = 1, 15 do
				code = bor(code, bits(1))
				local c = h.counts[len]
				if code - c < first then return h.symbols[index + (code - first)] end
				index += c
				first += c
				first = lshift(first, 1)
				code = lshift(code, 1)
			end
			error('inflate: bad code', 0)
		end

		local last
		repeat
			last = bits(1)
			local kind = bits(2)
			if kind == 0 then
				bitbuf, bitcnt = 0, 0
				local len = data:byte(pos) + data:byte(pos + 1) * 256
				pos += 4
				for i = 0, len - 1 do
					n += 1
					out[n] = data:byte(pos + i)
				end
				pos += len
			elseif kind == 1 or kind == 2 then
				local lit, dist
				if kind == 1 then
					lit, dist = fixed()
				else
					local nlen, ndist, ncode = bits(5) + 257, bits(5) + 1, bits(4) + 4
					local lens = {}
					for i = 0, 18 do lens[i] = 0 end
					for i = 1, ncode do lens[order[i]] = bits(3) end
					local lencode = build(lens, 19)
					local all, idx = {}, 0
					while idx < nlen + ndist do
						local sym = decode(lencode)
						if sym < 16 then
							all[idx] = sym
							idx += 1
						else
							local prev, rep = 0, 0
							if sym == 16 then
								prev = all[idx - 1]
								rep = 3 + bits(2)
							elseif sym == 17 then
								rep = 3 + bits(3)
							else
								rep = 11 + bits(7)
							end
							for _ = 1, rep do
								all[idx] = prev
								idx += 1
							end
						end
					end
					local ll, dl = {}, {}
					for i = 0, nlen - 1 do ll[i] = all[i] end
					for i = 0, ndist - 1 do dl[i] = all[nlen + i] end
					lit, dist = build(ll, nlen), build(dl, ndist)
				end
				while true do
					local sym = decode(lit)
					if sym < 256 then
						n += 1
						out[n] = sym
					elseif sym == 256 then
						break
					else
						sym -= 257
						local len = lbase[sym + 1] + bits(lext[sym + 1])
						local ds = decode(dist)
						local d = dbase[ds + 1] + bits(dext[ds + 1])
						for _ = 1, len do
							n += 1
							out[n] = out[n - d]
						end
					end
				end
			else
				error('inflate: bad block', 0)
			end
		until last == 1

		local parts = {}
		for i = 1, n, 4096 do
			parts[#parts + 1] = string.char(table.unpack(out, i, math.min(i + 4095, n)))
		end
		return table.concat(parts)
	end

	-- Stored (uncompressed) zlib stream, valid for any PNG decoder.
	function Codec.Zlib(data)
		local a, b = 1, 0
		for i = 1, #data do
			a = (a + data:byte(i)) % 65521
			b = (b + a) % 65521
		end
		local parts = {'\120\1'}
		local size = #data
		local i = 1
		repeat
			local len = math.min(65535, size - i + 1)
			local final = (i + len > size) and 1 or 0
			parts[#parts + 1] = string.pack('<BI2I2', final, len, bxor(len, 0xFFFF))..data:sub(i, i + len - 1)
			i += len
		until i > size
		parts[#parts + 1] = string.pack('>I4', b * 65536 + a)
		return table.concat(parts)
	end
end
mc.Codec = Codec

local function folderFor(id)
	return mc.Root..id:gsub('[^%w%.%-]', '_')..'/'
end

function mc.Image(path, codec)
	codec = codec or Codec
	if not isfile(path) then return end
	local ok, img = pcall(decodePng, readfile(path), codec)
	return ok and img or nil
end

function mc.Cached(choice)
	local id = '1.8.9'
	if choice == 'Latest' then
		id = isfile(mc.Root..'latest.txt') and readfile(mc.Root..'latest.txt') or nil
	end
	local dir = id and folderFor(id)
	if dir and isfile(dir..'ready.txt') and readfile(dir..'ready.txt') == mc.Build then return dir, id end
end

function mc.Prepare(choice, codec, status)
	codec = codec or Codec
	resumeAt = os.clock() + 0.02
	local manifest
	local ok, body = pcall(fetch, MANIFEST)
	if ok then ok, manifest = pcall(httpService.JSONDecode, httpService, body) end
	local id = '1.8.9'
	if choice == 'Latest' then
		if not (ok and type(manifest) == 'table') then
			local dir, cached = mc.Cached(choice)
			if dir then return dir, cached end
			error('could not reach Mojang', 0)
		end
		id = manifest.latest.release
	end
	local dir = folderFor(id)
	if isfile(dir..'ready.txt') and readfile(dir..'ready.txt') == mc.Build then
		if choice == 'Latest' then writefile(mc.Root..'latest.txt', id) end
		return dir, id
	end
	if not (ok and type(manifest) == 'table') then error('could not reach Mojang', 0) end
	local entry
	for _, v in manifest.versions do
		if v.id == id then entry = v break end
	end
	if not entry then error('Minecraft '..id..' was not found', 0) end
	local version = httpService:JSONDecode(fetch(entry.url))
	local client = version.downloads.client
	local specs = {}
	for _, list in {ITEMS, BLOCKS} do
		for _, spec in list do
			for i = 1, 4 do
				if type(spec[i]) == 'string' then
					specs[spec[i]..'.png'] = true
					specs[spec[i]..'_overlay.png'] = true
				end
			end
		end
	end
	if status then status('Downloading Minecraft '..id..' textures') end
	local okRanged, index, read = pcall(openRanged, client, specs)
	if not (okRanged and index) then
		if status then status('Downloading Minecraft '..id..' ('..math.floor(client.size / 1048576 + 0.5)..' MB)') end
		local jar = fetch(client.url)
		if #jar ~= client.size then error('the download from Mojang was incomplete', 0) end
		index = zipIndex(jar)
		read = function(p, n) return jar:sub(p, p + n - 1) end
	end
	if status then status('Building textures') end
	local modern = id ~= '1.8.9'
	local cache = {}
	local function load(old, new)
		local path = (modern and new or old)..'.png'
		if cache[path] == nil then
			local entry2 = index[path]
			cache[path] = false
			if entry2 then
				local p = entry2.Offset + 1
				local okRead, raw = pcall(function()
					local nlen, xlen = string.unpack('<I2I2', read(p + 26, 4))
					return read(p + 30 + nlen + xlen, entry2.Size)
				end)
				if okRead and raw then
					local okDecode, img = pcall(function()
						return decodePng(entry2.Method == 0 and raw or codec.InflateRaw(raw), codec)
					end)
					cache[path] = okDecode and img or false
				end
			end
			pause()
		end
		return cache[path] or nil
	end
	for _, folder in {'ElevateV4', 'ElevateV4/assets', 'ElevateV4/assets/minecraft', mc.Root:sub(1, -2), dir:sub(1, -2)} do
		if not isfolder(folder) then makefolder(folder) end
	end
	local function save(name, img)
		if img then
			writefile(dir..name..'.png', encodePng(img, codec))
			pause()
		end
	end

	for item, spec in ITEMS do
		pcall(function()
			local img = load(spec[1], spec[2])
			if not img then return end
			if spec[3] == 'emerald' then
				img = emerald(img)
			elseif spec[3] == 'leather' then
				local base = over(newImage(img.W, img.H), img, 0, 0, {160, 101, 64})
				local overlay = load(spec[1]..'_overlay', spec[2]..'_overlay')
				img = overlay and over(base, overlay, 0, 0) or base
			elseif spec[3] == 'potion' then
				local overlay = load('items/potion_overlay', 'item/potion_overlay')
				local base = newImage(img.W, img.H)
				if overlay then over(base, overlay, 0, 0, {124, 175, 198}) end
				img = over(base, img, 0, 0)
			end
			save('icon_'..item, img)
		end)
	end
	for item, spec in BLOCKS do
		pcall(function()
			local side = load(spec[1], spec[2])
			if not side then return end
			local top = spec[3] and load(spec[3], spec[4]) or side
			save('icon_'..item, iso(top, side, 64))
			if not spec.Icon then
				save('face_'..item..'_side', scale(side, 8))
				save('face_'..item..'_top', top ~= side and scale(top, 8) or nil)
			end
		end)
	end
	pcall(function()
		local full, half, empty
		if modern then
			full, half, empty = load(nil, 'gui/sprites/hud/heart/full'), load(nil, 'gui/sprites/hud/heart/half'), load(nil, 'gui/sprites/hud/heart/container')
		else
			local icons = load('gui/icons')
			full, half, empty = crop(icons, 52, 0, 9, 9), crop(icons, 61, 0, 9, 9), crop(icons, 16, 0, 9, 9)
		end
		save('heart_empty', empty)
		save('heart_full', over(crop(empty, 0, 0, 9, 9), full, 0, 0))
		save('heart_half', over(crop(empty, 0, 0, 9, 9), half, 0, 0))
	end)
	pcall(function()
		local food, foodEmpty, xp
		if modern then
			food, foodEmpty, xp = load(nil, 'gui/sprites/hud/food_full'), load(nil, 'gui/sprites/hud/food_empty'), load(nil, 'gui/sprites/hud/experience_bar_background')
		else
			local icons = load('gui/icons')
			food, foodEmpty, xp = crop(icons, 52, 27, 9, 9), crop(icons, 16, 27, 9, 9), crop(icons, 0, 64, 182, 5)
		end
		save('food_full', over(crop(foodEmpty, 0, 0, 9, 9), food, 0, 0))
		save('xp_bar', xp)
	end)
	pcall(function()
		local bar, selection
		if modern then
			bar, selection = load(nil, 'gui/sprites/hud/hotbar'), load(nil, 'gui/sprites/hud/hotbar_selection')
		else
			local widgets = load('gui/widgets')
			bar, selection = crop(widgets, 0, 0, 182, 22), crop(widgets, 0, 22, 24, 24)
		end
		save('hotbar_bar', bar)
		save('hotbar_selection', over(newImage(24, 24), selection, 0, 0))
		local slot = over(newImage(24, 24), crop(bar, 0, 0, 22, 22), 1, 1)
		save('hotbar_slot', slot)
		save('hotbar_selected', over(over(newImage(24, 24), slot, 0, 0), selection, 0, 0))
	end)
	pcall(function()
		local slot = modern and load(nil, 'gui/sprites/container/slot')
		if not slot then slot = crop(load('gui/container/inventory', 'gui/container/inventory'), 7, 83, 18, 18) end
		save('inventory_slot', slot)
	end)

	pcall(function()
		local font = load('font/ascii', 'font/ascii')
		if not font then return end
		save('font_ascii', font)
		local widths = {}
		local cell = font.W // 16
		for c = 0, 255 do
			local cx, cy = (c % 16) * cell, (c // 16) * cell
			local right = -1
			for x = cell - 1, 0, -1 do
				for y = 0, cell - 1 do
					if font.P[((cy + y) * font.W + cx + x) * 4 + 4] > 0 then right = x break end
				end
				if right >= 0 then break end
			end
			widths[c + 1] = c == 32 and 4 or right >= 0 and math.floor((right + 2) * 8 / cell + 0.5) or 0
		end
		writefile(dir..'font_widths.txt', table.concat(widths, ','))
	end)
	pcall(function()
		local full, half, empty, hcFull, hcHalf, hcEmpty
		if modern then
			full, half, empty = load(nil, 'gui/sprites/hud/armor_full'), load(nil, 'gui/sprites/hud/armor_half'), load(nil, 'gui/sprites/hud/armor_empty')
			hcFull, hcHalf, hcEmpty = load(nil, 'gui/sprites/hud/heart/hardcore_full'), load(nil, 'gui/sprites/hud/heart/hardcore_half'), load(nil, 'gui/sprites/hud/heart/container_hardcore')
		else
			local icons = load('gui/icons')
			full, half, empty = crop(icons, 34, 9, 9, 9), crop(icons, 25, 9, 9, 9), crop(icons, 16, 9, 9, 9)
			hcFull, hcHalf, hcEmpty = crop(icons, 52, 45, 9, 9), crop(icons, 61, 45, 9, 9), crop(icons, 16, 45, 9, 9)
		end
		save('armor_full', full)
		save('armor_half', half)
		save('armor_empty', empty)
		hcEmpty = hcEmpty or load(nil, 'gui/sprites/hud/heart/container')
		if hcEmpty then
			save('heart_hc_empty', hcEmpty)
			if hcFull then save('heart_hc_full', over(crop(hcEmpty, 0, 0, 9, 9), hcFull, 0, 0)) end
			if hcHalf then save('heart_hc_half', over(crop(hcEmpty, 0, 0, 9, 9), hcHalf, 0, 0)) end
		end
	end)
	pcall(function()
		local window = load('gui/container/inventory', 'gui/container/inventory')
		if window then save('inventory_window', crop(window, 0, 0, 176, 166)) end
		for _, piece in {'helmet', 'chestplate', 'leggings', 'boots'} do
			save('slot_'..piece, load('items/empty_armor_slot_'..piece, 'gui/sprites/container/slot/'..piece))
		end
	end)

	writefile(dir..'ready.txt', mc.Build)
	if choice == 'Latest' then writefile(mc.Root..'latest.txt', id) end
	return dir, id
end

return mc
	end

	local MinecraftTextures
	local Parts
	local Version
	local library, folder, codec
	local assets, hasFile, ourIds = {}, {}, {}
	local startQueued = false
	local generation = 0
	local live = {}
	local iconById, itemImages, blockIds = {}, {}, {}
	local tracked = setmetatable({}, {__mode = 'k'})
	local blockOriginals = setmetatable({}, {__mode = 'k'})
	local fontWidths = {}
	local images, templates = {}, {}
	local hud, window
	local held = {}
	local PIXELATED = Enum.ResamplerMode.Pixelated
	local BEST_ARMOUR = 0.84
	local REST = CFrame.new(2.06787109, -2.44186401, -2.2487793, 0.996111155, 0.0777028203, 0.0415330827, 0.053871274, -0.164125353, -0.984967709, -0.0697181225, 0.983374715, -0.167672992)
	local ARMOUR_SLOTS = {'helmet', 'chestplate', 'leggings', 'boots'}
	local HANDHELD = {sword = true, pickaxe = true, axe = true, bow = true, crossbow = true, shears = true}

	local function has(part)
		return MinecraftTextures.Enabled and Parts:Has(part)
	end

	local function set(obj, prop, value)
		if obj[prop] ~= value then obj[prop] = value end
	end

	local function record(obj, props)
		local rec = tracked[obj]
		if not rec then
			rec = {Props = {}, Conns = {}}
			tracked[obj] = rec
		end
		for _, prop in props do
			if rec.Props[prop] == nil then rec.Props[prop] = obj[prop] end
		end
		return rec
	end

	local function exists(name)
		local known = hasFile[name]
		if known == nil then
			known = not hasFile[0] and folder ~= nil and isfile(folder..name..'.png')
			hasFile[name] = known
		end
		return known
	end

	local function register(path, name)
		if assetfunction and library and writefile then
			local ok, result = pcall(function()
				local staged = 'ElevateV4/assets/registered/mc-'..(folder:match('([^/]+)/$') or 'v')..'-b'..tostring(library.Build)..'-'..name..'.png'
				if not isfile(staged) then
					if not isfolder('ElevateV4/assets/registered') then makefolder('ElevateV4/assets/registered') end
					writefile(staged, readfile(path))
				end
				return assetfunction(staged)
			end)
			if ok and type(result) == 'string' and result ~= '' then return result end
		end
		local ok, result = pcall(getcustomasset, path)
		return ok and type(result) == 'string' and result ~= '' and result or nil
	end

	local function asset(name)
		local id = assets[name]
		if id == nil then
			id = exists(name) and register(folder..name..'.png', name) or false
			assets[name] = id
			if id then ourIds[id] = true end
		end
		return id or nil
	end

	local function isOurs(image)
		return ourIds[image] == true
	end

	local function useCell(obj, name)
		local id = asset(name)
		if not id then return end
		set(obj, 'Image', id)
		set(obj, 'ImageRectOffset', Vector2.zero)
		set(obj, 'ImageRectSize', Vector2.zero)
		set(obj, 'ResampleMode', PIXELATED)
	end

	local function showItem(label, itemType)
		if itemType and exists('icon_'..itemType) then
			useCell(label, 'icon_'..itemType)
			set(label, 'Visible', true)
		else
			local meta = itemType and bedwars.ItemMeta[itemType]
			set(label, 'Image', meta and meta.image or '')
			set(label, 'ImageRectOffset', Vector2.zero)
			set(label, 'ImageRectSize', Vector2.zero)
			set(label, 'ResampleMode', Enum.ResamplerMode.Default)
			set(label, 'Visible', itemType ~= nil)
		end
	end

	local function buildMaps()
		if not hasFile[0] and listfiles then
			pcall(function()
				for _, file in listfiles(folder) do
					local stem = file:gsub('\\', '/'):match('([^/]+)%.png$')
					if stem then hasFile[stem] = true end
				end
				hasFile[0] = true
			end)
		end
		table.clear(iconById)
		table.clear(itemImages)
		table.clear(blockIds)
		for id, meta in bedwars.ItemMeta or {} do
			if type(meta) == 'table' then
				local image = meta.image
				if type(image) == 'string' and image ~= '' then
					itemImages[image] = true
					if not iconById[image] and exists('icon_'..id) then iconById[image] = 'icon_'..id end
				end
				local mesh = type(meta.block) == 'table' and meta.block.greedyMesh
				if exists('face_'..id..'_side') and type(mesh) == 'table' and type(mesh.textures) == 'table' then
					local ids = {}
					for _, texture in mesh.textures do ids[texture] = true end
					blockIds[id] = ids
				end
			end
		end
		table.clear(fontWidths)
		local ok, text = pcall(readfile, folder..'font_widths.txt')
		if ok and type(text) == 'string' then
			local i = 0
			for value in text:gmatch('[^,]+') do
				fontWidths[i] = tonumber(value)
				i += 1
			end
		end
	end

	local function paintIcon(obj)
		local rec = record(obj, {'ImageRectOffset', 'ImageRectSize', 'ResampleMode'})
		local name = iconById[obj.Image]
		if name then
			rec.Image = obj.Image
			useCell(obj, name)
		elseif rec.Image and not isOurs(obj.Image) then
			rec.Image = nil
			for prop, value in rec.Props do set(obj, prop, value) end
		end
	end

	local function watchIcon(obj)
		local rec = tracked[obj]
		if not (rec and rec.Watching) then
			rec = record(obj, {'ImageRectOffset', 'ImageRectSize', 'ResampleMode'})
			rec.Watching = true
			table.insert(rec.Conns, obj:GetPropertyChangedSignal('Image'):Connect(function()
				if has('Item icons') then paintIcon(obj) end
			end))
		end
		paintIcon(obj)
	end

	local function hide(obj)
		record(obj, {'Visible'})
		set(obj, 'Visible', false)
	end

	local function image(parent, name, x, y, w, h, z)
		local label = Instance.new('ImageLabel')
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(x, y)
		label.Size = UDim2.fromOffset(w, h)
		label.ZIndex = z or 1
		label.ResampleMode = PIXELATED
		label.Parent = parent
		return label
	end

	local function textWidth(text)
		local width = 0
		for i = 1, #text do width += fontWidths[text:byte(i)] or 6 end
		return math.max(0, width - 1)
	end

	local function drawText(holder, text, x, y, colour, shadow, u, z)
		holder:ClearAllChildren()
		local id = asset('font_ascii')
		if not id or text == '' then return end
		local function glyph(c, gx, gy, tint, depth)
			local label = Instance.new('ImageLabel')
			label.BackgroundTransparency = 1
			label.Image = id
			label.ImageRectOffset = Vector2.new(c % 16 * 8, c // 16 * 8)
			label.ImageRectSize = Vector2.new(8, 8)
			label.ResampleMode = PIXELATED
			label.ImageColor3 = tint
			label.Size = UDim2.fromOffset(8 * u, 8 * u)
			label.Position = UDim2.fromOffset(gx * u, gy * u)
			label.ZIndex = depth
			label.Parent = holder
		end
		local cx = x
		for i = 1, #text do
			local c = text:byte(i)
			if c ~= 32 then
				if shadow then glyph(c, cx + 1, y + 1, Color3.new(colour.R / 4, colour.G / 4, colour.B / 4), z) end
				glyph(c, cx, y, colour, z + 1)
			end
			cx += fontWidths[c] or 6
		end
	end

	local function holder(parent, z)
		local frame = Instance.new('Frame')
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		frame.ZIndex = z
		frame.Parent = parent
		return frame
	end

	local function drawCount(frame, amount, x, y, u, z)
		local text = amount and amount > 1 and tostring(amount) or ''
		if frame:GetAttribute('Text') == text then return end
		frame:SetAttribute('Text', text)
		drawText(frame, text, x + 17 - textWidth(text), y + 9, Color3.new(1, 1, 1), true, u, z)
	end

	local function ownBedGone()
		local beds = collectionService:GetTagged('bed')
		if #beds == 0 then return false end
		local team = lplr:GetAttribute('Team')
		if team == nil then return false end
		for _, bed in beds do
			if bed:GetAttribute('Team'..tostring(team)..'NoBreak') then return false end
		end
		return true
	end

	local function armourPoints()
		local inv = store.inventory
		local armour = inv and inv.inventory and inv.inventory.armor
		local total = 0
		for _, piece in armour or {} do
			local meta = type(piece) == 'table' and bedwars.ItemMeta[piece.itemType]
			local reduce = meta and meta.armor and tonumber(meta.armor.damageReductionMultiplier)
			if reduce then total += reduce end
		end
		if total <= 0 then return 0 end
		return math.clamp(math.floor(total / BEST_ARMOUR * 20 + 0.5), 1, 20)
	end

	local function drawHearts()
		if not hud or not hud.Hearts then return end
		local hardcore = hud.Hardcore and exists('heart_hc_full')
		local prefix = hardcore and 'heart_hc_' or 'heart_'
		local shown, u = hud.Shown, hud.Unit
		local lift = os.clock() < hud.RegenUntil and hud.Counter % 25 or -1
		for i, icon in hud.Hearts do
			useCell(icon, prefix..(shown >= i * 2 and 'full' or shown == i * 2 - 1 and 'half' or 'empty'))
			set(icon, 'Position', UDim2.fromOffset((i - 1) * 8 * u, (lift == i - 1 and -1 or 1) * u))
		end
	end

	local function animateHearts()
		if not hud or hud.Anim then return end
		local acc = 0
		hud.Anim = runService.RenderStepped:Connect(function(dt)
			if not hud then return end
			acc += dt
			while acc >= 0.05 do
				acc -= 0.05
				hud.Counter += 1
				if hud.Shown < hud.Target and hud.Counter % 2 == 0 then hud.Shown += 1 end
			end
			drawHearts()
			if hud.Shown >= hud.Target and os.clock() >= hud.RegenUntil then
				hud.Anim:Disconnect()
				hud.Anim = nil
				drawHearts()
			end
		end)
	end

	local function updateHearts()
		if not hud or not hud.Hearts then return end
		local character = lplr.Character
		local health = character and tonumber(character:GetAttribute('Health')) or 0
		local max = character and tonumber(character:GetAttribute('MaxHealth')) or 100
		if max <= 0 then max = 100 end
		local target = health > 0 and math.clamp(math.ceil(health / max * 20 - 1e-6), 1, 20) or 0
		hud.Hardcore = ownBedGone()
		if hud.Target == nil or target <= hud.Shown then
			hud.Shown = target
		elseif target > hud.Target and hud.Target > 0 then
			hud.RegenUntil = os.clock() + 1.5
		else
			hud.Shown = target
		end
		hud.Target = target
		drawHearts()
		if hud.Shown < target or os.clock() < hud.RegenUntil then animateHearts() end
	end

	local function updateArmour()
		if not hud or not hud.Armour then return end
		local points = armourPoints()
		for i, icon in hud.Armour do
			useCell(icon, points >= i * 2 and 'armor_full' or points == i * 2 - 1 and 'armor_half' or 'armor_empty')
			set(icon, 'Visible', points > 0)
		end
	end

	local function updateHotbar()
		if not hud or not hud.Cells then return end
		local inv = store.inventory
		local bar = inv and inv.hotbar or {}
		local u = hud.Unit
		local slot = inv and tonumber(inv.hotbarSlot) or 0
		set(hud.Selection, 'Position', UDim2.fromOffset((20 * slot - 1) * u, 17 * u))
		for i, cell in hud.Cells do
			local item = bar[i] and bar[i].item
			showItem(cell.Icon, item and item.itemType)
			drawCount(cell.Count, item and tonumber(item.amount), 3 + 20 * (i - 1), 21, u, 4)
		end
	end

	local function dropHud()
		if not hud then return end
		if hud.Anim then hud.Anim:Disconnect() end
		for _, conn in hud.Conns do conn:Disconnect() end
		hud.Gui:Destroy()
		hud = nil
	end

	local function unit()
		return math.max(2, math.floor(gameCamera.ViewportSize.Y / 360))
	end

	local function buildHud()
		dropHud()
		local showBar, showHealth = has('Hotbar'), has('Hearts and food')
		if not (showBar or showHealth) then return end
		local gui = Instance.new('ScreenGui')
		gui.Name = 'AetherMinecraftHud'
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 5
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		local u = unit()
		local root = Instance.new('Frame')
		root.Name = 'Root'
		root.BackgroundTransparency = 1
		root.AnchorPoint = Vector2.new(0.5, 1)
		root.Position = UDim2.new(0.5, 0, 1, 0)
		root.Size = UDim2.fromOffset(182 * u, 40 * u)
		root.Parent = gui
		hud = {Gui = gui, Unit = u, Conns = {}, Shown = 0, Counter = 0, RegenUntil = 0}
		if showHealth then
			hud.Hearts, hud.Armour = {}, {}
			for i = 1, 10 do
				hud.Hearts[i] = image(root, 'Heart'..i, (i - 1) * 8 * u, u, 9 * u, 9 * u)
				hud.Armour[i] = image(root, 'Armour'..i, (i - 1) * 8 * u, -9 * u, 9 * u, 9 * u)
				useCell(image(root, 'Food'..i, (182 - 9 - (i - 1) * 8) * u, u, 9 * u, 9 * u), 'food_full')
			end
			useCell(image(root, 'Experience', 0, 11 * u, 182 * u, 5 * u), 'xp_bar')
			updateHearts()
			updateArmour()
		end
		if showBar then
			useCell(image(root, 'Hotbar', 0, 18 * u, 182 * u, 22 * u), 'hotbar_bar')
			hud.Selection = image(root, 'Selection', -u, 17 * u, 24 * u, 24 * u, 3)
			useCell(hud.Selection, 'hotbar_selection')
			hud.Cells = {}
			for i = 1, 9 do
				local x, y = (3 + 20 * (i - 1)) * u, 21 * u
				local icon = image(root, 'Item'..i, x, y, 16 * u, 16 * u, 2)
				local button = Instance.new('TextButton')
				button.Name = 'Slot'..i
				button.BackgroundTransparency = 1
				button.Text = ''
				button.Position = UDim2.fromOffset(x - 2 * u, y - 2 * u)
				button.Size = UDim2.fromOffset(20 * u, 20 * u)
				button.ZIndex = 6
				button.Parent = root
				table.insert(hud.Conns, button.Activated:Connect(function()
					task.spawn(hotbarSwitch, i - 1)
				end))
				hud.Cells[i] = {Icon = icon, Count = holder(root, 4)}
			end
			updateHotbar()
		end
		gui.Parent = lplr:FindFirstChildOfClass('PlayerGui')
	end

	local function bindCharacter(character)
		if not hud then return end
		if hud.CharConns then
			for _, conn in hud.CharConns do conn:Disconnect() end
		end
		hud.CharConns = {}
		if character then
			table.insert(hud.CharConns, character:GetAttributeChangedSignal('Health'):Connect(updateHearts))
			table.insert(hud.CharConns, character:GetAttributeChangedSignal('MaxHealth'):Connect(updateHearts))
			for _, conn in hud.CharConns do table.insert(hud.Conns, conn) end
		end
		hud.Target = nil
		updateHearts()
	end

	local function dragger()
		local ok, ctrl = pcall(function()
			return require(replicatedStorage.rbxts_include.node_modules['@flamework'].core.out).Flamework.resolveDependency('client/controllers/global/inventory/inventory-dragging-controller@InventoryDraggingController')
		end)
		return ok and type(ctrl) == 'table' and ctrl.registerSlot and ctrl or nil
	end

	local function slotSnapshot(ctrl)
		if ctrl and ctrl.snapshot then return ctrl.snapshot end
		local ok, snap = pcall(function() return bedwars.Store:getState().Inventory.slotSnapshot end)
		return ok and snap or nil
	end

	local function showGameCursor(ctrl, shown)
		local label, amount = ctrl and ctrl.cursorImage, ctrl and ctrl.cursorAmount
		if label then set(label, 'ImageTransparency', shown and 0 or 1) end
		if amount then set(amount, 'TextTransparency', shown and 0 or 1) end
	end

	local function closeWindow()
		if not window then return end
		for _, conn in window.Conns do conn:Disconnect() end
		for _, maid in window.Maids do
			pcall(function()
				if maid.Destroy then maid:Destroy() else maid:DoCleaning() end
			end)
		end
		pcall(showGameCursor, window.Ctrl, true)
		window.Gui:Destroy()
		if window.App and window.App.Parent then pcall(function() window.App.Enabled = true end) end
		window = nil
	end

	local function setTooltip(slot)
		local tip = window.Tip
		local item = slot and slot.Item
		local meta = item and bedwars.ItemMeta[item.itemType]
		local name = meta and meta.displayName or item and item.itemType
		if not name or window.HasCursor then
			set(tip, 'Visible', false)
			return
		end
		if window.TipName ~= name then
			window.TipName = name
			local u = window.Unit
			tip.Size = UDim2.fromOffset((textWidth(name) + 6) * u, 14 * u)
			drawText(window.TipText, name, 3, 3, Color3.new(1, 1, 1), true, u, 31)
		end
		set(tip, 'Visible', true)
	end

	local function refreshWindow(force)
		if not window then return end
		local snap = slotSnapshot(window.Ctrl)
		if snap == window.Snap and not force then return end
		window.Snap = snap
		local player = snap and snap.player
		local map = {}
		for _, stack in player and player.slots or {} do
			map[stack.container..':'..stack.index] = stack
		end
		local u = window.Unit
		for _, slot in window.Slots do
			local item = slot.Key and map[slot.Key] or nil
			slot.Item = item
			if slot.Empty then set(slot.Empty, 'Visible', item == nil) end
			showItem(slot.Icon, item and item.itemType or nil)
			drawCount(slot.Count, item and tonumber(item.amount) or nil, slot.X, slot.Y, u, 5)
		end
		local cursor = player and player.cursor
		window.HasCursor = cursor ~= nil
		showItem(window.CursorIcon, cursor and cursor.itemType or nil)
		drawCount(window.CursorCount, cursor and tonumber(cursor.amount) or nil, 0, 0, u, 21)
		setTooltip(window.Hover)
	end

	local function preview(parent, u)
		local character = lplr.Character
		if not character then return end
		local archivable = character.Archivable
		character.Archivable = true
		local ok, clone = pcall(character.Clone, character)
		character.Archivable = archivable
		if not ok or not clone then return end
		for _, obj in clone:GetDescendants() do
			if obj:IsA('LuaSourceContainer') or obj:IsA('Sound') then obj:Destroy() end
		end
		local view = Instance.new('ViewportFrame')
		view.BackgroundTransparency = 1
		view.Position = UDim2.fromOffset(26 * u, 8 * u)
		view.Size = UDim2.fromOffset(49 * u, 70 * u)
		view.ZIndex = 12
		view.Ambient = Color3.fromRGB(200, 200, 200)
		view.LightColor = Color3.new(1, 1, 1)
		local world = Instance.new('WorldModel')
		world.Parent = view
		clone.Parent = world
		pcall(function() clone:PivotTo(CFrame.Angles(0, math.rad(200), 0)) end)
		local camera = Instance.new('Camera')
		camera.FieldOfView = 30
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.3, -11), Vector3.new(0, 0, 0))
		camera.Parent = view
		view.CurrentCamera = camera
		view.Parent = parent
	end

	local function panel(gui, w, h, u)
		local root = Instance.new('Frame')
		root.Name = 'Window'
		root.BackgroundColor3 = Color3.fromRGB(198, 198, 198)
		root.BorderSizePixel = 0
		root.Size = UDim2.fromOffset(w * u, h * u)
		root.ZIndex = 10
		root.Parent = gui
		local stroke = Instance.new('UIStroke')
		stroke.Color = Color3.new()
		stroke.Thickness = u
		stroke.Parent = root
		for _, edge in {{0, 0, w - 1, 1, 255}, {0, 0, 1, h - 1, 255}, {1, h - 1, w - 1, 1, 85}, {w - 1, 1, 1, h - 1, 85}} do
			local line = Instance.new('Frame')
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.fromRGB(edge[5], edge[5], edge[5])
			line.Position = UDim2.fromOffset(edge[1] * u, edge[2] * u)
			line.Size = UDim2.fromOffset(edge[3] * u, edge[4] * u)
			line.ZIndex = 10
			line.Parent = root
		end
		return root
	end

	local function openWindow(app)
		closeWindow()
		local ctrl = dragger()
		if not ctrl then return false end
		local compact = Version.Value == 'Latest'
		local u = unit()
		local snap = slotSnapshot(ctrl)
		local invCount = 24
		for _, stack in snap and snap.player and snap.player.slots or {} do
			if stack.container == 'inventory' then invCount = math.max(invCount, stack.index + 1) end
		end
		local rows = compact and math.max(1, math.ceil(invCount / 9)) or 3
		local mainY = compact and 8 or 84
		local barY = compact and 12 + rows * 18 or 142
		local gui = Instance.new('ScreenGui')
		gui.Name = 'AetherMinecraftInventory'
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 20
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
		local backdrop = Instance.new('TextButton')
		backdrop.Name = 'Backdrop'
		backdrop.Text = ''
		backdrop.AutoButtonColor = false
		backdrop.Active = false
		backdrop.Modal = true
		backdrop.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
		backdrop.BackgroundTransparency = 0.22
		backdrop.Size = UDim2.fromScale(1, 1)
		backdrop.ZIndex = 1
		backdrop.Parent = gui
		local root
		if compact then
			root = panel(gui, 176, barY + 24, u)
		else
			root = image(gui, 'Window', 0, 0, 176 * u, 166 * u, 10)
			useCell(root, 'inventory_window')
		end
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Position = UDim2.fromScale(0.5, 0.5)
		local blocker = Instance.new('TextButton')
		blocker.Text = ''
		blocker.BackgroundTransparency = 1
		blocker.Size = UDim2.fromScale(1, 1)
		blocker.ZIndex = 10
		blocker.Parent = root
		window = {Gui = gui, App = app, Unit = u, Conns = {}, Slots = {}, Maids = {}, Ctrl = ctrl}
		pcall(function() table.insert(window.Maids, ctrl:registerInventoryRegion(root)) end)
		local function addSlot(container, index, x, y, piece)
			if compact then
				local cell = image(root, 'Cell', (x - 1) * u, (y - 1) * u, 18 * u, 18 * u, 11)
				useCell(cell, 'inventory_slot')
			end
			local locked = container == 'inventory' and index >= invCount
			if locked then
				local shade = Instance.new('Frame')
				shade.BorderSizePixel = 0
				shade.BackgroundColor3 = Color3.new()
				shade.BackgroundTransparency = 0.55
				shade.Position = UDim2.fromOffset(x * u, y * u)
				shade.Size = UDim2.fromOffset(16 * u, 16 * u)
				shade.ZIndex = 12
				shade.Parent = root
				return
			end
			local button = Instance.new('TextButton')
			button.Text = ''
			button.AutoButtonColor = false
			button.BackgroundColor3 = Color3.new(1, 1, 1)
			button.BackgroundTransparency = 1
			button.BorderSizePixel = 0
			button.Position = UDim2.fromOffset(x * u, y * u)
			button.Size = UDim2.fromOffset(16 * u, 16 * u)
			button.ZIndex = 14
			button.Parent = root
			local slot = {Key = container and container..':'..index, X = x, Y = y, Button = button}
			if piece then
				slot.Empty = image(root, 'Empty'..piece, x * u, y * u, 16 * u, 16 * u, 11)
				useCell(slot.Empty, 'slot_'..piece)
			end
			slot.Icon = image(root, 'Icon', x * u, y * u, 16 * u, 16 * u, 12)
			slot.Count = holder(root, 13)
			if container then
				pcall(function()
					table.insert(window.Maids, ctrl:registerSlot({container = container, index = index}, button, function(rejected)
						button.BackgroundColor3 = rejected and Color3.fromRGB(255, 71, 71) or Color3.new(1, 1, 1)
						button.BackgroundTransparency = rejected and 0.4 or window and window.Hover == slot and 0.5 or 1
					end))
				end)
			end
			table.insert(window.Conns, button.MouseEnter:Connect(function()
				window.Hover = slot
				button.BackgroundTransparency = 0.5
				setTooltip(slot)
			end))
			table.insert(window.Conns, button.MouseLeave:Connect(function()
				if window.Hover == slot then window.Hover = nil setTooltip(nil) end
				button.BackgroundTransparency = 1
			end))
			table.insert(window.Slots, slot)
		end
		if not compact then
			local armour = {helmet = 0, chestplate = 1, boots = 2}
			for k, piece in ARMOUR_SLOTS do addSlot(armour[piece] and 'armor', armour[piece], 8, 8 + (k - 1) * 18, piece) end
		end
		for row = 0, rows - 1 do
			for col = 0, 8 do addSlot('inventory', row * 9 + col, 8 + col * 18, mainY + row * 18) end
		end
		for col = 0, 8 do addSlot('hotbar', col, 8 + col * 18, barY) end
		if not compact then
			drawText(holder(root, 12), 'Crafting', 86, 16, Color3.fromRGB(64, 64, 64), false, u, 12)
			preview(root, u)
		end
		window.CursorIcon = image(gui, 'Cursor', 0, 0, 16 * u, 16 * u, 20)
		window.CursorIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		local cursorCount = Instance.new('Frame')
		cursorCount.BackgroundTransparency = 1
		cursorCount.Size = UDim2.fromOffset(16 * u, 16 * u)
		cursorCount.ZIndex = 21
		cursorCount.Parent = window.CursorIcon
		window.CursorCount = cursorCount
		local tip = Instance.new('Frame')
		tip.BackgroundColor3 = Color3.fromRGB(16, 0, 16)
		tip.BackgroundTransparency = 0.06
		tip.BorderSizePixel = 0
		tip.Visible = false
		tip.ZIndex = 30
		tip.Parent = gui
		local stroke = Instance.new('UIStroke')
		stroke.Color = Color3.fromRGB(40, 0, 127)
		stroke.Thickness = u
		stroke.Transparency = 0.3
		stroke.Parent = tip
		window.Tip = tip
		window.TipText = holder(tip, 31)
		local lastMouse
		table.insert(window.Conns, runService.RenderStepped:Connect(function()
			refreshWindow()
			showGameCursor(ctrl, false)
			local mouse = inputService:GetMouseLocation()
			if mouse ~= lastMouse then
				lastMouse = mouse
				window.CursorIcon.Position = UDim2.fromOffset(mouse.X, mouse.Y)
			end
			if tip.Visible then set(tip, 'Position', UDim2.fromOffset(mouse.X + 12 * u, mouse.Y - 12 * u)) end
		end))
		gui.Parent = lplr:FindFirstChildOfClass('PlayerGui')
		refreshWindow(true)
		return true
	end

	local function watchApp(app)
		if not has('Inventory') then return end
		if not openWindow(app) then return end
		app.Enabled = false
		local conn
		conn = app.AncestryChanged:Connect(function(_, parent)
			if parent then return end
			conn:Disconnect()
			if window and window.App == app then closeWindow() end
		end)
		table.insert(live, conn)
		table.insert(live, app:GetPropertyChangedSignal('Enabled'):Connect(function()
			if app.Enabled and window and window.App == app then app.Enabled = false end
		end))
	end

	local function spriteImage(itemType)
		local img = images[itemType]
		if img == nil then
			img = library.Image(folder..'icon_'..itemType..'.png', codec) or false
			images[itemType] = img
		end
		return img or nil
	end

	local function template(itemType, side)
		local key = itemType..'@'..side
		local model = templates[key]
		if model ~= nil then return model or nil end
		local img = spriteImage(itemType)
		if not img then
			templates[key] = false
			return
		end
		model = Instance.new('Model')
		model.Name = 'AetherHeldItem'
		local root = Instance.new('Part')
		root.Name = 'Root'
		root.Transparency = 1
		root.Size = Vector3.one * 0.05
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		root.Massless = true
		root.CFrame = CFrame.identity
		root.Parent = model
		model.PrimaryPart = root
		local px = side / img.W
		local P = img.P
		for y = 0, img.H - 1 do
			local x = 0
			while x < img.W do
				local o = (y * img.W + x) * 4
				if P[o + 4] >= 128 then
					local r, g, b = P[o + 1], P[o + 2], P[o + 3]
					local x1 = x
					while x1 + 1 < img.W do
						local o2 = (y * img.W + x1 + 1) * 4
						if P[o2 + 4] < 128 or P[o2 + 1] ~= r or P[o2 + 2] ~= g or P[o2 + 3] ~= b then break end
						x1 += 1
					end
					local part = Instance.new('Part')
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.Massless = true
					part.CastShadow = false
					part.Material = Enum.Material.SmoothPlastic
					part.Color = Color3.fromRGB(r, g, b)
					part.Size = Vector3.new((x1 - x + 1) * px, px, px)
					part.CFrame = CFrame.new(((x + x1 + 1) / 2 - img.W / 2) * px, (img.H / 2 - y - 0.5) * px, 0)
					local weld = Instance.new('WeldConstraint')
					weld.Part0 = root
					weld.Part1 = part
					weld.Parent = part
					part.Parent = model
					x = x1 + 1
				else
					x += 1
				end
			end
		end
		templates[key] = model
		return model
	end

	local function dropHeld(kind)
		local entry = held[kind]
		if not entry then return end
		held[kind] = nil
		for part, value in entry.Hidden do
			if part.Parent then pcall(function() part[entry.Prop] = value end) end
		end
		if entry.Model then entry.Model:Destroy() end
	end

	local function attach(kind, accessory, anchor, offset, side, prop)
		dropHeld(kind)
		local base = template(accessory.Name, side)
		if not base then return end
		local model = base:Clone()
		local root = model.PrimaryPart
		model:PivotTo(anchor.CFrame * offset)
		local weld = Instance.new('Weld')
		weld.Part0 = anchor
		weld.Part1 = root
		weld.C0 = offset
		weld.Parent = root
		local entry = {Model = model, Hidden = {}, Prop = prop, Accessory = accessory}
		for _, obj in accessory:GetDescendants() do
			if obj:IsA('BasePart') or obj:IsA('Decal') or obj:IsA('Texture') then
				entry.Hidden[obj] = obj[prop]
				obj[prop] = 1
			end
		end
		model.Parent = accessory
		held[kind] = entry
	end

	local function firstPersonOffset()
		local half = math.tan(math.rad(gameCamera.FieldOfView) / 2)
		local view = gameCamera.ViewportSize
		local aspect = view.Y > 0 and view.X / view.Y or 16 / 9
		local d = 3
		local center = Vector3.new(0.8 * half * aspect * d, -0.82 * half * d, -d)
		local side = math.floor(0.68 * 2 * half * d * 100 + 0.5) / 100
		local tip = Vector3.new(-0.58, 0.8, -0.1).Unit
		local face = Vector3.new(0.12, 0.08, 1)
		face = (face - tip * face:Dot(tip)).Unit
		local across = tip:Cross(face)
		local a, b = (tip + across).Unit, (tip - across).Unit
		return REST:Inverse() * CFrame.fromMatrix(center, a, b), side
	end

	local function applyFirstPerson(viewmodel, accessory)
		if not (accessory.Parent == viewmodel and library.Items[accessory.Name]) then return end
		local handle = accessory:FindFirstChild('Handle')
		local grip = handle and handle:FindFirstChild('RightGripAttachment')
		if not grip then
			local hand = viewmodel:FindFirstChild('RightHand')
			if not hand then return end
			local offset, side = firstPersonOffset()
			attach('first', accessory, hand, offset, side, 'LocalTransparencyModifier')
			return
		end
		local a, b = Vector3.new(0, 1, 1).Unit, Vector3.new(0, 1, -1).Unit
		local turn = grip.CFrame - grip.CFrame.Position
		local hand = viewmodel:FindFirstChild('RightHand')
		local nudge = CFrame.identity
		if hand then
			local rest = REST * hand.CFrame:ToObjectSpace(handle.CFrame)
			nudge = CFrame.new(rest:VectorToObjectSpace(Vector3.xAxis) * 0.8)
		end
		if HANDHELD[accessory.Name:match('([^_]+)$')] then
			local size = handle.Size
			local side = math.floor(math.max(size.X, size.Y, size.Z) / 1.35 * 100 + 0.5) / 100
			attach('first', accessory, handle, nudge * turn * CFrame.fromMatrix(Vector3.zero, a, b), side, 'LocalTransparencyModifier')
		else
			local side = 2.1
			attach('first', accessory, handle, nudge * grip.CFrame * CFrame.fromMatrix((a + b) * 0.25 * side, a, b), side, 'LocalTransparencyModifier')
		end
	end

	local function applyThirdPerson(character, accessory)
		if not (accessory.Parent == character and library.Items[accessory.Name]) then return end
		local handle = accessory:FindFirstChild('Handle') or accessory:WaitForChild('Handle', 2)
		local grip = handle and handle:FindFirstChild('RightGripAttachment')
		if not (grip and accessory.Parent == character) then return end
		local side = HANDHELD[accessory.Name:match('([^_]+)$')] and 2.6 or 1.7
		local a, b = Vector3.new(0, 1, 1).Unit, Vector3.new(0, 1, -1).Unit
		local frame = grip.CFrame * CFrame.fromMatrix((a + b) * 0.25 * side, a, b)
		attach('third', accessory, handle, frame, side, 'Transparency')
	end

	local function watchViewmodel(viewmodel)
		local function latest()
			local found
			for _, child in viewmodel:GetChildren() do
				if child:IsA('Accessory') then found = child end
			end
			return found
		end
		table.insert(live, viewmodel.ChildAdded:Connect(function(child)
			if not child:IsA('Accessory') then return end
			dropHeld('first')
			task.defer(function()
				if latest() == child then applyFirstPerson(viewmodel, child) end
			end)
		end))
		table.insert(live, viewmodel.ChildRemoved:Connect(function(child)
			if held.first and held.first.Accessory == child then dropHeld('first') end
		end))
		local current = latest()
		if current then applyFirstPerson(viewmodel, current) end
	end

	local function watchCharacter(character)
		dropHeld('third')
		if not character then return end
		local function isTool(child)
			return child:IsA('Accessory') and library.Items[child.Name] ~= nil
		end
		table.insert(live, character.ChildAdded:Connect(function(child)
			if not isTool(child) then return end
			task.spawn(function()
				local handle = child:WaitForChild('Handle', 2)
				if handle and handle:WaitForChild('RightGripAttachment', 1) then applyThirdPerson(character, child) end
			end)
		end))
		table.insert(live, character.ChildRemoved:Connect(function(child)
			if held.third and held.third.Accessory == child then dropHeld('third') end
		end))
		for _, child in character:GetChildren() do
			local handle = isTool(child) and child:FindFirstChild('Handle')
			if handle and handle:FindFirstChild('RightGripAttachment') then applyThirdPerson(character, child) end
		end
	end

	local function paintBlock(block)
		local ids = blockIds[block.Name]
		if not ids or not block.Parent then return end
		for _, child in block:GetChildren() do
			if child:IsA('Texture') and (ids[child.Texture] or blockOriginals[child]) then
				local top = child.Face == Enum.NormalId.Top or child.Face == Enum.NormalId.Bottom
				local id = asset('face_'..block.Name..(top and exists('face_'..block.Name..'_top') and '_top' or '_side'))
				if id then
					if blockOriginals[child] == nil then blockOriginals[child] = child.Texture end
					set(child, 'Texture', id)
				end
			end
		end
	end

	local function handle(obj)
		local class = obj.ClassName
		if class ~= 'ImageLabel' and class ~= 'Frame' then return end
		if vape.gui and obj:IsDescendantOf(vape.gui) then return end
		if hud and obj:IsDescendantOf(hud.Gui) then return end
		if window and obj:IsDescendantOf(window.Gui) then return end
		if class == 'ImageLabel' then
			if itemImages[obj.Image] and has('Item icons') then watchIcon(obj) end
		elseif obj.Name == 'ItemsHotbar' then
			if has('Hotbar') then hide(obj) end
		elseif obj.Name == 'HotbarHealthbarContainer' then
			if has('Hearts and food') then hide(obj) end
		elseif obj.Name == '3' and obj.Parent and obj.Parent:FindFirstChild('ItemsHotbar') then
			if has('Hearts and food') then hide(obj) end
		end
	end

	local function walk(list, gen, fn)
		local started = os.clock()
		for _, obj in list do
			if gen ~= generation then return end
			fn(obj)
			if os.clock() - started > 0.002 then
				task.wait()
				started = os.clock()
			end
		end
	end

	local function restoreAll()
		generation += 1
		for _, conn in live do conn:Disconnect() end
		table.clear(live)
		dropHud()
		closeWindow()
		dropHeld('first')
		dropHeld('third')
		for obj, rec in tracked do
			for _, conn in rec.Conns do conn:Disconnect() end
			if obj.Parent then
				if rec.Image and isOurs(obj.Image) then pcall(function() obj.Image = rec.Image end) end
				for prop, value in rec.Props do
					pcall(function() obj[prop] = value end)
				end
			end
		end
		table.clear(tracked)
		for child, original in blockOriginals do
			if child.Parent then pcall(function() child.Texture = original end) end
		end
		table.clear(blockOriginals)
	end

	local function start()
		local gen = generation
		if not library then
			local ok, result = pcall(function()
				return buildTextureLibrary()
			end)
			if not ok or type(result) ~= 'table' then
				notif('MinecraftTextures', 'Could not load the texture builder.', 6, 'alert')
				return
			end
			library = result
		end
		codec = codec or (vape.ConfigCode and vape.ConfigCode()) or library.Codec
		local choice = Version.Value
		local dir = library.Cached(choice)
		if not dir then
			if not codec then
				notif('MinecraftTextures', 'Could not load the texture builder.', 6, 'alert')
				return
			end
			notif('MinecraftTextures', 'Getting the Minecraft textures from Mojang. This only happens once per version.', 6)
			local ok, result = pcall(library.Prepare, choice, codec, function(text)
				notif('MinecraftTextures', text, 5)
			end)
			if not ok then
				notif('MinecraftTextures', 'Could not get the textures: '..tostring(result), 8, 'alert')
				return
			end
			dir = result
		end
		if gen ~= generation or not MinecraftTextures.Enabled or choice ~= Version.Value then return end
		if folder ~= dir then
			folder = dir
			table.clear(assets)
			table.clear(hasFile)
			table.clear(images)
			for _, model in templates do
				if model then model:Destroy() end
			end
			table.clear(templates)
		end
		buildMaps()
		local gui = lplr:FindFirstChildOfClass('PlayerGui') or lplr:WaitForChild('PlayerGui', 10)
		if not gui or gen ~= generation then return end
		buildHud()
		bindCharacter(lplr.Character)
		table.insert(live, vapeEvents.InventoryChanged.Event:Connect(function()
			updateHotbar()
			updateArmour()
			refreshWindow()
		end))
		table.insert(live, lplr.CharacterAdded:Connect(function(character)
			task.defer(bindCharacter, character)
			if has('Held item') then watchCharacter(character) end
		end))
		local function bedsChanged()
			if hud and hud.Hearts then updateHearts() end
		end
		table.insert(live, collectionService:GetInstanceAddedSignal('bed'):Connect(bedsChanged))
		table.insert(live, collectionService:GetInstanceRemovedSignal('bed'):Connect(bedsChanged))
		table.insert(live, lplr:GetAttributeChangedSignal('Team'):Connect(bedsChanged))
		table.insert(live, gameCamera:GetPropertyChangedSignal('ViewportSize'):Connect(function()
			if hud and hud.Unit ~= unit() then
				buildHud()
				bindCharacter(lplr.Character)
			end
		end))
		if has('Held item') then
			table.insert(live, gameCamera.ChildAdded:Connect(function(child)
				if child.Name == 'Viewmodel' then watchViewmodel(child) end
			end))
			local viewmodel = gameCamera:FindFirstChild('Viewmodel')
			if viewmodel then watchViewmodel(viewmodel) end
			watchCharacter(lplr.Character)
		end
		if has('Inventory') then
			table.insert(live, gui.ChildAdded:Connect(function(child)
				if child.Name == 'InventoryApp' and child:IsA('ScreenGui') then watchApp(child) end
			end))
			local app = gui:FindFirstChild('InventoryApp')
			if app and app:IsA('ScreenGui') then watchApp(app) end
		end
		table.insert(live, gui.DescendantAdded:Connect(handle))
		if has('Blocks') then
			table.insert(live, collectionService:GetInstanceAddedSignal('block'):Connect(function(block)
				task.defer(paintBlock, block)
			end))
			task.spawn(walk, collectionService:GetTagged('block'), gen, paintBlock)
		end
		walk(gui:GetDescendants(), gen, handle)
	end

	local function queueStart()
		if startQueued then return end
		startQueued = true
		task.defer(function()
			startQueued = false
			if not MinecraftTextures.Enabled then return end
			restoreAll()
			start()
		end)
	end

	local function restart()
		if MinecraftTextures.Enabled then queueStart() end
	end

	MinecraftTextures = vape.Categories.World:CreateModule({
		Name = 'MinecraftTextures',
		Function = function(callback)
			restoreAll()
			if callback then queueStart() end
		end,
		Tooltip = 'Minecraft look for your HUD, hotbar, inventory, items and blocks, only on your screen'
	})
	Version = MinecraftTextures:CreateDropdown({
		Name = 'Version',
		List = {'1.8.9', 'Latest'},
		Default = '1.8.9',
		Function = restart,
		Tooltip = 'Which Minecraft version the textures come from: 1.8.9 is the classic look, Latest is the newest release'
	})
	Parts = MinecraftTextures:CreateMultiDropdown({
		Name = 'Parts',
		List = {'Hearts and food', 'Hotbar', 'Inventory', 'Item icons', 'Held item', 'Blocks'},
		Default = {'Hearts and food', 'Hotbar', 'Inventory', 'Item icons', 'Held item'},
		Function = restart,
		Tooltip = 'Which parts of the game get the Minecraft look'
	})
end)

