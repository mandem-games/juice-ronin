-- Smoke test for maps 9-22 (2026-12-08): every map runs 3 sec of hunt + boss, shots of a few. python -I -X utf8 tools/shot.py tools/shots/maps22_smoke.luau
math.randomseed(5)
ctx.data.tree = { root = 1, dmg = 3, star = 1, shuriken = 1, bomb = 1, magnet = 1 }
ctx.data.unlocked = #Config.Maps
for m = 9, #Config.Maps do
	ctx.go("Hunt", { map = m })
	local sc = ctx._scene
	for i = 1, 180 do sc.stamina = sc.s.maxStamina frames(1) end
	local n = 0
	for _, e in sc.ents do if not e.dead and e.kind ~= "item" then n += 1 end end
	if m == 9 or m == 13 or m == 18 or m == 22 then shot("map" .. m) end
	sc:spawnBoss()
	frames(30)
	print("map", m, Config.Maps[m].name, "fruits on field", n)
end
