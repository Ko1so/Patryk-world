--!strict
-- Turns the escape track's neon into real materials: painted kerbs, stained glass, crystal, metal and
-- stone. Only real light sources (flames, lamps, eyes, lasers) go on glowing, as the Zero Neon Clutter
-- Rule in docs/SPEEDRUN_WORLD_DESIGN.md asks.
--
-- Called at the end of EscapeTrackWorldBuilder.Build. It also works on a finished track in Studio:
-- it only touches parts that are still Neon, so a second run changes nothing. It requires no other
-- module, so its text can be pasted into loadstring. Liquids belong to LiquidMaterialPass.

export type Report = {
	Changed: number,
	KeptNeon: number, -- light sources that glow on purpose
	Liquids: number, -- neon liquids left for LiquidMaterialPass
	Unknown: { [string]: number }, -- neon names no rule knows: these stay neon
	ByRule: { [string]: number },
}

type Surface = {
	Material: Enum.Material,
	Reflectance: number?,
	Transparency: number?,
	Color: Color3?, -- a fixed colour, or else the part's own colour...
	Lift: number?, -- ...moved this far toward white, because neon looks brighter than its Color
}

type Rule = { Id: string, Surface: Surface, Names: { string } }

type Tone = { Material: Enum.Material, Color: Color3 }

local M = Enum.Material
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

local RULES: { Rule } = {
	-- Gameplay marks: same bright colours, as paint
	{
		Id = "Paint",
		Surface = { Material = M.SmoothPlastic, Lift = 0.06 },
		Names = {
			"BoostChevron",
			"WallRunArrow",
			"WallRunStripe",
			"HurdleWarning",
			"SlideBarWarning",
			"SlideBarArrow",
			"SlideDownArrow",
			"SlideGateHazard",
			"VaultHazardStripe",
			"PadGlowBand",
			"GuideStrip",
		},
	},
	{
		Id = "PaintedMetal",
		Surface = { Material = M.Metal, Reflectance = 0.06, Lift = 0.08 },
		Names = {
			"BoostSideRail",
			"VaultSpikeGlow",
			"Banner",
			"OverheadBanner",
			"NukeTrussTrim",
			"CoolingTowerRim",
			"CraneCargoBand",
			"ReactorPipe",
			"ReactorVent",
			"VentGlow",
		},
	},
	-- Beacons that only mark a spot: a coloured lens instead of a glowing ball
	{
		Id = "Lens",
		Surface = { Material = M.Glass, Reflectance = 0.12, Lift = 0.1 },
		Names = {
			"WallRunEndBeacon",
			"WallPylonGlow",
			"SlideGateBeacon",
			"VaultEndBeacon",
			"GalleonGunGlow",
		},
	},
	{
		Id = "Window",
		Surface = { Material = M.Glass, Reflectance = 0.08, Lift = 0.06 },
		Names = {
			"RuinTowerWindow",
			"PalaceGlass",
			"PalaceGlassRose",
			"RotundaWindow",
			"RoseWindowPetal",
			"RoseWindowCore",
			"TowerWindow",
			"WarehouseWindow",
			"WarehouseAttic",
			"GalleonWindow",
			"BarnWindow",
			"BarnLoftDoor",
			"WindmillWindow",
			"TempleDoor",
		},
	},
	-- The Shadow Realm is dark: its glass is lifted more, or the walls would go black
	{
		Id = "ShadowGlass",
		Surface = { Material = M.Glass, Reflectance = 0.18, Lift = 0.28 },
		Names = {
			"ShadowLancetGlass",
			"ShadowLancetRose",
			"ShadowSpireWindow",
			"ShadowGableRose",
			"ShadowEyeLash",
			"ShadowEyeRing",
			"ShadowDiamondEdge",
			"ShadowGlowLine",
			"ShadowPylonRune",
			"ShadowPylonShard",
		},
	},
	{
		Id = "ShadowSkin",
		Surface = { Material = M.SmoothPlastic, Lift = 0.32 },
		Names = { "ShadowMoon", "ShadowSucker" },
	},
	{
		Id = "Crystal",
		Surface = { Material = M.Glass, Reflectance = 0.24, Lift = 0.2 },
		Names = {
			"CrystalShaft",
			"CrystalTip",
			"CrystalShard",
			"RoyalMedianCrystal",
			"GlacierCrystalCore",
			"RoyalCrownGem",
			"PavilionCrownGem",
			"DemonBrowGem",
			"ReefBubble",
		},
	},
	-- Turquoise set into old stone
	{
		Id = "Inlay",
		Surface = { Material = M.Glass, Reflectance = 0.14, Lift = 0.12 },
		Names = {
			"PyramidRune",
			"DistantPyramidGlow",
			"TempleRuneStrip",
			"TempleGlyph",
			"SunkenGlyphRing",
			"UrnBand",
		},
	},
	{
		Id = "Ice",
		Surface = { Material = M.Ice, Reflectance = 0.12, Lift = 0.42 },
		Names = { "FrozenFall" },
	},
	{
		Id = "Coral",
		Surface = { Material = M.SmoothPlastic, Lift = 0.14 },
		Names = { "CoralArchSeg", "AnemoneTip" },
	},
	{
		Id = "Pearl",
		Surface = { Material = M.SmoothPlastic, Reflectance = 0.16 },
		Names = { "ClamPearl", "CoralArchPearl", "Pearl", "KrakenGlint", "SnowmanEyeGlint" },
	},
	{
		Id = "Gold",
		Surface = { Material = M.Foil, Reflectance = 0.1, Color = rgb(255, 200, 74) },
		Names = { "SunDiscGlow", "TreasureGold", "RoyalCrownCrest" },
	},
	{
		Id = "PalaceStar",
		Surface = { Material = M.SmoothPlastic, Reflectance = 0.12 },
		Names = { "PalaceStar" },
	},
	{
		Id = "Brass",
		Surface = { Material = M.Metal, Reflectance = 0.12, Color = rgb(214, 170, 92) },
		Names = { "RiggingWheelHub" },
	},
	{
		Id = "Pumpkin",
		Surface = { Material = M.SmoothPlastic, Color = rgb(240, 126, 32) },
		Names = { "BarnPumpkin" },
	},
	-- Hell's stone with lava in the cracks. The material itself glows a little.
	{
		Id = "LavaRock",
		Surface = { Material = M.CrackedLava },
		Names = { "HellBasaltCap", "HellTowerBand", "DemonMouthGlow", "HellHornTip" },
	},
	{
		Id = "Ember",
		Surface = { Material = M.SmoothPlastic, Lift = 0.05 },
		Names = { "HellHornVein" },
	},
	-- Thick toxic goo on barrels and pipes: wet, not glowing
	{
		Id = "Goo",
		Surface = { Material = M.SmoothPlastic, Reflectance = 0.14 },
		Names = { "ToxicBarrelTop", "BarrelTop", "BarrelOoze", "HazardDrip", "HazardGlow" },
	},
}

-- Real light sources and things a runner must see from far away
local KEEP_GLOWING = {
	-- fire and craters
	"HellFlame",
	"TempleFlame",
	"BrazierFlame",
	"FireFlame",
	"FireFlameCore",
	"VolcanoCrater",
	"DemonMouthCore",
	-- lamps
	"HurdleLamp",
	"LanternGlow",
	"CabinLights",
	"CabinWindow",
	"HellTowerWindow",
	"PalaceLamp",
	"SpectralLamp",
	"BarnLamp",
	"GalleonMastLantern",
	"LighthouseLamp",
	"HazardSiren",
	"ReactorBeacon",
	"MythicHorizonBeacon",
	-- magic
	"ShadowPinnacleOrb",
	"HellTowerOrb",
	"OrbGlow",
	"TempleSunCore",
	-- eyes and carved faces
	"PumpkinEye",
	"PumpkinSmile",
	"PumpkinMouth",
	"SkullEye",
	"HellGateSkullEye",
	"HellMawEye",
	"DemonEye",
	"GuardianEye",
	"EyeIris",
	"ShadowEyeGlint",
	"KrakenIris",
	"SlimeIris",
	"GalleonFigureheadEye",
	-- danger
	"SlideGateLaser",
}

-- LiquidMaterialPass decides about these
local SKIPPED_LIQUIDS = {
	"GroundRiver",
	"HellLavaSeam",
	"VolcanoLava",
	"LavaCrack",
	"WallFallSheet",
	"WallFallStreak",
	"WallFallFoam",
	"WallFallPoolTop",
	"PalaceWaterStreak",
	"SlimePoolTop",
	"ToxicPuddle",
	"OutfallSludge",
	"FountainWater",
	"FountainSpray",
}

-- The road edge: two tones that take turns along the road, like the kerb of a race track
local KERB_TONES: { [string]: { Tone } } = {
	Winter = {
		{ Material = M.Snow, Color = rgb(246, 251, 255) },
		{ Material = M.Ice, Color = rgb(96, 184, 234) },
	},
	PrehistoricForest = {
		{ Material = M.Grass, Color = rgb(96, 176, 72) },
		{ Material = M.Wood, Color = rgb(132, 92, 58) },
	},
	DeepWaters = {
		{ Material = M.SmoothPlastic, Color = rgb(255, 140, 156) },
		{ Material = M.SmoothPlastic, Color = rgb(255, 246, 236) },
	},
	-- Flat paint and not CrackedLava: on a strip this thin that texture can turn out black
	Hell = {
		{ Material = M.SmoothPlastic, Color = rgb(255, 112, 44) },
		{ Material = M.Basalt, Color = rgb(150, 62, 48) },
	},
	AncientRuins = {
		{ Material = M.Limestone, Color = rgb(224, 208, 170) },
		{ Material = M.Limestone, Color = rgb(66, 186, 178) },
	},
	MythicalParadise = {
		{ Material = M.Metal, Color = rgb(255, 210, 78) },
		{ Material = M.Marble, Color = rgb(250, 246, 238) },
	},
	-- Both tones stay far lighter than the near-black road
	ShadowRealm = {
		{ Material = M.SmoothPlastic, Color = rgb(202, 160, 255) },
		{ Material = M.SmoothPlastic, Color = rgb(132, 82, 214) },
	},
	HarvestFields = {
		{ Material = M.WoodPlanks, Color = rgb(186, 50, 44) },
		{ Material = M.WoodPlanks, Color = rgb(244, 238, 226) },
	},
	PhantomHarbor = {
		{ Material = M.Fabric, Color = rgb(206, 178, 130) },
		{ Material = M.WoodPlanks, Color = rgb(60, 156, 138) },
	},
	NuclearWasteland = {
		{ Material = M.Metal, Color = rgb(255, 206, 40) },
		{ Material = M.Metal, Color = rgb(50, 52, 58) },
	},
}

-- Same cross-section as TrackDetailKit's RoadCurb. The strips were 0.55 x 0.45, centred 0.4 higher.
local KERB_WIDTH = 0.9
local KERB_HEIGHT = 1.3
local KERB_DROP = 0.4
-- Neighbouring kerbs overlap a little: the second tone is slightly thicker, so they never flicker
local SECOND_TONE_EXTRA = 0.06
local KERB_BAND_STUDS = 16

local surfaceOf: { [string]: Rule } = {}
for _, rule in RULES do
	for _, name in rule.Names do
		surfaceOf[name] = rule
	end
end

local function toSet(names: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, name in names do
		set[name] = true
	end
	return set
end

local keepGlowing = toSet(KEEP_GLOWING)
local liquids = toSet(SKIPPED_LIQUIDS)

-- "B05_Hell_Banner" and "ExtractionPortal_Tier3_Gold_OverheadBanner" -> what the part is
local function plainName(name: string): string
	local plain = string.gsub(name, "^B%d+_%a+_", "")
	plain = string.gsub(plain, "^ExtractionPortal_Tier%d+_%a+_", "")
	return plain
end

local function isKerb(part: BasePart): boolean
	return string.sub(part.Name, -5) == "_Rail"
end

local function biomeOfKerb(track: Instance, part: BasePart): string?
	local at: Instance? = part.Parent
	while at and at ~= track do
		local id = string.match(at.Name, "^Biome_%d+_(%a+)")
		if id then
			return id
		end
		at = at.Parent
	end
	-- A portal plaza lies in the track's root, after every second biome
	local tier = tonumber(string.match(part.Name, "^ExtractionPortal_Tier(%d+)_"))
	local slot = if tier then tier * 2 else 1
	local prefix = string.format("^Biome_%02d_(%%a+)", slot)
	for _, child in track:GetChildren() do
		local id = string.match(child.Name, prefix)
		if id then
			return id
		end
	end
	return nil
end

local function dressKerb(part: BasePart, tones: { Tone }, dryRun: boolean)
	-- Short segments share a tone, so the pattern has the same rhythm everywhere
	local index = tonumber(string.match(part.Name, "_(%d+)_Rail$")) or 1
	local perBand = math.max(1, math.round(KERB_BAND_STUDS / math.max(1, part.Size.Z - 1.4)))
	local second = (index - 1) // perBand % 2 == 1
	local tone = if second then tones[2] else tones[1]
	if dryRun then
		return
	end
	-- A strip that already is a kerb keeps its place
	if part.Size.X < KERB_WIDTH - 0.1 then
		local extra = if second then SECOND_TONE_EXTRA else 0
		part.CFrame *= CFrame.new(0, -KERB_DROP, 0)
		part.Size = Vector3.new(KERB_WIDTH + extra, KERB_HEIGHT + extra, part.Size.Z)
	end
	part.Material = tone.Material
	part.Color = tone.Color
	part.Reflectance = 0
end

local function dress(part: BasePart, surface: Surface)
	part.Color = surface.Color or part.Color:Lerp(WHITE, surface.Lift or 0)
	part.Reflectance = surface.Reflectance or 0
	part.Transparency = surface.Transparency or 0
	part.Material = surface.Material
end

local TrackMaterialPass = {}

-- dryRun counts what would change and writes nothing
function TrackMaterialPass.Run(track: Instance, dryRun: boolean?): Report
	local dry = dryRun == true
	local report: Report = { Changed = 0, KeptNeon = 0, Liquids = 0, Unknown = {}, ByRule = {} }
	local function changed(ruleId: string)
		report.Changed += 1
		report.ByRule[ruleId] = (report.ByRule[ruleId] or 0) + 1
	end

	for _, part in track:GetDescendants() do
		if not part:IsA("BasePart") or part.Material ~= M.Neon then
			continue
		end
		local name = plainName(part.Name)
		local rule = surfaceOf[name]
		if isKerb(part) then
			local biome = biomeOfKerb(track, part)
			local tones = if biome then KERB_TONES[biome] else nil
			if tones then
				dressKerb(part, tones, dry)
				changed("Kerb " .. tostring(biome))
				continue
			end
		elseif rule then
			if not dry then
				dress(part, rule.Surface)
			end
			changed(rule.Id)
			continue
		elseif keepGlowing[name] then
			report.KeptNeon += 1
			continue
		elseif liquids[name] then
			report.Liquids += 1
			continue
		end
		report.Unknown[part.Name] = (report.Unknown[part.Name] or 0) + 1
	end

	for name, count in report.Unknown do
		warn(string.format("[TrackMaterialPass] No rule for %d neon part(s) %q", count, name))
	end
	return report
end

return table.freeze(TrackMaterialPass)
