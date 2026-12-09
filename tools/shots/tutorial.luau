-- First-session tutorial walk-through: python -I -X utf8 tools/shot.py tools/shots/tutorial.luau
math.randomseed(3)
ctx.fakeDaily.canClaim = true -- the daily popup must wait for the tutorial
local d = ctx.data
d.tut = 1
local function step(tag) print(string.format("[%s] tut=%s runs=%d money=%s", tag, tostring(d.tut), d.runs or 0, tostring(d.money))) end

-- 1) brand-new player lands in an empty shop
ctx.go("Shop", {})
move(240, 140)
frames(60)
step("shop1")
assert(not current:overlay(), "daily popup opened during the tutorial")
shot("tut1_shop_gohunt")

-- 2) the first hunt
ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
assert(sc.tut, "hunt tutorial off")
local function nearest(x, y)
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and e.kind ~= "item" then
			local dd = (e.x - x) ^ 2 + (e.y - y) ^ 2
			if dd < bd then best, bd = e, dd end
		end
	end
	return best
end
local function track(n)
	local tgt
	for i = 1, n do
		if sc.state ~= "play" then return end
		if i % 10 == 1 or not tgt or tgt.dead then tgt = nearest(input.x, input.y) end
		if tgt then move(tgt.x, tgt.y) end
		sc.stamina = sc.s.maxStamina
		frames(1)
	end
end
frames(50)
track(90)
shot("tut2_hunt_move")
track(240)
shot("tut3_hunt_stamina")
track(300)
shot("tut4_hunt_quota")
sc:openDraft()
frames(20)
shot("tut5_hunt_draft")
sc:pickCard(sc.draft.cards[1])
frames(5)
sc.progress = sc.mapDef.quota
sc:spawnBoss()
track(40)
shot("tut6_hunt_boss")

-- 3) back in the shop with loot (Hunt:commit adds the run)
d.runs = 1
ctx.go("Shop", { fromHunt = true, loot = { apple = 40, cherry = 10 } })
frames(40)
step("juice")
shot("tut7_shop_machine")
local guard = 0
while #current.bottles == 0 and guard < 1200 do frames(5) guard += 5 end
frames(20)
shot("tut8_shop_board")
guard = 0
while d.tut < 3 and guard < 6000 do frames(10) guard += 10 end
frames(10)
step("upg")
shot("tut9_shop_upgrades")

-- 4) open the skill tree
click(40, current.L.upgY + 12)
frames(30)
step("tree")
shot("tut10_tree_buy")

-- 5) buy the node the arrow points at
local node = current:tutNode()
print("tutorial node", node and node.id)
local nx, ny = current.tree:screenPos(node)
move(nx, ny)
frames(5)
click(nx, ny)
frames(30)
step("bought")
shot("tut11_hunt_again")
current:goHunt()
step("done")
assert(d.tut == 99, "tutorial not finished")

-- 6) phone: first shop + first-hunt hint
d.tut, d.runs, d.money, d.tree = 1, 0, 0, { root = 1 }
device("touch")
ctx.go("Shop", {})
frames(30)
shot("tut12_phone_shop")
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(80)
shot("tut13_phone_hunt")
