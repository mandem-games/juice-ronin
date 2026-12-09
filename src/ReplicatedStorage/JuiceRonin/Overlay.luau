--!native
-- Shared base for the small modal overlays (Daily, Leaderboard, Settings): shaded screen, slide-in panel with a
-- big title and an X button; tap logic = press and release on the same target (works with mouse, finger and the
-- gamepad cursor + ButtonA); Escape / ButtonB / a tap outside the panel closes. While open it eats all input.
--   local X = Overlay.extend()
--   function X.new(ctx) local self = Overlay.new(X, ctx, x, y, w, h, "TITLE") ... return self end
--   X:hitTest(x, y) -> id?      X:activate(id)      X:tick(dt, input)? (animations)
--   X:drawBody(canvas)          X:onShow()?
-- Host: obj:show(), obj.open, obj:update(dt, input) -> consumed, obj:draw(canvas)
local Canvas = require(script.Parent.Canvas)

local Overlay = {}
Overlay.__index = Overlay

local W, H = Canvas.W, Canvas.H
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex = Canvas.hex
local floor, min = math.floor, math.min

Overlay.BODY = hex(0x5E3B22)
Overlay.TILE = hex(0x7A5034)
Overlay.INSET = hex(0x4A2E1C)
Overlay.SELECT = hex(0x9A6A3E)
Overlay.GOLD = hex(0xFFD23A)
Overlay.DIM = Canvas.mix(WHITE, O, 0.45)
Overlay.GREEN = hex(0x3E8A3A)
Overlay.RED = hex(0xD8483A)
Overlay.WOOD = hex(0x7A4E2E)
local CLOSE_S = 22

function Overlay.inside(x, y, rx, ry, rw, rh): boolean
	return x >= rx and y >= ry and x < rx + rw and y < ry + rh
end
local inside = Overlay.inside

function Overlay.extend()
	local cls = setmetatable({}, { __index = Overlay })
	cls.__index = cls
	return cls
end

function Overlay.new(cls, ctx, x: number, y: number, w: number, h: number, title: string)
	return setmetatable({
		ctx = ctx, open = false, t = 0, fresh = false,
		px = x, py = y, pw = w, ph = h, title = title,
		hover = nil, hit = nil, pressedId = nil,
	}, cls)
end

function Overlay:show()
	self.open = true
	self.t = 0
	self.fresh = true -- the click that opened us must not land on a button
	self.pressedId, self.hover, self.hit = nil, nil, nil
	self.ctx.sfx("open")
	if self.onShow then self:onShow() end
end

function Overlay:close()
	if not self.open then return end
	self.open = false
	self.pressedId = nil
	self.ctx.sfx("close")
end

function Overlay:closeRect(): (number, number, number, number)
	return self.px + self.pw - CLOSE_S - 6, self.py + 6, CLOSE_S, CLOSE_S
end

function Overlay:hitTest(_x: number, _y: number): any
	return nil
end

function Overlay:activate(_id) end

-- true while `id` is held down under the pointer (draw it pressed)
function Overlay:held(id): boolean
	return self.pressedId == id and self.hit == id and self.ctx.input.down
end

function Overlay:update(dt: number, input): boolean
	if not self.open then return false end
	self.t += dt
	if self.tick then self:tick(dt, input) end
	if self.fresh then
		self.fresh = false
		return true
	end
	local keys = input.keys
	if keys[Enum.KeyCode.Escape] or keys[Enum.KeyCode.ButtonB] then
		self:close()
		return true
	end
	local x, y = input.x, input.y
	local cx, cy, cw, ch = self:closeRect()
	local hit
	if inside(x, y, cx, cy, cw, ch) then hit = "close" else hit = self:hitTest(x, y) end
	self.hit = hit
	self.hover = (not input.touch) and hit or nil
	if input.pressed then
		self.pressedId = hit
		if hit == nil and not inside(x, y, self.px, self.py, self.pw, self.ph) then
			self:close()
			return true
		end
	end
	if input.released then
		local p = self.pressedId
		self.pressedId = nil
		if p ~= nil and p == hit then
			if p == "close" then self:close() else self:activate(p) end
		end
	end
	if not input.down and not input.released then self.pressedId = nil end
	return true
end

function Overlay:draw(canvas)
	if not self.open then return end
	canvas:setOffset(0, 0)
	canvas:setClip()
	canvas:shade(0, 0, W, H, O, 0.5)
	local k = min(1, self.t / 0.14)
	canvas:setOffset(0, floor((1 - k) * (1 - k) * 18))
	local px, py, pw, ph = self.px, self.py, self.pw, self.ph
	canvas:panel(px, py, pw, ph, Overlay.BODY)
	canvas:text(self.title, px + floor(pw / 2), py + 9, WHITE, { align = "center", outline = O, scale = 2 })
	local cx, cy, cw, ch = self:closeRect()
	canvas:button("X", cx, cy, cw, ch, Overlay.RED, self.hover == "close", self:held("close"))
	if self.ctx.input and self.ctx.input.device == "pad" then
		-- gamepad: B closes (badge on the X's bottom-left corner: left of it sit the Store / Rebirth counters)
		require(script.Parent.PadNav).glyph(canvas, "B", cx - 6, cy + ch - 6)
	end
	self:drawBody(canvas)
	canvas:setOffset(0, 0)
	canvas:setClip()
end

function Overlay:drawBody(_canvas) end

-- square icon button (16x16 sprite centered), used by the hosts (Shop / Menu corners)
function Overlay.iconButton(canvas, sprite, x: number, y: number, w: number, h: number, hover: boolean?, pressed: boolean?, badge: boolean?, t: number?)
	canvas:button("", x, y, w, h, hover and hex(0x9A6A3E) or hex(0x7A4E2E), hover, pressed)
	local dy = pressed and 1 or 0
	canvas:blit(sprite, x + floor((w - sprite.w) / 2), y + dy + floor((h - 2 - sprite.h) / 2))
	if badge then
		local bx, by = x + w - 6, y + 1 + ((floor((t or 0) * 3) % 2 == 0) and 0 or -1)
		canvas:disc(bx, by + 4, 7, O)
		canvas:disc(bx, by + 4, 6, hex(0xE8483A))
		canvas:text("!", bx + 1, by, WHITE, { align = "center" })
	end
end

return Overlay
