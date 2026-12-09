--!native
-- Map selection overlay (opened by the Shop map button). While open it eats all input.
-- MapPanel.new(ctx) -> { open, update(dt, input) -> consumed, draw(canvas) }
-- 22 maps (2026-12-08): pages of 8 (4 x 2 tiles, big font kept). Page row under the grid: < arrow, "MAPS 9-16" +
-- page dots, > arrow; also Left/Right keys, gamepad L1/R1, mouse wheel and a sideways swipe over the grid.
-- Opens on the page of the selected map.
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)

local MapPanel = {}
MapPanel.__index = MapPanel

-- maps whose fresh unlock already got the "unlock" fanfare this session (the save has no per-map visit flag)
local cheered = {}

local W, H = Canvas.W, Canvas.H
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix, rgb = Canvas.hex, Canvas.mix, Canvas.rgb
local floor, max = math.floor, math.max
local bread, bwrite = buffer.readu32, buffer.writeu32

-- layout: 8 maps per page in a 4 x 2 grid (big 6x9 font everywhere; the grid starts at y 50 so nothing clickable
-- sits under the phone's Roblox buttons, ctx.safe ~ {100, 50}: only the panel's decorative top-left corner goes there)
local COLS, ROWS = 4, 2
local PER_PAGE = COLS * ROWS
local PAGES = math.max(1, math.ceil(#Config.Maps / PER_PAGE))
local TILE_W, TILE_H, GAP, ROW_GAP = 100, 62, 6, 6
local PW, PH = COLS * TILE_W + (COLS - 1) * GAP + 14, 258
local PX, PY = floor((W - PW) / 2), 8
local PREV_W, PREV_H = TILE_W - 8, 40
local GRID_X, GRID_Y = PX + 7, PY + 42
local GRID_W = COLS * TILE_W + (COLS - 1) * GAP
local GRID_H = TILE_H * ROWS + ROW_GAP * (ROWS - 1)
-- page row: arrows (button size, 20 px tall) at both ends, label + dots in the middle
local PAGE_Y, PAGE_H = GRID_Y + GRID_H + 4, 20
local ARROW_W = 44
local PREV_X, NEXT_X = GRID_X, GRID_X + GRID_W - ARROW_W
local INFO_Y = PAGE_Y + PAGE_H + 4
local SWIPE = 36 -- px sideways over the grid = page turn
local CLOSE_S = 22
local CLOSE_X, CLOSE_Y = PX + PW - CLOSE_S - 6, PY + 6
local LINE = 14 -- line pitch of outlined big text

local BODY = hex(0x5E3B22)
local TILE_BODY = hex(0x7A5034)
local INFO_BODY = hex(0x4A2E1C)
local GOLD = hex(0xFFD23A)
local DIM = mix(WHITE, O, 0.45)

local function inside(x, y, rx, ry, rw, rh): boolean
	return x >= rx and y >= ry and x < rx + rw and y < ry + rh
end

-- tile of map i on its page
local function tileRect(i: number): (number, number)
	local k = (i - 1) % PER_PAGE
	local col, row = k % COLS, floor(k / COLS)
	return GRID_X + col * (TILE_W + GAP), GRID_Y + row * (TILE_H + ROW_GAP)
end

local function pageOf(i: number): number
	return math.clamp(floor((i - 1) / PER_PAGE) + 1, 1, PAGES)
end

local function pageRange(p: number): (number, number)
	return (p - 1) * PER_PAGE + 1, math.min(#Config.Maps, p * PER_PAGE)
end

-- downscaled field previews (built lazily, one per frame: Art.field is slow the first time)
local previews = {}
local dimPreviews = {}
local function buildPreview(i: number)
	local src = Art.field(i, Config.Maps[i])
	local A = Art.ARENA
	local sx0, sy0, sw, sh = A.x - 8, A.y - 8, A.w + 16, A.h + 16
	local px = buffer.create(PREV_W * PREV_H * 4)
	local dpx = buffer.create(PREV_W * PREV_H * 4)
	for y = 0, PREV_H - 1 do
		local yy = sy0 + floor((y + 0.5) * sh / PREV_H)
		for x = 0, PREV_W - 1 do
			local xx = sx0 + floor((x + 0.5) * sw / PREV_W)
			local p = bread(src, (yy * W + xx) * 4)
			bwrite(px, (y * PREV_W + x) * 4, p)
			-- locked look: desaturated and darkened
			local r, g, b = Canvas.unpack(p)
			local l = floor((r * 0.3 + g * 0.59 + b * 0.11) * 0.45 + 18)
			bwrite(dpx, (y * PREV_W + x) * 4, rgb(l, l - 4, l + 2))
		end
	end
	previews[i] = { w = PREV_W, h = PREV_H, px = px }
	dimPreviews[i] = { w = PREV_W, h = PREV_H, px = dpx }
end

function MapPanel.new(ctx)
	local self = setmetatable({ ctx = ctx }, MapPanel)
	self.open = false
	self.hover = nil
	self.focus = nil -- tile shown in the info box on touch (last tapped)
	self.pressedId = nil
	self.t = 0
	self.wasOpen = false
	self.pop = 0
	self.page = 1
	self.slideT, self.slideDir = 0, 0
	self.swipe = nil -- { x, y } where a press over the grid started
	return self
end

function MapPanel:setPage(p: number)
	p = math.clamp(p, 1, PAGES)
	if p == self.page then return end
	self.slideDir = (p > self.page) and 1 or -1
	self.slideT = 0.16
	self.page = p
	self.focus = nil
	self.ctx.sfx("tab")
end

function MapPanel:close()
	self.open = false
	self.wasOpen = false
	self.pressedId = nil
	self.ctx.sfx("close")
end

function MapPanel:hitTest(x: number, y: number): (string | number)?
	if inside(x, y, CLOSE_X, CLOSE_Y, CLOSE_S, CLOSE_S) then return "close" end
	if PAGES > 1 then
		if self.page > 1 and inside(x, y, PREV_X, PAGE_Y, ARROW_W, PAGE_H) then return "prev" end
		if self.page < PAGES and inside(x, y, NEXT_X, PAGE_Y, ARROW_W, PAGE_H) then return "next" end
	end
	local a, b = pageRange(self.page)
	for i = a, b do
		local tx, ty = tileRect(i)
		if inside(x, y, tx, ty, TILE_W, TILE_H) then return i end
	end
	return nil
end

function MapPanel:update(dt, input): boolean
	if not self.open then
		self.wasOpen = false
		return false
	end
	self.t += dt
	if not self.wasOpen then
		-- first frame open: ignore the click that opened us
		self.wasOpen = true
		self.t = 0
		self.focus = nil
		self.pressedId = nil
		self.swipe = nil
		self.page = pageOf(self.ctx.data.map or 1)
		self.slideT = 0
		return true
	end
	if self.pop > 0 then self.pop = math.max(0, self.pop - dt) end
	if self.slideT > 0 then self.slideT = math.max(0, self.slideT - dt) end
	local data = self.ctx.data
	local hit = self:hitTest(input.x, input.y)
	self.hover = (not input.touch) and hit or nil
	local keys = input.keys
	if keys[Enum.KeyCode.Escape] then
		self:close()
		return true
	end
	-- page turns: keys, shoulder buttons, wheel
	if keys[Enum.KeyCode.Left] or keys[Enum.KeyCode.ButtonL1] or keys[Enum.KeyCode.Q] then self:setPage(self.page - 1) end
	if keys[Enum.KeyCode.Right] or keys[Enum.KeyCode.ButtonR1] or keys[Enum.KeyCode.E] then self:setPage(self.page + 1) end
	if (input.wheel or 0) ~= 0 and inside(input.x, input.y, PX, PY, PW, PH) then
		self:setPage(self.page - ((input.wheel > 0) and 1 or -1))
	end
	if input.pressed then
		self.pressedId = hit
		self.swipe = inside(input.x, input.y, GRID_X, GRID_Y, GRID_W, GRID_H) and { x = input.x, y = input.y } or nil
		if hit == nil and not inside(input.x, input.y, PX, PY, PW, PH) then
			self:close()
			return true
		end
	end
	-- sideways swipe over the grid turns the page (and cancels the tap)
	local sw = self.swipe
	if sw and (input.down or input.released) and math.abs(input.x - sw.x) >= SWIPE and math.abs(input.x - sw.x) > math.abs(input.y - sw.y) then
		self:setPage(self.page + ((input.x < sw.x) and 1 or -1))
		self.swipe = nil
		self.pressedId = nil
	end
	if input.released then
		self.swipe = nil
		local p = self.pressedId
		self.pressedId = nil
		if p ~= nil and p == hit then
			if p == "close" then
				self:close()
				return true
			elseif p == "prev" then
				self:setPage(self.page - 1)
			elseif p == "next" then
				self:setPage(self.page + 1)
			elseif type(p) == "number" then
				self.focus = p
				if p <= (data.unlocked or 1) then
					-- fresh unlock: the newest open map, its boss not beaten yet, picked for the first time
					local fresh = data.map ~= p and p == (data.unlocked or 1) and p > 1
						and not (data.bosses and data.bosses[p]) and not cheered[p]
					if data.map ~= p then
						data.map = p
						self.ctx.save()
						self.pop = 0.25
					end
					if fresh then cheered[p] = true end
					self.ctx.sfx(fresh and "unlock" or "click")
				else
					self.ctx.sfx("deny")
					self.shakeT = 0.25
					self.shakeId = p
				end
			end
		end
	end
	if not input.down and not input.released then
		self.pressedId = nil
		self.swipe = nil
	end
	if self.shakeT then
		self.shakeT -= dt
		if self.shakeT <= 0 then self.shakeT = nil end
	end
	return true
end

-- arrow button (pixel triangle, grey when there is no page that way)
local function arrowButton(canvas, x: number, y: number, dir: number, enabled: boolean, hover: boolean, pressed: boolean)
	local body = enabled and (hover and hex(0x9A6A3E) or hex(0x7A5034)) or hex(0x4A3A34)
	canvas:button("", x, y, ARROW_W, PAGE_H, body, hover and enabled, pressed and enabled)
	local cx = x + floor(ARROW_W / 2)
	local cy = y + floor((PAGE_H - 2) / 2) + ((pressed and enabled) and 1 or 0)
	local col = enabled and WHITE or mix(WHITE, O, 0.55)
	for i = 0, 5 do
		local hx = cx + dir * (3 - i) -- tip first
		canvas:rect(hx - 1, cy - i - 1, 2, i * 2 + 2, O)
	end
	for i = 0, 4 do
		local hx = cx + dir * (3 - i)
		canvas:rect(hx, cy - i, 1, i * 2 + 1, col)
	end
end

function MapPanel:drawPageRow(canvas, unlocked: number)
	local input = self.ctx.input
	local p = self.page
	arrowButton(canvas, PREV_X, PAGE_Y, -1, p > 1, self.hover == "prev", self.pressedId == "prev" and input.down)
	arrowButton(canvas, NEXT_X, PAGE_Y, 1, p < PAGES, self.hover == "next", self.pressedId == "next" and input.down)
	local a, b = pageRange(p)
	local label = "MAPS " .. a .. "-" .. b
	local dotW, dotGap = 6, 4
	local dotsW = PAGES * dotW + (PAGES - 1) * dotGap
	local lw = Canvas.textWidth(label)
	local total = lw + 10 + dotsW
	local x0 = GRID_X + floor((GRID_W - total) / 2)
	local ty = PAGE_Y + floor((PAGE_H - 11) / 2)
	canvas:text(label, x0, ty, WHITE, { outline = O })
	local dx = x0 + lw + 10
	local sel = pageOf(self.ctx.data.map or 1)
	for k = 1, PAGES do
		local x = dx + (k - 1) * (dotW + dotGap)
		local y = PAGE_Y + floor((PAGE_H - dotW) / 2) - 1
		local a2 = pageRange(k)
		local col
		if k == p then col = GOLD
		elseif a2 <= unlocked then col = mix(WHITE, O, 0.3)
		else col = mix(WHITE, O, 0.65) end
		canvas:rect(x - 1, y - 1, dotW + 2, dotW + 2, O)
		canvas:rect(x, y, dotW, dotW, col)
		-- the page holding the selected map gets a small marker under its dot
		if k == sel and k ~= p then canvas:rect(x + 1, y + dotW + 2, dotW - 2, 1, GOLD) end
	end
end

local function bossName(map): string
	local f = Config.FruitIndex[map.boss]
	return "BIG " .. string.upper(f and f.name or map.boss)
end

function MapPanel:draw(canvas)
	if not self.open then return end
	canvas:setOffset(0, 0)
	canvas:setClip()
	local data = self.ctx.data
	local input = self.ctx.input
	canvas:shade(0, 0, W, H, O, 0.5)
	-- slide in
	local k = math.min(1, self.t / 0.14)
	local dy = floor((1 - k) * (1 - k) * 18)
	canvas:setOffset(0, dy)

	canvas:panel(PX, PY, PW, PH, BODY)
	canvas:text("MAP SELECTION", PX + PW / 2, PY + 10, WHITE, { align = "center", outline = O, scale = 2 })
	-- close button
	local cHover = self.hover == "close"
	local cPress = self.pressedId == "close" and input.down
	canvas:button("X", CLOSE_X, CLOSE_Y, CLOSE_S, CLOSE_S, hex(0xD8483A), cHover, cPress)

	-- build at most one preview per frame (the shown page first)
	local pa, pb = pageRange(self.page)
	local built = false
	for i = pa, pb do
		if not previews[i] then
			buildPreview(i)
			built = true
			break
		end
	end
	if not built then
		for i = 1, #Config.Maps do
			if not previews[i] then
				buildPreview(i)
				break
			end
		end
	end

	local unlocked = data.unlocked or 1
	-- page slide: tiles come in from the side of the turn
	local slide = 0
	if self.slideT > 0 then
		local k = self.slideT / 0.16
		slide = floor(self.slideDir * k * k * 40)
	end
	canvas:setClip(GRID_X - 4, max(0, GRID_Y - 4 + dy), GRID_X + GRID_W + 3, GRID_Y + GRID_H + 3 + dy)
	for i = pa, pb do
		local map = Config.Maps[i]
		local tx, ty = tileRect(i)
		tx += slide
		local locked = i > unlocked
		local selected = data.map == i
		local hover = self.hover == i
		local pressed = self.pressedId == i and input.down
		if self.shakeT and self.shakeId == i then tx += floor(math.sin(self.shakeT * 60) * 2) end
		if pressed then ty += 1 end
		local body = locked and hex(0x4A3A34) or (selected and hex(0x9A6A3E) or TILE_BODY)
		if hover and not locked then body = mix(body, WHITE, 0.15) end
		canvas:panel(tx, ty, TILE_W, TILE_H, body)
		-- preview
		local ix, iy = tx + 4, ty + 4 -- preview, label below it at ty + 48
		local prev = locked and dimPreviews[i] or previews[i]
		if prev then
			canvas:blit(prev, ix, iy)
		else
			-- placeholder until built: ground color with border frame and a few deco dots
			local g = hex(map.ground[1])
			canvas:rect(ix, iy, PREV_W, PREV_H, locked and hex(0x3A3034) or hex(map.border))
			canvas:rect(ix + 4, iy + 4, PREV_W - 8, PREV_H - 8, locked and hex(0x4A4046) or g)
		end
		canvas:frame(ix - 1, iy - 1, PREV_W + 2, PREV_H + 2, O)
		if locked then
			local lock = Art.get("lock")
			canvas:outline(lock, ix + PREV_W / 2, iy + PREV_H / 2 - 2, O, { center = true, scale = 2 })
			canvas:blit(lock, ix + PREV_W / 2, iy + PREV_H / 2 - 2, { center = true, scale = 2 })
			canvas:text("LOCKED", tx + TILE_W / 2, ty + PREV_H + 8, DIM, { align = "center", outline = O })
		else
			local nameCol = selected and GOLD or WHITE
			local name = string.upper(map.name)
			canvas:text(name, tx + TILE_W / 2, ty + PREV_H + 8, nameCol, { align = "center", outline = O })
			if data.bosses and data.bosses[i] then
				-- small star = boss beaten
				local st = Art.get("star_icon")
				canvas:blit(st, ix + PREV_W - st.w - 1, iy + 1)
			end
		end
		if selected then
			local pop = self.pop > 0 and floor(self.pop * 8) or 0
			canvas:frame(tx - 2 - pop, ty - 2 - pop, TILE_W + 4 + pop * 2, TILE_H + 4 + pop * 2, GOLD)
			canvas:frame(tx - 3 - pop, ty - 3 - pop, TILE_W + 6 + pop * 2, TILE_H + 6 + pop * 2, O)
		elseif hover then
			canvas:frame(tx - 1, ty - 1, TILE_W + 2, TILE_H + 2, WHITE)
		end
	end
	canvas:setClip()
	if PAGES > 1 then self:drawPageRow(canvas, unlocked) end

	-- info box: hovered tile (mouse), last tapped (touch), else the selected map
	local idx = self.hover
	if type(idx) ~= "number" then idx = self.focus or data.map or 1 end
	local map = Config.Maps[idx]
	local ix, iy, iw, ih = GRID_X, INFO_Y, PW - 14, PY + PH - INFO_Y - 6
	canvas:panel(ix, iy, iw, ih, INFO_BODY)
	local locked = idx > unlocked
	local boss = Config.FruitIndex[map.boss]
	local bs = Art.get(boss and boss.sprite or map.boss)
	local bx, by = ix + 25, iy + floor(ih / 2) - 1
	if locked then
		local sil = Art.silhouette(boss and boss.sprite or map.boss)
		canvas:blit(sil, bx, by, { center = true, scale = 2 })
	else
		canvas:outline(bs, bx, by, O, { center = true, scale = 2 })
		canvas:blit(bs, bx, by, { center = true, scale = 2 })
	end
	local tx = ix + 52
	local maxW = ix + iw - 8 - tx
	canvas:text(string.upper(map.name), tx, iy + 6, locked and DIM or WHITE, { outline = O })
	if locked then
		canvas:text("LOCKED", ix + iw - 8, iy + 6, hex(0xFF7A5A), { outline = O, align = "right" })
	elseif data.map == idx then
		canvas:text("SELECTED", ix + iw - 8, iy + 6, GOLD, { outline = O, align = "right" })
	end
	local lines = Canvas.wrap(string.upper(map.modifier), maxW)
	local ly = iy + 6 + LINE
	for li = 1, math.min(2, #lines) do
		canvas:text(lines[li], tx, ly, hex(0xBFE8FF), { outline = O })
		ly += LINE
	end
	local bossY = iy + ih - 17
	local bw = canvas:text("BOSS: " .. bossName(map), tx, bossY, hex(0xFFB060), { outline = O })
	if data.bosses and data.bosses[idx] then
		canvas:text("DEFEATED", tx + bw + 6, bossY, hex(0x8AE65A), { outline = O })
	elseif locked and idx > 1 then
		-- what opens it
		local prev = Config.Maps[idx - 1]
		canvas:text("BEAT " .. string.upper(prev.name), ix + iw - 8, bossY, DIM, { outline = O, align = "right" })
	end
	canvas:setOffset(0, 0)
	if not input.touch and input.device ~= "pad" then -- gamepad: the host draws the focus instead
		canvas:blit(Art.get("cursor"), input.x, input.y)
	end
end

return MapPanel
