--!strict
-- Shared strict-typed contracts for PUPUPOMPPU (MVP v2: Safe Home, Sky Heist & Tachyon Flow).

export type ParkourState =
	"Lobby"
	| "BounceCharging"
	| "AirBounce"
	| "SkyDrop"
	| "InterceptLaunch"
	| "AutoSprint"
	| "Airborne"
	| "WallRun"
	| "Dash"
	| "Slide"
	| "Vault"
	| "Stumbled"

export type WaypointAction = "Run" | "Jump" | "Slide" | "WallRunLeft" | "WallRunRight"

export type WaypointNodeData = {
	Order: number,
	CFrame: CFrame,
	Action: WaypointAction,
	SpeedMult: number,
	FloorY: number,
}

export type EggRarity =
	"Common"
	| "Rare"
	| "Festive"
	| "Epic"
	| "Brainrot"
	| "Legendary"
	| "Creator"
	| "Mythic"
	| "Cosmic"
	-- M16-01: deep-space eggs, see SpaceEggConfig
	| "Stellar"
	| "Glacial"
	| "Toxic"
	| "Neon"
	| "Infernal"
	| "Abyssal"
	| "Chrono"
	| "Void"
	| "Divine"
	| "Patrik"

export type EggDef = {
	Rarity: EggRarity,
	DisplayName: string,
	ThemeTag: string,
	ShopPrice: number?,
	-- [DEV 2] Shop Lock: Epic..Cosmic are Sky Heist Exclusive!
	ShopPurchasable: boolean?,
	MinY: number,
	RingRadius: number,
	AnchorCount: number,
	BeaconColor: Color3,
	HatchSeconds: number,
	BaseCashPerSec: number,
	SellValueEstimate: number,
	SoloGuardCount: number,
	ShieldCount: number,
	IsSharedWorldEgg: boolean,
	RespawnSeconds: number,
	PetNames: { string },
	-- M16-01: one weight per PetNames entry; missing means every pet is equally likely
	PetWeights: { number }?,
}

export type LegUpgradeDef = {
	Id: string,
	DisplayName: string,
	Order: number,
	Cost: number,
	BounceImpulse: number,
	AirControl: number,
	LuckMultiplier: number,
	Description: string,
}

export type ToolId = "CarrotBat" | "StickyCabbage"
export type TrailId = string

export type ToolDef = {
	Id: ToolId,
	DisplayName: string,
	Cost: number,
	CooldownSeconds: number,
	RangeStuds: number,
	Description: string,
}

export type TrailDef = {
	Id: TrailId,
	DisplayName: string,
	Tag: string,
	Description: string,
	Cost: number,
	Color: Color3,
	SecondaryColor: Color3?,
	TertiaryColor: Color3?,
	SparkleRate: number?,
}

export type IncubatorSlot = {
	SlotIndex: number,
	Rarity: EggRarity?,
	StartedAt: number,
	FinishesAt: number,
	-- [DEV 2] Optional Heist context carried into Hatch (Gate Tier, Shield Clutch, Biome/Event!)
	GateMultiplier: number?,
	TierPrefix: string?,
	FromHeist: boolean?,
	RemainingShields: number?,
	GateTier: number?,
	BiomeName: string?,
	ActiveEventId: string?,
}

export type HatchedPetRecord = {
	Uid: string,
	Name: string,
	Rarity: EggRarity,
	CashPerSec: number,
	-- [DEV 2 / DEV 3] Optional endgame fields (100% backwards-compatible with existing DataStore saves!)
	GateMultiplier: number?,
	FuseTier: number?,
	WeightKg: number?,
	Mutation: string?,
	IsHuge: boolean?,
	IsSecret: boolean?,
	Trait: string?,
	Locked: boolean?,
	-- [M15 DEV 2] Pet Leveling (1-99), Overclock Evolution & Tier I-V Dual Enchants
	Level: number?,
	XP: number?,
	AscendedWeightApplied: boolean?,
	EvolutionTier: string?,
	OverclockPity: number?,
	TraitTier: number?,
	Trait2: string?,
	Trait2Tier: number?,
	EnchantPity1: number?,
	EnchantPity2: number?,
}

-- [M15 DEV 2] F2P Mastery tree progress
export type MasteryProgress = {
	Level: number,
	XP: number,
}

-- [DEV 3] Recipient chosen for a gift product before the Roblox checkout opens
export type PendingGiftTarget = {
	UserId: number,
	Name: string,
}

export type PupupomppuProfile = {
	SchemaVersion: number,
	Cash: number,
	EquippedLegs: string,
	OwnedLegs: { [string]: boolean },
	OwnedTools: { [string]: boolean },
	EquippedTrail: TrailId,
	OwnedTrails: { [string]: boolean },
	EquippedDance: string,
	OwnedDances: { [string]: boolean },
	EggInventory: { [EggRarity]: number },
	DiscoveredRarities: { [EggRarity]: boolean },
	DiscoveredPetNames: { [string]: boolean },
	Incubators: { IncubatorSlot },
	Pets: { HatchedPetRecord },
	EquippedPetUids: { string },
	MaxEquippedPets: number,
	StoredCollectorCash: number,
	LastCollectorTickAt: number,
	HeatExpiresAt: number,
	TotalExtractions: number,
	TotalSteals: number,
	JumpPower: number,
	BestAltitude: number,
	BestRunDistance: number?, -- M20-03: longest run with an egg, studs from the start
	DancePadLevel: number,
	-- [DEV 1] Guided 60s FTUE completion flag (auto-migrated for existing players)
	FTUECompleted: boolean?,
	-- [DEV 2] Endgame Economy, Rebirth, Index Milestones, Promo Codes, Quests & Titles
	Rebirths: number?, -- frozen since M15-02, only old saves have more than 0
	-- [M15 DEV 2] Player Level, incubator slots, Kapustochka fuel & Active Buddy
	PlayerLevel: number?,
	PlayerXP: number?,
	UnlockedIncubators: number?,
	LegacyRebirthMigrated: boolean?,
	KapustochkaNormal: number?,
	KapustochkaGolden: number?,
	ActiveBuddyPetId: string?,
	Masteries: { [string]: MasteryProgress }?,
	ClaimedIndexMilestones: { [string]: boolean }?,
	RedeemedCodes: { [string]: boolean }?,
	DailyQuestState: any?,
	UnlockedTitles: { [string]: boolean }?,
	EquippedTitle: string?,
	-- [DEV 3] Monetization, Gifting, Forever Pack & Season Pass persistence fields
	ProcessedReceipts: { [string]: boolean }?,
	ForeverPackStep: number?,
	ForeverPackDayKey: string?,
	SeasonPassXP: number?,
	SeasonPassPremium: boolean?,
	SeasonPassSeasonId: string?,
	ClaimedFreeTiers: { [string]: boolean }?,
	ClaimedPremiumTiers: { [string]: boolean }?,
	LifetimeRobuxSpent: number?,
	StarterPackClaimed: boolean?,
	GiftedPasses: { [string]: boolean }?,
	BonusWheelSpins: number?,
	-- Sparse numeric keys do not survive DataStore JSON, so tier maps above use string keys.
	PendingGiftTargets: { [string]: PendingGiftTarget }?,
	PersonalLuckUntil: number?,
	-- M19-08: paid server-wide boosts/events owed when ProcessReceipt saved before activation
	OwedServerItems: { [string]: number }?,
	-- [M15 DEV 1] Hot Streak & Best Streak persistence
	CurrentStreak: number?,
	BestStreak: number?,
	-- M17-02: only values that differ from the default, see SettingsConfig
	Settings: { [string]: boolean | number | string }?,
}

export type CarriedEggState = {
	CarrierUserId: number,
	EggId: string,
	Rarity: EggRarity,
	CashPerSec: number,
	Shields: number,
	MaxShields: number,
	PickedUpAt: number,
	InvulnUntil: number,
	HitIFramesUntil: number,
}

export type PlotSummary = {
	PlotIndex: number,
	OwnerUserId: number?,
	OwnerName: string?,
	StoredCash: number,
	CashCap: number,
	HeatRemaining: number,
	CashPerSecTotal: number,
	PetCount: number,
	EquippedPets: { HatchedPetRecord },
	Incubators: { IncubatorSlot },
}

-- Emerge -> run states -> Windup -> Swing, then Stunned (player got away) or Grab (player was caught)
export type AIGuardAction = WaypointAction | "Emerge" | "Windup" | "Swing" | "Stunned" | "Grab"

-- What one guard strike did to the carrier
export type AIGuardHitOutcome = "Missed" | "ShieldBroken" | "TutorialEscape" | "Captured"

export type AIGuardSnapshot = {
	Id: number,
	Position: Vector3,
	LookDir: Vector3,
	Action: AIGuardAction,
	TargetUserId: number,
	Scale: number,
}

export type HeistAlertKind =
	"EggPickedUp"
	| "EggStolen"
	| "EggDropped"
	| "EggExtracted"
	| "EggConfiscated"
	| "MythicSpawned"
	| "InterceptLanded"

-- [DEV 1] Live PvP Intercept Alert & Guided 60s FTUE payloads
export type InterceptAlertPayload = {
	TargetUserId: number,
	TargetName: string,
	Rarity: EggRarity,
	DisplayName: string,
	DistanceStuds: number,
	AccentColor: Color3,
	DurationSeconds: number,
}

export type FTUEStep = "NONE" | "LAUNCH" | "ESCAPE" | "HATCH" | "COMPLETED"

export type FTUEStatePayload = {
	Step: FTUEStep,
	Completed: boolean,
	Title: string,
	TargetPosition: Vector3?,
	ShowCelebrateTip: boolean?,
}

export type HeistAlertPayload = {
	Kind: HeistAlertKind,
	PlayerName: string,
	Rarity: EggRarity,
	Message: string,
	AccentColor: Color3,
	-- Meant for this player only: also shown during a run
	Personal: boolean?,
	-- InterceptLanded: from the thief toward the carrier (flat unit vector)
	LookDirection: Vector3?,
}

export type ExtractionResultPayload = {
	Success: boolean,
	Rarity: EggRarity?,
	PlacedInIncubator: boolean,
	HeatSeconds: number,
	Reason: string?,
}

export type EggHatchedPayload = {
	PetName: string,
	Rarity: EggRarity,
	CashPerSec: number,
	IsNew: boolean,
	AutoEquipped: boolean,
	SoldForOverflow: boolean,
	SellValue: number,
	-- [DEV 2] Endgame reveal details
	WeightKg: number?,
	WeightLabel: string?,
	Mutation: string?,
	IsHuge: boolean?,
	IsSecret: boolean?,
}

export type AntiCheatWindowKind = "InSkyDrop" | "InterceptLaunch"

export type SkyBiomeDef = {
	Id: string,
	Order: number,
	DisplayName: string,
	MinY: number,
	MaxY: number,
	AccentColor: Color3,
	RewardRarity: EggRarity,
	UpgradeRarity: EggRarity?,
	BaseUpgradeChance: number,
	SkyColor: Color3,
	DecayColor: Color3,
	AmbientColor: Color3,
	OutdoorAmbient: Color3,
	Brightness: number,
	ClockTime: number,
	AtmosphereDensity: number,
	TintColor: Color3,
}

export type SkyLaunchApprovedPayload = {
	LaunchId: number,
	StartPos: Vector3,
	ColumnCenter: Vector3,
	TargetApexY: number,
	Duration: number,
	TimingLabel: string,
	TimingMultiplier: number,
	JumpPower: number,
	BiomeName: string,
	Stage: number,
	RewardRarity: EggRarity,
	LuckyUpgrade: boolean,
	BaseRarity: EggRarity,
	UpgradeRarity: EggRarity?,
	UpgradeChance: number,
	-- [M15 DEV 1] Endless Deep Space telemetry (>2,600m)
	EndlessDeepSpaceTiers: number?,
	EndlessWeightBonusMult: number?,
	EndlessHugeSecretMult: number?,
}

-- [M15 DEV 1] Hot Streak, PvP Bounty & 12s Robux Streak Restore contracts
export type StreakRestoreTierKey =
	"StreakRestore_T1"
	| "StreakRestore_T2"
	| "StreakRestore_T3"
	| "StreakRestore_T4"
	| "StreakRestore_T5"

export type StreakRestoreOfferPayload = {
	LostStreak: number,
	TierKey: StreakRestoreTierKey,
	PriceRobux: number,
	Duration: number,
	ExpiresAt: number,
}

export type PowerTrainResultPayload = {
	JumpPower: number,
	Gain: number,
	OnGymPad: boolean,
}

export type DancePadUpgradeDef = {
	Level: number,
	DisplayName: string,
	Cost: number,
	Multiplier: number,
	PadColor: Color3,
	RingColor: Color3,
}

-- [M15 DEV 3] Replicated Active Buddy 3D shoulder pet payload
export type ActiveBuddyVisualPayload = {
	UserId: number,
	PetUid: string?,
	Name: string?,
	Rarity: EggRarity?,
	WeightKg: number?,
	IsHuge: boolean?,
	Mutation: string?,
	EvolutionTier: string?,
	Level: number?,
}

return table.freeze({})
