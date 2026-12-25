--!strict

local Types = require(script.Parent:WaitForChild("Types") :: ModuleScript)

local Config = {
	AppName = "PatrykWorld",
	Version = "0.2.0",
	ProfileSchemaVersion = 1,

	-- Scale standard (1 stud = 0.28 m)
	StudsPerMeter = 1 / 0.28,
	MetersPerStud = 0.28,

	-- Unified physics standard (Humanoid.UseJumpPower = false -> JumpHeight)
	UseJumpPower = false,
	BaseWalkSpeed = 18,
	BaseJumpHeight = 7.2,

	-- Gameplay limits & cooldowns
	DefaultActionCooldownSeconds = 0.25,
	TeleportCooldownSeconds = 0.75,
	MaxInteractDistanceStuds = 18,
	MaxEquippedPets = 3,
	AntiStunlockSeconds = 2.0,
	BossHitInvulnSeconds = 0.8,
	DefaultBossHearts = 3,
	CoinRespawnSeconds = 20,
	ItemBoxRespawnSeconds = 8,
	DataStoreAutoSaveSeconds = 90,
}

function Config.CreateDefaultProfile(): Types.PlayerProfile
	return {
		SchemaVersion = Config.ProfileSchemaVersion,
		Coins = 0,
		UnlockedWorlds = {
			World1 = true,
			World2 = false,
		},
		DefeatedBosses = {},
		BestTimes = {},
		BestBossRushWave = 0,
		OwnedShoes = {
			StarterSneakers = true,
		},
		EquippedShoe = "StarterSneakers",
		OwnedWeapons = {
			StarterBlaster = true,
		},
		EquippedWeapon = "StarterBlaster",
		OwnedPets = {},
	}
end

return table.freeze(Config)
