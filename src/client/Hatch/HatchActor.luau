--!strict
-- M18: the player's character in a show: poses, walking and looking. Works on any puppet whose parts have the R15 names
-- (the real avatar in the game, w_dummy in the preview) and turns the joints only, so every body shape works.
-- He faces -Z like every model; his right side is +X of the model.

local HatchEase = require(script.Parent:WaitForChild("HatchEase"))
local HatchPuppet = require(script.Parent:WaitForChild("HatchPuppet"))
local HatchTypes = require(script.Parent:WaitForChild("HatchTypes"))

type Puppet = HatchTypes.Puppet

export type PoseName =
	"Stand"
	| "LookUp"
	| "StepBack"
	| "Brace"
	| "CoverEyes"
	| "Reach"
	| "RaiseArms"
	| "Crouch"
	| "Jump"
	| "Fall"
	| "Land"
	| "Point"
	| "Cheer"
	| "Sit"
export type OwnPose = { [string]: CFrame }
export type Pose = PoseName | OwnPose
export type MoveHow = "Walk" | "Hop" | "Slide" | "Fly"

type Degrees = { [string]: { number } }
type Live = (t: number, out: { [string]: CFrame }) -> number
type PoseDef = {
	Turn: { [string]: CFrame },
	-- Stands on the lowest point of the body; a pose in the air keeps its height
	IsGrounded: boolean,
	-- Movement on top of the pose while it is held; returns extra height
	Live: Live?,
	-- Steps this far backwards when the pose begins
	Back: number,
}
type Walk = { Phase: number, Weight: number, Way: number }
-- A walk, hop or flight that has begun, with the place where he is after a share of it
type Step = { From: number, Seconds: number, Place: (share: number) -> CFrame }

type Fields = {
	Puppet: Puppet,
	-- True when the show has a character on the stage
	IsOn: boolean,
	_ctx: any,
	_base: { [string]: CFrame },
	_from: { [string]: CFrame },
	_pose: PoseDef,
	_last: PoseDef,
	_blend: number,
	_since: number,
	-- `Sight` 0 = what he looked at is gone, so his head goes back into the pose
	_look: { Weight: number, At: (() -> CFrame?)?, Yaw: number, Pitch: number, Sight: number },
	_step: Step?,
	_walk: Walk,
	_lift: number,
	_live: { [string]: CFrame },
	_scratch: { [string]: CFrame },
	_soles: { { Part: string, Point: Vector3 } },
}

local PARTS = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}
local STRIDE = 2.6
local REST = CFrame.identity
local MAX_YAW, MAX_PITCH = math.rad(82), math.rad(36)

local sin, abs, rad = math.sin, math.abs, math.rad

local function turn(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(0, rad(y or 0), 0)
		* CFrame.Angles(0, 0, rad(z or 0))
		* CFrame.Angles(rad(x), 0, 0)
end

local function pose(
	degrees: Degrees,
	options: { Air: boolean?, Live: Live?, Back: number? }?
): PoseDef
	local given: any = options or {}
	local turns: { [string]: CFrame } = {}
	for part, d in degrees do
		turns[part] = turn(d[1], d[2], d[3])
	end
	return { Turn = turns, IsGrounded = not given.Air, Live = given.Live, Back = given.Back or 0 }
end

-- X: + swings an arm or a leg forward and tips a head or a torso back. Z: + leads the right side away from the body and
-- the left side towards it. Elbows bend with +X, knees with -X.
local POSES: { [string]: PoseDef } = {
	Stand = pose({
		UpperTorso = { 0, 0, 0 },
		RightUpperArm = { 4, 0, 7 },
		LeftUpperArm = { 4, 0, -7 },
		RightLowerArm = { 12 },
		LeftLowerArm = { 12 },
		RightUpperLeg = { 0, -4, 4 },
		LeftUpperLeg = { 0, 4, -4 },
		RightFoot = { 0, 0, -4 },
		LeftFoot = { 0, 0, 4 },
	}),
	LookUp = pose({
		LowerTorso = { 4 },
		UpperTorso = { 9 },
		Head = { 20 },
		RightUpperArm = { -10, 0, 13 },
		LeftUpperArm = { -10, 0, -13 },
		RightLowerArm = { 18 },
		LeftLowerArm = { 18 },
		RightUpperLeg = { -8, 0, 5 },
		LeftUpperLeg = { 2, 0, -5 },
		RightLowerLeg = { -4 },
	}),
	StepBack = pose({
		LowerTorso = { 9 },
		UpperTorso = { 7 },
		Head = { -4 },
		RightUpperArm = { 52, 0, 24 },
		LeftUpperArm = { 62, 0, -26 },
		RightLowerArm = { 58 },
		LeftLowerArm = { 48 },
		RightHand = { 28 },
		LeftHand = { 28 },
		RightUpperLeg = { -36, 0, 4 },
		RightLowerLeg = { -12 },
		RightFoot = { 22 },
		LeftUpperLeg = { 16, 0, -4 },
		LeftLowerLeg = { -30 },
	}, { Back = 1.5 }),
	Brace = pose({
		LowerTorso = { -16 },
		UpperTorso = { -14 },
		Head = { 14 },
		RightUpperArm = { 78, 0, -16 },
		LeftUpperArm = { 70, 0, 14 },
		RightLowerArm = { 78, 0, -30 },
		LeftLowerArm = { 84, 0, 26 },
		RightUpperLeg = { -26, 0, 8 },
		RightLowerLeg = { -8 },
		RightFoot = { 40 },
		LeftUpperLeg = { 58, 0, -7 },
		LeftLowerLeg = { -54 },
		LeftFoot = { 10 },
	}, {
		Live = function(t, out)
			out.UpperTorso = CFrame.Angles(rad(1.2) * sin(t * 11), 0, rad(1.6) * sin(t * 7.3))
			out.Head = CFrame.Angles(rad(1.5) * sin(t * 9.1), 0, 0)
			return 0
		end,
	}),
	CoverEyes = pose({
		LowerTorso = { 6 },
		UpperTorso = { 6, 14 },
		Head = { -14, 10 },
		RightUpperArm = { 98, 0, -14 },
		RightLowerArm = { 62, 0, -64 },
		LeftUpperArm = { 38, 0, -22 },
		LeftLowerArm = { 66 },
		LeftHand = { 24 },
		RightUpperLeg = { -20, 0, 4 },
		RightLowerLeg = { -10 },
		LeftUpperLeg = { 12, 0, -4 },
		LeftLowerLeg = { -18 },
	}),
	Reach = pose({
		LowerTorso = { -7 },
		UpperTorso = { -8, 16 },
		Head = { 10, -10 },
		RightUpperArm = { 96, 0, -4 },
		RightLowerArm = { 6 },
		RightHand = { 12 },
		LeftUpperArm = { -14, 0, -14 },
		LeftLowerArm = { 26 },
		RightUpperLeg = { -16, 0, 3 },
		LeftUpperLeg = { 24, 0, -3 },
		LeftLowerLeg = { -22 },
	}, {
		Live = function(t, out)
			out.RightLowerArm = CFrame.Angles(rad(3) * sin(t * 2.4), rad(3) * sin(t * 1.9), 0)
			return 0
		end,
	}),
	RaiseArms = pose({
		LowerTorso = { 5 },
		UpperTorso = { 10 },
		Head = { 22 },
		RightUpperArm = { 160, 0, 26 },
		LeftUpperArm = { 160, 0, -26 },
		RightLowerArm = { 14 },
		LeftLowerArm = { 14 },
		RightHand = { -18 },
		LeftHand = { -18 },
		RightUpperLeg = { -4, 0, 9 },
		LeftUpperLeg = { -4, 0, -9 },
		RightFoot = { 0, 0, -8 },
		LeftFoot = { 0, 0, 8 },
	}, {
		Live = function(t, out)
			out.RightUpperArm = CFrame.Angles(rad(2.5) * sin(t * 2.1), 0, rad(2) * sin(t * 1.7))
			out.LeftUpperArm =
				CFrame.Angles(rad(2.5) * sin(t * 2.1 + 0.8), 0, -rad(2) * sin(t * 1.7))
			return 0
		end,
	}),
	Crouch = pose({
		LowerTorso = { -24 },
		UpperTorso = { -20 },
		Head = { 24 },
		RightUpperArm = { 42, 0, 10 },
		LeftUpperArm = { 58, 0, -10 },
		RightLowerArm = { 62 },
		LeftLowerArm = { 50 },
		RightUpperLeg = { 92, 0, 10 },
		LeftUpperLeg = { 112, 0, -10 },
		RightLowerLeg = { -128 },
		LeftLowerLeg = { -112 },
		RightFoot = { 40 },
		LeftFoot = { 24 },
	}),
	Jump = pose({
		LowerTorso = { 4 },
		UpperTorso = { 8 },
		Head = { 14 },
		RightUpperArm = { 152, 0, 16 },
		LeftUpperArm = { 128, 0, -24 },
		RightLowerArm = { 18 },
		LeftLowerArm = { 30 },
		RightUpperLeg = { -14, 0, 5 },
		RightLowerLeg = { -46 },
		LeftUpperLeg = { 48, 0, -5 },
		LeftLowerLeg = { -78 },
		RightFoot = { -22 },
		LeftFoot = { -18 },
	}, {
		Air = true,
		Live = function(t)
			-- One jump of 0.75 s; afterwards he is on the ground again and should get another pose
			local share = math.clamp(t / 0.75, 0, 1)
			return 12.5 * share * (1 - share)
		end,
	}),
	Fall = pose({
		LowerTorso = { -58 },
		UpperTorso = { 16 },
		Head = { 34 },
		RightUpperArm = { 128, 0, 46 },
		LeftUpperArm = { 128, 0, -46 },
		RightLowerArm = { 38 },
		LeftLowerArm = { 38 },
		RightUpperLeg = { -14, 0, 14 },
		LeftUpperLeg = { -8, 0, -14 },
		RightLowerLeg = { -52 },
		LeftLowerLeg = { -40 },
		RightFoot = { -24 },
		LeftFoot = { -24 },
	}, {
		Air = true,
		Live = function(t, out)
			out.RightUpperArm = CFrame.Angles(rad(13) * sin(t * 9), 0, rad(10) * sin(t * 7.4))
			out.LeftUpperArm =
				CFrame.Angles(rad(13) * sin(t * 9 + 2.2), 0, rad(10) * sin(t * 7.4 + 1))
			out.RightUpperLeg = CFrame.Angles(rad(12) * sin(t * 6.4), 0, 0)
			out.LeftUpperLeg = CFrame.Angles(rad(12) * sin(t * 6.4 + 2.6), 0, 0)
			out.LowerTorso = CFrame.Angles(0, 0, rad(7) * sin(t * 3.1))
			return 0
		end,
	}),
	Land = pose({
		LowerTorso = { -26 },
		UpperTorso = { -18, -12 },
		Head = { 24, 10 },
		RightUpperArm = { 74, 0, 6 },
		RightLowerArm = { 6 },
		LeftUpperArm = { -52, 0, -34 },
		LeftLowerArm = { 24 },
		LeftUpperLeg = { 116, 0, -8 },
		LeftLowerLeg = { -92 },
		LeftFoot = { 6 },
		RightUpperLeg = { 26, 0, 12 },
		RightLowerLeg = { -112 },
		RightFoot = { -8 },
	}),
	Point = pose({
		LowerTorso = { 2, 8 },
		UpperTorso = { 2, 12 },
		Head = { 4, -14 },
		RightUpperArm = { 98, 0, 4 },
		RightLowerArm = { 2 },
		LeftUpperArm = { -22, 0, -38 },
		LeftLowerArm = { 84, 0, 34 },
		RightUpperLeg = { -8, 0, 5 },
		LeftUpperLeg = { 10, 0, -5 },
		LeftLowerLeg = { -10 },
	}),
	Cheer = pose({
		LowerTorso = { 2 },
		UpperTorso = { 6 },
		Head = { 12 },
		RightUpperArm = { 156, 0, 24 },
		LeftUpperArm = { 156, 0, -24 },
		RightLowerArm = { 34 },
		LeftLowerArm = { 34 },
		RightUpperLeg = { 2, 0, 8 },
		LeftUpperLeg = { 2, 0, -8 },
		RightLowerLeg = { -6 },
		LeftLowerLeg = { -6 },
		RightFoot = { 4, 0, -7 },
		LeftFoot = { 4, 0, 7 },
	}, {
		Live = function(t, out)
			-- Two hops, then a rest: endless jumping looks like a machine
			local beat = t % 2.6
			local isHopping = beat < 1.3
			local hop = if isHopping then abs(sin(beat / 0.65 * math.pi)) else 0
			local pump = sin(t * 9.6) * (if isHopping then 1 else 0.35)
			out.RightUpperArm = CFrame.Angles(rad(-14) * pump, 0, rad(4) * sin(t * 3.3))
			out.LeftUpperArm = CFrame.Angles(rad(14) * pump, 0, rad(4) * sin(t * 2.9))
			out.RightLowerArm = CFrame.Angles(rad(20) * (1 - pump), 0, 0)
			out.LeftLowerArm = CFrame.Angles(rad(20) * (1 + pump), 0, 0)
			out.RightLowerLeg = CFrame.Angles(rad(-32) * hop, 0, 0)
			out.LeftLowerLeg = CFrame.Angles(rad(-24) * hop, 0, 0)
			out.UpperTorso = CFrame.Angles(0, rad(7) * sin(t * 4.8), rad(3) * sin(t * 2.4))
			return hop * 0.85
		end,
	}),
	Sit = pose({
		LowerTorso = { 8 },
		UpperTorso = { -8 },
		Head = { 6 },
		RightUpperArm = { 34, 0, 8 },
		LeftUpperArm = { 34, 0, -8 },
		RightLowerArm = { 40 },
		LeftLowerArm = { 40 },
		RightUpperLeg = { 96, 0, 12 },
		LeftUpperLeg = { 96, 0, -12 },
		RightLowerLeg = { -56 },
		LeftLowerLeg = { -44 },
		RightFoot = { -10 },
		LeftFoot = { -10 },
	}),
}

local HatchActor = {}
HatchActor.__index = HatchActor

export type Actor = typeof(setmetatable({} :: Fields, HatchActor))

function HatchActor.IsPose(name: string): boolean
	return POSES[name] ~= nil
end

function HatchActor.New(ctx: any, puppet: Puppet): Actor
	local def = puppet.Def
	local soles: { { Part: string, Point: Vector3 } } = {}
	local function addSole(part: string, wide: number, deep: number)
		for _, mesh in def.Meshes do
			if mesh.Part ~= part or mesh.Kind == "extra" then
				continue
			end
			local half = mesh.Size / 2
			for _, z in { -deep, deep } do
				table.insert(soles, {
					Part = part,
					Point = mesh.Offset + Vector3.new(half.X * wide, -half.Y, half.Z * z),
				})
			end
			return
		end
	end
	for _, side in { "Left", "Right" } do
		-- An R6 body has one part per leg
		addSole(side .. (if def.Parts[side .. "Foot"] then "Foot" else "UpperLeg"), 0, 0.9)
		addSole(side .. "Hand", 0, 0)
		local shin = def.Parts[side .. "LowerLeg"]
		if shin then
			-- The knee, for poses that kneel
			table.insert(
				soles,
				{ Part = side .. "LowerLeg", Point = shin.Joint - Vector3.new(0, 0.2, 0.4) }
			)
		end
	end
	addSole("LowerTorso", 0, 0.9)
	puppet.Visible = false
	return setmetatable(
		{
			Puppet = puppet,
			IsOn = false,
			_ctx = ctx,
			_base = {},
			_from = {},
			_pose = POSES.Stand,
			_last = POSES.Stand,
			_blend = 1,
			_since = 0,
			_look = { Weight = 0, At = nil, Yaw = 0, Pitch = 0, Sight = 1 },
			_step = nil,
			_walk = { Phase = 0, Weight = 0, Way = 1 },
			_lift = 0,
			_live = {},
			_scratch = {},
			_soles = soles,
		} :: Fields,
		HatchActor
	)
end

function HatchActor.Show(self: Actor, home: CFrame)
	self.IsOn = true
	self.Puppet.Visible = true
	self.Puppet.CF = home
	for _, part in PARTS do
		self._base[part] = POSES.Stand.Turn[part] or CFrame.identity
	end
end

-- ------------------------------------------------------------------ orders on the timeline

function HatchActor.Act(self: Actor, at: number, wanted: Pose, seconds: number?, ease: string?)
	local ctx = self._ctx
	local goal: PoseDef
	if typeof(wanted) == "string" then
		goal = POSES[wanted]
		if not goal then
			error(`There is no pose "{wanted}"`, 3)
		end
	else
		local own: PoseDef = { Turn = wanted :: OwnPose, IsGrounded = true, Live = nil, Back = 0 }
		goal = own
	end
	ctx:State(at, function()
		for _, part in PARTS do
			self._from[part] = self._base[part]
		end
		self._last, self._pose = self._pose, goal
		self._blend, self._since = 0, at
	end)
	ctx:Track(at, at + (seconds or 0.3), ease or "OutBack", function(alpha: number)
		self._blend = alpha
		for _, part in PARTS do
			self._base[part] = self._from[part]:Lerp(goal.Turn[part] or CFrame.identity, alpha)
		end
	end)
	if goal.Back > 0 then
		self:_move(at, (seconds or 0.3) + 0.1, function(start)
			return start * CFrame.new(0, 0, goal.Back)
		end, "Walk")
	end
end

-- `target` returns nil while there is nothing to look at
function HatchActor.Look(self: Actor, at: number, target: (() -> CFrame?)?, seconds: number?)
	local ctx = self._ctx
	local look = self._look
	local from = 0
	ctx:State(at, function()
		from = look.Weight
		-- A new target is followed from where he looks now, so the head never jumps
		if target then
			look.At = target
		end
	end)
	ctx:Track(at, at + (seconds or 0.3), "InOutSine", function(alpha: number)
		look.Weight = from + ((if target then 1 else 0) - from) * alpha
		if not target and alpha >= 1 then
			look.At = nil
		end
	end)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function HatchActor.Move(
	self: Actor,
	at: number,
	seconds: number,
	to: CFrame | () -> CFrame,
	how: MoveHow?
)
	self:_move(at, seconds, function()
		return if typeof(to) == "function" then to() else to
	end, how)
end

function HatchActor._move(
	self: Actor,
	at: number,
	seconds: number,
	to: (start: CFrame) -> CFrame,
	how: MoveHow?
)
	local ctx = self._ctx
	local puppet = self.Puppet
	local walk = self._walk
	local start, goal, along = CFrame.identity, CFrame.identity, CFrame.identity
	local distance = 0
	local isBackwards = false
	local kind = how or "Walk"
	local length = math.max(seconds, 0.05)
	local function placeAt(alpha: number): CFrame
		local eased = if kind == "Fly"
			then HatchEase.InOutCubic(alpha)
			else HatchEase.InOutSine(alpha)
		local place = start.Position:Lerp(goal.Position, eased)
		if kind == "Hop" then
			local height = math.min(1.4 + distance * 0.28, 4)
			place = start.Position:Lerp(goal.Position, alpha)
				+ Vector3.new(0, 4 * height * alpha * (1 - alpha), 0)
		end
		local facing = start.Rotation:Lerp(goal.Rotation, eased)
		if kind == "Walk" and not isBackwards then
			-- Turns into the way he goes first, and into the wanted direction on the last steps
			facing = start.Rotation:Lerp(along.Rotation, math.clamp(alpha / 0.2, 0, 1)):Lerp(
				goal.Rotation,
				HatchEase.InOutSine(math.clamp((alpha - 0.72) / 0.28, 0, 1))
			)
		end
		return facing + place
	end
	local mine: Step = { From = at, Seconds = length, Place = placeAt }
	ctx:State(at, function()
		-- From where he is at this very moment of a walk that is still going on, also when a skip has finished it already
		local last = self._step
		start = if last and at < last.From + last.Seconds
			then last.Place(math.clamp((at - last.From) / last.Seconds, 0, 1))
			else puppet.CF
		self._step = mine
		goal = to(start)
		local way = flat(goal.Position - start.Position)
		distance = way.Magnitude
		isBackwards = distance < 0.3 or way:Dot(start.LookVector) < 0 and distance < 3
		along = if isBackwards
			then start
			else CFrame.lookAt(Vector3.zero, way).Rotation + start.Position
	end)
	ctx:Track(at, at + length, "Linear", function(alpha: number)
		if self._step ~= mine then
			return
		end
		puppet.CF = placeAt(alpha)
		if kind == "Walk" then
			walk.Phase = HatchEase.InOutSine(alpha) * distance / STRIDE * math.pi
			walk.Way = if isBackwards then -1 else 1
			walk.Weight = math.clamp(math.min(alpha, 1 - alpha) * 7, 0, 1)
				* math.clamp(distance, 0, 1)
		else
			walk.Weight = 0
		end
	end)
end

-- ------------------------------------------------------------------ frame

local function mix(out: { [string]: CFrame }, part: string, more: CFrame)
	out[part] = (out[part] or CFrame.identity) * more
end

-- Called every frame after the timeline: puts pose, life, steps and look together
function HatchActor.Update(self: Actor, time: number)
	local puppet = self.Puppet
	if not self.IsOn or not puppet.Visible or puppet.Alpha >= 1 then
		return
	end
	local ctx = self._ctx
	local posed = puppet.Pose
	table.clear(posed)
	for _, part in PARTS do
		posed[part] = self._base[part]
	end

	-- What the held pose does by itself, blended from the last one
	local lift = 0
	local calm = if ctx.Reduced then 0.4 else 1
	local held = math.clamp(self._blend, 0, 1)
	for index, def in { self._last, self._pose } do
		local weight = (if index == 2 then held else 1 - held) * calm
		local live = def.Live
		if live and weight > 0.01 then
			table.clear(self._live)
			local since = if index == 2 then time - self._since else time
			lift += live(math.max(since, 0), self._live) * weight
			for part, more in self._live do
				mix(posed, part, REST:Lerp(more, weight))
			end
		end
	end

	-- Breathing and a slow shift of the weight from one leg to the other
	local breath = sin(time * 1.9)
	local shift = sin(time * 0.62) * calm
	mix(posed, "UpperTorso", CFrame.Angles(rad(1.3) * breath, 0, rad(-1.6) * shift))
	mix(posed, "LowerTorso", CFrame.new(0.05 * shift, 0, 0) * CFrame.Angles(0, 0, rad(1.7) * shift))
	mix(posed, "RightUpperLeg", CFrame.Angles(0, 0, rad(-1.7) * shift))
	mix(posed, "LeftUpperLeg", CFrame.Angles(0, 0, rad(-1.7) * shift))
	mix(posed, "RightUpperArm", CFrame.Angles(rad(1.4) * breath, 0, rad(1.2) * breath))
	mix(posed, "LeftUpperArm", CFrame.Angles(rad(1.4) * breath, 0, rad(-1.2) * breath))

	local walk = self._walk
	if walk.Weight > 0.01 then
		local w, phase = walk.Weight, walk.Phase
		local swing = sin(phase) * w * walk.Way
		local lead = math.cos(phase)
		mix(posed, "RightUpperLeg", CFrame.Angles(rad(34) * swing, 0, 0))
		mix(posed, "LeftUpperLeg", CFrame.Angles(rad(-34) * swing, 0, 0))
		mix(
			posed,
			"RightLowerLeg",
			CFrame.Angles(rad(-46) * math.max(lead * walk.Way, 0) * w, 0, 0)
		)
		mix(
			posed,
			"LeftLowerLeg",
			CFrame.Angles(rad(-46) * math.max(-lead * walk.Way, 0) * w, 0, 0)
		)
		mix(posed, "RightUpperArm", CFrame.Angles(rad(-28) * swing, 0, 0))
		mix(posed, "LeftUpperArm", CFrame.Angles(rad(28) * swing, 0, 0))
		mix(posed, "UpperTorso", CFrame.Angles(rad(-4) * w, rad(6) * swing, 0))
	end

	self:_lookAt()

	-- Feet on the ground: the lowest point of the body decides how low he goes
	local grounded = (if self._last.IsGrounded then 1 - held else 0)
		+ (if self._pose.IsGrounded then held else 0)
	local low = math.huge
	table.clear(self._scratch)
	for _, sole in self._soles do
		local frame = HatchPuppet.PartFrame(puppet, sole.Part, self._scratch)
		low = math.min(low, (frame * sole.Point).Y)
	end
	if low == math.huge then
		low = 0
	end
	puppet.Add = CFrame.new(0, -low * grounded * puppet.Scale.Y + lift, 0) * puppet.Add
end

-- Turns chest and head towards the point he looks at, as far as a neck can turn
function HatchActor._lookAt(self: Actor)
	local look = self._look
	local puppet = self.Puppet
	if look.Weight < 0.01 or not look.At then
		return
	end
	local neck = puppet.Def.Parts.Head
	if not neck then
		return
	end
	local seen = (look.At :: () -> CFrame?)()
	local quick = if self._ctx.IsSeeking then 1 else 1 - math.exp(-9 * self._ctx.Dt)
	look.Sight += ((if seen then 1 else 0) - look.Sight) * quick
	if not seen then
		self:_turnHead()
		return
	end
	local target = seen.Position
	table.clear(self._scratch)
	-- Seen from the chest, so a lean of the body is not added to the turn of the neck
	local chest = HatchPuppet.PartFrame(puppet, "UpperTorso", self._scratch)
	local toMe = (chest * CFrame.new(neck.Joint)):PointToObjectSpace(
		(puppet.CF * puppet.Add):PointToObjectSpace(target) / puppet.Scale
	)
	if toMe.Magnitude < 0.5 then
		return
	end
	-- What is behind him is looked at over the shoulder
	local yaw = math.clamp(math.atan2(-toMe.X, -toMe.Z), -MAX_YAW, MAX_YAW)
	local pitch = math.clamp(math.atan2(toMe.Y, flat(toMe).Magnitude), -MAX_PITCH, MAX_PITCH)
	look.Yaw += (yaw - look.Yaw) * quick
	look.Pitch += (pitch - look.Pitch) * quick
	self:_turnHead()
end

function HatchActor._turnHead(self: Actor)
	local look = self._look
	local weight = look.Weight * look.Sight
	local posed = self.Puppet.Pose
	mix(posed, "UpperTorso", CFrame.Angles(0, look.Yaw * 0.28 * weight, 0))
	-- The pose may turn the head too; while he looks at something the look wins
	posed.Head = posed.Head:Lerp(
		CFrame.Angles(0, look.Yaw * 0.72, 0) * CFrame.Angles(look.Pitch * 0.9, 0, 0),
		weight
	)
end

return HatchActor
