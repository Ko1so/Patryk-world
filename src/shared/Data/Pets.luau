--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

local petList: { Types.PetDef } = {
	table.freeze({
		Id = "SparkSlime",
		DisplayName = "Spark Slime",
		Rarity = "Common",
		Cost = 120,
		BossDropOnly = false,
		CoinMultiplierBonus = 0.15,
		BossDpsBonus = 5,
		SpeedBonus = 0,
		ModelKey = "spark_slime",
	}),
	table.freeze({
		Id = "TurboCorgi",
		DisplayName = "Turbo Corgi",
		Rarity = "Rare",
		Cost = 350,
		BossDropOnly = false,
		CoinMultiplierBonus = 0.30,
		BossDpsBonus = 12,
		SpeedBonus = 1.0,
		ModelKey = "turbo_corgi",
	}),
	table.freeze({
		Id = "EmberDrake",
		DisplayName = "Ember Drake",
		Rarity = "Epic",
		Cost = 700,
		BossDropOnly = false,
		CoinMultiplierBonus = 0.50,
		BossDpsBonus = 22,
		SpeedBonus = 1.5,
		ModelKey = "world1_gear_pet",
	}),
	table.freeze({
		Id = "NeonDrone",
		DisplayName = "Neon Drone",
		Rarity = "Rare",
		Cost = 900,
		BossDropOnly = false,
		CoinMultiplierBonus = 0.65,
		BossDpsBonus = 32,
		SpeedBonus = 2.0,
		ModelKey = "neon_drone",
	}),
	table.freeze({
		Id = "OmegaMechPet",
		DisplayName = "Omega Mini-Mech",
		Rarity = "Legendary",
		Cost = 0,
		BossDropOnly = true,
		CoinMultiplierBonus = 1.00,
		BossDpsBonus = 55,
		SpeedBonus = 3.0,
		ModelKey = "omega_mech_pet",
	}),
	table.freeze({
		Id = "CosmicPhoenix",
		DisplayName = "Cosmic Phoenix",
		Rarity = "Legendary",
		Cost = 0,
		BossDropOnly = true,
		CoinMultiplierBonus = 1.50,
		BossDpsBonus = 85,
		SpeedBonus = 4.0,
		ModelKey = "cosmic_phoenix",
	}),
	table.freeze({
		Id = "KingPatrikPet",
		DisplayName = "King Patrik",
		Rarity = "Legendary",
		Cost = 0,
		BossDropOnly = true,
		CoinMultiplierBonus = 2.20,
		BossDpsBonus = 130,
		SpeedBonus = 5.0,
		ModelKey = "king_patrik_pet",
	}),
}

local byId: { [string]: Types.PetDef } = {}
for _, def in petList do
	byId[def.Id] = def
end

local Pets = {
	List = table.freeze(petList),
	ById = table.freeze(byId),
}

function Pets.GetById(petId: string): Types.PetDef?
	return byId[petId]
end

return table.freeze(Pets)
