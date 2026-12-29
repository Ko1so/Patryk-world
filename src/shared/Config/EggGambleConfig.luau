--!strict
-- M12-08: Space-Launch Egg Gamble timing & per-rarity spectacle tuning.
-- Shared because the server needs the same cinematic length for its claim fallback and
-- AntiCheat window. Purely presentation: the server has already rolled the egg at launch.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

export type RevealTier = {
	RevealSeconds: number,
	Shake: number,
	RingCount: number,
	BurstCount: number,
	FlashAlpha: number,
	RayStuds: number,
	HasLightPillar: boolean,
	HasImplosion: boolean,
	IsPrismatic: boolean,
}

local function tier(
	revealSeconds: number,
	shake: number,
	ringCount: number,
	burstCount: number,
	flashAlpha: number,
	rayStuds: number,
	hasLightPillar: boolean,
	hasImplosion: boolean,
	isPrismatic: boolean
): RevealTier
	return {
		RevealSeconds = revealSeconds,
		Shake = shake,
		RingCount = ringCount,
		BurstCount = burstCount,
		FlashAlpha = flashAlpha,
		RayStuds = rayStuds,
		HasLightPillar = hasLightPillar,
		HasImplosion = hasImplosion,
		IsPrismatic = isPrismatic,
	}
end

local REVEAL_TIERS: { [EggRarity]: RevealTier } = {
	Common = tier(0.85, 0.45, 1, 14, 0.18, 13, false, false, false),
	Rare = tier(0.95, 0.65, 2, 22, 0.26, 15, false, false, false),
	Festive = tier(1.0, 0.75, 2, 28, 0.30, 16, false, false, false),
	Epic = tier(1.1, 0.95, 3, 36, 0.38, 18, false, false, false),
	Brainrot = tier(1.15, 1.05, 3, 40, 0.42, 19, false, false, false),
	Legendary = tier(1.25, 1.35, 4, 52, 0.52, 22, true, false, false),
	Creator = tier(1.3, 1.5, 4, 58, 0.55, 23, true, false, false),
	Mythic = tier(1.45, 1.9, 5, 72, 0.65, 26, true, true, true),
	Cosmic = tier(1.55, 2.2, 5, 84, 0.70, 30, true, true, true),
}

local EggGambleConfig = {
	CarouselSlots = 10,
	CarouselRadius = 10,
	SpinSeconds = 1.75,
	SpinTurns = 4,
	ImplosionSeconds = 0.5,
	-- The world drains of colour and the winning egg hangs there as a black silhouette
	SilhouetteSeconds = 0.7,
	GrabSeconds = 0.3,
	-- Extra seconds the server waits past the full cinematic before it claims on its own
	ServerClaimGraceSeconds = 0.65,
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

-- Full, unskipped apex cinematic length (spin -> implosion -> silhouette -> reveal -> grab)
function EggGambleConfig.GetApexHoldSeconds(rarity: EggRarity, upgradeChance: number): number
	local def = EggGambleConfig.GetTier(rarity)
	return (if upgradeChance > 0 then EggGambleConfig.SpinSeconds else 0)
		+ (if def.HasImplosion then EggGambleConfig.ImplosionSeconds else 0)
		+ EggGambleConfig.SilhouetteSeconds
		+ def.RevealSeconds
		+ EggGambleConfig.GrabSeconds
end

return table.freeze(EggGambleConfig)
