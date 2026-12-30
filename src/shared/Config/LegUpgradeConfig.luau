--!strict
-- [M15] Bunny Shoes / Leg Upgrades: 100% PURE EGG LUCK (15 tiers, $0 -> $50B).
-- ZERO jump altitude, ZERO bounce impulse, ZERO air control, ZERO escape-track speed advantage!
-- Altitude & jump power come strictly from Player Level + Dance Pad.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type LegUpgradeDef = PupupomppuTypes.LegUpgradeDef

local LEG_LIST: { LegUpgradeDef } = table.freeze({
	-- Early (0-15m) — legacy IDs preserved for 100% DataStore compatibility
	table.freeze({
		Id = "StarterPaws",
		DisplayName = "Starter Bunny Paws",
		Order = 1,
		Cost = 0,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 1.00,
		Description = "100% Pure Egg Luck (1.00x). Zero jump or run-speed advantage.",
	}),
	table.freeze({
		Id = "SpringHares",
		DisplayName = "Clover Step Paws",
		Order = 2,
		Cost = 400,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 1.20,
		Description = "100% Pure Egg Luck (1.20x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "StormKickers",
		DisplayName = "Emerald Luck Boots",
		Order = 3,
		Cost = 2000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 1.45,
		Description = "100% Pure Egg Luck (1.45x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	-- Mid (15m-3h)
	table.freeze({
		Id = "SolarStriders",
		DisplayName = "Volt Luck Runners",
		Order = 4,
		Cost = 10000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 1.75,
		Description = "100% Pure Egg Luck (1.75x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "MythicLeapers",
		DisplayName = "Sigma Luck Sneakers",
		Order = 5,
		Cost = 45000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 2.15,
		Description = "100% Pure Egg Luck (2.15x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "SolarLoafers",
		DisplayName = "Solar Luck Loafers",
		Order = 6,
		Cost = 120000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 2.60,
		Description = "100% Pure Egg Luck (2.60x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "CreatorHighTops",
		DisplayName = "Creator High-Tops",
		Order = 7,
		Cost = 250000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 3.15,
		Description = "100% Pure Egg Luck (3.15x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	-- Late (3-25h)
	table.freeze({
		Id = "NebulaGreaves",
		DisplayName = "Nebula Greaves",
		Order = 8,
		Cost = 1500000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 3.85,
		Description = "100% Pure Egg Luck (3.85x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "VoidStriders",
		DisplayName = "Void Striders",
		Order = 9,
		Cost = 9000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 4.70,
		Description = "100% Pure Egg Luck (4.70x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "PrismaticKickers",
		DisplayName = "Prismatic Kickers",
		Order = 10,
		Cost = 35000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 5.75,
		Description = "100% Pure Egg Luck (5.75x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "KapustochkaJordans",
		DisplayName = "Kapustochka Jordans",
		Order = 11,
		Cost = 120000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 7.00,
		Description = "100% Pure Egg Luck (7.00x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	-- Endgame (25-100h+)
	table.freeze({
		Id = "AstralSabatons",
		DisplayName = "Astral Sabatons",
		Order = 12,
		Cost = 800000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 8.60,
		Description = "100% Pure Egg Luck (8.60x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "QuantumPaws",
		DisplayName = "Quantum Paws",
		Order = 13,
		Cost = 4500000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 10.50,
		Description = "100% Pure Egg Luck (10.50x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "MultiverseTreads",
		DisplayName = "Multiverse Treads",
		Order = 14,
		Cost = 18000000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 13.00,
		Description = "100% Pure Egg Luck (13.00x) for rarer eggs, mutations, Huge & Secret rolls.",
	}),
	table.freeze({
		Id = "GodlikePatrikDrip",
		DisplayName = "Godlike Patrik Drip",
		Order = 15,
		Cost = 50000000000,
		BounceImpulse = 0,
		AirControl = 1.0,
		LuckMultiplier = 16.00,
		Description = "100% Pure Egg Luck (16.00x) — maximum luck drip. Zero jump/speed P2W!",
	}),
})

local BY_ID: { [string]: LegUpgradeDef } = {}
for _, def in LEG_LIST do
	BY_ID[def.Id] = def
end

local LegUpgradeConfig = {
	DefaultId = "StarterPaws",
	List = LEG_LIST,
	ById = table.freeze(BY_ID),
}

function LegUpgradeConfig.GetById(id: string): LegUpgradeDef?
	return BY_ID[id]
end

-- Shoes no longer govern bounce height (Player Level + Dance Pad drive Endless Altitude).
-- Keep a generous ceiling for legacy AntiCheat SkyRing callers so they never false-flag.
function LegUpgradeConfig.GetMaxReachableY(_id: string, _gravity: number?): number
	return 20000
end

return table.freeze(LegUpgradeConfig)
