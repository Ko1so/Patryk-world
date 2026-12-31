--!strict
-- [DEV 2] M12-02: Pet Weight (kg), 4 Heist/Event Mutations, Huge/Secret Pets,
-- Passive Enchant Traits & Overflow-Proof Compact Cash Formatter!

local EggConfig = require(script.Parent:WaitForChild("EggConfig") :: ModuleScript)

export type WeightTierDef = {
	Id: string,
	Label: string,
	MinKg: number,
	MaxKg: number,
	Chance: number,
	CashMultiplier: number,
	Color: Color3,
	AnnounceServer: boolean,
}

export type MutationId = "Radioactive" | "PhonkOvercharged" | "VoidTouched" | "KapustochkaBlessed"

export type MutationDef = {
	Id: MutationId,
	DisplayName: string,
	ShortTag: string,
	CashMultiplier: number,
	Color: Color3,
	SourceHint: string,
}

export type TraitId = "MagnetCash" | "LuckyAura" | "FastHatch" | "HeatExtender" | "HeavyWeight"

export type TraitDef = {
	Id: TraitId,
	DisplayName: string,
	ShortDesc: string,
	Weight: number,
	Color: Color3,
}

export type HeistRollContext = {
	FromHeist: boolean?,
	GateTier: number?,
	RemainingShields: number?,
	BiomeName: string?,
	ActiveEventId: string?,
	-- HUGE and SECRET chance
	LuckMultiplier: number?,
	MutationLuckMultiplier: number?,
	HeavyWeightBonus: number?,
	Rarity: string?,
}

local WEIGHT_TIERS: { WeightTierDef } = table.freeze({
	table.freeze({
		Id = "Standard",
		Label = "STANDARD",
		MinKg = 1.0,
		MaxKg = 5.0,
		Chance = 0.72,
		CashMultiplier = 1.00,
		Color = Color3.fromRGB(210, 224, 240),
		AnnounceServer = false,
	}),
	table.freeze({
		Id = "Heavy",
		Label = "HEAVY",
		MinKg = 5.1,
		MaxKg = 15.0,
		Chance = 0.20,
		CashMultiplier = 1.25,
		Color = Color3.fromRGB(82, 232, 130),
		AnnounceServer = false,
	}),
	table.freeze({
		Id = "Giant",
		Label = "GIANT",
		MinKg = 15.1,
		MaxKg = 40.0,
		Chance = 0.065,
		CashMultiplier = 1.75,
		Color = Color3.fromRGB(255, 198, 52),
		AnnounceServer = false,
	}),
	table.freeze({
		Id = "Titanic",
		Label = "TITANIC",
		MinKg = 40.1,
		MaxKg = 100.0,
		Chance = 0.015,
		CashMultiplier = 3.00,
		Color = Color3.fromRGB(255, 86, 244),
		AnnounceServer = true,
	}),
})

local MUTATIONS: { [MutationId]: MutationDef } = table.freeze({
	Radioactive = table.freeze({
		Id = "Radioactive",
		DisplayName = "Radioactive",
		ShortTag = "☢ 3x",
		CashMultiplier = 3.0,
		Color = Color3.fromRGB(88, 255, 62),
		SourceHint = "Nuclear Wasteland Heist or Rare Sky Roll",
	}),
	PhonkOvercharged = table.freeze({
		Id = "PhonkOvercharged",
		DisplayName = "Phonk Overcharged",
		ShortTag = "⚡ 5x",
		CashMultiplier = 5.0,
		Color = Color3.fromRGB(186, 78, 255),
		SourceHint = "2x Phonk Fever / Brainrot Invasion Event",
	}),
	VoidTouched = table.freeze({
		Id = "VoidTouched",
		DisplayName = "Void Touched",
		ShortTag = "🌌 8x",
		CashMultiplier = 8.0,
		Color = Color3.fromRGB(255, 64, 212),
		SourceHint = "Mythic End Gate Clutch (<= 1 Shield left!)",
	}),
	KapustochkaBlessed = table.freeze({
		Id = "KapustochkaBlessed",
		DisplayName = "Kapustochka Blessed",
		ShortTag = "🥬 12x",
		CashMultiplier = 12.0,
		Color = Color3.fromRGB(255, 224, 62),
		SourceHint = "Kapustochka Meteor Shower Live Event",
	}),
})

local MUTATION_ORDER: { MutationId } = table.freeze({
	"Radioactive",
	"PhonkOvercharged",
	"VoidTouched",
	"KapustochkaBlessed",
})

-- Chance (0..1) without luck, for heist eggs only. RollMutation tries them from top to bottom; the first hit counts.
local MUTATION_CHANCES = table.freeze({
	KapustochkaBlessed = 0.20, -- during a Meteor Shower
	VoidTouched = 0.35, -- Mythic Gate with at most 1 shield left
	PhonkOvercharged = 0.25, -- during Phonk Fever
	Radioactive = 0.04,
} :: { [MutationId]: number })

local TRAITS: { [TraitId]: TraitDef } = table.freeze({
	MagnetCash = table.freeze({
		Id = "MagnetCash",
		DisplayName = "Magnet Cash",
		ShortDesc = "+15% CashCollector Cap & Nearby Auto-Collect",
		Weight = 24,
		Color = Color3.fromRGB(82, 248, 128),
	}),
	LuckyAura = table.freeze({
		Id = "LuckyAura",
		DisplayName = "Lucky Aura",
		ShortDesc = "+12% Space Jump Luck (stacks up to +60%)",
		Weight = 20,
		Color = Color3.fromRGB(255, 214, 54),
	}),
	FastHatch = table.freeze({
		Id = "FastHatch",
		DisplayName = "Fast Hatch",
		ShortDesc = "-8% Incubator Hatch Time (stacks up to -40%)",
		Weight = 22,
		Color = Color3.fromRGB(64, 228, 255),
	}),
	HeatExtender = table.freeze({
		Id = "HeatExtender",
		DisplayName = "Heat Extender",
		ShortDesc = "+15% Longer 2x Heat Duration",
		Weight = 18,
		Color = Color3.fromRGB(255, 142, 42),
	}),
	HeavyWeight = table.freeze({
		Id = "HeavyWeight",
		DisplayName = "Heavy Weight",
		ShortDesc = "+20% Giant/Titanic Weight Chance on Hatches",
		Weight = 16,
		Color = Color3.fromRGB(218, 92, 255),
	}),
})

local TRAIT_ORDER: { TraitId } = table.freeze({
	"MagnetCash",
	"LuckyAura",
	"FastHatch",
	"HeatExtender",
	"HeavyWeight",
})

local SECRET_PET_NAMES: { string } = table.freeze({
	"Secret Golden Patrik",
	"Secret Kapustochka Emperor",
	"Secret Phonk Sovereign",
	"Secret Void Bunny",
})

local RARITY_ENCHANT_MULT: { [string]: number } = table.freeze({
	Common = 1.0,
	Rare = 1.4,
	Festive = 1.8,
	Epic = 2.4,
	Brainrot = 3.2,
	Legendary = 4.5,
	Creator = 6.5,
	Mythic = 10.0,
	Cosmic = 16.0,
	Stellar = 22.0,
	Glacial = 30.0,
	Toxic = 42.0,
	Neon = 58.0,
	Infernal = 80.0,
	Abyssal = 110.0,
	Chrono = 150.0,
	Void = 205.0,
	Divine = 280.0,
	Patrik = 380.0,
})

local PetMutationConfig = {
	WeightTiers = WEIGHT_TIERS,
	Mutations = MUTATIONS,
	MutationOrder = MUTATION_ORDER,
	MutationChances = MUTATION_CHANCES,
	Traits = TRAITS,
	TraitOrder = TRAIT_ORDER,
	SecretPetNames = SECRET_PET_NAMES,
	BaseHugeChance = 0.0025,
	MaxHugeChance = 0.015,
	BaseSecretChance = 0.0008,
	MaxSecretChance = 0.005,
	HugeDynamicMultiplier = 1.5,
	SecretIncomeMultiplier = 4.0,
	MaxGrownWeightKg = 115.0,
	BaseEnchantCost = 25_000,
}

function PetMutationConfig.GetWeightTier(weightKg: number?): WeightTierDef
	local kg = if typeof(weightKg) == "number" and weightKg == weightKg then weightKg else 2.5
	for i = #WEIGHT_TIERS, 1, -1 do
		local t = WEIGHT_TIERS[i]
		if kg >= t.MinKg then
			return t
		end
	end
	return WEIGHT_TIERS[1]
end

function PetMutationConfig.GetWeightMultiplier(weightKg: number?): number
	return PetMutationConfig.GetWeightTier(weightKg).CashMultiplier
end

-- CashPerSec already contains the weight tier's multiplier, so a pet that grows into a heavier tier
-- must be paid the difference. Two decimals: +1% of a 2.5 kg pet would round away with one.
function PetMutationConfig.GrowWeight(
	weightKg: number?,
	cashPerSec: number,
	multiplier: number
): (number, number)
	local oldKg = if typeof(weightKg) == "number" and weightKg > 0 then weightKg else 2.5
	local newKg = math.min(
		PetMutationConfig.MaxGrownWeightKg,
		math.floor(oldKg * multiplier * 100 + 0.5) / 100
	)
	if newKg <= oldKg then
		return oldKg, cashPerSec
	end
	local ratio = PetMutationConfig.GetWeightMultiplier(newKg)
		/ PetMutationConfig.GetWeightMultiplier(oldKg)
	return newKg, math.max(1, math.floor(cashPerSec * ratio + 0.5))
end

function PetMutationConfig.GetWeightLabel(weightKg: number?): string
	return PetMutationConfig.GetWeightTier(weightKg).Label
end

-- `luckMultiplier` is what the run of a heist egg earned (Hot Streak, Endless Space); 1 for every other egg
function PetMutationConfig.RollWeight(
	rng: Random,
	heavyWeightBonus: number?,
	luckMultiplier: number?
): (number, WeightTierDef)
	local bonus = math.clamp(heavyWeightBonus or 0, 0, 0.80)
	local boost = (1 + bonus) * math.max(1, luckMultiplier or 1)
	local giantChance = WEIGHT_TIERS[3].Chance * boost
	local titanicChance = WEIGHT_TIERS[4].Chance * boost
	local heavyChance = WEIGHT_TIERS[2].Chance

	local roll = rng:NextNumber()
	local chosen = WEIGHT_TIERS[1]
	if roll < titanicChance then
		chosen = WEIGHT_TIERS[4]
	elseif roll < titanicChance + giantChance then
		chosen = WEIGHT_TIERS[3]
	elseif roll < titanicChance + giantChance + heavyChance then
		chosen = WEIGHT_TIERS[2]
	end

	local kg = math.floor(rng:NextNumber(chosen.MinKg, chosen.MaxKg) * 10 + 0.5) / 10
	return kg, chosen
end

function PetMutationConfig.GetMutationDef(mutationId: unknown): MutationDef?
	if typeof(mutationId) ~= "string" then
		return nil
	end
	return (MUTATIONS :: { [string]: MutationDef })[mutationId]
end

function PetMutationConfig.GetMutationMultiplier(mutationId: unknown): number
	local def = PetMutationConfig.GetMutationDef(mutationId)
	return if def then def.CashMultiplier else 1.0
end

function PetMutationConfig.RollMutation(rng: Random, ctx: HeistRollContext?): MutationDef?
	-- Mutations are NEVER rolled from basic Cash Shop eggs — Sky Heist / Event exclusive!
	if not ctx or ctx.FromHeist ~= true then
		return nil
	end

	local luck = math.max(1, ctx.MutationLuckMultiplier or 1)
	local ev = ctx.ActiveEventId or ""
	-- Highest priority: Kapustochka Meteor Shower -> KapustochkaBlessed (12x, 20%)
	if
		(ev == "KapustochkaMeteorShower" or ev == "KapustochkaRain")
		and rng:NextNumber() < MUTATION_CHANCES.KapustochkaBlessed * luck
	then
		return MUTATIONS.KapustochkaBlessed
	end

	-- Mythic End Gate Clutch (<= 1 shield remaining!) -> VoidTouched (8x, 35%)
	local gateTier = ctx.GateTier or 0
	local shields = ctx.RemainingShields
	if
		gateTier >= 5
		and typeof(shields) == "number"
		and shields <= 1
		and rng:NextNumber() < MUTATION_CHANCES.VoidTouched * luck
	then
		return MUTATIONS.VoidTouched
	end

	-- 2x Phonk Fever / Brainrot Invasion -> PhonkOvercharged (5x, 25%)
	if
		(ev == "PhonkFever2x" or ev == "BrainrotInvasion" or ev == "PhonkFever")
		and rng:NextNumber() < MUTATION_CHANCES.PhonkOvercharged * luck
	then
		return MUTATIONS.PhonkOvercharged
	end

	-- Nuclear Wasteland Gate or 4% Wild Sky Heist roll -> Radioactive (3x)
	local biome = ctx.BiomeName or ""
	local radChance = if string.find(string.lower(biome), "nuclear", 1, true)
		then 0.18
		else MUTATION_CHANCES.Radioactive
	if rng:NextNumber() < radChance * luck then
		return MUTATIONS.Radioactive
	end

	return nil
end

-- Returns isHuge, isSecret, the secret pet's name and a chance (0..1): of exactly this secret pet, or of being HUGE
function PetMutationConfig.RollHugeAndSecret(
	rng: Random,
	ctx: HeistRollContext?
): (boolean, boolean, string?, number?)
	if not ctx or ctx.FromHeist ~= true then
		return false, false, nil, nil
	end
	if not ctx.Rarity or not EggConfig.IsAtLeast(ctx.Rarity, "Epic") then
		return false, false, nil, nil
	end

	local luck = math.max(1.0, ctx.LuckMultiplier or 1.0)
	local gateBonus = if (ctx.GateTier or 0) >= 5
		then 2.0
		elseif (ctx.GateTier or 0) >= 3 then 1.35
		else 1.0

	local secretChance = math.min(
		PetMutationConfig.MaxSecretChance,
		PetMutationConfig.BaseSecretChance * luck * gateBonus
	)
	if rng:NextNumber() < secretChance then
		local secretName = SECRET_PET_NAMES[rng:NextInteger(1, #SECRET_PET_NAMES)]
		return true, true, secretName, secretChance / #SECRET_PET_NAMES
	end

	local hugeChance = math.min(
		PetMutationConfig.MaxHugeChance,
		PetMutationConfig.BaseHugeChance * luck * gateBonus
	)
	if rng:NextNumber() < hugeChance then
		-- HUGE is only rolled when the pet is not a SECRET
		return true, false, nil, (1 - secretChance) * hugeChance
	end

	return false, false, nil, nil
end

function PetMutationConfig.GetTraitDef(traitId: unknown): TraitDef?
	if typeof(traitId) ~= "string" then
		return nil
	end
	return (TRAITS :: { [string]: TraitDef })[traitId]
end

function PetMutationConfig.RollRandomTrait(rng: Random, currentTrait: string?): TraitDef
	local totalW = 0
	local pool: { TraitDef } = {}
	for _, id in TRAIT_ORDER do
		if id ~= currentTrait then
			local def = TRAITS[id]
			totalW += def.Weight
			table.insert(pool, def)
		end
	end
	local pick = rng:NextNumber(0, totalW)
	local acc = 0
	for _, def in pool do
		acc += def.Weight
		if pick <= acc then
			return def
		end
	end
	return pool[#pool]
end

function PetMutationConfig.GetEnchantCost(rebirths: number, rarity: string): number
	local rbScale = math.pow(1.65, math.max(0, math.floor(rebirths)))
	local rMult = RARITY_ENCHANT_MULT[rarity] or 1.0
	return math.floor(PetMutationConfig.BaseEnchantCost * rbScale * rMult + 0.5)
end

-- Overflow-proof compact Cash formatter supporting 10+ Rebirths ($K, $M, $B, $T, $Qa, $Qi)!
function PetMutationConfig.FormatCash(amount: number): string
	local v = if typeof(amount) == "number" and amount == amount then amount else 0
	local absV = math.abs(v)
	local sign = if v < 0 then "-" else ""
	if absV >= 1e18 then
		return string.format("%s$%.2fQi", sign, absV / 1e18)
	elseif absV >= 1e15 then
		return string.format("%s$%.2fQa", sign, absV / 1e15)
	elseif absV >= 1e12 then
		return string.format("%s$%.2fT", sign, absV / 1e12)
	elseif absV >= 1e9 then
		return string.format("%s$%.2fB", sign, absV / 1e9)
	elseif absV >= 1e6 then
		return string.format("%s$%.2fM", sign, absV / 1e6)
	elseif absV >= 1e4 then
		return string.format("%s$%.1fK", sign, absV / 1e3)
	end
	return string.format("%s$%d", sign, math.floor(absV + 0.5))
end

-- The same short form without the dollar sign, for jump power and other counts
function PetMutationConfig.FormatNumber(amount: number): string
	return (string.gsub(PetMutationConfig.FormatCash(amount), "%$", ""))
end

return table.freeze(PetMutationConfig)
