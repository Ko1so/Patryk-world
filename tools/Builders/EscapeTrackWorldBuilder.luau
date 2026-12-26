--!strict
-- M10-15: Winding, Slimmer & Ultra-Varied 6,400-Stud 5-Biome Ribbon Escape Highway
-- (2x Portal Spacing = 1,280m each) + 5 Tiered Risk-vs-Reward Extraction Portals
-- + 256 Tangent-Aligned Synchronized TrackWaypoints (AI Guards + 64 RunLettuces!).
--
-- Features:
--   - Sweeping S-Curve spine (+-40..66 studs laterally) with smooth elevation undulations & zero Z-fighting.
--   - Slimmer, agile high-speed lanes (12-14 studs main ribbon, 9-11 studs side splits, 6.5-7.5 studs skill beams).
--   - 5 Distinct Themes transforming at every Extraction Gate:
--       Zone 1 (0..1,280m)     -> ROYAL CASTLE & GRASSY MEADOWS   -> BRONZE GATE  (1.00x)
--       Zone 2 (1,280..2,560m) -> METRO SKYLINE ROOFTOPS (CITY!)  -> SILVER GATE  (1.50x Silver)
--       Zone 3 (2,560..3,840m) -> GOLDEN DESERT CANYON & PYRAMIDS -> GOLD GATE    (+1 Rarity, 2.25x)
--       Zone 4 (3,840..5,120m) -> VOLCANIC OBSIDIAN CITADEL       -> DIAMOND GATE (+1 Rarity, 3.50x)
--       Zone 5 (5,120..6,400m) -> CYBER NEON OVERDRIVE SPACEWAY   -> MYTHIC GATE  (+2 Rarity, 5.00x)
--   - High obstacle & geometry variety: stepping-stone moat hops, stepped skyscraper rooftop jumps,
--     zig-zag oasis mesas, magma pillar leaps, curving twin iron beams, corkscrew high/low cyber splits,
--     curved WallRuns, diagonal skybridge crossovers, SlideGates & VaultBlocks.

local CollectionService = game:GetService("CollectionService")

local START_Z = -125
local DROPIN_LEN = 120 -- Z = -125 .. -245 (Y = 95 -> 22)
local HIGHWAY_Y = 22
local WORLD_FLOOR_Y = -36 -- Continuous grounded 5-biome landscape floor well above VoidFallY (-80)
local WORLD_FLOOR_WIDTH = 1500
local ZONE_LEN = 1280
local TOTAL_LENGTH = ZONE_LEN * 5 -- 6,400 studs
local DECK_THICKNESS = 2.6
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local WAYPOINT_COUNT = 256

local PALETTE = {
	-- Shared Parkour Readability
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
	MoatBlue = Color3.fromRGB(48, 168, 232),
	TreeTrunk = Color3.fromRGB(118, 76, 44),
	TreeLeaf = Color3.fromRGB(72, 176, 62),
	BronzeAccent = Color3.fromRGB(205, 118, 48),

	-- Zone 2: Metro Skyline Rooftops
	RoofTar = Color3.fromRGB(84, 90, 102),
	RoofConcrete = Color3.fromRGB(218, 224, 232),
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
	OasisWater = Color3.fromRGB(42, 206, 226),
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

-- Gate X anchors so even the 5 Gate Plazas weave gently left & right across the horizon!
local GATE_X = {
	[0] = 0, -- Start / Castle Entry
	[1] = 16, -- Bronze Gate (1,280m)
	[2] = -20, -- Silver Gate (2,560m)
	[3] = 24, -- Gold Gate (3,840m)
	[4] = -22, -- Diamond Gate (5,120m)
	[5] = 0, -- Mythic End Gate (6,400m)
}

-- Parametric smooth S-Curve centerline (X, Y) for ANY Z along the 6,400-stud highway!
local function getSpineXY(z: number): (number, number)
	local dist = START_Z - z
	if dist <= DROPIN_LEN then
		local t = math.clamp(dist / DROPIN_LEN, 0, 1)
		return 0, 95 + (HIGHWAY_Y - 95) * t
	end
	if dist <= DROPIN_LEN + 45 then
		return 0, HIGHWAY_Y
	end

	local clampedDist = math.clamp(dist, 0, TOTAL_LENGTH)
	local zoneIdx = math.clamp(math.floor(clampedDist / ZONE_LEN) + 1, 1, 5)
	local zoneStartDist = (zoneIdx - 1) * ZONE_LEN
	local localDist = clampedDist - zoneStartDist

	-- Keep Gate Plazas and immediate entry/exit flat & smooth
	local u = math.clamp(localDist / ZONE_LEN, 0, 1)
	local x0 = GATE_X[zoneIdx - 1] or 0
	local x1 = GATE_X[zoneIdx] or 0
	local smoothT = u * u * (3 - 2 * u)
	local baseX = x0 + (x1 - x0) * smoothT

	-- Double smoothstep envelope = 0 at u=0 and u=1 (clean plazas!) and full S-curve inside each biome!
	local env = math.sin(u * math.pi)
	local env2 = env * env

	local waveAmp = 34 + zoneIdx * 6 -- 40 studs in Castle -> 64 studs sweeping cyber S-bends!
	local waveFreq = if zoneIdx % 2 == 1 then 2.0 else 2.5
	local waveSign = if zoneIdx % 2 == 1 then 1 else -1
	local swayX = waveSign * waveAmp * math.sin(u * math.pi * waveFreq) * env2

	-- Gentle rolling spine hills inside each biome (+0..6 studs), flat at Gate Plazas & Mid-Hubs
	local hillY = 5.5 * math.sin(u * math.pi * 2) * env2

	-- Keep Zone 1 drop-in courtyard at X=0, Y=22 cleanly
	if zoneIdx == 1 and localDist < 175 then
		local blend = math.clamp((localDist - 120) / 55, 0, 1)
		local bSmooth = blend * blend * (3 - 2 * blend)
		return (baseX + swayX) * bSmooth, HIGHWAY_Y + hillY * bSmooth
	end

	return baseX + swayX, HIGHWAY_Y + hillY
end

local function getSpinePoint(z: number): Vector3
	local sx, sy = getSpineXY(z)
	return Vector3.new(sx, sy, z)
end

-- Returns a CFrame at z sitting on the spine and facing smoothly along the curve toward -Z
local function getSpineCFrame(z: number): CFrame
	local p = getSpinePoint(z)
	local pAhead = getSpinePoint(z - 12)
	return CFrame.lookAt(p, pAhead)
end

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
		PlazaHalfWidth = 37,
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
		PlazaHalfWidth = 38,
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
		PlazaHalfWidth = 38,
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
		PlazaHalfWidth = 38,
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
		PlazaHalfWidth = 40,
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
	bb.Size = UDim2.fromScale(25, 6.8)
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 520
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

-- Flush bridge / ramp connecting any two 3D floor points with optional grounded pillar & neon rails
local function addFlushSegment(
	parent: Instance,
	name: string,
	pA: Vector3,
	pB: Vector3,
	width: number,
	topColor: Color3,
	topMat: Enum.Material,
	underColor: Color3?,
	underDepth: number?,
	neonRailColor: Color3?,
	microYOffset: number?
)
	local delta = pB - pA
	local len = delta.Magnitude
	if len < 0.8 then
		return
	end
	local yOff = microYOffset or 0
	local mid = (pA + pB) * 0.5 + Vector3.new(0, yOff, 0)
	local cf = CFrame.lookAt(mid, pB + Vector3.new(0, yOff, 0))

	makePart({
		Name = name,
		Size = Vector3.new(width, DECK_THICKNESS, len + 1.8),
		CFrame = cf * CFrame.new(0, -DECK_THICKNESS * 0.5, 0),
		Color = topColor,
		Material = topMat,
		TopSurface = if topMat == Enum.Material.Grass
			then Enum.SurfaceType.Studs
			else Enum.SurfaceType.Smooth,
		Parent = parent,
	})

	if underColor and underDepth and underDepth > 0 then
		makePart({
			Name = name .. "_Base",
			Size = Vector3.new(math.max(4, width - 1.0), underDepth, math.max(4, len - 0.6)),
			CFrame = cf * CFrame.new(0, -DECK_THICKNESS - underDepth * 0.5, 0),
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
				Name = name .. "_Rail",
				Size = Vector3.new(0.55, 0.45, len + 1.4),
				CFrame = cf * CFrame.new(sx * (width * 0.5 + 0.28), 0.1, 0),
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

-- Builds a smooth, winding curved ribbon along any parametric (xFn(z), yFn(z)) path!
-- Optional gapRanges ({{ zGapStart, zGapEnd }, ...} with zGapStart > zGapEnd) cuts clean chasms
-- right underneath mandatory WallRun walls so players MUST ride the walls across!
local function addCurvedRibbon(
	parent: Instance,
	namePrefix: string,
	zFrom: number,
	zTo: number,
	stepLen: number,
	width: number,
	xFn: (z: number) -> number,
	yFn: (z: number) -> number,
	topColor: Color3,
	topMat: Enum.Material,
	underColor: Color3?,
	underDepth: number?,
	neonRailColor: Color3?,
	gapRanges: { { number } }?
)
	local spans: { { number } } = {}
	if gapRanges and #gapRanges > 0 then
		local curStart = zFrom
		for _, gap in gapRanges do
			local gStart = math.min(curStart, gap[1])
			local gEnd = math.max(zTo, gap[2])
			if curStart - gStart > 2 then
				table.insert(spans, { curStart, gStart })
			end
			curStart = math.min(curStart, gEnd)
		end
		if curStart - zTo > 2 then
			table.insert(spans, { curStart, zTo })
		end
	else
		table.insert(spans, { zFrom, zTo })
	end

	local segIndex = 0
	for _, span in spans do
		local sFrom = span[1]
		local sTo = span[2]
		local totalZ = math.abs(sFrom - sTo)
		local steps = math.max(1, math.round(totalZ / stepLen))
		local dz = (sTo - sFrom) / steps

		for i = 0, steps - 1 do
			segIndex += 1
			local zA = sFrom + dz * i
			local zB = sFrom + dz * (i + 1)
			local pA = Vector3.new(xFn(zA), yFn(zA), zA)
			local pB = Vector3.new(xFn(zB), yFn(zB), zB)
			-- Alternate tiny 0.006-stud micro-Y offset to guarantee zero Z-fighting across overlaps!
			local microY = if segIndex % 2 == 0 then 0 else 0.006
			local segUnder = if underColor and (underDepth or 0) > 0 then underColor else nil
			addFlushSegment(
				parent,
				string.format("%s_%02d", namePrefix, segIndex),
				pA,
				pB,
				width,
				topColor,
				topMat,
				segUnder,
				underDepth,
				neonRailColor,
				microY
			)
		end
	end
end

-- Builds a chain of discrete stepping platforms / rooftops / mesas with crisp jump gaps!
local function addSteppingChain(
	parent: Instance,
	namePrefix: string,
	zFrom: number,
	zTo: number,
	count: number,
	gapStuds: number,
	width: number,
	xFn: (z: number, idx: number) -> number,
	yFn: (z: number, idx: number) -> number,
	topColor: Color3,
	topMat: Enum.Material,
	underColor: Color3,
	underDepth: number,
	addBoostOnLaunch: boolean,
	isCityBuilding: boolean?,
	neonRailColor: Color3?
)
	local totalZ = math.abs(zFrom - zTo)
	local slotLen = totalZ / count
	local padLen = math.max(14, slotLen - gapStuds)

	for i = 1, count do
		local zCenter = zFrom - (i - 0.5) * slotLen
		local zA = zCenter + padLen * 0.5
		local zB = zCenter - padLen * 0.5
		local cx = xFn(zCenter, i)
		local cy = yFn(zCenter, i)
		local pA = Vector3.new(cx, cy, zA)
		local pB = Vector3.new(cx, cy, zB)

		addFlushSegment(
			parent,
			string.format("%s_%d", namePrefix, i),
			pA,
			pB,
			width,
			topColor,
			topMat,
			underColor,
			underDepth,
			neonRailColor,
			0
		)

		if isCityBuilding then
			for _, yOff in { -14, -34, -56 } do
				makePart({
					Name = namePrefix .. "_Win",
					Size = Vector3.new(width + 0.8, 3.8, math.max(6, padLen - 5)),
					CFrame = CFrame.new(cx, cy + yOff, zCenter),
					Color = if yOff == -34 then PALETTE.WindowWarm else PALETTE.WindowLit,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = parent,
				})
			end
		end

		if addBoostOnLaunch and i < count then
			local boost = makePart({
				Name = "BoostRamp",
				Size = Vector3.new(math.min(8, width - 2), 0.35, math.min(18, padLen * 0.4)),
				CFrame = CFrame.new(cx, cy + 0.18, zB + math.min(10, padLen * 0.25)),
				Color = PALETTE.BoostLime,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
				Parent = parent,
			})
			CollectionService:AddTag(boost, "BoostRamp")
		end
	end
end

-- Curve-aligned obstacles placed directly on the winding spine (or offset lane)!
local function addBoostAtCF(parent: Instance, cf: CFrame, length: number, width: number)
	local boost = makePart({
		Name = "BoostRamp",
		Size = Vector3.new(width, 0.35, length),
		CFrame = cf * CFrame.new(0, 0.18, 0),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	CollectionService:AddTag(boost, "BoostRamp")
end

-- Curved mandatory WallRun wall hugging the exact winding spine curve across a chasm gap!
-- Extends +18 studs before the gap and -18 studs past the gap with a grounded support pier & Boost launch!
local function addCurvedWallRun(
	parent: Instance,
	zGapStart: number,
	zGapEnd: number,
	height: number,
	sideSign: number,
	laneHalfWidth: number,
	bodyColor: Color3?,
	stripeColor: Color3?
)
	-- Launch boost right before the chasm edge so players always enter the WallRun at full momentum!
	addBoostAtCF(parent, getSpineCFrame(zGapStart + 14), 22, math.max(8, laneHalfWidth * 1.35))

	local zStart = zGapStart + 18
	local zEnd = zGapEnd - 18
	local segments = 5
	local dz = (zEnd - zStart) / segments
	local wallOffset = sideSign * (laneHalfWidth + 1.0)
	local innerX = wallOffset - sideSign * 1.18

	for i = 0, segments - 1 do
		local zA = zStart + dz * i
		local zB = zStart + dz * (i + 1)
		local pA = getSpinePoint(zA)
		local pB = getSpinePoint(zB)
		local segLen = (pB - pA).Magnitude + 1.4
		local mid = (pA + pB) * 0.5
		local cf = CFrame.lookAt(mid, pB)

		local wall = makePart({
			Name = if sideSign < 0 then "WallRunLeft" else "WallRunRight",
			Size = Vector3.new(2.2, height, segLen),
			CFrame = cf * CFrame.new(wallOffset, height * 0.5 - 1.0, 0),
			Color = bodyColor or PALETTE.WallRunBack,
			Parent = parent,
		})
		CollectionService:AddTag(wall, "WallRun")

		-- Grounded structural pier anchoring the WallRun wall down into the biome world floor
		local pierDepth = math.max(12, mid.Y - WORLD_FLOOR_Y + 4)
		makePart({
			Name = "WallRunSupportPier",
			Size = Vector3.new(2.6, pierDepth, segLen - 0.6),
			CFrame = cf * CFrame.new(wallOffset, -1.0 - pierDepth * 0.5, 0),
			Color = bodyColor or PALETTE.WallRunBack,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})

		for _, yRatio in { 0.20, 0.52, 0.84 } do
			makePart({
				Name = "WallRunStripe",
				Size = Vector3.new(0.18, 0.95, segLen - 0.6),
				CFrame = cf * CFrame.new(innerX, height * yRatio - 1.0, 0),
				Color = stripeColor or PALETTE.WallRunCyan,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

local function addSlideGateAtCF(parent: Instance, cf: CFrame, width: number, barColor: Color3?)
	local barH = 4.4
	local barBottomY = SLIDE_GATE_CLEARANCE
	local bar = makePart({
		Name = "SlideGate",
		Size = Vector3.new(width + 1.4, barH, 3.0),
		CFrame = cf * CFrame.new(0, barBottomY + barH * 0.5, 0),
		Color = barColor or PALETTE.SlideBlack,
		Parent = parent,
	})
	CollectionService:AddTag(bar, "SlideGate")

	makePart({
		Name = "SlideGateWarning",
		Size = Vector3.new(width + 1.6, 1.0, 3.25),
		CFrame = cf * CFrame.new(0, barBottomY + 0.5, 0),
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
			Size = Vector3.new(1.6, barBottomY + barH, 3.0),
			CFrame = cf * CFrame.new(sx * (width * 0.5 + 0.8), (barBottomY + barH) * 0.5, 0),
			Color = barColor or PALETTE.SlideBlack,
			Parent = parent,
		})
	end
end

local function addVaultAtCF(parent: Instance, cf: CFrame, width: number, bodyColor: Color3?)
	local vault = makePart({
		Name = "VaultBlock",
		Size = Vector3.new(width, VAULT_BLOCK_HEIGHT, 3.2),
		CFrame = cf * CFrame.new(0, VAULT_BLOCK_HEIGHT * 0.5, 0),
		Color = bodyColor or PALETTE.VaultBody,
		Parent = parent,
	})
	CollectionService:AddTag(vault, "VaultBlock")

	makePart({
		Name = "VaultTopStripe",
		Size = Vector3.new(width + 0.2, 0.42, 3.4),
		CFrame = cf * CFrame.new(0, VAULT_BLOCK_HEIGHT + 0.08, 0),
		Color = PALETTE.VaultAccent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- =============================================================================
-- THEMED BIOME LANDMARK PROPS (Non-collidable, 60 FPS!)
-- =============================================================================
local function addCastleWatchtower(parent: Instance, pos: Vector3, height: number)
	makePart({
		Name = "CastleTower",
		Size = Vector3.new(13, height + 65, 13),
		CFrame = CFrame.new(pos.X, pos.Y + (height - 65) * 0.5, pos.Z),
		Color = PALETTE.CastleStone,
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CastleTowerCrown",
		Size = Vector3.new(16, 4.5, 16),
		CFrame = CFrame.new(pos.X, pos.Y + height + 2.2, pos.Z),
		Color = PALETTE.CastleBrick,
		Material = Enum.Material.Brick,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CastleBanner",
		Size = Vector3.new(4.5, 11, 0.8),
		CFrame = CFrame.new(pos.X, pos.Y + height - 6, pos.Z + 7.0),
		Color = PALETTE.CastleBanner,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function addMeadowTree(parent: Instance, pos: Vector3)
	makePart({
		Name = "CastleTreeTrunk",
		Size = Vector3.new(2.4, 9.5, 2.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.75, 0)),
		Color = PALETTE.TreeTrunk,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CastleTreeLeaf",
		Size = Vector3.new(9.8, 7.0, 9.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 12.0, 0)),
		Color = PALETTE.TreeLeaf,
		TopSurface = Enum.SurfaceType.Studs,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function addBackgroundSkyscraper(
	parent: Instance,
	xPos: number,
	zPos: number,
	width: number,
	topY: number,
	color: Color3
)
	local totalH = topY + 115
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
		Size = Vector3.new(width + 0.6, 3.0, width + 0.6),
		CFrame = CFrame.new(xPos, topY - 4, zPos),
		Color = PALETTE.WindowLit,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = "SkylineAntenna",
		Size = Vector3.new(1.0, 22, 1.0),
		CFrame = CFrame.new(xPos, topY + 11, zPos),
		Color = PALETTE.CityRed,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

-- Monumental 6-tier Stepped Desert Pyramid anchored solidly into the sandy desert floor + dune skirt!
local function addDesertPyramid(parent: Instance, pos: Vector3, baseWidth: number)
	-- Wide golden sand dune skirt grounding the pyramid base seamlessly into the desert
	makePart({
		Name = "PyramidSandDuneBase",
		Size = Vector3.new(baseWidth + 56, 10, baseWidth + 56),
		CFrame = CFrame.new(pos.X, pos.Y + 3, pos.Z),
		Color = PALETTE.DesertSand,
		Material = Enum.Material.Sand,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local tierH = 15
	for t = 1, 6 do
		local w = baseWidth * (1 - (t - 1) * 0.16)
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
		Size = Vector3.new(2.2, 8.5, 2.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.25, 0)),
		Color = PALETTE.CactusGreen,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CactusArm",
		Size = Vector3.new(6.2, 1.8, 1.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 5.4, 0)),
		Color = PALETTE.CactusGreen,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function addObsidianSpire(parent: Instance, pos: Vector3, height: number)
	makePart({
		Name = "ObsidianSpire",
		Size = Vector3.new(11, height + 70, 11),
		CFrame = CFrame.new(pos.X, pos.Y + (height - 70) * 0.5, pos.Z),
		Color = PALETTE.ObsidianRock,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "MagmaVein",
		Size = Vector3.new(11.6, 5.0, 11.6),
		CFrame = CFrame.new(pos.X, pos.Y + height * 0.55, pos.Z),
		Color = PALETTE.LavaGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

local function addCyberMonolith(parent: Instance, pos: Vector3, height: number, accent: Color3)
	makePart({
		Name = "CyberMonolith",
		Size = Vector3.new(13, height + 80, 13),
		CFrame = CFrame.new(pos.X, pos.Y + (height - 80) * 0.5, pos.Z),
		Color = PALETTE.CyberTower,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "CyberNeonRing",
		Size = Vector3.new(14, 2.2, 14),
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
		Size = Vector3.new(6.8, 6.8, 6.8),
		CFrame = CFrame.new(pos.X, pos.Y + height + 11, pos.Z)
			* CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = accent,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

local function addSpeedArchAtCF(
	parent: Instance,
	cf: CFrame,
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
			Size = Vector3.new(2.4, height, 2.4),
			CFrame = cf * CFrame.new(sx * half, height * 0.5, 0),
			Color = pillarColor,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
	makePart({
		Name = "SpeedArchBeam",
		Size = Vector3.new(spanWidth + 2.6, 2.4, 2.6),
		CFrame = cf * CFrame.new(0, height + 1.1, 0),
		Color = beamColor,
		Material = if beamNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CastShadow = not beamNeon,
		Parent = parent,
	})
end

-- Compact, purposeful convergence hub sitting cleanly on the winding spine!
local function buildHubPlaza(
	parent: Instance,
	name: string,
	centerX: number,
	centerY: number,
	centerZ: number,
	width: number,
	length: number,
	topColor: Color3,
	topMat: Enum.Material,
	underColor: Color3,
	neonRailColor: Color3?
)
	addFlushSegment(
		parent,
		name,
		Vector3.new(centerX, centerY, centerZ + length * 0.5),
		Vector3.new(centerX, centerY, centerZ - length * 0.5),
		width,
		topColor,
		topMat,
		underColor,
		88,
		neonRailColor,
		0
	)
end

local function buildTieredExtractionPortal(
	extFolder: Folder,
	trackFolder: Folder,
	spec: PortalTierSpec
)
	local zGate = START_Z - spec.DistanceStuds
	local gateX, gateY = getSpineXY(zGate)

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
		portalWidth = 44
		portalHeight = 26
		portalCenter = Vector3.new(gateX, gateY, zGate - 16)
		portalYawDeg = 0

		buildHubPlaza(
			trackFolder,
			"MythicFinalePlaza",
			gateX,
			gateY,
			zGate - 12,
			spec.PlazaHalfWidth * 2,
			64,
			spec.PlazaColor,
			spec.PlazaMaterial,
			PALETTE.CyberTower,
			spec.Color
		)
		makePart({
			Name = "MythicHorizonBeacon",
			Size = Vector3.new(12, 520, 12),
			CFrame = CFrame.new(gateX, gateY + 260, zGate - 22),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.50,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = pModel,
		})
	else
		buildHubPlaza(
			trackFolder,
			spec.Name .. "_GatePlaza",
			gateX,
			gateY,
			zGate,
			spec.PlazaHalfWidth * 2,
			56,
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
		portalWidth = 22
		portalCenter = Vector3.new(gateX + sideSign * (spec.PlazaHalfWidth + 14), gateY, zGate - 4)
		portalYawDeg = if sideSign > 0 then -38 else 38

		makePart({
			Name = spec.Name .. "_PullOffDeck",
			Size = Vector3.new(34, DECK_THICKNESS, 52),
			CFrame = CFrame.new(
				gateX + sideSign * (spec.PlazaHalfWidth + 14),
				gateY - DECK_THICKNESS * 0.5,
				zGate
			),
			Color = spec.PlazaColor,
			Material = spec.PlazaMaterial,
			Parent = trackFolder,
		})
		makePart({
			Name = spec.Name .. "_GuideStrip",
			Size = Vector3.new(12, 0.24, 30),
			CFrame = CFrame.new(
				gateX + sideSign * (spec.PlazaHalfWidth - 2),
				gateY + 0.14,
				zGate + 6
			) * CFrame.Angles(0, math.rad(portalYawDeg), 0),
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
				Size = Vector3.new(2.6, 20, 2.6),
				CFrame = CFrame.new(gateX + sx * (spanW * 0.5), gateY + 10, zGate + 24),
				Color = PALETTE.CloudStone,
				CanCollide = false,
				CanQuery = false,
				Parent = trackFolder,
			})
		end
		local milestoneBar = makePart({
			Name = spec.Name .. "_OverheadBanner",
			Size = Vector3.new(spanW + 2.8, 2.4, 2.4),
			CFrame = CFrame.new(gateX, gateY + 20.6, zGate + 24),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = trackFolder,
		})
		createFloatingSign(
			milestoneBar,
			Vector3.new(0, 6.0, 0),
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

-- Helper: smooth flat-topped side-split lateral offset (M10-18) so parallel lanes exit wide plazas
-- already cleanly separated (+-26 studs, zero overlap with center spine!) and sweep out to +-48..54 studs
-- for ~36..42 studs of crisp open-sky breathing room across the middle 72% of every split!
local function makeSplitOffsetFn(
	zStart: number,
	zEnd: number,
	maxOffset: number
): (z: number) -> number
	local sign = if maxOffset >= 0 then 1 else -1
	local absMax = math.abs(maxOffset)
	local plazaEdgeOffset = math.min(27, absMax * 0.52)
	return function(z: number): number
		local u = math.clamp((zStart - z) / math.max(1, zStart - zEnd), 0, 1)
		local ramp: number
		if u < 0.14 then
			local t = u / 0.14
			ramp = t * t * (3 - 2 * t)
		elseif u > 0.86 then
			local t = (1 - u) / 0.14
			ramp = t * t * (3 - 2 * t)
		else
			ramp = 1
		end
		return sign * (plazaEdgeOffset + (absMax - plazaEdgeOffset) * ramp)
	end
end

-- =============================================================================
-- CONTINUOUS 5-BIOME GROUNDED WORLD FLOOR & HORIZON LANDSCAPE (M10-19)
-- Spans Z = -20..-6,760, Width = 1,500 studs at Y = -36 (CanCollide=false so VoidFallY=-80 works!)
-- Ensures NOTHING floats in empty sky void across all 5 biomes!
-- =============================================================================
local function buildBiomeWorldFloor(parent: Instance)
	local floorFolder = Instance.new("Folder")
	floorFolder.Name = "BiomeWorldFloors"
	floorFolder.Parent = parent

	-- 1. ZONE 1 (Castle Meadows, Z = -20..-1,405): Emerald Grass Valley + Hills + Valley River
	makePart({
		Name = "Z1_ValleyGrassFloor",
		Size = Vector3.new(WORLD_FLOOR_WIDTH, 4, 1390),
		CFrame = CFrame.new(0, WORLD_FLOOR_Y - 2, -715),
		Color = PALETTE.CastleGrass,
		Material = Enum.Material.Grass,
		CanCollide = false,
		CanQuery = false,
		Parent = floorFolder,
	})
	makePart({
		Name = "Z1_ValleyRiver",
		Size = Vector3.new(120, 0.8, 1380),
		CFrame = CFrame.new(0, WORLD_FLOOR_Y + 0.3, -715),
		Color = PALETTE.MoatBlue,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = floorFolder,
	})
	for i, zHill in { -220, -480, -760, -1040, -1290 } do
		for _, side in { -1, 1 } do
			local h = 18 + ((i + (if side > 0 then 1 else 0)) % 3) * 10
			local hx = side * (280 + (i % 2) * 90)
			makePart({
				Name = "Z1_MeadowHill",
				Size = Vector3.new(240, h, 280),
				CFrame = CFrame.new(hx, WORLD_FLOOR_Y + h * 0.5 - 2, zHill),
				Color = if i % 2 == 0 then PALETTE.CastleGrass else PALETTE.TreeLeaf,
				Material = Enum.Material.Grass,
				CanCollide = false,
				CanQuery = false,
				Parent = floorFolder,
			})
		end
	end

	-- 2. ZONE 2 (Metro Skyline, Z = -1,405..-2,685): Dark City Street Grid + Downtown Blocks
	makePart({
		Name = "Z2_MetroStreetFloor",
		Size = Vector3.new(WORLD_FLOOR_WIDTH, 4, 1286),
		CFrame = CFrame.new(0, WORLD_FLOOR_Y - 2, -2045),
		Color = Color3.fromRGB(36, 40, 50),
		Material = Enum.Material.Concrete,
		CanCollide = false,
		CanQuery = false,
		Parent = floorFolder,
	})
	for _, xAve in { -360, -180, 0, 180, 360 } do
		makePart({
			Name = "Z2_MetroAvenueGlow",
			Size = Vector3.new(4, 0.6, 1270),
			CFrame = CFrame.new(xAve, WORLD_FLOOR_Y + 0.3, -2045),
			Color = if xAve == 0 then PALETTE.WindowWarm else PALETTE.WindowLit,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = floorFolder,
		})
	end
	for i, zBlk in { -1520, -1720, -1920, -2140, -2340, -2540 } do
		makePart({
			Name = "Z2_CrossStreetGlow",
			Size = Vector3.new(1100, 0.6, 3.5),
			CFrame = CFrame.new(0, WORLD_FLOOR_Y + 0.3, zBlk),
			Color = PALETTE.WindowWarm,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = floorFolder,
		})
		for _, side in { -1, 1 } do
			for tier = 1, 2 do
				local bx = side * (165 + tier * 110 + (i % 2) * 28)
				local bh = 28 + ((i * 3 + tier) % 4) * 14
				local bw = 54 + (tier % 2) * 18
				local bCol = if (i + tier) % 3 == 0
					then PALETTE.BldgFacadeA
					elseif (i + tier) % 3 == 1 then PALETTE.BldgFacadeB
					else PALETTE.BldgFacadeC
				makePart({
					Name = "Z2_DowntownBlock",
					Size = Vector3.new(bw, bh, bw + 14),
					CFrame = CFrame.new(bx, WORLD_FLOOR_Y + bh * 0.5 - 2, zBlk + side * 24),
					Color = bCol,
					CanCollide = false,
					CanQuery = false,
					Parent = floorFolder,
				})
				makePart({
					Name = "Z2_DowntownWinBand",
					Size = Vector3.new(bw + 0.8, 3.0, bw + 14.8),
					CFrame = CFrame.new(bx, WORLD_FLOOR_Y + bh - 8, zBlk + side * 24),
					Color = if tier == 1 then PALETTE.WindowLit else PALETTE.WindowWarm,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = floorFolder,
				})
			end
		end
	end

	-- 3. ZONE 3 (Golden Desert Canyon & Pyramids, Z = -2,685..-3,965): Vast Golden Sandy Floor + Rolling Dunes!
	makePart({
		Name = "Z3_DesertSandFloor",
		Size = Vector3.new(WORLD_FLOOR_WIDTH, 4, 1286),
		CFrame = CFrame.new(0, WORLD_FLOOR_Y - 2, -3325),
		Color = PALETTE.DesertSand,
		Material = Enum.Material.Sand,
		CanCollide = false,
		CanQuery = false,
		Parent = floorFolder,
	})
	makePart({
		Name = "Z3_DesertOasisRiver",
		Size = Vector3.new(74, 0.8, 1270),
		CFrame = CFrame.new(54, WORLD_FLOOR_Y + 0.3, -3325),
		Color = PALETTE.OasisWater,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = floorFolder,
	})
	-- Rolling golden sand dunes & sandstone mesas across the desert landscape & beneath pyramids
	for i, zDune in { -2780, -2960, -3140, -3325, -3510, -3690, -3860 } do
		for _, side in { -1, 1 } do
			local dH = 12 + ((i + (if side > 0 then 2 else 0)) % 3) * 7
			local dX = side * (210 + (i % 3) * 85)
			makePart({
				Name = "Z3_SandDune",
				Size = Vector3.new(250, dH, 230),
				CFrame = CFrame.new(dX, WORLD_FLOOR_Y + dH * 0.5 - 2, zDune)
					* CFrame.Angles(0, math.rad(side * 12), 0),
				Color = if i % 2 == 0 then PALETTE.DesertSand else PALETTE.DesertTemple,
				Material = Enum.Material.Sand,
				CanCollide = false,
				CanQuery = false,
				Parent = floorFolder,
			})
			makePart({
				Name = "Z3_CanyonMesa",
				Size = Vector3.new(180, dH + 20, 200),
				CFrame = CFrame.new(side * 520, WORLD_FLOOR_Y + (dH + 20) * 0.5 - 2, zDune),
				Color = PALETTE.DesertCliff,
				Material = Enum.Material.Sandstone,
				CanCollide = false,
				CanQuery = false,
				Parent = floorFolder,
			})
		end
	end
	-- Distant monumental horizon pyramids sitting right on the golden desert sand!
	addDesertPyramid(floorFolder, Vector3.new(-330, WORLD_FLOOR_Y, -3120), 140)
	addDesertPyramid(floorFolder, Vector3.new(340, WORLD_FLOOR_Y, -3540), 148)

	-- 4. ZONE 4 (Volcanic Obsidian Citadel, Z = -3,965..-5,245): Massive Lava Sea + Basalt Caldera Islands
	makePart({
		Name = "Z4_LavaSeaFloor",
		Size = Vector3.new(WORLD_FLOOR_WIDTH, 4, 1286),
		CFrame = CFrame.new(0, WORLD_FLOOR_Y - 2, -4605),
		Color = PALETTE.LavaGlow,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = floorFolder,
	})
	for i, zIsl in { -4090, -4290, -4510, -4720, -4930, -5140 } do
		for _, side in { -1, 1 } do
			local iH = 14 + (i % 3) * 10
			makePart({
				Name = "Z4_BasaltCalderaIsland",
				Size = Vector3.new(210, iH, 210),
				CFrame = CFrame.new(
					side * (240 + (i % 2) * 110),
					WORLD_FLOOR_Y + iH * 0.5 - 2,
					zIsl
				) * CFrame.Angles(0, math.rad(side * 18), 0),
				Color = if i % 2 == 0 then PALETTE.ObsidianRock else PALETTE.BasaltDeck,
				Material = Enum.Material.Slate,
				CanCollide = false,
				CanQuery = false,
				Parent = floorFolder,
			})
		end
	end

	-- 5. ZONE 5 (Cyber Neon Overdrive, Z = -5,245..-6,760): Matte-Obsidian Cyber Grid + Glowing Circuits!
	makePart({
		Name = "Z5_CyberHorizonFloor",
		Size = Vector3.new(WORLD_FLOOR_WIDTH, 4, 1520),
		CFrame = CFrame.new(0, WORLD_FLOOR_Y - 2, -6005),
		Color = PALETTE.CyberTower,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = floorFolder,
	})
	for idx, xLine in { -480, -320, -160, 0, 160, 320, 480 } do
		makePart({
			Name = "Z5_CyberGridLong",
			Size = Vector3.new(3.2, 0.7, 1500),
			CFrame = CFrame.new(xLine, WORLD_FLOOR_Y + 0.35, -6005),
			Color = if idx % 2 == 0 then PALETTE.MythicAccent else PALETTE.CyberCyan,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = floorFolder,
		})
	end
	for i = 0, 9 do
		local zLine = -5320 - i * 150
		makePart({
			Name = "Z5_CyberGridCross",
			Size = Vector3.new(1320, 0.7, 3.2),
			CFrame = CFrame.new(0, WORLD_FLOOR_Y + 0.35, zLine),
			Color = if i % 2 == 0 then PALETTE.CyberCyan else PALETTE.MythicAccent,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = floorFolder,
		})
		if i % 2 == 0 then
			for _, side in { -1, 1 } do
				local tH = 34 + (i % 3) * 16
				makePart({
					Name = "Z5_CyberDataTower",
					Size = Vector3.new(34, tH, 34),
					CFrame = CFrame.new(side * 270, WORLD_FLOOR_Y + tH * 0.5 - 2, zLine),
					Color = PALETTE.CyberMatte,
					CanCollide = false,
					CanQuery = false,
					Parent = floorFolder,
				})
				makePart({
					Name = "Z5_CyberDataStrip",
					Size = Vector3.new(35, 2.2, 35),
					CFrame = CFrame.new(side * 270, WORLD_FLOOR_Y + tH - 6, zLine),
					Color = if side > 0 then PALETTE.MythicAccent else PALETTE.CyberCyan,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = floorFolder,
				})
			end
		end
	end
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

	-- Continuous 5-biome grounded landscape & void floor across the entire 6,400-stud highway!
	buildBiomeWorldFloor(trackFolder)

	local waypointsFolder = Instance.new("Folder")
	waypointsFolder.Name = "TrackWaypoints"
	waypointsFolder.Parent = worldRoot

	local extFolder = Instance.new("Folder")
	extFolder.Name = "ExtractionZone"
	extFolder.Parent = worldRoot

	-- =========================================================================
	-- 0. DROP-IN DRAWBRIDGE & COMPACT CASTLE ENTRY COURTYARD (Z = -125 .. -295)
	-- =========================================================================
	addFlushSegment(
		trackFolder,
		"DropInRamp",
		Vector3.new(0, 95, START_Z),
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN),
		24,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		nil,
		nil,
		nil,
		0
	)
	local dropCf = CFrame.lookAt(
		(Vector3.new(0, 95, START_Z) + Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)) * 0.5,
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)
	)
	local dropBoost = makePart({
		Name = "DropInBoostStrip",
		Size = Vector3.new(10, 0.35, 86),
		CFrame = dropCf * CFrame.new(0, 0.22, 0),
		Color = PALETTE.BoostLime,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = trackFolder,
	})
	CollectionService:AddTag(dropBoost, "BoostRamp")

	buildHubPlaza(
		trackFolder,
		"CastleEntryCourtyard",
		0,
		HIGHWAY_Y,
		-270,
		76,
		50,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleDirt,
		nil
	)
	addCastleWatchtower(trackFolder, Vector3.new(-44, HIGHWAY_Y, -270), 34)
	addCastleWatchtower(trackFolder, Vector3.new(44, HIGHWAY_Y, -270), 34)
	addBoostAtCF(trackFolder, CFrame.new(0, HIGHWAY_Y, -275), 24, 10)

	-- =========================================================================
	-- ZONE 1 (0..1,280m): ROYAL CASTLE & GRASSY MEADOWS (Winding 13-stud Ribbon!)
	--   Z = -295 .. -1,380 -> merges at BRONZE GATE (Z = -1,405)
	-- =========================================================================
	local z1HubX, z1HubY = getSpineXY(-840)
	buildHubPlaza(
		trackFolder,
		"Z1_CastleKeepHub",
		z1HubX,
		z1HubY,
		-840,
		76,
		48,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleDirt,
		nil
	)
	addCastleWatchtower(trackFolder, Vector3.new(z1HubX - 44, z1HubY, -840), 40)
	addCastleWatchtower(trackFolder, Vector3.new(z1HubX + 44, z1HubY, -840), 40)
	addSpeedArchAtCF(
		trackFolder,
		CFrame.new(z1HubX, z1HubY, -840),
		74,
		22,
		PALETTE.CastleStone,
		PALETTE.CastleBrick,
		false
	)
	addBoostAtCF(trackFolder, CFrame.new(z1HubX, z1HubY, -840), 26, 12)

	-- Slim 13-stud Winding Castle Spine with mandatory WallRun chasm gaps cut underneath!
	addCurvedRibbon(
		trackFolder,
		"Z1A_Spine",
		-295,
		-816,
		44,
		13,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.CastleStone,
		Enum.Material.Cobblestone,
		PALETTE.CastleDirt,
		68,
		nil,
		{
			{ -400, -456 },
			{ -492, -548 },
		}
	)
	addCurvedRibbon(
		trackFolder,
		"Z1B_Spine",
		-864,
		-1380,
		44,
		13,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		PALETTE.CastleDirt,
		64,
		nil,
		{
			{ -1025, -1085 },
		}
	)

	-- Mandatory curved WallRuns spanning open chasms + curve-aligned obstacles on Zone 1 Spine
	addCurvedWallRun(trackFolder, -400, -456, 24, -1, 6.5, PALETTE.CastleBrick, nil)
	addCurvedWallRun(trackFolder, -492, -548, 24, 1, 6.5, PALETTE.CastleBrick, nil)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-635), 13, PALETTE.CastleWood)
	addVaultAtCF(trackFolder, getSpineCFrame(-680), 11, PALETTE.CastleWood)
	addBoostAtCF(trackFolder, getSpineCFrame(-755), 24, 9)

	addBoostAtCF(trackFolder, getSpineCFrame(-930), 24, 9)
	addCurvedWallRun(trackFolder, -1025, -1085, 24, 1, 6.5, PALETTE.CastleBrick, nil)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-1185), 13, PALETTE.CastleWood)
	addVaultAtCF(trackFolder, getSpineCFrame(-1230), 11, PALETTE.CastleWood)
	addBoostAtCF(trackFolder, getSpineCFrame(-1310), 26, 9)

	-- Zone 1A West Split: Staggered Stepping-Stone Moat Hops over a blue castle moat!
	local z1AWestOff = makeSplitOffsetFn(-295, -816, -50)
	addSteppingChain(trackFolder, "Z1A_MoatHops", -312, -802, 7, 12, 10.5, function(z, idx)
		local sx = getSpineXY(z)
		local zig = if idx % 2 == 0 then -3.5 else 3.5
		return sx + z1AWestOff(z) + zig
	end, function(z, idx)
		local _, sy = getSpineXY(z)
		return sy + (if idx % 2 == 0 then 3.5 else 0.5)
	end, PALETTE.CastleStone, Enum.Material.Brick, PALETTE.CastleBrick, 56, true, false, nil)
	-- Shimmering blue Castle Moat curving cleanly right underneath the Stepping-Stone hops!
	for i = 0, 7 do
		local zA = -312 - i * (490 / 8)
		local zB = -312 - (i + 1) * (490 / 8)
		local pA = Vector3.new(getSpineXY(zA) + z1AWestOff(zA), HIGHWAY_Y - 14, zA)
		local pB = Vector3.new(getSpineXY(zB) + z1AWestOff(zB), HIGHWAY_Y - 14, zB)
		local mid = (pA + pB) * 0.5
		makePart({
			Name = "Z1A_CastleMoat_" .. tostring(i + 1),
			Size = Vector3.new(26, 1.5, (pB - pA).Magnitude + 3.0),
			CFrame = CFrame.lookAt(mid, pB),
			Color = PALETTE.MoatBlue,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = trackFolder,
		})
	end

	-- Zone 1A East Split: Slim Winding Grassy Slalom Meadow with Trees & Hurdles!
	local z1AEastOff = makeSplitOffsetFn(-295, -816, 50)
	addCurvedRibbon(trackFolder, "Z1A_EastMeadow", -295, -816, 44, 11, function(z)
		local sx = getSpineXY(z)
		return sx + z1AEastOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy
	end, PALETTE.CastleGrass, Enum.Material.Grass, PALETTE.CastleDirt, 68, nil)
	for _, zTree in { -405, -545, -695 } do
		local tx, ty = getSpineXY(zTree)
		addMeadowTree(trackFolder, Vector3.new(tx + z1AEastOff(zTree) + 4.2, ty, zTree))
	end
	local z1CrossX, z1CrossY = getSpineXY(-560)
	local z1CrossEndX, z1CrossEndY = getSpineXY(-595)
	addFlushSegment(
		trackFolder,
		"Z1A_WoodCross",
		Vector3.new(z1CrossX + 6, z1CrossY, -560),
		Vector3.new(z1CrossEndX + z1AEastOff(-595) - 4, z1CrossEndY, -595),
		10,
		PALETTE.CastleWood,
		Enum.Material.WoodPlanks,
		nil,
		nil,
		nil,
		0
	)

	-- Zone 1B Splits: West Elevated Grassy Ridge (+9 studs) & East Slim Stone Aqueduct (9.5 studs)
	local z1BWestOff = makeSplitOffsetFn(-864, -1380, -50)
	local z1BEastOff = makeSplitOffsetFn(-864, -1380, 48)
	addCurvedRibbon(trackFolder, "Z1B_GrassRidge", -864, -1380, 44, 11, function(z)
		local sx = getSpineXY(z)
		return sx + z1BWestOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		local u = math.clamp((-864 - z) / 516, 0, 1)
		return sy + 9.5 * math.sin(u * math.pi)
	end, PALETTE.CastleGrass, Enum.Material.Grass, PALETTE.CastleDirt, 76, nil)
	addCurvedRibbon(trackFolder, "Z1B_Aqueduct", -864, -1380, 44, 9.5, function(z)
		local sx = getSpineXY(z)
		return sx + z1BEastOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy
	end, PALETTE.CastleStone, Enum.Material.Cobblestone, PALETTE.CastleBrick, 72, nil)
	for _, zTree in { -990, -1135, -1260 } do
		local tx, ty = getSpineXY(zTree)
		local uTree = math.clamp((-864 - zTree) / 516, 0, 1)
		local ridgeY = ty + 9.5 * math.sin(uTree * math.pi)
		addMeadowTree(trackFolder, Vector3.new(tx + z1BWestOff(zTree) - 4.2, ridgeY, zTree))
	end

	-- =========================================================================
	-- ZONE 2 (1,280..2,560m): METRO SKYLINE ROOFTOPS — SNAKING CITY PARKOUR!
	--   Z = -1,433 .. -2,657 -> merges at SILVER GATE (Z = -2,685)
	-- =========================================================================
	local z2HubX, z2HubY = getSpineXY(-2045)
	buildHubPlaza(
		trackFolder,
		"Z2_HelipadHub",
		z2HubX,
		z2HubY,
		-2045,
		78,
		52,
		PALETTE.RoofTar,
		Enum.Material.Concrete,
		PALETTE.BldgFacadeA,
		nil
	)
	makePart({
		Name = "HelipadRing",
		Size = Vector3.new(28, 0.2, 28),
		CFrame = CFrame.new(z2HubX, z2HubY + 0.12, -2045),
		Color = PALETTE.RoofConcrete,
		CanCollide = false,
		CanQuery = false,
		Parent = trackFolder,
	})
	makePart({
		Name = "HelipadCenter",
		Size = Vector3.new(22, 0.24, 22),
		CFrame = CFrame.new(z2HubX, z2HubY + 0.14, -2045),
		Color = PALETTE.RoofTar,
		CanCollide = false,
		CanQuery = false,
		Parent = trackFolder,
	})
	addBoostAtCF(trackFolder, CFrame.new(z2HubX, z2HubY + 0.16, -2045), 22, 12)

	-- Flanking Skyline Skyscrapers curving cleanly outside the wide +-52 corridor!
	for idx, zSky in { -1590, -1780, -2010, -2210, -2430, -2560 } do
		local sx = getSpineXY(zSky)
		local side = if idx % 2 == 0 then 1 else -1
		local col = if idx % 3 == 0
			then PALETTE.BldgFacadeA
			elseif idx % 3 == 1 then PALETTE.BldgFacadeB
			else PALETTE.BldgFacadeC
		addBackgroundSkyscraper(trackFolder, sx + side * 102, zSky, 30, 58 + (idx % 3) * 14, col)
	end

	-- Slim 13-stud Winding Rooftop Spine!
	addCurvedRibbon(trackFolder, "Z2A_RoofSpine", -1433, -2019, 46, 13, function(z)
		local x = getSpineXY(z)
		return x
	end, function(z)
		local _, y = getSpineXY(z)
		return y
	end, PALETTE.RoofTar, Enum.Material.Concrete, PALETTE.BldgFacadeB, 105, nil)
	addCurvedRibbon(
		trackFolder,
		"Z2B_RoofSpine",
		-2071,
		-2657,
		46,
		13,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.RoofTar,
		Enum.Material.Concrete,
		PALETTE.BldgFacadeC,
		105,
		nil,
		{
			{ -2180, -2242 },
			{ -2278, -2340 },
		}
	)

	-- Curved Glass Skywalk (9 studs slim!) soaring high (+18 studs) above Z2A Rooftop Spine!
	addCurvedRibbon(trackFolder, "Z2A_GlassSkywalk", -1485, -1965, 48, 9, function(z)
		local x = getSpineXY(z)
		return x
	end, function(z)
		local _, y = getSpineXY(z)
		local u = math.clamp((-1485 - z) / 480, 0, 1)
		return y + 18 * math.sin(u * math.pi)
	end, PALETTE.SkywalkGlass, Enum.Material.Glass, nil, nil, PALETTE.SilverAccent)

	-- Curve-aligned rooftop obstacles (AC units, billboard WallRuns, SlideGates)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-1585), 13, PALETTE.SteelBeam)
	addVaultAtCF(trackFolder, getSpineCFrame(-1635), 11, PALETTE.RoofConcrete)
	addBoostAtCF(trackFolder, getSpineCFrame(-1730), 26, 9)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-1860), 13, PALETTE.SteelBeam)
	addVaultAtCF(trackFolder, getSpineCFrame(-1905), 11, PALETTE.RoofConcrete)

	addCurvedWallRun(trackFolder, -2180, -2242, 26, -1, 6.5, PALETTE.WallRunBack, nil)
	addCurvedWallRun(trackFolder, -2278, -2340, 26, 1, 6.5, PALETTE.WallRunBack, nil)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-2450), 13, PALETTE.SteelBeam)
	addVaultAtCF(trackFolder, getSpineCFrame(-2495), 11, PALETTE.RoofConcrete)
	addBoostAtCF(trackFolder, getSpineCFrame(-2575), 26, 9)

	-- Zone 2A West Split: Stepped Skyscraper Rooftop Jumps (6 distinct buildings with lit windows & wide separation!)
	local z2AWestOff = makeSplitOffsetFn(-1433, -2019, -52)
	addSteppingChain(trackFolder, "Z2A_SkyscraperHops", -1448, -2004, 6, 13, 11.5, function(z, idx)
		local sx = getSpineXY(z)
		return sx + z2AWestOff(z) + (if idx % 2 == 0 then -2.5 else 2.5)
	end, function(z, idx)
		local _, sy = getSpineXY(z)
		local stepH = { 4, 9, 13, 8, 12, 5 }
		return sy + (stepH[idx] or 6)
	end, PALETTE.RoofTar, Enum.Material.Concrete, PALETTE.BldgFacadeA, 110, true, true, nil)

	-- Zone 2A East & Zone 2B Splits: Slim Steel Crane Catwalks (9.5 studs!) & Wide Separated Rooftop Lanes
	local z2AEastOff = makeSplitOffsetFn(-1433, -2019, 52)
	addCurvedRibbon(trackFolder, "Z2A_EastCatwalk", -1433, -2019, 48, 9.5, function(z)
		local sx = getSpineXY(z)
		return sx + z2AEastOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy
	end, PALETTE.SteelBeam, Enum.Material.Metal, PALETTE.BldgFacadeC, 100, nil)
	local z2BWestOff = makeSplitOffsetFn(-2071, -2657, -50)
	local z2BEastOff = makeSplitOffsetFn(-2071, -2657, 50)
	addSteppingChain(trackFolder, "Z2B_EastRoofHops", -2086, -2642, 6, 13, 11, function(z)
		local sx = getSpineXY(z)
		return sx + z2BEastOff(z)
	end, function(z, idx)
		local _, sy = getSpineXY(z)
		return sy + (if idx % 2 == 0 then 7 else 2)
	end, PALETTE.RoofTar, Enum.Material.Concrete, PALETTE.BldgFacadeA, 110, true, true, nil)
	addCurvedRibbon(trackFolder, "Z2B_WestRoofLane", -2071, -2657, 48, 10, function(z)
		local sx = getSpineXY(z)
		return sx + z2BWestOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy
	end, PALETTE.RoofConcrete, Enum.Material.Concrete, PALETTE.BldgFacadeB, 105, nil)
	local c2X, c2Y = getSpineXY(-2355)
	local c2EndX, c2EndY = getSpineXY(-2405)
	addFlushSegment(
		trackFolder,
		"Z2B_CraneCrossWC",
		Vector3.new(c2X + z2BWestOff(-2355) + 4, c2Y, -2355),
		Vector3.new(c2EndX - 6, c2EndY, -2405),
		9.5,
		PALETTE.SteelBeam,
		Enum.Material.Metal,
		nil,
		nil,
		nil,
		0
	)

	-- =========================================================================
	-- ZONE 3 (2,560..3,840m): GOLDEN DESERT CANYON & PYRAMIDS (Snaking Slot Canyon!)
	--   Z = -2,713 .. -3,937 -> merges at GOLD GATE (Z = -3,965)
	-- =========================================================================
	local z3HubX, z3HubY = getSpineXY(-3325)
	buildHubPlaza(
		trackFolder,
		"Z3_PharaohOasisHub",
		z3HubX,
		z3HubY,
		-3325,
		78,
		50,
		PALETTE.DesertTemple,
		Enum.Material.Sandstone,
		PALETTE.DesertCliff,
		nil
	)
	addSpeedArchAtCF(
		trackFolder,
		CFrame.new(z3HubX, z3HubY, -3325),
		76,
		24,
		PALETTE.DesertStone,
		PALETTE.DesertSand,
		false
	)
	addBoostAtCF(trackFolder, CFrame.new(z3HubX, z3HubY, -3325), 28, 12)

	-- Flanking Monumental Stepped Pyramids anchored solidly on the golden sandy desert floor!
	for idx, zPyr in { -2960, -3325, -3690 } do
		local px = getSpineXY(zPyr)
		local side = if idx % 2 == 1 then -1 else 1
		addDesertPyramid(trackFolder, Vector3.new(px + side * 138, WORLD_FLOOR_Y, zPyr), 112)
	end

	-- Slim 13-stud Winding Sandstone Slot-Canyon Spine with mandatory WallRun chasm gaps!
	addCurvedRibbon(
		trackFolder,
		"Z3A_SandSpine",
		-2713,
		-3300,
		46,
		13,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.DesertSand,
		Enum.Material.Sand,
		PALETTE.DesertCliff,
		72,
		nil,
		{
			{ -3048, -3112 },
		}
	)
	addCurvedRibbon(
		trackFolder,
		"Z3B_SandSpine",
		-3350,
		-3937,
		46,
		13,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.DesertTemple,
		Enum.Material.Sandstone,
		PALETTE.DesertCliff,
		72,
		nil,
		{
			{ -3478, -3542 },
		}
	)

	addSlideGateAtCF(trackFolder, getSpineCFrame(-2885), 13, PALETTE.DesertStone)
	addVaultAtCF(trackFolder, getSpineCFrame(-2935), 11, PALETTE.DesertStone)
	addCurvedWallRun(trackFolder, -3048, -3112, 26, -1, 6.5, PALETTE.DesertStone, nil)
	addBoostAtCF(trackFolder, getSpineCFrame(-3210), 26, 9)

	addCurvedWallRun(trackFolder, -3478, -3542, 26, 1, 6.5, PALETTE.DesertStone, nil)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-3675), 13, PALETTE.DesertStone)
	addVaultAtCF(trackFolder, getSpineCFrame(-3725), 11, PALETTE.DesertStone)
	addBoostAtCF(trackFolder, getSpineCFrame(-3845), 26, 9)

	-- Zone 3A West: Rolling Double-Wave Sand Dune Coaster (10 studs wide!)
	local z3AWestOff = makeSplitOffsetFn(-2713, -3300, -52)
	addCurvedRibbon(trackFolder, "Z3A_DuneCoaster", -2713, -3300, 42, 10, function(z)
		local sx = getSpineXY(z)
		return sx + z3AWestOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		local u = math.clamp((-2713 - z) / 587, 0, 1)
		return sy + 12 * math.abs(math.sin(u * math.pi * 2)) * math.sin(u * math.pi)
	end, PALETTE.DesertSand, Enum.Material.Sand, PALETTE.DesertCliff, 82, nil)

	-- Zone 3A East: Zig-Zag Stepping Mesas across a Turquoise Oasis Canal!
	local z3AEastOff = makeSplitOffsetFn(-2713, -3300, 52)
	addSteppingChain(trackFolder, "Z3A_OasisMesas", -2728, -3285, 7, 13, 10, function(z, idx)
		local sx = getSpineXY(z)
		return sx + z3AEastOff(z) + (if idx % 2 == 0 then 4.0 else -4.0)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy + 2
	end, PALETTE.DesertStone, Enum.Material.Sandstone, PALETTE.DesertCliff, 60, true, false, nil)
	for i = 0, 7 do
		local zA = -2728 - i * (557 / 8)
		local zB = -2728 - (i + 1) * (557 / 8)
		local pA = Vector3.new(getSpineXY(zA) + z3AEastOff(zA), HIGHWAY_Y - 14, zA)
		local pB = Vector3.new(getSpineXY(zB) + z3AEastOff(zB), HIGHWAY_Y - 14, zB)
		local mid = (pA + pB) * 0.5
		makePart({
			Name = "Z3A_OasisCanal_" .. tostring(i + 1),
			Size = Vector3.new(28, 1.5, (pB - pA).Magnitude + 3.0),
			CFrame = CFrame.lookAt(mid, pB),
			Color = PALETTE.OasisWater,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = trackFolder,
		})
	end

	-- Zone 3B Outer Twin Winding Canyon Rim Mesas (9.5 studs wide, elevated +10 studs!)
	local z3BWestOff = makeSplitOffsetFn(-3350, -3937, -52)
	local z3BEastOff = makeSplitOffsetFn(-3350, -3937, 52)
	for _, spec in
		{ { Name = "Z3B_WestRim", Off = z3BWestOff }, { Name = "Z3B_EastRim", Off = z3BEastOff } }
	do
		addCurvedRibbon(trackFolder, spec.Name, -3350, -3937, 46, 9.5, function(z)
			local sx = getSpineXY(z)
			return sx + spec.Off(z)
		end, function(z)
			local _, sy = getSpineXY(z)
			local u = math.clamp((-3350 - z) / 587, 0, 1)
			return sy + 10.5 * math.sin(u * math.pi)
		end, PALETTE.DesertSand, Enum.Material.Sand, PALETTE.DesertCliff, 84, nil)
	end
	for _, zCac in { -2860, -3150, -3520, -3790 } do
		local cx, cy = getSpineXY(zCac)
		addCactus(trackFolder, Vector3.new(cx + 8, cy, zCac))
	end

	-- =========================================================================
	-- ZONE 4 (3,840..5,120m): VOLCANIC OBSIDIAN CITADEL (Winding Lava Switchbacks!)
	--   Z = -3,993 .. -5,217 -> merges at DIAMOND GATE (Z = -5,245)
	-- =========================================================================
	local z4HubX, z4HubY = getSpineXY(-4605)
	buildHubPlaza(
		trackFolder,
		"Z4_CalderaHub",
		z4HubX,
		z4HubY,
		-4605,
		78,
		50,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		PALETTE.LavaGlow
	)
	addBoostAtCF(trackFolder, CFrame.new(z4HubX, z4HubY, -4605), 28, 12)

	for idx, zSpire in { -4180, -4450, -4605, -4840, -5090 } do
		local sx = getSpineXY(zSpire)
		local side = if idx % 2 == 0 then 1 else -1
		addObsidianSpire(trackFolder, Vector3.new(sx + side * 94, HIGHWAY_Y, zSpire), 46)
	end

	-- Slim 12-stud Winding Volcanic Basalt Spine with mandatory WallRun chasm gaps over the Lava Sea!
	addCurvedRibbon(
		trackFolder,
		"Z4A_BasaltSpine",
		-3993,
		-4580,
		46,
		12,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		64,
		PALETTE.EmberOrange,
		{ { -4376, -4444 } }
	)
	addCurvedRibbon(
		trackFolder,
		"Z4B_BasaltSpine",
		-4630,
		-5217,
		46,
		12,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		64,
		PALETTE.DiamondAccent,
		{ { -4756, -4824 } }
	)

	addSlideGateAtCF(trackFolder, getSpineCFrame(-4155), 12, PALETTE.ObsidianRock)
	addVaultAtCF(trackFolder, getSpineCFrame(-4200), 10, PALETTE.ForgeIron)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-4255), 12, PALETTE.ObsidianRock)
	addCurvedWallRun(
		trackFolder,
		-4376,
		-4444,
		28,
		-1,
		6,
		PALETTE.ObsidianRock,
		PALETTE.EmberOrange
	)

	addCurvedWallRun(
		trackFolder,
		-4756,
		-4824,
		28,
		1,
		6,
		PALETTE.ObsidianRock,
		PALETTE.DiamondAccent
	)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-4955), 12, PALETTE.ObsidianRock)
	addVaultAtCF(trackFolder, getSpineCFrame(-5000), 10, PALETTE.ForgeIron)
	addBoostAtCF(trackFolder, getSpineCFrame(-5125), 28, 9)

	-- Zone 4A West: Stepped Magma Pillar Leaps!
	local z4AWestOff = makeSplitOffsetFn(-3993, -4580, -52)
	addSteppingChain(
		trackFolder,
		"Z4A_MagmaPillars",
		-4008,
		-4565,
		7,
		13,
		10,
		function(z, idx)
			local sx = getSpineXY(z)
			return sx + z4AWestOff(z) + (if idx % 2 == 0 then -3 else 3)
		end,
		function(z, idx)
			local _, sy = getSpineXY(z)
			local h = { 3, 8, 12, 7, 13, 8, 3 }
			return sy + (h[idx] or 5)
		end,
		PALETTE.BasaltDeck,
		Enum.Material.Slate,
		PALETTE.ObsidianRock,
		74,
		true,
		false,
		PALETTE.EmberOrange
	)

	-- Zone 4A East: Curving Twin Narrow Forged-Iron Lava Beams (6.5 studs, cleanly spaced!) + Safe Rock Fallback!
	local z4AEastOff = makeSplitOffsetFn(-3993, -4580, 54)
	for _, bOff in { -7.0, 7.0 } do
		addCurvedRibbon(
			trackFolder,
			if bOff < 0 then "Z4A_IronBeamL" else "Z4A_IronBeamR",
			-3993,
			-4580,
			48,
			6.5,
			function(z)
				local sx = getSpineXY(z)
				return sx + z4AEastOff(z) + bOff
			end,
			function(z)
				local _, sy = getSpineXY(z)
				return sy + 1.5
			end,
			PALETTE.ForgeIron,
			Enum.Material.Metal,
			nil,
			nil,
			PALETTE.LavaGlow
		)
	end
	addCurvedRibbon(trackFolder, "Z4A_SafeFallback", -4020, -4555, 54, 24, function(z)
		local sx = getSpineXY(z)
		return sx + z4AEastOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy - 6.5
	end, PALETTE.ObsidianRock, Enum.Material.Slate, nil, nil, nil)

	-- Zone 4B Splits: Curving Forged-Iron Express Lanes + Diagonal X-Crossover!
	local z4BWestOff = makeSplitOffsetFn(-4630, -5217, -50)
	local z4BEastOff = makeSplitOffsetFn(-4630, -5217, 50)
	addCurvedRibbon(trackFolder, "Z4B_WestForge", -4630, -5217, 46, 9.5, function(z)
		local sx = getSpineXY(z)
		return sx + z4BWestOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy
	end, PALETTE.BasaltDeck, Enum.Material.Slate, PALETTE.ObsidianRock, 60, PALETTE.EmberOrange)
	addCurvedRibbon(trackFolder, "Z4B_EastForge", -4630, -5217, 46, 9.5, function(z)
		local sx = getSpineXY(z)
		return sx + z4BEastOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy
	end, PALETTE.BasaltDeck, Enum.Material.Slate, PALETTE.ObsidianRock, 60, PALETTE.EmberOrange)
	local c4X, c4Y = getSpineXY(-4915)
	local c4WEndX, c4WEndY = getSpineXY(-4965)
	addFlushSegment(
		trackFolder,
		"Z4B_SteelCrossWC",
		Vector3.new(c4X + z4BWestOff(-4915) + 4, c4Y, -4915),
		Vector3.new(c4WEndX - 6, c4WEndY, -4965),
		9.5,
		PALETTE.ForgeIron,
		Enum.Material.Metal,
		nil,
		nil,
		PALETTE.LavaGlow,
		0
	)
	local c4EX, c4EY = getSpineXY(-4885)
	local c4EEndX, c4EEndY = getSpineXY(-4935)
	addFlushSegment(
		trackFolder,
		"Z4B_SteelCrossCE",
		Vector3.new(c4EX + 6, c4EY, -4885),
		Vector3.new(c4EEndX + z4BEastOff(-4935) - 4, c4EEndY, -4935),
		9.5,
		PALETTE.ForgeIron,
		Enum.Material.Metal,
		nil,
		nil,
		PALETTE.LavaGlow,
		0
	)

	-- =========================================================================
	-- ZONE 5 (5,120..6,400m): CYBER NEON OVERDRIVE — WINDING HYPER-RIBBON!
	--   Z = -5,273 .. -6,495 -> Grand Finale MYTHIC END GATE (Z = -6,525)
	-- =========================================================================
	local z5HubX, z5HubY = getSpineXY(-5885)
	buildHubPlaza(
		trackFolder,
		"Z5_PrismaticHyperHub",
		z5HubX,
		z5HubY,
		-5885,
		80,
		56,
		PALETTE.CyberDeck,
		Enum.Material.SmoothPlastic,
		PALETTE.CyberTower,
		PALETTE.MythicAccent
	)
	for _, zOff in { 18, 0, -18 } do
		addSpeedArchAtCF(
			trackFolder,
			CFrame.new(z5HubX, z5HubY, -5885 + zOff),
			78,
			26,
			PALETTE.CyberMatte,
			if zOff == 0 then PALETTE.MythicAccent else PALETTE.CyberCyan,
			true
		)
	end
	addBoostAtCF(trackFolder, CFrame.new(z5HubX, z5HubY, -5885), 34, 16)

	for idx, zMon in { -5460, -5710, -6070, -6330 } do
		local mx = getSpineXY(zMon)
		local side = if idx % 2 == 1 then -1 else 1
		addCyberMonolith(
			trackFolder,
			Vector3.new(mx + side * 96, HIGHWAY_Y, zMon),
			56 + (idx % 2) * 12,
			if idx % 2 == 1 then PALETTE.CyberCyan else PALETTE.MythicAccent
		)
	end

	-- Slim 12-stud Winding Matte-Obsidian Cyber Hyper-Ribbon with mandatory WallRun chasm gaps!
	addCurvedRibbon(
		trackFolder,
		"Z5A_CyberSpine",
		-5273,
		-5857,
		46,
		12,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.CyberMatte,
		Enum.Material.SmoothPlastic,
		PALETTE.CyberTower,
		68,
		PALETTE.MythicAccent,
		{ { -5664, -5736 } }
	)
	addCurvedRibbon(
		trackFolder,
		"Z5B_CyberSpine",
		-5913,
		-6495,
		46,
		12,
		function(z)
			local x = getSpineXY(z)
			return x
		end,
		function(z)
			local _, y = getSpineXY(z)
			return y
		end,
		PALETTE.CyberMatte,
		Enum.Material.SmoothPlastic,
		PALETTE.CyberTower,
		68,
		PALETTE.CyberCyan,
		{ { -6024, -6096 } }
	)

	addBoostAtCF(trackFolder, getSpineCFrame(-5365), 28, 9)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-5515), 12, PALETTE.CyberTower)
	addVaultAtCF(trackFolder, getSpineCFrame(-5560), 10, PALETTE.CyberDeck)
	addCurvedWallRun(trackFolder, -5664, -5736, 30, -1, 6, PALETTE.CyberTower, PALETTE.CyberCyan)

	addCurvedWallRun(trackFolder, -6024, -6096, 30, 1, 6, PALETTE.CyberTower, PALETTE.MythicAccent)
	addSlideGateAtCF(trackFolder, getSpineCFrame(-6215), 12, PALETTE.CyberTower)
	addVaultAtCF(trackFolder, getSpineCFrame(-6260), 10, PALETTE.CyberDeck)
	addBoostAtCF(trackFolder, getSpineCFrame(-6395), 48, 10)

	-- Corkscrew Alternating High/Low Cyber Side Ribbons (9.5 studs wide!)
	-- Half A: West soars +15 studs while East hugs low; Half B: East soars +15 studs while West runs slim skill beams!
	local z5AWestOff = makeSplitOffsetFn(-5273, -5857, -52)
	local z5AEastOff = makeSplitOffsetFn(-5273, -5857, 52)
	addCurvedRibbon(trackFolder, "Z5A_CyberHighWest", -5273, -5857, 46, 9.5, function(z)
		local sx = getSpineXY(z)
		return sx + z5AWestOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		local u = math.clamp((-5273 - z) / 584, 0, 1)
		return sy + 15 * math.sin(u * math.pi)
	end, PALETTE.CyberDeck, Enum.Material.SmoothPlastic, PALETTE.CyberTower, 80, PALETTE.CyberCyan)
	addCurvedRibbon(
		trackFolder,
		"Z5A_CyberLowEast",
		-5273,
		-5857,
		46,
		9.5,
		function(z)
			local sx = getSpineXY(z)
			return sx + z5AEastOff(z)
		end,
		function(z)
			local _, sy = getSpineXY(z)
			return sy
		end,
		PALETTE.CyberMatte,
		Enum.Material.SmoothPlastic,
		PALETTE.CyberTower,
		66,
		PALETTE.MythicAccent
	)

	local z5BWestOff = makeSplitOffsetFn(-5913, -6495, -50)
	local z5BEastOff = makeSplitOffsetFn(-5913, -6495, 52)
	addCurvedRibbon(
		trackFolder,
		"Z5B_CyberHighEast",
		-5913,
		-6495,
		46,
		9.5,
		function(z)
			local sx = getSpineXY(z)
			return sx + z5BEastOff(z)
		end,
		function(z)
			local _, sy = getSpineXY(z)
			local u = math.clamp((-5913 - z) / 582, 0, 1)
			return sy + 15 * math.sin(u * math.pi)
		end,
		PALETTE.CyberDeck,
		Enum.Material.SmoothPlastic,
		PALETTE.CyberTower,
		80,
		PALETTE.MythicAccent
	)
	-- Final high-thrill slim 7.5-stud Cyber Beam on West!
	addCurvedRibbon(trackFolder, "Z5B_CyberBeamWest", -5913, -6495, 46, 7.5, function(z)
		local sx = getSpineXY(z)
		return sx + z5BWestOff(z)
	end, function(z)
		local _, sy = getSpineXY(z)
		return sy + 3
	end, PALETTE.CyberMatte, Enum.Material.SmoothPlastic, nil, nil, PALETTE.CyberCyan)

	-- =========================================================================
	-- 6. ALL 5 TIERED EXTRACTION PORTALS (SPACED 1,280m APART ALONG CURVED SPINE!)
	-- =========================================================================
	for _, spec in PORTAL_TIERS do
		buildTieredExtractionPortal(extFolder, trackFolder, spec)
	end

	-- =========================================================================
	-- 7. 256 TANGENT-ALIGNED CURVED TRACKWAYPOINTS (AI GUARDS + 64 RUN LETTUCES!)
	-- =========================================================================
	local stepDist = TOTAL_LENGTH / WAYPOINT_COUNT
	for i = 1, WAYPOINT_COUNT do
		local dist = (i - 0.5) * stepDist
		local z = START_Z - dist
		local sx, sy = getSpineXY(z)
		local pNow = Vector3.new(sx, sy + 3.0, z)
		local nx, ny = getSpineXY(z - 12)
		local pNext = Vector3.new(nx, ny + 3.0, z - 12)

		local action = "Run"
		local speedMult = 1.08
		if dist <= DROPIN_LEN then
			speedMult = 1.24
		elseif
			(z <= -620 and z >= -650)
			or (z <= -1170 and z >= -1200)
			or (z <= -1570 and z >= -1600)
			or (z <= -1845 and z >= -1875)
			or (z <= -2435 and z >= -2465)
			or (z <= -2870 and z >= -2900)
			or (z <= -3660 and z >= -3690)
			or (z <= -4140 and z >= -4170)
			or (z <= -4240 and z >= -4270)
			or (z <= -4940 and z >= -4970)
			or (z <= -5500 and z >= -5530)
			or (z <= -6200 and z >= -6230)
		then
			action = "Slide"
			speedMult = 1.15
		elseif
			(z <= -665 and z >= -695)
			or (z <= -1215 and z >= -1245)
			or (z <= -1620 and z >= -1650)
			or (z <= -1890 and z >= -1920)
			or (z <= -2480 and z >= -2510)
			or (z <= -2920 and z >= -2950)
			or (z <= -3710 and z >= -3740)
			or (z <= -4185 and z >= -4215)
			or (z <= -4985 and z >= -5015)
			or (z <= -5545 and z >= -5575)
			or (z <= -6245 and z >= -6275)
		then
			action = "Jump"
			speedMult = 1.12
		elseif
			(z <= -385 and z >= -475)
			or (z <= -2155 and z >= -2265)
			or (z <= -3025 and z >= -3135)
			or (z <= -4355 and z >= -4465)
			or (z <= -5640 and z >= -5760)
		then
			action = "WallRunLeft"
			speedMult = 1.18
		elseif
			(z <= -475 and z >= -565)
			or (z <= -1005 and z >= -1105)
			or (z <= -2265 and z >= -2365)
			or (z <= -3455 and z >= -3565)
			or (z <= -4735 and z >= -4845)
			or (z <= -6000 and z >= -6120)
		then
			action = "WallRunRight"
			speedMult = 1.18
		end

		local wp = makePart({
			Name = "Node_" .. tostring(i),
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.lookAt(pNow, pNext),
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
		wp:SetAttribute("FloorY", sy)
	end
end

return table.freeze(EscapeTrackWorldBuilder)
