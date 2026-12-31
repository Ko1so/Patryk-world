--!strict
-- M10-26: the nine core eggs. M18: their 64 pets, odds and cash multipliers come from CorePetConfig.
-- M16-01: 10 deep-space eggs with 60 weighted pets are appended from SpaceEggConfig.
-- Includes Core Sky Eggs + North Pole Christmas Egg, Sigma Brainrot Egg,
-- YouTuber/Streamer Creator Egg, and Multiverse Cosmic Egg.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

local CorePetConfig = require(script.Parent:WaitForChild("CorePetConfig") :: ModuleScript)
local PetRenames = require(script.Parent:WaitForChild("PetRenames") :: ModuleScript)
local SpaceEggConfig = require(script.Parent:WaitForChild("SpaceEggConfig") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type EggDef = PupupomppuTypes.EggDef

local RARITY_ORDER: { EggRarity } = {
	"Common",
	"Rare",
	"Festive",
	"Epic",
	"Brainrot",
	"Legendary",
	"Creator",
	"Mythic",
	"Cosmic",
}

-- Everything but the pets
local BASE_EGG_DEFS = table.freeze({
	Common = table.freeze({
		Rarity = "Common",
		DisplayName = "Cloud Egg",
		ThemeTag = "BEDTIME CLOUDS",
		ShopPrice = 150,
		ShopPurchasable = true,
		RingRadius = 46,
		AnchorCount = 6,
		BeaconColor = Color3.fromRGB(75, 225, 255),
		HatchSeconds = 18,
		BaseCashPerSec = 4,
		SellValueEstimate = 120,
		SoloGuardCount = 1,
		ShieldCount = 1,
		IsSharedWorldEgg = false,
		RespawnSeconds = 6,
	}),
	Rare = table.freeze({
		Rarity = "Rare",
		DisplayName = "Emerald Sky Egg",
		ThemeTag = "PICNIC GARDEN",
		ShopPrice = 650,
		ShopPurchasable = true,
		RingRadius = 56,
		AnchorCount = 3,
		BeaconColor = Color3.fromRGB(75, 245, 115),
		HatchSeconds = 35,
		BaseCashPerSec = 14,
		SellValueEstimate = 450,
		SoloGuardCount = 1,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 18,
	}),
	Festive = table.freeze({
		Rarity = "Festive",
		DisplayName = "North Pole Egg",
		ThemeTag = "CHRISTMAS NIGHT",
		ShopPrice = 1400,
		ShopPurchasable = true,
		RingRadius = 58,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(255, 74, 88),
		HatchSeconds = 48,
		BaseCashPerSec = 26,
		SellValueEstimate = 950,
		SoloGuardCount = 1,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 24,
	}),
	Epic = table.freeze({
		Rarity = "Epic",
		DisplayName = "Storm Volt Egg",
		ThemeTag = "THUNDER STAGE",
		ShopPrice = 2600,
		ShopPurchasable = false,
		RingRadius = 62,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(180, 95, 255),
		HatchSeconds = 65,
		BaseCashPerSec = 42,
		SellValueEstimate = 1600,
		SoloGuardCount = 2,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 35,
	}),
	Brainrot = table.freeze({
		Rarity = "Brainrot",
		DisplayName = "Sigma Brainrot Egg",
		ThemeTag = "NONSENSE KITCHEN",
		ShopPrice = 5500,
		ShopPurchasable = false,
		RingRadius = 64,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(132, 255, 58),
		HatchSeconds = 85,
		BaseCashPerSec = 75,
		SellValueEstimate = 3100,
		SoloGuardCount = 2,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 45,
	}),
	Legendary = table.freeze({
		Rarity = "Legendary",
		DisplayName = "Sunburst Gold Egg",
		ThemeTag = "SUN TEMPLE",
		ShopPrice = 12000,
		ShopPurchasable = false,
		RingRadius = 68,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(255, 205, 50),
		HatchSeconds = 110,
		BaseCashPerSec = 125,
		SellValueEstimate = 5200,
		SoloGuardCount = 2,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 60,
	}),
	Creator = table.freeze({
		Rarity = "Creator",
		DisplayName = "Creator Studio Egg",
		ThemeTag = "LIVE STUDIO",
		ShopPrice = 28000,
		ShopPurchasable = false,
		RingRadius = 64,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(255, 52, 72),
		HatchSeconds = 135,
		BaseCashPerSec = 210,
		SellValueEstimate = 10500,
		SoloGuardCount = 2,
		ShieldCount = 2,
		IsSharedWorldEgg = true,
		RespawnSeconds = 95,
	}),
	Mythic = table.freeze({
		Rarity = "Mythic",
		DisplayName = "Prismatic Mythic Egg",
		ThemeTag = "CRYSTAL MYTHS",
		ShopPrice = 75000,
		ShopPurchasable = false,
		RingRadius = 42,
		AnchorCount = 1,
		BeaconColor = Color3.fromRGB(255, 85, 240),
		HatchSeconds = 165,
		BaseCashPerSec = 380,
		SellValueEstimate = 22000,
		SoloGuardCount = 3,
		ShieldCount = 2,
		IsSharedWorldEgg = true,
		RespawnSeconds = 210,
	}),
	Cosmic = table.freeze({
		Rarity = "Cosmic",
		DisplayName = "Multiverse Cosmic Egg",
		ThemeTag = "DOORS OF THE MULTIVERSE",
		ShopPrice = 180000,
		ShopPurchasable = false,
		RingRadius = 40,
		AnchorCount = 1,
		BeaconColor = Color3.fromRGB(98, 224, 255),
		HatchSeconds = 210,
		BaseCashPerSec = 680,
		SellValueEstimate = 48000,
		SoloGuardCount = 3,
		ShieldCount = 2,
		IsSharedWorldEgg = true,
		RespawnSeconds = 300,
	}),
})
local EGG_DEFS: { [EggRarity]: EggDef } = {}
-- Rare pets earn more than their egg's base rate
local PET_CASH: { [string]: number } = {}

type PetEntry = { Name: string, Weight: number, CashMultiplier: number }

local function readPets(pets: { PetEntry }): ({ string }, { number })
	local names: { string } = {}
	local weights: { number } = {}
	for i, pet in pets do
		names[i] = pet.Name
		weights[i] = pet.Weight
		PET_CASH[pet.Name] = pet.CashMultiplier
	end
	return table.freeze(names), table.freeze(weights)
end

for _, rarity in RARITY_ORDER do
	local def = table.clone((BASE_EGG_DEFS :: any)[rarity])
	def.PetNames, def.PetWeights = readPets(CorePetConfig[rarity])
	EGG_DEFS[rarity] = table.freeze(def) :: EggDef
end

for _, area in SpaceEggConfig.Areas do
	local rarity = area.Rarity :: EggRarity
	local petNames, petWeights = readPets(area.Pets :: any)
	table.insert(RARITY_ORDER, rarity)
	EGG_DEFS[rarity] = table.freeze({
		Rarity = rarity,
		DisplayName = area.EggName,
		ThemeTag = area.ThemeTag,
		ShopPrice = nil,
		ShopPurchasable = false,
		RingRadius = 40,
		AnchorCount = 1,
		BeaconColor = area.Color,
		HatchSeconds = area.HatchSeconds,
		BaseCashPerSec = area.BaseCashPerSec,
		SellValueEstimate = area.SellValue,
		SoloGuardCount = area.Guards,
		ShieldCount = area.Shields,
		IsSharedWorldEgg = false,
		RespawnSeconds = 300,
		PetNames = petNames,
		PetWeights = petWeights,
	}) :: EggDef
end
table.freeze(RARITY_ORDER)
table.freeze(EGG_DEFS)

local TOTAL_PET_COUNT = 0
local PET_TO_RARITY: { [string]: EggRarity } = {}
-- Real share (0..1) of each pet inside its own egg: the roll and every odds text use this
local PET_CHANCE: { [string]: number } = {}
local RARITY_RANK: { [string]: number } = {}
for rank, rarity in RARITY_ORDER do
	local def = EGG_DEFS[rarity]
	RARITY_RANK[rarity] = rank
	TOTAL_PET_COUNT += #def.PetNames
	local weights = def.PetWeights
	local total = 0
	for i in def.PetNames do
		total += if weights then weights[i] else 1
	end
	for i, petName in def.PetNames do
		PET_TO_RARITY[petName] = rarity
		PET_CHANCE[petName] = (if weights then weights[i] else 1) / total
	end
end

export type IndexMilestoneDef = {
	Id: string,
	RequiredCount: number,
	Title: string,
	RewardSummary: string,
	LuckBonus: number,
	ExtraPetSlots: number,
	CashMultiplierBonus: number,
	PermanentDoubleHeat: boolean,
	AccentColor: Color3,
}

local INDEX_MILESTONES: { IndexMilestoneDef } = table.freeze({
	table.freeze({
		Id = "Index_15",
		RequiredCount = 15,
		Title = "15 PETS DISCOVERED",
		RewardSummary = "+10% Permanent Space Jump Luck!",
		LuckBonus = 0.10,
		ExtraPetSlots = 0,
		CashMultiplierBonus = 0,
		PermanentDoubleHeat = false,
		AccentColor = Color3.fromRGB(78, 245, 128),
	}),
	table.freeze({
		Id = "Index_30",
		RequiredCount = 30,
		Title = "30 PETS DISCOVERED",
		RewardSummary = "+1 Permanent Pet Equip Slot!",
		LuckBonus = 0,
		ExtraPetSlots = 1,
		CashMultiplierBonus = 0,
		PermanentDoubleHeat = false,
		AccentColor = Color3.fromRGB(64, 224, 255),
	}),
	table.freeze({
		Id = "Index_45",
		RequiredCount = 45,
		Title = "45 PETS DISCOVERED",
		RewardSummary = "+25% Permanent Pet Cash/s!",
		LuckBonus = 0,
		ExtraPetSlots = 0,
		CashMultiplierBonus = 0.25,
		PermanentDoubleHeat = false,
		AccentColor = Color3.fromRGB(255, 206, 54),
	}),
	table.freeze({
		Id = "Index_64",
		RequiredCount = 64,
		Title = "64 PETS DISCOVERED",
		RewardSummary = "Golden Patrik Crown + Permanent 2x Heat!",
		LuckBonus = 0.15,
		ExtraPetSlots = 0,
		CashMultiplierBonus = 0.25,
		PermanentDoubleHeat = true,
		AccentColor = Color3.fromRGB(255, 86, 244),
	}),
	table.freeze({
		Id = "Index_90",
		RequiredCount = 90,
		Title = "90 PETS DISCOVERED",
		RewardSummary = "+1 Pet Equip Slot + 25% Permanent Pet Cash/s!",
		LuckBonus = 0,
		ExtraPetSlots = 1,
		CashMultiplierBonus = 0.25,
		PermanentDoubleHeat = false,
		AccentColor = Color3.fromRGB(64, 246, 255),
	}),
	table.freeze({
		Id = "Index_All",
		RequiredCount = TOTAL_PET_COUNT,
		Title = "FULL SPACE INDEX COMPLETE!",
		RewardSummary = "+50% Permanent Pet Cash/s + 25% Space Jump Luck!",
		LuckBonus = 0.25,
		ExtraPetSlots = 0,
		CashMultiplierBonus = 0.5,
		PermanentDoubleHeat = false,
		AccentColor = Color3.fromRGB(255, 206, 40),
	}),
})

local EggConfig = {
	Order = RARITY_ORDER,
	ByRarity = EGG_DEFS,
	TotalPetCount = TOTAL_PET_COUNT,
	IndexMilestones = INDEX_MILESTONES,
}

function EggConfig.GetByRarity(rarity: string): EggDef?
	return (EGG_DEFS :: { [string]: EggDef })[rarity]
end

function EggConfig.IsValidRarity(rarity: unknown): boolean
	return typeof(rarity) == "string" and (EGG_DEFS :: { [string]: EggDef })[rarity] ~= nil
end

function EggConfig.IsShopPurchasable(rarity: unknown): boolean
	if typeof(rarity) ~= "string" then
		return false
	end
	local def = (EGG_DEFS :: { [string]: EggDef })[rarity]
	return def ~= nil and def.ShopPurchasable == true
end

function EggConfig.GetIndexMilestoneById(id: string): IndexMilestoneDef?
	for _, m in INDEX_MILESTONES do
		if m.Id == id then
			return m
		end
	end
	return nil
end

-- 1 for the first egg in Order; 0 for an unknown rarity
function EggConfig.GetRank(rarity: string): number
	return RARITY_RANK[rarity] or 0
end

-- Use this instead of hand-written rarity lists, so new eggs are never forgotten
function EggConfig.IsAtLeast(rarity: string, minimum: EggRarity): boolean
	return EggConfig.GetRank(rarity) >= RARITY_RANK[minimum]
end

-- Every word the game puts in front of a pet's own name: heist gates, fusing and Overclock
local NAME_PREFIXES: { string } = table.freeze({
	"HUGE ",
	"Huge ",
	"Cosmic ",
	"Dark Matter ",
	"Prismatic ",
	"Rainbow ",
	"Diamond ",
	"Golden ",
	"Silver ",
})

-- "HUGE Golden Sky Bunny" -> "Sky Bunny". A real pet name is never cut.
function EggConfig.GetBasePetName(petName: string): string
	local base = petName
	local changed = true
	while changed and PET_TO_RARITY[base] == nil do
		changed = false
		for _, prefix in NAME_PREFIXES do
			if #base > #prefix and string.sub(base, 1, #prefix) == prefix then
				base = string.sub(base, #prefix + 1)
				changed = true
				break
			end
		end
	end
	return base
end

-- The name a saved pet has today. An evolution puts its word behind "Huge", inside the name of an exclusive pet:
-- "Huge Golden Kapustochka Emperor" -> "Huge Golden Banquet Kapustochka"
function EggConfig.GetCurrentPetName(savedName: string): string
	local current = PetRenames.Current(savedName)
	if current ~= savedName or string.sub(savedName, 1, #"Huge ") ~= "Huge " then
		return current
	end
	local baseName = EggConfig.GetBasePetName(savedName)
	local newName = PetRenames.NewNames["Huge " .. baseName]
	if not newName then
		return savedName
	end
	local prefixes = string.sub(savedName, 1, #savedName - #baseName)
	return prefixes .. string.gsub(newName, "^Huge ", "")
end

function EggConfig.GetRarityForPetName(petName: string): EggRarity?
	return PET_TO_RARITY[EggConfig.GetBasePetName(petName)]
end

-- Chance (0..1) of this pet from its own egg. Nil for pets that do not come from an egg roll.
function EggConfig.GetPetChance(petName: string): number?
	return PET_CHANCE[EggConfig.GetBasePetName(petName)]
end

-- How much more a pet earns than the base rate of its egg; 1 for pets that do not come from an egg roll
function EggConfig.GetPetCashMultiplier(petName: string): number
	return PET_CASH[EggConfig.GetBasePetName(petName)] or 1
end

function EggConfig.PickPetName(rarity: EggRarity, rng: Random?): string
	local def = EGG_DEFS[rarity]
	if not def or #def.PetNames == 0 then
		return "Sky Bunny"
	end
	local roll = if rng then rng:NextNumber() else math.random()
	local passed = 0
	for _, petName in def.PetNames do
		passed += PET_CHANCE[petName]
		if roll < passed then
			return petName
		end
	end
	return def.PetNames[#def.PetNames]
end

return table.freeze(EggConfig)
