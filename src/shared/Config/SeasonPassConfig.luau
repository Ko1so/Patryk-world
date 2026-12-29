--!strict
-- [DEV 3] "Patrik's Heist Pass": 30 tiers, 30-day seasons.
-- Tiers can be bought (Skip Tier / Unlock All), so NOTHING on either track may be random, a luck
-- boost, or Cash (Cash buys random eggs). That keeps the pass sellable to every player.

local RewardConfig = require(script.Parent:WaitForChild("RewardConfig") :: ModuleScript)

type RewardDef = RewardConfig.RewardDef

export type SeasonTierDef = {
	Tier: number,
	Free: RewardDef,
	Premium: RewardDef,
}

local TIER_COUNT = 30
local XP_PER_TIER = 400
local SEASON_LENGTH_SECONDS = 30 * 24 * 60 * 60
local SEASON_ONE_STARTS_AT = 1798502400 -- 2026-12-29 00:00:00 UTC

local function power(amount: number): RewardDef
	return table.freeze({
		Kind = "JumpPower",
		Label = string.format("+%d Jump Power", amount),
		Amount = amount,
	} :: RewardDef)
end

local function heat(minutes: number): RewardDef
	return table.freeze({
		Kind = "Heat",
		Label = string.format("%dm 2x Heat", minutes),
		Amount = minutes * 60,
	} :: RewardDef)
end

local function item(kind: "Pet" | "Trail" | "Dance", id: string, label: string): RewardDef
	return table.freeze({ Kind = kind, Label = label, Amount = 1, ItemId = id } :: RewardDef)
end

local FREE_SPECIAL: { [number]: RewardDef } = {
	[5] = item("Trail", "CloudTrail", "Cloud Trail"),
	[10] = item("Pet", "CourierHare", "Heist Courier Hare"),
	[15] = item("Dance", "GoldenWind", "Golden Wind Dance"),
	[20] = item("Pet", "LockpickBunny", "Lockpick Bunny"),
	[25] = item("Trail", "GoldTrail", "Gold Trail"),
	[30] = item("Pet", "GetawayPatrik", "Getaway Patrik"),
}

local PREMIUM_SPECIAL: { [number]: RewardDef } = {
	[1] = item("Pet", "LockpickBunny", "Lockpick Bunny"),
	[4] = item("Trail", "KapustochkaTrail", "Kapustochka Trail"),
	[7] = item("Dance", "CabbageShuffle", "Cabbage Shuffle Dance"),
	[10] = item("Pet", "GetawayPatrik", "Getaway Patrik"),
	[13] = item("Trail", "TachyonTrail", "Tachyon Trail"),
	[16] = item("Dance", "BreakSpin", "Break Spin Dance"),
	[19] = item("Trail", "BrainrotGlitchTrail", "Brainrot Glitch Trail"),
	[22] = item("Pet", "GetawayPatrik", "Getaway Patrik"),
	[25] = item("Dance", "SigmaMoonwalk", "Sigma Moonwalk Dance"),
	[28] = item("Trail", "PhantomGhostTrail", "Phantom Ghost Trail"),
	[30] = item("Pet", "HugeCyberPatrik", "HUGE CYBER PATRIK"),
}

local TIERS: { SeasonTierDef } = {}
for tier = 1, TIER_COUNT do
	TIERS[tier] = table.freeze({
		Tier = tier,
		Free = FREE_SPECIAL[tier] or (if tier % 2 == 0 then heat(5 + tier) else power(20 * tier)),
		Premium = PREMIUM_SPECIAL[tier]
			or (if tier % 2 == 0 then power(60 * tier) else heat(15 + tier)),
	})
end

local SeasonPassConfig = {
	Title = "PATRIK'S HEIST PASS",
	TierCount = TIER_COUNT,
	XpPerTier = XP_PER_TIER,
	Tiers = table.freeze(TIERS),
	Xp = table.freeze({
		HeistBase = 40,
		HeistPerGateTier = 15,
		EggStolen = 60,
		ClutchStealBonus = 40,
		PetHatched = 10,
	}),
}

function SeasonPassConfig.GetSeason(unixNow: number): (string, number)
	local index = math.max(0, (unixNow - SEASON_ONE_STARTS_AT) // SEASON_LENGTH_SECONDS)
	local endsAt = SEASON_ONE_STARTS_AT + (index + 1) * SEASON_LENGTH_SECONDS
	return "S" .. tostring(index + 1), endsAt
end

function SeasonPassConfig.GetTierForXp(xp: number): number
	return math.clamp(math.floor(xp / XP_PER_TIER), 0, TIER_COUNT)
end

return table.freeze(SeasonPassConfig)
