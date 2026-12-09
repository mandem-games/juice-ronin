-- Sound events (2026-12-08, own 8-bit sheet): logs every ctx.sfx / ctx.music / ctx.setVolumes call during a scripted
-- hunt (kills, crits, items, cards, boss in/out, low stamina, run over, results) and shop actions, then checks that
-- the expected names fired and that nothing spams. "played" applies the min gaps of Sfx.luau DEF (copied below),
-- like the real Sfx.play does. python -I -X utf8 tools/shot.py tools/shots/sfx_events.luau
math.randomseed(7)
local fails = 0
local function check(ok, msg)
	if not ok then
		fails += 1
		print("FAIL", msg)
	end
end

-- min gap per effect (Sfx.luau DEF third value; default 0.02)
local GAP = { click = 0.03, deny = 0.15, buy = 0.05, upgrade = 0.05, coin = 0.05, coins = 0.2, swing = 0.04, hit = 0.03,
	slice = 0.04, splat = 0.05, crit = 0.05, double = 0.05, giant = 0.1, star = 0.1, item = 0.05, shuriken = 0.08,
	boom = 0.08, zap = 0.08, seed = 0.05, low = 0.8, bosshit = 0.05, peg = 0.035, bin = 0.05, splash = 0.08,
	bottle = 0.06, snap = 0.04 }
local KNOWN = {}
for _, n in { "click", "open", "close", "tab", "deny", "buy", "upgrade", "claim", "coin", "coins", "swing", "hit", "slice",
	"splat", "crit", "double", "giant", "star", "card", "pick", "item", "shuriken", "boom", "magnet", "dragon", "zap", "frost",
	"seed", "low", "over", "warn", "bossin", "bosshit", "bosskill", "unlock", "blade", "unsheath", "peg", "bin", "splash",
	"bottle", "snap", "rebirth" } do KNOWN[n] = true end

local log, last, music, vols = {}, {}, {}, {}
local phase = "?"
ctx.sfx = function(name, vol, pitch)
	check(KNOWN[name] == true, "unknown sfx name " .. tostring(name))
	local t = ctx.time
	local played = not last[name] or t - last[name] >= (GAP[name] or 0.02)
	if played then last[name] = t end
	table.insert(log, { t = t, name = name, played = played, phase = phase, vol = vol, pitch = pitch })
end
ctx.music = function(name)
	table.insert(music, { t = ctx.time, name = name, phase = phase })
end
ctx.setVolumes = function(a, b)
	table.insert(vols, { a, b })
end

local mark = 1
-- names fired since the last report (count played / called), plus the worst played-per-second
local function report(tag)
	local cnt, called, order = {}, {}, {}
	for i = mark, #log do
		local e = log[i]
		if not called[e.name] then
			called[e.name], cnt[e.name] = 0, 0
			table.insert(order, e.name)
		end
		called[e.name] += 1
		if e.played then cnt[e.name] += 1 end
	end
	local parts = {}
	for _, n in order do
		table.insert(parts, n .. " " .. cnt[n] .. (called[n] ~= cnt[n] and ("/" .. called[n]) or ""))
	end
	print(string.format("[%s] %s", tag, table.concat(parts, ", ")))
	local seen = {}
	for i = mark, #log do seen[log[i].name] = true end
	mark = #log + 1
	return seen
end

-- worst rate: most played sounds of one name inside any 1 s window over the whole log
local function worstRates()
	local by = {}
	for _, e in log do
		if e.played then
			by[e.name] = by[e.name] or {}
			table.insert(by[e.name], e.t)
		end
	end
	local out = {}
	for n, ts in by do
		local best, j = 0, 1
		for i = 1, #ts do
			while ts[i] - ts[j] > 1 do j += 1 end
			best = math.max(best, i - j + 1)
		end
		out[n] = best
	end
	return out
end

local function expect(seen, names, tag)
	for _, n in names do check(seen[n], tag .. ": expected '" .. n .. "'") end
end
local function absent(seen, names, tag)
	for _, n in names do check(not seen[n], tag .. ": did not expect '" .. n .. "'") end
end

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
		if sc.state ~= "play" then return end
		if i % 10 == 1 or not tgt or tgt.dead then tgt = nearestTo(sc, input.x, input.y) end
		if tgt then move(tgt.x, tgt.y) end
		if keepAlive then sc.stamina = sc.s.maxStamina end
		frames(1)
	end
end

------------------------------------------------------------------ HUNT
local d = ctx.data
d.tree = { root = 1, dmg = 6, spd = 4, star = 1, shuriken = 1, items = 2, bomb = 1, magnet = 1, clone = 1, double = 2, stam = 3 }
d.unlocked, d.bestMap, d.bosses, d.blades, d.blade, d.cosmetics = 1, 1, {}, {}, nil, {}
device("pc")
move(240, 135)
phase = "land"
ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
frames(45)
local seen = report("landing")
expect(seen, { "unsheath" }, "landing")

-- 1. slashing: hits, kills, crits, double strikes, shadow twins
phase = "slash"
sc.xpNeed = 1e18 -- no power star in the middle of these phases (it opens the card draft); tested on its own below
sc.run.cards.critChance = 0.35
sc.run.cards.doubleStrike = 0.3
sc:recalc()
track(360, true)
seen = report("6 s of slashing")
expect(seen, { "swing", "slice", "crit", "double" }, "slashing")
absent(seen, { "bosshit", "bossin" }, "slashing")
local twins = 0
for i = 1, #log do
	if log[i].phase == "slash" and log[i].name == "swing" and log[i].pitch and log[i].pitch < 1 then twins += 1 end
end
print("shadow twin swings (low pitch):", twins)
check(twins > 0, "shadow twins play a low swing")

-- a fruit that survives the slash -> "hit" (tough fruit: lots of HP)
phase = "hit"
local e = sc:spawnFruit(Config.Fruits[1], 300, 140)
e.hp, e.maxHp = 1e9, 1e9
sc.run.cards.critChance = 0
sc:recalc()
for _ = 1, 40 do
	move(e.x, e.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
e.dead = true
sc.nFruits -= 1
seen = report("slash on a tough fruit")
expect(seen, { "hit" }, "tough fruit")

-- big / giant / golden kills
phase = "kills"
sc.run.cards.giantChance = 1
sc:recalc()
local g = sc:spawnFruit(Config.Fruits[1], 200, 150)
sc.run.cards.giantChance = 0
sc:recalc()
check(g.giant, "giant spawned")
sc:hit(g, 1e12, g.x, g.y)
frames(2)
seen = report("giant kill")
expect(seen, { "giant" }, "giant")
local gold = sc:spawnFruit(Config.Fruits[1], 220, 150)
gold.golden = true
sc:hit(gold, 1e12, gold.x, gold.y)
frames(50)
seen = report("golden kill + seed flies in")
expect(seen, { "slice", "seed" }, "golden")
-- three kills in one frame (bomb-like) -> splat
for k = 1, 3 do
	local f = sc:spawnFruit(Config.Fruits[1], 150 + k * 20, 200)
	sc:hit(f, 1e12, f.x, f.y)
end
frames(1)
seen = report("triple kill in one frame")
expect(seen, { "splat" }, "multi kill")

-- 2. tool items
local function item(name)
	phase = "item_" .. name
	local it = sc:spawnItem(name, 240, 150)
	sc:useItem(it)
	frames(20)
	return report("item " .. name)
end
seen = item("shuriken"); expect(seen, { "item", "shuriken" }, "shuriken")
seen = item("windbomb"); expect(seen, { "item", "boom" }, "windbomb")
seen = item("magnet"); expect(seen, { "item", "magnet" }, "magnet")
seen = item("scroll"); expect(seen, { "item", "dragon" }, "dragon")
seen = item("charm_bolt"); expect(seen, { "item", "zap" }, "lightning")
seen = item("charm_frost"); expect(seen, { "item", "frost" }, "frost")
frames(120) -- the dragon flies out
report("after items")

-- thunder card: zap every few seconds
phase = "thunder"
sc.run.cards.thunder = 1
sc:recalc()
-- stand in a corner (slashing would clear the field and leave the bolts nothing to hit)
move(30, 40)
for _ = 1, 300 do
	sc.stamina = sc.s.maxStamina
	frames(1)
end
sc.run.cards.thunder = 0
sc:recalc()
seen = report("5 s with THUNDER")
expect(seen, { "zap" }, "thunder")

-- 3. power star -> draft -> reroll -> pick
phase = "star"
sc.xpNeed = 10
sc.xp = sc.xpNeed
sc:addXp(1)
frames(2)
seen = report("power star spawns")
expect(seen, { "star" }, "star")
local star
for _, en in sc.ents do if not en.dead and en.item == "powerstar" then star = en end end
sc:useItem(star)
frames(2)
seen = report("star taken")
expect(seen, { "card" }, "draft")
absent(seen, { "star" }, "draft")
sc:doReroll()
frames(20)
seen = report("reroll")
expect(seen, { "tab" }, "reroll")
input.keys[Enum.KeyCode.One] = true
frames(2)
seen = report("card picked")
expect(seen, { "pick" }, "pick")
check(sc.state == "play", "back to play after the pick")

-- 4. premium: AUTO not owned -> purchase prompt (buy), summon token use
phase = "premium"
sc:toggleAuto()
frames(2)
seen = report("AUTO (buy)")
expect(seen, { "buy" }, "auto buy")
sc:toggleAuto()
frames(2)
seen = report("AUTO toggle")
expect(seen, { "click" }, "auto toggle")
d.autoHunt = false

-- 5. quota -> warn -> boss lands (bossin + music boss) -> boss hits -> boss killed (bosskill + music hunt) -> unlock
phase = "quota"
sc.progress = sc.mapDef.quota - 0.01
local q = sc:spawnFruit(Config.Fruits[1], 240, 160)
sc:hit(q, 1e12, q.x, q.y)
frames(2)
seen = report("quota reached")
expect(seen, { "warn" }, "quota")
phase = "bossin"
frames(110)
seen = report("boss lands")
expect(seen, { "bossin" }, "boss lands")
check(music[#music] and music[#music].name == "boss", "music boss on landing")
phase = "bosshit"
local boss = sc.boss
check(boss ~= nil, "boss out")
for _ = 1, 120 do
	move(boss.x, boss.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
seen = report("2 s on the boss")
expect(seen, { "bosshit" }, "boss hits")
phase = "bosskill"
boss.hp = 1e-9
for _ = 1, 60 do
	if boss.dead then break end
	move(boss.x, boss.y)
	sc.stamina = sc.s.maxStamina
	frames(1)
end
frames(100)
seen = report("boss killed")
expect(seen, { "bosskill", "unlock" }, "boss kill")
check(music[#music] and music[#music].name == "hunt", "music back to hunt")
check(d.unlocked == 2, "map 2 unlocked")

-- 6. low stamina once, then run over, offer, results with coins + blade
phase = "low"
sc.stamina = sc.s.maxStamina * 0.22
local lows = 0
for _ = 1, 2400 do -- maps 1-2 have long hunts since 2026-12-10 (Config.EARLY_STAMINA)
	if sc.state ~= "play" then break end
	frames(1)
end
for _, en in log do if en.phase == "low" and en.name == "low" then lows += 1 end end
seen = report("stamina runs out")
expect(seen, { "low", "over" }, "run end")
check(lows == 1, "low plays once, got " .. lows)
phase = "offer"
-- boss already beaten this hunt: nothing to offer (2026-12-09), straight to results
for _ = 1, 200 do
	if sc.state == "offer" or sc.state == "results" then break end
	frames(1)
end
check(sc.state == "results", "no ONE MORE TRY after the boss fell")
frames(120)
seen = report("run over -> results")
expect(seen, { "coins", "blade" }, "results")
check(sc.state == "results", "results open")

------------------------------------------------------------------ SHOP
phase = "shop"
ctx.fakeDaily.canClaim = false
d.money = 5000
d.seeds = 2
d.stock = { apple = 120, cherry = 60 }
d.tree = { root = 1, juicer = 3, spout = 1, silver = 2, vendor = 1, lucky = 1 }
for i = 1, 138 do d.pegs[i] = { tier = 0 } end
for _, i in { 5, 9, 20, 33, 40, 51, 66, 70, 88, 101 } do d.pegs[i] = { tier = 1 } end
d.pegs[110] = { tier = 1, kind = "bomb" }
d.recycleBin = nil
ctx.go("Shop", { fromHunt = true, loot = { apple = 40 } })
move(300, 150)
frames(600)
seen = report("10 s of juicing + juice stand")
-- bottle = spout, swing = samurai throws, bin = a customer catches (pays), peg = lantern tips
expect(seen, { "snap", "splash", "bottle", "swing", "peg", "bin" }, "juice stand")
local splashes = 0
for _, en in log do if en.phase == "shop" and en.name == "splash" then splashes += 1 end end
print("splashes in 10 s:", splashes)
check(splashes <= 9, "juicer splash is not spammy")
current:dropTestBottles(120)
frames(300)
seen = report("120 test bottles")
expect(seen, { "swing", "bin" }, "throws + catches pay (no coin chime)")
absent(seen, { "coins" }, "throws + catches pay")

phase = "shop_ui"
-- tree: buy one node, then one we can't afford
current:openTree(true)
frames(5)
local T = current.tree
T:tryBuy(Config.TreeIndex.dmg)
d.money = 0
T:tryBuy(Config.TreeIndex.dmg)
frames(2)
current:openTree(false)
frames(2)
seen = report("tree")
expect(seen, { "open", "upgrade", "deny", "close" }, "tree")
-- vending: one affordable card, one not
current.vendOpen = true
d.seeds = 999
current:buyCard(current.cards[1])
d.seeds = 0
current:buyCard(current.cards[1])
current.vendOpen = false
frames(60)
seen = report("vending")
expect(seen, { "buy", "deny" }, "vending")
-- overlays: quests / blades open and close, a blade equip, store tab switch
current.quests:show()
frames(3)
current.quests:close()
current.blades:show()
frames(3)
d.blades = d.blades or {}
local b1 = Config.Blades[1]
d.blades[b1.id] = true
d.blade = Config.Blades[2] and Config.Blades[2].id or nil
current.blades:activate("blade:" .. b1.id)
current.blades:activate("next")
current.blades:close()
current:openStore("boosts")
frames(3)
current.store:activate("tab:passes")
current.store:close()
frames(2)
seen = report("overlays")
expect(seen, { "open", "close", "blade", "tab" }, "overlays")
-- map panel: map 2 is a fresh unlock (unlock), then back to map 1 (click), then map 2 again (click)
d.map, d.unlocked = 1, 2
current.map.open = true
frames(2)
local function pickMap(i)
	-- tiles are numbers in MapPanel:hitTest; find one on screen
	for y = 40, 200, 4 do
		for x = 30, 450, 4 do
			if current.map:hitTest(x, y) == i then
				click(x, y)
				frames(2)
				return
			end
		end
	end
	check(false, "map tile " .. i .. " not found")
end
pickMap(2)
local s1 = report("map 2 (fresh)")
pickMap(1)
pickMap(2)
local s2 = report("map 1, map 2 again")
expect(s1, { "unlock" }, "fresh map")
absent(s2, { "unlock" }, "map again")
current.map:close()
frames(2)
report("map closed")
-- quest claim: a finished quest
local qq
for _, qd in Config.Quests do
	if not qq and Config.questProgress(d, qd) >= qd.goal and not (d.quests and d.quests[qd.id]) then qq = qd end
end
if not qq then
	d.counters = d.counters or {}
	d.counters.kills = 1e9
	for _, qd in Config.Quests do
		if not qq and Config.questProgress(d, qd) >= qd.goal and not (d.quests and d.quests[qd.id]) then qq = qd end
	end
end
current.quests:show()
frames(3)
current.quests:claim(qq.id)
current.quests:close()
frames(2)
seen = report("quest claim")
expect(seen, { "claim" }, "quest")
-- settings: sound off / music off / both back on
current.settings:show()
frames(3)
local nv = #vols
current.settings:activate("audio:sound")
current.settings:activate("audio:music")
check(d.settings.sound == false and d.settings.music == false, "both off saved")
check(vols[nv + 1][1] == 0 and vols[nv + 1][2] == 1, "sound off -> setVolumes(0, 1)")
check(vols[nv + 2][1] == 0 and vols[nv + 2][2] == 0, "music off -> setVolumes(0, 0)")
-- shots: PC with MUSIC OFF (hover on SOUND), phone (ctx.safe) with both on
current.settings:activate("audio:sound")
move(258, 236)
frames(3)
shot("sfx_settings_pc")
current.settings:activate("audio:music")
check(d.settings.sound == true and d.settings.music == true, "both on saved")
ctx.safe.x, ctx.safe.y = 100, 48
device("touch")
frames(3)
shot("sfx_settings_phone")
device("pc")
ctx.safe.x, ctx.safe.y = 0, 0
check(vols[#vols][1] == 1 and vols[#vols][2] == 1, "both on -> setVolumes(1, 1)")
current.settings:close()
frames(2)
report("settings")

------------------------------------------------------------------ summary
print("music:")
for _, m in music do print(string.format("  %6.2f s  %-6s (%s)", m.t, tostring(m.name), m.phase)) end
local rates = worstRates()
local names = {}
for n in rates do table.insert(names, n) end
table.sort(names, function(a, b) return rates[a] > rates[b] end)
local parts = {}
for _, n in names do table.insert(parts, n .. " " .. rates[n]) end
print("worst played per 1 s: " .. table.concat(parts, ", "))
-- spam limits for effects that happen a lot (beyond these it would buzz)
local LIMIT = { swing = 12, hit = 15, slice = 15, splat = 10, crit = 8, double = 8, peg = 30, bin = 20, coin = 20,
	bottle = 17, snap = 25, bosshit = 20, zap = 6, seed = 12, splash = 4, low = 1, over = 1, bossin = 1, bosskill = 1 }
for n, lim in LIMIT do
	if (rates[n] or 0) > lim then check(false, string.format("'%s' %d per second (limit %d)", n, rates[n], lim)) end
end
print(fails == 0 and "SFX EVENTS OK" or ("SFX EVENTS FAILS: " .. fails))
