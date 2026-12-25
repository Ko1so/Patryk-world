# Tekninen arkkitehtuuri — Patrick's Meme Parkour (3 kaistan rinnakkainen malli)

Tämä dokumentti määrittelee **konfliktivapaan 3 kehittäjän / 3 Antigravity-agentin arkkitehtuurin**. Kaikki `.luau`-tiedostot noudattavat `--!strict`-tilaa, `.agents/rules/luau-strict.md`- ja `.agents/rules/roblox-security-perf.md`-sääntöjä sekä `AGENTS.md`:n laatuporttia (`./scripts/check.ps1`).

---

## 1. Kolmen työkaistan tiedostokartta (nolla tiedostopäällekkäisyyttä)

Perusperiaate: **`M1-01`** rakentaa auto-loaderit ja keskitetyn Remote-/Tag-rekisterin kerran aluksi. Sen jälkeen **kukaan ei koske** `init.server.luau`-, `init.client.luau`- tai yhteisiin monoliittitiedostoihin — jokainen kaista omistaa omat moduulinsa ja alikansionsa.

```text
src/
├── shared/                                  → ReplicatedStorage.Shared
│   ├── Remotes/
│   │   └── Registry.luau                    # [M1-01 Pohja] RemoteNames, CollectionTags, Limits, GetOrCreate/WaitFor
│   ├── Types/
│   │   ├── GameplayTypes.luau               # [Kaista A] Mission-, World-, Chase- ja pelipayload-tyypit
│   │   └── UITypes.luau                     # [Kaista B] ClientProfileState, HudViewModel, DialogViewModel, ToastPayload
│   └── Config/
│       ├── GameplayConfig.luau              # [Kaista A] Worlds, Missions (W1 & W2), Parkour-asetukset
│       ├── ChaseConfig.luau                 # [Kaista A] Karkaavien kohteiden nopeudet, respawn & etäisyysrajat
│       ├── UIConfig.luau                    # [Kaista B] Väripaletti, fontit, mobiiliskaalaus, SFX-ID:t
│       └── AssetConfig.luau                 # [Kaista C] Upgrades, Pets, Eggs, DefaultProfile & 3D-asset-metatiedot
├── server/                                  → ServerScriptService.Server
│   ├── init.server.luau                     # [M1-01 Pohja — AUTO-LOADER, ei kosketa ominaisuustehtävissä]
│   ├── Services/
│   │   ├── DataService.luau                 # [Kaista C] Profiilit, pisteet, lukitukset, Player-atribuutit, sync
│   │   ├── DataStoreBackend.luau            # [Kaista C] M3 DataStoreService retry/backoff, dirty-flag, BindToClose
│   │   ├── ParkourService.luau              # [Kaista A] Checkpointit, KillBrick, WorldPortal-teleportit, ParkourGoal
│   │   ├── MovingPlatformService.luau       # [Kaista A] Keskitetty BulkMoveTo-alustaliike + AssemblyLinearVelocity
│   │   ├── MissionService.luau              # [Kaista A] Patrick-missionit, keräily, palautus, World 2 -avaus
│   │   ├── TargetChaseService.luau          # [Kaista A] Waypoint-liike BulkMoveTo:lla + kiinnioton validointi
│   │   ├── EconomyService.luau              # [Kaista A] Upgrade-ostot + WalkSpeed/JumpPower (+ PetSpeedBonus)
│   │   ├── PetService.luau                  # [Kaista A] Server-RNG munat, max 3 slot, kertoimet, EquippedPetsSync
│   │   └── RateLimitGuard.luau              # [Kaista A] M3 Keskitetty os.clock()-rate-limit & payload-turvakaide
│   └── Worlds/                              # [Kaista C — AUTO-LOADATUT Luau-kenttägeneraattorit]
│       ├── LobbyBuilder.luau                # [Kaista C] Workspace.Lobby (Spawn, Patrick, Portaalit, Kioskit)
│       ├── World1Map1ABuilder.luau          # [Kaista C] World1_CabbageMeadows + Map1A (Kaalipolku, 5 kaalia)
│       ├── World1Map1BBuilder.luau          # [Kaista C] World1 Map1B (Karkulais-Kani + ChaseTarget + Waypoints)
│       ├── World2ArenaBuilder.luau          # [Kaista C] World2_StreamerArena + Map2A (MovingPlatforms) + Map2B
│       └── LightingPresetService.luau       # [Kaista C] Stylized Atmosphere/Sky/Lighting-viimeistely
└── client/                                  → StarterPlayer.StarterPlayerScripts.Client
    ├── init.client.luau                     # [M1-01 Pohja — AUTO-LOADER, ei kosketa ominaisuustehtävissä]
    ├── Controllers/                         # [Kaista B — AUTO-LOADATUT Kontrollerit]
    │   ├── StateController.luau             # [Kaista B] Read-only tila, Subscribe(), Toast-kanava, MockState
    │   ├── HudController.luau               # [Kaista B] Pisteet, aktiivinen missioni, maailma, Lobby-nappi
    │   ├── PatrickDialogController.luau     # [Kaista B] ProximityPrompt + keräilyitemien paikallinen piilotus
    │   ├── WorldPortalController.luau       # [Kaista B] Portaalien lukitus/avaus-kyltit + teleporttipyyntö
    │   ├── FeedbackController.luau          # [Kaista B] Äänet & VFX-laukaisut tilamuutoksista
    │   ├── ShopPetController.luau           # [Kaista B] UpgradeStation & PetEggStand -interaktiot
    │   ├── PetVisualController.luau         # [Kaista B] RenderStepped 3D-pettien seuraaminen kaikille pelaajille
    │   ├── MobileLayoutController.luau      # [Kaista B] Mobiili/tabletti safe-area & UIScale-sovitus
    │   └── CatchPromptController.luau       # [Kaista B] Lähietäisyyden Catch-nappi/prompt karkaaville kohteille
    └── UI/                                  # [Kaista B — View- & apumoduulit, ei auto-loadata]
        ├── PatrickDialogView.luau
        ├── ToastView.luau
        ├── VfxPool.luau
        ├── UpgradeShopView.luau
        ├── PetShopView.luau
        └── PetModelFactory.luau

assets/                                      # [Kaista C — Sculta & Blender 3D-putki]
├── sculta/
│   ├── patrick_bunny.sculta
│   ├── cabbage_collectible.sculta
│   └── hype_microphone.sculta
└── models/
    ├── patrick_bunny.glb
    ├── cabbage_collectible.glb
    └── hype_microphone.glb
```

> **Huomio vanhoista aloitustiedostoista:** `src/shared/Types.luau`, `src/shared/Config.luau`, `src/shared/Remotes.luau` ja `src/server/Services/HelloService.luau` jätetään koskemattomiksi (tai passiivisiksi), jotta uudet modulaariset kansiot (`Types/`, `Config/`, `Remotes/`) eivät aiheuta ristiriitoja.

---

## 2. Auto-loader-elinkaarisopimus (`M1-01`)

Jokainen palvelu (`src/server/Services/*.luau`), maailmageneraattori (`src/server/Worlds/*.luau`) ja kontrolleri (`src/client/Controllers/*.luau`) noudattaa yhtenäistä elinkaarta:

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

### Serverin käynnistysjärjestys (`Order`)
| `Order` | Moduulit | Tehtävä |
|---|---|---|
| `10` | `DataService` | Profiilien alustus ja attribuuttien synkronointi ennen pelipalveluita |
| `20–25` | `LobbyBuilder`, `World1Map1ABuilder`, `World1Map1BBuilder`, `World2ArenaBuilder`, `LightingPresetService` | Rakentaa puuttuvat Workspace-kentät ja `CollectionService`-tagit valmiiksi ennen `ParkourService`/`TargetChaseService`-skannausta |
| `30–35` | `ParkourService`, `MovingPlatformService` | Kuuntelee checkpointit, portaalit, kill-brickit ja liikkuvat alustat |
| `40–45` | `MissionService`, `EconomyService`, `PetService`, `TargetChaseService` | Pelilogiikka, talous, petit ja kiinniotto |

---

## 3. Ristiinkaistojen rajapintasopimukset (ei arvailua bottien välillä)

### 3.1 Keskitetty rekisteri (`src/shared/Remotes/Registry.luau`)
Kaikki 3 kaistaa käyttävät tätä samaa jäädytettyä rekisteriä:
- **`Registry.RemoteNames`**:
  - C → S: `RequestMissionAction`, `RequestCollectItem`, `RequestCatchTarget`, `RequestTeleport`, `RequestBuyUpgrade`, `RequestHatchEgg`, `RequestTogglePet`
  - S → C: `ProfileUpdated`, `EquippedPetsSync`, `ToastNotification`
- **`Registry.CollectionTags`**:
  - `PatrickNpc`, `WorldPortal`, `ParkourCheckpoint`, `ParkourGoal`, `KillBrick`, `MovingPlatform`, `MissionCollectible`, `ChaseTargetRoot`, `UpgradeStation`, `PetEggStand`
- **`Registry.Limits`**:
  - `MaxInteractDistanceStuds = 18`, `CatchDistanceStuds = 14`, `DefaultCooldownSeconds = 0.25`, `MaxEquippedPets = 3`, `World2RequiredMissions = 3`, `StudsPerMeter = 1 / 0.28`, `MetersPerStud = 0.28`
- **Funktiot**: `GetOrCreateFolder(): Folder`, `GetOrCreateEvent(name: string): RemoteEvent`, `WaitForEvent(name: string, timeoutSeconds: number?): RemoteEvent?`, `CreateAllRemotes(): ()`

### 3.2 Löyhä kytkentä Player-atribuuteilla (estää sykliset `require`-riippuvuudet)
Jotta Kaista A ja Kaista C voivat kehittää ja testata rinnakkain jo Aallossa 2:
- `DataService` ylläpitää pelaajalla attribuutteja:
  - `Unlocked_World1: boolean` (oletus `true`)
  - `Unlocked_World2: boolean` (oletus `false`)
  - `ShopPoints: number` (oletus `0`)
- `PetService` päivittää pelaajalla attribuutteja:
  - `PointMultiplier: number` (oletus `1.0`)
  - `PetSpeedBonus: number` (oletus `0`)

### 3.3 `DataService` julkinen rajapinta (`src/server/Services/DataService.luau`)
- `GetProfile(player: Player): PlayerProfile?`
- `AddShopPoints(player: Player, amount: number): number`
- `SpendShopPoints(player: Player, amount: number): boolean`
- `SetActiveMission(player: Player, state: ActiveMissionState?): ()`
- `MarkMissionCompleted(player: Player, missionId: string): number`
- `UnlockWorld(player: Player, worldId: string): boolean`
- `SetUpgradeLevel(player: Player, upgradeId: string, level: number): ()`
- `AddPet(player: Player, petId: string): PetInstance`
- `SetPetEquipped(player: Player, instanceId: string, equipped: boolean): boolean`
- `SyncToClient(player: Player): ()`
- `SetStorageBackend(backend: StorageBackend): ()`

---

## 4. RemoteEvent-sopimukset & Server-validointi (Zero Trust)

| RemoteEvent | Suunta | Payload | Serverin tarkistukset |
|---|---|---|---|
| `RequestMissionAction` | C → S | `{ Action: "Accept" \| "TurnIn", NpcWorldId: string, MissionId: string? }` | `typeof`-tarkistus, etäisyys kyseisen `WorldId`:n `PatrickNpc`-malliin ≤ `18` stud, maailma avattu, `os.clock()` cooldown |
| `RequestCollectItem` | C → S | `{ NodeId: string }` | Aktiivinen `CollectItems`-missioni, `NodeId` löytyy `MissionCollectible`-tagatuista, etäisyys ≤ `18` stud, ei jo kerätty `CollectedNodeIds`:ssa |
| `RequestCatchTarget` | C → S | `{ TargetId: string }` | Aktiivinen `CatchTarget`-missioni, kohde ei stun/respawn-tilassa, serverin etäisyys kohteeseen ≤ `14` stud, cooldown |
| `RequestTeleport` | C → S | `{ Destination: string }` | Allowlist (`"Lobby"`, `"World1"`, `"World2"`), jos maailma → `Unlocked_<WorldId> == true`, cooldown `0.75 s` |
| `RequestBuyUpgrade` | C → S | `{ UpgradeId: "WalkSpeed" \| "JumpPower" }` | Allowlist `AssetConfig.Upgrades`, `level < MaxLevel`, hinta aina serveriltä, `ShopPoints >= cost` |
| `RequestHatchEgg` | C → S | `{ EggId: "CabbageEgg" \| "HypeEgg" }` | Allowlist `AssetConfig.Eggs`, vaadittu maailma avattu, etäisyys `PetEggStand`:iin (tai Lobbyssa), hinta serveriltä, painotettu RNG serverillä |
| `RequestTogglePet` | C → S | `{ InstanceId: string, Equip: boolean }` | Omistajuus `profile.Pets`:ssä, `equippedCount < 3` kun `Equip == true` |
| `ProfileUpdated` | S → C | `PlayerProfile` | Serverin lähettämä kokonaiskuva pelaajan profiilista |
| `EquippedPetsSync` | S → C | `{ [number]: { string } }` | `UserId -> { PetId }` kaikille clienteille pet-renderöintiä varten |
| `ToastNotification` | S → C | `{ Kind: "Info" \| "Reward" \| "Unlock" \| "Error", Text: string }` | Palautetekstit clientin HUD:iin ja `FeedbackController`:lle |

---

## 5. Workspace- & `CollectionService`-sopimus

Kenttägeneraattorit (`src/server/Worlds/*`) luovat vakioidun hierarkian ja tagit — koodi ei koskaan kovakoodaa satunnaisia sijainteja vaan lukee nämä tagit ja atribuutit:

- **Hierarkia:**
  - `Workspace.Lobby` (`Spawn`, `PatrickLobbyNPC`, `UpgradeStation`, `PetEggStand`, `World1Portal`, `World2Portal`)
  - `Workspace.Worlds.World1_CabbageMeadows` (`Spawn`, `PatrickNPC`, `LobbyPortal`, `Maps/Map1A`, `Maps/Map1B`)
  - `Workspace.Worlds.World2_StreamerArena` (`Spawn`, `PatrickNPC`, `LobbyPortal`, `Maps/Map2A`, `Maps/Map2B`)
- **Tagit & pakolliset atribuutit:**
  - `PatrickNpc` → `WorldId: string` (`"Lobby" | "World1" | "World2"`)
  - `WorldPortal` → `TargetWorldId: string` (`"Lobby" | "World1" | "World2"`)
  - `ParkourCheckpoint` → `WorldId: string`, `MapId: string`, `CheckpointIndex: number`
  - `ParkourGoal` → `WorldId: string`, `MapId: string`
  - `KillBrick` → (palauttaa pelaajan viimeisimpään checkpointiin tai nykyisen maailman Spawniin)
  - `MovingPlatform` → `MoveOffset: Vector3`, `Speed: number`, `PhaseOffset: number?`
  - `MissionCollectible` → `WorldId: string`, `MapId: string`, `TargetId: string`, `NodeId: string`
  - `ChaseTargetRoot` → `WorldId: string`, `MapId: string`, `TargetId: string`, `Speed: number` + lapsikansio `Waypoints` (`BasePart`it nimetty `"1"`, `"2"`, ..., `"N"`)
  - `UpgradeStation` → (sisältää `ProximityPrompt`-instanssin)
  - `PetEggStand` → (sisältää `ProximityPrompt`-instanssin)

---

## 6. Suorituskyky- & Tietovirta-periaatteet

```mermaid
flowchart TB
    Client["Client Controllers (Kaista B)"] -->|"Intent-pyynnöt (RemoteEvent)"| Server["Server Services (Kaista A)"]
    Server -->|"Mutaatiot & Luku"| Data["DataService + DataStoreBackend (Kaista C)"]
    Worlds["World Builders (Kaista C)"] -->|"CollectionService-tagit"| Server
    Data -->|"ProfileUpdated + Attributes"| Client
    Server -->|"ToastNotification / EquippedPetsSync"| Client
```

1. **Zero hot-path allocations:** `MovingPlatformService`, `TargetChaseService` ja `PetVisualController` käyttävät ennalta välimuistitettuja taulukoita ja `workspace:BulkMoveTo`:ta; ei `GetDescendants()`- tai `Instance.new`-kutsuja frame-silmukoissa.
2. **Pelaajakohtainen keräily:** Client piilottaa kerätyn `MissionCollectible`-kohteen paikallisesti vain kyseiseltä pelaajalta; serveri validoi `CollectedNodeIds`-joukon.
3. **Muistiturvallisuus:** Kaikki `RBXScriptConnection`-yhteydet ja ajastimet siivotaan `OnPlayerRemoving`- tai `Destroying`-tapahtumassa.
