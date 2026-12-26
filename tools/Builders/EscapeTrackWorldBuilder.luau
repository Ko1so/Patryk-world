--!strict
-- Multi-Lane Braided 3,200-Stud Tachyon Flow Super-Highway + 5 Tiered Risk-vs-Reward Extraction Portals
-- + 128 Synchronized TrackWaypoints (generated from the exact same straight -Z highway spine).
--
-- Design:
--   - Straight North (-Z) high-speed highway from Z = -125 to Z = -3,325 (~4x longer than MVP v1).
--   - 3 to 4 parallel braided lanes that split apart, weave via diagonal crossover bridges & mid-sector
--     convergence islands, rise onto elevated Sky-Bridges & Rolling Wave Hills, and merge cleanly at
--     every 640-stud Extraction Gate Plaza!
--   - Sector-tinted neon lane edge rails (Bronze -> Silver -> Gold -> Diamond -> Mythic) give instant
--     visual progression as carriers push deeper into higher-tier reward territory.
--   - 5 Easy-to-enter color-coded Extraction Portals (42-degree angled side pull-off bays + full-width
--     Mythic Finale Gate) with grounded highway gantry arches & 22-stud NoCampZones.
--   - Zero runtime scripts inside Workspace; zero Z-fighting; lean ~500-part 60 FPS budget.

local CollectionService = game:GetService("CollectionService")

local START_Z = -125
local DROPIN_LEN = 120 -- Z = -125 .. -245 (Y = 95 -> 22)
local HIGHWAY_Y = 22
local TOTAL_LENGTH = 3200
local DECK_THICKNESS = 2.8
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local WAYPOINT_COUNT = 128

local PALETTE = {
	TrackDeck = Color3.fromRGB(242, 232, 214),
	CloudStone = Color3.fromRGB(248, 250, 255),
	UpperDeck = Color3.fromRGB(228, 240, 255),
	CrossoverDeck = Color3.fromRGB(255, 244, 222),
	TrackTrim = Color3.fromRGB(210, 194, 168),
	CliffUpper = Color3.fromRGB(220, 194, 160),
	FallbackDeck = Color3.fromRGB(208, 194, 174),
	WallRunCyan = Color3.fromRGB(0, 225, 255),
	WallRunBack = Color3.fromRGB(34, 46, 62),
	SlideYellow = Color3.fromRGB(255, 210, 0),
	SlideBlack = Color3.fromRGB(28, 30, 36),
	VaultAccent = Color3.fromRGB(255, 165, 55),
	VaultBody = Color3.fromRGB(238, 226, 204),
	BoostLime = Color3.fromRGB(80, 255, 90),
	NoCampTint = Color3.fromRGB(255, 145, 70),
	BronzeAccent = Color3.fromRGB(205, 118, 48),
	SilverAccent = Color3.fromRGB(190, 224, 255),
	GoldAccent = Color3.fromRGB(255, 212, 62),
	DiamondAccent = Color3.fromRGB(72, 236, 255),
	MythicAccent = Color3.fromRGB(255, 88, 244),
}

type PortalTierSpec = {
	Tier: number,
	Name: string,
	Label: string,
	DistanceStuds: number,
	PlazaHalfWidth: number,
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
		Label = "BRONZE GATE (640m)",
		DistanceStuds = 640,
		PlazaHalfWidth = 42,
		QualityMultiplier = 1.0,
		RarityBoost = 0,
		TierPrefix = "",
		HeatDurationMult = 1.0,
		Side = "East",
		Color = PALETTE.BronzeAccent,
		Subtitle = "SAFE EARLY EXIT · 1.0x Pet · Stay Straight for SILVER!",
	},
	{
		Tier = 2,
		Name = "ExtractionPortal_Tier2_Silver",
		Label = "SILVER GATE (1,280m)",
		DistanceStuds = 1280,
		PlazaHalfWidth = 44,
		QualityMultiplier = 1.5,
		RarityBoost = 0,
		TierPrefix = "Silver ",
		HeatDurationMult = 1.25,
		Side = "West",
		Color = PALETTE.SilverAccent,
		Subtitle = "1.5x SILVER PET · Stay Straight for GOLD (+1 Rarity)!",
	},
	{
		Tier = 3,
		Name = "ExtractionPortal_Tier3_Gold",
		Label = "GOLD GATE (1,920m)",
		DistanceStuds = 1920,
		PlazaHalfWidth = 50,
		QualityMultiplier = 2.25,
		RarityBoost = 1,
		TierPrefix = "Golden ",
		HeatDurationMult = 1.5,
		Side = "East",
		Color = PALETTE.GoldAccent,
		Subtitle = "+1 RARITY & 2.25x GOLDEN PET · Stay Straight for DIAMOND!",
	},
	{
		Tier = 4,
		Name = "ExtractionPortal_Tier4_Diamond",
		Label = "DIAMOND GATE (2,560m)",
		DistanceStuds = 2560,
		PlazaHalfWidth = 48,
		QualityMultiplier = 3.5,
		RarityBoost = 1,
		TierPrefix = "Diamond ",
		HeatDurationMult = 1.75,
		Side = "West",
		Color = PALETTE.DiamondAccent,
		Subtitle = "+1 RARITY & 3.5x DIAMOND PET · Stay Straight for MYTHIC!",
	},
	{
		Tier = 5,
		Name = "ExtractionPortal_Tier5_Mythic",
		Label = "MYTHIC END GATE (3,200m)",
		DistanceStuds = 3200,
		PlazaHalfWidth = 52,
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
	part.TopSurface = Enum.SurfaceType.Smooth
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
	bb.Size = UDim2.fromScale(24, 6.6)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 460
	bb.Parent = parent

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.fromScale(1, 0.58)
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

-- Straight flat lane segment running from zFrom (closer to 0) to zTo (more negative)
local function addLaneSlab(
	parent: Instance,
	name: string,
	xCenter: number,
	yFloor: number,
	zFrom: number,
	zTo: number,
	width: number,
	color: Color3,
	accentColor: Color3?,
	addPillar: boolean?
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
		Color = color,
		Parent = parent,
	})

	if accentColor then
		for _, sx in { -1, 1 } do
			makePart({
				Name = name .. "_EdgeRail",
				Size = Vector3.new(0.75, 0.55, len),
				CFrame = CFrame.new(xCenter + sx * (width * 0.5 + 0.38), yFloor + 0.08, midZ),
				Color = accentColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end

	if addPillar then
		makePart({
			Name = name .. "_Pillar",
			Size = Vector3.new(math.min(8, width * 0.35), 86, 8),
			CFrame = CFrame.new(xCenter, yFloor - DECK_THICKNESS - 43, midZ),
			Color = PALETTE.CliffUpper,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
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
	accentColor: Color3?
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
		Parent = parent,
	})

	if accentColor then
		for _, sx in { -1, 1 } do
			makePart({
				Name = name .. "_Rail",
				Size = Vector3.new(0.6, 0.45, len + 1.5),
				CFrame = cf * CFrame.new(sx * (width * 0.5 + 0.3), 0.1, 0),
				Color = accentColor,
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
	laneHalfWidth: number
)
	local wallX = xCenter + sideSign * (laneHalfWidth + 1.2)
	local wall = makePart({
		Name = if sideSign < 0 then "WallRunLeft" else "WallRunRight",
		Size = Vector3.new(2.4, height, length),
		CFrame = CFrame.new(wallX, yFloor + height * 0.5, zCenter),
		Color = PALETTE.WallRunBack,
		Parent = parent,
	})
	CollectionService:AddTag(wall, "WallRun")

	local innerX = wallX - sideSign * 1.26
	for _, yRatio in { 0.18, 0.52, 0.84 } do
		makePart({
			Name = "WallRunStripe",
			Size = Vector3.new(0.18, 1.05, length - 1.5),
			CFrame = CFrame.new(innerX, yFloor + height * yRatio, zCenter),
			Color = PALETTE.WallRunCyan,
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
	width: number
)
	local barH = 4.6
	local barBottomY = yFloor + SLIDE_GATE_CLEARANCE
	local bar = makePart({
		Name = "SlideGate",
		Size = Vector3.new(width + 1.6, barH, 3.2),
		CFrame = CFrame.new(xCenter, barBottomY + barH * 0.5, zCenter),
		Color = PALETTE.SlideBlack,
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
			Color = PALETTE.SlideBlack,
			Parent = parent,
		})
	end
end

local function addVaultBlock(
	parent: Instance,
	xCenter: number,
	zCenter: number,
	yFloor: number,
	width: number
)
	local vault = makePart({
		Name = "VaultBlock",
		Size = Vector3.new(width, VAULT_BLOCK_HEIGHT, 3.4),
		CFrame = CFrame.new(xCenter, yFloor + VAULT_BLOCK_HEIGHT * 0.5, zCenter),
		Color = PALETTE.VaultBody,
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

-- Decorative high-speed neon arch spanning over a wide plaza or convergence hub
local function addSpeedArch(
	parent: Instance,
	zPos: number,
	yFloor: number,
	spanWidth: number,
	height: number,
	accent: Color3
)
	local half = spanWidth * 0.5
	for _, sx in { -1, 1 } do
		makePart({
			Name = "SpeedArchPylon",
			Size = Vector3.new(2.4, height, 2.4),
			CFrame = CFrame.new(sx * half, yFloor + height * 0.5, zPos),
			Color = PALETTE.CloudStone,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
	makePart({
		Name = "SpeedArchBeam",
		Size = Vector3.new(spanWidth + 2.6, 2.2, 2.6),
		CFrame = CFrame.new(0, yFloor + height + 1.0, zPos),
		Color = accent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- Wide merged plaza where all parallel lanes join smoothly before each Extraction Gate
local function buildConvergencePlaza(
	parent: Instance,
	name: string,
	zCenter: number,
	width: number,
	length: number,
	accent: Color3
)
	addLaneSlab(
		parent,
		name,
		0,
		HIGHWAY_Y,
		zCenter + length * 0.5,
		zCenter - length * 0.5,
		width,
		PALETTE.CloudStone,
		accent,
		true
	)
	-- Grounding side pillars under the wide plaza
	for _, sx in { -1, 1 } do
		makePart({
			Name = name .. "_SidePillar",
			Size = Vector3.new(7, 86, 7),
			CFrame = CFrame.new(sx * (width * 0.36), HIGHWAY_Y - DECK_THICKNESS - 43, zCenter),
			Color = PALETTE.CliffUpper,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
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
	pModel:SetAttribute("QualityMultiplier", spec.QualityMultiplier)
	pModel:SetAttribute("RarityBoost", spec.RarityBoost)
	pModel:SetAttribute("TrackDistanceStuds", spec.DistanceStuds)
	pModel.Parent = extFolder

	local portalCenter: Vector3
	local portalYawDeg: number
	local portalWidth: number
	local portalHeight = 16

	if spec.Side == "Center" then
		-- Grand Final Mythic Gate spans the victory plaza + Monumental Sky Beacon!
		portalWidth = 56
		portalHeight = 26
		portalCenter = Vector3.new(0, yFloor, zGate - 16)
		portalYawDeg = 0

		buildConvergencePlaza(
			trackFolder,
			"MythicFinalePlaza",
			zGate - 14,
			spec.PlazaHalfWidth * 2,
			76,
			spec.Color
		)
		makePart({
			Name = "MythicHorizonBeacon",
			Size = Vector3.new(10, 420, 10),
			CFrame = CFrame.new(0, yFloor + 210, zGate - 22),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.52,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = pModel,
		})
	else
		-- Build the wide merged gate plaza where all lanes rejoin right at this Extraction Gate!
		buildConvergencePlaza(
			trackFolder,
			spec.Name .. "_GatePlaza",
			zGate,
			spec.PlazaHalfWidth * 2,
			64,
			spec.Color
		)

		local sideSign = if spec.Side == "East" then 1 else -1
		portalWidth = 24
		portalCenter = Vector3.new(sideSign * (spec.PlazaHalfWidth + 16), yFloor, zGate - 6)
		portalYawDeg = if sideSign > 0 then -40 else 40

		-- Wide flush pull-off bay extending cleanly out from the merged Gate Plaza!
		makePart({
			Name = spec.Name .. "_PullOffDeck",
			Size = Vector3.new(38, DECK_THICKNESS, 58),
			CFrame = CFrame.new(
				sideSign * (spec.PlazaHalfWidth + 16),
				yFloor - DECK_THICKNESS * 0.5,
				zGate
			),
			Color = PALETTE.CloudStone,
			Parent = trackFolder,
		})
		-- Glowing diagonal floor guide strip pointing straight into the Extraction Gate!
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
		-- Grounded highway milestone gantry arch spanning the merged plaza
		local spanW = spec.PlazaHalfWidth * 2 + 4
		for _, sx in { -1, 1 } do
			makePart({
				Name = spec.Name .. "_GantryPylon",
				Size = Vector3.new(2.6, 22, 2.6),
				CFrame = CFrame.new(sx * (spanW * 0.5), yFloor + 11, zGate + 28),
				Color = PALETTE.CloudStone,
				CanCollide = false,
				CanQuery = false,
				Parent = trackFolder,
			})
		end
		local milestoneBar = makePart({
			Name = spec.Name .. "_OverheadBanner",
			Size = Vector3.new(spanW + 2.8, 2.6, 2.6),
			CFrame = CFrame.new(0, yFloor + 22.6, zGate + 28),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = trackFolder,
		})
		createFloatingSign(
			milestoneBar,
			Vector3.new(0, 5.6, 0),
			string.format(
				"<< %s (%s) >>",
				spec.Label,
				spec.Side == "East" and "PULL RIGHT" or "PULL LEFT"
			),
			spec.Subtitle,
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
		Vector3.new(0, portalHeight * 0.5 + 6.0, 0),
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

-- Exact center-spine floor Y so all 128 TrackWaypoints align cleanly with the navigable spine!
local function getSpineFloorY(distFromStart: number): number
	if distFromStart <= DROPIN_LEN then
		local t = math.clamp(distFromStart / DROPIN_LEN, 0, 1)
		return 95 + (HIGHWAY_Y - 95) * t
	end
	return HIGHWAY_Y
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
	-- 0. DROP-IN RAMP & LAUNCH HUB (Z = -125 .. -295)
	-- =========================================================================
	addFlushBridge(
		trackFolder,
		"DropInRamp",
		Vector3.new(0, 95, START_Z),
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN),
		34,
		PALETTE.TrackDeck,
		PALETTE.BoostLime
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

	buildConvergencePlaza(trackFolder, "LaunchSplitPlaza", -270, 82, 54, PALETTE.BronzeAccent)
	addBoostPad(trackFolder, 0, -275, HIGHWAY_Y, 24, 14)

	-- =========================================================================
	-- 1. SECTOR 1 — BRONZE TRI-SPLIT (Z = -295 .. -735, merges at Bronze Plaza Z = -765)
	--    3 distinct parallel lanes + 1 mid-sector crossover bridge at Z = -515!
	-- =========================================================================
	-- Center Lane (X = 0, width 22): Dual Wall-Run Canyon + Vault
	addLaneSlab(
		trackFolder,
		"S1_Center_A",
		0,
		HIGHWAY_Y,
		-295,
		-735,
		22,
		PALETTE.TrackDeck,
		PALETTE.BronzeAccent,
		true
	)
	addWallRunPanel(trackFolder, 0, -405, HIGHWAY_Y, 125, 26, -1, 11)
	addWallRunPanel(trackFolder, 0, -405, HIGHWAY_Y, 125, 26, 1, 11)
	addBoostPad(trackFolder, 0, -515, HIGHWAY_Y, 26, 12)
	addVaultBlock(trackFolder, 0, -615, HIGHWAY_Y, 18)
	addBoostPad(trackFolder, 0, -675, HIGHWAY_Y, 24, 12)

	-- West Lane (X = -32, width 16): Elevated Sky-Hop Express (Y = 22 -> 30 -> gap -> 30 -> 22!)
	addFlushBridge(
		trackFolder,
		"S1_West_UpRamp",
		Vector3.new(-32, HIGHWAY_Y, -295),
		Vector3.new(-32, 30, -355),
		16,
		PALETTE.UpperDeck,
		PALETTE.BronzeAccent
	)
	addLaneSlab(
		trackFolder,
		"S1_West_HighA",
		-32,
		30,
		-355,
		-480,
		16,
		PALETTE.UpperDeck,
		PALETTE.BronzeAccent,
		true
	)
	addBoostPad(trackFolder, -32, -458, 30, 26, 10)
	-- 15-stud momentum sky-jump (super fun & clearable even without Flow!) + safe catch floor below
	addLaneSlab(
		trackFolder,
		"S1_West_HighB",
		-32,
		30,
		-495,
		-655,
		16,
		PALETTE.UpperDeck,
		PALETTE.BronzeAccent,
		true
	)
	addLaneSlab(
		trackFolder,
		"S1_West_SafeCatch",
		-32,
		HIGHWAY_Y,
		-465,
		-565,
		20,
		PALETTE.FallbackDeck,
		nil,
		false
	)
	addFlushBridge(
		trackFolder,
		"S1_West_DownRamp",
		Vector3.new(-32, 30, -655),
		Vector3.new(-32, HIGHWAY_Y, -735),
		16,
		PALETTE.UpperDeck,
		PALETTE.BronzeAccent
	)

	-- East Lane (X = +32, width 16): Slide & Vault Rhythm Express
	addLaneSlab(
		trackFolder,
		"S1_East_Deck",
		32,
		HIGHWAY_Y,
		-295,
		-735,
		16,
		PALETTE.CloudStone,
		PALETTE.BronzeAccent,
		true
	)
	addVaultBlock(trackFolder, 32, -375, HIGHWAY_Y, 14)
	addSlideGate(trackFolder, 32, -430, HIGHWAY_Y, 16)
	addBoostPad(trackFolder, 32, -515, HIGHWAY_Y, 26, 10)
	addVaultBlock(trackFolder, 32, -595, HIGHWAY_Y, 14)
	addSlideGate(trackFolder, 32, -650, HIGHWAY_Y, 16)

	-- Mid-Sector Crossover Bridge (Z = -515): joins Center <-> East & sloped drop from West High!
	makePart({
		Name = "S1_MidCrossover_CE",
		Size = Vector3.new(36, DECK_THICKNESS, 24),
		CFrame = CFrame.new(16, HIGHWAY_Y - DECK_THICKNESS * 0.5, -515),
		Color = PALETTE.CrossoverDeck,
		Parent = trackFolder,
	})
	addFlushBridge(
		trackFolder,
		"S1_MidCrossover_WC",
		Vector3.new(-24, 30, -515),
		Vector3.new(-10, HIGHWAY_Y, -535),
		14,
		PALETTE.CrossoverDeck,
		PALETTE.BronzeAccent
	)

	-- =========================================================================
	-- 2. SECTOR 2 — SILVER BRAIDED CANYON & DUAL-LEVEL CENTER SKY-BRIDGE
	--    (Z = -795 .. -1375, merges at Silver Plaza Z = -1405)
	-- =========================================================================
	-- Center Lower Underpass (Y = 22, width 20): Shaded SlideGate Tunnel (AI spine runs here!)
	addLaneSlab(
		trackFolder,
		"S2_CenterLow",
		0,
		HIGHWAY_Y,
		-795,
		-1375,
		20,
		PALETTE.TrackDeck,
		PALETTE.SilverAccent,
		true
	)
	addSlideGate(trackFolder, 0, -930, HIGHWAY_Y, 20)
	addVaultBlock(trackFolder, 0, -970, HIGHWAY_Y, 16)
	addBoostPad(trackFolder, 0, -1085, HIGHWAY_Y, 26, 12)
	addSlideGate(trackFolder, 0, -1205, HIGHWAY_Y, 20)
	addVaultBlock(trackFolder, 0, -1245, HIGHWAY_Y, 16)

	-- Center Upper Sky-Bridge (Y = 36, width 14): Splits right over the lower deck with angled approach ramps!
	addFlushBridge(
		trackFolder,
		"S2_SkyBridge_Up",
		Vector3.new(-18, HIGHWAY_Y, -820),
		Vector3.new(0, 36, -900),
		14,
		PALETTE.UpperDeck,
		PALETTE.SilverAccent
	)
	addLaneSlab(
		trackFolder,
		"S2_SkyBridge_Deck",
		0,
		36,
		-900,
		-1240,
		14,
		PALETTE.UpperDeck,
		PALETTE.SilverAccent,
		false
	)
	addBoostPad(trackFolder, 0, -980, 36, 30, 10)
	addBoostPad(trackFolder, 0, -1160, 36, 30, 10)
	addFlushBridge(
		trackFolder,
		"S2_SkyBridge_Down",
		Vector3.new(0, 36, -1240),
		Vector3.new(18, HIGHWAY_Y, -1330),
		14,
		PALETTE.UpperDeck,
		PALETTE.SilverAccent
	)

	-- West Lane (X = -34, width 16): Double Slide & Speed Boost Lane
	addLaneSlab(
		trackFolder,
		"S2_West_Deck",
		-34,
		HIGHWAY_Y,
		-795,
		-1375,
		16,
		PALETTE.CloudStone,
		PALETTE.SilverAccent,
		true
	)
	addBoostPad(trackFolder, -34, -865, HIGHWAY_Y, 24, 10)
	addSlideGate(trackFolder, -34, -960, HIGHWAY_Y, 16)
	addSlideGate(trackFolder, -34, -1050, HIGHWAY_Y, 16)
	addBoostPad(trackFolder, -34, -1240, HIGHWAY_Y, 28, 10)

	-- East Lane (X = +34, width 16): Zig-Zag Alternating Wall-Run Alley
	addLaneSlab(
		trackFolder,
		"S2_East_Deck",
		34,
		HIGHWAY_Y,
		-795,
		-1375,
		16,
		PALETTE.CloudStone,
		PALETTE.SilverAccent,
		true
	)
	addWallRunPanel(trackFolder, 34, -940, HIGHWAY_Y, 115, 26, 1, 8)
	addWallRunPanel(trackFolder, 34, -1140, HIGHWAY_Y, 115, 26, -1, 8)
	addBoostPad(trackFolder, 34, -1040, HIGHWAY_Y, 24, 10)
	addBoostPad(trackFolder, 34, -1290, HIGHWAY_Y, 24, 10)

	-- Twin Diagonal Braided Crossovers weaving West <-> Center <-> East!
	addFlushBridge(
		trackFolder,
		"S2_Weave_WC",
		Vector3.new(-28, HIGHWAY_Y, -1090),
		Vector3.new(-6, HIGHWAY_Y, -1145),
		14,
		PALETTE.CrossoverDeck,
		PALETTE.SilverAccent
	)
	addFlushBridge(
		trackFolder,
		"S2_Weave_CE",
		Vector3.new(6, HIGHWAY_Y, -1010),
		Vector3.new(28, HIGHWAY_Y, -1065),
		14,
		PALETTE.CrossoverDeck,
		PALETTE.SilverAccent
	)

	-- =========================================================================
	-- 3. SECTOR 3 — GOLD 4-LANE DUAL-DECK OVERPASS & MID-CONVERGENCE ISLAND
	--    (Z = -1435 .. -2015, merges at Gold Plaza Z = -2045)
	-- =========================================================================
	-- Mid-Sector Convergence Hub where ALL 4 lanes briefly unite before re-splitting!
	buildConvergencePlaza(trackFolder, "S3_MidConvergenceHub", -1725, 98, 60, PALETTE.GoldAccent)
	addSpeedArch(trackFolder, -1725, HIGHWAY_Y, 96, 24, PALETTE.GoldAccent)
	addBoostPad(trackFolder, 0, -1725, HIGHWAY_Y, 34, 22)

	-- First Half (Z = -1435 .. -1695) & Second Half (Z = -1755 .. -2015)
	for halfIdx, zRange in { { -1435, -1695 }, { -1755, -2015 } } do
		local zA, zB = zRange[1], zRange[2]
		local zMid = (zA + zB) * 0.5

		-- Center Spine (keeps 128 AI Waypoints 100% solid & navigable while flanking 4 lanes!)
		addLaneSlab(
			trackFolder,
			"S3_InnerWest_" .. tostring(halfIdx),
			-14,
			HIGHWAY_Y,
			zA,
			zB,
			16,
			PALETTE.TrackDeck,
			PALETTE.GoldAccent,
			true
		)
		addLaneSlab(
			trackFolder,
			"S3_InnerEast_" .. tostring(halfIdx),
			14,
			HIGHWAY_Y,
			zA,
			zB,
			16,
			PALETTE.TrackDeck,
			PALETTE.GoldAccent,
			true
		)
		-- Center connector bridge strip along X = 0 for seamless inner lane-swapping + AI pathing
		addLaneSlab(
			trackFolder,
			"S3_CenterBridge_" .. tostring(halfIdx),
			0,
			HIGHWAY_Y,
			zA,
			zB,
			12,
			PALETTE.CloudStone,
			nil,
			false
		)

		if halfIdx == 1 then
			addSlideGate(trackFolder, -14, zMid + 35, HIGHWAY_Y, 16)
			addVaultBlock(trackFolder, -14, zMid - 15, HIGHWAY_Y, 14)
			addVaultBlock(trackFolder, 14, zMid + 35, HIGHWAY_Y, 14)
			addSlideGate(trackFolder, 14, zMid - 15, HIGHWAY_Y, 16)
		else
			addWallRunPanel(trackFolder, -14, zMid, HIGHWAY_Y, 130, 28, -1, 8)
			addWallRunPanel(trackFolder, 14, zMid, HIGHWAY_Y, 130, 28, 1, 8)
			addBoostPad(trackFolder, 0, zMid, HIGHWAY_Y, 34, 14)
		end

		-- Outer Twin Elevated Skyways (X = ±42, Y = 31) with entry/exit ramps & outer cyan WallRuns!
		for _, sx in { -1, 1 } do
			local laneX = sx * 42
			addFlushBridge(
				trackFolder,
				string.format("S3_OuterUp_%d_%d", halfIdx, sx),
				Vector3.new(laneX, HIGHWAY_Y, zA),
				Vector3.new(laneX, 31, zA - 52),
				15,
				PALETTE.UpperDeck,
				PALETTE.GoldAccent
			)
			addLaneSlab(
				trackFolder,
				string.format("S3_OuterHigh_%d_%d", halfIdx, sx),
				laneX,
				31,
				zA - 52,
				zB + 52,
				15,
				PALETTE.UpperDeck,
				PALETTE.GoldAccent,
				true
			)
			addWallRunPanel(trackFolder, laneX, zMid, 31, 120, 26, sx, 7.5)
			addBoostPad(trackFolder, laneX, zMid, 31, 28, 10)
			addFlushBridge(
				trackFolder,
				string.format("S3_OuterDown_%d_%d", halfIdx, sx),
				Vector3.new(laneX, 31, zB + 52),
				Vector3.new(laneX, HIGHWAY_Y, zB),
				15,
				PALETTE.UpperDeck,
				PALETTE.GoldAccent
			)
		end
	end

	-- =========================================================================
	-- 4. SECTOR 4 — DIAMOND ROLLING WAVE HILLS & DIAGONAL X-WEAVE
	--    (Z = -2075 .. -2655, merges at Diamond Plaza Z = -2685)
	-- =========================================================================
	-- Center Lane (X = 0, width 22): High-Speed Turbo Obstacle Gauntlet
	addLaneSlab(
		trackFolder,
		"S4_Center_Deck",
		0,
		HIGHWAY_Y,
		-2075,
		-2655,
		22,
		PALETTE.TrackDeck,
		PALETTE.DiamondAccent,
		true
	)
	addBoostPad(trackFolder, 0, -2140, HIGHWAY_Y, 28, 14)
	addSlideGate(trackFolder, 0, -2225, HIGHWAY_Y, 22)
	addVaultBlock(trackFolder, 0, -2262, HIGHWAY_Y, 18)
	addSlideGate(trackFolder, 0, -2308, HIGHWAY_Y, 22)
	addWallRunPanel(trackFolder, 0, -2450, HIGHWAY_Y, 145, 28, -1, 11)
	addWallRunPanel(trackFolder, 0, -2450, HIGHWAY_Y, 145, 28, 1, 11)
	addBoostPad(trackFolder, 0, -2585, HIGHWAY_Y, 30, 14)

	-- West Lane (X = -36, width 16): Rolling Rollercoaster Wave Hills (Y = 22 -> 33 -> 22 -> 35 -> 22!)
	addFlushBridge(
		trackFolder,
		"S4_Wave1_Up",
		Vector3.new(-36, HIGHWAY_Y, -2075),
		Vector3.new(-36, 33, -2175),
		16,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent
	)
	addLaneSlab(
		trackFolder,
		"S4_Wave1_Crest",
		-36,
		33,
		-2175,
		-2225,
		16,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent,
		true
	)
	addBoostPad(trackFolder, -36, -2200, 33, 24, 10)
	addFlushBridge(
		trackFolder,
		"S4_Wave1_Down",
		Vector3.new(-36, 33, -2225),
		Vector3.new(-36, HIGHWAY_Y, -2335),
		16,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent
	)
	addLaneSlab(
		trackFolder,
		"S4_Wave_Valley",
		-36,
		HIGHWAY_Y,
		-2335,
		-2395,
		16,
		PALETTE.CloudStone,
		PALETTE.DiamondAccent,
		true
	)
	addFlushBridge(
		trackFolder,
		"S4_Wave2_Up",
		Vector3.new(-36, HIGHWAY_Y, -2395),
		Vector3.new(-36, 35, -2495),
		16,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent
	)
	addLaneSlab(
		trackFolder,
		"S4_Wave2_Crest",
		-36,
		35,
		-2495,
		-2555,
		16,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent,
		true
	)
	addBoostPad(trackFolder, -36, -2525, 35, 28, 10)
	addFlushBridge(
		trackFolder,
		"S4_Wave2_Down",
		Vector3.new(-36, 35, -2555),
		Vector3.new(-36, HIGHWAY_Y, -2655),
		16,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent
	)

	-- East Lane (X = +36): Risk-vs-Reward Twin Narrow Split Beams + Safe Fallback Floor underneath!
	addLaneSlab(
		trackFolder,
		"S4_East_Entry",
		36,
		HIGHWAY_Y,
		-2075,
		-2185,
		16,
		PALETTE.CloudStone,
		PALETTE.DiamondAccent,
		true
	)
	addBoostPad(trackFolder, 36, -2145, HIGHWAY_Y, 26, 10)
	-- Twin narrow high-speed beams (X = +29 & X = +43, width 6.5 each)
	addLaneSlab(
		trackFolder,
		"S4_East_BeamL",
		29,
		HIGHWAY_Y + 2,
		-2185,
		-2545,
		6.5,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent,
		false
	)
	addLaneSlab(
		trackFolder,
		"S4_East_BeamR",
		43,
		HIGHWAY_Y + 2,
		-2185,
		-2545,
		6.5,
		PALETTE.UpperDeck,
		PALETTE.DiamondAccent,
		false
	)
	addBoostPad(trackFolder, 29, -2365, HIGHWAY_Y + 2, 34, 5)
	addBoostPad(trackFolder, 43, -2365, HIGHWAY_Y + 2, 34, 5)
	-- Wide safe FallbackDeck underneath (no unfair instant death, smooth ramp back up!)
	addLaneSlab(
		trackFolder,
		"S4_East_Fallback",
		36,
		HIGHWAY_Y - 6,
		-2180,
		-2550,
		26,
		PALETTE.FallbackDeck,
		nil,
		true
	)
	addFlushBridge(
		trackFolder,
		"S4_East_FallbackUp",
		Vector3.new(36, HIGHWAY_Y - 6, -2550),
		Vector3.new(36, HIGHWAY_Y, -2600),
		20,
		PALETTE.FallbackDeck,
		nil
	)
	addLaneSlab(
		trackFolder,
		"S4_East_Exit",
		36,
		HIGHWAY_Y,
		-2545,
		-2655,
		18,
		PALETTE.CloudStone,
		PALETTE.DiamondAccent,
		true
	)

	-- Twin Braided Crossover Bridges linking West Valley <-> Center <-> East Beams!
	addFlushBridge(
		trackFolder,
		"S4_Crossover_WC",
		Vector3.new(-28, HIGHWAY_Y, -2365),
		Vector3.new(-10, HIGHWAY_Y, -2365),
		26,
		PALETTE.CrossoverDeck,
		PALETTE.DiamondAccent
	)
	addFlushBridge(
		trackFolder,
		"S4_Crossover_CE",
		Vector3.new(10, HIGHWAY_Y, -2365),
		Vector3.new(28, HIGHWAY_Y + 2, -2365),
		26,
		PALETTE.CrossoverDeck,
		PALETTE.DiamondAccent
	)

	-- =========================================================================
	-- 5. SECTOR 5 — MYTHIC 4-LANE GRAND FINALE OVERDRIVE (Z = -2715 .. -3325)
	--    Twin Soaring Outer Sky-Arches (Y=36) + Inner Twin Turbo Lanes + Mid-Plaza!
	-- =========================================================================
	buildConvergencePlaza(trackFolder, "S5_PrismaticHub", -3015, 108, 56, PALETTE.MythicAccent)
	addSpeedArch(trackFolder, -3015, HIGHWAY_Y, 104, 28, PALETTE.MythicAccent)
	addBoostPad(trackFolder, 0, -3015, HIGHWAY_Y, 36, 26)

	for halfIdx, zRange in { { -2715, -2987 }, { -3043, -3290 } } do
		local zA, zB = zRange[1], zRange[2]
		local zMid = (zA + zB) * 0.5

		-- Center 3-strip wide boulevard (Inner West + Center + Inner East)
		addLaneSlab(
			trackFolder,
			"S5_Boulevard_" .. tostring(halfIdx),
			0,
			HIGHWAY_Y,
			zA,
			zB,
			46,
			PALETTE.TrackDeck,
			PALETTE.MythicAccent,
			true
		)
		addWallRunPanel(trackFolder, 0, zMid, HIGHWAY_Y, 140, 30, -1, 23)
		addWallRunPanel(trackFolder, 0, zMid, HIGHWAY_Y, 140, 30, 1, 23)

		if halfIdx == 1 then
			addBoostPad(trackFolder, 0, zA - 40, HIGHWAY_Y, 30, 18)
			addSlideGate(trackFolder, -13, zMid, HIGHWAY_Y, 18)
			addVaultBlock(trackFolder, 13, zMid, HIGHWAY_Y, 18)
			addBoostPad(trackFolder, 0, zB + 40, HIGHWAY_Y, 30, 18)
		else
			addSlideGate(trackFolder, 0, zA - 45, HIGHWAY_Y, 44)
			addVaultBlock(trackFolder, 0, zA - 88, HIGHWAY_Y, 38)
			addBoostPad(trackFolder, 0, zB + 60, HIGHWAY_Y, 54, 24)
		end

		-- Far West & Far East Soaring Mythic Sky-Arches (X = ±46, Y = 36)
		for _, sx in { -1, 1 } do
			local laneX = sx * 46
			addFlushBridge(
				trackFolder,
				string.format("S5_MythicArchUp_%d_%d", halfIdx, sx),
				Vector3.new(laneX, HIGHWAY_Y, zA),
				Vector3.new(laneX, 36, zA - 65),
				16,
				PALETTE.UpperDeck,
				PALETTE.MythicAccent
			)
			addLaneSlab(
				trackFolder,
				string.format("S5_MythicArchTop_%d_%d", halfIdx, sx),
				laneX,
				36,
				zA - 65,
				zB + 65,
				16,
				PALETTE.UpperDeck,
				PALETTE.MythicAccent,
				true
			)
			addBoostPad(trackFolder, laneX, zMid, 36, 36, 12)
			addFlushBridge(
				trackFolder,
				string.format("S5_MythicArchDown_%d_%d", halfIdx, sx),
				Vector3.new(laneX, 36, zB + 65),
				Vector3.new(laneX, HIGHWAY_Y, zB),
				16,
				PALETTE.UpperDeck,
				PALETTE.MythicAccent
			)
		end
	end

	-- =========================================================================
	-- 6. ALL 5 TIERED RISK-VS-REWARD EXTRACTION PORTALS + MERGED GATE PLAZAS
	-- =========================================================================
	for _, spec in PORTAL_TIERS do
		buildTieredExtractionPortal(extFolder, trackFolder, spec)
	end

	-- =========================================================================
	-- 7. 128 SYNCHRONIZED TRACKWAYPOINTS DOWN THE NAVIGABLE CENTER SPINE
	-- =========================================================================
	local stepDist = TOTAL_LENGTH / WAYPOINT_COUNT
	for i = 1, WAYPOINT_COUNT do
		local dist = (i - 0.5) * stepDist
		local z = START_Z - dist
		local y = getSpineFloorY(dist)

		local action = "Run"
		local speedMult = 1.06
		if dist <= DROPIN_LEN then
			action = "Run"
			speedMult = 1.22
		elseif
			(z <= -915 and z >= -945)
			or (z <= -1190 and z >= -1220)
			or (z <= -2210 and z >= -2240)
			or (z <= -2294 and z >= -2324)
			or (z <= -3072 and z >= -3104)
		then
			action = "Slide"
			speedMult = 1.15
		elseif
			(z <= -602 and z >= -628)
			or (z <= -956 and z >= -984)
			or (z <= -1232 and z >= -1258)
			or (z <= -2248 and z >= -2276)
			or (z <= -3118 and z >= -3144)
		then
			action = "Jump"
			speedMult = 1.12
		elseif z <= -345 and z >= -465 then
			action = "WallRunLeft"
			speedMult = 1.18
		elseif z <= -2385 and z >= -2520 then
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
