# EGG_PROGRESS: M18 egg, pet and hatch overhaul

Resume file. Update after every step. Branch: `feat/m18-egg-hatch-overhaul`.

## Fixed decisions
- **NEW SCOPE from the user, 2026-12-31 03:00: ANIMATION ONLY.** The user designs egg and pet models in other chats. Here: finish the hatch shows and get them into the shared project (branch + PR; the game itself is not published). No new egg or pet models from us. The shows must work with the egg and pet models already in the game (part-built ones from `EggModelFactory`/`PetVisualBuilder`) and pick up new packs by themselves. Giants, props and skies belong to the shows and are ours.
- Show models have their own packs, apart from the egg and pet packs: folder `eggs/<Egg>/show/`, pack `Show<Rarity>`. Running since 2026-12-31 03:20: run `wf_826ea265-bad` (`m18-show-models-wf_826ea265-bad.js`), giants and props of all 20 shows. Still running too: `wf_05c145fd-fdd` (repairs of engine and kit). TODO engine: `ctx:Prop` must look in `Show<Rarity>`.
- 2026-12-31 07:25: limit reset, main merged up to 8176a63 (one conflict, DailyWheelService: main removed paid spins, our check that a profile is loaded kept). Offline 51 of 52, PET-MODEL waits for the game track. Resumed `wf_826ea265-bad` (show models) and `wf_56d44f87-2e0` (`m18-any-model-wf_56d44f87-2e0.js`: any egg/pet model works in the shows, show packs, tools). World base run is finished.
- **World show engine proven in Roblox (eggtest, 2026-12-31 07:35, sample show):** all four tiers and x8 play, counter ends on the exact odds, 5 skips and 3 stops clean, 0 errors, about 60 fps on this PC. Pictures `eggs/_base/sample/captures/studio_*.jpg`. Fixed on the way: hats and backpacks of the player were lost (`RigidConstraint`). To watch: single frames of 240 to 300 ms in Secret and x8 (perhaps only the rebuilt test meshes; measure again with uploaded ones); the light "left over" after x8 was most likely the game's own weather event starting. Still to see: phones, reduced motion, R6 and odd avatars, sounds by ear.
- New order: (1) repairs of engine and kit, (2) adapter: any egg or pet Model becomes a puppet of the show, (3) playtest in eggtest, (4) 19 egg shows + vault from `eggs/SHOWS.md` in batches of 4 with a separate reviewer, (5) upload set pieces (folder must be approved in Studio), keep them as `.rbxm` in `src/shared/Assets` so Rojo gives them to everybody, (6) merge main, docs, PR.
- **New direction from the user, 2026-12-30 evening: big "world shows".** Seven clips (six TikToks, one YouTube short) set the style: the whole world changes around the player's own character, something enormous, hush, hit, black shape with climbing odds, the world breaks away. The law is `eggs/WORLD_SHOWS.md`, frames of the clips in `eggs/_base/ref/` (git-ignored, other people's work: learn, never copy). Shows got longer: Common 2-2.8 s, Rare 4-5.4, Legendary 7-9, Secret 11-14, all skippable. Suspense stays honest.
- Scope: the INCUBATOR HATCH (egg opens, pet appears) gets a themed animation per egg. The space reveal (which egg you get) keeps its show, but uses the new egg models.
- User decision 2026-12-30 (replaces the original "keep unchanged" rule): names, odds, prices, pets and world themes may all be changed. Every egg/world should get its own theme.
- Still fixed: pets players already own must survive (old names keep loading and map to a pet), the server rolls and saves before the show, shown odds = real odds, no publishing, teammates' claimed files.
- Every changed name, odd or price is listed old -> new in the final report.
- Tests run in the user's cloud place **eggtest** (placeId 95153069228824), or in a local .rbxl, never in the shared Team Create, until the final install. Sync: `sh eggs/_base/testplace/sync.sh`, import `sync.rbxm` into ServerStorage, run `sync.luau` in Edit.
- eggtest: the user switched on mesh/image APIs and Studio API access (checked 2026-12-30 21:35: meshes are rebuilt in a playtest, DataStore read and write work). So everything can be tested in the cloud place now, real saves too.
- The user's open Blender (port 9876) holds their own character `Vesper_Rig`: never touch it, use headless Blender (`eggs/_base/tools/blender.py`).
- Mesh uploads to the user's account approved by the user on 2026-12-30 (needs `assets/models` approved in Studio: Assistant Settings > MCP Permissions > Local file access).
- Studio and Blender: one agent at a time. Everything else in parallel, each agent only in `eggs/<EggName>/`.

## Team notes (TeamSync 2026-12-30)
- Tappaja567: `EggHatchOverlayController` and `PetEggHatchView` belong to M18 (us). After M17 is on main: lobby windows close themselves on `EggHatched` (the old `LobbyModalWrapper` part can go); ask `SettingsController.AllowsFlashes()` before a full-screen flash; new windows draw eggs and pets with `EggModelFactory.BuildEggModel(rarity, {...})` and `PetVisualBuilder.Build(viewport, name, rarity, {...})`: keep those parameters or fix `UI/Portraits` too; `PetMutationConfig` got `FormatNumber` at its end.
- Ko1so builds the new lobby (M19, `feat/m19-lobby-finish`): edits FTUEService, PlotAndEconomyService (only `GetPlotSpawnCFrame`) and removes `updateMythicLobbyBoard` from BounceAndEggService. When merging, take Ko1so's version of the plot lookup in FTUEService.
- Ko1so reported two egg bugs for us: `RequestPickupEgg` lets a cheater take a sky egg without a jump, and the Mythic height reads 1650 while the ring is at 1850 and Mythic is certain only from 1800. Fixed and reviewed on 2026-12-31, with two more from the same evening (gifted Fast Hatch halves the timers on every join; picks in the +4 pet slots are lost on a rejoin).

## Status
| Step | State | Notes |
|---|---|---|
| 0 Setup | done | branch, TeamSync message, local test place, baseline capture (`eggs/_base/step1/baseline/`) |
| 1 Understand | done | reports in `eggs/_base/step1/`: flow_map, bugs_server (22/24 confirmed + 12 more), bugs_client (25/26 confirmed + 11 more), research_games, research_platform, asset_pipeline |
| 2 Fix and base | running | main merged up to b244402 on 2026-12-31 02:20 (52 of 52 offline checks, check.ps1, build pass; nothing committed). Server round 2 done, passed its second independent review on 2026-12-31 (18 of 20 bugs put back on purpose were caught, the other two do no harm). Left for Ko1so before the merge: the lobby board and ring sign still say Y=1650 (`updateMythicLobbyBoard`, `JumpAndSkyWorldBuilder`). Run `wf_05c145fd-fdd` (`m18-world-base-wf_05c145fd-fdd.js`): tools and sounds done; engine, world kit (32 models done, `sky.py` missing) and `eggs/SHOWS.md` resumed, then sample show, review, repair. Agents keep `eggs/_base/step2/progress_<track>.md` |
| 3 Briefs | being redone | names, odds, pets and egg models final (`eggs/briefs.json`). The shows are planned anew by one director in `eggs/SHOWS.md`, then a critic |
| 4 Test egg | waits for the world base | CloudEgg. Start `m18-make-eggs-wf_22f5f4bc-22b.js` with `{"eggs":["CloudEgg"]}` after adapting its prompts to world shows |
| 5 Swarm | todo | |
| 6 Quality check | todo | |
| 7 Final pass | todo | |

## Shared hatch system, tested in the local place on 2026-12-30 (sample egg)
- Stress test `eggs/_base/tests/hatch_client.luau`, all parts clean: tap at 4 moments, legendary asks for a second tap, skip button, tapping without pause, new hatches during a hatch, 8 at once, stage destroyed in the middle, launch in the middle, 20 in a row (no growth, 0 of 2441 frames over 33 ms on this PC), death in the middle, hatch while dead plays after the respawn.
- Phone fix: `HatchFrame` places the camera from the free space above the card. Seen on Galaxy A06 sideways, iPhone 14 upright, iPad, with 1, 8 and 12 pets.
- Sounds: all 103 ids load. Measured with `eggs/_base/tests/sound_meter.luau`; silence at the start cut, loudness levelled. Nobody has listened to them.
- Egg models outside the show (carried, incubator, shop) use the new meshes through `EggModelFactory` when they are in the place. Not yet seen in the game.
- Second run after the merge with main, same result: 20 in a row clean, sound objects 52 -> 52, 10 of 2427 frames over 33 ms. Low-detail setting seen in Studio.
- New pets are also used in the meadow, as buddy on the shoulder and in the Pets window (`PetVisualBuilder`, `HatchPetIdle`): seen in Studio with the sample pet.
- Still to do: reduced motion in Studio, tier finishes (gold, silver...) look wrong on painted pets (plan: own mesh kind `coat`), delete the Sample pack.

## Tools checked
- Roblox_Studio, robloxstudio-pro, Blender 5.3, Sculta 0.5.1, Figma, context7 respond.
- Blender AI generators and asset libraries are off. Figma seat is View on a Starter plan.
- Studio API access is off in Winners: playtests cannot touch real saves, and saving is not testable there.

## Proven on 2026-12-30
- Unuploaded models can be shown in the LOCAL place: `eggs/_base/tools/glb_dev.py` turns a .glb into Luau data, Studio rebuilds it with EditableMesh. Test place only, the real game uses uploaded mesh ids.
- Vertex colours render and are multiplied by `MeshPart.Color` (seen in Studio). So all plain colours of one moving part can be ONE mesh. Not yet proven for uploaded GLBs.
- **Uploads work since 2026-12-31 03:14** (folder approved by the user; `get_permissions` still lists none, the upload itself is accepted). First pack: `hatch_fx.glb` = model asset 124151564669396, Approved, 36 of 36 meshes, same names, every size exactly 0.28 of ours (`CloneMesh` sets the size, so nothing to do), painted colours kept (seen on `fx_coin`).
- How a pack gets to everybody: `open_cloud_invoke` POST /assets/v1/assets (creator userId of the place owner, scopes asset:read + asset:write) -> insert_asset into ServerStorage of eggtest -> folder named like the pack with plain anchored MeshParts, no package link -> robloxstudio-pro `export_rbxm` to `src/shared/Assets/HatchPacks/<Pack>.rbxm`. Rojo gives it to all. TODO: `HatchModels.GetTemplate` must look in `Shared.Assets.HatchPacks` (then in ReplicatedStorage.HatchPacks of the test place). Upload a pack only when its review has passed: every upload is permanent.
- Lune 0.11.2 (Luau outside Studio) is installed for `eggs/_base/tools` only (its own rokit.toml).
- Usage limit: the 5-hour limit can stop agents mid-work. Agents must write results to disk early; check files before re-running an agent.

## Tests that can be repeated
- `sh eggs/_base/tests/offline.sh`: 52 server checks, 17 s (2026-12-31: all pass). All pass on 2026-12-30 (28 of them were 0 of 28 on the old code in a real playtest, 28 of 28 on the new code before the merge). Repeated in eggtest on the merged code: 30 of 30.
- Real leave-and-rejoin in eggtest with real saves (2026-12-31): pass. Six pets with old names came back renamed, team, daily streak and a stolen egg kept. The +10,000 cash after the rejoin was the achievement for a first HUGE pet; its title is kept in the profile, so it pays once. This test data is in the user's eggtest save.
- `eggs/_base/tests/hatch_client.luau` in a playtest, 80 s. It says FAIL when the egg has no show in the place: without that, the plain card passed every check.
- `python eggs/_base/tools/pets_to_config.py`: writes the plan's names, odds and cash into `CorePetConfig.luau` and `PetRenames.luau`. Run it again whenever `eggs/briefs.json` changes, then change titles and theme tags it reports in `EggConfig`/`SpaceEggConfig` by hand.

## Config changes already in the code (old -> new list for the final report comes from `eggs/briefs.json`)
- The nine core eggs roll with weights instead of equal odds, and their rare pets earn more (`CorePetConfig`).
- 51 pets renamed (50 egg pets, 1 exclusive). Saves keep loading: the old name is changed when the profile loads (`PetRenames`, tested with all 51).
- "Creator PlayButton Egg" is now "Creator Studio Egg".
- Exclusive pets always get at least the RARE show, the label EXCLUSIVE and their own show and pack "Exclusives".
