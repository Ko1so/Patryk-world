--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

export type DailyQuestDef = {
	Id: string,
	Title: string,
	Description: string,
	Goal: number,
	RewardCoins: number,
}

export type WheelRewardKind = "Coins" | "Gear" | "Turbo" | "Cash" | "JumpPower" | "Heat" | "Egg"

export type WheelSectorDef = {
	Index: number,
	Id: string,
	Label: string,
	ShortLabel: string, -- fits on a wheel slice
	Kind: WheelRewardKind,
	Amount: number,
	Category: Types.GearCategory?,
	ItemId: string?,
	EggRarity: string?,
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
		ShortLabel = "+100",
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
		ShortLabel = "+200",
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
		ShortLabel = "TURBO",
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
		ShortLabel = "+400",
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
		ShortLabel = "CORGI",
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
		ShortLabel = "+800",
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
		ShortLabel = "BOOTS",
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
		ShortLabel = "JACKPOT",
		Kind = "Gear",
		Amount = 0,
		Category = "Weapon" :: Types.GearCategory,
		ItemId = "DragonBreath",
		Weight = 3,
		Color = Color3.fromRGB(239, 68, 68),
	}),
}

local pupupomppuWheelSectors: { WheelSectorDef } = {
	table.freeze({
		Index = 1,
		Id = "PupuCash250",
		Label = "+$250 Cash",
		ShortLabel = "$250",
		Kind = "Cash" :: WheelRewardKind,
		Amount = 250,
		Category = nil,
		ItemId = nil,
		EggRarity = nil,
		Weight = 25,
		Color = Color3.fromRGB(255, 206, 62),
	}),
	table.freeze({
		Index = 2,
		Id = "PupuPower25",
		Label = "+25 Jump Power",
		ShortLabel = "+25",
		Kind = "JumpPower" :: WheelRewardKind,
		Amount = 25,
		Category = nil,
		ItemId = nil,
		EggRarity = nil,
		Weight = 22,
		Color = Color3.fromRGB(64, 214, 255),
	}),
	table.freeze({
		Index = 3,
		Id = "PupuHeat5m",
		Label = "2x Heat (5m)",
		ShortLabel = "2x HEAT",
		Kind = "Heat" :: WheelRewardKind,
		Amount = 300,
		Category = nil,
		ItemId = nil,
		EggRarity = nil,
		Weight = 16,
		Color = Color3.fromRGB(255, 128, 48),
	}),
	table.freeze({
		Index = 4,
		Id = "PupuCash1000",
		Label = "+$1,000 Cash",
		ShortLabel = "$1,000",
		Kind = "Cash" :: WheelRewardKind,
		Amount = 1000,
		Category = nil,
		ItemId = nil,
		EggRarity = nil,
		Weight = 14,
		Color = Color3.fromRGB(56, 224, 122),
	}),
	table.freeze({
		Index = 5,
		Id = "PupuRareEgg",
		Label = "Rare Egg",
		ShortLabel = "RARE",
		Kind = "Egg" :: WheelRewardKind,
		Amount = 1,
		Category = nil,
		ItemId = nil,
		EggRarity = "Rare",
		Weight = 9,
		Color = Color3.fromRGB(48, 220, 168),
	}),
	table.freeze({
		Index = 6,
		Id = "PupuPower75",
		Label = "+75 Jump Power",
		ShortLabel = "+75",
		Kind = "JumpPower" :: WheelRewardKind,
		Amount = 75,
		Category = nil,
		ItemId = nil,
		EggRarity = nil,
		Weight = 7,
		Color = Color3.fromRGB(88, 156, 255),
	}),
	table.freeze({
		Index = 7,
		Id = "PupuEpicEgg",
		Label = "Epic Egg",
		ShortLabel = "EPIC",
		Kind = "Egg" :: WheelRewardKind,
		Amount = 1,
		Category = nil,
		ItemId = nil,
		EggRarity = "Epic",
		Weight = 5,
		Color = Color3.fromRGB(178, 92, 255),
	}),
	table.freeze({
		Index = 8,
		Id = "PupuLegendaryEgg",
		Label = "JACKPOT: Legendary Egg!",
		ShortLabel = "JACKPOT",
		Kind = "Egg" :: WheelRewardKind,
		Amount = 1,
		Category = nil,
		ItemId = nil,
		EggRarity = "Legendary",
		Weight = 2,
		Color = Color3.fromRGB(255, 78, 114),
	}),
}

local DailyRewards = {
	PaidSpinCost = 250,
	FreeSpinCooldownSeconds = 86400,
	DailyQuests = table.freeze(dailyQuests),
	QuestById = table.freeze(questById),
	WheelSectors = table.freeze(wheelSectors),
	PupupomppuWheelSectors = table.freeze(pupupomppuWheelSectors),
}

function DailyRewards.GetActiveWheelSectors(isPupupomppu: boolean): { WheelSectorDef }
	return if isPupupomppu then DailyRewards.PupupomppuWheelSectors else DailyRewards.WheelSectors
end

function DailyRewards.GetQuestById(questId: string): DailyQuestDef?
	return questById[questId]
end

return table.freeze(DailyRewards)
