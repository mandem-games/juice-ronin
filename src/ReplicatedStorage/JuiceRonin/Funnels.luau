--!strict
-- Analytics funnels (2026-12-09, user: "открой плейс, добавь фанелы"). Shown in Creator Hub > Analytics > Funnels.
-- The client only names a step; the server (Main.server.luau, "Track" remote) checks it against these lists and
-- calls AnalyticsService. Scenes call Funnels.ob / Funnels.step; they do nothing when ctx.track is missing (shot
-- drivers), so no scene needs a guard.
--
-- Onboarding (one-time per player, AnalyticsService:LogOnboardingFunnelStepEvent): every step is sent once in the
-- player's life, remembered in the save (data.ob[key] = true; string keys: a sparse array would not survive
-- the DataStore / remote encoding). Saves that already played before funnels existed
-- are marked as done (Game.client), so the funnel shows new players only.
-- Recurring (AnalyticsService:LogFunnelStepEvent): the server opens a new funnel session at step 1 and logs a later
-- step only once per session, in order.
local Funnels = {}

Funnels.ONBOARDING = {
	"Game Loaded", -- 1 the client got its save
	"Controls Chosen", -- 2 first-launch controls picker
	"Pressed Play", -- 3 menu PLAY / CONTINUE
	"First Hunt Started", -- 4
	"First Fruit Sliced", -- 5
	"First Hunt Finished", -- 6 results -> back to the stand or hunt again
	"First Juice Sold", -- 7 a customer paid for a bottle
	"First Upgrade Bought", -- 8 skill tree
	"Second Hunt Started", -- 9
	"First Boss Beaten", -- 10
	"Five Hunts Played", -- 11
	"Map 3 Opened", -- 12
	"First Rebirth", -- 13
}

Funnels.OB = {
	loaded = 1, controls = 2, play = 3, hunt1 = 4, slice1 = 5, huntEnd1 = 6, sold1 = 7, upgrade1 = 8, hunt2 = 9,
	boss1 = 10, hunts5 = 11, map3 = 12, rebirth1 = 13,
}

Funnels.RECURRING = {
	Hunt = { "Hunt Started", "Card Picked", "Boss Appeared", "Boss Beaten" },
	-- step 3 is logged by the server when a Robux purchase is granted after step 2
	Store = { "Store Opened", "Buy Pressed", "Purchased" },
}

-- key by step number (1..13)
Funnels.KEY = {}
for k, i in Funnels.OB do Funnels.KEY[i] = k end

-- onboarding step by key (see Funnels.OB); sent once per player, strictly in step order (2026-12-09: "First Boss
-- Beaten" fired inside the first hunt, before steps 6-9, and the dashboard showed it nameless with 86% churn).
-- A step reached early waits in data.obp until every lower step was sent. Every step that can be skipped has
-- another way to count (closing the controls picker counts as "Controls Chosen").
function Funnels.ob(ctx, key: string)
	local step = Funnels.OB[key]
	local data = ctx.data
	if not step or not data then return end
	data.ob = data.ob or {}
	data.obp = data.obp or {}
	if data.ob[key] or data.obp[key] then return end
	data.obp[key] = true
	local sent = false
	for i = 1, #Funnels.ONBOARDING do
		local k = Funnels.KEY[i]
		if not data.ob[k] then
			if not data.obp[k] then break end
			data.obp[k] = nil
			data.ob[k] = true
			sent = true
			if ctx.track then ctx.track("ob", i) end
		end
	end
	if ctx.save then ctx.save(sent) end
end

-- recurring funnel step (step 1 opens a new session on the server)
function Funnels.step(ctx, funnel: string, step: number)
	if ctx.track then ctx.track("fn", funnel, step) end
end

-- saves from the unordered version (2026-12-09): a step below the highest one already sent that never fired would
-- block the ordered queue forever, so it is marked as sent (without sending)
function Funnels.repair(data)
	local ob = data.ob
	if type(ob) ~= "table" then return end
	local top = 0
	for i = 1, #Funnels.ONBOARDING do
		if ob[Funnels.KEY[i]] then top = i end
	end
	for i = 1, top do ob[Funnels.KEY[i]] = true end
end

-- saves from before funnels: everything counts as done, nothing is sent
function Funnels.markLegacy(data)
	data.ob = {}
	data.obp = nil
	for key in Funnels.OB do data.ob[key] = true end
end

return Funnels
