--!strict
-- Rebirth ended in M15-02 (Player Level replaced it). This stays for saves with Rebirths > 0: they
-- keep their Cash multiplier, incubators and plot tier. New players always have 0 Rebirths.

export type PlotTierId = "Meadow" | "StoneRanch" | "GoldenFence" | "PatrikMansion"

export type PlotTierInfo = {
	Id: PlotTierId,
	DisplayName: string,
	MinRebirths: number,
	AccentColor: Color3,
}

local CASH_MULT_PER_REBIRTH = 0.50 -- +50% permanent Cash per Rebirth!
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
	CashBonusPerRebirth = CASH_MULT_PER_REBIRTH,
	BaseIncubators = BASE_INCUBATORS,
	MaxIncubators = MAX_INCUBATORS_WITH_REBIRTH,
	PlotTiers = PLOT_TIERS,
}

function RebirthConfig.GetCashMultiplier(rebirths: number): number
	return 1.0 + math.max(0, math.floor(rebirths)) * CASH_MULT_PER_REBIRTH
end

-- Rebirth 1 gave the 4th incubator, Rebirth 3 the 5th and Rebirth 5 the 6th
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

return table.freeze(RebirthConfig)
