-- Daily reward, leaderboard and controls overlays (Shop + Menu hosts)
ctx.data.ctlAsked = { pc = true, touch = true, pad = true } -- skip the first-launch control picker (pad.luau tests it)
local d = ctx.data
d.money = 1234
d.seeds = 3
d.unlocked = 2
d.earned = 345678
d.stock = { apple = 20 }
d.tree = { root = 1, juicer = 2, vendor = 1 }
for i = 1, 138 do d.pegs[i] = { tier = 0 } end
local function key(k)
	input.keys[k] = true
	frames(1)
end

-- 1. daily: claimable, streak 2 -> opens by itself on entering the shop
ctx.fakeDaily = { canClaim = true, streak = 2, next = 3, nextIn = 5000 }
ctx.go("Shop", {})
move(300, 150)
frames(70)
print("daily auto-open:", current.daily.open)
move(240, 188)
frames(20)
shot("panels_daily_open")
local money0, seeds0, earned0 = d.money, d.seeds, d.earned
click(240, 188) -- CLAIM
frames(14)
shot("panels_daily_claim_burst")
print("claimed: money +", d.money - money0, "seeds +", d.seeds - seeds0, "earned +", d.earned - earned0, "daily.streak", d.daily.streak)
frames(120)
shot("panels_daily_claimed")
key(Enum.KeyCode.Escape)
print("daily open after Esc:", current.daily.open)

-- 2. not claimable (countdown), opened by the gift button
ctx.fakeDaily = { canClaim = false, streak = 4, next = 4, nextIn = 5 * 3600 + 12 * 60 + 30 }
click(380, 17)
frames(20)
shot("panels_daily_wait")
key(Enum.KeyCode.ButtonB)
print("daily open after ButtonB:", current.daily.open)

-- 3. server down on claim -> TRY AGAIN
ctx.fakeDaily = { canClaim = true, streak = 6, next = 7, nextIn = 600 }
local realRequest = ctx.request
ctx.request = function(name, arg, cb)
	if name == "Daily" and arg == "claim" then cb(nil) return end
	realRequest(name, arg, cb)
end
click(380, 17)
frames(5)
click(240, 188)
frames(10)
shot("panels_daily_fail")
ctx.request = realRequest
click(10, 10) -- tap outside closes
frames(2)
print("daily open after outside tap:", current.daily.open)

-- 4. leaderboard: loading, then loaded with a long name and the player in the list
ctx.fakeBoard = { top = {
	{ rank = 1, name = "SliceMaster", value = 98765432 }, { rank = 2, name = "PeachLord", value = 1234567 },
	{ rank = 3, name = "dilyaTron", value = 345678 },
	{ rank = 4, name = "TheVeryLongestNinjaNameEverSeenHere", value = 45000 },
	{ rank = 5, name = "Ronin", value = 9100 }, { rank = 6, name = "kiwi_kid", value = 8000 },
	{ rank = 7, name = "x_X_Blade_X_x", value = 7500 }, { rank = 8, name = "Mango", value = 6000 },
	{ rank = 9, name = "AppleJack77", value = 1200 }, { rank = 10, name = "zz", value = 999 },
}, me = { name = "dilyaTron", value = 345678 } }
local pendingCb
ctx.request = function(name, arg, cb)
	if name == "Leaderboard" then pendingCb = cb return end
	realRequest(name, arg, cb)
end
click(418, 17)
frames(20)
shot("panels_board_loading")
pendingCb(ctx.fakeBoard)
frames(5)
move(300, 120)
frames(2)
shot("panels_board")
ctx.request = realRequest
key(Enum.KeyCode.Escape)
-- player not in the top 10
ctx.fakeBoard.me = { name = "Newbie", value = 1200 }
d.earned = 1500
click(418, 17)
frames(20)
shot("panels_board_you")
key(Enum.KeyCode.Escape)

-- 5. settings for each device
device("pc")
click(456, 17)
frames(20)
move(330, 120)
frames(2)
shot("panels_settings_pc")
click(325, 130) -- WASD
frames(5)
print("pc scheme:", d.settings.pc)
shot("panels_settings_pc_wasd")
click(250, 220) -- preset console (second row, left button = CURSOR)
frames(5)
print("pad scheme:", d.settings.pad, "touch:", d.settings.touch)
device("touch")
frames(5)
shot("panels_settings_touch")
device("pad")
move(170, 120)
frames(5)
shot("panels_settings_pad")
key(Enum.KeyCode.ButtonB)
print("settings open after ButtonB:", current.settings.open)
device("pc")

-- 6. shop with the buttons (PC, hover on the gift), then phone safe area + seeds
ctx.fakeDaily = { canClaim = true, streak = 1, next = 2, nextIn = 100 }
require({ __mod = "Daily" }).refresh(ctx)
move(380, 17)
frames(5)
shot("panels_shop_pc")
ctx.safe.x, ctx.safe.y = 100, 48
d.seeds = 12
device("touch")
frames(5)
shot("panels_shop_phone")
click(456, 17)
frames(10)
shot("panels_settings_phone")
key(Enum.KeyCode.Escape)
click(418, 17)
frames(10)
shot("panels_board_phone")
key(Enum.KeyCode.Escape)
click(380, 17)
frames(10)
shot("panels_daily_phone")
key(Enum.KeyCode.Escape)

-- 7. menu with the corner buttons
device("pc")
ctx.safe.x, ctx.safe.y = 0, 0
ctx.go("Menu")
move(436, 17)
frames(40)
shot("panels_menu")
click(463, 17)
frames(10)
shot("panels_menu_settings")
key(Enum.KeyCode.ButtonB)
print("menu settings open after ButtonB:", current.settings.open)
click(433, 17)
frames(10)
shot("panels_menu_board")
key(Enum.KeyCode.Escape)
ctx.safe.x, ctx.safe.y = 100, 48
device("touch")
frames(40)
shot("panels_menu_phone")
