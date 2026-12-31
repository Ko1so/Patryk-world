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
| `RequestPlaceEggInIncubator` | `Pupu_RequestPlaceEggInIncubator` | C → S | `{ SlotIndex, Rarity? }`: puts an egg from the bag into an empty incubator (no `Rarity` = the highest one in the bag). Never opens an egg. A refusal is answered with `ProgressionNotice` |
| `RequestClaimIncubator` | `Pupu_RequestClaimIncubator` | C → S | `(slotIndex)`: opens a finished egg. Never places one. A refusal is answered with `ProgressionNotice` |
| `EggHatched` | `Pupu_EggHatched` | S → C | One revealed pet, see 1.6. The pet is already in the profile and synced when this arrives |
| `RequestBuyLegUpgrade` / `RequestEquipLegUpgrade` | `Pupu_RequestBuyLegUpgrade` / `Pupu_RequestEquipLegUpgrade` | C → S | Buy/equip bunny legs (bounce/air/luck only — zero run P2W) |
| `RequestBuyGear` / `RequestBuyEgg` | `Pupu_RequestBuyGear` / `Pupu_RequestBuyEgg` | C → S | Buy tools/trails/eggs (`Epic..Cosmic` blocked on server — Sky Heist only) |
| `RequestEquipTrail` / `RequestBuyDance` / `RequestEquipDance` | `Pupu_RequestEquipTrail` / `Pupu_RequestBuyDance` / `Pupu_RequestEquipDance` | C → S | Cosmetic trail & dance-pad dance management |
| `RequestToggleEquipPet` / `RequestEquipBestPets` / `RequestUpgradePetSlots` | `Pupu_RequestToggleEquipPet` / `Pupu_RequestEquipBestPets` / `Pupu_RequestUpgradePetSlots` | C → S | Pet equip management & slot upgrades (4 → 12) |
| `RequestFusePets` / `PetFuseResult` | `Pupu_RequestFusePets` / `Pupu_PetFuseResult` | C ↔ S | 5× Normal → Golden (2.5×), 5× Golden → Rainbow (5.0×). One try per second. Never uses `Locked`, equipped, HUGE or SECRET pets or the Active Buddy. The team stays as the player picked it; the new pet is only equipped into a free slot |
| `GamepassSync` / `RequestPromptGamepass` / `GamepassNotice` | `Pupu_GamepassSync` / `Pupu_RequestPromptGamepass` / `Pupu_GamepassNotice` | C ↔ S | Gamepass ownership & prompt flow |
| `RequestPromptDevProduct` / `DevProductNotice` | `Pupu_RequestPromptDevProduct` / `Pupu_DevProductNotice` | C ↔ S | Idempotent `ProcessReceipt` Developer Products |
| `ServerBoostSync` / `VipChestSync` | `Pupu_ServerBoostSync` / `Pupu_VipChestSync` | S → C | Global 15m 2x Server Luck/Cash & VIP Lounge chest state |
| `PlaytimeGiftsSync` / `RequestClaimPlaytimeGift` | `Pupu_PlaytimeGiftsSync` / `Pupu_RequestClaimPlaytimeGift` | C ↔ S | 12-step Playtime Gift claiming |
| `ExtractionCelebration` / `NoCampRelocate` | `Pupu_ExtractionCelebration` / `Pupu_NoCampRelocate` | S → C | Extraction VFX + anti-camp relocation notice |
| `RequestSaveSettings` | `Pupu_RequestSaveSettings` | C → S | The whole settings table (`M17-02`). `SettingsConfig.Sanitize` drops unknown ids, bad values and defaults. At most one save every 0.25 s |

### 1.2 Jump-Into-Space, Sky Heist & Steal-an-Egg PvP (Lane B / DEV 1)
| Key (`Remotes.EventNames.*`) | Instance Name | Direction | Purpose |
|---|---|---|---|
| `RequestBounceLaunch` / `SkyLaunchApproved` / `RequestClaimApexEgg` | `Pupu_RequestBounceLaunch` / `Pupu_SkyLaunchApproved` / `Pupu_RequestClaimApexEgg` | C ↔ S | Space launch timing, apex calculation, and biome egg claim. `SkyLaunchApproved` also carries `BaseRarity`, `UpgradeRarity?` and `UpgradeChance` (M12-08) so the client can show the real odds; the server has already rolled `RewardRarity`. Clients must send `RequestClaimApexEgg` only after the reveal; the server grants the egg itself after `duration + EggGambleConfig.GetApexHoldSeconds(...) + ServerClaimGraceSeconds`, and refuses it if the launching character died |
| `RequestTrainPower` / `RequestStopTraining` / `RequestUpgradeDancePad` / `RequestDanceBoostClick` | `Pupu_RequestTrainPower` / `Pupu_RequestStopTraining` / `Pupu_RequestUpgradeDancePad` / `Pupu_RequestDanceBoostClick` | C → S | Dance Pad leg training, pad upgrades & ×2 Overdrive clicks |
| `DanceOverdriveSync` / `TrainingSessionChanged` / `PowerTrained` | `Pupu_DanceOverdriveSync` / `Pupu_TrainingSessionChanged` / `Pupu_PowerTrained` | S → C | Training state, overdrive aura & Social Phonk Party bonus sync |
| `RequestInterceptLaunch` | `Pupu_RequestInterceptLaunch` | C → S | Pad intercept launch (empty-handed only) |
| `RequestUseTool` | `Pupu_RequestUseTool` | C → S | `CarrotBat` & `StickyCabbage` server-validated combat |
| `SkyDropApproved` / `InterceptApproved` | `Pupu_SkyDropApproved` / `Pupu_InterceptApproved` | S → C | Server-approved Bezier launch trajectories & AntiCheat windows |
| `CarriedEggSync` / `HeistAlert` / `CombatFeedback` / `MythicTimerSync` / `RunZoneChanged` | `Pupu_CarriedEggSync` / `Pupu_HeistAlert` / `Pupu_CombatFeedback` / `Pupu_MythicTimerSync` / `Pupu_RunZoneChanged` | S → C | Live heist state, banners (`Message`, `AccentColor`), shield hits, Mythic timer & zone transitions. `HeistAlert` with `Personal = true` is meant for that player only and is shown during a run too; other alerts are lobby news |
| `FlowStateSync` | `Pupu_FlowStateSync` | C → S | Client Tachyon Flow combo & state sync |

### 1.3 Top-100 Sprint Extensions (`[DEV 1]` & `[DEV 2]`)
| Key | Instance Name | Direction | Purpose |
|---|---|---|---|
| `InterceptAlert` | `Pupu_InterceptAlert` | S → C | Live Epic+ PvP intercept alert banner (`4.5 s`) |
| `RequestIntercept` | `Pupu_RequestIntercept` | C → S | Server-validated intercept teleport `65–110` studs ahead (`0.55 s` settle) |
| `ClutchStealVFX` | `Pupu_ClutchStealVFX` | S → C | `< 160m` gate or Mythic/Cosmic steal FOV/shake/deadpan Patrik clip effect |
| `FTUEStateSync` | `Pupu_FTUEStateSync` | S → C | Guided 60s 3-step FTUE state + 3D floor Beam target position |
| `RequestBuyRestockItem` / `RestockShopSync` | `Pupu_RequestBuyRestockItem` / `Pupu_RestockShopSync` | C ↔ S | Deterministic 5-min global restock shop (`GetServerTimeNow`) |
| `RequestRebirth` / `RebirthResult` | `Pupu_RequestRebirth` / `Pupu_RebirthResult` | C ↔ S | Retired in M15-02. Always answers `Success = false` |
| `BuyIncubatorSlot` | `Pupu_BuyIncubatorSlot` | C → S | `(slotIndex)`: must be the next locked slot (4-6, `GameConfig.IncubatorSlotCosts`) |
| `ProgressionNotice` | `Pupu_ProgressionNotice` | S → C | `{ Kind = "LevelUp", "IncubatorSlot", "Incubator" or "SaveNotLoaded", Message, Level?, Success?, AccentColor? }`. `Incubator` (`Success = false`) says why an egg was not opened or placed. `SaveNotLoaded` (`Success = false`) comes at the join and at every refused plot action when the save could not be loaded |
| `RequestEnchantPet` / `EnchantPetResult` | `Pupu_RequestEnchantPet` / `Pupu_EnchantPetResult` | C ↔ S | Pet Trait/Enchant cash sink |
| `RequestTogglePetLock` | `Pupu_RequestTogglePetLock` | C → S | Lock/unlock pet against accidental fusing |
| `RequestClaimIndexMilestone` / `IndexMilestoneResult` | `Pupu_RequestClaimIndexMilestone` / `Pupu_IndexMilestoneResult` | C ↔ S | Egg Index permanent milestone rewards (`15 / 30 / 45 / 64 / 90 / 124`) |

### 1.4 Monetization, Gifting & Live Events (`[DEV 3]`, M12-03)
| Key | Instance Name | Direction | Purpose |
|---|---|---|---|
| `PurchaseDisclosure` | `Pupu_PurchaseDisclosure` | S → C | `{ Id, DisplayName, RobuxPrice }`: show the numeric odds before the Roblox checkout |
| `ConfirmDisclosedPurchase` | `Pupu_ConfirmDisclosedPurchase` | C → S | `(id)`: player accepted the odds. Ignored unless the server showed that id in the last 180 s |
| `RequestGiftProduct` | `Pupu_RequestGiftProduct` | C → S | `(recipientUserId, giftProductId)`: start a gift purchase for a player in this server |
| `ForeverPackSync` / `RequestForeverPackStep` | `Pupu_ForeverPackSync` / `Pupu_RequestForeverPackStep` | C ↔ S | `{ Step, ResetsAt }` / claim or buy the current step |
| `RequestClaimSeasonTier` | `Pupu_RequestClaimSeasonTier` | C → S | `(tier, isPremium)` |
| `RequestEventAdminAction` | `Pupu_RequestEventAdminAction` | C → S | `MegaMeteor`, `PhonkFever`, `ServerLuck`, `EventEgg`; admins only |

### 1.4.1 M15 Progression 2.0, Hot Streak & Active Buddy Remotes (`[M15 DEV 1]` & `[M15 DEV 3]`)
| Key (`Remotes.EventNames.*`) | Instance Name | Direction | Purpose |
|---|---|---|---|
| `StreakRestoreOfferEvent` | `StreakRestoreOfferEvent` | S → C | `{ LostStreak, TierKey, PriceRobux, Duration, ExpiresAt }`: 12s offer when losing a `2+` Hot Streak. Not sent to players restricted from paid random items, because the streak raises hatch odds |
| `RequestStreakRestorePrompt` | `RequestStreakRestorePrompt` | C → S | Zero-Trust prompt trigger: server strictly looks up its own `pending.TierKey` (`29/49/99/199/399 R$`) and calls `DevProductService.PromptProduct`, which shows the odds first |
| `DismissStreakRestore` | `DismissStreakRestore` | C → S | Dismisses active 12s Streak Restore banner cleanly |
| `SetActiveBuddy` | `SetActiveBuddy` | C → S | Select owned pet UID (or `nil`) as 3D Active Buddy shoulder follower + 18-stud Kapustochka magnet |
| `ActiveBuddySyncEvent` | `ActiveBuddySyncEvent` | S → C | Replicates `ActiveBuddyVisualPayload` to all clients for 60 FPS shoulder pet rendering |
| `BountyStateSyncEvent` | `BountyStateSyncEvent` | S → C | Broadcasts live `3+` Streak PvP Bounty crown visuals |

Any Robux product or pass that is random or changes odds must be listed in `PaidOddsConfig` and opened through `PolicyGateService.Check`. `DevProductService.PromptProduct` already does this.

### 1.5 Unreliable Events & RemoteFunctions
- **UnreliableRemoteEvent:** `Pupu_AIGuardSnapshots` (`18 Hz` CFrame AI guard snapshots -> `AIGuardRenderer`).
  - Snapshot fields: `Id`, `Position`, `LookDir`, `Action`, `TargetUserId`, `Scale` (`1.0` leader, `0.6` pack). `Action` also includes `Emerge`, `Windup`, `Swing`, `Stunned`, `Grab` (`PupupomppuTypes.AIGuardAction`).
- **`CombatFeedback` kinds sent by the chaser (M12-12):** `MonsterCapture` (`GuardId`, `Rarity`, `Duration`), `TutorialEscape` (`Impulse`), and `ShieldBreak` with `FromGuard = true`.
- **Player attribute `CapturedByGuard`** (server-set, number = guard `Id`, `nil` when free): the egg is already gone and the server has anchored the root for `GameConfig.AIGuardCaptureSeconds`. `AIGuardRenderer` draws the character in the monster's hand. Do not move or teleport the player while it is set.
- **Player attribute `LastDashAt`** (server-set, server `os.clock()`): last dash reported through `FlowStateSync` (`State = "Dash"`), rate-limited to `GameConfig.DashReportMinInterval`. A dash during a chaser windup dodges the strike.
- **`CombatFeedback` kind `HareRage` (M12-18):** `Level` (1-4 = gates passed), `Cue` (text). Sent once per level and run when the carrier passes a gate.
- **Player attribute `HareCalmGates`** (server-set number, optional, default `0`): hook for pets and upgrades. The hares' rage starts that many gates later. `ThreatDirectorService` only reads it.
- **`ThreatDirectorService.IsTutorialRun(player, pos)`**: true while `IsInFTUE` and before the Bronze Gate. Only then does the chaser spare the egg. PvP protection still follows `IsInFTUE`. In a tutorial run the chaser follows close behind (M12-21) and pauses for `FTUEGuardGatePauseSeconds` when the run stops being one.
- **Tag `TrackHazardPoint` (M12-20):** invisible parts on clear road, attributes `Order`, `Biome`, `Slot` (7-10). `TrackHazardController` rolls a hazard on them for each egg run (`HazardConfig`). Do not place other obstacles or traps within about 40 studs of one.
- **`MovementController.ApplyHazardHit()`** (client): the only way a hazard slows the runner. It costs one flow tier and ignores hits during `HitImmunitySeconds`. Hazards are client-side only, so the server must not trust or reward them.
- **`MovementController.CleanMoved`** (client event, M20-01): fires `Jump`, `Slide`, `WallKick`, `Bounce`, `Hazard` or `Dodge` when an obstacle is beaten without a mistake, and `Hit` when the runner is hit. `CleanMoveHud` shows it. Client-side only: never pay rewards from it.
- **`MovementController.ReportHazardCleared()`** (client, M20-01): `TrackHazardController` calls it when a hazard was passed without a hit.
- **`CombatFeedback` kind `StrikeDodged` (M20-01):** no extra fields. Sent to the carrier when a dash dodged a hare's strike.
- **Tag `TrackBounce` (M20-01):** a pad on the track that throws the runner up along its `LookVector`; attribute `Rise` (studs).
- **Tag `TrackLettucePoint` (M20-01):** invisible part where `KapustochkaService` places a run-zone lettuce at server start; attribute `Golden` (boolean).
- **Folders `EscapeTrack/HighLine_<Biome>`, `HighLine_HarvestFinale` and `HighLine_MainRoad` (extra obstacles on the main road) (M20-01, M20-02):** owned by `tools/Builders/HighLineBuilder.luau`. `Run(track)` replaces them on the saved track without a rebuild, so do not edit them by hand.
- **Hares on stacked decks (M20-01):** a hare takes the deck closest to the carrier's height (`ThreatDirectorService.sampleLaneFloorY`). Leave at least 8 studs between two decks.
- **Player attribute `BestRunDistance` (M20-03):** longest run with an egg, studs from the start; saved in the profile. Written only by `PlotAndEconomyService.RecordBestRunDistance`, which `RunRecordService` calls.
- **`RunRecordController.GetTarget()`** (client, M20-03): the record this run tries to beat, or nil.
- **Folder attribute `ArchPass` (M20-03):** `tools/Builders/TrackArchPass.luau` has thinned the arches of this biome folder. New set pieces over the main road need at least 22 studs of clearance: the camera is 8 studs above the road and up to 17 in a jump.
- **Folder attribute `DeclutterPass` (M20-04):** `tools/Builders/TrackDeclutterPass.luau` has thinned the decorations of this biome folder. Do not put props on obstacles, on slide bars or on wall-run walls. Decorations of an upper route stay out of the two run cameras: 7-18 studs above the upper deck and up to 6 studs below its underside.
- **`CameraClearance`** (client, M20-03): fades parts named `SlideGate*`, `SlideBar*` and `SlideDown*` next to a `SlideGate` tag while the camera goes through the gate.
- **`GameConfig.AIGuardRage[n].MissStagger`:** seconds a hare stumbles after a dodged or missed strike.
- **Chaser throws:** only `ParkourEngine` applies `Impulse` from `TutorialEscape` and `ShieldBreak` with `FromGuard = true`. The server and other controllers must not write the velocity.
- **RemoteFunction:** `Pupu_RequestInitialState` (initial client hydration).

### 1.6 `EggHatched` Payload (`EggHatchedPayload`, `M18`)
Every sender uses `PlotAndEconomyService.FireEggHatched(player, pet, info)`, which reads the stored pet. Don't build this table anywhere else.

| Field | Meaning |
|---|---|
| `PetName`, `Uid` | The stored pet. `PetName` has all prefixes |
| `BaseName` | Name without gate, fuse, evolution and HUGE words. Exclusive pets keep a "Huge" that belongs to their name; SECRET pets have their full name |
| `Rarity` | Real rarity of the pet, always a key of `EggConfig.Order`. SECRET is only the flag `IsSecret`, never a rarity |
| `CashPerSec` | What the pet earns now, with level and the HUGE bonus |
| `IsNew` | No variant of this pet was collected before |
| `AutoEquipped` | The pet is in the equipped team |
| `IsHuge`, `IsSecret`, `Mutation` | Flags of the pet |
| `WeightKg`, `WeightLabel` | `nil` for HUGE and SECRET pets, whose weight roll says nothing about their size |
| `Source` | `Incubator` (egg opened on the plot), `Instant` (Exclusive Egg, Forever Pack egg), `Shop` (fixed pet, bought), `Reward` (fixed pet from the Heist Pass or a gift), `Fuse` (Fuse Machine) |
| `EggId` | Rarity key of the opened egg. `nil` when no egg from `EggConfig` was opened |
| `SlotIndex` | Incubator slot, only with `Source = "Incubator"` |
| `Chance` | `0..1`, the chance this pet had in that egg. For HUGE it is the chance of the base pet times the HUGE chance of that roll, for SECRET the chance of exactly that SECRET pet. `nil` when nothing was rolled or the chance is not known: show no odds then |
| `BatchId`, `BatchIndex`, `BatchSize` | Pets granted together share `BatchId`. A single pet is `1` of `1` |
| `SoldForOverflow`, `SellValue` | Always `false` and `0`: with a full bag (`GameConfig.MaxPetInventory`) the egg stays closed in its incubator |

---

## 2. Server-Internal Event Bus (`src/server/Services/GameEventBus.luau`, `Order = 2`)

Decouples DEV 1, DEV 2, and DEV 3 with zero circular `require` chains:

| Topic | Payload Signature | Emitter | Subscribers |
|---|---|---|---|
| `"HeistExtracted"` | `(player: Player, eggRarity: string, gateTier: number, remainingShields: number, activeEventId: string?)` | `ExtractionService` (DEV 1) | `PlotAndEconomyService` / `DailyQuestService` / `AchievementAndTitleService` (DEV 2), `SeasonPassService` / `AnalyticsTelemetryService` (DEV 3) |
| `"PlayerLevelUp"` | `(player: Player, newLevel: number, jumpPowerMultiplier: number)` | `PlayerLevelService` (M15-02) | `AchievementAndTitleService` reads the `PlayerLevel` attribute instead |
| `"DailyQuestClaimed"` | `(player: Player, questId: string)` | `DailyQuestService` | `PlayerLevelService` |
| `"EggStolen"` | `(thief: Player, victim: Player, eggRarity: string, distanceToGate: number, isClutch: boolean)` | `CombatAndStealService` (DEV 1) | `DailyQuestService` / `AchievementAndTitleService` (DEV 2), `SeasonPassService` / `AnalyticsTelemetryService` (DEV 3) |
| `"PetHatched"` | `(player: Player, petRecord: HatchedPetRecord)` | `PlotAndEconomyService` (DEV 2) | `SeasonPassService` / `AnalyticsTelemetryService` / `PetVisualBuilder` (DEV 3) |
| `"GlobalEventChanged"` | `(eventId: string?, endsAt: number)` | `GlobalEventScheduler` (DEV 3) | `LiveEventService` / `PlotAndEconomyService` (DEV 2), `ExtractionService` (DEV 1), `AnalyticsTelemetryService` (DEV 3) |
| `"StreakUpdated"` | `(player: Player, newStreak: number, isBounty: boolean)` | `HotStreakService` (M15 DEV 1) | HUD / Bounty visuals / Mastery / Analytics |
| `"StreakLost"` | `(player: Player, lostStreak: number, restoreTierKey: string, priceRobux: number, expiresAt: number)` | `HotStreakService` (M15 DEV 1) | Streak Restore UI / Analytics |
| `"StreakRestored"` | `(player: Player, restoredStreak: number)` | `HotStreakService` (M15 DEV 1) | Analytics / HUD |
| `"BountyClaimed"` | `(thief: Player, victim: Player, lostStreak: number, cashReward: number, xpReward: number)` | `HotStreakService` (M15 DEV 1) | `PlayerLevelService` / `MasteryService` (DEV 2), Analytics (DEV 3) |
| `"KapustochkaCollected"` | `(player: Player, isGolden: boolean, amount: number)` | `KapustochkaService` (M15 DEV 1) | `PlayerLevelService` / Kapustochka Overclock fuel inventory (DEV 2) |
| `"PerfectLaunch"` | `(player: Player, altitudeY: number)` | `BounceAndEggService` (M15 DEV 1) | `MasteryService` (`SkyJumper`) (DEV 2) |
| `"EndlessAltitudeRecord"` | `(player: Player, altitudeY: number, endlessTiers: number)` | `BounceAndEggService` (M15 DEV 1) | `AnalyticsTelemetryService` (DEV 3) |
| `"DanceOverdriveHit"` | `(player: Player, comboCount: number)` | `BounceAndEggService` (M15 DEV 1) | `PlayerLevelService` / `MasteryService` (`SkyJumper`) (DEV 2) |
| `"MasteryLevelUp"` | `(player: Player, masteryId: string, newLevel: number)` | `MasteryService` (M15-02) | `AchievementAndTitleService` (M15-06) |
| `"ActiveBuddyChanged"` | `(player: Player, petRecord: HatchedPetRecord?)` | `ActiveBuddyService` (M15 DEV 3) | `PetLevelService` / `KapustochkaService` |

### 2.1 Replicated Attributes (`[DEV 3]`)
| Attribute | On | Written by | Meaning |
|---|---|---|---|
| `GlobalEventId`, `GlobalEventEndsAt`, `GlobalEventLuckBonus`, `GlobalEventSponsor`, `NextGlobalEventId`, `NextGlobalEventAt` | `Workspace` | `GlobalEventScheduler` | The hourly or sponsored global event. HUD, boards and event visuals read these |
| `ServerLuckBoostUntil`, `ServerCashBoostUntil`, `ServerLuckSponsor`, `ServerCashSponsor` | `Workspace` | `ServerBoostService` (`M19-08`) | Active 15-minute stacking 2x Server Luck / 2x Server Cash end timestamps and separate per-boost sponsor names |
| `ActiveGlobalEventId`, `ActiveGlobalEventEndsAt` | `Workspace` | `GlobalEventScheduler`, `LiveEventService` | The event used for mutation rolls. A global event wins; when it ends the value goes back to a running 90 s lobby event |
| `PublicServerBonusesUnlocked`, `IsPrivateServer` | `Workspace` | `FriendBoostService` | `true` on public servers with 4+ players: +100% luck and the full 5x Mythic gate. Otherwise the Tier 5 portal pays Tier 4 values |
| `PaidRandomItemsRestricted`, `PaidRandomItemsChecked` | `Player` | `PolicyGateService` | `Restricted = true` (also while unknown) hides every random Robux item; `Checked = true` once Roblox policy lookup succeeds |
| `FlowDurationSeconds` | `Player` | `MasteryService` (M15-06) | How long Tachyon Flow lasts before it drops a tier: `GameConfig.FlowDecayTime` (3.2), or 3.4 from Escape Artist Lv 10. The client's `MovementController` reads it |
| `CinematicSilence` | `Player` (local, not replicated) | `EggGambleController` (M16-03) | `true` while the rarest reveals go silent. `PhonkAudioController` ducks the music |
| `SfxMuted` | `Player` (local, not replicated) | `PhonkAudioController` (M17-02) | `true` when sound effects are at 0. Check it before playing a sound |
| `PetSlots` | `Player` | `PlotAndEconomyService` | How many pets the player may equip right now: own slots, Index slots and the +4 pass. The Pets window reads this and does not count slots itself (`HubState.GetMaxPetSlots`) |
| `PurchasesUnavailable` | `Player` | `MonetizationProfileService` | `true` when the save did not load: nothing can be bought this session |
| `FriendBoostPercent`, `FriendBoostCount`, `BonusWheelSpins`, `PersonalLuckUntil`, `SeasonPassReadyCount`, `ForeverPackFreeReady`, `StarterPackOwned`, `TotalRobuxSpent`, `IsEventAdmin` | `Player` | DEV 3 services | HUD state only, never used as storage |

---

## 3. DataStore Keys & Persistence Schema (`src/shared/PupupomppuTypes.luau`)

All primary saves use `DataStoreService:UpdateAsync` with retry/backoff + `game:BindToClose` and `loadFailedPlayers` guard (never blind `SetAsync` overwriting failed loads!).

### 3.1 DataStore Names
- **Player Profiles:** `PlotAndEconomyService` (`PupupomppuProfile`, key `player_<UserId>`).
- **Ordered Leaderboards (`LobbyLeaderboardService`):** `Pupu_LB_Richest_v1`, `Pupu_LB_Altitude_v1`, `Pupu_LB_Supporters_v1` (automatic live-server fallback in Studio when API access is disabled).
- **Paid Events Not Run to the End (`GlobalEventScheduler`, `M19-05`):** `Pupu_SponsoredEvents_v1`, key `u_<UserId>`: `{ { Id, EventId, Seconds, BusyUntil } }`. Goes on when the buyer joins again.
- **Paid Server Boosts Not Run to the End (`ServerBoostService`, `M19-08`):** `Pupu_PaidBoosts_v1`, key `u_<UserId>`: `{ { Id, Kind, Seconds, BusyUntil } }`. Saves remaining minutes on server shutdown and resumes on buyer rejoin.
- **Gift Inbox (`GiftingService`):** `Pupupomppu_GiftInbox_v1`, key `User_<UserId>`: `{ [purchaseId]: { ProductKey, FromName, SentAt } }`. Works for offline recipients; claimed on join.
- **DevProduct Receipts:** Idempotent `ProcessedReceipts: { [string]: boolean }` stored inside player profile (`DevProductService`).

### 3.2 `HatchedPetRecord` (Backwards-Compatible)
- Core: `Uid: string`, `Name: string`, `Rarity: EggRarity`, `CashPerSec: number`
- Endgame optional fields (safe defaults if `nil`):
  - `GateMultiplier: number?` (`1.0 .. 5.0`)
  - `FuseTier: number?` (`0` Normal, `1` Golden `2.5x`, `2` Rainbow `5.0x`)
  - `WeightKg: number?` (`1.0 .. 115.0`, `40.1+` = TITANIC `3.0x`). `CashPerSec` already contains the weight multiplier, so change the weight only through `PetMutationConfig.GrowWeight`, which returns both new values
  - `Name` can carry prefixes (`HUGE`, gate tier, evolution). Read the pet's own name with `EggConfig.GetBasePetName(name)`; never cut prefixes by hand, because a pet's own name can begin with one of these words (`Huge Cyber Patrik`). A name from a save goes through `EggConfig.GetCurrentPetName(name)` first: `M18` renamed 51 pets (`PetRenames`)
  - `Mutation: string?` (`"Radioactive"` `3x` | `"PhonkOvercharged"` `5x` | `"VoidTouched"` `8x` | `"KapustochkaBlessed"` `12x`)
  - `IsHuge: boolean?` (dynamic `1.5x` best normal pet income)
  - `IsSecret: boolean?`
  - `Trait: string?` (`"MagnetCash"` | `"LuckyAura"` | `"FastHatch"` | `"HeatExtender"` | `"HeavyWeight"`)
  - `Locked: boolean?` (prevents accidental fusion)
- New pets get their `Uid` from `PlotAndEconomyService.NewPetUid(player)` and are stored with `AddPet`, which also equips them into a free slot and marks them as collected. Saved uids are never changed.
- `DiscoveredPetNames`: names of the Index are stored with and without prefixes. SECRET and exclusive pets are stored by full name only and do not count for the Index.

### 3.2.1 `EggRarity` Values (`M16-01`)
- `EggConfig.Order`, lowest to highest: the 9 original tiers, then `Stellar`, `Glacial`, `Toxic`, `Neon`, `Infernal`, `Abyssal`, `Chrono`, `Void`, `Divine`, `Patrik`. These names are saved in profiles: never rename them.
- Don't list rarities by hand. Compare with `EggConfig.IsAtLeast(rarity, "Epic")` or `EggConfig.GetRank(rarity)`.
- `EggConfig.GetPetChance(petName)` is the real hatch chance. `EggConfig.GetPetCashMultiplier(petName)` is the income multiplier of rare pets; hatches from an incubator use it (`M18`).
- No new remotes, tags or profile fields. New index milestones: `Index_90` and `Index_All`.

### 3.3 `PupupomppuProfile` Key Extension Fields
- `[DEV 1]`: `FTUECompleted: boolean?` (auto-migrated `true` for existing players with `>= 1` pet, `>= 2` extractions, or `Cash > 150` before the first extraction), `CurrentStreak: number?`, `BestStreak: number?` (whole numbers, kept on a rejoin since `M18`)
- `[M15 DEV 1]` Player Attributes: `CurrentStreak`, `BestStreak`, `IsBounty` (`>= 3`), `StreakWeightMutationMult` (`1.0..1.75`), `StreakXpMult` (`1.0..2.0`), `ActiveRunEndlessTiers`, `ActiveRunEndlessWeightMult` (`1.0..4.0`), `ActiveRunEndlessHugeSecretMult` (`1.0..4.0`; all three belong to the egg of that launch and are cleared when the player gets another egg), `CurrentTrackSegment` (`1..5`), `CurrentSegmentLabel` (`BRONZE..MYTHIC`). Reads `ActiveBuddyPetId` (18-stud Kapustochka magnet).
- `[M15 DEV 2]`: `PlayerLevel` (1-100), `PlayerXP`, `UnlockedIncubators` (3-6), `LegacyRebirthMigrated`, `KapustochkaNormal`, `KapustochkaGolden`, `Masteries`. Player attributes for UI: `PlayerLevel`, `PlayerXP`, `PlayerXPToNext` (0 at max). Small XP gains update only the attributes, not `ProfileSync`. Other services call `PlayerLevelService.GetLevel` and `GetLevelJumpBonus`; `AddXP(player, amount)` is server-only.
- `[DEV 2]`: `Rebirths` (frozen, only old saves have more than 0), `ClaimedIndexMilestones`, `RedeemedCodes`, `DailyQuestState`, `UnlockedTitles`, `EquippedTitle`
- `[DEV 3]`: `ProcessedReceipts`, `OwedServerItems` (`{ [productId]: count }`, `M19-08` paid boosts/events persisted in the same write as `ProcessedReceipts`), `ForeverPackStep`, `ForeverPackDayKey`, `SeasonPassXP`, `SeasonPassPremium`, `SeasonPassSeasonId`, `ClaimedFreeTiers`, `ClaimedPremiumTiers`, `LifetimeRobuxSpent`, `StarterPackClaimed`, `GiftedPasses`, `BonusWheelSpins`, `PendingGiftTargets` (`{ [giftProductId]: { UserId, Name } }`), `PersonalLuckUntil` (unix time)
- `M17-02`: `Settings: { [string]: boolean | number | string }?`, only values that differ from the default (`SettingsConfig`). A missing field means all defaults.
- `[M18]`: `HeistEggs: { { Rarity, Count, Data } }?`, heist eggs in the bag with what their run earned (`GateMultiplier`, `TierPrefix`, `RemainingShields`, `GateTier`, `BiomeName`, `ActiveEventId`, `StreakWeightMutationMult`, `EndlessWeightMult`, `EndlessHugeSecretMult`). `EggInventory` still counts **every** egg; an egg without an entry here is not from a heist. A save without this field turns its bagged eggs that the shop does not sell into heist eggs without data, which is the rule they were saved under. Change egg counts only through `PlotAndEconomyService`
- `[M18]`: `Incubators[slot]` holds the same data for the egg inside, plus `FromHeist`
- `[M18]`: `Incubators[slot].FastHatchApplied: boolean?`, the Fast Hatch pass has already shortened this egg. Set when the egg is placed with the pass or when the pass is confirmed later, so every egg gets the pass exactly once. A save without this field: not shortened yet
- `[M18]`: `EquippedPetUids` comes back from a rejoin exactly as the player picked it, open slots included. Only a new purchase or gift of `ExtraPetSlots` (`isNew` in `GamepassService.OnPassUnlocked`) fills open slots, and `trimEquippedPets` removes pets only after Roblox has answered for every pass. Until then the slots of the +4 pass that the saved team used stay usable, so swapping a pet or "Equip best" cannot shrink the team
- `[M18]`: `InstantHatchCredits: number?`, "Instant Hatch All" purchases that found nothing to finish. The next use is free
- `[M18]`: `reconcileProfile` builds a new profile on load and drops every field it does not copy. Add each new field there or in `MonetizationProfile.ReconcileInto`
- `[M18]`: after a failed load the profile in memory is a stand-in that is never saved. `PlotAndEconomyService.DidLoadFail(player)` tells the services; plot actions, purchases and wheel spins are refused

---

## 4. Workspace Tags, Collision Groups & World Coordinates

### 4.1 `CollectionService` Tags (`Remotes.Tags`)
`StationSign` (`M19-04`, attribute `Station`), `OneWayWall`, `BouncePad`, `LegTrainingPad`, `PlotTrainingPad`, `ChaserInterceptPad`, `WallRun`, `SlideGate`, `VaultBlock`, `BoostRamp`, `NoCampZone`, `ExtractionPortal`, `EggSpawnAnchor`, `Shop_Legs`, `Shop_Gear`, `Board_EggIndex`.

`[DEV 3]` plaza stations, built at runtime by `LobbyStationsService`: `RebirthPedestal`, `EnchantMachine`, `ForeverPackStand`, and `GlobalEventBoard` (event countdown panels). If an imported model with the matching GLB name exists in `ReplicatedStorage/Assets/Models` or `ServerStorage`, it replaces the part-built look. Since `M15-04` the prompt on `RebirthPedestal` opens `OverclockBreederUI` and the one on `EnchantMachine` opens `OverclockEnchantUI` (bound in `MonetizationDockController`); the tag names stay for compatibility.

**Shop booths (`M19-24`):** `ShopBoothService` builds `Workspace.World.Lobby.Shops.ShopBooth_<INDEX|RESTOCK|GEAR|LEGS>` when the server starts (attributes `ShopId`, `ThemeColor`; `ModelStreamingMode = Atomic`). The station tags `Board_EggIndex`, `RestockShopStation`, `Shop_Gear` and `Shop_Legs` sit on that Model, and the prompt is inside it. The name is written on its `SignMount`, which is also the `StationSign` part (texts and colours: `LobbyLayoutConfig.Boards`); the status pill hangs on `StatusMount`. Only `CollisionHull` and the big slabs inside it collide. Don't save booths or wooden stalls into the place: the server removes and rebuilds them. Client-only motion tags, read by `BoothVisualsController`: `VoxelHeroFloat`, `VoxelItemFloat`, `VoxelSlowSpin`, `VoxelWheelTurn` (on Models), `RestockClockHand` and `RainbowVoxelCore` (attribute `Phase`) on parts.

**Gift chest and prize wheel (`M19-25`):** `src/server/Booths/GiftChest` and `PrizeWheelStand` build the plaza stations `FreeRewardsChest` (tag `PlaytimeGiftChest`) and `DailySpinStand` from `LobbyPlazaUpgradeService`. Prompts keep their names (`PlaytimeChestPrompt`, `DailySpinPrompt`). Only the invisible `Hull` parts collide. The Model `Wheel` inside the stand turns on the client only; it does not show the result of a spin.

**Plot incubators and dance pads (`M19-26`):** `src/server/Booths/PlotIncubator` (`87` parts) and `PlotDancePad` (`188` parts) build every plot's `EggIncubator_1..3` and `PlotTrainingPad` in the `VoxelKit` booth style (run at server boot by `PlotVoxelService`, `Order = 13`, and used by `LobbyWorldBuilder`). Contracts stay identical: `EggIncubator_<slot>` keeps `Pedestal` (`IncubatorPrompt`) and `EggAnchor` (`TimerGui`); `PlotTrainingPad` keeps `DancePadTrigger` (tags `PlotTrainingPad` + `LegTrainingPad`, `DancePadSign`) and `DanceInnerRing`. Floating voxel egg finials and speaker music notes use `VoxelItemFloat` / `VoxelSlowSpin` (`BoothVisualsController`).

**East plaza voxel monuments (`M19-27`):** `src/server/Booths/StarterPackStand`, `ForeverPackVoxelStand` and `ServerBoostVoxelTotem` build `StarterPackPedestal`, `ForeverPackStand` and `ServerBoostTotem` from `LobbyPlazaUpgradeService`, facing the middle of the plaza (`Turn = 58 / 80 / 86`). `StarterPackPedestal` keeps direct child `ShowcaseAnchor` (`StarterPackPrompt`) for `LobbyConversionController`'s rotating 3D showcase egg; `ForeverPackStand` keeps `ForeverPackPrompt` and a client-spinning `FloatingInfinity` (`VoxelHeroFloat` + `VoxelSlowSpin`); `ServerBoostTotem` keeps `BoostTotemPrompt` plus direct children `TotemBase`, `ApexCrystal` and `ApexCrystalInner` for `LobbyConversionController`'s 60 FPS spin and 220-stud sky beam.

**Station prompts (`M15-05`):** a window that opens from a station's `ProximityPrompt` is bound with `StationPromptController.Bind(tag, open)`. Never look the prompt up when the tag arrives: with `StreamingEnabled` the station's Model reaches the client before its parts, so the prompt is not there yet. The same goes for any part inside a tagged Model.

### 4.2 `PhysicsService` Collision Groups (`Remotes.CollisionGroups`)
- `SafeZone`, `InRun`, `OneWayReturnWall`, `AIGuard`, `DroppedEgg`
- `SafeZone ↔ OneWayReturnWall = false`, `InRun ↔ OneWayReturnWall = true` (the world has no `OneWayWall` part since `M15-01`; the group and tag stay available)
- `InRun ↔ InRun = false`, `SafeZone ↔ SafeZone = false` (prevents narrow-beam body-blocking)

### 4.3 Locked World Coordinates (`GameConfig.WorldCoordinates`)
- **Safe Home Lobby:** `X = -260 .. +260`, `Z = 0 .. +240`, `BorderZ = 0`, `RunEntryZ = -2`, `8` plots (`56×56`, gap `16`, `PlotRowZ = 128`).
- **Launch Terrace (`BorderAndJumpZone`, `M15-01`):** `X = -150 .. +150`, `Z = -85 .. 0`, no wall at `BorderZ`. `BouncePad (0, -45)`, `ChaserInterceptPad (±76, -68)`. River canyon `Z = -125 .. -85`, floor `Y = -36`, not solid: a fall is caught at `VoidFallY`.
- **Sky Jump Column:** `SkyRingCenter = (0, 0, -45)`.
- **Egg heights (`M18`):** eggs have no `MinY` of their own. `SkyBiomeConfig.GetEggHeights(rarity)` returns `(sureY?, chanceY?)`, read from the biomes that the roll uses: from `sureY` every jump gives this egg or a better one, from `chanceY` it is the next egg up. Show these numbers to players, never typed ones. Mythic: sure from `1800`, chance from `1450`
- **Ring eggs (`EggSpawnAnchor`, `M18`):** there is no pickup remote. An egg is only taken by touching it during a jump that the server launched and that is up there by the server's clock (`SkyBiomeConfig.GetAscentAltitude`, the same curve the client flies). The jump keeps the better of its own egg and the ring's egg and brings it home with the normal apex claim
- **Sky Areas (`SkyBiomeConfig`, `M16-01`):** the space areas run from `Y = 3200` to `SkyBiomeConfig.EndlessStartY = 75000`. Height bonuses for endless flight start above `EndlessStartY`, not above `2600`.
- **9,000-Stud Hyper-Gauntlet (`M12-19`):** `DropInStart = (0, 95, -125)`, `DropInRampEnd = (0, 22, -213)`, `TRACK_LENGTH_STUDS = 9000`, `BIOME_LENGTH_STUDS = 900` (10 randomized biomes), `GATE_INTERVAL_STUDS = 1800` (5 Extraction Gates: Bronze `1800m` `1.0x`, Silver `3600m` `1.5x`, Gold `5400m` `2.25x +1R`, Diamond `7200m` `3.5x +1R`, Mythic `9000m` `5.0x +2R`), `WaypointCount = 408`, `MAX_SAFE_RUN_SPEED = 98`.

---

## 5. UI Assets & Asphalt Pipeline
- **Space Models (`SpaceModels.luau`, `M16-02`):** optional packs in `Shared/Assets/SpacePacks/<pack>`, with MeshParts named `<model>__<slot>`. `SpaceModelLooks.luau` is generated by `scripts/space_pack/write_looks.py`: don't edit it by hand. A missing mesh falls back to a part-built look.
- **HUD Modes (`HudMode`, `LobbyDock`, `RunActions`, `M16-04`):** HUD code never reads `InRunZone` itself. Use `HudMode.Observe` or `HudMode.CreateSlide` (`Lobby` / `Launch` / `Run`). Lobby buttons are added with `LobbyDock.AddTile`, run buttons with `RunActions`. During a run the top centre belongs to the gate bar and the chaser mirror.
- **Reveal Odds (`M16-03`):** `SkyLaunchApproved` sends `BaseRarity`, `UpgradeRarity` and `UpgradeChance`, and the client shows the odds from them. When an egg is certain, send `BaseRarity = RewardRarity` and `UpgradeChance = 0`, otherwise the player sees false odds.
- **UI Kit (`M17-01`) & Live Prices (`M19-07`):** build new UI from `UiKit` (buttons, cards, bars, switches, sliders), `WindowKit.Create` (a window with optional tabs), `Toasts.Show`, `News` or `Error` (a message), and `LivePrice` (cached `MarketplaceService:GetProductInfoAsync` prices, regional pricing, live savings %, and live-server `"COMING SOON"` when an ID is still `0`). Put `UiKit.List` in every `UiKit.Scroll`: without a list the engine ignores the padding and the scroll bar covers the right edge. Fonts come from `CartoonUiTheme.Fonts`, colours from `CartoonUiTheme.Tones`. `LobbyShopAndPlotUI.OpenTab(tab)` opens a lobby page and `WindowKit.CloseAll()` closes every window.
- **Gamepad (`M17-06`):** `RunActions.PadButtons` is the only list of run buttons (Dash X, Slide B, Bat R2, Trap L2); the HUD, the input (`InputContext` `RunPad`, on only while `HudMode` is `Run`) and the Controls list read it. In the lobby X belongs to `ProximityPrompt`s and the dance pad. Y belongs to the steal card, which can appear anywhere: give a second `ProximityPrompt` R1, never Y. Draw a button with `UiKit.PadKey(parent, keyCode, size)`: it shows the connected pad's own picture and hides itself without a gamepad.
- **News and windows (`M17-01`):** `Toasts.News` (what happens to others) never covers a window: the latest one waits until the last window closes, 30 s at most. A window that is not made with `WindowKit` calls `WindowKit.SetPlayerListHidden` when it opens and closes. `WindowKit.ObserveAnyOpen(callback)` tells when any window is open. `Toasts.KeepBelow(bottom)` moves lobby messages under another card at the top (the steal card uses it); call it with `nil` when the card goes.
- **Patrik's card (`PatrikMemeEvent`, `M17-05`):** the card already shows `Quote`, so never send the same words as a toast. Put a reward the player must not miss in `Fallback` too: it becomes a toast when the card stays away (setting off, or a run).
- **Settings (`M17-02`):** read with `SettingsController.Get(id)` or `Observe(id, callback)`. Ask `AllowsFlashes()` before a full-screen flash, `AllowsShake()` before a camera shake and `AllowsSpeedEffects()` before speed lines or a wider view.
- **Icon Sheets (`M17-01`):** `scripts/ui_icons/make_icons.py` draws the sheets in `assets/raw/ui/icons_*.png`, and `CartoonUiTheme` has their asset ids and the name of every cell. Use `Theme.CreateIcon(parent, name, ...)`. `Theme.TintIcon` colours the cells of `icons_tint.png` (sneaker, music).
- **Active Cartoon UI Assets:** Centralized in `src/client/UI/CartoonUiTheme.luau` (`CartoonUiTheme.Assets`). New UIs MUST reference `CartoonUiTheme.Assets` instead of scattering raw `rbxassetid://` strings.
- **Asphalt Cloud Sync (`asphalt.toml`):** Local `assets/raw/` files can be synced to Roblox Open Cloud once `creator.id` is set in `asphalt.toml` and `ASPHALT_API_KEY` is exported in the local shell (`asphalt sync`). Never commit API keys to Git.
