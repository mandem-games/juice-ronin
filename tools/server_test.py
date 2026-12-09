"""Headless test of the server script (Main.server.luau) against mock Roblox services, no Studio needed.
  python tools/server_test.py tools/server/save_safety.luau
Mocks: DataStores (with failure injection), Players, MarketplaceService, remotes, a virtual clock and a small
task scheduler (task.wait / task.spawn run on coroutines; srv.run(seconds) advances time). RunService:IsStudio()
is false, so the real DataStore paths run. See the driver for the API (srv.*)."""
import glob, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JR = os.path.join(ROOT, "src", "ReplicatedStorage", "JuiceRonin")
SERVER = os.environ.get("SERVER_FILE") or os.path.join(ROOT, "src", "ServerScriptService", "Main.server.luau")
LUAU = "C:/Dev/VoxelWorld/tools/bin/luau.exe"

PRELUDE = r'''
-- virtual clock + scheduler -------------------------------------------------------------------------------
local NOW, T0 = 0, 1765000000
local realos = os
os = setmetatable({ clock = function() return NOW end, time = function() return T0 + math.floor(NOW) end }, { __index = realos })
local sleepers = {} -- { co, wake }
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(debug.traceback(co, tostring(err)), 0) end
end
task = {}
function task.spawn(fn, ...)
	local co = type(fn) == "thread" and fn or coroutine.create(fn)
	resume(co, ...)
	return co
end
function task.wait(t)
	t = t or 0
	local co = coroutine.running()
	table.insert(sleepers, { co = co, wake = NOW + math.max(t, 1 / 60) })
	coroutine.yield()
	return t
end
srv = {}
function srv.run(seconds)
	local stop = NOW + seconds
	while true do
		local best, bi = nil, nil
		for i, s in sleepers do if s.wake <= stop and (not best or s.wake < best.wake) then best, bi = s, i end end
		if not best then break end
		table.remove(sleepers, bi)
		NOW = math.max(NOW, best.wake)
		resume(best.co)
	end
	NOW = stop
end
-- run fn in a coroutine and advance time until it returns (or `limit` seconds pass); returns its results
function srv.call(limit, fn, ...)
	local out, done = nil, false
	local args = table.pack(...)
	task.spawn(function() out = table.pack(fn(table.unpack(args, 1, args.n))) done = true end)
	local t = 0
	while not done and t < limit do srv.run(0.1) t += 0.1 end
	assert(done, "srv.call: still waiting after " .. limit .. " s")
	return table.unpack(out, 1, out.n)
end
srv.now = function() return NOW end
srv.warns = {}
warn = function(...)
	local t = table.pack(...)
	local parts = {}
	for i = 1, t.n do parts[i] = tostring(t[i]) end
	table.insert(srv.warns, table.concat(parts, " "))
end

-- signals / instances ---------------------------------------------------------------------------------------
local function signal()
	local s = { fns = {} }
	function s:Connect(fn) table.insert(self.fns, fn) return { Disconnect = function() end } end
	function s:Fire(...) for _, fn in self.fns do task.spawn(fn, ...) end end
	return s
end
Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, v) return k .. "." .. v end })
end })
Vector2 = { new = function(x, y) return { X = x, Y = y } end, zero = { X = 0, Y = 0 } }
srv.fired = {} -- [remoteName] = list of { player, ... }
srv.remotes = {}
Instance = { new = function(class)
	local o = { ClassName = class } -- Name is set later (the __newindex below registers remotes by name)
	if class == "RemoteEvent" then
		o.OnServerEvent = signal()
		function o:FireClient(player, ...)
			srv.fired[self.Name] = srv.fired[self.Name] or {}
			table.insert(srv.fired[self.Name], table.pack(player, ...))
		end
	end
	return setmetatable(o, { __newindex = function(t, k, v)
		rawset(t, k, v)
		if k == "Name" and (class == "RemoteEvent" or class == "RemoteFunction") then srv.remotes[v] = t end
	end })
end }

-- data stores with failure injection: store.fail.get / .set / .update = number of next calls that throw
local function newStore(name)
	local st = { name = name, data = {}, fail = { get = 0, set = 0, update = 0 }, calls = { get = 0, set = 0, update = 0 }, writes = {} }
	local function copy(v)
		if type(v) ~= "table" then return v end
		local o = {}
		for k, x in v do o[k] = copy(x) end
		return o
	end
	function st:GetAsync(key)
		task.wait(0.05)
		self.calls.get += 1
		if self.fail.get > 0 then self.fail.get -= 1 error("mock: GetAsync failed") end
		return copy(self.data[key])
	end
	function st:SetAsync(key, v)
		task.wait(0.05)
		self.calls.set += 1
		if self.fail.set > 0 then self.fail.set -= 1 error("mock: SetAsync failed") end
		self.data[key] = copy(v)
		table.insert(self.writes, key)
	end
	function st:UpdateAsync(key, fn)
		task.wait(0.05)
		self.calls.update += 1
		if self.fail.update > 0 then self.fail.update -= 1 error("mock: UpdateAsync failed") end
		local nv = fn(copy(self.data[key]))
		if nv ~= nil then self.data[key] = copy(nv) end
		return nv
	end
	function st:GetSortedAsync()
		local list = {}
		for k, v in self.data do table.insert(list, { key = k, value = v }) end
		table.sort(list, function(a, b) return a.value > b.value end)
		return { GetCurrentPage = function() return list end }
	end
	return st
end
srv.stores = {}
local DataStoreService = {
	GetDataStore = function(_, name) srv.stores[name] = srv.stores[name] or newStore(name) return srv.stores[name] end,
}
DataStoreService.GetOrderedDataStore = DataStoreService.GetDataStore

local Players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal(), UserSubscriptionStatusChanged = signal() }
function Players:GetPlayers() local o = {} for _, p in self.list do table.insert(o, p) end return o end
function Players:GetPlayerByUserId(id) for _, p in self.list do if p.UserId == id then return p end end return nil end
function Players.GetNameFromUserIdAsync(_, id) return "user" .. id end
function srv.join(id)
	local p = { UserId = id, Name = "P" .. id, Parent = Players, GetRankInGroup = function() return 0 end }
	table.insert(Players.list, p)
	Players.PlayerAdded:Fire(p)
	return p
end
function srv.leave(p)
	for i, q in Players.list do if q == p then table.remove(Players.list, i) end end
	p.Parent = nil
	Players.PlayerRemoving:Fire(p)
end

local Marketplace = { PromptGamePassPurchaseFinished = signal() }
function Marketplace:UserOwnsGamePassAsync() return false end
function Marketplace:GetUserSubscriptionStatusAsync() return { IsSubscribed = false } end
local Http = { n = 0 }
function Http:GenerateGUID() self.n += 1 return "guid" .. self.n end
local function enc(v)
	local t = type(v)
	if t == "table" then
		local parts = {}
		for k, x in v do table.insert(parts, tostring(k) .. ":" .. enc(x)) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then error("mock JSON: not finite") end
		return tostring(v)
	end
	return tostring(v)
end
function Http:JSONEncode(v) return enc(v) end

local JRref = setmetatable({}, { __index = function(_, k) return { __mod = k } end })
JRref.WaitForChild = function(self, k) return { __mod = k } end
local services = {
	Players = Players,
	RunService = { IsStudio = function() return false end },
	ReplicatedStorage = { WaitForChild = function() return JRref end },
	DataStoreService = DataStoreService,
	HttpService = Http,
	MarketplaceService = Marketplace,
	AnalyticsService = { LogOnboardingFunnelStepEvent = function() end, LogFunnelStepEvent = function() end },
}
srv.closers = {}
game = { JobId = "job-test", CreatorType = "CreatorType.User", CreatorId = 1,
	GetService = function(_, n) return assert(services[n], "no mock service " .. n) end,
	BindToClose = function(_, fn) table.insert(srv.closers, fn) end }
srv.market = Marketplace
srv.Players = Players

-- modules ---------------------------------------------------------------------------------------------------
local __src, __cache = {}, {}
local __require = require
function require(r)
	if type(r) == "table" and r.__mod then
		local n = r.__mod
		if __cache[n] == nil then
			assert(__src[n], "missing module " .. n)
			__cache[n] = __src[n]({ Parent = JRref, Name = n })
		end
		return __cache[n]
	end
	return __require(r)
end
'''


def main():
    driver = sys.argv[1]
    parts = [PRELUDE]
    for name in ("Config", "Premium", "Funnels"):
        src = open(os.path.join(JR, name + ".luau"), encoding="utf-8").read()
        src = "\n".join(l for l in src.splitlines() if not l.startswith("--!"))
        parts.append(f"__src[{name!r}] = function(script)\n{src}\nend\n")
    server = open(SERVER, encoding="utf-8").read()
    server = "\n".join(l for l in server.splitlines() if not l.startswith("--!"))
    parts.append("task.spawn(function()\n" + server + "\nend)\n")
    parts.append(open(driver, encoding="utf-8").read())
    os.makedirs(os.path.join(ROOT, "build"), exist_ok=True)
    out = os.path.join(ROOT, "build", "_server_" + os.path.basename(driver))
    open(out, "w", encoding="utf-8").write("\n".join(parts))
    r = subprocess.run([LUAU, out], capture_output=True, text=True, encoding="utf-8", errors="replace")
    sys.stdout.write(r.stdout)
    if r.returncode != 0 or r.stderr.strip():
        sys.stdout.write("ERROR: " + r.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
