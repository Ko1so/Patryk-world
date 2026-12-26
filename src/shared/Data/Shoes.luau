--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

local shoeList: { Types.ShoeDef } = {
	table.freeze({
		Id = "StarterSneakers",
		DisplayName = "Aloituslenkkarit",
		Rarity = "Common",
		Cost = 0,
		BossDropOnly = false,
		WalkSpeedBonus = 0,
		JumpHeightBonus = 0,
		Ability = "None",
		ModelKey = "starter_shoes",
	}),
	table.freeze({
		Id = "TurboRunners",
		DisplayName = "Turbo-juoksukengät",
		Rarity = "Common",
		Cost = 150,
		BossDropOnly = false,
		WalkSpeedBonus = 4,
		JumpHeightBonus = 1.0,
		Ability = "None",
		ModelKey = "turbo_runners",
	}),
	table.freeze({
		Id = "SpringBoots",
		DisplayName = "Jousisaappaat",
		Rarity = "Rare",
		Cost = 400,
		BossDropOnly = false,
		WalkSpeedBonus = 6,
		JumpHeightBonus = 2.2,
		Ability = "DoubleJump",
		ModelKey = "spring_boots",
	}),
	table.freeze({
		Id = "DragonGreaves",
		DisplayName = "Lohikäärmekengät",
		Rarity = "Epic",
		Cost = 900,
		BossDropOnly = false,
		WalkSpeedBonus = 8,
		JumpHeightBonus = 2.8,
		Ability = "DoubleJump",
		ModelKey = "dragon_greaves",
	}),
	table.freeze({
		Id = "CyberJets",
		DisplayName = "Cyber-suihkukengät",
		Rarity = "Legendary",
		Cost = 1800,
		BossDropOnly = false,
		WalkSpeedBonus = 11,
		JumpHeightBonus = 3.4,
		Ability = "DoubleJumpAirDash",
		ModelKey = "cyber_jets",
	}),
	table.freeze({
		Id = "TitanStriders",
		DisplayName = "Titaani-laavakengät",
		Rarity = "Legendary",
		Cost = 3600,
		BossDropOnly = false,
		WalkSpeedBonus = 14,
		JumpHeightBonus = 4.0,
		Ability = "DoubleJumpAirDash",
		ModelKey = "world3_lava_shoes",
	}),
}

local byId: { [string]: Types.ShoeDef } = {}
for _, def in shoeList do
	byId[def.Id] = def
end

local Shoes = {
	DefaultId = "StarterSneakers",
	List = table.freeze(shoeList),
	ById = table.freeze(byId),
}

function Shoes.GetById(shoeId: string): Types.ShoeDef?
	return byId[shoeId]
end

return table.freeze(Shoes)
