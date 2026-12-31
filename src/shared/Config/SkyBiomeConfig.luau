--!strict
-- Jump-Into-Space Biome Layers, Jump Power Training Curve & Altitude-Based Egg Rewards.
-- Inspired by Throw An Egg Into Space, adapted for PUPUPOMPPU: the player rockets upward
-- through 18 changing Sky & Space Biomes (the last ten come from SpaceEggConfig), and their apex altitude + biome stage determines
-- the Egg Rarity they grab before Sky-Dropping onto the Tachyon Flow Escape Track!

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

local EggConfig = require(script.Parent:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(script.Parent:WaitForChild("GameConfig") :: ModuleScript)
local SpaceEggConfig = require(script.Parent:WaitForChild("SpaceEggConfig") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type SkyBiomeDef = PupupomppuTypes.SkyBiomeDef
type DancePadUpgradeDef = PupupomppuTypes.DancePadUpgradeDef

-- One egg of the climb: Chance (0..1) is the real chance of this egg or a better one
export type LadderStep = { Rarity: EggRarity, Chance: number }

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

local BASE_BIOMES: { SkyBiomeDef } = table.freeze({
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
local BIOMES: { SkyBiomeDef } = table.clone(BASE_BIOMES)

-- Every deep-space area gives the previous area's egg and can upgrade to its own
for i, area in SpaceEggConfig.Areas do
	local nextArea = SpaceEggConfig.Areas[i + 1]
	table.insert(
		BIOMES,
		table.freeze({
			Id = area.AreaId,
			Order = #BIOMES + 1,
			DisplayName = area.AreaName,
			MinY = area.MinY,
			MaxY = if nextArea then nextArea.MinY else SpaceEggConfig.EndlessStartY,
			AccentColor = area.Color,
			RewardRarity = BIOMES[#BIOMES].UpgradeRarity :: EggRarity,
			UpgradeRarity = area.Rarity :: EggRarity,
			BaseUpgradeChance = area.UpgradeChance,
			SkyColor = area.SkyColor,
			DecayColor = area.DecayColor,
			AmbientColor = area.AmbientColor,
			OutdoorAmbient = area.OutdoorAmbient,
			Brightness = area.Brightness,
			ClockTime = area.ClockTime,
			AtmosphereDensity = area.AtmosphereDensity,
			TintColor = area.TintColor,
		}) :: SkyBiomeDef
	)
end
table.freeze(BIOMES)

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
	-- Above the last area: endless bonuses start here
	EndlessStartY = SpaceEggConfig.EndlessStartY,
	MaxVisualApexY = 100_000,
	MaxUpgradeChance = 0.92,
	-- Fast start, slow arrival: how the ascent eases out towards its top
	AscentEasePower = 2.35,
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

local DEEP_SPACE_CURVE_START = 2600
local DEEP_SPACE_CURVE_POWER = 1.6

-- Computes deterministic apex altitude in studs from JumpPower + Bunny Legs + Timing Multiplier.
function SkyBiomeConfig.ComputeApexAltitude(
	jumpPower: number,
	legId: string,
	timingMultiplier: number
): number
	local legBonus = LEG_ALTITUDE_BONUS[legId] or 45
	local powerTerm = 26 * (math.max(1, jumpPower) ^ 0.58)
	local rawHeight = (legBonus + powerTerm) * math.clamp(timingMultiplier, 0.85, 1.45)
	-- The deep-space areas get further and further apart, so height grows faster up there
	if rawHeight > DEEP_SPACE_CURVE_START then
		rawHeight = DEEP_SPACE_CURVE_START
			* (rawHeight / DEEP_SPACE_CURVE_START) ^ DEEP_SPACE_CURVE_POWER
	end
	return math.clamp(math.floor(rawHeight + 0.5), 115, SkyBiomeConfig.MaxVisualApexY)
end

-- Computes punchy rocket-jump ascent duration (2.4s .. 6.4s) so even Planet Patrik jumps feel fast & juicy!
function SkyBiomeConfig.ComputeAscentDuration(apexY: number): number
	local norm = math.clamp((apexY - 120) / 1900, 0, 1)
	-- One more second-and-a-bit for the ten areas above The Multiverse
	local deep = math.clamp(math.log(math.max(apexY, 1) / 3200) / math.log(75_000 / 3200), 0, 1)
	return 2.4 + norm * 2.8 + deep * 1.2
end

-- Height of the character `progress` (0..1) into the ascent. The client flies this curve and the server checks
-- against it. Endless jumps have no height limit, but the character never flies so far up that rendering and physics
-- lose their precision.
function SkyBiomeConfig.GetAscentAltitude(startY: number, apexY: number, progress: number): number
	local eased = 1 - (1 - math.clamp(progress, 0, 1)) ^ SkyBiomeConfig.AscentEasePower
	return startY + (math.min(apexY, SkyBiomeConfig.MaxVisualApexY) - startY) * eased
end

-- Where a jump finds this egg, read from the rules of the roll: from the first height every jump gives it (or a better
-- one), and from the second it is the next egg up. The first is nil for an egg no area gives for sure, the second for
-- one that is never the next egg.
function SkyBiomeConfig.GetEggHeights(rarity: EggRarity): (number?, number?)
	local sureY: number?, chanceY: number? = nil, nil
	for _, biome in BIOMES do
		if biome.RewardRarity == rarity then
			sureY = sureY or biome.MinY
		elseif biome.UpgradeRarity == rarity then
			chanceY = chanceY or biome.MinY
		end
	end
	if not sureY and rarity == EggConfig.Order[#EggConfig.Order] then
		-- The first Endless bonus tier always gives the top egg
		sureY = SkyBiomeConfig.EndlessStartY + GameConfig.EndlessDeepSpaceTierStepStuds
	end
	return sureY, chanceY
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
	return math.clamp(
		(biome.BaseUpgradeChance + stageBonus) * math.max(1, luckMultiplier),
		0,
		SkyBiomeConfig.MaxUpgradeChance
	)
end

-- After the first upgrade the egg keeps climbing: chance of every further tier (0.15..0.30)
function SkyBiomeConfig.GetClimbChance(upgradeChance: number): number
	if upgradeChance <= 0 then
		return 0
	end
	local norm = math.clamp(upgradeChance / SkyBiomeConfig.MaxUpgradeChance, 0, 1)
	return 0.15 + 0.15 * norm * norm
end

-- All eggs this jump can give, worst first. The roll below and the "1 IN X" ladder on screen both
-- read this list, so what the player sees is always the chance the server used.
function SkyBiomeConfig.GetRewardLadder(
	rewardRarity: EggRarity,
	upgradeChance: number
): { LadderStep }
	local ladder: { LadderStep } = { { Rarity = rewardRarity, Chance = 1 } }
	if upgradeChance <= 0 then
		return ladder
	end
	local climb = SkyBiomeConfig.GetClimbChance(upgradeChance)
	local chance = upgradeChance
	for rank = EggConfig.GetRank(rewardRarity) + 1, #EggConfig.Order do
		table.insert(ladder, { Rarity = EggConfig.Order[rank], Chance = chance })
		chance *= climb
	end
	return ladder
end

-- Where this egg sits on the jump's ladder: how many rarities it jumped and its real chance.
-- An egg the jump could not roll by itself (a bonus gave it) counts as sure: 0 jumps, chance 1.
function SkyBiomeConfig.GetRollResult(
	baseRarity: EggRarity,
	rewardRarity: EggRarity,
	upgradeChance: number
): (number, number)
	local steps = EggConfig.GetRank(rewardRarity) - EggConfig.GetRank(baseRarity)
	local step = SkyBiomeConfig.GetRewardLadder(baseRarity, upgradeChance)[steps + 1]
	if steps <= 0 or not step then
		return 0, 1
	end
	return steps, step.Chance
end

local ONE_IN_SUFFIXES = table.freeze({
	{ Value = 1e24, Name = "SEPTILLION" },
	{ Value = 1e21, Name = "SEXTILLION" },
	{ Value = 1e18, Name = "QUINTILLION" },
	{ Value = 1e15, Name = "QUADRILLION" },
	{ Value = 1e12, Name = "TRILLION" },
})

-- 0.24 -> "1 IN 4.2", 0.0001 -> "1 IN 10,000"
function SkyBiomeConfig.FormatOneIn(chance: number): string
	if chance <= 0 then
		return "1 IN ???"
	end
	local n = 1 / math.min(1, chance)
	if n < 9.95 then
		local text = string.format("%.1f", n)
		return "1 IN " .. (string.gsub(text, "%.0$", ""))
	end
	for _, suffix in ONE_IN_SUFFIXES do
		if n >= suffix.Value then
			return string.format("1 IN %.1f %s", n / suffix.Value, suffix.Name)
		end
	end
	local digits = string.format("%.0f", n)
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return "1 IN " .. (string.gsub(string.reverse(grouped), "^,", ""))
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
	local roll = if rng then rng:NextNumber() else math.random()
	for _, step in SkyBiomeConfig.GetRewardLadder(rarity, chance) do
		if roll >= step.Chance then
			break
		end
		luckyUpgrade = step.Rarity ~= biome.RewardRarity
		rarity = step.Rarity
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
