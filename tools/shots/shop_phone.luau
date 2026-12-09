-- Shop scene test
ctx.fakeDaily.canClaim = false -- the daily popup would cover the board in these shots (see panels.luau)
local d = ctx.data
ctx.safe.x, ctx.safe.y = 100, 48
d.money = 1234
d.stock = { apple = 300, cherry = 120, grapes = 40 }
d.tree = { root = 1, juicer = 3, spout = 1, silver = 2, vendor = 1, lucky = 1 }
d.seeds = 6
d.lastSeen = 0
for i = 1, 138 do d.pegs[i] = { tier = 0 } end
for _, i in { 5, 9, 20, 33, 40, 51, 66, 70, 88, 101 } do d.pegs[i] = { tier = 1 } end
d.pegs[60] = { tier = 2 }
d.pegs[75] = { tier = 0, kind = "dup" }
d.pegs[95] = { tier = 0, kind = "ref" }
d.pegs[110] = { tier = 1, kind = "bomb" }
ctx.go("Shop", { fromHunt = true, loot = { apple = 10 } })
move(300, 150)
frames(25)
shot("shop_phone_intro")
frames(300)
shot("shop_phone_5s")
-- perf: keep the counter loaded (~300 bottles queued; the stand throws at most ~21 at once, see stand.luau for 300 in the air)
current:dropTestBottles(300)
frames(60)
local tu, td, nsum = 0, 0, 0
for _ = 1, 300 do
	local n = #current.bottles
	if n < 300 then current:dropTestBottles(300 - n) end
	nsum += #current.bottles
	ctx.time += 1 / 60
	local a = os.clock()
	current:update(1 / 60, input)
	local b = os.clock()
	current:draw(canvas)
	tu += b - a
	td += os.clock() - b
end
print(string.format("perf: update %.3f ms + draw %.3f ms = %.3f ms/frame, avg bottles %d", tu * 1000 / 300, td * 1000 / 300, (tu + td) * 1000 / 300, nsum // 300))
current:dropTestBottles(250)
frames(40)
shot("shop_phone_cascade")
-- vending
move(25, 220)
frames(2)
shot("shop_phone_vend_hover")
click(25, 220)
frames(10)
move(150, 120)
frames(5)
shot("shop_phone_vending")
click(150, 120) -- buy first card if affordable
frames(30)
click(370, 60)
frames(5)
-- tree buy effect
ctx.onTreeBuy(Config.TreeIndex.silver, 3)
ctx.onTreeBuy(Config.TreeIndex.lucky, 2)
d.tree.recycle = 1
ctx.onTreeBuy(Config.TreeIndex.recycle, 1)
frames(30)
shot("shop_phone_treebuy_mid")
frames(90)
shot("shop_phone_treebuy_done")
-- upgrades tab
click(47, current.L.upgY + 12)
frames(10)
shot("shop_phone_tree")
print("tree open after UPGRADES click:", current.tree and current.tree.open)
click(47, current.L.shopY + 12)
frames(2)
print("tree open after SHOP click:", current.tree and current.tree.open)
frames(5)
-- map panel
click(67, 237)
frames(10)
shot("shop_phone_map")
-- close map, then: toast + wide counter + big bin values
if current.map then current.map.open = false end
frames(2)
current.toast = { text = "WHILE YOU WERE AWAY +12.5K", t = 3 }
current.processed, current.batchTotal = 1234, 25600
d.bins = { 12.5, 3, 1.5, 0.5, 0.3, 0.5, 1.5, 3, 125 }
current.binLab[1] = { v = 12345, t = 0.6, pop = 0 }
current.binLab[2] = { v = 8888, t = 0.6, pop = 0 }
current.binLab[3] = { v = 777, t = 0.6, pop = 0 }
current.binLab[9] = { v = 99, t = 0.6, pop = 0 }
move(47, 165)
frames(1)
shot("shop_phone_misc")
print("money", d.money, "seeds", d.seeds, "stock", d.stock.apple, d.stock.cherry, d.stock.grapes)
