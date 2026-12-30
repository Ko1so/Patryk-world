--!strict
-- M15-02: 4 F2P Mastery Trees (Lv 1-50, 0% P2W).
-- Shared config used by MasteryService on the server and MasteryUI on the client.

local GameConfig = require(script.Parent:WaitForChild("GameConfig") :: ModuleScript)

export type MasteryId = "SkyJumper" | "EscapeArtist" | "EggThief" | "MasterBreeder"

export type MasteryMilestone = {
	Level: number,
	Title: string,
	Description: string,
}

export type MasteryTreeDef = {
	Id: MasteryId,
	Order: number,
	DisplayName: string,
	Subtitle: string,
	AccentColor: Color3,
	Milestones: { MasteryMilestone },
}

export type SkyJumperBonuses = {
	Level: number,
	PerfectWindowMult: number,
	JumpApexMult: number,
	BonusRarityUpgradeChance: number,
}

export type EscapeArtistBonuses = {
	Level: number,
	FlowDurationSeconds: number,
	HeatDurationMult: number,
	ExtractionXpMult: number,
}

export type EggThiefBonuses = {
	Level: number,
	InterceptCooldownSeconds: number,
	BountyCashMult: number,
	PvpXpMult: number,
}

export type BreederBonuses = {
	Level: number,
	HatchTimeReduction: number,
	HeavyWeightBonus: number,
	FuelDiscount: number,
	PityGain: number,
	CriticalChance: number,
}

local MAX_LEVEL = 50
local EXTENDED_FLOW_SECONDS = 3.4 -- Escape Artist Lv 10; the base is GameConfig.FlowDecayTime

local ORDER: { MasteryId } = table.freeze({
	"SkyJumper",
	"EscapeArtist",
	"EggThief",
	"MasterBreeder",
})

local TREES: { [MasteryId]: MasteryTreeDef } = table.freeze({
	SkyJumper = table.freeze({
		Id = "SkyJumper",
		Order = 1,
		DisplayName = "Sky Jumper",
		Subtitle = "Perfect Launches & Dance Overdrive",
		AccentColor = Color3.fromRGB(72, 198, 255),
		Milestones = table.freeze({
			table.freeze({
				Level = 10,
				Title = "Laser Timing",
				Description = "+15% Perfect Launch timing window",
			}),
			table.freeze({
				Level = 25,
				Title = "Stratosphere Legs",
				Description = "+20% Space Jump Apex altitude",
			}),
			table.freeze({
				Level = 50,
				Title = "Cosmic Updraft",
				Description = "+10% chance for +1 Egg Rarity in Sky",
			}),
		}),
	}),
	EscapeArtist = table.freeze({
		Id = "EscapeArtist",
		Order = 2,
		DisplayName = "Escape Artist",
		Subtitle = "Extract Eggs Through Hyper-Gauntlet Gates",
		AccentColor = Color3.fromRGB(82, 232, 122),
		Milestones = table.freeze({
			table.freeze({
				Level = 10,
				Title = "Extended Flow",
				Description = string.format(
					"Tachyon Flow lasts %.1fs (up from %.1fs)",
					EXTENDED_FLOW_SECONDS,
					GameConfig.FlowDecayTime
				),
			}),
			table.freeze({
				Level = 25,
				Title = "Blazing Home",
				Description = "+25% 2x Plot Heat duration",
			}),
			table.freeze({
				Level = 50,
				Title = "Grand Escapist",
				Description = "+15% Player XP from Extractions",
			}),
		}),
	}),
	EggThief = table.freeze({
		Id = "EggThief",
		Order = 3,
		DisplayName = "Egg Thief",
		Subtitle = "Steal Eggs & Claim PvP Bounties",
		AccentColor = Color3.fromRGB(255, 112, 76),
		Milestones = table.freeze({
			table.freeze({
				Level = 10,
				Title = "Quick Intercept",
				Description = "Intercept cooldown reduced to 4.5s (from 6.0s)",
			}),
			table.freeze({
				Level = 25,
				Title = "Bounty Hunter",
				Description = "+50% Bounty Cash on Streak takedowns",
			}),
			table.freeze({
				Level = 50,
				Title = "Clutch Thief",
				Description = 'Unlocks "Clutch Thief" title & +20% PvP XP',
			}),
		}),
	}),
	MasterBreeder = table.freeze({
		Id = "MasterBreeder",
		Order = 4,
		DisplayName = "Master Breeder",
		Subtitle = "Hatch Eggs & Push Overclock Upgrades",
		AccentColor = Color3.fromRGB(206, 126, 255),
		Milestones = table.freeze({
			table.freeze({
				Level = 10,
				Title = "Warm Incubators",
				Description = "-15% Egg Hatch Time",
			}),
			table.freeze({
				Level = 25,
				Title = "Heavy Science",
				Description = "+25% Giant/Titanic Weight chance & -15% Overclock fuel",
			}),
			table.freeze({
				Level = 50,
				Title = "Overclock Savant",
				Description = "+15% Pity per fail & 5% Critical Overclock",
			}),
		}),
	}),
})

local XP_REWARDS = table.freeze({
	PerfectLaunch = 18,
	DanceOverdriveHit = 12,
	HeistExtractedPerTier = 28,
	EggStolen = 45,
	ClutchSteal = 75,
	BountyClaimed = 90,
	PetHatched = 22,
	OverclockSuccess = 40,
	OverclockFail = 18,
})

local MasteryConfig = {
	MaxLevel = MAX_LEVEL,
	Order = ORDER,
	Trees = TREES,
	XPRewards = XP_REWARDS,
}

function MasteryConfig.IsValidId(id: unknown): boolean
	return typeof(id) == "string" and (TREES :: any)[id] ~= nil
end

function MasteryConfig.GetById(id: string): MasteryTreeDef?
	return (TREES :: any)[id]
end

function MasteryConfig.GetXPToNext(level: number): number
	local lv = math.clamp(math.floor(level), 1, MAX_LEVEL)
	if lv >= MAX_LEVEL then
		return 0
	end
	return math.floor(80 + (lv - 1) * 28 + math.pow(lv - 1, 1.45) * 6 + 0.5)
end

function MasteryConfig.ApplyXP(level: number, currentXP: number, addXP: number): (number, number)
	local lv = math.clamp(math.floor(level), 1, MAX_LEVEL)
	if lv >= MAX_LEVEL then
		return MAX_LEVEL, 0
	end
	local xp = math.max(0, math.floor(currentXP)) + math.max(0, math.floor(addXP))
	while lv < MAX_LEVEL do
		local need = MasteryConfig.GetXPToNext(lv)
		if need <= 0 or xp < need then
			break
		end
		xp -= need
		lv += 1
	end
	if lv >= MAX_LEVEL then
		return MAX_LEVEL, 0
	end
	return lv, xp
end

function MasteryConfig.GetSkyJumperBonuses(level: number): SkyJumperBonuses
	local lv = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return {
		Level = lv,
		PerfectWindowMult = if lv >= 10 then 1.15 else 1.0,
		JumpApexMult = if lv >= 25 then 1.20 else 1.0,
		BonusRarityUpgradeChance = if lv >= 50 then 0.10 else 0.0,
	}
end

function MasteryConfig.GetEscapeArtistBonuses(level: number): EscapeArtistBonuses
	local lv = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return {
		Level = lv,
		FlowDurationSeconds = if lv >= 10 then EXTENDED_FLOW_SECONDS else GameConfig.FlowDecayTime,
		HeatDurationMult = if lv >= 25 then 1.25 else 1.0,
		ExtractionXpMult = if lv >= 50 then 1.15 else 1.0,
	}
end

function MasteryConfig.GetEggThiefBonuses(level: number): EggThiefBonuses
	local lv = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return {
		Level = lv,
		InterceptCooldownSeconds = if lv >= 10 then 4.5 else 6.0,
		BountyCashMult = if lv >= 25 then 1.50 else 1.0,
		PvpXpMult = if lv >= 50 then 1.20 else 1.0,
	}
end

function MasteryConfig.GetBreederBonuses(level: number): BreederBonuses
	local lv = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return {
		Level = lv,
		HatchTimeReduction = if lv >= 10 then 0.15 else 0.0,
		HeavyWeightBonus = if lv >= 25 then 0.25 else 0.0,
		FuelDiscount = if lv >= 25 then 0.15 else 0.0,
		PityGain = if lv >= 50 then 0.15 else 0.10,
		CriticalChance = if lv >= 50 then 0.05 else 0.0,
	}
end

return table.freeze(MasteryConfig)
