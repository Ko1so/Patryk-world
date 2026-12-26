--!strict
-- Straight 3,200-Stud Tachyon Flow Super-Highway + 5 Tiered Risk-vs-Reward Extraction Portals
-- + 128 Synchronized TrackWaypoints (generated from the exact same straight -Z highway spine).
--
-- Design:
--   - Straight high-speed highway running due North (-Z) from Z = -125 to Z = -3,325 (~4x longer!).
--   - Every 640 studs sits an easy-to-enter color-coded Extraction Portal Gate (Bronze 1.0x ->
--     Silver 1.5x -> Gold +1 Rarity & 2.25x -> Diamond +1 Rarity & 3.5x -> Mythic +2 Rarity & 5.0x!).
--   - Gates 1-4 sit in wide, flared side pull-off bays with giant glowing arrows so carriers can
--     effortlessly swerve in to bank their egg OR blast straight past to risk chasing higher tiers!
--   - Gate 5 (Mythic End Gate) spans the entire highway width at 3,200 studs.
--   - Zero runtime scripts inside Workspace; zero Z-fighting.

local CollectionService = game:GetService("CollectionService")

local START_Z = -125
local DROPIN_LEN = 120 -- Z = -125 .. -245 (Y = 95 -> 22)
local HIGHWAY_Y = 22
local TOTAL_LENGTH = 3200
local HIGHWAY_WIDTH = 28
local DECK_THICKNESS = 2.8
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local WAYPOINT_COUNT = 128

local PALETTE = {
	TrackDeck = Color3.fromRGB(242, 232, 214),
	CloudStone = Color3.fromRGB(248, 250, 255),
	TrackTrim = Color3.fromRGB(210, 194, 168),
	CliffUpper = Color3.fromRGB(220, 194, 160),
	FallbackDeck = Color3.fromRGB(214, 196, 170),
	WallRunCyan = Color3.fromRGB(0, 225, 255),
	WallRunBack = Color3.fromRGB(34, 46, 62),
	SlideYellow = Color3.fromRGB(255, 210, 0),
	SlideBlack = Color3.fromRGB(28, 30, 36),
	VaultAccent = Color3.fromRGB(255, 165, 55),
	VaultBody = Color3.fromRGB(238, 226, 204),
	BoostLime = Color3.fromRGB(80, 255, 90),
	InterceptOrange = Color3.fromRGB(255, 130, 30),
	NoCampTint = Color3.fromRGB(255, 145, 70),
}

type PortalTierSpec = {
	Tier: number,
	Name: string,
	Label: string,
	DistanceStuds: number,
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
		QualityMultiplier = 1.0,
		RarityBoost = 0,
		TierPrefix = "",
		HeatDurationMult = 1.0,
		Side = "East",
		Color = Color3.fromRGB(205, 118, 48),
		Subtitle = "SAFE EARLY EXIT · 1.0x Pet · Stay Straight for SILVER!",
	},
	{
		Tier = 2,
		Name = "ExtractionPortal_Tier2_Silver",
		Label = "SILVER GATE (1,280m)",
		DistanceStuds = 1280,
		QualityMultiplier = 1.5,
		RarityBoost = 0,
		TierPrefix = "Silver ",
		HeatDurationMult = 1.25,
		Side = "West",
		Color = Color3.fromRGB(190, 224, 255),
		Subtitle = "1.5x SILVER PET · Stay Straight for GOLD (+1 Rarity)!",
	},
	{
		Tier = 3,
		Name = "ExtractionPortal_Tier3_Gold",
		Label = "GOLD GATE (1,920m)",
		DistanceStuds = 1920,
		QualityMultiplier = 2.25,
		RarityBoost = 1,
		TierPrefix = "Golden ",
		HeatDurationMult = 1.5,
		Side = "East",
		Color = Color3.fromRGB(255, 212, 62),
		Subtitle = "+1 RARITY & 2.25x GOLDEN PET · Stay Straight for DIAMOND!",
	},
	{
		Tier = 4,
		Name = "ExtractionPortal_Tier4_Diamond",
		Label = "DIAMOND GATE (2,560m)",
		DistanceStuds = 2560,
		QualityMultiplier = 3.5,
		RarityBoost = 1,
		TierPrefix = "Diamond ",
		HeatDurationMult = 1.75,
		Side = "West",
		Color = Color3.fromRGB(72, 236, 255),
		Subtitle = "+1 RARITY & 3.5x DIAMOND PET · Stay Straight for MYTHIC!",
	},
	{
		Tier = 5,
		Name = "ExtractionPortal_Tier5_Mythic",
		Label = "MYTHIC END GATE (3,200m)",
		DistanceStuds = 3200,
		QualityMultiplier = 5.0,
		RarityBoost = 2,
		TierPrefix = "Prismatic ",
		HeatDurationMult = 2.0,
		Side = "Center",
		Color = Color3.fromRGB(255, 88, 244),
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
	bb.Size = UDim2.fromScale(22, 6.2)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 420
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

local function getHighwayFloorY(distFromStart: number): number
	if distFromStart <= DROPIN_LEN then
		local t = math.clamp(distFromStart / DROPIN_LEN, 0, 1)
		-- Smooth ramp down from Y=95 to Y=22
		return 95 + (HIGHWAY_Y - 95) * t
	end
	return HIGHWAY_Y
end

local function addBoostPad(
	parent: Instance,
	zCenter: number,
	yFloor: number,
	length: number,
	width: number
)
	local boost = makePart({
		Name = "BoostRamp",
		Size = Vector3.new(width, 0.35, length),
		CFrame = CFrame.new(0, yFloor + 0.18, zCenter),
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
	zCenter: number,
	yFloor: number,
	length: number,
	height: number,
	sideSign: number,
	offsetX: number
)
	local wallX = sideSign * offsetX
	local wall = makePart({
		Name = if sideSign < 0 then "WallRunLeft" else "WallRunRight",
		Size = Vector3.new(2.4, height, length),
		CFrame = CFrame.new(wallX, yFloor + height * 0.5, zCenter),
		Color = PALETTE.WallRunBack,
		Parent = parent,
	})
	CollectionService:AddTag(wall, "WallRun")

	-- High-contrast Tachyon Flow cyan edge & center chevron stripes
	local innerX = wallX - sideSign * 1.26
	for _, yRatio in { 0.16, 0.50, 0.84 } do
		makePart({
			Name = "WallRunStripe",
			Size = Vector3.new(0.18, 1.1, length - 1.5),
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

local function addSlideGate(parent: Instance, zCenter: number, yFloor: number, width: number)
	local barH = 4.6
	local barBottomY = yFloor + SLIDE_GATE_CLEARANCE -- Exact 4.2-stud R15 slide clearance!
	local bar = makePart({
		Name = "SlideGate",
		Size = Vector3.new(width + 2, barH, 3.2),
		CFrame = CFrame.new(0, barBottomY + barH * 0.5, zCenter),
		Color = PALETTE.SlideBlack,
		Parent = parent,
	})
	CollectionService:AddTag(bar, "SlideGate")

	-- High-visibility yellow/black hazard bottom stripe
	makePart({
		Name = "SlideGateWarning",
		Size = Vector3.new(width + 2.2, 1.1, 3.45),
		CFrame = CFrame.new(0, barBottomY + 0.55, zCenter),
		Color = PALETTE.SlideYellow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	-- Support pillars on outer edges
	for _, sx in { -1, 1 } do
		makePart({
			Name = "SlideGatePillar",
			Size = Vector3.new(2.2, barBottomY + barH - yFloor, 3.2),
			CFrame = CFrame.new(
				sx * (width * 0.5 + 1.1),
				yFloor + (barBottomY + barH - yFloor) * 0.5,
				zCenter
			),
			Color = PALETTE.SlideBlack,
			Parent = parent,
		})
	end
end

local function addVaultBlock(parent: Instance, zCenter: number, yFloor: number, width: number)
	local vault = makePart({
		Name = "VaultBlock",
		Size = Vector3.new(width, VAULT_BLOCK_HEIGHT, 3.4),
		CFrame = CFrame.new(0, yFloor + VAULT_BLOCK_HEIGHT * 0.5, zCenter),
		Color = PALETTE.VaultBody,
		Parent = parent,
	})
	CollectionService:AddTag(vault, "VaultBlock")

	makePart({
		Name = "VaultTopStripe",
		Size = Vector3.new(width + 0.2, 0.45, 3.6),
		CFrame = CFrame.new(0, yFloor + VAULT_BLOCK_HEIGHT + 0.1, zCenter),
		Color = PALETTE.VaultAccent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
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
		-- Grand Final Mythic Gate spans the ENTIRE end of the 3,200-stud highway!
		portalWidth = HIGHWAY_WIDTH + 6
		portalHeight = 22
		portalCenter = Vector3.new(0, yFloor, zGate - 10)
		portalYawDeg = 0

		-- Grand Victory Plaza at the end of the highway + Monumental Sky Beacon visible down the entire track!
		makePart({
			Name = "MythicFinaleDeck",
			Size = Vector3.new(HIGHWAY_WIDTH + 24, DECK_THICKNESS, 48),
			CFrame = CFrame.new(0, yFloor - DECK_THICKNESS * 0.5, zGate - 16),
			Color = PALETTE.CloudStone,
			Parent = trackFolder,
		})
		makePart({
			Name = "MythicHorizonBeacon",
			Size = Vector3.new(8, 360, 8),
			CFrame = CFrame.new(0, yFloor + 180, zGate - 14),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = pModel,
		})
	else
		-- Easy-to-enter wide angled side pull-off bay (42° angled toward approaching runner for effortless high-speed swerve-in!)
		local sideSign = if spec.Side == "East" then 1 else -1
		portalWidth = 22
		portalCenter = Vector3.new(sideSign * (HIGHWAY_WIDTH * 0.5 + 17), yFloor, zGate - 4)
		portalYawDeg = if sideSign > 0 then -42 else 42

		-- Wide flush pull-off deck extending seamlessly out from the highway edge
		makePart({
			Name = spec.Name .. "_PullOffDeck",
			Size = Vector3.new(38, DECK_THICKNESS, 54),
			CFrame = CFrame.new(
				sideSign * (HIGHWAY_WIDTH * 0.5 + 16),
				yFloor - DECK_THICKNESS * 0.5,
				zGate
			),
			Color = PALETTE.CloudStone,
			Parent = trackFolder,
		})
		-- Glowing angled guide strip on the highway floor pulling eyes right into the easy bay!
		makePart({
			Name = spec.Name .. "_GuideStrip",
			Size = Vector3.new(12, 0.24, 28),
			CFrame = CFrame.new(sideSign * (HIGHWAY_WIDTH * 0.5 + 3), yFloor + 0.14, zGate + 8)
				* CFrame.Angles(0, math.rad(portalYawDeg), 0),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = trackFolder,
		})
		-- Grounded Overhead Highway Gantry Arch (pylons + top neon beam — zero floating bars!)
		for _, sx in { -1, 1 } do
			makePart({
				Name = spec.Name .. "_GantryPylon",
				Size = Vector3.new(2.2, 20, 2.2),
				CFrame = CFrame.new(sx * (HIGHWAY_WIDTH * 0.5 + 2.4), yFloor + 10, zGate + 28),
				Color = PALETTE.CloudStone,
				CanCollide = false,
				CanQuery = false,
				Parent = trackFolder,
			})
		end
		local milestoneBar = makePart({
			Name = spec.Name .. "_OverheadBanner",
			Size = Vector3.new(HIGHWAY_WIDTH + 7.2, 2.4, 2.4),
			CFrame = CFrame.new(0, yFloor + 20.6, zGate + 28),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = trackFolder,
		})
		createFloatingSign(
			milestoneBar,
			Vector3.new(0, 5.2, 0),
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

	-- Monumental glowing tier archway
	makePart({
		Name = "PillarL",
		Size = Vector3.new(3.0, portalHeight, 3.4),
		CFrame = portalCf * CFrame.new(-(portalWidth * 0.5 + 1.5), portalHeight * 0.5, 0),
		Color = PALETTE.CloudStone,
		Parent = pModel,
	})
	makePart({
		Name = "PillarR",
		Size = Vector3.new(3.0, portalHeight, 3.4),
		CFrame = portalCf * CFrame.new(portalWidth * 0.5 + 1.5, portalHeight * 0.5, 0),
		Color = PALETTE.CloudStone,
		Parent = pModel,
	})
	makePart({
		Name = "TopArch",
		Size = Vector3.new(portalWidth + 6.4, 3.2, 3.8),
		CFrame = portalCf * CFrame.new(0, portalHeight + 1.6, 0),
		Color = spec.Color,
		Material = Enum.Material.Neon,
		Parent = pModel,
	})

	-- Trigger curtain tagged ExtractionPortal with full server-authoritative tier attributes!
	local curtain = makePart({
		Name = "PortalTrigger",
		Size = Vector3.new(portalWidth, portalHeight, 4.2),
		CFrame = portalCf * CFrame.new(0, portalHeight * 0.5, 0),
		Color = spec.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.32,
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
		Vector3.new(0, portalHeight * 0.5 + 5.8, 0),
		spec.Label,
		spec.Subtitle,
		spec.Color
	)

	-- 22-stud NoCampZone directly in front of each Extraction Portal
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
	local oldTrack = worldRoot:FindFirstChild("EscapeTrack")
	if oldTrack then
		oldTrack:Destroy()
	end
	local oldWaypoints = worldRoot:FindFirstChild("TrackWaypoints")
	if oldWaypoints then
		oldWaypoints:Destroy()
	end
	local oldExt = worldRoot:FindFirstChild("ExtractionZone")
	if oldExt then
		oldExt:Destroy()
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

	-- 1. Drop-In Ramp: Z = -125 (Y = 95) sloping straight North to Z = -245 (Y = 22)
	local dropStart = Vector3.new(0, 95, START_Z)
	local dropEnd = Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)
	local dropDelta = dropEnd - dropStart
	local dropLen = dropDelta.Magnitude
	local dropMid = (dropStart + dropEnd) * 0.5
	local dropCf = CFrame.lookAt(dropMid, dropEnd)

	makePart({
		Name = "DropInRamp",
		Size = Vector3.new(HIGHWAY_WIDTH, DECK_THICKNESS, dropLen + 4),
		CFrame = dropCf * CFrame.new(0, -DECK_THICKNESS * 0.5, 0),
		Color = PALETTE.TrackDeck,
		Parent = trackFolder,
	})
	local dropBoost = makePart({
		Name = "DropInBoostStrip",
		Size = Vector3.new(12, 0.35, dropLen * 0.65),
		CFrame = dropCf * CFrame.new(0, 0.2, 0),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = trackFolder,
	})
	CollectionService:AddTag(dropBoost, "BoostRamp")

	-- 2. Main 3,080-stud Straight Super-Highway Deck (chunked into clean 160-stud slabs, zero Z-fighting)
	local highwayStartZ = START_Z - DROPIN_LEN -- -245
	local highwayEndZ = START_Z - TOTAL_LENGTH -- -3325
	local slabLen = 160
	local zCursor = highwayStartZ
	local slabIdx = 0
	while zCursor > highwayEndZ do
		slabIdx += 1
		local nextZ = math.max(highwayEndZ, zCursor - slabLen)
		local len = zCursor - nextZ
		local midZ = (zCursor + nextZ) * 0.5

		makePart({
			Name = string.format("HighwayDeck_%02d", slabIdx),
			Size = Vector3.new(HIGHWAY_WIDTH, DECK_THICKNESS, len),
			CFrame = CFrame.new(0, HIGHWAY_Y - DECK_THICKNESS * 0.5, midZ),
			Color = if slabIdx % 2 == 0 then PALETTE.TrackDeck else PALETTE.CloudStone,
			Parent = trackFolder,
		})
		-- Crisp side trim rails & periodic grounded canyon support columns
		for _, sx in { -1, 1 } do
			makePart({
				Name = "HighwayTrim",
				Size = Vector3.new(1.4, 0.9, len),
				CFrame = CFrame.new(sx * (HIGHWAY_WIDTH * 0.5 + 0.7), HIGHWAY_Y - 0.1, midZ),
				Color = PALETTE.TrackTrim,
				CanCollide = false,
				CanQuery = false,
				Parent = trackFolder,
			})
		end
		if slabIdx % 2 == 1 then
			makePart({
				Name = "SupportPillar",
				Size = Vector3.new(8, 86, 8),
				CFrame = CFrame.new(0, HIGHWAY_Y - DECK_THICKNESS - 43, midZ),
				Color = PALETTE.CliffUpper,
				CanCollide = false,
				CanQuery = false,
				Parent = trackFolder,
			})
		end
		zCursor = nextZ
	end

	-- 3. Escalating Tachyon Flow Parkour Setpieces across all 5 Sectors (0..3,200 studs!)
	-- Sector 1 (245..765): Wide Dual Wall-Run Canyon + Boost Pads
	addBoostPad(trackFolder, -320, HIGHWAY_Y, 26, 12)
	addWallRunPanel(trackFolder, -460, HIGHWAY_Y, 130, 26, -1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addWallRunPanel(trackFolder, -460, HIGHWAY_Y, 130, 26, 1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addVaultBlock(trackFolder, -600, HIGHWAY_Y, 16)
	addBoostPad(trackFolder, -660, HIGHWAY_Y, 24, 12)

	-- Sector 2 (765..1405): SlideGate + Vault Rhythm & Alternating Wall-Runs
	addBoostPad(trackFolder, -880, HIGHWAY_Y, 24, 12)
	addSlideGate(trackFolder, -960, HIGHWAY_Y, HIGHWAY_WIDTH)
	addVaultBlock(trackFolder, -996, HIGHWAY_Y, 18)
	addSlideGate(trackFolder, -1060, HIGHWAY_Y, HIGHWAY_WIDTH)
	addWallRunPanel(trackFolder, -1180, HIGHWAY_Y, 120, 26, -1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addWallRunPanel(trackFolder, -1260, HIGHWAY_Y, 120, 26, 1, HIGHWAY_WIDTH * 0.5 + 1.2)

	-- Sector 3 (1405..2045): High-Flow Wall-Run Gauntlet + Double Vault + Boosts
	addBoostPad(trackFolder, -1520, HIGHWAY_Y, 28, 12)
	addWallRunPanel(trackFolder, -1640, HIGHWAY_Y, 140, 28, -1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addWallRunPanel(trackFolder, -1640, HIGHWAY_Y, 140, 28, 1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addSlideGate(trackFolder, -1780, HIGHWAY_Y, HIGHWAY_WIDTH)
	addVaultBlock(trackFolder, -1820, HIGHWAY_Y, 20)
	addBoostPad(trackFolder, -1900, HIGHWAY_Y, 28, 12)

	-- Sector 4 (2045..2685): Turbo Obstacle Gauntlet (high speed, rapid flow combos!)
	addBoostPad(trackFolder, -2160, HIGHWAY_Y, 28, 14)
	addSlideGate(trackFolder, -2240, HIGHWAY_Y, HIGHWAY_WIDTH)
	addVaultBlock(trackFolder, -2272, HIGHWAY_Y, 22)
	addSlideGate(trackFolder, -2316, HIGHWAY_Y, HIGHWAY_WIDTH)
	addWallRunPanel(trackFolder, -2440, HIGHWAY_Y, 150, 28, -1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addWallRunPanel(trackFolder, -2440, HIGHWAY_Y, 150, 28, 1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addBoostPad(trackFolder, -2580, HIGHWAY_Y, 28, 14)

	-- Sector 5 (2685..3325): Final Mythic Overdrive Sprint!
	addBoostPad(trackFolder, -2800, HIGHWAY_Y, 32, 16)
	addWallRunPanel(trackFolder, -2940, HIGHWAY_Y, 160, 30, -1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addWallRunPanel(trackFolder, -2940, HIGHWAY_Y, 160, 30, 1, HIGHWAY_WIDTH * 0.5 + 1.2)
	addSlideGate(trackFolder, -3080, HIGHWAY_Y, HIGHWAY_WIDTH)
	addVaultBlock(trackFolder, -3118, HIGHWAY_Y, 22)
	addBoostPad(trackFolder, -3190, HIGHWAY_Y, 42, 18)

	-- 4. Build all 5 Tiered Risk-vs-Reward Extraction Portals + NoCampZones along the Highway!
	for _, spec in PORTAL_TIERS do
		buildTieredExtractionPortal(extFolder, trackFolder, spec)
	end

	-- 5. Generate 128 Synchronized TrackWaypoints straight down the 3,200-stud highway!
	local stepDist = TOTAL_LENGTH / WAYPOINT_COUNT
	for i = 1, WAYPOINT_COUNT do
		local dist = (i - 0.5) * stepDist
		local z = START_Z - dist
		local y = getHighwayFloorY(dist)

		local action = "Run"
		local speedMult = 1.05
		if dist <= DROPIN_LEN then
			action = "Run"
			speedMult = 1.20
		elseif
			(z <= -945 and z >= -975)
			or (z <= -1045 and z >= -1075)
			or (z <= -1765 and z >= -1795)
			or (z <= -2225 and z >= -2255)
			or (z <= -2300 and z >= -2332)
			or (z <= -3065 and z >= -3095)
		then
			action = "Slide"
			speedMult = 1.15
		elseif
			(z <= -588 and z >= -612)
			or (z <= -984 and z >= -1008)
			or (z <= -1808 and z >= -1832)
			or (z <= -2260 and z >= -2284)
			or (z <= -3106 and z >= -3130)
		then
			action = "Jump"
			speedMult = 1.10
		elseif z <= -1120 and z >= -1240 then
			action = "WallRunLeft"
			speedMult = 1.18
		elseif z <= -1200 and z >= -1320 then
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
