--!strict
-- Builds a show the way HatchDirector.luau does and steps it. One session = one egg folder; Play() = one hatch.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Env = require("./env")
local Recorder = require("./recorder")
local Today = require("./today")
local Vector3, Color3 = roblox.Vector3, roblox.Color3

-- One in so many, when nobody says it: enough to see the counter climb
local USUAL_ODDS = { Common = 4, Rare = 40, Legendary = 1001, Secret = 259987 }

local Session = {}
Session.__index = Session

function Session.new(job)
	local self = setmetatable(
		{ Job = job, Missing = {}, MissingSounds = {}, Notes = {}, WrongParts = {} },
		Session
	)
	local overlays = {}
	if job.show then
		table.insert(overlays, { "Hatch/Eggs", job.rarity, job.show })
	end
	if job.pets then
		table.insert(overlays, { "Hatch/Pets", job.rarity, job.pets })
	end
	for _, guest in job.guests do
		if guest.pets then
			table.insert(overlays, { "Hatch/Pets", guest.rarity, guest.pets })
		end
	end
	local world = Env.new(job.root, overlays)
	self.World = world
	local function module(...)
		local node = world.Hatch
		for _, step in { ... } do
			node = node:WaitForChild(step)
		end
		return world.Require(node)
	end
	self.Config = world.Require(world.Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
	self.Camera = Env.Try("HatchCamera", module, "HatchCamera")
	self.Context = Env.Try("HatchContext", module, "HatchContext")
	self.Reveal = Env.Try("HatchReveal", module, "HatchReveal")
	self.Puppet = module("HatchPuppet")
	self.Veil = Env.Try("HatchVeil", module, "HatchVeil")
	local data = world.Shared:WaitForChild("Data"):FindFirstChild("HatchModels")
	local function getPack(name)
		local own = data and data:FindFirstChild(name)
		if not own then
			error({
				Clear = `src/shared/Data/HatchModels/{name}.luau is missing: run build.py first`,
			}, 0)
		end
		return world.Require(own)
	end
	if job.showPack then
		-- The egg and the pets are the ones that the game builds today, unless the finished ones are asked for
		self.ShowPack = getPack(job.showPack)
		self.Today = Today.new(world, module)
		self.Pack = if job.finished then getPack(job.rarity) else {}
		self.SecretsPack = if job.secretsPack then getPack(job.secretsPack) else nil
	else
		self.Pack = getPack(job.rarity)
	end
	self.Shared = {}
	for _, name in job.shared do
		local node = data:FindFirstChild(name)
		if node then
			table.insert(self.Shared, world.Require(node))
		end
	end
	-- Asked last: writes down what does not exist and gives a stand-in, so one run finds every missing model
	self.Unknown = setmetatable({}, {
		__index = function(_, name)
			if name == "dome" then
				return nil
			end
			self.Missing[name] = true
			return Session.StandIn(name)
		end,
	})
	self.Arrivals = Session.ReadList(
		job.root .. "/src/client/Hatch/HatchContext.luau",
		"export type Arrival = ([^\n]+)"
	)
	-- Sounds the director loads for every show
	self.BaseSounds = Session.ReadList(
		job.root .. "/src/client/Hatch/HatchDirector.luau",
		"local BASE_SOUNDS = (%b{})"
	)
	local sounds = world.Shared:WaitForChild("Config"):FindFirstChild("HatchSounds")
	self.Sounds = if sounds then world.Require(sounds) else nil
	if job.show or job.needsShow then
		local eggs = world.Hatch:FindFirstChild("Eggs")
		local node = eggs and eggs:FindFirstChild(job.rarity)
		if not node then
			error({
				Clear = `there is no show.luau in the egg folder and no src/client/Hatch/Eggs/{job.rarity}.luau`,
			}, 0)
		end
		self.Show = Env.Try("show.luau", world.Require, node)
		local config = self.Show.Config
		if type(self.Show.Compose) ~= "function" or type(config) ~= "table" then
			error({ Clear = "show.luau must return a table with Config and Compose" }, 0)
		end
		for _, tier in self.Config.TierOrder do
			if not (config.Timing and config.Timing[tier]) then
				error({ Clear = `show.luau: Config.Timing.{tier} is missing` }, 0)
			end
		end
	end
	local pets = world.Hatch:FindFirstChild("Pets")
	local node = pets and pets:FindFirstChild(job.rarity)
	self.Motions = if node then Env.Try("pets.luau", world.Require, node) else {}
	self.Guests = data
	self.GuestMotions = pets
	return self
end

-- Words in quotes from a piece of the real source, as a set. nil when that piece looks different now.
function Session.ReadList(path, pattern)
	local piece = string.match(fs.readFile(path), pattern)
	if not piece then
		return nil
	end
	local out = {}
	for word in string.gmatch(piece, '"(%w+)"') do
		out[word] = true
	end
	return if next(out) then out else nil
end

-- Secret and exclusive pets come out of any egg (HatchModels.FindPet, HatchMotions.FindPet) -> model, its pack
function Session:FindPet(name)
	local key = "pet:" .. name
	if self.Pack[key] then
		return self.Pack[key], self.Pack
	end
	for _, guest in self.Job.guests do
		local module = self.Guests:FindFirstChild(guest.rarity)
		local pack = module and self.World.Require(module)
		if pack and pack[key] then
			return pack[key], pack
		end
	end
	if self.Today then
		return self.Today:Pet(name, self.Job.factory), nil
	end
	error({ Clear = `the pack has no pet "{name}"; run build.py` }, 0)
end

function Session:FindMotion(name)
	if self.Today and self.Today.Pets[name] then
		return self.Today:Motion(name)
	end
	if self.Motions[name] then
		return self.Motions[name]
	end
	for _, guest in self.Job.guests do
		local module = self.GuestMotions and self.GuestMotions:FindFirstChild(guest.rarity)
		if module then
			local motions = Env.Try(`pets.luau of {guest.rarity}`, self.World.Require, module)
			if motions[name] then
				return motions[name]
			end
		end
	end
	return nil
end

function Session:CheckArrival(ctx, hasOwnReveal)
	local known = self.Arrivals
	if known and not known[ctx.Arrival] then
		local names = {}
		for name in known do
			table.insert(names, name)
		end
		table.sort(names)
		error({
			Clear = `ctx.Arrival is "{ctx.Arrival}"; there is only {table.concat(names, ", ")}`,
		}, 0)
	end
	if hasOwnReveal and (ctx.Arrival ~= "Jump" or ctx.ArrivalFrom) then
		self.Notes["the show has its own Reveal(ctx), so ctx.Arrival and ArrivalFrom do nothing"] =
			true
	elseif ctx.ArrivalFrom and not table.find({ "Drop", "Slide", "Float" }, ctx.Arrival) then
		self.Notes[`ctx.ArrivalFrom does nothing with the arrival "{ctx.Arrival}"`] = true
	end
end

function Session.StandIn(name)
	local isRing = string.find(name, "ring") ~= nil
	local size = if isRing then Vector3.new(2, 0.12, 2) else Vector3.one
	return {
		Name = name,
		Size = size,
		Center = Vector3.zero,
		Parts = { body = { Joint = Vector3.zero } },
		Meshes = {
			{
				Name = if isRing then "missing_ring" else "missing",
				Part = "body",
				Kind = if isRing then "glow" else "skin",
				Color = if isRing then Color3.new(1, 1, 1) else Color3.fromRGB(255, 0, 255),
				Size = size,
				Offset = Vector3.zero,
			},
		},
	}
end

-- How many things are on the stage
local function count(ctx)
	return {
		Puppets = #ctx._puppets,
		Lights = #ctx._lights,
		Rays = #ctx._rays,
		Streams = #ctx._streams,
	}
end

-- options: Tier, Pets = {names}, IsHuge, Reduced, Quality, Seed, Screen (show_run.screen), NoStage
-- The result has Ctx, Recorder and what was asked for: Beats, Sounds, Bursts, Requested (flashes) and, when the best pet
-- has a Stage, Stage = { From, To } with the numbers of things before and after it
function Session:Play(options)
	local pack, show = self.Pack, self.Show
	local egg = { Def = pack.egg, Shards = pack.shards, Cracks = nil }
	if self.Today and not pack.egg then
		egg = self.Today:Egg(self.Job.factory, self.Shared, show.Config.CoreColor)
	end
	if not egg.Def then
		error({ Clear = `the pack of {self.Job.rarity} has no egg: run build.py` }, 0)
	end
	local recorder = Recorder.new({ Reduced = options.Reduced, Quality = options.Quality })
	local pets = {}
	-- The same order as in HatchDirector.luau
	local packs = if self.ShowPack then { self.ShowPack } else { pack }
	for i, name in options.Pets do
		local def, home = self:FindPet(name)
		local isHuge = options.IsHuge and i == 1
		if i == 1 and home and home ~= pack then
			-- Such a pet brings props of its own (playShow in HatchDirector.luau)
			table.insert(packs, home)
		end
		table.insert(pets, {
			Name = if isHuge
					and not string.find(name, "^Secret ")
					and not string.find(name, "^Huge ")
				then "HUGE " .. name
				else name,
			BaseName = name,
			Tier = options.Tier,
			-- Odds 0 = the pet was not rolled
			Chance = if options.Odds == 0
				then nil
				else 1 / (options.Odds or USUAL_ODDS[options.Tier]),
			IsHuge = isHuge,
			Def = def,
		})
	end
	if self.ShowPack then
		if self.SecretsPack and options.Tier == "Secret" then
			table.insert(packs, self.SecretsPack)
		end
		table.insert(packs, pack)
	end
	for _, shared in self.Shared do
		table.insert(packs, shared)
	end
	table.insert(packs, self.Unknown)
	local config = show.Config
	local ctx = Env.Try("HatchContext.new", self.Context.new, {
		Tier = options.Tier,
		Timing = config.Timing[options.Tier],
		Palette = config.Palette,
		Look = config.Look,
		CoreColor = config.CoreColor,
		Packs = packs,
		EggDef = egg.Def,
		ShardsDef = egg.Shards,
		CracksDef = egg.Cracks,
		Pets = pets,
		Seed = options.Seed,
		Sun = self.Context.NewSun(config),
		Screen = { Aspect = options.Screen.Aspect, CardTop = options.Screen.CardTop },
		Backend = recorder.Backend,
	})
	local play = {
		Ctx = ctx,
		Recorder = recorder,
		Requested = {},
		Beats = {},
		Sounds = {},
		Bursts = {},
		IsChunk = {},
		Time = 0,
		-- "show", "stage" (of the pet) or "system"
		Asker = "system",
	}

	-- Listens to what the show asks for; the call goes through unchanged
	local class = self.Context
	ctx.Flash = function(own, at, color, strength, fade)
		table.insert(play.Requested, { At = at, Strength = strength, Fade = fade, By = play.Asker })
		return class.Flash(own, at, color, strength, fade)
	end
	ctx.Chunks = function(own, at, spec)
		local before = #own._puppets
		class.Chunks(own, at, spec)
		for i = before + 1, #own._puppets do
			play.IsChunk[own._puppets[i]] = true
		end
	end
	ctx.Sound = function(own, at, name, settings)
		table.insert(play.Sounds, { At = at, Name = name, By = play.Asker })
		return class.Sound(own, at, name, settings)
	end
	ctx.TierHint = function(own, at)
		table.insert(play.Beats, { At = at, Text = "tier hint", By = play.Asker })
		local asker = play.Asker
		play.Asker = "system"
		class.TierHint(own, at)
		play.Asker = asker
	end
	ctx.Burst = function(own, at, spec, place, amount)
		table.insert(play.Bursts, { At = at, By = play.Asker })
		return class.Burst(own, at, spec, place, amount)
	end
	ctx.Shatter = function(own, at, settings)
		table.insert(play.Beats, { At = at, Text = "shatter" })
		return class.Shatter(own, at, settings)
	end
	ctx.Shake = function(own, at, power, seconds)
		table.insert(play.Beats, { At = at, Text = string.format("shake %.2f", power) })
		return class.Shake(own, at, power, seconds)
	end
	if self.Today then
		ctx.PointOf = function(own, puppet, part, point)
			self:CheckPart(own, puppet, part)
			return class.PointOf(own, puppet, part, point)
		end
	end
	-- Tells the wishes of the show from those of the shared reveal
	local function own(fn)
		return fn
			and function(context)
				play.Asker = "show"
				fn(context)
				play.Asker = "system"
				self:CheckArrival(context, show.Reveal ~= nil)
			end
	end
	local function find(name)
		local motion = self:FindMotion(name)
		if not motion or not motion.Stage then
			return motion
		end
		local watched = table.clone(motion)
		watched.Stage = if options.NoStage
			then nil
			else function(context, pet, from)
				local before = count(context)
				play.Asker = "stage"
				Env.Try(`Stage of {name}`, motion.Stage, context, pet, from)
				play.Asker = "system"
				play.Stage = { From = before, To = count(context), Pet = name }
			end
		return watched
	end
	local watched = { Config = config, Compose = own(show.Compose), Reveal = own(show.Reveal) }
	Env.Try(`Compose of the {options.Tier} show`, self.Reveal.Compose, ctx, watched, find)
	return play
end

-- A show must work with every model of its egg. Asking for a part that is not there is a mistake; asking
-- `ctx.Egg.Def.Parts.cap` first and doing something else without it is fine.
function Session:CheckPart(ctx, puppet, part)
	local who = if puppet == ctx.Egg then "ctx.Egg" elseif puppet == ctx.Pet then "ctx.Pet" else nil
	if who and not puppet.Def.Parts[part] then
		self.WrongParts[`the show uses the part "{part}" of {who}, but the model in the game has none: `
			.. `ask "if {who}.Def.Parts.{part} then" and move, squash or tint the whole model otherwise`] =
			true
	end
end

local PART_FIELDS = { "Pose", "PartScale", "PartTint", "PartAlpha", "Hidden" }

function Session:CheckEggParts(ctx)
	local egg = ctx.Egg
	for _, field in PART_FIELDS do
		for part in egg[field] do
			if not egg.Def.Parts[part] then
				self:CheckPart(ctx, egg, part)
			end
		end
	end
end

-- Reads "way in" at negative times and "way out" from 1000 s on. -> phase, share of its time, is the game behind it
function Session:GetVeilPhase(time)
	local seconds = self.Veil.Seconds
	if time < 0 then
		return "Closing", math.clamp(1 + time / seconds.Closing, 0, 1), true
	elseif time < seconds.Opening then
		return "Opening", time / seconds.Opening, false
	elseif time >= 1000 then
		local since = time - 1000
		if since < seconds.Breaking then
			return "Breaking", since / seconds.Breaking, false
		elseif since < seconds.Breaking + seconds.Falling then
			return "Falling", (since - seconds.Breaking) / seconds.Falling, true
		end
		return "Falling", 1, true
	end
	return nil, 0, false
end

function Session:NewVeil(play)
	local config = self.Show.Config
	return Env.Try(
		"Config.Veil",
		self.Veil.New,
		play.Recorder:NewLayer(),
		config.Veil,
		config.Palette,
		function(name)
			return play.Ctx:FindDef(name)
		end,
		play.Ctx.Quality
	)
end

function Session:Step(play, time, isSeeking)
	local dt = math.max(time - play.Time, 0)
	play.Time = time
	play.Recorder:Begin(time, if isSeeking then 0 else dt)
	if isSeeking then
		play.Recorder:ClearParticles()
	end
	if play.Ctx._failed then
		return
	end
	Env.Try(
		string.format("%s show at %.2f s", play.Ctx.Tier, time),
		play.Ctx.Step,
		play.Ctx,
		time,
		dt,
		isSeeking == true
	)
	if self.Today then
		self:CheckEggParts(play.Ctx)
	end
end

return Session
