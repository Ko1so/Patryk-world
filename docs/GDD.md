# Pelisuunnitelma (GDD) — Patrick's Meme Parkour (MVP)

## 1. Pelikonsepti & Koukku
**Patrick's Meme Parkour** on kirkas, vauhdikas kolmannen persoonan Roblox-parkour- ja tehtäväpeli, jossa internet-meemistä (*Patrick Rabbit / "Kapustochka"*) tuttu **Patrick-pupu** toimii pelaajan oppaana ja tehtävänantajana läpi vaihtuvien meemiteemaisten parkour-maailmojen.

Pelaaja suorittaa Patrickin antamia parkour-, keräily- ja kiinniottomissioneita, tienaa **Shop-pisteitä**, päivittää liikkumiskykyjään ja avaa **pettejä** Lobbyssa sekä avaa uusia meemimaailmoja.

| Ominaisuus | Määrittely |
|---|---|
| **Genre** | Parkour / Obby + Mission Adventure + Pet/Upgrade Progression |
| **Pelaajamäärä** | 1–16 pelaajaa / serveri (sosiaalinen Lobby & maailmat, pelaajakohtainen edistyminen) |
| **Kamera & Kontrollit** | 3. persoona (Roblox-oletus + ShiftLock). PC: `WASD` + `Space` + `E` (`ProximityPrompt`). Mobiili: virtuaaliohjain + kosketusystävälliset UI- ja kiinniottonapit |
| **Visuaalinen tyyli** | Kirkas, korkeakontrastinen *Stylized Roblox Hit-Game* (selkeästi erottuvat parkour-palikat + Sculta→Blender hard-surface-propit ja tyylitellyt figuurit) |
| **Tärkein MVP-hauskuus** | Napakka parkour-tuntuma, selkeä Patrick-pupun mission-silmukka (ota → kerää / ota kiinni → palauta → saa pisteitä), tuntuva vauhti-/hyppykehitys ja perässä seuraavat petit |

---

## 2. Ydinsilmukka (Core Loop)

```mermaid
flowchart LR
    A["Lobby: Upgradet & Petit"] --> B["Maailmaportaali"]
    B --> C["Puhu Patrick-pupulle: Ota missioni"]
    C --> D["Parkour-kartta: Kerää / Ota kiinni / Maali"]
    D --> E["Palauta Patrickille"]
    E --> F["Saa Shop-pisteitä (+ Pet-kerroin)"]
    F --> A
    F -->|"3/3 World 1 -missionia"| G["World 2 aukeaa"]
```

1. **Ota missioni:** Pelaaja lähestyy maailman **Patrick-pupua** (`ProximityPrompt`) ja hyväksyy missionin.
2. **Suorita parkour-kartta:** Pelaaja etenee checkpointtien kautta (putoaminen `KillBrick`-tasolle palauttaa viimeiselle checkpointille), kerää pelaajakohtaiset itemit tai nappaa radalla karkaavan meemikohteen.
3. **Palauta Patrickille:** Pelaaja palaa Patrick-pupun luo, lunastaa **Shop-pisteet** (`BaseReward * PetPointMultiplier`) ja kasvattaa maailman mission-laskuria.
4. **Kehity Lobbyssa:** Pelaaja teleporttaa Lobbyyn (HUD-nappi tai portaali), ostaa **WalkSpeed**- ja **JumpPower**-päivityksiä sekä avaa **Pet-munia**.
5. **Avaa seuraava maailma:** Kun World 1:ssä on suoritettu **3 missionia**, **World 2 (Viral Streamer Arena)** -portaali aukeaa ja tuo liikkuvat alustat, suuremmat palkinnot ja paremman Pet-munan.

---

## 3. Maailmat, Kartat & Mission-tyypit (MVP)

### Data-ohjatut mission-tyypit
1. **`CollectItems`:** Kerää `N` kappaletta itemeitä kartalta (`NodeId`-kohtainen seuranta per pelaaja — kukaan ei voi viedä toisen pelaajan viimeistä itemiä) ja palauta Patrickille.
2. **`CatchTarget`:** Ota kiinni reittipisteitä (`Waypoints`) pitkin karkaava meemikohde (server-validoitu etäisyys + cooldown, nopea 3 s respawn) ja palauta todiste Patrickille.
3. **`FinishCourse`:** Selviä parkour-radan maaliin (`ParkourGoal`) checkpointtien kautta ja kuittaa suoritus Patrickille.

### Pelattavat tilat (rakennetaan hybridinä: Luau-kenttägeneraattorit + Sculta `.glb`-propit)
1. **Lobby (`Workspace.Lobby`)**
   - Spawn-aukio, **Patrick Lobby -opas**, **UpgradeStation** (Speed & Jump Lv 1–5), **PetEggStand** (Cabbage Egg & Hype Egg), **World 1 -portaali** (avoinna heti) ja **World 2 -portaali** (näyttää reaaliaikaisen tilan `x / 3 missionia` → `AVOINNA!`).
2. **World 1 — Patrick's Cabbage Meadows (`World1`)**
   - Teema: Aurinkoinen kaalipelto ja puutarhaparkour.
   - **Map 1A — Kaalipolku (`Map1A`):** Perushyppyjä, 3 checkpointia, `KillBrick` ja 5 kerättävää kaalia (`CollectItems`, 50 pts) + radan maalisuoritus (`FinishCourse`, 40 pts).
   - **Map 1B — Karkulais-Kani (`Map1B`):** Vauhdikkaampi puutarharata, jossa jahdataan reittiä juoksevaa kultaista kania (`CatchTarget`, 80 pts).
   - **World 2 -avausraja:** 3 suoritettua World 1 -missionia (uudelleensuoritukset sallittu, tai kaikki 3 erilaista).
3. **World 2 — Viral Streamer Arena (`World2`)**
   - Teema: Neon-valotettu RGB-striimistudio ja vauhdikas "hype"-tunnelma.
   - **Map 2A — Hype Studio (`Map2A`):** Liikkuvia `MovingPlatform`-alustoja ja 6 kerättävää Hype-mikrofonia (`CollectItems`, 160 pts).
   - **Map 2B — Turbo Sprint Chase (`Map2B`):** Nopea neon-rata, jossa otetaan kiinni karkaava "Turbo Runner" -kohde (`CatchTarget`, 240 pts).

---

## 4. Progressio & Tasapainotus (MVP)

| Kohde | Hinta (Shop-pisteet) | Vaikutus |
|---|---|---|
| **Speed Upgrade** (Lv 1–5) | `50 / 120 / 250 / 450 / 800` | `+2 WalkSpeed` / taso (perus `16` → max `26`) |
| **Jump Upgrade** (Lv 1–5) | `50 / 120 / 250 / 450 / 800` | `+6 JumpPower` / taso (perus `50` → max `80`) |
| **Cabbage Egg** (World 1) | `100` | Common `Cabbage Bunny` (`1.15x` pts, 60%), Rare `Carrot Pup` (`1.35x` pts, 30%), Epic `Golden Hare` (`1.60x` pts, `+1` Speed, 10%) |
| **Hype Egg** (vaatii World 2) | `400` | Common `Hype Duck` (`1.50x` pts, 60%), Rare `Neon Cat` (`2.00x` pts, 30%), Legendary `Turbo Fox` (`2.75x` pts, `+2` Speed, 10%) |

- **Varustettujen pettien raja:** Enintään **3 pettiä** yhtä aikaa. Piste- ja nopeusbonukset lasketaan serverillä (`PointMultiplier = 1 + Σ(pet.PointMultiplier - 1)`, `PetSpeedBonus = Σ pet.SpeedBonus`).
- **Pysyvä tallennus:** `DataStoreService` tallentaa Shop-pisteet, avatut maailmat, suoritetut ja aktiivisen missionin, upgrade-tasot sekä omistetut ja varustetut petit (Studio-tilassa turvallinen muistifallback ilman virheitä).

---

## 5. 3D-tyyli, Mittakaava & Roblox TOS
- **Mittakaava:** `1 stud = 0.28 m` (R15-hahmo ~5.0 stud). Kaikki `.glb`-mallit: Y-up, etupuoli `-Z`, origo pohjan keskipisteessä (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`).
- **Sculta → Blender -putki:** Kaikki hard-surface-propit ja tyylitellyt figuurit (`patrick_bunny`, `cabbage_collectible`, `hype_microphone`) tehdään Scultalla `--strict`-tilassa, nimetyillä `mat(...)`-materiaalipaikoilla, kolmiobudjetti **≤ 3 000 kolmiota** ja validointi `validate_glb.py`:llä.
- **Roblox TOS & Tekijänoikeudet:** Kaikki meemimaailmat toteutetaan tyyliteltyinä parodia-arkkityyppeinä ilman oikeiden henkilöiden valokuvia, suojattuja logoja tai lisensoitua musiikkia.

---

## 6. MVP-rajaus — Mitä EI tehdä vielä (Post-MVP)
Seuraavat ominaisuudet jätetään tietoisesti MVP:n ulkopuolelle, jotta M1–M3 pysyy terävänä ja julkaisuvalmiina:
- World 3+ lisämaailmat ja vuodenaikatapahtumat
- Petien yhdistely (Shiny / Golden Craft) ja pelaajien välinen treidaus
- Rebirth-järjestelmä, globaalit Leaderboardsit ja Daily Quests
- Moninpeli-aikakisat (Timed Races) ja matchmaking-jonot
- Kaupallistaminen (Gamepassit, Developer Products, Robux-kauppa)
- Orgaaniset skeletal-riggatut NPC-animaatiot (MVP käyttää tyyliteltyjä figuureja ja kevyttä CFrame-liikettä)
