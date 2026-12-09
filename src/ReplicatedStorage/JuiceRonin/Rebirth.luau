--!native
-- REBIRTH overlay (CONTRACT "Maps 9-22, rebirth"; user 2026-12-08: "добавь возможность перерождения с множителем
-- золота и урона"). Same look and API as Quests / Blades (Overlay.extend):
--   Rebirth.new(ctx) -> :show(), .open, :update(dt, input) -> consumed, :draw(canvas)
--   Rebirth.icon() -> 16x16 sprite (Art "ui_rebirth", or an own drawn fallback while the art is missing)
--   Rebirth.ready(ctx) -> Config.canRebirth(ctx.data) (for the host's glowing button)
-- Shows the current rebirth count and multipliers (Config.rebirthMults), what the next rebirth gives, the goal
-- (beat the big fruit of map Config.rebirthNeed(n)), what is reset / kept, and a big REBIRTH button.
-- Confirm: the first press arms the button (label "SURE?", red, 3 s countdown under it); a second press inside
-- that window rebirths. Closing the overlay or letting the timer run out disarms it.
-- Host hooks (set by the Shop): rb.beforeRebirth() right before Config.doRebirth (clear the stand),
-- rb.afterRebirth(n) right after (reset the scene for map 1, flash). The overlay then saves with ctx.save(true)
-- and closes itself.
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)
local Funnels = require(script.Parent.Funnels)
local Fx = require(script.Parent.Fx)
local Overlay = require(script.Parent.Overlay)
local Street = require(script.Parent.Street)

local okSprites, Sprites = pcall(function() return require(script.Parent.Sprites) end)

local Rebirth = Overlay.extend()

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, max, sin, sqrt = math.floor, math.max, math.sin, math.sqrt
local GOLD, DIM = Overlay.GOLD, Overlay.DIM
local PURPLE = hex(Config.BranchColors.ascend or 0xB07AF0)
local PURPLE_D = hex(0x7A48C8) -- REBIRTH button body (white text stays readable)
local PALE = hex(0xFFF2A0)
local UPC = hex(0x8AE65A) -- next rebirth numbers
local RESETC = hex(0xFF8A6A)
local KEEPC = hex(0x8AE65A)
local GREY = hex(0x6A5A50)
local CONFIRM_TIME = 3

-- real sprite drawn by the art agent (Art.has would also be true for a cached placeholder)
local function real(name: string): boolean
	return okSprites and type(Sprites) == "table" and type(Sprites.sprites) == "table" and Sprites.sprites[name] ~= nil
end

------------------------------------------------------------------ icon (fallback: purple cycle arrow + gold gem)
local fallbackIcon
local function buildIcon()
	local S = 16
	local col = table.create(S * S, 0)
	local P, PH, GD, GW = PURPLE, mix(PURPLE, WHITE, 0.45), GOLD, hex(0xFFF6C8)
	local c0 = 7.5
	for y = 0, S - 1 do
		for x = 0, S - 1 do
			local dx, dy = x - c0, y - c0
			local d = sqrt(dx * dx + dy * dy)
			local a = math.atan2(dy, dx)
			-- ring with a gap at the upper right (where the arrow head sits)
			if d >= 4.3 and d <= 6.7 and not (a > -1.25 and a < -0.15) then
				col[y * S + x + 1] = (d < 5.5) and P or PH
			end
			-- gem in the middle
			if math.abs(dx) + math.abs(dy) <= 2.1 then col[y * S + x + 1] = (dx < 0 and dy < 0) and GW or GD end
		end
	end
	-- arrow head at the end of the ring, pointing up into the gap
	for y = 2, 7 do
		local hw = (y - 2) * 0.6
		for x = 9, 15 do
			if math.abs(x - 12.5) <= hw + 0.3 then col[y * S + x + 1] = (x < 12.5) and PH or P end
		end
	end
	-- 1 px outline
	local px = buffer.create(S * S * 4)
	for y = 0, S - 1 do
		for x = 0, S - 1 do
			local c = col[y * S + x + 1]
			if c == 0 then
				for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local xx, yy = x + o[1], y + o[2]
					if xx >= 0 and yy >= 0 and xx < S and yy < S and col[yy * S + xx + 1] ~= 0 and col[yy * S + xx + 1] ~= O then
						c = O
						break
					end
				end
			end
			if c ~= 0 then buffer.writeu32(px, (y * S + x) * 4, c) end
		end
	end
	return { w = S, h = S, px = px }
end

function Rebirth.icon()
	if real("ui_rebirth") then return Art.get("ui_rebirth") end
	if not fallbackIcon then fallbackIcon = buildIcon() end
	return fallbackIcon
end

function Rebirth.ready(ctx): boolean
	return ctx.data ~= nil and Config.canRebirth(ctx.data)
end

-- "x1.5", "x2", "x11"
function Rebirth.mult(m: number): string
	if m == floor(m) then return "x" .. tostring(floor(m)) end
	local s = string.format("%.2f", m):gsub("0+$", ""):gsub("%.$", "")
	return "x" .. s
end
local multStr = Rebirth.mult

------------------------------------------------------------------ layout
-- clickable things sit at y >= 48 (phone: Roblox buttons cover (0,0)-(100,48)); the close X is top right
local PW, PH = 420, 248
local PX, PY = floor((W - PW) / 2), 18
local IX = PX + 8 -- inner x
local IW = PW - 16
local BOX_Y, BOX_H = PY + 34, 48 -- now / next boxes
local ARROW_W = 28
local BOX_W = floor((IW - ARROW_W) / 2)
local REQ_Y, REQ_H = BOX_Y + BOX_H + 6, 32 -- goal box
local LIST_Y, LIST_H = REQ_Y + REQ_H + 6, 60 -- resets / keeps
local RES_W = 160
local KEEP_X, KEEP_W = IX + RES_W + 4, IW - RES_W - 4
local BTN_W, BTN_H = 200, 28
local BTN_X, BTN_Y = PX + floor((PW - BTN_W) / 2), LIST_Y + LIST_H + 10
local HINT_Y = BTN_Y + BTN_H + 6

local RESETS = { { "coin", "COINS" }, { "icon_tree", "UPGRADES" }, { "lantern", "LANTERNS" }, { "icon_arrow", "MAPS" } }
local KEEPS = { { "seed", "GOLDEN SEEDS" }, { "icon_sword", "BLADES" }, { "check", "QUESTS" }, { "icon_clone", "SKINS" },
	{ "star_icon", "RECORDS" } }

function Rebirth.new(ctx)
	local self = Overlay.new(Rebirth, ctx, PX, PY, PW, PH, "REBIRTH")
	self.fx = Fx.new()
	self.armT = 0 -- > 0: armed ("SURE?"), second press rebirths
	self.denyT = 0
	return self
end

function Rebirth:onShow()
	self.armT, self.denyT = 0, 0
	self.fx = Fx.new()
	self.title = self.offer and "REBIRTH READY!" or "REBIRTH"
end

-- opened by the Shop the first time the goal is met (once per rebirth level, data.rbOffer): same panel, title
-- "REBIRTH READY!" and a burst over the button
function Rebirth:showOffer()
	self.offer = true
	self:show()
	self.fx:burst(BTN_X + floor(BTN_W / 2), BTN_Y + floor(BTN_H / 2), PURPLE, 24, 90)
	self.fx:burst(BTN_X + floor(BTN_W / 2), BTN_Y + floor(BTN_H / 2), GOLD, 16, 70)
	self.ctx.sfx("unlock")
end

function Rebirth:close()
	self.armT = 0
	self.offer = false
	Overlay.close(self)
end

function Rebirth:hitTest(x: number, y: number)
	if Overlay.inside(x, y, BTN_X, BTN_Y, BTN_W, BTN_H) then return "rebirth" end
	return nil
end

function Rebirth:activate(id)
	if id ~= "rebirth" then return end
	local ctx = self.ctx
	if not Config.canRebirth(ctx.data) then
		self.denyT = 0.3
		ctx.sfx("deny")
		return
	end
	if self.armT <= 0 then
		self.armT = CONFIRM_TIME
		ctx.sfx("click")
		self.fx:ring(BTN_X + floor(BTN_W / 2), BTN_Y + floor(BTN_H / 2), 6, 40, RESETC, 0.3)
		return
	end
	self:perform()
end

function Rebirth:perform()
	local ctx = self.ctx
	local data = ctx.data
	if not Config.canRebirth(data) then return end
	if self.beforeRebirth then self.beforeRebirth() end
	if not Config.doRebirth(data) then return end
	if self.afterRebirth then self.afterRebirth(data.rebirths or 1) end
	Funnels.ob(ctx, "rebirth1")
	ctx.save(true)
	self.armT = 0
	self.open = false
	self.offer = false
	self.pressedId = nil
	ctx.sfx("rebirth")
end

function Rebirth:tick(dt: number, _input)
	self.fx:update(dt)
	if self.armT > 0 then self.armT = max(0, self.armT - dt) end
	if self.denyT > 0 then self.denyT = max(0, self.denyT - dt) end
end

------------------------------------------------------------------ drawing
local function drawIconText(c, iconName: string, label: string, x: number, y: number, color: number)
	-- "lantern" = the street's lit lantern (the old peg-ball icon read as pachinko)
	local ic = (iconName == "lantern") and Street.lanternIcon(nil) or Art.get(iconName)
	c:blit(ic, x + floor((12 - ic.w) / 2), y + floor((9 - ic.h) / 2))
	c:text(label, x + 15, y, color, { outline = O })
end

-- one multipliers box: header + coins + damage
function Rebirth:drawBox(c, x: number, n: number, header: string, next: boolean)
	local coins, dmg = Config.rebirthMults(n)
	local body = next and mix(Overlay.TILE, PURPLE, 0.18) or Overlay.TILE
	c:panel(x, BOX_Y, BOX_W, BOX_H, body)
	if next then c:frame(x, BOX_Y, BOX_W, BOX_H, mix(PURPLE, WHITE, 0.2)) end
	c:text(header, x + floor(BOX_W / 2), BOX_Y + 4, next and mix(PURPLE, WHITE, 0.55) or WHITE, { outline = O, align = "center" })
	local numC = next and UPC or PALE
	local coinS = Art.get("coin")
	local half = floor(BOX_W / 2)
	-- coins (left half) and damage (right half), label above the big number
	c:blit(coinS, x + 8, BOX_Y + 19 + floor((9 - coinS.h) / 2))
	c:text("COINS", x + 8 + coinS.w + 3, BOX_Y + 19, DIM, { outline = O })
	c:text(multStr(coins), x + 8, BOX_Y + 33, numC, { outline = O })
	local sw = Art.get("icon_sword")
	c:blit(sw, x + half + 4, BOX_Y + 19 + floor((9 - sw.h) / 2))
	c:text("DAMAGE", x + half + 4 + sw.w + 3, BOX_Y + 19, DIM, { outline = O })
	c:text(multStr(dmg), x + half + 4, BOX_Y + 33, numC, { outline = O })
end

function Rebirth:drawBody(c)
	local ctx = self.ctx
	local data = ctx.data
	local t = self.t
	local n = data.rebirths or 0
	local ready = Config.canRebirth(data)
	-- rebirth counter right of the title (like the BLADES owned counter)
	local cs = tostring(n)
	local rx = PX + PW - 38
	c:text(cs, rx, PY + 13, WHITE, { outline = O, align = "right" })
	local ic = Rebirth.icon()
	c:blit(ic, rx - Canvas.textWidth(cs) - ic.w - 3, PY + 13 + floor((9 - ic.h) / 2))

	-- now -> next
	self:drawBox(c, IX, n, n > 0 and ("NOW: REBIRTH " .. n) or "NOW: NO REBIRTH", false)
	local ax = IX + BOX_W + floor(ARROW_W / 2)
	local ay = BOX_Y + floor(BOX_H / 2)
	local bob = floor((sin(t * 5) + 1) * 1.5)
	for i = 0, 5 do c:rect(ax - 6 + bob + i, ay - 5 + i, 2, 11 - i * 2, O) end
	for i = 0, 4 do c:rect(ax - 5 + bob + i, ay - 4 + i, 1, 9 - i * 2, ready and UPC or GOLD) end
	self:drawBox(c, IX + BOX_W + ARROW_W, n + 1, "NEXT: REBIRTH " .. (n + 1), true)

	-- goal: beat the big fruit of map need
	local need = Config.rebirthNeed(n)
	local map = Config.Maps[need]
	local boss = map and Config.FruitIndex[map.boss]
	local unlocked = data.unlocked or 1
	local body = ready and mix(Overlay.TILE, Overlay.GREEN, 0.3) or Overlay.INSET
	c:panel(IX, REQ_Y, IW, REQ_H, body)
	if ready then c:frame(IX - 1, REQ_Y - 1, IW + 2, REQ_H + 2, mix(KEEPC, WHITE, (sin(t * 6) + 1) * 0.25)) end
	if boss then
		local name = boss.sprite
		local spr = (need <= unlocked) and Art.get(name) or Art.silhouette(name)
		local sx, sy = IX + 16, REQ_Y + floor(REQ_H / 2)
		if need <= unlocked then c:outline(spr, sx, sy, O, { center = true }) end
		c:blit(spr, sx, sy, { center = true })
	end
	local tx = IX + 32
	c:text("GOAL: BEAT BIG " .. string.upper(boss and boss.name or (map and map.boss or "?")), tx, REQ_Y + 4, WHITE, { outline = O })
	c:text(string.upper(map and map.name or "?") .. " - MAP " .. need, tx, REQ_Y + 18, hex(0xBFE8FF), { outline = O })
	local sx = IX + IW - 8
	if ready then
		local check = Art.get("check")
		local w = c:text("DONE", sx, REQ_Y + 11, KEEPC, { outline = O, align = "right" })
		c:blit(check, sx - w - check.w - 3, REQ_Y + 11 + floor((9 - check.h) / 2))
	else
		c:text("NOT YET", sx, REQ_Y + 4, RESETC, { outline = O, align = "right" })
		c:text("YOU: MAP " .. math.min(unlocked, #Config.Maps), sx, REQ_Y + 18, DIM, { outline = O, align = "right" })
	end

	-- resets / keeps
	c:panel(IX, LIST_Y, RES_W, LIST_H, Overlay.TILE)
	c:text("RESETS", IX + 6, LIST_Y + 4, RESETC, { outline = O })
	local colW = floor((RES_W - 12) / 2)
	for i, e in RESETS do
		local col, row = (i - 1) % 2, (i - 1) // 2
		drawIconText(c, e[1], e[2], IX + 6 + col * colW, LIST_Y + 19 + row * 14, WHITE)
	end
	c:panel(KEEP_X, LIST_Y, KEEP_W, LIST_H, Overlay.TILE)
	c:text("KEEPS", KEEP_X + 6, LIST_Y + 4, KEEPC, { outline = O })
	local kw = floor((KEEP_W - 12) / 2)
	for i, e in KEEPS do
		local col, row = (i - 1) // 3, (i - 1) % 3
		drawIconText(c, e[1], e[2], KEEP_X + 6 + col * kw, LIST_Y + 19 + row * 14, WHITE)
	end

	-- big button
	local armed = self.armT > 0
	local bx = BTN_X
	if self.denyT > 0 then bx += floor(sin(self.denyT * 60) * 3) end
	local held = self:held("rebirth")
	local hover = self.hover == "rebirth"
	local pulse = (sin(t * (armed and 12 or 5)) + 1) / 2
	local col, label, tcol
	if armed then
		col, label = mix(hex(0xC0302A), WHITE, pulse * 0.12), "SURE?"
	elseif ready then
		col, label = mix(PURPLE_D, WHITE, pulse * 0.12), "REBIRTH"
	else
		col, label, tcol = GREY, "REBIRTH", DIM
	end
	if ready or armed then
		c:frame(bx - 2, BTN_Y - 2, BTN_W + 4, BTN_H + 4, mix(armed and RESETC or GOLD, WHITE, pulse * 0.5))
	end
	c:button("", bx, BTN_Y, BTN_W, BTN_H, col, hover and (ready or armed), held and (ready or armed))
	local dy = (held and (ready or armed)) and 1 or 0
	local ty = BTN_Y + dy + floor((BTN_H - 11) / 2)
	if armed then
		c:text(label, bx + floor(BTN_W / 2), ty, WHITE, { outline = O, align = "center" })
	else
		local iw = ic.w + 5 + Canvas.textWidth(label)
		local lx = bx + floor((BTN_W - iw) / 2)
		c:blit(ic, lx, BTN_Y + dy + floor((BTN_H - 2 - ic.h) / 2))
		c:text(label, lx + ic.w + 5, ty, tcol or WHITE, { outline = O })
	end

	-- hint line under the button
	local hint, hcol
	if armed then
		hint, hcol = "PRESS AGAIN TO REBIRTH (" .. math.ceil(self.armT) .. ")", RESETC
	elseif ready then
		hint, hcol = "PRESS TWICE TO CONFIRM", PALE
	else
		hint, hcol = "BEAT BIG " .. string.upper(boss and boss.name or "?") .. " FIRST", DIM
	end
	c:text(hint, PX + floor(PW / 2), HINT_Y, hcol, { outline = O, align = "center", small = true })
	self.fx:draw(c)
end

return Rebirth
