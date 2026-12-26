--!strict
-- Lane A (LOBBY): Deterministic 3D builder for Workspace/World/Lobby & Workspace/World/ExtractionZone.
-- Sunny Cloud Canyon aesthetic: 8 identical 46x46 safe plots (8-stud gaps), central promenade shops,
-- Giant Global Mythic Timer board, and 3 gold-white Extraction Portals with 22-stud NoCampZones.
-- Zero Z-fighting, zero runtime scripts placed inside Workspace.

local CollectionService = game:GetService("CollectionService")

local PALETTE = {
	Grass = Color3.fromRGB(98, 204, 102),
	GrassAccent = Color3.fromRGB(116, 216, 114),
	Cliff = Color3.fromRGB(224, 198, 164),
	CliffDeep = Color3.fromRGB(186, 162, 134),
	Promenade = Color3.fromRGB(242, 234, 218),
	PathTrim = Color3.fromRGB(216, 202, 178),
	Wood = Color3.fromRGB(224, 186, 134),
	WoodDark = Color3.fromRGB(168, 128, 86),
	PastelMint = Color3.fromRGB(132, 236, 198),
	PastelCoral = Color3.fromRGB(255, 162, 132),
	PastelSky = Color3.fromRGB(142, 212, 255),
	PastelLav = Color3.fromRGB(196, 164, 255),
	GoldGlow = Color3.fromRGB(255, 215, 100),
	GoldChest = Color3.fromRGB(244, 188, 52),
	WhiteCloud = Color3.fromRGB(248, 250, 255),
	Glass = Color3.fromRGB(205, 238, 255),
	NoCampTint = Color3.fromRGB(255, 145, 70),
}

local PLOT_COUNT = 8
local PLOT_SIZE = 46
local PLOT_GAP = 8
local PLOT_STEP = PLOT_SIZE + PLOT_GAP -- 54 studs
local PLOT_ROW_Z = 75 -- spans Z = 52 .. 98
local FIRST_PLOT_X = -((PLOT_COUNT - 1) * PLOT_STEP) * 0.5 -- -189 .. +189

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function createSurfaceSign(
	part: BasePart,
	face: Enum.NormalId,
	title: string,
	subtitle: string,
	accent: Color3
): (TextLabel, TextLabel)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignSurface_" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.LightInfluence = 0.2
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 6
	stroke.Parent = bg

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.fromScale(0.94, 0.54)
	titleLabel.Position = UDim2.fromScale(0.03, 0.06)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accent
	titleLabel.TextScaled = true
	titleLabel.Parent = bg

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "SubLabel"
	subLabel.Size = UDim2.fromScale(0.94, 0.32)
	subLabel.Position = UDim2.fromScale(0.03, 0.62)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
	subLabel.TextScaled = true
	subLabel.Parent = bg

	return titleLabel, subLabel
end

local function createBillboard(
	parent: BasePart,
	name: string,
	sizeScale: Vector2,
	offset: Vector3,
	title: string,
	subtitle: string,
	accent: Color3
): (TextLabel, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.fromScale(sizeScale.X, sizeScale.Y)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.Parent = parent

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 2.5
	stroke.Parent = card

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(1, -12, 0.54, 0)
	titleLabel.Position = UDim2.fromOffset(6, 3)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accent
	titleLabel.TextScaled = true
	titleLabel.Parent = card

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "SubLabel"
	subLabel.Size = UDim2.new(1, -12, 0.36, 0)
	subLabel.Position = UDim2.new(0, 6, 0.58, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
	subLabel.TextScaled = true
	subLabel.Parent = card

	return titleLabel, subLabel
end

local function buildFenceLine(
	parent: Instance,
	namePrefix: string,
	startPos: Vector3,
	endPos: Vector3,
	height: number
)
	local delta = endPos - startPos
	local len = delta.Magnitude
	if len < 0.5 then
		return
	end
	local mid = (startPos + endPos) * 0.5
	local lookCf = CFrame.lookAt(mid, endPos)

	-- Horizontal wooden rails
	makePart({
		Name = namePrefix .. "_RailTop",
		Size = Vector3.new(0.45, 0.45, len),
		CFrame = lookCf * CFrame.new(0, height - 0.5, 0),
		Color = PALETTE.Wood,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	makePart({
		Name = namePrefix .. "_RailMid",
		Size = Vector3.new(0.4, 0.4, len),
		CFrame = lookCf * CFrame.new(0, height * 0.48, 0),
		Color = PALETTE.Wood,
		Material = Enum.Material.Wood,
		Parent = parent,
	})

	-- Posts spaced cleanly every ~9 studs
	local postCount = math.max(2, math.floor(len / 9) + 1)
	for i = 0, postCount - 1 do
		local alpha = i / (postCount - 1)
		local p = startPos:Lerp(endPos, alpha)
		makePart({
			Name = string.format("%s_Post_%d", namePrefix, i + 1),
			Size = Vector3.new(0.75, height + 0.3, 0.75),
			CFrame = CFrame.new(p + Vector3.new(0, (height + 0.3) * 0.5, 0)),
			Color = PALETTE.WoodDark,
			Material = Enum.Material.Wood,
			Parent = parent,
		})
	end
end

local function buildPlayerPlot(parent: Instance, plotIndex: number, centerX: number)
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. tostring(plotIndex)
	plotModel:SetAttribute("PlotIndex", plotIndex)
	plotModel.Parent = parent

	local baseCenter = Vector3.new(centerX, 0, PLOT_ROW_Z)
	local half = PLOT_SIZE * 0.5 -- 23 studs

	-- Plot lawn slab sitting cleanly at Y = 0.08..0.28 (zero z-fighting with Y=0 lobby floor)
	makePart({
		Name = "PlotFloor",
		Size = Vector3.new(PLOT_SIZE, 0.28, PLOT_SIZE),
		CFrame = CFrame.new(baseCenter + Vector3.new(0, 0.14, 0)),
		Color = PALETTE.GrassAccent,
		Material = Enum.Material.Grass,
		Parent = plotModel,
	})

	-- Low white stone border framing the safe plot
	makePart({
		Name = "PlotCurbBack",
		Size = Vector3.new(PLOT_SIZE, 0.5, 1.0),
		CFrame = CFrame.new(baseCenter + Vector3.new(0, 0.25, half - 0.5)),
		Color = PALETTE.WhiteCloud,
		Parent = plotModel,
	})
	makePart({
		Name = "PlotCurbLeft",
		Size = Vector3.new(1.0, 0.5, PLOT_SIZE - 2),
		CFrame = CFrame.new(baseCenter + Vector3.new(-half + 0.5, 0.25, 0)),
		Color = PALETTE.WhiteCloud,
		Parent = plotModel,
	})
	makePart({
		Name = "PlotCurbRight",
		Size = Vector3.new(1.0, 0.5, PLOT_SIZE - 2),
		CFrame = CFrame.new(baseCenter + Vector3.new(half - 0.5, 0.25, 0)),
		Color = PALETTE.WhiteCloud,
		Parent = plotModel,
	})

	-- Perimeter light-wood fencing with wide front entryway on -Z facing Promenade
	buildFenceLine(
		plotModel,
		"FenceBack",
		baseCenter + Vector3.new(-half + 0.5, 0.28, half - 0.5),
		baseCenter + Vector3.new(half - 0.5, 0.28, half - 0.5),
		3.6
	)
	buildFenceLine(
		plotModel,
		"FenceLeft",
		baseCenter + Vector3.new(-half + 0.5, 0.28, -half + 0.5),
		baseCenter + Vector3.new(-half + 0.5, 0.28, half - 0.5),
		3.6
	)
	buildFenceLine(
		plotModel,
		"FenceRight",
		baseCenter + Vector3.new(half - 0.5, 0.28, -half + 0.5),
		baseCenter + Vector3.new(half - 0.5, 0.28, half - 0.5),
		3.6
	)
	buildFenceLine(
		plotModel,
		"FenceFrontL",
		baseCenter + Vector3.new(-half + 0.5, 0.28, -half + 0.5),
		baseCenter + Vector3.new(-8, 0.28, -half + 0.5),
		3.6
	)
	buildFenceLine(
		plotModel,
		"FenceFrontR",
		baseCenter + Vector3.new(8, 0.28, -half + 0.5),
		baseCenter + Vector3.new(half - 0.5, 0.28, -half + 0.5),
		3.6
	)

	-- OwnerSign archway right at front gate (-Z side, readable from Promenade)
	local gateZ = baseCenter.Z - half + 0.6
	makePart({
		Name = "GatePillarL",
		Size = Vector3.new(1.4, 9.2, 1.4),
		CFrame = CFrame.new(centerX - 8, 4.6, gateZ),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Parent = plotModel,
	})
	makePart({
		Name = "GatePillarR",
		Size = Vector3.new(1.4, 9.2, 1.4),
		CFrame = CFrame.new(centerX + 8, 4.6, gateZ),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Parent = plotModel,
	})
	local ownerSign = makePart({
		Name = "OwnerSign",
		Size = Vector3.new(16.6, 3.2, 0.9),
		CFrame = CFrame.new(centerX, 9.8, gateZ),
		Color = PALETTE.WhiteCloud,
		Parent = plotModel,
	})
	createSurfaceSign(
		ownerSign,
		Enum.NormalId.Front,
		string.format("PLOT #%d — OPEN", plotIndex),
		"100% SAFE HOME · ZERO THEFT ZONE",
		PALETTE.PastelMint
	)
	createSurfaceSign(
		ownerSign,
		Enum.NormalId.Back,
		string.format("PLOT #%d — OPEN", plotIndex),
		"100% SAFE HOME · ZERO THEFT ZONE",
		PALETTE.PastelMint
	)

	-- Home SpawnPad facing -Z (straight out toward SkyRings & EscapeTrack!)
	local spawnPad = makePart({
		Name = "SpawnPad",
		Size = Vector3.new(9, 0.45, 9),
		CFrame = CFrame.new(baseCenter + Vector3.new(0, 0.45, -13)),
		Color = PALETTE.PastelSky,
		Parent = plotModel,
	})
	plotModel.PrimaryPart = spawnPad

	-- 3 Egg Incubators (Left Wing of Plot) with Glass Domes & Live Timer Billboards
	for slot = 1, 3 do
		local incZ = baseCenter.Z - 4 + (slot - 1) * 9.5
		local incPos = Vector3.new(centerX - 14.5, 0.28, incZ)
		local incModel = Instance.new("Model")
		incModel.Name = "EggIncubator_" .. tostring(slot)
		incModel:SetAttribute("PlotIndex", plotIndex)
		incModel:SetAttribute("SlotIndex", slot)
		incModel.Parent = plotModel

		local pedestal = makePart({
			Name = "Pedestal",
			Size = Vector3.new(6.2, 1.8, 6.2),
			CFrame = CFrame.new(incPos + Vector3.new(0, 0.9, 0)),
			Color = PALETTE.WhiteCloud,
			Parent = incModel,
		})
		makePart({
			Name = "NeonRing",
			Size = Vector3.new(6.5, 0.28, 6.5),
			CFrame = CFrame.new(incPos + Vector3.new(0, 1.82, 0)),
			Color = PALETTE.PastelMint,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = incModel,
		})
		makePart({
			Name = "GlassDome",
			Size = Vector3.new(4.6, 5.2, 4.6),
			CFrame = CFrame.new(incPos + Vector3.new(0, 4.5, 0)),
			Color = PALETTE.Glass,
			Material = Enum.Material.Glass,
			Transparency = 0.68,
			CanCollide = false,
			Parent = incModel,
		})
		local eggAnchor = makePart({
			Name = "EggAnchor",
			Size = Vector3.new(2.2, 2.8, 2.2),
			CFrame = CFrame.new(incPos + Vector3.new(0, 3.6, 0)),
			Color = PALETTE.GoldGlow,
			Shape = Enum.PartType.Ball,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Parent = incModel,
		})
		incModel.PrimaryPart = pedestal

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "IncubatorPrompt"
		prompt.ActionText = "Hatch / Claim Egg"
		prompt.ObjectText = string.format("Incubator #%d", slot)
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = pedestal

		createBillboard(
			eggAnchor,
			"TimerGui",
			Vector2.new(8.2, 2.6),
			Vector3.new(0, 4.2, 0),
			string.format("INCUBATOR #%d", slot),
			"EMPTY — Bring an Egg!",
			PALETTE.PastelMint
		)
	end

	-- Fenced PetEnclosure (Right-Back Wing of Plot) where hatched pets roam peacefully
	local enclosure = Instance.new("Folder")
	enclosure.Name = "PetEnclosure"
	enclosure.Parent = plotModel

	local penCenter = baseCenter + Vector3.new(7.5, 0.28, 6.5)
	local penSize = Vector3.new(23, 0.24, 24)
	makePart({
		Name = "BoundsPart",
		Size = penSize,
		CFrame = CFrame.new(penCenter + Vector3.new(0, 0.12, 0)),
		Color = Color3.fromRGB(122, 224, 118),
		Material = Enum.Material.Grass,
		Parent = enclosure,
	})
	local penHalfX = penSize.X * 0.5
	local penHalfZ = penSize.Z * 0.5
	buildFenceLine(
		enclosure,
		"PenWest",
		penCenter + Vector3.new(-penHalfX, 0.24, -penHalfZ),
		penCenter + Vector3.new(-penHalfX, 0.24, penHalfZ),
		2.4
	)
	buildFenceLine(
		enclosure,
		"PenNorth",
		penCenter + Vector3.new(-penHalfX, 0.24, -penHalfZ),
		penCenter + Vector3.new(penHalfX, 0.24, -penHalfZ),
		2.4
	)

	-- CashCollector Chest (Right-Front Wing of Plot, super convenient right next to SpawnPad)
	local collectorPos = baseCenter + Vector3.new(13.5, 0.28, -12.5)
	local collectorModel = Instance.new("Model")
	collectorModel.Name = "CashCollector"
	collectorModel:SetAttribute("PlotIndex", plotIndex)
	collectorModel.Parent = plotModel

	local collectPad = makePart({
		Name = "CollectPad",
		Size = Vector3.new(8.2, 0.55, 8.2),
		CFrame = CFrame.new(collectorPos + Vector3.new(0, 0.275, 0)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Parent = collectorModel,
	})
	local chestBody = makePart({
		Name = "ChestBody",
		Size = Vector3.new(5.2, 3.2, 3.6),
		CFrame = CFrame.new(collectorPos + Vector3.new(0, 2.15, 0)),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Parent = collectorModel,
	})
	makePart({
		Name = "ChestTrim",
		Size = Vector3.new(5.5, 0.65, 3.9),
		CFrame = CFrame.new(collectorPos + Vector3.new(0, 3.65, 0)),
		Color = PALETTE.GoldChest,
		Material = Enum.Material.Metal,
		Parent = collectorModel,
	})
	collectorModel.PrimaryPart = collectPad

	local collectPrompt = Instance.new("ProximityPrompt")
	collectPrompt.Name = "CollectCashPrompt"
	collectPrompt.ActionText = "Collect Cash"
	collectPrompt.ObjectText = "Safe Cash Chest"
	collectPrompt.HoldDuration = 0
	collectPrompt.MaxActivationDistance = 12
	collectPrompt.RequiresLineOfSight = false
	collectPrompt.Parent = chestBody

	createBillboard(
		chestBody,
		"CollectorGui",
		Vector2.new(11, 3.6),
		Vector3.new(0, 5.0, 0),
		"$0 / $0",
		"8m Storage Cap · 1x Rate",
		PALETTE.GoldGlow
	)
end

local function buildPromenadeKiosk(
	parent: Instance,
	name: string,
	tagName: string,
	pos: Vector3,
	roofColor: Color3,
	title: string,
	subtitle: string,
	promptAction: string
)
	local kiosk = Instance.new("Model")
	kiosk.Name = name
	kiosk.Parent = parent

	makePart({
		Name = "Deck",
		Size = Vector3.new(18, 0.6, 12),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)),
		Color = PALETTE.WhiteCloud,
		Parent = kiosk,
	})
	for _, ox in { -7.5, 7.5 } do
		for _, oz in { -4.5, 4.5 } do
			makePart({
				Name = "Pillar",
				Size = Vector3.new(1.1, 9.6, 1.1),
				CFrame = CFrame.new(pos + Vector3.new(ox, 5.4, oz)),
				Color = PALETTE.Wood,
				Material = Enum.Material.Wood,
				Parent = kiosk,
			})
		end
	end
	makePart({
		Name = "CanopyRoof",
		Size = Vector3.new(19.6, 1.5, 13.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 10.6, 0)),
		Color = roofColor,
		Parent = kiosk,
	})

	local counter = makePart({
		Name = "Counter",
		Size = Vector3.new(13.5, 3.6, 3.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.4, 0)),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Parent = kiosk,
	})
	kiosk.PrimaryPart = counter
	CollectionService:AddTag(counter, tagName)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name .. "_Prompt"
	prompt.ActionText = promptAction
	prompt.ObjectText = title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 15
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	createBillboard(
		counter,
		"KioskSign",
		Vector2.new(14, 3.8),
		Vector3.new(0, 10.6, 0),
		title,
		subtitle,
		roofColor
	)
end

local function buildGlobalMythicBoard(parent: Instance)
	-- Placed at Promenade center (X = 0, Z = 27) — elevated & wide so every plot sees it clearly,
	-- while keeping a clean high sightline underneath toward SkyRings and EscapeTrack!
	local boardModel = Instance.new("Model")
	boardModel.Name = "GlobalMythicTimer"
	boardModel.Parent = parent

	local center = Vector3.new(0, 0, 27)
	makePart({
		Name = "LeftPylon",
		Size = Vector3.new(2.2, 16, 2.2),
		CFrame = CFrame.new(center + Vector3.new(-15, 8, 0)),
		Color = PALETTE.WhiteCloud,
		Parent = boardModel,
	})
	makePart({
		Name = "RightPylon",
		Size = Vector3.new(2.2, 16, 2.2),
		CFrame = CFrame.new(center + Vector3.new(15, 8, 0)),
		Color = PALETTE.WhiteCloud,
		Parent = boardModel,
	})

	local screen = makePart({
		Name = "TimerScreen",
		Size = Vector3.new(32, 9.5, 1.8),
		CFrame = CFrame.new(center + Vector3.new(0, 18.5, 0)),
		Color = Color3.fromRGB(22, 24, 38),
		Parent = boardModel,
	})
	boardModel.PrimaryPart = screen

	createSurfaceSign(
		screen,
		Enum.NormalId.Back,
		"MYTHIC SKY EGG IN 04:00",
		"TIER 4 (Y=1650) · 2 SHIELDS · $360/s · SHARED SERVER PRIZE",
		Color3.fromRGB(255, 110, 245)
	)
	createSurfaceSign(
		screen,
		Enum.NormalId.Front,
		"MYTHIC SKY EGG IN 04:00",
		"TIER 4 (Y=1650) · 2 SHIELDS · $360/s · SHARED SERVER PRIZE",
		Color3.fromRGB(255, 110, 245)
	)
end

local function buildExtractionZone(worldRoot: Folder)
	local existing = worldRoot:FindFirstChild("ExtractionZone")
	if existing then
		existing:Destroy()
	end

	local extFolder = Instance.new("Folder")
	extFolder.Name = "ExtractionZone"
	extFolder.Parent = worldRoot

	-- 3 parallel gold-white portals along the front edge of the Safe Zone (Z = 2)
	-- matching Sector 4's High (wall-kick), Mid (slide), and Low (wide ramp) branches.
	local portalSpecs = {
		{
			Name = "ExtractionPortal_High",
			Branch = "High",
			Pos = Vector3.new(-28, 16, 2),
			Label = "EXTRACTION — HIGH",
			Sub = "Fastest Wall-Kick Route",
		},
		{
			Name = "ExtractionPortal_Mid",
			Branch = "Mid",
			Pos = Vector3.new(0, 6, 2),
			Label = "EXTRACTION — MID",
			Sub = "Slide-Gate Route",
		},
		{
			Name = "ExtractionPortal_Low",
			Branch = "Low",
			Pos = Vector3.new(28, 0, 2),
			Label = "EXTRACTION — LOW",
			Sub = "Wide Ramp (High Ambush Risk)",
		},
	}

	for _, spec in portalSpecs do
		local pModel = Instance.new("Model")
		pModel.Name = spec.Name
		pModel:SetAttribute("Branch", spec.Branch)
		pModel.Parent = extFolder

		local p = spec.Pos
		local width = 14
		local height = 14

		-- Supporting deck underneath elevated portals
		if p.Y > 0.1 then
			makePart({
				Name = "LandingDeck",
				Size = Vector3.new(width + 6, 1.5, 10),
				CFrame = CFrame.new(p + Vector3.new(0, -0.75, 2)),
				Color = PALETTE.WhiteCloud,
				Parent = pModel,
			})
			makePart({
				Name = "SupportColumn",
				Size = Vector3.new(4, p.Y, 4),
				CFrame = CFrame.new(p.X, p.Y * 0.5, p.Z + 3),
				Color = PALETTE.Cliff,
				Parent = pModel,
			})
		end

		-- Gold-white glowing portal arch
		makePart({
			Name = "PillarL",
			Size = Vector3.new(2.4, height, 2.8),
			CFrame = CFrame.new(p + Vector3.new(-(width * 0.5 + 1.2), height * 0.5, 0)),
			Color = PALETTE.WhiteCloud,
			Parent = pModel,
		})
		makePart({
			Name = "PillarR",
			Size = Vector3.new(2.4, height, 2.8),
			CFrame = CFrame.new(p + Vector3.new(width * 0.5 + 1.2, height * 0.5, 0)),
			Color = PALETTE.WhiteCloud,
			Parent = pModel,
		})
		makePart({
			Name = "TopArch",
			Size = Vector3.new(width + 5.2, 2.6, 3.2),
			CFrame = CFrame.new(p + Vector3.new(0, height + 1.3, 0)),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			Parent = pModel,
		})

		-- Trigger curtain tagged ExtractionPortal
		local curtain = makePart({
			Name = "PortalTrigger",
			Size = Vector3.new(width, height, 3.2),
			CFrame = CFrame.new(p + Vector3.new(0, height * 0.5, 0)),
			Color = PALETTE.GoldGlow,
			Material = Enum.Material.Neon,
			Transparency = 0.38,
			CanCollide = false,
			Parent = pModel,
		})
		curtain:SetAttribute("Branch", spec.Branch)
		curtain:SetAttribute("PortalName", spec.Name)
		CollectionService:AddTag(curtain, "ExtractionPortal")
		pModel.PrimaryPart = curtain

		createBillboard(
			curtain,
			"PortalSign",
			Vector2.new(13, 3.5),
			Vector3.new(0, height * 0.5 + 4.8, 0),
			spec.Label,
			spec.Sub,
			PALETTE.GoldGlow
		)

		-- Exact 22-stud NoCampZone directly in front (-Z side) of each Extraction portal
		local noCamp = makePart({
			Name = spec.Name .. "_NoCampZone",
			Size = Vector3.new(width + 6, 16, 22),
			CFrame = CFrame.new(p + Vector3.new(0, 8, -12.6)),
			Color = PALETTE.NoCampTint,
			Material = Enum.Material.ForceField,
			Transparency = 0.86,
			CanCollide = false,
			Parent = pModel,
		})
		noCamp:SetAttribute("PortalName", spec.Name)
		noCamp:SetAttribute("Branch", spec.Branch)
		CollectionService:AddTag(noCamp, "NoCampZone")
	end
end

local LobbyWorldBuilder = {}

function LobbyWorldBuilder.Build(worldRoot: Folder)
	local existingLobby = worldRoot:FindFirstChild("Lobby")
	if existingLobby then
		existingLobby:Destroy()
	end

	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "Lobby"
	lobbyFolder.Parent = worldRoot

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = lobbyFolder

	local shopsFolder = Instance.new("Folder")
	shopsFolder.Name = "Shops"
	shopsFolder.Parent = lobbyFolder

	-- 1. Main Safe Home Lobby Terrain (X = -220..+220, Z = 0..+110, top surface at Y = 0)
	makePart({
		Name = "LobbyGrassDeck",
		Size = Vector3.new(440, 4, 110),
		CFrame = CFrame.new(0, -2, 55),
		Color = PALETTE.Grass,
		Material = Enum.Material.Grass,
		Parent = lobbyFolder,
	})
	-- Grounded sunlit canyon cliff strata extending downward (no paper-thin floating slabs!)
	makePart({
		Name = "LobbyCliffUpper",
		Size = Vector3.new(432, 24, 104),
		CFrame = CFrame.new(0, -16, 55),
		Color = PALETTE.Cliff,
		Material = Enum.Material.Sandstone,
		CanCollide = false,
		CanQuery = false,
		Parent = lobbyFolder,
	})
	makePart({
		Name = "LobbyCliffLower",
		Size = Vector3.new(410, 46, 92),
		CFrame = CFrame.new(0, -51, 55),
		Color = PALETTE.CliffDeep,
		Material = Enum.Material.Sandstone,
		CanCollide = false,
		CanQuery = false,
		Parent = lobbyFolder,
	})

	-- Open Sunny Promenade Walkway (Z = 2..50) with clear sightlines to SkyRings & EscapeTrack
	makePart({
		Name = "PromenadeWalkway",
		Size = Vector3.new(426, 0.16, 48),
		CFrame = CFrame.new(0, 0.08, 26),
		Color = PALETTE.Promenade,
		Material = Enum.Material.SmoothPlastic,
		Parent = lobbyFolder,
	})

	-- Back & Side wooden fences (Front Z = 0 stays completely open toward Border & Jump Zone!)
	buildFenceLine(
		lobbyFolder,
		"LobbyBackFence",
		Vector3.new(-218, 0, 108),
		Vector3.new(218, 0, 108),
		4.2
	)
	buildFenceLine(
		lobbyFolder,
		"LobbyWestFence",
		Vector3.new(-218, 0, 2),
		Vector3.new(-218, 0, 108),
		4.2
	)
	buildFenceLine(
		lobbyFolder,
		"LobbyEastFence",
		Vector3.new(218, 0, 2),
		Vector3.new(218, 0, 108),
		4.2
	)

	-- Fallback Lobby SpawnLocation (PlotAndEconomyService pivots players to their own Plot SpawnPad)
	local lobbySpawn = Instance.new("SpawnLocation")
	lobbySpawn.Name = "LobbySpawn"
	lobbySpawn.Size = Vector3.new(12, 0.5, 12)
	lobbySpawn.CFrame = CFrame.new(0, 0.25, 42)
	lobbySpawn.Anchored = true
	lobbySpawn.Neutral = true
	lobbySpawn.Duration = 0
	lobbySpawn.Color = PALETTE.PastelSky
	lobbySpawn.Material = Enum.Material.SmoothPlastic
	lobbySpawn.Parent = lobbyFolder

	-- 2. 8 Identical Side-by-Side Safe Home Plots (Plot_1 .. Plot_8)
	for i = 1, PLOT_COUNT do
		local cx = FIRST_PLOT_X + (i - 1) * PLOT_STEP
		buildPlayerPlot(plotsFolder, i, cx)
	end

	-- 3. Central Promenade Shops, Egg Index & Giant Global Mythic Timer Board (Z = 18..36)
	buildPromenadeKiosk(
		shopsFolder,
		"Shop_Legs",
		"Shop_Legs",
		Vector3.new(-54, 0.16, 27),
		PALETTE.PastelMint,
		"BUNNY LEGS SHOP",
		"Bounce · Air Control · Luck (0 Run-Speed P2W!)",
		"Open Legs Shop"
	)
	buildPromenadeKiosk(
		shopsFolder,
		"Shop_Gear",
		"Shop_Gear",
		Vector3.new(54, 0.16, 27),
		PALETTE.PastelCoral,
		"GEAR & TRAILS SHOP",
		"Carrot Bat · Sticky Cabbage · Trails",
		"Open Gear Shop"
	)
	buildPromenadeKiosk(
		shopsFolder,
		"Board_EggIndex",
		"Board_EggIndex",
		Vector3.new(0, 0.16, 36),
		PALETTE.PastelLav,
		"EGG INDEX",
		"Common · Rare · Epic · Legendary · Mythic",
		"Open Egg Index"
	)
	buildGlobalMythicBoard(lobbyFolder)

	-- 4. ExtractionZone (3 gold-white portals + 22-stud NoCampZones)
	buildExtractionZone(worldRoot)
end

return table.freeze(LobbyWorldBuilder)
