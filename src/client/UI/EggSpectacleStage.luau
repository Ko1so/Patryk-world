--!strict
-- M16-01: the extra layers of a really good egg reveal (client-only, no Init/Start: pure helper).
-- Each spectacle level keeps everything below it and adds one more thing:
--   4 meteors   5 orbiting shard rings   6 lightning   7 galaxy + giant area landmark
--   8 black hole that swallows the sky + supernova   9 warp tunnel + planet-sized egg
--   10 a second supernova in every colour
-- All parts are created once while the player is still climbing, then only moved.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local SpaceEggConfig =
	require(Shared:WaitForChild("Config"):WaitForChild("SpaceEggConfig") :: ModuleScript)
local EggModelFactory =
	require(Shared:WaitForChild("Utils"):WaitForChild("EggModelFactory") :: ModuleScript)
local SpaceModels =
	require(Shared:WaitForChild("Utils"):WaitForChild("SpaceModels") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type EggSpectacleStage = {
	-- The collapse before the reveal: light spirals into the black hole. progress 0..1
	StepCollapse: (center: Vector3, toCamera: Vector3, progress: number) -> (),
	-- Egg position and the horizontal direction from it toward the camera, every frame of the reveal
	Step: (eggPos: Vector3, toCamera: Vector3, elapsed: number, fade: number) -> (),
	Hide: () -> (),
	Destroy: () -> (),
}

type Meteor =
	{ Part: Part, Trail: Trail, Delay: number, Side: number, Height: number, Depth: number }
type Shard = { Part: Part, Ring: number, Angle: number, Bob: number }
type Streak = { Part: Part, Angle: number, Radius: number, Offset: number, Speed: number }
type Star = { Part: Part, Angle: number, Radius: number, Lift: number }

local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local HIDDEN = CFrame.new(60_000, 9000, 60_000)

local METEOR_SECONDS = 0.75
local SHARDS_PER_RING = 12
local BOLT_COUNT = 5
local BOLT_SEGMENTS = 6
local BOLT_REFRESH_SECONDS = 0.13
local GALAXY_ARMS = 3
local GALAXY_STARS_PER_ARM = 16
local GALAXY_BEHIND = 26
local LANDMARK_BEHIND = 74
local LANDMARK_SCALE = 1.9
local SUPERNOVA_SECONDS = 0.9
local SECOND_SUPERNOVA_AT = 3.4
local STREAK_COUNT = 54
local STREAK_SIZE = Vector3.new(0.35, 0.35, 11)
local COLLAPSE_RADIUS = 62
local TUNNEL_BACK = 110
local TUNNEL_LENGTH = 165
local TUNNEL_SPEED = 120
local PLANET_BEHIND = 108
local PLANET_SCALE = 15
-- Rises beside the egg, not behind it
local PLANET_SIDE = 78
local PLANET_HEIGHT = 6
local PLANET_RISE_SECONDS = 2.2

local EggSpectacleStage = {}

function EggSpectacleStage.new(rarity: EggRarity, level: number, accent: Color3): EggSpectacleStage
	local folder = Instance.new("Folder")
	folder.Name = "ClientEggSpectacle"
	folder.Parent = Workspace

	local rng = Random.new()
	local calm = GuiService.ReducedMotionEnabled
	local area = SpaceEggConfig.GetByRarity(rarity)
	local palette: { Color3 } = if area
		then { accent, area.Drift.Colors[1], area.Drift.Colors[2], area.Drift.Colors[3] }
		else { accent, accent:Lerp(WHITE, 0.5), WHITE }

	local allParts: { BasePart } = {}
	local shownTransparency: { number } = {}
	local moveParts: { BasePart } = {}
	local moveCFrames: { CFrame } = {}
	local lastFade = -1

	local function register(part: BasePart, transparency: number)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = HIDDEN
		part.Transparency = transparency
		part.Parent = folder
		table.insert(allParts, part)
		table.insert(shownTransparency, transparency)
	end

	local function makePart(size: Vector3, color: Color3, transparency: number?): Part
		local part = Instance.new("Part")
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.Neon
		register(part, transparency or 0)
		return part
	end

	local function queue(part: BasePart, cf: CFrame)
		table.insert(moveParts, part)
		table.insert(moveCFrames, cf)
	end

	local meteors: { Meteor } = {}
	if level >= 4 and not calm then
		for i = 1, 6 + level * 2 do
			local part = makePart(Vector3.one * rng:NextNumber(0.7, 1.6), palette[i % #palette + 1])
			part.Shape = Enum.PartType.Ball
			local top = Instance.new("Attachment")
			top.Position = Vector3.new(0, part.Size.Y / 2, 0)
			top.Parent = part
			local bottom = Instance.new("Attachment")
			bottom.Position = Vector3.new(0, -part.Size.Y / 2, 0)
			bottom.Parent = part
			local trail = Instance.new("Trail")
			trail.Attachment0 = top
			trail.Attachment1 = bottom
			trail.FaceCamera = true
			trail.LightEmission = 1
			trail.Lifetime = 0.35
			trail.Color = ColorSequence.new(part.Color)
			trail.Transparency = NumberSequence.new(0.1, 1)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Enabled = false
			trail.Parent = part
			table.insert(meteors, {
				Part = part,
				Trail = trail,
				Delay = rng:NextNumber(0, METEOR_SECONDS),
				Side = rng:NextNumber(-34, 34),
				Height = rng:NextNumber(20, 38),
				Depth = rng:NextNumber(10, 30),
			})
		end
	end

	local shards: { Shard } = {}
	local ringCount = if level >= 7 then 3 elseif level >= 5 then 2 else 0
	for ring = 1, ringCount do
		for i = 1, SHARDS_PER_RING do
			local shardSize = if area then area.Drift.Size else Vector3.one
			local part =
				makePart(shardSize * (0.55 + 0.12 * ring), palette[(i + ring) % #palette + 1])
			if area then
				part.Shape = area.Drift.Shape
				part.Material = area.Drift.Material
			end
			table.insert(shards, {
				Part = part,
				Ring = ring,
				Angle = i / SHARDS_PER_RING * TAU,
				Bob = rng:NextNumber(0, TAU),
			})
		end
	end

	-- Bolts jump to a new shape a few times a second. Thin lines only, never a full-screen flicker.
	local bolts: { { Part } } = {}
	local nextBoltAt = 0
	if level >= 6 and not calm then
		for i = 1, BOLT_COUNT do
			local segments: { Part } = {}
			for j = 1, BOLT_SEGMENTS do
				segments[j] = makePart(
					Vector3.new(0.3, 0.3, 1),
					if i % 2 == 0 then accent:Lerp(WHITE, 0.6) else WHITE,
					0.1
				)
			end
			bolts[i] = segments
		end
	end

	local stars: { Star } = {}
	local landmark: { SpaceModels.SlotPart }? = nil
	if level >= 7 then
		for arm = 1, GALAXY_ARMS do
			for i = 1, GALAXY_STARS_PER_ARM do
				local along = i / GALAXY_STARS_PER_ARM
				local part = makePart(
					Vector3.one * (1.7 - along),
					palette[(arm + i // 6) % #palette + 1]:Lerp(WHITE, 0.6 * (1 - along))
				)
				part.Shape = Enum.PartType.Ball
				table.insert(stars, {
					Part = part,
					Angle = arm / GALAXY_ARMS * TAU + along * 3.4 + rng:NextNumber(-0.12, 0.12),
					Radius = 7 + along * 27,
					Lift = rng:NextNumber(-1.2, 1.2),
				})
			end
		end
		if area then
			landmark = SpaceModels.Copy(area.LandmarkModel, LANDMARK_SCALE)
			if landmark then
				for _, slot in landmark do
					register(slot.Part, slot.Part.Transparency)
				end
			end
		end
	end

	local supernova: Part? = nil
	if level >= 8 then
		local ball = makePart(Vector3.one, WHITE, 1)
		ball.Shape = Enum.PartType.Ball
		supernova = ball
	end

	-- One set of light streaks: first they spiral into the black hole, then they become the warp tunnel
	local streaks: { Streak } = {}
	if level >= 8 and not calm then
		for i = 1, STREAK_COUNT do
			table.insert(streaks, {
				Part = makePart(STREAK_SIZE, palette[i % #palette + 1]:Lerp(WHITE, 0.35), 0.15),
				Angle = i / STREAK_COUNT * TAU * 5,
				Radius = rng:NextNumber(17, 34),
				Offset = rng:NextNumber(0, 1),
				Speed = rng:NextNumber(0.8, 1.5),
			})
		end
	end

	local planet: EggModelFactory.BuiltEgg? = nil
	if level >= 9 then
		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "PlanetEgg",
			Scale = PLANET_SCALE,
			CFrame = HIDDEN,
		})
		for _, sub in built.SubParts do
			table.insert(allParts, sub.Part)
			table.insert(shownTransparency, sub.Part.Transparency)
		end
		built.Model.Parent = folder
		planet = built
	end

	-- Rarer eggs are shown bigger, so what circles them starts further out
	local reach = 1 + 0.09 * level
	local boltStart = 2.6 * reach

	local stage = {} :: EggSpectacleStage

	local function stepBolts(eggPos: Vector3, toCamera: Vector3, elapsed: number)
		if elapsed < nextBoltAt then
			return
		end
		nextBoltAt = elapsed + BOLT_REFRESH_SECONDS
		local side = UP:Cross(toCamera)
		for _, segments in bolts do
			local yaw = rng:NextNumber(0, TAU)
			local direction = (side * math.cos(yaw) + UP * math.sin(yaw))
			local across = (side * -math.sin(yaw) + UP * math.cos(yaw))
			local from = eggPos - toCamera * 5 + direction * boltStart
			local stride = rng:NextNumber(2.2, 4.4)
			for _, segment in segments do
				local to = from + direction * stride + across * rng:NextNumber(-1.8, 1.8)
				segment.Size = Vector3.new(0.3, 0.3, (to - from).Magnitude)
				queue(segment, CFrame.lookAt(from:Lerp(to, 0.5), to))
				from = to
			end
		end
	end

	function stage.StepCollapse(center: Vector3, toCamera: Vector3, progress: number)
		table.clear(moveParts)
		table.clear(moveCFrames)
		local side = UP:Cross(toCamera)
		local disc = CFrame.fromMatrix(center, side, UP, toCamera) * CFrame.Angles(-0.9, 0, 0.2)
		for _, streak in streaks do
			-- Each streak falls in again and again, faster and faster
			local fall = (streak.Offset + progress * progress * 3.2 * streak.Speed) % 1
			local radius = COLLAPSE_RADIUS * (1 - fall) ^ 1.6 + 1
			local angle = streak.Angle + fall * fall * 7 + progress * 5
			local position = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
			local tangent = Vector3.new(-math.sin(angle), math.cos(angle), 0)
			queue(
				streak.Part,
				disc * CFrame.lookAt(position, position + tangent - position.Unit * (0.4 + fall))
			)
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	function stage.Step(eggPos: Vector3, toCamera: Vector3, elapsed: number, fade: number)
		table.clear(moveParts)
		table.clear(moveCFrames)
		local open = 1 - (1 - math.clamp(elapsed / 0.55, 0, 1)) ^ 3
		local side = UP:Cross(toCamera)

		for _, meteor in meteors do
			local t = (elapsed - meteor.Delay) / METEOR_SECONDS
			if t < 0 then
				continue
			end
			local fall = t % 1
			-- The first frame of a new fall must not draw a trail back up the sky
			meteor.Trail.Enabled = fall > 0.08 and fall < 0.94 and fade < 0.5
			queue(
				meteor.Part,
				CFrame.new(
					eggPos
						- toCamera * meteor.Depth
						+ side * (meteor.Side - 22 * fall)
						+ Vector3.new(0, meteor.Height * (1 - 2 * fall), 0)
				)
			)
		end

		for _, shard in shards do
			local ring = shard.Ring
			local direction = if ring % 2 == 0 then -1 else 1
			local angle = shard.Angle + elapsed * (3.4 - ring * 0.6) * direction
			local radius = (3.4 + ring * 1.9) * reach * open
			local tilt = CFrame.fromMatrix(eggPos, side, UP, toCamera)
				* CFrame.Angles(0.5 * direction, 0, 0.45 * (ring - 2))
			queue(
				shard.Part,
				tilt
					* CFrame.new(
						math.sin(angle) * radius,
						math.sin(elapsed * 5 + shard.Bob) * 0.3,
						math.cos(angle) * radius
					)
					* CFrame.Angles(elapsed * 4, angle, elapsed * 3)
			)
		end

		if #bolts > 0 then
			stepBolts(eggPos, toCamera, elapsed)
		end

		if #stars > 0 then
			-- A spiral facing the camera, slightly tipped so it reads as a disc
			local disc = CFrame.fromMatrix(eggPos - toCamera * GALAXY_BEHIND, side, UP, toCamera)
				* CFrame.Angles(-0.45, 0.15, 0)
			for _, star in stars do
				local angle = star.Angle + elapsed * (1.5 - star.Radius * 0.02)
				local radius = star.Radius * open
				queue(
					star.Part,
					disc * CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, star.Lift)
				)
			end
		end

		if landmark and area then
			local rise = 1 - (1 - math.clamp(elapsed / 0.9, 0, 1)) ^ 3
			local height = SpaceModels.GetSize(area.LandmarkModel).Y * LANDMARK_SCALE
			local position = eggPos
				- toCamera * LANDMARK_BEHIND
				+ Vector3.new(0, -height * (1.6 - 1.05 * rise), 0)
			-- Its front (-Z) faces the camera, swaying a little
			local base = CFrame.lookAlong(position, toCamera)
				* CFrame.Angles(0, math.sin(elapsed * 1.1) * 0.25, 0)
			for _, slot in landmark do
				queue(slot.Part, base * slot.Offset)
			end
		end

		for i, streak in streaks do
			if level < 9 then
				queue(streak.Part, HIDDEN)
				continue
			end
			local travel = (streak.Offset + elapsed * streak.Speed * TUNNEL_SPEED / TUNNEL_LENGTH)
				% 1
			local angle = streak.Angle + elapsed * 0.35
			local around = side * math.cos(angle) + UP * math.sin(angle)
			local position = eggPos
				+ toCamera * (travel * TUNNEL_LENGTH - TUNNEL_BACK)
				+ around * streak.Radius
			streak.Part.Color = Color3.fromHSV((elapsed * 0.25 + i / STREAK_COUNT) % 1, 0.7, 1)
			queue(streak.Part, CFrame.lookAlong(position, toCamera))
		end

		if planet then
			local rise = 1 - (1 - math.clamp(elapsed / PLANET_RISE_SECONDS, 0, 1)) ^ 3
			local base = CFrame.lookAlong(
				eggPos
					- toCamera * PLANET_BEHIND
					- side * PLANET_SIDE
					+ Vector3.new(0, PLANET_HEIGHT - 95 * (1 - rise), 0),
				toCamera
			) * CFrame.Angles(0, elapsed * 0.35, 0.18)
			for _, sub in planet.SubParts do
				queue(sub.Part, base * sub.Offset)
			end
		end

		if supernova then
			local since = if level >= 10 and elapsed >= SECOND_SUPERNOVA_AT
				then elapsed - SECOND_SUPERNOVA_AT
				else elapsed
			local t = math.clamp(since / SUPERNOVA_SECONDS, 0, 1)
			supernova.Size = Vector3.one * (2 + 58 * (1 - (1 - t) ^ 3))
			supernova.Transparency = 0.35 + 0.65 * t
			queue(supernova, CFrame.new(eggPos - toCamera * 36))
			for i, shard in shards do
				shard.Part.Color = Color3.fromHSV((elapsed * 0.4 + i / #shards) % 1, 0.75, 1)
			end
		end

		if fade ~= lastFade then
			lastFade = fade
			for i, part in allParts do
				if part ~= supernova then
					part.Transparency = shownTransparency[i] + (1 - shownTransparency[i]) * fade
				end
			end
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	function stage.Hide()
		for _, meteor in meteors do
			meteor.Trail.Enabled = false
		end
		for _, part in allParts do
			part.Transparency = 1
		end
	end

	function stage.Destroy()
		folder:Destroy()
	end

	return stage
end

return table.freeze(EggSpectacleStage)
