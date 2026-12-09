--!native
--!optimize 2
-- One pixel framebuffer for the whole frame (480x270). Everything (world, UI, text) is drawn here,
-- so all pixels share one grid: no seams, no mixed pixel sizes. No Roblox APIs except present().
local Font = require(script.Parent.Font)

local Canvas = {}
Canvas.__index = Canvas

local W, H = 480, 270
Canvas.W, Canvas.H = W, H

local bwrite, bread, bcopy, bfill = buffer.writeu32, buffer.readu32, buffer.copy, buffer.fill
local floor, abs, max, min, cos, sin, sqrt = math.floor, math.abs, math.max, math.min, math.cos, math.sin, math.sqrt

-- packed color: bytes R,G,B,A in memory (little-endian u32)
function Canvas.rgb(r: number, g: number, b: number): number
	return r + g * 256 + b * 65536 + 4278190080
end
function Canvas.hex(h: number): number
	return Canvas.rgb(bit32.rshift(h, 16) % 256, bit32.rshift(h, 8) % 256, h % 256)
end
function Canvas.unpack(c: number): (number, number, number)
	return c % 256, floor(c / 256) % 256, floor(c / 65536) % 256
end
-- mix two packed colors, t in 0..1
function Canvas.mix(a: number, b: number, t: number): number
	local ar, ag, ab = Canvas.unpack(a)
	local br, bg, bb = Canvas.unpack(b)
	return Canvas.rgb(floor(ar + (br - ar) * t + 0.5), floor(ag + (bg - ag) * t + 0.5), floor(ab + (bb - ab) * t + 0.5))
end

-- 4x4 Bayer matrix: "transparency" is dithering, so the pixel style stays hard-edged
local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }
local function visible(x: number, y: number, alpha: number): boolean
	return (BAYER[(y % 4) * 4 + (x % 4) + 1] + 0.5) / 16 < alpha
end
Canvas.visible = visible

function Canvas.new()
	local self = setmetatable({}, Canvas)
	self.buf = buffer.create(W * H * 4)
	self.ox, self.oy = 0, 0 -- camera offset (world drawing); UI calls pass raw=true or reset with setOffset(0,0)
	self.clip = { 0, 0, W - 1, H - 1 }
	return self
end

function Canvas:setOffset(ox: number, oy: number)
	self.ox, self.oy = floor(ox), floor(oy)
end
function Canvas:setClip(x0: number?, y0: number?, x1: number?, y1: number?)
	self.clip = { x0 or 0, y0 or 0, x1 or W - 1, y1 or H - 1 }
end

function Canvas:clear(c: number)
	local b = self.buf
	bwrite(b, 0, c)
	local filled = 4
	local total = W * H * 4
	while filled < total do
		local n = min(filled, total - filled)
		bcopy(b, filled, b, 0, n)
		filled += n
	end
end

-- copy a full-screen 480x270 buffer (pre-baked background)
function Canvas:copyFrom(src: buffer)
	bcopy(self.buf, 0, src, 0, W * H * 4)
end

function Canvas:px(x: number, y: number, c: number)
	x, y = floor(x) + self.ox, floor(y) + self.oy
	local cl = self.clip
	if x < cl[1] or y < cl[2] or x > cl[3] or y > cl[4] then return end
	bwrite(self.buf, (y * W + x) * 4, c)
end

function Canvas:get(x: number, y: number): number
	if x < 0 or y < 0 or x >= W or y >= H then return 0 end
	return bread(self.buf, (y * W + x) * 4)
end

function Canvas:rect(x: number, y: number, w: number, h: number, c: number, alpha: number?)
	x, y = floor(x) + self.ox, floor(y) + self.oy
	local cl = self.clip
	local x0, y0 = max(x, cl[1]), max(y, cl[2])
	local x1, y1 = min(x + floor(w) - 1, cl[3]), min(y + floor(h) - 1, cl[4])
	if x1 < x0 or y1 < y0 then return end
	local b = self.buf
	if alpha and alpha < 1 then
		for yy = y0, y1 do
			for xx = x0, x1 do
				if visible(xx, yy, alpha) then bwrite(b, (yy * W + xx) * 4, c) end
			end
		end
		return
	end
	-- first row by writes, other rows by copy
	local row = (y0 * W + x0) * 4
	for xx = 0, x1 - x0 do bwrite(b, row + xx * 4, c) end
	local n = (x1 - x0 + 1) * 4
	for yy = y0 + 1, y1 do bcopy(b, (yy * W + x0) * 4, b, row, n) end
end

function Canvas:frame(x: number, y: number, w: number, h: number, c: number)
	self:rect(x, y, w, 1, c)
	self:rect(x, y + h - 1, w, 1, c)
	self:rect(x, y, 1, h, c)
	self:rect(x + w - 1, y, 1, h, c)
end

-- darken/lighten a region by mapping every pixel toward a color (real blend, used for shadows/menus)
local SHADE_R, SHADE_G, SHADE_B = table.create(256, 0), table.create(256, 0), table.create(256, 0)
function Canvas:shade(x: number, y: number, w: number, h: number, c: number, t: number)
	x, y = floor(x) + self.ox, floor(y) + self.oy
	local cl = self.clip
	local x0, y0 = max(x, cl[1]), max(y, cl[2])
	local x1, y1 = min(x + floor(w) - 1, cl[3]), min(y + floor(h) - 1, cl[4])
	local cr, cg, cb = Canvas.unpack(c)
	local b = self.buf
	local k = 1 - t
	-- per-channel lookup tables (already shifted into place): 3 lookups per pixel instead of float math
	local TR, TG, TB = SHADE_R, SHADE_G, SHADE_B
	for v = 0, 255 do
		TR[v] = floor(v * k + cr * t)
		TG[v] = floor(v * k + cg * t) * 256
		TB[v] = floor(v * k + cb * t) * 65536 + 4278190080
	end
	local band, rshift = bit32.band, bit32.rshift
	for yy = y0, y1 do
		local o = (yy * W + x0) * 4
		for _ = x0, x1 do
			local p = bread(b, o)
			bwrite(b, o, TR[band(p, 255)] + TG[band(rshift(p, 8), 255)] + TB[band(rshift(p, 16), 255)])
			o += 4
		end
	end
end

function Canvas:line(x0: number, y0: number, x1: number, y1: number, c: number, thick: number?)
	x0, y0, x1, y1 = floor(x0), floor(y0), floor(x1), floor(y1)
	local dx, dy = abs(x1 - x0), -abs(y1 - y0)
	local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
	local err = dx + dy
	local t = thick or 1
	local guard = 0
	while guard < 2000 do
		guard += 1
		if t <= 1 then self:px(x0, y0, c) else self:rect(x0 - floor(t / 2), y0 - floor(t / 2), t, t, c) end
		if x0 == x1 and y0 == y1 then break end
		local e2 = 2 * err
		if e2 >= dy then err += dy; x0 += sx end
		if e2 <= dx then err += dx; y0 += sy end
	end
end

function Canvas:disc(cx: number, cy: number, r: number, c: number, alpha: number?)
	cx, cy = floor(cx), floor(cy)
	local rr = r * r + r * 0.8
	for dy = -floor(r), floor(r) do
		local span = floor(sqrt(max(0, rr - dy * dy)))
		if alpha and alpha < 1 then
			for dx = -span, span do
				local px, py = cx + dx + self.ox, cy + dy + self.oy
				if visible(px, py, alpha) then self:px(cx + dx, cy + dy, c) end
			end
		else
			self:rect(cx - span, cy + dy, span * 2 + 1, 1, c)
		end
	end
end

function Canvas:ring(cx: number, cy: number, r: number, c: number, alpha: number?)
	cx, cy = floor(cx), floor(cy)
	local x, y, err = floor(r), 0, 1 - floor(r)
	local a = alpha or 1
	local function plot(px: number, py: number)
		if a >= 1 or visible(px + self.ox, py + self.oy, a) then self:px(px, py, c) end
	end
	while x >= y do
		plot(cx + x, cy + y); plot(cx + y, cy + x); plot(cx - y, cy + x); plot(cx - x, cy + y)
		plot(cx - x, cy - y); plot(cx - y, cy - x); plot(cx + y, cy - x); plot(cx + x, cy - y)
		y += 1
		if err < 0 then err += 2 * y + 1 else x -= 1; err += 2 * (y - x) + 1 end
	end
end

------------------------------------------------------------------ sprites
-- sprite = { w, h, px = buffer of u32 (0 = transparent) }
-- opts (all optional): flip (bool), flash (packed color: every opaque pixel), alpha (0..1 dither),
-- scale (integer), rot (radians, about the center), center (bool: x,y is the sprite center)
function Canvas:blit(s, x: number, y: number, opts)
	if not s then return end
	local w, h, src = s.w, s.h, s.px
	local flip, flash, alpha, scale, rot = false, nil, 1, 1, 0
	local center = false
	if opts then
		flip = opts.flip or false
		flash = opts.flash
		alpha = opts.alpha or 1
		scale = opts.scale or 1
		rot = opts.rot or 0
		center = opts.center or false
	end
	if alpha <= 0 then return end
	local b = self.buf
	local cl = self.clip
	local c0, r0, c1, r1 = cl[1], cl[2], cl[3], cl[4]
	if rot ~= 0 then
		-- nearest-neighbour inverse rotation; rotations snapped to 16 steps so pixels don't shimmer
		rot = floor(rot / (math.pi / 8) + 0.5) * (math.pi / 8)
		local cs, sn = cos(rot), sin(rot)
		local hw, hh = w * scale / 2, h * scale / 2
		local cx, cy
		if center then cx, cy = floor(x) + self.ox, floor(y) + self.oy else cx, cy = floor(x + hw) + self.ox, floor(y + hh) + self.oy end
		local rad = floor(sqrt(hw * hw + hh * hh)) + 1
		for dy = -rad, rad do
			local py = cy + dy
			if py >= r0 and py <= r1 then
				for dx = -rad, rad do
					local pxx = cx + dx
					if pxx >= c0 and pxx <= c1 then
						local u = (dx + 0.5) * cs + (dy + 0.5) * sn
						local v = -(dx + 0.5) * sn + (dy + 0.5) * cs
						local sx, sy = floor((u + hw) / scale), floor((v + hh) / scale)
						if sx >= 0 and sx < w and sy >= 0 and sy < h then
							if flip then sx = w - 1 - sx end
							local p = bread(src, (sy * w + sx) * 4)
							if p ~= 0 and (alpha >= 1 or visible(pxx, py, alpha)) then
								bwrite(b, (py * W + pxx) * 4, flash or p)
							end
						end
					end
				end
			end
		end
		return
	end
	local sw, sh = w * scale, h * scale
	local x0, y0
	if center then x0, y0 = floor(x - sw / 2) + self.ox, floor(y - sh / 2) + self.oy else x0, y0 = floor(x) + self.ox, floor(y) + self.oy end
	local ya, yb = max(0, r0 - y0), min(sh - 1, r1 - y0)
	local xa, xb = max(0, c0 - x0), min(sw - 1, c1 - x0)
	if ya > yb or xa > xb then return end
	for yy = ya, yb do
		local sy = floor(yy / scale)
		local srow = sy * w
		local drow = (y0 + yy) * W + x0
		for xx = xa, xb do
			local sx = floor(xx / scale)
			if flip then sx = w - 1 - sx end
			local p = bread(src, (srow + sx) * 4)
			if p ~= 0 and (alpha >= 1 or visible(x0 + xx, y0 + yy, alpha)) then
				bwrite(b, (drow + xx) * 4, flash or p)
			end
		end
	end
end

-- 1px outline around the opaque pixels of a sprite (selection / hover)
function Canvas:outline(s, x: number, y: number, c: number, opts)
	if not s then return end
	local o = { flash = c, center = opts and opts.center, scale = opts and opts.scale, flip = opts and opts.flip }
	self:blit(s, x - 1, y, o); self:blit(s, x + 1, y, o); self:blit(s, x, y - 1, o); self:blit(s, x, y + 1, o)
end

------------------------------------------------------------------ text
-- text(str, x, y, color, opts): opts.outline (color), opts.scale (int), opts.align ("left"|"center"|"right"),
-- opts.small (6x7 bold font; default 6x9), opts.shadow (color, 1px below). Returns drawn width.
function Canvas.textWidth(str: string, scale: number?, small: boolean?): number
	return Font.width(str, small) * (scale or 1)
end

function Canvas:text(str: string, x: number, y: number, c: number, opts): number
	str = tostring(str)
	local scale = (opts and opts.scale) or 1
	local small = opts and opts.small
	local wdt = Font.width(str, small) * scale
	local align = opts and opts.align
	if align == "center" then x -= floor(wdt / 2) elseif align == "right" then x -= wdt end
	x, y = floor(x), floor(y)
	local outline = opts and opts.outline
	if outline then
		for _, d in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			Font.draw(self, str, x + d[1], y + d[2], outline, scale, small)
		end
		Font.draw(self, str, x, y + 2, outline, scale, small)
		Font.draw(self, str, x - 1, y + 2, outline, scale, small)
		Font.draw(self, str, x + 1, y + 2, outline, scale, small)
	elseif opts and opts.shadow then
		Font.draw(self, str, x, y + scale, opts.shadow, scale, small)
	end
	Font.draw(self, str, x, y, c, scale, small)
	return wdt
end

-- wrap text into lines that fit maxW (big font). Returns list of lines.
function Canvas.wrap(str: string, maxW: number, scale: number?): { string }
	local lines = {}
	for para in (str .. "\n"):gmatch("(.-)\n") do
		local line = ""
		for word in para:gmatch("%S+") do
			local test = line == "" and word or (line .. " " .. word)
			if Canvas.textWidth(test, scale) > maxW and line ~= "" then
				table.insert(lines, line)
				line = word
			else
				line = test
			end
		end
		table.insert(lines, line)
	end
	return lines
end

------------------------------------------------------------------ UI helpers (same pixel style everywhere)
-- panel: dark outline, body color, light top edge, dark bottom edge
function Canvas:panel(x: number, y: number, w: number, h: number, body: number, edge: number?)
	local O = Canvas.OUTLINE
	edge = edge or O
	self:rect(x + 1, y, w - 2, h, edge)
	self:rect(x, y + 1, w, h - 2, edge)
	self:rect(x + 1, y + 1, w - 2, h - 2, body)
	self:rect(x + 2, y + 1, w - 4, 1, Canvas.mix(body, Canvas.rgb(255, 255, 255), 0.35))
	self:rect(x + 1, y + h - 3, w - 2, 2, Canvas.mix(body, Canvas.rgb(0, 0, 0), 0.35))
end

-- button: returns true if (mx,my) is over it. pressed shifts it 1px down.
function Canvas:button(label: string, x: number, y: number, w: number, h: number, body: number, hover: boolean?, pressed: boolean?, textColor: number?)
	local dy = pressed and 1 or 0
	local O = Canvas.OUTLINE
	if not pressed then
		self:rect(x + 1, y + h, w - 2, 1, O) -- drop shadow lip
	end
	local col = hover and Canvas.mix(body, Canvas.rgb(255, 255, 255), 0.18) or body
	self:panel(x, y + dy, w, h, col)
	self:text(label, x + floor(w / 2), y + dy + floor((h - Font.HEIGHT - 2) / 2), textColor or Canvas.rgb(255, 255, 255), { align = "center", outline = O })
end

function Canvas:bar(x: number, y: number, w: number, h: number, t: number, fill: number, back: number?)
	local O = Canvas.OUTLINE
	self:rect(x + 1, y, w - 2, h, O)
	self:rect(x, y + 1, w, h - 2, O)
	self:rect(x + 1, y + 1, w - 2, h - 2, back or Canvas.rgb(60, 40, 50))
	local fw = floor((w - 2) * math.clamp(t, 0, 1))
	if fw > 0 then
		self:rect(x + 1, y + 1, fw, h - 2, fill)
		self:rect(x + 1, y + 1, fw, 1, Canvas.mix(fill, Canvas.rgb(255, 255, 255), 0.4))
		self:rect(x + 1, y + h - 2, fw, 1, Canvas.mix(fill, Canvas.rgb(0, 0, 0), 0.3))
	end
end

Canvas.OUTLINE = Canvas.rgb(34, 22, 32)
Canvas.WHITE = Canvas.rgb(255, 255, 255)

------------------------------------------------------------------ output
function Canvas:present(editableImage)
	editableImage:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), self.buf)
end

return Canvas
