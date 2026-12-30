--!strict
-- Wind made of real particles: thin streaks that are born ahead of the camera and rush past it, along
-- the way the player is moving. They live in the world, so walls and the road hide them like anything
-- else. No Init/Start: built by SpeedVFX (running) and SkyAscentView (the space jump).

local Workspace = game:GetService("Workspace")

export type WindParticles = {
	-- strength 0..1, travel = the direction the player moves in
	-- Every streak is born in the color `from` and turns into `to` on its way past the camera
	Step: (strength: number, travel: Vector3, from: Color3, to: Color3, dt: number) -> (),
	Destroy: () -> (),
}

type Source = {
	Part: Part,
	Emitter: ParticleEmitter,
	Offset: CFrame,
}

local STREAK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local START_DISTANCE = 84
local MIN_STRENGTH = 0.02
local FADE_SPEED = 7
local TURN_SPEED = 6
-- Streaks per second at full strength, on one side
local SIDE_RATE = 34
-- Straight up or down, most streaks pass outside the view
local VERTICAL_RATE = 90

-- The middle of the view stays free. Nothing straight overhead either: the engine draws streaks
-- sideways there.
local SOURCE_SIZE = Vector3.new(24, 28, 12)
local SOURCE_OFFSETS = {
	CFrame.new(-25, 11, -START_DISTANCE),
	CFrame.new(25, 11, -START_DISTANCE),
}

local WindParticles = {}

local function makeSource(parent: Instance, offset: CFrame): Source
	local part = Instance.new("Part")
	part.Name = "WindSource"
	part.Size = SOURCE_SIZE
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WindStreaks"
	emitter.Enabled = false
	emitter.Texture = STREAK_TEX
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.SpreadAngle = Vector2.new(1.5, 1.5)
	-- Moves along with the camera, so the wind looks the same at every running speed
	emitter.LockedToPart = true
	emitter.Lifetime = NumberRange.new(0.6, 0.85)
	emitter.Speed = NumberRange.new(105, 150)
	-- Below zero stretches a particle along its way, above zero across it
	emitter.Squash = NumberSequence.new(-3)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.3, 3.2, 1),
		NumberSequenceKeypoint.new(1, 4, 1),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = 0.35
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Parent = part
	part.Parent = parent

	return { Part = part, Emitter = emitter, Offset = offset }
end

function WindParticles.new(): WindParticles
	local folder = Instance.new("Folder")
	folder.Name = "_WindParticles"
	folder.Parent = Workspace.CurrentCamera or Workspace

	local sources: { Source } = {}
	for i, offset in SOURCE_OFFSETS do
		sources[i] = makeSource(folder, offset)
	end

	local shown = 0
	local heading = -Vector3.zAxis
	local shownFrom: Color3? = nil
	local shownTo: Color3? = nil
	local wind = {} :: WindParticles

	function wind.Step(strength: number, travel: Vector3, from: Color3, to: Color3, dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local wasBlowing = shown > MIN_STRENGTH
		shown += (math.clamp(strength, 0, 1) - shown) * math.min(1, dt * FADE_SPEED)
		local blowing = shown > MIN_STRENGTH
		if not blowing and not wasBlowing then
			return
		end

		if travel.Magnitude > 1e-3 then
			local target = travel.Unit
			local turned = heading:Lerp(target, math.min(1, dt * TURN_SPEED))
			-- A new gust starts in the right direction at once, and so does a full turn
			heading = if wasBlowing and turned.Magnitude > 0.3 then turned.Unit else target
		end

		local repaint = from ~= shownFrom or to ~= shownTo
		shownFrom, shownTo = from, to

		-- Straight up or down, the height of a source reaches out in front of the camera
		local view = camera.CFrame
		local isVertical = math.abs(heading.Y) > 0.8
		local up = if isVertical then view.LookVector else Vector3.yAxis
		local frame = CFrame.lookAlong(view.Position, heading, up)
		for _, source in sources do
			source.Part.CFrame = frame * source.Offset
			source.Emitter.Rate = shown * (if isVertical then VERTICAL_RATE else SIDE_RATE)
			if blowing ~= wasBlowing then
				source.Emitter.Enabled = blowing
			end
			if repaint then
				source.Emitter.Color = ColorSequence.new(from, to)
			end
		end
	end

	function wind.Destroy()
		folder:Destroy()
	end

	return wind
end

return table.freeze(WindParticles)
