--!native
--!optimize 2
-- Sprites (decoded from the generated Sprites module) and procedural backgrounds.
-- Every sprite = { w, h, px = buffer u32 (0 = transparent) } in Canvas color format.
local Canvas = require(script.Parent.Canvas)
local Sprites = require(script.Parent.Sprites)

local Art = {}
local W, H = Canvas.W, Canvas.H
local rgb, hex, mix = Canvas.rgb, Canvas.hex, Canvas.mix
local bread, bwrite = buffer.readu32, buffer.writeu32
local floor = math.floor

local ALPHABET = Sprites.alphabet
local cache: { [string]: any } = {}
local derived: { [string]: any } = {}
local warned = {}

local function decode(def)
	local w, h, pal, str = def[1], def[2], def[3], def[4]
	local cols = {}
	for i, c in pal do cols[i] = hex(c) end
	local lookup = {}
	for i = 1, #ALPHABET do lookup[string.byte(ALPHABET, i)] = i - 1 end
	local px = buffer.create(w * h * 4)
	for i = 1, w * h do
		local idx = lookup[string.byte(str, i)] or 0
		if idx > 0 then bwrite(px, (i - 1) * 4, cols[idx]) end
	end
	return { w = w, h = h, px = px }
end

local function placeholder()
	local s = { w = 8, h = 8, px = buffer.create(256) }
	for i = 0, 63 do
		bwrite(s.px, i * 4, ((i % 8) + floor(i / 8)) % 2 == 0 and rgb(255, 0, 255) or rgb(30, 0, 30))
	end
	return s
end

function Art.init()
	for name, def in Sprites.sprites do
		if not cache[name] then cache[name] = decode(def) end
	end
end

function Art.has(name: string): boolean
	return cache[name] ~= nil or (Sprites.sprites[name] ~= nil)
end

function Art.get(name: string)
	local s = cache[name]
	if s then return s end
	local def = Sprites.sprites[name]
	if def then
		s = decode(def)
		cache[name] = s
		return s
	end
	-- store tile icons of skin products ("skin_<slot>_<id>", see Premium.luau) are the skin previews
	local slot, id = string.match(name, "^skin_(%a+)_(%a+)$")
	if slot and Art.skinPreview then
		s = Art.skinPreview(slot, id)
		cache[name] = s
		return s
	end
	if not warned[name] then
		warned[name] = true
		print("[Art] missing sprite " .. tostring(name))
	end
	s = placeholder()
	cache[name] = s
	return s
end

function Art.icon(name: string)
	return Art.get("icon_" .. name)
end

-- map every pixel through fn(color) -> color (0 keeps transparent); cached by key
function Art.map(name: string, key: string, fn)
	local k = name .. "#" .. key
	local d = derived[k]
	if d then return d end
	local s = Art.get(name)
	local px = buffer.create(s.w * s.h * 4)
	for i = 0, s.w * s.h - 1 do
		local p = bread(s.px, i * 4)
		if p ~= 0 then bwrite(px, i * 4, fn(p)) end
	end
	d = { w = s.w, h = s.h, px = px }
	derived[k] = d
	return d
end

local function lum(p: number): number
	local r, g, b = Canvas.unpack(p)
	return (r * 0.3 + g * 0.59 + b * 0.11) / 255
end

local OUT = Canvas.OUTLINE
local GOLD = { hex(0x6B3A12), hex(0xB8691C), hex(0xE8A21E), hex(0xFFD23A), hex(0xFFF2A0), hex(0xFFFFFF) }
local DIAMOND = { hex(0x1C2E6B), hex(0x2E6BC8), hex(0x4FB4F0), hex(0x8AE6FF), hex(0xD4FAFF), hex(0xFFFFFF) }
local function ramp(list)
	return function(p)
		if p == OUT then return p end
		local l = lum(p)
		return list[math.clamp(floor(l * #list) + 1, 1, #list)]
	end
end
function Art.golden(name: string) return Art.map(name, "gold", ramp(GOLD)) end
-- rotten fruit (hunt enemies, 2026-12-10): any fruit sprite in sickly olive-brown
local ROT = { hex(0x1E1226), hex(0x3A2244), hex(0x553A4A), hex(0x5E6A2A), hex(0x76882E), hex(0x98AA46) }
function Art.rotten(name: string) return Art.map(name, "rot", ramp(ROT)) end
function Art.diamond(name: string) return Art.map(name, "diamond", ramp(DIAMOND)) end
-- dark silhouette (shadow clone, hidden)
function Art.silhouette(name: string, color: number?)
	local c = color or rgb(40, 30, 70)
	local edge = mix(c, rgb(140, 120, 220), 0.5)
	return Art.map(name, "sil" .. c, function(p) return p == OUT and edge or c end)
end

-- halves for the slice animation: top and bottom, each with a flesh-colored cut row
function Art.halves(name: string, flesh: number?)
	local k = name .. "#halves"
	local d = derived[k]
	if d then return d[1], d[2] end
	local s = Art.get(name)
	local f = flesh and hex(flesh) or rgb(255, 240, 200)
	local mid = floor(s.h / 2)
	local top = { w = s.w, h = mid + 1, px = buffer.create(s.w * (mid + 1) * 4) }
	local bot = { w = s.w, h = s.h - mid + 1, px = buffer.create(s.w * (s.h - mid + 1) * 4) }
	for y = 0, s.h - 1 do
		for x = 0, s.w - 1 do
			local p = bread(s.px, (y * s.w + x) * 4)
			if p ~= 0 then
				if y < mid then bwrite(top.px, (y * s.w + x) * 4, p) end
				if y >= mid then bwrite(bot.px, ((y - mid + 1) * s.w + x) * 4, p) end
			end
		end
	end
	-- cut rows: flesh inside, outline at the ends
	for x = 0, s.w - 1 do
		local above = bread(s.px, ((mid - 1) * s.w + x) * 4)
		local below = bread(s.px, (math.min(mid, s.h - 1) * s.w + x) * 4)
		if above ~= 0 and below ~= 0 then
			local left = x > 0 and bread(s.px, ((mid - 1) * s.w + x - 1) * 4) ~= 0
			local right = x < s.w - 1 and bread(s.px, ((mid - 1) * s.w + x + 1) * 4) ~= 0
			local c = (left and right) and f or OUT
			bwrite(top.px, (mid * s.w + x) * 4, c)
			bwrite(bot.px, x * 4, c)
		end
	end
	derived[k] = { top, bot }
	return top, bot
end

-- juice bottle in a fruit's juice color (bottle sprite uses magenta keys for juice)
local KEY, KEY_DARK, KEY_LIGHT = hex(0xFF00FF), hex(0xC000C0), hex(0xFF80FF)
function Art.bottle(juiceHex: number, which: string?)
	local name = which or "bottle"
	local j = hex(juiceHex)
	local jd, jl = mix(j, OUT, 0.35), mix(j, rgb(255, 255, 255), 0.45)
	return Art.map(name, "j" .. juiceHex, function(p)
		if p == KEY then return j elseif p == KEY_DARK then return jd elseif p == KEY_LIGHT then return jl end
		return p
	end)
end

------------------------------------------------------------------ procedural backgrounds
-- small deterministic RNG
local function rng(seed: number)
	local s = seed % 2147483647
	if s <= 0 then s += 2147483646 end
	return function(a: number?, b: number?)
		s = (s * 16807) % 2147483647
		local r = (s - 1) / 2147483646
		if a and b then return a + floor(r * (b - a + 1)) end
		return r
	end
end
Art.rng = rng

-- arena (inner field) for the hunt scene; HUD sits on the top hedge
Art.ARENA = { x = 14, y = 24, w = 452, h = 232 }

local function inArena(x: number, y: number, inset: number): boolean
	local A = Art.ARENA
	local r = 10 -- rounded corners
	local x0, y0, x1, y1 = A.x + inset, A.y + inset, A.x + A.w - 1 - inset, A.y + A.h - 1 - inset
	if x < x0 or x > x1 or y < y0 or y > y1 then return false end
	local cx = x < x0 + r and x0 + r or (x > x1 - r and x1 - r or x)
	local cy = y < y0 + r and y0 + r or (y > y1 - r and y1 - r or y)
	return (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r
end
Art.inArena = function(x, y) return inArena(floor(x), floor(y), 0) end

local fieldCache = {}
function Art.field(mapIndex: number, mapDef)
	if fieldCache[mapIndex] then return fieldCache[mapIndex] end
	local b = buffer.create(W * H * 4)
	local g = mapDef.ground
	local c1, c2, c3, c4 = hex(g[1]), hex(g[2]), hex(g[3]), hex(g[4])
	local hedge = hex(mapDef.border)
	if lum(hedge) > 0.7 then hedge = mix(hedge, OUT, 0.3) end
	local hedgeDark = mix(hedge, OUT, 0.45)
	local hedgeLight = mix(hedge, rgb(255, 255, 255), 0.18)
	local r = rng(mapIndex * 7919 + 13)
	-- ground: base + soft blotches (value noise on an 8px lattice, dithered between two tones)
	local lattice = {}
	for gy = 0, H / 8 + 1 do
		lattice[gy] = {}
		for gx = 0, W / 8 + 1 do lattice[gy][gx] = r() end
	end
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local gx, gy = floor(x / 8), floor(y / 8)
			local fx, fy = (x % 8) / 8, (y % 8) / 8
			local a = lattice[gy][gx] * (1 - fx) + lattice[gy][gx + 1] * fx
			local bb = lattice[gy + 1][gx] * (1 - fx) + lattice[gy + 1][gx + 1] * fx
			local v = a * (1 - fy) + bb * fy
			local col = c1
			if v > 0.62 then col = Canvas.visible(x, y, (v - 0.62) * 4) and c3 or c1
			elseif v < 0.38 then col = Canvas.visible(x, y, (0.38 - v) * 4) and c2 or c1 end
			bwrite(b, (y * W + x) * 4, col)
		end
	end
	local function put(x, y, c)
		if x >= 0 and y >= 0 and x < W and y < H then bwrite(b, (y * W + x) * 4, c) end
	end
	-- helpers for the maps 9-22 deco kinds (2026-12-08)
	local function tint(x, y, c, t)
		if x >= 0 and y >= 0 and x < W and y < H then
			local i = (y * W + x) * 4
			bwrite(b, i, mix(bread(b, i), c, t))
		end
	end
	-- soft glow: checker pixels in a disc tinted toward c (dither, no alpha)
	local function halo(x, y, rad, c, t)
		for dy = -rad, rad do
			for dx = -rad, rad do
				if dx * dx + dy * dy <= rad * rad + 1 and (x + dx + y + dy) % 2 == 0 then tint(x + dx, y + dy, c, t) end
			end
		end
	end
	-- small object from char rows ('.' = empty, P[char] = color) with an automatic 1px outline ring
	local function blob(x0, y0, rows, P)
		local set = {}
		for ry, row in rows do
			for rx = 1, #row do
				if string.sub(row, rx, rx) ~= "." then set[(ry - 1) * 64 + rx - 1] = true end
			end
		end
		for ry, row in rows do
			for rx = 1, #row do
				if set[(ry - 1) * 64 + rx - 1] then
					local cx, cy = rx - 1, ry - 1
					if not set[cy * 64 + cx - 1] then put(x0 + cx - 1, y0 + cy, OUT) end
					if not set[cy * 64 + cx + 1] then put(x0 + cx + 1, y0 + cy, OUT) end
					if not set[(cy - 1) * 64 + cx] then put(x0 + cx, y0 + cy - 1, OUT) end
					if not set[(cy + 1) * 64 + cx] then put(x0 + cx, y0 + cy + 1, OUT) end
				end
			end
		end
		for ry, row in rows do
			for rx = 1, #row do
				local ch = string.sub(row, rx, rx)
				if ch ~= "." then put(x0 + rx - 1, y0 + ry - 1, P[ch]) end
			end
		end
	end
	-- deco: grass tufts / snow sparkles / embers / petals / craters / stars / spirit lights / palace coins
	local A = Art.ARENA
	local WHITE_ = rgb(255, 255, 255)
	if mapDef.deco == "coin" then
		-- palace floor: big gold tiles, dark grout, lit top-left edges, a diamond inlay on every other tile
		local T = 28
		local lit, inlay, inlayLo = mix(c3, WHITE_, 0.25), mix(c3, WHITE_, 0.12), mix(c4, OUT, 0.15)
		for y = A.y, A.y + A.h - 1 do
			for x = A.x, A.x + A.w - 1 do
				local lx, ly = (x - A.x + 10) % T, (y - A.y + 6) % T
				local tx, ty = floor((x - A.x + 10) / T), floor((y - A.y + 6) / T)
				local i = (y * W + x) * 4
				local p = bread(b, i)
				local col = p
				if lx == 0 or ly == 0 then col = c4
				elseif lx == 1 or ly == 1 then col = lit
				elseif lx == T - 1 or ly == T - 1 then col = mix(p, c4, 0.5)
				elseif (tx + ty) % 2 == 0 then
					local d = math.abs(lx - T / 2) + math.abs(ly - T / 2)
					if d == 7 then col = inlayLo
					elseif d == 6 then col = inlay
					elseif d <= 2 then col = (d == 0) and WHITE_ or c3 end
				end
				bwrite(b, i, col)
			end
		end
	end
	-- full-floor patterns of the maps 9-22 kinds (drawn before the scattered deco, kept low contrast)
	local deco = mapDef.deco
	if deco == "sand" then
		-- long wind ripples: dark trough + pale crest, broken up so they never form full stripes
		local crest, trough = mix(c3, rgb(255, 255, 255), 0.22), mix(c1, c4, 0.75)
		for y = A.y, A.y + A.h - 1 do
			for x = A.x, A.x + A.w - 1 do
				local w = y + 4 * math.sin(x / 19 + y / 53) + 2 * math.sin(x / 7.3 + y / 31)
				local m = floor(w) % 14
				if (m == 0 or m == 1) and math.sin(x / 23 + floor(w / 14) * 1.7) > -0.15 then
					put(x, y, m == 0 and crest or trough)
				end
			end
		end
	elseif deco == "bubble" then
		-- caustic light net on the sea floor
		local hi = mix(c3, rgb(255, 255, 255), 0.18)
		for y = A.y, A.y + A.h - 1 do
			for x = A.x, A.x + A.w - 1 do
				local v = math.sin(x * 0.17 + math.sin(y * 0.11) * 2.1) + math.sin(y * 0.15 + math.sin(x * 0.09) * 2.3)
				if v > 1.82 then put(x, y, hi) elseif v > 1.5 then put(x, y, c3) end
			end
		end
	elseif deco == "mist" then
		-- drifting fog banks (dithered pale mint)
		local fog = hex(0xA8F0C8)
		for y = A.y, A.y + A.h - 1 do
			for x = A.x, A.x + A.w - 1 do
				local n = math.sin(x * 0.043 + math.sin(y * 0.07) * 1.5) + math.sin(y * 0.061 + x * 0.012) * 0.8
				if n > 0.95 and Canvas.visible(x, y, math.min(0.5, (n - 0.95) * 0.9)) then tint(x, y, fog, 0.22) end
			end
		end
	elseif deco == "gear" then
		-- riveted metal floor plates (staggered), lit top-left edges
		local TW, TH = 38, 26
		local lit, rivHi, rivLo = mix(c3, rgb(255, 255, 255), 0.14), mix(c3, rgb(255, 255, 255), 0.4), mix(c4, OUT, 0.35)
		for y = A.y, A.y + A.h - 1 do
			local row = floor((y - A.y + 9) / TH)
			local off = (row % 2) * floor(TW / 2) + 7
			local ly = (y - A.y + 9) % TH
			for x = A.x, A.x + A.w - 1 do
				local lx = (x - A.x + off) % TW
				local i = (y * W + x) * 4
				if lx == 0 or ly == 0 then bwrite(b, i, c4)
				elseif lx == 1 or ly == 1 then bwrite(b, i, lit)
				elseif lx == TW - 1 or ly == TH - 1 then bwrite(b, i, mix(bread(b, i), c4, 0.5))
				elseif (lx == 3 or lx == TW - 4) and (ly == 3 or ly == TH - 4) then bwrite(b, i, rivHi)
				elseif (lx == 4 or lx == TW - 3) and (ly == 4 or ly == TH - 3) then bwrite(b, i, rivLo)
				end
			end
		end
	elseif deco == "flame" then
		-- forge flagstones: rows of uneven stones, dark grout, a few seams glowing with heat
		local RH = 18
		local grout, lit, lava, lavaHi = mix(c4, OUT, 0.3), mix(c3, rgb(255, 255, 255), 0.07), hex(0xFF6A1A), hex(0xFFC04A)
		local rows = {}
		for ri = 0, floor(A.h / RH) + 1 do
			local bounds, gv, gh = {}, {}, {}
			local bx = A.x - r(0, 24)
			while bx <= A.x + A.w do
				table.insert(bounds, bx)
				table.insert(gv, r() < 0.14)
				table.insert(gh, r() < 0.12)
				bx += r(22, 36)
			end
			table.insert(bounds, bx)
			rows[ri] = { bounds, gv, gh }
		end
		for y = A.y, A.y + A.h - 1 do
			local ri = floor((y - A.y + 7) / RH)
			local ly = (y - A.y + 7) % RH
			local bounds, gv, gh = rows[ri][1], rows[ri][2], rows[ri][3]
			local j = 1
			for x = A.x, A.x + A.w - 1 do
				while bounds[j + 1] and bounds[j + 1] <= x do j += 1 end
				local lx = x - bounds[j]
				local i = (y * W + x) * 4
				if ly == 0 or lx == 0 then
					local hot = (ly == 0 and gh[j]) or (lx == 0 and gv[j])
					bwrite(b, i, hot and (((x + y) % 3 == 0) and lavaHi or lava) or grout)
				elseif (ly == 1 and gh[j]) or (lx == 1 and gv[j]) then bwrite(b, i, mix(bread(b, i), lava, 0.35))
				elseif ly == 1 or lx == 1 then bwrite(b, i, lit)
				elseif ly == RH - 1 or (bounds[j + 1] and x == bounds[j + 1] - 1) then bwrite(b, i, mix(bread(b, i), c4, 0.6))
				end
			end
		end
	elseif deco == "aurora" then
		-- reflections of the aurora: three soft wavy ribbons of green / teal / violet light
		local cols = { hex(0x5AF0A0), hex(0x5AD8E8), hex(0xA87AF0) }
		local base = { 46, 116, 186 }
		for k = 1, 3 do
			local ph = r() * 6.28
			for x = A.x, A.x + A.w - 1 do
				local cy = A.y + base[k] + 11 * math.sin(x / 61 + ph) + 5 * math.sin(x / 23 + ph * 2)
				for y = floor(cy) - 9, floor(cy) + 9 do
					local d = math.abs(y - cy) / 9
					if d < 1 and Canvas.visible(x, y, (1 - d) * 0.55) then tint(x, y, cols[k], 0.2) end
				end
			end
		end
	elseif deco == "cosmos" then
		-- nebula clouds (dithered purple / blue)
		local purple, blue = hex(0x7A3AC0), hex(0x3A5AD0)
		for y = A.y, A.y + A.h - 1 do
			for x = A.x, A.x + A.w - 1 do
				local n = math.sin(x * 0.029 + math.sin(y * 0.05) * 1.7) * math.sin(y * 0.037 + math.sin(x * 0.021) * 2.2)
					+ 0.35 * math.sin(x * 0.11 + y * 0.07)
				if n > 0.3 and Canvas.visible(x, y, math.min(0.6, (n - 0.3) * 1.5)) then
					tint(x, y, math.sin(x * 0.013 + y * 0.009) > 0 and purple or blue, 0.28)
				end
			end
		end
	end
	local spirit = { core = hex(0xF0FFFC), mid = hex(0x8AF0E0), lo = hex(0x4FC4B4), halo = mix(c1, hex(0x8AF0E0), 0.5),
		shadow = mix(c1, OUT, 0.4), stone = hex(0x8AA8A4), stoneLo = hex(0x5E7A78), glow = hex(0xFFE48A) }
	local LANTERN = {
		"....o....",
		"...oso...",
		"..ossso..",
		".osssssS.",
		"osssssssS",
		".ooooooo.",
		"..oLLLo..",
		"..oLwLo..",
		"..oLLLo..",
		".osssssS.",
		".ooooooo.",
		"...osS...",
		"...osS...",
		"..osssS..",
		".osssssS.",
		".ooooooo.",
	}
	local palace = { coin = hex(0xFFD23A), coinHi = hex(0xFFF2A0), coinLo = hex(0xC8861E), rim = hex(0x6A3A10),
		gems = { hex(0xE8384A), hex(0x4A9AF0), hex(0x5CD07A) } }
	-- palettes and little objects of the maps 9-22 deco kinds (built once per field)
	local BAMBOO = { leaf = hex(0x9AC04A), leafLo = hex(0x6A8E34), dry = hex(0xC8B060), stone = hex(0x8E9C7C),
		stoneLo = hex(0x66745A), shadow = mix(c1, OUT, 0.3),
		P = { H = hex(0x9ACC50), S = hex(0x6E9E38), s = hex(0x527A2A), C = hex(0xE0E4A0), c = hex(0xA8B060), n = hex(0x3E5A24) } }
	local SHOOT = { "HS", "Hs", "nn", "HS", "Hs", "nn", "HS", "Hs" } -- stalk body, the cut top "CC" is added on top
	local STUMP = { "cCc", "HSs", "HSs" }
	local SAND = { pebble = hex(0xB89A6A), pebbleLo = hex(0x8A7048), grass = hex(0xB09050), grassHi = hex(0xD8C080),
		shell = hex(0xFFF0DC), shellLo = hex(0xE0C0A0),
		P = { H = hex(0x7AC05A), S = hex(0x4A8A3A), F = hex(0xFF8AB0) } }
	local CACTUS = { "..HF..", "..HS.H", "H.HSSS", "HHHS..", "..HS..", "..HS.." }
	local REEF = { bub = mix(c3, rgb(255, 255, 255), 0.55), weed = hex(0x4AB874), weedLo = hex(0x2E8A5A),
		coral = { { P = hex(0xF08A6A), p = hex(0xC05A50) }, { P = hex(0xF07AB4), p = hex(0xB84A88) }, { P = hex(0xF8C05A), p = hex(0xC88A3A) } },
		shellP = { s = hex(0xFFE8D4), S = hex(0xE8B8A0) }, starP = { o = hex(0xF0A040), O = hex(0xC86A2A) } }
	local BUB5 = { ".bbb.", "bw..b", "b...b", ".bbb." }
	local CORAL = { "P.P.P", "PpPpP", ".PpP.", "..p.." }
	local SHELL = { "..s..", ".sSs.", "sSsSs" }
	local STARFISH = { "..o..", "ooOoo", ".o.o." }
	local GLOW = { dot = hex(0xB8FF6A), dim = mix(c1, hex(0x9AF04A), 0.35), moss = mix(c4, hex(0x4A6A3A), 0.4),
		-- no lime caps here: the Spore Berry fruit is a lime mushroom and must not hide among the deco
		caps = { { C = hex(0x5AC8E0), c = hex(0x2A8AA8), h = hex(0xC8F4FF) }, { C = hex(0xD86AC8), c = hex(0x9A3A90), h = hex(0xFFD0F4) },
			{ C = hex(0x9A86F0), c = hex(0x5E4AB0), h = hex(0xE0D8FF) } },
		s = hex(0xE8E0D0), S = hex(0xB0A898) }
	local MUSH = { ".CCC.", "ChCCc", "ccccc", "..sS.", "..sS." }
	local MUSH_S = { "ChC", "ccc", ".s." }
	local PEAK = { crack = mix(c4, OUT, 0.35), rockHi = mix(c3, rgb(255, 255, 255), 0.2), spark = hex(0xF8E848),
		P = { h = hex(0x9AA0B8), m = hex(0x7A8098), d = hex(0x5A6078) } }
	local ROCK = { ".hhm.", "hhmmd", "mmmdd", ".ddd." }
	local SWAMP = { reed = hex(0x2E4A2A), cat = hex(0x6A4A30), water = hex(0x24383A), waterLo = hex(0x1C2C2E),
		rim = hex(0x5A7A70), wisp = hex(0xD0FFE8), pad = { g = hex(0x5A9A4A), G = hex(0x3A7034) },
		tomb = { s = hex(0x8A9A90), S = hex(0x6A7A70), x = hex(0x46544C) } }
	local TOMB = { ".sss.", "sSSSs", "sSxSs", "sxxxs", "sSxSs", "sSSSs" }
	local PAD = { "gGg", "gg." }
	local CAVE = { glint = hex(0xC8F8FF),
		sets = { { W = hex(0xFFFFFF), h = hex(0xB8F4FF), m = hex(0x6AD4EE), d = hex(0x3A8AB8) },
			{ W = hex(0xFFFFFF), h = hex(0xD8C0FF), m = hex(0xA87AF0), d = hex(0x6A4AB8) },
			{ W = hex(0xFFFFFF), h = hex(0xFFC8F0), m = hex(0xF07AD0), d = hex(0xB04A98) } },
		rock = { h = mix(c3, rgb(255, 255, 255), 0.12), m = c4, d = mix(c4, OUT, 0.4) } }
	local SHARDS = {
		{ "....W....", "...hmd...", "...hmd.W.", ".W.hmdhmd", "hmdhmdhmd", "hmdhmdhmd", ".mdhmd.md" },
		{ "..W..", ".hmd.", ".hmdW", "Whmdd", "hdhmd" },
	}
	local SKY = { streak = rgb(255, 255, 255), cloud = rgb(255, 255, 255), shade = mix(c3, rgb(255, 255, 255), 0.5),
		shadow = mix(c1, c4, 0.6), bird = mix(c4, OUT, 0.45) }
	local CLOCK = { steelHi = hex(0xD8DCE4), steel = hex(0x9AA0AC), steelLo = hex(0x5E6470),
		sets = { { hex(0xFFE08A), hex(0xE8B04A), hex(0xA87A2A) }, { hex(0xD8DCE4), hex(0x9AA0AC), hex(0x5E6470) } },
		oil = mix(c1, OUT, 0.45) }
	local CANDY = { spr = { hex(0xFF5A7A), hex(0xFFE04A), hex(0x6CE0A0), hex(0x6AB8F8), rgb(255, 255, 255), hex(0xB07AF0) },
		red = hex(0xE83040), redLo = hex(0xB82030), white = rgb(255, 255, 255), whiteLo = hex(0xE8D8E0),
		gums = { { h = hex(0xFFB0C0), c = hex(0xF05A7A), d = hex(0xC03A5A), s = rgb(255, 255, 255) },
			{ h = hex(0xC8FFB0), c = hex(0x6CD86A), d = hex(0x3AA04A), s = rgb(255, 255, 255) },
			{ h = hex(0xFFF0A0), c = hex(0xF8C83A), d = hex(0xC8902A), s = rgb(255, 255, 255) } },
		wraps = { { w = hex(0xFFE04A), c = hex(0x6AB8F8), C = rgb(255, 255, 255) }, { w = hex(0x6CE0A0), c = hex(0xFF5A7A), C = rgb(255, 255, 255) } } }
	local GUM = { ".hc.", "hscc", "cccd" }
	local WRAP = { "w.ccc.w", "wwcCcww", "w.ccc.w" }
	local VOID = { dim = mix(c1, hex(0x8A6AC8), 0.4), star = hex(0xD8C0FF), crack = hex(0xE84AF0), crackHi = hex(0xFFD0FF),
		glow = hex(0xC84AF0), shadow = mix(c1, OUT, 0.5), swirl = mix(c1, hex(0xC84AF0), 0.5),
		P = { h = hex(0x7A5AB0), m = hex(0x4A3478), d = hex(0x2E2050), r = hex(0xE84AF0) } }
	local VSHARD = { "..h..", ".hmd.", "hmmdd", ".mdd.", "..r.." }
	local FORGE = { ember = hex(0xFF9A3A), emberLo = hex(0xC2401C), slag = mix(c4, OUT, 0.3), slagLo = mix(c4, OUT, 0.55),
		P = { y = hex(0xFFD84A), o = hex(0xFF7A2A), Y = hex(0xFFF0A0), W = rgb(255, 255, 255) },
		coal = { d = hex(0x3A2420), c = hex(0xFF6A1A), C = hex(0xFFC04A) } }
	local FLAME = { "..y..", ".yo..", ".yoo.", "oyYoo", "oYWYo", ".oYo." }
	local COAL = { "dcd", "cCc", "ddd" }
	local AUR = { frost = hex(0xC8E8F8), spark = hex(0xE0FFFF), P = { W = rgb(255, 255, 255), h = hex(0xC8F4FF), m = hex(0x8AD0F0), d = hex(0x5A90C8) } }
	local ICE = { ".W.", "hWm", "hmd", ".d." }
	local COS = { stars = { rgb(255, 255, 255), hex(0xFFE07A), hex(0xFFA8E0), hex(0x9AE0FF) }, dust = mix(c1, hex(0x9A8AE0), 0.35),
		gold = mix(c1, hex(0xFFE07A), 0.55),
	}
	for _ = 1, 260 do
		local x, y = r(A.x + 4, A.x + A.w - 6), r(A.y + 4, A.y + A.h - 6)
		local kind = mapDef.deco
		if kind == "flower" or kind == "petal" then
			if r() < 0.8 then
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, c4) -- tuft
			else
				local fc = ({ hex(0xFFFFFF), hex(0xFFE04A), hex(0xFF8AB0) })[r(1, 3)]
				put(x, y - 1, fc); put(x - 1, y, fc); put(x + 1, y, fc); put(x, y + 1, fc); put(x, y, hex(0xFFD23A))
			end
		elseif kind == "snow" then
			put(x, y, c4); put(x + 1, y, c4)
			if r() < 0.25 then put(x, y - 1, hex(0xFFFFFF)) end
		elseif kind == "ember" then
			if r() < 0.7 then put(x, y, c4); put(x + 1, y + 1, c4) else put(x, y, hex(0xFF7A2A)); put(x, y + 1, hex(0xC2401C)) end
		elseif kind == "crater" then
			if r() < 0.12 then
				local rr = r(3, 7)
				for dy = -rr, rr do
					for dx = -rr - 2, rr + 2 do
						local d = (dx / (rr + 2)) ^ 2 + (dy / rr) ^ 2
						if d < 1 then put(x + dx, y + dy, d > 0.6 and c4 or c2) end
					end
				end
			else
				put(x, y, c4)
			end
		elseif kind == "star" then
			local sc = ({ hex(0xFFFFFF), hex(0xBFA8FF), hex(0xFFE24A) })[r(1, 3)]
			put(x, y, sc)
			if r() < 0.2 then put(x - 1, y, sc); put(x + 1, y, sc); put(x, y - 1, sc); put(x, y + 1, sc) end
		elseif kind == "wisp" then
			local roll = r()
			if roll < 0.6 then
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, c4) -- dark grass tuft
				if r() < 0.25 then put(x + 1, y - 2, spirit.lo) end
			elseif roll < 0.84 then
				-- floating spirit light: shadow on the ground, dithered halo, bright core
				local S = spirit
				put(x, y + 6, S.shadow); put(x + 1, y + 6, S.shadow)
				for dy = -3, 4 do
					for dx = -3, 4 do
						local ddx, ddy = dx - 0.5, dy - 0.5
						if ddx * ddx + ddy * ddy <= 13 and (x + dx + y + dy) % 2 == 0 then put(x + dx, y + dy, S.halo) end
					end
				end
				put(x, y - 1, S.mid); put(x + 1, y - 1, S.mid); put(x - 1, y, S.mid); put(x + 2, y, S.lo)
				put(x - 1, y + 1, S.mid); put(x + 2, y + 1, S.lo); put(x, y + 2, S.lo); put(x + 1, y + 2, S.lo)
				put(x, y, S.core); put(x + 1, y, S.core); put(x, y + 1, S.core); put(x + 1, y + 1, S.mid)
				put(x - 1, y + 6, S.shadow); put(x + 2, y + 6, S.shadow)
			elseif roll < 0.96 then
				-- pale spirit flower
				local fc = (r() < 0.5) and spirit.core or hex(0xF5C8E8)
				put(x, y - 1, fc); put(x - 1, y, fc); put(x + 1, y, fc); put(x, y + 1, fc); put(x, y, spirit.mid)
			else
				-- stone lantern (anchored at its base), glowing window with a soft dithered glow
				local P = { o = OUT, s = spirit.stone, S = spirit.stoneLo, L = spirit.glow, w = WHITE_ }
				local lx0, ly0 = x - 4, y - 15
				for dy = -4, 4 do
					for dx = -6, 6 do
						if dx * dx + dy * dy * 2 <= 34 and (x + dx + y + dy) % 2 == 0 then put(x + dx, ly0 + 7 + dy, mix(c1, spirit.glow, 0.3)) end
					end
				end
				for ry, row in LANTERN do
					for rx = 1, #row do
						local ch = string.sub(row, rx, rx)
						if ch ~= "." then put(lx0 + rx - 1, ly0 + ry - 1, P[ch]) end
					end
				end
				for k = 5, 7 do put(x + k, y, spirit.shadow) end
				put(x + 5, y - 1, spirit.shadow)
			end
		elseif kind == "coin" then
			local roll = r()
			local P = palace
			if roll < 0.76 then
				put(x, y, c3)
				if r() < 0.3 then put(x, y, P.coinHi) end
			elseif roll < 0.86 then
				-- coin lying flat (5x3) with a dark rim
				for dx = -1, 1 do put(x + dx, y - 1, P.coinHi); put(x + dx, y + 1, P.coinLo) end
				put(x - 1, y, P.coin); put(x, y, P.coinHi); put(x + 1, y, P.coin)
				put(x - 2, y, P.rim); put(x + 2, y, P.rim)
				for dx = -1, 1 do put(x + dx, y - 2, P.rim); put(x + dx, y + 2, P.rim) end
				put(x - 2, y - 1, P.rim); put(x + 2, y - 1, P.rim); put(x - 2, y + 1, P.rim); put(x + 2, y + 1, P.rim)
			elseif roll < 0.89 then
				-- small stack of coins
				for k = 0, 2 do
					local yy = y - k * 2
					for dx = -2, 2 do put(x + dx, yy + 1, P.rim) end
					for dx = -1, 1 do put(x + dx, yy, (k == 2) and P.coinHi or P.coin) end
					put(x - 2, yy, P.rim); put(x + 2, yy, P.rim)
				end
				for dx = -1, 1 do put(x + dx, y - 5, P.rim) end
			elseif roll < 0.95 then
				-- loose gem: 3x3 diamond with a rim and a white glint
				local gc = P.gems[r(1, 3)]
				put(x, y - 2, P.rim); put(x - 2, y, P.rim); put(x + 2, y, P.rim); put(x, y + 2, P.rim)
				put(x - 1, y - 1, P.rim); put(x + 1, y - 1, P.rim); put(x - 1, y + 1, P.rim); put(x + 1, y + 1, P.rim)
				put(x, y - 1, WHITE_); put(x - 1, y, gc); put(x, y, gc); put(x + 1, y, mix(gc, OUT, 0.3)); put(x, y + 1, mix(gc, OUT, 0.3))
			else
				put(x, y, P.coinHi); put(x - 1, y, c3); put(x + 1, y, c3); put(x, y - 1, c3); put(x, y + 1, c3) -- twinkle
			end
		elseif kind == "bamboo" then
			local roll = r()
			local B = BAMBOO
			if roll < 0.5 then
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, c4) -- tuft
			elseif roll < 0.72 then
				-- fallen bamboo leaf: thin diagonal blade with a darker underside
				local lc = (r() < 0.25) and B.dry or B.leaf
				local dir = r() < 0.5 and 1 or -1
				for k = 0, 5 do put(x + k * dir, y + floor(k / 2), lc) end
				put(x + 2 * dir, y + 2, B.leafLo); put(x + 3 * dir, y + 2, B.leafLo)
			elseif roll < 0.82 then
				put(x, y, B.stone); put(x + 1, y, B.stone); put(x, y + 1, B.stoneLo); put(x + 1, y + 1, B.stoneLo); put(x + 2, y + 1, c4)
			elseif roll < 0.93 then
				-- young bamboo shoot (2px stalk, node rings, cut top) with a shadow and maybe a leaf
				local h = r(5, 9)
				for k = 1, 3 do put(x + 2 + k, y + 1 - floor(k / 2), B.shadow) end
				local rows = { "CC" }
				for i = #SHOOT - h + 2, #SHOOT do table.insert(rows, SHOOT[i]) end
				blob(x, y - h + 1, rows, B.P)
				if r() < 0.6 then put(x + 3, y - h + 3, B.leaf); put(x + 4, y - h + 2, B.leaf); put(x + 5, y - h + 2, B.leafLo) end
			else
				-- cluster of cut stumps
				for i = 0, r(1, 2) do
					local sx, sy = x + i * 5, y + (i % 2) * 2
					put(sx + 4, sy + 1, B.shadow); put(sx + 4, sy + 2, B.shadow)
					blob(sx, sy, STUMP, B.P)
				end
			end
		elseif kind == "sand" then
			local roll = r()
			local D = SAND
			if roll < 0.45 then
				put(x, y, c4)
			elseif roll < 0.62 then
				put(x, y, D.pebble); put(x + 1, y, D.pebble); put(x, y + 1, D.pebbleLo); put(x + 1, y + 1, D.pebbleLo); put(x + 2, y + 1, c4)
			elseif roll < 0.8 then
				put(x, y, D.grass); put(x + 2, y, D.grass); put(x + 1, y - 1, D.grassHi); put(x + 1, y, D.grass); put(x + 3, y - 1, D.grassHi)
			elseif roll < 0.85 then
				-- tiny cactus with a pink flower, shadow to the right
				for k = 0, 3 do put(x + 4 + k, y + 3, c4) end
				blob(x, y - 2, CACTUS, D.P)
			elseif roll < 0.89 then
				-- bleached shell
				put(x, y, D.shell); put(x + 1, y, D.shell); put(x - 1, y + 1, D.shellLo); put(x, y + 1, D.shell); put(x + 1, y + 1, D.shell)
				put(x + 2, y + 1, D.shellLo); put(x, y + 2, c4); put(x + 1, y + 2, c4)
			end
		elseif kind == "bubble" then
			local roll = r()
			local U = REEF
			if roll < 0.4 then
				put(x, y, c4)
			elseif roll < 0.55 then
				-- bubble rings, big and small, rising in a little column
				if r() < 0.4 then
					for ry, row in BUB5 do
						for rx = 1, #row do
							local ch = string.sub(row, rx, rx)
							if ch == "b" then put(x + rx - 1, y + ry - 1, U.bub) elseif ch == "w" then put(x + rx - 1, y + ry - 1, rgb(255, 255, 255)) end
						end
					end
					put(x + 4, y - 3, U.bub); put(x + 3, y - 6, U.bub)
				else
					put(x, y - 1, U.bub); put(x - 1, y, U.bub); put(x + 1, y, U.bub); put(x, y + 1, U.bub)
				end
			elseif roll < 0.66 then
				-- seaweed strand swaying
				local h = r(6, 10)
				for k = 0, h do
					local xx = x + floor(math.sin(k * 0.8) * 1.3 + 0.5)
					put(xx, y - k, k < h / 2 and U.weedLo or U.weed)
				end
			elseif roll < 0.72 then
				local cc = U.coral[r(1, 3)]
				blob(x - 2, y - 3, CORAL, cc)
			elseif roll < 0.76 then
				blob(x - 2, y - 2, SHELL, U.shellP)
			elseif roll < 0.78 then
				blob(x - 2, y - 1, STARFISH, U.starP)
			end
		elseif kind == "spore" then
			local roll = r()
			local G = GLOW
			if roll < 0.42 then
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, c4)
			elseif roll < 0.56 then
				put(x, y, G.dot) -- glowing spore
			elseif roll < 0.7 then
				put(x, y, G.dim)
			elseif roll < 0.84 then
				-- glowing mushroom with a soft halo (mostly small ones)
				local cap = G.caps[r(1, 3)]
				if r() < 0.3 then
					halo(x + 2, y - 2, 5, cap.C, 0.3)
					blob(x, y - 4, MUSH, { C = cap.C, c = cap.c, h = cap.h, s = G.s, S = G.S })
				else
					halo(x + 1, y - 1, 4, cap.C, 0.3)
					blob(x, y - 2, MUSH_S, { C = cap.C, c = cap.c, h = cap.h, s = G.s, S = G.S })
				end
			elseif roll < 0.88 then
				-- cluster: one big, two small
				local cap = G.caps[r(1, 3)]
				local P = { C = cap.C, c = cap.c, h = cap.h, s = G.s, S = G.S }
				halo(x + 3, y - 2, 6, cap.C, 0.3)
				blob(x, y - 4, MUSH, P)
				blob(x + 6, y - 1, MUSH_S, P)
				blob(x - 3, y, MUSH_S, P)
			else
				put(x, y, G.moss); put(x + 1, y, G.moss); put(x + 1, y + 1, G.moss); put(x - 1, y + 1, G.moss)
			end
		elseif kind == "spark" then
			local roll = r()
			local K = PEAK
			if roll < 0.36 then
				put(x, y, c4)
				if r() < 0.5 then put(x - 1, y - 1, K.rockHi) end
			elseif roll < 0.54 then
				-- jagged rock crack with a lit lower lip
				local cx, cy = x, y
				for _ = 1, r(5, 11) do
					put(cx, cy, K.crack); put(cx, cy + 1, K.rockHi)
					cx += 1
					cy += r(-1, 1)
				end
			elseif roll < 0.64 then
				put(x + 5, y + 2, c4); put(x + 5, y + 1, c4)
				blob(x, y - 1, ROCK, K.P)
			elseif roll < 0.73 then
				-- static spark
				halo(x, y, 3, K.spark, 0.25)
				put(x, y, rgb(255, 255, 255)); put(x - 1, y, K.spark); put(x + 1, y, K.spark); put(x, y - 1, K.spark); put(x, y + 1, K.spark)
			elseif roll < 0.79 then
				-- scorch mark where lightning struck
				for dy = -3, 3 do
					for dx = -4, 4 do
						if (dx / 4.5) ^ 2 + (dy / 3.3) ^ 2 <= 1 and (x + dx + y + dy) % 2 == 0 then tint(x + dx, y + dy, OUT, 0.4) end
					end
				end
				put(x, y, K.spark); put(x + 1, y + 1, K.spark); put(x - 1, y + 1, rgb(255, 255, 255))
			else
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, c4)
			end
		elseif kind == "mist" then
			local roll = r()
			local M = SWAMP
			if roll < 0.48 then
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, c4)
			elseif roll < 0.62 then
				-- reeds / cattails
				for i = 0, r(1, 2) do
					local rx, h = x + i * 2, r(4, 7)
					for k = 0, h - 1 do put(rx, y - k, M.reed) end
					put(rx, y - h, M.cat); put(rx, y - h - 1, M.cat); put(rx, y - h - 2, M.reed)
				end
			elseif roll < 0.68 then
				-- puddle with a lighter rim, sometimes a lily pad on it
				local rx, ry = r(4, 7), r(2, 3)
				for dy = -ry, ry do
					for dx = -rx, rx do
						local d = (dx / rx) ^ 2 + (dy / ry) ^ 2
						if d <= 1 then put(x + dx, y + dy, (d > 0.55 and dy < 0) and M.rim or (dy > 0 and M.waterLo or M.water)) end
					end
				end
				if r() < 0.6 then blob(x - 1, y - 1, PAD, M.pad) end
			elseif roll < 0.74 then
				halo(x, y, 3, M.wisp, 0.25)
				put(x, y, M.wisp); put(x + 1, y, M.wisp); put(x, y - 1, M.wisp)
			elseif roll < 0.765 then
				put(x + 5, y + 5, c4); put(x + 5, y + 4, c4)
				blob(x, y, TOMB, M.tomb)
			else
				put(x, y, c2)
			end
		elseif kind == "crystal" then
			local roll = r()
			local C = CAVE
			if roll < 0.42 then
				put(x, y, c4)
			elseif roll < 0.54 then
				put(x, y, C.glint)
			elseif roll < 0.57 then
				put(x, y, rgb(255, 255, 255)); put(x - 1, y, C.glint); put(x + 1, y, C.glint); put(x, y - 1, C.glint); put(x, y + 1, C.glint)
			elseif roll < 0.68 then
				-- crystal cluster glowing on the ground
				local P = C.sets[r(1, 3)]
				local sh = SHARDS[r() < 0.45 and 1 or 2]
				local w = #sh[1]
				halo(x + floor(w / 2), y + #sh - 2, 6, P.m, 0.3)
				for k = 0, w do put(x + k + 1, y + #sh, c4) end
				blob(x, y, sh, P)
			elseif roll < 0.73 then
				blob(x, y, ROCK, C.rock)
			else
				put(x, y, c4); put(x + 1, y + 1, c4)
			end
		elseif kind == "cloud" then
			local roll = r()
			local S = SKY
			if roll < 0.3 then
				put(x, y, c3)
			elseif roll < 0.46 then
				-- wind streak
				local len = r(4, 9)
				for k = 0, len - 1 do put(x + k, y, k < len - 2 and S.streak or c3) end
			elseif roll < 0.55 then
				-- small cloud puff: three overlapping discs, white top, pale bottom, dithered shadow under it
				local puffs = { { 0, 0, 3 }, { 4, -2, 3.5 }, { 8, 0, 3 } }
				for dy = 2, 5 do
					for dx = -2, 10 do
						if (x + dx + y + dy) % 2 == 0 and dy <= 4 then tint(x + dx + 1, y + dy + 2, S.shadow, 0.5) end
					end
				end
				for dy = -6, 3 do
					for dx = -3, 11 do
						for _, p in puffs do
							if (dx - p[1]) ^ 2 + (dy - p[2]) ^ 2 <= p[3] * p[3] then
								put(x + dx, y + dy, dy >= 2 and S.shade or S.cloud)
								break
							end
						end
					end
				end
			elseif roll < 0.61 then
				put(x, y, rgb(255, 255, 255)); put(x - 1, y, S.streak); put(x + 1, y, c3); put(x, y - 1, c3); put(x, y + 1, c3)
			elseif roll < 0.63 then
				-- far bird (gull)
				put(x - 2, y - 1, S.bird); put(x - 1, y, S.bird); put(x, y - 1, S.bird); put(x + 1, y, S.bird); put(x + 2, y - 1, S.bird)
			end
		elseif kind == "gear" then
			local roll = r()
			local G = CLOCK
			if roll < 0.32 then
				put(x, y, c4)
			elseif roll < 0.42 then
				-- bolt head
				put(x, y, G.steelHi); put(x + 1, y, G.steel); put(x, y + 1, G.steel); put(x + 1, y + 1, G.steelLo); put(x + 2, y + 1, c4)
			elseif roll < 0.46 then
				-- loose cog: outline ring, toothed body lit top-left, dark axle hole
				local R = r(2, 3)
				local col = G.sets[r(1, 2)]
				for pass = 1, 2 do
					for dy = -R - 2, R + 2 do
						for dx = -R - 2, R + 2 do
							local d = math.sqrt(dx * dx + dy * dy)
							local a = math.atan2(dy, dx) + 0.3
							local rr = R + ((math.cos(a * 7) > 0.25) and 1 or 0)
							if pass == 1 and d <= rr + 1.1 then put(x + dx, y + dy, OUT)
							elseif pass == 2 and d <= rr + 0.2 and d > 1.3 then
								put(x + dx, y + dy, (dx + dy < -1) and col[1] or ((dx + dy > 1) and col[3] or col[2]))
							end
						end
					end
				end
			elseif roll < 0.55 then
				-- oil stain
				for dy = -2, 2 do
					for dx = -5, 5 do
						if (dx / 5.2) ^ 2 + (dy / 2.4) ^ 2 <= 1 and (x + dx + y + dy) % 2 == 0 then put(x + dx, y + dy, G.oil) end
					end
				end
			elseif roll < 0.6 then
				put(x, y, c4); put(x + 1, y, c4); put(x + 2, y + 1, c4) -- scratch
			end
		elseif kind == "candy" then
			local roll = r()
			local Cd = CANDY
			if roll < 0.3 then
				-- sprinkle
				local sc = Cd.spr[r(1, #Cd.spr)]
				local d = r(1, 3)
				put(x, y, sc)
				if d == 1 then put(x + 1, y, sc) elseif d == 2 then put(x, y + 1, sc) else put(x + 1, y + 1, sc) end
			elseif roll < 0.52 then
				put(x, y, c4)
			elseif roll < 0.57 then
				-- peppermint swirl
				for dy = -4, 4 do
					for dx = -4, 4 do
						local d = math.sqrt(dx * dx + dy * dy)
						if d <= 3.4 and d > 2.6 then put(x + dx, y + dy, OUT)
						elseif d <= 2.6 then
							local a = math.atan2(dy, dx) + d * 0.8
							local red = floor((a + math.pi) / (math.pi / 3)) % 2 == 0
							put(x + dx, y + dy, red and ((dx + dy > 1) and Cd.redLo or Cd.red) or ((dx + dy > 1) and Cd.whiteLo or Cd.white))
						end
					end
				end
			elseif roll < 0.62 then
				blob(x - 2, y - 1, GUM, Cd.gums[r(1, 3)])
			elseif roll < 0.65 then
				blob(x - 3, y - 1, WRAP, Cd.wraps[r(1, 2)])
			elseif roll < 0.7 then
				put(x, y, c3)
			end
		elseif kind == "void" then
			local roll = r()
			local V = VOID
			if roll < 0.4 then
				put(x, y, V.dim)
			elseif roll < 0.46 then
				put(x, y, V.star)
			elseif roll < 0.55 then
				-- glowing rift crack
				local cx, cy = x, y
				local dir = r() < 0.5 and 1 or -1
				for k = 1, r(5, 12) do
					halo(cx, cy, 1, V.glow, 0.35)
					put(cx, cy, k % 3 == 0 and V.crackHi or V.crack)
					cx += r(0, 1) * dir
					cy += 1
				end
			elseif roll < 0.61 then
				-- floating shard with its shadow below
				for dx = -2, 2 do
					if (x + dx) % 2 == 0 then put(x + dx, y + 8, V.shadow) end
				end
				put(x - 1, y + 8, V.shadow); put(x + 1, y + 8, V.shadow)
				blob(x - 2, y - 2, VSHARD, V.P)
			elseif roll < 0.63 then
				-- tiny void swirl
				for k = 0, 16 do
					local a, rr = k * 0.7, k * 0.32
					put(x + floor(math.cos(a) * rr + 0.5), y + floor(math.sin(a) * rr * 0.8 + 0.5), k < 8 and V.swirl or V.dim)
				end
			else
				put(x, y, c3)
			end
		elseif kind == "flame" then
			local roll = r()
			local F = FORGE
			if roll < 0.3 then
				put(x, y, c4)
			elseif roll < 0.46 then
				put(x, y, F.ember)
				if r() < 0.5 then put(x, y + 1, F.emberLo) end
			elseif roll < 0.51 then
				-- small flame licking up from a seam
				halo(x + 2, y + 3, 4, F.P.o, 0.25)
				for ry, row in FLAME do
					for rx = 1, #row do
						local ch = string.sub(row, rx, rx)
						if ch ~= "." then put(x + rx - 1, y + ry - 1, F.P[ch]) end
					end
				end
			elseif roll < 0.56 then
				halo(x + 1, y + 1, 3, F.coal.c, 0.25)
				blob(x, y, COAL, F.coal)
			elseif roll < 0.62 then
				put(x, y, F.slag); put(x + 1, y, F.slag); put(x + 1, y + 1, F.slagLo)
			end
		elseif kind == "aurora" then
			local roll = r()
			local Au = AUR
			if roll < 0.4 then
				put(x, y, c4); put(x + 2, y, c4); put(x + 1, y - 1, Au.frost) -- frosted tuft
			elseif roll < 0.55 then
				put(x, y, Au.spark)
			elseif roll < 0.6 then
				put(x, y, rgb(255, 255, 255)); put(x - 1, y, Au.frost); put(x + 1, y, Au.frost); put(x, y - 1, Au.frost); put(x, y + 1, Au.frost)
			elseif roll < 0.65 then
				put(x + 3, y + 3, c4); put(x + 3, y + 2, c4)
				blob(x, y, ICE, Au.P)
			else
				put(x, y, c3)
			end
		elseif kind == "cosmos" then
			local roll = r()
			local Co = COS
			if roll < 0.32 then
				put(x, y, Co.stars[r(1, 4)])
			elseif roll < 0.44 then
				put(x, y, Co.dust)
			elseif roll < 0.49 then
				-- bright four-point star
				local sc = Co.stars[r(1, 4)]
				halo(x, y, 3, sc, 0.22)
				put(x, y, rgb(255, 255, 255))
				put(x - 1, y, sc); put(x + 1, y, sc); put(x, y - 1, sc); put(x, y + 1, sc)
				put(x - 2, y, mix(sc, c1, 0.4)); put(x + 2, y, mix(sc, c1, 0.4)); put(x, y - 2, mix(sc, c1, 0.4)); put(x, y + 2, mix(sc, c1, 0.4))
			elseif roll < 0.51 then
				-- comet: bright head with a fading tail (no ringed planets: they would look like the Infinity Fruit)
				local dx = r() < 0.5 and 1 or -1
				halo(x, y, 2, Co.stars[4], 0.25)
				put(x, y, rgb(255, 255, 255)); put(x + dx, y, Co.stars[4]); put(x, y + 1, Co.stars[4])
				for k = 1, 7 do
					put(x - dx * k, y - floor(k / 2), k < 4 and Co.stars[4] or Co.dust)
				end
			elseif roll < 0.525 then
				-- spiral galaxy
				for arm = 0, 1 do
					for k = 0, 12 do
						local a, rr = k * 0.55 + arm * math.pi, k * 0.4
						put(x + floor(math.cos(a) * rr + 0.5), y + floor(math.sin(a) * rr * 0.6 + 0.5), k < 4 and Co.stars[2] or Co.dust)
					end
				end
				put(x, y, rgb(255, 255, 255))
			elseif roll < 0.58 then
				put(x, y, Co.gold)
			end
		end
	end
	-- hedge: everything outside the rounded arena, with a bumpy inner edge of round leaves
	local bumps = {}
	local step = 9
	for x = A.x, A.x + A.w, step do
		table.insert(bumps, { x + r(-1, 1), A.y + r(-1, 1) })
		table.insert(bumps, { x + r(-1, 1), A.y + A.h - 1 + r(-1, 1) })
	end
	for y = A.y, A.y + A.h, step do
		table.insert(bumps, { A.x + r(-1, 1), y + r(-1, 1) })
		table.insert(bumps, { A.x + A.w - 1 + r(-1, 1), y + r(-1, 1) })
	end
	local bumpR = 6
	local function inBump(x, y)
		for _, p in bumps do
			if (x - p[1]) ^ 2 + (y - p[2]) ^ 2 <= bumpR * bumpR then return p end
		end
		return nil
	end
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local inside = inArena(x, y, 0)
			local nearEdge = not inArena(x, y, 8) and inArena(x, y, -8)
			local bump = nearEdge and inBump(x, y) or nil
			if not inside or bump then
				local col = hedge
				if bump then
					-- leaf ball shading: light top-left, dark bottom-right
					local dx, dy = x - bump[1], y - bump[2]
					if dx + dy > 4 then col = hedgeDark elseif dx + dy < -5 then col = hedgeLight end
				else
					local n = ((x * 13 + y * 7) % 11)
					if n == 0 then col = hedgeLight elseif n == 5 then col = hedgeDark end
				end
				bwrite(b, (y * W + x) * 4, col)
			end
		end
	end
	-- outline where hedge meets ground (1px dark), and a soft shadow row on the ground below the hedge
	local isHedge = buffer.create(W * H)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local inside = inArena(x, y, 0)
			local nearEdge = not inArena(x, y, 8) and inArena(x, y, -8)
			if not inside or (nearEdge and inBump(x, y)) then buffer.writeu8(isHedge, y * W + x, 1) end
		end
	end
	local function hedgeAt(x, y)
		if x < 0 or y < 0 or x >= W or y >= H then return true end
		return buffer.readu8(isHedge, y * W + x) == 1
	end
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			if not hedgeAt(x, y) then
				if hedgeAt(x - 1, y) or hedgeAt(x + 1, y) or hedgeAt(x, y - 1) or hedgeAt(x, y + 1) then
					bwrite(b, (y * W + x) * 4, OUT)
				elseif hedgeAt(x, y - 2) or hedgeAt(x, y - 3) then
					local p = bread(b, (y * W + x) * 4)
					bwrite(b, (y * W + x) * 4, mix(p, OUT, 0.25))
				end
			end
		end
	end
	fieldCache[mapIndex] = b
	return b
end

-- shop wall: vertical wood planks with seams, nails and a darker floor strip.
-- P = palette; the default palette must keep Art.wall() byte-identical to the original wall.
local WOOD_WALL = {
	tones = { 0xB9814E, 0xAE7646, 0xC48C58, 0xA66F42 }, seam = 0x6E4326, grain = 0x9A6038,
	nailA = 0x4A3020, nailB = 0xD8B080, floorLine = 0x8A5A34, floor = 0x5E3B22, floorSpeck = 0x4E301C,
}
local DARK_WALL = {
	tones = { 0x4E3428, 0x48302A, 0x56392C, 0x422B24 }, seam = 0x22141A, grain = 0x3A241E,
	nailA = 0x1A1014, nailB = 0x9A8270, floorLine = 0x4A3024, floor = 0x2C1C16, floorSpeck = 0x22141A,
}
local function plankWall(P)
	local b = buffer.create(W * H * 4)
	local r = rng(4242)
	local tones = {}
	for i, c in P.tones do tones[i] = hex(c) end
	local plankW = 20
	local plankTone = {}
	for i = 0, W / plankW + 1 do plankTone[i] = tones[r(1, #tones)] end
	local seam = hex(P.seam)
	local grainDark = hex(P.grain)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local pi = floor(x / plankW)
			local lx = x % plankW
			local col = plankTone[pi]
			if lx == 0 then col = seam
			elseif lx == 1 then col = mix(col, rgb(255, 255, 255), 0.12)
			elseif lx == plankW - 1 then col = mix(col, seam, 0.4) end
			-- grain: wavy dark lines per plank
			local gx = (lx * 7 + floor(math.sin((y + pi * 31) / 9) * 2)) % 9
			if lx > 2 and lx < plankW - 2 and gx == 0 and ((y + pi * 5) % 23) < 15 then col = mix(col, grainDark, 0.55) end
			-- horizontal plank breaks
			if (y + pi * 47) % 97 == 0 and lx > 0 then col = seam end
			bwrite(b, (y * W + x) * 4, col)
		end
	end
	-- nails at plank ends
	for pi = 0, W / plankW do
		for _, yy in { 6, H - 30 } do
			local x = pi * plankW + 4
			if x < W - 1 then
				bwrite(b, (yy * W + x) * 4, hex(P.nailA))
				bwrite(b, (yy * W + x + 1) * 4, hex(P.nailB))
			end
		end
	end
	-- floor strip
	for y = H - 16, H - 1 do
		for x = 0, W - 1 do
			local col = (y == H - 16) and OUT or ((y == H - 15) and hex(P.floorLine) or hex(P.floor))
			if y > H - 15 and (x + floor(y / 3) * 7) % 37 == 0 then col = hex(P.floorSpeck) end
			bwrite(b, (y * W + x) * 4, col)
		end
	end
	return b
end

-- bamboo wall: vertical stalks (lit from the left) with node rings, a few leaves, tatami floor
local function bambooWall()
	local b = buffer.create(W * H * 4)
	local r = rng(777)
	local gap = hex(0x2A3420)
	local C = { hex(0x3E4E26), hex(0xE2EA92), hex(0xC0D262), hex(0x9CB44A), hex(0x7A9638), hex(0x5A7430) }
	local nodeDark, nodeLight = hex(0x52692C), hex(0xEEF2A8)
	for i = 0, W * H - 1 do bwrite(b, i * 4, gap) end
	local x0 = -3
	while x0 < W do
		local sw = r(11, 15)
		local nodeOff, nodeStep = r(0, 30), r(30, 40)
		for lx = 0, sw - 1 do
			local x = x0 + lx
			if x >= 0 and x < W then
				local col
				if lx == 0 then col = C[1]
				elseif lx == 1 then col = C[2]
				elseif lx <= 3 then col = C[3]
				elseif lx >= sw - 1 then col = C[6]
				elseif lx >= sw - 3 then col = C[5]
				else col = C[4] end
				for y = 0, H - 17 do
					local c = col
					local ny = (y + nodeOff) % nodeStep
					if lx > 0 and lx < sw - 1 then
						if ny == 0 then c = nodeDark
						elseif ny == 1 then c = (lx < sw - 3) and nodeLight or C[4]
						elseif ny == nodeStep - 1 then c = mix(col, nodeDark, 0.5) end
					end
					bwrite(b, (y * W + x) * 4, c)
				end
			end
		end
		-- node bulge into the gap + an occasional leaf
		for y = 0, H - 17 do
			if (y + nodeOff) % nodeStep == 0 then
				for _, x in { x0 - 1, x0 + sw } do
					if x >= 0 and x < W then bwrite(b, (y * W + x) * 4, C[1]) end
				end
				if r() < 0.22 then
					local dir = r() < 0.5 and -1 or 1
					local lxs = dir < 0 and x0 - 1 or x0 + sw
					local leaf, leafD = hex(0x5CB83A), hex(0x3E8A2E)
					for k = 0, 6 do
						local lx, ly = lxs + dir * k, y + 1 + floor(k / 2)
						if lx >= 0 and lx < W and ly < H - 16 then
							bwrite(b, (ly * W + lx) * 4, leaf)
							if ly + 1 < H - 16 and k > 0 and k < 6 then bwrite(b, ((ly + 1) * W + lx) * 4, leafD) end
						end
					end
				end
			end
		end
		x0 += sw + r(1, 2)
	end
	-- tatami floor
	for y = H - 16, H - 1 do
		for x = 0, W - 1 do
			local col = (y == H - 16) and OUT or ((y == H - 15) and hex(0xB8A862) or hex(0x948A4E))
			if y > H - 15 and (y % 3 == 0) then col = hex(0x847A42) end
			if x % 96 == 0 and y > H - 15 then col = hex(0x3E5A2E) end
			bwrite(b, (y * W + x) * 4, col)
		end
	end
	return b
end

-- marble wall: white / grey slabs in a brick bond with grey veins, dark marble floor
local function marbleWall()
	local b = buffer.create(W * H * 4)
	local r = rng(9001)
	local tones = { hex(0xE8E6EE), hex(0xE0DEE8), hex(0xF0EEF4) }
	local cloud = hex(0xD2D0DC)
	local seam, seamHi = hex(0x9894AC), hex(0xFFFFFF)
	local SW, SH = 60, 45
	local slabTone = {}
	for i = 0, 200 do slabTone[i] = tones[r(1, #tones)] end
	-- value-noise clouds
	local lattice = {}
	for gy = 0, H / 16 + 1 do
		lattice[gy] = {}
		for gx = 0, W / 16 + 1 do lattice[gy][gx] = r() end
	end
	for y = 0, H - 17 do
		local row = floor(y / SH)
		local off = (row % 2) * 30
		for x = 0, W - 1 do
			local sx = floor((x + off) / SW)
			local lx, ly = (x + off) % SW, y % SH
			local col = slabTone[(row * 13 + sx) % 200]
			local gx, gy = floor(x / 16), floor(y / 16)
			local fx, fy = (x % 16) / 16, (y % 16) / 16
			local a = lattice[gy][gx] * (1 - fx) + lattice[gy][gx + 1] * fx
			local bb = lattice[gy + 1][gx] * (1 - fx) + lattice[gy + 1][gx + 1] * fx
			local v = a * (1 - fy) + bb * fy
			if v > 0.6 and Canvas.visible(x, y, (v - 0.6) * 3) then col = cloud end
			if lx == 0 or ly == 0 then col = seam
			elseif lx == 1 or ly == 1 then col = seamHi
			elseif lx == SW - 1 or ly == SH - 1 then col = mix(col, seam, 0.35) end
			bwrite(b, (y * W + x) * 4, col)
		end
	end
	-- veins: wandering lines, darker core on some steps
	local vein, veinD = hex(0xB0ACC2), hex(0x8C88A2)
	for _ = 1, 16 do
		local x, y = r(0, W - 1), r(0, H - 17)
		local a = r() * math.pi * 2
		for step = 1, r(80, 180) do
			a += (r() - 0.5) * 0.7
			x += math.cos(a) * 0.9
			y += math.sin(a) * 0.6
			local px, py = floor(x), floor(y)
			if px >= 0 and px < W and py >= 0 and py < H - 16 then
				local cur = bread(b, (py * W + px) * 4)
				if cur ~= seam and cur ~= seamHi then
					bwrite(b, (py * W + px) * 4, (step % 7 < 2) and veinD or vein)
				end
			end
		end
	end
	-- dark marble floor
	for y = H - 16, H - 1 do
		for x = 0, W - 1 do
			local col = (y == H - 16) and OUT or ((y == H - 15) and hex(0x8A86A0) or hex(0x48445A))
			if y > H - 15 and (x * 3 + y * 7) % 41 == 0 then col = hex(0x6A6680) end
			if y > H - 15 and x % 80 == 0 then col = hex(0x34303F) end
			bwrite(b, (y * W + x) * 4, col)
		end
	end
	return b
end

local wallCache: { [string]: buffer } = {}
function Art.wall(theme: string?)
	local key = theme or "default"
	local b = wallCache[key]
	if b then return b end
	if key == "dark" then b = plankWall(DARK_WALL)
	elseif key == "bamboo" then b = bambooWall()
	elseif key == "marble" then b = marbleWall()
	elseif key ~= "default" then return Art.wall("default")
	else b = plankWall(WOOD_WALL) end
	wallCache[key] = b
	return b
end

-- generic dark backdrop with subtle diagonal stripes (menus, skill tree)
local darkCache = {}
function Art.backdrop(base: number)
	if darkCache[base] then return darkCache[base] end
	local b = buffer.create(W * H * 4)
	local c1 = hex(base)
	local c2 = mix(c1, rgb(255, 255, 255), 0.06)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			bwrite(b, (y * W + x) * 4, ((x + y) % 24 < 12) and c1 or c2)
		end
	end
	darkCache[base] = b
	return b
end

------------------------------------------------------------------ premium cosmetics (CONTRACT.md "Art API for cosmetics")
-- Everything returns cached sprites / precomputed packed colors: safe to call every frame.
local WHITE = rgb(255, 255, 255)

local function hsv(h: number, s: number, v: number): number
	h = h % 1
	local i = floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	local r, g, b
	i = i % 6
	if i == 0 then r, g, b = v, t, p
	elseif i == 1 then r, g, b = q, v, p
	elseif i == 2 then r, g, b = p, v, t
	elseif i == 3 then r, g, b = p, q, v
	elseif i == 4 then r, g, b = t, p, v
	else r, g, b = v, p, q end
	return rgb(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end
local function toHsv(c: number): (number, number, number)
	local r, g, b = Canvas.unpack(c)
	r, g, b = r / 255, g / 255, b / 255
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
		h /= 6
	end
	return h, (mx > 0 and d / mx or 0), mx
end

-- samurai skins: "samurai_<frame>_<skin>" are full frames from tools/art.py (own head, palette, tail/cape/crown)
local samCache: { [string]: { [string]: any } } = {}
function Art.samurai(frame: string, skin: string?)
	if skin == nil or skin == "default" then return Art.get(frame) end
	local t = samCache[skin]
	if not t then
		t = {}
		samCache[skin] = t
	end
	local s = t[frame]
	if s then return s end
	local name = frame .. "_" .. skin
	s = if Sprites.sprites[name] then Art.get(name) else Art.get(frame)
	t[frame] = s
	return s
end

-- slash arc colors: main (outer arc), accent (inner arc / sparks)
local SLASH = {
	default = { WHITE, hex(0xBFE8FF) },
	fire = { hex(0xFFA03A), hex(0xFFE45A) },
	ice = { hex(0x7FE4FF), WHITE },
}
local RAINBOW_N = 24
local RAINBOW_M, RAINBOW_A = {}, {}
for i = 0, RAINBOW_N - 1 do
	RAINBOW_M[i] = hsv(i / RAINBOW_N, 0.62, 1)
	RAINBOW_A[i] = hsv(i / RAINBOW_N + 0.12, 0.32, 1)
end
function Art.slash(skin: string?, t: number?): (number, number)
	if skin == "rainbow" then
		local i = floor((t or 0) * 1.5 * RAINBOW_N) % RAINBOW_N
		return RAINBOW_M[i], RAINBOW_A[i]
	end
	local c = SLASH[skin or "default"] or SLASH.default
	return c[1], c[2]
end

-- juice splash / particle color; n = any int (particle index, splash id...) for variety
local juiceBase: { [number]: number } = {}
local juiceNeon: { [number]: number } = {}
local GOLD_JUICE = { GOLD[3], GOLD[4], GOLD[5], GOLD[4], GOLD[2] }
local CONFETTI = { hex(0xFF5A7A), hex(0xFFB03A), hex(0xFFE84A), hex(0x6CE06A), hex(0x4AB8F0), hex(0x9A6AF0), hex(0xFF8AD8) }
function Art.juice(juiceHex: number, skin: string?, n: number?): number
	if skin == "gold" then return GOLD_JUICE[floor(n or 0) % #GOLD_JUICE + 1] end
	if skin == "confetti" then return CONFETTI[floor(n or 0) % #CONFETTI + 1] end
	if skin == "neon" then
		local c = juiceNeon[juiceHex]
		if not c then
			local h, s = toHsv(hex(juiceHex))
			c = if s < 0.15 then hsv(0.5, 0.3, 1) else hsv(h, math.max(s, 0.9), 1)
			juiceNeon[juiceHex] = c
		end
		return c
	end
	local c = juiceBase[juiceHex]
	if not c then
		c = hex(juiceHex)
		juiceBase[juiceHex] = c
	end
	return c
end

-- bottle skins (glow is 9x12: the 7x10 bottle plus a 1px dithered halo; draw it centered)
local glowCache: { [number]: any } = {}
local function glowBottle(juiceHex: number)
	local s = glowCache[juiceHex]
	if s then return s end
	local j = Art.juice(juiceHex, "neon", 0)
	local jd, jl = mix(j, OUT, 0.25), mix(j, WHITE, 0.55)
	local base = Art.map("bottle", "glow" .. juiceHex, function(p)
		if p == KEY then return j elseif p == KEY_DARK then return jd elseif p == KEY_LIGHT then return jl end
		return p
	end)
	local bw, bh = base.w, base.h
	local w, h = bw + 2, bh + 2
	local px = buffer.create(w * h * 4)
	local halo = mix(j, WHITE, 0.3)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local sx, sy = x - 1, y - 1
			local p = (sx >= 0 and sy >= 0 and sx < bw and sy < bh) and bread(base.px, (sy * bw + sx) * 4) or 0
			if p ~= 0 then
				bwrite(px, (y * w + x) * 4, p)
			elseif (x + y) % 2 == 0 then
				local near = false
				for dy = -1, 1 do
					for dx = -1, 1 do
						local nx, ny = sx + dx, sy + dy
						if nx >= 0 and ny >= 0 and nx < bw and ny < bh and bread(base.px, (ny * bw + nx) * 4) ~= 0 then near = true end
					end
				end
				if near then bwrite(px, (y * w + x) * 4, halo) end
			end
		end
	end
	s = { w = w, h = h, px = px }
	glowCache[juiceHex] = s
	return s
end
function Art.bottleSkin(juiceHex: number, skin: string?)
	if skin == "glass" then return Art.bottle(juiceHex, "bottle_glass") end
	if skin == "gold" then return Art.bottle(juiceHex, "bottle_gold") end
	if skin == "glow" then return glowBottle(juiceHex) end
	return Art.bottle(juiceHex)
end

-- pachinko board colors. default = what Shop bakes today: back 0x3B2518, frame = WOOD panel 0x7A4E2E,
-- frameHi = panel highlight, frameLo = the inner border mix(WOOD, OUTLINE, 0.5), peg = the faint dot grid
-- 2026-12-08: the board became the juice stand street (CONTRACT "Juice stand replaces the pachinko board").
-- Street fields (packed colors, plus a few flags) are read by Street.colors(theme); hex values listed here.
-- Flags: stars/moon (night sky), bamboo (grove + bamboo fence), plaster (white stone wall instead of planks),
-- flag (flagstone street), glow (blend strength of the halo around lit lanterns, 0 = none).
local STREET = {
	default = {
		sky1 = 0x6CBCEB, sky2 = 0xCDEFF7, cloud = 0xFFFFFF, cloudLo = 0xB8E2F2, hill = 0x7FB878, hillHi = 0xA2D29A,
		grass = 0x9CC48E, fence = 0xA88660, fenceLine = 0x8A6A48, fenceTop = 0x6A4A30,
		wall1 = 0xEADCB8, wall2 = 0xE2CFA6, wall3 = 0xEFE3C4, roof1 = 0x45465E, roof2 = 0x5A3E3E, roof3 = 0x3E4E5E,
		beam = 0x5A3A2A, window = 0x8A6A4A, lattice = 0x5A3A2A, door = 0x3A2620, doorNoren = 0x2E4A8A,
		doorNorenLo = 0x1E2E5A, doorMark = 0xFFFFFF,
		ground = 0xC9A16C, groundEdge = 0xA88050, speck = 0xB48C5A, stone = 0xA08868, stoneHi = 0xD8C49C,
		stallWall = 0x4A2E1C, stallLine = 0x3A2214, shelf = 0x7A4A2A, post = 0x7A4A2A, postHi = 0xA8703E,
		awning = 0x9A5A2A, awningHi = 0xC8884A, noren = 0xE85A2A, norenLo = 0xB8401E, crest = 0xFFFFFF,
		counterTop = 0xC8884A, counterHi = 0xF0B878, counter = 0x8A5A30, plank = 0x6A4022, counterLo = 0x5A3418,
		string = 0x3A2A2A, glow = 0,
	},
	dark = { -- NIGHT STREET
		sky1 = 0x0C1230, sky2 = 0x2A3A6E, cloud = 0x3A4A80, cloudLo = 0x28346A, hill = 0x1C3048, hillHi = 0x2C4660,
		grass = 0x203448, fence = 0x3E302E, fenceLine = 0x2C2022, fenceTop = 0x1A1216,
		wall1 = 0x8A7E6E, wall2 = 0x7E705E, wall3 = 0x948876, roof1 = 0x20223A, roof2 = 0x2E2030, roof3 = 0x1C2834,
		beam = 0x2E2020, window = 0xFFB448, lattice = 0x6A3A1E, door = 0x1A1014, doorNoren = 0x2A3A78,
		doorNorenLo = 0x18224E, doorMark = 0xC8D0E8,
		ground = 0x6A5442, groundEdge = 0x4A3A2C, speck = 0x5A4634, stone = 0x544434, stoneHi = 0x7C6650,
		stallWall = 0x2A1A12, stallLine = 0x1E120C, shelf = 0x5A3820, post = 0x4E3020, postHi = 0x6E4830,
		awning = 0x5E3618, awningHi = 0x86522C, noren = 0xD04E24, norenLo = 0x8E3218, crest = 0xFFE8C8,
		counterTop = 0x9A6436, counterHi = 0xC88A50, counter = 0x5E3C22, plank = 0x462A14, counterLo = 0x3A2210,
		string = 0x0A0812, glow = 0.24, stars = true, moon = true,
	},
	bamboo = { -- BAMBOO STREET
		sky1 = 0x78C6BC, sky2 = 0xDAF2E0, cloud = 0xFFFFFF, cloudLo = 0xBCE4D4, hill = 0x4E8E48, hillHi = 0x6CAE5C,
		grass = 0x86BC6A, fence = 0x8AB040, fenceLine = 0x5E8A2A, fenceTop = 0x3E5E1E,
		wall1 = 0xEEE6C0, wall2 = 0xE6DCB0, wall3 = 0xF2EAD0, roof1 = 0x3E5A34, roof2 = 0x4E4A30, roof3 = 0x345040,
		beam = 0x4E5A2A, window = 0x8E9A5A, lattice = 0x4A5A2A, door = 0x2E3018, doorNoren = 0x3A7A3A,
		doorNorenLo = 0x245A24, doorMark = 0xF0F0D0,
		ground = 0xBCAC6E, groundEdge = 0x9A8A4C, speck = 0xAA9A5C, stone = 0x8A8A68, stoneHi = 0xBCBC98,
		stallWall = 0x3A2E1A, stallLine = 0x2A2010, shelf = 0x6A7A2A, post = 0x8AA840, postHi = 0xB8D068,
		awning = 0x7A9A34, awningHi = 0xA8C858, noren = 0xE85A2A, norenLo = 0xB8401E, crest = 0xFFFFFF,
		counterTop = 0xB8C060, counterHi = 0xDCE48C, counter = 0x7A8A34, plank = 0x5A6A24, counterLo = 0x4A5418,
		string = 0x2A3A1A, glow = 0, bamboo = true,
	},
	marble = { -- STONE STREET
		sky1 = 0x9CC0E4, sky2 = 0xEAF2FA, cloud = 0xFFFFFF, cloudLo = 0xD0DCEC, hill = 0xA4B2C8, hillHi = 0xC8D2E2,
		grass = 0xBCC6D4, fence = 0xF2F0EE, fenceLine = 0xD6D2D0, fenceTop = 0x56607A,
		wall1 = 0xF6F4F2, wall2 = 0xEEEAE6, wall3 = 0xFAF8F6, roof1 = 0x5A6272, roof2 = 0x4E5666, roof3 = 0x646C7C,
		beam = 0x8A8E9C, window = 0xA8A8B4, lattice = 0x6A6E7C, door = 0x3A3A48, doorNoren = 0x6A4AA0,
		doorNorenLo = 0x48307A, doorMark = 0xFFFFFF,
		ground = 0xD8D4DC, groundEdge = 0xB4B0BE, speck = 0xC6C2CC, stone = 0xBAB6C4, stoneHi = 0xF2F0F6,
		stallWall = 0x4A4656, stallLine = 0x3A3646, shelf = 0x8A8698, post = 0xC4C0CE, postHi = 0xEEECF4,
		awning = 0xAEAABC, awningHi = 0xE0DCEA, noren = 0xE85A2A, norenLo = 0xB8401E, crest = 0xFFFFFF,
		counterTop = 0xE6E2EC, counterHi = 0xFFFFFF, counter = 0xC4C0CE, plank = 0xA4A0B2, counterLo = 0x8A8698,
		string = 0x4A4A5A, glow = 0, plaster = true, flag = true,
	},
}
local function boardSet(back: number, frame: number, dot: number, street)
	local b, f = hex(back), hex(frame)
	local set = { back = b, frame = f, frameHi = mix(f, WHITE, 0.35), frameLo = mix(f, OUT, 0.5), peg = mix(b, WHITE, dot) }
	for k, v in street do
		if type(v) == "number" and k ~= "glow" then set[k] = hex(v) else set[k] = v end
	end
	return set
end
local BOARD = {
	default = boardSet(0x3B2518, 0x7A4E2E, 0.07, STREET.default),
	dark = boardSet(0x1A1218, 0x553640, 0.1, STREET.dark),
	bamboo = boardSet(0x24301C, 0x9AB04A, 0.1, STREET.bamboo),
	marble = boardSet(0x3A3648, 0xD8D4E0, 0.12, STREET.marble),
}
function Art.boardColors(theme: string?)
	return BOARD[theme or "default"] or BOARD.default
end

-- leaderboard row frames and name colors
local FRAMES = {
	default = { outer = OUT, inner = hex(0x9A6A3E) },
	gold = { outer = hex(0xB8691C), inner = hex(0xFFD23A) },
	fire = { outer = hex(0xC2401C), inner = hex(0xFFA03A) },
	ice = { outer = hex(0x2E6BC8), inner = hex(0x8AE6FF) },
}
function Art.frameColors(frame: string?)
	return FRAMES[frame or "default"] or FRAMES.default
end
Art.NAME_VIP = hex(0xFFD23A)
Art.NAME_CLUB = hex(0xC77DFF)

------------------------------------------------------------------ store previews (~24x24, built once, cached)
local function newSpr(w: number, h: number) return { w = w, h = h, px = buffer.create(w * h * 4) } end
local function sget(s, x: number, y: number): number
	if x < 0 or y < 0 or x >= s.w or y >= s.h then return 0 end
	return bread(s.px, (y * s.w + x) * 4)
end
local function sset(s, x: number, y: number, c: number)
	if x >= 0 and y >= 0 and x < s.w and y < s.h then bwrite(s.px, (y * s.w + x) * 4, c) end
end
local function spaste(d, s, ox: number, oy: number, scale: number?)
	local k = scale or 1
	for y = 0, s.h * k - 1 do
		for x = 0, s.w * k - 1 do
			local p = bread(s.px, (floor(y / k) * s.w + floor(x / k)) * 4)
			if p ~= 0 then sset(d, ox + x, oy + y, p) end
		end
	end
end
local function solid(s, x: number, y: number): boolean
	local p = sget(s, x, y)
	return p ~= 0 and p ~= OUT
end
local function soutline(s)
	local copy = newSpr(s.w, s.h)
	buffer.copy(copy.px, 0, s.px)
	for y = 0, s.h - 1 do
		for x = 0, s.w - 1 do
			if sget(copy, x, y) == 0 and (solid(copy, x - 1, y) or solid(copy, x + 1, y) or solid(copy, x, y - 1) or solid(copy, x, y + 1)) then
				sset(s, x, y, OUT)
			end
		end
	end
end
-- crop to the opaque pixels and center in a size x size sprite (grows if the sprite is bigger)
local function fit(s, size: number)
	local x0, y0, x1, y1 = s.w, s.h, -1, -1
	for y = 0, s.h - 1 do
		for x = 0, s.w - 1 do
			if bread(s.px, (y * s.w + x) * 4) ~= 0 then
				if x < x0 then x0 = x end
				if x > x1 then x1 = x end
				if y < y0 then y0 = y end
				if y > y1 then y1 = y end
			end
		end
	end
	if x1 < 0 then return newSpr(size, size) end
	local cw, ch = x1 - x0 + 1, y1 - y0 + 1
	local d = newSpr(math.max(size, cw), math.max(size, ch))
	local ox, oy = floor((d.w - cw) / 2), floor((d.h - ch) / 2)
	for y = 0, ch - 1 do
		for x = 0, cw - 1 do
			local p = sget(s, x0 + x, y0 + y)
			if p ~= 0 then sset(d, ox + x, oy + y, p) end
		end
	end
	return d
end

local PREVIEW_JUICE = 0x8B4FC8 -- grape: reads well in every juice skin
local function previewSword(id: string)
	local s = newSpr(24, 24)
	local cx, cy, R = 12, 16, 11
	local a0, a1 = -math.pi * 0.95, -math.pi * 0.08
	for y = 0, 23 do
		for x = 0, 23 do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			local d = math.sqrt(dx * dx + dy * dy)
			local a = math.atan2(dy, dx)
			local u = (a - a0) / (a1 - a0)
			if u >= 0 and u <= 1 then
				local thick = 1 + 4 * math.sin(math.pi * u)
				if d <= R and d >= R - thick then
					local main, acc = Art.slash(id, u * 0.66)
					local c = (d > R - 1.6) and main or acc
					if u > 0.93 then c = WHITE end
					sset(s, x, y, c)
				end
			end
		end
	end
	soutline(s)
	return s
end
local function previewJuice(id: string)
	local base = Art.get("juice_splash")
	local s = newSpr(base.w + 2, base.h + 2)
	local j = Art.juice(PREVIEW_JUICE, id, 0)
	for y = 0, base.h - 1 do
		for x = 0, base.w - 1 do
			local p = bread(base.px, (y * base.w + x) * 4)
			if p ~= 0 then
				local c = p
				if p == KEY or p == KEY_DARK or p == KEY_LIGHT then
					if id == "confetti" then
						c = Art.juice(PREVIEW_JUICE, id, floor(x / 5) * 3 + floor(y / 5) * 5)
						if p == KEY_DARK then c = mix(c, OUT, 0.3) elseif p == KEY_LIGHT then c = mix(c, WHITE, 0.4) end
					elseif id == "gold" then
						c = if p == KEY_LIGHT then GOLD[5] elseif p == KEY_DARK then GOLD[3] else GOLD[4]
					elseif id == "neon" then
						c = if p == KEY_LIGHT then mix(j, WHITE, 0.6) else j
					else
						c = if p == KEY_LIGHT then mix(j, WHITE, 0.45) elseif p == KEY_DARK then mix(j, OUT, 0.35) else j
					end
				end
				sset(s, x + 1, y + 1, c)
			end
		end
	end
	if id == "neon" then -- glow: dithered halo around the splash
		local halo = mix(j, WHITE, 0.3)
		local copy = newSpr(s.w, s.h)
		buffer.copy(copy.px, 0, s.px)
		for y = 0, s.h - 1 do
			for x = 0, s.w - 1 do
				if sget(copy, x, y) == 0 and (x + y) % 2 == 0 then
					local near = false
					for dy = -1, 1 do
						for dx = -1, 1 do
							if sget(copy, x + dx, y + dy) ~= 0 then near = true end
						end
					end
					if near then sset(s, x, y, halo) end
				end
			end
		end
	end
	return fit(s, 24)
end
-- street theme preview (2026-12-08): sky, a garland with lanterns, a house roof, the stall noren, the street
local function previewBoard(id: string)
	local bc = Art.boardColors(id)
	local s = newSpr(24, 24)
	local r = rng(#id * 977 + 13)
	for y = 1, 22 do
		for x = 1, 22 do
			local c
			if y <= 13 then
				c = mix(bc.sky1, bc.sky2, (y - 1) / 12)
				if bc.stars and r() < 0.06 then c = mix(c, WHITE, 0.8) end
			else
				c = (y == 19) and bc.groundEdge or bc.ground
				if y > 19 and r() < 0.15 then c = bc.speck end
			end
			sset(s, x, y, c)
		end
	end
	-- far hill
	for x = 1, 22 do
		local h = 2 + floor(1.5 + 1.5 * math.sin(x * 0.5))
		for y = 13 - h, 13 do sset(s, x, y, y == 13 - h and bc.hillHi or bc.hill) end
	end
	-- house on the left: roof, wall, beam, lattice window
	for y = 11, 18 do
		for x = 1, 11 do
			local c = bc.wall1
			if y == 11 or y == 12 then c = (y == 11) and OUT or bc.roof1
			elseif x == 11 or y == 18 then c = OUT
			elseif x == 5 then c = bc.beam
			elseif y >= 14 and y <= 16 and x >= 7 and x <= 9 then c = (x == 8) and bc.lattice or bc.window end
			sset(s, x, y, c)
		end
	end
	-- stall on the right: awning, noren with the crest, counter
	for y = 10, 19 do
		for x = 12, 22 do
			local c
			if y == 10 or y == 13 then c = OUT
			elseif y <= 12 then c = (y == 11) and bc.awningHi or bc.awning
			elseif y <= 15 then c = (x == 17) and bc.norenLo or bc.noren
			elseif y == 16 then c = OUT
			elseif y == 17 then c = bc.counterTop
			else c = (x % 3 == 0) and bc.plank or bc.counter end
			sset(s, x, y, c)
		end
	end
	sset(s, 15, 14, bc.crest); sset(s, 19, 14, bc.crest)
	sset(s, 12, 13, OUT); sset(s, 12, 14, OUT); sset(s, 12, 15, OUT)
	-- garland with three lanterns (lit at night, red by day)
	for x = 1, 22 do sset(s, x, 3 + floor(1.6 * math.sin((x - 1) / 21 * math.pi) + 0.5), bc.string) end
	local lit = bc.stars and hex(0xFFB448) or hex(0xE8483A)
	for _, lx in { 4, 11, 18 } do
		local ly = 4 + floor(1.6 * math.sin((lx - 1) / 21 * math.pi) + 0.5)
		for y = ly, ly + 4 do
			for x = lx - 1, lx + 1 do
				local edge = x ~= lx and (y == ly or y == ly + 4)
				if not edge then sset(s, x, y, (y == ly or y == ly + 4) and OUT or ((x == lx and y == ly + 2) and mix(lit, WHITE, 0.6) or lit)) end
			end
		end
		sset(s, lx - 2, ly + 1, OUT); sset(s, lx - 2, ly + 2, OUT); sset(s, lx - 2, ly + 3, OUT)
		sset(s, lx + 2, ly + 1, OUT); sset(s, lx + 2, ly + 2, OUT); sset(s, lx + 2, ly + 3, OUT)
	end
	-- frame: outline with cut corners
	for i = 1, 22 do sset(s, i, 0, OUT); sset(s, i, 23, OUT); sset(s, 0, i, OUT); sset(s, 23, i, OUT) end
	return s
end
local function previewWall(id: string)
	local wb = Art.wall(id)
	local s = newSpr(24, 24)
	local sx, sy = 132, 168 -- window that shows a seam / node and the floor line in every theme
	for y = 0, 23 do
		for x = 0, 23 do
			local corner = (x == 0 or x == 23) and (y == 0 or y == 23)
			if not corner then
				local c = OUT
				if x > 0 and y > 0 and x < 23 and y < 23 then c = bread(wb, ((sy + y) * W + sx + x) * 4) end
				sset(s, x, y, c)
			end
		end
	end
	return s
end
local function previewFrame(id: string)
	local fc = Art.frameColors(id)
	local s = newSpr(24, 24)
	local body = hex(0x5E3B22)
	for y = 2, 21 do
		for x = 0, 23 do
			local corner = (x == 0 or x == 23) and (y == 2 or y == 21)
			if not corner then
				local c = body
				if x == 0 or x == 23 or y == 2 or y == 21 then c = OUT
				elseif x == 1 or x == 22 or y == 3 or y == 20 then c = fc.outer
				elseif x == 2 or x == 21 or y == 4 or y == 19 then c = fc.inner end
				sset(s, x, y, c)
			end
		end
	end
	-- fake row content: a medal and two text bars
	for y = 9, 13 do
		for x = 4, 8 do
			if (x - 6) ^ 2 + (y - 11) ^ 2 <= 5 then sset(s, x, y, GOLD[4]) end
		end
	end
	sset(s, 5, 10, WHITE)
	for x = 10, 18 do sset(s, x, 9, hex(0xFFF2A0)) end
	for x = 10, 15 do sset(s, x, 13, hex(0xC8B898)) end
	if id ~= "default" then sset(s, 2, 4, WHITE); sset(s, 3, 4, WHITE); sset(s, 2, 5, WHITE) end
	return s
end

local previewCache: { [string]: any } = {}
function Art.skinPreview(slot: string, id: string?)
	local sid = id or "default"
	local k = slot .. ":" .. sid
	local s = previewCache[k]
	if s then return s end
	if slot == "samurai" then s = fit(Art.samurai("samurai_idle", sid), 24)
	elseif slot == "sword" then s = previewSword(sid)
	elseif slot == "juice" then s = previewJuice(sid)
	elseif slot == "bottle" then
		local b = Art.bottleSkin(0xF58A3A, sid)
		s = newSpr(24, 24)
		spaste(s, b, floor((24 - b.w * 2) / 2), floor((24 - b.h * 2) / 2), 2)
	elseif slot == "board" then s = previewBoard(sid)
	elseif slot == "wall" then s = previewWall(sid)
	elseif slot == "frame" then s = previewFrame(sid)
	else s = placeholder() end
	previewCache[k] = s
	return s
end

return Art
