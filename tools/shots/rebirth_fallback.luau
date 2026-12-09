-- Fallback art check: ui_rebirth, new blade previews, peg9..15 and new fruit icons removed from Sprites ->
-- own drawn rebirth icon, tinted blades, recolored pegs, fruit sprites as tree icons (no magenta placeholders).
--   python -I -X utf8 tools/shot.py tools/shots/rebirth_fallback.luau
ctx.noRebirthOffer = true -- the auto "REBIRTH READY!" offer is tested in pad.luau
local S = require({ __mod = "Sprites" }).sprites
S.ui_rebirth = nil
for i = 10, #Config.Blades do S["blade_" .. Config.Blades[i].id] = nil end
for t = 9, 15 do S["peg" .. t] = nil end
for _, n in Config.Tree do if n.branch == "ascend" then S["icon_" .. n.icon] = nil end end
ctx.fakeDaily.canClaim = false
local d = ctx.data
d.money = 1e18
d.unlocked = 22
d.map = 22
d.rebirths = 2
d.bosses = {}
for m = 1, 22 do d.bosses[m] = true end
for i = 1, 138 do d.pegs[i] = { tier = i % 16 } end
d.tree = { root = 1 }
for _, n in Config.Tree do d.tree[n.id] = 1 end
d.blades = {}
for _, b in Config.Blades do d.blades[b.id] = true end
d.blade = "zephyr"
ctx.go("Shop", {})
frames(20)
shot("rbf_shop")
click(456, 249); frames(20)
shot("rbf_overlay")
input.keys[Enum.KeyCode.Escape] = true; frames(2)
click(418, 249); frames(20)
shot("rbf_blades")
input.keys[Enum.KeyCode.Escape] = true; frames(2)
current:openTree(true)
frames(3)
current.tree.camX, current.tree.camY = 8 * 42, 6 * 42
current.tree:clampCam()
frames(3)
shot("rbf_tree")
current:openTree(false)
device("touch")
ctx.safe.x, ctx.safe.y = 100, 48
d.seeds = 12
frames(10)
shot("rbf_phone_shop")
