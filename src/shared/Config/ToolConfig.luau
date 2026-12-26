--!strict
-- PvP chase tools (CarrotBat, StickyCabbage) and 18 themed multi-gradient cosmetic trails (M10-26).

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
		Tag = "DEFAULT",
		Description = "Clean minimalist runner look with no trail.",
		Cost = 0,
		Color = Color3.fromRGB(220, 226, 236),
		SparkleRate = 0,
	}),
	table.freeze({
		Id = "CloudTrail",
		DisplayName = "Cloud Breeze Trail",
		Tag = "CLASSIC",
		Description = "Soft airy sky-blue clouds drifting behind every hop.",
		Cost = 400,
		Color = Color3.fromRGB(160, 230, 255),
		SecondaryColor = Color3.fromRGB(246, 252, 255),
		SparkleRate = 6,
	}),
	table.freeze({
		Id = "CandyCaneTrail",
		DisplayName = "Candy Cane Christmas Trail",
		Tag = "CHRISTMAS",
		Description = "Festive peppermint red, snow white & holly green holiday ribbon!",
		Cost = 900,
		Color = Color3.fromRGB(255, 58, 72),
		SecondaryColor = Color3.fromRGB(255, 255, 255),
		TertiaryColor = Color3.fromRGB(62, 224, 96),
		SparkleRate = 10,
	}),
	table.freeze({
		Id = "SnowflakeTrail",
		DisplayName = "Blizzard Frost Trail",
		Tag = "CHRISTMAS",
		Description = "Chilly North Pole frost aura sparkling with icy snowflakes.",
		Cost = 1600,
		Color = Color3.fromRGB(130, 238, 255),
		SecondaryColor = Color3.fromRGB(235, 248, 255),
		TertiaryColor = Color3.fromRGB(92, 186, 255),
		SparkleRate = 12,
	}),
	table.freeze({
		Id = "GoldTrail",
		DisplayName = "24K Cuban Gold Trail",
		Tag = "DRIP",
		Description = "Pure metallic gold streak worthy of a Sigma Patrik chain.",
		Cost = 2200,
		Color = Color3.fromRGB(255, 212, 55),
		SecondaryColor = Color3.fromRGB(255, 245, 168),
		TertiaryColor = Color3.fromRGB(235, 148, 28),
		SparkleRate = 12,
	}),
	table.freeze({
		Id = "KapustochkaTrail",
		DisplayName = "Kapustochka Crunch Trail",
		Tag = "MEME",
		Description = "Crisp Patrik-approved emerald cabbage energy trailing behind you.",
		Cost = 3500,
		Color = Color3.fromRGB(82, 255, 118),
		SecondaryColor = Color3.fromRGB(186, 255, 120),
		TertiaryColor = Color3.fromRGB(36, 198, 74),
		SparkleRate = 14,
	}),
	table.freeze({
		Id = "RGBStreamerTrail",
		DisplayName = "RGB Streamer Setup Trail",
		Tag = "STREAMER",
		Description = "High-FPS red, lime & cyan RGB LED strip straight off a gaming desk!",
		Cost = 5000,
		Color = Color3.fromRGB(255, 56, 86),
		SecondaryColor = Color3.fromRGB(64, 255, 112),
		TertiaryColor = Color3.fromRGB(54, 196, 255),
		SparkleRate = 14,
	}),
	table.freeze({
		Id = "TachyonTrail",
		DisplayName = "Tachyon Cyan Trail",
		Tag = "SPEED",
		Description = "Supersonic electric-cyan plasma ribbon built for 3x Flow runs.",
		Cost = 7500,
		Color = Color3.fromRGB(0, 235, 255),
		SecondaryColor = Color3.fromRGB(160, 255, 255),
		TertiaryColor = Color3.fromRGB(58, 122, 255),
		SparkleRate = 14,
	}),
	table.freeze({
		Id = "BrainrotGlitchTrail",
		DisplayName = "Sigma Brainrot Glitch Trail",
		Tag = "BRAINROT",
		Description = "Unhinged acid-green, neon-magenta & Ohio-violet meme overload!",
		Cost = 11000,
		Color = Color3.fromRGB(134, 255, 48),
		SecondaryColor = Color3.fromRGB(255, 56, 212),
		TertiaryColor = Color3.fromRGB(142, 64, 255),
		SparkleRate = 18,
	}),
	table.freeze({
		Id = "PlayButtonTrail",
		DisplayName = "10M Diamond Play Trail",
		Tag = "STREAMER",
		Description = "Viral YouTuber crimson red fading into blinding Diamond Play silver-cyan!",
		Cost = 16000,
		Color = Color3.fromRGB(255, 38, 62),
		SecondaryColor = Color3.fromRGB(255, 255, 255),
		TertiaryColor = Color3.fromRGB(98, 238, 255),
		SparkleRate = 18,
	}),
	table.freeze({
		Id = "SantaSleighTrail",
		DisplayName = "Santa Sleigh Starlight Trail",
		Tag = "CHRISTMAS",
		Description = "Golden starlight & royal sleigh crimson straight from the North Pole!",
		Cost = 22000,
		Color = Color3.fromRGB(255, 214, 58),
		SecondaryColor = Color3.fromRGB(255, 62, 74),
		TertiaryColor = Color3.fromRGB(82, 244, 128),
		SparkleRate = 20,
	}),
	table.freeze({
		Id = "LavaInfernoTrail",
		DisplayName = "Hellfire Magma Trail",
		Tag = "BIOME",
		Description = "Blazing molten lava wake forged in the Hell biome.",
		Cost = 32000,
		Color = Color3.fromRGB(255, 224, 72),
		SecondaryColor = Color3.fromRGB(255, 98, 24),
		TertiaryColor = Color3.fromRGB(185, 22, 28),
		SparkleRate = 18,
	}),
	table.freeze({
		Id = "RadioactiveTrail",
		DisplayName = "Nuclear Wasteland Trail",
		Tag = "BIOME",
		Description = "Radioactive neon-green & hazard-yellow glow from the Wasteland.",
		Cost = 45000,
		Color = Color3.fromRGB(88, 255, 52),
		SecondaryColor = Color3.fromRGB(246, 255, 58),
		TertiaryColor = Color3.fromRGB(38, 178, 44),
		SparkleRate = 20,
	}),
	table.freeze({
		Id = "SakuraBlossomTrail",
		DisplayName = "Mythical Sakura Trail",
		Tag = "BIOME",
		Description = "Royal gold & pastel sakura petals floating from Mythical Paradise.",
		Cost = 65000,
		Color = Color3.fromRGB(255, 178, 232),
		SecondaryColor = Color3.fromRGB(255, 244, 252),
		TertiaryColor = Color3.fromRGB(255, 212, 72),
		SparkleRate = 20,
	}),
	table.freeze({
		Id = "PhantomGhostTrail",
		DisplayName = "Phantom Harbor Spectral Trail",
		Tag = "BIOME",
		Description = "Eerie pirate-lantern mint & deep ocean mist from Phantom Harbor.",
		Cost = 90000,
		Color = Color3.fromRGB(72, 255, 188),
		SecondaryColor = Color3.fromRGB(48, 212, 224),
		TertiaryColor = Color3.fromRGB(26, 98, 118),
		SparkleRate = 20,
	}),
	table.freeze({
		Id = "RainbowPrismaticTrail",
		DisplayName = "Hyper Prismatic Rainbow",
		Tag = "MYTHIC",
		Description = "Blinding full-spectrum rainbow ribbon — impossible to miss on the track!",
		Cost = 140000,
		Color = Color3.fromRGB(255, 68, 128),
		SecondaryColor = Color3.fromRGB(255, 226, 62),
		TertiaryColor = Color3.fromRGB(64, 236, 255),
		SparkleRate = 24,
	}),
	table.freeze({
		Id = "VoidShadowTrail",
		DisplayName = "Shadow Realm Eclipse Trail",
		Tag = "BIOME",
		Description = "Abyssal dark-matter core crackling with electric Shadow Realm purple.",
		Cost = 220000,
		Color = Color3.fromRGB(196, 78, 255),
		SecondaryColor = Color3.fromRGB(36, 18, 62),
		TertiaryColor = Color3.fromRGB(118, 48, 255),
		SparkleRate = 24,
	}),
	table.freeze({
		Id = "MultiverseCosmicTrail",
		DisplayName = "Multiverse Galaxy Trail",
		Tag = "COSMIC",
		Description = "Ultimate starlight cyan, nebula magenta & deep multiverse indigo!",
		Cost = 400000,
		Color = Color3.fromRGB(82, 242, 255),
		SecondaryColor = Color3.fromRGB(255, 84, 242),
		TertiaryColor = Color3.fromRGB(76, 42, 214),
		SparkleRate = 28,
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
