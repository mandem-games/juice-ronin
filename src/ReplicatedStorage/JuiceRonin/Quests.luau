--!native
-- QUESTS overlay (CONTRACT "Late game & content", Quests): one row per quest group (Config.Quests[].group) showing
-- the lowest unclaimed tier: name ("SLICE 1K FRUITS"), progress bar "350/1K", reward (coins + seeds) and a CLAIM
-- button once progress >= goal; a fully claimed group shows a DONE row. Claimable rows sort first. The list scrolls
-- (wheel, drag with mouse / finger / pad cursor + A, pad cursor at the list edges). Claim = data.quests[id] = true,
-- coins + seeds added on the spot (money and earned), ctx.save(), coin / seed burst.
--   Quests.new(ctx) -> :show(), .open, :update(dt, input) -> consumed, :draw(canvas)
--   Quests.claimable(ctx) -> number of claimable quests (cached per frame, for the "!" badge)
-- The host draws the mouse cursor after :draw (like with Daily).
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Font = require(script.Parent.Font)
local Overlay = require(script.Parent.Overlay)
local Rebirth = require(script.Parent.Rebirth)

local Quests = Overlay.extend()

local W, H = Canvas.W, Canvas.H
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, max, min, abs, sin, random, pi = math.floor, math.max, math.min, math.abs, math.sin, math.random, math.pi
local GOLD, DIM = Overlay.GOLD, Overlay.DIM
local PALE = hex(0xFFF2A0)
local SEEDC = hex(0xFFE08A)
local DONEC = hex(0x8AE65A)
local BARC = hex(0xF5A030)
local BAR_FULL = hex(0x5CC84A)

------------------------------------------------------------------ layout
-- clickable things sit at y >= 48 or right of x = 100 (phone: Roblox buttons cover (0,0)-(100,48))
local PW, PH = 420, 238
local PX, PY = floor((W - PW) / 2), 26
local LX0, LX1 = PX + 8, PX + PW - 16 -- list x range (scrollbar right of it)
local LW = LX1 - LX0 + 1
local LY0, LY1 = PY + 36, PY + PH - 8 -- list y range (screen)
local VIEW_H = LY1 - LY0
local BAR_X = PX + PW - 12
local ROW_H, ROW_GAP = 36, 4
local PITCH = ROW_H + ROW_GAP
local BTN_W, BTN_H = 74, 24
local NAME_X = 34 -- row-relative
local PBAR_W, PBAR_H = 170, 13
local REW_X = 216

------------------------------------------------------------------ groups (in Config order)
local GROUPS = {} -- { id, tiers = { q... } (tier order) }
do
	local byId = {}
	for _, q in Config.Quests do
		local g = byId[q.group]
		if not g then
			g = { id = q.group, tiers = {} }
			byId[q.group] = g
			table.insert(GROUPS, g)
		end
		table.insert(g.tiers, q)
	end
	for _, g in GROUPS do
		table.sort(g.tiers, function(a, b) return a.tier < b.tier end)
	end
end

local ICONS = {
	kills = "cherry", hits = "sword", bosses = "skull", crits = "sword2", giants = "melon", items = "shuriken",
	stars = "star", seedsq = "seed", runs = "clock", earn = "coin", maps = "arrow", tree = "tree",
}

local function claimedSet(data)
	return type(data.quests) == "table" and data.quests or nil
end

-- lowest unclaimed tier of a group (nil = all claimed)
local function current(data, g)
	local cl = claimedSet(data)
	for _, q in g.tiers do
		if not (cl and cl[q.id]) then return q end
	end
	return nil
end

local function questName(q): string
	local s = string.gsub(q.name, "{g}", Font.num(q.goal))
	if q.goal == 1 then
		-- "REBIRTH 1 TIME", "BEAT 1 BIG FRUIT"
		s = string.gsub(s, "TIMES$", "TIME")
		s = string.gsub(s, "FRUITS$", "FRUIT")
	end
	return s
end

------------------------------------------------------------------ badge count (cached per frame)
local cache = { time = -1, data = nil, n = 0 }

function Quests.claimable(ctx): number
	local data = ctx.data
	if cache.time == ctx.time and cache.data == data then return cache.n end
	local n = 0
	if data then
		for _, g in GROUPS do
			local q = current(data, g)
			if q and Config.questProgress(data, q) >= q.goal then n += 1 end
		end
	end
	cache.time, cache.data, cache.n = ctx.time, data, n
	return n
end

------------------------------------------------------------------ overlay
function Quests.new(ctx)
	local self = Overlay.new(Quests, ctx, PX, PY, PW, PH, "QUESTS")
	self.fx = Fx.new()
	self.flyers = {}
	self.rows = {}
	self.scroll = 0
	self.maxScroll = 0
	self.drag = nil
	self.popId, self.popT = nil, 0 -- group whose row just changed (claim flash)
	self.doneCount, self.total = 0, #Config.Quests
	return self
end

-- rows: claimable first, then in progress (closest to done first), then DONE; Config order breaks ties
function Quests:rebuild()
	local data = self.ctx.data
	local rows = self.rows
	table.clear(rows)
	local cl = claimedSet(data)
	local done = 0
	if cl then
		for _, q in Config.Quests do
			if cl[q.id] then done += 1 end
		end
	end
	self.doneCount = done
	for i, g in GROUPS do
		local q = current(data, g)
		local r = { group = g, order = i, q = q }
		if q then
			r.progress = Config.questProgress(data, q)
			r.ready = r.progress >= q.goal
			r.frac = math.clamp(r.progress / q.goal, 0, 1)
			r.coins, r.seeds = Config.questReward(data, q)
			r.rank = r.ready and 0 or 1
		else
			r.rank, r.frac = 2, 1
		end
		table.insert(rows, r)
	end
	table.sort(rows, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.rank == 1 and abs(a.frac - b.frac) > 1e-9 then return a.frac > b.frac end
		return a.order < b.order
	end)
	for i, r in rows do r.y = (i - 1) * PITCH end
	self.maxScroll = max(0, #rows * PITCH - ROW_GAP - VIEW_H)
	self.scroll = math.clamp(self.scroll, 0, self.maxScroll)
end

function Quests:onShow()
	self.scroll = 0
	self.drag = nil
	self.fx = Fx.new()
	table.clear(self.flyers)
	self.popT = 0
	self:rebuild()
end

local function btnRect(r): (number, number, number, number)
	return LW - BTN_W - 6, r.y + floor((ROW_H - BTN_H) / 2), BTN_W, BTN_H
end

function Quests:hitTest(x: number, y: number)
	if self.drag and self.drag.moved then return nil end
	if x < LX0 or x > LX1 or y < LY0 or y > LY1 then return nil end
	local cx, cy = x - LX0, y - LY0 + floor(self.scroll)
	for _, r in self.rows do
		if r.ready and Overlay.inside(cx, cy, 0, r.y, LW, ROW_H) then
			local bx, by, bw, bh = btnRect(r)
			-- the whole row is the target on touch (bigger), the button with mouse / pad cursor
			if self.ctx.input.touch or Overlay.inside(cx, cy, bx - 2, by - 2, bw + 4, bh + 4) then return "claim:" .. r.q.id end
			return nil
		end
	end
	return nil
end

function Quests:activate(id)
	local qid = string.match(id, "^claim:(.+)$")
	if qid then self:claim(qid) end
end

function Quests:claim(qid: string)
	local ctx = self.ctx
	local data = ctx.data
	local row
	for _, r in self.rows do
		if r.q and r.q.id == qid then row = r break end
	end
	if not row then return end
	local q = row.q
	if Config.questProgress(data, q) < q.goal then return end
	if type(data.quests) ~= "table" then data.quests = {} end
	if data.quests[q.id] then return end
	local coins, seeds = Config.questReward(data, q)
	data.quests[q.id] = true
	data.money = (data.money or 0) + coins
	data.earned = (data.earned or 0) + coins
	data.seeds = (data.seeds or 0) + seeds
	ctx.save(true)
	cache.time = -1
	-- burst at the button (screen coords, before the list re-sorts)
	local bx, by, bw, bh = btnRect(row)
	local cx = LX0 + bx + floor(bw / 2)
	local cy = math.clamp(LY0 + by - floor(self.scroll) + floor(bh / 2), LY0, LY1)
	self:celebrate(cx, cy, coins, seeds)
	self.popId, self.popT = row.group.id, 0.45
	self:rebuild()
end

function Quests:celebrate(cx: number, cy: number, coins: number, seeds: number)
	local ctx = self.ctx
	self.fx:burst(cx, cy, GOLD, 26, 110)
	self.fx:burst(cx, cy, WHITE, 8, 70)
	self.fx:ring(cx, cy, 4, 28, GOLD, 0.35)
	local coinS, seedS = Art.get("coin"), Art.get("seed")
	for _ = 1, 14 do
		local a = -pi / 2 + (random() - 0.5) * 2.4
		local v = 80 + random() * 90
		table.insert(self.flyers, { s = coinS, x = cx, y = cy, vx = math.cos(a) * v, vy = math.sin(a) * v, t = 0, life = 0.8 + random() * 0.5 })
	end
	for _ = 1, min(10, seeds * 2) do
		local a = -pi / 2 + (random() - 0.5) * 2
		local v = 70 + random() * 80
		table.insert(self.flyers, { s = seedS, x = cx, y = cy, vx = math.cos(a) * v, vy = math.sin(a) * v, t = 0, life = 0.9 + random() * 0.5 })
	end
	local ny = max(LY0 + 4, cy - 14)
	self.fx:number(cx, ny, "+" .. Font.num(coins), GOLD, { big = true, life = 1.3, vy = -22 })
	if seeds > 0 then
		self.fx:number(cx, ny + 14, "+" .. seeds .. (seeds == 1 and " SEED" or " SEEDS"), SEEDC, { big = true, life = 1.3, vy = -22 })
	end
	ctx.sfx("claim")
end

-- scroll list area for the gamepad focus (Shop:padNav)
function Quests:padList(): (number, number, number, number)
	return LX0, LY0, BAR_X, LY1
end

function Quests:tick(dt: number, input)
	self.fx:update(dt)
	if self.popT > 0 then self.popT = max(0, self.popT - dt) end
	local fl = self.flyers
	local i = 1
	while i <= #fl do
		local f = fl[i]
		f.t += dt
		f.vy += 300 * dt
		f.x += f.vx * dt
		f.y += f.vy * dt
		if f.t >= f.life then
			fl[i] = fl[#fl]
			fl[#fl] = nil
		else
			i += 1
		end
	end
	local inView = input.x >= LX0 and input.x <= BAR_X + 6 and input.y >= LY0 and input.y <= LY1
	if input.wheel ~= 0 and inView then self.scroll -= input.wheel * 24 end
	-- drag to scroll; a drag cancels the tap
	if input.pressed and inView and not self.fresh then
		self.drag = { y0 = input.y, s0 = self.scroll, moved = false }
	end
	local d = self.drag
	if d then
		if input.down then
			local dy = input.y - d.y0
			if not d.moved and abs(dy) > 4 then d.moved = true end
			if d.moved then
				self.scroll = d.s0 - dy
				self.pressedId = nil
			end
		else
			if d.moved then self.pressedId = nil end
			self.drag = nil
		end
	end
	-- gamepad: the cursor near the top / bottom edge of the list scrolls it
	if input.device == "pad" and not input.padNav and input.x >= LX0 and input.x <= BAR_X + 6 and not self.drag then
		if input.y >= LY0 - 6 and input.y < LY0 + 12 then self.scroll -= 160 * dt end
		if input.y > LY1 - 12 and input.y <= LY1 + 6 then self.scroll += 160 * dt end
	end
	self.scroll = math.clamp(self.scroll, 0, self.maxScroll)
end

------------------------------------------------------------------ drawing
function Quests:drawRow(c, r, sx: number, sy: number)
	local g, q = r.group, r.q
	local t = self.t
	local pulse = (sin(t * 6) + 1) / 2
	local body = Overlay.TILE
	if r.ready then body = mix(Overlay.SELECT, WHITE, 0.04 + pulse * 0.06)
	elseif not q then body = mix(Overlay.TILE, O, 0.3) end
	if self.popId == g.id and self.popT > 0 then body = mix(body, WHITE, self.popT) end
	c:panel(sx, sy, LW, ROW_H, body)
	if r.ready then
		c:frame(sx - 1, sy - 1, LW + 2, ROW_H + 2, mix(GOLD, WHITE, pulse * 0.5))
	end
	-- group icon tile
	local tx, ty = sx + 5, sy + 6
	c:rect(tx, ty, 24, 24, Overlay.INSET)
	c:frame(tx, ty, 24, 24, O)
	local ic
	if g.id == "rebirths" then
		ic = Rebirth.icon()
	else
		local iname = "icon_" .. (ICONS[g.id] or "star")
		if Art.has(iname) then ic = Art.get(iname) end
	end
	if ic then c:blit(ic, tx + floor((24 - ic.w) / 2), ty + floor((24 - ic.h) / 2)) end
	local nx = sx + NAME_X
	if not q then
		-- all tiers claimed
		local last = g.tiers[#g.tiers]
		c:text(questName(last), nx, sy + 5, DIM, { outline = O })
		c:bar(nx, sy + 19, PBAR_W, PBAR_H, 1, mix(BAR_FULL, O, 0.25))
		c:text("ALL " .. #g.tiers .. " DONE", nx + floor(PBAR_W / 2), sy + 21, DIM, { align = "center", small = true, outline = O })
		local bx, by, bw, bh = btnRect(r)
		local check = Art.get("check")
		local label = "DONE"
		local w = check.w + 3 + Canvas.textWidth(label)
		local lx = sx + bx + floor((bw - w) / 2)
		local ly = sy - r.y + by + floor((bh - 11) / 2)
		c:blit(check, lx, ly + floor((9 - check.h) / 2))
		c:text(label, lx + check.w + 3, ly, DONEC, { outline = O })
		return
	end
	local nw = c:text(questName(q), nx, sy + 5, r.ready and GOLD or WHITE, { outline = O })
	-- tier pips after the name (when they fit before the reward column): claimed / current / later
	local pips = #g.tiers
	local px0 = nx + nw + 6
	if px0 + pips * 5 > sx + REW_X - 6 then pips = 0 end
	for i = 1, pips do
		local col = (i < q.tier) and DONEC or (i == q.tier and WHITE or mix(DIM, O, 0.4))
		c:rect(px0 + (i - 1) * 5, sy + 8, 3, 3, col)
		c:frame(px0 + (i - 1) * 5 - 1, sy + 7, 5, 5, O)
	end
	-- progress
	c:bar(nx, sy + 19, PBAR_W, PBAR_H, r.frac, r.ready and BAR_FULL or BARC)
	local ptxt = Font.num(min(r.progress, q.goal)) .. "/" .. Font.num(q.goal)
	c:text(ptxt, nx + floor(PBAR_W / 2), sy + 21, WHITE, { align = "center", small = true, outline = O })
	-- reward
	local rx = sx + REW_X
	local coinS, seedS = Art.get("coin"), Art.get("seed")
	c:blit(coinS, rx, sy + 6 + floor((9 - coinS.h) / 2))
	c:text(Font.num(r.coins), rx + coinS.w + 3, sy + 5, PALE, { outline = O })
	c:blit(seedS, rx, sy + 20 + floor((9 - seedS.h) / 2))
	c:text(tostring(r.seeds), rx + seedS.w + 3, sy + 20, SEEDC, { outline = O })
	-- claim button / percent
	local bx, by, bw, bh = btnRect(r)
	local id = "claim:" .. q.id
	if r.ready then
		local held = self:held(id)
		c:button("CLAIM", sx + bx, sy - r.y + by, bw, bh, mix(Overlay.GREEN, WHITE, pulse * 0.15), self.hover == id, held)
	else
		local pct = floor(r.frac * 100)
		c:text(pct .. "%", sx + bx + floor(bw / 2), sy - r.y + by + floor((bh - 11) / 2), DIM, { align = "center", outline = O })
	end
end

function Quests:drawBody(c)
	-- quests done counter (right of the title)
	local check = Art.get("check")
	local cs = self.doneCount .. "/" .. self.total
	local rx = PX + PW - 38
	local cw = Canvas.textWidth(cs)
	c:text(cs, rx, PY + 13, WHITE, { outline = O, align = "right" })
	c:blit(check, rx - cw - check.w - 3, PY + 13 + floor((9 - check.h) / 2))
	-- list
	local oy = c.oy
	c:rect(LX0 - 3, LY0 - 3, LW + 6 + 10, VIEW_H + 6, Overlay.INSET)
	c:setClip(LX0 - 2, max(0, LY0 - 2 + oy), LX1 + 2, min(H - 1, LY1 + 2 + oy))
	local s = floor(self.scroll)
	for _, r in self.rows do
		local sy = LY0 + r.y - s
		if sy + ROW_H >= LY0 - 2 and sy <= LY1 + 2 then
			self:drawRow(c, r, LX0, sy)
		end
	end
	c:setClip()
	-- scrollbar
	if self.maxScroll > 0 then
		local thumbH = max(16, floor(VIEW_H * VIEW_H / (VIEW_H + self.maxScroll)))
		local ty = LY0 + floor((VIEW_H - thumbH) * self.scroll / self.maxScroll)
		c:rect(BAR_X, LY0, 4, VIEW_H, mix(Overlay.INSET, O, 0.5))
		c:rect(BAR_X, ty, 4, thumbH, DIM)
		c:rect(BAR_X, ty, 4, 1, WHITE)
		-- "more below" arrow
		if self.scroll < self.maxScroll - 1 and floor(self.t * 2) % 2 == 0 then
			local ax, ay = BAR_X + 2, LY1 + 3
			for i = 0, 2 do c:rect(ax - 2 + i, ay + i - 2, 5 - i * 2, 1, WHITE) end
		end
	end
	-- celebration on top
	for _, f in self.flyers do
		local k = f.t / f.life
		c:blit(f.s, floor(f.x), floor(f.y), { center = true, alpha = k > 0.7 and (1 - k) / 0.3 or nil })
	end
	self.fx:draw(c)
end

return Quests
