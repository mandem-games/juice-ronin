-- Gamepad focus (no cursor) in the menu and shop, button binds, the first-launch control picker, the "REBIRTH
-- READY!" offer and the bigger icon buttons (2026-12-08).
--   python -I -X utf8 tools/shot.py tools/shots/pad.luau
ctx.fakeDaily.canClaim = false
local d = ctx.data
local KC = Enum.KeyCode
local fails = 0
local function check(cond, msg)
	print((cond and "OK   " or "FAIL ") .. msg)
	if not cond then fails += 1 end
end
local function key(k) input.keys[k] = true; frames(1) end
-- D-pad press: held for one frame, then released
local function dpad(dir, n)
	local k = ({ up = KC.DPadUp, down = KC.DPadDown, left = KC.DPadLeft, right = KC.DPadRight })[dir]
	for _ = 1, n or 1 do
		input.held[k] = true
		frames(1)
		input.held[k] = nil
		frames(2)
	end
end
-- ButtonA: press one frame, release the next (Game.client turns A into down / pressed / released)
local function pressA()
	input.keys[KC.ButtonA] = true
	input.down, input.pressed = true, true
	frames(1)
	input.pressed = false
	input.down, input.released = false, true
	frames(1)
	input.released = false
end
local function focus(sc) return sc.nav.focus end

------------------------------------------------------------------ 1. first launch: control picker (pad)
device("pad")
ctx.go("Menu")
local menu = current
frames(40)
check(menu.settings.open and menu.settings.first, "first launch on pad: the control picker opens by itself")
check(menu.settings.title == "CHOOSE CONTROLS", "picker title CHOOSE CONTROLS")
shot("pad_picker")
print("picker starts on", tostring(focus(menu)))
dpad("left")
check(focus(menu) == "pad:cursor", "left = CURSOR option")
dpad("right")
check(focus(menu) == "pad:move", "right = STICK option")
dpad("left")
pressA()
frames(30)
check(d.settings.pad == "cursor", "A picks CURSOR for the pad: " .. tostring(d.settings.pad))
check(not menu.settings.open and d.ctlAsked.pad == true, "picker closes and is remembered")
frames(30)
check(not menu.settings.open, "it does not come back")
shot("pad_menu")
check(focus(menu) ~= nil, "menu buttons get the focus: " .. tostring(focus(menu)))
-- SETTINGS opened later is the full panel again
d.settings.pad = "move"

------------------------------------------------------------------ 1b. picker on a phone (screenshot only)
d.ctlAsked = { pad = true }
device("touch")
ctx.go("Menu")
frames(40)
check(current.settings.open and current.settings.first, "phone: picker opens on its first launch too")
shot("pad_picker_phone")
current.settings:close()
check(d.ctlAsked.touch == true, "closing the picker keeps the default and marks it asked")
d.ctlAsked = { pc = true, touch = true, pad = true }

------------------------------------------------------------------ 2. shop on the pad
device("pad")
d.money = 3.2e7
d.seeds = 17
d.unlocked = 4
d.map = 4
d.tut = 99
d.stock = { peach = 40, coconut = 60 }
d.tree = { root = 1, dmg = 10, juicer = 6, spout = 2, vendor = 1, lucky = 3, silver = 8, gold = 8, ruby = 6 }
d.bosses = { true, true, true }
for i = 1, 138 do d.pegs[i] = { tier = (i * 5) % 4 } end
ctx.noRebirthOffer = true
local went
local goWipe = ctx.goWipe
ctx.goWipe = function(name) went = name end -- the driver's goWipe would switch scenes inside a frame
ctx.go("Shop", {})
local sc = current
frames(60)
check(focus(sc) == "hunt", "shop opens with GO HUNT focused: " .. tostring(focus(sc)))
check(input.captureStick == true, "the stick drives the focus (no cursor)")
shot("pad_shop")
dpad("down")
check(focus(sc) == "blades", "down from GO HUNT -> blades (under its middle): " .. tostring(focus(sc)))
dpad("left")
check(focus(sc) == "quests", "left -> quests: " .. tostring(focus(sc)))
dpad("right")
dpad("up", 2)
print("up x2 from blades ->", tostring(focus(sc)))
dpad("left", 3)
print("left x3 ->", tostring(focus(sc)))
shot("pad_shop_moved")
-- A on the focused quests button opens it
sc.nav.focus = "quests"
frames(2)
pressA()
frames(10)
check(sc.quests.open, "A on the quests button opens QUESTS")
shot("pad_quests")
print("quests focus on open", tostring(focus(sc)))
for _ = 1, 3 do
	dpad("down")
	frames(20)
	print("  down ->", tostring(focus(sc)), "scroll", math.floor(sc.quests.scroll), "/", sc.quests.maxScroll)
end
check(sc.quests.scroll > 0 and focus(sc) ~= "close", "D-pad down scrolls the quest list (no jump to the X)")
shot("pad_quests_scrolled")
for _ = 1, 4 do dpad("up"); frames(20) end
print("  up x4 ->", tostring(focus(sc)), "scroll", math.floor(sc.quests.scroll))
check(sc.quests.scroll == 0, "D-pad up scrolls back to the top")
key(KC.ButtonB)
frames(5)
check(not sc.quests.open, "B closes it")
check(focus(sc) == "quests", "focus comes back to the quests button")

-- Y: upgrades tree, focus on the root, D-pad walks the nodes, A buys, B goes back
key(KC.ButtonY)
frames(10)
check(sc.tree.open, "Y opens UPGRADES")
check(focus(sc) == "node:root", "tree focus starts on the root node: " .. tostring(focus(sc)))
shot("pad_tree")
local path = {}
for _, dir in { "down", "down", "right" } do
	dpad(dir)
	table.insert(path, tostring(focus(sc)) .. (sc.tree.open and "" or "(closed)"))
end
print("tree walk:", table.concat(path, " "))
check(string.sub(tostring(focus(sc)), 1, 5) == "node:", "the walk stays on tree nodes: " .. tostring(focus(sc)))
local id = string.sub(tostring(focus(sc)), 6)
local lv0 = d.tree[id] or 0
local m0 = d.money
pressA()
frames(5)
print("buy", id, "level", lv0, "->", d.tree[id] or 0, "money", m0, "->", d.money)
check((d.tree[id] or 0) == lv0 + 1 or d.money == m0, "A on a node buys it (or is refused): " .. tostring(id))
shot("pad_tree_walk")
-- far walk: the camera follows the focus off the viewport
local cam0x, cam0y = sc.tree.camX, sc.tree.camY
dpad("down", 2)
print("cam", cam0x, cam0y, "->", sc.tree.camX, sc.tree.camY, "focus", tostring(focus(sc)))
local fx, fy = input.x, input.y
check(string.sub(tostring(focus(sc)), 1, 5) == "node:" and fx >= 96 and fx <= 356 and fy >= 30 and fy <= 264, "focused node below the view: camera follows, node inside the view")
shot("pad_tree_far")
key(KC.ButtonB)
frames(5)
check(not sc.tree.open, "B closes UPGRADES")

-- RB store, LB / RB tabs, D-pad scroll
key(KC.ButtonR1)
frames(10)
check(sc.store.open, "RB opens the STORE")
shot("pad_store")
local tab0 = sc.store.tab
key(KC.ButtonR1)
frames(3)
check(sc.store.tab ~= tab0, "RB in the store: next tab (" .. tab0 .. " -> " .. sc.store.tab .. ")")
key(KC.ButtonL1)
frames(3)
check(sc.store.tab == tab0, "LB: back to " .. tab0)
dpad("down", 8)
print("store focus", tostring(focus(sc)), "scroll", sc.store.scroll, "/", sc.store.maxScroll)
check(sc.store.scroll > 0 or sc.store.maxScroll == 0, "moving down the list scrolls it")
shot("pad_store_scrolled")
dpad("up", 12)
print("store focus after up", tostring(focus(sc)), "scroll", sc.store.scroll)
key(KC.ButtonB)
frames(5)
check(not sc.store.open, "B closes the store")

-- LB maps
key(KC.ButtonL1)
frames(10)
check(sc.map.open, "LB opens the map panel")
shot("pad_map")
key(KC.ButtonB)
frames(5)
check(not sc.map.open, "B closes it")

-- seed vendor through the focus
sc.nav.focus = "vend"
frames(2)
pressA()
frames(10)
check(sc.vendOpen, "A on the vending machine opens the SEED VENDOR")
print("vend focus", tostring(focus(sc)))
dpad("right")
shot("pad_vending")
key(KC.ButtonB)
frames(5)
check(not sc.vendOpen, "B closes the vendor")

-- X: GO HUNT (the driver's goWipe would switch scenes inside the frame: record it instead)
key(KC.ButtonX)
check(went == "Hunt", "X = GO HUNT")
ctx.goWipe = goWipe

------------------------------------------------------------------ 3. rebirth offer
ctx.noRebirthOffer = nil
d.rebirths = 0
d.rbOffer = nil
d.bosses = {}
for m = 1, Config.rebirthNeed(0) do d.bosses[m] = true end
d.unlocked = Config.rebirthNeed(0) + 1
device("pc")
ctx.go("Shop", {})
sc = current
frames(90)
check(sc.rebirth.open and sc.rebirth.title == "REBIRTH READY!", "rebirth goal met -> REBIRTH READY! opens by itself")
check(d.rbOffer == 0, "offer remembered for this rebirth level")
shot("pad_rebirth_offer")
key(KC.Escape)
frames(5)
ctx.go("Shop", {})
sc = current
frames(90)
check(not sc.rebirth.open, "the offer is not repeated after closing it")
sc.rebirth:show()
frames(3)
check(sc.rebirth.title == "REBIRTH", "opened by hand: plain REBIRTH title")
key(KC.Escape)
frames(5)

------------------------------------------------------------------ 4. bigger icon buttons (pc hover + phone)
move(418, 249)
frames(5)
check(sc.hover == "blades", "blades button under (418, 249)")
move(456, 17)
frames(5)
check(sc.hover == "set", "settings button top right (456, 17)")
move(300, 150)
frames(3)
shot("pad_buttons_pc")

print(fails == 0 and "PAD OK" or ("PAD FAILS " .. fails))
