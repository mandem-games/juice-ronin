-- Hunt on maps 7-8 with the late art (fields, fruits, boss) and skin "triple". python -I -X utf8 tools/shot.py tools/shots/hunt_late.luau
math.randomseed(11)
ctx.data.tree = { root = 1, dmg = 3, star = 1, shuriken = 1, bomb = 1, magnet = 1 }
ctx.data.unlocked = 8
ctx.data.cosmetics = ctx.data.cosmetics or {}
ctx.data.cosmetics.samurai = "triple"
if ctx.premium and ctx.premium.owned then ctx.premium.owned["skin_samurai_triple"] = true end
local function nearestTo(sc, x, y)
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and e.kind ~= "item" then
			local d = (e.x - x) ^ 2 + (e.y - y) ^ 2
			if d < bd then best, bd = e, d end
		end
	end
	return best
end
local function track(n)
	local tgt
	for i = 1, n do
		local sc = ctx._scene
		if sc.state ~= "play" then return end
		if i % 10 == 1 or not tgt or tgt.dead then tgt = nearestTo(sc, input.x, input.y) end
		if tgt then move(tgt.x, tgt.y) end
		sc.stamina = sc.s.maxStamina
		frames(1)
	end
end
for m = 7, 8 do
	ctx.go("Hunt", { map = m })
	local sc = ctx._scene
	frames(40)
	track(150)
	pcall(function()
		sc:spawnItem("charm_bolt", 200, 120)
		sc:spawnItem("charm_frost", 260, 150)
	end)
	frames(2)
	shot("hunt_late_map" .. m)
	-- boss: fill the quota
	if sc.summonBoss then pcall(function() sc:summonBoss() end) end
	if sc.spawnBoss then pcall(function() sc:spawnBoss() end) end
	frames(90)
	track(30)
	shot("hunt_late_boss" .. m)
end
