# Master Prompt: Roblox Studio 2026 Production Workspace (Antigravity)

> Kopioi alla oleva prompti sellaisenaan tiimiläisen uuteen, tyhjään Antigravity-työtilaan (esim. `my-roblox-game/`). Prompti toimii Windowsilla (PowerShell 5.1/7+), macOS:lla ja Linuxilla, eikä koskaan ylikirjoita olemassa olevia MCP-asetuksia.

---

```markdown
Olet kokenut Principal Roblox Systems Engineer ja Technical Artist. Rakenna tähän tyhjään työtilaan tuotantovalmis, huippunopea 2026 Roblox Studio -kehitysympäristö (Luau + Rojo + MCP + Sculta 3D + Blender-viimeistely + automaattinen laadunvalvonta).

### TÄRKEÄT TURVASÄÄNNÖT ENNEN ALOITUSTA
1. **ÄLÄ KOSKAAN ylikirjoita** Antigravityn MCP-konfiguraatiotiedostoa (`~/.gemini/config/mcp_config.json`). Lue olemassa oleva tiedosto ensin ja **yhdistä (merge)** uudet palvelimet olemassa olevien (erityisesti virallisen `Roblox_Studio` Quick Connect MCP:n ja mahdollisen `blender` MCP:n) rinnalle koskematta vanhoihin merkintöihin.
2. **Tunnista käyttöjärjestelmä ja shell** ennen komentoja. Windows PowerShell 5.1:ssä älä käytä `&&`- tai `||`-ketjutusta (käytä `;` ja tarkista `$LASTEXITCODE`).
3. **Tee kaikki vaiheet järjestyksessä**, varmenna jokainen asennettu työkalu, skripti ja MCP-palvelin terminaalissa, ja raportoi lopuksi selkeä kuntotarkistustaulukko.
4. Jos Antigravityn sisäinen `agy-customizations`-skilli on saatavilla, lue sen `hooks.md`- ja `mcp_servers.md`-ohjeet ennen hookien ja MCP-tiedoston muokkausta.

---

### VAIHE 1: Ympäristötarkistus ja Roblox-työkaluketju (Rokit)
1. Tunnista OS ja tarkista löytyvätkö `git`, `node`, `npx`, `python` (`python3`), `rokit`, `cargo` ja `blender` (Windowsilla tarkista myös `C:\Program Files\Blender Foundation\*\blender.exe`, macOS:lla `/Applications/Blender.app/Contents/MacOS/Blender`).
2. Jos `rokit` puuttuu, asenna se virallisella asennuskomennolla (tai anna selkeä ohje, jos se vaatii käyttäjän oikeuksia).
3. Luo projektin juureen `rokit.toml` seuraavilla testatuilla vakailla versioilla (tai tarkista ja käytä vastaavia uusimpia vakaita julkaisuja):
   ```toml
   [tools]
   rojo = "rojo-rbx/rojo@7.8.1"
   selene = "Kampfkarren/selene@0.33.0"
   stylua = "JohnnyMorganz/StyLua@2.7.0"
   luau-lsp = "JohnnyMorganz/luau-lsp@1.71.0"
   asphalt = "jackTabsCode/asphalt@2.0.2"
   pesde = "pesde-pkg/pesde@0.7.6+registry.0.2.4"
   ```
4. Aja ennen asennusta `rokit trust` jokaiselle työkalulle (`rojo-rbx/rojo`, `Kampfkarren/selene`, `JohnnyMorganz/StyLua`, `JohnnyMorganz/luau-lsp`, `jackTabsCode/asphalt`, `pesde-pkg/pesde`), aja sen jälkeen `rokit install` ja varmista jokaisen työkalun `--version`-tuloste.
5. Alusta Git (`git init`) ja luo siisti `.gitignore`, joka ohittaa vähintään:
   `Packages/`, `ServerPackages/`, `DevPackages/`, `roblox_packages/`, `roblox_server_packages/`, `luau_packages/`, `*.rbxl.lock`, `*.rbxlx.lock`, `*.rbxm.lock`, `*.tmp`, `*.bak`, `assets/raw_previews/`, `.asphalt-lock.toml`, `.DS_Store`, `Thumbs.db`, `*.log`.

---

### VAIHE 2: Projektin kansiorakenne ja Rojo / Luau -konfiguraatio
Luo seuraava kansiorakenne (käytä `.gitkeep`-tiedostoja tyhjissä alikansioissa):
- `src/server/` (`init.server.luau` + `Services/HelloService.luau`)
- `src/client/` (`init.client.luau` + `Controllers/`)
- `src/shared/` (`Types.luau`, `Config.luau`, `Remotes.luau`)
- `assets/sculta/` (Sculta `.sculta` -lähdeskriptit)
- `assets/models/` (Validoidut `.glb`-mallit Roblox 3D Importeria varten)
- `assets/raw/` (Kuvat, äänet ja SVG:t Asphaltille)

Luo projektin juureen:
1. **`default.project.json`**: Rojo-mappaus (`ReplicatedStorage.Shared` -> `src/shared`, `ServerScriptService.Server` -> `src/server`, `StarterPlayer.StarterPlayerScripts.Client` -> `src/client`, projektin nimeksi työkansion nimi).
2. **`.luaurc`**: `"languageMode": "strict"`, `"lintErrors": true` sekä aliakset `"shared": "src/shared"`, `"server": "src/server"`, `"client": "src/client"`.
3. **`selene.toml`**: `std = "roblox"`.
4. **`stylua.toml`**: `column_width = 100`, `line_endings = "Unix"`, `indent_type = "Tabs"`, `indent_width = 4`, `quote_style = "AutoPreferDouble"`, `call_parentheses = "Always"`, `collapse_simple_statement = "Never"`.
5. **`asphalt.toml`**: Asphalt v2 -yhteensopiva pohja (`[creator] type = "user", id = 0`, `[codegen] style = "nested", typescript = false`, `[inputs.assets] path = "assets/raw/**/*", output_path = "src/shared"`).
6. **Minimaaliset `--!strict`-tiedostot**:
   - `src/shared/Types.luau` (`ServiceLifecycle`, `PlayerSession`, `ActionRequest`, `ActionResult`)
   - `src/shared/Config.luau` (`table.freeze`, `StudsPerMeter = 1 / 0.28`, `MetersPerStud = 0.28`, `DefaultActionCooldownSeconds`, `MaxInteractDistanceStuds`)
   - `src/shared/Remotes.luau` (`GetOrCreateFolder`, `GetOrCreateEvent`, `WaitForEvent`)
   - `src/server/Services/HelloService.luau` (`Init`, `Start`, `GetGreeting`)
   - `src/server/init.server.luau` (käynnistää `Remotes` + `HelloService`, hallinnoi `PlayerAdded`/`PlayerRemoving`-sessioita modernilla `task.spawn`:illa)
   - `src/client/init.client.luau` (tulostaa siistin client-bootstrapin)
7. Varmista, että `selene src/`, `stylua --check src/` ja `rojo sourcemap default.project.json` menevät läpi 0 virheellä.

---

### VAIHE 3: MCP-palvelimien asennus ja turvallinen yhdistäminen (merge)
1. **Sculta 3D (hard-surface & 4-kulmainen studio-esikatselu):**
   - Hae ja lue kokonaan: `https://raw.githubusercontent.com/wrong-nebula/sculta/main/docs/agent-setup.md`.
   - Tarkista `wrong-nebula/sculta` GitHub Releases -sivulta valmis natiivi julkaisupaketti nykyiselle käyttöjärjestelmälle (esim. `sculta-windows-x86_64.zip`, `sculta-macos-aarch64.tar.gz` tai `sculta-linux-x86_64-musl.tar.gz`), tarkista tiedoston SHA-256-tiiviste (huom. `.sha256`-tiedostossa voi olla useampi rivi — täsmää täsmällisen pakettinimen rivi!) ja asenna `sculta` + `sculta-mcp` kansioon `~/.local/bin/`. (Jos natiivibinäärin asennus ei onnistu, käytä npm WASM -fallbackia: `npx -y -p sculta-3d sculta-mcp`.)
   - Lataa Scultan virallinen skilli polkuun `.agents/skills/sculta/SKILL.md` osoitteesta `https://raw.githubusercontent.com/wrong-nebula/sculta/main/skills/sculta/SKILL.md`.
   - Testaa `sculta --version`, MCP JSON-RPC `initialize` + `tools/list` (varmista 4 työkalua: `eval`, `inspect`, `tx`, `export`) ja aja virallinen `flange` smoke-testi temp-kansiossa (`--strict`, `WT=ok`, `NM=0`, `B=0`).
2. **Context7 MCP:**
   - Yhdistä `~/.gemini/config/mcp_config.json`-tiedostoon Streamable HTTP -palvelin:
     `"context7": { "url": "https://mcp.context7.com/mcp" }`
   - Varmista endpointin saavutettavuus.
3. **Roblox Studio Pro MCP (`@chrrxs/robloxstudio-mcp`):**
   - Yhdistä `~/.gemini/config/mcp_config.json`-tiedostoon merkintä `"robloxstudio-pro"`:
     - Windowsilla `"command": "npx.cmd"`, macOS/Linuxilla `"command": "npx"`
     - `"args": ["-y", "@chrrxs/robloxstudio-mcp@latest", "--auto-install-plugin"]`
   - Yhdistä `"sculta"` osoittamaan asennettuun `sculta-mcp`-binääriin (tai WASM-fallbackiin) argumenteilla `["--root", "<TYÖTILAN_ABSOLUUTTINEN_POLKU>"]`.
4. Validoi, että `~/.gemini/config/mcp_config.json` on validia JSONia ja kaikki vanhat palvelimet (esim. `Roblox_Studio`, `blender`) säilyivät täysin muuttumattomina.

---

### VAIHE 4: AGENTS.md, säännöt, skillit, 3D-skriptit ja automaattinen laadunvalvonta
Huomioi Antigravityn rakenne: `.agents/rules/` on **tasainen kansio** (ei alikansioita) ja YAML-frontmatter käyttää snake_case-muotoa (`trigger: glob`, `trigger: model_decision`).

1. **`AGENTS.md` (projektin juureen, lyhyt ja ytimekäs):**
   - Server-auktoritatiivinen arkkitehtuuri, `--!strict` Luau ja Rojo-kansiokartta.
   - Pakota `context7` MCP:n käyttö ennen tuntemattomien/uusien Roblox API- tai Blender 5.x `bpy`-kutsujen kirjoittamista.
   - 3D-mittakaavastandardi: `1 stud = 0.28 m`, Y-up, etupuoli `-Z`, origo pohjan keskipisteessä (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`).
   - Kahden Roblox MCP:n työnkulku: `Roblox_Studio` perusmuokkauksiin/Luau-ajoon/playtestiin/konsoliin ja `robloxstudio-pro` ruutukaappauksiin, profilointiin ja moninpelitesteihin; `sculta` hard-surface-malleihin; `blender` UV/PBR-viimeistelyyn.
   - Pakollinen laadunvalvonta: aja `./scripts/check.ps1` tai `./scripts/check.sh` ennen jokaisen Luau-tehtävän päättämistä.

2. **`.agents/rules/` (3 sääntötiedostoa):**
   - `.agents/rules/luau-strict.md` (`trigger: glob`, `globs: "*.luau, *.lua"`): `--!strict` riville 1, vain `task.wait`/`task.spawn`/`task.defer`/`task.delay` (ei `wait()`/`spawn()`/`delay()`), eksplisiittiset tyyppiannotaatiot julkisille funktioille ja Remote-payloadeille, `CollectionService` + kunnollinen siivous (`Disconnect()`/Maid/Trove).
   - `.agents/rules/roblox-security-perf.md` (`trigger: model_decision`): nollaluotto client-dataan (validoi tyypit, rajat, etäisyydet, cooldownit ja omistajuus serverillä), ei raskaita allokaatioita/`FindFirstChild`-ketjuja/`Instance.new`-kutsuja `Heartbeat`/`RenderStepped`-silmukoissa, käytä `workspace:BulkMoveTo` ja objektipoolia.
   - `.agents/rules/3d-asset-roblox.md` (`trigger: model_decision`): hard-surface Scultalla (`--strict`, nimetyt `mat(...)`-slotit, 4-kulmainen esikatselu), max 10 000 kolmiota/mesh (propit ≤ 3 000), vesitiivis geometria, Y-up, etupuoli `-Z`, ei orgaanisia hahmoja tai luurankoanimaatioita Scultalla.

3. **`.agents/skills/sculta-to-roblox/SKILL.md` + apuskriptit:**
   - Kirjoita vaiheittainen työnkulku: `.sculta` nimetyillä materiaaleilla -> `--strict --critique --scene --view quad` + visuaalinen PNG-tarkistus -> `.glb`-vienti kansioon `assets/models/` -> validointi -> valinnainen Blender-viimeistely.
   - **`scripts/validate_glb.py`** (PELKKÄ Pythonin standardikirjasto `struct`, `json`, `argparse`, `math`, `pathlib`, tukee `--help`):
     - Parsii GLB 2.0 -binääriotsikon ja JSON+BIN-lohkot.
     - Laskee tarkan kolmiomäärän per mesh (max 10 000 virhe, > 3 000 varoitus) ja tiedostokoon.
     - Laskee todellisen maailmakoordinaatiston bounding boxin (huomioiden glTF-nodehierarkian TRS/`matrix`-muunnokset) metreissä ja studeissa (`1 stud = 0.28 m`).
     - Tarkistaa, että origo on mallin pohjan keskipisteessä (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`), ja listaa nimetyt materiaalipaikat.
   - **`scripts/finish_in_blender.py`** (tukee `--help` sekä tavallisella `python`:lla että `blender -b --python ... --` -ajolla):
     - Jos ajetaan ilman `bpy`:tä, etsii Blenderin automaattisesti `PATH`ista tai standardiasennuskansioista ja käynnistää itsensä Blenderin headless-tilassa (`--background --factory-startup`).
     - Blenderissä tuo `.glb`:n, ajaa Smart UV Projectin, `shade_smooth()` + valinnaisen Bevel- ja EdgeSplit-modifierin (Blender 4.x/5.x yhteensopivasti, ilman vanhentunutta `use_nodes`-varoitusta tarkistamalla `if mat.node_tree is None`), rakentaa/viimeistelee Principled BSDF PBR -materiaalit Scultan nimetyille sloteille (`metal`, `steel`, `grip`, `rubber`, `wood`, `glass`, `emissive` jne.) ja vie valmiin Y-up `.glb`:n (`export_apply=True`).

4. **`.agents/skills/roblox-playtest-loop/SKILL.md`:**
   - Suljettu testauslooppi: `check.ps1`/`check.sh` -> Rojo-synkka & Studio-yhteys -> `start_stop_play` -> `get_console_output` (+ `robloxstudio-pro` ruutukaappaus/profilointi tarvittaessa) -> korjaa virheet itsenäisesti kunnes konsoli on puhdas.

5. **Automaattinen laadunvalvonta & Antigravity `PostToolUse`-hook:**
   - Luo `scripts/check.ps1` (Windows) ja `scripts/check.sh` (macOS/Linux), jotka ajavat `selene src/` ja `stylua --check src/`.
   - Luo `.agents/hooks.json` (`PostToolUse`, `"matcher": "write_file|edit_file"`) ja `.agents/scripts/post_luau_check.py`, joka noudattaa Antigravityn `PostToolUse` JSON-sopimusta: ohittaa muut kuin `.luau`/`.lua`-tiedostot palauttaen `{}`, ajaa `selene src/` + `stylua --check src/` Luau-muokkauksissa ja palauttaa `{"overwriteResult": "..."}` vain virhetilanteessa.

---

### VAIHE 5: Päästä päähän -savutesti ja loppuraportti
1. Aja `scripts/check.ps1` (tai `scripts/check.sh`), `rojo sourcemap default.project.json`, ja testaa `.agents/scripts/post_luau_check.py` simuloidulla JSON-syötteellä.
2. Aja päästä päähän 3D-testi temp-kansiossa: generoi Scultalla 4×4×4 studin (`1.12 m`) testilaatikko (`align_z0(0)` + nimetyt materiaalit `metal` ja `grip`), validoi se `validate_glb.py`:llä ja jos Blender löytyi koneelta, aja myös `finish_in_blender.py` + uudelleenvalidointi.
3. Tulosta lopuksi tiivis kuntotarkistustaulukko:
   - Asennetut työkalut ja MCP-palvelimet versioineen
   - Mahdolliset käyttäjältä vaadittavat viimeistelyt (esim. Antigravityn uudelleenkäynnistys, Roblox Studio Quick Connectin kytkentä, Blenderin asennus jos puuttui, `asphalt.toml` `creator.id`)
   - Yksi valmis testikomento koko putken varmistamiseen sekä 3-osainen savutestiehdotus uudelleenkäynnistyksen jälkeen.
```
