-- NOTE 2026-12-09: maps 6-22 now need several hunts each (Config.LATE_QUOTA, quota carries over); this one-shot budget
-- model no longer matches them. Judge pacing with tools/shots/progression.luau; use this one for relative stat checks.
-- Balance check for maps 1-22 (2026-12-08): python -I -X utf8 tools/shot.py tools/shots/balance22.luau
-- For each map: the tree a player has when arriving there, then the boss kill time and the quota time.
-- Build on arrival at map m:
--   budget = (3 * sum of rewards of maps 1..m-1 + reward of map m-1) * rebirth coin mult  (map 1: 3 * its quota)
--   UTIL_SHARE of it goes to stamina / spawn / field nodes (cheapest level first: a real player buys them too,
--   without them a run on a late map lasts 5 s), the rest goes to a greedy buyer: best boss DPS gain per coin among
--   the damage nodes; a node's missing parents (parent, parentLevel) are bought with it; needMap and max respected.
--   Equipped blade = the blade of map m-1 (the best one won so far).
-- Boss time: reticle on the boss, stamina refilled (like hunt_late_measure.luau), 3 seeds.
-- Quota time: cursor scheme, a tracker that flicks the cursor (CURSOR_SPEED px/s) to the fruit with the most quota value
--   in reach per second of work; stamina drain and slice cost on. When the stamina runs out the run is counted and the
--   stamina refilled: runs = quota time / length of the first run. (In the game the quota restarts every run, so
--   runs > 1 means "buy upgrades with that run's fruit and come back".)
-- Set BAL_REBIRTHS / BAL_MAPS before this file runs to change them (default: rebirths 0 and 2, maps 1..22).

local REBIRTH_LIST = BAL_REBIRTHS or { 0, 2 }
local MAP_FROM, MAP_TO = (BAL_MAPS or {})[1] or 1, (BAL_MAPS or {})[2] or #Config.Maps
local SEEDS = BAL_SEEDS or 3
local UTIL_SHARE = 0.25
local CURSOR_SPEED = 450
local DT = 1 / 60
local MAX_SIM = 240 -- seconds
local NOSIM = BAL_NOSIM -- true: only the builds and the analytic boss DPS (fast, for tuning)
-- BAL_COINS = true: sensitivity check for the Royal Press nodes (coin*, x1.2 coins each level). COIN_SHARE of the budget
-- buys coin levels (cheapest first) and the next map's budget is multiplied by the moneyMult owned on this map
-- (bottle income grows with it; boss rewards do not, so this is an upper bound).
local COINS = BAL_COINS
local COIN_SHARE = 0.15
local COIN_NODES = {}


local Tree, TI = Config.Tree, Config.TreeIndex
local DAMAGE = { "dmg", "spd", "temper", "double", "crit", "critd", "boss", "execute", "anc", "moonsteel", "spiritblade", "flurry" }
for m = 9, 22 do table.insert(DAMAGE, "edge" .. m) end
for m = 9, 22 do if TI["coin" .. m] then table.insert(COIN_NODES, "coin" .. m) end end
local UTIL = { "stam", "endure", "spawn", "max", "giant", "frenzy" }
for m = 9, 22 do
	if TI["lungs" .. m] then table.insert(UTIL, "lungs" .. m) end
	if TI["grow" .. m] then table.insert(UTIL, "grow" .. m) end
end

------------------------------------------------------------------ buyer
local function lv(tree, id) return tree[id] or 0 end

-- levels (in order) needed so that `id` reaches `want`, parents first; nil if blocked (needMap / max)
local function plan(tree, id, want, map, out, tmp)
	local n = TI[id]
	local have = tmp[id] or lv(tree, id)
	if have >= want then return true end
	if want > n.max or (n.needMap and map < n.needMap) then return false end
	if n.parent and not plan(tree, n.parent, n.parentLevel or 1, map, out, tmp) then return false end
	for l = have, want - 1 do table.insert(out, { id = id, cost = Config.nodeCost(n, l) }) end
	tmp[id] = want
	return true
end

local function bundle(tree, id, map)
	local out, tmp = {}, {}
	if not plan(tree, id, lv(tree, id) + 1, map, out, tmp) then return nil end
	local cost = 0
	for _, b in out do cost += b.cost end
	return out, cost
end

local function apply(tree, list)
	for _, b in list do tree[b.id] = lv(tree, b.id) + 1 end
end

local function fakeData(tree, blade, rebirths)
	return { tree = tree, blade = blade, blades = { [blade] = true }, rebirths = rebirths }
end

-- boss damage per second the greedy maximizes (crit, boss slayer, double strike, flurry, execute ~ last 30%)
local function bossDps(s, mapDef)
	local crit = 1 + math.min(1, s.critChance) * (s.critMult - 1)
	local flurry = s.flurry > 0 and (1 + (1 + math.floor(s.flurry)) / 5) or 1
	local cd = s.attackCooldown / (mapDef.attackSpeedMul or 1)
	return s.damage * (1 + s.bossDamage) * crit * (1 + math.min(1, s.doubleStrike)) * flurry * (1 + 0.3 * s.execute) / cd
end

local function buildTree(map, rebirths, incomeMult)
	local blade = (map > 1 and Config.bladeForMap(map - 1) or Config.Blades[1]).id
	local budget
	if map == 1 then
		budget = 3 * Config.Maps[1].quota
	else
		local sum = 0
		for k = 1, map - 1 do sum += Config.Maps[k].reward end
		budget = 3 * sum + Config.Maps[map - 1].reward
	end
	budget *= (Config.rebirthMults(rebirths)) * (incomeMult or 1)
	local tree = { root = 1 }
	local mapDef = Config.Maps[map]
	local coinSpent = 0
	if COINS then
		while true do
			local best, bestCost
			for _, id in COIN_NODES do
				local list, cost = bundle(tree, id, map)
				if list and (not bestCost or cost < bestCost) then best, bestCost = list, cost end
			end
			if not best or coinSpent + bestCost > budget * COIN_SHARE then break end
			apply(tree, best)
			coinSpent += bestCost
		end
	end
	-- utility: cheapest next level first, within the share
	local util = budget * UTIL_SHARE
	local spent = 0
	while true do
		local best, bestCost
		for _, id in UTIL do
			local list, cost = bundle(tree, id, map)
			if list and (not bestCost or cost < bestCost) then best, bestCost = list, cost end
		end
		if not best or spent + bestCost > util then break end
		apply(tree, best)
		spent += bestCost
	end
	-- damage: best log(DPS gain) per coin
	local money = budget - spent - coinSpent
	local base = bossDps(Config.stats(fakeData(tree, blade, rebirths)), mapDef)
	while true do
		local best, bestCost, bestScore, bestDps
		for _, id in DAMAGE do
			local list, cost = bundle(tree, id, map)
			if list and cost <= money then
				local t2 = table.clone(tree)
				apply(t2, list)
				local d = bossDps(Config.stats(fakeData(t2, blade, rebirths)), mapDef)
				local score = math.log(d / base) / math.max(cost, 1)
				if d > base * 1.000001 and (not bestScore or score > bestScore) then
					best, bestCost, bestScore, bestDps = list, cost, score, d
				end
			end
		end
		if not best then break end
		apply(tree, best)
		money -= bestCost
		base = bestDps
	end
	return tree, blade, budget
end

------------------------------------------------------------------ sim helpers (update only, no drawing)
local function enter(map, tree, blade, rebirths)
	local d = ctx.data
	d.tree, d.unlocked, d.bosses = tree, map, {}
	d.blades, d.blade, d.rebirths = { [blade] = true }, blade, rebirths
	d.cosmetics = {}
	input.device, input.scheme, input.touch = "pc", "cursor", false
	input.down, input.pressed, input.released = false, false, false
	ctx.go("Hunt", { map = map })
	return ctx._scene
end

local function tick(sc)
	ctx.time += DT
	input.captureStick = false
	sc:update(DT, input)
	table.clear(input.keys)
end

local function bossTime(map, tree, blade, rebirths)
	local total = 0
	for r = 1, SEEDS do
		math.randomseed(100 + r)
		local sc = enter(map, tree, blade, rebirths)
		for _ = 1, 45 do tick(sc) end
		sc:spawnBoss()
		local boss = sc.boss
		local n = 0
		while not boss.dead and n < 60 * MAX_SIM do
			input.x, input.y = boss.x, boss.y
			sc.stamina = sc.s.maxStamina
			if sc.state == "draft" then sc:pickCard(sc.draft.cards[1]) end
			tick(sc)
			n += 1
		end
		total += n / 60
	end
	return total / SEEDS
end

-- quota: returns quota seconds, first run length (s), kills
local function quotaTime(map, tree, blade, rebirths)
	local tq, tr, tk = 0, 0, 0
	for r = 1, SEEDS do
		math.randomseed(200 + r)
		local sc = enter(map, tree, blade, rebirths)
		local cx, cy = 240, 135
		local tgt, tgen, retarget = nil, 0, 0
		local runLen, n, kills0 = nil, 0, (ctx.data.counters.kills or 0)
		while not sc.bossSpawned and n < 60 * MAX_SIM do
			local s = sc.s
			if sc.stamina < 0.25 and sc.state == "play" and sc.p.landed then
				runLen = runLen or n / 60
				sc.stamina = s.maxStamina
			end
			if sc.state == "draft" then sc:pickCard(sc.draft.cards[1]) end
			retarget -= 1
			if retarget <= 0 or not tgt or tgt.dead or tgt.gen ~= tgen then
				retarget = 6
				local R, cd, dmg = sc:radius(), sc:cooldown(), math.max(s.damage, 1e-9)
				local best, bs = nil, -1
				local ents = sc.ents
				for i = 1, #ents do
					local e = ents[i]
					if not e.dead and e.kind == "fruit" then
						local v = 0
						for j = 1, #ents do
							local f = ents[j]
							if not f.dead and f.kind == "fruit" then
								local rr = R + f.r * 0.6
								if (f.x - e.x) ^ 2 + (f.y - e.y) ^ 2 <= rr * rr then
									v += f.def.value * (f.giant and 8 or 1)
								end
							end
						end
						local travel = math.sqrt((e.x - cx) ^ 2 + (e.y - cy) ^ 2) / CURSOR_SPEED
						local sc2 = v / (travel + math.ceil(e.hp / dmg) * cd)
						if sc2 > bs then best, bs = e, sc2 end
					end
				end
				tgt = best
				tgen = best and best.gen or 0
			end
			if tgt and not tgt.dead then
				local dx, dy = tgt.x - cx, tgt.y - cy
				local d = math.sqrt(dx * dx + dy * dy)
				local step = CURSOR_SPEED * DT
				if d <= step then cx, cy = tgt.x, tgt.y else cx, cy = cx + dx / d * step, cy + dy / d * step end
			end
			input.x, input.y = cx, cy
			tick(sc)
			n += 1
		end
		-- a run that never ran dry: measure how long the stamina would last at the drain that was seen
		if not runLen then
			local used = sc.s.maxStamina - sc.stamina
			runLen = used > 0 and (n / 60) * sc.s.maxStamina / used or 999
		end
		tq += n / 60
		tr += runLen
		tk += (ctx.data.counters.kills or 0) - kills0
	end
	return tq / SEEDS, tr / SEEDS, tk / SEEDS
end

local function g(x) return string.format("%.3g", x) end

for _, rb in REBIRTH_LIST do
	print(string.format("==== rebirths = %d ====", rb))
	print("map name              budget    dmg/hit   bossHP    boss s  run s  quota s  runs  kills  HP/dps  dps x/map  edges(lv)")
	local lastDps = nil
	local income = 1
	for m = MAP_FROM, MAP_TO do
		local clock = os.clock()
		local tree, blade, budget = buildTree(m, rb, income)
		local s = Config.stats(fakeData(tree, blade, rb))
		if COINS then income = s.moneyMult end
		local dps = bossDps(s, Config.Maps[m])
		local bt, qt, rl, kills = 0, 0, 1, 0
		if not NOSIM then
			bt = bossTime(m, tree, blade, rb)
			qt, rl, kills = quotaTime(m, tree, blade, rb)
		end
		local edges = {}
		for k = 9, 22 do if (tree["edge" .. k] or 0) > 0 then table.insert(edges, k .. ":" .. tree["edge" .. k]) end end
		print(string.format("%2d %-18s %9s %9s %9s %6.1f %6.1f %8.1f %5.2f %6.0f %7.1f %6.2f  M%.3g anc%d moon%d spirit%d stam%.0f spawn%d %s  (%.1fs)",
			m, Config.Maps[m].name, g(budget), g(s.damage), g(Config.Maps[m].bossHp), bt, rl, qt, qt / rl, kills,
			Config.Maps[m].bossHp / dps, lastDps and dps / lastDps or 0,
			s.moneyMult, tree.anc or 0, tree.moonsteel or 0, tree.spiritblade or 0, s.maxStamina, tree.spawn or 0, table.concat(edges, " "), os.clock() - clock))
		lastDps = dps
	end
end
