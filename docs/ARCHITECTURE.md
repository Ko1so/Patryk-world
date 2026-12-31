# Tekninen arkkitehtuuri — Parkour, PvP & Boss Rush (3 kaistan rinnakkainen malli)

Tämä dokumentti määrittelee **konfliktivapaan 3 kehittäjän / 3 Antigravity-agentin arkkitehtuurin** uuden `docs/ROADMAP.md`-suunnitelman mukaisesti. Kaikki `.luau`-tiedostot noudattavat `--!strict`-tilaa, `.agents/rules/luau-strict.md`- ja `.agents/rules/roblox-security-perf.md`-sääntöjä sekä `AGENTS.md`:n laatuporttia (`./scripts/check.ps1`).

---

## 1. Kolmen työkaistan tiedostokartta (nolla tiedostopäällekkäisyyttä)

Perusperiaate: **Vaihe 0 (`S0-01`)** lukitsee yhteiset tyypit, konfiguraation, datataulukot, keskitetyn Remote-/Tag-rekisterin sekä server- ja client-auto-loaderit kerran aluksi. Sen jälkeen **kukaan ei koske** `init.server.luau`-, `init.client.luau`- tai toisen kaistan kansioihin — jokainen kaista omistaa omat moduulinsa.

```text
src/
├── shared/                                  → ReplicatedStorage.Shared
│   ├── Types.luau                           # [S0-01 Vaihe 0] Kaikki jaetut tyypit (State, Profile, Gear, Boss, Payloads)
│   ├── Config.luau                          # [S0-01 Vaihe 0] Yhteiset vakiot (UseJumpPower=false, BaseWalkSpeed, BaseJumpHeight, Limits)
│   ├── Remotes/
│   │   └── Registry.luau                    # [S0-01 Vaihe 0] RemoteNames, CollectionTags, Limits, CreateAllRemotes/WaitForEvent
│   ├── Data/                                # [S0-01 Vaihe 0] Lukitut perusdatataulukot (A & B laajentavat W2-tasapainotuksella)
│   │   ├── Worlds.luau                      # World1, World2, BossRushArena
│   │   ├── Shoes.luau                       # Kengät (WalkSpeed, JumpHeight, DoubleJump / AirDash)
│   │   ├── Weapons.luau                     # Aseet (BossDamage, FireRate, Knockback, Range)
│   │   ├── Pets.luau                        # Petit (CoinMultiplier, BossDps, SpeedBonus, Rarity)
│   │   ├── Gadgets.luau                     # 6 PvP/Parkour-gadgettia (TurboBoost, BananaPeel, Shockwave, Shield, CoinMagnet, SmokeBomb)
│   │   └── Bosses.luau                      # World1Dragon, World2Mecha (HP, vaiheet, hyökkäykset, loottitaulukot)
│   └── Config/
│       └── UIConfig.luau                    # [Kaista B] Väripaletti, fontit, mobiiliskaalaus, SFX-ID:t
├── server/                                  → ServerScriptService.Server
│   ├── init.server.luau                     # [S0-01 Vaihe 0 — AUTO-LOADER, ei kosketa ominaisuustehtävissä]
│   ├── Services/                            # [Kaista A — AUTO-LOADATUT Server-palvelut]
│   │   ├── PlayerDataService.luau           # Order 10: DataStore retry/backoff, dirty-flag, Studio-fallback, leaderstats, ProfileUpdated
│   │   ├── RateLimitGuard.luau              # Order 15: Keskitetty os.clock()-rate-limit & payload-turvakaide
│   │   ├── PlayerStateManager.luau          # Order 25: Lobby | Parkour | BossFight | BossRush tilasiirtymät & teleportit
│   │   ├── StatService.luau                 # Order 28: (Base + ShoeBonus + PetBonus) * ActiveBuffMultiplier, UseJumpPower=false
│   │   ├── ParkourService.luau              # Order 30: Checkpoint, KillBrick, SpeedPad, BouncePad, Coin, WorldPortal, MovingPlatform (BulkMoveTo), Speedrun PB
│   │   ├── CombatAndGadgetService.luau      # Order 35: PvP-osumat, anti-stunlock, ApplyDisruption, ItemBox & kaikki 6 gadgettia
│   │   ├── BossService.luau                 # Order 40: Pelaajakohtaiset boss-instanssit (HP, DPS, loot, W2-avaus) & Boss Rush Mode
│   │   └── ShopService.luau                 # Order 42: Kenkien/Aseiden/Petien osto, boss-dropit, equip/unequip, EquippedGearSync
│   └── Worlds/                              # [Kaista C — AUTO-LOADATUT Luau-kenttägeneraattorit (tai Studio Team Create)]
│       ├── LobbyBuilder.luau                # Order 20: Workspace.Lobby (Spawn, Portaalit, Kenkä/Ase/Pet-kioskit, BossRushPortal)
│       ├── World1ParkourBuilder.luau        # Order 21: Workspace.Worlds.World1 parkour-osuus (Checkpoint, KillBrick, SpeedPad, BouncePad, Coin, ItemBox, BossTrigger)
│       ├── World1BossTrackBuilder.luau      # Order 22: World 1 silmukoituva boss-rata (BossLoopStart/End + saumaton portti World 2:een)
│       ├── World2Builder.luau               # Order 23: Workspace.Worlds.World2 (MovingPlatforms, kenkäoikoreitit, W2 boss-rata) + BossRushArena
│       └── LightingPresetService.luau       # Order 24: Yhtenäinen stylized Lighting/Atmosphere/Sky
└── client/                                  → StarterPlayer.StarterPlayerScripts.Client
    ├── init.client.luau                     # [S0-01 Vaihe 0 — AUTO-LOADER, ei kosketa ominaisuustehtävissä]
    ├── Controllers/                         # [Kaista B — AUTO-LOADATUT Client-kontrollerit]
    │   ├── StateController.luau             # Order 10: Read-only profiili & pelitila, Subscribe(), Toast-kanava, MockState-kytkin
    │   ├── HudController.luau               # Order 45: Kolikot, gadget-slotti, speedrun-ajastin, Auto/Free Aim -kytkin, Lobby-nappi
    │   ├── MovementController.luau          # Order 50: ApplyDisruption (AssemblyLinearVelocity), banaaniliukastuminen, Double Jump / Air Dash
    │   ├── WeaponAndAimController.luau      # Order 52: Auto-Aim/Lock-On (oletus) + PC Free Aim, ampuminen, VFX, gadget E-näppäin
    │   ├── BossClientController.luau        # Order 55: Paikallinen boss-renderöinti (W1 Lohikäärme & W2 Mecha), hyökkäyskuviot, Boss HP, silmukointi
    │   ├── ShopInventoryController.luau     # Order 58: 3-välilehtinen varustevalikko (Kengät, Aseet, Petit) + kioskien ProximityPromptit
    │   ├── PetVisualController.luau         # Order 60: EquippedGearSync + RenderStepped CFrame-lerp + visuaalinen apulaukaus bossiin
    │   ├── BossRushController.luau          # Order 62: Boss Rush -valikko, aaltolaskuri, loottikerroin, palkintoruutu
    │   └── FeedbackController.luau          # Order 65: Dynaaminen turbo-FOV, äänet, VfxPool, mobiilin UIScale & kosketusnapit
    └── UI/                                  # [Kaista B — View- & apumoduulit, ei auto-loadata]
        ├── ToastView.luau
        ├── VfxPool.luau
        ├── ShopInventoryView.luau
        ├── BossHudView.luau
        ├── BossRushView.luau
        └── PetModelFactory.luau

assets/                                      # [Kaista C — Sculta & Blender 3D-putki]
├── sculta/
│   ├── item_box.sculta
│   ├── banana_peel.sculta
│   ├── starter_weapon.sculta
│   ├── starter_shoes.sculta
│   ├── world1_dragon_boss.sculta
│   └── world2_mecha_boss.sculta
└── models/
    ├── item_box.glb
    ├── banana_peel.glb
    ├── starter_weapon.glb
    ├── starter_shoes.glb
    ├── world1_dragon_boss.glb
    └── world2_mecha_boss.glb
```

---

## 2. Auto-loader-elinkaarisopimus (`S0-01`)

Jokainen server-palvelu (`src/server/Services/*.luau`), maailmageneraattori (`src/server/Worlds/*.luau`) ja client-kontrolleri (`src/client/Controllers/*.luau`) vie yhtenäisen elinkaarirajapinnan:

```luau
export type ModuleLifecycle = {
	Order: number?,                      -- Käynnistysjärjestys (oletus 100, pienempi ensin)
	Init: (() -> ())?,                   -- Kutsutaan synkronisesti kaikille ennen Startia
	Start: (() -> ())?,                  -- Kutsutaan kun kaikki moduulit on alustettu
	OnPlayerAdded: ((Player) -> ())?,    -- Vain serveri: kutsutaan uusille + jo paikalla oleville pelaajille
	OnPlayerRemoving: ((Player) -> ())?, -- Vain serveri: kutsutaan pelaajan poistuessa
	OnShutdown: (() -> ())?,             -- Vain serveri: kutsutaan game:BindToClose-vaiheessa
}
```

---

## 3. Jaetut tietotyypit (`src/shared/Types.luau`) & Fysiikkasopimus

- **Yhtenäinen hyppyfysiikka:** `StatService` asettaa aina `Humanoid.UseJumpPower = false` ja ohjaa korkeutta `Humanoid.JumpHeight`-ominaisuudella.
- **Keskitetty stat-kaava:**
  - `WalkSpeed = (BaseWalkSpeed + Shoe.WalkSpeedBonus + PetSpeedBonus) * ActiveSpeedBuffMultiplier`
  - `JumpHeight = (BaseJumpHeight + Shoe.JumpHeightBonus) * ActiveJumpBuffMultiplier`
- **Keskeiset tyypit:**
  - `PlayerGameState`: `"Lobby" | "Parkour" | "BossFight" | "BossRush"`
  - `ShoeAbility`: `"None" | "DoubleJump" | "DoubleJumpAirDash"`
  - `GadgetId`: `"TurboBoost" | "BananaPeel" | "Shockwave" | "Shield" | "CoinMagnet" | "SmokeBomb"`
  - `DisruptionKind`: `"Knockback" | "BananaSlip" | "Slow" | "Shockwave" | "SmokeBlind"`
  - `PlayerProfile`:
    ```luau
    export type PlayerProfile = {
        SchemaVersion: number,
        Coins: number,
        UnlockedWorlds: { [string]: boolean },
        DefeatedBosses: { [string]: number }, -- BossId -> kaatokerrat
        BestTimes: { [string]: number },      -- WorldId -> Speedrun PB (sekuntia)
        BestBossRushWave: number,
        OwnedShoes: { [string]: boolean },
        EquippedShoe: string,
        OwnedWeapons: { [string]: boolean },
        EquippedWeapon: string,
        OwnedPets: { PetInstance },
    }
    ```

---

## 4. RemoteEvent-sopimukset (`src/shared/Remotes/Registry.luau`) — Zero Trust

Kaikki Client → Server -pyynnöt validoidaan serverillä (`typeof`, äärelliset numerot, allowlistatut ID:t, `os.clock()` cooldownit, etäisyys- ja tilatarkistukset).

| RemoteEvent | Suunta | Payload | Serverin validointi |
|---|---|---|---|
| `RequestTeleport` | C → S | `{ Destination: "Lobby" \| "World1" \| "World2" }` | Allowlist, maailmalukko `UnlockedWorlds[dest] == true`, cooldown `0.75 s`. `Lobby` aina sallittu mistä tahansa tilasta. |
| `RequestFireWeapon` | C → S | `{ TargetType: "Player" \| "Boss", TargetUserId: number?, AimOrigin: Vector3?, AimDirection: Vector3? }` | Aseen tulinopeus-cooldown (`Weapons.luau`), tilatarkistus (`Parkour` PvP:lle, `BossFight`/`BossRush` bossille), etäisyysraja, anti-stunlock PvP:ssä. |
| `RequestUseGadget` | C → S | `{}` | Tarkistaa että pelaajalla on aktiivinen gadget-slotti, poistaa slotin, suorittaa gadgetin serverillä (buffi, banaani-ansa, shockwave, kilpi, magneetti, savupommi). |
| `RequestCollectCoin` | C → S | `{ NodeId: string }` | `Coin`-tagattu kohde löytyy, pelaajan etäisyys ≤ `18` stud, node ei cooldownilla tälle pelaajalle. |
| `RequestBossHitPlayer` | C → S | `{ AttackKind: string }` | Vain `BossFight`/`BossRush`-tilassa, invulnerability-ikkuna (`0.8 s`), vähentää pelaajan boss-sydämiä/HP:tä; 0 HP palauttaa boss-radan alkuun. |
| `RequestBuyGear` | C → S | `{ Category: "Shoe" \| "Weapon" \| "Pet", ItemId: string }` | Allowlist `Data/*`, hinta aina serveriltä, `Coins >= cost`, ei jo omistettu (kengät/aseet). |
| `RequestEquipGear` | C → S | `{ Category: "Shoe" \| "Weapon" \| "Pet", ItemIdOrInstanceId: string, Equip: boolean }` | Omistajuus, peteillä max `3` varustettuna, päivittää `StatService` + lähettää `EquippedGearSync`. |
| `RequestStartBossRush` | C → S | `{ Mode: "Gauntlet" \| "Single", BossId: string? }` | Vaatii vähintään 1 kaadetun bossin (ja `Single`-tilassa kyseisen bossin avauksen), siirtää `BossRush`-tilaan. |
| `ProfileUpdated` | S → C | `PlayerProfile` | Auktoritatiivinen profiilipäivitys `StateController`:lle. |
| `StateChanged` | S → C | `{ State: PlayerGameState, WorldId: string, ActiveGadget: GadgetId?, RunStartTime: number? }` | Päivittää HUDin, ajastimen, gadget-slotin ja sallitut kontrollit. |
| `ApplyDisruption` | S → C | `{ Kind: DisruptionKind, Impulse: Vector3, Duration: number }` | `MovementController` toteuttaa sulavan `AssemblyLinearVelocity`-tönäisyn, liukastumisen tai hidastuksen. |
| `BossStateSync` | S → C | `{ Active: boolean, BossId: string?, Hp: number, MaxHp: number, Phase: number, Seed: number, PlayerHearts: number, Wave: number?, LootMultiplier: number? }` | Ohjaa `BossClientController`:n paikallista bossia, HP-palkkia ja aaltotietoja. |
| `EquippedGearSync` | S → C | `{ [number]: { ShoeId: string, WeaponId: string, PetIds: { string } } }` | Synkronoi muiden pelaajien näkyvät petit ja varusteet. |
| `ToastNotification` | S → C | `{ Kind: "Info" \| "Reward" \| "Unlock" \| "Error", Text: string }` | Palautetekstit HUD:iin ja `FeedbackController`:lle. |

---

## 5. Workspace- & `CollectionService`-sopimus

Kenttärakentaminen (`src/server/Worlds/*` tai Studio Team Create) pysyy täysin irti pelilogiikasta näiden tagien ja atribuuttien avulla:

- **Hierarkia:**
  - `Workspace.Lobby` (`SpawnLocation`, `ShoeShop`, `WeaponShop`, `PetShop`, `World1Portal`, `World2Portal`, `BossRushPortal`)
  - `Workspace.Worlds.World1` (`Spawn`, `Parkour/...`, `BossTrack/BossTrigger`, `BossLoopStart`, `BossLoopEnd`, `World2Gate`)
  - `Workspace.Worlds.World2` (`Spawn`, `Parkour/...`, `BossTrack/BossTrigger`, `BossLoopStart`, `BossLoopEnd`)
  - `Workspace.BossRushArena` (`Spawn`, `BossLoopStart`, `BossLoopEnd`)
- **Tagit (`Registry.CollectionTags`) & pakolliset atribuutit:**
  - `Checkpoint` → `WorldId: string`, `CheckpointIndex: number`
  - `KillBrick` → (palauttaa viimeiselle checkpointille tai nykyisen alueen Spawniin)
  - `SpeedPad` → `Multiplier: number` (oletus `1.5`), `Duration: number` (oletus `2.0`)
  - `BouncePad` → `BounceVelocity: number` (oletus `85`)
  - `Coin` → `WorldId: string`, `NodeId: string`, `Value: number` (oletus `10`)
  - `ItemBox` → `WorldId: string`, `BoxId: string`
  - `MovingPlatform` → `MoveOffset: Vector3`, `Speed: number`, `PhaseOffset: number?`
  - `BossTrigger` → `WorldId: string`, `BossId: string`
  - `BossLoopStart` → `WorldId: string`
  - `BossLoopEnd` → `WorldId: string`
  - `WorldPortal` → `TargetWorldId: "Lobby" | "World1" | "World2"`
  - `BossRushPortal` → (sisältää `ProximityPrompt`-instanssin)
  - `ShoeShop` / `WeaponShop` / `PetShop` → (kukin sisältää `ProximityPrompt`-instanssin)

---

## 6. Suorituskyky- & Tietoturvaperiaatteet
1. **Instanssoidut bossit ilman serverinvaihtoa:** Serveri pitää kevyen numerotilan per pelaaja (`BossService`: HP, vaihe, RNG-seed, sydämet), ja `BossClientController` renderöi 3D-bossin ja ammukset vain paikalliselle pelaajalle — nolla fysiikka- tai osumakonfliktia muiden pelaajien kanssa.
2. **Zero hot-path allocations:** `MovingPlatform`-päivitykset ajetaan keskitetysti `workspace:BulkMoveTo`:lla; `PetVisualController` käyttää yhtä `RenderStepped`-silmukkaa; `VfxPool` kierrättää efekti-instansseja ilman `Instance.new`/`Destroy`-spämmiä.
3. **Anti-Stunlock & Zero Trust:** PvP-häirinnällä on pelaajakohtainen koskemattomuusikkuna (`Config.AntiStunlockSeconds = 2.0`), aseiden vahinko/tulinopeus ja esineiden hinnat luetaan aina serverin `Data/*`-taulukoista, ja kaikki yhteydet siivotaan `OnPlayerRemoving`:ssä.

---

## 7. Sprintti 4 -laajennusten moduulit & sopimukset

Sprintti 4 laajentaa arkkitehtuuria **nollakonflikteilla** uusina auto-loadattuina moduuleina (luovat omat RemoteEventinsä `Registry.GetOrCreateEvent`:llä):

- **Shared Data:** `src/shared/Data/DailyRewards.luau` (päivittäiset tehtävät + 8-sektorinen Daily Wheel -palkintotaulukko)
- **Kaista A (Server Services):**
  - `DailyQuestService.luau` (`Order = 44`): seuraa päivittäisiä tavoitteita (`CollectCoins`, `PvpHits`, `DefeatBoss`), validoi `RequestClaimDailyQuest` ja synkkaa `DailyStateSync`
  - `DailyWheelService.luau` (`Order = 46`): validoi 30 min välein saatavan ilmaisen spinnin / bonusspinnin (`RequestSpinDailyWheel`), arpoo palkinnon server-RNG:llä ja lähettää `DailyWheelResult` (voittosektori + palkinto animaatiota varten)
  - `LeaderboardService.luau` (`Order = 48`): `OrderedDataStore` Top-10 Speedrun & Boss Rush -listat (`RequestLeaderboards` / `LeaderboardsUpdated`) Studio-fallbackilla
  - `PvpSpecialGadgetsService.luau` (`Order = 37`): **Koukku (`GrappleHook`)** ja **Paikanvaihto (`PositionSwap`)** (`RequestSpecialGadget` / `SpecialGadgetVfx`)
- **Kaista B (Client Controllers & UI):**
  - `SpeedLinesAndJuiceController.luau` (`Order = 66`) + `DamageNumberView.luau` (kenkätrailit/partikkelit, floating damage-numerot, kevyt camera shake)
  - `UI/WindParticles.luau` (juoksun ja avaruushypyn tuuli hiukkasina; käyttäjät `ParkourEngine/SpeedVFX.luau` ja `UI/SkyAscentView.luau`)
  - `DailyHubController.luau` (`Order = 67`) + `DailyWheelView.luau` + `DailyQuestView.luau`
  - `LeaderboardController.luau` (`Order = 68`) + `LeaderboardView.luau`
- **Kaista C (World 3 & 3D):**
  - `World3Builder.luau` (`Order = 25`): `Workspace.Worlds.World3` (`Cosmic Lava Citadel` + `World3Titan` boss-rata) + Lobbyn `DailyWheelStand` (`DailyWheelStand`-tag) & `LeaderboardBoard` (`LeaderboardBoard`-tag)
  - Sculta + Blender `.glb` -mallit: `world3_titan_boss.glb`, `daily_wheel_stand.glb`, `world3_titan_weapon.glb`, `world3_lava_shoes.glb`
