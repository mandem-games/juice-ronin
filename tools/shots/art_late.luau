-- Late game art (2026-12-08): maps 7-8 fields, new fruits (normal, golden, halves, boss 3x), charms, pegs, blades,
-- buttons, skin "triple". python -I -X utf8 tools/shot.py tools/shots/art_late.luau
local floor = math.floor
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local function label(s, x, y) canvas:text(s, x, y, WHITE, { outline = O, small = true }) end
local NEW = { "spiritplum", "lotus", "goldapple", "crownmango" }
local JUICE = { spiritplum = 0x8AF0E0, lotus = 0xF59AC8, goldapple = 0xFFC830, crownmango = 0xFF9A2A }
for m = 7, 8 do
	canvas:copyFrom(Art.field(m, Config.Maps[m]))
	for i, n in NEW do
		local x = 40 + (i - 1) * 60
		canvas:blit(Art.get(n), x, 40)
		canvas:blit(Art.golden(n), x + 20, 40)
		local t, b = Art.halves(n, JUICE[n])
		canvas:blit(t, x, 64); canvas:blit(b, x + 3, 76)
	end
	canvas:blit(Art.get(m == 7 and "lotus" or "crownmango"), 300, 40, { scale = 3 })
	canvas:blit(Art.get("charm_bolt"), 380, 50); canvas:blit(Art.get("charm_frost"), 400, 50)
	canvas:blit(Art.samurai("samurai_idle", "triple"), 200, 140)
	canvas:blit(Art.samurai("samurai_slash2", "triple"), 240, 140)
	canvas:blit(Art.samurai("samurai_run1", "triple"), 160, 140, { flip = true })
	shot("art_late_map" .. m)
end
-- icons / pegs / blades / buttons
canvas:copyFrom(Art.backdrop(0x2A2230))
local names = { "temper", "crit", "crit2", "bossdmg", "execute", "ancblade", "moonblade", "spiritblade", "chain", "flurry",
	"clone2", "heart2", "soil", "giant", "frenzy", "grove", "turbo", "bolt", "frost", "pear", "blueberry", "kiwi", "pepper",
	"coconut", "dragonfruit", "peach", "moonfruit", "starfruit", "prismfruit", "spiritplum", "lotus", "goldapple", "crownmango" }
for i, n in names do
	local x, y = 8 + ((i - 1) % 17) * 26, 8 + floor((i - 1) / 17) * 22
	canvas:panel(x - 3, y - 3, 18, 18, Canvas.hex(0x5E3B22))
	canvas:blit(Art.icon(n), x, y)
end
for t = 0, 8 do canvas:blit(Art.get("peg" .. t), 10 + t * 12, 60) end
for i, b in Config.Blades do
	local y = 78 + (i - 1) * 20
	canvas:blit(Art.icon(b.icon), 10, y)
	canvas:blit(Art.get("blade_" .. b.id), 30, y + 2)
	canvas:blit(Art.get("blade_" .. b.id), 60, y - 4, { scale = 2 })
	label(b.name, 116, y + 2)
end
canvas:blit(Art.get("ui_gift"), 300, 80); canvas:blit(Art.get("ui_scroll"), 320, 80); canvas:blit(Art.get("ui_blades"), 340, 80)
canvas:blit(Art.skinPreview("samurai", "triple"), 300, 110)
canvas:blit(Art.skinPreview("samurai", "default"), 330, 110)
canvas:blit(Art.samurai("samurai_idle", "triple"), 300, 150, { scale = 2 })
shot("art_late_icons")
