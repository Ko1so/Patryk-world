# Egg flow map (Pupupomppu)

Scope: branch `feat/m18-egg-hatch-overhaul`, read from source only. Nothing was run in Studio, no lint, no build, no playtest.
Paths are relative to the repo root. `S:` = `src/server/Services/`, `C:` = `src/client/Controllers/`, `U:` = `src/client/UI/`, `Sh:` = `src/shared/`.
Part counts are hand counts from the builder source. Mesh and triangle counts were read from the GLB files. Name rules were checked with a small Python copy of the Luau rules run over all 124 pets.
Anything not proven from source is marked **UNVERIFIED**.

## 0. What matters most

1. **Drop-in is possible, but only behind the two builders.** All 3D eggs come from `EggModelFactory.BuildEggModel` (11 call sites, 9 files). All 3D pets come from `PetVisualBuilder.Build` (3 call sites, 3 files). Keep the return shapes in section 4 and every place keeps working.
2. **Eggs have two different fronts.** Part-built eggs have their face on **+Z**. The space egg meshes face **-Z** and are not turned. Every egg viewport looks from +Z, so uploaded space eggs would show their back in the hatch screen and shop banner.
3. **Pets hatched through a portal gate get a double space in their name** (`"Silver  Cloud Bunny"`). The base pet is then not found: no odds, no index match on that name, and space pets lose their mesh and colours. Checked for all 124 pets: 124 of 124 fail.
4. **Overclock's top tier uses the prefix `"Cosmic "`, which the pet builder does not know.** Space pets lose their mesh at the highest tier.
5. **A shop tab with the egg banner rebuilds all 19 eggs (about 521 parts and 93 SpecialMeshes) on every profile sync.** For players with auto-collect that is once per second. It also keeps running, hidden, after a hatch.
6. **The incubator egg is already destroyed on the server when the hatch message arrives.** A hatch in the world needs its own copy of the egg.
7. The hatch screen has no sound, no reduced motion, no skip during the egg phase, and does not use `HudMode`.

## 1. Where eggs and pets come from

### 1.1 Eggs that go to an incubator or the bag

All of these end in `PlotAndEconomyService.AddEggToInventory` (`S:PlotAndEconomyService.luau:2405`). It fills open incubators first (`FromHeist = false`, `:2432`), the rest becomes a count in `profile.EggInventory` (`:2443`).

| Source | Client request | Server code | Eggs |
|---|---|---|---|
| Cash shop (Index tab) | `RequestBuyEgg(rarity)` `U:LobbyShopAndPlotUI.luau:1992` | `handleBuyEgg` `S:PlotAndEconomyService.luau:1764-1790` | Common 150, Rare 650, Festive 1400. Others blocked by `IsShopPurchasable` |
| Restock shop (5 min cycle) | `RequestBuyRestockItem` | `S:RestockShopService.luau:196`; config `Sh:Config/RestockShopConfig.luau:133,148,164` | Common, Rare, Festive (cheaper) |
| Daily wheel | wheel spin | `S:DailyWheelService.luau:122` | Rare, Epic, Legendary jackpot (`Sh:Data/DailyRewards.luau:212-258`) |
| Playtime gifts | `RequestClaimPlaytimeGift` | `S:PlaytimeGiftService.luau:173` | Common, Rare, Festive, Brainrot, Creator |
| Promo codes | redeem | `S:PromoCodeService.luau:189` | Rare or Festive (`:47`, `:65`) |
| Admin event egg | admin action | `S:GlobalEventScheduler.luau:309-315` | Festive, for everyone (`Sh:Config/GlobalEventConfig.luau:51`) |
| Robux packs, Forever Pack, gifts, Heist Pass | product receipt or claim | `RewardGrantService.Grant`, kind `Egg`, `S:RewardGrantService.luau:201-202` | Starter Pack: Brainrot + Festive. Exclusive Egg Pack: Creator + Brainrot. Mega bundle: Cosmic + Mythic + Creator (`Sh:Config/RewardConfig.luau:148-182`). Forever steps 2 and 4: Festive, Brainrot |

### 1.2 Pets that skip the egg

`RewardGrantService.Grant` (`S:RewardGrantService.luau:176`) kinds `Pet` and `InstantHatch` put the pet straight into the profile and fire `EggHatched` once per pet (`addPet`, `:78-97`).

| Source | Code | Result |
|---|---|---|
| Exclusive Egg x1 / x3 / x10 (Robux) | `registerExclusiveEggs` `S:DevProductService.luau:327-350` | `RollExclusivePetId` per egg. **No egg exists**; the hatch screen shows the normal egg of the pet's rarity |
| Exclusive direct bundles | `registerRewardProducts` `S:DevProductService.luau:290-325` | Fixed exclusive pet |
| Forever Pack | `S:ForeverPackService.luau:82,128`; `Sh:Config/ForeverPackConfig.luau` steps 2, 4, 6, 8 | Step 6 Creator pet with a sure mutation, step 8 Mythic pet with 3 % HUGE; exclusive pets where random items are not allowed |
| Gifts | `S:GiftingService.luau:165,174` | Same reward lists, on the receiving player |
| Heist Pass | `S:SeasonPassService.luau:74`; tiers in `Sh:Config/SeasonPassConfig.luau` | Courier Hare, Lockpick Bunny, Getaway Patrik, Huge Cyber Patrik |

`InstantHatchAll` (Robux) only sets `FinishesAt = now` (`S:DevProductService.luau:276-287`). The player still presses E.

### 1.3 Space jump to extraction

1. `RequestBounceLaunch` -> `SkyBiomeConfig.RollRewardRarity` (`Sh:Config/SkyBiomeConfig.luau:514`, called at `S:BounceAndEggService.luau:1312`). One roll walks up `GetRewardLadder`.
2. `SkyLaunchApproved` with `SkyLaunchApprovedPayload` (`Sh:PupupomppuTypes.luau:349-369`, fired at `S:BounceAndEggService.luau:1381`): LaunchId, StartPos, ColumnCenter, TargetApexY, Duration, TimingLabel, TimingMultiplier, JumpPower, BiomeName, Stage, **RewardRarity**, LuckyUpgrade, **BaseRarity**, UpgradeRarity, **UpgradeChance**, Endless fields.
3. `C:SkyBiomeController.luau:1557` listens and drives `EggGambleController.Begin / EnterBiome / ReachApex`.
4. `RequestClaimApexEgg` -> `AssignCarriedEgg` (`S:BounceAndEggService.luau:979` -> `:672`). `CarriedEggSync` goes to `C:HeistJuiceController.luau:712`; `SkyDropApproved` to `C:SkyBiomeController.luau:1612` and `src/client/ParkourEngine/MovementController.luau:1444`.
5. The other way to get an egg is a sky-ring egg: touch -> `TryPickupSkyEgg` (`:835`, assigns at `:898`), or a steal (`S:CombatAndStealService.luau:284`).
6. Portal -> `ExtractionService.TryExtract` (`S:ExtractionService.luau:197`) -> `DepositExtractedEgg` (`S:PlotAndEconomyService.luau:1319`). First open incubator with heist data (`:1344-1360`), otherwise only a bag count (`:1362-1364`) and **the heist data is lost**.
7. `ExtractionCelebration` (`S:ExtractionService.luau:397-410`): Success, Rarity, BaseRarity, PlacedInIncubator, HeatSeconds, PortalTier, PortalLabel, QualityMultiplier, TierPrefix, AccentColor, CurrentStreak, IsBounty. The type `ExtractionResultPayload` (`Sh:PupupomppuTypes.luau:303`) only lists five fields, so it is out of date. Only listener: a text banner in `U:LobbyShopAndPlotUI.luau:2776`.

### 1.4 Hatching at the incubator

- Triggers: ProximityPrompt `IncubatorPrompt` on `EggIncubator_N/Pedestal` (`S:PlotAndEconomyService.luau:1847-1852`), remote `RequestClaimIncubator(slot)` (`:1915`, sent from the Home tab `U:LobbyShopAndPlotUI.luau:2068`), remote `RequestPlaceEggInIncubator` (`:1905`, sent at `U:LobbyShopAndPlotUI.luau:2087`).
- `InteractIncubator` (`:1404`) order: checks, weight, mutation, huge/secret (`:1473-1475`), `PickPetName` (`:1477`), name with prefix (`:1478-1484`), discovered flags (`:1486-1489`), cash (`:1491-1509`), record and auto-equip or cash if the bag is full (`:1511-1541`), clear the slot (`:1543-1552`), profile sync, **world visuals (egg destroyed)**, plots sync (`:1554-1557`), `PetHatched` event and server banners (`:1559-1603`), **then** `EggHatched` (`:1606-1621`).
- The slot index is not sent to the client.
- Hatch times: Common 18 s up to Cosmic 210 s, Stellar 230 s up to Patrik 600 s (`Sh:Config/EggConfig.luau:38-256`, `Sh:Config/SpaceEggConfig.luau:106-662`). The tutorial's first hatch is 3 s.

### 1.5 After the hatch

- Record type `HatchedPetRecord` (`Sh:PupupomppuTypes.luau:123`). Limits: 96 pets, 4 to 12 equip slots, 3 incubators, 8 plots (`Sh:Config/GameConfig.luau:128-142`). A gamepass adds 4 slots.
- `ProfileSync` (whole profile) -> shop UI and `U:OverclockLabKit.luau:129`. `PlotsSync` (all plots, equipped pets) -> meadow `C:PlotPetMeadowController.luau:428`.
- `GameEventBus "PetHatched"` -> quests, achievements, analytics, mastery, level, pass, tutorial.
- Equip: `RequestToggleEquipPet(uid)`, `RequestEquipBestPets`. Buddy: `SetActiveBuddy` -> `ActiveBuddySyncEvent` (`Sh:Net/Remotes.luau:112`) with `ActiveBuddyVisualPayload` (`Sh:PupupomppuTypes.luau:403-413`).
- Tutorial: the first pet ends the tutorial (`S:FTUEService.luau:309`), so its message can appear at the same time as the hatch screen.

## 2. `EggHatchedPayload` against what is sent

Type: `Sh:PupupomppuTypes.luau:311-325`. Remote: `Remotes.EventNames.EggHatched` = `Pupu_EggHatched` (`Sh:Net/Remotes.luau:17`). Only listener: `U:EggHatchOverlayController.luau:1105`.

| Field | Type | Incubator `S:PlotAndEconomyService.luau:1607` | Rewards `S:RewardGrantService.luau:83` | Fuse `S:PetFuseService.luau:228` |
|---|---|---|---|---|
| PetName | string | yes, with prefixes | yes, `HUGE ` possible | `Golden ` / `Prismatic ` + base |
| Rarity | EggRarity | rarity of the egg | rarity of the pet or reward egg | rarity of the three pets |
| CashPerSec | number | yes | yes | yes |
| IsNew | boolean | base **and** full name unseen | full name unseen | prefixed name unseen |
| AutoEquipped | boolean | real | **always false**, but the pet may be equipped shortly after (`:63-76`) | **always true**, even if "equip best" did not pick it |
| SoldForOverflow, SellValue | boolean, number | real | false, 0 | false, 0 |
| WeightKg | number? | yes | yes | best of the three |
| WeightLabel | string? | yes | **missing** | yes |
| Mutation | string? | yes | yes | yes |
| IsHuge, IsSecret | boolean? | yes (secret is always also huge) | from the record | false, false |

- The client checks only PetName and Rarity, and drops `WeightLabel` (`U:EggHatchOverlayController.luau:1112-1127`).
- Missing for a new hatch show: pet `Uid`, `Level`, `EvolutionTier` / `FuseTier`, **source** (incubator, reward, fuse), **slot index**, and a group size for x3 / x10. A x10 purchase arrives as ten separate messages.
- Overclock does not send `EggHatched`. It uses `OverclockBreedResult` (`U:OverclockBreederUI.luau:179`).
- An egg that waited in the bag is renamed and gets more cash **after** the hatch message (`stepPetUpgradeWatcher`, `S:ExtractionService.luau:151-191`). The hatch screen then shows the old name and cash.

## 3. Names, secret and exclusive pets

### 3.1 Prefixes

| Prefix | Written by | Meaning |
|---|---|---|
| `HUGE ` | hatch `S:PlotAndEconomyService.luau:1483`, rewards | Huge pet |
| `Huge ` | exclusive pets' own names | Part of the real name |
| `Silver `, `Golden `, `Diamond `, `Prismatic ` | portal gates 2 to 5, `Sh:Config/GameConfig.luau:197,210,223,236` and `tools/Builders/EscapeTrackWorldBuilder.luau:444-486,5288` | Gate finish |
| `Golden `, `Prismatic ` | fuse `S:PetFuseService.luau:187` | Fuse tier |
| `Golden `, `Prismatic `, `Dark Matter `, `Cosmic ` | Overclock `Sh:Config/OverclockConfig.luau:41-71` | Evolution tier |
| `Rainbow ` | nobody writes it today; still read | Old name for Prismatic |

`Prismatic Hare` is a real Mythic pet, and the only real egg pet name that starts with a prefix word.

Two readers with different rules:

- `EggConfig.GetBasePetName` (`Sh:Config/EggConfig.luau:465-479`): strips prefixes in a loop until a known name is left. Used for rarity, odds, cash, index, fuse and Overclock.
- `detectTierPrefix` (`Sh:Utils/PetVisualBuilder.luau:169-187`): strips one HUGE and one tier word. It does not know `"Cosmic "` alone and does not protect `Prismatic Hare`.

Result over all 124 pets:

| Case | Example | `GetBasePetName` wrong | `detectTierPrefix` wrong |
|---|---|---|---|
| Plain or HUGE | `HUGE Cloud Bunny` | 0 | 1 (`Prismatic Hare` is drawn as a pink neon "Hare") |
| **Hatch from gate 2 to 5** | `Silver  Cloud Bunny` (two spaces) | **124** | **124** |
| Bag egg, renamed later | `Diamond Cloud Bunny` | 0 | 0 |
| Fuse, clean pet | `Golden Cloud Bunny` | 0 | 0 |
| Fuse or Overclock of a gate pet | `Golden  Cloud Bunny` | 124 | 124 |
| Overclock Dark Matter | `Dark Matter Cloud Bunny` | 0 | 0 |
| **Overclock top tier** | `Cosmic Cloud Bunny` | 0 | **124** |

Why two spaces: gate values already end in a space, the portal passes them on unchanged (`S:ExtractionService.luau:233-234`), and the hatch adds one more (`S:PlotAndEconomyService.luau:1478-1480`).
Effects: `GetPetChance` is nil, so a 1 in 500 pet gets no "1 IN X" and no drama. `SpaceEggConfig.GetPet` is nil, so the space mesh and colours are not used. Bunny recolours still work, because they search for a word inside the name.
Saved profiles already hold such names, so a fix needs to clean names on load as well. A load step for this does not exist in the part of `reconcileProfile` that was read (`:280-305`).

### 3.2 Secret pets (4)

`Sh:Config/PetMutationConfig.luau:181-186`, roll at `:343-379`. Only from heist eggs of Epic or higher. Chance 0.08 % base, 0.5 % cap. Rarity = the egg's rarity. 4x cash. Always also `IsHuge`, so 3.5x size. They have no egg odds and are not in the index.

| Name | Today: bunny with body / belly |
|---|---|
| Secret Golden Patrik | gold metal 255,206,52 / 255,244,196 |
| Secret Kapustochka Emperor | green 96,214,84 / 255,214,72 |
| Secret Phonk Sovereign | purple 104,30,214 / 255,62,196 |
| Secret Void Bunny | black 24,14,44 / 255,64,212 |

### 3.3 Exclusive pets (9)

`Sh:Config/RewardConfig.luau:43-110`, odds `:115-121`. All are bunny recolours with the accessories of their rarity.

| Name | Source | Rarity | Cash/s | Kg | Odds | Body / belly |
|---|---|---|---|---|---|---|
| Neon Phonk Patrik | Exclusive Egg | Legendary | 450 | 6 | 50 % | 150,44,255 / 38,255,236 |
| Kapustochka Knight | Exclusive Egg | Creator | 750 | 14 | 30 % | 84,176,74 / 206,214,226 |
| Deadpan Patrik | Exclusive Egg, Forever 8 | Mythic | 1300 | 26 | 14 % | 148,104,70 / 236,214,184 |
| Void Cabbage Hare | Exclusive Egg | Cosmic | 2400 | 38 | 5 % | 46,18,62 / 96,226,108 |
| Huge Kapustochka Emperor | Exclusive Egg | Cosmic, huge | 5200 | 100 | 1 % | 96,214,84 / 255,214,72 |
| Heist Courier Hare | Pass, Forever 2 | Epic | 90 | 4 | - | 196,148,92 / 64,126,226 |
| Lockpick Bunny | Pass, Forever 4 | Legendary | 260 | 8 | - | 58,62,74 / 255,206,62 |
| Getaway Patrik | Pass, Forever 6 | Creator | 620 | 16 | - | 150,98,60 / 236,60,60 |
| Huge Cyber Patrik | Pass tier 30 | Mythic, huge | 4200 | 100 | - | 34,40,58 / 0,235,255 |

So a full set of pet models is **124 + 13 = 137 names**. Secret Kapustochka Emperor and Huge Kapustochka Emperor look the same today.

Rarity accessories on the bunny: Epic visor; Legendary shades and crown; Mythic adds a halo; Creator headset, play badge, ring light; Cosmic and space belt, crown, halo; Festive hats or antlers; Brainrot pixel shades, cubes and one item.

### 3.4 Base names per egg

Part-built eggs: Common (6), Rare (6), Festive (9), Epic (6), Brainrot (10), Legendary (6), Creator (9), Mythic (6), Cosmic (6) = 64. Names in `Sh:Config/EggConfig.luau`.

Space eggs, six pets each (three models, each with a rare recolour on the same model):

| Rarity | Egg | Pets [model] | Rare pets |
|---|---|---|---|
| Stellar | Sugar Comet Egg | Gummy Bear [gummy_bear], Donut Snail [donut_snail], Cupcake Cat [cupcake_cat] | Galaxy Gummy Bear, Triple Choco Snail, Birthday Cupcake Cat |
| Glacial | Ice Ring Egg | Frost Penguin [frost_penguin], Ice Seal [ice_seal], Snow Yeti [snow_yeti] | Emperor Penguin, Aurora Seal, Abominable Yeti |
| Toxic | Toxic Ooze Egg | Slime Blob [slime_blob], Mutant Frog [mutant_frog], Acid Axolotl [acid_axolotl] | Nuclear Slime, Radioactive Frog, Plasma Axolotl |
| Neon | Arcade Egg | Pixel Robot [pixel_robot], Disco Dog [disco_dog], Arcade Dino [arcade_dino] | Glitch Robot, Phonk DJ Dog, Final Boss Dino |
| Infernal | Dragon Forge Egg | Baby Dragon [baby_dragon], Magma Golem [magma_golem], Phoenix Chick [phoenix_chick] | Blue Flame Dragon, Obsidian Golem, Immortal Phoenix |
| Abyssal | Kraken Pearl Egg | Baby Kraken [baby_kraken], Space Whale [space_whale], Angler Fish [angler_fish] | Royal Kraken, Galaxy Whale, Abyss Angler |
| Chrono | Time Rift Egg | Clockwork Owl [clockwork_owl], Gear Turtle [gear_turtle], Hourglass Fox [hourglass_fox] | Midnight Owl, Quantum Turtle, Timeless Fox |
| Void | Event Horizon Egg | Void Cat [void_cat], Shadow Serpent [shadow_serpent], Eclipse Moth [eclipse_moth] | Singularity Cat, Antimatter Serpent, Supernova Moth |
| Divine | Halo Egg | Star Unicorn [star_unicorn], Cherub Lamb [cherub_lamb], Sun Lion [sun_lion] | Nightmare Unicorn, Archangel Lamb, Eternal Lion |
| Patrik | Golden Patrik Egg | Kapustochka Titan [cabbage_titan], Sofa Patrik [sofa_patrik], Patrik Emperor [patrik_emperor] | Void Kapustochka Titan, Galaxy Sofa Patrik, The First Patrik |

## 4. The two builders: contracts to keep

### 4.1 `EggModelFactory.BuildEggModel(rarity, options?) -> BuiltEgg` (`Sh:Utils/EggModelFactory.luau:987`)

- Options (`:24-32`): `Scale, CFrame, Anchored, AllowTouch, IsCarried, IncludeGlow, Name`.
- Returns (`:39-43`): `Model`, `Core`, `SubParts = {{Part, Offset}}`.
- `Core` is an invisible Part, 2.5 x 3.25 x 2.5 x Scale, PrimaryPart, first entry in `SubParts` with identity offset. Only Core may have touch.
- The origin is the egg's **centre**. Offsets are already scaled.
- Attributes: `Rarity` on Model and Core. When carried: `IsCarriedEggVisual` on Model, Core and **every** part, and Core is named `CarriedEggVisual`.
- Not anchored: one WeldConstraint per part, Core to part.
- The rarity decides the look through a fixed if/elseif (`:1041-1061`). Unknown rarity -> Common.
- Space eggs: `SpaceModels.Copy` (`:949-983`), moved down by 1.65, **not turned**. If a mesh is missing: the Cosmic egg, recoloured.

| Egg | Visible parts (SpecialMeshes) | Egg | Visible parts (SpecialMeshes) |
|---|---|---|---|
| Common | 17 (17) | Festive | 30 (6) |
| Rare | 27 (2) | Brainrot | 17 (2) |
| Epic | 18 (4) | Creator | 21 (2) |
| Legendary | 31 (2) | Cosmic | 28 (5) |
| Mythic | 33 (3) | Each space egg (fallback) | 28 (5) |

All 19 together: 502 visible parts + 19 Cores = 521 parts, 93 SpecialMeshes.

### 4.2 `PetVisualBuilder.Build(parent, petName, rarity, options?) -> BuiltPetModel` (`Sh:Utils/PetVisualBuilder.luau:469`)

- Options: `ModelName, ScaleOverride, YShift, WeightKg, IsHuge, EvolutionTier, Level`.
- Returns (`:33-44`): `Model, Body, Head, Parts = {{Part, Offset, EarSide?}}, SavedLooks = {{Part, Color, Material}}, AccentColor, TierColor?, Scale, IsCosmicPrismatic?, PrismaticParts?`.
- The origin is on the **ground** (y = 0). Front is **-Z**. PrimaryPart = Body. All parts anchored, no collision, query, touch or shadow.
- Other functions: `StepPrismaticColor`, `GetPreviewScale`, `GetRarityPalette`, `GetWeightScale`, `GetPetScale`, `HasAura`, `GetAuraColor`, `BuildMutationAura`.
- Natural scale = rarity scale (1.0 Common to 1.85 Patrik) x weight scale (1.0 to 2.4). Huge = 3.5 fixed.
- Bunny part counts: 15 Common/Rare, 16 Epic, 17 Legendary, 18 Mythic/Cosmic/space fallback, 18-19 Festive, 21 Brainrot, 23 Creator. Dark Matter adds a ParticleEmitter and PointLight. CosmicPrismatic adds 2 shards and an emitter. Level 99 adds 5 crown parts, placed from the Head offset (`:211-233`). An aura adds 7 or 9 parts, an emitter and a light.
- Space mesh path `buildSpacePet` (`:368-430`): one part per material slot, plus an invisible `Head` part that only carries the name tag. **No `EarSide` parts**, so nothing on the pet moves by itself.

### 4.3 `SpaceModels.Copy` (`Sh:Utils/SpaceModels.luau:78-113`)

- Looks for `Shared/Assets/SpacePacks/<pack>/**/<model>__<slot>` MeshParts. One missing slot -> the whole model falls back.
- Overwrites Color and Material on every slot. Slot names decide the material: `glow` Neon, `glass` Glass, `metal` Metal, others SmoothPlastic. It does nothing with textures, so a textured model would be tinted by the slot colour.
- `src/shared/Assets` does not exist in the repo. `ReplicatedStorage.Shared` is a plain `$path` node without `$ignoreUnknownInstances` (`default.project.json`), so an Assets folder that exists only in Studio should be expected to be removed by a Rojo sync (**UNVERIFIED** in this project).

Size of the finished space models: eggs 4-6 meshes, 2,164 to 9,852 triangles, ten eggs together 67,492. Pets 3-7 meshes, 2,240 to 13,610 triangles (average 7,121). No textures in any of them.

## 5. Every egg consumer (11 sites, 9 files)

"Visible side" = the side of the egg the viewer sees. Part-built eggs need +Z, mesh eggs need -Z.

| # | Place, file:line | Scale and options | Uses | Moves by | Visible side | How often |
|---|---|---|---|---|---|---|
| 1 | Starter Pack pedestal `C:LobbyConversionController.luau:66` | 1.55 | Model, SubParts | `Part.CFrame` per part, every frame (`:185`) | spins | New egg every 4.5 s for the whole session: Brainrot, Creator, Festive, Cosmic |
| 2 | Daily wheel icon `U:DailyWheelView.luau:466` | 0.98, yaw 18 deg, ViewportFrame FOV 36 from (0, 0.4, 6.4) | Model | static | **+Z** | One per egg sector when the wheel is built (Rare, Epic, Legendary) |
| 3 | Hero egg, space show `U:EggGambleStage.luau:264` | built at 1, then `Model:ScaleTo` (1.25 climb, 1.75 reveal, 0.8 grab) | Model, PrimaryPart | `Model:PivotTo` every frame (`:276-288`) | spins | New egg at start, every biome, every climb step, reveal |
| 4 | Carousel, space show `U:EggGambleStage.luau:328` | 1.15 | SubParts, Model | one `BulkMoveTo` (`:337-363`) | **+Z** (local +Z points out to the camera) | 10 eggs per launch, one per frame |
| 5 | Hatch screen `U:EggHatchOverlayController.luau:249` | 1.12, camera on +Z | Model, SubParts | `Part.CFrame` per part | **+Z** | One per single hatch; queued hatches build it and throw it away in the same call |
| 6 | Planet egg, level 9+ `U:EggSpectacleStage.luau:238` | 15 | SubParts, each part's Transparency | `BulkMoveTo` | **-Z at first**, turns slowly (`:394-400`) | Once per level 9+ reveal |
| 7 | Shop banner `U:LobbyShopAndPlotUI.luau:490` | 0.86, or 0.78 featured; yaw 18 deg; 19 ViewportFrames, FOV 36 | Model | static | **+Z** | All 19 eggs on each rebuild of the Robux, Legs and Index tabs (`:585`, `:918`, `:1877`) |
| 8 | Carried egg `S:BounceAndEggService.luau:546` | Mythic 0.84, Legendary/Epic 0.80, all others 0.76 (also Cosmic and space); not anchored, carried, glow | **Core** (weld, 2 attachments, Beam), Model | physics weld to the torso, 1.55 in front | -Z points away from the player; +Z faces the chest | Every pickup or steal. Replicated |
| 9 | Sky-ring egg `S:BounceAndEggService.luau:781` | Mythic 1.75, Legendary 1.45, Epic 1.3, others 1.15; height 3.2 x scale over the anchor; touch, glow | **Core** (`Touched`, attributes EggId, Rarity), Model | static | depends on the anchor | One per anchor, again after each respawn. Replicated |
| 10 | Dropped egg `S:CombatAndStealService.luau:215` | 1.05, touch, glow | **Core** (`Touched`, attribute, billboard), Model | static | world axes | Every drop. Replicated |
| 11 | Incubator `S:PlotAndEconomyService.luau:973` | 0.88 at `EggAnchor`, glow, name `DisplayEggModel` | Model, attribute `Rarity` | static | depends on the plot's direction | Only when the rarity in the slot changes; up to 24 eggs on the server. Replicated |

Details that can break with new models:

- **#3**: the silhouette is a black `Highlight` named `Silhouette`, a child of the Model (`:300-320`). It works on MeshParts too. `ScaleTo` touches every part, so fewer parts is faster.
- **#5**: three glowing crack parts sit at z = 1.38 to 1.46 (`:276-290`) and assume the core egg's shape. The space eggs are 2.8 to 5 studs deep, so at scale 1.12 the cracks would sit inside most of them.
- **#5 and #7 frame a fixed height.** Calculated, not rendered: the hatch camera shows about 2.9 studs above centre at the end of the wobble. `egg_patrik` (4.91 tall) reaches 3.65 and would be cut off. In the banner it reaches 2.54, and 2.28 is visible. Pets have `GetPreviewScale` for this; eggs have nothing.
- **#8, #9, #10**: `CollisionService.ConfigureEggPart` (`S:CollisionService.luau:118-133`) runs over all parts. The hitbox is Core, not the look, so a bigger mesh keeps the same pickup size.
- **#8**: `CollisionService.applyGroupToPart` (`:80-92`) recognises carried parts by the attribute `IsCarriedEggVisual`. A new part without it could get the player's collision group.
- **#11**: the server compares the attribute `Rarity` on a Model with the exact name `DisplayEggModel` (`:963-973`). It checks at least once per second per player.
- **Space eggs with a wide shape**: `egg_divine` is 5.89 wide, `egg_void` 5.22 x 4.97. The incubator dome was built for a 2.4 x 3.0 anchor (`tools/Builders/LobbyWorldBuilder.luau:764-776`). Fit inside the glass: **UNVERIFIED**.

Banner cost (#7): `ProfileSync` rebuilds the open tab (`U:LobbyShopAndPlotUI.luau:2641-2650`). Players with auto-collect get a `ProfileSync` every second (`S:PlotAndEconomyService.luau:2057-2074`), so their open Robux, Legs or Index tab creates 521 parts per second. The hatch screen hides the window by setting `Visible = false` on it (`U:EggHatchOverlayController.luau:656-670`), but `isModalOpen` stays true, so the hidden tab keeps rebuilding and the next click on the same tile only "closes" it.

## 6. Every pet consumer (3 sites, 3 files)

| | Meadow `C:PlotPetMeadowController.luau` | Buddy `C:ActiveBuddyController.luau` | Hatch screen `U:EggHatchOverlayController.luau` |
|---|---|---|---|
| Build | `:117` with WeightKg, IsHuge, EvolutionTier, Level | `:103` with ScaleOverride, WeightKg, IsHuge, EvolutionTier, Level | `:297` with ScaleOverride, YShift -1.65. **No EvolutionTier or Level** |
| Scale | natural, up to 4.4, Huge 3.5 | natural x 0.62, between 0.58 and 1.75 (`:99-100`) | `GetPreviewScale`, x 1.28 if huge |
| Parts | Part, Offset, **EarSide** (ear wave) | Part, Offset | Part, Offset |
| Body | parent of `PetSparkles` | - | - |
| Head | parent of `PetTag` (8 GUI objects, `StudsOffset` 2.65 x scale) | - | - |
| SavedLooks | - | - | **yes**, silhouette by recolouring (`:321-342`) |
| TierColor, AccentColor | tag and sparkle colour | - | accent from `GetRarityPalette` |
| PrismaticParts | `:379` | `:165` | not animated |
| Aura | `:285`, separate folder `PetAuras` | `:117` | `:306`, inside the pet model |
| Moves by | one `BulkMoveTo` per frame for all pets | one `BulkMoveTo` per frame for all buddies | `Part.CFrame` per part |
| Assumes | feet on y = 0, front -Z, hop pitch 10 deg around the feet | any origin; sits 3.2 right, 2.2 up, 2.4 back | feet 1.65 under the centre, turned 180 deg to face the camera |
| How often | one per equipped pet on **all 8 plots**, rebuilt when name, weight, mutation, tier, level or cash changes | one per player with a buddy, rebuilt on each sync | one per hatch |

- The meadow sets `IsFlexPet` and `FlexAccentColor` on the Model. `C:HighlightBudgetManager.luau:177-220` finds them through the exact path `Plot_N/PetEnclosure/PlotRoamingPetsModel/*`.
- `src/client/Performance/ZoneVisibilityController.luau:33-60` turns off all ParticleEmitters and Beams under the plots during a run. New effects there are covered as long as they are one of those two classes.
- Meadow worst case is 8 plots x 12 slots = 96 pets, about 1,500 to 2,200 parts today. With the current space meshes: about 96 x 7,121 = **684,000 triangles**, with no distance limit in the controller. Every level-up rebuilds that pet for every player.
- Silhouette and gate finishes only work through Color and Material. A textured MeshPart keeps its texture in both.

## 7. Places that show an egg or pet without the builders

| Place | file:line | What it shows |
|---|---|---|
| Pets tab, Overclock and Enchant windows | `U:LobbyShopAndPlotUI.luau:1468+`, `U:OverclockLabKit.luau:200+` | Text cards only |
| Index tab | `U:LobbyShopAndPlotUI.luau:1876-2013` | Banner + one text card per egg. **Pets have no picture** |
| Home tab | `:2015-2096` | Text per incubator, rebuilt every second |
| Pets tile, wheel pet icon | `U:LobbyShopAndPlotUI.luau:2148,2519`, `U:DailyWheelView.luau:108` | One flat bunny icon `Theme.Assets.PetBunny` |
| Exclusive shop | `U:ExclusiveShopView.luau:19,95,124` | Text and odds, no 3D |
| Odds window | `U:PurchaseDisclosureView.luau`, data `Sh:Config/PaidOddsConfig.luau` | Text |
| Forever Pack, Heist Pass, gifts, playtime gifts | `U:ForeverPackView`, `SeasonPassView`, `GiftingView`, `PlaytimeGiftView` | Text labels |
| Run HUD egg chip | `U:FlowParkourHudView.luau:219-300,396` | Egg name, shields, flow |
| Carrier billboard and arm pose | `C:HeistJuiceController.luau:135-150,511-585` | Name over the carrier |
| Fuse machine | `S:PetFuseService.luau:249-265` | World prompts; result = banner + hatch screen |
| Restock stand | `S:LobbyStationsService.luau:283-294` | Three plain balls named `StockEgg` |
| Sky landmarks | `U:SkyAscentStage.luau:102`, `U:EggSpectacleStage.luau:206,364` | `SpaceModels.Copy("area_*")`, no eggs or pets |
| World decoration | `tools/Builders/LaunchTerraceBuilder.luau:954-1138` (EggRocket), `EscapeTrackWorldBuilder.luau:3121`, `TrackDetailKit.luau:274` (DinoEgg) | Parts built in Studio, not linked to the egg data |

**Older boss/parkour game, separate and not to be mixed in:** `S:PetEggSpawnService.luau` spawns four world eggs (Meadow, Neon, Cosmic, GoldenKapustochka; `Sh:Data/PetEggs.luau`), remote `PetEggHatched` from the *Registry*, shown by `U:PetEggHatchView.luau` through `C:BossClientController.luau:1417`, extra particles in `C:ParticleVfxController.luau:713`. Its seven pets use `U:PetModelFactory.luau` through `C:PetVisualController.luau:182`.

## 8. Client systems a hatch show must work with

### 8.1 Module loading (`src/client/init.client.luau`)

- Scans only `Controllers, ParkourEngine, AI, Performance, UI` and only direct ModuleScript children. **`src/client/Hatch/` is not scanned.**
- Outside `Controllers`, a module without `Init` and `Start` is skipped, but it has been required.
- Sorted by `Order` (default 100), then name. All `Init`, then all `Start`, one after another, **without pcall**: one error stops every later controller, and a `Start` that waits delays the rest.
- `Cleanup` is never called by the loader.
- Orders nearby: CameraEngine 52, shop UI 54, EggGamble 56, SkyBiome 57, Meadow 59, HeistJuice 60, HeistHud 61, **EggHatchOverlay 62**, LobbyConversion 63, FTUE 65, HighlightBudget 66, ActiveBuddy 67, PhonkAudio 69.

### 8.2 Screen layers (`DisplayOrder`)

HUD 8-16, space show 15-19, meme banner 26, wheel 28, **hatch 30**, Overclock 33, Enchant 34, streak popup 45. Purchase windows set theirs through `U:MonetizationUi.luau:221`.

### 8.3 `HudMode` (`U:HudMode.luau`)

`Get()` -> `Lobby | Launch | Run`; `IsInTutorial()`; `SetLaunching(bool)`; `Observe(callback) -> stop`; `GetScale(screenSize)`; `CreateSlide(object, hiddenOffset, isAllowed, startWanted?) -> {SetWanted, SetHome, Destroy}`; `KeepGuiInLobby(guiName)`.
`SetLaunching` is one boolean with one user, `EggGambleController` (`:518`, `:1036`). There is no hatch mode and no counter for two users. EggGamble also hides eight ScreenGuis by name (`:175-184`).

### 8.4 `CameraEngine` (`src/client/ParkourEngine/CameraEngine.luau`)

- `TriggerShake(intensity 0.1-2.5, duration 0.08-0.8)`, `TriggerFovPunch(bonus -12..18, duration 0.1-1)`, `SetFollowLook(look?)`, `SetTelemetry(...)`.
- Runs at `Camera + 5` and writes `FieldOfView` every frame, limited to 70-96 (`:134-136`). In the lobby the base is 70, so **zooming in below 70 does nothing**, and a negative punch has no effect.
- `CameraType` is never changed anywhere in `src/client`. The space show runs at `Camera + 3` and blends `camera.CFrame` by weight (`C:EggGambleController.luau:810-868`), so the player can never get stuck. Copy that pattern.
- The hatch screen shakes the world camera (`:409`, `:572`), behind a nearly dark backdrop.

### 8.5 `CartoonUiTheme`

`Assets` (StudTile, StripeTile, SunburstRays, ShopCart, IndexBook, Sneaker, CashStack, StarWheel, PetBunny, RobuxTag, HomeHouse, MusicDance, GearBat, TapHand), `Palette`, `AddCorner`, `AddBorderStroke`, `AddTextOutline`, `AddGradient`, `AddButtonBounce`, `AddStudSurface`, `StyleStudButton`, `CreateDarkModal`, `CreateStudHeader`, `CreateStudToggle` (`U:CartoonUiTheme.luau:12-321`). Font: FredokaOne.

### 8.6 Sound

- Pattern: create each Sound once in SoundService, then change `PlaybackSpeed`, set `TimePosition = 0`, `Play()` (`C:EggGambleController.luau:217-224`).
- Ids in use: `rbxasset://sounds/volume_slider.ogg` (tick), `action_jump.mp3` (pop), `impact_explosion_03.mp3` (boom), `rbxassetid://9119713951` (bass).
- **Mute rule is not the same everywhere.** EggGamble, ChaserScare, AIGuard and TrackHazard check `MusicMuted`. The wheel checks `SfxMuted` (`U:DailyWheelView.luau:200`). HeistJuice checks both (`:448-449`). The attributes are set in `C:PhonkAudioController.luau:175-177`: "music off" sets only `MusicMuted`; "muted" sets both. For sound effects `SfxMuted` is the correct one.
- Music pause: set the LocalPlayer attribute `CinematicSilence` to true. It is on/off, no fade (`C:PhonkAudioController.luau:164-173`). EggGamble clears it on reveal and on finish.
- The hatch screen plays **no sound**.

### 8.7 Hatch screen today (`U:EggHatchOverlayController.luau`)

Phases: EggPopIn 0.34 s, EggWobble 1.78 s, SilhouetteHold 0.5-2.5 s, SpinReveal 0.68 s, Showcase (closes after 5.2 s, or 1.8 s if more are waiting). Queue of 24; further hatches are dropped from the show, not from the inventory. Queued hatches skip the egg. Drama 0-1 = odds digits / 4, at least 0.45 with a mutation, at least 0.85 if huge, secret or over 40 kg (`:153-163`). `PlayPreview(payload)` (`:1092`) plays it without the server; nothing calls it. Hatches can be closed only after the reveal.

### 8.8 Tests and tools

No automated tests and no Luau runner in the repo. Available: `scripts/check.ps1` / `check.sh` (selene, stylua, rojo sourcemap, luau-lsp), `scripts/validate_glb.py`, `scripts/finish_in_blender.py`, `scripts/space_pack/` (makes the space models and `SpaceModelLooks.luau`), `tools/BuildWorld.luau`, `src/server/Worlds/TestLabBuilder.luau`, `EggHatchOverlayController.PlayPreview`. The remote is documented in `docs/CONTRACTS.md:21`.

## 9. Bugs found on the way

| Bug | Evidence | Effect |
|---|---|---|
| Double space in gate names | section 3.1 | No odds, no drama, wrong look, broken fuse names |
| `"Cosmic "` unknown to the pet builder | `Sh:Utils/PetVisualBuilder.luau:171` against `Sh:Config/OverclockConfig.luau:71` | Top Overclock tier loses the space mesh |
| `Prismatic Hare` read as a tier | `Sh:Utils/PetVisualBuilder.luau:175` | Always drawn neon pink |
| Deposit ignores four heist values it is sent | `S:ExtractionService.luau:316-319` against `S:PlotAndEconomyService.luau:1308-1316` | Streak and Endless bonuses do nothing for the hatch |
| `BiomeName` never sent | same place | The 18 % radioactive chance never applies (`Sh:Config/PetMutationConfig.luau:335`) |
| Bag eggs of Epic or higher count as heist eggs | `S:PlotAndEconomyService.luau:1652` | A paid egg from the bag can roll secret or huge, the same egg placed directly cannot |
| Banner keeps rebuilding after a hatch | section 5 | Frame drops, worst with auto-collect |
| White glow disc is not in the colour list | `U:EggHatchOverlayController.luau:895-897` | Disc never gets the rarity colour |

## 10. Safe integration points for `src/client/Hatch/`

**Entry point**
1. Keep `EggHatchOverlayController` (Order 62, folder UI) as the only listener of `EggHatched`, with its queue and `PlayPreview`. It should become thin and call the new system. Two listeners would show every pet twice.
2. Put the new system in `src/client/Hatch/` as plain helpers without `Init`/`Start`, required by that controller. No loader change is needed. If a module there needs its own lifecycle, add `"Hatch"` to `SCAN_FOLDERS`; helpers without `Init`/`Start` are then skipped.
3. Never wait inside `Start`, and wrap the show in `pcall` with a fallback that closes the screen. Otherwise one error can stop the client from loading.

**Models**
4. Put new meshes behind the two builders and keep the return shapes in section 4. Every visible part must be in `SubParts` / `Parts`, or it stays behind when the model moves. `Head` must exist for the name tag, `Core` must stay an invisible touch box, `PrimaryPart` must be set.
5. Fix the front in **one** place: turn mesh eggs 180 degrees inside `buildSpaceEgg` so +Z is the front of every egg, and turn the planet egg (`U:EggSpectacleStage.luau:394-400`) to match.
6. Add the egg's size to the result (for example `BuiltEgg.Size`) and frame the camera by it. Place cracks from the size too, not at a fixed 1.4.
7. For the pet to move (blink, breathe, wave), the mesh must be split into parts with their own offsets, like `EarSide` today. One solid mesh can only hop and turn.
8. If models get textures, the silhouette, gate finishes and rare recolours need a second way to recolour (they only change Color and Material). A Highlight works for the silhouette in the world; its use inside a ViewportFrame is **UNVERIFIED**.
9. Set a triangle budget for the meadow before pets become meshes everywhere, or build far pets with fewer parts.

**World and camera**
10. For a hatch at the incubator, build a client copy from `BuildEggModel(rarity)` at `Plot_N/EggIncubator_S/EggAnchor`. The server egg is already gone. The client needs the **slot index** in the payload.
11. Move the camera at `Camera + 3` or `+ 4` with a blend weight and never change `CameraType`. FOV below 70 needs a new `CameraEngine` function; otherwise it is overwritten.
12. End the show when the player enters the run, dies or leaves (`InRunZone`, `CharacterRemoving`), and always clear `CinematicSilence`.

**Data**
13. Add only optional payload fields: `Uid`, `Source`, `SlotIndex`, `EvolutionTier`, `Level`, `BatchIndex`, `BatchSize`. Update all three senders and `docs/CONTRACTS.md` together.
14. Read names through `EggConfig.GetBasePetName` everywhere, after the double space and the saved names are fixed. Do this before the new models, or gate pets will show the wrong model.

**HUD, sound, access**
15. Add a hatch mode to `HudMode`, or make `SetLaunching` count its users. Do not call `SetLaunching(false)` from the hatch while the space show may be running.
16. Play sound effects when `SfxMuted` is not true. Respect `GuiService.ReducedMotionEnabled`. Allow skipping from the start.
17. Close the shop through `LobbyShopAndPlotUI` instead of hiding its frames, so its tab stops rebuilding. It needs a public close function; only `OpenTab` exists today (`U:LobbyShopAndPlotUI.luau:2626`).
18. Leave `PetEggHatched`, `PetEggHatchView` and `PetModelFactory` alone. They belong to the older game.

**Suggested order:** names (14) -> facing and size (5, 6) -> new meshes (4) -> hatch show (1-3, 10-13, 15-17).

## 11. Not verified

- Nothing was seen running: no Studio, no screenshots, no frame times.
- Which side of the incubator and sky-ring eggs faces the player in the real place.
- Whether the place in Studio matches the builder scripts in `tools/Builders` (portal values, anchors, domes).
- Whether Rojo removes a Studio-only `Assets` folder in this project.
- Whether wide space eggs fit in the incubator dome.
- Cut-off heights in section 5 are calculated from camera numbers.
- How many saved profiles already contain double-space names.
