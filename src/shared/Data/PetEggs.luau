--!strict

-- Mystery Pet Eggs that spawn randomly across Worlds 1-4 (100% English per docs/PATRYK_STUDY.md)

export type EggLootEntry = {
	PetId: string,
	Weight: number,
}

export type PetEggDef = {
	Id: string,
	DisplayName: string,
	Rarity: "Common" | "Rare" | "Epic" | "Legendary",
	ShellColor: Color3,
	AccentColor: Color3,
	GlowColor: Color3,
	LootTable: { EggLootEntry },
	HatchQuote: string,
}

local eggList: { PetEggDef } = {
	table.freeze({
		Id = "MeadowEgg",
		DisplayName = "Meadow Pet Egg",
		Rarity = "Common",
		ShellColor = Color3.fromRGB(130, 235, 140),
		AccentColor = Color3.fromRGB(245, 255, 220),
		GlowColor = Color3.fromRGB(120, 255, 145),
		HatchQuote = "*ear twitch* Egg hatched. Small creature.",
		LootTable = table.freeze({
			table.freeze({ PetId = "SparkSlime", Weight = 55 }),
			table.freeze({ PetId = "TurboCorgi", Weight = 35 }),
			table.freeze({ PetId = "EmberDrake", Weight = 10 }),
		}),
	}),
	table.freeze({
		Id = "NeonEgg",
		DisplayName = "Phonk Neon Egg",
		Rarity = "Rare",
		ShellColor = Color3.fromRGB(70, 225, 255),
		AccentColor = Color3.fromRGB(255, 70, 210),
		GlowColor = Color3.fromRGB(95, 235, 255),
		HatchQuote = "*slow blink* Loud egg. Fast pet.",
		LootTable = table.freeze({
			table.freeze({ PetId = "TurboCorgi", Weight = 35 }),
			table.freeze({ PetId = "NeonDrone", Weight = 40 }),
			table.freeze({ PetId = "EmberDrake", Weight = 20 }),
			table.freeze({ PetId = "OmegaMechPet", Weight = 5 }),
		}),
	}),
	table.freeze({
		Id = "CosmicEgg",
		DisplayName = "Cosmic Lava Egg",
		Rarity = "Epic",
		ShellColor = Color3.fromRGB(255, 115, 45),
		AccentColor = Color3.fromRGB(175, 75, 255),
		GlowColor = Color3.fromRGB(255, 140, 60),
		HatchQuote = "Hot egg. *blank stare* Acceptable pet.",
		LootTable = table.freeze({
			table.freeze({ PetId = "EmberDrake", Weight = 25 }),
			table.freeze({ PetId = "NeonDrone", Weight = 30 }),
			table.freeze({ PetId = "OmegaMechPet", Weight = 30 }),
			table.freeze({ PetId = "CosmicPhoenix", Weight = 15 }),
		}),
	}),
	table.freeze({
		Id = "GoldenKapustochkaEgg",
		DisplayName = "Golden Kapustochka Egg",
		Rarity = "Legendary",
		ShellColor = Color3.fromRGB(255, 215, 65),
		AccentColor = Color3.fromRGB(115, 255, 130),
		GlowColor = Color3.fromRGB(255, 230, 110),
		HatchQuote = "GOLDEN EGG. *tiny paw twitch* Legendary.",
		LootTable = table.freeze({
			table.freeze({ PetId = "OmegaMechPet", Weight = 35 }),
			table.freeze({ PetId = "CosmicPhoenix", Weight = 40 }),
			table.freeze({ PetId = "KingPatrikPet", Weight = 25 }),
		}),
	}),
}

local byId: { [string]: PetEggDef } = {}
for _, def in eggList do
	byId[def.Id] = def
end

local worldEggWeights: { [string]: { { EggId: string, Weight: number } } } = {
	World1 = table.freeze({
		table.freeze({ EggId = "MeadowEgg", Weight = 65 }),
		table.freeze({ EggId = "NeonEgg", Weight = 22 }),
		table.freeze({ EggId = "CosmicEgg", Weight = 8 }),
		table.freeze({ EggId = "GoldenKapustochkaEgg", Weight = 5 }),
	}),
	World2 = table.freeze({
		table.freeze({ EggId = "MeadowEgg", Weight = 25 }),
		table.freeze({ EggId = "NeonEgg", Weight = 50 }),
		table.freeze({ EggId = "CosmicEgg", Weight = 17 }),
		table.freeze({ EggId = "GoldenKapustochkaEgg", Weight = 8 }),
	}),
	World3 = table.freeze({
		table.freeze({ EggId = "MeadowEgg", Weight = 10 }),
		table.freeze({ EggId = "NeonEgg", Weight = 25 }),
		table.freeze({ EggId = "CosmicEgg", Weight = 50 }),
		table.freeze({ EggId = "GoldenKapustochkaEgg", Weight = 15 }),
	}),
	World4 = table.freeze({
		table.freeze({ EggId = "MeadowEgg", Weight = 5 }),
		table.freeze({ EggId = "NeonEgg", Weight = 15 }),
		table.freeze({ EggId = "CosmicEgg", Weight = 45 }),
		table.freeze({ EggId = "GoldenKapustochkaEgg", Weight = 35 }),
	}),
}

local PetEggs = {
	List = table.freeze(eggList),
	ById = table.freeze(byId),
	WorldEggWeights = table.freeze(worldEggWeights),
}

function PetEggs.GetById(eggId: string): PetEggDef?
	return byId[eggId]
end

function PetEggs.RollEggForWorld(worldId: string, rng: Random): PetEggDef
	local weights = worldEggWeights[worldId] or worldEggWeights.World1
	local total = 0
	for _, entry in weights do
		total += entry.Weight
	end
	local roll = rng:NextNumber(0, total)
	local accum = 0
	for _, entry in weights do
		accum += entry.Weight
		if roll <= accum then
			local def = byId[entry.EggId]
			if def then
				return def
			end
		end
	end
	return eggList[1]
end

function PetEggs.RollPetFromEgg(eggDef: PetEggDef, rng: Random): string
	local total = 0
	for _, entry in eggDef.LootTable do
		total += entry.Weight
	end
	local roll = rng:NextNumber(0, total)
	local accum = 0
	for _, entry in eggDef.LootTable do
		accum += entry.Weight
		if roll <= accum then
			return entry.PetId
		end
	end
	return eggDef.LootTable[1].PetId
end

return table.freeze(PetEggs)
