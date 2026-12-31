--!strict
-- M19-27: Voxel Forever Pack Gift Monument (ForeverPackStand) in the style of the M19-24/25 booths.
-- Stands across the plaza from GiftChest as its royal magenta/gold twin: stepped PlazaParts base,
-- chunky voxel luxury gift box with gold corner pillars, framed panels, overhanging striped voxel
-- lid & 3D ribbon bow, topped by a floating & spinning pixel-art 3D Infinity (∞) crest animated on
-- the client by BoothVisualsController.

local CollectionService = game:GetService("CollectionService")

local PlazaParts = require(script.Parent:WaitForChild("PlazaParts") :: ModuleScript)
local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local STATION = "ForeverPackStand"

local PINK = paint("FF48A6")
local PINK_DARK = paint("C22678")
local PINK_LIGHT = paint("FF7CE0", NEON)
local PURPLE = paint("9E64FF")
local BLUE = paint("28A0FF")
local GOLD = paint("FFD24C")
local YELLOW_LIGHT = paint("FFE650", NEON)
local WHITE = paint("FFFAF8")
local DARK = paint("23283C")

local BASE_RADIUS = 5.8
local FLOOR = PlazaParts.BaseTop -- 1.4
local BOX_W = 5.4
local BOX_H = 4.1
local LID_BOTTOM = FLOOR + BOX_H -- 5.5
local LID_W = 6.0
local LID_H = 1.05
local LID_TOP = LID_BOTTOM + LID_H -- 6.55
local INFINITY_CENTER = v3(0, 10.35, 0)

local INFINITY_SPRITE = {
	".###.....###.",
	"#####...#####",
	"##..##.##..##",
	"##...###...##",
	"##..##.##..##",
	"#####...#####",
	".###.....###.",
}

local function buildMiniGift(
	parent: Instance,
	frame: CFrame,
	position: Vector3,
	width: number,
	wrap: Paint,
	ribbon: Paint
)
	local spot = VoxelKit.At(frame, position)
	local height = width * 0.86
	local band = width * 0.24
	block(parent, spot, v3(0, height * 0.4, 0), v3(width, height * 0.8, width), wrap)
	block(
		parent,
		spot,
		v3(0, height * 0.88, 0),
		v3(width * 1.12, height * 0.24, width * 1.12),
		wrap
	)
	block(parent, spot, v3(0, height * 0.51, 0), v3(band, height * 1.04, width * 1.16), ribbon)
	block(parent, spot, v3(0, height * 0.51, 0), v3(width * 1.16, height * 1.04, band), ribbon)
	for _, side in { -1, 1 } do
		block(
			parent,
			spot,
			v3(side * width * 0.23, height * 1.14, 0),
			v3(width * 0.3, width * 0.24, band),
			ribbon
		)
	end
end

local function buildPanel(body: Instance, face: CFrame, x: number, zFace: number)
	block(body, face, v3(x, FLOOR + 2.05, -zFace), v3(1.55, 2.2, 0.1), GOLD)
	block(body, face, v3(x, FLOOR + 2.05, -zFace - 0.04), v3(1.18, 1.8, 0.1), PINK_DARK)
end

local function buildGiftMonument(body: Instance, frame: CFrame)
	local half = BOX_W * 0.5
	-- Main voxel gift body + white foot trim + gold corner columns
	block(body, frame, v3(0, FLOOR + 0.22, 0), v3(BOX_W + 0.16, 0.44, BOX_W + 0.16), WHITE)
	block(body, frame, v3(0, FLOOR + BOX_H * 0.5 + 0.1, 0), v3(BOX_W, BOX_H - 0.2, BOX_W), PINK)

	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(body, frame, v3(sx * half, FLOOR + 0.32, sz * half), v3(1.2, 0.64, 1.2), GOLD)
			block(
				body,
				frame,
				v3(sx * half, FLOOR + BOX_H * 0.5 + 0.1, sz * half),
				v3(0.86, BOX_H - 0.5, 0.86),
				WHITE
			)
			block(
				body,
				frame,
				v3(sx * half, FLOOR + BOX_H * 0.5 + 0.1, sz * half),
				v3(0.94, BOX_H - 1.3, 0.32),
				PINK_LIGHT
			)
			block(
				body,
				frame,
				v3(sx * half, FLOOR + BOX_H * 0.5 + 0.1, sz * half),
				v3(0.32, BOX_H - 1.3, 0.94),
				PINK_LIGHT
			)
		end
	end

	-- Framed recessed panels flanking the central ribbon on all 4 faces
	for _, turn in { 0, 90, 180, -90 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		for _, side in { -1, 1 } do
			buildPanel(body, face, side * 1.62, half)
		end
	end

	-- Overhanging stepped voxel lid
	block(body, frame, v3(0, LID_BOTTOM + 0.16, 0), v3(LID_W + 0.15, 0.32, LID_W + 0.15), GOLD)
	block(
		body,
		frame,
		v3(0, LID_BOTTOM + 0.32 + (LID_H - 0.32) * 0.5, 0),
		v3(LID_W, LID_H - 0.32, LID_W),
		PINK_DARK
	)
	block(body, frame, v3(0, LID_TOP + 0.16, 0), v3(LID_W - 0.8, 0.32, LID_W - 0.8), PINK)
	block(body, frame, v3(0, LID_TOP + 0.44, 0), v3(LID_W - 1.9, 0.24, LID_W - 1.9), WHITE)

	-- Wide embossed gold + white-piped cross ribbons wrapping box & lid
	local ribH = BOX_H + LID_H + 0.58
	local ribY = FLOOR + ribH * 0.5
	block(body, frame, v3(0, ribY, 0), v3(1.18, ribH, LID_W + 0.24), GOLD)
	block(body, frame, v3(0, ribY, 0), v3(LID_W + 0.24, ribH, 1.18), GOLD)
	block(body, frame, v3(0, ribY, 0), v3(0.42, ribH + 0.04, LID_W + 0.30), YELLOW_LIGHT)
	block(body, frame, v3(0, ribY, 0), v3(LID_W + 0.30, ribH + 0.04, 0.42), YELLOW_LIGHT)

	-- Chunky 3D voxel bow loops on top of the lid
	local bowY = LID_TOP + 0.56
	block(body, frame, v3(0, bowY + 0.36, 0), v3(1.25, 0.72, 1.25), GOLD)
	for _, side in { -1, 1 } do
		block(body, frame, v3(side * 1.35, bowY + 0.48, 0), v3(1.45, 0.86, 1.05), GOLD)
		block(body, frame, v3(side * 1.35, bowY + 0.48, 0), v3(0.75, 0.38, 1.12), PINK_DARK)
		block(body, frame, v3(0, bowY + 0.42, side * 1.25), v3(0.95, 0.74, 1.35), GOLD)
	end

	-- Front royal seal emblem
	local frontZ = -(half + 0.16)
	block(body, frame, v3(0, FLOOR + 2.35, frontZ), v3(1.75, 1.75, 0.32), GOLD)
	block(body, frame, v3(0, FLOOR + 2.35, frontZ - 0.08), v3(1.22, 1.22, 0.28), DARK)
	local gem = VoxelKit.At(frame, v3(0, FLOOR + 2.35, frontZ - 0.16), 45)
	block(body, gem, Vector3.zero, v3(0.74, 0.74, 0.28), YELLOW_LIGHT)
end

local function buildFloatingInfinity(station: Model, frame: CFrame)
	local center = VoxelKit.At(frame, INFINITY_CENTER)
	local crest = VoxelKit.Group(station, "FloatingInfinity", center)
	VoxelKit.Sprite(crest, center, INFINITY_SPRITE, 0.36, 0.44, { ["#"] = GOLD }, 0.08)
	VoxelKit.Sprite(crest, center, INFINITY_SPRITE, 0.36, 0.56, { ["#"] = YELLOW_LIGHT })
	block(crest, center, Vector3.zero, v3(0.86, 0.86, 0.68), WHITE)

	for index, spot in { v3(-2.7, 0.9, 0.2), v3(2.7, 1.1, -0.2), v3(2.4, -0.9, 0.3) } do
		local s = 0.24 + (index % 2) * 0.1
		block(crest, center, spot, v3(s, s, s), PINK_LIGHT, "Glitter")
	end

	crest:AddTag("VoxelHeroFloat")
	crest:AddTag("VoxelSlowSpin")
end

local ForeverPackVoxelStand = {}

-- `frame`: floor of the station, front = local -Z facing the center of the plaza
function ForeverPackVoxelStand.Build(parent: Instance, frame: CFrame)
	local station = PlazaParts.NewStation(parent, STATION, frame)
	PlazaParts.AddPrompt(station, frame, {
		Name = "ForeverPackPrompt",
		Action = "Open Forever Pack",
		Object = "Free rewards every day",
		Spot = v3(0, 3.8, -3.8),
	})
	PlazaParts.BuildBase(station, frame, BASE_RADIUS, { PINK, WHITE, GOLD, DARK })
	PlazaParts.AddHull(station, frame, v3(0, FLOOR + 2.75, 0), v3(LID_W + 0.4, 5.5, LID_W + 0.4))

	buildGiftMonument(VoxelKit.Group(station, "Body", frame), frame)
	buildMiniGift(station, frame, v3(-3.65, FLOOR, -2.75), 1.18, PURPLE, GOLD)
	buildMiniGift(station, frame, v3(3.55, FLOOR, -2.85), 1.02, BLUE, WHITE)
	buildFloatingInfinity(station, frame)

	CollectionService:AddTag(station, STATION)
end

return table.freeze(ForeverPackVoxelStand)
