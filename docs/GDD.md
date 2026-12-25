# Pelisuunnitelma (GDD) — Patrick's Meme Parkour (MVP)

## 1. Ydinidea & Koukku
**Patrick's Meme Parkour** on kolmannen persoonan Roblox-parkour- ja mission-peli, jossa internet-meemistä (*Patrick Rabbit / "Kapustochka"*) tuttu **Patrick-pupu** toimii pelaajan oppaana ja tehtävänantajana läpi vaihtuvien meemiteemaisten parkour-maailmojen.

Pelaaja suorittaa Patrickin antamia parkour-, keräily- ja kiinniottomissioneita, ansaitsee **Shop-pisteitä**, päivittää hahmoaan ja avaa **pettejä** Lobbyssa sekä avaa uusia meemimaailmoja — Patrick-pupun kulkiessa aina mukana pelin ytimessä.

- **Genre:** Parkour / Obby + Mission Adventure + Pet/Upgrade Progression
- **Kamerakulma:** Kolmas persoona (Roblox-oletus, ShiftLock tuettu)
- **Alustat:** PC + Mobiili (isot UI-napit, `ProximityPrompt` vuorovaikutuksiin, kosketusystävällinen parkour)
- **Pelaajamäärä:** 12–16 pelaajaa / serveri (yhteinen sosiaalinen Lobby ja maailmat, pelaajakohtainen mission-eteneminen)

---

## 2. Ydinsilmukka (Core Loop)

```mermaid
flowchart LR
    A["Lobby: Upgradet & Petit"] --> B["Maailmaportti"]
    B --> C["Puhu Patrick-pupulle: Ota missioni"]
    C --> D["Parkour-kartta: Kerää itemit / Ota kiinni kohde"]
    D --> E["Palauta itemit Patrickille"]
    E --> F["Saa Shop-pisteitä & Mission-edistymistä"]
    F --> A
    F -->|"Tarpeeksi missioneita suoritettu"| G["Seuraava meemimaailma aukeaa"]
```

1. **Ota missioni:** Pelaaja lähestyy maailman **Patrick-pupua** (`ProximityPrompt`) ja ottaa seuraavan missionin.
2. **Suorita parkour-kartta:** Maailmassa on useita eri parkour-karttoja. Pelaaja etenee checkpointtien kautta, kerää vaaditut itemit tai ottaa kiinni radalla karkaavan meemikohteen.
3. **Palauta Patrickille:** Pelaaja tuo kerätyt itemit / kiinnioton merkin takaisin Patrick-pupulle ja saa palkkioksi **Shop-pisteitä** (pet-kertoimilla tehostettuna).
4. **Kehity Lobbyssa:** Pelaaja palaa Lobbyyn (pikapainike tai portaali), ostaa **Movement-upgradeja** (nopeus, hyppy) ja avaa **Pet-munia**.
5. **Avaa seuraava maailma:** Kun nykyisen maailman mission-tavoite täyttyy (esim. 3/3), seuraavan meemimaailman portaali aukeaa — siellä odottavat uudet parkour-kartat, kovemmat palkinnot, paremmat petit ja Patrick-pupu uusien tehtävien kera.

---

## 3. MVP-rajaus (Ensimmäinen pelattava julkaisuversio)

### Sisältyy MVP:hen
1. **Hitti-tyylinen Lobby:**
   - Selkeä spawn-aukio ja opasteet.
   - **Patrick-pupu (Lobby-opas):** Ohjaa pelaajan ensimmäiseen maailmaan ja muistuttaa seuraavasta tavoitteesta.
   - **Upgrade-kioski:** 2 peruspäivitystä (`WalkSpeed`, `JumpPower`), 5 tasoa per päivitys.
   - **Pet-munakone:** 1 Lobby-muna (World 1 -taso) + 1 parempi muna World 2:n avanneille. Maksimissaan **3 varustettua pettiä**, jotka seuraavat pelaajaa ja antavat Shop-piste- tai nopeusbonuksia.
   - **Maailmaportit:** World 1 avoinna heti, World 2 lukittu (näyttää edistymisen esim. `1 / 3 missionia`).

2. **2 pelattavaa meemimaailmaa (todistaa koko maailmaetenemisen):**
   - **World 1 — Patrick's Cabbage Meadows (Pupu-maailma):**
     - Teema: Aurinkoinen kaalipelto ja puutarhaparkour (*Patrick & kaali* -tunnelma).
     - **2 parkour-karttaa:**
       - *Map 1A — Kaalipolku:* Perushyppyjä ja tasanteita; kerää 5 kaalia ja palauta Patrickille.
       - *Map 1B — Karkulais-Kani:* Hieman haastavampi rata; ota kiinni reittiä juokseva kultainen kohde ja palauta merkki Patrickille.
     - **World 2 -avausvaatimus:** 3 suoritettua missionia World 1:ssä.
   - **World 2 — Viral Streamer Arena (Kai / Speed -henkinen meemimaailma):**
     - Teema: Neon-valotettu striimistudio, RGB-tasot ja vauhdikas "hype"-tunnelma.
     - **2 parkour-karttaa:**
       - *Map 2A — Hype Studio:* Liikkuvia alustoja ja nopeampia hyppyjä; kerää 6 Hype-mikrofonia Patrickille.
       - *Map 2B — Turbo Sprint Chase:* Nopea rata, jossa otetaan kiinni karkaava "Turbo Runner" -kohde.
     - Korkeammat Shop-piste-palkinnot + pääsy parempaan Pet-munaan.

3. **3 data-ohjattua mission-tyyppiä:**
   - `CollectItems`: Kerää N kappaletta esineitä tietyltä parkour-kartalta ja palauta Patrickille.
   - `CatchTarget`: Ota kiinni radalla liikkuva/karkaava kohde (server-validoitu kosketus/nappaus) ja palauta todiste Patrickille.
   - `FinishCourse`: Selviä parkour-radan maaliin checkpointtien kautta ja tuo maali-itemi Patrickille.

4. **Pysyvä tallennus (DataStore):**
   - Shop-pisteet, suoritetut missionit, aktiivinen missioni, avatut maailmat, upgrade-tasot, omistetut ja varustetut petit.

### Jätetään Post-MVP -vaiheeseen
- World 3+ lisämaailmat (lisää meemiteemoja).
- Petien yhdistely (Craft / Shiny / Golden) ja treidaus.
- Rebirth-järjestelmä, globaalit Leaderboardsit ja Daily Quests.
- Moninpeli-aikakisat (Timed Races) ja kaupallistaminen (Gamepassit / DevProducts).

---

## 4. Progressio & Tasapainotus (MVP-luonnos)

| Kohde | Hinta (Shop-pisteet) | Vaikutus |
|---|---|---|
| Speed Upgrade (Lv 1–5) | 50 / 120 / 250 / 450 / 800 | `+2 WalkSpeed` per taso (perus 16 → max 26) |
| Jump Upgrade (Lv 1–5) | 50 / 120 / 250 / 450 / 800 | `+6 JumpPower` per taso (perus 50 → max 80) |
| World 1 Pet Egg (Cabbage Egg) | 100 | Common (`1.15x` pts), Rare (`1.35x` pts), Epic (`1.6x` pts, `+1` Speed) |
| World 2 Pet Egg (Hype Egg) | 400 | Common (`1.5x` pts), Rare (`2.0x` pts), Legendary (`2.75x` pts, `+2` Speed) |

- **Mission-palkkiot:** World 1: `40–80` Shop-pistettä / missioni. World 2: `140–250` Shop-pistettä / missioni.
- **Pelaajakohtainen reiluus:** Kerättävät itemit ovat pelaajakohtaisesti seurattuja (toinen pelaaja ei voi viedä sinulta viimeistä kaalia), ja kiinniotettavat kohteet spawnaavat nopeasti uudelleen.

---

## 5. Visuaalinen tyyli, 3D-putki & Roblox TOS
- **Taidetyyli:** Kirkas, värikäs ja selkeälukuinen *Stylized Roblox Hit-Game*. Parkour-tasot erottuvat taustasta vahvalla kontrastilla.
- **3D-tuotantoputki (`AGENTS.md` mukaan):**
  - **Sculta → Blender → `.glb`:** Patrick-pupu (ja poika-maskottipatsas Lobbyyn), kerättävät mission-itemit (Kaali, Kultaporkkana, Hype-mikrofoni, Pokaali), Pet-mallit sekä Lobby-kioskit/portit.
  - **Roblox-primitiivit + materiaalit:** Parkour-palikat, checkpointit ja liikkuvat alustat, jotta ratoja voidaan rakentaa ja tasapainottaa nopeasti.
- **Meemiteemojen tekijänoikeushuomio:** Maailmojen meemitoteutukset tehdään **tunnistettavina parodia-arkkityyppeinä** (*Patrick-pupu*, *Hype Streamer*, *Turbo Sprinter*) ilman oikeiden henkilöiden valokuvia, suojattuja logoja tai lisensoitua musiikkia Robloxin käyttöehtojen mukaisesti.
