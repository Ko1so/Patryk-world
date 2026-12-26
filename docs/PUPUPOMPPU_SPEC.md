# PUPUPOMPPU — Safe Home, High-Stakes Sky Heist & Tachyon Flow (MVP v2)

> **Aktiivinen pelisuunnan määrittely (Pivot: Steal an Egg -kilpailija, Brownfield-turvallinen).**
> Kaikki uudet ja muokatut `.luau`-tiedostot noudattavat `--!strict`-tilaa, eksplisiittisiä `export type` -rajapintoja, keskitettyä `Janitor`-siivousta ja 60 FPS (PC + Mobiili) suorituskykybudjettia.

---

## 1. Pelin 3 ydintä
1. **100 % Turvallinen Safe Zone -koti (`Kaista A — Lobby`):** 8 rinnakkaista pelaajatonttia (`Plot_1..8`), joista KUKAAN ei voi varastaa munia, kirsturahoja tai pettejä. Kasvu, haudonta (`EggIncubator`), tulonkeruu (`CashCollector`, 8 min katto + 2x Heat) ja kaupat tapahtuvat turvasatamassa.
2. **High-Stakes Sky Heist & Steal an Egg PvP (`Kaista B — Hyppy`):** Koko kaaos tapahtuu `Z < 0` rajaviivan ulkopuolella. Lobbyn promenadilta näkyy suoraan taivaan 4 rengastasoa (`Y = 150 / 420 / 900 / 1650`), Global Mythic Timer sekä pakorata. Kantaja on hitaampi (`46` vs `52` stud/s) ja kantaa 1–2 kilpeä — `CarrotBat` ja `StickyCabbage` pudottavat munan radalle turvallisesti (`FloorY + 3`), jolloin kuka tahansa `InRun`-pelaaja voi ryöstää sen kesken paon!
3. **Tachyon Flow -parkour + fysiikkavapaa CFrame-AI (`Kaista C — Juoksu`):** 850 studin kovaääninen, värikoodattu *Aurinkoinen Pilvikanjoni* -hevosenkenkäsilmukka (13–18 s juoksuaika, 110° kovera 32-segmentin seinäjuoksukaari, `4.2` studin `SlideGate`-alitukset, `2.8` studin `VaultBlock`-esteet, 3-haarainen loppusuora) sekä 45 samasta CFrame-reitistä generoitua `TrackWaypoints`-solmua fysiikkavapaille CFrame-AI-vartijoille (1–2p: 1–3 vartijaa, 3–6p: 1 vartija Epic+, 7+p: 0 vartijaa).

---

## 2. Brownfield-suojaus & olemassa olevan projektin auditointi (Vaihe 0)
- **Argon/Rojo-suojaus:** `default.project.json` sisältää `"Workspace": { "$className": "Workspace", "$ignoreUnknownInstances": true }`, joten synkronointi ei koskaan poista MCP:n tai tiimin 3D-maailmaa.
- **Asset-säilytys:** Kaikki valmiit Blender/Sculta `.glb`-mallit (`assets/models/test_sigma_patrik_pet.glb` + 19 muuta validoidua mallia) sekä ladattu Roblox-asset (`SigmaPatrikTestPet`, Asset ID `113839585520240`) säilytetään täysin koskemattomina.
- **Legacy-eristys:** `tools/BuildWorld.luau` siirtää uuden maailman koordinaatteihin osuvat vanhat testiosat talteen kansioon `ServerStorage/LegacyBackup` — ei koskaan tuhoa olemassa olevia custom-malleja sokeasti.
- **Koodin siirtymä:** Vanhat Patrik Speedrun/Boss -palvelut pysyvät tallessa; `P0-01` kytkee puhtaan `Pupupomppu`-käynnistystilan ilman riippuvuussotkuja tai päällekkäisiä `WalkSpeed`/valaistuskonflikteja.

---

## 3. Kolmen kaistan täysin konfliktivapaa vastuujako

| Kaista | Teema | Omistetut maailma- & kooditiedostot (0 päällekkäisyyttä) |
|---|---|---|
| **Shared (`P0-01`)** | Sopimukset & pohja | `default.project.json`, `src/shared/Utils/Janitor.luau`, `src/shared/Types/PupupomppuTypes.luau`, `src/shared/Config/GameConfig.luau`, `src/shared/Config/EggConfig.luau`, `src/shared/Config/LegUpgradeConfig.luau`, `src/shared/Config/ToolConfig.luau`, `src/shared/Net/Remotes.luau`, `tools/BuildWorld.luau` |
| **Kaista A — LOBBY** | Safe Home, Tontit, Talous, Kaupat, Extraction & LOD | `tools/Builders/LobbyWorldBuilder.luau`, `src/server/Services/PlotAndEconomyService.luau`, `src/server/Services/ExtractionService.luau`, `src/client/UI/LobbyShopAndPlotUI.luau`, `src/client/Performance/ZoneVisibilityController.luau` |
| **Kaista B — HYPPY** | Rajaviiva, Hyppyalue, Taivasrenkaat, Muna-spawn, Steal PvP & Juice | `tools/Builders/JumpAndSkyWorldBuilder.luau`, `src/server/Services/CollisionService.luau`, `src/server/Services/BounceAndEggService.luau`, `src/server/Services/CombatAndStealService.luau`, `src/client/Controllers/HeistJuiceController.luau`, `src/client/UI/HeistHudView.luau` |
| **Kaista C — JUOKSU** | 850-stud Escape Track, 45 Waypoints, Tachyon Flow, Kamera/VFX, CFrame-AI & AntiCheat | `tools/Builders/EscapeTrackWorldBuilder.luau`, `src/server/Services/ThreatDirectorService.luau`, `src/server/Services/AntiCheatService.luau`, `src/client/ParkourEngine/MovementController.luau`, `src/client/ParkourEngine/SurfaceScanner.luau`, `src/client/ParkourEngine/CameraEngine.luau`, `src/client/ParkourEngine/SpeedVFX.luau`, `src/client/AI/AIGuardRenderer.luau`, `src/client/UI/FlowParkourHudView.luau` |

---

## 4. Lukitut koordinaatti- ja rajapintasopimukset (kaikkien kaistojen yhteiset)

### Maailmahierarkia (`Workspace/World`)
- `Workspace/World/Lobby` (`X = -220..+220`, `Z = 0..+110`, `Y = 0`) — Kaista A
  - `Plot_1..Plot_8`: `46×46` stud, väli `8` stud, linjassa `Z = 52..98` (`SpawnPad`, `EggIncubator_1..3`, `PetEnclosure`, `CashCollector`, `OwnerSign`)
  - Promenadi (`Z = 18..36`): `Shop_Legs`, `Shop_Gear`, `Board_EggIndex`, `GlobalMythicTimer`
- `Workspace/World/BorderAndJumpZone` (`X = -180..+180`, `Z = -85..0`, `Y = 0`) — Kaista B
  - `Z = 0`: Keltapunainen rajaviiva + `45` stud korkea `OneWayReturnWall` (tagi `OneWayWall`, ryhmä `OneWayReturnWall`)
  - `Z = -75..-12`, `X = -105..+105`: 8× `BouncePad`, 2× `EmptyReturnPad` (`X = ±95, Z = -20`), 3× `ChaserInterceptPad`
- `Workspace/World/SkyRings` (keskipiste `X = 0, Z = -45`) — Kaista B
  - `Tier1_Common` (`Y = 150`, 6 ankkuria), `Tier2_Rare` (`Y = 420`, 3 ankkuria), `Tier3_Legendary` (`Y = 900`, 2 ankkuria), `Tier4_Mythic` (`Y = 1650`, 1 ankkuri + taivaspilari)
- `Workspace/World/EscapeTrack` (~850 stud silmukka) & `Workspace/World/TrackWaypoints` (`Node_1..Node_45`) — Kaista C
  - Alku: `DropInRamp` `(0, 95, -125)` (`120` stud) → Sektori 1 (`210` stud, `26` stud `WallRun`, leveys `22` stud) → Sektori 2 (`180` stud, `SlideGate` alareuna `4.2` stud, `VaultBlock` `2.8` stud) → Sektori 3 (`200` stud, 110° kovera kaariseinä `R=52`, `N=32`, korkeus `28` + `FallbackFloor`) → Sektori 4 (`140` stud, 3 haaraa Lobbyn eteen)
  - Jokaisessa `Node_1..Node_45`: `Order: number`, `Action: "Run" | "Jump" | "Slide" | "WallRunLeft" | "WallRunRight"`, `SpeedMult: number`, `FloorY: number`
- `Workspace/World/ExtractionZone` (Safe Zonen etureuna `Z ≈ 0..8`) — Kaista A
  - `ExtractionPortal_High`, `ExtractionPortal_Mid`, `ExtractionPortal_Low` + `22` studin `NoCampZone` kunkin edessä

### Törmäysryhmät (`PhysicsService`)
| Ryhmä | `OneWayReturnWall` | `SafeZone` | `InRun` | `AIGuard` | `DroppedEgg` |
|---|---|---|---|---|---|
| `SafeZone` | `false` | `false` | `false` | `false` | `false` |
| `InRun` | `true` | `false` | `false` | `false` | `false` |

### Visuaalinen värikoodaus (*Aurinkoinen Pilvikanjoni*)
- `Lighting`: `Technology = Future` (tai `ShadowMap`), `Brightness = 3.0`, `ClockTime = 10.5`, `GlobalShadows = true`, `OutdoorAmbient = (115, 138, 185)`; `Atmosphere`: `Density = 0.20`, `Offset = 0.25`, `Color = (200, 220, 245)`.
- `WallRun` = Syaani `(0, 225, 255)` | `SlideGate` = Keltamusta `(255, 210, 0)` | `BoostRamp` = Lime `(80, 255, 90)` | `ChaserInterceptPad` = Oranssi `(255, 130, 30)` | `ExtractionPortal` = Kultavalkoinen `(255, 215, 100)`.

### Tasapainovakiot (`GameConfig.luau`)
- Jahtaajat: `ChaserBaseSpeed = 52`, `ChaserMaxFlowSpeed = 72`.
- Kantaja: `CarrierBaseSpeed = 46`, `CarrierMaxFlowSpeed = 70` (painorangaistus → Flow-ketjutus ratkaisee!).
- Parkour: `FlowDecayTime = 2.6`, `DropInSpeed = 58`, `DropInInvuln = 1.5`, `WallRunGravityScale = 0.14`, `WallStickForce = 35`, `WallKickCooldown = 0.25`, `SlideBoost = 15`, `SlideClearanceHeight = 3.2`.
- Steal PvP: `CarrierShieldsDefault = 1`, `CarrierShieldsMythic = 2`, `HitIFrames = 0.65`, `EggDropPickupDelay = 0.45`, `StumbleDuration = 0.55`, `NoCampMaxSeconds = 3.0`.
- AI-skaalaus: `SoloMaxPlayers = 2` (1–3 vartijaa), `MidMaxPlayers = 6` (1 vartija Epic+), `7+` = 0 vartijaa.
