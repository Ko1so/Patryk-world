--!strict

-- Unlockable deadpan Patrik titles & achievements (100% English per docs/PATRYK_STUDY.md)

export type AchievementGoalKind =
	"StageClears"
	| "TotalKapustochka"
	| "BestFlawlessStreak"
	| "MirrorBossDefeats"
	| "RebirthCount"
	| "BestBossRushWave"

export type TitleAchievementDef = {
	Id: string,
	TitleText: string,
	DisplayName: string,
	Description: string,
	GoalKind: AchievementGoalKind,
	GoalCount: number,
	RewardCoins: number,
	Color: Color3,
	UnlockQuote: string,
}

local definitions: { TitleAchievementDef } = {
	table.freeze({
		Id = "SilentRunner",
		TitleText = "[Silent Runner]",
		DisplayName = "Silent Runner",
		Description = "Clear any Speed Run 4 stage.",
		GoalKind = "StageClears",
		GoalCount = 1,
		RewardCoins = 150,
		Color = Color3.fromRGB(145, 255, 165),
		UnlockQuote = "*slow blink* Fast enough.",
	}),
	table.freeze({
		Id = "KapustochkaHoarder",
		TitleText = "[Kapustochka Collector]",
		DisplayName = "Kapustochka Collector",
		Description = "Collect 10 Kapustochka across all worlds.",
		GoalKind = "TotalKapustochka",
		GoalCount = 10,
		RewardCoins = 300,
		Color = Color3.fromRGB(110, 240, 120),
		UnlockQuote = "Acceptable amount of kapustochka.",
	}),
	table.freeze({
		Id = "ZeroFallLegend",
		TitleText = "[Zero-Fall Legend]",
		DisplayName = "Zero-Fall Legend",
		Description = "Reach a Flawless Run Streak of 2 without falling.",
		GoalKind = "BestFlawlessStreak",
		GoalCount = 2,
		RewardCoins = 450,
		Color = Color3.fromRGB(90, 225, 255),
		UnlockQuote = "...Zero falls. I stayed standing too.",
	}),
	table.freeze({
		Id = "MirrorBreaker",
		TitleText = "[Mirror Breaker]",
		DisplayName = "Mirror Breaker",
		Description = "Defeat Ultra-Nonchalant Mirror Patrik in World 4.",
		GoalKind = "MirrorBossDefeats",
		GoalCount = 1,
		RewardCoins = 800,
		Color = Color3.fromRGB(245, 95, 255),
		UnlockQuote = "*blank stare* The mirror broke. Impressive.",
	}),
	table.freeze({
		Id = "RebirthMaster",
		TitleText = "[Rebirth Ascended]",
		DisplayName = "Rebirth Ascended",
		Description = "Reach Rebirth rank 1 or higher.",
		GoalKind = "RebirthCount",
		GoalCount = 1,
		RewardCoins = 500,
		Color = Color3.fromRGB(255, 215, 70),
		UnlockQuote = "*ear twitch* Faster now.",
	}),
	table.freeze({
		Id = "BossRushSurvivor",
		TitleText = "[Boss Rush Survivor]",
		DisplayName = "Boss Rush Survivor",
		Description = "Reach Wave 3 in Boss Rush.",
		GoalKind = "BestBossRushWave",
		GoalCount = 3,
		RewardCoins = 600,
		Color = Color3.fromRGB(255, 120, 65),
		UnlockQuote = "Three waves down. Still quiet.",
	}),
}

local byId: { [string]: TitleAchievementDef } = {}
for _, def in definitions do
	byId[def.Id] = def
end

local TitlesAndAchievements = {
	FlawlessBaseBonusCoins = 75,
	MaxFlawlessMultiplier = 5,
	List = table.freeze(definitions),
	ById = table.freeze(byId),
}

function TitlesAndAchievements.GetById(id: string): TitleAchievementDef?
	return byId[id]
end

return table.freeze(TitlesAndAchievements)
