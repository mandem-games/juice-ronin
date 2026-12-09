-- First 10 minutes fixes (2026-12-09, from the game evaluation; user picked "First 10 minutes"):
-- no Robux offer in the tutorial / first hunts / without a reason, quota + boss HP kept between hunts, gentle first
-- boss, +10 stamina for the first 3 hunts, one-hit apples, cherries on map 1 from the start, free star in hunt 2,
-- tutorial results = TO THE STAND only, no "x0" seed noise.
--   python -I -X utf8 tools/shot.py tools/shots/first10.luau
ctx.fakeDaily.canClaim = false
local d = ctx.data
local fails = 0
local function check(cond, msg)
	print((cond and "OK   " or "FAIL ") .. msg)
	if not cond then fails += 1 end
end
ctx.goWipe = function() end -- stay in the scene under test
local Tutorial = require(Folder.Tutorial)
device("pc")

-- 1. first hunt (tutorial): stamina 22, apples die in one hit, cherries in the pool, no offer at the end
d.tut = 1
d.runs = 0
ctx.go("Hunt", { map = 1 })
local h = current
check(h.s.maxStamina == Config.Base.maxStamina + 10 + (Config.EARLY_STAMINA[1] or 0), "first hunt: max stamina +10 (" .. h.s.maxStamina .. ")")
check(Config.FruitIndex.apple.hp == 1, "apples have 1 HP")
local w = Config.fruitWeights(1, d, h.s)
check((w.cherry or 0) > 0 and (w.cherry or 0) < Config.Maps[1].pool.cherry, "cherries on map 1 before Cherry Grove, at reduced weight")
check(w.grapes == nil, "grapes stay behind their node")
frames(90)
shot("first10_hunt1")
h.progress = 120 -- openResults commits the hunt
h.stamina = 0
frames(120)
check(h.state == "results", "tutorial hunt: no ONE MORE TRY, straight to results (state " .. h.state .. ")")
local x1, x2 = h:resultButtons()
check(x1 == nil, "tutorial results: HUNT AGAIN hidden")
shot("first10_results_tut")
check(tonumber(d.quota["1"]) == 120, "quota saved after the hunt: " .. tostring(d.quota["1"]))

-- 2. second hunt: quota carries over, free power star appears
Tutorial.finish(d)
ctx.go("Hunt", { map = 1 })
h = current
check(h.progress == 120, "second hunt starts with the saved quota (" .. h.progress .. ")")
check(h.freeStar == true, "second hunt without Power Star: a free star is scheduled")
frames(60 * 8)
local star = false
for _, e in h.ents do if e.item == "powerstar" and not e.dead then star = true end end
check(star or h.state == "draft", "the free power star is on the field")
shot("first10_free_star")
-- a run that ends with nothing to offer goes straight to results even later on
d.runs = 5
h.state = "play"
h.stamina = 0
frames(120)
check(h.state == "results", "no reason (quota < 50%, no boss): no offer")

-- 3. boss: full quota carries over, the boss comes back 2.5 s after landing with its leftover HP
d.quota["1"] = Config.Maps[1].quota
d.bossLeft["1"] = 0.4
ctx.go("Hunt", { map = 1 })
h = current
check(h.bossSpawned and h.bossBack, "full quota: the boss is due this hunt")
local s0 = nil
for _ = 1, 600 do
	frames(1)
	if h.boss then break end
end
check(h.boss ~= nil, "the boss came back")
if h.boss then
	check(math.abs(h.boss.hp / h.boss.maxHp - 0.4) < 0.02, string.format("boss HP kept: %.0f%%", h.boss.hp / h.boss.maxHp * 100))
	check(h.firstBoss, "first boss ever")
	-- gentle first boss: drain x1, not x1.5
	local st = h.stamina
	h.timers.armor = 0
	frames(60)
	local used = st - h.stamina
	check(used < 1.2, string.format("first boss: drain not sped up (%.2f stamina in 1 s)", used))
	shot("first10_boss_back")
	-- it gets away: an offer has a reason now (runs >= 3)
	h.stamina = 0
	frames(120)
	check(h.state == "offer", "boss on the field + 4th hunt: the offer opens (" .. h.state .. ")")
	check(string.find(h:offerHook() or "", "HP LEFT", 1, true) ~= nil, "offer copy: " .. tostring(h:offerHook()))
	shot("first10_offer")
	h:openResults()
	local frac = h.boss.hp / h.boss.maxHp
	h:commit()
	check(math.abs((d.bossLeft["1"] or 0) - frac) < 1e-6, "boss HP saved when it gets away")
end

-- 4. beating it clears the carry-over
ctx.go("Hunt", { map = 1 })
h = current
for _ = 1, 600 do
	frames(1)
	if h.boss then break end
end
if h.boss then h:killBoss(h.boss) end
h:commit()
check(d.quota["1"] == nil and d.bossLeft["1"] == nil, "boss beaten: quota and boss HP cleared")
ctx.go("Hunt", { map = 1 })
check(current.s.maxStamina == Config.Base.maxStamina + (Config.EARLY_STAMINA[1] or 0) or (d.runs or 0) < 3, "newbie bonus ends after 3 hunts")

-- 5. rebirth clears the carry-over too
d.quota["5"], d.bossLeft["5"] = 300, 0.5
d.unlocked, d.bestMap = 22, 22
for m = 1, 22 do d.bosses[m] = true end
d.rebirths = 0
if Config.canRebirth(d) then Config.doRebirth(d) end
check(next(d.quota) == nil and next(d.bossLeft) == nil, "rebirth clears quota and boss HP")

print(fails == 0 and "FIRST10 OK" or ("FIRST10 FAIL " .. fails))
