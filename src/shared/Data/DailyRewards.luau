--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

export type DailyQuestDef = {
	Id: string,
	Title: string,
	Description: string,
	Goal: number,
	RewardCoins: number,
}

export type WheelRewardKind = "Coins" | "Gear" | "Turbo"

export type WheelSectorDef = {
	Index: number,
	Id: string,
	Label: string,
	Kind: WheelRewardKind,
	Amount: number,
	Category: Types.GearCategory?,
	ItemId: string?,
	Weight: number,
	Color: Color3,
}

local dailyQuests: { DailyQuestDef } = {
	table.freeze({
		Id = "DailyCoins",
		Title = "Coin Runner",
		Description = "Collect 150 Coins across courses",
		Goal = 150,
		RewardCoins = 200,
	}),
	table.freeze({
		Id = "DailyPvp",
		Title = "Track Menace",
		Description = "Land 3 PvP disruptions on rival runners",
		Goal = 3,
		RewardCoins = 250,
	}),
	table.freeze({
		Id = "DailyBoss",
		Title = "Boss Breaker",
		Description = "Defeat 1 Boss in normal or Boss Rush mode",
		Goal = 1,
		RewardCoins = 400,
	}),
}

local questById: { [string]: DailyQuestDef } = {}
for _, def in dailyQuests do
	questById[def.Id] = def
end

local wheelSectors: { WheelSectorDef } = {
	table.freeze({
		Index = 1,
		Id = "Coins100",
		Label = "+100 Coins",
		Kind = "Coins",
		Amount = 100,
		Category = nil,
		ItemId = nil,
		Weight = 26,
		Color = Color3.fromRGB(255, 204, 64),
	}),
	table.freeze({
		Index = 2,
		Id = "Coins200",
		Label = "+200 Coins",
		Kind = "Coins",
		Amount = 200,
		Category = nil,
		ItemId = nil,
		Weight = 22,
		Color = Color3.fromRGB(78, 205, 196),
	}),
	table.freeze({
		Index = 3,
		Id = "TurboBlessing",
		Label = "Mega Turbo + 150 Coins",
		Kind = "Turbo",
		Amount = 150,
		Category = nil,
		ItemId = nil,
		Weight = 16,
		Color = Color3.fromRGB(72, 149, 239),
	}),
	table.freeze({
		Index = 4,
		Id = "Coins400",
		Label = "+400 Coins",
		Kind = "Coins",
		Amount = 400,
		Category = nil,
		ItemId = nil,
		Weight = 14,
		Color = Color3.fromRGB(114, 239, 221),
	}),
	table.freeze({
		Index = 5,
		Id = "PetTurboCorgi",
		Label = "Rare Pet: Turbo Corgi",
		Kind = "Gear",
		Amount = 0,
		Category = "Pet" :: Types.GearCategory,
		ItemId = "TurboCorgi",
		Weight = 8,
		Color = Color3.fromRGB(168, 85, 247),
	}),
	table.freeze({
		Index = 6,
		Id = "Coins800",
		Label = "+800 Coins",
		Kind = "Coins",
		Amount = 800,
		Category = nil,
		ItemId = nil,
		Weight = 6,
		Color = Color3.fromRGB(249, 115, 22),
	}),
	table.freeze({
		Index = 7,
		Id = "ShoeSpringBoots",
		Label = "Shoes: Spring Boots",
		Kind = "Gear",
		Amount = 0,
		Category = "Shoe" :: Types.GearCategory,
		ItemId = "SpringBoots",
		Weight = 5,
		Color = Color3.fromRGB(34, 197, 94),
	}),
	table.freeze({
		Index = 8,
		Id = "WeaponDragonBreath",
		Label = "JACKPOT: Dragon Breath",
		Kind = "Gear",
		Amount = 0,
		Category = "Weapon" :: Types.GearCategory,
		ItemId = "DragonBreath",
		Weight = 3,
		Color = Color3.fromRGB(239, 68, 68),
	}),
}

local DailyRewards = {
	PaidSpinCost = 250,
	FreeSpinCooldownSeconds = 86400,
	DailyQuests = table.freeze(dailyQuests),
	QuestById = table.freeze(questById),
	WheelSectors = table.freeze(wheelSectors),
}

function DailyRewards.GetQuestById(questId: string): DailyQuestDef?
	return questById[questId]
end

return table.freeze(DailyRewards)
