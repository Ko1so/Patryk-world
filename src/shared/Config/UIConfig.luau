--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

export type SfxDef = {
	SoundId: string,
	Volume: number,
	PlaybackSpeed: number,
}

export type GadgetVisualDef = {
	ShortLabel: string,
	BadgeText: string,
	AccentColor: Color3,
}

local Colors = table.freeze({
	-- Core dark-glass surfaces with high-contrast vibrant accents (Stylized Hit-Game)
	PanelBg = Color3.fromRGB(20, 24, 38),
	PanelBgLight = Color3.fromRGB(32, 38, 58),
	PanelBgDark = Color3.fromRGB(13, 16, 26),
	PanelStroke = Color3.fromRGB(72, 86, 128),

	-- Typography
	TextPrimary = Color3.fromRGB(248, 250, 255),
	TextSecondary = Color3.fromRGB(178, 190, 220),
	TextMuted = Color3.fromRGB(124, 136, 166),
	TextDark = Color3.fromRGB(18, 22, 34),

	-- Semantic / gameplay accents
	AccentGold = Color3.fromRGB(255, 206, 56),
	AccentGoldDark = Color3.fromRGB(186, 132, 16),
	AccentCyan = Color3.fromRGB(56, 212, 255),
	AccentPurple = Color3.fromRGB(178, 102, 255),
	AccentGreen = Color3.fromRGB(64, 222, 128),
	AccentOrange = Color3.fromRGB(255, 148, 56),
	AccentRed = Color3.fromRGB(255, 84, 96),

	-- Toast accents keyed by ToastKind
	ToastInfo = Color3.fromRGB(64, 186, 255),
	ToastReward = Color3.fromRGB(255, 206, 56),
	ToastUnlock = Color3.fromRGB(168, 104, 255),
	ToastError = Color3.fromRGB(255, 84, 96),
})

local ToastColors: { [Types.ToastKind]: Color3 } = table.freeze({
	Info = Colors.ToastInfo,
	Reward = Colors.ToastReward,
	Unlock = Colors.ToastUnlock,
	Error = Colors.ToastError,
})

local ToastBadges: { [Types.ToastKind]: string } = table.freeze({
	Info = "i",
	Reward = "+",
	Unlock = "★",
	Error = "!",
})

local RarityColors: { [Types.Rarity]: Color3 } = table.freeze({
	Common = Color3.fromRGB(188, 198, 218),
	Rare = Color3.fromRGB(74, 178, 255),
	Epic = Color3.fromRGB(186, 98, 255),
	Legendary = Color3.fromRGB(255, 196, 48),
})

local Fonts = table.freeze({
	Title = Enum.Font.GothamBlack,
	Heading = Enum.Font.GothamBold,
	Body = Enum.Font.GothamMedium,
	Mono = Enum.Font.RobotoMono,
})

local CornerRadius = table.freeze({
	Small = UDim.new(0, 8),
	Medium = UDim.new(0, 12),
	Large = UDim.new(0, 16),
	Pill = UDim.new(1, 0),
})

local StrokeThickness = table.freeze({
	Thin = 1.5,
	Medium = 2.5,
	Thick = 3,
})

local Layout = table.freeze({
	MaxToasts = 3,
	ToastDurationSeconds = 3.2,
	ToastTweenSeconds = 0.25,
	MobileBreakpointWidth = 900,
	MobileScale = 0.85,
	DesktopScale = 1.0,
	HudEdgePadding = 16,
	HudDisplayOrder = 10,
})

local GadgetVisuals: { [Types.GadgetId]: GadgetVisualDef } = table.freeze({
	TurboBoost = table.freeze({
		ShortLabel = "Turbo Boost",
		BadgeText = "⚡",
		AccentColor = Color3.fromRGB(56, 212, 255),
	}),
	BananaPeel = table.freeze({
		ShortLabel = "Banana Peel",
		BadgeText = "🍌",
		AccentColor = Color3.fromRGB(255, 224, 68),
	}),
	Shockwave = table.freeze({
		ShortLabel = "Shockwave",
		BadgeText = "◎",
		AccentColor = Color3.fromRGB(255, 132, 56),
	}),
	Shield = table.freeze({
		ShortLabel = "Shield",
		BadgeText = "◆",
		AccentColor = Color3.fromRGB(96, 232, 168),
	}),
	CoinMagnet = table.freeze({
		ShortLabel = "Coin Magnet",
		BadgeText = "U",
		AccentColor = Color3.fromRGB(255, 196, 48),
	}),
	SmokeBomb = table.freeze({
		ShortLabel = "Smoke Bomb",
		BadgeText = "☁",
		AccentColor = Color3.fromRGB(178, 128, 255),
	}),
})

-- SFX key map (SoundIds are populated via Asphalt in assets/raw/ when audio assets are imported)
local Sfx: { [string]: SfxDef } = table.freeze({
	ButtonClick = table.freeze({ SoundId = "", Volume = 0.45, PlaybackSpeed = 1.0 }),
	CoinPickup = table.freeze({ SoundId = "", Volume = 0.55, PlaybackSpeed = 1.05 }),
	GadgetUse = table.freeze({ SoundId = "", Volume = 0.65, PlaybackSpeed = 1.0 }),
	WeaponFire = table.freeze({ SoundId = "", Volume = 0.5, PlaybackSpeed = 1.0 }),
	HitConfirm = table.freeze({ SoundId = "", Volume = 0.6, PlaybackSpeed = 1.1 }),
	Disruption = table.freeze({ SoundId = "", Volume = 0.7, PlaybackSpeed = 0.95 }),
	BossWarning = table.freeze({ SoundId = "", Volume = 0.75, PlaybackSpeed = 1.0 }),
	BossDefeat = table.freeze({ SoundId = "", Volume = 0.85, PlaybackSpeed = 1.0 }),
	ShopBuy = table.freeze({ SoundId = "", Volume = 0.65, PlaybackSpeed = 1.0 }),
	ToastInfo = table.freeze({ SoundId = "", Volume = 0.35, PlaybackSpeed = 1.0 }),
	ToastReward = table.freeze({ SoundId = "", Volume = 0.5, PlaybackSpeed = 1.08 }),
	ToastUnlock = table.freeze({ SoundId = "", Volume = 0.65, PlaybackSpeed = 1.0 }),
	ToastError = table.freeze({ SoundId = "", Volume = 0.5, PlaybackSpeed = 0.9 }),

	-- Official licensed Roblox Creator Store soundtrack (DistrokidOfficial, M10-24/M10-25)
	-- Other verified Lobby alts: 89037791598382 (Jump Up Yeah), 1845763905 (Maracaibo), 1836405813 (Happy Snaps)
	MusicLobby = table.freeze({
		SoundId = "rbxassetid://75440058984712", -- LOFI Melodies in my head (DistrokidOfficial)
		Volume = 0.30,
		PlaybackSpeed = 1.0,
	}),
	MusicParkour = table.freeze({
		SoundId = "rbxassetid://96084114844964", -- ENTRY SPEED — Drift Phonk Beat (DistrokidOfficial)
		Volume = 0.34,
		PlaybackSpeed = 1.0,
	}),
	MusicBoss = table.freeze({
		SoundId = "rbxassetid://77813667358217", -- VANNILA | BRAZILIAN FUNK BEAT (DistrokidOfficial)
		Volume = 0.38,
		PlaybackSpeed = 1.0,
	}),
	CuePortalDrop = table.freeze({ SoundId = "", Volume = 0.72, PlaybackSpeed = 1.0 }),
	CueTurboStutter = table.freeze({ SoundId = "", Volume = 0.75, PlaybackSpeed = 1.0 }),
	CueKapustochka = table.freeze({ SoundId = "", Volume = 0.75, PlaybackSpeed = 1.0 }),
	CuePvpScratch = table.freeze({ SoundId = "", Volume = 0.7, PlaybackSpeed = 1.0 }),
	CueBossPhase = table.freeze({ SoundId = "", Volume = 0.8, PlaybackSpeed = 1.0 }),
	CueBossDefeat = table.freeze({ SoundId = "", Volume = 0.85, PlaybackSpeed = 1.0 }),
})

local UIConfig = {
	Colors = Colors,
	ToastColors = ToastColors,
	ToastBadges = ToastBadges,
	RarityColors = RarityColors,
	Fonts = Fonts,
	CornerRadius = CornerRadius,
	StrokeThickness = StrokeThickness,
	Layout = Layout,
	GadgetVisuals = GadgetVisuals,
	Sfx = Sfx,
}

return table.freeze(UIConfig)
