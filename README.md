# Roblox Studio 2026 — Tiimin kehitysympäristö (Antigravity + Rojo + Sculta + TeamSync)

Tuotantovalmis monikehittäjän Roblox Studio -työtila:
- **Luau + Rojo + Rokit** (`rokit.toml` lukitsee Rojo-, Selene-, StyLua-, Luau-LSP- ja Asphalt-versiot koko tiimille)
- **Antigravity MCP -integraatiot** (`Roblox_Studio`, `robloxstudio-pro`, `context7`, `sculta`, valinnainen `blender`)
- **Discord TeamSync** (`#ai-dev-sync`) tehtävien lukitukseen, tilapäivityksiin ja hätä-WIP-jakoon ilman että tokenia koskaan liimataan AI-chättiin

Projektin lähdedokumentit:
- [docs/GDD.md](docs/GDD.md) — Pelikonsepti (Parkour + PvP-häirintä + Instanssoidut Bossit + Boss Rush + Kengät/Aseet/Petit) ja MVP-rajaus
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — Server Services, Client Controllers, Remotet ja `CollectionService`-sopimukset
- [docs/ROADMAP.md](docs/ROADMAP.md) & [docs/tasks.json](docs/tasks.json) — 3 hengen rinnakkainen toteutussuunnitelma ja TeamSync-tehtäväjono
- [AGENTS.md](AGENTS.md) — Tekoälyagenttien arkkitehtuuri-, mittakaava- ja laatuvaatimukset

---

## Pika-asennus (3 minuuttia)

### 1. Kloonaa repo ja avaa se Antigravity IDE:ssä
```bash
git clone <REPO_URL>
cd <REPO_KANSIO>
```
Avaa kloonattu kansio Antigravity IDE:ssä / Antigravity Appissa.

### 2. Aja terminaalissa YKSI komento
- **Windows (PowerShell):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\onboard.ps1
  ```
- **macOS / Linux:**
  ```bash
  ./scripts/onboard.sh
  ```

Skripti tarkistaa esivaatimukset (`git`, `node`, `npx`, `python`, valinnainen `blender`), asentaa `rokit`:in ja kaikki `rokit.toml`-työkalut, lisää `context7`- ja `robloxstudio-pro`-MCP-palvelimet rikkomatta vanhoja asetuksia, opastaa Discord TeamSyncin turvallisen käyttöönoton (`.env.local` ei koskaan lähde Gitiin) ja ajaa Luau-laatuportin (`Selene` + `StyLua`).

### 3. Vaihtoehtoinen 100 % automaattinen Antigravity-tapa (jos jokin puuttuu tai Sculta pitää asentaa)
Jos haluat Antigravityn hoitavan asennuksen ja Scultan puolestasi, liimaa tämä 2 rivin prompti Antigravityn chattiin:

> Aja scripts/onboard.ps1 (tai onboard.sh), asenna Sculta docs/agent-setup.md -ohjeen mukaan jos se puuttuu,
> ja varmista että Context7, robloxstudio-pro ja team_sync.py test toimivat.

### 4. Viimeiset 2 klikkausta (Roblox Studio & Rojo)
1. **Kytke Roblox Studio MCP päälle:**
   Roblox Studiossa: *Assistant → `...` → Manage MCP Servers → Enable Studio as MCP server → Quick connect: Antigravity*
2. **Käynnistä Antigravity uudelleen**, jotta kaikki MCP-palvelimet aktivoituvat.
3. **Käynnistä Rojo-synkka** projektin juuresta ja yhdistä Rojo-plugin Studiossa:
   ```bash
   rojo serve
   ```

---

## Päivittäinen työnkulku (ilman konflikteja)

### Normaali tehtävän toteutus
Avaa uusi Antigravity-chätti ja sano vain:

> *"Ota seuraava tehtävä ja toteuta se."*

Agentti hoitaa loput päästä päähän:
1. Lukitsee tehtävän ja muokattavat tiedostot Discordissa (`#ai-dev-sync`), jottei kukaan muu muokkaa samoja tiedostoja yhtä aikaa.
2. Luo tehtävälle oman Git-haaran (ei koskaan suoraan `main`-haaraan).
3. Toteuttaa muutokset, ajaa laatuportin (`./scripts/check.ps1` tai `./scripts/check.sh`) ja testaa Roblox Studiossa.
4. Pushaa haaran ja valmistelee Pull Requestin GitHubiin.

### Hätä-WIP-tiedoston jakaminen ja hakeminen (`share` / `fetch-wip`)
Jos tarvitset jakaa keskeneräisen WIP-tiedoston (esim. keskeneräisen mallin, luonnoksen tai skriptin) nopeasti tiimiläiselle ennen PR:n yhdistämistä ilman että se sotkee Git-historiaa:

- **Jaa tiedosto `#ai-dev-sync`-kanavalle:**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py share polku/tiedostoon.luau --note "Keskeneräinen prototyyppi testiin"
  ```
- **Hae viimeisin (tai tietyn viesti-ID:n) WIP-tiedosto `.wip_cache/`-kansioon:**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py fetch-wip
  # tai tietty viesti-ID:
  python .agents/skills/team-sync/scripts/team_sync.py fetch-wip <VIESTI_ID>
  ```
  *(Kansio `.wip_cache/` on `.gitignore`-tiedostossa, eikä sitä koskaan commitoida Gitiin. `share` estää myös `.env`-tiedostojen vahinkolähetyksen.)*

### Hyödylliset TeamSync- ja tarkistuskomennot
```powershell
# Testaa Discord-yhteys milloin tahansa
python .agents/skills/team-sync/scripts/team_sync.py test

# Määritä / päivitä oma .env.local uudelleen turvallisesti
python .agents/skills/team-sync/scripts/team_sync.py setup

# Lue tiimin viimeisimmät tilapäivitykset
python .agents/skills/team-sync/scripts/team_sync.py read --limit 10

# Aja Luau-laatuportti ennen pushia
./scripts/check.ps1   # Windows
./scripts/check.sh    # macOS / Linux
```

---

## Kultaiset säännöt

1. **Ei suoria pusheja `main`-haaraan:** Tee kaikki työ aina omassa feature-haarassa (`feat/...`, `fix/...`) ja avaa Pull Request.
2. **Koodi kulkee aina Git + Rojon kautta:** Älä jätä skriptimuutoksia pelkästään paikalliseen `.rbxl`-tiedostoon — lähdekoodin totuus on `src/`.
3. **Yhdistä Pull Request heti kun se on testattu:** Kun PR on katselmoitu ja testattu vihreäksi (`check.ps1` / `check.sh` + Studio playtest), yhdistä se GitHubissa heti. Tällöin `docs/done/<ID>.txt` päivittyy `main`-haaraan ja avaa riippuvaiset jatkotehtävät automaattisesti muulle tiimille.
4. **Salaisuudet pysyvät paikallisina:** Älä koskaan liimaa Discord Bot Tokenia AI-chättiin tai commitoi `.env`- / `.env.local`-tiedostoja Gitiin.
