# MASTER ARCHITECTURE PROMPT — M15: PROGRESSION 2.0, OVERCLOCK GAMBLING, STREAK RESTORE & ACTIVE BUDDY
## SPEEDRUN FOR PETS! (Rewol Studio — 3-Dev Parallel Production Sprint)

> **KÄYNNISTYSKOMENTO ANTIGRAVITYLLE:**
> `"Lue M15_PROGRESSION_OVERCLOCK_MASTER_PROMPT.md kokonaan. Olen DEV [1 / 2 / 3]. Luo oma M15-Git-haara ajantasaisesta mainista, auditoi ensin koskemasi tiedostot ja toteuta koko minulle kuuluva työpaketti tuotantotasoisesti, 0 virheellä ja suljetulla Playtest-verifioinnilla."`
>
> **TEAMSYNC-TEHTÄVÄTUNNUKSET (`docs/tasks.json` & `docs/ROADMAP.md`):**
> Koska `M15-01` (*Space Launch Terrace*, `iippana`) on jo mergetty `main`-haaraan, tämän sprintin 3 roolipakettia on rekisteröity tunnuksilla:
> - **DEV 2 (`M15-02`, PR #1):** `feat/m15-dev2-progression-overclock` — `python .agents/skills/team-sync/scripts/team_sync.py claim M15-02`
> - **DEV 1 (`M15-03`, PR #2):** `feat/m15-dev1-altitude-difficulty-streak` — `python .agents/skills/team-sync/scripts/team_sync.py claim M15-03`
> - **DEV 3 (`M15-04`, PR #3):** `feat/m15-dev3-buddy-overclock-ui-monetization` — `python .agents/skills/team-sync/scripts/team_sync.py claim M15-04`
>
> **LIVE-KOORDINAATIOHUOMIO (`M12-18..20`):**
> `M12-18` (Nightmare Hare suuttuu porteittain + `HareCalmGates`-koukku) on jo `main`issa, ja `Tappaja567` työstää parhaillaan `M12-19 + M12-20` (radan pituus `9 000` stud / `1 800` stud porttiväli + biomivaarat Goldin jälkeen `EscapeTrackWorldBuilder.luau`:ssa). **DEV 1 (`M15-03`)** lukee radan pituuden ja porttivälin aina dynaamisesti `GameConfig`ista / `EscapeTrack`-attribuuteista (ei kovakoodattuja `3000`/`600`-lukuja) eikä muokkaa `EscapeTrackWorldBuilder.luau`:ta ennen kuin `Tappaja567` kuittaa `M12-19 + M12-20` valmiiksi (`[DONE]`) Discordissa!

---

## ROOLI, VISIO & EHDOTTOMAT ARKKITEHTUURISÄÄNNÖT

Toimit **Lead Roblox Game Architectina, Principal Economy Designerina ja Senior Luau -koodarina**.
Tavoitteena on nostaa **Speedrun for Pets!** 0 minuutin koukusta 100+ tunnin Top-100 Grossing -tasolle yhden kristallinkirkkaan, koko pelin läpäisevän **Push-Your-Luck**-psykologian ympärille.

### LUKITUT PELISUUNNITTELUPILLARIT (NÄISTÄ EI POIKETA!)
1. **ZERO REBIRTH:** Rebirth-mekaniikka poistetaan kokonaan (pelaajan edistymistä ei koskaan nollata!). Nykyinen `rebirth_pedestal.glb` muutetaan **Overclock Breeder Labiksi**, ja Hautomo #4/#5/#6 siirretään isoiksi Cash-ostoiksi.
2. **NO FEATURE LOCKS & NO TEAM SYNERGIES:** Kaikki pelin ominaisuudet (Active Buddy, Overclock Breeder, Overclock Enchant, kaikki 5 checkpoint-porttia) ovat auki heti 60 sekunnin FTUE:n jälkeen. **Tiimisynergioita (Set Bonuses) EI toteuteta.**
3. **SELKEÄ VOIMAJAKO:**
   - **Player Level (`Lv 1–100`) + Tanssipadi (`Lv 1–12`)** = **Hyppyvoima & Lentokorkeus** (EI keinotekoista korkeuskattoa — lennät niin korkealle kuin voimasi riittää!).
   - **Kengät (`LegUpgradeConfig`, `Lv 1–15`)** = **100 % puhdas Egg Luck** (harvinaisemmat munat, mutaatiot, `Huge` ja `Secret`). Kengät EIVÄT enää anna hyppykorkeutta/impulssia eivätkä koskaan pakoradan juoksunopeutta.
4. **1 HYPPYPADI, 1 RATA — CHECKPOINTIT = VAIKEUSTASO:** Ei erillisiä vaikeustasonappeja (Hardcore/Nightmare pois). Yksi pakorata kiristyy luonnollisesti jokaisen checkpoint-portin jälkeen (`Bronze 1.0x -> Silver 1.5x -> Gold 2.25x & +1 Rarity -> Diamond 3.5x & +1 Rarity -> Mythic 5.0x & +2 Rarity`).
5. **KAKSI OVERCLOCK-UHKAPELIKONETTA:** Tylsä `5x samaa pettiä`-fuusio korvataan **Master Breeder Overclockilla** (`Normal -> Golden -> Rainbow -> Dark Matter -> Cosmic Prismatic`) ja **Overclock Enchant Labilla** (`Tier I -> Tier V MYTHIC`). Molemmissa syötetään polttoainetta (Cash + Kapustochka + lukitsemattomat ylijäämäpetit) nostamaan `%`-mittaria ja painetaan **`OVERCLOCK!`**. Kohdepetti EI koskaan tuhoudu eikä Enchant-taso laske epäonnistuessa — vain polttoaine palaa ja Pity-bonus kasvaa.
6. **HOT STREAK, PvP BOUNTY & ROBUX STREAK RESTORE:** Peräkkäiset Extractionit kasvattavat Streakia (`+15 %` Weight/Mutation-onni & `+20 %` XP per taso, max 5x kerroin). `3+ Streak` sytyttää Bounty-kruunun. Jos häviät streakin, ruudulle tulee 12s **Robux Streak Restore** -tarjous, jonka hinta skaalautuu menetetyn streakin mukaan (5 porras-DevProductia: `29 / 49 / 99 / 199 / 399 R$`).

### EHDOTTOMAT TEKNISET LAATU- JA TIETOTURVASÄÄNNÖT
- **ZERO LAZINESS:** Ei `-- TODO`-kommentteja, ei tyhjiä placeholder-funktioita, ei rikkinäisiä nappeja.
- **ZERO CLIENT TRUST:** Kaikki XP-laskut, Overclock-RNG-rollit, polttoaineen deduplikointi, lukitustarkistukset, Streak Restore -hyvitykset ja Cash-ostot 100 % serverillä.
- **EETTINEN & COMPLIANCE-TURVALLINEN MONETISAATIO:**
  - Ei koskaan juoksunopeutta tai PvP-kuolemattomuutta Robuxilla (0 % P2W radalla).
  - Overclock Breeder & Enchant käyttävät **VAIN ilmaisia pelin sisäisiä resursseja** (Cash, Kapustochka, Dupe Pets) -> 100 % turvallinen Robloxin *Paid Random Items* -säännöille kaikilla alueilla!
  - Robux Streak Restore on 100 % deterministinen (ei satunnaisuutta -> 100 % `PolicyGateService`-yhteensopiva kaikkialla!).
- **60 FPS MOBIILI & HIGHLIGHT-BUDJETTI:** Ei `Instance.new`-kutsuja `Heartbeat`/`RenderStepped`-silmukoissa. Kaikki uudet 3D-efektit (Active Buddy, Dark Matter, Cosmic Prismatic, Lv 99 Crown, Bounty Crown) rakennetaan ilman raakoja `Highlight`-instansseja (tai reititetään `HighlightBudgetManager`in `<= 24` katon läpi).
- **4/4 CI-LAATUPORTTI:** Jokaisen kehittäjän on läpäistävä `./scripts/check.ps1` (tai `.sh`): `selene`, `stylua --check`, `rojo sourcemap`, `luau-lsp analyze` = **0 virhettä**.
- **KIELI & BRÄNDI:** Kaikki pelin sisäinen teksti 100 % englanniksi (säilyttäen `"Patrik"` ja `"Kapustochka"`). Windows PowerShell 5.1:ssä älä käytä `&&`-ketjutusta.

---

## OSA 1: TIIMIN TYÖNJAKO, MERGE-JÄRJESTYS & JÄÄDYTETYT SOPIMUKSET (ZERO CONFLICTS)

### 1.1 Git-haarat & Merge-järjestys
| Rooli | Tehtävä-ID | Git-haara | Vastuualue | Merge-järjestys |
| :--- | :--- | :--- | :--- | :--- |
| **DEV 2** | **`M15-02`** | `feat/m15-dev2-progression-overclock` | Rebirthin poisto + migraatio, Player Level 1–100, Pure-Luck Kengät (15 lv), Tanssipadi (12 lv), Hautomo #4–#6 Cash-ostot, Pet Lv 1–99 + Feeding, Overclock Breeder & Enchant, 4 F2P Masterya | **1. PR (`main`)** |
| **DEV 1** | **`M15-03`** | `feat/m15-dev1-altitude-difficulty-streak` | Rajaton Space Jump -korkeus (Endless Deep Space >2 600m), 5 Checkpointin automaattinen vaikeuskäyrä, Hot Streak & PvP Bounty, 12s Streak Restore -serverilogiikka, Active Buddy Kapustochka-magneetti | **2. PR (`main`)** |
| **DEV 3** | **`M15-04`** | `feat/m15-dev3-buddy-overclock-ui-monetization` | 3D Active Buddy -seuraaja, Dark Matter/Prismatic/Lv99 VFX, `rebirth_pedestal` -> Overclock Breeder Lab, 5 Streak Restore DevProductia + idempotentti `ProcessReceipt`, Overclock/Streak/Level/Mastery UI:t & Analytics | **3. PR (`main`)** |

*Huomio rinnakkaisiin M12-haaroihin:* `iippana`:n `M12-12` (Nightmare Hare / Space Ascent VFX) ja `M15-01` (Space Launch Terrace) sekä `Tappaja567`:n `M12-13..18` ovat jo `main`issa — rakenna niiden päälle. DEV 1 ei muokkaa ParkourEnginen sisäistä liikefysiikkaa eikä Nightmare Haren 3D-mallia, vaan kytkee checkpoint-esteet ja streak-logiikan puhtaasti omiin palveluihinsa.

### 1.2 Tiedosto-omistajuusmatriisi (EHDOTON)
- **DEV 2 (`M15-02`) OMISTAA:**
  - `src/shared/Config/LegUpgradeConfig.luau`
  - `src/shared/Config/SkyBiomeConfig.luau` *(vain Dance Pad -tasot 1–12 & Endless Altitude -bonustiedot)*
  - `src/shared/Config/PlayerLevelConfig.luau` *(uusi)*
  - `src/shared/Config/OverclockConfig.luau` *(uusi — kattaa sekä Breederin että Enchantin)*
  - `src/shared/Config/MasteryConfig.luau` *(uusi)*
  - `src/server/Services/PlotAndEconomyService.luau`
  - `src/server/Services/PlayerLevelService.luau` *(uusi)*
  - `src/server/Services/PetLevelService.luau` *(uusi)*
  - `src/server/Services/OverclockBreederService.luau` *(uusi — korvaa `PetFuseService.luau`:n)*
  - `src/server/Services/PetFuseService.luau` *(deprekoi/ohjaa siististi `OverclockBreederService`en)*
  - `src/server/Services/PetEnchantService.luau` *(päivitetään Overclock Tier I–V + Slot 2 -tuelle)*
  - `src/server/Services/MasteryService.luau` *(uusi)*
  - `src/server/Services/RebirthService.luau` *(siisti deprekaatio + legacy-migraatio)*
- **DEV 1 (`M15-03`) OMISTAA:**
  - `src/server/Services/BounceAndEggService.luau`
  - `src/server/Services/ExtractionService.luau`
  - `src/server/Services/CombatAndStealService.luau`
  - `src/server/Services/HotStreakService.luau` *(uusi)*
  - Radan segmenttikohtainen este-eskalaatio (yhteensopiva `M12-18..20`:n kanssa) & Kapustochka-keräyslogiikka radalla.
- **DEV 3 (`M15-04`) OMISTAA:**
  - `src/shared/Config/DevProductConfig.luau`
  - `src/server/Services/DevProductService.luau`
  - `src/server/Services/LobbyPlazaUpgradeService.luau` & `LobbyStationsService.luau`
  - `src/server/Services/LobbyLeaderboardService.luau`
  - `src/server/Services/AnalyticsTelemetryService.luau`
  - `src/client/Controllers/ActiveBuddyController.luau` *(uusi — huom: Client autoloader käyttää `.luau`-päätettä `src/client/Controllers/`-kansiossa!)*
  - `src/client/Controllers/BountyVisualController.luau` *(uusi)*
  - `PetVisualBuilder` (Dark Matter / Cosmic Prismatic / Lv 99 Crown -VFX)
  - Kaikki uudet & päivitetyt client-UI:t (`src/client/UI/`): `OverclockBreederUI`, `OverclockEnchantUI`, `StreakRestorePopupUI`, `PlayerLevelHudUI`, `MasteryUI`, `PetCardUI`-päivitykset, Rebirth-nappien poisto.
- **JAETUT YTIMET (`PupupomppuTypes.luau`, `GameConfig.luau`, `Remotes.luau`, `init.server.luau`):**
  - Lisää uudet rivit VAIN omaan merkittyyn lohkoosi (`-- [M15 DEV 1]`, `-- [M15 DEV 2]`, `-- [M15 DEV 3]`) tiedoston loppuun.

### 1.3 Jäädytetty DataStore-, Tyyppi- & Signaalisopimus (KAIKKI 3 DEVIÄ NOUDATTAVAT TÄSMÄLLEEN)

```luau
-- 1. Päivitetty PetInstance (100 % taaksepäin yhteensopiva vanhojen tallennusten kanssa!)
export type PetEvolutionTier = "Normal" | "Golden" | "Rainbow" | "DarkMatter" | "CosmicPrismatic"

export type PetEnchantEntry = {
	TraitId: string,        -- "MagnetCash" | "LuckyAura" | "FastHatch" | "HeatExtender" | "HeavyWeight"
	Tier: number,           -- 1 .. 5 (I .. V MYTHIC)
	OverclockPity: number,  -- 0.0 .. 0.60 (kertyy +0.10 per epäonnistuminen, nollautuu onnistuessa)
}

export type PetInstance = {
	Id: string,
	Name: string,
	Rarity: string,
	BaseCashPerSec: number,
	GateMultiplier: number,            -- 1.0x .. 5.0x (Bronze..Mythic)
	EvolutionTier: PetEvolutionTier?,  -- nil -> migroidaan vanhasta FuseTier:stä (0=Normal, 1=Golden, 2=Rainbow)
	FuseTier: number?,                 -- legacy-kenttä, pidetään synkassa (0..4)
	OverclockPity: number?,            -- 0.0 .. 0.60 (Breeder Pity, oletus 0)
	WeightKg: number,                  -- 1.0 .. 115.0 (kasvaa Golden Kapustochkalla & Lv 99 +15%)
	Mutation: string?,                 -- nil | "Radioactive" | "PhonkOvercharged" | "VoidTouched" | "KapustochkaBlessed"
	IsHuge: boolean?,
	IsSecret: boolean?,
	Level: number?,                    -- 1 .. 99 (oletus 1)
	XP: number?,                       -- oletus 0
	Trait: string?,                    -- legacy slot 1 -> migroidaan automaattisesti Enchants[1]:een
	Enchants: { PetEnchantEntry }?,    -- [1] aina auki, [2] aukeaa kun Level >= 50
	Locked: boolean?,                  -- estää syöttämisen polttoaineeksi/XP:ksi
}

-- 2. Uudet PlayerProfile-kentät (turvalliset oletusarvot migraatiossa!)
-- [DEV 2] PlayerLevel: number (1..100, default 1)
-- [DEV 2] PlayerXP: number (default 0)
-- [DEV 2] UnlockedIncubators: number (3..6, default 3 — säilytetään jos vanhalla pelaajalla oli Rebirthistä >3!)
-- [DEV 2] LegacyRebirthMigrated: boolean (estää tuplahyvityksen)
-- [DEV 2] KapustochkaNormal: number (inventaariossa oleva normaali salaatti polttoaineeksi/XP:ksi)
-- [DEV 2] KapustochkaGolden: number (kultainen salaatti polttoaineeksi/XP:ksi)
-- [DEV 2] Masteries: { SkyJumper: { Level: number, XP: number }, EscapeArtist: { Level: number, XP: number }, EggThief: { Level: number, XP: number }, MasterBreeder: { Level: number, XP: number } }
-- [DEV 1] CurrentStreak: number (default 0)
-- [DEV 1] BestStreak: number (default 0)
-- [DEV 3] ActiveBuddyPetId: string? (nil tai omistetun petin Id)

-- 3. Jäädytetyt GameEventBus-aiheet
-- "PlayerLevelUp"       -> (player, newLevel, jumpPowerBonus)            [DEV 2 ampuu]
-- "PetLevelUp"          -> (player, petId, newLevel, unlockedSlot2)      [DEV 2 ampuu]
-- "OverclockResolved"   -> (player, machineType: "Breeder"|"Enchant", petId, success: boolean, isCritical: boolean, newTier: string|number) [DEV 2 ampuu]
-- "StreakUpdated"       -> (player, newStreak, isBounty: boolean)        [DEV 1 ampuu]
-- "StreakLost"          -> (player, lostStreak, restoreTierKey, priceRobux, expiresAt) [DEV 1 ampuu]
-- "StreakRestored"      -> (player, restoredStreak)                      [DEV 1 ampuu]
-- "BountyClaimed"       -> (thief, victim, lostStreak, cashReward, xpReward) [DEV 1 ampuu]
-- "ActiveBuddyChanged"  -> (player, petInstanceOrNil)                    [DEV 3 ampuu]
-- "KapustochkaCollected"-> (player, isGolden: boolean, amount: number)   [DEV 1 ampuu -> DEV 2 lisää saldoon]
-- "PerfectLaunch"       -> (player, altitudeY: number)                   [DEV 1 ampuu -> DEV 2 antaa SkyJumper Mastery XP]
-- "DanceOverdriveHit"   -> (player, comboCount: number)                  [DEV 2/olemassa oleva -> PlayerXP + SkyJumper XP]

-- 4. Jäädytetyt Remotes-nimet (src/shared/Net/Remotes.luau)
-- [DEV 2] "BuyIncubatorSlot", "FeedPetXP", "OverclockBreed", "RollPetEnchant", "OverclockEnchant", "RequestProgressionSnapshot"
-- [DEV 1] "StreakRestoreOfferEvent", "RequestStreakRestorePrompt", "DismissStreakRestore"
-- [DEV 3] "SetActiveBuddy", "ActiveBuddySyncEvent", "BountyStateSyncEvent"
```

---

## OSA 2: DEV 2 (`M15-02`) — PROGRESSION CORE, NO-REBIRTH ECONOMY, PURE-LUCK SHOES, PET LV 1–99, OVERCLOCK MACHINES & MASTERIES
### Haara: `git checkout -b feat/m15-dev2-progression-overclock` (PR #1 -> `main`)

**AUDITOI ENSIN:** Lue `PlotAndEconomyService.luau`, `LegUpgradeConfig.luau`, `SkyBiomeConfig.luau`, `RebirthService.luau`, `PetFuseService.luau`, `PetEnchantService.luau`, `EggConfig.luau` ja `GameEventBus.luau`.

### Tehtävä 2.1: Rebirthin siisti poisto & Legacy-migraatio (0 % datan menetystä)
1. **Deprekoi `RebirthService.luau`:** Estä kaikki uudet Rebirth-kutsut (palauta siisti virhe `"Rebirth has been replaced by Endless Leveling & Overclocking!"`). Älä poista tiedostoa rikkoen vanhoja `require`-viittauksia ennen kuin kaikki kutsut on siivottu.
2. **Automaattinen DataStore-migraatio (`PlotAndEconomyService.luau`):**
   - Jos ladatulla vanhalla profiililla on `Rebirths > 0` eikä `LegacyRebirthMigrated == true`:
     - Säilytä jo avatut hautomot: `UnlockedIncubators = math.max(3, math.min(6, 3 + (Rebirths >= 5 and 3 or Rebirths >= 3 and 2 or 1)))`.
     - Anna kertaluonteinen hyvitys: `PlayerLevel = math.min(100, 1 + Rebirths * 5)` ja `+50_000 * Rebirths` Cashia, aseta `LegacyRebirthMigrated = true`.
   - Korvaa `leaderstats`-sarake `Rebirths` sarakkeella **`Level`** (näyttää `PlayerLevel`).
3. **Hautomo #4, #5 ja #6 Cash-ostoiksi (`BuyIncubatorSlot` Remote):**
   - Slot 1–3: ilmaisia (oletus).
   - Slot 4: **`$150,000`** | Slot 5: **`$3,500,000`** | Slot 6: **`$50,000,000`**.
   - Päivitä tontin visuaalinen taso (`PlotTier`) automaattisesti `PlayerLevel`in mukaan (`Lv 1–9: Meadow`, `Lv 10–24: StoneRanch`, `Lv 25–49: GoldenFence`, `Lv 50+: PatrikMansion`) — näin kaikki tonttiteemat säilyvät käytössä ilman Rebirthiä!

### Tehtävä 2.2: Player Level (`Lv 1–100`), Pure-Luck Kengät (15 tasoa) & Tanssipadi (12 tasoa)
1. **`PlayerLevelConfig.luau` & `PlayerLevelService.luau`:**
   - Tasot `1 -> 100`. Kaikki pelin ominaisuudet ovat auki heti FTUE:n jälkeen (ei tasolukkoja!).
   - XP-kaava tasolle `L -> L+1`: `math.floor(120 * (L ^ 1.55))` (nopea koukku `Lv 1–10` ensimmäisessä 15 min, pitkä kiipeäminen `Lv 65–100` 25–100h+).
   - XP-lähteet `GameEventBus`in kautta: `HeistExtracted` (`60 * GateTier` * StreakBonus), `EggStolen` (`90`, Clutch `180`), `PetHatched` (`35`), `DanceOverdriveHit` (`20`), `KapustochkaCollected` (`10` / Golden `50`), Daily Quest (`150`).
   - **Suora vaikutus hyppykorkeuteen:** Tarjoa julkinen funktio `GetLevelJumpBonus(player) -> { AltitudeFlatBonus: number, JumpPowerMultiplier: number }`:
     - Esim. `AltitudeFlatBonus = (Level - 1) * 42` studia + `JumpPowerMultiplier = 1 + (Level - 1) * 0.045` (`Lv 100` = `+4 158m` pohjakorkeus ja `5.45x` Jump Power -kerroin -> lennät rajattomaan syväavaruuteen!).
2. **`LegUpgradeConfig.luau` — 100 % PURE EGG LUCK (15 tasoa, 0 min -> 100+ h):**
   - **Poista kengistä kaikki `AltitudeBonus` ja `BounceImpulse` -bonukset** (tai aseta vakioksi `0` / perusarvoksi, jottei vanha koodi kaadu). Kengät määräävät nyt VAIN **`EggLuckMultiplier`** (`Huge`/`Secret`/Mutation/Rarity-onni).
   - 15 eksponentiaalista tasoa (`$0` -> `$50B`), esim.:
     - Early (`0–15m`): Lv 1 Starter Paws (`$0`, `1.00x`), Lv 2 Clover Steps (`$400`, `1.20x`), Lv 3 Emerald Boots (`$2,000`, `1.45x`)
     - Mid (`15m–3h`): Lv 4 Volt Runners (`$10,000`, `1.75x`), Lv 5 Sigma Sneakers (`$45,000`, `2.15x`), Lv 6 Solar Loafers (`$120,000`, `2.60x`), Lv 7 Creator High-Tops (`$250,000`, `3.15x`)
     - Late (`3–25h`): Lv 8 Nebula Greaves (`$1.5M`, `3.85x`), Lv 9 Void Striders (`$9M`, `4.70x`), Lv 10 Prismatic Kickers (`$35M`, `5.75x`), Lv 11 Kapustochka Jordans (`$120M`, `7.00x`)
     - Endgame (`25–100h+`): Lv 12 Astral Sabatons (`$800M`, `8.60x`), Lv 13 Quantum Paws (`$4.5B`, `10.5x`), Lv 14 Multiverse Treads (`$18B`, `13.0x`), Lv 15 Godlike Patrik Drip (`$50B`, `16.0x`).
3. **Tanssipadi (`SkyBiomeConfig.luau`) — 12 tasoa (`$0` -> `$25B`):**
   - Laajenna nykyiset 6 tanssipaditasoa 12 tasoon (`Lv 1: $0 / 1.0x` -> `Lv 6: $150k / 14x` -> `Lv 9: $60M / 90x` -> `Lv 12: $25B / 600x`), jotka kiihdyttävät sekä Jump Power -treeniä että `DanceOverdrive`-tason XP-kertymää.

### Tehtävä 2.3: Pet Leveling (`Lv 1–99`), Kapustochka- & Dupe-syöttö (`PetLevelService.luau`)
1. **Kaava & Virstanpylväät:**
   - Jokainen taso (`Lv 1 -> Lv 99`) antaa **`+2.5 % Cash/s`** (`LevelMultiplier = 1 + (Level - 1) * 0.025`; `Lv 99 = 3.45x`).
   - `Lv 25`: Petin nimi saa tähden (`★`).
   - `Lv 50`: **Avaa 2. Enchant-slotin** (`Enchants[2]`).
   - `Lv 99 (MAXED)`: Antaa kertaluonteisen **`+15 % WeightKg`**-kasvun (tallennetaan lipulla ettei kertaudu) ja aktivoi `Ascended Crown` -merkinnän.
   - XP-kaava petille (`Lv P -> P+1`): `math.floor(40 * (P ^ 1.48))`.
2. **XP-lähteet:**
   - Passiivinen XP niityllä (`+2 XP / 30 s` varustetuille peteille).
   - **Active Buddy 5x Bonus:** Aina kun pelaaja suorittaa Extractionin, ryöstön tai Overdriven, Active Buddy saa **5x XP** verrattuna muihin varustettuihin petteihin.
   - **Syöttö (`FeedPetXP` Remote):**
     - `KapustochkaNormal`: `+60 Pet XP` / kpl.
     - `KapustochkaGolden`: `+400 Pet XP` + `+1 % WeightKg` (katto `115.0 kg` / kpl).
     - `DupePets`: Pelaaja voi lähettää listan omien **lukitsemattomien, ei-varustettujen, ei-ActiveBuddy**-pettien ID:istä. Serveri deduplikoi listan, estää kohdepetin syöttämisen itselleen, tarkistaa jokaisen omistajuuden ja muuttaa ne XP:ksi harvinaisuuden mukaan (`Common: 80 XP` -> `Cosmic: 4,500 XP`).
3. **Kokonais-Cash/s-kaava (`PlotAndEconomyService.luau`):**
   - `PetCashPerSec = BaseOrHugeDynamic * GateMult * EvolutionMult * WeightMult * MutationMult * LevelMult`
   - Varmista: **EI tiimisynergia-bonuksia** missään laskennassa!
   - Lisää turvallinen isojen lukujen lyhennysformaatti (`$1.25K`, `$4.80M`, `$12.4B`, `$3.20T`, `$1.50Qa`).

### Tehtävä 2.4: Master Breeder Overclock (`OverclockBreederService.luau` + `OverclockConfig.luau`)
Korvaa tylsän 5x-fuusion (`PetFuseService.luau`) koukuttavalla uhkapelikoneella:
1. **5 Evoluutiotasoa:**
   - `Normal` (`1.0x`) -> `Golden` (`2.5x`) -> `Rainbow` (`5.0x`) -> `DarkMatter` (`10.0x`) -> `CosmicPrismatic` (`20.0x` + serverikuulutus!).
2. **Polttoaine & Prosenttimittari (`10 % – 100 %`):**
   - Pelaaja valitsee 1 kohdepetin ja lisää vapaavalintaisen määrän polttoainetta: **Cashia**, **Kapustochka-salaatteja** ja **lukitsemattomia, ei-varustettuja ylijäämäpettejä**.
   - Jokaisella evoluutioportaalla on oma `RequiredFuelPoints`-tavoitteensa (skaalautuu petin harvinaisuuden ja kohdetason mukaan, esim. `Golden` helppo jo 10 min kohdalla, `CosmicPrismatic` vaatii kymmeniä miljoonia + satoja pettejä/salaatteja).
   - Laskettava todennäköisyys: `Chance = math.clamp(BaseFloor(0.10) + (TotalFuelPoints / RequiredFuelPoints) * 0.90 + Pet.OverclockPity, 0.10, 1.00)`.
   - **Master Breeder Mastery -vaikutus:** Pienentää `RequiredFuelPoints`-vaatimusta jopa `-30 %`, nostaa epäonnistumisen Pity-kertymän `+8 % -> +15 %` ja antaa `5 %` **CRITICAL OVERCLOCK** -mahdollisuuden (onnistuessa `+10 % WeightKg` tai jos alle `DarkMatter`, 25 % mahis hypätä +1 lisäporras!).
3. **Zero Rage-Quit & Anti-Exploit (`OverclockBreed` Remote):**
   - Serveri validoi atomisesti: kohdepetti omistettu eikä jo `CosmicPrismatic`; polttoaine-ID:t uniikkeja, eivät sisällä kohdepettiä, eivät ole `Locked`, eivät ole `Equipped` tai `ActiveBuddy`; Cash ja Kapustochka riittävät; rate-limit `1.5 s`.
   - Polttoaine vähennetään ensin. Sitten serveri heittää `math.random()`.
   - **ONNISTUMINEN:** Evoluutiotaso +1, `Pet.OverclockPity = 0`, anna `MasterBreeder` Mastery XP + `PlayerXP`, ammu `GameEventBus:Fire("OverclockResolved", ...)`.
   - **EPÄONNISTUMINEN:** **Kohdepetti EI TUHOUDU!** `Pet.OverclockPity = math.min(0.60, (Pet.OverclockPity or 0) + pityStep)`. Tallenna Pity DataStoreen, anna pieni lohtu-Mastery XP ja ammu `OverclockResolved(..., false, ...)`.

### Tehtävä 2.5: Overclock Enchant Lab (`PetEnchantService.luau`)
Päivitä kaikki 5 Traittia (`MagnetCash`, `LuckyAura`, `FastHatch`, `HeatExtender`, `HeavyWeight`) **5-tasoisiksi (`Tier I -> Tier V MYTHIC`)**:
1. **Slottilogiikka:**
   - Slot 1 aina auki. Slot 2 aukeaa automaattisesti kun `Pet.Level >= 50`.
   - Samaa Traittia ei voi olla kahdesti samalla petillä (Slot 1 ~= Slot 2).
2. **Vaihe 1 — `RollPetEnchant(petId, slotIndex)`:** Halpa Cash-rolli (skaalautuu harvinaisuuden mukaan) asettaa/vaihtaa satunnaisen Traitin tasolle `Tier I`.
3. **Vaihe 2 — `OverclockEnchant(petId, slotIndex, fuelPayload)`:**
   - Täsmälleen sama Push-Your-Luck -polttoainejärjestelmä (Cash + Kapustochka + lukitsemattomat ylijäämäpetit) kuin Breederissä nostamaan `Tier I -> II -> III -> IV -> V MYTHIC`!
   - Esimerkkiskaala (`LuckyAura`): `I: +8 %`, `II: +14 %`, `III: +22 %`, `IV: +32 %`, `V: +45 %` (koko tontin yhteiskatto esim. `+150 %`, ei riko taloutta). Skaalaa vastaavasti `MagnetCash`, `FastHatch`, `HeatExtender` ja `HeavyWeight`.
   - **EPÄONNISTUMINEN:** **Enchant-taso EI KOSKAAN laske!** Vain polttoaine palaa ja `slot.OverclockPity = math.min(0.60, slot.OverclockPity + 0.10)`.

### Tehtävä 2.6: 4 F2P-Mastery-taitopuuta (`MasteryConfig.luau` + `MasteryService.luau`)
Kevyt, puhdas `Lv 1–50` -seurantapalvelu, joka kuuntelee `GameEventBus`ia (0 % P2W):
1. **`SkyJumper`** (`PerfectLaunch`, `DanceOverdriveHit`): Lv 10 `+15 %` Perfect-ikkuna | Lv 25 `+20 %` Jump Apex | Lv 50 `+10 %` mahis `+1 Egg Rarity` -hyppyyn taivaalla.
2. **`EscapeArtist`** (`HeistExtracted`): Lv 10 Flow-kesto `2.6s -> 3.4s` | Lv 25 `+25 %` 2x Heat-kesto | Lv 50 `+15 %` Extractions-XP.
3. **`EggThief`** (`EggStolen`, `BountyClaimed`): Lv 10 Intercept-CD `6.0s -> 4.5s` | Lv 25 `+50 %` Bounty Cash | Lv 50 `"Clutch Thief"` -titteli + `+20 %` PvP XP.
4. **`MasterBreeder`** (`PetHatched`, `OverclockResolved`): Lv 10 `-15 %` hautomisaika | Lv 25 `+25 %` Giant/Titanic-painomahis & `-15 %` Overclock-polttoaine | Lv 50 `Pity +15 %` & `5 % Critical Overclock`.

---

## OSA 3: DEV 1 (`M15-03`) — ENDLESS ALTITUDE, PROGRESSIVE CHECKPOINT DIFFICULTY, HOT STREAK, PvP BOUNTY & STREAK RESTORE
### Haara: `git checkout -b feat/m15-dev1-altitude-difficulty-streak` (PR #2 -> `main`)

**AUDITOI ENSIN:** Lue `BounceAndEggService.luau`, `ExtractionService.luau`, `CombatAndStealService.luau`, `ThreatDirectorService.luau`, radan generaattori ja `GameConfig.luau`.

### Tehtävä 3.1: Rajaton Space Jump -korkeus & Endless Deep Space (`BounceAndEggService.luau`)
1. **Poista `Y = 2600` -korkeuskatto:**
   - Laske huippukorkeus `PlayerLevelService:GetLevelJumpBonus(player)` + `JumpPower` + `TimingMult` (`PERFECT 1.35x`) + `SkyJumper` Mastery -kertoimen avulla. **Älä käytä kenkien `AltitudeBonus`-kenttää** — kengät syöttävät nyt pelkän `EggLuckMultiplier`:n munan harvinaisuus-, `Huge`/`Secret`- ja mutaatiolaskentaan!
   - **Kriittinen pelattavuus-edge-case (Lentoaika!):** Vaikka `ApexY` nousee `Lv 100`:lla lukemiin `5 000m – 10 000m+`, pidä rakettilennon oikea kesto napakkana logaritmisella kaavalla (**`2.6 s – 6.2 s` max**), jottei loppupelin pelaaja joudu tuijottamaan 30 sekunnin nousua!
2. **Endless Deep Space -palkinnot (`ApexY > 2600`):**
   - Jokainen täysi `+500m` ylitys `2 600m`:n jälkeen (`extraTiers = math.floor((ApexY - 2600) / 500)`) myöntää Cosmic-munaan:
     - **`+25 %`** Bonus WeightKg -kerroin (helpottaa Giant/TITANIC-saantia, turvakatto esim. `+300 %`).
     - **`+20 %`** Huge/Secret -todennäköisyyskerroin (turvakatto esim. `4.0x`).
   - Tallenna todellinen rajaton `ApexY` `BestJumpAltitude`-kenttään -> päivittää suoraan keskusaukion **TOP ALTITUDE** -3D-patsaan!
   - Ammu `GameEventBus:Fire("PerfectLaunch", player, ApexY)` kun ajoitus oli `PERFECT`.

### Tehtävä 3.2: 1 Hyppypadi, 1 Rata — Checkpointien Automaattinen Vaikeuskäyrä
Varmista, ettei Space Jump Padilla ole mitään vaikeustasonappia. Sen sijaan itse **pakoradan 5 segmenttiä** (dynaaminen `GateIntervalStuds` `GameConfig`ista, yhteensopiva `M12-18` Hare Ragen ja `M12-19/20` radan pituuden kanssa!) kiristyvät asteittain niin, että Gold/Diamond/Mythic-portit tuntuvat aidosti ansaituilta:
- **Segmentti 1 (Bronze `1.0x`):** Leveä, armollinen pääkaista (`1.00x` vauhti), yksinkertaiset hyppy/liukuesteet -> 100 % uusista pelaajista selviää maaliin.
- **Segmentti 2 (Silver `1.5x`):** `1.10x` vauhti, liikkuvat laser-liukuportit (`SlideGate` oskilloivalla rytmillä) ja ensimmäiset sivuvalinnat.
- **Segmentti 3 (Gold `2.25x`, `+1 Rarity`):** `1.22x` vauhti, tiheämmät Vault + Slide -yhdistelmät, kapeammat vaihtolinjat ja vaarallisempien sivukaistojen bonus-Kapustochkat.
- **Segmentti 4 (Diamond `3.5x`, `+1 Rarity`):** `1.34x` vauhti, sykkivät ympäristöansat (esim. varoitusalue + rytminen laava/sähköpulssi, helppo lukea 0.8s ennakolla) ja kapeammat linjat.
- **Segmentti 5 (Mythic `5.0x`, `+2 Rarity`):** `1.46x` vauhti (katto `98 stud/s`), täysi adrenaliiniputki, maksimitiheys esteissä ja maksimaalinen AI/PvP-paine.
- **Turvasääntö:** Pääkaistan on pysyttävä 100 % läpäistävissä mobiililla ilman mahdottomia RNG-esteitä, eikä segmenttien väliin saa syntyä sauma- tai fysiikkabugeja (yhteensopiva `M12-13..20`:n kanssa).

### Tehtävä 3.3: Hot Streak, PvP Bounty & 12s Robux Streak Restore (`HotStreakService.luau`)
1. **Streak-kasvu (`ExtractionService.luau` -> `HotStreakService.luau`):**
   - Jokainen onnistunut Extraction (FTUE:n jälkeen): `CurrentStreak += 1`, päivitä `BestStreak`.
   - Aktiivinen bonus (`effectiveStacks = math.min(CurrentStreak, 5)`):
     - **`+15 %` Weight/Mutation Luck** per pino (max `+75 %`).
     - **`+20 %` Player & Pet XP** per pino (max `+100 %`).
   - Ammu `GameEventBus:Fire("StreakUpdated", player, CurrentStreak, CurrentStreak >= 3)`.
2. **PvP Bounty (`CurrentStreak >= 3`):**
   - Pelaajalle asetetaan `Player:SetAttribute("IsBounty", true)` ja `Player:SetAttribute("CurrentStreak", N)`.
   - Kun toinen pelaaja ryöstää Bounty-kantajan munan (`CombatAndStealService.luau`):
     - Varas saa **2x PvP XP** + välittömän Cash-palkkion (`math.max(1500, victimBestCashPerSec * 15 * math.min(lostStreak, 10))`, järkevällä yläkatolla anti-boosting-suojaa varten + 60s sama-uhri-cooldown, jottei kavereiden kesken voi farmata loputonta Bounty-rahaa!).
     - Ammu `GameEventBus:Fire("BountyClaimed", thief, victim, lostStreak, cashReward, xpReward)`.
3. **Streak-menetys & 12 sekunnin Robux Streak Restore (Kriittinen tulonlähde!):**
   - Kun pelaajalla oli `CurrentStreak >= 2` ja hän menettää sen (muna ryöstetään, Nightmare Hare nappaa hänet, kuolema tai void-putoaminen non-FTUE:ssa):
     - Nollaa `CurrentStreak = 0`, mutta tallenna serverin muistiin `PendingLostStreak[userId]`:
       - `LostStreak = oldStreak`
       - `TierKey` & `PriceRobux` seuraavan taulukon mukaan:
         - Streak `2–3` -> `"StreakRestore_T1"` (`29 R$`)
         - Streak `4–6` -> `"StreakRestore_T2"` (`49 R$`)
         - Streak `7–10` -> `"StreakRestore_T3"` (`99 R$`)
         - Streak `11–19` -> `"StreakRestore_T4"` (`199 R$`)
         - Streak `20+` -> `"StreakRestore_T5"` (`399 R$`)
       - `OfferExpiresAt = os.clock() + 12.5` (UI:n klikkausikkuna)
       - `ReceiptGraceUntil = os.clock() + 75.0` *(ELINTÄRKEÄ EDGE-CASE-SUOJA: Jos pelaaja klikkaa ostoa ajassa 11.5s ja Robloxin maksuikkuna kestää 10s, `ProcessReceipt` hyväksyy ja palauttaa streakin silti puhtaasti 75s armoajan sisällä!)*
     - Lähetä `StreakRestoreOfferEvent` vain kyseiselle pelaajalle (`LostStreak`, `TierKey`, `PriceRobux`, `Duration = 12`).
   - Tarjoa julkinen metodi `HotStreakService:RestoreStreakFromReceipt(player, expectedTierKey) -> boolean`:
     - Palauttaa `CurrentStreak = math.max(CurrentStreak, pending.LostStreak)`, tyhjentää `PendingLostStreak`, synkkaa attribuutit ja ampuu `GameEventBus:Fire("StreakRestored", player, restoredStreak)`.
     - Jos pelaaja ehti jo luoda uuden korkeamman streakin tai armoaika umpeutui virhetilanteessa, hyvitä varmuudeksi `15 min 2x Luck + Cash` jotta pelaaja ei koskaan menetä maksamiaan Robuxeja!

### Tehtävä 3.4: Active Buddy Kapustochka-magneetti & Salaattisaldo
- Kun pelaaja juoksee pakoradalla ja hänellä on `ActiveBuddyPetId ~= nil` (luetaan attribuutista `ActiveBuddyPetId`), kasvata serverin hyväksymää radan `Kapustochka`- ja `Golden Lettuce` -poimintasädettä (`6 stud -> 18 stud`) ja ammu `GameEventBus:Fire("KapustochkaCollected", player, isGolden, 1)` jotta salaatit kertyvät DEV 2:n polttoaine-/XP-saldoon. **Ei koskaan juoksunopeusbonusta!**

---

## OSA 4: DEV 3 (`M15-04`) — 3D ACTIVE BUDDY, OVERCLOCK/STREAK/LEVEL UI:t, STREAK RESTORE DEVPRODUCTS & LAB-REPURPOSE
### Haara: `git checkout -b feat/m15-dev3-buddy-overclock-ui-monetization` (PR #3 -> `main`)

**AUDITOI ENSIN:** Lue `DevProductConfig.luau`, `DevProductService.luau`, `LobbyStationsService.luau`, `LobbyPlazaUpgradeService.luau`, `PetVisualBuilder`, `CartoonUiTheme`, `HighlightBudgetManager` ja `AnalyticsTelemetryService.luau`.

### Tehtävä 4.1: 3D Active Buddy -seuraaja (`ActiveBuddyController.luau` + Server-synkka)
1. **Server-endpoint (`SetActiveBuddy` Remote):** Validoi että pelaaja omistaa `petId`:n (tai `nil` poistamiseen), tallenna `ActiveBuddyPetId` profiiliin + aseta `Player:SetAttribute("ActiveBuddyPetId", petId)` ja `ActiveBuddySyncEvent` muille clienteille (jotta KOKO serveri näkee sinun 3.5x `Huge` / `CosmicPrismatic` -kaverisi lentämässä olkapäälläsi!).
2. **Client-renderöijä (`ActiveBuddyController.luau`, 60 FPS Mobile):**
   - Rakentaa Buddy-mallin `PetVisualBuilder`illa (käyttäen oikeaa skaalaa, pienennettynä hieman tarvittaessa ettei 3.5x `Huge` peitä koko omaa kameraa — esim. 1.75x maksimi olkapäällä, täysi 3.5x niityllä!).
   - **Zero Physics:** Kaikille osille `Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`, `CastShadow = false`.
   - Pehmeä jousi-`CFrame:Lerp` olkapään oikealle takaviistoon (`HumanoidRootPart.CFrame * CFrame.new(3.2, 2.2 + math.sin(t * 4) * 0.45, 2.4)`), toimii saumattomasti Lobbyssa, Space Jumpissa ja pakoradalla.
   - Siivoa malli heti `PlayerRemoving` / `CharacterRemoving` / vaihdon yhteydessä (0 muistivuotoa).

### Tehtävä 4.2: Evolution-, Lv 99 Crown- & Bounty-VFX (NO HIGHLIGHT OVERFLOW!)
1. **Päivitä `PetVisualBuilder`:**
   - `DarkMatter` (`10x`): syvä musta-violetti materiaali/sävy + tumma plasma-`ParticleEmitter` (matala `Rate = 12` mobiilille).
   - `CosmicPrismatic` (`20x`): dynaamisesti vaihtuva prisman sävy + leijuvat kulta-syaani-sirpaleet (`Rate = 16`).
   - `Level >= 99`: pieni kultainen 3D-kruunu (tai kevyt `BillboardGui`/mesh) petin pään ylle.
   - **Sääntö:** ÄLÄ lisää uusia raakoja `Highlight`-instansseja — käytä `HighlightBudgetManager`ia (`<= 24`).
2. **`BountyVisualController.luau`:**
   - Kuuntelee `IsBounty`-attribuuttia. Kun pelaajalla on `3+ Streak`, näytä pään yläpuolella liekehtivä kultainen **`🔥 BOUNTY (xN)`** -kruunumerkki (stud-skaalattu `BillboardGui`, `MaxDistance = 120`) — houkuttelee jahtaajat kimppuun!

### Tehtävä 4.3: `rebirth_pedestal.glb` -> OVERCLOCK BREEDER LAB & Rebirth-UI:n poisto
1. **`LobbyStationsService.luau` / `LobbyPlazaUpgradeService.luau`:**
   - Poista Rebirth-toiminnallisuus keskusaukiolta ja sivupalkin UI:sta.
   - Kytke olemassa oleva `rebirth_pedestal.glb` (ja sen proseduraalinen fallback) suoraan **OVERCLOCK BREEDER LAB** -asemaksi!
   - Päivitä kyltti M13-standardin mukaiseksi (`AlwaysOnTop = false`, stud-skaalattu, `MaxDistance = 75`): **`⚡ OVERCLOCK BREEDER`** / `Evolve Pets up to 20x!`.
   - Varmista että **OVERCLOCK ENCHANT LAB** (`enchant_machine.glb`) on selkeästi merkitty: **`✨ ENCHANT OVERCLOCK`** / `Upgrade Traits to Tier V!`.

### Tehtävä 4.4: 5 Porras-DevProductia Streak Restoreen (`DevProductConfig` + `DevProductService`)
1. Lisää `DevProductConfig.luau`:hun 5 determinististä tuotetta (ID `0` placeholder + Studio-testitila `RunService:IsStudio()`):
   - `StreakRestore_T1` (29 R$ — Restore Streak 2–3)
   - `StreakRestore_T2` (49 R$ — Restore Streak 4–6)
   - `StreakRestore_T3` (99 R$ — Restore Streak 7–10)
   - `StreakRestore_T4` (199 R$ — Restore Streak 11–19)
   - `StreakRestore_T5` (399 R$ — Restore Streak 20+)
2. Kytke `DevProductService.luau`:n idempotenttiin `ProcessReceipt`iin:
   - Kutsu `HotStreakService:RestoreStreakFromReceipt(player, productKey)` saman `ProcessedReceipts`-transaktion sisällä.
   - Ei `PolicyGateService`-estoa (0 % RNG -> sallittu myös UK/NL/BE/AU!).

### Tehtävä 4.5: Top-100 Cartoon UI:t (`CartoonUiTheme` + `UIScale` + `CoreUISafeInsets`)
Rakenna yhtenäiset, mobiiliystävälliset (napit ≥ `52x52 px`) UI:t:
1. **`OverclockBreederUI` & `OverclockEnchantUI`:**
   - Kohdepetin esikatselu (`Normal -> Golden` / `Tier II -> Tier III`) + näkyvä **`PITY: +16%`** -badge + takuulupaus **`"TARGET PET NEVER BREAKS!"`**.
   - Helppo polttoainevalitsin: pikavalinta **`[Select Unlocked Dupes]`**, `+ Kapustochka` -napit, Cash-liukusäädin.
   - Suuri dynaaminen prosenttipalkki (`10% -> 100%`) joka vaihtaa väriä punaisesta -> keltaiseen -> smaragdinvihreään.
   - Iso **`⚡ OVERCLOCK!`** -nappi -> 2.5 sekunnin jännitysanimaatio (kortin tärinä, sykkivä kehys, nouseva ääni) -> räjähtävä **SUCCESS / CRITICAL OVERCLOCK!** tai tyylikäs **SAFE FAIL (+PITY!)** -paljastus.
2. **`StreakRestorePopupUI`:**
   - Ponnahtaa ruudun keskialareunaan hävitessä (`Streak >= 2`), 12 sekunnin kutistuva tulipalkki: **`🔥 SAVE YOUR 8x STREAK?!`** + selkeä vihreä **`RESTORE (99 R$)`** -nappi ja pieni `No thanks` -linkki.
3. **`PlayerLevelHudUI`, `MasteryUI` & `PetCardUI`:**
   - Kompakti `LV. 18` + XP-palkki HUDiin (ilman päällekkäisyyksiä yläbannerin kanssa) sekä aktiivisen Streakin liekkipilleri (`🔥 4x`).
   - 4 Mastery-puun edistymispalkit (`Sky Jumper`, `Escape Artist`, `Egg Thief`, `Master Breeder`) ja avatut meriitit.
   - Päivitä Pet-inventaarion kortti näyttämään: `Lv 1–99` (`★` Lv 25+, kruunu Lv 99), `WeightKg`, `Mutation`, `EvolutionTier`, `Enchant Slot 1 & 2` (Slot 2 lukitussymboli `"Unlocks at Pet Lv 50"`), **`Set Buddy`** -nappi, **`Feed XP`** -nappi ja **`Lock`**-ikoni.
   - Lisää `AnalyticsTelemetryService.luau`:hun custom-eventit: `OverclockAttempt`, `StreakRestoreConverted`, `EndlessAltitudeRecord`, `PlayerLevelUp`.

---

## OSA 5: PAKOLLINEN SULJETTU VERIFIOINTI (CLOSED LOOP — ÄLÄ KUITAA VALMIIKSI ENNEN TÄTÄ)

Jokainen kehittäjä suorittaa oman osuutensa päätteeksi:
1. **4/4 Staattinen CI-portti:** Aja `./scripts/check.ps1` (tai `.sh`) -> **0 Selene-, 0 StyLua-, 0 Rojo-, 0 Luau-LSP-virhettä**.
2. **Playtest & Konsoliloki (`Roblox_Studio` MCP `start_stop_play` + `get_console_output`):** **0 punaista virhettä**.
3. **Ominaisuustestit rooleittain:**
   - **DEV 2 (`M15-02`):** Vanha Rebirth-profiili migroituu menettämättä hautomopaikkoja; Kengät antavat vain Luckia (ei korkeutta); Hautomo #4 osto toimii; `FeedPetXP` estää `Locked`/varustetun petin syöttämisen ja duplikaatti-ID-exploitin; Overclock Breeder & Enchant epäonnistuminen EI riko pettiä ja kasvattaa Pityä; `Pet Lv 50` avaa Slot 2:n; ei yhtään tiimisynergiaa koodissa.
   - **DEV 1 (`M15-03`):** `Lv 50+` pelaaja ylittää `Y = 2 600m` alle 6.5 s lentoajalla ja saa Endless Deep Space -bonuksen; 5 checkpointia kovenevat asteittain ilman vaikeustasonappeja; `3+ Streak` sytyttää Bountyn; 2 pelaajan testissä ryöstö antaa Bountyn ja käynnistää 12s Streak Restore -tarjouksen (75s kuitti-armoajalla).
   - **DEV 3 (`M15-04`):** Active Buddy lentää olkapäällä 60 FPS:ssä Lobbyssa, avaruudessa ja radalla ilman törmäyksiä; aktiivisia `Highlight`-instansseja `<= 24`; `rebirth_pedestal` avaa Overclock Breederin; Studio-testi Streak Restore `ProcessReceipt` palauttaa streakin idempotentisti; `robloxstudio-pro` ruutukaappaukset (Desktop + Mobile) vahvistavat, ettei yksikään UI leikkaudu.
4. **Loppuraportti:** Listaa muutetut/luodut tiedostot, `check.ps1` 4/4 -todisteet, konsolitulos sekä vahvistus PR-valmiudesta.
