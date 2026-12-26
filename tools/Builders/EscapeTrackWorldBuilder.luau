--!strict
-- 6,400-Stud 5-Biome Themed Multi-Lane Escape Super-Highway (2x Portal Spacing = 1,280m each!)
-- + 5 Tiered Risk-vs-Reward Extraction Portals + 256 Synchronized TrackWaypoints.
--
-- Every time a runner passes an Extraction Portal, the entire world theme transforms:
--   Zone 1 (0m..1,280m)     -> ROYAL CASTLE & GRASSY MEADOWS   -> BRONZE GATE  (1.00x)
--   Zone 2 (1,280m..2,560m) -> METRO SKYLINE ROOFTOPS (CITY!)  -> SILVER GATE  (1.50x Silver)
--   Zone 3 (2,560m..3,840m) -> GOLDEN DESERT CANYON & PYRAMIDS -> GOLD GATE    (+1 Rarity, 2.25x)
--   Zone 4 (3,840m..5,120m) -> VOLCANIC OBSIDIAN CITADEL       -> DIAMOND GATE (+1 Rarity, 3.50x)
--   Zone 5 (5,120m..6,400m) -> CYBER NEON OVERDRIVE SPACEWAY   -> MYTHIC GATE  (+2 Rarity, 5.00x)
--
-- Follows SPEEDRUN_WORLD_DESIGN.md: grounded macro geometry, zero neon clutter on nature/stone/
-- desert terrain, clear landmarks, 3-4 weaving & merging lanes per biome, 60 FPS part budget.

local CollectionService = game:GetService("CollectionService")

local START_Z = -125
local DROPIN_LEN = 120 -- Z = -125 .. -245 (Y = 95 -> 22)
local HIGHWAY_Y = 22
local TOTAL_LENGTH = 6400
local DECK_THICKNESS = 2.8
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local WAYPOINT_COUNT = 256

local PALETTE = {
	-- Shared Parkour Readability (Tachyon Flow)
	WallRunCyan = Color3.fromRGB(0, 225, 255),
	WallRunBack = Color3.fromRGB(34, 46, 62),
	SlideYellow = Color3.fromRGB(255, 210, 0),
	SlideBlack = Color3.fromRGB(28, 30, 36),
	VaultAccent = Color3.fromRGB(255, 165, 55),
	VaultBody = Color3.fromRGB(238, 226, 204),
	BoostLime = Color3.fromRGB(80, 255, 90),
	NoCampTint = Color3.fromRGB(255, 145, 70),
	CloudStone = Color3.fromRGB(246, 248, 252),

	-- Zone 1: Royal Castle & Grassy Meadows
	CastleGrass = Color3.fromRGB(106, 202, 74),
	CastleDirt = Color3.fromRGB(146, 102, 68),
	CastleStone = Color3.fromRGB(168, 174, 182),
	CastleBrick = Color3.fromRGB(134, 140, 150),
	CastleWood = Color3.fromRGB(148, 96, 56),
	CastleBanner = Color3.fromRGB(214, 52, 64),
	TreeTrunk = Color3.fromRGB(118, 76, 44),
	TreeLeaf = Color3.fromRGB(72, 176, 62),
	BronzeAccent = Color3.fromRGB(205, 118, 48),

	-- Zone 2: Metro Skyline Rooftops (City!)
	RoofTar = Color3.fromRGB(84, 90, 102),
	RoofConcrete = Color3.fromRGB(218, 224, 232),
	RoofTrim = Color3.fromRGB(194, 202, 214),
	BldgFacadeA = Color3.fromRGB(64, 78, 98),
	BldgFacadeB = Color3.fromRGB(92, 108, 128),
	BldgFacadeC = Color3.fromRGB(132, 142, 156),
	WindowLit = Color3.fromRGB(165, 228, 255),
	WindowWarm = Color3.fromRGB(255, 234, 168),
	SkywalkGlass = Color3.fromRGB(160, 226, 255),
	CityRed = Color3.fromRGB(228, 62, 62),
	SteelBeam = Color3.fromRGB(72, 78, 88),
	SilverAccent = Color3.fromRGB(190, 224, 255),

	-- Zone 3: Golden Desert Canyon & Pyramids
	DesertSand = Color3.fromRGB(238, 202, 128),
	DesertStone = Color3.fromRGB(214, 162, 92),
	DesertCliff = Color3.fromRGB(178, 112, 66),
	DesertTemple = Color3.fromRGB(228, 186, 116),
	CactusGreen = Color3.fromRGB(68, 168, 72),
	OasisWater = Color3.fromRGB(48, 204, 228),
	GoldAccent = Color3.fromRGB(255, 212, 62),

	-- Zone 4: Volcanic Obsidian Citadel
	BasaltDeck = Color3.fromRGB(54, 52, 62),
	ObsidianRock = Color3.fromRGB(32, 30, 38),
	ForgeIron = Color3.fromRGB(88, 92, 104),
	LavaGlow = Color3.fromRGB(255, 92, 24),
	EmberOrange = Color3.fromRGB(255, 148, 36),
	DiamondAccent = Color3.fromRGB(72, 236, 255),

	-- Zone 5: Cyber Neon Overdrive
	CyberMatte = Color3.fromRGB(22, 24, 34),
	CyberDeck = Color3.fromRGB(34, 38, 54),
	CyberTower = Color3.fromRGB(18, 20, 30),
	CyberCyan = Color3.fromRGB(0, 238, 255),
	MythicAccent = Color3.fromRGB(255, 88, 244),
}

type PortalTierSpec = {
	Tier: number,
	Name: string,
	Label: string,
	BiomeName: string,
	NextBiomeNote: string,
	DistanceStuds: number,
	PlazaHalfWidth: number,
	PlazaColor: Color3,
	PlazaMaterial: Enum.Material,
	QualityMultiplier: number,
	RarityBoost: number,
	TierPrefix: string,
	HeatDurationMult: number,
	Side: "East" | "West" | "Center",
	Color: Color3,
	Subtitle: string,
}

local PORTAL_TIERS: { PortalTierSpec } = {
	{
		Tier = 1,
		Name = "ExtractionPortal_Tier1_Bronze",
		Label = "BRONZE GATE (1,280m)",
		BiomeName = "CASTLE MEADOWS",
		NextBiomeNote = "ENTERING: METRO ROOFTOPS (CITY)!",
		DistanceStuds = 1280,
		PlazaHalfWidth = 44,
		PlazaColor = PALETTE.CastleStone,
		PlazaMaterial = Enum.Material.Cobblestone,
		QualityMultiplier = 1.0,
		RarityBoost = 0,
		TierPrefix = "",
		HeatDurationMult = 1.0,
		Side = "East",
		Color = PALETTE.BronzeAccent,
		Subtitle = "SAFE EXIT 1.0x Pet · Keep Running into CITY ROOFTOPS (1.5x)!",
	},
	{
		Tier = 2,
		Name = "ExtractionPortal_Tier2_Silver",
		Label = "SILVER GATE (2,560m)",
		BiomeName = "METRO ROOFTOPS",
		NextBiomeNote = "ENTERING: GOLDEN DESERT CANYON!",
		DistanceStuds = 2560,
		PlazaHalfWidth = 46,
		PlazaColor = PALETTE.RoofConcrete,
		PlazaMaterial = Enum.Material.Concrete,
		QualityMultiplier = 1.5,
		RarityBoost = 0,
		TierPrefix = "Silver ",
		HeatDurationMult = 1.25,
		Side = "West",
		Color = PALETTE.SilverAccent,
		Subtitle = "1.5x SILVER PET · Keep Running into DESERT CANYON (+1 Rarity)!",
	},
	{
		Tier = 3,
		Name = "ExtractionPortal_Tier3_Gold",
		Label = "GOLD GATE (3,840m)",
		BiomeName = "DESERT CANYON",
		NextBiomeNote = "ENTERING: VOLCANIC OBSIDIAN CITADEL!",
		DistanceStuds = 3840,
		PlazaHalfWidth = 50,
		PlazaColor = PALETTE.DesertTemple,
		PlazaMaterial = Enum.Material.Sandstone,
		QualityMultiplier = 2.25,
		RarityBoost = 1,
		TierPrefix = "Golden ",
		HeatDurationMult = 1.5,
		Side = "East",
		Color = PALETTE.GoldAccent,
		Subtitle = "+1 RARITY & 2.25x GOLDEN PET · Enter VOLCANIC CITADEL (3.5x)!",
	},
	{
		Tier = 4,
		Name = "ExtractionPortal_Tier4_Diamond",
		Label = "DIAMOND GATE (5,120m)",
		BiomeName = "VOLCANIC CITADEL",
		NextBiomeNote = "ENTERING: CYBER NEON OVERDRIVE!",
		DistanceStuds = 5120,
		PlazaHalfWidth = 50,
		PlazaColor = PALETTE.BasaltDeck,
		PlazaMaterial = Enum.Material.Slate,
		QualityMultiplier = 3.5,
		RarityBoost = 1,
		TierPrefix = "Diamond ",
		HeatDurationMult = 1.75,
		Side = "West",
		Color = PALETTE.DiamondAccent,
		Subtitle = "+1 RARITY & 3.5x DIAMOND PET · Enter CYBER OVERDRIVE (5.0x)!",
	},
	{
		Tier = 5,
		Name = "ExtractionPortal_Tier5_Mythic",
		Label = "MYTHIC END GATE (6,400m)",
		BiomeName = "CYBER OVERDRIVE",
		NextBiomeNote = "GRAND FINALE!",
		DistanceStuds = 6400,
		PlazaHalfWidth = 54,
		PlazaColor = PALETTE.CyberDeck,
		PlazaMaterial = Enum.Material.SmoothPlastic,
		QualityMultiplier = 5.0,
		RarityBoost = 2,
		TierPrefix = "Prismatic ",
		HeatDurationMult = 2.0,
		Side = "Center",
		Color = PALETTE.MythicAccent,
		Subtitle = "MAX REWARD! +2 RARITY & 5.0x PRISMATIC PET + 2x HEAT!",
	},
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
	part.Parent = props.Parent
	return part
end

local function createFloatingSign(
	parent: BasePart,
	offset: Vector3,
	title: string,
	subtitle: string,
	accent: Color3
)
	local bb = Instance.new("BillboardGui")
	bb.Name = "PortalBillboard"
	bb.Size = UDim2.fromScale(26, 7.0)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 540
	bb.Parent = parent

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.fromScale(1, 0.56)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = title
	tLbl.TextColor3 = accent
	tLbl.TextStrokeColor3 = Color3.fromRGB(16, 18, 26)
	tLbl.TextStrokeTransparency = 0
	tLbl.TextScaled = true
	tLbl.Parent = bb

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.fromScale(1, 0.36)
	sLbl.Position = UDim2.fromScale(0, 0.60)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = subtitle
	sLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	sLbl.TextStrokeColor3 = Color3.fromRGB(16, 18, 26)
	sLbl.TextStrokeTransparency = 0.05
	sLbl.TextScaled = true
	sLbl.Parent = bb
end

-- Straight lane deck with optional grounded under-mass (dirt cliff / skyscraper / sandstone / basalt)
local function addThemedDeck(
	parent: Instance,
	name: string,
	xCenter: number,
	yFloor: number,
	zFrom: number,
	zTo: number,
	width: number,
	topColor: Color3,
	topMaterial: Enum.Material,
	underColor: Color3?,
	underDepth: number?,
	neonRailColor: Color3?
)
	local len = math.abs(zFrom - zTo)
	if len < 1 then
		return
	end
	local midZ = (zFrom + zTo) * 0.5

	makePart({
		Name = name,
		Size = Vector3.new(width, DECK_THICKNESS, len),
		CFrame = CFrame.new(xCenter, yFloor - DECK_THICKNESS * 0.5, midZ),
		Color = topColor,
		Material = topMaterial,
		TopSurface = if topMaterial == Enum.Material.Grass
			then Enum.SurfaceType.Studs
			else Enum.SurfaceType.Smooth,
		Parent = parent,
	})

	if underColor and underDepth and underDepth > 0 then
		makePart({
			Name = name .. "_Base",
			Size = Vector3.new(math.max(4, width - 1.2), underDepth, math.max(4, len - 1.2)),
			CFrame = CFrame.new(xCenter, yFloor - DECK_THICKNESS - underDepth * 0.5, midZ),
			Color = underColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end

	if neonRailColor then
		for _, sx in { -1, 1 } do
			makePart({
				Name = name .. "_NeonRail",
				Size = Vector3.new(0.75, 0.55, len),
				CFrame = CFrame.new(xCenter + sx * (width * 0.5 + 0.38), yFloor + 0.08, midZ),
				Color = neonRailColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

-- Flush sloped ramp or diagonal crossover bridge connecting any two 3D floor points!
local function addFlushBridge(
	parent: Instance,
	name: string,
	startFloorPos: Vector3,
	endFloorPos: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material,
	neonRailColor: Color3?
)
	local delta = endFloorPos - startFloorPos
	local len = delta.Magnitude
	if len < 1 then
		return
	end
	local mid = (startFloorPos + endFloorPos) * 0.5
	local cf = CFrame.lookAt(mid, endFloorPos)

	makePart({
		Name = name,
		Size = Vector3.new(width, DECK_THICKNESS, len + 2.4),
		CFrame = cf * CFrame.new(0, -DECK_THICKNESS * 0.5, 0),
		Color = color,
		Material = material,
		Parent = parent,
	})

	if neonRailColor then
		for _, sx in { -1, 1 } do
			makePart({
				Name = name .. "_Rail",
				Size = Vector3.new(0.6, 0.45, len + 1.5),
				CFrame = cf * CFrame.new(sx * (width * 0.5 + 0.3), 0.1, 0),
				Color = neonRailColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

local function addBoostPad(
	parent: Instance,
	xCenter: number,
	zCenter: number,
	yFloor: number,
	length: number,
	width: number
)
	local boost = makePart({
		Name = "BoostRamp",
		Size = Vector3.new(width, 0.35, length),
		CFrame = CFrame.new(xCenter, yFloor + 0.18, zCenter),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	CollectionService:AddTag(boost, "BoostRamp")
end

local function addWallRunPanel(
	parent: Instance,
	xCenter: number,
	zCenter: number,
	yFloor: number,
	length: number,
	height: number,
	sideSign: number,
	laneHalfWidth: number,
	bodyColor: Color3?,
	stripeColor: Color3?
)
	local wallX = xCenter + sideSign * (laneHalfWidth + 1.2)
	local wall = makePart({
		Name = if sideSign < 0 then "WallRunLeft" else "WallRunRight",
		Size = Vector3.new(2.4, height, length),
		CFrame = CFrame.new(wallX, yFloor + height * 0.5, zCenter),
		Color = bodyColor or PALETTE.WallRunBack,
		Parent = parent,
	})
	CollectionService:AddTag(wall, "WallRun")

	local innerX = wallX - sideSign * 1.26
	for _, yRatio in { 0.18, 0.52, 0.84 } do
		makePart({
			Name = "WallRunStripe",
			Size = Vector3.new(0.18, 1.05, length - 1.5),
			CFrame = CFrame.new(innerX, yFloor + height * yRatio, zCenter),
			Color = stripeColor or PALETTE.WallRunCyan,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function addSlideGate(
	parent: Instance,
	xCenter: number,
	zCenter: number,
	yFloor: number,
	width: number,
	barColor: Color3?
)
	local barH = 4.6
	local barBottomY = yFloor + SLIDE_GATE_CLEARANCE
	local bar = makePart({
		Name = "SlideGate",
		Size = Vector3.new(width + 1.6, barH, 3.2),
		CFrame = CFrame.new(xCenter, barBottomY + barH * 0.5, zCenter),
		Color = barColor or PALETTE.SlideBlack,
		Parent = parent,
	})
	CollectionService:AddTag(bar, "SlideGate")

	makePart({
		Name = "SlideGateWarning",
		Size = Vector3.new(width + 1.8, 1.1, 3.45),
		CFrame = CFrame.new(xCenter, barBottomY + 0.55, zCenter),
		Color = PALETTE.SlideYellow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	for _, sx in { -1, 1 } do
		makePart({
			Name = "SlideGatePillar",
			Size = Vector3.new(1.8, barBottomY + barH - yFloor, 3.2),
			CFrame = CFrame.new(
				xCenter + sx * (width * 0.5 + 0.9),
				yFloor + (barBottomY + barH - yFloor) * 0.5,
				zCenter
			),
			Color = barColor or PALETTE.SlideBlack,
			Parent = parent,
		})
	end
end

local function addVaultBlock(
	parent: Instance,
	xCenter: number,
	zCenter: number,
	yFloor: number,
	width: number,
	bodyColor: Color3?
)
	local vault = makePart({
		Name = "VaultBlock",
		Size = Vector3.new(width, VAULT_BLOCK_HEIGHT, 3.4),
		CFrame = CFrame.new(xCenter, yFloor + VAULT_BLOCK_HEIGHT * 0.5, zCenter),
		Color = bodyColor or PALETTE.VaultBody,
		Parent = parent,
	})
	CollectionService:AddTag(vault, "VaultBlock")

	makePart({
		Name = "VaultTopStripe",
		Size = Vector3.new(width + 0.2, 0.45, 3.6),
		CFrame = CFrame.new(xCenter, yFloor + VAULT_BLOCK_HEIGHT + 0.1, zCenter),
		Color = PALETTE.VaultAccent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- =============================================================================
-- THEMED BIOME LANDMARK PROPS (CanCollide = false, CanQuery = false, 60 FPS!)
-- =============================================================================

-- Zone 1 Prop: Medieval Castle Watchtower with battlements & royal flag
local function addCastleWatchtower(parent: Instance, pos: Vector3, height: number)
	makePart({
		Name = "CastleTower",
		Size = Vector3.new(14, height + 65, 14),
		CFrame = CFrame.new(pos.X, pos.Y + (height - 65) * 0.5, pos.Z),
		Color = PALETTE.CastleStone,
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CastleTowerCrown",
		Size = Vector3.new(17, 5, 17),
		CFrame = CFrame.new(pos.X, pos.Y + height + 2.5, pos.Z),
		Color = PALETTE.CastleBrick,
		Material = Enum.Material.Brick,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CastleBanner",
		Size = Vector3.new(5, 12, 0.8),
		CFrame = CFrame.new(pos.X, pos.Y + height - 6, pos.Z + 7.5),
		Color = PALETTE.CastleBanner,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function addMeadowTree(parent: Instance, pos: Vector3)
	makePart({
		Name = "CastleTreeTrunk",
		Size = Vector3.new(2.6, 10, 2.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)),
		Color = PALETTE.TreeTrunk,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CastleTreeLeaf",
		Size = Vector3.new(10.5, 7.5, 10.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 12.5, 0)),
		Color = PALETTE.TreeLeaf,
		TopSurface = Enum.SurfaceType.Studs,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

-- Zone 2 Prop: Grounded City Skyscraper Rooftop Building (you run RIGHT ON TOP of its roof!)
local function addCityRooftopBuilding(
	parent: Instance,
	name: string,
	xCenter: number,
	yRoof: number,
	zFrom: number,
	zTo: number,
	width: number,
	facadeColor: Color3,
	addAntenna: boolean?
)
	local len = math.abs(zFrom - zTo)
	if len < 2 then
		return
	end
	local midZ = (zFrom + zTo) * 0.5
	local bldgDepth = 115

	-- Walkable tarred concrete rooftop deck
	makePart({
		Name = name .. "_RoofDeck",
		Size = Vector3.new(width, DECK_THICKNESS, len),
		CFrame = CFrame.new(xCenter, yRoof - DECK_THICKNESS * 0.5, midZ),
		Color = PALETTE.RoofTar,
		Material = Enum.Material.Concrete,
		Parent = parent,
	})
	-- Crisp white rooftop parapet edge ledges (Mirror's Edge style — non-collidable visual trim)
	for _, sx in { -1, 1 } do
		makePart({
			Name = name .. "_Parapet",
			Size = Vector3.new(1.1, 1.4, len),
			CFrame = CFrame.new(xCenter + sx * (width * 0.5 + 0.55), yRoof + 0.5, midZ),
			Color = PALETTE.RoofConcrete,
			Material = Enum.Material.Concrete,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
	-- Massive skyscraper body plunging down into the city streets below!
	makePart({
		Name = name .. "_Body",
		Size = Vector3.new(width + 1.6, bldgDepth, len - 0.8),
		CFrame = CFrame.new(xCenter, yRoof - DECK_THICKNESS - bldgDepth * 0.5, midZ),
		Color = facadeColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	-- Glowing city skyscraper window bands along the sides
	for _, yOff in { -14, -34, -56, -78 } do
		makePart({
			Name = name .. "_Windows",
			Size = Vector3.new(width + 2.1, 4.2, math.max(4, len - 6)),
			CFrame = CFrame.new(xCenter, yRoof + yOff, midZ),
			Color = if yOff == -34 then PALETTE.WindowWarm else PALETTE.WindowLit,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	-- Optional rooftop radio antenna / AC penthouse on outer edge
	if addAntenna then
		makePart({
			Name = name .. "_Antenna",
			Size = Vector3.new(1.0, 26, 1.0),
			CFrame = CFrame.new(xCenter + (width * 0.5 + 1.8), yRoof + 13, midZ),
			Color = PALETTE.CityRed,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = name .. "_Beacon",
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = CFrame.new(xCenter + (width * 0.5 + 1.8), yRoof + 26.5, midZ),
			Color = PALETTE.CityRed,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- Flanking background skyscrapers framing the City Rooftop Highway (immersion!)
local function addBackgroundSkyscraper(
	parent: Instance,
	xPos: number,
	zPos: number,
	width: number,
	topY: number,
	color: Color3
)
	local totalH = topY + 110
	makePart({
		Name = "SkylineTower",
		Size = Vector3.new(width, totalH, width),
		CFrame = CFrame.new(xPos, topY - totalH * 0.5, zPos),
		Color = color,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "SkylineGlowCrown",
		Size = Vector3.new(width + 0.6, 3.2, width + 0.6),
		CFrame = CFrame.new(xPos, topY - 4, zPos),
		Color = PALETTE.WindowLit,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- Zone 3 Prop: Stepped Golden Desert Pyramid landmark flanking the highway!
local function addDesertPyramid(parent: Instance, pos: Vector3, baseWidth: number)
	local tiers = 4
	local tierH = 12
	for t = 1, tiers do
		local w = baseWidth * (1 - (t - 1) * 0.22)
		makePart({
			Name = "DesertPyramid_" .. tostring(t),
			Size = Vector3.new(w, tierH, w),
			CFrame = CFrame.new(pos.X, pos.Y + (t - 0.5) * tierH, pos.Z),
			Color = if t % 2 == 0 then PALETTE.DesertSand else PALETTE.DesertStone,
			Material = Enum.Material.Sandstone,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
end

local function addCactus(parent: Instance, pos: Vector3)
	makePart({
		Name = "DesertCactus",
		Size = Vector3.new(2.4, 9, 2.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)),
		Color = PALETTE.CactusGreen,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CactusArm",
		Size = Vector3.new(6.8, 2.0, 2.0),
		CFrame = CFrame.new(pos + Vector3.new(0, 5.8, 0)),
		Color = PALETTE.CactusGreen,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

-- Zone 4 Prop: Volcanic Obsidian Spire + Lava River Pool below!
local function addObsidianSpire(parent: Instance, pos: Vector3, height: number)
	makePart({
		Name = "ObsidianSpire",
		Size = Vector3.new(12, height + 70, 12),
		CFrame = CFrame.new(pos.X, pos.Y + (height - 70) * 0.5, pos.Z),
		Color = PALETTE.ObsidianRock,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "MagmaVein",
		Size = Vector3.new(12.6, 5.5, 12.6),
		CFrame = CFrame.new(pos.X, pos.Y + height * 0.55, pos.Z),
		Color = PALETTE.LavaGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- Zone 5 Prop: Cyber Monolith Tower + Floating Holographic Diamond
local function addCyberMonolith(parent: Instance, pos: Vector3, height: number, accent: Color3)
	makePart({
		Name = "CyberMonolith",
		Size = Vector3.new(14, height + 80, 14),
		CFrame = CFrame.new(pos.X, pos.Y + (height - 80) * 0.5, pos.Z),
		Color = PALETTE.CyberTower,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CyberNeonRing",
		Size = Vector3.new(15, 2.4, 15),
		CFrame = CFrame.new(pos.X, pos.Y + height - 6, pos.Z),
		Color = accent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = "CyberHoloDiamond",
		Size = Vector3.new(7, 7, 7),
		CFrame = CFrame.new(pos.X, pos.Y + height + 12, pos.Z)
			* CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = accent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

local function addSpeedArch(
	parent: Instance,
	zPos: number,
	yFloor: number,
	spanWidth: number,
	height: number,
	pillarColor: Color3,
	beamColor: Color3,
	beamNeon: boolean
)
	local half = spanWidth * 0.5
	for _, sx in { -1, 1 } do
		makePart({
			Name = "SpeedArchPylon",
			Size = Vector3.new(2.8, height, 2.8),
			CFrame = CFrame.new(sx * half, yFloor + height * 0.5, zPos),
			Color = pillarColor,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
	makePart({
		Name = "SpeedArchBeam",
		Size = Vector3.new(spanWidth + 3.0, 2.6, 2.8),
		CFrame = CFrame.new(0, yFloor + height + 1.2, zPos),
		Color = beamColor,
		Material = if beamNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CastShadow = not beamNeon,
		Parent = parent,
	})
end

local function buildThemedPlaza(
	parent: Instance,
	name: string,
	zCenter: number,
	width: number,
	length: number,
	topColor: Color3,
	topMat: Enum.Material,
	underColor: Color3,
	neonRailColor: Color3?
)
	addThemedDeck(
		parent,
		name,
		0,
		HIGHWAY_Y,
		zCenter + length * 0.5,
		zCenter - length * 0.5,
		width,
		topColor,
		topMat,
		underColor,
		88,
		neonRailColor
	)
end

local function buildTieredExtractionPortal(
	extFolder: Folder,
	trackFolder: Folder,
	spec: PortalTierSpec
)
	local zGate = START_Z - spec.DistanceStuds
	local yFloor = HIGHWAY_Y

	local pModel = Instance.new("Model")
	pModel.Name = spec.Name
	pModel:SetAttribute("PortalTier", spec.Tier)
	pModel:SetAttribute("BiomeName", spec.BiomeName)
	pModel:SetAttribute("QualityMultiplier", spec.QualityMultiplier)
	pModel:SetAttribute("RarityBoost", spec.RarityBoost)
	pModel:SetAttribute("TrackDistanceStuds", spec.DistanceStuds)
	pModel.Parent = extFolder

	local portalCenter: Vector3
	local portalYawDeg: number
	local portalWidth: number
	local portalHeight = 16

	if spec.Side == "Center" then
		portalWidth = 58
		portalHeight = 28
		portalCenter = Vector3.new(0, yFloor, zGate - 16)
		portalYawDeg = 0

		buildThemedPlaza(
			trackFolder,
			"MythicFinalePlaza",
			zGate - 14,
			spec.PlazaHalfWidth * 2,
			80,
			spec.PlazaColor,
			spec.PlazaMaterial,
			PALETTE.CyberTower,
			spec.Color
		)
		makePart({
			Name = "MythicHorizonBeacon",
			Size = Vector3.new(12, 520, 12),
			CFrame = CFrame.new(0, yFloor + 260, zGate - 22),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.50,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = pModel,
		})
	else
		buildThemedPlaza(
			trackFolder,
			spec.Name .. "_GatePlaza",
			zGate,
			spec.PlazaHalfWidth * 2,
			68,
			spec.PlazaColor,
			spec.PlazaMaterial,
			if spec.Tier == 1
				then PALETTE.CastleDirt
				elseif spec.Tier == 2 then PALETTE.BldgFacadeA
				elseif spec.Tier == 3 then PALETTE.DesertCliff
				else PALETTE.ObsidianRock,
			if spec.Tier >= 4 then spec.Color else nil
		)

		local sideSign = if spec.Side == "East" then 1 else -1
		portalWidth = 24
		portalCenter = Vector3.new(sideSign * (spec.PlazaHalfWidth + 16), yFloor, zGate - 6)
		portalYawDeg = if sideSign > 0 then -40 else 40

		makePart({
			Name = spec.Name .. "_PullOffDeck",
			Size = Vector3.new(38, DECK_THICKNESS, 60),
			CFrame = CFrame.new(
				sideSign * (spec.PlazaHalfWidth + 16),
				yFloor - DECK_THICKNESS * 0.5,
				zGate
			),
			Color = spec.PlazaColor,
			Material = spec.PlazaMaterial,
			Parent = trackFolder,
		})
		makePart({
			Name = spec.Name .. "_GuideStrip",
			Size = Vector3.new(14, 0.24, 34),
			CFrame = CFrame.new(sideSign * (spec.PlazaHalfWidth - 2), yFloor + 0.14, zGate + 8)
				* CFrame.Angles(0, math.rad(portalYawDeg), 0),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = trackFolder,
		})

		local spanW = spec.PlazaHalfWidth * 2 + 4
		for _, sx in { -1, 1 } do
			makePart({
				Name = spec.Name .. "_GantryPylon",
				Size = Vector3.new(2.8, 22, 2.8),
				CFrame = CFrame.new(sx * (spanW * 0.5), yFloor + 11, zGate + 30),
				Color = PALETTE.CloudStone,
				CanCollide = false,
				CanQuery = false,
				Parent = trackFolder,
			})
		end
		local milestoneBar = makePart({
			Name = spec.Name .. "_OverheadBanner",
			Size = Vector3.new(spanW + 2.8, 2.6, 2.6),
			CFrame = CFrame.new(0, yFloor + 22.6, zGate + 30),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = trackFolder,
		})
		createFloatingSign(
			milestoneBar,
			Vector3.new(0, 6.2, 0),
			string.format(
				"<< %s (%s) >>",
				spec.Label,
				spec.Side == "East" and "PULL RIGHT" or "PULL LEFT"
			),
			spec.NextBiomeNote .. " · " .. spec.Subtitle,
			spec.Color
		)
	end

	local portalCf = CFrame.new(portalCenter) * CFrame.Angles(0, math.rad(portalYawDeg), 0)

	makePart({
		Name = "PillarL",
		Size = Vector3.new(3.2, portalHeight, 3.6),
		CFrame = portalCf * CFrame.new(-(portalWidth * 0.5 + 1.6), portalHeight * 0.5, 0),
		Color = PALETTE.CloudStone,
		Parent = pModel,
	})
	makePart({
		Name = "PillarR",
		Size = Vector3.new(3.2, portalHeight, 3.6),
		CFrame = portalCf * CFrame.new(portalWidth * 0.5 + 1.6, portalHeight * 0.5, 0),
		Color = PALETTE.CloudStone,
		Parent = pModel,
	})
	makePart({
		Name = "TopArch",
		Size = Vector3.new(portalWidth + 6.8, 3.4, 4.0),
		CFrame = portalCf * CFrame.new(0, portalHeight + 1.7, 0),
		Color = spec.Color,
		Material = Enum.Material.Neon,
		Parent = pModel,
	})

	local curtain = makePart({
		Name = "PortalTrigger",
		Size = Vector3.new(portalWidth, portalHeight, 4.4),
		CFrame = portalCf * CFrame.new(0, portalHeight * 0.5, 0),
		Color = spec.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.30,
		CanCollide = false,
		CastShadow = false,
		Parent = pModel,
	})
	curtain:SetAttribute("PortalName", spec.Name)
	curtain:SetAttribute("PortalTier", spec.Tier)
	curtain:SetAttribute("TierLabel", spec.Label)
	curtain:SetAttribute("BiomeName", spec.BiomeName)
	curtain:SetAttribute("QualityMultiplier", spec.QualityMultiplier)
	curtain:SetAttribute("RarityBoost", spec.RarityBoost)
	curtain:SetAttribute("TierPrefix", spec.TierPrefix)
	curtain:SetAttribute("HeatDurationMult", spec.HeatDurationMult)
	curtain:SetAttribute("TrackDistanceStuds", spec.DistanceStuds)
	curtain:SetAttribute("AccentColor", spec.Color)
	CollectionService:AddTag(curtain, "ExtractionPortal")
	pModel.PrimaryPart = curtain

	createFloatingSign(
		curtain,
		Vector3.new(0, portalHeight * 0.5 + 6.2, 0),
		spec.Label,
		spec.Subtitle,
		spec.Color
	)

	local noCamp = makePart({
		Name = spec.Name .. "_NoCampZone",
		Size = Vector3.new(portalWidth + 4, portalHeight, 22),
		CFrame = portalCf * CFrame.new(0, portalHeight * 0.5, 13.0),
		Color = PALETTE.NoCampTint,
		Material = Enum.Material.ForceField,
		Transparency = 0.90,
		CanCollide = false,
		CastShadow = false,
		Parent = pModel,
	})
	noCamp:SetAttribute("PortalName", spec.Name)
	noCamp:SetAttribute("PortalTier", spec.Tier)
	CollectionService:AddTag(noCamp, "NoCampZone")
end

local EscapeTrackWorldBuilder = {}

function EscapeTrackWorldBuilder.Build(worldRoot: Folder)
	for _, oldName in { "EscapeTrack", "TrackWaypoints", "ExtractionZone" } do
		local old = worldRoot:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	local trackFolder = Instance.new("Folder")
	trackFolder.Name = "EscapeTrack"
	trackFolder.Parent = worldRoot

	local waypointsFolder = Instance.new("Folder")
	waypointsFolder.Name = "TrackWaypoints"
	waypointsFolder.Parent = worldRoot

	local extFolder = Instance.new("Folder")
	extFolder.Name = "ExtractionZone"
	extFolder.Parent = worldRoot

	-- =========================================================================
	-- 0. DROP-IN DRAWBRIDGE & CASTLE ENTRY COURTYARD (Z = -125 .. -305)
	-- =========================================================================
	addFlushBridge(
		trackFolder,
		"DropInRamp",
		Vector3.new(0, 95, START_Z),
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN),
		36,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		nil
	)
	local dropMid = (Vector3.new(0, 95, START_Z) + Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN))
		* 0.5
	local dropCf = CFrame.lookAt(dropMid, Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN))
	local dropBoost = makePart({
		Name = "DropInBoostStrip",
		Size = Vector3.new(14, 0.35, 86),
		CFrame = dropCf * CFrame.new(0, 0.22, 0),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = trackFolder,
	})
	CollectionService:AddTag(dropBoost, "BoostRamp")

	buildThemedPlaza(
		trackFolder,
		"CastleEntryCourtyard",
		-275,
		88,
		60,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleDirt,
		nil
	)
	addCastleWatchtower(trackFolder, Vector3.new(-46, HIGHWAY_Y, -275), 34)
	addCastleWatchtower(trackFolder, Vector3.new(46, HIGHWAY_Y, -275), 34)
	addBoostPad(trackFolder, 0, -280, HIGHWAY_Y, 26, 16)

	-- =========================================================================
	-- ZONE 1 (0m..1,280m): ROYAL CASTLE & GRASSY MEADOWS (Z = -305 .. -1,375)
	--   Zero neon borders on grass/stone! Castle battlements, towers, trees,
	--   mid-sector Keep Courtyard at Z = -840, merges at BRONZE GATE (Z = -1,405).
	-- =========================================================================
	buildThemedPlaza(
		trackFolder,
		"Z1_CastleKeepHub",
		-840,
		92,
		66,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleDirt,
		nil
	)
	addCastleWatchtower(trackFolder, Vector3.new(-48, HIGHWAY_Y, -840), 40)
	addCastleWatchtower(trackFolder, Vector3.new(48, HIGHWAY_Y, -840), 40)
	addSpeedArch(
		trackFolder,
		-840,
		HIGHWAY_Y,
		84,
		24,
		PALETTE.CastleStone,
		PALETTE.CastleBrick,
		false
	)
	addBoostPad(trackFolder, 0, -840, HIGHWAY_Y, 32, 18)

	-- Zone 1 Half A (Z = -305 .. -807)
	addThemedDeck(
		trackFolder,
		"Z1A_CenterStone",
		0,
		HIGHWAY_Y,
		-305,
		-807,
		22,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleDirt,
		72,
		nil
	)
	addWallRunPanel(trackFolder, 0, -455, HIGHWAY_Y, 145, 26, -1, 11, PALETTE.CastleBrick, nil)
	addWallRunPanel(trackFolder, 0, -455, HIGHWAY_Y, 145, 26, 1, 11, PALETTE.CastleBrick, nil)
	addSlideGate(trackFolder, 0, -610, HIGHWAY_Y, 22, PALETTE.CastleWood)
	addVaultBlock(trackFolder, 0, -650, HIGHWAY_Y, 18, PALETTE.CastleWood)
	addBoostPad(trackFolder, 0, -725, HIGHWAY_Y, 28, 12)

	-- West Lane: Elevated Castle Rampart (Y = 30) with moat gap & safe bridge below
	addFlushBridge(
		trackFolder,
		"Z1A_WestRampUp",
		Vector3.new(-34, HIGHWAY_Y, -305),
		Vector3.new(-34, 30, -370),
		16,
		PALETTE.CastleStone,
		Enum.Material.Brick,
		nil
	)
	addThemedDeck(
		trackFolder,
		"Z1A_WestRampart1",
		-34,
		30,
		-370,
		-540,
		16,
		PALETTE.CastleStone,
		Enum.Material.Brick,
		PALETTE.CastleBrick,
		78,
		nil
	)
	addBoostPad(trackFolder, -34, -518, 30, 26, 10)
	addThemedDeck(
		trackFolder,
		"Z1A_WestRampart2",
		-34,
		30,
		-556,
		-735,
		16,
		PALETTE.CastleStone,
		Enum.Material.Brick,
		PALETTE.CastleBrick,
		78,
		nil
	)
	addThemedDeck(
		trackFolder,
		"Z1A_WestMoatCatch",
		-34,
		HIGHWAY_Y,
		-520,
		-620,
		20,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		nil,
		nil,
		nil
	)
	addFlushBridge(
		trackFolder,
		"Z1A_WestRampDown",
		Vector3.new(-34, 30, -735),
		Vector3.new(-34, HIGHWAY_Y, -807),
		16,
		PALETTE.CastleStone,
		Enum.Material.Brick,
		nil
	)

	-- East Lane: Lush Grassy Meadow Orchard with stylized trees & wooden hurdles!
	addThemedDeck(
		trackFolder,
		"Z1A_EastMeadow",
		34,
		HIGHWAY_Y,
		-305,
		-807,
		20,
		PALETTE.CastleGrass,
		Enum.Material.Grass,
		PALETTE.CastleDirt,
		72,
		nil
	)
	addMeadowTree(trackFolder, Vector3.new(43, HIGHWAY_Y, -410))
	addMeadowTree(trackFolder, Vector3.new(43, HIGHWAY_Y, -595))
	addMeadowTree(trackFolder, Vector3.new(43, HIGHWAY_Y, -740))
	addVaultBlock(trackFolder, 34, -440, HIGHWAY_Y, 15, PALETTE.CastleWood)
	addSlideGate(trackFolder, 34, -505, HIGHWAY_Y, 18, PALETTE.CastleWood)
	addBoostPad(trackFolder, 34, -585, HIGHWAY_Y, 28, 10)
	addVaultBlock(trackFolder, 34, -675, HIGHWAY_Y, 15, PALETTE.CastleWood)

	-- Mid-Half Timber Crossover Bridge linking Center <-> East Meadow
	addFlushBridge(
		trackFolder,
		"Z1A_WoodBridge",
		Vector3.new(10, HIGHWAY_Y, -575),
		Vector3.new(26, HIGHWAY_Y, -605),
		18,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		nil
	)

	-- Zone 1 Half B (Z = -873 .. -1,375): Rolling Grassy Hill + Castle Drawbridge + Elevated Aqueduct
	addThemedDeck(
		trackFolder,
		"Z1B_CenterBridge",
		0,
		HIGHWAY_Y,
		-873,
		-1375,
		22,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		PALETTE.CastleDirt,
		68,
		nil
	)
	addBoostPad(trackFolder, 0, -955, HIGHWAY_Y, 28, 12)
	addWallRunPanel(trackFolder, 0, -1105, HIGHWAY_Y, 140, 26, -1, 11, PALETTE.CastleBrick, nil)
	addWallRunPanel(trackFolder, 0, -1105, HIGHWAY_Y, 140, 26, 1, 11, PALETTE.CastleBrick, nil)
	addVaultBlock(trackFolder, 0, -1245, HIGHWAY_Y, 18, PALETTE.CastleWood)
	addBoostPad(trackFolder, 0, -1310, HIGHWAY_Y, 28, 12)

	-- West Grassy Rolling Hill (Y = 22 -> 32 -> 22)
	addFlushBridge(
		trackFolder,
		"Z1B_GrassHillUp",
		Vector3.new(-34, HIGHWAY_Y, -873),
		Vector3.new(-34, 32, -985),
		20,
		PALETTE.CastleGrass,
		Enum.Material.Grass,
		nil
	)
	addThemedDeck(
		trackFolder,
		"Z1B_GrassHillTop",
		-34,
		32,
		-985,
		-1235,
		20,
		PALETTE.CastleGrass,
		Enum.Material.Grass,
		PALETTE.CastleDirt,
		82,
		nil
	)
	addMeadowTree(trackFolder, Vector3.new(-43, 32, -1045))
	addMeadowTree(trackFolder, Vector3.new(-43, 32, -1175))
	addBoostPad(trackFolder, -34, -1110, 32, 32, 12)
	addFlushBridge(
		trackFolder,
		"Z1B_GrassHillDown",
		Vector3.new(-34, 32, -1235),
		Vector3.new(-34, HIGHWAY_Y, -1375),
		20,
		PALETTE.CastleGrass,
		Enum.Material.Grass,
		nil
	)

	-- East Stone Aqueduct (Y = 22) with SlideGates & timber crossover
	addThemedDeck(
		trackFolder,
		"Z1B_EastAqueduct",
		34,
		HIGHWAY_Y,
		-873,
		-1375,
		18,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleBrick,
		72,
		nil
	)
	addSlideGate(trackFolder, 34, -1010, HIGHWAY_Y, 18, PALETTE.CastleWood)
	addSlideGate(trackFolder, 34, -1100, HIGHWAY_Y, 18, PALETTE.CastleWood)
	addBoostPad(trackFolder, 34, -1225, HIGHWAY_Y, 30, 10)
	addFlushBridge(
		trackFolder,
		"Z1B_CrossCE",
		Vector3.new(10, HIGHWAY_Y, -1185),
		Vector3.new(26, HIGHWAY_Y, -1215),
		18,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		nil
	)

	-- =========================================================================
	-- ZONE 2 (1,280m..2,560m): METRO SKYLINE ROOFTOPS — CITY PARKOUR!
	--   (Z = -1,439 .. -2,651, merges at SILVER GATE Z = -2,685)
	--   Run directly across grounded skyscraper rooftops, glass skybridges,
	--   billboard WallRuns, rooftop jump gaps & a giant Helipad Sky-Plaza!
	-- =========================================================================
	-- Mid-City Helipad Sky-Plaza (Z = -2,045)
	addCityRooftopBuilding(
		trackFolder,
		"Z2_HelipadTower",
		0,
		HIGHWAY_Y,
		-2005,
		-2085,
		96,
		PALETTE.BldgFacadeA,
		true
	)
	-- Iconic white Helipad ring & "H" bars on the rooftop plaza!
	makePart({
		Name = "HelipadRing",
		Size = Vector3.new(34, 0.2, 34),
		CFrame = CFrame.new(0, HIGHWAY_Y + 0.12, -2045),
		Color = PALETTE.RoofConcrete,
		CanCollide = false,
		CanQuery = false,
		Parent = trackFolder,
	})
	makePart({
		Name = "HelipadCenter",
		Size = Vector3.new(28, 0.24, 28),
		CFrame = CFrame.new(0, HIGHWAY_Y + 0.14, -2045),
		Color = PALETTE.RoofTar,
		CanCollide = false,
		CanQuery = false,
		Parent = trackFolder,
	})
	addBoostPad(trackFolder, 0, -2045, HIGHWAY_Y + 0.16, 22, 16)

	-- Flanking Background City Skyline Skyscrapers framing both sides!
	addBackgroundSkyscraper(trackFolder, -88, -1620, 34, 62, PALETTE.BldgFacadeB)
	addBackgroundSkyscraper(trackFolder, 88, -1720, 38, 78, PALETTE.BldgFacadeA)
	addBackgroundSkyscraper(trackFolder, -92, -2020, 40, 88, PALETTE.BldgFacadeC)
	addBackgroundSkyscraper(trackFolder, 92, -2140, 36, 70, PALETTE.BldgFacadeB)
	addBackgroundSkyscraper(trackFolder, -86, -2460, 34, 82, PALETTE.BldgFacadeA)
	addBackgroundSkyscraper(trackFolder, 86, -2520, 38, 66, PALETTE.BldgFacadeC)

	-- Zone 2 Half A (Z = -1,439 .. -2,005): Rooftop Avenue + Overhead Glass Skywalk + Penthouse Jump Roofs
	addCityRooftopBuilding(
		trackFolder,
		"Z2A_CenterBldg1",
		0,
		HIGHWAY_Y,
		-1439,
		-1715,
		22,
		PALETTE.BldgFacadeB,
		false
	)
	addFlushBridge(
		trackFolder,
		"Z2A_CenterSteelLink",
		Vector3.new(0, HIGHWAY_Y, -1715),
		Vector3.new(0, HIGHWAY_Y, -1745),
		20,
		PALETTE.SteelBeam,
		Enum.Material.Metal,
		nil
	)
	addCityRooftopBuilding(
		trackFolder,
		"Z2A_CenterBldg2",
		0,
		HIGHWAY_Y,
		-1745,
		-2005,
		22,
		PALETTE.BldgFacadeC,
		false
	)
	addSlideGate(trackFolder, 0, -1575, HIGHWAY_Y, 22, PALETTE.SteelBeam)
	addVaultBlock(trackFolder, 0, -1620, HIGHWAY_Y, 18, PALETTE.RoofConcrete)
	addBoostPad(trackFolder, 0, -1730, HIGHWAY_Y, 28, 12)
	addSlideGate(trackFolder, 0, -1865, HIGHWAY_Y, 22, PALETTE.SteelBeam)
	addVaultBlock(trackFolder, 0, -1905, HIGHWAY_Y, 18, PALETTE.RoofConcrete)

	-- Overhead Glass Skywalk soaring at Y = 36 directly above the Center Rooftops!
	addFlushBridge(
		trackFolder,
		"Z2A_GlassSkywalkUp",
		Vector3.new(-16, HIGHWAY_Y, -1455),
		Vector3.new(0, 36, -1535),
		14,
		PALETTE.SkywalkGlass,
		Enum.Material.Glass,
		PALETTE.SilverAccent
	)
	addThemedDeck(
		trackFolder,
		"Z2A_GlassSkywalkDeck",
		0,
		36,
		-1535,
		-1895,
		14,
		PALETTE.SkywalkGlass,
		Enum.Material.Glass,
		nil,
		nil,
		PALETTE.SilverAccent
	)
	addBoostPad(trackFolder, 0, -1635, 36, 30, 10)
	addBoostPad(trackFolder, 0, -1815, 36, 30, 10)
	addFlushBridge(
		trackFolder,
		"Z2A_GlassSkywalkDown",
		Vector3.new(0, 36, -1895),
		Vector3.new(16, HIGHWAY_Y, -1985),
		14,
		PALETTE.SkywalkGlass,
		Enum.Material.Glass,
		PALETTE.SilverAccent
	)

	-- West Rooftop Chain (Stepped Penthouse Skyline with rooftop-to-rooftop jump gaps!)
	addFlushBridge(
		trackFolder,
		"Z2A_WestRoofRamp",
		Vector3.new(-36, HIGHWAY_Y, -1439),
		Vector3.new(-36, 30, -1505),
		18,
		PALETTE.RoofConcrete,
		Enum.Material.Concrete,
		nil
	)
	addCityRooftopBuilding(
		trackFolder,
		"Z2A_WestRoof1",
		-36,
		30,
		-1505,
		-1705,
		18,
		PALETTE.BldgFacadeA,
		true
	)
	addBoostPad(trackFolder, -36, -1682, 30, 26, 10)
	-- 16-stud rooftop gap jump with steel safety catwalk underneath!
	addCityRooftopBuilding(
		trackFolder,
		"Z2A_WestRoof2",
		-36,
		30,
		-1721,
		-1925,
		18,
		PALETTE.BldgFacadeB,
		false
	)
	addThemedDeck(
		trackFolder,
		"Z2A_WestSafetyCatwalk",
		-36,
		HIGHWAY_Y,
		-1695,
		-1765,
		20,
		PALETTE.SteelBeam,
		Enum.Material.Metal,
		nil,
		nil,
		nil
	)
	addFlushBridge(
		trackFolder,
		"Z2A_WestRoofDown",
		Vector3.new(-36, 30, -1925),
		Vector3.new(-36, HIGHWAY_Y, -2005),
		18,
		PALETTE.RoofConcrete,
		Enum.Material.Concrete,
		nil
	)

	-- East Rooftop Billboard Wall-Run Alley!
	addCityRooftopBuilding(
		trackFolder,
		"Z2A_EastRoof",
		36,
		HIGHWAY_Y,
		-1439,
		-2005,
		18,
		PALETTE.BldgFacadeC,
		true
	)
	addWallRunPanel(trackFolder, 36, -1580, HIGHWAY_Y, 130, 28, 1, 9, PALETTE.WallRunBack, nil)
	addBoostPad(trackFolder, 36, -1720, HIGHWAY_Y, 28, 10)
	addWallRunPanel(trackFolder, 36, -1845, HIGHWAY_Y, 130, 28, -1, 9, PALETTE.WallRunBack, nil)

	-- Zone 2 Half B (Z = -2,085 .. -2,651): Weaving Skyscraper Roofs + Steel Crane Crossovers!
	addCityRooftopBuilding(
		trackFolder,
		"Z2B_CenterRoof",
		0,
		HIGHWAY_Y,
		-2085,
		-2651,
		22,
		PALETTE.BldgFacadeB,
		false
	)
	addWallRunPanel(trackFolder, 0, -2245, HIGHWAY_Y, 140, 28, -1, 11, PALETTE.WallRunBack, nil)
	addWallRunPanel(trackFolder, 0, -2245, HIGHWAY_Y, 140, 28, 1, 11, PALETTE.WallRunBack, nil)
	addSlideGate(trackFolder, 0, -2425, HIGHWAY_Y, 22, PALETTE.SteelBeam)
	addVaultBlock(trackFolder, 0, -2465, HIGHWAY_Y, 18, PALETTE.RoofConcrete)
	addBoostPad(trackFolder, 0, -2555, HIGHWAY_Y, 30, 12)

	addCityRooftopBuilding(
		trackFolder,
		"Z2B_WestRoof",
		-36,
		HIGHWAY_Y,
		-2085,
		-2651,
		18,
		PALETTE.BldgFacadeC,
		true
	)
	addSlideGate(trackFolder, -36, -2215, HIGHWAY_Y, 18, PALETTE.SteelBeam)
	addSlideGate(trackFolder, -36, -2305, HIGHWAY_Y, 18, PALETTE.SteelBeam)
	addBoostPad(trackFolder, -36, -2485, HIGHWAY_Y, 30, 10)

	addCityRooftopBuilding(
		trackFolder,
		"Z2B_EastRoof",
		36,
		HIGHWAY_Y,
		-2085,
		-2651,
		18,
		PALETTE.BldgFacadeA,
		true
	)
	addVaultBlock(trackFolder, 36, -2200, HIGHWAY_Y, 15, PALETTE.RoofConcrete)
	addBoostPad(trackFolder, 36, -2335, HIGHWAY_Y, 28, 10)
	addWallRunPanel(trackFolder, 36, -2485, HIGHWAY_Y, 130, 28, 1, 9, PALETTE.WallRunBack, nil)

	-- Diagonal Steel Crane Skybridges weaving West <-> Center <-> East!
	addFlushBridge(
		trackFolder,
		"Z2B_CraneBridgeWC",
		Vector3.new(-28, HIGHWAY_Y, -2360),
		Vector3.new(-8, HIGHWAY_Y, -2415),
		14,
		PALETTE.SteelBeam,
		Enum.Material.Metal,
		nil
	)
	addFlushBridge(
		trackFolder,
		"Z2B_CraneBridgeCE",
		Vector3.new(8, HIGHWAY_Y, -2315),
		Vector3.new(28, HIGHWAY_Y, -2370),
		14,
		PALETTE.SteelBeam,
		Enum.Material.Metal,
		nil
	)

	-- =========================================================================
	-- ZONE 3 (2,560m..3,840m): GOLDEN DESERT CANYON & PYRAMIDS
	--   (Z = -2,719 .. -3,931, merges at GOLD GATE Z = -3,965)
	--   4-lane Sandstone Canyon, Twin Elevated Rim Mesas, Stepped Pyramids & Oasis!
	-- =========================================================================
	buildThemedPlaza(
		trackFolder,
		"Z3_PharaohOasisHub",
		-3325,
		102,
		68,
		PALETTE.DesertTemple,
		Enum.Material.Sandstone,
		PALETTE.DesertCliff,
		nil
	)
	addSpeedArch(
		trackFolder,
		-3325,
		HIGHWAY_Y,
		96,
		26,
		PALETTE.DesertStone,
		PALETTE.DesertSand,
		false
	)
	addBoostPad(trackFolder, 0, -3325, HIGHWAY_Y, 34, 22)

	-- Monumental Flanking Stepped Desert Pyramids!
	addDesertPyramid(trackFolder, Vector3.new(-95, HIGHWAY_Y - 12, -2960), 64)
	addDesertPyramid(trackFolder, Vector3.new(95, HIGHWAY_Y - 12, -3325), 74)
	addDesertPyramid(trackFolder, Vector3.new(-95, HIGHWAY_Y - 12, -3690), 64)

	for halfIdx, zRange in { { -2719, -3291 }, { -3359, -3931 } } do
		local zA, zB = zRange[1], zRange[2]
		local zMid = (zA + zB) * 0.5

		-- Wide Inner Dual Sandstone Runways + Center Spine
		addThemedDeck(
			trackFolder,
			"Z3_InnerWest_" .. tostring(halfIdx),
			-15,
			HIGHWAY_Y,
			zA,
			zB,
			16,
			PALETTE.DesertSand,
			Enum.Material.Sand,
			PALETTE.DesertCliff,
			74,
			nil
		)
		addThemedDeck(
			trackFolder,
			"Z3_InnerEast_" .. tostring(halfIdx),
			15,
			HIGHWAY_Y,
			zA,
			zB,
			16,
			PALETTE.DesertSand,
			Enum.Material.Sand,
			PALETTE.DesertCliff,
			74,
			nil
		)
		addThemedDeck(
			trackFolder,
			"Z3_CenterBridge_" .. tostring(halfIdx),
			0,
			HIGHWAY_Y,
			zA,
			zB,
			14,
			PALETTE.DesertTemple,
			Enum.Material.Sandstone,
			nil,
			nil,
			nil
		)
		addCactus(trackFolder, Vector3.new(-21, HIGHWAY_Y, zMid + 110))
		addCactus(trackFolder, Vector3.new(21, HIGHWAY_Y, zMid - 110))

		if halfIdx == 1 then
			addSlideGate(trackFolder, -15, zMid + 75, HIGHWAY_Y, 16, PALETTE.DesertStone)
			addVaultBlock(trackFolder, -15, zMid + 20, HIGHWAY_Y, 14, PALETTE.DesertStone)
			addVaultBlock(trackFolder, 15, zMid + 75, HIGHWAY_Y, 14, PALETTE.DesertStone)
			addSlideGate(trackFolder, 15, zMid + 20, HIGHWAY_Y, 16, PALETTE.DesertStone)
			addBoostPad(trackFolder, 0, zMid - 95, HIGHWAY_Y, 34, 14)
		else
			addWallRunPanel(
				trackFolder,
				-15,
				zMid,
				HIGHWAY_Y,
				155,
				28,
				-1,
				8,
				PALETTE.DesertStone,
				nil
			)
			addWallRunPanel(
				trackFolder,
				15,
				zMid,
				HIGHWAY_Y,
				155,
				28,
				1,
				8,
				PALETTE.DesertStone,
				nil
			)
			addBoostPad(trackFolder, 0, zMid + 120, HIGHWAY_Y, 30, 14)
			addBoostPad(trackFolder, 0, zMid - 120, HIGHWAY_Y, 30, 14)
		end

		-- Outer Twin Elevated Sandstone Rim Mesas (X = ±44, Y = 32)
		for _, sx in { -1, 1 } do
			local laneX = sx * 44
			addFlushBridge(
				trackFolder,
				string.format("Z3_MesaUp_%d_%d", halfIdx, sx),
				Vector3.new(laneX, HIGHWAY_Y, zA),
				Vector3.new(laneX, 32, zA - 75),
				16,
				PALETTE.DesertStone,
				Enum.Material.Sandstone,
				nil
			)
			addThemedDeck(
				trackFolder,
				string.format("Z3_MesaTop_%d_%d", halfIdx, sx),
				laneX,
				32,
				zA - 75,
				zB + 75,
				16,
				PALETTE.DesertSand,
				Enum.Material.Sand,
				PALETTE.DesertCliff,
				84,
				nil
			)
			addWallRunPanel(trackFolder, laneX, zMid, 32, 140, 26, sx, 8, PALETTE.DesertStone, nil)
			addBoostPad(trackFolder, laneX, zMid, 32, 32, 10)
			addFlushBridge(
				trackFolder,
				string.format("Z3_MesaDown_%d_%d", halfIdx, sx),
				Vector3.new(laneX, 32, zB + 75),
				Vector3.new(laneX, HIGHWAY_Y, zB),
				16,
				PALETTE.DesertStone,
				Enum.Material.Sandstone,
				nil
			)
		end
	end

	-- =========================================================================
	-- ZONE 4 (3,840m..5,120m): VOLCANIC OBSIDIAN CITADEL & LAVA BRIDGES
	--   (Z = -3,999 .. -5,211, merges at DIAMOND GATE Z = -5,245)
	--   Dark basalt & forged iron, molten lava channels below, wave rollercoaster,
	--   twin narrow iron lava beams + safe rock fallback & obsidian spires!
	-- =========================================================================
	buildThemedPlaza(
		trackFolder,
		"Z4_CalderaHub",
		-4605,
		100,
		66,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		PALETTE.LavaGlow
	)
	addObsidianSpire(trackFolder, Vector3.new(-62, HIGHWAY_Y, -4605), 48)
	addObsidianSpire(trackFolder, Vector3.new(62, HIGHWAY_Y, -4605), 48)
	addObsidianSpire(trackFolder, Vector3.new(-68, HIGHWAY_Y, -4240), 42)
	addObsidianSpire(trackFolder, Vector3.new(68, HIGHWAY_Y, -4960), 44)
	addBoostPad(trackFolder, 0, -4605, HIGHWAY_Y, 34, 20)

	-- Glowing molten lava river far below the Volcanic sector (dramatic non-collidable backdrop!)
	makePart({
		Name = "Z4_LavaRiverBackdrop",
		Size = Vector3.new(170, 2, 1220),
		CFrame = CFrame.new(0, HIGHWAY_Y - 46, -4605),
		Color = PALETTE.LavaGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = trackFolder,
	})

	-- Zone 4 Half A (Z = -3,999 .. -4,572): Center Forge Gauntlet + West Wave Hills + East Iron Beams
	addThemedDeck(
		trackFolder,
		"Z4A_CenterBasalt",
		0,
		HIGHWAY_Y,
		-3999,
		-4572,
		22,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.EmberOrange
	)
	addBoostPad(trackFolder, 0, -4065, HIGHWAY_Y, 28, 14)
	addSlideGate(trackFolder, 0, -4165, HIGHWAY_Y, 22, PALETTE.ObsidianRock)
	addVaultBlock(trackFolder, 0, -4205, HIGHWAY_Y, 18, PALETTE.ForgeIron)
	addSlideGate(trackFolder, 0, -4255, HIGHWAY_Y, 22, PALETTE.ObsidianRock)
	addWallRunPanel(
		trackFolder,
		0,
		-4405,
		HIGHWAY_Y,
		150,
		28,
		-1,
		11,
		PALETTE.ObsidianRock,
		PALETTE.EmberOrange
	)
	addWallRunPanel(
		trackFolder,
		0,
		-4405,
		HIGHWAY_Y,
		150,
		28,
		1,
		11,
		PALETTE.ObsidianRock,
		PALETTE.EmberOrange
	)

	-- West Magma Rollercoaster Wave Hills (Y = 22 -> 34 -> 22 -> 36 -> 22)
	addFlushBridge(
		trackFolder,
		"Z4A_Wave1Up",
		Vector3.new(-38, HIGHWAY_Y, -3999),
		Vector3.new(-38, 34, -4100),
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.EmberOrange
	)
	addThemedDeck(
		trackFolder,
		"Z4A_Wave1Crest",
		-38,
		34,
		-4100,
		-4160,
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		72,
		PALETTE.EmberOrange
	)
	addBoostPad(trackFolder, -38, -4130, 34, 28, 10)
	addFlushBridge(
		trackFolder,
		"Z4A_Wave1Down",
		Vector3.new(-38, 34, -4160),
		Vector3.new(-38, HIGHWAY_Y, -4265),
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.EmberOrange
	)
	addThemedDeck(
		trackFolder,
		"Z4A_WaveValley",
		-38,
		HIGHWAY_Y,
		-4265,
		-4325,
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.EmberOrange
	)
	addFlushBridge(
		trackFolder,
		"Z4A_Wave2Up",
		Vector3.new(-38, HIGHWAY_Y, -4325),
		Vector3.new(-38, 36, -4425),
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.EmberOrange
	)
	addThemedDeck(
		trackFolder,
		"Z4A_Wave2Crest",
		-38,
		36,
		-4425,
		-4485,
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		74,
		PALETTE.EmberOrange
	)
	addBoostPad(trackFolder, -38, -4455, 36, 28, 10)
	addFlushBridge(
		trackFolder,
		"Z4A_Wave2Down",
		Vector3.new(-38, 36, -4485),
		Vector3.new(-38, HIGHWAY_Y, -4572),
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.EmberOrange
	)

	-- East Twin Narrow Forged-Iron Lava Beams + Safe Basalt Fallback Floor below!
	addThemedDeck(
		trackFolder,
		"Z4A_EastEntry",
		38,
		HIGHWAY_Y,
		-3999,
		-4100,
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.EmberOrange
	)
	addThemedDeck(
		trackFolder,
		"Z4A_EastBeamL",
		31,
		HIGHWAY_Y + 2,
		-4100,
		-4465,
		6.8,
		PALETTE.ForgeIron,
		Enum.Material.Metal,
		nil,
		nil,
		PALETTE.LavaGlow
	)
	addThemedDeck(
		trackFolder,
		"Z4A_EastBeamR",
		45,
		HIGHWAY_Y + 2,
		-4100,
		-4465,
		6.8,
		PALETTE.ForgeIron,
		Enum.Material.Metal,
		nil,
		nil,
		PALETTE.LavaGlow
	)
	addBoostPad(trackFolder, 31, -4285, HIGHWAY_Y + 2, 34, 5)
	addBoostPad(trackFolder, 45, -4285, HIGHWAY_Y + 2, 34, 5)
	addThemedDeck(
		trackFolder,
		"Z4A_EastFallback",
		38,
		HIGHWAY_Y - 6,
		-4095,
		-4475,
		26,
		PALETTE.ObsidianRock,
		Enum.Material.Slate,
		nil,
		nil,
		nil
	)
	addFlushBridge(
		trackFolder,
		"Z4A_EastFallbackUp",
		Vector3.new(38, HIGHWAY_Y - 6, -4475),
		Vector3.new(38, HIGHWAY_Y, -4525),
		20,
		PALETTE.ObsidianRock,
		Enum.Material.Slate,
		nil
	)
	addThemedDeck(
		trackFolder,
		"Z4A_EastExit",
		38,
		HIGHWAY_Y,
		-4465,
		-4572,
		18,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.EmberOrange
	)

	-- Zone 4 Half B (Z = -4,638 .. -5,211): Braided 3-Lane Forged Citadel + Diagonal X-Crossovers!
	addThemedDeck(
		trackFolder,
		"Z4B_CenterBasalt",
		0,
		HIGHWAY_Y,
		-4638,
		-5211,
		22,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.DiamondAccent
	)
	addSlideGate(trackFolder, 0, -4795, HIGHWAY_Y, 22, PALETTE.ObsidianRock)
	addVaultBlock(trackFolder, 0, -4835, HIGHWAY_Y, 18, PALETTE.ForgeIron)
	addWallRunPanel(
		trackFolder,
		0,
		-4995,
		HIGHWAY_Y,
		150,
		28,
		-1,
		11,
		PALETTE.ObsidianRock,
		PALETTE.DiamondAccent
	)
	addWallRunPanel(
		trackFolder,
		0,
		-4995,
		HIGHWAY_Y,
		150,
		28,
		1,
		11,
		PALETTE.ObsidianRock,
		PALETTE.DiamondAccent
	)
	addBoostPad(trackFolder, 0, -5135, HIGHWAY_Y, 32, 14)

	addThemedDeck(
		trackFolder,
		"Z4B_WestBasalt",
		-38,
		HIGHWAY_Y,
		-4638,
		-5211,
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.EmberOrange
	)
	addBoostPad(trackFolder, -38, -4750, HIGHWAY_Y, 28, 10)
	addVaultBlock(trackFolder, -38, -4885, HIGHWAY_Y, 14, PALETTE.ForgeIron)
	addSlideGate(trackFolder, -38, -4965, HIGHWAY_Y, 16, PALETTE.ObsidianRock)

	addThemedDeck(
		trackFolder,
		"Z4B_EastBasalt",
		38,
		HIGHWAY_Y,
		-4638,
		-5211,
		16,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		60,
		PALETTE.EmberOrange
	)
	addSlideGate(trackFolder, 38, -4775, HIGHWAY_Y, 16, PALETTE.ObsidianRock)
	addBoostPad(trackFolder, 38, -4925, HIGHWAY_Y, 30, 10)
	addVaultBlock(trackFolder, 38, -5065, HIGHWAY_Y, 14, PALETTE.ForgeIron)

	addFlushBridge(
		trackFolder,
		"Z4B_IronCrossWC",
		Vector3.new(-30, HIGHWAY_Y, -4865),
		Vector3.new(-10, HIGHWAY_Y, -4915),
		16,
		PALETTE.ForgeIron,
		Enum.Material.Metal,
		PALETTE.LavaGlow
	)
	addFlushBridge(
		trackFolder,
		"Z4B_IronCrossCE",
		Vector3.new(10, HIGHWAY_Y, -4835),
		Vector3.new(30, HIGHWAY_Y, -4885),
		16,
		PALETTE.ForgeIron,
		Enum.Material.Metal,
		PALETTE.LavaGlow
	)

	-- =========================================================================
	-- ZONE 5 (5,120m..6,400m): CYBER NEON OVERDRIVE & PRISMATIC SPACEWAY
	--   (Z = -5,279 .. -6,490, Grand Finale MYTHIC END GATE at Z = -6,525!)
	--   Matte-obsidian cyber boulevard, neon rails, soaring twin Cyber Sky-Arches,
	--   floating holographic monoliths & Triple Neon Speed-Arch Tunnel!
	-- =========================================================================
	buildThemedPlaza(
		trackFolder,
		"Z5_PrismaticHyperHub",
		-5885,
		112,
		68,
		PALETTE.CyberDeck,
		Enum.Material.SmoothPlastic,
		PALETTE.CyberTower,
		PALETTE.MythicAccent
	)
	-- Triple Neon Speed-Arch Tunnel framing the Prismatic Hyper-Hub!
	for _, zOff in { 22, 0, -22 } do
		addSpeedArch(
			trackFolder,
			-5885 + zOff,
			HIGHWAY_Y,
			106,
			30,
			PALETTE.CyberMatte,
			if zOff == 0 then PALETTE.MythicAccent else PALETTE.CyberCyan,
			true
		)
	end
	addBoostPad(trackFolder, 0, -5885, HIGHWAY_Y, 42, 26)

	-- Flanking Cyber Monolith Skyscrapers & Floating Holographic Diamonds!
	addCyberMonolith(trackFolder, Vector3.new(-82, HIGHWAY_Y, -5560), 56, PALETTE.CyberCyan)
	addCyberMonolith(trackFolder, Vector3.new(82, HIGHWAY_Y, -5560), 56, PALETTE.MythicAccent)
	addCyberMonolith(trackFolder, Vector3.new(-86, HIGHWAY_Y, -6210), 66, PALETTE.MythicAccent)
	addCyberMonolith(trackFolder, Vector3.new(86, HIGHWAY_Y, -6210), 66, PALETTE.CyberCyan)

	for halfIdx, zRange in { { -5279, -5851 }, { -5919, -6490 } } do
		local zA, zB = zRange[1], zRange[2]
		local zMid = (zA + zB) * 0.5

		addThemedDeck(
			trackFolder,
			"Z5_CyberBoulevard_" .. tostring(halfIdx),
			0,
			HIGHWAY_Y,
			zA,
			zB,
			46,
			PALETTE.CyberMatte,
			Enum.Material.SmoothPlastic,
			PALETTE.CyberTower,
			70,
			PALETTE.MythicAccent
		)
		addWallRunPanel(
			trackFolder,
			0,
			zMid,
			HIGHWAY_Y,
			175,
			32,
			-1,
			23,
			PALETTE.CyberTower,
			PALETTE.CyberCyan
		)
		addWallRunPanel(
			trackFolder,
			0,
			zMid,
			HIGHWAY_Y,
			175,
			32,
			1,
			23,
			PALETTE.CyberTower,
			PALETTE.MythicAccent
		)

		if halfIdx == 1 then
			addBoostPad(trackFolder, 0, zA - 55, HIGHWAY_Y, 34, 18)
			addSlideGate(trackFolder, -13, zMid + 40, HIGHWAY_Y, 18, PALETTE.CyberTower)
			addVaultBlock(trackFolder, 13, zMid + 40, HIGHWAY_Y, 18, PALETTE.CyberDeck)
			addVaultBlock(trackFolder, -13, zMid - 40, HIGHWAY_Y, 18, PALETTE.CyberDeck)
			addSlideGate(trackFolder, 13, zMid - 40, HIGHWAY_Y, 18, PALETTE.CyberTower)
			addBoostPad(trackFolder, 0, zB + 55, HIGHWAY_Y, 34, 18)
		else
			addBoostPad(trackFolder, 0, zA - 55, HIGHWAY_Y, 36, 20)
			addSlideGate(trackFolder, 0, zMid + 65, HIGHWAY_Y, 44, PALETTE.CyberTower)
			addVaultBlock(trackFolder, 0, zMid + 15, HIGHWAY_Y, 38, PALETTE.CyberDeck)
			addSlideGate(trackFolder, 0, zMid - 45, HIGHWAY_Y, 44, PALETTE.CyberTower)
			addBoostPad(trackFolder, 0, zB + 75, HIGHWAY_Y, 64, 26)
		end

		-- Far West & Far East Soaring Twin Cyber Sky-Arches (X = ±46, Y = 38)
		for _, sx in { -1, 1 } do
			local laneX = sx * 46
			local railCol = if sx < 0 then PALETTE.CyberCyan else PALETTE.MythicAccent
			addFlushBridge(
				trackFolder,
				string.format("Z5_CyberArchUp_%d_%d", halfIdx, sx),
				Vector3.new(laneX, HIGHWAY_Y, zA),
				Vector3.new(laneX, 38, zA - 85),
				16,
				PALETTE.CyberDeck,
				Enum.Material.SmoothPlastic,
				railCol
			)
			addThemedDeck(
				trackFolder,
				string.format("Z5_CyberArchTop_%d_%d", halfIdx, sx),
				laneX,
				38,
				zA - 85,
				zB + 85,
				16,
				PALETTE.CyberDeck,
				Enum.Material.SmoothPlastic,
				PALETTE.CyberTower,
				84,
				railCol
			)
			addBoostPad(trackFolder, laneX, zMid + 95, 38, 34, 12)
			addBoostPad(trackFolder, laneX, zMid - 95, 38, 34, 12)
			addFlushBridge(
				trackFolder,
				string.format("Z5_CyberArchDown_%d_%d", halfIdx, sx),
				Vector3.new(laneX, 38, zB + 85),
				Vector3.new(laneX, HIGHWAY_Y, zB),
				16,
				PALETTE.CyberDeck,
				Enum.Material.SmoothPlastic,
				railCol
			)
		end
	end

	-- =========================================================================
	-- 6. ALL 5 TIERED RISK-VS-REWARD EXTRACTION PORTALS (SPACED 1,280m APART!)
	-- =========================================================================
	for _, spec in PORTAL_TIERS do
		buildTieredExtractionPortal(extFolder, trackFolder, spec)
	end

	-- =========================================================================
	-- 7. 256 SYNCHRONIZED TRACKWAYPOINTS DOWN THE 6,400-STUD CENTER SPINE
	-- =========================================================================
	local stepDist = TOTAL_LENGTH / WAYPOINT_COUNT
	for i = 1, WAYPOINT_COUNT do
		local dist = (i - 0.5) * stepDist
		local z = START_Z - dist
		local y = if dist <= DROPIN_LEN
			then 95 + (HIGHWAY_Y - 95) * math.clamp(dist / DROPIN_LEN, 0, 1)
			else HIGHWAY_Y

		local action = "Run"
		local speedMult = 1.08
		if dist <= DROPIN_LEN then
			speedMult = 1.24
		elseif
			(z <= -595 and z >= -625)
			or (z <= -1560 and z >= -1590)
			or (z <= -1850 and z >= -1880)
			or (z <= -2410 and z >= -2440)
			or (z <= -4150 and z >= -4180)
			or (z <= -4240 and z >= -4270)
			or (z <= -4780 and z >= -4810)
			or (z <= -6120 and z >= -6155)
			or (z <= -6235 and z >= -6265)
		then
			action = "Slide"
			speedMult = 1.15
		elseif
			(z <= -635 and z >= -665)
			or (z <= -1230 and z >= -1260)
			or (z <= -1605 and z >= -1635)
			or (z <= -1890 and z >= -1920)
			or (z <= -2450 and z >= -2480)
			or (z <= -4190 and z >= -4220)
			or (z <= -4820 and z >= -4850)
			or (z <= -6175 and z >= -6205)
		then
			action = "Jump"
			speedMult = 1.12
		elseif (z <= -385 and z >= -525) or (z <= -2175 and z >= -2315) then
			action = "WallRunLeft"
			speedMult = 1.18
		elseif (z <= -4330 and z >= -4480) or (z <= -4920 and z >= -5070) then
			action = "WallRunRight"
			speedMult = 1.18
		end

		local wp = makePart({
			Name = "Node_" .. tostring(i),
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.new(0, y + 3.0, z),
			Color = PALETTE.WallRunCyan,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = waypointsFolder,
		})
		wp:SetAttribute("Order", i)
		wp:SetAttribute("Action", action)
		wp:SetAttribute("SpeedMult", speedMult)
		wp:SetAttribute("FloorY", y)
	end
end

return table.freeze(EscapeTrackWorldBuilder)
