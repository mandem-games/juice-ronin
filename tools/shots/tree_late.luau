-- Late-game skill tree (needMap locks), map panel with 8 maps; PC and phone (ctx.safe)
ctx.fakeDaily.canClaim = false
local d = ctx.data
for i = 1, 138 do d.pegs[i] = { tier = 0 } end
d.stock = {}
d.seeds = 4
local function setup(unlocked)
	d.unlocked = unlocked
	d.map = unlocked
	d.money = ({ [2] = 250000, [5] = 3e9, [8] = 4e12 })[unlocked] or 1e6
	d.tree = {}
	for _, n in Config.Tree do
		if not n.needMap or n.needMap <= unlocked then
			d.tree[n.id] = math.max(1, math.floor(n.max * (0.4 + 0.07 * unlocked)))
			if d.tree[n.id] > n.max then d.tree[n.id] = n.max end
		end
	end
end
local T
local function openTree()
	ctx.go("Shop", {})
	move(300, 150)
	frames(5)
	click(47, current.L.upgY + 12)
	frames(30)
	T = current.tree
end
local function cam(x, y)
	T.camX, T.camY = x, y
	T:clampCam()
	frames(2)
end
local function hoverNode(id)
	local n = Config.TreeIndex[id]
	local x, y = T:screenPos(n)
	move(x, y)
	frames(2)
end
local function corners(tag)
	cam(0, 0); move(470, 130); frames(1); shot(tag .. "_center")
	cam(-9999, -9999); shot(tag .. "_tl")
	cam(9999, -9999); shot(tag .. "_tr")
	cam(-9999, 9999); shot(tag .. "_bl")
	cam(9999, 9999); shot(tag .. "_br")
end

-- unlocked = 2
setup(2)
openTree()
corners("tree2")
cam(-5 * 42, -2 * 42)
hoverNode("critd") -- locked (map 3)
shot("tree2_hover_locked")
print("locked critd:", T.lockedSet.critd, "crit:", T.lockedSet.crit)
local m0 = d.money
click(input.x, input.y)
frames(3)
shot("tree2_buy_locked_shake")
print("money unchanged:", d.money == m0, "critd level", d.tree.critd)
hoverNode("crit")
shot("tree2_hover_crit")
cam(-8 * 42, 2 * 42)
hoverNode("prism")
shot("tree2_hover_prism")
cam(7 * 42, -2 * 42)
hoverNode("sp_pepper")
shot("tree2_hover_sp_pepper")
-- the map opens: locked nodes pop in
d.unlocked = 3
frames(8)
shot("tree2_unlock3_pop")
frames(30)
shot("tree2_unlock3_done")

-- unlocked = 5
setup(5)
openTree()
corners("tree5")
cam(-3 * 42, -5 * 42)
hoverNode("critd")
shot("tree5_hover_critd")
hoverNode("spiritblade")
shot("tree5_hover_spiritblade")

-- unlocked = 8, everything nearly maxed, huge costs
setup(8)
d.tree.starlight = 2
d.tree.moonsteel = 9
openTree()
corners("tree8")
cam(-8 * 42, 2 * 42)
hoverNode("starlight")
shot("tree8_hover_starlight")
cam(-3 * 42, -6 * 42)
hoverNode("moonsteel")
shot("tree8_hover_moonsteel")
hoverNode("anc")
shot("tree8_hover_anc")
cam(9 * 42, -2 * 42)
hoverNode("sp_peach")
shot("tree8_hover_edge_right")
cam(-9 * 42, 1 * 42)
hoverNode("stance")
shot("tree8_hover_edge_left")
d.money = 10
hoverNode("warmup")
shot("tree8_hover_warmup_poor")

-- map panel
current:openTree(false)
frames(2)
for _, u in { 2, 5, 8 } do
	d.unlocked = u
	d.map = u
	d.bosses = {}
	for i = 1, u - 1 do d.bosses[i] = true end
	click(67, 237)
	frames(60)
	move(300, 100)
	frames(2)
	shot("map" .. u)
	current.map:close()
	frames(2)
end

-- phone
device("touch")
ctx.safe.x, ctx.safe.y = 100, 50
setup(5)
openTree()
corners("tree5_phone")
cam(-5 * 42, -2 * 42)
local n = Config.TreeIndex.critd
local x, y = T:screenPos(Config.TreeIndex.boss)
click(x, y)
frames(3)
shot("tree5_phone_tap")
-- drag with a finger
touchDown(200, 150); frames(1)
touchMove(260, 180); frames(1)
touchMove(320, 210); frames(1)
touchUp(); frames(2)
shot("tree5_phone_dragged")
current:openTree(false)
frames(2)
d.unlocked = 5
d.map = 3
click(67, 237)
frames(60)
shot("map5_phone")
x, y = 0, 0
click(380, 90) -- tap a locked tile (map 8 tile area / or 4th col)
frames(5)
shot("map5_phone_tap_locked")
d.bosses = { true, true, true, true }
click(400, 150) -- locked Golden Palace tile
frames(5)
shot("map5_phone_tap_palace")
