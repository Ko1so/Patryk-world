--!strict
-- [DEV 1] 10-Biome Randomized Detailed 3,000-Stud Hyper-Gauntlet Multi-Lane Escape Highway
--   - Preserves ALL 10 bespoke M11-09 Theme Biome layouts & environmental framing in SHUFFLED RANDOM
--     ORDER across 10 x 300-stud stretches (40-45s adrenaline run, biome shifts every 4-5 seconds!):
--       1. Winter              6. Mythical Paradise (Ornate Gold/Blue Palace + Sakura Trees!)
--       2. Prehistoric Forest  7. Shadow Realm
--       3. Deep Waters         8. Harvest Fields
--       4. Hell                9. Phantom Harbor
--       5. Ancient Ruins      10. Nuclear Wasteland (Ruined Toxic-Green City Corridor!)
--   - High-Skill Mandatory WallRun Chasms + Side/Upper Shortcuts (M12-04):
--       * Wide 15.5-16.5 stud Main Lane with clean chasm cutouts directly beneath EVERY WallRun wall
--         so players MUST chain WallRuns across the void, plus high-speed Boost strips & skill rails!
--   - 5 Tiered Extraction Portals every 600m (600m / 1,200m / 1,800m / 2,400m / 3,000m) +
--     136 tangent-aligned TrackWaypoints (~22 studs apart) following each biome's exact X/Y profile!

local CollectionService = game:GetService("CollectionService")

local START_Z = -125
local DROPIN_LEN = 88 -- Z = -125 .. -213 (Y = 95 -> 22)
local HIGHWAY_Y = 22
local WORLD_FLOOR_Y = -36
local ZONE_LEN = 600 -- Distance between Extraction Portals (5 gates = 3,000m Hyper-Gauntlet!)
local BIOME_LEN = 300 -- 10 distinct randomized bespoke biomes (2 per Portal Tier!)
local TOTAL_LENGTH = ZONE_LEN * 5 -- 3,000 studs
local DECK_THICKNESS = 2.6
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local WAYPOINT_COUNT = 136 -- ~22 studs per waypoint across 3,000m

local SHARED_COLORS = {
	WallRunCyan = Color3.fromRGB(0, 225, 255),
	WallRunBack = Color3.fromRGB(34, 46, 62),
	SlideYellow = Color3.fromRGB(255, 210, 0),
	SlideBlack = Color3.fromRGB(28, 30, 36),
	VaultAccent = Color3.fromRGB(255, 165, 55),
	BoostLime = Color3.fromRGB(80, 255, 90),
	NoCampTint = Color3.fromRGB(255, 145, 70),
	CloudStone = Color3.fromRGB(246, 248, 252),
}

type BiomeStyle =
	"TerracedCanyon"
	| "PalaceCorridor"
	| "NuclearCity"
	| "UnderwaterTrench"
	| "RuinsColumns"
	| "HarborDocks"

type BiomeTheme = {
	Id: string,
	Name: string,
	Style: BiomeStyle,
	AccentColor: Color3,
	DeckColor: Color3,
	DeckMaterial: Enum.Material,
	AltDeckColor: Color3,
	AltDeckMaterial: Enum.Material,
	BaseColor: Color3,
	WallMainColor: Color3,
	WallUpperColor: Color3,
	OverhangColor: Color3,
	OverhangNeon: boolean,
	FloorColor: Color3,
	FloorMaterial: Enum.Material,
	RiverColor: Color3,
	RiverNeon: boolean,
	WallRunBody: Color3,
	WallRunStripe: Color3,
	SlideBarColor: Color3,
	VaultColor: Color3,
	TreeTrunkColor: Color3,
	TreeLeafColor: Color3,
	NeonRailColor: Color3?,
}

-- ALL 10 User-List Theme Biomes (shuffled into random order each build!)
local BIOME_THEMES: { BiomeTheme } = {
	{
		Id = "Winter",
		Name = "Winter",
		Style = "TerracedCanyon",
		AccentColor = Color3.fromRGB(130, 226, 255),
		DeckColor = Color3.fromRGB(224, 244, 255),
		DeckMaterial = Enum.Material.Ice,
		AltDeckColor = Color3.fromRGB(244, 250, 255),
		AltDeckMaterial = Enum.Material.Snow,
		BaseColor = Color3.fromRGB(132, 166, 198),
		WallMainColor = Color3.fromRGB(142, 174, 206),
		WallUpperColor = Color3.fromRGB(116, 152, 188),
		OverhangColor = Color3.fromRGB(242, 250, 255),
		OverhangNeon = false,
		FloorColor = Color3.fromRGB(226, 242, 252),
		FloorMaterial = Enum.Material.Snow,
		RiverColor = Color3.fromRGB(92, 198, 248),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(82, 134, 176),
		WallRunStripe = Color3.fromRGB(140, 242, 255),
		SlideBarColor = Color3.fromRGB(64, 96, 128),
		VaultColor = Color3.fromRGB(196, 232, 252),
		TreeTrunkColor = Color3.fromRGB(98, 72, 54),
		TreeLeafColor = Color3.fromRGB(218, 244, 255),
		NeonRailColor = nil,
	},
	{
		Id = "PrehistoricForest",
		Name = "Prehistoric Forest",
		Style = "TerracedCanyon",
		AccentColor = Color3.fromRGB(96, 232, 72),
		DeckColor = Color3.fromRGB(102, 204, 68),
		DeckMaterial = Enum.Material.Grass,
		AltDeckColor = Color3.fromRGB(154, 136, 108),
		AltDeckMaterial = Enum.Material.Cobblestone,
		BaseColor = Color3.fromRGB(122, 82, 50),
		WallMainColor = Color3.fromRGB(130, 86, 52),
		WallUpperColor = Color3.fromRGB(104, 68, 42),
		OverhangColor = Color3.fromRGB(78, 224, 52),
		OverhangNeon = false,
		FloorColor = Color3.fromRGB(88, 192, 62),
		FloorMaterial = Enum.Material.Grass,
		RiverColor = Color3.fromRGB(48, 172, 232),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(108, 92, 72),
		WallRunStripe = Color3.fromRGB(115, 255, 92),
		SlideBarColor = Color3.fromRGB(116, 74, 42),
		VaultColor = Color3.fromRGB(228, 220, 196),
		TreeTrunkColor = Color3.fromRGB(118, 74, 42),
		TreeLeafColor = Color3.fromRGB(88, 224, 58),
		NeonRailColor = nil,
	},
	{
		Id = "DeepWaters",
		Name = "Deep Waters",
		Style = "UnderwaterTrench",
		AccentColor = Color3.fromRGB(42, 228, 248),
		DeckColor = Color3.fromRGB(58, 152, 186),
		DeckMaterial = Enum.Material.Cobblestone,
		AltDeckColor = Color3.fromRGB(86, 186, 204),
		AltDeckMaterial = Enum.Material.SmoothPlastic,
		BaseColor = Color3.fromRGB(26, 74, 112),
		WallMainColor = Color3.fromRGB(24, 72, 114),
		WallUpperColor = Color3.fromRGB(18, 54, 92),
		OverhangColor = Color3.fromRGB(54, 232, 218),
		OverhangNeon = true,
		FloorColor = Color3.fromRGB(36, 98, 134),
		FloorMaterial = Enum.Material.Sand,
		RiverColor = Color3.fromRGB(34, 216, 238),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(24, 88, 126),
		WallRunStripe = Color3.fromRGB(68, 246, 255),
		SlideBarColor = Color3.fromRGB(26, 62, 92),
		VaultColor = Color3.fromRGB(246, 136, 118),
		TreeTrunkColor = Color3.fromRGB(28, 136, 108),
		TreeLeafColor = Color3.fromRGB(255, 114, 148),
		NeonRailColor = Color3.fromRGB(48, 232, 248),
	},
	{
		Id = "Hell",
		Name = "Hell",
		Style = "TerracedCanyon",
		AccentColor = Color3.fromRGB(255, 86, 28),
		DeckColor = Color3.fromRGB(52, 40, 44),
		DeckMaterial = Enum.Material.Slate,
		AltDeckColor = Color3.fromRGB(78, 44, 44),
		AltDeckMaterial = Enum.Material.Basalt,
		BaseColor = Color3.fromRGB(34, 22, 26),
		WallMainColor = Color3.fromRGB(64, 26, 26),
		WallUpperColor = Color3.fromRGB(42, 18, 20),
		OverhangColor = Color3.fromRGB(255, 92, 24),
		OverhangNeon = true,
		FloorColor = Color3.fromRGB(34, 18, 20),
		FloorMaterial = Enum.Material.Slate,
		RiverColor = Color3.fromRGB(255, 88, 20),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(36, 22, 24),
		WallRunStripe = Color3.fromRGB(255, 126, 36),
		SlideBarColor = Color3.fromRGB(44, 20, 22),
		VaultColor = Color3.fromRGB(108, 62, 54),
		TreeTrunkColor = Color3.fromRGB(32, 20, 22),
		TreeLeafColor = Color3.fromRGB(255, 106, 28),
		NeonRailColor = Color3.fromRGB(255, 96, 28),
	},
	{
		Id = "AncientRuins",
		Name = "Ancient Ruins",
		Style = "RuinsColumns",
		AccentColor = Color3.fromRGB(236, 198, 96),
		DeckColor = Color3.fromRGB(204, 188, 152),
		DeckMaterial = Enum.Material.Sandstone,
		AltDeckColor = Color3.fromRGB(168, 166, 146),
		AltDeckMaterial = Enum.Material.Cobblestone,
		BaseColor = Color3.fromRGB(132, 118, 94),
		WallMainColor = Color3.fromRGB(174, 158, 128),
		WallUpperColor = Color3.fromRGB(142, 128, 102),
		OverhangColor = Color3.fromRGB(82, 164, 74),
		OverhangNeon = false,
		FloorColor = Color3.fromRGB(186, 168, 128),
		FloorMaterial = Enum.Material.Sand,
		RiverColor = Color3.fromRGB(58, 192, 188),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(138, 124, 98),
		WallRunStripe = Color3.fromRGB(82, 238, 224),
		SlideBarColor = Color3.fromRGB(122, 108, 86),
		VaultColor = Color3.fromRGB(192, 178, 146),
		TreeTrunkColor = Color3.fromRGB(112, 84, 58),
		TreeLeafColor = Color3.fromRGB(92, 172, 74),
		NeonRailColor = nil,
	},
	{
		Id = "MythicalParadise",
		Name = "Mythical Paradise",
		Style = "PalaceCorridor",
		AccentColor = Color3.fromRGB(255, 214, 72),
		DeckColor = Color3.fromRGB(246, 242, 234),
		DeckMaterial = Enum.Material.Marble,
		AltDeckColor = Color3.fromRGB(234, 214, 152),
		AltDeckMaterial = Enum.Material.SmoothPlastic,
		BaseColor = Color3.fromRGB(218, 198, 148),
		WallMainColor = Color3.fromRGB(246, 242, 232),
		WallUpperColor = Color3.fromRGB(224, 198, 124),
		OverhangColor = Color3.fromRGB(255, 214, 72),
		OverhangNeon = false,
		FloorColor = Color3.fromRGB(238, 234, 244),
		FloorMaterial = Enum.Material.Marble,
		RiverColor = Color3.fromRGB(132, 214, 255),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(36, 62, 158),
		WallRunStripe = Color3.fromRGB(255, 218, 78),
		SlideBarColor = Color3.fromRGB(36, 58, 148),
		VaultColor = Color3.fromRGB(252, 226, 132),
		TreeTrunkColor = Color3.fromRGB(142, 102, 118),
		TreeLeafColor = Color3.fromRGB(244, 182, 236),
		NeonRailColor = Color3.fromRGB(255, 216, 84),
	},
	{
		Id = "ShadowRealm",
		Name = "Shadow Realm",
		Style = "TerracedCanyon",
		AccentColor = Color3.fromRGB(186, 78, 255),
		DeckColor = Color3.fromRGB(24, 20, 36),
		DeckMaterial = Enum.Material.SmoothPlastic,
		AltDeckColor = Color3.fromRGB(38, 28, 56),
		AltDeckMaterial = Enum.Material.Slate,
		BaseColor = Color3.fromRGB(16, 12, 26),
		WallMainColor = Color3.fromRGB(26, 18, 42),
		WallUpperColor = Color3.fromRGB(18, 12, 30),
		OverhangColor = Color3.fromRGB(178, 68, 255),
		OverhangNeon = true,
		FloorColor = Color3.fromRGB(14, 10, 22),
		FloorMaterial = Enum.Material.SmoothPlastic,
		RiverColor = Color3.fromRGB(166, 56, 255),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(20, 14, 34),
		WallRunStripe = Color3.fromRGB(206, 92, 255),
		SlideBarColor = Color3.fromRGB(22, 16, 36),
		VaultColor = Color3.fromRGB(64, 42, 98),
		TreeTrunkColor = Color3.fromRGB(18, 14, 28),
		TreeLeafColor = Color3.fromRGB(186, 78, 255),
		NeonRailColor = Color3.fromRGB(186, 78, 255),
	},
	{
		Id = "HarvestFields",
		Name = "Harvest Fields",
		Style = "TerracedCanyon",
		AccentColor = Color3.fromRGB(255, 164, 48),
		DeckColor = Color3.fromRGB(224, 168, 72),
		DeckMaterial = Enum.Material.WoodPlanks,
		AltDeckColor = Color3.fromRGB(196, 134, 62),
		AltDeckMaterial = Enum.Material.Cobblestone,
		BaseColor = Color3.fromRGB(134, 86, 48),
		WallMainColor = Color3.fromRGB(148, 92, 52),
		WallUpperColor = Color3.fromRGB(124, 72, 42),
		OverhangColor = Color3.fromRGB(242, 152, 38),
		OverhangNeon = false,
		FloorColor = Color3.fromRGB(218, 164, 64),
		FloorMaterial = Enum.Material.Grass,
		RiverColor = Color3.fromRGB(62, 178, 212),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(168, 48, 42),
		WallRunStripe = Color3.fromRGB(255, 198, 68),
		SlideBarColor = Color3.fromRGB(154, 46, 38),
		VaultColor = Color3.fromRGB(242, 198, 86),
		TreeTrunkColor = Color3.fromRGB(108, 68, 40),
		TreeLeafColor = Color3.fromRGB(238, 118, 36),
		NeonRailColor = nil,
	},
	{
		Id = "PhantomHarbor",
		Name = "Phantom Harbor",
		Style = "HarborDocks",
		AccentColor = Color3.fromRGB(72, 248, 178),
		DeckColor = Color3.fromRGB(74, 88, 92),
		DeckMaterial = Enum.Material.WoodPlanks,
		AltDeckColor = Color3.fromRGB(58, 72, 78),
		AltDeckMaterial = Enum.Material.Wood,
		BaseColor = Color3.fromRGB(36, 48, 54),
		WallMainColor = Color3.fromRGB(48, 62, 68),
		WallUpperColor = Color3.fromRGB(34, 46, 52),
		OverhangColor = Color3.fromRGB(72, 248, 178),
		OverhangNeon = true,
		FloorColor = Color3.fromRGB(22, 44, 54),
		FloorMaterial = Enum.Material.SmoothPlastic,
		RiverColor = Color3.fromRGB(44, 186, 154),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(42, 56, 62),
		WallRunStripe = Color3.fromRGB(78, 255, 188),
		SlideBarColor = Color3.fromRGB(38, 48, 54),
		VaultColor = Color3.fromRGB(122, 92, 64),
		TreeTrunkColor = Color3.fromRGB(58, 44, 36),
		TreeLeafColor = Color3.fromRGB(82, 244, 176),
		NeonRailColor = Color3.fromRGB(72, 248, 178),
	},
	{
		Id = "NuclearWasteland",
		Name = "Nuclear Wasteland",
		Style = "NuclearCity",
		AccentColor = Color3.fromRGB(88, 255, 62),
		DeckColor = Color3.fromRGB(66, 72, 78),
		DeckMaterial = Enum.Material.Concrete,
		AltDeckColor = Color3.fromRGB(86, 92, 96),
		AltDeckMaterial = Enum.Material.Metal,
		BaseColor = Color3.fromRGB(42, 48, 54),
		WallMainColor = Color3.fromRGB(54, 62, 70),
		WallUpperColor = Color3.fromRGB(38, 44, 52),
		OverhangColor = Color3.fromRGB(86, 255, 64),
		OverhangNeon = true,
		FloorColor = Color3.fromRGB(52, 58, 62),
		FloorMaterial = Enum.Material.Concrete,
		RiverColor = Color3.fromRGB(78, 255, 58),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(44, 52, 58),
		WallRunStripe = Color3.fromRGB(86, 255, 64),
		SlideBarColor = Color3.fromRGB(42, 48, 52),
		VaultColor = Color3.fromRGB(98, 106, 92),
		TreeTrunkColor = Color3.fromRGB(48, 52, 48),
		TreeLeafColor = Color3.fromRGB(86, 255, 64),
		NeonRailColor = Color3.fromRGB(88, 255, 62),
	},
}

local GATE_X = {
	[0] = 0,
	[1] = 16,
	[2] = -20,
	[3] = 24,
	[4] = -22,
	[5] = 0,
}

local function getSpineXY(z: number): (number, number)
	local dist = START_Z - z
	if dist <= DROPIN_LEN then
		local t = math.clamp(dist / DROPIN_LEN, 0, 1)
		return 0, 95 + (HIGHWAY_Y - 95) * t
	end
	if dist <= DROPIN_LEN + 34 then
		return 0, HIGHWAY_Y
	end

	local clampedDist = math.clamp(dist, 0, TOTAL_LENGTH)
	local zoneIdx = math.clamp(math.floor(clampedDist / ZONE_LEN) + 1, 1, 5)
	local zoneStartDist = (zoneIdx - 1) * ZONE_LEN
	local localDist = clampedDist - zoneStartDist

	local u = math.clamp(localDist / ZONE_LEN, 0, 1)
	local x0 = GATE_X[zoneIdx - 1] or 0
	local x1 = GATE_X[zoneIdx] or 0
	local smoothT = u * u * (3 - 2 * u)
	local baseX = x0 + (x1 - x0) * smoothT

	local env = math.sin(u * math.pi)
	local env2 = env * env

	local waveAmp = 24 + zoneIdx * 4
	local waveFreq = if zoneIdx % 2 == 1 then 1.75 else 2.0
	local waveSign = if zoneIdx % 2 == 1 then 1 else -1
	local swayX = waveSign * waveAmp * math.sin(u * math.pi * waveFreq) * env2
	local hillY = 4.8 * math.sin(u * math.pi * 2) * env2

	if zoneIdx == 1 and localDist < 140 then
		local blend = math.clamp((localDist - DROPIN_LEN) / 52, 0, 1)
		local bSmooth = blend * blend * (3 - 2 * blend)
		return (baseX + swayX) * bSmooth, HIGHWAY_Y + hillY * bSmooth
	end

	return baseX + swayX, HIGHWAY_Y + hillY
end

-- Flat-topped M10-18 side-split offset: clean +-27 exit at plazas, wide +-48..52 open-sky breathing room!
local function makeSplitOffsetFn(
	zStart: number,
	zEnd: number,
	maxOffset: number
): (z: number) -> number
	local sign = if maxOffset >= 0 then 1 else -1
	local absMax = math.abs(maxOffset)
	local plazaEdgeOffset = math.min(27, absMax * 0.54)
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
		Label = "BRONZE GATE (600m)",
		DistanceStuds = 600,
		PlazaHalfWidth = 36,
		QualityMultiplier = 1.0,
		RarityBoost = 0,
		TierPrefix = "",
		HeatDurationMult = 1.0,
		Side = "East",
		Color = Color3.fromRGB(205, 118, 48),
		Subtitle = "SAFE EXIT 1.0x Pet · Keep Running for SILVER GATE (1.5x)!",
	},
	{
		Tier = 2,
		Name = "ExtractionPortal_Tier2_Silver",
		Label = "SILVER GATE (1,200m)",
		DistanceStuds = 1200,
		PlazaHalfWidth = 36,
		QualityMultiplier = 1.5,
		RarityBoost = 0,
		TierPrefix = "Silver ",
		HeatDurationMult = 1.25,
		Side = "West",
		Color = Color3.fromRGB(190, 224, 255),
		Subtitle = "1.5x SILVER PET · Keep Running for GOLD GATE (+1 Rarity)!",
	},
	{
		Tier = 3,
		Name = "ExtractionPortal_Tier3_Gold",
		Label = "GOLD GATE (1,800m)",
		DistanceStuds = 1800,
		PlazaHalfWidth = 38,
		QualityMultiplier = 2.25,
		RarityBoost = 1,
		TierPrefix = "Golden ",
		HeatDurationMult = 1.5,
		Side = "East",
		Color = Color3.fromRGB(255, 212, 62),
		Subtitle = "+1 RARITY & 2.25x GOLDEN PET · Push to DIAMOND (3.5x)!",
	},
	{
		Tier = 4,
		Name = "ExtractionPortal_Tier4_Diamond",
		Label = "DIAMOND GATE (2,400m)",
		DistanceStuds = 2400,
		PlazaHalfWidth = 38,
		QualityMultiplier = 3.5,
		RarityBoost = 1,
		TierPrefix = "Diamond ",
		HeatDurationMult = 1.75,
		Side = "West",
		Color = Color3.fromRGB(72, 236, 255),
		Subtitle = "+1 RARITY & 3.5x DIAMOND PET · Push to MYTHIC (5.0x)!",
	},
	{
		Tier = 5,
		Name = "ExtractionPortal_Tier5_Mythic",
		Label = "MYTHIC END GATE (3,000m)",
		DistanceStuds = 3000,
		PlazaHalfWidth = 40,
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
	Shape: Enum.PartType?,
	StudsAll: boolean?,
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
	if props.Shape then
		part.Shape = props.Shape
	end
	if props.StudsAll then
		part.TopSurface = Enum.SurfaceType.Studs
		part.FrontSurface = Enum.SurfaceType.Studs
		part.BackSurface = Enum.SurfaceType.Studs
		part.LeftSurface = Enum.SurfaceType.Studs
		part.RightSurface = Enum.SurfaceType.Studs
	else
		part.TopSurface = if props.Material == Enum.Material.Grass
			then Enum.SurfaceType.Studs
			else Enum.SurfaceType.Smooth
	end
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.Parent
	return part
end

local function makeWedge(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CastShadow: boolean?,
	Parent: Instance,
}): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name
	w.Size = props.Size
	w.CFrame = props.CFrame
	w.Color = props.Color
	w.Material = props.Material or Enum.Material.Metal
	w.Transparency = props.Transparency or 0
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CastShadow = if props.CastShadow ~= nil then props.CastShadow else false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = props.Parent
	return w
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

local function addFlushSegment(
	parent: Instance,
	name: string,
	pA: Vector3,
	pB: Vector3,
	width: number,
	topColor: Color3,
	topMat: Enum.Material,
	underColor: Color3?,
	neonRailColor: Color3?,
	microYOffset: number?
)
	local len = (pB - pA).Magnitude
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
		Parent = parent,
	})

	-- Extend grounded pier cleanly down into WORLD_FLOOR_Y (-36) with architectural bridge cap!
	if underColor then
		local pierTop = mid.Y - DECK_THICKNESS
		local pierH = math.max(12, pierTop - (WORLD_FLOOR_Y - 2))
		local yaw = math.atan2(-(pB.X - pA.X), -(pB.Z - pA.Z))
		makePart({
			Name = name .. "_PierCap",
			Size = Vector3.new(width + 1.4, 1.8, math.max(4.6, len * 0.72)),
			CFrame = CFrame.new(mid.X, pierTop - 0.9, mid.Z) * CFrame.Angles(0, yaw, 0),
			Color = Color3.fromRGB(42, 48, 58),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = name .. "_Pier",
			Size = Vector3.new(math.max(4, width - 2.4), pierH, math.max(3.6, len * 0.56)),
			CFrame = CFrame.new(mid.X, pierTop - pierH * 0.5, mid.Z) * CFrame.Angles(0, yaw, 0),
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

type ZGap = { MinZ: number, MaxZ: number }

-- Curved ribbon with optional multi-gap chasm cutouts (WallRun chasms + boosted jump leaps, M10-19 & M11-09)!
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
	neonRailColor: Color3?,
	gapMinZ: number?,
	gapMaxZ: number?,
	extraGaps: { ZGap }?
)
	local effectiveStep = if (extraGaps and #extraGaps > 0) or (gapMinZ and gapMaxZ)
		then math.min(stepLen, 8)
		else stepLen
	local steps = math.max(1, math.round(math.abs(zFrom - zTo) / effectiveStep))
	local dz = (zTo - zFrom) / steps
	for i = 0, steps - 1 do
		local zA = zFrom + dz * i
		local zB = zFrom + dz * (i + 1)
		local zMid = (zA + zB) * 0.5
		if gapMinZ and gapMaxZ and zMid <= gapMaxZ and zMid >= gapMinZ then
			continue
		end
		local skip = false
		if extraGaps then
			for _, g in extraGaps do
				if zMid <= g.MaxZ and zMid >= g.MinZ then
					skip = true
					break
				end
			end
		end
		if skip then
			continue
		end
		addFlushSegment(
			parent,
			string.format("%s_%02d", namePrefix, i + 1),
			Vector3.new(xFn(zA), yFn(zA), zA),
			Vector3.new(xFn(zB), yFn(zB), zB),
			width,
			topColor,
			topMat,
			if i % 2 == 0 then underColor else nil,
			neonRailColor,
			if i % 2 == 0 then 0 else 0.006
		)
	end
end

-- Per-biome unique center-spine X/Y modulation (smoothly tapered to 0 at both ends so Hub/Gate joins stay 100% flush!)
local function getBiomeSpineDelta(themeId: string, u: number): (number, number)
	local uc = math.clamp(u, 0, 1)
	local env = math.sin(uc * math.pi)
	if themeId == "Winter" then
		-- Alpine roller-coaster ice hills!
		return 0, 8.5 * math.sin(uc * math.pi * 3) * env
	elseif themeId == "PrehistoricForest" then
		-- Winding jungle canyon trail!
		return 5.5 * math.sin(uc * math.pi * 2) * env, 3.5 * math.sin(uc * math.pi * 2) * env
	elseif themeId == "DeepWaters" then
		-- Dramatic sunken coral ocean trench (-9.5 studs deep)!
		return 0, -9.5 * env
	elseif themeId == "Hell" then
		-- Jagged volcanic basalt ridges!
		return 0, 4.5 * math.sin(uc * math.pi * 4) * env
	elseif themeId == "AncientRuins" then
		-- Soaring Ziggurat pyramid ascent & descent (+15 studs high)!
		return 0, 15.0 * (env ^ 1.15)
	elseif themeId == "MythicalParadise" then
		-- Elevated grand royal marble boulevard!
		return 0, 5.5 * env
	elseif themeId == "ShadowRealm" then
		-- Sharp fractured dark-matter zig-zag!
		return 13.5 * math.sin(uc * math.pi * 3) * env, 5.0 * math.cos(uc * math.pi * 2) * env
	elseif themeId == "HarvestFields" then
		-- Bouncy country rolling hills!
		return 0, 4.8 * math.abs(math.sin(uc * math.pi * 3)) * env
	elseif themeId == "PhantomHarbor" then
		-- Low swaying pirate ship harbor channel!
		return -6.0 * math.sin(uc * math.pi * 2) * env, -3.2 * env
	elseif themeId == "NuclearWasteland" then
		-- Elevated collapsed concrete highway overpass!
		return 0, 7.2 * env
	end
	return 0, 0
end

-- Signature non-colliding overhead on-track architectural set pieces (10 distinct biome silhouettes!)
local function addBiomeTrackArch(parent: Instance, theme: BiomeTheme, cf: CFrame, laneHalfW: number)
	local id = theme.Id
	local sideX = laneHalfW + 2.4

	if id == "Winter" then
		-- Translucent glowing cyan Glacier Crystal Spires arching over both edges
		for _, s in { -1, 1 } do
			makePart({
				Name = "GlacierSpire",
				Size = Vector3.new(2.4, 17, 2.4),
				CFrame = cf
					* CFrame.new(s * (sideX + 1.2), 7.5, 0)
					* CFrame.Angles(0, 0, math.rad(s * 24)),
				Color = Color3.fromRGB(130, 232, 255),
				Material = Enum.Material.Ice,
				Transparency = 0.2,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "GlacierCrystalCore",
				Size = Vector3.new(0.8, 12, 0.8),
				CFrame = cf
					* CFrame.new(s * (sideX + 0.5), 7.2, 0)
					* CFrame.Angles(0, 0, math.rad(s * 24)),
				Color = Color3.fromRGB(168, 248, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif id == "PrehistoricForest" then
		-- Giant curved ivory Prehistoric Dino Rib-Cage Arch spanning the jungle trail!
		local boneCol = Color3.fromRGB(236, 228, 206)
		for _, s in { -1, 1 } do
			makePart({
				Name = "DinoRibLower",
				Size = Vector3.new(2.1, 12, 2.4),
				CFrame = cf
					* CFrame.new(s * (sideX + 1.0), 5.6, 0)
					* CFrame.Angles(0, 0, math.rad(s * -12)),
				Color = boneCol,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "DinoRibUpper",
				Size = Vector3.new(1.8, 11.5, 2.0),
				CFrame = cf
					* CFrame.new(s * (sideX - 2.6), 14.5, 0)
					* CFrame.Angles(0, 0, math.rad(s * 42)),
				Color = boneCol,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	elseif id == "DeepWaters" then
		-- Bioluminescent Glowing Coral Hoop encircling the sunken trench!
		for i = 0, 5 do
			local ang = math.rad(-75 + i * 30)
			local r = sideX + 2.8
			local rx = math.sin(ang) * r
			local ry = math.cos(ang) * r + 3.5
			makePart({
				Name = "CoralArchSeg",
				Size = Vector3.new(4.6, 1.8, 2.0),
				CFrame = cf * CFrame.new(rx, ry, 0) * CFrame.Angles(0, 0, -ang),
				Color = if i % 2 == 0 then theme.AccentColor else Color3.fromRGB(255, 116, 152),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif id == "Hell" then
		-- Volcanic Obsidian Horn Arches with blazing magma veins!
		for _, s in { -1, 1 } do
			makePart({
				Name = "HellHornBase",
				Size = Vector3.new(2.6, 13, 2.6),
				CFrame = cf
					* CFrame.new(s * (sideX + 1.0), 6.2, 0)
					* CFrame.Angles(0, 0, math.rad(s * -10)),
				Color = Color3.fromRGB(36, 20, 24),
				Material = Enum.Material.Basalt,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "HellHornTip",
				Size = Vector3.new(1.8, 9.5, 1.8),
				CFrame = cf
					* CFrame.new(s * (sideX - 0.8), 14.8, 0)
					* CFrame.Angles(0, 0, math.rad(s * 34)),
				Color = Color3.fromRGB(255, 94, 24),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif id == "AncientRuins" then
		-- Monumental Sandstone Temple Gateway with glowing turquoise rune lintel!
		for _, s in { -1, 1 } do
			makePart({
				Name = "TemplePillar",
				Size = Vector3.new(3.2, 16.5, 3.2),
				CFrame = cf * CFrame.new(s * (sideX + 0.8), 8.25, 0),
				Color = Color3.fromRGB(194, 178, 144),
				Material = Enum.Material.Sandstone,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
		makePart({
			Name = "TempleLintel",
			Size = Vector3.new((sideX + 2.4) * 2, 3.2, 3.8),
			CFrame = cf * CFrame.new(0, 17.6, 0),
			Color = Color3.fromRGB(168, 152, 120),
			Material = Enum.Material.Sandstone,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "TempleRuneStrip",
			Size = Vector3.new(sideX * 1.8, 0.9, 4.1),
			CFrame = cf * CFrame.new(0, 17.6, 0),
			Color = Color3.fromRGB(78, 242, 228),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	elseif id == "MythicalParadise" then
		-- Ivory & Gold Royal Triumphal Arch with glowing golden crown finial!
		for _, s in { -1, 1 } do
			makePart({
				Name = "RoyalColumn",
				Size = Vector3.new(15.5, 2.6, 2.6),
				CFrame = cf
					* CFrame.new(s * (sideX + 0.8), 7.75, 0)
					* CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(248, 244, 236),
				Material = Enum.Material.Marble,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
		makePart({
			Name = "RoyalArchBeam",
			Size = Vector3.new((sideX + 2.2) * 2, 2.4, 2.8),
			CFrame = cf * CFrame.new(0, 16.5, 0),
			Color = Color3.fromRGB(255, 214, 72),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "RoyalCrownCrest",
			Size = Vector3.new(4.2, 2.6, 1.4),
			CFrame = cf * CFrame.new(0, 18.8, 0),
			Color = Color3.fromRGB(255, 228, 92),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	elseif id == "ShadowRealm" then
		-- Giant Tilted Glowing Violet Void Portal Diamond hovering around the track!
		local dSize = sideX * 1.45
		for _, side in
			{
				{ X = -dSize * 0.5, Y = dSize * 0.5 + 3, Ang = -45 },
				{ X = dSize * 0.5, Y = dSize * 0.5 + 3, Ang = 45 },
				{ X = -dSize * 0.5, Y = dSize * 1.35 + 3, Ang = 45 },
				{ X = dSize * 0.5, Y = dSize * 1.35 + 3, Ang = -45 },
			}
		do
			makePart({
				Name = "ShadowDiamondEdge",
				Size = Vector3.new(dSize, 1.25, 1.25),
				CFrame = cf
					* CFrame.new(side.X, side.Y, 0)
					* CFrame.Angles(0, 0, math.rad(side.Ang)),
				Color = Color3.fromRGB(194, 76, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif id == "HarvestFields" then
		-- Classic Red Country Barn Gable Arch + Glowing Jack-o'-Lantern Posts!
		local barnRed = Color3.fromRGB(178, 44, 38)
		for _, s in { -1, 1 } do
			makePart({
				Name = "BarnPost",
				Size = Vector3.new(2.2, 13.5, 2.2),
				CFrame = cf * CFrame.new(s * (sideX + 0.6), 6.75, 0),
				Color = barnRed,
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "BarnRafter",
				Size = Vector3.new(sideX + 3.4, 2.0, 2.4),
				CFrame = cf
					* CFrame.new(s * (sideX * 0.52), 15.6, 0)
					* CFrame.Angles(0, 0, math.rad(s * -24)),
				Color = barnRed,
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "BarnPumpkin",
				Size = Vector3.new(2.4, 2.2, 2.4),
				CFrame = cf * CFrame.new(s * (sideX + 0.6), 1.3, -1.8),
				Color = Color3.fromRGB(255, 148, 28),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif id == "PhantomHarbor" then
		-- Leaning Dark-Wood Pirate Rigging Spars + Hanging Spectral-Green Lanterns!
		for _, s in { -1, 1 } do
			makePart({
				Name = "RiggingPost",
				Size = Vector3.new(1.8, 17, 1.8),
				CFrame = cf
					* CFrame.new(s * (sideX + 0.8), 8.2, 0)
					* CFrame.Angles(0, 0, math.rad(s * -7)),
				Color = Color3.fromRGB(64, 48, 38),
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
		makePart({
			Name = "RiggingSpar",
			Size = Vector3.new((sideX + 4.5) * 2, 1.4, 1.4),
			CFrame = cf * CFrame.new(0, 15.8, 0) * CFrame.Angles(0, 0, math.rad(4)),
			Color = Color3.fromRGB(78, 58, 44),
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		for _, sx in { -sideX * 0.65, sideX * 0.65 } do
			makePart({
				Name = "SpectralLamp",
				Size = Vector3.new(1.8, 2.4, 1.8),
				CFrame = cf * CFrame.new(sx, 13.6, 0),
				Color = Color3.fromRGB(78, 255, 186),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif id == "NuclearWasteland" then
		-- Yellow/Black Radiation Hazard Industrial Gantry with Glowing Toxic Lamps!
		for _, s in { -1, 1 } do
			makePart({
				Name = "HazardPillar",
				Size = Vector3.new(2.2, 15.5, 2.2),
				CFrame = cf * CFrame.new(s * (sideX + 0.8), 7.75, 0),
				Color = Color3.fromRGB(48, 54, 60),
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
		makePart({
			Name = "HazardBeam",
			Size = Vector3.new((sideX + 2.4) * 2, 2.2, 2.6),
			CFrame = cf * CFrame.new(0, 16.0, 0),
			Color = SHARED_COLORS.SlideYellow,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "HazardGlow",
			Size = Vector3.new(sideX * 1.5, 0.8, 2.9),
			CFrame = cf * CFrame.new(0, 14.8, 0),
			Color = Color3.fromRGB(88, 255, 62),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- [M12-05] Styled Neon-Green ">>>" Speed Boost Chevron Pad (dark tech frame + glowing 3D chevrons pointing -Z!)
local function addBoostAtCF(parent: Instance, cf: CFrame, length: number, width: number)
	local boost = makePart({
		Name = "BoostRamp",
		Size = Vector3.new(width, 0.22, length),
		CFrame = cf * CFrame.new(0, 0.12, 0),
		Color = Color3.fromRGB(14, 24, 20),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.18,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	CollectionService:AddTag(boost, "BoostRamp")

	-- Crisp glowing neon-green side trim rails along the boost pad
	for _, sx in { -1, 1 } do
		makePart({
			Name = "BoostSideRail",
			Size = Vector3.new(0.42, 0.24, length),
			CFrame = cf * CFrame.new(sx * (width * 0.5 - 0.22), 0.16, 0),
			Color = SHARED_COLORS.BoostLime,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- 3D Glowing Neon-Green ">>>" Chevrons pointing forward along local -Z!
	local chevronCount = math.clamp(math.floor(length / 6.2), 3, 9)
	local usableLen = math.max(8, length - 3.0)
	local spacing = usableLen / chevronCount
	local halfSpan = math.max(2.2, width * 0.37)
	local backOffset = math.min(spacing * 0.56, halfSpan * 0.85)
	local armThick = math.clamp(width * 0.115, 0.78, 1.25)

	for i = 1, chevronCount do
		-- Distribute evenly from back (+Z) to front (-Z)
		local zCenter = (usableLen * 0.5) - (i - 0.5) * spacing
		local zTip = zCenter - backOffset * 0.5
		local zTail = zCenter + backOffset * 0.5
		local chevColor = if i % 2 == 0
			then Color3.fromRGB(135, 255, 115)
			else SHARED_COLORS.BoostLime

		for _, sx in { -1, 1 } do
			local localTip = Vector3.new(0, 0.22, zTip)
			local localTail = Vector3.new(sx * halfSpan, 0.22, zTail)
			local localMid = (localTip + localTail) * 0.5
			local armLen = (localTip - localTail).Magnitude + armThick * 0.38
			local localCf = CFrame.lookAt(localMid, localTip)

			makePart({
				Name = "BoostChevron",
				Size = Vector3.new(armThick, 0.26, armLen),
				CFrame = cf * localCf,
				Color = chevColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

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
	neonRailColor: Color3?
)
	local slotLen = math.abs(zFrom - zTo) / count
	local padLen = math.max(16, slotLen - gapStuds)
	for i = 1, count do
		local zCenter = zFrom - (i - 0.5) * slotLen
		local zA = zCenter + padLen * 0.5
		local zB = zCenter - padLen * 0.5
		local cx = xFn(zCenter, i)
		local cy = yFn(zCenter, i)
		addFlushSegment(
			parent,
			string.format("%s_%d", namePrefix, i),
			Vector3.new(cx, cy, zA),
			Vector3.new(cx, cy, zB),
			width,
			topColor,
			topMat,
			underColor,
			neonRailColor,
			0
		)
		if i < count then
			addBoostAtCF(
				parent,
				CFrame.new(cx, cy, zB + math.min(10, padLen * 0.24)),
				math.min(18, padLen * 0.42),
				math.min(8, width - 2)
			)
		end
	end
end

-- [M12-06] Armored Cyber-Parkour WallRun Panel (steel frame, end pylons, rear ribs & inner 3D >>> neon chevrons!)
local function addWallRunAtCF(
	parent: Instance,
	cf: CFrame,
	length: number,
	height: number,
	sideSign: number,
	laneHalfWidth: number,
	bodyColor: Color3,
	stripeColor: Color3
)
	local wallOffset = sideSign * (laneHalfWidth + 1.2)
	local wall = makePart({
		Name = if sideSign < 0 then "WallRunLeft" else "WallRunRight",
		Size = Vector3.new(2.2, height, length),
		CFrame = cf * CFrame.new(wallOffset, height * 0.5, 0),
		Color = bodyColor,
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	CollectionService:AddTag(wall, "WallRun")

	-- Heavy armored top & bottom steel frame beams
	local frameDark = Color3.fromRGB(28, 34, 46)
	for _, yBeam in { 0.85, height - 0.85 } do
		makePart({
			Name = "WallRunFrameBeam",
			Size = Vector3.new(3.0, 1.7, length + 1.6),
			CFrame = cf * CFrame.new(wallOffset, yBeam, 0),
			Color = frameDark,
			Material = Enum.Material.DiamondPlate,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end

	-- Armored end pylons with glowing top beacon domes
	for _, sz in { -1, 1 } do
		local zEnd = sz * (length * 0.5 + 0.6)
		makePart({
			Name = "WallRunEndPylon",
			Size = Vector3.new(3.4, height + 2.2, 2.2),
			CFrame = cf * CFrame.new(wallOffset, (height + 1.4) * 0.5, zEnd),
			Color = frameDark,
			Material = Enum.Material.DiamondPlate,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "WallRunEndBeacon",
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = cf * CFrame.new(wallOffset, height + 2.6, zEnd),
			Color = stripeColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Rear structural armor ribs along outer side of wall
	local ribCount = math.clamp(math.floor(length / 13), 3, 6)
	local outerX = wallOffset + sideSign * 1.45
	for i = 1, ribCount do
		local rz = -length * 0.42 + ((i - 1) / math.max(1, ribCount - 1)) * (length * 0.84)
		makePart({
			Name = "WallRunRearRib",
			Size = Vector3.new(1.4, height - 2.4, 1.5),
			CFrame = cf * CFrame.new(outerX, height * 0.5, rz),
			Color = Color3.fromRGB(38, 46, 62),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end

	-- Glowing inner speed rails (top & bottom guide bands)
	local innerX = wallOffset - sideSign * 1.18
	for _, yRatio in { 0.16, 0.84 } do
		makePart({
			Name = "WallRunStripe",
			Size = Vector3.new(0.24, 0.95, length - 1.5),
			CFrame = cf * CFrame.new(innerX, height * yRatio, 0),
			Color = stripeColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- 3D Glowing Forward ">>>" Wall-Run Chevrons along inner running face (pointing -Z!)
	local arrowCount = math.clamp(math.floor(length / 14), 3, 5)
	local arrowSpanY = height * 0.24
	local arrowBackZ = 4.2
	local midY = height * 0.5
	for i = 1, arrowCount do
		local az = (length * 0.36) - ((i - 1) / math.max(1, arrowCount - 1)) * (length * 0.72)
		local pTip = Vector3.new(innerX, midY, az - arrowBackZ * 0.5)
		for _, sy in { -1, 1 } do
			local pTail = Vector3.new(innerX, midY + sy * arrowSpanY, az + arrowBackZ * 0.5)
			local pMid = (pTip + pTail) * 0.5
			local armLen = (pTip - pTail).Magnitude + 0.6
			makePart({
				Name = "WallRunArrow",
				Size = Vector3.new(0.32, 1.15, armLen),
				CFrame = cf * CFrame.lookAt(pMid, pTip),
				Color = stripeColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

-- [M12-06] Industrial Laser-Beam SlideGate (armored pillars, hazard stripes, 3 glowing lasers & down-arrows!)
local function addSlideGateAtCF(parent: Instance, cf: CFrame, width: number, barColor: Color3)
	local barH = 4.6
	local barBottomY = SLIDE_GATE_CLEARANCE
	local totalH = barBottomY + barH
	local steelDark = Color3.fromRGB(28, 32, 42)
	local laserRed = Color3.fromRGB(255, 58, 68)

	local bar = makePart({
		Name = "SlideGate",
		Size = Vector3.new(width + 1.4, barH, 3.0),
		CFrame = cf * CFrame.new(0, barBottomY + barH * 0.5, 0),
		Color = barColor,
		Material = Enum.Material.DiamondPlate,
		Parent = parent,
	})
	CollectionService:AddTag(bar, "SlideGate")

	-- Top armored cap beam
	makePart({
		Name = "SlideGateTopCap",
		Size = Vector3.new(width + 4.4, 1.1, 3.8),
		CFrame = cf * CFrame.new(0, totalH + 0.55, 0),
		Color = steelDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})

	-- Alternating Black & Neon-Yellow Hazard Stripes along bottom edge (front & back!)
	local stripeCount = math.clamp(math.floor(width / 2.2), 5, 9)
	local stripeW = (width + 1.0) / stripeCount
	for i = 1, stripeCount do
		local sxPos = -(width + 1.0) * 0.5 + (i - 0.5) * stripeW
		local isYellow = i % 2 == 1
		makePart({
			Name = "SlideGateHazard",
			Size = Vector3.new(stripeW - 0.08, 1.1, 3.32),
			CFrame = cf * CFrame.new(sxPos, barBottomY + 0.58, 0),
			Color = if isYellow then SHARED_COLORS.SlideYellow else Color3.fromRGB(20, 22, 26),
			Material = if isYellow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- 3 Horizontal Glowing Laser Warning Beams spanning across front & underside of the gate!
	-- Note: Roblox Cylinder axis is local X, so Size.X = span width with zero Z rotation!
	for _, beamSpec in
		{
			{ Y = barBottomY + 0.05, Z = 0, Col = laserRed, Diam = 0.44 },
			{ Y = barBottomY + 2.35, Z = 1.68, Col = SHARED_COLORS.SlideYellow, Diam = 0.34 },
			{ Y = barBottomY + 3.55, Z = 1.68, Col = laserRed, Diam = 0.34 },
		}
	do
		makePart({
			Name = "SlideGateLaser",
			Size = Vector3.new(width + 1.2, beamSpec.Diam, beamSpec.Diam),
			CFrame = cf * CFrame.new(0, beamSpec.Y, beamSpec.Z),
			Color = beamSpec.Col,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- 3D Downward-Pointing Neon Chevrons ("v v v") on the front face signaling SLIDE UNDER!
	for _, cx in { -width * 0.28, 0, width * 0.28 } do
		local tip = Vector3.new(cx, barBottomY + 1.6, 1.78)
		for _, sx in { -1, 1 } do
			local tail = Vector3.new(cx + sx * 1.4, barBottomY + 3.1, 1.78)
			local mid = (tip + tail) * 0.5
			makePart({
				Name = "SlideDownArrow",
				Size = Vector3.new(0.45, 0.35, (tip - tail).Magnitude + 0.25),
				CFrame = cf * CFrame.lookAt(mid, tip),
				Color = SHARED_COLORS.SlideYellow,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end

	-- Armored side pillars with heavy footing plates, laser emitters & top warning beacons
	for _, sx in { -1, 1 } do
		local px = sx * (width * 0.5 + 1.1)
		makePart({
			Name = "SlideGatePillar",
			Size = Vector3.new(2.2, totalH + 0.6, 3.4),
			CFrame = cf * CFrame.new(px, (totalH + 0.6) * 0.5, 0),
			Color = steelDark,
			Material = Enum.Material.DiamondPlate,
			Parent = parent,
		})
		makePart({
			Name = "SlideGateFoot",
			Size = Vector3.new(3.2, 1.0, 4.4),
			CFrame = cf * CFrame.new(px, 0.5, 0),
			Color = barColor,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "SlideGateBeacon",
			Size = Vector3.new(1.3, 1.5, 1.5),
			CFrame = cf * CFrame.new(px, totalH + 1.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = laserRed,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- [M12-06] Heavy Spiked Hazard Barricade (VaultBlock hitbox + 3D Metallic Spike Wall + Hazard Stripes + Side Beacons!)
local function addVaultAtCF(parent: Instance, cf: CFrame, width: number, bodyColor: Color3)
	local steelDark = Color3.fromRGB(30, 34, 44)
	local spikeSilver = Color3.fromRGB(222, 232, 246)
	local hazardRed = Color3.fromRGB(255, 72, 58)

	local vault = makePart({
		Name = "VaultBlock",
		Size = Vector3.new(width, VAULT_BLOCK_HEIGHT, 3.0),
		CFrame = cf * CFrame.new(0, VAULT_BLOCK_HEIGHT * 0.5, 0),
		Color = bodyColor,
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	CollectionService:AddTag(vault, "VaultBlock")

	-- Heavy armored base footing plate
	makePart({
		Name = "VaultBasePlate",
		Size = Vector3.new(width + 1.4, 0.65, 4.0),
		CFrame = cf * CFrame.new(0, 0.32, 0),
		Color = steelDark,
		Material = Enum.Material.DiamondPlate,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})

	-- Alternating Black & Bright Hazard Stripes across the front & back armor face!
	local stripeCount = math.clamp(math.floor(width / 1.9), 5, 9)
	local stripeW = (width - 0.6) / stripeCount
	for i = 1, stripeCount do
		local sxPos = -(width - 0.6) * 0.5 + (i - 0.5) * stripeW
		local isBright = i % 2 == 1
		makePart({
			Name = "VaultHazardStripe",
			Size = Vector3.new(stripeW - 0.1, 1.35, 3.24),
			CFrame = cf * CFrame.new(sxPos, VAULT_BLOCK_HEIGHT * 0.52, 0),
			Color = if isBright then SHARED_COLORS.VaultAccent else Color3.fromRGB(20, 22, 28),
			Material = if isBright then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Top armored spike rail collar
	makePart({
		Name = "VaultSpikeRail",
		Size = Vector3.new(width + 0.4, 0.55, 3.3),
		CFrame = cf * CFrame.new(0, VAULT_BLOCK_HEIGHT + 0.12, 0),
		Color = steelDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})

	-- Row of Sharp 3D Metallic Pyramid/Blade Spikes along the top of the barricade (CanCollide = false!)
	-- Roblox WedgePart tall back is +Z & slope goes down to -Z, so rotate front (+Z half) by pi so backs meet at Z=0!
	local spikeCount = math.clamp(math.floor((width - 1.2) / 1.85), 4, 8)
	local spikeSpacing = (width - 1.6) / math.max(1, spikeCount)
	local spikeH = 2.25
	local spikeBaseW = math.min(1.45, spikeSpacing * 0.80)
	for i = 1, spikeCount do
		local spX = -(width - 1.6) * 0.5 + (i - 0.5) * spikeSpacing
		-- Twin back-to-back WedgeParts form a razor-sharp "^" metallic spike crest!
		makeWedge({
			Name = "VaultSpikeF",
			Size = Vector3.new(spikeBaseW, spikeH, 1.15),
			CFrame = cf
				* CFrame.new(spX, VAULT_BLOCK_HEIGHT + 0.35 + spikeH * 0.5, 0.575)
				* CFrame.Angles(0, math.pi, 0),
			Color = spikeSilver,
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		makeWedge({
			Name = "VaultSpikeB",
			Size = Vector3.new(spikeBaseW, spikeH, 1.15),
			CFrame = cf * CFrame.new(spX, VAULT_BLOCK_HEIGHT + 0.35 + spikeH * 0.5, -0.575),
			Color = spikeSilver,
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		-- Glowing hot hazard blade edge along the razor crest!
		makePart({
			Name = "VaultSpikeGlow",
			Size = Vector3.new(spikeBaseW * 0.82, 0.28, 0.28),
			CFrame = cf * CFrame.new(spX, VAULT_BLOCK_HEIGHT + 0.35 + spikeH, 0),
			Color = hazardRed,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Armored End-Post Clamps with glowing red/gold hazard beacons on both edges
	for _, sx in { -1, 1 } do
		local ex = sx * (width * 0.5 + 0.55)
		makePart({
			Name = "VaultEndPost",
			Size = Vector3.new(1.3, VAULT_BLOCK_HEIGHT + 1.1, 3.6),
			CFrame = cf * CFrame.new(ex, (VAULT_BLOCK_HEIGHT + 1.1) * 0.5, 0),
			Color = steelDark,
			Material = Enum.Material.DiamondPlate,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		makePart({
			Name = "VaultEndBeacon",
			Size = Vector3.new(1.05, 1.05, 1.05),
			CFrame = cf * CFrame.new(ex, VAULT_BLOCK_HEIGHT + 1.55, 0),
			Color = hazardRed,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- =============================================================================
-- RICH REFERENCE-IMAGE ENVIRONMENTAL CORRIDOR & LANDMARK BUILDERS (IMAGES 1-4!)
-- =============================================================================

local function addBlockyTree(
	parent: Instance,
	pos: Vector3,
	trunkCol: Color3,
	leafCol: Color3,
	scale: number
)
	local h = 11 * scale
	makePart({
		Name = "BiomeTreeTrunk",
		Size = Vector3.new(2.8 * scale, h, 2.8 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, h * 0.5, 0)),
		Color = trunkCol,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "BiomeTreeCrown1",
		Size = Vector3.new(11 * scale, 6.2 * scale, 11 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, h + 2.2 * scale, 0)),
		Color = leafCol,
		Shape = Enum.PartType.Block,
		StudsAll = true,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = "BiomeTreeCrown2",
		Size = Vector3.new(7.4 * scale, 4.8 * scale, 7.4 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, h + 6.4 * scale, 0)),
		Color = leafCol,
		Shape = Enum.PartType.Block,
		StudsAll = true,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

-- [M12-07] MYTHICAL PARADISE — Celestial Palace facade (one 300-stud side of the corridor, decor only, no collisions).
-- Local frame: `d` = studs out from the wall face toward the track, `y` = world height, `dz` = offset from biome center.
local PALACE = {
	Gold = Color3.fromRGB(255, 178, 44),
	Royal = Color3.fromRGB(40, 72, 190),
	Deep = Color3.fromRGB(24, 34, 104),
	Upper = Color3.fromRGB(226, 214, 244),
	Pink = Color3.fromRGB(255, 112, 186),
	Blush = Color3.fromRGB(255, 176, 218),
	Azure = Color3.fromRGB(70, 150, 255),
	Water = Color3.fromRGB(120, 214, 255),
	White = Color3.fromRGB(252, 250, 255),
	Trunk = Color3.fromRGB(122, 78, 72),
	-- Deep tones for Neon parts: bloom lifts them to vivid stained-glass colors instead of washed-out white
	GlowPink = Color3.fromRGB(205, 20, 112),
	GlowLilac = Color3.fromRGB(98, 30, 205),
	GlowAzure = Color3.fromRGB(12, 74, 215),
	GlowCyan = Color3.fromRGB(0, 146, 205),
}

local function addCelestialPalaceWall(
	parent: Instance,
	theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number,
	len: number
)
	local model = Instance.new("Model")
	model.Name = if sideSign < 0 then "CelestialPalaceLeft" else "CelestialPalaceRight"

	local ivory = theme.WallMainColor
	local gold = PALACE.Gold
	local faceX = wallX - sideSign * 16
	local uprightCF = CFrame.Angles(0, 0, math.pi * 0.5)
	local floorY = WORLD_FLOOR_Y

	local function at(d: number, y: number, dz: number): CFrame
		return CFrame.new(faceX - sideSign * d, y, midZ + dz)
	end
	local function add(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		shape: Enum.PartType?,
		neon: boolean?,
		shadow: boolean?,
		studs: boolean?
	): Part
		return makePart({
			Name = name,
			Size = size,
			CFrame = cf,
			Color = color,
			Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			Shape = shape,
			StudsAll = studs,
			CanCollide = false,
			CanQuery = false,
			CastShadow = shadow == true,
			Parent = model,
		})
	end
	-- Flat disc facing the track / upright column / sphere shorthands
	local function disc(
		name: string,
		d: number,
		y: number,
		dz: number,
		dia: number,
		color: Color3,
		neon: boolean?
	)
		add(name, Vector3.new(1.2, dia, dia), at(d, y, dz), color, Enum.PartType.Cylinder, neon)
	end
	local function column(
		name: string,
		d: number,
		y: number,
		dz: number,
		height: number,
		dia: number,
		color: Color3,
		shadow: boolean?
	)
		local size = Vector3.new(height, dia, dia)
		add(name, size, at(d, y, dz) * uprightCF, color, Enum.PartType.Cylinder, false, shadow)
	end
	local function ball(
		name: string,
		d: number,
		y: number,
		dz: number,
		dia: number,
		color: Color3,
		neon: boolean?
	): Part
		return add(name, Vector3.new(dia, dia, dia), at(d, y, dz), color, Enum.PartType.Ball, neon)
	end
	-- 8-point star = two squares rotated 45 degrees
	local function star(
		d: number,
		y: number,
		dz: number,
		size: number,
		color: Color3,
		neon: boolean?
	)
		for k = 0, 1 do
			local cf = at(d + k * 0.15, y, dz) * CFrame.Angles(k * math.pi * 0.25, 0, 0)
			add("PalaceStar", Vector3.new(1, size, size), cf, color, nil, neon)
		end
	end
	-- Flat arch layer: rectangle topped by a disc of the same width
	local function arch(
		name: string,
		d: number,
		y0: number,
		spring: number,
		dz: number,
		width: number,
		color: Color3
	)
		add(name, Vector3.new(1.2, spring - y0, width), at(d, (y0 + spring) * 0.5, dz), color)
		disc(name, d, spring, dz, width, color)
	end

	-- 1. MAIN MASSES: ivory lower wall, sand plinth, layered cornice, lilac upper wall
	add(
		"PalaceWallLower",
		Vector3.new(32, 82, len),
		CFrame.new(wallX, floorY + 41, midZ),
		ivory,
		nil,
		false,
		true,
		true
	)
	add(
		"PalacePlinth",
		Vector3.new(6, 12, len),
		at(3, floorY + 6, 0),
		theme.WallUpperColor,
		nil,
		false,
		true,
		true
	)
	add("PalacePlinthTrim", Vector3.new(7, 1.6, len), at(3.5, floorY + 12.8, 0), gold)
	add(
		"PalaceCornice",
		Vector3.new(36, 4, len),
		CFrame.new(wallX, 44, midZ),
		ivory,
		nil,
		false,
		true
	)
	add(
		"PalaceGoldTrim",
		Vector3.new(40, 3, len),
		CFrame.new(wallX, 47.5, midZ),
		gold,
		nil,
		false,
		true
	)
	add("PalaceBalustradeRail", Vector3.new(1.8, 1.4, len), at(2.6, 54.4, 0), gold)
	add(
		"PalaceWallUpper",
		Vector3.new(28, 48, len),
		at(-54, 70, 0),
		PALACE.Upper,
		nil,
		false,
		true,
		true
	)
	add("PalaceUpperTrim", Vector3.new(31, 3, len), at(-54, 95.5, 0), gold, nil, false, true)
	for i = -11, 11 do
		local dz = i * 12.5
		if math.abs(dz) > 40 then
			add(
				"PalaceDentil",
				Vector3.new(3, 3.4, 4),
				at(1.6, 40.2, dz + 6.25 * math.sign(-dz)),
				gold
			)
			add("PalaceBaluster", Vector3.new(1.4, 4.8, 1.8), at(2.6, 51.4, dz), ivory)
		end
	end

	-- 2. PILASTERS with gold bases, capitals & glowing rose lamps on the balustrade
	for _, s in { -1, 1 } do
		for _, off in { 75, 112.5, 144 } do
			local dz = s * off
			add("PalacePilasterBase", Vector3.new(9, 5, 10), at(4.5, -20, dz), gold)
			column("PalacePilaster", 3.5, 8, dz, 52, 7, ivory, true)
			column("PalacePilasterRing", 3.5, 28, dz, 1.8, 8, gold)
			add("PalacePilasterCapital", Vector3.new(8, 3.6, 9.5), at(4, 35.6, dz), gold)
			add("PalacePilasterAbacus", Vector3.new(9, 2.4, 11), at(4.5, 38.6, dz), ivory)
			add("PalaceLampBase", Vector3.new(4, 3, 4), at(2.4, 56.4, dz), gold)
			ball("PalaceLamp", 2.4, 60, dz, 5, PALACE.GlowPink, true)
		end
	end

	-- 3. STAINED-GLASS WINDOWS (sunset gradient) with flower balconies
	local glass = { PALACE.GlowPink, PALACE.GlowLilac, PALACE.GlowAzure, PALACE.GlowCyan }
	for _, dz in { -128.75, -56.5, 56.5, 128.75 } do
		arch("PalaceWindowFrame", 0.5, -16, 14, dz, 24, gold)
		arch("PalaceWindowInset", 1, -16, 14, dz, 20, PALACE.Deep)
		for i, color in glass do
			local y = -10.5 + (i - 1) * 7
			add("PalaceGlass", Vector3.new(1.2, 6.2, 15), at(1.5, y, dz), color, nil, true)
		end
		disc("PalaceGlassRose", 1.4, 15, dz, 16, PALACE.GlowCyan, true)
		add("PalaceMullion", Vector3.new(1.2, 28, 1.3), at(1.9, 0, dz), gold)
		disc("PalaceRoseHub", 1.9, 15, dz, 11, PALACE.Royal)
		star(2.3, 15, dz, 6, gold)
		disc("PalaceMedallionGold", 0.6, 33, dz, 10, gold)
		disc("PalaceMedallionBlue", 1, 33, dz, 8, PALACE.Royal)
		star(1.5, 33, dz, 3.8, gold)
		add("PalaceBalcony", Vector3.new(8, 2.6, 27), at(4, -17.4, dz), ivory, nil, false, true)
		add("PalaceBalconyTrim", Vector3.new(8.8, 1.2, 28), at(4.4, -19.3, dz), gold)
		for i = -2, 2 do
			local color = if i % 2 == 0 then PALACE.Pink else PALACE.Blush
			ball("PalaceFlowers", 5.6, -14.8, dz + i * 5.2, 5, color)
		end
	end

	-- 4. WATERFALL NICHES pouring into gold-rimmed fountains
	for _, dz in { -93.75, 93.75 } do
		arch("PalaceNicheFrame", 0.5, -24, 18, dz, 25, gold)
		arch("PalaceNiche", 1, -24, 18, dz, 21, PALACE.Royal)
		add("PalaceWaterfall", Vector3.new(1.6, 42, 12), at(2, -5, dz), PALACE.Water)
		for i, off in { -4.4, -1.2, 2.2, 5 } do
			local h = if i % 2 == 0 then 42 else 36
			add(
				"PalaceWaterStreak",
				Vector3.new(1.2, h, 0.9),
				at(2.5, 16 - h * 0.5, dz + off),
				PALACE.White,
				nil,
				true
			)
		end
		disc("PalaceSpout", 2.4, 18, dz, 15, gold)
		disc("PalaceSpoutInner", 3, 18, dz, 11.5, PALACE.Deep)
		star(3.5, 18, dz, 6.4, gold)
		column("PalaceBasin", 5, -30, dz, 12, 27, ivory, true)
		column("PalaceBasinRim", 5, -24.4, dz, 2, 29, gold)
		column("PalaceBasinWater", 5, -23.6, dz, 1.6, 25.5, PALACE.Water)
		for i = -1, 1 do
			ball("PalaceFoam", 4.5, -23, dz + i * 4.6, 6 - math.abs(i) * 1.4, PALACE.White)
		end
	end

	-- 5. BLOSSOM GARLANDS draped over the gold cornice
	for _, dz in { -128.75, -93.75, -57.5, 57.5, 93.75, 128.75 } do
		for i = -2, 2 do
			local y = 48 + i * i * 1.35
			local color = if i % 2 == 0 then PALACE.Blush else PALACE.Pink
			ball("PalaceGarland", 4.4, y, dz + i * 6, 4.6, color)
		end
	end

	-- 6. GRAND PAVILION: pediment, rose window, royal doors & stairs
	add("PavilionBody", Vector3.new(10, 88, 76), at(5, 8, 0), ivory, nil, false, true, true)
	add("PavilionFrieze", Vector3.new(14, 3.4, 82), at(6, 51.4, 0), gold, nil, false, true)
	for _, s in { -1, 1 } do
		local turn = if s > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.new()
		for _, layer in
			{
				{ D = 5, T = 12, H = 25, W = 43, Color = gold },
				{ D = 6, T = 12.6, H = 20, W = 36, Color = ivory },
			}
		do
			makeWedge({
				Name = "PavilionPediment",
				Size = Vector3.new(layer.T, layer.H, layer.W),
				CFrame = at(layer.D, 53 + layer.H * 0.5, s * layer.W * 0.5) * turn,
				Color = layer.Color,
				Material = Enum.Material.SmoothPlastic,
				CastShadow = true,
				Parent = model,
			})
		end
		local cz = s * 38
		add("PavilionColumnBase", Vector3.new(11, 7, 11), at(10, -32.5, cz), gold)
		column("PavilionColumn", 10, 7, cz, 73, 8.5, ivory, true)
		column("PavilionColumnRing", 10, -16, cz, 2, 9.6, gold)
		add("PavilionColumnCapital", Vector3.new(11, 6, 11), at(10, 46.6, cz), gold)

		local bz = s * 28.6
		add("PalaceBannerRod", Vector3.new(1.8, 1.4, 11), at(11.4, 41, bz), gold)
		add("PalaceBanner", Vector3.new(0.9, 38, 8), at(11.2, 21.6, bz), PALACE.Pink)
		add(
			"PalaceBannerTail",
			Vector3.new(0.9, 5.65, 5.65),
			at(11.2, 2.6, bz) * CFrame.Angles(math.pi * 0.25, 0, 0),
			PALACE.Pink
		)
		add("PalaceBannerStripe", Vector3.new(1, 38, 1), at(11.4, 21.6, bz), PALACE.Blush)
		star(11.8, 26, bz, 5, gold)
	end
	disc("PavilionMedallion", 12.4, 61.5, 0, 14, PALACE.Royal)
	-- Winged-royal crown emblem in the pediment
	add("PavilionCrown", Vector3.new(1.2, 2, 8), at(13.2, 58.8, 0), gold)
	for i = -1, 1 do
		local cf = at(13.1, 60.6 + (1 - math.abs(i)) * 0.8, i * 2.8)
			* CFrame.Angles(math.pi * 0.25, 0, 0)
		add("PavilionCrown", Vector3.new(1.2, 2.9, 2.9), cf, gold)
		ball(
			"PavilionCrownGem",
			13.2,
			63.4 + (1 - math.abs(i)) * 0.9,
			i * 2.8,
			1.6,
			PALACE.GlowPink,
			true
		)
	end

	arch("PavilionArchFrame", 10.2, floorY, 14, 0, 46, gold)
	arch("PavilionArchInset", 10.8, floorY, 14, 0, 41, PALACE.Deep)
	disc("RoseWindowRim", 11.2, 14, 0, 37, gold)
	disc("RoseWindowField", 11.6, 14, 0, 34, PALACE.Royal)
	for k = 0, 7 do
		local a = k * math.pi * 0.25
		local color = glass[k % 4 + 1]
		disc("RoseWindowPetal", 12, 14 + math.cos(a) * 11.2, math.sin(a) * 11.2, 7.8, color, true)
	end
	for k = 0, 3 do
		local cf = at(12, 14, 0) * CFrame.Angles((k + 0.5) * math.pi * 0.25, 0, 0)
		add("RoseWindowSpoke", Vector3.new(1, 34, 1), cf, gold)
	end
	disc("RoseWindowHub", 12.4, 14, 0, 12, gold)
	disc("RoseWindowCore", 12.8, 14, 0, 9.4, PALACE.GlowPink, true)
	star(13.2, 14, 0, 5, PALACE.White, true)
	add("PavilionDoorFrame", Vector3.new(1.4, 24, 31), at(11.4, -18, 0), gold)
	for _, s in { -1, 1 } do
		add("PavilionDoor", Vector3.new(1.4, 21, 13), at(12, -18.5, s * 6.9), PALACE.Azure)
		add("PavilionDoorPanel", Vector3.new(1.4, 15, 8), at(12.5, -18.5, s * 6.9), PALACE.Royal)
		ball("PavilionDoorKnob", 13.2, -19, s * 1.6, 1.8, gold)
	end
	for k = 0, 3 do
		local depth = 24 - k * 5
		local size = Vector3.new(depth, 2, 60 - k * 6)
		add(
			"PavilionStair",
			size,
			at(10 + depth * 0.5, floorY + 1 + k * 2, 0),
			if k % 2 == 0 then ivory else theme.WallUpperColor
		)
	end

	-- 7. UPPER ARCADE + FAIRY-TALE TOWERS with onion domes
	for _, s in { -1, 1 } do
		for _, off in { 56, 92, 114 } do
			arch("PalaceArcadeFrame", -39.5, 58, 78, s * off, 14, gold)
			arch("PalaceArcadeInset", -39, 58, 78, s * off, 11, PALACE.Royal)
			arch("PalaceArcadeGlow", -38.5, 60, 77, s * off, 5, PALACE.GlowCyan)
		end
	end
	local function tower(dz: number, d: number, dia: number, topY: number, domeColor: Color3)
		column("TowerShaft", d, (46 + topY) * 0.5, dz, topY - 46, dia, ivory, true)
		column("TowerRing", d, topY - 14, dz, 2.2, dia + 1.6, gold)
		column("TowerCrown", d, topY, dz, 3.4, dia + 4, gold, true)
		add(
			"TowerWindow",
			Vector3.new(1.4, 9, dia * 0.26),
			at(d + dia * 0.5, topY - 24, dz),
			PALACE.GlowCyan,
			nil,
			true
		)
		ball("TowerDome", d, topY + dia * 0.42, dz, dia * 1.16, domeColor)
		ball("TowerDomeNeck", d, topY + dia * 0.98, dz, dia * 0.52, domeColor)
		column("TowerSpire", d, topY + dia * 1.45, dz, dia * 0.8, 1.3, gold)
		ball("TowerOrb", d, topY + dia * 1.28, dz, dia * 0.2, gold)
	end
	for _, s in { -1, 1 } do
		tower(s * 135, -44, 25, 116, PALACE.Royal)
		tower(s * 74, -42, 17, 106, PALACE.Pink)
	end

	-- 8. CENTRAL ROTUNDA: colonnaded drum, gold-ribbed royal dome, lantern & star
	local rd = -46
	column("RotundaDrum", rd, 88, 0, 56, 58, ivory, true)
	column("RotundaBaseRing", rd, 88, 0, 3, 62, gold)
	column("RotundaCrownRing", rd, 117, 0, 5, 64, gold, true)
	for k = -3, 3 do
		local a = k * math.pi / 7.2
		column(
			"RotundaColumn",
			rd + math.cos(a) * 29.5,
			102,
			math.sin(a) * 29.5,
			26,
			3.4,
			PALACE.White
		)
	end
	for k = -3, 2 do
		local a = (k + 0.5) * math.pi / 7.2
		local cf = at(rd + math.cos(a) * 28.6, 102, math.sin(a) * 28.6)
			* CFrame.Angles(0, sideSign * a, 0)
		add("RotundaWindow", Vector3.new(1.4, 18, 6), cf, PALACE.GlowCyan, nil, true)
	end
	add(
		"RotundaDome",
		Vector3.new(60, 60, 60),
		at(rd, 119, 0),
		PALACE.Royal,
		Enum.PartType.Ball,
		false,
		true
	)
	for k = 0, 3 do
		local cf = at(rd, 119, 0) * CFrame.Angles(0, k * math.pi * 0.25 + math.pi / 8, 0)
		add("RotundaDomeRib", Vector3.new(1.6, 61.4, 61.4), cf, gold, Enum.PartType.Cylinder)
	end
	column("RotundaLantern", rd, 152, 0, 9, 9, ivory)
	column("RotundaLanternRing", rd, 156.5, 0, 1.8, 11.5, gold)
	ball("RotundaLanternDome", rd, 158.5, 0, 10, PALACE.Pink)
	column("RotundaSpire", rd, 169, 0, 14, 1.6, gold)
	star(rd, 178, 0, 8, gold, true)

	-- 9. LUSH SAKURA TREES on the palace terrace
	for _, s in { -1, 1 } do
		for i, off in { 43, 75, 103 } do
			local dz, d = s * off, -17
			local k = if i == 2 then 0.85 else 1.05
			column("SakuraTrunk", d, 49 + 6 * k, dz, 13 * k, 3 * k, PALACE.Trunk)
			ball("SakuraCrown", d, 49 + 17 * k, dz, 13 * k, PALACE.Blush)
			ball("SakuraCrown", d + 3 * k, 49 + 13.5 * k, dz - 6 * k, 10 * k, PALACE.Pink)
			ball("SakuraCrown", d + 2 * k, 49 + 14 * k, dz + 6.4 * k, 10.5 * k, PALACE.Blush)
			ball("SakuraCrown", d + 5 * k, 49 + 15 * k, dz + 0.5, 9 * k, PALACE.Pink)
		end
		-- Soft clouds hugging the plinth so the palace reads as floating in the sky
		for _, off in { 58, 116, 135 } do
			local dz = s * off
			ball("PalaceCloud", 13, floorY + 3, dz, 17, PALACE.White)
			ball("PalaceCloud", 15, floorY + 2, dz - s * 9, 12, PALACE.White)
			ball("PalaceCloud", 14, floorY + 2, dz + s * 8, 11, PALACE.White)
		end
	end

	model.Parent = parent
end

-- Builds the Grounded World Floor (Y = -36) + Iconic Flanking Corridor Scenery for each 640-stud Biome!
local function buildBiomeEnvironment(
	parent: Instance,
	theme: BiomeTheme,
	slotIdx: number,
	zStart: number,
	zEnd: number
)
	local len = math.abs(zStart - zEnd)
	local midZ = (zStart + zEnd) * 0.5
	local midX = getSpineXY(midZ)

	-- 1. Continuous Grounded World Floor (Y = -36) + Center Themed River / Canal (Zero Floating Water!)
	makePart({
		Name = string.format("B%02d_%s_GroundFloor", slotIdx, theme.Id),
		Size = Vector3.new(1100, 6, len + 8),
		CFrame = CFrame.new(midX, WORLD_FLOOR_Y - 3, midZ),
		Color = theme.FloorColor,
		Material = theme.FloorMaterial,
		StudsAll = theme.FloorMaterial == Enum.Material.Grass,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	makePart({
		Name = string.format("B%02d_%s_GroundRiver", slotIdx, theme.Id),
		Size = Vector3.new(125, 1.4, len + 4),
		CFrame = CFrame.new(midX, WORLD_FLOOR_Y + 0.5, midZ),
		Color = theme.RiverColor,
		Material = if theme.RiverNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})

	-- Biome Entrance Floating Banner Arch so players immediately feel the theme change!
	local entryX, entryY = getSpineXY(zStart - 16)
	local bannerPart = makePart({
		Name = string.format("B%02d_%s_Banner", slotIdx, theme.Id),
		Size = Vector3.new(86, 2.4, 2.4),
		CFrame = CFrame.new(entryX, entryY + 28, zStart - 16),
		Color = theme.AccentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	createFloatingSign(
		bannerPart,
		Vector3.new(0, 5.2, 0),
		string.upper(theme.Name),
		string.format("BIOME %d / 10 · KEEP RUNNING FOR HIGHER PORTALS!", slotIdx),
		theme.AccentColor
	)

	-- 2. Iconic Flanking Corridor Walls & Theme Details (Images 1, 3 & 4!)
	local innerWallDist = 148
	local outerWallDist = 186
	local overhangTeeth = { 6, 11, 5, 13, 8, 4, 10 }

	if theme.Style == "PalaceCorridor" then
		-- IMAGE 4: MYTHICAL PARADISE — Celestial Palace facades on both sides of the corridor (M12-07)!
		for _, sideSign in { -1, 1 } do
			addCelestialPalaceWall(
				parent,
				theme,
				sideSign,
				midX + sideSign * innerWallDist,
				midZ,
				len
			)
		end
	elseif theme.Style == "NuclearCity" then
		-- IMAGE 3: NUCLEAR WASTELAND — Towering Ruined Industrial City Buildings with Glowing Radioactive-Green Windows!
		for _, sideSign in { -1, 1 } do
			local bldgCount = 6
			local step = len / bldgCount
			for b = 0, bldgCount - 1 do
				local bz = zStart - (b + 0.5) * step
				local bH = 82 + ((b * 23) % 44)
				local bx = midX + sideSign * (innerWallDist + (b % 2) * 14)
				local faceX = bx - sideSign * 21
				makePart({
					Name = "NukeBuilding",
					Size = Vector3.new(40, bH, step - 10),
					CFrame = CFrame.new(bx, WORLD_FLOOR_Y + bH * 0.5, bz),
					Color = if b % 2 == 0 then theme.WallMainColor else theme.WallUpperColor,
					Material = Enum.Material.Concrete,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
				-- Iconic Image 3 bright glowing radioactive-green window clusters!
				for row = 0, 2 do
					local wy = WORLD_FLOOR_Y + 26 + row * 22
					if wy < WORLD_FLOOR_Y + bH - 8 then
						makePart({
							Name = "RadioactiveWindow",
							Size = Vector3.new(2.0, 9.5, step * 0.58),
							CFrame = CFrame.new(faceX, wy, bz),
							Color = theme.OverhangColor,
							Material = Enum.Material.Neon,
							CanCollide = false,
							CanQuery = false,
							CastShadow = false,
							Parent = parent,
						})
					end
				end
				-- Glowing green toxic waste barrel cluster upright on the shoulder
				makePart({
					Name = "ToxicBarrel",
					Size = Vector3.new(9, 7, 7),
					CFrame = CFrame.new(
						midX + sideSign * (innerWallDist - 26),
						WORLD_FLOOR_Y + 4.5,
						bz
					) * CFrame.Angles(0, 0, math.rad(90)),
					Color = theme.OverhangColor,
					Material = Enum.Material.Neon,
					Shape = Enum.PartType.Cylinder,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = parent,
				})
			end
		end
		-- Overhead industrial steel gantry truss spanning the wasteland road (Image 3 bridge!)
		for _, zOff in { 0.3, 0.7 } do
			local tz = zStart - len * zOff
			local tx = getSpineXY(tz)
			makePart({
				Name = "NukeTrussBridge",
				Size = Vector3.new(innerWallDist * 2, 4.5, 8),
				CFrame = CFrame.new(tx, HIGHWAY_Y + 34, tz),
				Color = Color3.fromRGB(52, 58, 64),
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "NukeTrussTrim",
				Size = Vector3.new(innerWallDist * 2, 1.2, 8.6),
				CFrame = CFrame.new(tx, HIGHWAY_Y + 36.8, tz),
				Color = SHARED_COLORS.SlideYellow,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	elseif theme.Style == "HarborDocks" then
		-- PHANTOM HARBOR: Weathered Dark Timber Dock Warehouses, Pirate Masts & Spectral-Green Lanterns!
		for _, sideSign in { -1, 1 } do
			local dockCount = 6
			local step = len / dockCount
			for b = 0, dockCount - 1 do
				local bz = zStart - (b + 0.5) * step
				local bx = midX + sideSign * innerWallDist
				makePart({
					Name = "HarborWarehouse",
					Size = Vector3.new(36, 72, step - 16),
					CFrame = CFrame.new(bx, WORLD_FLOOR_Y + 36, bz),
					Color = if b % 2 == 0 then theme.WallMainColor else theme.WallUpperColor,
					Material = Enum.Material.WoodPlanks,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
				-- Tall leaning ship mast + tattered spectral sail & glowing green harbor lantern!
				local mastX = bx - sideSign * 26
				makePart({
					Name = "ShipMast",
					Size = Vector3.new(2.8, 96, 2.8),
					CFrame = CFrame.new(mastX, WORLD_FLOOR_Y + 48, bz)
						* CFrame.Angles(0, 0, math.rad(sideSign * -6)),
					Color = theme.TreeTrunkColor,
					Material = Enum.Material.Wood,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
				makePart({
					Name = "GhostLantern",
					Size = Vector3.new(6, 7, 6),
					CFrame = CFrame.new(mastX - sideSign * 4, HIGHWAY_Y + 18, bz),
					Color = theme.OverhangColor,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = parent,
				})
			end
		end
	elseif theme.Style == "UnderwaterTrench" then
		-- DEEP WATERS: Abyssal Ocean Trench Walls, Giant Swaying Kelp Stalks, Glowing Coral & Pearls!
		for _, sideSign in { -1, 1 } do
			local wx = midX + sideSign * innerWallDist
			makePart({
				Name = "OceanTrenchWall",
				Size = Vector3.new(36, 94, len),
				CFrame = CFrame.new(wx, WORLD_FLOOR_Y + 47, midZ),
				Color = theme.WallMainColor,
				StudsAll = true,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			for k = 0, 8 do
				local kz = zStart - (k + 0.5) * (len / 9)
				local kelpX = wx - sideSign * 24
				makePart({
					Name = "GiantKelp",
					Size = Vector3.new(4.5, 86, 4.5),
					CFrame = CFrame.new(kelpX, WORLD_FLOOR_Y + 43, kz)
						* CFrame.Angles(0, 0, math.rad(if k % 2 == 0 then 6 else -6)),
					Color = theme.TreeTrunkColor,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
				makePart({
					Name = "GlowingCoral",
					Size = Vector3.new(12, 10, 12),
					CFrame = CFrame.new(kelpX, WORLD_FLOOR_Y + 6, kz + 14),
					Color = if k % 2 == 0 then theme.TreeLeafColor else theme.OverhangColor,
					Material = Enum.Material.Neon,
					Shape = Enum.PartType.Ball,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = parent,
				})
			end
		end
	elseif theme.Style == "RuinsColumns" then
		-- ANCIENT RUINS: Mossy Terraced Temple Walls, Towering Fluted Columns & Glowing Rune Tablets!
		for _, sideSign in { -1, 1 } do
			local wx = midX + sideSign * innerWallDist
			makePart({
				Name = "RuinsTerrace",
				Size = Vector3.new(34, 72, len),
				CFrame = CFrame.new(wx, WORLD_FLOOR_Y + 36, midZ),
				Color = theme.WallMainColor,
				Material = Enum.Material.Sandstone,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			for c = 0, 7 do
				local cz = zStart - (c + 0.5) * (len / 8)
				local colH = if c % 3 == 0 then 58 else 88
				makePart({
					Name = "RuinsColumn",
					Size = Vector3.new(11, colH, 11),
					CFrame = CFrame.new(wx - sideSign * 22, WORLD_FLOOR_Y + colH * 0.5, cz)
						* CFrame.Angles(0, 0, math.rad(if c % 3 == 0 then sideSign * 9 else 0)),
					Color = theme.WallUpperColor,
					Material = Enum.Material.Sandstone,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
				if c % 2 == 0 then
					makePart({
						Name = "RuneTablet",
						Size = Vector3.new(2.2, 14, 9),
						CFrame = CFrame.new(wx - sideSign * 18, HIGHWAY_Y + 6, cz),
						Color = theme.WallRunStripe,
						Material = Enum.Material.Neon,
						CanCollide = false,
						CanQuery = false,
						CastShadow = false,
						Parent = parent,
					})
				end
			end
		end
	else
		-- IMAGE 1 SIGNATURE STYLE ("TerracedCanyon"):
		-- Prehistoric Forest, Winter, Hell, Shadow Realm, Harvest Fields!
		-- 2-tier studded canyon cliffs with iconic STAGGERED HANGING BLOCKY OVERHANGS + multi-tier ledge trees/spires!
		for _, sideSign in { -1, 1 } do
			local tiers = {
				{ X = midX + sideSign * innerWallDist, H = 74, W = 34, Col = theme.WallMainColor },
				{
					X = midX + sideSign * outerWallDist,
					H = 112,
					W = 36,
					Col = theme.WallUpperColor,
				},
			}
			for tIdx, tier in tiers do
				local topY = WORLD_FLOOR_Y + tier.H
				makePart({
					Name = string.format("CanyonCliff_%d", tIdx),
					Size = Vector3.new(tier.W, tier.H, len),
					CFrame = CFrame.new(tier.X, WORLD_FLOOR_Y + tier.H * 0.5, midZ),
					Color = tier.Col,
					StudsAll = true,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
				-- Top turf / snow / lava / autumn cap
				makePart({
					Name = string.format("CanyonCap_%d", tIdx),
					Size = Vector3.new(tier.W + 2.4, 5, len),
					CFrame = CFrame.new(tier.X, topY + 2.5, midZ),
					Color = theme.OverhangColor,
					Material = if theme.OverhangNeon
						then Enum.Material.Neon
						else Enum.Material.SmoothPlastic,
					StudsAll = not theme.OverhangNeon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = not theme.OverhangNeon,
					Parent = parent,
				})
				-- Iconic Image 1 staggered dripping/hanging blocky overhangs along the inner cliff face!
				local faceX = tier.X - sideSign * (tier.W * 0.5 + 0.8)
				local toothCount = 12
				local toothLen = len / toothCount
				for i = 0, toothCount - 1 do
					local dropH = overhangTeeth[(i + tIdx + slotIdx) % #overhangTeeth + 1]
					makePart({
						Name = "HangingOverhang",
						Size = Vector3.new(1.6, dropH, toothLen - 1.2),
						CFrame = CFrame.new(
							faceX,
							topY - dropH * 0.5 + 0.4,
							zStart - (i + 0.5) * toothLen
						),
						Color = theme.OverhangColor,
						Material = if theme.OverhangNeon
							then Enum.Material.Neon
							else Enum.Material.SmoothPlastic,
						StudsAll = not theme.OverhangNeon,
						CanCollide = false,
						CanQuery = false,
						CastShadow = not theme.OverhangNeon,
						Parent = parent,
					})
				end

				-- Theme-accurate props perched right along BOTH lower & upper cliff ledges!
				local propCount = if tIdx == 1 then 5 else 4
				for p = 0, propCount - 1 do
					local pz = zStart - (p + 0.5) * (len / propCount)
					local px = tier.X - sideSign * 4
					if theme.Id == "Hell" or theme.Id == "ShadowRealm" then
						-- Jagged obsidian / shadow crystal spire on the cliff ledge
						makePart({
							Name = "LedgeSpire",
							Size = Vector3.new(9, 28, 9),
							CFrame = CFrame.new(px, topY + 16, pz)
								* CFrame.Angles(0, math.rad(35), math.rad(sideSign * -8)),
							Color = theme.TreeLeafColor,
							Material = Enum.Material.Neon,
							CanCollide = false,
							CanQuery = false,
							CastShadow = false,
							Parent = parent,
						})
					else
						addBlockyTree(
							parent,
							Vector3.new(px, topY + 5, pz),
							theme.TreeTrunkColor,
							theme.TreeLeafColor,
							if tIdx == 1 then 1.55 else 1.85
						)
						-- Bonus glowing Jack-o'-Lantern pumpkin for Harvest Fields!
						if theme.Id == "HarvestFields" and tIdx == 1 and p % 2 == 0 then
							makePart({
								Name = "HarvestPumpkin",
								Size = Vector3.new(7, 6.5, 7),
								CFrame = CFrame.new(px - sideSign * 8, topY + 8, pz + 16),
								Color = Color3.fromRGB(255, 134, 24),
								Material = Enum.Material.Neon,
								Shape = Enum.PartType.Ball,
								CanCollide = false,
								CanQuery = false,
								CastShadow = false,
								Parent = parent,
							})
						end
					end
				end
			end
		end
	end
end

local function buildHubPlaza(
	parent: Instance,
	name: string,
	centerX: number,
	centerY: number,
	centerZ: number,
	width: number,
	length: number,
	theme: BiomeTheme
)
	addFlushSegment(
		parent,
		name,
		Vector3.new(centerX, centerY, centerZ + length * 0.5),
		Vector3.new(centerX, centerY, centerZ - length * 0.5),
		width,
		theme.DeckColor,
		theme.DeckMaterial,
		theme.BaseColor,
		theme.NeonRailColor,
		0
	)
end

local function buildTieredExtractionPortal(
	extFolder: Folder,
	trackFolder: Folder,
	spec: PortalTierSpec,
	theme: BiomeTheme,
	nextTheme: BiomeTheme?
)
	local zGate = START_Z - spec.DistanceStuds
	local gateX, gateY = getSpineXY(zGate)

	local pModel = Instance.new("Model")
	pModel.Name = spec.Name
	pModel:SetAttribute("PortalTier", spec.Tier)
	pModel:SetAttribute("BiomeName", theme.Name)
	pModel:SetAttribute("QualityMultiplier", spec.QualityMultiplier)
	pModel:SetAttribute("RarityBoost", spec.RarityBoost)
	pModel:SetAttribute("TrackDistanceStuds", spec.DistanceStuds)
	pModel.Parent = extFolder

	local portalCenter: Vector3
	local portalYawDeg: number
	local portalWidth: number
	local portalHeight = 16

	if spec.Side == "Center" then
		portalWidth = 48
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
			theme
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
			58,
			theme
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
			Color = theme.DeckColor,
			Material = theme.DeckMaterial,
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
				Color = SHARED_COLORS.CloudStone,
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
		local nextNote = if nextTheme
			then "NEXT BIOME: " .. string.upper(nextTheme.Name) .. "!"
			else "GRAND FINALE!"
		createFloatingSign(
			milestoneBar,
			Vector3.new(0, 6.0, 0),
			string.format(
				"<< %s (%s) >>",
				spec.Label,
				spec.Side == "East" and "PULL RIGHT" or "PULL LEFT"
			),
			nextNote .. " · " .. spec.Subtitle,
			spec.Color
		)
	end

	-- [M12-06] High-Detail Sci-Fi Stargate Extraction Portal (tiered plinths, armored wings, inner glow & crown crystal!)
	local portalCf = CFrame.new(portalCenter) * CFrame.Angles(0, math.rad(portalYawDeg), 0)
	local stargateDark = Color3.fromRGB(30, 36, 48)
	for _, sx in { -1, 1 } do
		local px = sx * (portalWidth * 0.5 + 2.0)
		-- Stepped heavy pedestal plinth
		makePart({
			Name = if sx < 0 then "PlinthL" else "PlinthR",
			Size = Vector3.new(6.2, 2.2, 6.2),
			CFrame = portalCf * CFrame.new(px, 1.1, 0),
			Color = stargateDark,
			Material = Enum.Material.DiamondPlate,
			Parent = pModel,
		})
		-- Armored main pillar
		makePart({
			Name = if sx < 0 then "PillarL" else "PillarR",
			Size = Vector3.new(4.0, portalHeight + 2.0, 4.4),
			CFrame = portalCf * CFrame.new(px, (portalHeight + 2.0) * 0.5, 0),
			Color = SHARED_COLORS.CloudStone,
			Material = Enum.Material.Metal,
			Parent = pModel,
		})
		-- Glowing inner energy conduit strip
		makePart({
			Name = if sx < 0 then "EnergyStripL" else "EnergyStripR",
			Size = Vector3.new(0.8, portalHeight, 1.4),
			CFrame = portalCf * CFrame.new(sx * (portalWidth * 0.5 + 0.1), portalHeight * 0.5, 0),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = pModel,
		})
		-- Swept outer armored wing buttress (WedgePart!)
		makeWedge({
			Name = if sx < 0 then "PortalWingL" else "PortalWingR",
			Size = Vector3.new(2.2, portalHeight * 0.72, 5.2),
			CFrame = portalCf
				* CFrame.new(sx * (portalWidth * 0.5 + 6.4), portalHeight * 0.36, 0)
				* CFrame.Angles(0, if sx > 0 then -math.pi * 0.5 else math.pi * 0.5, 0),
			Color = stargateDark,
			Material = Enum.Material.Metal,
			Parent = pModel,
		})
		-- Top tower beacon spire
		makePart({
			Name = if sx < 0 then "SpireOrbL" else "SpireOrbR",
			Size = Vector3.new(2.8, 2.8, 2.8),
			CFrame = portalCf * CFrame.new(px, portalHeight + 4.2, 0),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = pModel,
		})
	end

	-- Multi-tiered Stargate Crown Arch + Floating Center Energy Diamond
	makePart({
		Name = "TopArchBase",
		Size = Vector3.new(portalWidth + 9.2, 2.8, 5.2),
		CFrame = portalCf * CFrame.new(0, portalHeight + 1.4, 0),
		Color = stargateDark,
		Material = Enum.Material.DiamondPlate,
		Parent = pModel,
	})
	makePart({
		Name = "TopArch",
		Size = Vector3.new(portalWidth + 7.2, 1.8, 5.6),
		CFrame = portalCf * CFrame.new(0, portalHeight + 3.2, 0),
		Color = spec.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = pModel,
	})
	makePart({
		Name = "CrownCrystal",
		Size = Vector3.new(4.2, 4.2, 4.2),
		CFrame = portalCf
			* CFrame.new(0, portalHeight + 6.4, 0)
			* CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = spec.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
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
	curtain:SetAttribute("BiomeName", theme.Name)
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
		Color = SHARED_COLORS.NoCampTint,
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

-- Fisher-Yates shuffle returning all 10 biomes in a fresh randomized order!
local function getShuffledBiomes(seed: number?): { BiomeTheme }
	local list = table.clone(BIOME_THEMES)
	local rng = Random.new(seed or os.time())
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

local EscapeTrackWorldBuilder = {}

function EscapeTrackWorldBuilder.Build(worldRoot: Folder, randomSeed: number?)
	for _, oldName in { "EscapeTrack", "TrackWaypoints", "ExtractionZone" } do
		local old = worldRoot:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	local trackFolder = Instance.new("Folder")
	trackFolder.Name = "EscapeTrack"
	trackFolder:SetAttribute("TrackTotalLengthStuds", TOTAL_LENGTH)
	trackFolder:SetAttribute("GateIntervalStuds", ZONE_LEN)
	trackFolder:SetAttribute("BiomeLengthStuds", BIOME_LEN)
	trackFolder:SetAttribute("WaypointCount", WAYPOINT_COUNT)
	trackFolder.Parent = worldRoot

	local waypointsFolder = Instance.new("Folder")
	waypointsFolder.Name = "TrackWaypoints"
	waypointsFolder.Parent = worldRoot

	local extFolder = Instance.new("Folder")
	extFolder.Name = "ExtractionZone"
	extFolder.Parent = worldRoot

	local biomes = getShuffledBiomes(randomSeed)
	local firstTheme = biomes[1]

	-- 0. Drop-In Ramp & Entry Courtyard styled to Biome #1!
	addFlushSegment(
		trackFolder,
		"DropInRamp",
		Vector3.new(0, 95, START_Z),
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN),
		24,
		firstTheme.AltDeckColor,
		firstTheme.AltDeckMaterial,
		nil,
		firstTheme.NeonRailColor,
		0
	)
	local dropCf = CFrame.lookAt(
		(Vector3.new(0, 95, START_Z) + Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)) * 0.5,
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)
	)
	addBoostAtCF(trackFolder, dropCf * CFrame.new(0, 0.10, 0), 82, 10)

	buildHubPlaza(trackFolder, "EntryLaunchPlaza", 0, HIGHWAY_Y, -232, 72, 38, firstTheme)
	addBoostAtCF(trackFolder, CFrame.new(0, HIGHWAY_Y, -236), 22, 12)

	-- 1. Build ALL 10 Randomized Biomes — EACH WITH ITS OWN BESPOKE TRACK LAYOUT & SET PIECES (M11-09)!
	type SlotProfile = { ThemeId: string, ZRunA: number, ZRunB: number }
	local slotProfiles: { SlotProfile } = {}
	local wallRunCenters: { { Z: number, Side: number } } = {}
	local slideCenters: { number } = {}
	local vaultCenters: { number } = {}

	local function getTrackXYForSlot(
		themeId: string,
		zRunA: number,
		zRunB: number,
		z: number
	): (number, number)
		local bx, by = getSpineXY(z)
		local u = math.clamp((zRunA - z) / math.max(1, zRunA - zRunB), 0, 1)
		local dx, dy = getBiomeSpineDelta(themeId, u)
		return bx + dx, by + dy
	end

	local function getTrackCFForSlot(
		themeId: string,
		zRunA: number,
		zRunB: number,
		z: number
	): CFrame
		local x0, y0 = getTrackXYForSlot(themeId, zRunA, zRunB, z)
		local x1, y1 = getTrackXYForSlot(themeId, zRunA, zRunB, z - 12)
		return CFrame.lookAt(Vector3.new(x0, y0, z), Vector3.new(x1, y1, z - 12))
	end

	for slot = 1, 10 do
		local theme = biomes[slot]
		local zBiomeStart = START_Z - (slot - 1) * BIOME_LEN
		local zBiomeEnd = START_Z - slot * BIOME_LEN

		-- Publish shuffled biome metadata for live HUD readout!
		local c = theme.AccentColor
		trackFolder:SetAttribute(
			"BiomeSlot_" .. tostring(slot),
			string.format(
				"%s|%.0f|%.0f|%d,%d,%d",
				theme.Name,
				zBiomeStart,
				zBiomeEnd,
				math.round(c.R * 255),
				math.round(c.G * 255),
				math.round(c.B * 255)
			)
		)

		local biomeFolder = Instance.new("Folder")
		biomeFolder.Name = string.format("Biome_%02d_%s", slot, theme.Id)

		-- Rich Flanking Canyon/Palace/Nuclear/Harbor Environment + Grounded Y=-36 World Floor!
		buildBiomeEnvironment(biomeFolder, theme, slot, zBiomeStart, zBiomeEnd)

		-- Active drivable ribbon bounds (leave room for Entry Plaza, Mid-Hubs & Gate Plazas)
		local zRunA = if slot == 1 then -252 else (zBiomeStart - 22)
		local zRunB = zBiomeEnd + 22
		local runLen = zRunA - zRunB
		table.insert(slotProfiles, { ThemeId = theme.Id, ZRunA = zRunA, ZRunB = zRunB })

		local function zAt(u: number): number
			return zRunA - u * runLen
		end
		local function spineX(z: number): number
			local x = getTrackXYForSlot(theme.Id, zRunA, zRunB, z)
			return x
		end
		local function spineY(z: number): number
			local _, y = getTrackXYForSlot(theme.Id, zRunA, zRunB, z)
			return y
		end
		local function spineCF(z: number): CFrame
			return getTrackCFForSlot(theme.Id, zRunA, zRunB, z)
		end

		local westOff = makeSplitOffsetFn(zRunA, zRunB, -46)
		local eastOff = makeSplitOffsetFn(zRunA, zRunB, 46)
		local tag = string.format("B%02d_%s", slot, theme.Id)
		local id = theme.Id

		-- [M12-04] Mandatory WallRun Chasms:
		-- Cuts out the main road cleanly directly underneath every WallRun wall so players MUST WallRun!
		-- Wall extends 5 studs onto solid road at both ends + pre-chasm Boost strip for smooth entry!
		local function addSignatureWallRun(
			zMid: number,
			wallLen: number,
			_gapHalf: number,
			sideSign: number,
			laneW: number,
			gaps: { ZGap }
		)
			local compactLen = math.clamp(math.floor(wallLen * 0.64), 50, 74)
			local chasmHalf = math.max(18, math.floor(compactLen * 0.5 - 5))
			table.insert(gaps, { MinZ = zMid - chasmHalf, MaxZ = zMid + chasmHalf })
			table.insert(wallRunCenters, { Z = zMid, Side = sideSign })
			addBoostAtCF(biomeFolder, spineCF(zMid + chasmHalf + 15), 14, math.min(10, laneW - 2))
			addWallRunAtCF(
				biomeFolder,
				spineCF(zMid),
				compactLen,
				26,
				sideSign,
				laneW * 0.5,
				theme.WallRunBody,
				theme.WallRunStripe
			)
		end

		local function addSignatureSlide(zPos: number, laneW: number)
			table.insert(slideCenters, zPos)
			addSlideGateAtCF(biomeFolder, spineCF(zPos), laneW, theme.SlideBarColor)
		end

		local function addSignatureVault(zPos: number, laneW: number)
			table.insert(vaultCenters, zPos)
			addVaultAtCF(biomeFolder, spineCF(zPos), math.max(9, laneW - 1.5), theme.VaultColor)
		end

		-- =====================================================================
		-- 10 COMPLETELY UNIQUE BESPOKE BIOME TRACK ARCHITECTURES (M11-09!)
		-- =====================================================================
		if id == "Winter" then
			-- 1. WINTER: Glacier Roller-Coaster + Double SlideGate Ice Tunnel + Alpine Slalom Floes + Glass Ice Slide!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			addSignatureWallRun(zAt(0.64), 104, 38, -1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_IceCoaster",
				zRunA,
				zRunB,
				30,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				Color3.fromRGB(140, 242, 255),
				nil,
				nil,
				gaps
			)
			-- Double SlideGate Ice Tunnel + Triple Boost Speed Hills
			addBoostAtCF(biomeFolder, spineCF(zAt(0.12)), 26, 9)
			addSignatureSlide(zAt(0.24), laneW)
			addSignatureSlide(zAt(0.36), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.46)), 24, 9)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.88)), 28, 9)
			for _, uArch in { 0.18, 0.42, 0.84 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: 7 Zig-Zagging Alpine Ice Floes
			addSteppingChain(
				biomeFolder,
				tag .. "_WestIceFloes",
				zRunA - 24,
				zRunB + 24,
				7,
				12,
				10.5,
				function(z, idx)
					return getSpineXY(z) + westOff(z) + (if idx % 2 == 0 then -5.5 else 5.5)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					return sy + 2 + (idx % 3) * 3.2
				end,
				theme.AltDeckColor,
				Enum.Material.Ice,
				theme.BaseColor,
				theme.AccentColor
			)
			-- East: High Sweeping Frozen Glass Sky-Slide (+13 studs)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_EastIceGlassSlide",
				zRunA,
				zRunB,
				38,
				10.5,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 13 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(196, 242, 255),
				Enum.Material.Glass,
				nil,
				theme.AccentColor
			)
		elseif id == "PrehistoricForest" then
			-- 2. PREHISTORIC FOREST: Dino Rib-Cage Canyon + Dual Alternating WallRuns + High Canopy Stumps + Sunken Riverbed!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			addSignatureWallRun(zAt(0.42), 86, 30, -1, laneW, gaps)
			addSignatureWallRun(zAt(0.74), 86, 30, 1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_JungleTrail",
				zRunA,
				zRunB,
				28,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				theme.NeonRailColor,
				nil,
				nil,
				gaps
			)
			addSignatureVault(zAt(0.16), laneW)
			addSignatureVault(zAt(0.25), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.57)), 22, 9)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.90)), 26, 9)
			for _, uArch in { 0.12, 0.30, 0.58, 0.88 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: Elevated Canopy Tree-Stump Platforms (+10..+16 studs)
			addSteppingChain(
				biomeFolder,
				tag .. "_WestCanopyHops",
				zRunA - 26,
				zRunB + 26,
				6,
				13,
				11.5,
				function(z, idx)
					return getSpineXY(z) + westOff(z) + (if idx % 2 == 0 then 3.5 else -3.5)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					local heights = { 8, 13, 16, 12, 15, 9 }
					return sy + (heights[idx] or 10)
				end,
				Color3.fromRGB(142, 96, 56),
				Enum.Material.WoodPlanks,
				theme.BaseColor,
				theme.AccentColor
			)
			-- East: Sunken Riverbed Causeway (-5 studs below spine) with 2 Fallen-Log SlideGates!
			addCurvedRibbon(biomeFolder, tag .. "_EastRiverbed", zRunA, zRunB, 42, 11, function(z)
				return getSpineXY(z) + eastOff(z)
			end, function(z)
				local _, sy = getSpineXY(z)
				local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
				return sy - 5.5 * math.sin(u * math.pi)
			end, theme.AltDeckColor, theme.AltDeckMaterial, theme.BaseColor, nil)
			for _, uLog in { 0.34, 0.68 } do
				local lz = zAt(uLog)
				local lx, ly = getSpineXY(lz)
				local dip = -5.5 * math.sin(uLog * math.pi)
				addSlideGateAtCF(
					biomeFolder,
					CFrame.new(lx + eastOff(lz), ly + dip, lz),
					11,
					theme.SlideBarColor
				)
			end
		elseif id == "DeepWaters" then
			-- 3. DEEP WATERS: -9.5 Stud Sunken Coral Trench + Bioluminescent Coral Rings + Bubble Stepping Pearls + Twin Aqua Tubes!
			local laneW = 16.0
			local gaps: { ZGap } = {}
			addSignatureWallRun(zAt(0.56), 106, 40, 1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_CoralTrench",
				zRunA,
				zRunB,
				32,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureSlide(zAt(0.20), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.30)), 26, 10)
			addSignatureSlide(zAt(0.78), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.88)), 28, 10)
			for _, uArch in { 0.14, 0.34, 0.72, 0.86 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: Bubble-Stream Coral Atoll Pads bouncing high above the trench
			addSteppingChain(
				biomeFolder,
				tag .. "_WestCoralAtolls",
				zRunA - 28,
				zRunB + 28,
				6,
				14,
				11,
				function(z, idx)
					return getSpineXY(z) + westOff(z) + (if idx % 2 == 0 then -4 else 4)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					return sy + 5 + 6 * math.abs(math.sin(idx * 1.1))
				end,
				Color3.fromRGB(72, 206, 224),
				Enum.Material.SmoothPlastic,
				theme.BaseColor,
				theme.AccentColor
			)
			-- East: Twin Narrow Bioluminescent Glass Aqua-Bridges (+6 studs)
			for _, bOff in { -5.2, 5.2 } do
				addCurvedRibbon(
					biomeFolder,
					string.format("%s_EastAquaTube_%d", tag, if bOff < 0 then 1 else 2),
					zRunA,
					zRunB,
					42,
					7.2,
					function(z)
						return getSpineXY(z) + eastOff(z) + bOff
					end,
					function(z)
						local _, sy = getSpineXY(z)
						local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
						return sy + 7.5 * math.sin(u * math.pi)
					end,
					Color3.fromRGB(64, 218, 242),
					Enum.Material.Glass,
					nil,
					theme.AccentColor
				)
			end
		elseif id == "Hell" then
			-- 4. HELL: Wide Mobile-Friendly Lava-Leap Gauntlet (2 Jumpable Hops + Twin Flanking WallRuns) + Iron Skywalk + Basalt Columns!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			-- 1 Crisp Magma Hop (u=0.22) + Back-to-back Alternating Obsidian WallRuns (0.50 & 0.82)!
			local zh = zAt(0.22)
			table.insert(gaps, { MinZ = zh - 7, MaxZ = zh + 7 })
			addBoostAtCF(biomeFolder, spineCF(zh + 16), 14, 10)
			addSignatureWallRun(zAt(0.50), 82, 29, -1, laneW, gaps)
			addSignatureWallRun(zAt(0.82), 82, 29, 1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_ObsidianGauntlet",
				zRunA,
				zRunB,
				24,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureVault(zAt(0.08), laneW)
			addSignatureVault(zAt(0.69), laneW)
			for _, uArch in { 0.14, 0.38, 0.68, 0.92 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: High Narrow Iron Chain-Beam Skywalk (+12 studs)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_WestIronSkywalk",
				zRunA,
				zRunB,
				40,
				8.2,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 12 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(58, 36, 40),
				Enum.Material.Metal,
				nil,
				theme.AccentColor
			)
			-- East: 7 Staggered Basalt Magma Columns
			addSteppingChain(
				biomeFolder,
				tag .. "_EastBasaltColumns",
				zRunA - 24,
				zRunB + 24,
				7,
				12,
				9.8,
				function(z, idx)
					return getSpineXY(z) + eastOff(z) + (if idx % 2 == 0 then 4.5 else -4.5)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					local colH = { 2, 7, 12, 6, 11, 8, 3 }
					return sy + (colH[idx] or 6)
				end,
				theme.AltDeckColor,
				Enum.Material.Basalt,
				theme.BaseColor,
				theme.AccentColor
			)
		elseif id == "AncientRuins" then
			-- 5. ANCIENT RUINS: +15 Stud Ziggurat Pyramid Ascent (Vault-Slide-Vault Temple Traps) + Rune WallRun + Catacombs!
			local laneW = 16.0
			local gaps: { ZGap } = {}
			addSignatureWallRun(zAt(0.70), 104, 38, -1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_ZigguratSpine",
				zRunA,
				zRunB,
				32,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				nil,
				nil,
				nil,
				gaps
			)
			-- Classic Vault -> Slide -> Vault Temple Gauntlet along the soaring Ziggurat peak!
			addBoostAtCF(biomeFolder, spineCF(zAt(0.10)), 26, 10)
			addSignatureVault(zAt(0.22), laneW)
			addSignatureSlide(zAt(0.35), laneW)
			addSignatureVault(zAt(0.48), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.88)), 28, 10)
			for _, uArch in { 0.16, 0.42, 0.56, 0.88 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: Low Flat Sandstone Catacomb Tunnel (-6 studs) with 3 Temple SlideGates
			addCurvedRibbon(biomeFolder, tag .. "_WestCatacomb", zRunA, zRunB, 42, 11, function(z)
				return getSpineXY(z) + westOff(z)
			end, function(z)
				local _, sy = getSpineXY(z)
				local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
				return sy - 6 * math.sin(u * math.pi)
			end, theme.AltDeckColor, Enum.Material.Cobblestone, theme.BaseColor, nil)
			for _, uGate in { 0.25, 0.50, 0.75 } do
				local gz = zAt(uGate)
				local gx, gy = getSpineXY(gz)
				addSlideGateAtCF(
					biomeFolder,
					CFrame.new(gx + westOff(gz), gy - 6 * math.sin(uGate * math.pi), gz),
					11,
					theme.SlideBarColor
				)
			end
			-- East: 6 Broken Temple Pillar Tops
			addSteppingChain(
				biomeFolder,
				tag .. "_EastBrokenPillars",
				zRunA - 28,
				zRunB + 28,
				6,
				14,
				10.5,
				function(z, idx)
					return getSpineXY(z) + eastOff(z) + (if idx % 2 == 0 then -3 else 3)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					local pH = { 4, 9, 14, 14, 9, 4 }
					return sy + (pH[idx] or 8)
				end,
				theme.DeckColor,
				Enum.Material.Sandstone,
				theme.BaseColor,
				theme.WallRunStripe
			)
		elseif id == "MythicalParadise" then
			-- 6. MYTHICAL PARADISE: Wide 16-Stud Marble Boulevard with Golden Median Divider + Royal Arches + Cloud Balconies!
			local laneW = 16.5
			local gaps: { ZGap } = {}
			addSignatureWallRun(zAt(0.66), 106, 40, 1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_RoyalBoulevard",
				zRunA,
				zRunB,
				34,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				theme.NeonRailColor,
				nil,
				nil,
				gaps
			)
			-- Ornate Golden Fountain Median splitting the first half of the boulevard (weave Left or Right!)
			for _, uMed in { 0.16, 0.28, 0.40 } do
				local mCf = spineCF(zAt(uMed))
				makePart({
					Name = "RoyalMedianPlanter",
					Size = Vector3.new(3.2, 3.6, 26),
					CFrame = mCf * CFrame.new(0, 1.8, 0),
					Color = Color3.fromRGB(255, 214, 72),
					Material = Enum.Material.Metal,
					Parent = biomeFolder,
				})
				makePart({
					Name = "RoyalMedianCrystal",
					Size = Vector3.new(2.0, 4.8, 2.0),
					CFrame = mCf * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, math.rad(45), 0),
					Color = Color3.fromRGB(116, 224, 255),
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = biomeFolder,
				})
			end
			addBoostAtCF(biomeFolder, spineCF(zAt(0.08)), 26, 12)
			addSignatureSlide(zAt(0.50), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.88)), 28, 12)
			for _, uArch in { 0.10, 0.34, 0.54, 0.88 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: Ascending Floating Golden Cloud-Balconies (+12..+19 studs!)
			addSteppingChain(
				biomeFolder,
				tag .. "_WestCloudBalconies",
				zRunA - 28,
				zRunB + 28,
				6,
				14,
				12,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					local cH = { 10, 15, 19, 19, 14, 9 }
					return sy + (cH[idx] or 12)
				end,
				Color3.fromRGB(250, 248, 255),
				Enum.Material.Marble,
				theme.BaseColor,
				theme.AccentColor
			)
			-- East: Graceful Undulating Sakura Garden Bridge
			addCurvedRibbon(
				biomeFolder,
				tag .. "_EastSakuraBridge",
				zRunA,
				zRunB,
				40,
				11.5,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 6.5 * math.sin(u * math.pi * 2) * math.sin(u * math.pi)
				end,
				Color3.fromRGB(246, 206, 238),
				Enum.Material.SmoothPlastic,
				theme.BaseColor,
				theme.AccentColor
			)
		elseif id == "ShadowRealm" then
			-- 7. SHADOW REALM: Mobile-Friendly Void Shard Hops + Flanking Void WallRun + Twin Razor Rails (6.5-stud Skill Shortcut)!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			-- 2 Crisp Mobile-Jumpable Void Shard Hops (14-stud gap + Boost strip!)
			for _, uShard in { 0.18, 0.38 } do
				local zs = zAt(uShard)
				table.insert(gaps, { MinZ = zs - 7, MaxZ = zs + 7 })
				addBoostAtCF(biomeFolder, spineCF(zs + 16), 14, 10)
			end
			-- Extra-Long 116-Stud Void WallRun Chasm!
			addSignatureWallRun(zAt(0.70), 116, 44, -1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_VoidFracture",
				zRunA,
				zRunB,
				24,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				nil,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureSlide(zAt(0.54), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.91)), 26, 9)
			for _, uArch in { 0.12, 0.36, 0.56, 0.90 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: Twin Narrow Razor Rails (6.2 studs) + Dark-Matter Catch Deck (-6 studs)
			for _, bOff in { -4.8, 4.8 } do
				addCurvedRibbon(
					biomeFolder,
					string.format("%s_WestRazorRail_%d", tag, if bOff < 0 then 1 else 2),
					zRunA,
					zRunB,
					44,
					6.2,
					function(z)
						return getSpineXY(z) + westOff(z) + bOff
					end,
					function(z)
						local _, sy = getSpineXY(z)
						return sy + 2.5
					end,
					theme.AltDeckColor,
					Enum.Material.Metal,
					nil,
					theme.AccentColor
				)
			end
			addCurvedRibbon(
				biomeFolder,
				tag .. "_WestCatchDeck",
				zRunA - 24,
				zRunB + 24,
				54,
				18,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					return sy - 6.0
				end,
				theme.BaseColor,
				Enum.Material.SmoothPlastic,
				nil,
				nil
			)
			-- East: Rising Void Monolith Staircase (-3 up to +16 studs!)
			addSteppingChain(
				biomeFolder,
				tag .. "_EastVoidMonoliths",
				zRunA - 26,
				zRunB + 26,
				6,
				13,
				10,
				function(z, idx)
					return getSpineXY(z) + eastOff(z) + (if idx % 2 == 0 then 4 else -4)
				end,
				function(z, idx)
					local _, sy = getSpineXY(z)
					local vH = { -2, 3, 9, 15, 11, 4 }
					return sy + (vH[idx] or 6)
				end,
				theme.AltDeckColor,
				Enum.Material.SmoothPlastic,
				theme.BaseColor,
				theme.AccentColor
			)
		elseif id == "HarvestFields" then
			-- 8. HARVEST FIELDS: 4 Golden Hay-Bale Hurdles + Red Barn Tunnel (2 SlideGates) + Silo WallRun + Pumpkin Coaster!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			addSignatureWallRun(zAt(0.72), 102, 38, 1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_CountryPlankRoad",
				zRunA,
				zRunB,
				34,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				nil,
				nil,
				nil,
				gaps
			)
			-- Rhythmic 4-Hurdle Golden Hay-Bale Sprint in first half!
			for _, uHay in { 0.12, 0.20, 0.28, 0.36 } do
				addSignatureVault(zAt(uHay), laneW)
			end
			-- Enclosed Red Barn Tunnel Section (u = 0.44..0.58) with 2 SlideGates inside!
			addSignatureSlide(zAt(0.47), laneW)
			addSignatureSlide(zAt(0.55), laneW)
			for _, uBarn in { 0.44, 0.49, 0.54, 0.58 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uBarn)), laneW * 0.5)
			end
			addBoostAtCF(biomeFolder, spineCF(zAt(0.90)), 28, 10)
			-- West: Fast Rolling Pumpkin-Patch Coaster Hills (+9 * |sin(4*pi*u)|)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_WestPumpkinHills",
				zRunA,
				zRunB,
				34,
				10.5,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 9.5 * math.abs(math.sin(u * math.pi * 3)) * math.sin(u * math.pi)
				end,
				theme.AltDeckColor,
				Enum.Material.Grass,
				theme.BaseColor,
				nil
			)
			-- East: Elevated Rustic Timber Hayloft Trestle Bridge (+10.5 studs)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_EastHayloftTrestle",
				zRunA,
				zRunB,
				42,
				10,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 10.5 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(168, 104, 52),
				Enum.Material.WoodPlanks,
				theme.BaseColor,
				theme.AccentColor
			)
		elseif id == "PhantomHarbor" then
			-- 9. PHANTOM HARBOR (M12-05): Continuous Ship-Deck Galleon Sprint (NO WallRun!) + 1 Clean Water-Gap Leap + High Mast Rigging Catwalk + Smuggler Pier!
			local laneW = 16.0
			local gaps: { ZGap } = {}
			-- 1 Clean Galleon Water-Gap Leap (u=0.68) with solid deck underneath every Boost, Vault & Slide!
			local zLeap = zAt(0.68)
			table.insert(gaps, { MinZ = zLeap - 7.5, MaxZ = zLeap + 7.5 })
			addBoostAtCF(biomeFolder, spineCF(zLeap + 19), 18, 10)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_GalleonDecks",
				zRunA,
				zRunB,
				26,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				theme.NeonRailColor,
				nil,
				nil,
				gaps
			)
			addSignatureVault(zAt(0.14), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.24)), 18, 10)
			addSignatureSlide(zAt(0.36), laneW)
			addSignatureVault(zAt(0.50), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.88)), 22, 11)
			for _, uArch in { 0.12, 0.34, 0.54, 0.88 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: High Narrow Mast Rigging Catwalk (+13.5 studs)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_WestRiggingWalk",
				zRunA,
				zRunB,
				40,
				8.5,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 13.5 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(78, 60, 46),
				Enum.Material.WoodPlanks,
				nil,
				theme.AccentColor
			)
			-- East: Low Dockside Smuggler Pier (-5 studs) with Cargo Crate Vaults
			addCurvedRibbon(
				biomeFolder,
				tag .. "_EastSmugglerPier",
				zRunA,
				zRunB,
				42,
				11,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy - 5 * math.sin(u * math.pi)
				end,
				theme.AltDeckColor,
				Enum.Material.WoodPlanks,
				theme.BaseColor,
				theme.AccentColor
			)
			for _, uCrate in { 0.30, 0.62 } do
				local cz = zAt(uCrate)
				local cx, cy = getSpineXY(cz)
				addVaultAtCF(
					biomeFolder,
					CFrame.new(cx + eastOff(cz), cy - 5 * math.sin(uCrate * math.pi), cz),
					9.5,
					theme.VaultColor
				)
			end
		else
			-- 10. NUCLEAR WASTELAND: Collapsed Double-Decker Highway + Toxic Crater Hop + 2 Hazard SlideGates + Steel Overpass & Twin Pipelines!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			-- Mobile-Jumpable Toxic Crater Hop in first half
			local zCrater = zAt(0.30)
			table.insert(gaps, { MinZ = zCrater - 8, MaxZ = zCrater + 8 })
			addBoostAtCF(biomeFolder, spineCF(zCrater + 18), 20, 10)
			-- Reactor-Wall WallRun in second half
			addSignatureWallRun(zAt(0.66), 106, 40, 1, laneW, gaps)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_CollapsedHighway",
				zRunA,
				zRunB,
				26,
				laneW,
				spineX,
				spineY,
				theme.DeckColor,
				theme.DeckMaterial,
				theme.BaseColor,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureSlide(zAt(0.16), laneW)
			addSignatureVault(zAt(0.42), laneW)
			addSignatureSlide(zAt(0.50), laneW)
			addBoostAtCF(biomeFolder, spineCF(zAt(0.88)), 28, 10)
			for _, uArch in { 0.14, 0.44, 0.84 } do
				addBiomeTrackArch(biomeFolder, theme, spineCF(zAt(uArch)), laneW * 0.5)
			end
			-- West: Elevated Steel Truss Industrial Overpass (+14 studs)
			addCurvedRibbon(
				biomeFolder,
				tag .. "_WestSteelOverpass",
				zRunA,
				zRunB,
				40,
				10.5,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = math.clamp((zRunA - z) / math.max(1, runLen), 0, 1)
					return sy + 14 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(78, 84, 90),
				Enum.Material.Metal,
				nil,
				SHARED_COLORS.SlideYellow
			)
			-- East: Twin Industrial Toxic Pipelines (6.5 studs) + Gridded Catch Deck
			for _, bOff in { -4.8, 4.8 } do
				addCurvedRibbon(
					biomeFolder,
					string.format("%s_EastPipe_%d", tag, if bOff < 0 then 1 else 2),
					zRunA,
					zRunB,
					44,
					6.5,
					function(z)
						return getSpineXY(z) + eastOff(z) + bOff
					end,
					function(z)
						local _, sy = getSpineXY(z)
						return sy + 2.0
					end,
					Color3.fromRGB(68, 76, 72),
					Enum.Material.Metal,
					nil,
					theme.AccentColor
				)
			end
			addCurvedRibbon(
				biomeFolder,
				tag .. "_EastMaintenanceCatch",
				zRunA - 24,
				zRunB + 24,
				54,
				18,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					return sy - 6.0
				end,
				theme.BaseColor,
				Enum.Material.DiamondPlate,
				nil,
				nil
			)
		end

		-- Mid-Tier Convergence Hub between odd & even biomes (at 300m, 900m, 1,500m, 2,100m, 2,700m!)
		if slot % 2 == 1 then
			local hx, hy = getSpineXY(zBiomeEnd)
			buildHubPlaza(
				biomeFolder,
				string.format("B%02d_MidHub", slot),
				hx,
				hy,
				zBiomeEnd,
				72,
				42,
				theme
			)
			addBoostAtCF(biomeFolder, CFrame.new(hx, hy, zBiomeEnd), 24, 14)
		end

		biomeFolder.Parent = trackFolder
		task.wait()
	end

	-- 2. All 5 Tiered Extraction Portals (spaced 600m apart = every 2 biomes across 3,000m!)
	for _, spec in PORTAL_TIERS do
		local biomeIdx = spec.Tier * 2
		local theme = biomes[biomeIdx]
		local nextTheme = biomes[biomeIdx + 1]
		buildTieredExtractionPortal(extFolder, trackFolder, spec, theme, nextTheme)
	end

	-- 3. 136 Tangent-Aligned Curved TrackWaypoints (~22 studs apart) following EACH BIOME'S EXACT UNIQUE X/Y PROFILE!
	local function getFullTrackXY(z: number): (number, number)
		for _, prof in slotProfiles do
			if z <= prof.ZRunA and z >= prof.ZRunB then
				return getTrackXYForSlot(prof.ThemeId, prof.ZRunA, prof.ZRunB, z)
			end
		end
		return getSpineXY(z)
	end

	local stepDist = TOTAL_LENGTH / WAYPOINT_COUNT
	for i = 1, WAYPOINT_COUNT do
		local dist = (i - 0.5) * stepDist
		local z = START_Z - dist
		local sx, sy = getFullTrackXY(z)
		local nx, ny = getFullTrackXY(z - 12)

		local action = "Run"
		local speedMult = 1.08
		if dist <= DROPIN_LEN then
			speedMult = 1.24
		else
			for _, sz in slideCenters do
				if math.abs(z - sz) <= 16 then
					action = "Slide"
					speedMult = 1.15
					break
				end
			end
			if action == "Run" then
				for _, vz in vaultCenters do
					if math.abs(z - vz) <= 16 then
						action = "Jump"
						speedMult = 1.12
						break
					end
				end
			end
			if action == "Run" then
				for _, wr in wallRunCenters do
					if math.abs(z - wr.Z) <= 52 then
						action = if wr.Side < 0 then "WallRunLeft" else "WallRunRight"
						speedMult = 1.18
						break
					end
				end
			end
		end

		local wp = makePart({
			Name = "Node_" .. tostring(i),
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.lookAt(Vector3.new(sx, sy + 3.0, z), Vector3.new(nx, ny + 3.0, z - 12)),
			Color = SHARED_COLORS.WallRunCyan,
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
