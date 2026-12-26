--!strict
-- Bunny Leg upgrades: strictly increase ONLY BounceImpulse, AirControl & LuckMultiplier.
-- ZERO escape-track WalkSpeed / FlowSpeed P2W advantage in chases!

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type LegUpgradeDef = PupupomppuTypes.LegUpgradeDef

local LEG_LIST: { LegUpgradeDef } = table.freeze({
	table.freeze({
		Id = "StarterPaws",
		DisplayName = "Starter Bunny Paws",
		Order = 1,
		Cost = 0,
		BounceImpulse = 195,
		AirControl = 1.0,
		LuckMultiplier = 1.0,
		Description = "Reaches Tier 1 Cloud Ring (Y=150). Fair escape speed for all players.",
	}),
	table.freeze({
		Id = "SpringHares",
		DisplayName = "Spring Hare Legs",
		Order = 2,
		Cost = 350,
		BounceImpulse = 315,
		AirControl = 1.25,
		LuckMultiplier = 1.15,
		Description = "Reaches Tier 2 Emerald Ring (Y=420) with sharper mid-air steering.",
	}),
	table.freeze({
		Id = "StormKickers",
		DisplayName = "Storm Kicker Legs",
		Order = 3,
		Cost = 1600,
		BounceImpulse = 415,
		AirControl = 1.5,
		LuckMultiplier = 1.35,
		Description = "Launches up to Epic Storm altitude (Y=660+) with boosted luck.",
	}),
	table.freeze({
		Id = "SolarStriders",
		DisplayName = "Solar Strider Legs",
		Order = 4,
		Cost = 6500,
		BounceImpulse = 495,
		AirControl = 1.75,
		LuckMultiplier = 1.65,
		Description = "Reaches Tier 3 Legendary Sunburst Ring (Y=900).",
	}),
	table.freeze({
		Id = "MythicLeapers",
		DisplayName = "Mythic Tachyon Legs",
		Order = 5,
		Cost = 24000,
		BounceImpulse = 675,
		AirControl = 2.0,
		LuckMultiplier = 2.1,
		Description = "Max vertical launch to Tier 4 Mythic Ring (Y=1650). Zero run-speed P2W!",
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

-- Computes theoretical maximum bounce apex in studs (v^2 / (2g)) for server AntiCheat validation.
function LegUpgradeConfig.GetMaxReachableY(id: string, gravity: number?): number
	local def = BY_ID[id] or LEG_LIST[1]
	local g = gravity or 196.2
	-- Includes 1.25x perfect-timing charge bonus on BouncePad
	local maxV = def.BounceImpulse * 1.25
	return (maxV * maxV) / (2 * g)
end

return table.freeze(LegUpgradeConfig)
