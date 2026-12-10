-- Progression bot: a fresh save played map 1..LOOP_MAXMAP by a simple bot (hunt -> stand -> tree, cheapest useful node
-- first). Prints one row per hunt and "map N boss after K hunts on it, total ..., boss fight S s" per map.
-- Pacing since the long hunts (2026-12-10, CONTRACT.md -> Long hunts): hunts 1-4.5 min, maps 6-22 2-4 hunts each,
-- whole game ~3 h; boss fight (summed over hunts) mostly 10-40 s. The bot cuts rotten fruit near the samurai first.
-- Run: python -I -X utf8 tools/shot.py tools/shots/progression.luau  (~10 s per 10 maps). Change LOOP_SEED for spread.
-- balance22.luau is the older one-shot checker (arrival budget = 3 x rewards); it ignores farming and the quota carry-over.
LOOP_POLICY='cheap' LOOP_CS=380 LOOP_MAXMAP=22 LOOP_CAP=240 LOOP_SEED=11 LOOP_MAXHUNTS=25
local DT = 1 / 30
local CS = LOOP_CS or 380 -- cursor px/s
local POLICY = LOOP_POLICY or "cheap"
local MAXMAP = LOOP_MAXMAP or 3
local MAXHUNTS = LOOP_MAXHUNTS or 80
local HuntM = require(Folder.Scenes.Hunt)
local ShopM = require(Folder.Scenes.Shop)
local TI = Config.TreeIndex
ctx.noRebirthOffer = true
local d = ctx.data
d.tut = 99
math.randomseed(LOOP_SEED or 7)

local function tick(sc)
	ctx.time += DT
	input.captureStick = false
	input.pressed = false
	sc:update(DT, input)
	table.clear(input.keys)
end

local USEFUL = { dmg=1, stam=1, spawn=1, spd=1, area=1, cherry=1, grapes=1, lemon=1, banana=1, melon=1, juicy=1, juicer=1,
	temper=1, boss=1, crit=1, double=1, star=1, loot=1, max=1, silver=1, lucky=1, spout=1, night=1, endure=1, anc=1, critd=1,
	soil=1, giant=1, frenzy=1, gold=1, ruby=1, sp_pear=1, sp_blueberry=1, sp_kiwi=1, sp_pepper=1, sp_coconut=1, sp_dragon=1,
	onhit=1, xp=1, shuriken=1, items=1, bomb=1, turbo=1, slick=1 }

local function canNode(n)
	local lv = d.tree[n.id] or 0
	if lv >= n.max then return false end
	if n.needMap and (d.unlocked or 1) < n.needMap then return false end
	if n.parent and (d.tree[n.parent] or 0) < (n.parentLevel or 1) then return false end
	return true
end

local function shopping(sh)
	local bought = {}
	while true do
		local best, bc
		for _, n in Config.Tree do
			if canNode(n) and (POLICY == "cheap" or USEFUL[n.id]) then
				local c = Config.nodeCost(n, d.tree[n.id] or 0)
				if not bc or c < bc then best, bc = n, c end
			end
		end
		if not best or bc > d.money then break end
		d.money -= bc
		local lv = (d.tree[best.id] or 0) + 1
		d.tree[best.id] = lv
		sh:treeBuy(best, lv)
		bought[best.id] = (bought[best.id] or 0) + 1
	end
	local parts = {}
	for k, v in bought do table.insert(parts, k .. "+" .. v) end
	table.sort(parts)
	return table.concat(parts, " ")
end

local function hunt(map)
	d.map = map
	local sc = HuntM.new(ctx)
	sc:enter({ map = map })
	local cx, cy = 240, 135
	local tgt, tgen, rt = nil, 0, 0
	local n = 0
	local bossSeen, bossT0, bossEndHp = false, 0, nil
	local bossLast = 0
	while sc.state ~= "results" and n < 30 * (LOOP_CAP or 600) do
		if sc.state == "offer" then sc:openResults() break end
		if sc.state == "draft" then sc:pickCard(sc.draft.cards[1]) end
		local s = sc.s
		rt -= 1
		if sc.boss and not sc.boss.dead then
			if not bossSeen then bossSeen, bossT0 = true, n / 30 end
			bossLast = n / 30
			tgt = sc.boss
		elseif rt <= 0 or not tgt or tgt.dead or tgt.gen ~= tgen then
			rt = 4
			local R, cd, dmg = sc:radius(), sc:cooldown(), math.max(s.damage, 1e-9)
			local best, bs = nil, -1
			for _, e in sc.ents do
				if not e.dead and e.kind == "item" then
					local travel = math.sqrt((e.x - cx) ^ 2 + (e.y - cy) ^ 2) / CS
					local v = 1e12 / (travel + 0.3)
					if v > bs then best, bs = e, v end
				elseif not e.dead and e.kind == "rotten" and (e.x - sc.p.x) ^ 2 + (e.y - sc.p.y) ^ 2 < 75 * 75 then
					-- long hunts: a rotten fruit close to the samurai gets cut first (a player would)
					local travel = math.sqrt((e.x - cx) ^ 2 + (e.y - cy) ^ 2) / CS
					local v = 1e11 / (travel + 0.3)
					if v > bs then best, bs = e, v end
				elseif not e.dead and e.kind == "fruit" then
					local v = 0
					for _, f in sc.ents do
						if not f.dead and f.kind == "fruit" then
							local rr = R + f.r * 0.6
							if (f.x - e.x) ^ 2 + (f.y - e.y) ^ 2 <= rr * rr then v += f.def.value end
						end
					end
					local travel = math.sqrt((e.x - cx) ^ 2 + (e.y - cy) ^ 2) / CS
					local sc2 = v / (travel + math.ceil(e.hp / dmg) * cd)
					if sc2 > bs then best, bs = e, sc2 end
				end
			end
			tgt = best
			tgen = best and best.gen or 0
		end
		if tgt and not tgt.dead then
			local dx, dy = tgt.x - cx, tgt.y - cy
			local dd = math.sqrt(dx * dx + dy * dy)
			local step = CS * DT
			if dd <= step then cx, cy = tgt.x, tgt.y else cx, cy = cx + dx / dd * step, cy + dy / dd * step end
		end
		input.x, input.y = cx, cy
		tick(sc)
		n += 1
	end
	if sc.state ~= "results" then sc:openResults() end
	local bossLeft = (sc.boss and not sc.boss.dead) and (sc.boss.hp / sc.boss.maxHp) or nil
	local loot = 0
	for _, c in sc.loot do loot += c end
	local out = { t = n / 30, loot = loot, q = sc.progress / sc.mapDef.quota, bossSeen = bossSeen,
		killed = sc.bossKilled, bossLeft = bossLeft, qT = bossSeen and bossT0 or -1, bT = bossSeen and (bossLast - bossT0) or 0, seeds = sc.seeds, cards = 0, soh = sc.s.staminaOnHit, soha = sc.s.staminaOnHitAmount, stEnd = sc.stamina, hits = sc.hits }
	sc:exit()
	return out
end

local function stand()
	local sh = ShopM.new(ctx)
	local m0 = d.money
	sh:enter({ fromHunt = true, loot = {}, lootApplied = true })
	local n = 0
	while n < 30 * 900 do
		tick(sh)
		n += 1
		if sh.stockTotal <= 0 and #sh.bottles == 0 and #sh.flying == 0 and #sh.ready == 0 and #sh.introFruits == 0 then break end
	end
	local gain = d.money - m0
	return sh, n / 30, gain
end

print(string.format("policy=%s cursor=%d", POLICY, CS))
print("hunt map  run_s  loot  quota%  boss      stand_s  coins     money_after  stam  dmg   bought")
local clock, huntN, total = 0, 0, 0
local perMap = {}
local bossSum = {}
for map = 1, MAXMAP do
	local hm = 0
	local firstSeen
	while true do
		huntN += 1; hm += 1
		local r = hunt(map)
		local sh, st, gain = stand()
		local bought = shopping(sh)
		sh:exit()
		local s = ctx.stats()
		total += r.t + st + 12 -- 12 s: results, offer NO THANKS, wipes, tree browsing
		local bs = r.killed and "KILLED" or (r.bossLeft and string.format("left%2d%%", math.floor(r.bossLeft * 100)) or (r.bossSeen and "seen" or "-"))
		print(string.format("qT=%5.1f bT=%5.1f %3d  %2d  %5.1f  %5d  %5.0f   %-8s  %6.1f  %9.3g  %9.3g  %4.0f  %8.3g soh=%.2f+%d hits/s=%.1f stEnd=%.1f", r.qT, r.bT, huntN, map, r.t, r.loot,
			math.min(1, r.q) * 100, bs, st, gain, d.money, s.maxStamina, s.damage, r.soh, r.soha, r.hits / r.t, r.stEnd))
		bossSum[map] = (bossSum[map] or 0) + r.bT
		if r.killed then
			table.insert(perMap, string.format("map %d boss after %d hunts on it, total %d hunts, %.1f min, boss fight %.0f s", map, hm, huntN, total / 60, bossSum[map]))
			break
		end
		if hm >= MAXHUNTS then
			table.insert(perMap, string.format("map %d NOT beaten in %d hunts (total %.1f min)", map, hm, total / 60))
			break
		end
	end
	if not d.bosses[map] then break end
end
for _, l in perMap do print(l) end
