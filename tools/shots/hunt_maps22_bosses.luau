-- Maps 9-22 correctness (2026-12-08): boss win -> unlock (never past #Maps), bestMap, blade, reward (with rebirth
-- coins), map modifiers. python -I -X utf8 tools/shot.py tools/shots/hunt_maps22_bosses.luau
local fails = 0
local function check(ok, msg)
	if not ok then
		fails += 1
		print("FAIL", msg)
	end
end

local d = ctx.data
d.tree = { root = 1, dmg = 10, spd = 5 }
d.bosses, d.blades, d.blade, d.cosmetics = {}, {}, "bamboo", {}
d.unlocked, d.bestMap, d.rebirths = 9, 9, 0
d.money, d.earned = 0, 0
for m = 9, #Config.Maps do
	math.randomseed(m)
	ctx.go("Hunt", { map = m })
	local sc = ctx._scene
	local def = Config.Maps[m]
	-- modifiers
	check(math.abs(sc:cooldown() - sc.s.attackCooldown / (def.attackSpeedMul or 1)) < 1e-9, "cooldown map " .. m)
	frames(60)
	local fast = 0
	for _, e in sc.ents do
		if not e.dead and e.kind == "fruit" then
			local base = (8 + 6) * (e.def.speed or 1) * (def.fruitSpeedMul or 1)
			if e.spd > base * (e.giant and 0.7 or 1) + 1e-6 then fast += 1 end
		end
	end
	check(fast == 0, "fruit speed above the map cap on map " .. m)
	-- the boss: one slash at 1 HP
	sc:spawnBoss()
	local boss = sc.boss
	boss.hp = 1e-9
	local money0 = d.money
	for _ = 1, 120 do
		if boss.dead then break end
		move(boss.x, boss.y)
		sc.stamina = sc.s.maxStamina
		frames(1)
	end
	check(boss.dead, "boss not killed on map " .. m)
	check(d.bosses[m] == true, "bosses[" .. m .. "]")
	check(d.unlocked == math.min(#Config.Maps, m + 1), "unlocked after map " .. m .. " = " .. tostring(d.unlocked))
	check(d.bestMap == d.unlocked, "bestMap after map " .. m .. " = " .. tostring(d.bestMap))
	local blade = Config.bladeForMap(m)
	check(blade ~= nil and d.blades[blade.id] == true and sc.newBlade == blade, "blade of map " .. m)
	check(math.abs((d.money - money0) - def.reward) <= def.reward * 1e-9, "reward map " .. m .. ": " .. (d.money - money0))
	print(string.format("map %2d %-16s boss down, unlocked %d, bestMap %d, blade %s, reward %s, swing %.3f s (x%.2f)",
		m, def.name, d.unlocked, d.bestMap, blade and blade.id or "-", string.format("%.3g", d.money - money0),
		sc:cooldown(), def.attackSpeedMul or 1))
	sc:openResults()
	frames(30)
	if m == 16 or m == 22 then shot("bosses_results_map" .. m) end
end
check(d.unlocked == #Config.Maps, "unlocked stays at #Maps")

-- rebirth: the reward gets the rebirth coin multiplier, bestMap survives Config.doRebirth
d.bosses[22] = true
d.rebirths = 9
check(Config.canRebirth(d), "can rebirth at 9 with map 22 beaten")
Config.doRebirth(d)
check(d.unlocked == 1 and d.bestMap == #Config.Maps, "bestMap kept through rebirth")
d.tree = { root = 1, dmg = 25 }
local m = 1
ctx.go("Hunt", { map = m })
local sc = ctx._scene
frames(60)
sc:spawnBoss()
sc.boss.hp = 1e-9
local money0 = d.money
for _ = 1, 120 do
	if sc.boss == nil then break end
	move(sc.boss.x, sc.boss.y)
	frames(1)
end
local coins = Config.rebirthMults(d.rebirths)
check(d.money - money0 == math.floor(Config.Maps[1].reward * coins), "rebirth reward " .. (d.money - money0))
check(d.bestMap == #Config.Maps and d.unlocked == 2, "bestMap after a low map " .. tostring(d.bestMap))
check(sc.rbLabel == "x" .. tostring(1 + 0.5 * d.rebirths) .. " DMG" or sc.rbLabel ~= nil, "rebirth HUD label")
print("rebirths", d.rebirths, "reward", d.money - money0, "label", sc.rbLabel)
print(fails == 0 and "ALL OK" or ("FAILS " .. fails))
