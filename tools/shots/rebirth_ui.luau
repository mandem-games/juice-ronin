-- Rebirth UI (2026-12-08): shop row with the rebirth button, REBIRTH overlay (not ready / ready / SURE? / after),
-- the shop right after a rebirth, MapPanel pages 1-3, the tree around the ascend branch + peg tiers 9-15 with tooltips,
-- Blades pages, Quests with the "rebirths" group, phone layout.
--   python -I -X utf8 tools/shot.py tools/shots/rebirth_ui.luau
ctx.noRebirthOffer = true -- the auto "REBIRTH READY!" offer is tested in pad.luau
ctx.fakeDaily.canClaim = false
local d = ctx.data
local saves = 0
ctx.save = function(now) if now then saves += 1 end end
local function key(k) input.keys[k] = true; frames(1) end
local function check(cond, msg) print((cond and "OK   " or "FAIL ") .. msg) end

-- mid save, map 4 not beaten yet
d.money = 3.2e7
d.seeds = 17
d.unlocked = 4
d.map = 4
d.stock = { peach = 40, coconut = 60 }
d.tree = { root = 1, dmg = 10, juicer = 6, spout = 2, vendor = 1, lucky = 3, silver = 8, gold = 8, ruby = 6, recycle = 1 }
d.bins = { 3, 3, 1, 0.5, 0.6, 0.5, 2, 1.5, 6 }
d.recycleBin = 4
d.bosses = { true, true, true }
d.blades = { meadow = true, frost = true, ember = true }
d.blade = "ember"
d.quests = { kills1 = true }
for i = 1, 138 do d.pegs[i] = { tier = (i * 5) % 4 } end
d.pegs[30] = { tier = 2, kind = "dup" }
ctx.go("Shop", {})
move(300, 150)
frames(30)
shot("rb_shop")
move(456, 249)
frames(3)
shot("rb_shop_hover")
click(456, 249)
frames(20)
check(current.rebirth.open, "rebirth overlay opens from the row button")
move(300, 40)
frames(10)
shot("rb_overlay_notready")
-- pressing the disabled button does nothing
click(240, 228)
frames(3)
shot("rb_overlay_notready_tap")
check((d.rebirths or 0) == 0 and current.rebirth.armT == 0, "disabled button does not arm / rebirth")
key(Enum.KeyCode.Escape)

-- beat map 4's big fruit -> ready
d.bosses[4] = true
d.unlocked = 5
frames(20)
shot("rb_shop_ready")
click(456, 249)
frames(20)
move(240, 228)
frames(10)
shot("rb_overlay_ready")
click(240, 228)
frames(10)
shot("rb_overlay_sure")
check(current.rebirth.armT > 0 and (d.rebirths or 0) == 0, "first press arms (SURE?)")
-- let the confirm window run out
frames(200)
check(current.rebirth.armT == 0 and (d.rebirths or 0) == 0, "confirm times out after 3 s")
-- closing disarms too
click(240, 228); frames(2)
key(Enum.KeyCode.Escape)
click(456, 249); frames(5)
check(current.rebirth.armT == 0, "closing the overlay disarms")
-- confirm for real
local seedsBefore, bladesBefore = d.seeds, d.blades
local savesBefore = saves
click(240, 228); frames(2)
click(240, 228); frames(2)
shot("rb_flash")
check(d.rebirths == 1, "rebirth done: rebirths = " .. tostring(d.rebirths))
check(d.money == 0 and d.map == 1 and d.unlocked == 1 and next(d.bosses) == nil, "coins / map / bosses reset")
check(d.seeds == seedsBefore and d.blades == bladesBefore and d.blade == "ember" and d.quests.kills1, "seeds / blades / quests kept")
check(d.bins == nil and d.recycleBin == nil, "bins reset")
local plain = 0
for i = 1, 138 do if d.pegs[i] and d.pegs[i].tier == 0 and not d.pegs[i].kind then plain += 1 end end
check(plain == 138, "lanterns reset: 138 unlit (" .. plain .. ")")
check(#current.bottles == 0 and #current.flying == 0 and #current.ready == 0, "no bottles left on the stand")
check(saves > savesBefore, "saved with ctx.save(true)")
check(not current.rebirth.open, "overlay closed")
check(current.nbins == #Config.Board.bins, "customer kinds back to default")
local st = ctx.stats()
check(st.rebirthCoins == 2 and st.rebirthDamage == 1.5, "stats: coins x2, damage x1.5")
frames(25)
shot("rb_after_banner")
frames(240)
check(d.money == 0, "nothing paid out after the rebirth (money " .. d.money .. ")")
d.money = 1234567
frames(60)
shot("rb_shop_after")
-- overlay after one rebirth (next goal map 6)
click(456, 249)
frames(20)
move(300, 40)
frames(5)
shot("rb_overlay_after")
key(Enum.KeyCode.Escape)

-- MapPanel pages
d.unlocked = 13
d.map = 10
d.bosses = {}
for m = 1, 12 do d.bosses[m] = true end
click(67, 226)
frames(40)
check(current.map.open and current.map.page == 2, "map panel opens on the page of map 10")
move(240, 30)
frames(40) -- previews build one per frame
shot("rb_map_p2")
click(427, 194)
frames(20)
move(170, 140)
frames(5)
shot("rb_map_p3")
check(current.map.page == 3, "next arrow -> page 3")
click(53, 194); frames(5)
click(53, 194); frames(30)
move(260, 90)
frames(5)
shot("rb_map_p1")
check(current.map.page == 1, "prev arrow x2 -> page 1")
key(Enum.KeyCode.Right)
frames(4)
shot("rb_map_slide")
check(current.map.page == 2, "Right key -> page 2")
-- tap map 12 on page 2 selects it
click(31 + 3 * 106 + 50, 50 + 30)
frames(5)
check(d.map == 12, "tap selects map 12 (" .. tostring(d.map) .. ")")
key(Enum.KeyCode.Escape)

-- Tree around the ascend branch (late save) + tooltips
d.unlocked = 20
d.map = 20
d.money = 4.4e19
d.tree = { root = 1 }
for _, n in Config.Tree do d.tree[n.id] = (n.needMap or 0) <= 18 and math.min(n.max, 4) or 0 end
d.tree.root = 1
d.tree.edge19, d.tree.edge20 = 2, 1
d.rebirths = 3
current:openTree(true)
frames(5)
local tr = current.tree
local function camTo(cx, cy)
	tr.camX, tr.camY = cx * 42, cy * 42
	tr:clampCam()
	frames(2)
end
local function hoverNode(id)
	local x, y = tr:screenPos(Config.TreeIndex[id])
	move(x, y)
	frames(3)
end
camTo(5, 6)
hoverNode("grow16")
shot("rb_tree_ascend_mid")
camTo(12, 6)
hoverNode("edge21")
shot("rb_tree_ascend_locked")
d.unlocked = 22
d.tree.peg14 = 4
d.tree.edge21, d.tree.edge22, d.tree.grow22 = 3, 1, 2
frames(2)
camTo(-5, 3)
hoverNode("peg15")
shot("rb_tree_peg15_cost")
camTo(13, 6)
hoverNode("coin22")
shot("rb_tree_ascend_end")
-- the panning limits reach the far ends of the branch (everything bought -> every node visible)
for _, n in Config.Tree do d.tree[n.id] = n.max end
frames(2)
tr.camX, tr.camY = 99999, 99999
tr:clampCam()
local hiX, hiY = tr.camX, tr.camY
tr.camX, tr.camY = -99999, -99999
tr:clampCam()
print("tree cam range x", tr.camX, hiX, "y", tr.camY, hiY)
local ex, ey = tr:screenPos(Config.TreeIndex.coin22)
tr.camX, tr.camY = hiX, hiY
ex, ey = tr:screenPos(Config.TreeIndex.coin22)
check(ex <= 356 - 13 and ey + 26 <= 264, "coin22 (x14 y7) fully reachable at max pan: " .. ex .. "," .. ey)
tr.camX, tr.camY = -99999, -99999
tr:clampCam()
ex, ey = tr:screenPos(Config.TreeIndex.stance)
check(ex >= 96 + 13, "far left node reachable: " .. ex)
current:openTree(false)
frames(2)

-- Blades pages
d.blades = {}
for i, b in Config.Blades do if i <= 14 then d.blades[b.id] = true end end
d.blade = "dune"
click(418, 249)
frames(20)
check(current.blades.open and current.blades.page == 2, "blades open on the equipped blade's page (" .. current.blades.page .. ")")
move(240, 30)
frames(5)
shot("rb_blades_p2")
click(434, 58); frames(20)
shot("rb_blades_p3")
click(46, 58); frames(4); click(46, 58); frames(20)
shot("rb_blades_p1")
check(current.blades.page == 1, "blades prev x2 -> page 1")
key(Enum.KeyCode.Escape)

-- Quests: rebirths group claimable, all maps open
d.counters = { kills = 500, hits = 800 }
d.bestMap = 22
d.quests = { kills1 = true }
click(380, 249)
frames(20)
move(240, 30)
frames(5)
shot("rb_quests_top")
current.quests.scroll = current.quests.maxScroll
frames(5)
shot("rb_quests_bottom")
key(Enum.KeyCode.Escape)

-- phone
device("touch")
ctx.safe.x, ctx.safe.y = 100, 48
d.unlocked = 10
d.map = 10
d.bosses = {}
for m = 1, 9 do d.bosses[m] = true end -- rebirth 3 needs map 10: not yet
frames(10)
shot("rb_phone_shop")
d.bosses[10] = true
frames(10)
shot("rb_phone_shop_ready")
click(456, 249)
frames(20)
shot("rb_phone_overlay")
click(240, 228); frames(10)
shot("rb_phone_sure")
click(5, 5); frames(3)
check(not current.rebirth.open and d.rebirths == 3, "tap outside closes without rebirth")
click(67, 226)
frames(40)
shot("rb_phone_map")
key(Enum.KeyCode.Escape)
click(418, 249)
frames(20)
shot("rb_phone_blades")
key(Enum.KeyCode.Escape)
current.tree.wasOpen = false -- recenter (the driver left the camera at a pan limit)
current:openTree(true)
frames(10)
shot("rb_phone_tree")
