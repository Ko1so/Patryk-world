--!strict
-- Lane A (LOBBY): Steal-an-Egg Valley Lobby Overhaul (M9: L1-02, L1-03, L1-04).
-- Spacious 520x240 sunny checkered-grass meadow valley (X=-260..+260, Z=0..+240),
-- terraced green canyon hills, organic stepping-stone paths, 8 airy 56x56 X-braced ranch plots
-- with glowing circular Safe Pet Meadows, striped-awning simulator booths with bold floating
-- 3D text, Hero Golden Bunny courtyard monument, Global Mythic Timer, and 3 Extraction Portals.
-- Preserves exact Z=0 alignment with Lane B (BorderAndJumpZone) & ExtractionZone.

local CollectionService = game:GetService("CollectionService")

local PALETTE = {
	GrassLight = Color3.fromRGB(126, 224, 78),
	GrassDark = Color3.fromRGB(106, 206, 66),
	HillGrass = Color3.fromRGB(92, 194, 58),
	HillGrassTop = Color3.fromRGB(116, 218, 72),
	CliffDirt = Color3.fromRGB(184, 134, 86),
	CliffDeep = Color3.fromRGB(148, 102, 66),
	SteppingStone = Color3.fromRGB(232, 236, 240),
	SteppingStoneAlt = Color3.fromRGB(218, 224, 230),
	CedarWood = Color3.fromRGB(186, 114, 58),
	CedarDark = Color3.fromRGB(146, 86, 42),
	BoothWood = Color3.fromRGB(198, 134, 78),
	AwningYellow = Color3.fromRGB(255, 220, 62),
	AwningMint = Color3.fromRGB(92, 232, 178),
	AwningPurple = Color3.fromRGB(178, 126, 255),
	AwningWhite = Color3.fromRGB(252, 252, 255),
	PetMeadowGreen = Color3.fromRGB(76, 228, 112),
	PetMeadowRim = Color3.fromRGB(246, 252, 248),
	GoldGlow = Color3.fromRGB(255, 215, 76),
	GoldMetal = Color3.fromRGB(245, 192, 48),
	SkyPadBlue = Color3.fromRGB(98, 198, 255),
	Glass = Color3.fromRGB(205, 238, 255),
	NoCampTint = Color3.fromRGB(255, 145, 70),
	TreeTrunk = Color3.fromRGB(132, 84, 48),
	TreeLeafA = Color3.fromRGB(74, 188, 62),
	TreeLeafB = Color3.fromRGB(98, 212, 74),
}

local PLOT_SIZE = 56

type PlotPlacement = {
	Index: number,
	Center: Vector3,
	YawDeg: number, -- Local -Z points out the front gate into the Courtyard!
}

-- 8 spacious 56x56 ranch plots arranged in a wide, airy U-courtyard (280x160 open center lawn!)
local PLOT_PLACEMENTS: { PlotPlacement } = {
	-- West Wing (facing East into Courtyard; 16-stud lush alleys between plots)
	{ Index = 1, Center = Vector3.new(-196, 0, 56), YawDeg = -90 },
	{ Index = 2, Center = Vector3.new(-196, 0, 128), YawDeg = -90 },
	{ Index = 3, Center = Vector3.new(-196, 0, 200), YawDeg = -90 },
	-- South Wing (facing North straight toward SkyRings & Mythic Pillar!)
	{ Index = 4, Center = Vector3.new(-52, 0, 200), YawDeg = 0 },
	{ Index = 5, Center = Vector3.new(52, 0, 200), YawDeg = 0 },
	-- East Wing (facing West into Courtyard)
	{ Index = 6, Center = Vector3.new(196, 0, 200), YawDeg = 90 },
	{ Index = 7, Center = Vector3.new(196, 0, 128), YawDeg = 90 },
	{ Index = 8, Center = Vector3.new(196, 0, 56), YawDeg = 90 },
}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CastShadow: boolean?,
	Shape: Enum.PartType?,
	TopSurface: Enum.SurfaceType?,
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
	if props.CastShadow ~= nil then
		part.CastShadow = props.CastShadow
	end
	part.TopSurface = props.TopSurface or Enum.SurfaceType.Smooth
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
)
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
	bg.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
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
end

-- Bold cartoon simulator floating text (exact "TRAILS SHOP" outlined floating look — no dark box!)
local function createFloatingTitle(
	parent: BasePart,
	name: string,
	offset: Vector3,
	title: string,
	subtitle: string,
	titleColor: Color3
)
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.fromScale(15.5, 4.4)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 160
	bb.Parent = parent

	local tLbl = Instance.new("TextLabel")
	tLbl.Name = "TitleLabel"
	tLbl.Size = UDim2.fromScale(1, 0.65)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = title
	tLbl.TextColor3 = titleColor
	tLbl.TextStrokeColor3 = Color3.fromRGB(28, 22, 16)
	tLbl.TextStrokeTransparency = 0
	tLbl.TextScaled = true
	tLbl.Parent = bb

	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "SubLabel"
	sLbl.Size = UDim2.fromScale(1, 0.34)
	sLbl.Position = UDim2.fromScale(0, 0.66)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = subtitle
	sLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	sLbl.TextStrokeColor3 = Color3.fromRGB(22, 26, 36)
	sLbl.TextStrokeTransparency = 0.05
	sLbl.TextScaled = true
	sLbl.Parent = bb
end

local function createBillboardCard(
	parent: BasePart,
	name: string,
	sizeScale: Vector2,
	offset: Vector3,
	title: string,
	subtitle: string,
	accent: Color3
)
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
	card.BackgroundTransparency = 0.14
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
end

-- Authentic Steal-an-Egg warm cedar X-braced ranch fence!
local function buildXBracedFence(
	parent: Instance,
	namePrefix: string,
	startPos: Vector3,
	endPos: Vector3,
	height: number
)
	local delta = endPos - startPos
	local len = delta.Magnitude
	if len < 1.0 then
		return
	end
	local mid = (startPos + endPos) * 0.5
	local lookCf = CFrame.lookAt(mid, endPos)

	-- Top & bottom horizontal cedar rails
	makePart({
		Name = namePrefix .. "_RailTop",
		Size = Vector3.new(0.42, 0.44, len),
		CFrame = lookCf * CFrame.new(0, height - 0.55, 0),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	makePart({
		Name = namePrefix .. "_RailBot",
		Size = Vector3.new(0.42, 0.44, len),
		CFrame = lookCf * CFrame.new(0, 0.95, 0),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		Parent = parent,
	})

	local bayCount = math.max(1, math.round(len / 9.5))
	local bayLen = len / bayCount
	local diagLen = math.sqrt(bayLen * bayLen + (height - 1.5) * (height - 1.5))
	local diagPitch = math.atan2(height - 1.5, bayLen)
	local midY = 0.95 + (height - 1.5) * 0.5

	for i = 0, bayCount do
		local p = startPos:Lerp(endPos, i / bayCount)
		makePart({
			Name = string.format("%s_Post_%d", namePrefix, i + 1),
			Size = Vector3.new(0.85, height + 0.35, 0.85),
			CFrame = CFrame.new(p + Vector3.new(0, (height + 0.35) * 0.5, 0)),
			Color = PALETTE.CedarDark,
			Material = Enum.Material.Wood,
			Parent = parent,
		})

		-- Diagonal X-crossbars inside each bay!
		if i < bayCount then
			local pNext = startPos:Lerp(endPos, (i + 1) / bayCount)
			local bayMid = (p + pNext) * 0.5
			local bayCf =
				CFrame.lookAt(bayMid + Vector3.new(0, midY, 0), pNext + Vector3.new(0, midY, 0))
			makePart({
				Name = string.format("%s_X1_%d", namePrefix, i + 1),
				Size = Vector3.new(0.28, 0.32, diagLen),
				CFrame = bayCf * CFrame.Angles(diagPitch, 0, 0),
				Color = PALETTE.CedarWood,
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = string.format("%s_X2_%d", namePrefix, i + 1),
				Size = Vector3.new(0.28, 0.32, diagLen),
				CFrame = bayCf * CFrame.Angles(-diagPitch, 0, 0),
				Color = PALETTE.CedarWood,
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end
end

local function buildStylizedTree(parent: Instance, pos: Vector3, scale: number)
	local trunkH = 9 * scale
	makePart({
		Name = "TreeTrunk",
		Size = Vector3.new(2.2 * scale, trunkH, 2.2 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH * 0.5, 0)),
		Color = PALETTE.TreeTrunk,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "TreeCanopy1",
		Size = Vector3.new(9.5 * scale, 5.2 * scale, 9.5 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH + 1.6 * scale, 0)),
		Color = PALETTE.TreeLeafA,
		TopSurface = Enum.SurfaceType.Studs,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "TreeCanopy2",
		Size = Vector3.new(6.8 * scale, 4.4 * scale, 6.8 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH + 5.6 * scale, 0))
			* CFrame.Angles(0, math.rad(28), 0),
		Color = PALETTE.TreeLeafB,
		TopSurface = Enum.SurfaceType.Studs,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function addSteppingStone(
	parent: Instance,
	pos: Vector3,
	radius: number,
	yawDeg: number,
	alt: boolean
)
	makePart({
		Name = "SteppingStone",
		Size = Vector3.new(0.24, radius * 2, radius * 1.78),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0))
			* CFrame.Angles(0, math.rad(yawDeg), math.rad(90)),
		Color = if alt then PALETTE.SteppingStoneAlt else PALETTE.SteppingStone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function buildSteppingStoneTrail(parent: Instance, a: Vector3, b: Vector3, spacing: number)
	local dist = (b - a).Magnitude
	local steps = math.max(2, math.floor(dist / spacing))
	local perp = (b - a).Unit:Cross(Vector3.yAxis)
	for i = 0, steps do
		local t = i / steps
		local jitter = ((i % 2 == 0) and 1 or -1) * 1.6
		local p = a:Lerp(b, t) + perp * jitter
		local rad = if i % 3 == 0 then 4.4 else 3.4
		addSteppingStone(parent, p, rad, (i * 37) % 180, i % 2 == 1)
	end
end

-- Spacious 56x56 X-braced ranch plot with glowing circular Safe Pet Meadow (L1-03)
local function buildRanchPlot(parent: Instance, placement: PlotPlacement)
	local plotIndex = placement.Index
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. tostring(plotIndex)
	plotModel:SetAttribute("PlotIndex", plotIndex)
	plotModel.Parent = parent

	local originCf = CFrame.new(placement.Center) * CFrame.Angles(0, math.rad(placement.YawDeg), 0)
	local half = PLOT_SIZE * 0.5 -- 28 studs

	local function toWorld(localPos: Vector3): Vector3
		return (originCf * CFrame.new(localPos)).Position
	end

	-- Plot subtle grass highlight pad (sits cleanly at Y=0.05..0.19)
	makePart({
		Name = "PlotFloor",
		Size = Vector3.new(PLOT_SIZE, 0.14, PLOT_SIZE),
		CFrame = originCf * CFrame.new(0, 0.12, 0),
		Color = PALETTE.GrassLight,
		TopSurface = Enum.SurfaceType.Studs,
		Parent = plotModel,
	})

	-- Warm cedar X-braced ranch perimeter fence (wide 18-stud front opening on local -Z)
	buildXBracedFence(
		plotModel,
		"FenceBack",
		toWorld(Vector3.new(-half, 0.18, half)),
		toWorld(Vector3.new(half, 0.18, half)),
		4.4
	)
	buildXBracedFence(
		plotModel,
		"FenceLeft",
		toWorld(Vector3.new(-half, 0.18, -half)),
		toWorld(Vector3.new(-half, 0.18, half)),
		4.4
	)
	buildXBracedFence(
		plotModel,
		"FenceRight",
		toWorld(Vector3.new(half, 0.18, -half)),
		toWorld(Vector3.new(half, 0.18, half)),
		4.4
	)
	buildXBracedFence(
		plotModel,
		"FenceFrontL",
		toWorld(Vector3.new(-half, 0.18, -half)),
		toWorld(Vector3.new(-9, 0.18, -half)),
		4.4
	)
	buildXBracedFence(
		plotModel,
		"FenceFrontR",
		toWorld(Vector3.new(9, 0.18, -half)),
		toWorld(Vector3.new(half, 0.18, -half)),
		4.4
	)

	-- Rustic Ranch Gate Archway + OwnerSign
	makePart({
		Name = "GatePillarL",
		Size = Vector3.new(1.5, 10.2, 1.5),
		CFrame = originCf * CFrame.new(-9, 5.1, -half),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Parent = plotModel,
	})
	makePart({
		Name = "GatePillarR",
		Size = Vector3.new(1.5, 10.2, 1.5),
		CFrame = originCf * CFrame.new(9, 5.1, -half),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Parent = plotModel,
	})
	local ownerSign = makePart({
		Name = "OwnerSign",
		Size = Vector3.new(19.2, 3.4, 1.0),
		CFrame = originCf * CFrame.new(0, 10.8, -half),
		Color = PALETTE.CedarWood,
		Material = Enum.Material.Wood,
		Parent = plotModel,
	})
	createSurfaceSign(
		ownerSign,
		Enum.NormalId.Front,
		string.format("PLOT #%d — OPEN", plotIndex),
		"100% SAFE HOME · ZERO THEFT",
		PALETTE.AwningMint
	)
	createSurfaceSign(
		ownerSign,
		Enum.NormalId.Back,
		string.format("PLOT #%d — OPEN", plotIndex),
		"100% SAFE HOME · ZERO THEFT",
		PALETTE.AwningMint
	)

	-- Home SpawnPad facing local -Z straight out into the sunny valley courtyard!
	local spawnPad = makePart({
		Name = "SpawnPad",
		Size = Vector3.new(9.5, 0.36, 9.5),
		CFrame = originCf * CFrame.new(0, 0.34, -18),
		Color = PALETTE.SkyPadBlue,
		Parent = plotModel,
	})
	plotModel.PrimaryPart = spawnPad

	-- Iconic Steal-an-Egg Glowing Circular Safe Pet Meadow Ring in the heart of the plot!
	local enclosure = Instance.new("Folder")
	enclosure.Name = "PetEnclosure"
	enclosure.Parent = plotModel

	local meadowCenter = originCf * CFrame.new(4, 0.24, 6)
	-- Crisp bright white outer outline ring (exact look from reference screenshot!)
	makePart({
		Name = "MeadowOutline",
		Size = Vector3.new(0.18, 33.4, 33.4),
		CFrame = meadowCenter * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PetMeadowRim,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = enclosure,
	})
	local meadowPad = makePart({
		Name = "BoundsPart",
		Size = Vector3.new(0.26, 31.6, 31.6),
		CFrame = meadowCenter * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PetMeadowGreen,
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Studs,
		Shape = Enum.PartType.Cylinder,
		Parent = enclosure,
	})
	-- Subtle celebratory sparkles inside the Safe Pet Meadow (auto-LOD'd by ZoneVisibilityController!)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "SafeMeadowSparkles"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 255, 190))
	sparkles.Size = NumberSequence.new(0.35, 0)
	sparkles.Lifetime = NumberRange.new(1.4, 2.4)
	sparkles.Rate = 10
	sparkles.Speed = NumberRange.new(1.5, 3.2)
	sparkles.SpreadAngle = Vector2.new(25, 25)
	sparkles.Parent = meadowPad

	-- 3 Sleek Glass-Dome Egg Incubators along the Left Wing of the plot
	for slot = 1, 3 do
		local incLocal = Vector3.new(-19.5, 0.2, -5 + (slot - 1) * 12)
		local incCf = originCf * CFrame.new(incLocal)
		local incModel = Instance.new("Model")
		incModel.Name = "EggIncubator_" .. tostring(slot)
		incModel:SetAttribute("PlotIndex", plotIndex)
		incModel:SetAttribute("SlotIndex", slot)
		incModel.Parent = plotModel

		local ped = makePart({
			Name = "Pedestal",
			Size = Vector3.new(2.0, 6.8, 6.8),
			CFrame = incCf * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.AwningWhite,
			Shape = Enum.PartType.Cylinder,
			Parent = incModel,
		})
		makePart({
			Name = "NeonRing",
			Size = Vector3.new(0.35, 7.2, 7.2),
			CFrame = incCf * CFrame.new(0, 2.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.AwningMint,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = incModel,
		})
		makePart({
			Name = "GlassDome",
			Size = Vector3.new(5.0, 5.6, 5.0),
			CFrame = incCf * CFrame.new(0, 4.7, 0),
			Color = PALETTE.Glass,
			Material = Enum.Material.Glass,
			Transparency = 0.68,
			CanCollide = false,
			Shape = Enum.PartType.Ball,
			Parent = incModel,
		})
		local eggAnchor = makePart({
			Name = "EggAnchor",
			Size = Vector3.new(2.4, 3.0, 2.4),
			CFrame = incCf * CFrame.new(0, 3.8, 0),
			Color = PALETTE.GoldGlow,
			Shape = Enum.PartType.Ball,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Parent = incModel,
		})
		incModel.PrimaryPart = ped

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "IncubatorPrompt"
		prompt.ActionText = "Hatch / Claim Egg"
		prompt.ObjectText = string.format("Incubator #%d", slot)
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 13
		prompt.RequiresLineOfSight = false
		prompt.Parent = ped

		createBillboardCard(
			eggAnchor,
			"TimerGui",
			Vector2.new(8.5, 2.6),
			Vector3.new(0, 4.4, 0),
			string.format("INCUBATOR #%d", slot),
			"EMPTY — Bring an Egg!",
			PALETTE.AwningMint
		)
	end

	-- Ornate Golden CashCollector Chest on a glowing circular ring right near the gate!
	local colCf = originCf * CFrame.new(17.5, 0.2, -16.5)
	local collectorModel = Instance.new("Model")
	collectorModel.Name = "CashCollector"
	collectorModel:SetAttribute("PlotIndex", plotIndex)
	collectorModel.Parent = plotModel

	local collectPad = makePart({
		Name = "CollectPad",
		Size = Vector3.new(0.42, 10.6, 10.6),
		CFrame = colCf * CFrame.new(0, 0.21, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = collectorModel,
	})
	local chestBody = makePart({
		Name = "ChestBody",
		Size = Vector3.new(5.6, 3.4, 3.8),
		CFrame = colCf * CFrame.new(0, 2.1, 0),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Parent = collectorModel,
	})
	makePart({
		Name = "ChestTrim",
		Size = Vector3.new(5.9, 0.72, 4.1),
		CFrame = colCf * CFrame.new(0, 3.7, 0),
		Color = PALETTE.GoldMetal,
		Material = Enum.Material.Metal,
		Parent = collectorModel,
	})
	collectorModel.PrimaryPart = collectPad

	local collectPrompt = Instance.new("ProximityPrompt")
	collectPrompt.Name = "CollectCashPrompt"
	collectPrompt.ActionText = "Collect Cash"
	collectPrompt.ObjectText = "Safe Cash Chest"
	collectPrompt.HoldDuration = 0
	collectPrompt.MaxActivationDistance = 13
	collectPrompt.RequiresLineOfSight = false
	collectPrompt.Parent = chestBody

	createBillboardCard(
		chestBody,
		"CollectorGui",
		Vector2.new(11.5, 3.6),
		Vector3.new(0, 5.2, 0),
		"$0 / $0",
		"8m Storage Cap · 1x Rate",
		PALETTE.GoldGlow
	)
end

-- Charming Steal-an-Egg wooden market booth with striped pitched awning roof & floating 3D title! (L1-04)
local function buildStripedMarketBooth(
	parent: Instance,
	name: string,
	tagName: string,
	pos: Vector3,
	yawDeg: number,
	stripeColor: Color3,
	title: string,
	subtitle: string,
	promptAction: string
)
	local booth = Instance.new("Model")
	booth.Name = name
	booth.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Glowing golden circular interact stand ring on the grass in front of the counter!
	makePart({
		Name = "StandRingOuter",
		Size = Vector3.new(0.24, 14.5, 14.5),
		CFrame = cf * CFrame.new(0, 0.14, -7.2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = booth,
	})
	makePart({
		Name = "StandRingInner",
		Size = Vector3.new(0.28, 12.2, 12.2),
		CFrame = cf * CFrame.new(0, 0.16, -7.2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GrassLight,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CanQuery = false,
		Parent = booth,
	})

	-- Wooden booth base & rustic counter
	makePart({
		Name = "BoothDeck",
		Size = Vector3.new(16, 0.7, 10),
		CFrame = cf * CFrame.new(0, 0.35, 0),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Parent = booth,
	})
	local counter = makePart({
		Name = "Counter",
		Size = Vector3.new(14.6, 3.8, 3.4),
		CFrame = cf * CFrame.new(0, 2.6, -2.4),
		Color = PALETTE.BoothWood,
		Material = Enum.Material.WoodPlanks,
		Parent = booth,
	})
	makePart({
		Name = "CounterTop",
		Size = Vector3.new(15.4, 0.55, 4.2),
		CFrame = cf * CFrame.new(0, 4.7, -2.4),
		Color = PALETTE.CedarDark,
		Material = Enum.Material.Wood,
		Parent = booth,
	})

	-- Corner wooden posts supporting the striped pitched awning
	for _, ox in { -6.8, 6.8 } do
		for _, oz in { -3.8, 3.8 } do
			makePart({
				Name = "Post",
				Size = Vector3.new(0.95, 10.6, 0.95),
				CFrame = cf * CFrame.new(ox, 5.7, oz),
				Color = PALETTE.CedarDark,
				Material = Enum.Material.Wood,
				Parent = booth,
			})
		end
	end

	-- Iconic 9-stripe pitched market awning (alternating bright color & crisp white!)
	local stripeCount = 9
	local totalW = 17.6
	local stripeW = totalW / stripeCount
	for i = 0, stripeCount - 1 do
		local xOff = -totalW * 0.5 + stripeW * (i + 0.5)
		local col = if i % 2 == 0 then stripeColor else PALETTE.AwningWhite
		-- Front pitched roof slope
		makePart({
			Name = "AwningFront_" .. tostring(i + 1),
			Size = Vector3.new(stripeW + 0.04, 0.65, 7.2),
			CFrame = cf * CFrame.new(xOff, 11.4, -2.6) * CFrame.Angles(math.rad(-20), 0, 0),
			Color = col,
			Parent = booth,
		})
		-- Back pitched roof slope
		makePart({
			Name = "AwningBack_" .. tostring(i + 1),
			Size = Vector3.new(stripeW + 0.04, 0.65, 7.2),
			CFrame = cf * CFrame.new(xOff, 11.4, 2.6) * CFrame.Angles(math.rad(20), 0, 0),
			Color = col,
			Parent = booth,
		})
	end

	booth.PrimaryPart = counter
	CollectionService:AddTag(counter, tagName)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name .. "_Prompt"
	prompt.ActionText = promptAction
	prompt.ObjectText = title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	createFloatingTitle(
		counter,
		"FloatingShopTitle",
		Vector3.new(0, 12.6, 0),
		title,
		subtitle,
		stripeColor
	)
end

-- Hero Golden Bunny Courtyard Monument (focal landmark in the middle of the sunny valley!)
local function buildHeroBunnyMonument(parent: Instance, pos: Vector3)
	local mon = Instance.new("Model")
	mon.Name = "HeroBunnyMonument"
	mon.Parent = parent

	-- Stepped stone fountain plinth
	makePart({
		Name = "PlinthBase",
		Size = Vector3.new(1.4, 24, 24),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.SteppingStone,
		Shape = Enum.PartType.Cylinder,
		Parent = mon,
	})
	makePart({
		Name = "PlinthTop",
		Size = Vector3.new(1.6, 16, 16),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.AwningWhite,
		Shape = Enum.PartType.Cylinder,
		Parent = mon,
	})
	makePart({
		Name = "PlinthRing",
		Size = Vector3.new(0.4, 16.8, 16.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.95, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.GoldGlow,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mon,
	})

	-- Giant stylized Sigma Bunny Cube Statue facing -Z toward SkyRings!
	local body = makePart({
		Name = "StatueBody",
		Size = Vector3.new(7.4, 6.8, 7.0),
		CFrame = CFrame.new(pos + Vector3.new(0, 6.6, 0)),
		Color = Color3.fromRGB(36, 38, 44),
		Parent = mon,
	})
	for _, sx in { -1, 1 } do
		makePart({
			Name = "StatueEar",
			Size = Vector3.new(2.0, 5.2, 1.2),
			CFrame = CFrame.new(pos + Vector3.new(sx * 2.0, 12.2, 0))
				* CFrame.Angles(0, 0, math.rad(-sx * 10)),
			Color = Color3.fromRGB(36, 38, 44),
			Parent = mon,
		})
	end
	makePart({
		Name = "StatueShades",
		Size = Vector3.new(8.0, 1.6, 0.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 7.6, -3.7)),
		Color = Color3.fromRGB(14, 14, 18),
		Parent = mon,
	})
	makePart({
		Name = "StatueGoldChain",
		Size = Vector3.new(6.8, 1.0, 0.9),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.8, -3.6)),
		Color = PALETTE.GoldMetal,
		Material = Enum.Material.Metal,
		Parent = mon,
	})

	createFloatingTitle(
		body,
		"MonumentTitle",
		Vector3.new(0, 11.4, 0),
		"PUPUPOMPPU VALLEY",
		"100% Safe Home · Jump the Border for Sky Eggs!",
		PALETTE.GoldGlow
	)
end

-- Terraced green canyon walls & hillsides framing the East, West & South edges of the valley! (L1-02)
local function buildTerracedValleyHills(parent: Instance)
	local hills = Instance.new("Folder")
	hills.Name = "ValleyHills"
	hills.Parent = parent

	local hillSpecs = {
		-- West terraced hills (X = -278..-248)
		{ Pos = Vector3.new(-264, 9, 125), Size = Vector3.new(34, 18, 250), DirtH = 14 },
		{ Pos = Vector3.new(-284, 22, 130), Size = Vector3.new(28, 26, 236), DirtH = 22 },
		-- East terraced hills (X = +248..+278)
		{ Pos = Vector3.new(264, 9, 125), Size = Vector3.new(34, 18, 250), DirtH = 14 },
		{ Pos = Vector3.new(284, 22, 130), Size = Vector3.new(28, 26, 236), DirtH = 22 },
		-- South terraced hills (Z = +240..+286)
		{ Pos = Vector3.new(0, 9, 256), Size = Vector3.new(540, 18, 34), DirtH = 14 },
		{ Pos = Vector3.new(0, 22, 276), Size = Vector3.new(570, 26, 28), DirtH = 22 },
	}

	for idx, h in hillSpecs do
		local dirtBottomY = h.Pos.Y - h.Size.Y * 0.5
		makePart({
			Name = "HillDirt_" .. tostring(idx),
			Size = Vector3.new(h.Size.X, h.DirtH, h.Size.Z),
			CFrame = CFrame.new(h.Pos.X, dirtBottomY + h.DirtH * 0.5, h.Pos.Z),
			Color = PALETTE.CliffDirt,
			Material = Enum.Material.SmoothPlastic,
			Parent = hills,
		})
		local grassH = h.Size.Y - h.DirtH
		makePart({
			Name = "HillGrass_" .. tostring(idx),
			Size = Vector3.new(h.Size.X + 1.5, grassH, h.Size.Z + 1.5),
			CFrame = CFrame.new(h.Pos.X, dirtBottomY + h.DirtH + grassH * 0.5, h.Pos.Z),
			Color = if idx % 2 == 0 then PALETTE.HillGrassTop else PALETTE.HillGrass,
			TopSurface = Enum.SurfaceType.Studs,
			Parent = hills,
		})
	end

	-- Cheerful blocky simulator trees along the valley hills & lawn corners
	local treeCoords = {
		{ Pos = Vector3.new(-254, 18, 32), Scale = 1.45 },
		{ Pos = Vector3.new(-258, 18, 108), Scale = 1.6 },
		{ Pos = Vector3.new(-254, 18, 188), Scale = 1.5 },
		{ Pos = Vector3.new(254, 18, 32), Scale = 1.45 },
		{ Pos = Vector3.new(258, 18, 108), Scale = 1.6 },
		{ Pos = Vector3.new(254, 18, 188), Scale = 1.5 },
		{ Pos = Vector3.new(-125, 18, 250), Scale = 1.65 },
		{ Pos = Vector3.new(0, 18, 250), Scale = 1.8 },
		{ Pos = Vector3.new(125, 18, 250), Scale = 1.65 },
		{ Pos = Vector3.new(-132, 0, 152), Scale = 1.15 },
		{ Pos = Vector3.new(132, 0, 152), Scale = 1.15 },
	}
	for _, tc in treeCoords do
		buildStylizedTree(hills, tc.Pos, tc.Scale)
	end
end

local function buildGlobalMythicBoard(parent: Instance)
	-- Tall open sky-arch at Z = 36 framing the view straight out toward SkyRings & Mythic Pillar!
	local boardModel = Instance.new("Model")
	boardModel.Name = "GlobalMythicTimer"
	boardModel.Parent = parent

	local center = Vector3.new(0, 0, 36)
	makePart({
		Name = "LeftPylon",
		Size = Vector3.new(2.4, 18, 2.4),
		CFrame = CFrame.new(center + Vector3.new(-16, 9, 0)),
		Color = PALETTE.AwningWhite,
		Parent = boardModel,
	})
	makePart({
		Name = "RightPylon",
		Size = Vector3.new(2.4, 18, 2.4),
		CFrame = CFrame.new(center + Vector3.new(16, 9, 0)),
		Color = PALETTE.AwningWhite,
		Parent = boardModel,
	})
	local screen = makePart({
		Name = "TimerScreen",
		Size = Vector3.new(34, 9.8, 1.8),
		CFrame = CFrame.new(center + Vector3.new(0, 20.5, 0)),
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
		local width, height = 14, 14

		if p.Y > 0.1 then
			makePart({
				Name = "LandingDeck",
				Size = Vector3.new(width + 6, 1.5, 10),
				CFrame = CFrame.new(p + Vector3.new(0, -0.75, 2)),
				Color = PALETTE.AwningWhite,
				Parent = pModel,
			})
			makePart({
				Name = "SupportColumn",
				Size = Vector3.new(4, p.Y, 4),
				CFrame = CFrame.new(p.X, p.Y * 0.5, p.Z + 3),
				Color = PALETTE.CliffDirt,
				Parent = pModel,
			})
		end

		makePart({
			Name = "PillarL",
			Size = Vector3.new(2.4, height, 2.8),
			CFrame = CFrame.new(p + Vector3.new(-(width * 0.5 + 1.2), height * 0.5, 0)),
			Color = PALETTE.AwningWhite,
			Parent = pModel,
		})
		makePart({
			Name = "PillarR",
			Size = Vector3.new(2.4, height, 2.8),
			CFrame = CFrame.new(p + Vector3.new(width * 0.5 + 1.2, height * 0.5, 0)),
			Color = PALETTE.AwningWhite,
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

		createFloatingTitle(
			curtain,
			"PortalSign",
			Vector3.new(0, height * 0.5 + 4.8, 0),
			spec.Label,
			spec.Sub,
			PALETTE.GoldGlow
		)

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

	local pathsFolder = Instance.new("Folder")
	pathsFolder.Name = "SteppingStones"
	pathsFolder.Parent = lobbyFolder

	-- 1. Spacious 520x240 Sunny Valley Base + Deep Grounded Earth Foundation
	makePart({
		Name = "LobbyBaseDeck",
		Size = Vector3.new(520, 4, 240),
		CFrame = CFrame.new(0, -2, 120),
		Color = PALETTE.GrassDark,
		TopSurface = Enum.SurfaceType.Studs,
		Parent = lobbyFolder,
	})
	makePart({
		Name = "LobbyCliffUpper",
		Size = Vector3.new(516, 24, 236),
		CFrame = CFrame.new(0, -16, 120),
		Color = PALETTE.CliffDirt,
		CanCollide = false,
		CanQuery = false,
		Parent = lobbyFolder,
	})
	makePart({
		Name = "LobbyCliffDeep",
		Size = Vector3.new(496, 48, 220),
		CFrame = CFrame.new(0, -52, 120),
		Color = PALETTE.CliffDeep,
		CanCollide = false,
		CanQuery = false,
		Parent = lobbyFolder,
	})

	-- Bright Checkered Lime/Emerald Studded Meadow Grass Tiles (lean 26x12 grid = only 156 accent tiles!)
	local tileFolder = Instance.new("Folder")
	tileFolder.Name = "CheckeredGrass"
	tileFolder.Parent = lobbyFolder
	local tileSize = 20
	for ix = 0, 25 do
		for iz = 0, 11 do
			if (ix + iz) % 2 == 0 then
				local tx = -250 + ix * tileSize
				local tz = 10 + iz * tileSize
				makePart({
					Name = "GrassTile",
					Size = Vector3.new(tileSize, 0.08, tileSize),
					CFrame = CFrame.new(tx, 0.04, tz),
					Color = PALETTE.GrassLight,
					TopSurface = Enum.SurfaceType.Studs,
					CanCollide = false,
					CanQuery = false,
					Parent = tileFolder,
				})
			end
		end
	end

	-- Organic Stepping-Stone Trails connecting Central Courtyard, Shops, Plots & Z=0 Border!
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(0, 0, 8), 11)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(-82, 0, 62), 11)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(82, 0, 62), 11)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(-82, 0, 134), 11)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(-155, 0, 128), 12)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(155, 0, 128), 12)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(-52, 0, 165), 11)
	buildSteppingStoneTrail(pathsFolder, Vector3.new(0, 0, 104), Vector3.new(52, 0, 165), 11)

	-- Fallback Lobby SpawnLocation inside the sunny Central Courtyard
	local lobbySpawn = Instance.new("SpawnLocation")
	lobbySpawn.Name = "LobbySpawn"
	lobbySpawn.Size = Vector3.new(12, 0.4, 12)
	lobbySpawn.CFrame = CFrame.new(0, 0.2, 74)
	lobbySpawn.Anchored = true
	lobbySpawn.Neutral = true
	lobbySpawn.Duration = 0
	lobbySpawn.Color = PALETTE.SkyPadBlue
	lobbySpawn.Material = Enum.Material.SmoothPlastic
	lobbySpawn.Parent = lobbyFolder

	-- 2. Terraced Green Canyon Hills & Stylized Trees enclosing East/West/South valley edges
	buildTerracedValleyHills(lobbyFolder)

	-- 3. 8 Spacious 56x56 X-Braced Ranch Plots with Glowing Circular Pet Meadows
	for _, placement in PLOT_PLACEMENTS do
		buildRanchPlot(plotsFolder, placement)
	end

	-- 4. Striped-Awning Simulator Market Booths & Hero Courtyard Landmarks
	buildStripedMarketBooth(
		shopsFolder,
		"Shop_Legs",
		"Shop_Legs",
		Vector3.new(-84, 0, 56),
		24,
		PALETTE.AwningMint,
		"LEGS SHOP",
		"Bounce · Air Control · Luck (0% Run P2W)",
		"Open Legs Shop"
	)
	buildStripedMarketBooth(
		shopsFolder,
		"Shop_Gear",
		"Shop_Gear",
		Vector3.new(84, 0, 56),
		-24,
		PALETTE.AwningYellow,
		"TRAILS & GEAR SHOP",
		"Carrot Bat · Sticky Cabbage · Trails",
		"Open Gear Shop"
	)
	buildStripedMarketBooth(
		shopsFolder,
		"Board_EggIndex",
		"Board_EggIndex",
		Vector3.new(-86, 0, 134),
		58,
		PALETTE.AwningPurple,
		"EGG INDEX",
		"Common · Rare · Epic · Legendary · Mythic",
		"Open Egg Index"
	)

	buildHeroBunnyMonument(lobbyFolder, Vector3.new(0, 0, 108))
	buildGlobalMythicBoard(lobbyFolder)

	-- 5. ExtractionZone (3 gold-white portals + 22-stud NoCampZones)
	buildExtractionZone(worldRoot)
end

return table.freeze(LobbyWorldBuilder)
