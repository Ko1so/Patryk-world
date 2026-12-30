# M19: ohje Geminille, joka jatkaa lobbytyötä

Kirjoitettu 30.12.2026. Käyttäjä on `Ko1so` (DEV 1). Vastaa hänelle suomeksi, lyhyesti ja selkeästi. Älä pysähdy kysymään pieniä asioita.

**Tavoite:** jokainen lobbyn kauppa, kone ja muu toiminto valmiiksi, sekä ikkuna että mekaniikka.

## 1. Missä ollaan

Haara: `feat/m19-lobby-finish` (GitHubissa). Ei vielä mainissa.

**Valmista: uusi lobby (M19-01…06)**
- Kaupat vasemmalla, petikoneet ja tulostaulut oikealla, portti suoraan edessä. Kuvat: `docs/images/lobby/rakennettu_*.jpg`.
- Yhden sanan kyltit, joissa näkyy pelaajan oma tila ("UPGRADE READY!", "NEW STOCK!", aika).
- Top 3 -patsaat portin päällä, päät kiinni. Uudet tulostaulut.
- Pelaaja ja kamera katsovat aloittaessa porttia. Tutoriaalin viiva kulkee polkuja pitkin.
- Testattu yhdessä Studiossa: 0 skriptivirhettä, 9 pistettä reagoi, juoksu kaikilta 8 tontilta portille 7,0–10,7 s.

**Ei tehty: kauppojen viimeistely (M19-07…22).** Yhtään niistä ei ole vielä koodattu.

**Ei testattu:** oikeat 3D-mallit uusilla paikoilla (testipaikassa ei ole `ReplicatedStorage/Assets`-malleja), monta pelaajaa, oikea puhelin ja ohjain, oikea DataStore, Robux-ostot.

## 2. Aloita näin

1. Lue `AGENTS.md`, `docs/CONTRACTS.md` (luku 5: UI) ja `docs/LOBBY_LAYOUT.md`.
2. Aja PowerShellissä (ei `&&`):
   ```powershell
   git fetch origin
   git switch feat/m19-lobby-finish
   git pull
   python .agents/skills/team-sync/scripts/team_sync.py read --limit 10
   python .agents/skills/team-sync/scripts/team_sync.py tasks
   ```
3. Jos main on edennyt: `git merge origin/main`. Ei force-pushia, ei rebasea.
4. Ilmoita Discordiin `send --tag WIP "..."`, mitä pistettä teet ja mitä tiedostoja muutat.

Älä koskaan lue tai tulosta `.env.local`-tiedostoa.

## 3. Raportit ja työkalut (vain käyttäjän koneella)

Kansio `D:/Uusi kansio/Patryk-m19-parvi/`:

| Polku | Sisältö |
|---|---|
| `audit/<piste>.md` | Tutkinta: viat riveineen ja tehtävät tärkeysjärjestyksessä. **Lue tämä ennen kuin koodaat pistettä.** |
| `audit/benchmark_*.md` | Miten huippupelit tekevät saman, ja Robloxin säännöt lähteineen |
| `tehtavat/<piste>.md` | Mistä tiedostoista piste alkaa |
| `kit/BRIEF.md`, `kit/BUILD.md` | Koodi- ja testaussäännöt, milloin piste on valmis |
| `kit/build_place.py`, `kit/QaKit.luau` | Testipaikan rakennus ja apufunktiot |

**Repo on julkinen. Älä kopioi `audit/`-kansiota GitHubiin**, koska raporteissa kuvataan pelin heikkouksia. Kansio on tallessa omassa paikallisessa gitissään.

Raportit tehtiin koodia lukemalla. Tarkista jokainen vika koodista ennen korjausta.

## 4. Tehtävät tässä järjestyksessä

Tee yksi piste kerrallaan loppuun: korjaa viat, tee ikkuna, testaa, committaa, pushaa.

| ID | Piste | Raportti | Tärkeintä |
|---|---|---|---|
| M19-07 | starter | valmis | "75% OFF" pois (alennukselle ei ole perustetta), jalustalle vain paketin oikeat munat, oma ikkuna, Streak Restore avaamaan maksu |
| M19-08 | boost | valmis | Maksettu boost ei saa kadota, kun tallennus epäonnistuu. Oma ikkuna, joka kertoo mitä ostaa |
| M19-09 | vip | valmis | Tanssipadin voima ei saa riippua kengistä, oikea poistumissuunta, arkun aika profiiliin, `VipChestSync`, VIP-ikkuna ja luvattu VIP-merkki |
| M19-10 | events | valmis | Ylempi taulu lobbytapahtuman ajastimeksi, sade länsiniitylle, ostettu tapahtuma ei saa huonontaa onnea |
| M19-11 | wheel | valmis | Pyöräytys, palkinto ja aika samaan tallennukseen, 2x Heat antaa oikeasti 5 min lisää, aukion pyörä pyörii kaikille |
| M19-13 | quests | valmis | Patrik avaa tehtävät, kaalit tallentuvat, EGG YOINKER -titteli avautuu |
| M19-12 | fuse | valmis | Oma ikkuna ja petien valinta. **Odota iippanan M18:aa**, koska se muuttaa `PetFuseService`ä |
| M19-14 | legs | puuttuu | Mitä seuraava pari muuttaa? Kengät antavat vain munaonnea |
| M19-15 | gear | puuttuu | Toimiiko kaikki, mitä myydään? |
| M19-16 | restock | puuttuu | **Extra Shield Potion ($2,400) ei näytä tekevän mitään:** `BonusHeistShields` kirjoitetaan, mutta sitä ei lueta |
| M19-17 | index | puuttuu | Palkinnot, petien lista 0 / 50 / 500 petillä |
| M19-18 | overclock | puuttuu | Näytetty todennäköisyys = palvelimen arpoma |
| M19-19 | enchant | puuttuu | Vaikuttaako jokainen ominaisuus oikeasti? |
| M19-20 | gifts | puuttuu | Jokainen lahja kerran, myös uudelleen liittyessä |
| M19-21 | forever | puuttuu | Päivän vaihtuminen, maksullinen askel klo 23:59 UTC |
| M19-22 | plot | puuttuu | Näytetty tulo = maksettu tulo |
| M19-23 | lopetus | – | Koko lobby läpi, dokumentit, merge mainiin, DONE Discordiin |

Jos raportti puuttuu, tutki ensin ohjeen `kit/AUDIT.md` mukaan.

**Pieniä jäänteitä erästä 1**
- GEAR-kyltti peittää läheltä tapahtumataulun alarivin. Nosta `TIMER_LIFT`-arvoa `LobbyLayoutConfig`issa.
- FUSE-kyltillä ei ole vielä omaa tilaa, ja VIP-kyltti odottaa `VipChestSync`-viestiä.
- Kylttien tilateksti on iPhone 11:llä vaikea lukea noin 50 studin päästä.

## 5. Säännöt, joista ei jousteta

- **Älä muuta hintoja, todennäköisyyksiä, tuloja, kattoja tai palkintoja.** Kirjaa ehdotus ja kysy käyttäjältä (kohta 7).
- **Älä muuta lobbyn paikkoja käsin.** Kaikki paikat ovat tiedostossa `src/shared/Config/LobbyLayoutConfig.luau`.
- Lobbyyn ei palauteta teleport- eikä paluualustoja. Onnenpyörä säilyy.
- UI vain osista `UiKit`, `WindowKit.Create` ja `Toasts`. Fontti `GothamBlack`. Pelin tekstit englanniksi, nimet "Patrik" ja "Kapustochka" säilyvät.
- Toinen `ProximityPrompt` samassa pisteessä saa napin `ButtonR1`, ei koskaan `ButtonY`.
- Palvelin päättää kaiken: tarkista jokainen clientin arvo. Rahan tarkistus ja veloitus samassa askeleessa ilman odotusta.
- Ei keksittyjä alennuksia eikä ajastimia, jotka eivät lopu mihinkään.
- **iippanan aluetta (M18), älä koske:** munien lisääminen, hautomo, kuoriutuminen, petien tallennus, mitä fuusio kuluttaa, `EggConfig`, `PetMutationConfig`, `EggHatch*`, `EggGamble*`, `EggModelFactory`, `PetVisualBuilder`.
- **Tappaja567:n aluetta:** juoksurata, `FlowParkour*`, `HeistHud*`.
- Älä committaa tiedostoa `PELIN_EDISTYMINEN_JA_TOIMINTA.txt`.
- Käyttäjän oma Studio ("Winners"): älä lähetä sille komentoja äläkä sulje sitä.

## 6. Keskeneräiset haarat

Ei ole. Kaikki valmis koodi on haarassa `feat/m19-lobby-finish`. Pisteitä starter, boost, vip, events ja wheel aloitettiin, mutta niistä ehdittiin tehdä vain suunnitelma. Suunnitelmat ja seuraavat askeleet ovat kunkin raportin lopussa. Käytä niitä.

Raporteissa ja `kit/`-ohjeissa puhutaan agenteista ja työkansioista (`wt/`). Ne on poistettu. Tee työ suoraan haarassa `feat/m19-lobby-finish`.

- `src/client/UI/LivePrice.luau` (oikeat Robux-hinnat) puuttuu vielä. Tee se ensimmäisenä, koska starter, boost ja vip tarvitsevat sitä.
- Ennen kuin poistat Mythic-ajastimen (events), kokeile Studiossa, voiko hyppy ottaa taivasrenkaan munan. Sitä ei ole varmistettu.
- Onnenpyörän viat 5, 6 ja 7 pitää varmistaa Studiossa ennen korjausta.

## 7. Kysy käyttäjältä

1. Nouseeko rahalaatikon katto, kun 2x Cash on päällä? Nyt laatikko täyttyy kaksi kertaa nopeammin ja tulo pysähtyy.
2. Rajoitetaanko $250 pyöräytyksiä, esim. 3 ilmaista jaksoa kohti? Nyt rajaa ei ole.
3. Mitä 2x Heat -voitto antaa pelaajalle, jolla on pysyvä 2x Heat?
4. Robux-tuotteiden ja passien tunnukset ovat kaikki 0. Käyttäjän pitää luoda ne Creator Hubissa ennen julkaisua.

## 8. Testaus ja valmis työ

1. `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check.ps1` → 4/4 PASS.
2. Testipaikka: `python "D:/Uusi kansio/Patryk-m19-parvi/kit/build_place.py" "." <nimi>`, sitten avaa `places/<nimi>.rbxl` Studioon. `kit/BRIEF.md` kertoo QaKit-komennot.
3. Jokainen nappi joka tilassa: varaa on, rahaa puuttuu, omistettu, täynnä, odottaa, ei saatavilla. Myös kaksi nopeaa painallusta.
4. Ikkuna sulkeutuu: X, ulkopuolelta, ohjaimen B, juoksun alkaessa.
5. Kuvat: PC, iPhone 11 ja Galaxy A06. 0 punaista virhettä konsolissa. Täysin valkoinen kuva tarkoittaa, että Studion ikkuna on pienennetty.
6. Kirjoita `docs/done/<ID>.txt`, päivitä `docs/ROADMAP.md`, `docs/tasks.json` ja `docs/PUPUPOMPPU_SPEC.md`, ja `docs/CONTRACTS.md`, jos lisäsit remoten, tagin tai tallennuskentän.
7. Pushaa jokaisen pisteen jälkeen. Mainiin vasta, kun M19-23:n testit on ajettu. Mergen jälkeen Discordiin DONE ja `git pull` -muistutus `@Tappaja567`:lle.
