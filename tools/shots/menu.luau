-- Menu scene, map panel and skill tree overlays (agent C)
ctx.data.ctlAsked = { pc = true, touch = true, pad = true } -- skip the first-launch control picker (pad.luau tests it)
local went = nil
ctx.goWipe = function(name, params) went = name end
ctx.go("Menu")
move(300, 160)
frames(90)
shot("menu_first")
-- with a save: CONTINUE / NEW GAME, hover continue
ctx.data.runs = 3
ctx.data.money = 120
move(240, 158)
frames(40)
shot("menu_save")
click(240, 185) -- NEW GAME
frames(2)
frames(10)
shot("menu_confirm")
click(290, 150) -- NO
frames(3)
print("confirm closed:", current.confirm == false)
ctx.data.money = 500
click(240, 158) -- CONTINUE
frames(2)
print("went:", went)
local t0 = os.clock()
for _ = 1, 60 do current:update(1/60, input); current:draw(canvas) end
print("menu 60 frames ms", (os.clock() - t0) * 1000)

-- map panel
local MapPanel = require({ __mod = "MapPanel" })
local mp = MapPanel.new(ctx)
ctx.data.unlocked = 3
ctx.data.bosses[1] = true
ctx.data.map = 2
mp.open = true
local function mpFrames(n)
	for _ = 1, n do
		ctx.time += 1/60
		local pc = nil
		mp:update(1/60, input)
		canvas:copyFrom(Art.wall())
		mp:draw(canvas)
		input.pressed = false; input.released = false
		table.clear(input.keys)
	end
end
move(150, 80)
mpFrames(20)
shot("map_hover1")
move(340, 150) -- locked tile 6
mpFrames(5)
shot("map_hover_locked")
-- tap tile 3
input.x, input.y = 340, 80; input.down = true; input.pressed = true
mpFrames(1)
input.down = false; input.released = true
mpFrames(1)
mpFrames(3)
print("map now", ctx.data.map)
shot("map_select3")
-- esc closes
input.keys[Enum.KeyCode.Escape] = true
mp:update(1/60, input)
print("map open after esc", mp.open)
table.clear(input.keys)

-- tree
local Tree = require({ __mod = "Tree" })
local tree = Tree.new(ctx)
ctx.data.money = 5000
ctx.data.tree = { root = 1, dmg = 3, spd = 2, spawn = 4, cherry = 1, juicer = 2, shuriken = 1, stam = 12, silver = 4 }
tree.open = true
local function trFrames(n)
	for _ = 1, n do
		ctx.time += 1/60
		tree:update(1/60, input)
		canvas:copyFrom(Art.wall())
		tree:draw(canvas)
		canvas:blit(Art.get("cursor"), input.x, input.y)
		input.pressed = false; input.released = false; input.wheel = 0
		table.clear(input.keys)
	end
end
move(400, 135)
trFrames(5)
shot("tree_open")
-- hover dmg node: find its screen pos
local function nodePos(id)
	local n = Config.TreeIndex[id]
	return tree:screenPos(n)
end
local x, y = nodePos("dmg")
move(x, y)
trFrames(3)
shot("tree_hover_dmg")
x, y = nodePos("spd")
move(x, y)
trFrames(3)
shot("tree_hover_spd")
-- click juicer to buy
x, y = nodePos("juicer")
input.x, input.y = x, y; input.down = true; input.pressed = true
trFrames(1)
input.down = false; input.released = true
trFrames(1)
trFrames(6)
print("juicer lv", ctx.data.tree.juicer, "money", ctx.data.money)
shot("tree_buy")
trFrames(30)
-- hover a pachinko node near the edge, and a top node
x, y = nodePos("gold")
move(x, y)
trFrames(3)
shot("tree_hover_gold")
-- drag pan down
input.x, input.y = 300, 200; input.down = true; input.pressed = true
trFrames(1)
for i = 1, 20 do input.y += 4; trFrames(1) end
input.down = false; input.released = true
trFrames(1)
print("cam", tree.camX, tree.camY)
shot("tree_panned")
-- big tree: everything bought
for _, n in Config.Tree do ctx.data.tree[n.id] = n.max end
ctx.data.tree.dmg = 5
tree.open = false; tree:update(1/60, input); tree.open = true
move(400, 135)
trFrames(5)
shot("tree_full")
x, y = nodePos("max")
move(x, y)
trFrames(3)
shot("tree_full_hover_edge")
local t1 = os.clock()
for _ = 1, 60 do tree:update(1/60, input); tree:draw(canvas) end
print("tree 60 frames ms", (os.clock() - t1) * 1000)
