# Pelisuunnitelma (GDD) — Parkour, PvP & Boss Rush (MVP)

## 1. Pelikonsepti & Koukku
Vauhdikas kolmannen persoonan Roblox-toimintaparkour, jossa yhdistyvät **kilpailullinen estejuoksu**, **kevyt PvP-häirintä aseilla ja Mario Kart -henkisillä gadgeteilla**, **Cuphead-henkiset pelaajakohtaiset juoksevat boss-taistelut** ilman serverinvaihtoa sekä kolme koukuttavaa kehityspilaria (**Kengät, Aseet ja Petit**).

Pelaajat juoksevat yhteisiä parkour-ratoja (häiriten toisiaan tönäisyillä, banaaninkuorilla ja turboilla), saapuvat radan lopussa omaan instanssoituun boss-taisteluun, kaatavat bossin loottia varten, siirtyvät saumattomasti seuraavaan maailmaan ja palaavat Lobbyyn päivittämään varusteitaan tai farmaamaan **Boss Rush** -tilassa.

| Ominaisuus | Määrittely |
|---|---|
| **Genre** | Action Parkour / Obby + Light PvP Disruption + Running Boss Fights + Gear/Pet Progression |
| **Pelaajamäärä** | 1–16 pelaajaa / serveri (yhteinen Lobby ja parkour-radat, pelaajakohtaisesti instanssoidut boss-taistelut) |
| **Kamera & Kontrollit** | 3. persoona (ShiftLock tuettu). Oletuksena mobiiliystävällinen **Auto-Aim / Lock-On** lähimpään sektoriin; PC:llä valinnainen **Free Aim** -hiiritähtäys. `WASD` + `Space` (+ Double Jump / Air Dash kengistä) + `LMB` (ampuminen) + `E` (gadget). Mobiilissa selkeät kosketusnapit. |
| **Fysiikkasopimus** | Yhtenäinen `Humanoid.UseJumpPower = false` (`JumpHeight`) koko pelissä. |
| **Visuaalinen tyyli** | Kirkas, korkeakontrastinen *Stylized Roblox Hit-Game* — selkeät parkour-alustat, näyttävät boss-telegraphit + Sculta → Blender `.glb` -mallit (bossit, aseet, kengät, petit, gadgetit). |

---

## 2. Ydinsilmukka (Core Loop)

```mermaid
flowchart LR
    A["Lobby: Kengät, Aseet, Petit & Boss Rush"] --> B["World 1 Parkour + PvP-häirintä"]
    B --> C["BossTrigger: Pelaajakohtainen juokseva Bossi"]
    C -->|"Bossi kaatuu"| D["Loottidropit + Saumaton portti World 2:een"]
    D --> E["World 2 Parkour + World 2 Bossi"]
    E --> A
    A -->|"Farmi & kertoimet"| F["Boss Rush Mode (peräkkäiset bossit)"]
    F --> A
```

1. **Parkour & PvP-häirintä:** Pelaajat etenevät checkpointtien, `SpeedPad`-vauhtiraitojen, `BouncePad`-ponnahdusalustojen ja kenkäoikoreittien läpi keräten kolikoita ja `ItemBox`-gadgetteja. Aseilla voi tönäistä/hidastaa toisia pelaajia (anti-stunlock-suojalla), mutta tappavaa PvP:tä ei ole — tavoite on rytmin rikkominen ja ohittaminen.
2. **Pelaajakohtainen juokseva Boss Fight:** Radan lopun `BossTrigger` käynnistää pelaajalle oman Cuphead-henkisen juoksevan boss-taistelun (muut pelaajat eivät häiritse eikä serveri vaihdu). Pelaaja juoksee, väistelee ennakoitavia hyökkäyksiä (tulipallot, vaakalaser) ja ampuu bossia. Jos bossi ei kaadu yhdellä suoralla, rata silmukoituu saumattomasti (`BossLoopStart` ↔ `BossLoopEnd`).
3. **Saumaton siirtymä & Lootit:** Bossin kaato pudottaa kolikoita ja harvinaisia varusteita (kengät/aseet/petit) ja avaa portin suoraan **World 2:n** alkuun.
4. **3 kehityspilaria Lobbyssa:** Pelaaja voi palata Lobbyyn milloin tahansa ja päivittää **Kenkiä** (nopeus, `JumpHeight`, Double Jump / Air Dash), **Aseita** (PvP-tönäisy + boss-DPS) ja **Pettejä** (kolikko-/loottikerroin + apu-DPS bossiin).
5. **Boss Rush Mode:** Avatut bossit voi pelata peräkkäin (tai valita tietyn bossin farmaamiseen) kasvavalla loottikertoimella ja paremmalla harvinaisten boss-droppien todennäköisyydellä.

---

## 3. Tilat, Gadgetit, Maailmat & Bossit (MVP)

### Pelaajan tilat (`PlayerStateManager`)
- **`Lobby`:** Sosiaalinen keskusaukio (kauppakioskit, World-portaalit, Boss Rush -portaali). Ei PvP-häirintää.
- **`Parkour`:** Yhteinen kilpailullinen parkour-rata checkpointeineen, kolikoineen, gadgetteineen ja PvP-häirintöineen.
- **`BossFight`:** Pelaajakohtaisesti instanssoitu juokseva boss-taistelu (PvP-häirintä pois päältä).
- **`BossRush`:** Peräkkäisten bossien tai yksittäisen farmibossin areenatila kasvavalla loottikertoimella.

### PvP- & Parkour-gadgetit (`ItemBox`, 6 kpl MVP:ssä)
| Gadget | Vaihe | Vaikutus |
|---|---|---|
| **Turbo Boost** (`TurboBoost`) | Sprintti 1 | +40 % nopeusbuusti 3.5 s + dynaaminen FOV-venytys |
| **Banaaninkuori** (`BananaPeel`) | Sprintti 1 | Pudottaa taakse liukastumisansan; osuva pelaaja liukastuu ja hidastuu 1.5 s |
| **Shockwave** (`Shockwave`) | Sprintti 2 | Lyhyen kantaman paineaalto, joka tönäisee lähellä olevat pelaajat sivulle |
| **Suojakilpi** (`Shield`) | Sprintti 2 | Estää seuraavan PvP-osuman / banaaniliukastumisen (kesto 6 s) |
| **Kolikkomagneetti** (`CoinMagnet`) | Sprintti 2 | Vetää lähialueen kolikot automaattisesti pelaajaan 8 s ajan |
| **Savupommi** (`SmokeBomb`) | Sprintti 2 | Luo näkyvyyttä peittävän savupilven taakse 4 s ajaksi (häiritsee takaa-ajajia) |

### Maailmat & Bossit (MVP)
1. **Lobby (`Workspace.Lobby`)**
   - `SpawnLocation`, **Kenkäkioski** (`ShoeShop`), **Asekioski** (`WeaponShop`), **Pet-kioski** (`PetShop`), **World 1 -portaali**, **World 2 -portaali** (aukeaa World 1 bossin kaadolla) ja **Boss Rush -portaali** (aukeaa kun vähintään 1 bossi on kaadettu).
2. **World 1 (`Workspace.Worlds.World1`)**
   - **Parkour-osuus:** Kirkas vauhtirata, checkpointit, `KillBrick`-rotkot, `SpeedPad`-vauhtiraidat, `BouncePad`-ponnahdukset, kenkäoikoreitit, kolikkorivit ja `ItemBox`-laatikot.
   - **World 1 Bossi — Lohikäärmebossi (`World1Dragon`):** 1 200 HP, 2 vaihetta. Ennakoitavat hyökkäykset: tulipallorivit ja varoitettu vaakalaser-pyyhkäisy silmukoituvalla juoksuradalla (`BossLoopStart` ↔ `BossLoopEnd`). Kaato avaa saumattoman portin World 2:een.
3. **World 2 (`Workspace.Worlds.World2`)**
   - **Parkour-osuus:** Haastavampi neon-/areenateemainen rata liikkuvilla `MovingPlatform`-alustoilla, ahtaammilla hypyillä ja Double Jump / Air Dash -oikoreiteillä.
   - **World 2 Bossi — Mecha Overlord (`World2Mecha`):** 2 800 HP, 2 vaihetta. Omat hyökkäyskuviot: pystysäteet + ristikkäiset energiakuulat + nopeampi sykli.
4. **Boss Rush Arena (`Workspace.BossRushArena`)**
   - Modulaarinen boss-suora aaltolaskurilla ja putkikertoimella (`1.0x → 1.35x → 1.75x+`).

---

## 4. 3 Kehityspilaria & Tasapainotus (MVP)

### Kengät (`Shoes`) — `WalkSpeed`, `JumpHeight` & Liikekyvyt
| ID | Nimi | Hinta / Lähde | WalkSpeed | JumpHeight | Erikoiskyky |
|---|---|---|---|---|---|
| `StarterSneakers` | Aloituslenkkarit | Ilmainen (oletus) | `+0` (perus `18`) | `+0` (perus `7.2`) | — |
| `TurboRunners` | Turbo-juoksukengät | `150` kolikkoa | `+4` | `+1.0` | — |
| `SpringBoots` | Jousisaappaat | `400` kolikkoa | `+6` | `+2.2` | **Double Jump** |
| `DragonGreaves` | Lohikäärmekengät | World 1 Boss -drop / `900` | `+8` | `+2.8` | **Double Jump** |
| `CyberJets` | Cyber-suihkukengät | World 2 Boss -drop / `1800` | `+11` | `+3.4` | **Double Jump + Air Dash** |

### Aseet (`Weapons`) — PvP-häirintä & Boss-DPS
| ID | Nimi | Hinta / Lähde | Boss-vahinko / laukaus | Tulinopeus | PvP-tönäisy |
|---|---|---|---|---|---|
| `StarterBlaster` | Aloitusblasteri | Ilmainen (oletus) | `18` | `2.5 / s` | Kevyt |
| `PulseCarbine` | Pulssikarbiini | `200` kolikkoa | `28` | `3.2 / s` | Keskitaso |
| `ScatterCannon` | Sirpaletykki | `550` kolikkoa | `48` | `2.0 / s` | Voimakas |
| `DragonBreath` | Lohikäärmetykki | World 1 Boss -drop / `1100` | `58` | `3.4 / s` | Voimakas |
| `HyperRail` | Hyper-raidetykki | World 2 Boss -drop / `2200` | `95` | `3.0 / s` | Erittäin voimakas |

### Petit (`Pets`, max 3 varustettuna) — Lootti & Apu-DPS
| ID | Nimi | Harvinaisuus / Lähde | Kolikko-/loottikerroin | Boss apu-DPS | Nopeusbonus |
|---|---|---|---|---|---|
| `SparkSlime` | Kipinälima | Common (`120` kolikkoa) | `+15%` | `+5` | `+0` |
| `TurboCorgi` | Turbocorgi | Rare (`350` kolikkoa) | `+30%` | `+12` | `+1` |
| `EmberDrake` | Pikkulohikäärme | Epic (W1 Boss / `700`) | `+50%` | `+22` | `+1.5` |
| `NeonDrone` | Neondroni | Rare (W2 / `900`) | `+65%` | `+32` | `+2` |
| `OmegaMechPet` | Omega-minimech | Legendary (W2 Boss) | `+100%` | `+55` | `+3` |

---

## 5. 3D-tyyli, Mittakaava & Roblox TOS
- **Mittakaava:** `1 stud = 0.28 m` (R15-hahmo ~5.0 stud). Kaikki `.glb`-mallit: Y-up, etupuoli `-Z`, origo pohjan keskipisteessä (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`).
- **Sculta → Blender -putki:** Kovapintaiset propit, gadgetit, aseet, kengät, petit ja tyylitellyt bossit tehdään Scultalla `--strict`-tilassa, nimetyillä `mat(...)`-sloteilla, kolmiobudjetti **≤ 3 000 kolmiota** (bossit ≤ 8 000), validointi `validate_glb.py`:llä.
- **Roblox TOS:** Kaikki teemat ja mallit ovat originaaleja ja tyyliteltyjä ilman tekijänoikeussuojattuja logoja tai materiaaleja.

---

## 6. Sprintti 4 — Laajennukset (Sisältyy nyt toteutussuunnitelmaan)
- **Daily Quests:** 3 päivittäistä tehtävää (kerää kolikoita, osu PvP-tönäisyillä, kaada bossi) — lunastettavat kolikko- ja bonuspalkinnot, päivittyvät 24 h syklillä (`os.time()` UTC-päivä).
- **Daily Wheel (Onnenpyörä):** Ilmainen päivittäinen spinni (24 h cooldown) + lisäspinni kolikoilla; 8 palkintosektoria server-RNG:llä (kolikot, isot kolikkopotit, harvinaiset kengät/aseet/petit), sulava pyörimisanimaatio ja konfetti-VFX.
- **Globaalit Speedrun- & Boss Rush -leaderboardit:** `OrderedDataStore`-pohjaiset Top-10 -listat (World 1 PB, World 2 PB, Boss Rush paras aalto) Studio-fallbackilla ja Lobbyn tulostauluilla.
- **2 uutta PvP-gadgettia:**
  - **Koukku (`GrappleHook`):** Laukaisee koukun eteenpäin / kohti edellä olevaa pelaajaa vetäen käyttäjän vauhdilla eteenpäin.
  - **Paikanvaihto (`PositionSwap`):** Vaihtaa paikkaa lähimmän edellä olevan `Parkour`-pelaajan kanssa (kunnioittaa suojakilpeä ja anti-stunlockia).
- **World 3 — Cosmic Lava Citadel (`World3`) & `World3Titan`-bossi:** Aukeaa World 2 -bossin kaadolla; laava- ja avaruusteemainen huippuvauhtirata liikkuvine alustoineen, kenkäoikoreitteineen ja 3-vaiheisella `World3Titan`-bossilla (4 500 HP, laavapilarit + meteorisade + harvinaiset World 3 -dropit: `TitanStriders`-kengät, `SolarNova`-ase, `CosmicPhoenix`-petti).
- **Particle- & UI-efektit (Juice):**
  - Näytön reunojen **juoksu-vauhtiviivat (anime speed lines)**, jotka voimistuvat nopeuden noustessa ja turbossa / `SpeedPad`:eilla.
  - Kenkien **jalkapöly- ja vauhtitrail-partikkelit**, kolikkosäkenet, osumapartikkelit, bossin **floating damage-numerot** ja hienovarainen **camera shake** osumissa/räjähdyksissä.
- **Speed Run 4 -tyylinen Non-Stop Flow Parkour (Sprintti 5 — `S5-01`):**
  - Korkea perusvauhti (`BaseWalkSpeed = 26`, `BaseJumpHeight = 9.2`) + server-auktoritatiivinen **Flow Momentum** (`1.0x → 1.28x` jatkuvasta liikkeestä & ketjuista).
  - **Auto-Jump / Bunny-Hop Hold**, **Coyote Time (`0.14 s`)**, **Jump Buffering (`0.16 s`)** ja **Ledge Step-Up Assist**, jotta pelaajan ei tarvitse koskaan pysähtyä ajoittamaan hyppyjä.
- **Sprintti 5 — Patrik & Kapustochka, 100 % Englanti, Phonk Audio, Pet Fusion/Rebirth, PB Ghost & World 4 (`S5-02`–`S5-10`):**
  - **100 % englanninkielinen pelikokemus:** Kaikki UI:t, kyltit, bossit, varusteet ja dialogit englanniksi (`docs/PATRYK_STUDY.md`), säilyttäen ikoniset meemisanat *Patrik* ja *Kapustochka*.
  - **Patrik & Kapustochka -pelisilmukka:** Seisova, erottuva Patrik Lobbyssa ja World 1–3:ssa + kerättävät `Kapustochka`-kaalit (myös Golden-oikoreitit) + yliampuvat hauskat meme-efektit.
  - **Phonk / Funk AudioController:** Tilakohtainen *PATRICK FUNK* -henkinen musiikki ja rytmiin synkatut *"Patrik!"* / *"Kapustochka!"* -dropit sekä HUD-mute-nappi.
  - **Pet Crafting (Shiny/Golden Fusion) & Rebirth / Trails:** 3 saman petin yhdistäminen vahvemmaksi Shiny/Golden-petiksi, pysyvä Rebirth-kerroin ja neon-hahmotrailit.
  - **Speedrun PB Ghost:** Oman henkilökohtaisen ennätysjuoksun neon-haamu juoksemassa vierellä `PB DELTA` -ajastimen kanssa.
  - **World 4 — Infinite Kapustochka (Bass Dimension):** Surreaali meemimaailma jättikaalitasanteilla, subwoofer-ponnahduksilla, RGB-taajuuskorjain-alustoilla ja salabossilla **`World4PatrikMirror`** (7 000 HP, 3 vaihetta, myyttiset dropit).

## 7. Myöhemmät Post-MVP -ideat (Ei vielä jonossa)
- Pelaajien välinen treidaus (Pet & Gear Trading)
- Gamepassit & DevProducts (VIP-efektit, 2x Coins)
- Kausikohtaiset tapahtumat & World 5+ lisämaailmat
