--!strict
-- M18: the world of a show: sky, light, a floor of plates that can flip, break and float, and set pieces that grow
-- around the stage. Built from the shared pack "World" (names w_...). A show that never calls World:Start keeps the
-- old stage: its dome from the first frame, no plates, no character.

local HatchEase = require(script.Parent:WaitForChild("HatchEase"))
local HatchPuppet = require(script.Parent:WaitForChild("HatchPuppet"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Puppet = HatchTypes.Puppet
type ModelDef = HatchTypes.ModelDef
type Sun = HatchTypes.Sun

export type Place = CFrame | Vector3 | Puppet | () -> CFrame

export type LightSpec = {
	ClockTime: number?,
	SunPower: number?,
	Ambient: Color3?,
	-- 1 = the light of the game, 0 = the light of the show
	Real: number?,
}

export type StartSpec = {
	-- "Plaza" is the real sky of the game, everything else a dome of the pack
	Sky: string?,
	Ground: (Color3 | { Color3 })?,
	Far: Color3?,
	Glow: Color3?,
	Actor: boolean?,
}

export type SkyHow = {
	Kind: ("Fade" | "Sweep" | "Iris" | "Fall")?,
	-- Iris: a bubble from above, a bubble from the horizon at Angle, or petals that rise all around
	From: ("Top" | "Back" | "Horizon")?,
	-- Degrees around the egg, 0 = straight behind it, 90 = left of the screen
	Angle: number?,
	Light: LightSpec?,
}

export type GroundSpec = {
	At: Place?,
	Color: (Color3 | { Color3 })?,
	Move: ("None" | "Flip" | "Hop" | "Drop")?,
	Height: number?,
	Rest: ("Flat" | "Broken" | "Float" | "Gone")?,
	Power: number?,
	Gap: number?,
	Glow: (Color3 | "None")?,
	Far: (Color3 | "None")?,
	Keep: number?,
}

export type RaiseSpec = {
	Model: string | { string },
	Count: number?,
	Ring: { number }?,
	Arc: { number }?,
	Places: { CFrame }?,
	Scale: { number }?,
	Color: (Color3 | { Color3 })?,
	Amount: number?,
	Glow: Color3?,
	Haze: Color3?,
	Way: ("Grow" | "Rise" | "Fall")?,
	Order: ("Wave" | "Sweep" | "Chance")?,
	Spread: number?,
	Seconds: number?,
	Face: ("Chance" | "Egg" | "Viewer")?,
	Lean: number?,
	Far: boolean?,
}

export type SinkSpec = {
	Way: ("Sink" | "Shrink" | "Fly")?,
	Seconds: number?,
	Spread: number?,
}

type Piece = {
	Puppet: Puppet,
	Home: CFrame,
	Scale: Vector3,
	Late: number,
	-- Chosen by chance, not by the show: may be moved out of the way
	IsLoose: boolean,
	-- The show takes it away again later
	Leaves: boolean,
	-- It has begun to go: from now on it does not come up any more
	IsSinking: boolean,
}
export type Set = { Pieces: { Puppet }, List: { Piece } }

type Plate = {
	Puppet: Puppet,
	Home: Vector3,
	Distance: number,
	-- The change that moves this plate now; an older one lets go of it
	Owner: number,
	Color: Color3,
	Gap: number,
	Rest: CFrame,
	Bob: number,
	Phase: number,
	-- 0 = solid, 1 = gone
	Fade: number,
}

type Gore = { Name: string, Angle: number, Joint: Vector3 }
type Dome = { Puppet: Puppet, Gores: { Gore }, Radius: number }

type Fields = {
	-- One puppet per plate of the floor, in the order of the kit
	Plates: { Puppet },
	Under: Puppet?,
	Far: Puppet?,
	IsOn: boolean,
	_ctx: any,
	_plates: { Plate },
	_domes: { [string]: Dome },
	_sets: { Set },
	-- True as soon as a change of the floor has given the light under it a colour
	_hasGlow: boolean,
	_rims: { Puppet },
	-- While the show is composed: the last sky
	_sky: string,
	_changes: number,
}

local FULL_TURN = math.pi * 2
local UP = Vector3.yAxis
local PLAZA = "Plaza"
local PLAZA_STONE =
	{ Color3.fromRGB(196, 188, 176), Color3.fromRGB(184, 176, 165), Color3.fromRGB(206, 199, 188) }
local PLAZA_GRASS = Color3.fromRGB(104, 186, 92)
local UNDER_HEIGHT = -1.6
local FAR_HEIGHT = -0.12
-- Radius of the next sky beside the old one. Suns, sparks and clouds of a painted sky lie up to 14 % inside it and must
-- not reach the other one. Petals lean far out, so what is behind them is bigger; a part may be 2,048 studs long at most.
local SKY_IN_FRONT, SKY_BEHIND, SKY_AROUND = 0.85, 1.18, 2.2
-- Bright edge of the pieces of a sky that move: how far behind them it lies, and how many studs it is wider
local RIM_BEHIND, RIM_WIDTH = 1.012, 28
local DEFAULT_KEEP = 7
-- Weak phones: the plates beyond this are left out and the land begins under the last ring that stays
local SMALL_GROUND = 40
local SMALL_FAR_SCALE = Vector3.new(0.55, 1, 0.55)
local GONE_DEPTH = 46
-- The egg and the character stand on these plates: they change colour but do not jump
local STILL_RADIUS = 5.5
-- Plates that come back from below: beside and in front of the egg they fade in where they belong, because the camera
-- is there
local FRONT = 4
-- "Flip": how far the plates near the egg and those far away stand up, in degrees
local FLIP_NEAR, FLIP_FAR = 32, 13
-- Nothing may stand between the viewer and the pet
local LANE_WIDTH = 5
local HAZE_NEAR, HAZE_FAR = 16, 150
local HAZE_MOST = 0.78

local HatchWorld = {}
HatchWorld.__index = HatchWorld

export type World = typeof(setmetatable({} :: Fields, HatchWorld))

local function direction(angle: number): Vector3
	local a = math.rad(angle)
	return Vector3.new(math.sin(a), 0, math.cos(a))
end

local function pick(rng: Random, colors: Color3 | { Color3 }): Color3
	if typeof(colors) == "Color3" then
		return colors
	end
	local list = colors :: { Color3 }
	return list[rng:NextInteger(1, #list)]
end

function HatchWorld.New(ctx: any): World
	return setmetatable(
		{
			Plates = {},
			Under = nil,
			Far = nil,
			IsOn = false,
			_ctx = ctx,
			_plates = {},
			_domes = {},
			_sets = {},
			_hasGlow = false,
			_rims = {},
			_sky = "dome",
			_changes = 0,
		} :: Fields,
		HatchWorld
	)
end

-- ------------------------------------------------------------------ beginning

local function addPiece(self: World, name: string, height: number, color: Color3): Puppet?
	local ctx = self._ctx
	if not ctx:FindDef(name) then
		return nil
	end
	local puppet: Puppet = ctx:Prop(name, CFrame.new(0, height, 0))
	puppet.Tint, puppet.TintAmount = color, 1
	return puppet
end

function HatchWorld.Start(self: World, spec: StartSpec?)
	local ctx = self._ctx
	local given: StartSpec = spec or {}
	local sky = given.Sky or PLAZA
	self.IsOn = true
	self._sky = sky
	if ctx.Dome then
		ctx.Dome.Visible = false
	end
	ctx.Sun.Real = if sky == PLAZA then 1 else 0
	if sky ~= PLAZA then
		local dome = self:_dome(sky)
		dome.Puppet.Visible = true
		dome.Puppet.Scale = Vector3.one * (ctx.SkyRadius / dome.Radius)
	end

	local stone: Color3 | { Color3 } = given.Ground or PLAZA_STONE
	local palette = ctx.Palette
	self.Under = addPiece(
		self,
		"w_under",
		UNDER_HEIGHT,
		given.Glow or palette.Main:Lerp(palette.Light, 0.35)
	)
	self.Far = addPiece(self, "w_far", FAR_HEIGHT, given.Far or PLAZA_GRASS)
	local isSmall = ctx.Quality <= 1 and self.Far ~= nil
	if self.Far and isSmall then
		self.Far.Scale = SMALL_FAR_SCALE
	end
	local ground: ModelDef? = ctx:FindDef("w_ground")
	if not ground then
		-- The director then shows the pet and its card without a show
		error("The pack World is not in the place", 2)
	else
		local names: { string } = {}
		for name in ground.Parts do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			local home = ground.Parts[name].Joint
			local distance = Vector3.new(home.X, 0, home.Z).Magnitude
			if isSmall and distance > SMALL_GROUND then
				continue
			end
			local puppet: Puppet = ctx:_add(HatchPuppet.PartDef(ground, name))
			puppet.CF = CFrame.new(home)
			local color = pick(ctx.Rng, stone)
			puppet.Tint, puppet.TintAmount = color, 1
			table.insert(self.Plates, puppet)
			table.insert(self._plates, {
				Puppet = puppet,
				Home = home,
				Distance = distance,
				Owner = 0,
				Color = color,
				Gap = 0,
				Rest = CFrame.identity,
				Bob = 0,
				Phase = ctx.Rng:NextNumber(0, FULL_TURN),
				Fade = 0,
			})
		end
	end
	if given.Actor ~= false then
		ctx:_showActor()
	end
end

-- ------------------------------------------------------------------ sky

function HatchWorld._dome(self: World, name: string): Dome
	local known = self._domes[name]
	if known then
		return known
	end
	local ctx = self._ctx
	local puppet: Puppet
	if name == "dome" and ctx.Dome then
		puppet = ctx.Dome
	else
		if not ctx:FindDef(name) then
			error(`There is no sky "{name}" in the pack`, 3)
		end
		puppet = ctx:Prop(name)
		puppet.Visible = false
	end
	local def = puppet.Def
	local gores: { Gore } = {}
	for _, mesh in def.Meshes do
		if string.match(mesh.Part, "^g%d+$") then
			table.insert(gores, {
				Name = mesh.Part,
				Angle = math.atan2(mesh.Offset.X, mesh.Offset.Z),
				Joint = def.Parts[mesh.Part].Joint,
			})
		end
	end
	local dome: Dome = {
		Puppet = puppet,
		Gores = gores,
		Radius = math.max(def.Size.X, def.Size.Y, def.Size.Z) / 2,
	}
	self._domes[name] = dome
	return dome
end

local function putBack(dome: Dome)
	local puppet = dome.Puppet
	table.clear(puppet.Pose)
	table.clear(puppet.PartAlpha)
	puppet.Alpha = 0
	puppet.CF = CFrame.identity
end

-- Turns a gore around a point that is not its joint
local function around(joint: Vector3, pivot: Vector3, turn: CFrame): CFrame
	return CFrame.new(pivot - joint) * turn * CFrame.new(joint - pivot)
end

-- `closed` 1 = the dome as it is, 0 = all petals lie below the horizon
local function posePetals(dome: Dome, closed: number)
	local open = 1 - closed
	local foot = Vector3.new(0, -dome.Radius, 0)
	for i, gore in dome.Gores do
		local late = (i % 3) * 0.07
		local mine = math.clamp((open - late * closed) * 1.04, 0, 1)
		local axis = UP:Cross(Vector3.new(math.sin(gore.Angle), 0, math.cos(gore.Angle)))
		dome.Puppet.Pose[gore.Name] =
			around(gore.Joint, foot, CFrame.fromAxisAngle(axis, math.rad(64) * mine))
	end
end

-- `away` 0 = in place, 1 = every piece has dropped out of sight (or has not come yet, from above)
local function poseFalling(dome: Dome, away: number, late: { number }, isAbove: boolean)
	for i, gore in dome.Gores do
		local mine = math.clamp((away * 1.5 - late[i] * 0.5), 0, 1)
		local fallen = mine * mine
		local axis = UP:Cross(Vector3.new(math.sin(gore.Angle), 0, math.cos(gore.Angle)))
		local way = if isAbove then 2.2 else -2.2
		dome.Puppet.Pose[gore.Name] = CFrame.new(0, way * dome.Radius * fallen, 0)
			* CFrame.fromAxisAngle(axis, 0.35 * fallen)
	end
end

-- `cover` 0..1: gores rise over the horizon one after the other, away from `angle` to both sides
local function poseSweep(dome: Dome, cover: number, angle: number)
	local SOFT = 0.7
	local foot = Vector3.new(0, -dome.Radius, 0)
	for _, gore in dome.Gores do
		local apart = math.abs((gore.Angle - angle + math.pi) % FULL_TURN - math.pi) / math.pi
		local mine = HatchEase.OutSine(math.clamp((cover * (1 + SOFT) - apart) / SOFT, 0, 1))
		local axis = UP:Cross(Vector3.new(math.sin(gore.Angle), 0, math.cos(gore.Angle)))
		dome.Puppet.Pose[gore.Name] =
			around(gore.Joint, foot, CFrame.fromAxisAngle(axis, math.rad(64) * (1 - mine)))
	end
end

-- `size` 0..1: a bubble that hangs at `way` on the inside of the big sphere and grows until the viewer is in it
local function poseBubble(dome: Dome, size: number, scale: number, way: Vector3)
	dome.Puppet.Scale = Vector3.one * (scale * math.max(size, 0.004))
	dome.Puppet.CF = CFrame.new(way * dome.Radius * scale * (1 - size))
end

function HatchWorld.Light(self: World, from: number, to: number, goal: LightSpec)
	local sun: Sun = self._ctx.Sun
	local start = table.clone(sun)
	self._ctx:State(from, function()
		start = table.clone(sun)
	end)
	self._ctx:Track(from, to, "InOutSine", function(alpha: number)
		if goal.ClockTime then
			sun.ClockTime = start.ClockTime + (goal.ClockTime - start.ClockTime) * alpha
		end
		if goal.SunPower then
			sun.SunPower = start.SunPower + (goal.SunPower - start.SunPower) * alpha
		end
		if goal.Ambient then
			sun.Ambient = start.Ambient:Lerp(goal.Ambient, alpha)
		end
		if goal.Real then
			sun.Real = start.Real + (goal.Real - start.Real) * alpha
		end
	end)
end

function HatchWorld.Sky(self: World, from: number, to: number, name: string, how: SkyHow?)
	local ctx = self._ctx
	local given: SkyHow = how or {}
	local old = if self._sky ~= PLAZA then self:_dome(self._sky) else nil
	local new = if name ~= PLAZA then self:_dome(name) else nil
	local light: LightSpec = table.clone(given.Light or {} :: LightSpec)
	light.Real = if new then 0 else 1
	self:Light(from, to, light)
	if old == new then
		return
	end
	self._sky = name

	local moving = (new or old) :: Dome
	local kind = given.Kind or "Fade"
	if ctx.Reduced or (#moving.Gores == 0 and kind ~= "Iris") then
		kind = "Fade"
	end
	local origin = given.From or "Top"
	if #moving.Gores == 0 and origin == "Horizon" then
		origin = "Top"
	end
	-- Some changes take the old sky away, all others bring the new one in front of it
	local leaves = old ~= nil
		and (new == nil or kind == "Fall" or (kind == "Iris" and origin == "Horizon"))
	local actor = (if leaves then old else new) :: Dome
	-- Every change begins at the same size, whatever the last one left
	local before: number = ctx.SkyRadius
	local after = before
	if new and old then
		after = if not leaves
			then before * SKY_IN_FRONT
			elseif kind == "Fall" then before * SKY_BEHIND
			else before * SKY_AROUND
	end
	local scale = (if leaves then before else after) / actor.Radius
	local angle = math.rad(given.Angle or 0)
	local late: { number } = {}
	for i in actor.Gores do
		late[i] = ctx.Rng:NextNumber()
	end
	-- Pieces with a bright edge look broken off; without one they are flat triangles
	local hasPieces = kind == "Fall" or kind == "Sweep" or (kind == "Iris" and origin == "Horizon")
	local rim: Puppet? = nil
	if hasPieces and ctx.Quality > 1 then
		local made: Puppet = ctx:_add(HatchPuppet.GlowDef(actor.Puppet.Def))
		made.Visible = false
		made.Tint, made.TintAmount = ctx.Palette.Light:Lerp(Color3.new(1, 1, 1), 0.4), 1
		made.Pose = actor.Puppet.Pose
		made.Grow = RIM_WIDTH
		rim = made
		table.insert(ctx.World._rims, made)
	end

	ctx:State(from, function()
		if old then
			old.Puppet.Scale = Vector3.one * (before / old.Radius)
		end
		if new then
			putBack(new)
			new.Puppet.Visible = true
			new.Puppet.Scale = Vector3.one * (after / new.Radius)
		end
	end)
	-- `cover`: how much of the new sky can be seen
	ctx:Track(from, to, "Linear", function(alpha: number)
		local cover = HatchEase.InOutSine(alpha)
		local there = if leaves then 1 - cover else cover
		if kind == "Fade" then
			actor.Puppet.Alpha = 1 - there
		elseif kind == "Sweep" then
			-- A sky that leaves opens at the angle as well
			poseSweep(actor, there, if leaves then angle + math.pi else angle)
		elseif kind == "Fall" then
			poseFalling(actor, if leaves then alpha else 1 - alpha, late, not leaves)
		elseif origin == "Horizon" then
			posePetals(actor, there)
		else
			local way = if origin == "Back"
				then Vector3.new(math.sin(angle), 0.12, math.cos(angle)).Unit
				else Vector3.yAxis
			poseBubble(actor, there, scale, way)
		end
		if rim then
			rim.Visible = alpha < 1
			rim.CF = actor.Puppet.CF
			rim.Scale = actor.Puppet.Scale * RIM_BEHIND
		end
	end)
	ctx:State(to, function()
		if rim then
			rim.Visible = false
		end
		if new then
			putBack(new)
			new.Puppet.Scale = Vector3.one * (after / new.Radius)
		end
		if old then
			old.Puppet.Visible = false
			putBack(old)
		end
	end)
end

-- ------------------------------------------------------------------ floor

local function drawPlate(plate: Plate, extra: CFrame?)
	local puppet = plate.Puppet
	puppet.CF = CFrame.new(plate.Home) * plate.Rest * (extra or CFrame.identity)
	puppet.Scale = Vector3.new(1 - plate.Gap, 1, 1 - plate.Gap)
	puppet.Tint = plate.Color
	puppet.Alpha = plate.Fade
	puppet.Visible = plate.Fade < 1
end

type PlateGoal = {
	Color: Color3?,
	Gap: number?,
	Rest: CFrame?,
	Bob: number?,
	IsGone: boolean,
	Late: number,
}

-- A plate stands up and shows its new face to the viewer. Far ones hardly rise, so the horizon stays free.
local function flip(plate: Plate, wave: number, height: number): CFrame
	local far = math.clamp((plate.Distance - 8) / 26, 0, 1)
	local angle = math.rad(FLIP_NEAR + (FLIP_FAR - FLIP_NEAR) * far) * wave
	local way = Vector3.new(-plate.Home.X, 0, -14 - plate.Home.Z)
	local axis = if way.Magnitude > 0.5 then UP:Cross(way.Unit) else Vector3.xAxis
	local lift = math.sin(angle) * plate.Puppet.Def.Size.X * 0.2 + wave * height * 0.4
	return CFrame.new(0, lift, 0) * CFrame.fromAxisAngle(axis, angle)
end

-- Where a plate is on its way back out of the depth. Never above its place.
local function comeBack(
	plate: Plate,
	start: CFrame,
	goal: CFrame,
	alpha: number,
	isCalm: boolean
): (CFrame, number)
	local eased = HatchEase.OutCubic(alpha)
	if isCalm or plate.Home.Z < FRONT then
		return goal * CFrame.new(0, if isCalm then 0 else -1.2 * (1 - eased), 0), 1 - alpha
	end
	local turn = start.Rotation:Lerp(goal.Rotation, math.min(eased * 1.5, 1))
	return turn + start.Position:Lerp(goal.Position, eased), 0
end

-- Plates between the viewer and the egg never rise: the camera is right above them
local function isInLane(plate: Plate): boolean
	return plate.Home.Z < 0 and math.abs(plate.Home.X) < LANE_WIDTH + plate.Puppet.Def.Size.X / 2
end

local function isUnder(plate: Plate, place: Vector3): boolean
	local size = plate.Puppet.Def.Size
	return math.abs(plate.Home.X - place.X) < size.X / 2 + 0.5
		and math.abs(plate.Home.Z - place.Z) < size.Z / 2 + 0.5
end

local function planRest(
	rng: Random,
	plate: Plate,
	rest: string?,
	power: number,
	keep: number
): (CFrame, number)
	-- The same numbers of chance in every case, so a changed spec does not shuffle the rest of the show
	local a, b, c = rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber()
	if plate.Distance < keep then
		return CFrame.identity, 0
	end
	local isLow = isInLane(plate)
	local reach = math.clamp((plate.Distance - keep) / 26, 0.25, 1)
	if rest == "Broken" then
		local height = (c * 1.7 - 0.8) * power * reach
		local tilt = math.rad(9) * power
		if isLow then
			height, tilt = -math.abs(height), tilt * 0.3
		end
		return CFrame.new(0, height, 0) * CFrame.Angles(a * tilt, 0, b * tilt), 0
	elseif rest == "Float" then
		local height = (0.4 + 4.6 * c) * power * reach
		if isLow then
			height = -height * 0.6
		end
		local tilt = math.rad(8) * power
		return CFrame.new(0, height, 0) * CFrame.Angles(a * tilt, b * 0.2, b * tilt),
			0.3 * power * reach
	elseif rest == "Gone" then
		return CFrame.new(a * 3, -GONE_DEPTH, b * 3) * CFrame.Angles(a * 1.4, 0, b * 1.4), 0
	end
	return CFrame.identity, 0
end

function HatchWorld.Ground(self: World, from: number, to: number, spec: GroundSpec)
	local ctx = self._ctx
	self._changes += 1
	local id = self._changes
	local isCalm = ctx.Reduced == true
	local rest = spec.Rest
	local move = spec.Move or "None"
	if isCalm then
		-- Reduced motion: the floor changes its colour and nothing else
		move = "None"
		rest = if rest == "Gone" then "Gone" else "Flat"
	end
	local keep = spec.Keep or DEFAULT_KEEP
	local seconds = math.max(to - from, 0.05)
	local each = math.min(math.clamp(seconds * 0.5, 0.25, 0.9), seconds)
	local height = spec.Height or 1.2
	local goals: { PlateGoal } = {}
	local starts: { { Color: Color3, Gap: number, Rest: CFrame, WasGone: boolean } } = {}
	local isDone: { boolean } = {}
	for i, plate in self._plates do
		local place, bob = planRest(ctx.Rng, plate, rest, spec.Power or 1, keep)
		goals[i] = {
			Color = if spec.Color then pick(ctx.Rng, spec.Color) else nil,
			Gap = if isCalm then nil else spec.Gap,
			Rest = if rest then place else nil,
			Bob = if rest then bob else nil,
			IsGone = rest == "Gone" and plate.Distance >= keep,
			Late = 0,
		}
	end

	local origin = Vector3.zero
	ctx:State(from, function()
		origin = ctx.PlaceOf(spec.At or Vector3.zero).Position
		-- The plate on which the character stands at the end stays, like those near the egg
		local stand: CFrame? = if ctx.Actor and not ctx.OwnActor then ctx.ActorEnd else nil
		local far = 1
		for i, plate in self._plates do
			local apart = plate.Home - origin
			if stand and goals[i].Rest and isUnder(plate, stand.Position) then
				goals[i].Rest, goals[i].Bob, goals[i].IsGone = CFrame.identity, 0, false
			end
			goals[i].Late = Vector3.new(apart.X, 0, apart.Z).Magnitude
			far = math.max(far, goals[i].Late)
		end
		for _, goal in goals do
			goal.Late = goal.Late / far * (seconds - each)
		end
		table.clear(starts)
	end)
	ctx:Track(from, to, "Linear", function(_, elapsed: number)
		for i, plate in self._plates do
			local goal = goals[i]
			local alpha = math.clamp((elapsed - goal.Late) / each, 0, 1)
			if alpha <= 0 or plate.Owner > id or isDone[i] then
				continue
			end
			local start = starts[i]
			if not start then
				start = {
					Color = plate.Color,
					Gap = plate.Gap,
					Rest = plate.Rest,
					WasGone = plate.Fade >= 1,
				}
				starts[i] = start
				plate.Owner = id
			end
			isDone[i] = alpha >= 1
			local eased = HatchEase.InOutSine(alpha)
			local extra: CFrame? = nil
			local wave = math.sin(alpha * math.pi)
			if plate.Distance < STILL_RADIUS or start.WasGone then
				extra = nil
			elseif move ~= "None" and isInLane(plate) then
				extra = CFrame.new(0, -wave * 0.5, 0)
			elseif move == "Flip" then
				extra = flip(plate, wave, height)
			elseif move == "Hop" then
				extra = CFrame.new(0, wave * height, 0)
			elseif move == "Drop" then
				extra = CFrame.new(0, -wave * height, 0)
			end
			if goal.Color then
				plate.Color = start.Color:Lerp(
					goal.Color,
					if start.WasGone then 1 else math.clamp(alpha * 1.6, 0, 1)
				)
			end
			if goal.Gap then
				plate.Gap = start.Gap + (goal.Gap - start.Gap) * eased
			end
			if goal.Rest then
				if goal.IsGone then
					if isCalm and alpha < 1 then
						plate.Fade = math.max(plate.Fade, alpha)
					else
						plate.Rest = start.Rest:Lerp(goal.Rest, alpha * alpha)
						plate.Fade = if alpha >= 1 then 1 else plate.Fade
					end
				elseif start.WasGone then
					plate.Rest, plate.Fade = comeBack(plate, start.Rest, goal.Rest, alpha, isCalm)
				else
					plate.Rest = start.Rest:Lerp(goal.Rest, HatchEase.OutBack(alpha))
				end
				plate.Bob = (goal.Bob or 0) * eased
			end
			drawPlate(plate, if alpha < 1 then extra else nil)
		end
	end)

	local under, far = self.Under, self.Far
	-- Without a floor there is nothing below and around, unless the show gives it a colour
	local empty: "None"? = if rest == "Gone" then "None" else nil
	local glow, land = spec.Glow or empty, spec.Far or empty
	if under and glow then
		if typeof(glow) == "Color3" and not self._hasGlow then
			-- Nobody has seen the light so far: it has the colour of the show in the first gap
			self._hasGlow = true
			self:_recolor(under, from, from, glow)
		else
			self:_recolor(under, from, to, glow)
		end
	end
	if spec.Gap or rest then
		self._hasGlow = true
	end
	if far and land then
		self:_recolor(far, from, to, land)
	end
end

-- Colour of a flat piece, or "None" to let it fade away
function HatchWorld._recolor(
	self: World,
	puppet: Puppet,
	from: number,
	to: number,
	goal: Color3 | "None"
)
	local ctx = self._ctx
	local color, alpha = puppet.Tint, puppet.Alpha
	ctx:State(from, function()
		color, alpha = puppet.Tint, puppet.Alpha
	end)
	ctx:Track(from, to, "InOutSine", function(share: number)
		if typeof(goal) == "Color3" then
			puppet.Tint = color:Lerp(goal, share)
			puppet.Alpha = alpha * (1 - share)
		else
			puppet.Alpha = alpha + (1 - alpha) * share
		end
	end)
end

-- True for skies and the floor: they are always around the viewer
function HatchWorld.IsLandOrSky(self: World, puppet: Puppet): boolean
	if puppet == self.Under or puppet == self.Far or puppet == self._ctx.Dome then
		return true
	end
	for _, dome in self._domes do
		if dome.Puppet == puppet then
			return true
		end
	end
	return false
end

-- Plates that hang in the air go up and down a little. Called every frame after the timeline.
function HatchWorld.Update(self: World, time: number)
	local calm = 1 - self._ctx.Dim
	for _, plate in self._plates do
		if plate.Bob > 0.01 then
			plate.Puppet.Add =
				CFrame.new(0, math.sin(time * 1.15 + plate.Phase) * plate.Bob * calm, 0)
		end
	end
end

-- ------------------------------------------------------------------ set pieces

function HatchWorld.Raise(self: World, at: number, spec: RaiseSpec): Set
	local ctx = self._ctx
	local rng: Random = ctx.Rng
	local set: Set = { Pieces = {}, List = {} }
	local models: { string } = if typeof(spec.Model) == "string"
		then { spec.Model }
		else spec.Model :: { string }
	local places = spec.Places
	local count = if places then #places else (spec.Count or 8)
	local arc = spec.Arc or { -110, 110 }
	local ring = spec.Ring or { 16, 40 }
	local near, reach = ring[1], ring[2] or ring[1]
	if ctx.Quality <= 1 then
		if spec.Far then
			return set
		elseif not places then
			count = math.ceil(count / 2)
		end
	end
	local range = spec.Scale or { 1, 1.8 }
	local seconds = spec.Seconds or 0.45
	local spread = spec.Spread or 0.6
	local way = if ctx.Reduced then "Grow" else (spec.Way or "Grow")
	for i = 1, count do
		local place: Vector3
		local yaw = rng:NextNumber(0, FULL_TURN)
		local home: CFrame
		if places then
			home = places[i]
			place = home.Position
		else
			-- Every second piece stands in the front half of the ring: near and far ones cover each other
			local share = (i - 0.5 + rng:NextNumber(-0.35, 0.35)) / count
			local depth = if i % 2 == 0 then rng:NextNumber(0, 0.45) else rng:NextNumber(0.45, 1)
			local distance = near + (reach - near) * depth
			place = direction(arc[1] + (arc[2] - arc[1]) * share) * distance
			if place.Z < 0 and math.abs(place.X) < LANE_WIDTH + 2 then
				place =
					Vector3.new(if place.X < 0 then -LANE_WIDTH - 2 else LANE_WIDTH + 2, 0, place.Z)
			end
			if spec.Face == "Egg" then
				yaw = math.atan2(place.X, place.Z)
			elseif spec.Face == "Viewer" then
				yaw = rng:NextNumber(-0.25, 0.25)
			end
			local lean = math.rad(spec.Lean or 0)
			home = CFrame.new(place)
				* CFrame.Angles(0, yaw, 0)
				* CFrame.Angles(rng:NextNumber(-lean, lean), 0, rng:NextNumber(-lean, lean))
		end
		local puppet: Puppet = ctx:Prop(models[(i - 1) % #models + 1], home)
		puppet.Visible = false
		puppet.KeepGlow = true
		puppet.GlowTint = spec.Glow
		local tint = if spec.Color then pick(rng, spec.Color) else nil
		local amount = if tint then (spec.Amount or 0.85) else 0
		local away = Vector3.new(place.X, 0, place.Z).Magnitude
		if spec.Haze then
			local share = math.clamp((away - HAZE_NEAR) / (HAZE_FAR - HAZE_NEAR), 0, 1) ^ 0.7
				* HAZE_MOST
			tint = if tint then tint:Lerp(spec.Haze, share) else spec.Haze
			amount += (1 - amount) * share
		end
		puppet.Tint, puppet.TintAmount = tint or Color3.new(1, 1, 1), amount
		local late: number = rng:NextNumber()
		if spec.Order == "Sweep" then
			late = (i - 1) / math.max(count - 1, 1)
		elseif spec.Order ~= "Chance" then
			late = math.clamp((away - near) / math.max(reach - near, 1), 0, 1)
		end
		table.insert(set.Pieces, puppet)
		table.insert(set.List, {
			Puppet = puppet,
			Home = home,
			Scale = Vector3.one
				* rng:NextNumber(range[1], math.max(range[2] or range[1], range[1])),
			Late = late,
			IsLoose = places == nil,
			Leaves = false,
			IsSinking = false,
		})
	end
	table.insert(self._sets, set)

	for _, piece in set.List do
		local puppet = piece.Puppet
		local start = at + piece.Late * spread
		local tall = puppet.Def.Size.Y * piece.Scale.Y
		ctx:Track(start, start + seconds, "Linear", function(alpha: number)
			if piece.IsSinking then
				return
			end
			puppet.Visible = true
			puppet.CF, puppet.Scale = piece.Home, piece.Scale
			if alpha >= 1 then
				return
			elseif way == "Rise" then
				puppet.CF = piece.Home
					* CFrame.new(0, -(tall + 0.5) * (1 - HatchEase.OutBack(alpha)), 0)
			elseif way == "Fall" then
				local left = 1 - math.min(alpha / 0.7, 1) ^ 2
				local squash = if alpha > 0.7
					then math.sin((alpha - 0.7) / 0.3 * math.pi) * 0.14
					else 0
				puppet.CF = CFrame.new(0, 60 * left, 0) * piece.Home
				puppet.Scale = piece.Scale
					* Vector3.new(1 + squash * 0.6, 1 - squash, 1 + squash * 0.6)
			else
				local grown = math.max(HatchEase.OutBack(alpha), 0.02)
				puppet.Scale = piece.Scale
					* Vector3.new(0.4 + 0.6 * grown, grown, 0.4 + 0.6 * grown)
			end
		end)
	end
	return set
end

-- Moves pieces of the land aside that would hide `goal` from `eye` at the end of the show
function HatchWorld.ClearSight(self: World, eye: Vector3, goal: Vector3)
	local line = Vector3.new(goal.X - eye.X, 0, goal.Z - eye.Z)
	local long = line.Magnitude
	if long < 1 then
		return
	end
	local way = line / long
	local side = Vector3.new(way.Z, 0, -way.X)
	for _, set in self._sets do
		for _, piece in set.List do
			if not piece.IsLoose or piece.Leaves then
				continue
			end
			local size = piece.Puppet.Def.Size * piece.Scale
			local room = math.max(size.X, size.Z) * 0.45 + 2
			local place = piece.Home.Position - eye
			local along, apart = place:Dot(way), place:Dot(side)
			if along > 0 and along < long + room and math.abs(apart) < room then
				-- Outwards: behind the pet it would only be in the way again
				local out = if goal.X >= 0 then room else -room
				piece.Home = piece.Home + side * (out - apart)
			end
		end
	end
end

function HatchWorld.Sink(self: World, at: number, set: Set, spec: SinkSpec?)
	local ctx = self._ctx
	local given: SinkSpec = spec or {}
	local seconds = given.Seconds or 0.4
	local spread = given.Spread or 0.4
	local way = if ctx.Reduced then "Shrink" else (given.Way or "Sink")
	for _, piece in set.List do
		local puppet = piece.Puppet
		local start = at + (1 - piece.Late) * spread
		local tall = puppet.Def.Size.Y * piece.Scale.Y
		local axis = Vector3.new(0.4, 1, 0.3).Unit
		piece.Leaves = true
		ctx:Track(start, start + seconds, "Linear", function(alpha: number)
			piece.IsSinking = true
			local gone = alpha * alpha
			if way == "Sink" then
				puppet.CF = piece.Home * CFrame.new(0, -(tall + 1) * gone, 0)
			elseif way == "Fly" then
				puppet.CF = CFrame.new(0, 70 * gone, 0)
					* piece.Home
					* CFrame.fromAxisAngle(axis, 2.4 * gone)
				puppet.Scale = piece.Scale * (1 - 0.8 * gone)
			else
				puppet.Scale = piece.Scale * math.max(1 - gone, 0.01)
			end
			if alpha >= 1 then
				puppet.Visible = false
			end
		end)
	end
end

return HatchWorld
