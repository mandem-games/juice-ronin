--!native
-- Own bold pixel font, drawn on a 5x7 grid and built into two sizes: big 6x9 and small 6x7.
-- Uppercase; lowercase maps to uppercase except "x" for multipliers. Rows are 5-bit numbers, MSB = left.
local Font = {}

local BIG: { [string]: { number } } = {
	A = { 14, 17, 17, 31, 17, 17, 17 }, B = { 30, 17, 17, 30, 17, 17, 30 }, C = { 14, 17, 16, 16, 16, 17, 14 },
	D = { 28, 18, 17, 17, 17, 18, 28 }, E = { 31, 16, 16, 30, 16, 16, 31 }, F = { 31, 16, 16, 30, 16, 16, 16 },
	G = { 14, 17, 16, 23, 17, 17, 15 }, H = { 17, 17, 17, 31, 17, 17, 17 }, I = { 14, 4, 4, 4, 4, 4, 14 },
	J = { 7, 2, 2, 2, 2, 18, 12 }, K = { 17, 18, 20, 24, 20, 18, 17 }, L = { 16, 16, 16, 16, 16, 16, 31 },
	M = { 17, 27, 21, 21, 17, 17, 17 }, N = { 17, 17, 25, 21, 19, 17, 17 }, O = { 14, 17, 17, 17, 17, 17, 14 },
	P = { 30, 17, 17, 30, 16, 16, 16 }, Q = { 14, 17, 17, 17, 21, 18, 13 }, R = { 30, 17, 17, 30, 20, 18, 17 },
	S = { 15, 16, 16, 14, 1, 1, 30 }, T = { 31, 4, 4, 4, 4, 4, 4 }, U = { 17, 17, 17, 17, 17, 17, 14 },
	V = { 17, 17, 17, 17, 17, 10, 4 }, W = { 17, 17, 17, 21, 21, 21, 10 }, X = { 17, 17, 10, 4, 10, 17, 17 },
	Y = { 17, 17, 10, 4, 4, 4, 4 }, Z = { 31, 1, 2, 4, 8, 16, 31 },
	["0"] = { 14, 17, 19, 21, 25, 17, 14 }, ["1"] = { 4, 12, 4, 4, 4, 4, 14 }, ["2"] = { 14, 17, 1, 2, 4, 8, 31 },
	["3"] = { 31, 2, 4, 2, 1, 17, 14 }, ["4"] = { 2, 6, 10, 18, 31, 2, 2 }, ["5"] = { 31, 16, 30, 1, 1, 17, 14 },
	["6"] = { 6, 8, 16, 30, 17, 17, 14 }, ["7"] = { 31, 1, 2, 4, 8, 8, 8 }, ["8"] = { 14, 17, 17, 14, 17, 17, 14 },
	["9"] = { 14, 17, 17, 15, 1, 2, 12 },
	["."] = { 0, 0, 0, 0, 0, 12, 12 }, [","] = { 0, 0, 0, 0, 12, 4, 8 }, [":"] = { 0, 12, 12, 0, 12, 12, 0 },
	["!"] = { 4, 4, 4, 4, 4, 0, 4 }, ["?"] = { 14, 17, 1, 2, 4, 0, 4 }, ["%"] = { 24, 25, 2, 4, 8, 19, 3 },
	["+"] = { 0, 4, 4, 31, 4, 4, 0 }, ["-"] = { 0, 0, 0, 31, 0, 0, 0 }, ["/"] = { 0, 1, 2, 4, 8, 16, 0 },
	["("] = { 2, 4, 8, 8, 8, 4, 2 }, [")"] = { 8, 4, 2, 2, 2, 4, 8 }, ["'"] = { 4, 4, 8, 0, 0, 0, 0 },
	["$"] = { 4, 15, 20, 14, 5, 30, 4 }, ["<"] = { 2, 4, 8, 16, 8, 4, 2 }, [">"] = { 8, 4, 2, 1, 2, 4, 8 },
	["#"] = { 10, 10, 31, 10, 31, 10, 10 }, ["="] = { 0, 0, 31, 0, 31, 0, 0 }, ["*"] = { 0, 4, 21, 14, 21, 4, 0 },
	["_"] = { 0, 0, 0, 0, 0, 0, 31 }, ["x"] = { 0, 0, 17, 10, 4, 10, 17 }, ["\""] = { 10, 10, 0, 0, 0, 0, 0 },
	["["] = { 14, 8, 8, 8, 8, 8, 14 }, ["]"] = { 14, 2, 2, 2, 2, 2, 14 }, ["&"] = { 12, 18, 20, 8, 21, 18, 13 },
	["^"] = { 4, 10, 17, 0, 0, 0, 0 }, ["~"] = { 0, 0, 8, 21, 2, 0, 0 },
}

-- Hand-drawn bold glyphs where auto-bolding would fill the counters (rows are `cols`-bit numbers).
local OVERRIDE: { [string]: { cols: number, rows: { number } } } = {
	M = { cols = 7, rows = { 99, 119, 127, 107, 99, 99, 99 } },
	W = { cols = 7, rows = { 99, 99, 99, 107, 127, 119, 99 } },
	N = { cols = 6, rows = { 51, 59, 59, 55, 55, 51, 51 } },
}
-- glyphs that stay 1px thin (punctuation would turn into blobs)
local THIN = { ["."] = true, [","] = true, [":"] = true, ["'"] = true, ["\""] = true, ["%"] = true, ["#"] = true,
	["&"] = true, ["*"] = true, ["~"] = true, ["^"] = true, ["("] = true, [")"] = true, ["["] = true, ["]"] = true }

-- Two sizes from one design (bold = every vertical stroke 2px):
--   big   6x9  (rows 1 and 4 doubled)  main text, buttons
--   small 6x7                           numbers on icons, bins, tags
local function build(ch: string, rows5: { number }, tall: boolean)
	local cols, rows = 5, rows5
	local o = OVERRIDE[ch]
	if o then
		cols, rows = o.cols, o.rows
	elseif not THIN[ch] then
		local b = {}
		for i, r in rows do b[i] = bit32.bor(bit32.lshift(r, 1), r) end
		cols, rows = 6, b
	end
	if tall then
		local t = {}
		for i, r in rows do
			table.insert(t, r)
			if i == 2 or i == 5 then table.insert(t, r) end
		end
		rows = t
	end
	return cols, rows
end

-- trimmed columns per glyph
local function measure(rows: { number }, cols: number): (number, number)
	local lo, hi = cols, -1
	for _, r in rows do
		for c = 0, cols - 1 do
			if bit32.band(r, bit32.lshift(1, cols - 1 - c)) ~= 0 then
				if c < lo then lo = c end
				if c > hi then hi = c end
			end
		end
	end
	if hi < 0 then return 0, 0 end
	return lo, hi - lo + 1
end

local META = { big = {}, small = {} }
for ch, rows5 in BIG do
	for set, tall in { big = true, small = false } do
		local cols, rows = build(ch, rows5, tall)
		local lo, w = measure(rows, cols)
		META[set][ch] = { rows = rows, lo = lo, w = w, cols = cols }
	end
end

local function glyph(ch: string, small: boolean?)
	local m = small and META.small or META.big
	return m[ch] or m[string.upper(ch)]
end

local SPACE, SMALL_SPACE = 4, 3
function Font.width(str: string, small: boolean?): number
	local w = 0
	for i = 1, #str do
		local ch = string.sub(str, i, i)
		if ch == " " then
			w += small and SMALL_SPACE or SPACE
		else
			local g = glyph(ch, small)
			w += (g and g.w or 4) + 1
		end
	end
	return math.max(0, w - 1)
end

Font.HEIGHT, Font.SMALL_HEIGHT = 9, 7

function Font.draw(canvas, str: string, x: number, y: number, c: number, scale: number, small: boolean?)
	local cx = x
	for i = 1, #str do
		local ch = string.sub(str, i, i)
		if ch == " " then
			cx += (small and SMALL_SPACE or SPACE) * scale
		else
			local g = glyph(ch, small)
			if g then
				for r, bits in g.rows do
					if bits ~= 0 then
						for col = 0, g.w - 1 do
							if bit32.band(bits, bit32.lshift(1, g.cols - 1 - (col + g.lo))) ~= 0 then
								if scale == 1 then
									canvas:px(cx + col, y + r - 1, c)
								else
									canvas:rect(cx + col * scale, y + (r - 1) * scale, scale, scale, c)
								end
							end
						end
					end
				end
				cx += (g.w + 1) * scale
			else
				cx += 5 * scale
			end
		end
	end
end

-- 1234 -> "1.2K"; keeps up to 3 significant digits
function Font.num(n: number): string
	n = math.floor(n + 0.5)
	local a = math.abs(n)
	-- maps 9-22 reach ~1e20 coins (2026-12-08): short scale up to decillion
	local units = { { 1e33, "Dc" }, { 1e30, "No" }, { 1e27, "Oc" }, { 1e24, "Sp" }, { 1e21, "Sx" }, { 1e18, "Qi" }, { 1e15, "Q" },
		{ 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	if a >= 1e36 then return string.format("%.2e", n) end
	for _, u in units do
		if a >= u[1] then
			local v = n / u[1]
			local s
			if math.abs(v) >= 100 then s = string.format("%d", math.floor(v)) elseif math.abs(v) >= 10 then s = string.format("%.1f", math.floor(v * 10) / 10) else s = string.format("%.2f", math.floor(v * 100) / 100) end
			if string.find(s, ".", 1, true) then
				s = s:gsub("0+$", ""):gsub("%.$", "")
			end
			return s .. u[2]
		end
	end
	return tostring(n)
end

return Font
