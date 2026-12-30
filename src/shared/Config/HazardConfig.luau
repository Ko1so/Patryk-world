--!strict
-- M12-20: Live biome hazards after the Gold Gate. The builder tags clear road with "TrackHazardPoint"
-- (attributes Order, Biome, Slot); every egg run rolls anew which points get a hazard.

export type HazardKind = "Log" | "Avalanche" | "Cannon" | "HayBale" | "LowBar"

export type HazardSpec = {
	Kind: HazardKind,
	Side: number, -- the dangerous half of the road: -1 left, 1 right, 0 full width
}

local HazardConfig = {
	PointTag = "TrackHazardPoint",
	-- Share of the points in use, by biome slot (7 = first biome after Gold)
	ChanceBySlot = table.freeze({ [7] = 0.6, [8] = 0.7, [9] = 0.85, [10] = 1 }),
	-- A hazard appears this long before a runner at the current speed reaches it
	WarningSeconds = 1.9,
	MinWarningStuds = 110,
	-- Falling hazards strike this long after they appear, well before the runner arrives
	ImpactSeconds = 1.0,
	RoadHalfWidth = 9.5,
	RemoveBehindStuds = 30,

	LogDiameter = 4,
	LogRollStuds = 19,
	LogRollSpeed = 20,
	AvalancheLength = 36,
	CannonOffset = 3.9,
	CannonRadius = 5,
	BaleHeight = 3.2,
	BarClearance = 4.2,
	BarHeight = 4,

	-- A hit never kills: it costs one flow tier and some speed, and the hares catch up
	HitSlowSeconds = 0.6,
	HitSlowMultiplier = 0.65,
	HitImmunitySeconds = 0.8,
}

-- The same seed and point always give the same answer, so points may stream in in any order
function HazardConfig.Roll(biome: string, slot: number, order: number, seed: number): HazardSpec?
	local rng = Random.new(seed + order * 7919)
	if rng:NextNumber() > (HazardConfig.ChanceBySlot[slot] or 0) then
		return nil
	end
	local alternate = (order + seed) % 2 == 0
	if biome == "PrehistoricForest" then
		return { Kind = "Log", Side = 0 }
	elseif biome == "Winter" then
		return { Kind = "Avalanche", Side = if rng:NextNumber() < 0.5 then -1 else 1 }
	elseif biome == "PhantomHarbor" then
		return { Kind = "Cannon", Side = if alternate then -1 else 1 }
	elseif biome == "HarvestFields" then
		return { Kind = if alternate then "HayBale" else "LowBar", Side = 0 }
	end
	return nil
end

return table.freeze(HazardConfig)
