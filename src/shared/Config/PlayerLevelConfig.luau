--!strict
-- M15-02: Player Level 1-100. Levels replace Rebirth and never reset. They raise the Space Jump
-- (BounceAndEggService reads PlayerLevelService.GetLevelJumpBonus) and the plot tier, never run speed.

local RebirthConfig = require(script.Parent:WaitForChild("RebirthConfig") :: ModuleScript)

export type XPSource =
	"HeistExtracted"
	| "EggStolen"
	| "ClutchSteal"
	| "PetHatched"
	| "DanceOverdrive"
	| "Kapustochka"
	| "GoldenKapustochka"
	| "DailyQuest"

export type LevelJumpBonus = {
	AltitudeFlatBonus: number,
	JumpPowerMultiplier: number,
}

local PLOT_TIER_MIN_LEVEL: { [string]: number } = table.freeze({
	Meadow = 1,
	StoneRanch = 10,
	GoldenFence = 25,
	PatrikMansion = 50,
})

local PlayerLevelConfig = {
	MaxLevel = 100,
	XPBase = 120,
	XPExponent = 1.55,
	AltitudePerLevel = 42,
	JumpPowerPerLevel = 0.045,

	-- HeistExtracted is multiplied by the gate tier (1-5). Runs must pay better per second than dancing.
	XPRewards = table.freeze({
		HeistExtracted = 180,
		EggStolen = 90,
		ClutchSteal = 180,
		PetHatched = 35,
		DanceOverdrive = 20,
		Kapustochka = 10,
		GoldenKapustochka = 50,
		DailyQuest = 150,
	} :: { [XPSource]: number }),
	-- Shortest time between two payouts, so auto-clickers and friends trading eggs cannot farm levels
	XPCooldownSeconds = table.freeze({
		DanceOverdrive = 5,
		EggStolen = 15,
		ClutchSteal = 15,
	} :: { [XPSource]: number }),
	-- Each Dance Pad level above 1. The best pad (Lv 12) pays 31 XP per hit instead of 20.
	DanceXPPerPadLevel = 0.05,

	LegacyLevelsPerRebirth = 5,
	LegacyCashPerRebirth = 50_000,
}

-- XP needed to go from `level` to the next one, 0 at the max level
function PlayerLevelConfig.GetXPToNext(level: number): number
	if level >= PlayerLevelConfig.MaxLevel then
		return 0
	end
	return math.floor(
		PlayerLevelConfig.XPBase * math.max(1, math.floor(level)) ^ PlayerLevelConfig.XPExponent
	)
end

function PlayerLevelConfig.GetDanceXPMultiplier(dancePadLevel: number): number
	return 1 + (math.max(1, math.floor(dancePadLevel)) - 1) * PlayerLevelConfig.DanceXPPerPadLevel
end

function PlayerLevelConfig.ApplyXP(level: number, xp: number, amount: number): (number, number)
	local newLevel, newXP = level, xp + amount
	while newLevel < PlayerLevelConfig.MaxLevel do
		local need = PlayerLevelConfig.GetXPToNext(newLevel)
		if newXP < need then
			return newLevel, newXP
		end
		newXP -= need
		newLevel += 1
	end
	return PlayerLevelConfig.MaxLevel, 0
end

function PlayerLevelConfig.GetJumpBonus(level: number): LevelJumpBonus
	local steps = math.clamp(math.floor(level), 1, PlayerLevelConfig.MaxLevel) - 1
	return {
		AltitudeFlatBonus = steps * PlayerLevelConfig.AltitudePerLevel,
		JumpPowerMultiplier = 1 + steps * PlayerLevelConfig.JumpPowerPerLevel,
	}
end

-- Old Rebirth players keep the plot tier they had even if their level alone would give a lower one
function PlayerLevelConfig.GetPlotTier(
	level: number,
	legacyRebirths: number
): RebirthConfig.PlotTierInfo
	local tiers = RebirthConfig.PlotTiers
	for i = #tiers, 2, -1 do
		local tier = tiers[i]
		if level >= PLOT_TIER_MIN_LEVEL[tier.Id] or legacyRebirths >= tier.MinRebirths then
			return tier
		end
	end
	return tiers[1]
end

return table.freeze(PlayerLevelConfig)
