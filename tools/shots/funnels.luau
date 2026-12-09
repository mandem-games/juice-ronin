-- Analytics funnels (2026-12-09): the steps a first session sends through ctx.track, once each.
--   python -I -X utf8 tools/shot.py tools/shots/funnels.luau
ctx.fakeDaily.canClaim = false
local Funnels = require(Folder.Funnels)
local d = ctx.data
local fails = 0
local function check(cond, msg)
	print((cond and "OK   " or "FAIL ") .. msg)
	if not cond then fails += 1 end
end
local log = {}
ctx.track = function(...) table.insert(log, { ... }) end
local function obSteps()
	local t = {}
	for _, e in log do if e[1] == "ob" then table.insert(t, e[2]) end end
	return t
end
local function fnSteps(name)
	local t = {}
	for _, e in log do if e[1] == "fn" and e[2] == name then table.insert(t, e[3]) end end
	return t
end
local function has(list, v) return table.find(list, v) ~= nil end

-- a brand-new player
d.tut = 99
d.runs = 0
d.ctlAsked = {}
Funnels.ob(ctx, "loaded") -- Game.client sends it after the save loads
device("pc")
ctx.go("Menu")
frames(40)
check(current.settings.open and current.settings.first, "the control picker opens")
current.settings:activate("pc:cursor")
frames(30)
current:activate("play")
frames(5)
check(has(obSteps(), 1) and has(obSteps(), 2) and has(obSteps(), 3), "loaded, controls, play")

-- first hunt
ctx.go("Hunt", { map = 1 })
frames(60)
check(has(obSteps(), 4), "first hunt started")
check(fnSteps("Hunt")[1] == 1, "hunt funnel: started")
local e = nil
for _, x in current.ents do
	if not x.dead and x.kind ~= "item" then e = x break end
end
if not e then
	frames(120)
	for _, x in current.ents do
		if not x.dead and x.kind ~= "item" then e = x break end
	end
end
check(e ~= nil, "a fruit to slice")
if e then current:kill(e) end
check(has(obSteps(), 5), "first fruit sliced")
current:pickCard(Config.Cards[1])
current:spawnBoss()
current:killBoss(current.boss)
local h = fnSteps("Hunt")
check(h[2] == 2 and h[3] == 3 and h[4] == 4, "hunt funnel: card, boss appeared, boss beaten: " .. table.concat(h, ","))
check(not has(obSteps(), 10), "first boss beaten waits for steps 6-9 (ordered)")
current:commit()
check(has(obSteps(), 6), "first hunt finished")

-- stand: a customer pays, a tree upgrade
ctx.go("Shop", { fromHunt = true, loot = { apple = 30 } })
d.stock = { apple = 200 }
frames(600)
check(has(obSteps(), 7), "first juice sold")
current:treeBuy(Config.TreeIndex.juicer, 1)
check(has(obSteps(), 8), "first upgrade bought")

-- second hunt, then three more finished hunts -> five
ctx.go("Hunt", { map = 1 })
frames(2)
check(has(obSteps(), 9), "second hunt started")
check(has(obSteps(), 10), "first boss beaten sent right after step 9")
current:commit()
for _ = 1, 3 do
	ctx.go("Hunt", { map = 1 })
	frames(2)
	current:commit()
end
check(d.runs == 5 and has(obSteps(), 11), "five hunts played (runs " .. d.runs .. ")")

-- nothing is sent twice
local n = #obSteps()
ctx.go("Hunt", { map = 1 })
frames(2)
if current.ents[1] then current:kill(current.ents[1]) end
current:commit()
Funnels.ob(ctx, "loaded")
check(#obSteps() == n, "onboarding steps are sent once (" .. n .. ")")
local seen = {}
local dup = false
for _, s in obSteps() do
	if seen[s] then dup = true end
	seen[s] = true
end
check(not dup, "no duplicate onboarding step")

-- store funnel: open + buy press
ctx.go("Shop", {})
frames(5)
local st = current.store
check(st ~= nil, "the stand has a store overlay")
if st then
	st:openTab("boosts")
	frames(2)
	st:openTab("passes") -- switching tabs while open is not a new session
	check(#fnSteps("Store") == 1 and fnSteps("Store")[1] == 1, "store funnel: opened once")
end

-- legacy saves count as done and send nothing
local before = #log
local old = Config.newData()
old.runs = 12
Funnels.markLegacy(old)
local c2 = { data = old, track = ctx.track }
Funnels.ob(c2, "hunt1")
Funnels.ob(c2, "rebirth1")
check(#log == before, "legacy save: nothing sent")

-- the saved markers are string keys (survive DataStore / remote encoding)
local allStr = true
for k in d.ob do if type(k) ~= "string" then allStr = false end end
check(allStr, "data.ob uses string keys")

local mono = true
for i, v in obSteps() do if i > 1 and v <= obSteps()[i - 1] then mono = false end end
check(mono, "onboarding steps go out in increasing order")
-- repair: a save from the unordered version with a hole below its highest step
local r = { ob = { loaded = true, play = true, hunt1 = true } }
Funnels.repair(r)
check(r.ob.controls == true, "repair fills a hole below the highest sent step")
print("onboarding sent:", table.concat(obSteps(), ","))
print(fails == 0 and "FUNNELS OK" or ("FUNNELS FAIL " .. fails))
