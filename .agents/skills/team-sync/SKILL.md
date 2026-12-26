---
name: team-sync
description: >-
  Discord-pohjainen tiimisynkka Antigravity-kehitystiimille. Käytä tätä skilliä
  kun käyttäjä haluaa ottaa Discord-botin käyttöön turvallisesti, testata yhteyden,
  lukea tiimin tilapäivityksiä tai lähettää edistymis- ja varausviestejä tiimin
  Discord-kanavalle.
---

# TeamSync — Discord-tiimisynkka

TeamSync yhdistää työtilan suoraan tiimin Discord-kanavaan Python-skriptillä
`.agents/skills/team-sync/scripts/team_sync.py` (pelkkä standardikirjasto, ei ulkoisia asennuksia).

## Automaattinen yhdistäminen jokaisen istunnon alussa (PAKOLLINEN)
**Älä koskaan aloita koodaamista tai kaistan työstämistä "pimennossa" ilman Discord-yhteyttä!**
Ennen ensimmäistäkään koodimuutosta jokaisen agentin täytyy ajaa automaattisesti:
1. `git fetch origin`
2. `python .agents/skills/team-sync/scripts/team_sync.py read --limit 10` (tarkistaa samalla, että Discord-yhteys toimii ja kuka tekee mitäkin).
   - Jos `.env.local` puuttuu tai yhteys epäonnistuu: **pysähdy ennen koodin muokkausta** ja pyydä käyttäjää ajamaan `python .agents/skills/team-sync/scripts/team_sync.py setup` omassa terminaalissaan, sitten varmista `team_sync.py test`.
3. `python .agents/skills/team-sync/scripts/team_sync.py tasks`
4. Varaa tehtävä ennen muokkausta (`claim <TASK_ID>` tai `send --tag WIP "..."`) ja kuittaa valmiiksi (`finish <TASK_ID>` tai `send --tag DONE "..."`).

## Turvasäännöt (EHDOTON)
1. **Älä koskaan pyydä käyttäjää liimaamaan Discord Bot Tokenia AI-chättiin.**
2. **Älä koskaan lue tai tulosta `.env.local`-tiedoston sisältöä** työkaluilla (`read_file`, `Get-Content`, `cat` jne.).
3. Ohjaa käyttäjä ajamaan `setup`-komento itse terminaalissa — komento käyttää `getpass.getpass()`-syötettä ja suojaa `.env.local`-tiedoston `.gitignore`:ssa.

## Pikakäyttöönotto (15 sekuntia)
Käyttäjä ajaa omassa terminaalissaan:
```powershell
python .agents/skills/team-sync/scripts/team_sync.py setup
```
Komento kysyy:
1. Discord Bot Token (piilotettu syöte)
2. Discord-kanavan linkki **tai** pelkkä Channel ID (tukee `discord.com`, `ptb.discord.com`, `canary.discord.com` ja lopun vinoviivaa)
3. Kehittäjän nimi (`DEV_NAME`)

Lopuksi skripti tallentaa arvot `.env.local`-tiedostoon, varmistaa `.gitignore`-suojauksen ja ajaa heti 3-vaiheisen yhteystestin Discord REST API v10:een (`GET /users/@me`, testiviestin lähetys, ja viimeisimmän viestin luku).

## Komennot
- **Yhteystesti olemassa olevalla `.env.local`-tiedostolla:**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py test
  ```
- **Lähetä tiimipäivitys:**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py send --tag WIP "Työstän Patrick-pupu tehtävälogiikkaa"
  ```
- **Lue viimeisimmät tiimiviestit:**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py read --limit 10
  ```
- **Näytä paikallinen Git-tila + tuoreimmat viestit (tai julkaise pikapäivitys):**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py status --note "Vertical Slice valmis testaukseen"
  ```
- **Hätä-WIP-tiedoston jako ja haku (`.wip_cache/` on `.gitignore`:ssa):**
  ```powershell
  python .agents/skills/team-sync/scripts/team_sync.py share polku/tiedostoon.luau --note "WIP testiin"
  python .agents/skills/team-sync/scripts/team_sync.py fetch-wip
  ```
- **Tehtäväjonon hallinta (`docs/tasks.json` + `docs/done/<ID>.txt`):**
  ```powershell
  # Näytä kaikki tehtävät ja tilat (READY / CLAIMED / DONE / BLOCKED)
  python .agents/skills/team-sync/scripts/team_sync.py tasks

  # Hae ja lukitse paras vapaa tehtävä omalle kaistalle (A, B tai C)
  python .agents/skills/team-sync/scripts/team_sync.py next --lane A --claim

  # Lukitse tai vapauta yksittäinen tehtävä
  python .agents/skills/team-sync/scripts/team_sync.py claim M1-02
  python .agents/skills/team-sync/scripts/team_sync.py release M1-02 --reason "Siirretään toiselle"

  # Merkitse tehtävä valmiiksi (luo docs/done/<ID>.txt ja lähettää [DONE] Discordiin)
  python .agents/skills/team-sync/scripts/team_sync.py finish M1-02 --note "Playtest & check.ps1 OK"
  ```

## Vaaditut Discord-botin oikeudet
- Kanavalla / palvelimella: `View Channel`, `Send Messages`, `Read Message History`.
- Jos haluat botin näkevän myös muiden käyttäjien viestien tekstisisällön (ei vain omien viestiensä), kytke Discord Developer Portalista päälle **Message Content Intent** (`Bot` -> `Privileged Gateway Intents`).
