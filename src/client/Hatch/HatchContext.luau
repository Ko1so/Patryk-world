--!strict
-- M18: everything a hatch show can use. A show only talks to this object, never to Instances, so the same show runs
-- in the game and in the offline preview. See eggs/EGG_GUIDE.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("HatchConfig"))
local HatchSounds = require(Shared:WaitForChild("Config"):WaitForChild("HatchSounds"))

local HatchActor = require(script.Parent:WaitForChild("HatchActor"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local HatchEffects = require(script.Parent:WaitForChild("HatchEffects"))
local HatchFrame = require(script.Parent:WaitForChild("HatchFrame"))
local HatchPuppet = require(script.Parent:WaitForChild("HatchPuppet"))
local HatchTimeline = require(script.Parent:WaitForChild("HatchTimeline"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))
local HatchWorld = require(script.Parent:WaitForChild("HatchWorld"))

type Tier = HatchTypes.Tier
type Puppet = HatchTypes.Puppet
type ModelDef = HatchTypes.ModelDef
type PackDef = HatchTypes.PackDef
type Backend = HatchTypes.Backend
type BlockSpec = HatchTypes.BlockSpec
type ParticleSpec = HatchTypes.ParticleSpec
type Look = HatchTypes.Look
type Timing = HatchTypes.Timing
type Palette = HatchTypes.Palette
type ShowPet = HatchTypes.ShowPet
type SoundOptions = HatchTypes.SoundOptions

-- A fixed place, a puppet (its own middle) or a function that is asked at the moment of the effect
export type Place = CFrame | Vector3 | Puppet | () -> CFrame

export type ChunkSpec = {
	-- Model of the egg's own pack or of the shared pack ("fx_star", "fx_heart"...), or a plain part
	Model: string?,
	Block: BlockSpec?,
	Count: number,
	From: Place,
	Speed: { number },
	-- 0 = in all directions, 1 = mostly upwards
	Up: number?,
	Gravity: number?,
	Life: { number },
	Scale: { number }?,
	-- Turns per second
	Spin: number?,
	-- Pieces bounce off and rest on this height
	Floor: number?,
	Colors: { Color3 }?,
	-- 0 = keep their speed, 4 = stop quickly
	Drag: number?,
	-- Start this far from the middle
	Radius: number?,
}

export type RingSpec = {
	At: Place,
	Color: Color3,
	From: number?,
	To: number,
	Life: number?,
	-- Tilt of the ring; lying flat by default
	Turn: CFrame?,
}

-- The player's own character for the stage: its shape, and what the backend needs to move it
export type ActorModel = { Def: ModelDef, Handle: any }

export type Arrival = "Jump" | "Drop" | "Rise" | "Slide" | "Float" | "Grow"

type Late = { From: number, To: number, Run: (elapsed: number) -> () }

type Shard = { Name: string, Dir: Vector3, Rank: number, Spin: Vector3 }

type Fields = {
	Tier: Tier,
	TierIndex: number,
	TierColor: Color3,
	T: Timing,
	Reduced: boolean,
	Quality: number,
	Rng: Random,
	Palette: Palette,
	Cam: HatchCamera.HatchCamera,
	-- The sky of the pack ("dome" in pack.json), already on the stage
	Dome: Puppet?,
	Egg: Puppet,
	-- 0 = whole, 0.35 = hairline cracks, 0.7 = cracked, 1 = about to burst
	Crack: number,
	IsBroken: boolean,
	CoreColor: Color3,
	Pets: { Puppet },
	PetInfo: { ShowPet },
	-- The best pet of the hatch: the show is about this one
	Pet: Puppet,
	Look: Look,
	-- Where the pet lands and the card is shown
	Home: CFrame,
	-- How the best pet gets to Home: "Jump" out of the egg, "Drop" from above, "Rise" out of the ground, "Slide" in
	-- from ArrivalFrom, "Float" down slowly or "Grow" on the spot
	Arrival: Arrival,
	-- Start of Drop, Slide and Float, relative to Home
	ArrivalFrom: Vector3?,
	-- How much the shared reveal adds: "Full", "Light" (ring and sparks only) or "None" (the show does it all)
	RevealFx: string,
	-- True when the show moves the camera itself after the pop, up to ctx.T.Settle
	OwnCamera: boolean,
	-- Sky, light, floor and set pieces of a world show
	World: HatchWorld.World,
	-- The player's character, there after World:Start
	Actor: Puppet?,
	-- Where the character begins, and where he stands beside the pet at the end
	ActorHome: CFrame,
	ActorEnd: CFrame?,
	-- True when the show moves him itself after the card
	OwnActor: boolean,
	-- How dark the world gets behind the black shape, 0..1
	RevealDim: number,
	Sun: HatchTypes.Sun,
	-- 0 = as lit, 1 = everything but the egg and the pet is nearly dark
	Dim: number,
	-- The same for the black shape of the reveal; the darker of the two counts
	Shade: number,
	SkyRadius: number,
	-- Of this frame
	Dt: number,
	IsSeeking: boolean,
	Screen: HatchFrame.Screen,
	Tl: HatchTimeline.Timeline,
	Backend: Backend,
	_packs: { PackDef },
	_puppets: { Puppet },
	_streams: { HatchTypes.StreamHandle },
	_lights: { HatchTypes.LightHandle },
	_rays: { HatchTypes.RaysHandle },
	_shards: Puppet?,
	_shardDirs: { Shard },
	-- Only for an egg that is not from a pack: glowing lines on its shell (HatchShell)
	_cracks: Puppet?,
	_crackDrawn: number,
	_scratch: { [string]: CFrame },
	-- Place of the lens in this frame
	_eye: Vector3,
	-- Reduced motion: where every giant was in the last frame, as seen from the lens
	_giants: { [Puppet]: { Way: Vector3, Wide: number } },
	_lastEye: Vector3,
	_lastFlash: number,
	_flashes: number,
	_late: { Late },
	_actor: HatchActor.Actor?,
	_makeActor: (() -> ActorModel?)?,
	-- The player allows bright flashes (Settings)
	CanFlash: boolean,
	_eggLight: HatchTypes.LightHandle?,
	-- Light of the pop: when, how long, colour, power, range
	_blast: { At: number, Seconds: number, Color: Color3, Power: number, Range: number }?,
	_shatter: { At: number, Power: number, Up: number, Life: number }?,
}

local HatchContext = {}
HatchContext.__index = HatchContext

export type Context = typeof(setmetatable({} :: Fields, HatchContext))

export type Options = {
	Tier: Tier,
	Timing: Timing,
	Palette: Palette,
	Look: Look?,
	CoreColor: Color3?,
	Packs: { PackDef },
	EggDef: ModelDef,
	ShardsDef: ModelDef?,
	-- An egg of any model: these lines grow over it, and the shards take its place only at the pop
	CracksDef: ModelDef?,
	Pets: { ShowPet },
	Seed: number,
	Backend: Backend,
	-- Light of the stage as Config has it
	Sun: HatchTypes.Sun?,
	-- Copies the player's character; asked once, and only by shows that use him
	MakeActor: (() -> ActorModel?)?,
	-- Free space of this player's screen; a 16:9 screen when left out
	Screen: HatchFrame.Screen?,
}

local FULL_TURN = math.pi * 2
local MAX_CHUNKS = 90
local PARTICLE_CAP = 80
local EGG_LIGHT_RANGE = 14
-- Beside the egg on screen-left and a little in front of it, his back turned to the viewer by three quarters
local ACTOR_HOME = CFrame.lookAt(Vector3.new(3.1, 0, -2.9), Vector3.new(0, 0, 0.6))
local REVEAL_DIM = 0.55
-- Flying things shrink away before they hit the lens: gone at the first distance, whole from the second on
local LENS_NEAR, LENS_FAR = 1.8, 4.6

-- Reduced motion: anything wider than this is a giant; it gets clear while it crosses the picture faster than the first
-- number (radians per second) and is as clear as GIANT_FADE from the second on
local GIANT_SIZE = 24
local GIANT_SLOW, GIANT_FAST = 0.15, 0.6
local GIANT_FADE = 0.8

local DEFAULT_LOOK: Look = {
	Bloom = 0.35,
	Tint = Color3.new(1, 1, 1),
	Brightness = 0,
	Contrast = 0.05,
	Saturation = 0.1,
}

-- Ready-made particles; a show can also pass its own table
local PARTICLES: { [string]: ParticleSpec } = {
	Glow = {
		Texture = "Glow",
		Colors = { Color3.new(1, 1, 1) },
		Size = { 0.3, 0.9, 0 },
		Life = { 0.35, 0.7 },
		Speed = { 3, 9 },
		Drag = 3,
		Light = 1,
	},
	Spark = {
		Texture = "Spark",
		Colors = { Color3.new(1, 1, 1) },
		Size = { 0.5, 0.35, 0 },
		Life = { 0.35, 0.8 },
		Speed = { 8, 20 },
		Accel = Vector3.new(0, -22, 0),
		Drag = 2,
		Light = 1,
		Spin = 180,
	},
	Smoke = {
		Texture = "Smoke",
		Colors = { Color3.new(1, 1, 1) },
		Size = { 0.8, 2.2, 3 },
		Life = { 0.6, 1.3 },
		Speed = { 2, 7 },
		Drag = 3,
		Light = 0,
		Alpha = 0.35,
		Spin = 40,
	},
	Fire = {
		Texture = "Fire",
		Colors = { Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 96, 24) },
		Size = { 1.1, 0.8, 0 },
		Life = { 0.3, 0.6 },
		Speed = { 3, 8 },
		Accel = Vector3.new(0, 10, 0),
		Light = 0.9,
		Spin = 90,
	},
}

local function randomIn(rng: Random, range: { number }): number
	return rng:NextNumber(range[1], math.max(range[2] or range[1], range[1]))
end

local function randomDirection(rng: Random, up: number): Vector3
	local direction = rng:NextUnitVector()
	if up > 0 then
		direction =
			direction:Lerp(Vector3.new(direction.X, math.abs(direction.Y) + 1, direction.Z), up)
	end
	return if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
end

local function resolvePlace(place: Place): CFrame
	if typeof(place) == "CFrame" then
		return place
	elseif typeof(place) == "Vector3" then
		return CFrame.new(place)
	elseif typeof(place) == "function" then
		return (place :: () -> CFrame)()
	end
	local puppet = place :: Puppet
	return puppet.CF * puppet.Add * CFrame.new(puppet.Def.Center * puppet.Scale * puppet.AddScale)
end

HatchContext.PlaceOf = resolvePlace

-- Light of the stage out of Config; the numbers a show leaves out are those of a bright afternoon
function HatchContext.NewSun(
	config: { ClockTime: number?, SunPower: number?, Ambient: Color3? }
): HatchTypes.Sun
	return {
		ClockTime = config.ClockTime or 14.4,
		SunPower = config.SunPower or 2.4,
		Ambient = config.Ambient or Color3.fromRGB(150, 150, 165),
		Real = 0,
		Dim = 0,
	}
end

function HatchContext.new(options: Options): Context
	local backend = options.Backend
	local tier = options.Tier
	local self: Context = setmetatable(
		{
			Tier = tier,
			TierIndex = HatchConfig.GetTierIndex(tier),
			TierColor = HatchConfig.TierColors[tier],
			T = options.Timing,
			Reduced = backend.Reduced,
			Quality = backend.Quality,
			Rng = Random.new(options.Seed),
			Palette = options.Palette,
			Cam = HatchCamera.new(backend.Reduced),
			Crack = 0,
			IsBroken = false,
			CoreColor = options.CoreColor or Color3.fromRGB(255, 226, 140),
			Pets = {},
			PetInfo = options.Pets,
			Look = table.clone(options.Look or DEFAULT_LOOK),
			Home = CFrame.identity,
			Arrival = "Jump",
			RevealFx = "Full",
			OwnCamera = false,
			Actor = nil,
			ActorHome = ACTOR_HOME,
			ActorEnd = nil,
			OwnActor = false,
			RevealDim = REVEAL_DIM,
			Sun = options.Sun or HatchContext.NewSun({}),
			Dim = 0,
			Shade = 0,
			SkyRadius = HatchConfig.SkyRadius,
			Dt = 0,
			IsSeeking = false,
			CanFlash = true,
			Tl = HatchTimeline.new(),
			Backend = backend,
			Screen = options.Screen or HatchFrame.DefaultScreen,
			_packs = options.Packs,
			_puppets = {},
			_streams = {},
			_lights = {},
			_rays = {},
			_shardDirs = {},
			_crackDrawn = -1,
			_scratch = {},
			_eye = Vector3.new(0, 0, -1e3),
			_giants = {},
			_lastEye = Vector3.new(0, 0, -1e3),
			_lastFlash = -10,
			_flashes = 0,
			_late = {},
			_makeActor = options.MakeActor,
		} :: any,
		HatchContext
	) :: any

	self.World = HatchWorld.New(self)
	local dome = self:FindDef("dome")
	if dome then
		self.Dome = self:_add(dome)
	end
	self.Egg = self:_add(options.EggDef)
	self.Egg.Dim = 0
	if options.ShardsDef then
		self:_addShards(options.ShardsDef)
	end
	if options.CracksDef then
		local cracks = self:_add(options.CracksDef)
		cracks.Visible = false
		cracks.Dim = 0
		cracks.TintAmount = 1
		self._cracks = cracks
	end
	for _, info in options.Pets do
		if info.Def then
			local pet = self:_add(info.Def)
			pet.Visible = false
			pet.Dim = 0
			table.insert(self.Pets, pet)
		end
	end
	self.Pet = self.Pets[1]
	self._eggLight = self:Light({ Color = self.CoreColor, Power = 0, Range = EGG_LIGHT_RANGE })
	return self
end

function HatchContext._add(self: Context, def: ModelDef): Puppet
	local puppet = HatchPuppet.New(def)
	puppet.Handle = self.Backend.NewModel(def)
	table.insert(self._puppets, puppet)
	return puppet
end

-- Shards that face the viewer come loose first
function HatchContext._addShards(self: Context, def: ModelDef)
	local shards = self:_add(def)
	shards.Visible = false
	shards.Dim = 0
	self._shards = shards
	for name, part in def.Parts do
		if string.sub(name, 1, 5) == "shard" then
			local out = part.Joint - def.Center
			local dir = if out.Magnitude > 0.01 then out.Unit else Vector3.yAxis
			table.insert(self._shardDirs, {
				Name = name,
				Dir = dir,
				Rank = -dir.Z,
				Spin = self.Rng:NextUnitVector(),
			})
		end
	end
	table.sort(self._shardDirs, function(a: Shard, b: Shard)
		return a.Rank > b.Rank
	end)
	for i, shard in self._shardDirs do
		shard.Rank = (i - 1) / #self._shardDirs
	end
end

-- ------------------------------------------------------------------ things on the stage

function HatchContext.FindDef(self: Context, name: string): ModelDef?
	for _, pack in self._packs do
		if pack[name] then
			return pack[name]
		end
	end
	return nil
end

-- A model from the egg's own pack, or a shared one: fx_ring, fx_star, fx_heart, fx_spark, fx_drop, fx_disc...
function HatchContext.Prop(self: Context, name: string, cf: CFrame?): Puppet
	local def = self:FindDef(name)
	if not def then
		error("No model " .. name .. " in the pack", 2)
	end
	local puppet = self:_add(def)
	if cf then
		puppet.CF = cf
	end
	return puppet
end

function HatchContext.Block(self: Context, spec: BlockSpec): Puppet
	local def = HatchPuppet.BlockDef(spec)
	local puppet = HatchPuppet.New(def)
	puppet.Handle = self.Backend.NewBlock(spec, def)
	puppet.CF = spec.CF or CFrame.identity
	puppet.Alpha = spec.Alpha or 0
	table.insert(self._puppets, puppet)
	return puppet
end

function HatchContext.PointOf(_self: Context, puppet: Puppet, part: string, point: Vector3?): CFrame
	return HatchPuppet.PointOf(puppet, part, point)
end

-- Up to 2 lights at a time look right on phones; the egg already has one inside
function HatchContext.Light(
	self: Context,
	spec: { CF: CFrame?, Color: Color3, Power: number, Range: number }
): HatchTypes.LightHandle
	local light: HatchTypes.LightHandle = {
		CF = spec.CF or CFrame.identity,
		Color = spec.Color,
		Power = spec.Power,
		Range = spec.Range,
		Handle = nil,
	}
	light.Handle = self.Backend.NewLight(light)
	table.insert(self._lights, light)
	return light
end

-- Light shafts in a fan around a point. Raise Power from 0 to show them; Turn rotates the fan.
function HatchContext.Rays(
	self: Context,
	spec: {
		At: CFrame?,
		Color: Color3,
		Count: number?,
		Length: number?,
		Width: number?,
	}
): HatchTypes.RaysHandle
	local rays: HatchTypes.RaysHandle = {
		CF = spec.At or CFrame.identity,
		Color = spec.Color,
		Length = spec.Length or 16,
		Width = spec.Width or 2.4,
		Power = 0,
		Turn = 0,
		Count = math.clamp(spec.Count or 8, 2, 10),
		Handle = nil,
	}
	rays.Handle = self.Backend.NewRays(rays)
	table.insert(self._rays, rays)
	return rays
end

-- Particles that keep coming. Move CF, change Rate, switch On.
function HatchContext.Stream(
	self: Context,
	spec: string | ParticleSpec,
	cf: CFrame,
	rate: number
): HatchTypes.StreamHandle
	local stream: HatchTypes.StreamHandle = {
		CF = cf,
		Rate = rate,
		On = false,
		Spec = self:Particle(spec),
		Handle = nil,
	}
	stream.Handle = self.Backend.NewStream(stream)
	table.insert(self._streams, stream)
	return stream
end

function HatchContext.Particle(_self: Context, spec: string | ParticleSpec): ParticleSpec
	if typeof(spec) == "string" then
		local found = PARTICLES[spec]
		if not found then
			error("Unknown particle " .. spec, 2)
		end
		return found
	end
	return spec :: ParticleSpec
end

-- A ready-made particle with other colours or numbers
function HatchContext.Like(_self: Context, name: string, changes: { [string]: any }): ParticleSpec
	local spec = table.clone(PARTICLES[name]) :: any
	for key, value in changes do
		spec[key] = value
	end
	return spec
end

-- ------------------------------------------------------------------ the clock

function HatchContext.Cue(self: Context, at: number, run: () -> ())
	self.Tl:Cue(at, run)
end

function HatchContext.State(self: Context, at: number, run: () -> ())
	self.Tl:State(at, run)
end

function HatchContext.Track(
	self: Context,
	from: number,
	to: number,
	ease: string,
	run: (alpha: number, elapsed: number) -> ()
)
	self.Tl:Track(from, to, ease, run)
end

function HatchContext.Loop(
	self: Context,
	from: number,
	to: number,
	run: (elapsed: number, dt: number) -> ()
)
	self.Tl:Loop(from, to, run)
end

-- Like Loop, but after everything else of this frame has its place: for things that follow the camera or the pet
function HatchContext.Late(self: Context, from: number, to: number, run: (elapsed: number) -> ())
	table.insert(self._late, { From = from, To = to, Run = run })
end

-- ------------------------------------------------------------------ the character

function HatchContext._showActor(self: Context)
	if self._actor then
		return
	end
	local made = if self._makeActor then self._makeActor() else nil
	local puppet: Puppet
	if made then
		puppet = HatchPuppet.New(made.Def)
		puppet.Handle = made.Handle
		table.insert(self._puppets, puppet)
	else
		local def = self:FindDef("w_dummy")
		if not def then
			return
		end
		puppet = self:_add(def)
	end
	local actor = HatchActor.New(self, puppet)
	actor:Show(self.ActorHome)
	actor:Look(0, function(): CFrame?
		return if self.Egg.Visible then resolvePlace(self.Egg) else nil
	end, 0.01)
	self.Actor = puppet
	self._actor = actor
end

-- Blends the character into a pose: a name (HatchActor.PoseName) or turns by R15 part
function HatchContext.Act(
	self: Context,
	at: number,
	pose: HatchActor.Pose,
	seconds: number?,
	ease: string?
)
	self:_showActor()
	if self._actor then
		self._actor:Act(at, pose, seconds, ease)
	end
end

-- Moves him; he looks along the -Z of `to` at the end
function HatchContext.ActMove(
	self: Context,
	at: number,
	seconds: number,
	to: CFrame | () -> CFrame,
	how: HatchActor.MoveHow?
)
	self:_showActor()
	if self._actor then
		self._actor:Move(at, seconds, to, how)
	end
end

-- Head and chest follow a place from now on; nil = he looks where the pose looks. A puppet that disappears lets go of
-- him, one that comes back catches his eye again.
function HatchContext.ActLook(self: Context, at: number, place: Place?, seconds: number?)
	self:_showActor()
	if self._actor then
		local puppet: Puppet? = if typeof(place) == "table" then place :: Puppet else nil
		self._actor:Look(
			at,
			if place
				then function(): CFrame?
					if puppet and (not puppet.Visible or puppet.Alpha >= 1) then
						return nil
					end
					return resolvePlace(place)
				end
				else nil,
			seconds
		)
	end
end

-- ------------------------------------------------------------------ big effects

-- Lightning from one place to another
function HatchContext.Bolt(
	self: Context,
	at: number,
	from: Place,
	to: Place,
	spec: HatchEffects.BoltSpec?
)
	HatchEffects.Bolt(self, at, from, to, spec)
end

-- A beam of light from the ground into the sky
function HatchContext.Pillar(self: Context, at: number, spec: HatchEffects.PillarSpec)
	HatchEffects.Pillar(self, at, spec)
end

-- Many small things on spiral arms, into the middle or out of it
function HatchContext.Swirl(self: Context, from: number, to: number, spec: HatchEffects.SwirlSpec)
	HatchEffects.Swirl(self, from, to, spec)
end

-- A tear in the air. Put what is behind it a little farther from the viewer than the tear.
function HatchContext.Rift(self: Context, at: number, spec: HatchEffects.RiftSpec): Puppet
	return HatchEffects.Rift(self, at, spec)
end

-- Streaks along the edge of the picture while the camera flies
function HatchContext.SpeedLines(
	self: Context,
	from: number,
	to: number,
	spec: HatchEffects.SpeedSpec?
)
	HatchEffects.SpeedLines(self, from, to, spec)
end

-- Everything but the egg and the pet gets dark and calm. At `to` the light is back: put the hit there.
function HatchContext.Hush(self: Context, from: number, to: number, spec: HatchEffects.HushSpec?)
	HatchEffects.Hush(self, from, to, spec)
end

-- ------------------------------------------------------------------ effects

function HatchContext.Burst(
	self: Context,
	at: number,
	spec: string | ParticleSpec,
	place: Place,
	count: number
)
	local particle = self:Particle(spec)
	local amount = math.min(count, PARTICLE_CAP)
	if self.Quality <= 1 then
		amount = math.ceil(amount * 0.45)
	elseif self.Quality == 2 then
		amount = math.ceil(amount * 0.7)
	end
	self.Tl:Cue(at, function()
		self.Backend.Burst(particle, resolvePlace(place), amount)
	end)
end

-- 0..1: how big a flying thing may be drawn at this place, so none ever fills the picture
function HatchContext.LensRoom(self: Context, place: Vector3): number
	return math.clamp(((place - self._eye).Magnitude - LENS_NEAR) / (LENS_FAR - LENS_NEAR), 0, 1)
end

-- Real little models flying out: the themed part of an explosion
function HatchContext.Chunks(self: Context, at: number, spec: ChunkSpec)
	local count = math.min(spec.Count, MAX_CHUNKS)
	if self.Quality <= 2 then
		count = math.ceil(count * (if self.Quality <= 1 then 0.4 else 0.65))
	end
	local rng = self.Rng
	local gravity = spec.Gravity or 26
	local drag = spec.Drag or 1.2
	local spin = (spec.Spin or 1) * FULL_TURN
	local longest = 0
	local pieces: { any } = {}
	for _ = 1, count do
		local puppet = if spec.Model
			then self:Prop(spec.Model)
			else self:Block(spec.Block :: BlockSpec)
		puppet.Visible = false
		if spec.Colors then
			puppet.Tint = spec.Colors[rng:NextInteger(1, #spec.Colors)]
			puppet.TintAmount = 1
		end
		local life = randomIn(rng, spec.Life)
		longest = math.max(longest, life)
		table.insert(pieces, {
			Puppet = puppet,
			Velocity = randomDirection(rng, spec.Up or 0) * randomIn(rng, spec.Speed),
			Axis = rng:NextUnitVector(),
			Spin = spin * rng:NextNumber(0.5, 1.4),
			Life = life,
			Scale = randomIn(rng, spec.Scale or { 1, 1 }),
			Start = CFrame.fromAxisAngle(rng:NextUnitVector(), rng:NextNumber(0, FULL_TURN)),
		})
	end
	local origin = Vector3.zero
	local floor: number = spec.Floor or -math.huge
	self.Tl:State(at, function()
		origin = resolvePlace(spec.From).Position
	end)
	self.Tl:Track(at, at + longest, "Linear", function(_, elapsed)
		for _, piece in pieces do
			local puppet = piece.Puppet :: Puppet
			local isAlive = elapsed < piece.Life and not self.IsSeeking
			puppet.Visible = isAlive
			if not isAlive then
				continue
			end
			local velocity = piece.Velocity :: Vector3
			local travelled = if drag > 0.01
				then (1 - math.exp(-drag * elapsed)) / drag
				else elapsed
			local position = origin
				+ velocity.Unit * (spec.Radius or 0)
				+ velocity * travelled
				- Vector3.new(0, 0.5 * gravity * elapsed * elapsed, 0)
			if position.Y < floor then
				position = Vector3.new(position.X, floor, position.Z)
			end
			local left = 1 - elapsed / piece.Life
			local grow = math.min(elapsed / 0.08, 1) * math.min(left / 0.3, 1)
			puppet.CF = CFrame.new(position)
				* CFrame.fromAxisAngle(piece.Axis, piece.Spin * elapsed)
				* piece.Start
			puppet.Scale = Vector3.one
				* math.max(piece.Scale * grow * self:LensRoom(position), 0.001)
		end
	end)
end

-- Shockwave
function HatchContext.Ring(self: Context, at: number, spec: RingSpec)
	local ring = self:Prop("fx_ring")
	ring.Visible = false
	ring.Tint = spec.Color
	ring.TintAmount = 1
	local from, to = spec.From or 0.5, spec.To
	local place = CFrame.identity
	self.Tl:State(at, function()
		place = resolvePlace(spec.At)
	end)
	self.Tl:Track(at, at + (spec.Life or 0.5), "OutCubic", function(alpha)
		ring.Visible = alpha < 0.995 and not self.IsSeeking
		ring.CF = CFrame.new(place.Position) * (spec.Turn or CFrame.identity)
		local radius = from + (to - from) * alpha
		ring.Scale = Vector3.new(radius, math.max(1.2 * (1 - alpha), 0.05) * math.sqrt(to), radius)
		ring.Alpha = 0.3 + 0.7 * alpha
	end)
end

-- Whole-screen flash. Strength is limited and only a few are allowed per show, whatever the show asks for.
function HatchContext.Flash(
	self: Context,
	at: number,
	color: Color3,
	strength: number,
	fade: number?
)
	self.Tl:Cue(at, function()
		if
			self.Reduced
			or self._flashes >= HatchConfig.MaxFlashesPerShow
			or self.Tl.Time - self._lastFlash < HatchConfig.MinSecondsBetweenFlashes
		then
			return
		end
		self._flashes += 1
		self._lastFlash = self.Tl.Time
		self.Backend.Flash(
			color,
			math.min(strength, HatchConfig.MaxFlashStrength),
			math.max(fade or 0.45, HatchConfig.MinFlashFade)
		)
	end)
end

function HatchContext.Shake(self: Context, at: number, power: number, seconds: number)
	self.Cam:Shake(at, power, seconds)
end

function HatchContext.Sound(self: Context, at: number, name: string, options: SoundOptions?)
	local settings: SoundOptions = options or {} :: SoundOptions
	local stop = settings.Until
	self.Tl:Cue(at, function()
		self.Backend.Sound(name, settings, if stop then stop - at else nil)
	end)
end

-- Plays a sound early enough that its strongest moment falls on `at`: a riser that ends in the pop, a slow thunder
function HatchContext.SoundHit(self: Context, at: number, name: string, options: SoundOptions?)
	local sound = HatchSounds[name]
	local lead = if sound then (sound.Hit or 0) else 0
	local speed = if options and options.Speed then options.Speed else 1
	self:Sound(math.max(at - lead / speed, 0), name, options)
end

-- One or two big words on screen, only when they add something
function HatchContext.Caption(
	self: Context,
	at: number,
	text: string,
	color: Color3?,
	seconds: number?
)
	self.Tl:Cue(at, function()
		self.Backend.Caption(text, color or Color3.new(1, 1, 1), seconds or 0.8)
	end)
end

-- Eases some of the picture settings (Bloom, Tint, Brightness, Contrast, Saturation)
function HatchContext.LookTo(self: Context, from: number, to: number, goal: { [string]: any })
	local start: { [string]: any } = {}
	local look = self.Look :: any
	self.Tl:State(from, function()
		for key in goal do
			start[key] = look[key]
		end
	end)
	self.Tl:Track(from, to, "InOutSine", function(alpha)
		for key, value in goal do
			look[key] = if typeof(value) == "Color3"
				then start[key]:Lerp(value, alpha)
				else start[key] + (value - start[key]) * alpha
		end
	end)
end

-- ------------------------------------------------------------------ the egg

-- Opens the cracks: 0.35 hairline, 0.7 cracked, 1 about to burst
function HatchContext.CrackTo(
	self: Context,
	from: number,
	to: number,
	amount: number,
	ease: string?
)
	local start = 0
	self.Tl:State(from, function()
		start = self.Crack
	end)
	self.Tl:Track(from, to, ease or "OutBack", function(alpha)
		self.Crack = math.clamp(start + (amount - start) * alpha, 0, 1)
	end)
end

-- The same signal in every egg, so players learn to read it: the light in the cracks takes the colour of the tier,
-- a ring in that colour runs out and one note per tier step plays. Never use it to promise more than the real tier.
function HatchContext.TierHint(self: Context, at: number)
	local from = self.CoreColor
	self.Tl:Track(at, at + 0.25, "OutQuad", function(alpha)
		self.CoreColor = from:Lerp(self.TierColor, alpha)
	end)
	if self.TierIndex <= 1 then
		return
	end
	for step = 1, self.TierIndex - 1 do
		local when = at + (step - 1) * 0.16
		self:Ring(
			when,
			{ At = self.Egg, Color = self.TierColor, From = 1.2, To = 3.5 + step, Life = 0.45 }
		)
		self:Sound(when, "TierNote", { Speed = 0.84 + 0.2 * step, Volume = 0.7 })
	end
end

-- The egg breaks. Shards fly, the glowing core swells and is gone. Usually at ctx.T.Pop.
function HatchContext.Shatter(
	self: Context,
	at: number,
	options: { Power: number?, Up: number?, Life: number?, KeepBody: boolean? }?
)
	local settings: any = options or {}
	local life = settings.Life or 0.9
	self.Tl:State(at, function()
		self.IsBroken = true
		self._shatter =
			{ At = at, Power = settings.Power or 1, Up = settings.Up or 0.35, Life = life }
		if not settings.KeepBody then
			self.Egg.Visible = false
		else
			self.Egg.Hidden.shell = true
		end
	end)
	self.Tl:State(at + life, function()
		self._shatter = nil
		if self._shards then
			self._shards.Visible = false
		end
	end)
end

-- The light inside the egg gets out for a moment: it falls on the character, the floor and everything near
function HatchContext.EggLight(
	self: Context,
	at: number,
	seconds: number,
	color: Color3,
	power: number,
	range: number
)
	self._blast = { At = at, Seconds = seconds, Color = color, Power = power, Range = range }
end

-- The lines open one after the other, thin at first; they do not move, so they belong to the shell
function HatchContext._poseCracks(self: Context)
	local cracks = self._cracks
	if not cracks then
		return
	end
	local egg, crack = self.Egg, self.Crack
	cracks.Visible = egg.Visible and not self.IsBroken and crack > 0.001
	if not cracks.Visible then
		return
	end
	cracks.CF, cracks.Add = egg.CF, egg.Add
	cracks.Scale, cracks.AddScale = egg.Scale, egg.AddScale
	cracks.Alpha, cracks.Tint = egg.Alpha, self.CoreColor
	if self._crackDrawn == crack then
		return
	end
	self._crackDrawn = crack
	for name, part in cracks.Def.Parts do
		local open = math.clamp((crack - (part.At or 0)) / 0.1, 0, 1)
		cracks.Hidden[name] = open <= 0
		if open > 0 then
			cracks.PartScale[name] = Vector3.new(open * (0.3 + 1.1 * crack), 1, math.sqrt(open))
		end
	end
end

function HatchContext._poseShards(self: Context)
	local shards = self._shards
	if not shards then
		return
	end
	local egg = self.Egg
	local broken = self._shatter
	if self.IsBroken and not broken then
		shards.Visible = false
		return
	end
	if self._cracks and not self.IsBroken then
		shards.Visible = false
		return
	end
	if self._cracks then
		shards.Visible = true
	elseif not self.IsBroken then
		shards.Visible = self.Crack > 0.001 and egg.Visible
		egg.Hidden.shell = if shards.Visible then true else nil :: any
	end
	if not shards.Visible then
		return
	end
	shards.CF = egg.CF
	shards.Add = egg.Add
	shards.Scale = egg.Scale
	shards.AddScale = egg.AddScale
	shards.Alpha = egg.Alpha
	shards.Tint = egg.Tint
	shards.TintAmount = if broken then 0 else egg.TintAmount
	local elapsed = if broken then self.Tl.Time - broken.At else 0
	for _, shard in self._shardDirs do
		local loose = math.clamp((self.Crack - shard.Rank * 0.7) / 0.3, 0, 1) * self.Crack
		local push = 0.05 * loose + 0.19 * loose * loose
		local move = shard.Dir * push
		local turn = math.rad(7) * loose * loose
		if broken then
			local speed = (15 + 9 * (1 - shard.Rank)) * broken.Power
			local travelled = (1 - math.exp(-2.2 * elapsed)) / 2.2
			move += (shard.Dir + Vector3.new(0, broken.Up, 0)) * speed * travelled
			move -= Vector3.new(0, 14 * elapsed * elapsed, 0)
			turn += elapsed * 9 * broken.Power
			local left = math.clamp((broken.Life - elapsed) / (broken.Life * 0.4), 0, 1)
			local place = egg.CF.Position + shard.Dir + move
			-- Big at first, so the first pictures of the burst are full of shell
			local big = 1 + 0.25 * math.clamp(1 - elapsed / 0.3, 0, 1)
			shards.PartScale[shard.Name] = Vector3.one
				* math.max(left * big * self:LensRoom(place), 0.001)
		end
		shards.Pose[shard.Name] = CFrame.new(move) * CFrame.fromAxisAngle(shard.Spin, turn)
	end
	if broken then
		-- The ball of light of HatchEffects.Blast takes its place
		local swell = math.clamp(elapsed / 0.05, 0, 1)
		shards.PartScale.core = Vector3.one * (1 + 0.35 * swell)
		if swell >= 1 then
			shards.Hidden.core = true
		end
	end
end

-- ------------------------------------------------------------------ frame

-- With reduced motion nothing enormous sweeps through the picture: it turns pale while it moves fast, however the show
-- moves it, and is solid again when it is slow
function HatchContext._calmGiants(self: Context, dt: number, isSeeking: boolean)
	local eye = self._eye
	-- After a cut of the camera everything is somewhere else
	local isCut = (eye - self._lastEye).Magnitude > 0.5
	self._lastEye = eye
	local quick = 1 - math.exp(-10 * dt)
	for _, puppet in self._puppets do
		local size = puppet.Def.Size * puppet.Scale
		if
			not puppet.Visible
			or math.max(size.X, size.Y, size.Z) < GIANT_SIZE
			or self.World:IsLandOrSky(puppet)
		then
			self._giants[puppet] = nil
			puppet.Fade = 0
			continue
		end
		local way = resolvePlace(puppet).Position - eye
		local far = math.max(way.Magnitude, 1)
		local now = { Way = way / far, Wide = size.Magnitude / far }
		local last = self._giants[puppet]
		self._giants[puppet] = now
		if isSeeking then
			puppet.Fade = 0
		elseif not last then
			puppet.Fade = GIANT_FADE
		elseif not isCut and dt > 1e-4 then
			local speed = ((now.Way - last.Way).Magnitude + math.abs(now.Wide - last.Wide) / 2) / dt
			local wanted = GIANT_FADE
				* math.clamp((speed - GIANT_SLOW) / (GIANT_FAST - GIANT_SLOW), 0, 1)
			local fade = puppet.Fade + (wanted - puppet.Fade) * quick
			puppet.Fade = if fade < 0.01 then 0 else fade
		end
	end
end

function HatchContext.Step(self: Context, time: number, dt: number, isSeeking: boolean)
	self.IsSeeking, self.Dt = isSeeking, dt
	for _, puppet in self._puppets do
		puppet.Add = CFrame.identity
		puppet.AddScale = Vector3.one
	end
	self.Cam:ResetExtra()
	self._eye = self.Cam:Evaluate(time).Position
	self.Tl:Step(time, dt, isSeeking)
	self.World:Update(time)
	if self._actor then
		self._actor:Update(time)
	end
	for _, late in self._late do
		if time >= late.From and time < late.To then
			late.Run(time - late.From)
		end
	end
	self:_poseCracks()
	self:_poseShards()
	if self.Reduced then
		self:_calmGiants(dt, isSeeking)
	end
	local light = self._eggLight
	if light then
		light.CF = resolvePlace(self.Egg)
		light.Color = self.CoreColor
		light.Range = EGG_LIGHT_RANGE
		light.Power = if self.IsBroken then 0 else self.Crack * 2.4
		local blast = self._blast
		local share = if blast then (time - blast.At) / blast.Seconds else -1
		if blast and share >= 0 and share < 1 and not isSeeking then
			-- In front of the egg, so that the sides the viewer sees are lit
			light.CF *= CFrame.new(0, 1.5, -2)
			light.Color, light.Range = blast.Color, blast.Range
			light.Power = blast.Power * (1 - share) ^ 2
		end
	end
	self.Sun.Dim = math.max(self.Dim, self.Shade)
	self:Draw()
	self.IsSeeking = false
end

function HatchContext.Draw(self: Context)
	local backend = self.Backend
	local shards = self._shards
	for _, puppet in self._puppets do
		HatchPuppet.Solve(puppet, self._scratch, self.Sun.Dim)
		if puppet == shards then
			-- The core takes the colour of the light inside the egg
			for i, mesh in puppet.Def.Meshes do
				if mesh.Part == "core" then
					puppet.OutColor[i] = self.CoreColor
				end
			end
		end
		backend.Apply(puppet)
	end
	for _, stream in self._streams do
		backend.ApplyStream(stream)
	end
	for _, light in self._lights do
		backend.ApplyLight(light)
	end
	for _, rays in self._rays do
		backend.ApplyRays(rays)
	end
	backend.ApplyLook(self.Look)
	backend.ApplySun(self.Sun)
	local cf, fov = self.Cam:Evaluate(self.Tl.Time)
	backend.Camera(cf, fov)
	backend.Commit()
end

return HatchContext
