--!strict
-- M16-01: ten deep-space areas above The Multiverse. Each entry is one area, the egg that waits there and
-- its six pets, so adding an area means adding one entry here (EggConfig and SkyBiomeConfig read this list).
-- Model names point at assets/sculta/space/<name>.sculta and the mesh packs in Shared/Assets/SpacePacks.

export type SlotColors = { [string]: Color3 }

export type SpacePetDef = {
	Name: string,
	Model: string,
	-- Out of 1,000 for the whole egg
	Weight: number,
	CashMultiplier: number,
	-- Rare variants recolour some material slots of the same model
	Colors: SlotColors?,
	Material: Enum.Material?,
}

export type DriftStyle = {
	Shape: Enum.PartType,
	Material: Enum.Material,
	Colors: { Color3 },
	Size: Vector3,
}

export type SpaceAreaDef = {
	Rarity: string,
	EggName: string,
	ThemeTag: string,
	EggModel: string,
	Color: Color3,
	HatchSeconds: number,
	BaseCashPerSec: number,
	SellValue: number,
	Guards: number,
	Shields: number,
	PetScale: number,
	Pets: { SpacePetDef },
	AreaId: string,
	AreaName: string,
	LandmarkModel: string,
	MinY: number,
	UpgradeChance: number,
	SkyColor: Color3,
	DecayColor: Color3,
	AmbientColor: Color3,
	OutdoorAmbient: Color3,
	TintColor: Color3,
	Brightness: number,
	ClockTime: number,
	AtmosphereDensity: number,
	Drift: DriftStyle,
}

local rgb = Color3.fromRGB

-- Three species, each with an ordinary and a rare look: 1 in 2 down to 1 in 500
local COMMON_WEIGHTS = { 500, 300, 130 }
local RARE_WEIGHTS = { 50, 18, 2 }
local COMMON_CASH = { 1, 1.1, 1.25 }
local RARE_CASH = { 1.75, 2.5, 6 }

type RareLook = { Name: string, Colors: SlotColors, Material: Enum.Material? }

local function pets(
	models: { string },
	names: { string },
	rare: { RareLook },
	rareModels: { string }?
): { SpacePetDef }
	local list: { SpacePetDef } = {}
	for i, name in names do
		table.insert(
			list,
			table.freeze({
				Name = name,
				Model = models[i],
				Weight = COMMON_WEIGHTS[i],
				CashMultiplier = COMMON_CASH[i],
			}) :: any
		)
	end
	for i, look in rare do
		table.insert(
			list,
			table.freeze({
				Name = look.Name,
				Model = (rareModels or models)[i],
				Weight = RARE_WEIGHTS[i],
				CashMultiplier = RARE_CASH[i],
				Colors = look.Colors,
				Material = look.Material,
			}) :: any
		)
	end
	return table.freeze(list)
end

local AREAS: { SpaceAreaDef } = table.freeze({
	table.freeze({
		Rarity = "Stellar",
		EggName = "Sugar Comet Egg",
		ThemeTag = "CANDY COMETS",
		EggModel = "egg_stellar",
		Color = rgb(255, 128, 196),
		HatchSeconds = 230,
		BaseCashPerSec = 1150,
		SellValue = 85_000,
		Guards = 3,
		Shields = 2,
		PetScale = 1.36,
		Pets = pets(
			{ "pet_gummy_bear", "pet_donut_snail", "pet_cupcake_cat" },
			{ "Gummy Bear", "Donut Snail", "Cupcake Cat" },
			{
				{
					Name = "Galaxy Gummy Bear",
					Colors = {
						body = rgb(84, 52, 214),
						belly = rgb(64, 224, 255),
						accent = rgb(255, 120, 230),
					},
				},
				{
					Name = "Triple Choco Moose",
					Colors = {
						body = rgb(255, 226, 190),
						belly = rgb(120, 66, 30),
						accent = rgb(74, 38, 20),
						glow = rgb(255, 214, 72),
					},
				},
				{
					Name = "Birthday Cupcake Cat",
					Colors = {
						body = rgb(255, 255, 255),
						belly = rgb(255, 132, 206),
						accent = rgb(255, 208, 62),
						glow = rgb(80, 255, 240),
					},
				},
			}
		),
		AreaId = "CandyCometBelt",
		AreaName = "Candy Comet Belt",
		LandmarkModel = "area_stellar",
		MinY = 3200,
		UpgradeChance = 0.24,
		SkyColor = rgb(255, 152, 214),
		DecayColor = rgb(150, 60, 170),
		AmbientColor = rgb(168, 104, 156),
		OutdoorAmbient = rgb(206, 132, 190),
		TintColor = rgb(255, 236, 248),
		Brightness = 2.8,
		ClockTime = 18.2,
		AtmosphereDensity = 0.34,
		Drift = {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.SmoothPlastic,
			Colors = { rgb(255, 98, 150), rgb(92, 226, 255), rgb(255, 220, 92) },
			Size = Vector3.new(1, 1, 1),
		},
	}),
	table.freeze({
		Rarity = "Glacial",
		EggName = "Ice Ring Egg",
		ThemeTag = "FROZEN RINGS",
		EggModel = "egg_glacial",
		Color = rgb(120, 224, 255),
		HatchSeconds = 255,
		BaseCashPerSec = 1950,
		SellValue = 150_000,
		Guards = 3,
		Shields = 2,
		PetScale = 1.40,
		Pets = pets(
			{ "pet_frost_penguin", "pet_ice_seal", "pet_snow_yeti" },
			{ "Frost Penguin", "Ice Seal", "Snow Yeti" },
			{
				{
					Name = "Emperor Penguin",
					Colors = {
						body = rgb(24, 20, 40),
						scarf = rgb(150, 60, 255),
						glow = rgb(255, 214, 72),
					},
				},
				{
					Name = "Aurora Seal",
					Colors = {
						body = rgb(74, 226, 190),
						accent = rgb(176, 92, 255),
						glow = rgb(255, 128, 236),
					},
				},
				{
					Name = "Abominable Yeti",
					Colors = {
						body = rgb(44, 72, 140),
						belly = rgb(150, 236, 255),
						accent = rgb(255, 206, 72),
					},
				},
			}
		),
		AreaId = "FrozenRings",
		AreaName = "Frozen Rings of Saturn",
		LandmarkModel = "area_glacial",
		MinY = 4600,
		UpgradeChance = 0.23,
		SkyColor = rgb(134, 206, 255),
		DecayColor = rgb(40, 78, 158),
		AmbientColor = rgb(98, 138, 188),
		OutdoorAmbient = rgb(124, 172, 226),
		TintColor = rgb(232, 246, 255),
		Brightness = 2.9,
		ClockTime = 6.4,
		AtmosphereDensity = 0.36,
		Drift = {
			Shape = Enum.PartType.Block,
			Material = Enum.Material.Ice,
			Colors = { rgb(176, 234, 255), rgb(236, 250, 255), rgb(108, 178, 255) },
			Size = Vector3.new(0.7, 1.5, 0.8),
		},
	}),
	table.freeze({
		Rarity = "Toxic",
		EggName = "Toxic Ooze Egg",
		ThemeTag = "SLIME LAB",
		EggModel = "egg_toxic",
		Color = rgb(150, 255, 52),
		HatchSeconds = 280,
		BaseCashPerSec = 3300,
		SellValue = 260_000,
		Guards = 3,
		Shields = 2,
		PetScale = 1.45,
		Pets = pets(
			{ "pet_slime_blob", "pet_mutant_frog", "pet_acid_axolotl" },
			{ "Slime Blob", "Mutant Frog", "Acid Axolotl" },
			{
				{
					Name = "Nuclear Slime",
					Colors = { glass = rgb(255, 176, 40), glow = rgb(255, 72, 40) },
				},
				{
					Name = "Radioactive Frog",
					Colors = {
						body = rgb(64, 40, 98),
						belly = rgb(150, 255, 60),
						glow = rgb(150, 255, 60),
					},
				},
				{
					Name = "Plasma Axolotl",
					Colors = {
						body = rgb(40, 30, 78),
						belly = rgb(98, 76, 190),
						accent = rgb(80, 240, 255),
					},
				},
			}
		),
		AreaId = "ToxicSlimePlanet",
		AreaName = "Toxic Slime Planet",
		LandmarkModel = "area_toxic",
		MinY = 6600,
		UpgradeChance = 0.22,
		SkyColor = rgb(126, 208, 62),
		DecayColor = rgb(40, 74, 34),
		AmbientColor = rgb(84, 128, 62),
		OutdoorAmbient = rgb(112, 164, 74),
		TintColor = rgb(240, 255, 222),
		Brightness = 2.4,
		ClockTime = 19.2,
		AtmosphereDensity = 0.40,
		Drift = {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Colors = { rgb(140, 255, 40), rgb(196, 255, 92), rgb(120, 60, 190) },
			Size = Vector3.new(1, 1, 1),
		},
	}),
	table.freeze({
		Rarity = "Neon",
		EggName = "Arcade Egg",
		ThemeTag = "ARCADE STATION",
		EggModel = "egg_neon",
		Color = rgb(64, 246, 255),
		HatchSeconds = 310,
		BaseCashPerSec = 5600,
		SellValue = 460_000,
		Guards = 3,
		Shields = 2,
		PetScale = 1.50,
		Pets = pets(
			{ "pet_pixel_robot", "pet_disco_dog", "pet_arcade_dino" },
			{ "Pixel Robot", "Disco Dog", "Arcade Dino" },
			{
				{
					Name = "Glitch Robot",
					Colors = {
						body = rgb(30, 30, 46),
						glow = rgb(255, 52, 92),
						accent = rgb(80, 255, 150),
					},
				},
				{
					Name = "Boombox Dachshund",
					Colors = {
						body = rgb(26, 22, 38),
						belly = rgb(110, 90, 150),
						accent = rgb(255, 60, 90),
						glow = rgb(60, 255, 236),
					},
				},
				{
					Name = "Final Boss Dino",
					Colors = {
						body = rgb(196, 30, 60),
						belly = rgb(255, 206, 62),
						glow = rgb(120, 60, 255),
					},
				},
			}
		),
		AreaId = "NeonArcadeStation",
		AreaName = "Neon Arcade Station",
		LandmarkModel = "area_neon",
		MinY = 9200,
		UpgradeChance = 0.21,
		SkyColor = rgb(70, 40, 160),
		DecayColor = rgb(16, 12, 60),
		AmbientColor = rgb(86, 70, 168),
		OutdoorAmbient = rgb(112, 92, 206),
		TintColor = rgb(232, 236, 255),
		Brightness = 2.3,
		ClockTime = 23.2,
		AtmosphereDensity = 0.34,
		Drift = {
			Shape = Enum.PartType.Block,
			Material = Enum.Material.Neon,
			Colors = { rgb(255, 64, 200), rgb(64, 246, 255), rgb(120, 255, 96) },
			Size = Vector3.new(1, 1, 1),
		},
	}),
	table.freeze({
		Rarity = "Infernal",
		EggName = "Dragon Forge Egg",
		ThemeTag = "DRAGON FORGE",
		EggModel = "egg_infernal",
		Color = rgb(255, 112, 36),
		HatchSeconds = 340,
		BaseCashPerSec = 9500,
		SellValue = 800_000,
		Guards = 3,
		Shields = 2,
		PetScale = 1.55,
		Pets = pets(
			{ "pet_baby_dragon", "pet_magma_golem", "pet_phoenix_chick" },
			{ "Baby Dragon", "Magma Golem", "Phoenix Chick" },
			{
				{
					Name = "Blue Flame Dragon",
					Colors = {
						body = rgb(36, 96, 232),
						belly = rgb(168, 240, 255),
						accent = rgb(18, 26, 78),
					},
				},
				{
					Name = "Obsidian Golem",
					Colors = {
						body = rgb(28, 20, 44),
						glow = rgb(196, 72, 255),
						accent = rgb(98, 40, 160),
					},
				},
				{
					Name = "Immortal Phoenix",
					Colors = {
						body = rgb(255, 250, 236),
						belly = rgb(255, 214, 92),
						glow = rgb(96, 236, 255),
						accent = rgb(255, 176, 36),
					},
				},
			}
		),
		AreaId = "DragonStarForge",
		AreaName = "Dragon Star Forge",
		LandmarkModel = "area_infernal",
		MinY = 12800,
		UpgradeChance = 0.20,
		SkyColor = rgb(232, 84, 30),
		DecayColor = rgb(92, 18, 14),
		AmbientColor = rgb(152, 72, 44),
		OutdoorAmbient = rgb(196, 96, 54),
		TintColor = rgb(255, 230, 212),
		Brightness = 2.7,
		ClockTime = 17.8,
		AtmosphereDensity = 0.38,
		Drift = {
			Shape = Enum.PartType.Block,
			Material = Enum.Material.CrackedLava,
			Colors = { rgb(255, 104, 30), rgb(70, 40, 44), rgb(255, 168, 48) },
			Size = Vector3.new(1.1, 0.9, 1),
		},
	}),
	table.freeze({
		Rarity = "Abyssal",
		EggName = "Kraken Pearl Egg",
		ThemeTag = "DEEP SPACE OCEAN",
		EggModel = "egg_abyssal",
		Color = rgb(56, 140, 255),
		HatchSeconds = 375,
		BaseCashPerSec = 16_000,
		SellValue = 1_400_000,
		Guards = 3,
		Shields = 3,
		PetScale = 1.60,
		Pets = pets(
			{ "pet_baby_kraken", "pet_space_whale", "pet_angler_fish" },
			{ "Baby Kraken", "Space Whale", "Angler Fish" },
			{
				{
					Name = "Royal Kraken",
					Colors = {
						body = rgb(206, 40, 74),
						accent = rgb(255, 208, 62),
						glow = rgb(255, 208, 62),
					},
				},
				{
					Name = "Galaxy Whale",
					Colors = {
						body = rgb(40, 18, 88),
						belly = rgb(255, 122, 226),
						glow = rgb(255, 236, 130),
					},
				},
				{
					Name = "Abyss Angler",
					Colors = {
						body = rgb(14, 12, 24),
						accent = rgb(80, 20, 40),
						glow = rgb(255, 48, 72),
					},
				},
			}
		),
		AreaId = "DeepSpaceOcean",
		AreaName = "Deep Space Ocean",
		LandmarkModel = "area_abyssal",
		MinY = 17_500,
		UpgradeChance = 0.19,
		SkyColor = rgb(28, 96, 190),
		DecayColor = rgb(6, 22, 70),
		AmbientColor = rgb(48, 92, 156),
		OutdoorAmbient = rgb(62, 124, 200),
		TintColor = rgb(218, 238, 255),
		Brightness = 2.2,
		ClockTime = 4.6,
		AtmosphereDensity = 0.44,
		Drift = {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Glass,
			Colors = { rgb(120, 214, 255), rgb(60, 130, 255), rgb(150, 255, 236) },
			Size = Vector3.new(1, 1, 1),
		},
	}),
	table.freeze({
		Rarity = "Chrono",
		EggName = "Time Rift Egg",
		ThemeTag = "CLOCKWORK RIFT",
		EggModel = "egg_chrono",
		Color = rgb(255, 196, 66),
		HatchSeconds = 415,
		BaseCashPerSec = 27_000,
		SellValue = 2_500_000,
		Guards = 3,
		Shields = 3,
		PetScale = 1.65,
		Pets = pets(
			{ "pet_clockwork_owl", "pet_gear_turtle", "pet_hourglass_fox" },
			{ "Clockwork Owl", "Gear Turtle", "Hourglass Fox" },
			{
				{
					Name = "Midnight Owl",
					Colors = {
						body = rgb(32, 34, 84),
						belly = rgb(150, 160, 230),
						glow = rgb(255, 92, 220),
					},
				},
				{
					Name = "Quantum Turtle",
					Colors = {
						body = rgb(90, 240, 255),
						accent = rgb(26, 24, 60),
						glow = rgb(255, 80, 200),
					},
				},
				{
					Name = "Timeless Fox",
					Colors = {
						body = rgb(240, 246, 255),
						belly = rgb(120, 226, 255),
						glow = rgb(196, 98, 255),
					},
				},
			}
		),
		AreaId = "ClockworkTimeRift",
		AreaName = "Clockwork Time Rift",
		LandmarkModel = "area_chrono",
		MinY = 24_000,
		UpgradeChance = 0.18,
		SkyColor = rgb(196, 140, 62),
		DecayColor = rgb(62, 34, 82),
		AmbientColor = rgb(140, 104, 84),
		OutdoorAmbient = rgb(180, 136, 96),
		TintColor = rgb(255, 244, 222),
		Brightness = 2.6,
		ClockTime = 5.8,
		AtmosphereDensity = 0.36,
		Drift = {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Colors = { rgb(255, 200, 74), rgb(206, 138, 66), rgb(110, 234, 255) },
			Size = Vector3.new(0.25, 1.2, 1.2),
		},
	}),
	table.freeze({
		Rarity = "Void",
		EggName = "Event Horizon Egg",
		ThemeTag = "BLACK HOLE",
		EggModel = "egg_void",
		Color = rgb(170, 72, 255),
		HatchSeconds = 460,
		BaseCashPerSec = 46_000,
		SellValue = 4_400_000,
		Guards = 3,
		Shields = 3,
		PetScale = 1.70,
		Pets = pets(
			{ "pet_void_cat", "pet_shadow_serpent", "pet_eclipse_moth" },
			{ "Void Cat", "Shadow Serpent", "Eclipse Moth" },
			{
				{
					Name = "Singularity Cat",
					Colors = { glow = rgb(255, 150, 46), accent = rgb(255, 92, 40) },
				},
				{
					Name = "Antimatter Serpent",
					Colors = {
						body = rgb(236, 240, 255),
						belly = rgb(120, 130, 170),
						accent = rgb(20, 16, 34),
						glow = rgb(255, 40, 90),
					},
				},
				{
					Name = "Supernova Moth",
					Colors = {
						body = rgb(255, 246, 226),
						accent = rgb(255, 112, 52),
						glow = rgb(98, 246, 255),
					},
				},
			}
		),
		AreaId = "TheBlackHole",
		AreaName = "The Black Hole",
		LandmarkModel = "area_void",
		MinY = 32_500,
		UpgradeChance = 0.17,
		SkyColor = rgb(44, 18, 84),
		DecayColor = rgb(6, 2, 16),
		AmbientColor = rgb(70, 46, 112),
		OutdoorAmbient = rgb(92, 60, 146),
		TintColor = rgb(236, 220, 255),
		Brightness = 1.9,
		ClockTime = 0.4,
		AtmosphereDensity = 0.42,
		Drift = {
			Shape = Enum.PartType.Block,
			Material = Enum.Material.Neon,
			Colors = { rgb(170, 72, 255), rgb(20, 8, 36), rgb(255, 128, 48) },
			Size = Vector3.new(0.35, 2.2, 0.35),
		},
	}),
	table.freeze({
		Rarity = "Divine",
		EggName = "Halo Egg",
		ThemeTag = "GATES OF DAWN",
		EggModel = "egg_divine",
		Color = rgb(255, 236, 150),
		HatchSeconds = 520,
		BaseCashPerSec = 78_000,
		SellValue = 7_800_000,
		Guards = 3,
		Shields = 3,
		PetScale = 1.76,
		Pets = pets(
			{ "pet_star_unicorn", "pet_cherub_lamb", "pet_sun_lion" },
			{ "Star Unicorn", "Cherub Lamb", "Sun Lion" },
			{
				{
					Name = "Nightmare Unicorn",
					Colors = {
						body = rgb(24, 18, 40),
						accent = rgb(140, 40, 255),
						glow = rgb(255, 60, 110),
						metal = rgb(170, 180, 210),
					},
				},
				{
					Name = "Archangel Lamb",
					Colors = {
						body = rgb(255, 222, 120),
						belly = rgb(255, 255, 255),
						glow = rgb(120, 246, 255),
					},
				},
				{
					Name = "Eternal Lion",
					Colors = {
						body = rgb(246, 250, 255),
						accent = rgb(70, 170, 255),
						glow = rgb(255, 255, 255),
					},
				},
			}
		),
		AreaId = "HeavensGate",
		AreaName = "Heaven's Gate",
		LandmarkModel = "area_divine",
		MinY = 44_000,
		UpgradeChance = 0.16,
		SkyColor = rgb(255, 232, 176),
		DecayColor = rgb(206, 168, 120),
		AmbientColor = rgb(176, 160, 134),
		OutdoorAmbient = rgb(214, 198, 166),
		TintColor = rgb(255, 250, 236),
		Brightness = 3.2,
		ClockTime = 13.2,
		AtmosphereDensity = 0.36,
		Drift = {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.SmoothPlastic,
			Colors = { rgb(255, 255, 255), rgb(255, 244, 214), rgb(255, 220, 120) },
			Size = Vector3.new(1, 1, 1),
		},
	}),
	table.freeze({
		Rarity = "Patrik",
		EggName = "Golden Patrik Egg",
		ThemeTag = "PLANET PATRIK",
		EggModel = "egg_patrik",
		Color = rgb(255, 206, 40),
		HatchSeconds = 600,
		BaseCashPerSec = 135_000,
		SellValue = 14_000_000,
		Guards = 3,
		Shields = 3,
		PetScale = 1.85,
		Pets = pets(
			{ "pet_cabbage_titan", "pet_sofa_patrik", "pet_patrik_emperor" },
			{ "Kapustochka Titan", "Sofa Patrik", "Patrik Emperor" },
			{
				{
					Name = "Void Kapustochka Titan",
					Colors = {
						body = rgb(66, 30, 96),
						accent = rgb(38, 16, 62),
						belly = rgb(196, 110, 255),
						glow = rgb(120, 255, 80),
					},
				},
				{
					Name = "Galaxy Sofa Patrik",
					Colors = {
						accent = rgb(40, 26, 110),
						pattern = rgb(120, 236, 255),
						glow = rgb(255, 110, 236),
					},
				},
				{
					Name = "The First Patrik",
					Colors = {
						body = rgb(255, 206, 52),
						belly = rgb(255, 246, 206),
						accent = rgb(250, 250, 255),
						glow = rgb(96, 240, 255),
					},
					Material = Enum.Material.Metal,
				},
			}
		),
		AreaId = "PlanetPatrik",
		AreaName = "Planet Patrik",
		LandmarkModel = "area_patrik",
		MinY = 60_000,
		UpgradeChance = 0.15,
		SkyColor = rgb(168, 232, 98),
		DecayColor = rgb(86, 120, 50),
		AmbientColor = rgb(132, 150, 92),
		OutdoorAmbient = rgb(170, 196, 112),
		TintColor = rgb(252, 255, 232),
		Brightness = 3.0,
		ClockTime = 9.4,
		AtmosphereDensity = 0.32,
		Drift = {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Grass,
			Colors = { rgb(126, 214, 82), rgb(176, 240, 120), rgb(255, 206, 40) },
			Size = Vector3.new(1, 1, 1),
		},
	}),
} :: { any }) :: { SpaceAreaDef }

local AREA_BY_RARITY: { [string]: SpaceAreaDef } = {}
local AREA_BY_ID: { [string]: SpaceAreaDef } = {}
local PET_BY_NAME: { [string]: SpacePetDef } = {}
for _, area in AREAS do
	AREA_BY_RARITY[area.Rarity] = area
	AREA_BY_ID[area.AreaId] = area
	for _, pet in area.Pets do
		PET_BY_NAME[pet.Name] = pet
	end
end

local SpaceEggConfig = {
	Areas = AREAS,
	-- Planet Patrik ends here; higher jumps are Endless Deep Space
	EndlessStartY = 75_000,
}

function SpaceEggConfig.GetByRarity(rarity: string): SpaceAreaDef?
	return AREA_BY_RARITY[rarity]
end

function SpaceEggConfig.GetByAreaId(areaId: string): SpaceAreaDef?
	return AREA_BY_ID[areaId]
end

-- Expects the base name, without a tier or HUGE prefix
function SpaceEggConfig.GetPet(baseName: string): SpacePetDef?
	return PET_BY_NAME[baseName]
end

return table.freeze(SpaceEggConfig)
