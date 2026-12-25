# Toteutus-Roadmap — Patrick's Meme Parkour (3 devaajaa + 3 Antigravity-agenttia)

Tämä roadmap pilkkoo MVP:n **kolmeen virstanpylvääseen (M1–M3)** ja **8 aaltoon (22 tehtävää)** niin, että heti yhden 15–20 minuutin pohjatehtävän (`M1-01`) jälkeen **kaikki 3 kehittäjää ja heidän Antigravity-agenttinsa työskentelevät rinnakkain nollakonflikteilla**.

Koneellinen tehtävälista ja tarkat rajapintaspeksit ovat tiedostossa `docs/tasks.json`.

---

## 1. Kolme rinnakkaista työkaistaa

| Kaista | Omistaja | Päävastuu | Omistetut polut |
|---|---|---|---|
| **Pohja** | Kuka tahansa (Aalto 1) | Auto-loaderit & keskitetty Remote-/Tag-rekisteri | `src/server/init.server.luau`, `src/client/init.client.luau`, `src/shared/Remotes/Registry.luau` |
| **Kaista A** | Devaaja 1 | Server & Core Gameplay (Parkour, Missionit, Chase, MovingPlatforms, Talous, Petit, Turva) | `src/server/Services/*` (pl. Data*), `src/shared/Types/GameplayTypes.luau`, `src/shared/Config/GameplayConfig.luau`, `src/shared/Config/ChaseConfig.luau` |
| **Kaista B** | Devaaja 2 | Client, UI, Kamera & Pelituntuma (State, HUD, Patrick-dialogi, Kaupat, Pet-visuaalit, VFX, Mobiili) | `src/client/Controllers/*`, `src/client/UI/*`, `src/shared/Types/UITypes.luau`, `src/shared/Config/UIConfig.luau` |
| **Kaista C** | Devaaja 3 | 3D-assetit Scultalla, Maailmageneraattorit & Data/Progressio | `assets/sculta/*`, `assets/models/*`, `src/server/Worlds/*`, `src/server/Services/DataService.luau`, `src/server/Services/DataStoreBackend.luau`, `src/shared/Config/AssetConfig.luau` |

---

## 2. Virstanpylväät (M1 – M3)

### M1 — Pelattava Vertical Slice (Aallot 1–3, tehtävät `M1-01` – `M1-07`)
- **Tavoite:** Koko perussilmukka toimii alusta loppuun: pelaaja spawnaa Lobbyyn → astuu World 1 -portaaliin → ottaa Patrick-pupulta Kaalipolku-missionin → hyppii checkpointien ja `KillBrick`:in läpi keräten 5/5 kaalia → palauttaa Patrickille → saa Shop-pisteet HUD:iin → voi palata Lobbyyn.
- **Merge Gate M1:** `./scripts/check.ps1` = 0 virhettä, Roblox Studio Playtest ilman konsolivirheitä.

### M2 — Pelituntuma, 3D-maailma & Syvyys (Aallot 4–6, tehtävät `M2-01` – `M2-09`)
- **Tavoite:** Kiinniottomissionit (`CatchTarget` Map 1B & 2B), liikkuvat alustat (`MovingPlatform`), kokonainen **World 2 (Viral Streamer Arena)**, Lobbyn Upgrade- ja Pet-kauppa-UI:t, `EconomyService` (Speed/Jump Lv 1–5), portaalien lukitus/avaus-tilat, äänet & VFX sekä Sculta→Blender `.glb`-mallit (**Patrick-pupu**, **Kaali**).
- **Merge Gate M2:** World 1 (3 missionia) avaa World 2:n, Speed/Jump-päivitykset tuntuvat hahmossa heti, `validate_glb.py` menee läpi 0 virheellä.

### M3 — Progressio, Tallennus & Julkaisuvalmius (Aallot 7–8, tehtävät `M3-01` – `M3-06`)
- **Tavoite:** Server-RNG Pet-munat ja max 3 varustettua pettiä bonuksineen, client-puolen 3D-pettien seuraaminen kaikille pelaajille, **DataStore-pysyväistallennus** (retry/backoff, dirty-flag, `BindToClose`), tietoturva- ja rate-limit-auditointi, mobiili-UI-skaalaus + Catch-nappi, Hype-mikrofoni `.glb` sekä valaistuksen viimeistely.
- **Merge Gate M3 (Release Candidate):** 2 pelaajan moninpelitesti (`robloxstudio-pro`), 0 konsolivirhettä, mobiili + desktop UI-tarkistus, DataStore säilyttää edistymisen uudelleenkäynnistyksessä.

---

## 3. Rinnakkainen eteneminen aalloittain (8 aaltoa)

```mermaid
flowchart TD
    W1["Aalto 1: M1-01 Pohja (Auto-loaderit + Registry)"]
    W1 --> M102["Aalto 2 · A: M1-02 ParkourService"]
    W1 --> M103["Aalto 2 · B: M1-03 State + HUD"]
    W1 --> M104["Aalto 2 · C: M1-04 DataService + AssetConfig"]

    M102 & M104 --> M105["Aalto 3 · A: M1-05 MissionService"]
    M102 & M103 --> M106["Aalto 3 · B: M1-06 PatrickDialog + Collect"]
    M104 --> M107["Aalto 3 · C: M1-07 Lobby + World1 Map1A"]

    M105 --> M201["Aalto 4 · A: M2-01 TargetChaseService"]
    M106 --> M202["Aalto 4 · B: M2-02 Toast + Portaalit UI"]
    M104 --> M203["Aalto 4 · C: M2-03 Sculta Patrick-pupu"]

    M102 --> M204["Aalto 5 · A: M2-04 MovingPlatformService"]
    M202 --> M205["Aalto 5 · B: M2-05 Feedback VFX & Audio"]
    M107 & M203 --> M206["Aalto 5 · C: M2-06 Map1B + World2 Arena"]

    M105 --> M207["Aalto 6 · A: M2-07 EconomyService"]
    M202 --> M208["Aalto 6 · B: M2-08 Shop & Pet UI"]
    M203 --> M209["Aalto 6 · C: M2-09 Sculta Kaali"]

    M207 --> M301["Aalto 7 · A: M3-01 PetService"]
    M208 --> M302["Aalto 7 · B: M3-02 PetVisualController"]
    M104 & M206 --> M303["Aalto 7 · C: M3-03 DataStore Persistence"]

    M201 & M204 & M301 --> M304["Aalto 8 · A: M3-04 Security & RateLimit QA"]
    M201 & M205 & M208 --> M305["Aalto 8 · B: M3-05 Mobile UI & CatchPrompt"]
    M206 & M209 & M303 --> M306["Aalto 8 · C: M3-06 Sculta Mic & Lighting"]
```

| Aalto | Virstanpylväs | Devaaja 1 (Kaista A — Server) | Devaaja 2 (Kaista B — Client/UI) | Devaaja 3 (Kaista C — 3D/World/Data) |
|---|---|---|---|---|
| **Aalto 1** | M1 (Pohja) | **`M1-01`** Auto-loaderit & Remote-/Tag-rekisteri *(15–20 min, avaa kaikki 3 kaistaa)* | *(odottaa `M1-01`)* | *(odottaa `M1-01`)* |
| **Aalto 2** | M1 | **`M1-02`** GameplayTypes/Config + `ParkourService` | **`M1-03`** UITypes + `StateController` + `HudController` | **`M1-04`** `AssetConfig` + `DataService` (ydinprofiili) |
| **Aalto 3** | M1 (Slice!) | **`M1-05`** `MissionService` (keräily, palautus, W2-avaus) | **`M1-06`** `PatrickDialogController` + keräilypiilotus | **`M1-07`** `LobbyBuilder` + `World1Map1ABuilder` |
| **Aalto 4** | M2 | **`M2-01`** `TargetChaseService` + `ChaseConfig` | **`M2-02`** `UIConfig` + `ToastView` + `WorldPortalController` | **`M2-03`** Sculta 3D: `patrick_bunny.glb` |
| **Aalto 5** | M2 | **`M2-04`** `MovingPlatformService` (`BulkMoveTo`) | **`M2-05`** `FeedbackController` + `VfxPool` | **`M2-06`** `World1Map1BBuilder` + `World2ArenaBuilder` |
| **Aalto 6** | M2 | **`M2-07`** `EconomyService` (Speed/Jump + stats) | **`M2-08`** `ShopPetController` + Upgrade/Pet-näkymät | **`M2-09`** Sculta 3D: `cabbage_collectible.glb` |
| **Aalto 7** | M3 | **`M3-01`** `PetService` (server-RNG munat, 3 slot) | **`M3-02`** `PetVisualController` + `PetModelFactory` | **`M3-03`** `DataStoreBackend` + pysyväistallennus |
| **Aalto 8** | M3 (RC!) | **`M3-04`** `RateLimitGuard` & turva-/moninpeliauditointi | **`M3-05`** `MobileLayoutController` + `CatchPromptController` | **`M3-06`** Sculta 3D: `hype_microphone.glb` + `LightingPresetService` |

---

## 4. Päivittäinen TeamSync-työnkulku (`team_sync.py`)

Jokainen kehittäjä/agentti toimii täsmälleen samalla 4-askeleisella silmukalla:
1. **Hae ja lukitse seuraava vapaa tehtävä omalta kaistaltasi:**
   ```powershell
   git checkout main; git pull
   python .agents/skills/team-sync/scripts/team_sync.py next --lane A --claim
   ```
2. **Luo tehtävähaara ja toteuta speksin mukaan:**
   ```powershell
   git checkout -b feat/M1-02-parkour-service
   ```
3. **Aja laatuportti ja Roblox Studio MCP -playtest:**
   - Luau: `./scripts/check.ps1` → 0 virhettä, 0 formatointieroa + Studio Playtest hyväksymiskriteerin mukaan.
   - 3D: `python .agents/skills/sculta-to-roblox/scripts/validate_glb.py assets/models/<malli>.glb` → 0 virhettä.
4. **Merkitse valmiiksi ja avaa Pull Request:**
   ```powershell
   python .agents/skills/team-sync/scripts/team_sync.py finish M1-02 --note "Playtest & check.ps1 vihreä"
   git add -A; git commit -m "feat(M1-02): ParkourService + gameplay types/config"; git push -u origin HEAD
   ```
   Kun PR yhdistetään `main`-haaraan, `docs/done/M1-02.txt` ilmestyy `main`:iin ja avaa riippuvaiset tehtävät automaattisesti tiimille.
