# Lobbyn uusi pohjapiirros (ehdotus)

**Tila:** rakennettu haarassa `feat/m19-lobby-finish` 30.12.2026 (M19-01…06).
**Koskee:** Safe Home Valley -lobby (520×240). Hinnat, palkinnot ja säännöt eivät muutu.

## Idea

> **Vasemmalta ostat, oikealla parannat, suoraan edestä lähdet.**

Nyt 15 pistettä on ripoteltu ympäri lobbyä. Uudessa mallissa ne ovat viidessä paikassa lähtöportin luona ja aukiolla.

![Uusi pohjapiirros nimillä](images/lobby/kartta_nimet.jpg)

| Paikka | Mitä siellä on |
|---|---|
| 1 Kaupat (vasen) | LEGS, GEAR, RESTOCK, INDEX, ajastimet niiden yllä |
| 2 Petilabra ja taulut (oikea) | FUSE, OVERCLOCK, ENCHANT, kolme tulostaulua niiden yllä |
| 3 Lähtöportti | Top 3 -patsaat portin päällä |
| 4 Aukio | Patrik keskellä, vasemmalla ilmaiset (FREE SPIN, FREE GIFTS), oikealla STARTER PACK ja FOREVER PACK |
| 5 VIP ja BOOST | Oikealla, polkujen välissä |

![Nyt ja ehdotus rinnakkain](images/lobby/kartta.jpg)

## Mitä muut pelit tekevät

Pelaajamäärät ovat Robloxin julkisesta rajapinnasta 30.12.2026. Asettelut on katsottu oppaista ja niiden kuvista, ei pelien sisältä.

| Peli | Pelaajia | Asettelu | Mitä otamme |
|---|---|---|---|
| [Steal An Egg](https://eggipedia.com/guide) | 519 000 | Tontit rivissä suoran päässä, turva-alueella vain pari kojua, kenttä alkaa heti | Suora reitti lähtöön |
| [Steal a Brainrot](https://allthings.how/how-the-money-loop-works-in-steal-a-brainrot-belt-base-and-tool-shop/) | 114 000 | Kauppa ja [koneet](https://steal-a-brainrot.org/wiki/fusion) vierekkäin keskellä, taulut reunaseinillä | Koneet yhteen riviin, nuolet maassa |
| [Grow a Garden 2](https://allthings.how/grow-a-garden-2-every-major-change-in-the-roblox-sequel/) | ei mitattu (1. osa 58 000) | Viisi samanlaista kojua tiiviissä kaaressa, eri katot, yksi sana ja kuva | Kojurivi, eri värit, lyhyet kyltit |
| [Escape Tsunami](https://beebom.com/how-to-upgrade-base-in-escape-tsunami-for-brainrots) | 2 800 | Kaksi kojua vierekkäin, tulostaulut heti niiden vieressä | Taulut koneiden ylle |
| [Pet Simulator 99](https://gamertweak.com/all-areas-pet-simulator-99/) | 89 000 | Shop, Mailbox, VIP, Index ja Leaderboard aloitusalueella | Kaikki tärkeä samalla alueella |

Robloxin oma ohje sanoo, että uusi pelaaja [päättää kiinnostuksensa yleensä minuuteissa](https://create.roblox.com/docs/production/game-design/onboarding) ja että [kuvat tavoittavat useamman kuin teksti](https://create.roblox.com/docs/production/game-design/onboarding-techniques). Kehittäjäfoorumilla neuvotaan [pitämään kaupat lähellä aloituspaikkaa](https://devforum.roblox.com/t/creating-lobbies-engagement-and-what-to-include/328575) ja [siirtämään taulut kauppojen luo](https://devforum.roblox.com/t/how-can-i-improve-my-lobby/260594).

## Mikä nykyisessä ei toimi

- **Tulostauluja ei näe.** Ne ovat Patrikin patsaan takana, eikä yksikään reitti tontilta lähtöön näytä niiden etupuolta.
- **Kaupat ovat sivussa.** LEGS ja GEAR näkyvät kunnolla vain yhdeltä kahdeksasta tontista.
- **Petikoneet ovat kauimpana**, vaikka niihin pääsee vain kävelemällä.
- **Tiellä on esteitä.** VIP, Starter Pack, onnenpyörä, ENCHANT ja FUSE seisovat juoksulinjoilla.
- **Neljältä tontilta (1, 3, 6 ja 8) ei lähde polkua.**
- **Oma tonttikyltti peittää ensimmäisen näkymän**, ja portin alateksti leikkautuu molemmista päistä.

![Taulut Patrikin takana nyt](images/lobby/taulut_nyt.jpg)

## Vaikutus

"Lisäaika" on se, minkä pysähdys lisää matkaan tontilta lähtöalustalle. Luvut ovat laskettuja keskiarvoja kahdeksalta tontilta, vauhti 26.

| | Nyt | Ehdotus |
|---|---|---|
| Kaikki neljä kauppaa samalla matkalla | +10,3 s | **+3,6 s** |
| Kaikki kolme petikonetta samalla matkalla | +9,2 s | **+3,2 s** |
| Kaikki seitsemän | +13,8 s | **+7,8 s** |
| Tontit, joilta TOP RICHEST -taulun etupuoli näkyy | 0 / 8 | **6 / 8** |
| Tontit, joilta LEGS-kaupan etupuoli näkyy | 1 / 8 | **6 / 8** |
| Tontit, joilta FUSE-koneen etupuoli näkyy | 0 / 8 | **6 / 8** |
| Juoksu tontilta portille (mitattu hahmolla) | 8,9 s | **8,5 s** |

**Huonommaksi menee:** BOOST (lisäaika 1,4 → 3,9 s), RESTOCK (1,4 → 2,8 s), VIP (4,4 → 4,9 s), onnenpyörä ja Starter Pack (2,1 → 2,4 s). BOOST ja VIP ovat maksullisia, joten niiden myyntiä kannattaa seurata muutoksen jälkeen.

![Aukio ennen ja jälkeen](images/lobby/aukiolta.jpg)
![Ensimmäinen näkymä tontilta 2 ennen ja jälkeen](images/lobby/synty.jpg)
![Yöllä ja puhelimilla](images/lobby/yo_puhelin.jpg)

## Rakennusohje

Koordinaatit ovat (X, Z). Pohjoinen on −Z. Kääntö 0 = etupuoli etelään, + = kohti länttä.

| Kohde | Nyt | Uusi | Kääntö |
|---|---|---|---|
| `Shop_Legs` | (−84, 56) | (−38, 9.5) | 0 |
| `Shop_Gear` | (84, 56) | (−56.5, 14.5) | 0 |
| `RestockShopStation` | (−36, 32) | (−74, 19) | 0 |
| `Board_EggIndex` | (−86, 134) | (−91.5, 24) | 0 |
| `GlobalMythicTimer`, `GlobalEventTimer` | (−78, 18) | (−66.5, 8), nosto 16 | 0 |
| `PetFuseMachine` | (−112, 98) | (39, 11) | 0 |
| `RebirthPedestal` (Overclock) | (78, 142) | (61, 17) | 0 |
| `EnchantMachine` | (−116, 62) | (82, 22.5) | 0 |
| Taulu TopRichest | (−26, 156) | (41.5, 1.5), nosto 15 | 0 |
| Taulu TopAltitude | (0, 162) | (63.5, 7), nosto 15 | 0 |
| Taulu TopSupporters | (26, 156) | (85.5, 13), nosto 15 | 0 |
| `ChampionPodium` | (0, 148) | portin päälle (0, 5), y 26.7, patsaat ×1.8 | 0 |
| `DailySpinStand` | (32, 76) | (−44, 70) | −58 (aukion keskustaan, M19-25) |
| `FreeRewardsChest` | (−46, 114) | (−56, 90) | −80 (aukion keskustaan, M19-25) |
| `StarterPackPedestal` | (−32, 76) | (44, 70) | +58 (aukion keskustaan, M19-27) |
| `ForeverPackStand` | (46, 114) | (56, 90) | +80 (aukion keskustaan, M19-27) |
| `ServerBoostTotem` | (36, 32) | (84, 92) | +86 (aukion keskustaan, M19-27) |
| `VipGoldenLounge` | (112, 108) | (112, 127.5) | 126 |

**Polut** (peilataan molemmille puolille): (164,58)→(12,17) leveys 12; (164,130)→(14,23) leveys 12; (164,200)→(46,112) leveys 10; (52,166)→(34,138) leveys 10. Keskellä (0,48)→(0,4) leveys 20 ja portin edessä pyöreä aukio (0,28), säde 22. Kiveys kummankin rivin alle.
**Alustat:** aukion pisteet säde 10, BOOST 12, VIP 24.
**Koristeet:** lyhdyt (±106,53), (±68,73), (±62,140); istutukset (±57,41), (±112,66), (±70,110), (±18,151). Vanhat polut, alustat, kylttitolpat ja viirit pois.
**Kyltit:** yksi sana kojua kohti. Portin alateksti `HIGHER GATE = STRONGER PET!`. Tonttikyltti 7 studia ylemmäs, jotta portti näkyy sen alta.
**Valot:** pieni lamppu kojujen sisällä (`ShopBoothService`).
**Aloitussuunta:** pelaaja katsoo syntyessään porttia.
**Länsiniitty** (−112, 127) jää vapaaksi tapahtumille.

### Koodissa muuttuu

1. Uusi `src/shared/Config/LobbyLayoutConfig.luau`: kaikki paikat yhdessä taulukossa.
2. `LobbyPlazaUpgradeService`, `LobbyStationsService` ja `LobbyWorldBuilder` lukevat paikat siitä. Palvelin siirtää myös valmiiksi rakennetut kojut käynnistyessä, joten Winnersiä ei muokata käsin.
3. `LobbyLeaderboardService`: patsaat portin päälle, päät kiinni (nyt pää jää irti ja katoaa).
4. `PlotAndEconomyService.GetPlotSpawnCFrame`: aloitussuunta porttia kohti.
5. `FTUEController`: tutoriaalin opastusviiva kulkee portin kautta.

### Sovittava tiimin kanssa

- **iippana (M15-01):** ajastimet siirtyvät. Kojut kaventavat näkymää aloituspisteestä noin ±33 asteesta ±23,5 asteeseen. Rata mahtuu siihen (±14), mutta raketit kohdissa (±62, −45) jäävät osin piiloon.
- **Tappaja567 (M17):** kojujen kyltit ja HUD samaan tyyliin. Pienellä puhelimella vasemman reunan napit peittävät osan kojuista läheltä katsottuna.

## Mitä on testattu

Prototyypissä pelin oma koodi oli käynnissä: 72 palvelin- ja 67 asiakasmoduulia, ei skriptivirheitä.

- Hahmo juoksi kaikilta kahdeksalta tontilta portille ilman hyppyjä: 7,3–10,8 s.
- Yksitoista pistettä avasi oikean ikkunansa uusilla paikoilla. BOOST- ja VIP-ostoja ei painettu, koska ne ovat Robux-ostoja.
- Näkymät katsottu päivällä, yöllä sekä iPhone 11:n ja Galaxy A06:n kokoisina.

**Ei testattu:** monta pelaajaa yhtä aikaa, oikea puhelin, peliohjain, oikea tallennus, oikeat ostot. Näkyvyysluvut ovat laskelma, joka ei huomioi edessä olevia esineitä.
