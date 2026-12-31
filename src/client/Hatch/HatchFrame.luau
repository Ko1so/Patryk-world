--!strict
-- M18: where the camera and the pets go at the end of a show. Works from the free space above the card,
-- so the best pet is never behind the card: not on a small phone, in portrait or with a dozen pets.

local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))

-- Aspect = width / height. CardTop = where the card begins, 0 is the top of the screen and 1 the bottom.
export type Screen = { Aspect: number, CardTop: number }

export type Frame = { Eye: Vector3, Target: Vector3, Fov: number }

local FOV = 40
-- Shares of the screen height
local TOP_MARGIN = 0.05
local CARD_MARGIN = 0.035
local MAX_HERO = 0.56
local MAX_HERO_WITH_OTHERS = 0.44
-- Share of the screen width
local MAX_WIDTH = 0.72
local MAX_GROUP_WIDTH = 0.94
local EYE_HEIGHT = 2.5

local NARROW = 1.1
local PER_ROW = 3
local MAX_COLUMNS, MAX_ROWS = 4, 3
local WING_START = 3.5
local STEP = 2.7
local RISE = 2.8
-- Room one of the other pets needs, and the character at the edge beside them
local OTHER_SIZE = 2.7
local ACTOR_ROOM = 1.7
-- The character stands so far behind the pet that he fits into the picture with raised arms and in the middle of a hop
local ACTOR_TOP, ACTOR_HOP = 1.2, 0.6
local ACTOR_NEAR, ACTOR_FAR = 5, 17
local ACTOR_GAP = 0.5
local ACTOR_MARGIN = 0.035

local HatchFrame = {}

HatchFrame.DefaultScreen = table.freeze({ Aspect = 16 / 9, CardTop = 0.68 }) :: Screen

local function getLens(aspect: number): number
	return math.tan(math.rad(HatchCamera.Fit(FOV, aspect)) / 2)
end

local function getFree(screen: Screen): number
	return math.max(screen.CardTop - CARD_MARGIN - TOP_MARGIN, 0.2)
end

-- The number of columns in a wing that lets the camera stay nearest
local function getColumns(screen: Screen, perSide: number): number
	local lens = getLens(screen.Aspect)
	local best, nearest = 1, math.huge
	for columns = math.ceil(perSide / MAX_ROWS), math.min(perSide, MAX_COLUMNS) do
		local wide = WING_START + (columns - 1) * STEP + OTHER_SIZE / 2 + ACTOR_ROOM
		local tall = 0.35 + (math.ceil(perSide / columns) - 1) * RISE + OTHER_SIZE
		local distance = math.max(
			wide / (MAX_GROUP_WIDTH * lens * screen.Aspect),
			tall / (2 * getFree(screen) * lens)
		)
		if distance < nearest - 0.01 then
			best, nearest = columns, distance
		end
	end
	return best
end

-- Places of the other pets of a multi-hatch, seen from the best pet: wings beside it, or rows above it on a
-- narrow screen. No row holds a single pet at its end: what is left over stands in the middle.
function HatchFrame.GetOtherPlace(
	screen: Screen,
	index: number,
	count: number,
	heroHeight: number
): Vector3
	if screen.Aspect < NARROW then
		-- Full rows below, the ones above them get the same number or one less
		local rows = math.ceil(count / PER_ROW)
		local row, before = 0, 0
		local inRow = math.ceil(count / rows)
		while index > before + inRow do
			before += inRow
			row += 1
			inRow = math.ceil((count - before) / (rows - row))
		end
		local column = index - before - 1 - (inRow - 1) / 2
		return Vector3.new(column * STEP, heroHeight + 0.5 + row * RISE, 1.2)
	end
	-- An odd one stands on the right of the screen: the character is on the left
	local side = if index % 2 == 1 then -1 else 1
	local onSide = if side < 0 then math.ceil(count / 2) else count // 2
	local columns = getColumns(screen, math.ceil(count / 2))
	local slot = (index - 1) // 2
	local row = slot // columns
	local inRow = math.min(onSide - row * columns, columns)
	local column = slot % columns + (columns - inRow) / 2
	return Vector3.new(
		side * (WING_START + column * STEP),
		0.35 + column * 0.18 + row * RISE,
		1.4 + column * 0.6
	)
end

-- `size` is the best pet on stage: width, height. The camera steps back until everybody fits.
function HatchFrame.Compute(screen: Screen, size: Vector2, others: number): Frame
	local lens = getLens(screen.Aspect)
	local aspect = math.max(screen.Aspect, 0.3)
	local free = getFree(screen)
	local room = if screen.Aspect < NARROW then 0 else ACTOR_ROOM
	local most = if others > 0 then MAX_HERO_WITH_OTHERS else MAX_HERO
	local distance = math.max(
		size.Y / (2 * math.min(most, free) * lens),
		size.X / (2 * MAX_WIDTH * lens * aspect)
	)
	local top = size.Y
	for index = 1, others do
		local place = HatchFrame.GetOtherPlace(screen, index, others, size.Y)
		top = math.max(top, place.Y + OTHER_SIZE)
		distance = math.max(
			distance,
			(math.abs(place.X) + OTHER_SIZE / 2 + room) / (MAX_GROUP_WIDTH * lens * aspect)
				- place.Z
		)
	end
	distance = math.max(distance, top / (2 * free * lens))

	-- Everything stands low in the free space, with a third of the slack under it
	local share = top / (2 * distance * lens)
	local feet = screen.CardTop - CARD_MARGIN - math.max(free - share, 0) * 0.36
	local pitch = math.atan(-EYE_HEIGHT / distance) - math.atan((1 - 2 * feet) * lens)
	return {
		Eye = Vector3.new(0, EYE_HEIGHT, -distance),
		Target = Vector3.new(0, EYE_HEIGHT + math.tan(pitch) * distance, 0),
		Fov = FOV,
	}
end

-- Where the character stands beside the pet: on the left of the screen, far enough back to be seen from head to foot
-- of what the pets leave free. `body` is his width and height.
function HatchFrame.GetActorPlace(
	screen: Screen,
	size: Vector2,
	others: number,
	body: Vector2
): Vector3
	local frame = HatchFrame.Compute(screen, size, others)
	local lens = getLens(screen.Aspect)
	local distance = -frame.Eye.Z
	local pitch = math.atan((frame.Target.Y - frame.Eye.Y) / distance)
	-- How steeply the highest line of sight that is still in the picture goes up
	local top = math.tan(pitch + math.atan((1 - 2 * ACTOR_MARGIN) * lens))
	local tall = body.Y * ACTOR_TOP + ACTOR_HOP - EYE_HEIGHT
	local depth =
		math.clamp(tall / math.max(top, 0.01), distance + ACTOR_NEAR, distance + ACTOR_FAR)

	-- As far to the side as the pets reach, all measured as they are seen from the camera
	local edge = size.X / 2 / distance
	if screen.Aspect >= NARROW then
		for index = 1, others do
			local place = HatchFrame.GetOtherPlace(screen, index, others, size.Y)
			edge = math.max(edge, (place.X + OTHER_SIZE / 2) / (distance + place.Z))
		end
	end
	local half = math.clamp(body.X / 2, 1, 1.8)
	local most = lens * screen.Aspect * 0.97 * depth - half
	local least = math.min(edge * depth + half + ACTOR_GAP, most)
	-- A third into the free space, so ears and wings that move do not cover him
	return Vector3.new(least + (most - least) * 0.35, 0, depth - distance)
end

return table.freeze(HatchFrame)
