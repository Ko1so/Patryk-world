--!strict
-- Core gameplay balance, physics, arena coordinates & Sunny Cloud Canyon visuals for PUPUPOMPPU (MVP v2).

local GameConfig = {
	-- Speed balance: Carrier is slower on straightaways (~88%) -> Flow chaining decides escapes!
	ChaserBaseSpeed = 52,
	ChaserMaxFlowSpeed = 72,
	CarrierBaseSpeed = 46,
	CarrierMaxFlowSpeed = 70,

	-- Tachyon Flow parkour physics
	FlowDecayTime = 3.2,
	FlowComboMultipliers = table.freeze({ 1.0, 1.18, 1.38 }),
	DropInSpeed = 58,
	DropInDuration = 0.85,
	DropInSlideExitSpeed = 60, -- the road splits right after the plaza: leave time to steer (M12-15)
	DropInExemptionPadding = 1.5, -- anti-cheat window past DropInDuration; ends during the slide
	DropInInvuln = 3.25, -- covers the drop + ramp slide, when the player can't dodge yet
	InterceptLaunchDuration = 0.85,
	InterceptCooldownSeconds = 4.0,
	WallRunGravityScale = 0.14,
	WallStickForce = 35,
	WallKickCooldown = 0.25,
	SlideBoost = 15,
	SlideClearanceHeight = 3.2,
	SlideGateClearanceStuds = 4.2,
	VaultBlockHeightStuds = 2.8,

	-- Steal an Egg shields, combat & anti-camp
	CarrierShieldsDefault = 1,
	CarrierShieldsMythic = 2,
	HitIFrames = 0.65,
	EggDropPickupDelay = 0.45,
	StumbleDuration = 0.55,
	NoCampMaxSeconds = 3.0,
	NoCampRadiusStuds = 22,
	NoCampCheckIntervalSeconds = 0.5,

	-- Edge cases & physics safety
	VoidFallY = -80,
	CombatLogEggLifetimeSeconds = 15,
	AntiCheatHeightTolerance = 1.15,
	AntiCheatMinTimeTolerance = 0.82,

	-- Physics-free CFrame AI scaling thresholds
	ThreatThresholds = table.freeze({
		SoloMaxPlayers = 2,
		MidMaxPlayers = 6,
	}),
	AIGuardSpeedRatio = 0.93,
	AIGuardRubberBandMaxBonus = 0.12,
	AIGuardRubberBandDistance = 70,
	AIGuardDirectChaseRange = 24,
	AIGuardAttackRange = 10,
	AIGuardSpawnDelaySeconds = 1.4,
	AIGuardSnapshotRateHz = 18,
	-- Chaser strike: rears up (dodge window), then grabs whoever is still within reach
	AIGuardWindupSeconds = 0.4,
	AIGuardDodgeEarlySeconds = 0.15, -- a dash already under way when the windup starts still counts
	AIGuardMaxPingGrace = 0.25, -- extra wait before a strike lands, so a dash on screen arrives in time
	DashReportMinInterval = 0.75, -- just under the client's 0.85 s dash cooldown
	AIGuardReachBonusStuds = 2,
	AIGuardStopDistance = 5,
	-- [M12-18] The hares get angrier after every gate. Entry 1 = before Bronze, 5 = after Diamond.
	-- SpeedCap is in studs/s before the waypoint's own SpeedMult. SprintSpeed is the final burst
	-- once a hare is within AIGuardDirectChaseRange: below the runner's own speed it only breathes
	-- down their neck, above it the runner must dash. A dodged hare stumbles for MissStagger seconds.
	-- Pack is limited by the AIGuardPack* values.
	AIGuardRage = table.freeze({
		table.freeze({
			Speed = 1.0,
			SpeedCap = 92,
			SprintSpeed = 0,
			Pack = 1,
			AttackCooldown = 1.25,
			MissStagger = 1.6,
			Cue = "",
		}),
		table.freeze({
			Speed = 1.08,
			SpeedCap = 92,
			SprintSpeed = 0,
			Pack = 1,
			AttackCooldown = 1.25,
			MissStagger = 1.4,
			Cue = "THE HARE IS ANGRY!",
		}),
		table.freeze({
			Speed = 1.18,
			SpeedCap = 95,
			SprintSpeed = 92,
			Pack = 2,
			AttackCooldown = 1.15,
			MissStagger = 1.2,
			Cue = "THE HARES ARE ANGRIER!",
		}),
		table.freeze({
			Speed = 1.28,
			SpeedCap = 100,
			SprintSpeed = 102,
			Pack = 3,
			AttackCooldown = 1.0,
			MissStagger = 1.0,
			Cue = "THE HARES ARE FURIOUS!",
		}),
		table.freeze({
			Speed = 1.38,
			SpeedCap = 106,
			SprintSpeed = 112,
			Pack = 3,
			AttackCooldown = 0.9,
			MissStagger = 0.8,
			Cue = "NIGHTMARE RAGE!",
		}),
	}),
	AIGuardPackSolo = 3, -- most hares per carrier with 1-2 / 3-6 / 7+ players on the server
	AIGuardPackMid = 2,
	AIGuardPackFull = 1,
	AIGuardEmergeSeconds = 1.1,
	AIGuardStunSeconds = 3.0,
	AIGuardCaptureSeconds = 2.0,
	AIGuardLeaderScale = 1.0,
	AIGuardPackScale = 0.6,
	AIGuardEscapeForwardSpeed = 62,
	AIGuardEscapeUpSpeed = 26,

	-- Safe Home Lobby & Economy (Spacious Steal-an-Egg Valley)
	PlotCount = 8,
	PlotSizeStuds = 56,
	PlotGapStuds = 16,
	PlotRowZ = 128,
	MaxIncubatorsPerPlot = 3,
	-- M15-02: slots 1-3 are free, 4-6 are bought in order (they have no pedestal, only the Home menu)
	IncubatorSlotCosts = table.freeze({
		[4] = 150_000,
		[5] = 3_500_000,
		[6] = 50_000_000,
	} :: { [number]: number }),
	MaxPetsPerPlot = 12,
	MaxPetInventory = 96,
	StartingPetEquipSlots = 4,
	MaxPetEquipSlots = 12,
	PetSlotUpgradeCosts = table.freeze({
		[5] = 400,
		[6] = 1200,
		[7] = 3200,
		[8] = 8500,
		[9] = 20000,
		[10] = 48000,
		[11] = 110000,
		[12] = 250000,
	}),
	CashStorageCapSeconds = 8 * 60, -- 8 minute cap encourages returning / active play
	HeatMultiplier = 2.0,
	HeatDurationSeconds = 5 * 60, -- 5 minute 2x Heat after run / Extraction
	StartingCash = 100,

	-- Locked world coordinate boundaries (shared contract across Lanes A, B, C)
	WorldCoordinates = table.freeze({
		LobbyMinX = -260,
		LobbyMaxX = 260,
		LobbyMinZ = 0,
		LobbyMaxZ = 240,
		BorderZ = 0,
		RunEntryZ = -2,
		SkyRingCenter = Vector3.new(0, 0, -45),
		DropInStart = Vector3.new(0, 95, -125),
		DropInRampEnd = Vector3.new(0, 22, -213), -- matches DropInRamp in EscapeTrackWorldBuilder
		TrackTotalLengthStuds = 9000,
		WaypointCount = 408,
		Sector3FallbackCFrame = CFrame.new(0, 26, -1350),
	}),

	-- Push-your-luck tiered Extraction Portals spaced every 1,800 studs across the 9,000-stud Hyper-Gauntlet!
	ExtractionPortalTiers = table.freeze({
		table.freeze({
			Tier = 1,
			Name = "ExtractionPortal_Tier1_Bronze",
			Label = "BRONZE GATE",
			BiomeName = "CASTLE MEADOWS",
			DistanceStuds = 1800,
			QualityMultiplier = 1.0,
			RarityBoost = 0,
			TierPrefix = "",
			HeatDurationMult = 1.0,
			Side = "East",
			Color = Color3.fromRGB(205, 118, 48),
		}),
		table.freeze({
			Tier = 2,
			Name = "ExtractionPortal_Tier2_Silver",
			Label = "SILVER GATE",
			BiomeName = "METRO ROOFTOPS",
			DistanceStuds = 3600,
			QualityMultiplier = 1.5,
			RarityBoost = 0,
			TierPrefix = "Silver ",
			HeatDurationMult = 1.25,
			Side = "West",
			Color = Color3.fromRGB(190, 224, 255),
		}),
		table.freeze({
			Tier = 3,
			Name = "ExtractionPortal_Tier3_Gold",
			Label = "GOLD GATE",
			BiomeName = "DESERT CANYON",
			DistanceStuds = 5400,
			QualityMultiplier = 2.25,
			RarityBoost = 1,
			TierPrefix = "Golden ",
			HeatDurationMult = 1.5,
			Side = "East",
			Color = Color3.fromRGB(255, 212, 62),
		}),
		table.freeze({
			Tier = 4,
			Name = "ExtractionPortal_Tier4_Diamond",
			Label = "DIAMOND GATE",
			BiomeName = "VOLCANIC CITADEL",
			DistanceStuds = 7200,
			QualityMultiplier = 3.5,
			RarityBoost = 1,
			TierPrefix = "Diamond ",
			HeatDurationMult = 1.75,
			Side = "West",
			Color = Color3.fromRGB(72, 236, 255),
		}),
		table.freeze({
			Tier = 5,
			Name = "ExtractionPortal_Tier5_Mythic",
			Label = "MYTHIC END GATE",
			BiomeName = "CYBER OVERDRIVE",
			DistanceStuds = 9000,
			QualityMultiplier = 5.0,
			RarityBoost = 2,
			TierPrefix = "Prismatic ",
			HeatDurationMult = 2.0,
			Side = "Center",
			Color = Color3.fromRGB(255, 88, 244),
		}),
	}),

	-- Sunny Cloud Canyon visual palette (high-contrast Tachyon Flow readability)
	Colors = table.freeze({
		LobbyGrass = Color3.fromRGB(98, 204, 102),
		LobbyPath = Color3.fromRGB(238, 230, 212),
		LobbyWood = Color3.fromRGB(224, 186, 134),
		TrackSurface = Color3.fromRGB(242, 232, 214),
		TrackTrim = Color3.fromRGB(210, 194, 168),
		WallRun = Color3.fromRGB(0, 225, 255),
		SlideGate = Color3.fromRGB(255, 210, 0),
		SlideGateStripe = Color3.fromRGB(28, 30, 36),
		BoostRamp = Color3.fromRGB(80, 255, 90),
		ChaserInterceptPad = Color3.fromRGB(255, 130, 30),
		ExtractionPortal = Color3.fromRGB(255, 215, 100),
		EmptyReturnPad = Color3.fromRGB(70, 175, 255),
		BouncePad = Color3.fromRGB(255, 205, 55),
		BorderSafe = Color3.fromRGB(255, 215, 0),
		BorderDanger = Color3.fromRGB(255, 68, 68),
	}),

	-- Sunny Cloud Canyon Lighting & Atmosphere preset
	Lighting = table.freeze({
		Brightness = 3.0,
		ClockTime = 10.5,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(110, 128, 162),
		OutdoorAmbient = Color3.fromRGB(115, 138, 185),
		AtmosphereDensity = 0.20,
		AtmosphereOffset = 0.25,
		AtmosphereColor = Color3.fromRGB(200, 220, 245),
		AtmosphereDecay = Color3.fromRGB(130, 168, 220),
	}),

	-- [DEV 1] Speedrun for Pets! Hyper-Gauntlet, Mobile Parkour, Intercept PvP, Social Dance & FTUE Constants
	GAME_TITLE = "Speedrun for Pets!",
	TRACK_LENGTH_STUDS = 9000,
	GATE_INTERVAL_STUDS = 1800,
	BIOME_LENGTH_STUDS = 900,
	MAX_SAFE_RUN_SPEED = 98,
	HyperSpeedZoneMultipliers = table.freeze({ 1.00, 1.10, 1.22, 1.34, 1.46 }),
	CoyoteTimeSeconds = 0.14,
	JumpBufferSeconds = 0.14,
	DancePartyRadiusStuds = 35,
	DancePartyBonusPerDancer = 0.15,
	DancePartyMaxExtraDancers = 5,
	InterceptAlertDurationSeconds = 4.5,
	InterceptPersonalCooldownSeconds = 6.0,
	InterceptSpawnSettleSeconds = 0.55,
	InterceptEndGateProtectStuds = 180,
	ClutchStealGateRadiusStuds = 160,
	FTUEFirstHatchSeconds = 3,
	FTUECompletionBonusCash = 150,
	FTUEGuardSpeedScale = 0.78,
}

return table.freeze(GameConfig)
