--!strict
-- Plays shows without pictures and measures them.
-- job.runs: list of { tier, petNames, huge, reduced, quality, seed, twice, skips, screens = { wide, tall }, onlyStage }
-- onlyStage: leave the run out when the best pet has no Stage
local roblox = require("@lune/roblox")
local Session = require("./session")
local Vector3 = roblox.Vector3

local STEP = 1 / 60
local NEAR = 1.2
local MAX_AWAY = 0.3
-- A pet may also come from outside the picture (ctx.Arrival)
local MAX_AWAY_ARRIVING = 0.75
-- Seconds after Settle in which nothing of a Stage may still change, and how often that is looked at
local REST, LOOK_EVERY = 3, 0.1
local GROUND_SPAN = 10
local BLOCK_TRIANGLES = { Block = 12, Wedge = 8, Cylinder = 96, Ball = 400 }

local GRID = {}
for x = -1, 1 do
	for y = -1, 1 do
		for z = -1, 1 do
			table.insert(GRID, Vector3.new(x, y, z) * 0.5)
		end
	end
end

local function at(time)
	return string.format("%.2f s", time)
end

return function(job)
	local session = Session.new(job)
	local fit = session.Camera.Fit
	local limits = session.Config.TierSeconds

	-- ---------------------------------------------------------------- geometry

	-- Largest |screen coordinate| of a point, 1 = edge of the picture, math.huge = behind the camera
	local function onScreen(camera, tan, aspect, point)
		local p = camera:PointToObjectSpace(point)
		local depth = -p.Z
		if depth < 0.05 then
			return math.huge
		end
		return math.max(math.abs(p.Y) / (depth * tan), math.abs(p.X) / (depth * tan * aspect))
	end

	local function distanceToBox(point, cf, size)
		local p = cf:PointToObjectSpace(point)
		local out = Vector3.new(
			math.max(math.abs(p.X) - size.X / 2, 0),
			math.max(math.abs(p.Y) - size.Y / 2, 0),
			math.max(math.abs(p.Z) - size.Z / 2, 0)
		)
		return out.Magnitude
	end

	local function boxOf(puppet)
		local scale = puppet.Scale * puppet.AddScale
		return puppet.CF * puppet.Add * roblox.CFrame.new(puppet.Def.Center * scale),
			puppet.Def.Size * scale
	end

	local function isShown(puppet)
		return puppet ~= nil
			and puppet.Visible
			and puppet.Alpha < 0.95
			and puppet.Scale.Magnitude > 0.05
	end

	-- Is any of it in the picture? A close-up that fills the screen counts too.
	local function isInView(camera, fov, aspect, puppet)
		local tan = math.tan(math.rad(fit(fov, aspect)) / 2)
		local cf, size = boxOf(puppet)
		for _, spot in GRID do
			if onScreen(camera, tan, aspect, cf * (spot * size * 0.9)) < 1 then
				return true
			end
		end
		for depth = 0.5, 12, 0.5 do
			if distanceToBox(camera * Vector3.new(0, 0, -depth), cf, size * 0.8) == 0 then
				return true
			end
		end
		return false
	end

	local function nameOf(ctx, index)
		local puppet = ctx._puppets[index]
		local name = puppet.Def.Name
		for _, pack in { job.showPack or job.rarity, job.rarity } do
			name = string.gsub(name, "^" .. string.lower(pack) .. "_", "")
		end
		local nth, total = 0, 0
		for i, other in ctx._puppets do
			if other.Def.Name == puppet.Def.Name then
				total += 1
				if i <= index then
					nth += 1
				end
			end
		end
		return if total > 1 then `{name} no. {nth}` else name
	end

	-- ---------------------------------------------------------------- state of the stage, to compare two plays

	local function snapshot(play)
		local ctx = play.Ctx
		local state = { Puppets = {}, Lights = {}, Rays = {}, Streams = {} }
		for i, puppet in ctx._puppets do
			if isShown(puppet) then
				state.Puppets[i] = {
					CF = table.clone(puppet.OutCF),
					Size = table.clone(puppet.OutSize),
					Alpha = table.clone(puppet.OutAlpha),
					Color = table.clone(puppet.OutColor),
				}
			end
		end
		for i, light in ctx._lights do
			state.Lights[i] = light.Power
		end
		for i, rays in ctx._rays do
			state.Rays[i] = rays.Power
		end
		for i, stream in ctx._streams do
			state.Streams[i] = if stream.On then stream.Rate else 0
		end
		state.Camera, state.Fov = play.Recorder.CamCF, play.Recorder.Fov
		state.Look = table.clone(ctx.Look)
		return state
	end

	local function compare(ctx, a, b)
		local found = {}
		local function add(text)
			if #found < 5 then
				table.insert(found, text)
			end
		end
		for i in ctx._puppets do
			local x, y = a.Puppets[i], b.Puppets[i]
			if (x == nil) ~= (y == nil) then
				add(
					`{nameOf(ctx, i)} is {if y then "visible" else "gone"} instead of {if x
						then "visible"
						else "gone"}`
				)
				continue
			elseif not x then
				continue
			end
			for k, alpha in x.Alpha do
				if math.abs(alpha - y.Alpha[k]) > 0.04 then
					add(`{nameOf(ctx, i)} has another transparency`)
					break
				elseif alpha >= 0.99 then
					continue
				end
				local move = (x.CF[k].Position - y.CF[k].Position).Magnitude
				local turn = 1
					- math.min(
						x.CF[k].LookVector:Dot(y.CF[k].LookVector),
						x.CF[k].UpVector:Dot(y.CF[k].UpVector)
					)
				local size = (x.Size[k] - y.Size[k]).Magnitude
				local c, d = x.Color[k], y.Color[k]
				if move > 0.06 then
					add(string.format("%s stands %.2f studs away", nameOf(ctx, i), move))
					break
				elseif turn > 0.003 then
					add(`{nameOf(ctx, i)} is turned another way`)
					break
				elseif size > 0.05 * math.max(x.Size[k].Magnitude, 0.2) then
					add(`{nameOf(ctx, i)} has another size`)
					break
				elseif math.abs(c.R - d.R) + math.abs(c.G - d.G) + math.abs(c.B - d.B) > 0.06 then
					add(`{nameOf(ctx, i)} has another colour`)
					break
				end
			end
		end
		for label, key in { Lights = "light", Rays = "rays", Streams = "stream" } do
			for i, power in a[label] do
				if math.abs(power - b[label][i]) > 0.05 * math.max(power, 1) then
					add(
						string.format(
							"%s no. %d has %.2f instead of %.2f",
							key,
							i,
							b[label][i],
							power
						)
					)
				end
			end
		end
		if
			(a.Camera.Position - b.Camera.Position).Magnitude > 0.08
			or a.Camera.LookVector:Dot(b.Camera.LookVector) < 0.9995
		then
			add("the camera is somewhere else")
		elseif math.abs(a.Fov - b.Fov) > 0.5 then
			add("the camera has another field of view")
		end
		for _, key in { "Bloom", "Brightness", "Contrast", "Saturation" } do
			if math.abs(a.Look[key] - b.Look[key]) > 0.03 then
				add(`Look.{key} is different`)
			end
		end
		return found
	end

	-- ---------------------------------------------------------------- one play

	local function start(run, screen, hasNoStage)
		return session:Play({
			Tier = run.tier,
			Pets = run.petNames,
			IsHuge = run.huge,
			Reduced = run.reduced,
			Quality = run.quality,
			Seed = run.seed,
			Screen = screen,
			NoStage = hasNoStage,
		})
	end

	local function play(run, screen, skipAt, watch)
		local show = start(run, screen, false)
		local timing = show.Ctx.T
		local time, isDone = 0, false
		local finish = timing.Settle + 0.5
		while true do
			local seeking = false
			if skipAt and not isDone and time >= skipAt then
				time, seeking, isDone = timing.Settle, true, true
			end
			session:Step(show, time, seeking)
			if watch then
				watch(show, time)
			end
			if time >= finish then
				break
			end
			time = math.min(time + STEP, finish)
		end
		return show, snapshot(show)
	end

	-- Everything the Stage of a pet adds must be gone or at rest by Settle. Plays the show with and without the Stage
	-- side by side and looks at what still changes. -> { text }
	local function findUnrest(run, screen)
		local with, without = start(run, screen, false), start(run, screen, true)
		local ctx, plain = with.Ctx, without.Ctx
		local stage, settle = with.Stage, ctx.T.Settle
		local isPet = {}
		for _, pet in ctx.Pets do
			isPet[pet] = true
		end
		local function runTo(goal)
			for _, show in { with, without } do
				while show.Time < goal - 1e-6 do
					session:Step(show, math.min(show.Time + STEP, goal), false)
				end
			end
		end
		-- key -> what it is and { number }, compared from look to look
		local function look()
			local out = {}
			local function add(key, name, ...)
				out[key] = { Name = name, Values = { ... } }
			end
			for i, puppet in ctx._puppets do
				if isPet[puppet] then
					continue
				end
				local isNew = i > stage.From.Puppets and i <= stage.To.Puppets
				local other = if i <= stage.From.Puppets then plain._puppets[i] else nil
				if not isNew and not other then
					continue
				end
				local values = {}
				for k, cf in puppet.OutCF do
					local shown = if isShown(puppet) then 1 - puppet.OutAlpha[k] else 0
					local pos, size, color = cf.Position, puppet.OutSize[k], puppet.OutColor[k]
					local turn = cf.LookVector + cf.UpVector * 0.7
					local list = { shown }
					if shown > 0.03 then
						for _, v in { pos.X, pos.Y, pos.Z, size.X, size.Y, size.Z } do
							table.insert(list, v)
						end
						for _, v in { turn.X, turn.Y, turn.Z, color.R, color.G, color.B } do
							table.insert(list, v)
						end
					else
						list = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
					end
					if other then
						-- Only what the Stage does to things of the show counts
						local place, was = other.OutCF[k].Position, other.OutColor[k]
						local alpha = if isShown(other) then 1 - other.OutAlpha[k] else 0
						list = {
							shown - alpha,
							pos.X - place.X,
							pos.Y - place.Y,
							pos.Z - place.Z,
							color.R - was.R,
							color.G - was.G,
							color.B - was.B,
						}
					end
					table.move(list, 1, #list, #values + 1, values)
				end
				out["puppet" .. i] = { Name = nameOf(ctx, i), Values = values }
			end
			for i = stage.From.Lights + 1, stage.To.Lights do
				local light = ctx._lights[i]
				local pos = if light.Power > 0.01 then light.CF.Position else Vector3.zero
				add("light" .. i, "a light", light.Power, pos.X, pos.Y, pos.Z)
			end
			for i = stage.From.Rays + 1, stage.To.Rays do
				add("rays" .. i, "a fan of light shafts", ctx._rays[i].Power)
			end
			local a, b = ctx.Look, plain.Look
			add(
				"look",
				"the picture mood (Look)",
				a.Bloom - b.Bloom,
				a.Brightness - b.Brightness,
				a.Contrast - b.Contrast,
				a.Saturation - b.Saturation,
				a.Tint.R - b.Tint.R,
				a.Tint.G - b.Tint.G,
				a.Tint.B - b.Tint.B
			)
			local away = with.Recorder.CamCF.Position - without.Recorder.CamCF.Position
			add("camera", "the camera", away.X, away.Y, away.Z)
			return out
		end

		local lastChange, order = {}, {}
		local function change(key, name, time)
			if not lastChange[key] then
				table.insert(order, key)
			end
			lastChange[key] = { Name = name, Time = time }
		end
		runTo(settle)
		-- The last state in which something was noticed, so slow changes add up
		local rest = look()
		for n = 1, math.floor(REST / LOOK_EVERY + 0.5) do
			local time = settle + n * LOOK_EVERY
			runTo(time)
			for key, state in look() do
				for k, value in state.Values do
					if math.abs(value - rest[key].Values[k]) > 0.02 then
						change(key, state.Name, time)
						rest[key] = state
						break
					end
				end
			end
			for i = stage.From.Streams + 1, stage.To.Streams do
				local stream = ctx._streams[i]
				if stream.On and stream.Rate > 0 then
					change("stream" .. i, "a stream of particles", time)
				end
			end
		end
		local out = {}
		for _, key in order do
			local found = lastChange[key]
			local isEndless = found.Time > settle + REST - 2 * LOOK_EVERY
			table.insert(
				out,
				if isEndless
					then `the Stage of {stage.Pet}: {found.Name} never comes to rest after Settle`
					else `the Stage of {stage.Pet}: {found.Name} still changes until {at(
						found.Time
					)}, Settle is {at(settle)}`
			)
			if #out >= 6 then
				break
			end
		end
		for label, list in { sound = with.Sounds, burst = with.Bursts } do
			for _, item in list do
				if item.By == "stage" and item.At > settle + 0.01 then
					table.insert(
						out,
						`the Stage of {stage.Pet}: a {label} comes at {at(item.At)}, Settle is {at(
							settle
						)}`
					)
				end
			end
		end
		return out
	end

	local function examine(run)
		local problems, warnings, facts = {}, {}, {}
		local seen = {}
		local function problem(key, text)
			if not seen[key] then
				seen[key] = true
				table.insert(problems, text)
			end
		end
		local function warning(key, text)
			if not seen[key] then
				seen[key] = true
				table.insert(warnings, text)
			end
		end
		local config = session.Show.Config
		local timing = config.Timing[run.tier]
		local range = limits[run.tier]
		if timing.Settle < range.Min or timing.Settle > range.Max then
			problem("settle", `Settle {timing.Settle} s is outside {range.Min} to {range.Max} s`)
		end
		if not (timing.Pop < timing.Card and timing.Card <= timing.Settle) then
			problem(
				"order",
				`needs Pop < Card <= Settle, has {timing.Pop}, {timing.Card}, {timing.Settle}`
			)
		end

		local wide, tall = run.screens[1], run.screens[2]
		local away = {}
		local peaks = {
			Triangles = 0,
			Draws = 0,
			Meshes = 0,
			Moving = 0,
			Chunks = 0,
			Particles = 0,
			Lights = 0,
		}
		local before = {}

		-- The stars of the show stay in the picture
		local function follow(show, time, aspect, says, where)
			local ctx = show.Ctx
			local isEgg = time < timing.Pop
			if not isEgg and time <= timing.Pop + 0.1 then
				return
			end
			local puppet = if isEgg then ctx.Egg else ctx.Pet
			local key = (if isEgg then "egg" else "pet") .. where
			local isThere = isShown(puppet) or (isEgg and isShown(ctx._shards))
			local camera, fov = show.Recorder.CamCF, show.Recorder.Fov
			if isThere and isInView(camera, fov, aspect, puppet) then
				away[key] = 0
				return
			end
			away[key] = (away[key] or 0) + STEP
			local allowed = if isEgg or ctx.Arrival == "Jump" then MAX_AWAY else MAX_AWAY_ARRIVING
			if away[key] > allowed then
				says(
					"away" .. key,
					`{where}the {if isEgg then "egg" else "pet"} is out of the picture around {at(
						time - allowed
					)} (set Config.AllowOffscreen if it is meant)`
				)
			end
		end

		-- The climbing odds only go up and end at the number of the card (eggs/WORLD_SHOWS.md, section 3)
		local odds = { Last = 0, Text = nil }
		local function watchOdds(show, time)
			local counter = show.Recorder.CounterNow
			if not counter then
				return
			end
			local value = tonumber((string.gsub(string.gsub(counter.Text, "^1 in ", ""), ",", "")))
			if value and value < odds.Last - 1e-6 then
				problem("oddsDown", `the odds go down at {at(time)}`)
			end
			odds.Last, odds.Text = value or odds.Last, counter.Text
		end

		local function watch(show, time)
			local ctx = show.Ctx
			local camera, fov = show.Recorder.CamCF, show.Recorder.Fov
			local eye = camera.Position
			if eye ~= eye or fov ~= fov then
				problem("nan", `the camera is not a number at {at(time)}`)
				return
			end
			if fov < 10 or fov > 90 then
				warning("fov", string.format("field of view %.0f at %s", fov, at(time)))
			end
			-- A world show may have several skies, or the real one of the game (Sun.Real)
			local isDome, domes = {}, {}
			if ctx.Dome then
				isDome[ctx.Dome] = true
			end
			for _, item in ctx.World._domes do
				isDome[item.Puppet] = true
			end
			local isRim = {}
			for _, puppet in ctx.World._rims do
				isRim[puppet] = true
			end
			for puppet in isDome do
				if isShown(puppet) then
					table.insert(domes, puppet)
				end
			end
			-- While two skies change places the new one may still be a bubble in the distance
			if #domes == 1 and ctx.Sun.Real < 0.01 then
				local dome = domes[1]
				local size = dome.Def.Size * dome.Scale * dome.AddScale
				local radius = math.min(size.X, size.Y, size.Z) / 2
				if (eye - dome.CF.Position).Magnitude > radius * 0.96 then
					problem("dome", `the camera is outside the sky dome at {at(time)}`)
				end
			elseif #domes == 0 and ctx.Sun.Real < 0.5 then
				problem(
					"nodome",
					`no sky dome at {at(time)}: the player sees the empty sky of the map ("dome" in pack.json)`
				)
			end

			-- Count what is on the stage and find things the camera is inside of
			local meshes, moving, chunks = 0, 0, 0
			local triangles, draws, isDrawn = 0, 0, {}
			local hero = ctx.Pet
			local isPlate = {}
			for _, plate in ctx.World.Plates do
				isPlate[plate] = true
			end
			for i, puppet in ctx._puppets do
				if not isShown(puppet) then
					continue
				end
				if show.IsChunk[puppet] then
					chunks += 1
				end
				local last = before[i]
				if not last then
					last = {}
					before[i] = last
				end
				local isBlock = puppet.Def.Meshes[1].Kind == "block"
				local isStar = puppet == ctx.Egg or puppet == ctx._shards or puppet == hero
				for k, alpha in puppet.OutAlpha do
					if alpha >= 0.99 then
						continue
					end
					meshes += 1
					-- Equal meshes are drawn together
					local kind = if isBlock
						then (puppet.Handle.Spec.Shape or "Block") .. (puppet.Handle.Spec.Material or "")
						else puppet.Def.Meshes[k].Name
					triangles += job.tris[kind] or BLOCK_TRIANGLES[puppet.Handle.Spec and puppet.Handle.Spec.Shape or "Block"]
					if not isDrawn[kind] then
						isDrawn[kind] = true
						draws += 1
					end
					local cf, size = puppet.OutCF[k], puppet.OutSize[k]
					if cf ~= cf or cf.Position ~= cf.Position or size ~= size then
						problem(
							"nan" .. i,
							`{nameOf(ctx, i)} has a place or size that is not a number at {at(time)}`
						)
					end
					if last[k] ~= cf then
						last[k] = cf
						moving += 1
					end
					if isDome[puppet] or isRim[puppet] or alpha > 0.5 or show.IsChunk[puppet] then
						continue
					end
					local isGround = isPlate[puppet]
						or isBlock
							and size.X * size.Y * size.Z > 0
							and (if puppet.Handle.Spec.Shape == "Cylinder"
								then size.Y >= GROUND_SPAN
								else size.X >= GROUND_SPAN and size.Z >= GROUND_SPAN)
					local distance = distanceToBox(eye, cf, size)
					if (isStar and time < timing.Pop) or puppet == hero then
						if distance < NEAR then
							problem(
								"near" .. i,
								string.format(
									"the camera is %.1f studs from the %s at %s (at least %.1f)",
									distance,
									if puppet == hero then "pet" else "egg",
									at(time),
									NEAR
								)
							)
						end
					elseif isGround then
						if distance < NEAR then
							problem(
								"ground",
								string.format(
									"the camera is %.1f studs from the ground (%s) at %s (at least %.1f)",
									distance,
									nameOf(ctx, i),
									at(time),
									NEAR
								)
							)
						end
					elseif distance == 0 then
						if isBlock then
							problem(
								"inside" .. i,
								`the camera is inside {nameOf(ctx, i)} at {at(time)}`
							)
						else
							warning(
								"inside" .. i,
								`the camera is inside the box around {nameOf(ctx, i)} at {at(time)}`
							)
						end
					end
				end
			end
			-- What a Stage builds is there from the first frame unless it hides it
			local stage = show.Stage
			if stage and time < timing.Pop - 0.02 then
				local function early(name)
					warning(
						"early" .. name,
						`the Stage of {stage.Pet}: {name} is there before the pop; hide it (Visible = false, Power = 0, On = false) until \`from\``
					)
				end
				for i = stage.From.Puppets + 1, stage.To.Puppets do
					if isShown(ctx._puppets[i]) then
						early(nameOf(ctx, i))
					end
				end
				for i = stage.From.Lights + 1, stage.To.Lights do
					if ctx._lights[i].Power > 0.01 then
						early("a light")
					end
				end
				for i = stage.From.Rays + 1, stage.To.Rays do
					if ctx._rays[i].Power > 0.01 then
						early("a fan of light shafts")
					end
				end
				for i = stage.From.Streams + 1, stage.To.Streams do
					if ctx._streams[i].On then
						early("a stream of particles")
					end
				end
			end
			local lights = 0
			for _, light in ctx._lights do
				if light.Power > 0.01 then
					lights += 1
				end
			end
			peaks.Triangles = math.max(peaks.Triangles, triangles)
			peaks.Draws = math.max(peaks.Draws, draws)
			peaks.Meshes = math.max(peaks.Meshes, meshes)
			peaks.Moving = math.max(peaks.Moving, moving)
			peaks.Chunks = math.max(peaks.Chunks, chunks)
			peaks.Particles = math.max(peaks.Particles, #show.Recorder.Particles)
			peaks.Lights = math.max(peaks.Lights, lights)

			watchOdds(show, time)
			if not config.AllowOffscreen then
				follow(show, time, wide.Aspect, problem, "")
			end
		end

		if run.onlyStage then
			local motion = session:FindMotion(run.petNames[1])
			if not (motion and motion.Stage) then
				return nil
			end
		end
		local show, rest = play(run, wide, nil, watch)
		local ctx, recorder = show.Ctx, show.Recorder

		-- At rest: the pet at home, whole, facing the player, in the picture on every screen
		local pet = ctx.Pet
		if not isShown(pet) then
			problem("rest", "the pet is not visible at the end")
		else
			local offset = (pet.CF * pet.Add).Position - ctx.Home.Position
			if offset.Magnitude > 0.35 then
				problem(
					"home",
					string.format(
						"at the end the pet is %.2f studs away from ctx.Home",
						offset.Magnitude
					)
				)
			end
			if pet.CF.LookVector:Dot(ctx.Home.LookVector) < 0.86 then
				problem("turned", "at the end the pet does not look the way ctx.Home does")
			end
			local wanted = session.Reveal.GetPetScale(pet, run.huge == true, true)
			if math.abs(pet.Scale.Y / wanted - 1) > 0.12 then
				problem(
					"scale",
					string.format(
						"at the end the pet has scale %.2f, HatchReveal.GetPetScale says %.2f",
						pet.Scale.Y,
						wanted
					)
				)
			end
		end

		-- The last picture on both screens: the pet whole, seen from the front, above the card
		local upright = play(run, tall, nil, function(other, time)
			if not config.AllowOffscreen then
				follow(other, time, tall.Aspect, warning, "on an upright phone ")
			end
		end)
		for _, view in { { show, wide, "16:9" }, { upright, tall, "9:19" } } do
			local shown, place, label = view[1], view[2], view[3]
			local camera = shown.Recorder.CamCF
			local tan = math.tan(math.rad(fit(shown.Recorder.Fov, place.Aspect)) / 2)
			for index, guest in shown.Ctx.Pets do
				if not isShown(guest) then
					continue
				end
				local most, lowest = 0, 0
				for k, cf in guest.OutCF do
					if guest.OutAlpha[k] >= 0.99 then
						continue
					end
					for _, spot in GRID do
						local point = cf * (spot * guest.OutSize[k] * 0.86)
						most = math.max(most, onScreen(camera, tan, place.Aspect, point))
						local p = camera:PointToObjectSpace(point)
						if p.Z < -0.05 then
							lowest = math.max(lowest, 0.5 - p.Y / (-p.Z * tan) / 2)
						end
					end
				end
				local who = if index == 1 then "the pet" else "one of the other pets"
				if most > 1 then
					problem(
						"frame" .. label .. who,
						if most > 50
							then `at the end {who} is behind or beside the camera ({label})`
							else string.format(
								"at the end %s does not fit into the picture on %s (reaches %.0f %% of the way to the edge)",
								who,
								label,
								most * 100
							)
					)
				elseif lowest > place.CardTop + 0.01 then
					warning(
						"card" .. label .. who,
						string.format(
							"at the end the name card covers %.0f %% of the screen height of %s on %s",
							(lowest - place.CardTop) * 100,
							who,
							label
						)
					)
				end
			end
			local star = shown.Ctx.Pet
			local eyes = (camera.Position - (star.CF * star.Add).Position).Unit
			if isShown(star) and eyes:Dot(star.CF.LookVector) < 0.5 then
				warning("face", "at the end the camera does not see the face of the pet")
			end
		end
		if #recorder.Events > 0 and not recorder.CardAt then
			problem("card0", "the name card never came")
		end

		local info = ctx.PetInfo[1]
		local wanted = if info.Chance then session.Config.FormatOdds(1 / info.Chance) else nil
		local hasOdds = ctx.TierIndex > 1 and wanted ~= nil
		if odds.Text ~= (if hasOdds then wanted else nil) then
			problem("odds", `the odds stop at "{odds.Text}", the card says "{wanted}"`)
		end
		local actor = ctx.Actor
		if isShown(actor) and isShown(pet) then
			local eye = recorder.CamCF.Position
			local toPet = (pet.CF.Position - eye).Magnitude
			local place = (actor.CF * actor.Add).Position
			if
				(place - eye).Magnitude < toPet
				and math.abs((ctx.Home:PointToObjectSpace(place)).X) < 3
			then
				problem("actor", "at the end the character stands in front of the pet")
			end
		end

		-- Flashes: asked for and what became of them
		local flashes = 0
		for _, event in recorder.Events do
			if event.Kind == "flash" then
				flashes += 1
			end
		end
		if not run.reduced and #show.Requested > flashes then
			problem(
				"flashes",
				string.format(
					"asks for %d flashes, %d allowed (at most %d per show, %.0f s apart; the one of the pop counts): some are dropped",
					#show.Requested,
					flashes,
					session.Config.MaxFlashesPerShow,
					session.Config.MinSecondsBetweenFlashes
				)
			)
		end
		for _, flash in show.Requested do
			if flash.By ~= "system" and flash.Strength > session.Config.MaxFlashStrength + 1e-6 then
				warning(
					"strong",
					string.format(
						"flash at %s asks for strength %.2f, gets %.2f",
						at(flash.At),
						flash.Strength,
						session.Config.MaxFlashStrength
					)
				)
			end
		end

		-- The rarity light: every show gives the signal once, and before the pop
		local hints = 0
		for _, beat in show.Beats do
			if beat.Text ~= "tier hint" then
				continue
			end
			if beat.By == "stage" then
				warning(
					"hintBy",
					`the Stage of {show.Stage.Pet} calls ctx:TierHint; only the show may do that`
				)
				continue
			end
			hints += 1
			if beat.At >= timing.Pop then
				warning(
					"hintAt",
					`ctx:TierHint comes at {at(beat.At)}, not before the pop at {at(timing.Pop)}`
				)
			end
		end
		if hints == 0 then
			warning("hint", "the show never calls ctx:TierHint(at): nobody sees how rare it gets")
		elseif hints > 1 then
			warning("hint", `ctx:TierHint is called {hints} times; it must be exactly once`)
		end

		-- Sounds that are not on the list of the show are loaded too late the first time
		if session.BaseSounds then
			local listed = {}
			for _, name in config.Sounds or {} do
				listed[name] = true
			end
			for _, sound in show.Sounds do
				if
					sound.By == "system"
					or listed[sound.Name]
					or session.BaseSounds[sound.Name]
					or not (session.Sounds and session.Sounds[sound.Name])
				then
					continue
				end
				if sound.By == "show" then
					warning(
						"sound" .. sound.Name,
						`the show plays "{sound.Name}", but Config.Sounds does not list it: it comes late the first time`
					)
				elseif not job.isHost and session.Motions[show.Stage.Pet] then
					warning(
						"sound" .. sound.Name,
						`the Stage of {show.Stage.Pet} plays "{sound.Name}": put it into Config.Sounds of show.luau, or it comes late the first time`
					)
				end
			end
		end
		if show.Stage then
			for _, text in findUnrest(run, wide) do
				warning(text, text)
			end
		end
		if peaks.Lights > 3 then
			warning(
				"lights",
				`{peaks.Lights} lights at once; 2 besides the egg's own look right on phones`
			)
		end
		-- Every further pet brings about 12 meshes of its own
		local more = 12 * (#run.petNames - 1)
		local budget = if run.quality <= 1
			then { Meshes = 80 + more, Particles = 150 }
			else { Meshes = 120 + more, Particles = 260 }
		-- House rules in eggs/BRIEFS.md
		budget.Triangles = 40000 + 4600 * (#run.petNames - 1)
		budget.Draws = 60 + more
		for key, limit in budget do
			if peaks[key] > limit then
				warning(
					"peak" .. key,
					`{peaks[key]} {if key == "Draws" then "different meshes" else string.lower(key)} at once, more than {limit}`
				)
			end
		end

		-- The same again, and skipping
		if run.twice then
			local other, again = play(run, wide, nil, nil)
			for _, text in compare(ctx, rest, again) do
				problem(
					"again" .. text,
					`a second play ends differently: {text} (use ctx.Rng only inside Compose, keep no state between shows)`
				)
			end
			if #other.Recorder.Events ~= #recorder.Events then
				problem("events", "a second play has other sounds or bursts")
			end
		end
		for _, share in run.skips do
			local when = if share == "late"
				then timing.Pop - 0.03
				elseif share == "early" then 0.1
				else timing.Settle * share
			local skipped, state = play(run, wide, when, nil)
			for _, text in compare(skipped.Ctx, rest, state) do
				problem(
					"skip" .. text,
					`after a skip at {at(when)}: {text} (use ctx:State or ctx:Track for lasting changes)`
				)
			end
		end

		facts = {
			Triangles = peaks.Triangles,
			Draws = peaks.Draws,
			Meshes = peaks.Meshes,
			Moving = peaks.Moving,
			Chunks = peaks.Chunks,
			Particles = peaks.Particles,
			Bursts = recorder.BurstCount,
			PeakBurst = recorder.PeakBurst,
			Flashes = flashes,
			Asked = #show.Requested,
			Arrival = if session.Show.Reveal then "own" else ctx.Arrival,
			HasStage = show.Stage ~= nil,
		}
		for _, sound in show.Sounds do
			session.Played[sound.Name] = true
		end
		for _, event in recorder.Events do
			if event.Kind == "sound" and session.Sounds and not session.Sounds[event.Text] then
				session.MissingSounds[event.Text] = true
			end
		end
		return { Problems = problems, Warnings = warnings, Facts = facts }
	end

	session.Played = {}
	for _, name in session.Show.Config.Sounds or {} do
		if session.Sounds and not session.Sounds[name] then
			session.MissingSounds[name] = true
		end
	end
	local results = {}
	for i, run in job.runs do
		local ok, result = xpcall(examine, function(problem)
			return if type(problem) == "table" and problem.Clear
				then problem.Clear
				else tostring(problem) .. debug.traceback("", 2)
		end, run)
		results[i] = if not ok
			then { Problems = { result }, Warnings = {} }
			else result or { IsLeftOut = true }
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
		Results = results,
		Missing = keys(session.Missing),
		MissingSounds = keys(session.MissingSounds),
		HasSounds = session.Sounds ~= nil,
		Notes = keys(session.Notes),
		WrongParts = keys(session.WrongParts),
		Played = keys(session.Played),
		Listed = session.Show.Config.Sounds,
	}
end
