-- Spawn density (0.6 s / 32 fruits, 2026-12-08) and frame cost on a busy late map.
-- python -I -X utf8 tools/shot.py tools/shots/hunt_spawn_perf.luau

local function enter(map, tree, blade)
	ctx.data.tree = tree
	ctx.data.unlocked = map
	ctx.data.bosses = {}
	ctx.data.blades = { [blade] = true }
	ctx.data.blade = blade
	ctx.data.cosmetics = {}
	ctx.data.rebirths = 0
	device("pc")
	ctx.go("Hunt", { map = map })
	return ctx._scene
end

local function alive(sc)
	local n = 0
	for _, e in sc.ents do if not e.dead and e.kind == "fruit" then n += 1 end end
	return n
end

-- the fruit with the most fruit around it (a player sweeps clusters)
local function bestSpot(sc)
	local best, bs = nil, -1
	local R = sc:radius()
	for _, e in sc.ents do
		if not e.dead and e.kind == "fruit" then
			local v = 0
			for _, f in sc.ents do
				if not f.dead and f.kind == "fruit" and (f.x - e.x) ^ 2 + (f.y - e.y) ^ 2 <= (R + f.r * 0.6) ^ 2 then v += 1 end
			end
			if v > bs then best, bs = e, v end
		end
	end
	return best
end

-- density: fruits on the field and kills per second, idle and while slicing
local function density(label, map, tree, blade, shotTag)
	math.randomseed(7)
	local sc = enter(map, tree, blade)
	local sumIdle, nIdle = 0, 0
	for i = 1, 60 * 12 do
		sc.stamina = sc.s.maxStamina
		move(30, 260) -- cursor parked in a corner: no slashing
		frames(1)
		if i > 60 * 6 then sumIdle += alive(sc); nIdle += 1 end
	end
	math.randomseed(7)
	sc = enter(map, tree, blade)
	local k0 = ctx.data.counters.kills or 0
	local sum, n, peak = 0, 0, 0
	local cx, cy = 240, 135
	for i = 1, 60 * 20 do
		sc.stamina = sc.s.maxStamina
		if sc.state == "draft" then sc:pickCard(sc.draft.cards[1]) end
		if i % 6 == 1 then
			local t = bestSpot(sc)
			if t then cx, cy = t.x, t.y end
		end
		move(cx, cy)
		frames(1)
		local a = alive(sc)
		sum += a
		n += 1
		peak = math.max(peak, a)
		if shotTag and i == 60 * 8 then shot(shotTag) end
	end
	local s = sc.s
	print(string.format("%-34s spawn every %.3f s, max %d | idle: %.1f on field | slicing: %.1f avg, %d peak, %.2f kills/s",
		label, s.spawnInterval, s.maxFruits, sumIdle / nIdle, sum / n, peak, ((ctx.data.counters.kills or 0) - k0) / 20))
end

density("map 1, fresh save", 1, { root = 1 }, "bamboo", "spawn_map1_fresh")
density("map 1, Orchard 4 + Big Basket", 1, { root = 1, dmg = 4, spawn = 4, cherry = 2, loot = 1 }, "bamboo", nil)
density("map 2, early build", 2, { root = 1, dmg = 8, spd = 3, spawn = 7, cherry = 3, grapes = 2, stam = 4 }, "meadow", "spawn_map2")
density("map 3, Orchard 12", 3, { root = 1, dmg = 20, spd = 10, spawn = 12, temper = 4, stam = 12, area = 2 }, "frost", nil)

------------------------------------------------------------------ frame cost: map 22, everything on
local late = { root = 1, dmg = 25, temper = 20, crit = 10, critd = 10, boss = 15, anc = 10, moonsteel = 10, spiritblade = 10,
	spd = 10, area = 8, double = 6, giant = 5, frenzy = 5, chain = 5, flurry = 3, clone = 1, clones = 3, shadowarts = 8,
	clonerush = 3, shuriken = 1, zap = 1, shurBounce = 5, items = 8, bomb = 1, magnet = 1, dragon = 1, dfury = 5, dsize = 5,
	bolt = 1, storm = 5, frost = 1, max = 5, spawn = 12, seeds = 4, juicer = 1, spout = 1, night = 1, slick = 1, turbo = 1 }
for k = 9, 22 do late["edge" .. k] = 6 end
-- weak = the same tools without the damage multipliers: nothing dies, the field fills up (worst case for drawing)
local weak = table.clone(late)
for _, id in { "anc", "moonsteel", "spiritblade", "edge9", "edge10", "edge11", "edge12", "edge13", "edge14", "edge15",
	"edge16", "edge17", "edge18", "edge19", "edge20", "edge21", "edge22" } do weak[id] = nil end
local function stress(label, tree, tag)
	math.randomseed(9)
	local sc = enter(22, tree, "aurora")
	sc.run.cards.thunder = 3
	sc.run.cards.frostAura = 1
	sc.run.cards.fruitOnHit = 0.12
	sc:recalc()
	frames(45)
	sc.timers.frenzy = 1e9 -- FRUIT FRENZY the whole time: max fruits + 15, spawn x3
	local worst, sum, cnt, peakF, peakP = 0, 0, 0, 0, 0
	for i = 1, 900 do
		if i % 60 == 1 then
			sc:spawnItem("charm_bolt")
			sc:spawnItem("shuriken")
			sc:spawnItem("scroll")
		end
		if i % 120 == 30 then sc:spawnItem("charm_frost") end
		if i == 300 then sc:spawnBoss() end
		local t = (sc.boss and not sc.boss.dead and i % 3 == 0) and sc.boss or bestSpot(sc)
		if t then move(t.x, t.y) end
		sc.stamina = sc.s.maxStamina
		if sc.state == "draft" then sc:pickCard(sc.draft.cards[1]) end
		local t0 = os.clock()
		frames(1)
		local dt = os.clock() - t0
		if i > 30 then
			worst = math.max(worst, dt)
			sum += dt
			cnt += 1
		end
		peakF = math.max(peakF, alive(sc))
		peakP = math.max(peakP, #sc.fx.parts)
		if i == 360 then shot(tag) end
	end
	print(string.format("%-28s (update+draw, luau.exe interpreter): avg %.2f ms, worst %.2f ms; fruits peak %d, particles peak %d, kills %d",
		label, sum / cnt * 1000, worst * 1000, peakF, peakP, ctx.data.counters.kills or 0))
end
ctx.data.counters = {}
stress("map 22 full field", weak, "spawn_map22_full")
ctx.data.counters = {}
stress("map 22 kill storm", late, "spawn_map22_stress")
-- HUD with big numbers and a rebirth: boss bar, damage numbers, "x2 DMG"
math.randomseed(3)
ctx.data.rebirths = 2
local sc = enter(22, late, "aurora")
ctx.data.rebirths = 2
sc:recalc()
frames(60)
sc:spawnBoss()
for i = 1, 20 do
	if not sc.boss or sc.boss.dead then break end
	move(sc.boss.x, sc.boss.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
print("rebirth label:", sc.rbLabel, "boss hp left", sc.boss and sc.boss.hp or "dead")
shot("spawn_map22_hud_rebirth")
ctx.data.rebirths = 0
