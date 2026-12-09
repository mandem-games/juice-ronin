-- Maps 9-22 art (2026-12-08): every new map's hunt field with fruits and its big fruit (boss, drawn 3x), a clean field
-- strip of all 14 deco kinds, a contact sheet of the new sprites (fruits normal / golden / halves / 3x, tree icons,
-- pegs 9-15, blades, ui_rebirth) and the map panel pages that show the new previews.
--   python -I -X utf8 tools/shot.py tools/shots/art_maps22.luau
math.randomseed(22)
local floor = math.floor
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local function label(s, x, y, c) canvas:text(s, x, y, c or WHITE, { outline = O, small = true }) end
ctx.data.tree = { root = 1, dmg = 3, star = 1, shuriken = 1, bomb = 1, magnet = 1 }
ctx.data.unlocked = #Config.Maps

local function nearestTo(sc, x, y)
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and e.kind ~= "item" then
			local d = (e.x - x) ^ 2 + (e.y - y) ^ 2
			if d < bd then best, bd = e, d end
		end
	end
	return best
end

-- 1) hunts: let fruits fill the field, then call the big fruit and keep the samurai busy elsewhere
for m = 9, #Config.Maps do
	ctx.go("Hunt", { map = m })
	local sc = ctx._scene
	move(240, 200)
	for _ = 1, 200 do sc.stamina = sc.s.maxStamina frames(1) end
	sc:spawnBoss()
	for i = 1, 70 do
		sc.stamina = sc.s.maxStamina
		local t = nearestTo(sc, 240, 140)
		if t and t.kind ~= "boss" and i % 20 == 1 then move(t.x, t.y) end
		frames(1)
	end
	shot(string.format("m22_hunt%02d", m))
end

-- 2) clean field strip: the middle of each new field side by side (2 rows x 7), name under it
canvas:clear(Canvas.hex(0x201820))
for i = 0, 13 do
	local m = 9 + i
	local src = Art.field(m, Config.Maps[m])
	local cw, ch = 64, 116
	local dx, dy = 4 + (i % 7) * 68, 6 + floor(i / 7) * 132
	local sx, sy = 40 + (i * 23) % 330, 60
	for y = 0, ch - 1 do
		for x = 0, cw - 1 do
			canvas:px(dx + x, dy + y, buffer.readu32(src, ((sy + y) * 480 + sx + x) * 4))
		end
	end
	canvas:frame(dx - 1, dy - 1, cw + 2, ch + 2, O)
	label(Config.Maps[m].deco, dx + 2, dy + ch + 2)
end
shot("m22_decos")

-- 3) contact sheet
local NEW = {}
local started = false
for _, f in Config.Fruits do
	if f.id == "pineapple" then started = true end
	if started then table.insert(NEW, f) end
end
canvas:copyFrom(Art.backdrop(0x2A2230))
for i, f in NEW do
	local col, row = (i - 1) % 7, floor((i - 1) / 7)
	local x, y = 6 + col * 68, 4 + row * 36
	local s = Art.get(f.sprite)
	canvas:blit(s, x, y + 20 - s.h)
	canvas:blit(Art.golden(f.sprite), x + 22, y + 20 - s.h)
	local t, b = Art.halves(f.sprite, f.juice)
	canvas:blit(t, x + 44, y + 2); canvas:blit(b, x + 46, y + 14)
	canvas:blit(Art.icon(f.id), x + 2, y + 22)
	canvas:blit(Art.bottle(f.juice), x + 20, y + 22)
end
for t = 0, 15 do canvas:blit(Art.get("peg" .. t), 6 + t * 11, 150) end
canvas:blit(Art.get("ui_blades"), 190, 146); canvas:blit(Art.get("ui_scroll"), 210, 146); canvas:blit(Art.get("ui_rebirth"), 230, 146)
canvas:blit(Art.get("ui_rebirth"), 254, 140, { scale = 2 })
for i = 10, #Config.Blades do
	local b = Config.Blades[i]
	local k = i - 10
	local x, y = 6 + floor(k / 7) * 236, 174 + (k % 7) * 13
	canvas:blit(Art.icon(b.icon), x, y)
	canvas:blit(Art.get("blade_" .. b.id), x + 16, y + 2)
	label(b.name, x + 44, y + 2)
end
shot("m22_sheet")

-- big fruits at boss scale (3x)
canvas:copyFrom(Art.backdrop(0x2A2230))
for i = 1, 14 do
	local f = Config.FruitIndex[Config.Maps[8 + i].boss]
	local s = Art.get(f.sprite)
	local col, row = (i - 1) % 7, floor((i - 1) / 7)
	local x, y = 8 + col * 67, 10 + row * 130
	canvas:blit(s, x + floor((60 - s.w * 3) / 2), y + 60 - s.h * 3, { scale = 3 })
	label(string.upper(f.name), x, y + 66)
end
for i = 1, 14 do
	local f = NEW[(i - 1) * 2 + 1]
	local s = Art.get(f.sprite)
	local x = 8 + (i - 1) * 33
	canvas:blit(s, x, 232 - s.h, { scale = 2 })
end
shot("m22_bosses")

-- 4) map panel pages with the new previews
local MapPanel = require({ __mod = "MapPanel" })
local mp = MapPanel.new(ctx)
ctx.data.map = 12
ctx.data.bosses = {}
for m = 1, 20 do ctx.data.bosses[m] = true end
mp.open = true
local function mpFrames(n)
	for _ = 1, n do
		ctx.time += 1 / 60
		mp:update(1 / 60, input)
		canvas:copyFrom(Art.wall())
		mp:draw(canvas)
		input.pressed = false; input.released = false
		table.clear(input.keys)
	end
end
move(470, 5)
for p = 2, 3 do
	if mp.setPage then mp:setPage(p) end
	mpFrames(60)
	shot("m22_mappanel_p" .. p)
end
