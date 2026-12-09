-- Hunt Robux items headless test: python -I -X utf8 tools/shot.py tools/shots/hunt_premium.luau
math.randomseed(5)
local TREE = { root = 1, dmg = 3, star = 1, shuriken = 1, bomb = 1, cherry = 2, grapes = 1, magnet = 1, clone = 1, seeds = 4, items = 4, reroll = 2 }
ctx.data.tree = table.clone(TREE)
local realBuy = ctx.buy

local function reset()
	ctx.premium = Premium.newState()
	ctx.buy = realBuy
	ctx.data.cosmetics = {}
	ctx.data.autoHunt = false
	ctx.data.bosses = {}
	ctx.data.runs = 5 -- the ONE MORE TRY offer needs 3+ finished hunts (2026-12-09)
	ctx.data.tut = nil
	ctx.data.settings = { pc = "cursor", touch = "cursor", pad = "move" }
	device("pc")
	move(240, 135)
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
		if sc.state ~= "play" and sc.state ~= "over" then return end
		if i % 10 == 1 or not tgt or tgt.dead then tgt = nearestTo(sc, input.x, input.y) end
		if tgt then move(tgt.x, tgt.y) end
		if keepAlive then sc.stamina = sc.s.maxStamina end
		frames(1)
	end
end

local function untilState(sc, st, n)
	for _ = 1, n or 400 do
		if sc.state == st then return true end
		frames(1)
	end
	return sc.state == st
end

local function clickRect(x, y, w, h)
	click(x + w / 2, y + h / 2)
	frames(1)
end

------------------------------------------------------------------ ONE MORE TRY
reset()
ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
frames(50)
track(60, true)
-- boss alive at ~23% for the hook line
sc:spawnBoss()
sc.boss.hp = sc.boss.maxHp * 0.23
frames(5)
sc.stamina = 0.01
print("offer: reached", untilState(sc, "offer"))
frames(30)
shot("prem_offer_none")
-- WAITING: the prompt is open, no token yet
ctx.buy = function(k) return "prompt" end
local bx, by, bw, bh, nx, ny, nw, nh = sc:offerRects()
clickRect(bx, by, bw, bh)
frames(200) -- countdown must not run while waiting
print("offer waiting: state", sc.state, "t", string.format("%.2f", sc.offer.t), "waiting", sc:waiting("continue"))
shot("prem_offer_waiting")
-- the purchase arrives
ctx.premium.tokens.continue = 1
ctx.premium.version += 1
frames(2)
print("after continue: state", sc.state, "stamina", sc.stamina, "continues", sc.continues, "tokens", ctx.premium.tokens.continue)
frames(20)
shot("prem_after_continue")
-- with an owned token: USE (2)
ctx.buy = realBuy
ctx.premium.tokens.continue = 2
sc.stamina = 0.01
untilState(sc, "offer")
frames(30)
shot("prem_offer_token")
clickRect(bx, by, bw, bh)
frames(2)
print("used token: state", sc.state, "continues", sc.continues, "tokens left", ctx.premium.tokens.continue)
-- third continue by token, then a 4th run-out goes straight to results
sc.stamina = 0.01
untilState(sc, "offer")
frames(30)
clickRect(bx, by, bw, bh)
frames(2)
print("third: continues", sc.continues, "state", sc.state)
sc.stamina = 0.01
local sawOffer = false
for _ = 1, 200 do
	if sc.state == "offer" then sawOffer = true end
	if sc.state == "results" then break end
	frames(1)
end
print("4th run-out: offer shown", sawOffer, "state", sc.state)

-- SOON (product id not live) and NO THANKS
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
ctx.buy = function(k) return "soon" end
sc.stamina = 0.01
untilState(sc, "offer")
frames(30)
clickRect(bx, by, bw, bh)
frames(10)
shot("prem_offer_soon")
untilState(sc, "results", 200)
print("soon -> state", sc.state)
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
sc.stamina = 0.01
untilState(sc, "offer")
frames(30)
clickRect(nx, ny, nw, nh)
frames(2)
print("no thanks -> state", sc.state)
-- countdown runs out by itself
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
sc.stamina = 0.01
untilState(sc, "offer")
frames(200)
shot("prem_offer_countdown")
frames(200)
print("countdown -> state", sc.state)

------------------------------------------------------------------ pre-run token strip
reset()
ctx.premium.tokens.armor = 1
ctx.premium.tokens.cards3 = 2
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(10)
shot("prem_strip_drop")
frames(30)
shot("prem_strip")
local list = sc:stripButtons()
local b1, b2 = list[1], list[2]
clickRect(b1.x, b1.y, b1.w, b1.h)
frames(4)
clickRect(b2.x, b2.y, b2.w, b2.h)
frames(12)
print("strip: armor timer", string.format("%.1f", sc.timers.armor), "tokens", ctx.premium.tokens.armor, ctx.premium.tokens.cards3)
local cs = {}
for k, v in sc.run.cards do table.insert(cs, k .. "=" .. v) end
print("strip: pack cards", sc.packShow and #sc.packShow.cards, table.concat(cs, " "), "big", sc.timers.big, "rage", sc.timers.rage)
shot("prem_strip_used")
frames(200)
print("strip gone:", sc.strip == nil)

------------------------------------------------------------------ paid reroll
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
sc.rerollsUsed = 99
sc:openDraft()
frames(20)
shot("prem_reroll_price")
ctx.buy = function(k) return "prompt" end
local rx, ry, rw, rh = sc:rerollRect()
local before = sc.draft.cards[1].id .. sc.draft.cards[2].id .. sc.draft.cards[3].id
clickRect(rx, ry, rw, rh)
frames(5)
shot("prem_reroll_waiting")
ctx.premium.tokens.reroll = 1
ctx.premium.version += 1
frames(3)
local after = sc.draft.cards[1].id .. sc.draft.cards[2].id .. sc.draft.cards[3].id
print("reroll bought: changed", before ~= after, "tokens", ctx.premium.tokens.reroll, "waiting", sc.wait ~= nil)
ctx.buy = realBuy
ctx.premium.tokens.reroll = 2
frames(20)
shot("prem_reroll_use")
before = after
clickRect(rx, ry, rw, rh)
frames(3)
after = sc.draft.cards[1].id .. sc.draft.cards[2].id .. sc.draft.cards[3].id
print("reroll used: changed", before ~= after, "tokens", ctx.premium.tokens.reroll)

------------------------------------------------------------------ summon boss
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(60)
track(30, true)
shot("prem_summon_btn")
local sx, sy, sw, sh = sc:summonRect()
print("summon rect", sx, sy, sw, sh, "can", sc:canSummon())
clickRect(sx, sy, sw, sh)
frames(3)
print("summon: bossSpawned", sc.bossSpawned, "delay", string.format("%.2f", sc.bossDelay))
track(80, true)
print("summon: boss out", sc.boss ~= nil, "button", sc:canSummon())
shot("prem_summoned")
-- a purchase that lands after the moment passed keeps its token
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(60)
ctx.buy = function(k) return "prompt" end
sx, sy, sw, sh = sc:summonRect()
clickRect(sx, sy, sw, sh)
print("late token: waiting", sc:waiting("summon"))
sc:openResults()
frames(2)
ctx.premium.tokens.summon = 1
ctx.premium.version += 1
frames(2)
print("late token: kept", ctx.premium.tokens.summon, "wait cleared", sc.wait == nil)
reset()
ctx.premium.tokens.summon = 3
ctx.data.bosses = { [1] = true } -- a beaten map: summon still gives a boss fight (once per run)
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(60)
shot("prem_summon_use")
-- phone safe area + touch
ctx.safe.x, ctx.safe.y = 100, 48
device("touch")
frames(5)
shot("prem_summon_phone")
ctx.safe.x, ctx.safe.y = 0, 0
device("pc")

------------------------------------------------------------------ starting star
reset()
realBuy("star")
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(45)
print("starting star: state", sc.state, "powerStar", sc.s.powerStar, "startDraft", sc.s.startDraft)
frames(20)
shot("prem_start_draft")
click(sc:cardRect(1) + 60, 120)
frames(30)
print("after start pick: state", sc.state)

------------------------------------------------------------------ AUTO HUNT
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
shot("prem_auto_locked")
local ax, ay, aw, ah = sc:autoRect()
clickRect(ax, ay, aw, ah)
frames(3)
print("auto bought: owned", sc.s.autoHunt, "toggle", ctx.data.autoHunt, "on", sc:autoOn())
-- the samurai hunts by himself; the mouse stays put
move(240, 135)
local sw0, h0 = sc.swings, sc.hits
for i = 1, 360 do
	sc.stamina = sc.s.maxStamina
	frames(1)
	if i == 60 then shot("prem_auto_1") end
	if i == 200 then shot("prem_auto_2") end
end
local loot = 0
for _, n in sc.loot do loot += n end
print("auto: swings", sc.swings - sw0, "hits", sc.hits - h0, "loot", loot, "pos", math.floor(sc.p.x), math.floor(sc.p.y))
-- items get picked up, the boss gets attacked
sc:spawnItem("windbomb", 100, 200)
sc:spawnItem("magnet", 380, 70)
local ni = sc.nItems
for _ = 1, 240 do sc.stamina = sc.s.maxStamina; frames(1) end
print("auto items: before", ni, "after", sc.nItems)
sc:spawnBoss()
local bhp = sc.boss.hp
for i = 1, 240 do
	sc.stamina = sc.s.maxStamina
	frames(1)
	if i == 120 then shot("prem_auto_boss") end
	if not sc.boss then break end
end
print("auto boss: hp", math.floor(bhp), "->", sc.boss and math.floor(sc.boss.hp) or "dead")
-- a power star: auto picks a card after a few seconds
sc:openDraft()
frames(30)
shot("prem_auto_draft")
for _ = 1, 300 do
	if sc.state ~= "draft" then break end
	frames(1)
end
print("auto draft -> state", sc.state)
-- WASD while AUTO: ignored + hint
stick(1, 0)
frames(10)
stick(0, 0)
shot("prem_auto_warn")
-- touch move scheme: a finger on the field does not make a joystick while AUTO is on
ctx.data.settings.touch = "move"
device("touch")
touchDown(300, 150)
frames(5)
print("auto touch: joystick", sc.joy ~= nil)
touchUp()
frames(1)
shot("prem_auto_touch")
device("pc")
-- toggle off
ax, ay, aw, ah = sc:autoRect()
clickRect(ax, ay, aw, ah)
frames(20)
print("auto off: toggle", ctx.data.autoHunt, "on", sc:autoOn())
shot("prem_auto_off")

------------------------------------------------------------------ boosts: coins / seeds / lucky
reset()
realBuy("boost_coins")
realBuy("boost_seeds")
realBuy("boost_lucky")
ctx.premium.boosts.boost_lucky = os.time() + 45 -- under a minute: red timer
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(60)
print("boosts: coinMult", sc.s.coinMult, "seedMult", sc.s.seedMult)
shot("prem_boosts")
local money0 = ctx.data.money
sc:spawnBoss()
sc.boss.hp = 0.1
local bx2, by2 = sc.boss.x, sc.boss.y
sc:hit(sc.boss, 1, bx2, by2)
print("boss reward x2:", ctx.data.money - money0, "base", sc.mapDef.reward)
local fl0 = #sc.seedFly
local g = sc:spawnFruit(Config.Fruits[1], 200, 150)
g.golden = true
g.hp = 0.1
sc:hit(g, 1, 200, 150)
print("golden seed x2: seeds flying", #sc.seedFly - fl0)

------------------------------------------------------------------ cosmetics in a fight
local looks = {
	{ "ninja", "fire", "neon" },
	{ "knight", "ice", "gold" },
	{ "cat", "rainbow", "confetti" },
	{ "gold", "fire", "gold" },
}
for _, lk in looks do
	reset()
	realBuy("skin_samurai_" .. lk[1])
	realBuy("skin_sword_" .. lk[2])
	realBuy("skin_juice_" .. lk[3])
	ctx.data.cosmetics = { samurai = lk[1], sword = lk[2], juice = lk[3] }
	ctx.go("Hunt", { map = 1 })
	sc = ctx._scene
	frames(50)
	track(100, true)
	-- make sure a slash and a twin are on screen
	for _ = 1, 3 do
		local t = nearestTo(sc, sc.p.x, sc.p.y)
		if t then move(t.x, t.y) end
		sc.atkT = 0
		sc.swings = 3
		frames(2)
	end
	print("skin", lk[1], lk[2], lk[3], "->", sc.skinS, sc.skinW, sc.skinJ, "clones", #sc.clones)
	shot("prem_skin_" .. lk[1])
end

------------------------------------------------------------------ passes only (no tree nodes)
reset()
ctx.data.tree = { root = 1 }
realBuy("twin")
realBuy("dragon")
realBuy("reroll")
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
print("passes: clones", sc.s.clones, "dragon", sc.s.dragon, "rerolls", sc.s.rerolls, "items", table.concat(sc.itemList, ","))
frames(50)
local twins, scrolls = 0, 0
for i = 1, 2400 do
	sc.stamina = sc.s.maxStamina
	if i % 10 == 1 then
		local t = nearestTo(sc, sc.p.x, sc.p.y)
		if t then move(t.x, t.y) end
	end
	-- slice scrolls when they show up
	for _, e in sc.ents do
		if not e.dead and e.item == "scroll" then move(e.x, e.y); scrolls += 1; break end
	end
	twins = math.max(twins, #sc.clones)
	frames(1)
	if #sc.dragons > 0 and not sc._shotDragon then sc._shotDragon = true; frames(20); shot("prem_pass_dragon") end
end
print("passes: twins seen", twins, "scroll frames", scrolls, "dragon shot", sc._shotDragon == true)
sc:openDraft()
frames(20)
print("passes: rerolls left", sc:rerollsLeft())
shot("prem_pass_reroll")
ctx.data.tree = table.clone(TREE)

------------------------------------------------------------------ mid-run purchase takes effect at once
reset()
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(50)
local c0 = sc.s.coinMult
realBuy("x2coins")
frames(1)
print("mid-run x2coins: coinMult", c0, "->", sc.s.coinMult)

-- perf with everything on
reset()
realBuy("autohunt")
ctx.data.autoHunt = true
realBuy("skin_juice_confetti")
ctx.data.cosmetics = { juice = "confetti" }
ctx.go("Hunt", { map = 1 })
sc = ctx._scene
frames(60)
local t0 = os.clock()
for _ = 1, 300 do sc.stamina = sc.s.maxStamina; frames(1) end
print(string.format("perf auto+confetti: %.2f ms/frame", (os.clock() - t0) / 300 * 1000))
