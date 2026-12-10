--!native
-- Shop scene: juice machine -> bottles -> juice stand street (customers buy, the samurai throws) -> coins.
-- Hosts the skill tree, map panel and seed vendor. Street art: Street.luau. Flow: CONTRACT "Juice stand replaces the
-- pachinko board (2026-12-08)". Saves keep the old names: d.pegs = lanterns, d.bins = customer kind multipliers,
-- d.recycleBin = the collector kind.
local Canvas = require(script.Parent.Parent.Canvas)
local Config = require(script.Parent.Parent.Config)
local Art = require(script.Parent.Parent.Art)
local Funnels = require(script.Parent.Parent.Funnels)
local Fx = require(script.Parent.Parent.Fx)
local Font = require(script.Parent.Parent.Font)
local Street = require(script.Parent.Parent.Street)

local okSprites, Sprites = pcall(function() return require(script.Parent.Parent.Sprites) end)
local okTree, TreeMod = pcall(function() return require(script.Parent.Parent.Tree) end)
local okMap, MapMod = pcall(function() return require(script.Parent.Parent.MapPanel) end)
if not okTree then TreeMod = nil end
if not okMap then MapMod = nil end
local Overlay = require(script.Parent.Parent.Overlay)
local Daily = require(script.Parent.Parent.Daily)
local Leaderboard = require(script.Parent.Parent.Leaderboard)
local Settings = require(script.Parent.Parent.Settings)
local Quests = require(script.Parent.Parent.Quests)
local Blades = require(script.Parent.Parent.Blades)
local Rebirth = require(script.Parent.Parent.Rebirth)
local Store = require(script.Parent.Parent.Store)
local Premium = require(script.Parent.Parent.Premium)
local Tutorial = require(script.Parent.Parent.Tutorial)
local PadNav = require(script.Parent.Parent.PadNav)

local Shop = {}
Shop.__index = Shop

local W, H = Canvas.W, Canvas.H
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix, rgb = Canvas.hex, Canvas.mix, Canvas.rgb
local floor, max, min, abs, sqrt, sin, cos, random = math.floor, math.max, math.min, math.abs, math.sqrt, math.sin, math.cos, math.random
local bread, bwrite = buffer.readu32, buffer.writeu32

local function hasSprite(name: string): boolean
	return okSprites and type(Sprites) == "table" and Sprites.sprites and Sprites.sprites[name] ~= nil
end

------------------------------------------------------------------ layout
-- old board rect: UI placement only (toasts, rebirth banner, boost chips)
local B = Config.Board
local BX, BY, BW, BH = B.x, B.y, B.w, B.h

-- juice stand street (Street.luau)
local NPEG = Street.NLANT -- 138 lanterns = d.pegs
local NSPOT = Street.NSPOT
local GY, LANE_GY = Street.GY, Street.LANE_GY
local SIX0, SIY0, SIX1, SIY1 = Street.IX0, Street.IY0, Street.IX1, Street.IY1
local STALL_X = Street.STALL_X
local HAND_X, HAND_Y = Street.HAND[1], Street.HAND[2]
local CT = Street.COUNTER
local SLOT_W = Street.SLOT_W
local START_X = 72 -- walk-ins start left of the frame (the frame clips them)
local EXIT_X = 48
local WALK_SPEED, LEAVE_SPEED = 90, 92
local THROW_CYCLE = 0.32 -- s per throw (wind-up + follow-through) at Config.Base.bottleGravity
local BATCH_MAX = 6 -- bottles per release
local MAXQ = 18 -- ready queue length before new bottles merge into queued ones
local COUNTER_SHOW = 6 -- bottles drawn standing on the counter
local HOP_MAX = 40 -- bottles hopping onto the counter at once (more merge into the newest hop)
-- customer kinds (contract): spawn weights measured from the old board (edge bins most)
local KIND_W = { 0.1455, 0.086, 0.110, 0.0865, 0.145, 0.0865, 0.110, 0.086, 0.1455 }
local TIP_HITS = 8.2 -- paid peg hits per bottle on the old board
local GOURMET_P, TWIN_P = 0.45, 0.45
local TWIN_CD, FIREWORK_CD = 1, 4
local FIREWORK_R = 20
local BIN_KEYS = { "bin_0", "bin_1", "bin_2", "bin_3", "bin_4" } -- catch sound key per richness bucket

-- lanterns within FIREWORK_R px of each lantern (static geometry, itself included)
local NEAR = {}
for i = 1, NPEG do
	local xi, yi = Street.lanternPos(i)
	local list = {}
	for j = 1, NPEG do
		local xj, yj = Street.lanternPos(j)
		if (xi - xj) ^ 2 + (yi - yj) ^ 2 <= FIREWORK_R * FIREWORK_R then table.insert(list, j) end
	end
	NEAR[i] = list
end

-- machine (sprite 104x170; local coords from the art sheet)
local MX, MY = 362, 34
local MW, MH = 104, 170
local SPOUTS = { { 1, 56 }, { 1, 72 }, { 1, 86 } } -- local exit points (extra spouts are drawn as pipe stubs)
-- hopper pile slots (local), bottom row first; bowl narrows downward
local PILE = {}
do
	local rowsDef = { { 27, 6 }, { 21, 7 }, { 15, 8 }, { 9, 9 } }
	for _, rd in rowsDef do
		local y, n = rd[1], rd[2]
		local order = {}
		for i = 1, n do order[i] = i end
		table.sort(order, function(a, b) return abs(a - (n + 1) / 2) < abs(b - (n + 1) / 2) end)
		for _, i in order do
			table.insert(PILE, { 52 + (i - (n + 1) / 2) * 8, y })
		end
	end
end
local MAX_PILE = #PILE

-- left column / buttons. Column top = coin/seed counters + stock shelf (shifted down by ctx.safe.y on phones),
-- then the STAND / UPGRADES tabs (the first one said SHOP until 2026-12-09: players mixed it up with STORE) stacked full width above the map name. y of the tabs is set by Shop:layout().
local COL_X, COL_W = 4, 86
local R_SHOP = { COL_X, 127, COL_W, 24 }
local R_UPG = { COL_X, 153, COL_W, 24 }
local R_VEND = { 8, 196, 34, 52 }
local R_MAP = { 46, 206, 42, 40 } -- big map icon (36x30) right of the vending machine
local R_HUNT = { 362, 204, 113, 24 }
-- quests / blades / rebirth: three big icon buttons under GO HUNT (3 x 37 + 2 x 1 = 113 wide, 36 tall);
-- daily / leaderboard / settings: three more above the juice machine (37 x 28, the top-right wall strip, never under
-- ctx.safe). 2026-12-08, user: one row of six 18 x 26 icons was too small to tap on a phone ("кнопки побольше").
local ROW_W, ROW_GAP = 37, 1
local function rowRect(k: number) return { R_HUNT[1] + (k - 1) * (ROW_W + ROW_GAP), 231, ROW_W, 36 } end
local function topRect(k: number) return { R_HUNT[1] + (k - 1) * (ROW_W + ROW_GAP), 3, ROW_W, 28 } end
local R_QUEST = rowRect(1)
local R_BLADES = rowRect(2)
local R_REBIRTH = rowRect(3)
local R_DAILY = topRect(1)
local R_BOARD = topRect(2)
local R_SET = topRect(3)
-- big gold STORE button + active boost chips: the free wall strip above the board (never under ctx.safe: x >= 96)
local R_STORE = { 264, 5, 94, 28 }
-- NIGHT SHIFT+ pass button left of STORE (2026-12-08, user: "добавь кнопку ... чтобы было видно")
local R_NIGHT = { 166, 5, 94, 28 }
local NIGHT_COL = hex(0x3A3A78)
-- vending overlay: "GET SEEDS" under the panel when the player can't afford a card
local R_GETSEEDS = { 0, 0, 140, 24 }

-- vending overlay
local CARD_W, CARD_H, CARD_GAP = 90, 134, 6
local VP_W = CARD_W * 3 + CARD_GAP * 2 + 12
local VP = { floor((W - VP_W) / 2), 47, VP_W, CARD_H + 42 }
local R_VCLOSE = { VP[1] + VP[3] - 25, VP[2] + 4, 20, 20 }
R_GETSEEDS[1], R_GETSEEDS[2] = floor((W - R_GETSEEDS[3]) / 2), VP[2] + VP[4] + 5
local STORE_COL = hex(0xF2A81E)
local CLOVER_G, CLOVER_L = hex(0x4CC85A), hex(0xC8FFB0)

local CAP = 400
-- highest peg tier in Config.PegTiers (0 Wood .. 15 Infinity); sprites "peg0".."peg<MAX_TIER>"
local MAX_TIER = 0
for t in Config.PegTiers do MAX_TIER = max(MAX_TIER, t) end
local PURPLE = hex(Config.BranchColors.ascend or 0xB07AF0)
local WOOD = hex(0x7A4E2E)
local WOOD_ON = hex(0xA8703E)
local GOLD = hex(0xFFD23A)
local PALE = hex(0xFFF2A0)
local GREEN = hex(0x5CC84A)
local RED = hex(0xE8483A)
local HUNT_COL = hex(0xF58A3A)

local COIN_W = Art.get("coin").w
local OPT_C = { center = true }
local OPT_CF = { center = true, flash = WHITE }
local OPT_C2 = { center = true, scale = 2 }
local OPT_C2F = { center = true, scale = 2, flash = WHITE }
local OPT_F = { flash = WHITE }
local OPT_S2 = { scale = 2 }
local NOKEYS = {}

-- x for a floating label centred on x, kept inside the street (left of the stall) so it never runs into the left column
local function labelX(x: number, str: string, big: boolean?): number
	local hw = floor(Canvas.textWidth(str, 1, not big) / 2) + 2
	-- + 6: a word over spot 1 must not read as part of the map name in the left column (same row, 3 px frame between)
	return math.clamp(floor(x), SIX0 + hw + 6, STALL_X - hw)
end

local function hit(r, x, y): boolean
	return x >= r[1] and y >= r[2] and x < r[1] + r[3] and y < r[2] + r[4]
end

local function shuffle(t)
	for i = #t, 2, -1 do
		local j = random(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end


-- pre-rotated bottle sprites per fruit (16 steps), drawn without per-pixel trig
local rotCache = {} -- [skin] = { [fruit] = { [step] = sprite } }
local function bottleSprite(juice: number, skin: string)
	if skin ~= "default" and Art.bottleSkin then
		local ok, s = pcall(Art.bottleSkin, juice, skin)
		if ok and s then return s end
	end
	return Art.bottle(juice)
end
local function rotSprite(s, step: number)
	local rot = step * math.pi / 8
	local cs, sn = cos(rot), sin(rot)
	local w, h = s.w, s.h
	local hw, hh = w / 2, h / 2
	local rad = floor(sqrt(hw * hw + hh * hh)) + 1
	local size = rad * 2 + 1
	local px = buffer.create(size * size * 4)
	for dy = -rad, rad do
		for dx = -rad, rad do
			local u = (dx + 0.5) * cs + (dy + 0.5) * sn
			local v = -(dx + 0.5) * sn + (dy + 0.5) * cs
			local sx, sy = floor(u + hw), floor(v + hh)
			if sx >= 0 and sx < w and sy >= 0 and sy < h then
				local p = bread(s.px, (sy * w + sx) * 4)
				if p ~= 0 then bwrite(px, ((dy + rad) * size + dx + rad) * 4, p) end
			end
		end
	end
	return { w = size, h = size, px = px, rad = rad }
end
local function bottleRot(fi: number, rot: number, skin: string)
	local step = floor(rot / (math.pi / 8) + 0.5) % 16
	local bySkin = rotCache[skin]
	if not bySkin then
		bySkin = {}
		rotCache[skin] = bySkin
	end
	local list = bySkin[fi]
	if not list then
		list = {}
		bySkin[fi] = list
	end
	local s = list[step + 1]
	if not s then
		s = rotSprite(bottleSprite(Config.Fruits[fi].juice, skin), step)
		list[step + 1] = s
	end
	return s
end

-- upright bottle sprites (counter, held by customers, the samurai's wind-up)
local plainCache = {} -- [skin] = { [fruit] = sprite }
local function plainBottle(fi: number, skin: string)
	local bySkin = plainCache[skin]
	if not bySkin then
		bySkin = {}
		plainCache[skin] = bySkin
	end
	local s = bySkin[fi]
	if not s then
		s = bottleSprite(Config.Fruits[fi].juice, skin)
		bySkin[fi] = s
	end
	return s
end

------------------------------------------------------------------ static background (wall + street) baked once per theme
local function wallBuffer(theme: string)
	if theme ~= "default" then
		local ok, b = pcall(Art.wall, theme)
		if ok and b then return b end
	end
	return Art.wall()
end

local function bakeBackground(wallTheme: string?, boardTheme: string?)
	local c = Canvas.new()
	c:copyFrom(wallBuffer(wallTheme or "default"))
	Street.bakeBackdrop(c, boardTheme or "default")
	return c.buf
end

------------------------------------------------------------------ scene
function Shop.new(ctx)
	local self = setmetatable({ ctx = ctx }, Shop)
	self.fx = Fx.new()
	self.t = 0
	self.bottles = {} -- thrown: samurai's hand -> customer (b.cu)
	self.flying = {} -- hops onto the counter: machine spout -> counter (and collector returns)
	self.ready = {} -- waiting on the counter {f, n, value, cnt}
	self.rockets = {} -- firework rockets: customer -> lantern
	self.leavers = {} -- customers walking off in the front lane
	self.custs = {} -- [spot 1..7] = customer
	self.introFruits = {}
	self.pegFlash, self.pegPop, self.pegSpec, self.pegPend = {}, {}, {}, {}
	for i = 1, NPEG do
		self.pegFlash[i], self.pegPop[i], self.pegSpec[i], self.pegPend[i] = 0, 0, 0, 0
	end
	self.spotLab = {} -- [spot] = merged payout label {v, t, pop}
	self.labs = {} -- floating words alive over the street (popLabel)
	self.binLab = self.spotLab -- old name, test drivers set payout labels through it
	self.pegShow, self.binShow = {}, {}
	self.kindRank, self.kindLook, self.rankList = {}, {}, {}
	self.bandInfo, self.bandDirty = {}, true
	self.custOpt = {}
	self.anims, self.animClock, self.animTail = {}, 0, 0
	self.acc = 0
	self.flushT = 0
	self.sfxT = {}
	self.blank = { x = 0, y = 0, down = false, pressed = false, released = false, wheel = 0, keys = NOKEYS, held = NOKEYS,
		touch = false, rdown = false, rpressed = false }
	if TreeMod then
		local ok, t = pcall(TreeMod.new, ctx)
		if ok then self.tree = t end
	end
	if MapMod then
		local ok, m = pcall(MapMod.new, ctx)
		if ok then self.map = m end
	end
	self.daily = Daily.new(ctx)
	self.board = Leaderboard.new(ctx)
	self.settings = Settings.new(ctx)
	self.quests = Quests.new(ctx)
	self.blades = Blades.new(ctx)
	self.rebirth = Rebirth.new(ctx)
	self.rebirth.beforeRebirth = function() self:beforeRebirth() end
	self.rebirth.afterRebirth = function(n) self:afterRebirth(n) end
	self.store = Store.new(ctx, {
		canUse = function(key) return self:canUseToken(key) end,
		use = function(key) self:useToken(key) end,
	})
	if self.tree then
		self.tree.onStore = function() self:openStore("boosts", "coins") end
	end
	self.nav = PadNav.new(ctx.sfx) -- gamepad: focus moves between buttons, no cursor (PadNav.luau)
	return self
end

function Shop:openStore(tab: string?, focus: string?, slot: string?)
	self.vendOpen = false
	if self.map then self.map.open = false end
	self.store:openTab(tab or "boosts", focus, slot)
end

-- current cosmetics; re-bakes the wall / street when they change (board cosmetic = street theme)
function Shop:refreshCosmetics()
	local ctx = self.ctx
	local cos = ctx.cosmetic or function() return "default" end
	self.bottleSkin = cos("bottle")
	self.samSkin = cos("samurai")
	local wall, board = cos("wall"), cos("board")
	if wall ~= self.wallTheme or board ~= self.boardTheme or not self.bg then
		self.wallTheme, self.boardTheme = wall, board
		self.bg = bakeBackground(wall, board)
	end
end

function Shop:coinMult(): number
	return self.stats.coinMult or 1
end

-- multiplier a bin pays now (LUCKY BIN pass: the middle bin is always at least x5)
function Shop:binMult(k: number): number
	local m = self.binShow[k] or self:bins()[k] or 1
	if self.stats.luckyBin5 and k == self:luckyBin() then m = max(m, 5) end
	return m
end

function Shop:luckyBin(): number?
	if not self.stats.luckyBin5 then return nil end
	return (self.nbins + 1) // 2
end

function Shop:sfx(name: string, gap: number, pitch: number?, key: string?, vol: number?)
	key = key or name
	local t = self.sfxT[key] or 0
	if self.t >= t then
		self.sfxT[key] = self.t + gap
		self.ctx.sfx(name, vol, pitch)
	end
end

function Shop:bins()
	return self.ctx.data.bins or Config.Board.bins
end

function Shop:ensureBins()
	local d = self.ctx.data
	if not d.bins then
		d.bins = table.clone(Config.Board.bins)
	end
	return d.bins
end

function Shop:countStock(): number
	local n = 0
	for id, c in self.ctx.data.stock do
		if Config.FruitIndex[id] and c > 0 then n += c end
	end
	self.stockTotal = n
	return n
end

-- fruits that exist for this save (unlocked maps' pools with tree gates, plus anything in stock)
function Shop:refreshAllowed()
	local d = self.ctx.data
	local allowed = {}
	for m = 1, math.clamp(d.unlocked or 1, 1, #Config.Maps) do
		for id in Config.fruitWeights(m, d, self.stats) do allowed[id] = true end
	end
	for id, c in d.stock do
		if c > 0 then allowed[id] = true end
	end
	allowed.apple = true
	self.allowed = allowed
	local best = 1
	for i, f in Config.Fruits do
		if allowed[f.id] then best = i end
	end
	self.bestFruit = best
end

-- coins the stand really pays per coin of bottle value (customer multipliers, lantern tips, gourmet, collector),
-- a running average of real sales (Shop:land); new players: the mean of the default customer multipliers
local STAND_RATE0 = 1.37
function Shop:standRate(): number
	local r = tonumber(self.ctx.data.standRate)
	if not r or r ~= r or r <= 0 then return STAND_RATE0 end
	return r
end

function Shop:bottleValue(fi: number, n: number): number
	return Config.Fruits[fi].value * (1 + (self.stats.moneyBonus or 0)) * n
end

function Shop:enter(params)
	params = params or {}
	local ctx, d = self.ctx, self.ctx.data
	d.stock = d.stock or {}
	d.pegs = d.pegs or {}
	for i = 1, NPEG do -- dense array (safe for DataStore / remotes)
		if type(d.pegs[i]) ~= "table" then d.pegs[i] = { tier = 0 } end
	end
	self.stats = ctx.stats()
	self.statsT = 0
	self.premVer = ctx.premium and ctx.premium.version
	self.nbins = #self:bins()
	self.bg = nil
	self:refreshCosmetics()
	self:countStock()
	-- the street: customers already standing at their spots, nothing in the air
	self.ready, self.rockets, self.leavers = {}, {}, {}
	self.throwT = nil
	self.bandDirty = true
	self:separateCollector()
	self:rankKinds()
	for s = 1, NSPOT do self:newCustomer(s, false) end
	ctx.openStore = function(tab, focus, slot) self:openStore(tab, focus, slot) end

	-- Night Shift: the machine kept juicing while we hunted (stock that was there before this hunt);
	-- the NIGHT SHIFT+ pass (idleMult > 1) also counts the time the player was offline.
	-- 2026-12-09 (evaluation: it sold this hunt's loot too, at the bare fruit price, skipping customers and lanterns,
	-- so the node cut income up to -84% and the "x2" pass -68%): only the stock from before this hunt, paid at the
	-- stand's own measured rate (d.standRate = what customers + lanterns really paid per coin of bottle value).
	local away = params.fromHunt or (self.stats.idleMult or 1) > 1
	if away and (self.stats.idle or 0) > 0 and (d.lastSeen or 0) > 0 and self.stockTotal > 0 then
		local old = {} -- stock that was waiting before this hunt (Hunt:commit already added the loot)
		local oldTotal = 0
		local fresh = (params.lootApplied and params.loot) or {}
		for id, c in d.stock do
			local n = max(0, c - (fresh[id] or 0))
			if n > 0 then
				old[id] = n
				oldTotal += n
			end
		end
		local away = os.time() - d.lastSeen
		local can = min(oldTotal, floor(away * self.stats.machineRate * self.stats.spouts))
		if can > 0 then
			local frac = can / oldTotal
			local gain = 0
			for id, c in old do
				local f = Config.FruitIndex[id]
				if f then
					local take = min(c, floor(c * frac + 0.5))
					d.stock[id] -= take
					if d.stock[id] <= 0 then d.stock[id] = nil end
					gain += self:bottleValue(f.index, take)
				end
			end
			gain *= self:standRate() * self:coinMult() * (self.stats.idleMult or 1)
			d.money += gain
			d.earned = (d.earned or 0) + gain
			if gain > 0 then
				self.toast = { text = "WHILE YOU WERE AWAY +" .. Font.num(gain), t = 3.5 }
				ctx.sfx("coins")
			end
			self:countStock()
		end
	end

	-- loot of the hunt goes into the hopper (Hunt passes it in params, Shop applies it once)
	local lootTotal = 0
	local lootList = {}
	if params.loot and not params.lootApplied then
		for id, n in params.loot do
			if Config.FruitIndex[id] and n > 0 then
				d.stock[id] = (d.stock[id] or 0) + n
				lootTotal += n
				table.insert(lootList, { id, n })
			end
		end
	end
	if params.seeds and params.seeds > 0 and not params.lootApplied then
		d.seeds = (d.seeds or 0) + params.seeds
	end
	self:countStock()
	self:refreshAllowed()
	self.batchTotal, self.processed = self.stockTotal, 0
	self.shownMoney = d.money
	self.hidden = 0
	if params.fromHunt and lootTotal > 0 then
		self:launchFruits(lootList, lootTotal, -12, nil)
	end
	self:rollCards()
	self.vendOpen = false
	ctx.onTreeBuy = function(node, level) self:treeBuy(node, level) end
	Daily.refresh(ctx)
	ctx.save()
end

function Shop:exit()
	local ctx, d = self.ctx, self.ctx.data
	ctx.input.padNav = false
	-- firework rockets still in the air: their burst payout was earned at the catch (cooldown already running)
	for _, r in self.rockets do
		for _, j in NEAR[r.i] do self:payPeg(j) end
	end
	-- bottles still on the counter / in the air pay their plain value (as before)
	local gain = 0
	for _, b in self.bottles do gain += b.value end
	for _, b in self.flying do gain += b.value end
	for _, b in self.ready do gain += b.value end
	gain *= self:coinMult()
	d.money += gain
	d.earned = (d.earned or 0) + gain
	self.bottles, self.flying, self.ready, self.rockets = {}, {}, {}, {}
	self.throwT = nil
	d.lastSeen = os.time()
	if ctx.onTreeBuy then ctx.onTreeBuy = nil end
	ctx.openStore = nil
	if self.tree then self.tree.open = false end
	ctx.save(true)
end

-- fruits flying into the hopper (intro after a hunt / juice crate from the vendor)
function Shop:launchFruits(list, total: number, fromX: number, fromY: number?)
	local n = min(30, total)
	local per = total / n
	local bag = {}
	for _, e in list do
		local k = math.max(1, floor(e[2] / total * n + 0.5))
		for _ = 1, k do table.insert(bag, e[1]) end
	end
	shuffle(bag)
	self.hidden += total
	for i = 1, n do
		local id = bag[(i - 1) % #bag + 1]
		local slot = PILE[random(1, min(MAX_PILE, 14))]
		table.insert(self.introFruits, {
			spr = Art.get(Config.FruitIndex[id].sprite),
			x0 = fromX, y0 = fromY or random(70, 210),
			x1 = MX + slot[1], y1 = MY + slot[2],
			t = -(i - 1) * 0.05, dur = 0.55 + random() * 0.15,
			share = per,
		})
	end
end

------------------------------------------------------------------ juicing
function Shop:takeFruit(want: number): (number?, number)
	local d = self.ctx.data
	local total = self.stockTotal - self.hidden
	if total <= 0 then return nil, 0 end
	local r = random() * self.stockTotal
	local pick
	for id, c in d.stock do
		if c > 0 and Config.FruitIndex[id] then
			pick = id
			r -= c
			if r <= 0 then break end
		end
	end
	if not pick then return nil, 0 end
	local got = min(want, d.stock[pick])
	d.stock[pick] -= got
	if d.stock[pick] <= 0 then d.stock[pick] = nil end
	self.stockTotal -= got
	self.processed += got
	return Config.FruitIndex[pick].index, got
end

function Shop:emit(fi: number, n: number)
	local st = self.stats
	local spouts = math.clamp(st.spouts or 1, 1, #SPOUTS)
	self.spoutNext = ((self.spoutNext or 0) % spouts) + 1
	local sp = SPOUTS[self.spoutNext]
	local x0, y0 = MX + sp[1], MY + sp[2]
	self:hop(fi, n, self:bottleValue(fi, n), 1, x0, y0)
	self.spoutPuff = 0.08
	self:sfx("bottle", 0.08)
	self.lastJuice = Config.Fruits[fi].juice
	self.fx:particle(x0 - 1, y0, -20 - random() * 20, -10 + random() * 20, hex(Config.Fruits[fi].juice), 0.3, 1, 120)
end

-- a bottle hops onto the counter (from a spout, or back from the collector) and joins the ready queue on landing
function Shop:hop(fi: number, n: number, value: number, cnt: number, x0: number, y0: number)
	local fl = self.flying
	if #fl >= HOP_MAX then
		-- SQUEEZE ALL & co: a stream, not a wall of bottles; the lightest hop carries the extra fruits
		local into, best = fl[#fl], math.huge
		for j = 1, #fl do
			local e = fl[j]
			if e.cnt < best then into, best = e, e.cnt end
		end
		into.n += n
		into.value += value
		into.cnt += cnt
		if fi > into.f then into.f = fi end
		return
	end
	local tx = random(CT.x1 - 18, CT.x1 - 6) -- right part of the counter: the arcs stay right of the samurai's head
	local ty = CT.y - 5
	local dist = abs(tx - x0) + abs(ty - y0) * 0.5
	table.insert(self.flying, {
		f = fi, n = n, value = value, cnt = cnt,
		x0 = x0, y0 = y0, x1 = tx, y1 = ty, t = 0, dur = 0.28 + dist / 500, arc = 16 + dist * 0.1,
		x = x0, y = y0, rot = 0, spin = -6 - random() * 6,
	})
end

function Shop:juice(dt: number)
	local was = self.active
	self:juiceStep(dt)
	if self.active then
		self.splashT = (self.splashT or 0) - dt
		if not was or self.splashT <= 0 then
			self.splashT = 1.4
			self.ctx.sfx("splash", was and 0.6 or 1)
		end
	end
end

function Shop:juiceStep(dt: number)
	self.active = false
	if #self.introFruits > 0 then return end
	local total = self.stockTotal - self.hidden
	if total <= 0 then
		self.acc = 0
		if #self.introFruits == 0 then self.squeezing = false end
		return
	end
	local st = self.stats
	self.active = true
	local rate = st.machineRate * st.spouts
	local perFrame = (st.spouts or 1) * 2
	if self.squeezing then
		-- SQUEEZE ALL: the whole stock goes out in ~1.5 s; the 400-bottle cap makes later bottles carry batches
		rate = max(rate, total / 1.5 + 80)
		perFrame = 8
	end
	self.acc = min(self.acc + rate * dt, total)
	local want = floor(self.acc)
	if want <= 0 then return end
	local room = CAP - #self.bottles - #self.flying
	if room <= 0 then return end -- keep accumulating: next bottles carry a batch of fruits
	local nb = min(want, room, perFrame)
	local per = math.ceil(want / nb)
	for _ = 1, nb do
		if want <= 0 then break end
		local fi, got = self:takeFruit(min(per, want))
		if not fi then break end
		want -= got
		self.acc -= got
		self:emit(fi, got)
	end
	if self.stockTotal <= 0 then
		self.saveSoon = true
		self.squeezing = false
	end
end

-- test/debug helper: n bottles of bottleValue(fi or 1..3, 1) straight onto the counter (ready queue)
function Shop:dropTestBottles(n: number, fi: number?)
	for _ = 1, n do
		if #self.ready + #self.bottles + #self.flying >= CAP then break end
		local f = fi or random(1, 3)
		self:addBottle(f, 1, self:bottleValue(f, 1))
	end
end

-- a bottle joins the ready queue on the counter. A long queue merges new bottles into queued ones (fruits, value and
-- bottle count add up), so a big backlog stays a few heavy throws instead of hundreds.
function Shop:addBottle(fi: number, n: number?, value: number?, cnt: number?)
	local nn = n or 1
	local v = value or self:bottleValue(fi, nn)
	local c = cnt or 1
	local q = self.ready
	if #q >= MAXQ then
		-- spread the backlog: the lightest queued bottle of this fruit (else the lightest one) takes it, so a long
		-- squeeze never piles hundreds of bottles onto one throw to one customer
		local into, best, anyB, anyC = nil, math.huge, q[#q], math.huge
		for j = 1, #q do
			local e = q[j]
			local ec = e.cnt
			if e.f == fi and ec < best then into, best = e, ec end
			if ec < anyC then anyB, anyC = e, ec end
		end
		into = into or anyB
		into.n += nn
		into.value += v
		into.cnt += c
		if fi > into.f then into.f = fi end
		return into
	end
	local b = { f = fi, n = nn, value = v, cnt = c }
	table.insert(q, b)
	return b
end

------------------------------------------------------------------ juice stand: customers
-- kinds the collector may take: multiplier <= 1, never the middle kind (the LUCKY BIN daimyo), else the cheapest
-- non-middle kinds
function Shop:collectorChoices(): { number }
	local bins = self:bins()
	local mid = (#bins + 1) // 2
	local low = {}
	for k = 1, #bins do
		if k ~= mid and bins[k] <= 1 then table.insert(low, k) end
	end
	if #low == 0 then
		local best = math.huge
		for k = 1, #bins do
			if k ~= mid and bins[k] < best then best = bins[k] end
		end
		for k = 1, #bins do
			if k ~= mid and bins[k] == best then table.insert(low, k) end
		end
	end
	return low
end

-- the collector and the LUCKY BIN daimyo never share a kind: a save whose recycleBin is the middle kind moves it once
-- to another cheap kind when the pass is on (only the index changes, the save format stays the same)
function Shop:separateCollector()
	local d = self.ctx.data
	if not (self.stats.luckyBin5 and d.recycleBin and d.recycleBin == self:luckyBin()) then return end
	local low = self:collectorChoices()
	if #low > 0 then d.recycleBin = low[random(1, #low)] end
end

function Shop:collectorKind(): number?
	local k = self.ctx.data.recycleBin
	if k and not self.binShow.recycle and k ~= self:luckyBin() then return k end
	return nil
end

-- rank of every kind's multiplier among the distinct current ones (0 cheapest .. 1 richest) and its look
-- (LOOK_ORDER kid..noble; LUCKY BIN middle kind = daimyo; the collector kind = collector)
function Shop:rankKinds()
	local nb = self.nbins
	local luckyK = self:luckyBin()
	local recK = self:collectorKind()
	local list = self.rankList
	table.clear(list)
	for k = 1, nb do
		if k ~= luckyK and k ~= recK then
			local m = self:binMult(k)
			if not table.find(list, m) then table.insert(list, m) end
		end
	end
	table.sort(list)
	local n = #list
	local order = Street.LOOK_ORDER
	for k = 1, nb do
		local r, look
		if k == luckyK then
			r, look = 1, "daimyo"
		elseif k == recK then
			r, look = 0, "collector"
		else
			local idx = table.find(list, self:binMult(k)) or 1
			r = (n <= 1) and 0.5 or (idx - 1) / (n - 1)
			look = order[1 + floor(r * (#order - 1) + 0.5)]
		end
		self.kindRank[k], self.kindLook[k] = r, look
	end
end

-- kind of a new customer: KIND_W; RUSH HOUR (LUCKY BOTTLES boost) weights rich kinds up: w x (1 + rank)
function Shop:pickKind(): number
	if self.forceKind then
		local k = self.forceKind
		self.forceKind = nil
		if k >= 1 and k <= self.nbins then return k end
	end
	local nb = self.nbins
	local rush = self.stats.luckyBottles
	local sum = 0
	for k = 1, nb do
		local w = KIND_W[k] or 0.11
		if rush then w *= 1 + (self.kindRank[k] or 0) end
		sum += w
	end
	local r = random() * sum
	for k = 1, nb do
		local w = KIND_W[k] or 0.11
		if rush then w *= 1 + (self.kindRank[k] or 0) end
		r -= w
		if r <= 0 then return k end
	end
	return nb
end

-- (re)fills spot s: walking in from the left edge, or already standing there (scene enter)
function Shop:newCustomer(s: number, walkIn: boolean)
	local cu = self.custs[s]
	if not cu then
		cu = { s = s }
		self.custs[s] = cu
	end
	cu.k = self:pickKind()
	cu.want = random(2, 5) -- 2..5 (was 1..3: a served customer left before the next one walked in, crowding the left)
	cu.got, cu.pend = 0, 0
	cu.spot = Street.spotX(s)
	cu.x = walkIn and (START_X - random(0, 24)) or cu.spot
	cu.state = walkIn and "walkin" or "wait"
	cu.walk = random()
	cu.timer = 0
	cu.catchT, cu.flashT = 0, 0
	cu.holdF = nil
	cu.lookT = 2 + random() * 5
	cu.flip = false
	return cu
end

-- throw target: the customer with the fewest bottles on the way among those who still want some. Satisfied
-- customers are left alone so they leave and new ones walk in (a backlog waits on the counter and merges).
-- Walk-ins can be targets (the bottle homes to the hand), last while they are still outside the frame.
function Shop:pickTarget()
	local best, bestKey = nil, math.huge
	for s = 1, NSPOT do
		local cu = self.custs[s]
		if cu and (cu.state == "wait" or cu.state == "walkin") and cu.got + cu.pend < cu.want then
			local key = cu.pend * 10 + cu.got
			if cu.x < SIX0 + 4 then key += 1000 end
			if key < bestKey then best, bestKey = cu, key end
		end
	end
	return best
end

function Shop:throwSpeed(): number
	return max(0.2, (self.stats.bottleGravity or Config.Base.bottleGravity) / Config.Base.bottleGravity)
end

-- the samurai lets go: up to BATCH_MAX bottles leave the hand one after another, each to its own target
function Shop:release()
	local q = self.ready
	local nb = min(#q, BATCH_MAX)
	local speed = self:throwSpeed()
	local thrown = 0
	for i = 1, nb do
		local cu = self:pickTarget()
		if not cu then break end
		local b = table.remove(q, 1)
		cu.pend += 1
		local hx = Street.customerHand(cu.spot, self.kindLook[cu.k] or "kid", true)
		local dist = abs(HAND_X - hx)
		b.cu = cu
		b.x0, b.y0 = HAND_X, HAND_Y
		b.x, b.y = HAND_X, HAND_Y
		b.t = -(i - 1) * 0.04
		b.dur = (0.45 + dist / 600) / speed
		b.arc = 26 + dist * 0.16 + random() * 8
		b.rot = 0
		b.spin = 8 + random() * 6
		table.insert(self.bottles, b)
		thrown += 1
	end
	if thrown > 0 then self:sfx("swing", 0.1, 1.3, nil, 0.35) end
end

function Shop:nextFruit(fi: number): number?
	for j = fi + 1, #Config.Fruits do
		if self.allowed[Config.Fruits[j].id] then return j end
	end
	return nil
end

-- per spot: lantern counts of its band (lit lanterns + tip sum, gourmet / twin / firework lanterns)
function Shop:rebuildBands()
	self.bandDirty = false
	local pegs = self.ctx.data.pegs
	for s = 1, NSPOT do
		local info = self.bandInfo[s]
		if not info then
			info = { lit = {}, ref = {}, dup = {}, bomb = {} }
			self.bandInfo[s] = info
		end
		table.clear(info.lit)
		table.clear(info.ref)
		table.clear(info.dup)
		table.clear(info.bomb)
		local band = Street.band(s)
		info.n = #band
		local sum = 0
		for _, i in band do
			local p = pegs[i]
			if p then
				local tier = p.tier or 0
				if tier > 0 then
					local pt = Config.PegTiers[tier]
					sum += pt and pt.coins or 0
					table.insert(info.lit, i)
				end
				local kind = p.kind
				if kind == "ref" then
					table.insert(info.ref, i)
				elseif kind == "dup" then
					table.insert(info.dup, i)
				elseif kind == "bomb" then
					table.insert(info.bomb, i)
				end
			end
		end
		info.tips = sum
	end
end

function Shop:bandOf(s: number)
	if self.bandDirty then self:rebuildBands() end
	return self.bandInfo[s]
end

-- where spot s's merged payout label sits: left x, top y, width (coin + text), text
function Shop:spotLabelRect(s: number, lab): (number, number, number, string)
	local str = "+" .. Font.num(lab.v)
	local w = COIN_W + 2 + Canvas.textWidth(str, 1, true)
	local cx = Street.spotX(s) + floor(SLOT_W / 2)
	-- base row 8 px above the map name row of the left column (SUNNY MEADOW, buffer y 180..189): nothing shares it
	local ly = GY - 60 - (lab.pop > 0 and 2 or 0)
	if w > 26 then
		ly -= ((s - 1) % 3) * 10 -- wide labels alternate rows so neighbours never overlap
	elseif s % 2 == 0 then
		ly -= 10
	end
	return math.clamp(cx - floor(w / 2), SIX0 + 8, STALL_X - 2 - w), ly, w, str
end

-- small floating word over a customer (GOURMET!, +FRIEND, +1), kept inside the street. Words never land on top of
-- each other (neighbouring customers, several lanterns in one band): a new word moves up a line, or is skipped
function Shop:popLabel(x: number, y: number, str: string, col: number, opts)
	local lx = labelX(x, str)
	local hw = floor(Canvas.textWidth(str, 1, true) / 2) + 2
	local vy = (opts and opts.vy) or -28
	local labs, now = self.labs, self.t
	local j = 1
	while j <= #labs do
		if now - labs[j].t > 0.6 then
			labs[j] = labs[#labs]
			labs[#labs] = nil
		else
			j += 1
		end
	end
	-- the same word already floating nearby (GOURMET! from neighbouring customers): one is enough feedback
	for _, e in labs do
		if e.str == str and abs(e.x - lx) < hw * 3 then return end
	end
	for try = 0, 3 do
		local ly = y - try * 10
		local free = true
		for _, e in labs do
			if abs(e.x - lx) < hw + e.hw and abs(e.y + e.vy * (now - e.t) - ly) < 10 then
				free = false
				break
			end
		end
		-- nor on a customer's payout label ("+FRIEND" used to hide "+747")
		if free then
			for s2 = 1, NSPOT do
				local lab = self.spotLab[s2]
				if lab and lab.t > 0 and lab.v > 0 then
					local sx, sy, sw = self:spotLabelRect(s2, lab)
					if lx + hw > sx and lx - hw < sx + sw and abs(sy - ly) < 10 then
						free = false
						break
					end
				end
			end
		end
		if free then
			table.insert(labs, { t = now, x = lx, y = ly, hw = hw, vy = vy, str = str })
			self.fx:number(lx, ly, str, col, opts)
			return
		end
	end
end

-- pays lantern i's tier coins; the floating number goes to lantern `into` (one label per firework burst)
function Shop:payPeg(i: number, mult: number?, into: number?)
	local p = self.ctx.data.pegs[i]
	local tier = p.tier or 0
	if tier <= 0 then return end
	local c = Config.PegTiers[tier].coins * (mult or 1) * self:coinMult()
	local d = self.ctx.data
	d.money += c
	d.earned = (d.earned or 0) + c
	self.pegPend[into or i] += c
end

-- firework rocket arrived: burst, every lantern within FIREWORK_R px pays its tier coins once
function Shop:burstLantern(i: number)
	local lx, ly = Street.lanternPos(i)
	for _, j in NEAR[i] do
		self.pegFlash[j] = 0.25
		self:payPeg(j, nil, i)
	end
	self.pegPop[i] = 0.25
	Street.firework(self.fx, lx, ly)
	self.fx:shake(1.5, 0.15)
	self:sfx("boom", 0.25)
end

-- a customer of kind k caught bottle b (b.cu = the customer). Contract order: gourmet, tips, collector, base pay,
-- twin, firework.
function Shop:land(b, k: number)
	local d = self.ctx.data
	local cu = b.cu
	local s = cu and cu.s or 4
	local hx, hy = floor(b.x), floor(b.y)
	local info = self:bandOf(s)
	local now = self.t
	local gourmet, recycled = false, false -- their words pop after the payout label exists (so they avoid it)
	local v0 = b.value -- for the stand rate (Night Shift pays at it)
	-- 1. gourmet lanterns over the customer: the bottle becomes the next unlocked fruit
	for _, i in info.ref do
		if random() < GOURMET_P then
			local nf = self:nextFruit(b.f)
			if nf then
				b.value *= self:bottleValue(nf, 1) / self:bottleValue(b.f, 1)
				b.f = nf
				self.pegPop[i] = 0.15
				self.fx:burst(hx, hy, hex(Config.Fruits[nf].juice), 5, 40)
				gourmet = true
				self:sfx("snap", 0.05)
				if cu then cu.holdF = nf end
			end
		end
	end
	-- 2. tips: the lit lanterns over this customer (8.2 paid hits per bottle on the old board; a merged bottle
	-- stands for cnt bottles). Paid for every catch, the collector's too: on the old board a bottle had hit its pegs
	-- before it fell into the recycle bin, and a recycled bottle hit them again.
	local cm = self:coinMult()
	local c = 0
	if info.tips > 0 then
		c = TIP_HITS / info.n * info.tips * cm * (b.cnt or 1)
		-- a couple of the band's lanterns twinkle (flashing the whole band washed the garlands out late game)
		local lit = info.lit
		for _ = 1, min(2, #lit) do self.pegFlash[lit[random(1, #lit)]] = 0.12 end
		self:sfx("peg", 0.035)
	end
	-- 3. the collector pays no base; with stats.recycle the empty bottle goes back to the counter
	local collector = k == self:collectorKind()
	if collector then
		if random() < (self.stats.recycle or 0) and #self.ready + #self.bottles + #self.flying < CAP then
			self:hop(b.f, b.n, b.value, b.cnt or 1, hx, hy)
			self.fx:burst(hx, hy, GREEN, 6, 40)
			recycled = true
			self:sfx("snap", 0.05)
			if cu then cu.holdF = nil end
		else
			self.fx:burst(hx, hy, hex(Config.Fruits[b.f].juice), 3, 30)
		end
		self:sfx("bin", 0.08, 1, BIN_KEYS[1])
	else
		-- 4. base pay
		c += b.value * self:binMult(k) * cm
	end
	if v0 > 0 and cm > 0 then
		local r = math.clamp(c / (v0 * cm), 0, 1e9)
		d.standRate = self:standRate() * 0.97 + r * 0.03
	end
	if c > 0 then
		d.money += c
		d.earned = (d.earned or 0) + c
		if not self.soldOnce then
			self.soldOnce = true
			Funnels.ob(self.ctx, "sold1")
		end
		local lab = self.spotLab[s]
		if not lab then
			lab = { v = 0, t = 0, pop = 0 }
			self.spotLab[s] = lab
		end
		lab.v += c
		lab.t = 0.8
		lab.pop = 0.06
	end
	if gourmet then self:popLabel(hx, hy - 14, "GOURMET!", GOLD, { life = 0.6, vy = -24 }) end
	if recycled then self:popLabel(hx, hy - 10, "+1", GREEN, { life = 0.5 }) end
	if collector then return true end
	self.fx:burst(hx, hy, hex(Config.Fruits[b.f].juice), 3, 35, 150)
	local bucket = floor((self.kindRank[k] or 0) * 4 + 0.5)
	self:sfx("bin", 0.08, 1 + 0.15 * bucket, BIN_KEYS[bucket + 1])
	-- 5. twin lanterns: a friend buys one more copy (back on the counter)
	for _, i in info.dup do
		if now >= self.pegSpec[i] and random() < TWIN_P and #self.ready + #self.bottles + #self.flying < CAP then
			self.pegSpec[i] = now + TWIN_CD
			-- one machine bottle's worth, not the whole merged throw: a backlog of merged bottles must not
			-- multiply the bonus (old board: one dup trigger copied one bottle)
			local bc = max(1, b.cnt or 1)
			self:addBottle(b.f, max(1, floor(b.n / bc + 0.5)), b.value / bc, 1)
			self.pegPop[i] = 0.15
			local lx, ly = Street.lanternPos(i)
			self.fx:ring(lx, ly, 3, 9, hex(0x6CE0FF), 0.25)
			self:popLabel(hx, hy - 22, "+FRIEND", hex(0x8AE8FF), { life = 0.6, vy = -24 })
			self:sfx("snap", 0.05)
		end
	end
	-- 6. firework lanterns: a rocket goes up from the customer, its burst pays the lanterns around it
	for _, i in info.bomb do
		if now >= self.pegSpec[i] then
			self.pegSpec[i] = now + FIREWORK_CD
			local lx, ly = Street.lanternPos(i)
			table.insert(self.rockets, { x0 = hx, y0 = hy - 6, x1 = lx, y1 = ly + 6, t = 0, dur = 0.4, i = i })
		end
	end
	return true
end

-- per frame: hops, the samurai's throws, thrown bottles, customers, leavers, rockets
function Shop:updateStand(dt: number)
	local custs = self.custs
	-- pending bottles per customer (recounted, so dropping the bottle list can never strand a customer)
	for s = 1, NSPOT do
		local cu = custs[s]
		if cu then cu.pend = 0 end
	end
	for _, b in self.bottles do
		local cu = b.cu
		if cu then cu.pend += 1 end
	end

	-- hops onto the counter
	local fl = self.flying
	local j = 1
	while j <= #fl do
		local b = fl[j]
		b.t += dt
		local k = min(1, b.t / b.dur)
		b.x = b.x0 + (b.x1 - b.x0) * k
		b.y = b.y0 + (b.y1 - b.y0) * k - b.arc * 4 * k * (1 - k)
		b.rot += b.spin * dt
		if k >= 1 then
			self:addBottle(b.f, b.n, b.value, b.cnt)
			fl[j] = fl[#fl]
			fl[#fl] = nil
		else
			j += 1
		end
	end

	-- the samurai throws while bottles wait on the counter (stats.bottleGravity = throw speed)
	local speed = self:throwSpeed()
	if self.throwT then
		local was = self.throwT
		self.throwT = was + dt * speed / THROW_CYCLE
		if was < 0.5 and self.throwT >= 0.5 then self:release() end
		if self.throwT >= 1 then self.throwT = nil end
	end
	if not self.throwT and #self.ready > 0 and self:pickTarget() then
		self.throwT = 0
		self.throwF = self.ready[1].f
	end

	-- thrown bottles home to the customer's raised hand
	local looks = self.kindLook
	local bl = self.bottles
	j = 1
	while j <= #bl do
		local b = bl[j]
		b.t += dt
		local cu = b.cu
		if b.t > 0 then
			local k = min(1, b.t / b.dur)
			local hx, hy = Street.customerHand(cu.x, looks[cu.k] or "kid", true)
			if cu.state == "walkin" then -- back lane (drawStreet): up to 4 px higher
				hy -= 4 - floor(4 * math.clamp(1 - (cu.spot - cu.x) / 12, 0, 1))
			end
			b.x = b.x0 + (hx - b.x0) * k
			b.y = b.y0 + (hy - 3 - b.y0) * k - b.arc * 4 * k * (1 - k)
			b.rot += b.spin * dt
			if k >= 1 then
				bl[j] = bl[#bl]
				bl[#bl] = nil
				cu.pend = max(0, cu.pend - 1)
				cu.got += 1
				cu.catchT = 0.35
				cu.holdF = b.f
				cu.timer = 0
				self:land(b, cu.k)
				continue
			end
		end
		j += 1
	end

	-- customers: walkin -> wait -> happy -> leave (the spot refills at once)
	for s = 1, NSPOT do
		local cu = custs[s] or self:newCustomer(s, true)
		if cu.catchT > 0 then cu.catchT -= dt end
		if cu.flashT > 0 then cu.flashT -= dt end
		local st = cu.state
		if st == "walkin" then
			cu.x = min(cu.spot, cu.x + WALK_SPEED * dt)
			cu.walk += dt * WALK_SPEED / 24
			if cu.x >= cu.spot then
				cu.state = "wait"
				cu.timer = 0
			end
		elseif st == "wait" then
			cu.timer += dt
			if cu.got >= cu.want and cu.pend == 0 and cu.timer >= 0.5 then
				cu.state = "happy"
				cu.timer = 0
			end
			-- idle customers look around now and then
			cu.lookT -= dt
			if cu.lookT <= 0 then
				cu.flip = not cu.flip
				cu.lookT = cu.flip and (0.5 + random() * 0.6) or (2.5 + random() * 5)
			end
			if cu.pend > 0 then cu.flip = false end
		elseif st == "happy" then
			cu.timer += dt
			if cu.timer >= 0.5 then
				table.insert(self.leavers, { x = cu.x, look = looks[cu.k] or "kid", f = cu.holdF, walk = 0, t = random() * 1.6 })
				self:newCustomer(s, true)
			end
		end
	end

	-- leavers walk off to the left in the front lane
	local lv = self.leavers
	j = 1
	while j <= #lv do
		local L = lv[j]
		L.x -= LEAVE_SPEED * dt
		L.walk += dt * LEAVE_SPEED / 24
		L.t += dt
		if L.x < EXIT_X then
			lv[j] = lv[#lv]
			lv[#lv] = nil
		else
			j += 1
		end
	end

	-- firework rockets
	local rk = self.rockets
	j = 1
	while j <= #rk do
		local r = rk[j]
		r.t += dt
		if r.t >= r.dur then
			self:burstLantern(r.i)
			rk[j] = rk[#rk]
			rk[#rk] = nil
		else
			local k = r.t / r.dur
			self.fx:particle(r.x0 + (r.x1 - r.x0) * k, r.y0 + (r.y1 - r.y0) * k * k + 2, (random() - 0.5) * 20, 20,
				(random() < 0.5) and GOLD or PALE, 0.25, 1, 0)
			j += 1
		end
	end
end

------------------------------------------------------------------ lantern / customer changes (tree / vendor) with one-by-one pops
function Shop:queueAnim(a)
	a.at = max(self.animTail, self.animClock + 0.15)
	self.animTail = a.at + 0.12
	table.insert(self.anims, a)
end

function Shop:changePeg(i: number, tier: number?, kind: string?)
	local p = self.ctx.data.pegs[i]
	if not self.pegShow[i] then self.pegShow[i] = { tier = p.tier or 0, kind = p.kind } end
	if tier then p.tier = tier end
	if kind then p.kind = kind end
	self.bandDirty = true
	self:queueAnim({ kind = "peg", i = i })
end

function Shop:randomPlainPegs(n: number): { number }
	local list = {}
	local pegs = self.ctx.data.pegs
	for i = 1, NPEG do
		if not pegs[i].kind and not self.pegShow[i] then table.insert(list, i) end
	end
	shuffle(list)
	local out = {}
	for k = 1, min(n, #list) do out[k] = list[k] end
	return out
end

function Shop:upgradePegs(count: number, tier: number)
	local pri, sec = {}, {}
	local pegs = self.ctx.data.pegs
	for i = 1, NPEG do
		local t = pegs[i].tier or 0
		if t == tier - 1 then table.insert(pri, i) elseif t < tier - 1 then table.insert(sec, i) end
	end
	shuffle(pri); shuffle(sec)
	for _, i in sec do table.insert(pri, i) end
	for k = 1, min(count, #pri) do self:changePeg(pri[k], tier, nil) end
end

function Shop:changeBin(k: number, mult: number)
	local bins = self:ensureBins()
	if self.binShow[k] == nil then self.binShow[k] = bins[k] end
	bins[k] = mult
	self:queueAnim({ kind = "bin", i = k })
end

function Shop:treeBuy(node, level: number)
	self.stats = self.ctx.stats()
	self:refreshAllowed()
	local d = self.ctx.data
	-- tutorial: the first upgrade bought -> "hunt again"
	local ts = Tutorial.step(d)
	if ts >= Tutorial.JUICE and ts <= Tutorial.BUY then Tutorial.set(d, Tutorial.AGAIN) end
	Funnels.ob(self.ctx, "upgrade1")
	if node.pegTier then
		self:upgradePegs(node.pegCount or 4, node.pegTier)
	end
	if node.binDouble then
		local bins = self:ensureBins()
		local list = {}
		for k = 1, #bins do
			if d.recycleBin ~= k then table.insert(list, k) end
		end
		if #list > 0 then
			local k = list[random(1, #list)]
			self:changeBin(k, bins[k] * 2)
		end
	end
	if node.id == "recycle" and level == 1 and not d.recycleBin then
		local low = self:collectorChoices()
		d.recycleBin = (#low > 0) and low[random(1, #low)] or 1
		self.binShow.recycle = true
		self:queueAnim({ kind = "recycle", i = d.recycleBin })
	end
	if node.bombPeg then
		for _, i in self:randomPlainPegs(1) do self:changePeg(i, nil, "bomb") end
	end
end

-- a customer of kind k on screen (for the "RICHER!" pop)
function Shop:customerOfKind(k: number)
	for s = 1, NSPOT do
		local cu = self.custs[s]
		if cu and cu.k == k and cu.state ~= "happy" and cu.x >= SIX0 then return cu end
	end
	return nil
end

function Shop:runAnims()
	local a = self.anims[1]
	while a and a.at <= self.animClock do
		table.remove(self.anims, 1)
		if a.kind == "peg" then
			self.pegShow[a.i] = nil
			self.pegPop[a.i] = 0.3
			local lx, ly = Street.lanternPos(a.i)
			self.fx:ring(lx, ly, 2, 12, GOLD, 0.3)
			self.fx:burst(lx, ly, PALE, 8, 50)
			self:sfx("snap", 0.05)
		elseif a.kind == "bin" then
			-- a customer kind pays more: "RICHER!" over one of them (it may change its look), else mid-street
			local k = a.i
			self.binShow[k] = nil
			self:rankKinds()
			local cx, cy = 190, 196
			local cu = self:customerOfKind(k)
			if cu then
				cu.flashT = 0.35
				cx, cy = floor(cu.x + SLOT_W / 2), GY - 24
			end
			self.fx:ring(cx, cy, 3, 18, GOLD, 0.35)
			self.fx:number(labelX(cx, "RICHER!", true), cy - 22, "RICHER!", GOLD, { big = true, life = 1.2, vy = -20 })
			self.fx:burst(cx, cy, hex(0xF5962E), 10, 50)
			self:sfx("bin", 0.05, 2, "bin_up")
		elseif a.kind == "recycle" then
			-- the collector kind is set: green pop over the street, the next customer is a collector
			self.binShow.recycle = nil
			self:rankKinds()
			self.forceKind = a.i
			local cx, cy = 190, 190
			self.fx:ring(cx, cy, 3, 22, GREEN, 0.35)
			self.fx:burst(cx, cy, GREEN, 14, 60)
			self.fx:number(labelX(cx, "COLLECTOR!", true), cy - 20, "COLLECTOR!", GREEN, { big = true, life = 1.2, vy = -20 })
			self:sfx("snap", 0.05)
		end
		a = self.anims[1]
	end
	if #self.anims == 0 then self.animTail = 0 end
end

------------------------------------------------------------------ vending
function Shop:rollCards()
	local idx = {}
	local bp = (self.ctx.data.counters or {}).betterPrices or 0
	for i, card in Config.Vending do
		if card.id ~= "mult" or bp < Config.BETTER_PRICES_MAX then table.insert(idx, i) end
	end
	shuffle(idx)
	self.cards = {}
	for k = 1, min(3, #idx) do self.cards[k] = Config.Vending[idx[k]] end
	self.cardPop = 0.2
end

function Shop:cheapestCard(): number
	local c = math.huge
	for _, card in self.cards do c = min(c, card.seeds) end
	return c
end

function Shop:buyCard(card)
	local d = self.ctx.data
	if (d.seeds or 0) < card.seeds then
		self.ctx.sfx("deny")
		self.denyT = 0.25
		return
	end
	d.seeds -= card.seeds
	self.ctx.sfx("buy")
	if card.id == "dup" or card.id == "ref" then
		for _, i in self:randomPlainPegs(1) do self:changePeg(i, nil, card.id) end
	elseif card.id == "mult" then
		-- 2026-12-09 (evaluation: x1.25 per buy compounded, 50 buys = x70,000): +25% of the base price per buy,
		-- at most Config.BETTER_PRICES_MAX buys (counted in data.counters.betterPrices)
		local bins = self:ensureBins()
		local base = Config.Board.bins
		for k = 1, #bins do self:changeBin(k, bins[k] + (base[k] or 1) * 0.25) end
		d.counters = d.counters or {}
		d.counters.betterPrices = (d.counters.betterPrices or 0) + 1
	elseif card.id == "pegs" then
		-- up to Prism (tier 4), or the best peg tier the tree has opened (Jade..Starlight)
		local cap = 4
		for _, n in Config.Tree do
			if n.pegTier and (d.tree[n.id] or 0) > 0 then cap = max(cap, n.pegTier) end
		end
		cap = min(cap, MAX_TIER)
		local list = {}
		for i = 1, NPEG do
			if (d.pegs[i].tier or 0) < cap and not self.pegShow[i] then table.insert(list, i) end
		end
		shuffle(list)
		for k = 1, min(6, #list) do
			local i = list[k]
			self:changePeg(i, (d.pegs[i].tier or 0) + 1, nil)
		end
	elseif card.id == "bottles" then
		self:juiceCrate(R_VEND[1] + 17, R_VEND[2] + 10)
	end
	self:rollCards()
	self.ctx.save(true) -- seeds spent: saved at once
end

-- +40 of the best fruit fly into the hopper (vendor card and the JUICE CRATE token)
function Shop:juiceCrate(fromX: number, fromY: number)
	local d = self.ctx.data
	local f = Config.Fruits[self.bestFruit]
	d.stock[f.id] = (d.stock[f.id] or 0) + 40
	self.stockTotal += 40
	self.batchTotal += 40
	self:launchFruits({ { f.id, 40 } }, 40, fromX, fromY)
end

------------------------------------------------------------------ Robux tokens (used from the STORE)
function Shop:canUseToken(key: string): (boolean, string?)
	if key == "crate" then return true end
	if key == "squeeze" then
		if self.squeezing then return false, "SQUEEZING" end
		if self.stockTotal - self.hidden <= 0 and #self.introFruits == 0 then return false, "NO STOCK" end
		return true
	end
	local kind = string.match(key, "^peg_(%a+)$")
	if kind then
		if #self:randomPlainPegs(1) == 0 then return false, "NO FREE LANTERN" end
		return true
	end
	return false, "IN HUNT"
end

function Shop:useToken(key: string)
	local ctx = self.ctx
	local sx, sy = R_STORE[1] + floor(R_STORE[3] / 2), R_STORE[2] + floor(R_STORE[4] / 2)
	if key == "crate" then
		self:juiceCrate(sx, sy)
		self.toast = { text = "JUICE CRATE! +40", t = 2.5 }
		ctx.sfx("claim")
	elseif key == "squeeze" then
		self.squeezing = true
		self.toast = { text = "SQUEEZE ALL!", t = 2.5 }
		self.fx:burst(MX + 52, MY + 20, PALE, 24, 90)
		self.fx:ring(MX + 52, MY + 30, 6, 40, GOLD, 0.35)
		self.fx:shake(2, 0.3)
		ctx.sfx("splash")
	else
		local kind = string.match(key, "^peg_(%a+)$")
		for _, i in self:randomPlainPegs(1) do
			self:changePeg(i, nil, kind)
			self.newPeg, self.newPegT = i, 2.5
		end
		local _, item = Premium.find(key)
		self.toast = { text = (item and item.name or "LANTERN") .. " HUNG!", t = 2.5 }
		ctx.sfx("claim")
	end
	ctx.save()
end

function Shop:cardRect(k: number): (number, number)
	return VP[1] + 6 + (k - 1) * (CARD_W + CARD_GAP), VP[2] + 32
end

-- not enough seeds for every card on offer: the vendor shows "GET SEEDS" (opens the STORE)
function Shop:seedsShort(): boolean
	local maxCost = 0
	for _, card in self.cards do maxCost = max(maxCost, card.seeds) end
	return (self.ctx.data.seeds or 0) < maxCost
end

function Shop:updateVending(input)
	local x, y = input.x, input.y
	self.vendHover = nil
	for k = 1, #self.cards do
		local cx, cy = self:cardRect(k)
		if hit({ cx, cy, CARD_W, CARD_H }, x, y) then self.vendHover = k end
	end
	if input.keys[Enum.KeyCode.Escape] then
		self.vendOpen = false
		self.ctx.sfx("close")
		return
	end
	self.hoverSeeds = self:seedsShort() and hit(R_GETSEEDS, x, y)
	if input.pressed then
		if self:seedsShort() and hit(R_GETSEEDS, x, y) then
			self:openStore("boosts", "seeds10")
		elseif hit(R_VCLOSE, x, y) or not hit(VP, x, y) then
			self.vendOpen = false
			self.ctx.sfx("close")
		elseif self.vendHover then
			self:buyCard(self.cards[self.vendHover])
		end
	end
end

function Shop:drawVending(c)
	local d = self.ctx.data
	c:shade(0, 0, W, H, O, 0.45)
	local x, y, w, h = VP[1], VP[2], VP[3], VP[4]
	c:panel(x, y, w, h, hex(0x4A2E1C))
	c:rect(x + 3, y + 3, w - 6, 25, hex(0xB83A3A))
	c:rect(x + 3, y + 3, w - 6, 1, hex(0xE06060))
	c:text("SEED VENDOR", x + 10, y + 6, WHITE, { outline = O, scale = 2 })
	-- seeds owned
	local seedS = Art.get("seed")
	local st = tostring(d.seeds or 0)
	local tw = Canvas.textWidth(st)
	local sx = R_VCLOSE[1] - 8 - tw
	c:text(st, sx, y + 10, PALE, { outline = O })
	c:blit(seedS, sx - seedS.w - 3, y + 10)
	-- close
	local ch = (not self.inputTouch) and self.hoverClose
	c:button("X", R_VCLOSE[1], R_VCLOSE[2], R_VCLOSE[3], R_VCLOSE[4], ch and RED or hex(0x8A2A2A), ch, false)
	local pop = self.cardPop or 0
	for k, card in self.cards do
		local cx, cy = self:cardRect(k)
		cy += floor(pop * 20 * (k / 3))
		local afford = (d.seeds or 0) >= card.seeds
		local hov = self.vendHover == k
		local body = hov and hex(0x7A5034) or hex(0x5E3B22)
		c:panel(cx, cy - (hov and 1 or 0), CARD_W, CARD_H, body)
		local yy = cy - (hov and 1 or 0)
		c:rect(cx + 4, yy + 4, CARD_W - 8, 30, mix(body, O, 0.35))
		-- lantern cards show the street's own lanterns (the old peg-ball icons read as pachinko)
		local ic = (card.id == "dup" or card.id == "ref") and Street.lanternIcon(card.id)
			or (card.id == "pegs" and Street.lanternIcon(nil)) or Art.icon(card.icon)
		c:blit(ic, cx + floor(CARD_W / 2), yy + 19, OPT_C2)
		-- long names (GOURMET LANTERN, LANTERN POLISH) wrap to two lines; the description then packs 9 px lines
		local name = string.upper(card.name)
		local nameLines = Canvas.textWidth(name) > CARD_W - 6 and Canvas.wrap(name, CARD_W - 6) or { name }
		for li, line in nameLines do
			c:text(line, cx + floor(CARD_W / 2), yy + 38 + (li - 1) * 10, WHITE, { outline = O, align = "center" })
		end
		local two = #nameLines > 1
		local lines = Canvas.wrap(string.upper(card.desc), CARD_W - 8)
		local dy0, step = yy + (two and 61 or 54), two and 9 or 10
		for li, line in lines do
			c:text(line, cx + floor(CARD_W / 2), dy0 + (li - 1) * step, hex(0xF0E2C4), { align = "center", small = true })
		end
		-- cost strip (button-sized: 22px)
		local by = yy + CARD_H - 27
		local cb = afford and hex(0x3E8A3A) or hex(0x5A4A40)
		if hov and afford then cb = mix(cb, WHITE, 0.18) end
		c:rect(cx + 7, by + 22, CARD_W - 14, 1, O)
		c:panel(cx + 6, by, CARD_W - 12, 22, cb)
		local label = card.seeds .. (card.seeds == 1 and " SEED" or " SEEDS")
		local lw = Canvas.textWidth(label) + seedS.w + 3
		local lx = cx + floor((CARD_W - lw) / 2)
		c:blit(seedS, lx, by + 5)
		c:text(label, lx + seedS.w + 3, by + 5, afford and WHITE or hex(0xFF8A7A), { outline = O })
	end
	if self:seedsShort() then
		local r = R_GETSEEDS
		local body = mix(STORE_COL, WHITE, (sin(self.t * 5) + 1) * 0.08)
		c:button("", r[1], r[2], r[3], r[4], body, self.hoverSeeds and not self.inputTouch, false)
		local label = "GET SEEDS"
		local sS = Art.get("seed")
		local w = sS.w + 3 + Canvas.textWidth(label)
		local lx = r[1] + floor((r[3] - w) / 2)
		local ty = r[2] + floor((r[4] - Font.HEIGHT - 2) / 2)
		c:blit(sS, lx, ty)
		c:text(label, lx + sS.w + 3, ty, WHITE, { outline = O })
	end
end

------------------------------------------------------------------ update
function Shop:openTree(v: boolean)
	if not self.tree then return end
	if self.tree.open ~= v then
		self.tree.open = v
		self.ctx.sfx(v and "open" or "close")
	end
end

function Shop:update(dt, input)
	local ctx, d = self.ctx, self.ctx.data
	self.t += dt
	self.inputTouch = input.touch
	self:layout()
	self.statsT += dt
	local pv = ctx.premium and ctx.premium.version
	if self.statsT > 0.5 or pv ~= self.premVer then
		-- a purchase (premium.version) takes effect at once; boosts running out are caught by the 0.5 s refresh
		self.statsT = 0
		self.premVer = pv
		self.stats = ctx.stats()
		self.bandDirty = true -- picks up lantern edits made outside the shop
		self:separateCollector() -- LUCKY BIN bought while in the shop
	end
	self:refreshCosmetics()
	self.store:poll(dt)
	if self.newPegT then
		self.newPegT -= dt
		if self.newPegT <= 0 then self.newPeg, self.newPegT = nil, nil end
	end

	-- intro fruits into the hopper
	local intro = self.introFruits
	local j = 1
	while j <= #intro do
		local f = intro[j]
		f.t += dt
		if f.t >= f.dur then
			self.hidden = max(0, self.hidden - f.share)
			self:sfx("snap", 0.04)
			self.hopperBump = 0.1
			intro[j] = intro[#intro]
			intro[#intro] = nil
		else
			j += 1
		end
	end
	if #intro == 0 then self.hidden = 0 end

	-- fast-forward (2026-12-10, long hunts bring 3-5x the fruit): the sale plays at normal speed for 1.5 s, then speeds up
	-- to x4 while fruit, bottles or throws are left, so a visit's sale takes a few seconds instead of half a minute
	local busy = (self.stockTotal or 0) > 0 or #self.bottles > 0 or #self.flying > 0 or #self.ready > 0
	self.ffT = busy and (self.ffT or 0) + dt or 0
	local ff = 1 + 3 * math.clamp((self.ffT - 1.5) / 1.5, 0, 1)
	self.ff = ff
	self:juice(dt * ff)

	self:rankKinds()
	self:updateStand(dt * ff)

	-- timers
	for i = 1, NPEG do
		local f = self.pegFlash[i]
		if f > 0 then self.pegFlash[i] = f - dt end
		local p = self.pegPop[i]
		if p > 0 then self.pegPop[i] = p - dt end
	end
	for _, lab in self.spotLab do
		if lab.t > 0 then
			lab.t -= dt
			lab.pop -= dt
			if lab.t <= 0 then lab.v = 0 end
		end
	end
	if self.spoutPuff then self.spoutPuff -= dt end
	if self.hopperBump then self.hopperBump -= dt end
	if self.cardPop and self.cardPop > 0 then self.cardPop = max(0, self.cardPop - dt) end
	if self.denyT then self.denyT -= dt end
	if self.toast then
		self.toast.t -= dt
		if self.toast.t <= 0 then self.toast = nil end
	end
	if self.reborn then
		self.reborn.t -= dt
		if self.reborn.t <= 0 then self.reborn = nil end
	end

	-- merged floating numbers over the lanterns (firework payouts)
	self.flushT += dt
	if self.flushT >= 0.45 then
		self.flushT = 0
		for i = 1, NPEG do
			local v = self.pegPend[i]
			if v > 0 then
				local lx, ly = Street.lanternPos(i)
				-- start inside the street (row-0 labels used to rise into the top buttons), no overlaps
				self:popLabel(lx, math.max(ly - 9, SIY0 + 22), "+" .. Font.num(v), GOLD, { life = 0.6, vy = -20 })
				self.pegPend[i] = 0
			end
		end
	end
	self.fx:update(dt)

	-- money counter
	local diff = d.money - self.shownMoney
	if abs(diff) < 1 then self.shownMoney = d.money else self.shownMoney += diff * min(1, dt * 7) end

	-- saves
	self.saveT = (self.saveT or 0) + dt
	if (self.saveSoon and #self.bottles == 0 and #self.flying == 0 and #self.ready == 0) or self.saveT > 10 then
		self.saveSoon = false
		self.saveT = 0
		d.lastSeen = os.time()
		ctx.save()
	end

	self:tutUpdate(dt)

	-- overlays get input first
	local boardHidden = self.vendOpen or (self.tree and self.tree.open) or (self.map and self.map.open)
	if not boardHidden then
		self.animClock += dt
	end
	self:runAnims()

	self:padNav(dt, input) -- gamepad: puts the focused button's point into input.x / y
	local x, y = input.x, input.y
	local mouse = not input.touch
	self.hover = nil
	Daily.poll(ctx)
	local ov = self:overlay()
	if ov then
		ov:update(dt, input)
		if self.tree and self.tree.open then self.tree:update(dt, self:blankInput(input)) end
		return
	end
	local closeKey = input.keys[Enum.KeyCode.ButtonB]
	if self.vendOpen then
		if closeKey then
			self.vendOpen = false
			ctx.sfx("close")
			return
		end
		self.hoverClose = hit(R_VCLOSE, x, y)
		self:updateVending(input)
		if self.tree and self.tree.open then self.tree:update(dt, self:blankInput(input)) end
		return
	end
	if self.map and self.map.open then
		if closeKey and self.map.close then
			self.map:close()
			return
		end
		self.map:update(dt, input)
		return
	end
	-- the daily reward pops up once per session (after the hunt loot has landed in the hopper)
	if self.t > 0.8 and #self.introFruits == 0 and not Tutorial.active(d) and Daily.takeAutoOpen(ctx) then
		self.daily:show()
		return
	end
	-- rebirth offer (2026-12-08, user: "пусть предлагает игроку еще перерождение когда он заполняет его условия"):
	-- once per rebirth level, the first time its goal is met, the REBIRTH overlay opens by itself
	if self.t > 1 and #self.introFruits == 0 and not Tutorial.active(d) and not ctx.noRebirthOffer and d.rbOffer ~= (d.rebirths or 0)
		and Rebirth.ready(ctx) then
		d.rbOffer = d.rebirths or 0
		ctx.save()
		self.rebirth:showOffer()
		return
	end

	local treeOpen = self.tree and self.tree.open
	-- STORE / NIGHT SHIFT+ stay hidden until the first-session tutorial is over
	local storeShown = not treeOpen and not Tutorial.active(d)
	local overUI = hit(R_SHOP, x, y) or hit(R_UPG, x, y) or hit(R_VEND, x, y) or hit(R_MAP, x, y) or hit(R_HUNT, x, y)
		or hit(R_QUEST, x, y) or hit(R_BLADES, x, y) or hit(R_REBIRTH, x, y) or hit(R_DAILY, x, y) or hit(R_BOARD, x, y)
		or hit(R_SET, x, y)
		or (storeShown and (hit(R_STORE, x, y) or hit(R_NIGHT, x, y)))
	-- gamepad binds: X = GO HUNT, Y = UPGRADES, LB = maps, RB = STORE, B = back from the upgrades
	if input.device == "pad" then
		local pk = input.keys
		if pk[Enum.KeyCode.ButtonX] then
			self:goHunt()
			return
		elseif pk[Enum.KeyCode.ButtonY] then
			self:openTree(not treeOpen)
			return
		elseif pk[Enum.KeyCode.ButtonL1] and self.map then
			self.map.open = true
			ctx.sfx("open")
			return
		elseif pk[Enum.KeyCode.ButtonR1] and storeShown then
			self:openStore("boosts")
			return
		elseif pk[Enum.KeyCode.ButtonB] and treeOpen then
			self:openTree(false)
			return
		end
	end
	if self.tree and self.tree.open then
		local consumed = self.tree:update(dt, overUI and self:blankInput(input) or input)
		if consumed then return end
	end

	local vendOK = (self.stats.vendor or 0) > 0
	if mouse then
		if hit(R_SHOP, x, y) then self.hover = "shop"
		elseif hit(R_UPG, x, y) then self.hover = "upg"
		elseif hit(R_HUNT, x, y) then self.hover = "hunt"
		elseif hit(R_MAP, x, y) then self.hover = "map"
		elseif hit(R_QUEST, x, y) then self.hover = "quests"
		elseif hit(R_BLADES, x, y) then self.hover = "blades"
		elseif hit(R_REBIRTH, x, y) then self.hover = "rebirth"
		elseif hit(R_DAILY, x, y) then self.hover = "daily"
		elseif hit(R_BOARD, x, y) then self.hover = "board"
		elseif hit(R_SET, x, y) then self.hover = "set"
		elseif storeShown and hit(R_STORE, x, y) then self.hover = "store"
		elseif storeShown and hit(R_NIGHT, x, y) then self.hover = "night"
		elseif vendOK and hit(R_VEND, x, y) then self.hover = "vend" end
	end
	local keys = input.keys
	if input.pressed then
		if hit(R_SHOP, x, y) then
			self:openTree(false)
		elseif hit(R_UPG, x, y) then
			self:openTree(not (self.tree and self.tree.open))
		elseif hit(R_HUNT, x, y) then
			self:goHunt()
		elseif hit(R_QUEST, x, y) then
			self.quests:show()
		elseif hit(R_BLADES, x, y) then
			self.blades:show()
		elseif hit(R_REBIRTH, x, y) then
			self.rebirth:show()
		elseif hit(R_DAILY, x, y) then
			self.daily:show()
		elseif hit(R_BOARD, x, y) then
			self.board:show()
		elseif hit(R_SET, x, y) then
			self.settings:show()
		elseif storeShown and hit(R_STORE, x, y) then
			self:openStore("boosts")
		elseif storeShown and hit(R_NIGHT, x, y) then
			self:pressNight()
		elseif hit(R_MAP, x, y) then
			if self.map then
				self.map.open = true
				ctx.sfx("open")
			end
		elseif vendOK and hit(R_VEND, x, y) then
			self.vendOpen = true
			self.vendHover = nil
			self.cardPop = 0.2
			ctx.sfx("open")
		end
	end
	if keys[Enum.KeyCode.U] then
		self:openTree(not (self.tree and self.tree.open))
	elseif keys[Enum.KeyCode.Space] or keys[Enum.KeyCode.H] then
		self:goHunt()
	end
end

------------------------------------------------------------------ gamepad focus (no cursor)
-- 2026-12-08, user: "на геймпаде сделай так, что в магазине не появлялся курсор и все выбирался селектом, добавь
-- бинды к кнопкам". Each frame: pick the surface that gets input (same order as update), list its targets, let
-- PadNav move the focus (D-pad / left stick) and write its point into input.x / y. ButtonA then presses it through
-- the normal hit tests. Overlays are scanned through their own hitTest.
function Shop:padNav(dt: number, input)
	local nav = self.nav
	input.padNav = input.device == "pad"
	if not input.padNav then return end
	local d = self.ctx.data
	local ov = self:overlay()
	if ov then
		nav:surface(ov, ov.px + floor(ov.pw / 2), ov.py + floor(ov.ph / 2))
		if nav:needScan(dt, input) then
			nav:begin()
			local cx, cy, cw, ch = ov:closeRect()
			local lx0, ly0, lx1, ly1
			if ov.padList then lx0, ly0, lx1, ly1 = ov:padList() end
			nav:scan(function(px, py)
				if Overlay.inside(px, py, cx, cy, cw, ch) then return "close" end
				return ov:hitTest(px, py)
			end, ov.px, ov.py, ov.px + ov.pw - 1, ov.py + ov.ph - 1, 4, function(px, py)
				if lx0 and px >= lx0 and px <= lx1 and py >= ly0 and py <= ly1 then return "list" end
				return "panel"
			end)
		end
		nav:update(dt, input, function(dy)
			local sc, mx = ov.scroll, ov.maxScroll
			if sc == nil then return false end
			return (dy < 0 and sc > 0) or (dy > 0 and sc < (mx or 0))
		end)
		local wh = nav:wheel()
		if wh ~= 0 then input.wheel = wh end
		return
	end
	if self.vendOpen then
		nav:surface("vend", W / 2, VP[2] + 60)
		nav:begin()
		for k = 1, #self.cards do
			local cx, cy = self:cardRect(k)
			nav:add(k, cx, cy, CARD_W, CARD_H)
		end
		nav:addRect("close", R_VCLOSE)
		if self:seedsShort() then nav:addRect("seeds", R_GETSEEDS) end
		nav:update(dt, input)
		return
	end
	if self.map and self.map.open then
		nav:surface("map", W / 2, H / 2)
		if nav:needScan(dt, input) then
			nav:begin()
			local m = self.map
			nav:scan(function(px, py) return m:hitTest(px, py) end, 0, 0, W - 1, H - 1, 4)
		end
		nav:update(dt, input)
		return
	end
	local tree = self.tree
	local treeOpen = tree and tree.open
	-- the tree builds its visible nodes and resets its camera on its first open frame: do that now, before listing
	if treeOpen and not tree.wasOpen then tree:update(0, self:blankInput(input)) end
	local hx, hy = R_HUNT[1] + 50, R_HUNT[2] + 12 -- main: GO HUNT first; upgrades: the root node
	if treeOpen then hx, hy = tree:padHome() end
	nav:surface(treeOpen and "tree" or "main", hx, hy)
	nav:begin()
	local storeShown = not treeOpen and not Tutorial.active(d)
	nav:addRect("shop", R_SHOP)
	nav:addRect("upg", R_UPG)
	nav:addRect("hunt", R_HUNT)
	nav:addRect("quests", R_QUEST)
	nav:addRect("blades", R_BLADES)
	nav:addRect("rebirth", R_REBIRTH)
	nav:addRect("daily", R_DAILY)
	nav:addRect("board", R_BOARD)
	nav:addRect("set", R_SET)
	if self.map then nav:addRect("map", R_MAP) end
	if (self.stats.vendor or 0) > 0 then nav:addRect("vend", R_VEND) end
	if storeShown then
		nav:addRect("store", R_STORE)
		nav:addRect("night", R_NIGHT)
	end
	if treeOpen and tree.padTargets then tree:padTargets(nav) end
	nav:update(dt, input)
	-- the focused upgrade node scrolls into view
	if treeOpen and nav.cur and nav.cur.g == "tree" and tree.padFollow then
		local px, py = tree:padFollow(nav.cur.id)
		if px then input.x, input.y = px, py end
	end
end

-- the open store / quests / blades / daily / leaderboard / controls overlay (they eat all input)
function Shop:overlay()
	if self.store.open then return self.store end
	if self.quests.open then return self.quests end
	if self.blades.open then return self.blades end
	if self.rebirth.open then return self.rebirth end
	if self.daily.open then return self.daily end
	if self.board.open then return self.board end
	if self.settings.open then return self.settings end
	return nil
end

function Shop:blankInput(input)
	local b = self.blank
	b.x, b.y, b.touch = input.x, input.y, input.touch
	return b
end

function Shop:goHunt()
	if self.leaving then return end
	if Tutorial.step(self.ctx.data) == Tutorial.AGAIN then Tutorial.finish(self.ctx.data) end
	self.leaving = true
	self.ctx.sfx("click")
	self.ctx.goWipe("Hunt", { map = self.ctx.data.map })
end

------------------------------------------------------------------ rebirth (Rebirth overlay hooks)
-- right before Config.doRebirth: nothing on the stand may pay out after the coins are reset
function Shop:beforeRebirth()
	self.bottles, self.flying, self.introFruits, self.ready, self.rockets = {}, {}, {}, {}, {}
	self.throwT = nil
	self.hidden = 0
	self.squeezing = false
	self.acc = 0
end

-- right after: a fresh shop for map 1 (lanterns / customers rebuilt from the reset data.pegs / bins), then a flash
-- and a banner
function Shop:afterRebirth(n: number)
	self.pegShow, self.binShow = {}, {}
	self.anims, self.animTail = {}, 0
	table.clear(self.spotLab)
	for i = 1, NPEG do
		self.pegFlash[i], self.pegPop[i], self.pegSpec[i], self.pegPend[i] = 0, 0, 0, 0
	end
	self.newPeg, self.newPegT = nil, nil
	self.pileSpr, self.pileN, self.pileT = nil, nil, nil
	self.lastJuice = nil
	self.toast = nil
	self.forceKind = nil
	self.leavers = {}
	if self.tree then
		self.tree.open = false
		self.tree.wasOpen = false -- next open recenters on the (now tiny) tree
	end
	if self.map then self.map.open = false end
	self.vendOpen = false
	self:enter({ rebirth = n })
	local coins, dmg = Config.rebirthMults(n)
	self.reborn = { t = 3.2, n = n, coins = coins, dmg = dmg }
	self.fx = Fx.new() -- drop the old stand's floating payouts
	local cx, cy = BX + floor(BW / 2), BY + floor(BH / 2)
	self.fx:burst(cx, cy, PURPLE, 40, 160)
	self.fx:burst(cx, cy, GOLD, 30, 130)
	self.fx:burst(cx, cy, WHITE, 16, 90)
	self.fx:ring(cx, cy, 6, 90, PURPLE, 0.5)
	self.fx:ring(cx, cy, 4, 60, GOLD, 0.4)
	self.fx:shake(3, 0.35)
end

-- full-screen white flash fading out, then a banner over the board with the new multipliers
function Shop:drawReborn(c)
	local r = self.reborn
	if not r then return end
	local age = 3.2 - r.t
	if age < 0.5 then c:rect(0, 0, W, H, WHITE, 1 - age / 0.5) end
	local k = min(1, age / 0.25)
	local bw, bh = 236, 66
	local bx = BX + floor((BW - bw) / 2)
	local by = BY + 40 - floor((1 - k) * (1 - k) * 24)
	if r.t < 0.3 and floor(r.t * 20) % 2 == 0 then return end
	c:panel(bx, by, bw, bh, mix(hex(0x3A2458), PURPLE, 0.25))
	c:frame(bx - 1, by - 1, bw + 2, bh + 2, mix(GOLD, WHITE, (sin(self.t * 8) + 1) * 0.3))
	c:text("REBIRTH " .. r.n .. "!", bx + floor(bw / 2), by + 6, GOLD, { outline = O, align = "center", scale = 2 })
	local line = "COINS " .. Rebirth.mult(r.coins) .. "   DAMAGE " .. Rebirth.mult(r.dmg)
	c:text(line, bx + floor(bw / 2), by + 32, hex(0x8AE65A), { outline = O, align = "center" })
	c:text("BACK TO " .. string.upper(Config.Maps[1].name), bx + floor(bw / 2), by + 47, WHITE, { outline = O, align = "center" })
end

------------------------------------------------------------------ draw
local RUSH_COL = hex(0xD8283A)
local ROCKET_COL = hex(0xE0302A)

-- the street over the baked backdrop: lanterns, samurai, counter, customers, thrown bottles, payout labels
function Shop:drawStreet(c)
	local d = self.ctx.data
	local pegs = d.pegs
	local t = self.t
	local pegShow, pegFlash, pegPop = self.pegShow, self.pegFlash, self.pegPop
	local drawLantern = Street.drawLantern
	-- lanterns
	for i = 1, NPEG do
		local p = pegs[i]
		local tier, kind = p.tier or 0, p.kind
		local ov = pegShow[i]
		if ov then tier, kind = ov.tier, ov.kind end
		local pop = pegPop[i]
		if pop > 0 then
			drawLantern(c, i, tier, kind, pop > 0.2, pop, t)
		else
			drawLantern(c, i, tier, kind, pegFlash[i] > 0, 0, t)
		end
	end
	-- the lantern a Robux token just hung: pulsing ring for a moment
	if self.newPeg and self.newPegT and not pegShow[self.newPeg] then
		local lx, ly = Street.lanternPos(self.newPeg)
		c:ring(lx, ly, 7 + floor((t * 8) % 4), GOLD)
	end
	-- bottles hopping from the machine onto the counter: behind the sign, the samurai and the counter (they land
	-- behind the counter front and reappear as counter bottles); the spout (drawMachine) covers their start
	do
		local skin = self.bottleSkin or "default"
		for _, b in self.flying do
			local s = bottleRot(b.f, b.rot, skin)
			c:blit(s, floor(b.x) - s.rad, floor(b.y) - s.rad)
		end
	end
	-- RUSH HOUR (LUCKY BOTTLES boost): a red sign over the stall
	if self.stats.luckyBottles then
		local label = "RUSH HOUR"
		local lw = Canvas.textWidth(label, 1, true)
		local sx, sy = 324 - floor(lw / 2) - 4, 89 + ((floor(t * 3) % 2 == 0) and 0 or -1)
		local col = mix(RUSH_COL, WHITE, (sin(t * 6) + 1) * 0.1)
		c:rect(sx, sy, lw + 8, 12, O)
		c:rect(sx + 1, sy + 1, lw + 6, 10, col)
		c:rect(sx + 1, sy + 1, lw + 6, 1, mix(col, WHITE, 0.4))
		c:text(label, sx + 4, sy + 3, PALE, { small = true })
	end
	-- samurai behind the counter, bottles waiting on it
	local skin = self.bottleSkin or "default"
	local throwT = self.throwT
	local winding = throwT ~= nil and throwT < 0.5
	Street.drawSamurai(c, self.samSkin, throwT, winding and self.throwF and plainBottle(self.throwF, skin) or nil)
	Street.drawCounter(c, self.boardTheme)
	local q = self.ready
	local first = winding and 2 or 1 -- the first one is in the samurai's hand
	local nq = min(#q, COUNTER_SHOW + first - 1)
	for i = first, nq do
		c:blit(plainBottle(q[i].f, skin), CT.x1 - 7 - (i - first) * 7, CT.y - 10)
	end
	-- walk-ins first, in a back lane 4 px up that eases onto the feet line over the last 12 px (they pass behind the
	-- waiting line instead of merging into it), then the customers at their spots, then the leavers in the front lane
	local o = self.custOpt
	local looks = self.kindLook
	for pass = 1, 2 do
	for s = 1, NSPOT do
		local cu = self.custs[s]
		if cu and (cu.state == "walkin") == (pass == 1) then
			local catch = cu.pend > 0 or cu.catchT > 0
			o.t = t + s * 0.37
			o.catch = catch
			o.happy = cu.state == "happy"
			o.walk = (cu.state == "walkin") and cu.walk or nil
			o.flip = cu.flip and cu.state == "wait" and not catch
			o.bottle = (cu.holdF and (cu.catchT > 0 or not catch)) and plainBottle(cu.holdF, skin) or nil
			o.drink = false
			o.flash = cu.flashT > 0 and floor(t * 20) % 2 == 0
			o.gy = (pass == 1) and (GY - 4 + floor(4 * math.clamp(1 - (cu.spot - cu.x) / 12, 0, 1))) or nil
			Street.drawCustomer(c, cu.x, looks[cu.k] or "kid", o)
		end
	end
	end
	for _, L in self.leavers do
		o.t = L.t
		o.catch = false
		o.happy = false
		o.walk = L.walk
		o.flip = true
		o.bottle = L.f and plainBottle(L.f, skin) or nil
		o.drink = L.f ~= nil and (L.t % 1.6) > 0.9
		o.flash = false
		o.gy = LANE_GY
		Street.drawCustomer(c, L.x, L.look, o)
	end
	-- thrown bottles (LUCKY BOTTLES: a little clover sparkle hops between them) and firework rockets
	c:setClip(SIX0, SIY0, SIX1, SIY1)
	local lucky = self.stats.luckyBottles
	local tick = floor(t * 6)
	for bi, b in self.bottles do
		if b.t > 0 then
			local s = bottleRot(b.f, b.rot, skin)
			local bx, by = floor(b.x), floor(b.y)
			c:blit(s, bx - s.rad, by - s.rad)
			if lucky and (bi + tick) % 6 == 0 then
				local sx, sy = bx + 3, by - 5
				c:px(sx, sy - 1, CLOVER_G)
				c:px(sx - 1, sy, CLOVER_G)
				c:px(sx + 1, sy, CLOVER_G)
				c:px(sx, sy + 1, CLOVER_G)
				c:px(sx, sy, CLOVER_L)
			end
		end
	end
	for _, r in self.rockets do
		local k = r.t / r.dur
		local x, y = floor(r.x0 + (r.x1 - r.x0) * k), floor(r.y0 + (r.y1 - r.y0) * k * k)
		c:rect(x - 1, y - 2, 3, 5, O)
		c:rect(x, y - 1, 1, 3, ROCKET_COL)
		c:px(x, y - 2, WHITE)
	end
	-- merged payout per customer spot (wide labels alternate rows so neighbours never overlap)
	local coin = Art.get("coin")
	for s = 1, NSPOT do
		local lab = self.spotLab[s]
		if lab and lab.t > 0 and lab.v > 0 and (lab.t > 0.2 or floor(lab.t * 25) % 2 == 0) then
			local lx, ly, _, str = self:spotLabelRect(s, lab)
			c:blit(coin, lx, ly)
			c:text(str, lx + coin.w + 2, ly, PALE, { small = true, outline = O })
		end
	end
	c:setClip()
end

function Shop:drawMachine(c)
	local d = self.ctx.data
	local st = self.stats
	local shake = (self.active and floor(self.t * 24) % 2 == 0) and 1 or 0
	local mx, my = MX + shake, MY
	local spouts = math.clamp(st.spouts or 1, 1, #SPOUTS)
	-- extra spout pipes (left side)
	for k = 2, spouts do
		local sy = MY + SPOUTS[k][2]
		c:rect(mx, sy - 4, 20, 5, O)
		c:rect(mx + 1, sy - 3, 18, 3, hex(0x9AA0B0))
		c:rect(mx + 1, sy - 3, 18, 1, hex(0xD8DCE8))
		c:rect(mx, sy - 4, 4, 6, O)
		c:rect(mx + 1, sy - 3, 2, 4, hex(0x7A8090))
	end
	if hasSprite("machine") then
		local s = Art.get("machine")
		c:blit(s, mx, my)
	else
		-- placeholder machine
		c:panel(mx + 8, my, 88, 40, hex(0x9AA0B0))
		c:panel(mx + 18, my + 40, 68, 118, hex(0xC8502E))
		c:rect(mx, my + 42, 18, 6, hex(0x9AA0B0))
		c:rect(mx + 22, my + 158, 10, 10, O)
		c:rect(mx + 72, my + 158, 10, 10, O)
	end
	-- bottle windows: a bottle filling with the current juice
	local juice = self.lastJuice
	if juice and (self.active or #self.flying > 0) then
		local s = bottleSprite(juice, self.bottleSkin or "default")
		local bob = floor(self.t * 6) % 2
		c:blit(s, mx + 52, my + 87 + bob, OPT_C2)
		c:blit(s, mx + 52, my + 123 + (1 - bob), OPT_C2)
	end
	-- counter
	local txt = Font.num(self.processed) .. "/" .. Font.num(self.batchTotal)
	if #self.introFruits > 0 then txt = "0/" .. Font.num(self.batchTotal) end
	local tw = Canvas.textWidth(txt)
	if tw > 48 then -- wider than the counter window: dark plate behind it
		c:panel(mx + 52 - floor(tw / 2) - 4, my + 49, tw + 8, 18, hex(0x2A2230))
	end
	c:text(txt, mx + 52, my + 54, WHITE, { align = "center", outline = O })
	-- hopper pile
	local total = max(0, self.stockTotal - self.hidden)
	local n = min(MAX_PILE, total, math.ceil(sqrt(total) * 1.6))
	if n > 0 then
		if not self.pileT or self.t - self.pileT > 0.5 or self.pileN ~= n then
			self:buildPile(n)
		end
		local jit = self.active and (floor(self.t * 14) % 2) or 0
		local bump = (self.hopperBump and self.hopperBump > 0) and -1 or 0
		c:setClip(mx + 4, my - 30, mx + MW - 4, my + 32)
		for i = n, 1, -1 do
			local slot = PILE[i]
			local s = self.pileSpr[i]
			if s then
				local jx = (jit == 1 and (i % 3) - 1) or 0
				local jy = (jit == 1 and ((i + 1) % 2)) or 0
				c:blit(s, mx + slot[1] + jx, my + slot[2] + jy + bump, OPT_C)
			end
		end
		c:setClip()
	end
	-- spout puff
	if self.spoutPuff and self.spoutPuff > 0 then
		local sp = SPOUTS[self.spoutNext or 1]
		c:disc(MX + sp[1] - 2, MY + sp[2], 2, WHITE, 0.6)
	end
end

function Shop:buildPile(n: number)
	self.pileT, self.pileN = self.t, n
	local d = self.ctx.data
	-- distribute slots by stock share (top rows = rarest, so the pile shows variety)
	local list = {}
	for id, cnt in d.stock do
		local f = Config.FruitIndex[id]
		if f and cnt > 0 then table.insert(list, { f, cnt }) end
	end
	table.sort(list, function(a, b) return a[1].index < b[1].index end)
	local total = 0
	for _, e in list do total += e[2] end
	local spr = {}
	local k = 1
	for li, e in list do
		local share = (li == #list) and (n - k + 1) or max(1, floor(e[2] / total * n + 0.5))
		for _ = 1, share do
			if k > n then break end
			spr[k] = Art.get(e[1].sprite)
			k += 1
		end
	end
	-- stable shuffle so colors mix
	local r = Art.rng(n * 31 + #list)
	for i = #spr, 2, -1 do
		local jj = r(1, i)
		spr[i], spr[jj] = spr[jj], spr[i]
	end
	self.pileSpr = spr
end

-- left column layout, recomputed every frame (ctx.safe changes on resize / rotation)
function Shop:layout()
	local safe = self.ctx.safe
	local top = 4
	if safe and (safe.x or 0) > COL_X then top = max(4, (safe.y or 0) + 2) end
	local L = self.L
	if not L then
		L = {}
		self.L = L
	end
	L.coinY = top
	local y = top + 22
	L.seeds = ((self.ctx.data.seeds or 0) > 0) or ((self.stats.vendor or 0) > 0)
	if L.seeds then
		L.seedY = y
		y += 22
	end
	L.stockY = y + 2
	L.shelfY = y + 14
	local ty = max(126, y + 30)
	R_SHOP[2], R_UPG[2] = ty, ty + 26
	L.shopY, L.upgY = ty, ty + 26
	L.mapY = ty + 54
end

function Shop:drawLeft(c)
	local d = self.ctx.data
	local L = self.L
	local treeOpen = self.tree and self.tree.open
	-- coins
	local cy = L.coinY
	c:panel(COL_X, cy, COL_W, 20, hex(0x4A2E1C))
	local coin = Art.get("coin")
	c:blit(coin, COL_X + 5, cy + 6)
	local moneyW = c:text(Font.num(self.shownMoney), COL_X + 16, cy + 5, PALE, { outline = O })
	-- rebirth coin multiplier chip ("x2") at the right end of the coin counter
	local rb = d.rebirths or 0
	if rb > 0 then
		local label = Rebirth.mult((Config.rebirthMults(rb)))
		local cw = Canvas.textWidth(label, 1, true) + 6
		local chx = COL_X + COL_W - cw - 3
		if COL_X + 16 + moneyW + 2 <= chx then
			c:rect(chx, cy + 4, cw, 12, O)
			c:rect(chx + 1, cy + 5, cw - 2, 10, PURPLE)
			c:rect(chx + 1, cy + 5, cw - 2, 1, mix(PURPLE, WHITE, 0.4))
			c:text(label, chx + 3, cy + 6, WHITE, { small = true })
		end
	end
	-- seeds
	if L.seeds then
		local sy = L.seedY
		c:panel(COL_X, sy, COL_W, 20, hex(0x4A2E1C))
		local seed = Art.get("seed")
		c:blit(seed, COL_X + 5, sy + 5)
		c:text(tostring(d.seeds or 0), COL_X + 16, sy + 5, hex(0xFFE08A), { outline = O })
	end
	-- stock waiting
	local left = max(0, self.stockTotal - self.hidden)
	if left > 0 then
		c:text("STOCK " .. Font.num(left), COL_X + 2, L.stockY, hex(0xE8D8B8), { outline = O })
	end
	-- shelf decor
	if hasSprite("shelf") then
		local s = Art.get("shelf")
		c:blit(s, COL_X + floor((COL_W - s.w) / 2), L.shelfY)
	end
	-- tabs (big, stacked) between the shelf and the map name
	c:button("STAND", R_SHOP[1], R_SHOP[2], R_SHOP[3], R_SHOP[4], treeOpen and WOOD or WOOD_ON, self.hover == "shop", not treeOpen)
	c:button("UPGRADES", R_UPG[1], R_UPG[2], R_UPG[3], R_UPG[4], treeOpen and WOOD_ON or WOOD, self.hover == "upg", treeOpen)
	-- vending
	local vendOK = (self.stats.vendor or 0) > 0
	if vendOK then
		local hov = self.hover == "vend"
		if hasSprite("vending") then
			local s = Art.get("vending")
			if hov then c:outline(s, R_VEND[1], R_VEND[2], WHITE) end
			c:blit(s, R_VEND[1], R_VEND[2])
		else
			c:panel(R_VEND[1], R_VEND[2], R_VEND[3], R_VEND[4], hov and hex(0xD04848) or hex(0xB83A3A))
			c:rect(R_VEND[1] + 5, R_VEND[2] + 6, 24, 26, hex(0x3A5A7A))
		end
		if (d.seeds or 0) >= self:cheapestCard() then
			local bx, by = R_VEND[1] + R_VEND[3] - 2, R_VEND[2] + 1 + ((floor(self.t * 3) % 2 == 0) and 0 or -1)
			c:disc(bx, by + 4, 7, O)
			c:disc(bx, by + 4, 6, RED)
			c:text("!", bx + 1, by, WHITE, { align = "center" })
		end
	end
	-- map button
	local hovM = self.hover == "map"
	if hasSprite("mapicon") then
		local s = Art.get("mapicon")
		local mx, my = R_MAP[1] + floor((R_MAP[3] - s.w) / 2), R_MAP[2] + floor((R_MAP[4] - s.h) / 2)
		if hovM then c:outline(s, mx, my, WHITE) end
		c:blit(s, mx, my)
	else
		c:button("MAP", R_MAP[1], R_MAP[2], R_MAP[3], R_MAP[4], WOOD, hovM, false)
	end
	local mname = string.upper(Config.Maps[d.map or 1].name)
	if Canvas.textWidth(mname) <= COL_W + 4 then
		c:text(mname, COL_X + floor(COL_W / 2), L.mapY, WHITE, { outline = O, align = "center" })
	else
		-- long names of the late maps ("CLOCKWORK TOWN", "INFINITY GARDEN") would run into the board: two small lines
		local a, b = string.match(mname, "^(.-)%s+(%S+)$")
		c:text(a or mname, COL_X + floor(COL_W / 2), L.mapY - 2, WHITE, { outline = O, align = "center", small = true })
		if b then c:text(b, COL_X + floor(COL_W / 2), L.mapY + 8, WHITE, { outline = O, align = "center", small = true }) end
	end
end

-- NIGHT SHIFT+: not owned -> Roblox purchase prompt; owned -> reminder of what it does
------------------------------------------------------------------ first-session tutorial (Tutorial.luau)
-- the node the tutorial points at: Sharp Edge while it is unbought and affordable, else the cheapest open node
function Shop:tutNode()
	local tree = self.tree
	if not tree then return nil, false end
	local d = self.ctx.data
	local money = d.money or 0
	local dmg = Config.TreeIndex.dmg
	if dmg and (d.tree.dmg or 0) == 0 and money >= Config.nodeCost(dmg, 0) then return dmg, true end
	local best, bestCost = nil, math.huge
	for _, n in Config.Tree do
		local lv = d.tree[n.id] or 0
		if lv < n.max and tree:isVisible(n) and not tree:isLocked(n) then
			local cost = Config.nodeCost(n, lv)
			if cost < bestCost then best, bestCost = n, cost end
		end
	end
	return best, best ~= nil and money >= bestCost
end

function Shop:tutBusy(): boolean
	return self.stockTotal > 0 or #self.bottles > 0 or #self.flying > 0 or #self.ready > 0 or #self.rockets > 0
		or #self.introFruits > 0
end

function Shop:tutUpdate(dt: number)
	local d = self.ctx.data
	local s = Tutorial.step(d)
	if s >= Tutorial.DONE then return end
	self.tutT = (self.tutT or 0) + dt
	if (d.runs or 0) >= Tutorial.MAX_RUNS then
		Tutorial.finish(d)
		return
	end
	if s == Tutorial.HUNT and (d.runs or 0) > 0 then
		Tutorial.set(d, Tutorial.JUICE)
		s, self.tutT = Tutorial.JUICE, 0
	end
	if s == Tutorial.JUICE then
		-- machine + board explained; move on once the coins are in (or an upgrade is affordable for a while)
		local _, afford = self:tutNode()
		if (not self:tutBusy() and self.tutT > 1.5) or (afford and self.tutT > 8) then
			Tutorial.set(d, Tutorial.UPG)
			s = Tutorial.UPG
		end
	end
	if s == Tutorial.UPG and self.tree and self.tree.open then Tutorial.set(d, Tutorial.BUY) end
end

-- label on the far side of an arrow pointing left/right: x = the arrow tip
local function sideLabel(c, text: string, tipX: number, y: number, side: number, t: number)
	local w = Canvas.textWidth(text) + 14
	local cx = tipX + side * (Tutorial.ARROW_LEN + w / 2)
	Tutorial.label(c, text, cx, y - 9, t)
end

function Shop:drawTutorial(c)
	local d = self.ctx.data
	local s = Tutorial.step(d)
	if s >= Tutorial.DONE or self.leaving then return end
	if self:overlay() or self.vendOpen or (self.map and self.map.open) then return end
	local t = self.t
	local treeOpen = self.tree and self.tree.open
	local touch = self.ctx.input and self.ctx.input.touch
	local hx, hy = R_HUNT[1] + floor(R_HUNT[3] / 2), R_HUNT[2] - 4
	local function huntArrow(text: string, small: string?)
		Tutorial.frame(c, R_HUNT, t)
		Tutorial.arrow(c, hx, hy, "down", t)
		Tutorial.label(c, text, hx, hy - Tutorial.ARROW_LEN - (small and 28 or 18), t, small)
	end
	if s == Tutorial.HUNT then
		huntArrow("GO HUNT FOR FRUITS")
	elseif s == Tutorial.JUICE then
		if treeOpen then return end
		if #self.bottles == 0 and #self.flying == 0 and #self.ready == 0 then
			-- fruits are still falling into the hopper / being juiced
			local ax, ay = MX + 4, MY + 44
			Tutorial.arrow(c, ax, ay, "right", t)
			sideLabel(c, "FRUITS BECOME JUICE", ax, ay, -1, t)
		else
			-- bottles are thrown to the customers: point at the middle customer
			local ax, ay = Street.spotX(4) + floor(Street.SLOT_W / 2), GY - 44
			Tutorial.arrow(c, ax, ay, "down", t)
			Tutorial.label(c, "CUSTOMERS PAY FOR JUICE", ax, ay - Tutorial.ARROW_LEN - 18, t)
		end
	elseif s == Tutorial.UPG or (s == Tutorial.BUY and not treeOpen) then
		local _, afford = self:tutNode()
		if afford then
			Tutorial.frame(c, R_UPG, t)
			local ax, ay = R_UPG[1] + R_UPG[3] + 4, R_UPG[2] + floor(R_UPG[4] / 2)
			Tutorial.arrow(c, ax, ay, "left", t)
			sideLabel(c, "SPEND COINS ON UPGRADES", ax, ay, 1, t)
		elseif not self:tutBusy() then
			huntArrow("HUNT MORE FRUITS")
		end
	elseif s == Tutorial.BUY then
		local node, afford = self:tutNode()
		if node and afford then
			local cx, cy = self.tree:screenPos(node)
			local tipY = cy - 16
			c:setClip(92, 2, 360, 268)
			Tutorial.arrow(c, cx, tipY, "down", t)
			local text = node.id == "dmg" and "SHARP EDGE: +DAMAGE" or string.upper(node.name)
			Tutorial.label(c, text, cx, tipY - Tutorial.ARROW_LEN - 28, t, touch and "TAP IT TWICE TO BUY" or "CLICK IT TO BUY")
			c:setClip()
		else
			huntArrow("NEED MORE COINS", "HUNT AGAIN")
		end
	elseif s == Tutorial.AGAIN then
		huntArrow("NOW HUNT AGAIN!", "UPGRADES MAKE YOU STRONGER")
	end
end

function Shop:pressNight()
	local ctx = self.ctx
	if ctx.has and ctx.has("nightshift") then
		ctx.sfx("click")
		self.toast = { text = "NIGHT SHIFT+ ON: STAND WORKS WHILE YOU'RE AWAY, X2", t = 3 }
		return
	end
	local res = ctx.buy and ctx.buy("nightshift") or "soon"
	if res == "soon" then
		ctx.sfx("deny")
		self.toast = { text = "COMING SOON", t = 2 }
	elseif res == "granted" then
		ctx.sfx("claim")
	else
		ctx.sfx("buy")
	end
end

function Shop:drawNightButton(c)
	local ctx = self.ctx
	local r = R_NIGHT
	local owned = ctx.has and ctx.has("nightshift")
	local hov = self.hover == "night"
	local body = owned and mix(NIGHT_COL, hex(0x2A2A50), 0.5) or mix(NIGHT_COL, hex(0x6A6AC8), (sin(self.t * 2.4) + 1) * 0.12)
	c:button("", r[1], r[2], r[3], r[4], body, hov, false)
	-- twinkling stars on the button
	for i = 0, 4 do
		local tw = (sin(self.t * 3 + i * 1.7) + 1) * 0.5
		if tw > 0.55 then
			c:px(r[1] + 6 + ((i * 37) % (r[3] - 12)), r[2] + 4 + ((i * 11) % (r[4] - 9)), mix(body, WHITE, tw * 0.8))
		end
	end
	local icon = Art.get("pass_night")
	c:blit(icon, r[1] + 4, r[2] + floor((r[4] - icon.h) / 2))
	local tx = r[1] + 4 + icon.w + 3
	local cx = tx + floor((r[1] + r[3] - 4 - tx) / 2)
	c:text("NIGHT SHIFT+", cx, r[2] + 4, hex(0xFFE9A0), { small = true, outline = O, align = "center" })
	if owned then
		c:text("ACTIVE", cx, r[2] + 15, hex(0x8CF07A), { outline = O, align = "center" })
	else
		local item = Premium.Passes.nightshift
		local rob = Store.robuxIcon()
		local price = Font.num(item and item.robux or 0)
		local s = "X2 "
		local w = Canvas.textWidth(s) + rob.w + 2 + Canvas.textWidth(price)
		local x = cx - floor(w / 2)
		c:text(s, x, r[2] + 15, WHITE, { outline = O })
		x += Canvas.textWidth(s)
		c:blit(rob, x, r[2] + 15 + floor((9 - rob.h) / 2))
		c:text(price, x + rob.w + 2, r[2] + 15, WHITE, { outline = O })
	end
end

-- big gold STORE button on the wall above the board
function Shop:drawStoreButton(c)
	local r = R_STORE
	local hov = self.hover == "store"
	local body = mix(STORE_COL, WHITE, (sin(self.t * 3) + 1) * 0.06)
	c:button("", r[1], r[2], r[3], r[4], body, hov, false)
	local rob = Store.robuxIcon()
	local label = "STORE"
	local w = rob.w + 4 + Canvas.textWidth(label)
	local x = r[1] + floor((r[3] - w) / 2)
	local ty = r[2] + floor((r[4] - Font.HEIGHT - 2) / 2)
	c:blit(rob, x, ty + floor((9 - rob.h) / 2))
	c:text(label, x + rob.w + 4, ty, WHITE, { outline = O })
	-- glint sweeping over the button every few seconds
	local k = (self.t * 0.6) % 1
	if k < 0.35 then
		local gx = r[1] + 3 + floor(k / 0.35 * (r[3] + 10)) - 8
		for i = 0, r[4] - 7 do
			local px = gx + floor(i / 2)
			if px > r[1] + 2 and px < r[1] + r[3] - 3 then c:px(px, r[2] + 3 + i, mix(body, WHITE, 0.55)) end
		end
	end
end

-- running 15-minute boosts: icon + mm:ss chips left of the STORE button
local BOOST_CHIPS = { { "boost_coins", "coin", hex(0xB8862A) }, { "boost_seeds", "seed", hex(0x8A7A2A) }, { "boost_lucky", "clover", hex(0x3E8A3A) } }
function Shop:drawBoosts(c)
	local ctx = self.ctx
	if not ctx.boostLeft then return end
	local safe = ctx.safe
	local x = BX
	if safe and (safe.x or 0) > 0 and (safe.y or 0) > R_STORE[2] then x = max(x, safe.x + 4) end
	for _, e in BOOST_CHIPS do
		local left = ctx.boostLeft(e[1])
		if left > 0 then
			local icon = (e[2] == "clover" and not Art.has("clover")) and Store.CLOVER or Art.get(e[2])
			local str = Store.fmtClock(left)
			local w = 6 + icon.w + 3 + Canvas.textWidth(str) + 5
			if x < R_STORE[1] and x + w > R_NIGHT[1] - 4 then x = R_STORE[1] + R_STORE[3] + 4 end -- no room: right of STORE
			if x + w > W - 2 then break end
			local y = R_STORE[2] + 4
			c:panel(x, y, w, 20, e[3])
			c:blit(icon, x + 5, y + floor((20 - icon.h) / 2))
			local warn = left < 60 and floor(self.t * 4) % 2 == 0
			c:text(str, x + 6 + icon.w + 3, y + 5, warn and hex(0xFF8A7A) or PALE, { outline = O })
			x += w + 3
		end
	end
end

function Shop:draw(c)
	local d = self.ctx.data
	c:setOffset(0, 0)
	c:setClip()
	c:copyFrom(self.bg)
	self:layout()
	local treeOpen = self.tree and self.tree.open
	if treeOpen then
		self.tree:draw(c)
		c:setOffset(0, 0)
		c:setClip()
	else
		c:setOffset(self.fx.sx, self.fx.sy)
		c:setClip()
		self:drawStreet(c)
		self.fx:draw(c)
		c:setOffset(0, 0)
	end
	self:drawMachine(c)
	-- fruits flying into the hopper
	for _, f in self.introFruits do
		if f.t > 0 then
			local k = f.t / f.dur
			local x = f.x0 + (f.x1 - f.x0) * k
			local y = f.y0 + (f.y1 - f.y0) * k - (25 + abs(f.x1 - f.x0) * 0.08) * 4 * k * (1 - k)
			c:blit(f.spr, x, y, OPT_C)
		end
	end
	self:drawLeft(c)
	-- GO HUNT
	local idle = self.stockTotal <= 0 and #self.bottles == 0 and #self.flying == 0 and #self.ready == 0
	local col = HUNT_COL
	if idle and floor(self.t * 2.5) % 2 == 0 then col = mix(HUNT_COL, WHITE, 0.2) end
	c:button("GO HUNT >", R_HUNT[1], R_HUNT[2], R_HUNT[3], R_HUNT[4], col, self.hover == "hunt", false)
	local ctx = self.ctx
	Overlay.iconButton(c, Art.get("ui_scroll"), R_QUEST[1], R_QUEST[2], R_QUEST[3], R_QUEST[4], self.hover == "quests", false,
		Quests.claimable(ctx) > 0, self.t)
	Overlay.iconButton(c, Art.get("ui_blades"), R_BLADES[1], R_BLADES[2], R_BLADES[3], R_BLADES[4], self.hover == "blades", false)
	-- rebirth: glows (pulsing gold frame) and shows the "!" dot while a rebirth is available
	local rbReady = Rebirth.ready(ctx)
	if rbReady then
		local pulse = (sin(self.t * 6) + 1) / 2
		c:frame(R_REBIRTH[1] - 1, R_REBIRTH[2] - 1, R_REBIRTH[3] + 2, R_REBIRTH[4] + 2, mix(GOLD, WHITE, pulse * 0.6))
	end
	Overlay.iconButton(c, Rebirth.icon(), R_REBIRTH[1], R_REBIRTH[2], R_REBIRTH[3], R_REBIRTH[4], self.hover == "rebirth", false,
		rbReady, self.t)
	Overlay.iconButton(c, Art.get("ui_gift"), R_DAILY[1], R_DAILY[2], R_DAILY[3], R_DAILY[4], self.hover == "daily", false,
		Daily.claimable(ctx), self.t)
	Overlay.iconButton(c, Art.get("ui_trophy"), R_BOARD[1], R_BOARD[2], R_BOARD[3], R_BOARD[4], self.hover == "board", false)
	Overlay.iconButton(c, Art.get("ui_gear"), R_SET[1], R_SET[2], R_SET[3], R_SET[4], self.hover == "set", false)
	if not treeOpen and not Tutorial.active(d) then
		self:drawStoreButton(c)
		self:drawNightButton(c)
		self:drawBoosts(c)
	end
	-- toast (top of the board: the wall strip above it holds the STORE button)
	local toastY = BY + 6
	if self.toast then
		local tw = Canvas.textWidth(self.toast.text) + 16
		local tx = floor(BX + BW / 2 - tw / 2)
		local ty = (self.toast.t > 3.3) and floor(toastY - (self.toast.t - 3.3) * 60) or toastY
		c:panel(tx, ty, tw, 20, hex(0x3E6A2E))
		c:text(self.toast.text, tx + floor(tw / 2), ty + 5, PALE, { outline = O, align = "center" })
		toastY += 24
	end
	if not self.store.open then self.store:drawToast(c, BX + floor(BW / 2), toastY) end
	self:drawReborn(c)
	self:drawTutorial(c)
	-- overlays
	if self.vendOpen then self:drawVending(c) end
	if self.store.open then self.store:draw(c) end
	if self.map and self.map.open then
		self.map:draw(c)
		c:setOffset(0, 0)
		c:setClip()
	end
	local ov = self:overlay()
	if ov then ov:draw(c) end
	local input = self.ctx.input
	if input.device == "pad" then
		-- gamepad: no cursor, the focus brackets show what A presses; button hints on the bound buttons
		if not ov and not self.vendOpen and not (self.map and self.map.open) then self:drawPadHints(c) end
		self.nav:draw(c)
	elseif not input.touch then
		c:blit(Art.get("cursor"), floor(input.x), floor(input.y))
	end
end

-- gamepad button hints on the corners of the bound buttons
function Shop:drawPadHints(c)
	c:setOffset(0, 0)
	c:setClip()
	local treeOpen = self.tree and self.tree.open
	PadNav.glyph(c, "X", R_HUNT[1] + 4, R_HUNT[2] + 6)
	-- on the right edge of the tabs (their centred labels end ~8 px before it)
	PadNav.glyph(c, "Y", R_UPG[1] + R_UPG[3] - 7, R_UPG[2] + 6)
	if treeOpen then PadNav.glyph(c, "B", R_SHOP[1] + R_SHOP[3] - 7, R_SHOP[2] + 6) end
	if self.map then PadNav.glyph(c, "LB", R_MAP[1] + R_MAP[3] - 15, R_MAP[2] - 4) end
	if not treeOpen and not Tutorial.active(self.ctx.data) then
		PadNav.glyph(c, "RB", R_STORE[1] + R_STORE[3] - 19, R_STORE[2] + R_STORE[4] - 7)
	end
end

return Shop
