--!strict
-- M19-26: Voxel Leg Dance-Training Pad (PlotTrainingPad) in the style of the M19-24/25 voxel booths.
-- Built from merged VoxelKit blocks (zero cylinders): stepped voxel octagon stage with gold trim &
-- corner bumpers, voxel DDR rhythm floor with pixel-art neon arrows, twin voxel DJ speaker towers
-- with pixel-art woofers/equalizers & floating voxel music notes, and boxy voxel stage spotlights.
--
-- Preserves 100% of BounceAndEggService, PlotAndEconomyService and DancePadView contracts:
--   Model "PlotTrainingPad" (PlotIndex, PrimaryPart = DancePadTrigger)
--   -> DancePadTrigger (tags PlotTrainingPad + LegTrainingPad, CanTouch = true, CanCollide = true,
--      attributes PlotIndex, StandPosition, StandForward, dynamically colored by padDef.PadColor)
--      -> BillboardGui "DancePadSign" -> Card (UIStroke) -> TitleLabel, SubLabel
--   -> DanceInnerRing (dynamically colored by padDef.RingColor)

local CollectionService = game:GetService("CollectionService")

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local PURPLE = paint("9E64FF")
local PURPLE_DARK = paint("7A48D2")
local PURPLE_LIGHT = paint("C26BFF", NEON)
local BLUE_LIGHT = paint("3CD2FF", NEON)
local PINK_LIGHT = paint("FF5CE0", NEON)
local YELLOW_LIGHT = paint("FFE650", NEON)
local GREEN_LIGHT = paint("50FF82", NEON)
local GOLD = paint("FFD24C")
local WHITE = paint("F8F8FC")
local DARK = paint("23283C")
local GRAPHITE = paint("2B2E36")

local STAGE_RADIUS = 6.55
local DECK_W = 8.9

local ARROW_UP = {
	"..#..",
	".###.",
	"#####",
	"..#..",
	"..#..",
}

local WOOFER_RING = {
	".#####.",
	"#OOOOO#",
	"#OOCOO#",
	"#OCWCO#",
	"#OOCOO#",
	"#OOOOO#",
	".#####.",
}

local TWEETER_RING = {
	".###.",
	"#OCO#",
	"#CWC#",
	"#OCO#",
	".###.",
}

local MUSIC_NOTE = {
	"..####",
	"..#..#",
	"..#..#",
	".##.##",
	"###.##",
	".#....",
}

local ARROW_SPECS: { { Turn: number, Paint: Paint } } = table.freeze({
	{ Turn = 0, Paint = BLUE_LIGHT },
	{ Turn = 90, Paint = PINK_LIGHT },
	{ Turn = 180, Paint = YELLOW_LIGHT },
	{ Turn = 270, Paint = GREEN_LIGHT },
})

local function addStroke(label: TextLabel)
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(12, 16, 24)
	s.Thickness = 2
	s.Parent = label
end

local function createDanceSign(trigger: BasePart)
	local bb = Instance.new("BillboardGui")
	bb.Name = "DancePadSign"
	bb.Size = UDim2.fromScale(11.5, 3.2)
	bb.StudsOffset = v3(0, 8.45, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 32
	bb.Parent = trigger

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	card.BackgroundTransparency = 0.22
	card.BorderSizePixel = 0
	card.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = GREEN_LIGHT.Color
	stroke.Thickness = 2.5
	stroke.Parent = card

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(1, -12, 0.54, 0)
	titleLabel.Position = UDim2.fromOffset(6, 3)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Text = "LV.1 MEADOW DANCE MAT"
	titleLabel.TextColor3 = GREEN_LIGHT.Color
	titleLabel.TextScaled = true
	titleLabel.Parent = card
	addStroke(titleLabel)

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "SubLabel"
	subLabel.Size = UDim2.new(1, -12, 0.36, 0)
	subLabel.Position = UDim2.new(0, 6, 0.58, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBlack
	subLabel.Text = "1.00x Power · Step On to Dance & Train!"
	subLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
	subLabel.TextScaled = true
	subLabel.Parent = card
	addStroke(subLabel)
end

local function buildStageBase(danceModel: Model, frame: CFrame)
	local base = VoxelKit.Group(danceModel, "StageBase", frame)
	VoxelKit.Disc(base, frame, STAGE_RADIUS + 0.25, 0.04, 0.18, PURPLE_LIGHT)
	VoxelKit.Disc(base, frame, STAGE_RADIUS, 0, 0.38, DARK)
	VoxelKit.Disc(base, frame, STAGE_RADIUS - 0.45, 0, 0.64, WHITE)
	VoxelKit.Disc(base, frame, STAGE_RADIUS - 0.85, 0, 0.86, GOLD)

	-- 4 chunky voxel corner stage bumpers
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local bx, bz = sx * 4.7, sz * 4.7
			block(base, frame, v3(bx, 0.44, bz), v3(1.55, 0.88, 1.55), DARK)
			block(base, frame, v3(bx, 0.94, bz), v3(1.70, 0.20, 1.70), GOLD)
			block(base, frame, v3(bx, 0.52, bz), v3(1.64, 0.24, 0.9), PURPLE_LIGHT)
			block(base, frame, v3(bx, 0.52, bz), v3(0.9, 0.24, 1.64), PURPLE_LIGHT)
		end
	end

	-- Smooth invisible stage collision slabs so stepping onto the voxel stage never snags
	local hullW = (STAGE_RADIUS - 0.4) * 2
	for _, size in { v3(hullW, 0.86, hullW * 0.62), v3(hullW * 0.62, 0.86, hullW) } do
		local hull = block(
			danceModel,
			frame,
			v3(0, 0.43, 0),
			size,
			{ Color = WHITE.Color, Transparency = 1 },
			"Hull"
		)
		hull.CanCollide = true
		hull.CanQuery = true
	end
end

local function buildRhythmFloor(danceModel: Model, frame: CFrame, plotIndex: number): Part
	-- Active glowing voxel dance deck (BounceAndEggService binds Touched on this exact part!)
	local trigger = block(
		danceModel,
		frame,
		v3(0, 0.94, 0),
		v3(DECK_W, 0.36, DECK_W),
		GREEN_LIGHT,
		"DancePadTrigger"
	)
	trigger.CanCollide = true
	trigger.CanTouch = true
	trigger.CanQuery = true
	trigger.CastShadow = false
	trigger:SetAttribute("PlotIndex", plotIndex)
	trigger:SetAttribute("StandPosition", (frame * CFrame.new(0, 3.85, 0)).Position)
	trigger:SetAttribute("StandForward", frame.LookVector)
	CollectionService:AddTag(trigger, "PlotTrainingPad")
	CollectionService:AddTag(trigger, "LegTrainingPad")
	danceModel.PrimaryPart = trigger
	createDanceSign(trigger)

	local grid = VoxelKit.Group(danceModel, "DanceGrid", frame)
	-- Dark arcade border & 3x3 DDR voxel grid dividers
	local edge = DECK_W * 0.5 - 0.16
	for _, s in { -1, 1 } do
		block(grid, frame, v3(0, 1.13, s * edge), v3(DECK_W + 0.08, 0.06, 0.34), DARK)
		block(grid, frame, v3(s * edge, 1.13, 0), v3(0.34, 0.06, DECK_W - 0.6), DARK)
		block(grid, frame, v3(0, 1.13, s * 1.62), v3(DECK_W - 0.6, 0.05, 0.22), DARK)
		block(grid, frame, v3(s * 1.62, 1.13, 0), v3(0.22, 0.05, DECK_W - 0.6), DARK)
	end

	-- Center beat tile (PlotAndEconomyService updates DanceInnerRing.Color = padDef.RingColor!)
	local inner = block(
		danceModel,
		frame,
		v3(0, 1.14, 0),
		v3(2.96, 0.08, 2.96),
		YELLOW_LIGHT,
		"DanceInnerRing"
	)
	inner.CastShadow = false

	-- 4 Pixel-Art Voxel DDR Arrow Tiles around the center square
	for _, spec in ARROW_SPECS do
		local dirCf = frame * CFrame.Angles(0, math.rad(spec.Turn), 0)
		block(grid, dirCf, v3(0, 1.14, -3.02), v3(2.26, 0.07, 2.26), DARK)
		local arrowFlat = VoxelKit.At(dirCf, v3(0, 1.19, -3.02), 0, 90)
		VoxelKit.Sprite(grid, arrowFlat, ARROW_UP, 0.34, 0.06, { ["#"] = spec.Paint })
	end

	return trigger
end

local function buildSpeakerTowers(danceModel: Model, frame: CFrame)
	local speakers = VoxelKit.Group(danceModel, "Speakers", frame)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local spk = frame
			* CFrame.new(side * 5.05, 0, 4.15)
			* CFrame.Angles(0, math.rad(-side * 22), 0)

		-- Stepped gold foot + dark voxel speaker cabinet + purple side panels + stepped booth cap
		block(speakers, spk, v3(0, 0.32, 0), v3(2.75, 0.64, 2.25), GOLD)
		block(speakers, spk, v3(0, 2.65, 0), v3(2.45, 4.1, 1.95), DARK)
		for _, s in { -1, 1 } do
			block(speakers, spk, v3(s * 1.24, 2.65, 0), v3(0.1, 3.2, 1.35), GOLD)
			block(speakers, spk, v3(s * 1.28, 2.65, 0), v3(0.1, 2.8, 1.05), PURPLE_DARK)
		end
		block(speakers, spk, v3(0, 4.82, 0), v3(2.72, 0.30, 2.22), GOLD)
		block(speakers, spk, v3(0, 5.10, 0), v3(2.35, 0.28, 1.85), PURPLE)
		block(speakers, spk, v3(0, 5.34, 0), v3(1.75, 0.22, 1.35), WHITE)

		-- 3 glowing voxel equalizer bars on the front header
		local eqColors = { BLUE_LIGHT, PINK_LIGHT, YELLOW_LIGHT }
		for i = 1, 3 do
			block(speakers, spk, v3((i - 2) * 0.56, 4.38, -0.99), v3(0.36, 0.22, 0.12), eqColors[i])
		end

		-- Pixel-art square woofer & tweeter on front face (zero cylinders!)
		local wooferFace = VoxelKit.At(spk, v3(0, 1.82, -1.01))
		VoxelKit.Sprite(speakers, wooferFace, WOOFER_RING, 0.23, 0.12, {
			["#"] = PINK_LIGHT,
			["O"] = GRAPHITE,
			["C"] = DARK,
			["W"] = WHITE,
		})
		local tweeterFace = VoxelKit.At(spk, v3(0, 3.42, -1.01))
		VoxelKit.Sprite(speakers, tweeterFace, TWEETER_RING, 0.22, 0.12, {
			["#"] = YELLOW_LIGHT,
			["O"] = GRAPHITE,
			["C"] = DARK,
			["W"] = WHITE,
		})

		-- Floating pixel-art voxel music note above each speaker (animated by BoothVisualsController)
		local notePaint = if side < 0 then BLUE_LIGHT else PINK_LIGHT
		local noteSpot = VoxelKit.At(spk, v3(0, 6.45, 0))
		local note = VoxelKit.Group(danceModel, "VoxelNote_" .. tag, noteSpot)
		VoxelKit.Sprite(note, noteSpot, MUSIC_NOTE, 0.22, 0.16, { ["#"] = DARK }, 0.05)
		VoxelKit.Sprite(note, noteSpot, MUSIC_NOTE, 0.22, 0.22, { ["#"] = notePaint })
		note:AddTag("VoxelItemFloat")
	end
end

local function buildSpotlights(danceModel: Model, frame: CFrame)
	local lights = VoxelKit.Group(danceModel, "Spotlights", frame)
	for _, side in { -1, 1 } do
		local baseSpot = frame
			* CFrame.new(side * 4.85, 0.55, -4.35)
			* CFrame.Angles(0, math.rad(side * 142), 0)
		block(lights, baseSpot, v3(0, -0.15, 0), v3(0.95, 0.45, 0.95), GOLD)
		local head = VoxelKit.At(baseSpot, v3(0, 0.35, 0), 0, -32)
		block(lights, head, Vector3.zero, v3(1.22, 0.96, 1.30), DARK)
		block(lights, head, v3(0, 0.50, 0), v3(1.30, 0.16, 1.38), GOLD)
		block(lights, head, v3(0, 0, -0.64), v3(0.92, 0.68, 0.14), YELLOW_LIGHT)
	end
end

local PlotDancePad = {}

-- `frame`: floor of the dance pad (Y = 0.2 on plot), front = local -Z facing out of the plot gate
function PlotDancePad.Build(parent: Instance, frame: CFrame, plotIndex: number): Model
	local danceModel = VoxelKit.Group(parent, "PlotTrainingPad", frame)
	danceModel.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	danceModel:SetAttribute("PlotIndex", plotIndex)
	danceModel:SetAttribute("IsVoxelModel", true)

	buildStageBase(danceModel, frame)
	buildRhythmFloor(danceModel, frame, plotIndex)
	buildSpeakerTowers(danceModel, frame)
	buildSpotlights(danceModel, frame)

	return danceModel
end

return table.freeze(PlotDancePad)
