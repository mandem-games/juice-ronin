--!native
-- Settings overlay: two big choices for the device in use (input.device) and small rows to preset the
-- other two devices. Writes ctx.data.settings[device] = "cursor" | "move" (CONTRACT "Controls").
-- Bottom row AUDIO: SOUND ON/OFF and MUSIC ON/OFF -> ctx.data.settings.sound / .music (booleans, nil = on),
-- applied at once with ctx.setVolumes (Game.client applies the saved values on start).
-- Settings.new(ctx) -> :show(), .open, :update(dt, input) -> consumed, :draw(canvas)
-- :showFirst() = the first-launch control picker (2026-12-08, user: "сделай так чтобы игроку показывался выбор
-- управления при первом заходе игры"): title CHOOSE CONTROLS, only the two big options for this device, a short
-- panel; a pick (or closing it = keep the default) marks data.ctlAsked[device] and closes. Settings.needsAsk(ctx).
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)
local Funnels = require(script.Parent.Funnels)
local Overlay = require(script.Parent.Overlay)

local Settings = Overlay.extend()

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor = math.floor
local GOLD, DIM = Overlay.GOLD, Overlay.DIM

local DEVICES = { "pc", "touch", "pad" }
local SCHEMES = { "cursor", "move" }
local DEV_NAME = { pc = "PC", touch = "PHONE", pad = "CONSOLE" }
local DEV_ICON = { pc = "icon_pc", touch = "icon_phone", pad = "icon_pad" }
local CHOICE = {
	pc = {
		cursor = { "MOUSE", "ctl_mouse", "SAMURAI RUNS TO THE CURSOR" },
		move = { "WASD", "ctl_wasd", "WALK WITH WASD, AUTO-SLASH" },
	},
	touch = {
		cursor = { "FINGER", "ctl_finger", "SAMURAI RUNS TO YOUR FINGER" },
		move = { "JOYSTICK", "ctl_joystick", "ON-SCREEN STICK, AUTO-SLASH" },
	},
	pad = {
		cursor = { "CURSOR", "ctl_padcursor", "MOVE A CURSOR WITH THE STICK" },
		move = { "STICK", "ctl_padstick", "WALK WITH THE STICK, AUTO-SLASH" },
	},
}

-- 238 tall with the AUDIO row; PY 19 keeps the old click targets (options, device rows) where they were on screen
-- within a few pixels and leaves 13 px under the panel. The top-left corner of the panel under the phone's Roblox
-- buttons (ctx.safe ~ 100 x 48) is only frame: the title is centered, nothing clickable sits there.
local PW, PH = 340, 238
local PX, PY = floor((W - PW) / 2), 19
local OPT_W, OPT_H, OPT_GAP = 156, 96, 8
local OPT_X, OPT_Y = PX + 10, PY + 50
local ROW_H, ROW_GAP = 22, 4
local ROW_Y = OPT_Y + OPT_H + 8
local RB_W = 96
local RB_X2 = PX + PW - 10 - RB_W
local RB_X1 = RB_X2 - 4 - RB_W
local AUDIO_Y = ROW_Y + 2 * (ROW_H + ROW_GAP)
local SPEAKER = hex(0xF0E2C4)

function Settings.new(ctx)
	local self = Overlay.new(Settings, ctx, PX, PY, PW, PH, "SETTINGS")
	self.pop = 0
	self.popId = nil
	self.ids = {} -- "dev:scheme" -> rect (rebuilt each frame)
	return self
end

function Settings.needsAsk(ctx): boolean
	local d = ctx.data
	local dev = ctx.input and ctx.input.device or "pc"
	if dev ~= "touch" and dev ~= "pad" then dev = "pc" end
	return not (type(d.ctlAsked) == "table" and d.ctlAsked[dev])
end

local FIRST_PH = OPT_Y + OPT_H + 34 - PY

function Settings:showFirst()
	self.first = true
	self.title = "CHOOSE CONTROLS"
	self.ph = FIRST_PH
	self:show()
end

function Settings:markAsked()
	local d = self.ctx.data
	if type(d.ctlAsked) ~= "table" then d.ctlAsked = {} end
	d.ctlAsked[self:device()] = true
	self.ctx.save()
end

function Settings:close()
	if self.first and self.open then
		self:markAsked()
		Funnels.ob(self.ctx, "controls") -- closed without a pick: the default scheme stays, the step still counts
		self.first = false
		self.title = "SETTINGS"
		self.ph = PH
	end
	Overlay.close(self)
end

function Settings:onShow()
	if not self.first then
		self.title = "SETTINGS"
		self.ph = PH
	end
end

function Settings:device(): string
	local d = self.ctx.input and self.ctx.input.device
	if d == "touch" or d == "pad" then return d end
	return "pc"
end

-- audio toggles: nil / true = on
function Settings:audioOn(key: string): boolean
	local s = self.ctx.data.settings
	return not (s and s[key] == false)
end

function Settings:scheme(dev: string): string
	local s = self.ctx.data.settings
	local v = s and s[dev]
	if v == "cursor" or v == "move" then return v end
	return Config.defaultScheme(dev)
end

-- clickable rects for the current device: big options, then the other devices' rows
function Settings:layout(): { any }
	local ids = self.ids
	table.clear(ids)
	local dev = self:device()
	for k, sch in SCHEMES do
		table.insert(ids, { id = dev .. ":" .. sch, x = OPT_X + (k - 1) * (OPT_W + OPT_GAP), y = OPT_Y, w = OPT_W, h = OPT_H })
	end
	if self.first then return ids end -- first-launch picker: only this device's two options
	local row = 0
	for _, other in DEVICES do
		if other ~= dev then
			local y = ROW_Y + row * (ROW_H + ROW_GAP)
			table.insert(ids, { id = other .. ":cursor", x = RB_X1, y = y, w = RB_W, h = ROW_H, row = other })
			table.insert(ids, { id = other .. ":move", x = RB_X2, y = y, w = RB_W, h = ROW_H, row = other })
			row += 1
		end
	end
	table.insert(ids, { id = "audio:sound", x = RB_X1, y = AUDIO_Y, w = RB_W, h = ROW_H, audio = "sound" })
	table.insert(ids, { id = "audio:music", x = RB_X2, y = AUDIO_Y, w = RB_W, h = ROW_H, audio = "music" })
	return ids
end

function Settings:hitTest(x: number, y: number)
	for _, r in self:layout() do
		if Overlay.inside(x, y, r.x, r.y, r.w, r.h) then return r.id end
	end
	return nil
end

function Settings:activate(id)
	local dev, sch = string.match(id, "^(%a+):(%a+)$")
	if not dev then return end
	local d = self.ctx.data
	d.settings = d.settings or {}
	if dev == "audio" then
		d.settings[sch] = not self:audioOn(sch)
		local soundOn, musicOn = self:audioOn("sound"), self:audioOn("music")
		if self.ctx.setVolumes then self.ctx.setVolumes(soundOn and 1 or 0, musicOn and 1 or 0) end
		self.ctx.sfx("click") -- after the volume change: heard when sound goes on, silent when it goes off
		self.ctx.save()
		self.pop, self.popId = 0.2, id
		return
	end
	self.ctx.sfx("click")
	if d.settings[dev] ~= sch then
		d.settings[dev] = sch
		self.ctx.save()
	end
	self.pop, self.popId = 0.2, id
	if self.first then
		self.closeT = 0.3
		Funnels.ob(self.ctx, "controls")
	end -- first-launch picker: show the pick for a moment, then close
end

function Settings:tick(dt: number, _input)
	if self.pop > 0 then self.pop = math.max(0, self.pop - dt) end
	if self.closeT then
		self.closeT -= dt
		if self.closeT <= 0 then
			self.closeT = nil
			self:close()
		end
	end
end

function Settings:drawBody(c)
	local dev = self:device()
	local cur = self:scheme(dev)
	local cx = PX + floor(PW / 2)
	-- "THIS DEVICE: PC" with its icon
	local label = "THIS DEVICE: " .. DEV_NAME[dev]
	local icon = Art.get(DEV_ICON[dev])
	local lw = Canvas.textWidth(label) + icon.w + 4
	local lx = cx - floor(lw / 2)
	c:blit(icon, lx, PY + 33)
	c:text(label, lx + icon.w + 4, PY + 34, hex(0xBFE8FF), { outline = O })

	local list = self:layout()
	if self.first then
		c:text("YOU CAN CHANGE IT LATER IN SETTINGS", cx, OPT_Y + OPT_H + 10, DIM, { align = "center", outline = O, small = true })
	end
	-- AUDIO row: divider, speaker icon + label, two toggles (green = on, like the selected scheme rows)
	if not self.first then
		c:rect(PX + 10, AUDIO_Y - 3, PW - 20, 1, mix(Overlay.BODY, O, 0.45))
		local sx, sy = PX + 14, AUDIO_Y + 5
		c:rect(sx, sy + 4, 3, 5, O)
		c:rect(sx + 1, sy + 5, 2, 3, SPEAKER)
		c:rect(sx + 3, sy + 2, 2, 9, O)
		c:rect(sx + 4, sy + 1, 2, 11, O)
		c:rect(sx + 4, sy + 3, 1, 7, SPEAKER)
		c:rect(sx + 5, sy + 2, 1, 9, SPEAKER)
		c:rect(sx + 8, sy + 4, 1, 5, SPEAKER)
		c:rect(sx + 10, sy + 2, 1, 9, SPEAKER)
		c:text("AUDIO", PX + 30, AUDIO_Y + 6, WHITE, { outline = O })
		for _, r in list do
			if r.audio then
				local on = self:audioOn(r.audio)
				local label = (r.audio == "sound" and "SOUND " or "MUSIC ") .. (on and "ON" or "OFF")
				local held = self:held(r.id)
				c:button(label, r.x, r.y, r.w, r.h, on and Overlay.GREEN or Overlay.WOOD, self.hover == r.id, held or nil, on and WHITE or DIM)
			end
		end
	end
	for _, r in list do
		if r.audio then continue end
		local d2, sch = string.match(r.id, "^(%a+):(%a+)$")
		local info = CHOICE[d2][sch]
		local selected = self:scheme(d2) == sch
		local hover = self.hover == r.id
		local held = self:held(r.id)
		if not r.row then
			-- big option
			local x, y = r.x, r.y + (held and 1 or 0)
			local body = selected and Overlay.SELECT or Overlay.TILE
			if hover then body = mix(body, WHITE, 0.12) end
			if not held then c:rect(x + 1, y + OPT_H, OPT_W - 2, 1, O) end
			c:panel(x, y, OPT_W, OPT_H, body)
			c:rect(x + 5, y + 5, OPT_W - 10, 38, mix(body, O, 0.4))
			local spr = Art.get(info[2])
			c:outline(spr, x + floor(OPT_W / 2), y + 24, O, { center = true, scale = 2 })
			c:blit(spr, x + floor(OPT_W / 2), y + 24, { center = true, scale = 2 })
			c:text(info[1], x + floor(OPT_W / 2), y + 48, selected and GOLD or WHITE, { align = "center", outline = O })
			local lines = Canvas.wrap(info[3], OPT_W - 10)
			for li = 1, math.min(2, #lines) do
				c:text(lines[li], x + floor(OPT_W / 2), y + 63 + (li - 1) * 13, selected and hex(0xF0E2C4) or DIM, { align = "center", outline = O })
			end
			if selected then
				local pop = (self.popId == r.id and self.pop > 0) and floor(self.pop * 10) or 0
				c:frame(x - 2 - pop, y - 2 - pop, OPT_W + 4 + pop * 2, OPT_H + 4 + pop * 2, GOLD)
				c:frame(x - 3 - pop, y - 3 - pop, OPT_W + 6 + pop * 2, OPT_H + 6 + pop * 2, O)
				local ch = Art.get("check")
				c:blit(ch, x + OPT_W - 18, y + 7)
			end
		else
			-- small row button (other device)
			local body = selected and Overlay.GREEN or Overlay.WOOD
			c:button(info[1], r.x, r.y, r.w, r.h, body, hover, held or nil, selected and WHITE or DIM)
			if sch == "cursor" then
				-- row label: device icon + name at the left
				local ic = Art.get(DEV_ICON[d2])
				c:blit(ic, PX + 14, r.y + 5)
				c:text(DEV_NAME[d2], PX + 30, r.y + 6, WHITE, { outline = O })
			end
		end
	end
end

return Settings
