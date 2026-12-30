--!strict
-- M12-08 / M16-03: Space-Launch Egg Gamble timing & spectacle tuning.
-- The show follows the REAL odds of the roll, not the egg's name: a sure egg or a 1 IN 3.7 is a quick
-- pop, a 1 IN 10,000,000,000,000 breaks the universe.
-- Shared because the server needs the same cinematic length for its claim fallback and
-- AntiCheat window. Purely presentation: the server has already rolled the egg at launch.

export type RevealLevel = {
	-- The level starts at a "1 in OneIn" roll
	OneIn: number,
	RevealSeconds: number,
	-- Trembles on the last rarity: will it jump once more?
	HoldSeconds: number,
	-- Between the last jump and the reveal: the sky collapses into a black hole (0 = straight to the reveal)
	BreakSeconds: number,
	-- Longest climb. Rarer rolls take their time on the way up.
	ClimbMaxSeconds: number,
	Shake: number,
	RingCount: number,
	BurstCount: number,
	FlashAlpha: number,
	RayStuds: number,
}

local function level(
	oneIn: number,
	seconds: { Reveal: number, Hold: number, Break: number, Climb: number },
	shake: number,
	ringCount: number,
	burstCount: number,
	flashAlpha: number,
	rayStuds: number
): RevealLevel
	return {
		OneIn = oneIn,
		RevealSeconds = seconds.Reveal,
		HoldSeconds = seconds.Hold,
		BreakSeconds = seconds.Break,
		ClimbMaxSeconds = seconds.Climb,
		Shake = shake,
		RingCount = ringCount,
		BurstCount = burstCount,
		FlashAlpha = flashAlpha,
		RayStuds = rayStuds,
	}
end

-- Every level keeps what the one before it had and adds something:
--   1 pop   2 sparks, rays, small flash   3 light pillar   4 meteors + camera punch
--   5 rainbow + shard rings   6 lightning + camera whip   7 galaxy + giant landmark
--   8 collapse + supernova   9 black hole, warp tunnel, planet-sized egg
--   10 reality shatters, everything goes silent, the chance counts up in the dark
local REVEAL_LEVELS: { RevealLevel } = {
	level(1, { Reveal = 0.75, Hold = 0.35, Break = 0, Climb = 1 }, 0, 0, 8, 0, 0),
	level(10, { Reveal = 0.95, Hold = 0.45, Break = 0, Climb = 1.5 }, 0.35, 1, 18, 0.12, 11),
	level(100, { Reveal = 1.25, Hold = 0.6, Break = 0, Climb = 2 }, 0.8, 2, 36, 0.24, 16),
	level(1e3, { Reveal = 1.6, Hold = 0.7, Break = 0, Climb = 2.5 }, 1.3, 3, 56, 0.38, 21),
	level(2.5e4, { Reveal = 2.1, Hold = 0.8, Break = 0, Climb = 3 }, 1.8, 5, 80, 0.5, 27),
	level(1e6, { Reveal = 2.7, Hold = 0.9, Break = 0, Climb = 3.5 }, 2.3, 6, 100, 0.6, 31),
	level(1e8, { Reveal = 3.4, Hold = 1, Break = 0, Climb = 4 }, 2.8, 8, 130, 0.7, 37),
	level(1e10, { Reveal = 4.2, Hold = 1.1, Break = 1.1, Climb = 4.5 }, 3.1, 9, 150, 0.8, 42),
	level(1e12, { Reveal = 5.4, Hold = 1.2, Break = 2.4, Climb = 5.5 }, 3.4, 11, 170, 0.9, 48),
	level(1e13, { Reveal = 8, Hold = 1.4, Break = 5, Climb = 6.5 }, 3.8, 12, 200, 1, 56),
}
for _, entry in REVEAL_LEVELS do
	table.freeze(entry)
end

local EggGambleConfig = {
	CarouselSlots = 10,
	CarouselRadius = 10,
	SpinSeconds = 0.95,
	SpinTurns = 3,
	-- The whole ring is sucked into the middle
	ImplosionSeconds = 0.35,
	-- M16-01 climb: the world drains of colour, the egg hangs there as a black silhouette and jumps up
	-- one rarity at a time until it stops at the egg the server rolled
	ClimbStartSeconds = 0.5,
	ClimbStepSeconds = 0.42,
	GrabSeconds = 0.3,
	-- Extra seconds the server waits past the full cinematic before it claims on its own
	ServerClaimGraceSeconds = 0.65,
	MaxLevel = #REVEAL_LEVELS,
}

-- 1..MaxLevel from the real chance of the roll. A sure egg (chance 1) is always level 1.
function EggGambleConfig.GetLevelForChance(chance: number): number
	-- The tiny margin keeps an exact 1 in 1,000 from landing just under its own level
	local oneIn = 1.000001 / math.clamp(chance, 1e-300, 1)
	for index = #REVEAL_LEVELS, 2, -1 do
		if oneIn >= REVEAL_LEVELS[index].OneIn then
			return index
		end
	end
	return 1
end

function EggGambleConfig.GetReveal(revealLevel: number): RevealLevel
	return REVEAL_LEVELS[math.clamp(revealLevel, 1, #REVEAL_LEVELS)]
end

-- How many carousel eggs show the upgrade. Rounded from the real chance so the wheel is honest.
function EggGambleConfig.GetUpgradeSlotCount(upgradeChance: number): number
	if upgradeChance <= 0 then
		return 0
	end
	local slots = EggGambleConfig.CarouselSlots
	return math.clamp(math.floor(upgradeChance * slots + 0.5), 1, slots - 1)
end

function EggGambleConfig.GetClimbSeconds(steps: number, revealLevel: number): number
	return math.min(
		EggGambleConfig.GetReveal(revealLevel).ClimbMaxSeconds,
		EggGambleConfig.ClimbStepSeconds * steps
	)
end

-- When step number `index` begins (1 = first upgrade), as a share 0..1 of the climb.
-- Each step takes longer than the one before, so the last ones feel the heaviest.
function EggGambleConfig.GetClimbStepStart(index: number, steps: number): number
	local done = (index - 1) / math.max(1, steps)
	return done * (0.6 + 0.4 * done)
end

-- Full unskipped apex cinematic (spin -> implosion -> climb -> break -> reveal -> grab).
-- steps = how many rarities the egg jumped, chance = its real chance (1 = guaranteed)
function EggGambleConfig.GetApexHoldSeconds(
	upgradeChance: number,
	steps: number,
	chance: number
): number
	local revealLevel = EggGambleConfig.GetLevelForChance(chance)
	local reveal = EggGambleConfig.GetReveal(revealLevel)
	return (
		if upgradeChance > 0
			then EggGambleConfig.SpinSeconds + EggGambleConfig.ImplosionSeconds
			else 0
	)
		+ EggGambleConfig.ClimbStartSeconds
		+ EggGambleConfig.GetClimbSeconds(math.max(0, steps), revealLevel)
		+ reveal.HoldSeconds
		+ reveal.BreakSeconds
		+ reveal.RevealSeconds
		+ EggGambleConfig.GrabSeconds
end

return table.freeze(EggGambleConfig)
