--!strict
-- M18: plays the sounds of a hatch show through one bus, so a skip can fade everything out at once.
-- Names and ids live in Shared/Config/HatchSounds. Players who muted sound effects hear nothing.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchSounds = require(Shared:WaitForChild("Config"):WaitForChild("HatchSounds"))

local SettingsController =
	require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type SoundOptions = HatchTypes.SoundOptions

local MAX_PER_SOUND = 3
local DEFAULT_FADE = 0.12

type Voice = { Player: AudioPlayer, Token: number, Fade: Tween? }

local localPlayer = Players.LocalPlayer
local folder: Folder? = nil
local bus: AudioFader? = nil
local voices: { [string]: { Voice } } = {}

local HatchAudio = {}

local function connect(from: Instance, to: Instance, parent: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = from
	wire.TargetInstance = to
	wire.Parent = parent
end

local function getBus(): (AudioFader, Folder)
	if bus and folder then
		return bus, folder
	end
	local home = Instance.new("Folder")
	home.Name = "HatchAudio"
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = home
	local fader = Instance.new("AudioFader")
	fader.Name = "HatchBus"
	fader.Parent = home
	connect(fader, output, home)
	home.Parent = SoundService
	folder, bus = home, fader
	return fader, home
end

local function newVoice(name: string): Voice
	local fader, home = getBus()
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = HatchSounds[name].Id
	connect(player, fader, player)
	player.Parent = home
	return { Player = player, Token = 0, Fade = nil }
end

-- Turns a voice down and stops it, unless it plays something new by then
local function fadeOut(voice: Voice, seconds: number)
	local token = voice.Token
	local tween = TweenService:Create(voice.Player, TweenInfo.new(seconds), { Volume = 0 })
	voice.Fade = tween
	tween.Completed:Once(function()
		if voice.Token == token then
			voice.Player:Stop()
		end
	end)
	tween:Play()
end

local function takeVoice(name: string): Voice
	local list = voices[name]
	if not list then
		list = {}
		voices[name] = list
	end
	for _, voice in list do
		if not voice.Player.IsPlaying then
			return voice
		end
	end
	if #list < MAX_PER_SOUND then
		local voice = newVoice(name)
		table.insert(list, voice)
		return voice
	end
	-- All busy: the oldest one starts again
	local voice = table.remove(list, 1) :: Voice
	table.insert(list, voice)
	return voice
end

-- Loads the sounds of a show ahead of time, so the first crack is not silent. Yields.
function HatchAudio.PreloadAsync(names: { string })
	local wanted: { Instance } = {}
	for _, name in names do
		if HatchSounds[name] and not voices[name] then
			local voice = newVoice(name)
			voices[name] = { voice }
			table.insert(wanted, voice.Player)
		end
	end
	if #wanted > 0 then
		ContentProvider:PreloadAsync(wanted)
	end
end

function HatchAudio.Play(name: string, options: SoundOptions, seconds: number?)
	local sound = HatchSounds[name]
	if not sound or localPlayer:GetAttribute("SfxMuted") == true then
		return
	end
	local voice = takeVoice(name)
	local player = voice.Player
	voice.Token += 1
	local token = voice.Token
	-- A fade that still runs would turn the new sound down as well
	if voice.Fade then
		voice.Fade:Cancel()
		voice.Fade = nil
	end
	local volume = sound.Volume * (options.Volume or 1)
	local speed = sound.Speed * (options.Speed or 1)
	player.Volume = volume
	player.PlaybackSpeed = speed
	player.Looping = sound.Looped == true and seconds ~= nil
	player.TimePosition = sound.Start or 0
	player:Play()

	local length = seconds or (if sound.Length then sound.Length / speed else nil)
	if not length then
		return
	end
	local fade = options.FadeOut or DEFAULT_FADE
	task.delay(math.max(length - fade, 0), function()
		if voice.Token == token then
			fadeOut(voice, fade)
		end
	end)
end

function HatchAudio.Begin()
	getBus().Volume = SettingsController.Get("SfxVolume")
end

-- Fades out everything that is still playing (skip, end of the show)
function HatchAudio.StopAll(fade: number)
	for _, list in voices do
		for _, voice in list do
			if voice.Player.IsPlaying then
				voice.Token += 1
				fadeOut(voice, fade)
			end
		end
	end
end

return table.freeze(HatchAudio)
