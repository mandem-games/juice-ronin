-- Hunt control schemes headless test: python -I -X utf8 tools/shot.py tools/shots/hunt_controls.luau
math.randomseed(11)
ctx.data.tree = { root = 1, dmg = 3, star = 1, shuriken = 1, bomb = 1, cherry = 2, grapes = 1, magnet = 1, dragon = 1, clone = 1, seeds = 4, items = 4, reroll = 2 }

local function keepAlive(sc) sc.stamina = sc.s.maxStamina end

-- one finger press = pressed on the first frame only (the stock driver keeps input.pressed up after touchDown)
local function tap(x, y)
	touchDown(x, y)
	frames(1)
	input.pressed = false
end

local function walk(sc, n, sx, sy)
	stick(sx, sy)
	for _ = 1, n do
		keepAlive(sc)
		frames(1)
	end
end

local function nearestFruit(sc)
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and e.kind ~= "item" then
			local d = (e.x - sc.p.x) ^ 2 + (e.y - sc.p.y) ^ 2
			if d < bd then best, bd = e, d end
		end
	end
	return best
end

-- steer the stick toward the nearest fruit (what a player would do), n frames
local function hunt(sc, n)
	for i = 1, n do
		local t = nearestFruit(sc)
		if t then
			local dx, dy = t.x - sc.p.x, t.y - sc.p.y
			local d = math.sqrt(dx * dx + dy * dy)
			if d > sc:reach() * 0.6 then stick(dx / d, dy / d) else stick(0, 0) end
		end
		keepAlive(sc)
		frames(1)
	end
	stick(0, 0)
end

------------------------------------------------------------------ PC, move scheme
ctx.data.settings.pc = "move"
device("pc")
ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
frames(40)
shot("ctl_pc_move_start")
local x0 = sc.p.x
local sw0 = sc.swings
walk(sc, 40, 1, 0)
print("pc move: walked", math.floor(sc.p.x - x0), "px right, vx", math.floor(sc.p.vx), "scheme", sc.scheme)
shot("ctl_pc_move_walk")
hunt(sc, 120)
print("pc move: swings", sc.swings - sw0, "hits", sc.hits, "loot")
shot("ctl_pc_move_slash")
-- crowd test: a cluster within reach, samurai still -> should aim at the densest spot
for k = 1, 5 do sc:spawnFruit(Config.Fruits[1], sc.p.x + 30 + (k % 3) * 6, sc.p.y - 10 + k * 4) end
sc:spawnFruit(Config.Fruits[2], sc.p.x - 25, sc.p.y)
sc.atkT = 0.3
frames(6)
print("pc move: aim", math.floor(sc.ax - sc.p.x), math.floor(sc.ay - sc.p.y), "has", sc.aimHas)
shot("ctl_pc_move_cluster")
frames(20)
shot("ctl_pc_move_cluster_hit")
-- items get collected by walking near them
sc:spawnItem("windbomb", sc.p.x + 60, sc.p.y)
sc:spawnItem("magnet", sc.p.x + 120, sc.p.y + 30)
local nItems0 = sc.nItems
walk(sc, 50, 1, 0.2)
walk(sc, 30, 0, 0)
print("pc move: items before", nItems0, "after", sc.nItems, "magnets", #sc.magnets)
shot("ctl_pc_move_items")

-- Wide Swing 0 vs 8 (+ BIG STRIKE) - reach and reticle difference, samurai idle with nothing around
local function reachShot(tag, area, big)
	ctx.data.tree.area = area
	ctx.go("Hunt", { map = 1 })
	sc = ctx._scene
	frames(40)
	for _, e in sc.ents do e.dead = true end
	sc.nFruits = 0
	sc.s.spawnInterval = 99
	sc.timers.big = big and 10 or 0
	sc:spawnFruit(Config.Fruits[1], sc.p.x + 52, sc.p.y)
	sc.atkT = 99
	walk(sc, 2, 0, 0)
	frames(20)
	print(tag, "radius", math.floor(sc:radius()), "reach", math.floor(sc:reach()), "target in reach", sc.aimHas)
	shot(tag)
end
reachShot("ctl_reach_area0", 0, false)
reachShot("ctl_reach_area8", 8, false)
reachShot("ctl_reach_area8_big", 8, true)
ctx.data.tree.area = nil

------------------------------------------------------------------ gamepad, move scheme (default for pad)
ctx.data.settings.pc = "cursor"
device("pad")
ctx.go("Hunt", { map = 2 })
sc = ctx._scene
frames(40)
shot("ctl_pad_move_start")
hunt(sc, 150)
print("pad move: swings", sc.swings, "captureStick", input.captureStick)
shot("ctl_pad_move_fight")
-- draft opened in pad move: stick is not captured, cursor jumps to the middle card, A picks
sc.xp = sc.xpNeed - 0.01
sc.s.powerStar = math.max(sc.s.powerStar, 1)
sc:addXp(1)
local star
for _, e in sc.ents do if e.item == "powerstar" and not e.dead then star = e end end
if star then sc:useItem(star) end
frames(20)
print("pad draft: state", sc.state, "captureStick", input.captureStick, "cursor", math.floor(input.x), math.floor(input.y), "hover", sc.hover)
shot("ctl_pad_draft")
click(input.x, input.y) -- ButtonA arrives as a click at the pad cursor
frames(2)
print("pad draft: after A", sc.state)
-- results with Enter
sc:openResults()
frames(30)
print("pad results: cursor", math.floor(input.x), math.floor(input.y), "hover", sc.hover)
shot("ctl_pad_results")

------------------------------------------------------------------ touch, move scheme (floating joystick)
ctx.safe.x, ctx.safe.y = 100, 48
ctx.data.settings.touch = "move"
device("touch")
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(45)
shot("ctl_touch_move_start")
tap(150, 170)
touchMove(170, 160)
for _ = 1, 30 do keepAlive(sc) frames(1) end
print("touch move: joy", sc.joy ~= nil, "mv", sc.mvx, sc.mvy)
shot("ctl_touch_move_drag")
touchMove(110, 200)
for _ = 1, 40 do keepAlive(sc) frames(1) end
shot("ctl_touch_move_drag2")
touchUp()
frames(20)
print("touch move: after release joy", sc.joy ~= nil, "vx", math.floor(sc.p.vx))
shot("ctl_touch_move_release")
-- RETURN still tappable
local hx, hy, hw, hh = sc:hintRect()
tap(hx + hw / 2, hy + hh / 2)
touchUp()
frames(2)
print("touch move: RETURN tap ->", sc.state)
ctx.safe.x, ctx.safe.y = 0, 0

------------------------------------------------------------------ cursor scheme unchanged (pc)
device("pc")
ctx.data.settings.pc = "cursor"
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(40)
local tgt
for i = 1, 120 do
	if i % 10 == 1 or not tgt or tgt.dead then tgt = nearestFruit(sc) end
	if tgt then move(tgt.x, tgt.y) end
	keepAlive(sc)
	frames(1)
end
print("pc cursor: swings", sc.swings, "scheme", sc.scheme, "aim==cursor", sc.ax == input.x and sc.ay == input.y)
shot("ctl_pc_cursor")

------------------------------------------------------------------ keyboard in draft: 1/2/3, results: Enter
ctx.data.settings.pc = "move"
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(40)
sc:openDraft()
frames(30)
local want = sc.draft.cards[3].name
input.keys["KeyCode.Three"] = true
frames(2)
print("key 3 picked", want, "state", sc.state)
sc:openResults()
frames(30)
input.keys["KeyCode.Return"] = true
frames(2)
print("enter -> left hunt:", ctx._scene ~= sc)

------------------------------------------------------------------ perf: move scheme with a crowd
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
sc.s.maxFruits = 120
for _ = 1, 110 do sc:spawnFruit(sc:pickFruit()) end
sc.s.spawnInterval = 0.03
local t0 = os.clock()
for i = 1, 300 do
	stick(math.cos(i / 40), math.sin(i / 55))
	keepAlive(sc)
	frames(1)
end
stick(0, 0)
print(string.format("PERF move %.3f ms/frame with %d ents", (os.clock() - t0) * 1000 / 300, #sc.ents))
shot("ctl_perf_move")

-- auto-aim cost alone, same crowd
local t1 = os.clock()
for _ = 1, 1000 do sc:autoAim() end
print(string.format("PERF autoAim %.3f ms/call with %d ents", (os.clock() - t1), #sc.ents))
