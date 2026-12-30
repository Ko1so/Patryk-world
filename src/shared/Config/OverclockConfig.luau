--!strict
-- M15-02 part 3/4: Overclock Breeder (Normal -> CosmicPrismatic 20x) & Enchant Lab (Tier I-V MYTHIC).
-- Zero break / zero downgrade on fail: failed attempts build persistent Overclock Pity up to 60%!

export type EvolutionTierId = "Normal" | "Golden" | "Rainbow" | "DarkMatter" | "CosmicPrismatic"

export type EvolutionDef = {
	Id: EvolutionTierId,
	Index: number,
	DisplayName: string,
	Prefix: string,
	Multiplier: number,
	BaseFuelPoints: number,
	AccentColor: Color3,
	AnnounceServer: boolean,
}

local EVOLUTION_ORDER: { EvolutionTierId } = table.freeze({
	"Normal",
	"Golden",
	"Rainbow",
	"DarkMatter",
	"CosmicPrismatic",
})

local EVOLUTION_DEFS: { [EvolutionTierId]: EvolutionDef } = table.freeze({
	Normal = table.freeze({
		Id = "Normal",
		Index = 0,
		DisplayName = "Normal",
		Prefix = "",
		Multiplier = 1.0,
		BaseFuelPoints = 0,
		AccentColor = Color3.fromRGB(200, 214, 232),
		AnnounceServer = false,
	}),
	Golden = table.freeze({
		Id = "Golden",
		Index = 1,
		DisplayName = "Golden",
		Prefix = "Golden ",
		Multiplier = 2.5,
		BaseFuelPoints = 120,
		AccentColor = Color3.fromRGB(255, 212, 54),
		AnnounceServer = false,
	}),
	Rainbow = table.freeze({
		Id = "Rainbow",
		Index = 2,
		DisplayName = "Rainbow",
		Prefix = "Prismatic ",
		Multiplier = 5.0,
		BaseFuelPoints = 650,
		AccentColor = Color3.fromRGB(255, 92, 238),
		AnnounceServer = false,
	}),
	DarkMatter = table.freeze({
		Id = "DarkMatter",
		Index = 3,
		DisplayName = "Dark Matter",
		Prefix = "Dark Matter ",
		Multiplier = 10.0,
		BaseFuelPoints = 3800,
		AccentColor = Color3.fromRGB(142, 62, 255),
		AnnounceServer = true,
	}),
	CosmicPrismatic = table.freeze({
		Id = "CosmicPrismatic",
		Index = 4,
		DisplayName = "Cosmic Prismatic",
		Prefix = "Cosmic ",
		Multiplier = 20.0,
		BaseFuelPoints = 22000,
		AccentColor = Color3.fromRGB(72, 245, 255),
		AnnounceServer = true,
	}),
})

local RARITY_FUEL_SCALE: { [string]: number } = table.freeze({
	Common = 1.0,
	Rare = 1.8,
	Festive = 2.6,
	Epic = 4.0,
	Brainrot = 6.5,
	Legendary = 11.0,
	Creator = 18.0,
	Mythic = 32.0,
	Cosmic = 60.0,
	Stellar = 100.0,
	Glacial = 165.0,
	Toxic = 270.0,
	Neon = 440.0,
	Infernal = 720.0,
	Abyssal = 1150.0,
	Chrono = 1850.0,
	Void = 3000.0,
	Divine = 4800.0,
	Patrik = 8000.0,
})

local SACRIFICE_PET_FUEL: { [string]: number } = table.freeze({
	Common = 35,
	Rare = 80,
	Festive = 140,
	Epic = 240,
	Brainrot = 420,
	Legendary = 720,
	Creator = 1100,
	Mythic = 1750,
	Cosmic = 2500,
	Stellar = 3800,
	Glacial = 5600,
	Toxic = 8200,
	Neon = 12000,
	Infernal = 17500,
	Abyssal = 25500,
	Chrono = 37000,
	Void = 54000,
	Divine = 78000,
	Patrik = 115000,
})

local ENCHANT_TIER_FUEL: { number } = table.freeze({
	0, -- Tier 1 (rolled via RollPetEnchant)
	150, -- Tier 1 -> 2
	700, -- Tier 2 -> 3
	3200, -- Tier 3 -> 4
	14000, -- Tier 4 -> 5 MYTHIC
})

local ENCHANT_TIER_LABELS: { string } = table.freeze({
	"I",
	"II",
	"III",
	"IV",
	"V MYTHIC",
})

local TRAIT_TIER_VALUES: { [string]: { number } } = table.freeze({
	MagnetCash = table.freeze({ 0.10, 0.16, 0.24, 0.34, 0.50 }),
	LuckyAura = table.freeze({ 0.08, 0.14, 0.22, 0.32, 0.45 }),
	FastHatch = table.freeze({ 0.06, 0.10, 0.16, 0.22, 0.30 }),
	HeatExtender = table.freeze({ 0.12, 0.20, 0.32, 0.46, 0.65 }),
	HeavyWeight = table.freeze({ 0.12, 0.22, 0.35, 0.50, 0.70 }),
})

local OverclockConfig = {
	EvolutionOrder = EVOLUTION_ORDER,
	EvolutionDefs = EVOLUTION_DEFS,
	CashPerFuelPoint = 100, -- $100 Cash = 1 fuel point
	KapustochkaNormalFuel = 25,
	KapustochkaGoldenFuel = 180,
	BaseChanceFloor = 0.10,
	MaxChance = 1.00,
	BaseBreedPityGain = 0.08,
	MasterBreedPityGain = 0.15,
	EnchantPityGain = 0.10,
	MaxPity = 0.60,
	MaxEnchantTier = 5,
	Slot2UnlockLevel = 50,
	EnchantTierLabels = ENCHANT_TIER_LABELS,
	PlotCaps = table.freeze({
		MagnetCash = 1.80,
		LuckyAura = 1.50,
		FastHatch = 0.60,
		HeatExtender = 2.00,
		HeavyWeight = 1.60,
	}),
}

function OverclockConfig.InferEvolutionTier(
	evolutionTier: string?,
	fuseTier: number?,
	petName: string?
): EvolutionTierId
	if typeof(evolutionTier) == "string" and (EVOLUTION_DEFS :: any)[evolutionTier] then
		return evolutionTier :: EvolutionTierId
	end
	if typeof(fuseTier) == "number" then
		local idx = math.clamp(math.floor(fuseTier), 0, 4)
		return EVOLUTION_ORDER[idx + 1]
	end
	if typeof(petName) == "string" then
		if string.sub(petName, 1, 7) == "Cosmic " then
			return "CosmicPrismatic"
		elseif string.sub(petName, 1, 12) == "Dark Matter " then
			return "DarkMatter"
		elseif
			string.sub(petName, 1, 10) == "Prismatic "
			or string.sub(petName, 1, 8) == "Rainbow "
		then
			return "Rainbow"
		elseif string.sub(petName, 1, 7) == "Golden " then
			return "Golden"
		end
	end
	return "Normal"
end

function OverclockConfig.GetNextEvolution(current: EvolutionTierId): EvolutionDef?
	local curDef = EVOLUTION_DEFS[current]
	if not curDef then
		return nil
	end
	local nextId = EVOLUTION_ORDER[curDef.Index + 2]
	return if nextId then EVOLUTION_DEFS[nextId] else nil
end

function OverclockConfig.GetEvolutionDef(id: EvolutionTierId): EvolutionDef
	return EVOLUTION_DEFS[id] or EVOLUTION_DEFS.Normal
end

function OverclockConfig.GetSacrificeFuel(rarity: string): number
	return SACRIFICE_PET_FUEL[rarity] or 35
end

function OverclockConfig.GetRequiredBreedFuel(
	rarity: string,
	targetTier: EvolutionTierId,
	discountFraction: number?
): number
	local def = EVOLUTION_DEFS[targetTier]
	if not def or def.BaseFuelPoints <= 0 then
		return 100
	end
	local rScale = RARITY_FUEL_SCALE[rarity] or 1.0
	local disc = math.clamp(discountFraction or 0, 0, 0.45)
	return math.max(25, math.floor(def.BaseFuelPoints * rScale * (1 - disc) + 0.5))
end

function OverclockConfig.GetRequiredEnchantFuel(
	rarity: string,
	targetTier: number,
	discountFraction: number?
): number
	local clamped = math.clamp(math.floor(targetTier), 2, 5)
	local base = ENCHANT_TIER_FUEL[clamped] or 150
	local rScale = math.pow(RARITY_FUEL_SCALE[rarity] or 1.0, 0.65)
	local disc = math.clamp(discountFraction or 0, 0, 0.45)
	return math.max(25, math.floor(base * rScale * (1 - disc) + 0.5))
end

function OverclockConfig.ComputeChance(
	totalFuelPoints: number,
	requiredFuelPoints: number,
	pity: number?
): number
	local req = math.max(1, requiredFuelPoints)
	local ratio = math.max(0, totalFuelPoints) / req
	local raw = OverclockConfig.BaseChanceFloor + ratio * 0.90 + math.clamp(pity or 0, 0, 0.60)
	return math.clamp(raw, OverclockConfig.BaseChanceFloor, OverclockConfig.MaxChance)
end

function OverclockConfig.GetTraitValue(traitId: string?, tier: number?): number
	if typeof(traitId) ~= "string" then
		return 0
	end
	local arr = TRAIT_TIER_VALUES[traitId]
	if not arr then
		return 0
	end
	local idx = math.clamp(math.floor(tier or 1), 1, 5)
	return arr[idx] or arr[1]
end

return table.freeze(OverclockConfig)
