--!strict
-- M19-26: Voxel Egg Incubator (EggIncubator_1..3) in the exact style of the M19-24/25 voxel booths.
-- Built from merged axis-aligned VoxelKit blocks (zero cylinders/spheres): stepped cabinet base with
-- gold corner feet & recessed mint panels, angled voxel control console, 4 booth-style corner pillars
-- framing a boxy glass bio-chamber, 3-stepped striped booth roof, and a floating voxel egg finial
-- animated on the client by BoothVisualsController.
--
-- Preserves 100% of PlotAndEconomyService, FTUEService and HighlightBudgetManager contracts:
--   Model "EggIncubator_<slot>" (PlotIndex, SlotIndex, PrimaryPart = Pedestal)
--   -> Pedestal (CanCollide = true) -> ProximityPrompt "IncubatorPrompt"
--   -> EggAnchor (Transparency = 1, at Y = 4.35) -> BillboardGui "TimerGui" -> Card -> TitleLabel, SubLabel

local VoxelKit = require(script.Parent:WaitForChild("VoxelKit") :: ModuleScript)

type Paint = VoxelKit.Paint

local v3 = Vector3.new
local block = VoxelKit.Block
local paint = VoxelKit.Paint
local NEON = Enum.Material.Neon

local MINT = paint("2EBE96")
local MINT_DARK = paint("1C8468")
local MINT_PALE = paint("9CEBCF")
local MINT_LIGHT = paint("3CF5D0", NEON)
local BLUE_LIGHT = paint("3CD2FF", NEON)
local YELLOW_LIGHT = paint("FFE650", NEON)
local GREEN_LIGHT = paint("4CFF7C", NEON)
local GOLD = paint("FFD24C")
local WHITE = paint("F7FFFC")
local DARK = paint("23283C")
local GLASS = paint("BFE4FF", Enum.Material.Glass, 0.74)

local BASE_W = 5.0
local CHAMBER_BOTTOM = 2.32
local CHAMBER_H = 4.05
local EAVES_Y = CHAMBER_BOTTOM + CHAMBER_H
local PILLAR_OFFSET = 1.98
local ROOF_WIDTHS = table.freeze({ 4.8, 3.7, 2.5 })
local ROOF_STEP = 0.34
local LED_PAINTS: { Paint } = table.freeze({ GREEN_LIGHT, YELLOW_LIGHT, BLUE_LIGHT })

local function createTimerBillboard(eggAnchor: BasePart, slotIndex: number)
	local bb = Instance.new("BillboardGui")
	bb.Name = "TimerGui"
	bb.Size = UDim2.fromScale(6.6, 2.1)
	bb.StudsOffset = v3(0, 6.85, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 32
	bb.Parent = eggAnchor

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
	stroke.Color = MINT_LIGHT.Color
	stroke.Thickness = 2.5
	stroke.Parent = card

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(1, -12, 0.54, 0)
	titleLabel.Position = UDim2.fromOffset(6, 3)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = string.format("INCUBATOR #%d", slotIndex)
	titleLabel.TextColor3 = MINT_LIGHT.Color
	titleLabel.TextScaled = true
	titleLabel.Parent = card

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "SubLabel"
	subLabel.Size = UDim2.new(1, -12, 0.36, 0)
	subLabel.Position = UDim2.new(0, 6, 0.58, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = "EMPTY — Extract an Egg!"
	subLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
	subLabel.TextScaled = true
	subLabel.Parent = card
end

local function buildSidePanel(parent: Instance, face: CFrame, zFace: number)
	block(parent, face, v3(0, 1.24, -zFace), v3(2.7, 1.05, 0.1), GOLD)
	block(parent, face, v3(0, 1.24, -zFace - 0.04), v3(2.3, 0.58, 0.1), MINT_DARK)
	block(parent, face, v3(0, 1.24, -zFace - 0.04), v3(1.9, 0.82, 0.1), MINT_DARK)
end

local function buildBase(base: Instance, frame: CFrame)
	-- Stepped voxel floor glow & dark plinth with 4 gold corner feet
	VoxelKit.Disc(base, frame, 3.05, 0.03, 0.16, MINT_LIGHT)
	block(base, frame, v3(0, 0.24, 0), v3(BASE_W + 0.35, 0.48, BASE_W + 0.35), DARK)
	block(base, frame, v3(0, 1.24, 0), v3(BASE_W - 0.2, 1.52, BASE_W - 0.2), WHITE)

	local corner = BASE_W * 0.5 - 0.12
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(base, frame, v3(sx * corner, 0.28, sz * corner), v3(1.05, 0.56, 1.05), GOLD)
			block(base, frame, v3(sx * corner, 1.24, sz * corner), v3(0.76, 1.36, 0.76), MINT)
		end
	end

	-- Framed recessed panels on left, right, and back (front holds the control console)
	for _, turn in { 90, -90, 180 } do
		local face = frame * CFrame.Angles(0, math.rad(turn), 0)
		buildSidePanel(base, face, (BASE_W - 0.2) * 0.5)
	end

	-- Upper chamber deck collar + glowing voxel egg nest cushion
	block(base, frame, v3(0, 2.08, 0), v3(BASE_W + 0.15, 0.24, BASE_W + 0.15), MINT)
	block(base, frame, v3(0, 2.25, 0), v3(BASE_W + 0.3, 0.14, BASE_W + 0.3), MINT_LIGHT)
	block(base, frame, v3(0, 2.25, 0), v3(BASE_W - 0.35, 0.16, BASE_W - 0.35), WHITE)
	VoxelKit.Disc(base, frame, 1.65, CHAMBER_BOTTOM, 0.14, GOLD)
	VoxelKit.Disc(base, frame, 1.18, CHAMBER_BOTTOM + 0.14, 0.12, YELLOW_LIGHT)
end

local function buildConsole(parent: Instance, frame: CFrame)
	local console = VoxelKit.At(frame, v3(0, 1.22, -2.72), 0, -22)
	block(parent, console, v3(0, 0, 0.08), v3(2.5, 1.48, 0.55), GOLD)
	block(parent, console, Vector3.zero, v3(2.26, 1.28, 0.72), DARK)
	block(parent, console, v3(0, 0.22, -0.35), v3(1.78, 0.56, 0.12), BLUE_LIGHT)
	for i = 1, 3 do
		block(
			parent,
			console,
			v3((i - 2) * 0.56, -0.34, -0.35),
			v3(0.36, 0.24, 0.12),
			LED_PAINTS[i]
		)
	end
end

local function buildChamberAndPillars(chamber: Instance, frame: CFrame)
	local midY = CHAMBER_BOTTOM + CHAMBER_H * 0.5
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local px, pz = sx * PILLAR_OFFSET, sz * PILLAR_OFFSET
			block(chamber, frame, v3(px, CHAMBER_BOTTOM + 0.18, pz), v3(0.96, 0.36, 0.96), GOLD)
			block(chamber, frame, v3(px, midY, pz), v3(0.70, CHAMBER_H - 0.6, 0.70), MINT)
			block(chamber, frame, v3(px, midY, pz), v3(0.82, 0.48, 0.82), WHITE)
			block(chamber, frame, v3(px, midY, pz), v3(0.24, CHAMBER_H - 1.1, 0.76), MINT_LIGHT)
			block(chamber, frame, v3(px, midY, pz), v3(0.76, CHAMBER_H - 1.1, 0.24), MINT_LIGHT)
			block(chamber, frame, v3(px, EAVES_Y - 0.19, pz), v3(0.98, 0.38, 0.98), GOLD)
		end
	end

	local glass = block(
		chamber,
		frame,
		v3(0, midY, 0),
		v3(3.75, CHAMBER_H - 0.12, 3.75),
		GLASS,
		"GlassChamber"
	)
	glass.CastShadow = false
end

local function buildRoofAndFinial(incModel: Model, frame: CFrame)
	local roof = VoxelKit.Group(incModel, "Roof", frame)
	block(roof, frame, v3(0, EAVES_Y + 0.14, 0), v3(5.2, 0.28, 5.2), DARK)
	block(roof, frame, v3(0, EAVES_Y + 0.46, 0), v3(5.48, 0.38, 5.48), GOLD)

	local roofBase = EAVES_Y + 0.65
	for index, width in ROOF_WIDTHS do
		local y = roofBase + (index - 0.5) * ROOF_STEP
		block(roof, frame, v3(0, y, 0), v3(width, ROOF_STEP, width), MINT)
		for _, z in { -width * 0.26, width * 0.26 } do
			block(roof, frame, v3(0, y + 0.02, z), v3(width + 0.06, ROOF_STEP, width * 0.22), WHITE)
		end
		for _, z in { -width * 0.5, width * 0.5 } do
			block(roof, frame, v3(0, y + 0.04, z), v3(width + 0.16, ROOF_STEP, 0.28), MINT_PALE)
		end
	end

	local topY = roofBase + #ROOF_WIDTHS * ROOF_STEP
	block(roof, frame, v3(0, topY + 0.16, 0), v3(1.1, 0.32, 1.1), GOLD)

	-- Floating spinning voxel egg finial (animated client-side by BoothVisualsController)
	local finialSpot = VoxelKit.At(frame, v3(0, topY + 0.52, 0))
	local finial = VoxelKit.Group(incModel, "FloatingFinial", finialSpot)
	VoxelKit.SmallEgg(finial, finialSpot, Vector3.zero, 0.88, BLUE_LIGHT, GOLD)
	for index, spot in { v3(-0.9, 0.55, 0.2), v3(0.9, 0.85, -0.2) } do
		local s = 0.18 + (index - 1) * 0.06
		block(finial, finialSpot, spot, v3(s, s, s), YELLOW_LIGHT, "Glitter")
	end
	finial:AddTag("VoxelItemFloat")
	finial:AddTag("VoxelSlowSpin")
end

local PlotIncubator = {}

-- `frame`: floor of the incubator (Y = 0.2 on plot), front = local -Z facing out of the plot gate
function PlotIncubator.Build(
	parent: Instance,
	frame: CFrame,
	plotIndex: number,
	slotIndex: number
): Model
	local incModel = VoxelKit.Group(parent, "EggIncubator_" .. tostring(slotIndex), frame)
	incModel.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	incModel:SetAttribute("PlotIndex", plotIndex)
	incModel:SetAttribute("SlotIndex", slotIndex)
	incModel:SetAttribute("IsVoxelModel", true)

	-- Smooth invisible collision & prompt pedestal (preserves PlotAndEconomyService prompt contract)
	local ped = block(
		incModel,
		frame,
		v3(0, 1.18, 0),
		v3(BASE_W + 0.2, 2.36, BASE_W + 0.2),
		{ Color = WHITE.Color, Transparency = 1 },
		"Pedestal"
	)
	ped.CanCollide = true
	ped.CanQuery = true
	incModel.PrimaryPart = ped

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "IncubatorPrompt"
	prompt.ActionText = "Hatch / Claim Egg"
	prompt.ObjectText = string.format("Incubator #%d", slotIndex)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = ped

	-- EggAnchor inside the glass chamber (PlotAndEconomyService spawns DisplayEggModel at this CFrame)
	local eggAnchor = block(
		incModel,
		frame,
		v3(0, 4.35, 0),
		v3(2.4, 3.0, 2.4),
		{ Color = GOLD.Color, Transparency = 1 },
		"EggAnchor"
	)
	createTimerBillboard(eggAnchor, slotIndex)

	buildBase(VoxelKit.Group(incModel, "Base", frame), frame)
	buildConsole(VoxelKit.Group(incModel, "Console", frame), frame)
	buildChamberAndPillars(VoxelKit.Group(incModel, "Chamber", frame), frame)
	buildRoofAndFinial(incModel, frame)

	return incModel
end

return table.freeze(PlotIncubator)
