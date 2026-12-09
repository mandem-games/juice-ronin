-- Game thumbnails, v2 (2026-12-08). User: "сделай в стиле fruit ninja" -> "я имел ввиду наш стиль пиксельный,
-- просто постановка примерно такая же". So: our pixel sprites in the 480x270 buffer, staged like a juicy slice poster:
-- plank dojo wall with juice stains, big fruits cut in two by long white swipes, fresh splashes, chunky title, combo text.
-- tools/thumbs.py scales them x4 (nearest) to 1920x1080.
-- python -I -X utf8 tools/shot.py tools/shots/thumbs.luau && python -I tools/thumbs.py
math.randomseed(21)
ctx.fakeDaily.canClaim = false
local W, H = 480, 270
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, sin, cos, pi, random, max, min, abs = math.floor, math.sin, math.cos, math.pi, math.random, math.max, math.min, math.abs
local GOLD, PALE, ORANGE, RED = hex(0xFFD23A), hex(0xFFF2A0), hex(0xD8642A), hex(0xE8483A)
local ICE = hex(0x9AE8FF)
local c = canvas
local A8 = pi / 8 -- sprite rotations snap to 22.5 degrees: swipes use the same angles so the cut lines up

local function fruit(id) return Config.FruitIndex[id] end
local function juice(id) return hex(fruit(id).juice) end

------------------------------------------------------------------ backgrounds
local function wall(theme, dark)
	c:setOffset(0, 0)
	c:setClip()
	c:copyFrom(Art.wall(theme or "default"))
	if dark and dark > 0 then c:shade(0, 0, W, H, O, dark) end
end

local function field(i, dark)
	c:setOffset(0, 0)
	c:setClip()
	c:copyFrom(Art.field(i, Config.Maps[i]))
	if dark and dark > 0 then c:shade(0, 0, W, H, O, dark) end
end

-- dark edges (stage light in the middle)
local function vignette(strength)
	strength = strength or 1
	for i = 0, 59 do
		local t = 0.6 * (1 - i / 60) ^ 1.5 * strength
		c:shade(0, i, W, 1, O, t)
		c:shade(0, H - 1 - i, W, 1, O, t)
	end
	for i = 0, 79 do
		local t = 0.55 * (1 - i / 80) ^ 1.5 * strength
		c:shade(i, 0, 1, H, O, t)
		c:shade(W - 1 - i, 0, 1, H, O, t)
	end
end

-- blended disc (Canvas alpha is dithered; posters want smooth stains and halos)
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
-- old juice stain on the wall: flat, darker, a few drips running down
local function stain(x, y, r, col)
	local sc = mix(col, O, 0.45)
	bdisc(x, y, r, sc, 0.45)
	for _ = 1, 7 do
		local a = random() * 2 * pi
		local d = r * (0.8 + random() * 0.9)
		bdisc(x + cos(a) * d, y + sin(a) * d * 0.8, random(1, max(2, floor(r * 0.3))), sc, 0.45)
	end
	for _ = 1, 3 do
		local dx = random(-floor(r * 0.7), floor(r * 0.7))
		local len = random(floor(r * 0.8), floor(r * 2.4))
		c:shade(x + dx, y, 2, len, sc, 0.45)
		bdisc(x + dx + 1, y + len, 2, sc, 0.45)
	end
end

local function stains(n, cols)
	for _ = 1, n do stain(random(20, W - 20), random(20, H - 30), random(10, 24), cols[random(1, #cols)]) end
end

-- fresh splash: lumpy blob + droplets, dark rim, light top-left, gloss dots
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

-- flying droplets along a direction (the juice keeps moving after the cut)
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
-- long blade swipe from (x0, y0) to (x1, y1), bulging by bend; thin tail at the start, thick near the end
local function swipe(x0, y0, x1, y1, bend, th, core, edge)
	core, edge = core or WHITE, edge or ICE
	local dx, dy = x1 - x0, y1 - y0
	local L = math.sqrt(dx * dx + dy * dy)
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
		if i % 2 == 0 then bdisc(p[1], p[2], p[3] + 3, edge, 0.12) end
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

-- a fruit cut along angle ang (multiple of A8): halves pushed apart across the cut, splash under them
local function cut(id, x, y, scale, ang, gap, splashR)
	local f = fruit(id)
	local top, bot = Art.halves(f.sprite, f.juice)
	local ux, uy = sin(ang), -cos(ang)
	local ax, ay = cos(ang), sin(ang)
	local hh = top.h * scale / 2
	gap *= 2.6
	if splashR then splash(x, y, splashR, juice(id)) end
	big(top, x + ux * (hh + gap) + ax * gap * 0.7, y + uy * (hh + gap) + ay * gap * 0.7, scale, ang)
	big(bot, x - ux * (hh + gap) - ax * gap * 0.7, y - uy * (hh + gap) - ay * gap * 0.7, scale, ang)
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
	big(s, x, y, scale, rot)
end

------------------------------------------------------------------ text
local function logo(x, y, scale)
	local L = "JUICE RONIN"
	local w = Canvas.textWidth(L, scale)
	local lx = floor(x - w / 2)
	local oo = { scale = scale, outline = O }
	local o = { scale = scale }
	for dx = -2, 2 do
		c:text(L, lx + dx, y - 1, O, oo)
		c:text(L, lx + dx, y + 4, O, oo)
	end
	c:text(L, lx, y + 3, ORANGE, o)
	c:text(L, lx, y, WHITE, o)
	c:setClip(0, y + floor(9 * scale * 0.56), W - 1, y + 9 * scale - 1)
	c:text(L, lx, y, hex(0xFFE7A0), o)
	c:setClip()
	-- juice drips from the letters
	for _, k in { 0.08, 0.31, 0.55, 0.83 } do
		local dx = lx + floor(w * k)
		local len = random(5, 12)
		c:rect(dx - 1, y + 9 * scale, 4, len, O)
		c:rect(dx, y + 9 * scale - 1, 2, len, hex(0xFF8A3A))
		c:disc(dx + 1, y + 9 * scale + len, 3, O)
		c:disc(dx + 1, y + 9 * scale + len, 2, hex(0xFF8A3A))
	end
end

local function cap(text, x, y, scale, face, low, align)
	local w = Canvas.textWidth(text, scale)
	local lx = (align == "left") and x or (align == "right" and x - w or floor(x - w / 2))
	local o = { scale = scale }
	for dy = -2, 4 do
		for dx = -2, 2 do
			if not (abs(dx) == 2 and (dy == -2 or dy == 4)) then c:text(text, lx + dx, y + dy, O, o) end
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

-- combo burst: star-ish badge + text
local function combo(text, x, y, col)
	local w = Canvas.textWidth(text, 2) + 16
	for k = 0, 11 do
		local a = k / 12 * 2 * pi
		c:line(x, y, floor(x + cos(a) * (w * 0.62)), floor(y + sin(a) * 22), mix(col, WHITE, 0.4), 2)
	end
	c:disc(x, y, floor(w * 0.27), O)
	c:disc(x, y, floor(w * 0.27) - 2, col)
	cap(text, x, y - 8, 2, WHITE, PALE)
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
			c:line(a[1], a[2], b[1], b[2], col, pass == 1 and 6 or (pass == 2 and 4 or 1))
		end
	end
end

local STAIN = { hex(0xE8483A), hex(0xFF3048), hex(0xFFA020), hex(0x9AE048), hex(0xC03AA0) }

------------------------------------------------------------------ 1. SLICE FRUITS! (hero)
wall("default", 0.15)
stains(10, STAIN)
vignette(1.1)
glow(250, 150, 120, PALE, 0.08)
cut("melon", 255, 148, 6, -A8, 6, 34)
cut("apple", 380, 96, 4, -A8, 4, 18)
swipe(150, 192, 470, 60, 0, 7)
slice("lemon", 436, 150, 4, A8, 3, 14, 100)
slice("cherry", 186, 104, 3, 2 * A8, 3, 12, 80)
whole("grapes", 435, 105, 3, 0.4)
whole("banana", 60, 90, 3, -0.4)
big(Art.get("samurai_slash2"), 92, 180, 5)
logo(240, 8, 5)
combo("+4 COMBO!", 396, 236, hex(0xF58A3A))
cap("SLICE FRUITS!", 16, 240, 3, WHITE, GOLD, "left")
shot("thumb01_slice")

------------------------------------------------------------------ 2. BEAT THE BIG FRUIT!
wall("dark", 0.1)
stains(8, { hex(0xE8483A), hex(0xFF6A2A) })
vignette(1.2)
glow(330, 150, 120, hex(0xFF6A3A), 0.14)
whole("pepper", 330, 150, 10)
swipe(200, 70, 460, 230, 20, 6)
swipe(230, 240, 440, 60, -16, 5, WHITE, hex(0xFFB03A))
splash(330, 150, 22, juice("pepper"))
spray(330, 150, 0.5, juice("pepper"), 12, 120)
spray(330, 150, -2.6, juice("pepper"), 10, 110)
c:bar(220, 40, 220, 14, 0.18, hex(0xD02A2A))
c:text("BIG PEPPER", 330, 28, WHITE, { align = "center", outline = O })
big(Art.get("samurai_slash1"), 105, 170, 5)
for _, n in { { 250, 96, "-1.2M" }, { 420, 190, "-860K" }, { 250, 196, "CRIT!" } } do
	c:text(n[3], n[1], n[2], GOLD, { scale = 2, outline = O, align = "center" })
end
cap("BEAT THE", 16, 10, 3, WHITE, PALE, "left")
cap("BIG FRUIT!", 240, 222, 4, hex(0xFF8A3A), RED)
shot("thumb02_boss")

------------------------------------------------------------------ 3. JUICE = COINS!
wall("default", 0.2)
stains(9, STAIN)
vignette(1.1)
glow(240, 165, 110, GOLD, 0.1)
-- fruits cut above, juice pours into a big bottle, coins burst out
slice("peach", 140, 72, 4, 0, 4, 16, 150)
slice("apple", 340, 66, 4, A8, 4, 16, 150)
for k = 0, 9 do
	c:disc(240 + floor(sin(k) * 3), 96 + k * 6, 4, O)
	c:disc(240 + floor(sin(k) * 3), 96 + k * 6, 3, juice("apple"))
end
big(Art.bottle(fruit("apple").juice), 240, 170, 8)
for _ = 1, 26 do
	local a = -pi / 2 + (random() - 0.5) * 2.6
	local d = 60 + random() * 120
	big(Art.get("coin"), 240 + cos(a) * d * 1.3, 175 + sin(a) * d * 0.7 + 30, random(2, 4))
end
for _, n in { { 110, 150, "+2.4T" }, { 380, 140, "+880B" }, { 400, 205, "X3!" } } do
	c:text(n[3], n[1], n[2], GOLD, { scale = 2, outline = O, align = "center" })
end
cap("JUICE = COINS!", 240, 228, 4, WHITE, GOLD)
shot("thumb03_coins")

------------------------------------------------------------------ 4. 22 WORLDS
wall("dark", 0.15)
stains(8, STAIN)
vignette(1)
do
	local maps = { 1, 2, 3, 5, 6, 12, 18, 22 }
	local TW, TH = 104, 70
	local x0, y0 = floor((W - (TW * 4 + 3 * 10)) / 2), 64
	for k, m in maps do
		local col, row = (k - 1) % 4, floor((k - 1) / 4)
		local x, y = x0 + col * (TW + 10), y0 + row * (TH + 22)
		local src = Art.field(m, Config.Maps[m])
		for yy = 0, TH - 1 do
			buffer.copy(c.buf, ((y + yy) * W + x) * 4, src, ((80 + yy) * W + 186) * 4, TW * 4)
		end
		c:frame(x - 1, y - 1, TW + 2, TH + 2, GOLD)
		c:frame(x - 2, y - 2, TW + 4, TH + 4, O)
		local boss = Config.Maps[m].boss
		-- every world's boss pops out of its frame, cut in two
		cut(boss, x + floor(TW / 2), y + floor(TH / 2) - 2, 3, (k % 2 == 0) and A8 or -A8, 2, 9)
		c:text(string.upper(Config.Maps[m].name), x + floor(TW / 2), y + TH + 4, WHITE, { align = "center", outline = O })
	end
end
cap("22 WORLDS", 240, 8, 5, WHITE, GOLD)
cap("BEAT BOSSES - UNLOCK MAPS", 240, 248, 2, PALE, GOLD)
shot("thumb04_worlds")

------------------------------------------------------------------ 5. REBIRTH
do
	local Rebirth = require(Folder.Rebirth)
	wall("dark", 0.25)
	stains(8, { hex(0xB07AF0), hex(0x7A4AE0), hex(0xFF60B0) })
	vignette(1.1)
	glow(240, 138, 100, hex(0xC8A0FF), 0.16)
	c:ring(240, 138, 66, hex(0xE0C8FF), 0.8)
	c:ring(240, 138, 70, hex(0xB07AF0), 0.6)
	big(Rebirth.icon(), 240, 138, 7)
	slice("moonfruit", 120, 92, 4, -A8, 4, 16, 150, WHITE, hex(0xC8A0FF))
	slice("prism", 370, 196, 4, A8, 4, 16, 150, WHITE, hex(0xC8A0FF))
	big(Art.get("samurai_idle"), 82, 186, 5)
	big(Art.get("samurai_idle"), 398, 100, 4, 0, true)
	cap("REBIRTH", 240, 8, 5, WHITE, hex(0xE0C8FF))
	cap("X10 COINS", 16, 236, 3, GOLD, hex(0xFFB03A), "left")
	cap("X5.5 DMG", 464, 236, 3, hex(0xFF8A7A), RED, "right")
	shot("thumb05_rebirth")
end

------------------------------------------------------------------ 6. 23 BLADES (every blade leaves its own swipe)
do
	wall("default", 0.3)
	stains(8, STAIN)
	vignette(1.1)
	-- colored swipes like a blade picker
	local trails = {
		{ 20, 82, 310, 62, WHITE, ICE },
		{ 30, 120, 330, 90, hex(0xFFE45A), hex(0xFFA03A) },
		{ 20, 175, 320, 150, WHITE, hex(0x7FE4FF) },
		{ 40, 230, 330, 205, hex(0xFFD8F0), hex(0xFF8AD8) },
	}
	for _, t in trails do swipe(t[1], t[2], t[3], t[4], -10, 6, t[5], t[6]) end
	local ids = { "frost", "ember", "sakura", "lunar", "nebula", "spirit", "crown", "thunder", "void", "solar", "aurora", "infinity" }
	for i, id in ids do
		local col, row = (i - 1) % 3, floor((i - 1) / 3)
		local x, y = 352 + col * 44, 56 + row * 50
		local spr = Art.has("blade_" .. id) and Art.get("blade_" .. id) or Art.icon("sword")
		c:panel(x - 19, y - 19, 38, 38, hex(0x3A2418))
		big(spr, x, y, 2)
	end
	slice("dragon", 220, 120, 4, -A8, 4, 16, 140, hex(0xFFE45A), hex(0xFFA03A))
	big(Art.get("samurai_slash2"), 110, 190, 5)
	cap("23 BLADES", 16, 8, 4, GOLD, hex(0xFFB03A), "left")
	cap("COLLECT THEM ALL", 16, 246, 2, WHITE, PALE, "left")
	shot("thumb06_blades")
end

------------------------------------------------------------------ 7. EPIC POWERS
do
	wall("dark", 0.2)
	stains(8, STAIN)
	vignette(1.1)
	for k = 9, 1, -1 do
		local x, y = 60 + k * 30, 116 + floor(sin(k * 0.9) * 20)
		big(Art.get("dragon_body"), x, y, 3, floor(sin(k * 0.9) * 2) * A8 * 0.5)
	end
	big(Art.get("dragon_head"), 52, 112, 4, 0, true)
	bolt(360, 0, 330, 140)
	bolt(430, 0, 440, 160)
	slice("starfruit", 335, 150, 4, A8, 4, 16, 140)
	slice("kiwi", 440, 182, 3, -A8, 3, 12, 90)
	big(Art.get("shuriken"), 250, 60, 4, A8)
	swipe(160, 80, 250, 60, 6, 3)
	big(Art.get("windbomb"), 110, 214, 5)
	big(Art.get("magnet"), 400, 232, 4)
	big(Art.get("samurai_slash2"), 230, 175, 5)
	cap("EPIC POWERS!", 240, 8, 4, WHITE, hex(0x9AE0FF))
	shot("thumb07_powers")
end

------------------------------------------------------------------ 8. 140+ UPGRADES
do
	wall("default", 0.3)
	stains(8, STAIN)
	vignette(1.1)
	local icons = { "sword", "heart", "coin", "clock", "skull", "cards", "melon", "basket", "tree", "clone", "area", "sword2" }
	local cols = { hex(0x4A8AE0), hex(0xE8483A), hex(0xE0A82A), hex(0x5CC84A), hex(0xB07AF0), hex(0xF58A3A) }
	for i, ic in icons do
		local col, row = (i - 1) % 4, floor((i - 1) / 4)
		local x, y = 250 + col * 54, 66 + row * 56
		local cc = cols[(i - 1) % #cols + 1]
		c:panel(x - 20, y - 20, 40, 40, cc)
		big(Art.icon(ic), x, y - 2, 2)
		c:text(tostring(random(5, 25)) .. "/25", x, y + 21, WHITE, { align = "center", outline = O })
		if i % 3 == 1 then
			-- green "+1" arrows flying up from a few nodes
			c:text("+1", x + 14, y - 30, hex(0x8AF07A), { outline = O, scale = 2 })
		end
	end
	slice("melon", 130, 74, 4, -A8, 4, 16, 210)
	big(Art.get("samurai_idle"), 110, 180, 6)
	cap("140+", 16, 8, 4, GOLD, hex(0xFFB03A), "left")
	cap("UPGRADES", 16, 236, 3, WHITE, PALE, "left")
	shot("thumb08_upgrades")
end

------------------------------------------------------------------ 9. FRUIT FRENZY
do
	wall("default", 0.15)
	stains(14, STAIN)
	vignette(1)
	local ids = { "apple", "cherry", "grapes", "lemon", "banana", "peach", "kiwi", "pear", "blueberry", "candyapple", "jellymelon" }
	for _ = 1, 22 do
		whole(ids[random(1, #ids)], random(20, 460), random(50, 250), random(2, 3), (random(0, 4) - 2) * A8)
	end

	for _, g in { { 90, 120, "apple" }, { 400, 110, "peach" } } do
		glow(g[1], g[2], 32, GOLD, 0.18)
		whole(g[3], g[1], g[2], 5, 0, true)
	end
	slice("melon", 250, 140, 5, A8, 5, 24, 420)
	slice("jellymelon", 150, 196, 4, -A8, 4, 16, 140, WHITE, hex(0xFFB0E0))
	slice("candyapple", 330, 206, 4, -A8, 4, 14, 130, WHITE, hex(0xFFB0E0))
	combo("X12 COMBO!", 392, 234, hex(0xFF5A8A))
	cap("FRUIT FRENZY!", 240, 8, 4, WHITE, hex(0xFF8AD8))
	cap("GOLDEN = BIG LOOT", 16, 246, 2, PALE, GOLD, "left")
	shot("thumb09_frenzy")
end

------------------------------------------------------------------ 10. CAN YOU REACH INFINITY?
do
	field(22, 0.3)
	vignette(1.2)
	for k = 1, 3 do c:ring(250, 132, 76 + k * 12, mix(hex(0x9A6AF0), hex(0x7AF0C8), k / 3), 0.5) end
	glow(250, 132, 100, hex(0xFFE07A), 0.12)
	local rainbow = { hex(0xFF5A7A), hex(0xFFB03A), hex(0xFFE84A), hex(0x6CE06A), hex(0x4AB8F0), hex(0x9A6AF0) }
	for i, col in rainbow do splash(250 + (i - 3.5) * 18, 132 + ((i % 2) * 10 - 5), 14, col) end
	slice("infinityfruit", 250, 132, 8, -A8, 5, nil, 420, WHITE, hex(0xFFE07A))
	big(Art.silhouette("samurai_idle"), 76, 196, 5)
	cap("CAN YOU REACH", 240, 8, 3, WHITE, PALE)
	cap("INFINITY?", 476, 224, 4, hex(0xFFE07A), hex(0xFFB03A), "right")
	shot("thumb10_infinity")
end

------------------------------------------------------------------ game icon (2026-12-08, user: "сделай еще иконку игры в таком стиле")
-- 128x128 square at the top-left of the buffer; tools/thumbs.py crops it and scales x4 to 512x512.
local IS = 128
local function iconBase(theme, dark)
	wall(theme or "default", dark or 0.1)
	c:setClip(0, 0, IS - 1, IS - 1)
	for _ = 1, 5 do stain(random(8, IS - 8), random(8, IS - 16), random(6, 12), STAIN[random(1, #STAIN)]) end
	for i = 0, 29 do
		local t = 0.6 * (1 - i / 30) ^ 1.6
		c:shade(0, i, IS, 1, O, t)
		c:shade(0, IS - 1 - i, IS, 1, O, t)
		c:shade(i, 0, 1, IS, O, t)
		c:shade(IS - 1 - i, 0, 1, IS, O, t)
	end
end

-- A: the ronin cuts a watermelon
math.randomseed(5)
iconBase()
glow(78, 60, 44, PALE, 0.1)
cut("melon", 78, 60, 4, -A8, 6, 22)
swipe(0, 92, 127, 40, 0, 4)
big(Art.get("samurai_slash2"), 34, 96, 3)
shot("icon_a_ronin")

-- B: one big watermelon cut in two, nothing else
math.randomseed(9)
iconBase("dark", 0.05)
glow(64, 64, 56, PALE, 0.12)
cut("melon", 64, 64, 4, -A8, 9, 30)
swipe(0, 90, 127, 38, 0, 5)
shot("icon_b_melon")

-- C: watermelon + the name
math.randomseed(13)
iconBase()
glow(64, 50, 44, PALE, 0.1)
cut("melon", 64, 50, 3, -A8, 6, 18)
swipe(0, 76, 127, 24, 0, 4)
cap("JUICE", 64, 84, 2, WHITE, hex(0xFFE7A0))
cap("RONIN", 64, 104, 2, hex(0xFFE7A0), hex(0xFF8A3A))
shot("icon_c_name")
c:setClip()
