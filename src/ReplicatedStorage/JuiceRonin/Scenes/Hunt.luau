--!native
--!optimize 2
-- Hunt scene: the samurai slices fruits on a top-down field until stamina runs out.
-- World (field, stains, fruits/items/boss, halves, fx) is drawn with the shake offset; HUD and overlays unshaken.
local Root = script.Parent.Parent
local Canvas = require(Root.Canvas)
local Config = require(Root.Config)
local Art = require(Root.Art)
local Fx = require(Root.Fx)
local Font = require(Root.Font)
local Premium = require(Root.Premium)
local Tutorial = require(Root.Tutorial)
local Funnels = require(Root.Funnels)

local floor, max, min, abs, sqrt, sin, cos, atan2, random = math.floor, math.max, math.min, math.abs, math.sqrt, math.sin, math.cos, math.atan2, math.random
local pi, TAU = math.pi, math.pi * 2
local bread, bwrite, bcopy = buffer.readu32, buffer.writeu32, buffer.copy
local W, H = Canvas.W, Canvas.H
local A = Art.ARENA
local hex, mix, visible = Canvas.hex, Canvas.mix, Canvas.visible
local OUT, WHITE = Canvas.OUTLINE, Canvas.WHITE

local RED = hex(0xE8483A)
local GOLD = hex(0xFFC83A)
local COIN = hex(0xFFE24A)
local GREEN = hex(0x7CE04A)
local LGRAY = hex(0xB8B0C0)
local BOSSRED = hex(0xD8283A)
local CARD = hex(0x7A4A2E)
local CARD_DARK = hex(0x3E2A26)
local PANEL = hex(0x5A3828)
local BTN = hex(0xF58A3A)
local BTN2 = hex(0x4AA8F0)
local MAGNET_C = hex(0x9AD8FF)
local CLONE_C = hex(0xB8A8FF)
local WIND_C = hex(0xDDF4FF)

local KEY_E = Enum.KeyCode.E
local KEY_B = Enum.KeyCode.ButtonB
local KEY_ENTER = Enum.KeyCode.Return
local KEY_CARD = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local KEY_X = Enum.KeyCode.ButtonX -- pad: left pre-run token / SUMMON
local KEY_Y = Enum.KeyCode.ButtonY -- pad: right pre-run token / AUTO

-- Robux items in the hunt (CONTRACT.md -> Monetization)
local OFFER_TIME = 6 -- ONE MORE TRY countdown, seconds
local OFFER_WAIT_MAX = 15 -- a purchase prompt the player closed: the countdown resumes after this
local MAX_CONTINUES = 3
local CONTINUE_STAMINA = 5
-- First 10 minutes (2026-12-09 evaluation, user picked "First 10 minutes"; funnel: 20% left during the first hunt,
-- 37 -> 5 between the second hunt and the first boss):
local NEWBIE_RUNS, NEWBIE_STAMINA = 3, 18 -- the first 3 hunts: +18 max stamina and a slower drain ramp (NEWBIE_RAMP)
local NEWBIE_RAMP = 100 -- long hunts: the first hunts should last 1.5-2 min (friend's proposal, 2026-12-10)
local OFFER_MIN_RUNS = 3 -- the Robux ONE MORE TRY offer: not before the 4th hunt, never in the tutorial, only with a reason
local FIRST_BOSS_STAMINA = 8 -- until the first boss ever is beaten: +8 stamina when it appears, no x1.5 drain
local FREE_STAR_RUN, FREE_STAR_T = 1, 5
-- Second Wind refund cap: at most this share of the stamina drain comes back (net drain >= 50%), banked up to 4 s of it
local WIND_SHARE, WIND_BANK = 0.5, 4 -- second hunt (runs == 1) without Power Star: a free star 5 s after landing
-- Long hunts (2026-12-10, a friend's proposal, user: "сделай все идеи"): stamina drains slowly but faster and faster,
-- kills in a row (combo) give stamina back, a map's fruits open weakest first as the clock runs, spawns speed up, and
-- rotten fruits hunt the samurai and bite off stamina. ht = seconds of play since landing (drafts pause it).
local DRAIN_K, DRAIN_RAMP = 0.4, 60 -- drain = map drain * DRAIN_K * (1 + ht / DRAIN_RAMP)
local COMBO_WINDOW = 2.2 -- seconds between kills that keep the combo
local COMBO_FULL = 10 -- from this combo a kill refunds the full COMBO_PER_KILL
local COMBO_PER_KILL = 0.6 -- seconds of the current drain a kill gives back at full combo
local REFUND_SHARE, REFUND_BANK = 0.75, 4 -- combo + Second Wind give back at most 75% of the drain, banked up to 4 s
local COMBO_MARKS = { [10] = true, [25] = true, [50] = true, [100] = true, [200] = true, [400] = true, [800] = true }
local SPAWN_RAMP, SPAWN_MAX = 30, 3 -- spawning x(1 + ht / 30), up to x3
local TIER_STEP, TIER_FADE = 18, 6 -- the map's fruits open one by one (weakest first) every 18 s, fading in over 6 s
local ROT_START, ROT_EVERY0, ROT_EVERY_MIN, ROT_RAMP = 25, 9, 2.5, 20 -- first rotten fruit, then every 9 s -> 2.5 s
local ROT_MAX0, ROT_MAX = 2, 8 -- alive at once: 2 + 1 per 30 s, up to 8
local ROT_HIT = 0.08 -- share of max stamina a bite takes (a bot that never dodges took 6-7 bites in a 1 min hunt)
local ROT_IFRAMES = 1.0
local ROT_HP = 1.5 -- x the toughest fruit open now
local ROT_C = hex(0x8A9A3A)
local STRIP_TIME = 3 -- pre-run token strip, seconds after landing
local ARMOR_TIME = 6
local AUTO_C = hex(0x5CC85A)
local GREY = hex(0x7A6E7E)
local OFFER_BTN = hex(0x4CB84A)
local BOOST_KEYS = { "boost_coins", "boost_seeds", "boost_lucky" }
local BOOST_FALLBACK = { boost_coins = "coin", boost_seeds = "seed", boost_lucky = "bottle" }

-- "move" control scheme (CONTRACT.md -> Controls)
local MOVE_SPEED = 140 -- top walking speed, same as the cursor chase cap
local AIM_EXTRA = 20 -- reach = slice radius + this (Wide Swing / BIG STRIKE grow the reach too)
local AIM_CANDS, AIM_NEAR = 16, 40 -- caps for the auto-aim scan (score = fruits a slice there would hit)
local JOY_R, JOY_KNOB = 22, 8 -- touch joystick: knob travel radius, knob radius
local MOVE_HINT = { pc = "WASD - MOVE", pad = "STICK - MOVE", touch = "DRAG TO MOVE" }
local HINT_TIME = 3.2

-- reusable option tables (no per-frame churn)
local T_C = { align = "center", outline = OUT }
local T_L = { outline = OUT }
local T_R = { align = "right", outline = OUT }
local T_CS = { align = "center", outline = OUT, small = true }
local T_LS = { outline = OUT, small = true }
local T_C2 = { align = "center", outline = OUT, scale = 2 }
local T_C3 = { align = "center", outline = OUT, scale = 3 }
local T_C2_L = { outline = OUT, scale = 2 }
local ICON2 = { scale = 2 }
local BO = { center = true, rot = 0, alpha = 1, flip = false, scale = 1, flash = nil }

local TIMED_KEYS = { "armor", "big", "rage", "frenzy", "freeze" }
local TIMED_ICON = { armor = "shield", big = "area", rage = "skull", frenzy = "frenzy", freeze = "frost" }
local ITEM_NAMES = { "shuriken", "windbomb", "magnet", "scroll", "charm_bolt", "charm_frost" }
local ITEM_STAT = { shuriken = "shuriken", windbomb = "bomb", magnet = "magnet", scroll = "dragon", charm_bolt = "lightning", charm_frost = "frost" }

-- late game combat (CONTRACT.md -> Late game & content)
local CRIT_C = hex(0xFFC83A)
local ICE_C = hex(0x9ADFFF)
local ICE_DARK = hex(0x4F8FD8)
local BOLT_Y = hex(0xFFE84A)
local BOLT_CY = hex(0x7AF0FF)
local FROST_TIME = 4 -- charm_frost: fruits frozen, boss slowed
local AURA_R = 50 -- FROST AURA card radius around the samurai
local CHAIN_R = 70 -- Chain Slash jump distance
local BOLT_JUMP = 90 -- lightning charm jump distance
local THUNDER_EVERY = 4
local FRENZY_EVERY = 40
local FLURRY_EVERY, FLURRY_GAP = 5, 0.06
local GIANT_SCALE, GIANT_HP, GIANT_LOOT = 2, 5, 8
local MAX_BOLTS = 40
-- bolt kinds: 1 = lightning charm (cyan glow), 2 = small streak (chain slash, storm shuriken), 3 = thunder (yellow glow)
-- draft cards: big font everywhere, description pitch 14 (outlined text); height fits the longest description
local CARD_W, CARD_GAP, CARD_Y = 140, 10, 58
local CARD_TEXT_W, CARD_LINE, CARD_DESC_Y = CARD_W - 12, 14, 67
local CARD_H = 0
do
	local most = 1
	for _, card in Config.Cards do most = math.max(most, #Canvas.wrap(card.desc, CARD_TEXT_W)) end
	CARD_H = CARD_DESC_Y + most * CARD_LINE + 4 + 18 + 7
end
local REROLL_W, REROLL_H = 130, 22
-- top-left HUD: stamina bar, then the seeds/timers row (all shifted down by ctx.safe.y on phones)
local STAM_X, STAM_Y, STAM_W, STAM_H = 6, 3, 112, 15
local ROW2_Y = 21
local SEED_HUD_X = 9
local MAX_STAINS = 48
local DRAGON_SEGS, DRAGON_LAG, DRAGON_DUR = 10, 0.07, 3

------------------------------------------------------------------ helpers
-- nearest-neighbour blit with float x/y scale, anchored at bottom-center (squash & stretch)
local function sblit(c, s, cx: number, by: number, sx: number, sy: number, flash: number?, alpha: number, flip: boolean)
	local w, h, src = s.w, s.h, s.px
	local dw, dh = floor(w * sx + 0.5), floor(h * sy + 0.5)
	if dw <= 0 or dh <= 0 then return end
	local x0, y0 = floor(cx - dw / 2) + c.ox, floor(by - dh) + c.oy
	local cl = c.clip
	local xa, xb = max(0, cl[1] - x0), min(dw - 1, cl[3] - x0)
	local ya, yb = max(0, cl[2] - y0), min(dh - 1, cl[4] - y0)
	if xa > xb or ya > yb then return end
	local b = c.buf
	local kx, ky = w / dw, h / dh
	for yy = ya, yb do
		local srow = floor((yy + 0.5) * ky) * w
		local py = y0 + yy
		local drow = py * W + x0
		for xx = xa, xb do
			local sxp = floor((xx + 0.5) * kx)
			if flip then sxp = w - 1 - sxp end
			local p = bread(src, (srow + sxp) * 4)
			if p ~= 0 and (alpha >= 1 or visible(x0 + xx, py, alpha)) then
				bwrite(b, (drow + xx) * 4, flash or p)
			end
		end
	end
end

-- flat 2-row shadow ellipse (real darken, like Canvas:shade)
local function shadow(c, cx: number, y: number, hw: number)
	hw = floor(hw)
	if hw < 2 then hw = 2 end
	cx, y = floor(cx), floor(y)
	c:shade(cx - hw + 1, y, hw * 2 - 1, 1, OUT, 0.38)
	c:shade(cx - hw + 2, y + 1, hw * 2 - 3, 1, OUT, 0.38)
	if hw > 6 then
		c:shade(cx - hw + 3, y - 1, hw * 2 - 5, 1, OUT, 0.38)
	end
end

local function fmt(d: number): string
	if d < 10 and abs(d - floor(d + 0.5)) > 0.05 then return string.format("%.1f", d) end
	return Font.num(d)
end

local function inRect(x, y, rx, ry, rw, rh): boolean
	return x >= rx and y >= ry and x < rx + rw and y < ry + rh
end

-- sprite by name only if the art exists (Art.get caches a placeholder, so ask Art.has first)
local function artOr(name: string?, fallback: string?)
	if name and Art.has(name) then return Art.get(name) end
	if fallback then return Art.get(fallback) end
	return nil
end

-- robux price icon: Art "robux" when drawn, else an own 9x9 pixel hexagon
local RBX_FILL, RBX_HI = hex(0xE8E4EC), hex(0xFFFFFF)
local function drawRobux(c, x: number, y: number)
	local spr = artOr("robux")
	if spr then
		c:blit(spr, x, y + floor((9 - spr.h) / 2))
		return spr.w
	end
	c:rect(x + 2, y, 5, 9, OUT)
	c:rect(x + 1, y + 1, 7, 7, OUT)
	c:rect(x, y + 2, 9, 5, OUT)
	c:rect(x + 2, y + 1, 5, 7, RBX_FILL)
	c:rect(x + 1, y + 2, 7, 5, RBX_FILL)
	c:rect(x + 3, y + 3, 3, 3, OUT)
	c:px(x + 3, y + 1, RBX_HI)
	return 9
end

-- hunt keys are products (tokens) except "autohunt" (pass); products first: "reroll" is both a product and a pass
local function robuxPrice(key: string): number
	local item = Premium.Products[key] or Premium.Passes[key]
	return item and item.robux or 0
end

-- silhouette of any sprite (shadow twin of a skinned samurai); cached per sprite
local SIL_C = Canvas.rgb(40, 30, 70)
local SIL_EDGE = mix(SIL_C, Canvas.rgb(140, 120, 220), 0.5)
local silCache = setmetatable({}, { __mode = "k" })
local function silhouetteOf(spr)
	local d = silCache[spr]
	if d then return d end
	local n = spr.w * spr.h
	local px = buffer.create(n * 4)
	for i = 0, n - 1 do
		local p = bread(spr.px, i * 4)
		if p ~= 0 then bwrite(px, i * 4, p == OUT and SIL_EDGE or SIL_C) end
	end
	d = { w = spr.w, h = spr.h, px = px }
	silCache[spr] = d
	return d
end

-- frozen tint of any sprite (outline stays), cached per sprite
local iceCache = setmetatable({}, { __mode = "k" })
local ICE_WHITE = Canvas.rgb(235, 250, 255)
local function iceOf(spr)
	local d = iceCache[spr]
	if d then return d end
	local n = spr.w * spr.h
	local px = buffer.create(n * 4)
	for i = 0, n - 1 do
		local p = bread(spr.px, i * 4)
		if p ~= 0 then
			if p == OUT then
				bwrite(px, i * 4, mix(OUT, ICE_DARK, 0.45))
			else
				local r, g, b = Canvas.unpack(p)
				local l = (r * 0.3 + g * 0.59 + b * 0.11) / 255
				bwrite(px, i * 4, l > 0.78 and ICE_WHITE or mix(ICE_DARK, ICE_C, min(1, l * 1.35)))
			end
		end
	end
	d = { w = spr.w, h = spr.h, px = px }
	iceCache[spr] = d
	return d
end

-- deterministic jitter -0.5..0.5 for bolt zigzags (no allocation, no random state)
local function jit(seed: number, i: number): number
	local h = (seed * 7919 + i * 104729) % 65521
	h = (h * 2654435761) % 4294967296
	return (h % 1024) / 1024 - 0.5
end

------------------------------------------------------------------ scene
local Hunt = {}
Hunt.__index = Hunt

function Hunt.new(ctx)
	return setmetatable({ ctx = ctx }, Hunt)
end

function Hunt:enter(params)
	local ctx = self.ctx
	ctx._scene = self
	local map = math.clamp(params.map or ctx.data.map or 1, 1, #Config.Maps)
	self.map = map
	self.mapDef = Config.Maps[map]
	self.field = Art.field(map, self.mapDef)
	self.hpMul = 1 + 0.15 * (map - 1)
	self.run = { cards = {} }
	self.newbie = (ctx.data.runs or 0) < NEWBIE_RUNS
	self.fx = Fx.new()
	self.juice, self.upName = {}, {}
	for _, f in Config.Fruits do
		self.juice[f.id] = hex(f.juice)
		self.upName[f.id] = string.upper(f.name)
	end
	self:recalc()
	local s = self.s

	self.state = "play"
	self.t, self.rt = 0, 0
	self.ents, self.pool = {}, {}
	self.nFruits, self.nItems = 0, 0
	self.pieces, self.pieceFree = {}, {}
	self.stains, self.stainI = {}, 0
	for i = 1, MAX_STAINS do self.stains[i] = { on = false, x = 0, y = 0, c = 0, t = 0, life = 1, r = 2, d = {} } end
	self.seedFly = {}
	self.shurikens, self.magnets, self.clones = {}, {}, {}
	self.dragons = {}
	self.banners = {}
	self.timers = { armor = 0, big = 0, rage = 0, frenzy = 0, freeze = 0 }
	-- late game: bolts (pool), thunder / frenzy clocks, flurry queue, a blade won this run
	self.bolts, self.boltI, self.stamp = {}, 1, 0
	for i = 1, MAX_BOLTS do
		self.bolts[i] = { on = false, x0 = 0, y0 = 0, x1 = 0, y1 = 0, t = 0, delay = 0, life = 0.2, seed = 0, kind = 1,
			tgt = nil, gen = 0, dmg = 0 }
	end
	self.thunderT, self.frenzyT = 0, FRENZY_EVERY - 20 -- first frenzy at 20 s (short early runs see it too)
	self.fl = { n = 0, t = 0, x = 0, y = 0, R = 0, a = 0 }
	self.newBlade = nil
	self.ctx.data.counters = self.ctx.data.counters or {}
	self.loot, self.seeds = {}, 0
	self.stamina = s.maxStamina
	self.windCap, self.windArmed = 0, false
	self.ht, self.combo, self.comboT, self.bestCombo, self.comboPop = 0, 0, 0, 0, 0
	self.rotT, self.nRot, self.hurtT = ROT_START, 0, 0
	self.tierSeen = 0
	self.grace = 1
	self.xp, self.xpNeed, self.starOut = 0, Config.Base.xpToStar, false
	self.progress = 0
	-- repeat bosses (2026-12-11): a big fruit comes at every filled quota; bossDone = this round's boss is beaten (it is
	-- reset at once for the next round), beaten = the map's first win is in (data.bosses), round = bosses this hunt
	self.bossDone = false
	self.beaten = ctx.data.bosses[map] == true
	self.round = 0
	self.quota = self.beaten and self.mapDef.quota0 or self.mapDef.quota
	self.bossSpawned, self.bossDelay, self.boss = false, -1, nil
	-- the boss quota and a fled boss's HP carry over between hunts on this map until its boss is beaten
	-- (data.quota / data.bossLeft, string map keys; saved in commit, cleared in killBoss and on rebirth)
	ctx.data.quota = ctx.data.quota or {}
	ctx.data.bossLeft = ctx.data.bossLeft or {}
	self.bossBack = false
	if not self.beaten then
		self.progress = min(self.quota, tonumber(ctx.data.quota[tostring(map)]) or 0)
		if self.progress >= self.quota then
			self.bossSpawned, self.bossBack = true, true -- spawns 2.5 s after landing
		end
	end
	self.freeStar = (ctx.data.runs or 0) == FREE_STAR_RUN and (s.powerStar or 0) <= 0
	self.freeStarT = FREE_STAR_T
	-- first-session tutorial tips: the very first hunt; the first boss ever says what it is for
	self.tut = (ctx.data.runs or 0) == 0 and Tutorial.active(ctx.data)
	self.tutT = 0
	if self.tut then self.rotT = ROT_START + 20 end -- the very first hunt meets rotten fruit a bit later
	self.firstBoss = (ctx.data.rebirths or 0) == 0 and next(ctx.data.bosses) == nil
	-- funnels: runs counts finished hunts (Hunt:commit)
	local runs = ctx.data.runs or 0
	if runs == 0 then Funnels.ob(ctx, "hunt1") elseif runs == 1 then Funnels.ob(ctx, "hunt2") end
	Funnels.step(ctx, "Hunt", 1)
	self.slicedOnce = false
	self.atkT, self.pulse, self.swings, self.hits = 0, 0, 0, 0
	self.spawnT = 0
	self.hitstop, self.overT = 0, 0
	self.mAcc, self.mX, self.mY, self.mN, self.mT = 0, 0, 0, 0, 0
	self.rerollsUsed = 0
	self.mx, self.my = W / 2, H / 2
	self.touch = false
	-- controls: scheme/device mirror the input each frame; (ax, ay) = where slashes land (cursor or auto-aim),
	-- (rx, ry) = drawn reticle (glides to the aim in "move"), (fdx, fdy) = facing for the idle reticle
	self.scheme, self.device = "cursor", "pc"
	self.ax, self.ay, self.rx, self.ry = W / 2, H / 2, W / 2, H / 2
	self.aimHas, self.aimEnt = false, nil
	self.fdx, self.fdy = 1, 0
	self.joy = nil -- touch joystick { bx, by, kx, ky }
	self.mvx, self.mvy = 0, 0
	self.aimNear, self.aimCand = {}, {}
	self.lastMx, self.lastMy, self.mouseT = W / 2, H / 2, 0
	self.snap = buffer.create(W * H * 4)
	self.snapOk = false
	self.hover = 0
	-- per-frame sound flags (many hits/kills in one frame = one sound each) and delayed sounds { t, name, vol, pitch }
	self.hitSfx, self.bossHitSfx, self.critSfx, self.killSfx = false, false, false, nil
	self.critSfxT, self.lowWarned = 0, false
	self.later = {}
	self.leaving = false
	-- Robux items: continue offer, pre-run token strip, paid reroll, summon, auto hunt, boosts
	self.continues = 0
	self.offer = nil
	self.wait = nil -- { key, t, fn }: a purchase in flight; fn runs once its token arrives
	self.soonT = {} -- [key] = seconds the button says SOON
	self.bossKilled = false
	self.packShow = nil -- BOOST PACK banner { cards, t }
	self.strip = nil
	local pr = ctx.premium
	local tk = pr and pr.tokens or {}
	if (tk.armor or 0) > 0 or (tk.cards3 or 0) > 0 then
		self.strip = { t = STRIP_TIME, armor = false, pack = false, hover = 0 }
	end
	self.autoHover, self.summonHover, self.auto = false, false, false
	self.autoBuying = false
	self.autoWarn = 0
	self.ai = { t = 0, tgt = nil, gen = 0, wx = nil, wy = nil }
	self.boostMask = self:boostState()
	self.boostT = 1
	self:readSkins()

	local cx, cy = A.x + A.w / 2, A.y + A.h / 2 + 10
	self.p = { x = cx, y = cy - 170, ty = cy, vx = 0, vy = 0, flip = false, slashT = 0, drop = 0.45, sq = 0, anim = 0, landed = false }

	-- a few fruits already on the field (45% of the cap; the cap of the head start was 30, below the new base 32)
	for _ = 1, floor(min(s.maxFruits, 44) * 0.45) do
		local e = self:spawnFruit(self:pickFruit())
		e.age = 0.3
	end
end

function Hunt:exit()
	if self.ctx._scene == self then self.ctx._scene = nil end
end

-- stats change with cards and with Robux purchases (passes/boosts: ctx.premium.version)
function Hunt:recalc()
	local pr = self.ctx.premium
	self.pver = pr and pr.version or 0
	local s = self.ctx.stats(self.run)
	if self.newbie then s.maxStamina += NEWBIE_STAMINA end
	self.s = s
	-- rebirth damage multiplier, shown small after the map name ("x1.5 DMG"); nil without rebirths
	local rb = s.rebirthDamage or 1
	self.rbLabel = rb > 1.001 and ("x" .. fmt(rb) .. " DMG") or nil
	local wts = Config.fruitWeights(self.map, self.ctx.data, s)
	local defs, vals, total = {}, {}, 0
	for _, f in Config.Fruits do
		local w = wts[f.id]
		if w and w > 0 then
			table.insert(defs, f)
			table.insert(vals, w)
			total += w
		end
	end
	if total <= 0 then
		defs, vals, total = { Config.Fruits[1] }, { 1 }, 1
	end
	self.wDefs, self.wVals, self.wTotal = defs, vals, total
	-- long hunts: rank = order the fruits open in (weakest first)
	local order = table.clone(defs)
	table.sort(order, function(a, b) return a.hp < b.hp end)
	local rank = {}
	for i, f in order do rank[f.id] = i - 1 end
	self.rank, self.order = rank, order
	-- kill hitstop + shake for the tough fruits of this pool only (was hp >= 20: on maps 4+ that was every fruit,
	-- and with the faster spawn the screen shook on every kill)
	local top = 0
	for _, f in defs do top = max(top, f.hp) end
	self.toughHp = max(20, top * self.hpMul * 0.5)
	local items = {}
	for _, n in ITEM_NAMES do
		if (s[ITEM_STAT[n]] or 0) > 0 then table.insert(items, n) end
	end
	self.itemList = items
end

------------------------------------------------------------------ premium helpers
function Hunt:tokens(key: string): number
	local pr = self.ctx.premium
	return pr and pr.tokens and pr.tokens[key] or 0
end

-- bitmask of active 15-minute boosts (stats are re-read when one starts or runs out)
function Hunt:boostState(): number
	local bl = self.ctx.boostLeft
	if not bl then return 0 end
	local m = 0
	for i, k in BOOST_KEYS do
		if bl(k) > 0 then m += 2 ^ (i - 1) end
	end
	return m
end

function Hunt:readSkins()
	local cos_ = self.ctx.cosmetic
	self.skinS = cos_ and cos_("samurai") or "default"
	self.skinW = cos_ and cos_("sword") or "default"
	self.skinJ = cos_ and cos_("juice") or "default"
end

-- token button pressed: use an owned token now, else prompt the purchase and wait for the token
-- (fn runs when it is consumed; ok() = still useful, else a late token is kept for later).
-- Returns "used" | "wait" | "soon".
function Hunt:useOrBuy(key: string, fn, ok): string
	local ctx = self.ctx
	if self:tokens(key) > 0 and ctx.useToken and ctx.useToken(key) then
		fn()
		return "used"
	end
	if self.wait then return "wait" end
	local res = ctx.buy and ctx.buy(key) or "soon"
	if res == "soon" then
		self.soonT[key] = 1.5
		ctx.sfx("deny")
		return "soon"
	end
	ctx.sfx("buy")
	self.wait = { key = key, t = 0, fn = fn, ok = ok }
	return "wait"
end

function Hunt:waiting(key: string): boolean
	return self.wait ~= nil and self.wait.key == key
end

-- every frame: purchases in flight, stats refresh, skins, SOON labels
function Hunt:pollPremium(dt: number)
	local ctx = self.ctx
	local w = self.wait
	if w then
		w.t += dt
		if w.ok and not w.ok() then
			self.wait = nil -- the moment passed (run ended, draft closed): the token stays for later
		elseif self:tokens(w.key) > 0 then
			self.wait = nil
			if ctx.useToken(w.key) then w.fn() end
		elseif w.t > OFFER_WAIT_MAX then
			self.wait = nil -- prompt closed without buying
		end
	end
	for k, t in self.soonT do
		t -= dt
		self.soonT[k] = t > 0 and t or nil
	end
	self.boostT -= dt
	if self.boostT <= 0 then
		self.boostT = 1
		local m = self:boostState()
		if m ~= self.boostMask then
			self.boostMask = m
			self:recalc()
		end
	end
	local pr = ctx.premium
	if pr and pr.version ~= self.pver then
		self:recalc()
		if self.autoBuying and self.s.autoHunt then
			self.autoBuying = false
			ctx.data.autoHunt = true
			ctx.save()
			self:banner("AUTO HUNT ON!", AUTO_C, 1.2)
		end
	end
	self:readSkins()
end

function Hunt:autoOn(): boolean
	return self.s.autoHunt == true and self.ctx.data.autoHunt == true
end

-- skinned samurai frame (Art.samurai lands with the art agent; default art until then)
function Hunt:samSprite(frame: string)
	if Art.samurai then return Art.samurai(frame, self.skinS) end
	return Art.get(frame)
end

-- juice color for a fruit through the juice skin; n varies confetti-like skins
function Hunt:jc(def, n: number)
	if self.skinJ ~= "default" and Art.juice then return Art.juice(def.juice, self.skinJ, n) end
	return self.juice[def.id]
end

-- juice burst: split into a few colors when a juice skin is on
function Hunt:juiceBurst(x: number, y: number, def, n: number, speed: number)
	if self.skinJ == "default" or not Art.juice then
		self.fx:burst(x, y, self.juice[def.id], n, speed)
		return
	end
	local k = max(1, floor(n / 3))
	for i = 1, 3 do self.fx:burst(x, y, Art.juice(def.juice, self.skinJ, random(1, 1e6) + i), k, speed) end
end

function Hunt:slashCols(): (number, number?)
	if self.skinW ~= "default" and Art.slash then return Art.slash(self.skinW, self.rt) end
	return WHITE, nil
end

-- how far a fruit has opened at this point of the hunt (0..1): weakest open at once, one more every TIER_STEP s
function Hunt:openness(def): number
	local at = (self.rank[def.id] or 0) * TIER_STEP
	if at <= 0 then return 1 end
	return math.clamp((self.ht - at) / TIER_FADE + 1, 0, 1)
end

function Hunt:pickFruit()
	local defs, vals = self.wDefs, self.wVals
	local total = 0
	for i = 1, #defs do total += vals[i] * self:openness(defs[i]) end
	local r = random() * total
	for i = 1, #defs do
		r -= vals[i] * self:openness(defs[i])
		if r <= 0 then return defs[i] end
	end
	return defs[1]
end

-- the toughest fruit open now (rotten fruits copy its look, their HP scales off it)
function Hunt:topOpen()
	local best = self.order[1]
	for _, f in self.order do
		if self:openness(f) >= 1 then best = f end
	end
	return best
end

function Hunt:spawnRotten()
	local def = self:topOpen()
	local e = self:newEnt()
	e.kind = "rotten"
	e.def = def
	e.sprite = Art.rotten(def.sprite)
	e.r = max(e.sprite.w, e.sprite.h) / 2
	e.hp = def.hp * self.hpMul * ROT_HP
	e.maxHp = e.hp
	e.spd = min(46, 22 + self.ht * 0.08) * max(0.3, 1 - self.s.fruitSlow)
	-- creep in from the edge farthest from the samurai
	local x0, y0, x1, y1 = self:bounds(e)
	local p = self.p
	if random() < 0.5 then
		e.x, e.y = p.x < A.x + A.w / 2 and x1 or x0, y0 + random() * (y1 - y0)
	else
		e.x, e.y = x0 + random() * (x1 - x0), p.y < A.y + A.h / 2 and y1 or y0
	end
	e.ang = atan2(p.y - e.y, p.x - e.x)
	self.nRot += 1
	self.fx:burst(e.x, e.y, ROT_C, 8, 40)
	return e
end

-- a rotten fruit reached the samurai: a bite of stamina, the combo breaks, a moment of safety
function Hunt:bite(e)
	local s, p = self.s, self.p
	if self.timers.armor > 0 then
		e.pvx, e.pvy = (e.x - p.x) * 4, (e.y - p.y) * 4
		return
	end
	local dmg = s.maxStamina * ROT_HIT
	self.stamina -= dmg
	self.hurtT = ROT_IFRAMES
	if self.combo >= 5 then self:floatText(p.x, p.y - 34, "COMBO LOST", LGRAY, { life = 0.8, vy = -12 }) end
	self.combo, self.comboT = 0, 0
	self:floatText(p.x, p.y - 22, "-" .. fmt(dmg), RED, { big = true, life = 0.8, vy = -18 })
	self.fx:burst(p.x, p.y, ROT_C, 12, 70)
	self.fx:shake(2.5, 0.2)
	self.hitstop = max(self.hitstop, 0.05)
	local dx, dy = e.x - p.x, e.y - p.y
	local d = sqrt(dx * dx + dy * dy) + 0.01
	e.pvx, e.pvy = dx / d * 140, dy / d * 140
	e.stun = 1.6 -- knocked back and dazed: time to cut it
	p.vx, p.vy = -dx / d * 120, -dy / d * 120
	self.ctx.sfx("deny", 0.9, 0.7)
	self:count("bites", 1)
end

-- a kill in a row: combo up, stamina back (capped with Second Wind by windCap)
function Hunt:comboKill(x: number, y: number)
	self.combo += 1
	self.comboT = COMBO_WINDOW
	self.comboPop = 0.15
	if self.combo > self.bestCombo then self.bestCombo = self.combo end
	local gain = min(self:drainRate() * COMBO_PER_KILL * min(1, self.combo / COMBO_FULL), self.windCap)
	if gain > 0 then
		self.windCap -= gain
		self.stamina = min(self.s.maxStamina, self.stamina + gain)
	end
	if COMBO_MARKS[self.combo] then
		self:floatText(self.p.x, self.p.y - 30, "COMBO x" .. self.combo .. "!", COIN, { big = true, scale = 2, life = 1, vy = -14 })
		self.fx:ring(self.p.x, self.p.y, 4, 30, COIN, 0.35)
		self.ctx.sfx("card", 0.8, 1 + min(0.5, self.combo / 400))
	end
end

-- stamina lost per second now
function Hunt:drainRate(): number
	return self.mapDef.drain * DRAIN_K * (1 + self.ht / (self.newbie and NEWBIE_RAMP or DRAIN_RAMP)) * ((self.boss and not self.firstBoss) and 1.5 or 1)
end

function Hunt:radius(): number
	return self.s.attackRadius * (self.timers.big > 0 and 1.5 or 1)
end

-- "move" scheme: how far from the samurai the auto-aimed slash can land
function Hunt:reach(): number
	return self:radius() + AIM_EXTRA
end

function Hunt:cooldown(): number
	local cd = self.s.attackCooldown / (self.mapDef.attackSpeedMul or 1)
	if self.timers.rage > 0 then cd /= 1.4 end
	return cd
end

------------------------------------------------------------------ entities
function Hunt:newEnt()
	local e = table.remove(self.pool)
	if not e then e = { gen = 0 } end
	e.gen += 1
	e.dead = false
	e.flash, e.sq, e.age, e.phase, e.rot = 0, 0, 0, random() * TAU, 0
	e.pvx, e.pvy = 0, 0
	e.hpShow = false
	e.golden = false
	e.item = nil
	e.scale = 1
	e.life = 0
	e.dtick = 0
	e.ltick = 0
	e.frozen = 0
	e.giant = false
	e.stun = 0
	table.insert(self.ents, e)
	return e
end

function Hunt:bounds(e)
	local hw, hh = e.sprite.w * e.scale / 2, e.sprite.h * e.scale / 2
	return A.x + hw + 3, A.y + hh + 6, A.x + A.w - hw - 3, A.y + A.h - hh - 3
end

function Hunt:randomSpot(e)
	local x0, y0, x1, y1 = self:bounds(e)
	local p = self.p
	local x, y = 0, 0
	for _ = 1, 8 do
		x, y = x0 + random() * (x1 - x0), y0 + random() * (y1 - y0)
		if ((x - p.x) ^ 2 + (y - p.y) ^ 2) > 900 then break end
	end
	return x, y
end

function Hunt:spawnFruit(def, x: number?, y: number?)
	local s = self.s
	local e = self:newEnt()
	e.kind = "fruit"
	e.def = def
	e.golden = random() < s.goldenSeedChance * (self.mapDef.goldenMul or 1)
	e.sprite = e.golden and Art.golden(def.sprite) or Art.get(def.sprite)
	-- Giant Fruit: double size, 5x HP, 8x fruit and quota (scale is set before any position: bounds() use it)
	e.giant = s.giantChance > 0 and random() < s.giantChance
	e.scale = e.giant and GIANT_SCALE or 1
	e.r = max(e.sprite.w, e.sprite.h) / 2 * e.scale
	e.hp = def.hp * self.hpMul * (e.giant and GIANT_HP or 1)
	e.maxHp = e.hp
	e.spd = (8 + random() * 6) * (def.speed or 1) * max(0.1, 1 - s.fruitSlow) * (self.mapDef.fruitSpeedMul or 1)
	if e.giant then e.spd *= 0.7 end
	e.ang = random() * TAU
	if x then
		e.x, e.y = x, y
	elseif random() < 0.3 then
		-- drift in from an edge: start on the border, heading inward
		local x0, y0, x1, y1 = self:bounds(e)
		local side = random(1, 4)
		if side == 1 then e.x, e.y = x0, y0 + random() * (y1 - y0)
		elseif side == 2 then e.x, e.y = x1, y0 + random() * (y1 - y0)
		elseif side == 3 then e.x, e.y = x0 + random() * (x1 - x0), y0
		else e.x, e.y = x0 + random() * (x1 - x0), y1 end
		e.ang = atan2(A.y + A.h / 2 - e.y, A.x + A.w / 2 - e.x) + (random() - 0.5)
		e.pvx, e.pvy = cos(e.ang) * 30, sin(e.ang) * 30
	else
		e.x, e.y = self:randomSpot(e)
	end
	self.nFruits += 1
	return e
end

function Hunt:spawnItem(name: string, x: number?, y: number?)
	local e = self:newEnt()
	e.kind = "item"
	e.item = name
	e.def = nil
	e.sprite = Art.get(name)
	e.r = max(e.sprite.w, e.sprite.h) / 2 + 2
	e.hp, e.maxHp = 1, 1
	e.spd = name == "powerstar" and 4 or 7
	e.ang = random() * TAU
	e.life = name == "powerstar" and 1e9 or 14
	if x then e.x, e.y = x, y else e.x, e.y = self:randomSpot(e) end
	if name ~= "powerstar" then self.nItems += 1 end
	return e
end

function Hunt:spawnBoss()
	local def = Config.FruitIndex[self.mapDef.boss]
	local e = self:newEnt()
	e.kind = "boss"
	e.def = def
	e.sprite = Art.get(def.sprite)
	e.scale = 3
	e.r = max(e.sprite.w, e.sprite.h) * 1.5
	e.hp = self.mapDef.bossHp
	e.maxHp = e.hp
	if self.round > 0 or self.beaten then
		-- a repeat boss: tougher with every one beaten this hunt
		e.hp = self.mapDef.bossHp * Config.REPEAT_HP ^ self.round
		e.maxHp = e.hp
	else
		local left = tonumber(self.ctx.data.bossLeft and self.ctx.data.bossLeft[tostring(self.map)])
		if left and left > 0 and left < 1 then e.hp = max(1, floor(e.maxHp * left + 0.5)) end
	end
	if self.firstBoss then
		self.stamina = min(self.s.maxStamina, self.stamina + FIRST_BOSS_STAMINA) -- the bar stays readable (no 17/12)
		self:floatText(self.p.x, self.p.y - 24, "+" .. FIRST_BOSS_STAMINA .. " STAMINA", GREEN, { big = true, life = 1.2, vy = -14 })
	end
	e.spd = 12 * max(0.2, 1 - self.s.fruitSlow)
	e.ang = random() * TAU
	-- appear on the far side from the samurai
	local x0, y0, x1, y1 = self:bounds(e)
	local p = self.p
	e.x = p.x < W / 2 and x1 - 20 or x0 + 20
	e.y = (y0 + y1) / 2
	self.boss = e
	self.bossName = "BIG " .. self.upName[def.id]
	Funnels.step(self.ctx, "Hunt", 3)
	self:juiceBurst(e.x, e.y, def, 30, 120)
	self.fx:ring(e.x, e.y, 6, 50, WHITE, 0.4)
	self.fx:shake(3, 0.3)
	self.ctx.sfx("bossin")
	self.ctx.music("boss")
end

function Hunt:nearest(x: number, y: number, exclude)
	local best, bd = nil, 1e12
	local ents = self.ents
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead and e.kind ~= "item" and e ~= exclude then
			local d = (e.x - x) ^ 2 + (e.y - y) ^ 2
			if d < bd then best, bd = e, d end
		end
	end
	return best
end

------------------------------------------------------------------ combat
function Hunt:damageAt(e): number
	local s = self.s
	local m = 1 + s.muscle * self.hits
	if self.stamina < s.maxStamina * 0.2 then m += s.lastStand end
	if s.farStrike > 0 then
		local p = self.p
		local d = sqrt((e.x - p.x) ^ 2 + (e.y - p.y) ^ 2)
		-- "move" slashes never land farther than the reach, so the full bonus is at the edge of the reach
		m += s.farStrike * min(1, d / (self.scheme == "move" and self:reach() or 160))
	end
	if s.berserk > 0 then m += s.berserk * (1 - math.clamp(self.stamina / s.maxStamina, 0, 1)) end
	if self.timers.rage > 0 then m *= 1.3 + s.rageDamage end
	return s.damage * m
end

-- a sound a moment later (after a jingle, or a second swing the same-frame throttle would eat)
function Hunt:sfxLater(t: number, name: string, vol: number?, pitch: number?)
	if #self.later >= 8 then return end
	table.insert(self.later, { t = t, name = name, vol = vol, pitch = pitch })
end

-- end of step: one hit sound and one kill sound per frame (bombs, bolts, dragons hit many at once)
function Hunt:flushSfx(dt: number)
	local ctx = self.ctx
	if self.critSfxT > 0 then self.critSfxT -= dt end
	if self.critSfx and self.critSfxT <= 0 then
		self.critSfxT = 0.15 -- high crit builds: a crit sting at most ~6 times a second, plain hits in between
		ctx.sfx("crit")
	elseif self.bossHitSfx or self.critSfx and self.boss then
		ctx.sfx("bosshit")
	elseif self.hitSfx or self.critSfx then
		ctx.sfx("hit")
	end
	self.hitSfx, self.bossHitSfx, self.critSfx = false, false, false
	if self.killSfx then
		ctx.sfx(self.killSfx)
		self.killSfx, self.killN = nil, 0
	end
end

-- quest counters (old saves have no data.counters: created lazily)
function Hunt:count(key: string, n: number)
	local data = self.ctx.data
	local c = data.counters
	if not c then
		c = {}
		data.counters = c
	end
	c[key] = (c[key] or 0) + n
end

function Hunt:inAura(e): boolean
	if self.s.frostAura <= 0 then return false end
	local p = self.p
	local rr = AURA_R + e.r * 0.5
	return (e.x - p.x) ^ 2 + (e.y - p.y) ^ 2 < rr * rr
end

-- every damage source goes through here: per-target bonuses (boss, execute, frozen, frost aura) and crits
function Hunt:deal(e, base: number, sx: number, sy: number)
	if e.dead then return end
	if e.kind == "item" then
		self:hit(e, 0, sx, sy)
		return
	end
	local s = self.s
	local m = 1
	if e.kind == "boss" then m *= 1 + s.bossDamage elseif e.frozen > 0 then m *= 1.5 end
	if s.execute > 0 and e.hp < e.maxHp * 0.3 then m *= 1 + s.execute end
	if s.frostAura > 0 and self:inAura(e) then m *= 1 + 0.2 * s.frostAura end
	local crit = s.critChance > 0 and random() < s.critChance
	if crit then m *= s.critMult end
	self:hit(e, base * m, sx, sy, crit)
end

-- hit every fruit/item within R of (x,y); returns number of hits
function Hunt:strike(x: number, y: number, R: number): number
	local ents = self.ents
	local n = #ents
	local hits = 0
	for i = 1, n do
		local e = ents[i]
		if not e.dead then
			local rr = R + e.r * 0.6
			local dx, dy = e.x - x, e.y - y
			if dx * dx + dy * dy <= rr * rr then
				hits += 1
				self:deal(e, self:damageAt(e), x, y)
			end
		end
	end
	return hits
end

function Hunt:dmgNumber(x: number, y: number, dmg: number, crit: boolean?)
	if crit and #self.fx.texts < 15 then
		self.fx:number(x + random(-2, 2), y - 2, fmt(dmg) .. "!", CRIT_C, { big = true, life = 0.85, vy = -34 })
	elseif #self.fx.texts >= 15 then
		-- crowded: merge into one number flushed a few times per second
		self.mAcc += dmg
		self.mX += x
		self.mY += y
		self.mN += 1
	else
		self.fx:number(x + random(-2, 2), y, fmt(dmg), WHITE)
	end
end

-- big floating text; stacks above an overlapping big text instead of drawing on top of it
function Hunt:floatText(x: number, y: number, str: string, color: number, opts)
	local hw = Canvas.textWidth(str, opts and opts.scale or 1) / 2
	-- stay on screen (fruits at the field edge)
	x = math.clamp(x, hw + 3, W - hw - 3)
	if y < A.y + 4 then y = A.y + 4 end
	for _ = 1, 4 do
		local hit = false
		for _, t in self.fx.texts do
			if not t.small and abs(t.y - y) < 13 and abs(t.x - x) < hw + Canvas.textWidth(t.s, t.scale) / 2 + 2 then
				y = t.y - 13
				hit = true
				break
			end
		end
		if not hit then break end
	end
	self.fx:number(x, y, str, color, opts)
end

function Hunt:hit(e, dmg: number, sx: number, sy: number, crit: boolean?)
	if e.dead then return end
	if e.kind == "item" then
		self:useItem(e)
		return
	end
	local s = self.s
	e.hp -= dmg
	e.flash = 0.034
	e.sq = e.kind == "boss" and 0.5 or (e.giant and 0.6 or 1)
	e.hpShow = true
	local c = self:jc(e.def, self.hits)
	local dx, dy = e.x - sx, e.y - sy
	if dx == 0 and dy == 0 then dx = random() - 0.5 end
	self.fx:spray(e.x, e.y, dx, dy, c, e.kind == "boss" and 8 or 4, 70)
	if crit then
		self:count("crits", 1)
		self.fx:spray(e.x, e.y, dx, dy, CRIT_C, 3, 90)
	end
	if e.kind == "boss" or e.hp > 0 then
		self:dmgNumber(e.x, e.y - e.sprite.h * e.scale / 2 - 12, dmg, crit)
	end
	self.hits += 1
	-- sound: crit > boss hit > fruit hit (a killing blow plays the kill sound instead of "hit")
	if crit then
		self.critSfx = true
	elseif e.kind == "boss" then
		self.bossHitSfx = true
	elseif e.hp > 0 then
		self.hitSfx = true
	end
	self:addXp(s.xpPerHit * (1 + s.xp))
	-- Second Wind (2026-12-09, evaluation: it rolled for every fruit a swing, chain, bolt or clone touched, so from
	-- map 2-3 stamina came back faster than it drained and hunts never ended): one roll per swing, and the refund is
	-- capped by windCap (WIND_SHARE of the drain, banked up to WIND_BANK s), so stamina always runs out in the end
	if self.windArmed then
		self.windArmed = false
		if s.staminaOnHit > 0 and random() < s.staminaOnHit then
			local gain = min(1 + s.staminaOnHitAmount, self.windCap)
			if gain >= 0.25 then
				self.windCap -= gain
				self.stamina = min(s.maxStamina, self.stamina + gain)
				self.fx:number(self.p.x, self.p.y - 20, "+" .. fmt(gain), GREEN)
			end
		end
	end
	if s.fruitOnHit > 0 and random() < s.fruitOnHit and self.nFruits < s.maxFruits + 6 then
		local f = self:spawnFruit(self:pickFruit())
		f.x, f.y = e.x + random(-14, 14), e.y + random(-10, 10)
		local x0, y0, x1, y1 = self:bounds(f)
		f.x, f.y = math.clamp(f.x, x0, x1), math.clamp(f.y, y0, y1)
	end
	if e.hp <= 0 then self:kill(e) end
end

function Hunt:addLoot(id: string, n: number)
	self.loot[id] = (self.loot[id] or 0) + n
end

function Hunt:addPiece(s, x, y, vx, vy, vr, scale, life)
	local pc = table.remove(self.pieceFree) or {}
	pc.s, pc.x, pc.y, pc.vx, pc.vy, pc.rot, pc.vr, pc.scale, pc.t, pc.life = s, x, y, vx, vy, 0, vr, scale, life, life
	table.insert(self.pieces, pc)
end

function Hunt:addStain(x: number, y: number, c: number, scale: number)
	self.stainI = self.stainI % MAX_STAINS + 1
	local st = self.stains[self.stainI]
	st.on = true
	st.x, st.y = floor(x), floor(y)
	st.c = mix(c, OUT, 0.18)
	st.life = 4 + random() * 2
	st.t = st.life
	st.r = (2 + random(0, 2)) * scale
	local d = st.d
	for k = 1, 4 do
		local a = random() * TAU
		local rr = (st.r + 2 + random() * 3 * scale)
		d[k * 2 - 1] = floor(cos(a) * rr)
		d[k * 2] = floor(sin(a) * rr * 0.6)
	end
end

function Hunt:kill(e)
	e.dead = true
	local ctx = self.ctx
	if not self.slicedOnce then
		self.slicedOnce = true
		Funnels.ob(ctx, "slice1")
	end
	if e.kind == "rotten" then
		self.nRot -= 1
		self.fx:burst(e.x, e.y, ROT_C, 14, 80)
		self.fx:burst(e.x, e.y, hex(0x5E3A6A), 6, 50)
		self:addStain(e.x, e.y + e.r - 3, ROT_C, 1)
		if self.killSfx ~= "giant" then self.killSfx = "splat" end
		self:count("rotten", 1)
		self:comboKill(e.x, e.y)
		return
	end
	local def = e.def
	local c = self:jc(def, self.hits)
	local sc = e.scale
	local top, bot = Art.halves(def.sprite, def.juice)
	local hh = e.sprite.h * sc / 2
	self:addPiece(top, e.x, e.y - hh / 2, -35 * sc, -70, -7, sc, 0.5)
	self:addPiece(bot, e.x, e.y + hh / 2, 30 * sc, 15, 5, sc, 0.5)
	self:juiceBurst(e.x, e.y, def, 12 + 6 * sc, 70 + 30 * sc)
	self.fx:burst(e.x, e.y, mix(c, WHITE, 0.5), 4 * sc, 40)
	self:addStain(e.x, e.y + hh - 3, c, sc)
	if e.frozen > 0 then
		-- ice shards
		self.fx:burst(e.x, e.y, ICE_C, 8, 80)
		self.fx:burst(e.x, e.y, ICE_WHITE, 4, 50)
	end
	if e.kind == "boss" then
		self:killBoss(e)
		return
	end
	-- kill sound (one per frame, the heaviest wins): giant > splat (big / tough / juicy multi-kill) > slice
	local heavy = def.hp * self.hpMul >= self.toughHp or e.sprite.w > 16
	if e.giant then
		self.killSfx = "giant"
	elseif self.killSfx ~= "giant" then
		self.killN = (self.killN or 0) + 1
		self.killSfx = (heavy or self.killN >= 3 or self.killSfx == "splat") and "splat" or "slice"
	end
	self.nFruits -= 1
	local s = self.s
	local dbl = s.lootDouble > 0 and random() < s.lootDouble
	local n = (dbl and 2 or 1) * (e.giant and GIANT_LOOT or 1)
	self:addLoot(def.id, n)
	self:count("kills", 1)
	self:comboKill(e.x, e.y)
	if e.giant then
		self:count("giants", 1)
		self.fx:ring(e.x, e.y, 4, 26, WHITE, 0.3)
	end
	if #self.fx.texts < 14 or e.giant then
		self:floatText(e.x, e.y - hh - 8, "+" .. n .. " " .. self.upName[def.id], (dbl or e.giant) and GOLD or COIN, { big = true, life = e.giant and 1 or 0.7, vy = -22 })
	end
	if not self.bossSpawned and not self.bossDone then
		self.progress += def.value * (e.giant and GIANT_LOOT or 1)
		if self.progress >= self.quota then
			self.progress = self.quota
			self.bossSpawned = true
			self.bossDelay = 1.6
			self:banner("BIG FRUIT INCOMING!", RED, 1.6)
			ctx.sfx("warn")
		end
	end
	if e.golden then
		-- x2 SEEDS boost / VIP: seedMult, fractional part = chance of one more seed
		local m = s.seedMult or 1
		local n = max(1, floor(m))
		if random() < m - floor(m) then n += 1 end
		-- Golden Grove: a chance to drop twice the seeds
		if s.seedDouble > 0 and random() < s.seedDouble then
			n *= 2
			self:floatText(e.x, e.y - hh - 20, "x2 SEEDS!", GOLD, { big = true, life = 0.9, vy = -16 })
		end
		self:count("seeds", n)
		for k = 1, n do
			table.insert(self.seedFly, { x0 = e.x + self.fx.sx + (k - 1) * 6, y0 = e.y + self.fx.sy, t = -(k - 1) * 0.08 })
		end
		self.fx:burst(e.x, e.y, GOLD, 10, 60)
	end
	if e.giant or heavy then
		self.hitstop = max(self.hitstop, 0.03)
		self.fx:shake(1.5, 0.1)
	end
end

function Hunt:killBoss(e)
	local ctx, data, map = self.ctx, self.ctx.data, self.map
	self.boss = nil
	self.bossDone = true
	self.hitstop = 0.09
	self.fx:shake(4, 0.45)
	local c = self:jc(e.def, 1)
	self:juiceBurst(e.x, e.y, e.def, 60, 170)
	self.fx:burst(e.x, e.y, WHITE, 16, 120)
	self.fx:ring(e.x, e.y, 8, 70, WHITE, 0.45)
	self:addStain(e.x - 14, e.y + 10, c, 2)
	self:addStain(e.x + 16, e.y + 4, self:jc(e.def, 2), 2)
	local first = not data.bosses[map]
	self:banner(first and "BIG FRUIT DEFEATED!" or ("BIG FRUIT x" .. (self.round + 1) .. " DEFEATED!"), COIN, 2.2)
	ctx.sfx("bosskill")
	ctx.music("hunt")
	data.bosses[map] = true
	if data.quota then data.quota[tostring(map)] = nil end
	if data.bossLeft then data.bossLeft[tostring(map)] = nil end
	local was = data.unlocked or 1
	data.unlocked = min(#Config.Maps, max(was, map + 1))
	if data.unlocked > was then self:sfxLater(1.3, "unlock") end -- a new map opened (after the boss jingle)
	-- best map ever opened survives rebirth (quests "OPEN MAP" read it)
	data.bestMap = max(data.bestMap or 1, data.unlocked)
	-- rebirth coin multiplier counts on every coin gain, the boss reward too (bottles get it via moneyBonus)
	-- a repeat boss pays REPEAT_REWARD of the map reward, times its HP growth
	local share = (first and self.round == 0) and 1 or Config.REPEAT_REWARD * Config.REPEAT_HP ^ self.round
	local reward = floor(self.mapDef.reward * share * (self.s.coinMult or 1) * (self.s.rebirthCoins or 1))
	data.money = (data.money or 0) + reward
	data.earned = (data.earned or 0) + reward -- leaderboard counts every coin earned
	self.bossReward = (self.bossReward or 0) + reward
	self.bossKilled = true
	if not first then self:floatText(e.x, e.y - 44, "+" .. Font.num(reward), COIN, { big = true, life = 1.4, vy = -16 }) end
	self:addLoot(e.def.id, 10)
	self:floatText(e.x, e.y - 30, "+10 " .. self.upName[e.def.id], COIN, { big = true, life = 1.4, vy = -16 })
	self:count("bosses", 1)
	Funnels.step(ctx, "Hunt", 4)
	Funnels.ob(ctx, "boss1")
	if (data.unlocked or 1) >= 3 then Funnels.ob(ctx, "map3") end
	-- first win over this map's big fruit: its blade (Config.Blades)
	local blade = Config.bladeForMap(map)
	if blade then
		data.blades = data.blades or {}
		if not data.blades[blade.id] then
			data.blades[blade.id] = true
			self.newBlade = blade
			self:banner("NEW BLADE: " .. string.upper(blade.name) .. "!", GOLD, 2.4)
			self.fx:ring(e.x, e.y, 10, 90, GOLD, 0.6)
		end
	end
	ctx.save(true) -- a beaten boss / new map / new blade goes to the server now (2026-12-09)
	-- next round: the quota starts over (one hunt's worth) and calls a tougher big fruit
	self.round += 1
	self.beaten = true
	self.firstBoss = false
	self.bossDone, self.bossSpawned, self.bossDelay = false, false, -1
	self.progress = 0
	self.quota = self.mapDef.quota0
end

function Hunt:addXp(v: number)
	if self.s.powerStar <= 0 then return end
	self.xp += v
	if not self.starOut and self.xp >= self.xpNeed then
		self.xp -= self.xpNeed
		self.xpNeed *= 1.6
		self.starOut = true
		local e = self:spawnItem("powerstar")
		self.fx:ring(e.x, e.y, 2, 24, GOLD, 0.5)
		self.fx:burst(e.x, e.y, GOLD, 16, 80)
		self:floatText(e.x, e.y - 16, "POWER STAR!", GOLD, { big = true, life = 1.2, vy = -14 })
		self.ctx.sfx("star")
	end
	if self.starOut and self.xp > self.xpNeed then self.xp = self.xpNeed end
end

function Hunt:slash()
	local s, p = self.s, self.p
	local R = self:radius()
	local mx, my = self.ax, self.ay -- the aim point: cursor in "cursor", auto-aim in "move"
	self.rx, self.ry = mx, my -- the reticle snaps onto the slash
	self.atkT = self:cooldown()
	self.swings += 1
	self.windArmed = true -- Second Wind: one roll per swing (the first fruit it hits), not one per fruit
	self.ctx.sfx("swing")
	p.slashT = 0.22
	if abs(mx - p.x) > 1 then p.flip = mx < p.x end
	self.pulse = 0.15
	local a = random() * TAU
	local main, accent = self:slashCols()
	self:slashArc(mx, my, R * 0.95, a, main, 0.14)
	if accent then self:slashArc(mx, my, R * 0.95 - 3, a + 0.2, accent, 0.12) end
	local hits = self:strike(mx, my, R)
	if hits > 0 then
		self:count("hits", 1)
		self.stamina -= self.mapDef.sliceCost or 0
		if s.doubleStrike > 0 and random() < s.doubleStrike then
			self:strike(mx, my, R)
			self:slashArc(mx, my, R * 0.8, a + pi * 0.6, accent or hex(0xBFE8FF), 0.16)
			self:floatText(mx, my - R - 10, "DOUBLE STRIKE!", hex(0x9AD8FF), { big = true, life = 0.6, vy = -18 })
			self.ctx.sfx("double")
		end
		if s.chain > 0 and random() < s.chain then self:chainSlash(mx, my, R) end
		-- Flurry: every 5th swing strikes again (1 + flurry) times at the same spot, a few frames apart
		if s.flurry > 0 and self.swings % FLURRY_EVERY == 0 then
			local fl = self.fl
			fl.n, fl.t, fl.x, fl.y, fl.R, fl.a = 1 + floor(s.flurry), FLURRY_GAP, mx, my, R, a
			self:floatText(mx, my - R - 22, "x" .. (2 + floor(s.flurry)) .. "!", COIN, { big = true, scale = 2, life = 0.7, vy = -16 })
			self.ctx.sfx("double", 0.8)
		end
	end
	if s.clones > 0 and self.swings % max(1, 4 - floor(s.cloneRush)) == 0 then self:shadowTwins(R) end
end

-- slash crescent; the "triple" samurai skin (THREE BLADES) draws three parallel crescents
function Hunt:slashArc(x: number, y: number, r: number, a: number, col: number, life: number)
	if self.skinS == "triple" then
		local dx, dy = cos(a), sin(a)
		local g = max(3, r * 0.28)
		for k = -1, 1 do
			self.fx:arc(x + dx * g * k, y + dy * g * k, r, a, col, life)
		end
	else
		self.fx:arc(x, y, r, a, col, life)
	end
end

-- Chain Slash: the slash jumps to the nearest fruit it did not reach (within CHAIN_R past its edge)
function Hunt:chainSlash(x: number, y: number, R: number)
	local ents = self.ents
	local best, bd = nil, 1e12
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead and e.kind ~= "item" then
			local d2 = (e.x - x) ^ 2 + (e.y - y) ^ 2
			local inR = R + e.r * 0.6
			local far = R + CHAIN_R + e.r * 0.6
			if d2 > inR * inR and d2 <= far * far and d2 < bd then best, bd = e, d2 end
		end
	end
	if not best then return end
	self:bolt(x, y, best.x, best.y, 2, 0)
	self:slashArc(best.x, best.y, 10, random() * TAU, WHITE, 0.14)
	self:deal(best, self:damageAt(best), x, y)
end

-- one Flurry strike (queued from slash, run from step)
function Hunt:flurryStrike()
	local fl = self.fl
	fl.n -= 1
	fl.a += 1.9
	local main, accent = self:slashCols()
	self:slashArc(fl.x, fl.y, fl.R * 0.9, fl.a, accent or main, 0.13)
	self.fx:burst(fl.x, fl.y, WHITE, 4, 50)
	self.ctx.sfx("swing", 0.8, 1.15)
	self:strike(fl.x, fl.y, fl.R)
end

function Hunt:shadowTwins(R: number)
	local ents = self.ents
	local n = #ents
	if n == 0 then return end
	local mul = 1 + self.s.cloneDamage
	self:sfxLater(0.07, "swing", 0.55, 0.75)
	for _ = 1, self.s.clones do
		local tgt = nil
		for _ = 1, 8 do
			local e = ents[random(1, n)]
			if not e.dead and e.kind ~= "item" and ((e.x - self.ax) ^ 2 + (e.y - self.ay) ^ 2) > R * R then
				tgt = e
				break
			end
		end
		if tgt then
			local side = random() < 0.5 and -1 or 1
			table.insert(self.clones, { x = tgt.x - side * 14, y = tgt.y, flip = side < 0, t = 0.3 })
			local _, acc = self:slashCols()
			self:slashArc(tgt.x, tgt.y, 12, random() * TAU, acc or CLONE_C, 0.16)
			local tx, ty = tgt.x, tgt.y
			for i = 1, n do
				local e = ents[i]
				if not e.dead and e.kind ~= "item" then
					local rr = 14 + max(0, e.r * 0.6 - 8) -- giants / boss bodies are wider than the twin's cut
					if ((e.x - tx) ^ 2 + (e.y - ty) ^ 2) <= rr * rr then
						self:deal(e, self:damageAt(e) * mul, tx - side * 14, ty)
					end
				end
			end
		end
	end
end

-- "move" scheme auto-aim. Candidates = fruits/items/boss whose body is within reach of the samurai; the slash
-- point for each is its position pulled in to the reach. Score = how many things a slash there would hit
-- (counted over the nearby list only), tie -> nearest; the current target gets a small bonus so the reticle
-- doesn't flicker. Then the centroid of the best hit group is tried (a wider slice can catch more there).
-- Cost: one pass over ents + at most AIM_CANDS x AIM_NEAR distance checks.
local function aimCount(near, nn: number, x: number, y: number, R: number): number
	local c = 0
	for i = 1, nn do
		local e = near[i]
		local rr = R + e.r * 0.6
		local dx, dy = e.x - x, e.y - y
		if dx * dx + dy * dy <= rr * rr then c += 1 end
	end
	return c
end

function Hunt:autoAim()
	local p = self.p
	local R = self:radius()
	local reach = R + AIM_EXTRA
	local px, py = p.x, p.y
	local near, cand = self.aimNear, self.aimCand
	local nn, nc = 0, 0
	local ents = self.ents
	local nearR = reach + R
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead then
			local dx, dy = e.x - px, e.y - py
			local d2 = dx * dx + dy * dy
			local er = e.r * 0.6
			if nn < AIM_NEAR and d2 <= (nearR + er) ^ 2 then
				nn += 1
				near[nn] = e
				if nc < AIM_CANDS and d2 <= (reach + er) ^ 2 then
					nc += 1
					cand[nc] = e
				end
			end
		end
	end
	local best, bestS, bestD, bx, by = nil, -1, 1e12, 0, 0
	for i = 1, nc do
		local e = cand[i]
		local dx, dy = e.x - px, e.y - py
		local d = sqrt(dx * dx + dy * dy)
		local x, y = e.x, e.y
		if d > reach then x, y = px + dx / d * reach, py + dy / d * reach end
		local sc = aimCount(near, nn, x, y, R) + (e == self.aimEnt and 0.5 or 0)
		if sc > bestS or (sc == bestS and d < bestD) then
			best, bestS, bestD, bx, by = e, sc, d, x, y
		end
	end
	if best then
		-- centroid of what the best slash hits: may catch even more with a wide slice
		local n = floor(bestS)
		if n >= 2 then
			local cx, cy, k = 0, 0, 0
			for i = 1, nn do
				local e = near[i]
				local rr = R + e.r * 0.6
				if (e.x - bx) ^ 2 + (e.y - by) ^ 2 <= rr * rr then
					cx += e.x
					cy += e.y
					k += 1
				end
			end
			cx, cy = cx / k, cy / k
			local dx, dy = cx - px, cy - py
			local d = sqrt(dx * dx + dy * dy)
			if d > reach then cx, cy = px + dx / d * reach, py + dy / d * reach end
			if aimCount(near, nn, cx, cy, R) >= n then bx, by = cx, cy end
		end
		self.ax, self.ay = bx, by
		self.aimHas, self.aimEnt = true, best
	else
		-- nothing in reach: the reticle rests in front of the samurai
		local rest = R + 12 -- near brackets just clear the samurai sprite
		self.ax = math.clamp(px + self.fdx * rest, A.x + 4, A.x + A.w - 4)
		self.ay = math.clamp(py + self.fdy * rest, A.y + 4, A.y + A.h - 4)
		self.aimHas, self.aimEnt = false, nil
	end
	table.clear(near)
	table.clear(cand)
end

------------------------------------------------------------------ items
function Hunt:useItem(e)
	e.dead = true
	local s, ctx = self.s, self.ctx
	local it = e.item
	if it ~= "powerstar" then
		self.nItems -= 1
		self:count("items", 1)
		ctx.sfx("item") -- pickup blip; the tool's own sound plays on top
	end
	self.fx:burst(e.x, e.y, WHITE, 10, 60)
	if it == "powerstar" then
		self:count("stars", 1)
		self.starOut = false
		self.fx:ring(e.x, e.y, 2, 30, GOLD, 0.35)
		self:openDraft()
	elseif it == "shuriken" then
		ctx.sfx("shuriken")
		local zap = s.shurikenZap > 0
		table.insert(self.shurikens, { x = e.x, y = e.y, tgt = nil, gen = 0, left = s.shurikenBounces + (zap and 2 or 0),
			last = nil, fade = 0, rot = 0, zap = zap, lx = e.x, ly = e.y })
	elseif it == "charm_bolt" then
		self:lightning(e.x, e.y)
	elseif it == "charm_frost" then
		self:freezeAll(e.x, e.y)
	elseif it == "windbomb" then
		self:explode(e.x, e.y)
	elseif it == "magnet" then
		ctx.sfx("magnet")
		table.insert(self.magnets, { x = e.x, y = e.y, t = Config.Base.magnetTime, pulse = 0 })
	elseif it == "scroll" then
		ctx.sfx("dragon")
		local dir = random() < 0.5 and 1 or -1
		table.insert(self.dragons, {
			t = 0, dir = dir, y0 = A.y + 50 + random() * (A.h - 100), amp = 30 + random() * 30,
			freq = 1.2 + random() * 0.8, tick = 0, id = random(1, 1e9),
		})
		self:banner("DRAGON!", hex(0xFF6A4A), 1.0)
	end
end

function Hunt:explode(x: number, y: number)
	local s = self.s
	local R = s.bombRadius
	self.fx:ring(x, y, 4, R, WHITE, 0.35)
	self.fx:ring(x, y, 2, R * 0.6, WIND_C, 0.25)
	self.fx:burst(x, y, WIND_C, 24, 150)
	self.fx:shake(3, 0.25)
	self.ctx.sfx("boom")
	local ents = self.ents
	local n = #ents
	for i = 1, n do
		local e = ents[i]
		if not e.dead and e.kind ~= "item" then
			local dx, dy = e.x - x, e.y - y
			local d = sqrt(dx * dx + dy * dy)
			if d <= R + e.r * 0.5 then
				if e.kind ~= "boss" and e.frozen <= 0 then
					local k = 170 / max(d, 1)
					e.pvx += dx * k
					e.pvy += dy * k
				end
				self:deal(e, s.bombDamage, x, y)
			end
		end
	end
end

------------------------------------------------------------------ lightning / frost / thunder
-- pooled bolt; reuses the oldest when all are busy. With tgt: deals dmg (base, per-target bonuses added then)
-- when the bolt appears (after delay), so the numbers pop where the lightning lands.
function Hunt:bolt(x0: number, y0: number, x1: number, y1: number, kind: number, delay: number, tgt, dmg: number?)
	local list = self.bolts
	local b = nil
	for i = 1, MAX_BOLTS do
		if not list[i].on then
			b = list[i]
			break
		end
	end
	if not b then
		b = list[self.boltI]
		self.boltI = self.boltI % MAX_BOLTS + 1
	end
	b.on = true
	b.x0, b.y0, b.x1, b.y1 = x0, y0, x1, y1
	b.t, b.delay = 0, delay
	b.kind = kind
	b.life = kind == 2 and 0.13 or 0.22
	b.seed = random(1, 60000)
	if b.tgt then self:fireBolt(b) end -- recycled before it landed
	b.tgt, b.gen, b.dmg = tgt, tgt and tgt.gen or 0, dmg or 0
	if tgt and delay <= 0 then self:fireBolt(b) end
end

function Hunt:fireBolt(b)
	local e = b.tgt
	b.tgt = nil
	if not e or e.dead or e.gen ~= b.gen then return end
	self.fx:burst(e.x, e.y, b.kind == 3 and BOLT_Y or BOLT_CY, 6, 70)
	self:deal(e, b.dmg, b.x0, b.y0)
end

-- Lightning Charm: jumps nearest-next through lightningChains fruits (BOLT_JUMP px), 4x damage each
function Hunt:lightning(x: number, y: number)
	local s, ents = self.s, self.ents
	self.stamp += 1
	local stamp = self.stamp
	local chains = max(1, floor(s.lightningChains + 0.001))
	local cx, cy = x, y
	self.ctx.sfx("zap")
	self.fx:ring(x, y, 3, 22, BOLT_CY, 0.25)
	self.fx:shake(2, 0.15)
	for k = 1, chains do
		local best, bd = nil, 1e12
		local lim = BOLT_JUMP * BOLT_JUMP
		for i = 1, #ents do
			local e = ents[i]
			if not e.dead and e.kind ~= "item" and e.ltick ~= stamp then
				local d2 = (e.x - cx) ^ 2 + (e.y - cy) ^ 2
				-- the first jump may go anywhere (the charm must always find something)
				if d2 < bd and (k == 1 or d2 <= lim + (e.r * 0.6) ^ 2) then best, bd = e, d2 end
			end
		end
		if not best then break end
		best.ltick = stamp
		self:bolt(cx, cy, best.x, best.y, 1, (k - 1) * 0.035, best, 4 * self:damageAt(best))
		cx, cy = best.x, best.y
	end
end

-- Frost Charm: every fruit freezes (no movement, +50% damage taken); the boss is only slowed
function Hunt:freezeAll(x: number, y: number)
	local ents = self.ents
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead and e.kind ~= "item" then
			e.frozen = FROST_TIME
			if e.kind ~= "boss" then e.pvx, e.pvy = 0, 0 end
			self.fx:burst(e.x, e.y, ICE_C, 3, 30)
		end
	end
	self.timers.freeze = FROST_TIME
	self.fx:ring(x, y, 4, 160, ICE_C, 0.5)
	self.fx:ring(x, y, 2, 90, ICE_WHITE, 0.35)
	self.fx:burst(x, y, ICE_WHITE, 24, 140)
	self:banner("FREEZE!", ICE_C, 1.0)
	self.ctx.sfx("frost")
end

-- THUNDER card: every few seconds bolts from the sky hit 3 * thunder random fruits for 3x damage
function Hunt:thunder()
	local ents = self.ents
	local n = #ents
	if n == 0 then return end
	self.stamp += 1
	local stamp = self.stamp
	local want = 3 * floor(self.s.thunder + 0.001)
	local done = 0
	for k = 1, want do
		for _ = 1, 8 do
			local e = ents[random(1, n)]
			if not e.dead and e.kind ~= "item" and e.ltick ~= stamp then
				e.ltick = stamp
				local top = e.y - e.sprite.h * e.scale / 2
				self:bolt(e.x + random(-16, 16), A.y - 22, e.x, top + 2, 3, (k - 1) * 0.05, e, 3 * self:damageAt(e))
				done += 1
				break
			end
		end
	end
	if done > 0 then
		self.fx:shake(1.5, 0.12)
		self.ctx.sfx("zap")
	end
end

function Hunt:dragonPos(d, tt: number): (number, number)
	local u = tt / DRAGON_DUR
	local span = A.w + 60
	local x = d.dir > 0 and (A.x - 30 + span * u) or (A.x + A.w + 30 - span * u)
	local y = d.y0 + d.amp * sin(u * d.freq * TAU)
	return x, y
end

------------------------------------------------------------------ draft (power star cards)
function Hunt:dealCards()
	local idx = {}
	for i = 1, #Config.Cards do idx[i] = i end
	local cards, wraps = {}, {}
	for k = 1, 3 do
		local j = random(k, #idx)
		idx[k], idx[j] = idx[j], idx[k]
		local card = Config.Cards[idx[k]]
		cards[k] = card
		wraps[k] = Canvas.wrap(card.desc, CARD_TEXT_W)
	end
	self.draft = { cards = cards, wraps = wraps, lock = 0.3 }
end

function Hunt:openDraft()
	self.state = "draft"
	self.snapOk = false
	table.clear(self.fx.texts)
	self.hover = 0
	self.warp = true
	self.joy = nil -- the finger leaves to tap a card; a fresh press makes a new joystick
	self:dealCards()
	self.ctx.sfx("card")
end

function Hunt:cardRect(i: number): (number, number)
	local total = CARD_W * 3 + CARD_GAP * 2
	return floor((W - total) / 2) + (i - 1) * (CARD_W + CARD_GAP), CARD_Y
end

function Hunt:rerollRect(): (number, number, number, number)
	return floor((W - REROLL_W) / 2), CARD_Y + CARD_H + 8, REROLL_W, REROLL_H
end

function Hunt:rerollsLeft(): number
	return floor(self.s.rerolls + 0.001) - self.rerollsUsed
end

function Hunt:applyCard(card)
	if card.stat then
		self.run.cards[card.stat] = (self.run.cards[card.stat] or 0) + card.add
		self:recalc()
	elseif card.timed then
		-- Long Guard: every ARMOR lasts longer
		self.timers[card.timed] += card.time + (card.timed == "armor" and self.s.armorTime or 0)
	elseif card.spawn then
		local e = self:spawnItem(card.spawn)
		self.fx:ring(e.x, e.y, 2, 20, WHITE, 0.4)
	end
end

function Hunt:pickCard(card)
	if self:waiting("reroll") then self.wait = nil end -- a late reroll token stays for the next draft
	self.ctx.sfx("pick")
	Funnels.step(self.ctx, "Hunt", 2)
	self:applyCard(card)
	self.state = "play"
	self.draft = nil
	self:banner(card.name, COIN, 1.0)
end

-- BOOST PACK token: 3 different random cards at once, their icons shown in a banner
function Hunt:applyPack()
	local idx = {}
	for i = 1, #Config.Cards do idx[i] = i end
	local cards = {}
	for k = 1, 3 do
		local j = random(k, #idx)
		idx[k], idx[j] = idx[j], idx[k]
		cards[k] = Config.Cards[idx[k]]
		self:applyCard(cards[k])
	end
	self.packShow = { cards = cards, t = 0 }
	self.fx:ring(self.p.x, self.p.y, 4, 40, COIN, 0.4)
	self.ctx.sfx("card")
end

function Hunt:applyArmor()
	self.timers.armor = max(self.timers.armor, 0) + ARMOR_TIME + self.s.armorTime
	self.fx:ring(self.p.x, self.p.y, 4, 30, hex(0x9AD8FF), 0.4)
	self:banner("ARMOR ON!", hex(0x9AD8FF), 1.0)
	self.ctx.sfx("upgrade")
end

-- draft REROLL: free ones first, then the paid "reroll" token (use owned / buy and wait)
function Hunt:doReroll()
	if not self.draft then return end
	self.ctx.sfx("tab")
	self:dealCards()
	self.draft.lock = 0.15
end

-- gamepad in "move": the cursor sat unused during play, so put it on the middle card / main button
function Hunt:warpCursor(input, x: number, y: number)
	if not self.warp then return end
	self.warp = false
	if self.device == "pad" and self.scheme == "move" then
		input.x, input.y = x, y
		self.mx, self.my = x, y
	end
end

function Hunt:updateDraft(dt: number, input)
	local d = self.draft
	d.lock -= dt
	self.hover = 0
	local wx, wy = self:cardRect(2)
	self:warpCursor(input, wx + CARD_W / 2 + 26, wy + 26) -- beside the icon tile, off the text
	if d.lock <= 0 then
		-- keyboard: 1/2/3 pick a card
		for i = 1, 3 do
			if input.keys[KEY_CARD[i]] then
				self:pickCard(d.cards[i])
				return
			end
		end
	end
	local mx, my = input.x, input.y
	for i = 1, 3 do
		local x, y = self:cardRect(i)
		if inRect(mx, my, x, y - 3, CARD_W, CARD_H + 3) then self.hover = i end
	end
	local rl = self:rerollsLeft()
	local rx, ry, rw, rh = self:rerollRect()
	local rb = inRect(mx, my, rx, ry, rw, rh)
	self.hoverReroll = rb
	if input.pressed and d.lock <= 0 then
		if self.hover > 0 then
			self:pickCard(d.cards[self.hover])
			return
		elseif rb then
			if rl > 0 then
				self.rerollsUsed += 1
				self:doReroll()
			elseif not self:waiting("reroll") and not self.soonT.reroll then
				self:useOrBuy("reroll", function() self:doReroll() end, function() return self.state == "draft" end)
			end
			d.autoT = 4
		end
	end
	-- AUTO HUNT: nobody may be watching, a card gets picked after a few seconds
	if self:autoOn() and not self.wait then
		d.autoT = (d.autoT or 4) - dt
		if d.autoT <= 0 then self:pickCard(d.cards[random(1, 3)]) end
	end
end

------------------------------------------------------------------ run end / results
function Hunt:banner(text: string, color: number, life: number)
	if #self.banners >= 3 then table.remove(self.banners, 1) end
	table.insert(self.banners, { s = text, c = color, t = 0, life = life })
end

function Hunt:outOfStamina()
	self.state = "over"
	self.overT = 1
	self.banners = {}
	self:banner("OUT OF STAMINA!", RED, 1.2)
	self.ctx.sfx("over")
	self.fx:shake(2, 0.2)
end

------------------------------------------------------------------ ONE MORE TRY (token "continue")
local OFFER_W, OFFER_H = 280, 154
local OFFER_X, OFFER_Y = floor((W - OFFER_W) / 2), floor((H - OFFER_H) / 2)
local OFFER_BW, OFFER_BH, OFFER_NW, OFFER_NH = 228, 34, 128, 22
function Hunt:offerRects(): (number, number, number, number, number, number, number, number)
	local bx, by = OFFER_X + floor((OFFER_W - OFFER_BW) / 2), OFFER_Y + 54
	local nx, ny = OFFER_X + floor((OFFER_W - OFFER_NW) / 2), OFFER_Y + 112
	return bx, by, OFFER_BW, OFFER_BH, nx, ny, OFFER_NW, OFFER_NH
end

function Hunt:openOffer()
	self.state = "offer"
	self.offer = { t = OFFER_TIME, lock = 0.45, hover = 0, soonSeen = false }
	self.snapOk = false
	self.warp = true
	self.joy = nil
	self.banners = {}
	table.clear(self.fx.texts)
end

-- what makes one more try worth it right now (nil = nothing special)
function Hunt:offerHook(): string?
	local boss = self.boss
	if boss and not boss.dead then
		return "BIG FRUIT: " .. max(1, floor(boss.hp / boss.maxHp * 100 + 0.5)) .. "% HP LEFT!"
	end
	if self.bossSpawned and not self.bossDone then return "BIG FRUIT IS COMING!" end
	if not self.bossDone then
		local q = self.progress / self.quota
		if q >= 0.5 then return "BOSS QUOTA " .. floor(q * 100) .. "%!" end
	end
	return nil
end

function Hunt:doContinue()
	local s, p = self.s, self.p
	self.continues += 1
	self.offer = nil
	self.state = "play"
	self.snapOk = false
	self.joy = nil
	self.stamina = min(max(0, self.stamina) + CONTINUE_STAMINA, s.maxStamina + CONTINUE_STAMINA)
	self.grace = 0.8
	self.banners = {}
	self:banner("+" .. CONTINUE_STAMINA .. " STAMINA!", GREEN, 1.2)
	self.fx:ring(p.x, p.y, 4, 46, GREEN, 0.45)
	self.fx:burst(p.x, p.y, GREEN, 20, 90)
	self.ctx.sfx("upgrade")
	if self.boss and not self.boss.dead then self.ctx.music("boss") end
end

function Hunt:updateOffer(dt: number, input)
	local o = self.offer
	o.lock -= dt
	local bx, by, bw, bh, nx, ny, nw, nh = self:offerRects()
	self:warpCursor(input, bx + bw / 2, by + bh / 2)
	local mx, my = input.x, input.y
	o.hover = inRect(mx, my, bx, by, bw, bh) and 1 or (inRect(mx, my, nx, ny, nw, nh) and 2 or 0)
	local waiting = self:waiting("continue")
	local soon = self.soonT.continue ~= nil
	if soon then o.soonSeen = true end
	if o.soonSeen and not soon then
		-- "soon": the product is not live yet; the SOON label showed, go on to the results
		self:openResults()
		return
	end
	if not waiting and not soon then
		o.t -= dt
		if o.t <= 0 then
			self:openResults()
			return
		end
	end
	if o.lock > 0 then return end
	local buy = (input.pressed and o.hover == 1) or input.keys[KEY_ENTER]
	local no = (input.pressed and o.hover == 2) or input.keys[KEY_E] or input.keys[KEY_B]
	if buy and not waiting and not soon then
		self:useOrBuy("continue", function() self:doContinue() end, function() return self.state == "offer" end)
	elseif no then
		if waiting then self.wait = nil end -- a late token stays for the next run
		self.ctx.sfx("click")
		self:openResults()
	end
end

function Hunt:commit()
	if self.committed then return end
	self.committed = true
	local data = self.ctx.data
	data.stock = data.stock or {}
	for id, n in self.loot do data.stock[id] = (data.stock[id] or 0) + n end
	data.seeds = (data.seeds or 0) + self.seeds
	data.quota, data.bossLeft = data.quota or {}, data.bossLeft or {}
	local mk = tostring(self.map)
	if data.bosses[self.map] then -- beaten maps keep nothing: repeat bosses start over every hunt
		data.quota[mk], data.bossLeft[mk] = nil, nil
	else
		data.quota[mk] = self.progress > 0 and self.progress or nil
		local b = self.boss
		if b and not b.dead and b.maxHp > 0 then data.bossLeft[mk] = b.hp / b.maxHp end
	end
	data.runs = (data.runs or 0) + 1
	Funnels.ob(self.ctx, "huntEnd1")
	if data.runs >= 5 then Funnels.ob(self.ctx, "hunts5") end
	self.ctx.save(true) -- the hunt's loot is saved at once (closing the game right after kept nothing before)
end

function Hunt:openResults()
	-- seeds still in flight count
	self.seeds += #self.seedFly
	table.clear(self.seedFly)
	if self.state == "play" then self.ctx.sfx("over") end
	if self.boss and not self.boss.dead then self.ctx.music("hunt") end -- the boss stays behind
	self.state = "results"
	self.snapOk = false
	self.hover = 0
	local list = {}
	for _, f in Config.Fruits do
		local n = self.loot[f.id]
		if n and n > 0 then table.insert(list, { def = f, n = n }) end
	end
	self.results = list
	self.resultsT = 0
	-- the haul jingle once the panel is up; the new blade gets its own after it
	if #list > 0 or self.seeds > 0 or self.bossReward then self:sfxLater(0.35, "coins") end
	if self.newBlade then self:sfxLater(1.0, "blade") end
	self.warp = true
	table.clear(self.fx.texts) -- floating loot texts would sit dimmed under the panel
	self:commit()
end

local RES_W = 340
local RES_X = floor((W - RES_W) / 2)
local RES_COLS, RES_CW, RES_CH, RES_GRID_Y = 4, 78, 28, 38
local RES_BW, RES_BH = 140, 26
function Hunt:resultsBox(): (number, number)
	local rows = max(1, math.ceil(#self.results / RES_COLS))
	-- header + grid + divider + seeds line + (boss line) + gap + buttons + bottom pad
	local h = RES_GRID_Y + rows * RES_CH + 4 + 8 + 13 + (self.bossReward and 14 or 0) + (self.newBlade and 16 or 0) + 10 + RES_BH + 12
	return floor((H - h) / 2), h
end
function Hunt:resultButtons(): (number?, number, number, number, number)
	local ry, rh = self:resultsBox()
	local by = ry + rh - 12 - RES_BH
	-- tutorial hunt: only TO THE STAND (HUNT AGAIN skipped the stand and the upgrade lesson)
	if self.tut then return nil, RES_X + floor((RES_W - RES_BW) / 2), by, RES_BW, RES_BH end
	return RES_X + 20, RES_X + RES_W - 20 - RES_BW, by, RES_BW, RES_BH
end

function Hunt:updateResults(dt: number, input)
	self.resultsT += dt
	local x1, x2, by, bw, bh = self:resultButtons()
	self:warpCursor(input, x2 + bw / 2, by + bh / 2)
	local mx, my = input.x, input.y
	self.hover = (x1 and inRect(mx, my, x1, by, bw, bh)) and 1 or (inRect(mx, my, x2, by, bw, bh) and 2 or 0)
	local go = input.pressed and self.hover > 0
	-- keyboard: Enter = TO THE STAND
	if input.keys[KEY_ENTER] then
		self.hover, go = 2, true
	end
	if go and self.resultsT > 0.35 and not self.leaving then
		self.leaving = true
		self.ctx.sfx("click")
		self:commit()
		if self.hover == 1 then
			self.ctx.goWipe("Hunt", { map = self.map })
		else
			self.ctx.goWipe("Shop", { fromHunt = true, loot = self.loot, seeds = self.seeds, lootApplied = true })
		end
	end
end

local HINT, HINT_PAD, HINT_TOUCH = "[E] RETURN", "[B] RETURN", "RETURN"
-- PC: "[E] RETURN" text in the bottom-right corner (click area 18px tall); gamepad: "[B] RETURN";
-- touch: a real 20px button
function Hunt:hintText(): string
	return self.device == "pad" and HINT_PAD or HINT
end
function Hunt:hintRect(): (number, number, number, number)
	if self.touch then
		local w = Canvas.textWidth(HINT_TOUCH) + 18
		return W - 4 - w, H - 23, w, 20
	end
	local w = Canvas.textWidth(self:hintText())
	return W - 6 - w - 4, H - 18, w + 8, 18
end

-- top of the top-left HUD cluster: below Roblox's own buttons when they cover the canvas corner (phones)
function Hunt:hudTop(): number
	local sf = self.ctx.safe
	if sf and sf.x > STAM_X then return floor(sf.y) end
	return 0
end

------------------------------------------------------------------ HUD buttons: pre-run strip, AUTO, SUMMON
-- low in the field: clear of the landing samurai (center), the GO! banner and the move hint
local STRIP_Y, STRIP_H, STRIP_GAP = 212, 22, 8
local STRIP_DEF = {
	{ key = "armor", use = "USE ARMOR", done = "ARMOR ON!", pad = "[X] " },
	{ key = "cards3", use = "USE BOOST PACK", done = "PACK USED!", pad = "[Y] " },
}
-- visible strip buttons: { key, label, used, x, y, w, h } (cached table, rebuilt each call)
function Hunt:stripButtons()
	local st = self.strip
	local list = st.list or {}
	st.list = list
	table.clear(list)
	local total = 0
	for _, d in STRIP_DEF do
		local used = st[d.key] == true
		local n = self:tokens(d.key)
		if used or n > 0 then
			local label = used and d.done or (d.use .. " (" .. n .. ")")
			if self.device == "pad" and not used then label = d.pad .. label end
			local w = Canvas.textWidth(label) + 18
			table.insert(list, { key = d.key, label = label, used = used, w = w })
			total += w
		end
	end
	total += STRIP_GAP * max(0, #list - 1)
	local x = floor((W - total) / 2)
	for _, b in list do
		b.x, b.y, b.h = x, STRIP_Y, STRIP_H
		x += b.w + STRIP_GAP
	end
	return list
end

-- AUTO button (top right, under the XP bar): owned = on/off switch, not owned = lock + robux price
function Hunt:autoLabel(): string
	local pre = self.device == "pad" and "[Y] " or ""
	return pre .. "AUTO"
end
function Hunt:autoRect(): (number, number, number, number)
	local tw = Canvas.textWidth(self:autoLabel())
	local w
	if self.s.autoHunt then
		w = 7 + tw + 5 + 15 + 7
	elseif self.autoBuying or self.soonT.autohunt then
		w = 7 + Canvas.textWidth(self.autoBuying and "WAIT..." or "SOON") + 7
	else
		w = 6 + 9 + 3 + tw + 5 + 9 + 2 + Canvas.textWidth(tostring(robuxPrice("autohunt"))) + 6
	end
	return W - 6 - w, 19, w, 20
end

function Hunt:toggleAuto()
	local ctx = self.ctx
	if self.s.autoHunt then
		ctx.sfx("click")
		ctx.data.autoHunt = not ctx.data.autoHunt
		ctx.save()
		self.ai.tgt, self.ai.wx = nil, nil
		self:banner(ctx.data.autoHunt and "AUTO HUNT ON!" or "AUTO HUNT OFF", ctx.data.autoHunt and AUTO_C or LGRAY, 1.0)
	elseif not self.autoBuying and not self.soonT.autohunt then
		local res = ctx.buy and ctx.buy("autohunt") or "soon"
		if res == "soon" then
			self.soonT.autohunt = 1.5
			ctx.sfx("deny")
		else
			ctx.sfx("buy")
			self.autoBuying = true
			self.autoBuyT = 0
		end
	end
end

-- SUMMON BOSS: one boss per run; hidden while the boss is out or on its way
-- the first-session tutorial hunt shows no Robux buttons (an owned AUTO HUNT pass still shows)
function Hunt:autoShown(): boolean
	return not self.tut or (self.s.autoHunt and true or false)
end
function Hunt:canSummon(): boolean
	-- repeat bosses (2026-12-11): summoning works after a boss falls too, it calls the next, tougher one
	return not self.tut and self.state == "play" and self.p.landed and not self.boss and self.bossDelay <= 0 and not self.bossSpawned
end
function Hunt:summonLabel(): (string, string?)
	-- label, right part (nil = robux price)
	if self:waiting("summon") then return "WAITING...", "" end
	if self.soonT.summon then return "SOON", "" end
	local pre = self.device == "pad" and "[X] " or ""
	local n = self:tokens("summon")
	if n > 0 then return pre .. "BOSS", "USE (" .. n .. ")" end
	return pre .. "BOSS", nil
end
function Hunt:summonRect(): (number, number, number, number)
	local label, right = self:summonLabel()
	local rw = right == nil and (9 + 2 + Canvas.textWidth(tostring(robuxPrice("summon")))) or Canvas.textWidth(right)
	local w = 6 + Canvas.textWidth(label) + (rw > 0 and 5 + rw or 0) + 6
	local hx = self:hintRect()
	return hx - 6 - w, H - 23, w, 20
end
function Hunt:summonNow()
	if not self:canSummon() then return end
	self.progress = self.quota
	self.bossSpawned = true
	self.bossDelay = 1.2
	self:banner("BIG FRUIT SUMMONED!", RED, 1.2)
	self.ctx.sfx("warn")
end

-- returns true when a HUD button took the press
function Hunt:updateButtons(dt: number, input): boolean
	local ctx = self.ctx
	local mx, my = input.x, input.y
	local pressed = input.pressed
	if self.autoBuying then
		self.autoBuyT = (self.autoBuyT or 0) + dt
		if self.autoBuyT > OFFER_WAIT_MAX then self.autoBuying = false end
	end
	-- pre-run token strip (owned ARMOR / BOOST PACK tokens only, no purchase prompts)
	local st = self.strip
	if st then
		if self.p.landed then st.t -= dt end
		local list = self:stripButtons()
		local open = 0
		for _, b in list do if not b.used then open += 1 end end
		if open == 0 and st.t > 0.8 then st.t = 0.8 end
		if st.t <= 0 or #list == 0 then
			self.strip = nil
		else
			st.hover = 0
			for i, b in list do
				if inRect(mx, my, b.x, b.y, b.w, b.h) then st.hover = i end
			end
			local fire = nil
			if pressed and st.hover > 0 then fire = list[st.hover].key end
			if input.keys[KEY_X] then fire = "armor" elseif input.keys[KEY_Y] then fire = "cards3" end
			if fire and not st[fire] and self:tokens(fire) > 0 and ctx.useToken and ctx.useToken(fire) then
				st[fire] = true
				if fire == "armor" then self:applyArmor() else self:applyPack() end
				return true
			end
			if pressed and st.hover > 0 then return true end
		end
	end
	local stripKeys = self.strip ~= nil
	-- AUTO
	local ax, ay, aw, ah = self:autoRect()
	self.autoHover = self:autoShown() and inRect(mx, my, ax, ay, aw, ah)
	if self:autoShown() and ((pressed and self.autoHover) or (not stripKeys and input.keys[KEY_Y])) then
		self:toggleAuto()
		return true
	end
	-- SUMMON
	if self:canSummon() then
		local sx, sy, sw, sh = self:summonRect()
		self.summonHover = inRect(mx, my, sx, sy, sw, sh)
		if (pressed and self.summonHover) or (not stripKeys and input.keys[KEY_X]) then
			if not self.wait and not self.soonT.summon then
				self:useOrBuy("summon", function() self:summonNow() end, function() return self:canSummon() end)
			end
			return true
		end
	else
		self.summonHover = false
		if self:waiting("summon") then self.wait = nil end
	end
	return false
end

------------------------------------------------------------------ AUTO HUNT brain
-- target: the boss > a power star > other items > the best fruit cluster (count / distance); nothing -> wander
function Hunt:aiPick()
	local boss = self.boss
	if boss and not boss.dead then return boss end
	local p = self.p
	local ents = self.ents
	local R = self:radius() * 1.5
	local R2 = R * R
	local best, bs = nil, 0
	local n = #ents
	for i = 1, n do
		local e = ents[i]
		if not e.dead then
			local d = sqrt((e.x - p.x) ^ 2 + (e.y - p.y) ^ 2)
			local sc
			if e.kind == "item" then
				sc = (e.item == "powerstar" and 100 or 8) / (1 + d / 150)
			else
				local cnt = (e.golden and 2 or 1) + (e.giant and 3 or 0)
				local m = 0
				for k = 1, n do
					local f = ents[k]
					if f ~= e and not f.dead and f.kind == "fruit" and (f.x - e.x) ^ 2 + (f.y - e.y) ^ 2 <= R2 then
						cnt += 1
						m += 1
						if m >= 12 then break end
					end
				end
				sc = cnt / (1 + d / 110)
			end
			if sc > bs then best, bs = e, sc end
		end
	end
	return best
end

function Hunt:autoMove(dt: number): (number, number)
	local p, ai = self.p, self.ai
	if not p.landed then return 0, 0 end
	ai.t -= dt
	local tgt = ai.tgt
	if tgt and (tgt.dead or tgt.gen ~= ai.gen) then tgt = nil end
	if ai.t <= 0 or not tgt then
		ai.t = 0.35
		tgt = self:aiPick()
		ai.tgt = tgt
		if tgt then ai.gen = tgt.gen end
	end
	local reach = self:reach()
	local tx, ty, stop, k
	if tgt then
		tx, ty, k = tgt.x, tgt.y, 1
		stop = tgt.kind == "boss" and (tgt.r * 0.85 + 8 + reach * 0.4) or reach * 0.5
		ai.wx = nil
	else
		if not ai.wx or (ai.wx - p.x) ^ 2 + (ai.wy - p.y) ^ 2 < 144 then
			ai.wx = A.x + 40 + random() * (A.w - 80)
			ai.wy = A.y + 40 + random() * (A.h - 80)
		end
		tx, ty, stop, k = ai.wx, ai.wy, 8, 0.6
	end
	local dx, dy = tx - p.x, ty - p.y
	local d = sqrt(dx * dx + dy * dy)
	if d <= stop then return 0, 0 end
	k *= min(1, (d - stop) / 24 + 0.35) -- ease in near the stop distance
	return dx / d * k, dy / d * k
end

------------------------------------------------------------------ update
-- move vector for the "move" scheme: WASD / left stick from the input, or the on-screen joystick on touch
function Hunt:updateMove(input, used: boolean?, dt: number?)
	local mvx, mvy = 0, 0
	if self.auto and self.state == "play" then
		-- AUTO HUNT: the AI walks; player movement input is ignored (a hint says how to take over)
		self.joy = nil
		if (input.moveX or 0) ~= 0 or (input.moveY or 0) ~= 0 or (input.pressed and not used and self.touch) then
			self.autoWarn = 1.8
		end
		mvx, mvy = self:autoMove(dt or 0)
	elseif self.scheme == "move" and self.state == "play" then
		if self.device == "touch" then
			local j = self.joy
			if j and not input.down then
				self.joy = nil
				j = nil
			elseif not j and input.down and input.pressed then
				-- finger down anywhere that is not the RETURN button: the joystick base appears under it
				local hx, hy, hw, hh = self:hintRect()
				if not used and not inRect(input.x, input.y, hx, hy, hw, hh) then
					local m = JOY_R + 4
					j = { bx = math.clamp(input.x, m, W - 1 - m), by = math.clamp(input.y, m, H - 1 - m), kx = 0, ky = 0 }
					self.joy = j
				end
			end
			if j then
				local dx, dy = input.x - j.bx, input.y - j.by
				local d = sqrt(dx * dx + dy * dy)
				if d > JOY_R then dx, dy, d = dx / d * JOY_R, dy / d * JOY_R, JOY_R end
				j.kx, j.ky = dx, dy
				if d > JOY_R * 0.15 then mvx, mvy = dx / JOY_R, dy / JOY_R end
			end
		else
			mvx, mvy = input.moveX or 0, input.moveY or 0
			local l = mvx * mvx + mvy * mvy
			if l > 1 then
				l = sqrt(l)
				mvx, mvy = mvx / l, mvy / l
			end
		end
	else
		self.joy = nil
	end
	self.mvx, self.mvy = mvx, mvy
end

function Hunt:update(dt: number, input)
	self.rt += dt
	if self.tut and self.state == "play" and self.p.landed then self.tutT += dt end
	local later = self.later
	if #later > 0 then
		local i = 1
		while i <= #later do
			local l = later[i]
			l.t -= dt
			if l.t <= 0 then
				self.ctx.sfx(l.name, l.vol, l.pitch)
				table.remove(later, i)
			else
				i += 1
			end
		end
	end
	self.mx, self.my = input.x, input.y
	self.touch = input.touch
	self.device = input.device or (input.touch and "touch" or "pc")
	self:pollPremium(dt)
	local auto = self:autoOn()
	self.auto = auto
	-- AUTO HUNT drives the samurai through the "move" machinery (auto-aim + AI move vector) on every scheme
	self.scheme = (auto or input.scheme == "move") and "move" or "cursor"
	-- PC "move": the mouse is not needed in play, show its pointer only for a moment after it moves
	if self.mx ~= self.lastMx or self.my ~= self.lastMy then
		self.lastMx, self.lastMy, self.mouseT = self.mx, self.my, 1.5
	elseif self.mouseT > 0 then
		self.mouseT -= dt
	end
	if self.autoWarn > 0 then self.autoWarn -= dt end
	-- gamepad "move": the left stick walks the samurai during play; in cards/results it moves the cursor again
	-- (AUTO: the stick keeps the cursor so the HUD buttons stay reachable)
	if self.scheme == "move" and not auto and self.device == "pad" and (self.state == "play" or self.state == "over") then
		input.captureStick = true
	end
	if self.packShow then
		self.packShow.t += dt
		if self.packShow.t > 2.4 then self.packShow = nil end
	end
	if self.state == "results" then return self:updateResults(dt, input) end
	if self.state == "draft" then return self:updateDraft(dt, input) end
	if self.state == "offer" then return self:updateOffer(dt, input) end
	local used = false -- a HUD button took this press (not a joystick / RETURN tap)
	if self.state == "play" then used = self:updateButtons(dt, input) end
	self:updateMove(input, used, dt)
	if self.state == "play" then
		local hx, hy, hw, hh = self:hintRect()
		local tap = input.pressed and not used and not self.joy and inRect(input.x, input.y, hx, hy, hw, hh)
		if input.keys[KEY_E] or input.keys[KEY_B] or tap then
			self:openResults()
			return
		end
	end
	if self.hitstop > 0 then
		self.hitstop -= dt
		self:flushSfx(dt) -- hits from outside step (HUD, tokens) still sound during the freeze
		return
	end
	if self.state == "over" then
		self.overT -= dt
		dt *= 0.3
		if self.overT <= 0 then
			local want = self.continues < MAX_CONTINUES and not self.tut
				and (self.ctx.data.runs or 0) >= OFFER_MIN_RUNS and self:offerHook() ~= nil
			if want then self:openOffer() else self:openResults() end
			return
		end
	end
	self:step(dt)
end

function Hunt:step(dt: number)
	local s, p, fx = self.s, self.p, self.fx
	self.t += dt
	if p.landed and self.state == "play" then self.ht += dt end
	if self.comboT > 0 then
		self.comboT -= dt
		if self.comboT <= 0 then self.combo = 0 end
	end
	if self.comboPop > 0 then self.comboPop -= dt end
	if self.hurtT > 0 then self.hurtT -= dt end
	local tm = self.timers
	tm.armor, tm.big, tm.rage = max(0, tm.armor - dt), max(0, tm.big - dt), max(0, tm.rage - dt)
	tm.frenzy, tm.freeze = max(0, tm.frenzy - dt), max(0, tm.freeze - dt)
	if self.pulse > 0 then self.pulse -= dt end

	-- banners
	local b = self.banners[1]
	if b then
		b.t += dt
		if b.t >= b.life then table.remove(self.banners, 1) end
	end

	-- samurai
	if p.drop > 0 then
		p.drop -= dt
		local k = 1 - max(0, p.drop) / 0.45
		p.y = p.ty - 170 * (1 - k) * (1 - k)
		if p.drop <= 0 then
			p.y = p.ty
			p.sq = 1
			p.landed = true
			fx:burst(p.x, p.y + 9, mix(WHITE, hex(self.mapDef.ground[1]), 0.4), 18, 60)
			fx:burst(p.x, p.y + 9, WHITE, 8, 40)
			fx:shake(2, 0.15)
			self:banner("GO!", WHITE, 0.9)
			self.ctx.sfx("unsheath")
			if self.bossBack and self.bossDelay <= 0 then
				self.bossDelay = 2.5
				self:banner("THE BIG FRUIT IS BACK!", RED, 1.6)
			end
			-- STARTING STAR pass: every run opens with a card pick
			if s.startDraft and not self.startDrafted then
				self.startDrafted = true
				self:openDraft()
			end
		end
	else
		local wx, wy = 0, 0
		if self.scheme == "move" then
			-- walk by the move vector (WASD / stick / joystick); same easing as the cursor chase
			wx, wy = self.mvx * MOVE_SPEED, self.mvy * MOVE_SPEED
			local ml = self.mvx * self.mvx + self.mvy * self.mvy
			if ml > 0.04 then
				ml = sqrt(ml)
				self.fdx, self.fdy = self.mvx / ml, self.mvy / ml
			end
		else
			local tx = math.clamp(self.mx, A.x + 12, A.x + A.w - 12)
			local ty = math.clamp(self.my, A.y + 14, A.y + A.h - 12)
			local dx, dy = tx - p.x, ty - p.y
			local d = sqrt(dx * dx + dy * dy)
			if d > 10 then
				local sp = min(MOVE_SPEED, (d - 10) * 5)
				wx, wy = dx / d * sp, dy / d * sp
			end
		end
		local k = min(1, dt * 10)
		p.vx += (wx - p.vx) * k
		p.vy += (wy - p.vy) * k
		p.x = math.clamp(p.x + p.vx * dt, A.x + 12, A.x + A.w - 12)
		p.y = math.clamp(p.y + p.vy * dt, A.y + 14, A.y + A.h - 12)
		local boss = self.boss
		if boss and not boss.dead then
			local bx, by = p.x - boss.x, p.y - boss.y
			local bd = sqrt(bx * bx + by * by)
			local minD = boss.r * 0.85 + 8
			if bd < minD then
				if bd < 0.01 then bx, by, bd = -1, 0, 1 end
				p.x = math.clamp(boss.x + bx / bd * minD, A.x + 12, A.x + A.w - 12)
				p.y = math.clamp(boss.y + by / bd * minD, A.y + 14, A.y + A.h - 12)
			end
		end
		if p.slashT <= 0 then
			if abs(p.vx) > 6 then
				p.flip = p.vx < 0
			elseif self.scheme == "move" and self.aimHas and abs(self.ax - p.x) > 3 then
				p.flip = self.ax < p.x -- standing still: face the target
			end
		end
	end
	if p.slashT > 0 then p.slashT -= dt end
	if p.sq > 0 then p.sq = max(0, p.sq - dt * 5) end
	p.anim += dt

	-- spawning
	if p.landed and self.state == "play" then
		-- Fruit Frenzy: every FRENZY_EVERY sec spawns x3 and +15 fruits for 4 + 2 * level sec
		if s.frenzy > 0 then
			self.frenzyT += dt
			if self.frenzyT >= FRENZY_EVERY then
				self.frenzyT -= FRENZY_EVERY
				tm.frenzy = 4 + 2 * floor(s.frenzy + 0.001)
				self:banner("FRUIT FRENZY!", hex(0x7CE04A), 1.4)
				fx:ring(p.x, p.y, 6, 70, hex(0x7CE04A), 0.4)
				self.ctx.sfx("upgrade", 0.8)
			end
		end
		local frenzy = tm.frenzy > 0
		self.spawnT += dt
		local interval = (frenzy and s.spawnInterval / 3 or s.spawnInterval) / min(SPAWN_MAX, 1 + self.ht / SPAWN_RAMP)
		local maxF = frenzy and s.maxFruits + 15 or s.maxFruits
		while self.spawnT >= interval do
			self.spawnT -= interval
			local items = self.itemList
			if #items > 0 and self.nItems < 3 and random() < s.itemChance + 0.04 then
				local e = self:spawnItem(items[random(1, #items)])
				fx:ring(e.x, e.y, 2, 12, WHITE, 0.25)
			elseif self.nFruits < maxF then
				local e = self:spawnFruit(self:pickFruit())
				if frenzy then fx:burst(e.x, e.y, hex(0xA8F088), 4, 30) end
			end
		end
		-- long hunts: a new fruit of this map opens every TIER_STEP s; rotten fruits come more and more often
		local opened = floor(self.ht / TIER_STEP)
		if opened > self.tierSeen and opened <= #self.order - 1 then
			self.tierSeen = opened
			local f = self.order[opened + 1]
			self:floatText(A.x + A.w / 2, A.y + 26, "NEW: " .. self.upName[f.id] .. "S", COIN, { big = true, life = 1.6, vy = -6 })
			self.ctx.sfx("item", 0.6)
		end
		self.rotT -= dt
		if self.rotT <= 0 then
			self.rotT = max(ROT_EVERY_MIN, ROT_EVERY0 - self.ht / ROT_RAMP) * (self.newbie and 1.5 or 1)
			local cap = self.newbie and 1 + floor(self.ht / 45) or ROT_MAX0 + floor(self.ht / 30) -- first hunts: gentler
			if self.nRot < min(ROT_MAX, cap) then
				self:spawnRotten()
				self:count("rottenSeen", 1)
				if (self.ctx.data.counters.rottenSeen or 0) <= 1 then -- the first rotten fruit ever
					self:banner("ROTTEN FRUIT! DON'T LET IT BITE", ROT_C, 2)
				end
			end
		end
		if s.thunder > 0 then
			self.thunderT += dt
			if self.thunderT >= THUNDER_EVERY then
				self.thunderT -= THUNDER_EVERY
				self:thunder()
			end
		end
		-- Flurry strikes queued by slash()
		local fl = self.fl
		if fl.n > 0 then
			fl.t -= dt
			while fl.n > 0 and fl.t <= 0 do
				fl.t += FLURRY_GAP
				self:flurryStrike()
			end
		end
		if self.bossDelay > 0 then
			self.bossDelay -= dt
			if self.bossDelay <= 0 then self:spawnBoss() end
		end
		-- second hunt without Power Star: one free star, so the card draft shows up early
		if self.freeStar and self.p.landed then
			self.freeStarT -= dt
			if self.freeStarT <= 0 and not self.starOut then
				self.freeStar = false
				self.starOut = true
				local e = self:spawnItem("powerstar")
				self.fx:ring(e.x, e.y, 2, 24, GOLD, 0.5)
				self.fx:burst(e.x, e.y, GOLD, 16, 80)
				self:floatText(e.x, e.y - 16, "FREE POWER STAR!", GOLD, { big = true, life = 1.6, vy = -14 })
				self.ctx.sfx("star")
			end
		end
	end

	-- entities
	local ents = self.ents
	local decay = 1 - min(1, dt * 2.5)
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead then
			e.age += dt
			if e.flash > 0 then e.flash -= dt end
			if e.sq > 0 then e.sq = max(0, e.sq - dt * 6) end
			local sp = e.spd
			local frozen = false
			if e.frozen > 0 then
				e.frozen -= dt
				if e.kind == "boss" then
					sp *= 0.5 -- the boss is only slowed
				else
					frozen = true
					e.pvx, e.pvy = 0, 0
					if random() < dt * 3 * e.scale then
						fx:particle(e.x + random(-7, 7) * e.scale, e.y + random(-7, 5) * e.scale, (random() - 0.5) * 8, 6, random() < 0.5 and ICE_WHITE or ICE_C, 0.5, 1, 0)
					end
				end
			end
			if s.frostAura > 0 and e.kind ~= "item" and self:inAura(e) then sp *= 0.5 end
			local vx, vy
			if frozen then
				vx, vy = 0, 0
			elseif e.kind == "rotten" then
				-- creeps after the samurai, wobbling a little
				local dx, dy = p.x - e.x, p.y - e.y
				local d = sqrt(dx * dx + dy * dy) + 0.01
				local wob = sin(e.age * 3 + e.phase) * 0.5
				if e.stun > 0 then
					e.stun -= dt
					vx, vy = 0, 0
				else
					vx, vy = (dx / d - dy / d * wob) * sp, (dy / d + dx / d * wob) * sp
					if d < e.r + 6 and self.hurtT <= 0 and self.state == "play" and p.landed then self:bite(e) end
				end
			elseif e.kind == "boss" then
				local dx, dy = e.x - p.x, e.y - p.y
				local d = sqrt(dx * dx + dy * dy) + 0.01
				e.ang += (random() - 0.5) * dt * 3
				local hx, hy = cos(e.ang) * 0.7 + dx / d, sin(e.ang) * 0.7 + dy / d
				local hl = sqrt(hx * hx + hy * hy) + 0.001
				vx, vy = hx / hl * sp, hy / hl * sp
			else
				e.ang += (random() - 0.5) * dt * 2.5
				vx, vy = cos(e.ang) * sp, sin(e.ang) * sp
			end
			e.pvx *= decay
			e.pvy *= decay
			local nx, ny = e.x + (vx + e.pvx) * dt, e.y + (vy + e.pvy) * dt
			local x0, y0, x1, y1 = self:bounds(e)
			if nx < x0 then
				nx = x0
				if cos(e.ang) < 0 then e.ang = pi - e.ang end
				e.pvx = abs(e.pvx) * 0.6
			elseif nx > x1 then
				nx = x1
				if cos(e.ang) > 0 then e.ang = pi - e.ang end
				e.pvx = -abs(e.pvx) * 0.6
			end
			if ny < y0 then
				ny = y0
				if sin(e.ang) < 0 then e.ang = -e.ang end
				e.pvy = abs(e.pvy) * 0.6
			elseif ny > y1 then
				ny = y1
				if sin(e.ang) > 0 then e.ang = -e.ang end
				e.pvy = -abs(e.pvy) * 0.6
			end
			e.x, e.y = nx, ny
			if e.kind == "item" then
				e.life -= dt
				if e.item == "shuriken" then e.rot += dt * 9 elseif e.item == "powerstar" then e.rot += dt * 2.5 end
				if e.item == "powerstar" and random() < dt * 10 then
					fx:particle(e.x + random(-8, 8), e.y + random(-8, 8), 0, -12, random() < 0.5 and GOLD or WHITE, 0.5, 1, 0)
				end
				if e.life <= 0 then
					e.dead = true
					self.nItems -= 1
					fx:burst(e.x, e.y, WHITE, 5, 30)
				end
			elseif e.kind == "rotten" and random() < dt * 6 then
				-- stink: little dark-green puffs rising
				fx:particle(e.x + random(-6, 6), e.y - e.r * 0.5, (random() - 0.5) * 6, -12, random() < 0.5 and ROT_C or hex(0x5E3A6A), 0.6, 1, 0)
			elseif e.golden and random() < dt * 7 then
				fx:particle(e.x + random(-7, 7), e.y + random(-7, 5), 0, -10, random() < 0.5 and WHITE or COIN, 0.45, 1, 0)
			end
		end
	end

	-- magnets pull fruits into a pile
	local mags = self.magnets
	local mi = 1
	while mi <= #mags do
		local m = mags[mi]
		m.t -= dt
		m.pulse -= dt
		if m.pulse <= 0 then
			m.pulse = 0.45
			fx:ring(m.x, m.y, 34, 6, MAGNET_C, 0.4)
		end
		for i = 1, #ents do
			local e = ents[i]
			if not e.dead and e.kind == "fruit" then
				local dx, dy = m.x - e.x, m.y - e.y
				local d = sqrt(dx * dx + dy * dy)
				if d > 8 and d < 170 then
					local k = 200 * dt / d
					e.pvx += dx * k
					e.pvy += dy * k
					local pl = sqrt(e.pvx * e.pvx + e.pvy * e.pvy)
					if pl > 70 then e.pvx, e.pvy = e.pvx / pl * 70, e.pvy / pl * 70 end
				elseif d <= 8 then
					e.pvx *= 0.8
					e.pvy *= 0.8
				end
			end
		end
		if m.t <= 0 then
			fx:burst(m.x, m.y, MAGNET_C, 8, 40)
			table.remove(mags, mi)
		else
			mi += 1
		end
	end

	-- aim point: the cursor, or the best spot within reach of the samurai ("move")
	if self.scheme == "move" then
		self:autoAim()
		local k = min(1, dt * 18)
		self.rx += (self.ax - self.rx) * k
		self.ry += (self.ay - self.ry) * k
	else
		self.ax, self.ay = self.mx, self.my
		self.rx, self.ry = self.mx, self.my
		self.aimHas, self.aimEnt = false, nil
	end

	-- attack
	if self.atkT > 0 then self.atkT -= dt end
	if self.atkT <= 0 and p.landed and self.state == "play" and (self.scheme ~= "move" or self.aimHas) then
		local R = self:radius()
		local mx, my = self.ax, self.ay
		for i = 1, #ents do
			local e = ents[i]
			if not e.dead then
				local rr = R + e.r * 0.6
				if (e.x - mx) ^ 2 + (e.y - my) ^ 2 <= rr * rr then
					self:slash()
					break
				end
			end
		end
	end

	-- shurikens
	local shs = self.shurikens
	local si = 1
	while si <= #shs do
		local sh = shs[si]
		sh.rot += dt * 14
		local remove = false
		if sh.fade > 0 then
			sh.fade -= dt
			sh.x += cos(sh.rot) * 0.2
			remove = sh.fade <= 0
		else
			local tg = sh.tgt
			if not tg or tg.dead or tg.gen ~= sh.gen then
				tg = self:nearest(sh.x, sh.y, sh.last)
				sh.tgt = tg
				if tg then sh.gen = tg.gen end
			end
			if not tg then
				sh.fade = 0.3
			else
				local dx, dy = tg.x - sh.x, tg.y - sh.y
				local d = sqrt(dx * dx + dy * dy)
				local step = (sh.zap and 1500 or 280) * dt
				if d <= step + 4 then
					sh.x, sh.y = tg.x, tg.y
					if sh.zap then
						-- Storm Shuriken: a small lightning trail from the last hit
						self:bolt(sh.lx, sh.ly, sh.x, sh.y, 2, 0)
						sh.lx, sh.ly = sh.x, sh.y
						fx:burst(sh.x, sh.y, BOLT_CY, 3, 50)
					end
					self:deal(tg, s.shurikenDamage, sh.x - dx, sh.y - dy)
					fx:burst(sh.x, sh.y, WHITE, 4, 50)
					sh.last = tg
					sh.tgt = nil
					sh.left -= 1
					if sh.left < 0 then sh.fade = 0.3 end
				else
					sh.x += dx / d * step
					sh.y += dy / d * step
				end
			end
		end
		if remove then table.remove(shs, si) else si += 1 end
	end

	-- dragons
	local drs = self.dragons
	local di = 1
	while di <= #drs do
		local d = drs[di]
		d.t += dt
		d.tick -= dt
		if d.tick <= 0 then
			d.tick = 0.2
			d.id += 1
			local dsz = 1 + s.dragonSize
			local ddmg = 5 * s.damage * (1 + s.dragonDamage)
			for k = 0, DRAGON_SEGS do
				local tt = d.t - k * DRAGON_LAG
				if tt >= 0 and tt <= DRAGON_DUR then
					local x, y = self:dragonPos(d, tt)
					for i = 1, #ents do
						local e = ents[i]
						if not e.dead and e.kind ~= "item" and e.dtick ~= d.id then
							local rr = (k == 0 and 12 or 8) * dsz + e.r * 0.6
							if (e.x - x) ^ 2 + (e.y - y) ^ 2 <= rr * rr then
								e.dtick = d.id
								self:deal(e, ddmg, x, y)
							end
						end
					end
				end
			end
		end
		if random() < dt * 20 then
			local x, y = self:dragonPos(d, min(d.t, DRAGON_DUR))
			fx:particle(x, y, -d.dir * 20, (random() - 0.5) * 20, random() < 0.5 and GOLD or hex(0xFF6A4A), 0.4, 1, 0)
		end
		if d.t > DRAGON_DUR + DRAGON_SEGS * DRAGON_LAG then table.remove(drs, di) else di += 1 end
	end

	-- bolts
	local bl = self.bolts
	for i = 1, MAX_BOLTS do
		local b = bl[i]
		if b.on then
			b.t += dt
			if b.tgt and b.t >= b.delay then self:fireBolt(b) end
			if b.t >= b.delay + b.life then b.on = false end
		end
	end

	-- clones
	local cls = self.clones
	local ci = 1
	while ci <= #cls do
		cls[ci].t -= dt
		if cls[ci].t <= 0 then table.remove(cls, ci) else ci += 1 end
	end

	-- slice halves
	local pcs = self.pieces
	local pi_ = 1
	while pi_ <= #pcs do
		local pc = pcs[pi_]
		pc.t -= dt
		if pc.t <= 0 then
			pcs[pi_] = pcs[#pcs]
			pcs[#pcs] = nil
			table.insert(self.pieceFree, pc)
		else
			pc.vy += 220 * dt
			pc.x += pc.vx * dt
			pc.y += pc.vy * dt
			pc.rot += pc.vr * dt
			pi_ += 1
		end
	end

	-- stains
	local sts = self.stains
	for i = 1, MAX_STAINS do
		local st = sts[i]
		if st.on then
			st.t -= dt
			if st.t <= 0 then st.on = false end
		end
	end

	-- seeds flying to the HUD
	local sf = self.seedFly
	local fi = 1
	while fi <= #sf do
		local f = sf[fi]
		f.t += dt / 0.6
		if f.t >= 1 then
			self.seeds += 1
			self.ctx.sfx("seed")
			fx:number(SEED_HUD_X + 26, self:hudTop() + ROW2_Y + 5, "+1", GOLD)
			table.remove(sf, fi)
		else
			fi += 1
		end
	end

	-- stamina
	if p.landed then
		if self.grace > 0 then
			self.grace -= dt
		elseif tm.armor <= 0 and self.state == "play" then
			local rate = self:drainRate()
			self.stamina -= rate * dt
			self.windCap = min(self.windCap + rate * REFUND_SHARE * dt, rate * REFUND_BANK)
		end
	end
	if self.stamina <= 0 and self.state == "play" then
		self.stamina = 0
		self:outOfStamina()
	end
	-- low stamina warning: once when it drops under 20%, re-armed above 30%
	if self.state == "play" and p.landed then
		local q = self.stamina / max(1, s.maxStamina)
		if q < 0.2 and self.stamina > 0 and not self.lowWarned then
			self.lowWarned = true
			self.ctx.sfx("low")
		elseif q >= 0.3 then
			self.lowWarned = false
		end
	end

	-- merged damage numbers
	self.mT -= dt
	if self.mT <= 0 then
		self.mT = 0.2
		if self.mN > 0 then
			fx:number(self.mX / self.mN, self.mY / self.mN, fmt(self.mAcc), hex(0xFFD8A8), { scale = 2 })
			self.mAcc, self.mX, self.mY, self.mN = 0, 0, 0, 0
		end
	end

	self:flushSfx(dt)

	fx:update(dt)

	-- compact dead entities into the pool, then keep the list y-sorted (insertion sort: nearly sorted already)
	local j = 0
	local pool = self.pool
	for i = 1, #ents do
		local e = ents[i]
		if e.dead then
			if e.kind == "boss" and self.boss == e then self.boss = nil end
			table.insert(pool, e)
		else
			j += 1
			ents[j] = e
			e.depth = e.y + e.sprite.h * e.scale / 2
		end
	end
	for i = #ents, j + 1, -1 do ents[i] = nil end
	for i = 2, j do
		local e = ents[i]
		local dkey = e.depth
		local k = i - 1
		while k >= 1 and ents[k].depth > dkey do
			ents[k + 1] = ents[k]
			k -= 1
		end
		ents[k + 1] = e
	end
end

------------------------------------------------------------------ draw
function Hunt:drawEnt(c, e, t: number)
	local spr = e.sprite
	local sc = e.scale
	local hh = spr.h * sc / 2
	local base = e.y + hh
	local alpha = 1
	if e.kind == "item" then
		if e.life < 2.5 and floor(e.life * 8) % 2 == 0 then alpha = 0.5 end
		local bob = floor(abs(sin(t * 3 + e.phase)) * 3)
		if e.item == "powerstar" then
			local gr = 11 + floor(sin(t * 6) * 2)
			c:disc(e.x, e.y - bob, gr, GOLD, 0.22)
			c:ring(e.x, e.y - bob, gr, COIN, 0.6)
		end
		if e.item == "shuriken" or e.item == "powerstar" then
			BO.rot, BO.flip, BO.scale, BO.alpha, BO.flash = e.rot, false, 1, alpha, nil
			c:blit(spr, e.x, e.y - bob, BO)
		else
			sblit(c, spr, e.x, base - bob, 1, 1, nil, alpha, false)
		end
		return
	end
	local frozen = e.frozen > 0
	local bob = (frozen and e.kind ~= "boss") and 0 or floor(abs(sin(t * (e.kind == "boss" and 2 or 3.2) + e.phase)) * (e.kind == "boss" and 3 or 2))
	local sx, sy = sc, sc
	if e.age < 0.22 then
		local k = e.age / 0.22
		local s0 = 0.3 + 0.7 * k + sin(k * pi) * 0.3
		sx, sy = sx * s0, sy * s0
	end
	if e.sq > 0 then
		sx *= 1 + 0.35 * e.sq
		sy *= 1 - 0.3 * e.sq
	end
	local flash = e.flash > 0 and WHITE or nil
	if e.kind == "rotten" then
		-- danger read: a dark purple pool under it and a pulsing purple outline
		c:disc(e.x, base - 2, e.r + 2, hex(0x3A1E4A), 0.6)
		if not flash and floor(t * 4 + e.phase) % 2 == 0 then c:outline(spr, floor(e.x - spr.w / 2), floor(base - bob - spr.h), hex(0xB04ADA)) end
	end
	if frozen and e.kind ~= "boss" then
		-- frozen: ice tint (blinks back to normal in the last half second)
		if e.frozen > 0.5 or floor(e.frozen * 12) % 2 == 0 then spr = iceOf(spr) end
		sblit(c, spr, e.x, base - bob, sx, sy, flash, alpha, false)
	else
		sblit(c, spr, e.x, base - bob, sx, sy, flash, alpha, false)
		-- slowed boss: dithered ice over it
		if frozen and not flash then sblit(c, iceOf(spr), e.x, base - bob, sx, sy, nil, 0.4, false) end
	end
	if e.hpShow and (e.kind == "fruit" or e.kind == "rotten") and e.maxHp > 1 and e.hp > 0 then
		local by = floor(e.y - hh - 6)
		local bw = e.giant and 22 or 12
		c:bar(floor(e.x) - floor(bw / 2), by, bw, 4, e.hp / e.maxHp, hex(0x7CE04A))
	end
end

function Hunt:drawPlayer(c)
	local p = self.p
	local name
	if p.slashT > 0 then
		name = p.slashT > 0.11 and "samurai_slash1" or "samurai_slash2"
	elseif p.drop <= 0 and (p.vx * p.vx + p.vy * p.vy) > 225 then
		name = floor(p.anim / 0.12) % 2 == 0 and "samurai_run1" or "samurai_run2"
	else
		name = "samurai_idle"
	end
	local spr = self:samSprite(name)
	local sx, sy = 1, 1
	if p.sq > 0 then
		sx, sy = 1 + 0.3 * p.sq, 1 - 0.25 * p.sq
	end
	if p.drop > 0 then sx, sy = 0.85, 1.2 end
	local hurt = self.hurtT > 0 and floor(self.hurtT * 14) % 2 == 0 -- bitten: red blink
	sblit(c, spr, p.x, p.y + spr.h / 2, sx, sy, hurt and RED or nil, 1, p.flip)
end

function Hunt:drawWorld(c)
	local fx = self.fx
	local ox, oy = fx.sx, fx.sy
	c:setOffset(0, 0)
	c:setClip()
	c:copyFrom(self.field)
	if ox ~= 0 or oy ~= 0 then
		local src, dst = self.field, c.buf
		local len = (W - abs(ox)) * 4
		local sxo, dxo = max(0, -ox) * 4, max(0, ox) * 4
		for y = 0, H - 1 do
			local sy = y - oy
			if sy >= 0 and sy < H then bcopy(dst, y * W * 4 + dxo, src, sy * W * 4 + sxo, len) end
		end
	end
	c:setOffset(ox, oy)
	local t = self.t

	-- juice stains (dithered fade)
	local sts = self.stains
	for i = 1, MAX_STAINS do
		local st = sts[i]
		if st.on then
			local a = min(1, st.t / st.life * 1.6)
			c:disc(st.x, st.y, st.r, st.c, a)
			local d = st.d
			for k = 1, 4 do
				c:disc(st.x + d[k * 2 - 1], st.y + d[k * 2], k <= 2 and 1 or 0, st.c, a)
			end
		end
	end

	-- magnets (on the ground)
	for _, m in self.magnets do
		local spr = Art.get("magnet")
		local blink = m.t < 1.5 and floor(m.t * 8) % 2 == 0
		local r = 8 + floor((1 - m.pulse / 0.45) * 4)
		c:ring(m.x, m.y, r, MAGNET_C, 0.5)
		sblit(c, spr, m.x, m.y + spr.h / 2, 1, 1, blink and WHITE or nil, 1, false)
	end

	-- shadows
	local ents = self.ents
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead then
			local hw = e.sprite.w * e.scale / 2
			local k = e.age < 0.22 and (0.3 + e.age / 0.22 * 0.7) or 1
			shadow(c, e.x, e.y + e.sprite.h * e.scale / 2 - 1, hw * 0.8 * k)
		end
	end
	local p = self.p
	local ps = self:samSprite("samurai_idle")
	local shk = p.drop > 0 and (1 - max(0, p.drop) / 0.45) or 1
	shadow(c, p.x, (p.drop > 0 and p.ty or p.y) + ps.h / 2 - 1, 7 * max(0.3, shk))

	self:drawAura(c)

	-- entities + samurai, depth sorted
	local pDepth = p.y + ps.h / 2
	local drawnP = false
	for i = 1, #ents do
		local e = ents[i]
		if not e.dead then
			if not drawnP and e.depth > pDepth then
				self:drawPlayer(c)
				drawnP = true
			end
			self:drawEnt(c, e, t)
		end
	end
	if not drawnP then self:drawPlayer(c) end

	-- shadow twins
	if #self.clones > 0 then
		local sil = self.skinS == "default" and Art.silhouette("samurai_slash1") or silhouetteOf(self:samSprite("samurai_slash1"))
		for _, cl in self.clones do
			sblit(c, sil, cl.x, cl.y + sil.h / 2, 1, 1, nil, cl.t / 0.3, cl.flip)
		end
	end

	-- slice halves
	for _, pc in self.pieces do
		BO.rot, BO.flip, BO.scale, BO.alpha, BO.flash = pc.rot, false, pc.scale, min(1, pc.t / pc.life * 1.5), nil
		c:blit(pc.s, pc.x, pc.y, BO)
	end

	-- dragons
	local dsz = 1 + self.s.dragonSize
	for _, d in self.dragons do
		local body = Art.get("dragon_body")
		for k = DRAGON_SEGS, 1, -1 do
			local tt = d.t - k * DRAGON_LAG
			if tt >= 0 and tt <= DRAGON_DUR then
				local x, y = self:dragonPos(d, tt)
				sblit(c, body, x, y + body.h * dsz / 2, dsz, dsz, nil, 1, d.dir < 0)
			end
		end
		if d.t <= DRAGON_DUR then
			local x, y = self:dragonPos(d, d.t)
			local x2, y2 = self:dragonPos(d, d.t + 0.02)
			local vx, vy = x2 - x, y2 - y
			BO.flip = d.dir < 0
			BO.rot = d.dir > 0 and atan2(vy, vx) or atan2(-vy, -vx)
			BO.scale, BO.alpha, BO.flash = dsz >= 1.5 and 2 or 1, 1, nil
			c:blit(Art.get("dragon_head"), x, y, BO)
		end
	end

	-- shurikens in flight
	local shs = Art.get("shuriken")
	for _, sh in self.shurikens do
		BO.rot, BO.flip, BO.scale, BO.flash = sh.rot, false, 1, nil
		BO.alpha = sh.fade > 0 and sh.fade / 0.3 or 1
		c:blit(shs, sh.x, sh.y, BO)
	end

	fx:draw(c)
	self:drawBolts(c)
	c:setOffset(0, 0)
end

-- jagged pixel bolts: glow pass then a white core; the zigzag re-rolls ~30 times a second (flicker)
function Hunt:drawBolts(c)
	local bl = self.bolts
	for i = 1, MAX_BOLTS do
		local b = bl[i]
		if b.on and b.t >= b.delay then
			local age = b.t - b.delay
			local k = age / b.life
			if k < 0.6 or floor(age * 40) % 2 == 0 then
				local x0, y0 = b.x0, b.y0
				local dx, dy = b.x1 - x0, b.y1 - y0
				local len = sqrt(dx * dx + dy * dy)
				if len >= 1 then
					local small = b.kind == 2
					local n = max(2, floor(len / (small and 6 or 9)))
					local nx, ny = -dy / len, dx / len
					local amp = small and 5 or 12
					local seed = b.seed + floor(age * 30)
					local glow = b.kind == 3 and BOLT_Y or BOLT_CY
					local fade = k > 0.5
					for pass = 0, 2 do
						-- outline (readable on bright grounds), glow, white core
						local col = pass == 0 and OUT or (pass == 1 and glow or WHITE)
						local th = pass == 2 and 1 or (small and 2 or 3)
						if fade then th = pass == 2 and 1 or (small and 1 or 2) end
						if pass == 0 then th += 2 end
						local px_, py_ = x0, y0
						for j = 1, n do
							local u = j / n
							local off = j < n and jit(seed, j) * amp or 0
							local x, y = x0 + dx * u + nx * off, y0 + dy * u + ny * off
							c:line(px_, py_, x, y, col, th)
							px_, py_ = x, y
						end
					end
					-- impact spark
					if k < 0.5 and not small then
						c:rect(floor(b.x1) - 2, floor(b.y1) - 2, 5, 5, glow)
						c:rect(floor(b.x1) - 1, floor(b.y1) - 1, 3, 3, WHITE)
					end
				end
			end
		end
	end
end

-- FROST AURA card: a dithered ring around the samurai shows the reach
function Hunt:drawAura(c)
	if self.s.frostAura <= 0 then return end
	local p = self.p
	if p.drop > 0 then return end
	local r = AURA_R + floor(sin(self.t * 3) * 1.5)
	c:ring(p.x, p.y + 2, r, ICE_C, 0.35)
	c:ring(p.x, p.y + 2, r - 1, ICE_WHITE, 0.15)
end

function Hunt:drawReticle(c)
	local cx, cy = floor(self.rx), floor(self.ry)
	local R = self:radius()
	local half = floor(R) - floor(max(0, self.pulse) / 0.15 * 4)
	local L = max(4, floor(half * 0.5))
	local col = (self.atkT <= 0 and (self.scheme ~= "move" or self.aimHas)) and WHITE or LGRAY
	for pass = 1, 2 do
		for k = 0, 3 do
			local sx = (k % 2 == 0) and -1 or 1
			local sy = k < 2 and -1 or 1
			local x, y = cx + sx * half, cy + sy * half
			local hx = sx > 0 and x - L + 1 or x
			local hy = sy > 0 and y - 1 or y
			local vx = sx > 0 and x - 1 or x
			local vy = sy > 0 and y - L + 1 or y
			if pass == 1 then
				c:rect(hx - 1, hy - 1, L + 2, 4, OUT)
				c:rect(vx - 1, vy - 1, 4, L + 2, OUT)
			else
				c:rect(hx, hy, L, 2, col)
				c:rect(vx, vy, 2, L, col)
			end
		end
	end
	-- center dot
	c:rect(cx - 1, cy - 1, 3, 3, OUT)
	c:px(cx, cy, col)
end

function Hunt:drawAimLine(c)
	local p = self.p
	if self.scheme == "move" or p.drop > 0 or (p.vx * p.vx + p.vy * p.vy) < 400 then return end
	local x0, y0 = p.x + self.fx.sx, p.y - 4 + self.fx.sy
	local dx, dy = self.mx - x0, self.my - y0
	local d = sqrt(dx * dx + dy * dy)
	if d < 20 then return end
	local n = floor(d / 3)
	local ph = floor(self.t * 24) % 2
	for i = 3, n - 3 do
		if (i + ph) % 2 == 0 then
			local u = i / n
			c:px(x0 + dx * u, y0 + dy * u, i % 4 == ph * 2 and WHITE or mix(WHITE, OUT, 0.25))
		end
	end
end

function Hunt:drawHud(c)
	local s = self.s
	c:setOffset(0, 0)
	local top = self:hudTop()
	-- stamina (label fits inside the bar)
	local sy = top + STAM_Y
	c:bar(STAM_X, sy, STAM_W, STAM_H, self.stamina / s.maxStamina, RED)
	local stxt = string.format("%.1f/%s", max(0, self.stamina), Font.num(s.maxStamina))
	c:text(stxt, STAM_X + floor(STAM_W / 2), sy + 3, WHITE, T_C)
	-- seeds + timed cards
	local ry = top + ROW2_Y
	-- the seed counter appears once seeds can drop or the player has any (it was "x0" noise for new players)
	local tx = SEED_HUD_X - 3
	if self.seeds > 0 or (s.goldenSeedChance or 0) > 0 or (self.ctx.data.seeds or 0) > 0 then
		c:blit(Art.get("seed"), SEED_HUD_X - 3, ry + 1)
		tx = SEED_HUD_X + 6 + c:text("x" .. self.seeds, SEED_HUD_X + 6, ry + 1, WHITE, T_L) + 8
	end
	local tm = self.timers
	for _, key in TIMED_KEYS do
		local v = tm[key]
		if v > 0 then
			local icon = TIMED_ICON[key]
			if v > 1.5 or floor(v * 8) % 2 == 0 then
				c:blit(Art.icon(icon), tx, ry)
			end
			tx += 14 + c:text(tostring(math.ceil(v)), tx + 14, ry + 3, WHITE, T_LS) + 7
		end
	end
	-- xp
	if s.powerStar > 0 then
		local bx = W - 6 - 110
		c:bar(bx, 4, 110, 12, self.xp / self.xpNeed, GOLD)
		local star = Art.get("star_icon")
		local pop = self.starOut and floor(self.t * 6) % 2 == 0
		local sx, sty = bx - star.w - 2, 4 + floor((12 - star.h) / 2)
		if pop then c:outline(star, sx, sty, WHITE) end
		c:blit(star, sx, sty)
	end
	self:drawAutoAndBoosts(c)
	-- boss bar
	local boss = self.boss
	if boss and not boss.dead then
		c:text(self.bossName, W / 2, 2, WHITE, T_C)
		c:bar(W / 2 - 90, 14, 180, 12, boss.hp / boss.maxHp, BOSSRED)
		c:text(Font.num(max(0, boss.hp)), W / 2, 16, WHITE, T_CS)
	end
	-- hunt clock (top center while no boss) and combo (bottom left, above the map name)
	if not (boss and not boss.dead) and self.p.landed then
		local ht = floor(self.ht)
		c:text(string.format("%d:%02d", ht // 60, ht % 60), W / 2, 4, WHITE, T_C)
	end
	if self.combo >= 2 then
		-- under the clock (under the boss bar while a boss is up); gold once it refunds the full amount
		local col = self.combo >= COMBO_FULL and COIN or WHITE
		local cy = ((boss and not boss.dead) and 30 or 16) - (self.comboPop > 0 and 1 or 0)
		c:text("x" .. self.combo .. " COMBO", W / 2, cy, col, T_C)
		c:bar(W / 2 - 25, cy + 11, 50, 3, self.comboT / COMBO_WINDOW, col)
	end
	-- quota (bottom center)
	local qy = H - 12
	if self.boss or self.bossSpawned then
		if floor(self.rt * 4) % 2 == 0 then c:text("BIG FRUIT!", W / 2, qy, RED, T_C) end
	else
		local q = self.progress / self.quota
		local gx = W / 2 - 57
		-- repeat bosses: the round of the next big fruit, left of the dots ("x2" = the 2nd one this hunt)
		if self.round > 0 then c:text("x" .. (self.round + 1), gx - 4, qy, COIN, T_R) end
		for k = 1, 3 do
			local dxp = gx + (k - 1) * 10 + 4
			c:disc(dxp, qy + 5, 4, OUT)
			c:disc(dxp, qy + 5, 3, q >= k / 3 - 0.0001 and GOLD or hex(0x6A4A50))
		end
		c:bar(gx + 34, qy + 1, 80, 9, q, GOLD)
	end
	-- map name, return hint
	local nw = c:text(string.upper(self.mapDef.name), 6, H - 12, WHITE, T_L)
	if self.rbLabel then c:text(self.rbLabel, 6 + nw + 6, H - 10, GOLD, T_LS) end
	local hx, hy, hw, hh = self:hintRect()
	if self.touch then
		c:button(HINT_TOUCH, hx, hy, hw, hh, BTN, false, false)
	else
		local hov = self.device ~= "pad" and inRect(self.mx, self.my, hx, hy, hw, hh)
		c:text(self:hintText(), W - 6, H - 12, hov and COIN or WHITE, T_R)
	end
	if self:canSummon() then self:drawSummon(c) end
	-- seeds in flight (screen space)
	local seed = Art.get("seed")
	local ty = ry + 5
	for _, f in self.seedFly do
		local ft = max(0, f.t)
		local u = ft * ft * (3 - 2 * ft)
		local x = f.x0 + (SEED_HUD_X - f.x0) * u
		local y = f.y0 + (ty - f.y0) * u - sin(ft * pi) * 30
		sblit(c, seed, x, y + seed.h / 2, 1, 1, nil, 1, false)
	end
end

------------------------------------------------------------------ Robux UI pieces
local function priceWidth(key: string): number
	return 9 + 2 + Canvas.textWidth(tostring(robuxPrice(key)))
end
-- robux icon + price; y = top of a big-font text line
local function drawPrice(c, x: number, y: number, key: string, col: number?)
	local w = drawRobux(c, x, y)
	c:text(tostring(robuxPrice(key)), x + w + 2, y, col or WHITE, T_L)
end
-- centered "label  [price | right]" inside a button rect (right = nil -> robux price, "" -> nothing)
local function btnContent(c, x: number, y: number, w: number, h: number, label: string, right: string?, key: string, lcol: number?)
	local lw = Canvas.textWidth(label)
	local rw = right == nil and priceWidth(key) or (right == "" and 0 or Canvas.textWidth(right))
	local total = lw + (rw > 0 and 5 + rw or 0)
	local tx = x + floor((w - total) / 2)
	local ty = y + floor((h - Font.HEIGHT - 2) / 2)
	c:text(label, tx, ty, lcol or WHITE, T_L)
	if right == nil then
		drawPrice(c, tx + lw + 5, ty, key, COIN)
	elseif rw > 0 then
		c:text(right, tx + lw + 5, ty, COIN, T_L)
	end
end

local T_TIMER = { outline = OUT, small = true }
function Hunt:drawAutoAndBoosts(c)
	local ax, ay, aw, ah = self:autoRect()
	local label = self:autoLabel()
	if not self:autoShown() then
		-- tutorial hunt: no button
	elseif self.s.autoHunt then
		local on = self.ctx.data.autoHunt == true
		c:button("", ax, ay, aw, ah, on and AUTO_C or GREY, self.autoHover, false)
		local ty = ay + floor((ah - Font.HEIGHT - 2) / 2)
		c:text(label, ax + 7, ty, WHITE, T_L)
		-- on/off switch
		local sx, sy = ax + aw - 7 - 15, ay + 5
		c:rect(sx, sy, 15, 9, OUT)
		c:rect(sx + 1, sy + 1, 13, 7, on and hex(0x2E7A2C) or hex(0x4A3E4C))
		c:rect(on and sx + 8 or sx + 1, sy + 1, 6, 7, on and WHITE or LGRAY)
	elseif self.autoBuying or self.soonT.autohunt then
		c:button(self.autoBuying and "WAIT..." or "SOON", ax, ay, aw, ah, GREY, false, false)
	else
		c:button("", ax, ay, aw, ah, hex(0x6A4A50), self.autoHover, false)
		local ty = ay + floor((ah - Font.HEIGHT - 2) / 2)
		local lock = Art.get("lock")
		c:blit(lock, ax + 6, ay + floor((ah - 2 - lock.h) / 2))
		local x = ax + 6 + 9 + 3
		x += c:text(label, x, ty, WHITE, T_L) + 5
		drawPrice(c, x, ty, "autohunt", COIN)
	end
	-- active 15-minute boosts: icon + mm:ss, right to left from the AUTO button
	local bl = self.ctx.boostLeft
	if not bl then return end
	local x = ax - 6
	for _, k in BOOST_KEYS do
		local left = bl(k)
		if left > 0 then
			local str = string.format("%d:%02d", floor(left / 60), floor(left % 60))
			local tw = Canvas.textWidth(str, 1, true)
			x -= tw
			c:text(str, x, 24, left < 60 and RED or WHITE, T_TIMER)
			-- store icon at its own size (16x16, no blurry downscale); 12x12 HUD icon until it is drawn
			local item = Premium.Products[k]
			local icon = artOr(item and item.icon, nil)
			if not icon or icon.w > 18 or icon.h > 18 then icon = Art.icon(BOOST_FALLBACK[k]) end
			x -= icon.w + 2
			c:blit(icon, x, 28 - floor(icon.h / 2))
			x -= 7
		end
	end
end

function Hunt:drawSummon(c)
	local x, y, w, h = self:summonRect()
	local label, right = self:summonLabel()
	local busy = right == ""
	c:button("", x, y, w, h, busy and GREY or BOSSRED, self.summonHover and not busy, false)
	btnContent(c, x, y, w, h, label, right, "summon")
end

-- pre-run token strip: buttons + the time left
function Hunt:drawStrip(c)
	local st = self.strip
	if not st then return end
	local list = self:stripButtons()
	if #list == 0 then return end
	if st.t < 0.5 and floor(st.t * 16) % 2 == 0 then return end
	for i, b in list do
		c:button(b.label, b.x, b.y, b.w, b.h, b.used and GREY or (b.key == "armor" and BTN2 or BTN), st.hover == i and not b.used, b.used)
	end
	local x0 = list[1].x
	local last = list[#list]
	c:bar(x0, STRIP_Y + STRIP_H + 4, last.x + last.w - x0, 5, st.t / STRIP_TIME, COIN)
end

-- BOOST PACK: the three cards it gave, as icon tiles
function Hunt:drawPack(c)
	local ps = self.packShow
	if not ps then return end
	if ps.t > 2.0 and floor(ps.t * 16) % 2 == 0 then return end
	local tile, gap = 30, 6
	local x0 = floor((W - (tile * 3 + gap * 2)) / 2)
	local y = 174
	c:text("BOOST PACK!", W / 2, y - 15, COIN, T_C)
	for i, card in ps.cards do
		if ps.t >= (i - 1) * 0.15 then
			local x = x0 + (i - 1) * (tile + gap)
			c:panel(x, y, tile, tile, CARD_DARK, COIN)
			c:blit(Art.icon(card.icon), x + 3, y + 3, ICON2)
		end
	end
end

function Hunt:drawOffer(c)
	local o = self.offer
	local x, y = OFFER_X, OFFER_Y
	c:panel(x, y, OFFER_W, OFFER_H, PANEL)
	c:text("OUT OF STAMINA", W / 2, y + 10, RED, T_C2)
	local hook = self:offerHook()
	if hook then
		c:text(hook, W / 2, y + 36, floor(self.rt * 4) % 2 == 0 and COIN or WHITE, T_C)
	else
		c:text("KEEP HUNTING?", W / 2, y + 36, WHITE, T_C)
	end
	local bx, by, bw, bh, nx, ny, nw, nh = self:offerRects()
	local waiting = self:waiting("continue")
	local soon = self.soonT.continue ~= nil
	if waiting or soon then
		c:button("", bx, by, bw, bh, GREY, false, false)
		c:text(waiting and "WAITING..." or "SOON", bx + floor(bw / 2), by + 8, WHITE, T_C2)
	else
		c:button("", bx, by, bw, bh, OFFER_BTN, o.hover == 1, false)
		local label = "+" .. CONTINUE_STAMINA .. " STAMINA"
		local lw = Canvas.textWidth(label, 2)
		local n = self:tokens("continue")
		local right = n > 0 and ("USE (" .. n .. ")") or nil
		local pw = (right and Canvas.textWidth(right) or priceWidth("continue")) + 12
		local tx = bx + floor((bw - lw - 8 - pw) / 2)
		c:text(label, tx, by + 8, WHITE, T_C2_L)
		local px = tx + lw + 8
		c:panel(px, by + 7, pw, 19, hex(0x2E7A2C))
		if right then c:text(right, px + 6, by + 11, COIN, T_L) else drawPrice(c, px + 6, by + 11, "continue", COIN) end
	end
	c:bar(bx, by + bh + 6, bw, 8, o.t / OFFER_TIME, COIN)
	c:button("NO THANKS", nx, ny, nw, nh, GREY, o.hover == 2, false)
	c:text("TRY " .. (self.continues + 1) .. " OF " .. MAX_CONTINUES, W / 2, ny + nh + 6, LGRAY, T_CS)
end

-- AUTO is on and the player tried to steer
function Hunt:drawAutoWarn(c)
	if self.autoWarn <= 0 or not self.auto then return end
	c:text("AUTO HUNT IS ON", W / 2, 186, AUTO_C, T_C)
	local how = self.device == "pad" and "PRESS [Y] TO STEER YOURSELF" or (self.touch and "TAP AUTO TO STEER YOURSELF" or "PRESS AUTO TO STEER YOURSELF")
	c:text(how, W / 2, 200, WHITE, T_C)
end

function Hunt:drawBanner(c)
	local b = self.banners[1]
	if not b then return end
	local y = 92
	if b.t < 0.1 then
		c:text(b.s, W / 2, y - 4, b.c, T_C3)
	elseif b.t < b.life - 0.3 or floor(b.t * 20) % 2 == 0 then
		c:text(b.s, W / 2, y, b.c, T_C2)
	end
end

function Hunt:drawCursor(c)
	if self.touch then return end
	c:blit(Art.get("cursor"), floor(self.mx), floor(self.my))
end

-- solid pixel annulus r0 < d <= r1 (rings of consecutive radii leave holes, this doesn't)
local function annulus(c, cx: number, cy: number, r0: number, r1: number, col: number, alpha: number)
	local a0, a1 = r0 * r0 + r0, r1 * r1 + r1
	for dy = -r1, r1 do
		local y = cy + dy
		for dx = -r1, r1 do
			local d2 = dx * dx + dy * dy
			if d2 > a0 and d2 <= a1 and (alpha >= 1 or visible(cx + dx, y, alpha)) then c:px(cx + dx, y, col) end
		end
	end
end

-- small outward arrow at (x, y) pointing along (dx, dy) (one of the 4 axes)
local function joyTick(c, x: number, y: number, dx: number, dy: number)
	for pass = 1, 2 do
		local col = pass == 1 and OUT or WHITE
		local g = pass == 1 and 1 or 0
		for k = 0, 2 do
			local hw = 2 - k + g
			local ox, oy = x + dx * k, y + dy * k
			if dx ~= 0 then c:rect(ox - g, oy - hw, 1 + g * 2, hw * 2 + 1, col) else c:rect(ox - hw, oy - g, hw * 2 + 1, 1 + g * 2, col) end
		end
	end
end

-- touch "move": floating joystick (dithered base, outlined ring, knob); a faint ghost at the start of a run
function Hunt:drawJoystick(c)
	local j = self.joy
	local bx, by, kx, ky, a
	if j then
		bx, by, kx, ky, a = floor(j.bx), floor(j.by), floor(j.kx), floor(j.ky), 1
	elseif self.rt < HINT_TIME and self.state == "play" then
		bx, by, kx, ky, a = 44, H - 70, 0, 0, 0.6
		if self.rt > HINT_TIME - 0.5 and floor(self.rt * 16) % 2 == 0 then return end
	else
		return
	end
	local R = JOY_R + 2
	c:disc(bx, by, R, OUT, 0.3 * a)
	annulus(c, bx, by, R, R + 3, OUT, a)
	annulus(c, bx, by, R + 1, R + 2, WHITE, a)
	if a >= 1 then
		joyTick(c, bx + R - 6, by, 1, 0)
		joyTick(c, bx - R + 6, by, -1, 0)
		joyTick(c, bx, by + R - 6, 0, 1)
		joyTick(c, bx, by - R + 6, 0, -1)
	end
	local nx, ny = bx + kx, by + ky
	c:disc(nx, ny + 2, JOY_KNOB + 1, OUT, a)
	c:disc(nx, ny, JOY_KNOB + 1, OUT, a)
	c:disc(nx, ny, JOY_KNOB, LGRAY, a)
	c:disc(nx - 1, ny - 1, JOY_KNOB - 2, WHITE, a)
	c:rect(nx - 4, ny - 4, 2, 2, COIN, a)
end

-- start of a "move" run: what moves the samurai on this device (fades out after ~3 s)
local T_H2 = { align = "center", outline = OUT, scale = 2 }
function Hunt:drawMoveHint(c)
	if self.scheme ~= "move" or self.state ~= "play" or self.rt > HINT_TIME or self.packShow then return end
	if self.rt > HINT_TIME - 0.6 and floor(self.rt * 14) % 2 == 0 then return end
	local str = MOVE_HINT[self.device] or MOVE_HINT.pc
	local y = 186
	c:text(str, W / 2, y, WHITE, T_H2)
	c:text("THE SAMURAI SLASHES BY ITSELF", W / 2, y + 24, COIN, T_C)
end

-- first-session tutorial (Tutorial.luau): how to move, what stamina is, what the quota bar does; the first boss
function Hunt:drawTutorial(c)
	if self.auto then return end
	local t = self.rt
	local boss = self.boss
	if self.firstBoss and boss and not boss.dead then
		Tutorial.label(c, "SLICE THE BIG FRUIT", W / 2, 30, t, "IT OPENS A NEW MAP")
		return
	end
	if not self.tut then return end
	local tt = self.tutT
	if tt < 5 then
		if self.scheme ~= "move" then -- "move" shows its own hint (drawMoveHint)
			local str = self.touch and "DRAG YOUR FINGER: THE SAMURAI FOLLOWS" or "MOVE THE MOUSE: THE SAMURAI FOLLOWS"
			Tutorial.label(c, str, W / 2, 176, t, "IT SLASHES FRUITS BY ITSELF")
		end
	elseif tt < 10 then
		local ax, ay = STAM_X + floor(STAM_W / 2), self:hudTop() + STAM_Y + STAM_H + 3
		Tutorial.arrow(c, ax, ay, "up", t)
		Tutorial.label(c, "STAMINA: AT 0 THE HUNT ENDS", ax, ay + Tutorial.ARROW_LEN, t)
	elseif tt < 15 and not self.bossSpawned and not self.bossDone then
		local ax, ay = floor(W / 2), H - 15
		Tutorial.arrow(c, ax, ay, "down", t)
		Tutorial.label(c, "FILL THE BAR TO CALL A BIG FRUIT", ax, ay - Tutorial.ARROW_LEN - 18, t, "IT KEEPS FILLING NEXT HUNT")
	end
end

local ICON_O = { scale = 2 }
function Hunt:drawDraft(c)
	local d = self.draft
	c:text("CHOOSE ONE", W / 2, CARD_Y - 28, COIN, T_C2)
	if self.tut then c:text("A BONUS FOR THIS HUNT", W / 2, CARD_Y - 11, WHITE, T_CS) end
	local mid = floor(CARD_W / 2)
	for i = 1, 3 do
		local card = d.cards[i]
		local x, y = self:cardRect(i)
		local hov = self.hover == i
		if hov then
			y -= 3
			c:rect(x - 1, y - 1, CARD_W + 2, CARD_H + 2, WHITE)
		end
		c:panel(x, y, CARD_W, CARD_H, hov and mix(CARD, WHITE, 0.12) or CARD)
		-- icon tile
		local ix = x + mid - 17
		c:panel(ix, y + 8, 34, 34, CARD_DARK)
		c:blit(Art.icon(card.icon), ix + 5, y + 13, ICON_O)
		c:text(card.name, x + mid, y + 48, COIN, T_C)
		c:rect(x + 10, y + 62, CARD_W - 20, 1, mix(CARD, OUT, 0.4))
		local lines = d.wraps[i]
		for li, line in lines do
			c:text(line, x + mid, y + CARD_DESC_Y + (li - 1) * CARD_LINE, WHITE, T_C)
		end
		local tag = card.timed and (card.time .. " SEC") or (card.spawn and "ITEM" or "WHOLE RUN")
		local tw = Canvas.textWidth(tag) + 14
		c:panel(x + floor((CARD_W - tw) / 2), y + CARD_H - 25, tw, 18, CARD_DARK)
		c:text(tag, x + mid, y + CARD_H - 21, card.timed and hex(0x9AD8FF) or LGRAY, T_C)
	end
	local rl = self:rerollsLeft()
	local rx, ry, rw, rh = self:rerollRect()
	if rl > 0 then
		c:button("REROLL (" .. rl .. ")", rx, ry, rw, rh, BTN2, self.hoverReroll, false)
	elseif self:waiting("reroll") or self.soonT.reroll then
		c:button(self.soonT.reroll and "SOON" or "WAITING...", rx, ry, rw, rh, GREY, false, false)
	else
		-- free rerolls used up: the paid one (token "reroll")
		local n = self:tokens("reroll")
		c:button("", rx, ry, rw, rh, BTN2, self.hoverReroll, false)
		btnContent(c, rx, ry, rw, rh, "REROLL", n > 0 and ("USE (" .. n .. ")") or nil, "reroll")
	end
	if self:autoOn() and not self.wait then
		local left = math.ceil(d.autoT or 4)
		c:text("AUTO PICK IN " .. left, W / 2, ry + rh + 6, AUTO_C, T_CS)
	end
end

function Hunt:drawResults(c)
	local RES_Y, RES_H = self:resultsBox()
	c:panel(RES_X, RES_Y, RES_W, RES_H, PANEL)
	c:text("FRUITS COLLECTED!", W / 2, RES_Y + 10, COIN, T_C2)
	local list = self.results
	local cols, cw, ch = RES_COLS, RES_CW, RES_CH
	local gx = W / 2 - floor(cols * cw / 2)
	local gy = RES_Y + RES_GRID_Y
	if #list == 0 then
		c:text("NO FRUIT THIS TIME", W / 2, gy + 8, LGRAY, T_C)
	end
	for i, item in list do
		local col = (i - 1) % cols
		local row = floor((i - 1) / cols)
		local cx = gx + col * cw
		local cy = gy + row * ch
		c:panel(cx + 2, cy, cw - 4, ch - 4, mix(PANEL, OUT, 0.35))
		local spr = Art.get(item.def.sprite)
		sblit(c, spr, cx + 15, cy + 11 + floor(spr.h / 2), 1, 1, nil, 1, false)
		c:text("x" .. Font.num(item.n), cx + 27, cy + 6, WHITE, T_L)
	end
	local rows = max(1, math.ceil(#list / cols))
	local y = gy + rows * ch + 4
	c:rect(RES_X + 16, y, RES_W - 32, 1, mix(PANEL, OUT, 0.5))
	y += 8
	if self.seeds > 0 then -- hidden at 0 (seeds can't drop before the Golden Seeds node)
		local seed = Art.get("seed")
		local line = "x" .. self.seeds .. " SEEDS"
		local lw = Canvas.textWidth(line) + seed.w + 4
		c:blit(seed, W / 2 - floor(lw / 2), y)
		c:text(line, W / 2 - floor(lw / 2) + seed.w + 4, y, GOLD, T_L)
	else
		y -= 14
	end
	if self.bossReward then
		y += 14
		local str = "BOSS REWARD " .. Font.num(self.bossReward)
		local coin = Art.get("coin")
		local bw = Canvas.textWidth(str) + coin.w + 4
		c:text(str, W / 2 - floor(bw / 2), y, COIN, T_L)
		c:blit(coin, W / 2 - floor(bw / 2) + Canvas.textWidth(str) + 4, y + 1)
	end
	local nb = self.newBlade
	if nb then
		y += 16
		local icon = Art.icon("blade_" .. nb.id)
		local str = "NEW BLADE: " .. string.upper(nb.name) .. "!"
		local bw = Canvas.textWidth(str) + icon.w + 5
		local bx = W / 2 - floor(bw / 2)
		if floor(self.resultsT * 4) % 4 ~= 0 then c:outline(icon, bx, y - 1 + floor((11 - icon.h) / 2), GOLD) end
		c:blit(icon, bx, y - 1 + floor((11 - icon.h) / 2))
		c:text(str, bx + icon.w + 5, y, GOLD, T_L)
	end
	local x1, x2, by, bw, bh = self:resultButtons()
	if x1 then c:button("HUNT AGAIN", x1, by, bw, bh, BTN2, self.hover == 1, false) end
	c:button("TO THE STAND", x2, by, bw, bh, BTN, self.hover == 2, false)
end

function Hunt:draw(c)
	local st = self.state
	if st == "draft" or st == "results" or st == "offer" then
		if not self.snapOk then
			self:drawWorld(c)
			self:drawHud(c)
			c:shade(0, 0, W, H, OUT, st == "draft" and 0.5 or 0.6)
			bcopy(self.snap, 0, c.buf, 0, W * H * 4)
			self.snapOk = true
		else
			c:copyFrom(self.snap)
		end
		c:setOffset(0, 0)
		c:setClip()
		if st == "draft" then self:drawDraft(c) elseif st == "offer" then self:drawOffer(c) else self:drawResults(c) end
		self:drawCursor(c)
		return
	end
	self:drawWorld(c)
	self:drawAimLine(c)
	self:drawHud(c)
	self:drawBanner(c)
	if st == "play" then
		if self.p.landed or self.scheme ~= "move" then self:drawReticle(c) end
		self:drawPack(c)
		self:drawStrip(c)
		self:drawTutorial(c)
		if self.auto then
			self:drawAutoWarn(c)
			if self.mouseT > 0 then self:drawCursor(c) end
		elseif self.scheme == "move" then
			self:drawMoveHint(c)
			if self.device == "touch" then self:drawJoystick(c) end
			if self.device == "pc" and self.mouseT > 0 then self:drawCursor(c) end
		end
	end
end

return Hunt
