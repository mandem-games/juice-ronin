-- Street art check (2026-12-08): the juice stand street that replaces the pachinko board (Street.luau).
-- python -I -X utf8 tools/shot.py tools/shots/street_art.luau
local Street = require(Folder.Street)
local c = canvas
local hex = Canvas.hex
math.randomseed(3)

local B = {
	apple = Art.bottle(Config.FruitIndex.apple.juice),
	cherry = Art.bottle(Config.FruitIndex.cherry.juice),
	grapes = Art.bottle(Config.FruitIndex.grapes.juice),
}
local bl = { B.apple, B.cherry, B.grapes }

local function backdrop(theme)
	c:setOffset(0, 0)
	c:setClip()
	c:copyFrom(Art.wall(theme))
	Street.bakeBackdrop(c, theme)
end

local mode = "mid"
local function lanterns(seed, t)
	math.randomseed(seed)
	for i = 1, Street.NLANT do
		local r = math.random()
		local tier = 0
		if r < 0.55 then tier = 0 elseif r < 0.75 then tier = 1 elseif r < 0.88 then tier = 2 else tier = math.random(3, 8) end
		local kind = nil
		local k = math.random()
		if k < 0.03 then kind = "dup" elseif k < 0.05 then kind = "ref" elseif k < 0.065 then kind = "bomb" end
		if mode == "start" then tier, kind = 0, nil end
		if mode == "late" then tier = math.random(9, 15); if k < 0.12 and not kind then kind = "dup" end end
		Street.drawLantern(c, i, tier, kind, false, 0, t)
	end
end

local function arc(hx, hy, toX, toY, t, bottle, peak)
	local function at(u)
		return hx + (toX - hx) * u, hy + (toY - hy) * u - peak * 4 * u * (1 - u)
	end
	for k = 0, math.floor(t * 20) do
		local x, y = at(k / 20)
		if k % 2 == 0 then Street.blendRect(c, x, y, 2, 2, Canvas.WHITE, 0.25 + 0.5 * k / 20) end
	end
	local bx, by = at(t)
	c:blit(bottle, math.floor(bx), math.floor(by), { center = true, rot = -t * 4 })
end

local function scene(theme, tag)
	backdrop(theme)
	lanterns(11, 0.3)
	Street.drawSamurai(c, "default", 0.7)
	Street.drawCounter(c, theme)
	local CT = Street.COUNTER
	c:blit(B.grapes, CT.x0 + 26, CT.y - 10); c:blit(B.cherry, CT.x0 + 36, CT.y - 10); c:blit(B.apple, CT.x0 + 46, CT.y - 10)
	local looks = { "daimyo", "noble", "farmer", "kid", "monk", "merchant", "collector" }
	local hands = {}
	for s = 1, 7 do
		local o = { t = 0.4 + s * 0.13 }
		if s == 2 or s == 4 or s == 6 then o.catch = true; o.happy = true; o.bottle = bl[s % 3 + 1] end
		local hx, hy = Street.drawCustomer(c, Street.spotX(s), looks[s], o)
		hands[s] = { hx, hy }
	end
	-- a leaving customer in the front lane, a customer walking in
	Street.drawCustomer(c, 150, "kid", { walk = 0.3, flip = true, bottle = B.cherry, gy = Street.LANE_GY })
	local H = Street.HAND
	arc(H[1], H[2], hands[5][1], hands[5][2] - 8, 0.55, B.cherry, 34)
	arc(H[1], H[2], hands[3][1], hands[3][2] - 8, 0.78, B.grapes, 46)
	arc(H[1], H[2], hands[1][1], hands[1][2] - 8, 0.35, B.apple, 60)
	if tag == "street_default" then
		-- walking in from the left edge (clipped by the frame) and a firework burst over the band of spot 6
		Street.drawCustomer(c, 82, "merchant", { walk = 0.3 })
		local Fx = require(Folder.Fx)
		local fx = Fx.new()
		local lx, ly = Street.lanternPos(2 * 23 + 17)
		Street.firework(fx, lx, ly)
		for _ = 1, 8 do fx:update(1 / 60) end
		fx:draw(c)
	end
	shot(tag)
end

scene("default", "street_default")
scene("dark", "street_dark")
scene("bamboo", "street_bamboo")
scene("marble", "street_marble")
mode = "start"
scene("default", "street_start")
mode = "late"
scene("default", "street_late")
scene("dark", "street_late_dark")
mode = "mid"

-- every look in every state (rows = states), on a plain street
local looks = { "kid", "monk", "farmer", "merchant", "noble", "daimyo", "collector" }
local function sheet(states, tag)
	backdrop("default")
	c:setClip(Street.IX0, Street.IY0, Street.IX1, Street.IY1)
	c:rect(Street.IX0, Street.IY0, 300, 210, hex(0xC9A16C))
	for r, st in states do
		local gy = 50 + r * 48
		c:rect(Street.IX0, gy, 270, 1, hex(0xA88050))
		for s, lk in looks do
			local o = table.clone(st)
			o.gy = gy
			Street.drawCustomer(c, Street.spotX(s), lk, o)
		end
	end
	c:setClip()
	shot(tag)
end
sheet({
	{ t = 0 },
	{ catch = true, bottle = B.apple, t = 0 },
	{ catch = true, happy = true, bottle = B.cherry, t = 0.17 },
	{ happy = true, t = 0.5 },
}, "street_looks_a")
sheet({
	{ walk = 0.3, t = 0 },
	{ walk = 0.8, t = 0 },
	{ walk = 0.3, flip = true, bottle = B.grapes },
	{ drink = true, bottle = B.apple, happy = true, t = 0.17 },
}, "street_looks_b")
sheet({
	{ flash = true },
	{ drink = true, flip = true, bottle = B.cherry },
	{ walk = 0.55, flip = true },
	{ catch = true, flip = true, bottle = B.grapes },
}, "street_looks_c")

-- lanterns: row 0 = tiers 0..15 + specials, row 1 = flashing, row 2 = popping, rows 3-5 = tiers again (dark theme later)
local function lanternSheet(theme, tag)
	backdrop(theme)
	local specials = { "dup", "ref", "bomb" }
	for col = 0, 22 do
		for row = 0, 5 do
			local i = row * 23 + col + 1
			local tier, kind = col, nil
			if col > 15 then tier = 0 end
			if col >= 16 and col <= 18 then kind = specials[col - 15] end
			if col >= 19 then tier = col - 17 end
			Street.drawLantern(c, i, tier, kind, row == 1, row == 2 and 0.25 or 0, row * 0.1)
		end
	end
	Street.drawSamurai(c, "default", nil)
	Street.drawCounter(c, theme)
	shot(tag)
end
lanternSheet("default", "street_lanterns")
lanternSheet("dark", "street_lanterns_dark")

-- samurai: idle and throw at 0.1 / 0.35 / 0.6 / 0.85, then skins
local poses = { { nil, "street_sam_idle" }, { 0.1, "street_sam_t1" }, { 0.35, "street_sam_t3" }, { 0.6, "street_sam_t6" }, { 0.85, "street_sam_t8" } }
for _, p in poses do
	backdrop("default")
	Street.drawSamurai(c, "default", p[1], B.cherry)
	Street.drawCounter(c, "default")
	local H = Street.HAND
	c:px(H[1], H[2], hex(0xFF00FF))
	shot(p[2])
end
for _, sk in { "ninja", "knight", "cat", "gold", "triple" } do
	backdrop("default")
	Street.drawSamurai(c, sk, 0.3, B.apple)
	Street.drawCounter(c, "default")
	shot("street_sam_" .. sk .. "_a")
	backdrop("default")
	Street.drawSamurai(c, sk, 0.7)
	Street.drawCounter(c, "default")
	shot("street_sam_" .. sk .. "_b")
end

-- store previews of the board slot
c:setClip()
c:clear(hex(0x3A2A20))
for k, th in { "default", "dark", "bamboo", "marble" } do
	local s = Art.skinPreview("board", th)
	c:blit(s, 20 + (k - 1) * 110, 40, { scale = 4 })
	c:blit(s, 20 + (k - 1) * 110, 150)
end
shot("street_previews")
