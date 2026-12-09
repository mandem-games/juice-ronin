"""Headless render test: run scenes in luau.exe (no Studio) and save frames as PNG.
  python tools/shot.py tools/shots/hunt.luau         -> tools/out/shots/<tag>.png (2x nearest)
The driver script runs after all JuiceRonin modules are bundled. It can use:
  ctx (same fields as in Game.client), canvas, input, Config, Art, Canvas
  frames(n, dt?)    -- run n frames of current scene (update+draw), default dt 1/60
  shot(tag)         -- save the current canvas
  click(x, y)       -- set input to a click at canvas coords for the next frame
  move(x, y)        -- move the mouse
  device(d)         -- "pc" | "touch" | "pad"; input.scheme follows data.settings[d]
  stick(x, y)       -- move vector (WASD / left stick / on-screen joystick result), -1..1
  touchDown(x, y) / touchMove(x, y) / touchUp()   -- a held finger (for drags and the joystick)
  ctx.request is stubbed: ctx.fakeDaily / ctx.fakeBoard hold the fake server answers.
Sfx is stubbed. Prints from the game come through, errors fail the run.
"""
import glob, os, subprocess, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JR = os.path.join(ROOT, "src", "ReplicatedStorage", "JuiceRonin")
LUAU = "C:/Dev/VoxelWorld/tools/bin/luau.exe"
OUT = os.path.join(ROOT, "tools", "out", "shots")

PRELUDE = r'''
Vector2 = { new = function(x, y) return { X = x, Y = y } end, zero = { X = 0, Y = 0 } }
Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, v) return k .. "." .. v end })
end })
warn = function(...) print("WARN", ...) end
local __src, __cache = {}, {}
local Folder, Scenes
local function mkref(name) return { __mod = name } end
Scenes = setmetatable({}, { __index = function(_, k) return mkref("Scenes/" .. k) end })
Folder = setmetatable({ Scenes = Scenes }, { __index = function(_, k) return mkref(k) end })
rawset(Scenes, "Parent", Folder)
local __require = require
function require(r)
	if type(r) == "table" and r.__mod then
		local n = r.__mod
		if __cache[n] == nil then
			assert(__src[n], "missing module " .. n)
			__cache[n] = __src[n]({ Parent = string.find(n, "/") and Scenes or Folder, Name = n })
		end
		return __cache[n]
	end
	return __require(r)
end
'''

DRIVER_HEAD = r'''
local Canvas = require(Folder.Canvas)
local Config = require(Folder.Config)
local Art = require(Folder.Art)
local canvas = Canvas.new()
local input = { x = 240, y = 135, down = false, pressed = false, released = false, wheel = 0, keys = {}, held = {},
	dx = 0, dy = 0, touch = false, rdown = false, rpressed = false, device = "pc", scheme = "cursor", moveX = 0, moveY = 0 }
local data = Config.newData()
data.tut = 99 -- tutorial off in old drivers; tutorial drivers set data.tut = 1
local ctx = { data = data, canvas = canvas, input = input, time = 0, wipe = 0, safe = { x = 0, y = 0 } }
ctx.save = function() end
ctx.sfx = function() end
ctx.music = function() end
ctx.setVolumes = function() end
-- server stand-in: ctx.request answers at once (set ctx.fakeDaily / ctx.fakeBoard in a driver to change it)
ctx.fakeDaily = { canClaim = true, streak = 2, next = 3, nextIn = 5000 }
ctx.fakeBoard = { top = {
	{ rank = 1, name = "SliceMaster", value = 98765432 }, { rank = 2, name = "PeachLord", value = 1234567 },
	{ rank = 3, name = "dilyaTron", value = 345678 }, { rank = 4, name = "melonfan_2011", value = 45000 },
	{ rank = 5, name = "Ronin", value = 9100 },
}, me = { name = "dilyaTron", value = 345678 } }
ctx.request = function(name, arg, cb)
	local res
	if name == "Daily" then
		res = table.clone(ctx.fakeDaily)
		if arg == "claim" and res.canClaim then
			local coins, seeds = Config.dailyReward(data, res.next)
			res.claimed = { day = res.next, coins = coins, seeds = seeds }
			res.daily = { day = 1, streak = res.next }
			res.streak, res.canClaim = res.next, false
			ctx.fakeDaily = { canClaim = false, streak = res.next, next = res.next, nextIn = 80000 }
		end
	elseif name == "Leaderboard" then
		res = ctx.fakeBoard
	end
	if cb then cb(res) end
end
-- premium stand-in: ctx.buy grants instantly (like Studio DevGrant)
local Premium = require(Folder.Premium)
ctx.premium = Premium.newState()
ctx.stats = function(run) ctx.premium.now = os.time(); return Config.stats(data, run, ctx.premium) end
ctx.has = function(k) if k == "club" then return ctx.premium.club end return ctx.premium.passes[k] == true end
ctx.boostLeft = function(k) return math.max(0, (ctx.premium.boosts[k] or 0) - os.time()) end
ctx.canBuy = function(k) return (Premium.find(k)) ~= nil end
ctx.buy = function(k)
	local kind, item = Premium.find(k)
	if not item then return "soon" end
	local pr = ctx.premium
	if kind == "pass" then pr.passes[k] = true
	elseif kind == "sub" then pr.club = true
	elseif item.kind == "token" then pr.tokens[k] = (pr.tokens[k] or 0) + (item.amount or 1)
	elseif item.kind == "boost" then pr.boosts[k] = math.max(os.time(), pr.boosts[k] or 0) + item.minutes * 60
	elseif item.kind == "skin" then pr.owned[k] = true
	elseif item.kind == "seeds" then data.seeds = (data.seeds or 0) + item.amount
	elseif item.kind == "coins" then local c = Config.coinPack(data); data.money += c; data.earned = (data.earned or 0) + c end
	pr.version += 1
	ctx.lastGrant = { key = k, t = os.clock(), seeds = item.kind == "seeds" and item.amount or nil, coins = item.kind == "coins" and Config.coinPack(data) or nil }
	return "granted"
end
ctx.useToken = function(k)
	local t = ctx.premium.tokens
	if (t[k] or 0) <= 0 then return false end
	t[k] -= 1
	if t[k] <= 0 then t[k] = nil end
	ctx.premium.version += 1
	return true
end
ctx.cosmetic = function(slot)
	local eq = data.cosmetics and data.cosmetics[slot]
	if eq and eq ~= "default" and ctx.premium.owned["skin_" .. slot .. "_" .. eq] then return eq end
	return "default"
end
local current
ctx.go = function(name, params)
	if current and current.exit then current:exit() end
	current = require(Folder.Scenes[name]).new(ctx)
	if current.enter then current:enter(params or {}) end
end
ctx.goWipe = ctx.go
Art.init()
local pendingClick = nil
local holdPressed = false
function frames(n, dt)
	dt = dt or 1 / 60
	for _ = 1, n do
		ctx.time += dt
		input.touch = input.device == "touch"
		input.scheme = (data.settings or {})[input.device] or Config.defaultScheme(input.device)
		input.captureStick = false
		if pendingClick then
			input.x, input.y = pendingClick[1], pendingClick[2]
			input.down, input.pressed = true, true
		end
		current:update(dt, input)
		current:draw(canvas)
		if pendingClick then
			pendingClick = nil
			input.pressed = false
			input.down, input.released = false, true
		elseif holdPressed then
			holdPressed = false
			input.pressed = false
		else
			input.released = false
		end
		input.wheel = 0
		table.clear(input.keys)
	end
end
function click(x, y) pendingClick = { x, y } end
-- device("pc"|"touch"|"pad"), stick(x, y) = move vector (WASD / left stick), touchDown(x, y) holds a finger
-- (input.down stays true, input.pressed only on the first frame), touchMove(x, y), touchUp()
function device(d) input.device = d end
function stick(x, y) input.moveX, input.moveY = x, y end
function touchDown(x, y) input.x, input.y = x, y; input.down = true; input.pressed = true; holdPressed = true end
function touchMove(x, y) input.x, input.y = x, y end
function touchUp() input.down = false; input.released = true end
function move(x, y) input.x, input.y = x, y end
function shot(tag)
	local s = buffer.tostring(canvas.buf)
	print("SHOT " .. tag)
	print((string.gsub(s, ".", function(c) return string.format("%02x", string.byte(c)) end)))
end
'''


def bundle():
    parts = [PRELUDE]
    for p in sorted(glob.glob(os.path.join(JR, "*.luau"))) + sorted(glob.glob(os.path.join(JR, "Scenes", "*.luau"))):
        name = os.path.splitext(os.path.relpath(p, JR))[0].replace("\\", "/")
        src = open(p, encoding="utf-8").read()
        if name == "Sfx":
            src = "return { play = function() end, music = function() end, setVolumes = function() end, Ids = {} }"
        parts.append(f'__src["{name}"] = function(script)\n{src}\nend\n')
    return "\n".join(parts)


def main():
    driver = sys.argv[1]
    code = bundle() + DRIVER_HEAD + open(driver, encoding="utf-8").read()
    os.makedirs(OUT, exist_ok=True)
    tmp = os.path.join(ROOT, "build", "_shot_" + os.path.basename(driver))
    open(tmp, "w", encoding="utf-8").write(code)
    r = subprocess.run([LUAU, tmp], capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = r.stdout.splitlines()
    i = 0
    saved = []
    while i < len(lines):
        if lines[i].startswith("SHOT "):
            tag = lines[i][5:].strip()
            raw = bytes.fromhex(lines[i + 1])
            img = Image.frombytes("RGBA", (480, 270), raw).convert("RGB")
            path = os.path.join(OUT, tag + ".png")
            img.resize((960, 540), Image.NEAREST).save(path)
            saved.append(path)
            i += 2
        else:
            print(lines[i])
            i += 1
    if r.returncode != 0 or r.stderr.strip():
        print("ERROR:", r.stderr[-3000:])
    for s in saved:
        print("saved", s)
    sys.exit(1 if r.returncode != 0 else 0)


if __name__ == "__main__":
    main()
