--!strict
-- PvP chase tools (CarrotBat, StickyCabbage) and cosmetic trails sold in Lobby Shop_Gear.

local PupupomppuTypes =
	require(script.Parent.Parent:WaitForChild("PupupomppuTypes") :: ModuleScript)

type ToolDef = PupupomppuTypes.ToolDef
type TrailDef = PupupomppuTypes.TrailDef

local TOOLS: { [string]: ToolDef } = table.freeze({
	CarrotBat = table.freeze({
		Id = "CarrotBat",
		DisplayName = "Carrot Bat",
		Cost = 0, -- Starter chase tool so every player can contest eggs immediately
		CooldownSeconds = 1.0,
		RangeStuds = 11,
		Description = "Lateral knockback + breaks 1 carrier shield (drops egg at 0 shields).",
	}),
	StickyCabbage = table.freeze({
		Id = "StickyCabbage",
		DisplayName = "Sticky Cabbage Trap",
		Cost = 500,
		CooldownSeconds = 4.0,
		RangeStuds = 28,
		Description = "Throws a cabbage trap on the track (35% slow for 2.5s, max 3 active).",
	}),
})

local TRAILS: { TrailDef } = table.freeze({
	table.freeze({
		Id = "None",
		DisplayName = "No Trail",
		Cost = 0,
		Color = Color3.fromRGB(255, 255, 255),
	}),
	table.freeze({
		Id = "CloudTrail",
		DisplayName = "Cloud Breeze Trail",
		Cost = 400,
		Color = Color3.fromRGB(160, 230, 255),
	}),
	table.freeze({
		Id = "GoldTrail",
		DisplayName = "24K Cuban Gold Trail",
		Cost = 2200,
		Color = Color3.fromRGB(255, 205, 55),
	}),
	table.freeze({
		Id = "TachyonTrail",
		DisplayName = "Tachyon Cyan Trail",
		Cost = 7500,
		Color = Color3.fromRGB(0, 235, 255),
	}),
})

local TRAILS_BY_ID: { [string]: TrailDef } = {}
for _, tr in TRAILS do
	TRAILS_BY_ID[tr.Id] = tr
end

local ToolConfig = {
	Tools = TOOLS,
	Trails = TRAILS,
	TrailsById = table.freeze(TRAILS_BY_ID),
	CarrotBat = table.freeze({
		RangeStuds = 11,
		MinFacingDot = 0.35,
		CooldownSeconds = 1.0,
		LateralKnockback = 58,
		UpwardKnockback = 18,
	}),
	StickyCabbage = table.freeze({
		SlowSpeedMultiplier = 0.65, -- 35% slow
		SlowDurationSeconds = 2.5,
		MaxActivePerPlayer = 3,
		TrapLifetimeSeconds = 25,
		TriggerRadiusStuds = 5.5,
	}),
}

function ToolConfig.GetTool(id: string): ToolDef?
	return TOOLS[id]
end

function ToolConfig.GetTrail(id: string): TrailDef?
	return TRAILS_BY_ID[id]
end

return table.freeze(ToolConfig)
