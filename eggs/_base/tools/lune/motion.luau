--!strict
-- One pet on a plain floor: pictures of Reveal and Idle, and 60 seconds of numbers for motion.py
local roblox = require("@lune/roblox")
local Recorder = require("./recorder")
local Session = require("./session")
local Env = require("./env")
local CFrame, Vector3, Color3 = roblox.CFrame, roblox.Vector3, roblox.Color3

local RATE = 30
-- When the best pet blinks first (composeMotion in HatchReveal.luau)
local FIRST_BLINK = 1.5

return function(job)
	local session = Session.new(job)
	local def = session.Pack["pet:" .. job.pet]
	if not def then
		error({ Clear = `the pack has no pet "{job.pet}"; run build.py` }, 0)
	end
	local motion = session.Motions[job.pet]
	if not motion then
		error({ Clear = `pets.luau has no entry ["{job.pet}"]` }, 0)
	end
	if type(motion.Idle) ~= "function" then
		error({ Clear = `pets.luau: {job.pet} has no Idle function` }, 0)
	end
	local reveal = session.Reveal.GetRevealSeconds(motion)
	if motion.Reveal and (type(reveal) ~= "number" or reveal < 0.2 or reveal > 6) then
		error({
			Clear = `pets.luau: RevealSeconds of {job.pet} is {reveal}, that is no useful length`,
		}, 0)
	end
	local pet = session.Puppet.New(def)
	pet.Handle = { Def = def }
	local scale = session.Reveal.GetPetScale(pet, false, true)
	pet.Scale = Vector3.one * scale
	local home, homeScale = pet.CF, pet.Scale
	local scratch = {}
	local wrote, unknown = {}, {}

	-- Same order as composeMotion in HatchReveal.luau
	local function pose(kind, t)
		table.clear(pet.Pose)
		table.clear(pet.PartScale)
		table.clear(pet.PartTint)
		pet.Add, pet.AddScale = CFrame.identity, Vector3.one
		Env.Try(string.format("%s of %s at %.2f s", kind, job.pet, t), motion[kind], pet, t)
		session.Reveal.Blink(pet, (if kind == "Reveal" then t else t + reveal) - FIRST_BLINK)
		if pet.CF ~= home then
			wrote.CF, pet.CF = true, home
		end
		if pet.Scale ~= homeScale then
			wrote.Scale, pet.Scale = true, homeScale
		end
		if not pet.Visible or pet.Alpha ~= 0 then
			wrote["Visible/Alpha"], pet.Visible, pet.Alpha = true, true, 0
		end
		for _, list in { pet.Pose, pet.PartScale, pet.PartTint } do
			for name in list do
				if not def.Parts[name] then
					unknown[name] = true
				end
			end
		end
		session.Puppet.Solve(pet, scratch)
	end

	-- Pose as plain numbers, to compare two moments
	local names = {}
	for name in def.Parts do
		table.insert(names, name)
	end
	table.sort(names)
	local function numbers()
		local out = { pet.Add:GetComponents() }
		table.insert(out, pet.AddScale.Y)
		for _, name in names do
			local turn = pet.Pose[name] or CFrame.identity
			for _, value in { turn:GetComponents() } do
				table.insert(out, value)
			end
			-- Blinking comes from the system and has its own rhythm
			table.insert(out, if name == "eyes" then 1 else (pet.PartScale[name] or Vector3.one).Y)
		end
		return out
	end
	local function difference(a, b)
		local most = 0
		for i, value in a do
			most = math.max(most, math.abs(value - b[i]))
		end
		return most
	end
	-- Colours of the lamps; they may switch at once, so they do not count as a jump
	local function colours()
		local out = {}
		for _, name in names do
			local tint = pet.PartTint[name]
			table.insert(out, if tint then tint.R else -1)
			table.insert(out, if tint then tint.G else -1)
			table.insert(out, if tint then tint.B else -1)
		end
		return out
	end

	-- Length of one idle loop: the shortest time after which everything looks the same again
	local track, lamps = {}, {}
	for i = 0, 22 * RATE do
		pose("Idle", i / RATE)
		track[i], lamps[i] = numbers(), colours()
	end
	local loop, best = nil, 0.012
	for shift = RATE // 2, 12 * RATE do
		local worst = 0
		for i = 0, 10 * RATE, 7 do
			worst = math.max(worst, difference(track[i], track[i + shift]))
			-- One frame beside a switching lamp is no other loop
			if
				difference(lamps[i], lamps[i + shift]) > 0.05
				and difference(lamps[i], lamps[i + shift + 1]) > 0.05
			then
				worst = 1
			end
			if worst > best then
				break
			end
		end
		if worst <= best then
			loop, best = shift / RATE, worst
		elseif loop then
			break
		end
	end

	-- Numbers for motion.py
	local moved = {}
	local samples, times, kinds = {}, {}, {}
	local bad = {}
	local last, jumps = nil, {}
	local function sample(kind, t, step)
		pose(kind, t)
		local row = {}
		for i in def.Meshes do
			local size = pet.OutSize[i]
			for _, value in { pet.OutCF[i]:GetComponents() } do
				table.insert(row, value)
			end
			table.insert(row, size.X)
			table.insert(row, size.Y)
			table.insert(row, size.Z)
		end
		for _, value in row do
			if value ~= value or math.abs(value) > 1e5 then
				table.insert(bad, string.format("%s %.2f s", kind, t))
				for i in row do
					row[i] = 0
				end
				break
			end
		end
		for i, value in row do
			row[i] = math.floor(value * 1e4 + 0.5) / 1e4
		end
		table.insert(samples, row)
		table.insert(times, t)
		table.insert(kinds, kind)
		for _, name in names do
			local turn = pet.Pose[name]
			if turn then
				local away = turn.Position.Magnitude
				if away > (moved[name] and moved[name].Away or 0) then
					moved[name] = { Away = away, At = t, Kind = kind }
				end
			end
		end
		local now = numbers()
		if last and difference(last, now) > 12 * step then
			table.insert(jumps, string.format("%s %.2f s", kind, t))
		end
		last = now
	end
	if motion.Reveal then
		for i = 0, math.ceil(reveal * 60) - 1 do
			sample("Reveal", i / 60, 1 / 60)
		end
	end
	for i = 0, 60 * RATE do
		sample("Idle", i / RATE, if i == 0 then 1 / 60 else 1 / RATE)
	end

	-- Pictures
	local recorder = Recorder.new({ Quality = 3, Reduced = false })
	recorder.IsCapturing = true
	local frames = {}
	local function shoot(kind, t, beat)
		recorder:Begin(t, 0)
		pose(kind, t)
		recorder.Backend.Apply(pet)
		table.insert(recorder.Items, {
			Name = "Cylinder",
			Kind = "Plastic",
			CF = CFrame.new(0, -0.25, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Size = Vector3.new(0.5, 9, 9),
			Color = Color3.fromRGB(150, 158, 176),
			Alpha = 0,
		})
		recorder.Backend.Camera(
			CFrame.lookAt(Vector3.new(-4.2, 3.6, -11), Vector3.new(0, 2.1, 0)),
			27
		)
		local frame = recorder:Capture()
		frame.Beat = beat
		table.insert(frames, frame)
	end
	if motion.Reveal then
		for i = 1, 8 do
			local t = (i - 0.5) / 8 * reveal
			shoot("Reveal", t, "Reveal")
		end
	end
	for i = 1, 12 do
		shoot("Idle", (i - 1) / 12 * (loop or 4), "Idle")
	end

	local function keys(set)
		local out = {}
		for name in set do
			table.insert(out, name)
		end
		table.sort(out)
		return out
	end
	return {
		Frames = frames,
		Loop = loop,
		Moved = moved,
		Samples = samples,
		Times = times,
		Kinds = kinds,
		Bad = bad,
		Jumps = jumps,
		Wrote = keys(wrote),
		Unknown = keys(unknown),
		Scale = scale,
		HasReveal = motion.Reveal ~= nil,
		RevealSeconds = reveal,
		HasStage = motion.Stage ~= nil,
	}
end
