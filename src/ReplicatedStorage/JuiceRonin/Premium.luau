--!strict
-- Robux catalog: developer products, game passes, subscription, cosmetics. Shared by server and client.
-- id = 0 / "" means "not created on Creator Hub yet": in Studio ctx.buy grants it for free (test), in a live
-- game the button says SOON. Fill the ids from Creator Hub (Monetization > Passes / Developer Products / Subscriptions).
--
-- Product kinds:
--   token  - consumable the client uses (premium.tokens[key] += amount); scenes call ctx.useToken(key)
--   seeds  - golden seeds added to the save (pending grant, applied by Game.client, then acknowledged)
--   coins  - coins = Config.coinPack(data) * amount (pending grant, like seeds)
--   boost  - premium.boosts[key] = server os.time() when it ends; buying again adds `minutes`
--   skin   - permanent cosmetic, premium.owned[key] = true; equipped id lives in data.cosmetics[slot]
local Premium = {}

Premium.Products = {
	-- hunt
	continue = { id = 3741347587, robux = 19, kind = "token", amount = 1, name = "ONE MORE TRY", desc = "+5 stamina, keep hunting.", icon = "shop_continue" },
	armor = { id = 3741347594, robux = 10, kind = "token", amount = 1, name = "START ARMOR", desc = "Stamina stops draining for 6 sec at the start.", icon = "shop_armor" },
	cards3 = { id = 3741347604, robux = 25, kind = "token", amount = 1, name = "BOOST PACK", desc = "Start a run with 3 boost cards.", icon = "shop_cards" },
	reroll = { id = 3741347610, robux = 5, kind = "token", amount = 1, name = "REROLL", desc = "New boost cards to pick from.", icon = "shop_reroll" },
	summon = { id = 3741347616, robux = 25, kind = "token", amount = 1, name = "SUMMON BOSS", desc = "The big fruit comes right now.", icon = "shop_boss" },
	-- shop
	seeds10 = { id = 3741347623, robux = 25, kind = "seeds", amount = 10, name = "SEED BAG", desc = "10 golden seeds.", icon = "shop_seeds1" },
	seeds50 = { id = 3741347630, robux = 99, kind = "seeds", amount = 50, name = "SEED SACK", desc = "50 golden seeds.", icon = "shop_seeds2" },
	seeds200 = { id = 3741347638, robux = 349, kind = "seeds", amount = 200, name = "SEED CHEST", desc = "200 golden seeds.", icon = "shop_seeds3" },
	coins = { id = 3741347647, robux = 35, kind = "coins", amount = 1, name = "COIN PACK", desc = "About 10 minutes of income.", icon = "shop_coins" },
	crate = { id = 3741347656, robux = 15, kind = "token", amount = 1, name = "JUICE CRATE", desc = "+40 bottles of your best fruit.", icon = "shop_crate" },
	squeeze = { id = 3741347663, robux = 10, kind = "token", amount = 1, name = "SQUEEZE ALL", desc = "Juice the whole stock at once.", icon = "shop_squeeze" },
	peg_dup = { id = 3741347673, robux = 35, kind = "token", amount = 1, name = "TWIN LANTERN", desc = "Customers under it bring a friend: +1 bottle.", icon = "dup" },
	peg_ref = { id = 3741347679, robux = 49, kind = "token", amount = 1, name = "GOURMET LANTERN", desc = "Customers buy the next fruit.", icon = "ref" },
	peg_bomb = { id = 3741347688, robux = 75, kind = "token", amount = 1, name = "FIREWORK LANTERN", desc = "Bursts: nearby lanterns pay.", icon = "bomb" },
	-- 15-minute boosts
	boost_coins = { id = 3741347697, robux = 35, kind = "boost", minutes = 15, name = "x2 COINS 15M", desc = "Double coins for 15 minutes.", icon = "shop_bcoins" },
	boost_seeds = { id = 3741347704, robux = 35, kind = "boost", minutes = 15, name = "x2 SEEDS 15M", desc = "Double golden seeds for 15 minutes.", icon = "shop_bseeds" },
	boost_lucky = { id = 3741347711, robux = 49, kind = "boost", minutes = 15, name = "RUSH HOUR", desc = "Rich customers come more often for 15 min.", icon = "shop_blucky" },
}

Premium.Passes = {
	x2coins = { id = 2113180400, robux = 249, name = "x2 COINS", desc = "Double coins forever.", icon = "pass_x2" },
	autohunt = { id = 2113426369, robux = 299, name = "AUTO HUNT", desc = "The samurai hunts by himself. Toggle in the hunt.", icon = "pass_auto" },
	nightshift = { id = 2115084351, robux = 179, name = "NIGHT SHIFT+", desc = "The stand works while you're away, x2 income.", icon = "pass_night" },
	spout = { id = 2113784398, robux = 129, name = "EXTRA SPOUT", desc = "+1 bottle spout from day one.", icon = "pass_spout" },
	twin = { id = 2114380379, robux = 199, name = "SHADOW TWIN", desc = "A shadow twin slices with you from the start.", icon = "pass_twin" },
	dragon = { id = 2114802370, robux = 299, name = "PAPER DRAGON", desc = "Dragon scrolls appear from the start.", icon = "pass_dragon" },
	reroll_pass = { id = 2113514395, robux = 99, name = "+1 REROLL", desc = "+1 card reroll every run.", icon = "pass_reroll" },
	star = { id = 2113596370, robux = 149, name = "STARTING STAR", desc = "Every run starts with a boost card pick.", icon = "pass_star" },
	luckybin = { id = 2113478390, robux = 149, name = "GOLDEN DAIMYO", desc = "A golden lord visits often and pays at least x5.", icon = "pass_lucky" },
	vendor = { id = 2114718378, robux = 99, name = "SEED VENDOR", desc = "Seed vending machine from the start.", icon = "pass_vendor" },
	fast = { id = 2113650400, robux = 99, name = "FAST JUICER", desc = "The juicer works twice as fast.", icon = "pass_fast" },
	vip = { id = 2113252383, robux = 449, name = "VIP", desc = "x1.5 coins and seeds, x2 daily reward, gold name.", icon = "pass_vip" },
}

-- monthly experience subscription (Creator Hub > Monetization > Subscriptions), id looks like "EXP-123...".
-- Subscriptions are priced in real money (platform price tiers), not Robux: show `price` text, no robux icon.
Premium.Subscription = { id = "", price = "$2.99/MO", name = "JUICE CLUB", desc = "Daily +5 seeds, x1.5 coins, a missed day keeps your streak, colored name.", icon = "pass_club" }

-- cosmetics: one developer product each (kind = "skin"); slot -> list. "default" is free and always owned.
Premium.Cosmetics = {
	samurai = { "default", "ninja", "knight", "cat", "gold", "triple" },
	sword = { "default", "fire", "ice", "rainbow" },
	juice = { "default", "neon", "gold", "confetti" },
	bottle = { "default", "glass", "gold", "glow" },
	board = { "default", "dark", "bamboo", "marble" }, -- juice stand street theme (slot id kept for saves)
	wall = { "default", "dark", "bamboo", "marble" },
	frame = { "default", "gold", "fire", "ice" }, -- leaderboard row frame
}
Premium.CosmeticNames = {
	samurai = { ninja = "NINJA", knight = "KNIGHT", cat = "CAT SAMURAI", gold = "GOLDEN RONIN", triple = "THREE BLADES" },
	sword = { fire = "FIRE SLASH", ice = "ICE SLASH", rainbow = "RAINBOW SLASH" },
	juice = { neon = "NEON JUICE", gold = "GOLD JUICE", confetti = "CONFETTI" },
	bottle = { glass = "CLEAR GLASS", gold = "GOLD BOTTLES", glow = "GLOW BOTTLES" },
	board = { dark = "NIGHT STREET", bamboo = "BAMBOO STREET", marble = "STONE STREET" }, -- juice stand street themes
	wall = { dark = "DARK WALL", bamboo = "BAMBOO WALL", marble = "MARBLE WALL" },
	frame = { gold = "GOLD FRAME", fire = "FIRE FRAME", ice = "ICE FRAME" },
}
local SKIN_PRICE = { samurai = 149, sword = 99, juice = 79, bottle = 79, board = 99, wall = 99, frame = 49 }
-- skin product ids from Creator Hub, written by tools/apply_ids.py from IDS.txt
Premium.SkinIds = {
	["skin_board_bamboo"] = 3741347851,
	["skin_board_dark"] = 3741347841,
	["skin_board_marble"] = 3741347854,
	["skin_bottle_glass"] = 3741347820,
	["skin_bottle_glow"] = 3741347834,
	["skin_bottle_gold"] = 3741347827,
	["skin_frame_fire"] = 3741347895,
	["skin_frame_gold"] = 3741347887,
	["skin_frame_ice"] = 3741347904,
	["skin_juice_confetti"] = 3741347813,
	["skin_juice_gold"] = 3741347807,
	["skin_juice_neon"] = 3741347796,
	["skin_samurai_cat"] = 3741347738,
	["skin_samurai_gold"] = 3741347745,
	["skin_samurai_knight"] = 3741347730,
	["skin_samurai_ninja"] = 3741347721,
	["skin_samurai_triple"] = 3741347753,
	["skin_sword_fire"] = 3741347761,
	["skin_sword_ice"] = 3741347773,
	["skin_sword_rainbow"] = 3741347784,
	["skin_wall_bamboo"] = 3741347873,
	["skin_wall_dark"] = 3741347865,
	["skin_wall_marble"] = 3741347879,
}
-- skin products: key "skin_<slot>_<id>"
for slot, list in Premium.Cosmetics do
	for _, id in list do
		if id ~= "default" then
			Premium.Products["skin_" .. slot .. "_" .. id] = {
				id = Premium.SkinIds["skin_" .. slot .. "_" .. id] or 0, robux = SKIN_PRICE[slot], kind = "skin", slot = slot, skin = id,
				name = Premium.CosmeticNames[slot][id], desc = "Cosmetic, yours forever.", icon = "skin_" .. slot .. "_" .. id,
			}
		end
	end
end

-- keys are unique across Products and Passes (the reroll pass is "reroll_pass", the token is "reroll")
-- find a catalog entry: "pass", key | "product", key | "sub"
function Premium.find(key: string): (string?, any)
	if Premium.Passes[key] then return "pass", Premium.Passes[key] end
	if Premium.Products[key] then return "product", Premium.Products[key] end
	if key == "club" then return "sub", Premium.Subscription end
	return nil, nil
end

function Premium.productKey(id: number): string?
	if id == 0 then return nil end
	for k, p in Premium.Products do
		if p.id == id then return k end
	end
	return nil
end

function Premium.passKey(id: number): string?
	if id == 0 then return nil end
	for k, p in Premium.Passes do
		if p.id == id then return k end
	end
	return nil
end

function Premium.newState()
	return { passes = {}, boosts = {}, tokens = {}, owned = {}, club = false, now = os.time(), version = 0 }
end

-- stat effects of passes, boosts and the subscription (called from Config.stats after the skill tree)
function Premium.apply(s, premium, now: number?)
	s.coinMult, s.seedMult, s.idleMult, s.machineMult, s.dailyMult = 1, 1, 1, 1, 1
	s.luckyBin5, s.startDraft, s.autoHunt, s.luckyBottles, s.vip, s.club = false, false, false, false, false, false
	if not premium then return end
	local p = premium.passes or {}
	if p.x2coins then s.coinMult *= 2 end
	if p.autohunt then s.autoHunt = true end
	if p.nightshift then s.idle = math.max(s.idle or 0, 1); s.idleMult = 2 end
	if p.spout then s.spouts = (s.spouts or 1) + 1 end
	if p.twin then s.clone = math.max(s.clone or 0, 1) end
	if p.dragon then s.dragon = math.max(s.dragon or 0, 1) end
	if p.reroll_pass then s.rerolls = (s.rerolls or 0) + 1 end
	if p.star then s.powerStar = math.max(s.powerStar or 0, 1); s.startDraft = true end
	if p.luckybin then s.luckyBin5 = true end
	if p.vendor then s.vendor = math.max(s.vendor or 0, 1) end
	if p.fast then s.machineMult = 2 end
	if p.vip then s.coinMult *= 1.5; s.seedMult *= 1.5; s.dailyMult = 2; s.vip = true end
	if premium.club then s.coinMult *= 1.5; s.club = true end
	local t = now or premium.now or os.time()
	local b = premium.boosts or {}
	if (b.boost_coins or 0) > t then s.coinMult *= 2 end
	if (b.boost_seeds or 0) > t then s.seedMult *= 2 end
	if (b.boost_lucky or 0) > t then s.luckyBottles = true end
end

return Premium
