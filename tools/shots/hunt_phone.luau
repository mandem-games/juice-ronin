-- Hunt scene headless test, phone safe zone + touch: python tools/shot.py tools/shots/hunt_phone.luau
math.randomseed(7)
ctx.safe.x, ctx.safe.y = 100, 48
input.touch = true
ctx.data.tree = { root = 1, dmg = 3, star = 1, shuriken = 1, bomb = 1, cherry = 2, grapes = 1, magnet = 1, dragon = 1, clone = 1, seeds = 4, items = 4, reroll = 2 }

local function nearestTo(sc, x, y)
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and (e.kind ~= "item" or e.item == "powerstar") then
			local d = (e.x - x) ^ 2 + (e.y - y) ^ 2
			if d < bd then best, bd = e, d end
		end
	end
	return best
end

-- move the cursor onto the nearest fruit every 10 frames (and keep following it in between)
local function track(n, keepAlive)
	local tgt
	for i = 1, n do
		local sc = ctx._scene
		if sc.state ~= "play" and sc.state ~= "over" then return end
		if i % 10 == 1 or not tgt or tgt.dead then tgt = nearestTo(sc, input.x, input.y) end
		if tgt then move(tgt.x, tgt.y) end
		if keepAlive then sc.stamina = sc.s.maxStamina end
		frames(1)
	end
end

ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
frames(12)
shot("hunt_phone_start")
frames(30)
shot("hunt_phone_go")

track(200, true)
shot("hunt_phone_fight")

-- items: drop each tool right next to the cursor area
sc:spawnItem("windbomb", 200, 120)
sc:spawnItem("shuriken", 260, 150)
sc:spawnItem("scroll", 300, 100)
sc:spawnItem("magnet", 150, 180)
frames(2)
shot("hunt_phone_items_idle")
for _, xy in { { 200, 120 }, { 260, 150 }, { 300, 100 }, { 150, 180 } } do
	move(xy[1], xy[2])
	sc.atkT = 0
	frames(14)
end
frames(20)
shot("hunt_phone_items_fx")
track(60, true)
shot("hunt_phone_items_later")

-- draft: force xp
sc.xp = sc.xpNeed - 0.01
track(30, true)
for _ = 1, 400 do
	if sc.state == "draft" then break end
	local star
	for _, e in sc.ents do if e.item == "powerstar" and not e.dead then star = e end end
	if star then move(star.x, star.y) end
	sc.stamina = sc.s.maxStamina
	frames(1)
end
print("state after star", sc.state)
frames(20)
shot("hunt_phone_draft")
local cx, cy = sc:cardRect(2)
move(cx + 50, cy + 60)
frames(2)
shot("hunt_phone_draft_hover")
-- pick the timed card if one is offered, otherwise card 2
local pickI = 2
for i = 1, 3 do if sc.draft.cards[i].timed then pickI = i end end
cx, cy = sc:cardRect(pickI)
click(cx + 50, cy + 60)
frames(2)
print("picked", sc.state, sc.timers.armor, sc.timers.big, sc.timers.rage)

-- boss
sc.progress = sc.mapDef.quota - 1
track(200, true)
print("boss", sc.bossSpawned, sc.boss ~= nil)
if sc.boss then
	for _ = 1, 90 do
		move(sc.boss.x, sc.boss.y)
		sc.stamina = sc.s.maxStamina
		frames(1)
	end
end
shot("hunt_phone_boss")
if sc.boss then sc.boss.hp = 0.5 end
for _ = 1, 30 do
	if sc.boss then move(sc.boss.x, sc.boss.y) end
	sc.stamina = sc.s.maxStamina
	frames(1)
end
shot("hunt_phone_boss_dead")
frames(60)

-- out of stamina -> results
sc.stamina = 0.05
track(10)
shot("hunt_phone_over")
frames(80)
print("state", sc.state, "money", ctx.data.money, "unlocked", ctx.data.unlocked)
-- ONE MORE TRY offer comes first (hunt_premium.luau covers it): NO THANKS via E
if sc.state == "offer" then
	frames(30)
	shot("hunt_phone_offer")
	input.keys["KeyCode.E"] = true
	frames(1)
	print("offer -> E ->", sc.state)
end
move(300, 150)
frames(2)
shot("hunt_phone_results")

-- other maps
for m = 2, 3 do
	ctx.go("Hunt", { map = m })
	frames(40)
	track(120, true)
	shot("hunt_phone_map" .. m)
end

-- E returns early on a boss-defeated map
ctx.go("Hunt", { map = 1 })
frames(60)
shot("hunt_phone_bossdone")
input.keys["KeyCode.E"] = true
frames(30)
print("after E", ctx._scene.state)

-- timing: ~50 fruits
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
sc.s.maxFruits = 60
for _ = 1, 50 do sc:spawnFruit(sc:pickFruit()) end
sc.s.spawnInterval = 0.05
local t0 = os.clock()
local tgt
for i = 1, 300 do
	if i % 10 == 1 or not tgt or tgt.dead then tgt = nearestTo(sc, input.x, input.y) end
	if tgt then move(tgt.x, tgt.y) end
	sc.stamina = sc.s.maxStamina
	if #sc.fx.parts < 300 then sc.fx:burst(240, 140, Canvas.WHITE, 300 - #sc.fx.parts, 120) end
	frames(1)
end
local ms = (os.clock() - t0) * 1000 / 300
print(string.format("PERF %.3f ms/frame with %d ents, %d particles", ms, #sc.ents, #sc.fx.parts))
shot("hunt_phone_perf")

-- HUD with every timer + seeds, then a 2-row results panel with seeds
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(40)
sc.seeds = 12
sc.timers.armor, sc.timers.big, sc.timers.rage = 5, 8, 12
frames(2)
shot("hunt_phone_timers")
for _, f in Config.Fruits do sc.loot[f.id] = 1234 end
sc:openResults()
frames(30)
move(330, 200)
frames(2)
shot("hunt_phone_results_full")
