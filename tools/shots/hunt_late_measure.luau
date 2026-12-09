-- Boss kill time + frame cost for late builds: python -I -X utf8 tools/shot.py tools/shots/hunt_late_measure.luau
-- Reticle kept on the boss (cursor scheme), stamina refilled, simulated at 60 fps.

local function bossTime(label, tree, map, blade, runs)
	local total, list = 0, {}
	for r = 1, runs do
		math.randomseed(100 + r)
		ctx.data.tree = tree
		ctx.data.unlocked = 8
		ctx.data.bosses = {}
		ctx.data.blades = { [blade] = true }
		ctx.data.blade = blade
		ctx.data.cosmetics = {}
		device("pc")
		ctx.go("Hunt", { map = map })
		local sc = ctx._scene
		frames(45)
		sc:spawnBoss()
		local boss = sc.boss
		local n = 0
		while not boss.dead and n < 60 * 600 do
			move(boss.x, boss.y)
			sc.stamina = sc.s.maxStamina
			if sc.state == "draft" then sc:pickCard(sc.draft.cards[1]) end -- no power star luck in the number
			frames(1)
			n += 1
		end
		total += n / 60
		table.insert(list, string.format("%.1f", n / 60))
		if r == 1 then
			local s = sc.s
			print(string.format("%s: damage/hit %.0f, crit %.0f%% x%.1f, boss +%.0f%%, swing every %.3f s, boss HP %s",
				label, s.damage, s.critChance * 100, s.critMult, s.bossDamage * 100, sc:cooldown(), Config.Maps[map].bossHp))
		end
	end
	print(string.format("%s: boss killed in %.1f s on average (%s)", label, total / runs, table.concat(list, ", ")))
end

bossTime("MAP 3 mid build", { root = 1, dmg = 21, temper = 8, crit = 3, boss = 4, anc = 1, spd = 10 }, 3, "bamboo", 5)
bossTime("MAP 5 build", { root = 1, dmg = 25, temper = 17, crit = 10, critd = 6, boss = 11, anc = 4, spd = 10 }, 5, "sakura", 5)

------------------------------------------------------------------ frame cost: everything at once
math.randomseed(9)
ctx.data.tree = { root = 1, dmg = 25, temper = 17, crit = 10, critd = 6, boss = 11, anc = 4, spd = 10, giant = 5, frenzy = 5,
	chain = 5, flurry = 3, clone = 1, clones = 3, shadowarts = 8, clonerush = 3, shuriken = 1, zap = 1, shurBounce = 5,
	items = 8, bomb = 1, magnet = 1, dragon = 1, dfury = 5, dsize = 5, bolt = 1, storm = 5, frost = 1, max = 5, spawn = 12, seeds = 4 }
ctx.data.blade = "sakura"
ctx.go("Hunt", { map = 6 })
local sc = ctx._scene
sc.run.cards.thunder = 3
sc.run.cards.frostAura = 1
sc:recalc()
frames(45)
sc.timers.frenzy = 1e9
local function nearest()
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and e.kind ~= "item" then
			local d = (e.x - input.x) ^ 2 + (e.y - input.y) ^ 2
			if d < bd then best, bd = e, d end
		end
	end
	return best
end
local worst, sum, cnt = 0, 0, 0
for i = 1, 600 do
	if i % 60 == 1 then
		sc:spawnItem("charm_bolt")
		sc:spawnItem("shuriken")
		sc:spawnItem("scroll")
	end
	if i % 120 == 30 then sc:spawnItem("charm_frost") end
	local t = nearest()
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
	if i == 300 then shot("late_stress") end
end
local nb = 0
for _, b in sc.bolts do if b.on then nb += 1 end end
print(string.format("stress frame (update+draw, luau.exe, includes PNG-free frames only): avg %.2f ms, worst %.2f ms; ents %d, particles %d",
	sum / cnt * 1000, worst * 1000, #sc.ents, #sc.fx.parts))
