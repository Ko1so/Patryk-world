--!strict
-- [DEV 1] 10-Biome Randomized Detailed 9,000-Stud Hyper-Gauntlet Multi-Lane Escape Highway
--   - Preserves ALL 10 bespoke M11-09 Theme Biome layouts & environmental framing in SHUFFLED RANDOM
--     ORDER across 10 x 900-stud stretches (M12-19: about 110 s run, a new biome every ~10 s):
--       1. Winter              6. Mythical Paradise (Ornate Gold/Blue Palace + Sakura Trees!)
--       2. Prehistoric Forest  7. Shadow Realm
--       3. Deep Waters         8. Harvest Fields
--       4. Hell                9. Phantom Harbor
--       5. Ancient Ruins      10. Nuclear Wasteland (Ruined Toxic-Green City Corridor!)
--   - High-Skill Mandatory WallRun Chasms + Side/Upper Shortcuts (M12-04):
--       * Wide 15.5-16.5 stud Main Lane with clean chasm cutouts directly beneath EVERY WallRun wall
--         so players MUST chain WallRuns across the void, plus high-speed Boost strips & skill rails!
--   - 5 Tiered Extraction Portals every 1,800m (1,800m / 3,600m / 5,400m / 7,200m / 9,000m) +
--     408 tangent-aligned TrackWaypoints (~22 studs apart) following each biome's exact X/Y profile!

local CollectionService = game:GetService("CollectionService")

local HighLineBuilder = require(script.Parent.HighLineBuilder)
local LiquidMaterialPass = require(script.Parent.LiquidMaterialPass)
local TrackDetailKit = require(script.Parent.TrackDetailKit)
local TrackArchPass = require(script.Parent.TrackArchPass)
local TrackDeclutterPass = require(script.Parent.TrackDeclutterPass)
local TrackMaterialPass = require(script.Parent.TrackMaterialPass)

local START_Z = -125
local DROPIN_LEN = 88 -- Z = -125 .. -213 (Y = 95 -> 22)
-- [M12-17] Calm start: a long flat plaza where the player takes over from the ramp slide, then
-- the road leaves straight ahead and only slowly bends into the biome's own curve
local ENTRY_PLAZA_LEN = 67 -- Z = -213 .. -280
local ENTRY_LEN = DROPIN_LEN + ENTRY_PLAZA_LEN
local ENTRY_BLEND_STUDS = 135
local ENTRY_CALM_STUDS = 190 -- no vaults or slide gates before this distance from the ramp top
local HIGHWAY_Y = 22
local WORLD_FLOOR_Y = -36
-- [M12-19] A biome is built from several 300-stud parts (the length of one hero wall). Later parts
-- mirror the layout, so a long biome does not repeat itself. The road's curves and hills follow
-- 600-stud legs, which keeps their shape whatever the biome length is.
local PART_LEN = 300
local PARTS_PER_BIOME = 3
local BIOME_COUNT = 10
local LEG_LEN = PART_LEN * 2
-- [M12-20] Biomes from this slot on (after the Gold Gate) have live hazards. Their later parts have
-- no fixed vaults or slide gates, so the hazards get clear road.
local FIRST_HAZARD_SLOT = 7
-- Studs between two hazards: a jump lasts about 45 studs, cannon shots are meant to be weaved
local HAZARD_SPACING: { [string]: number } = {
	PrehistoricForest = 90,
	Winter = 84,
	PhantomHarbor = 52,
	HarvestFields = 78,
}
local HAZARD_SPACING_DEFAULT = 84
local BIOME_LEN = PART_LEN * PARTS_PER_BIOME -- 900 studs, about 10 s at full speed
local ZONE_LEN = BIOME_LEN * 2 -- distance between Extraction Portals
local TOTAL_LENGTH = BIOME_LEN * BIOME_COUNT -- 9,000 studs
local DECK_THICKNESS = 2.6
local SLIDE_GATE_CLEARANCE = 4.2
local VAULT_BLOCK_HEIGHT = 2.8
local WAYPOINT_COUNT = 408 -- ~22 studs per waypoint
local MAIN_RIBBON_STEP = 7 -- Short deck segments keep hills and curves smooth at ~98 studs/s
local SIDE_RIBBON_STEP = 16
local PIER_SPACING = 30
local HUB_LEVEL_STUDS = 34 -- level road on both sides of a hub/gate center (covers the longest plaza)
local HUB_BLEND_STUDS = 40
local ROAD_END_LEVEL_STUDS = 12 -- biome hills start and end this far inside the ribbon
-- Minimum studs between two Vaults/SlideGates, so back-to-back obstacles keep a playable rhythm
local OBSTACLE_SPACING = 40
local OBSTACLE_SPACING_FIRST_BIOME = 32 -- slower speed zone and a shorter run
local SLIDE_LANDING_STUDS = 34 -- clear road before a SlideGate after a jump or WallRun
local SLIDE_MAX_SHIFT = 40
-- Half width of the main road where it differs from the usual 15.5 studs
local MAIN_LANE_HALF: { [string]: number } = {
	DeepWaters = 8,
	AncientRuins = 8,
	PhantomHarbor = 8,
	MythicalParadise = 8.25,
}
-- [M12-22] Side routes: jump, slide and steer only. Wall runs stay on the main road, so a side route
-- never needs more than one touch button at a time.
local SIDE_OBSTACLE_STUDS = 75 -- at most one obstacle per this many studs of side road
local SIDE_BLOCK_SHARE = 0.45 -- how much of the road a steer-around block covers
local PAD_BLOCK_SHARE = 0.33 -- narrower on pads: a runner in the middle always fits past it
local PAD_BLOCK_MIN_LEN = 19 -- shorter pads stay empty, so there is always room to land
local OBSTACLE_JUMP_MARGIN = 8 -- extra studs between an obstacle and a WallRun/jump run-up or landing

local SHARED_COLORS = {
	WallRunCyan = Color3.fromRGB(0, 225, 255),
	WallRunBack = Color3.fromRGB(34, 46, 62),
	SlideYellow = Color3.fromRGB(255, 210, 0),
	SlideBlack = Color3.fromRGB(28, 30, 36),
	VaultAccent = Color3.fromRGB(255, 92, 28),
	BoostLime = Color3.fromRGB(80, 255, 90),
	NoCampTint = Color3.fromRGB(255, 145, 70),
	CloudStone = Color3.fromRGB(246, 248, 252),
}

type BiomeTheme = {
	Id: string,
	Name: string,
	AccentColor: Color3,
	DeckColor: Color3,
	DeckMaterial: Enum.Material,
	AltDeckColor: Color3,
	AltDeckMaterial: Enum.Material,
	BaseColor: Color3,
	WallMainColor: Color3,
	WallUpperColor: Color3,
	FloorColor: Color3,
	FloorMaterial: Enum.Material,
	RiverColor: Color3,
	RiverNeon: boolean,
	WallRunBody: Color3,
	WallRunStripe: Color3,
	SlideBarColor: Color3,
	VaultColor: Color3,
	NeonRailColor: Color3?,
}

-- ALL 10 User-List Theme Biomes (shuffled into random order each build!)
local BIOME_THEMES: { BiomeTheme } = {
	{
		Id = "Winter",
		Name = "Winter",
		AccentColor = Color3.fromRGB(130, 226, 255),
		DeckColor = Color3.fromRGB(224, 244, 255),
		DeckMaterial = Enum.Material.Ice,
		AltDeckColor = Color3.fromRGB(244, 250, 255),
		AltDeckMaterial = Enum.Material.Snow,
		BaseColor = Color3.fromRGB(132, 166, 198),
		WallMainColor = Color3.fromRGB(142, 174, 206),
		WallUpperColor = Color3.fromRGB(116, 152, 188),
		FloorColor = Color3.fromRGB(226, 242, 252),
		FloorMaterial = Enum.Material.Snow,
		RiverColor = Color3.fromRGB(92, 198, 248),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(82, 134, 176),
		WallRunStripe = Color3.fromRGB(140, 242, 255),
		SlideBarColor = Color3.fromRGB(64, 96, 128),
		VaultColor = Color3.fromRGB(196, 232, 252),
		NeonRailColor = nil,
	},
	{
		Id = "PrehistoricForest",
		Name = "Prehistoric Forest",
		AccentColor = Color3.fromRGB(96, 232, 72),
		DeckColor = Color3.fromRGB(102, 204, 68),
		DeckMaterial = Enum.Material.Grass,
		AltDeckColor = Color3.fromRGB(154, 136, 108),
		AltDeckMaterial = Enum.Material.Cobblestone,
		BaseColor = Color3.fromRGB(122, 82, 50),
		WallMainColor = Color3.fromRGB(130, 86, 52),
		WallUpperColor = Color3.fromRGB(104, 68, 42),
		FloorColor = Color3.fromRGB(88, 192, 62),
		FloorMaterial = Enum.Material.Grass,
		RiverColor = Color3.fromRGB(48, 172, 232),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(108, 92, 72),
		WallRunStripe = Color3.fromRGB(115, 255, 92),
		SlideBarColor = Color3.fromRGB(116, 74, 42),
		VaultColor = Color3.fromRGB(228, 220, 196),
		NeonRailColor = nil,
	},
	{
		Id = "DeepWaters",
		Name = "Deep Waters",
		AccentColor = Color3.fromRGB(42, 228, 248),
		DeckColor = Color3.fromRGB(58, 152, 186),
		DeckMaterial = Enum.Material.Cobblestone,
		AltDeckColor = Color3.fromRGB(86, 186, 204),
		AltDeckMaterial = Enum.Material.SmoothPlastic,
		BaseColor = Color3.fromRGB(26, 74, 112),
		WallMainColor = Color3.fromRGB(24, 72, 114),
		WallUpperColor = Color3.fromRGB(18, 54, 92),
		FloorColor = Color3.fromRGB(36, 98, 134),
		FloorMaterial = Enum.Material.Sand,
		RiverColor = Color3.fromRGB(30, 152, 196),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(24, 88, 126),
		WallRunStripe = Color3.fromRGB(68, 246, 255),
		SlideBarColor = Color3.fromRGB(26, 62, 92),
		VaultColor = Color3.fromRGB(246, 136, 118),
		NeonRailColor = Color3.fromRGB(48, 232, 248),
	},
	{
		Id = "Hell",
		Name = "Hell",
		AccentColor = Color3.fromRGB(255, 86, 28),
		DeckColor = Color3.fromRGB(52, 40, 44),
		DeckMaterial = Enum.Material.Slate,
		AltDeckColor = Color3.fromRGB(78, 44, 44),
		AltDeckMaterial = Enum.Material.Basalt,
		BaseColor = Color3.fromRGB(34, 22, 26),
		WallMainColor = Color3.fromRGB(64, 26, 26),
		WallUpperColor = Color3.fromRGB(42, 18, 20),
		FloorColor = Color3.fromRGB(34, 18, 20),
		FloorMaterial = Enum.Material.Slate,
		RiverColor = Color3.fromRGB(255, 88, 20),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(36, 22, 24),
		WallRunStripe = Color3.fromRGB(255, 126, 36),
		SlideBarColor = Color3.fromRGB(44, 20, 22),
		VaultColor = Color3.fromRGB(108, 62, 54),
		NeonRailColor = Color3.fromRGB(255, 96, 28),
	},
	{
		Id = "AncientRuins",
		Name = "Ancient Ruins",
		AccentColor = Color3.fromRGB(236, 198, 96),
		DeckColor = Color3.fromRGB(204, 188, 152),
		DeckMaterial = Enum.Material.Sandstone,
		AltDeckColor = Color3.fromRGB(168, 166, 146),
		AltDeckMaterial = Enum.Material.Cobblestone,
		BaseColor = Color3.fromRGB(132, 118, 94),
		WallMainColor = Color3.fromRGB(174, 158, 128),
		WallUpperColor = Color3.fromRGB(142, 128, 102),
		FloorColor = Color3.fromRGB(186, 168, 128),
		FloorMaterial = Enum.Material.Sand,
		RiverColor = Color3.fromRGB(58, 192, 188),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(138, 124, 98),
		WallRunStripe = Color3.fromRGB(82, 238, 224),
		SlideBarColor = Color3.fromRGB(122, 108, 86),
		VaultColor = Color3.fromRGB(192, 178, 146),
		NeonRailColor = nil,
	},
	{
		Id = "MythicalParadise",
		Name = "Mythical Paradise",
		AccentColor = Color3.fromRGB(255, 214, 72),
		DeckColor = Color3.fromRGB(246, 242, 234),
		DeckMaterial = Enum.Material.Marble,
		AltDeckColor = Color3.fromRGB(234, 214, 152),
		AltDeckMaterial = Enum.Material.SmoothPlastic,
		BaseColor = Color3.fromRGB(218, 198, 148),
		WallMainColor = Color3.fromRGB(246, 242, 232),
		WallUpperColor = Color3.fromRGB(224, 198, 124),
		FloorColor = Color3.fromRGB(238, 234, 244),
		FloorMaterial = Enum.Material.Marble,
		RiverColor = Color3.fromRGB(132, 214, 255),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(36, 62, 158),
		WallRunStripe = Color3.fromRGB(255, 218, 78),
		SlideBarColor = Color3.fromRGB(36, 58, 148),
		VaultColor = Color3.fromRGB(252, 226, 132),
		NeonRailColor = Color3.fromRGB(255, 216, 84),
	},
	{
		Id = "ShadowRealm",
		Name = "Shadow Realm",
		AccentColor = Color3.fromRGB(186, 78, 255),
		DeckColor = Color3.fromRGB(24, 20, 36),
		DeckMaterial = Enum.Material.SmoothPlastic,
		AltDeckColor = Color3.fromRGB(38, 28, 56),
		AltDeckMaterial = Enum.Material.Slate,
		BaseColor = Color3.fromRGB(16, 12, 26),
		WallMainColor = Color3.fromRGB(26, 18, 42),
		WallUpperColor = Color3.fromRGB(18, 12, 30),
		FloorColor = Color3.fromRGB(14, 10, 22),
		FloorMaterial = Enum.Material.SmoothPlastic,
		RiverColor = Color3.fromRGB(104, 30, 156),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(20, 14, 34),
		WallRunStripe = Color3.fromRGB(206, 92, 255),
		SlideBarColor = Color3.fromRGB(22, 16, 36),
		VaultColor = Color3.fromRGB(64, 42, 98),
		NeonRailColor = Color3.fromRGB(186, 78, 255),
	},
	{
		Id = "HarvestFields",
		Name = "Harvest Fields",
		AccentColor = Color3.fromRGB(255, 164, 48),
		DeckColor = Color3.fromRGB(224, 168, 72),
		DeckMaterial = Enum.Material.WoodPlanks,
		AltDeckColor = Color3.fromRGB(196, 134, 62),
		AltDeckMaterial = Enum.Material.Cobblestone,
		BaseColor = Color3.fromRGB(134, 86, 48),
		WallMainColor = Color3.fromRGB(148, 92, 52),
		WallUpperColor = Color3.fromRGB(124, 72, 42),
		FloorColor = Color3.fromRGB(218, 164, 64),
		FloorMaterial = Enum.Material.Grass,
		RiverColor = Color3.fromRGB(62, 178, 212),
		RiverNeon = false,
		WallRunBody = Color3.fromRGB(168, 48, 42),
		WallRunStripe = Color3.fromRGB(255, 198, 68),
		SlideBarColor = Color3.fromRGB(154, 46, 38),
		VaultColor = Color3.fromRGB(242, 198, 86),
		NeonRailColor = nil,
	},
	{
		Id = "PhantomHarbor",
		Name = "Phantom Harbor",
		AccentColor = Color3.fromRGB(72, 248, 178),
		DeckColor = Color3.fromRGB(74, 88, 92),
		DeckMaterial = Enum.Material.WoodPlanks,
		AltDeckColor = Color3.fromRGB(58, 72, 78),
		AltDeckMaterial = Enum.Material.Wood,
		BaseColor = Color3.fromRGB(36, 48, 54),
		WallMainColor = Color3.fromRGB(48, 62, 68),
		WallUpperColor = Color3.fromRGB(34, 46, 52),
		FloorColor = Color3.fromRGB(22, 44, 54),
		FloorMaterial = Enum.Material.SmoothPlastic,
		RiverColor = Color3.fromRGB(20, 104, 92),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(42, 56, 62),
		WallRunStripe = Color3.fromRGB(78, 255, 188),
		SlideBarColor = Color3.fromRGB(38, 48, 54),
		VaultColor = Color3.fromRGB(122, 92, 64),
		NeonRailColor = Color3.fromRGB(72, 248, 178),
	},
	{
		Id = "NuclearWasteland",
		Name = "Nuclear Wasteland",
		AccentColor = Color3.fromRGB(88, 255, 62),
		DeckColor = Color3.fromRGB(66, 72, 78),
		DeckMaterial = Enum.Material.Concrete,
		AltDeckColor = Color3.fromRGB(86, 92, 96),
		AltDeckMaterial = Enum.Material.Metal,
		BaseColor = Color3.fromRGB(42, 48, 54),
		WallMainColor = Color3.fromRGB(54, 62, 70),
		WallUpperColor = Color3.fromRGB(38, 44, 52),
		FloorColor = Color3.fromRGB(52, 58, 62),
		FloorMaterial = Enum.Material.Concrete,
		RiverColor = Color3.fromRGB(58, 158, 40),
		RiverNeon = true,
		WallRunBody = Color3.fromRGB(44, 52, 58),
		WallRunStripe = Color3.fromRGB(86, 255, 64),
		SlideBarColor = Color3.fromRGB(42, 48, 52),
		VaultColor = Color3.fromRGB(98, 106, 92),
		NeonRailColor = Color3.fromRGB(88, 255, 62),
	},
}

-- Road center X at the start of every 600-stud leg, and at the end of the last one
local LEG_X = { 0, 16, -20, 24, -22, 14, -18, 24, -20, 18, -24, 20, -16, 22, -20, 0 }
local LEG_COUNT = TOTAL_LENGTH / LEG_LEN

local function getSpineXY(z: number): (number, number)
	local dist = START_Z - z
	if dist <= DROPIN_LEN then
		local t = math.clamp(dist / DROPIN_LEN, 0, 1)
		return 0, 95 + (HIGHWAY_Y - 95) * t
	end
	if dist <= ENTRY_LEN then
		return 0, HIGHWAY_Y
	end

	local clampedDist = math.clamp(dist, 0, TOTAL_LENGTH)
	local legIdx = math.clamp(math.floor(clampedDist / LEG_LEN) + 1, 1, LEG_COUNT)
	local localDist = clampedDist - (legIdx - 1) * LEG_LEN

	local u = math.clamp(localDist / LEG_LEN, 0, 1)
	local x0 = LEG_X[legIdx] or 0
	local x1 = LEG_X[legIdx + 1] or 0
	local smoothT = u * u * (3 - 2 * u)
	local baseX = x0 + (x1 - x0) * smoothT

	local env = math.sin(u * math.pi)
	local env2 = env * env

	-- [M12-14] Level ground around every hub and gate plaza, so road and plaza meet without a lip
	local hubDist = math.round(clampedDist / PART_LEN) * PART_LEN
	local offHub =
		math.clamp((math.abs(clampedDist - hubDist) - HUB_LEVEL_STUDS) / HUB_BLEND_STUDS, 0, 1)
	offHub = offHub * offHub * (3 - 2 * offHub)
	local function hillAt(d: number): number
		local v = (d % LEG_LEN) / LEG_LEN
		return 4.8 * math.sin(v * math.pi * 2) * math.sin(v * math.pi) ^ 2
	end

	local waveAmp = 28 + 16 * (legIdx - 1) / (LEG_COUNT - 1)
	local waveFreq = if legIdx % 2 == 1 then 1.75 else 2.0
	local waveSign = if legIdx % 2 == 1 then 1 else -1
	local swayX = waveSign * waveAmp * math.sin(u * math.pi * waveFreq) * env2
	local hubHillY = hillAt(hubDist)
	local hillY = hubHillY + (hillAt(clampedDist) - hubHillY) * offHub

	if legIdx == 1 and localDist < ENTRY_LEN + ENTRY_BLEND_STUDS then
		local blend = math.clamp((localDist - ENTRY_LEN) / ENTRY_BLEND_STUDS, 0, 1)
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
		Label = "BRONZE GATE (1,800m)",
		DistanceStuds = ZONE_LEN,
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
		Label = "SILVER GATE (3,600m)",
		DistanceStuds = ZONE_LEN * 2,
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
		Label = "GOLD GATE (5,400m)",
		DistanceStuds = ZONE_LEN * 3,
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
		Label = "DIAMOND GATE (7,200m)",
		DistanceStuds = ZONE_LEN * 4,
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
		Label = "MYTHIC END GATE (9,000m)",
		DistanceStuds = ZONE_LEN * 5,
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

-- Biome whose supports and props the helpers below use; Build sets it before each part of the road
local detailThemeId = "AncientRuins"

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
	hasPier: boolean,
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

	if hasPier then
		TrackDetailKit.AddPier(
			parent,
			detailThemeId,
			mid - Vector3.new(0, DECK_THICKNESS, 0),
			pB - pA,
			width,
			len
		)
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
	else
		TrackDetailKit.AddCurb(parent, detailThemeId, cf, width, len + 1.4)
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
	hasPiers: boolean,
	neonRailColor: Color3?,
	gapMinZ: number?,
	gapMaxZ: number?,
	extraGaps: { ZGap }?
)
	-- [M12-14] Build solid spans between the gaps, so every chasm edge sits exactly where its
	-- WallRun or jump expects it, then split each span into short segments that read as one curve
	local hasGaps = (extraGaps ~= nil and #extraGaps > 0) or (gapMinZ ~= nil and gapMaxZ ~= nil)
	local maxStep = math.min(stepLen, if hasGaps then MAIN_RIBBON_STEP else SIDE_RIBBON_STEP)
	local gaps: { ZGap } = {}
	if gapMinZ and gapMaxZ then
		table.insert(gaps, { MinZ = gapMinZ, MaxZ = gapMaxZ })
	end
	for _, g in extraGaps or {} do
		table.insert(gaps, g)
	end
	table.sort(gaps, function(g1: ZGap, g2: ZGap): boolean
		return g1.MaxZ > g2.MaxZ
	end)

	local index = 0
	local lastPierZ = math.huge
	local function buildSpan(spanFrom: number, spanTo: number)
		local spanLen = spanFrom - spanTo
		if spanLen < 1 then
			return
		end
		local steps = math.max(1, math.ceil(spanLen / maxStep))
		local dz = spanLen / steps
		for i = 0, steps - 1 do
			index += 1
			local zA = spanFrom - dz * i
			local zB = zA - dz
			local wantsPier = lastPierZ - zA >= PIER_SPACING
			if wantsPier then
				lastPierZ = zA
			end
			addFlushSegment(
				parent,
				string.format("%s_%02d", namePrefix, index),
				Vector3.new(xFn(zA), yFn(zA), zA),
				Vector3.new(xFn(zB), yFn(zB), zB),
				width,
				topColor,
				topMat,
				wantsPier and hasPiers,
				neonRailColor,
				if index % 2 == 0 then 0 else 0.006
			)
			if index % 3 == 0 or maxStep > MAIN_RIBBON_STEP then
				local pA = Vector3.new(xFn(zA), yFn(zA), zA)
				local pB = Vector3.new(xFn(zB), yFn(zB), zB)
				TrackDetailKit.AddDeckInlay(
					parent,
					detailThemeId,
					CFrame.lookAt((pA + pB) * 0.5, pB),
					width
				)
			end
		end
	end

	local cursor = zFrom
	for _, g in gaps do
		buildSpan(cursor, math.max(g.MaxZ, zTo))
		cursor = math.min(cursor, g.MinZ)
	end
	buildSpan(cursor, zTo)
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
		return 10 * math.sin(uc * math.pi * 3) * env, 5.0 * math.cos(uc * math.pi * 2) * env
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

-- [M12-14] WallRun placement per biome. Known before the road is shaped, because the road runs
-- dead straight along every wall: players land where the wall points them.
type WallRunSpec = { U: number, Length: number, Side: number }
local SIGNATURE_WALL_RUNS: { [string]: { WallRunSpec } } = {
	Winter = { { U = 0.64, Length = 66, Side = -1 } },
	PrehistoricForest = {
		{ U = 0.46, Length = 55, Side = -1 },
		{ U = 0.767, Length = 55, Side = 1 },
	},
	DeepWaters = { { U = 0.56, Length = 67, Side = 1 } },
	Hell = {
		{ U = 0.45, Length = 52, Side = -1 },
		{ U = 0.85, Length = 52, Side = 1 },
	},
	AncientRuins = { { U = 0.73, Length = 66, Side = -1 } },
	MythicalParadise = { { U = 0.72, Length = 67, Side = 1 } },
	ShadowRealm = { { U = 0.74, Length = 74, Side = -1 } },
	HarvestFields = { { U = 0.8, Length = 65, Side = 1 } },
	NuclearWasteland = { { U = 0.78, Length = 67, Side = 1 } },
}

local function getChasmHalf(wallLength: number): number
	return math.max(18, math.floor(wallLength * 0.5 - 5))
end

local PROFILE_SAMPLE_STUDS = 2
local PROFILE_ROUNDS = 12
local PROFILE_SMOOTH_PASSES = 30

-- Samples a biome's X/Y road profile, straightens it along each WallRun and relaxes the rest,
-- which removes kinks while keeping every biome's own hills and curves. Both ends stay fixed.
local function buildFlowProfile(
	themeId: string,
	zRunA: number,
	zRunB: number,
	straightSpans: { ZGap },
	isReversed: boolean,
	mirror: number
): (z: number) -> (number, number)
	local runLen = math.max(1, zRunA - zRunB)
	local count = math.max(8, math.round(runLen / PROFILE_SAMPLE_STUDS))
	local xs: { number } = table.create(count + 1, 0)
	local ys: { number } = table.create(count + 1, 0)
	for i = 0, count do
		local u = i / count
		local bx, by = getSpineXY(zRunA - u * runLen)
		local dx, dy = getBiomeSpineDelta(themeId, if isReversed then 1 - u else u)
		-- The biome's own hills fade out before the plazas at both ends
		local fromEnd = math.min(u, 1 - u) * runLen
		local w = math.clamp((fromEnd - ROAD_END_LEVEL_STUDS) / HUB_BLEND_STUDS, 0, 1)
		w = w * w * (3 - 2 * w)
		xs[i + 1] = bx + dx * w * mirror
		ys[i + 1] = by + dy * w
	end

	local levelSamples = math.max(2, math.floor(ROAD_END_LEVEL_STUDS / PROFILE_SAMPLE_STUDS))

	local function toIndex(z: number): number
		return math.clamp(math.round((zRunA - z) / runLen * count), 0, count) + 1
	end
	local function straighten(values: { number })
		for _, span in straightSpans do
			local i0, i1 = toIndex(span.MaxZ), toIndex(span.MinZ)
			local v0, v1 = values[i0], values[i1]
			for i = i0, i1 do
				values[i] = v0 + (v1 - v0) * (i - i0) / math.max(1, i1 - i0)
			end
		end
	end
	local function relax(values: { number })
		for _ = 1, PROFILE_SMOOTH_PASSES do
			local prev = values[levelSamples]
			for i = 1 + levelSamples, count + 1 - levelSamples do
				local cur = values[i]
				values[i] = prev * 0.25 + cur * 0.5 + values[i + 1] * 0.25
				prev = cur
			end
		end
	end
	for _ = 1, PROFILE_ROUNDS do
		for _, values in { xs, ys } do
			straighten(values)
			relax(values)
		end
	end
	straighten(xs)
	straighten(ys)

	return function(z: number): (number, number)
		local t = math.clamp((zRunA - z) / runLen, 0, 1) * count
		local i = math.min(math.floor(t), count - 1)
		local f = t - i
		return xs[i + 1] + (xs[i + 2] - xs[i + 1]) * f, ys[i + 1] + (ys[i + 2] - ys[i + 1]) * f
	end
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
				Size = Vector3.new(7.4, 1.8, 2.0),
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
		-- Its side corners rest on the two pylons of TrackDetailKit, its lower corner clears a jump
		local half = sideX + 1
		local dSize = half * math.sqrt(2) + 0.8
		for _, side in
			{
				{ X = -half * 0.5, Y = half * 0.5 + 8, Ang = -45 },
				{ X = half * 0.5, Y = half * 0.5 + 8, Ang = 45 },
				{ X = -half * 0.5, Y = half * 1.5 + 8, Ang = 45 },
				{ X = half * 0.5, Y = half * 1.5 + 8, Ang = -45 },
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
	TrackDetailKit.AddArchDetail(parent, id, cf, laneHalfW, sideX)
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
	neonRailColor: Color3?
)
	local span = zFrom - zTo
	if span < 20 or count < 1 then
		return
	end
	-- Keep every stepping tower cleanly separated even on shortened Part 1 spans (after EntryLaunchPlaza).
	-- addFlushSegment extends each deck by +1.8 studs, so reserve >= 11.5 center-gap (~9.7 stud clear air gap).
	local minPadLen = 14.5
	local effGap = if span < count * (minPadLen + gapStuds)
		then math.max(11.5, math.min(gapStuds, 11.5))
		else gapStuds
	local maxFit = math.max(1, math.floor((span + effGap) / (minPadLen + effGap)))
	local actualCount = math.min(count, maxFit)
	local padLen = if actualCount == 1
		then math.min(26, span)
		else math.max(minPadLen, (span - (actualCount - 1) * effGap) / actualCount)
	local stride = padLen + effGap

	local prevY: number? = nil
	for i = 1, actualCount do
		local zCenter = if actualCount == 1
			then (zFrom + zTo) * 0.5
			else zFrom - padLen * 0.5 - (i - 1) * stride
		local zA = zCenter + padLen * 0.5
		local zB = zCenter - padLen * 0.5
		local sampleIdx = if actualCount == count or actualCount <= 1
			then i
			else math.clamp(
				math.round(1 + (i - 1) * (count - 1) / (actualCount - 1)),
				1,
				count
			)
		local cx = xFn(zCenter, i)
		local cy = yFn(zCenter, sampleIdx)
		if prevY ~= nil and actualCount < count then
			cy = math.clamp(cy, prevY - 6.5, prevY + 6.0)
		end
		prevY = cy
		addFlushSegment(
			parent,
			string.format("%s_%d", namePrefix, i),
			Vector3.new(cx, cy, zA),
			Vector3.new(cx, cy, zB),
			width,
			topColor,
			topMat,
			false,
			neonRailColor,
			0
		)
		TrackDetailKit.AddPedestal(
			parent,
			detailThemeId,
			Vector3.new(cx, cy - DECK_THICKNESS, zCenter),
			width,
			padLen
		)
		for _, dz in { padLen * 0.42, padLen * 0.16 } do
			TrackDetailKit.AddDeckInlay(
				parent,
				detailThemeId,
				CFrame.new(cx, cy, zCenter + dz),
				width
			)
		end
		local propSide = if i % 2 == 0 then 1 else -1
		TrackDetailKit.AddRoadsideProp(
			parent,
			detailThemeId,
			CFrame.new(cx, cy, zCenter - padLen * 0.2),
			width * 0.5,
			propSide,
			i
		)
		-- Every second pad has a low block on one half: land, then steer past it or jump it
		if i % 2 == 0 and i < actualCount and padLen >= PAD_BLOCK_MIN_LEN then
			local side = if i % 4 == 0 then 1 else -1
			TrackDetailKit.AddHurdle(
				parent,
				detailThemeId,
				CFrame.new(cx + side * width * 0.33, cy, zA - padLen * 0.39),
				width * PAD_BLOCK_SHARE
			)
		end
		if i < actualCount then
			addBoostAtCF(
				parent,
				CFrame.new(cx, cy, zB + math.min(8, padLen * 0.28)),
				math.min(14, padLen * 0.45),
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

	TrackDetailKit.AddWallRunSupports(
		parent,
		detailThemeId,
		cf,
		length,
		height,
		sideSign,
		laneHalfWidth
	)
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

	TrackDetailKit.AddOutrigger(parent, detailThemeId, cf, width * 0.5, width * 0.5 + 1.1, 3.6)
	for i, sx in { -1, 1 } do
		TrackDetailKit.AddProp(
			parent,
			detailThemeId,
			cf * CFrame.new(sx * width * 0.36, totalH + 1.0, 0),
			i
		)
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
	midZ: number
)
	local len = PART_LEN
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

-- =============================================================================
-- [M12-09..11] BIOME WALL KIT — shared shapes for the hero side walls (decor only, no collisions).
-- Local frame: `d` = studs out from the wall face toward the track, `y` = world height, `dz` = offset from biome center.
-- Keep d <= 52 so decor never reaches the track lanes, and |dz| <= 150 so it stays inside its own biome slot.
-- =============================================================================
type WallOpts = {
	Neon: boolean?,
	Shadow: boolean?,
	Studs: boolean?,
	Rot: CFrame?,
	Mat: Enum.Material?,
	Shape: Enum.PartType?,
}

local function makeWallKit(
	parent: Instance,
	name: string,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local model = Instance.new("Model")
	model.Name = name .. (if sideSign < 0 then "Left" else "Right")
	local faceX = wallX - sideSign * 16
	local upright = CFrame.Angles(0, 0, math.pi * 0.5)
	local K = { SideSign = sideSign }

	function K.at(d: number, y: number, dz: number): CFrame
		return CFrame.new(faceX - sideSign * d, y, midZ + dz)
	end
	local function place(
		partName: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		opts: WallOpts?
	)
		local o: WallOpts = opts or {}
		makePart({
			Name = partName,
			Size = size,
			CFrame = cf,
			Color = color,
			Material = if o.Neon
				then Enum.Material.Neon
				else (o.Mat or Enum.Material.SmoothPlastic),
			Shape = o.Shape,
			StudsAll = o.Studs,
			CanCollide = false,
			CanQuery = false,
			CastShadow = o.Shadow == true,
			Parent = model,
		})
	end
	-- Box centered on (d, y, dz); size = depth x height x width
	function K.box(
		partName: string,
		d: number,
		y: number,
		dz: number,
		depth: number,
		h: number,
		w: number,
		color: Color3,
		opts: WallOpts?
	)
		local rot = if opts and opts.Rot then opts.Rot else CFrame.identity
		place(partName, Vector3.new(depth, h, w), K.at(d, y, dz) * rot, color, opts)
	end
	-- Flat disc facing the track
	function K.disc(
		partName: string,
		d: number,
		y: number,
		dz: number,
		dia: number,
		color: Color3,
		neon: boolean?
	)
		place(
			partName,
			Vector3.new(1.2, dia, dia),
			K.at(d, y, dz),
			color,
			{ Neon = neon, Shape = Enum.PartType.Cylinder }
		)
	end
	-- Upright cylinder from y0 up to y0 + h
	function K.column(
		partName: string,
		d: number,
		y0: number,
		dz: number,
		h: number,
		dia: number,
		color: Color3,
		opts: WallOpts?
	)
		local o = table.clone(opts or {}) :: WallOpts
		o.Shape = Enum.PartType.Cylinder
		place(partName, Vector3.new(h, dia, dia), K.at(d, y0 + h * 0.5, dz) * upright, color, o)
	end
	function K.ball(
		partName: string,
		d: number,
		y: number,
		dz: number,
		dia: number,
		color: Color3,
		neon: boolean?
	)
		place(
			partName,
			Vector3.new(dia, dia, dia),
			K.at(d, y, dz),
			color,
			{ Neon = neon, Shape = Enum.PartType.Ball }
		)
	end
	-- Triangular prism with its apex up, standing on (d, y0, dz); rotate by pi around X to hang it down
	function K.spike(
		partName: string,
		d: number,
		y0: number,
		dz: number,
		h: number,
		w: number,
		depth: number,
		color: Color3,
		opts: WallOpts?
	)
		local o: WallOpts = opts or {}
		local pivot = K.at(d, y0, dz) * (o.Rot or CFrame.identity)
		for _, s in { -1, 1 } do
			local turn = if s > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
			makeWedge({
				Name = partName,
				Size = Vector3.new(depth, h, w * 0.5),
				CFrame = pivot * CFrame.new(0, h * 0.5, s * w * 0.25) * turn,
				Color = color,
				Material = if o.Neon
					then Enum.Material.Neon
					else (o.Mat or Enum.Material.SmoothPlastic),
				CastShadow = o.Shadow == true,
				Parent = model,
			})
		end
	end
	-- Crystal shard: square shaft with a pointed tip, leaning by `lean` radians along the wall
	function K.crystal(
		d: number,
		y0: number,
		dz: number,
		h: number,
		w: number,
		lean: number,
		color: Color3,
		neon: boolean?
	)
		local rot = CFrame.Angles(lean, 0, 0)
		local shaft = h * 0.68
		place(
			"CrystalShaft",
			Vector3.new(w, shaft, w),
			K.at(d, y0, dz) * rot * CFrame.new(0, shaft * 0.5, 0),
			color,
			{ Neon = neon }
		)
		local tip = rot * CFrame.new(0, shaft, 0)
		K.spike("CrystalTip", d, y0, dz, h - shaft, w, w, color, { Neon = neon, Rot = tip })
	end
	-- Smooth tapered tube through { d, y, dz, diameter } points (horns, tentacles, necks, trunks)
	function K.chain(partName: string, points: { { number } }, color: Color3, opts: WallOpts?)
		for i, p in points do
			local a = K.at(p[1], p[2], p[3])
			local o = table.clone(opts or {}) :: WallOpts
			o.Shape = Enum.PartType.Ball
			place(partName, Vector3.new(p[4], p[4], p[4]), a, color, o)
			local q = points[i + 1]
			if q then
				local b = K.at(q[1], q[2], q[3])
				local dia = (p[4] + q[4]) * 0.5
				local size = Vector3.new((b.Position - a.Position).Magnitude, dia, dia)
				local cf = CFrame.lookAt((a.Position + b.Position) * 0.5, b.Position)
					* CFrame.Angles(0, math.pi * 0.5, 0)
				local c = table.clone(o)
				c.Shape = Enum.PartType.Cylinder
				place(partName, size, cf, color, c)
			end
		end
	end
	-- Chunky studded tree matching the track's blocky style
	function K.tree(
		d: number,
		y0: number,
		dz: number,
		s: number,
		trunk: Color3,
		leafA: Color3,
		leafB: Color3
	)
		K.box("WallTreeTrunk", d, y0 + 6 * s, dz, 3 * s, 12 * s, 3 * s, trunk)
		K.box("WallTreeLeaf", d, y0 + 13 * s, dz, 12 * s, 6 * s, 13 * s, leafA, { Studs = true })
		K.box(
			"WallTreeLeaf",
			d + 1.5 * s,
			y0 + 16.5 * s,
			dz + 3 * s,
			8 * s,
			5 * s,
			8 * s,
			leafB,
			{ Studs = true }
		)
		K.box(
			"WallTreeLeaf",
			d,
			y0 + 19 * s,
			dz - s,
			7 * s,
			4.5 * s,
			7.5 * s,
			leafA,
			{ Studs = true }
		)
	end
	-- Waterfall / lavafall: sheet, bright streaks, round pool & foam
	function K.fall(
		dz: number,
		topY: number,
		w: number,
		sheet: Color3,
		streak: Color3,
		stone: Color3,
		neonSheet: boolean?
	)
		local h = topY - WORLD_FLOOR_Y - 2
		K.box("WallFallSheet", 8, topY - h * 0.5, dz, 3, h, w, sheet, { Neon = neonSheet })
		for i, off in { -0.32, 0.02, 0.33 } do
			local sh = h * (if i == 2 then 0.96 else 0.8)
			K.box(
				"WallFallStreak",
				9.4,
				topY - sh * 0.5,
				dz + off * w,
				1,
				sh,
				w * 0.09,
				streak,
				{ Neon = true }
			)
		end
		K.column("WallFallPool", 13, WORLD_FLOOR_Y, dz, 5, w * 2.1, stone, { Shadow = true })
		K.column(
			"WallFallPoolTop",
			13,
			WORLD_FLOOR_Y + 4.4,
			dz,
			1.4,
			w * 1.85,
			sheet,
			{ Neon = neonSheet }
		)
		for i = -1, 1 do
			K.ball(
				"WallFallFoam",
				11,
				WORLD_FLOOR_Y + 6.5,
				dz + i * w * 0.32,
				w * (0.42 - math.abs(i) * 0.1),
				streak,
				neonSheet
			)
		end
	end
	function K.finish()
		model.Parent = parent
	end
	return K
end

-- Deterministic 0..1 pseudo-random so rebuilds always look identical
local function wallHash(i: number): number
	return (i * 37 % 17) / 16
end

-- HELL: horned demon-face gate, basalt columns, lavafalls & spiked watchtowers
local function addHellWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "HellFortress", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local rock, dark, black =
		Color3.fromRGB(158, 54, 42), Color3.fromRGB(88, 34, 34), Color3.fromRGB(34, 14, 20)
	local lava, hot, bone =
		Color3.fromRGB(226, 50, 0), Color3.fromRGB(255, 138, 0), Color3.fromRGB(236, 214, 176)

	K.box("HellWallLower", -17, 2, 0, 34, 76, 300, dark, { Studs = true, Shadow = true })
	K.box("HellWallUpper", -56, 19, 0, 36, 110, 300, black, { Studs = true, Shadow = true })
	K.box("HellLavaSeam", -16, 40.8, 0, 35, 1.8, 300, lava, { Neon = true })
	K.box("HellLavaSeam", -56, 74.6, 0, 37, 1.6, 300, lava, { Neon = true })

	-- Uneven basalt columns, every third one with a glowing cap
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		if math.abs(dz) > 44 then
			local h, depth = 30 + wallHash(i) * 40, 4 + wallHash(i + 5) * 5
			K.box(
				"HellBasalt",
				depth * 0.5,
				F + h * 0.5,
				dz,
				depth,
				h,
				11.6,
				if i % 2 == 0 then rock else dark,
				{ Shadow = true }
			)
			if i % 3 == 0 then
				K.box(
					"HellBasaltCap",
					depth * 0.5,
					F + h + 0.5,
					dz,
					depth + 0.6,
					1.2,
					12,
					hot,
					{ Neon = true }
				)
			end
		end
	end

	-- Lavafalls pouring out of fanged stone maws
	for _, dz in { -118, -68, 68, 118 } do
		K.fall(dz, 36, 13, lava, hot, black, true)
		K.box("HellMaw", 7, 39, dz, 12, 9, 21, rock, { Shadow = true })
		for t = -1, 1 do
			K.spike(
				"HellMawFang",
				13.4,
				36,
				dz + t * 6,
				8,
				4.4,
				2,
				bone,
				{ Rot = CFrame.Angles(math.pi, 0, 0) }
			)
		end
		for _, s in { -1, 1 } do
			K.box(
				"HellMawEye",
				13.2,
				40.6,
				dz + s * 5.4,
				1,
				2.4,
				5,
				hot,
				{ Neon = true, Rot = CFrame.Angles(-s * 0.35, 0, 0) }
			)
		end
	end

	-- GIANT DEMON FACE GATE
	K.box("DemonSkull", 6, 26, 0, 22, 62, 66, rock, { Studs = true, Shadow = true })
	K.box("DemonCrown", 4, 60, 0, 18, 10, 52, dark, { Studs = true, Shadow = true })
	K.box("DemonJaw", 8, -26, 0, 26, 20, 58, dark, { Studs = true, Shadow = true })
	K.box("DemonThroat", 4, -10, 0, 18, 16, 56, black)
	K.box("DemonMouthGlow", 14, -10, 0, 1.6, 16, 48, lava, { Neon = true })
	K.box("DemonMouthCore", 14.8, -11, 0, 1.4, 9, 34, hot, { Neon = true })
	for t = 0, 5 do
		local dz = -20 + t * 8
		local fang = if t == 0 or t == 5 then 15 else 9
		K.spike(
			"DemonFangUpper",
			18,
			-4,
			dz,
			fang,
			6.6,
			3,
			bone,
			{ Rot = CFrame.Angles(math.pi, 0, 0) }
		)
	end
	for t = 0, 4 do
		K.spike("DemonFangLower", 20, -16.5, -16 + t * 8, 8, 6, 3, bone)
	end
	for _, s in { -1, 1 } do
		local tilt = CFrame.Angles(-s * 0.36, 0, 0)
		K.box("DemonSocket", 17.2, 31, s * 16, 1.4, 17, 25, black, { Rot = tilt })
		K.box("DemonEye", 18, 30, s * 16, 1.4, 9, 19, hot, { Neon = true, Rot = tilt })
		K.box("DemonPupil", 18.8, 30, s * 14, 1.4, 8.4, 3, black, { Rot = tilt })
		K.box("DemonBrow", 19, 40, s * 17, 7, 8, 31, dark, { Rot = tilt, Shadow = true })
		K.box(
			"DemonCheek",
			17.5,
			11,
			s * 25,
			6,
			9,
			17,
			dark,
			{ Rot = CFrame.Angles(s * 0.45, 0, 0), Shadow = true }
		)
		K.spike("DemonNostril", 17.4, 9, s * 4.6, 8, 5, 1.4, black)
		K.chain("DemonHorn", {
			{ 6, 50, s * 30, 17 },
			{ 6, 60, s * 46, 15 },
			{ 7, 76, s * 56, 12 },
			{ 10, 94, s * 57, 8.5 },
			{ 15, 108, s * 50, 5 },
			{ 19, 116, s * 42, 1.6 },
		}, bone, { Shadow = true })
		K.chain(
			"DemonTusk",
			{ { 19, -23, s * 25, 8 }, { 23, -12, s * 30, 6 }, { 25, 1, s * 30, 2 } },
			bone
		)
	end
	K.spike("DemonBrowGem", 14, 56, 0, 13, 11, 2, hot, { Neon = true })
	K.spike(
		"DemonBrowGem",
		14,
		56,
		0,
		9,
		11,
		2,
		hot,
		{ Neon = true, Rot = CFrame.Angles(math.pi, 0, 0) }
	)

	-- Spiked watchtowers
	for _, s in { -1, 1 } do
		for _, t in { { Z = 92, Top = 92, W = 19 }, { Z = 136, Top = 108, W = 23 } } do
			local dz = s * t.Z
			K.column("HellTower", -30, 40, dz, t.Top - 40, t.W, dark, { Shadow = true })
			K.column("HellTowerBand", -30, t.Top - 20, dz, 2.4, t.W + 1.4, lava, { Neon = true })
			K.column("HellTowerCrown", -30, t.Top - 4, dz, 7, t.W + 5, rock, { Shadow = true })
			K.box(
				"HellTowerWindow",
				-30 + t.W * 0.5,
				t.Top - 32,
				dz,
				1.6,
				12,
				4.4,
				hot,
				{ Neon = true }
			)
			for k = -1, 1 do
				K.spike(
					"HellTowerMerlon",
					-30 + t.W * 0.5,
					t.Top + 3,
					dz + k * t.W * 0.42,
					9,
					6,
					3.5,
					rock
				)
			end
			K.spike(
				"HellTowerRoof",
				-30,
				t.Top + 3,
				dz,
				32,
				t.W * 0.86,
				5,
				black,
				{ Shadow = true }
			)
			K.spike(
				"HellTowerRoof",
				-30,
				t.Top + 3,
				dz,
				32,
				t.W * 0.86,
				5,
				black,
				{ Rot = CFrame.Angles(0, math.pi * 0.5, 0) }
			)
			K.ball("HellTowerOrb", -30, t.Top + 35, dz, 4.4, hot, true)
		end
		-- Fire braziers on the lower battlement
		for _, off in { 54, 74, 112 } do
			local dz = s * off
			K.column("HellBrazier", -7, 41, dz, 7, 4, black)
			K.column("HellBrazierBowl", -7, 48, dz, 3, 9.6, rock)
			K.spike("HellFlame", -7, 50.6, dz, 15, 8, 3, lava, { Neon = true })
			K.spike("HellFlame", -5.4, 50.6, dz + 1.4, 9, 5, 2, hot, { Neon = true })
		end
	end
	-- Jagged obsidian skyline with ember shards
	for i = 0, 13 do
		local dz = -139 + i * 21.4
		local h = 18 + wallHash(i * 3) * 30
		K.spike("HellObsidian", -58, 75, dz, h, 20, 12, black, { Shadow = true })
		if i % 2 == 1 then
			K.crystal(-46, 74, dz - 7, 17, 4.4, 0.22, lava, true)
		end
	end
	K.finish()
end

-- SHADOW REALM: colossal watching eye, gothic lancets, void tentacles, floating isles & crescent moon
local function addShadowRealmWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "ShadowCathedral", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local stone, dark, black =
		Color3.fromRGB(78, 52, 124), Color3.fromRGB(44, 28, 74), Color3.fromRGB(16, 9, 30)
	local violet, magenta, pale =
		Color3.fromRGB(112, 18, 224), Color3.fromRGB(206, 16, 186), Color3.fromRGB(150, 104, 240)

	K.box("ShadowWallLower", -17, 3, 0, 34, 78, 300, dark, { Studs = true, Shadow = true })
	K.box("ShadowWallUpper", -56, 19, 0, 36, 110, 300, black, { Studs = true, Shadow = true })
	K.box("ShadowPlinth", 3, F + 5, 0, 6, 10, 300, stone, { Shadow = true })
	K.box("ShadowCornice", -14, 43, 0, 34, 3, 300, stone, { Shadow = true })
	K.box("ShadowGlowLine", 3.4, 41, 0, 1, 1.2, 300, violet, { Neon = true })

	for _, s in { -1, 1 } do
		-- Buttresses with needle pinnacles
		for _, off in { 53, 78, 103, 128, 146 } do
			local dz = s * off
			K.box("ShadowButtress", 4, 4, dz, 9, 80, 7, stone, { Shadow = true })
			K.box("ShadowButtressStep", 7, -14, dz, 8, 44, 7.6, dark, { Shadow = true })
			K.spike("ShadowPinnacle", 4, 44, dz, 24, 8, 5, stone, { Shadow = true })
			K.ball("ShadowPinnacleOrb", 4, 68, dz, 3, magenta, true)
		end
		-- Pointed stained-glass lancets
		for i, off in { 65.5, 90.5, 115.5 } do
			local dz = s * off
			local glow = if i % 2 == 0 then magenta else violet
			K.box("ShadowLancetFrame", 0.6, -2, dz, 1.6, 40, 16, stone)
			K.spike("ShadowLancetFrame", 0.6, 18, dz, 19, 16, 1.6, stone)
			K.box("ShadowLancetInset", 1.2, -2, dz, 1.6, 38, 13, black)
			K.spike("ShadowLancetInset", 1.2, 17, dz, 15, 13, 1.6, black)
			for _, p in { -1, 1 } do
				K.box(
					"ShadowLancetGlass",
					1.8,
					-3,
					dz + p * 2.9,
					1.6,
					34,
					4.6,
					glow,
					{ Neon = true }
				)
				K.spike(
					"ShadowLancetGlass",
					1.8,
					14,
					dz + p * 2.9,
					5,
					4.6,
					1.6,
					glow,
					{ Neon = true }
				)
			end
			K.disc("ShadowLancetRose", 2.2, 22, dz, 5, pale, true)
			K.box("ShadowLancetBar", 2.4, -4, dz, 1.2, 1.4, 12, stone)
		end
		-- Crystal clusters growing out of the abyss
		for _, off in { 60, 96, 130 } do
			local dz = s * off
			K.crystal(15, F - 1, dz, 32, 7, 0.06, violet, true)
			K.crystal(18, F - 1, dz + 7, 21, 5.4, 0.4, magenta, true)
			K.crystal(17, F - 1, dz - 7, 23, 5.4, -0.36, stone, false)
			K.crystal(22, F - 1, dz - 2, 13, 4.4, -0.16, pale, true)
		end
		-- Void tentacles curling around the eye
		K.chain("ShadowTentacle", {
			{ 26, F - 2, s * 66, 15 },
			{ 28, -18, s * 58, 13 },
			{ 27, -2, s * 60, 11 },
			{ 25, 14, s * 70, 9 },
			{ 24, 28, s * 72, 7 },
			{ 25, 38, s * 64, 5 },
			{ 27, 38, s * 56, 3.4 },
			{ 28, 32, s * 54, 2 },
		}, black, { Shadow = true })
		for i, p in { { -18, 58 }, { -2, 60 }, { 14, 70 }, { 28, 72 } } do
			K.ball("ShadowSucker", 33 - i * 0.7, p[1], s * p[2], 5.4 - i * 0.7, magenta, true)
		end
		-- Needle spires on the skyline
		for i, off in { 50, 82, 110, 138 } do
			local dz, dia = s * off, 15 - i
			local top = if i == 1 then 104 elseif i % 2 == 0 then 84 else 96
			K.column("ShadowSpire", -34, 44, dz, top - 44, dia, dark, { Shadow = true })
			K.column("ShadowSpireRing", -34, top - 3, dz, 4, dia + 4, stone)
			K.box(
				"ShadowSpireWindow",
				-34 + dia * 0.5,
				top - 15,
				dz,
				1.4,
				12,
				3.4,
				magenta,
				{ Neon = true }
			)
			K.spike("ShadowSpireRoof", -34, top + 1, dz, 38, dia + 1, 5, stone, { Shadow = true })
			K.spike(
				"ShadowSpireRoof",
				-34,
				top + 1,
				dz,
				38,
				dia + 1,
				5,
				stone,
				{ Rot = CFrame.Angles(0, math.pi * 0.5, 0) }
			)
		end
		-- Floating void isles
		for i, off in { 66, 98, 126 } do
			local dz, y = s * off, 78 + (i % 2) * 12
			K.column("ShadowIsleStem", -2, WORLD_FLOOR_Y, dz, y - 8 - WORLD_FLOOR_Y, 4.4, dark)
			K.column("ShadowIsleTop", -2, y, dz, 3.4, 18, stone)
			K.spike(
				"ShadowIsleRoot",
				-2,
				y,
				dz,
				17,
				16,
				9,
				dark,
				{ Rot = CFrame.Angles(math.pi, 0, 0) }
			)
			K.crystal(-2, y + 3, dz + 2, 13, 4, 0.16, violet, true)
			K.crystal(-1, y + 3, dz - 3.4, 8, 3, -0.3, magenta, true)
		end
	end

	-- THE WATCHING EYE
	K.box("ShadowEyeWall", 2, 18, 0, 8, 108, 94, dark, { Studs = true, Shadow = true })
	K.spike("ShadowEyeGable", 2, 72, 0, 34, 98, 9, stone, { Shadow = true })
	K.spike("ShadowEyeGable", 3, 72, 0, 25, 74, 9, black)
	K.disc("ShadowGableRose", 8, 80, 0, 13, magenta, true)
	for k = 0, 15 do
		local a = k * math.pi / 8
		local rot = CFrame.Angles(a, 0, 0) * CFrame.new(0, 38, 0)
		K.spike(
			"ShadowEyeLash",
			6.6,
			20,
			0,
			if k % 2 == 0 then 16 else 10,
			9,
			2.4,
			if k % 2 == 0 then stone else violet,
			{
				Rot = rot,
				Neon = k % 2 == 1,
			}
		)
	end
	for i, ring in
		{
			{ 80, stone, false },
			{ 73, black, false },
			{ 69, violet, true },
			{ 63, black, false },
			{ 55, magenta, true },
			{ 47, violet, true },
			{ 36, black, false },
			{ 31, pale, true },
		} :: { { any } }
	do
		K.disc("ShadowEyeRing", 6.8 + i * 0.4, 20, 0, ring[1], ring[2], ring[3])
	end
	K.box("ShadowEyePupil", 10.8, 20, 0, 1.4, 22, 9, black)
	K.spike("ShadowEyePupil", 10.8, 31, 0, 12, 9, 1.4, black)
	K.spike("ShadowEyePupil", 10.8, 9, 0, 12, 9, 1.4, black, { Rot = CFrame.Angles(math.pi, 0, 0) })
	K.disc("ShadowEyeGlint", 10.6, 31, -10, 6, Color3.fromRGB(255, 240, 255), true)

	-- Crescent moon above the gable
	local moon = {}
	for k = 0, 10 do
		local a = math.rad(-65 + k * 23)
		table.insert(
			moon,
			{ -58, 138 + math.sin(a) * 22, math.cos(a) * 22, 1.5 + math.sin(k / 10 * math.pi) * 11 }
		)
	end
	K.chain("ShadowMoon", moon, pale, { Neon = true })
	K.finish()
end

-- PREHISTORIC FOREST: friendly long-neck dinosaur, jungle cliffs, waterfalls, fossils, nest & volcano
local function addPrehistoricWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "PrehistoricJungle", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local earth, clay, deep =
		Color3.fromRGB(150, 98, 58), Color3.fromRGB(182, 126, 76), Color3.fromRGB(104, 66, 44)
	local grass, moss, lime =
		Color3.fromRGB(74, 192, 58), Color3.fromRGB(44, 142, 62), Color3.fromRGB(142, 226, 74)
	local trunk, bone = Color3.fromRGB(118, 74, 42), Color3.fromRGB(240, 226, 192)
	local dino, dinoDark, belly =
		Color3.fromRGB(48, 168, 172), Color3.fromRGB(28, 116, 136), Color3.fromRGB(150, 226, 200)
	local water, foam, stone =
		Color3.fromRGB(84, 196, 255), Color3.fromRGB(222, 244, 255), Color3.fromRGB(122, 124, 116)
	local lava, hot = Color3.fromRGB(226, 50, 0), Color3.fromRGB(255, 138, 0)

	K.box("JungleCliffLower", -17, 1, 0, 34, 74, 300, earth, { Studs = true, Shadow = true })
	K.box("JungleCliffUpper", -56, 18, 0, 36, 108, 300, deep, { Studs = true, Shadow = true })
	K.box("JungleStrata", 0.6, -8, 0, 2, 7, 300, clay, { Studs = true })
	K.box("JungleStrata", 0.6, 16, 0, 2, 4.4, 300, deep)
	K.box("JungleTurf", -15.5, 40, 0, 37, 5, 300, grass, { Studs = true, Shadow = true })
	K.box("JungleTurf", -54.5, 74, 0, 39, 5, 300, moss, { Studs = true, Shadow = true })
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		local drop = 5 + wallHash(i) * 12
		K.box(
			"JungleOverhang",
			3.4,
			40 - drop * 0.5,
			dz,
			2.6,
			drop,
			11.8,
			if i % 2 == 0 then grass else moss,
			{ Studs = true }
		)
		-- Rounded boulders & fern fans along the base
		if i % 2 == 0 then
			K.ball(
				"JungleBoulder",
				5,
				F + 3,
				dz * 0.95,
				13 + wallHash(i + 3) * 8,
				if i % 4 == 0 then stone else clay
			)
		else
			for f = -1, 1 do
				K.spike(
					"JungleFern",
					9 + math.abs(f),
					F,
					dz * 0.95 + f * 2,
					17 - math.abs(f) * 3,
					5,
					1.6,
					if f == 0 then lime else grass,
					{
						Rot = CFrame.Angles(f * 0.55, 0, 0),
					}
				)
			end
		end
	end
	for _, dz in { -112, 92 } do
		K.fall(dz, 42, 17, water, foam, stone)
		for _, s in { -1, 1 } do
			K.ball("JungleFallRock", 7, 40, dz + s * 12, 12, stone)
			K.ball("JungleFallRock", 9, -24, dz + s * 14, 14, stone)
		end
	end
	-- Hanging flower vines
	for i, dz in { -138, -88, -74, 68, 116, 142 } do
		local length = 30 + wallHash(i) * 18
		K.box("JungleVine", 5, 40 - length * 0.5, dz, 1.2, length, 1.6, moss)
		for k = 1, 3 do
			local y = 40 - length * k / 3
			K.ball(
				"JungleVineLeaf",
				5.6,
				y,
				dz + (k % 2 - 0.5) * 3,
				3.4,
				if k == 3 then Color3.fromRGB(255, 108, 150) else lime
			)
		end
	end

	-- THE LONG-NECK DINOSAUR
	for _, leg in { { 11, -20 }, { 25, -16 }, { 11, 14 }, { 25, 18 } } do
		K.column("DinoLeg", leg[1], F, leg[2], 30, 11, dinoDark, { Shadow = true })
		K.column("DinoFoot", leg[1] + 0.6, F, leg[2], 4, 13.4, dino)
	end
	K.chain(
		"DinoBody",
		{ { 18, -2, -18, 28 }, { 18, 1, -2, 34 }, { 18, 1, 14, 29 } },
		dino,
		{ Shadow = true }
	)
	K.ball("DinoBelly", 19.5, -6, -1, 31, belly)
	K.chain("DinoNeck", {
		{ 18, 6, 22, 22 },
		{ 18, 22, 34, 16 },
		{ 18, 42, 42, 13 },
		{ 19, 62, 44, 11.5 },
	}, dino, { Shadow = true })
	K.chain("DinoHead", { { 20, 70, 45, 16 }, { 22, 67, 57, 11.5 } }, dino, { Shadow = true })
	K.chain("DinoTail", {
		{ 18, -4, -30, 21 },
		{ 18, -10, -46, 14 },
		{ 19, -14, -62, 8.5 },
		{ 21, -12, -76, 4.5 },
		{ 22, -5, -86, 1.8 },
	}, dino, { Shadow = true })
	K.ball("DinoEye", 26.4, 73, 47, 5, Color3.fromRGB(255, 255, 255))
	K.ball("DinoPupil", 28, 73.2, 48, 2.9, Color3.fromRGB(24, 26, 34))
	K.ball("DinoNostril", 26.6, 69, 60.4, 1.5, dinoDark)
	K.box("DinoSmile", 27.4, 64.8, 56, 1, 1, 8, dinoDark, { Rot = CFrame.Angles(-0.2, 0, 0) })
	K.ball("DinoCheek", 26.8, 67.6, 50, 3.4, Color3.fromRGB(255, 150, 160))
	for i, p in
		{
			{ 16.5, -20 },
			{ 19.6, -8 },
			{ 19.4, 6 },
			{ 22, 21 },
			{ 34, 30 },
			{ 52, 38 },
			{ 72, 38 },
		}
	do
		K.spike(
			"DinoBackPlate",
			18,
			p[1] - 5,
			p[2],
			13 - i * 0.7,
			9 - i * 0.5,
			2.6,
			Color3.fromRGB(255, 148, 60)
		)
	end
	for i, p in { { 6, -14 }, { 11, -2 }, { 4, 8 }, { 9, 16 }, { -1, -24 } } do
		K.ball("DinoSpot", 28.4, p[1], p[2], 7.5 - i * 0.4, dinoDark)
	end

	-- Fossil rib cage weathering out of the cliff + a nest of giant eggs
	K.chain("FossilSpine", { { 3, 14, 112, 5 }, { 4, 18, 126, 5.6 }, { 3, 15, 142, 4 } }, bone)
	for i = 0, 4 do
		local dz = 114 + i * 6.6
		K.chain("FossilRib", {
			{ 5, 15, dz, 3 },
			{ 10, 6, dz + 1, 2.8 },
			{ 10, -5, dz + 1.6, 2.4 },
			{ 6, -13, dz + 1, 1.4 },
		}, bone)
	end
	K.column("DinoNest", 21, F, -138, 6, 22, trunk, { Shadow = true })
	K.column("DinoNestStraw", 21, F + 5, -138, 2, 18.6, Color3.fromRGB(222, 184, 96))
	for i, e in { { 18, -143, 10 }, { 18, -133, 9 }, { 26, -138, 9.4 } } do
		K.ball("DinoEgg", e[1], F + 10, e[2], e[3], if i == 2 then belly else bone)
		K.ball(
			"DinoEggSpot",
			e[1] + e[3] * 0.32,
			F + 12,
			e[2] + 1,
			3.6,
			if i == 2 then dino else Color3.fromRGB(255, 148, 60)
		)
	end

	-- Layered jungle canopy
	for i, dz in { -134, -92, -66, -40, 70, 118, 139 } do
		K.tree(-12, 42, dz, 1.15 + wallHash(i) * 0.4, trunk, grass, lime)
	end
	for i, dz in { -132, -104, -82, 48, 76, 104, 132 } do
		K.tree(-50, 76, dz, 1.6 + wallHash(i + 4) * 0.5, trunk, moss, grass)
	end

	-- Smoking volcano on the horizon
	for i = 0, 5 do
		K.column(
			"VolcanoCone",
			-62,
			40 + i * 16,
			-14,
			17,
			88 - i * 12,
			if i % 2 == 0 then deep else Color3.fromRGB(86, 58, 50),
			{ Shadow = true }
		)
	end
	K.column("VolcanoCrater", -62, 136, -14, 3, 23, hot, { Neon = true })
	for _, flow in { { -20, -26 }, { -6, 2 } } do
		K.chain("VolcanoLava", {
			{ -50, 137, flow[1], 7 },
			{ -42, 121, flow[1], 6 },
			{ -30, 104, flow[2], 5.4 },
			{ -23, 88, flow[2], 4 },
		}, lava, { Neon = true })
	end
	for i, p in { { 148, -12, 20 }, { 160, -2, 26 }, { 174, 12, 32 }, { 184, 32, 26 } } do
		K.ball(
			"VolcanoSmoke",
			-62,
			p[1],
			p[2],
			p[3],
			Color3.fromRGB(196 + i * 8, 190 + i * 9, 192 + i * 9)
		)
	end
	K.finish()
end

-- WINTER: giant top-hat snowman, frozen falls, icicle eaves, cozy cabins, snowy pines & alpine peaks
local function addWinterWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "WinterWonderland", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local ice, iceDeep, frost =
		Color3.fromRGB(126, 182, 226), Color3.fromRGB(82, 134, 192), Color3.fromRGB(176, 222, 250)
	local snow, shade = Color3.fromRGB(246, 250, 255), Color3.fromRGB(212, 228, 246)
	local log, logDark, coal =
		Color3.fromRGB(138, 86, 52), Color3.fromRGB(94, 58, 40), Color3.fromRGB(34, 36, 48)
	local red, green, carrot =
		Color3.fromRGB(214, 46, 58), Color3.fromRGB(42, 138, 92), Color3.fromRGB(255, 132, 34)
	local glowIce, glowWarm = Color3.fromRGB(16, 138, 214), Color3.fromRGB(255, 142, 20)

	K.box("WinterCliffLower", -17, 1, 0, 34, 74, 300, ice, { Studs = true, Shadow = true })
	K.box("WinterCliffUpper", -56, 18, 0, 36, 108, 300, iceDeep, { Studs = true, Shadow = true })
	K.box("WinterSnowCap", -15, 40.5, 0, 38, 6, 300, snow, { Studs = true, Shadow = true })
	K.box("WinterSnowCap", -54, 74.5, 0, 40, 6, 300, snow, { Studs = true, Shadow = true })
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		local drop = 4 + wallHash(i) * 7
		K.box(
			"WinterSnowDrip",
			3,
			38.5 - drop * 0.5,
			dz,
			3,
			drop,
			11.6,
			if i % 2 == 0 then snow else shade
		)
		if math.abs(dz) > 34 then
			K.spike(
				"WinterIcicle",
				3.4,
				39 - drop,
				dz - 3,
				9 + wallHash(i + 2) * 11,
				4,
				2.4,
				frost,
				{
					Rot = CFrame.Angles(math.pi, 0, 0),
				}
			)
			K.spike(
				"WinterIcicle",
				3.2,
				39 - drop,
				dz + 2.6,
				6 + wallHash(i + 7) * 8,
				3,
				2,
				frost,
				{
					Rot = CFrame.Angles(math.pi, 0, 0),
				}
			)
		end
		if i % 2 == 0 then
			K.ball(
				"WinterSnowdrift",
				7,
				F + 1,
				dz * 0.93,
				17 + wallHash(i + 1) * 7,
				if i % 4 == 0 then snow else shade
			)
		else
			K.box(
				"WinterIceFacet",
				1.4,
				-8 + wallHash(i) * 14,
				dz,
				3,
				26,
				8,
				frost,
				{ Rot = CFrame.Angles(0.12 * (i % 3 - 1), 0, 0) }
			)
		end
	end

	-- Frozen waterfalls lit from within
	for _, dz in { -64, 64 } do
		K.box("FrozenFall", 4, 4, dz, 4, 72, 20, glowIce, { Neon = true })
		for i, off in { -8.4, -4, 0.6, 5, 9 } do
			local h = 66 - wallHash(i * 2) * 22
			K.column(
				"FrozenFallPipe",
				6.4,
				41 - h,
				dz + off,
				h,
				5.6 - (i % 2),
				if i % 2 == 0 then snow else frost
			)
		end
		for i = -1, 1 do
			K.crystal(
				13,
				F,
				dz + i * 9,
				19 - math.abs(i) * 5,
				5,
				i * 0.25,
				if i == 0 then glowIce else frost,
				i == 0
			)
		end
	end

	-- Log cabins with warm windows, chimneys & string lights
	for _, dz in { -112, 112 } do
		for k = 0, 5 do
			K.box(
				"CabinLog",
				14,
				F + 3 + k * 4.4,
				dz,
				25,
				4.2,
				35 + (k % 2) * 1.6,
				if k % 2 == 0 then log else logDark,
				{ Shadow = true }
			)
		end
		K.spike("CabinGable", 14, F + 27, dz, 17, 35, 24, log, { Shadow = true })
		for _, s in { -1, 1 } do
			K.box(
				"CabinRoof",
				14,
				F + 38,
				dz + s * 11,
				30,
				4,
				29,
				snow,
				{ Rot = CFrame.Angles(s * 0.77, 0, 0), Shadow = true }
			)
			K.box("CabinWindowFrame", 27, F + 15, dz + s * 11, 1.4, 10.4, 10.4, logDark)
			K.box("CabinWindow", 27.6, F + 15, dz + s * 11, 1.4, 8, 8, glowWarm, { Neon = true })
			K.box("CabinWindowBar", 28.2, F + 15, dz + s * 11, 1, 8, 1, logDark)
		end
		K.box("CabinDoor", 27.4, F + 9, dz, 1.6, 17, 8.4, red)
		K.ball("CabinDoorWreath", 28.4, F + 13, dz, 4.6, green)
		K.box("CabinChimney", 8, F + 47, dz + 10, 7, 17, 7, Color3.fromRGB(150, 92, 84))
		K.box("CabinChimneySnow", 8, F + 56, dz + 10, 8.4, 2.4, 8.4, snow)
		for i, p in { { 63, 12, 8 }, { 71, 9, 11 } } do
			K.ball("CabinSmoke", 8, F + p[1], dz + p[2], p[3], if i == 1 then shade else snow)
		end
		for i = -3, 3 do
			local color = if i % 3 == 0 then red elseif i % 2 == 0 then glowWarm else glowIce
			K.ball("CabinLights", 26.8, F + 24.5 + math.abs(i) * 0.7, dz + i * 5, 2.4, color, true)
		end
	end

	-- THE GIANT SNOWMAN
	K.ball("SnowmanBase", 21, F + 21, 0, 50, snow)
	K.ball("SnowmanBody", 21, 18, 0, 37, snow)
	K.ball("SnowmanHead", 21, 46, 0, 28, snow)
	for _, s in { -1, 1 } do
		K.ball("SnowmanEye", 33.2, 50.6, s * 5, 4.6, coal)
		K.ball("SnowmanEyeGlint", 35, 51.8, s * 5 + 0.8, 1.4, snow, true)
		K.ball("SnowmanCheek", 32.4, 43.4, s * 8.4, 4.2, Color3.fromRGB(255, 170, 184))
		K.chain(
			"SnowmanArm",
			{ { 21, 24, s * 17, 4 }, { 24, 33, s * 31, 3.4 }, { 25, 45, s * 40, 2.8 } },
			logDark,
			{ Shadow = true }
		)
		K.chain("SnowmanFinger", { { 25, 44, s * 40, 2.4 }, { 25, 52, s * 45, 1.8 } }, logDark)
		K.chain("SnowmanFinger", { { 25, 44, s * 40, 2.4 }, { 25, 53, s * 38, 1.8 } }, logDark)
		K.ball("SnowmanMitten", 25, 43, s * 39.6, 7.4, red)
	end
	K.chain(
		"SnowmanCarrot",
		{ { 34, 46.6, 0, 5 }, { 40, 46.2, 0, 3.4 }, { 46, 45.6, 0, 1.2 } },
		carrot
	)
	for i = -2, 2 do
		K.ball("SnowmanSmile", 33.6 - math.abs(i) * 0.7, 39 + i * i * 0.8, i * 2.9, 2, coal)
	end
	for i, y in { 27, 19, 11 } do
		K.ball("SnowmanButton", 39 - math.abs(i - 2) * 1.3, y, 0, 3.6, coal)
	end
	K.column("SnowmanScarf", 21, 31, 0, 6, 27, red, { Shadow = true })
	K.column("SnowmanScarfStripe", 21, 33, 0, 1.8, 27.8, snow)
	K.box("SnowmanScarfTail", 35, 20, 9, 2, 22, 7, red, { Rot = CFrame.Angles(-0.12, 0, 0) })
	K.box(
		"SnowmanScarfFringe",
		35.2,
		11,
		10,
		2.2,
		3,
		7.2,
		snow,
		{ Rot = CFrame.Angles(-0.12, 0, 0) }
	)
	K.column("SnowmanHatBrim", 21, 57, 0, 2.6, 34, coal, { Shadow = true })
	K.column("SnowmanHat", 21, 59, 0, 21, 22, coal, { Shadow = true })
	K.column("SnowmanHatBand", 21, 60, 0, 5, 22.8, red)
	for _, a in { -0.5, 0.5 } do
		K.box("SnowmanHolly", 32.8, 63, a * 7, 1.4, 4, 7, green, { Rot = CFrame.Angles(a, 0, 0) })
	end
	K.ball("SnowmanHollyBerry", 33.4, 63, 0, 3, red)

	-- Snow-laden pines on both ledges
	local function pine(d: number, y0: number, dz: number, s: number)
		K.column("PineTrunk", d, y0, dz, 19.4 * s, 2.6 * s, logDark)
		for k = 0, 2 do
			local y, dia = y0 + (4 + k * 5.4) * s, (13 - k * 3.4) * s
			K.column("PineBough", d, y, dz, 3.2 * s, dia, green, { Shadow = k == 0 })
			K.column("PineSnow", d, y + 3 * s, dz, 1.6 * s, dia * 0.84, snow)
		end
		K.spike("PineTip", d, y0 + 19 * s, dz, 6 * s, 4 * s, 3 * s, snow)
	end
	for i, dz in { -138, -90, -44, 44, 90, 138 } do
		pine(-13, 43, dz, 1.1 + wallHash(i) * 0.4)
	end
	for i, dz in { -128, -80, -30, 34, 78, 130 } do
		pine(-46, 77, dz, 1.35 + wallHash(i + 3) * 0.4)
	end
	-- Alpine peaks with snow caps
	for i, p in
		{ { -112, 64, 74 }, { -58, 88, 90 }, { 4, 72, 82 }, { 60, 94, 94 }, { 114, 66, 70 } }
	do
		local dz, h, w = p[1], p[2], p[3]
		K.spike(
			"AlpinePeak",
			-66,
			72,
			dz,
			h,
			w,
			12 + i,
			if i % 2 == 0 then iceDeep else ice,
			{ Shadow = true }
		)
		K.spike("AlpineSnow", -65, 72 + h * 0.56, dz, h * 0.46, w * 0.46, 13 + i, snow)
	end
	K.finish()
end

-- DEEP WATERS: friendly kraken, coral gardens, kelp forest, sunken columns, pearl clams & treasure
local function addDeepWatersWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "DeepReef", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local reef, reefDark, abyss =
		Color3.fromRGB(34, 102, 150), Color3.fromRGB(24, 74, 122), Color3.fromRGB(16, 46, 90)
	local sand, marble = Color3.fromRGB(226, 204, 150), Color3.fromRGB(190, 218, 216)
	local kelp, kelpLite = Color3.fromRGB(28, 148, 98), Color3.fromRGB(94, 204, 96)
	local coral, orange, purple =
		Color3.fromRGB(255, 92, 122), Color3.fromRGB(255, 148, 62), Color3.fromRGB(168, 88, 220)
	local kraken, krakenLite = Color3.fromRGB(226, 74, 116), Color3.fromRGB(255, 168, 176)
	local gold, bubble = Color3.fromRGB(255, 190, 50), Color3.fromRGB(176, 238, 255)
	local glowCyan, glowPink = Color3.fromRGB(0, 158, 206), Color3.fromRGB(214, 24, 110)

	K.box("ReefWallLower", -17, 5, 0, 34, 82, 300, reef, { Studs = true, Shadow = true })
	K.box("ReefWallUpper", -56, 21, 0, 36, 114, 300, abyss, { Studs = true, Shadow = true })
	K.box("ReefSandLedge", -15, 47, 0, 38, 4, 300, sand, { Studs = true, Shadow = true })
	for i = 0, 19 do
		local dz = -142.5 + i * 15
		-- Rounded rock shelves break up the flat trench wall
		K.ball(
			"ReefBoulder",
			-2,
			F + 8 + wallHash(i) * 52,
			dz * 0.95,
			17 + wallHash(i + 6) * 7,
			if i % 2 == 0 then reefDark else reef
		)
		local rim = 5 + wallHash(i * 5) * 22
		K.box(
			"ReefTrenchRim",
			-50,
			77 + rim * 0.5,
			dz,
			24,
			rim,
			15,
			if i % 3 == 0 then reefDark else abyss,
			{ Studs = true }
		)
	end

	-- Branching coral, brain coral & sea fans
	local function branchCoral(d: number, y0: number, dz: number, s: number, color: Color3)
		K.chain("CoralBranch", {
			{ d, y0, dz, 4 * s },
			{ d, y0 + 10 * s, dz, 3.4 * s },
			{ d, y0 + 19 * s, dz + 2 * s, 2.6 * s },
		}, color)
		K.chain("CoralBranch", {
			{ d, y0 + 6 * s, dz, 3 * s },
			{ d + 1, y0 + 12 * s, dz - 6 * s, 2.6 * s },
			{ d + 1, y0 + 19 * s, dz - 7 * s, 2 * s },
		}, color)
		K.chain("CoralBranch", {
			{ d, y0 + 8 * s, dz, 3 * s },
			{ d + 1, y0 + 13 * s, dz + 7 * s, 2.4 * s },
			{ d + 1, y0 + 18 * s, dz + 9 * s, 1.8 * s },
		}, color)
	end
	for i, dz in { -132, -84, 70, 126 } do
		branchCoral(13, F, dz, 1.35 + wallHash(i) * 0.3, if i % 2 == 0 then orange else coral)
	end
	for i, dz in { -118, -62, 50, 104 } do
		branchCoral(-10, 48, dz, 1.1, if i % 2 == 0 then purple else coral)
	end
	for i, dz in { -108, -72, 58, 92, 136 } do
		local color = if i % 2 == 0 then purple else orange
		K.ball("BrainCoral", 14, F + 4, dz, 15, color)
		K.ball("BrainCoral", 20, F + 2, dz + 7, 9, if i % 2 == 0 then coral else purple)
		K.disc("SeaFan", 3, F + 20, dz - 6, 19, color)
		K.disc("SeaFanCore", 3.6, F + 20, dz - 6, 13, if i % 2 == 0 then coral else krakenLite)
		K.box("SeaFanStem", 3.4, F + 8, dz - 6, 1.4, 16, 1.6, color)
	end
	-- Glowing anemones
	for i, dz in { -96, -56, 82, 114 } do
		for k = -2, 2 do
			K.column(
				"AnemoneStalk",
				24,
				F,
				dz + k * 2.6,
				9 - math.abs(k) * 1.4,
				1.8,
				if i % 2 == 0 then purple else coral
			)
			K.ball(
				"AnemoneTip",
				24,
				F + 10 - math.abs(k) * 1.4,
				dz + k * 2.6,
				2.8,
				if i % 2 == 0 then glowCyan else glowPink,
				true
			)
		end
	end
	-- Swaying kelp ribbons
	for i, dz in { -145, -122, -100, -78, 76, 98, 120, 144 } do
		local top = 48 + wallHash(i) * 26
		local points = {}
		for k = 0, 5 do
			local sway = math.sin(k * 1.5 + i) * 3.4
			table.insert(
				points,
				{ 8, F + (top - F) * k / 5, math.clamp(dz + sway, -147, 147), 3.6 - k * 0.4 }
			)
			if k > 0 then
				K.box(
					"KelpLeaf",
					9,
					F + (top - F) * k / 5 - 6,
					math.clamp(dz + sway + (k % 2 - 0.5) * 9, -145, 145),
					1,
					4,
					9,
					kelpLite,
					{
						Rot = CFrame.Angles(if k % 2 == 0 then -0.5 else 0.5, 0, 0),
					}
				)
			end
		end
		K.chain("KelpStalk", points, kelp)
	end

	-- THE KRAKEN
	K.chain(
		"KrakenMantle",
		{ { 14, 24, 0, 46 }, { 11, 42, 0, 44 }, { 6, 60, 0, 31 }, { 2, 73, 0, 17 } },
		kraken,
		{ Shadow = true }
	)
	for _, s in { -1, 1 } do
		K.spike(
			"KrakenFin",
			4,
			58,
			s * 14,
			22,
			16,
			4,
			kraken,
			{ Rot = CFrame.Angles(s * 1.05, 0, 0), Shadow = true }
		)
		K.ball("KrakenEye", 32, 30, s * 11.5, 15, Color3.fromRGB(255, 252, 240))
		K.ball("KrakenIris", 37, 30, s * 10.8, 8.4, glowCyan, true)
		K.ball("KrakenPupil", 39.4, 30, s * 10.4, 5, Color3.fromRGB(20, 22, 40))
		K.ball("KrakenGlint", 41, 32, s * 10.4 + 1, 1.8, Color3.fromRGB(255, 255, 255), true)
		K.box(
			"KrakenBrow",
			34,
			40,
			s * 12,
			5,
			3.4,
			15,
			Color3.fromRGB(174, 44, 92),
			{ Rot = CFrame.Angles(-s * 0.2, 0, 0) }
		)
		K.ball("KrakenCheek", 34, 20, s * 15, 5, krakenLite)
		for i, tent in
			{
				{
					{ 22, 8, 8, 13 },
					{ 32, -10, 14, 11 },
					{ 38, -26, 18, 9 },
					{ 38, -32, 28, 7 },
					{ 36, -26, 36, 5 },
					{ 35, -19, 34, 3 },
				},
				{
					{ 18, 8, 16, 13 },
					{ 26, -8, 30, 11 },
					{ 28, -18, 46, 9 },
					{ 26, -8, 58, 7 },
					{ 25, 6, 58, 5 },
					{ 25, 11, 51, 3 },
				},
				{
					{ 14, 14, 20, 13 },
					{ 18, 10, 38, 11 },
					{ 20, 22, 54, 9 },
					{ 19, 38, 58, 7 },
					{ 19, 49, 50, 5 },
					{ 20, 47, 42, 3 },
				},
			}
		do
			local points = {}
			for k, p in tent do
				table.insert(points, { p[1], p[2], s * p[3], p[4] })
				if k > 1 then
					K.ball(
						"KrakenSucker",
						p[1] + p[4] * 0.42,
						p[2],
						s * p[3],
						p[4] * 0.46,
						krakenLite
					)
				end
			end
			K.chain(
				"KrakenTentacle",
				points,
				if i == 2 then Color3.fromRGB(204, 56, 104) else kraken,
				{ Shadow = true }
			)
		end
	end
	K.chain("KrakenSmile", {
		{ 36, 18, -7, 1.6 },
		{ 37, 15, -3.4, 1.8 },
		{ 37, 15, 3.4, 1.8 },
		{ 36, 18, 7, 1.6 },
	}, Color3.fromRGB(120, 24, 66))
	for i, p in { { 54, -7, 5 }, { 60, 5, 4 }, { 49, 9, 6 } } do
		K.ball("KrakenSpot", 25 - i * 3, p[1], p[2], p[3], krakenLite)
	end

	-- Sunken temple columns, pearl clam & treasure chest
	for i, p in { { -138, 58 }, { -112, 44 }, { 110, 62 }, { 136, 38 } } do
		K.column("SunkenColumn", 6, F, p[1], p[2], 10, marble, { Shadow = true })
		K.box("SunkenBase", 6, F + 2, p[1], 14, 5, 14, marble)
		if i % 2 == 1 then
			K.box("SunkenCapital", 6, F + p[2] + 2, p[1], 14, 4.4, 14, marble, { Shadow = true })
		end
		K.column("SunkenGlyphRing", 6, F + p[2] * 0.6, p[1], 2, 10.8, glowCyan, { Neon = true })
	end
	K.ball("PearlClam", 31, F + 1, -78, 17, purple)
	K.box(
		"PearlClamLid",
		24,
		F + 13,
		-78,
		3.4,
		16,
		18,
		purple,
		{ Rot = CFrame.Angles(0, 0, -sideSign * 0.35) }
	)
	K.ball("Pearl", 33, F + 11, -78, 7.4, Color3.fromRGB(238, 214, 238), true)
	K.box(
		"TreasureChest",
		31,
		F + 5,
		88,
		11,
		10,
		17,
		Color3.fromRGB(132, 78, 42),
		{ Shadow = true }
	)
	K.box(
		"TreasureLid",
		25,
		F + 14,
		88,
		3,
		10,
		17,
		Color3.fromRGB(132, 78, 42),
		{ Rot = CFrame.Angles(0, 0, -sideSign * 0.3) }
	)
	for i = -1, 1 do
		K.box("TreasureBand", 31, F + 5, 88 + i * 6.4, 11.6, 10.4, 1.8, gold)
		K.ball("TreasureGold", 31, F + 10.6, 88 + i * 4.4, 6, gold, i == 0)
	end
	-- Rising bubble streams
	for i, dz in { -126, -90, -48, 48, 78, 132 } do
		for k = 0, 4 do
			local dia = 2.4 + k * 0.9
			K.ball(
				"ReefBubble",
				18,
				-20 + k * 17 + wallHash(i) * 8,
				dz + math.sin(k * 2 + i) * 3,
				dia,
				bubble,
				k % 2 == 0
			)
		end
	end
	K.finish()
end

-- HARVEST FIELDS: big red barn & silo, windmill, jack-o'-lanterns, corn rows, hay & autumn hills
local function addHarvestWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "HarvestFarm", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local earth, earthDark = Color3.fromRGB(162, 104, 60), Color3.fromRGB(126, 78, 48)
	local wheat, straw, turf =
		Color3.fromRGB(240, 186, 70), Color3.fromRGB(250, 212, 112), Color3.fromRGB(198, 164, 58)
	local red, redDark, cream =
		Color3.fromRGB(198, 50, 44), Color3.fromRGB(146, 34, 36), Color3.fromRGB(252, 242, 222)
	local wood, woodDark = Color3.fromRGB(150, 98, 58), Color3.fromRGB(104, 66, 42)
	local pumpkin, pumpkinDark = Color3.fromRGB(255, 128, 28), Color3.fromRGB(222, 94, 20)
	local green, leafRed, leafGold =
		Color3.fromRGB(102, 156, 58), Color3.fromRGB(222, 82, 42), Color3.fromRGB(250, 168, 44)
	local glow, steel = Color3.fromRGB(255, 146, 10), Color3.fromRGB(186, 196, 206)

	K.box("HarvestCliffLower", -17, 0, 0, 34, 72, 300, earth, { Studs = true, Shadow = true })
	K.box("HarvestCliffUpper", -56, 16, 0, 36, 104, 300, earthDark, { Studs = true, Shadow = true })
	K.box("HarvestStrata", 0.6, 4, 0, 2, 5, 300, earthDark, { Studs = true })
	K.box("HarvestTurf", -15, 38.5, 0, 38, 5, 300, wheat, { Studs = true, Shadow = true })
	K.box("HarvestTurf", -54, 70.5, 0, 40, 5, 300, turf, { Studs = true, Shadow = true })
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		local drop = 4 + wallHash(i) * 9
		K.box(
			"HarvestOverhang",
			3.6,
			38 - drop * 0.5,
			dz,
			2.4,
			drop,
			11.8,
			if i % 2 == 0 then wheat else turf,
			{ Studs = true }
		)
		if math.abs(dz) > 48 then
			K.box("FencePost", 27, F + 5, dz, 2, 10, 2, cream)
		end
		-- Corn rows against the cliff
		if math.abs(dz) > 60 and math.abs(dz) < 140 then
			for _, off in { -3.4, 2.8 } do
				local h = 19 + wallHash(i + 3) * 7
				K.box("CornStalk", 9, F + h * 0.5, dz + off, 1.6, h, 1.6, green)
				K.spike("CornLeaf", 9.4, F + h * 0.35, dz + off, 10, 9, 1, green)
				K.box("CornCob", 10.4, F + h * 0.72, dz + off + 1, 2.2, 5.4, 2.4, straw)
			end
		end
	end
	for _, s in { -1, 1 } do
		for _, y in { 3.6, 7.6 } do
			K.box("FenceRail", 27.8, F + y, s * 99, 1.2, 1.8, 100, cream)
		end
	end

	-- THE RED BARN
	K.box("BarnBody", 14, F + 23, 0, 32, 46, 66, red, { Shadow = true })
	K.box("BarnLoft", 14, F + 53, 0, 31, 15, 49, red, { Shadow = true })
	K.spike("BarnGable", 14, F + 60, 0, 15, 49, 31, red, { Shadow = true })
	for _, s in { -1, 1 } do
		K.spike("BarnShoulder", 14, F + 46, s * 24.5, 15, 17, 30.8, red)
		K.box(
			"BarnRoofLower",
			15,
			F + 53,
			s * 29.6,
			36,
			3.4,
			21,
			redDark,
			{ Rot = CFrame.Angles(s * 1.02, 0, 0), Shadow = true }
		)
		K.box(
			"BarnRoofUpper",
			15,
			F + 69,
			s * 13,
			36,
			3.4,
			31,
			redDark,
			{ Rot = CFrame.Angles(s * 0.55, 0, 0), Shadow = true }
		)
		K.box("BarnCorner", 30.4, F + 23, s * 31.8, 1.6, 46, 3, cream)
		-- Big X-braced doors
		K.box("BarnDoor", 30.4, F + 14, s * 8, 1.4, 27, 15, redDark)
		for _, a in { -1, 1 } do
			K.box(
				"BarnDoorBrace",
				31.2,
				F + 14,
				s * 8,
				1.2,
				29,
				1.8,
				cream,
				{ Rot = CFrame.Angles(a * 0.5, 0, 0) }
			)
			K.box("BarnDoorEdge", 31.3, F + 14, s * 8 + a * 7, 1.2, 27, 1.8, cream)
		end
		K.box("BarnWindowFrame", 30.4, F + 32, s * 23, 1.4, 11, 11, cream)
		K.box("BarnWindow", 31, F + 32, s * 23, 1.4, 8, 8, glow, { Neon = true })
		K.box("BarnWindowBar", 31.6, F + 32, s * 23, 1, 8, 1.2, cream)
		K.box("BarnWindowBar", 31.6, F + 32, s * 23, 1, 1.2, 8, cream)
	end
	K.box("BarnDoorHeader", 31.2, F + 28.5, 0, 1.6, 2.6, 34, cream)
	K.box("BarnBand", 30.6, F + 45.6, 0, 1.6, 2.6, 66, cream)
	K.box("BarnLoftFrame", 30.2, F + 55, 0, 1.4, 14, 15, cream)
	K.box("BarnLoftDoor", 30.8, F + 55, 0, 1.4, 11, 12, glow, { Neon = true })
	K.box("BarnLoftHay", 31.6, F + 51.6, 0, 3.4, 5, 11, straw)
	K.box("BarnCupola", 12, F + 81, 0, 11, 11, 11, cream, { Shadow = true })
	K.spike("BarnCupolaRoof", 12, F + 86.5, 0, 9, 15, 14, redDark)
	K.column("BarnVane", 12, F + 95, 0, 10, 1.2, woodDark)
	K.spike(
		"BarnVaneArrow",
		12,
		F + 103,
		0,
		9,
		6,
		1.2,
		glow,
		{ Rot = CFrame.Angles(math.pi * 0.5, 0, 0) }
	)

	-- Silo & windmill
	K.column("SiloBody", 13, F, 53, 74, 24, steel, { Shadow = true })
	for k = 0, 4 do
		K.column("SiloBand", 13, F + 10 + k * 14, 53, 1.8, 25, Color3.fromRGB(140, 152, 164))
	end
	K.ball("SiloDome", 13, F + 74, 53, 24, red)
	K.ball("SiloDomeCap", 13, F + 87, 53, 4, cream)
	for k = 0, 3 do
		K.column(
			"WindmillTower",
			-14,
			40 + k * 15,
			-84,
			15.4,
			27 - k * 3.6,
			if k % 2 == 0 then cream else Color3.fromRGB(232, 214, 184),
			{ Shadow = true }
		)
	end
	K.spike("WindmillRoof", -14, 100, -84, 17, 23, 17, redDark, { Shadow = true })
	K.box("WindmillDoor", 0, 48, -84, 1.6, 13, 8, woodDark)
	K.box("WindmillWindow", -3.4, 78, -84, 1.6, 7, 6, glow, { Neon = true })
	for k = 0, 3 do
		local rot = CFrame.Angles(math.pi * 0.25 + k * math.pi * 0.5, 0, 0)
		K.box(
			"WindmillSpar",
			2,
			97,
			-84,
			1.6,
			46,
			2,
			woodDark,
			{ Rot = rot * CFrame.new(0, 23, 0) }
		)
		K.box(
			"WindmillSail",
			2.8,
			97,
			-84,
			1,
			33,
			8.6,
			cream,
			{ Rot = rot * CFrame.new(0, 27, 4.6) }
		)
		for b = 0, 2 do
			K.box(
				"WindmillSlat",
				3.4,
				97,
				-84,
				1,
				1.2,
				9,
				wood,
				{ Rot = rot * CFrame.new(0, 16 + b * 11, 4.6) }
			)
		end
	end
	K.box("WindmillAxle", -5, 97, -84, 14, 2.8, 2.8, woodDark)
	K.ball("WindmillHub", 3, 97, -84, 7, red)

	-- Giant glowing jack-o'-lanterns
	local function pumpkinFace(d: number, dz: number, s: number)
		for k, off in { -0.52, 0.52, 0 } do
			K.ball(
				"PumpkinRib",
				d + (if k == 3 then 1.6 * s else 0),
				F + 8.4 * s,
				dz + off * 10 * s,
				18 * s,
				if k == 3 then pumpkin else pumpkinDark
			)
		end
		K.chain(
			"PumpkinStem",
			{ { d, F + 16 * s, dz, 4 * s }, { d + 1, F + 21 * s, dz + 2.4 * s, 2.6 * s } },
			green
		)
		local f = d + 10 * s
		for _, e in { -1, 1 } do
			K.spike(
				"PumpkinEye",
				f,
				F + 9.6 * s,
				dz + e * 4 * s,
				4.4 * s,
				4.8 * s,
				2.4,
				glow,
				{ Neon = true }
			)
		end
		K.box("PumpkinMouth", f, F + 5.4 * s, dz, 2.4, 2.6 * s, 10 * s, glow, { Neon = true })
		for _, e in { -1, 1 } do
			K.box(
				"PumpkinTooth",
				f + 0.6,
				F + (5.4 + e * 0.7) * s,
				dz + e * 2.2 * s,
				2.4,
				1.5 * s,
				1.8 * s,
				pumpkin
			)
		end
	end
	pumpkinFace(33, -66, 1.5)
	pumpkinFace(33, 82, 1.25)
	pumpkinFace(33, -116, 1.05)
	pumpkinFace(33, 124, 1.45)
	-- Hay bales
	for _, p in { { 20, F, -43 }, { 20, F, 101 }, { 20, F, -138 } } do
		for k, off in { { 0, 0 }, { 0, 12 }, { 11, 6 } } do
			local dz = math.min(p[3] + off[2], 142)
			K.box(
				"HayBale",
				p[1],
				p[2] + 6 + off[1],
				dz - 6,
				10,
				11.4,
				11.4,
				if k == 3 then straw else wheat,
				{ Shape = Enum.PartType.Cylinder, Shadow = true }
			)
			K.disc(
				"HaySwirl",
				p[1] + 5,
				p[2] + 6 + off[1],
				dz - 6,
				7,
				if k == 3 then wheat else straw
			)
			K.disc("HaySwirlCore", p[1] + 5.5, p[2] + 6 + off[1], dz - 6, 3, wood)
		end
	end
	-- Scarecrow
	K.box("ScarecrowPole", 30, F + 14, -90, 2, 28, 2, woodDark)
	K.box("ScarecrowArms", 30, F + 20, -90, 2, 2, 22, woodDark)
	K.box("ScarecrowShirt", 30.6, F + 17, -90, 5, 11, 9, Color3.fromRGB(62, 106, 178))
	K.box("ScarecrowSleeves", 30.6, F + 20, -90, 4, 4, 17, Color3.fromRGB(196, 58, 52))
	K.ball("ScarecrowHead", 31, F + 27, -90, 8, straw)
	K.column("ScarecrowBrim", 31, F + 29.6, -90, 1.2, 12, wood)
	K.column("ScarecrowHat", 31, F + 30.6, -90, 5, 6.4, wood)

	-- Autumn trees on rolling hills
	for i, dz in { -136, -48, -18, 22, 72, 104, 136 } do
		K.tree(
			-13,
			41,
			dz,
			1.1 + wallHash(i) * 0.4,
			woodDark,
			if i % 2 == 0 then leafRed else leafGold,
			if i % 2 == 0 then leafGold else pumpkin
		)
	end
	for i, dz in { -124, -44, 4, 52, 90, 128 } do
		K.tree(
			-48,
			73,
			dz,
			1.5 + wallHash(i + 5) * 0.5,
			woodDark,
			if i % 2 == 0 then leafGold else leafRed,
			if i % 2 == 0 then straw else leafGold
		)
	end
	K.finish()
end

-- ANCIENT RUINS: stepped sun pyramid, giant stone heads, broken colonnades, turquoise falls & jungle
local function addAncientRuinsWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "SunTemple", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local sand, sandLite, sandDark =
		Color3.fromRGB(198, 172, 126), Color3.fromRGB(226, 204, 158), Color3.fromRGB(152, 126, 92)
	local moss, leaf, trunk =
		Color3.fromRGB(84, 158, 70), Color3.fromRGB(128, 200, 84), Color3.fromRGB(112, 84, 58)
	local gold, black = Color3.fromRGB(255, 190, 50), Color3.fromRGB(48, 40, 40)
	local rune, water, foam =
		Color3.fromRGB(0, 158, 146), Color3.fromRGB(66, 206, 206), Color3.fromRGB(224, 250, 248)

	K.box("RuinsWallLower", -17, 0, 0, 34, 72, 300, sandDark, { Studs = true, Shadow = true })
	K.box("RuinsWallUpper", -56, 16, 0, 36, 104, 300, sandDark, { Studs = true, Shadow = true })
	K.box("RuinsLedge", -15, 38, 0, 38, 4.6, 300, sandLite, { Shadow = true })
	K.box("RuinsLedgeUpper", -54, 70, 0, 40, 4.6, 300, sand, { Shadow = true })
	-- Weathered block courses with mossy drips
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		local y = F + 7 + (i % 3) * 21
		K.box(
			"RuinsBlock",
			1.2,
			y,
			dz,
			3 + wallHash(i) * 2,
			13,
			11.4,
			if i % 2 == 0 then sand else sandLite,
			{ Shadow = true }
		)
		K.box("RuinsBlock", 1, y + 21, dz, 2.6, 11, 11, if i % 2 == 0 then sandLite else sand)
		if i % 2 == 0 then
			local drop = 5 + wallHash(i + 1) * 13
			K.box(
				"RuinsMoss",
				4.4,
				40 - drop * 0.5,
				dz,
				2,
				drop,
				9,
				if i % 4 == 0 then moss else leaf,
				{ Studs = true }
			)
		end
	end
	for _, dz in { -70, 70 } do
		K.fall(dz, 36, 12, water, foam, sand)
		K.box("RuinsSpout", 7, 38, dz, 14, 7, 17, sandLite, { Shadow = true })
		K.disc("RuinsSpoutSun", 14.4, 38.4, dz, 5.4, gold)
	end

	-- THE SUN PYRAMID
	for k = 0, 5 do
		local depth, w, y = 44 - k * 6.6, 104 - k * 14, F + k * 14
		K.box(
			"PyramidTier",
			depth * 0.5,
			y + 7,
			0,
			depth,
			14,
			w,
			if k % 2 == 0 then sand else sandLite,
			{ Shadow = true }
		)
		K.box("PyramidTierLip", depth * 0.5, y + 13.4, 0, depth + 1.6, 2, w + 1.6, sandDark)
		for _, s in { -1, 1 } do
			K.box(
				"PyramidRune",
				depth + 0.4,
				y + 6.4,
				s * (w * 0.5 - 7),
				1,
				6,
				6,
				rune,
				{ Neon = true }
			)
			K.box("PyramidRuneCore", depth + 0.8, y + 6.4, s * (w * 0.5 - 7), 1, 3, 3, sandDark)
		end
		for st = 0, 3 do
			K.box(
				"PyramidStair",
				depth * 0.5 + 2.8 - st * 0.8,
				y + 2.3 + st * 3.5,
				0,
				depth + 5.6 - st * 1.6,
				3.5,
				18,
				if st % 2 == 0 then sandLite else sand
			)
		end
		for _, s in { -1, 1 } do
			K.box("PyramidStairRail", depth * 0.5 + 2, y + 8, s * 10.4, depth + 4, 16, 2.8, gold)
		end
	end
	K.box("TempleHall", -4, 60, 0, 24, 24, 38, sandLite, { Shadow = true })
	K.box("TempleDoorFrame", 8.6, 58, 0, 1.6, 19, 17, gold)
	K.box("TempleDoor", 9.4, 57, 0, 1.6, 16, 12, rune, { Neon = true })
	for _, s in { -1, 1 } do
		K.column("TempleColumn", 10, 48, s * 14.6, 23, 5, sand, { Shadow = true })
		K.box("TempleTorch", 14, 53, s * 20, 2.4, 9, 2.4, trunk)
		K.chain("TempleTorchArm", { { 10, 51, s * 14.6, 1.4 }, { 14, 51, s * 20, 1.4 } }, trunk)
		K.spike(
			"TempleFlame",
			14,
			57.4,
			s * 20,
			8,
			5,
			2.4,
			Color3.fromRGB(255, 132, 0),
			{ Neon = true }
		)
	end
	K.box("TempleRoof", -3, 73.6, 0, 32, 4.4, 46, gold, { Shadow = true })
	K.box("TempleCrown", -4, 79, 0, 22, 8, 34, sand, { Shadow = true })
	-- Radiant sun disc above the temple
	for k = 0, 15 do
		local rot = CFrame.Angles(k * math.pi / 8, 0, 0) * CFrame.new(0, 19, 0)
		K.spike(
			"SunRay",
			-6,
			106,
			0,
			if k % 2 == 0 then 17 else 10,
			7.4,
			2.4,
			gold,
			{ Rot = rot, Shadow = true }
		)
	end
	K.disc("SunDisc", -5.4, 106, 0, 41, gold)
	K.disc("SunDiscInner", -4.8, 106, 0, 34, sandLite)
	K.disc("SunDiscGlow", -4.2, 106, 0, 28, Color3.fromRGB(255, 128, 0), true)
	for _, s in { -1, 1 } do
		K.box("SunFaceEye", -3.4, 109, s * 5.6, 1.4, 4, 5.6, black)
	end
	K.spike("SunFaceNose", -3.4, 102, 0, 7, 4, 1.4, gold)
	K.box("SunFaceMouth", -3.4, 98.6, 0, 1.4, 2, 9, black)

	-- Giant carved stone guardians
	for _, s in { -1, 1 } do
		local dz = s * 104
		K.box("GuardianHead", 14, F + 24, dz, 24, 48, 31, sand, { Shadow = true })
		K.box("GuardianHeaddress", 13, F + 53, dz, 27, 12, 38, sandDark, { Shadow = true })
		K.box("GuardianHeadband", 27, F + 48, dz, 2, 4.4, 38, gold)
		for k = -2, 2 do
			K.spike(
				"GuardianFeather",
				13,
				F + 59,
				dz + k * 7.4,
				17 - math.abs(k) * 3,
				7,
				4,
				if k % 2 == 0 then rune else gold
			)
		end
		K.box("GuardianBrow", 27.4, F + 39, dz, 5, 5, 28, sandLite, { Shadow = true })
		K.box("GuardianNose", 28.6, F + 28, dz, 7, 17, 6.4, sandLite, { Shadow = true })
		K.box("GuardianMouth", 26.4, F + 13, dz, 2.4, 7.4, 17, black)
		for k = -1, 1 do
			K.box("GuardianTooth", 27.2, F + 15, dz + k * 5, 2, 3.6, 3.8, sandLite)
		end
		for _, e in { -1, 1 } do
			K.box("GuardianEye", 26.6, F + 32.6, dz + e * 8, 1.6, 6, 7.4, rune, { Neon = true })
			K.box("GuardianEar", 13, F + 28, dz + e * 18, 10, 17, 5, sandDark)
			K.disc("GuardianEarring", 19, F + 18, dz + e * 18, 6.4, gold)
		end
		K.box("GuardianMoss", 15, F + 59.4, dz - 8, 25, 2, 14, moss, { Studs = true })
		-- Broken colonnade beside each guardian
		for i, c in { { 130, 62 }, { 143, 40 } } do
			local cz = s * c[1]
			K.box("ColonnadeBase", 13, F + 2.4, cz, 13, 5, 12, sandDark)
			K.column("ColonnadeShaft", 13, F, cz, c[2], 8.6, sandLite, { Shadow = true })
			for r = 1, 3 do
				K.column("ColonnadeRing", 13, F + c[2] * r / 4, cz, 1.6, 9.6, sand)
			end
			if i == 1 then
				K.box(
					"ColonnadeCapital",
					13,
					F + c[2] + 2.4,
					cz,
					13,
					5,
					12,
					sandDark,
					{ Shadow = true }
				)
				K.spike(
					"ColonnadeUrn",
					13,
					F + c[2] + 14,
					cz,
					10,
					8,
					6,
					gold,
					{ Rot = CFrame.Angles(math.pi, 0, 0) }
				)
			end
		end
		K.chain("FallenColumn", { { 32, F + 4, s * 122, 8 }, { 26, F + 4, s * 143, 8 } }, sand)
	end
	-- Jungle reclaiming both ledges
	for i, dz in { -138, -88, -52, 50, 86, 138 } do
		K.tree(-15, 40, dz, 1.1 + wallHash(i) * 0.4, trunk, moss, leaf)
	end
	for i, dz in { -126, -62, 62, 126 } do
		K.tree(-44, 72, dz, 1.6 + wallHash(i + 2) * 0.4, trunk, leaf, moss)
		-- Smaller overgrown pyramids behind the canopy
		for k = 0, 3 do
			K.box(
				"DistantPyramid",
				-60,
				77 + k * 10,
				dz * 0.76,
				24,
				10,
				52 - k * 13,
				if k % 2 == 0 then sand else sandDark,
				{ Shadow = true }
			)
		end
		K.box("DistantPyramidGlow", -47.4, 111, dz * 0.76, 1.4, 5, 5, rune, { Neon = true })
	end
	K.finish()
end

-- PHANTOM HARBOR: moored ghost galleon, crooked warehouses, lighthouse, crane & lantern docks
local function addPhantomHarborWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "GhostHarbor", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local cliff, cliffDark = Color3.fromRGB(58, 78, 92), Color3.fromRGB(36, 50, 64)
	local plank, plankLite, plankDark =
		Color3.fromRGB(92, 70, 58), Color3.fromRGB(124, 96, 76), Color3.fromRGB(56, 42, 40)
	local roof, brass = Color3.fromRGB(44, 84, 92), Color3.fromRGB(206, 160, 70)
	local sail, sailDark, bone =
		Color3.fromRGB(176, 220, 204), Color3.fromRGB(116, 166, 158), Color3.fromRGB(240, 246, 232)
	local ghost, amber, black =
		Color3.fromRGB(0, 172, 104), Color3.fromRGB(255, 146, 20), Color3.fromRGB(20, 24, 32)

	K.box("HarborCliffLower", -17, 2, 0, 34, 76, 300, cliff, { Studs = true, Shadow = true })
	K.box("HarborCliffUpper", -56, 16, 0, 36, 104, 300, cliffDark, { Studs = true, Shadow = true })
	K.box("HarborQuay", -15, 41, 0, 38, 3, 300, plankLite, { Shadow = true })
	K.box("HarborDock", 11, F + 11, 0, 22, 3, 300, plankLite, { Shadow = true })
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		K.box("DockPiling", 21, F + 7, dz, 3.4, 17, 3.4, plankDark)
		K.box("QuayBeam", 1.6, 2 + wallHash(i) * 6, dz, 3, 68, 2.6, plankDark)
		if i % 2 == 0 then
			K.ball("HarborMist", 31, F + 1, dz * 0.93, 14 + wallHash(i) * 6, sailDark)
			K.box("CliffStone", 1, -4 + wallHash(i + 2) * 30, dz + 6, 3, 9, 11, cliffDark)
		end
	end

	-- THE GHOST GALLEON
	for k = 0, 6 do
		local color = if k == 5 then brass elseif k % 2 == 0 then plank else plankDark
		K.box(
			"GalleonHull",
			30,
			F + 3 + k * 5.4,
			k * 2.6,
			17 + k * 1.6,
			5.6,
			64 + k * 9,
			color,
			{ Shadow = true }
		)
	end
	K.chain("GalleonStem", {
		{ 30, F + 2, 31, 9 },
		{ 30, F + 17, 53, 8 },
		{ 30, F + 35, 73, 6 },
	}, plankDark, { Shadow = true })
	K.box("GalleonStern", 30, 13, -41, 27, 21, 27, plank, { Shadow = true })
	K.box("GalleonSternDeck", 30, 24.4, -42, 30, 2.6, 32, brass, { Shadow = true })
	K.box("GalleonSternCabin", 30, 31, -47, 23, 11, 18, plankDark, { Shadow = true })
	K.box("GalleonSternRoof", 30, 37.4, -47, 26, 2.4, 21, roof)
	for i = -1, 1 do
		K.box("GalleonWindow", 43.8, 13, -41 + i * 8, 1.4, 9, 5.4, ghost, { Neon = true })
		K.box("GalleonWindowBar", 44.4, 13, -41 + i * 8, 1, 1.2, 5.4, brass)
	end
	for i = 0, 5 do
		local dz = -22 + i * 11
		K.box("GalleonGunport", 40.4, -14, dz, 1.4, 6, 6, black)
		K.disc("GalleonGunGlow", 41.2, -14, dz, 3.6, ghost, true)
		K.box("GalleonRailPost", 40, 3, dz, 1.6, 7, 1.6, plankLite)
	end
	K.box("GalleonRail", 40, 6.6, 5, 2, 1.8, 66, brass)
	K.chain(
		"GalleonBowsprit",
		{ { 30, 2, 66, 4.4 }, { 30, 14, 86, 3 }, { 30, 21, 98, 1.6 } },
		plankLite
	)
	K.ball("GalleonFigurehead", 30, 4, 79, 7.4, bone)
	for _, e in { -1, 1 } do
		K.ball("GalleonFigureheadEye", 30 + e * 2.4, 5, 82, 2.2, ghost, true)
	end
	for i, m in { { -24, 76 }, { 8, 100 }, { 38, 72 } } do
		local dz, top = m[1], m[2]
		K.column("GalleonMast", 30, -4, dz, top + 4, 3.4, plankLite, { Shadow = true })
		K.column("GalleonCrowNest", 30, top - 11, dz, 4, 9, plankDark)
		K.ball("GalleonMastLantern", 30, top + 2, dz, 4, ghost, true)
		local rows = if i == 2 then 3 else 2
		for r = 0, rows - 1 do
			local w = (if i == 2 then 36 else 29) - r * 5
			local y = 28 + r * 23
			K.box("GalleonYard", 32, y + 11, dz, 2, 2, w + 4, plankDark)
			K.box(
				"GalleonSail",
				33.4,
				y + 1.4,
				dz,
				1.4,
				18,
				w,
				if r % 2 == 0 then sail else sailDark,
				{ Shadow = true }
			)
			-- Tattered lower hem
			for t = -1, 1 do
				K.spike(
					"GalleonSailTatter",
					33.4,
					y - 7.4,
					dz + t * w / 3,
					5 + wallHash(i * 3 + r + t + 1) * 5,
					w / 3,
					1.4,
					if r % 2 == 0 then sail else sailDark,
					{
						Rot = CFrame.Angles(math.pi, 0, 0),
					}
				)
			end
		end
	end
	-- Skull & crossbones on the main sail
	for _, a in { -0.7, 0.7 } do
		K.box("SkullBone", 34.6, 29, 8, 1, 2.6, 25, bone, { Rot = CFrame.Angles(a, 0, 0) })
	end
	K.disc("SkullHead", 35, 32, 8, 13, bone)
	K.box("SkullJaw", 35.2, 25, 8, 1.2, 5, 7.4, bone)
	for _, e in { -1, 1 } do
		K.disc("SkullEye", 35.8, 32.4, 8 + e * 3, 3.8, ghost, true)
	end
	K.spike("SkullNose", 35.8, 27.8, 8, 2.6, 2.2, 1, black)
	K.box("GalleonFlag", 30, 99, 15, 1, 7, 13, black)
	K.disc("GalleonFlagSkull", 30.6, 99.4, 15, 4.4, bone)

	-- Crooked warehouses with lit windows
	for i, h in { { -127, 46, -0.03 }, { -91, 38, 0.04 }, { 98, 44, -0.04 }, { 131, 36, 0.03 } } do
		local dz, height, lean = h[1], h[2], h[3]
		local rot = CFrame.Angles(lean, 0, 0)
		local base = F + 12.5
		for k = 0, 3 do
			local color = if (k + i) % 2 == 0 then plank else plankDark
			K.box(
				"WarehousePlank",
				6,
				base + height * (k + 0.5) / 4,
				dz,
				19,
				height / 4,
				29,
				color,
				{ Rot = rot, Shadow = true }
			)
		end
		K.spike(
			"WarehouseGable",
			6,
			base + height,
			dz,
			20,
			29,
			18.4,
			plankDark,
			{ Rot = rot, Shadow = true }
		)
		for _, s in { -1, 1 } do
			K.box(
				"WarehouseRoof",
				7,
				base + height + 9.4,
				dz + s * 8.6,
				24,
				2.6,
				28,
				roof,
				{ Rot = CFrame.Angles(s * 0.94, 0, 0), Shadow = true }
			)
			K.box(
				"WarehouseWindow",
				16,
				base + height * 0.7,
				dz + s * 7.6,
				1.4,
				8,
				6,
				if (i + s) % 3 == 0 then amber else ghost,
				{ Neon = true }
			)
			K.box("WarehouseShutter", 16.4, base + height * 0.7, dz + s * 12, 1.4, 9, 2.6, roof)
		end
		K.disc("WarehouseAttic", 15.8, base + height + 7, dz, 6, amber, true)
		K.box("WarehouseDoor", 16, base + 8, dz, 1.4, 16, 12, black)
		for _, a in { -0.65, 0.65 } do
			K.box(
				"WarehouseDoorBrace",
				16.8,
				base + 8,
				dz,
				1,
				18,
				1.6,
				brass,
				{ Rot = CFrame.Angles(a, 0, 0) }
			)
		end
		-- Barrels & crates on the dock
		K.box(
			"DockCrate",
			17,
			F + 16.4,
			dz + 13,
			7.6,
			7.6,
			7.6,
			plankLite,
			{ Rot = CFrame.Angles(0, 0.3, 0) }
		)
		K.column("DockBarrel", 18, F + 12.5, dz - 13, 8, 6.4, plankLite)
		K.column("DockBarrelHoop", 18, F + 15.6, dz - 13, 1.4, 7, brass)
	end
	-- Lantern posts along the dock
	for _, dz in { -146, -110, -74, 78, 116, 146 } do
		K.box("LanternPost", 22, F + 24, dz, 1.8, 24, 1.8, black)
		K.box("LanternArm", 25, F + 35, dz, 7, 1.6, 1.6, black)
		K.box("LanternGlow", 27.4, F + 30.6, dz, 4, 5.4, 4, ghost, { Neon = true })
		K.spike("LanternCap", 27.4, F + 33.4, dz, 3, 5.4, 5.4, black)
	end

	-- Striped lighthouse with sweeping beams
	for k = 0, 6 do
		K.column(
			"LighthouseTower",
			-24,
			41 + k * 10,
			108,
			10.4,
			25 - k * 1.7,
			if k % 2 == 0 then bone else Color3.fromRGB(168, 48, 56),
			{ Shadow = true }
		)
	end
	K.column("LighthouseGallery", -24, 111, 108, 3, 22, black, { Shadow = true })
	K.column("LighthouseLamp", -24, 114, 108, 10, 12, ghost, { Neon = true })
	K.column("LighthouseCap", -24, 124, 108, 3, 17, black)
	K.ball("LighthouseDome", -24, 127, 108, 13, roof)
	for _, s in { -1, 1 } do
		local rot = CFrame.Angles(s * math.pi * 0.5, 0, 0) * CFrame.new(0, -36, 0)
		K.spike("LighthouseBeam", -24, 119, 108, 30, 9, 1.2, sail, { Rot = rot })
	end
	-- Cargo crane
	K.box("CraneTower", -20, 66, -104, 8, 50, 8, plankDark, { Shadow = true })
	for k = 0, 3 do
		K.box(
			"CraneBrace",
			-15.6,
			48 + k * 12,
			-104,
			1.2,
			14,
			1.8,
			brass,
			{ Rot = CFrame.Angles(if k % 2 == 0 then 0.6 else -0.6, 0, 0) }
		)
	end
	K.chain(
		"CraneArm",
		{ { -20, 88, -112, 5 }, { -4, 100, -88, 4 }, { 10, 108, -70, 3 } },
		plankLite,
		{ Shadow = true }
	)
	K.box("CraneRope", 10, 87, -70, 0.8, 42, 0.8, brass)
	K.box("CraneCargo", 10, 61, -70, 11, 11, 11, plankLite, { Shadow = true })
	K.box("CraneCargoBand", 10, 61, -70, 11.6, 2.4, 11.6, ghost, { Neon = true })
	-- Ghostly rigging of moored ships on the horizon
	for i, dz in { -138, -62, -28, 34, 66, 138 } do
		local top = 104 + wallHash(i) * 22
		K.column("DistantMast", -52, 66, dz, top - 66, 3, plankDark)
		for r = 0, 1 do
			K.box("DistantYard", -51, top - 10 - r * 15, dz, 1.6, 1.6, 20, plankDark)
			K.spike(
				"DistantSail",
				-50.6,
				top - 10 - r * 15,
				dz,
				13,
				18,
				1.2,
				sailDark,
				{ Rot = CFrame.Angles(math.pi, 0, 0) }
			)
		end
	end
	K.finish()
end

-- NUCLEAR WASTELAND: three-eyed slime, reactor block, cooling towers, ruined high-rises & toxic outfalls
local function addNuclearWall(
	parent: Instance,
	_theme: BiomeTheme,
	sideSign: number,
	wallX: number,
	midZ: number
)
	local K = makeWallKit(parent, "ReactorCity", sideSign, wallX, midZ)
	local F = WORLD_FLOOR_Y
	local concrete, concreteLite, concreteDark =
		Color3.fromRGB(104, 112, 118), Color3.fromRGB(146, 154, 156), Color3.fromRGB(62, 70, 80)
	local yellow, black, rust =
		Color3.fromRGB(255, 200, 30), Color3.fromRGB(26, 28, 34), Color3.fromRGB(168, 90, 52)
	local toxic, toxicHot = Color3.fromRGB(28, 176, 10), Color3.fromRGB(120, 226, 20)
	local slime, slimeDark, white =
		Color3.fromRGB(116, 220, 66), Color3.fromRGB(66, 168, 50), Color3.fromRGB(250, 252, 246)

	K.box("ReactorWallLower", -17, -4, 0, 34, 64, 300, concrete, { Shadow = true })
	K.box("ReactorWallUpper", -56, 12, 0, 36, 96, 300, concreteDark, { Shadow = true })
	K.box("ReactorParapet", -15, 29.4, 0, 38, 3, 300, concreteLite, { Shadow = true })
	K.box("ReactorHazardBand", 0.8, 24, 0, 1.6, 6, 300, yellow)
	for i = 0, 23 do
		local dz = -143.75 + i * 12.5
		K.box(
			"ReactorHazardStripe",
			1.4,
			24,
			dz,
			1.2,
			7.4,
			3.4,
			black,
			{ Rot = CFrame.Angles(0.55, 0, 0) }
		)
		if i % 2 == 0 then
			K.box("ReactorPilaster", 1.6, -8, dz, 3.4, 56, 3.4, concreteDark)
		end
	end
	-- Long service pipes with flanges
	for _, s in { -1, 1 } do
		for i, p in
			{ { 6, -21, 7, yellow }, { 5, -11, 5, rust }, { 5, 14, 4.4, toxic } } :: { { any } }
		do
			K.chain(
				"ReactorPipe",
				{ { p[1], p[2], s * 52, p[3] }, { p[1], p[2], s * 146, p[3] } },
				p[4],
				{ Neon = i == 3 }
			)
			for f = 0, 3 do
				K.box(
					"ReactorPipeFlange",
					p[1],
					p[2],
					s * (62 + f * 26),
					p[3] + 2.4,
					p[3] + 2.4,
					2.4,
					concreteDark
				)
			end
		end
	end

	-- Toxic outfall pipes
	for _, dz in { -62, 62 } do
		K.fall(dz, 10, 12, toxic, toxicHot, concreteDark, true)
		K.box(
			"OutfallPipe",
			5,
			12,
			dz,
			17,
			19,
			19,
			concreteLite,
			{ Shape = Enum.PartType.Cylinder, Shadow = true }
		)
		K.disc("OutfallRim", 13.6, 12, dz, 21, rust)
		K.disc("OutfallSludge", 14.2, 12, dz, 15.4, toxic, true)
	end

	-- REACTOR BLOCK with a giant radiation sign
	K.box("ReactorBlock", 3, 18, 0, 26, 108, 88, concreteLite, { Shadow = true })
	K.box("ReactorBlockCap", 3, 73, 0, 30, 4, 94, concreteDark, { Shadow = true })
	for _, s in { -1, 1 } do
		K.box("ReactorButtress", 9, 14, s * 42, 24, 100, 8, concrete, { Shadow = true })
		K.box("ReactorBeaconPole", 6, 81, s * 41, 2, 12, 2, black)
		K.ball("ReactorBeacon", 6, 88, s * 41, 5.4, Color3.fromRGB(230, 20, 20), true)
		for k = 0, 3 do
			K.box(
				"ReactorVent",
				16.4,
				34 + k * 8,
				s * 30,
				1.4,
				4.4,
				9,
				if k % 2 == 0 then toxic else black,
				{ Neon = k % 2 == 0 }
			)
		end
	end
	K.disc("RadiationRim", 16.4, 46, 0, 46, black)
	K.disc("RadiationPlate", 17.4, 46, 0, 41, yellow)
	for k = 0, 2 do
		local rot = CFrame.Angles(k * math.pi * 2 / 3, 0, 0) * CFrame.new(0, -18, 0)
		K.spike("RadiationBlade", 18, 46, 0, 18, 20, 1.4, black, { Rot = rot })
	end
	K.disc("RadiationHubRing", 18.8, 46, 0, 13, yellow)
	K.disc("RadiationHub", 19.4, 46, 0, 8.4, black)

	-- THE THREE-EYED SLIME climbing out of its toxic pool
	K.column("SlimePool", 27, F, 0, 5, 50, concreteDark, { Shadow = true })
	K.column("SlimePoolTop", 27, F + 4.2, 0, 1.4, 46, toxic, { Neon = true })
	K.chain(
		"SlimeBody",
		{ { 25, F + 11, 0, 46 }, { 24, -8, 0, 38 }, { 24, 5, 0, 27 } },
		slime,
		{ Shadow = true }
	)
	for i, p in { { -17, 11 }, { 19, 9 }, { -8, 7 }, { 10, 6 } } do
		K.ball("SlimeDrip", 36 - i, F + 7 + i, p[1], p[2], slimeDark)
	end
	for i, e in { { 0, 27, 13 }, { -14, 19, 10 }, { 14, 20, 10 } } do
		local dz, y, dia = e[1], e[2], e[3]
		K.chain("SlimeEyeStalk", { { 25, 8, dz * 0.5, 7 }, { 27, y - 3, dz, 5.4 } }, slime)
		K.ball("SlimeEye", 28, y, dz, dia, white)
		K.ball(
			"SlimeIris",
			28 + dia * 0.3,
			y,
			dz,
			dia * 0.6,
			if i == 1 then Color3.fromRGB(214, 40, 120) else toxic,
			true
		)
		K.ball("SlimePupil", 28 + dia * 0.45, y, dz, dia * 0.36, black)
	end
	K.chain(
		"SlimeMouth",
		{ { 40, 1, -9, 3 }, { 42, -4, -4, 4.4 }, { 42, -4, 4, 4.4 }, { 40, 1, 9, 3 } },
		black
	)
	for _, dz in { -4.6, 2.6 } do
		K.spike(
			"SlimeTooth",
			44,
			-2.4,
			dz,
			4,
			3,
			1.4,
			white,
			{ Rot = CFrame.Angles(math.pi, 0, 0) }
		)
	end
	for _, s in { -1, 1 } do
		K.chain("SlimeArm", {
			{ 26, -10, s * 16, 11 },
			{ 30, -2, s * 30, 8.4 },
			{ 31, 13, s * 35, 7 },
			{ 31, 19, s * 34, 9 },
		}, slime, { Shadow = true })
		for f = -1, 1 do
			K.ball("SlimeFinger", 31, 24, s * 34 + f * 4, 4.4, slimeDark)
		end
	end

	-- Cooling towers with glowing rims & steam
	for _, s in { -1, 1 } do
		for k = 0, 8 do
			local u = k / 8
			local dia = 40 + 26 * (u - 0.68) ^ 2 * 2.2
			local color = if k == 7
				then Color3.fromRGB(196, 58, 48)
				elseif k % 2 == 0 then concreteLite
				else concrete
			K.column("CoolingTower", -56, 32 + k * 12, s * 66, 12.4, dia, color, { Shadow = true })
		end
		K.column("CoolingTowerRim", -56, 140.6, s * 66, 2.4, 42, toxic, { Neon = true })
		for _, p in { { 150, 0, 30 }, { 164, 10, 36 }, { 180, 24, 30 } } do
			K.ball("CoolingSteam", -56, p[1], s * 66 + p[2], p[3], Color3.fromRGB(206, 236, 200))
		end
	end

	-- Ruined high-rises with half-dead windows
	for i, b in { { -134, 112 }, { -101, 84 }, { 101, 96 }, { 134, 118 } } do
		local dz, h = b[1], b[2]
		local body = if i % 2 == 0 then concrete else concreteDark
		K.box("RuinTower", -4, F + h * 0.5, dz, 26, h, 27, body, { Shadow = true })
		for t = -1, 1 do
			local extra = 5 + wallHash(i * 4 + t) * 15
			K.box(
				"RuinTowerBroken",
				-4,
				F + h + extra * 0.5,
				dz + t * 9,
				25,
				extra,
				8.6,
				body,
				{ Shadow = true }
			)
			K.box(
				"RuinTowerRebar",
				2,
				F + h + extra + 4,
				dz + t * 9 + 2,
				0.8,
				9,
				0.8,
				rust,
				{ Rot = CFrame.Angles(t * 0.25, 0, 0) }
			)
		end
		for row = 0, math.floor(h / 15) - 1 do
			local y = F + 14 + row * 14
			K.box("RuinTowerFloor", 9.6, y + 6.4, dz, 1.4, 1.8, 28, concreteLite)
			for c = -1, 1 do
				local lit = (row * 3 + c + i * 2) % 4 ~= 0
				K.box(
					"RuinTowerWindow",
					9.6,
					y,
					dz + c * 8.4,
					1.4,
					7.4,
					5.8,
					if lit then toxic else black,
					{ Neon = lit }
				)
			end
		end
		K.box(
			"RuinTowerSign",
			10.6,
			F + h - 8,
			dz,
			1.6,
			9,
			15,
			yellow,
			{ Rot = CFrame.Angles(0.12, 0, 0) }
		)
		K.spike(
			"RuinTowerWarning",
			11.4,
			F + h - 11.6,
			dz,
			7,
			7.4,
			1.4,
			black,
			{ Rot = CFrame.Angles(0.12, 0, 0) }
		)
	end
	-- Leaking barrels & rubble
	for i, dz in { -132, -114, -84, 84, 114, 134 } do
		K.column("ToxicBarrel", 24, F, dz, 12, 9, yellow, { Shadow = true })
		K.column("ToxicBarrelBand", 24, F + 4.6, dz, 2.6, 9.6, black)
		K.column("ToxicBarrelTop", 24, F + 11.6, dz, 1.2, 7.8, toxicHot, { Neon = true })
		K.box(
			"ToxicBarrelTipped",
			30,
			F + 4.6,
			dz + 8,
			12,
			8.4,
			8.4,
			if i % 2 == 0 then rust else yellow,
			{ Shape = Enum.PartType.Cylinder }
		)
		K.column("ToxicPuddle", 37, F, dz + 7, 1.2, 13, toxic, { Neon = true })
		K.box(
			"RubbleBlock",
			19,
			F + 3,
			dz - 9,
			9,
			8,
			9,
			concreteLite,
			{ Rot = CFrame.Angles(0.4, 0.5, 0.2) }
		)
	end
	K.finish()
end

-- Hero side-wall builder for every biome (keyed by BiomeTheme.Id)
local BIOME_WALL_BUILDERS: { [string]: (Instance, BiomeTheme, number, number, number) -> () } = {
	MythicalParadise = addCelestialPalaceWall,
	Hell = addHellWall,
	ShadowRealm = addShadowRealmWall,
	PrehistoricForest = addPrehistoricWall,
	Winter = addWinterWall,
	DeepWaters = addDeepWatersWall,
	HarvestFields = addHarvestWall,
	AncientRuins = addAncientRuinsWall,
	PhantomHarbor = addPhantomHarborWall,
	NuclearWasteland = addNuclearWall,
}

-- Builds the Grounded World Floor (Y = -36) + Iconic Flanking Corridor Scenery for each 640-stud Biome!
local function buildBiomeEnvironment(
	parent: Instance,
	theme: BiomeTheme,
	slotIdx: number,
	zStart: number,
	zEnd: number,
	hasBanner: boolean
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
	if hasBanner then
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
		local pylonH = entryY + 31 - WORLD_FLOOR_Y
		for _, sx in { -1, 1 } do
			makePart({
				Name = "BannerPylon",
				Size = Vector3.new(3, pylonH, 3),
				CFrame = CFrame.new(entryX + sx * 43, WORLD_FLOOR_Y + pylonH * 0.5, zStart - 16),
				Color = theme.WallMainColor,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
			makePart({
				Name = "BannerPylonBand",
				Size = Vector3.new(4.2, 1.6, 4.2),
				CFrame = CFrame.new(entryX + sx * 43, entryY + 24.6, zStart - 16),
				Color = theme.WallUpperColor,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
			TrackDetailKit.AddProp(
				parent,
				theme.Id,
				CFrame.new(entryX + sx * 43, entryY + 31, zStart - 16),
				if sx < 0 then 1 else 2
			)
		end
		createFloatingSign(
			bannerPart,
			Vector3.new(0, 5.2, 0),
			string.upper(theme.Name),
			string.format("BIOME %d / 10 · KEEP RUNNING FOR HIGHER PORTALS!", slotIdx),
			theme.AccentColor
		)
	end

	-- 2. Hero side walls on both flanks (M12-07 & M12-09..11)
	local innerWallDist = 148
	local wallBuilder = BIOME_WALL_BUILDERS[theme.Id]
	if wallBuilder then
		for _, sideSign in { -1, 1 } do
			wallBuilder(parent, theme, sideSign, midX + sideSign * innerWallDist, midZ)
		end
	else
		warn("[EscapeTrackWorldBuilder] No wall builder for biome " .. theme.Id)
	end

	if theme.Id == "NuclearWasteland" then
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
			for _, sx in { -1, 1 } do
				makePart({
					Name = "NukeTrussTower",
					Size = Vector3.new(7, HIGHWAY_Y + 34 - WORLD_FLOOR_Y, 6),
					CFrame = CFrame.new(
						tx + sx * (innerWallDist - 24),
						(HIGHWAY_Y + 34 + WORLD_FLOOR_Y) * 0.5,
						tz
					),
					Color = Color3.fromRGB(52, 58, 64),
					Material = Enum.Material.Metal,
					CanCollide = false,
					CanQuery = false,
					Parent = parent,
				})
			end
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
		true,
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
	detailThemeId = theme.Id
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
		for _, dz in { -16, 16 } do
			TrackDetailKit.AddPier(
				trackFolder,
				theme.Id,
				Vector3.new(
					gateX + sideSign * (spec.PlazaHalfWidth + 16),
					gateY - DECK_THICKNESS,
					zGate + dz
				),
				-Vector3.zAxis,
				28,
				4
			)
		end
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
				Size = Vector3.new(2.6, gateY + 20 - WORLD_FLOOR_Y, 2.6),
				CFrame = CFrame.new(
					gateX + sx * (spanW * 0.5),
					(gateY + 20 + WORLD_FLOOR_Y) * 0.5,
					zGate + 24
				),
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
	detailThemeId = firstTheme.Id

	-- 0. Drop-In Ramp & Entry Courtyard styled to Biome #1!
	addFlushSegment(
		trackFolder,
		"DropInRamp",
		Vector3.new(0, 95, START_Z),
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN),
		24,
		firstTheme.AltDeckColor,
		firstTheme.AltDeckMaterial,
		false,
		firstTheme.NeonRailColor,
		0
	)
	local dropCf = CFrame.lookAt(
		(Vector3.new(0, 95, START_Z) + Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)) * 0.5,
		Vector3.new(0, HIGHWAY_Y, START_Z - DROPIN_LEN)
	)
	local dropFlat = -dropCf.LookVector.Z
	addBoostAtCF(trackFolder, dropCf * CFrame.new(0, 0.10, 0), 82, 10)
	for _, t in { 0.12, 0.4, 0.68 } do
		local under = dropCf * CFrame.new(0, -DECK_THICKNESS, (0.5 - t) * DROPIN_LEN / dropFlat)
		TrackDetailKit.AddPier(trackFolder, detailThemeId, under.Position, -Vector3.zAxis, 24, 4)
	end

	local entryEndZ = START_Z - ENTRY_LEN
	buildHubPlaza(
		trackFolder,
		"EntryLaunchPlaza",
		0,
		HIGHWAY_Y,
		entryEndZ + ENTRY_PLAZA_LEN * 0.5,
		72,
		ENTRY_PLAZA_LEN,
		firstTheme
	)
	addBoostAtCF(trackFolder, CFrame.new(0, HIGHWAY_Y, -236), 22, 12)

	-- 1. Build ALL 10 Randomized Biomes — EACH WITH ITS OWN BESPOKE TRACK LAYOUT & SET PIECES (M11-09)!
	type SlotProfile = { GetXY: (z: number) -> (number, number), ZRunA: number, ZRunB: number }
	local slotProfiles: { SlotProfile } = {}
	local wallRunCenters: { { Z: number, Side: number } } = {}
	local slideCenters: { number } = {}
	local vaultCenters: { number } = {}
	local hazardCount = 0

	-- Publish shuffled biome metadata for live HUD readout!
	for slot = 1, BIOME_COUNT do
		local theme = biomes[slot]
		local c = theme.AccentColor
		trackFolder:SetAttribute(
			"BiomeSlot_" .. tostring(slot),
			string.format(
				"%s|%.0f|%.0f|%d,%d,%d",
				theme.Name,
				START_Z - (slot - 1) * BIOME_LEN,
				START_Z - slot * BIOME_LEN,
				math.round(c.R * 255),
				math.round(c.G * 255),
				math.round(c.B * 255)
			)
		)
	end

	for part = 1, BIOME_COUNT * PARTS_PER_BIOME do
		local slot = math.ceil(part / PARTS_PER_BIOME)
		local partInBiome = (part - 1) % PARTS_PER_BIOME + 1
		-- Part 2 runs the layout backwards and part 3 swaps its sides
		local isReversed = partInBiome == 2
		local mirror = if partInBiome == 1 then 1 else -1
		-- After Gold: part 2 is a pure hazard run on open road, part 3 mixes hazards and wall runs
		local isHazardRun = slot >= FIRST_HAZARD_SLOT and partInBiome == 2
		local hasClearRoad = slot >= FIRST_HAZARD_SLOT and partInBiome == 3
		local theme = biomes[slot]
		detailThemeId = theme.Id
		local zPartStart = START_Z - (part - 1) * PART_LEN
		local zPartEnd = START_Z - part * PART_LEN

		local biomeFolder = Instance.new("Folder")
		biomeFolder.Name = string.format("Biome_%02d_%s_%d", slot, theme.Id, partInBiome)

		-- Rich Flanking Canyon/Palace/Nuclear/Harbor Environment + Grounded Y=-36 World Floor!
		buildBiomeEnvironment(biomeFolder, theme, slot, zPartStart, zPartEnd, partInBiome == 1)

		-- Active drivable ribbon bounds (leave room for Entry Plaza, Mid-Hubs & Gate Plazas)
		local zRunA = if part == 1 then entryEndZ else (zPartStart - 22)
		local zRunB = zPartEnd + 22
		local runLen = zRunA - zRunB

		local function zAt(u: number): number
			return zRunA - (if isReversed then 1 - u else u) * runLen
		end
		-- Side-route progress: level at both ends, so side roads also meet the plazas flush
		local function sideU(z: number): number
			local usable = math.max(1, runLen - 2 * ROAD_END_LEVEL_STUDS)
			return math.clamp((zRunA - ROAD_END_LEVEL_STUDS - z) / usable, 0, 1)
		end
		-- [M12-14] Road reservations: walls and jumps claim their run-up and landing first, then
		-- obstacles, then boosts. Whatever would crowd an earlier claim is left out of the layout.
		local reserved: { ZGap } = {}
		local function isFree(zFrom: number, zTo: number): boolean
			for _, span in reserved do
				if zFrom > span.MinZ and zTo < span.MaxZ then
					return false
				end
			end
			return true
		end
		local function reserve(zFrom: number, zTo: number): boolean
			if not isFree(zFrom, zTo) then
				return false
			end
			table.insert(reserved, { MinZ = zTo, MaxZ = zFrom })
			return true
		end

		local wallRuns: { { Z: number, Length: number, Side: number } } = {}
		local straightSpans: { ZGap } = {}
		local roadGaps: { ZGap } = {}
		local archCenters: { number } = {}
		for _, spec in if isHazardRun then {} else SIGNATURE_WALL_RUNS[theme.Id] or {} do
			-- Slide a wall forward if its landing would run into the next plaza
			local z = math.max(zAt(spec.U), zRunB + spec.Length * 0.5)
			local runUp = z + getChasmHalf(spec.Length) + 22
			local landing = z - spec.Length * 0.5 - 6
			if runUp <= zRunA + 6 and landing >= zRunB - 6 and reserve(runUp, landing) then
				table.insert(wallRuns, { Z = z, Length = spec.Length, Side = spec.Side * mirror })
				table.insert(straightSpans, {
					MinZ = z - spec.Length * 0.5 - 4,
					MaxZ = z + spec.Length * 0.5 + 4,
				})
			end
		end

		local spineXY = buildFlowProfile(theme.Id, zRunA, zRunB, straightSpans, isReversed, mirror)
		table.insert(slotProfiles, { GetXY = spineXY, ZRunA = zRunA, ZRunB = zRunB })
		local function spineX(z: number): number
			local x = spineXY(z)
			return x
		end
		local function spineY(z: number): number
			local _, y = spineXY(z)
			return y
		end
		-- Centered tangent: props sit parallel to the road under them, not to the road ahead
		local function spineCF(z: number): CFrame
			local x, y = spineXY(z)
			local xa, ya = spineXY(z + 4)
			local xb, yb = spineXY(z - 4)
			local at = Vector3.new(x, y, z)
			return CFrame.lookAt(at, at + Vector3.new(xb - xa, yb - ya, -8))
		end

		local westOff = makeSplitOffsetFn(zRunA, zRunB, -46 * mirror)
		local eastOff = makeSplitOffsetFn(zRunA, zRunB, 46 * mirror)
		local tag = string.format("B%02d%d_%s", slot, partInBiome, theme.Id)
		local id = theme.Id

		-- [M12-04] Mandatory WallRun Chasms:
		-- Cuts out the main road cleanly directly underneath every WallRun wall so players MUST WallRun!
		-- Wall extends 5 studs onto solid road at both ends + pre-chasm Boost strip for smooth entry!
		local function addSignatureWallRuns(laneW: number, gaps: { ZGap })
			for _, run in wallRuns do
				local chasmHalf = getChasmHalf(run.Length)
				table.insert(gaps, { MinZ = run.Z - chasmHalf, MaxZ = run.Z + chasmHalf })
				local wallHalf = run.Length * 0.5 + 3
				table.insert(roadGaps, { MinZ = run.Z - wallHalf, MaxZ = run.Z + wallHalf })
				table.insert(wallRunCenters, { Z = run.Z, Side = run.Side })
				addBoostAtCF(
					biomeFolder,
					spineCF(run.Z + chasmHalf + 15),
					14,
					math.min(10, laneW - 2)
				)
				addWallRunAtCF(
					biomeFolder,
					spineCF(run.Z),
					run.Length,
					26,
					run.Side,
					laneW * 0.5,
					theme.WallRunBody,
					theme.WallRunStripe
				)
			end
		end

		-- Boosted jump over a short gap
		local function addSignatureHop(zPos: number, gapHalf: number, gaps: { ZGap })
			if not isHazardRun and reserve(zPos + gapHalf + 18, zPos - gapHalf - 10) then
				table.insert(gaps, { MinZ = zPos - gapHalf, MaxZ = zPos + gapHalf })
				table.insert(roadGaps, { MinZ = zPos - gapHalf, MaxZ = zPos + gapHalf })
				addBoostAtCF(biomeFolder, spineCF(zPos + gapHalf + 9), 14, 10)
			end
		end

		local minObstacleGap = if part == 1 then OBSTACLE_SPACING_FIRST_BIOME else OBSTACLE_SPACING
		local function claimObstacle(zPos: number): boolean
			if START_Z - zPos < ENTRY_CALM_STUDS then
				return false
			end
			if hasClearRoad or isHazardRun then
				return false
			end
			if not isFree(zPos + OBSTACLE_JUMP_MARGIN, zPos - OBSTACLE_JUMP_MARGIN) then
				return false
			end
			for _, list in { slideCenters, vaultCenters } do
				for _, z in list do
					if math.abs(z - zPos) < minObstacleGap then
						return false
					end
				end
			end
			return true
		end
		local function addSignatureSlide(zPos: number, laneW: number)
			-- A runner still in the air after a jump or wall would hit the bar: move the gate down
			-- the road until they have landed
			for shift = 0, SLIDE_MAX_SHIFT, 8 do
				local z = zPos - shift
				if z < zRunB + 12 then
					return
				end
				if isFree(z + SLIDE_LANDING_STUDS, z) and claimObstacle(z) then
					table.insert(slideCenters, z)
					addSlideGateAtCF(biomeFolder, spineCF(z), laneW, theme.SlideBarColor)
					return
				end
			end
		end

		local function addSignatureVault(zPos: number, laneW: number)
			if claimObstacle(zPos) then
				table.insert(vaultCenters, zPos)
				addVaultAtCF(biomeFolder, spineCF(zPos), math.max(9, laneW - 1.5), theme.VaultColor)
			end
		end

		-- Obstacles only need the pad itself clear, so boosts may sit between them
		local function addSignatureBoost(zPos: number, length: number, width: number)
			for _, z in slideCenters do
				if math.abs(z - zPos) < length * 0.5 + 4 then
					return
				end
			end
			for _, z in vaultCenters do
				if math.abs(z - zPos) < length * 0.5 + 4 then
					return
				end
			end
			for _, run in wallRuns do
				if
					zPos - length * 0.5 < run.Z + getChasmHalf(run.Length) + 22
					and zPos + length * 0.5 > run.Z - run.Length * 0.5
				then
					return
				end
			end
			addBoostAtCF(biomeFolder, spineCF(zPos), length, width)
		end

		-- An arch needs road under its feet: one planned over a gap moves to the nearer edge
		local function addTrackArch(zPos: number, laneW: number)
			local z = zPos
			for _, gap in roadGaps do
				if z > gap.MinZ - 5 and z < gap.MaxZ + 5 then
					z = if z > (gap.MinZ + gap.MaxZ) * 0.5 then gap.MaxZ + 5 else gap.MinZ - 5
				end
			end
			if z > zRunA - 5 or z < zRunB + 5 then
				return
			end
			for _, other in archCenters do
				if math.abs(other - z) < 10 then
					return
				end
			end
			table.insert(archCenters, z)
			addBiomeTrackArch(biomeFolder, theme, spineCF(z), laneW * 0.5)
		end

		-- [M12-22] Obstacles and roadside set pieces of one side road. `lanes` holds the center
		-- offset of each parallel lane; obstacles alternate between lanes, so one is always open.
		local function dressSideRoad(
			width: number,
			lanes: { number },
			xFn: (z: number) -> number,
			yFn: (z: number) -> number,
			pattern: { string }
		)
			local function roadCF(z: number, offset: number): CFrame
				local at = Vector3.new(xFn(z) + offset, yFn(z), z)
				local ahead = Vector3.new(xFn(z - 4) - xFn(z + 4), yFn(z - 4) - yFn(z + 4), -8)
				return CFrame.lookAt(at, at + ahead)
			end
			local taken: { number } = {}
			local count = math.min(#pattern, math.floor(runLen * #lanes / SIDE_OBSTACLE_STUDS))
			for i = 1, count do
				local u = if count == 1 then 0.5 else 0.2 + 0.6 * (i - 1) / (count - 1)
				local z = zRunA - u * runLen
				-- Settle on the flattest road nearby
				local planned, bestSlope = z, math.huge
				for _, shift in { 0, 4, -4, 8, -8, 12, -12 } do
					local slope = math.abs(yFn(planned + shift + 6) - yFn(planned + shift - 6))
					if slope < bestSlope - 0.3 then
						z, bestSlope = planned + shift, slope
					end
				end
				if START_Z - z >= ENTRY_CALM_STUDS then
					local kind = pattern[(i + partInBiome - 2) % #pattern + 1]
					local cf = roadCF(z, lanes[(i - 1) % #lanes + 1])
					table.insert(taken, z)
					if kind == "Slide" then
						TrackDetailKit.AddSlideBar(biomeFolder, id, cf, width)
					elseif kind == "Jump" then
						TrackDetailKit.AddHurdle(biomeFolder, id, cf, width)
					else
						local side = if (i + partInBiome) % 2 == 0 then 1 else -1
						TrackDetailKit.AddHurdle(
							biomeFolder,
							id,
							cf * CFrame.new(side * width * 0.27, 0, 0),
							width * SIDE_BLOCK_SHARE
						)
					end
				end
			end
			local index = 0
			for z = zRunA - runLen * 0.16, zRunB + runLen * 0.16, -32 do
				index += 1
				local isClear = true
				for _, other in taken do
					isClear = isClear and math.abs(other - z) > 6
				end
				if isClear then
					local side = if index % 2 == 0 then 1 else -1
					local offset = if side < 0 then lanes[1] else lanes[#lanes]
					TrackDetailKit.AddRoadsideProp(
						biomeFolder,
						id,
						roadCF(z, offset),
						width * 0.5,
						side,
						index
					)
				end
			end
		end

		local function addSideRoad(
			name: string,
			width: number,
			xFn: (z: number) -> number,
			yFn: (z: number) -> number,
			color: Color3,
			material: Enum.Material,
			railColor: Color3?,
			pattern: { string }
		)
			addCurvedRibbon(
				biomeFolder,
				name,
				zRunA,
				zRunB,
				SIDE_RIBBON_STEP,
				width,
				xFn,
				yFn,
				color,
				material,
				true,
				railColor
			)
			dressSideRoad(width, { 0 }, xFn, yFn, pattern)
		end

		-- Two narrow roads side by side on shared masts. With `catchDrop` the masts stand on the
		-- catch deck that runs this far from the road's level, otherwise on the world floor.
		local function addTwinRoad(
			name: string,
			halfGap: number,
			width: number,
			xFn: (z: number) -> number,
			yFn: (z: number) -> number,
			color: Color3,
			material: Enum.Material,
			catchDrop: number?,
			pattern: { string }
		)
			for lane, offset in { -halfGap, halfGap } do
				addCurvedRibbon(
					biomeFolder,
					string.format("%s_%d", name, lane),
					zRunA,
					zRunB,
					SIDE_RIBBON_STEP,
					width,
					function(z)
						return xFn(z) + offset
					end,
					yFn,
					color,
					material,
					false,
					theme.AccentColor
				)
			end
			for z = zRunA - PIER_SPACING, zRunB + PIER_SPACING, -PIER_SPACING do
				local _, sy = getSpineXY(z)
				TrackDetailKit.AddTwinSupport(
					biomeFolder,
					id,
					Vector3.new(xFn(z), yFn(z) - DECK_THICKNESS, z),
					halfGap,
					width,
					if catchDrop then sy + catchDrop - 0.4 else nil
				)
			end
			dressSideRoad(width, { -halfGap, halfGap }, xFn, yFn, pattern)
		end

		-- =====================================================================
		-- 10 COMPLETELY UNIQUE BESPOKE BIOME TRACK ARCHITECTURES (M11-09!)
		-- =====================================================================
		if id == "Winter" then
			-- 1. WINTER: Glacier Roller-Coaster + Double SlideGate Ice Tunnel + Alpine Slalom Floes + Glass Ice Slide!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			addSignatureWallRuns(laneW, gaps)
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
				true,
				Color3.fromRGB(140, 242, 255),
				nil,
				nil,
				gaps
			)
			-- Double SlideGate Ice Tunnel + Triple Boost Speed Hills
			addSignatureBoost(zAt(0.05), 20, 9)
			addSignatureSlide(zAt(0.16), laneW)
			addSignatureSlide(zAt(0.35), laneW)
			addSignatureBoost(zAt(0.255), 24, 9)
			addSignatureBoost(zAt(0.90), 28, 9)
			for _, uArch in { 0.18, 0.42, 0.84 } do
				addTrackArch(zAt(uArch), laneW)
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
				theme.AccentColor
			)
			-- East: High Sweeping Frozen Glass Sky-Slide (+13 studs)
			addSideRoad(
				tag .. "_EastIceGlassSlide",
				10.5,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 13 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(196, 242, 255),
				Enum.Material.Glass,
				theme.AccentColor,
				{ "Block", "Slide", "Jump" }
			)
		elseif id == "PrehistoricForest" then
			-- 2. PREHISTORIC FOREST: Dino Rib-Cage Canyon + Dual Alternating WallRuns + High Canopy Stumps + Sunken Riverbed!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			addSignatureWallRuns(laneW, gaps)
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
				true,
				theme.NeonRailColor,
				nil,
				nil,
				gaps
			)
			addSignatureVault(zAt(0.05), laneW)
			addSignatureVault(zAt(0.21), laneW)
			addSignatureBoost(zAt(0.95), 20, 9)
			for _, uArch in { 0.12, 0.30, 0.58, 0.88 } do
				addTrackArch(zAt(uArch), laneW)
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
				theme.AccentColor
			)
			-- East: Sunken Riverbed Causeway (-5 studs below spine) with 2 Fallen-Log SlideGates!
			addSideRoad(tag .. "_EastRiverbed", 11, function(z)
				return getSpineXY(z) + eastOff(z)
			end, function(z)
				local _, sy = getSpineXY(z)
				local u = sideU(z)
				return sy - 5.5 * math.sin(u * math.pi)
			end, theme.AltDeckColor, theme.AltDeckMaterial, nil, { "Slide", "Block", "Slide" })
		elseif id == "DeepWaters" then
			-- 3. DEEP WATERS: -9.5 Stud Sunken Coral Trench + Bioluminescent Coral Rings + Bubble Stepping Pearls + Twin Aqua Tubes!
			local laneW = 16.0
			local gaps: { ZGap } = {}
			addSignatureWallRuns(laneW, gaps)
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
				true,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureSlide(zAt(0.18), laneW)
			addSignatureBoost(zAt(0.28), 26, 10)
			addSignatureSlide(zAt(0.82), laneW)
			addSignatureBoost(zAt(0.92), 28, 10)
			for _, uArch in { 0.14, 0.34, 0.72, 0.86 } do
				addTrackArch(zAt(uArch), laneW)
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
				theme.AccentColor
			)
			-- East: Twin Narrow Bioluminescent Glass Aqua-Bridges (+6 studs)
			addTwinRoad(
				tag .. "_EastAquaTube",
				5.2,
				7.2,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 7.5 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(64, 218, 242),
				Enum.Material.Glass,
				nil,
				{ "Jump", "Slide", "Jump", "Slide" }
			)
		elseif id == "Hell" then
			-- 4. HELL: Wide Mobile-Friendly Lava-Leap Gauntlet (2 Jumpable Hops + Twin Flanking WallRuns) + Iron Skywalk + Basalt Columns!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			-- 1 Crisp Magma Hop (u=0.19) + Back-to-back Alternating Obsidian WallRuns (0.45 & 0.85)!
			addSignatureHop(zAt(0.19), 7, gaps)
			addSignatureWallRuns(laneW, gaps)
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
				true,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureVault(zAt(0.02), laneW)
			addSignatureVault(zAt(0.64), laneW)
			for _, uArch in { 0.14, 0.38, 0.68, 0.92 } do
				addTrackArch(zAt(uArch), laneW)
			end
			-- West: High Narrow Iron Chain-Beam Skywalk (+12 studs)
			addSideRoad(
				tag .. "_WestIronSkywalk",
				8.2,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 12 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(58, 36, 40),
				Enum.Material.Metal,
				theme.AccentColor,
				{ "Slide", "Jump", "Slide" }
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
				theme.AccentColor
			)
		elseif id == "AncientRuins" then
			-- 5. ANCIENT RUINS: +15 Stud Ziggurat Pyramid Ascent (Vault-Slide-Vault Temple Traps) + Rune WallRun + Catacombs!
			local laneW = 16.0
			local gaps: { ZGap } = {}
			addSignatureWallRuns(laneW, gaps)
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
				true,
				nil,
				nil,
				nil,
				gaps
			)
			-- Classic Vault -> Slide -> Vault Temple Gauntlet along the soaring Ziggurat peak!
			addSignatureBoost(zAt(0.04), 18, 10)
			addSignatureVault(zAt(0.13), laneW)
			addSignatureSlide(zAt(0.29), laneW)
			addSignatureVault(zAt(0.45), laneW)
			addSignatureBoost(zAt(0.93), 28, 10)
			for _, uArch in { 0.16, 0.42, 0.56, 0.88 } do
				addTrackArch(zAt(uArch), laneW)
			end
			-- West: Low Flat Sandstone Catacomb Tunnel (-6 studs) with 3 Temple SlideGates
			addSideRoad(tag .. "_WestCatacomb", 11, function(z)
				return getSpineXY(z) + westOff(z)
			end, function(z)
				local _, sy = getSpineXY(z)
				local u = sideU(z)
				return sy - 6 * math.sin(u * math.pi)
			end, theme.AltDeckColor, Enum.Material.Cobblestone, nil, { "Slide", "Block", "Slide" })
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
				theme.WallRunStripe
			)
		elseif id == "MythicalParadise" then
			-- 6. MYTHICAL PARADISE: Wide 16-Stud Marble Boulevard with Golden Median Divider + Royal Arches + Cloud Balconies!
			local laneW = 16.5
			local gaps: { ZGap } = {}
			addSignatureWallRuns(laneW, gaps)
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
				true,
				theme.NeonRailColor,
				nil,
				nil,
				gaps
			)
			-- Golden planters alternate along the road edges: a gentle slalom that never blocks the racing line
			for i, uMed in { 0.14, 0.24, 0.34 } do
				local side = if i % 2 == 0 then 1 else -1
				local edgeX = side * (laneW * 0.5 - 1.8)
				local mCf = spineCF(zAt(uMed))
				makePart({
					Name = "RoyalMedianPlanter",
					Size = Vector3.new(3.2, 3.6, 26),
					CFrame = mCf * CFrame.new(edgeX, 1.8, 0),
					Color = Color3.fromRGB(255, 214, 72),
					Material = Enum.Material.Metal,
					Parent = biomeFolder,
				})
				makePart({
					Name = "RoyalMedianCrystal",
					Size = Vector3.new(2.0, 4.8, 2.0),
					CFrame = mCf * CFrame.new(edgeX, 4.6, 0) * CFrame.Angles(0, math.rad(45), 0),
					Color = Color3.fromRGB(116, 224, 255),
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = biomeFolder,
				})
			end
			addSignatureBoost(zAt(0.05), 22, 12)
			addSignatureSlide(zAt(0.43), laneW)
			addSignatureBoost(zAt(0.93), 28, 12)
			for _, uArch in { 0.10, 0.34, 0.54, 0.88 } do
				addTrackArch(zAt(uArch), laneW)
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
				theme.AccentColor
			)
			-- East: Graceful Undulating Sakura Garden Bridge
			addSideRoad(
				tag .. "_EastSakuraBridge",
				11.5,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 6.5 * math.sin(u * math.pi * 2) * math.sin(u * math.pi)
				end,
				Color3.fromRGB(246, 206, 238),
				Enum.Material.SmoothPlastic,
				theme.AccentColor,
				{ "Block", "Jump", "Block" }
			)
		elseif id == "ShadowRealm" then
			-- 7. SHADOW REALM: Mobile-Friendly Void Shard Hops + Flanking Void WallRun + Twin Razor Rails (6.5-stud Skill Shortcut)!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			-- 2 Crisp Mobile-Jumpable Void Shard Hops (14-stud gap + Boost strip!)
			for _, uShard in { 0.12, 0.42 } do
				addSignatureHop(zAt(uShard), 7, gaps)
			end
			-- Extra-Long 116-Stud Void WallRun Chasm!
			addSignatureWallRuns(laneW, gaps)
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
				true,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureSlide(zAt(0.265), laneW)
			addSignatureBoost(zAt(0.94), 26, 9)
			for _, uArch in { 0.12, 0.36, 0.56, 0.90 } do
				addTrackArch(zAt(uArch), laneW)
			end
			-- West: Twin Narrow Razor Rails (6.2 studs) + Dark-Matter Catch Deck (-6 studs)
			addTwinRoad(
				tag .. "_WestRazorRail",
				4.8,
				6.2,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					return sy + 2.5
				end,
				theme.AltDeckColor,
				Enum.Material.Metal,
				-6.0,
				{ "Jump", "Slide", "Jump", "Slide" }
			)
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
				true,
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
				theme.AccentColor
			)
		elseif id == "HarvestFields" then
			-- 8. HARVEST FIELDS: 3 Golden Hay-Bale Hurdles + Red Barn Tunnel (SlideGate) + Silo WallRun + Pumpkin Coaster!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			addSignatureWallRuns(laneW, gaps)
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
				true,
				nil,
				nil,
				nil,
				gaps
			)
			-- Rhythmic 3-Hurdle Golden Hay-Bale Sprint in first half!
			for _, uHay in { 0.03, 0.19, 0.35 } do
				addSignatureVault(zAt(uHay), laneW)
			end
			-- Enclosed Red Barn Tunnel Section (u = 0.44..0.58) with a SlideGate inside!
			addSignatureSlide(zAt(0.51), laneW)
			for _, uBarn in { 0.44, 0.49, 0.54, 0.58 } do
				addTrackArch(zAt(uBarn), laneW)
			end
			addSignatureBoost(zAt(0.97), 14, 10)
			-- West: Fast Rolling Pumpkin-Patch Coaster Hills (+9 * |sin(4*pi*u)|)
			addSideRoad(tag .. "_WestPumpkinHills", 10.5, function(z)
				return getSpineXY(z) + westOff(z)
			end, function(z)
				local _, sy = getSpineXY(z)
				local u = sideU(z)
				return sy + 9.5 * math.abs(math.sin(u * math.pi * 3)) * math.sin(u * math.pi)
			end, theme.AltDeckColor, Enum.Material.Grass, nil, { "Block", "Jump", "Slide" })
			-- East: Elevated Rustic Timber Hayloft Trestle Bridge (+10.5 studs)
			addSideRoad(
				tag .. "_EastHayloftTrestle",
				10,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 10.5 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(168, 104, 52),
				Enum.Material.WoodPlanks,
				theme.AccentColor,
				{ "Slide", "Block", "Jump" }
			)
		elseif id == "PhantomHarbor" then
			-- 9. PHANTOM HARBOR (M12-05): Continuous Ship-Deck Galleon Sprint (NO WallRun!) + 1 Clean Water-Gap Leap + High Mast Rigging Catwalk + Smuggler Pier!
			local laneW = 16.0
			local gaps: { ZGap } = {}
			-- 1 Clean Galleon Water-Gap Leap (u=0.68) with solid deck underneath every Boost, Vault & Slide!
			local zLeap = zAt(0.68)
			addSignatureHop(zLeap, 7.5, gaps)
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
				true,
				theme.NeonRailColor,
				nil,
				nil,
				gaps
			)
			addSignatureVault(zAt(0.14), laneW)
			addSignatureBoost(zAt(0.24), 18, 10)
			addSignatureSlide(zAt(0.36), laneW)
			addSignatureVault(zAt(0.53), laneW)
			addSignatureBoost(zAt(0.88), 22, 11)
			for _, uArch in { 0.12, 0.34, 0.54, 0.88 } do
				addTrackArch(zAt(uArch), laneW)
			end
			-- West: High Narrow Mast Rigging Catwalk (+13.5 studs)
			addSideRoad(
				tag .. "_WestRiggingWalk",
				8.5,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 13.5 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(78, 60, 46),
				Enum.Material.WoodPlanks,
				theme.AccentColor,
				{ "Slide", "Jump", "Slide" }
			)
			-- East: Low Dockside Smuggler Pier (-5 studs) with Cargo Crate Vaults
			addSideRoad(
				tag .. "_EastSmugglerPier",
				11,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy - 5 * math.sin(u * math.pi)
				end,
				theme.AltDeckColor,
				Enum.Material.WoodPlanks,
				theme.AccentColor,
				{ "Block", "Jump", "Block" }
			)
		else
			-- 10. NUCLEAR WASTELAND: Collapsed Double-Decker Highway + Toxic Crater Hop + 2 Hazard SlideGates + Steel Overpass & Twin Pipelines!
			local laneW = 15.5
			local gaps: { ZGap } = {}
			-- Mobile-Jumpable Toxic Crater Hop in first half
			local zCrater = zAt(0.25)
			addSignatureHop(zCrater, 8, gaps)
			-- Reactor-Wall WallRun in second half
			addSignatureWallRuns(laneW, gaps)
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
				true,
				theme.AccentColor,
				nil,
				nil,
				gaps
			)
			addSignatureSlide(zAt(0.06), laneW)
			addSignatureVault(zAt(0.39), laneW)
			addSignatureSlide(zAt(0.55), laneW)
			addSignatureBoost(zAt(0.96), 16, 10)
			for _, uArch in { 0.14, 0.44, 0.84 } do
				addTrackArch(zAt(uArch), laneW)
			end
			-- West: Elevated Steel Truss Industrial Overpass (+14 studs)
			addSideRoad(
				tag .. "_WestSteelOverpass",
				10.5,
				function(z)
					return getSpineXY(z) + westOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					local u = sideU(z)
					return sy + 14 * math.sin(u * math.pi)
				end,
				Color3.fromRGB(78, 84, 90),
				Enum.Material.Metal,
				SHARED_COLORS.SlideYellow,
				{ "Block", "Slide", "Jump" }
			)
			-- East: Twin Industrial Toxic Pipelines (6.5 studs) + Gridded Catch Deck
			addTwinRoad(
				tag .. "_EastPipe",
				4.8,
				6.5,
				function(z)
					return getSpineXY(z) + eastOff(z)
				end,
				function(z)
					local _, sy = getSpineXY(z)
					return sy + 2.0
				end,
				Color3.fromRGB(68, 76, 72),
				Enum.Material.Metal,
				-6.0,
				{ "Jump", "Slide", "Jump", "Slide" }
			)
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
				true,
				nil
			)
		end

		-- [M12-22] Set pieces along the main road, clear of every obstacle, arch, wall and jump
		local propIndex = 0
		for z = zRunA - 10, zRunB + 10, -28 do
			local isClear = true
			for _, gap in roadGaps do
				isClear = isClear and (z < gap.MinZ - 4 or z > gap.MaxZ + 4)
			end
			for _, list in { slideCenters, vaultCenters, archCenters } do
				for _, other in list do
					isClear = isClear and math.abs(other - z) > 6
				end
			end
			if isClear then
				propIndex += 1
				local side = if propIndex % 2 == 0 then 1 else -1
				TrackDetailKit.AddRoadsideProp(
					biomeFolder,
					id,
					spineCF(z),
					MAIN_LANE_HALF[id] or 7.75,
					side,
					propIndex
				)
			end
		end

		-- [M12-20] Places where TrackHazardController may put a hazard: clear road with room to react
		if slot >= FIRST_HAZARD_SLOT then
			local z = zRunA - 30
			while z > zRunB + 20 do
				local isClear = isFree(z + 45, z - 20)
				for _, list in { slideCenters, vaultCenters } do
					for _, obstacleZ in list do
						if math.abs(obstacleZ - z) < 42 then
							isClear = false
						end
					end
				end
				if isClear then
					hazardCount += 1
					local point = makePart({
						Name = "HazardPoint",
						Size = Vector3.new(1, 1, 1),
						CFrame = spineCF(z),
						Color = theme.AccentColor,
						Transparency = 1,
						CanCollide = false,
						CanQuery = false,
						CastShadow = false,
						Parent = biomeFolder,
					})
					point:SetAttribute("Order", hazardCount)
					point:SetAttribute("Biome", id)
					point:SetAttribute("Slot", slot)
					CollectionService:AddTag(point, "TrackHazardPoint")
					z -= HAZARD_SPACING[id] or HAZARD_SPACING_DEFAULT
				else
					z -= 8
				end
			end
		end

		-- Convergence hub between parts; every sixth part ends at an Extraction Portal plaza instead
		if part * PART_LEN % ZONE_LEN ~= 0 then
			local hx, hy = getSpineXY(zPartEnd)
			buildHubPlaza(
				biomeFolder,
				string.format("B%02d%d_MidHub", slot, partInBiome),
				hx,
				hy,
				zPartEnd,
				72,
				42,
				theme
			)
			addBoostAtCF(biomeFolder, CFrame.new(hx, hy, zPartEnd), 24, 14)
		end

		biomeFolder.Parent = trackFolder
		task.wait()
	end

	-- 2. All 5 Tiered Extraction Portals (one after every 2 biomes)
	for _, spec in PORTAL_TIERS do
		local biomeIdx = spec.Tier * 2
		local theme = biomes[biomeIdx]
		local nextTheme = biomes[biomeIdx + 1]
		buildTieredExtractionPortal(extFolder, trackFolder, spec, theme, nextTheme)
	end

	-- 3. Tangent-Aligned Curved TrackWaypoints (~22 studs apart) following EACH BIOME'S EXACT UNIQUE X/Y PROFILE!
	local function getFullTrackXY(z: number): (number, number)
		for _, prof in slotProfiles do
			if z <= prof.ZRunA and z >= prof.ZRunB then
				return prof.GetXY(z)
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

	-- 4. Everything above marks its accents as Neon: give them their real materials
	TrackArchPass.Run(trackFolder)
	TrackDeclutterPass.Run(trackFolder)
	TrackMaterialPass.Run(trackFolder)
	LiquidMaterialPass.Run(trackFolder)
	HighLineBuilder.Run(trackFolder)
end

return table.freeze(EscapeTrackWorldBuilder)
