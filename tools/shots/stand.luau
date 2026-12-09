-- Juice stand (replaces the pachinko board, CONTRACT.md "Juice stand"): economy parity, specials, exit payout, shots.
--   python -I -X utf8 tools/shot.py tools/shots/stand.luau
-- Prints OK/FAIL lines and "STAND OK" at the end; any FAIL raises an error so the run fails.
local Street = require(Folder.Street)
local Tutorial = require(Folder.Tutorial)
local d = ctx.data
local pr = ctx.premium
ctx.fakeDaily.canClaim = false
local fails = 0
local function check(ok, msg)
	print((ok and "OK   " or "FAIL ") .. msg)
	if not ok then fails += 1 end
end
local function step(n) -- update only (fast); shots use frames()
	for _ = 1, n do
		ctx.time += 1 / 60
		current:update(1 / 60, input)
	end
end
local function inPlay(): number
	return #current.ready + #current.bottles + #current.flying
end
local function fresh()
	d.money, d.earned, d.seeds = 0, 0, 0
	d.stock = {}
	d.tree = { root = 1 }
	d.lastSeen = 0
	d.bins, d.recycleBin = nil, nil
	d.cosmetics = {}
	for i = 1, 138 do d.pegs[i] = { tier = 1 } end
	pr.passes, pr.boosts = {}, {}
	pr.version += 1
end
-- n bottles already thrown (in the air, homing to the customers' hands), like Shop:release() makes them
local function throwN(n: number, fi: number)
	local hx, hy = Street.HAND[1], Street.HAND[2]
	for k = 1, n do
		local cu = current.custs[(k - 1) % Street.NSPOT + 1]
		cu.pend += 1
		table.insert(current.bottles, {
			f = fi, n = 1, value = current:bottleValue(fi, 1), cnt = 1, cu = cu,
			x0 = hx, y0 = hy, x = hx, y = hy, t = -(k % 40) * 0.025, dur = 1.1 + (k % 9) * 0.12,
			arc = 26 + (k % 13) * 3, rot = k * 0.7, spin = 8 + (k % 5),
		})
	end
end

------------------------------------------------------------------ (a) economy parity
-- all 138 lanterns tier 1, default customer multipliers, coinMult 1, no specials: coins per bottle should match the
-- old board: v x 1.48 (average bin multiplier with KIND_W) + 8.2 paid peg hits x PegTiers[1].coins
math.randomseed(20261208)
fresh()
ctx.go("Shop", {})
check(current:coinMult() == 1 and (current.stats.moneyBonus or 0) == 0, "parity setup: coinMult 1, no money bonus")
local v = current:bottleValue(1, 1)
local expected = v * 1.48 + 8.2 * Config.PegTiers[1].coins
local N = 400
local function runParity(trickle: boolean): (number, number)
	local m0 = d.money
	local added, guard = 0, 0
	if not trickle then
		current:dropTestBottles(N, 1)
		added = N
	end
	while (added < N or inPlay() > 0) and guard < 60 * 900 do
		if added < N and #current.ready < 12 then
			local k = math.min(N - added, 12 - #current.ready)
			current:dropTestBottles(k, 1)
			added += k
		end
		step(1)
		guard += 1
	end
	return (d.money - m0) / N, guard / 60
end
local perBottle, secs = runParity(true)
local ratio = perBottle / expected
print(string.format("parity: %d bottles of value %g, measured %.2f coins/bottle, expected %.2f, ratio %.3f (%.1f s, %.1f throws/s)",
	N, v, perBottle, expected, ratio, secs, N / secs))
check(0.85 < ratio and ratio < 1.15, string.format("economy parity ratio %.3f in 0.85..1.15", ratio))
check(inPlay() == 0, "every bottle was caught")
-- the same 400 bottles dropped at once (the counter merges them into heavy throws): informative only
local perB2, secs2 = runParity(false)
print(string.format("parity (400 at once, merged): ratio %.3f (%.1f s)", perB2 / expected, secs2))

------------------------------------------------------------------ (b) machine-fed economy: collector and twins
-- bottles come from the machine (stock), so the counter queue fills up and merges like in real play
local origStats = ctx.stats
local function runMachine(fruits: number, rate: number?, setup): number
	fresh()
	if setup then setup() end
	if rate then
		ctx.stats = function(...)
			local st = origStats(...)
			st.machineRate = rate
			return st
		end
	end
	d.stock = { apple = fruits }
	ctx.go("Shop", {})
	local m0 = d.money
	local guard = 0
	while (current.stockTotal > 0 or inPlay() > 0 or #current.rockets > 0) and guard < 60 * 1500 do
		step(1)
		guard += 1
	end
	ctx.stats = origStats
	check(current.stockTotal == 0 and inPlay() == 0, string.format("machine run drained (%d fruits, %.0f s)", fruits, guard / 60))
	return (d.money - m0) / fruits
end
-- Bottle Collector level 1 must not lower income (tips are paid on the collector's catches too)
math.randomseed(31)
local noCol = runMachine(2000, nil, nil)
math.randomseed(31)
local col1 = runMachine(2000, nil, function()
	d.tree = { root = 1, lucky = 1, recycle = 1 }
	d.recycleBin = 4
end)
print(string.format("collector: money per fruit %.2f without, %.2f with level 1 (%+.1f%%)", noCol, col1, (col1 / noCol - 1) * 100))
check(col1 >= noCol * 0.985, "Bottle Collector level 1 does not lower money per fruit")
-- twin lanterns (one per band) copy one machine bottle per trigger, not a whole merged throw: the bonus stays capped
-- (1 copy per lantern per second) and shrinks as the machine gets faster
local function twinsSetup()
	for s = 1, Street.NSPOT do d.pegs[Street.band(s)[8]] = { tier = 1, kind = "dup" } end
end
for _, rate in { 10, 50 } do
	math.randomseed(41)
	local base = runMachine(rate * 120, rate, nil)
	math.randomseed(41)
	local tw = runMachine(rate * 120, rate, twinsSetup)
	local bonus = tw / base - 1
	print(string.format("twins at machine rate %d/s: money per fruit %.2f -> %.2f (%+.1f%%)", rate, base, tw, bonus * 100))
	if rate == 50 then
		check(bonus > 0 and bonus < 0.2, string.format("twin bonus at 50/s stays near the old board (%+.1f%%, was +54%%)", bonus * 100))
	else
		check(bonus > 0 and bonus < 0.4, string.format("twin bonus at 10/s is capped (%+.1f%%, was +46%%)", bonus * 100))
	end
end

------------------------------------------------------------------ specials: twin / gourmet / firework / collector / daimyo / rush hour
math.randomseed(7)
fresh()
d.unlocked = 2
d.tree = { root = 1, lucky = 1, recycle = 4 }
for s = 1, Street.NSPOT do
	local band = Street.band(s)
	d.pegs[band[1]] = { tier = 2, kind = "ref" }
	d.pegs[band[8]] = { tier = 2, kind = "dup" }
	d.pegs[band[15]] = { tier = 3, kind = "bomb" }
end
d.recycleBin = 2
pr.passes.luckybin = true
pr.boosts.boost_lucky = os.time() + 600
pr.version += 1
ctx.go("Shop", {})
check(current.stats.luckyBin5 and current.stats.luckyBottles and (current.stats.recycle or 0) > 0,
	"specials setup: GOLDEN DAIMYO, RUSH HOUR, collector chance " .. tostring(current.stats.recycle))
current:rankKinds()
local luckyK = current:luckyBin()
check(current.kindLook[luckyK] == "daimyo", "middle kind looks like the daimyo (" .. tostring(current.kindLook[luckyK]) .. ")")
check(current.kindLook[2] == "collector", "recycleBin kind looks like the collector (" .. tostring(current.kindLook[2]) .. ")")
local ev = { gourmet = 0, collector = 0, collectorBack = 0, collectorPaid = 0, twin = 0, firework = 0, daimyo = 0, daimyoLow = 0 }
local inLand, landKind = false, nil
local origLand, origHop, origAdd, origBurst = current.land, current.hop, current.addBottle, current.burstLantern
current.hop = function(self, ...)
	if inLand and landKind == 2 then ev.collectorBack += 1 end
	return origHop(self, ...)
end
current.addBottle = function(self, ...)
	if inLand and landKind ~= 2 then ev.twin += 1 end
	return origAdd(self, ...)
end
current.burstLantern = function(self, ...)
	ev.firework += 1
	return origBurst(self, ...)
end
current.land = function(self, b, k)
	local f0, m0, v0 = b.f, d.money, b.value
	inLand, landKind = true, k
	local r = origLand(self, b, k)
	inLand = false
	if b.f ~= f0 then ev.gourmet += 1 end
	if k == 2 then
		ev.collector += 1
		local info = self:bandOf(b.cu and b.cu.s or 4)
		local tips = 8.2 / info.n * info.tips * self:coinMult() * (b.cnt or 1)
		if math.abs((d.money - m0) - tips) > 1e-6 then ev.collectorPaid += 1 end
	elseif k == luckyK then
		ev.daimyo += 1
		if d.money - m0 < b.value * 5 - 1e-6 then ev.daimyoLow += 1 end
	end
	return r
end
current.forceKind = 2 -- the next walk-in is a collector, so the collector shows up early
local added = 0
local specT, specShot = 0, false
for f = 1, 60 * 40 do
	if added < 300 and #current.ready < 10 then
		current:dropTestBottles(2, 1)
		added += 2
	end
	ctx.time += 1 / 60
	current:update(1 / 60, input)
	if not specShot and #current.rockets > 0 and f > 300 then
		current:draw(canvas)
		shot("stand_specials")
		specShot = true
	end
end
if not specShot then
	current:draw(canvas)
	shot("stand_specials")
end
print(string.format("specials: gourmet %d, twin %d, firework %d, collector %d (back %d, paid other than tips %d), daimyo %d (under x5: %d)",
	ev.gourmet, ev.twin, ev.firework, ev.collector, ev.collectorBack, ev.collectorPaid, ev.daimyo, ev.daimyoLow))
check(ev.gourmet > 0, "gourmet lantern fired")
check(ev.twin > 0, "twin lantern fired (+FRIEND)")
check(ev.firework > 0, "firework lantern burst")
check(ev.collector > 0 and ev.collectorBack > 0, "collector caught bottles and sent some back to the counter")
check(ev.collectorPaid == 0, "collector pays the lantern tips only, no base pay")
check(ev.daimyo > 0 and ev.daimyoLow == 0, "daimyo came and paid at least x5")
current.land, current.hop, current.addBottle, current.burstLantern = origLand, origHop, origAdd, origBurst
-- the collector never takes the daimyo's kind: tree picks skip the middle kind, an old save is moved once
local midK = current:luckyBin()
check(not table.find(current:collectorChoices(), midK), "collector choices skip the middle (daimyo) kind")
d.recycleBin = midK
current.statsT = 1 -- next update refreshes stats and separates the two kinds
step(1)
check(d.recycleBin ~= midK and current.kindLook[d.recycleBin] == "collector" and current.kindLook[midK] == "daimyo",
	string.format("save with recycleBin = middle kind moved to kind %s (collector) with LUCKY BIN on", tostring(d.recycleBin)))
d.recycleBin = 2
-- RUSH HOUR: richer kinds spawn more often (mean rank of 20000 picks, boost on vs off)
local function meanRank(rush: boolean): number
	current.stats.luckyBottles = rush
	local sum = 0
	for _ = 1, 20000 do sum += current.kindRank[current:pickKind()] or 0 end
	return sum / 20000
end
local rOff, rOn = meanRank(false), meanRank(true)
print(string.format("rush hour: mean customer rank %.3f -> %.3f", rOff, rOn))
check(rOn > rOff + 0.03, "RUSH HOUR brings richer customers")
current.stats.luckyBottles = true

------------------------------------------------------------------ exit() pays what is still on the counter / in the air
fresh()
ctx.go("Shop", {})
step(5)
throwN(30, 1)
current:dropTestBottles(20, 2)
current:hop(3, 2, current:bottleValue(3, 2), 2, 380, 60)
step(3) -- some of it moves, nothing lands yet (thrown bottles fly >= 1.1 s)
local owed = 0
for _, b in current.bottles do owed += b.value end
for _, b in current.flying do owed += b.value end
for _, b in current.ready do owed += b.value end
owed *= current:coinMult()
-- a firework rocket still in the air: its burst (every lantern within 20 px pays its tier coins) is paid on exit too
local rocketI = 2 * 23 + 12
table.insert(current.rockets, { x0 = 180, y0 = 200, x1 = 180, y1 = 90, t = 0.1, dur = 0.4, i = rocketI })
local rx, ry = Street.lanternPos(rocketI)
local burst = 0
for j = 1, 138 do
	local jx, jy = Street.lanternPos(j)
	if (jx - rx) ^ 2 + (jy - ry) ^ 2 <= 400 then burst += Config.PegTiers[d.pegs[j].tier or 0].coins * current:coinMult() end
end
local m0 = d.money
current:exit()
print(string.format("exit: owed %.1f (+ rocket burst %.1f), paid %.1f", owed, burst, d.money - m0))
check(owed > 0 and burst > 0 and math.abs((d.money - m0) - owed - burst) < 1e-6,
	"exit() pays bottles still flying / waiting and rockets still in the air")
check(inPlay() == 0, "exit() clears the stand")

------------------------------------------------------------------ shots
-- stand_day: a mid-game stand on PC, juicing from stock
math.randomseed(11)
fresh()
d.money = 48200
d.seeds = 4
d.unlocked = 3
d.tree = { root = 1, juicer = 3, spout = 1, silver = 3, gold = 2, vendor = 1, lucky = 1 }
for i = 1, 138 do d.pegs[i] = { tier = (i * 5) % 4 == 0 and 2 or ((i * 3) % 5 == 0 and 0 or 1) } end
d.pegs[31] = { tier = 1, kind = "dup" }
d.pegs[78] = { tier = 1, kind = "ref" }
d.pegs[104] = { tier = 1, kind = "bomb" }
d.stock = { apple = 260, cherry = 120, grapes = 60 }
device("pc")
ctx.safe.x, ctx.safe.y = 0, 0
ctx.go("Shop", { fromHunt = true, loot = { apple = 20 } })
move(300, 150)
frames(360)
shot("stand_day")

-- stand_busy: 300 bottles in the air (perf as on the old board with ~300 bottles)
throwN(300, 2)
frames(30)
shot("stand_busy")
local tu, td, nsum = 0, 0, 0
for _ = 1, 300 do
	local n = #current.bottles
	if n < 300 then throwN(300 - n, 1 + n % 3) end
	nsum += #current.bottles
	ctx.time += 1 / 60
	local a = os.clock()
	current:update(1 / 60, input)
	local b = os.clock()
	current:draw(canvas)
	tu += b - a
	td += os.clock() - b
end
print(string.format("perf busy: update %.3f ms + draw %.3f ms = %.3f ms/frame, avg bottles in the air %d",
	tu * 1000 / 300, td * 1000 / 300, (tu + td) * 1000 / 300, nsum // 300))

-- stand_themes: the three street cosmetics (the stress bottles are dropped first)
current.bottles = {}
frames(60)
for _, th in { "dark", "bamboo", "marble" } do
	pr.owned["skin_board_" .. th] = true
	d.cosmetics = { board = th }
	pr.version += 1
	frames(90)
	check(current.boardTheme == th, "street theme " .. th .. " applied")
	shot("stand_themes_" .. th)
end
d.cosmetics = {}
pr.version += 1

-- stand_phone: touch device with the Roblox top bar safe area (as shop_phone.luau)
device("touch")
ctx.safe.x, ctx.safe.y = 100, 48
d.stock = { apple = 200, cherry = 80 }
current:countStock()
pr.boosts.boost_lucky = os.time() + 600
pr.version += 1
frames(240)
shot("stand_phone")
pr.boosts = {}
pr.version += 1
device("pc")
ctx.safe.x, ctx.safe.y = 0, 0

-- stand_tut: the tutorial JUICE step right after the first hunt
fresh()
d.tut = Tutorial.JUICE or 2
d.runs = 1
for i = 1, 138 do d.pegs[i] = { tier = 0 } end
ctx.go("Shop", { fromHunt = true, loot = { apple = 40, cherry = 10 } })
move(240, 140)
local guard = 0
while #current.bottles == 0 and guard < 1200 do frames(5) guard += 5 end
frames(20)
check(d.tut == (Tutorial.JUICE or 2), "tutorial still on the JUICE step (" .. tostring(d.tut) .. ")")
shot("stand_tut")
d.tut = 99

if fails > 0 then error(fails .. " stand check(s) failed") end
print("STAND OK")
