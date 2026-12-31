-- Measures every sound of HatchSounds on the CLIENT during a playtest, because nobody can listen here:
--   eval_client_runtime: return require(game.ReplicatedStorage.HatchTests.sound_meter:Clone())
-- Then read the runtime logs with the filter "[Sound]".
-- One line per sound: length, when it can first be heard, when it hits (first moment above 60 % of the top), when it
-- is loudest, loudness (peak and average RMS at the volume of the bank), and "FAILED" when the asset does not load.
-- The whole bank takes about 90 s. A few names only: set the attribute SoundMeterOnly of ReplicatedStorage to
-- "Riser2,BigHit" first.
local HatchSounds = require(game.ReplicatedStorage.Shared.Config.HatchSounds)
local RunService = game:GetService("RunService")
local BATCH, LISTEN = 35, 12 -- listens to the whole sound, but never longer than this
-- true: at volume 1 and from the start of the file, to set up new sounds
local RAW = game.ReplicatedStorage:GetAttribute("SoundMeterRaw") == true

local only = game.ReplicatedStorage:GetAttribute("SoundMeterOnly")
local wanted = if type(only) == "string" and only ~= "" then string.split(only, ",") else nil

local names = {}
for name in HatchSounds do
	if not wanted or table.find(wanted, name) then
		table.insert(names, name)
	end
end
table.sort(names)

local home = Instance.new("Folder")
home.Name = "SoundMeter"
home.Parent = game:GetService("SoundService")

local function measure(name)
	local sound = HatchSounds[name]
	local player = Instance.new("AudioPlayer")
	player.Asset = sound.Id
	player.Volume = if RAW then 1 else sound.Volume
	player.PlaybackSpeed = sound.Speed
	local meter = Instance.new("AudioAnalyzer")
	meter.SpectrumEnabled = false
	meter.Parent = player
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance, wire.Parent = player, meter, player
	player.Parent = home
	local deadline = os.clock() + 10
	while not player.IsReady and os.clock() < deadline do
		task.wait()
	end
	if not player.IsReady then
		print(`[Sound] {name} FAILED {sound.Id}`)
		player:Destroy()
		return
	end
	local start = if RAW then 0 else sound.Start or 0
	player.TimePosition = start
	local listen = math.min(LISTEN, (sound.Length or (player.TimeLength - start)) / sound.Speed)
	player:Play()
	local began, top, topAt, sum, count, wave = os.clock(), 0, 0, 0, 0, {}
	while os.clock() - began < listen do
		RunService.Heartbeat:Wait()
		local rms = meter.RmsLevel
		table.insert(wave, { os.clock() - began, rms })
		if rms > top then
			top, topAt = rms, os.clock() - began
		end
	end
	-- First moment it can be heard, and the moment it hits
	local first, hit
	for _, point in wave do
		if not first and point[2] >= top * 0.08 then
			first = point[1]
		end
		if not hit and point[2] >= top * 0.6 then
			hit = point[1]
		end
		if point[2] >= top * 0.08 then
			sum += point[2]
			count += 1
		end
	end
	print(
		string.format(
			"[Sound] %s file=%.2f heard=%.2f hit=%.2f loudest=%.2f peak=%.4f average=%.4f speed=%.2f loop=%s",
			name,
			player.TimeLength,
			first or -1,
			hit or -1,
			topAt,
			top,
			if count > 0 then sum / count else 0,
			sound.Speed,
			tostring(sound.Looped == true)
		)
	)
	player:Destroy()
end

task.spawn(function()
	for i = 1, #names, BATCH do
		local left = 0
		for j = i, math.min(i + BATCH - 1, #names) do
			left += 1
			task.spawn(function()
				local ok, problem = pcall(measure, names[j])
				if not ok then
					print(`[Sound] {names[j]} ERROR {problem}`)
				end
				left -= 1
			end)
		end
		while left > 0 do
			task.wait()
		end
	end
	home:Destroy()
	print(`[Sound] done, {#names} sounds`)
end)
return "started"
