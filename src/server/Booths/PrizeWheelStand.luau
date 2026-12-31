--!strict
-- M19-25: the FREE SPIN wheel in the style of the shop booths: a pixel wheel between two pillars under
-- a small striped roof. The Model "Wheel" turns slowly on the client (BoothVisualsController).

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)
local PlazaParts = require(script.Parent:WaitForChild("PlazaParts") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local STATION = "DailySpinStand"

local PINK = paint("FF5CB0")
local PINK_DARK = paint("C93A86")
local WHITE = paint("FFF8FC")
local GOLD = paint("FFD24C")
local DARK = paint("23283C")
local LIGHT = paint("FFE650", NEON)
local POINTER = paint("FF3C50", NEON)

-- One letter and one colour per slice, clockwise from the top
local SLICES = "ABCDEFGH"
local SLICE_PAINTS: { [string]: Paint } = {
	A = paint("FFC83C"),
	B = paint("28A0FF"),
	C = paint("F0435C"),
	D = paint("3CD868"),
	E = paint("FF8A28"),
	F = paint("9E64FF"),
	G = paint("FF8AC8"),
	H = paint("2ED0C8"),
}

local BASE_RADIUS = 7.4
local FLOOR = PlazaParts.BaseTop
local WHEEL_Y = FLOOR + 5.9
local GRID = 17
local UNIT = 0.54
local WHEEL_RADIUS = 4.65
local RIM_PARTS = 16
local PILLAR_X = 6
local EAVES = FLOOR + 11.7

local STAR = {
	"..#..",
	"#####",
	".###.",
	".#.#.",
}

-- The slices as a pixel drawing
local function drawSlices(): { string }
	local rows: { string } = {}
	local middle = (GRID + 1) / 2
	for row = 1, GRID do
		local line: { string } = {}
		for column = 1, GRID do
			local x, y = (column - middle) * UNIT, (middle - row) * UNIT
			if x * x + y * y > WHEEL_RADIUS * WHEEL_RADIUS then
				table.insert(line, ".")
				continue
			end
			local turn = math.atan2(x, y) / (math.pi * 2) * #SLICES
			local index = math.round(turn) % #SLICES + 1
			table.insert(line, string.sub(SLICES, index, index))
		end
		table.insert(rows, table.concat(line))
	end
	return rows
end

-- What a slice can hold; every kind of prize comes round more than once
local function buildPrize(wheel: Instance, slice: CFrame, index: number)
	local spot = VoxelKit.At(slice, v3(0, 3.3, -0.55))
	if index % 4 == 1 then
		VoxelKit.Sprite(wheel, spot, STAR, 0.26, 0.2, { ["#"] = WHITE })
	elseif index % 4 == 3 then
		block(wheel, spot, Vector3.zero, v3(0.7, 1.2, 0.2), WHITE)
		block(wheel, spot, v3(0, -0.08, 0), v3(1.05, 0.7, 0.2), WHITE)
	else
		block(wheel, spot, Vector3.zero, v3(1.1, 0.7, 0.2), GOLD)
		block(wheel, spot, Vector3.zero, v3(0.7, 1.1, 0.2), GOLD)
		block(wheel, spot, Vector3.zero, v3(0.25, 0.6, 0.3), WHITE)
	end
end

local function buildWheel(station: Instance, frame: CFrame)
	local center = VoxelKit.At(frame, v3(0, WHEEL_Y, 0))
	local wheel = VoxelKit.Group(station, "Wheel", center)
	VoxelKit.Sprite(wheel, center, drawSlices(), UNIT, 0.8, SLICE_PAINTS)
	-- Every bar covers the two borders opposite each other
	for index = 0, #SLICES / 2 - 1 do
		local bar = VoxelKit.At(center, Vector3.zero, (index + 0.5) * 360 / #SLICES)
		block(wheel, bar, Vector3.zero, v3(0.26, WHEEL_RADIUS * 2, 1), WHITE)
	end
	for index = 1, #SLICES do
		buildPrize(wheel, VoxelKit.At(center, Vector3.zero, (1 - index) * 360 / #SLICES), index)
	end
	local radius = WHEEL_RADIUS + 0.15
	local length = 2 * (radius + 0.35) * math.tan(math.pi / RIM_PARTS)
	for index = 1, RIM_PARTS do
		local rim = VoxelKit.At(center, Vector3.zero, index * 360 / RIM_PARTS)
		local color = if index % 2 == 0 then GOLD else PINK
		block(wheel, rim, v3(0, radius, 0), v3(length, 0.7, 1.3), color)
		block(wheel, rim, v3(0, radius, -0.7), v3(0.36, 0.36, 0.2), LIGHT)
	end
	for _, turn in { 0, 180 } do
		local face = center * CFrame.Angles(0, math.rad(turn), 0)
		VoxelKit.Disc(wheel, VoxelKit.At(face, Vector3.zero, 0, -90), 1.35, 0, 0.75, GOLD)
		VoxelKit.Disc(wheel, VoxelKit.At(face, Vector3.zero, 0, -90), 1, 0, 0.85, DARK)
		VoxelKit.Sprite(
			wheel,
			VoxelKit.At(face, v3(0, 0, -0.85)),
			STAR,
			0.28,
			0.2,
			{ ["#"] = LIGHT }
		)
	end
	wheel:AddTag("VoxelWheelTurn")
end

local function buildPillar(stand: Instance, frame: CFrame, x: number)
	local function piece(
		bottom: number,
		height: number,
		width: number,
		color: Paint,
		depth: number?
	)
		block(
			stand,
			frame,
			v3(x, FLOOR + bottom + height / 2, 0),
			v3(width, height, depth or width),
			color
		)
	end
	piece(0, 0.5, 2.2, GOLD)
	piece(0.5, 1.7, 1.7, WHITE)
	piece(0.9, 0.9, 1.1, PINK_DARK, 1.76)
	piece(2.2, 0.4, 1.9, PINK)
	piece(2.6, 7.9, 1.2, PINK)
	piece(3.4, 5.6, 0.4, LIGHT, 1.26)
	piece(3.4, 5.6, 1.26, LIGHT, 0.4)
	piece(9.7, 0.4, 1.6, WHITE)
	piece(10.5, 0.8, 1.9, GOLD)
end

local function buildRoof(stand: Instance, frame: CFrame)
	block(stand, frame, v3(0, EAVES - 0.2, 0), v3(13.6, 0.4, 2.6), DARK)
	block(stand, frame, v3(0, EAVES + 0.25, 0), v3(14.4, 0.5, 3.2), GOLD)
	for index, half in { 6.6, 5.4, 4.2, 3 } do
		local y = EAVES + 0.5 + (index - 0.5) * 0.4
		block(stand, frame, v3(0, y, 0), v3(half * 2, 0.4, 2.8), PINK)
		block(stand, frame, v3(0, y + 0.03, 0), v3(half * 2 + 0.08, 0.4, 1), WHITE)
	end
	-- A star in the gable, front and back
	for _, turn in { 0, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		block(stand, face, v3(0, EAVES + 1.1, -1.45), v3(2.6, 1.9, 0.3), GOLD)
		local star = VoxelKit.At(face, v3(0, EAVES + 1.1, -1.65))
		VoxelKit.Sprite(stand, star, STAR, 0.36, 0.2, { ["#"] = WHITE })
	end
	-- The pointer hangs from the roof and shows the slice on top of the wheel
	for index, width in { 1.5, 1, 0.5 } do
		local y = EAVES - 0.35 - (index - 0.5) * 0.4
		block(stand, frame, v3(0, y, -1.05), v3(width, 0.4, 0.5), POINTER)
	end
end

local PrizeWheelStand = {}

-- `frame`: floor of the station, front = local -Z
function PrizeWheelStand.Build(parent: Instance, frame: CFrame)
	local station = PlazaParts.NewStation(parent, STATION, frame)
	PlazaParts.AddPrompt(station, frame, {
		Name = "DailySpinPrompt",
		Action = "Spin Daily Prize Wheel!",
		Object = "FREE Daily Spin + Extra Spin Packs",
		Spot = v3(0, 3.6, -3.4),
	})
	PlazaParts.BuildBase(station, frame, BASE_RADIUS, { PINK, WHITE, GOLD, PINK_DARK })
	-- One flat wall from pillar to pillar: nobody gets stuck in the turning wheel
	PlazaParts.AddHull(station, frame, v3(0, FLOOR + 6.7, 0), v3(PILLAR_X * 2 + 1.8, 13.4, 2))
	local stand = VoxelKit.Group(station, "Stand", frame)
	for _, x in { -PILLAR_X, PILLAR_X } do
		buildPillar(stand, frame, x)
	end
	block(stand, frame, v3(0, WHEEL_Y, 0), v3(PILLAR_X * 2, 0.5, 0.5), DARK)
	buildRoof(stand, frame)
	buildWheel(station, frame)
	station:AddTag(STATION)
end

return table.freeze(PrizeWheelStand)
