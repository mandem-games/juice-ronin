--!native
-- Juice Ronin client: one EditableImage (480x270) shown with nearest scaling; scenes draw into Canvas.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local GuiService = game:GetService("GuiService")

local JR = ReplicatedStorage:WaitForChild("JuiceRonin")
local Canvas = require(JR.Canvas)
local Config = require(JR.Config)
local Art = require(JR.Art)
local Sfx = require(JR.Sfx)
local Premium = require(JR.Premium)
local Funnels = require(JR.Funnels)
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

------------------------------------------------------------------ screen
local W, H = Canvas.W, Canvas.H
local image = AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
assert(image, "EditableImage unavailable: enable Game Settings > Security > Allow Mesh / Image APIs")

local gui = Instance.new("ScreenGui")
gui.Name = "JuiceRonin"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None
gui.DisplayOrder = 10
gui.Parent = player:WaitForChild("PlayerGui")

local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(34, 22, 32)
back.BorderSizePixel = 0
back.Parent = gui

local view = Instance.new("ImageLabel")
view.Name = "View"
view.BackgroundTransparency = 1
view.ImageContent = Content.fromObject(image)
view.ResampleMode = Enum.ResamplerMode.Pixelated
view.AnchorPoint = Vector2.new(0.5, 0.5)
view.Position = UDim2.fromScale(0.5, 0.5)
view.Parent = back

local scale = 1
-- canvas-space rectangle (0,0)-(safe.x,safe.y) covered by Roblox's own top-left buttons (menu, chat...).
-- Scenes keep their buttons out of it (ctx.safe). Zero when the buttons sit outside the canvas.
local safe = { x = 0, y = 0 }
local function updateSafe()
	local inset = GuiService.TopbarInset
	local p, s = view.AbsolutePosition, view.AbsoluteSize
	if s.X <= 0 then return end
	local k = s.X / W
	local sx = math.ceil((inset.Min.X - p.X) / k) + 2
	-- On phones the view's AbsolutePosition.Y can carry the device top inset (Studio iPhone emulation: -78)
	-- while the buttons are drawn just under the screen top: measured bottom = TopbarInset.Max.Y + ~15.
	local sy = math.ceil(math.min(inset.Max.Y - p.Y, inset.Max.Y + 16) / k)
	if sx <= 2 or sy <= 2 then sx, sy = 0, 0 end
	safe.x, safe.y = sx, sy
end
local function layout()
	local size = gui.AbsoluteSize
	if size.X <= 0 then return end
	local fit = math.min(size.X / W, size.Y / H)
	-- integer scale keeps every pixel the same size; below x2 use exact fit (phones are high-DPI anyway)
	scale = if fit >= 2 then math.floor(fit) else fit
	view.Size = UDim2.fromOffset(math.floor(W * scale + 0.5), math.floor(H * scale + 0.5))
	task.defer(updateSafe)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateSafe)
layout()

------------------------------------------------------------------ input (canvas coordinates)
-- input.device: "pc" (mouse+keyboard) | "touch" | "pad" (gamepad), switches to whatever was used last.
-- input.scheme: control scheme picked in settings for that device: "cursor" (samurai follows the cursor /
--   finger / gamepad cursor) or "move" (WASD / joystick moves the samurai, it slashes by itself).
-- input.moveX/moveY: -1..1 move vector from WASD/arrows or the left stick (y down = positive).
-- Gamepad: left stick moves the cursor (input.x/y) unless input.captureStick is set this frame (Hunt in
--   "move" scheme); ButtonA = click (down/pressed/released); other buttons land in keys/held by KeyCode.
local input = { x = W / 2, y = H / 2, down = false, pressed = false, released = false, wheel = 0, keys = {}, held = {},
	dx = 0, dy = 0, touch = false, rdown = false, rpressed = false,
	device = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and "touch" or (UIS.GamepadEnabled and not UIS.KeyboardEnabled and not UIS.TouchEnabled) and "pad" or "pc",
	scheme = "cursor", moveX = 0, moveY = 0 }
input.touch = input.device == "touch"
local pad = { x = 0, y = 0 }

local function toCanvas(px: number, py: number)
	local p = view.AbsolutePosition
	local s = view.AbsoluteSize
	return (px - p.X) / s.X * W, (py - p.Y) / s.Y * H
end

local function setDevice(d: string)
	input.device = d
	input.touch = d == "touch"
end

local GAMEPAD = {
	[Enum.UserInputType.Gamepad1] = true, [Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true, [Enum.UserInputType.Gamepad4] = true,
}

UIS.InputBegan:Connect(function(io, gp)
	local t = io.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		if t == Enum.UserInputType.Touch then
			setDevice("touch")
			input.x, input.y = toCanvas(io.Position.X, io.Position.Y)
		else
			setDevice("pc")
		end
		input.down, input.pressed = true, true
	elseif t == Enum.UserInputType.MouseButton2 then
		setDevice("pc")
		input.rdown, input.rpressed = true, true
	elseif t == Enum.UserInputType.Keyboard then
		setDevice("pc")
		input.keys[io.KeyCode] = true
		input.held[io.KeyCode] = true
	elseif GAMEPAD[t] then
		setDevice("pad")
		input.keys[io.KeyCode] = true
		input.held[io.KeyCode] = true
		if io.KeyCode == Enum.KeyCode.ButtonA then
			input.down, input.pressed = true, true
		end
	end
end)
UIS.InputEnded:Connect(function(io)
	local t = io.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		input.down, input.released = false, true
	elseif t == Enum.UserInputType.MouseButton2 then
		input.rdown = false
	elseif t == Enum.UserInputType.Keyboard then
		input.held[io.KeyCode] = nil
	elseif GAMEPAD[t] then
		input.held[io.KeyCode] = nil
		if io.KeyCode == Enum.KeyCode.ButtonA then
			input.down, input.released = false, true
		elseif io.KeyCode == Enum.KeyCode.Thumbstick1 then
			pad.x, pad.y = 0, 0
		end
	end
end)
UIS.InputChanged:Connect(function(io)
	local t = io.UserInputType
	if t == Enum.UserInputType.MouseWheel then
		input.wheel += io.Position.Z
	elseif t == Enum.UserInputType.Touch then
		input.x, input.y = toCanvas(io.Position.X, io.Position.Y)
	elseif t == Enum.UserInputType.MouseMovement then
		if io.Delta.Magnitude > 0 then setDevice("pc") end
	elseif GAMEPAD[t] and io.KeyCode == Enum.KeyCode.Thumbstick1 then
		local v = Vector2.new(io.Position.X, -io.Position.Y)
		if v.Magnitude < 0.2 then
			pad.x, pad.y = 0, 0
		else
			setDevice("pad")
			local k = math.min(1, (v.Magnitude - 0.2) / 0.75) / v.Magnitude
			pad.x, pad.y = v.X * k, v.Y * k
		end
	end
end)
UIS.MouseIconEnabled = false
pcall(function() GuiService.AutoSelectGuiEnabled = false end)

local KC = Enum.KeyCode
local function keyAxis(neg1, neg2, pos1, pos2): number
	local h = input.held
	return ((h[pos1] or h[pos2]) and 1 or 0) - ((h[neg1] or h[neg2]) and 1 or 0)
end

-- per frame: move vector, gamepad cursor, scheme
local function pollInput(dt: number, data)
	local kx = keyAxis(KC.A, KC.Left, KC.D, KC.Right)
	local ky = keyAxis(KC.W, KC.Up, KC.S, KC.Down)
	if kx ~= 0 or ky ~= 0 then
		local l = math.sqrt(kx * kx + ky * ky)
		input.moveX, input.moveY = kx / l, ky / l
	else
		input.moveX, input.moveY = pad.x, pad.y
	end
	local set = data.settings or {}
	input.scheme = set[input.device] or Config.defaultScheme(input.device)
	if input.device == "pc" then
		local m = UIS:GetMouseLocation()
		input.x, input.y = toCanvas(m.X, m.Y)
	elseif input.device == "pad" and not input.captureStick then
		local l = math.sqrt(pad.x * pad.x + pad.y * pad.y)
		if l > 0 then
			local sp = 70 + 230 * l * l -- slow near the centre for precise aiming, fast at full tilt
			input.x = math.clamp(input.x + pad.x * sp * dt, 0, W - 1)
			input.y = math.clamp(input.y + pad.y * sp * dt, 0, H - 1)
		end
	end
end

------------------------------------------------------------------ save
local remotes = ReplicatedStorage:WaitForChild("JuiceRoninRemotes")
-- Load returns (data | nil for a new player, "ok" | "error"). On "error" the server could not read the save: the game
-- must not start with an empty one (its saves would replace the real progress), so it waits here and asks again.
-- (2026-12-09, user: "сохранения и дыры поправь")
local data
do
	local tries = 0
	local msgCanvas = nil
	while true do
		local ok, res, status = pcall(remotes.Load.InvokeServer, remotes.Load)
		if ok and status ~= "error" then
			data = res
			break
		end
		tries += 1
		msgCanvas = msgCanvas or Canvas.new()
		msgCanvas:clear(Canvas.OUTLINE)
		local white, gold = Canvas.rgb(255, 255, 255), Canvas.rgb(255, 200, 58)
		msgCanvas:text("LOADING YOUR SAVE...", W / 2, H / 2 - 22, gold, { align = "center", scale = 2 })
		msgCanvas:text("THE SAVE SERVICE IS SLOW RIGHT NOW", W / 2, H / 2 + 4, white, { align = "center" })
		msgCanvas:text("TRYING AGAIN (" .. tries .. ")", W / 2, H / 2 + 18, white, { align = "center" })
		pcall(msgCanvas.present, msgCanvas, image)
		task.wait(math.min(10, 2 + tries))
	end
end
if type(data) ~= "table" or data.v ~= Config.SAVE_VERSION then
	data = Config.newData()
end
-- tutorial (2026-12-08): saves from before it existed that already played skip it
if data.tut == nil and ((tonumber(data.runs) or 0) > 0 or (tonumber(data.money) or 0) > 0) then data.tut = 99 end
-- funnels (2026-12-09): saves that played before them count as done, so the onboarding funnel shows new players only
if data.ob == nil and ((tonumber(data.runs) or 0) > 0 or (tonumber(data.money) or 0) > 0) then Funnels.markLegacy(data) end
Funnels.repair(data)
for k, v in Config.newData() do
	if data[k] == nil then data[k] = v end
end
-- maps added later (7-8, 2026-12-08): a beaten last map opens the next one
for m = 1, #Config.Maps - 1 do
	if data.bosses[m] or data.bosses[tostring(m)] then data.unlocked = math.max(data.unlocked or 1, m + 1) end
end
-- sound settings (Settings overlay toggles): data.settings.sound / .music, false = off
do
	local set = data.settings or {}
	Sfx.setVolumes(set.sound == false and 0 or 1, set.music == false and 0 or 1)
end

local dirty, lastSave = false, os.clock()
local function save(now: boolean?)
	dirty = true
	if now then
		remotes.Save:FireServer(data)
		dirty, lastSave = false, os.clock()
	end
end

------------------------------------------------------------------ scenes
local canvas = Canvas.new()
local scenes = {}
local current, currentName = nil, nil
local ctx = {}
ctx.data = data
ctx.canvas = canvas
ctx.input = input
ctx.time = 0
ctx.safe = safe
ctx.save = save
ctx.sfx = Sfx.play
ctx.music = Sfx.music -- "theme" | "hunt" | "boss" | nil (crossfade); scenes switch it, Hunt uses "boss"
ctx.setVolumes = Sfx.setVolumes -- (sfx 0..1, music 0..1), from data.settings.sound / .music
-- ctx.request(name, arg, callback): async server call (RemoteFunction under JuiceRoninRemotes),
-- callback(result) runs later, outside the frame. Used for "Daily" ("state"|"claim") and "Leaderboard".
function ctx.request(name: string, arg, callback)
	task.spawn(function()
		local rf = remotes:FindFirstChild(name)
		local ok, res = false, nil
		if rf then ok, res = pcall(rf.InvokeServer, rf, arg) end
		if callback then callback(if ok then res else nil) end
	end)
end
-- ctx.track(kind, ...): analytics funnel step for the server ("Track" remote); scenes call Funnels.ob / Funnels.step
function ctx.track(...)
	remotes.Track:FireServer(...)
end
Funnels.ob(ctx, "loaded")
------------------------------------------------------------------ premium (Robux)
-- ctx.premium: server state { passes, boosts, tokens, owned, club, now, version } (see Premium.luau).
-- ctx.has(passKey|"club"), ctx.boostLeft(key) -> sec, ctx.buy(key) -> "prompt"|"granted"|"soon",
-- ctx.canBuy(key), ctx.useToken(key) -> bool, ctx.cosmetic(slot) -> equipped owned skin id or "default",
-- ctx.lastGrant = { key, coins?, seeds?, t = os.clock() } after every purchase (for toasts).
ctx.premium = Premium.newState()
local timeOffset = 0
data.appliedGrants = data.appliedGrants or {}
local function applyState(st)
	if type(st) ~= "table" then return end
	data.appliedGrants = data.appliedGrants or {}
	local pr = ctx.premium
	pr.passes, pr.boosts, pr.tokens, pr.owned = st.passes or {}, st.boosts or {}, st.tokens or {}, st.owned or {}
	pr.club = st.club == true
	timeOffset = (st.now or os.time()) - os.time()
	pr.now = os.time() + timeOffset
	pr.version += 1
	-- pending seeds/coins: apply once (remembered in the save), then acknowledge
	for _, g in st.pending or {} do
		local id = tostring(g.gid)
		if not data.appliedGrants[id] then
			data.appliedGrants[id] = true
			if g.seeds then data.seeds = (data.seeds or 0) + g.seeds end
			if g.coins then
				data.money = (data.money or 0) + g.coins
				data.earned = (data.earned or 0) + g.coins
				ctx.grantCoins = (ctx.grantCoins or 0) + g.coins
			end
			ctx.lastGrant = { key = g.key, coins = g.coins, seeds = g.seeds, t = os.clock() }
			save(true)
		end
		remotes.Ack:FireServer(g.gid)
	end
	-- keep the applied-grants memo small
	local n = 0
	for _ in data.appliedGrants do n += 1 end
	if n > 80 then
		local ids = {}
		for k in data.appliedGrants do table.insert(ids, tonumber(k)) end
		table.sort(ids)
		for i = 1, #ids - 60 do data.appliedGrants[tostring(ids[i])] = nil end
	end
	local gr = st.grant
	if gr and not gr.pending then
		ctx.lastGrant = { key = gr.key, t = os.clock() }
	end
end
remotes.Premium.OnClientEvent:Connect(applyState)
task.spawn(function()
	local ok, st = pcall(remotes.PremiumGet.InvokeServer, remotes.PremiumGet)
	if ok then applyState(st) end
end)

-- show the price this player will really pay: Roblox regional pricing can make it lower than the base robux in
-- Premium (e.g. 199 -> 131). Every screen reads item.robux when it draws, so updating the client copy is enough.
for _, set in { { Premium.Passes, Enum.InfoType.GamePass }, { Premium.Products, Enum.InfoType.Product } } do
	for _, item in set[1] do
		if type(item.id) == "number" and item.id ~= 0 then
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, item.id, set[2])
				if ok and type(info) == "table" and type(info.PriceInRobux) == "number" and info.PriceInRobux > 0 then
					item.robux = info.PriceInRobux
				end
			end)
		end
	end
end

function ctx.has(key: string): boolean
	if key == "club" then return ctx.premium.club end
	return ctx.premium.passes[key] == true
end
function ctx.boostLeft(key: string): number
	return math.max(0, (ctx.premium.boosts[key] or 0) - (os.time() + timeOffset))
end
function ctx.canBuy(key: string): boolean
	local kind, item = Premium.find(key)
	if not item then return false end
	return RunService:IsStudio() or (item.id ~= 0 and item.id ~= "")
end
function ctx.buy(key: string): string
	local kind, item = Premium.find(key)
	if not item then return "soon" end
	-- Studio: passes are granted through DevGrant too (the creator owns every pass on Roblox's side, so a purchase
	-- prompt would only say "already owned"; the server ignores that ownership for the creator)
	if item.id == 0 or item.id == "" or (kind == "pass" and RunService:IsStudio()) then
		if RunService:IsStudio() and remotes:FindFirstChild("DevGrant") then
			remotes.DevGrant:FireServer(key) -- Studio test purchase for products not created yet
			return "granted"
		end
		return "soon"
	end
	local ok = pcall(function()
		if kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		elseif kind == "sub" then
			MarketplaceService:PromptSubscriptionPurchase(player, item.id)
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end)
	return ok and "prompt" or "soon"
end
function ctx.useToken(key: string): boolean
	local t = ctx.premium.tokens
	if (t[key] or 0) <= 0 then return false end
	t[key] -= 1
	if t[key] <= 0 then t[key] = nil end
	ctx.premium.version += 1
	remotes.UseToken:FireServer(key)
	return true
end
function ctx.cosmetic(slot: string): string
	local eq = data.cosmetics and data.cosmetics[slot]
	if eq and eq ~= "default" and ctx.premium.owned["skin_" .. slot .. "_" .. eq] then return eq end
	return "default"
end

function ctx.stats(run)
	ctx.premium.now = os.time() + timeOffset
	return Config.stats(data, run, ctx.premium)
end
function ctx.go(name: string, params)
	if current and current.exit then current:exit() end
	local mod = scenes[name]
	if not mod then
		mod = require(JR.Scenes[name])
		scenes[name] = mod
	end
	current = mod.new(ctx)
	currentName = name
	Sfx.music(name == "Hunt" and "hunt" or "theme")
	if current.enter then current:enter(params or {}) end
end
ctx.wipe = 0 -- scene transition wipe timer (drawn on top)
function ctx.goWipe(name: string, params)
	ctx.wipe = 0.35
	ctx.wipeTo = { name, params }
end

Art.init()
ctx.go("Menu")

-- Studio-only test hook: PlayerGui.JuiceRonin.Debug:Invoke("go", "Hunt", {map=1}) / ("data", key, value) / ("stats")
if RunService:IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "Debug"
	dbg.OnInvoke = function(cmd, a, b)
		if cmd == "go" then ctx.go(a, b or {}) return "ok" end
		if cmd == "data" then data[a] = b return "ok" end
		if cmd == "tree" then data.tree[a] = b return "ok" end
		if cmd == "frame" then return { ms = ctx.lastMs, scene = currentName, scale = scale, money = data.money, safe = { safe.x, safe.y } } end
		if cmd == "safe" then safe.x, safe.y = a, b return "ok" end
		if cmd == "device" then setDevice(a) return "ok" end
		if cmd == "grant" then remotes.DevGrant:FireServer(a) return "ok" end
		if cmd == "bench" then -- ms per call of the current scene's draw and update (dt 0)
			local n = a or 20
			local t = os.clock()
			for _ = 1, n do current:draw(canvas) end
			local d = (os.clock() - t) * 1000 / n
			t = os.clock()
			for _ = 1, n do current:update(b or 0, input) end
			return { draw = d, update = (os.clock() - t) * 1000 / n, scene = currentName }
		end
		if cmd == "price" then local _, item = Premium.find(a) return item and item.robux end
		if cmd == "buy" then return ctx.buy(a) end
		if cmd == "revoke" then remotes.DevGrant:FireServer(a, true) return "ok" end
		if cmd == "premium" then return { passes = ctx.premium.passes, tokens = ctx.premium.tokens, owned = ctx.premium.owned, boosts = ctx.premium.boosts, club = ctx.premium.club, seeds = data.seeds, money = data.money } end
		if cmd == "input" then return { device = input.device, scheme = input.scheme, x = input.x, y = input.y, mx = input.moveX, my = input.moveY } end
		return "?"
	end
	dbg.Parent = gui
end

-- published place without "Allow Mesh / Image APIs": WritePixelsBuffer throws every frame and the
-- player sees Roblox's checkerboard. Say it once on screen and stop drawing.
local blocked = false
local function presentOk(c): boolean
	if blocked then return false end
	local ok, err = pcall(c.present, c, image)
	if ok then return true end
	blocked = true
	warn("[JuiceRonin] " .. tostring(err))
	view.Visible = false
	local msg = Instance.new("TextLabel")
	msg.Size = UDim2.fromScale(1, 1)
	msg.BackgroundTransparency = 1
	msg.TextColor3 = Color3.new(1, 1, 1)
	msg.TextScaled = false
	msg.TextSize = 22
	msg.Font = Enum.Font.Code
	msg.TextWrapped = true
	msg.Text = "Juice Ronin can't draw: the owner must enable\nGame Settings > Security > Allow Mesh / Image APIs"
	msg.Parent = back
	return false
end

-- data.incomeRate: coins a minute over the hunt + stand cycle (Config.incomePerMin: COIN PACK, daily reward).
-- Sampled every 30 s outside the menu; coins from Robux packs are left out (ctx.grantCoins).
local incomeT, incomeE = os.clock(), nil
ctx.grantCoins = 0
local function trackIncome()
	local now = os.clock()
	if now - incomeT < 30 then return end
	local e = tonumber(data.earned) or 0
	if incomeE and currentName ~= "Menu" then
		local sample = math.max(0, e - incomeE - ctx.grantCoins) / ((now - incomeT) / 60)
		local old = tonumber(data.incomeRate)
		data.incomeRate = (old and old == old) and (old * 0.85 + sample * 0.15) or sample
	end
	incomeT, incomeE, ctx.grantCoins = now, e, 0
end

local function frame(dt: number)
	dt = math.min(dt, 1 / 20)
	ctx.time += dt
	pollInput(dt, data)
	if ctx.wipe > 0 then
		local before = ctx.wipe
		ctx.wipe -= dt
		if before > 0.175 and ctx.wipe <= 0.175 and ctx.wipeTo then
			local to = ctx.wipeTo
			ctx.wipeTo = nil
			ctx.go(to[1], to[2])
		end
	end
	local t0 = os.clock()
	input.captureStick = false -- scenes set it again each frame while the stick drives the samurai
	local ok, err = pcall(function()
		current:update(dt, input)
		current:draw(canvas)
	end)
	ctx.lastMs = (ctx.lastMs or 0) * 0.9 + (os.clock() - t0) * 100
	if not ok then
		warn("[JuiceRonin] " .. currentName .. ": " .. tostring(err))
		canvas:setOffset(0, 0)
		canvas:setClip()
		canvas:rect(0, H - 12, W, 12, Canvas.rgb(120, 20, 30))
		canvas:text(string.sub(tostring(err), 1, 90), 2, H - 10, Canvas.WHITE)
	end
	-- wipe: pixel diamonds closing/opening
	if ctx.wipe > 0 then
		canvas:setOffset(0, 0)
		canvas:setClip()
		local k = 1 - math.abs(ctx.wipe - 0.175) / 0.175 -- 0 -> 1 -> 0
		local cell = 16
		for gy = 0, H / cell do
			for gx = 0, W / cell do
				local r = math.floor(k * 13 - ((gx + gy) % 3) * 0.5)
				if r > 0 then
					local cx, cy = gx * cell + 8, gy * cell + 8
					for dy = -r, r do
						local span = r - math.abs(dy)
						canvas:rect(cx - span, cy + dy, span * 2 + 1, 1, Canvas.OUTLINE)
					end
				end
			end
		end
	end
	if not presentOk(canvas) then return end
	input.pressed, input.released, input.rpressed = false, false, false
	input.wheel = 0
	table.clear(input.keys)
	if dirty and os.clock() - lastSave > 8 then save(true) end
	trackIncome()
end

RunService.RenderStepped:Connect(frame)
player.AncestryChanged:Connect(function()
	if dirty then save(true) end
end)
