--!native
-- Skill tree overlay, drawn over the shop board area (x 92..360, y 2..268) on a dark wood board.
-- Tree.new(ctx) -> { open, update(dt, input) -> consumed, draw(canvas) }
-- Drag (mouse/finger) or wheel pans (shift + wheel: sideways). Hover / first tap shows a tooltip, click / second tap buys.
-- Nodes with `needMap` show up locked (dim tile + lock, "OPENS ON <MAP>") while data.unlocked < needMap; they pop in
-- like a normal reveal once that map opens.
local Canvas = require(script.Parent.Canvas)
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Font = require(script.Parent.Font)
local okSprites, Sprites = pcall(function() return require(script.Parent.Sprites) end)

local Tree = {}
Tree.__index = Tree

local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix, rgb = Canvas.hex, Canvas.mix, Canvas.rgb
local floor, max, min, abs, sin = math.floor, math.max, math.min, math.abs, math.sin

-- area (inclusive pixel bounds) and the node viewport under the title strip
local AX0, AY0, AX1, AY1 = 92, 2, 360, 268
local STRIP_H = 24 -- title strip height (under the board edge)
local VX0, VY0, VX1, VY1 = AX0 + 4, AY0 + 3 + STRIP_H + 1, AX1 - 4, AY1 - 4
local VCX, VCY = floor((VX0 + VX1) / 2), floor((VY0 + VY1) / 2)
-- node tile 26px (touch target), level badge (big font "12/12" = 30px) hangs under the tile:
-- 42px pitch keeps badges 6px apart sideways and leaves the connector visible between rows
local CELL_X, CELL_Y, TILE = 42, 42, 26
local FONT_H = Font.HEIGHT
local BADGE_H = FONT_H + 4 -- 1px outline + 1px pad each side
local BADGE_Y = floor(TILE / 2) - 5 -- badge top relative to the node center (just under the 12px icon)
local LINE = 14 -- line pitch of outlined big text
local DRAG_START = 3
-- "GET COINS" (opens the Robux STORE through tree.onStore, set by the Shop) when the player is short of coins
local GC_W, GC_H = 104, 24
local GC_X, GC_Y = AX1 - 6 - GC_W, AY1 - 6 - GC_H

local WOOD = hex(0x3A2418)
local WOOD_DARK = hex(0x2C1A11)
local WOOD_LIGHT = hex(0x452C1E)
local SEAM = hex(0x22130C)
local LINE_OFF = hex(0x1E110B)
local NODE_OFF = hex(0x6B5446)
local GOLD = hex(0xFFD23A)
local RED = hex(0xFF5A4A)
local PIP = hex(0x8AE65A)
local NODE_LOCK = hex(0x3E2C22)
local LOCK_TEXT = hex(0xFFB45A) -- "OPENS ON ..." in the tooltip

local BRANCH = {}
for k, v in Config.BranchColors do BRANCH[k] = hex(v) end

local CHILDREN: { [string]: { any } } = {}
local OCC: { [string]: boolean } = {}
for _, n in Config.Tree do
	OCC[n.x .. "," .. n.y] = true
	if n.parent then
		CHILDREN[n.parent] = CHILDREN[n.parent] or {}
		table.insert(CHILDREN[n.parent], n)
	end
end

local function inArea(x: number, y: number): boolean
	return x >= AX0 and x <= AX1 and y >= AY0 and y <= AY1
end

local function fmt(v: number): string
	local r = floor(v * 100 + 0.5) / 100
	if r == floor(r) then return tostring(floor(r)) end
	local s = string.format("%.2f", r):gsub("0+$", ""):gsub("%.$", "")
	return s
end

-- description with {v} = next level's value, {c} = peg tier coins
local function describe(node): string
	local d = node.desc or ""
	if node.per then
		local v = node.pct and (fmt(node.per * 100) .. "%") or fmt(node.per)
		d = d:gsub("{v}", (v:gsub("%%", "%%%%")))
	end
	if node.pegTier then
		local tier = Config.PegTiers[node.pegTier]
		d = d:gsub("{c}", tier and Font.num(tier.coins) or "?")
	end
	return d
end

-- uppercase for the pixel font, but keep the multiplier "x" (own lowercase glyph) in "x2", "+x0.5", "x(1 + 25%)"
local function upperDesc(str: string): string
	local u = (" " .. string.upper(str)):gsub("([^%a])X([%d%(])", "%1x%2")
	return u:sub(2)
end

-- sprite for a node icon: "icon_<name>"; while the art agent has not drawn it yet, the fruit sprite of that name
-- (16x16 still fits the 26 px tile), else a generic icon - never the magenta placeholder
local function real(name: string): boolean
	return okSprites and type(Sprites) == "table" and type(Sprites.sprites) == "table" and Sprites.sprites[name] ~= nil
end
local iconNames = {}
local function iconName(name: string): string
	local r = iconNames[name]
	if r then return r end
	r = "icon_" .. name
	if okSprites and not real(r) then
		local f = Config.FruitIndex[name]
		local spr = f and f.sprite or name
		if real(spr) then r = spr elseif real("icon_star") then r = "icon_star" end
	end
	iconNames[name] = r
	return r
end
local function nodeIcon(name: string)
	return Art.get(iconName(name))
end

local dimIcons = {}
local function dimIcon(name: string)
	local s = dimIcons[name]
	if s then return s end
	local base = rgb(70, 55, 48)
	s = Art.map(iconName(name), "treedim", function(p)
		if p == O then return p end
		return mix(p, base, 0.55)
	end)
	dimIcons[name] = s
	return s
end

local lockIcons = {}
local function lockIcon(name: string)
	local s = lockIcons[name]
	if s then return s end
	local base = rgb(46, 34, 28)
	s = Art.map(iconName(name), "treelock", function(p)
		if p == O then return mix(p, base, 0.5) end
		return mix(p, base, 0.78)
	end)
	lockIcons[name] = s
	return s
end

function Tree.new(ctx)
	local self = setmetatable({ ctx = ctx }, Tree)
	self.open = false
	self.fx = Fx.new()
	self.camX, self.camY = 0, 0 -- world point (root = 0,0) shown at the viewport center
	self.t = 0
	self.hover = nil -- node under the mouse
	self.selected = nil -- touch: node tapped once (tooltip shown, next tap buys)
	self.press = nil -- { x, y, lx, ly, drag }
	self.anim = {} -- [id] = { pop = t, shake = t, reveal = t }
	self.visible = {}
	self.lockedSet = {} -- [id] = true while the node waits for its map (needMap)
	self.wasOpen = false
	return self
end

function Tree:level(id: string): number
	return self.ctx.data.tree[id] or 0
end

-- needMap node whose map is not open yet (shown with a lock, can't be bought)
function Tree:isLocked(node): boolean
	local need = node.needMap
	if not need then return false end
	return (self.ctx.data.unlocked or 1) < need and self:level(node.id) == 0
end

function Tree:isVisible(node): boolean
	if self:level(node.id) > 0 or not node.parent then return true end
	return self:level(node.parent) >= (node.parentLevel or 1)
end

-- refresh visible set; nodes that just appeared get a pop-in
function Tree:refresh(animate: boolean)
	local vis, locked = self.visible, self.lockedSet
	for _, n in Config.Tree do
		local v = self:isVisible(n)
		local l = v and self:isLocked(n) or false
		-- a new node, or a locked one whose map just opened, pops in
		if v and animate and (not vis[n.id] or (locked[n.id] and not l)) then
			local a = self.anim[n.id] or {}
			a.reveal = 0.35
			self.anim[n.id] = a
		end
		vis[n.id] = v
		locked[n.id] = l or nil
	end
end

function Tree:bounds(): (number, number, number, number)
	local x0, y0, x1, y1 = 0, 0, 0, 0
	for _, n in Config.Tree do
		if self.visible[n.id] then
			x0, x1 = min(x0, n.x * CELL_X), max(x1, n.x * CELL_X)
			y0, y1 = min(y0, n.y * CELL_Y), max(y1, n.y * CELL_Y)
		end
	end
	local m = 26
	return x0 - m, y0 - m, x1 + m, y1 + BADGE_Y + BADGE_H + 8
end

function Tree:clampCam()
	local x0, y0, x1, y1 = self:bounds()
	local hw, hh = (VX1 - VX0) / 2, (VY1 - VY0) / 2
	local lox, hix = min(x0 + hw, x1 - hw), max(x0 + hw, x1 - hw)
	local loy, hiy = min(y0 + hh, y1 - hh), max(y0 + hh, y1 - hh)
	self.camX = math.clamp(self.camX, lox, hix)
	self.camY = math.clamp(self.camY, loy, hiy)
end

function Tree:screenPos(node): (number, number)
	return floor(VCX + node.x * CELL_X - self.camX), floor(VCY + node.y * CELL_Y - self.camY)
end

function Tree:nodeAt(x: number, y: number)
	if x < VX0 or x > VX1 or y < VY0 or y > VY1 then return nil end
	for _, n in Config.Tree do
		if self.visible[n.id] then
			local cx, cy = self:screenPos(n)
			-- tile plus the badge under it
			if abs(x - cx) <= TILE / 2 + 2 and y >= cy - TILE / 2 - 2 and y <= cy + BADGE_Y + BADGE_H then return n end
		end
	end
	return nil
end

------------------------------------------------------------------ gamepad focus (Shop:padNav / PadNav.luau)
local NODE_BY_ID = {}
for _, n in Config.Tree do NODE_BY_ID[n.id] = n end

-- where the focus starts when the tree opens: the root node (the camera is reset to it on open)
function Tree:padHome(): (number, number)
	for _, n in Config.Tree do
		if not n.parent then return self:screenPos(n) end
	end
	return VCX, VCY
end

-- every revealed node is a target (group "tree"); nodes outside the viewport are `off`: only reachable from
-- another node, and the camera then follows (padFollow). Plus GET COINS while it shows.
function Tree:padTargets(nav)
	for _, n in Config.Tree do
		if self.visible[n.id] then
			local cx, cy = self:screenPos(n)
			local off = cx < VX0 or cx > VX1 or cy < VY0 or cy > VY1
			-- "node:<id>": node ids like "hunt" / "rebirth" / "night" would clash with the shop's own buttons
			nav:add("node:" .. n.id, cx - TILE / 2, cy - TILE / 2, TILE, TILE, "tree", nil, nil, off)
		end
	end
	if self:showGetCoins() then nav:add("getcoins", GC_X, GC_Y, GC_W, GC_H) end
end

-- pan so the focused node sits inside the viewport (with room for its badge); returns its new press point
function Tree:padFollow(id): (number?, number?)
	local n = type(id) == "string" and NODE_BY_ID[string.sub(id, 6)] or nil
	if not n then return nil, nil end
	local cx, cy = self:screenPos(n)
	local mx, myTop, myBot = 30, 26, 40
	if cx < VX0 + mx then self.camX -= VX0 + mx - cx elseif cx > VX1 - mx then self.camX += cx - (VX1 - mx) end
	if cy < VY0 + myTop then self.camY -= VY0 + myTop - cy elseif cy > VY1 - myBot then self.camY += cy - (VY1 - myBot) end
	self:clampCam()
	return self:screenPos(n)
end

function Tree:tryBuy(node)
	local ctx = self.ctx
	local data = ctx.data
	local lv = self:level(node.id)
	local a = self.anim[node.id] or {}
	self.anim[node.id] = a
	if lv >= node.max or self.lockedSet[node.id] then
		a.shake = 0.25
		ctx.sfx("deny")
		return
	end
	local cost = Config.nodeCost(node, lv)
	if (data.money or 0) < cost then
		a.shake = 0.3
		self.shortT = 5
		ctx.sfx("deny")
		return
	end
	data.money -= cost
	data.tree[node.id] = lv + 1
	ctx.sfx("upgrade")
	a.pop = 0.35
	local cx, cy = self:screenPos(node)
	local col = BRANCH[node.branch] or WHITE
	self.fx:burst(cx, cy, col, 22, 80)
	self.fx:burst(cx, cy, WHITE, 6, 50)
	self.fx:ring(cx, cy, 8, 20, col, 0.3)
	self.fx:number(cx, cy - 12, "-" .. Font.num(cost), GOLD)
	self:refresh(true)
	if ctx.onTreeBuy then ctx.onTreeBuy(node, lv + 1) end
	ctx.save(true)
end

function Tree:showGetCoins(): boolean
	if (tonumber(self.ctx.data.tut) or 99) < 99 then return false end -- no store links in the first-session tutorial
	if not self.onStore then return false end
	if self.shortT then return true end
	local tip = self.hover or self.selected
	if tip and not self.lockedSet[tip.id] then
		local lv = self:level(tip.id)
		if lv < tip.max and (self.ctx.data.money or 0) < Config.nodeCost(tip, lv) then return true end
	end
	return false
end

function Tree:update(dt, input): boolean
	if not self.open then
		self.wasOpen = false
		self.press = nil
		return false
	end
	self.t += dt
	if not self.wasOpen then
		self.wasOpen = true
		self:refresh(false)
		self.camX, self.camY = 0, 0
		self:clampCam()
		self.selected = nil
		self.press = nil
		self.hover = nil
	end
	-- animations
	for id, a in self.anim do
		if a.pop then a.pop -= dt; if a.pop <= 0 then a.pop = nil end end
		if a.shake then a.shake -= dt; if a.shake <= 0 then a.shake = nil end end
		if a.reveal then a.reveal -= dt; if a.reveal <= 0 then a.reveal = nil end end
		if not a.pop and not a.shake and not a.reveal then self.anim[id] = nil end
	end
	self.fx:update(dt)
	self:refresh(true) -- tree can change from outside (new save, cheats)

	if self.shortT then
		self.shortT -= dt
		if self.shortT <= 0 then self.shortT = nil end
	end
	if self:showGetCoins() then
		local inGC = input.x >= GC_X and input.y >= GC_Y and input.x < GC_X + GC_W and input.y < GC_Y + GC_H
		self.hoverGC = inGC and not input.touch
		if inGC and input.pressed then
			self.press = nil
			self.shortT = nil
			self.onStore() -- the store plays "open"
			return true
		end
	else
		self.hoverGC = false
	end
	local over = inArea(input.x, input.y)
	local consumed = over or self.press ~= nil
	if input.keys[Enum.KeyCode.Escape] then
		self.open = false
		self.ctx.sfx("close")
		return true
	end
	if over and input.wheel ~= 0 then
		local held = input.held or {}
		if held[Enum.KeyCode.LeftShift] or held[Enum.KeyCode.RightShift] then
			self.camX -= input.wheel * 24
		else
			self.camY -= input.wheel * 20
		end
		self:clampCam()
	end
	if input.pressed and over then
		self.press = { x = input.x, y = input.y, lx = input.x, ly = input.y, drag = false }
	end
	local p = self.press
	if p and input.down then
		if not p.drag and (abs(input.x - p.x) > DRAG_START or abs(input.y - p.y) > DRAG_START) then
			p.drag = true
		end
		if p.drag then
			self.camX -= input.x - p.lx
			self.camY -= input.y - p.ly
			self:clampCam()
		end
		p.lx, p.ly = input.x, input.y
	end
	if input.released and p then
		self.press = nil
		if not p.drag then
			local n = self:nodeAt(input.x, input.y)
			if n then
				if input.touch and self.selected ~= n then
					self.selected = n -- first tap: show info
					self.ctx.sfx("click")
				else
					self:tryBuy(n)
				end
			else
				self.selected = nil
			end
		end
	elseif not input.down and not input.released then
		self.press = nil
	end
	self.hover = (not input.touch and not (self.press and self.press.drag)) and self:nodeAt(input.x, input.y) or nil
	return consumed
end

------------------------------------------------------------------ drawing
local function drawBoard(canvas)
	canvas:panel(AX0, AY0, AX1 - AX0 + 1, AY1 - AY0 + 1, WOOD)
	-- horizontal planks with staggered seams
	local ph = 14
	local row = 0
	for y = AY0 + 2, AY1 - 3, ph do
		local h = min(ph, AY1 - 3 - y)
		if row % 3 == 1 then canvas:rect(AX0 + 2, y, AX1 - AX0 - 3, h, WOOD_LIGHT) end
		canvas:rect(AX0 + 2, y, AX1 - AX0 - 3, 1, SEAM)
		canvas:rect(AX0 + 2, y + 1, AX1 - AX0 - 3, 1, mix(WOOD, WHITE, 0.05))
		-- vertical butt joints
		local jx = AX0 + 30 + ((row * 97) % 180)
		canvas:rect(jx, y, 1, h, SEAM)
		canvas:rect(jx + 1, y + 1, 1, h - 1, WOOD_DARK)
		-- grain
		local gx = AX0 + 12 + ((row * 53) % 200)
		canvas:rect(gx, y + 5 + row % 3, 22 + (row * 7) % 18, 1, WOOD_DARK)
		row += 1
	end
	-- inner bevel
	canvas:frame(AX0 + 2, AY0 + 2, AX1 - AX0 - 3, AY1 - AY0 - 3, WOOD_DARK)
end

-- 2px orthogonal segment
local function seg(canvas, x0: number, y0: number, x1: number, y1: number, c: number, w: number)
	local h = floor(w / 2)
	if y0 == y1 then
		canvas:rect(min(x0, x1) - h, y0 - h, abs(x1 - x0) + w, w, c)
	else
		canvas:rect(x0 - h, min(y0, y1) - h, w, abs(y1 - y0) + w, c)
	end
end

local function route(canvas, px: number, py: number, cx: number, cy: number, node, parent, c: number, w: number)
	if px == cx or py == cy then
		seg(canvas, px, py, cx, cy, c, w)
		return
	end
	-- L-shaped: prefer the corner cell that has no node; both taken -> Z through the gap between cells
	if not OCC[parent.x .. "," .. node.y] then
		seg(canvas, px, py, px, cy, c, w); seg(canvas, px, cy, cx, cy, c, w)
	elseif not OCC[node.x .. "," .. parent.y] then
		seg(canvas, px, py, cx, py, c, w); seg(canvas, cx, py, cx, cy, c, w)
	else
		local mx = floor((px + cx) / 2)
		seg(canvas, px, py, mx, py, c, w); seg(canvas, mx, py, mx, cy, c, w); seg(canvas, mx, cy, cx, cy, c, w)
	end
end

local function easeBack(k: number): number
	-- 0 -> 1 with overshoot
	local c1 = 1.9
	local t = k - 1
	return 1 + (c1 + 1) * t * t * t + c1 * t * t
end

function Tree:drawNode(canvas, n)
	local data = self.ctx.data
	local lv = self:level(n.id)
	local cx, cy = self:screenPos(n)
	local a = self.anim[n.id]
	local size, rot = TILE, 0
	if a then
		if a.reveal then size = floor(TILE * max(0, easeBack(1 - a.reveal / 0.35)) + 0.5) end
		if a.pop then
			local k = a.pop / 0.35
			size += floor(sin(k * math.pi) * 6 + 0.5)
			rot = sin(k * 18) * 0.5 * k
		end
		if a.shake then cx += floor(sin(a.shake * 70) * 2 + 0.5) end
	end
	if size < 4 then return end
	local x, y = cx - floor(size / 2), cy - floor(size / 2)
	if self.lockedSet[n.id] then
		-- waiting for its map: dark tile, faded icon, lock on top; no pip, no level badge
		canvas:panel(x, y, size, size, NODE_LOCK)
		if self.hover == n or self.selected == n then
			canvas:frame(x - 1, y - 1, size + 2, size + 2, WHITE)
		end
		if size >= 12 then
			canvas:blit(lockIcon(n.icon), cx, cy, { center = true })
			local lock = Art.get("lock")
			canvas:outline(lock, cx, cy, O, { center = true })
			canvas:blit(lock, cx, cy, { center = true })
		end
		return
	end
	local col = BRANCH[n.branch] or WHITE
	local bought = lv > 0
	local maxed = lv >= n.max
	local cost = (not maxed) and Config.nodeCost(n, lv) or 0
	local afford = not maxed and (data.money or 0) >= cost
	local fill = bought and col or NODE_OFF
	canvas:panel(x, y, size, size, fill)
	if maxed and bought then
		canvas:frame(x - 1, y - 1, size + 2, size + 2, GOLD)
		canvas:frame(x - 2, y - 2, size + 4, size + 4, O)
	end
	if self.hover == n or self.selected == n then
		canvas:frame(x - 1, y - 1, size + 2, size + 2, WHITE)
	end
	if size >= 12 then
		local icon = bought and nodeIcon(n.icon) or dimIcon(n.icon)
		canvas:blit(icon, cx, cy, { center = true, rot = rot })
	end
	-- affordable: green "+" pip on the top-right corner, bobbing, so the player sees what can be bought
	if afford and size >= TILE then
		local px, py = x + size - 3, y - 2 - (floor(self.t * 3) % 2)
		canvas:rect(px - 1, py, 3, 5, O); canvas:rect(px - 2, py + 1, 5, 3, O)
		canvas:rect(px, py + 1, 1, 3, PIP); canvas:rect(px - 1, py + 2, 3, 1, PIP)
	end
	-- level badge: dark pill across the bottom edge, big font (drawn over the connector lines)
	if n.max > 1 and size >= TILE then
		local s = lv .. "/" .. n.max
		local bw = Canvas.textWidth(s) + 4
		local bx, by = cx - floor(bw / 2), cy + BADGE_Y
		canvas:rect(bx + 1, by, bw - 2, BADGE_H, O)
		canvas:rect(bx, by + 1, bw, BADGE_H - 2, O)
		canvas:rect(bx + 1, by + 1, bw - 2, BADGE_H - 2, maxed and hex(0x5A4012) or WOOD_DARK)
		canvas:text(s, bx + 2, by + 2, maxed and GOLD or (bought and WHITE or hex(0xD8C8B8)))
	end
end

function Tree:drawTooltip(canvas, n)
	local data = self.ctx.data
	local lv = self:level(n.id)
	local maxed = lv >= n.max
	local w = 172
	local lines = Canvas.wrap(upperDesc(describe(n)), w - 14)
	local lockedMap = self.lockedSet[n.id] and Config.Maps[n.needMap]
	local lockLines = lockedMap and Canvas.wrap("OPENS ON " .. string.upper(lockedMap.name), w - 14) or nil
	local h = 6 + LINE * 2 + #lines * LINE + 3 + (lockLines and #lockLines or 1) * LINE + 2
	local cx, cy = self:screenPos(n)
	local x = cx + TILE / 2 + 6
	if x + w > AX1 - 3 then x = cx - TILE / 2 - 6 - w end
	x = math.clamp(x, AX0 + 3, AX1 - 3 - w)
	local y = math.clamp(cy - 12, AY0 + 3, AY1 - 3 - h)
	-- if it still covers the node (narrow area), put it below/above
	if x < cx + TILE / 2 and x + w > cx - TILE / 2 and y < cy + TILE / 2 and y + h > cy - TILE / 2 then
		y = cy + TILE / 2 + 8
		if y + h > AY1 - 3 then y = cy - TILE / 2 - 8 - h end
		y = math.clamp(y, AY0 + 3, AY1 - 3 - h)
	end
	-- keep it out of the phone's Roblox buttons corner
	local safe = self.ctx.safe
	if safe and x < safe.x and y < safe.y then y = min(safe.y, AY1 - 3 - h) end
	local col = BRANCH[n.branch] or WHITE
	canvas:panel(x, y, w, h, hex(0x5E3B22))
	canvas:rect(x + 2, y + 2, 3, h - 5, col)
	local tx = x + 8
	canvas:text(string.upper(n.name), tx, y + 6, WHITE, { outline = O })
	if lockLines then
		canvas:text("LOCKED", tx, y + 6 + LINE, mix(WHITE, O, 0.35), { outline = O })
	else
		canvas:text("LV " .. lv .. "/" .. n.max, tx, y + 6 + LINE, maxed and GOLD or hex(0xBFE8FF), { outline = O })
	end
	local ly = y + 6 + LINE * 2
	for _, l in lines do
		canvas:text(l, tx, ly, hex(0xF2E2C8), { outline = O })
		ly += LINE
	end
	ly += 3
	if lockLines then
		for _, l in lockLines do
			canvas:text(l, tx, ly, LOCK_TEXT, { outline = O })
			ly += LINE
		end
	elseif maxed then
		canvas:text("MAXED", tx, ly, GOLD, { outline = O })
	else
		local cost = Config.nodeCost(n, lv)
		local afford = (data.money or 0) >= cost
		local coin = Art.get("coin")
		canvas:blit(coin, tx, ly + 1)
		canvas:text(Font.num(cost), tx + coin.w + 3, ly, afford and WHITE or RED, { outline = O })
		local hint = afford and (self.ctx.input.touch and "TAP AGAIN" or "CLICK") or "NEED MORE"
		canvas:text(hint, x + w - 6, ly, afford and hex(0x8AE65A) or mix(WHITE, O, 0.4), { outline = O, align = "right" })
	end
end

function Tree:draw(canvas)
	if not self.open then return end
	canvas:setOffset(0, 0)
	canvas:setClip(AX0, AY0, AX1, AY1)
	drawBoard(canvas)

	-- nodes viewport
	canvas:setClip(VX0, VY0, VX1, VY1)
	local data = self.ctx.data
	local vis = self.visible
	for pass = 1, 2 do
		for _, n in Config.Tree do
			if n.parent and vis[n.id] then
				local parent = Config.TreeIndex[n.parent]
				local bought = (data.tree[n.id] or 0) > 0
				if (pass == 1) == (not bought) then
					local px, py = self:screenPos(parent)
					local cx, cy = self:screenPos(n)
					if bought then
						route(canvas, px, py, cx, cy, n, parent, O, 4)
						route(canvas, px, py, cx, cy, n, parent, BRANCH[n.branch] or WHITE, 2)
					else
						route(canvas, px, py, cx, cy, n, parent, LINE_OFF, 2)
					end
				end
			end
		end
	end
	for _, n in Config.Tree do
		if vis[n.id] then self:drawNode(canvas, n) end
	end
	self.fx:draw(canvas)

	-- title strip (nodes slide under it)
	canvas:setClip(AX0, AY0, AX1, AY1)
	canvas:rect(AX0 + 3, AY0 + 3, AX1 - AX0 - 5, STRIP_H, WOOD_DARK)
	canvas:rect(AX0 + 3, AY0 + 3 + STRIP_H, AX1 - AX0 - 5, 1, SEAM)
	canvas:text("SKILL TREE", floor((AX0 + AX1) / 2), AY0 + 5, WHITE, { scale = 2, outline = O, align = "center" })
	-- rebirth badge right of the title (that side is never under the phone's Roblox buttons)
	local rb = data.rebirths or 0
	if rb > 0 then
		local x0 = floor((AX0 + AX1) / 2) + floor(Canvas.textWidth("SKILL TREE", 2) / 2) + 2
		local x1 = AX1 - 5
		local label = "REBIRTH " .. rb
		if Canvas.textWidth(label, 1, true) + 6 > x1 - x0 then label = "RB " .. rb end
		local w = Canvas.textWidth(label, 1, true) + 6
		if w <= x1 - x0 then
			local bx, by = x1 - w, AY0 + 9
			local pc = BRANCH.ascend or hex(0xB07AF0)
			canvas:rect(bx, by, w, 14, O)
			canvas:rect(bx + 1, by + 1, w - 2, 12, pc)
			canvas:rect(bx + 1, by + 1, w - 2, 1, mix(pc, WHITE, 0.4))
			canvas:text(label, bx + 3, by + 4, WHITE, { small = true })
		end
	end

	local tip = self.hover or self.selected
	if tip and vis[tip.id] then self:drawTooltip(canvas, tip) end
	if self:showGetCoins() then
		local body = mix(hex(0xF2A81E), WHITE, (sin(self.t * 5) + 1) * 0.08)
		canvas:button("", GC_X, GC_Y, GC_W, GC_H, body, self.hoverGC, false)
		local coin = Art.get("coin")
		local label = "GET COINS"
		local w = coin.w + 3 + Canvas.textWidth(label)
		local x = GC_X + floor((GC_W - w) / 2)
		local ty = GC_Y + floor((GC_H - FONT_H - 2) / 2)
		canvas:blit(coin, x, ty + 1)
		canvas:text(label, x + coin.w + 3, ty, WHITE, { outline = O })
	end
	canvas:setClip()
end

return Tree
