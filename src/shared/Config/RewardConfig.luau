--!strict
-- [DEV 3] Shared reward vocabulary and the Exclusive Pet roster used by the Exclusive Egg,
-- Forever Pack and Heist Pass.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type RewardKind =
	"Cash"
	| "JumpPower"
	| "Heat"
	| "Luck"
	| "ServerLuck"
	| "Spin"
	| "Egg"
	| "InstantHatch"
	| "Pet"
	| "Trail"
	| "Dance"

export type RewardDef = {
	Kind: RewardKind,
	Label: string,
	Amount: number,
	EggRarity: EggRarity?,
	ItemId: string?,
	HugeChancePercent: number?,
	GuaranteedMutation: boolean?,
}

export type ExclusivePetDef = {
	Id: string,
	Name: string,
	Rarity: EggRarity,
	CashPerSec: number,
	WeightKg: number,
	Mutation: string?,
	IsHuge: boolean?,
}

local EXCLUSIVE_PETS: { [string]: ExclusivePetDef } = table.freeze({
	NeonPhonkPatrik = table.freeze({
		Id = "NeonPhonkPatrik",
		Name = "Neon Phonk Patrik",
		Rarity = "Legendary" :: EggRarity,
		CashPerSec = 450,
		WeightKg = 6,
	}),
	KapustochkaKnight = table.freeze({
		Id = "KapustochkaKnight",
		Name = "Kapustochka Knight",
		Rarity = "Creator" :: EggRarity,
		CashPerSec = 750,
		WeightKg = 14,
	}),
	DeadpanPatrik = table.freeze({
		Id = "DeadpanPatrik",
		Name = "Deadpan Patrik",
		Rarity = "Mythic" :: EggRarity,
		CashPerSec = 1300,
		WeightKg = 26,
	}),
	VoidCabbageHare = table.freeze({
		Id = "VoidCabbageHare",
		Name = "Void Cabbage Hare",
		Rarity = "Cosmic" :: EggRarity,
		CashPerSec = 2400,
		WeightKg = 38,
	}),
	HugeKapustochkaEmperor = table.freeze({
		Id = "HugeKapustochkaEmperor",
		Name = "Huge Banquet Kapustochka",
		Rarity = "Cosmic" :: EggRarity,
		CashPerSec = 5200,
		WeightKg = 100,
		IsHuge = true,
	}),
	-- Heist Pass pets (never sold in the Exclusive Egg)
	CourierHare = table.freeze({
		Id = "CourierHare",
		Name = "Heist Courier Hare",
		Rarity = "Epic" :: EggRarity,
		CashPerSec = 90,
		WeightKg = 4,
	}),
	LockpickBunny = table.freeze({
		Id = "LockpickBunny",
		Name = "Lockpick Bunny",
		Rarity = "Legendary" :: EggRarity,
		CashPerSec = 260,
		WeightKg = 8,
	}),
	GetawayPatrik = table.freeze({
		Id = "GetawayPatrik",
		Name = "Getaway Patrik",
		Rarity = "Creator" :: EggRarity,
		CashPerSec = 620,
		WeightKg = 16,
	}),
	HugeCyberPatrik = table.freeze({
		Id = "HugeCyberPatrik",
		Name = "Huge Cyber Patrik",
		Rarity = "Mythic" :: EggRarity,
		CashPerSec = 4200,
		WeightKg = 100,
		IsHuge = true,
	}),
})

local EXCLUSIVE_PET_NAMES: { [string]: boolean } = {}
for _, def in EXCLUSIVE_PETS do
	EXCLUSIVE_PET_NAMES[def.Name] = true
end

export type ExclusiveOdds = { PetId: string, Percent: number }

-- Must sum to exactly 100 (checked below) because these numbers are shown before purchase.
local EXCLUSIVE_EGG_ODDS: { ExclusiveOdds } = table.freeze({
	table.freeze({ PetId = "NeonPhonkPatrik", Percent = 50 }),
	table.freeze({ PetId = "KapustochkaKnight", Percent = 30 }),
	table.freeze({ PetId = "DeadpanPatrik", Percent = 14 }),
	table.freeze({ PetId = "VoidCabbageHare", Percent = 5 }),
	table.freeze({ PetId = "HugeKapustochkaEmperor", Percent = 1 }),
})

local oddsTotal = 0
for _, entry in EXCLUSIVE_EGG_ODDS do
	oddsTotal += entry.Percent
end
assert(math.abs(oddsTotal - 100) < 1e-6, "Exclusive Egg odds must sum to 100%")

local function egg(rarity: EggRarity, label: string): RewardDef
	return table.freeze(
		{ Kind = "Egg", Label = label, Amount = 1, EggRarity = rarity } :: RewardDef
	)
end

local function cash(amount: number, label: string): RewardDef
	return table.freeze({ Kind = "Cash", Label = label, Amount = amount } :: RewardDef)
end

local function pet(id: string): RewardDef
	return table.freeze({
		Kind = "Pet",
		Label = EXCLUSIVE_PETS[id].Name,
		Amount = 1,
		ItemId = id,
	} :: RewardDef)
end

local PRODUCT_REWARDS: { [string]: { RewardDef } } = table.freeze({
	StarterPack99 = table.freeze({
		egg("Brainrot", "Brainrot Egg"),
		egg("Festive", "Festive Egg"),
		cash(2500, "$2,500"),
		table.freeze({ Kind = "Heat", Label = "15m 2x Heat", Amount = 900 } :: RewardDef),
	}),
	ExclusiveEggPack = table.freeze({
		egg("Creator", "Creator Egg"),
		egg("Brainrot", "Brainrot Egg"),
		cash(5000, "$5,000"),
	}),
	CashBundleSmall = table.freeze({ cash(25000, "$25,000") }),
	CashBundleMega = table.freeze({
		egg("Cosmic", "Cosmic Egg"),
		egg("Mythic", "Mythic Egg"),
		egg("Creator", "Creator Egg"),
		cash(250000, "$250,000"),
		table.freeze({ Kind = "ServerLuck", Label = "15m Server Luck", Amount = 900 } :: RewardDef),
	}),
	ExtraSpin1 = table.freeze({
		table.freeze({ Kind = "Spin", Label = "1 Bonus Wheel Spin", Amount = 1 } :: RewardDef),
	}),
	ExtraSpin5 = table.freeze({
		table.freeze({ Kind = "Spin", Label = "5 Bonus Wheel Spins", Amount = 5 } :: RewardDef),
	}),
	-- Fixed-content bundles, also for players who cannot be offered paid random items
	ExclusiveDirect1 = table.freeze({ pet("NeonPhonkPatrik") }),
	ExclusiveDirect2 = table.freeze({ pet("KapustochkaKnight"), pet("NeonPhonkPatrik") }),
	ExclusiveDirect3 = table.freeze({
		pet("DeadpanPatrik"),
		pet("KapustochkaKnight"),
		pet("NeonPhonkPatrik"),
	}),
})

local RewardConfig = {
	ExclusivePets = EXCLUSIVE_PETS,
	ExclusiveEggOdds = EXCLUSIVE_EGG_ODDS,
	EggCountByProduct = table.freeze({
		ExclusiveEgg1 = 1,
		ExclusiveEgg3 = 3,
		ExclusiveEgg10 = 10,
	}) :: { [string]: number },
	-- Products whose whole content is a fixed list of rewards. Gifts of these use the same list.
	ProductRewards = PRODUCT_REWARDS,
	MutationIds = table.freeze({
		"Radioactive",
		"PhonkOvercharged",
		"VoidTouched",
		"KapustochkaBlessed",
	}) :: { string },
}

function RewardConfig.GetExclusivePet(id: string): ExclusivePetDef?
	return EXCLUSIVE_PETS[id]
end

function RewardConfig.IsExclusivePetName(name: string): boolean
	return EXCLUSIVE_PET_NAMES[name] == true
end

function RewardConfig.RollExclusivePetId(rng: Random): string
	local roll = rng:NextNumber(0, 100)
	local accum = 0
	for _, entry in EXCLUSIVE_EGG_ODDS do
		accum += entry.Percent
		if roll < accum then
			return entry.PetId
		end
	end
	return EXCLUSIVE_EGG_ODDS[1].PetId
end

return table.freeze(RewardConfig)
