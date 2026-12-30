--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local HudController = require(script.Parent:WaitForChild("HudController") :: ModuleScript)
local SettingsController = require(script.Parent:WaitForChild("SettingsController") :: ModuleScript)
local StateController = require(script.Parent:WaitForChild("StateController") :: ModuleScript)

export type AudioMuteMode = "On" | "MusicOff" | "Muted"
export type TrackKey = "Lobby" | "Parkour" | "Boss"

export type CueKind =
	"PortalDrop"
	| "TurboStutter"
	| "KapustochkaCrunch"
	| "PvpScratch"
	| "BossPhaseDrop"
	| "BossDefeatDrop"

type TrackSpec = {
	Key: TrackKey,
	Bpm: number,
	BaseVolume: number,
	BasePlaybackSpeed: number,
	ConfigKey: string,
}

type CueSpec = {
	CooldownSeconds: number,
	Caption: string,
	ConfigKey: string,
}

local DEFAULT_MUSIC_VOLUME = 0.38
local DEFAULT_SFX_VOLUME = 0.85
local CROSSFADE_SECONDS = 0.55
local CUE_POOL_SIZE = 6

local TRACK_SPECS: { [TrackKey]: TrackSpec } = {
	Lobby = {
		Key = "Lobby",
		Bpm = 112,
		BaseVolume = DEFAULT_MUSIC_VOLUME,
		BasePlaybackSpeed = 1.0,
		ConfigKey = "MusicLobby",
	},
	Parkour = {
		Key = "Parkour",
		Bpm = 134,
		BaseVolume = DEFAULT_MUSIC_VOLUME + 0.04,
		BasePlaybackSpeed = 1.0,
		ConfigKey = "MusicParkour",
	},
	Boss = {
		Key = "Boss",
		Bpm = 142,
		BaseVolume = DEFAULT_MUSIC_VOLUME + 0.06,
		BasePlaybackSpeed = 1.0,
		ConfigKey = "MusicBoss",
	},
}

-- Mandatory 1.5s-2.5s cooldown per vocal/stutter cue (PATRYK_STUDY.md §4)
local CUE_SPECS: { [CueKind]: CueSpec } = {
	PortalDrop = {
		CooldownSeconds = 2.0,
		Caption = "Patrik...",
		ConfigKey = "CuePortalDrop",
	},
	TurboStutter = {
		CooldownSeconds = 2.0,
		Caption = "Pa-pa-pa-Patrik!",
		ConfigKey = "CueTurboStutter",
	},
	KapustochkaCrunch = {
		CooldownSeconds = 1.8,
		Caption = "Ka-ka-kapustochka!",
		ConfigKey = "CueKapustochka",
	},
	PvpScratch = {
		CooldownSeconds = 1.6,
		Caption = "*record scratch*",
		ConfigKey = "CuePvpScratch",
	},
	BossPhaseDrop = {
		CooldownSeconds = 2.4,
		Caption = "BASS SHIFT",
		ConfigKey = "CueBossPhase",
	},
	BossDefeatDrop = {
		CooldownSeconds = 2.5,
		Caption = "PATRIK APPROVES (...)",
		ConfigKey = "CueBossDefeat",
	},
}

local localPlayer = Players.LocalPlayer
local rng = Random.new()

local rootSoundGroup: SoundGroup? = nil
local musicGroup: SoundGroup? = nil
local sfxGroup: SoundGroup? = nil
-- Sounds made elsewhere (character, hare, eggs, dance pad) follow the volume settings through these
local looseMusicGroup: SoundGroup? = nil
local looseSfxGroup: SoundGroup? = nil
local musicEq: EqualizerSoundEffect? = nil
local musicReverb: ReverbSoundEffect? = nil
local musicDistortion: DistortionSoundEffect? = nil

local trackSounds: { [TrackKey]: Sound } = {}
local activeTweens: { [TrackKey]: Tween } = {}
local cuePool: { Sound } = {}
local nextCueIndex = 1

local activeTrack: TrackKey = "Lobby"
local currentRunTrack: TrackKey = "Parkour"
local wasInRunZone = false
local muteMode: AudioMuteMode = "On"
local currentBossPhase = 1
local currentBeatPhase = 0
local currentBassPulse = 0
local currentBpm = TRACK_SPECS.Lobby.Bpm
local beatClockOrigin = os.clock()

local lastCueAt: { [CueKind]: number } = {}
local lastPlayedCue: CueKind? = nil

local prevState: Types.PlayerGameState = "Lobby"
local prevBossActive = false
local prevBossPhase = 1
local prevKapustochkaCount = 0

local dipActiveUntil = 0
local dipPlaybackSpeed = 1.0
local dipVolumeScale = 1.0
local dropBoostUntil = 0

local connections: { RBXScriptConnection } = {}
local unsubscribeState: (() -> ())? = nil
local unsubscribeMuteBtn: (() -> ())? = nil
local initialized = false

local function getConfiguredAudio(configKey: string): UIConfig.SfxDef?
	return UIConfig.Sfx[configKey]
end

local function isMusicMuted(): boolean
	return muteMode ~= "On" or SettingsController.Get("MusicVolume") <= 0
end

local function isSfxMuted(): boolean
	return muteMode == "Muted" or SettingsController.Get("SfxVolume") <= 0
end

local function applyGroupVolumes()
	-- Dance pads play their own track, and the rarest egg reveals go silent before the bang
	local isDucked = localPlayer:GetAttribute("IsDanceTraining") == true
		or localPlayer:GetAttribute("CinematicSilence") == true
	local musicVolume = if isMusicMuted() then 0 else SettingsController.Get("MusicVolume")
	local sfxVolume = if isSfxMuted() then 0 else SettingsController.Get("SfxVolume")
	if musicGroup then
		musicGroup.Volume = if isDucked then 0 else musicVolume
	end
	if looseMusicGroup then
		looseMusicGroup.Volume = musicVolume
	end
	if sfxGroup then
		sfxGroup.Volume = DEFAULT_SFX_VOLUME * sfxVolume
	end
	if looseSfxGroup then
		looseSfxGroup.Volume = sfxVolume
	end

	localPlayer:SetAttribute("AudioMuteMode", muteMode)
	localPlayer:SetAttribute("MusicMuted", isMusicMuted())
	localPlayer:SetAttribute("SfxMuted", isSfxMuted())

	if typeof((HudController :: any).SetAudioMuteMode) == "function" then
		HudController.SetAudioMuteMode(muteMode)
	end
end

local function adoptSound(instance: Instance)
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		instance.SoundGroup = if instance:GetAttribute("IsMusic") == true
			then looseMusicGroup
			else looseSfxGroup
	end
end

local function cancelTrackTween(key: TrackKey)
	local existing = activeTweens[key]
	if existing then
		existing:Cancel()
		activeTweens[key] = nil
	end
end

local function selectTrackForState(state: Types.PlayerGameState): TrackKey
	if Workspace:FindFirstChild("World") ~= nil then
		if localPlayer:GetAttribute("InRunZone") == true then
			return currentRunTrack
		end
		return "Lobby"
	end
	if state == "BossFight" or state == "BossRush" then
		return "Boss"
	elseif state == "Parkour" then
		return "Parkour"
	end
	return "Lobby"
end

local function crossfadeToTrack(targetKey: TrackKey)
	activeTrack = targetKey
	local spec = TRACK_SPECS[targetKey]
	currentBpm = spec.Bpm
	beatClockOrigin = os.clock()

	localPlayer:SetAttribute("PhonkTrack", targetKey)
	localPlayer:SetAttribute("PhonkBpm", spec.Bpm)

	local fadeInfo =
		TweenInfo.new(CROSSFADE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	for key, sound in trackSounds do
		cancelTrackTween(key)
		local trackSpec = TRACK_SPECS[key]
		local isTarget = key == targetKey
		local targetVol = if isTarget then trackSpec.BaseVolume else 0

		if isTarget and sound.SoundId ~= "" and not sound.IsPlaying then
			sound.Volume = 0
			sound:Play()
		end

		local tween = TweenService:Create(sound, fadeInfo, { Volume = targetVol })
		activeTweens[key] = tween
		tween.Completed:Once(function()
			if activeTweens[key] == tween then
				activeTweens[key] = nil
			end
			if key ~= activeTrack and sound.IsPlaying and sound.Volume <= 0.01 then
				sound:Pause()
			end
		end)
		tween:Play()
	end
end

local function playCueSound(configKey: string)
	if isSfxMuted() or #cuePool == 0 then
		return
	end

	local def = getConfiguredAudio(configKey)
	if not def or def.SoundId == "" then
		return
	end

	local sound = cuePool[nextCueIndex]
	nextCueIndex = (nextCueIndex % #cuePool) + 1

	sound:Stop()
	sound.SoundId = def.SoundId
	sound.Volume = def.Volume
	sound.PlaybackSpeed = def.PlaybackSpeed * rng:NextNumber(0.97, 1.03)
	sound:Play()
end

local function applyShortDspEffect(
	lowGain: number,
	midGain: number,
	highGain: number,
	reverbWet: number,
	distortionLevel: number,
	durationSeconds: number
)
	if musicEq then
		musicEq.LowGain = lowGain
		musicEq.MidGain = midGain
		musicEq.HighGain = highGain
	end
	if musicReverb then
		musicReverb.WetLevel = reverbWet
		musicReverb.Enabled = reverbWet > -60
	end
	if musicDistortion then
		musicDistortion.Level = distortionLevel
		musicDistortion.Enabled = distortionLevel > 0.01
	end

	task.delay(durationSeconds, function()
		if os.clock() < dipActiveUntil - 0.02 then
			return
		end
		if musicEq then
			local bossBoost = if activeTrack == "Boss" and currentBossPhase >= 2 then 3.5 else 1.5
			musicEq.LowGain = bossBoost
			musicEq.MidGain = 0
			musicEq.HighGain = 0
		end
		if musicReverb then
			musicReverb.WetLevel = -80
			musicReverb.Enabled = false
		end
		if musicDistortion then
			musicDistortion.Level = if activeTrack == "Boss" then 0.14 else 0.06
			musicDistortion.Enabled = activeTrack == "Boss"
		end
	end)
end

local function triggerCue(kind: CueKind): boolean
	local spec = CUE_SPECS[kind]
	if not spec then
		return false
	end

	local now = os.clock()
	local prevAt = lastCueAt[kind] or 0
	if now - prevAt < spec.CooldownSeconds then
		return false
	end

	lastCueAt[kind] = now
	lastPlayedCue = kind
	localPlayer:SetAttribute("LastPhonkCue", kind)
	localPlayer:SetAttribute("LastPhonkCueCaption", spec.Caption)

	playCueSound(spec.ConfigKey)

	if kind == "PortalDrop" then
		-- 0.4s slowed hook ("Patrik...") -> instant bass drop snap back
		dipPlaybackSpeed = 0.74
		dipVolumeScale = 0.82
		dipActiveUntil = now + 0.4
		dropBoostUntil = now + 1.25
		applyShortDspEffect(2, -4, -10, -14, 0.05, 0.42)
	elseif kind == "TurboStutter" then
		-- Quick rhythmic stutter ("Pa-pa-pa-Patrik!") + pitch-up bass swell
		dropBoostUntil = now + 1.5
		applyShortDspEffect(5.5, 1.0, 2.5, -80, 0.16, 0.9)
	elseif kind == "KapustochkaCrunch" then
		-- Crisp crunch + vocal chop ("Ka-ka-kapustochka!") + punchy kick
		dropBoostUntil = now + 0.85
		applyShortDspEffect(4.5, 0.5, 2.0, -80, 0.12, 0.5)
	elseif kind == "PvpScratch" then
		-- Record-scratch / goofy low-pass dip (0.22s) -> instant snap back
		dipPlaybackSpeed = 0.62
		dipVolumeScale = 0.68
		dipActiveUntil = now + 0.22
		applyShortDspEffect(-6, -18, -36, -24, 0.02, 0.24)
	elseif kind == "BossPhaseDrop" then
		-- 0.35s slowed/reverb beat-cut -> heavy phonk drop
		dipPlaybackSpeed = 0.66
		dipVolumeScale = 0.72
		dipActiveUntil = now + 0.35
		dropBoostUntil = now + 1.8
		applyShortDspEffect(4, -6, -16, -10, 0.24, 0.38)
	elseif kind == "BossDefeatDrop" then
		-- Massive sub-drop + brief deadpan silence for Patrik's 3-word line
		dipPlaybackSpeed = 0.88
		dipVolumeScale = 0.22
		dipActiveUntil = now + 1.15
		applyShortDspEffect(7, -12, -24, -12, 0.05, 1.18)
	end

	return true
end

local function cycleMuteMode(): AudioMuteMode
	if muteMode == "On" then
		muteMode = "MusicOff"
		StateController.PushLocalToast("Info", "Music muted (SFX still active)")
	elseif muteMode == "MusicOff" then
		muteMode = "Muted"
		StateController.PushLocalToast("Info", "All audio muted")
	else
		muteMode = "On"
		StateController.PushLocalToast("Info", "Phonk audio enabled")
	end

	applyGroupVolumes()
	return muteMode
end

local function buildSoundHierarchy()
	if rootSoundGroup then
		return
	end

	local existing = SoundService:FindFirstChild("_PatrikPhonkAudio")
	if existing then
		existing:Destroy()
	end

	local root = Instance.new("SoundGroup")
	root.Name = "_PatrikPhonkAudio"
	root.Volume = 1
	root.Parent = SoundService
	rootSoundGroup = root

	local mGroup = Instance.new("SoundGroup")
	mGroup.Name = "MusicGroup"
	mGroup.Volume = 1
	mGroup.Parent = root
	musicGroup = mGroup

	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = "PhonkEQ"
	eq.LowGain = 1.5
	eq.MidGain = 0
	eq.HighGain = 0
	eq.Parent = mGroup
	musicEq = eq

	local rev = Instance.new("ReverbSoundEffect")
	rev.Name = "PhonkDropReverb"
	rev.DecayTime = 1.4
	rev.WetLevel = -80
	rev.Enabled = false
	rev.Parent = mGroup
	musicReverb = rev

	local dist = Instance.new("DistortionSoundEffect")
	dist.Name = "PhonkBassCrunch"
	dist.Level = 0.06
	dist.Enabled = false
	dist.Parent = mGroup
	musicDistortion = dist

	local sGroup = Instance.new("SoundGroup")
	sGroup.Name = "SfxGroup"
	sGroup.Volume = DEFAULT_SFX_VOLUME
	sGroup.Parent = root
	sfxGroup = sGroup

	local looseMusic = Instance.new("SoundGroup")
	looseMusic.Name = "LooseMusicGroup"
	looseMusic.Volume = 1
	looseMusic.Parent = root
	looseMusicGroup = looseMusic

	local looseSfx = Instance.new("SoundGroup")
	looseSfx.Name = "LooseSfxGroup"
	looseSfx.Volume = 1
	looseSfx.Parent = root
	looseSfxGroup = looseSfx

	table.clear(trackSounds)
	for key, spec in TRACK_SPECS do
		local def = getConfiguredAudio(spec.ConfigKey)
		local sound = Instance.new("Sound")
		sound.Name = "Track_" .. key
		sound.Looped = true
		sound.Volume = 0
		sound.PlaybackSpeed = spec.BasePlaybackSpeed
		sound.SoundId = if def then def.SoundId else ""
		sound.SoundGroup = mGroup
		sound.Parent = mGroup
		trackSounds[key] = sound
	end

	table.clear(cuePool)
	for i = 1, CUE_POOL_SIZE do
		local cueSound = Instance.new("Sound")
		cueSound.Name = "PhonkCue_" .. tostring(i)
		cueSound.Volume = 0.7
		cueSound.SoundGroup = sGroup
		cueSound.Parent = sGroup
		table.insert(cuePool, cueSound)
	end
end

local function onStateSnapshot(snapshot: StateController.StateSnapshot)
	local nextState = snapshot.GameState.State
	local targetTrack = selectTrackForState(nextState)

	if nextState ~= prevState then
		if prevState == "Lobby" and nextState == "Parkour" then
			triggerCue("PortalDrop")
		end
		prevState = nextState
	end

	if targetTrack ~= activeTrack then
		crossfadeToTrack(targetTrack)
	end
end

local function onBossStateSync(raw: unknown)
	if typeof(raw) ~= "table" then
		return
	end

	local data = raw :: { [string]: unknown }
	local active = data.Active == true
	local phase = if typeof(data.Phase) == "number" then math.max(1, math.floor(data.Phase)) else 1
	local hp = if typeof(data.Hp) == "number" then data.Hp else 0

	currentBossPhase = if active then phase else 1

	if active and phase > prevBossPhase then
		triggerCue("BossPhaseDrop")
	elseif not active and prevBossActive and hp <= 0 then
		triggerCue("BossDefeatDrop")
	end

	prevBossActive = active
	prevBossPhase = phase
end

local function onDisruption(_raw: unknown)
	triggerCue("PvpScratch")
end

local function onPatrikMemeEvent(raw: unknown)
	if typeof(raw) ~= "table" then
		triggerCue("KapustochkaCrunch")
		return
	end
	local data = raw :: { [string]: unknown }
	local kind = if typeof(data.Kind) == "string" then data.Kind else ""
	if kind == "BossDefeat" or kind == "WorldUnlock" then
		triggerCue("BossDefeatDrop")
	elseif kind == "Turbo" or kind == "Speed" then
		triggerCue("TurboStutter")
	else
		triggerCue("KapustochkaCrunch")
	end
end

local function onRenderStepped(_dt: number)
	local now = os.clock()
	local spec = TRACK_SPECS[activeTrack]

	-- Dynamic BPM / PlaybackSpeed scaling from FlowMomentum and Boss Phase
	local flowRaw = localPlayer:GetAttribute("FlowMomentum")
	local flow = if typeof(flowRaw) == "number" then math.clamp(flowRaw, 0, 1) else 0
	local isTurbo = localPlayer:GetAttribute("TurboActive") == true

	local targetSpeed = spec.BasePlaybackSpeed
	if activeTrack == "Parkour" then
		targetSpeed += flow * 0.08 + (if isTurbo then 0.05 else 0)
	elseif activeTrack == "Boss" then
		if currentBossPhase >= 3 then
			targetSpeed = 1.14
		elseif currentBossPhase == 2 then
			targetSpeed = 1.07
		end
	end

	local targetVolScale = 1.0
	if now < dipActiveUntil then
		targetSpeed *= dipPlaybackSpeed
		targetVolScale = dipVolumeScale
	elseif now < dropBoostUntil then
		targetVolScale = 1.12
	end

	local effectiveBpm = spec.Bpm * targetSpeed
	currentBpm = effectiveBpm

	-- Smooth beat clock & sharp kick-drum bass pulse envelope (0..1)
	local beatsPerSecond = effectiveBpm / 60
	local elapsedBeats = (now - beatClockOrigin) * beatsPerSecond
	local phase = elapsedBeats - math.floor(elapsedBeats)
	currentBeatPhase = phase

	-- Sharp punch at beat downbeat (phase ~0) decaying smoothly over the beat
	local rawPulse = math.pow(math.max(0, 1 - phase * 2.8), 2)
	local energyScale = if activeTrack == "Lobby"
		then 0.35
		elseif isTurbo or now < dropBoostUntil then 1.0
		else 0.55 + flow * 0.45
	currentBassPulse = rawPulse * energyScale

	local activeSound = trackSounds[activeTrack]
	if activeSound then
		activeSound.PlaybackSpeed = targetSpeed
		if activeTweens[activeTrack] == nil then
			activeSound.Volume = math.clamp(spec.BaseVolume * targetVolScale, 0, 1)
		end
	end
end

local PhonkAudioController = {
	Order = 69,
}

function PhonkAudioController.SetTrackSoundId(trackKey: TrackKey, soundId: string)
	local sound = trackSounds[trackKey]
	if not sound then
		return
	end
	sound.SoundId = soundId
	if trackKey == activeTrack and soundId ~= "" and not sound.IsPlaying then
		sound.Volume = TRACK_SPECS[trackKey].BaseVolume
		sound:Play()
	end
end

function PhonkAudioController.TriggerCue(kind: CueKind): boolean
	return triggerCue(kind)
end

function PhonkAudioController.GetMuteMode(): AudioMuteMode
	return muteMode
end

function PhonkAudioController.SetMuteMode(mode: AudioMuteMode)
	if mode ~= "On" and mode ~= "MusicOff" and mode ~= "Muted" then
		return
	end
	muteMode = mode
	applyGroupVolumes()
end

function PhonkAudioController.CycleMuteMode(): AudioMuteMode
	return cycleMuteMode()
end

function PhonkAudioController.IsMusicMuted(): boolean
	return isMusicMuted()
end

function PhonkAudioController.IsSfxMuted(): boolean
	return isSfxMuted()
end

function PhonkAudioController.GetActiveTrack(): TrackKey
	return activeTrack
end

function PhonkAudioController.GetCurrentBpm(): number
	return currentBpm
end

function PhonkAudioController.GetBeatPhase(): number
	return currentBeatPhase
end

function PhonkAudioController.GetBassPulse(): number
	return currentBassPulse
end

function PhonkAudioController.GetLastCue(): CueKind?
	return lastPlayedCue
end

function PhonkAudioController.Init()
	if initialized then
		return
	end
	initialized = true
	buildSoundHierarchy()
end

function PhonkAudioController.Start()
	for _, id in { "MusicVolume", "SfxVolume" } :: { any } do
		SettingsController.Observe(id, function()
			-- Moving a slider must be heard, also after the M key has muted the game
			muteMode = "On"
			applyGroupVolumes()
		end)
	end
	local soundHomes: { Instance } =
		{ SoundService, Workspace, localPlayer:WaitForChild("PlayerGui") }
	for _, home in soundHomes do
		table.insert(connections, home.DescendantAdded:Connect(adoptSound))
		for _, descendant in home:GetDescendants() do
			adoptSound(descendant)
		end
	end

	unsubscribeMuteBtn = HudController.BindAudioMuteToggle(function()
		cycleMuteMode()
	end)

	unsubscribeState = StateController.Subscribe(onStateSnapshot)
	local initialSnap = StateController.GetSnapshot()
	prevState = initialSnap.GameState.State
	crossfadeToTrack(selectTrackForState(prevState))

	local rawKap = localPlayer:GetAttribute("KapustochkaCount")
	prevKapustochkaCount = if typeof(rawKap) == "number" then rawKap else 0

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("TurboActive"):Connect(function()
			if localPlayer:GetAttribute("TurboActive") == true then
				triggerCue("TurboStutter")
			end
		end)
	)

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("KapustochkaCount"):Connect(function()
			local nextCount = localPlayer:GetAttribute("KapustochkaCount")
			if typeof(nextCount) == "number" and nextCount > prevKapustochkaCount then
				triggerCue("KapustochkaCrunch")
			end
			if typeof(nextCount) == "number" then
				prevKapustochkaCount = nextCount
			end
		end)
	)

	local function syncPupuTrack()
		local inRun = localPlayer:GetAttribute("InRunZone") == true
		if inRun and not wasInRunZone then
			-- 50/50 randomized track selection every time the player enters the Jump/Run area!
			currentRunTrack = if rng:NextNumber() < 0.5 then "Parkour" else "Boss"
		end
		wasInRunZone = inRun

		local targetTrack = selectTrackForState(prevState)
		if targetTrack ~= activeTrack then
			crossfadeToTrack(targetTrack)
		end
	end

	wasInRunZone = localPlayer:GetAttribute("InRunZone") == true
	if wasInRunZone then
		currentRunTrack = if rng:NextNumber() < 0.5 then "Parkour" else "Boss"
	end

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("InRunZone"):Connect(syncPupuTrack)
	)
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("IsDanceTraining"):Connect(applyGroupVolumes)
	)
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("CinematicSilence"):Connect(applyGroupVolumes)
	)

	-- PC shortcut: M cycles audio mute mode cleanly
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.M then
				cycleMuteMode()
			end
		end)
	)

	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))

	task.spawn(function()
		local disruptRemote = Registry.WaitForEvent(Registry.RemoteNames.ApplyDisruption, 10)
		if disruptRemote then
			table.insert(connections, disruptRemote.OnClientEvent:Connect(onDisruption))
		end

		local bossSyncRemote = Registry.WaitForEvent(Registry.RemoteNames.BossStateSync, 10)
		if bossSyncRemote then
			table.insert(connections, bossSyncRemote.OnClientEvent:Connect(onBossStateSync))
		end

		local memeRemote = Registry.WaitForEvent("PatrikMemeEvent", 8)
		if memeRemote then
			table.insert(connections, memeRemote.OnClientEvent:Connect(onPatrikMemeEvent))
		end
	end)
end

function PhonkAudioController.Cleanup()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if unsubscribeState then
		unsubscribeState()
		unsubscribeState = nil
	end
	if unsubscribeMuteBtn then
		unsubscribeMuteBtn()
		unsubscribeMuteBtn = nil
	end

	for key in activeTweens do
		cancelTrackTween(key)
	end
	if rootSoundGroup then
		rootSoundGroup:Destroy()
		rootSoundGroup = nil
	end
	musicGroup = nil
	sfxGroup = nil
	musicEq = nil
	musicReverb = nil
	musicDistortion = nil
	table.clear(trackSounds)
	table.clear(cuePool)
end

return table.freeze(PhonkAudioController)
