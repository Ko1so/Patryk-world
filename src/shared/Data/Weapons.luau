--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

local weaponList: { Types.WeaponDef } = {
	table.freeze({
		Id = "StarterBlaster",
		DisplayName = "Starter Blaster",
		Rarity = "Common",
		Cost = 0,
		BossDropOnly = false,
		BossDamage = 18,
		FireRate = 2.5,
		RangeStuds = 90,
		PvpKnockback = 28,
		PvpSlowDuration = 0.6,
		ModelKey = "starter_weapon",
	}),
	table.freeze({
		Id = "PulseCarbine",
		DisplayName = "Pulse Carbine",
		Rarity = "Common",
		Cost = 200,
		BossDropOnly = false,
		BossDamage = 28,
		FireRate = 3.2,
		RangeStuds = 105,
		PvpKnockback = 36,
		PvpSlowDuration = 0.8,
		ModelKey = "pulse_carbine",
	}),
	table.freeze({
		Id = "ScatterCannon",
		DisplayName = "Scatter Cannon",
		Rarity = "Rare",
		Cost = 550,
		BossDropOnly = false,
		BossDamage = 48,
		FireRate = 2.0,
		RangeStuds = 85,
		PvpKnockback = 50,
		PvpSlowDuration = 1.0,
		ModelKey = "scatter_cannon",
	}),
	table.freeze({
		Id = "DragonBreath",
		DisplayName = "Dragon Breath",
		Rarity = "Epic",
		Cost = 1100,
		BossDropOnly = false,
		BossDamage = 58,
		FireRate = 3.4,
		RangeStuds = 115,
		PvpKnockback = 52,
		PvpSlowDuration = 1.1,
		ModelKey = "dragon_breath",
	}),
	table.freeze({
		Id = "HyperRail",
		DisplayName = "Hyper Railgun",
		Rarity = "Legendary",
		Cost = 2200,
		BossDropOnly = false,
		BossDamage = 95,
		FireRate = 3.0,
		RangeStuds = 140,
		PvpKnockback = 62,
		PvpSlowDuration = 1.2,
		ModelKey = "hyper_rail_weapon",
	}),
	table.freeze({
		Id = "SolarNova",
		DisplayName = "Solar Nova Cannon",
		Rarity = "Legendary",
		Cost = 4200,
		BossDropOnly = false,
		BossDamage = 140,
		FireRate = 3.5,
		RangeStuds = 155,
		PvpKnockback = 72,
		PvpSlowDuration = 1.4,
		ModelKey = "world3_titan_weapon",
	}),
	table.freeze({
		Id = "KapustochkaBlaster",
		DisplayName = "Kapustochka Blaster",
		Rarity = "Legendary",
		Cost = 7500,
		BossDropOnly = false,
		BossDamage = 210,
		FireRate = 4.0,
		RangeStuds = 175,
		PvpKnockback = 82,
		PvpSlowDuration = 1.6,
		ModelKey = "kapustochka_blaster",
	}),
}

local byId: { [string]: Types.WeaponDef } = {}
for _, def in weaponList do
	byId[def.Id] = def
end

local Weapons = {
	DefaultId = "StarterBlaster",
	List = table.freeze(weaponList),
	ById = table.freeze(byId),
}

function Weapons.GetById(weaponId: string): Types.WeaponDef?
	return byId[weaponId]
end

return table.freeze(Weapons)
