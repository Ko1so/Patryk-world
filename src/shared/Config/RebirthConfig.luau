--!strict
-- [DEV 2] M12-02: Exponential Rebirth / Ascension Progression Config!
-- Cost scales exponentially: 50_000 * (4.5 ^ (N - 1)) so endgame stays exciting past 10+ Rebirths.
-- Preserves Pets, Equip Slots, Gamepasses, Trails/Dances, Egg Index, Rebirths, Codes & Titles!

export type PlotTierId = "Meadow" | "StoneRanch" | "GoldenFence" | "PatrikMansion"

export type PlotTierInfo = {
	Id: PlotTierId,
	DisplayName: string,
	MinRebirths: number,
	AccentColor: Color3,
}

local BASE_REBIRTH_COST = 50_000
local REBIRTH_COST_GROWTH = 4.5
local CASH_MULT_PER_REBIRTH = 0.50 -- +50% permanent Cash per Rebirth!
local JUMP_APEX_MULT_PER_REBIRTH = 0.25 -- +25% permanent Space Jump Apex per Rebirth!
local BASE_INCUBATORS = 3
local MAX_INCUBATORS_WITH_REBIRTH = 6

local PLOT_TIERS: { PlotTierInfo } = table.freeze({
	table.freeze({
		Id = "Meadow",
		DisplayName = "Meadow Ranch",
		MinRebirths = 0,
		AccentColor = Color3.fromRGB(92, 238, 128),
	}),
	table.freeze({
		Id = "StoneRanch",
		DisplayName = "Stone Ranch",
		MinRebirths = 1,
		AccentColor = Color3.fromRGB(168, 212, 255),
	}),
	table.freeze({
		Id = "GoldenFence",
		DisplayName = "Golden Fence Estate",
		MinRebirths = 3,
		AccentColor = Color3.fromRGB(255, 212, 58),
	}),
	table.freeze({
		Id = "PatrikMansion",
		DisplayName = "Patrik Mansion",
		MinRebirths = 5,
		AccentColor = Color3.fromRGB(255, 86, 244),
	}),
})

local RebirthConfig = {
	BaseCost = BASE_REBIRTH_COST,
	CostGrowth = REBIRTH_COST_GROWTH,
	CashBonusPerRebirth = CASH_MULT_PER_REBIRTH,
	JumpApexBonusPerRebirth = JUMP_APEX_MULT_PER_REBIRTH,
	BaseIncubators = BASE_INCUBATORS,
	MaxIncubators = MAX_INCUBATORS_WITH_REBIRTH,
	PlotTiers = PLOT_TIERS,
}

-- Next Rebirth N (1-indexed: R1 = $50K, R2 = $225K, R3 = $1.01M, R4 = $4.55M, R5 = $20.5M...)
function RebirthConfig.GetNextRebirthCost(currentRebirths: number): number
	local n = math.max(0, math.floor(currentRebirths))
	return math.floor(BASE_REBIRTH_COST * math.pow(REBIRTH_COST_GROWTH, n) + 0.5)
end

function RebirthConfig.GetCashMultiplier(rebirths: number): number
	return 1.0 + math.max(0, math.floor(rebirths)) * CASH_MULT_PER_REBIRTH
end

function RebirthConfig.GetJumpApexMultiplier(rebirths: number): number
	return 1.0 + math.max(0, math.floor(rebirths)) * JUMP_APEX_MULT_PER_REBIRTH
end

-- Unlocks +1 Incubator at Rebirth 1 (4), Rebirth 3 (5), and Rebirth 5 (6)!
function RebirthConfig.GetUnlockedIncubatorCount(rebirths: number): number
	local r = math.max(0, math.floor(rebirths))
	local bonus = 0
	if r >= 1 then
		bonus += 1
	end
	if r >= 3 then
		bonus += 1
	end
	if r >= 5 then
		bonus += 1
	end
	return math.min(MAX_INCUBATORS_WITH_REBIRTH, BASE_INCUBATORS + bonus)
end

function RebirthConfig.GetPlotTier(rebirths: number): PlotTierInfo
	local r = math.max(0, math.floor(rebirths))
	for i = #PLOT_TIERS, 1, -1 do
		if r >= PLOT_TIERS[i].MinRebirths then
			return PLOT_TIERS[i]
		end
	end
	return PLOT_TIERS[1]
end

return table.freeze(RebirthConfig)
