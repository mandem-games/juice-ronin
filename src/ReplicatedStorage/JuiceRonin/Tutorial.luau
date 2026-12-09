--!strict
-- First-session tutorial (2026-12-08, user: "Да, делай" to the onboarding plan).
-- One step at a time: a pulsing arrow at the thing to press + one short line of text.
-- data.tut (saved): 1 GO HUNT (empty shop) -> 2 machine/board explained -> 3 UPGRADES -> 4 buy in the tree
-- -> 5 GO HUNT again -> 99 done. Old saves (runs > 0 or money > 0 before this field existed) start at 99
-- (Game.client), shot drivers too (tools/shot.py). Hunt shows its own tips during the very first hunt.
local Canvas = require(script.Parent.Canvas)

local Tutorial = {}

Tutorial.HUNT = 1
Tutorial.JUICE = 2
Tutorial.UPG = 3
Tutorial.BUY = 4
Tutorial.AGAIN = 5
Tutorial.DONE = 99
-- the tutorial gives up after this many hunts whatever happened (nobody is nagged forever)
Tutorial.MAX_RUNS = 3

local W = Canvas.W
local O, WHITE = Canvas.OUTLINE, Canvas.WHITE
local hex, mix = Canvas.hex, Canvas.mix
local floor, max, min, sin = math.floor, math.max, math.min, math.sin

local ARROW = hex(0xFFD23A)
local ARROW_HI = hex(0xFFF6B0)
local BODY = hex(0x2A1A3A)
local EDGE = hex(0xFFD23A)
local T_C = { align = "center", outline = O }

function Tutorial.step(data): number
	return tonumber(data.tut) or Tutorial.DONE
end

function Tutorial.active(data): boolean
	return Tutorial.step(data) < Tutorial.DONE
end

-- steps only move forward (DONE wins over everything)
function Tutorial.set(data, s: number)
	if s > Tutorial.step(data) then data.tut = s end
end

function Tutorial.finish(data)
	data.tut = Tutorial.DONE
end

-- arrow with its tip at (x, y); dir = the way it points ("down": it hangs above the target).
-- It bobs toward the target.
local DIRS = {
	down = { 0, -1, 1, 0 }, -- (along-axis away from the tip) -> screen dx, dy ; perpendicular -> dx, dy
	up = { 0, 1, 1, 0 },
	left = { 1, 0, 0, 1 },
	right = { -1, 0, 0, 1 },
}
local HEAD, SHAFT, SHAFT_HW = 7, 9, 2
local function halfWidth(u: number): number
	if u < HEAD then return u end
	return SHAFT_HW
end
function Tutorial.arrow(c, x: number, y: number, dir: string, t: number)
	local d = DIRS[dir] or DIRS.down
	local ax, ay, px, py = d[1], d[2], d[3], d[4]
	local bob = floor((sin(t * 7) + 1) * 2 + 0.5) -- 0..4 px away from the target
	x, y = x + ax * bob, y + ay * bob
	local len = HEAD + SHAFT
	local col = mix(ARROW, ARROW_HI, (sin(t * 7) + 1) * 0.25)
	-- outline pass (1 px bigger), then the fill
	for pass = 1, 2 do
		local grow = pass == 1 and 1 or 0
		local cc = pass == 1 and O or col
		for u = -grow, len - 1 + grow do
			local hw = halfWidth(max(0, min(len - 1, u))) + grow
			-- a row across the arrow at distance u from the tip
			local cx, cy = x + ax * u, y + ay * u
			if px ~= 0 then
				c:rect(cx - hw, cy, hw * 2 + 1, 1, cc)
			else
				c:rect(cx, cy - hw, 1, hw * 2 + 1, cc)
			end
		end
	end
end

-- how far an arrow reaches from its tip (to place a label behind it)
Tutorial.ARROW_LEN = HEAD + SHAFT + 5

-- one line of text on a dark panel; (cx, y) = top center, kept on screen
function Tutorial.label(c, text: string, cx: number, y: number, t: number, small: string?)
	local tw = Canvas.textWidth(text)
	local sw = small and Canvas.textWidth(small, 1, true) or 0
	local w = max(tw, sw) + 14
	local h = small and 28 or 18
	local x = floor(cx - w / 2)
	x = math.clamp(x, 2, W - 2 - w)
	local edge = mix(EDGE, WHITE, (sin(t * 7) + 1) * 0.2)
	c:rect(x - 1, y - 1, w + 2, h + 2, O)
	c:rect(x, y, w, h, edge)
	c:rect(x + 1, y + 1, w - 2, h - 2, BODY)
	c:text(text, x + floor(w / 2), y + 5, WHITE, T_C)
	if small then
		c:text(small, x + floor(w / 2), y + 17, ARROW, { align = "center", outline = O, small = true })
	end
	return x, w, h
end

-- pulsing frame around a button the arrow points at
function Tutorial.frame(c, r, t: number)
	local col = mix(ARROW, WHITE, (sin(t * 7) + 1) * 0.3)
	c:frame(r[1] - 2, r[2] - 2, r[3] + 4, r[4] + 4, col)
	c:frame(r[1] - 3, r[2] - 3, r[3] + 6, r[4] + 6, O)
end

return Tutorial
