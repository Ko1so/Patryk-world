--!strict

export type ModuleLifecycle = {
	Order: number?,
	Init: (() -> ())?,
	Start: (() -> ())?,
	OnPlayerAdded: ((player: Player) -> ())?,
	OnPlayerRemoving: ((player: Player) -> ())?,
	OnShutdown: (() -> ())?,
}

export type ServiceLifecycle = ModuleLifecycle

export type PlayerSession = {
	UserId: number,
	JoinedAt: number,
	LastActionAt: number,
}

export type PlayerGameState = "Lobby" | "Parkour" | "BossFight" | "BossRush"
export type AimMode = "Auto" | "Free"
export type ShoeAbility = "None" | "DoubleJump" | "DoubleJumpAirDash"
export type GearCategory = "Shoe" | "Weapon" | "Pet"
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"
export type ToastKind = "Info" | "Reward" | "Unlock" | "Error"

export type GadgetId =
	"TurboBoost"
	| "BananaPeel"
	| "Shockwave"
	| "Shield"
	| "CoinMagnet"
	| "SmokeBomb"

export type DisruptionKind = "Knockback" | "BananaSlip" | "Slow" | "Shockwave" | "SmokeBlind"

export type ShoeDef = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	Cost: number,
	BossDropOnly: boolean,
	WalkSpeedBonus: number,
	JumpHeightBonus: number,
	Ability: ShoeAbility,
	ModelKey: string,
}

export type WeaponDef = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	Cost: number,
	BossDropOnly: boolean,
	BossDamage: number,
	FireRate: number,
	RangeStuds: number,
	PvpKnockback: number,
	PvpSlowDuration: number,
	ModelKey: string,
}

export type PetDef = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	Cost: number,
	BossDropOnly: boolean,
	CoinMultiplierBonus: number,
	BossDpsBonus: number,
	SpeedBonus: number,
	ModelKey: string,
}

export type PetInstance = {
	InstanceId: string,
	PetId: string,
	Equipped: boolean,
}

export type GadgetDef = {
	Id: GadgetId,
	DisplayName: string,
	Description: string,
	Duration: number,
	Power: number,
	Phase: number,
}

export type BossLootEntry = {
	Category: GearCategory,
	ItemId: string,
	Weight: number,
}

export type BossDef = {
	Id: string,
	WorldId: string,
	DisplayName: string,
	MaxHp: number,
	Phase2Threshold: number,
	CoinReward: number,
	UnlocksWorldId: string?,
	ModelKey: string,
	RareDropChance: number,
	LootTable: { BossLootEntry },
}

export type WorldDef = {
	Id: string,
	DisplayName: string,
	Order: number,
	BossId: string?,
	RequiredWorldId: string?,
	DefaultUnlocked: boolean,
}

export type PlayerProfile = {
	SchemaVersion: number,
	Coins: number,
	UnlockedWorlds: { [string]: boolean },
	DefeatedBosses: { [string]: number },
	BestTimes: { [string]: number },
	BestBossRushWave: number,
	OwnedShoes: { [string]: boolean },
	EquippedShoe: string,
	OwnedWeapons: { [string]: boolean },
	EquippedWeapon: string,
	OwnedPets: { PetInstance },
}

-- Client -> Server Remote Payloads
export type TeleportPayload = {
	Destination: string,
}

export type FireWeaponPayload = {
	TargetType: "Player" | "Boss",
	TargetUserId: number?,
	AimOrigin: Vector3?,
	AimDirection: Vector3?,
}

export type UseGadgetPayload = {}

export type CollectCoinPayload = {
	NodeId: string,
}

export type BossHitPlayerPayload = {
	AttackKind: string,
}

export type BuyGearPayload = {
	Category: GearCategory,
	ItemId: string,
}

export type EquipGearPayload = {
	Category: GearCategory,
	ItemIdOrInstanceId: string,
	Equip: boolean,
}

export type StartBossRushPayload = {
	Mode: "Gauntlet" | "Single",
	BossId: string?,
}

-- Server -> Client Remote Payloads
export type StateChangedPayload = {
	State: PlayerGameState,
	WorldId: string,
	ActiveGadget: GadgetId?,
	RunStartTime: number?,
}

export type DisruptionPayload = {
	Kind: DisruptionKind,
	Impulse: Vector3,
	Duration: number,
}

export type BossStatePayload = {
	Active: boolean,
	BossId: string?,
	Hp: number,
	MaxHp: number,
	Phase: number,
	Seed: number,
	PlayerHearts: number,
	Wave: number?,
	LootMultiplier: number?,
}

export type EquippedGearEntry = {
	ShoeId: string,
	WeaponId: string,
	PetIds: { string },
}

export type EquippedGearMap = { [number]: EquippedGearEntry }

export type ToastPayload = {
	Kind: ToastKind,
	Text: string,
}

return {}
