-- Lightning charm chain, frame by frame: python -I -X utf8 tools/shot.py tools/shots/hunt_late_bolt.luau
math.randomseed(21)
ctx.data.tree = { root = 1, dmg = 21, temper = 8, anc = 1, bolt = 1, storm = 2, max = 5, spawn = 12 }
ctx.data.unlocked = 8
ctx.go("Hunt", { map = 4 })
local sc = ctx._scene
sc.spawnT = 0
frames(45)
for _ = 1, 120 do sc.stamina = 99; frames(1) end -- let the field fill up (cursor parked in a corner)
move(30, 250)
local it = sc:spawnItem("charm_bolt", 240, 140)
it.age = 1
sc:useItem(it)
local on = 0
for i = 1, 14 do
	frames(1)
	if i == 2 or i == 6 or i == 10 then shot("late_bolt_f" .. i) end
	if i == 6 then
		for _, b in sc.bolts do
			if b.on then print(string.format("bolt %d,%d -> %d,%d t %.3f delay %.3f", b.x0, b.y0, b.x1, b.y1, b.t, b.delay)) end
		end
	end
end
print("chain hits per charm:", math.floor(sc.s.lightningChains))
