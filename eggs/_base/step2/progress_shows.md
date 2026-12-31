# Progress: show director (eggs/SHOWS.md)

Read first when you continue. Owns: eggs/SHOWS.md, eggs/BRIEFS.md, eggs/briefs.json, eggs/check_briefs.py, every BRIEF.md, eggs/CloudEgg/pack.json.

## Done
- read everything, looked at all clip pictures

## Decided (one hit, one giant per egg, nothing twice)
| Egg | Wrong thing | Giant | Hit | Way out | Hidden world of the Secret |
|---|---|---|---|---|---|
| Common | feather from a clear sky | the Sleeper, a face of cloud hills | sneeze | cloud puffs part | the moon wears the egg's face |
| Rare | sprout in a joint of the floor | the Bloom, a flower as wide as the sky | unfolding | petals | a glove plucks us: yes, no |
| Festive | a ribbon hangs out of the sky | the Nutcracker | bite | wrapping paper tears | the lid is lifted by two mittens |
| Epic | raincloud as big as a fist | two hands of storm cloud | clap | rain runs down | a tree of lightning that grows |
| Brainrot | a small duck that was not there | the duck, bigger after every stop | tiny squeak | tiles fall off | ducks to the horizon |
| Legendary | the egg's shadow walks | the Scarab with the sun | light arrives | sand | a stone cat pushes the egg off the altar |
| Creator | a microphone dips into the picture | the studio camera | snapshot | curtain | drone lights draw an egg |
| Mythic | a glass scale falls | the glass serpent round the horizon | six become one | facets fold | inside the egg: we are hatched |
| Cosmic | floor plate with a door handle | the Great Gyroscope | a fall | ring passes over us | our own face looks in from above |
| Stellar | the egg runs off, sprinkles fall | the Spoon | tap, then cork | icing runs off | trick candle |
| Glacial | white line draws itself | the Skate | slice | breath on a frosted window | pop-up palace |
| Toxic | the sky drips | the Professor behind the jar | cork | squeegee | soap bubble on his nose |
| Neon | one pixel of the sky is missing | the level is a face | three clicks | pixels | the cabinet |
| Infernal | hammering under the floor | the Smith, an old dragon | hammer blow | burns through | star on chains |
| Abyssal | breath becomes a bubble | the kraken, seen only by rings of light | pearl lights up | bubbles | we stand on it |
| Chrono | the egg is already broken | the Pendulum | the same explosion again | glass flies together | the hourglass is turned |
| Void | a leaf slides into the egg | the egg itself | nothing, then plop | everything comes back out of a point | tree of skies |
| Divine | feet leave the ground | the Bell, the egg is its clapper | bell stroke | feathers | the echo |
| Patrik | a lamp goes on in daylight | the same scene as a mountain | a blink | cardboard falls over | he has a remote control |
| vault | keyhole in the sky | the vault door | falls flat | steel blades | - |

## Next
1. eggs/SHOWS.md  2. briefs.json  3. check_briefs.py  4. BRIEFS.md  5. BRIEF.md files by script  6. CloudEgg/pack.json

(second run) Text is written as data in the scratchpad (shows_*.py, gen.py) and generated into SHOWS.md; briefs.json gets its show fields from the same data.
Fixed kinds (sky / ground / dome style / veil), no pair shares two: Common IrisHorizon Hop clouds cloud; Rare Sweep Float clear petal; Festive Fall Flip embers confetti; Epic IrisTop Broken storm bolt;
Brainrot Fade Flip grid question; Legendary Sweep Drop rays rock; Creator Fall None rays heart; Mythic IrisHorizon Flip aurora crystal; Cosmic IrisHorizon Gone nebula ring; Stellar Sweep Hop waves gumdrop;
Glacial Sweep None aurora ice; Toxic Fall Drop clouds drop; Neon Fall Hop grid cube; Infernal Fade Broken embers flame; Abyssal IrisTop Drop waves bubble; Chrono Sweep mends nebula Glass; Void Fall Gone storm disc; Divine IrisTop Float rays feather; Patrik Fade None clouds leaf
- shows_1.py, shows_2.py (9 eggs) written in scratchpad/shows
- shows_3.py (Stellar..Infernal) written
- shows_4.py (Abyssal..Patrik) written
- SHOWS.md generated (scratchpad/shows/foot.py; copies in eggs/_base/step2/shows_src, delete at the end). Next: briefs.json, check_briefs.py, BRIEFS.md, BRIEF.md files, pack.json
- briefs.json updated from the show data
(third run, 31 Dec) SHOWS.md read through and compared with the clips: good. Now: small fixes in SHOWS.md by hand (sources in shows_src are frozen, delete them), then check_briefs.py, BRIEFS.md, BRIEF.md files, pack.json
- SHOWS.md fixed by hand (from now on edit only SHOWS.md), briefs.json: domes have colors, silence is gone. Next check_briefs.py
- check_briefs.py rewritten (checks SHOWS.md too). Next BRIEF.md files by script, BRIEFS.md, pack.json

(fourth run, 31 Dec) DONE: all 21 BRIEF.md files (show sections replaced by one pointer line, review decisions worked in), BRIEFS.md (house rules, tables from briefs.json), CloudEgg/pack.json. shows_src deleted. check_briefs.py, --packs and pets_to_config --check pass.
From now on BRIEF.md, BRIEFS.md, SHOWS.md and briefs.json are edited by hand and compared by the checker. Next (others): pack.py must read "domes"; nothing has been seen in motion.

(fifth run, 31 Dec, after review_shows.md) plan: scratchpad/fix/*.py patch SHOWS.md + briefs.json (remap times first, then content per section), then check_briefs.py, BRIEFS.md, BRIEF.md. Backup of the state before: eggs/_base/step2/_bak_shows (delete at the end)
- (5th run) remap.py + lib.py + c1.py (sections 1-7) written, copies in _bak_shows/fix_src; next c2 (8-14), c3 (15-24), gen, json, checker, BRIEFS
- (5th run) SHOWS.md and briefs.json generated from fix_src (c1..c5.py). Next: check_briefs.py rules, BRIEFS.md, BRIEF.md
- (5th run) checker, BRIEFS.md, 3 BRIEF.md adjusted, all pass. Next: read SHOWS.md completely once, project the final cameras, delete _bak_shows
- (5th run) DONE. SHOWS.md read completely, about 20 cameras calculated, 6 corrected (Common face, Creator, Stellar spoon, Toxic professor, Chrono side, Void after the ride). check_briefs.py, --packs and pets_to_config --check pass. Edit by hand from now on. Nothing has been seen in motion; cameras and mesh numbers are calculated or estimated.
