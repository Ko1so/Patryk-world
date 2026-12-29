# Speedrun for Pets! (PUPUPOMPPU) — Canonical Contracts (`docs/CONTRACTS.md`)

> **Single Source of Truth** for all active network remotes, server event bus topics, DataStore schemas, `CollectionService` tags, `PhysicsService` collision groups, and world coordinate boundaries.
> Whenever any service or controller adds/modifies a Remote, DataStore field, EventBus topic, or Tag, update **both** the corresponding Luau module (`src/shared/Net/Remotes.luau`, `src/shared/PupupomppuTypes.luau`, `src/shared/Config/GameConfig.luau`) **and** this file in the same commit.

---

## 1. Network Remotes (`src/shared/Net/Remotes.luau`)

All active remotes are created server-side under `ReplicatedStorage.Remotes` via `Remotes.EnsureAll()`.
**Zero Client Trust Rule:** Every `OnServerEvent` handler MUST validate `typeof(...)` on every client-supplied argument, enforce server-side cooldowns/ownership, and never trust client positions, prices, or reward amounts.

### 1.1 Lobby, Plots, Economy & Monetization (Lane A / DEV 2 / DEV 3)
| Key (`Remotes.EventNames.*`) | Instance Name | Direction | Purpose |
|---|---|---|---|
| `ProfileSync` | `Pupu_ProfileSync` | S → C | Full profile snapshot sync |
| `PlotsSync` | `Pupu_PlotsSync` | S → C | All 8 plot summaries (owner, stored cash, heat, pets, incubators) |
| `RequestCollectCash` | `Pupu_RequestCollectCash` | C → S | Collect accumulated plot cash |
| `RequestPlaceEggInIncubator` | `Pupu_RequestPlaceEggInIncubator` | C → S | Place owned egg rarity into plot incubator |
| `RequestClaimIncubator` | `Pupu_RequestClaimIncubator` | C → S | Claim hatched pet from ready incubator |
| `EggHatched` | `Pupu_EggHatched` | S → C | Hatch reveal payload (pet, weight, mutation, Huge/Secret flags) |
| `RequestBuyLegUpgrade` / `RequestEquipLegUpgrade` | `Pupu_RequestBuyLegUpgrade` / `Pupu_RequestEquipLegUpgrade` | C → S | Buy/equip bunny legs (bounce/air/luck only — zero run P2W) |
| `RequestBuyGear` / `RequestBuyEgg` | `Pupu_RequestBuyGear` / `Pupu_RequestBuyEgg` | C → S | Buy tools/trails/eggs (`Epic..Cosmic` blocked on server — Sky Heist only) |
| `RequestEquipTrail` / `RequestBuyDance` / `RequestEquipDance` | `Pupu_RequestEquipTrail` / `Pupu_RequestBuyDance` / `Pupu_RequestEquipDance` | C → S | Cosmetic trail & dance-pad dance management |
| `RequestToggleEquipPet` / `RequestEquipBestPets` / `RequestUpgradePetSlots` | `Pupu_RequestToggleEquipPet` / `Pupu_RequestEquipBestPets` / `Pupu_RequestUpgradePetSlots` | C → S | Pet equip management & slot upgrades (4 → 12) |
| `RequestFusePets` / `PetFuseResult` | `Pupu_RequestFusePets` / `Pupu_PetFuseResult` | C ↔ S | 5× Normal → Golden (2.5×), 5× Golden → Rainbow (5.0×) (respects `Locked`) |
| `GamepassSync` / `RequestPromptGamepass` / `GamepassNotice` | `Pupu_GamepassSync` / `Pupu_RequestPromptGamepass` / `Pupu_GamepassNotice` | C ↔ S | Gamepass ownership & prompt flow |
| `RequestPromptDevProduct` / `DevProductNotice` | `Pupu_RequestPromptDevProduct` / `Pupu_DevProductNotice` | C ↔ S | Idempotent `ProcessReceipt` Developer Products |
| `ServerBoostSync` / `VipChestSync` | `Pupu_ServerBoostSync` / `Pupu_VipChestSync` | S → C | Global 15m 2x Server Luck/Cash & VIP Lounge chest state |
| `PlaytimeGiftsSync` / `RequestClaimPlaytimeGift` | `Pupu_PlaytimeGiftsSync` / `Pupu_RequestClaimPlaytimeGift` | C ↔ S | 12-step Playtime Gift claiming |
| `ExtractionCelebration` / `NoCampRelocate` | `Pupu_ExtractionCelebration` / `Pupu_NoCampRelocate` | S → C | Extraction VFX + anti-camp relocation notice |

### 1.2 Jump-Into-Space, Sky Heist & Steal-an-Egg PvP (Lane B / DEV 1)
| Key (`Remotes.EventNames.*`) | Instance Name | Direction | Purpose |
|---|---|---|---|
| `RequestBounceLaunch` / `SkyLaunchApproved` / `RequestClaimApexEgg` | `Pupu_RequestBounceLaunch` / `Pupu_SkyLaunchApproved` / `Pupu_RequestClaimApexEgg` | C ↔ S | Space launch timing, apex calculation, and biome egg claim |
| `RequestTrainPower` / `RequestStopTraining` / `RequestUpgradeDancePad` / `RequestDanceBoostClick` | `Pupu_RequestTrainPower` / `Pupu_RequestStopTraining` / `Pupu_RequestUpgradeDancePad` / `Pupu_RequestDanceBoostClick` | C → S | Dance Pad leg training, pad upgrades & ×2 Overdrive clicks |
| `DanceOverdriveSync` / `TrainingSessionChanged` / `PowerTrained` | `Pupu_DanceOverdriveSync` / `Pupu_TrainingSessionChanged` / `Pupu_PowerTrained` | S → C | Training state, overdrive aura & Social Phonk Party bonus sync |
| `RequestEmptyReturn` / `RequestInterceptLaunch` | `Pupu_RequestEmptyReturn` / `Pupu_RequestInterceptLaunch` | C → S | Safe Zone return (empty-handed only) & pad intercept launch |
| `RequestPickupEgg` / `RequestUseTool` | `Pupu_RequestPickupEgg` / `Pupu_RequestUseTool` | C → S | Egg pickup / `CarrotBat` & `StickyCabbage` server-validated combat |
| `SkyDropApproved` / `InterceptApproved` | `Pupu_SkyDropApproved` / `Pupu_InterceptApproved` | S → C | Server-approved Bezier launch trajectories & AntiCheat windows |
| `CarriedEggSync` / `HeistAlert` / `CombatFeedback` / `MythicTimerSync` / `RunZoneChanged` | `Pupu_CarriedEggSync` / `Pupu_HeistAlert` / `Pupu_CombatFeedback` / `Pupu_MythicTimerSync` / `Pupu_RunZoneChanged` | S → C | Live heist state, banners, shield hits, Mythic timer & zone transitions |
| `FlowStateSync` | `Pupu_FlowStateSync` | C → S | Client Tachyon Flow combo & state sync |

### 1.3 Top-100 Sprint Extensions (`[DEV 1]` & `[DEV 2]`)
| Key | Instance Name | Direction | Purpose |
|---|---|---|---|
| `InterceptAlert` | `Pupu_InterceptAlert` | S → C | Live Epic+ PvP intercept alert banner (`4.5 s`) |
| `RequestIntercept` | `Pupu_RequestIntercept` | C → S | Server-validated intercept teleport `65–110` studs ahead (`0.55 s` settle) |
| `ClutchStealVFX` | `Pupu_ClutchStealVFX` | S → C | `< 160m` gate or Mythic/Cosmic steal FOV/shake/deadpan Patrik clip effect |
| `FTUEStateSync` | `Pupu_FTUEStateSync` | S → C | Guided 60s 3-step FTUE state + 3D floor Beam target position |
| `RequestBuyRestockItem` / `RestockShopSync` | `Pupu_RequestBuyRestockItem` / `Pupu_RestockShopSync` | C ↔ S | Deterministic 5-min global restock shop (`GetServerTimeNow`) |
| `RequestRebirth` / `RebirthResult` | `Pupu_RequestRebirth` / `Pupu_RebirthResult` | C ↔ S | Exponential Rebirth (`50k * 4.5^(N-1)`) & incubator expansion (3 → 6) |
| `RequestEnchantPet` / `EnchantPetResult` | `Pupu_RequestEnchantPet` / `Pupu_EnchantPetResult` | C ↔ S | Pet Trait/Enchant cash sink |
| `RequestTogglePetLock` | `Pupu_RequestTogglePetLock` | C → S | Lock/unlock pet against accidental fusing |
| `RequestClaimIndexMilestone` / `IndexMilestoneResult` | `Pupu_RequestClaimIndexMilestone` / `Pupu_IndexMilestoneResult` | C ↔ S | Egg Index permanent milestone rewards (`15 / 30 / 45 / 64`) |

### 1.4 Unreliable Events & RemoteFunctions
- **UnreliableRemoteEvent:** `Pupu_AIGuardSnapshots` (`18 Hz` CFrame AI guard snapshots -> `AIGuardRenderer`).
- **RemoteFunction:** `Pupu_RequestInitialState` (initial client hydration).

---

## 2. Server-Internal Event Bus (`src/server/Services/GameEventBus.luau`, `Order = 2`)

Decouples DEV 1, DEV 2, and DEV 3 with zero circular `require` chains:

| Topic | Payload Signature | Emitter | Subscribers |
|---|---|---|---|
| `"HeistExtracted"` | `(player: Player, eggRarity: string, gateTier: number, remainingShields: number, activeEventId: string?)` | `ExtractionService` (DEV 1) | `PlotAndEconomyService` / `DailyQuestService` / `AchievementAndTitleService` (DEV 2), `SeasonPassService` / `AnalyticsTelemetryService` (DEV 3) |
| `"EggStolen"` | `(thief: Player, victim: Player, eggRarity: string, distanceToGate: number, isClutch: boolean)` | `CombatAndStealService` (DEV 1) | `DailyQuestService` / `AchievementAndTitleService` (DEV 2), `SeasonPassService` / `AnalyticsTelemetryService` (DEV 3) |
| `"PetHatched"` | `(player: Player, petRecord: HatchedPetRecord)` | `PlotAndEconomyService` (DEV 2) | `SeasonPassService` / `AnalyticsTelemetryService` / `PetVisualBuilder` (DEV 3) |
| `"GlobalEventChanged"` | `(eventId: string?, endsAt: number)` | `GlobalEventScheduler` (DEV 3) | `LiveEventService` / `PlotAndEconomyService` (DEV 2), `ExtractionService` (DEV 1) |

---

## 3. DataStore Keys & Persistence Schema (`src/shared/PupupomppuTypes.luau`)

All primary saves use `DataStoreService:UpdateAsync` with retry/backoff + `game:BindToClose` and `loadFailedPlayers` guard (never blind `SetAsync` overwriting failed loads!).

### 3.1 DataStore Names
- **Player Profiles:** `PlotAndEconomyService` (`PupupomppuProfile`, key `player_<UserId>`).
- **Ordered Leaderboards (`LobbyLeaderboardService`):** `Pupu_LB_Richest_v1`, `Pupu_LB_Altitude_v1`, `Pupu_LB_Supporters_v1` (automatic live-server fallback in Studio when API access is disabled).
- **DevProduct Receipts:** Idempotent `ProcessedReceipts: { [string]: boolean }` stored inside player profile (`DevProductService`).

### 3.2 `HatchedPetRecord` (Backwards-Compatible)
- Core: `Uid: string`, `Name: string`, `Rarity: EggRarity`, `CashPerSec: number`
- Endgame optional fields (safe defaults if `nil`):
  - `GateMultiplier: number?` (`1.0 .. 5.0`)
  - `FuseTier: number?` (`0` Normal, `1` Golden `2.5x`, `2` Rainbow `5.0x`)
  - `WeightKg: number?` (`1.0 .. 100.0`, `40.1+` = TITANIC `3.0x`)
  - `Mutation: string?` (`"Radioactive"` `3x` | `"PhonkOvercharged"` `5x` | `"VoidTouched"` `8x` | `"KapustochkaBlessed"` `12x`)
  - `IsHuge: boolean?` (dynamic `1.5x` best normal pet income)
  - `IsSecret: boolean?`
  - `Trait: string?` (`"MagnetCash"` | `"LuckyAura"` | `"FastHatch"` | `"HeatExtender"` | `"HeavyWeight"`)
  - `Locked: boolean?` (prevents accidental fusion)

### 3.3 `PupupomppuProfile` Key Extension Fields
- `[DEV 1]`: `FTUECompleted: boolean?` (auto-migrated `true` for existing players with `>= 1` pet, `Cash > 150`, or `BestAltitude > 0`)
- `[DEV 2]`: `Rebirths`, `ClaimedIndexMilestones`, `RedeemedCodes`, `DailyQuestState`, `UnlockedTitles`, `EquippedTitle`
- `[DEV 3]`: `ProcessedReceipts`, `ForeverPackStep`, `ForeverPackDayKey`, `SeasonPassXP`, `SeasonPassPremium`, `SeasonPassSeasonId`, `ClaimedFreeTiers`, `ClaimedPremiumTiers`, `LifetimeRobuxSpent`, `StarterPackClaimed`, `GiftedPasses`, `BonusWheelSpins`

---

## 4. Workspace Tags, Collision Groups & World Coordinates

### 4.1 `CollectionService` Tags (`Remotes.Tags`)
`OneWayWall`, `BouncePad`, `LegTrainingPad`, `PlotTrainingPad`, `EmptyReturnPad`, `ChaserInterceptPad`, `WallRun`, `SlideGate`, `VaultBlock`, `BoostRamp`, `NoCampZone`, `ExtractionPortal`, `EggSpawnAnchor`, `Shop_Legs`, `Shop_Gear`, `Board_EggIndex`.

### 4.2 `PhysicsService` Collision Groups (`Remotes.CollisionGroups`)
- `SafeZone`, `InRun`, `OneWayReturnWall`, `AIGuard`, `DroppedEgg`
- `SafeZone ↔ OneWayReturnWall = false`, `InRun ↔ OneWayReturnWall = true`
- `InRun ↔ InRun = false`, `SafeZone ↔ SafeZone = false` (prevents narrow-beam body-blocking)

### 4.3 Locked World Coordinates (`GameConfig.WorldCoordinates`)
- **Safe Home Lobby:** `X = -260 .. +260`, `Z = 0 .. +240`, `BorderZ = 0`, `RunEntryZ = -2`, `8` plots (`56×56`, gap `16`, `PlotRowZ = 128`).
- **Sky Jump Column:** `SkyRingCenter = (0, 0, -45)`.
- **3,000-Stud Hyper-Gauntlet:** `DropInStart = (0, 95, -125)`, `TRACK_LENGTH_STUDS = 3000`, `BIOME_LENGTH_STUDS = 300` (10 randomized biomes), `GATE_INTERVAL_STUDS = 600` (5 Extraction Gates: Bronze `600m` `1.0x`, Silver `1200m` `1.5x`, Gold `1800m` `2.25x +1R`, Diamond `2400m` `3.5x +1R`, Mythic `3000m` `5.0x +2R`), `WaypointCount = 136`, `MAX_SAFE_RUN_SPEED = 98`.

---

## 5. UI Assets & Asphalt Pipeline
- **Active Cartoon UI Assets:** Centralized in `src/client/UI/CartoonUiTheme.luau` (`CartoonUiTheme.Assets`). New UIs MUST reference `CartoonUiTheme.Assets` instead of scattering raw `rbxassetid://` strings.
- **Asphalt Cloud Sync (`asphalt.toml`):** Local `assets/raw/` files can be synced to Roblox Open Cloud once `creator.id` is set in `asphalt.toml` and `ASPHALT_API_KEY` is exported in the local shell (`asphalt sync`). Never commit API keys to Git.
