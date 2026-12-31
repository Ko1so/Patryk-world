--!strict
-- Plays one hatch at 60 steps per second and returns the wanted moments
local roblox = require("@lune/roblox")
local Session = require("./session")

local STEP = 1 / 60
-- A usual view of a player in the lobby
local GAME_CAMERA =
	roblox.CFrame.lookAt(roblox.Vector3.new(3, 7, -15), roblox.Vector3.new(0, 3.4, 0))
local GAME_FOV = 70

local function getBeat(play, time)
	local ctx = play.Ctx
	local timing = ctx.T
	if time < timing.Pop then
		for _, beat in play.Beats do
			if time >= beat.At - 0.001 and time - beat.At < 0.2 and beat.Text ~= "shatter" then
				return beat.Text
			end
		end
	end
	if ctx.Tl.Time < timing.Pop then
		if ctx.Crack <= 0.001 then
			return "whole egg"
		end
		return string.format("crack %.2f", ctx.Crack)
	elseif time < timing.Pop + 0.12 then
		return "POP"
	elseif time < timing.Card then
		return "reveal"
	elseif time < timing.Settle then
		return "card"
	end
	return "at rest"
end

return function(job)
	local session = Session.new(job)
	local play = session:Play({
		Tier = job.tier,
		Pets = job.petNames,
		IsHuge = job.huge,
		Reduced = job.reduced,
		Quality = job.quality,
		Seed = job.seed,
		Odds = job.odds,
		Screen = job.screen,
	})
	local timing = play.Ctx.T
	local times = {}
	local list = job.times
	if job.frames then
		list = {}
		local last = timing.Settle + 0.7
		for i = 1, job.frames do
			list[i] = last * (i - 1) / math.max(job.frames - 1, 1)
		end
		-- The pop is the most important picture: move the nearest frame just behind it
		local best = 1
		for i, time in list do
			if
				math.abs(time - (timing.Pop + 0.07)) < math.abs(list[best] - (timing.Pop + 0.07))
			then
				best = i
			end
		end
		list[best] = timing.Pop + 0.07
	end
	-- The way in is asked for with negative times, the way out with 1000 s and more
	local enter, leave = {}, {}
	for _, time in list do
		table.insert(if time < 0 then enter elseif time >= 1000 then leave else times, time)
	end
	table.sort(enter)
	table.sort(times)
	table.sort(leave)
	local frames = {}
	local hasVeil = session.Show.Config.Veil ~= nil and not job.reduced
	local veil = if hasVeil then session:NewVeil(play) else nil
	local aspect = job.screen.Aspect
	-- A picture of one moment of the way in or out
	local function shootVeil(time, isGame)
		local recorder = play.Recorder
		recorder.IsCapturing = true
		recorder.IsGame = isGame
		local camera, fov = GAME_CAMERA, session.Camera.Fit(GAME_FOV, aspect)
		if isGame then
			table.clear(recorder.Items)
		else
			camera, fov = recorder.CamCF, session.Camera.Fit(recorder.Fov, aspect)
		end
		local phase, alpha = session:GetVeilPhase(time)
		if veil and phase then
			veil:Draw(phase, alpha, { CF = camera, Fov = fov, Aspect = aspect })
		end
		local frame = if isGame then recorder:CaptureGame(camera, fov) else recorder:Capture()
		frame.Fov = fov
		frame.Time = time
		frame.Beat = if phase then string.lower(phase) else "game"
		if phase == "Breaking" then
			-- The director takes the card away when the picture begins to break
			frame.Card = false
		end
		recorder.IsGame = false
		return frame
	end
	for _, time in enter do
		table.insert(frames, shootVeil(time, true))
	end
	local time, next = 0, 1
	local hasSkipped = false
	local last = times[#times] or 0
	local slowest, started = 0, os.clock()
	while next <= #times or (#leave > 0 and time < timing.Settle + 0.5) do
		local seeking = false
		if job.skipAt and not hasSkipped and time >= job.skipAt and time < timing.Settle then
			time, seeking, hasSkipped = timing.Settle, true, true
		end
		-- Moments between two steps get a step of their own
		local wanted = times[next] or math.huge
		local isWanted = wanted <= time + 1e-6 or time >= timing.Settle + 0.5 - STEP
		play.Recorder.IsCapturing = isWanted
		local begin = os.clock()
		session:Step(play, time, seeking)
		slowest = math.max(slowest, os.clock() - begin)
		if wanted <= time + 1e-6 then
			local phase, alpha = session:GetVeilPhase(time)
			if veil and phase then
				local recorder = play.Recorder
				veil:Draw(phase, alpha, {
					CF = recorder.CamCF,
					Fov = session.Camera.Fit(recorder.Fov, aspect),
					Aspect = aspect,
				})
			end
			local frame = play.Recorder:Capture()
			-- The lens gets wider on narrow screens, as HatchStage.luau does it
			frame.Fov = session.Camera.Fit(frame.Fov, job.screen.Aspect)
			frame.Beat = if seeking then "skipped to here" else getBeat(play, time)
			table.insert(frames, frame)
			while next <= #times and times[next] <= time + 1e-6 do
				next += 1
			end
		end
		if next > #times and #leave == 0 then
			break
		end
		local after = times[next] or math.huge
		time = if after > time + 1e-6 then math.min(time + STEP, after) else time + STEP
	end
	-- The last step of the show left its picture in the recorder
	local still = table.clone(play.Recorder.Items)
	for _, moment in leave do
		play.Recorder.Items = table.clone(still)
		local _, _, isGame = session:GetVeilPhase(moment)
		table.insert(frames, shootVeil(moment, isGame))
	end
	local missing, sounds = {}, {}
	for name in session.Missing do
		table.insert(missing, name)
	end
	for _, event in play.Recorder.Events do
		if event.Kind == "sound" and session.Sounds and not session.Sounds[event.Text] then
			sounds[event.Text] = true
		end
	end
	local notes = {}
	for text in session.Notes do
		table.insert(notes, text)
	end
	local wrong = {}
	for text in session.WrongParts do
		table.insert(wrong, text)
	end
	local config = session.Show.Config
	local ambient = config.Ambient
	local config3 = if ambient then { ambient.R, ambient.G, ambient.B } else nil
	return {
		Frames = frames,
		Events = play.Recorder.Events,
		Beats = play.Beats,
		Timing = timing,
		Arrival = if session.Show.Reveal then "its own Reveal" else play.Ctx.Arrival,
		HasStage = play.Stage ~= nil,
		Notes = notes,
		Missing = missing,
		WrongParts = wrong,
		MissingSounds = sounds,
		HasSounds = session.Sounds ~= nil,
		ClockTime = config.ClockTime,
		SunPower = config.SunPower,
		Ambient = config3,
		Title = config.Title,
		TierColor = { play.Ctx.TierColor.R, play.Ctx.TierColor.G, play.Ctx.TierColor.B },
		TierLabel = session.Config.TierLabels[job.tier],
		PetLabel = play.Ctx.PetInfo[1].Name,
		Seconds = os.clock() - started,
		Slowest = slowest,
		Last = last,
	}
end
