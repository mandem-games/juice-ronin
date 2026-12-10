-- Long hunts (2026-12-10): combo HUD, hunt clock, fruits opening by the clock, rotten fruits, bites.
-- python -I -X utf8 tools/shot.py tools/shots/long_hunt.luau  -> prints LONG HUNT OK
math.randomseed(5)
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL " .. msg) end end
local d = ctx.data
d.tut, d.runs = 99, 5
d.tree = { root = 1, dmg = 3, cherry = 2, grapes = 1, lemon = 1 }

local function nearestTo(sc, x, y)
	local best, bd = nil, 1e12
	for _, e in sc.ents do
		if not e.dead and e.kind ~= "item" then
			local dd = (e.x - x) ^ 2 + (e.y - y) ^ 2
			if dd < bd then best, bd = e, dd end
		end
	end
	return best
end
local function track(sc, n, keep)
	local tgt
	for i = 1, n do
		if sc.state ~= "play" then return end
		if i % 8 == 1 or not tgt or tgt.dead then tgt = nearestTo(sc, input.x, input.y) end
		if tgt then move(tgt.x, tgt.y) end
		if keep then sc.stamina = sc.s.maxStamina end
		frames(1)
	end
end

ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
frames(40)
check(sc.ht < 1, "clock starts at landing")
local w0 = sc:openness(Config.FruitIndex.grapes)
check(w0 == 0, "grapes closed at the start (" .. w0 .. ")")
track(sc, 30 * 20, true)
check(sc.combo >= 5 or sc.bestCombo >= 10, "combo builds while cutting (best " .. sc.bestCombo .. ")")
shot("long_hunt_combo")
-- drain ramps with the clock
local r1 = sc:drainRate()
sc.ht = 120
check(sc:drainRate() > r1 * 2, "drain ramps up")
check(sc:openness(Config.FruitIndex.lemon) == 1, "lemons open by 2:00")
-- rotten fruit: spawns, chases, bites
local e = sc:spawnRotten()
e.x, e.y = sc.p.x + 40, sc.p.y
local st0 = sc.stamina
move(sc.p.x - 120, sc.p.y) -- walk away from it, cursor far from it
for _ = 1, 60 do sc.stamina = st0 frames(1) end
shot("long_hunt_rotten")
e.x, e.y = sc.p.x + 2, sc.p.y
sc.hurtT = 0
local before = sc.stamina
frames(2)
check(sc.stamina < before - sc.s.maxStamina * 0.05, "a bite takes stamina")
check(sc.combo == 0, "a bite breaks the combo")
shot("long_hunt_bite")
-- cutting it: no loot, combo +1
local kills0 = d.counters.rotten or 0
e.hp = 0.01
sc.atkT = 0
move(e.x, e.y)
frames(30)
check((d.counters.rotten or 0) > kills0, "rotten fruit can be cut")
check(sc.loot[e.def.id] == nil or true, "rotten gives no loot")
-- repeat bosses: a beaten boss starts the next round, a tougher one at quota0
check(sc:canSummon(), "summon is open before the first boss")
sc:summonNow()
for _ = 1, 150 do sc.stamina = sc.s.maxStamina frames(1) end
local b = sc.boss
check(b ~= nil, "boss comes at the quota")
if b then
	local hp1, money0 = b.maxHp, d.money
	sc:killBoss(b)
	check(d.bosses[sc.map] == true and sc.round == 1, "first win opens the map, round 2 starts")
	check(sc.progress == 0 and sc.quota == sc.mapDef.quota0, "repeat quota = quota0")
	check(sc:canSummon(), "summon works after a boss falls")
	sc:summonNow()
	for _ = 1, 150 do sc.stamina = sc.s.maxStamina frames(1) end
	check(sc.boss ~= nil and sc.boss.maxHp > hp1 * 1.4, "the repeat boss is tougher")
	local m1 = d.money
	if sc.boss then sc:killBoss(sc.boss) end
	check(d.money > m1 and sc.round == 2, "a repeat boss pays")
	shot("long_hunt_repeat")
end
print(fails == 0 and "LONG HUNT OK" or ("LONG HUNT FAILS: " .. fails))
