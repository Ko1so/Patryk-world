# PUPUPOMPPU — Safe Home, Jump-Into-Space Sky Heist & Multi-Lane Extraction Highway (MVP v2+)

> **Aktiivinen pelisuunnan määrittely (Steal an Egg -kilpailija, Brownfield-turvallinen, päivitetty M9–M10).**
> Kaikki uudet ja muokatut `.luau`-tiedostot noudattavat `--!strict`-tilaa, eksplisiittisiä `export type` -rajapintoja, keskitettyä `Janitor`-siivousta ja 60 FPS (PC + Mobiili) suorituskykybudjettia.

---

## 1. Pelin 3 ydintä
1. **100 % Turvallinen Safe Home Valley (`Kaista A — Lobby`, M8 + M9 + M10-04 + M10-06 + M10-07 + M10-09 + M10-16 + M10-23 + M10-26):** Avara `520 × 240` aurinkoinen ruutunurmilaakso (`X = -260..+260, Z = 0..+240`), jossa on **8 avaraa `56 × 56` Ranch-tonttia** (`Plot_1..8`, X-ristikkoaidat, hehkuva pyöreä Pet-niittykehä jossa varustetut **64 yksilöllistä 3D-pettiä** — ml. Brainrot-, YouTuber/Streamer-, Joulu- ja Cosmic-petit omilla 3D-varusteillaan `PetVisualBuilder`:sta — harhailevat vapaasti, lasikupuhautomot `EggIncubator_1..3` täydellä **3D-munankuoriutumisanimaatiolla & uuden petin musta siluetti → pyörähdyspaljastuksella**, `CashCollector` 8 min katolla + 2x Heat sekä jokaisen tontin etuportin edessä oma päivitettävä **Leg Dance-Training Pad**, johon voi ostaa ja varustaa kosmeettisia tansseja kuten *Golden Wind Groove*, *Kapustochka Shuffle*, *Hyper Windmill* & *Cosmic Moonwalk*). Pelaaja hallitsee kuoriutuneita pettejään **Pet Menusta** (aluksi `4` equip-slottia, päivitettävissä `12` slottiin asti, `+4` Gamepassilla, max `96` pettiä), ostaa **9 erilaista 3D-munaa** & **18 moniväriliukuista live-3D-trailia** (`CosmeticTrailController`), pyöräyttää päivittäistä **Daily Wheel** -onnenpyörää ja voi ostaa **Robux Gamepasseja** (`VIP`, `2x Cash`, `2x Jump Power`, `Super Lucky`, `+4 Pet Slots`, `2x Fast Hatch & Auto-Collect`) **Studded Cartoon Simulator** -tyylisestä HUDista & Hub-valikosta (`CartoonUiTheme`). KUKAAN ei voi varastaa munia, rahoja tai pettejä kotitontilta. Promenadilla raidalliset markiisikatoskaupat (`Shop_Legs`, `Shop_Gear`, `Board_EggIndex`), Hero Bunny -patsas ja Global Mythic Timer.
2. **Jump-Into-Space Sky Heist & Steal an Egg PvP (`Kaista B — Hyppy`, M8 + M10-01 + M10-04 + M10-22 + M10-26):** Koko kaaos tapahtuu `Z < 0` rajaviivan ulkopuolella. Pelaajat astuvat oman tonttinsa etuportin **Leg Dance Pad**ille, jolla hahmo alkaa tanssia treenaten Jump Poweria automaattisesti (`2x`-bonus + rytmiklikkaus) ja padilta pääsee pois klikkaamalla isoa punaista **STOP**-merkkiä. Sen jälkeen pelaaja laukaisee `BouncePad`:ilta PERFECT 1.35× -ajoituksella 8 dynaamisesti vaihtuvan taivas-/avaruusbiomin läpi (*Sunny Meadow* → *The Multiverse*, `SkyBiomeConfig` + `SkyBiomeController` live-valaistuksella) ja nappaa korkeuteen skaalautuvia, **9 yksilöllisellä 3D-mallilla** varustettuja munia (`Common` Cloud, `Rare` Emerald Sky, `Festive` North Pole Christmas, `Epic` Storm Volt, `Brainrot` Sigma Glitch, `Legendary` Sunburst Gold, `Creator` PlayButton YouTuber/Streamer, `Mythic` Prismatic Mythic, `Cosmic` Multiverse Saturn; `1–2` kilpeä, `EggModelFactory`) suoraan Escape Highwayn Sky-Dropiin. Juostessa hahmo **kantaa munaa sylissään rinnan edessä** ("Steal an Egg" -tyylisellä proseduraalisella `PreSimulation` `AnimationConstraint`/`Motor6D` -kantoasennolla, joka näkyy kaikille pelaajille ja pysyy kiinni myös Dash/Slide-liikkeissä). `CarrotBat` ja `StickyCabbage` pudottavat munan radalle turvallisesti (`FloorY + 3`), jolloin kuka tahansa `InRun`-pelaaja voi ryöstää sen kesken paon!
3. **6 400 studin Mutkitteleva & Ohuempi 10-Biomin Satunnaistettu Super-Pakorata + 5-Tasoinen "Push Your Luck" Extraction + CFrame-AI (`Kaista C — Juoksu`, M8 + M10-02/03/10/15/18..21):**
   - Sulavasti **S-kaarissa mutkitteleva (`X = -47..+50` stud, `Z = -125 → -6 525`, 2× portaaliväli = `1 280 m`)**, **ohuempi & sähäkämpi** (`13` stud päärata, `9.5–10.5` stud sivukaistat leveällä `±50` stud erottelulla, `6.5` stud taitopalkit, pakolliset WallRun-kuilut & yhtenäinen maadoitettu `Y = -36` maailmanlattia) monikaistainen rata, jossa **kaikki 10 teemabiomia** arvotaan **satunnaisessa järjestyksessä (Fisher-Yates)** 10 × `640 m` osuuksille (2 biomia per portaalitaso):
     - **10 Teemabiomia & rikkaat käytäväyksityiskohdat:** `Winter`, `Prehistoric Forest`, `Deep Waters` (merihauta, jättilevät & hohtokorallit), `Hell` (porrastetut kanjoniseinät, laavaputoukset & obsidiaanipiikit), `Ancient Ruins` (hiekkakivipylväiköt & riimutaulut), `Mythical Paradise` (valkokulta-nuppipalatsikäytävä, siniset kruunumitalit & kirsikkapuut), `Shadow Realm`, `Harvest Fields` (syyskanjoni & kurpitsat), `Phantom Harbor` (satamamakasiinit, laivamastot & aavelyhdyt) ja `Nuclear Wasteland` (rauniokaupungin betonitornit, hehkutoksiset vihreät ikkunat, myrkkytynnyrit & teräsristikkosillat). `EscapeTrack` julkaisee `BiomeSlot_1..10`-attribuutit live-HUDille (`FlowParkourHudView`).
   - **5-Tasoinen Push-Your-Luck Extraction (`1 280 m` välein):**
     - **BRONZE GATE (`1 280 m`, Itä):** `1.00x` Pet, `+0` Rarity, `1.00x` Heat
     - **SILVER GATE (`2 560 m`, Länsi):** `1.50x` `"Silver "` Pet, `+0` Rarity, `1.25x` Heat
     - **GOLD GATE (`3 840 m`, Itä):** `2.25x` `"Golden "` Pet, **`+1 Rarity`**, `1.50x` Heat
     - **DIAMOND GATE (`5 120 m`, Länsi):** `3.50x` `"Diamond "` Pet, **`+1 Rarity`**, `1.75x` Heat
     - **MYTHIC END GATE (`6 400 m`, Pääty + 520m Beacon):** **`5.00x` `"Prismatic "` Pet**, **`+2 Rarity`**, `2.00x` Heat
   - **256 synkattua `TrackWaypoints`-solmua (`Node_1..Node_256`)** fysiikkavapaille CFrame-AI-vartijoille (1–2p: 1–3 vartijaa, 3–6p: 1 vartija Epic+, 7+p: 0 vartijaa).

---

## 2. Brownfield-suojaus & olemassa olevan projektin auditointi
- **Argon/Rojo-suojaus:** `default.project.json` sisältää `"Workspace": { "$className": "Workspace", "$ignoreUnknownInstances": true }`, joten synkronointi ei koskaan poista MCP:n tai tiimin 3D-maailmaa.
- **Asset-säilytys:** Kaikki valmiit Blender/Sculta `.glb`-mallit (`assets/models/test_sigma_patrik_pet.glb` + muut validoidut mallit) sekä ladattu Roblox-asset (`SigmaPatrikTestPet`, Asset ID `113839585520240`) säilytetään koskemattomina.
- **Legacy-eristys (`L1-01`, `M10-13`):** Kaikki vanhat Patrik World 1–4 -rakentajat, vanhat HUD-kontrollerit ja vanhat pelaajan takana leijuvat kuutiopetit (`PetVisualController`) sisältävät `if workspace:FindFirstChild("World") then return end` -suojan, joten ne eivät koskaan vuoda Pupupomppu-tilaan.

---

## 3. Kolmen kaistan konfliktivapaa vastuujako

| Kaista | Teema | Omistetut maailma- & kooditiedostot |
|---|---|---|
| **Shared (`P0-01`)** | Sopimukset & pohja | `default.project.json`, `src/shared/Utils/Janitor.luau`, `src/shared/PupupomppuTypes.luau`, `src/shared/Config/GameConfig.luau`, `src/shared/Config/EggConfig.luau`, `src/shared/Config/LegUpgradeConfig.luau`, `src/shared/Config/ToolConfig.luau`, `src/shared/Config/SkyBiomeConfig.luau`, `src/shared/Net/Remotes.luau`, `tools/BuildWorld.luau` |
| **Kaista A — LOBBY** | Safe Home Valley, Tontit, Talous, Kaupat, Tiered Extraction & LOD | `tools/Builders/LobbyWorldBuilder.luau`, `src/server/Services/PlotAndEconomyService.luau`, `src/server/Services/ExtractionService.luau`, `src/client/UI/LobbyShopAndPlotUI.luau`, `src/client/Performance/ZoneVisibilityController.luau` |
| **Kaista B — HYPPY** | Rajaviiva, Hyppyalue, 8 Space-biomia, Jump Training, SkyRings, Steal PvP & Juice | `tools/Builders/JumpAndSkyWorldBuilder.luau`, `src/server/Services/CollisionService.luau`, `src/server/Services/BounceAndEggService.luau`, `src/server/Services/CombatAndStealService.luau`, `src/client/Controllers/SkyBiomeController.luau`, `src/client/Controllers/HeistJuiceController.luau`, `src/client/UI/HeistHudView.luau` |
| **Kaista C — JUOKSU** | 3 200-stud Monikaistainen Super-Highway, 5 Tiered Portals, 128 Waypoints, Tachyon Flow, Kamera/VFX, CFrame-AI & AntiCheat | `tools/Builders/EscapeTrackWorldBuilder.luau`, `src/server/Services/ThreatDirectorService.luau`, `src/server/Services/AntiCheatService.luau`, `src/client/ParkourEngine/MovementController.luau`, `src/client/ParkourEngine/SurfaceScanner.luau`, `src/client/ParkourEngine/CameraEngine.luau`, `src/client/ParkourEngine/SpeedVFX.luau`, `src/client/AI/AIGuardRenderer.luau`, `src/client/UI/FlowParkourHudView.luau` |

---

## 4. Lukitut koordinaatti- ja rajapintasopimukset (kaikkien kaistojen yhteiset)

### Maailmahierarkia (`Workspace/World`)
- `Workspace/World/Lobby` (`X = -260..+260`, `Z = 0..+240`, `Y = 0`) — Kaista A (`L1-02..L1-04`, `M10-04`, `M10-21`, `M11-01..07`)
  - `M11_ConversionPlaza` (`LobbyPlazaUpgradeService`): Kivetty `R = 54` studin keskusaukio & yhtenäiset kivilaattapolut (ei enää hajanaisia valkoisia palloja!), lämpimät lyhdyt & kukkalaatikot, **StarterPackPedestal** (pyörivä 3D Brainrot/Creator/Cosmic-muna + 60 s viiveellä ilmestyvä Starter Pack -nappi), **ServerBoostTotem** (`2x Server Luck` & `2x Server Cash` 15 min globaalit boostit), **VipGoldenLounge** (näkyvä kultakaari + 15 min VIP-aarrearkku + `3x` VIP Dance Pad), **PetFuseMachine** (`5× -> Golden 2.5×`, `5× Gold -> Rainbow 5.0×`), **DailySpinStand**, **FreeRewardsChest** (12-vaiheiset Playtime-lahjat) & **LobbyLeaderboards** (3 jättitaulua + Top-3 oikeat avatar-patsaat). Lisäksi 6 Scultalla validoitua `.glb`-maamerkkiä (`assets/models/`).
  - `ValleyHills`: 2-tasoiset nuppipintaiset (Studs) kanjoniseinät, 134 vuorottelevaa roikkuvaa blokkinurmiylitystä (`TurfOverhang`) ja 19 blokkipuuta molemmilla tasanteilla (`M10-21`)
  - `Plot_1..Plot_8`: `56×56` stud U-pihassa (`SpawnPad`, keskitetty pyöreä `PetEnclosure`-niittykehä, `CashCollector`, `OwnerSign`; etupihalla portin oikealla puolella 3 yksityiskohtaista Sci-Fi Bio-Pod `EggIncubator_1..3` -hautomoa `local X = -11.2/-18.8/-26.4, Z = -34.5` ja vasemmalla sivulla yksityiskohtainen Arcade/DJ Lv 1–6 `PlotTrainingPad` `local X = +18.5, Z = -36.5`, `M10-27`)
  - Keskusaukio & kaupat: `Shop_Legs`, `Shop_Gear`, `Board_EggIndex`, `HeroBunnyMonument` (Seisova **Patrik**-jänis + Kapustochka-salaattipalautus, `M10-12`), `GlobalMythicTimer`. Juoksualueelle spawnaa dynaamisesti 3D-salaatteja (`RunLettuces`, normal + Golden Lettuce) `TrackWaypoints`-reitin varrelle.
- `Workspace/World/BorderAndJumpZone` (`X = -180..+180`, `Z = -85..0`, `Y = 0`) & `Workspace/World/SkyRings` (`X = 0, Z = -45`) — Kaista B (`P1-02`, `M10-01`, `M10-05`)
  - `Z = 0`: Keltapunainen rajaviiva + `45` stud `OneWayReturnWall`
  - Siistitty hyppyalue: 1 iso keskitetty kultainen **Space Jump Launch Pad** (`X = 0, Z = -45`), 2× `EmptyReturnPad` (`X = ±105, Z = -18`), 2× `ChaserInterceptPad` (`X = ±76, Z = -68`), 8 avaruusbiomia dynaamisella `Sky` + `ClientSpaceBiomeBackdrop` -taustalla (*Sunny Meadow* → *The Multiverse*)
- `Workspace/World/EscapeTrack` (`Z = -125..-6 525`, 6 400 stud, **10 satunnaistettua teemabiomia** `Biome_01..10`, 3–4 leveästi erotettua kaistaa `±50` stud ilmavälillä, pakolliset WallRun-kuilut & yhtenäinen maadoitettu `Y = -36` maailmanlattia, ei leijuvia vesilaattoja, `M10-18..21`) & `Workspace/World/TrackWaypoints` (`Node_1..Node_256`) & `Workspace/World/ExtractionZone` (5 Tiered Portals, `1 280 m` välein) — Kaista C (`M10-02`, `M10-03`, `M10-10`, `M10-15`, `M10-18..21`)
  - Drop-In (`0, 95, -125` → `0, 22, -245`) → Entry Launch Plaza (`Z = -270`) → 10 × `640 m` satunnaistettua teemabiomia (`BiomeSlot_1..10`-attribuutit live-HUDille), 4 kiertävää kaistavariaatiota, Mid-Tier Convergence Hubit parittomien biomien lopussa & 5 Extraction-portaalia parillisten biomien lopussa (`1 280 m`, `2 560 m`, `3 840 m`, `5 120 m`, `6 400 m`).
  - Jokaisessa `ExtractionPortal`-osassa server-auktoritatiiviset attribuutit: `PortalTier`, `TierLabel`, `BiomeName`, `QualityMultiplier`, `RarityBoost`, `TierPrefix`, `HeatDurationMult`, `TrackDistanceStuds`, `AccentColor` + `22` stud `NoCampZone`.

### Törmäysryhmät (`PhysicsService`)
| Ryhmä | `OneWayReturnWall` | `SafeZone` | `InRun` | `AIGuard` | `DroppedEgg` |
|---|---|---|---|---|---|
| `SafeZone` | `false` | `false` | `false` | `false` | `false` |
| `InRun` | `true` | `false` | `false` | `false` | `false` |

### Tasapainovakiot (`GameConfig.luau`)
- Jahtaajat: `ChaserBaseSpeed = 52`, `ChaserMaxFlowSpeed = 72`.
- Kantaja: `CarrierBaseSpeed = 46`, `CarrierMaxFlowSpeed = 70` (painorangaistus → Flow-ketjutus & kaistanvaihdot ratkaisevat!).
- Parkour: `FlowDecayTime = 2.6`, `DropInSpeed = 58`, `DropInInvuln = 1.5`, `WallRunGravityScale = 0.14`, `WallStickForce = 35`, `WallKickCooldown = 0.25`, `SlideBoost = 15`, `SlideClearanceHeight = 3.2`. Erotettu `DASH [Q]` (etukeno proseduraalinen R15/R6-syöksyanimaatio + shokkiaaltorengas, nolla `HipHeight`-pudotusta) ja `SLIDE [C / Ctrl]` (matala baseball/parkour-liukuanimaatio + kipinät, `4.2`-stud `SlideGate`-yhteensopiva); vanhan pelin päällekkäinen pyöreä `MovementAbilityGui` Dash-nappi eristetty (`M10-17`).
- Steal PvP: `CarrierShieldsDefault = 1`, `CarrierShieldsMythic = 2`, `HitIFrames = 0.65`, `EggDropPickupDelay = 0.45`, `StumbleDuration = 0.55`, `NoCampMaxSeconds = 3.0`.
- AI-skaalaus: `SoloMaxPlayers = 2` (1–3 vartijaa), `MidMaxPlayers = 6` (1 vartija Epic+), `7+` = 0 vartijaa. Anti-spawn-kill (`M10-11`): vartijat spawnaavat `65` stud taaemmaksi `3.2 s` viiveellä ja kiihtyvät aluksi pehmeästi (`0.55x → 1.0x` `6.5 s` aikana). Space Jump Pad ei pomputa kosketuksesta — vain ajoitettu hyppyminipeli laukaisee avaruushyppyanimaation.
- **Ääniraita (`M10-24`, `M10-25`):** 8 virallisesti lisensoitua Roblox Creator Store -biisiä (`DistrokidOfficial`) dynaamisella crossfadella: Lobby (*LOFI Melodies in my head*), Jump/Escape Run **50/50-arvonta** (*ENTRY SPEED — Drift Phonk Beat* / *VANNILA | BRAZILIAN FUNK BEAT*) + 5 omaa funk/disco-biisiä tanssipadille (`DanceConfig`), automaattinen BGM-vaimennus tanssiessa sekä nuppipintainen `Music`-kytkin (`[M]`).
