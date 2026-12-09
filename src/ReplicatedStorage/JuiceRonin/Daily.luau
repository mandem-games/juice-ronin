--!native
-- Daily reward overlay: 7-day strip, today's tile pulses, big CLAIM button, coin/seed burst after the claim and a
-- "COME BACK IN 5H 12M" countdown. The server owns the streak (CONTRACT "Daily reward & leaderboard").
-- Session-wide state (one request shared by every scene):
--   Daily.refresh(ctx)        ask the server for the state (no-op while a request is in flight)
--   Daily.poll(ctx)           call every frame from a host: re-asks when the countdown ran out
--   Daily.claimable(ctx)      -> bool (the "!" badge)
--   Daily.takeAutoOpen(ctx)   -> true once per session when the reward can be claimed (host then calls :show())
-- Instance: Daily.new(ctx) -> :show(), .open, :update(dt, input) -> consumed, :draw(canvas)
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Font = require(script.Parent.Font)
local Overlay = require(script.Parent.Overlay)

local Daily = Overlay.extend()

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, max, min, sin, random, pi = math.floor, math.max, math.min, math.sin, math.random, math.pi
local GOLD, DIM = Overlay.GOLD, Overlay.DIM
local PALE = hex(0xFFF2A0)
local SEEDC = hex(0xFFE08A)

-- layout: everything clickable or important sits at y >= 48 (phone: Roblox buttons cover (0,0)-(100,48))
local PW, PH = 348, 170
local PX, PY = floor((W - PW) / 2), 48
local TILE_W, TILE_H, TILE_GAP = 44, 62, 4
local TILES_X, TILES_Y = PX + 8, PY + 38
local INFO_Y = TILES_Y + TILE_H + 9
local BTN_W, BTN_H = 140, 28
local BTN_X, BTN_Y = PX + floor((PW - BTN_W) / 2), INFO_Y + 17
-- "GET VIP" link to the Robux STORE (ctx.openStore, set by the hosting scene), left of the big button
local VIP_W, VIP_H = 84, 22
local VIP_X, VIP_Y = PX + 10, BTN_Y + floor((BTN_H - VIP_H) / 2)
local VIPC, CLUBC = hex(0xFFC832), hex(0xD890FF)

------------------------------------------------------------------ session state
local shared = { state = nil, at = 0, pending = false, failed = false, autoShown = false, pollAt = -math.huge }

function Daily.refresh(ctx)
	if shared.pending then return end
	shared.pending = true
	shared.pollAt = ctx.time
	ctx.request("Daily", "state", function(res)
		shared.pending = false
		if type(res) == "table" then
			shared.state, shared.at, shared.failed = res, ctx.time, false
		else
			shared.failed = true
		end
	end)
end

local function remaining(ctx): number
	local st = shared.state
	if not st then return 0 end
	return max(0, (st.nextIn or 0) - (ctx.time - shared.at))
end

function Daily.poll(ctx)
	local st = shared.state
	if shared.pending or ctx.time - shared.pollAt < 10 then return end
	if (st == nil and shared.failed) or (st and not st.canClaim and remaining(ctx) <= 0) then
		Daily.refresh(ctx)
	end
end

function Daily.claimable(ctx): boolean
	local st = shared.state
	return st ~= nil and (st.canClaim or remaining(ctx) <= 0)
end

function Daily.takeAutoOpen(_ctx): boolean
	if shared.autoShown then return false end
	local st = shared.state
	if st and st.canClaim then
		shared.autoShown = true
		return true
	end
	return false
end

-- "5H 12M" / "12M 30S"
local function fmtTime(sec: number): string
	sec = max(0, floor(sec))
	local h, m, s = sec // 3600, (sec // 60) % 60, sec % 60
	if h > 0 then return string.format("%dH %dM", h, m) end
	return string.format("%dM %dS", m, s)
end

------------------------------------------------------------------ overlay
function Daily.new(ctx)
	local self = Overlay.new(Daily, ctx, PX, PY, PW, PH, "DAILY REWARD")
	self.fx = Fx.new()
	self.flyers = {} -- coin / seed sprites of the celebration
	self.claiming = false
	self.claimErr = false
	self.stamp = 0 -- check stamp pop on the claimed tile
	self.stampDay = 0
	return self
end

function Daily:onShow()
	self.claimErr = false
	if not shared.pending and (shared.state == nil or not shared.state.canClaim) then Daily.refresh(self.ctx) end
end

-- which days are done and which tile is "today"
function Daily:days(): (number, number, boolean)
	local st = shared.state
	if not st then return 0, 0, false end
	if st.canClaim then return (st.next or 1) - 1, st.next or 1, true end
	return st.streak or 0, st.streak or 0, false
end

function Daily:tileRect(day: number): (number, number)
	return TILES_X + (day - 1) * (TILE_W + TILE_GAP), TILES_Y
end

function Daily:button(): (string?, string?)
	local st = shared.state
	if self.claiming then return "wait", "..." end
	if not st then
		if shared.failed then return "retry", "RETRY" end
		return nil, nil
	end
	if st.canClaim then return "claim", "CLAIM" end
	return "ok", "OK"
end

-- VIP x2 / JUICE CLUB +5 seeds from the server state (Robux)
function Daily:bonus(): (number, number)
	local st = shared.state
	if not st then return 1, 0 end
	return tonumber(st.mult) or 1, tonumber(st.clubSeeds) or 0
end

function Daily:showVip(): boolean
	local ctx = self.ctx
	if not ctx.openStore then return false end
	if ctx.has and ctx.has("vip") then return false end
	local m = self:bonus()
	return m < 2
end

function Daily:hitTest(x: number, y: number)
	if self:showVip() and Overlay.inside(x, y, VIP_X, VIP_Y, VIP_W, VIP_H) then return "vip" end
	local id = self:button()
	if id and id ~= "wait" and Overlay.inside(x, y, BTN_X, BTN_Y, BTN_W, BTN_H) then return id end
	return nil
end

function Daily:activate(id)
	local ctx = self.ctx
	if id == "claim" then
		self:claim()
	elseif id == "retry" then
		ctx.sfx("click")
		Daily.refresh(ctx)
	elseif id == "ok" then
		self:close()
	elseif id == "vip" then
		self:close()
		if ctx.openStore then ctx.openStore("passes", "vip") end
	end
end

function Daily:claim()
	if self.claiming then return end
	local ctx = self.ctx
	self.claiming = true
	self.claimErr = false
	ctx.sfx("click")
	ctx.request("Daily", "claim", function(res)
		self.claiming = false
		if type(res) ~= "table" then
			self.claimErr = true
			return
		end
		local c = res.claimed
		if c then
			-- the server already paid its copy; mirror it locally (CONTRACT)
			local d = ctx.data
			d.money = (d.money or 0) + (c.coins or 0)
			d.seeds = (d.seeds or 0) + (c.seeds or 0)
			d.earned = (d.earned or 0) + (c.coins or 0)
			if res.daily then d.daily = res.daily end
			ctx.save(true)
			self:celebrate(c.day or 1, c.coins or 0, c.seeds or 0)
		end
		res.claimed = nil
		shared.state, shared.at, shared.failed = res, ctx.time, false
	end)
end

function Daily:celebrate(day: number, coins: number, seeds: number)
	local ctx = self.ctx
	local tx, ty = self:tileRect(day)
	local cx, cy = tx + TILE_W / 2, ty + TILE_H / 2
	self.stamp, self.stampDay = 0.35, day
	self.fx:burst(cx, cy, GOLD, 36, 120)
	self.fx:burst(cx, cy, WHITE, 10, 80)
	self.fx:ring(cx, cy, 4, 34, GOLD, 0.4)
	self.fx:ring(cx, cy, 2, 22, WHITE, 0.25)
	local coinS, seedS = Art.get("coin"), Art.get("seed")
	for _ = 1, 18 do
		local a = -pi / 2 + (random() - 0.5) * 2.4
		local v = 90 + random() * 90
		table.insert(self.flyers, { s = coinS, x = cx, y = cy, vx = math.cos(a) * v, vy = math.sin(a) * v, t = 0, life = 0.9 + random() * 0.6 })
	end
	for _ = 1, min(12, seeds * 3) do
		local a = -pi / 2 + (random() - 0.5) * 2
		local v = 80 + random() * 80
		table.insert(self.flyers, { s = seedS, x = cx, y = cy, vx = math.cos(a) * v, vy = math.sin(a) * v, t = 0, life = 1 + random() * 0.5 })
	end
	self.fx:number(cx, cy - 6, "+" .. Font.num(coins), GOLD, { big = true, scale = 2, life = 1.6, vy = -20 })
	if seeds > 0 then
		self.fx:number(cx, cy + 16, "+" .. seeds .. (seeds == 1 and " SEED" or " SEEDS"), SEEDC, { big = true, life = 1.6, vy = -20 })
	end
	ctx.sfx("claim")
end

function Daily:tick(dt: number, _input)
	self.fx:update(dt)
	if self.stamp > 0 then self.stamp = max(0, self.stamp - dt) end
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
	Daily.poll(self.ctx)
end

local function centeredIconText(canvas, sprite, str: string, cx: number, y: number, color: number)
	local tw = Canvas.textWidth(str)
	local w = sprite.w + 2 + tw
	local x = floor(cx - w / 2)
	canvas:blit(sprite, x, y + floor((9 - sprite.h) / 2))
	canvas:text(str, x + sprite.w + 2, y, color, { outline = O })
end

function Daily:drawBody(c)
	local ctx = self.ctx
	local data = ctx.data
	local t = self.t
	local done, today, canClaim = self:days()
	local coinS, seedS, check = Art.get("coin"), Art.get("seed"), Art.get("check")
	local pulse = (sin(t * 6) + 1) / 2

	for day = 1, 7 do
		local tx, ty = self:tileRect(day)
		local claimed = day <= done
		local isToday = canClaim and day == today
		local doneToday = (not canClaim) and day == today and day > 0
		if isToday and floor(t * 2) % 2 == 0 then ty -= 1 end
		local body = Overlay.TILE
		if day == 7 then body = hex(0x9A7A2E) end
		if isToday then body = mix(Overlay.SELECT, WHITE, 0.08 + pulse * 0.1) end
		if claimed and not isToday then body = mix(body, O, 0.35) end
		c:panel(tx, ty, TILE_W, TILE_H, body)
		local coins, seeds = Config.dailyReward(data, day)
		local mult, clubSeeds = self:bonus()
		coins, seeds = floor(coins * mult), floor(seeds * mult) + clubSeeds
		local textCol = claimed and DIM or WHITE
		if claimed and not isToday then textCol = mix(DIM, O, 0.1) end
		c:text("DAY " .. day, tx + TILE_W / 2, ty + 5, isToday and GOLD or textCol, { align = "center", outline = O })
		if claimed then
			-- done: a big check stamp instead of the amounts (pops in right after the claim)
			local sc = 3
			if day == self.stampDay and self.stamp > 0 then sc = 4 end
			c:blit(check, tx + TILE_W / 2, ty + 38, { center = true, scale = sc })
		else
			centeredIconText(c, coinS, Font.num(coins), tx + TILE_W / 2, ty + 23, PALE)
			centeredIconText(c, seedS, tostring(seeds), tx + TILE_W / 2, ty + 39, SEEDC)
		end
		-- today's tile names the Robux bonus ("x2 VIP" / "+5 CLUB", alternating when both)
		if isToday then
			local tags = {}
			if mult > 1 then table.insert(tags, { "x" .. (mult == floor(mult) and tostring(floor(mult)) or tostring(mult)) .. " VIP", VIPC }) end
			if clubSeeds > 0 then table.insert(tags, { "+" .. clubSeeds .. " CLUB", CLUBC }) end
			if #tags > 0 then
				local tg = tags[(floor(t / 1.2) % #tags) + 1]
				c:text(tg[1], tx + TILE_W / 2, ty + 51, tg[2], { align = "center", small = true, outline = O })
			end
		end
		if isToday then
			local fc = mix(GOLD, WHITE, pulse * 0.6)
			c:frame(tx - 2, ty - 2, TILE_W + 4, TILE_H + 4, fc)
			c:frame(tx - 3, ty - 3, TILE_W + 6, TILE_H + 6, O)
		elseif doneToday then
			c:frame(tx - 2, ty - 2, TILE_W + 4, TILE_H + 4, mix(GOLD, O, 0.3))
		end
	end

	-- info line
	local st = shared.state
	local cx = PX + floor(PW / 2)
	local info, col
	if self.claimErr then
		info, col = "TRY AGAIN", hex(0xFF7A5A)
	elseif not st then
		if shared.failed then
			info, col = "TRY AGAIN", hex(0xFF7A5A)
		else
			info, col = "LOADING" .. string.rep(".", floor(t * 3) % 4), DIM
		end
	elseif st.canClaim then
		info, col = "DAY " .. today .. " REWARD IS READY!", GOLD
	else
		local left = remaining(ctx)
		if left <= 0 then
			info, col = "LOADING" .. string.rep(".", floor(t * 3) % 4), DIM
		else
			info, col = "COME BACK IN " .. fmtTime(left), WHITE
		end
	end
	c:text(info, cx, INFO_Y, col, { align = "center", outline = O })

	-- button
	local id, label = self:button()
	if id then
		local body = Overlay.WOOD
		if id == "claim" then body = mix(Overlay.GREEN, WHITE, pulse * 0.15)
		elseif id == "retry" then body = hex(0xF58A3A)
		elseif id == "wait" then body = hex(0x5A4A40) end
		c:button(label :: string, BTN_X, BTN_Y, BTN_W, BTN_H, body, self.hover == id, self:held(id))
	end

	-- GET VIP link
	if self:showVip() then
		local hov, held = self.hover == "vip", self:held("vip")
		c:button("", VIP_X, VIP_Y, VIP_W, VIP_H, hex(0xB8862A), hov, held)
		local cr = Art.has("crown") and Art.get("crown") or nil
		local label = "GET VIP"
		local w = Canvas.textWidth(label) + (cr and cr.w + 3 or 0)
		local lx = VIP_X + floor((VIP_W - w) / 2)
		local ly = VIP_Y + (held and 1 or 0) + floor((VIP_H - 11) / 2)
		if cr then
			c:blit(cr, lx, ly + floor((9 - cr.h) / 2))
			lx += cr.w + 3
		end
		c:text(label, lx, ly, VIPC, { outline = O })
	end

	-- celebration on top
	for _, f in self.flyers do
		local k = f.t / f.life
		c:blit(f.s, floor(f.x), floor(f.y), { center = true, alpha = k > 0.7 and (1 - k) / 0.3 or nil })
	end
	self.fx:draw(c)
end

return Daily
