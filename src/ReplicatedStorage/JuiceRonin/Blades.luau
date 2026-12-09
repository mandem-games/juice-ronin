--!native
-- BLADES overlay (CONTRACT "Late game & content", Blades): 3x3 grid of the 9 Config.Blades. Each tile: name, preview
-- sprite (Art "blade_<id>", scale 2), EQUIP button / EQUIPPED label / lock, description. Owned = bamboo or
-- data.blades[id]; locked tiles are dimmed and say "BEAT <MAP NAME> BOSS". Tap an owned tile = equip
-- (data.blade = id, ctx.save()). The line under the title shows the equipped blade and its damage multiplier.
--   Blades.new(ctx) -> :show(), .open, :update(dt, input) -> consumed, :draw(canvas)
-- 23 blades (2026-12-08): pages of 9 (3 x 3). Arrows left / right of the info line + page dots under it; also
-- Left/Right keys, gamepad L1/R1, mouse wheel and a sideways swipe over the grid. Opens on the equipped blade's page.
-- Blades whose preview the art agent has not drawn yet use a drawn blade tinted with their map's color.
-- The host draws the mouse cursor after :draw (like with Daily).
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Font = require(script.Parent.Font)
local Overlay = require(script.Parent.Overlay)
local okSprites, Sprites = pcall(function() return require(script.Parent.Sprites) end)

local Blades = Overlay.extend()

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, max, sin = math.floor, math.max, math.sin
local GOLD, DIM = Overlay.GOLD, Overlay.DIM
local DESC = hex(0xF0E2C4)
local LOCKC = hex(0xFF9A7A)

------------------------------------------------------------------ layout
-- clickable things sit at y >= 48 (phone: Roblox buttons cover (0,0)-(100,48)); the close X is top right
local PW, PH = 444, 250
local PX, PY = floor((W - PW) / 2), 18
local INFO_Y = PY + 34
local GX, GY = PX + 8, PY + 54
local GAP = 4
local COLS, ROWS = 3, 3
local PER_PAGE = COLS * ROWS
local PAGES = math.max(1, math.ceil(#Config.Blades / PER_PAGE))
local TW = floor((PW - 16 - GAP * 2) / 3)
local TH = floor((PY + PH - 7 - GY - GAP * 2) / 3)
local GW, GH = TW * COLS + GAP * (COLS - 1), TH * ROWS + GAP * (ROWS - 1)
local EQ_W, EQ_H = 58, 20
-- page arrows (button size) at both ends of the info line; y >= 48 keeps them out of the phone's Roblox corner
local AR_W, AR_H = 40, 20
local AR_Y = PY + 30
local PREV_X, NEXT_X = PX + 8, PX + PW - 8 - AR_W
local SWIPE = 36

local function real(name: string): boolean
	return okSprites and type(Sprites) == "table" and type(Sprites.sprites) == "table" and Sprites.sprites[name] ~= nil
end

-- preview sprite: the drawn one, else a drawn map blade (meadow .. crown) tinted with the blade's map color
local function bladeSprite(b, idx: number, own: boolean)
	local name = "blade_" .. b.id
	if real(name) or not okSprites then
		return (own or not Art.has(name)) and Art.get(name) or Art.silhouette(name)
	end
	local base = "blade_" .. Config.Blades[((idx - 2) % 8) + 2].id
	if not real(base) then return Art.get(name) end
	if not own then return Art.silhouette(base) end
	local map = Config.Maps[b.map]
	local tint = hex(map and map.border or 0xFFFFFF)
	return Art.map(base, "bladetint_" .. b.id, function(p)
		if p == O then return p end
		return mix(p, tint, 0.45)
	end)
end

local function multStr(m: number): string
	if m == floor(m) then return "x" .. tostring(floor(m)) end
	return "x" .. string.format("%.1f", m):gsub("0+$", ""):gsub("%.$", "")
end

-- wrap with the small font
local function wrapSmall(str: string, maxW: number): { string }
	local lines, line = {}, ""
	for word in string.gmatch(str, "%S+") do
		local test = line == "" and word or (line .. " " .. word)
		if Font.width(test, true) > maxW and line ~= "" then
			table.insert(lines, line)
			line = word
		else
			line = test
		end
	end
	if line ~= "" then table.insert(lines, line) end
	return lines
end

-- precomputed texts
local TEXT = {}
for _, b in Config.Blades do
	local map = Config.Maps[b.map]
	local lock = map and ("BEAT " .. string.upper(map.name) .. " BOSS") or ""
	TEXT[b.id] = {
		name = string.upper(b.name),
		desc = wrapSmall(b.desc, TW - 12),
		lock = wrapSmall(lock, TW - 12),
	}
end

local function owned(data, b): boolean
	return b.id == "bamboo" or (type(data.blades) == "table" and data.blades[b.id] == true)
end

local function equippedId(data): string
	local id = data.blade
	local b = id and Config.BladeIndex[id]
	if b and owned(data, b) then return id end
	return "bamboo"
end

function Blades.new(ctx)
	local self = Overlay.new(Blades, ctx, PX, PY, PW, PH, "BLADES")
	self.fx = Fx.new()
	self.popId, self.popT = nil, 0 -- tile just equipped
	self.denyId, self.denyT = nil, 0 -- locked tile tapped (shake)
	self.page = 1
	self.slideT, self.slideDir = 0, 0
	self.swipe = nil
	return self
end

local function pageRange(p: number): (number, number)
	return (p - 1) * PER_PAGE + 1, math.min(#Config.Blades, p * PER_PAGE)
end

function Blades:onShow()
	self.popT, self.denyT = 0, 0
	self.slideT, self.swipe = 0, nil
	-- open on the page of the equipped blade
	local eq = equippedId(self.ctx.data)
	self.page = 1
	for i, b in Config.Blades do
		if b.id == eq then self.page = (i - 1) // PER_PAGE + 1 end
	end
end

function Blades:setPage(p: number)
	p = math.clamp(p, 1, PAGES)
	if p == self.page then return end
	self.slideDir = (p > self.page) and 1 or -1
	self.slideT = 0.16
	self.page = p
	self.ctx.sfx("tab")
end

function Blades:tileRect(i: number): (number, number)
	local k = (i - 1) % PER_PAGE
	local col, row = k % COLS, k // COLS
	return GX + col * (TW + GAP), GY + row * (TH + GAP)
end

function Blades:hitTest(x: number, y: number)
	if PAGES > 1 then
		if self.page > 1 and Overlay.inside(x, y, PREV_X, AR_Y, AR_W, AR_H) then return "prev" end
		if self.page < PAGES and Overlay.inside(x, y, NEXT_X, AR_Y, AR_W, AR_H) then return "next" end
	end
	if self.swipe and self.swipe.moved then return nil end
	local a, b = pageRange(self.page)
	for i = a, b do
		local tx, ty = self:tileRect(i)
		if Overlay.inside(x, y, tx, ty, TW, TH) then return "blade:" .. Config.Blades[i].id end
	end
	return nil
end

function Blades:activate(id)
	if id == "prev" then self:setPage(self.page - 1) return end
	if id == "next" then self:setPage(self.page + 1) return end
	local bid = string.match(id, "^blade:(.+)$")
	local b = bid and Config.BladeIndex[bid]
	if not b then return end
	local ctx = self.ctx
	local data = ctx.data
	if not owned(data, b) then
		self.denyId, self.denyT = bid, 0.3
		ctx.sfx("deny")
		return
	end
	if equippedId(data) == bid then return end
	data.blade = bid
	ctx.save()
	ctx.sfx("blade")
	self.popId, self.popT = bid, 0.4
	for i, bb in Config.Blades do
		if bb.id == bid then
			local tx, ty = self:tileRect(i)
			local cx, cy = tx + floor(TW / 2), ty + floor(TH / 2)
			self.fx:burst(cx, cy, GOLD, 22, 100)
			self.fx:burst(cx, cy, WHITE, 8, 70)
			self.fx:ring(cx, cy, 4, 40, GOLD, 0.35)
			break
		end
	end
end

function Blades:tick(dt: number, input)
	self.fx:update(dt)
	if self.popT > 0 then self.popT = max(0, self.popT - dt) end
	if self.denyT > 0 then self.denyT = max(0, self.denyT - dt) end
	if self.slideT > 0 then self.slideT = max(0, self.slideT - dt) end
	if self.fresh then return end
	local keys = input.keys
	if keys[Enum.KeyCode.Left] or keys[Enum.KeyCode.ButtonL1] or keys[Enum.KeyCode.Q] then self:setPage(self.page - 1) end
	if keys[Enum.KeyCode.Right] or keys[Enum.KeyCode.ButtonR1] or keys[Enum.KeyCode.E] then self:setPage(self.page + 1) end
	if (input.wheel or 0) ~= 0 and Overlay.inside(input.x, input.y, PX, PY, PW, PH) then
		self:setPage(self.page - ((input.wheel > 0) and 1 or -1))
	end
	-- sideways swipe over the grid turns the page (the tap is cancelled)
	if input.pressed then
		self.swipe = Overlay.inside(input.x, input.y, GX, GY, GW, GH) and { x = input.x, y = input.y } or nil
	end
	local sw = self.swipe
	if sw and not sw.moved and (input.down or input.released) then
		local dx, dy = input.x - sw.x, input.y - sw.y
		if math.abs(dx) >= SWIPE and math.abs(dx) > math.abs(dy) then
			sw.moved = true
			self.pressedId = nil
			self:setPage(self.page + ((dx < 0) and 1 or -1))
		end
	end
	if sw and not input.down and not input.pressed then self.swipe = nil end
end

function Blades:drawTile(c, i: number, b, eqId: string)
	local data = self.ctx.data
	local t = self.t
	local tx, ty = self:tileRect(i)
	tx += self.slide or 0
	local id = "blade:" .. b.id
	local own = owned(data, b)
	local eq = b.id == eqId
	local txt = TEXT[b.id]
	if self.denyId == b.id and self.denyT > 0 then tx += floor(sin(self.denyT * 60) * 2) end
	local held = own and not eq and self:held(id)
	if held then ty += 1 end
	local body = Overlay.TILE
	if eq then body = mix(Overlay.SELECT, WHITE, 0.06) end
	if not own then body = mix(Overlay.TILE, O, 0.4) end
	if own and not eq and self.hover == id then body = mix(body, WHITE, 0.1) end
	if self.popId == b.id and self.popT > 0 then body = mix(body, WHITE, self.popT) end
	c:panel(tx, ty, TW, TH, body)
	if eq then
		local pulse = (sin(t * 5) + 1) / 2
		c:frame(tx - 1, ty - 1, TW + 2, TH + 2, mix(GOLD, WHITE, pulse * 0.4))
		c:frame(tx, ty, TW, TH, GOLD)
	end
	-- name
	c:text(txt.name, tx + 6, ty + 4, eq and GOLD or (own and WHITE or DIM), { outline = O })
	-- preview (scale 2) in a dark slot
	local sx, sy, sw, sh = tx + 5, ty + 16, 56, 18
	c:rect(sx, sy, sw, sh, Overlay.INSET)
	c:frame(sx, sy, sw, sh, O)
	local spr = bladeSprite(b, i, own)
	local sc = (spr.w * 2 <= sw - 2 and spr.h * 2 <= sh - 2) and 2 or 1
	c:blit(spr, sx + floor((sw - spr.w * sc) / 2), sy + floor((sh - spr.h * sc) / 2), { scale = sc })
	-- right of the preview: multiplier + state
	local rx = sx + sw + 5
	local rw = tx + TW - 6 - rx
	if own then
		if eq then
			c:text("EQUIPPED", rx + floor(rw / 2), sy + 4, GOLD, { align = "center", outline = O })
		else
			local bx = rx + floor((rw - EQ_W) / 2)
			c:button("EQUIP", bx, sy, EQ_W, EQ_H, Overlay.GREEN, self.hover == id, held)
		end
	else
		local lock = Art.get("lock")
		local label = multStr(b.mult)
		local w = lock.w + 4 + Canvas.textWidth(label)
		local lx = rx + floor((rw - w) / 2)
		c:blit(lock, lx, sy + 4)
		c:text(label, lx + lock.w + 4, sy + 4, DIM, { outline = O })
	end
	-- description / unlock condition (small font, up to 2 lines)
	local lines = own and txt.desc or txt.lock
	local col = own and DESC or LOCKC
	local ly = ty + 39
	for k = 1, math.min(2, #lines) do
		c:text(lines[k], tx + 6, ly + (k - 1) * 10, col, { small = true, outline = O })
	end
end

function Blades:drawArrow(c, x: number, dir: number, enabled: boolean, id: string, input)
	local hover = enabled and self.hover == id
	local pressed = enabled and self.pressedId == id and self.hit == id and input.down
	local body = enabled and (hover and Overlay.SELECT or Overlay.WOOD) or hex(0x4A3A34)
	c:button("", x, AR_Y, AR_W, AR_H, body, hover, pressed)
	local cx = x + floor(AR_W / 2)
	local cy = AR_Y + floor((AR_H - 2) / 2) + (pressed and 1 or 0)
	local col = enabled and WHITE or mix(WHITE, O, 0.55)
	for k = 0, 5 do c:rect(cx + dir * (3 - k) - 1, cy - k - 1, 2, k * 2 + 2, O) end
	for k = 0, 4 do c:rect(cx + dir * (3 - k), cy - k, 1, k * 2 + 1, col) end
end

function Blades:drawBody(c)
	local data = self.ctx.data
	local eqId = equippedId(data)
	local eb = Config.BladeIndex[eqId]
	-- owned counter (right of the title)
	local n = 0
	for _, b in Config.Blades do
		if owned(data, b) then n += 1 end
	end
	local cs = n .. "/" .. #Config.Blades
	local rx = PX + PW - 38
	c:text(cs, rx, PY + 13, WHITE, { outline = O, align = "right" })
	local ic = Art.icon("sword")
	c:blit(ic, rx - Canvas.textWidth(cs) - ic.w - 3, PY + 13 + floor((9 - ic.h) / 2))
	-- current effect line
	local a = string.upper(eb.name) .. ":"
	local bstr = "DAMAGE " .. multStr(eb.mult)
	local aw, bw = Canvas.textWidth(a), Canvas.textWidth(bstr)
	local x0 = PX + floor((PW - aw - 6 - bw) / 2)
	c:text(a, x0, INFO_Y, WHITE, { outline = O })
	c:text(bstr, x0 + aw + 6, INFO_Y, GOLD, { outline = O })
	-- page arrows + dots
	if PAGES > 1 then
		local input = self.ctx.input
		self:drawArrow(c, PREV_X, -1, self.page > 1, "prev", input)
		self:drawArrow(c, NEXT_X, 1, self.page < PAGES, "next", input)
		local dotW, dotGap = 5, 4
		local dw = PAGES * dotW + (PAGES - 1) * dotGap
		local dx0 = PX + floor((PW - dw) / 2)
		local eqPage = 1
		for i, b in Config.Blades do
			if b.id == eqId then eqPage = (i - 1) // PER_PAGE + 1 end
		end
		for k = 1, PAGES do
			local x = dx0 + (k - 1) * (dotW + dotGap)
			local y = INFO_Y + 13
			c:rect(x - 1, y - 1, dotW + 2, dotW + 2, O)
			c:rect(x, y, dotW, dotW, (k == self.page) and GOLD or (k == eqPage and mix(GOLD, O, 0.45) or mix(WHITE, O, 0.5)))
		end
	end
	-- grid (slides in from the side of a page turn)
	local slide = 0
	if self.slideT > 0 then
		local k = self.slideT / 0.16
		slide = floor(self.slideDir * k * k * 40)
	end
	local oy = c.oy or 0
	c:setClip(GX - 3, max(0, GY - 3 + oy), GX + GW + 2, math.min(Canvas.H - 1, GY + GH + 2 + oy))
	local a, b2 = pageRange(self.page)
	self.slide = slide
	for i = a, b2 do
		self:drawTile(c, i, Config.Blades[i], eqId)
	end
	c:setClip()
	self.fx:draw(c)
end

return Blades
