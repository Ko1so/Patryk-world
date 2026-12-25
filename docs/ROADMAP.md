# Toteutussuunnitelma (Roadmap) — 3 hengen rinnakkainen tiimi

Tämä roadmap on suunniteltu niin, että **kaikki 3 tiimin jäsentä voivat työskennellä samaan aikaan alusta loppuun** ilman toistensa odottelua tai Git-konflikteja. Salaisuus on lyhyt **Vaihe 0 (sopimuslukitus)**, jonka jälkeen kukin omistaa selkeästi omat kansionsa ja rajapintansa.

---

## 1. Tiimin vastuujako (3 rinnakkaista kaistaa)

| Rooli | Päävastuu | Omistetut polut (ei päällekkäisyyksiä) | Miten testaa itsenäisesti? |
|---|---|---|---|
| **Henkilö A — Server & Systems** | Pelilogiikka, DataStore, missionit, parkour-serveri, kiinniotto, talous & petit | `src/server/**`, `src/shared/**` (sopimusmuutokset yhdessä) | Minimaalinen greybox-testipala Studiossa + konsolilokit & server-testit |
| **Henkilö B — Client, UI & Feel** | HUD, Patrick-dialogi, kauppa- & pet-UI, pet-visuaalit, äänet & VFX | `src/client/**`, `assets/raw/**` | `StateController`:n paikallinen `MockState`-tila (1:1 `Types.luau`:n kanssa) ennen serverin liittämistä |
| **Henkilö C — World & 3D Assets** | Lobby, World 1 & 2 parkour-kartat, `CollectionService`-tagit, Sculta + Blender `.glb`-mallit | `assets/sculta/**`, `assets/models/**`, Studio `Workspace` (Team Create / `.rbxm`) | Rakentaa kentät `ARCHITECTURE.md`:n tag-sopimuksella; validoi mallit `validate_glb.py`:llä ja Studio Playtestin parkour-hypyillä |

### Kultaiset säännöt 3 hengen työnkulkuun
1. **Sopimus ensin:** `src/shared/Types.luau`, `Remotes.luau` ja `ARCHITECTURE.md`:n `CollectionService`-tagit ovat tiimin yhteinen rajapinta. Jos joku haluaa muuttaa niitä, ilmoittaa heti muille.
2. **Omat Git-branchit:** `feat/a-<aihe>`, `feat/b-<aihe>`, `feat/c-<aihe>` → merge `main`-branchiin jokaisen sprintin integraatiopisteessä.
3. **Ei `.rbxl`-konflikteja Gitissä:** Henkilö C tekee kentät joko **Roblox Team Createssa** (suositeltu: A ja B synkkaavat oman Rojo-koodinsa samaan paikkaan) tai erillisinä malleina (`Lobby.rbxm`, `World1.rbxm`, `World2.rbxm`).
4. **Laatuportti ennen mergeä:** Koodin tekijät (A & B) ajavat aina `./scripts/check.ps1` (0 virhettä, 0 formatointieroa), ja C ajaa `validate_glb.py` jokaiselle `.glb`-mallille.

---

## 2. Rinnakkainen eteneminen

```mermaid
flowchart LR
    S0["Vaihe 0: Yhteinen sopimuslukitus (30-60 min)"]
    S0 --> A1["A: Server Core + Mission + Parkour"]
    S0 --> B1["B: StateController + HUD + Patrick UI"]
    S0 --> C1["C: Greybox Lobby + World 1 Map 1A + Patrick 3D"]
    A1 --> M1["Integraatio 1: Pelattava Vertical Slice"]
    B1 --> M1
    C1 --> M1
    M1 --> A2["A: Chase + Economy + PetService"]
    M1 --> B2["B: Shop/Pet UI + PetVisuals"]
    M1 --> C2["C: Map 1B + Lobby-kioskit + World 1 GLB:t"]
    A2 --> M2["Integraatio 2: World 1 + Lobby valmis"]
    B2 --> M2
    C2 --> M2
    M2 --> A3["A: MovingPlatforms + World 2 Data + QA"]
    M2 --> B3["B: Feedback VFX/Audio + Mobile Polish"]
    M2 --> C3["C: World 2 Arena + World 2 GLB:t"]
    A3 --> M3["Integraatio 3: MVP Valmis"]
    B3 --> M3
    C3 --> M3
```

---

## Vaihe 0 — Yhteinen sopimuslukitus (30–60 min, tehdään ensin)
**Tavoite:** Lukitaan jaetut tyypit ja rajapinnat `main`-branchiin, jotta kaikki 3 voivat lähteä heti omille kaistoilleen.

- [ ] **Henkilö A (vetää) + B & C (katselmoivat):**
  - Täydennetään `src/shared/Types.luau`, `src/shared/Config.luau` ja `src/shared/Remotes.luau`.
  - Luodaan alustavat `src/shared/Data/Worlds.luau`, `Missions.luau`, `Upgrades.luau` ja `Pets.luau` (vähintään World 1 & World 2 ID:t ja perusarvot).
  - Varmistetaan että C:n `CollectionService`-tagien nimet ja atribuutit vastaavat täsmälleen `ARCHITECTURE.md` (osa 6) -sopimusta.
- [ ] A ajaa `./scripts/check.ps1` → push `main`:iin → **B ja C pullaavat `main`:n ja kaikki 3 aloittavat Sprintti 1:n yhtä aikaa!**

---

## Sprintti 1 — Pelattava Vertical Slice (3 kaistaa yhtä aikaa)
**Tavoite:** Ensimmäinen alusta loppuun pelattava ydinsilmukka (Lobby → World 1 → Patrick-missioni → Parkour + 5 kaalia → palautus → Shop-pisteet).

### Henkilö A — Server (`feat/a-vertical-slice`)
- [ ] `PlayerDataService.luau` (DataStore retry + dirty-flag + Studio-fallback + `ProfileUpdated`-sync).
- [ ] `ParkourService.luau` (checkpointit, `KillBrick`-palautus, `WorldPortal`-teleportit).
- [ ] `MissionService.luau` (`CollectItems`- & `FinishCourse`-missionit, `RequestMissionAction`, `RequestCollectItem`, palkintopisteet).
- [ ] Päivitä `src/server/init.server.luau` elinkaariboottaukselle (`Init` → `Start`).

### Henkilö B — Client & UI (`feat/b-vertical-slice`)
- [ ] `StateController.luau` (kuuntelee `ProfileUpdated` + sisältää kytkimellä toimivan `MockState`-tilan itsenäistä UI-testausta varten).
- [ ] `HudController.luau` (Shop-pisteet, aktiivinen Patrick-missioni + `x/5` edistymispalkki, nykyinen maailma, "Takaisin Lobbyyn" -nappi).
- [ ] `PatrickDialogController.luau` (`ProximityPrompt`-kuuntelu `PatrickNpc`-tagille, dialogi-ikkuna "Ota missioni" / "Palauta itemit").
- [ ] Kerätyn itemin paikallinen piilotus (`MissionCollectible`) pelaajakohtaisesti + `src/client/init.client.luau`.

### Henkilö C — World & 3D (`feat/c-vertical-slice`)
- [ ] Rakenna greybox `Workspace.Lobby` (`SpawnLocation`, `PatrickLobbyNPC` + `PatrickNpc`-tag, World 1 -portaali `WorldPortal`-tagilla).
- [ ] Rakenna greybox `Workspace.Worlds.World1_CabbageMeadows` (`Spawn`, `PatrickNPC`, `LobbyPortal`, `Map1A` parkour-rata checkpointeilla, kill-brickillä ja 5 `MissionCollectible`-kaalilla oikeilla `NodeId`-atribuuteilla).
- [ ] Aloita **Patrick-pupu**- ja **Kaali**-3D-mallit Scultalla (`assets/sculta/`).

### Integraatiopiste 1 (Merge Gate)
- [ ] A & B mergeävät `main`:iin (`./scripts/check.ps1` = 0 virhettä), B kytkee `MockState = false`, Rojo synkataan C:n kenttään.
- [ ] **Playtest:** Pelaaja menee World 1:een → ottaa missionin Patrickilta → hyppii `Map1A`:n (putoaminen palauttaa checkpointille) → kerää 5/5 kaalia → palauttaa Patrickille → Shop-pisteet näkyvät HUD:ssa.

---

## Sprintti 2 — Kiinniotto, Lobby-talous & Pet-järjestelmä (3 kaistaa yhtä aikaa)
**Tavoite:** World 1 kokonaan valmis (molemmat kartat + kiinniotto + World 2:n avaus) sekä Lobbyn upgradet ja petit toiminnassa.

### Henkilö A — Server (`feat/a-chase-economy-pets`)
- [ ] `TargetChaseService.luau` (`ChaseTargetRoot` + `Waypoints`-liike `BulkMoveTo`:lla, etäisyys- ja cooldown-validoitu `RequestCatchTarget`, respawn).
- [ ] Kytke `CatchTarget` + World 2 -avauslogiikka (`3/3` World 1 -missionia → `UnlockedWorlds["World2"] = true` + `ToastNotification`) `MissionService`:en.
- [ ] `EconomyService.luau` (`RequestBuyUpgrade`, `WalkSpeed` & `JumpPower` -sovellus `CharacterAdded`:ssa, pet-palkintokerroin).
- [ ] `PetService.luau` (`RequestHatchEgg` server-RNG:llä, `RequestTogglePet` max 3 slot, `EquippedPetsSync`).

### Henkilö B — Client & UI (`feat/b-shop-pets-ui`)
- [ ] `ShopPetController.luau` (Lobbyn Upgrade-ikkuna + Pet Egg -avausikkuna & pet-inventaario equip/unequip-napeilla).
- [ ] `PetVisualController.luau` (kuuntelee `EquippedPetsSync`, renderöi kaikkien pelaajien varustetut petit kevyellä `RenderStepped` CFrame-lerpillä).
- [ ] Toast-ilmoituspalkki (`ToastNotification`: pisteet, uusi petti, World 2 avattu!).

### Henkilö C — World & 3D (`feat/c-world1-and-models`)
- [ ] Rakenna `Map1B` World 1:een (parkour-rata + `ChaseTargetRoot` + numeroidut `Waypoints`-pisteet).
- [ ] Rakenna Lobbyyn `UpgradeStation`, `PetEggStand` (`ProximityPrompt` + selkeät kyltit) ja lukittu World 2 -portaali.
- [ ] Viimeistele Blenderissä ja validoi (`validate_glb.py`) World 1 -mallit: **Patrick-pupu**, **Kaali**, **Kultaporkkana**, **3 World 1 -pettiä** (Cabbage Bunny, Carrot Pup, Golden Hare) → tuo Studioon.

### Integraatiopiste 2 (Merge Gate)
- [ ] **Playtest:** Kiinniotto toimii `Map1B`:ssä → 3. missioni avaa World 2:n → Speed-upgrade nopeuttaa hahmoa heti → munan avaus antaa petin, joka seuraa pelaajaa ja kasvattaa pistepalkintoa → DataStore säilyttää kaiken uudelleenkäynnistyksessä.

---

## Sprintti 3 — World 2 (Meemimaailma), Polish & MVP QA (3 kaistaa yhtä aikaa)
**Tavoite:** Toinen meemimaailma liikkuvine alustoineen, täysi ääni/VFX-palaute, 3D-viimeistely ja julkaisuvalmis MVP.

### Henkilö A — Server & QA (`feat/a-world2-and-qa`)
- [ ] Lisää `MovingPlatform`-tuki `ParkourService`:en (keskitetty `BulkMoveTo`).
- [ ] Viimeistele World 2 -missionien ja `Hype Egg` -munan data + tasapainotus.
- [ ] Tietoturva- ja rajatarkistus (kaikki Remotet: `typeof`, `NaN/inf`, cooldownit, etäisyysrajat) + 2 pelaajan multi-client-testi (`robloxstudio-pro`).

### Henkilö B — Client Polish (`feat/b-feedback-mobile-polish`)
- [ ] `FeedbackController.luau` (keräys-, kiinniotto-, osto-, munanavaus-, checkpoint- ja maailmanavausäänet sekä kevyet partikkeliefektit).
- [ ] Mobiili- ja tabletti-UI-skaalauksen tarkistus (`robloxstudio-pro` device matrix) ja HUD-luettavuuden viimeistely.
- [ ] World 2 -portaalin lukitus/avaus-tila näkyväksi clientillä (`x / 3 missionia` → `AVOINNA!`).

### Henkilö C — World 2 & Final 3D (`feat/c-world2-and-polish`)
- [ ] Rakenna `Workspace.Worlds.World2_StreamerArena` (neon-striimistudio-teema, Patrick NPC World 2:ssa, `Map2A` liikkuvilla `MovingPlatform`-alustoilla + 6 Hype-mikrofonia, `Map2B` vauhdikas `ChaseTarget`-rata).
- [ ] Tuota & validoi loput `.glb`-mallit: **Hype-mikrofoni**, **World 2 -petit**, **Lobbyn poika & kani -patsas**, **Upgrade/Pet-kioskit** ja **portaalikehykset**.
- [ ] Valaistus, taivas (`Lighting`) ja visuaalinen yhtenäisyys Lobbyyn, World 1:een ja World 2:een.

### Integraatiopiste 3 — MVP Release Candidate
- [ ] `./scripts/check.ps1` → 0 virhettä, 0 formatointieroa.
- [ ] Täysi läpipeluu 1 & 2 pelaajalla: Lobby → World 1 (3 missionia) → Upgradet & Petit → World 2 aukeaa → World 2 missionit & Hype Egg → uudelleenkäynnistys säilyttää kaiken.
- [ ] Suorituskykyprofilointi (`robloxstudio-pro`): 0 konsolivirhettä, ei frame-piikkejä PC:llä tai mobiililla.

---

## Sprintti 4+ — Post-MVP Laajennukset (myös 3 kaistalle)
- **Henkilö A:** Rebirth-järjestelmä, Daily Quests, Globaalit Leaderboardsit, Gamepass/DevProduct-validointi.
- **Henkilö B:** Pet-yhdistely-UI (Craft/Golden), Leaderboard- ja Daily Quest -UI, munanavausanimaatio.
- **Henkilö C:** World 3+ uudet internet-meemimaailmat, uudet parkour-mekaniikkakentät ja harvinaiset 3D-petit.
