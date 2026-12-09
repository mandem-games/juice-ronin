-- MOCK (2026-12-08): the pachinko board read as a casino ("все равно выглядит как казик"). User: replace it with
-- customers who buy the juice, the bottles are thrown to them, our upgrades adapted to them. This driver draws the
-- normal shop and paints a juice-stand street over the board rect, for approval only (no game code uses it).
-- python -I -X utf8 tools/shot.py tools/shots/stand_mock.luau
math.randomseed(7)
ctx.fakeDaily.canClaim = false
local d = ctx.data
d.money = 1650
d.seeds = 6
d.stock = { apple = 300, cherry = 120, grapes = 40 }
d.tree = { root = 1, juicer = 3, spout = 1, silver = 2, vendor = 1 }
ctx.go("Shop", {})
move(470, 260)
frames(40)

local c = canvas
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, sin, cos, max, min, abs = math.floor, math.sin, math.cos, math.max, math.min, math.abs
local GOLD, PALE = hex(0xFFD23A), hex(0xFFF2A0)
local X0, Y0, X1, Y1 = 90, 38, 361, 246 -- old board rect incl. its frame
local GY = 232 -- street ground line (feet)

local function blend(x, y, w, h, col, t) c:shade(x, y, w, h, col, t) end
local function bdisc(cx, cy, r, col, t)
	for y = -r, r do
		for x = -r, r do
			if x * x + y * y <= r * r + r then
				local px, py = floor(cx + x), floor(cy + y)
				if px >= X0 and px <= X1 and py >= Y0 and py <= Y1 then c:px(px, py, mix(c:get(px, py), col, t)) end
			end
		end
	end
end

c:setOffset(0, 0)
c:setClip(X0, Y0, X1, Y1)

------------------------------------------------------------------ street backdrop
-- sky
for y = Y0, 120 do
	c:rect(X0, y, X1 - X0 + 1, 1, mix(hex(0x6CBCEB), hex(0xCDEFF7), (y - Y0) / (120 - Y0)))
end
local function cloud(x, y, w)
	c:rect(x, y, w, 4, WHITE)
	c:rect(x + 3, y - 3, w - 8, 3, WHITE)
	c:rect(x + 6, y - 5, floor(w / 3), 2, WHITE)
	c:rect(x, y + 4, w, 1, hex(0xB8E2F2))
end
cloud(120, 58, 30); cloud(220, 50, 22); cloud(290, 66, 26)
-- far hills
for x = X0, X1 do
	local h = floor(12 + 6 * sin(x * 0.045) + 4 * sin(x * 0.11))
	c:rect(x, 112 - h, 1, h + 10, hex(0x7FB878))
	c:px(x, 112 - h, hex(0xA2D29A))
end
-- back fence between the houses
c:rect(X0, 118, X1 - X0 + 1, 86, hex(0x9CC48E))
c:rect(X0, 140, X1 - X0 + 1, 64, hex(0xA88660))
for fx = X0, X1, 6 do c:rect(fx, 140, 1, 64, hex(0x8A6A48)) end
c:rect(X0, 140, X1 - X0 + 1, 2, hex(0x6A4A30))
-- houses (machiya fronts)
local function house(x, w, top, wall, roof)
	local base = 204
	c:rect(x, top, w, base - top, O)
	c:rect(x + 1, top + 1, w - 2, base - top - 1, wall)
	-- beams
	for bx = x + 1, x + w - 3, 14 do c:rect(bx, top + 1, 2, base - top - 1, hex(0x5A3A2A)) end
	c:rect(x + 1, top + 14, w - 2, 2, hex(0x5A3A2A))
	-- lattice window
	local wx, wy = x + 6, top + 20
	c:rect(wx - 1, wy - 1, w - 12 + 2, 16, O)
	c:rect(wx, wy, w - 12, 14, hex(0x8A6A4A))
	for lx = wx + 2, wx + w - 14, 3 do c:rect(lx, wy, 1, 14, hex(0x5A3A2A)) end
	-- roof (dark tiles, overhang)
	c:rect(x - 5, top - 9, w + 10, 10, O)
	c:rect(x - 4, top - 8, w + 8, 8, roof)
	c:rect(x - 4, top - 8, w + 8, 1, mix(roof, WHITE, 0.3))
	for tx = x - 4, x + w + 3, 4 do c:rect(tx, top - 6, 1, 6, mix(roof, O, 0.3)) end
	-- noren curtain over the door
	c:rect(x + 4, top + 38, 22, 12, hex(0x2E4A8A))
	c:rect(x + 14, top + 38, 1, 12, hex(0x1E2E5A))
	c:rect(x + 9, top + 42, 3, 3, WHITE)
end
house(92, 58, 118, hex(0xEADCB8), hex(0x45465E))
house(160, 64, 108, hex(0xE2CFA6), hex(0x5A3E3E))
house(234, 56, 122, hex(0xEFE3C4), hex(0x3E4E5E))
-- lantern string across the street
for x = X0, X1 do
	local y = floor(84 + 8 * sin((x - X0) / (X1 - X0) * math.pi))
	c:px(x, y, hex(0x3A2A2A))
end
for i = 0, 8 do
	local x = X0 + 14 + i * 30
	local y = floor(84 + 8 * sin((x - X0) / (X1 - X0) * math.pi)) + 1
	c:rect(x - 3, y, 8, 11, O)
	c:rect(x - 2, y + 1, 6, 9, hex(0xE8483A))
	c:rect(x - 2, y + 3, 6, 1, hex(0xB83030)); c:rect(x - 2, y + 6, 6, 1, hex(0xB83030))
	c:rect(x - 1, y + 1, 1, 9, hex(0xFF8A6A))
	c:rect(x - 1, y + 10, 4, 1, hex(0x3A2A2A))
	bdisc(x + 1, y + 5, 9, hex(0xFFD080), 0.12)
end
-- street ground
c:rect(X0, 204, X1 - X0 + 1, Y1 - 204 + 1, hex(0xC9A16C))
c:rect(X0, 204, X1 - X0 + 1, 2, hex(0xA88050))
for i = 1, 70 do
	local sx, sy = math.random(X0, X1), math.random(208, Y1)
	c:rect(sx, sy, 3, 1, hex(0xB48C5A))
end

------------------------------------------------------------------ the stand (right, in front of the machine)
local function stand()
	-- inside of the stall: dark wooden back wall with a shelf of fruit crates
	c:rect(296, 115, 66, 72, hex(0x4A2E1C))
	for wy = 120, 184, 8 do c:rect(296, wy, 66, 1, hex(0x3A2214)) end
	c:rect(300, 140, 58, 3, hex(0x7A4A2A))
	-- posts and awning
	c:rect(292, 112, 5, 120, O); c:rect(293, 113, 3, 118, hex(0x7A4A2A))
	c:rect(286, 104, 80, 12, O)
	c:rect(287, 105, 78, 10, hex(0x9A5A2A))
	c:rect(287, 105, 78, 1, hex(0xC8884A))
	-- noren with a juice drop crest
	for i = 0, 3 do
		local nx = 290 + i * 18
		c:rect(nx, 115, 17, 22, O)
		c:rect(nx + 1, 115, 15, 21, hex(0xE85A2A))
		c:rect(nx + 1, 115, 15, 2, hex(0xB8401E))
	end
	c:rect(318, 121, 6, 7, WHITE); c:rect(319, 119, 4, 2, WHITE); c:rect(320, 118, 2, 1, WHITE)
	c:px(319, 123, hex(0xE85A2A))
end
stand()

-- samurai behind the counter, facing the street, arm up with a bottle
local sam = Art.samurai("samurai_idle", "default")
c:blit(sam, 300, 150, { flip = true, scale = 2 })
-- counter
c:rect(286, 186, 80, 48, O)
c:rect(287, 187, 78, 6, hex(0xC8884A))
c:rect(287, 187, 78, 1, hex(0xF0B878))
c:rect(287, 193, 78, 40, hex(0x8A5A30))
for px = 291, 362, 9 do c:rect(px, 193, 1, 40, hex(0x6A4022)) end
c:rect(287, 193, 78, 2, hex(0x5A3418))
-- bottles waiting on the counter
local juiceApple = hex(Config.FruitIndex.apple.juice)
local juiceCherry = hex(Config.FruitIndex.cherry.juice)
local juiceGrape = hex(Config.FruitIndex.grapes.juice)
local bA, bC, bG = Art.bottle(Config.FruitIndex.apple.juice), Art.bottle(Config.FruitIndex.cherry.juice), Art.bottle(Config.FruitIndex.grapes.juice)
c:blit(bA, 340, 177); c:blit(bC, 349, 177); c:blit(bG, 330, 177)

------------------------------------------------------------------ customers (chibi, 2x fat pixels, facing right)
local U = 2
local SKIN = hex(0xF4C49C)
local function chibi(x, o)
	local bw, bh, hs = o.w or 6, o.h or 6, o.head or 5
	local hatH = o.hatH or 2
	local legH = 2
	local H = hatH + hs + bh + legH
	local ox, oy = x, GY - H * U
	local parts = {}
	local function P(fx, fy, fw, fh, col) table.insert(parts, { fx, fy, fw, fh, col }) end
	local hx = floor((bw - hs) / 2) + 1
	local hy = hatH
	local by = hatH + hs
	-- legs
	P(1, by + bh, 2, legH, o.legs or hex(0x3A2A3A))
	P(bw - 3, by + bh, 2, legH, o.legs or hex(0x3A2A3A))
	-- body
	P(0, by, bw, bh, o.body)
	-- raised arm (catching) or arm at the side
	if o.catch then
		P(bw - 1, by - 3, 2, 4, o.sleeve or o.body)
		P(bw - 1, by - 4, 2, 1, SKIN)
	else
		P(bw - 1, by + 1, 2, 3, o.sleeve or o.body)
		P(bw - 1, by + 4, 2, 1, SKIN)
	end
	-- head
	P(hx, hy, hs, hs, SKIN)
	-- hats / hair
	local hat = o.hat
	if hat == "kasa" then
		P(hx - 2, hy - 1, hs + 4, 1, hex(0xD8B060))
		P(hx - 1, hy - 2, hs + 2, 1, hex(0xD8B060))
		P(hx + 1, hy - 3, hs - 2, 1, hex(0xC89A48))
	elseif hat == "eboshi" then
		P(hx, hy - 1, hs, 2, hex(0x26222E))
		P(hx + 1, hy - 4, hs - 2, 3, hex(0x26222E))
	elseif hat == "topknot" then
		P(hx, hy, hs, 2, o.hair)
		P(hx, hy, 1, 3, o.hair)
		P(hx + floor(hs / 2) - 1, hy - 2, 2, 2, o.hair)
	elseif hat == "crown" then
		P(hx, hy - 1, hs, 2, GOLD)
		P(hx, hy - 3, 1, 2, GOLD); P(hx + floor(hs / 2), hy - 3, 1, 2, GOLD); P(hx + hs - 1, hy - 3, 1, 2, GOLD)
	elseif hat == "hair" then
		P(hx, hy, hs, 2, o.hair)
		P(hx, hy, 2, 4, o.hair)
	end
	-- outline pass (1 screen px), then fill
	for _, p in parts do
		c:rect(ox + p[1] * U - 1, oy + p[2] * U - 1, p[3] * U + 2, p[4] * U + 2, O)
	end
	for _, p in parts do
		c:rect(ox + p[1] * U, oy + p[2] * U, p[3] * U, p[4] * U, p[5])
	end
	-- details: sash, collar, face
	c:rect(ox, oy + (by + floor(bh / 2)) * U, bw * U, U, o.sash or hex(0x2A2A3A))
	c:rect(ox + floor(bw / 2) * U, oy + by * U, U, U, mix(o.body, WHITE, 0.5))
	c:rect(ox, oy + by * U, bw * U, 1, mix(o.body, WHITE, 0.3))
	local fx, fy = ox + (hx + hs) * U, oy + hy * U
	local eyeY = fy + (hat == "kasa" and 5 or 5)
	c:rect(fx - 3, eyeY, 1, 2, O)
	c:rect(fx - 7, eyeY, 1, 2, O)
	c:px(fx - 2, eyeY + 3, hex(0xF08A8A))
	if o.happy then c:rect(fx - 6, eyeY + 4, 3, 1, O) end
	if hat == nil then c:px(ox + (hx + 1) * U, oy + hy * U + 1, WHITE) end -- bald shine
	-- shadow
	blend(ox - 1, GY, bw * U + 4, 2, O, 0.25)
	-- extras
	if o.extra == "pouch" then
		c:rect(ox + 1, oy + (by + 3) * U, 6, 6, O); c:rect(ox + 2, oy + (by + 3) * U + 1, 4, 4, GOLD)
	elseif o.extra == "beads" then
		for i = 0, 3 do c:px(ox + 3 + i * 2, oy + by * U + 2 + (i % 2), hex(0x6A3A2A)) end
	elseif o.extra == "fan" then
		c:rect(ox - 3, oy + (by + 1) * U, 5, 5, O); c:rect(ox - 2, oy + (by + 1) * U + 1, 3, 3, hex(0xE8483A))
	end
	return ox + (bw - 1) * U + 2, oy + (by - 4) * U -- hand position (screen)
end

-- golden daimyo arriving (LUCKY pass regular): glow behind
bdisc(112, 212, 18, hex(0xFFE08A), 0.35)
local queue = {
	{ x = 100, o = { body = hex(0xE8B830), sash = hex(0xC02A2A), hat = "crown", w = 7, h = 7, head = 5, legs = hex(0x8A5A1A) } },
	{ x = 134, o = { body = hex(0x7A3EA8), sash = hex(0xE8C030), hat = "eboshi", w = 7, h = 7, head = 5, hatH = 4, extra = "fan", catch = true, happy = true } },
	{ x = 166, o = { body = hex(0x5C8A3A), sash = hex(0x3A2A1A), hat = "kasa", w = 6, h = 6, head = 5, hatH = 3 } },
	{ x = 196, o = { body = hex(0xE8603A), sash = hex(0xFFD23A), hat = "topknot", hair = hex(0x2A1E1E), w = 5, h = 4, head = 5, catch = true, happy = true } },
	{ x = 220, o = { body = hex(0xF0902A), sash = hex(0x8A3A1A), w = 6, h = 7, head = 5, hatH = 0, extra = "beads" } },
	{ x = 250, o = { body = hex(0x3A6AB8), sash = hex(0xE8C030), hat = "hair", hair = hex(0x3A2A1E), w = 8, h = 7, head = 5, extra = "pouch", catch = true, happy = true } },
}
local hands = {}
for i, q in queue do
	local hxp, hyp = chibi(q.x, q.o)
	hands[i] = { hxp, hyp }
end

------------------------------------------------------------------ bottles in the air + payouts
local HAND = { 306, 156 } -- samurai's throwing hand
local function arc(toX, toY, t, bottle, peak)
	-- dotted trail from the hand to the customer, bottle at fraction t
	local function at(u)
		local x = HAND[1] + (toX - HAND[1]) * u
		local y = HAND[2] + (toY - HAND[2]) * u - peak * 4 * u * (1 - u)
		return x, y
	end
	for k = 0, floor(t * 20) do
		local u = k / 20
		local x, y = at(u)
		if k % 2 == 0 then blend(floor(x), floor(y), 2, 2, WHITE, 0.25 + 0.5 * u) end
	end
	local bx, by = at(t)
	c:blit(bottle, floor(bx), floor(by), { center = true, rot = -t * 4 })
end
arc(hands[5][1] + 4, hands[5][2] - 6, 0.55, bC, 34)
arc(hands[3][1] + 4, hands[3][2] - 6, 0.78, bG, 46)
arc(hands[1][1], hands[1][2] - 10, 0.35, bA, 60)
-- caught: bottle in the hand of the front customer, the kid and the noble
c:blit(bA, hands[6][1] - 2, hands[6][2] - 8)
c:blit(bG, hands[4][1] - 2, hands[4][2] - 8)
c:blit(bC, hands[2][1] - 2, hands[2][2] - 8)

local coin = Art.get("coin")
local function pay(x, y, s, big)
	local w = Canvas.textWidth(s, 1, not big)
	c:blit(coin, x - floor(w / 2) - 9, y + (big and 1 or 0))
	c:text(s, x + 1, y, big and GOLD or PALE, { small = not big, outline = O, align = "center" })
end
pay(hands[6][1] - 6, hands[6][2] - 26, "+36")
pay(hands[4][1] - 4, hands[4][2] - 24, "+9")
pay(hands[2][1] - 6, hands[2][2] - 30, "+180", true)
-- coin sparks around the noble
for i = 0, 5 do
	local a = i / 6 * math.pi * 2
	c:blit(coin, floor(hands[2][1] - 4 + cos(a) * 14), floor(hands[2][2] - 14 + sin(a) * 8))
end
-- heart over the kid
local hx, hy = hands[4][1] - 12, hands[4][2] - 34
for _, p in { { 0, 0 }, { 1, 0 }, { 3, 0 }, { 4, 0 }, { -1, 1 }, { 5, 1 }, { -1, 2 }, { 5, 2 }, { 0, 3 }, { 4, 3 }, { 1, 4 }, { 3, 4 }, { 2, 5 } } do
	c:px(hx + p[1], hy + p[2], O)
end
c:rect(hx, hy + 1, 5, 2, hex(0xF0506A)); c:rect(hx + 1, hy + 3, 3, 1, hex(0xF0506A)); c:px(hx + 2, hy + 4, hex(0xF0506A))
c:px(hx + 2, hy + 1, hex(0xF0506A)); c:px(hx + 1, hy, hex(0xF0506A)); c:px(hx + 3, hy, hex(0xF0506A))
c:px(hx + 1, hy + 1, WHITE)

-- frame: wooden shop window around the street
c:setClip()
c:rect(X0 - 1, Y0 - 1, X1 - X0 + 3, 4, O)
c:rect(X0, Y0, X1 - X0 + 1, 2, hex(0x9A6A3A))
c:rect(X0 - 1, Y1 - 1, X1 - X0 + 3, 3, O)
c:rect(X0 - 1, Y0, 3, Y1 - Y0, O)
c:rect(X0, Y0, 1, Y1 - Y0, hex(0x9A6A3A))

shot("stand_mock")
