--!strict

local Config = {
	AppName = "uus",
	Version = "0.1.0",
	StudsPerMeter = 1 / 0.28,
	MetersPerStud = 0.28,
	DefaultActionCooldownSeconds = 0.25,
	MaxInteractDistanceStuds = 16,
}

return table.freeze(Config)
