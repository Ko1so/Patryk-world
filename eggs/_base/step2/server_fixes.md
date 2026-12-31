# M18 step 2: server bug fixes

Source: `eggs/_base/step1/bugs_server.md` (S and M ids), `bugs_client.md` (V ids, C5) and the review in `review_server.md`. Compared with `25db3d9`.

**State:** the bugs under "Fixes" are fixed in code. The audit bugs that are not fixed are under "Open", each with a decision.

**Tests:** `sh eggs/_base/tests/offline.sh` gives 52 of 52 on this branch, 1 of 52 on `25db3d9` (`ODDS`: it guards the odds and is not a bug) and 2 of 52 on main at `c28137a` (also `S22`, fixed there too). This runs **outside Studio** (Lune, stand-ins for Roblox objects). In a real playtest the 30 checks of `server_bugs.luau` gave 30 of 30 on the merged code; that run was done by another agent and is recorded in `EGG_PROGRESS.md`. It was before the six fixes A to F below, and `M1` has been rewritten since. The 22 checks that only exist in `offline.luau` have not run in Studio.

`PAES` = `src/server/Services/PlotAndEconomyService.luau`. Other services are in `src/server/Services/`.

## Owner should know

1. **S8 raises real odds.** The Hot Streak (up to 1.75x) and Endless Space bonuses that the game already advertises now work: weight and mutation chance, HUGE and SECRET chance. Base odds are unchanged. The five Streak Restore products (Robux) therefore influence a random result. They now have an odds text, show it before the checkout, and are **no longer offered to players who may not buy paid random items**. The comments in `DevProductConfig.luau` that call them "0% RNG" are out of date.
2. **The Streak Restore checkout could never open with real product ids.** The old code looked for a function that does not exist. It only worked in Studio, where products are free. Fixed, but not tried with a real purchase.
3. **S9 lowers what some eggs could roll.** Epic and higher eggs from the wheel, gifts and packs no longer get heist mutations, HUGE or SECRET when they went through the bag. That was a side effect of the bag, and shown nowhere.
4. **HUGE pets show a smaller chance.** The reveal said "1 in 6" for a pet that is far rarer. It now shows HUGE chance x chance of the base pet.
5. **S2 adds a saved credit.** The player is told in a message, but no button shows the credit (client UI was not part of this job).
6. **M4 changes a habit.** The Fuse Machine now needs 5 spare pets. The message says "unequipped".
7. **S7:** when a save does not load, the player can still run, but cannot place, open or buy eggs, pay with Robux or spin the wheel until they rejoin.
8. **A jump through the Mythic ring now brings home the egg it showed (A).** Before, touching the ring's egg gave a Mythic Egg at once and the better egg of that jump was lost.
9. Eggs that were bagged before this update have lost their gate bonus already; it was never saved. Streaks that were lost in a rejoin before this update are gone too.

## Saved data

| Field | Old saves |
|---|---|
| `HeistEggs` (list of `{ Rarity, Count, Data }`) | Missing: bagged eggs that the shop does not sell become heist eggs without data, which is exactly the rule they had. Counts are cut to `EggInventory`, so a broken list can never create eggs |
| `Incubators[slot].StreakWeightMutationMult`, `EndlessWeightMult`, `EndlessHugeSecretMult` | Missing: no bonus, as before |
| `Incubators[slot].FastHatchApplied` | Missing: the egg counts as not shortened, so a pass owner gets half of the time that is left once. Main halves it on every join |
| `InstantHatchCredits` | Missing: 0 |
| `CurrentStreak`, `BestStreak` | Were saved but dropped on load. Now copied as whole numbers; missing or broken: 0 |

`EggInventory` still counts every egg, so the client and the tutorial read it as before. All fields are copied in `reconcileProfile` (PAES) or `MonetizationProfile.ReconcileInto`. Both services that write the profile write the same live table, so neither can drop them. Existing pet uids, rarities, cash and counts are not changed on load.

If a player goes back to a server that still runs the old code, that server drops `HeistEggs` and the streak, and the bagged eggs fall back to the old rule. No egg is lost.

## Fixes

### S1: a full bag destroyed the pet
`hatchEgg` (PAES) checks the bag before anything is rolled. When it is full the egg stays closed in its incubator and the player reads "PET BAG FULL (96/96)! Your egg is safe. Fuse, feed or breed pets to make room." This is the smallest safe choice: the egg is already saved in its slot, so it survives a rejoin and needs no mailbox. The auto-sell branch is gone. The server has no multi-open, so there is nothing to split. Packs and rewards already refuse a full bag in `CanGrant`.

### S2: Instant Hatch All skipped incubators 4-6
`finishAllIncubators` (`DevProductService`) goes through all saved incubators. If nothing is left to finish, the purchase becomes `InstantHatchCredits += 1` in the same write as the receipt, so a repeated receipt cannot add a second one. The next press uses the credit instead of opening the checkout (`UseCredit`).

### S3 / C1: two spaces in pet names
The hatch trims the gate prefix and adds one space; the prefixes in the config are unchanged. On load, `cleanPetName` collapses spaces in pet names and collected names, so broken pets get their model and odds back.

### S4: the gate bonus went to the wrong pet
A bagged heist egg keeps its data in `HeistEggs` (`bagHeistEgg`, `takeEggFromBag`). It goes back into the incubator with the egg, best gate first. The queue and the watcher in `ExtractionService` are deleted, so no pet is renamed or re-rated after its reveal.

### S5: a free wheel spin on every join, or after a DataStore error
`DailyWheelService`: no stored time means "not loaded" and the free spin is refused with a message. A failed load is tried 3 times and then stays "not loaded" for the session. Nothing is used up before a profile that gets saved is there. The new cooldown is saved with 3 tries.

### S7, M9: hatching on a profile that is thrown away
After a failed load every plot action is refused and answered with "Your save did not load! It is safe, but nothing you do now is kept. Please rejoin!" (`ProgressionNotice`, `Kind = "SaveNotLoaded"`); the same message comes at the join. `MonetizationProfileService.Attach` asks `PlotAndEconomyService.DidLoadFail`, so purchases stay off and its save can no longer write the stand-in over the real profile.

### S8: Hot Streak and Endless Space did nothing in the hatch
`ExtractionService` already sent the values; they are now part of the heist data (limited to 1..10) and used in `hatchEgg`: weight = streak x endless, mutation = streak, HUGE and SECRET = endless (their caps still apply). `PetMutationConfig` takes the luck as an argument.

The Endless bonus belongs to the egg of that launch. `setEndlessRunBonus` (`BounceAndEggService`) clears it whenever the player gets another egg, so a stolen egg or a sky egg after a lost run does not inherit it.

Odds text in `PaidOddsConfig`: the paid events say "A Hot Streak raises these chances, up to 1.75x". The five Streak Restore products list the weight, mutation and space egg chances with and without each streak they can bring back, and what the player gets instead when the offer is over before the purchase arrives. Chances come from `PetMutationConfig.MutationChances` and `WeightTiers`, the same numbers the rolls use.

### S9: the same egg had different odds from the bag
`FromHeist` now means "this egg has heist data". The event of the run counts; the event at hatch time is only used for eggs from before this update, which have no gate tier.

### S11: a double press fused twice
`PetFuseService`: one try per second and player. The bag is always synced with `SyncProfileNow`, which has no cooldown. `AutoEquipped` is read from the team.

### S12: Index rewards with a pet slot did not sync
`ClaimIndexMilestone` puts the best spare pet into the new slot and syncs. The pets the player picked stay equipped.

### S14: the reveal message could not say what was opened
`BuildHatchPayload` builds the message from the stored pet for every sender, `FireEggHatched` sends it. New fields: `Source`, `EggId`, `Uid`, `SlotIndex`, `BatchId`, `BatchIndex`, `BatchSize`, `Chance`, `BaseName` (`docs/CONTRACTS.md` 1.6). The sources in the code are Incubator, Instant, Shop, Reward and **Fuse**. "Extraction" does not exist: an extracted egg always goes to an incubator or the bag. No overflow field is needed because of S1; `SoldForOverflow` and `SellValue` stay as `false` and `0`. Pets are saved in the profile and synced before the message.

`Chance` of a HUGE pet = chance of the base pet x HUGE chance of that roll. `nil` means nothing was rolled, and the client must show no odds then.

### S15: wrong "new pet" and Index credit
`discoverPet` (PAES) is the one rule: new = no variant of the pet was collected. Every variant marks its base pet; a SECRET marks only itself. Old saves are repaired on load in the player's favour. Index credit that old SECRET hatches gave by mistake is not taken away.

### S16: SECRET pets
They keep the real rarity of their egg and send `IsSecret`; "Secret" is never saved as a rarity. The old code already did that. New are the own `BaseName` and the real chance (chance of a SECRET / number of SECRET pets).

### S17: bonus slots were emptied on every rejoin
The load keeps up to 4 more pets than the player may have, because gamepass ownership is not known yet. `trimEquippedPets` cuts the team when Roblox has answered for every pass. If the answer fails, nothing is unequipped. See D for the +4 slots pass.

### S18, one of three parts: Phonk odds at the Mythic Gate
Phonk Overcharged was shown as 25 %. At the Mythic Gate with 1 shield or less, Void Touched is rolled first, so it is 16.25 % there. The text now has a row for it. No odds changed. The rest is under "Open".

### S19: the key did nothing and did not say why, or placed an egg
- `RequestClaimIncubator` only opens, `RequestPlaceEggInIncubator` only places. The prompt still does both.
- After a hatch the prompt ignores that incubator for 3 seconds, so a second press places nothing.
- Every refusal sends `ProgressionNotice` with `Kind = "Incubator"`: not your plot, in a run, not ready with the time left, empty, occupied, no eggs, locked, bag full. Only the 0.25 s spam limit and the 3 second lock stay silent.

### S20: save bookkeeping
A failed autosave is tried again at the next autosave. At shutdown all players are saved at the same time instead of one after another.

### S21: text for a purchase that waits for space
Now "Your purchase is safe but not delivered yet. Free up pet space, then rejoin to receive it!". The same text shows when only the save failed.

### S22: tutorial arrow
`FTUEService` looks in `Lobby.Plots`.

### S23: pet uids could repeat
`NewPetUid` (PAES) adds a counter and is used by hatches, rewards and fuses.

### S24, one of two parts: silent refusals in the restock shop
Buying during a run, a rotated item, a profile that is still loading and a refunded purchase now say so.

### M1: Fast Hatch halved the timers on every join
Fixed with a mark on every egg, see C. The unlock callback gets `isNew` (`GamepassService`): true for a purchase or a gift that arrives now, false for a pass found on join. Only the +4 pet slots use it now (D).

### M2, M8: HUGE reveal
The message shows the income the pet really has and no weight for HUGE and SECRET, and neither does the server banner. The saved weight and cash are untouched.

### M3: the Hot Streak was lost on every rejoin
`reconcileProfile` copies both fields. `HotStreakService` also remembered 0 when something asked for the streak before the profile was loaded; it no longer does. A streak bought back with Robux survives a rejoin.

### M4: fuse ate equipped pets
`PetFuseService` skips equipped pets and the Active Buddy, uses the weakest by real income, and keeps the best trait together with its tier. After a fuse the team stays exactly as the player picked it; the new pet only takes a free slot.

### M6: new slots got the wrong pet
Every automatic pick goes through `getPetsByIncome` (real income): new slot, gamepass slots, "equip best", old saves without a team.

### M7 / V3: "Prismatic Hare" looked like a gate pet
`PetVisualBuilder` cuts the name with `EggConfig.GetBasePetName` and looks only at the part in front.

### M10: reward pets blocked the player's key
`RewardGrantService` stores pets with `AddPet`, which equips them at once. The delayed equips are gone.

### M11: a Heist Pass purchase could land on the old season
The three products are not delivered while the old season is still open because an earned pet does not fit. Roblox offers the receipt again on the next join or purchase.

### V2, V8: banner colour and sign
The server banner sends `AccentColor`. The sign says "READY TO HATCH!".

### C5: camera shake
`CameraEngine`: a new shake is compared with what is left of the old one. Shake and zoom do nothing when `GuiService.ReducedMotionEnabled` is on.

## Fixes after the merge with main (`c28137a`)

### A: a sky egg without a jump
True. `Pupu_RequestPickupEgg` and the touch of a ring egg only looked at where the character is, and the client moves its own character. `AntiCheatService.ValidateEggPickupHeight` did not help: it allowed 20,000 studs to everybody. Check `SKY-EGG`.
- No client code ever sent the remote, so it is gone from `Remotes.luau`, the service and `docs/CONTRACTS.md`. The dead height check went with it (`ValidateEggPickupHeight`, `LegUpgradeConfig.GetMaxReachableY`, `GameConfig.AntiCheatHeightTolerance`).
- The touch stays, for honest players. The only way up is the launch, straight through the middle of the rings. So the one ring egg a player can reach is the Mythic one; the others hang 46 studs and more to the side.
- `TryPickupSkyEgg` now needs a launch of the server that is up there by the server's clock (`SkyBiomeConfig.GetAscentAltitude`, the curve the client flies). The ring's egg does not replace the egg of the jump: the better one comes home with the normal claim at the top. Every jump that reaches the Mythic ring already gives a Mythic Egg or better.

### B: heights that were not true
True, and not only for Mythic. The typed `EggConfig` heights matched the real jump for none of the 19 eggs. For Festive, Brainrot, Legendary, Creator, Mythic, Cosmic and all ten space eggs the player was sent too low for a sure egg. Check `HEIGHTS`.
- `EggDef.MinY` is deleted. `SkyBiomeConfig.GetEggHeights` reads the heights from the biomes that the roll uses. The numbers of the biomes are unchanged, so no egg got harder or easier to get.
- The Index says for example "Jump to 1800 m to find the ..., or try your luck from 1450 m!". The spawn news says "MYTHIC EGG SPAWNED! JUMP TO 1800 M!".
- Other uses of the old number: only the height check that A removed.

| Egg | was told | sure from | chance from (as the next egg up) |
|---|---|---|---|
| Common | 150 | 0 | - |
| Rare | 360 | 340 | 130 |
| Festive | 500 | never | 340 |
| Epic | 660 | 600 | - |
| Brainrot | 780 | 860 | 600 |
| Legendary | 960 | 1150 | 860 |
| Creator | 1220 | 1450 | 1150 |
| Mythic | 1650 | 1800 | 1450 |
| Cosmic | 2150 | 3200 | 1800 |
| Space eggs | own area | next area (Patrik: 75500) | own area |

Common, Rare and Festive are sold in the shop, so the Index shows their price and not a height.

### C: Fast Hatch, exactly once per egg
Half true. The reported bug (a gifted pass halves again on every join) was already fixed by M1. But `isNew` missed three cases: an egg placed before Roblox had confirmed the pass, a pass bought outside the game, and a purchase that is reported twice. Check `FAST-HATCH`.
Every egg now remembers that the pass has shortened it (`FastHatchApplied`). `applyFastHatchPass` (PAES) runs when the pass is confirmed and when the save is loaded, and skips marked eggs. The factor comes from `GamepassService.GetHatchTimeMultiplier`.

### D: the hand-picked team and the +4 slots
Half true. A full team and a failed answer from Roblox already worked (S17). A team with open slots was filled with the best pets on every join, for gifted passes always and for bought ones whenever the answer came after the save. Check `PET-SLOTS`. Open slots are now only filled when the pass is new. After an API error the saved team stays, also in the next save.

Until Roblox has answered, the player could still shrink the team: a pet that was taken out could not go back in, and "Equip best" gave 4 pets. Now the pass slots that the saved team used (`savedPassSlots`, at most 4) stay usable until the answer. The Pets window counted slots by itself and refused before it asked the server, so the server now sends the number in the attribute `PetSlots`, and `HubState.GetMaxPetSlots` reads it.

### E: odds that the server did not send
True. `EggHatchOverlayController` made up a chance from the pet's name, so a fused pet was shown with the odds of an egg. It now shows only `Chance` from the server. `Source` says where the pet came from; `Shop`, `Reward` and `Fuse` pets are not rolled and have no chance. Every rolled pet has one. One of them was wrong: a HUGE pet from a pack was sent with the chance of its base pet. `RewardGrantService` now multiplies it with the HUGE chance of the pack. Check `SHOWN-ODDS`.

### F: exclusive pets without their model
True. `PetVisualBuilder.Build` cut "Huge" off "Huge Cyber Patrik" and "Huge Banquet Kapustochka" and found nothing. It now looks for the full name first (with the new name from `PetRenames`), then for "Huge" plus the base name, which an Overclock evolution leaves apart ("Huge Dark Matter Cyber Patrik"), then for the base name. `Hatch.BaseName` is the name that was found, so the idle motions match. The parameters of `Build` are unchanged. Check `PET-MODEL`.

An exclusive pet that was evolved before M18 kept its old name ("Huge Golden Kapustochka Emperor"), because `PetRenames.Current` only compares the end of a name. `EggConfig.GetCurrentPetName` now handles this too; the load and `PetVisualBuilder` use it. It is not in `PetRenames.luau`, because `pets_to_config.py` writes that file. Checks `RENAMES` and `PET-MODEL`.

## Open

| Id | What is wrong | Decision |
|---|---|---|
| S6 | No session lock. After a quick rejoin the new server can read the save before the old one has written it, and later overwrite it | **Later, own task.** A lock inside `UpdateAsync` can lock players out when it is wrong. It needs a published test place with two servers |
| S7 rest | The message about a failed load is a toast that goes away. The audit asks for a notice that stays on screen | **Later.** Needs client UI. Until then every refused action repeats the message |
| S10 | "Space Jump Luck" from the Luck Elixir, the Index and Lucky Aura does nothing for space jumps | **Owner decides.** The fix raises the odds of space eggs. The other way out is to change the three texts |
| S13 | Extra Shield Potion costs 2,400 Cash and does nothing. The timed shop items are gone after a rejoin | **Owner decides.** Recommended: make it work on the player's own run (not on a stolen egg) and save the three values. It changes the difficulty of a run and the saved profile |
| S18 rest | SkyJumper Lv 50 gives a 10 % extra upgrade that the shown space odds leave out. Void Touched "1 shield or less" is always true for Common to Legendary eggs, which only have 1 shield | **Later.** The first needs a change in the launch message and in the client. The second is only a matter of wording |
| S24 rest | Stock limits of the restock shop start again after a rejoin | **Later.** Needs a saved field that is compared with the current cycle |
| M5 | The 18 % Radioactive chance of the "nuclear" gate can never happen, it is always 4 % | **Owner decides.** No gate has that name, and passing it on would raise odds. The shown odds say 4 %, which is what players get |
| A rest | The sign at the Mythic ring (`JumpAndSkyWorldBuilder`) and the lobby board (`updateMythicLobbyBoard`) still say Y=1650 | **Ko1so**, who owns both. `LobbyLayoutService` already rewrites boards to 1850, the height of the ring. A sure Mythic Egg starts at 1800 |
| D rest | While Roblox does not answer, an owner of the +4 pass whose saved team was not full can use only as many slots as that team had, for example 6 of 8 | **Accept.** The server cannot know more before the answer. Nothing is lost, and all slots are there once Roblox has answered |
| E rest | A fused pet has no chance, so its show has the lowest tier of its egg | **Hatch show owner.** `HatchDirector` could use the rarity when `Chance` is missing |
| M12 | Players with auto-collect get their whole profile every second | **Later.** Performance only. The client must first accept a message with only the Cash |

## Not tested

- S5, S7, S20, M3, M9, M11, Endless and Streak Restore were only checked outside Studio. S18, S21 and S24 changed texts and were only read.
- No second player, no real DataStore, no real purchase.
- Most checks use a stand-in for `BounceAndEggService`; `ENDLESS`, `SKY-EGG` and `HEIGHTS` use the real one.
- A: whether a flying character really fires `Touched` on the Mythic egg was not seen in Studio. If it does not, the ring egg is only decoration, and the jump gives its own egg as always.
- B: the longer Index text was not seen on a phone.
- D: the number of slots in the Pets window was only read from `HubState` outside Studio, not seen on screen.
- F: with a made-up model pack. The real pack of the exclusive pets does not exist yet.
- The new messages were not seen on screen. The full-bag, failed-save and odds texts are long; check them on a phone.
- S6 and the wheel window of S5 need a published test place with two servers.
