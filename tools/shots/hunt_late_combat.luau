-- Late-game hunt combat (CONTRACT "Late game & content"): python -I -X utf8 tools/shot.py tools/shots/hunt_late_combat.luau
-- Shots: tools/out/shots/late_*.png
math.randomseed(11)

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

local function land()
	frames(40)
end

local function setup(tree, map, extra)
	ctx.data.tree = tree
	ctx.data.unlocked = 8
	ctx.data.bosses = {}
	ctx.data.blades = {}
	ctx.data.blade = "bamboo"
	ctx.data.cosmetics = {}
	ctx.data.counters = nil -- old save: Hunt must create it
	for k, v in extra or {} do ctx.data[k] = v end
	device("pc")
	move(240, 135)
	ctx.go("Hunt", { map = map })
	return ctx._scene
end

local BASE = { root = 1, dmg = 21, temper = 8, crit = 3, boss = 4, anc = 1, spd = 10, star = 1, shuriken = 1, items = 4, bomb = 1,
	magnet = 1, seeds = 4, clone = 1, double = 2, stam = 6 }

------------------------------------------------------------------ map 3: crits, giants, chain, flurry
local t3 = table.clone(BASE)
t3.giant = 5
t3.chain = 5
t3.flurry = 2
t3.critd = 3
local sc = setup(t3, 3)
print("counters created:", ctx.data.counters ~= nil)
sc.run.cards.giantChance = 0.4 -- lots of giants for the screenshot
sc.run.cards.critChance = 0.3
sc:recalc()
land()
track(160, true)
shot("late_map3_fight")
local giants = 0
for _, e in sc.ents do if e.giant and not e.dead then giants += 1 end end
print("giants on field:", giants, "s.damage", sc.s.damage, "critMult", sc.s.critMult, "chain", sc.s.chain, "flurry", sc.s.flurry)
sc.swings = 4 -- the next swing is a Flurry swing
sc.atkT = 0
track(4, true)
shot("late_map3_flurry")
track(120, true)
shot("late_map3_later")
local c = ctx.data.counters
print("counters: kills", c.kills, "hits", c.hits, "crits", c.crits, "giants", c.giants, "items", c.items, "seeds", c.seeds)

------------------------------------------------------------------ lightning + frost charms
local tl = table.clone(BASE)
tl.bolt = 1
tl.storm = 3
tl.frost = 1
sc = setup(tl, 3)
land()
print("item pool:", table.concat(sc.itemList, ","))
track(60, true)
local it = sc:spawnItem("charm_bolt", 240, 140)
move(240, 140)
sc.atkT = 0
for _ = 1, 30 do
	frames(1)
	if it.dead then break end
end
frames(6)
shot("late_lightning")
frames(30)
sc.boss = nil
sc:spawnBoss()
frames(5)
local fr = sc:spawnItem("charm_frost", 200, 120)
move(200, 120)
sc.atkT = 0
for _ = 1, 30 do
	frames(1)
	if fr.dead then break end
end
frames(20)
move(60, 230)
frames(20)
shot("late_frost")
local nf = 0
for _, e in sc.ents do if e.frozen > 0 and e.kind == "fruit" then nf += 1 end end
print("frozen fruits:", nf, "boss slowed for:", sc.boss and sc.boss.frozen, "items counter", ctx.data.counters.items)

------------------------------------------------------------------ thunder card + frost aura + berserk (triple skin on)
ctx.premium.owned["skin_samurai_triple"] = true
sc = setup(table.clone(BASE), 3, { cosmetics = { samurai = "triple" } })
sc.run.cards.thunder = 2
sc.run.cards.frostAura = 1
sc.run.cards.berserk = 0.8
sc:recalc()
land()
print("skin:", sc.skinS)
track(100, true)
sc.thunderT = 3.95
for _ = 1, 6 do track(1, true) end
shot("late_thunder")

------------------------------------------------------------------ boss fight + crits + kill -> blade
sc = setup(table.clone(BASE), 3)
land()
track(30, true)
sc:spawnBoss()
local boss = sc.boss
for _ = 1, 90 do
	move(boss.x, boss.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
shot("late_boss_fight")
sc.run.cards.critChance = 0.6 -- a hard-crit build for gold numbers
sc:recalc()
for _ = 1, 40 do
	move(boss.x, boss.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
shot("late_boss_crits")
boss.hp = boss.maxHp * 0.02
for _ = 1, 120 do
	if boss.dead then break end
	move(boss.x, boss.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
frames(8)
shot("late_boss_dead")
frames(150)
shot("late_blade_banner")
print("blades:", ctx.data.blades.ember, "bosses counter", ctx.data.counters.bosses)
sc:openResults()
frames(30)
shot("late_results_blade")

------------------------------------------------------------------ maps 7 and 8: big dragon, storm shuriken
local tlate = table.clone(BASE)
tlate.dmg, tlate.temper, tlate.anc, tlate.moonsteel = 25, 20, 6, 5
tlate.dragon = 1
tlate.dfury = 3
tlate.dsize = 5
tlate.zap = 1
tlate.shurBounce = 3
for m = 7, 8 do
	sc = setup(tlate, m)
	land()
	track(150, true)
	shot("late_map" .. m)
end
sc:spawnItem("scroll", 240, 140)
sc:spawnItem("shuriken", 300, 160)
move(240, 140)
sc.atkT = 0
frames(10)
move(300, 160)
sc.atkT = 0
frames(6)
shot("late_zap")
frames(40)
shot("late_dragon")
local ng = 0
for _, e in sc.ents do if e.golden then ng += 1 end end
print("golden fruits on palace field:", ng)

------------------------------------------------------------------ frenzy
local tf = table.clone(BASE)
tf.frenzy = 3
sc = setup(tf, 2)
land()
track(20, true)
sc.frenzyT = 39.9
sc.banners = {}
track(12, true)
shot("late_frenzy_banner")
track(150, true)
shot("late_frenzy")
print("frenzy fruits:", sc.nFruits, "timer", sc.timers.frenzy)

------------------------------------------------------------------ "move" scheme + AUTO with the new stats
sc = setup(t3, 3, { settings = { pc = "move", touch = "cursor", pad = "move" } })
sc.run.cards.thunder = 1
sc:recalc()
land()
for _ = 1, 200 do
	stick(0.4, 0.2)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
stick(0, 0)
print("move scheme: swings", sc.swings, "kills", ctx.data.counters.kills)
shot("late_move")
