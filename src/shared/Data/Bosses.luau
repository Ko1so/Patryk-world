--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

local bossList: { Types.BossDef } = {
	table.freeze({
		Id = "World1Dragon",
		WorldId = "World1",
		DisplayName = "Kapustochka Dragon",
		MaxHp = 1200,
		Phase2Threshold = 0.5,
		CoinReward = 250,
		UnlocksWorldId = "World2",
		ModelKey = "world1_dragon_boss",
		RareDropChance = 0.25,
		LootTable = table.freeze({
			table.freeze({
				Category = "Shoe" :: Types.GearCategory,
				ItemId = "DragonGreaves",
				Weight = 35,
			}),
			table.freeze({
				Category = "Weapon" :: Types.GearCategory,
				ItemId = "DragonBreath",
				Weight = 35,
			}),
			table.freeze({
				Category = "Pet" :: Types.GearCategory,
				ItemId = "EmberDrake",
				Weight = 30,
			}),
		}),
	}),
	table.freeze({
		Id = "World2Mecha",
		WorldId = "World2",
		DisplayName = "Mecha Overlord",
		MaxHp = 2800,
		Phase2Threshold = 0.5,
		CoinReward = 600,
		UnlocksWorldId = "World3",
		ModelKey = "world2_mecha_boss",
		RareDropChance = 0.30,
		LootTable = table.freeze({
			table.freeze({
				Category = "Shoe" :: Types.GearCategory,
				ItemId = "CyberJets",
				Weight = 35,
			}),
			table.freeze({
				Category = "Weapon" :: Types.GearCategory,
				ItemId = "HyperRail",
				Weight = 35,
			}),
			table.freeze({
				Category = "Pet" :: Types.GearCategory,
				ItemId = "OmegaMechPet",
				Weight = 30,
			}),
		}),
	}),
	table.freeze({
		Id = "World3Titan",
		WorldId = "World3",
		DisplayName = "Cosmic Lava Titan",
		MaxHp = 4500,
		Phase2Threshold = 0.6,
		CoinReward = 1200,
		UnlocksWorldId = nil,
		ModelKey = "world3_titan_boss",
		RareDropChance = 0.35,
		LootTable = table.freeze({
			table.freeze({
				Category = "Shoe" :: Types.GearCategory,
				ItemId = "TitanStriders",
				Weight = 35,
			}),
			table.freeze({
				Category = "Weapon" :: Types.GearCategory,
				ItemId = "SolarNova",
				Weight = 35,
			}),
			table.freeze({
				Category = "Pet" :: Types.GearCategory,
				ItemId = "CosmicPhoenix",
				Weight = 30,
			}),
		}),
	}),
}

local byId: { [string]: Types.BossDef } = {}
local byWorldId: { [string]: Types.BossDef } = {}
for _, def in bossList do
	byId[def.Id] = def
	byWorldId[def.WorldId] = def
end

local Bosses = {
	List = table.freeze(bossList),
	ById = table.freeze(byId),
	ByWorldId = table.freeze(byWorldId),
	RushWaveLootMultipliers = table.freeze({ 1.0, 1.35, 1.75, 2.25, 2.8 }),
}

function Bosses.GetById(bossId: string): Types.BossDef?
	return byId[bossId]
end

function Bosses.GetByWorldId(worldId: string): Types.BossDef?
	return byWorldId[worldId]
end

function Bosses.GetRushLootMultiplier(wave: number): number
	local multipliers = Bosses.RushWaveLootMultipliers
	local clamped = math.clamp(math.floor(wave), 1, #multipliers)
	return multipliers[clamped]
end

return table.freeze(Bosses)
