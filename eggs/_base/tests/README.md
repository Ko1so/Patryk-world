# Server bug tests (M18)

| File | Runs where | What it does |
|---|---|---|
| `server_bugs.luau` | server, in a playtest | One check per fixed bug. Returns `{ { Id, Pass, Detail }, ... }` |
| `client_recorder.luau` | client, in the same playtest, first | Remembers what the server sends, so the checks see what the player was really told |
| `offline.sh`, `offline.luau` | terminal, about 15 s | 52 checks: the 30 of `server_bugs.luau` against the real services with stand-ins for Roblox objects, plus 22 that a playtest cannot do. Runs in six processes at once |
| `hatch_client.luau` | client, in a playtest, 80 s | Stress test of the hatch shows: skips, many pets, broken stage, 20 in a row, death |
| `hatch_play.luau` | client, in a playtest | Plays one chosen egg, pet and tier, for captures |
| `sound_meter.luau` | client, in a playtest | Measures loudness and the strongest moment of sounds |

## In a playtest

Use a test place, never a live server. The checks change the profile, about 25 hatch shows are queued on the client, and one check moves the character to a gate.

1. Start Play with one player and wait until the plot is assigned.
2. Run `client_recorder.luau` on the client. It answers `"recording"`.
3. Run `server_bugs.luau` on the server as one chunk, in the game's own module cache (`eval_server_runtime`). It takes about 30 seconds.
4. Read the returned table, the `[server_bugs]` lines in the output, or the attribute `Workspace.ServerBugsReport` (JSON) when the tool gives up earlier.
5. Stop Play. The script puts the profile, the changed attributes and the gamepasses back, but quests, levels and leaderboards may have counted the test pets in their own memory.

To run only some checks: `workspace:SetAttribute("ServerBugsOnly", "S1,S4,M2")` before step 3.

A row `SETUP` means that nothing was checked. Without the recorder, `S14-batch` and `V2` fail with "not tested", and `S14`, `S16`, `M2` and `M8` check the function that builds the message instead of the message.

Old code for comparison: `git archive HEAD src | tar -x -C <folder>`, then `eggs/_base/testplace/build.sh <out.rbxl> <folder>/src`.

## Outside Studio

`sh eggs/_base/tests/offline.sh [src folder]` needs Lune from `eggs/_base/tools/rokit.toml`. Without an argument it tests this branch.

Stand-ins: instances, remotes, an in-memory DataStore, and the service that carries an egg during a run (`BounceAndEggService`; `ENDLESS`, `SKY-EGG` and `HEIGHTS` use the real one). Not covered: replication, real DataStores, real checkouts, prompts and anything on screen.

## Checks

Every check except `ODDS` fails on the code from before M18 (`25db3d9`) and passes on this branch. Main at `c28137a` also passes `S22`. A check that needs a function or file the old code does not have fails there with `ERROR`.

30 checks, in a playtest and offline:

| Id | Passes when |
|---|---|
| S1 | With 96 pets the egg stays in its incubator, and it opens after one pet is gone |
| S2 | "Instant Hatch All" finishes an egg in incubator 4. With a product id of 0 this uses the Studio path, otherwise a receipt with a test id |
| S2-credit | A saved credit finishes the eggs without a purchase |
| S3 | Pets from the Silver, Golden, Diamond and Prismatic Gate have a name that leads to their base pet |
| S3-load | A saved name with two spaces is repaired on load, in the bag and in the Index |
| S4 | A bagged heist egg keeps its gate bonus through a rejoin and gives it to its own pet |
| S4-wrong-pet | A real extraction with full incubators does not change the next pet from another egg |
| S8 | Hot Streak and Endless Space luck are saved with the egg and used in the hatch |
| S9 | A given Epic egg from the bag is no heist egg; a heist Common egg from the bag is one, with its event |
| S11 | Two fuses in the same moment use up 5 pets, not 10 |
| S12 | Claiming the 30-pet Index reward fills the new pet slot |
| S14 | The hatch message has source, egg, uid, slot, batch, chance and base name |
| S14-huge | A HUGE pet is shown with the chance of its base pet times the chance of that HUGE roll |
| S14-batch | Three reward pets arrive as one batch, already equipped, with whole names |
| S15 | A SECRET gives no Index credit for the hidden pet; a HUGE variant marks its base pet as known |
| S16 | A SECRET is saved and sent with its real rarity, `IsSecret` and its own name. The old code already did this except for the name |
| S17 | The team in the two Index slots is still equipped after a rejoin |
| S19 | A second press after a hatch places nothing, a claim never places an egg, and a refusal is explained |
| S19-remotes | The claim remote only opens and the place remote only places; broken values change nothing |
| S22 | The tutorial arrow points at incubator 1 |
| S23 | 5000 uids of one second are all different |
| M1 | Buying the Fast Hatch pass halves the timer of an egg, and a rejoin with the pass leaves it alone |
| M2 | A HUGE pet is shown with the income it really has |
| M4 | A fuse never uses equipped pets or the Active Buddy, and keeps the best trait tier |
| M6 | A new pet slot gets the best earner, also when that is a HUGE pet |
| M7 | "Prism Jackalope" ("Prismatic Hare" before M18) has no gate finish; its Prismatic Gate variant has one |
| M8 | A HUGE pet is shown without its weight |
| M10 | Reward pets are equipped at once |
| V2 | A server banner carries its own colour |
| V8 | The incubator sign does not name a key |

22 checks, only offline:

| Id | Passes when |
|---|---|
| S2-late | A purchase that finds no egg to finish becomes one credit, also when the receipt comes twice |
| REJOIN | Heist eggs, credits and the equipped team survive leaving and joining; slots of a missing gamepass do not |
| S11-sync | The client's bag is updated after a fuse, even right after another action |
| OLD-SAVE | A save without the new fields loads with everything it had |
| C5 | A small camera shake after a big one stays small; with reduced motion there is no shake and no zoom |
| RENAMES | All pets that got a new name in M18 load with it, in the bag and in the Index, also exclusive ones that were evolved before ("Huge Golden ..."), and a second load changes nothing |
| ODDS | 40,000 rolls of every egg match the odds shown to the player, and no pet earns less than its egg |
| S23-hatches | 600 real eggs opened within one second give 600 different uids |
| M3 | A streak that was bought back survives a rejoin with its luck, also when something asks for it before the save is loaded |
| M11 | A Heist Pass purchase waits while the old season is still open because an earned pet does not fit |
| STREAK-SHOP | Streak Restore is not offered to players who may not buy random items; others read the odds first, and a purchase two minutes later still counts |
| STREAK-ODDS | All five Streak Restore products have an odds text, and its weight chances match 60,000 rolls |
| S5 | After a failed load the wheel gives no free spin; there is one real free spin, and none after a rejoin |
| S7 | After a failed load the player is told, nothing can be placed or bought, and the real save is not overwritten |
| ENDLESS | Endless Space luck belongs to the egg of that launch, not to a stolen egg after it |
| SKY-EGG | A changed client cannot take the Mythic ring egg without a jump, with a jump that ends below it, right after the launch, or with a new character while the jump of the old one still runs. An honest jump takes it on the way and brings home the egg it was shown |
| HEIGHTS | The heights told to the player (Index, spawn news) match 3,000 rolls per egg: sure from there on and not one metre lower |
| FAST-HATCH | The pass shortens every egg exactly once: gifted, bought while the egg hatches, bought outside the game, reported twice, confirmed late, and after rejoins |
| PET-SLOTS | The picked team comes back in the same order with the +4 pass, gifted or bought, also with open slots and when Roblox does not answer. Until Roblox answers, a swap and "Equip best" keep the size of the team, and the Pets window shows the same number of slots. A new purchase still fills the new slots |
| SHOWN-ODDS | The client shows only a chance the server sent, and packs send the real one, also for HUGE pets |
| PET-MODEL | A saved name finds its own model: exclusive pets with "Huge" in their name, evolved ones, gate and HUGE variants, and names from before M18, evolved ones too |
| SAVES | A failed autosave is tried again, and at shutdown all players are saved at the same time |
