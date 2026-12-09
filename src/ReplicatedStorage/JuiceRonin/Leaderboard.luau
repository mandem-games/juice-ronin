--!native
-- Leaderboard overlay: top 10 by all coins ever earned (data.earned). Asks the server on every open
-- (the server caches 60 s); "LOADING..." until the answer arrives.
-- Leaderboard.new(ctx) -> :show(), .open, :update(dt, input) -> consumed, :draw(canvas)
local Canvas = require(script.Parent.Canvas)
local Art = require(script.Parent.Art)
local Font = require(script.Parent.Font)
local Overlay = require(script.Parent.Overlay)

local Leaderboard = Overlay.extend()

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, max = math.floor, math.max
local GOLD, DIM = Overlay.GOLD, Overlay.DIM
local PALE = hex(0xFFF2A0)

local PW, PH = 300, 214
local PX, PY = floor((W - PW) / 2), 28
local ROW_X, ROW_W, ROW_H = PX + 8, PW - 16, 14
local ROWS_Y = PY + 44
local YOU_Y = PY + PH - 22
local MEDAL = { hex(0xFFD23A), hex(0xC8D0DC), hex(0xD8884A) }
-- Robux badges (server sends vip / club / frame per entry): name colors and row frames come from Art
-- (art agent); built-in fallbacks until those land
local NAME_VIP_FB, NAME_CLUB_FB = hex(0xFFC832), hex(0xD890FF)
local CROWN = (function()
	local rows = { "y..y..y", "yy.y.yy", "yyyyyyy", "yryyyry", "ddddddd" }
	local w, h = #rows[1], #rows
	local px = buffer.create(w * h * 4)
	local pal = { y = hex(0xFFD23A), r = hex(0xE8483A), d = hex(0xD8901A) }
	for y = 1, h do
		for x = 1, w do
			local col = pal[string.sub(rows[y], x, x)]
			if col then buffer.writeu32(px, ((y - 1) * w + x - 1) * 4, col) end
		end
	end
	return { w = w, h = h, px = px }
end)()
local FRAME_FB = {
	gold = { outer = hex(0xFFD23A), inner = hex(0xB8862A) },
	fire = { outer = hex(0xFF7A2A), inner = hex(0xC8301E) },
	ice = { outer = hex(0xA8E8FF), inner = hex(0x4A90D8) },
}
local function frameColors(frame)
	if not frame or frame == "default" then return nil end
	if Art.frameColors then
		local ok, fc = pcall(Art.frameColors, frame)
		if ok and type(fc) == "table" and fc.outer then return fc end
	end
	return FRAME_FB[frame]
end
local function nameColor(e): number?
	if e.vip then return Art.NAME_VIP or NAME_VIP_FB end
	if e.club then return Art.NAME_CLUB or NAME_CLUB_FB end
	return nil
end
local function crownSprite()
	if Art.has("crown") then
		local s = Art.get("crown")
		if s.w >= 7 then return s end
	end
	return CROWN
end

function Leaderboard.new(ctx)
	local self = Overlay.new(Leaderboard, ctx, PX, PY, PW, PH, "LEADERBOARD")
	self.result = nil
	self.status = "idle" -- idle | loading | ok | failed
	self.token = 0
	return self
end

function Leaderboard:onShow()
	self.token += 1
	local token = self.token
	self.status = "loading"
	self.result = nil
	self.ctx.request("Leaderboard", nil, function(res)
		if token ~= self.token then return end -- an older request
		if type(res) == "table" then
			self.result, self.status = res, "ok"
		else
			self.status = "failed"
		end
	end)
end

-- cut a name to maxW pixels ("LONGNAME..")
local function fit(name: string, maxW: number): string
	if Canvas.textWidth(name) <= maxW then return name end
	local suffix = ".."
	local sw = Canvas.textWidth(suffix)
	local n = #name
	while n > 1 and Canvas.textWidth(string.sub(name, 1, n)) + sw > maxW do n -= 1 end
	return string.sub(name, 1, n) .. suffix
end

local function isMe(e, me): boolean
	if not me then return false end
	if e.userId and me.userId then return e.userId == me.userId end
	return e.name ~= nil and e.name == me.name
end

function Leaderboard:drawBody(c)
	local cx = PX + floor(PW / 2)
	c:text("ALL COINS EVER EARNED", cx, PY + 31, DIM, { align = "center", small = true, outline = O })
	if self.status ~= "ok" then
		local msg, col = "LOADING" .. string.rep(".", floor(self.t * 3) % 4), DIM
		if self.status == "failed" then msg, col = "TRY AGAIN LATER", hex(0xFF7A5A) end
		c:text(msg, cx, PY + floor(PH / 2) - 4, col, { align = "center", outline = O })
		return
	end
	local res = self.result
	local top, me = res.top or {}, res.me
	local coinS = Art.get("coin")
	local myRank = nil
	if #top == 0 then
		c:text("NO SCORES YET", cx, PY + floor(PH / 2) - 4, DIM, { align = "center", outline = O })
	end
	for i = 1, math.min(10, #top) do
		local e = top[i]
		local ry = ROWS_Y + (i - 1) * ROW_H
		local rank = e.rank or i
		local mine = isMe(e, me)
		local fc = frameColors(e.frame)
		if mine then
			myRank = rank
			c:rect(ROW_X, ry, ROW_W, ROW_H - 1, mix(Overlay.SELECT, GOLD, 0.25))
			if not fc then c:frame(ROW_X - 1, ry - 1, ROW_W + 2, ROW_H + 1, GOLD) end
		elseif fc then
			c:rect(ROW_X, ry, ROW_W, ROW_H - 1, mix(Overlay.BODY, fc.inner, 0.15))
		elseif i % 2 == 0 then
			c:shade(ROW_X, ry, ROW_W, ROW_H - 1, O, 0.25)
		end
		if fc then
			-- cosmetic row frame (leaderboard frame skin): outer line around, inner line inside, corner studs
			c:frame(ROW_X - 1, ry - 1, ROW_W + 2, ROW_H, fc.outer)
			c:rect(ROW_X, ry, ROW_W, 1, fc.inner)
			c:rect(ROW_X, ry, 1, ROW_H - 2, fc.inner)
			c:rect(ROW_X + ROW_W - 1, ry, 1, ROW_H - 2, fc.inner)
			c:px(ROW_X - 1, ry - 1, WHITE)
			c:px(ROW_X + ROW_W, ry - 1, WHITE)
		end
		-- rank: medals for 1-3
		local mx, my = ROW_X + 9, ry + 6
		if rank <= 3 then
			c:disc(mx, my, 6, O)
			c:disc(mx, my, 5, MEDAL[rank])
			c:px(mx - 2, my - 3, WHITE)
			c:px(mx - 3, my - 2, WHITE)
			c:text(tostring(rank), mx + 1, my - 3, O, { align = "center", small = true })
		else
			c:text(tostring(rank), mx + 1, ry + 2, DIM, { align = "center", outline = O })
		end
		-- value (right) then the name in what is left
		local v = Font.num(math.floor(tonumber(e.value) or 0))
		local vx = ROW_X + ROW_W - 4
		local vw = Canvas.textWidth(v)
		c:text(v, vx, ry + 2, mine and GOLD or PALE, { align = "right", outline = O })
		c:blit(coinS, vx - vw - coinS.w - 3, ry + 3)
		local nx = ROW_X + 22
		if e.vip then
			local cr = crownSprite()
			local cy = ry + floor((ROW_H - 1 - cr.h) / 2)
			c:outline(cr, nx + 1, cy, O)
			c:blit(cr, nx + 1, cy)
			nx += cr.w + 4
		end
		local maxW = vx - vw - coinS.w - 10 - nx
		local name = fit(string.upper(tostring(e.name or "?")), maxW)
		c:text(name, nx, ry + 2, nameColor(e) or (mine and GOLD or WHITE), { outline = O })
	end
	-- you
	local mine = max(tonumber(me and me.value) or 0, tonumber(self.ctx.data.earned) or 0)
	if myRank then
		c:text("YOU ARE #" .. myRank .. "!", cx, YOU_Y, GOLD, { align = "center", outline = O })
	else
		local label = "YOU: "
		local v = Font.num(floor(mine))
		local w = Canvas.textWidth(label) + coinS.w + 3 + Canvas.textWidth(v)
		local x = cx - floor(w / 2)
		local lw = c:text(label, x, YOU_Y, WHITE, { outline = O })
		c:blit(coinS, x + lw, YOU_Y + 1)
		c:text(v, x + lw + coinS.w + 3, YOU_Y, GOLD, { outline = O })
	end
end

return Leaderboard
