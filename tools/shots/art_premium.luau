-- Contact sheets for the premium art API (Art.samurai / slash / juice / bottleSkin / wall / boardColors /
-- frameColors / skinPreview / store icons / robux). python -I -X utf8 tools/shot.py tools/shots/art_premium.luau
local floor = math.floor
local Premium = require(Folder.Premium)
local hex, mix, O, WHITE = Canvas.hex, Canvas.mix, Canvas.OUTLINE, Canvas.WHITE
local SKINS = { "default", "ninja", "knight", "cat", "gold" }
local FRAMES = { "samurai_idle", "samurai_run1", "samurai_run2", "samurai_slash1", "samurai_slash2" }
local function label(s, x, y, c) canvas:text(s, x, y, c or WHITE, { outline = O, small = true }) end

------------------------------------------------------------------ 1: samurai skins on the hunt field
canvas:copyFrom(Art.field(1, Config.Maps[1]))
for r, skin in SKINS do
	local y = 22 + (r - 1) * 30
	label(string.upper(skin), 20, y + 9)
	for f, fr in FRAMES do
		canvas:blit(Art.samurai(fr, skin), 76 + (f - 1) * 32, y)
	end
	canvas:blit(Art.samurai("samurai_run1", skin), 240, y, { flip = true })
end
for i, skin in SKINS do
	canvas:blit(Art.samurai("samurai_idle", skin), 280 + ((i - 1) % 3) * 64, 22 + floor((i - 1) / 3) * 56, { scale = 2 })
end
for i, skin in SKINS do
	canvas:blit(Art.samurai("samurai_slash2", skin), 290 + (i - 1) * 34, 140)
end
-- identity checks
assert(Art.samurai("samurai_idle", "default") == Art.get("samurai_idle"))
assert(Art.samurai("samurai_idle", "nope") == Art.get("samurai_idle"))
assert(Art.samurai("samurai_run2", "ninja") == Art.samurai("samurai_run2", "ninja"))
shot("art_premium_samurai")

------------------------------------------------------------------ 2: slash colors, juice, bottles, frames, boards
canvas:copyFrom(Art.backdrop(0x2A2230))
label("SLASH", 6, 4)
for i, skin in { "default", "fire", "ice", "rainbow" } do
	local x = 6 + (i - 1) * 58
	for k = 0, 7 do
		local m, a = Art.slash(skin, k * 0.1)
		canvas:rect(x + k * 6, 16, 5, 5, m)
		canvas:rect(x + k * 6, 22, 5, 3, a)
	end
	-- an arc like the hunt draws it (outer main, inner accent)
	local m, a = Art.slash(skin, 0.3)
	for t = 0, 40 do
		local ang = -math.pi * 0.9 + t / 40 * math.pi * 0.8
		canvas:px(x + 24 + floor(math.cos(ang) * 20), 50 + floor(math.sin(ang) * 20), m)
		canvas:px(x + 24 + floor(math.cos(ang) * 19), 50 + floor(math.sin(ang) * 19), m)
		canvas:px(x + 24 + floor(math.cos(ang) * 16), 50 + floor(math.sin(ang) * 16), a)
	end
	label(string.upper(skin), x, 54)
end
label("JUICE", 244, 4)
local JUICES = { 0xE8483A, 0xB0203A, 0x8B4FC8, 0xF2D640, 0x6CCB4A, 0xF0F0E0 }
for r, skin in { "default", "neon", "gold", "confetti" } do
	local y = 16 + (r - 1) * 12
	label(string.sub(string.upper(skin), 1, 4), 244, y + 1)
	for j, jh in JUICES do
		for n = 0, 3 do
			canvas:rect(276 + (j - 1) * 33 + n * 8, y, 7, 9, Art.juice(jh, skin, n))
		end
	end
end
label("BOTTLES", 6, 68)
for r, skin in { "default", "glass", "gold", "glow" } do
	local y = 80 + (r - 1) * 24
	label(string.upper(skin), 6, y + 6)
	for j, jh in JUICES do
		local b = Art.bottleSkin(jh, skin)
		canvas:blit(b, 52 + (j - 1) * 12 + 5, y + 6, { center = true })
		canvas:blit(b, 132 + (j - 1) * 20 + 7, y + 10, { center = true, scale = 2 })
	end
end
assert(Art.bottleSkin(0xE8483A, "default") == Art.bottle(0xE8483A))
label("FRAMES", 260, 68)
for i, f in { "default", "gold", "fire", "ice" } do
	local fc = Art.frameColors(f)
	local y = 80 + (i - 1) * 18
	canvas:rect(260, y, 150, 15, fc.outer)
	canvas:rect(261, y + 1, 148, 13, fc.inner)
	canvas:rect(262, y + 2, 146, 11, hex(0x5E3B22))
	local nameC = (i == 2 and Art.NAME_VIP) or (i == 3 and Art.NAME_CLUB) or WHITE
	canvas:text(string.upper(f) .. (i == 2 and " VIP" or (i == 3 and " CLUB" or "")), 266, y + 3, nameC, { outline = O, small = true })
end
label("BOARDS", 260, 156)
for i, th in { "default", "dark", "bamboo", "marble" } do
	local bc = Art.boardColors(th)
	local x = 260 + (i - 1) * 54
	canvas:panel(x, 168, 50, 40, bc.frame)
	canvas:rect(x + 4, 172, 42, 32, bc.frameLo)
	canvas:rect(x + 5, 173, 40, 30, bc.back)
	for yy = 177, 200, 6 do
		for xx = x + 8, x + 42, 6 do canvas:px(xx, yy, bc.peg) end
	end
	canvas:blit(Art.get("peg0"), x + 10, 182); canvas:blit(Art.get("peg1"), x + 30, 182); canvas:blit(Art.get("peg2"), x + 20, 192)
	canvas:rect(x + 3, 168 + 1, 44, 1, bc.frameHi)
	label(string.upper(th), x, 212)
end
shot("art_premium_fx")

------------------------------------------------------------------ 3: walls (full frame each, with a mock board in its colors)
for _, th in { "default", "dark", "bamboo", "marble" } do
	canvas:copyFrom(Art.wall(th))
	local bc = Art.boardColors(th)
	canvas:panel(128, 30, 216, 220, bc.frame)
	canvas:rect(132, 34, 208, 212, bc.frameLo)
	canvas:rect(133, 35, 206, 210, bc.back)
	for yy = 40, 220, 6 do
		for xx = 137 + (floor((yy - 40) / 6) % 2) * 3, 336, 6 do canvas:px(xx, yy, bc.peg) end
	end
	for row = 0, 9 do
		for col = 0, 9 do
			canvas:blit(Art.get("peg0"), 144 + col * 19 + (row % 2) * 9, 48 + row * 17)
		end
	end
	canvas:blit(Art.get("machine"), 362, 34)
	canvas:blit(Art.get("shelf"), 20, 60)
	canvas:blit(Art.get("vending"), 20, 170)
	label("WALL " .. string.upper(th), 8, 8)
	shot("art_premium_wall_" .. th)
end
-- default wall must stay the original
assert(Art.wall() == Art.wall("default"))

------------------------------------------------------------------ 4: store previews + icons
canvas:copyFrom(Art.backdrop(0x2A2230))
local slots = { "samurai", "sword", "juice", "bottle", "board", "wall", "frame" }
for r, slot in slots do
	local y = 4 + (r - 1) * 28
	label(string.upper(slot), 4, y + 8)
	for i, id in Premium.Cosmetics[slot] do
		local x = 56 + (i - 1) * 30
		canvas:panel(x, y, 28, 27, hex(0x7A5034))
		local p = Art.skinPreview(slot, id)
		canvas:blit(p, x + 14, y + 13, { center = true })
	end
end
-- 2x of a few previews (as the store might show the selected one)
for i, k in { { "samurai", "cat" }, { "sword", "rainbow" }, { "juice", "confetti" }, { "bottle", "glow" }, { "board", "bamboo" } } do
	canvas:blit(Art.skinPreview(k[1], k[2]), 210 + (i - 1) * 52, 4, { scale = 2 })
end
-- skin product icons resolve through Art.get
assert(Art.get("skin_samurai_ninja") == Art.skinPreview("samurai", "ninja"))
-- every icon in the catalog
local names = {}
for _, p in Premium.Products do
	if not string.find(p.icon, "^skin_") then table.insert(names, p.icon) end
end
for _, p in Premium.Passes do table.insert(names, p.icon) end
table.insert(names, Premium.Subscription.icon)
table.sort(names)
for i, n in names do
	assert(Art.has(n), "missing icon " .. n)
	local x, y = 210 + ((i - 1) % 13) * 20, 60 + floor((i - 1) / 13) * 20
	canvas:blit(Art.get(n), x, y)
end
for i, n in names do
	if i <= 14 then canvas:blit(Art.get(n), 210 + (i - 1) % 7 * 38, 128 + floor((i - 1) / 7) * 36, { scale = 2 }) end
end
-- robux price buttons
local rb = Art.get("robux")
for i, price in { 5, 49, 449 } do
	local x = 210 + (i - 1) * 64
	canvas:panel(x, 206, 60, 22, hex(0x3E8A3A))
	local tw = Canvas.textWidth(tostring(price))
	local x0 = x + 30 - floor((rb.w + 3 + tw) / 2)
	canvas:blit(rb, x0, 211)
	canvas:text(tostring(price), x0 + rb.w + 3, 211, WHITE, { outline = O })
end
canvas:blit(rb, 410, 206, { scale = 2 })
shot("art_premium_store")
-- second icons page at 2x (the rest)
canvas:copyFrom(Art.backdrop(0x2A2230))
for i, n in names do
	local x, y = 6 + ((i - 1) % 12) * 39, 6 + floor((i - 1) / 12) * 44
	canvas:blit(Art.get(n), x, y, { scale = 2 })
	label(string.sub(n, 1, 6), x - 2, y + 33)
end
shot("art_premium_icons")
print("icons:", #names)
