--!strict

-- Canonical Patrik quests (100% English, deadpan 1-12 word lines per docs/PATRYK_STUDY.md)

export type PatrikQuestGoalKind = "Kapustochka" | "GoldenKapustochka" | "BossDefeat"

export type PatrikQuestDef = {
	Id: string,
	WorldId: string,
	Title: string,
	GoalKind: PatrikQuestGoalKind,
	GoalCount: number,
	RewardCoins: number,
	GiveLine: string,
	CompleteLine: string,
}

local questList: { PatrikQuestDef } = {
	table.freeze({
		Id = "PQ_FirstKapustochka",
		WorldId = "World1",
		Title = "The First Kapustochka",
		GoalKind = "Kapustochka",
		GoalCount = 5,
		RewardCoins = 250,
		GiveLine = "...You want to run. Bring kapustochka.",
		CompleteLine = "*slow blink* ...Acceptable kapustochka.",
	}),
	table.freeze({
		Id = "PQ_KeepTheQuiet",
		WorldId = "World1",
		Title = "Keep the Quiet",
		GoalKind = "BossDefeat",
		GoalCount = 1,
		RewardCoins = 400,
		GiveLine = "The dragon is loud. Handle it. I'm standing.",
		CompleteLine = "The boss fell. I did not move. Good.",
	}),
	table.freeze({
		Id = "PQ_GoldenLeafShortcut",
		WorldId = "World2",
		Title = "Golden Leaf Shortcut",
		GoalKind = "GoldenKapustochka",
		GoalCount = 2,
		RewardCoins = 550,
		GiveLine = "*ear twitch* Golden kapustochka. Don't drop it.",
		CompleteLine = "Crunchy. *tiny paw twitch* Good enough.",
	}),
	table.freeze({
		Id = "PQ_BassDropSurvivor",
		WorldId = "World3",
		Title = "Bass Drop Survivor",
		GoalKind = "Kapustochka",
		GoalCount = 15,
		RewardCoins = 900,
		GiveLine = "Louder bass. Bring fifteen kapustochka.",
		CompleteLine = "*blank stare* Adequate. Take coins.",
	}),
}

local byId: { [string]: PatrikQuestDef } = {}
for _, def in questList do
	byId[def.Id] = def
end

local PatrikQuests = {
	CoinsPerTurnInKapustochka = 35,
	List = table.freeze(questList),
	ById = table.freeze(byId),
}

function PatrikQuests.GetById(questId: string): PatrikQuestDef?
	return byId[questId]
end

return table.freeze(PatrikQuests)
