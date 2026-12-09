--!native
-- Gamepad focus ("selection") instead of a cursor (user request 2026-12-08: "на геймпаде в магазине не появлялся
-- курсор и все выбиралось селектом"). The host lists the pressable rects every frame (add / addRect) or scans a
-- hitTest (scan). The D-pad or the left stick moves the focus to the nearest target in that direction; the focused
-- target's point is written to input.x / input.y, so the scene's own hover and press code (ButtonA = press, see
-- Game.client) runs unchanged. draw() puts blinking corner brackets around the focus.
--   nav:surface(key, defX, defY)   first, every frame: each surface (main, tree, an overlay) remembers its focus
--   nav:begin(); nav:add(...)       targets (group: "sticky" groups are searched first, see nav.sticky)
--   nav:update(dt, input, canScroll?)  canScroll(dy) -> bool: a move off the end of a scroll list scrolls it
--     (while nav.retry / nav.settle are set the host feeds input.wheel = -dy)
--   PadNav.glyph(c, "A"|"B"|"X"|"Y"|"LB"|"RB", x, y)  button hint, 11 px tall, top-left at x, y
local Canvas = require(script.Parent.Canvas)

local PadNav = {}
PadNav.__index = PadNav

local hex, mix = Canvas.hex, Canvas.mix
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local floor, abs, max, sin = math.floor, math.abs, math.max, math.sin
local KC = Enum.KeyCode
local GOLD = hex(0xFFD23A)

function PadNav.new(sfx)
	return setmetatable({
		sfx = sfx, list = {}, n = 0, focus = nil, mem = {}, surf = nil, defX = 240, defY = 135,
		dirX = 0, dirY = 0, rep = 0, retry = nil, settle = 0, t = 0, cur = nil, scanT = 0,
		sticky = { tree = true, list = true },
	}, PadNav)
end

-- switch surface (returns true on a change); the old surface's focus is remembered for when it comes back
function PadNav:surface(key, defX: number?, defY: number?): boolean
	if key == self.surf then return false end
	if self.surf ~= nil then self.mem[self.surf] = self.focus end
	self.surf = key
	self.focus = self.mem[key]
	self.defX, self.defY = defX or 240, defY or 135
	self.retry, self.settle = nil, 0
	self.browse = false
	self.scanT = 0
	self.n = 0
	return true
end

function PadNav:forget(key) self.mem[key] = nil end

function PadNav:begin() self.n = 0 end

function PadNav:add(id, x: number, y: number, w: number, h: number, group: any?, px: number?, py: number?, off: boolean?)
	local n = self.n + 1
	self.n = n
	local t = self.list[n]
	if not t then
		t = {}
		self.list[n] = t
	end
	t.id, t.x, t.y, t.w, t.h, t.g, t.off = id, x, y, w, h, group or "main", off or false
	t.px, t.py = px or floor(x + w / 2), py or floor(y + h / 2)
end

function PadNav:addRect(id, r, group: any?)
	self:add(id, r[1], r[2], r[3], r[4], group)
end

-- one target per id returned by hitFn over x0..x1 x y0..y1, sampled every `step` px: its bounding box, and as the
-- press point the sample nearest the box centre (so an odd-shaped target still gets a point that hits it).
-- groupFn(x, y) -> group of a target by its press point (e.g. "list" inside a scroll list)
function PadNav:scan(hitFn, x0: number, y0: number, x1: number, y1: number, step: number?, groupFn)
	local st = step or 5
	local boxes, order = {}, {}
	local hs = floor(st / 2)
	for y = y0 + hs, y1, st do
		for x = x0 + hs, x1, st do
			local id = hitFn(x, y)
			if id ~= nil then
				local b = boxes[id]
				if not b then
					b = { x0 = x, y0 = y, x1 = x, y1 = y, pts = {} }
					boxes[id] = b
					table.insert(order, id)
				else
					if x < b.x0 then b.x0 = x end
					if x > b.x1 then b.x1 = x end
					if y > b.y1 then b.y1 = y end
				end
				local p = b.pts
				p[#p + 1] = x
				p[#p + 1] = y
			end
		end
	end
	for _, id in order do
		local b = boxes[id]
		local cx, cy = (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2
		local bx, by, bd = b.x0, b.y0, math.huge
		local p = b.pts
		for i = 1, #p, 2 do
			local d = (p[i] - cx) ^ 2 + (p[i + 1] - cy) ^ 2
			if d < bd then bd, bx, by = d, p[i], p[i + 1] end
		end
		self:add(id, b.x0 - hs, b.y0 - hs, b.x1 - b.x0 + st, b.y1 - b.y0 + st, groupFn and groupFn(bx, by) or nil, bx, by)
	end
end

-- throttle for scans: true when the target list should be rebuilt this frame
function PadNav:needScan(dt: number, input): boolean
	self.scanT -= dt
	if self.scanT <= 0 or self.retry or self.settle > 0 or self.dirty or input.pressed or input.released then
		self.scanT = 0.2
		self.dirty = false
		return true
	end
	return false
end

function PadNav:find(id)
	if id == nil then return nil end
	for i = 1, self.n do
		local t = self.list[i]
		if t.id == id then return t end
	end
	return nil
end

function PadNav:nearest(x: number, y: number)
	local best, bd = nil, nil
	for i = 1, self.n do
		local t = self.list[i]
		if not t.off then
			local d = (t.px - x) ^ 2 + (t.py - y) ^ 2
			if not bd or d < bd then best, bd = t, d end
		end
	end
	return best
end

local function gap(a0: number, a1: number, b0: number, b1: number): number
	if b1 < a0 then return a0 - b1 end
	if b0 > a1 then return b0 - a1 end
	return 0
end

-- best target from `cur` in direction (dx, dy); sameGroup = only cur's group (off-screen targets allowed there)
function PadNav:pick(cur, dx: number, dy: number, sameGroup: boolean)
	local best, bs = nil, nil
	local cx0, cy0, cx1, cy1 = cur.x, cur.y, cur.x + cur.w, cur.y + cur.h
	for i = 1, self.n do
		local t = self.list[i]
		if t ~= cur and ((sameGroup and t.g == cur.g) or (not sameGroup and not t.off)) then
			local along = (t.px - cur.px) * dx + (t.py - cur.py) * dy
			if along > 1 then
				local edge, perp, off
				if dx ~= 0 then
					edge = dx > 0 and (t.x - cx1) or (cx0 - (t.x + t.w))
					perp = gap(cy0, cy1, t.y, t.y + t.h)
					off = abs(t.py - cur.py)
				else
					edge = dy > 0 and (t.y - cy1) or (cy0 - (t.y + t.h))
					perp = gap(cx0, cx1, t.x, t.x + t.w)
					off = abs(t.px - cur.px)
				end
				local s = max(edge, 0) + perp * 3 + off * 0.15
				if not bs or s < bs then best, bs = t, s end
			end
		end
	end
	return best
end

local function readDir(input): (number, number)
	local h = input.held or {}
	local dx = (h[KC.DPadRight] and 1 or 0) - (h[KC.DPadLeft] and 1 or 0)
	local dy = (h[KC.DPadDown] and 1 or 0) - (h[KC.DPadUp] and 1 or 0)
	if dx ~= 0 and dy ~= 0 then dy = 0 end
	if dx == 0 and dy == 0 then
		local mx, my = input.moveX or 0, input.moveY or 0
		if max(abs(mx), abs(my)) > 0.55 then
			if abs(mx) > abs(my) then dx = mx > 0 and 1 or -1 else dy = my > 0 and 1 or -1 end
		end
	end
	return dx, dy
end

function PadNav:moveTo(t)
	if t.id ~= self.focus and self.sfx then self.sfx("tab") end
	self.browse = false
	self.focus = t.id
	self.t = 0
	return t
end

function PadNav:update(dt: number, input, canScroll)
	self.t += dt
	input.captureStick = true -- the stick drives the focus, never a cursor
	local cur = self:find(self.focus)
	if not cur and self.focus ~= nil and self.retry then
		-- the focused row scrolled out while the list scrolls (rows without a button in between): browse on from
		-- where it was, no focus shown, until a pressable row scrolls in
		self.focus = nil
		self.browse = true
	end
	local pseudo
	if not cur then
		if self.browse and self.lastX then
			pseudo = self.pseudo or {}
			self.pseudo = pseudo
			pseudo.x, pseudo.y, pseudo.w, pseudo.h = self.lastX, self.lastY, 1, 1
			pseudo.px, pseudo.py, pseudo.g, pseudo.id = self.lastX, self.lastY, "list", nil
			cur = pseudo
		else
			if self.focus == nil then
				cur = self:nearest(self.defX, self.defY)
			else
				cur = self:nearest(self.lastX or self.defX, self.lastY or self.defY)
			end
			self.focus = cur and cur.id
		end
	end
	local dx, dy = readDir(input)
	local fire = false
	if dx ~= self.dirX or dy ~= self.dirY then
		self.dirX, self.dirY = dx, dy
		fire = dx ~= 0 or dy ~= 0
		self.rep = 0.32
	elseif dx ~= 0 or dy ~= 0 then
		self.rep -= dt
		if self.rep <= 0 then
			fire = true
			self.rep = 0.11
		end
	end
	if self.settle > 0 then self.settle -= 1 end
	if cur then
		local r = self.retry
		if r then
			-- scrolling a list after a move off its end: take the first row that scrolls in; at the end of the list
			-- leave it that way (or keep browsing when nothing was focused)
			r.t -= dt
			local nxt = self:pick(cur, r.dx, r.dy, true)
			if nxt then
				cur = self:moveTo(nxt)
				self.retry = nil
				self.settle = 3 -- a few more wheel steps so the new row is not cut at the edge
				self.settleDy = r.dy
			elseif r.t <= 0 or not (canScroll and canScroll(r.dy)) then
				self.retry = nil
				local other = self:pick(cur, r.dx, r.dy, false)
				if other then cur = self:moveTo(other) end
			end
		elseif fire then
			local nxt = self.sticky[cur.g] and self:pick(cur, dx, dy, true) or nil
			if not nxt and dy ~= 0 and cur.g == "list" and canScroll and canScroll(dy) then
				self.retry = { dx = dx, dy = dy, t = 1.5 }
			else
				nxt = nxt or self:pick(cur, dx, dy, false)
				if nxt then cur = self:moveTo(nxt) end
			end
		end
		if cur ~= pseudo then self.browse = false end
		input.x, input.y = cur.px, cur.py
		self.lastX, self.lastY = cur.px, cur.py
	end
	self.cur = (cur ~= pseudo) and cur or nil
end

-- wheel value the host should feed this frame for list scrolling (0 = none)
function PadNav:wheel(): number
	if self.retry then return -self.retry.dy * 0.5 end -- 12 px a frame: fast, still readable
	if self.settle > 0 and self.settleDy then return -self.settleDy end
	return 0
end

-- blinking corner brackets around the focused target
function PadNav:draw(c)
	local t = self.cur
	if not t then return end
	c:setOffset(0, 0)
	c:setClip()
	local k = (sin(self.t * 7) + 1) / 2
	local col = mix(GOLD, WHITE, k * 0.7)
	local m = 2 + ((self.t < 0.12) and 2 or 0) -- a small snap-in when the focus arrives
	local x0, y0 = t.x - m - 1, t.y - m - 1
	local x1, y1 = t.x + t.w + m, t.y + t.h + m
	local L = math.min(6, floor(math.min(t.w, t.h) / 2) + 3)
	for pass = 1, 2 do
		local cc = pass == 1 and O or col
		local o = pass == 1 and 1 or 0
		-- dark outline (1 px around) first, then the bright 2 px bracket
		c:rect(x0 - o, y0 - o, L + o * 2, 2 + o * 2, cc)
		c:rect(x0 - o, y0 - o, 2 + o * 2, L + o * 2, cc)
		c:rect(x1 - L + 1 - o, y0 - o, L + o * 2, 2 + o * 2, cc)
		c:rect(x1 - 1 - o, y0 - o, 2 + o * 2, L + o * 2, cc)
		c:rect(x0 - o, y1 - 1 - o, L + o * 2, 2 + o * 2, cc)
		c:rect(x0 - o, y1 - L + 1 - o, 2 + o * 2, L + o * 2, cc)
		c:rect(x1 - L + 1 - o, y1 - 1 - o, L + o * 2, 2 + o * 2, cc)
		c:rect(x1 - 1 - o, y1 - L + 1 - o, 2 + o * 2, L + o * 2, cc)
	end
end

------------------------------------------------------------------ button hints
local GLYPH = {
	A = hex(0x4CB050), B = hex(0xD8443A), X = hex(0x3A78D8), Y = hex(0xE8B820),
	LB = hex(0x4A4A58), RB = hex(0x4A4A58),
}
-- 11 px tall; round for face buttons (11 wide), a pill for bumpers (17 wide). Returns the width.
function PadNav.glyph(c, name: string, x: number, y: number): number
	local col = GLYPH[name] or hex(0x4A4A58)
	if #name == 1 then
		c:disc(x + 5, y + 5, 6, O)
		c:disc(x + 5, y + 5, 5, col)
		c:rect(x + 3, y + 1, 4, 1, mix(col, WHITE, 0.4))
		c:text(name, x + 6, y + 2, WHITE, { small = true, align = "center" })
		return 11
	end
	c:rect(x, y, 17, 11, O)
	c:rect(x + 1, y + 1, 15, 9, col)
	c:rect(x + 2, y + 1, 13, 1, mix(col, WHITE, 0.3))
	c:text(name, x + 9, y + 2, WHITE, { small = true, align = "center" })
	return 17
end

return PadNav
