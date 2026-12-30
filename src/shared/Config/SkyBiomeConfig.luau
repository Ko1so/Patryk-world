--!strict
-- Jump-Into-Space Biome Layers, Jump Power Training Curve & Altitude-Based Egg Rewards.
-- Inspired by Throw An Egg Into Space, adapted for PUPUPOMPPU: the player rockets upward
-- through 8 changing Sky & Space Biomes, and their apex altitude + biome stage determines
-- the Egg Rarity they grab before Sky-Dropping onto the Tachyon Flow Escape Track!

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type SkyBiomeDef = PupupomppuTypes.SkyBiomeDef
type DancePadUpgradeDef = PupupomppuTypes.DancePadUpgradeDef

local DANCE_PAD_UPGRADES: { DancePadUpgradeDef } = table.freeze({
	table.freeze({
		Level = 1,
		DisplayName = "Meadow Dance Mat",
		Cost = 0,
		Multiplier = 1.0,
		PadColor = Color3.fromRGB(80, 255, 130),
		RingColor = Color3.fromRGB(255, 222, 85),
	}),
	table.freeze({
		Level = 2,
		DisplayName = "Spring Beat Pad",
		Cost = 250,
		Multiplier = 1.75,
		PadColor = Color3.fromRGB(55, 230, 255),
		RingColor = Color3.fromRGB(165, 255, 255),
	}),
	table.freeze({
		Level = 3,
		DisplayName = "Disco Groove Stage",
		Cost = 1200,
		Multiplier = 3.0,
		PadColor = Color3.fromRGB(255, 210, 55),
		RingColor = Color3.fromRGB(255, 130, 45),
	}),
	table.freeze({
		Level = 4,
		DisplayName = "Starlight Rave Deck",
		Cost = 5500,
		Multiplier = 5.5,
		PadColor = Color3.fromRGB(175, 95, 255),
		RingColor = Color3.fromRGB(95, 225, 255),
	}),
	table.freeze({
		Level = 5,
		DisplayName = "Solar Supernova Floor",
		Cost = 22000,
		Multiplier = 8.5,
		PadColor = Color3.fromRGB(255, 120, 45),
		RingColor = Color3.fromRGB(255, 235, 90),
	}),
	table.freeze({
		Level = 6,
		DisplayName = "Multiverse Prismatic Stage",
		Cost = 150000,
		Multiplier = 14.0,
		PadColor = Color3.fromRGB(255, 85, 245),
		RingColor = Color3.fromRGB(80, 255, 245),
	}),
	table.freeze({
		Level = 7,
		DisplayName = "Nebula Bass Deck",
		Cost = 750000,
		Multiplier = 24.0,
		PadColor = Color3.fromRGB(92, 165, 255),
		RingColor = Color3.fromRGB(255, 115, 235),
	}),
	table.freeze({
		Level = 8,
		DisplayName = "Hypernova Pulse Arena",
		Cost = 5000000,
		Multiplier = 48.0,
		PadColor = Color3.fromRGB(255, 92, 110),
		RingColor = Color3.fromRGB(255, 224, 72),
	}),
	table.freeze({
		Level = 9,
		DisplayName = "Void Phonk Overdrive",
		Cost = 60000000,
		Multiplier = 90.0,
		PadColor = Color3.fromRGB(158, 64, 255),
		RingColor = Color3.fromRGB(72, 255, 214),
	}),
	table.freeze({
		Level = 10,
		DisplayName = "Dark Matter Dance Core",
		Cost = 500000000,
		Multiplier = 180.0,
		PadColor = Color3.fromRGB(88, 42, 178),
		RingColor = Color3.fromRGB(255, 72, 212),
	}),
	table.freeze({
		Level = 11,
		DisplayName = "Quantum Galaxy Stage",
		Cost = 4000000000,
		Multiplier = 340.0,
		PadColor = Color3.fromRGB(64, 244, 255),
		RingColor = Color3.fromRGB(255, 232, 92),
	}),
	table.freeze({
		Level = 12,
		DisplayName = "Godlike Patrik Club Floor",
		Cost = 25000000000,
		Multiplier = 600.0,
		PadColor = Color3.fromRGB(255, 218, 54),
		RingColor = Color3.fromRGB(255, 86, 244),
	}),
})

local BIOMES: { SkyBiomeDef } = table.freeze({
	table.freeze({
		Id = "SunnyMeadow",
		Order = 1,
		DisplayName = "Sunny Meadow",
		MinY = 0,
		MaxY = 130,
		AccentColor = Color3.fromRGB(115, 224, 120),
		RewardRarity = "Common",
		UpgradeRarity = nil,
		BaseUpgradeChance = 0,
		SkyColor = Color3.fromRGB(200, 220, 245),
		DecayColor = Color3.fromRGB(130, 168, 220),
		AmbientColor = Color3.fromRGB(110, 128, 162),
		OutdoorAmbient = Color3.fromRGB(115, 138, 185),
		Brightness = 3.0,
		ClockTime = 10.5,
		AtmosphereDensity = 0.20,
		TintColor = Color3.fromRGB(255, 253, 248),
	}),
	table.freeze({
		Id = "CloudKingdom",
		Order = 2,
		DisplayName = "Cloud Kingdom",
		MinY = 130,
		MaxY = 340,
		AccentColor = Color3.fromRGB(75, 225, 255),
		RewardRarity = "Common",
		UpgradeRarity = "Rare",
		BaseUpgradeChance = 0.12,
		SkyColor = Color3.fromRGB(175, 232, 255),
		DecayColor = Color3.fromRGB(110, 195, 255),
		AmbientColor = Color3.fromRGB(120, 156, 200),
		OutdoorAmbient = Color3.fromRGB(135, 182, 228),
		Brightness = 3.2,
		ClockTime = 11.2,
		AtmosphereDensity = 0.24,
		TintColor = Color3.fromRGB(244, 252, 255),
	}),
	table.freeze({
		Id = "EmeraldSkyline",
		Order = 3,
		DisplayName = "Emerald Skyline",
		MinY = 340,
		MaxY = 600,
		AccentColor = Color3.fromRGB(75, 245, 135),
		RewardRarity = "Rare",
		UpgradeRarity = "Festive",
		BaseUpgradeChance = 0.22,
		SkyColor = Color3.fromRGB(135, 242, 210),
		DecayColor = Color3.fromRGB(70, 185, 160),
		AmbientColor = Color3.fromRGB(88, 152, 148),
		OutdoorAmbient = Color3.fromRGB(102, 180, 168),
		Brightness = 2.9,
		ClockTime = 14.5,
		AtmosphereDensity = 0.26,
		TintColor = Color3.fromRGB(235, 255, 248),
	}),
	table.freeze({
		Id = "EdgeOfSpace",
		Order = 4,
		DisplayName = "Edge of Space",
		MinY = 600,
		MaxY = 860,
		AccentColor = Color3.fromRGB(175, 105, 255),
		RewardRarity = "Epic",
		UpgradeRarity = "Brainrot",
		BaseUpgradeChance = 0.24,
		SkyColor = Color3.fromRGB(78, 68, 155),
		DecayColor = Color3.fromRGB(40, 28, 96),
		AmbientColor = Color3.fromRGB(68, 62, 128),
		OutdoorAmbient = Color3.fromRGB(86, 76, 156),
		Brightness = 2.3,
		ClockTime = 18.4,
		AtmosphereDensity = 0.30,
		TintColor = Color3.fromRGB(232, 224, 255),
	}),
	table.freeze({
		Id = "TheMoon",
		Order = 5,
		DisplayName = "The Moon",
		MinY = 860,
		MaxY = 1150,
		AccentColor = Color3.fromRGB(182, 216, 255),
		RewardRarity = "Brainrot",
		UpgradeRarity = "Legendary",
		BaseUpgradeChance = 0.32,
		SkyColor = Color3.fromRGB(48, 62, 102),
		DecayColor = Color3.fromRGB(18, 24, 52),
		AmbientColor = Color3.fromRGB(74, 88, 122),
		OutdoorAmbient = Color3.fromRGB(98, 114, 152),
		Brightness = 2.1,
		ClockTime = 21.5,
		AtmosphereDensity = 0.34,
		TintColor = Color3.fromRGB(228, 238, 255),
	}),
	table.freeze({
		Id = "TheSun",
		Order = 6,
		DisplayName = "The Sun",
		MinY = 1150,
		MaxY = 1450,
		AccentColor = Color3.fromRGB(255, 195, 55),
		RewardRarity = "Legendary",
		UpgradeRarity = "Creator",
		BaseUpgradeChance = 0.28,
		SkyColor = Color3.fromRGB(255, 168, 68),
		DecayColor = Color3.fromRGB(185, 72, 24),
		AmbientColor = Color3.fromRGB(165, 102, 54),
		OutdoorAmbient = Color3.fromRGB(205, 134, 68),
		Brightness = 3.5,
		ClockTime = 17.2,
		AtmosphereDensity = 0.28,
		TintColor = Color3.fromRGB(255, 240, 214),
	}),
	table.freeze({
		Id = "CrimsonNebula",
		Order = 7,
		DisplayName = "Crimson Nebula",
		MinY = 1450,
		MaxY = 1800,
		AccentColor = Color3.fromRGB(255, 65, 118),
		RewardRarity = "Creator",
		UpgradeRarity = "Mythic",
		BaseUpgradeChance = 0.36,
		SkyColor = Color3.fromRGB(158, 34, 86),
		DecayColor = Color3.fromRGB(68, 14, 46),
		AmbientColor = Color3.fromRGB(124, 42, 76),
		OutdoorAmbient = Color3.fromRGB(156, 54, 96),
		Brightness = 2.4,
		ClockTime = 20.4,
		AtmosphereDensity = 0.36,
		TintColor = Color3.fromRGB(255, 218, 232),
	}),
	table.freeze({
		Id = "TheMultiverse",
		Order = 8,
		DisplayName = "The Multiverse",
		MinY = 1800,
		MaxY = 3200,
		AccentColor = Color3.fromRGB(255, 95, 248),
		RewardRarity = "Mythic",
		UpgradeRarity = "Cosmic",
		BaseUpgradeChance = 0.25,
		SkyColor = Color3.fromRGB(98, 48, 198),
		DecayColor = Color3.fromRGB(24, 16, 72),
		AmbientColor = Color3.fromRGB(108, 68, 178),
		OutdoorAmbient = Color3.fromRGB(132, 92, 218),
		Brightness = 2.8,
		ClockTime = 22.8,
		AtmosphereDensity = 0.38,
		TintColor = Color3.fromRGB(246, 226, 255),
	}),
})

local LEG_POWER_GAIN: { [string]: number } = table.freeze({
	StarterPaws = 2,
	SpringHares = 6,
	StormKickers = 16,
	SolarStriders = 42,
	MythicLeapers = 110,
})

local LEG_ALTITUDE_BONUS: { [string]: number } = table.freeze({
	StarterPaws = 45,
	SpringHares = 135,
	StormKickers = 260,
	SolarStriders = 440,
	MythicLeapers = 700,
})

local SkyBiomeConfig = {
	Biomes = BIOMES,
	DancePadUpgrades = DANCE_PAD_UPGRADES,
	MaxDancePadLevel = #DANCE_PAD_UPGRADES,
	StartingJumpPower = 10,
	MaxJumpPower = 5_000_000,
	TrainCooldownSeconds = 0.34,
	DanceTickSeconds = 0.52,
	DanceExitCooldownSeconds = 1.8,
	GymPadMultiplier = 2.0,
	GymPadRadiusStuds = 16,
	PetPowerBonusPerPet = 0.08,
	MaxVisualApexY = 2600,
}

function SkyBiomeConfig.GetDancePadUpgrade(level: number): DancePadUpgradeDef
	local idx = math.clamp(math.floor(level), 1, #DANCE_PAD_UPGRADES)
	return DANCE_PAD_UPGRADES[idx]
end

function SkyBiomeConfig.GetNextDancePadUpgrade(level: number): DancePadUpgradeDef?
	local nextIdx = math.floor(level) + 1
	if nextIdx >= 1 and nextIdx <= #DANCE_PAD_UPGRADES then
		return DANCE_PAD_UPGRADES[nextIdx]
	end
	return nil
end

function SkyBiomeConfig.GetGainPerRep(
	legId: string,
	petCount: number,
	onGymPad: boolean,
	dancePadLevel: number?
): number
	local base = LEG_POWER_GAIN[legId] or 2
	local petMult = 1 + math.min(petCount, 12) * SkyBiomeConfig.PetPowerBonusPerPet
	local gymMult = if onGymPad then SkyBiomeConfig.GymPadMultiplier else 1.0
	local padDef = SkyBiomeConfig.GetDancePadUpgrade(dancePadLevel or 1)
	return math.max(1, math.floor(base * petMult * gymMult * padDef.Multiplier + 0.5))
end

-- Classifies timing bar accuracy (0..1) into GOOD (0.95x), GREAT (1.15x), or PERFECT (1.35x)
function SkyBiomeConfig.EvaluateTiming(chargeAlpha: number): (string, number)
	local a = math.clamp(chargeAlpha, 0, 1)
	if a >= 0.88 then
		return "PERFECT!", 1.35
	elseif a >= 0.65 then
		return "GREAT!", 1.15
	end
	return "GOOD", 0.95
end

-- Computes deterministic apex altitude in studs from JumpPower + Bunny Legs + Timing Multiplier.
function SkyBiomeConfig.ComputeApexAltitude(
	jumpPower: number,
	legId: string,
	timingMultiplier: number
): number
	local legBonus = LEG_ALTITUDE_BONUS[legId] or 45
	local powerTerm = 26 * (math.max(1, jumpPower) ^ 0.58)
	local rawHeight = (legBonus + powerTerm) * math.clamp(timingMultiplier, 0.85, 1.45)
	return math.clamp(math.floor(rawHeight + 0.5), 115, SkyBiomeConfig.MaxVisualApexY)
end

-- Computes punchy rocket-jump ascent duration (2.4s .. 5.2s) so even Multiverse jumps feel fast & juicy!
function SkyBiomeConfig.ComputeAscentDuration(apexY: number): number
	local norm = math.clamp((apexY - 120) / 1900, 0, 1)
	return 2.4 + norm * 2.8
end

-- Returns the BiomeDef, Stage (1..3 -> I/II/III), and next BiomeDef for any altitude Y.
function SkyBiomeConfig.GetBiomeForAltitude(altitudeY: number): (SkyBiomeDef, number, SkyBiomeDef?)
	local y = math.max(0, altitudeY)
	local selected = BIOMES[1]
	local nextBiome: SkyBiomeDef? = BIOMES[2]

	for i = 1, #BIOMES do
		local b = BIOMES[i]
		if y >= b.MinY then
			selected = b
			nextBiome = BIOMES[i + 1]
		else
			break
		end
	end

	local span = math.max(1, selected.MaxY - selected.MinY)
	local progress = math.clamp((y - selected.MinY) / span, 0, 0.999)
	local stage = math.clamp(math.floor(progress * 3) + 1, 1, 3)

	return selected, stage, nextBiome
end

-- Real chance (0..0.92) of the next Egg tier up. Stage I = +0%, Stage II = +12%, Stage III = +28%.
-- The roll and the odds shown to the player both come from here, so they can never drift apart.
function SkyBiomeConfig.GetUpgradeChance(
	biome: SkyBiomeDef,
	stage: number,
	luckMultiplier: number
): number
	if not biome.UpgradeRarity or biome.BaseUpgradeChance <= 0 then
		return 0
	end
	local stageBonus = if stage == 3 then 0.28 elseif stage == 2 then 0.12 else 0
	return math.clamp((biome.BaseUpgradeChance + stageBonus) * math.max(1, luckMultiplier), 0, 0.92)
end

function SkyBiomeConfig.RollRewardRarity(
	apexY: number,
	luckMultiplier: number,
	rng: Random?
): (EggRarity, boolean, SkyBiomeDef, number)
	local biome, stage = SkyBiomeConfig.GetBiomeForAltitude(apexY)
	local rarity: EggRarity = biome.RewardRarity
	local luckyUpgrade = false

	local chance = SkyBiomeConfig.GetUpgradeChance(biome, stage, luckMultiplier)
	if biome.UpgradeRarity and chance > 0 then
		local roll = if rng then rng:NextNumber() else math.random()
		if roll < chance then
			rarity = biome.UpgradeRarity
			luckyUpgrade = true
		end
	end

	return rarity, luckyUpgrade, biome, stage
end

function SkyBiomeConfig.StageToRoman(stage: number): string
	if stage >= 3 then
		return "III"
	elseif stage == 2 then
		return "II"
	end
	return "I"
end

return table.freeze(SkyBiomeConfig)
