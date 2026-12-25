# Tekninen arkkitehtuuri — Patrick's Meme Parkour

Tämä dokumentti kuvaa MVP:n koodirakenteen, server-auktoritatiiviset palvelut, client-kontrollerit, jaetut tietotyypit sekä Remote- ja Workspace-sopimukset. Kaikki `.luau`-tiedostot noudattavat `--!strict`-tilaa ja `.agents/rules/roblox-security-perf.md`-sääntöjä.

---

## 1. Rojo-rakenne & Moduulikartta

```text
src/
├── shared/                      → ReplicatedStorage.Shared
│   ├── Types.luau               # Kaikki jaetut export type -sopimukset
│   ├── Config.luau              # Vakiot (cooldownit, etäisyysrajat, DataStore, slotit)
│   ├── Remotes.luau             # Keskitetty RemoteEvent-rekisteri
│   └── Data/
│       ├── Worlds.luau          # Maailmat, vaaditut missionit, karttalistat
│       ├── Missions.luau        # Patrick-pupun missionit per maailma
│       ├── Upgrades.luau        # WalkSpeed / JumpPower tasot ja hinnat
│       └── Pets.luau            # Munat, painotetut todennäköisyydet ja bonukset
├── server/                      → ServerScriptService.Server
│   ├── init.server.luau         # Bootstrap (Init -> Start, PlayerAdded/Removing, BindToClose)
│   └── Services/
│       ├── PlayerDataService.luau   # DataStore-lataus/tallennus + in-memory profiilit
│       ├── MissionService.luau      # Patrick-missionit, edistyminen, palautus, maailmalukot
│       ├── ParkourService.luau      # Checkpointit, kill-brick, liikkuvat alustat, portaalit
│       ├── TargetChaseService.luau  # Karkaavien kohteiden liike ja kiinnioton validointi
│       ├── EconomyService.luau      # Shop-pisteet, kertoimet, upgrade-ostot, hahmon statsit
│       └── PetService.luau          # Munan avaus (server RNG), inventaario, equip/unequip
└── client/                      → StarterPlayer.StarterPlayerScripts.Client
    ├── init.client.luau         # Controllerien käynnistys
    └── Controllers/
        ├── StateController.luau         # Read-only profiili & mission-tila + signaalit UI:lle
        ├── HudController.luau           # Pisteet, aktiivinen missioni, edistymispalkki, Lobby-nappi
        ├── PatrickDialogController.luau # Patrick-pupun dialogi & missionin hyväksyntä/palautus
        ├── ShopPetController.luau       # Upgrade-kauppa, Pet-munan osto & pet-inventaario
        ├── PetVisualController.luau     # Kevyt client-side pettien seuraamisanimaatio
        └── FeedbackController.luau      # Äänet, VFX, checkpoint- ja mission-juhlaefektit
```

---

## 2. Jaetut tietotyypit (`src/shared/Types.luau`)

Kaikki data- ja verkkosopimukset määritellään keskitetysti `Types.luau`-tiedostoon:

- **`MissionKind`**: `"CollectItems" | "CatchTarget" | "FinishCourse"`
- **`MissionDef`**: `{ Id: string, WorldId: string, MapId: string, Order: number, Kind: MissionKind, Title: string, Description: string, TargetId: string, RequiredCount: number, RewardPoints: number }`
- **`ActiveMissionState`**: `{ MissionId: string, Progress: number, ReadyToTurnIn: boolean, CollectedNodeIds: { [string]: boolean } }`
- **`WorldDef`**: `{ Id: string, Name: string, Order: number, RequiredWorldId: string?, RequiredMissionsInPrevWorld: number, MapIds: { string } }`
- **`UpgradeId`**: `"WalkSpeed" | "JumpPower"`
- **`UpgradeDef`**: `{ Id: UpgradeId, DisplayName: string, MaxLevel: number, Costs: { number }, BonusPerLevel: number }`
- **`PetRarity`**: `"Common" | "Rare" | "Epic" | "Legendary"`
- **`PetDef`**: `{ Id: string, Name: string, Rarity: PetRarity, PointMultiplier: number, SpeedBonus: number, ModelKey: string }`
- **`EggDef`**: `{ Id: string, WorldId: string, Cost: number, Weights: { { PetId: string, Weight: number } } }`
- **`PetInstance`**: `{ InstanceId: string, PetId: string, Equipped: boolean }`
- **`PlayerProfile`**:
  ```luau
  export type PlayerProfile = {
      SchemaVersion: number,
      ShopPoints: number,
      UnlockedWorlds: { [string]: boolean },
      CompletedMissions: { [string]: number }, -- MissionId -> suoritusmäärä
      ActiveMission: ActiveMissionState?,
      Upgrades: { [UpgradeId]: number },
      Pets: { PetInstance },
  }
  ```

---

## 3. Server Services (`src/server/Services/`)

Kaikki palvelut toteuttavat elinkaaren `Init()` (luo remotet / rekisteröi kuuntelijat) ja `Start()` (käynnistää loopit ja palveluiden välisen kytkennän).

| Service | Vastuualue | Tärkeimmät riippuvuudet |
|---|---|---|
| **`PlayerDataService`** | Lataa ja tallentaa `PlayerProfile`-datan `DataStoreService`:en (retry backoff + Studio-turvallinen fallback + auto-save 90 s välein + `game:BindToClose`). Tarjoaa `GetProfile(player)` ja `SyncToClient(player)`. | `Types`, `Config`, `Remotes` |
| **`MissionService`** | Antaa maailman seuraavan/valitun missionin Patrick-pupulta, validoi item-keräyksen (`CollectItems`), maaliin pääsyn (`FinishCourse`) ja palautuksen Patrickille. Merkitsee missionin suoritetuksi, myöntää palkinnon `EconomyService`:n kautta ja tarkistaa avautuuko seuraava maailma. | `PlayerDataService`, `EconomyService`, `Data/Missions`, `Data/Worlds` |
| **`ParkourService`** | Kuuntelee `CollectionService`-tagattuja kohteita (`ParkourCheckpoint`, `KillBrick`, `MovingPlatform`, `WorldPortal`). Tallentaa pelaajan aktiivisen checkpointin per kartta, respawn-logiikka, teleporttaa vain avattuihin maailmoihin ja liikuttaa `MovingPlatform`-osia keskitetysti `workspace:BulkMoveTo`:lla. | `PlayerDataService`, `Data/Worlds` |
| **`TargetChaseService`** | Ohjaa `CatchTarget`-missionien karkaavia kohteita ennalta määrättyjä reittipisteitä (`ChaseWaypoint`) pitkin yhdessä kevyessä `Heartbeat`-loopissa (`BulkMoveTo`). Validoi pelaajan etäisyyden ja cooldownin kiinniottoyrityksessä ja ilmoittaa onnistumisesta `MissionService`:lle. | `MissionService`, `Config` |
| **`EconomyService`** | Laskee lopulliset Shop-piste-palkinnot (`base * petMultiplier`), validoi upgrade-ostot (`ShopPoints >= cost` ja `level < MaxLevel`) ja päivittää hahmon `Humanoid.WalkSpeed` & `Humanoid.JumpPower` (mukaan lukien pet-nopeusbonukset) jokaisella `CharacterAdded`- ja ostohetkellä. | `PlayerDataService`, `PetService`, `Data/Upgrades` |
| **`PetService`** | Validoi munan oston (maailma avattu + pisteet riittävät), arpoo petin server-puolen painotetulla RNG:llä, hallitsee `Equip`/`Unequip` (max `Config.MaxEquippedPets = 3`), laskee aggregoidut bonukset ja lähettää varustettujen pettien listan muille pelaajille renderöintiä varten. | `PlayerDataService`, `Data/Pets` |

---

## 4. Client Controllers (`src/client/Controllers/`)

| Controller | Vastuualue |
|---|---|
| **`StateController`** | Kuuntelee `ProfileUpdated`- ja `MissionUpdated`-eventit, ylläpitää paikallista read-only-tilaa ja tarjoaa kevyet callback/signal-tilaukset muille kontrollereille. |
| **`HudController`** | Näyttää Shop-pisteet, aktiivisen Patrick-missionin edistymisen (`3/5 Kaalia` tai `Palauta Patrickille!`), nykyisen maailman ja "Takaisin Lobbyyn" -napin. |
| **`PatrickDialogController`** | Avaa selkeän Patrick-pupu-ikkunan `ProximityPrompt`-interaktiosta: näyttää missionin kuvauksen, palkinnon ja "Ota vastaan" / "Palauta itemit" -napin. |
| **`ShopPetController`** | Lobbyn Upgrade-ikkuna (tasot, hinnat, ostopyyntö) ja Pet-ikkuna (munan osto, inventaario, varusta/riisu). Lähettää serverille vain ID:t. |
| **`PetVisualController`** | Luo ja päivittää kaikkien pelaajien varustetut 3D-petit clientin `RenderStepped`-loopissa kevyellä CFrame-lerpillä (yksi keskitetty lista, ei fysiikkarasitusta serverille). |
| **`FeedbackController`** | Soittaa keräys-, kiinniotto-, checkpoint-, osto- ja mission-suoritusäänet sekä näyttää lyhyet toast-ilmoitukset (`ToastNotification`). |

---

## 5. Remote-sopimukset (`ReplicatedStorage.Remotes`)

Kaikki Client → Server -pyynnöt validoidaan serverillä (`typeof`, äärelliset numerot, allowlistatut ID:t, `os.clock()` cooldown, etäisyysraja `Config.MaxInteractDistanceStuds`).

| RemoteEvent | Suunta | Payload | Serverin validointi |
|---|---|---|---|
| `RequestMissionAction` | C → S | `{ Action: "Accept" \| "TurnIn", NpcWorldId: string, MissionId: string? }` | Tarkistaa etäisyyden kyseisen maailman Patrick-pupuun, maailmalukon ja mission-tilan. |
| `RequestCollectItem` | C → S | `{ NodeId: string }` | Tarkistaa aktiivisen `CollectItems`-missionin, `NodeId`-allowlistin, etäisyyden itemiin ja ettei `NodeId` ole jo kerätty. |
| `RequestCatchTarget` | C → S | `{ TargetId: string }` | Tarkistaa aktiivisen `CatchTarget`-missionin, kohteen aktiivisuuden ja etäisyyden serverin sijaintiin. |
| `RequestTeleport` | C → S | `{ Destination: "Lobby" \| string }` | Jos kohde on maailma, tarkistaa `profile.UnlockedWorlds[worldId] == true` + cooldown. |
| `RequestBuyUpgrade` | C → S | `{ UpgradeId: UpgradeId }` | Tarkistaa `Upgrades`-taulukosta olemassaolon, max-tason ja `ShopPoints >= cost` (hinta aina serveriltä). |
| `RequestHatchEgg` | C → S | `{ EggId: string }` | Tarkistaa maailman avauksen, hinnan, etäisyyden munakoneeseen (tai Lobby-tilan) ja suorittaa RNG:n serverillä. |
| `RequestTogglePet` | C → S | `{ InstanceId: string, Equip: boolean }` | Tarkistaa petin omistajuuden ja `MaxEquippedPets`-rajan. |
| `ProfileUpdated` | S → C | `PlayerProfile` | Serverin auktoritatiivinen tilapäivitys profiilimuutosten yhteydessä. |
| `EquippedPetsSync` | S → C | `{ [number]: { string } }` (`UserId -> { PetId }`) | Synkronoi näkyvät petit kaikille clienteille kevyesti ilman `PlayerProfile`-vuotoa. |
| `ToastNotification` | S → C | `{ Kind: "Info" \| "Reward" \| "Unlock" \| "Error", Text: string }` | Palauttaa selkeät ilmoitukset HUD:iin. |

---

## 6. Workspace- & `CollectionService`-sopimus

Kenttärakentaminen pysyy koodista riippumattomana `CollectionService`-tagien ja atribuuttien avulla:

- **Hierarkia:**
  - `Workspace.Lobby` (`SpawnLocation`, `PatrickLobbyNPC`, `UpgradeStation`, `PetEggStand`, `WorldPortals`)
  - `Workspace.Worlds.World1_CabbageMeadows` (`Spawn`, `PatrickNPC`, `Maps/Map1A`, `Maps/Map1B`, `LobbyPortal`)
  - `Workspace.Worlds.World2_StreamerArena` (`Spawn`, `PatrickNPC`, `Maps/Map2A`, `Maps/Map2B`, `LobbyPortal`)
- **Tagit & Atribuutit:**
  - `PatrickNpc` → `WorldId: string` (`"Lobby"`, `"World1"`, `"World2"`)
  - `WorldPortal` → `TargetWorldId: string`
  - `ParkourCheckpoint` → `WorldId: string`, `MapId: string`, `CheckpointIndex: number`
  - `ParkourGoal` → `WorldId: string`, `MapId: string`
  - `KillBrick` → (ei vaadi atribuutteja; palauttaa viimeiseen checkpointiin tai kartan alkuun)
  - `MovingPlatform` → `MoveOffset: Vector3`, `Speed: number`
  - `MissionCollectible` → `WorldId: string`, `MapId: string`, `TargetId: string`, `NodeId: string`
  - `ChaseTargetRoot` → `WorldId: string`, `MapId: string`, `TargetId: string`, `Speed: number` (sisältää alikansion `Waypoints` numeroiduilla `BasePart`-pisteillä)

---

## 7. Suorituskyky- & Tietoturvaperiaatteet
1. **Zero Trust:** Client ei koskaan lähetä pistemääriä, hintoja, palkintoja tai suoria sijainteja; serveri lukee hahmon `HumanoidRootPart.Position`:n suoraan.
2. **Hot-Path-kurinalaisuus:** `MovingPlatform`- ja `ChaseTarget`-päivitykset ajetaan ennalta välimuistitetuilla taulukoilla ja `workspace:BulkMoveTo`:lla; ei `Instance.new` tai `GetDescendants()` frame-loopeissa.
3. **Pelaajakohtainen keräilyvisuaali:** Kun pelaaja kerää `MissionCollectible`-itemin, client piilottaa sen paikallisesti (`Transparency = 1` / poissa näkyvistä) aktiivisen missionin ajaksi, kun taas serveri pitää kirjaa `CollectedNodeIds`-joukosta — muut pelaajat voivat kerätä samat itemit häiriöttä.
4. **DataStore-turva:** Tallennus vain profiilin muuttuessa (dirty-flag) + auto-save + `PlayerRemoving` + `BindToClose`; Studio-tilassa ilman API-oikeuksia pudotaan siististi muistipohjaiseen sessioon varoituksella.
