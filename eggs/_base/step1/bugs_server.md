# Server bug audit: hatched pets and granted eggs

Branch `feat/m18-egg-hatch-overhaul`, HEAD `25db3d9`. Read-only code audit. **Nothing here was run in Studio**: every bug is proven from the code, every repro is written to be run later. Pet-name parsing (S3) was also checked with a Python port of `EggConfig.GetBasePetName` over all 124 real pet names.

Paths are relative to `src/server/Services/` unless they start with `src/`. `PAES` = `PlotAndEconomyService.luau`.

## Repro preamble (server, during a playtest)

Must run in the game's own module cache (a temporary Script in ServerScriptService, or `eval_server_runtime`). A command-bar style VM may `require` a second, empty copy of the services. UNVERIFIED which MCP tool shares the cache.

```lua
local S = game.ServerScriptService.Server.Services
local Plot = require(S.PlotAndEconomyService)
local p = game.Players:GetPlayers()[1]
local prof = Plot.GetProfile(p)
local idx = Plot.GetPlotIndex(p)
local function ready(slot, rarity, extra) -- egg that can be hatched now
	local inc = prof.Incubators[slot]
	inc.Rarity, inc.StartedAt, inc.FinishesAt = rarity, 0, 0
	for k, v in extra or {} do inc[k] = v end
end
```

`InteractIncubator` has a 0.25 s cooldown shared with other actions: put `task.wait(0.3)` between calls.

## How a pet is made today

1. Egg enters the profile: `DepositExtractedEgg` (heist) or `AddEggToInventory` (shop, restock, wheel, playtime, promo, packs, admin event). First free incubator slot, otherwise `profile.EggInventory[rarity] += 1`, which is a **plain count with no metadata**.
2. `InteractIncubator` rolls weight, mutation, huge/secret, base pet; inserts the record; clears the slot; syncs; fires `PetHatched` on the bus; fires `Pupu_EggHatched`.
3. `RewardGrantService.addPet` (exclusive eggs, Forever Pack, Heist Pass) and `PetFuseService.tryFuse` insert a pet and fire the same remote.
4. Save: `SeasonPassService` handles `PetHatched` with `AddXP`, which calls `MonetizationProfileService.RequestSave`, a coalesced save 4 s later. Otherwise 90 s autosave or save on leave.

---

## S1 CRITICAL: a full bag destroys the pet, including HUGE / SECRET / 1-in-500
`PAES:1514-1541`, payload `1606-1621`.

The roll happens first. If `#profile.Pets >= 96` the pet is not stored and the player gets `eggDef.SellValueEstimate`, a flat price per egg. Pet weight, mutation, gate multiplier, HUGE and SECRET are all ignored. The egg is consumed, nobody is asked, there is no undo.

- Payload: `SoldForOverflow = true`, `SellValue = <flat>`, and still `IsHuge/IsSecret/Mutation/PetName` of the lost pet. The client therefore plays the full "SECRET PET!!!" show and then the sub-label "BAG FULL · AUTO-SOLD FOR +$X CASH!" (`src/client/UI/EggHatchOverlayController.luau:523-525`).
- `emitGameEvent("PetHatched")` is inside `if hatchedRecord` (1559), so no quest, mastery, pass XP, level XP or server banner either.
- The Index entry is still marked discovered (1488-1489).
- Paid eggs (Starter Pack, Mega Bundle) go through this path too. `CanGrant` only counts `Pet`/`InstantHatch` rewards, not `Egg`.
- Scale: The First Patrik earns at least 135,000 x 6 = 810,000/s; the sale pays 14,000,000, about 17 s of income.

Repro: fill the bag, then hatch.
```lua
while #prof.Pets < 96 do table.insert(prof.Pets, {Uid="x"..#prof.Pets, Name="Cloud Bunny", Rarity="Common", CashPerSec=4}) end
ready(1, "Patrik", {FromHeist = true}); local c = prof.Cash
print(Plot.InteractIncubator(p, idx, 1), #prof.Pets, prof.Cash - c, prof.Incubators[1].Rarity) -- true 96 14000000 nil
```
Fix: before any roll, if the bag is full, send a notice and `return false`; leave the egg in the slot. Delete the sell branch and the two payload fields' use.

## S2 HIGH (real money): Instant Hatch All ignores incubators 4-6
`DevProductService.luau:279` loops `1..GameConfig.MaxIncubatorsPerPlot` (= 3). Slots 4-6 exist (`GameConfig.IncubatorSlotCosts`, `RebirthConfig.MaxIncubators = 6`) and `CanBuy` (412) checks **all** of them. With eggs only in 4-6 the purchase is allowed, 49 R$ are taken, 0 eggs finish, and the notice says "INSTANT HATCH! 0 Egg(s) are READY". Product text says "finishes ALL active Eggs".
The same happens if the timers run out while the checkout is open: `Grant` returns true with `count == 0`.
Not live yet: `ProductId = 0`.

Repro (Studio runs the fake-receipt path): `prof.UnlockedIncubators = 4; for s=1,3 do prof.Incubators[s].Rarity=nil end; prof.Incubators[4].Rarity="Cosmic"; prof.Incubators[4].FinishesAt=os.time()+600`, then on the client fire `RequestPromptDevProduct` with `"InstantHatchAll"`. Slot 4 is unchanged.
Fix: iterate `profile.Incubators`. If nothing was left to finish, store a credit instead of silently consuming the purchase.

## S3 HIGH: heist pets from gates 2-5 get a double space in the name, which breaks their model, odds and reveal
`PAES:1478-1480` does `inc.TierPrefix .. " "`, but the prefixes already end in a space (`src/shared/Config/GameConfig.luau:197,210,223,236`; the portal attribute is a copy, `tools/Builders/EscapeTrackWorldBuilder.luau:5288`). Result: `"Golden  The First Patrik"`.

`EggConfig.GetBasePetName` strips `"Golden "` and is left with `" The First Patrik"` (leading space), which is not a pet. Verified in the port for all four prefixes. Consequences:
- `PetVisualBuilder` / `SpaceEggConfig.GetPet` returns nil, so **every space pet from a Silver+ gate is a plain bunny**, and will still be one after the GLBs are uploaded.
- `GetPetChance` is nil, so a 1-in-500 pet gets no "1 IN 500", no rare build-up, no drama.
- Fusing copies the broken base name on (`PetFuseService:150,189`). It is saved to the DataStore.
- Core pets keep most of their look because those checks are substring matches.

Repro: `ready(1,"Patrik",{FromHeist=true,GateMultiplier=2.25,TierPrefix="Golden "}); Plot.InteractIncubator(p,idx,1); print(string.format("%q", prof.Pets[#prof.Pets].Name))`
Fix: use the prefix as is (trim, then add one space). In `reconcileProfile` collapse repeated spaces in saved pet names and discovered names, or old saves stay broken.

## S4 HIGH: the gate bonus of a bagged egg is given to the next pet, whatever it is
`ExtractionService.luau:151-191` (watcher), `331-343` (queue).

When all incubators are full, `DepositExtractedEgg` drops the gate multiplier, prefix, tier, shields and event (only the count goes up). As a workaround `TryExtract` queues `{multiplier, prefix}` in memory, and a 0.5 s watcher applies it to the **next pet that appears in `profile.Pets`**, from any source.
- Wrong pet: a shop Cloud Bunny or a paid exclusive pet becomes "Prismatic ..." with 5x cash. The real heist egg later hatches with nothing.
- Stacks: if the next pet came from a slot that already had a 5x gate it becomes 25x. Only the name is checked for an existing prefix, not the rate. Farmable on purpose: fill the slots, bank a Mythic Gate egg, hatch the best egg.
- Reveal is wrong: the pet is renamed and re-rated up to 0.5 s **after** `EggHatched` fired. Screen says "CLOUD BUNNY +4/s", bag says "Prismatic Cloud Bunny +20/s".
- "Prismatic HUGE Golden X" names defeat `detectTierPrefix`, which only strips a leading HUGE.
- Queue is memory only: leaving loses the bonus.
- The `HUGE`/overflow case: a sold pet does not raise the count, so the bonus stays queued for something else.

Repro:
```lua
for s=1,3 do ready(s,"Common") end
local B, E = require(S.BounceAndEggService), require(S.ExtractionService)
local portal; for _,x in game:GetService("CollectionService"):GetTagged("ExtractionPortal") do if x:GetAttribute("PortalTier")==3 then portal=x end end
p.Character:PivotTo(portal.CFrame); B.AssignCarriedEgg(p,"dbg","Mythic",false); p:SetAttribute("EggPickedUpAt",nil)
print(E.TryExtract(p, portal)); task.wait(2)
Plot.InteractIncubator(p, idx, 1); task.wait(1)
print(prof.Pets[#prof.Pets].Name, prof.Pets[#prof.Pets].CashPerSec) -- Golden <common pet>, x2.25
```
(tag name comes from `Remotes.Tags.ExtractionPortal`; check it if the lookup is empty.)
Fix: save bagged heist eggs as records with their metadata and copy them into the slot in "Case 2". Delete the queue and the watcher.

## S5 HIGH: free wheel spin on every join (eggs up to Legendary)
`DailyWheelService.luau:189` uses `nextFreeSpinAt[player] or 0`. The value is loaded in `OnPlayerAdded` at Order 46. Join handlers run one after another and several yield (profile load at 15, `SpeedrunGhostService` GetAsync at 35), so for a while the profile exists but the cooldown is nil, which reads as "ready". Rejoin and fire `RequestSpinDailyWheel` early: a free spin each time. The later load can then overwrite the new cooldown with the old one.
- `loadNextSpinTime` returns 0 when GetAsync fails (73-79), so a DataStore error is also a free spin.
- Honest-player side: a spin before the profile is loaded shows a win, burns the 24 h cooldown, and `AddCash`/`AddEggToInventory` return without giving anything (return value ignored at 113-123).

Repro: temporary LocalScript that fires `RequestSpinDailyWheel` every 1.6 s from the first frame, on a published test place with API access (Studio without API access has no stored cooldown). Rejoin; one spin is accepted per join.
Fix: nil means "not loaded": refuse. On failed load refuse free spins this session. Require a loaded profile before consuming anything.

---

## S6 MEDIUM: no session lock; a quick rejoin can roll back the last hatch
`PAES:1149-1160` (plain `GetAsync`), `1192-1194` (`UpdateAsync` ignores the old value). No `JobId`/lock anywhere in `src/server`. If the new server reads before the old one has written, the new session starts from the older save and later overwrites the good one. The old server's write is late by design: leave handlers run in reverse order, and `SpeedrunGhostService` (35) waits for a `SetAsync` before `PAES` (15) starts saving. Also: an autosave that is still retrying after the player left can overwrite newer data; `MonetizationProfileService.SaveNow` guards against that (136), `saveProfileAsync` does not. Roblox's own purchase guide assumes session locking (creator-docs, `cloud-services/data-stores/player-data-purchasing.md`).
Race: reasoned from code, not observed.
Fix: lock with JobId + timestamp inside `UpdateAsync` on load, release on leave; until then at least compare a save counter in the transform and abort when the stored one is newer.

## S7 MEDIUM: after a failed load the player hatches on a throwaway profile and is not told
`PAES:1173-1179, 2145-2147, 2745`. Correct: the real save is never overwritten. Wrong: the player gets a default profile, can hatch and buy for the whole session, everything is thrown away on leave. `PurchasesUnavailable` is only read on the server when a Robux buy is tried; no client code reads it. CLAUDE.md requires telling the player.
Fix: persistent on-screen notice, and refuse `InteractIncubator`/shop buys while the flag is set (or retry the load).

## S8 MEDIUM: Hot Streak and Endless Space bonuses never reach the hatch
`ExtractionService:316-319` passes `StreakWeightMutationMult`, `EndlessWeightMult`, `EndlessHugeSecretMult`, `EndlessDeepSpaceTiers`. `HeistDepositMeta` (`PAES:1308`), `DepositExtractedEgg` and `IncubatorSlot` have no such fields, so they are dropped. The streak popup sells "+N% Weight/Mutation Luck" (`src/client/UI/StreakRestorePopupUI.luau:132,251`) and Streak Restore is a Robux product. In reality the streak only multiplies the space-egg luck. `RollMutation` uses no luck at all.
Fix: store them on the slot and use them in `RollWeight`/`RollMutation`/`RollHugeAndSecret`, or change the text.

## S9 MEDIUM: odds of the same egg depend on whether an incubator was free
`PAES:1652`: an egg placed from the bag gets `FromHeist = not IsShopPurchasable(rarity)`.
- Paid/wheel/playtime Epic+ egg, free slot: `FromHeist=false`, no mutation/HUGE/SECRET. Same egg via the bag: `true`, so 4% Radioactive, 0.25% HUGE, 0.08% SECRET. `PaidOddsConfig` discloses neither, and HUGE/SECRET odds are shown nowhere in the client.
- Heist Common/Rare/Festive egg via the bag: `false`, loses its mutation chance.
- Heist egg via the bag loses shields, gate and event: no VoidTouched, no event mutation, even though the paid Meteor Shower disclosure promises 20% for "Heist eggs extracted during the event".
- Opposite: a heist egg without a stored event uses the event live **at hatch time** (1466-1467), so old eggs can be saved up for an event.

Fix: same record-based bag as S4; carry `FromHeist` explicitly.

## S10 MEDIUM: luck that is sold as "Space Jump Luck" does nothing for space jumps
`BounceAndEggService:1308` uses shoes + `GamepassService.GetLuckBonus`. The providers are friends, global event and personal luck only. Never read there: `LuckElixirUntil` ("+35% Space Jump & Sky Egg Luck", 1,800 cash), Index milestones ("+10% Permanent Space Jump Luck!"), Lucky Aura trait ("+12% Space Jump Luck"). They only affect HUGE/SECRET on Epic+ heist eggs (`PAES:1447-1451`). The attributes `IndexLuckBonus`/`TraitLuckBonus` are written and never read.
Fix: register one bonus provider that adds the three.

## S11 MEDIUM: fuse eats 5 pets per key press; a double press eats 10 and leaves a stale bag
`PetFuseService:89-247`. `fuseLocks` is set and cleared without a yield, so it never blocks anything. The prompt has `HoldDuration = 0` (`LobbyPlazaUpgradeService:174`), and the remote has no rate limit. No confirmation. Equipped and high-level pets can be eaten because sorting uses raw `CashPerSec` without the level bonus.
The only sync is `EquipBestPets` (210), which has the shared 0.25 s cooldown. If any action happened less than 0.25 s earlier it returns false: no profile sync, not marked dirty, and the payload still says `AutoEquipped = true`.
Repro: 10 unlocked Common pets, call `TryFuse(p,"Golden")` twice in one frame: 8 fewer pets, client bag shows only the first fuse.
Fix: real cooldown (about 1 s) or hold-to-fuse, call `SyncProfileNow` after the change, compute `AutoEquipped` from `EquippedPetUids`.

## S12 MEDIUM: claiming the 30- or 90-pet Index reward does not sync
`PAES:2497` consumes the action cooldown, then `2530` calls `EquipBestPets`, which checks the same cooldown in the same frame and always returns false. So no sync, no dirty flag, extra slot not filled. The 15/45/64/All rewards use the other branch and work.
Fix: split the body of `EquipBestPets` into an internal function without the cooldown.

## S13 MEDIUM: Extra Shield Potion is charged and does nothing; all timed items vanish on rejoin
`PAES:2593-2597` sets `BonusHeistShields`; no code reads it (`AssignCarriedEgg` uses `eggDef.ShieldCount` only). 2,400 cash for nothing, and buying a third at the cap of 2 is also charged. `LuckElixirUntil` and `LaunchEspressoUntil` are attributes only, so they are lost on leave.
Fix: add and consume the bonus in `AssignCarriedEgg`; keep the three values in the profile.

## S14 MEDIUM: the payload cannot describe what is being opened
Fields sent: PetName, Rarity (of the **egg**), CashPerSec, IsNew, AutoEquipped, SoldForOverflow, SellValue, WeightKg, WeightLabel, Mutation, IsHuge, IsSecret.
- No source and no egg id. Exclusive Egg, Heist Pass and fuse all open "the egg of that rarity": a bought Exclusive Egg shows a Creator or Cosmic egg; a fuse shows an egg hatching.
- No pet uid, chance, base name, tier or gate multiplier. The client guesses odds from the name, which fails with S3 and for exclusive pets (their 50/30/14/5/1% are never shown on reveal).
- `RewardGrantService:88` always sends `AutoEquipped=false`, then equips 0.35 s later: the screen says "ADDED TO PET BAG!". The delayed equip is also dropped silently if the player acts within 0.25 s, because it shares the action cooldown.
- `WeightLabel` is sent by two of three senders and dropped by the client (`EggHatchOverlayController:1115-1127`).

Fix for the rebuild: one server function builds the payload from the stored record: `Source`, `EggId`, `PetUid`, `BaseName`, `TierPrefix`, `Chance`, `IsNew`, `AutoEquipped`.

## S15 MEDIUM: "new pet" and Index credit are wrong
- SECRET: `PAES:1477,1488` still rolls a normal pet and marks it discovered. The player gets Index credit for a pet they never had, and `IsNew` depends on that unrelated pet, so a first SECRET can say "not new".
- First HUGE or Golden variant of a known pet: `IsNew=false`.
- Fuse and rewards compare the full name: "Golden Cloud Bunny" says NEW although the Index does not move.
- A pet first won as "HUGE X" (Forever Pack) counts in the Index, but the next plain X is announced as new.

Fix: define `IsNew` once as "base pet not in the Index", plus a separate `IsNewVariant`; do not mark a base pet for SECRET.

## S16 MEDIUM: the four SECRET pets are only names
`src/shared/Config/PetMutationConfig.luau:181-186`.

| Name | Look today (`PetVisualBuilder:584-596`) |
|---|---|
| Secret Golden Patrik | gold metal recolour of the generic bunny |
| Secret Kapustochka Emperor | green/gold recolour; **identical match** to the paid "Huge Kapustochka Emperor" |
| Secret Phonk Sovereign | purple recolour |
| Secret Void Bunny | black recolour |

No definition, no rarity (they carry the egg's: "Epic"), no odds, no Index entry, no own model. Accessories come from the egg's rarity, so the same SECRET looks different per egg. All are shown at HUGE scale because `RollHugeAndSecret` returns `isHuge=true` with `isSecret`. Income is the hidden base pet's multiplier x 4.
Fix: a `SECRET_PETS` table (id, name, rarity "Secret", model, cash, odds text), added to the Index.

## S17 MEDIUM: pets in bonus equip slots are unequipped on every rejoin
`PAES:389` clips the saved team to `MaxEquippedPets`, without the Index (+1, +1) and gamepass (+4) slots. The gamepass callback refills by best rate; the Index slots are not refilled by anything.
Fix: clip to `MaxPetEquipSlots + 6` on load and trim with `getEffectiveMaxPetSlots` afterwards.

## S18 LOW: shown and rolled odds differ in small cases
- SkyJumper Lv 50 adds a 10% extra upgrade (`BounceAndEggService:1328`) that is not in the payload's odds. If it steps past a sure egg, `GetRollResult` treats the egg as certain.
- PhonkOvercharged is disclosed as 25%, but at the Mythic gate with at most 1 shield it is rolled only after the 35% VoidTouched roll: 16.25%.
- VoidTouched "clutch (<= 1 shield left)" is always true for eggs that have only 1 shield: Common to Legendary.

## S19 LOW: E does nothing without saying why, and a second E places the best egg
`PAES:1410-1428, 1435, 1638` all return false silently (cooldown, not your plot, not ready, locked slot, empty bag). After a hatch the same key 0.25 s later takes "Case 2" and incubates the highest-rarity egg from the bag; the client never sends a rarity, so the player cannot choose.
Fix: separate claim and place actions, short server lock after a hatch, one notice remote with a reason.

## S20 LOW: save bookkeeping
Autosave clears `dirtyPlayers` before the write and ignores the result (`PAES:2125-2126`). Shutdown saves players one after another (`2765-2769`) with up to 3 tries each inside a 30 s window; CLAUDE.md asks for parallel.

## S21 LOW: "Free up pet space or rejoin to receive it!"
`DevProductService:176`. Freeing space alone does not deliver the purchase: Roblox calls `ProcessReceipt` again on the next join (comment in creator-docs `production/monetization/developer-products.md`). Fix the text, or keep the pending receipt and retry when space frees up.

## S22 LOW: tutorial arrow for "Hatch your first pet" points at the spawn pad
`FTUEService:150` looks for `Lobby.Plot_N`; plots are in `Lobby.Plots` (`PAES:848`, `LobbyWorldBuilder:1633`). The lookup is always nil and falls back to the spawn position.

## S23 LOW: pet uid can repeat
`PAES:1517`: `userId_second_rand(1000-9999)`. Two hatches in the same second collide 1 in 9,000; equip, lock and consume then hit both. `RewardGrantService.nextUid` already has a counter; reuse it.

## S24 LOW: restock shop
Refusal messages from `BuyItem` are discarded by the remote handler (`RestockShopService:223-226`): buying during a run or a rotated item does nothing visible. Stock limits are per server session, so a rejoin refills them.

---

## Checked and fine

- **Spam / double hatch**: the slot is cleared in the same frame as the roll, no yield in between. A second call finds an empty slot.
- **Double charging on eggs**: `handleBuyEgg` and `BuyItem` check, charge and grant without a yield; `BuyItem` refunds if the grant fails.
- **Leaving or dying mid-hatch**: the pet is in the profile before the remote fires; no character is needed; the overlay survives respawn. Saved about 4 s later through the Heist Pass XP hook, or on leave.
- **Receipts**: receipt id and reward are set in the same frame and saved in one write; `PurchaseGranted` only after the save.
- **Inventory limits**: exclusive eggs, Forever Pack and pass pets all go through `CanGrant` at prompt **and** at grant time. No path stores more than 96 pets.
- **Pet odds**: roll and display use the same `PET_CHANCE` table. 124 names, no duplicates, no prefix that turns one real name into another. Exclusive odds sum to 100 (asserted).
- **Space odds**: roll and ladder share `GetRewardLadder` (except S18).
- **Apex claim**: one claim per launch id; dying mid-launch gives no egg, on purpose, but silently.
- **Client cannot send** price, rarity to grant, plot or pet data that is trusted.
- **Auto-hatch / hatch-all / multi-hatch**: do not exist. "Fast Hatch & Auto" (badge "AUTO") is 2x speed + auto-collect cash. "Instant Hatch All" only finishes timers; each egg is still opened by hand.

## Not verified

No runtime test of any item. The rejoin race (S6) and the wheel window (S5) need a published test place with two sessions.

## Verification

Second, independent read of the code at `25db3d9`. Nothing was run in Studio. Name parsing (S3) was re-checked with a new Python port over 124 names. `docs/` was searched for each behaviour: none of the 24 is documented there as intended.

Result: **22 confirmed by code, 2 need a runtime test (S5, S6), 0 refuted.** Several details and 14 of the proposed fixes need a correction or an owner decision (S2, S4, S6, S8, S9, S10, S13, S15, S16, S17, S18, S20, S23, S24).

### Rules every fix must respect
1. `reconcileProfile` builds a new profile and **drops every field it does not copy**. A new saved field (egg records, credit, boosts, save counter, shop cycle) is lost on the next join unless it is added there or in `src/shared/Utils/MonetizationProfile.luau`.
2. `reconcileProfile` (PAES:284-290) **deletes pets whose `Rarity` is not a real egg rarity**. The client also drops such a hatch payload (`EggHatchOverlayController:1112`). Never store `Rarity = "Secret"`.
3. Two services write the same document: `saveProfileAsync` and `MonetizationProfileService.SaveNow`. A lock or counter must be in both.
4. These fixes change real odds or the saved profile, so the owner must decide: S4, S8, S9, S10, S13, S16, S18, S24, and the "credit" in S2.

### Verdicts
| ID | Verdict | Notes |
|---|---|---|
| S1 | confirmed | A code comment (PAES:1538) shows it was deliberate; docs do not mention it, and it breaks the CLAUDE.md rule that earned items survive. Fix is right. The notice must name the ways to free space: fuse, feed, breed (there is no delete or sell). |
| S2 | confirmed | `MaxIncubatorsPerPlot = 3` vs `RebirthConfig.MaxIncubators = 6`. Returning false on 0 eggs is not a safe alternative: Roblox docs say unresolved purchases are "not removed or refunded after the escrow period". The credit is a new saved field (rule 1). |
| S3 | confirmed | With two spaces 0 of 124 names resolve, with one space 124 of 124, for all four prefixes. Portals get the same prefix from `FriendBoostService:48`. Fix is right; it only repairs names. |
| S4 | confirmed | The rate is multiplied without any check (170-175); only the name is checked. Fix needs a new optional saved list. Keep `EggInventory` as the count, because the client and FTUE read it. Counts without a record keep today's rule. |
| S5 | needs runtime | Proven: nil and a failed `GetAsync` both read as "ready" (73-79, 189). Not proven: that a client can hit the window. Between profile load and cooldown load there are only two `GetAsync` calls, and a request sent too early burns the spin for nothing. |
| S6 | needs runtime | No lock exists and the transform ignores the stored value. Correction: `SpeedrunGhostService` only delays the save for players who have saved ghosts from the old parkour game. |
| S7 | confirmed | No client code reads `PurchasesUnavailable`. PAES has its own private flag (`loadFailedPlayers`); the block must use that one. |
| S8 | confirmed | `HotStreakService:4` also describes the bonus as weight/mutation luck. The code fix raises odds; changing the popup text does not. |
| S9 | confirmed | The comment at PAES:1651 assumes every bagged Epic+ egg is a heist egg; wheel, playtime, packs and admin eggs are not. The fix lowers what bagged paid eggs roll today and raises heist Common/Rare/Festive. |
| S10 | confirmed | Only three bonus providers exist: friends, global event, personal luck. The fix raises space-egg odds. |
| S11 | confirmed | Correction: the profile **is** marked dirty, because `PetHatched` gives level XP (`SyncLevelProgress`). Only the client bag is stale. |
| S12 | confirmed | Same frame, same cooldown, so always refused. The claim itself is not lost: the leave save writes it. |
| S13 | confirmed | No reader of `BonusHeistShields` in `src`. Consume it on the player's own run only, not on a steal. |
| S14 | confirmed | `Rarity` must stay a valid egg rarity in the payload; send `Source` and `EggId` as extra fields. |
| S15 | confirmed | The fix as written would never show NEW for exclusive pets, because they are not in the Index. Use the full name for them. |
| S16 | confirmed | See rule 2. Adding the four to the Index pool raises `Index_All` from 124 to 128 pets. Keep them in a separate Index section. |
| S17 | confirmed | `ClaimedIndexMilestones` is read after the clip (482 vs 389), so clip to +6 or move the block. Trim only when the pass check succeeded, or a Roblox error unequips paid slots. |
| S18 | confirmed | All three parts. Rolling the paid event first lowers VoidTouched in that case from 35% to 26.25%; the shield rule lowers it for Common to Legendary. Correcting the texts changes no odds. |
| S19 | confirmed | Also from the Home menu: `RequestClaimIncubator` on an empty slot places an egg, against CONTRACTS.md:20. |
| S20 | confirmed | Mild: passive income marks most players dirty again within a second. Re-mark only if `profiles[player] == profile`, or players who left leak. `PlayerDataService` (Order 10) also waits behind this loop at shutdown. |
| S21 | confirmed | Roblox docs: called again on rejoin **or on another product purchase**. The same text also shows when only the save failed. |
| S22 | confirmed | Fix is right. |
| S23 | confirmed | `nextUid` is local to RewardGrantService, so it must be moved to a shared helper. Do not change existing uids. |
| S24 | confirmed | Fix adds a saved field; `CycleId` must be compared on load. |

### Corrections to "Checked and fine"
- "Failed load never overwrites the real save" has a gap, see M9.
- "No prefix collisions" is true for `EggConfig`, not for `PetVisualBuilder`, see M7.

### Missed by the audit
- **M1 HIGH (latent, ids are 0)** `PAES:2006-2018`: the "InstantHatch" pass callback halves the remaining time of all incubators. It is meant for the moment of purchase, but it runs on every join for owned passes (`GamepassService:304-308`) and gifted passes (`MonetizationProfileService:190-192`). Each rejoin halves the timers again. Fix: do that step only on a new purchase or gift.
- **M2 MEDIUM** `PAES:1610`: the reveal shows a HUGE/SECRET pet's raw rate, not what it earns. Income is at least 1.5x the best normal pet (`getEffectivePetRate`, 754-763), and the bag shows that number (`LobbyShopAndPlotUI:1682-1692`). A HUGE Epic can say "+30/s" and earn over a million. Same in `RewardGrantService:86`. Fix: send `GetEffectivePetRateForProfile`.
- **M3 MEDIUM** `PAES:167-606`: `CurrentStreak` and `BestStreak` are saved (`HotStreakService:170-171`, CONTRACTS.md:166) but never copied by `reconcileProfile`, so the streak, its egg luck and a Robux-restored streak are gone on a new server.
- **M4 MEDIUM** `PetFuseService:101-116`: fuse can eat equipped pets and the Active Buddy; feed and breed protect both. The eaten buddy keeps following the player because nothing clears it (`ActiveBuddyService` listens only to level-up and overclock). `TraitTier` is not copied (196-204), so a Tier V trait becomes Tier I.
- **M5 LOW** `ExtractionService:310-320`: `BiomeName` is never passed and no gate is called "nuclear", so the 18% Radioactive chance (`PetMutationConfig:335`) can never happen. It is always 4%.
- **M6 LOW** `PAES:2032, 2360` (and 399): the best spare for a new slot is picked by raw `CashPerSec`, so HUGE and SECRET pets, which earn most, are ranked last.
- **M7 LOW** `PetVisualBuilder:175`: the normal Mythic pet "Prismatic Hare" is read as a Prismatic-gate pet and always gets the neon finish. CONTRACTS.md:152 warns about exactly this. Fix: only cut a prefix if the full name is not a real pet.
- **M8 LOW** `PAES:1473, 1575`: HUGE pets keep the normal weight roll, so 72% weigh 1-5 kg: "HUGE PET! ... (2.3 kg)". Paid HUGE pets are 100 kg. Changing the weight also changes cash, so hide the kg for HUGE instead.
- **M9 LOW, needs runtime** `MonetizationProfileService:82-91, 119`: `SaveNow` does not know PAES's `loadFailedPlayers`. If the raw read works but the PAES read fails, a player with at most 100 Cash and no pets passes `matchesRaw`, and a default profile is written over eggs, shoes and Jump Power.
- **M10 LOW** `RewardGrantService:63-77`: the delayed equips use the player's shared 0.25 s cooldown every 0.35 s. During a 10-pet pack many E presses are refused silently for about 3.5 s.
- **M11 LOW** `SeasonPassService:217, 233, 251`: `Grant` ignores `refreshSeason() == false`. If the season changes during checkout and the bag is full, the paid Premium or tiers land on the old season and are wiped later.
- **M12 LOW (performance)** `PAES:2068-2075`: auto-collect owners get their whole profile (up to 96 pets) sent every second, also during the hatch show. Cash alone is enough.
