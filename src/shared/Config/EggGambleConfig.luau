--!strict
-- M12-08: Space-Launch Egg Gamble timing & per-rarity spectacle tuning.
-- Shared because the server needs the same cinematic length for its claim fallback and
-- AntiCheat window. Purely presentation: the server has already rolled the egg at launch.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

local EggConfig = require(script.Parent:WaitForChild("EggConfig") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type RevealTier = {
	RevealSeconds: number,
	Shake: number,
	RingCount: number,
	BurstCount: number,
	FlashAlpha: number,
	RayStuds: number,
	-- 1..8, every step adds a layer: 3 light pillar, 4 rainbow + meteors, 5 orbiting shards,
	-- 6 lightning + camera whip, 7 galaxy + giant landmark, 8 supernova
	Spectacle: number,
}

local function tier(
	spectacle: number,
	revealSeconds: number,
	shake: number,
	ringCount: number,
	burstCount: number,
	flashAlpha: number,
	rayStuds: number
): RevealTier
	return {
		RevealSeconds = revealSeconds,
		Shake = shake,
		RingCount = ringCount,
		BurstCount = burstCount,
		FlashAlpha = flashAlpha,
		RayStuds = rayStuds,
		Spectacle = spectacle,
	}
end

local REVEAL_TIERS: { [EggRarity]: RevealTier } = {
	Common = tier(1, 0.85, 0.45, 1, 14, 0.18, 13),
	Rare = tier(1, 0.95, 0.65, 2, 22, 0.26, 15),
	Festive = tier(1, 1.0, 0.75, 2, 28, 0.30, 16),
	Epic = tier(2, 1.1, 0.95, 3, 36, 0.38, 18),
	Brainrot = tier(2, 1.15, 1.05, 3, 40, 0.42, 19),
	Legendary = tier(3, 1.25, 1.35, 4, 52, 0.52, 22),
	Creator = tier(3, 1.3, 1.5, 4, 58, 0.55, 23),
	Mythic = tier(4, 1.5, 1.9, 5, 72, 0.62, 26),
	Cosmic = tier(4, 1.6, 2.1, 5, 84, 0.65, 28),
	Stellar = tier(5, 1.8, 2.2, 6, 90, 0.66, 29),
	Glacial = tier(5, 1.9, 2.2, 6, 96, 0.67, 30),
	Toxic = tier(5, 2.0, 2.3, 6, 102, 0.68, 31),
	Neon = tier(5, 2.1, 2.4, 6, 108, 0.69, 32),
	Infernal = tier(6, 2.3, 2.6, 7, 116, 0.70, 34),
	Abyssal = tier(6, 2.4, 2.6, 7, 122, 0.71, 35),
	Chrono = tier(6, 2.5, 2.7, 7, 128, 0.72, 36),
	Void = tier(7, 2.9, 3.0, 8, 140, 0.76, 39),
	Divine = tier(7, 3.1, 3.1, 8, 150, 0.78, 41),
	Patrik = tier(8, 3.6, 3.4, 10, 170, 0.9, 46),
}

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
	ClimbMaxSeconds = 3,
	-- Trembles on the last rarity: will it jump once more?
	ClimbHoldSeconds = 0.8,
	GrabSeconds = 0.3,
	-- Extra seconds the server waits past the full cinematic before it claims on its own
	ServerClaimGraceSeconds = 0.65,
	MaxSpectacle = 8,
}

function EggGambleConfig.GetTier(rarity: EggRarity): RevealTier
	return REVEAL_TIERS[rarity] or REVEAL_TIERS.Common
end

-- How many carousel eggs show the upgrade. Rounded from the real chance so the wheel is honest.
function EggGambleConfig.GetUpgradeSlotCount(upgradeChance: number): number
	if upgradeChance <= 0 then
		return 0
	end
	local slots = EggGambleConfig.CarouselSlots
	return math.clamp(math.floor(upgradeChance * slots + 0.5), 1, slots - 1)
end

function EggGambleConfig.GetClimbSeconds(steps: number): number
	return math.min(EggGambleConfig.ClimbMaxSeconds, EggGambleConfig.ClimbStepSeconds * steps)
end

-- When step number `index` begins (1 = first upgrade), as a share 0..1 of the climb.
-- Each step takes longer than the one before, so the last ones feel the heaviest.
function EggGambleConfig.GetClimbStepStart(index: number, steps: number): number
	local done = (index - 1) / math.max(1, steps)
	return done * (0.6 + 0.4 * done)
end

-- Longest possible unskipped apex cinematic for this egg (spin -> implosion -> climb -> reveal -> grab).
-- Counts the climb from the very first egg, so callers that only know the result never cut it short.
function EggGambleConfig.GetApexHoldSeconds(rarity: EggRarity, upgradeChance: number): number
	local hasOdds = upgradeChance > 0
	return (if hasOdds then EggGambleConfig.SpinSeconds + EggGambleConfig.ImplosionSeconds else 0)
		+ EggGambleConfig.ClimbStartSeconds
		+ (if hasOdds
			then EggGambleConfig.GetClimbSeconds(math.max(0, EggConfig.GetRank(rarity) - 1))
			else 0)
		+ EggGambleConfig.ClimbHoldSeconds
		+ EggGambleConfig.GetTier(rarity).RevealSeconds
		+ EggGambleConfig.GrabSeconds
end

return table.freeze(EggGambleConfig)
