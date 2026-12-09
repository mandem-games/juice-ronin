--!native
-- Title screen: shaded meadow with falling fruits that get sliced (attract mode), big logo, samurai,
-- CONTINUE / NEW GAME (with confirm) or PLAY on the first start. Everything is drawn into the shared canvas.
local JR = script.Parent.Parent
local Canvas = require(JR.Canvas)
local Config = require(JR.Config)
local Art = require(JR.Art)
local Funnels = require(JR.Funnels)
local Fx = require(JR.Fx)
local MapPanel = require(JR.MapPanel)
local Overlay = require(JR.Overlay)
local Leaderboard = require(JR.Leaderboard)
local Settings = require(JR.Settings)
local PadNav = require(JR.PadNav)
local Store = require(JR.Store)
local Font = require(JR.Font)

local Menu = {}
Menu.__index = Menu
Menu.mapPanel = MapPanel -- map selection overlay lives in its own module (used by Shop)

local W, H = Canvas.W, Canvas.H
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, sin, cos, random, pi = math.floor, math.sin, math.cos, math.random, math.pi

-- main buttons >= 24px tall (Readability rule), big 6x9 label centered by canvas:button
local BTN_W, BTN_H, BTN_GAP = 136, 26, 8
local BTN_Y = 142
local PLAY_W, PLAY_H = 150, 30
-- NEW GAME confirm dialog
local CF_W, CF_H = 240, 86
local CF_X, CF_Y = 240 - CF_W / 2, 135 - CF_H / 2
local CF_BW, CF_BH = 84, 26
local BTN_BODY = hex(0xF58A3A)
local BTN_RED = hex(0xD8483A)
local BTN_DARK = hex(0x7A5A48)
local LOGO = "JUICE RONIN"
local LOGO_DROP = hex(0xD8642A)
local LOGO_LOW = hex(0xFFE7A0)
local LOGO_Y = 50
local LOGO_SCALE = 4
local LOGO_H = 9 * LOGO_SCALE -- Font.HEIGHT * scale
-- corner icon buttons (top-right: never under the phone's Roblox buttons, ctx.safe is top-left)
local ICON_S = 26
local R_SET = { W - 4 - ICON_S, 4, ICON_S, ICON_S }
local R_BOARD = { W - 8 - ICON_S * 2, 4, ICON_S, ICON_S }
local R_STORE = { R_BOARD[1] - 6 - 92, 4, 92, ICON_S } -- big gold STORE button left of the corner icons
local STORE_COL = hex(0xF2A81E)

local shadedBg: buffer? = nil
local function background(): buffer
	if shadedBg then return shadedBg end
	local tmp = Canvas.new()
	tmp:copyFrom(Art.field(1, Config.Maps[1]))
	tmp:shade(0, 0, W, H, O, 0.38)
	shadedBg = tmp.buf
	return tmp.buf
end

local function hasSave(data): boolean
	return (data.runs or 0) > 0 or (data.money or 0) > 0
end

local function inside(x, y, rx, ry, rw, rh): boolean
	return x >= rx and y >= ry and x < rx + rw and y < ry + rh
end

function Menu.new(ctx)
	local self = setmetatable({ ctx = ctx }, Menu)
	self.fx = Fx.new()
	self.fruits = {}
	self.spawnT = 0
	self.sliceT = 1.2
	self.t = 0
	self.confirm = false
	self.leaving = false
	self.pressedId = nil
	self.buttons = {}
	self.board = Leaderboard.new(ctx)
	self.settings = Settings.new(ctx)
	self.store = Store.new(ctx, nil) -- no host: shop tokens are used in the shop
	self.nav = PadNav.new(ctx.sfx) -- gamepad: focus instead of a cursor (same as the Shop)
	return self
end

function Menu:enter(_params)
	local ctx = self.ctx
	ctx.openStore = function(tab, focus, slot) self.store:openTab(tab or "boosts", focus, slot) end
	background()
	-- prefill a few fruits so the screen is alive on the first frame
	for _ = 1, 7 do self:spawnFruit(random(10, 240)) end
end

function Menu:exit()
	if self.ctx.openStore then self.ctx.openStore = nil end
	self.ctx.input.padNav = false
end

function Menu:spawnFruit(y: number?)
	local f = Config.Fruits[random(1, #Config.Fruits)]
	table.insert(self.fruits, {
		x = random(16, W - 16), y = y or -14, vx = (random() - 0.5) * 14, vy = 14 + random() * 18,
		rot = random() * pi * 2, vr = (random() - 0.5) * 2.2, s = Art.get(f.sprite), fruit = f, g = 0,
	})
end

function Menu:sliceOne()
	-- pick a whole fruit well inside the screen
	local cands = {}
	for _, f in self.fruits do
		if not f.half and f.y > 30 and f.y < H - 30 then table.insert(cands, f) end
	end
	if #cands == 0 then return end
	local f = cands[random(1, #cands)]
	local a = random() * pi * 2
	self.fx:arc(f.x, f.y, 14, a, WHITE, 0.16)
	local juice = hex(f.fruit.juice)
	self.fx:burst(f.x, f.y, juice, 16, 70)
	self.fx:spray(f.x, f.y, cos(a + pi / 2), sin(a + pi / 2), juice, 6, 90)
	local top, bot = Art.halves(f.fruit.sprite, f.fruit.juice)
	f.dead = true
	table.insert(self.fruits, { x = f.x, y = f.y - 3, vx = -22, vy = -30, rot = 0, vr = -3, s = top, g = 140, half = true })
	table.insert(self.fruits, { x = f.x, y = f.y + 3, vx = 22, vy = -10, rot = 0, vr = 3, s = bot, g = 140, half = true })
end

-- logo top: moves down when the phone's Roblox buttons (ctx.safe) would cover the samurai's hat
function Menu:logoY(): number
	local safe = self.ctx.safe
	if not safe or safe.y <= 0 then return LOGO_Y end
	local sam = Art.get("samurai_idle")
	local x0 = floor(240 - (sam.w * 3 + 10 + Canvas.textWidth(LOGO, LOGO_SCALE)) / 2)
	if x0 >= safe.x then return LOGO_Y end
	local top = LOGO_Y + LOGO_H + 2 - sam.h * 3 - 2 -- samurai top incl. bob
	if top >= safe.y then return LOGO_Y end
	return math.min(LOGO_Y + safe.y - top, 100)
end

-- current button list (rebuilt every frame from the save state)
function Menu:layout()
	local list = self.buttons
	table.clear(list)
	local data = self.ctx.data
	if self.confirm then
		local by = CF_Y + CF_H - CF_BH - 12
		table.insert(list, { id = "yes", label = "YES", x = 240 - 12 - CF_BW, y = by, w = CF_BW, h = CF_BH, body = BTN_RED })
		table.insert(list, { id = "no", label = "NO", x = 240 + 12, y = by, w = CF_BW, h = CF_BH, body = BTN_DARK })
		return list
	end
	local y = math.max(BTN_Y, self:logoY() + LOGO_H + 26)
	table.insert(list, { id = "board", icon = "ui_trophy", x = R_BOARD[1], y = R_BOARD[2], w = R_BOARD[3], h = R_BOARD[4] })
	table.insert(list, { id = "set", icon = "ui_gear", x = R_SET[1], y = R_SET[2], w = R_SET[3], h = R_SET[4] })
	table.insert(list, { id = "store", store = true, x = R_STORE[1], y = R_STORE[2], w = R_STORE[3], h = R_STORE[4] })
	if hasSave(data) then
		table.insert(list, { id = "continue", label = "CONTINUE", x = 240 - BTN_W / 2, y = y, w = BTN_W, h = BTN_H, body = BTN_BODY })
		table.insert(list, { id = "new", label = "NEW GAME", x = 240 - BTN_W / 2, y = y + BTN_H + BTN_GAP, w = BTN_W, h = BTN_H, body = BTN_DARK })
	else
		table.insert(list, { id = "play", label = "PLAY", x = 240 - PLAY_W / 2, y = y + 8, w = PLAY_W, h = PLAY_H, body = BTN_BODY })
	end
	return list
end

function Menu:activate(id: string)
	local ctx = self.ctx
	if self.leaving then return end
	-- overlays play "open" themselves; PLAY / CONTINUE / YES draw the blade
	if id == "new" or id == "no" then ctx.sfx("click") end
	if id == "continue" or id == "play" then
		Funnels.ob(ctx, "play")
		self.leaving = true
		ctx.sfx("unsheath")
		ctx.goWipe("Shop", {})
	elseif id == "board" then
		self.board:show()
	elseif id == "set" then
		self.settings:show()
	elseif id == "store" then
		self.store:openTab("boosts")
	elseif id == "new" then
		self.confirm = true
	elseif id == "no" then
		self.confirm = false
	elseif id == "yes" then
		local data = ctx.data
		-- kept by New Game: funnel steps (already sent), applied Robux packs (else a pending pack would be added again)
		-- and seeds (sold for Robux, 2026-12-09)
		local keepOb, keepObp, keepGrants, keepSeeds = data.ob, data.obp, data.appliedGrants, data.seeds
		table.clear(data)
		for k, v in Config.newData() do data[k] = v end
		data.ob, data.obp = keepOb, keepObp
		data.appliedGrants = keepGrants or {}
		data.seeds = tonumber(keepSeeds) or 0
		ctx.save(true)
		Funnels.ob(ctx, "play")
		self.confirm = false
		self.leaving = true
		ctx.sfx("unsheath")
		ctx.goWipe("Shop", {})
	end
end

function Menu:update(dt, input)
	self.t += dt
	-- attract mode
	self.spawnT -= dt
	if self.spawnT <= 0 then
		self.spawnT = 0.35 + random() * 0.5
		self:spawnFruit()
	end
	self.sliceT -= dt
	if self.sliceT <= 0 then
		self.sliceT = 0.7 + random() * 1.1
		self:sliceOne()
	end
	local fruits = self.fruits
	local i = 1
	while i <= #fruits do
		local f = fruits[i]
		f.vy += f.g * dt
		f.x += f.vx * dt
		f.y += f.vy * dt
		f.rot += f.vr * dt
		if f.dead or f.y > H + 24 then
			fruits[i] = fruits[#fruits]
			fruits[#fruits] = nil
		else
			i += 1
		end
	end
	self.fx:update(dt)

	-- first launch on this device: pick the controls before anything else
	if self.t > 0.4 and not self.leaving and not self.store.open and not self.board.open and not self.settings.open
		and Settings.needsAsk(self.ctx) then
		self.settings:showFirst()
	end
	self:padNav(dt, input)

	-- overlays eat all input
	self.store:poll(dt)
	if self.store.open then
		self.store:update(dt, input)
		return
	end
	if self.board.open then
		self.board:update(dt, input)
		return
	end
	if self.settings.open then
		self.settings:update(dt, input)
		return
	end

	-- buttons
	local list = self:layout()
	local hit = nil
	for _, b in list do
		if inside(input.x, input.y, b.x, b.y, b.w, b.h) then hit = b.id end
	end
	self.hover = (not input.touch) and hit or nil
	if input.pressed then
		self.pressedId = hit
		-- tap outside the confirm panel = NO
		if self.confirm and not hit and not inside(input.x, input.y, CF_X, CF_Y, CF_W, CF_H) then
			self.confirm = false
		end
	end
	if input.released then
		local p = self.pressedId
		self.pressedId = nil
		if p and p == hit then
			self:activate(p)
			return
		end
	end
	if not input.down and not input.released then self.pressedId = nil end
	-- keyboard
	local keys = input.keys
	local enter = keys[Enum.KeyCode.Return] or keys[Enum.KeyCode.KeypadEnter] or keys[Enum.KeyCode.Space]
	if self.confirm then
		if keys[Enum.KeyCode.Escape] or keys[Enum.KeyCode.Backspace] then self.confirm = false end
	elseif enter then
		self:activate(hasSave(self.ctx.data) and "continue" or "play")
	end
end

-- gamepad: no cursor, D-pad / stick moves a focus between the buttons (PadNav), A presses it
function Menu:padNav(dt: number, input)
	local nav = self.nav
	input.padNav = input.device == "pad"
	if not input.padNav then return end
	local ov = (self.store.open and self.store) or (self.board.open and self.board) or (self.settings.open and self.settings)
	if ov then
		nav:surface(ov, ov.px + floor(ov.pw / 2), ov.py + floor(ov.ph / 2))
		if nav:needScan(dt, input) then
			nav:begin()
			local cx, cy, cw, ch = ov:closeRect()
			local lx0, ly0, lx1, ly1
			if ov.padList then lx0, ly0, lx1, ly1 = ov:padList() end
			nav:scan(function(px, py)
				if inside(px, py, cx, cy, cw, ch) then return "close" end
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
	nav:surface(self.confirm and "confirm" or "main", 240, 160)
	nav:begin()
	for _, b in self:layout() do nav:add(b.id, b.x, b.y, b.w, b.h) end
	nav:update(dt, input)
end

local function drawLogo(canvas, x: number, y: number)
	local o4 = { scale = LOGO_SCALE }
	local oo = { scale = LOGO_SCALE, outline = O }
	-- silhouettes (outline around face + drop), then 2px drop, then the face with a warm lower half
	canvas:text(LOGO, x, y, O, oo)
	canvas:text(LOGO, x, y + 2, O, oo)
	canvas:text(LOGO, x, y + 2, LOGO_DROP, o4)
	canvas:text(LOGO, x, y, WHITE, o4)
	canvas:setClip(0, y + floor(LOGO_H * 0.56), W - 1, y + LOGO_H - 1)
	canvas:text(LOGO, x, y, LOGO_LOW, o4)
	canvas:setClip()
end

function Menu:draw(canvas)
	canvas:setOffset(0, 0)
	canvas:setClip()
	canvas:copyFrom(background())
	-- fruits
	for _, f in self.fruits do
		canvas:blit(f.s, f.x, f.y, { rot = f.rot, center = true })
	end
	self.fx:draw(canvas)

	-- logo + samurai (the whole block moves down when the phone's Roblox buttons would cover the samurai)
	local lw = Canvas.textWidth(LOGO, LOGO_SCALE)
	local sam = Art.get("samurai_idle")
	local sw = sam.w * 3
	local total = sw + 10 + lw
	local x0 = floor(240 - total / 2)
	local logoY = self:logoY()
	local bob = floor(sin(self.t * 3) * 2 + 0.5)
	local sy = logoY + LOGO_H + 2 - sam.h * 3 + bob
	-- soft ground shadow under the samurai
	local fy = sy + sam.h * 3 - bob - 2
	canvas:shade(x0 + 14, fy, sw - 28, 1, O, 0.35)
	canvas:shade(x0 + 10, fy + 1, sw - 20, 2, O, 0.35)
	canvas:shade(x0 + 14, fy + 3, sw - 28, 1, O, 0.35)
	canvas:outline(sam, x0, sy, O, { scale = 3 })
	canvas:blit(sam, x0, sy, { scale = 3 })
	local lx = x0 + sw + 10
	drawLogo(canvas, lx, logoY)
	canvas:text("SLICE. JUICE. GET RICH.", lx + floor(lw / 2), logoY + LOGO_H + 7, hex(0xFFD23A), { align = "center", outline = O })

	-- buttons
	local list = self.buttons
	if self.confirm then
		canvas:shade(0, 0, W, H, O, 0.45)
		canvas:panel(CF_X, CF_Y, CF_W, CF_H, hex(0x5E3B22))
		canvas:text("WARNING!", 240, CF_Y + 9, hex(0xFF5A4A), { align = "center", outline = O })
		canvas:text("THIS DELETES YOUR SAVE.", 240, CF_Y + 9 + 15, WHITE, { align = "center", outline = O })
	end
	local input = self.ctx.input
	for _, b in list do
		local hover = self.hover == b.id
		local pressed = self.pressedId == b.id and input.down and inside(input.x, input.y, b.x, b.y, b.w, b.h)
		if b.store then
			local body = mix(STORE_COL, WHITE, (sin(self.t * 3) + 1) * 0.06)
			canvas:button("", b.x, b.y, b.w, b.h, body, hover, pressed)
			local rob = Store.robuxIcon()
			local w = rob.w + 4 + Canvas.textWidth("STORE")
			local x = b.x + floor((b.w - w) / 2)
			local ty = b.y + (pressed and 1 or 0) + floor((b.h - Font.HEIGHT - 2) / 2)
			canvas:blit(rob, x, ty + floor((9 - rob.h) / 2))
			canvas:text("STORE", x + rob.w + 4, ty, WHITE, { outline = O })
		elseif b.icon then
			Overlay.iconButton(canvas, Art.get(b.icon), b.x, b.y, b.w, b.h, hover, pressed)
		else
			canvas:button(b.label, b.x, b.y, b.w, b.h, b.body, hover, pressed)
		end
	end
	if not self.confirm then
		local key = input.device == "pad" and "A" or "ENTER"
		local hint = key .. (hasSave(self.ctx.data) and " - CONTINUE" or " - PLAY")
		if not input.touch and floor(self.t * 1.5) % 2 == 0 then
			canvas:text(hint, 240, 220, mix(WHITE, O, 0.25), { align = "center", outline = O })
		end
		if hasSave(self.ctx.data) then
			canvas:text("RUNS " .. tostring(self.ctx.data.runs or 0), 6, H - 12, mix(WHITE, O, 0.3), { outline = O })
		end
	end

	self.board:draw(canvas)
	self.settings:draw(canvas)
	self.store:draw(canvas)
	if not self.store.open then self.store:drawToast(canvas, 240, 236) end

	-- cursor (gamepad: the focus brackets instead)
	if input.device == "pad" then
		self.nav:draw(canvas)
	elseif not input.touch then
		canvas:blit(Art.get("cursor"), input.x, input.y)
	end
end

return Menu
