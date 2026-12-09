-- QUESTS overlay: fresh save, mid save (some claimable / claimed), claim click, scroll (wheel, drag, touch), phone
local Quests = require({ __mod = "Quests" })
local wall = Art.wall()
local q = Quests.new(ctx)
local host = {
	update = function(_, dt, inp) q:update(dt, inp) end,
	draw = function(_, c)
		c:setOffset(0, 0)
		c:copyFrom(wall)
		q:draw(c)
		if not input.touch then c:blit(Art.get("cursor"), math.floor(input.x), math.floor(input.y)) end
	end,
}
current = host
local d = ctx.data
local function key(k) input.keys[k] = true; frames(1) end

-- 1. fresh save (old save without counters / quests)
d.counters = nil
d.quests = nil
d.runs = 0
d.earned = 0
d.unlocked = 1
d.tree = { root = 1 }
print("claimable fresh:", Quests.claimable(ctx))
q:show()
move(300, 40)
frames(20)
shot("quests_fresh")
key(Enum.KeyCode.Escape)
print("open after Esc:", q.open)

-- 2. mid save
d.counters = { kills = 1350, hits = 6200, bosses = 3, crits = 40, giants = 12, items = 30, stars = 4, seeds = 9 }
d.quests = { kills1 = true, hits1 = true, bosses1 = true }
d.runs = 14
d.earned = 2500000
d.unlocked = 3
d.tree = { root = 1, dmg = 10, spd = 5, stam = 6, juicer = 3 }
d.money = 5000
d.seeds = 3
print("claimable mid:", Quests.claimable(ctx))
q:show()
move(240, 100)
frames(20)
shot("quests_mid")
-- hover a claim button (mouse)
local row1y = 62 + 6 + 12
move(30 + 8 + 389 - 74 - 6 + 30, row1y)
frames(3)
shot("quests_mid_hover")
local m0, s0, e0 = d.money, d.seeds, d.earned
click(30 + 8 + 389 - 74 - 6 + 30, row1y)
frames(10)
shot("quests_claim_burst")
print("after claim: money +", d.money - m0, "seeds +", d.seeds - s0, "earned +", d.earned - e0)
local list = {}
for k in d.quests do table.insert(list, k) end
table.sort(list)
print("claimed:", table.concat(list, ","), "claimable now:", Quests.claimable(ctx))
frames(80)
shot("quests_claimed")
-- 3. wheel scroll
input.wheel = -3
frames(1)
frames(5)
shot("quests_wheel")
input.wheel = -20
frames(1)
frames(5)
shot("quests_bottom")
-- 4. drag back up with the mouse (press, move, release) -> no claim
input.x, input.y = 240, 120
input.down, input.pressed = true, true
frames(1)
input.pressed = false
for i = 1, 10 do input.y = 120 + i * 12; frames(1) end
input.down, input.released = false, true
frames(1)
frames(3)
shot("quests_dragged")
key(Enum.KeyCode.Escape)

-- 5. phone: safe area, touch drag, tap a row to claim
ctx.safe.x, ctx.safe.y = 100, 48
device("touch")
d.counters.kills = 25000
d.counters.crits = 150
q:show()
frames(20)
shot("quests_phone")
touchDown(200, 220)
frames(1)
for i = 1, 8 do touchMove(200, 220 - i * 10); frames(1) end
touchUp()
frames(5)
shot("quests_phone_scrolled")
-- scroll back and tap the first row (anywhere on it) on touch
input.wheel = 30
frames(2)
local s1 = d.seeds
click(120, row1y)
frames(10)
print("touch row tap claimed seeds +", d.seeds - s1)
shot("quests_phone_claim")
key(Enum.KeyCode.Escape)

-- 6. late save: everything done
ctx.safe.x, ctx.safe.y = 0, 0
device("pc")
d.quests = {}
for _, qq in Config.Quests do d.quests[qq.id] = true end
d.quests.tree4 = nil
q:show()
move(400, 30)
frames(20)
shot("quests_late")
move(240, 150)
input.wheel = -30
frames(3)
shot("quests_late_bottom")
