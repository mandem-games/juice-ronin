-- Robux STORE overlay + shop effects (lucky bin / bottles, tokens, cosmetics), leaderboard badges, daily VIP
ctx.data.ctlAsked = { pc = true, touch = true, pad = true } -- skip the first-launch control picker (pad.luau tests it)
ctx.fakeDaily.canClaim = false
local d = ctx.data
local pr = ctx.premium
d.money = 4321
d.earned = 50000
d.stock = { apple = 120, cherry = 60, grapes = 20 }
d.tree = { root = 1, juicer = 3, spout = 1, silver = 2, lucky = 1 }
d.seeds = 1
d.lastSeen = 0
for i = 1, 138 do d.pegs[i] = { tier = 0 } end
for _, i in { 5, 9, 20, 33, 40, 51, 66, 70, 88, 101 } do d.pegs[i] = { tier = 1 } end
local function key(k)
	input.keys[k] = true
	frames(1)
end
local function tap(x, y)
	click(x, y)
	frames(3)
end
local S -- current store
local function btn(k)
	S = current.store
	S:layout()
	local top = S:contentTop()
	for _, t in S.tiles do
		if t.key == k then
			local y = top + t.y - math.floor(S.scroll)
			if t.club then return 22 + t.x + t.w - 70, y + math.floor(t.h / 2) end
			return 22 + t.x + math.floor(t.w / 2), y + t.h - 14
		end
	end
	error("no tile " .. k)
end
local function scrollTo(k)
	S = current.store
	S:layout()
	for _, t in S.tiles do
		if t.key == k then S.scroll = math.clamp(t.y - 4, 0, S.maxScroll) end
	end
	frames(1)
end
local function buy(k)
	S = current.store
	S:layout()
	local top = S:contentTop()
	for _, t in S.tiles do
		if t.key == k then
			local y = top + t.y - S.scroll
			if y < top or y + t.h > S:contentTop() + (248 + 18 - 7 - top) then S.scroll = math.clamp(t.y - 4, 0, S.maxScroll) end
		end
	end
	frames(1)
	local x, y = btn(k)
	tap(x, y)
end

-- 1. shop PC with the STORE button
ctx.go("Shop", {})
move(300, 150)
frames(90)
shot("store_shop_pc")
move(311, 19)
frames(2)
shot("store_shop_hover")

-- 2. open the store (boosts)
tap(311, 19)
frames(15)
print("store open:", current.store.open, "tab", current.store.tab)
move(470, 190)
frames(2)
shot("store_boosts")
-- buy a 15-min x2 coins boost -> active + toast
buy("boost_coins")
frames(10)
local bx, by = btn("boost_coins")
move(bx, by)
frames(2)
shot("store_boost_active")
print("coinMult after boost:", current.stats.coinMult, "left", ctx.boostLeft("boost_coins"))
-- "soon" for the seed chest
local realBuy = ctx.buy
ctx.buy = function(k) if k == "seeds200" then return "soon" end return realBuy(k) end
buy("seeds200")
frames(20)
buy("seeds50")
frames(5)
print("seeds after SEED SACK:", d.seeds)
move(470, 190)
frames(5)
shot("store_boosts_soon_toast")
-- scroll with the wheel
move(240, 200)
input.wheel = -3
frames(1)
frames(5)
shot("store_boosts_scrolled")
print("scroll", current.store.scroll, "/", current.store.maxScroll)

-- 3. passes: buy VIP + LUCKY BIN, one is SOON
ctx.buy = function(k) if k == "twin" then return "soon" end return realBuy(k) end
tap(166, 59)
frames(5)
buy("vip")
frames(5)
buy("luckybin")
frames(5)
scrollTo("twin")
buy("twin")
current.store.scroll = 0
frames(2)
move(470, 190)
frames(5)
shot("store_passes")
scrollTo("dragon")
shot("store_passes_scrolled")
buy("club")
frames(5)
current.store.scroll = 0
frames(3)
shot("store_passes_club")
ctx.buy = realBuy
print("vip", ctx.has("vip"), "luckybin", ctx.has("luckybin"), "club", ctx.has("club"), "coinMult", current.stats.coinMult)

-- 4. skins: own a few, equip
pr.owned["skin_bottle_glow"] = true
pr.owned["skin_wall_dark"] = true
pr.owned["skin_board_marble"] = true
pr.owned["skin_samurai_ninja"] = true
pr.version += 1
tap(262, 59)
frames(5)
for _, slot in { "samurai", "sword", "juice", "bottle", "board", "wall", "frame" } do
	local st = current.store:statics_()
	for _, s in st do
		if s.id == "slot:" .. slot then tap(s.x + 5, s.y + 5) end
	end
	frames(4)
	if slot == "bottle" then buy("skin_bottle_glow") end -- EQUIP
	if slot == "wall" then buy("skin_wall_dark") end
	if slot == "board" then buy("skin_board_marble") end
	if slot == "frame" then buy("skin_frame_gold") end -- buy -> owned -> auto-equipped
	frames(4)
	move(470, 190)
	frames(2)
	shot("store_skins_" .. slot)
end
print("cosmetics:", d.cosmetics.bottle, d.cosmetics.wall, d.cosmetics.board, d.cosmetics.frame)

-- 5. close (ButtonB) -> shop with skins, VIP, lucky bin; lucky bottles boost
key(Enum.KeyCode.ButtonB)
print("store open after ButtonB:", current.store.open)
pr.boosts.boost_lucky = os.time() + 600
pr.boosts.boost_seeds = os.time() + 45
pr.version += 1
frames(20)
current:dropTestBottles(160)
frames(80)
shot("store_shop_lucky")

-- RUSH HOUR (boost_lucky): which customer kinds catch the bottles? (1000 bottles with and without the boost)
local function dist(lucky)
	pr.boosts.boost_lucky = lucky and os.time() + 600 or nil
	pr.version += 1
	frames(1)
	current.bottles = {}
	local nb = current.nbins
	local cnt = table.create(nb, 0)
	local orig = current.land
	current.land = function(self, b, k) cnt[k] += 1 return orig(self, b, k) end
	for _ = 1, 10 do
		current:dropTestBottles(100)
		frames(240)
	end
	current.land = orig
	return table.concat(cnt, " ")
end
d.stock = {}
current.stockTotal = 0
print("kinds normal:   ", dist(false))
print("kinds rush hour:", dist(true))
pr.boosts.boost_lucky = os.time() + 600
pr.version += 1

-- 6. tokens: squeeze all (big stock), crate, pegs
d.stock = { apple = 900, cherry = 400, grapes = 200, lemon = 60 }
current:countStock()
current.batchTotal = current.stockTotal
current.processed = 0
tap(311, 19)
frames(5)
tap(70, 59)
frames(3)
scrollTo("squeeze")
buy("squeeze") -- no token yet: buy -> arrives -> used -> store closes
frames(3)
print("store open after squeeze:", current.store.open, "squeezing", current.squeezing)
frames(30)
shot("store_squeeze")
frames(60)
print("after 1.5 s: stock", current.stockTotal, "bottles", #current.bottles + #current.flying)
shot("store_squeeze_cap")
frames(200)
print("squeeze done:", current.squeezing, "stock", current.stockTotal)

-- crate: own a token -> USE (1)
pr.tokens.crate = 1
pr.version += 1
tap(311, 19)
frames(5)
scrollTo("crate")
move(btn("crate"))
frames(2)
shot("store_use_crate")
buy("crate")
frames(14)
shot("store_crate")
frames(60)

for _, k in { "peg_dup", "peg_ref", "peg_bomb" } do
	tap(311, 19)
	frames(5)
	scrollTo(k)
	buy(k)
	frames(30)
	shot("store_" .. k)
	frames(30)
end
local kinds = {}
for i = 1, 138 do if d.pegs[i].kind then table.insert(kinds, i .. "=" .. d.pegs[i].kind) end end
print("special pegs:", table.concat(kinds, " "))

-- 7. phone safe area: shop + store
ctx.safe.x, ctx.safe.y = 100, 48
device("touch")
frames(20)
shot("store_shop_phone")
tap(311, 19)
frames(15)
shot("store_phone_boosts")
tap(262, 59)
frames(5)
shot("store_phone_skins")
-- drag to scroll (finger)
tap(166, 59)
frames(3)
touchDown(200, 220)
frames(1)
for i = 1, 10 do
	touchMove(200, 220 - i * 10)
	frames(1)
end
touchUp()
frames(2)
print("drag scroll:", current.store.scroll, "store open", current.store.open)
shot("store_phone_passes_drag")
key(Enum.KeyCode.Escape)
ctx.safe.x, ctx.safe.y = 0, 0
device("pc")

-- 8. vendor GET SEEDS, tree GET COINS
d.seeds = 1
pr.passes.vendor = true
pr.version += 1
frames(3)
tap(25, 220)
frames(10)
move(240, 240)
frames(2)
shot("store_vendor_getseeds")
tap(240, 240)
frames(10)
print("GET SEEDS -> store open:", current.store.open, "focus", current.store.focus)
shot("store_from_vendor")
key(Enum.KeyCode.Escape)
current.bottles, current.flying = {}, {}
d.stock = {}
current.stockTotal = 0
frames(2)
d.money = 3
current.shownMoney = 3
tap(47, current.L.upgY + 12)
frames(10)
local tree = current.tree
local Tm = tree
for _, n in Config.Tree do
	if tree.visible[n.id] and (d.tree[n.id] or 0) < n.max then
		local x, y = tree:screenPos(n)
		if x > 100 and x < 350 and y > 40 and y < 230 then
			tap(x, y) -- try to buy -> not enough coins
			break
		end
	end
end
frames(3)
move(306, 251)
frames(2)
shot("store_tree_getcoins")
tap(306, 251)
frames(10)
print("GET COINS -> store open:", current.store.open, "focus", current.store.focus)
shot("store_from_tree")
key(Enum.KeyCode.Escape)
tap(47, current.L.shopY + 12)
frames(3)
d.money = 4321

-- 9. leaderboard with VIP / club / frames
ctx.fakeBoard = { top = {
	{ rank = 1, name = "SliceMaster", value = 98765432, vip = true, frame = "gold" },
	{ rank = 2, name = "PeachLord", value = 1234567, club = true, frame = "fire" },
	{ rank = 3, name = "dilyaTron", value = 345678, vip = true, club = true, frame = "ice" },
	{ rank = 4, name = "melonfan_2011", value = 45000 },
	{ rank = 5, name = "Ronin", value = 9100, club = true },
	{ rank = 6, name = "kiwi_kid", value = 8000, frame = "gold" },
	{ rank = 7, name = "VeryLongVipNameOfDoom", value = 7500, vip = true },
	{ rank = 8, name = "Mango", value = 6000 },
}, me = { name = "dilyaTron", value = 345678, vip = true, club = true, frame = "ice" } }
tap(418, 17)
frames(20)
move(470, 120)
frames(2)
shot("store_leaderboard")
key(Enum.KeyCode.Escape)

-- 10. daily with VIP x2 (+5 CLUB), then without VIP: GET VIP link
local realRequest = ctx.request
ctx.request = function(name, arg, cb)
	if name == "Daily" then
		local res = table.clone(ctx.fakeDaily)
		if arg == "claim" and res.canClaim then
			local coins, seeds = Config.dailyReward(d, res.next)
			res.claimed = { day = res.next, coins = coins * (res.mult or 1), seeds = seeds * (res.mult or 1) + (res.clubSeeds or 0) }
			res.daily = { day = 1, streak = res.next }
			res.streak, res.canClaim = res.next, false
			ctx.fakeDaily = { canClaim = false, streak = res.next, next = res.next, nextIn = 80000, mult = res.mult, clubSeeds = res.clubSeeds }
		end
		cb(res)
		return
	end
	realRequest(name, arg, cb)
end
ctx.fakeDaily = { canClaim = true, streak = 2, next = 3, nextIn = 5000, mult = 2, clubSeeds = 5 }
require({ __mod = "Daily" }).refresh(ctx)
tap(380, 17)
frames(20)
shot("store_daily_vip")
frames(80)
shot("store_daily_vip_club")
local m0, s0 = d.money, d.seeds
tap(240, 188)
frames(30)
print("claim with VIP: money +", d.money - m0, "seeds +", d.seeds - s0)
key(Enum.KeyCode.Escape)
pr.passes.vip = nil
pr.club = false
pr.version += 1
ctx.fakeDaily = { canClaim = true, streak = 3, next = 4, nextIn = 5000, mult = 1, clubSeeds = 0 }
require({ __mod = "Daily" }).refresh(ctx)
tap(380, 17)
frames(20)
move(116, 192)
frames(2)
shot("store_daily_getvip")
tap(116, 192)
frames(10)
print("GET VIP -> store open:", current.store.open, "tab", current.store.tab, "focus", current.store.focus)
shot("store_from_daily")
key(Enum.KeyCode.Escape)
ctx.request = realRequest

-- 11. gamepad (no cursor since 2026-12-08, PadNav): RB opens the store, D-pad down past the last row scrolls
device("pad")
key(Enum.KeyCode.ButtonR1)
frames(5)
for _ = 1, 8 do
	input.held[Enum.KeyCode.DPadDown] = true
	frames(1)
	input.held[Enum.KeyCode.DPadDown] = nil
	frames(12)
end
print("pad scroll:", current.store.open, current.store.scroll, "focus", tostring(current.nav.focus))
shot("store_pad_scroll")
key(Enum.KeyCode.ButtonB)
device("pc")

-- 12. menu with the STORE button, tokens show AT STAND there
pr.tokens.squeeze = 2
ctx.go("Menu")
move(368, 17)
frames(40)
shot("store_menu")
tap(368, 17)
frames(10)
scrollTo("squeeze")
move(470, 190)
frames(2)
shot("store_menu_open")
ctx.lastGrant = { key = "x2coins", t = os.clock() }
frames(5)
key(Enum.KeyCode.Escape)
frames(3)
shot("store_menu_toast")
