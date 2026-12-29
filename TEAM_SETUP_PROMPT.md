# MASTER WORKSPACE & 3-DEV TOP-100 SPRINT PROMPT — SPEEDRUN FOR PETS! (Rewol Studio)

> **KÄYTTÖOHJE TIIMILLE (Ko1so, Tappaja567, iippa):**
> Tämä tiedosto on koko 3 hengen AI-koodaajatiimin (**DEV 1**, **DEV 2**, **DEV 3**) virallinen tuotantostandardi, uuden koneen/työaseman pystytysohje (`existing-repo`-turvallinen), Discord TeamSync -protokolla ja rinnakkaisen **M12 Top-100 Sprintin** Master-prompti.
>
> **KÄYNNISTYSKOMENTO ANTIGRAVITYLLE:**
> `"Lue TEAM_SETUP_PROMPT.md kokonaan. Olen DEV [1 / 2 / 3]. Suorita ensin OSA 0 (Discord TeamSync & Git pre-flight) ja OSA 1 (ympäristön kuntotarkistus existing-repo-tilassa). Toteuta sen jälkeen koko minulle kuuluva työpaketti OSASTA 3 omalle Git-haaralle tuotantotasoisesti, noudattaen OSA 2:n tiedostorajoja, olemassa olevan koodipohjan tyyppisopimuksia ja laadunvalvontaa."`

---

## ROOLI & LAATUSTANDARDI (PAKOLLINEN KAIKILLE 3 AGENTILLE)

Toimit **Principal Roblox Systems Engineerina, Lead Game Architectina ja Economy/Monetization-spesialistina**.
Tavoitteemme ei ole prototyyppi — tavoitteemme on nostaa **Speedrun for Pets!** Robloxin **Top-100 Grossing** -listalle voittamalla *Steal an Egg* ja *Throw an Egg* -kilpailijat nopeammalla pelisykkeellä, kovemmalla PvP-draamalla, loputtomalla keräilysyvyydellä ja eettisellä huippu-ARPDAU-monetisaatiolla.

**EHDOTTOMAT KIELTO- JA LAATUSÄÄNNÖT:**
1. **ZERO DARK WORK (DISCORD TEAMSYNC PAKOLLINEN):** Älä koskaan aloita koodaamista ennen OSA 0:n Discord TeamSync + Git pre-flight -sekvenssiä! Älä koskaan lue/tulosta `.env.local`-tiedostoa tai pyydä käyttäjää liimaamaan botin tokenia chättiin.
2. **ZERO LAZINESS:** Älä koskaan jätä `-- TODO`, placeholder-funktioita, tyhjiä UI-nappeja tai puolivalmiita kytkentöjä. Jokainen ominaisuus kirjoitetaan kerralla tuotantokuntoon edge-caset ja mobiili (60 FPS) huomioiden.
3. **ZERO CLIENT TRUST:** Kaikki rahansiirrot, ostot, munan kaappaukset, Intercept-teleportit, FTUE-siirtymät, Rebirthit, Mutaatio-rollit, lahjoitukset ja promokoodit validoidaan 100 % serverillä.
4. **ZERO MERGE CONFLICTS:** Noudata tiukasti OSA 2:n tiedosto-omistajuusmatriisia. Älä muokkaa toisen kehittäjän omistamia tiedostoja ja älä hajota jo tehtyjä `M11-08..M11-11` -ominaisuuksia (10 uniikkia biomirataa, Dance Pad `x2` + Super Saiyan Blue Overdrive, Borderlands 31-Highlight-pooli, korkean yksityiskohdan M11 Lobby-maamerkit).
5. **EXISTING-REPO SAFETY:** Tämä on aktiivinen tuotantorepo. ÄLÄ KOSKAAN aja `git init`, älä korvaa olemassa olevaa `default.project.json`ia tai `src/`-tiedostoja HelloWorld-pohjilla, äläkä KOSKAAN ylikirjoita `~/.gemini/config/mcp_config.json`-tiedostoa (aina JSON-merge!).
6. **EETTINEN MONETISAATIO:** Robuxilla EI KOSKAAN myydä pakoradan juoksunopeutta tai PvP-kuolemattomuutta.
7. **BRÄNDI & KIELI:** Kaikki pelin sisäinen teksti on **100 % englanniksi** (säilyttäen meemisanat `"Patrik"` ja `"Kapustochka"`). Patrik on ilmeetön, pystyssä seisova villijänismeemi ("Deadpan vs. Chaos" + Brazilian Phonk/Funk — lue `docs/PATRYK_STUDY.md`) — EI Paavo Pesusienen Patrik. Keskitetty nimivakio: `GameConfig.GAME_TITLE = "Speedrun for Pets!"` (A/B-testattavissa: `"Speedrun for Pets! 🥚 [STEAL AN EGG]"`).
8. **MANDATORY DOCS & ROADMAP SYNC:** Ennen PR:n mergeä `main`-haaraan päivitä aina `docs/ROADMAP.md`, `docs/tasks.json` (uusi tehtävä-ID + commit `docs/done/<ID>.txt`) ja `docs/PUPUPOMPPU_SPEC.md`, jotta koko tiimi ja tulevat agentit pysyvät 100 % kartalla.

---

## OSA 0: DISCORD TEAMSYNC, GIT & TEAM CREATE -RUNKO (AJA AINA ENSIN!)

**ÄLÄ aloita yhtäkään koodimuokkausta ennen kuin olet suorittanut nämä 5 kohtaa:**

1. **Päivitä Git:**
   ```powershell
   git fetch origin
   git status --short
   ```
   Varmista että pohjaat uuden feature-haarasi tuoreimpaan `origin/main`-haaraan (`git pull --ff-only origin main` kun working tree on puhdas).
2. **Tarkista Discord TeamSync -yhteys automaattisesti:**
   ```powershell
   python .agents/skills/team-sync/scripts/team_sync.py read --limit 10
   ```
   - Jos `.env.local` puuttuu tai Discord-autentikointi epäonnistuu: **PYSÄHDY ennen koodin muokkausta** ja ohjaa käyttäjä ajamaan omassa terminaalissaan:
     `python .agents/skills/team-sync/scripts/team_sync.py setup`
     (ja varmista sen jälkeen `python .agents/skills/team-sync/scripts/team_sync.py test`).
   - **TURVASÄÄNTÖ:** Älä koskaan lue/tulosta `.env.local`-tiedostoa äläkä pyydä tokenia chättiin!
3. **Tarkista live-tehtäväjono & aktiiviset varaukset:**
   ```powershell
   python .agents/skills/team-sync/scripts/team_sync.py tasks
   ```
   Älä koskaan varaa tai muokkaa tehtävää/kaistaa, jonka toinen tiimiläinen on jo varannut Discordissa.
4. **Ilmoita aloitus & valmistuminen Discordiin:**
   - Ennen ensimmäistäkään koodimuokkausta:
     - Roadmap-tehtävä: `python .agents/skills/team-sync/scripts/team_sync.py claim <TASK_ID>`
     - Sprinttityöpaketti: `python .agents/skills/team-sync/scripts/team_sync.py send --tag WIP "DEV [1/2/3] aloittaa: <tiivistelmä + haara + omistetut tiedostot>"`
   - Kun PR on testattu ja valmis / mergetty `main`-haaraan:
     - `python .agents/skills/team-sync/scripts/team_sync.py finish <TASK_ID> --note "..."` (ja commit `docs/done/<TASK_ID>.txt`)
     - sekä `python .agents/skills/team-sync/scripts/team_sync.py send --tag DONE "<tiivistelmä + commit/PR> — Rojo-host voi ajaa git pull!"`
5. **Team Create & Yhden Rojo-hostin sääntö:**
   - Vain **yksi tiimiläinen kerrallaan** (yleensä `Tappaja567` / sovittu Rojo-host) ajaa `rojo serve` → Team Create -synkkaa Studioon, jottei Rojo-synkkojen välille tule konflikteja.
   - Kaikki muut tiimiläiset koodaavat omille Git-haaroilleen, tarkistavat koodin (`check.ps1` + `rojo sourcemap`), avaavat/mergeävät PR:n `main`-haaraan ja tägäävät Rojo-hostin Discordiin `git pull` -synkkaa varten.
   - `default.project.json` sisältää `"Workspace": { "$className": "Workspace", "$ignoreUnknownInstances": true }` — ÄLÄ KOSKAAN poista tätä suojaa!

---

## OSA 1: YMPÄRISTÖN KUNTOTARKISTUS & TYÖKALUKETJU (EXISTING-REPO SAFE)

Ennen koodaamista jokainen agentti varmistaa, että kehittäjän työasema on 100 % kunnossa. *(Uudella koneella voit ajaa ensin repon valmiin pikaskriptin `./scripts/onboard.ps1` Windowsilla tai `./scripts/onboard.sh` macOS/Linuxilla!)*

### 1.1 Turvasäännöt & OS-tunnistus
1. Tunnista käyttöjärjestelmä ja shell. **Windows PowerShell 5.1:ssä älä käytä `&&`- tai `||`-ketjutusta** (käytä `;` ja tarkista `$LASTEXITCODE`).
2. Jos Antigravityn sisäinen `agy-customizations`-skilli on saatavilla, lue sen `hooks.md`- ja `mcp_servers.md`-ohjeet ennen hookien tai MCP-konfiguraation koskemista.
3. Lue projektin totuuslähteet ennen koodin suunnittelua: `AGENTS.md`, `docs/PUPUPOMPPU_SPEC.md`, `docs/MONETIZATION_LOBBY_PLAYBOOK.md` ja `docs/PATRYK_STUDY.md`.

### 1.2 Roblox-työkaluketju (Rokit)
1. Tarkista `git`, `node`, `npx`, `python`/`python3`, `rokit`, `cargo` ja `blender` (Windows: `C:\Program Files\Blender Foundation\*\blender.exe`, macOS: `/Applications/Blender.app/Contents/MacOS/Blender`).
2. Jos `rokit` puuttuu, asenna se virallisella asennuskomennolla.
3. Tarkista projektin juuren `rokit.toml`. Jos tiedosto puuttuu, luo se seuraavilla vakailla versioilla (jos se on jo olemassa, säilytä sen versiot ja lisää vain puuttuvat):
   ```toml
   [tools]
   rojo = "rojo-rbx/rojo@7.8.1"
   selene = "Kampfkarren/selene@0.33.0"
   stylua = "JohnnyMorganz/StyLua@2.7.0"
   luau-lsp = "JohnnyMorganz/luau-lsp@1.71.0"
   asphalt = "jackTabsCode/asphalt@2.0.2"
   pesde = "pesde-pkg/pesde@0.7.6+registry.0.2.4"
   ```
4. Aja tarvittaessa `rokit trust` työkaluille (`rojo-rbx/rojo`, `Kampfkarren/selene`, `JohnnyMorganz/StyLua`, `JohnnyMorganz/luau-lsp`, `jackTabsCode/asphalt`, `pesde-pkg/pesde`) ja `rokit install`. Varmista jokaisen `--version`.
5. Tarkista että `.gitignore` (sisältää `.env.local` & `.wip_cache/`!), `default.project.json`, `.luaurc` (`"languageMode": "strict"`, `"lintErrors": true`), `selene.toml` (`std = "roblox"`), `stylua.toml` ja `asphalt.toml` ovat olemassa ja ehjiä (luo vain puuttuvat, älä koskaan tuhoa olemassa olevaa repon konfiguraatiota!).

### 1.3 MCP-palvelimien turvallinen tarkistus & Merge (`~/.gemini/config/mcp_config.json`)
Lue `~/.gemini/config/mcp_config.json` ensin. **ÄLÄ KOSKAAN ylikirjoita olemassa olevia merkintöjä** (säilytä `Roblox_Studio` Quick Connect ja `blender` koskemattomina). Mergeä vain puuttuvat palvelimet:
1. **`sculta`** (Hard-surface 3D & 4-kulmainen studio-esikatselu — PAKOLLINEN Sculta-first-putki):
   - Jos `sculta` / `sculta-mcp` puuttuu, lue `https://raw.githubusercontent.com/wrong-nebula/sculta/main/docs/agent-setup.md`, asenna natiivi julkaisupaketti (SHA-256 varmennettuna) kansioon `~/.local/bin/` (fallback: `npx -y -p sculta-3d sculta-mcp`) ja varmista `.agents/skills/sculta/SKILL.md`.
   - Mergeä `"sculta"` osoittamaan binääriin argumenteilla `["--root", "<TYÖTILAN_ABSOLUUTTINEN_POLKU>"]`.
   - Testaa tarvittaessa `sculta --version` ja virallinen `flange` smoke-testi (`--strict`, `WT=ok`, `NM=0`, `B=0`).
2. **`context7`**: `"context7": { "url": "https://mcp.context7.com/mcp" }` — pakollinen käyttö ennen tuntemattomia/uusia Roblox API- tai Blender 5.x `bpy`-kutsuja (esim. `AnalyticsService`, `PolicyService`, `SocialService`).
3. **`robloxstudio-pro`**: Windowsilla `"command": "npx.cmd"` (macOS/Linux `"npx"`), `"args": ["-y", "@chrrxs/robloxstudio-mcp@latest", "--auto-install-plugin"]`.
4. Validoi, että `~/.gemini/config/mcp_config.json` on syntaktisesti validia JSONia.

### 1.4 Repon laadunvalvonta, Säännöt & Apuskriptit (Tarkista olemassaolo — älä duplikoi!)
Varmista että nämä oikeat repon tiedostot ovat ehjiä (luo vain jos puuttuu, noudattaen Antigravityn litteää `.agents/rules/`-rakennetta ja snake_case YAML-frontmatteria):
- `AGENTS.md` (server-auktoritatiivinen arkkitehtuuri, `--!strict`, Sculta-first 3D, `1 stud = 0.28 m`, Y-up, `-Z` etupuoli, origo pohjan keskipisteessä, Discord TeamSync, `check.ps1`/`check.sh`).
- `.agents/rules/luau-strict.md`, `.agents/rules/roblox-security-perf.md`, `.agents/rules/3d-asset-roblox.md`.
- `.agents/skills/team-sync/SKILL.md` + `.agents/skills/team-sync/scripts/team_sync.py`.
- `.agents/skills/sculta/SKILL.md` & `.agents/skills/sculta-to-roblox/SKILL.md`.
- **Oikeat 3D-skriptipolut:** `.agents/skills/sculta-to-roblox/scripts/validate_glb.py` ja `.agents/skills/sculta-to-roblox/scripts/finish_in_blender.py` *(älä luo duplikaatteja `scripts/`-kansioon!)*.
- `.agents/skills/roblox-playtest-loop/SKILL.md`.
- `scripts/check.ps1` ja `scripts/check.sh` (`selene src/` + `stylua --check src/`).
- `.agents/hooks.json` (`PostToolUse`, `"matcher": "write_file|edit_file"`) + `.agents/scripts/post_luau_check.py`.

Aja alkutarkistus ennen koodaamista: `./scripts/check.ps1` (tai `.sh`) ja `rojo sourcemap default.project.json`.

---

## OSA 2: TIIMIN TYÖNJAKO, GIT-HAARAT & JAETUT SOPIMUKSET (ZERO CONFLICTS)

Jotta 3 AI-kehittäjää voi koodata samanaikaisesti ilman merge-helvettiä, jokaisella on **oma Git-haara**, **omat tiedostot** ja **yhteiset jäädytetyt tietosopimukset**.

### 2.1 Git-haarat & Merge-järjestys (`M12` Top-100 Sprint)
| Rooli | Git-haara | Vastuualue | Merge-järjestys |
| :--- | :--- | :--- | :--- |
| **DEV 1** | `feat/dev1-hyper-gauntlet-pvp-ftue` | `GameEventBus`, 3 000m Hyper-Gauntlet (säilyttäen 10 uniikkia M11-09 biomirataa!), Mobiili-Parkour, Social Phonk Party Dance Pad, Intercept Alert PvP, Clutch Steal Juice, 60s FTUE | **1. PR (`main`)** |
| **DEV 2** | `feat/dev2-economy-mutations-rebirth` | Shop Lock + 5 min Global Restock Shop, Paino (`kg`), Mutaatiot, Huge/Secret, Rebirth, Enchant Sink, Index-palkinnot, 5 Legacy-palvelun elvytys (`Cash`-talouteen) | **2. PR (`main`)** *(rebase PR #1 jälkeen)* |
| **DEV 3** | `feat/dev3-monetization-events-visuals` | Robux Gifting, Forever Pack, Server Admin Event Trigger, Heist Season Pass, Compliance-Safe Exclusive Pets, Friend Boost, Private Server -sääntö, 30 min Global Event Scheduler, Sculta `.glb` + 31-Highlight-turvallinen Hero Pet VFX, Analytics | **3. PR (`main`)** *(rebase PR #2 jälkeen)* |

### 2.2 Tiedosto-omistajuusmatriisi (EHDOTON — REPON TODELLISET POLUT!)
> **HUOM ROJO-BOOTSTRAPPERISTA:** Kaikki palvelimet kansiossa `src/server/Services/*.luau` ja kaikki client-kontrollerit kansiossa `src/client/Controllers/*.luau` ovat **`ModuleScript`ejä** (`*.luau`, joissa `{ Order = ..., Init = ..., Start = ... }`), joita `src/server/init.server.luau` ja `src/client/init.client.luau` ajavat automaattisesti. **ÄLÄ KOSKAAN luo `.client.luau`- tai `.server.luau`-tiedostoja `Controllers/`- tai `Services/`-kansioihin!**

- **DEV 1 OMISTAA:**
  - `src/server/Services/GameEventBus.luau` *(uusi — yhteinen kevyt Pub/Sub, Order = 2)*
  - `src/server/Services/BounceAndEggService.luau` *(sis. Space Jump, DanceTrainingSession + Social Phonk Party + M11-10 `x2` Click Pop-Up!)*
  - `src/server/Services/ExtractionService.luau`
  - `src/server/Services/CombatAndStealService.luau`
  - `src/server/Services/ThreatDirectorService.luau`
  - `src/server/Services/FTUEService.luau` *(uusi)*
  - `tools/Builders/EscapeTrackWorldBuilder.luau` *(säilytä M11-09:n 10 uniikkia biomirataa ja skaalaa 3 000m / 300m per biomi!)*
  - `src/client/ParkourEngine/MovementController.luau`, `src/client/ParkourEngine/CameraEngine.luau`, `src/client/ParkourEngine/SpeedVFX.luau`
  - `src/client/UI/FlowParkourHudView.luau`, `src/client/UI/HeistHudView.luau`
  - `src/client/Controllers/FTUEController.luau` *(uusi `ModuleScript`!)* & Intercept/Clutch client-efektit (`HeistJuiceController.luau`).
- **DEV 2 OMISTAA:**
  - `src/shared/Config/EggConfig.luau`
  - `src/shared/Config/PetMutationConfig.luau` *(uusi)*
  - `src/shared/Config/RebirthConfig.luau` *(uusi)*
  - `src/shared/Config/RestockShopConfig.luau` *(uusi)*
  - `src/server/Services/PlotAndEconomyService.luau` *(tarjoaa puhtaat julkiset API-metodit DEV 1:lle ja DEV 3:lle!)*
  - `src/server/Services/RestockShopService.luau` *(uusi)*
  - `src/server/Services/RebirthService.luau` *(uusi)*
  - `src/server/Services/PetEnchantService.luau` *(uusi)*
  - `src/server/Services/PetFuseService.luau`
  - 5 Legacy-palvelua: `PromoCodeService.luau`, `DailyQuestService.luau`, `PetCraftAndRebirthService.luau`, `LiveEventService.luau`, `AchievementAndTitleService.luau`
  - `src/client/UI/LobbyShopAndPlotUI.luau` *(Shop Lock, Restock, Rebirth, Index, Enchant & Codes -välilehdet)* + Quest/Rebirth client-näkymät.
- **DEV 3 OMISTAA:**
  - `src/shared/Config/GamepassConfig.luau`
  - `src/shared/Config/DevProductConfig.luau`
  - `src/shared/Config/SeasonPassConfig.luau` *(uusi)*
  - `src/shared/Config/ForeverPackConfig.luau` *(uusi)*
  - `src/server/Services/DevProductService.luau`
  - `src/server/Services/ServerBoostService.luau`
  - `src/server/Services/VipLoungeService.luau` *(säilytä M11-10 VIP Dance Pad `x2` & SSB!)*
  - `src/server/Services/GiftingService.luau` *(uusi)*
  - `src/server/Services/ForeverPackService.luau` *(uusi)*
  - `src/server/Services/SeasonPassService.luau` *(uusi)*
  - `src/server/Services/FriendBoostService.luau` *(uusi)*
  - `src/server/Services/GlobalEventScheduler.luau` *(uusi)*
  - `src/server/Services/AnalyticsTelemetryService.luau` *(uusi)*
  - `src/server/Services/LobbyPlazaUpgradeService.luau` *(säilytä M11-08 high-detail maamerkit!)* & `src/server/Services/LobbyLeaderboardService.luau`
  - `src/shared/Utils/PetVisualBuilder.luau` & `src/client/Controllers/PlotPetMeadowController.luau` *(3D-skaalaus `WeightKg`/`IsHuge` & 31-Highlight-turvallinen Mutaatio-VFX — älä riko `BorderlandsOutlineController.luau`ta!)*
  - `src/client/Controllers/LobbyConversionController.luau` + uudet Monetization / Forever Pack / Season Pass / Event Banner client UI:t.
- **JAETUT YTIMET (`src/shared/Config/GameConfig.luau`, `src/shared/PupupomppuTypes.luau`, `src/shared/Net/Remotes.luau`):**
  - Tee muokkaukset vain **lisäämällä uusia nimettyjä kenttiä omaan selkeästi kommentoituun lohkoosi** (`-- [DEV 1]`, `-- [DEV 2]`, `-- [DEV 3]`) tiedoston loppuun. Älä uudelleennimeä olemassa olevia avaimia äläkä järjestele tiedoston muita osia uudelleen.

### 2.3 Yhteinen DataStore- & Tyyppisopimus (`src/shared/PupupomppuTypes.luau`)
**KRIITTINEN TAAKSEPÄIN YHTEENSOPIVUUS:** Nykyinen DataStore & kaikki palvelut (`PlotAndEconomyService`, `PetFuseService`, `ExtractionService`) käyttävät tyyppiä **`HatchedPetRecord`** kentillä `Uid`, `Name`, `Rarity`, `CashPerSec`. **ÄLÄ uudelleennimeä näitä kenttiä!** Laajenna `HatchedPetRecord`-tyyppiä pelkästään valinnaisilla kentillä:

```luau
-- src/shared/PupupomppuTypes.luau (laajennettu HatchedPetRecord — 100 % taaksepäin yhteensopiva!)
export type HatchedPetRecord = {
	Uid: string,
	Name: string,
	Rarity: EggRarity,
	CashPerSec: number,            -- Valmis efektiivinen base $/s (sis. Gate & Fuse)
	-- [DEV 2 / DEV 3] Uudet valinnaiset endgame-kentät (oletusarvo jos nil vanhoilla tallennuksilla):
	GateMultiplier: number?,       -- 1.0 .. 5.0 (Bronze..Mythic Gate)
	FuseTier: number?,             -- 0 = Normal, 1 = Golden (2.5x), 2 = Rainbow/Prismatic (5.0x)
	WeightKg: number?,             -- 1.0 .. 100.0 (skaalaa 3D-kokoa ja tuloa)
	Mutation: string?,             -- nil | "Radioactive" | "PhonkOvercharged" | "VoidTouched" | "KapustochkaBlessed"
	IsHuge: boolean?,              -- true = 3.5x 3D-koko & dynaaminen 1.5x parhaan normaalin petin tulo
	IsSecret: boolean?,            -- true = Ultra-harvinainen (0.08%–0.5%)
	Trait: string?,                -- nil | "MagnetCash" | "LuckyAura" | "FastHatch" | "HeatExtender" | "HeavyWeight"
	Locked: boolean?,              -- estää vahingossa fuusioimisen/poistamisen (Trading-valmius)
}

-- PupupomppuProfile lisäkentät (kaikki migroidaan turvallisesti oletusarvoilla jos nil):
-- [DEV 1] FTUECompleted: boolean? (default false; auto-true jos vanhalla pelaajalla >=1 pet TAI Cash > 150 TAI BestJumpAltitude > 0)
-- [DEV 2] Rebirths: number? (default 0)
-- [DEV 2] ClaimedIndexMilestones: { [string]: boolean }?
-- [DEV 2] RedeemedCodes: { [string]: boolean }?
-- [DEV 2] DailyQuestState: { DateKey: string, Quests: { any } }?
-- [DEV 2] UnlockedTitles: { [string]: boolean }?, EquippedTitle: string?
-- [DEV 3] ProcessedReceipts: { [string]: boolean }? (idempotenssisuoja — yhdistetty DevProductServiceen)
-- [DEV 3] ForeverPackStep: number?, ForeverPackDayKey: string?
-- [DEV 3] SeasonPassXP: number?, SeasonPassPremium: boolean?, ClaimedFreeTiers: { [number]: boolean }?, ClaimedPremiumTiers: { [number]: boolean }?
-- [DEV 3] PendingGifts: { any }?
-- [DEV 3] LifetimeRobuxSpent: number?
```

### 2.4 Yhteinen `GameEventBus.luau` -sopimus (DEV 1 luo PR #1:ssä)
`src/server/Services/GameEventBus.luau` (`Order = 2`) tarjoaa jäädytetyn, kevyen serverin sisäisen Pub/Sub-rajapinnan (`Fire(topic: string, ...any)` ja `Connect(topic: string, handler: (...any) -> ()): () -> ()`), jotta DEV 1, DEV 2 ja DEV 3 kytkeytyvät ilman kiertoriippuvuuksia:
- `"HeistExtracted"` -> `(player: Player, eggRarity: string, gateTier: number, remainingShields: number, activeEventId: string?)`
  *(DEV 1 ampuu -> DEV 2 laskee Mutaation/Questit/Indexin -> DEV 3 antaa Season Pass XP:n & loggaa Analyticsin)*
- `"EggStolen"` -> `(thief: Player, victim: Player, eggRarity: string, distanceToGate: number, isClutch: boolean)`
  *(DEV 1 ampuu -> DEV 2 päivittää Questit/Saavutukset -> DEV 3 antaa Season Pass XP:n & loggaa Analyticsin)*
- `"PetHatched"` -> `(player: Player, petRecord: HatchedPetRecord)`
  *(DEV 2 ampuu -> DEV 3 antaa Season Pass XP:n & päivittää 3D-mallin/VFX:n)*
- `"GlobalEventChanged"` -> `(eventId: string?, endsAt: number)`
  *(DEV 3 ampuu -> DEV 1 & DEV 2 lukevat aktiivisen eventin Mutaatio-/Luck-bonuksia varten)*

*(Jos DEV 2 tai DEV 3 kehittää rinnakkain ennen PR #1:n mergeä, käytä `script.Parent:FindFirstChild("GameEventBus")`-suojattua optional requirea, niin moduuli toimii heti itsenäisesti ja kytkeytyy automaattisesti mergen jälkeen!)*

---

## OSA 3: TYÖPAKETIT KEHITTÄJÄKOHTAISESTI (VALITSE OMA ROOLISI)

---

### ==============================================================================
### DEV 1 — CORE GAMEPLAY, 3 000m HYPER-GAUNTLET, SOCIAL DANCE, INTERCEPT PvP & 60s FTUE
### Haara: `git checkout -b feat/dev1-hyper-gauntlet-pvp-ftue`
### ==============================================================================

**AUDITOI ENSIN:** Lue `src/shared/Config/GameConfig.luau`, `src/server/Services/BounceAndEggService.luau`, `src/server/Services/ExtractionService.luau`, `src/server/Services/CombatAndStealService.luau`, `src/server/Services/ThreatDirectorService.luau`, `tools/Builders/EscapeTrackWorldBuilder.luau`, `src/client/ParkourEngine/MovementController.luau`, `src/client/UI/FlowParkourHudView.luau` ja `src/client/UI/HeistHudView.luau`.

#### Tehtävä 1.0: Yhteinen `GameEventBus.luau`
- Luo `src/server/Services/GameEventBus.luau` (`Order = 2`, `--!strict`) yllä olevan OSA 2.4 sopimuksen mukaisesti (pcall-suojatut handlerit, puhdas `Disconnect`-funktio ja `OnShutdown`-siivous).

#### Tehtävä 1.1: 3 000 studin Hyper-Gauntlet & Nopeuseskalaatio (Säilytä M11-09 10 uniikkia biomirataa!)
Nykyinen 6 400 studin (~110 s) pakorata on liian pitkä mobiilipelaajille ja hajottaa PvP:n. Muuta se tiiviiksi **40–45 sekunnin Hyper-Gauntletiksi** säilyttäen kaikki 10 `M11-09`-teemabiomin yksilölliset set piecet!
1. **Keskitetyt vakiot (`GameConfig.luau` `[DEV 1]`-lohko):**
   - `TRACK_LENGTH_STUDS = 3000`
   - `GATE_INTERVAL_STUDS = 600`
   - `BIOME_LENGTH_STUDS = 300` (10 satunnaistettua biomia = 2 biomia per porttiväli -> visuaalinen vaihto 4–5 s välein)
   - `MAX_SAFE_RUN_SPEED = 98`
   - `GAME_TITLE = "Speedrun for Pets!"`
2. **5 Extraction-porttia 600 studin välein (`ExtractionService.luau` + `tools/Builders/EscapeTrackWorldBuilder.luau`):**
   - Tier 1 **BRONZE GATE** (`600m`): `1.00x` Cash/s, `+0` Rarity, `1.00x` Heat
   - Tier 2 **SILVER GATE** (`1 200m`): `1.50x` `"Silver "` Pet, `+0` Rarity, `1.25x` Heat
   - Tier 3 **GOLD GATE** (`1 800m`): `2.25x` `"Golden "` Pet, `+1` Rarity, `1.50x` Heat
   - Tier 4 **DIAMOND GATE** (`2 400m`): `3.50x` `"Diamond "` Pet, `+1` Rarity, `1.75x` Heat
   - Tier 5 **MYTHIC END GATE** (`3 000m`): `5.00x` `"Prismatic "` Pet, `+2` Rarity, `2.00x` Heat
   - Säilytä jokaisen portin ympärillä 22 studin `NoCampZone`.
   - **TÄRKEÄ:** Säilytä `EscapeTrackWorldBuilder.luau`:n kaikki 10 uniikkia biomirataa (`Winter`, `Prehistoric Forest`, `Deep Waters`, `Hell`, `Ancient Ruins`, `Mythical Paradise`, `Shadow Realm`, `Harvest Fields`, `Phantom Harbor`, `Nuclear Wasteland`) ja skaalaa jokainen biomi tiiviiseen `300m`-pituuteen!
   - **Poista KAIKKI kovakoodatut `6400`, `1280` ja `256` -viittaukset** (progress bar, etäisyys-HUD, void-palautus, `AntiCheatService` tarkistus, CFrame-AI waypoint-taulukko `ThreatDirectorService.luau`). Generoi AI-waypointit dynaamisesti radan todellisen pituuden mukaan (20–25 studin välein = ~120–150 waypointia).
3. **Hyper Speed Escalation:**
   - Kerro juoksunopeus porttivyöhykkeen mukaan (sekä kantaja että jahtaaja samassa segmentissä, säilyttäen kantajan ~88 % suoranopeussuhteen):
     - `0–600m`: `1.00x` | `600–1200m`: `1.10x` | `1200–1800m`: `1.22x` | `1800–2400m`: `1.34x` | `2400–3000m`: `1.46x` (katto `MAX_SAFE_RUN_SPEED = 98`).
   - Client-juice (`CameraEngine.luau` + `SpeedVFX.luau`): dynaaminen FOV-skaalaus (`70 -> 86`) nopeuden ja Flow-kombon mukaan + kevyt, ei-allokoiva speedlines-efekti yli 72 stud/s vauhdissa.

#### Tehtävä 1.2: Mobiiliystävällinen "Low Skill Floor, High Skill Ceiling" -Parkour & Social Phonk Party Dance Pad
1. **Pääkaista (Main Lane):** Poista pääkaistalta pakolliset Wall-Run- tai Dash-kuilut. Pääkaistan on oltava 100 % läpäistävissä pelkällä peukalo-ohjaimella ja hyppynapilla (levennä jyrkimmät mutkat 15–16 studin levyisiksi).
2. **Sivukaistat & Ylätasot:** Sijoita Wall-Run-seinät, Boost-rampit ja 6.5 studin taitopalkit nopeammiksi oikoteiksi, joilla taitava kantaja karistaa jahtaajat.
3. **Input-tuntuma (60 FPS Mobile):** Lisää `src/client/ParkourEngine/MovementController.luau`:hun **Coyote Time (`0.14 s`)** ja **Jump Input Buffering (`0.14 s`)**. Varmista mobiilin Auto-Sprint + selkeät ≥`52x52 px` kosketusnapit (Dash, Slide, Carrot Bat, Sticky Cabbage Trap) peukalovyöhykkeellä.
4. **Social Phonk Party Dance Pad (`BounceAndEggService.luau` — säilytä M11-10 `x2` Click Pop-Up & SSB!):**
   - Kun pelaaja tanssii `PlotTrainingPad`illa ja 35 studin säteellä lobbyssa tanssii muita pelaajia yhtä aikaa, jokainen lisätanssija antaa **`+15 % Party Jump Speed`** -bonuksen (max `+75 %` = 5 lisätanssijaa).
   - Aseta pelaajalle attribuutti `DancePartyBonusPct` & näytä elävä kelluva merkki padin yllä: **`🎵 PHONK PARTY: +30% SPEED (3 Dancers)`**.

#### Tehtävä 1.3: "INTERCEPT ALERT!" Live-PvP-hälytys & TikTok "Clutch Steal" -klippimoottori
1. **Hälytyslogiikka (`BounceAndEggService.luau` + `CombatAndStealService.luau`):**
   - Kun pelaaja nappaa avaruudesta **Epic tai harvinaisemman** munan (`Epic`, `Brainrot`, `Legendary`, `Creator`, `Mythic`, `Cosmic`) TAI varastaa sellaisen kesken radan, lähetä `InterceptAlertEvent` kelpoisille pelaajille (eivät kanna munaa, eivät ole FTUE:ssa, eivät ole cooldownilla).
   - HUDiin tulee 4.5 sekunnin pulssiva banneri harvinaisuusvärillä: **`[⚡ STEAL <RARITY> EGG! — <Dist>m]`**. Max 1 banneri kerrallaan; korkeampi harvinaisuus yliajaa alemman.
2. **Server-auktoritatiivinen Intercept-teleportti (`RequestIntercept`):**
   - Client EI lähetä koordinaatteja. Serveri validoi:
     1. Kutsuja on elossa, ei kanna munaa, ei FTUE:ssa, henkilökohtainen cooldown `6.0 s` kulunut.
     2. Kohde on yhä `InRun`, kantaa Epic+ munaa, ei FTUE:ssa.
     3. Kohde EI ole 22 studin `NoCampZone`:ssa.
     4. Kohde EI ole viimeisellä `180` studilla ennen Mythic End Gatea (`EndGateZ + 180` suoja-alue).
   - Jos kohde ehti porttiin, palauta siisti notifikaatio (`"Too late — target escaped!"`).
   - **Reilu spawn-matematiikka:** Laske kohteen lähin waypoint `idx`. Valitse turvallinen waypoint `idx + math.random(4, 7)` (65–110 stud kantajan ETEEN, pois `NoCampZone`ista), sijoita jahtaaja `FloorY + 4` tasolle katse kantajaan, aseta tila `InRun` + `CollisionService` oikeaan ryhmään, ilmoita `AntiCheatService`lle laillinen teleportti ja anna **`0.55 s` spawn-asettumisviive** ennen kuin Carrot Bat voi osua.
3. **Clutch Steal -klippiefekti (`HeistJuiceController.luau`):**
   - Laukeaa, kun ryöstö tapahtuu `< 160` studin päässä mistä tahansa Extraction-portista TAI muna on `Mythic`/`Cosmic`.
   - Client-efekti (ei pysäytä serverin fysiikkaa!): lyhyt FOV-isku + kameran tärähdys + Phonk-bassdrop (kunnioittaa `[M]`-mykistystä) + ruudun alakulmaan 2.5 s deadpan-Patrik-popup (`"...Brutal."`, `"Acceptable theft."`, `"Skill issue. Good."`).
4. **Kytke `GameEventBus`:** Ammu `"HeistExtracted"` ja `"EggStolen"` oikeilla parametreilla.

#### Tehtävä 1.4: Zero-Friction 60 sekunnin ohjattu FTUE (`FTUEService.luau` + `src/client/Controllers/FTUEController.luau`)
1. **DataStore & Migraatio:** Lue `FTUECompleted` pelaajadatasta. Jos kenttä on `nil` mutta pelaajalla on jo `>= 1` petti TAI `Cash > 150` TAI `BestJumpAltitude > 0`, aseta automaattisesti `FTUECompleted = true` (vanhat testaajat eivät joudu tutoriaaliin).
2. **Popup-suoja:** Aseta pelaajalle attribuutti `IsInFTUE = true` tutoriaalin ajaksi; Starter Pack, Spin Wheel ja Playtime Gifts -popupit kunnioittavat tätä eivätkä keskeytä tutoriaalia.
3. **3-vaiheinen ohjattu putki animoidulla 3D `Beam`-polulla maassa (`FTUEController.luau`, `ModuleScript`!):**
   - **STEP 1 (`LAUNCH`):** Beam tontin edestä kultaiselle Space Jump Padille. Yläpalkki: **`STEP 1/3: Jump on the Golden Pad to Launch into Space! 🚀`**
   - **STEP 2 (`ESCAPE`):** `IsInFTUE = true` -> 100 % PvP-suoja (ei voi lyödä/ryöstää, ei `InterceptAlert`ia). Spawnaa vain 1 hidas, dramaattinen AI-vartija (`0.78x` nopeus). Beam + jättimerkki Bronze Gatelle (600m): **`STEP 2/3: Run to the BRONZE GATE with your Egg! 🏃`**. Void-fall edge case: palauta pelaaja edelliselle turvalliselle waypointille munan kanssa (ensimmäistä munaa ei voi menettää).
   - **STEP 3 (`HATCH`):** Bronze Gate teleporttaa kotiin -> Beam `EggIncubator_1`:een: **`STEP 3/3: Place & Hatch your First Pet! 🥚`**. Serveri yliajaa ensimmäisen FTUE-munan kuoriutumisajaksi **`3 sekuntia`**! Kuoriutumisen jälkeen: `FTUECompleted = true`, `IsInFTUE = false`, +$150 bonus, juhlaefekti, 6 s vihje: **`AWESOME! Dance on your Pad to jump higher & steal rarer eggs!`**
   - **Disconnect-suoja:** Jos pelaaja lähtee kesken Step 2:n/3:n, palatessa jatketaan siististi oikeasta vaiheesta (ei koskaan pehmeää jumia).

#### DEV 1 Valmistumiskriteerit
- `./scripts/check.ps1` (tai `.sh`), `selene tools/` ja `rojo sourcemap default.project.json` = 0 virhettä.
- Ei yhtään kovakoodattua `6400`/`1280` -jäännettä; kaikki 10 M11-09 biomirataa säilytetty 300m pituudessa.
- Testattu: 1 pelaajan täysi 60s FTUE, 2 pelaajan Intercept + Clutch Steal, Mobile Device Emulator -testi, ei muistivuotoja `PlayerRemoving`:ssä.

---

### ==============================================================================
### DEV 2 — TALOUS, SHOP LOCK + 5 MIN RESTOCK, MUTAATIOT/PAINO/HUGE, REBIRTH & LEGACY-ELVYTYS
### Haara: `git checkout -b feat/dev2-economy-mutations-rebirth`
### ==============================================================================

**AUDITOI ENSIN:** Lue `src/shared/Config/EggConfig.luau`, `src/server/Services/PlotAndEconomyService.luau`, `src/server/Services/PetFuseService.luau`, `src/shared/Config/LegUpgradeConfig.luau`, `src/shared/Config/SkyBiomeConfig.luau`, `src/shared/Config/ToolConfig.luau`, `src/client/UI/LobbyShopAndPlotUI.luau`, sekä KAIKKI 5 legacy-palvelua (`PromoCodeService`, `DailyQuestService`, `PetCraftAndRebirthService`, `LiveEventService`, `AchievementAndTitleService`).

#### Tehtävä 2.1: Shop vs. Heist -kannibalisaation lopettaminen & 5 min Global Restock Shop
1. **Shop Lock (`src/shared/Config/EggConfig.luau` + `PlotAndEconomyService.luau`):**
   - Lisää jokaiselle 9 munalle `ShopPurchasable: boolean`:
     - `Common`, `Rare`, `Festive` = `true`
     - `Epic`, `Brainrot`, `Legendary`, `Creator`, `Mythic`, `Cosmic` = `false`
   - Serverin Cash-osto-endpoint hylkää armottomasti kaikki `ShopPurchasable == false` -ostot (loggaa varoitus exploit-yrityksestä).
   - Lobbyn Egg Shop UI (`LobbyShopAndPlotUI.luau`) näyttää silti kaikki 9 munaa houkuttelevina tavoitekortteina, mutta lukittujen munien napissa lukee hohtavana **`SKY HEIST ONLY 🚀`** + `Min Altitude: <MinY>m`.
2. **5 minuutin Global Restock Shop (`RestockShopConfig.luau` + `RestockShopService.luau` + UI):**
   - *Grow a Garden* -tyylinen globaalisti synkronoitu vaihtuva kauppa!
   - Käytä determinististä siementä `local cycleId = math.floor(workspace:GetServerTimeNow() / 300)` + `Random.new(cycleId * 7919 + 1337)`, jotta **kaikilla maailman servereillä on täsmälleen sama varasto samalla kellonlyömällä**.
   - Varaston kategoriat (rajoitettu stock per pelaaja per sykli, ostetaan Cashilla):
     - **Heist Gear & Consumables:** Sticky Cabbage Pack, Luck Elixir (+35% Space Jump Luck 5 min), Extra Shield Potion (+1 PvE/Heist Shield 1 juoksuun, max 2), Speed-to-Launch Espresso (2x Dance Pad treeni 5 min).
     - **Rotating Fusion Eggs:** Common (varma stock), Rare (70 % chance), Festive (35 % chance, 1–2 kpl/sykli).
     - **Rare Trails:** 1 satunnainen teematraili alennuksella/rajoitetulla varastolla.
   - Live-ajastin HUDissa/kaupassa: **`RESTOCK IN 04:32`** + serveri-ilmoitus syklin vaihtuessa kun harvinainen tuote ilmestyy varastoon (`"🔥 RESTOCK! Luck Elixir & Festive Egg are IN STOCK!"`).

#### Tehtävä 2.2: 100+ tunnin Endgame — Paino (`kg`), Mutaatiot, Huge/Titanic & Secret Petit
Luo `src/shared/Config/PetMutationConfig.luau` ja integroi se munan kuoriutumiseen (`PlotAndEconomyService.luau`, laajentaen `HatchedPetRecord`-rakennetta):
1. **Painojärjestelmä (`WeightKg`):**
   - Jokainen kuoriutuva petti arpoo serverillä painon:
     - `1.0 – 5.0 kg` (Standard, 72 %): `1.00x` Cash/s
     - `5.1 – 15.0 kg` (Heavy, 20 %): `1.25x` Cash/s
     - `15.1 – 40.0 kg` (Giant, 6.5 %): `1.75x` Cash/s
     - `40.1 – 100.0 kg` (TITANIC, 1.5 %): `3.00x` Cash/s + serverikuulutus!
   - Paino vaikuttaa 3D-mallin kokoon niityllä (DEV 3 lukee `pet.WeightKg`:n) ja näkyy pet-kortissa (`"42.8 kg TITANIC"`).
2. **4 Mutaatiota (ei saatavilla kaupasta -> vain Sky Heist / Event!):**
   - **`Radioactive` (`3.0x`):** 18 % mahis jos muna saatiin Nuclear Wasteland -portin läpi tai Radioactive-syklissä (tai 4 % random Heist-roll).
   - **`PhonkOvercharged` (`5.0x`):** 25 % mahis jos muna napattiin/tuotiin portista **2x Phonk Fever / Brainrot Invasion** -eventin aikana.
   - **`VoidTouched` (`8.0x`):** 35 % mahis **Mythic Gate -clutchista** (pelaaja selvisi Mythic End Gatesta läpi kun kilpiä oli jäljellä `<= 1`)!
   - **`KapustochkaBlessed` (`12.0x`):** 20 % mahis **Kapustochka Meteor Shower** -eventin aikana napatusta munasta.
3. **Huge & Secret Petit (`IsHuge`, `IsSecret`):**
   - Lisää `0.25 %` mahis Epic+ Heist-munista (kasvaa Luckin ja Mythic Gaten mukana, max `1.5 %`) kuoriutua **HUGE-versiona** (`IsHuge = true`), sekä `0.08 %` mahis **SECRET**-pettiin (esim. `Secret Golden Patrik`, `Secret Kapustochka Emperor`).
   - **Dynaaminen tulo (Pet Sim 99 -malli):** `IsHuge`-petin `Cash/s` lasketaan aina dynaamisesti pelaajan omistaman parhaan normaalin petin mukaan: `math.max(normalCashPerSec, bestNormalPetCashPerSec * 1.5) * mutationMult * fuseMult`. Näin Huge-petti ei koskaan vanhene!
   - Serverikuulutus + kimalteleva banneri kaikille pelaajille Huge/Secret-kuoriutumisesta, ja ammu `GameEventBus:Fire("PetHatched", player, petRecord)`.
4. **Pet Locking & Inventory Safety:** Lisää `TogglePetLock(petUid)` RemoteEvent, jottei pelaaja voi vahingossa fuusioida Huge/Secret/Mutated-pettejään `PetFuseService.luau`:ssa.

#### Tehtävä 2.3: Eksponentiaalinen Rebirth / Ascension & Trait/Enchant Cash Sink
1. **Rebirth (`src/shared/Config/RebirthConfig.luau` + `src/server/Services/RebirthService.luau`):**
   - Eksponentiaalinen hintakaava: Rebirth `N` maksaa `50_000 * (4.5 ^ (N - 1))` Cashia (R1 = $50k, R2 = $225k, R3 = $1.01M, R4 = $4.55M, R5 = $20.5M, R10 = ~$15B jne. — ei koskaan lopu 2 tunnissa!).
   - **Mitä nollautuu:** Vain `Cash`, `JumpPower`, `DancePadLevel`, `EquippedLegs` / `OwnedLegs`.
   - **Mitä EI KOSKAAN nollata:** Petit, varusteslotit, Gamepassit, Trail/Dance-kosmetiikka, Egg Index, Rebirthit, Season Pass, Promokoodit.
   - **Palkinnot per Rebirth:**
     - Pysyvä `+50 % Cash` ja `+25 % Space Jump Apex` -kerroin per Rebirth (pinoutuva).
     - Rebirth 1, 3, 5 -> avaa **+1 lisähautomon** tontille (3 -> 6 aktiivista hautomoa!).
     - Visuaalinen tonttitaso (attribuutti `PlotTier`: `R0 = Meadow`, `R1-2 = Stone Ranch`, `R3-4 = Golden Fence`, `R5+ = Patrik Mansion`).
2. **Trait / Enchant Machine (`src/server/Services/PetEnchantService.luau` + UI — loputon Cash Sink):**
   - Pelaaja voi rullata mille tahansa omistamalleen petille passiivisen Traitin kasvavalla Cash-hinnalla (esim. `$25k` -> skaalautuu Rebirthin ja petin harvinaisuuden mukaan):
     - `MagnetCash` (+15 % CashCollector-kapasiteetti & automaattikeruu läheltä)
     - `LuckyAura` (+12 % Space Jump Luck per varustettu petti, max +60 %)
     - `FastHatch` (-8 % hautomisaika per petti, max -40 %)
     - `HeatExtender` (+15 % pitempi 2x Heat-kesto)
     - `HeavyWeight` (+20 % mahdollisuus Giant/Titanic-painoon seuraavissa munissa)
   - Huom: Ei riko PvP-juoksunopeustasapainoa!

#### Tehtävä 2.4: Egg Index -virstanpylväspalkinnot & 5 Legacy-palvelun täysi elvytys
1. **Egg Index Milestones (`PlotAndEconomyService.luau` + `LobbyShopAndPlotUI.luau`):**
   - Käytä olemassa olevaa `DiscoveredPetNames`-dataa (64 pettiä). Lisää lunastettavat pysyvät palkinnot:
     - `15/64`: **+10 % pysyvä Space Jump Luck**
     - `30/64`: **+1 pysyvä Pet Equip Slot**
     - `45/64`: **+25 % pysyvä Pet Cash/s**
     - `64/64`: **Secret "Golden Patrik Crown"** -kosmetiikka + **pysyvä 2x Heat -kerroin**!
2. **Elvytä kaikki 5 legacy-palvelua irti vanhasta `Coins`-valuutasta suoraan `PlotAndEconomyService.Cash`-talouteen:**
   - `PromoCodeService.luau`: Kytke `Cash`- ja muna-/Luck-palkintoihin (julkaisukoodit `"PATRIK"`, `"KAPUSTOCHKA"`, `"SPEEDRUN"`, `"REWOL"`), idempotentti `RedeemedCodes`-tarkistus DataStoreen + siisti UI-nappi.
   - `DailyQuestService.luau`: Korvaa vanhat Boss-tehtävät uusilla `GameEventBus`-tehtävillä (`"Escape through Gold Gate 2x"`, `"Hatch 5 Eggs"`, `"Steal 1 Egg in PvP"`, `"Collect 10 Kapustochka"`, `"Reach 1,200m Altitude"`). Palkinnot skaalautuvat Rebirthin mukaan (Cash + Luck Boost + Season Pass XP).
   - `PetCraftAndRebirthService.luau`: Siivoa/deprekoi vanha `Coins`-logiikka ja ohjaa kutsut puhtaasti uuteen `RebirthService` + `PetFuseService` -putkeen (nolla kuollutta koodia).
   - `LiveEventService.luau`: Korjaa vanha `Workspace.Lobby`-polku osoittamaan uuteen **`Workspace.World.Lobby`**-kansioon, vaihda palkinnot `Cash` + `Kapustochka` -järjestelmään ja kuuntele DEV 3:n `"GlobalEventChanged"`-signaalia.
   - `AchievementAndTitleService.luau`: Kytke `GameEventBus`iin (`First Heist`, `Clutch Thief`, `Mythic Runner`, `Titanic Breeder`, `Rebirth Master`) ja näytä valittu titteli pelaajan pään päällä BillboardGui:ssa.

#### DEV 2 Valmistumiskriteerit
- `./scripts/check.ps1` (tai `.sh`) ja `rojo sourcemap default.project.json` = 0 virhettä.
- Talous kestää 10+ Rebirthiä ilman overflowta (turvallinen lyhennysformaatti `$1.25M`, `$4.80B`, `$12.4T`).
- Shop exploit -testi estää `Epic..Cosmic` Cash-oston 100 % varmasti.
- Kaikki 5 legacy-palvelua ajavat 0 konsolivirheellä uuden `Cash`-talouden päällä.

---

### ==============================================================================
### DEV 3 — TOP-100 MONETISAATIO, 30 MIN LIVE-OPS, SCULTA 3D & ANALYTICS
### Haara: `git checkout -b feat/dev3-monetization-events-visuals`
### ==============================================================================

**AUDITOI ENSIN:** Lue `src/shared/Config/GamepassConfig.luau`, `src/shared/Config/DevProductConfig.luau`, `src/server/Services/DevProductService.luau`, `src/server/Services/ServerBoostService.luau`, `src/server/Services/VipLoungeService.luau`, `src/server/Services/LobbyPlazaUpgradeService.luau`, `src/server/Services/LobbyLeaderboardService.luau`, `src/shared/Utils/PetVisualBuilder.luau`, `src/client/Controllers/PlotPetMeadowController.luau`, `src/client/Controllers/BorderlandsOutlineController.luau` sekä `assets/models/*.glb`-kansio.

#### Tehtävä 3.1: Huippu-ARPDAU Eettinen Monetisaatio (Idempotentti & Compliance-Safe)
Kaikki Developer Product -ostot kulkevat yhden keskitetyn, 100 % idempotentin `MarketplaceService.ProcessReceipt`-käsittelijän läpi (`DevProductService.luau`: `ProcessedReceipts[receiptInfo.PurchaseId]` tarkistus + `DataStoreService:UpdateAsync` tallennus ennen `Enum.ProductPurchaseDecision.PurchaseGranted` palautusta!). Jos ID on vielä `0` Creator Hubissa, tarjoa puhdas Studio-testitila (`RunService:IsStudio()`).

1. **Robux Gifting System (`src/server/Services/GiftingService.luau` + UI):**
   - Lisää **`🎁 Gift to Player`** -nappi jokaiseen 6 Gamepassiin (`VIP Crown`, `2x Cash`, `2x Jump Power`, `Super Lucky`, `+4 Pet Slots`, `Fast Hatch & Auto`), Starter Packiin ja Bundleihin.
   - Server-putki: Client valitsee serverin pelaajan (`targetUserId`) -> kutsuu `SetPendingGiftTarget(targetUserId, productKey)` -> serveri validoi, ettei kohde omista jo kyseistä Gamepassia -> promptaa vastaavan Gift-DevProductin -> `ProcessReceipt` myöntää tuotteen kohteelle (jos kohde lähti serveriltä kesken oston: tallenna kohteen `PendingGifts`-jonoon DataStoren `UpdateAsync`:lla!), ampuu ilotulituksen ja koko serverin kultaisen bannerin: **`🎁 [Gifter] gifted VIP CROWN to [Receiver]!`**.
2. **Forever Pack (`src/shared/Config/ForeverPackConfig.luau` + `src/server/Services/ForeverPackService.luau` + UI):**
   - Loputon rullaava palkintoraita:
     - Step 1: `FREE` ($500 Cash) -> Step 2: `49 R$` (Festive Egg + 10m 2x Luck) -> Step 3: `FREE` (+150 Jump Power) -> Step 4: `99 R$` (Brainrot Egg + 15m 2x Heat) -> Step 5: `FREE` (2x Spin) -> Step 6: `199 R$` (Creator Egg + Guaranteed Mutation Roll) -> Step 7: `FREE` ($5,000) -> Step 8: `399 R$` (Mythic Egg + 3% Huge Chance) -> sykli skaalautuu loputtomasti ja nollautuu päivittäin (UTC).
   - Näytä seuraavat 5 palkintoa vaakasuorassa korttirivissä kirkkailla `"FREE!"` ja `"NEXT"` -merkeillä.
3. **Server-Wide "ADMIN EVENT" Trigger (`ServerBoostService.luau` / `DevProductService.luau`):**
   - Lisää 2 valas-DevProductia:
     - **`399 R$`: TRIGGER 2x PHONK FEVER (10 min)** — koko serverille 2x Brainrot/Creator + `PhonkOvercharged (5x)` mutaatiomahis!
     - **`799 R$`: TRIGGER KAPUSTOCHKA METEOR SHOWER (10 min)** — koko serverille 3x Cosmic Luck + `KapustochkaBlessed (12x)` mutaatiomahis!
   - **Visuaalinen flex (Valasmagneetti):** Ostajan 3D-avatar ilmestyy jättiläiskokoisena (`Players:CreateHumanoidModelFromUserId`, 12x skaala) leijumaan taivaalle keskusaukion ja Patrikin yläpuolelle koko eventin ajaksi + koko serverin banneriin kultainen kiitosilmoitus.
4. **Heist Season Pass ("Patrik's Heist Pass" — `SeasonPassConfig.luau` + `SeasonPassService.luau` + UI):**
   - 30-tasoinen 30 päivän kausipassi: Ilmainen raita + **399 R$ Premium-raita** + **99 R$ Skip Tier** + **1 499 R$ Unlock All**.
   - Kuuntelee `GameEventBus`ia (`HeistExtracted`, `EggStolen`, `PetHatched`) ja myöntää XP:tä suoraan pelaamisesta.
   - Tier 30 pääpalkinto: Limited Edition Season Huge Pet (`Huge Cyber Patrik`).
5. **Compliance-Safe Exclusive Pets (UK/NL/BE/AU -suoja):**
   - Tarkista pelaajan liittyessä `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` (`pcall`-suojattuna; tarkista API `context7`:lla tarvittaessa).
   - Jos `false`: näytä Exclusive Egg -kauppa selkeillä, läpinäkyvillä prosenteilla (`1x 249 R$`, `3x 699 R$`, `10x 1 999 R$`).
   - Jos `true`: vaihda UI automaattisesti **Direct Purchase Exclusive Bundle** -tilaan (ei satunnaisuutta, pelaaja tietää 100 % mitä saa), jotta peliä ei koskaan moderoida tai blokata alueellisesti.
6. **Friend Boost & Private Server -taloussääntö (`FriendBoostService.luau`):**
   - Tarkista `pcall`-suojatulla `player:IsFriendsWith(otherPlayer.UserId)`-kutsulla serverillä `PlayerAdded`/`PlayerRemoving`-tapahtumissa (välimuistitettuna!).
   - Myönnä **`+10 % Cash & +10 % Luck` per kaveri samalla serverillä (max `+50 %`)**. Näytä HUDissa kompakti vihreä badge + iso **`INVITE FRIENDS (+10% LUCK!)`** -nappi, joka tarkistaa `SocialService:CanSendGameInviteAsync` ja kutsuu `SocialService:PromptGameInvite(LocalPlayer)`.
   - **Private Server -sääntö:** Jos `game.PrivateServerId ~= ""` TAI `#Players:GetPlayers() < 4`, anna treenata ja pelata normaalisti, mutta lukitse **+100 % PvP-Luck -bonus ja Mythic Gate Prismatic (5x)** vain julkisille servereille (`>= 4` pelaajaa). Näytä selkeä tietopalkki privaattiserverillä (`"Join a Public Server (4+ players) for +100% PvP Luck & 5x Prismatic!"`).

#### Tehtävä 3.2: Automaattinen 30 min Globaaali Live-Event Scheduler (`GlobalEventScheduler.luau`)
3 hengen tiimi tarvitsee 24/7 pyörivän Live-Ops-koneen:
1. Synkronoi globaalisti `workspace:GetServerTimeNow()`-ajalla (identtinen kaikilla servereillä!):
   - Joka tunnin **`:00 – :10`**: **KAPUSTOCHKA METEOR SHOWER** (taivas vaihtuu smaragdi-kultaiseksi, hohtavia kaalimeteoreita putoaa radalle & keskusaukiolle, 3x Cosmic/Mythic-buusti, `KapustochkaBlessed` mutaatio aktiivinen).
   - Joka tunnin **`:30 – :40`**: **BRAINROT INVASION / 2x PHONK FEVER** (neon-violetti taivaspulssi, jättimäinen ilmeetön Patrik katsoo taivaalta, 2x Brainrot/Creator odds, `PhonkOvercharged` mutaatio aktiivinen).
2. Näytä keskusaukion Global Timer -taulussa ja HUDin yläreunassa reaaliaikainen laskuri seuraavaan eventtiin (`"☄️ METEOR SHOWER IN 14:22"`).
3. Ammu `GameEventBus:Fire("GlobalEventChanged", eventId, endsAt)` eventin alkaessa ja päättyessä.
4. **Saturday "Admin Abuse" Panel:** Luo kevyt, vain Group Rank >= 255 / Studio-omistajille näkyvä Admin-paneeli (100 % server-validoitu UserId/Rank-tarkistus!), jolla tiimi voi laukaista lauantain Discord-tapahtumissa Mega Meteor Showerin, Global Server Luckin tai antaa koko serverille ilmaisen Event-munan yhdellä napilla.

#### Tehtävä 3.3: Sculta 3D -Integrointi, 31-Highlight-Turvallinen Hero Pet VFX & Soft Launch Analytics
1. **Lobby Sculta `.glb` -maamerkit (`LobbyPlazaUpgradeService.luau` — säilytä M11-08 high-detail fallbackit!):**
   - Tarkista `assets/models/`-kansion 6 validoitua Sculta-mallia (`starter_egg_pedestal`, `server_boost_totem`, `vip_golden_arch`, `pet_fuse_machine`, `leaderboard_trophy_podium`, `gift_chest_stand`) komennolla `python .agents/skills/sculta-to-roblox/scripts/validate_glb.py <polku>`.
   - Rakenna `LobbyPlazaUpgradeService.luau`:hun puhdas Asset-loader, joka käyttää `ReplicatedStorage/Assets/Models` (tai `ServerStorage`) tuotuja 3D-malleja automaattisesti heti kun ne on importattu Studioon, ja säilyttää `M11-08` high-detail proseduraaliset mallit fallbackina!
   - Lisää keskusaukiolle selkeällä näköyhteydellä paikat uusille asemille (Restock Shop, Rebirth Pedestal, Enchant Machine, Forever Pack Stand).
2. **3D Pet Visuals — Paino, Huge & Mutaatio-Aurat (`src/shared/Utils/PetVisualBuilder.luau` + `PlotPetMeadowController.luau`):**
   - Päivitä `PetVisualBuilder.luau` lukemaan `pet.WeightKg`, `pet.IsHuge` ja `pet.Mutation`:
     - Skaalaa 3D-mallia sujuvasti `WeightKg`:n mukaan (`1 kg = 1.0x` -> `100 kg = 2.4x`) ja `IsHuge == true` -> **`3.5x` jättikoko** (korjaa Y-offset skaalan mukaan, ettei petti uppoa maahan!).
   - **PAKOLLINEN 31-HIGHLIGHT-SUOJA (`M11-11`):** Robloxissa on kova **31 aktiivisen `Highlight`-instanssin katto** per client, ja `BorderlandsOutlineController.luau` käyttää jo `<= 28` Highlightin poolia (yhdistäen niittypetit `PlotRoamingPetsModel`-ryhmään). **ÄLÄ KOSKAAN luo pet-kohtaisia `Highlight`-instansseja `PetVisualBuilder.luau`:ssa!** Toteuta kaikki 4 Mutaatio-auraa nollalla `Highlight`illa käyttäen kevyitä `ParticleEmitter` + `Neon`-kehäosia / `ForceField`-auraa / `PointLight`ia:
     - `Radioactive`: neonvihreä `ForceField`/rengashehku + nousevat vihreät kuplat
     - `PhonkOvercharged`: sähkövioletti pyörivä neon-rengas + kipinät
     - `VoidTouched`: tumma-magenta tyhjiökehä + tummat kipinät
     - `KapustochkaBlessed`: kultainen kruunuvalo + leijuvat kultalehdet
   - Lisää kuoriutumis-VFX:ään dramaattinen kamerazoom, värikoodattu sädekeila ja extra-shokkiaalto kun kuoriutuu `Mutated`, `Titanic (>40 kg)`, `Huge` tai `Secret`!
3. **Soft Launch Telemetry (`src/server/Services/AnalyticsTelemetryService.luau`):**
   - Tarkista Roblox 2026 `AnalyticsService`-metodisignatuurit `context7` MCP:llä ennen koodausta!
   - Kytke (`pcall`-suojattuna):
     - `LogOnboardingFunnelStepEvent`: Step 1 Joined -> Step 2 Launched Space Jump -> Step 3 Reached Bronze Gate -> Step 4 Hatched First Pet (`FTUECompleted`) -> Step 5 Used Dance Pad -> Step 6 Second Heist.
     - `LogEconomyEvent`: Cash-lähteet ja sinkit (Rebirth, Enchant, Restock, Upgrades) + Robux-tuotteiden konversiot.
     - `LogCustomEvent`: Intercept-klikkausprosentti, Clutch Steal -määrät, keskimääräinen Extraction Gate -taso (Bronze vs. Mythic).

#### DEV 3 Valmistumiskriteerit
- `./scripts/check.ps1` (tai `.sh`) ja `rojo sourcemap default.project.json` = 0 virhettä.
- `ProcessReceipt` on 100 % idempotentti (tuplakuitti ei koskaan anna tuplapalkintoa).
- `PolicyService` compliance-haara toimii virheettömästi molemmissa tiloissa (`true` / `false`).
- 30 min Event Scheduler synkronoituu `GetServerTimeNow()`-ajalla ilman driftiä.
- 16 Huge/Mutated-pettiä niityllä pitää 60 FPS mobiiliemulaattorissa EIKÄ riko `BorderlandsOutlineController`in 31-Highlight-rajaa!

---

## OSA 4: LOPULLINEN INTEGROINTI-, SAVUTESTI- & TEAMSYNC-LISTA (ENNEN MERGEÄ `main`-HAARAAN)

Jokainen kehittäjä (DEV 1, DEV 2, DEV 3) suorittaa oman työpakettinsa päätteeksi:
1. Aja `./scripts/check.ps1` (tai `./scripts/check.sh`) -> **0 Selene-virhettä, 0 StyLua-poikkeamaa**.
2. Aja `rojo sourcemap default.project.json` -> **0 rakennevirhettä**.
3. Päivitä `docs/ROADMAP.md`, `docs/tasks.json`, `docs/PUPUPOMPPU_SPEC.md` ja committaa `docs/done/<TASK_ID>.txt`.
4. Aja Playtest Roblox Studiossa (`Roblox_Studio` MCP `start_stop_play` + `get_console_output`, tai `robloxstudio-pro` moninpelitesti):
   - **Testi A (Solo FTUE):** Tuore profiili -> 60 sekunnissa Launch -> Bronze Gate (600m) -> 3s Hatch -> Petti niityllä.
   - **Testi B (2+ pelaajan PvP):** Pelaaja 1 nappaa Epic/Mythic-munan -> Pelaaja 2 näkee `INTERCEPT ALERT!` -> klikkaa -> teleporttaa turvallisesti eteen -> ryöstö `<160m` portista -> `ClutchStealVFX` + deadpan Patrik.
   - **Testi C (Talous & Endgame):** Lukittu Cosmic-muna estetty kaupassa, 5 min Restock toimii, Mutaatio + Paino + Huge skaalautuvat 3D-niityllä ilman 31-Highlight-ylivuotoa, Rebirth nollaa vain Cash/Jump ja avaa uuden hautomon, kaikki 5 legacy-palvelua toimivat `Cash`-valuutalla.
   - **Testi D (Monetisaatio & Live-Ops):** Forever Pack, Gifting, Season Pass XP, Friend Boost, 30 min Event Scheduler ja Analytics-loggaus 0 konsolivirheellä.
5. Kuittaa työ valmiiksi Discordissa (`team_sync.py finish <TASK_ID>` / `send --tag DONE "..."`) ja tägää Rojo-host (`@Tappaja567`), jotta uudet skriptit synkkautuvat Team Createen.
6. Kirjoita tiivis loppuraportti: muutetut/luodut tiedostot, kuntotarkistustaulukko (työkalut + MCP + TeamSync), mahdolliset käsin luotavat Creator Hub ID:t (`GamepassConfig`, `DevProductConfig`) sekä varmistus, että PR on valmis mergeen.
