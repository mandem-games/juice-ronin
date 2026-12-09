-- Juice Ronin: all game data and balance. Own names and numbers (not taken from any other game).
local Config = {}

------------------------------------------------------------------ fruits
-- value = coins per juice bottle (before the customer multiplier); hp = hits at damage 1; size = sprite px
-- juice = bottle juice color (hex); sprite = Art sprite name
Config.Fruits = {
	{ id = "apple", name = "Apple", value = 4, hp = 1, sprite = "apple", juice = 0xE8483A, speed = 1.0 },
	{ id = "cherry", name = "Cherry", value = 10, hp = 3, sprite = "cherry", juice = 0xB0203A, speed = 1.1 },
	{ id = "grapes", name = "Grapes", value = 22, hp = 5, sprite = "grapes", juice = 0x8B4FC8, speed = 0.9 },
	{ id = "lemon", name = "Lemon", value = 55, hp = 8, sprite = "lemon", juice = 0xF2D640, speed = 1.0 },
	{ id = "banana", name = "Banana", value = 120, hp = 12, sprite = "banana", juice = 0xF5E27A, speed = 1.0 },
	{ id = "melon", name = "Melon", value = 300, hp = 30, sprite = "melon", juice = 0xF0607A, speed = 0.6 },
	{ id = "pear", name = "Ice Pear", value = 650, hp = 45, sprite = "pear", juice = 0xBFE8A0, speed = 0.9 },
	{ id = "blueberry", name = "Frostberry", value = 1100, hp = 60, sprite = "blueberry", juice = 0x4D6FE0, speed = 1.3 },
	{ id = "kiwi", name = "Kiwi", value = 2000, hp = 90, sprite = "kiwi", juice = 0x8CC63E, speed = 1.0 },
	{ id = "pepper", name = "Fire Pepper", value = 3800, hp = 140, sprite = "pepper", juice = 0xE8401C, speed = 1.2 },
	{ id = "coconut", name = "Coconut", value = 7000, hp = 260, sprite = "coconut", juice = 0xEFE6D2, speed = 0.7 },
	{ id = "dragon", name = "Dragon Fruit", value = 14000, hp = 400, sprite = "dragonfruit", juice = 0xE8389A, speed = 1.0 },
	{ id = "peach", name = "Shrine Peach", value = 60000, hp = 2000, sprite = "peach", juice = 0xFFA884, speed = 1.0 },
	{ id = "moonfruit", name = "Moon Fruit", value = 150000, hp = 2500, sprite = "moonfruit", juice = 0xC8D4F0, speed = 1.1 },
	{ id = "starfruit", name = "Star Fruit", value = 400000, hp = 6000, sprite = "starfruit", juice = 0xFFE24A, speed = 1.2 },
	{ id = "prism", name = "Prism Fruit", value = 2000000, hp = 20000, sprite = "prismfruit", juice = 0xFF7AF0, speed = 1.3 },
	-- maps 7-8 (added 2026-12-08)
	{ id = "spiritplum", name = "Spirit Plum", value = 4000000, hp = 25000, sprite = "spiritplum", juice = 0x8AF0E0, speed = 1.2 },
	{ id = "lotus", name = "Lotus Fruit", value = 8000000, hp = 60000, sprite = "lotus", juice = 0xF59AC8, speed = 0.9 },
	{ id = "goldapple", name = "Golden Apple", value = 20000000, hp = 90000, sprite = "goldapple", juice = 0xFFC830, speed = 1.1 },
	{ id = "crownmango", name = "Crown Mango", value = 50000000, hp = 250000, sprite = "crownmango", juice = 0xFF9A2A, speed = 1.0 },
	-- maps 9-22 (added 2026-12-08, user: 10-15 more maps): A = map's main fruit, B = its big fruit
	{ id = "pineapple", name = "Pineapple", value = 1.2e8, hp = 6.8e5, sprite = "pineapple", juice = 0xF5D04A, speed = 0.9 },
	{ id = "mango", name = "Jade Mango", value = 3e8, hp = 1.6e6, sprite = "mango", juice = 0xF0A030, speed = 1.1 },
	{ id = "sundate", name = "Sun Date", value = 6e8, hp = 4.9e6, sprite = "sundate", juice = 0xB86A2A, speed = 1.0 },
	{ id = "cactuspear", name = "Cactus Pear", value = 1.5e9, hp = 1.2e7, sprite = "cactuspear", juice = 0xE84A7A, speed = 1.2 },
	{ id = "seagrape", name = "Sea Grape", value = 3e9, hp = 3.9e7, sprite = "seagrape", juice = 0x4AC8B0, speed = 0.8 },
	{ id = "pearlplum", name = "Pearl Plum", value = 7.5e9, hp = 9.5e7, sprite = "pearlplum", juice = 0xE8E0F0, speed = 0.9 },
	{ id = "sporeberry", name = "Spore Berry", value = 1.5e10, hp = 3.5e8, sprite = "sporeberry", juice = 0x9AF04A, speed = 1.1 },
	{ id = "trufflemelon", name = "Truffle Melon", value = 3.8e10, hp = 8.5e8, sprite = "trufflemelon", juice = 0x8A6A4A, speed = 0.6 },
	{ id = "voltlemon", name = "Volt Lemon", value = 7.5e10, hp = 3.4e9, sprite = "voltlemon", juice = 0xF8F060, speed = 1.4 },
	{ id = "stormpear", name = "Storm Pear", value = 1.9e11, hp = 8.3e9, sprite = "stormpear", juice = 0x8AA8F0, speed = 1.1 },
	{ id = "bogberry", name = "Bog Berry", value = 3.8e11, hp = 3.8e10, sprite = "bogberry", juice = 0x5A8A3A, speed = 1.0 },
	{ id = "ghostpumpkin", name = "Ghost Pumpkin", value = 9.4e11, hp = 9.2e10, sprite = "ghostpumpkin", juice = 0xE8F0F0, speed = 0.7 },
	{ id = "geodefig", name = "Geode Fig", value = 1.9e12, hp = 4.1e11, sprite = "geodefig", juice = 0x9A5AC8, speed = 1.0 },
	{ id = "crystalgrape", name = "Crystal Grape", value = 4.7e12, hp = 9.9e11, sprite = "crystalgrape", juice = 0x8AE8F8, speed = 1.2 },
	{ id = "windapple", name = "Wind Apple", value = 9.4e12, hp = 3.9e12, sprite = "windapple", juice = 0xC8F0A0, speed = 1.3 },
	{ id = "cloudpeach", name = "Cloud Peach", value = 2.3e13, hp = 9.3e12, sprite = "cloudpeach", juice = 0xFFD0E0, speed = 1.0 },
	{ id = "gearorange", name = "Gear Orange", value = 4.7e13, hp = 3.4e13, sprite = "gearorange", juice = 0xF08A2A, speed = 1.2 },
	{ id = "brasspear", name = "Brass Pear", value = 1.2e14, hp = 8.3e13, sprite = "brasspear", juice = 0xD8A848, speed = 1.0 },
	{ id = "candyapple", name = "Candy Apple", value = 2.3e14, hp = 2.8e14, sprite = "candyapple", juice = 0xE8303A, speed = 1.1 },
	{ id = "jellymelon", name = "Jelly Melon", value = 5.9e14, hp = 6.8e14, sprite = "jellymelon", juice = 0x6AE8A0, speed = 0.8 },
	{ id = "voidcherry", name = "Void Cherry", value = 1.2e15, hp = 2.4e15, sprite = "voidcherry", juice = 0x8A3AC8, speed = 1.3 },
	{ id = "riftfruit", name = "Rift Fruit", value = 2.9e15, hp = 5.7e15, sprite = "riftfruit", juice = 0xE84AF0, speed = 1.1 },
	{ id = "solarorange", name = "Solar Orange", value = 5.9e15, hp = 2.3e16, sprite = "solarorange", juice = 0xFF9A20, speed = 1.2 },
	{ id = "flarepepper", name = "Flare Pepper", value = 1.5e16, hp = 5.4e16, sprite = "flarepepper", juice = 0xFF5A1A, speed = 1.4 },
	{ id = "halopear", name = "Halo Pear", value = 2.9e16, hp = 2.5e17, sprite = "halopear", juice = 0xFFF0A0, speed = 1.2 },
	{ id = "aurorafruit", name = "Aurora Fruit", value = 7.3e16, hp = 5.9e17, sprite = "aurorafruit", juice = 0x7AF0C8, speed = 1.1 },
	{ id = "cosmicdurian", name = "Cosmic Durian", value = 1.5e17, hp = 3.1e18, sprite = "cosmicdurian", juice = 0x8AF04A, speed = 1.0 },
	{ id = "infinityfruit", name = "Infinity Fruit", value = 3.7e17, hp = 7.4e18, sprite = "infinityfruit", juice = 0xFFE07A, speed = 1.2 },
}
Config.FruitIndex = {}
for i, f in Config.Fruits do
	f.index = i
	Config.FruitIndex[f.id] = f
end

------------------------------------------------------------------ maps
-- pool: fruit id -> base spawn weight (fruits gated by the tree have unlock = node id)
-- quota: fruits value (coins) to slice before the boss appears; boss = fruit id drawn 3x size
-- drain: stamina lost per second; sliceCost: extra stamina per hit; ground: palette for the field
-- optional modifiers (Hunt): attackSpeedMul, fruitSpeedMul (fruit move speed), goldenMul (golden fruit chance)
-- Balance 2026-12-08 (user: late game had far too little damage, bosses took forever): quota ~ 80-140 kills of the
-- map's average fruit, reward ~ 2.5x quota, boss HP ~ 20-30 s of slashing with that map's tree levels.
Config.Maps = {
	{
		id = "meadow", name = "Sunny Meadow", quota = 500, boss = "melon", bossHp = 160,
		drain = 1.0, sliceCost = 0, reward = 2000,
		pool = { apple = 10, cherry = 5, grapes = 3, lemon = 2, banana = 1.2, melon = 0.6 },
		ground = { 0x6FB24A, 0x64A443, 0x7DC052, 0x568F3A }, border = 0x2F6B2C, deco = "flower",
		modifier = "Calm weather",
	},
	{
		id = "frost", name = "Frost Field", quota = 25000, boss = "blueberry", bossHp = 4000,
		drain = 1.5, sliceCost = 0, reward = 60000,
		pool = { banana = 6, melon = 4, pear = 5, blueberry = 3, kiwi = 1.5 },
		ground = { 0xCFE6F2, 0xBCD9EA, 0xE4F2F8, 0xA7C8DE }, border = 0x4F7FA8, deco = "snow",
		modifier = "Cold: stamina drains 1.5/sec",
	},
	{
		id = "lava", name = "Lava Ridge", quota = 400000, boss = "pepper", bossHp = 22000,
		drain = 2.0, sliceCost = 0, reward = 1000000,
		pool = { kiwi = 6, pepper = 5, coconut = 3, dragon = 1.5 },
		ground = { 0x5A3A34, 0x4E302C, 0x6A463C, 0x3E2522 }, border = 0xC2401C, deco = "ember",
		modifier = "Heat: stamina drains 2/sec",
	},
	{
		id = "shrine", name = "Cherry Shrine", quota = 2000000, boss = "peach", bossHp = 350000,
		drain = 1.0, sliceCost = 0.15, reward = 5000000,
		pool = { coconut = 5, dragon = 5, peach = 3 },
		ground = { 0xE9C8C8, 0xDDB6B8, 0xF4D8D6, 0xC89EA4 }, border = 0x8A3A4E, deco = "petal",
		modifier = "Offering: each slice costs 0.15 stamina",
	},
	{
		id = "moon", name = "Moon Crater", quota = 15000000, boss = "moonfruit", bossHp = 2500000,
		drain = 1.2, sliceCost = 0, reward = 40000000, attackSpeedMul = 0.85,
		pool = { peach = 5, moonfruit = 4, starfruit = 1 },
		ground = { 0x8C8C9C, 0x7E7E8E, 0x9C9CAC, 0x6C6C7C }, border = 0x3A3A52, deco = "crater",
		modifier = "Low oxygen: attack speed -15%",
	},
	{
		id = "stars", name = "Star Sea", quota = 70000000, boss = "prism", bossHp = 7000000,
		drain = 1.5, sliceCost = 0.1, reward = 180000000,
		pool = { moonfruit = 5, starfruit = 4, prism = 2 },
		ground = { 0x24204A, 0x1E1A40, 0x2E2858, 0x16132F }, border = 0x8A6AF0, deco = "star",
		modifier = "Chaos: everything at once",
	},
	{
		id = "spirit", name = "Spirit Garden", quota = 400000000, boss = "lotus", bossHp = 50000000,
		drain = 1.3, sliceCost = 0, reward = 1000000000, fruitSpeedMul = 1.3,
		pool = { starfruit = 4, prism = 4, spiritplum = 5, lotus = 2 },
		ground = { 0x2E5A58, 0x284F4D, 0x376864, 0x1F403E }, border = 0x7AF0D8, deco = "wisp",
		modifier = "Spirit wind: fruits move 30% faster",
	},
	{
		id = "palace", name = "Golden Palace", quota = 2000000000, boss = "crownmango", bossHp = 400000000,
		drain = 1.6, sliceCost = 0.1, reward = 5000000000, goldenMul = 3,
		pool = { spiritplum = 4, lotus = 4, goldapple = 4, crownmango = 1.5 },
		ground = { 0xC89A3A, 0xB88A30, 0xD8AA48, 0xA07828 }, border = 0x6A3A10, deco = "coin",
		modifier = "Golden hour: 3x golden fruits, slices cost 0.1 stamina",
	},
	-- maps 9-22 (2026-12-08): fruit value x5 per map, quota ~120 main fruits, reward 2.5x quota. Boss HP follows the
	-- damage of the tree a player arrives with (tools/shots/balance22.luau: boss ~20-27 s), about x8-13 per map;
	-- main fruit ~2.5 hits, big fruit ~6 hits at arrival.
	{
		id = "bamboo", name = "Bamboo Grove", quota = 1.4e10, boss = "mango", bossHp = 1.5e9,
		drain = 1.5, sliceCost = 0, reward = 3.6e10, fruitSpeedMul = 1.15,
		pool = { crownmango = 4, pineapple = 5, mango = 2 },
		ground = { 0x5E8C3A, 0x557F34, 0x6A9A44, 0x48702C }, border = 0x2E4A1C, deco = "bamboo",
		modifier = "Breeze: fruits move 15% faster",
	},
	{
		id = "oasis", name = "Sun Oasis", quota = 7.2e10, boss = "cactuspear", bossHp = 1.2e10,
		drain = 2.2, sliceCost = 0, reward = 1.8e11,
		pool = { mango = 4, sundate = 5, cactuspear = 2 },
		ground = { 0xE8C888, 0xDCBA78, 0xF2D498, 0xC8A464 }, border = 0x8A5A28, deco = "sand",
		modifier = "Dry heat: stamina drains 2.2/sec",
	},
	{
		id = "reef", name = "Coral Reef", quota = 3.6e11, boss = "pearlplum", bossHp = 1e11,
		drain = 1.5, sliceCost = 0.12, reward = 9e11, fruitSpeedMul = 0.8,
		pool = { cactuspear = 4, seagrape = 5, pearlplum = 2 },
		ground = { 0x2A7A9A, 0x24708E, 0x3488A8, 0x1C5C78 }, border = 0xF08A6A, deco = "bubble",
		modifier = "Underwater: fruits drift slower, slices cost 0.12 stamina",
	},
	{
		id = "shroom", name = "Glow Woods", quota = 1.8e12, boss = "trufflemelon", bossHp = 9.9e11,
		drain = 1.5, sliceCost = 0, reward = 4.5e12, attackSpeedMul = 0.9,
		pool = { pearlplum = 4, sporeberry = 5, trufflemelon = 2 },
		ground = { 0x3A2E4A, 0x332840, 0x463858, 0x281F34 }, border = 0x7AF07A, deco = "spore",
		modifier = "Spores: attack speed -10%",
	},
	{
		id = "peaks", name = "Thunder Peaks", quota = 9e12, boss = "stormpear", bossHp = 9.2e12,
		drain = 2.0, sliceCost = 0, reward = 2.2e13, goldenMul = 1.5,
		pool = { trufflemelon = 4, voltlemon = 5, stormpear = 2 },
		ground = { 0x6A7088, 0x5E647C, 0x7A8098, 0x4A5068 }, border = 0xF0E04A, deco = "spark",
		modifier = "Storms: stamina drains 2/sec, more golden fruits",
	},
	{
		id = "swamp", name = "Ghost Swamp", quota = 4.5e13, boss = "ghostpumpkin", bossHp = 1.2e14,
		drain = 1.5, sliceCost = 0.15, reward = 1.1e14,
		pool = { stormpear = 4, bogberry = 5, ghostpumpkin = 2 },
		ground = { 0x3E4A3A, 0x364232, 0x4A5844, 0x2A3428 }, border = 0xA8F0C8, deco = "mist",
		modifier = "Haunted: each slice costs 0.15 stamina",
	},
	{
		id = "cave", name = "Crystal Cave", quota = 2.2e14, boss = "crystalgrape", bossHp = 1.4e15,
		drain = 1.5, sliceCost = 0, reward = 5.6e14, fruitSpeedMul = 1.25,
		pool = { ghostpumpkin = 4, geodefig = 5, crystalgrape = 2 },
		ground = { 0x3A3058, 0x32294E, 0x463A68, 0x281F42 }, border = 0x8AE8F8, deco = "crystal",
		modifier = "Echoes: fruits move 25% faster",
	},
	{
		id = "sky", name = "Sky Islands", quota = 1.1e15, boss = "cloudpeach", bossHp = 1.4e16,
		drain = 1.4, sliceCost = 0, reward = 2.8e15, attackSpeedMul = 1.1,
		pool = { crystalgrape = 4, windapple = 5, cloudpeach = 2 },
		ground = { 0x9AD0F0, 0x8CC4E8, 0xA8DCF8, 0x78B0D8 }, border = 0xFFFFFF, deco = "cloud",
		modifier = "Thin air: +10% attack speed, stamina drains 1.4/sec",
	},
	{
		id = "clock", name = "Clockwork Town", quota = 5.6e15, boss = "brasspear", bossHp = 1.3e17,
		drain = 1.5, sliceCost = 0.1, reward = 1.4e16, fruitSpeedMul = 1.2,
		pool = { cloudpeach = 4, gearorange = 5, brasspear = 2 },
		ground = { 0x8A6A48, 0x7E5E40, 0x9A7854, 0x6A4E34 }, border = 0xE8B04A, deco = "gear",
		modifier = "Gears: fruits move 20% faster, slices cost 0.1 stamina",
	},
	{
		id = "candy", name = "Candy Land", quota = 2.8e16, boss = "jellymelon", bossHp = 1.1e18,
		drain = 1.5, sliceCost = 0, reward = 7e16, goldenMul = 2,
		pool = { brasspear = 4, candyapple = 5, jellymelon = 2 },
		ground = { 0xF8C8E0, 0xF0B8D4, 0xFCD8EA, 0xE0A0C0 }, border = 0xE84A8A, deco = "candy",
		modifier = "Sugar rush: 2x golden fruits",
	},
	{
		id = "abyss", name = "Abyss Rift", quota = 1.4e17, boss = "riftfruit", bossHp = 1e19,
		drain = 2.4, sliceCost = 0, reward = 3.5e17, attackSpeedMul = 0.9,
		pool = { jellymelon = 4, voidcherry = 5, riftfruit = 2 },
		ground = { 0x1A1428, 0x150F22, 0x221A34, 0x0E0A18 }, border = 0xC84AF0, deco = "void",
		modifier = "Void: stamina drains 2.4/sec, attack speed -10%",
	},
	{
		id = "forge", name = "Sun Forge", quota = 7e17, boss = "flarepepper", bossHp = 8.8e19,
		drain = 2.6, sliceCost = 0, reward = 1.8e18, goldenMul = 2,
		pool = { riftfruit = 4, solarorange = 5, flarepepper = 2 },
		ground = { 0x6A3A22, 0x5E321C, 0x7A4628, 0x4A2814 }, border = 0xFFB030, deco = "flame",
		modifier = "Forge heat: stamina drains 2.6/sec, 2x golden fruits",
	},
	{
		id = "throne", name = "Aurora Throne", quota = 3.5e18, boss = "aurorafruit", bossHp = 1.1e21,
		drain = 1.5, sliceCost = 0.12, reward = 8.8e18, fruitSpeedMul = 1.3,
		pool = { flarepepper = 4, halopear = 5, aurorafruit = 2 },
		ground = { 0x2A3A5A, 0x24324E, 0x34466A, 0x1C2840 }, border = 0x7AF0C8, deco = "aurora",
		modifier = "Aurora: fruits move 30% faster, slices cost 0.12 stamina",
	},
	{
		id = "infinity", name = "Infinity Garden", quota = 1.8e19, boss = "infinityfruit", bossHp = 1.5e22,
		drain = 2.8, sliceCost = 0, reward = 4.4e19, goldenMul = 3, fruitSpeedMul = 1.2,
		pool = { aurorafruit = 4, cosmicdurian = 5, infinityfruit = 2 },
		ground = { 0x14102A, 0x100C22, 0x1C1638, 0x0A0818 }, border = 0xFFE07A, deco = "cosmos",
		modifier = "The end: everything at once",
	},
}

-- Longer late game (2026-12-09, user: "Yes, lengthen them" to "should maps 6-22 take several hunts each?"). Before,
-- maps 6-22 each fell in one hunt and the whole game took ~54 min. The quota carries over between hunts (data.quota),
-- so a quota several times what one hunt collects gives a steady number of hunts per map with no wall.
-- Bot target (tools/shots/progression.luau): maps 6-8 ~3 hunts, 9-12 ~4-5, 13-17 ~5, 18-22 ~6; whole game ~3 h.
-- Boss HP on maps 6-22: measured boss DPS of the progression bot at the end of each map (an unkillable boss, 8 s)
-- x 15 s, so the bot kills it in ~15 s and a weaker build lands near the 20-30 s rule (a fled boss keeps its HP, so
-- slower builds finish it next hunt - no wall). Maps 18-22: set from the measured kill times (DPS grows ~x15-30 a map there). Before, these
-- bosses died in 0-2 s (double strike, flurry, bolts and clones add up late).
-- Replaces the rule "quota ~80-140 kills of the map's average fruit" for maps 6-22 (now x LATE_QUOTA of that).
Config.LATE_QUOTA = { [6] = 12, [7] = 20, [8] = 10, [9] = 40, [10] = 28, [11] = 28, [12] = 28, [13] = 40, [14] = 40,
	[15] = 60, [16] = 65, [17] = 60, [18] = 80, [19] = 50, [20] = 52, [21] = 75, [22] = 50 }
Config.LATE_BOSS_HP = { [6] = 1.1e8, [7] = 2.5e9, [8] = 6.6e9, [9] = 3e11, [10] = 2.4e12, [11] = 5e13, [12] = 3e14,
	[13] = 1.4e15, [14] = 1e16, [15] = 2.2e17, [16] = 2e18, [17] = 2.4e19, [18] = 3.6e21, [19] = 2.3e22, [20] = 1.4e24,
	[21] = 3e25, [22] = 9e26 }
for m, k in Config.LATE_QUOTA do Config.Maps[m].quota *= k end

-- Longer early hunts (2026-12-10). The user sent a table "Now / A / C" (metrics of maps 1-2), picked "C", then asked
-- for "A" ("теперь сделай а вариант"). Both are kept here; EARLY_VARIANT picks the live one.
--  A: hunts ~2x longer (map 1 43-61 s, map 2 30-42 s), half as many hunts before map 3, bosses 1-2 come ~20-25% sooner,
--     ~58% of the time hunting, more buys per visit (14-19 on map 1). Lever: extra stamina only.
--  C: hunts ~3x longer (map 1 ~80 s), half as many hunts, 2nd boss at about the same time, ~70% hunting, the same 5-9
--     buys per visit. Levers: extra stamina, bigger quota, cheap prices marked up.
-- stamina: added to the base max stamina in Hunt:recalc (so "+2 max stamina" node texts stay true), fading over maps 3-5
-- so there is no cliff at map 3. quota: x per map. cost: Config.nodeCost marks prices up x`cost` below `costFrom`
-- coins, fading to none at `costTo` (map 1 prices only). boss2: map 2 boss HP (base 4000).
Config.EARLY_VARIANTS = {
	A = { stamina = { [1] = 22, [2] = 28, [3] = 20, [4] = 12, [5] = 6 }, quota = {}, cost = 1, costFrom = 500, costTo = 2e4,
		boss2 = 4000 },
	C = { stamina = { [1] = 45, [2] = 55, [3] = 40, [4] = 25, [5] = 12 }, quota = { [1] = 1.9, [5] = 1.8 }, cost = 3,
		costFrom = 500, costTo = 2e4, boss2 = 2600 },
}
Config.EARLY_VARIANT = "A"
do
	local v = Config.EARLY_VARIANTS[Config.EARLY_VARIANT]
	Config.EARLY_STAMINA = v.stamina
	Config.EARLY_COST, Config.EARLY_COST_FROM, Config.EARLY_COST_TO = v.cost, v.costFrom, v.costTo
	for m, k in v.quota do Config.Maps[m].quota *= k end
	Config.Maps[2].bossHp = v.boss2
end
for m, hp in Config.LATE_BOSS_HP do Config.Maps[m].bossHp = hp end


------------------------------------------------------------------ base hunt stats (before tree/cards)
Config.Base = {
	damage = 1,
	attackCooldown = 0.6, -- seconds between swings
	attackRadius = 16, -- reticle radius, px
	maxStamina = 12, -- seconds of hunting
	-- 2026-12-08 user: "увеличить спавн рейт фруктам" -> 0.9 s / 26 fruits became 0.6 s / 32 fruits
	spawnInterval = 0.6, -- seconds between fruit spawns at spawnRate 1
	maxFruits = 32,
	xpPerHit = 1,
	xpToStar = 40, -- first power star; each next star needs +60%
	goldenSeedChance = 0, -- unlocked by tree
	itemChance = 0, -- shuriken/bomb/magnet item spawn chance per spawn tick (tree adds)
	shurikenBounces = 2, bombRadius = 34, -- shuriken hit = 1x slash damage, wind bomb = 3x (scaled by Keen Stars / Big Gust)
	magnetTime = 6,
	machineRate = 10, -- fruits juiced per second (one spout)
	bottleGravity = 260, -- throw speed reference (was px/s^2 on the old pachinko board); juice stand throw time scales by it
}

------------------------------------------------------------------ skill tree
-- x,y grid cells (24 px). branch colors: blade (blue), orchard (green), juice (yellow), pachinko (orange; id kept, shown as the juice stand: lanterns + customers), tools (pink)
-- cost(level) = floor(cost * growth^level); stat += per * level ; unlock = fruit id unlocked at level 1
Config.BranchColors = {
	root = 0xF2F2F2, blade = 0x4AA8F0, orchard = 0x6CCB4A, juice = 0xF5C030, pachinko = 0xF58A3A, tools = 0xE86AB8,
	ascend = 0xB07AF0, -- maps 9-22 (2026-12-08)
}

Config.Tree = {
	{ id = "root", name = "First Blade", branch = "root", x = 0, y = 0, max = 1, cost = 0, growth = 1, icon = "sword",
		desc = "Your journey starts here." },

	-- BLADE (left)
	{ id = "dmg", name = "Sharp Edge", branch = "blade", x = -1, y = 0, parent = "root", max = 25, cost = 12, growth = 1.55,
		stat = "damage", per = 1, icon = "sword", desc = "+{v} damage per slice." },
	{ id = "spd", name = "Quick Hands", branch = "blade", x = -2, y = 0, parent = "dmg", max = 10, cost = 45, growth = 1.7,
		stat = "attackSpeed", per = 0.08, pct = true, icon = "clock", desc = "+{v} attack speed." },
	{ id = "area", name = "Wide Swing", branch = "blade", x = -2, y = -1, parent = "dmg", max = 8, cost = 70, growth = 1.8,
		stat = "area", per = 0.1, pct = true, icon = "area", desc = "+{v} slice area." },
	{ id = "stam", name = "Deep Breath", branch = "blade", x = -1, y = 1, parent = "dmg", max = 12, cost = 20, growth = 1.6,
		stat = "maxStamina", per = 2, icon = "heart", desc = "+{v} max stamina." },
	{ id = "onhit", name = "Second Wind", branch = "blade", x = -2, y = 1, parent = "stam", max = 6, cost = 350, growth = 1.9,
		stat = "staminaOnHit", per = 0.03, pct = true, icon = "heart", desc = "{v} chance a swing gives back 1 stamina." },
	{ id = "star", name = "Power Star", branch = "blade", x = -3, y = 0, parent = "spd", max = 1, cost = 400, growth = 1,
		stat = "powerStar", per = 1, icon = "star", desc = "Filling the XP bar spawns a star. Slice it to pick a boost." },
	{ id = "xp", name = "Quick Study", branch = "blade", x = -4, y = 0, parent = "star", max = 6, cost = 1500, growth = 2,
		stat = "xp", per = 0.15, pct = true, icon = "star", desc = "+{v} XP, stars come sooner." },
	{ id = "reroll", name = "Fresh Cards", branch = "blade", x = -4, y = 1, parent = "xp", max = 3, cost = 6000, growth = 4,
		stat = "rerolls", per = 1, icon = "cards", desc = "+{v} card reroll per run." },
	{ id = "double", name = "Twin Cut", branch = "blade", x = -3, y = -1, parent = "area", max = 6, cost = 900, growth = 1.9,
		stat = "doubleStrike", per = 0.04, pct = true, icon = "sword2", desc = "Runs start with +{v} double strike chance." },
	{ id = "last", name = "Last Stand", branch = "blade", x = -3, y = 1, parent = "onhit", max = 4, cost = 2500, growth = 2.2,
		stat = "lastStand", per = 0.25, pct = true, icon = "skull", desc = "Below 20% stamina deal +{v} damage." },
	{ id = "clone", name = "Shadow Twin", branch = "blade", x = -4, y = -1, parent = "double", max = 1, cost = 40000, growth = 1,
		stat = "clone", per = 1, icon = "clone", desc = "Every 4th swing a shadow twin slices another fruit." },
	{ id = "clones", name = "More Shadows", branch = "blade", x = -5, y = -1, parent = "clone", max = 3, cost = 150000, growth = 3,
		stat = "clones", per = 1, icon = "clone", desc = "+{v} shadow twins." },

	-- ORCHARD (right)
	{ id = "spawn", name = "Orchard", branch = "orchard", x = 1, y = 0, parent = "root", max = 12, cost = 18, growth = 1.6,
		stat = "spawnRate", per = 0.12, pct = true, icon = "tree", desc = "+{v} fruit spawn rate." },
	{ id = "cherry", name = "Cherry Grove", branch = "orchard", x = 2, y = 0, parent = "spawn", max = 5, cost = 60, growth = 1.9,
		unlock = "cherry", stat = "w_cherry", per = 0.3, pct = true, icon = "cherry", desc = "More Cherries (10 coins). +{v} cherries." },
	{ id = "grapes", name = "Grape Vines", branch = "orchard", x = 3, y = 0, parent = "cherry", max = 5, cost = 220, growth = 1.9,
		unlock = "grapes", stat = "w_grapes", per = 0.3, pct = true, icon = "grapes", desc = "Unlocks Grapes (22 coins). +{v} grapes." },
	{ id = "lemon", name = "Lemon Tree", branch = "orchard", x = 3, y = -1, parent = "grapes", max = 5, cost = 800, growth = 1.9,
		unlock = "lemon", stat = "w_lemon", per = 0.3, pct = true, icon = "lemon", desc = "Unlocks Lemons (55 coins). +{v} lemons." },
	{ id = "banana", name = "Banana Palm", branch = "orchard", x = 4, y = 0, parent = "grapes", max = 5, cost = 2400, growth = 1.9,
		unlock = "banana", stat = "w_banana", per = 0.3, pct = true, icon = "banana", desc = "Unlocks Bananas (120 coins). +{v} bananas." },
	{ id = "melon", name = "Melon Patch", branch = "orchard", x = 4, y = 1, parent = "banana", max = 5, cost = 7000, growth = 1.9,
		unlock = "melon", stat = "w_melon", per = 0.3, pct = true, icon = "melon", desc = "Unlocks Melons (300 coins). +{v} melons." },
	{ id = "loot", name = "Big Basket", branch = "orchard", x = 1, y = 1, parent = "spawn", max = 6, cost = 150, growth = 1.9,
		stat = "lootDouble", per = 0.04, pct = true, icon = "basket", desc = "{v} chance to get 2x fruit on slice." },
	{ id = "juicy", name = "Juicy Fruit", branch = "orchard", x = 2, y = 1, parent = "loot", max = 10, cost = 500, growth = 1.8,
		stat = "moneyBonus", per = 0.1, pct = true, icon = "coin", desc = "+{v} coins from every bottle." },
	{ id = "slow", name = "Lazy Fruit", branch = "orchard", x = 2, y = -1, parent = "cherry", max = 5, cost = 300, growth = 1.8,
		stat = "fruitSlow", per = 0.08, pct = true, icon = "clock", desc = "Fruits move {v} slower." },
	{ id = "max", name = "Crowded Field", branch = "orchard", x = 5, y = 0, parent = "banana", max = 5, cost = 12000, growth = 2.2,
		stat = "maxFruits", per = 6, icon = "tree", desc = "+{v} fruits on the field at once." },

	-- JUICE MACHINE (down)
	{ id = "juicer", name = "Juicer", branch = "juice", x = 0, y = 1, parent = "root", max = 12, cost = 25, growth = 1.6,
		stat = "machineSpeed", per = 0.15, pct = true, icon = "gear", desc = "+{v} juicing speed." },
	{ id = "spout", name = "Second Spout", branch = "juice", x = 0, y = 2, parent = "juicer", max = 3, cost = 700, growth = 6,
		stat = "spouts", per = 1, icon = "bottle", desc = "+{v} bottle spout (more bottles at once)." },
	{ id = "night", name = "Night Shift", branch = "juice", x = 1, y = 2, parent = "spout", max = 1, cost = 3000, growth = 1,
		stat = "idle", per = 1, icon = "moon", desc = "The stand keeps running while you hunt." },
	{ id = "slick", name = "Slick Bottles", branch = "juice", x = 1, y = 3, parent = "night", max = 5, cost = 1800, growth = 2,
		stat = "bottleSpeed", per = 0.12, pct = true, icon = "bottle", desc = "The samurai throws bottles {v} faster." },
	{ id = "vendor", name = "Seed Vendor", branch = "juice", x = 0, y = 4, parent = "lucky", max = 1, cost = 2500, growth = 1,
		stat = "vendor", per = 1, icon = "seed", desc = "Unlocks the seed vending machine for stand upgrades." },

	-- JUICE STAND: lanterns + customers (branch id "pachinko" kept for saves) (down-left)
	{ id = "silver", name = "Silver Lanterns", branch = "pachinko", x = -1, y = 2, parent = "juicer", max = 8, cost = 150, growth = 2.1,
		pegTier = 1, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Silver (+{c} coins per sale)." },
	{ id = "gold", name = "Golden Lanterns", branch = "pachinko", x = -2, y = 2, parent = "silver", parentLevel = 4, max = 8, cost = 4000, growth = 2.1,
		pegTier = 2, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Gold (+{c} coins per sale)." },
	{ id = "ruby", name = "Ruby Lanterns", branch = "pachinko", x = -3, y = 2, parent = "gold", parentLevel = 4, max = 8, cost = 90000, growth = 2.1,
		pegTier = 3, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Ruby (+{c} coins per sale)." },
	{ id = "lucky", name = "Big Spender", branch = "pachinko", x = 0, y = 3, parent = "spout", max = 6, cost = 1000, growth = 2.6,
		binDouble = true, icon = "bin", desc = "Doubles what one random customer type pays." },
	{ id = "recycle", name = "Bottle Collector", branch = "pachinko", x = -1, y = 3, parent = "lucky", max = 4, cost = 6000, growth = 3,
		stat = "recycle", per = 0.2, pct = true, icon = "recycle", desc = "One customer type returns empty bottles: {v} chance to refill and throw again." },
	{ id = "bombpeg", name = "Firework Lantern", branch = "pachinko", x = -1, y = 4, parent = "recycle", max = 3, cost = 30000, growth = 4,
		bombPeg = true, icon = "bomb", desc = "A random lantern becomes a firework: it bursts and nearby lanterns pay." },

	-- TOOLS (up)
	{ id = "shuriken", name = "Shuriken", branch = "tools", x = 0, y = -1, parent = "root", max = 1, cost = 120, growth = 1,
		stat = "shuriken", per = 1, icon = "shuriken", desc = "Shuriken items appear. Slice one to throw a bouncing star." },
	{ id = "shurDmg", name = "Keen Stars", branch = "tools", x = -1, y = -2, parent = "shuriken", max = 8, cost = 400, growth = 1.8,
		stat = "shurikenPct", per = 0.5, pct = true, icon = "shuriken", desc = "+{v} shuriken damage." },
	{ id = "shurBounce", name = "Ricochet", branch = "tools", x = 1, y = -2, parent = "shuriken", max = 5, cost = 600, growth = 2,
		stat = "shurikenBounces", per = 1, icon = "shuriken", desc = "+{v} shuriken bounces." },
	{ id = "items", name = "Tool Rain", branch = "tools", x = 0, y = -2, parent = "shuriken", max = 8, cost = 300, growth = 1.8,
		stat = "itemChance", per = 0.02, pct = true, icon = "star", desc = "+{v} chance for tool items to appear." },
	{ id = "bomb", name = "Wind Bomb", branch = "tools", x = 0, y = -3, parent = "items", max = 1, cost = 1500, growth = 1,
		stat = "bomb", per = 1, icon = "bomb", desc = "Wind bomb items appear. Slice to blast fruits around." },
	{ id = "bombDmg", name = "Big Gust", branch = "tools", x = -1, y = -3, parent = "bomb", max = 8, cost = 2500, growth = 1.8,
		stat = "bombPct", per = 0.5, pct = true, icon = "bomb", desc = "+{v} wind bomb damage." },
	{ id = "bombRad", name = "Wide Gust", branch = "tools", x = 1, y = -3, parent = "bomb", max = 5, cost = 3000, growth = 2,
		stat = "bombRadius", per = 0.15, pct = true, icon = "area", desc = "+{v} wind bomb radius." },
	{ id = "magnet", name = "Magnet", branch = "tools", x = -1, y = -4, parent = "bomb", max = 1, cost = 8000, growth = 1,
		stat = "magnet", per = 1, icon = "magnet", desc = "Magnet items appear: they pull fruits into a pile." },
	{ id = "seeds", name = "Golden Seeds", branch = "tools", x = 1, y = -4, parent = "bomb", max = 4, cost = 4000, growth = 2.5,
		stat = "goldenSeedChance", per = 0.005, pct = true, icon = "seed", desc = "{v} of fruits are golden and drop a seed." },
	{ id = "dragon", name = "Paper Dragon", branch = "tools", x = 0, y = -5, parent = "magnet", max = 1, cost = 250000, growth = 1,
		stat = "dragon", per = 1, icon = "dragon", desc = "Dragon scrolls appear. Slice one: a dragon sweeps the field." },

	-- LATE GAME (2026-12-08). needMap = node is shown locked ("OPENS ON <MAP>") until data.unlocked >= needMap.
	-- mult = multiplicative per level: stat *= mult ^ level (damageMult starts at 1).
	-- blade
	{ id = "temper", name = "Tempered Steel", branch = "blade", x = -1, y = -1, parent = "dmg", parentLevel = 5, max = 20,
		cost = 1500, growth = 1.7, needMap = 1, stat = "damagePct", per = 0.25, pct = true, icon = "temper",
		desc = "+{v} damage (all slashes, twins, tools)." },
	{ id = "crit", name = "Keen Eye", branch = "blade", x = -3, y = -2, parent = "double", max = 10, cost = 5000, growth = 1.9,
		needMap = 2, stat = "critChance", per = 0.03, pct = true, icon = "crit", desc = "+{v} critical hit chance (crit = x2.5)." },
	{ id = "critd", name = "Deadly Crits", branch = "blade", x = -3, y = -3, parent = "crit", max = 10, cost = 150000, growth = 2,
		needMap = 3, stat = "critDamage", per = 0.5, icon = "crit2", desc = "Critical hits deal +x{v} damage." },
	{ id = "boss", name = "Boss Slayer", branch = "blade", x = -4, y = -2, parent = "crit", max = 15, cost = 10000, growth = 1.95,
		needMap = 2, stat = "bossDamage", per = 0.3, pct = true, icon = "bossdmg", desc = "+{v} damage to big fruits." },
	{ id = "execute", name = "Finishing Cut", branch = "blade", x = -5, y = -2, parent = "boss", max = 5, cost = 20000, growth = 2.2,
		needMap = 2, stat = "execute", per = 0.25, pct = true, icon = "execute", desc = "Fruits below 30% HP take +{v} damage." },
	{ id = "anc", name = "Ancestral Blade", branch = "blade", x = -3, y = -4, parent = "critd", max = 10, cost = 250000, growth = 7,
		needMap = 3, stat = "damageMult", mult = 2, icon = "ancblade", desc = "x2 damage per level." },
	{ id = "moonsteel", name = "Moon Steel", branch = "blade", x = -3, y = -5, parent = "anc", max = 10, cost = 2e8, growth = 5,
		needMap = 5, stat = "damageMult", mult = 1.5, icon = "moonblade", desc = "x1.5 damage per level." },
	{ id = "spiritblade", name = "Spirit Edge", branch = "blade", x = -3, y = -6, parent = "moonsteel", max = 10, cost = 2e9, growth = 4,
		needMap = 7, stat = "damageMult", mult = 1.6, icon = "spiritblade", desc = "x1.6 damage per level." },
	{ id = "chain", name = "Chain Slash", branch = "blade", x = -5, y = 0, parent = "clones", max = 5, cost = 500000, growth = 2.5,
		needMap = 3, stat = "chain", per = 0.06, pct = true, icon = "chain", desc = "{v} chance a slash jumps to another fruit." },
	{ id = "flurry", name = "Flurry", branch = "blade", x = -6, y = 0, parent = "chain", max = 3, cost = 8e6, growth = 8,
		needMap = 4, stat = "flurry", per = 1, icon = "flurry", desc = "Every 5th swing strikes again: 1 + level extra hits (x3 at level 1)." },
	{ id = "shadowarts", name = "Shadow Arts", branch = "blade", x = -6, y = -1, parent = "clones", max = 8, cost = 300000, growth = 2.2,
		needMap = 3, stat = "cloneDamage", per = 0.5, pct = true, icon = "clone2", desc = "Shadow twins deal +{v} damage." },
	{ id = "endure", name = "Endurance", branch = "blade", x = -5, y = 1, parent = "chain", max = 10, cost = 300000, growth = 1.9,
		needMap = 3, stat = "maxStamina", per = 3, icon = "heart2", desc = "+{v} max stamina (late maps drain faster)." },
	-- orchard
	{ id = "soil", name = "Rich Soil", branch = "orchard", x = 2, y = 2, parent = "juicy", max = 15, cost = 400000, growth = 2.2,
		needMap = 3, stat = "valueBonus", per = 0.25, pct = true, icon = "soil", desc = "x(1 + {v}) coins from every bottle, stacks with Juicy Fruit." },
	{ id = "giant", name = "Giant Fruit", branch = "orchard", x = 5, y = 1, parent = "melon", max = 5, cost = 15000, growth = 2.3,
		needMap = 2, stat = "giantChance", per = 0.02, pct = true, icon = "giant", desc = "{v} chance a fruit grows giant: 5x HP, 8x fruit." },
	{ id = "frenzy", name = "Fruit Frenzy", branch = "orchard", x = 6, y = 0, parent = "max", max = 5, cost = 25000, growth = 2.5,
		needMap = 2, stat = "frenzy", per = 1, icon = "frenzy", desc = "Every 40 sec: 3x fruit spawn for 4 sec (+2 sec per level)." },
	{ id = "grove", name = "Golden Grove", branch = "orchard", x = 3, y = 1, parent = "juicy", max = 4, cost = 5e6, growth = 3,
		needMap = 4, stat = "seedDouble", per = 0.15, pct = true, icon = "grove", desc = "Golden fruits: {v} chance to drop 2 seeds." },
	-- juice
	{ id = "turbo", name = "Turbo Press", branch = "juice", x = 1, y = 4, parent = "slick", max = 10, cost = 200000, growth = 2,
		needMap = 3, stat = "machineSpeed", per = 0.25, pct = true, icon = "turbo", desc = "+{v} juicing speed." },
	-- juice stand lanterns
	{ id = "prism", name = "Prism Lanterns", branch = "pachinko", x = -4, y = 2, parent = "ruby", parentLevel = 4, max = 8, cost = 5e6, growth = 2.1,
		needMap = 4, pegTier = 4, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Prism (+{c} coins per sale)." },
	-- tools
	{ id = "bolt", name = "Lightning Charm", branch = "tools", x = 2, y = -3, parent = "bombRad", max = 1, cost = 30000, growth = 1,
		needMap = 2, stat = "lightning", per = 1, icon = "bolt", desc = "Lightning charms appear: lightning jumps through 4 fruits (4x damage)." },
	{ id = "storm", name = "Storm Call", branch = "tools", x = 3, y = -3, parent = "bolt", max = 5, cost = 120000, growth = 2.2,
		needMap = 3, stat = "lightningChains", per = 2, icon = "bolt", desc = "Lightning jumps through +{v} more fruits." },
	{ id = "frost", name = "Frost Charm", branch = "tools", x = 2, y = -4, parent = "bolt", max = 1, cost = 600000, growth = 1,
		needMap = 3, stat = "frost", per = 1, icon = "frost", desc = "Frost charms appear: fruits freeze 4 sec and take +50% damage." },
	{ id = "dfury", name = "Dragon Fury", branch = "tools", x = 0, y = -6, parent = "dragon", max = 5, cost = 5e6, growth = 2.5,
		needMap = 4, stat = "dragonDamage", per = 1, pct = true, icon = "dragon", desc = "+{v} dragon damage." },
	-- orchard: more of each later map's fruits (w_<fruit> weight, like Cherry Grove on map 1)
	{ id = "sp_pear", name = "Ice Pear Grove", branch = "orchard", x = 4, y = -1, parent = "banana", max = 5, cost = 5000, growth = 1.9,
		needMap = 2, stat = "w_pear", per = 0.3, pct = true, icon = "pear", desc = "+{v} Ice Pears (Frost Field)." },
	{ id = "sp_blueberry", name = "Frostberry Bush", branch = "orchard", x = 5, y = -1, parent = "sp_pear", max = 5, cost = 9000, growth = 1.9,
		needMap = 2, stat = "w_blueberry", per = 0.3, pct = true, icon = "blueberry", desc = "+{v} Frostberries (Frost Field)." },
	{ id = "sp_kiwi", name = "Kiwi Vines", branch = "orchard", x = 6, y = -1, parent = "sp_blueberry", max = 5, cost = 16000, growth = 1.9,
		needMap = 2, stat = "w_kiwi", per = 0.3, pct = true, icon = "kiwi", desc = "+{v} Kiwis (Frost Field, Lava Ridge)." },
	{ id = "sp_pepper", name = "Pepper Beds", branch = "orchard", x = 7, y = -1, parent = "sp_kiwi", max = 5, cost = 30000, growth = 1.9,
		needMap = 3, stat = "w_pepper", per = 0.3, pct = true, icon = "pepper", desc = "+{v} Fire Peppers (Lava Ridge)." },
	{ id = "sp_coconut", name = "Coconut Palm", branch = "orchard", x = 8, y = -1, parent = "sp_pepper", max = 5, cost = 56000, growth = 1.9,
		needMap = 3, stat = "w_coconut", per = 0.3, pct = true, icon = "coconut", desc = "+{v} Coconuts (Lava Ridge, Cherry Shrine)." },
	{ id = "sp_dragon", name = "Dragon Cactus", branch = "orchard", x = 9, y = -1, parent = "sp_coconut", max = 5, cost = 110000, growth = 1.9,
		needMap = 3, stat = "w_dragon", per = 0.3, pct = true, icon = "dragonfruit", desc = "+{v} Dragon Fruits (Lava Ridge, Cherry Shrine)." },
	{ id = "sp_peach", name = "Shrine Orchard", branch = "orchard", x = 9, y = -2, parent = "sp_dragon", max = 5, cost = 480000, growth = 1.9,
		needMap = 4, stat = "w_peach", per = 0.3, pct = true, icon = "peach", desc = "+{v} Shrine Peaches." },
	{ id = "sp_moon", name = "Moon Garden", branch = "orchard", x = 8, y = -2, parent = "sp_peach", max = 5, cost = 1200000, growth = 1.9,
		needMap = 5, stat = "w_moonfruit", per = 0.3, pct = true, icon = "moonfruit", desc = "+{v} Moon Fruits." },
	{ id = "sp_star", name = "Star Sprouts", branch = "orchard", x = 7, y = -2, parent = "sp_moon", max = 5, cost = 3200000, growth = 1.9,
		needMap = 5, stat = "w_starfruit", per = 0.3, pct = true, icon = "starfruit", desc = "+{v} Star Fruits." },
	{ id = "sp_prism", name = "Prism Tree", branch = "orchard", x = 6, y = -2, parent = "sp_star", max = 5, cost = 16000000, growth = 1.9,
		needMap = 6, stat = "w_prism", per = 0.3, pct = true, icon = "prismfruit", desc = "+{v} Prism Fruits." },
	{ id = "sp_spirit", name = "Spirit Plum Tree", branch = "orchard", x = 5, y = -2, parent = "sp_prism", max = 5, cost = 32000000, growth = 1.9,
		needMap = 7, stat = "w_spiritplum", per = 0.3, pct = true, icon = "spiritplum", desc = "+{v} Spirit Plums." },
	{ id = "sp_lotus", name = "Lotus Pond", branch = "orchard", x = 4, y = -2, parent = "sp_spirit", max = 5, cost = 64000000, growth = 1.9,
		needMap = 7, stat = "w_lotus", per = 0.3, pct = true, icon = "lotus", desc = "+{v} Lotus Fruits." },
	{ id = "sp_goldapple", name = "Golden Orchard", branch = "orchard", x = 4, y = -3, parent = "sp_lotus", max = 5, cost = 160000000, growth = 1.9,
		needMap = 8, stat = "w_goldapple", per = 0.3, pct = true, icon = "goldapple", desc = "+{v} Golden Apples." },
	{ id = "sp_mango", name = "Royal Mango", branch = "orchard", x = 5, y = -3, parent = "sp_goldapple", max = 5, cost = 400000000, growth = 1.9,
		needMap = 8, stat = "w_crownmango", per = 0.3, pct = true, icon = "crownmango", desc = "+{v} Crown Mangoes." },
	-- juice stand: lantern tiers 5-8
	{ id = "jade", name = "Jade Lanterns", branch = "pachinko", x = -5, y = 2, parent = "prism", parentLevel = 4, max = 8, cost = 3e7, growth = 2.1,
		needMap = 5, pegTier = 5, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Jade (+{c} coins per sale)." },
	{ id = "onyx", name = "Onyx Lanterns", branch = "pachinko", x = -6, y = 2, parent = "jade", parentLevel = 4, max = 8, cost = 2e8, growth = 2.1,
		needMap = 6, pegTier = 6, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Onyx (+{c} coins per sale)." },
	{ id = "sunstone", name = "Sunstone Lanterns", branch = "pachinko", x = -7, y = 2, parent = "onyx", parentLevel = 4, max = 8, cost = 1.5e9, growth = 2.1,
		needMap = 7, pegTier = 7, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Sunstone (+{c} coins per sale)." },
	{ id = "starlight", name = "Starlight Lanterns", branch = "pachinko", x = -8, y = 2, parent = "sunstone", parentLevel = 4, max = 8, cost = 1e10, growth = 2.1,
		needMap = 8, pegTier = 8, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Starlight (+{c} coins per sale)." },
	-- run / card mastery and tool upgrades
	{ id = "windamt", name = "Deep Recovery", branch = "blade", x = -2, y = -2, parent = "area", max = 3, cost = 8000, growth = 3,
		needMap = 2, stat = "staminaOnHitAmount", per = 0.5, icon = "heart2", desc = "Second Wind gives +{v} more stamina." },
	{ id = "armortime", name = "Long Guard", branch = "blade", x = -6, y = 1, parent = "endure", max = 5, cost = 4000, growth = 2.2,
		needMap = 1, stat = "armorTime", per = 2, icon = "shield", desc = "ARMOR lasts +{v} sec longer (cards and tokens)." },
	{ id = "ragedmg", name = "Burning Rage", branch = "blade", x = -7, y = 1, parent = "armortime", max = 5, cost = 12000, growth = 2.3,
		needMap = 2, stat = "rageDamage", per = 0.2, pct = true, icon = "skull", desc = "RAGE gives +{v} more damage." },
	{ id = "warmup", name = "Warm Up", branch = "blade", x = -8, y = 1, parent = "ragedmg", max = 6, cost = 40000, growth = 2.2,
		needMap = 2, stat = "muscle", per = 0.0005, pct = true, icon = "sword", desc = "Every run starts with +{v} damage per hit (Muscle Memory)." },
	{ id = "stance", name = "Far Stance", branch = "blade", x = -9, y = 1, parent = "warmup", max = 4, cost = 90000, growth = 2.4,
		needMap = 3, stat = "farStrike", per = 0.1, pct = true, icon = "arrow", desc = "Every run starts with +{v} Far Strike." },
	{ id = "clonerush", name = "Clone Rush", branch = "blade", x = -7, y = -1, parent = "shadowarts", max = 3, cost = 2e6, growth = 5,
		needMap = 4, stat = "cloneRush", per = 1, icon = "clone2", desc = "Shadow twins strike {v} swing sooner (every 4th -> every swing)." },
	{ id = "dsize", name = "Great Dragon", branch = "tools", x = 1, y = -6, parent = "dfury", max = 5, cost = 8e6, growth = 2.3,
		needMap = 4, stat = "dragonSize", per = 0.2, pct = true, icon = "dragon", desc = "+{v} dragon size (hits a wider path)." },
	{ id = "zap", name = "Storm Shuriken", branch = "tools", x = 2, y = -2, parent = "shurBounce", max = 1, cost = 250000, growth = 1,
		needMap = 3, stat = "shurikenZap", per = 1, icon = "bolt", desc = "Shurikens zap fruit to fruit instantly, +2 bounces." },
	{ id = "seedboost", name = "Seed Fortune", branch = "tools", x = 2, y = -5, parent = "frost", max = 5, cost = 1e6, growth = 2.5,
		needMap = 3, stat = "seedBonus", per = 0.2, pct = true, icon = "seed", desc = "Golden fruits appear {v} more often." },
	-- ASCENSION (2026-12-08, maps 9-22): one damage multiplier per map (row y 5), more of the map's top fruit (y 6),
	-- coin multipliers on even maps and stamina / seed nodes on odd maps (y 7).
	{ id = "edge9", name = "Bamboo Steel", branch = "ascend", x = 1, y = 5, parent = "turbo", max = 10, cost = 2.4e10, growth = 15,
		needMap = 9, stat = "damageMult", mult = 1.3, icon = "ancblade", desc = "x1.3 damage per level (Bamboo Grove)." },
	{ id = "grow9", name = "Jade Mango Grove", branch = "ascend", x = 1, y = 6, parent = "edge9", max = 5, cost = 1e8, growth = 1.9,
		needMap = 9, stat = "w_mango", per = 0.4, pct = true, icon = "mango", desc = "+{v} Jade Mangoes (Bamboo Grove)." },
	{ id = "lungs9", name = "Iron Lungs I", branch = "ascend", x = 1, y = 7, parent = "grow9", max = 5, cost = 1.5e8, growth = 2,
		needMap = 9, stat = "maxStamina", per = 4, icon = "heart2", desc = "+{v} max stamina." },
	{ id = "edge10", name = "Sunforged Edge", branch = "ascend", x = 2, y = 5, parent = "edge9", max = 10, cost = 8.4e10, growth = 15,
		needMap = 10, stat = "damageMult", mult = 1.3, icon = "moonblade", desc = "x1.3 damage per level (Sun Oasis)." },
	{ id = "grow10", name = "Cactus Pear Grove", branch = "ascend", x = 2, y = 6, parent = "edge10", max = 5, cost = 7.2e8, growth = 1.9,
		needMap = 10, stat = "w_cactuspear", per = 0.4, pct = true, icon = "cactuspear", desc = "+{v} Cactus Pears (Sun Oasis)." },
	{ id = "coin10", name = "Royal Press I", branch = "ascend", x = 2, y = 7, parent = "grow10", max = 5, cost = 8.4e11, growth = 40,
		needMap = 10, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	{ id = "edge11", name = "Tide Steel", branch = "ascend", x = 3, y = 5, parent = "edge10", max = 10, cost = 2.9e11, growth = 15,
		needMap = 11, stat = "damageMult", mult = 1.3, icon = "spiritblade", desc = "x1.3 damage per level (Coral Reef)." },
	{ id = "grow11", name = "Pearl Plum Grove", branch = "ascend", x = 3, y = 6, parent = "edge11", max = 5, cost = 3.6e9, growth = 1.9,
		needMap = 11, stat = "w_pearlplum", per = 0.4, pct = true, icon = "pearlplum", desc = "+{v} Pearl Plums (Coral Reef)." },
	{ id = "harvest11", name = "Seed Harvest I", branch = "ascend", x = 3, y = 7, parent = "grow11", max = 4, cost = 9e9, growth = 2.5,
		needMap = 11, stat = "seedBonus", per = 0.15, pct = true, icon = "seed", desc = "Golden fruits appear {v} more often." },
	{ id = "edge12", name = "Spore Edge", branch = "ascend", x = 4, y = 5, parent = "edge11", max = 10, cost = 1e12, growth = 15,
		needMap = 12, stat = "damageMult", mult = 1.3, icon = "ancblade", desc = "x1.3 damage per level (Glow Woods)." },
	{ id = "grow12", name = "Melon Grove", branch = "ascend", x = 4, y = 6, parent = "edge12", max = 5, cost = 1.8e10, growth = 1.9,
		needMap = 12, stat = "w_trufflemelon", per = 0.4, pct = true, icon = "trufflemelon", desc = "+{v} Truffle Melons (Glow Woods)." },
	{ id = "coin12", name = "Royal Press II", branch = "ascend", x = 4, y = 7, parent = "grow12", max = 5, cost = 1e13, growth = 40,
		needMap = 12, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	{ id = "edge13", name = "Thunder Steel", branch = "ascend", x = 5, y = 5, parent = "edge12", max = 10, cost = 3.6e12, growth = 15,
		needMap = 13, stat = "damageMult", mult = 1.3, icon = "moonblade", desc = "x1.3 damage per level (Thunder Peaks)." },
	{ id = "grow13", name = "Storm Pear Grove", branch = "ascend", x = 5, y = 6, parent = "edge13", max = 5, cost = 9e10, growth = 1.9,
		needMap = 13, stat = "w_stormpear", per = 0.4, pct = true, icon = "stormpear", desc = "+{v} Storm Pears (Thunder Peaks)." },
	{ id = "lungs13", name = "Iron Lungs II", branch = "ascend", x = 5, y = 7, parent = "grow13", max = 5, cost = 1.4e11, growth = 2,
		needMap = 13, stat = "maxStamina", per = 4, icon = "heart2", desc = "+{v} max stamina." },
	{ id = "edge14", name = "Ghost Steel", branch = "ascend", x = 6, y = 5, parent = "edge13", max = 10, cost = 1.3e13, growth = 15,
		needMap = 14, stat = "damageMult", mult = 1.3, icon = "spiritblade", desc = "x1.3 damage per level (Ghost Swamp)." },
	{ id = "grow14", name = "Pumpkin Grove", branch = "ascend", x = 6, y = 6, parent = "edge14", max = 5, cost = 4.4e11, growth = 1.9,
		needMap = 14, stat = "w_ghostpumpkin", per = 0.4, pct = true, icon = "ghostpumpkin", desc = "+{v} Ghost Pumpkins (Ghost Swamp)." },
	{ id = "coin14", name = "Royal Press III", branch = "ascend", x = 6, y = 7, parent = "grow14", max = 5, cost = 1.3e14, growth = 40,
		needMap = 14, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	{ id = "edge15", name = "Crystal Edge", branch = "ascend", x = 7, y = 5, parent = "edge14", max = 10, cost = 4.4e13, growth = 15,
		needMap = 15, stat = "damageMult", mult = 1.3, icon = "ancblade", desc = "x1.3 damage per level (Crystal Cave)." },
	{ id = "grow15", name = "Grape Grove", branch = "ascend", x = 7, y = 6, parent = "edge15", max = 5, cost = 2.2e12, growth = 1.9,
		needMap = 15, stat = "w_crystalgrape", per = 0.4, pct = true, icon = "crystalgrape", desc = "+{v} Crystal Grapes (Crystal Cave)." },
	{ id = "harvest15", name = "Seed Harvest II", branch = "ascend", x = 7, y = 7, parent = "grow15", max = 4, cost = 5.5e12, growth = 2.5,
		needMap = 15, stat = "seedBonus", per = 0.15, pct = true, icon = "seed", desc = "Golden fruits appear {v} more often." },
	{ id = "edge16", name = "Sky Steel", branch = "ascend", x = 8, y = 5, parent = "edge15", max = 10, cost = 1.5e14, growth = 15,
		needMap = 16, stat = "damageMult", mult = 1.3, icon = "moonblade", desc = "x1.3 damage per level (Sky Islands)." },
	{ id = "grow16", name = "Cloud Peach Grove", branch = "ascend", x = 8, y = 6, parent = "edge16", max = 5, cost = 1.1e13, growth = 1.9,
		needMap = 16, stat = "w_cloudpeach", per = 0.4, pct = true, icon = "cloudpeach", desc = "+{v} Cloud Peaches (Sky Islands)." },
	{ id = "coin16", name = "Royal Press IV", branch = "ascend", x = 8, y = 7, parent = "grow16", max = 5, cost = 1.5e15, growth = 40,
		needMap = 16, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	{ id = "edge17", name = "Gear Edge", branch = "ascend", x = 9, y = 5, parent = "edge16", max = 10, cost = 5.4e14, growth = 15,
		needMap = 17, stat = "damageMult", mult = 1.3, icon = "spiritblade", desc = "x1.3 damage per level (Clockwork Town)." },
	{ id = "grow17", name = "Brass Pear Grove", branch = "ascend", x = 9, y = 6, parent = "edge17", max = 5, cost = 5.6e13, growth = 1.9,
		needMap = 17, stat = "w_brasspear", per = 0.4, pct = true, icon = "brasspear", desc = "+{v} Brass Pears (Clockwork Town)." },
	{ id = "lungs17", name = "Iron Lungs III", branch = "ascend", x = 9, y = 7, parent = "grow17", max = 5, cost = 8.4e13, growth = 2,
		needMap = 17, stat = "maxStamina", per = 4, icon = "heart2", desc = "+{v} max stamina." },
	{ id = "edge18", name = "Sugar Steel", branch = "ascend", x = 10, y = 5, parent = "edge17", max = 10, cost = 1.9e15, growth = 15,
		needMap = 18, stat = "damageMult", mult = 1.3, icon = "ancblade", desc = "x1.3 damage per level (Candy Land)." },
	{ id = "grow18", name = "Jelly Melon Grove", branch = "ascend", x = 10, y = 6, parent = "edge18", max = 5, cost = 2.8e14, growth = 1.9,
		needMap = 18, stat = "w_jellymelon", per = 0.4, pct = true, icon = "jellymelon", desc = "+{v} Jelly Melons (Candy Land)." },
	{ id = "coin18", name = "Royal Press V", branch = "ascend", x = 10, y = 7, parent = "grow18", max = 5, cost = 1.9e16, growth = 40,
		needMap = 18, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	{ id = "edge19", name = "Void Edge", branch = "ascend", x = 11, y = 5, parent = "edge18", max = 10, cost = 6.6e15, growth = 15,
		needMap = 19, stat = "damageMult", mult = 1.3, icon = "moonblade", desc = "x1.3 damage per level (Abyss Rift)." },
	{ id = "grow19", name = "Rift Fruit Grove", branch = "ascend", x = 11, y = 6, parent = "edge19", max = 5, cost = 1.4e15, growth = 1.9,
		needMap = 19, stat = "w_riftfruit", per = 0.4, pct = true, icon = "riftfruit", desc = "+{v} Rift Fruits (Abyss Rift)." },
	{ id = "harvest19", name = "Seed Harvest III", branch = "ascend", x = 11, y = 7, parent = "grow19", max = 4, cost = 3.5e15, growth = 2.5,
		needMap = 19, stat = "seedBonus", per = 0.15, pct = true, icon = "seed", desc = "Golden fruits appear {v} more often." },
	{ id = "edge20", name = "Solar Steel", branch = "ascend", x = 12, y = 5, parent = "edge19", max = 10, cost = 2.3e16, growth = 15,
		needMap = 20, stat = "damageMult", mult = 1.3, icon = "spiritblade", desc = "x1.3 damage per level (Sun Forge)." },
	{ id = "grow20", name = "Flare Pepper Grove", branch = "ascend", x = 12, y = 6, parent = "edge20", max = 5, cost = 7e15, growth = 1.9,
		needMap = 20, stat = "w_flarepepper", per = 0.4, pct = true, icon = "flarepepper", desc = "+{v} Flare Peppers (Sun Forge)." },
	{ id = "coin20", name = "Royal Press VI", branch = "ascend", x = 12, y = 7, parent = "grow20", max = 5, cost = 2.3e17, growth = 40,
		needMap = 20, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	{ id = "edge21", name = "Aurora Edge", branch = "ascend", x = 13, y = 5, parent = "edge20", max = 10, cost = 8.1e16, growth = 15,
		needMap = 21, stat = "damageMult", mult = 1.3, icon = "ancblade", desc = "x1.3 damage per level (Aurora Throne)." },
	{ id = "grow21", name = "Aurora Fruit Grove", branch = "ascend", x = 13, y = 6, parent = "edge21", max = 5, cost = 3.6e16, growth = 1.9,
		needMap = 21, stat = "w_aurorafruit", per = 0.4, pct = true, icon = "aurorafruit", desc = "+{v} Aurora Fruits (Aurora Throne)." },
	{ id = "lungs21", name = "Iron Lungs IV", branch = "ascend", x = 13, y = 7, parent = "grow21", max = 5, cost = 5.4e16, growth = 2,
		needMap = 21, stat = "maxStamina", per = 4, icon = "heart2", desc = "+{v} max stamina." },
	{ id = "edge22", name = "Infinite Steel", branch = "ascend", x = 14, y = 5, parent = "edge21", max = 10, cost = 2.8e17, growth = 15,
		needMap = 22, stat = "damageMult", mult = 1.3, icon = "moonblade", desc = "x1.3 damage per level (Infinity Garden)." },
	{ id = "grow22", name = "Fruit Grove", branch = "ascend", x = 14, y = 6, parent = "edge22", max = 5, cost = 1.8e17, growth = 1.9,
		needMap = 22, stat = "w_infinityfruit", per = 0.4, pct = true, icon = "infinityfruit", desc = "+{v} Infinity Fruits (Infinity Garden)." },
	{ id = "coin22", name = "Royal Press VII", branch = "ascend", x = 14, y = 7, parent = "grow22", max = 5, cost = 2.8e18, growth = 40,
		needMap = 22, stat = "moneyMult", mult = 1.2, icon = "coin", desc = "x1.2 coins from every bottle per level." },
	-- juice stand: lantern tiers 9-15 (one per even map 10-22)
	{ id = "peg9", name = "Coral Lanterns", branch = "pachinko", x = -8, y = 3, parent = "starlight", parentLevel = 4, max = 8, cost = 1.8e11, growth = 2.1,
		needMap = 10, pegTier = 9, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Coral (+{c} coins per sale)." },
	{ id = "peg10", name = "Amber Lanterns", branch = "pachinko", x = -7, y = 3, parent = "peg9", parentLevel = 4, max = 8, cost = 4.5e12, growth = 2.1,
		needMap = 12, pegTier = 10, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Amber (+{c} coins per sale)." },
	{ id = "peg11", name = "Storm Lanterns", branch = "pachinko", x = -6, y = 3, parent = "peg10", parentLevel = 4, max = 8, cost = 1.1e14, growth = 2.1,
		needMap = 14, pegTier = 11, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Storm (+{c} coins per sale)." },
	{ id = "peg12", name = "Quartz Lanterns", branch = "pachinko", x = -5, y = 3, parent = "peg11", parentLevel = 4, max = 8, cost = 2.8e15, growth = 2.1,
		needMap = 16, pegTier = 12, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Quartz (+{c} coins per sale)." },
	{ id = "peg13", name = "Aurora Lanterns", branch = "pachinko", x = -4, y = 3, parent = "peg12", parentLevel = 4, max = 8, cost = 7e16, growth = 2.1,
		needMap = 18, pegTier = 13, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Aurora (+{c} coins per sale)." },
	{ id = "peg14", name = "Void Lanterns", branch = "pachinko", x = -3, y = 3, parent = "peg13", parentLevel = 4, max = 8, cost = 1.8e18, growth = 2.1,
		needMap = 20, pegTier = 14, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Void (+{c} coins per sale)." },
	{ id = "peg15", name = "Infinity Lanterns", branch = "pachinko", x = -2, y = 3, parent = "peg14", parentLevel = 4, max = 8, cost = 4.4e19, growth = 2.1,
		needMap = 22, pegTier = 15, pegCount = 4, icon = "peg", desc = "Upgrade 4 random lanterns to Infinity (+{c} coins per sale)." },
}
Config.TreeIndex = {}
for _, n in Config.Tree do Config.TreeIndex[n.id] = n end

function Config.nodeCost(node, level: number): number
	local raw = node.cost * node.growth ^ level
	local a, b = Config.EARLY_COST_FROM, Config.EARLY_COST_TO
	local f = raw <= a and 1 or (raw >= b and 0 or 1 - math.log(raw / a) / math.log(b / a))
	return math.floor(raw * (1 + (Config.EARLY_COST - 1) * f) + 0.5) -- stays rising: the fade is slower than the price
end

------------------------------------------------------------------ juice stand (was pachinko)
-- lantern tiers (data still d.pegs): tip coins and colour name for Art ("peg0".."peg15")
Config.PegTiers = {
	[0] = { name = "Wood", coins = 0 },
	[1] = { name = "Silver", coins = 3 },
	[2] = { name = "Gold", coins = 25 },
	[3] = { name = "Ruby", coins = 400 },
	[4] = { name = "Prism", coins = 6000 },
	-- added 2026-12-08 (one tier per late map, ~0.3x that map's average fruit value per hit on the old board)
	[5] = { name = "Jade", coins = 40000 },
	[6] = { name = "Onyx", coins = 175000 },
	[7] = { name = "Sunstone", coins = 1000000 },
	[8] = { name = "Starlight", coins = 5000000 },
	-- tiers 9-15 (2026-12-08), one per even map 10-22
	[9] = { name = "Coral", coins = 2e8 },
	[10] = { name = "Amber", coins = 5e9 },
	[11] = { name = "Storm", coins = 1.3e11 },
	[12] = { name = "Quartz", coins = 3.1e12 },
	[13] = { name = "Aurora", coins = 7.6e13 },
	[14] = { name = "Void", coins = 1.9e15 },
	[15] = { name = "Infinity", coins = 5e16 },
}
Config.Board = {
	x = 96, y = 44, w = 262, h = 196, -- old pachinko board rect (kept as data; the stand layout is in Street.luau)
	rows = 11, cols = 13, -- old staggered peg grid (138 = lantern count)
	pegRadius = 2, bottleRadius = 3,
	bins = { 3, 1.5, 1, 0.5, 0.3, 0.5, 1, 1.5, 3 }, -- multipliers of the 9 customer kinds
	binHeight = 20,
}

-- Better Prices card: at most this many buys (2026-12-09: it compounded x1.25 without a limit)
Config.BETTER_PRICES_MAX = 20
-- vending machine cards (cost in golden seeds); each pick applies once
Config.Vending = {
	{ id = "dup", name = "Twin Lantern", seeds = 3, icon = "dup", desc = "The customer under it brings a friend: one more bottle." },
	{ id = "ref", name = "Gourmet Lantern", seeds = 5, icon = "ref", desc = "Customers under it buy the next unlocked fruit's juice." },
	{ id = "mult", name = "Better Prices", seeds = 4, icon = "bin", desc = "All customers pay +25% of the base price." },
	{ id = "pegs", name = "Lantern Polish", seeds = 2, icon = "peg", desc = "6 random lanterns go up one tier." },
	{ id = "bottles", name = "Juice Crate", seeds = 1, icon = "bottle", desc = "+40 bottles of your best fruit." },
}

------------------------------------------------------------------ run cards (power star draft, last for the run)
Config.Cards = {
	{ id = "double", name = "DOUBLE STRIKE", icon = "sword2", desc = "+8% double strike chance.", stat = "doubleStrike", add = 0.08 },
	{ id = "loot", name = "LOOT FRUIT", icon = "basket", desc = "+10% chance for 2x fruit.", stat = "lootDouble", add = 0.10 },
	{ id = "armor", name = "ARMOR", icon = "shield", desc = "Stamina stops draining for 6 sec.", timed = "armor", time = 6 },
	{ id = "big", name = "BIG STRIKE", icon = "area", desc = "+50% slice area for 10 sec.", timed = "big", time = 10 },
	{ id = "rage", name = "RAGE", icon = "skull", desc = "+40% attack speed, +30% damage for 10 sec.", timed = "rage", time = 10 },
	{ id = "fruitful", name = "FRUITFUL", icon = "tree", desc = "+6% chance to spawn a fruit on hit.", stat = "fruitOnHit", add = 0.06 },
	{ id = "magnet", name = "MAGNET", icon = "magnet", desc = "A magnet pulls fruits for 6 sec.", spawn = "magnet" },
	{ id = "seed", name = "GOLDEN SEED", icon = "seed", desc = "+1% golden seed chance.", stat = "goldenSeedChance", add = 0.01 },
	{ id = "wind", name = "SECOND WIND", icon = "heart", desc = "+6% chance a swing gives back 1 stamina.", stat = "staminaOnHit", add = 0.06 },
	{ id = "muscle", name = "MUSCLE MEMORY", icon = "sword", desc = "Every hit adds +0.3% damage.", stat = "muscle", add = 0.003 },
	{ id = "far", name = "FAR STRIKE", icon = "arrow", desc = "Far from you = up to +40% damage.", stat = "farStrike", add = 0.4 },
	{ id = "study", name = "XP BOOST", icon = "star", desc = "+30% XP this run.", stat = "xp", add = 0.3 },
	-- added 2026-12-08
	{ id = "crit", name = "CRITICAL", icon = "crit", desc = "+10% critical hit chance.", stat = "critChance", add = 0.10 },
	{ id = "bosshunt", name = "BOSS HUNTER", icon = "bossdmg", desc = "+60% damage to big fruits.", stat = "bossDamage", add = 0.6 },
	{ id = "execute", name = "EXECUTIONER", icon = "execute", desc = "Fruits below 30% HP take +60% damage.", stat = "execute", add = 0.6 },
	{ id = "chain", name = "CHAIN SLASH", icon = "chain", desc = "+15% chance a slash jumps to another fruit.", stat = "chain", add = 0.15 },
	{ id = "thunder", name = "THUNDER", icon = "bolt", desc = "Every 4 sec lightning strikes 3 fruits (3x damage).", stat = "thunder", add = 1 },
	{ id = "frostaura", name = "FROST AURA", icon = "frost", desc = "Fruits near you are 50% slower, take +20% damage.", stat = "frostAura", add = 1 },
	{ id = "berserk", name = "BERSERK", icon = "skull", desc = "Up to +80% damage as stamina runs low.", stat = "berserk", add = 0.8 },
	{ id = "giant", name = "GIANT HUNTER", icon = "giant", desc = "+6% chance for giant fruits.", stat = "giantChance", add = 0.06 },
}

------------------------------------------------------------------ blades (2026-12-08)
-- The first win over a map's big fruit gives that map's blade (data.blades[id] = true). One blade is equipped
-- (data.blade). Blade = damage multiplier (applies to everything that scales with s.damage) + one perk stat.
Config.Blades = {
	{ id = "bamboo", name = "Bamboo Blade", map = 0, mult = 1, desc = "Your first blade.", icon = "blade_bamboo" },
	{ id = "meadow", name = "Meadow Edge", map = 1, mult = 1.3, perk = "lootDouble", add = 0.05, desc = "x1.3 damage, +5% chance for 2x fruit.", icon = "blade_meadow" },
	{ id = "frost", name = "Frost Fang", map = 2, mult = 1.6, perk = "doubleStrike", add = 0.08, desc = "x1.6 damage, +8% double strike.", icon = "blade_frost" },
	{ id = "ember", name = "Ember Katana", map = 3, mult = 2, perk = "critChance", add = 0.1, desc = "x2 damage, +10% critical chance.", icon = "blade_ember" },
	{ id = "sakura", name = "Sakura Blade", map = 4, mult = 2.5, perk = "staminaOnHit", add = 0.06, desc = "x2.5 damage, +6% Second Wind.", icon = "blade_sakura" },
	{ id = "lunar", name = "Lunar Edge", map = 5, mult = 3.2, perk = "critDamage", add = 1, desc = "x3.2 damage, critical hits +x1.", icon = "blade_lunar" },
	{ id = "nebula", name = "Nebula Blade", map = 6, mult = 4, perk = "muscle", add = 0.002, desc = "x4 damage, +0.2% damage per hit.", icon = "blade_nebula" },
	{ id = "spirit", name = "Spirit Katana", map = 7, mult = 5, perk = "bossDamage", add = 0.3, desc = "x5 damage, +30% damage to big fruits.", icon = "blade_spirit" },
	{ id = "crown", name = "Crown Blade", map = 8, mult = 6.5, perk = "valueBonus", add = 0.2, desc = "x6.5 damage, +20% coins from bottles.", icon = "blade_crown" },
	-- maps 9-22 (2026-12-08): x1.3 per map
	{ id = "jadecut", name = "Jade Cutter", map = 9, mult = 8.5, perk = "lootDouble", add = 0.06, desc = "x8.5 damage, +6% chance for 2x fruit.", icon = "blade_jadecut" },
	{ id = "dune", name = "Dune Saber", map = 10, mult = 11, perk = "doubleStrike", add = 0.08, desc = "x11 damage, +8% double strike.", icon = "blade_dune" },
	{ id = "tide", name = "Tide Fang", map = 11, mult = 14.3, perk = "critChance", add = 0.08, desc = "x14.3 damage, +8% critical chance.", icon = "blade_tide" },
	{ id = "spore", name = "Spore Katana", map = 12, mult = 18.6, perk = "staminaOnHit", add = 0.05, desc = "x18.6 damage, +5% Second Wind.", icon = "blade_spore" },
	{ id = "thunder", name = "Thunder Edge", map = 13, mult = 24, perk = "critDamage", add = 1, desc = "x24 damage, critical hits +x1.", icon = "blade_thunder" },
	{ id = "wraith", name = "Wraith Blade", map = 14, mult = 31, perk = "bossDamage", add = 0.4, desc = "x31 damage, +40% damage to big fruits.", icon = "blade_wraith" },
	{ id = "geode", name = "Geode Katana", map = 15, mult = 41, perk = "valueBonus", add = 0.25, desc = "x41 damage, +25% coins from bottles.", icon = "blade_geode" },
	{ id = "zephyr", name = "Zephyr Edge", map = 16, mult = 53, perk = "lootDouble", add = 0.12, desc = "x53 damage, +12% chance for 2x fruit.", icon = "blade_zephyr" },
	{ id = "cog", name = "Cog Blade", map = 17, mult = 69, perk = "doubleStrike", add = 0.16, desc = "x69 damage, +16% double strike.", icon = "blade_cog" },
	{ id = "sugar", name = "Sugar Saber", map = 18, mult = 90, perk = "critChance", add = 0.16, desc = "x90 damage, +16% critical chance.", icon = "blade_sugar" },
	{ id = "void", name = "Void Katana", map = 19, mult = 116, perk = "staminaOnHit", add = 0.1, desc = "x116 damage, +10% Second Wind.", icon = "blade_void" },
	{ id = "solar", name = "Solar Blade", map = 20, mult = 151, perk = "critDamage", add = 2, desc = "x151 damage, critical hits +x2.", icon = "blade_solar" },
	{ id = "aurora", name = "Aurora Katana", map = 21, mult = 197, perk = "bossDamage", add = 0.8, desc = "x197 damage, +80% damage to big fruits.", icon = "blade_aurora" },
	{ id = "infinity", name = "Infinity Edge", map = 22, mult = 256, perk = "valueBonus", add = 0.5, desc = "x256 damage, +50% coins from bottles.", icon = "blade_infinity" },
}
Config.BladeIndex = {}
for _, b in Config.Blades do Config.BladeIndex[b.id] = b end
function Config.bladeForMap(map: number)
	for _, b in Config.Blades do if b.map == map then return b end end
	return nil
end

Config.CRIT_BASE = 2.5 -- critical hit multiplier before Deadly Crits

------------------------------------------------------------------ derived stats
-- stats(data, run?) -> table. data.tree = { [nodeId] = level }; run = { cards = { [stat] = add }, ... }
-- premium (optional): ctx.premium state from the server (passes, boosts, club) -> Premium.apply
function Config.stats(data, run, premium)
	local s = {}
	for k, v in Config.Base do s[k] = v end
	s.attackSpeed, s.area, s.spawnRate, s.xp, s.moneyBonus, s.machineSpeed, s.bottleSpeed = 0, 0, 0, 0, 0, 0, 0
	s.staminaOnHit, s.doubleStrike, s.lootDouble, s.lastStand, s.fruitSlow, s.recycle = 0, 0, 0, 0, 0, 0
	s.fruitOnHit, s.muscle, s.farStrike = 0, 0, 0
	s.rerolls, s.clones, s.spouts = 0, 0, 1
	s.powerStar, s.clone, s.idle, s.vendor, s.shuriken, s.bomb, s.magnet, s.dragon = 0, 0, 0, 0, 0, 0, 0, 0
	s.bombRadiusPct = 0
	-- late game (2026-12-08)
	s.damagePct, s.damageMult, s.critChance, s.critDamage, s.bossDamage, s.execute = 0, 1, 0, 0, 0, 0
	s.chain, s.flurry, s.cloneDamage, s.valueBonus, s.giantChance, s.frenzy, s.seedDouble = 0, 0, 0, 0, 0, 0, 0
	s.lightning, s.lightningChains, s.frost, s.dragonDamage, s.shurikenPct, s.bombPct = 0, 4, 0, 0, 0, 0
	s.thunder, s.frostAura, s.berserk = 0, 0, 0 -- run cards
	s.staminaOnHitAmount, s.armorTime, s.rageDamage, s.cloneRush, s.dragonSize, s.shurikenZap, s.seedBonus = 0, 0, 0, 0, 0, 0, 0
	s.moneyMult = 1 -- Royal Press nodes (maps 9-22)
	local tree = data.tree or {}
	for _, n in Config.Tree do
		local lv = tree[n.id] or 0
		if lv > 0 and n.mult then
			s[n.stat] = (s[n.stat] or 1) * n.mult ^ lv
		elseif lv > 0 and n.stat then
			if n.stat == "bombRadius" then
				s.bombRadiusPct += n.per * lv
			else
				s[n.stat] = (s[n.stat] or 0) + n.per * lv
			end
		end
	end
	require(script.Parent.Premium).apply(s, premium)
	if s.clone > 0 then s.clones += 1 end
	if run and run.cards then
		for stat, add in run.cards do s[stat] = (s[stat] or 0) + add end
	end
	-- final numbers
	-- slash damage = (1 + Sharp Edge) * (1 + Tempered Steel %) * multipliers (Ancestral / Moon / Spirit).
	-- Hunt applies per hit: crit (critChance, x(CRIT_BASE + critDamage)), bossDamage, execute, rage, last stand, ...
	-- equipped blade (Config.Blades, won from bosses): damage multiplier + one perk stat
	local blade = Config.BladeIndex[data.blade or "bamboo"]
	if blade and (blade.id == "bamboo" or (data.blades or {})[blade.id]) then
		s.damageMult *= blade.mult
		if blade.perk then s[blade.perk] = (s[blade.perk] or 0) + blade.add end
	end
	-- rebirth (2026-12-08): permanent coin and damage multipliers, Config.rebirthMults
	local rbCoins, rbDamage = Config.rebirthMults(data.rebirths or 0)
	s.rebirthCoins, s.rebirthDamage = rbCoins, rbDamage
	s.damageMult *= rbDamage
	s.damage = s.damage * (1 + s.damagePct) * s.damageMult
	s.goldenSeedChance = s.goldenSeedChance * (1 + s.seedBonus)
	s.critMult = Config.CRIT_BASE + s.critDamage
	s.shurikenDamage = s.damage * (1 + s.shurikenPct)
	s.bombDamage = s.damage * 3 * (1 + s.bombPct)
	s.moneyBonus = (1 + s.moneyBonus) * (1 + s.valueBonus) * s.moneyMult * rbCoins - 1
	s.attackCooldown = Config.Base.attackCooldown / (1 + s.attackSpeed)
	s.attackRadius = Config.Base.attackRadius * (1 + s.area)
	s.spawnInterval = Config.Base.spawnInterval / (1 + s.spawnRate)
	s.bombRadius = Config.Base.bombRadius * (1 + s.bombRadiusPct)
	s.machineRate = Config.Base.machineRate * (1 + s.machineSpeed) * s.machineMult
	s.bottleGravity = Config.Base.bottleGravity * (1 + s.bottleSpeed)
	return s
end

-- unlocked fruit ids for a map given the tree (map pool fruits that are gated need their node)
-- map 1 fruits that show up before their tree node (2026-12-09: the first hunts were apples only), weight factor
Config.FREE_START = { cherry = 0.4 }
function Config.fruitWeights(mapIndex: number, data, stats)
	local map = Config.Maps[mapIndex]
	local tree = data.tree or {}
	local gate = {}
	for _, n in Config.Tree do
		if n.unlock then gate[n.unlock] = n.id end
	end
	local out = {}
	for id, w in map.pool do
		local node = gate[id]
		-- gates only apply on the first map; later maps have their own pool open
		if mapIndex > 1 or not node or (tree[node] or 0) > 0 then
			out[id] = w * (1 + (stats["w_" .. id] or 0))
		elseif Config.FREE_START[id] then
			out[id] = w * Config.FREE_START[id] -- open from the first hunt, Cherry Grove brings it to full weight
		end
	end
	return out
end

------------------------------------------------------------------ save data
Config.SAVE_VERSION = 1
function Config.newData()
	return {
		v = Config.SAVE_VERSION,
		money = 0,
		seeds = 0,
		stock = {}, -- [fruitId] = count waiting for the juicer
		tree = { root = 1 },
		pegs = {}, -- lanterns: [index] = { tier = n, kind = "dup"|"ref"|"bomb"|nil } (twin / gourmet / firework)
		bins = nil, -- customer kind multipliers (nil = Config.Board.bins)
		recycleBin = nil, -- customer kind index of the bottle collector
		map = 1,
		unlocked = 1,
		bosses = {}, -- [mapIndex] = true
		quota = {}, -- [tostring(mapIndex)] = boss quota filled so far (kept between hunts until the boss falls)
		bossLeft = {}, -- [tostring(mapIndex)] = HP fraction of a boss that got away
		runs = 0,
		best = 0,
		lastSeen = 0, -- os.time() when last in the shop (for Night Shift idle)
		earned = 0, -- all coins ever earned (leaderboard)
		settings = { pc = "cursor", touch = "cursor", pad = "move" }, -- control scheme per device
		daily = { day = 0, streak = 0 }, -- server-owned: last claimed UTC day number and streak (1..7)
		cosmetics = {}, -- [slot] = equipped skin id (ownership is server-side: ctx.premium.owned)
		autoHunt = false, -- AUTO HUNT pass toggle
		-- incomeRate (nil until measured): coins per minute, running average (Game.client); COIN PACK and daily use it
		-- standRate (nil until the first sales): coins the stand pays per coin of bottle value, Night Shift pays at it
		appliedGrants = {}, -- [tostring(gid)] = true: Robux coin/seed packs already added (kept by New Game)
		counters = {}, -- quest counters, see Config.Quests (Hunt adds to them)
		quests = {}, -- [questId] = true when the reward was claimed
		blades = {}, -- [bladeId] = true, won from bosses (Config.Blades)
		blade = "bamboo", -- equipped blade
		rebirths = 0, -- Config.Rebirth
		tut = 1, -- first-session tutorial step (Tutorial.luau; 99 = done)
		ctlAsked = {}, -- [device] = true once the first-launch control picker was answered (Settings:showFirst)
		rbOffer = nil, -- rebirth count whose "REBIRTH READY!" offer was already shown (Shop)
	}
end

-- coin pack size: about 10 minutes of income, grows with progress
-- the old coin pack size; quest rewards stay on it
function Config.coinBase(data): number
	local map = Config.Maps[math.clamp(data.unlocked or 1, 1, #Config.Maps)]
	local byMap = (map.reward or 0) * 0.75
	local byEarned = (tonumber(data.earned) or 0) * 0.05
	return math.max(1000, math.floor(math.max(byMap, byEarned)))
end

-- coins a minute this player really earns: data.incomeRate, a running average kept by Game.client (hunt + stand
-- cycle). The save is client-written, so it is capped at all coins ever earned per minute (income grows ~x10 a map,
-- so a real player's minute is ~0.3-1x of the lifetime total).
function Config.incomePerMin(data): number
	local r = tonumber(data.incomeRate) or 0
	if r ~= r or r <= 0 then return 0 end
	local earned = tonumber(data.earned) or 0
	return math.min(r, math.max(100, earned))
end

-- COIN PACK (Robux) = "about 10 minutes of income" (2026-12-09: it gave ~40 s of a real player's income)
Config.COIN_PACK_MIN = 10
function Config.coinPack(data): number
	return math.max(Config.coinBase(data), math.floor(Config.incomePerMin(data) * Config.COIN_PACK_MIN))
end

-- control schemes: "cursor" = samurai follows the cursor / finger / gamepad cursor and slashes at it;
-- "move" = WASD / on-screen joystick / left stick walks the samurai, it aims and slashes by itself.
function Config.defaultScheme(device: string): string
	return if device == "pad" then "move" else "cursor"
end

-- daily reward: 7-day streak, coins scale with the best unlocked map's boss reward
Config.Daily = {
	seeds = { 1, 1, 2, 2, 3, 3, 6 },
	coinK = { 0.05, 0.08, 0.1, 0.15, 0.2, 0.25, 0.5 },
	-- 2026-12-09: the map-based coins were 0.1-4% of one hunt by map 6; now also minutes of the player's real income
	minutes = { 1, 1.5, 2, 3, 4, 5, 10 },
	minCoins = 100,
}
function Config.dailyReward(data, streakDay: number)
	local d = Config.Daily
	local map = Config.Maps[math.clamp(data.unlocked or 1, 1, #Config.Maps)]
	local coins = math.max(d.minCoins, math.floor((map.reward or 0) * d.coinK[streakDay]),
		math.floor(Config.incomePerMin(data) * d.minutes[streakDay]))
	return coins, d.seeds[streakDay]
end

------------------------------------------------------------------ quests (2026-12-08)
-- kind: "count" -> data.counters[key]; "runs" -> data.runs; "earned" -> data.earned; "map" -> data.unlocked;
-- "tree" -> sum of all tree levels. Reward: seeds + coins = floor(Config.coinPack(data) * coinK) at claim time.
-- Hunt adds to data.counters: kills (fruits sliced), hits (slashes that landed), bosses (big fruits beaten),
-- crits, giants (giant fruits sliced), items (tool items used), stars (power stars sliced), seeds (golden seeds found).
-- Seeds stay small (server save caps seed growth, CONTRACT "Monetization").
Config.Quests = {}
local function quest(id, name, kind, key, goals, seeds, coinK)
	for i, g in goals do
		table.insert(Config.Quests, { id = id .. i, group = id, tier = i, name = name, kind = kind, key = key, goal = g,
			seeds = seeds[i] or seeds[#seeds], coinK = coinK[i] or coinK[#coinK] })
	end
end
quest("kills", "SLICE {g} FRUITS", "count", "kills", { 100, 1000, 10000, 100000, 1000000 }, { 1, 2, 3, 4, 6 }, { 0.2, 0.4, 0.6, 0.8, 1 })
quest("hits", "LAND {g} SLASHES", "count", "hits", { 500, 5000, 50000, 500000 }, { 1, 2, 3, 5 }, { 0.2, 0.4, 0.6, 1 })
quest("bosses", "BEAT {g} BIG FRUITS", "count", "bosses", { 1, 5, 25, 100 }, { 1, 2, 4, 6 }, { 0.3, 0.5, 0.8, 1 })
quest("crits", "LAND {g} CRITICAL HITS", "count", "crits", { 100, 2000, 50000 }, { 1, 3, 5 }, { 0.3, 0.6, 1 })
quest("giants", "SLICE {g} GIANT FRUITS", "count", "giants", { 10, 100, 1000 }, { 1, 3, 5 }, { 0.3, 0.6, 1 })
quest("items", "USE {g} TOOLS", "count", "items", { 25, 250, 2500 }, { 1, 2, 4 }, { 0.2, 0.5, 0.8 })
quest("stars", "SLICE {g} POWER STARS", "count", "stars", { 10, 100, 1000 }, { 1, 2, 4 }, { 0.2, 0.5, 0.8 })
quest("seedsq", "FIND {g} GOLDEN SEEDS", "count", "seeds", { 10, 100, 1000 }, { 1, 3, 5 }, { 0.2, 0.5, 1 })
quest("runs", "GO ON {g} HUNTS", "runs", nil, { 10, 50, 250, 1000 }, { 1, 2, 3, 5 }, { 0.2, 0.4, 0.6, 1 })
quest("earn", "EARN {g} COINS", "earned", nil, { 10000, 1000000, 100000000, 10000000000, 1000000000000,
	1e14, 1e16, 1e18, 1e20 }, { 1, 2, 3, 4, 6, 6, 7, 8, 10 }, { 0.3, 0.5, 0.7, 0.9, 1, 1, 1, 1, 1 })
quest("maps", "OPEN MAP {g}", "map", nil, { 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 18, 20, 22 }, { 2, 2, 3, 3, 4, 5, 6, 6, 6, 7, 7, 8, 8, 10 },
	{ 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 1, 1, 1, 1, 1, 1, 1, 1 })
quest("rebirths", "REBIRTH {g} TIMES", "rebirths", nil, { 1, 2, 3, 5, 8, 12 }, { 3, 4, 5, 6, 8, 10 }, { 0.5, 0.6, 0.7, 0.8, 0.9, 1 })
quest("tree", "BUY {g} UPGRADES", "tree", nil, { 25, 75, 150, 250, 400, 600 }, { 1, 2, 3, 5, 6, 8 }, { 0.3, 0.5, 0.7, 1, 1, 1 })

function Config.questProgress(data, q): number
	if q.kind == "count" then return tonumber((data.counters or {})[q.key]) or 0 end
	if q.kind == "runs" then return data.runs or 0 end
	if q.kind == "earned" then return tonumber(data.earned) or 0 end
	if q.kind == "map" then return math.max(data.unlocked or 1, data.bestMap or 1) end
	if q.kind == "rebirths" then return data.rebirths or 0 end
	if q.kind == "tree" then
		local n = 0
		for id, lv in data.tree or {} do if id ~= "root" then n += lv end end
		return n
	end
	return 0
end

function Config.questReward(data, q): (number, number)
	return math.floor(Config.coinBase(data) * q.coinK), q.seeds
end

------------------------------------------------------------------ rebirth (2026-12-08)
-- User: "добавь возможность перерождения с множителем золота и урона". Rebirth n -> n+1 needs the big fruit of map
-- needMap(n) = min(4 + 2n, #Maps) beaten in this life. Each rebirth: +100% coins and +50% damage, forever.
-- Reset: coins, fruit stock, tree, lanterns/customers (pegs/bins), maps and bosses. Kept: golden seeds, blades, quests, skins, daily, records.
Config.Rebirth = { firstMap = 4, stepMap = 2, coins = 1.0, damage = 0.5 }
function Config.rebirthNeed(n: number): number
	return math.min(Config.Rebirth.firstMap + Config.Rebirth.stepMap * n, #Config.Maps)
end
function Config.rebirthMults(n: number): (number, number)
	n = math.max(0, n or 0)
	return 1 + Config.Rebirth.coins * n, 1 + Config.Rebirth.damage * n
end
function Config.canRebirth(data): boolean
	local need = Config.rebirthNeed(data.rebirths or 0)
	local b = data.bosses or {}
	return b[need] == true or b[tostring(need)] == true
end
-- applies the rebirth to the save in place; returns false when not allowed
function Config.doRebirth(data): boolean
	if not Config.canRebirth(data) then return false end
	data.bestMap = math.max(data.bestMap or 1, data.unlocked or 1)
	data.rebirths = (data.rebirths or 0) + 1
	data.money = 0
	data.stock = {}
	data.tree = { root = 1 }
	data.pegs = {}
	data.bins = nil
	data.recycleBin = nil
	data.map = 1
	data.unlocked = 1
	data.bosses = {}
	data.quota, data.bossLeft = {}, {}
	data.standRate = nil -- lanterns were reset: Night Shift re-learns what the stand pays
	return true
end

return Config
