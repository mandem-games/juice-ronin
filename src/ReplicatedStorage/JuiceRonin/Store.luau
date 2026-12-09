--!native
-- STORE overlay (Robux): tabs BOOSTS / PASSES / SKINS (+ slot sub-tabs), scrollable tile grid, price buttons with
-- the robux icon, OWNED / EQUIP / EQUIPPED / SOON / USE (N) states, a toast for every purchase (ctx.lastGrant).
-- Built on Overlay (tap = press + release on the same target; pad cursor + ButtonA; ButtonB / Esc closes).
--   local store = Store.new(ctx, host)    host = { canUse = fn(key) -> ok, reason?, use = fn(key) } or nil
--   store:openTab("boosts" | "passes" | "skins", focusKey?, slot?)
--   store:poll(dt)   every frame from the host, open or not (toasts, auto-equip of a bought skin)
--   store:update(dt, input) -> consumed (only while open), store:draw(canvas), store:drawToast(canvas, cx, y)
-- Tokens (crate, squeeze, peg_* = special lanterns) are used through the host: USE (N) when owned, else buy -> used on arrival.
local Canvas = require(script.Parent.Canvas)
local Art = require(script.Parent.Art)
local Funnels = require(script.Parent.Funnels)
local Font = require(script.Parent.Font)
local Premium = require(script.Parent.Premium)
local Overlay = require(script.Parent.Overlay)

local Store = Overlay.extend()

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix, rgb = Canvas.hex, Canvas.mix, Canvas.rgb
local floor, max, min, abs, sin = math.floor, math.max, math.min, math.abs, math.sin
local GOLD, DIM = Overlay.GOLD, Overlay.DIM
local PALE = hex(0xFFF2A0)
local DESC = hex(0xF0E2C4)
local BUY = hex(0x3E8A3A)
local OWNED = hex(0x2E6A2C)
local SOON = hex(0x5A4A40)
local USE = hex(0xF58A3A)
local CLUB = hex(0xB04AD8)
local ACTIVE = hex(0x6CE0FF)

------------------------------------------------------------------ layout
local PX, PY, PW, PH = 14, 18, 452, 248
local TAB_Y, TAB_H, TAB_W = PY + 30, 22, 92
local SLOT_Y, SLOT_H = TAB_Y + 28, 20
local CX0, CX1 = PX + 8, PX + PW - 15 -- content x range (scrollbar right of it)
local CW = CX1 - CX0 + 1
local CY1 = PY + PH - 7
local BAR_X = PX + PW - 11
local GAP = 6
local TW3 = floor((CW - GAP * 2) / 3) -- boost / pass tile
local TH3 = 82
local TW4 = floor((CW - GAP * 3) / 4) -- skin tile
local TH4 = 92
local CLUB_H = 62
local BTN_H = 20

local TABS = { { "boosts", "BOOSTS" }, { "passes", "PASSES" }, { "skins", "SKINS" } }
local SLOTS = { "samurai", "sword", "juice", "bottle", "board", "wall", "frame" }
local SLOT_LABEL = { board = "STREET" } -- tab text when it differs from the slot id (board = juice stand street theme)
local BOOST_KEYS = {
	"boost_coins", "boost_seeds", "boost_lucky",
	"seeds10", "seeds50", "seeds200",
	"coins", "crate", "squeeze",
	"peg_dup", "peg_ref", "peg_bomb",
}
local PASS_KEYS = { "x2coins", "vip", "autohunt", "nightshift", "luckybin", "fast", "spout", "twin", "dragon", "star", "reroll_pass", "vendor" }
-- passes not listed above still show up (sorted) so a new catalog entry is never hidden
do
	local seen = {}
	for _, k in PASS_KEYS do seen[k] = true end
	local extra = {}
	for k in Premium.Passes do
		if not seen[k] then table.insert(extra, k) end
	end
	table.sort(extra)
	for _, k in extra do table.insert(PASS_KEYS, k) end
end

------------------------------------------------------------------ small sprites (used until Art has its own)
local function makeSprite(rows: { string }, pal)
	local h, w = #rows, #rows[1]
	local px = buffer.create(w * h * 4)
	for y = 1, h do
		for x = 1, w do
			local c = pal[string.sub(rows[y], x, x)]
			if c then buffer.writeu32(px, ((y - 1) * w + (x - 1)) * 4, c) end
		end
	end
	return { w = w, h = h, px = px }
end
local ROBUX_FALLBACK = makeSprite({
	"..#####..",
	".#wwwww#.",
	"#ww###ww#",
	"#w#www#w#",
	"#w#www#w#",
	"#w#www#w#",
	"#ww###ww#",
	".#wwwww#.",
	"..#####..",
}, { ["#"] = O, w = hex(0xE8F4D8) })
local CLOVER = makeSprite({
	".##.##.",
	"#gg#gg#",
	"#ggggg#",
	".#gLg#.",
	"#ggggg#",
	"#gg#gg#",
	".##.##.",
}, { ["#"] = O, g = hex(0x4CC85A), L = hex(0xC8FFB0) })
local CROWN = makeSprite({
	"#.#.#.#",
	"#y#y#y#",
	"#yyyyy#",
	"#yyyyy#",
	"#######",
}, { ["#"] = O, y = hex(0xFFD23A) })
Store.CLOVER, Store.CROWN = CLOVER, CROWN

function Store.robuxIcon()
	if Art.has("robux") then return Art.get("robux") end
	return ROBUX_FALLBACK
end

-- product / pass icon with fallbacks (never asks Art for a sprite it does not have: no magenta checker)
local KIND_FALLBACK = { seeds = "seed", coins = "coin", boost = "icon_clock", token = "icon_bottle", skin = "star_icon" }
function Store.icon(item, kind: string?)
	local name = item and item.icon
	if name then
		if Art.has(name) then return Art.get(name) end
		if Art.has("icon_" .. name) then return Art.get("icon_" .. name) end
	end
	local fb = KIND_FALLBACK[kind or (item and item.kind) or ""] or "star_icon"
	if Art.has(fb) then return Art.get(fb) end
	return ROBUX_FALLBACK
end

-- "Double coins for 15 minutes." -> upper case, multipliers keep the small x ("x2")
local function upper(s: string): string
	return (string.gsub(string.upper(s), "X(%d)", "x%1"))
end
Store.upper = upper

local function fmtClock(sec: number): string
	sec = max(0, floor(sec))
	if sec >= 3600 then return string.format("%d:%02d:%02d", sec // 3600, (sec // 60) % 60, sec % 60) end
	return string.format("%d:%02d", sec // 60, sec % 60)
end
Store.fmtClock = fmtClock

function Store.skinName(slot: string, id: string): string
	if id == "default" then return "CLASSIC" end
	local n = Premium.CosmeticNames[slot]
	return (n and n[id]) or string.upper(id)
end

-- toast text for a ctx.lastGrant
function Store.grantText(g): string?
	if type(g) ~= "table" or not g.key then return nil end
	local kind, item = Premium.find(g.key)
	if not item then return nil end
	if kind == "pass" then return upper(item.name) .. " UNLOCKED!" end
	if kind == "sub" then return "WELCOME TO " .. item.name .. "!" end
	if item.kind == "seeds" then return "+" .. tostring(g.seeds or item.amount) .. " SEEDS!" end
	if item.kind == "coins" then
		if g.coins then return "+" .. Font.num(g.coins) .. " COINS!" end
		return "COINS ADDED!"
	end
	if item.kind == "boost" then
		local n = string.gsub(item.name, "%s*%d+M$", "")
		return upper(n) .. " ACTIVE!"
	end
	if item.kind == "skin" then return upper(item.name) .. " UNLOCKED!" end
	return "+" .. tostring(item.amount or 1) .. " " .. upper(item.name) .. "!"
end

------------------------------------------------------------------ object
function Store.new(ctx, host)
	local self = Overlay.new(Store, ctx, PX, PY, PW, PH, "STORE")
	self.host = host
	self.tab = "boosts"
	self.slot = "samurai"
	self.scroll = 0
	self.maxScroll = 0
	self.soon = {}
	self.pending = nil -- token key bought from a tile: used as soon as it arrives
	self.pendingAt = 0
	self.focus = nil
	self.focusT = 0
	self.drag = nil
	self.deny = nil
	self.denyT = 0
	self.toast = nil
	self.seenGrant = ctx.lastGrant
	self.tiles = {}
	self.statics = {}
	return self
end

function Store:openTab(tab: string?, focusKey: string?, slot: string?)
	self.tab = tab or self.tab
	if slot then self.slot = slot end
	self.scroll = 0
	self.focus, self.focusT = focusKey, focusKey and 2 or 0
	self.pending = nil
	if not self.open then Funnels.step(self.ctx, "Store", 1) end
	self:show() -- plays "open"
	if focusKey then
		self:layout()
		for _, t in self.tiles do
			if t.key == focusKey then
				local viewH = CY1 - self:contentTop()
				if t.y + t.h > self.scroll + viewH then self.scroll = min(self.maxScroll, t.y + t.h - viewH) end
				break
			end
		end
	end
end

function Store:close()
	Overlay.close(self)
	self.pending = nil
	self.drag = nil
end

function Store:contentTop(): number
	if self.tab == "skins" then return SLOT_Y + SLOT_H + 6 end
	return TAB_Y + TAB_H + 6
end

------------------------------------------------------------------ state of one item
-- returns state, label: buy | owned | soon | use | nouse | equip | equipped | active (boost running, buy = +15 MIN)
function Store:itemState(key: string)
	local ctx = self.ctx
	local kind, item = Premium.find(key)
	if not item then return "soon" end
	local pr = ctx.premium or {}
	if kind == "pass" then
		if ctx.has and ctx.has(key) then return "owned" end
	elseif kind == "sub" then
		if ctx.has and ctx.has("club") then return "owned" end
	elseif item.kind == "skin" then
		if (pr.owned or {})[key] then
			if ctx.cosmetic and ctx.cosmetic(item.slot) == item.skin then return "equipped" end
			return "equip"
		end
	elseif item.kind == "token" then
		local n = (pr.tokens or {})[key] or 0
		local ok, why = self:canUse(key)
		if n > 0 then
			if ok then return "use", "USE (" .. n .. ")" end
			return "nouse", why or "AT STAND"
		end
		if not ok then return "nouse", why or "AT STAND" end
	end
	if self.soon[key] or (ctx.canBuy and not ctx.canBuy(key)) then return "soon" end
	if self.pending == key then return "wait" end
	if kind == "product" and item.kind == "boost" and ctx.boostLeft and ctx.boostLeft(key) > 0 then return "active" end
	return "buy"
end

function Store:canUse(key: string): (boolean, string?)
	local h = self.host
	if not (h and h.canUse) then return false, "AT STAND" end
	return h.canUse(key)
end

------------------------------------------------------------------ layout (content coords: y from 0 = top of the view)
function Store:layout()
	local tiles = self.tiles
	table.clear(tiles)
	local y = 0
	if self.tab == "boosts" then
		for i, key in BOOST_KEYS do
			local c, r = (i - 1) % 3, (i - 1) // 3
			table.insert(tiles, { key = key, x = c * (TW3 + GAP), y = r * (TH3 + GAP), w = TW3, h = TH3 })
		end
		y = ((#BOOST_KEYS + 2) // 3) * (TH3 + GAP) - GAP
	elseif self.tab == "passes" then
		table.insert(tiles, { key = "club", x = 0, y = 0, w = CW, h = CLUB_H, club = true })
		local y0 = CLUB_H + GAP
		for i, key in PASS_KEYS do
			local c, r = (i - 1) % 3, (i - 1) // 3
			table.insert(tiles, { key = key, x = c * (TW3 + GAP), y = y0 + r * (TH3 + GAP), w = TW3, h = TH3 })
		end
		y = y0 + ((#PASS_KEYS + 2) // 3) * (TH3 + GAP) - GAP
	else
		local list = Premium.Cosmetics[self.slot] or {}
		for i, id in list do
			local c, r = (i - 1) % 4, (i - 1) // 4
			local key = id == "default" and ("default:" .. self.slot) or ("skin_" .. self.slot .. "_" .. id)
			table.insert(tiles, { key = key, skin = id, x = c * (TW4 + GAP), y = r * (TH4 + GAP), w = TW4, h = TH4 })
		end
		y = ((#list + 3) // 4) * (TH4 + GAP) - GAP
	end
	local viewH = CY1 - self:contentTop()
	self.maxScroll = max(0, y - viewH)
	self.scroll = math.clamp(self.scroll, 0, self.maxScroll)
	return tiles
end

-- the price / state button of a tile (content coords)
local function btnRect(t): (number, number, number, number)
	if t.club then return t.x + t.w - 132, t.y + floor((t.h - 24) / 2), 124, 24 end
	return t.x + 4, t.y + t.h - BTN_H - 4, t.w - 8, BTN_H
end

function Store:statics_()
	local list = self.statics
	table.clear(list)
	local x = PX + 8
	for _, tb in TABS do
		table.insert(list, { id = "tab:" .. tb[1], label = tb[2], x = x, y = TAB_Y, w = TAB_W, h = TAB_H, sel = self.tab == tb[1] })
		x += TAB_W + 4
	end
	if self.tab == "skins" then
		x = PX + 8
		for _, s in SLOTS do
			local label = SLOT_LABEL[s] or string.upper(s)
			local w = Canvas.textWidth(label) + 12
			table.insert(list, { id = "slot:" .. s, label = label, x = x, y = SLOT_Y, w = w, h = SLOT_H, sel = self.slot == s, small = true })
			x += w + 3
		end
	end
	return list
end

function Store:hitTest(x: number, y: number)
	for _, s in self:statics_() do
		if Overlay.inside(x, y, s.x, s.y, s.w, s.h) then return s.id end
	end
	local top = self:contentTop()
	if y < top or y > CY1 or x < CX0 or x > CX1 then return nil end
	local cy = y - top + self.scroll
	local cx = x - CX0
	for _, t in self:layout() do
		local bx, by, bw, bh = btnRect(t)
		-- the whole tile is a target on touch (bigger), the button on mouse/pad too
		if Overlay.inside(cx, cy, t.x, t.y, t.w, t.h) then
			local st = self:itemState(t.key)
			if t.skin then
				if t.skin == "default" then st = (self.ctx.cosmetic and self.ctx.cosmetic(self.slot) == "default") and "equipped" or "equip" end
			end
			if st == "owned" or st == "equipped" or st == "soon" or st == "nouse" or st == "wait" then return nil end
			if Overlay.inside(cx, cy, bx, by, bw, bh) or self.ctx.input.touch then return "item:" .. t.key end
			return nil
		end
	end
	return nil
end

function Store:activate(id: string)
	local ctx = self.ctx
	local what, arg = string.match(id, "^(%a+):(.+)$")
	if what == "tab" then
		if self.tab ~= arg then
			self.tab, self.scroll = arg, 0
			ctx.sfx("tab")
		end
	elseif what == "slot" then
		if self.slot ~= arg then
			self.slot, self.scroll = arg, 0
			ctx.sfx("tab")
		end
	elseif what == "item" then
		self:press(arg)
	end
end

function Store:equip(slot: string, id: string)
	local d = self.ctx.data
	d.cosmetics = d.cosmetics or {}
	d.cosmetics[slot] = id
	self.ctx.save()
	self.ctx.sfx("pick")
	self.popKey, self.popT = (id == "default") and ("default:" .. slot) or ("skin_" .. slot .. "_" .. id), 0.25
end

function Store:press(key: string)
	local ctx = self.ctx
	local dslot = string.match(key, "^default:(%a+)$")
	if dslot then
		self:equip(dslot, "default")
		return
	end
	local state = self:itemState(key)
	local kind, item = Premium.find(key)
	if state == "equip" then
		self:equip(item.slot, item.skin)
		return
	end
	if state == "use" then
		self:useNow(key)
		return
	end
	if state ~= "buy" and state ~= "active" then return end
	local res = ctx.buy(key)
	if res == "soon" then
		self.soon[key] = true
		self.deny, self.denyT = key, 0.3
		ctx.sfx("deny")
		return
	end
	ctx.sfx("buy") -- the purchase prompt opens
	Funnels.step(ctx, "Store", 2)
	if kind == "product" and item.kind == "token" then
		self.pending, self.pendingAt = key, self.t
	end
end

function Store:useNow(key: string)
	local ctx = self.ctx
	local ok = self:canUse(key)
	if not ok then
		self.deny, self.denyT = key, 0.3
		ctx.sfx("deny")
		return
	end
	if ctx.useToken(key) then
		self:close()
		self.host.use(key)
	end
end

------------------------------------------------------------------ per frame
function Store:poll(dt: number)
	local ctx = self.ctx
	if self.toast then
		self.toast.t -= dt
		if self.toast.t <= 0 then self.toast = nil end
	end
	local g = ctx.lastGrant
	if g ~= nil and g ~= self.seenGrant then
		self.seenGrant = g
		local text = Store.grantText(g)
		if g.key == self.pending then text = nil end -- bought to use right now: the host shows its own toast
		if text then
			self.toast = { text = text, t = 2.4, life = 2.4 }
			ctx.sfx("claim")
		end
		-- a freshly bought skin is put on right away
		local kind, item = Premium.find(g.key or "")
		if kind == "product" and item.kind == "skin" then
			local d = ctx.data
			d.cosmetics = d.cosmetics or {}
			d.cosmetics[item.slot] = item.skin
			ctx.save()
		end
	end
end

-- scroll list area for the gamepad focus (Shop:padNav): a move off its end scrolls the list
function Store:padList(): (number, number, number, number)
	return CX0, self:contentTop(), CX1, CY1
end

function Store:tick(dt: number, input)
	-- gamepad: LB / RB switch tabs
	local kL, kR = input.keys[Enum.KeyCode.ButtonL1], input.keys[Enum.KeyCode.ButtonR1]
	if (kL or kR) and not self.fresh then
		local cur = 1
		for i, tb in TABS do if tb[1] == self.tab then cur = i end end
		local nxt = (cur - 1 + (kR and 1 or -1)) % #TABS + 1
		self:activate("tab:" .. TABS[nxt][1])
	end
	if self.focusT > 0 then self.focusT = max(0, self.focusT - dt) end
	if self.denyT > 0 then self.denyT = max(0, self.denyT - dt) end
	if self.popT and self.popT > 0 then self.popT = max(0, self.popT - dt) end
	-- token bought from a tile: use it the moment it arrives
	local p = self.pending
	if p then
		local n = ((self.ctx.premium or {}).tokens or {})[p] or 0
		if n > 0 then
			self.pending = nil
			self:useNow(p)
			return
		elseif self.t - self.pendingAt > 90 then
			self.pending = nil
		end
	end
	self:layout()
	local top = self:contentTop()
	local inView = input.x >= CX0 and input.x <= BAR_X + 6 and input.y >= top and input.y <= CY1
	-- wheel
	if input.wheel ~= 0 and inView then self.scroll -= input.wheel * 24 end
	-- drag to scroll (finger / mouse / pad cursor with A held); a drag cancels the tap
	if input.pressed and inView and not self.fresh then
		self.drag = { y0 = input.y, s0 = self.scroll, moved = false }
	end
	local d = self.drag
	if d then
		if input.down then
			local dy = input.y - d.y0
			if not d.moved and abs(dy) > 4 then d.moved = true end
			if d.moved then
				self.scroll = d.s0 - dy
				self.pressedId = nil
			end
		else
			if d.moved then self.pressedId = nil end
			self.drag = nil
		end
	end
	-- gamepad: the cursor near the top / bottom edge of the list scrolls it
	if input.device == "pad" and not input.padNav and input.x >= CX0 and input.x <= BAR_X + 6 and not self.drag then
		if input.y >= top - 6 and input.y < top + 14 then self.scroll -= 160 * dt end
		if input.y > CY1 - 14 and input.y <= CY1 + 6 then self.scroll += 160 * dt end
	end
	self.scroll = math.clamp(self.scroll, 0, self.maxScroll)
end

------------------------------------------------------------------ drawing
local function centerIconText(c, icon, str: string, cx: number, y: number, color: number)
	local tw = Canvas.textWidth(str)
	local w = (icon and (icon.w + 3) or 0) + tw
	local x = floor(cx - w / 2)
	if icon then
		c:blit(icon, x, y + floor((9 - icon.h) / 2))
		x += icon.w + 3
	end
	c:text(str, x, y, color, { outline = O })
end

-- price / state button
function Store:drawButton(c, key: string, state: string, label: string?, x: number, y: number, w: number, h: number, id: string)
	local hover, held = self.hover == id, self:held(id)
	local dy = held and 1 or 0
	local kind, item = Premium.find(key)
	local body, text, icon, col = BUY, nil, nil, WHITE
	if state == "owned" then
		body, text, col = OWNED, (kind == "sub") and "ACTIVE" or "OWNED", hex(0xB8F0A0)
	elseif state == "equipped" then
		body, text, col = Overlay.SELECT, "EQUIPPED", GOLD
	elseif state == "equip" then
		body, text = Overlay.WOOD, "EQUIP"
	elseif state == "soon" then
		body, text, col = SOON, "SOON", DIM
	elseif state == "use" then
		body, text = USE, label
	elseif state == "nouse" then
		body, text, col = SOON, label, DIM
	elseif state == "wait" then
		body, text = SOON, "..."
	else
		-- price
		if kind == "sub" then
			text = item.price or (item.robux and tostring(item.robux)) or "?"
			if not item.price and item.robux then icon = Store.robuxIcon() end
		else
			icon = Store.robuxIcon()
			text = tostring(item and item.robux or "?")
			if state == "active" then text = "+15 MIN  " end
		end
	end
	if self.deny == key and self.denyT > 0 then body = Overlay.RED end
	local interactive = state == "buy" or state == "active" or state == "equip" or state == "use"
	if interactive and hover then body = mix(body, WHITE, 0.18) end
	if not held then c:rect(x + 1, y + h, w - 2, 1, O) end
	c:panel(x, y + dy, w, h, body)
	local ty = y + dy + floor((h - Font.HEIGHT - 2) / 2)
	if state == "active" then
		-- "+15 MIN  [R] 35"
		local r = Store.robuxIcon()
		local price = tostring(item.robux)
		local tw = Canvas.textWidth(text :: string) + r.w + 3 + Canvas.textWidth(price)
		local tx = x + floor((w - tw) / 2)
		tx += c:text(text :: string, tx, ty, WHITE, { outline = O })
		c:blit(r, tx, ty + floor((9 - r.h) / 2))
		c:text(price, tx + r.w + 3, ty, WHITE, { outline = O })
	else
		centerIconText(c, icon, text or "", x + floor(w / 2), ty, col)
	end
end

function Store:drawTile(c, t, sx: number, sy: number)
	local ctx = self.ctx
	local key = t.key
	local kind, item = Premium.find(key)
	if not item then return end
	local state, label = self:itemState(key)
	local id = "item:" .. key
	local x, y, w, h = sx, sy, t.w, t.h
	local hover = self.hover == id
	local body = hover and mix(Overlay.TILE, WHITE, 0.06) or Overlay.TILE
	if state == "owned" then body = mix(Overlay.TILE, hex(0x3E6A2E), 0.35) end
	c:panel(x, y, w, h, body)
	-- icon box
	local box = mix(body, O, 0.35)
	c:rect(x + 4, y + 4, 30, 30, box)
	local icon = Store.icon(item, kind == "pass" and "pass" or item.kind)
	local sc = (icon.w <= 14 and icon.h <= 14) and 2 or 1
	c:blit(icon, x + 19, y + 19, { center = true, scale = sc })
	-- name (big, up to 2 lines) then the description (small) beside / under the icon
	local nameLines = Canvas.wrap(upper(item.name), w - 42)
	local ny = y + 5
	for i = 1, min(2, #nameLines) do
		c:text(nameLines[i], x + 38, ny, state == "owned" and hex(0xB8F0A0) or WHITE, { outline = O })
		ny += 12
	end
	-- description: one column beside the icon, small font, 10px pitch, down to the button
	local by = y + h - BTN_H - 4
	local ly = ny + 1
	for _, l in Canvas.wrap(upper(item.desc or ""), w - 42) do
		if ly + 7 > by - 2 then break end
		c:text(l, x + 38, ly, DESC, { small = true })
		ly += 10
	end
	-- badges on the icon: boost time left / tokens owned
	if kind == "product" and item.kind == "boost" and ctx.boostLeft then
		local left = ctx.boostLeft(key)
		if left > 0 then
			local s = fmtClock(left)
			c:text(s, x + 19, y + 26, GOLD, { small = true, outline = O, align = "center" })
		end
	end
	local n = ((ctx.premium or {}).tokens or {})[key] or 0
	if kind == "product" and item.kind == "token" and n > 0 then
		local s = "x" .. n
		c:text(s, x + 33, y + 26, WHITE, { small = true, outline = O, align = "right" })
	end
	-- frame: active boost (cyan), owned (green), focus pulse (gold)
	if state == "active" then
		c:frame(x - 1, y - 1, w + 2, h + 2, mix(ACTIVE, WHITE, (sin(self.t * 5) + 1) * 0.2))
	elseif state == "owned" then
		c:frame(x - 1, y - 1, w + 2, h + 2, hex(0x5CC84A))
	end
	if self.focus == key and self.focusT > 0 and floor(self.focusT * 6) % 2 == 0 then
		c:frame(x - 2, y - 2, w + 4, h + 4, GOLD)
	end
	local bx, byy, bw, bh = btnRect(t)
	self:drawButton(c, key, state, label, sx + (bx - t.x), sy + (byy - t.y), bw, bh, id)
end

function Store:drawClub(c, t, sx: number, sy: number)
	local ctx = self.ctx
	local item = Premium.Subscription
	local state = self:itemState("club")
	local x, y, w, h = sx, sy, t.w, t.h
	local body = mix(Overlay.TILE, CLUB, 0.35)
	c:panel(x, y, w, h, body)
	-- shimmering edge
	local k = (sin(self.t * 3) + 1) / 2
	c:frame(x - 1, y - 1, w + 2, h + 2, mix(CLUB, GOLD, k * 0.6))
	c:rect(x + 4, y + 4, 54, h - 8, mix(body, O, 0.35))
	local icon = Store.icon(item, "pass")
	local sc = (icon.w <= 16 and icon.h <= 16) and 3 or ((icon.w <= 26 and icon.h <= 26) and 2 or 1)
	c:blit(icon, x + 31, y + floor(h / 2), { center = true, scale = sc })
	local nx = x + 64
	c:text(item.name, nx, y + 5, GOLD, { outline = O, scale = 2 })
	c:text("MONTHLY", nx + Canvas.textWidth(item.name, 2) + 8, y + 10, hex(0xE8C8FF), { outline = O, small = true })
	local bx = select(1, btnRect(t))
	local lines = Canvas.wrap(upper(item.desc or ""), (x + (bx - t.x)) - nx - 8)
	for i = 1, min(3, #lines) do
		c:text(lines[i], nx, y + 26 + (i - 1) * 10, DESC, { small = true })
	end
	if self.focus == "club" and self.focusT > 0 and floor(self.focusT * 6) % 2 == 0 then
		c:frame(x - 2, y - 2, w + 4, h + 4, GOLD)
	end
	local _ = ctx
	local bx2, by2, bw, bh = btnRect(t)
	self:drawButton(c, "club", state, nil, sx + (bx2 - t.x), sy + (by2 - t.y), bw, bh, "item:club")
end

function Store:skinPreview(slot: string, id: string)
	if Art.skinPreview then
		local ok, s = pcall(Art.skinPreview, slot, id)
		if ok and s then return s end
	end
	if slot == "bottle" then
		if Art.bottleSkin then
			local ok, s = pcall(Art.bottleSkin, 0xE8483A, id)
			if ok and s then return s end
		end
		return Art.bottle(0xE8483A)
	end
	if slot == "samurai" and Art.samurai then
		local ok, s = pcall(Art.samurai, "samurai_idle", id)
		if ok and s then return s end
	end
	if Art.has("skin_" .. slot .. "_" .. id) then return Art.get("skin_" .. slot .. "_" .. id) end
	if slot == "samurai" then return Art.get("samurai_idle") end
	return nil
end

function Store:drawSkin(c, t, sx: number, sy: number)
	local ctx = self.ctx
	local slot, id = self.slot, t.skin
	local key = t.key
	local state
	if id == "default" then
		state = (ctx.cosmetic and ctx.cosmetic(slot) == "default") and "equipped" or "equip"
	else
		state = self:itemState(key)
	end
	local tid = "item:" .. key
	local x, y, w, h = sx, sy, t.w, t.h
	local hover = self.hover == tid
	local body = hover and mix(Overlay.TILE, WHITE, 0.06) or Overlay.TILE
	if state == "equipped" then body = mix(Overlay.TILE, GOLD, 0.15) end
	c:panel(x, y, w, h, body)
	local box = mix(body, O, 0.4)
	c:rect(x + 4, y + 4, w - 8, 44, box)
	local s = self:skinPreview(slot, id)
	if s then
		local sc = math.clamp(floor(min(40 / s.w, 40 / s.h)), 1, 3)
		local pop = (self.popKey == key and (self.popT or 0) > 0) and 1 or 0
		c:blit(s, x + floor(w / 2), y + 26 - pop, { center = true, scale = sc })
	else
		c:text("?", x + floor(w / 2), y + 21, DIM, { align = "center", outline = O, scale = 2 })
	end
	local name = Store.skinName(slot, id)
	local lines = Canvas.wrap(name, w - 6)
	local ny = y + 52
	if #lines == 1 then ny += 1 end
	c:text(lines[1], x + floor(w / 2), ny, state == "equipped" and GOLD or WHITE, { align = "center", outline = O, small = #lines > 1 })
	if #lines > 1 then c:text(lines[2], x + floor(w / 2), ny + 9, WHITE, { align = "center", outline = O, small = true }) end
	if state == "equipped" then
		c:frame(x - 1, y - 1, w + 2, h + 2, GOLD)
	end
	local bx, by, bw, bh = btnRect(t)
	self:drawButton(c, id == "default" and "default" or key, state, nil, sx + (bx - t.x), sy + (by - t.y), bw, bh, tid)
end

function Store:drawBody(c)
	local ctx = self.ctx
	local d = ctx.data
	-- wallet (right of the title)
	local coin, seed = Art.get("coin"), Art.get("seed")
	local cs, ss = Font.num(floor(d.money or 0)), tostring(d.seeds or 0)
	local rx = PX + PW - 36
	local sw = Canvas.textWidth(ss)
	c:text(ss, rx, PY + 12, hex(0xFFE08A), { outline = O, align = "right" })
	c:blit(seed, rx - sw - seed.w - 3, PY + 12)
	local x2 = rx - sw - seed.w - 12
	local cw = Canvas.textWidth(cs)
	c:text(cs, x2, PY + 12, PALE, { outline = O, align = "right" })
	c:blit(coin, x2 - cw - coin.w - 3, PY + 13)
	-- tabs / slot tabs
	for _, s in self:statics_() do
		local hov, held = self.hover == s.id, self:held(s.id)
		local body = s.sel and Overlay.SELECT or Overlay.INSET
		if hov and not s.sel then body = mix(body, WHITE, 0.12) end
		local yy = s.y + ((held or s.sel) and 1 or 0)
		if not (held or s.sel) then c:rect(s.x + 1, s.y + s.h, s.w - 2, 1, O) end
		c:panel(s.x, yy, s.w, s.h, body)
		local col = s.sel and GOLD or (hov and WHITE or DIM)
		c:text(s.label, s.x + floor(s.w / 2), yy + floor((s.h - Font.HEIGHT - 2) / 2), col, { align = "center", outline = O })
	end
	-- content
	local top = self:contentTop()
	local oy = c.oy
	c:rect(CX0 - 3, top - 3, CX1 - CX0 + 7 + 9, CY1 - top + 6, Overlay.INSET)
	c:setClip(CX0 - 2, max(0, top - 2 + oy), CX1 + 2, min(Canvas.H - 1, CY1 + 2 + oy))
	for _, t in self:layout() do
		local sx, sy = CX0 + t.x, top + t.y - floor(self.scroll)
		if sy + t.h >= top - 2 and sy <= CY1 + 2 then
			if t.club then self:drawClub(c, t, sx, sy)
			elseif t.skin then self:drawSkin(c, t, sx, sy)
			else self:drawTile(c, t, sx, sy) end
		end
	end
	c:setClip()
	-- scrollbar
	if self.maxScroll > 0 then
		local viewH = CY1 - top
		local trackH = viewH
		local thumbH = max(16, floor(trackH * viewH / (viewH + self.maxScroll)))
		local ty = top + floor((trackH - thumbH) * self.scroll / self.maxScroll)
		c:rect(BAR_X, top, 4, trackH, mix(Overlay.INSET, O, 0.5))
		c:rect(BAR_X, ty, 4, thumbH, DIM)
		c:rect(BAR_X, ty, 4, 1, WHITE)
		-- "more below" arrow
		if self.scroll < self.maxScroll - 1 and floor(self.t * 2) % 2 == 0 then
			local ax, ay = floor((CX0 + CX1) / 2), CY1 - 4
			for i = 0, 3 do c:rect(ax - 3 + i, ay + i - 3, 7 - i * 2, 1, WHITE) end
		end
	end
	-- toast inside the panel (bottom)
	self:drawToast(c, PX + floor(PW / 2), CY1 - 26)
end

function Store:draw(c)
	if self.open then
		Overlay.draw(self, c)
	end
end

-- purchase toast; hosts call it when the store is closed (Shop: over the street top)
function Store:drawToast(c, cx: number, y: number)
	local tt = self.toast
	if not tt then return end
	local age = tt.life - tt.t
	local text = tt.text
	local tw = Canvas.textWidth(text) + 20
	local x = floor(cx - tw / 2)
	local yy = y
	if age < 0.15 then yy = y - floor((0.15 - age) * 80) end
	if tt.t < 0.3 and floor(tt.t * 20) % 2 == 0 then return end
	c:panel(x, yy, tw, 22, hex(0x3E6A2E))
	c:rect(x + 2, yy + 2, tw - 4, 1, hex(0x7ACC5A))
	c:text(text, x + floor(tw / 2), yy + 6, GOLD, { outline = O, align = "center" })
end

-- small price label for other modules ("[R] 35")
function Store.drawPrice(c, robux: number, x: number, y: number, color: number?)
	local r = Store.robuxIcon()
	c:blit(r, x, y + floor((9 - r.h) / 2))
	return r.w + 3 + c:text(tostring(robux), x + r.w + 3, y, color or WHITE, { outline = O })
end

local _ = rgb
local _w = W
return Store
