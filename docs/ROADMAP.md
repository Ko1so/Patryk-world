# Toteutussuunnitelma (Roadmap) — 3 hengen rinnakkainen tiimi

Tämä roadmap on suunniteltu niin, että **kaikki 3 tiimin jäsentä voivat työskennellä samaan aikaan alusta loppuun** ilman toistensa odottelua tai Git-konflikteja. Salaisuus on lyhyt **Vaihe 0 (sopimuslukitus)**, jonka jälkeen kukin omistaa selkeästi omat kansionsa ja rajapintansa.

---

## 1. Tiimin vastuujako (3 rinnakkaista kaistaa)

| Rooli | Päävastuu | Omistetut polut (ei päällekkäisyyksiä) | Miten testaa itsenäisesti? |
|---|---|---|---|
| **Henkilö A — Server & Systems** | Pelilogiikka, DataStore, tilanhallinta, parkour-serveri, PvP-häirintä & gadgetit, instanssoitu boss-logiikka, Boss Rush & talous (kengät, aseet, petit) | `src/server/**`, `src/shared/**` (sopimusmuutokset yhdessä) | Minimaalinen greybox-testirata Studiossa + 2 pelaajan Local Server -testit & konsolilokit |
| **Henkilö B — Client, UI & Feel** | HUD, Auto/Free Aim & ampuminen, liikekyvyt & knockback-fysiikka, paikallinen boss-renderöinti & hyökkäykset, kauppa-/varuste-UI, pet-visuaalit, äänet & VFX | `src/client/**`, `assets/raw/**` | `StateController`:n paikallinen `MockState`-tila (1:1 `Types.luau`:n kanssa) ennen serverin liittämistä |
| **Henkilö C — World & 3D Assets** | Lobby, World 1 & 2 parkour- ja boss-radat, saumattomat siirtymät, `CollectionService`-tagit, Sculta + Blender `.glb`-mallit (bossit, aseet, kengät, petit, gadgetit) | `assets/sculta/**`, `assets/models/**`, Studio `Workspace` (Team Create / `.rbxm`) | Rakentaa kentät `ARCHITECTURE.md`:n tag-sopimuksella; validoi mallit `validate_glb.py`:llä ja Studio Playtestin hyppy-/vauhtitesteillä |

### Kultaiset säännöt 3 hengen työnkulkuun
1. **Sopimus ensin:** `src/shared/Types.luau`, `Remotes.luau` ja `ARCHITECTURE.md`:n `CollectionService`-tagit ovat tiimin yhteinen rajapinta. Jos joku haluaa muuttaa niitä, ilmoittaa heti muille.
2. **Omat Git-branchit:** `feat/a-<aihe>`, `feat/b-<aihe>`, `feat/c-<aihe>` → merge `main`-branchiin jokaisen sprintin integraatiopisteessä.
3. **Ei `.rbxl`-konflikteja Gitissä:** Henkilö C tekee kentät joko **Roblox Team Createssa** (suositeltu: A ja B synkkaavat oman Argon/Rojo-koodinsa samaan paikkaan) tai erillisinä malleina (`Lobby.rbxm`, `World1.rbxm`, `World2.rbxm`).
4. **Laatuportti ennen mergeä:** Koodin tekijät (A & B) ajavat aina `./scripts/check.ps1` (0 virhettä, 0 formatointieroa), ja C ajaa `validate_glb.py` jokaiselle `.glb`-mallille.

---

## 2. Rinnakkainen eteneminen

```mermaid
flowchart LR
    S0["Vaihe 0: Yhteinen sopimuslukitus (30-60 min)"]
    S0 --> A1["A: Core + Parkour + PvP/Gadgets"]
    S0 --> B1["B: State + HUD + Aim/Weapons + Movement"]
    S0 --> C1["C: Greybox Lobby + World 1 Parkour + Ekat 3D:t"]
    A1 --> M1["Integraatio 1: Pelattava Parkour & PvP Slice"]
    B1 --> M1
    C1 --> M1
    M1 --> A2["A: BossService + Shop (Kengät/Aseet/Petit)"]
    M1 --> B2["B: BossClient + Shop/Gear UI + PetVisuals"]
    M1 --> C2["C: World 1 Boss-rata + Lobby-kioskit + World 1 GLB:t"]
    A2 --> M2["Integraatio 2: Boss Fight + Saumaton World 2 + Gear"]
    B2 --> M2
    C2 --> M2
    M2 --> A3["A: Boss Rush + World 2 Data + QA"]
    M2 --> B3["B: Boss Rush UI + VFX/Audio + Mobile Polish"]
    M2 --> C3["C: World 2 Parkour & Boss + World 2 GLB:t"]
    A3 --> M3["Integraatio 3: MVP Valmis"]
    B3 --> M3
    C3 --> M3
```

---

## Vaihe 0 — Yhteinen sopimuslukitus (30–60 min, tehdään ensin)
**Tavoite:** Lukitaan jaetut tyypit, rajapinnat ja `CollectionService`-tagit `main`-branchiin, jotta kaikki 3 voivat lähteä heti omille kaistoilleen.

- [ ] **Henkilö A (vetää) + B & C (katselmoivat):**
  - Täydennetään `src/shared/Types.luau` (pelaajadata, tilat `Lobby | Parkour | BossFight | BossRush`, ase-, kenkä-, pet-, gadget- ja boss-tyypit), `src/shared/Config.luau` ja `src/shared/Remotes.luau`.
  - Luodaan alustavat `src/shared/Data/Worlds.luau`, `Shoes.luau`, `Weapons.luau`, `Pets.luau`, `Gadgets.luau` ja `Bosses.luau` (vähintään World 1 & World 2 perusarvot ja loottitaulukot).
  - Lukitaan liike- ja tagisopimus `ARCHITECTURE.md`:hen: yhtenäinen `Humanoid.UseJumpPower = false` (`JumpHeight`) sekä C:n tagit (`Checkpoint`, `KillBrick`, `SpeedPad`, `BouncePad`, `Coin`, `ItemBox`, `BossTrigger`, `BossLoopStart`, `BossLoopEnd`, `WorldPortal`, `BossRushPortal`).
- [ ] A ajaa `./scripts/check.ps1` → push `main`:iin → **B ja C pullaavat `main`:n ja kaikki 3 aloittavat Sprintti 1:n yhtä aikaa!**

---

## Sprintti 1 — Pelattava Parkour & PvP-häirintä Vertical Slice (3 kaistaa yhtä aikaa)
**Tavoite:** Ensimmäinen alusta loppuun pelattava parkour- ja PvP-silmukka (Lobby → World 1 parkour → kolikot, turbo & banaaninkuori → toisen pelaajan tönäisy aseella → paluu Lobbyyn milloin tahansa).

### Henkilö A — Server (`feat/a-vertical-slice`)
- [ ] `PlayerDataService.luau` (DataStore retry + dirty-flag + Studio-fallback + `ProfileUpdated`-sync).
- [ ] `PlayerStateManager.luau` (`Lobby` / `Parkour` / `BossFight` / `BossRush` -tilasiirtymät ja turvalliset teleportit, "Takaisin Lobbyyn" -pyyntö).
- [ ] `StatService.luau` (keskitetty `WalkSpeed`- ja `JumpHeight`-laskenta: `(Base + ShoeBonus + PetBonus) * ActiveBuffMultiplier`).
- [ ] `ParkourService.luau` (`CollectionService`-mekaniikat: checkpointit, `KillBrick`-palautus, `SpeedPad`, `BouncePad`, kolikot, `WorldPortal`).
- [ ] `CombatAndGadgetService.luau` (aseen PvP-osumavalidointi & anti-stunlock-cooldown → lähettää kohteelle `ApplyDisruption`-tönäisyn/hidastuksen; `ItemBox`-poiminta + 2 ensimmäistä gadgettia: **Turbo Boost** ja **Banaaninkuori**).
- [ ] Päivitä `src/server/init.server.luau` elinkaariboottaukselle (`Init` → `Start`).

### Henkilö B — Client & UI (`feat/b-vertical-slice`)
- [ ] `StateController.luau` (kuuntelee `ProfileUpdated` + kytkimellä toimiva `MockState`-tila itsenäistä UI-testausta varten).
- [ ] `HudController.luau` (kolikot, aktiivinen gadget-slotti + mobiilinappi, speedrun-ajastin, `Auto Aim / Free Aim` -kytkin, "Lobby"-pikanappi).
- [ ] `MovementController.luau` (vastaanottaa `ApplyDisruption`-tapahtumat ja toteuttaa tönäisyn `AssemblyLinearVelocity`:llä, banaaniliukastumisen ja hetkellisen hidastuksen sulavasti).
- [ ] `WeaponAndAimController.luau` (oletuksena mobiiliystävällinen **Auto-Aim / Lock-On** lähimpään sektoriin, PC:lle valinnainen **Free Aim** -hiiritähtäys; ampuminen, ammus-VFX ja gadgetin aktivointi `E`-näppäimellä).
- [ ] `src/client/init.client.luau` elinkaariboottaus.

### Henkilö C — World & 3D (`feat/c-vertical-slice`)
- [ ] Rakenna greybox `Workspace.Lobby` (`SpawnLocation`, World 1 -portaali `WorldPortal`-tagilla, tilavaraukset kaupoille ja Boss Rush -portaalille).
- [ ] Rakenna greybox `Workspace.Worlds.World1` parkour-osuus (checkpointit, `KillBrick`-rotkot, `SpeedPad`-vauhtiraidat, oikoreittihypyt, `Coin`-rivit, `ItemBox`-laatikot ja `BossTrigger` radan lopussa).
- [ ] Aloita ensimmäiset 3D-mallit Scultalla (`assets/sculta/`): **ItemBox**, **Banaaninkuori**, **Aloitusase & -kengät** sekä **World 1 Lohikäärmebossi**.

### Integraatiopiste 1 (Merge Gate)
- [ ] A & B mergeävät `main`:iin (`./scripts/check.ps1` = 0 virhettä), B kytkee `MockState = false`, Argon/Rojo synkataan C:n kenttään.
- [ ] **2 pelaajan Playtest:** Molemmat juoksevat World 1 -rataa → aseella osuminen tönäisee/hidastaa toista (Auto-Aim & PC Free Aim toimivat) → banaaninkuori liukastuttaa perässä tulevan → turbo antaa nopeusbuustin → putoaminen palauttaa checkpointille → Lobby-nappi toimii mistä tahansa.

---

## Sprintti 2 — Juokseva Boss Fight, Saumaton Siirtymä & 3 Kehityspilaria (3 kaistaa yhtä aikaa)
**Tavoite:** Cuphead-henkinen pelaajakohtainen boss-instanssi World 1:n lopussa, bossin kaato pudottaa lootit ja avaa saumattoman reitin World 2:een, ja kaikki 3 kehityskohdetta (**Kengät, Aseet, Petit**) toimivat Lobbyssa.

### Henkilö A — Server (`feat/a-boss-and-progression`)
- [ ] `BossService.luau` (pelaajakohtainen boss-instanssi ilman serverinvaihtoa: HP, vaiheet, RNG-seed, ampumis-DPS:n validointi, boss-osumien käsittely, loottidropit + `UnlockedWorlds["World2"] = true` ja portin avaus).
- [ ] `ShopService.luau` (Kenkien, Aseiden ja Petien osto, boss-droppien lisääminen inventaarioon, equip/unequip sekä `EquippedGearSync` muille pelaajille).
- [ ] Kytke petien passiivibonukset (kolikko-/loottikerroin, lisä-DPS bossiin) `StatService`:en ja `BossService`:en.
- [ ] Lisää loput gadgetit `CombatAndGadgetService`:en (**Shockwave**-tönäisy, **Suojakilpi**, **Kolikkomagneetti** ja **Savupommi**).

### Henkilö B — Client & UI (`feat/b-boss-shop-pets`)
- [ ] `BossClientController.luau` (renderöi pelaajan oman World 1 -lohikäärmebossin juoksuradan edessä, pyörittää ennakoitavia hyökkäyksiä — tulipallot, vaakalaserin varoitus + pyyhkäisy — tarkistaa osumat pelaajaan, näyttää Boss HP -palkin ja käsittelee boss-radan saumattoman silmukoinnin, jos bossi ei kaadu kerralla).
- [ ] `ShopInventoryController.luau` (Lobbyn ja HUDin varustevalikko 3 välilehdellä: **Kengät**, **Aseet**, **Petit** — stat-vertailu, osto ja equip).
- [ ] `PetVisualController.luau` (kuuntelee `EquippedGearSync`, renderöi varustetut petit kevyellä `RenderStepped` CFrame-lerpillä + visuaalinen apulaukaus bossia kohti).
- [ ] Laajenna `MovementController.luau` kenkien erikoiskyvyillä (**Double Jump** / **Air Dash**) + toast-ilmoitukset (`ToastNotification`: loottidrop, uusi maailma avattu).

### Henkilö C — World & 3D (`feat/c-boss-track-and-models`)
- [ ] Rakenna World 1 **Boss-juoksurata** (`BossTrigger` → väisteltäviä esteitä ja hyppyjä sisältävä silmukoituva osuus `BossLoopStart`/`BossLoopEnd` → saumaton portti suoraan World 2:n alkuun).
- [ ] Rakenna Lobbyyn **Kenkä-, Ase- ja Pet-kioskit** (`ProximityPrompt` + selkeät kyltit), **Boss Rush** -portaali ja World 2 -portaali.
- [ ] Viimeistele Blenderissä ja validoi (`validate_glb.py`) World 1 -mallit: **World 1 Lohikäärmebossi**, **3 kenkäparia**, **3 asetta**, **3 World 1 -pettiä** ja **gadget-mallit** → tuo Studioon.

### Integraatiopiste 2 (Merge Gate)
- [ ] **2 pelaajan Playtest:** Molemmat juoksevat yhtä aikaa World 1 boss-osuuteen ja taistelevat omia instanssoituja lohikäärmeitään vastaan häiritsemättä toisiaan → bossin kaato antaa lootin ja päästää saumattomasti World 2:n alkuun → Lobbyn kengät nostavat nopeutta/hyppyä ja avaavat Double Jumpin, ase nostaa boss-DPS:ää, petti seuraa ja kasvattaa loottia → DataStore säilyttää kaiken.

---

## Sprintti 3 — World 2, Boss Rush Mode, Polish & MVP QA (3 kaistaa yhtä aikaa)
**Tavoite:** World 2 kokonaisuudessaan omalla bossillaan, **Boss Rush** -pelitila boss-loottien farmaamiseen, viimeistelty ääni-/VFX-fiilis, mobiiliohjaimet ja julkaisuvalmis MVP.

### Henkilö A — Server & QA (`feat/a-bossrush-world2-qa`)
- [ ] Lisää **Boss Rush Mode** `BossService`:en (kaikki avatut bossit peräkkäin tai yksittäisen bossin valinta farmausta varten; kasvava loottikerroin ja harvinaisten boss-droppien todennäköisyys putken mukaan).
- [ ] Lisää `MovingPlatform`-tuki `ParkourService`:en (keskitetty `BulkMoveTo`) + Speedrun PB-aikojen tallennus ja `leaderstats`.
- [ ] Viimeistele World 2:n kenkien, aseiden, petien ja bossin tasapainotusdata.
- [ ] Tietoturva- ja rajatarkistus (kaikki Remotet: `typeof`, `NaN/inf`, ampumis- ja gadget-cooldownit, etäisyysrajat) + 2 pelaajan multi-client-testi (`robloxstudio-pro`).

### Henkilö B — Client Polish (`feat/b-bossrush-polish-mobile`)
- [ ] `BossRushController.luau` / UI (Boss Rush -valikko Lobbyssä, aaltolaskuri, aktiivinen loottikerroin, palkintoruutu).
- [ ] Lisää World 2 -bossin omat hyökkäyskuviot `BossClientController.luau`:hun.
- [ ] `FeedbackController.luau` (kameran dynaaminen FOV-venytys turbossa, osuma-, tönäisy-, liukastumis-, boss-hyökkäys-, osto- ja voittoäänet sekä kevyet partikkeliefektit).
- [ ] Mobiili- ja tabletti-UI-skaalauksen ja kosketusnappien (Hyppy, Ampuminen, Gadget, Dash) tarkistus (`robloxstudio-pro` device matrix).

### Henkilö C — World 2 & Final 3D (`feat/c-world2-and-polish`)
- [ ] Rakenna `Workspace.Worlds.World2` (vaativampi parkour-rata liikkuvilla `MovingPlatform`-alustoilla ja kenkäoikoreiteillä + World 2:n oma juokseva boss-rata).
- [ ] Rakenna/viimeistele **Boss Rush -areenarata** (teemaa vaihtava tai modulaarinen boss-suora).
- [ ] Tuota & validoi loput `.glb`-mallit: **World 2 Bossi**, **World 2 harvinaiset boss-dropit** (erikoiskenkä, -ase, -pet), **Lobbyn portaalikehykset ja somisteet**.
- [ ] Valaistus, taivas (`Lighting`) ja visuaalinen yhtenäisyys Lobbyyn, World 1:een ja World 2:een.

### Integraatiopiste 3 — MVP Release Candidate
- [ ] `./scripts/check.ps1` → 0 virhettä, 0 formatointieroa.
- [ ] Täysi läpipeluu 1 & 2 pelaajalla: Lobby → World 1 (parkour + PvP-häirintä) → World 1 Boss → saumaton siirtymä World 2:een → World 2 Boss → Kengät/Aseet/Petit → Boss Rush -farmi → uudelleenkäynnistys säilyttää kaiken.
- [ ] Suorituskykyprofilointi (`robloxstudio-pro`): 0 konsolivirhettä, ei frame-piikkejä boss-taisteluissa PC:llä tai mobiililla.

---

## Sprintti 4 — Daily-järjestelmät, Leaderboardit, Uudet Gadgetit, World 3 & Visuaalinen Juice (3 kaistaa yhtä aikaa)
**Tavoite:** Lisätään pitkäkestoinen koukku (Daily Quests, 24 h Daily Wheel, Globaalit Speedrun- & Boss Rush -leaderboardit), 2 uutta PvP-gadgettia (**Koukku** & **Paikanvaihto**), uusi **World 3 (Cosmic Lava Citadel)** + **`World3Titan`-bossi** sekä näyttävät particle- ja UI-efektit (**vauhtiviivat juostessa / turbossa**, trailit, damage-numerot).

### Henkilö A — Server (`feat/a-sprint4-*`)
- [ ] **`S4-01`:** `DailyQuestService.luau` (päivittäiset tehtävät: kolikot, PvP-osumat, boss-kaadot + lunastus), `DailyWheelService.luau` (24 h onnenpyörä server-RNG-palkinnoilla: kolikot & harvinaiset varusteet/petit) + `src/shared/Data/DailyRewards.luau`.
- [ ] **`S4-04`:** `LeaderboardService.luau` (`OrderedDataStore` Top-10 Speedrun & Boss Rush -listat + Studio-fallback) & `PvpSpecialGadgetsService.luau` (**Koukku / `GrappleHook`** & **Paikanvaihto / `PositionSwap`** anti-stunlock- ja suojakilpituella).
- [ ] **`S4-07`:** **World 3 (`Cosmic Lava Citadel`)** & **`World3Titan`** -bossidata (`Worlds.luau`, `Bosses.luau`, `Shoes.luau`, `Weapons.luau`, `Pets.luau` + `BossService` World 2 → World 3 -avausketju, 4 500 HP 3-vaiheinen bossi ja harvinaiset World 3 -dropit).

### Henkilö B — Client, UI & Juice (`feat/b-sprint4-*`)
- [ ] **`S4-02`:** `SpeedLinesAndJuiceController.luau`, `SpeedLinesView.luau` & `DamageNumberView.luau` — näytön reunojen **juoksu-vauhtiviivat (anime speed lines)** nopeuden ja turbon mukaan, kenkien jalkapöly/trail-partikkelit, kolikko-/osumapartikkelit, bossin floating damage-numerot & kevyt camera shake.
- [ ] **`S4-05`:** `DailyHubController.luau`, `DailyWheelView.luau` & `DailyQuestView.luau` — animoitu **Daily Wheel** -onnenpyörä voittokonfeteilla + **Daily Quests** -tehtäväkortit lunastusnapeilla.
- [ ] **`S4-08`:** `LeaderboardController.luau`, `LeaderboardView.luau` + `World3Titan`-bossin hyökkäyskuviot (laavapilarit + meteorisade) ja Grapple/Swap-VFX.

### Henkilö C — World 3 & 3D (`feat/c-sprint4-*`)
- [ ] **`S4-03`:** `World3Builder.luau` (`Workspace.Worlds.World3` — Cosmic Lava Citadel parkour liikkuvilla alustoilla, kenkäoikoreiteillä, `BossTrigger` `World3Titan` + boss-rata + Lobbyn `DailyWheelStand` & `LeaderboardBoard` -rakenteet).
- [ ] **`S4-06`:** Sculta 3D Paketti 4: `world3_titan_boss.glb` + `daily_wheel_stand.glb` (`validate_glb.py` PASS).
- [ ] **`S4-09`:** Sculta 3D Paketti 5: `world3_titan_weapon.glb` + `world3_lava_shoes.glb` + World 3 -valaistus & loppu-QA.

---

## Sprintti 5 — Patrik & Kapustochka, 100 % Englanti, Phonk Audio, Pet Fusion/Rebirth, PB Ghost & World 4 (3 kaistaa yhtä aikaa)
**Tavoite:** Tuodaan *Patrik Worldin* oma meemi-identiteetti (`docs/PATRYK_STUDY.md`) täyteen loistoonsa 100 % englanninkielisenä, rakennetaan Speed Run 4 -flown päälle **Phonk/Funk-äänimoottori**, **Kapustochka-keräily & seisova Patrik kaikkiin maailmoihin**, **Pet Fusion (Shiny/Golden) + Rebirth & Trails**, **Speedrun PB Ghost** sekä surreaali **World 4: Infinite Kapustochka (Bass Dimension)** salabosseineen (`World4PatrikMirror`).

### Aalto 11 (Valmis)
- [x] **`S5-01` (Kaista A):** Speed Run 4 Flow & Non-Stop Momentum Parkour (`BaseWalkSpeed = 26`, `BaseJumpHeight = 9.2`, `FlowMomentumService`, `FlowParkourController`).

### Aalto 12 (Kaikki 3 kaistaa `READY` heti)
- [ ] **`S5-02` (Kaista A):** `KapustochkaService` + `PatrikQuests.luau` + 100 % englanninkielinen `src/shared/Data/*.luau` -käännös.
- [ ] **`S5-03` (Kaista B):** `PhonkAudioController` (tilakohtainen Phonk/Funk-musiikki + rytmiin synkatut *"Patrik!"* / *"Kapustochka!"* -dropit + mute-nappi) + 100 % englanninkielinen UI-käännös.
- [ ] **`S5-04` (Kaista C):** Seisova Patrik & kerättävät `Kapustochka`-kaalit (myös Golden-oikoreitit) World 1–3:een + 100 % englanninkieliset kyltit.

### Aalto 13 (Pet Fusion, Rebirth/Trails, PB Ghost & World 4)
- [ ] **`S5-05` (Kaista A):** `PetCraftAndRebirthService` (Shiny/Golden Pet Fusion + Rebirth-kertoimet + Trails) & `SpeedrunGhostService` (PB-haamupolun tallennus).
- [ ] **`S5-06` (Kaista B):** `CraftRebirthView`/`Controller` (Pet Fusion, Rebirth, Trails), `SpeedrunGhostController` (live neon-haamujuoksija + PB Delta) & `PatrikMemeBannerView`.
- [ ] **`S5-07` (Kaista C):** `World4Builder` (**Infinite Kapustochka / Bass Dimension**) + Lobbyn `World4Portal` & `CraftRebirthStand`.

### Aalto 14 (Salabossi, 3D Paketti 6 & Loppu-QA)
- [x] **`S5-08` (Kaista A):** World 4 Data, salabossi `World4PatrikMirror` (7 000 HP, 3 vaihetta, myyttiset dropit) & World 1–4 progressio-QA.
- [x] **`S5-09` (Kaista B):** `World4PatrikMirror` client-hyökkäyskuviot, yhtenäistetty `Camera.FieldOfView` (bass-pulssi) & lopullinen englanti/mobiili-QA.
- [x] **`S5-10` (Kaista C):** Sculta 3D Paketti 6 (`world4_mirror_boss.glb`, `kapustochka_blaster.glb`, `king_patrik_pet.glb`, `bass_subwoofer_pad.glb`).

---

## Sprintti 6 — LiveOps Events, Flawless Titles, Promo Codes, High-Detail Boss Sprites/Models & Speed Run 4 QA (3 kaistaa yhtä aikaa)
**Tavoite:** Viedään peli julkaisutasolle: integroidaan uusi 0-checkpoint **Speed Run 4** -maailmapäivitys saumattomasti **Flawless Run** -komboihin ja **deadpan-pelaajatitteleihin**, päivitetään kaikkien 4 bossin **spritet, rigit ja 3D-mallit** selvästi yksityiskohtaisemmiksi, ja lisätään **Server-wide Live Events (*Kapustochka Rain* / *2x Phonk Fever*)** sekä **Promo Codes** -lunastusjärjestelmä.

### Aalto 15 (Kaikki 3 kaistaa `READY` heti)
- [ ] **`S6-01` (Kaista A):** Speed Run 4 Integration QA, Flawless Run Streak & Player Titles/Achievements Server (`TitlesAndAchievements.luau`, `AchievementAndTitleService.luau`, `StageService.luau`, `FlowMomentumService.luau`).
- [ ] **`S6-02` (Kaista B):** High-Detail Boss Sprites & Procedural Rig Overhaul (`BossModelFactory.luau`, `BossClientController.luau`, `BossHudView.luau` — tarkat boss-rigit + HUD-muotokuvaspritet kaikille 4 bossille).
- [ ] **`S6-03` (Kaista C):** High-Detail Sculta 3D Boss Asset Upgrade (kaikki 4 `.glb` bossimallia tarkemmiksi) & Lobbyn `CodesTitlesStand`-kioski (`LobbyBuilder.luau`).

### Aalto 16 (Live Events, Promo Codes, LiveOps UI & Boss Arena Polish)
- [x] **`S6-04` (Kaista A):** Server-Wide Live Events (*Kapustochka Rain* / *2x Phonk Fever*) & Promo Codes Service (`PromoCodes.luau`, `LiveEventService.luau`, `PromoCodeService.luau`).
- [ ] **`S6-05` (Kaista B):** Live Event Banner, Titles/Achievements Modal & Promo Codes Redemption UI (`LiveEventBannerView.luau`, `CodesAndTitlesView.luau`, `LiveOpsController.luau`).
- [ ] **`S6-06` (Kaista C):** Boss Arena Visual Polish & Speed Run 4 Collectible/Boss Anchor Verification (`World1BossTrackBuilder.luau`, `World4Builder.luau`, `SpeedRunMapBuilder.luau`).

---

## Sprintti 7 — Random Pet Egg Spawns, Dynaamiset & Vaikeammat Esteet, Tilavampi Lobby & Avarat Boss-areenat (`M7`, Aalto 17)
**Tavoite:** Vastataan suoraan live-pelitestipalautteeseen: maailmoihin spawnaa satunnaisia **Pet Egg** -munia, radoille lisätään **dynaamisia satunnaisesteitä & kovempaa haastetta**, ja sekä **Lobby-saari** että **kaikki Boss-areenat** avarretaan reilusti tilavammiksi (`60–72` stud).

### Aalto 17 (3 kaistaa, nolla tiedostokonfliktia)
- [ ] **`S7-01` (Kaista A):** `PetEggs.luau` + `PetEggSpawnService.luau` (satunnaiset Pet Egg -spawnit World 1–4:ään & kuoriutuminen) + `RandomObstacleService.luau` (satunnaisesti kiertävät, vaikeusasteeltaan skaalautuvat dynaamiset esteet World 1–4 -radoille `BulkMoveTo`:lla).
- [ ] **`S7-02` (Kaista B):** `PetEggHatchView.luau` (kuoriutumisanimaatio) + `BossClientController.luau` leveiden `60–72` studin boss-areenoiden hyökkäysskaalaus.
- [ ] **`S7-03` (Kaista C):** Paljon tilavampi Lobby-saari (`LobbyBuilder.luau`, ~1.7×), 60–72 studin levyiset Boss-areenat (`World1BossTrackBuilder`, `World2..4Builder`, `BossRushArena`) sekä haastavammat World 2–4 -tasot (`SpeedRunMapBuilder.luau`).

---

## TeamSync-tehtäväjono (`docs/tasks.json`)

Koko roadmap on purettu koneelliseksi, nollakonfliktiseksi tehtäväjonoksi tiedostoon [docs/tasks.json](tasks.json) (17 aaltoa, 47 tehtävää):

| Aalto | Vaihe | Kaista A (Server) | Kaista B (Client/UI) | Kaista C (World & 3D) |
|---|---|---|---|---|
| **Aalto 1** | Vaihe 0 | **`S0-01`** Sopimuslukitus, auto-loaderit & perusdata *(avaa kaikki 3 kaistaa)* | *(odottaa `S0-01`)* | *(odottaa `S0-01`)* |
| **Aalto 2** | Sprintti 1 | **`S1-01`** `PlayerDataService` + `PlayerStateManager` + `StatService` | **`S1-02`** `UIConfig` + `StateController` + `HudController` + `ToastView` | **`S1-03`** Greybox `LobbyBuilder` + `World1ParkourBuilder` |
| **Aalto 3** | Sprintti 1 | **`S1-04`** `ParkourService` + `CombatAndGadgetService` (PvP, Turbo, Banaani) | **`S1-05`** `MovementController` + `WeaponAndAimController` (Auto/Free Aim) | **`S1-06`** Sculta 3D: ItemBox, Banaani, Aloitusase & -kengät |
| **Aalto 4** | Sprintti 2 | **`S2-01`** `BossService` (Instanssoitu bossi, loot, World 2 -avaus) | **`S2-02`** `BossClientController` + `BossHudView` (W1 Lohikäärme) | **`S2-03`** `World1BossTrackBuilder` + Lobby-kioskit & BossRushPortal |
| **Aalto 5** | Sprintti 2 | **`S2-04`** `ShopService` (Kengät/Aseet/Petit) + loput 4 gadgettia | **`S2-05`** `ShopInventory` UI + `PetVisuals` + Double Jump / Air Dash | **`S2-06`** Sculta 3D: `world1_dragon_boss.glb` + `world1_gear_pet.glb` |
| **Aalto 6** | Sprintti 3 | **`S3-01`** Boss Rush Mode + `MovingPlatform` (`BulkMoveTo`) + PB/`leaderstats` | **`S3-02`** `BossRushController` UI + W2 Mecha -hyökkäykset | **`S3-03`** `World2Builder` + `BossRushArena` + `LightingPresetService` |
| **Aalto 7** | Sprintti 3 | **`S3-04`** `RateLimitGuard`, tietoturva-auditointi & 2p multi-client QA | **`S3-05`** `FeedbackController` (FOV/SFX/VFX) & mobiili-QA | **`S3-06`** Sculta 3D: `world2_mecha_boss.glb` + `hyper_rail_weapon.glb` |
| **Aalto 8** | Sprintti 4 | **`S4-01`** `DailyQuestService` + `DailyWheelService` + `DailyRewards` | **`S4-02`** `SpeedLinesAndJuiceController` (vauhtiviivat, partikkelit, damage-numerot) | **`S4-03`** `World3Builder` (Cosmic Lava Citadel + Lobby Wheel/Leaderboard) |
| **Aalto 9** | Sprintti 4 | **`S4-04`** `LeaderboardService` (`OrderedDataStore`) + `GrappleHook` & `PositionSwap` | **`S4-05`** `DailyHubController` + `DailyWheelView` + `DailyQuestView` | **`S4-06`** Sculta 3D: `world3_titan_boss.glb` + `daily_wheel_stand.glb` |
| **Aalto 10** | Sprintti 4 | **`S4-07`** World 3 Data & `World3Titan` 3-vaiheinen bossi + harvinaiset dropit | **`S4-08`** `LeaderboardController` UI + W3 Titan -hyökkäykset & Grapple/Swap VFX | **`S4-09`** Sculta 3D: `world3_titan_weapon.glb` + `world3_lava_shoes.glb` |
| **Aalto 11** | Sprintti 5 | **`S5-01`** Speed Run 4 Flow & Non-Stop Momentum (`FlowMomentumService` + `FlowParkourController`) | *(valmis / vapaa)* | *(valmis / vapaa)* |
| **Aalto 12** | Sprintti 5 | **`S5-02`** `KapustochkaService` + `PatrikQuests` + 100 % English Data | **`S5-03`** `PhonkAudioController` + 100 % English UI Sweep | **`S5-04`** Standing Patrik + `Kapustochka` Collectibles (W1–W3) + English Signs |
| **Aalto 13** | Sprintti 5 | **`S5-05`** `PetCraftAndRebirthService` + `SpeedrunGhostService` | **`S5-06`** `CraftRebirth` UI + `SpeedrunGhostController` + `PatrikMemeBannerView` | **`S5-07`** `World4Builder` (Infinite Kapustochka) + Lobby World 4 & Craft Stand |
| **Aalto 14** | Sprintti 5 | **`S5-08`** World 4 Data + `World4PatrikMirror` Boss + W1–W4 QA | **`S5-09`** `World4PatrikMirror` Attacks + Unified FOV + Final English/Mobile QA | **`S5-10`** Sculta 3D Paketti 6: Mirror Boss, Kapustochka Blaster, King Patrik Pet & Subwoofer |
| **Aalto 15** | Sprintti 6 | **`S6-01`** Speed Run 4 QA + Flawless Streak + Titles/Achievements Server | **`S6-02`** High-Detail Boss Sprites/Rigs (`BossModelFactory` + `BossHudView`) | **`S6-03`** High-Detail Sculta 3D Boss Upgrades (W1–W4) + Lobby `CodesTitlesStand` |
| **Aalto 16** | Sprintti 6 | **`S6-04`** Live Events (*Kapustochka Rain* / *2x Phonk Fever*) + `PromoCodeService` | **`S6-05`** Live Event Banner + Codes & Titles Modal (`LiveOpsController`) | **`S6-06`** Boss Arena Polish + Speed Run 4 Collectible/Boss Anchors |
| **Aalto 17** | Sprintti 7 | **`S7-01`** Random Pet Egg Spawns + Dynamic Harder Obstacles (`PetEggSpawnService`, `RandomObstacleService`) | **`S7-02`** `PetEggHatchView` + Wide Boss Arena Attack Scaling | **`S7-03`** Spacious Lobby (~1.7×), Giant Wide Boss Arenas (60–72 stud) & Harder Stages |

---

## PUPUPOMPPU MVP v2 — Pelityylin Pivot (Steal an Egg -kilpailija, `M8`, Aallot 18–22)

**Uusi selkeä 3 kaistan jako (nolla tiedostokonfliktia, katso koko speksi [docs/PUPUPOMPPU_SPEC.md](PUPUPOMPPU_SPEC.md)):**
- **Kaista A — LOBBY (`Safe Home & Extraction`):** 8 turvallista tonttia (`Plot_1..8`), munahautomot, petti-aitaus, `CashCollector` (8 min katto + 2x Heat), kaupat (`Shop_Legs`, `Shop_Gear`, `Board_EggIndex`, Global Mythic Timer), `ExtractionZone` + `NoCampZone`, `UpdateAsync`-persistenssi, Lobby UI & Client LOD.
- **Kaista B — HYPPY (`Sky Heist & Steal an Egg PvP`):** Yksisuuntainen rajaviiva (`Z = 0`), R15-suojattu `CollisionService`, 8 `BouncePad`, 2 `EmptyReturnPad`, 3 `ChaserInterceptPad`, 4 `SkyRings`-tasoa (`Y = 150 / 420 / 900 / 1650`), `BounceAndEggService`, `CombatAndStealService` (`CarrotBat`, `StickyCabbage`, kilvet, `FloorY + 3` pudotus, Combat Log / Void Fall) & `HeistJuiceController`.
- **Kaista C — JUOKSU (`Tachyon Flow & CFrame-AI`):** 850 studin hevosenkenkäsilmukkarata (Drop-In, 110° 32-segmentin kovera kaariseinä, `4.2` stud `SlideGate`, `2.8` stud `VaultBlock`, `FallbackFloor`, 3-haarainen loppusuora) + 45 synkattua `TrackWaypoints`-solmua, `ParkourEngine` (`MovementController`, `SurfaceScanner`, `CameraEngine`, `SpeedVFX`), fysiikkavapaa CFrame-AI (`ThreatDirectorService` + `AIGuardRenderer`) & `AntiCheatService`.

| Aalto | Vaihe | Kaista A — LOBBY | Kaista B — HYPPY & STEAL PvP | Kaista C — JUOKSU & CFRAME-AI |
|---|---|---|---|---|
| **Aalto 18** | Vaihe 0 | **`P0-01` (Shared):** `default.project.json` Workspace-suojaus, `Janitor`, `GameConfig`, `EggConfig`, `LegUpgradeConfig`, `ToolConfig`, `Remotes`, `PupupomppuTypes` & `tools/BuildWorld.luau` *(avaa heti kaikki 3 kaistaa)* | *(odottaa `P0-01`)* | *(odottaa `P0-01`)* |
| **Aalto 19** | Maailma 3D | **`P1-01`** `LobbyWorldBuilder` (8 tonttia, kaupat, Mythic-taulu, 3 Extraction-portaalia + NoCampZonet) | **`P1-02`** `JumpAndSkyWorldBuilder` (Z=0 OneWayWall, Bounce/EmptyReturn/Intercept, 4 SkyRings) + `CollisionService` | **`P1-03`** `EscapeTrackWorldBuilder` (850-stud Tachyon Flow -silmukka, 110° kaariseinä & 45 `TrackWaypoints`) |
| **Aalto 20** | Server | **`P2-01`** `PlotAndEconomyService` (`UpdateAsync`, 100 % tonttisuoja, 8 min katto + 2x Heat) & `ExtractionService` (`NoCampZone`) | **`P2-02`** `BounceAndEggService` & `CombatAndStealService` (`CarrotBat`, `StickyCabbage`, `FloorY+3` drop, Edge-Caset) | **`P2-03`** `ThreatDirectorService` (fysiikkavapaa CFrame-AI 1–2 / 3–6 / 7+) & `AntiCheatService` |
| **Aalto 21** | Client & Juice | **`P3-01`** `LobbyShopAndPlotUI` & `ZoneVisibilityController` (60 FPS Client LOD) | **`P3-02`** `HeistJuiceController` (vinjetti, kantaja-Billboard, serverikuulutus) & `HeistHudView` | **`P3-03`** `ParkourEngine` (WallRun/Slide/Vault/Flow, Bezier Sky-Drop), `CameraEngine`, `SpeedVFX`, 60 FPS `AIGuardRenderer` & `FlowParkourHudView` |
| **Aalto 22** | QA & Kovennus | **`P4-01`** Safe Home -tietoturva, `UpdateAsync` & `NoCampZone` multi-client QA | **`P4-02`** Edge-Case-stressitesti (Combat Log, Void Fall, Race Conditions, R15) | **`P4-03`** 110° Kaariseinä, AntiCheat, AI-skaalaus & 60 FPS Mobiili/PC-QA |

### Steal an Egg Valley Lobby Overhaul (`M9`, Kaista A — Aallot 23–24, VALMIS)
Referenssikuvan mukainen avara, vehreä simulaattorilaakso ilman vanhan Patrik-pelin jäänteitä:
- [x] **`L1-01` (Aalto 23, Kaista A):** Vanhojen Patrik World 1–4 -rakenteiden & vanhan HUDin täysi eristys (`if workspace:FindFirstChild("World") then return end`).
- [x] **`L1-02` (Aalto 23, Kaista A):** **2.5× avarampi laakso-Lobby (`X = -260..+260, Z = 0..240`)**, ruutukuvioitu lime/smaragdinurmi, orgaaniset astinkivipolut, porrastetut nurmi-/kanjonirinteet & Hero Bunny -keskusmaamerkki.
- [x] **`L1-03` (Aalto 24, Kaista A):** **Avarat `56×56` Ranch-tontit (`Plot_1..8`)** väljässä U-pihassa (`16–20` stud käytävät), lämpimät puu-X-ristikkoaidat & iso hehkuva pyöreä Pet-niittykehä kunkin tontin keskellä.
- [x] **`L1-04` (Aalto 24, Kaista A):** **Raidalliset markiisikatoskaupat** (`TRAILS/GEAR SHOP`, `LEGS SHOP`, `EGG INDEX`) hehkuvilla rengasalustoilla ja kelluvilla keltaisilla 3D-otsikoilla + puhdas vasemman reunan **Steal an Egg Simulator HUD** (`Shop`, `Index`, `Home`, `$Cash` + jalkataso).

---

### Space-Jump Biomes & Multi-Lane 3,200-Stud Extraction Super-Highway (`M10`, Aallot 25–26, VALMIS)
Suurimmat pelattavuus- ja skaalapäivitykset koko pelin ydinlooppiin (katso tarkat koordinaatit [docs/PUPUPOMPPU_SPEC.md](PUPUPOMPPU_SPEC.md)):

| Aalto | Tehtävä | Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 25** | **`M10-01`** | B (HYPPY) | **DONE** (PR #45, `Tappaja567`) | **Jump-Into-Space Egg Acquisition Overhaul:** Jump Power -treenaus (`[E]` + Auto-Train + 2x Leg Power Gym), PERFECT 1.35× ajoituslaukaisu, **8 vaihtuvaa taivas-/avaruusbiomia** (*Sunny Meadow* → *The Multiverse*) live-valaistussiirtymillä & korkeuteen skaalautuva munan palkitseminen suoraan Escape Highwayn Sky-Dropiin (`SkyBiomeConfig`, `SkyBiomeController`, `JumpAndSkyWorldBuilder`, `BounceAndEggService`, `PlotAndEconomyService`, `HeistHudView`). |
| **Aalto 25** | **`M10-02`** | A / C | **DONE** (`bbad0e7`, `Ko1so`) | **Straight 3,200-Stud Escape Highway + 5 Tiered Push-Your-Luck Extraction Portals:** 4× pidempi suora `-Z` pakorata (`Z = -125..-3 325`), 5 tasavälein (640m) olevaa portaalia (**Bronze 1.0x → Silver 1.5x → Gold +1 Rarity 2.25x → Diamond +1 Rarity 3.5x → Mythic +2 Rarity 5.0x**), Zero-Trust `ExtractionService` (`0.1 s` tilatarkistus + pettilaatu-jono + AntiCheat-etäisyysvalidointi), `FlowParkourHudView` & `LobbyShopAndPlotUI` (`GameConfig`, `ExtractionService`, `FlowParkourHudView`, `LobbyShopAndPlotUI`, `LobbyWorldBuilder`). |
| **Aalto 26** | **`M10-03`** | C (JUOKSU) | **DONE** (`Ko1so`) | **Multi-Lane Braided Super-Highway & Obstacle Variety Overhaul:** 3–4 paikoittain haarautuvaa, risteävää ja Gate-aukioilla yhdistyvää kaistaa — korkeat Sky-Bridget (`Y = 30..36`), Rolling Wave -kummut, Twin Narrow Split Beamit + turva-Fallback, diagonaaliset X-ylityssillat, sektorikohtaiset neon-kaistaraidat (Bronze → Mythic), Mid-Convergence-keskukset & 128 synkattua `TrackWaypoints`-solmua (`EscapeTrackWorldBuilder.luau`, `ROADMAP.md`, `tasks.json`, `PUPUPOMPPU_SPEC.md`, `AGENTS.md`). |
| **Aalto 27** | **`M10-04`** | B (HYPPY/LOBBY) | **DONE** (`Tappaja567`) | **Plot-Front Leg Dance-Training Pad & Big Red STOP Sign:** Jokaisen pelaajatontin (`Plot_1..8`) edessä on oma hehkuva `PlotTrainingPad`, jolle astuessa hahmo lukittuu padille ja treenaa jalkojaan tanssimalla (`JumpPower` kasvaa automaattisesti `2x`-bonuksella) — padilta poistutaan klikkaamalla isoa punaista **STOP**-merkkiä (`LobbyWorldBuilder`, `Remotes`, `BounceAndEggService`, `SkyBiomeController`, `HeistHudView`). |
| **Aalto 28** | **`M10-05`** | B (HYPPY/UX) | **DONE** (`Tappaja567`) | **Upgradeable Dance Pad (Lv 1–6), Clean Centerpiece Jump Pad, Space-Jump Pizazz & Biome Backdrop + Q Dash:** Tonttien tanssipadit päivitettävissä (1.0x → 20.0x, live 3D-väri/kyltti), siistitty yksittäinen keskus-Space Launch Pad (poistettu 8 hajanaista keltaista padia), näyttävät sonic-boom/shokkiaalto/biomitausta-VFX:t avaruushyppyyn ja Dash/Slide vaihdettu `Shift` → `Q` Shift Lock -yhteensopivuuden vuoksi. |
| **Aalto 29** | **`M10-06`** | A (LOBBY/PETS) | **DONE** (`Tappaja567`) | **Pet Menu, Upgradeable Equip Slots (4 → 12) & Roaming 3D Meadow Pets:** Vasemman palkin **`Pets`**-menu (`EQUIP / EQUIPPED`, `EQUIP BEST`, `+1 SLOT` päivitys 4 → 12, max 48 pettiä) sekä 60 FPS tyylitellyt 3D-pupu-/Patrik-pettimallit harhailemassa ja hyppimässä pelaajan omassa pyöreässä `PetEnclosure`-aitauksessa (`PlotAndEconomyService`, `LobbyShopAndPlotUI`, `PlotPetMeadowController`). |
| **Aalto 30** | **`M10-07`** | A (LOBBY/UI) | **DONE** (`Tappaja567`) | **Daily Wheel Spin (Pupupomppu Rewards), Robux Gamepass Shop & Modern 2026 UI Refresh:** Palautettu animoitu Daily Wheel oikeilla Pupupomppu-palkinnoilla (`Cash`, `Jump Power`, `2x Heat`, `Rare/Epic/Legendary Eggs`), uusi `MarketplaceService`-pohjainen Robux-kauppa 6 Gamepassilla (`VIP`, `2x Cash`, `2x Jump Power`, `Super Lucky`, `+4 Pet Slots`, `2x Fast Hatch & Auto-Collect`) sekä modernisoitu lasimainen gradientti-UI (`GamepassConfig`, `GamepassService`, `DailyWheelService`, `DailyWheelView`, `LobbyShopAndPlotUI`, `HeistHudView`). |
| **Aalto 31** | **`M10-08`** | C (JUOKSU/UX) | **DONE** (`Tappaja567`) | **Dash & Slide Physics Fix + Procedural R15/R6 Animations:** Erotettu `Q` Dash (ei enää `HipHeight`-pudotusta / maahan uppoamista!) ja `C/Ctrl` Power-Slide, lisätty sulavat proseduraaliset R15/R6 Motor6D -animaatiot molemmille (etukeno dash-syöksy + matala baseball/parkour-liuku), dash-shokkiaaltorengas & FOV-potku sekä erilliset `DASH [Q]` / `SLIDE [C]` -napit (`ParkourEngine/MovementController`, `CameraEngine`, `SpeedVFX`, `FlowParkourHudView`). |
| **Aalto 32** | **`M10-09`** | B (LOBBY/DANCE) | **DONE** (`Tappaja567`) | **Cosmetic Dance Pad Dances (`Golden Wind` Torture Dance + 4 Dances):** Uusi kosmeettinen tanssijärjestelmä tanssipadille (`DanceConfig`, `DANCES`-välilehti Hubissa, server-persistenssi), mukana 4-vaiheinen *Golden Wind Groove* (*JoJo Torture Dance* -inspiroitu 16-tahdin koreografia), *Bunny High-Knees*, *Kapustochka Shuffle*, *Hyper Windmill*, *Cosmic Moonwalk* sekä `MusicAssetId`-tuki omille Roblox-ääniraidoille (`DanceConfig`, `PlotAndEconomyService`, `SkyBiomeController`, `LobbyShopAndPlotUI`). |
| **Aalto 33** | **`M10-10`** | C (JUOKSU/BIOMES) | **DONE** (`Ko1so`) | **6,400-Stud 5-Biome Themed Multi-Lane Escape Highway (2× Portal Spacing = 1,280m each):** Jokaisen Extraction-portaalin jälkeen koko juoksumaailman teema vaihtuu täysin: **Zone 1 Royal Castle & Grassy Meadows** (`0–1 280 m`, linnatornit, nurminiityt, nostosillat) → **Zone 2 Metro Skyline Rooftops** (`1 280–2 560 m`, kaupungin pilvenpiirtäjien katot, valoikkunat, lasikävelysillat, Helipad-aukio) → **Zone 3 Golden Desert Canyon & Pyramids** (`2 560–3 840 m`, pyramidit, hiekkakivimesat, kaktukset) → **Zone 4 Volcanic Obsidian Citadel** (`3 840–5 120 m`, basaltti, laavajoki, takorautapalkit) → **Zone 5 Cyber Neon Overdrive** (`5 120–6 400 m`, cyber-monoliitit, holotimantit, 3x neon-kaari & Mythic End Gate) + 256 synkattua `TrackWaypoints`-solmua & live-biominäyttö HUDissa (`EscapeTrackWorldBuilder`, `GameConfig`, `FlowParkourHudView`). |
| **Aalto 33** | **`M10-11`** | B (HYPPY/AI) | **DONE** (`Tappaja567`) | **Anti-Spawn-Kill AI Guard & Non-Bouncing Space Jump Pad:** AI-vartijat spawnaavat 65 stud taaemmaksi `3.2 s` viiveellä ja kiihtyvät aluksi hitaasti (`0.55x → 1.0x / 6.5 s`) estäen spawn-killaamisen; vanhan pelin fyysinen `BouncePad`-pomputus eristetty Pupupomppu-tilassa, joten pelaaja seisoo rauhassa Space Jump Padilla ajoittamassa hyppyminipelin (`ThreatDirectorService`, `ParkourService`, `SpeedLinesAndJuiceController`). |
| **Aalto 34** | **`M10-12`** | A (LOBBY/PATRIK) | **DONE** (`Tappaja567`) | **Return of Standing Patrik & Escape Highway Lettuces (`Kapustochka`):** Musta pupupatsas lobbyn keskellä korvattu ikonisella seisovalla Patrik-jäniksellä (deadpan-repliikit, korvannykäisy, shokkiaaltorengas & salaatin palautus), ja juoksualueelle spawnaa dynaamisesti kerättäviä 3D-salaatteja + kultaisia Golden Lettuceja `TrackWaypoints`-reitin varrelle (`LobbyWorldBuilder`, `PatrikNpcService`, `KapustochkaService`). |
| **Aalto 35** | **`M10-13`** | A (LOBBY/CLEANUP) | **DONE** (`Tappaja567`) | **Remove Legacy Floating Following Pets (`PetVisualController`):** Eristetty vanhan pelin pelaajan takana leijuvat kuutiopetit Pupupomppu-tilassa, jotta petit näkyvät siististi vain oman tontin `PetEnclosure`-niityllä (`PetVisualController`). |
| **Aalto 36** | **`M10-14`** | B (DANCE/FIX) | **DONE** (`Tappaja567`) | **Fix Dance Pad Limb Animations (`AnimationConstraint` + `PreSimulation.Transform`):** Korjattu tanssianimaatioiden raajojen liike moderneille Roblox 2026 `AnimationConstraint`-avatareille (sekä `Motor6D`:lle) — kaikkien 5 tanssin jalat, kädet, kyynärpäät ja vartalo liikkuvat sulavasti `PreSimulation`-vaiheessa (`SkyBiomeController`). |
| **Aalto 37** | **`M10-15`** | C (JUOKSU/SPLINE) | **DONE** (`Ko1so`) | **Winding, Slimmer & Ultra-Varied 6,400-Stud 5-Biome Ribbon Highway:** Koko 6 400 m pakorata päivitetty sulavasti mutkittelevaksi S-kaari-reitiksi (`X = -47..+50` stud, pehmeät korkeusaallot, 0 Z-fighting), ohuemmat & sähäkämmät kaistat (`12–13` stud päärata, `9–11` stud sivukaistat, `6.5–7.5` stud taitopalkit) sekä runsaasti uutta estevaihtelua (vallihautahypyt, porrastetut pilvenpiirtäjien kattoloikat, siksak-keidasmesat, magmapilariloikat, kaarevat teräspalkit, korkkiruuvimaiset korkea/matala cyber-kaistat, kaarevat WallRunit & 256 tangenttisuunnattua waypointia AI:lle + 64 salaattia!) (`EscapeTrackWorldBuilder`). |
| **Aalto 37** | **`M10-16`** | A (LOBBY/HATCH) | **DONE** (`Tappaja567`) | **3D Egg Hatching Cinematic & New Pet Silhouette Spin Reveal:** Kun pelaaja painaa Hatch incubaattorissa, 3D-muna ponnahtaa näytölle ja heiluu yhä kovempaa kunnes pamahtaa auki konfettipurkauksella; jos petti on uusi (`DiscoveredPetNames`), se paljastuu ensin mustana siluettina (`???`), pyörähtää 360° ja pamahtaa täysväriseksi 3D-malliksi nimineen (`PupupomppuTypes`, `Remotes`, `PlotAndEconomyService`, `EggHatchOverlayController`). |
| **Aalto 38** | **`M10-17`** | C (UI/CLEANUP) | **DONE** (`Tappaja567`) | **Remove Legacy Circular Dash UI (`MovementAbilityGui`):** Poistettu vanhan pelin ylimääräinen pyöreä `DASH [Q]` -nappi Pupupomppu-tilassa, jotta oikeassa alakulmassa näkyvät vain modernit `DASH [Q]` ja `SLIDE [C / CTRL]` -painikkeet (`Controllers/MovementController`). |
| **Aalto 38** | **`M10-18`** | C (JUOKSU/LAYOUT) | **DONE** (`Tappaja567`) | **Wide Clean Lane Separation on 5-Biome Highway:** Levennetty sivukaistojen erottelu `±24` → `±48..54` studiin tasakattoisella haarautumiskäyrällä (0 päällekkäisyyttä edes risteyksissä!), levennetty Hub/Gate-aukiot (`74–80` stud) ja siirretty pilvenpiirtäjät/pyramidit/monoliitit avarampaan kehykseen (`EscapeTrackWorldBuilder`). |
| **Aalto 39** | **`M10-19`** | C (JUOKSU/WORLD) | **DONE** (`Tappaja567`) | **WallRun Chasm Gaps + Grounded 5-Biome Void Floor & Sandy Desert Landscape:** Pätkäisty pääradan lattia jokaisen 11 kaarevan WallRun-seinän alta (+ Boost-kiihdytys ennen kuilua), rakennettu yhtenäinen `1 500` stud leveä 5-biomin maailmanlattia koko 6 400 m voidiin (nurmilaakso, suurkaupungin katutaso, kultainen hiekkadyynimaisema suoraan pyramidien alla, laavameri & cyber-ruudukko) niin ettei mikään leiju tyhjässä avaruudessa (`EscapeTrackWorldBuilder`). |
| **Aalto 39** | **`M10-20`** | C (JUOKSU/CLEANUP) | **DONE** (`Tappaja567`) | **Remove Floating Mid-Air Water Slabs (`Z1A_CastleMoat` & `Z3A_OasisCanal`):** Poistettu ilmassa pilareiden läpi leijuneet siniset vesilaatat Zone 1:stä & Zone 3:sta (maadoitetut joet virtaavat puhtaasti `Y = -36` maailmanlattialla) ja ankkuroitu hyppykivipilarit suoraan pohjaan (`EscapeTrackWorldBuilder`). |
| **Aalto 40** | **`M10-21`** | A / C (BIOMES/DETAILS) | **DONE** (`Ko1so`) | **10 Randomized Theme Biomes + Reference Corridor & Terraced Overhang Details (Lobby + Escape Highway):** Lisätty kaikki 10 listan teemabiomia (`Winter`, `Prehistoric Forest`, `Deep Waters`, `Hell`, `Ancient Ruins`, `Mythical Paradise`, `Shadow Realm`, `Harvest Fields`, `Phantom Harbor`, `Nuclear Wasteland`) Fisher-Yates-sekoitetussa satunnaisjärjestyksessä 6 400 m radan 10 × 640 m osuuksille (2 biomia per 1 280 m Extraction-portaalitaso), lisätty referenssikuvien mukaiset porrastetut nuppipintaiset kanjoniseinät & roikkuvat blokkinurmi-/lumi-/laavareunukset sekä Lobbyn `ValleyHills`iin että radalle, *Mythical Paradise* -palatsikäytävä (valkokulta-marmori, siniset kruunumitalit & kirsikkapuut), *Nuclear Wasteland* -rauniokaupunki (hehkutoksiset vihreät ikkunat, myrkkytynnyrit & ristikkorakenteiset terässillat), *Phantom Harbor* -satamalaiturit/mastot, *Deep Waters* -merihauta/korallit ja *Ancient Ruins* -pylväiköt/riimut sekä dynaaminen `BiomeSlot_1..10` -HUD-lukija (`LobbyWorldBuilder`, `EscapeTrackWorldBuilder`, `FlowParkourHudView`). |
| **Aalto 41** | **`M10-22`** | B (HYPPY/EGGS) | **DONE** (`Tappaja567`) | **Steal-an-Egg Arms-Cradled Carrying Pose & 5 Distinct 3D Egg Models:** Pelaajahahmo kantaa juostessa munaa sylissään rinnan edessä "Steal an Egg" -tyylisesti proseduraalisella `PreSimulation` `AnimationConstraint`/`Motor6D` -käsianimaatiolla (kaikki kantajat + säilyy myös Dash/Slide-liikkeissä), ja kaikki 5 munaharvinaisuutta saavat omat yksilölliset 3D-mallinsa (`Cloud`, `Emerald Sky`, `Storm Volt`, `Sunburst Gold`, `Prismatic Mythic`) kanto-, taivas-, pudotus-, hautomo- ja kuoriutumisnäkymiin (`EggModelFactory`, `BounceAndEggService`, `CombatAndStealService`, `PlotAndEconomyService`, `HeistJuiceController`, `MovementController`, `EggHatchOverlayController`). |
| **Aalto 42** | **`M10-23`** | A (UI/OVERHAUL) | **DONE** (`Tappaja567`) | **Studded Cartoon Simulator UI Overhaul (All Active Pupupomppu HUDs, Shop Modal & Outlined 2D Icons):** Kaikki aktiiviset Pupupomppu-UI:t päivitetty referenssikuvien mukaiseen nuppipintaiseen (studded), paksureunaiseen cartoon-simulaattorityyliin: stud-tiilikuvioidut kiiltonapit, vinoraidallinen vihreä Shop-otsikkopalkki punaisella `X`-napilla, oikean reunan kelluvat ikoni-välilehdet, kelluvat paksureunaiset kenkä/seteli-mittarit keltaisella `+`-napilla, ladatut paksureunaiset 2D-cartoon-ikonit sekä 3D-muna-showcase-banneri (`CartoonUiTheme`, `LobbyShopAndPlotUI`, `DailyWheelView`, `FlowParkourHudView`, `HeistHudView`, `EggHatchOverlayController`). |
| **Aalto 43** | **`M10-24`** | B (AUDIO/MUSIC) | **DONE** (`Tappaja567`) | **Official Roblox Licensed Soundtrack (Lobby, Escape Highway, Heist Chase, 5 Dance Pad Tracks & Music Toggle):** Lisätty 8 virallisesti lisensoitua Roblox Creator Store -biisiä (`APMOfficial` & `DistrokidOfficial`) — aurinkoinen Lobby-biisi, Drift Phonk Escape Highway -biisi, Brazilian Funk Egg-Chase -biisi ja 5 omaa funk/disco-biisiä tanssipadille, dynaaminen crossfade + tanssivaimennus sekä nuppipintainen `Music`-kytkin vasempaan reunaan (`UIConfig`, `DanceConfig`, `PhonkAudioController`, `SkyBiomeController`, `LobbyShopAndPlotUI`). |
| **Aalto 44** | **`M10-25`** | C (WORLD/AUDIO) | **DONE** (`Tappaja567`) | **Fix WallRun Chasm Glass-Bridge Overlap + 50/50 Run Music Mix & New Lo-Fi Lobby Track:** Siirretty Variant 2:n (`B02/B06/B10`) WallRun-kuilun läpi leikannut lasisilta puhtaasti itäkaistalle (`+50` stud) ja Variant 4:n diagonaalisilta pois WallRun-lähtöalueelta (100 % esteettömät WallRun-kuilut), lisätty 50/50-arvonta Jump/Run-biisien välille (`ENTRY SPEED` / `VANNILA`) juoksun alkaessa ja vaihdettu Lobby-musiikiksi *LOFI Melodies in my head* (`EscapeTrackWorldBuilder`, `UIConfig`, `PhonkAudioController`). |
| **Aalto 44** | **`M10-26`** | A / B (CONTENT PACK) | **DONE** (`Ko1so`) | **Mega Content Expansion — 9 3D Eggs, 64 Themed Pets (Brainrot, YouTuber/Streamer, Christmas & Cosmic) & 18 Live Multi-Gradient Trails:** Lisätty 4 uutta 3D-munaa (`Festive` North Pole Christmas Egg, `Brainrot` Sigma Glitch Egg, `Creator` PlayButton YouTuber/Streamer Egg, `Cosmic` Multiverse Saturn-Ring Egg → yhteensä 9 munaa ostettavissa myös suoraan Index-kaupasta & avaruushypystä!), 64 kerättävää pettiä räätälöidyillä 3D-varusteilla (`PetVisualBuilder`: tonttulakit, poronsarvet & punainen nenä, lumiukon silinteri, pikselilasit & glitch-kuutiot, RGB-pelikuulokkeet, Ring-Light & leveä XL `CaseHop`, Saturnus-renkaat), `MaxPetInventory = 96` sekä 18 elävää moniväriliukuista 3D-trailia (`CosmeticTrailController`, `EggConfig`, `ToolConfig`, `SkyBiomeConfig`, `EggModelFactory`, `PlotAndEconomyService`, `PlotPetMeadowController`, `EggHatchOverlayController`, `LobbyShopAndPlotUI`). |
| **Aalto 45** | **`M10-27`** | A (LOBBY/PLOTS) | **DONE** (`Tappaja567`) | **Front-of-Fence Incubators, Side Dance Pad & High-Detail 3D Plot Models:** Siirretty kaikkien 8 tontin `EggIncubator_1..3`-hautomot siistiin riviin etuaidan eteen, siirretty `PlotTrainingPad` sivummalle portin toiselle puolelle (pääportti täysin avoin!), keskitetty sisäpihan `PetEnclosure` ja päivitetty sekä Incubator- (Sci-Fi Bio-Pod, etukonsoli, 4 tukikaarta, yläkruunu) että Dance Pad -mallit (Arcade-tanssilava DDR-nuolilaatoilla, 2 kaiutintornilla & 2 kohdevalolla) yksityiskohtaisiksi (`LobbyWorldBuilder`). |

---

### High-Revenue Sculta Lobby Overhaul & Monetization Engine (`M11`, Omistaja: `Ko1so`, Aallot 45–48)
Perustuu suoraan pelin Lobby-auditointiin ja tutkimusoppaaseen [docs/MONETIZATION_LOBBY_PLAYBOOK.md](MONETIZATION_LOBBY_PLAYBOOK.md) + pakolliseen **Sculta-first 3D** -sääntöön (`AGENTS.md`):

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 45** | **`M11-01`** | **`Ko1so`** (3D / Sculta) | **DONE** | **Sculta 3D Lobby Hero Landmark Pack (6 mallia):** Rakenna ja validoi Scultalla (`--strict`, 4-view PNG, `validate_glb.py`) 6 huipputason 3D-maamerkkiä Lobbyyn: `starter_egg_pedestal`, `server_boost_totem`, `vip_golden_arch`, `pet_fuse_machine`, `leaderboard_trophy_podium`, `gift_chest_stand` (`assets/sculta/*.sculta`, `assets/models/*.glb`). |
| **Aalto 45** | **`M11-02`** | **`Ko1so`** (A / LOBBY 3D) | **DONE** | **Lobby Central Plaza Redesign & Visual Density Overhaul:** Tiivistetty tyhjä nurmikenttä kivettynä keskusaukiona Standing Patrikin ympärille (`LobbyPlazaUpgradeService`), korvattu hajanaiset valkoiset pallot yhtenäisillä kivipoluilla, lisätty lyhdyt/pensaat ja rakennettu 3D-paikat kaikille tuottaville maamerkeille (Starter Pedestal, Server Boost Totem, VIP Lounge, Leaderboards, Pet Fuse Machine, Daily Spin & Free Rewards Chest). |
| **Aalto 46** | **`M11-03`** | **`Ko1so`** (A / MONETIZATION) | **DONE** | **Developer Products Economy & Idempotent `ProcessReceipt` Server Engine:** Luotu `DevProductConfig.luau` + `DevProductService.luau` (`MarketplaceService.ProcessReceipt` + DataStore-kuittidedup): Starter Pack 75% OFF (`99 R$`), `2x Server Luck 15m` (`99 R$`), `2x Server Cash 15m` (`149 R$`), `Extra Spin x1/x5` (`29/99 R$`), `Instant Hatch All` (`49 R$`), `Exclusive Egg Pack` (`199 R$`) & Anchor-hinnoitellut paketit. |
| **Aalto 46** | **`M11-04`** | **`Ko1so`** (A / CONVERSION) | **DONE** | **3D Starter Pack Pedestal, Exclusive Egg Showcase & 60s Delayed Offer UI:** Animoitu pyörivä 3D Brainrot/Creator/Cosmic -munajalusta Spawnin vieressä, ei-häiritsevä 60 s viiveellä ilmestyvä Starter Pack -tarjousbadge (ei koskaan spämmipopuppia sekunnilla 0!) & Robux Shopin Anchor-hinnoittelu (`LobbyConversionController`, `LobbyShopAndPlotUI`). |
| **Aalto 47** | **`M11-05`** | **`Ko1so`** (A / SOCIAL BOOST) | **DONE** | **Social Server Boost Totem (`2x Server Luck` & `2x Server Cash` 15 min):** Interaktiivinen 3D-toteemi `Z = 0` rajalla: osto laukaisee 15 min globaalin kertoimen kaikille, kultaisen serverikuulutuksen + ilotulituksen, live-ajastinbannerin ja kytkeytyy `PlotAndEconomyServiceen` & `BounceAndEggServiceen` (`ServerBoostService`, `LobbyConversionController`). |
| **Aalto 47** | **`M11-06`** | **`Ko1so`** (A / VIP LOUNGE) | **DONE** | **Visible 3D VIP Golden Lounge, VIP Daily Chest & 3x VIP Dance Pad:** Näkyvä kultainen VIP-kaari punaisilla köysillä keskusaukiolla: ei-VIP-pelaajan kosketus avaa siistin VIP Gamepass -ikkunan, VIP:t kävelevät sisään lunastamaan 15 min VIP-aarteen & treenaamaan `3x` VIP-tanssipadilla (`VipLoungeService`). |
| **Aalto 48** | **`M11-07`** | **`Ko1so`** (A / RETENTION) | **DONE** | **12-Step Playtime Gifts, 3D Top-3 Avatar Leaderboards & Pet Golden/Rainbow Fuse Machine:** 12 ajastettua ilmaislahjaa (1–90 min → sitouttamismaksut!), 3 jättimäistä `OrderedDataStore`-tulostaulua oikeilla **Top-3 pelaaja-avatar-patsailla** (`TOP RICHEST`, `TOP ALTITUDE`, `TOP SUPPORTERS`) sekä 3D **Pet Fuse Machine** (`5× → Golden 2.5×`, `5× Golden → Rainbow 5.0×`) (`PlaytimeGiftService`, `LobbyLeaderboardService`, `PetFuseService`, `PlaytimeGiftView`, `LobbyShopAndPlotUI`). |
| **Aalto 49** | **`M11-08`** | **`Tappaja567`** (A / LOBBY 3D) | **DONE** | **High-Detail 3D Model Overhaul for All M11 Lobby Landmarks:** Päivitetty kaikki 7 M11-keskusaukion 3D-maamerkkiä ja aukion lyhdyt/kukkalaatikot yksityiskohtaiseen Arcade/Cartoon-laatuun: näkyvä samettiköysi-VIP Golden Lounge 3D-kruunulla & 3x VIP DJ-tanssilavalla, 8-sektorinen karnevaali-Daily Wheel, putkitettu kaksoiskapseli-Pet Fuse Reactor, monisiipinen Server Boost Totem, 4-pilari Starter Pack -näyttämö, lahjapaketti-Free Rewards Chest sekä kohdevalotetut Jumbotron-tulostaulut & palkintopodium (`LobbyPlazaUpgradeService`). |
| **Aalto 50** | **`M11-09`** | **`Tappaja567`** (C / ESCAPE TRACKS) | **DONE** | **10 Unique Bespoke Biome Track Layouts & Set Pieces:** Korvattu 4 kiertävää yleiskaistamallia 10 täysin omintakeisella biomiradalla (`Winter` jäätikkövuoristorata, `Prehistoric Forest` dino-kylkiluukanjoni & tupla-WallRun, `Deep Waters` syvänmeren korallihauta, `Hell` laavaloikka-gauntlet, `Ancient Ruins` Ziggurat-temppeliporras, `Mythical Paradise` jaettu marmoripromenadi, `Shadow Realm` murtuva siksak-tyhjiö, `Harvest Fields` heinäpaali- & latotunnelirata, `Phantom Harbor` laivankansihypyt, `Nuclear Wasteland` romahtanut ylikulkutie) + tarkat biomikohtaiset 256 `TrackWaypoints`-korkeudet (`EscapeTrackWorldBuilder`). |
| **Aalto 51** | **`M11-10`** | **`Tappaja567`** (B / DANCE JUICE) | **DONE** | **Dance Pad ×2 Pop-Up Speed Boost, Super Saiyan Blue Aura & Epic Beat Screen Shakes:** Lisätty tanssitreenaukseen referenssikuvan mukainen 1.25 s kiiltävä liila-kultainen `×2` pop-up -klikkauskohde, Zero-Trust server-auktoritatiivinen 4.5 s 2x Overdrive + Combo-ketju, `1.85×` turbovauhtinen tanssianimaatio & `1.14×` musiikki, siniset Super Saiyan Blue -liekit + salamakipinät + sykkivä syaani aura-`Highlight` sekä rytmiset bassotahti-ruuduntärähdykset (`Remotes`, `BounceAndEggService`, `VipLoungeService`, `SkyBiomeController`, `HeistHudView`, `CartoonUiTheme`). |
| **Aalto 52** | **`M11-11`** | **`Tappaja567`** (B / VISUALS) | **DONE** | **Borderlands-Style Black Outlines for Players, Pets, Eggs & All Hero 3D Models:** Lisätty Borderlands-tyyliset mustat `Highlight`-ääriviivat kaikille pelaajille, tonttien peteille (`PlotRoamingPetsModel`), munille, seisovalle Patrikille, M11-maamerkeille, kaupoille, incubaattoreille, tanssipadeille ja AI-vartijoille dynaamisella ≤ 28 Highlight -poolilla (tiukasti alle Robloxin 31-rajan + automaattinen Super Saiyan Blue -väistö!) (`BorderlandsOutlineController`, `PlotPetMeadowController`). |

---

### Speedrun for Pets! Top-100 3-Dev Sprint (`M12`, Aallot 53–55 — katso `TEAM_SETUP_PROMPT.md`)

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 53** | **`M12-00`** | **`Ko1so` (QA / TOOLCHAIN)** | **DONE** | **Toolchain, CI Gate & AI-Compliance Cleanup Sweep:** Päivitetty `scripts/check.ps1`/`.sh` ja `.agents/scripts/post_luau_check.py` ajamaan 4-vaiheinen oikea laatuketju (`selene` + `stylua` `src/` & `tools/`, `rojo sourcemap`, `luau-lsp analyze` `.luau-lsp/globalTypes.d.luau`-tyypeillä), korjattu `LobbyLeaderboardService`-Studio-konsolispämmi (`RunService:IsStudio()` fallback), korjattu 4 UI-yhteysvuotoa (`CartoonUiTheme`, `CodesAndTitlesView`, `DailyQuestView`, `DailyWheelView`) ja `FTUEController`-kehysluupin `HumanoidRootPart`-välimuisti, luotu `docs/CONTRACTS.md`, `.agents/rules/ui-standards.md`, `.agents/skills/ui-polish-loop/SKILL.md` sekä `scripts/validate_glb.py` / `scripts/finish_in_blender.py` -wrapperit, poistettu käyttämätön `pesde` `rokit.toml`:sta ja päivitetty `AGENTS.md` DoD-vaatimuksilla. |
| **Aalto 53** | **`M12-01`** | **`Ko1so` (DEV 1)** | **DONE** | **3,000m Hyper-Gauntlet, GameEventBus, Mobile Parkour, Social Phonk Party Dance Pad, INTERCEPT ALERT PvP, Clutch Steal VFX & 60s Guided FTUE:** Luotu `GameEventBus`, skaalattu kaikki 10 M11-09 uniikkia biomirataa tiiviiseen 3 000m / 300m-biomi / 600m-portti Hyper-Gauntletiin + 136 waypointiin & mobiiliystävälliseen jatkuvaan pääkaistaan (15.5–16.5 stud, 0 pakollista WallRun-kuilua), Hyper Speed Escalation (1.0x–1.46x, max 98 stud/s, FOV 70–86 & >72 speedlines), Coyote Time (0.14s) + Jump Buffer (0.14s) + Mobile Auto-Sprint, Social Phonk Party Dance Pad (+15%/tanssija max +75%), Zero-Trust `INTERCEPT ALERT!` + `RequestIntercept` (65–110 stud eteen + 0.55s settle), TikTok `ClutchStealVFX` (<160m tai Mythic/Cosmic) sekä 3-vaiheinen 60 s `FTUEService` + `FTUEController` (3D floor Beam, 3s ensihautomo, 100 % PvP-suoja & auto-migraatio). |
| **Aalto 54** | **`M12-02`** | **`Tappaja567` (DEV 2)** | **DONE** | **Shop Lock + 5m Global Restock Shop, Pet Weight/Mutations/Huge/Secret + Pet Lock, Exponential Rebirth, Enchant Cash Sink, Egg Index Milestones & 5 Legacy Services Revival + DEV 3 Hooks:** Lukittu `Epic..Cosmic`-munat serverillä & UI:ssa (`SKY HEIST ONLY 🚀`), rakennettu deterministinen 5 min globaali `RestockShopService` (`GetServerTimeNow`), lisätty `PetMutationConfig` (paino `1–100 kg` / TITANIC 3x, 4 Heist/Event-mutaatiota 3x–12x, Huge 1.5x dynaaminen & Secret 4x + `TogglePetLock`-suoja `PetFuseService`en), `RebirthService` (`50k * 4.5^N`, 3→6 incubaattoria, `PlotTier`), `PetEnchantService` (5 passiivista Traittia), Egg Index -palkinnot (`15/30/45/64`), kaikkien 5 legacy-palvelun (`PromoCode`, `DailyQuest`, `PetCraftAndRebirth`, `LiveEvent`, `AchievementAndTitle`) elvytys `Cash`-talouteen & `GameEventBus`iin, DEV 3 -yhteensopivuuskoukut (`SaveProfileNow`, `CommitProfile`, `loadFailedPlayers`-suoja, `MonetizationProfile`-reconcile & numeeriset `%`-todennäköisyydet) sekä päivitetty 10-välilehtinen `LobbyShopAndPlotUI` (`PetMutationConfig`, `RebirthConfig`, `RestockShopConfig`, `PlotAndEconomyService`, `RestockShopService`, `RebirthService`, `PetEnchantService`, `PetFuseService`, `LobbyShopAndPlotUI`). |
| **Aalto 55** | **`M12-03`** | **`iippana` (DEV 3)** | **DONE** | **Top-100 Monetization, 30m Global Event Scheduler, Sculta 3D + 0-Highlight Pet VFX & Analytics:** Idempotentti `ProcessReceipt` (`DevProductService` + `MonetizationProfileService`: kuitti tallennetaan samassa kirjoituksessa kuin palkinto), lahjat myös offline-pelaajille (`GiftingService`), 8-portainen päivittäinen `ForeverPackService`, 30-tasoinen `SeasonPassService`, eventtien laukaisu Robuxilla + 12x sponsoriavatar, `PolicyGateService` (numeeriset todennäköisyydet ennen maksua, rajoitetuille pelaajille kiinteät bundlet), `FriendBoostService` (+10 %/kaveri, max +50 % + julkisen serverin sääntö), `GlobalEventScheduler` (`:00` Meteor Shower, `:30` Brainrot Invasion, UTC-ajasta laskettuna) + admin-paneeli, `LobbyStationsService` (Restock, Rebirth, Enchant, Forever Pack -asemat, eventtitaulut ja GLB-korvaus), painon/Hugen/mutaatioiden petti-visuaalit ilman uusia Highlighteja ja `AnalyticsTelemetryService`. **Avoinna:** Product/Pass-ID:t ovat `0`, 10 GLB:tä tuomatta Studioon, 2–4 pelaajan testi ja oikea DataStore-testi tekemättä. |
| **Aalto 56** | **`M12-04`** | **`Tappaja567`** (C / TRACK) | **DONE** | **Mandatory WallRun Chasm Cutouts on 3,000m Hyper-Gauntlet:** Leikattu pääradan tie ja tukipilari puhtaasti pois jokaisen 12 WallRun-seinän alta (`EscapeTrackWorldBuilder.luau`, `12`-stud hienojakoinen segmentointi `addCurvedRibbon`:ssa, seinä ulottuu `5` stud kiinteälle tielle molemmissa päissä + BoostPad ennen kuilua), jotta jokaisessa WallRun-kohdassa on pakko seinäjuosta; rakennettu livenä Studioon (12/12 WallRunia vahvistettu raycastilla & kuvakaappauksella) ja tallennettu Team Createen. |
| **Aalto 57** | **`M12-05`** | **`Tappaja567`** (C / TRACK) | **DONE** | **Neon-Green 3D `>>>` Boost Chevron Pads & Phantom Harbor Deck Fix:** Päivitetty kaikki 78 `BoostRamp`-nopeuslaattaa koko 3 000 m radalla tyylitellyiksi tummapohjaisiksi 3D neon-vihreiksi `>>>` chevron-nuoliraidoiksi (`504` neon-chevronia + hohtavat sivureunat), poistettu Phantom Harborin WallRun-seinä kokonaan, paikattu puuttuva laivankansi BoostPadin & SlideGaten alta sekä hienosäädetty Hell-hyppysaaret niin että **0/78** BoostPadia leijuu (`EscapeTrackWorldBuilder.luau`). |
| **Aalto 58** | **`M12-06`** | **`Tappaja567`** (C / TRACK 3D) | **DONE** | **High-Detail 3D Track Obstacles & Architecture Overhaul:** Päivitetty kaikki juoksuosuuden 3D-mallit yksityiskohtaisiksi (`EscapeTrackWorldBuilder.luau`): ylihypättävät `VaultBlock`-esteet teräviksi **3D metallipiikkiseinä-barrikadeiksi** (musta-keltaiset vaararaidat, `^`-piikkirivi punaisilla teräkärjillä, panssaripäätytolpat & hälytysmajakat), `SlideGate`-esteet **teollisiksi laser-liukuporteiksi** (3 vaakasuoraa punakeltaista neon-lasersädettä, `v v v` alaspäin-nuolet, pulttipilarit & kattomajakat), `WallRun`-seinät **panssaroiduiksi Cyber-Parkour-paneeleiksi** (teräskehys, päätymajakat, ulkorivat & 3D `>>>` juoksunuolet), `ExtractionPortal`it **Sci-Fi Stargate -kaariksi** (porrastetut jalustat, `WedgePart`-siivet, sisäinen hehkukehä & kruunukristalli) sekä siltapilareihin metalliset poikkipalkkikaulukset (`_PierCap`). |
| **Aalto 59** | **`M12-07`** | **C / TRACK** | **DONE** | **Mythical Paradise Celestial Palace:** Biomin tasaiset palatsiseinät korvattu molemmin puolin taivaspalatsilla (`addCelestialPalaceWall`, `EscapeTrackWorldBuilder.luau`): kupolikattoinen rotunda ja 4 sipulikupolitornia, päätykolmio kruunuvaakunalla, ruusuikkuna ja ovet, lasimaalausikkunat, vesiputousalkovit, pylväät, sakurat ja kukkaköynnökset. 456 osaa / puoli, ei törmäyksiä; rataan ei koskettu. |
| **Aalto 60** | **`M12-09`** | **C / TRACK** | **DONE** | **Biomien sivuseinät, erä 1/3:** Hell (sarvipäinen demoniportti, laavaputoukset, vartiotornit), Shadow Realm (silmäportaali, goottilaiset tornit, lonkerot) ja Prehistoric Forest (pitkäkaulainen dinosaurus, vesiputoukset, tulivuori). Rakennettu yhteisellä `makeWallKit`-pakilla (`EscapeTrackWorldBuilder.luau`); pelkkää koristetta, rataan ja tageihin ei koskettu. |
| **Aalto 61** | **`M12-10`** | **C / TRACK** | **DONE** | **Biomien sivuseinät, erä 2/3:** Winter (jättilumiukko, jäätyneet putoukset, hirsimökit), Deep Waters (kraken, koralliriutta, aarrearkku) ja Harvest Fields (punainen lato, tuulimylly, kurpitsalyhdyt). Rakennettu yhteisellä `makeWallKit`-pakilla (`EscapeTrackWorldBuilder.luau`); pelkkää koristetta, rataan ja tageihin ei koskettu. |
| **Aalto 62** | **`M12-11`** | **C / TRACK** | **DONE** | **Biomien sivuseinät, erä 3/3:** Ancient Ruins (aurinkopyramidi, kivipäät), Phantom Harbor (kummituslaiva, majakka, varastot) ja Nuclear Wasteland (kolmisilmäinen lima, reaktori, jäähdytystornit); vanha laatikkoseinäkoodi poistettu. Rakennettu yhteisellä `makeWallKit`-pakilla (`EscapeTrackWorldBuilder.luau`); pelkkää koristetta, rataan ja tageihin ei koskettu. |
| **Aalto 63** | **`M12-13`** | **C / JUOKSU** | **DONE** | **Radan flow 1/2 – liike:** ParkourEngine on ainoa liike- ja kameraohjain, kun `Workspace.World` on olemassa (vanhat Tachyon/FlowParkour/FOV/CameraOffset-kirjoittajat pois päältä). Vauhti säilyy siirtymissä, automaattinen vault, ohjattava slide ja dash, automaattinen kumarrus SlideGaten alla (ei Flow-palkintoa), seinäjuoksun imu ja reunan nousuapu. Boost ei enää hidasta. `FlowDecayTime` 2.6 → 3.2. |
| **Aalto 63** | **`M12-14`** | **C / TRACK** | **DONE** | **Radan flow 2/2 – geometria:** `buildFlowProfile` tasoittaa tien ja pitää sen suorana jokaisen WallRun-seinän kohdalla, joten laskeutuminen osuu tielle. Tie liittyy jokaiseen tasanteeseen ilman kynnystä. Kuilujen reunat tarkasti kohdilleen, 7 studin tiesegmentit ja vähintään 40 studia esteiden väliin (1. biomissa 32). |
| **Aalto 63** | **`M12-15`** | **C / JUOKSU** | **DONE** | **Juoksun siisti alku:** avaruuspudotus laskeutuu rampin suuntaisesti, hahmo liukuu `DropInRamp`in alas automaattisesti (`DropInSlide.luau`) ja kamera kääntyy radan suuntaan. Pelaaja saa ohjauksen tasanteen alussa (z ≈ -222, 60 studs/s). Hyppy on lukittu ja `DropInInvuln` (3.25 s) kattaa koko liu'un. |
| **Aalto 64** | **`M12-16`** | **C / JUOKSU** | **DONE** | **Jahtaaja uudella radalla:** jänis syntyy ~65 studin päähän pelaajan taakse eikä radan alkuun. Dash iskun aikana väistää aina (palvelin saa dashista tiedon `FlowStateSync`illä, ping huomioidaan). Iskun heitto ei hidasta eikä pudota rotkoon: `ParkourEngine` tekee sen. `CapturedByGuard` pysäyttää liikemoottorin. Reunalla painettu hyppy ei enää katoa. |
| **Aalto 64** | **`M12-17`** | **C / TRACK** | **DONE** | **Rauhallinen alku:** liu'un jälkeinen tasanne on 67 studia (ennen 38), ja tie lähtee siitä suoraan keskeltä ja kaartuu loivasti. Ennen tie alkoi noin 10 studia sivusta, joten suoraan juokseva putosi. Ensimmäiset vaultit ja slidet vasta 190 studin jälkeen. |

---

### Top-100 Art Direction, Lighting, Filters & Lobby Polish (`M13`, Omistaja: `Ko1so` / DEV 1, Aalto 57)
Nostaa Lobbyn, valaistuksen, filttereiden ja visuaalisen hygienian 2026 Roblox Top-100 (*Vibrant Stylized*) -tasolle 0 tiedostokonfliktilla `M12-05`/`M12-06` kanssa:

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 57** | **`M13-01`** | **`Ko1so` (DEV 1)** | **DONE** | **Vibrant Stylized Lighting, Idempotent Post-Processing & Priority `VisualAtmosphereController`:** Serverin perusvalaistus (`VisualAtmosphereService`: `Brightness=2.0`, `ExposureCompensation=-0.12`, `ClockTime=13.8`, `StylizedBloom` `Threshold=1.25`, `StylizedColor`, `StylizedAtmosphere`, `StylizedSunRays`) + clientin prioriteettipino (`VisualAtmosphereController`: `SpaceBiomeOverride` > `ActiveLiveEvent` 2.5s Tween > `LobbyDefault`) ilman konfliktia `SkyBiomeController`in (`M12-06`) kanssa. |
| **Aalto 57** | **`M13-02`** | **`Ko1so` (DEV 1)** | **DONE** | **Billboard "Text Soup" Hygiene, `CashCollector` De-Overlap & Top Event Banner Fix:** Kaikki staattiset maailmakyltit `AlwaysOnTop=false`, stud-kokoisiksi, tiukat `MaxDistance`-rajat (`75` maamerkit / `32` tonttiasemat / `26` petit), `CashCollector` siirretty selkeästi tontin etuvasemmalle (pois `Dance Mat`in ja `SAFE HOME` -kyltin takaa) sekä yläreunan `PupuGlobalEventHud`-pillerin `CoreUISafeInsets` + `Y=14` leikkautumiskorjaus (`LobbyPlazaUpgradeService`, `LobbyStationsService`, `PlotPetMeadowController`, `GlobalEventController`, `LiveEventBannerView`, `LobbyWorldBuilder`). |
| **Aalto 57** | **`M13-03`** | **`Ko1so` (DEV 1)** | **DONE** | **Centralized `HighlightBudgetManager` (`MAX_HIGHLIGHTS = 24`):** Poistettu staattisten perusobjektien, peruspelaajien ja tavallisten pettien massa-Highlightit (`BorderlandsOutlineController` → puhdas delegaatti) ja rakennettu prioriteettipohjainen `HighlightBudgetManager` (Prio 1 FTUE-kohde kultaisella pulssilla, Prio 2 `<12` stud lähin interaktiokohde, Prio 3 lähimmät `IsHuge`/`IsSecret`/Mutated flex-petit; kova katto `<= 24` Highlightia). |
| **Aalto 57** | **`M13-04`** | **`Ko1so` (DEV 1)** | **DONE** | **Central Plaza 60-30-10 Contrast, Canyon Framing & Weightless Sky Vista (`Y=180..900`):** Lämmin keskitumma hiekkakiviaukio (`175,168,158`), tummat reunakivet (`115,110,105`), ohut kultainen Patrik-rengas (`Reflectance=0`), luonnollisempi smaragdinurmi (`92,178,86` / `82,166,78`), kerrokselliset kalliolohkareet/puut/pensaat & maailmanreunan peitto sekä painoton **Sky Vista** (5 leijuvaa pilvisaarta, 3 kultaista korkeusrengasta & kaukainen kuu-siluetti Space Jump Padin yllä, 100 % `CanCollide=false, CastShadow=false`) (`LobbyPlazaUpgradeService`, `LobbyWorldBuilder`). |
| **Aalto 57** | **`M13-05`** | **`Ko1so` (DEV 1)** | **DONE** | **Closed-Loop Verification & Visual QA:** `check.ps1` (`4/4 PASS`), `rojo sourcemap`, live Studio Playtest konsoli (`0` virhettä), aktiivisten `Highlight`-instanssien määrä `<= 24` sekä 3-näkymän (Keskusaukio, Oma tontti, Space Jump/Event) ruutukaappausarviointi. |

### Avaruushypyn muna-arvonta (`M12-08`, Omistaja: `iippana` / DEV 3, Aalto 60)

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 60** | **`M12-08`** | **`iippana` (DEV 3)** | **DONE** | **Space Launch Egg Gamble Cinematic:** Muna kehittyy nousun aikana biomi biomilta, huipulla pyörii 10 munan 3D-karuselli oikeilla serverin todennäköisyyksillä, ja paljastus kasvaa harvinaisuuden mukaan (renkaat, säteet, valopilari, Mythic/Cosmic-imploosio) ennen Sky-Dropia. Serveri arpoo tuloksen ennen animaatiota (`SkyBiomeConfig.GetUpgradeChance` = sama luku arvonnassa ja näytöllä, todennäköisyydet ennallaan). Ohitus: Space / A / SKIP. Korjattu myös: kesken laukaisun kuollut pelaaja ei enää saa munaa respawnin jälkeen. UUDET `EggGambleConfig`, `EggGambleController`, `EggGambleStage`, `EggGambleView`; muokattu `SkyBiomeController`, `BounceAndEggService`, `SkyBiomeConfig`, `HeistHudView`, `PupupomppuTypes`. Ei uusia binaareja eikä remoteja. |

---

### Painajaisjänis-jahtaaja ja näyttävämpi avaruusnousu (`M12-12`, Omistaja: `iippana` / DEV 3, Aalto 63)

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 63** | **`M12-12`** | **`iippana` (DEV 3)** | **DONE** | **Nightmare Hare & Sky Ascent:** `SKY GUARD` -möykyn tilalla animoitu painajaisjänis (16 niveltä, nousee portaalista). Isku näkyy 0,4 s ennakkoon ja sen voi väistää dashilla. Kilpi rikkoutuu → pelaaja sinkoutuu rataa eteenpäin (ei kuiluun) ja jänis on 3 s tainnuksissa. Viimeinen kilpi → jänis nappaa pelaajan käteen, maailma muuttuu verenpunaiseksi, leuat sulkeutuvat ja pelaaja palaa kotiin ilman munaa. Tutoriaalissa muna säilyy aina. Taustapeili, sydämenlyönnit ja `DASH!`-kehote. Nousuun rakettiliekki, komeetat, porttirenkaat biomien rajoille, avaruusromu, korkeusmittari ja musta munasiluetti ennen paljastusta. UUDET `ChaserRig`, `ChaserPoses`, `ChaserScareController`, `ChaserScareView`, `SkyAscentStage`, `SkyAscentView`, `nightmare_hare.sculta/.glb`. Ei uusia remoteja eikä latauksia. |

---

### Video-Auditoitu Lobby Architecture, HUD & Centerpiece Overhaul (`M14`, Omistaja: `Ko1so` / DEV 1, Aalto 60)
Perustuu suoraan live-Lobby-videon (`2026-12-29`) kehysanalyysiin — 0 tiedostokonfliktia `M12-06` (`EggGamble*`) ja `M12-07` (`EscapeTrackWorldBuilder`) kanssa:

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 60** | **`M14-01`** | **`Ko1so` (DEV 1)** | **DONE** | **Top-Center HUD De-Collision & Real Pupupomppu `leaderstats`:** Erotettu yläkeskustan `FTUEObjectiveCard` (`FTUEController`) ja `GlobalEventController`-ajastinpilleri (`EventCountdown` piiloutuu FTUE:n ajaksi, `PupuPlaytimeGiftsGui` lisätty FTUE-suojaan) sekä korvattu vanha `Coins / BestWave / W1Best` oikeilla Pupupomppu-`leaderstats`-sarakkeilla (`Cash`, `BestJump`, `Rebirths`) (`FTUEController`, `GlobalEventController`, `PlayerDataService`, `PlotAndEconomyService`). |
| **Aalto 60** | **`M14-02`** | **`Ko1so` (DEV 1)** | **DONE** | **Grand North "SPACE HEIST" Gateway Arch & Floor Chevron Flow (`Z = 0`):** Rakennettu pohjoisrajalle (`Z = 5`) näyttävä kaksoispyloni-pääporttikaari (`"SPACE HEIST & EGG RUN!"`) sekä 6 hohtavaa lattiachevronia (`Z = 42..7`) ohjaamaan pelaaja keskusaukiolta Space Jump Padille (`LobbyPlazaUpgradeService`). |
| **Aalto 60** | **`M14-03`** | **`Ko1so` (DEV 1)** | **DONE** | **Outer Station Paved Plazas, Connector Walkways & De-Cluttered Jumbotron Sightlines:** Lisätty lämpimät hiekkakivialustat ja 6 kivipolkua kaikille sivuasemille (`Pet Fuse`, `Pet Enchants`, `VIP Lounge`, `Rebirth`, `Legs/Gear/Restock Shops`, `Boost Totem`), siirretty `EnchantMachine` (`-116, 62`) erilleen `Legs Shop`ista ja siirretty `FreeRewardsChest` (`-46, 114`), `ForeverPackStand` (`46, 114`) & `RebirthPedestal` (`78, 142`) pois Leaderboard-jumbotroneiden edestä (`LobbyPlazaUpgradeService`, `LobbyStationsService`). |
| **Aalto 60** | **`M14-04`** | **`Ko1so` (DEV 1)** | **DONE** | **Hero Standing Patrik Courtyard Stage & Canonical Slavic Sofa Alcove:** Kehystetty seisova Patrik 4 kultaisella tulimaljapylväällä ja rakennettu hänen taakseen (`Z = 123.5`) kanoninen slaavilainen kuosisohva + Kapustochka-tyyny `docs/PATRYK_STUDY.md`-ohjeen mukaisesti pitäen Patrik ylväänä seisovana maamerkkinä (`LobbyPlazaUpgradeService`). |
| **Aalto 60** | **`M14-05`** | **`Ko1so` (DEV 1)** | **DONE** | **Theme-Park Polish — Festive Overhead Bunting Flags, Directional Signposts & Courtyard Life:** Lisätty painottomat värikkäät viirinauhat keskusaukion lyhtypylväiden väliin (ohittaen etelän Jumbotron-näkölinjat), 3 puista suuntakylttiä (`<- PET FUSE & ENCHANTS`, `VIP LOUNGE & REBIRTH ->`, `^ SPACE LAUNCH & HEIST ^`) sekä 4 puistopenkki + istutuslaatikko -nurkkausta tyhjiin `±132` kulmiin (`LobbyPlazaUpgradeService`). |
| **Aalto 60** | **`M14-06`** | **`Ko1so` (DEV 1)** | **DONE** | **Left Sidebar Ergonomics & Mobile Clean-Up:** Tiivistetty ja tasattu vasemman reunan `leftDock` (`Y = 0.36`, `224×294`, `7 px` väli) ja `GiftsHudButton` sen alapuolelle yhteisellä responsiivisella `UIScale`-skaalauksella (`0.74..1.0`), poistaen `FREE GIFTS` / `Music`-törmäyksen (`LobbyShopAndPlotUI`, `PlaytimeGiftView`). |

### Space Launch -terassi (`M15`, Omistaja: `iippana` / DEV 3)

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 65** | **`M15-01`** | **`iippana` (DEV 3)** | **DONE** | **Lobbyn ja radan välialue uusiksi:** `OneWayReturnWall`, punakeltainen raja ja pylväät poistettu. Tilalla galaksikuvioinen laukaisuaukio, laukaisutelineet, munaraketit, tyhjyyden peittävät sivukukkulat vesiputouksineen ja jokikanjoni terassin ja radan välissä. Mythic- ja event-taulut siirretty polun viereen, jotta rata näkyy spawnista. Tutoriaalipelaaja, joka putoaa ilman munaa, palaa kotiin eikä radalle (`LaunchTerraceBuilder`, `JumpAndSkyWorldBuilder`, `LobbyWorldBuilder`, `LobbyStationsService`, `CombatAndStealService`, `egg_rocket.sculta/.glb`). |
| **Aalto 66** | **`M12-18`** | **C / CHASER** | **DONE** | **Jänis suuttuu porteittain:** jokainen portti tekee jäniksistä nopeampia ja kasvattaa laumaa, ja pelaaja näkee siitä varoituksen. Silverin jälkeen väistämätön jää kiinni noin Goldin kohdalla. Ensikertalaisen munan suoja päättyy Bronzeen, ja jokaisella kantajalla on vähintään yksi jänis serverin koosta riippumatta. Peteille koukku `HareCalmGates`. |
| **Aalto 70** | **`M12-19`** | **C / TRACK** | **DONE** | **Kolme kertaa pidemmät biomit:** biomi 300 → 900 studia, rata 3 000 → 9 000, portit 1 800 studin välein, 408 waypointia. Biomissa on kolme osaa: normaali, käännetty ja peilattu. Porttien metrit ja HUD luetaan `GameConfig`ista. |
| **Aalto 71** | **`M12-20`** | **C / TRACK + CHASER** | **DONE** | **Biomien omat vaarat Goldin jälkeen:** tukki, lumivyöry, tykinkuulat, heinäpaali ja matala puomi (`HazardConfig`, `TrackHazardController`). Osuma hidastaa, jolloin jänis saa kiinni. Väistetty jänis kompastuu hetkeksi ja jatkaa radalla suoraan perään, ei enää käy vanhassa reittipisteessä. |
| **Aalto 77** | **`M12-21`** | **C / CHASER** | **DONE** | **Jänis lähellä jo ensimmäisellä juoksulla:** ennen se jäi uudesta pelaajasta noin 560 studia Bronzeen mennessä, eikä pelaaja huomannut sitä. Nyt alku on rauhallinen (`450` studia), sitten jänis kirii ja seuraa 20–50 studin päässä portille asti. Aivan kannoilla se hiipii, joten kompastuminen on turvallista mutta pysähtyminen ei. Bronzella se pysähtyy `2.5` s ennen kuin alkaa jahdata tosissaan (`ThreatDirectorService`, `GameConfig.FTUEGuard*`). |
| **Aalto 78** | **`M12-22`** | **C / TRACK** | **DONE** | **Yksityiskohtainen rata ja sivureittien esteet:** mikään ei enää leiju, vaan tiet, portit ja WallRun-seinät seisovat biomin tyylisillä tuilla maassa. Joka biomilla on omat porttikoristeet ja kolme tienvarren esinettä. Sivureiteillä on esteitä kaikissa biomeissa: oranssi = hyppää, keltainen = liu'u, tai kierrä. Ei WallRuneja sivuille (mobiili). Rata on 52 701 osaa (`TrackDetailKit`, `EscapeTrackWorldBuilder`). |

---

### Progression 2.0, Overclock Gambling, Streak Restore & Active Buddy (`M15` — 3-Dev Sprint, katso `M15_PROGRESSION_OVERCLOCK_MASTER_PROMPT.md`)
Lukitut pilarit: **Zero Rebirth**, **No Feature Locks / No Team Synergies**, **Player Level (1–100) + Dance Pad (1–12) = Altitude**, **Shoes (1–15) = 100 % Pure Egg Luck**, **Master Breeder & Enchant Overclock (Zero Break + Pity)**, **Hot Streak + PvP Bounty + 12s Robux Streak Restore (29..399 R$)**, **3D Active Buddy**.

| Aalto | Tehtävä | Omistaja / Haara | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 67** | **`M15-02`** | **DEV 2** (`feat/m15-dev2-progression-overclock`, **PR #1**) | **DONE** | **Progression Core, Zero Rebirth Migration, Pure-Luck Shoes (15 lv), Dance Pad (12 lv), Cash Incubators #4–6, Pet Lv 1–99, Overclock Breeder & Enchant Lab & 4 F2P Masteries:** Deprekoi `RebirthService` + migroi vanhat profiilit (`UnlockedIncubators`, `Level` leaderstat, `PlotTier`), `PlayerLevelConfig/Service` (1–100 → hyppykorkeus), Pure-Luck `LegUpgradeConfig` (15 lv), `SkyBiomeConfig` Dance Pad 12 lv (`$0` → `$25B`, `600x`), `PetLevelService` (Lv 1–99 + passiivinen & 5x Active Buddy XP + Kapustochka/Dupe-syöttö + Slot 2 @ Lv 50 + Lv 99 `+15% WeightKg`), `OverclockConfig`, `OverclockBreederService` (`Normal 1x→Golden 2.5x→Rainbow 5x→DarkMatter 10x→CosmicPrismatic 20x`, zero-break + Pity + Critical Overclock), `PetEnchantService` (Slot 1 & Slot 2 @ Lv 50 + Tier I–V MYTHIC Overclock + Pity) & `MasteryConfig/Service` (4 F2P-puuta: `SkyJumper`, `EscapeArtist`, `EggThief`, `MasterBreeder` Lv 1–50 + `RequestProgressionSnapshot`/`ProgressionSnapshotSync`). |
| **Aalto 68** | **`M15-03`** | **DEV 1** (`feat/m15-dev1-altitude-difficulty-streak`, **PR #2**) | **DONE** | **Endless Space Jump Altitude (>2,600m), Progressive 5-Checkpoint Difficulty, Hot Streak, PvP Bounty, 12s Robux Streak Restore Server Engine & Buddy Kapustochka Magnet:** Poista `Y=2600` katto + logaritminen 2.6–6.2s lentoaika + Endless Deep Space `+25% Weight / +20% Huge-Secret` per +500m (`BounceAndEggService`), dynaaminen 5-portin vaikeuskäyrä (`M12-18..20` yhteensopiva), `HotStreakService` (+15% Weight/Mutation & +20% XP/pino max 5x, `3+` Bounty + 60s anti-boost CD, `12s` offer / `75s` receipt grace `RestoreStreakFromReceipt`), sekä Active Buddy 18-stud Kapustochka-magneetti (`ExtractionService`, `CombatAndStealService`). |
| **Aalto 69** | **`M15-04`** | **DEV 3** (`feat/m15-dev3-buddy-overclock-ui-monetization`, **PR #3**) | **DONE** | **3D Active Buddy Follower, Dark Matter/Prismatic/Lv99/Bounty VFX, Overclock Breeder Lab (`rebirth_pedestal.glb`), 5 Streak Restore DevProducts & Cartoon UIs:** `ActiveBuddyController` (60 FPS, 0 physics, max 1.75x olkapäällä), `BountyVisualController` (`🔥 BOUNTY xN`), `PetVisualBuilder` DarkMatter/CosmicPrismatic/Lv99 Crown (0 raakaa Highlightia, `<= 24`), `rebirth_pedestal` → `⚡ OVERCLOCK BREEDER` (`LobbyStationsService`/`LobbyPlazaUpgradeService`), 5 determinististä Streak Restore DevProductia (`29..399 R$`, idempotentti `ProcessReceipt`, 0 % RNG), `OverclockBreederUI`, `OverclockEnchantUI`, `StreakRestorePopupUI`, `PlayerLevelHudUI`, `MasteryUI`, `PetCardUI` & `AnalyticsTelemetryService`. **Osa 2** (`feat/m15-dev3-overclock-mastery-ui`): `OverclockBreederUI`, `OverclockEnchantUI` ja `MasteryUI` valmiina (yhteinen runko `OverclockLabKit`), asemat avaavat ne. Studio-playtest ja desktop + iPhone 11 -kuvakaappaukset tehty. |
| **Aalto 74** | **`M15-05`** | **`Ko1so` (DEV 1)** (`feat/m15-prize-wheel-and-mastery-perks`) | **DONE** | **Palkintopyörä, asemien E-napit ja paluualustat pois:** `E` ei tehnyt mitään 7 Lobby-asemalla, koska `StreamingEnabled` toi aseman ennen sen promptia. Uusi `StationPromptController` etsii aseman vasta, kun promptia painetaan. Kokonaan uusi pyörä (`PrizeWheel`, `DailyWheelView`) puhelimelle, tabletille ja PC:lle. `FREE PLAYTIME GIFTS` -ikkuna oli kaikilla tyhjä, ja se on nyt `MonetizationUi`-ikkuna. Robloxin pelaajalista ei enää peitä ikkunoiden sulkunappia. `RETURN TO LOBBY` -alustat, niiden polut ja koodi poistettu (`LaunchTerraceBuilder`, `BounceAndEggService`). |
| **Aalto 75** | **`M15-06`** | **`Ko1so` (DEV 1)** (`feat/m15-prize-wheel-and-mastery-perks`) | **DONE** | **Kaksi puuttuvaa Mastery-perkiä:** Escape Artist Lv 10 pidentää Flow'n `3.2` → `3.4` s (`FlowDurationSeconds`, `MasteryService` → `MovementController`). Egg Thief Lv 50 avaa tittelin `[CLUTCH THIEF]`; ensimmäisen ryöstön titteli on nyt `[EGG YOINKER]` (`AchievementAndTitleService`). |
| **Aalto 76** | **`M15-07`** | **`Tappaja567` (DEV 2)** (`fix/m15-progression-leftovers`) | **DONE** | **M15-02:n puutteet:** tanssipadin taso nostaa tanssin Player XP:tä (`+5 %` per taso, Lv 12 `31` XP), pettien tanssi- ja ryöstö-XP:llä on jäähy (`5 s` / `15 s`). Petin painon kasvu nostaa Cash/s:ää, kun petti siirtyy raskaampaan painoluokkaan (`PetMutationConfig.GrowWeight`). `EggConfig.GetBasePetName` on ainoa paikka, joka siivoaa pettien nimet: `Prismatic Hare` lasketaan taas Indexiin, joten 124/124 on mahdollinen. `PetFuseService` ei enää syö Rainbow-, Dark Matter- eikä Cosmic Prismatic -petejä. |
| **Aalto 76** | **`M15-08`** | **`Tappaja567` (DEV 2)** | **DONE** | **Ilmainen pyöräytys 30 minuutin välein:** onnenpyörän odotus on 30 min entisen 24 tunnin sijaan (`DailyRewards.FreeSpinCooldownSeconds`). Vanhat tallennetut vuorokauden odotukset lyhenevät pelaajan liittyessä. Lisäpyöräytystä ei voi enää ostaa pelin rahalla, vain Robuxilla. Palkinnot ja prosentit eivät muuttuneet. |

---

### Avaruusmunien laajennus (`M16`, Omistaja: `iippana` / DEV 3)

| Aalto | Tehtävä | Omistaja / Kaista | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 72** | **`M16-01`** | **`iippana` (DEV 3)** | **DONE** | **10 uutta taivasaluetta, 10 munaa ja 60 pettiä:** alueet 3 200–75 000 studia (Stellar → Patrik), kaikki yhdessä tiedostossa `SpaceEggConfig`. Muna voi nousta usean harvinaisuuden verran, ja todennäköisyydet näkyvät muodossa "1 IN N". Hypyn, paljastuksen ja kuoriutumisen animaatiot kasvavat harvinaisuuden mukaan (`EggGambleController`, `EggSpectacleStage`, `SkyAscentStage`, `EggHatchOverlayController`). |
| **Aalto 73** | **`M16-02`** | **`iippana` (DEV 3)** | **ODOTTAA LATAUSLUPAA** | **50 mallin vienti Robloxiin:** mallit ovat valmiina (`assets/sculta/space`, `assets/models/space/packs`). Ennen vientiä peli näyttää uudelleen väritetyt vanhat mallit (`SpaceModels`). |
| **Aalto 74** | **`M16-03`** | **`iippana` (DEV 3)** | **DONE** | **Paljastus kasvaa heiton oikean todennäköisyyden mukaan:** 10 tasoa. Tavallinen muna (1 IN 2) vain poksahtaa, 1 IN 10 biljoonan heitossa taivas halkeaa, kaikki hiljenee ja luku juoksee pimeässä ylös (`EggGambleConfig`, `RealityBreakView`). Kuoriutuminen kasvaa petin oman todennäköisyyden mukaan. Varma muna (Endless Deep Space) ei näytä todennäköisyyttä. Hahmo lentää enintään `MaxVisualApexY`-korkeuteen, mutta laskuri näyttää oikean korkeuden. |
| **Aalto 75** | **`M16-04`** | **`iippana` (DEV 3)** | **DONE** | **Selkeä HUD:** `HudMode` (Lobby / Launch / Run) päättää, mitä näkyy. Juoksussa näkyvät vain porttipalkki, takapeili, kannettu muna ja juoksunapit. Lobbyn napit ovat `LobbyDock`-laattoja ja kaikki tarjoukset yhden Offers-napin takana. Ilmoitukset siirtyvät juoksussa vasempaan yläkulmaan. |

---

### Koko pelin uusi UI (`M17`, Omistaja: `Tappaja567` / DEV 2)

| Aalto | Tehtävä | Omistaja / Haara | Tila | Kuvaus & keskeiset tiedostot |
|---|---|---|---|---|
| **Aalto 79** | **`M17-01`** | **`Tappaja567` (DEV 2)** (`feat/m17-ui-overhaul`) | **DONE** | **Yhteinen ulkoasu ja lobbyn HUD:** kirkkaat nappulapintaiset napit, paksu tumma reunaviiva, `GothamBlack`-otsikot ja kuvake joka napissa. Kaikki UI tehdään samoista osista: `UiKit` (napit, kortit, listat), `WindowKit` (ikkunat) ja `Toasts` (ilmoitukset). Vain yksi ikkuna on auki kerrallaan, ja kaikki sulkeutuvat juoksun alkaessa. |
| **Aalto 79** | **`M17-02`** | **`Tappaja567` (DEV 2)** | **DONE** | **Asetukset:** kymmenen asetusta (musiikki, äänet, nappien koko, kevyt grafiikka, kameran tärinä, vauhtiefektit, välähdykset, pelottavat kohtaukset, muiden petit, meemit) ja ohjainlista. Muutos näkyy heti ja tallentuu profiiliin (`SettingsConfig`, `SettingsService`, `SettingsController`). |
| **Aalto 79** | **`M17-03`** | **`Tappaja567` (DEV 2)** | **DONE** | **Shop, Pets, Index, Home ja Quests:** vanha kymmenen välilehden paneeli on nyt viisi ikkunaa (`src/client/UI/Hub/`). Munat ja petit näkyvät 3D-kuvina. `LobbyShopAndPlotUI.OpenTab` toimii kuten ennen. |
| **Aalto 79** | **`M17-04`** | **`Tappaja567` (DEV 2)** | **DONE** | **Muut ikkunat:** Offers, Heist Pass, Forever Pack, Exclusive, lahjat, palkintopyörä, Mastery, Breeder ja Enchant uudella ulkoasulla. Hinnat, todennäköisyydet ja ostojen tarkistukset eivät muuttuneet. |
| **Aalto 79** | **`M17-05`** | **`Tappaja567` (DEV 2)** | **DONE** | **Laukaisun ja juoksun HUD:** porttipalkki, munan tiedot, juoksunapit, laukaisumittari, ryöstökortti ja takapeili eivät peitä toisiaan puhelimella eivätkä tabletilla. Jänis näkyy pelkkänä etäisyytenä, kunnes se on alle 60 metrin päässä. Ilmoitukset ovat lyhyempiä. |
| **Aalto 80** | **`M17-06`** | **`Tappaja567` (DEV 2)** (`feat/m17-gamepad-buttons`) | **DONE** | **Peliohjaimen napit:** juoksussa X on DASH, B SLIDE, R2 BAT ja L2 TRAP, ja A hyppää. HUD, laukaisumittari ja Settings-ikkunan Controls-lista näyttävät kytketyn ohjaimen omat napit (Xbox tai PlayStation). Y ryöstää munan, kun STEAL THE EGG -kortti on näkyvissä. Tanssipadilla X treenaa ja osuu x2-ympyrään. Ikkunassa valinta alkaa ensimmäisestä välilehdestä. |

Kuoriutumisen näkymät (`EggHatchOverlayController`, `PetEggHatchView`) uudistuvat tehtävässä `M18` (`iippana`).

**`M18-01` DONE (`Tappaja567`):** Common-munan avausesitys "The sneeze" (`src/client/Hatch/Eggs/Common.luau`) on koodattu kaikille neljälle tasolle ja toimii testipaikassa. Pelissä munasta näkyy yhä tuloskortti, kunnes esityksen mallit (`ShowCommon` ja `World`) on ladattu Robloxiin.

### Lobby valmiiksi (`M19`, Omistaja: `Ko1so` / DEV 1, haara `feat/m19-lobby-finish`)

Jatko-ohje: `docs/M19_JATKO_GEMINI.md`. Pohjapiirros: `docs/LOBBY_LAYOUT.md`.

| Aalto | Tehtävä | Tila | Kuvaus |
|---|---|---|---|
| **Aalto 81** | **`M19-01`…`M19-06`** | **DONE (mainissa)** | **Uusi lobby:** kaupat vasemmalla, petikoneet ja taulut oikealla, portti edessä. Kyltit näyttävät pelaajan oman tilan, Top 3 -patsaat seisovat portin päällä, ja pelaaja katsoo aloittaessa porttia. |
| **Aalto 82** | **`M19-07`** | **DONE (mainissa)** | **Starter Pack, `LivePrice` & ostoputki:** uusi `LivePrice`-apuri live Robux -hinnoille ja live-säästöprosentille, oma `StarterPackView`-ikkuna (4 korttia, responsiivinen PC + puhelimet), rehelliset tekstit (pois `75% OFF` / `BEST VALUE` / `POPULAR`), jalusta kierrättää vain paketin kahta munaa, `HotStreakService` (`GetById`), `PolicyGateService` (`PaidRandomItemsChecked` + timeout-palaute), `DevProductService` (`CurrencySpent` + `Success = false` + ID-varoitus), `GamepassService` (omistushaun retry) sekä erän 1 `TIMER_LIFT` ja kylttien iPhone 11 -luettavuus. |
| **Aalto 82** | **`M19-08`** | **DONE (mainissa)** | **Server Boost Totem, kestävät boostit, eeppiset 3D-efektit & virtaavat vedet/laavat:** uusi `ServerBoostView`-ikkuna (`LivePrice`, elävä +15m pino, sponsorit erikseen, rehellinen viime hypyn `UpgradeChance`-esikatselu, 8 min kirstumuistutus, `GIFT A FRIEND`), `OwedServerItems` + `Pupu_PaidBoosts_v1` (maksettu boost/event ei katoa tallennusvirheessä tai sammutuksessa), 2x Server Cash näkyy HUD-tuloissa & kirstussa (`2x SERVER CASH`), `GiftingService` peräkkäislahjojen uusinta-ajo & täyden varaston ilmoitus, 3D boost-toteemin 220 studin taivaspilari/kiertorenkaat/shokkiaalto (`LobbyConversionController`) sekä uusi `EnvironmentMotionController` (virtaavat vesiputoukset & putousnauhat, roiskesumu, virtaavat joet/altaat, kohoava laavahöyry, hehkuvat kipinät, poksahtelevat laavakuplat, myrkkyhöyry & `LowDetail`-LOD). |
| **Aalto 82** | **`M19-09`…`M19-22`** | **KESKEN** | **Loput lobbyn pisteet:** VIP, tapahtumat, onnenpyörä, Fuse, Patrik ja tehtävät, LEGS, GEAR, RESTOCK, INDEX, Overclock, Enchant, lahjat, Forever Pack ja oma tontti. |
| **Aalto 82** | **`M19-24`** | **DONE** | **Vokselikojut:** INDEX, RESTOCK, GEAR ja LEGS ovat nyt värikkäitä vokselikojuja puukojujen tilalla (enintään 220 osaa kojua kohti, ei ladattavia malleja). Palvelin rakentaa ne käynnistyessä (`ShopBoothService`, `src/server/Booths/`), ja `BoothVisualsController` liikuttaa ikoneita. RESTOCK-kellon minuuttiviisari osoittaa kahtatoista, kun varasto vaihtuu. Paikat, ikkunat ja hinnat eivät muuttuneet. |
| **Aalto 82** | **`M19-25`** | **DONE** | **Vokseliarkku ja -pyörä:** lobbyn lahja-arkku ja onnenpyörä ovat nyt samaa vokselityyliä kuin kauppakojut (`GiftChest`, `PrizeWheelStand`) ja katsovat aukion keskustaan. Arkun kansi on auki ja lahja leijuu sen yllä. Pyörä pyörii hitaasti itsestään (24 s kierros, `BoothVisualsController`). Palkinnot ja ikkunat eivät muuttuneet. |
| **Aalto 82** | **`M19-26`** | **DONE** | **Vokselihautomot ja -tanssipadit tonteille:** kaikkien 8 tontin hautomot (`EggIncubator_1..3`) ja tanssipadi (`PlotTrainingPad`) rakennetaan nyt kojujen `VoxelKit`-tyylillä (`PlotIncubator`, `PlotDancePad`, `PlotVoxelService` + `LobbyWorldBuilder`, ≤ 188 osaa/malli). Hautomossa on porrastettu vokselikatto ja pyörivä munahuippu; tanssipadissa pikselinuolet ja kaiuttimien leijuvat vokselinuotit (`BoothVisualsController`). Paikat, promptit, tagit ja pelilogiikka ennallaan. |
| **Aalto 82** | **`M19-27`** | **DONE** | **Itäaukion vokselimonumentit (`STARTER PACK`, `FOREVER PACK` & `BOOST`):** `StarterPackPedestal` (`StarterPackStand`, 147 osaa), `ForeverPackStand` (`ForeverPackVoxelStand`, 122 osaa, pyörivä vokseli-`∞`) ja `ServerBoostTotem` (`ServerBoostVoxelTotem`, 144 osaa, pikselisalama & `ApexCrystal`-taivassäde) rakennetaan nyt kojujen `VoxelKit`-tyylillä ja katsovat aukion keskustaan (`Turn = 58 / 80 / 86`). Kaikki promptit, 3D-esittelymuna ja 220 studin boost-efektit ennallaan. |
| **Aalto 83** | **`M19-23`** | **ODOTTAA** | Koko lobbyn testi, dokumentit ja merge mainiin. |

### Juoksuosuuden uudistus (`M20`, Omistaja: `Tappaja567` / DEV 2)
Rataa ei rakenneta uudelleen: nykyiseen tallennettuun rataan lisätään tarkoitusta ja palautetta. Ensin yksi biomi prototyyppinä, loput vasta kun prototyyppi on hyväksytty.

| Aalto | Tehtävä | Tila | Kuvaus |
|---|---|---|---|
| **Aalto 84** | **`M20-01`** | **DONE (prototyyppi)** | **Puhtaat liikkeet & Ancient Ruinsin yläreitti:** jokainen virheettömästi ohitettu este näyttää sanan ja sarjan (`CLEAN JUMP! x3`), soittaa nousevan sävelen ja antaa flow'ta (`CleanMoveHud`). Väistetty jäniksen isku kertoo `HARE DODGED!`. Pomppulaatta heittää akveduktin yläkannelle (kaksi aukkoa, boostit, kaalirivi), ja alla kulkeva ehjä kansi ottaa kiinni ohi hypänneen. Jänis valitsee kerroksen pelaajan korkeuden mukaan. |
| **Aalto 85** | **`M20-02`** | **DONE** | **Oma yläreitti joka biomiin:** Deep Waters = kuplapomput saarelta toiselle, Nuclear = liukuputki, Shadow = seinäjuoksut vuorotellen, Paradise = jättipomppu ja pilviportaat, Hell = hyppy–liuku–hyppy, Forest = dinosauruksen selkä, Winter = pitkä jääliuku, Harbor = purjeseinät ja tynnyripomppu, Harvest = portti, aukko ja pomppu. Harvestin jälkeen vielä finaalireitti viimeiselle portille. Alla kulkee aina ehjä kansi. Pääradalle kahdeksan lisäestettä neljään viimeiseen biomiin. |
| **Aalto 85** | **`M20-03`** | **DONE** | **Portti valintana, oma ennätys ja selkeämpi rata:** ennen porttia kaksi korttia kertoo munan arvon tässä ja seuraavassa portissa (`GateChoiceHud`). Oma pisin juoksu näkyy kultaisena viivana radalla ja porttipalkissa (`RunRecordController`, palvelin mittaa: `RunRecordService`). Teemakaaria on 19 entisen 109:n sijaan, ja ne ovat niin korkeita, että kamera mahtuu alta (`TrackArchPass`). Liukuportti häipyy, kun kamera kulkee sen läpi (`CameraClearance`). |
| **Aalto 85** | **`M20-04`** | **DONE** | **Siisti rata:** radalta poistui noin 15 700 pientä koristeosaa (52 293 → 36 552), jotta esteet ja tien reuna erottuvat vauhdissa. Esteiden ja juoksuseinien päältä lähtivät koristeet, tien reunaan jäi yksi kolmesta, ja pilareiden raidat ja vinotuet poistuivat (`TrackDeclutterPass`). Ylemmillä reiteillä on nyt vain muutama iso koriste biomia kohti (`HighLineBuilder`). Törmäävät osat eivät muuttuneet. |

> **Pysyvä tiimisääntö:** Jokainen agentti päivittää aina uudet ominaisuudet ja ad-hoc-muutokset suoraan tiedostoihin `docs/ROADMAP.md`, `docs/tasks.json`, `docs/PUPUPOMPPU_SPEC.md` ja `docs/done/<TASK_ID>.txt` ennen mergeä `main`-haaraan!

**Käyttö tiimissä (`team_sync.py`):**
```powershell
python .agents/skills/team-sync/scripts/team_sync.py tasks
python .agents/skills/team-sync/scripts/team_sync.py next --lane A --claim
python .agents/skills/team-sync/scripts/team_sync.py finish S4-01 --note "check.ps1 & Playtest OK"
```
