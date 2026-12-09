-- Juice Ronin audio (2026-12-08, user: "сделай все звуки сразу, theme, attack и тд, 8 битный").
-- All effects are our own 8-bit synth (tools/sfx.py) packed into ONE audio asset; each effect plays its slice of it
-- through Sound.PlaybackRegion (SfxMap: name -> { start, length }). Music = 3 looping tracks.
-- Sfx.play(name, volume?, pitch?)   Sfx.music("theme" | "hunt" | "boss" | nil)   Sfx.setVolumes(sfx01, music01)
-- Until the asset ids below are filled, effects fall back to Roblox built-in sounds and music stays silent.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local SfxMap = require(script.Parent.SfxMap)

local Sfx = {}

Sfx.Ids = { -- rbxassetid numbers (tools/sfx.py + upload); 0 = not uploaded yet
	sheet = 75420274658194, -- uploaded 2026-12-08 (Open Cloud via Studio)
	theme = 89833528878097,
	hunt = 89392078718781,
	boss = 87925857800692,
}

-- per effect: volume, pitch, min gap (s)
local DEF = {
	click = { 0.45, 1, 0.03 }, open = { 0.45, 1 }, close = { 0.4, 1 }, tab = { 0.4, 1 }, deny = { 0.5, 1, 0.15 },
	buy = { 0.5, 1, 0.05 }, upgrade = { 0.55, 1, 0.05 }, claim = { 0.6, 1 }, coin = { 0.32, 1, 0.05 }, coins = { 0.5, 1, 0.2 },
	swing = { 0.32, 1, 0.04 }, hit = { 0.35, 1, 0.03 }, slice = { 0.4, 1, 0.04 }, splat = { 0.4, 1, 0.05 },
	crit = { 0.45, 1, 0.05 }, double = { 0.4, 1, 0.05 }, giant = { 0.55, 1, 0.1 }, star = { 0.5, 1, 0.1 },
	card = { 0.5, 1 }, pick = { 0.55, 1 }, item = { 0.45, 1, 0.05 }, shuriken = { 0.4, 1, 0.08 }, boom = { 0.6, 1, 0.08 },
	magnet = { 0.45, 1 }, dragon = { 0.6, 1 }, zap = { 0.45, 1, 0.08 }, frost = { 0.45, 1 }, seed = { 0.5, 1, 0.05 },
	low = { 0.4, 1, 0.8 }, over = { 0.55, 1 }, warn = { 0.55, 1 }, bossin = { 0.7, 1 }, bosshit = { 0.4, 1, 0.05 },
	bosskill = { 0.7, 1 }, unlock = { 0.65, 1 }, blade = { 0.6, 1 }, unsheath = { 0.45, 1 },
	peg = { 0.16, 1, 0.035 }, bin = { 0.25, 1, 0.05 }, splash = { 0.3, 1, 0.08 }, bottle = { 0.2, 1, 0.06 },
	snap = { 0.4, 1, 0.04 }, rebirth = { 0.75, 1 },
}

-- built-in stand-ins while the sheet is not uploaded
local FALLBACK = {
	slice = { "rbxasset://sounds/swordslash.wav", 1.25 }, splat = { "rbxasset://sounds/swordslash.wav", 1.1 },
	swing = { "rbxasset://sounds/swordlunge.wav", 1.4 }, double = { "rbxasset://sounds/swordlunge.wav", 1.6 },
	hit = { "rbxasset://sounds/collide.wav", 1.6 }, bosshit = { "rbxasset://sounds/collide.wav", 1.0 },
	crit = { "rbxasset://sounds/swordslash.wav", 1.6 }, peg = { "rbxasset://sounds/clickfast.wav", 1.8 },
	coin = { "rbxasset://sounds/electronicpingshort.wav", 1.6 }, coins = { "rbxasset://sounds/electronicpingshort.wav", 1.8 },
	click = { "rbxasset://sounds/button.wav", 1.0 }, open = { "rbxasset://sounds/button.wav", 1.2 },
	close = { "rbxasset://sounds/button.wav", 0.9 }, tab = { "rbxasset://sounds/button.wav", 1.3 },
	deny = { "rbxasset://sounds/button.wav", 0.6 }, buy = { "rbxasset://sounds/electronicpingshort.wav", 1.0 },
	upgrade = { "rbxasset://sounds/electronicpingshort.wav", 1.2 }, splash = { "rbxasset://sounds/impact_water.mp3", 1.3 },
	boom = { "rbxasset://sounds/collide.wav", 0.5 }, giant = { "rbxasset://sounds/collide.wav", 0.6 },
	bossin = { "rbxasset://sounds/collide.wav", 0.4 }, over = { "rbxasset://sounds/uuhhh.mp3", 1.0 },
	unsheath = { "rbxasset://sounds/unsheath.wav", 1.0 }, blade = { "rbxasset://sounds/unsheath.wav", 0.8 },
	snap = { "rbxasset://sounds/snap.mp3", 1.2 }, bin = { "rbxasset://sounds/clickfast.wav", 1.2 },
	bottle = { "rbxasset://sounds/clickfast.wav", 1.0 },
}
local FALLBACK_STAR = { "rbxasset://sounds/electronicpingshort.wav", 0.8 } -- every other effect

local sfxVolume, musicVolume = 1, 1
local pool, last = {}, {}
local folder = Instance.new("Folder")
folder.Name = "JuiceRoninSfx"
folder.Parent = SoundService

local useSheet = Sfx.Ids.sheet ~= 0

local function make(name: string): Sound
	local s = Instance.new("Sound")
	local region = SfxMap[name]
	if useSheet and region then
		s.SoundId = "rbxassetid://" .. Sfx.Ids.sheet
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(region[1], region[1] + region[2])
	else
		local fb = FALLBACK[name] or FALLBACK_STAR
		s.SoundId = fb[1]
	end
	s.Parent = folder
	return s
end

local function get(name: string): Sound
	local list = pool[name]
	if not list then
		list = { i = 0 }
		for k = 1, 5 do list[k] = make(name) end
		pool[name] = list
	end
	list.i = list.i % #list + 1
	return list[list.i]
end

function Sfx.play(name: string, volume: number?, pitch: number?)
	local def = DEF[name]
	if not def or sfxVolume <= 0 then return end
	local now = os.clock()
	if last[name] and now - last[name] < (def[3] or 0.02) then return end
	last[name] = now
	local s = get(name)
	local basePitch = (not useSheet and (FALLBACK[name] or FALLBACK_STAR)[2]) or def[2]
	s.Volume = def[1] * (volume or 1) * sfxVolume
	s.PlaybackSpeed = (pitch or basePitch) * (0.96 + math.random() * 0.08)
	s.TimePosition = useSheet and SfxMap[name] and SfxMap[name][1] or 0
	s:Play()
end

------------------------------------------------------------------ music
local MUSIC_VOL = { theme = 0.32, hunt = 0.3, boss = 0.34 }
local tracks, current = {}, nil

local function track(name: string): Sound?
	local id = Sfx.Ids[name]
	if not id or id == 0 then return nil end
	if not tracks[name] then
		local s = Instance.new("Sound")
		s.Name = "music_" .. name
		s.SoundId = "rbxassetid://" .. id
		s.Looped = true
		s.Volume = 0
		s.Parent = folder
		tracks[name] = s
	end
	return tracks[name]
end

local FADE = TweenInfo.new(0.6, Enum.EasingStyle.Linear)
-- crossfades to the named track (nil = silence); the same track keeps playing
function Sfx.music(name: string?)
	if name == current then return end
	local old = current and tracks[current]
	if old then
		local tw = TweenService:Create(old, FADE, { Volume = 0 })
		tw.Completed:Connect(function()
			if old.Volume <= 0.001 then old:Stop() end
		end)
		tw:Play()
	end
	current = name
	local s = name and track(name)
	if s then
		if not s.IsPlaying then
			s.TimePosition = 0
			s:Play()
		end
		TweenService:Create(s, FADE, { Volume = MUSIC_VOL[name] * musicVolume }):Play()
	end
end

-- 0..1 each (Settings sliders)
function Sfx.setVolumes(sfx: number?, music: number?)
	if sfx then sfxVolume = math.clamp(sfx, 0, 1) end
	if music then
		musicVolume = math.clamp(music, 0, 1)
		local s = current and tracks[current]
		if s then s.Volume = MUSIC_VOL[current] * musicVolume end
	end
end

return Sfx
