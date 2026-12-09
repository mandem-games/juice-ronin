-- Late-game shop: peg tiers 0..8, the 6-button row (quests / blades / rebirth / daily / board / controls), quests + blades overlays
ctx.fakeDaily.canClaim = false
local d = ctx.data
d.money = 5e9
d.seeds = 30
d.unlocked = 8
d.map = 8
d.stock = {}
d.tree = { root = 1, juicer = 5, vendor = 1, silver = 8, gold = 8, ruby = 8, prism = 8, jade = 8, onyx = 6, sunstone = 4, starlight = 1 }
d.counters = { kills = 5000, hits = 20000, bosses = 6, crits = 900 }
d.bosses = { true, true, true, true, true, true, true }
d.blades = { bamboo = true, meadow = true, frost = true, ember = true }
for i = 1, 138 do d.pegs[i] = { tier = (i * 7) % 9 } end
ctx.go("Shop", {})
move(300, 150)
frames(20)
shot("shoplate_pegs")
-- tree buy of Starlight: 4 pegs go to tier 8 (from tier 7 first)
local before = 0
for i = 1, 138 do if d.pegs[i].tier == 8 then before += 1 end end
d.tree.starlight = 2
ctx.onTreeBuy(Config.TreeIndex.starlight, 2)
frames(120)
local after = 0
for i = 1, 138 do if d.pegs[i].tier == 8 then after += 1 end end
print("tier 8 pegs:", before, "->", after)
-- Peg Polish can now reach Starlight
local tiers = {}
for i = 1, 138 do tiers[i] = d.pegs[i].tier end
current.cards = { Config.Vending[4] }
current:buyCard(Config.Vending[4])
frames(60)
local up, top = 0, 0
for i = 1, 138 do if d.pegs[i].tier ~= tiers[i] then up += 1; top = math.max(top, d.pegs[i].tier) end end
print("peg polish changed", up, "max new tier", top)
move(380, 249)
frames(3)
shot("shoplate_row_hover_quests")
print("quests claimable:", require({ __mod = "Quests" }).claimable(ctx))
click(380, 249)
frames(20)
print("quests open:", current.quests.open)
shot("shoplate_quests")
input.keys[Enum.KeyCode.Escape] = true
frames(2)
print("quests open after Esc:", current.quests.open)
click(418, 249)
frames(20)
print("blades open:", current.blades.open)
shot("shoplate_blades")
input.keys[Enum.KeyCode.Escape] = true
frames(2)
-- other row buttons still work
click(380, 17); frames(10); print("daily open:", current.daily.open); input.keys[Enum.KeyCode.Escape] = true; frames(2)
click(418, 17); frames(10); print("board open:", current.board.open); input.keys[Enum.KeyCode.Escape] = true; frames(2)
click(456, 17); frames(10); print("settings open:", current.settings.open); input.keys[Enum.KeyCode.Escape] = true; frames(2)
-- phone
device("touch")
ctx.safe.x, ctx.safe.y = 100, 50
frames(5)
shot("shoplate_phone")
click(380, 249)
frames(20)
shot("shoplate_phone_quests")
input.keys[Enum.KeyCode.Escape] = true
frames(2)
click(418, 249)
frames(20)
shot("shoplate_phone_blades")
input.keys[Enum.KeyCode.Escape] = true
frames(2)
-- tree open + row still clickable
click(47, current.L.upgY + 12)
frames(20)
shot("shoplate_phone_tree")
click(380, 249)
frames(10)
print("quests open over tree:", current.quests.open)
