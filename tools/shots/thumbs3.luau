-- Game thumbnails, v3 (2026-12-09). User showed the ad stats of v2: "тамбики новые нужны, эти не особо зашли".
-- v2 CTR: Fruit Frenzy 2.7%, Juice Ronin 2.5%, Rebirth 2.3% ... Big Fruit 0.9%, 22 Worlds 0.7%, Infinity 0.3%.
-- Read: busy colorful fruit + one bright glow worked; dark backgrounds and grids of small tiles did not. Every v2
-- poster sat on the same mid-brown wall, which melts into the dark Roblox page at ad size.
-- v3 rules: bright two-tone sunburst backgrounds, one huge subject, samurai big (scale 6-8), 1-3 words of text,
-- proven Roblox hooks (noob vs pro, giant boss, huge numbers, real gameplay zoom). Same pixel art as the game.
-- python -I -X utf8 tools/shot.py tools/shots/thumbs3.luau && python -I tools/thumbs.py
math.randomseed(31)
ctx.fakeDaily.canClaim = false
local W, H = 480, 270
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, sin, cos, pi, random, max, min, abs, atan2, sqrt =
	math.floor, math.sin, math.cos, math.pi, math.random, math.max, math.min, math.abs, math.atan2, math.sqrt
local GOLD, PALE, ORANGE, RED = hex(0xFFD23A), hex(0xFFF2A0), hex(0xD8642A), hex(0xE8483A)
local ICE = hex(0x9AE8FF)
local c = canvas
local A8 = pi / 8

local function fruit(id) return Config.FruitIndex[id] end
local function juice(id) return hex(fruit(id).juice) end

------------------------------------------------------------------ backgrounds
-- two-tone sunburst: rays from (cx, cy), brighter in the middle, darker at the edges
local function sunburst(cx, cy, colA, colB, rays, rot, edge)
	c:setOffset(0, 0)
	c:setClip()
	rays = rays or 18
	rot = rot or 0
	edge = edge or 0.45
	local maxD = sqrt(W * W + H * H) * 0.6
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local a = atan2(y - cy, x - cx) + rot
			local k = floor((a / (2 * pi)) * rays * 2) % 2
			local col = k == 0 and colA or colB
			local d = sqrt((x - cx) ^ 2 + ((y - cy) * 1.2) ^ 2) / maxD
			c:px(x, y, mix(col, WHITE, max(0, 0.35 - d) * 1.2))
			if d > 0.45 then c:px(x, y, mix(c:get(x, y), O, min(0.6, (d - 0.45) * edge * 2.2))) end
		end
	end
end

-- flat vertical gradient (sky)
local function gradient(top, bottom)
	c:setOffset(0, 0)
	c:setClip()
	for y = 0, H - 1 do c:rect(0, y, W, 1, mix(top, bottom, y / (H - 1))) end
end

-- blended disc (smooth halos)
local function bdisc(cx, cy, r, col, t)
	cx, cy, r = floor(cx), floor(cy), floor(r)
	local r2 = r * r + r
	for y = max(-r, -cy), min(r, H - 1 - cy) do
		for x = max(-r, -cx), min(r, W - 1 - cx) do
			if x * x + y * y <= r2 then
				local px, py = cx + x, cy + y
				c:px(px, py, mix(c:get(px, py), col, t))
			end
		end
	end
end

local function glow(x, y, r, col, a)
	for k = 4, 1, -1 do bdisc(x, y, r * (0.55 + k * 0.15), col, (a or 0.12)) end
end

------------------------------------------------------------------ juice
local function splash(x, y, r, col)
	local dark, lite = mix(col, O, 0.4), mix(col, WHITE, 0.45)
	local blobs = { { x, y, r } }
	for _ = 1, 8 do
		local a = random() * 2 * pi
		table.insert(blobs, { x + cos(a) * r * 0.75, y + sin(a) * r * 0.6, r * (0.3 + random() * 0.35) })
	end
	for _ = 1, 16 do
		local a = random() * 2 * pi
		local d = r * (1.1 + random() * 1.3)
		table.insert(blobs, { x + cos(a) * d, y + sin(a) * d * 0.8, max(1, r * (0.06 + random() * 0.14)) })
	end
	for _, b in blobs do c:disc(floor(b[1]), floor(b[2]), floor(b[3]) + 1, O) end
	for _, b in blobs do c:disc(floor(b[1]), floor(b[2]), floor(b[3]), dark) end
	for _, b in blobs do c:disc(floor(b[1]) - 1, floor(b[2]) - 1, max(0, floor(b[3]) - 1), col) end
	for _, b in blobs do
		if b[3] >= 3 then c:disc(floor(b[1] - b[3] * 0.35), floor(b[2] - b[3] * 0.35), max(1, floor(b[3] * 0.25)), lite) end
	end
end

local function spray(x, y, ang, col, n, len)
	for _ = 1, n do
		local a = ang + (random() - 0.5) * 1.1
		local d = len * (0.3 + random() * 0.8)
		local r = random(1, 3)
		local px, py = floor(x + cos(a) * d), floor(y + sin(a) * d)
		c:disc(px, py, r + 1, O)
		c:disc(px, py, r, col)
	end
end

------------------------------------------------------------------ swipes and sprites
local function swipe(x0, y0, x1, y1, bend, th, core, edge)
	core, edge = core or WHITE, edge or ICE
	local dx, dy = x1 - x0, y1 - y0
	local L = sqrt(dx * dx + dy * dy)
	local nx, ny = -dy / L, dx / L
	local n = floor(L / 1.5)
	local pts = {}
	for i = 0, n do
		local t = i / n
		local px = x0 + dx * t + nx * bend * sin(t * pi)
		local py = y0 + dy * t + ny * bend * sin(t * pi)
		local w = th * (sin(t * pi) ^ 0.6) * (0.2 + 0.8 * t)
		pts[i] = { px, py, w }
	end
	for i = 0, n do
		local p = pts[i]
		if p[3] >= 0.6 then c:disc(floor(p[1]), floor(p[2]), max(1, floor(p[3] + 2)), O) end
	end
	for i = 0, n do
		local p = pts[i]
		if p[3] >= 0.6 then c:disc(floor(p[1]), floor(p[2]), max(1, floor(p[3] + 1)), edge) end
	end
	for i = 0, n do
		local p = pts[i]
		if p[3] >= 0.6 then c:disc(floor(p[1]), floor(p[2]), max(0, floor(p[3])), core) end
	end
end

local function big(spr, x, y, scale, rot, flip)
	c:blit(spr, floor(x), floor(y), { scale = scale, center = true, rot = rot or 0, flip = flip or false })
end

-- sprite with a thick dark outline (pops off busy backgrounds)
local function bigO(spr, x, y, scale, rot, flip, thick)
	thick = thick or max(2, floor(scale / 2))
	local sil = spr
	for _, d in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } } do
		c:blit(sil, floor(x + d[1] * thick), floor(y + d[2] * thick),
			{ scale = scale, center = true, rot = rot or 0, flip = flip or false, flash = O })
	end
	big(spr, x, y, scale, rot, flip)
end

local function cut(id, x, y, scale, ang, gap, splashR)
	local f = fruit(id)
	local top, bot = Art.halves(f.sprite, f.juice)
	local ux, uy = sin(ang), -cos(ang)
	local ax, ay = cos(ang), sin(ang)
	local hh = top.h * scale / 2
	gap *= 2.6
	if splashR then splash(x, y, splashR, juice(id)) end
	bigO(top, x + ux * (hh + gap) + ax * gap * 0.7, y + uy * (hh + gap) + ay * gap * 0.7, scale, ang)
	bigO(bot, x - ux * (hh + gap) - ax * gap * 0.7, y - uy * (hh + gap) - ay * gap * 0.7, scale, ang)
	spray(x, y, ang, juice(id), 8, scale * 14)
	spray(x, y, ang + pi, juice(id), 6, scale * 10)
end

local function slice(id, x, y, scale, ang, gap, splashR, len, core, edge)
	cut(id, x, y, scale, ang, gap, splashR)
	local ax, ay = cos(ang), sin(ang)
	len = len or scale * 34
	swipe(x - ax * len * 0.55, y - ay * len * 0.55, x + ax * len * 0.45, y + ay * len * 0.45, 0, max(3, scale + 1), core, edge)
end

local function whole(id, x, y, scale, rot, golden)
	local s = golden and Art.golden(fruit(id).sprite) or Art.get(fruit(id).sprite)
	bigO(s, x, y, scale, rot)
end

local function sam(frame, skin) return Art.samurai("samurai_" .. frame, skin) end

------------------------------------------------------------------ text
-- chunky title: thick dark outline, drop shadow, two-tone face
local function cap(text, x, y, scale, face, low, align, thick)
	thick = thick or (scale >= 4 and 3 or 2)
	local w = Canvas.textWidth(text, scale)
	local lx = (align == "left") and x or (align == "right" and x - w or floor(x - w / 2))
	local o = { scale = scale }
	for dy = -thick, thick + 3 do
		for dx = -thick, thick do
			if not (abs(dx) == thick and (dy == -thick or dy == thick + 3)) then c:text(text, lx + dx, y + dy, O, o) end
		end
	end
	c:text(text, lx, y + 2, mix(low or face, O, 0.45), o)
	c:text(text, lx, y, face, o)
	if low then
		c:setClip(0, y + floor(9 * scale * 0.55), W - 1, y + 9 * scale - 1)
		c:text(text, lx, y, low, o)
		c:setClip()
	end
	return w
end

-- tilted banner plate behind a caption
local function plate(x, y, w, h, col)
	c:rect(x - 3, y - 3, w + 6, h + 6, O)
	c:rect(x, y, w, h, col)
	c:rect(x, y, w, 3, mix(col, WHITE, 0.35))
	c:rect(x, y + h - 3, w, 3, mix(col, O, 0.3))
end

local function burstBadge(text, x, y, col, scale)
	scale = scale or 2
	local w = Canvas.textWidth(text, scale) + 24
	local rx, ry = w * 0.5, 9 * scale + 18
	local spikes = 16
	-- spiky star: radius alternates between the ellipse and 1.35x it; filled per pixel, dark rim, lighter inner star
	local function inside(px, py, grow)
		local dx, dy = (px - x) / rx, (py - y) / ry
		local a = atan2(dy, dx)
		local f = (a / (2 * pi)) * spikes
		local tri = abs(f - floor(f) - 0.5) * 2 -- 1 at a spike tip, 0 between
		local lim = (1 + 0.38 * tri) * grow
		return dx * dx + dy * dy <= lim * lim
	end
	for py = max(0, floor(y - ry * 1.5)), min(H - 1, floor(y + ry * 1.5)) do
		for px = max(0, floor(x - rx * 1.5)), min(W - 1, floor(x + rx * 1.5)) do
			if inside(px, py, 1.06) then
				local col2 = O
				if inside(px, py, 1) then col2 = inside(px, py, 0.8) and col or mix(col, O, 0.3) end
				if col2 ~= O and py < y - ry * 0.45 and inside(px, py, 0.8) then col2 = mix(col, WHITE, 0.25) end
				c:px(px, py, col2)
			end
		end
	end
	cap(text, x, y - floor(9 * scale / 2), scale, WHITE, PALE)
end

local function bolt(x0, y0, x1, y1)
	local pts = { { x0, y0 } }
	for k = 1, 6 do
		local t = k / 7
		table.insert(pts, { floor(x0 + (x1 - x0) * t + random(-10, 10)), floor(y0 + (y1 - y0) * t) })
	end
	table.insert(pts, { x1, y1 })
	for pass = 1, 3 do
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local col = pass == 1 and O or (pass == 2 and hex(0xFFE84A) or WHITE)
			c:line(a[1], a[2], b[1], b[2], col, pass == 1 and 7 or (pass == 2 and 4 or 1))
		end
	end
end

local function coin(x, y, s) bigO(Art.get("coin"), x, y, s) end

local FRUITS = { "apple", "cherry", "grapes", "lemon", "banana", "peach", "kiwi", "pear", "blueberry", "mango", "pineapple", "dragon" }

------------------------------------------------------------------ 1. hero: SLICE IT ALL!
math.randomseed(1)
sunburst(300, 130, hex(0xFFB02A), hex(0xFF8A1A), 16, 0.1)
glow(300, 130, 120, PALE, 0.1)
cut("melon", 300, 128, 9, -A8, 6, 46)
slice("apple", 430, 64, 5, A8, 4, 16, 110)
slice("lemon", 440, 200, 5, -A8, 4, 16, 110)
slice("cherry", 205, 44, 4, 2 * A8, 3, 12, 80)
swipe(130, 236, 476, 30, 0, 9)
bigO(sam("slash2"), 96, 186, 7)
cap("SLICE IT ALL!", 240, 6, 5, WHITE, GOLD)
shot("thumb01_hero")

------------------------------------------------------------------ 2. NOOB vs PRO
do
	math.randomseed(2)
	-- right half: gold sunburst
	sunburst(360, 140, hex(0xFFC83A), hex(0xFFA21A), 16, 0)
	-- left half: dull grey-blue, cut along a slanted line
	local function leftOf(x, y) return x < 250 - (y - 135) * 0.25 end
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			if leftOf(x, y) then
				local d = sqrt((x - 110) ^ 2 + (y - 150) ^ 2) / 260
				c:px(x, y, mix(hex(0x6E7C92), hex(0x2E3444), min(1, d)))
			end
		end
	end
	-- noob: idle, one sad apple, +1
	bigO(sam("idle"), 100, 176, 5)
	whole("apple", 172, 222, 3)
	c:text("+1", 172, 186, hex(0xC8CCD8), { scale = 2, outline = O, align = "center" })
	-- pro: gold samurai, fruit storm on the far side, coins
	glow(370, 150, 110, PALE, 0.14)
	local storm = { { "melon", 440, 96, 5, -A8 }, { "pineapple", 300, 72, 4, A8 }, { "peach", 446, 196, 4, A8 } }
	for _, s in storm do cut(s[1], s[2], s[3], s[4], s[5], 3, 12) end
	swipe(270, 240, 476, 60, 0, 7, WHITE, hex(0xFFE07A))
	for _ = 1, 12 do
		local x, y = random(280, 470), random(60, 250)
		if abs(x - 370) > 60 or abs(y - 165) > 60 then coin(x, y, random(2, 3)) end
	end
	bigO(sam("slash2", "gold"), 362, 172, 7)
	-- divider
	for y = 0, H - 1 do
		local x = floor(250 - (y - 135) * 0.25)
		c:rect(x - 3, y, 6, 1, O)
		c:rect(x - 1, y, 2, 1, WHITE)
	end
	cap("NOOB", 110, 8, 5, hex(0xD8DCE6), hex(0x9AA4B8))
	cap("PRO", 380, 8, 5, GOLD, hex(0xFF9A2A))
	cap("+1.2T", 470, 232, 3, GOLD, hex(0xFFB03A), "right")
	burstBadge("VS", 244, 128, RED, 3)
	shot("thumb02_noobpro")
end

------------------------------------------------------------------ 3. FRUIT FRENZY: X50 COMBO
do
	math.randomseed(3)
	sunburst(240, 140, hex(0x4AC8F0), hex(0x2AA4E0), 18, 0.2)
	glow(240, 140, 130, WHITE, 0.08)
	for _ = 1, 26 do
		local x, y = random(10, 470), random(20, 260)
		if abs(x - 240) > 70 or abs(y - 140) > 40 then
			whole(FRUITS[random(1, #FRUITS)], x, y, random(3, 4), (random(0, 4) - 2) * A8, random() < 0.2)
		end
	end
	for _, s in { { "melon", 120, 90, 6, -A8 }, { "pineapple", 370, 80, 5, A8 }, { "peach", 360, 205, 5, -A8 }, { "apple", 110, 210, 5, A8 } } do
		slice(s[1], s[2], s[3], s[4], s[5], 4, 18, 150)
	end
	swipe(4, 250, 476, 20, 30, 8)
	swipe(4, 30, 476, 250, -20, 6, WHITE, hex(0xFFB0E0))
	burstBadge("X50 COMBO!", 240, 140, hex(0xFF4A7A), 3)
	shot("thumb03_frenzy")
end

------------------------------------------------------------------ 4. GIANT FRUIT (scale contrast)
do
	math.randomseed(4)
	sunburst(320, 140, hex(0xFF6A3A), hex(0xE8442A), 16, 0.15)
	glow(320, 140, 130, hex(0xFFD08A), 0.12)
	whole("melon", 330, 152, 12)
	-- a fresh gash across it
	spray(330, 150, -0.5, juice("melon"), 14, 150)
	spray(330, 150, 2.6, juice("melon"), 12, 130)
	for k = 0, 4 do splash(250 + k * 40, 196 - k * 23, 6 + (k % 2) * 3, juice("melon")) end
	swipe(170, 240, 470, 66, 0, 9)
	-- boss bar
	c:rect(208, 18, 244, 22, O)
	c:rect(211, 21, 238, 16, hex(0x401018))
	c:rect(211, 21, 60, 16, hex(0xE83A3A))
	c:rect(211, 21, 60, 4, hex(0xFF8A8A))
	c:text("BOSS", 330, 25, WHITE, { align = "center", outline = O })
	-- the tiny samurai looks up at it
	bigO(sam("slash1"), 70, 216, 4)
	for _, n in { { 410, 60, "-999M" }, { 400, 214, "CRIT!" } } do cap(n[3], n[1], n[2], 3, GOLD, hex(0xFFB03A)) end
	cap("GIANT", 16, 52, 5, WHITE, PALE, "left")
	cap("FRUIT!", 16, 106, 5, GOLD, hex(0xFF9A2A), "left")
	shot("thumb04_giant")
end

------------------------------------------------------------------ 5. BILLIONS OF COINS
do
	math.randomseed(5)
	sunburst(240, 120, hex(0xFFD84A), hex(0xFFB82A), 18, 0)
	glow(240, 130, 140, WHITE, 0.12)
	-- coin heap at the bottom
	for row = 0, 7 do
		local y = 268 - row * 8
		local half = 250 - row * 26
		for x = 240 - half, 240 + half, 9 do coin(x + random(-3, 3), y + random(-2, 2), 2) end
	end
	-- coins flying up
	for _ = 1, 34 do
		local a = -pi / 2 + (random() - 0.5) * 2.8
		local d = 50 + random() * 170
		coin(240 + cos(a) * d * 1.3, 190 + sin(a) * d * 0.8, random(2, 4))
	end
	slice("goldapple", 396, 130, 5, A8, 4, nil, 120, WHITE, hex(0xFFE07A))
	slice("crownmango", 88, 124, 5, -A8, 4, nil, 120, WHITE, hex(0xFFE07A))
	bigO(sam("slash2"), 240, 160, 7)
	cap("1,000,000,000", 240, 8, 4, WHITE, PALE)
	cap("COINS!", 240, 52, 4, WHITE, GOLD)
	shot("thumb05_coins")
end

------------------------------------------------------------------ 6. REBIRTH = X10
do
	math.randomseed(6)
	local Rebirth = require(Folder.Rebirth)
	sunburst(240, 140, hex(0xC86AF0), hex(0xA84AE0), 18, 0.1)
	glow(240, 140, 120, hex(0xFFE0FF), 0.16)
	for k = 1, 3 do c:ring(240, 140, 72 + k * 9, mix(hex(0xFFFFFF), hex(0xFFD8FF), k / 3), 0.7) end
	bigO(Rebirth.icon(), 240, 140, 9)
	-- before -> after
	bigO(sam("idle"), 76, 196, 4)
	c:text("LV 1", 76, 236, WHITE, { scale = 2, outline = O, align = "center" })
	bigO(sam("slash2", "gold"), 400, 186, 7)
	for k = 0, 2 do
		local x = 140 + k * 14
		c:line(x, 196, x + 10, 186, O, 5)
		c:line(x, 176, x + 10, 186, O, 5)
		c:line(x, 196, x + 10, 186, WHITE, 2)
		c:line(x, 176, x + 10, 186, WHITE, 2)
	end
	cap("REBIRTH", 240, 6, 5, WHITE, hex(0xFFD8FF))
	cap("= X10!", 240, 226, 4, GOLD, hex(0xFF9A2A))
	shot("thumb06_rebirth")
end

------------------------------------------------------------------ 7. LEGENDARY BLADES (a wheel of blades)
do
	math.randomseed(7)
	sunburst(240, 150, hex(0x3AD0B0), hex(0x22B094), 16, 0)
	glow(240, 150, 120, WHITE, 0.12)
	local ids = { "bamboo", "meadow", "frost", "ember", "sakura", "lunar", "nebula", "spirit", "crown", "jadecut", "dune", "tide" }
	local all = {}
	for name in pairs(require(Folder.Sprites).sprites) do
		local id = string.match(name, "^blade_(.+)$")
		if id then table.insert(all, id) end
	end
	table.sort(all)
	for k = 0, 15 do
		local id = all[k % #all + 1] or ids[k % #ids + 1]
		local a = k * A8
		bigO(Art.get("blade_" .. id), 240 + cos(a) * 96, 140 + sin(a) * 96 * 0.7, 3, a)
	end
	cut("dragon", 240, 140, 5, -A8, 4, 18)
	swipe(150, 210, 330, 70, 0, 6, WHITE, hex(0xFFE07A))
	cap("23 LEGENDARY", 240, 6, 4, WHITE, PALE)
	cap("BLADES!", 240, 230, 4, GOLD, hex(0xFF9A2A))
	shot("thumb07_blades")
end

------------------------------------------------------------------ 8. DRAGON POWER
do
	math.randomseed(8)
	sunburst(250, 140, hex(0x6AE07A), hex(0x40C060), 16, 0.2)
	glow(250, 140, 120, WHITE, 0.1)
	-- dragon body arcs around the frame
	for k = 14, 1, -1 do
		local t = k / 14
		local x = 60 + t * 380
		local y = 150 - sin(t * pi * 1.4) * 70
		bigO(Art.get("dragon_body"), x, y, 5, floor(cos(t * pi * 1.4) * 2) * A8 * 0.5)
	end
	bigO(Art.get("dragon_head"), 50, 150, 7, 0, true)
	bolt(330, 0, 300, 150)
	bolt(420, 0, 430, 170)
	slice("starfruit", 300, 170, 5, A8, 4, 16, 130)
	slice("kiwi", 430, 200, 4, -A8, 3, 12, 100)
	slice("pear", 170, 70, 4, -A8, 3, 12, 100)
	bigO(sam("slash2"), 210, 196, 6)
	cap("DRAGON POWER!", 240, 6, 4, WHITE, hex(0xB0FFB0))
	shot("thumb08_dragon")
end

------------------------------------------------------------------ 9. ONE SLICE = 1 MILLION (huge damage number)
do
	math.randomseed(9)
	sunburst(250, 150, hex(0xFF5A8A), hex(0xE83A6A), 18, 0.05)
	glow(250, 150, 120, PALE, 0.12)
	slice("cosmicdurian", 290, 160, 8, -A8, 6, 36, 360, WHITE, hex(0xFFE07A))
	bigO(sam("slash2", "knight"), 90, 190, 6)
	cap("-1,000,000", 300, 60, 4, GOLD, hex(0xFF9A2A))
	cap("CRIT!", 400, 220, 3, WHITE, hex(0xFFD8E8))
	cap("ONE HIT!", 240, 6, 4, WHITE, PALE)
	shot("thumb09_onehit")
end

------------------------------------------------------------------ 10. OPEN A JUICE STAND (real gameplay, zoomed x2)
do
	math.randomseed(10)
	local d = ctx.data
	d.money = 2.4e6
	d.seeds = 12
	d.unlocked = 6
	d.map = 6
	d.tut = 99
	d.ctlAsked = { pc = true, touch = true, pad = true }
	d.tree = { root = 1, juicer = 6, spout = 1, silver = 6, gold = 5, ruby = 3, vendor = 1, lucky = 1 }
	for i = 1, 138 do d.pegs[i] = { tier = (i * 7) % 5 + 1 } end
	d.stock = { apple = 400, cherry = 300, grapes = 200, peach = 200 }
	ctx.noRebirthOffer = true
	device("pc")
	ctx.go("Shop", { fromHunt = true, loot = { apple = 40 } })
	move(470, 190)
	frames(480)
	-- crop the street (x 120..360, y 100..235) and scale x2 to the full frame
	local src = buffer.create(W * H * 4)
	buffer.copy(src, 0, c.buf)
	local X0, Y0 = 122, 104
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local sx, sy = X0 + floor(x / 2), Y0 + floor(y / 2)
			c:px(x, y, buffer.readu32(src, (sy * W + sx) * 4))
		end
	end
	plate(70, 6, 340, 40, hex(0xE8483A))
	cap("OPEN A JUICE STAND!", 240, 13, 3, WHITE, PALE)
	shot("thumb10_stand")
end
