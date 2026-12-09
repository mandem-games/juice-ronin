-- Juice Ronin server: save/load, daily reward, leaderboard, Robux purchases (passes, products, subscription).
-- Studio = memory only (never touches live data stores); purchases with id 0 can be granted by the Studio-only
-- DevGrant remote (ctx.buy does it) so every feature is testable before the products exist on Creator Hub.
--
-- Trust model: the game simulation runs on the client, so the save is client-written. What the server owns:
--   premium state (passes, boosts, tokens, owned skins, pending grants, receipts) - separate data store,
--   data.daily (streak), and a cap on how fast data.seeds may grow (seeds are sold for Robux).
--
-- Save safety (2026-12-09, user: "сохранения и дыры поправь", from docs/Оценка_2026-12-09.md):
--   * a session lock ("lock_<userId>" in the save store) is taken before loading, so a fast server hop waits up to
--     LOCK_WAIT s for the old server's final write instead of loading stale data;
--   * loads retry; if the save or the premium state can't be read, nothing is written for that player (the client
--     waits on a "loading" screen and asks again) - an empty table never overwrites a real save or real purchases;
--   * writes retry with backoff and log failures; leaving / shutdown wait for the final writes;
--   * receipts are saved before they count, and a failed save rolls the premium state back (no double grants);
--   * a coin/seed pack leaves the pending list only after the main save holding it was written.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local AnalyticsService = game:GetService("AnalyticsService")

local JR = ReplicatedStorage:WaitForChild("JuiceRonin")
local Config = require(JR:WaitForChild("Config"))
local Premium = require(JR:WaitForChild("Premium"))
local Funnels = require(JR:WaitForChild("Funnels"))

local remotes = Instance.new("Folder")
remotes.Name = "JuiceRoninRemotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local load = remote("RemoteFunction", "Load")
local saveEv = remote("RemoteEvent", "Save")
local dailyRf = remote("RemoteFunction", "Daily")
local boardRf = remote("RemoteFunction", "Leaderboard")
local premiumEv = remote("RemoteEvent", "Premium") -- server -> client: full premium state (+ grant info)
local premiumRf = remote("RemoteFunction", "PremiumGet")
local useEv = remote("RemoteEvent", "UseToken") -- client -> server: consumed one token
local ackEv = remote("RemoteEvent", "Ack") -- client -> server: applied a pending grant
local trackEv = remote("RemoteEvent", "Track") -- client -> server: analytics funnel step (see Funnels.luau)
local STUDIO = RunService:IsStudio()
local devGrant = STUDIO and remote("RemoteEvent", "DevGrant") or nil
remotes.Parent = ReplicatedStorage

local store, board, premStore, badgeStore = nil, nil, nil, nil
-- 2026-12-09 full wipe (user: "можешь все сохраненные данные игроки очистить", chose: everything, via new stores):
-- every store moved from _v1 to _v2, so all players start fresh (progress, leaderboard, Robux tokens / skins /
-- boosts, VIP badges; Roblox game passes are owned on Roblox's side and stay). The _v1 stores are left untouched as
-- a backup: switching these names back restores them.
if not STUDIO then
	pcall(function() store = DataStoreService:GetDataStore("JuiceRonin_v2") end)
	pcall(function() board = DataStoreService:GetOrderedDataStore("JuiceRonin_earned_v2") end)
	pcall(function() premStore = DataStoreService:GetDataStore("JuiceRonin_premium_v2") end)
	pcall(function() badgeStore = DataStoreService:GetDataStore("JuiceRonin_badges_v2") end)
end

local cache = {}
local lastWrite = {}
local loaded = {} -- [player] = true once the save was read (a missing save = new player counts as read)
local lastSaveAt = {} -- os.clock() of the last accepted save (seed growth cap)
local session = {} -- [player] = "loading" | "ok" | "error"
local locked = {} -- [player] = true while this server holds the player's session lock
local JOB = (game.JobId ~= "" and game.JobId) or "studio"
local LOCK_WAIT = 20 -- s to wait for another server's lock before taking it over (it crashed or hangs)

local function finite(x): boolean
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- DataStore call with retries and backoff; logs every failure. Returns ok, result.
local function retry(what: string, tries: number, fn)
	for i = 1, tries do
		local ok, res = pcall(fn)
		if ok then return true, res end
		warn(("[JuiceRonin] %s failed (%d/%d): %s"):format(what, i, tries, tostring(res)))
		if i < tries then task.wait(math.min(8, i * 1.5)) end
	end
	return false, nil
end

local function today(): number
	return math.floor(os.time() / 86400)
end

------------------------------------------------------------------ analytics funnels (Funnels.luau)
-- 2026-12-09, user: "открой плейс, добавь фанелы". The client names a step, the server checks it and logs it:
--   ("ob", step)          onboarding step (the client sends each once per player, the server once per session too)
--   ("fn", funnel, step)  recurring funnel: step 1 opens a new session, later steps log once per session, in order
-- Rate limited; AnalyticsService errors are swallowed (analytics must never break the game).
local obSent = {} -- [player] = { [step] = true }
local fnSess = {} -- [player] = { [funnel] = { id, step } }
local trackBudget = {} -- [player] = { tokens, clock }

local function logOnboarding(player, step: number)
	local name = Funnels.ONBOARDING[step]
	if not name then return end
	local sent = obSent[player] or {}
	obSent[player] = sent
	if sent[step] then return end
	sent[step] = true
	local ok, err = pcall(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, step, name)
	if STUDIO then print(("[JuiceRonin] funnel onboarding %d %s %s"):format(step, name, ok and "ok" or tostring(err))) end
end

local function logFunnel(player, funnel: string, step: number)
	local steps = Funnels.RECURRING[funnel]
	if not (steps and steps[step]) then return end
	local all = fnSess[player] or {}
	fnSess[player] = all
	local sess = all[funnel]
	if step == 1 then
		sess = { id = HttpService:GenerateGUID(false), step = 0 }
		all[funnel] = sess
	end
	if not sess or step <= sess.step then return end
	sess.step = step
	local ok, err = pcall(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, funnel, sess.id, step, steps[step])
	if STUDIO then print(("[JuiceRonin] funnel %s %d %s %s"):format(funnel, step, steps[step], ok and "ok" or tostring(err))) end
end

-- a Robux purchase was granted: closes an open store funnel session that reached "Buy Pressed"
local function funnelPurchased(player)
	local sess = fnSess[player] and fnSess[player].Store
	if sess and sess.step == 2 then logFunnel(player, "Store", 3) end
end

trackEv.OnServerEvent:Connect(function(player, kind, a, b)
	-- token bucket: 20 events at once, refills 2 per second
	local tb = trackBudget[player] or { 20, os.clock() }
	trackBudget[player] = tb
	tb[1] = math.min(20, tb[1] + (os.clock() - tb[2]) * 2)
	tb[2] = os.clock()
	if tb[1] < 1 then return end
	tb[1] -= 1
	if kind == "ob" and type(a) == "number" and a == math.floor(a) then
		logOnboarding(player, a)
	elseif kind == "fn" and type(a) == "string" and type(b) == "number" and b == math.floor(b) then
		logFunnel(player, a, b)
	end
end)

------------------------------------------------------------------ premium state
local prem = {} -- [player] = persisted premium table
local premReady = {} -- [player] = true once loaded
local seedCredit = {} -- [player] = seeds granted by the server since the last save (purchases, daily)
local earnCredit = {} -- [player] = coins granted by the server (coin packs, daily) for the leaderboard cap
local receiptBusy = {} -- [player] = true while a receipt is being granted + saved (one at a time)

local function newPrem()
	return { tokens = {}, owned = {}, boosts = {}, passes = {}, pending = {}, receipts = {}, receiptList = {}, nextGid = 1 }
end

-- returns true once the premium state was read (or the player has none yet). On a read failure nothing is set:
-- premReady stays false, so savePrem never writes an empty table over real purchases and receipts wait.
local function loadPrem(player): boolean
	local p = nil
	if premStore then
		local ok, res = retry("premium load " .. player.UserId, 4, function() return premStore:GetAsync("p_" .. player.UserId) end)
		if not ok then return false end
		p = res
	end
	if type(p) ~= "table" then p = newPrem() end
	for k, v in newPrem() do
		if p[k] == nil then p[k] = v end
	end
	prem[player] = p
	-- seeds bought earlier but not applied yet (left mid-purchase) are still allowed into the save
	for _, g in p.pending do
		if g.seeds then seedCredit[player] = (seedCredit[player] or 0) + g.seeds end
	end
	premReady[player] = true
	return true
end

local function savePrem(player, tries: number?): boolean
	local p = prem[player]
	if not (p and premReady[player]) then return false end
	if not premStore then return true end
	return (retry("premium save " .. player.UserId, tries or 2, function() premStore:SetAsync("p_" .. player.UserId, p) end))
end

local function deepCopy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in t do o[k] = deepCopy(v) end
	return o
end

local clubCache = {}
local function clientState(player, grant)
	local p = prem[player] or newPrem()
	return {
		passes = p.passes, boosts = p.boosts, tokens = p.tokens, owned = p.owned, pending = p.pending,
		club = clubCache[player] == true, now = os.time(), grant = grant,
	}
end

local function push(player, grant)
	if player.Parent then premiumEv:FireClient(player, clientState(player, grant)) end
end

local function statsFor(player)
	local s = {}
	Premium.apply(s, { passes = prem[player] and prem[player].passes or {}, boosts = prem[player] and prem[player].boosts or {}, club = clubCache[player] == true }, os.time())
	return s
end

local function writeBadge(player)
	if not badgeStore then return end
	local p = prem[player]
	if not p then return end
	local s = statsFor(player)
	local frame = nil
	-- equipped frame comes from the save (client), ownership from premium
	local data = cache[player]
	local eq = data and data.cosmetics and data.cosmetics.frame
	if eq and eq ~= "default" and p.owned["skin_frame_" .. eq] then frame = eq end
	task.spawn(function()
		pcall(function() badgeStore:SetAsync(tostring(player.UserId), { vip = s.vip, club = s.club, frame = frame }) end)
	end)
end

-- apply one purchase / grant to the premium state. Returns the grant info pushed to the client.
local function grant(player, key: string, source: string)
	local p = prem[player]
	local kind, item = Premium.find(key)
	if not (p and item) then return nil end
	local info = { key = key, source = source }
	if kind == "pass" then
		p.passes[key] = true
	elseif kind == "product" then
		if item.kind == "token" then
			p.tokens[key] = (p.tokens[key] or 0) + (item.amount or 1)
		elseif item.kind == "boost" then
			local now = os.time()
			p.boosts[key] = math.max(now, p.boosts[key] or 0) + (item.minutes or 15) * 60
		elseif item.kind == "skin" then
			p.owned[key] = true
		elseif item.kind == "seeds" or item.kind == "coins" then
			local g = { gid = p.nextGid, key = key }
			p.nextGid += 1
			if item.kind == "seeds" then
				g.seeds = item.amount
				-- the client will add these to the save: allow them past the seed growth cap
				seedCredit[player] = (seedCredit[player] or 0) + item.amount
			else
				g.coins = Config.coinPack(cache[player] or Config.newData()) * (item.amount or 1)
				earnCredit[player] = (earnCredit[player] or 0) + g.coins
			end
			table.insert(p.pending, g)
			info.pending = g
		end
	elseif kind == "sub" then
		clubCache[player] = true
	end
	return info
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not premReady[player] then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local p = prem[player]
	local key = Premium.productKey(receipt.ProductId)
	if not key then
		warn("[JuiceRonin] unknown product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- one receipt at a time per player: a rollback below must not erase another receipt's grant
	local t0 = os.clock()
	while receiptBusy[player] do
		if os.clock() - t0 > 30 then return Enum.ProductPurchaseDecision.NotProcessedYet end
		task.wait(0.1)
	end
	p = prem[player]
	if not p then return Enum.ProductPurchaseDecision.NotProcessedYet end
	if p.receipts[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already granted (retry after a crash)
	end
	receiptBusy[player] = true
	local backup = deepCopy(p)
	local sc, ec = seedCredit[player], earnCredit[player]
	local info = grant(player, key, "robux")
	p.receipts[receipt.PurchaseId] = true
	table.insert(p.receiptList, receipt.PurchaseId)
	while #p.receiptList > 60 do
		p.receipts[table.remove(p.receiptList, 1)] = nil
	end
	local saved = savePrem(player, 3)
	if not saved then
		-- could not persist: roll the whole grant back so Roblox's retry grants it exactly once
		prem[player] = backup
		seedCredit[player], earnCredit[player] = sc, ec
	end
	receiptBusy[player] = nil
	if not saved then return Enum.ProductPurchaseDecision.NotProcessedYet end
	push(player, info)
	funnelPurchased(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	local key = Premium.passKey(passId)
	if key and prem[player] then
		local info = grant(player, key, "robux")
		savePrem(player)
		writeBadge(player)
		push(player, info)
		funnelPurchased(player)
	end
end)

local function refreshClub(player)
	local id = Premium.Subscription.id
	if id == "" then return end
	local ok, st = pcall(function() return MarketplaceService:GetUserSubscriptionStatusAsync(player, id) end)
	if ok and type(st) == "table" then
		clubCache[player] = st.IsSubscribed == true
	end
end

pcall(function()
	Players.UserSubscriptionStatusChanged:Connect(function(player, subId)
		if subId == Premium.Subscription.id then
			refreshClub(player)
			writeBadge(player)
			push(player)
			if clubCache[player] then funnelPurchased(player) end
		end
	end)
end)

-- The experience's creator (or the owner of the creator group) owns every game pass of it on Roblox's side, so the
-- creator always looked like a buyer of everything. 2026-12-09, user after the data wipe: "ты не очистил купленные
-- предметы" -> the creator's Roblox pass ownership is ignored: they see the game like a fresh player. Studio tests of
-- passes go through DevGrant (Game.client ctx.buy). Other players' passes are theirs (bought on Roblox) and stay.
-- Group game: Roblox gives the group's top ranks every pass (measured: rank 254 "Founders" owns them all), so the
-- owner (255) and that rank count as the creator. In Studio the pass ownership is always ignored (test with DevGrant).
local function isCreator(player): boolean
	if STUDIO then return true end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
		return ok and rank >= 254
	end
	return player.UserId == game.CreatorId
end

local function refreshPasses(player)
	local p = prem[player]
	if not p or isCreator(player) then return end
	for key, pass in Premium.Passes do
		if pass.id ~= 0 then
			local ok, owns = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id) end)
			if ok and owns then p.passes[key] = true end
		end
	end
end

premiumRf.OnServerInvoke = function(player)
	local t0 = os.clock()
	while not premReady[player] and os.clock() - t0 < 10 do task.wait(0.1) end
	return clientState(player)
end

useEv.OnServerEvent:Connect(function(player, key)
	local p = prem[player]
	if type(key) ~= "string" or not p then return end
	if (p.tokens[key] or 0) > 0 then
		p.tokens[key] -= 1
		if p.tokens[key] <= 0 then p.tokens[key] = nil end
		savePrem(player)
	end
	push(player)
end)

local write -- defined in "saving"
ackEv.OnServerEvent:Connect(function(player, gid)
	local p = prem[player]
	if not p or type(gid) ~= "number" then return end
	for i, g in p.pending do
		if g.gid == gid then
			-- the pack leaves the pending list only once the main save that holds it is written; otherwise it stays
			-- and the client acks it again on the next premium push (never applied twice: data.appliedGrants)
			local data = cache[player]
			local applied = data and type(data.appliedGrants) == "table" and data.appliedGrants[tostring(gid)]
			if applied and write(player, 3) then
				table.remove(p.pending, i)
				savePrem(player)
			end
			break
		end
	end
	push(player)
end)

if devGrant then
	devGrant.OnServerEvent:Connect(function(player, key, off)
		if type(key) ~= "string" or not prem[player] then return end
		if off then
			-- Studio: take a pass / club / skin away again to test both states
			local kind = Premium.find(key)
			if kind == "pass" then prem[player].passes[key] = nil
			elseif kind == "sub" then clubCache[player] = false
			else prem[player].owned[key] = nil end
			push(player)
			return
		end
		push(player, grant(player, key, "studio"))
		funnelPurchased(player) -- Studio test purchases walk the store funnel too
	end)
end

------------------------------------------------------------------ session: lock, load
local seedAllow = {} -- [player] = seeds drops may still add (refills SEEDS_PER_MIN, see "saving")
local boardVal = {} -- [player] = trusted all-time coins for the leaderboard (growth capped, see "saving")

local function lockFree(old): boolean
	return type(old) ~= "table" or old.free == true or old.job == JOB
end

-- take the player's session lock. Another server's lock is respected for LOCK_WAIT s (its final write), then taken.
local function acquireLock(player): boolean
	if not store then return true end
	local key = "lock_" .. player.UserId
	local deadline = os.clock() + LOCK_WAIT
	local giveUp = deadline + 25
	while player.Parent and os.clock() < giveUp do
		local got = false
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				got = false
				if not lockFree(old) and os.clock() < deadline then return nil end -- keep theirs, ask again
				got = true
				return { job = JOB, t = os.time() }
			end)
		end)
		if ok and got then
			locked[player] = true
			return true
		end
		if not ok then warn("[JuiceRonin] lock " .. player.UserId .. ": " .. tostring(err)) end
		task.wait(2)
	end
	return false
end

local function releaseLock(player)
	if not (store and locked[player]) then return end
	locked[player] = nil
	retry("unlock " .. player.UserId, 3, function()
		store:UpdateAsync("lock_" .. player.UserId, function(old)
			if type(old) == "table" and old.job ~= JOB then return nil end -- someone else's by now
			return { job = JOB, t = os.time(), free = true }
		end)
	end)
end

local function loadSave(player)
	if not store then return true, nil end
	local ok, res = retry("load " .. player.UserId, 4, function() return store:GetAsync("p_" .. player.UserId) end)
	if not ok then return false, nil end
	return true, (type(res) == "table" and res or nil)
end

local function afterPremium(player)
	refreshPasses(player)
	refreshClub(player)
	push(player)
end

-- lock, then read both stores. session = "ok" | "error" ("error": nothing is written for this player)
local function startSession(player)
	if session[player] == "loading" or session[player] == "ok" then return end
	session[player] = "loading"
	local okLock = acquireLock(player)
	local okSave, data = false, nil
	if okLock then okSave, data = loadSave(player) end
	if not player.Parent then
		releaseLock(player) -- left while loading (finish() already ran and wrote nothing)
		return
	end
	if okSave then
		cache[player] = data
		loaded[player] = true
		lastSaveAt[player] = os.clock()
		seedAllow[player] = 60
		local e = data and tonumber(data.earned)
		boardVal[player] = finite(e) and math.max(0, e) or 0
	end
	if okLock and not premReady[player] then
		if loadPrem(player) then
			afterPremium(player)
		else
			-- keep trying in the background; purchases wait (ProcessReceipt answers NotProcessedYet meanwhile)
			task.spawn(function()
				while player.Parent and not premReady[player] do
					task.wait(10)
					if player.Parent and loadPrem(player) then afterPremium(player) end
				end
			end)
		end
	end
	session[player] = okSave and "ok" or "error"
end

Players.PlayerAdded:Connect(startSession)
for _, pl in Players:GetPlayers() do task.spawn(startSession, pl) end

-- returns data (nil = new player), "ok" | "error". On "error" the client shows a loading screen and asks again.
load.OnServerInvoke = function(player)
	local t0 = os.clock()
	while session[player] == nil or session[player] == "loading" do
		if os.clock() - t0 > 60 or not player.Parent then return nil, "error" end
		task.wait(0.1)
	end
	if session[player] == "error" then
		session[player] = nil
		startSession(player) -- try once more right now
	end
	if session[player] ~= "ok" then return nil, "error" end
	return cache[player], "ok"
end

------------------------------------------------------------------ leaderboard (all coins ever earned)
local boardSent = {} -- [player] = { value, clock }
local memBoard = {} -- Studio stand-in: [userId] = value

-- OrderedDataStore keeps integers below 2^63 (~9.2e18); maps 9-22 earn up to ~1e20 (2026-12-08). Scores up to 1e15
-- are stored as is (old entries stay valid); above that as 1e15 + (log10(v) - 15) * 1e13, which keeps the order.
local BOARD_RAW = 1e15
local function encodeScore(v: number): number
	if v <= BOARD_RAW then return math.floor(v) end
	return math.floor(BOARD_RAW + (math.log10(v) - 15) * 1e13)
end
local function decodeScore(s: number): number
	if s <= BOARD_RAW then return s end
	return 10 ^ (15 + (s - BOARD_RAW) / 1e13)
end

local function pushBoard(player, force: boolean?)
	if not loaded[player] then return end
	local v = encodeScore(boardVal[player] or 0)
	if v <= 0 then return end
	local last = boardSent[player]
	if last and last[1] == v then return end
	if not force and last and os.clock() - last[2] < 60 then return end
	boardSent[player] = { v, os.clock() }
	if board then
		task.spawn(function()
			pcall(function() board:SetAsync(tostring(player.UserId), v) end)
		end)
	else
		memBoard[player.UserId] = v
	end
end

local nameCache = {}
local function nameOf(userId: number): string
	if nameCache[userId] then return nameCache[userId] end
	local p = Players:GetPlayerByUserId(userId)
	local n = p and p.Name
	if not n then
		local ok, res = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		n = ok and res or ("#" .. userId)
	end
	nameCache[userId] = n
	return n
end

local function badgeOf(userId: number)
	local pl = Players:GetPlayerByUserId(userId)
	if pl and prem[pl] then
		local s = statsFor(pl)
		local data = cache[pl]
		local eq = data and data.cosmetics and data.cosmetics.frame
		local frame = (eq and eq ~= "default" and prem[pl].owned["skin_frame_" .. eq]) and eq or nil
		return { vip = s.vip, club = s.club, frame = frame }
	end
	if badgeStore then
		local ok, res = pcall(function() return badgeStore:GetAsync(tostring(userId)) end)
		if ok and type(res) == "table" then return res end
	end
	return {}
end

local top, topAt = {}, -math.huge
local function refreshTop()
	if os.clock() - topAt < 60 then return end
	topAt = os.clock()
	local list = {}
	if board then
		local ok, pages = pcall(function() return board:GetSortedAsync(false, 10) end)
		if ok and pages then
			for _, e in pages:GetCurrentPage() do
				local id = tonumber(e.key)
				if id then table.insert(list, { userId = id, value = decodeScore(e.value) }) end
			end
		end
	else
		for id, v in memBoard do table.insert(list, { userId = id, value = decodeScore(v) }) end
		table.sort(list, function(a, b) return a.value > b.value end)
		while #list > 10 do table.remove(list) end
	end
	for i, e in list do
		e.name = nameOf(e.userId)
		e.rank = i
		local b = badgeOf(e.userId)
		e.vip, e.club, e.frame = b.vip, b.club, b.frame
	end
	top = list
end

boardRf.OnServerInvoke = function(player)
	pushBoard(player, true)
	if not board then topAt = -math.huge end -- Studio: always fresh
	refreshTop()
	local b = badgeOf(player.UserId)
	return { top = top, me = { userId = player.UserId, name = player.Name, value = math.floor(boardVal[player] or 0),
		vip = b.vip, club = b.club, frame = b.frame } }
end

------------------------------------------------------------------ daily reward (server owns data.daily)
local function dailyState(player, data)
	local d = data.daily or { day = 0, streak = 0 }
	local s = statsFor(player)
	local now = today()
	local canClaim = d.day < now
	local nextDay = d.streak
	if canClaim then
		-- JUICE CLUB: one missed day keeps the streak
		local keep = (d.day == now - 1) or (s.club and d.day == now - 2)
		nextDay = keep and (d.streak % 7) + 1 or 1
	end
	local secs = (now + 1) * 86400 - os.time()
	return { canClaim = canClaim, streak = d.streak, next = nextDay, nextIn = secs, mult = s.dailyMult, clubSeeds = s.club and 5 or 0 }
end

dailyRf.OnServerInvoke = function(player, cmd)
	if not loaded[player] then return nil end -- save not read yet: no claim (and never a made-up save in the cache)
	local data = cache[player]
	if not data then
		data = Config.newData() -- a new player who has not saved yet
		cache[player] = data
	end
	data.daily = data.daily or { day = 0, streak = 0 }
	local st = dailyState(player, data)
	if cmd ~= "claim" or not st.canClaim then return st end
	local coins, seeds = Config.dailyReward(data, st.next)
	coins = math.floor(coins * st.mult)
	seeds = math.floor(seeds * st.mult) + st.clubSeeds
	data.daily = { day = today(), streak = st.next }
	data.money = (tonumber(data.money) or 0) + coins
	data.seeds = (tonumber(data.seeds) or 0) + seeds
	data.earned = (tonumber(data.earned) or 0) + coins
	seedCredit[player] = (seedCredit[player] or 0) + seeds
	earnCredit[player] = (earnCredit[player] or 0) + coins
	local res = dailyState(player, data)
	res.claimed = { day = st.next, coins = coins, seeds = seeds }
	res.daily = data.daily
	return res
end

------------------------------------------------------------------ saving
local SEEDS_PER_MIN = 60 -- generous cap for golden seed drops (x2 boost + VIP + cards); bots average ~9 a minute
local SEED_BURST = 360 -- the drop allowance banks up to 6 minutes (a hunt's seeds arrive in one save at its end)
local EARN_X_PER_MIN = 10 -- leaderboard: all-time coins may grow at most x10 a minute (+ server grants)
local MAX_SAVE_BYTES = 3500000 -- DataStore limit is 4 MB

-- write the cached save (only after a successful load). Returns true when it reached the store.
function write(player, tries: number?): boolean
	local data = cache[player]
	if not (loaded[player] and data) then return false end
	if not store then return true end
	lastWrite[player] = os.clock()
	return (retry("save " .. player.UserId, tries or 2, function() store:SetAsync("p_" .. player.UserId, data) end))
end

saveEv.OnServerEvent:Connect(function(player, data)
	if type(data) ~= "table" then return end
	-- nothing is accepted before the save was read: a client that started without it can't overwrite it
	if not loaded[player] then return end
	local okJ, json = pcall(HttpService.JSONEncode, HttpService, data)
	if not okJ or #json > MAX_SAVE_BYTES then
		warn("[JuiceRonin] " .. player.Name .. " save rejected (not storable)")
		return
	end
	for _, k in { "money", "seeds", "earned" } do
		if data[k] ~= nil and not finite(data[k]) then
			warn(("[JuiceRonin] %s save rejected (%s not finite)"):format(player.Name, k))
			return
		end
	end
	local old = cache[player]
	local mins = (os.clock() - (lastSaveAt[player] or os.clock())) / 60
	-- the daily streak is decided here, never by the client
	data.daily = old and old.daily or data.daily
	-- seeds are sold for Robux: they may only grow by drops (a refilling allowance) + server grants (purchases,
	-- daily). The old "+30 per save" let 100 quick saves add 3000 seeds.
	local allow = math.min(SEED_BURST, (seedAllow[player] or 0) + mins * SEEDS_PER_MIN)
	local base = old and (tonumber(old.seeds) or 0) or 0
	local credit = seedCredit[player] or 0
	local sNew = tonumber(data.seeds) or 0
	if sNew > base + allow + credit then
		warn(("[JuiceRonin] %s seeds %d > limit %d, clamped"):format(player.Name, sNew, base + allow + credit))
		sNew = math.floor(base + allow + credit)
		data.seeds = sNew
	end
	local growth = math.max(0, sNew - base)
	local fromDrops = math.min(growth, allow)
	seedAllow[player] = allow - fromDrops
	seedCredit[player] = math.max(0, credit - (growth - fromDrops))
	-- leaderboard value: the save's data.earned, but its growth is capped (a client can write any number)
	local prev = boardVal[player] or 0
	local cap = math.max(prev, 10000) * EARN_X_PER_MIN ^ math.min(mins, 30) + (earnCredit[player] or 0)
	local claimed = tonumber(data.earned) or 0
	boardVal[player] = math.max(prev, math.min(claimed, cap))
	earnCredit[player] = 0
	lastSaveAt[player] = os.clock()
	cache[player] = data
	pushBoard(player)
	if not lastWrite[player] or os.clock() - lastWrite[player] > 30 then
		write(player)
	end
end)

-- final writes when a player leaves (or the server closes); waits for them, then frees the session lock
local finishing = {}
local active = 0
local function finish(player)
	if finishing[player] then return end
	finishing[player] = true
	active += 1
	pushBoard(player, true)
	local ok = true
	if loaded[player] then ok = write(player, 5) end
	if premReady[player] then ok = savePrem(player, 5) and ok end
	writeBadge(player)
	-- on a failed write the lock stays: the next server waits LOCK_WAIT s, then takes over
	if ok then releaseLock(player) else warn("[JuiceRonin] final save of " .. player.UserId .. " failed") end
	active -= 1
	cache[player], lastWrite[player], loaded[player], boardSent[player] = nil, nil, nil, nil
	prem[player], premReady[player], seedCredit[player], clubCache[player], lastSaveAt[player] = nil, nil, nil, nil, nil
	obSent[player], fnSess[player], trackBudget[player] = nil, nil, nil
	session[player], locked[player], seedAllow[player], boardVal[player], earnCredit[player] = nil, nil, nil, nil, nil
	receiptBusy[player], finishing[player] = nil, nil
end

Players.PlayerRemoving:Connect(finish)

game:BindToClose(function()
	for _, p in Players:GetPlayers() do task.spawn(finish, p) end
	if STUDIO then return end
	local t0 = os.clock()
	task.wait(0.5)
	while active > 0 and os.clock() - t0 < 25 do task.wait(0.2) end
end)
