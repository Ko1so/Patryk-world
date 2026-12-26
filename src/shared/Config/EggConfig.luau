--!strict
-- Egg rarities, sky ring altitudes, hatch times, cash/sec, shield counts & solo AI guard scaling.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type EggDef = PupupomppuTypes.EggDef

local RARITY_ORDER: { EggRarity } = table.freeze({
	"Common",
	"Rare",
	"Epic",
	"Legendary",
	"Mythic",
})

local EGG_DEFS: { [EggRarity]: EggDef } = table.freeze({
	Common = table.freeze({
		Rarity = "Common",
		DisplayName = "Cloud Egg",
		MinY = 150,
		RingRadius = 46,
		AnchorCount = 6,
		BeaconColor = Color3.fromRGB(75, 225, 255),
		HatchSeconds = 20,
		BaseCashPerSec = 4,
		SellValueEstimate = 120,
		SoloGuardCount = 1,
		ShieldCount = 1,
		IsSharedWorldEgg = false,
		RespawnSeconds = 6,
		PetNames = table.freeze({ "Cloud Bunny", "Puff Hare", "Dew Hop" }),
	}),
	Rare = table.freeze({
		Rarity = "Rare",
		DisplayName = "Emerald Sky Egg",
		MinY = 420,
		RingRadius = 56,
		AnchorCount = 3,
		BeaconColor = Color3.fromRGB(75, 245, 115),
		HatchSeconds = 45,
		BaseCashPerSec = 14,
		SellValueEstimate = 450,
		SoloGuardCount = 1,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 18,
		PetNames = table.freeze({ "Moss Hopper", "Mint Rabbit", "Emerald Ear" }),
	}),
	Epic = table.freeze({
		Rarity = "Epic",
		DisplayName = "Storm Volt Egg",
		MinY = 660,
		RingRadius = 62,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(180, 95, 255),
		HatchSeconds = 75,
		BaseCashPerSec = 38,
		SellValueEstimate = 1400,
		SoloGuardCount = 2,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 35,
		PetNames = table.freeze({ "Volt Hare", "Thunder Bunny", "Cyber Cottontail" }),
	}),
	Legendary = table.freeze({
		Rarity = "Legendary",
		DisplayName = "Sunburst Gold Egg",
		MinY = 900,
		RingRadius = 68,
		AnchorCount = 2,
		BeaconColor = Color3.fromRGB(255, 205, 50),
		HatchSeconds = 120,
		BaseCashPerSec = 110,
		SellValueEstimate = 4500,
		SoloGuardCount = 2,
		ShieldCount = 1,
		IsSharedWorldEgg = true,
		RespawnSeconds = 60,
		PetNames = table.freeze({ "Solar Patrik", "Gold Chain Bunny", "Sunburst King" }),
	}),
	Mythic = table.freeze({
		Rarity = "Mythic",
		DisplayName = "Prismatic Mythic Egg",
		MinY = 1650,
		RingRadius = 42,
		AnchorCount = 1,
		BeaconColor = Color3.fromRGB(255, 85, 240),
		HatchSeconds = 180,
		BaseCashPerSec = 360,
		SellValueEstimate = 18000,
		SoloGuardCount = 3,
		ShieldCount = 2,
		IsSharedWorldEgg = true,
		RespawnSeconds = 240,
		PetNames = table.freeze({ "Sigma Patrik Prime", "Tachyon Overlord", "Prismatic Hare" }),
	}),
})

local EggConfig = {
	Order = RARITY_ORDER,
	ByRarity = EGG_DEFS,
}

function EggConfig.GetByRarity(rarity: string): EggDef?
	return (EGG_DEFS :: { [string]: EggDef })[rarity]
end

function EggConfig.IsValidRarity(rarity: unknown): boolean
	return typeof(rarity) == "string" and (EGG_DEFS :: { [string]: EggDef })[rarity] ~= nil
end

function EggConfig.PickPetName(rarity: EggRarity, rng: Random?): string
	local def = EGG_DEFS[rarity]
	if not def or #def.PetNames == 0 then
		return "Sky Bunny"
	end
	local idx = if rng then rng:NextInteger(1, #def.PetNames) else math.random(1, #def.PetNames)
	return def.PetNames[idx]
end

return table.freeze(EggConfig)
