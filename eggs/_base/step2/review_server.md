# Review: server egg bug fixes

30 December 2026. Review only, nothing was changed. Verdict: **needs fixes**. The egg, bag, receipt and save paths hold. Two problems lose something the player owns: the fuse can still eat a hand-picked team (M4), and the Hot Streak is dropped on every rejoin.

`PAES` = `src/server/Services/PlotAndEconomyService.luau`. "Run" = I reproduced it with the real services outside Studio (Lune, same stand-ins as `offline.luau`). "Read" = only seen in the code. I ran nothing in Studio.

## Problems

| # | Severity | Where | Problem | Fix |
|---|---|---|---|---|
| 1 | high | `PetFuseService.luau:219` (M4) | The fuse protects equipped pets, then calls `EquipBestPetsNow`, which throws the player's own team out by income. The next fuse eats those pets. Run: 4 equipped Tier V Lucky Aura pets with low income and 9 stronger spares. After fuse 1 all 4 are unequipped, after fuse 2 (1.1 s later) all 4 are gone. | Do not rebuild the team. The fuse no longer frees equip slots, and `AddPet` already uses an open one, so `SyncProfileNow` is enough. |
| 2 | high | `reconcileProfile` in PAES (M3 of the audit) | `CurrentStreak` and `BestStreak` are saved but never copied on load. Since S8 the streak raises odds, and Streak Restore is a Robux product (id still 0). Run: streak 5 (1.75x), lost, restored through the receipt function, rejoin: streak 0, luck 1x. | Copy both with `readWholeNumber`. Add a rejoin check. |
| 3 | medium | PAES:1894 (S14) | For a HUGE pet `Chance` is the chance of the base pet, and the new hatch card prints it as "1 IN N" (`HatchDirector.luau:318`). Run: "HUGE RGB Gamer Bunny" was sent with 0.167. A HUGE is 0.25 %, at most 1.5 %. That breaks "shown odds = real odds". The contract (1.6) describes this value, so change it too. | Let `RollHugeAndSecret` return the HUGE chance as it does for SECRET, and send HUGE chance x base chance. Or send nil for HUGE. |
| 4 | medium | `src/client/UI/EggHatchOverlayController.luau:88-97` (S14) | The client half is missing. `Source` is read nowhere, so a fuse and a bought Exclusive Egg still play the egg of the pet's rarity. When the server sends no `Chance` because nothing was rolled, the client fills in the egg odds. Run (server) and read (client): fusing Patrik Emperor sends `Source = "Fuse"`, no chance; the client would show 0.13. | Pass `Source` on. Show odds only when the server sent them. Give Fuse and Exclusive their own show. |
| 5 | medium | PAES:2781 (S12) | Claiming the 30 or 90 pet Index reward now replaces the whole team instead of filling the new slot. The old code left the team alone because the call was refused. Run: team1-4 equipped, after the claim spare2-6. Together with problem 1 the removed pets can then be fused away. | `fillOpenPetSlots(profile, getEffectiveMaxPetSlots(player, profile))` and `refreshPlot`. |
| 6 | medium | `server_fixes.md` | It says all listed bugs are fixed, but does not say which confirmed audit bugs were left out. Read: S5 (free wheel spin on join, rated high; `DailyWheelService.luau:189` still reads nil as ready), S6, S7, S10, S13, S18, S20, S21, S24, M3, M5, M9, M11 and M12 are unchanged. | Add an "Open" list with a decision for each. Fix at least S5 and S7. |
| 7 | low | `ExtractionService.luau:221-229`, `BounceAndEggService.luau:974` (S8) | The Endless bonus sits on the player, not on the egg, and is only cleared by an extraction. Lose the egg, pick up a stolen or sky egg, and that egg gets the bonus. This had no effect before S8. Run: a Common egg assigned after the loss was saved with weight x4 and HUGE x4. Endless starts at 75,000 studs, so few players reach it. | Clear the three attributes in `ClearCarriedEgg` and before a steal or sky pickup. |
| 8 | low | `PetVisualBuilder.luau:721` | The hatch show looks for the model of "Huge Cyber Patrik" (`BaseName`), the meadow, buddy and portraits for "Cyber Patrik" (`GetBasePetName`). The briefs use the full name. Both Huge exclusives would keep the old look outside the show once their models exist. | Try the full name first, then the base name. |
| 9 | low | `server_bugs.luau` | S22 and S23 fail on old code only because a function is missing, so they do not show the old bug. S16 fails there only because of `BaseName` (the README says so). M4 fuses once and S12 uses identical pets, so problems 1 and 5 pass unseen. No check sends the two incubator remotes. | Fuse twice in M4, use a hand-picked team in S12, compare the arrow with the spawn pad in S22, fire the remotes in S19. |
| 10 | low | docs | `server_fixes.md` still says that nothing was playtested. `docs/tasks.json` and `docs/PUPUPOMPPU_SPEC.md` do not mention M18, which `AGENTS.md` requires before a merge. | Update them in the final pass. |

## Could not refute

| Id | How I tried |
|---|---|
| S1 | Read all paths that add a pet. Every one checks the space first; the egg stays in its saved slot. |
| S2 | Read receipt, credit and prompt paths. Nothing yields between reward and receipt mark. The same receipt twice gives one credit (existing check). A negative credit in a save becomes 0. |
| S3, S15, S16 | All 4 SECRET and 9 exclusive names keep their full name on load and give no Index credit. |
| S4, S9 | Mixed bag of 2 gift and 2 heist Epic eggs: 5x egg first, then the 1x egg, then the gifts without heist data. A broken `HeistEggs` list cannot create eggs. All changes of `EggInventory` go through PAES. |
| S8 | Values reach the roll. Real maximum is 1.75 x 4, below the limit of 10. The paid odds text for the events matches. |
| S11 | Two fuses in one moment use 5 pets. |
| S17 | With pass ids set: no pass 8 -> 4, failed Roblox check keeps 8, owned pass keeps 8, gifted pass keeps 8. |
| S19 | NaN, infinity, 0, -1, 4, 7, 1e300, strings, tables and booleans through both remotes: no error, no lost egg. Five claims in one frame open one pet. The hatch show also switches prompts off while it runs. |
| S22, S23 | Read. The path is the one PAES itself uses for plots; the uid has a counter. No code depends on the old uid prefixes. |
| M1 | Owned pass, three rejoins: the timer is not cut. |
| M2, M6, M7, M8, M10, V2, V8 | Read, plus the existing checks. The client shows `AccentColor` and the new "Incubator" notices. |

## Other checks

- **main**: no line that main added since `25db3d9` was removed from the changed files. `Settings` is still loaded and survives a save by either service. The new Home window uses the place and claim remotes the way the server now expects.
- **Two writers**: a save made only by `MonetizationProfileService.SaveNow` keeps `HeistEggs`, credits and settings.
- **reconcileProfile**: compared with every field of the profile, pet and incubator types. Only `CurrentStreak` and `BestStreak` are missing.
- **Tests**: 33 of 33 on this tree, 0 of 33 on HEAD. `server_bugs.luau` put back a filled test profile without any difference.
- **Static**: stylua and selene are clean on the changed server and shared files. The normal type check cannot follow this repo's `require` casts, so I also checked a copy without them: no new type errors against HEAD in these files.

## Not checked

Studio, two players, real DataStores, real purchases, the look of any message on a phone, and the rejoin race (S6).
