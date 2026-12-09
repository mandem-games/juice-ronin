-- BLADES overlay: fresh save, mid save (some owned), equip click, locked tap, late save (all owned), phone
local Blades = require({ __mod = "Blades" })
local wall = Art.wall()
local b = Blades.new(ctx)
current = {
	update = function(_, dt, inp) b:update(dt, inp) end,
	draw = function(_, c)
		c:setOffset(0, 0)
		c:copyFrom(wall)
		b:draw(c)
		if not input.touch then c:blit(Art.get("cursor"), math.floor(input.x), math.floor(input.y)) end
	end,
}
local d = ctx.data
local function key(k) input.keys[k] = true; frames(1) end
local function tile(i) -- center of tile i
	local PX, PY, TW, TH = 18, 18, 140, 62
	local col, row = (i - 1) % 3, (i - 1) // 3
	return PX + 8 + col * 144 + 70, PY + 46 + row * 66 + 31
end

-- 1. fresh (old save without blades fields)
d.blades = nil
d.blade = nil
b:show()
move(300, 30)
frames(20)
shot("blades_fresh")
print("damage mult fresh:", ctx.stats().damageMult)
key(Enum.KeyCode.Escape)

-- 2. mid: meadow + frost + ember owned, bamboo equipped
d.blades = { meadow = true, frost = true, ember = true }
d.blade = "bamboo"
b:show()
local x, y = tile(4)
move(x, y)
frames(20)
shot("blades_mid_hover")
click(x, y)
frames(6)
shot("blades_equip_burst")
print("equipped:", d.blade, "damageMult:", ctx.stats().damageMult, "crit:", ctx.stats().critChance)
frames(40)
shot("blades_equipped")
-- locked tap: nothing changes
x, y = tile(7)
click(x, y)
frames(4)
shot("blades_locked_tap")
print("after locked tap:", d.blade)
-- tap the equipped one again: stays
x, y = tile(4)
click(x, y)
frames(2)
print("after re-tap:", d.blade)
key(Enum.KeyCode.ButtonB)

-- 3. late: all owned, crown equipped
d.blades = {}
for _, bl in Config.Blades do d.blades[bl.id] = true end
d.blade = "crown"
b:show()
move(240, 30)
frames(20)
shot("blades_late")

-- 4. phone (touch, safe area)
key(Enum.KeyCode.Escape)
ctx.safe.x, ctx.safe.y = 100, 48
device("touch")
d.blades = { meadow = true }
d.blade = "frost" -- not owned -> treated as bamboo
b:show()
frames(20)
shot("blades_phone")
x, y = tile(2)
click(x, y)
frames(30)
print("touch equip:", d.blade)
shot("blades_phone_equipped")
click(5, 5) -- tap outside closes
frames(2)
print("open after outside tap:", b.open)
