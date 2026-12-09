-- Save safety and exploit holes (2026-12-09, user: "сохранения и дыры поправь").
--   python tools/server_test.py tools/server/save_safety.luau     -> prints SAVE SAFETY OK
local fails = 0
local function check(cond, msg)
	print((cond and "OK   " or "FAIL ") .. msg)
	if not cond then fails += 1 end
end
srv.run(0.1) -- the server script starts
local Premium = require({ __mod = "Premium" })
local R = srv.remotes
local save = srv.stores.JuiceRonin_v2
local premS = srv.stores.JuiceRonin_premium_v2
local function load(p) return srv.call(120, R.Load.OnServerInvoke, p) end
local function fire(name, ...) R[name].OnServerEvent:Fire(...) srv.run(0.5) end
local function receipt(p, key, pid)
	return srv.call(120, srv.market.ProcessReceipt, { PlayerId = p.UserId, ProductId = Premium.Products[key].id, PurchaseId = pid })
end
local function saveData(t)
	local d = { v = 1, money = 100, seeds = 10, earned = 5000, stock = {}, tree = { root = 1 }, bosses = {}, appliedGrants = {} }
	for k, v in t or {} do d[k] = v end
	return d
end

-- 1. a normal returning player
save.data.p_1 = saveData()
local p1 = srv.join(1)
local d, st = load(p1)
check(st == "ok" and type(d) == "table" and d.seeds == 10, "normal load: ok, old save returned")
check(save.data.lock_1 and save.data.lock_1.job == "job-test", "session lock taken")

-- 2. seed spam: 100 saves of +30 seeds each, no time between them
local s = 10
for _ = 1, 100 do
	s += 30
	R.Save.OnServerEvent:Fire(p1, saveData({ seeds = s }))
end
srv.run(1)
srv.leave(p1)
srv.run(10)
local saved = save.data.p_1
check(saved and saved.seeds <= 10 + 60 + 1, "seed spam clamped (saved " .. tostring(saved and saved.seeds) .. ", was 3010 before the fix)")
check(save.data.lock_1 and save.data.lock_1.free == true, "lock freed after the final write")

-- 3. the save can't be read: Load says "error", nothing is written, no empty save replaces the real one
save.data.p_2 = saveData({ seeds = 777, money = 99999 })
save.fail.get = 100
local p2 = srv.join(2)
local d2, st2 = load(p2)
check(st2 == "error" and d2 == nil, "load failure: Load returns error (client waits and asks again)")
fire("Save", p2, saveData({ seeds = 0, money = 0 }))
check(save.data.p_2.money == 99999, "save before a successful load is ignored")
local dl = srv.call(30, R.Daily.OnServerInvoke, p2, "claim")
check(dl == nil, "daily claim before load: refused")
save.fail.get = 0
local d3, st3 = load(p2)
check(st3 == "ok" and d3 and d3.money == 99999, "store back: the retry loads the real save")
srv.leave(p2)
srv.run(10)
check(save.data.p_2.money == 99999, "real save kept")

-- 4. premium can't be read: never overwritten with an empty table, receipts wait
premS.data.p_3 = { tokens = { reroll = 4 }, owned = {}, boosts = {}, passes = {}, pending = {}, receipts = {}, receiptList = {}, nextGid = 5 }
premS.fail.get = 100
local p3 = srv.join(3)
load(p3)
local dec = receipt(p3, "reroll", "r1")
check(dec == "ProductPurchaseDecision.NotProcessedYet", "receipt while premium is unreadable: not processed yet")
srv.leave(p3)
srv.run(10)
check(premS.data.p_3.tokens.reroll == 4 and premS.data.p_3.nextGid == 5, "unreadable premium state was not overwritten")
premS.fail.get = 0

-- 5. receipt whose save fails is rolled back; Roblox's retry grants it exactly once
local p4 = srv.join(4)
load(p4)
srv.run(1)
premS.fail.set = 3
local d5 = receipt(p4, "reroll", "r2")
check(d5 == "ProductPurchaseDecision.NotProcessedYet", "premium save failed: not processed yet")
local d6 = receipt(p4, "reroll", "r2")
check(d6 == "ProductPurchaseDecision.PurchaseGranted", "retry: granted")
local d7 = receipt(p4, "reroll", "r2")
check(d7 == "ProductPurchaseDecision.PurchaseGranted", "second retry of the same receipt: granted, no new grant")
check(premS.data.p_4.tokens.reroll == 1, "one reroll token after 3 tries (" .. tostring(premS.data.p_4.tokens.reroll) .. ")")

-- 6. a seed pack leaves the pending list only after the main save holding it was written
local d8 = receipt(p4, "seeds10", "r3")
check(d8 == "ProductPurchaseDecision.PurchaseGranted", "seed pack granted")
local g = premS.data.p_4.pending[1]
check(g and g.seeds == 10, "seed pack pending")
fire("Ack", p4, g.gid) -- the client's save doesn't hold it yet
check(#premS.data.p_4.pending == 1, "ack before the save holds it: still pending")
fire("Save", p4, saveData({ seeds = 20, appliedGrants = { [tostring(g.gid)] = true } }))
save.fail.set = 10 -- the main save can't be written now
fire("Ack", p4, g.gid)
srv.run(30)
check(#premS.data.p_4.pending == 1, "main save failed: pack stays pending")
save.fail.set = 0
fire("Ack", p4, g.gid)
srv.run(5)
check(#premS.data.p_4.pending == 0 and save.data.p_4 and save.data.p_4.seeds == 20, "main save written, then the pack left pending")

-- 7. leaderboard: a made-up earned number is capped
fire("Save", p4, saveData({ seeds = 20, earned = 1e30 }))
local b = srv.call(30, R.Leaderboard.OnServerInvoke, p4)
check(b.me.value < 1e6, ("leaderboard value capped (%g, client claimed 1e30)"):format(b.me.value))
srv.leave(p4)
srv.run(10)

-- 8. another server still holds the lock: wait for it, then take over
save.data.lock_5 = { job = "other-server", t = os.time() }
save.data.p_5 = saveData({ money = 5 })
local p5 = srv.join(5)
local t0 = srv.now()
local _, st5 = load(p5)
check(st5 == "ok" and srv.now() - t0 >= 19, ("locked by another server: waited %.0f s, then loaded"):format(srv.now() - t0))
-- the other server finished in time: free lock = no wait
srv.leave(p5)
srv.run(10)
save.data.lock_6 = { job = "other-server", t = os.time(), free = true }
local p6 = srv.join(6)
t0 = srv.now()
load(p6)
check(srv.now() - t0 < 3, "free lock: no wait")

-- 9. a save with a non-finite number is rejected
fire("Save", p6, saveData({ money = 50 }))
fire("Save", p6, saveData({ money = math.huge }))
srv.leave(p6)
srv.run(10)
check(save.data.p_6 and save.data.p_6.money == 50, "money = inf rejected, last good save kept")

print(fails == 0 and "SAVE SAFETY OK" or ("SAVE SAFETY FAIL " .. fails))
