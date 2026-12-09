--!native
-- Shared pixel effects: particles, floating numbers/text, slash arcs, rings, screen shake.
-- Usage: local fx = Fx.new(); fx:burst(x,y,color,n); fx:number(x,y,"+25",color); fx:update(dt); fx:draw(canvas)
local Canvas = require(script.Parent.Canvas)

local Fx = {}
Fx.__index = Fx

local MAX_PARTS, MAX_TEXTS = 900, 120

function Fx.new()
	return setmetatable({ parts = {}, texts = {}, arcs = {}, rings = {}, shakeT = 0, shakeA = 0, sx = 0, sy = 0 }, Fx)
end

-- particle: square pixels; size 1..3; g = gravity px/s^2; drag 0..1 per second kept
function Fx:particle(x, y, vx, vy, color, life, size, g)
	if #self.parts >= MAX_PARTS then table.remove(self.parts, 1) end
	table.insert(self.parts, { x = x, y = y, vx = vx, vy = vy, c = color, life = life, t = life, s = size or 1, g = g or 0 })
end

-- juice splash: n particles of a color flying outward (+ a few darker ones)
function Fx:burst(x, y, color, n, speed, g)
	speed = speed or 70
	local dark = Canvas.mix(color, Canvas.OUTLINE, 0.35)
	for i = 1, n do
		local a = math.random() * math.pi * 2
		local v = speed * (0.3 + math.random() * 0.9)
		self:particle(x, y, math.cos(a) * v, math.sin(a) * v, i % 4 == 0 and dark or color,
			0.25 + math.random() * 0.45, math.random() < 0.3 and 2 or 1, g or 0)
	end
end

-- directional spray (e.g. along a slash)
function Fx:spray(x, y, dirx, diry, color, n, speed)
	speed = speed or 90
	for _ = 1, n do
		local a = math.atan2(diry, dirx) + (math.random() - 0.5) * 1.2
		local v = speed * (0.4 + math.random())
		self:particle(x, y, math.cos(a) * v, math.sin(a) * v, color, 0.2 + math.random() * 0.35, math.random() < 0.4 and 2 or 1, 0)
	end
end

-- floating text: rises and fades (dither). small = 6x7 bold font
function Fx:number(x, y, str, color, opts)
	if #self.texts >= MAX_TEXTS then table.remove(self.texts, 1) end
	table.insert(self.texts, {
		x = x, y = y, s = str, c = color, life = (opts and opts.life) or 0.8, t = (opts and opts.life) or 0.8,
		small = not (opts and opts.big), scale = (opts and opts.scale) or 1, vy = (opts and opts.vy) or -28,
	})
end

-- slash arc: crescent centered at (x,y), radius r, facing angle a, thickness 3; lives 0.12 s
function Fx:arc(x, y, r, a, color, life)
	table.insert(self.arcs, { x = x, y = y, r = r, a = a, c = color or Canvas.WHITE, life = life or 0.14, t = life or 0.14 })
end

function Fx:ring(x, y, r0, r1, color, life)
	table.insert(self.rings, { x = x, y = y, r0 = r0, r1 = r1, c = color or Canvas.WHITE, life = life or 0.3, t = life or 0.3 })
end

function Fx:shake(amount, time)
	if amount > self.shakeA or self.shakeT <= 0 then
		self.shakeA, self.shakeT = amount, time or 0.15
	end
end

function Fx:update(dt)
	local parts = self.parts
	local i = 1
	while i <= #parts do
		local p = parts[i]
		p.t -= dt
		if p.t <= 0 then
			parts[i] = parts[#parts]
			parts[#parts] = nil
		else
			p.vy += p.g * dt
			p.vx *= (1 - 3 * dt)
			if p.g == 0 then p.vy *= (1 - 3 * dt) end
			p.x += p.vx * dt
			p.y += p.vy * dt
			i += 1
		end
	end
	for _, list in { self.texts, self.arcs, self.rings } do
		local j = 1
		while j <= #list do
			local o = list[j]
			o.t -= dt
			if o.t <= 0 then
				table.remove(list, j)
			else
				if o.vy then o.y += o.vy * dt; o.vy *= (1 - 2.5 * dt) end
				j += 1
			end
		end
	end
	if self.shakeT > 0 then
		self.shakeT -= dt
		self.sx = math.random(-1, 1) * math.ceil(self.shakeA)
		self.sy = math.random(-1, 1) * math.ceil(self.shakeA)
	else
		self.sx, self.sy = 0, 0
	end
end

function Fx:draw(c)
	for _, rg in self.rings do
		local k = 1 - rg.t / rg.life
		c:ring(rg.x, rg.y, rg.r0 + (rg.r1 - rg.r0) * k, rg.c, 1 - k * 0.8)
	end
	for _, a in self.arcs do
		local k = a.t / a.life
		-- crescent: outer edge of a disc, 120 degrees wide, 3px thick at center
		local steps = math.floor(a.r * 2.4)
		for s = 0, steps do
			local u = s / steps
			local ang = a.a - 1.05 + 2.1 * u
			local th = math.floor(3 * math.sin(u * math.pi) * k + 0.6)
			for d = 0, th do
				local rr = a.r - d
				c:px(a.x + math.cos(ang) * rr, a.y + math.sin(ang) * rr, d == 0 and a.c or Canvas.mix(a.c, Canvas.rgb(200, 230, 255), 0.5))
			end
		end
	end
	for _, p in self.parts do
		if p.t > p.life * 0.25 or (math.floor(p.t * 30) % 2 == 0) then
			if p.s == 1 then c:px(p.x, p.y, p.c) else c:rect(p.x, p.y, p.s, p.s, p.c) end
		end
	end
	for _, t in self.texts do
		local k = t.t / t.life
		if k > 0.3 or math.floor(t.t * 25) % 2 == 0 then
			c:text(t.s, t.x, t.y, t.c, { align = "center", small = t.small, scale = t.scale, outline = Canvas.OUTLINE })
		end
	end
end

return Fx
