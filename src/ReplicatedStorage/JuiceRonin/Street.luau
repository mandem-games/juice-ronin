--!native
--!optimize 2
-- Juice stand street (2026-12-08, CONTRACT "Juice stand replaces the pachinko board"): art for the shop's street.
-- Static parts are baked once (bakeBackdrop); lanterns, customers, the samurai and the counter are drawn every frame
-- with cached sprites / small rect lists, so 138 lanterns + ~10 customers per frame stay cheap.
-- Look matches the approved mock tools/shots/stand_mock.luau.
local Canvas = require(script.Parent.Canvas)
local Art = require(script.Parent.Art)

local Street = {}

local W = Canvas.W
local hex, mix, rgb = Canvas.hex, Canvas.mix, Canvas.rgb
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local floor, sin, cos, abs, max, min, sqrt, pi = math.floor, math.sin, math.cos, math.abs, math.max, math.min, math.sqrt, math.pi
local bread, bwrite = buffer.readu32, buffer.writeu32
local band, rshift = bit32.band, bit32.rshift

------------------------------------------------------------------ layout (contract)
Street.X0, Street.Y0, Street.X1, Street.Y1 = 90, 38, 361, 246 -- region incl. the wooden window frame
local X0, Y0, X1, Y1 = 90, 38, 361, 246
-- inside of the frame (what is clipped when customers walk in from the left edge)
Street.IX0, Street.IY0, Street.IX1, Street.IY1 = X0 + 3, Y0 + 4, X1 - 1, Y1 - 3
local IX0, IY0, IX1, IY1 = X0 + 3, Y0 + 4, X1 - 1, Y1 - 3
Street.STALL_X = 286 -- the stall starts here (street part is x 93..289)
Street.GY = 232 -- feet line of waiting customers
Street.LANE_GY = 240 -- feet line of the front lane (leaving customers): pass opts.gy = Street.LANE_GY
local GY = 232
local BASE = 204 -- house fronts / fence stand on this line; street ground below it
Street.BASE = BASE

Street.NSPOT = 7
Street.SLOT_W = 18 -- a customer is drawn centred in [x, x + SLOT_W)
local SLOT_W = 18
function Street.spotX(s: number): number
	return floor(98 + (s - 1) * 27)
end

Street.ROWS, Street.COLS = 6, 23
Street.NLANT = 138
local ROWS, COLS = 6, 23
-- festival garlands, not a peg grid: every string sags its own amount and odd rows are offset half a step
local LX0, LSTEP = 98, 8.2 -- lantern column x (centre) = 98 + col * 8.2 (+ 4.1 on odd rows)  (98..283)
local LY0, LROW = 54, 12 -- lantern row y (centre) = 54 + row * 12 + sag
local SAG_R = { 6, 9, 5, 8, 6, 9 }
local function stringY(row: number, x: number): number
	return floor(LY0 - 5 + row * LROW + SAG_R[row + 1] * sin(pi * (x - LX0) / ((COLS - 1) * LSTEP)) + 0.5)
end
local LPX, LPY, LCOL = {}, {}, {}
for row = 0, ROWS - 1 do
	for col = 0, COLS - 1 do
		local i = row * COLS + col + 1
		local x = LX0 + col * LSTEP + (row % 2) * LSTEP / 2
		LPX[i] = floor(x + 0.5)
		LPY[i] = stringY(row, x) + 5
		LCOL[i] = col
	end
end
function Street.lanternPos(i: number): (number, number)
	return LPX[i] or 0, LPY[i] or 0
end
function Street.lanternCol(i: number): number
	return LCOL[i] or 0
end

-- spot s owns columns floor((s-1)*23/7) .. floor(s*23/7)-1 of every row
local BANDS = {}
local SPOT_OF = {} -- lantern index -> spot
for s = 1, 7 do
	local list = {}
	local c0, c1 = floor((s - 1) * COLS / 7), floor(s * COLS / 7) - 1
	for row = 0, ROWS - 1 do
		for col = c0, c1 do
			local i = row * COLS + col + 1
			table.insert(list, i)
			SPOT_OF[i] = s
		end
	end
	BANDS[s] = list
end
function Street.band(s: number)
	return BANDS[s] or {}
end
function Street.spotOf(i: number): number
	return SPOT_OF[i] or 1
end

-- lantern tint per tier (was PEG_TINT in Scenes/Shop.luau for tiers 9..15; 0..8 taken from the old peg sprites)
Street.TIER_TINT = {
	[0] = 0xEADCBC, -- Wood: unlit paper
	[1] = 0xD6E2F0, -- Silver
	[2] = 0xFFC83A, -- Gold
	[3] = 0xE8304A, -- Ruby
	[4] = 0xC385FF, -- Prism (drawn as rainbow rows)
	[5] = 0x34C07A, -- Jade
	[6] = 0x4C435C, -- Onyx
	[7] = 0xFF9A2A, -- Sunstone
	[8] = 0xBCD8FF, -- Starlight
	[9] = 0xF08A6A, -- Coral
	[10] = 0xF0A030, -- Amber
	[11] = 0x8AA8F0, -- Storm
	[12] = 0xE8E0F0, -- Quartz
	[13] = 0x7AF0C8, -- Aurora
	[14] = 0x9A4AE0, -- Void
	[15] = 0xFFE07A, -- Infinity (drawn as pastel rainbow rows)
}
local TIER_TINT = Street.TIER_TINT
Street.SPECIAL_TINT = { dup = 0x56C2FF, ref = 0xFFC83A, bomb = 0xE0302A }

-- samurai (scale 2, facing left) behind the counter
local SAM_X, SAM_Y = 300, 146
Street.SAM_X, Street.SAM_Y = SAM_X, SAM_Y
Street.HAND = { 302, 168 } -- throwing hand at release (throwT = 0.5): flying bottles start here
Street.COUNTER = { x0 = 300, x1 = 356, y = 186 } -- bottles wait standing on y (their bottom row is y - 1)
local CT_Y = 186

------------------------------------------------------------------ colors
local DEFAULT_C
local colorCache = {}
function Street.colors(theme: string?)
	local key = theme or "default"
	local c = colorCache[key]
	if c then return c end
	local def = Art.boardColors("default")
	local bc = Art.boardColors(key)
	c = {}
	for k, v in def do c[k] = v end
	if bc ~= def then
		for k, v in bc do c[k] = v end
		-- flags only count when the theme sets them
		c.stars, c.moon, c.bamboo, c.plaster, c.flag = bc.stars, bc.moon, bc.bamboo, bc.plaster, bc.flag
		c.glow = bc.glow or 0
	end
	colorCache[key] = c
	return c
end
DEFAULT_C = Street.colors("default")
local glowT = 0 -- lantern halo strength of the baked theme (set by bakeBackdrop)
Street.theme = "default"

------------------------------------------------------------------ cheap real blending (cached lookup tables)
local lutCache = {}
local function lut(col: number, t: number)
	local q = math.clamp(floor(t * 32 + 0.5), 0, 32)
	local key = col * 64 + q
	local L = lutCache[key]
	if L then return L end
	local cr, cg, cb = Canvas.unpack(col)
	local tt = q / 32
	local k = 1 - tt
	local R, G, B = table.create(256, 0), table.create(256, 0), table.create(256, 0)
	for v = 0, 255 do
		R[v + 1] = floor(v * k + cr * tt)
		G[v + 1] = floor(v * k + cg * tt) * 256
		B[v + 1] = floor(v * k + cb * tt) * 65536 + 4278190080
	end
	L = { R, G, B }
	lutCache[key] = L
	return L
end
local function blendSpan(c, x0: number, x1: number, y: number, L)
	y += c.oy
	x0 += c.ox
	x1 += c.ox
	local cl = c.clip
	if y < cl[2] or y > cl[4] then return end
	if x0 < cl[1] then x0 = cl[1] end
	if x1 > cl[3] then x1 = cl[3] end
	if x0 > x1 then return end
	local b = c.buf
	local R, G, B = L[1], L[2], L[3]
	local o = (y * W + x0) * 4
	for _ = x0, x1 do
		local p = bread(b, o)
		bwrite(b, o, R[band(p, 255) + 1] + G[band(rshift(p, 8), 255) + 1] + B[band(rshift(p, 16), 255) + 1])
		o += 4
	end
end
local function blendRect(c, x: number, y: number, w: number, h: number, col: number, t: number)
	local L = lut(col, t)
	x, y = floor(x), floor(y)
	for yy = y, y + h - 1 do blendSpan(c, x, x + w - 1, yy, L) end
end
local function blendDisc(c, cx: number, cy: number, r: number, col: number, t: number)
	local L = lut(col, t)
	cx, cy = floor(cx), floor(cy)
	local rr = r * r + r * 0.8
	for dy = -floor(r), floor(r) do
		local span = floor(sqrt(max(0, rr - dy * dy)))
		blendSpan(c, cx - span, cx + span, cy + dy, L)
	end
end
Street.blendRect, Street.blendDisc = blendRect, blendDisc

-- clip to the inside of the frame without allocating
local INNER_CLIP = { IX0, IY0, IX1, IY1 }
local savedClip
local function pushClip(c)
	savedClip = c.clip
	local cl = savedClip
	-- intersect with the caller's clip
	if cl[1] > IX0 or cl[2] > IY0 or cl[3] < IX1 or cl[4] < IY1 then
		c.clip = { max(cl[1], IX0), max(cl[2], IY0), min(cl[3], IX1), min(cl[4], IY1) }
	else
		c.clip = INNER_CLIP
	end
end
local function popClip(c)
	c.clip = savedClip
end

------------------------------------------------------------------ sprite helpers
local function newSpr(w: number, h: number) return { w = w, h = h, px = buffer.create(w * h * 4) } end
local function sset(s, x: number, y: number, col: number)
	if x >= 0 and y >= 0 and x < s.w and y < s.h then bwrite(s.px, (y * s.w + x) * 4, col) end
end
local function sget(s, x: number, y: number): number
	if x < 0 or y < 0 or x >= s.w or y >= s.h then return 0 end
	return bread(s.px, (y * s.w + x) * 4)
end
-- rows of chars; pal[char] = packed color ('.' or missing = transparent)
local function gridSprite(rows, pal)
	local h, w = #rows, #rows[1]
	local s = newSpr(w, h)
	for y = 1, h do
		local r = rows[y]
		for x = 1, w do
			local col = pal[string.sub(r, x, x)]
			if col then sset(s, x - 1, y - 1, col) end
		end
	end
	return s
end
local function mapSpr(s, fn)
	local d = newSpr(s.w, s.h)
	for i = 0, s.w * s.h - 1 do
		local p = bread(s.px, i * 4)
		if p ~= 0 then bwrite(d.px, i * 4, fn(p)) end
	end
	return d
end

------------------------------------------------------------------ lantern sprites
local PLAIN = {
	"..OOO..",
	".OKKKO.",
	"OdBLBdO",
	"OdLGLdO",
	"OrrrrrO",
	"OdBLBdO",
	"OddBddO",
	".OKKKO.",
	"..OTO..",
}
-- tier 0 (unlit paper) is smaller: upgrading a lantern makes it light up and grow
local PLAIN_UNLIT = {
	".OOO.",
	"OKKKO",
	"OBLBO",
	"OrrrO",
	"OBLdO",
	"OKKKO",
	".OTO.",
}
local TWIN = {
	".OOO.OOO.",
	"OKKKOKKKO",
	"OdLdOdLdO",
	"OLGLOLGLO",
	"OLGLOLGLO",
	"OdLdOdLdO",
	"OdBdOdBdO",
	"OKKKOKKKO",
	".OOO.OOO.",
	"..T...T..",
}
local GOURMET = {
	"...OOO...",
	"..OKKKO..",
	".OdBLBdO.",
	"OdBLGLBdO",
	"ORRRRRRRO",
	"ORrRRRrRO",
	"OdBLGLBdO",
	".OdBBBdO.",
	"..OKKKO..",
	"...OTO...",
}
local FIREWORK = {
	"......f..",
	".....f...",
	"..OOOOO..",
	".OrRRRRO.",
	"OrRRRRRRO",
	"ONNNNNNNO",
	"ORRrRRRRO",
	"ONNNNNNNO",
	".OdRRRdO.",
	"..OOOOO..",
}
local WARM = hex(0xFFF0C0)
local CORE = hex(0xFFFBE0)
local GOLDC = hex(0xFFC83A)
local CAP_WOOD = hex(0x4A3020)
local RAINBOW4 = { hex(0xFF6E81), hex(0xFFEB5E), hex(0x96FF8D), hex(0x63E1FF), hex(0xC385FF) }
local RAINBOW15 = { hex(0xFF96BE), hex(0xFFF0A8), hex(0x96F0AA), hex(0x82C8FF), hex(0xD2A0FF) }

local lanternSpr = {} -- key -> sprite
-- cache key of a tier sprite (unlit paper depends on the baked theme's sky)
local function tierKey(tier: number): any
	if tier <= 0 then return "u:" .. Street.theme end
	return tier
end
local function tierSprite(tier: number)
	local key = tierKey(tier)
	local s = lanternSpr[key]
	if s then return s end
	if tier <= 0 then
		-- unlit paper recedes into the sky (45% toward it), so lit lanterns stand out like the mock's red ones
		local C = Street.colors(Street.theme)
		local sky = mix(C.sky1, C.sky2, 0.4)
		local paper = mix(hex(TIER_TINT[0]), sky, 0.45)
		s = gridSprite(PLAIN_UNLIT, {
			O = mix(mix(O, paper, 0.2), sky, 0.45), K = mix(hex(0x6A4C38), sky, 0.45), d = mix(paper, O, 0.12),
			B = paper, L = mix(paper, WHITE, 0.35), r = mix(paper, O, 0.18), T = mix(hex(0x8A6A4A), sky, 0.45),
		})
	else
		local t = hex(TIER_TINT[tier] or 0xFFFFFF)
		local pal = {
			O = O, K = (tier >= 9) and GOLDC or CAP_WOOD, d = mix(t, O, 0.3), B = t, L = mix(t, WARM, 0.45),
			G = mix(t, CORE, 0.78), T = (tier >= 9) and GOLDC or mix(t, O, 0.2),
			r = mix(t, O, 0.35), -- horizontal paper rib: a lantern, not a ball
		}
		if tier == 6 then pal.L = mix(t, WHITE, 0.25); pal.G = hex(0xD8D0FF) end
		if tier == 14 then pal.G = hex(0xF6B0FF) end
		if tier == 1 then pal.G = WHITE; pal.L = hex(0xF4F8FF); pal.d = hex(0x8A98B0) end
		if tier == 12 then pal.G = hex(0xFFD2F3); pal.d = hex(0xB8A0C8) end
		s = gridSprite(PLAIN, pal)
		if tier == 4 or tier == 15 then
			-- rainbow rows (body rows 2..6)
			local rb = tier == 4 and RAINBOW4 or RAINBOW15
			for y = 2, 6 do
				local rc = rb[y - 1]
				for x = 1, 5 do
					local p = sget(s, x, y)
					if p ~= O then
						local edge = x == 1 or x == 5
						local core = x == 3 and (y == 3 or y == 4)
						sset(s, x, y, core and WHITE or (edge and mix(rc, O, 0.25) or rc))
					end
				end
			end
		end
	end
	lanternSpr[key] = s
	return s
end
local function specialSprite(kind: string)
	local s = lanternSpr[kind]
	if s then return s end
	if kind == "dup" then
		local t = hex(0x56C2FF)
		s = gridSprite(TWIN, { O = O, K = hex(0x1E4E9A), d = hex(0x3A8AE0), B = t, L = hex(0x9BE5FF), G = WHITE, T = hex(0x9BE5FF) })
	elseif kind == "ref" then
		s = gridSprite(GOURMET, {
			O = O, K = hex(0x8C480F), d = hex(0xD08A1E), B = GOLDC, L = hex(0xFFE393), G = hex(0xFFF8D8),
			R = hex(0xD8283A), r = hex(0xFF7A7A), T = hex(0xD8283A),
		})
	else -- bomb / firework
		s = gridSprite(FIREWORK, {
			O = O, R = hex(0xE0302A), r = hex(0xFF8A80), d = hex(0x9A1E22), N = hex(0x2A2030), f = hex(0x6A4A2A),
		})
	end
	lanternSpr[kind] = s
	return s
end
-- 12x12-ish icon of a lantern (Seed Vendor cards, rebirth list): twin / gourmet / firework, else a lit Gold lantern
function Street.lanternIcon(kind: string?)
	if kind == "dup" or kind == "ref" or kind == "bomb" then return specialSprite(kind) end
	return tierSprite(2)
end
local FLASH_C = hex(0xFFF4C0)
local flashSpr = {}
local function flashed(key, s)
	local f = flashSpr[key]
	if f then return f end
	f = mapSpr(s, function(p) return p == O and hex(0x6A4A1A) or mix(p, FLASH_C, 0.8) end)
	flashSpr[key] = f
	return f
end
local SPARK = { hex(0xFFFFFF), hex(0xFFE45A), hex(0xFF9A3A), hex(0xFFE45A) }
local HALO = hex(0xFFE89A)

-- one lantern at lanternPos(i). tier 0..15; kind nil | "dup" | "ref" | "bomb"; flash = bool; pop 0..0.3; t = clock
function Street.drawLantern(c, i: number, tier: number?, kind: string?, flash: any, pop: number?, t: number?)
	local cx, cy = LPX[i], LPY[i]
	if not cx then return end
	-- Wood (tier 0) pays nothing: no lantern hangs there yet, only the bare string (keeps the new street from reading as a peg grid)
	if not kind and (tier or 0) <= 0 and not flash then return end
	local s, key
	if kind == "dup" or kind == "ref" or kind == "bomb" then
		s, key = specialSprite(kind), kind
	else
		s = tierSprite(tier or 0)
		key = tierKey(tier or 0)
	end
	local lift = (pop and pop > 0) and floor(pop * 12 + 0.5) or 0
	local top = cy - 4 - lift
	if kind == "bomb" then top -= 2 end
	local x = cx - floor(s.w / 2)
	pushClip(c)
	if flash then
		blendDisc(c, cx, cy - lift, 6, HALO, 0.35)
		c:blit(flashed(key, s), x, top)
	else
		if glowT > 0 and (kind or (tier or 0) > 0) then
			local tint = kind and (Street.SPECIAL_TINT[kind] or 0xFFE0A0) or (TIER_TINT[tier or 0] or 0xFFE0A0)
			blendDisc(c, cx, cy - lift, 5, mix(hex(tint), WHITE, 0.3), glowT)
		end
		c:blit(s, x, top)
	end
	if kind == "bomb" then
		-- fuse spark (flickers)
		local k = floor((t or 0) * 14) % 4
		local sx, sy = x + 6 + (k == 1 and 1 or 0), top - 1 - (k == 2 and 1 or 0)
		c:px(sx, sy, SPARK[k + 1])
		c:px(sx + ((k % 2 == 0) and 1 or -1), sy - 1, SPARK[(k + 2) % 4 + 1])
	end
	popClip(c)
end

------------------------------------------------------------------ customers (chibi, 2x fat pixels, 1px outline)
local U = 2
local SKIN = hex(0xF4C49C)
local LEGS = hex(0x3A2A3A)
local GOLD, PALE = hex(0xFFD23A), hex(0xFFF2A0)
-- w/h = body size, head = head size, hatH = rows above the head (all in fat pixels)
local LOOKS = {
	kid = { body = hex(0xE8603A), sash = hex(0xFFD23A), hat = "topknot", hair = hex(0x2A1E1E), w = 5, h = 4, head = 5, hatH = 2 },
	monk = { body = hex(0xF0902A), sash = hex(0x8A3A1A), w = 6, h = 7, head = 5, hatH = 0, extra = "beads" },
	farmer = { body = hex(0x5C8A3A), sash = hex(0x3A2A1A), hat = "kasa", w = 6, h = 6, head = 5, hatH = 3 },
	merchant = { body = hex(0x3A6AB8), sash = hex(0xE8C030), hat = "hair", hair = hex(0x3A2A1E), w = 8, h = 7, head = 5, hatH = 2, extra = "pouch" },
	noble = { body = hex(0x7A3EA8), sash = hex(0xE8C030), hat = "eboshi", w = 7, h = 7, head = 5, hatH = 4, extra = "fan" },
	daimyo = { body = hex(0xE8B830), sash = hex(0xC02A2A), hat = "crown", w = 7, h = 7, head = 5, hatH = 2, legs = hex(0x8A5A1A), glow = true, cape = hex(0xC02A2A) },
	collector = { body = hex(0x3E9E62), sash = hex(0x245A38), hat = "band", hair = hex(0x2A2220), w = 6, h = 6, head = 5, hatH = 2, extra = "basket" },
}
Street.LOOKS = LOOKS
Street.LOOK_ORDER = { "kid", "monk", "farmer", "merchant", "noble" } -- cheap .. rich (the daimyo/collector are special)
local KASA, KASA_D = hex(0xD8B060), hex(0xC89A48)
local EBOSHI = hex(0x26222E)
local BASKET, BASKET_D = hex(0xB07A3E), hex(0x7A4E26)
local GLASS = hex(0x8AE0B0)
local BLUSH = hex(0xF08A8A)
local DAIMYO_GLOW = hex(0xFFE08A)
local FLASH_FILL = hex(0xFFF8D8)

-- part list (flat numbers; reused every call, no garbage)
local PX, PN = {}, 0
local function P(fx: number, fy: number, fw: number, fh: number, col: number)
	PX[PN + 1], PX[PN + 2], PX[PN + 3], PX[PN + 4], PX[PN + 5] = fx, fy, fw, fh, col
	PN += 5
end
-- current figure state for the detail helper
local CX, CY, CBW, CFLIP = 0, 0, 0, false
local function D(c, rx: number, ry: number, w: number, h: number, col: number)
	if CFLIP then rx = CBW - rx - w end
	c:rect(CX + rx, CY + ry, w, h, col)
end
local function Dpx(c, rx: number, ry: number, col: number)
	if CFLIP then rx = CBW - rx - 1 end
	c:px(CX + rx, CY + ry, col)
end

local function figure(x: number, look: string, gy: number, lift: number)
	local L = LOOKS[look] or LOOKS.kid
	local H = L.hatH + L.head + L.h + 2
	local ox = x + floor((SLOT_W - L.w * U) / 2)
	local oy = gy - H * U - lift
	return L, ox, oy
end

-- hand position (centre-top of the hand) without hop / walk bob
function Street.customerHand(x: number, look: string, catch: boolean?): (number, number)
	local L, ox, oy = figure(x, look, GY, 0)
	local by = L.hatH + L.head
	if catch then return ox + L.w * U, oy + (by - 4) * U end
	return ox + L.w * U, oy + (by + 4) * U
end

local EMPTY = {}
-- draw a customer whose slot starts at x. opts: catch, happy, walk (phase, cycles), flip (face left), bottle (sprite),
-- drink, t, flash, gy (feet line, default Street.GY). Clipped to the inside of the street frame.
-- returns the hand position (where a held / caught bottle sits)
function Street.drawCustomer(c, x: number, look: string, opts): (number, number)
	local o = opts or EMPTY
	local t = o.t or 0
	local gy = o.gy or GY
	local lift = 0
	if o.happy then lift = floor(abs(sin(t * 9)) * 3 + 0.5) end
	local wf = o.walk and (floor(o.walk * 4) % 4) or 0
	if wf == 1 or wf == 3 then lift += 1 end
	local L, ox, oy = figure(x, look, gy, lift)
	local bw, bh, hs, hatH = L.w, L.h, L.head, L.hatH
	local BWp = bw * U
	local flip = o.flip and true or false
	CX, CY, CBW, CFLIP = ox, oy, BWp, flip
	local hx = floor((bw - hs) / 2) + 1
	local hy = hatH
	local by = hatH + hs
	local catch, drink = o.catch, o.drink
	pushClip(c)
	-- glow (daimyo) and shadow
	if L.glow then
		local k = floor((sin(t * 4) + 1) * 2 + 0.5) / 4
		blendDisc(c, ox + BWp / 2, oy + floor((hatH + hs + bh + 2) * U / 2), 17, DAIMYO_GLOW, 0.26 + 0.1 * k)
	end
	blendRect(c, ox - 2, gy, BWp + 4, 2, O, 0.25)

	PN = 0
	local sleeve = L.sleeve or L.body
	-- back things first (their fill goes behind the body)
	if L.extra == "basket" then
		P(-3, by - 1, 3, 6, BASKET)
		P(-3, by - 3, 1, 2, GLASS)
		P(-1, by - 2, 1, 1, GLASS)
	end
	if L.cape then P(-1, by, 2, bh, L.cape) end
	-- legs (walk: one leg lifted)
	local legs = L.legs or LEGS
	local l1, l2 = 2, 2
	if wf == 1 then l1 = 1 elseif wf == 3 then l2 = 1 end
	P(1, by + bh, 2, l1, legs)
	P(bw - 3, by + bh, 2, l2, legs)
	-- body
	P(0, by, bw, bh, L.body)
	-- front arm: caught (up), drinking (to the mouth) or at the side
	if catch then
		P(bw - 1, by - 3, 2, 4, sleeve)
		P(bw - 1, by - 4, 2, 1, SKIN)
	elseif drink then
		P(bw - 1, by - 1, 2, 2, sleeve)
		P(bw - 1, by - 2, 2, 1, SKIN)
	else
		P(bw - 1, by + 1, 2, 3, sleeve)
		P(bw - 1, by + 4, 2, 1, SKIN)
	end
	-- head
	P(hx, hy, hs, hs, SKIN)
	local hat = L.hat
	if hat == "kasa" then
		P(hx - 2, hy - 1, hs + 4, 1, KASA)
		P(hx - 1, hy - 2, hs + 2, 1, KASA)
		P(hx + 1, hy - 3, hs - 2, 1, KASA_D)
	elseif hat == "eboshi" then
		P(hx, hy - 1, hs, 2, EBOSHI)
		P(hx + 1, hy - 4, hs - 2, 3, EBOSHI)
	elseif hat == "topknot" then
		P(hx, hy, hs, 2, L.hair)
		P(hx, hy, 1, 3, L.hair)
		P(hx + floor(hs / 2) - 1, hy - 2, 2, 2, L.hair)
	elseif hat == "crown" then
		P(hx, hy - 1, hs, 2, GOLD)
		P(hx, hy - 3, 1, 2, GOLD); P(hx + floor(hs / 2), hy - 3, 1, 2, GOLD); P(hx + hs - 1, hy - 3, 1, 2, GOLD)
	elseif hat == "hair" then
		P(hx, hy, hs, 2, L.hair)
		P(hx, hy, 2, 4, L.hair)
	elseif hat == "band" then
		P(hx, hy - 1, hs, 2, L.hair)
		P(hx, hy, 1, 3, L.hair)
	end
	-- outline pass (1 screen px), then the fills
	local flash = o.flash
	for k = 1, PN, 5 do
		D(c, PX[k] * U - 1, PX[k + 1] * U - 1, PX[k + 2] * U + 2, PX[k + 3] * U + 2, O)
	end
	for k = 1, PN, 5 do
		local col = PX[k + 4]
		if flash then col = mix(col, FLASH_FILL, 0.7) end
		D(c, PX[k] * U, PX[k + 1] * U, PX[k + 2] * U, PX[k + 3] * U, col)
	end
	if not flash then
		-- details: sash, collar, light top edge
		D(c, 0, (by + floor(bh / 2)) * U, BWp, U, L.sash)
		D(c, floor(bw / 2) * U, by * U, U, U, mix(L.body, WHITE, 0.5))
		D(c, 0, by * U, BWp, 1, mix(L.body, WHITE, 0.3))
		if L.extra == "basket" then
			D(c, -3 * U, (by + 1) * U, 3 * U, 1, BASKET_D)
			D(c, -3 * U, (by + 3) * U, 3 * U, 1, BASKET_D)
			D(c, -2 * U, (by - 1) * U, 1, 6 * U, BASKET_D)
			-- strap across the chest
			for k = 0, BWp - 2 do Dpx(c, k, by * U + floor(k * 0.6), BASKET_D) end
		end
		if hat == "band" then D(c, hx * U, (hy - 1) * U + 2, hs * U, 2, WHITE) end
		if hat == "crown" then D(c, (hx + 2) * U, (hy - 1) * U, U, U, hex(0xE8304A)) end
		if L.cape then D(c, -U, by * U, U, bh * U, mix(L.cape, O, 0.2)) end
	end
	-- face (front = towards the stall, or left when flipped)
	local front = (hx + hs) * U
	local eyeY = hy * U + 5
	D(c, front - 3, eyeY, 1, 2, O)
	D(c, front - 7, eyeY, 1, 2, O)
	Dpx(c, front - 2, eyeY + 3, BLUSH)
	if o.happy then D(c, front - 6, eyeY + 4, 3, 1, O) end
	if hat == nil then Dpx(c, (hx + 1) * U, hy * U + 1, WHITE) end -- bald shine
	-- front extras
	if L.extra == "pouch" then
		D(c, 1, (by + 3) * U, 6, 6, O); D(c, 2, (by + 3) * U + 1, 4, 4, GOLD); Dpx(c, 3, (by + 3) * U + 2, PALE)
	elseif L.extra == "beads" then
		for k = 0, 3 do Dpx(c, 3 + k * 2, by * U + 2 + (k % 2), hex(0x6A3A2A)) end
	elseif L.extra == "fan" then
		D(c, -3, (by + 1) * U, 5, 5, O); D(c, -2, (by + 1) * U + 1, 3, 3, hex(0xE8483A))
	end
	-- hand position and the held bottle
	local hxs = flip and ox or (ox + BWp)
	local hys
	if catch then hys = oy + (by - 4) * U elseif drink then hys = oy + (by - 2) * U else hys = oy + (by + 4) * U end
	local b = o.bottle
	if b then
		if catch then
			c:blit(b, hxs - 3, hys - 8)
		elseif drink then
			-- tilted towards the mouth
			c:blit(b, hxs + (flip and -2 or 2), hys - 1, { center = true, rot = flip and 2.0 or -2.0 })
		else
			c:blit(b, hxs - 3, hys - 5)
		end
	end
	popClip(c)
	return hxs, hys
end

------------------------------------------------------------------ samurai behind the counter
-- The sword-swing frames read badly as a throw at this size (the sword hides the bottle), so the throw is the idle
-- frame plus a drawn arm in the skin's own robe / hand colors (sampled from the sprite once per skin).
local skinCols = {}
local function samColors(skin: string?)
	local key = skin or "default"
	local sc = skinCols[key]
	if sc then return sc end
	local s = Art.samurai("samurai_idle", skin)
	local count, best, bestN = {}, O, 0
	for y = 13, 18 do
		for x = 9, 21 do
			local p = sget(s, x, y)
			if p ~= 0 and p ~= O then
				count[p] = (count[p] or 0) + 1
				if count[p] > bestN then best, bestN = p, count[p] end
			end
		end
	end
	local hand = sget(s, 22, 16) -- the front hand of the idle frame (native, facing right)
	if hand == 0 or hand == O or hand == best then hand = SKIN end
	sc = { robe = best, robeHi = mix(best, WHITE, 0.3), robeLo = mix(best, O, 0.3), hand = hand, handAt = sget(s, 22, 16) }
	skinCols[key] = sc
	return sc
end

local DEFAULT_BOTTLE
-- arm made of 2x2 "sprite pixels": a list of {x, y} screen points (top-left of each block), outlined first
local ARM = {}
local function drawArm(c, n: number, sc, handX: number, handY: number)
	-- sleeve blocks are 4x4 (2x2 sprite pixels), hand 4x4; centred on the points
	for k = 1, n do
		local p = ARM[k]
		c:rect(p[1] - 3, p[2] - 3, 6, 6, O)
	end
	c:rect(handX - 3, handY - 3, 6, 6, O)
	for k = 1, n do
		local p = ARM[k]
		c:rect(p[1] - 2, p[2] - 2, 4, 4, sc.robe)
	end
	for k = 1, n do
		local p = ARM[k]
		c:rect(p[1] - 2, p[2] - 2, 2, 1, sc.robeHi)
	end
	c:rect(handX - 2, handY - 2, 4, 4, sc.hand)
	c:px(handX - 2, handY - 2, mix(sc.hand, WHITE, 0.4))
end
local function armLine(x0: number, y0: number, x1: number, y1: number): number
	local n = max(1, floor(max(abs(x1 - x0), abs(y1 - y0)) / 2 + 0.5))
	for k = 1, n do
		local u = (k - 1) / max(1, n - 1)
		local p = ARM[k]
		if not p then
			p = {}
			ARM[k] = p
		end
		p[1], p[2] = floor(x0 + (x1 - x0) * u + 0.5), floor(y0 + (y1 - y0) * u + 0.5)
	end
	return n
end
-- samurai (scale 2, facing left) behind the counter. throwT nil = idle; 0..1 = throw: wind-up (< 0.5) raises the back
-- arm with the bottle over the shoulder, at 0.5 the bottle leaves from Street.HAND, then the front arm stays stretched
-- towards the street and drops back. bottle = sprite held during the wind-up (default: an orange juice bottle).
function Street.drawSamurai(c, skin: string?, throwT: number?, bottle)
	pushClip(c)
	local spr = Art.samurai("samurai_idle", skin)
	if throwT == nil then
		c:blit(spr, SAM_X, SAM_Y, { flip = true, scale = 2 })
	else
		local sc = samColors(skin)
		if throwT < 0.5 then
			local b = bottle or DEFAULT_BOTTLE
			if not b then
				DEFAULT_BOTTLE = Art.bottle(0xF58A3A)
				b = DEFAULT_BOTTLE
			end
			local k = min(1, throwT / 0.3)
			local lean = k > 0.5 and 1 or 0
			c:blit(spr, SAM_X + lean, SAM_Y, { flip = true, scale = 2 })
			-- back shoulder (screen) -> hand raised behind the hat
			local sx, sy = SAM_X + 42 + lean, SAM_Y + 28
			local hx, hy = sx + 6 + floor(2 * k), sy - 4 - floor(14 * k)
			local n = armLine(sx, sy, hx, hy + 2)
			c:blit(b, hx - 3, hy - 11, { rot = -0.4 * k })
			drawArm(c, n, sc, hx, hy)
		else
			local k = (throwT - 0.5) / 0.5 -- 0 at release .. 1
			local lean = k < 0.6 and -2 or 0
			c:blit(spr, SAM_X + lean, SAM_Y, { flip = true, scale = 2 })
			if sc.handAt == sc.hand then c:rect(SAM_X + 18 + lean, SAM_Y + 32, 2, 2, sc.robe) end -- hide the idle hand
			-- front shoulder -> hand stretched towards the street, dropping back after the throw
			local sx, sy = SAM_X + 18 + lean, SAM_Y + 27
			local drop = k < 0.6 and 0 or floor((k - 0.6) / 0.4 * 8)
			local hx, hy = Street.HAND[1] + lean + 2 + floor(drop / 2), Street.HAND[2] + drop
			local n = armLine(sx, sy, hx + 2, hy)
			drawArm(c, n, sc, hx, hy)
		end
	end
	popClip(c)
end

-- counter front (drawn over the samurai's legs); bottles waiting on it are drawn by the shop at COUNTER
function Street.drawCounter(c, theme: string?)
	local C = Street.colors(theme)
	pushClip(c)
	c:rect(286, CT_Y, 80, 48, O)
	c:rect(287, CT_Y + 1, 78, 6, C.counterTop)
	c:rect(287, CT_Y + 1, 78, 1, C.counterHi)
	c:rect(287, CT_Y + 7, 78, 40, C.counter)
	for px = 291, 362, 9 do c:rect(px, CT_Y + 7, 1, 40, C.plank) end
	c:rect(287, CT_Y + 7, 78, 2, C.counterLo)
	-- a hanging sign plank with a juice drop
	c:rect(306, CT_Y + 14, 34, 16, O)
	c:rect(307, CT_Y + 15, 32, 14, C.counterTop)
	c:rect(307, CT_Y + 15, 32, 1, C.counterHi)
	c:rect(307, CT_Y + 27, 32, 2, C.counterLo)
	local dx, dy = 322, CT_Y + 17
	c:rect(dx, dy, 2, 1, C.noren)
	c:rect(dx - 1, dy + 1, 4, 2, C.noren)
	c:rect(dx - 2, dy + 3, 6, 4, C.noren)
	c:rect(dx - 1, dy + 7, 4, 1, C.noren)
	c:px(dx - 1, dy + 4, WHITE)
	c:rect(312, dy + 3, 6, 1, C.plank); c:rect(328, dy + 3, 6, 1, C.plank)
	c:rect(312, dy + 6, 6, 1, C.plank); c:rect(328, dy + 6, 6, 1, C.plank)
	popClip(c)
end

------------------------------------------------------------------ fireworks (with Fx)
local FW_COLS = { hex(0xFF5A5A), hex(0xFFD23A), hex(0x6CE0FF), hex(0xFF8AD8), hex(0x9AFF7A) }
function Street.firework(fx, x: number, y: number, col: number?)
	local main = col or FW_COLS[math.random(1, #FW_COLS)]
	fx:ring(x, y, 2, 20, main, 0.4)
	fx:ring(x, y, 1, 11, WHITE, 0.25)
	fx:burst(x, y, main, 22, 110, 60)
	fx:burst(x, y, GOLD, 12, 70, 80)
	for k = 0, 11 do
		local a = k / 12 * pi * 2
		fx:particle(x, y, cos(a) * 80, sin(a) * 80, k % 2 == 0 and WHITE or main, 0.5, 1, 90)
	end
end

------------------------------------------------------------------ static backdrop (baked once per theme)
local function bakeHouse(c, C, x: number, w: number, top: number, wall: number, roof: number)
	c:rect(x, top, w, BASE - top, O)
	c:rect(x + 1, top + 1, w - 2, BASE - top - 1, wall)
	for bx = x + 1, x + w - 3, 14 do c:rect(bx, top + 1, 2, BASE - top - 1, C.beam) end
	c:rect(x + 1, top + 14, w - 2, 2, C.beam)
	-- lattice window
	local wx, wy = x + 6, top + 20
	c:rect(wx - 1, wy - 1, w - 10, 16, O)
	c:rect(wx, wy, w - 12, 14, C.window)
	if C.stars then c:rect(wx, wy, w - 12, 2, mix(C.window, WHITE, 0.35)) end
	for lx = wx + 2, wx + w - 14, 3 do c:rect(lx, wy, 1, 14, C.lattice) end
	-- roof: dark tiles with an overhang
	c:rect(x - 5, top - 9, w + 10, 10, O)
	c:rect(x - 4, top - 8, w + 8, 8, roof)
	c:rect(x - 4, top - 8, w + 8, 1, mix(roof, WHITE, 0.3))
	for tx = x - 4, x + w + 3, 4 do c:rect(tx, top - 6, 1, 6, mix(roof, O, 0.3)) end
	-- doorway with a noren
	local dy = top + 38
	c:rect(x + 3, dy - 1, 24, BASE - dy + 1, O)
	c:rect(x + 4, dy, 22, BASE - dy, C.door)
	c:rect(x + 4, dy, 22, 12, C.doorNoren)
	c:rect(x + 14, dy, 1, 12, C.doorNorenLo)
	c:rect(x + 4, dy + 11, 22, 1, C.doorNorenLo)
	c:rect(x + 8, dy + 4, 3, 3, C.doorMark)
	c:rect(x + 19, dy + 4, 3, 3, C.doorMark)
	-- a step stone at the door
	c:rect(x + 6, BASE - 2, 18, 2, mix(C.door, WHITE, 0.25))
end

local function bakeStall(c, C)
	-- inside of the stall: back wall with a shelf of small jars
	c:rect(296, 115, 66, 72, C.stallWall)
	for wy = 120, 184, 8 do c:rect(296, wy, 66, 1, C.stallLine) end
	c:rect(300, 140, 58, 3, C.shelf)
	c:rect(300, 143, 58, 1, mix(C.shelf, O, 0.4))
	local jars = { 0xF58A3A, 0xE8304A, 0x9A5AE0, 0x7AD84A, 0xFFD23A, 0xF07AA8, 0x5AB8F0 }
	for k, jh in jars do
		local jx = 302 + (k - 1) * 8
		local jc = hex(jh)
		c:rect(jx, 132, 6, 8, O)
		c:rect(jx + 1, 134, 4, 5, jc)
		c:rect(jx + 1, 133, 4, 1, hex(0xD8E8F0))
		c:px(jx + 1, 135, mix(jc, WHITE, 0.5))
	end
	-- tall pole on the left (garlands are tied to it) and the right post
	c:rect(292, 46, 5, 187, O)
	c:rect(293, 47, 3, 185, C.post)
	c:rect(293, 47, 1, 185, C.postHi)
	c:rect(291, 45, 7, 3, O)
	c:rect(292, 46, 5, 1, C.postHi)
	c:rect(357, 112, 5, 75, O)
	c:rect(358, 113, 3, 73, C.post)
	-- awning beam
	c:rect(286, 104, 80, 12, O)
	c:rect(287, 105, 78, 10, C.awning)
	c:rect(287, 105, 78, 1, C.awningHi)
	c:rect(287, 113, 78, 1, mix(C.awning, O, 0.3))
	for bx = 290, 362, 12 do c:rect(bx, 107, 1, 6, mix(C.awning, O, 0.25)) end
	-- noren: 4 panels with the juice drop crest across the middle two
	for k = 0, 3 do
		local nx = 290 + k * 18
		c:rect(nx, 115, 17, 22, O)
		c:rect(nx + 1, 115, 15, 21, C.noren)
		c:rect(nx + 1, 115, 15, 2, C.norenLo)
		c:rect(nx + 1, 134, 15, 1, mix(C.noren, O, 0.15))
	end
	-- crest (white juice drop in a ring) on panel 2
	local cx, cy = 316, 126
	c:disc(cx, cy, 6, C.crest)
	c:disc(cx, cy, 5, C.noren)
	c:rect(cx - 1, cy - 4, 2, 1, C.crest)
	c:rect(cx - 2, cy - 3, 4, 2, C.crest)
	c:rect(cx - 3, cy - 1, 6, 3, C.crest)
	c:rect(cx - 2, cy + 2, 4, 1, C.crest)
	c:px(cx - 2, cy, C.noren)
	-- crest on the 4th panel: small drop
	c:rect(351, 123, 2, 1, C.crest); c:rect(350, 124, 4, 2, C.crest); c:rect(351, 126, 2, 1, C.crest)
end

local function bakeFence(c, C)
	if C.plaster then
		-- white stone wall with a tiled cap
		c:rect(IX0, 140, IX1 - IX0 + 1, 64, C.fence)
		for ry = 146, 203, 8 do
			c:rect(IX0, ry, IX1 - IX0 + 1, 1, C.fenceLine)
			local off = ((ry - 146) / 8) % 2 == 0 and 0 or 10
			for rx = IX0 + off, IX1, 20 do c:rect(rx, ry + 1, 1, 7, C.fenceLine) end
		end
		c:rect(IX0, 137, IX1 - IX0 + 1, 6, O)
		c:rect(IX0, 138, IX1 - IX0 + 1, 4, C.fenceTop)
		c:rect(IX0, 138, IX1 - IX0 + 1, 1, mix(C.fenceTop, WHITE, 0.3))
		for tx = IX0, IX1, 4 do c:rect(tx, 139, 1, 3, mix(C.fenceTop, O, 0.3)) end
	elseif C.bamboo then
		c:rect(IX0, 140, IX1 - IX0 + 1, 64, mix(C.fenceLine, O, 0.3))
		for fx = IX0, IX1, 4 do
			c:rect(fx, 140, 3, 64, C.fence)
			c:rect(fx, 140, 1, 64, mix(C.fence, WHITE, 0.25))
			local off = (fx * 7) % 9
			for ny = 146 + off, 200, 16 do c:rect(fx, ny, 3, 1, C.fenceLine) end
		end
		c:rect(IX0, 150, IX1 - IX0 + 1, 2, C.fenceTop)
		c:rect(IX0, 188, IX1 - IX0 + 1, 2, C.fenceTop)
	else
		c:rect(IX0, 140, IX1 - IX0 + 1, 64, C.fence)
		for fx = IX0, IX1, 6 do c:rect(fx, 140, 1, 64, C.fenceLine) end
		c:rect(IX0, 140, IX1 - IX0 + 1, 2, C.fenceTop)
	end
end

-- draws the static street into c (a full 480x270 Canvas with the wall already in it)
function Street.bakeBackdrop(c, theme: string?)
	local C = Street.colors(theme)
	glowT = C.glow or 0
	Street.theme = theme or "default"
	local r = Art.rng(4242)
	c:setOffset(0, 0)
	c:setClip(IX0, IY0, IX1, IY1)
	-- sky
	for y = IY0, 120 do
		c:rect(IX0, y, IX1 - IX0 + 1, 1, mix(C.sky1, C.sky2, (y - IY0) / (120 - IY0)))
	end
	if C.stars then
		for _ = 1, 70 do
			local sx, sy = r(IX0, IX1), r(IY0, 112)
			c:px(sx, sy, r() < 0.3 and WHITE or mix(C.sky2, WHITE, 0.55))
		end
		for _ = 1, 6 do
			local sx, sy = r(IX0 + 4, IX1 - 4), r(IY0 + 2, 100)
			c:px(sx, sy, WHITE); c:px(sx - 1, sy, mix(C.sky1, WHITE, 0.5)); c:px(sx + 1, sy, mix(C.sky1, WHITE, 0.5))
			c:px(sx, sy - 1, mix(C.sky1, WHITE, 0.5)); c:px(sx, sy + 1, mix(C.sky1, WHITE, 0.5))
		end
	end
	if C.moon then
		c:disc(146, 72, 8, mix(C.sky2, hex(0xFFF4C8), 0.5))
		c:disc(146, 72, 7, hex(0xFFF4C8))
		c:disc(149, 70, 2, hex(0xE8DCA8))
		c:disc(143, 75, 1, hex(0xE8DCA8))
	end
	local function cloud(x, y, w)
		c:rect(x, y, w, 4, C.cloud)
		c:rect(x + 3, y - 3, w - 8, 3, C.cloud)
		c:rect(x + 6, y - 5, floor(w / 3), 2, C.cloud)
		c:rect(x, y + 4, w, 1, C.cloudLo)
	end
	cloud(120, 58, 30); cloud(220, 50, 22); cloud(290, 66, 26); cloud(176, 84, 18)
	-- far hills
	for x = IX0, IX1 do
		local hgt = floor(12 + 6 * sin(x * 0.045) + 4 * sin(x * 0.11))
		c:rect(x, 112 - hgt, 1, hgt + 10, C.hill)
		c:px(x, 112 - hgt, C.hillHi)
	end
	-- strip between the hills and the fence
	c:rect(IX0, 118, IX1 - IX0 + 1, 86, C.grass)
	if C.bamboo then
		-- bamboo grove behind the fence
		for k = 0, 26 do
			local bx = IX0 + 2 + k * 10 + r(0, 4)
			local top = r(70, 100)
			local dark = k % 2 == 0
			local col = dark and C.hill or C.hillHi
			c:rect(bx, top, 3, 140 - top, col)
			c:rect(bx, top, 1, 140 - top, mix(col, WHITE, 0.2))
			for ny = top + r(3, 9), 139, 11 do c:rect(bx, ny, 3, 1, mix(col, O, 0.3)) end
			-- leaves
			local ly = top + r(0, 6)
			c:rect(bx - 4, ly, 4, 1, C.hillHi); c:rect(bx - 6, ly + 1, 3, 1, C.hillHi)
			c:rect(bx + 3, ly + 3, 4, 1, C.hill); c:rect(bx + 6, ly + 4, 3, 1, C.hill)
		end
	end
	bakeFence(c, C)
	-- houses (machiya fronts)
	bakeHouse(c, C, 94, 58, 120, C.wall1, C.roof1)
	bakeHouse(c, C, 162, 62, 112, C.wall2, C.roof2)
	bakeHouse(c, C, 234, 54, 124, C.wall3, C.roof3)
	-- garland strings (lanterns are drawn every frame)
	for row = 0, ROWS - 1 do
		for x = IX0, 292 do
			c:px(x, stringY(row, x), C.string)
		end
	end
	-- knots where the strings meet the frame
	for row = 0, ROWS - 1 do c:rect(IX0, stringY(row, IX0) - 1, 2, 3, C.string) end
	-- street ground
	c:rect(IX0, BASE, IX1 - IX0 + 1, IY1 - BASE + 1, C.ground)
	c:rect(IX0, BASE, IX1 - IX0 + 1, 2, C.groundEdge)
	if C.flag then
		-- flagstones
		local rowY = { BASE + 2, BASE + 10, BASE + 19, BASE + 29 }
		for k, ry in rowY do
			c:rect(IX0, ry, IX1 - IX0 + 1, 1, C.groundEdge)
			local off = (k % 2) * 11
			local nexty = rowY[k + 1] or IY1 + 1
			for rx = IX0 + off, IX1, 22 do c:rect(rx, ry + 1, 1, nexty - ry - 1, C.groundEdge) end
		end
	else
		for _ = 1, 70 do
			local sx, sy = r(IX0, IX1), r(BASE + 4, IY1)
			c:rect(sx, sy, 3, 1, C.speck)
		end
	end
	-- pebbles
	for _ = 1, 16 do
		local sx, sy = r(IX0 + 2, 284), r(BASE + 5, IY1 - 2)
		c:rect(sx, sy, 3, 2, C.stone)
		c:px(sx, sy, C.stoneHi)
		c:rect(sx, sy + 2, 3, 1, mix(C.ground, O, 0.15))
	end
	-- front edge darker
	c:rect(IX0, IY1 - 1, IX1 - IX0 + 1, 2, mix(C.ground, O, 0.15))
	-- the stall
	bakeStall(c, C)
	-- wooden window frame around the region
	c:setClip()
	local f, fHi, fLo = C.frame, C.frameHi, C.frameLo
	c:rect(X0, Y0, X1 - X0 + 1, 4, O)
	c:rect(X0 + 1, Y0 + 1, X1 - X0 - 1, 2, f)
	c:rect(X0 + 1, Y0 + 1, X1 - X0 - 1, 1, fHi)
	c:rect(X0, Y0, 3, Y1 - Y0 + 1, O)
	c:rect(X0 + 1, Y0 + 1, 1, Y1 - Y0 - 1, f)
	c:rect(X0, Y1 - 2, X1 - X0 + 1, 3, O)
	c:rect(X0 + 1, Y1 - 1, X1 - X0 - 1, 1, fLo)
	c:rect(X1, Y0, 1, Y1 - Y0 + 1, O)
	-- nails
	for _, p in { { X0 + 1, Y0 + 1 }, { X1 - 2, Y0 + 1 } } do c:px(p[1], p[2], hex(0xD8B080)) end
end

return Street
