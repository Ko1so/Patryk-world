# Client bug audit: hatch presentation

Read-only code audit, HEAD 25db3d9. Nothing was run in Studio (other agents own it), so every repro below still
has to be played once. Numbers marked "computed" come from a script that uses the same constants as the code.
OVL = `src/client/UI/EggHatchOverlayController.luau`.

## Test helper (server context, playtest running, player in the lobby)

```lua
local p = game.Players:GetPlayers()[1]
local r = game.ReplicatedStorage:FindFirstChild("Pupu_EggHatched", true)
local function H(name, rarity, extra)
	local t = { PetName = name, Rarity = rarity, CashPerSec = 4, IsNew = false, AutoEquipped = true,
		SoldForOverflow = false, SellValue = 0, WeightKg = 3 }
	for k, v in extra or {} do t[k] = v end
	r:FireClient(p, t)
end
```
Paste `H` before each repro. Do not test through `require(...).PlayPreview` from the command bar: that can load a
second copy of the module without a ScreenGui (UNVERIFIED), and `PlayPreview` returns silently in that case (OVL:611).

## Timeline (computed from OVL:64-79, 165-168, 689-693)

| Case | Pet visible in colour after | First moment it can be dismissed |
|---|---|---|
| Duplicate, ordinary | 2.12 s | 2.12 s |
| New, 1 in 6 | 3.35 s | 3.35 s |
| 1 in 500 | 4.31 s | 4.31 s |
| Huge / Secret / Titanic | 4.66 s | 4.66 s |
| 10-egg exclusive pack, no taps | whole show 26.9 s (28.1 s if the first pet is new) | |

## Bugs

### C1 (critical) Gate prefix is joined with two spaces: odds, rare reveal and pet model are lost
- `GameConfig.luau:197,210,223,236` and `tools/Builders/EscapeTrackWorldBuilder.luau:444-486` store `"Silver "`, `"Golden "`, `"Diamond "`, `"Prismatic "` WITH a trailing space.
- `PlotAndEconomyService.luau:1478-1484` adds another one (`inc.TierPrefix .. " "`), so the pet is stored as `Golden  Gummy Bear`.
- `EggConfig.GetBasePetName` strips `"Golden "` and is left with `" Gummy Bear"`, which is in no table. `GetPetChance` is nil (checked with a port of the function: all prefixes, all names).
- In the overlay: no "1 IN N", `isRarePull` false, drama 0. A 1 in 500 pet from a gold gate looks like an everyday duplicate.
- `PetVisualBuilder.detectTierPrefix` (169-187) also returns `" Gummy Bear"`, so `SpaceEggConfig.GetPet` is nil (line 612): every space pet from gates 2-5 is the same area-coloured bunny, also in the meadow, also after the GLBs are uploaded.
- The wrong name is saved in the profile.
- Tier 5 gets the string from GameConfig at runtime (`FriendBoostService.luau:48`), so it is certain there. Tiers 2-4 use the attribute saved in the place (builder line 5288): UNVERIFIED in the live place.
- Fix: trim before joining, collapse double spaces in saved names on load, and make both parsers tolerate extra spaces.

### C2 (high) A shop window can cover the whole hatch
- Overlay DisplayOrder is 30 (OVL:827). ExclusiveShopView (177), SeasonPass, ForeverPack, PlaytimeGift, Gifting and Offers are also 30 and are created later (Order 64-72 vs 62).
- Overclock 33/34, Mastery 35, PurchaseDisclosure 40 and StreakRestore 45 are always above it.
- `buy()` in ExclusiveShopView does not close the window, and the overlay only closes the lobby hub (OVL:657-670). The buyer of 10 exclusive eggs can miss all ten; the timers run anyway.
- Which gui wins a tie is not in the Roblox docs: UNVERIFIED for the 30s, certain for 33+.

### C3 (high) Hatches play on top of launches and runs and swallow touch input
- The remote handler (OVL:1107-1133) and the queue never look at HudMode. `EggGambleController.HIDDEN_HUD_NAMES` (175-184) does not list `PupuEggHatchGui`.
- The overlay (30) covers the space reveal (17/19) and the run buttons (14). Its backdrop is a full-screen TextButton (OVL:833-845), so touches do not reach the buttons under it.
- Reachable: a queue lasts up to 28 s, the keyboard is not blocked, Space at the pad launches (HeistHudView 1186). Purchase grants have no run check either (DevProductService 293-346).

### C4 (high) Up to one full-screen flash per tap, no limiter
- Every queued pet flashes (OVL:491, 571), and `startHatchSequence` also sets the backdrop to fully transparent and dims it again (OVL:673-680).
- Computed for a world of sRGB 0.6: luminance 0.023 -> 0.32 from the backdrop, 0.023 -> 0.14-0.23 from the flash. WCAG counts a change of 0.10 as a flash and allows three per second (https://www.w3.org/WAI/WCAG21/Understanding/three-flashes-or-below-threshold.html).
- Tapping AWESOME! 6-8 times a second gives 6-8 flashes a second. Untouched, a 10-pack stays at about 0.4 per second, which is fine apart from the visible blink between pets.
- The space reveal already has a limiter: `EggGambleView.luau` MIN_FLASH_INTERVAL 0.36 and REDUCED_FLASH_SCALE.

### C5 (high) Camera shake never gets weaker again after one big reveal
- `CameraEngine.luau:200` does `shakeIntensity = math.max(shakeIntensity, new)`; nothing ever resets it (only lines 51, 161, 200 touch it).
- A rare hatch asks for up to 2.0 (OVL:409). From then on a 0.45 bat swing shakes at 2.0 (about 2 studs and 4.4 degrees) for the rest of the session. Space reveals trigger it too.

### C6 (high) Fast taps throw away pets the player never saw
- `closeOverlay` starts the next queued pet in the same call, and an ordinary queued pet sets `canDismiss = true` at once (OVL:470-479, 552, 684-686). The button is in the same place, so a double tap skips a pet.
- Rare pets are protected only until mid-spin (OVL:795-797); the next tap of a spamming player closes the reveal in its first frame.

### C7 (medium) Auto-close timer is set once, too early
OVL:688-698.
- First pet of a pack: the queue is still empty when it starts, so it stays 5.2 s instead of 1.8 s.
- Freeze or app switch longer than the slack: the timer fires while the phase is not "Showcase", does nothing and is never set again. The overlay and the queue then wait for a tap. After a freeze an ordinary queued or duplicate pet can also be closed at once.
- A Huge in the middle of a pack gets the same 1.8 s as a common.
- There is no real watchdog: if building the pet ever errors in `enterPetPopPhase`, the phase stays "EggWobble" and the error repeats every frame with the screen blocked. No input that causes this was found.

### C8 (medium) No way to skip the egg
`canDismiss` is false until the reveal (OVL:617, 552). See the timeline: 2.1-4.7 s locked per hatch, every time. The space reveal has a SKIP button and Space/A.

### C9 (medium) Second incubator hatched during the first one loses its egg
Everything in the queue starts with `skipEgg = true` (OVL:475-477), and `hasSilhouette` drops the NEW silhouette for queued pets (OVL:557-559). Meant for packs, but it also hits a Mythic egg from incubator 2 when the player presses E on two ready incubators.

### C10 (medium) Lobby window state goes out of sync
OVL:664-669 hides `LobbyModalWrapper` and `ModalBackdrop` directly. `isModalOpen` in LobbyShopAndPlotUI stays true, so the next tap on Home only "closes" the invisible window (toggleTab, 2130-2134), and the hidden Home tab is rebuilt every second (loop at the end of Start).

### C11 (medium) Models are cut off by the viewport
Computed with the real camera (FOV 42, 440x380). 1.0 = edge of the viewport.
| Model | Highest point | Cut |
|---|---|---|
| Mythic egg star | 1.18 | 91 % of the wobble |
| Cosmic egg and all space fallbacks, diamond | 1.15 | 79 % |
| Festive hat / Rare crystal | 1.04 / 1.02 | 32 % / 22 % |
| HUGE pet, ear tips | 1.33 | always |
| HUGE Cosmic / Mythic halo | 1.51 / 1.41 | always |
| KapustochkaBlessed leaf crown, front, normal size | 1.13 | 95 % |
| HUGE space mesh pet 4.1 studs tall (after upload) | 1.33 | always |
Cause: `HUGE_PREVIEW_SCALE` 1.28 multiplies a scale that already fills the frame (OVL:80, 299-301); camera distance is fixed (OVL:737, 810).

### C12 (medium) The hatch is silent
No Sound in OVL, and no client audio controller listens to EggHatched (grep: only OVL uses it). Wobble, crack, pop, reveal and rare reveal have no sound.

### C13 (medium) Reduce Motion is ignored
OVL never reads `GuiService.ReducedMotionEnabled`: shakes (409, 572), FOV punch (415-422), full flashes, spinning rays, confetti. EggGambleController wraps all of its own. Docs: https://create.roblox.com/docs/production/publishing/accessibility#reduced-motion

### C14 (medium) Gamepad and keyboard cannot press AWESOME!, and keys leak through
- No `GuiService.SelectedObject`, no key binding. A gamepad player has to wait or open the virtual cursor.
- E, Space, Q and movement still work under the overlay. E on the incubator just emptied puts the best egg from the bag into it (PlotAndEconomyService "Case 2").

### C15 (medium) Crack bars float in front of the egg and match no egg
OVL:275-290: three straight neon boxes at fixed positions. Against the 1.12-scaled shell (EggModelFactory 113-137) the bar ends hang 0.26-0.58 studs in front of it (computed). The Christmas bell, the Brainrot glasses and the Creator play button stick out further than the bars and cover parts of them. The space meshes have belts and rings at radius 1.4-2.6 that hide or cut the bars.

### C16 (medium, starts when the space GLBs are uploaded) Space eggs are shown from behind
- The nine core eggs have their front at +Z (`EggModelFactory` 670, 732, 816) and the camera is at +Z (OVL:724): correct today.
- The space meshes face -Z (`scripts/space_pack/write_looks.py:44`; in the GLBs the clock dial, arcade face and Patrik face are at z -1.1 to -1.56). They will show their backs, with the cracks on the back.
- Pets are fine: they face -Z and are turned by pi (OVL:775, 787, 807).

### C17 (medium) Phone layout
- One 560x620 stage is scaled to the height (OVL:865-869). On a 667x375 phone the scale is about 0.5: AWESOME! is about 27 px high and the stats line about 9 px. Tapping the backdrop also works, which softens it.
- The stats line has no wrap or scaling (OVL:1005-1018). `100 KG · KAPUSTOCHKABLESSED · LEGENDARY · +$1500/s · EQUIPPED IN YOUR MEADOW!` is about 760 px wide (estimate) on a 500 px label. In portrait it runs off both sides. The default orientation is Sensor, so portrait is possible (Roblox StarterGui docs); the setting in the place is UNVERIFIED.

### C18 (medium) The rarest pulls are spoiled before the reveal
- `PlotAndEconomyService` calls `broadcastPlots()` and `BroadcastServerBanner("SECRET PET! X hatched Y")` BEFORE it fires EggHatched. The hatcher gets the banner too (HeistHudView 1158-1171, 4.2 s, DisplayOrder 14 under a 78 % dimmer).
- An auto-equipped pet is already in the meadow with its name tag while the egg still wobbles.

### C19 (medium) Incubators 4-6 have no prompt and no egg in the world
`GameConfig.MaxIncubatorsPerPlot` = 3 is used for prompts (PlotAndEconomyService 1846) and visuals (947), but players can own 6 (RebirthConfig 16) and buy them for cash. Eggs land in slots 4-6 and can only be hatched from the Home tab. The paid product "Instant Hatch All" also skips slots 4-6 (DevProductService 279).

### C20 (medium) Odds text is wrong or missing
- Fused pets: `Golden Cloud Bunny` shows "1 IN 6" although fusing three pets always gives it. A fused 1 in 500 pet counts up "1 IN 500?!".
- Exclusive Egg pets: not in EggConfig, so no odds; the 5 % and 14 % pulls have drama 0. The real odds are in `RewardConfig.ExclusiveEggOdds`.
- Huge, Titanic, Secret and mutated pets lose both the odds and the NEW badge (OVL:505-508).
- Fused and directly bought pets start with "LEGENDARY EGG / HATCHING... something is moving inside!" although there is no egg.

### C21 (low) Home tab uses the device clock
LobbyShopAndPlotUI 2045 `os.time()`. With a clock that is 10 minutes behind, HATCH! stays locked for 10 more minutes; if it is ahead, the button does nothing. For slots 4-6 this is the only way to hatch. Same file already uses `GetServerTimeNow()` at 571 and 970.

### C22 (low) Effects of the last pet leak into the next one
Shockwaves 2 and 3 start 0.16/0.32 s later without checking `sequenceId` (OVL:392-400); FOV and confetti tweens are never cancelled. Closing a rare pet quickly shows its rings and zoom on the next pet.

### C23 (low) Wrong small texts
- Mutation shows its id: "PHONKOVERCHARGED" (OVL:542) instead of "Phonk Overcharged".
- Reward pets say "ADDED TO PET BAG!" (RewardGrantService sends `AutoEquipped = false`) and are equipped 0.35 s later. Fused pets always say "EQUIPPED" even if they were not picked.

### C24 (low) Wasted work on weak phones
Each queued pet builds a full egg (18-34 parts) and destroys it in the same call (OVL:622, 685). The wobble moves up to 37 parts one by one and redraws the viewport every frame; the rare count-up changes a TextScaled label with a stroke every frame. Real cost not measured (UNVERIFIED).

### C25 (low) Cleanup cannot be followed by Init
`Cleanup` clears `screenGui` but not `initialized` (OVL:1097-1101, 1139-1146), so a second Init builds nothing and hatches are dropped silently. init.client never calls Cleanup today.

### C26 (low) Old game: second world egg replaces the first card
PetEggHatchView has no queue. The server allows a hatch every 0.5 s, the card stays 3.4 s, so the first pet's card disappears early.

## Checked and fine
- `table.insert(rayFrames, glowDisk)` then `table.clear`: dead code, no visible effect. The disk is meant to stay white. Delete the insert.
- Colours: rays, viewport light and pet looks are reset at every start and at the reveal.
- Death or respawn: ResetOnSpawn is false, nothing is tied to the character. Leaving: the pet is saved before the event is sent.
- The overlay hides no HUD and does not touch the world FOV, so neither can stay stuck.
- Flash overlaps: a new tween on the same property cancels the old one (TweenService docs).
- Timer and tap cannot both close: `sequenceId` and `phase` are checked.
- PetEggHatchView: generation guard and Destroy are correct, all four old rarities have a colour, the 360 px card fits phones.
- PlotPetMeadowController: pets and auras are destroyed when unequipped. No hatch bug beyond C18.

## Verification

Second, independent read of the code at `25db3d9`. Nothing was run in Studio by this check. Name parsing, framing, crack positions, brightness and timings were recomputed with a separate Python port. The only runtime evidence is the baseline sheet `baseline/before_stellar_donut_snail.jpg` (made by another agent). The WCAG text and Roblox's rule for equal DisplayOrder were not looked up again: UNVERIFIED.

Result: **25 confirmed by code, 1 needs a runtime test (C16), 0 refuted.** All cited line numbers in OVL are right. Nothing in `docs/` describes any of the 26 as intended: ROADMAP:281 (M10-16) describes the hatch but does not say it must be unskippable, and SPEC:97 asks for SKIP in every phase of the space reveal. No fix below changes prices, odds, pet data or the save format.

### Verdicts
| ID | Verdict | Evidence and corrections |
|---|---|---|
| C1 | confirmed | GameConfig:197/210/223/236 end with a space and PAES:1479 adds another. With two spaces no tested name resolves, with one space all do. Cash is unaffected (PAES:1496 uses the base name). Alone or on a private server tier 5 copies tier 4 (FriendBoostService:46-48), so the solo repro prints "Diamond  X". **Fix:** trim at PAES:1479, and use "" if nothing is left. Do NOT remove the space in GameConfig or at ExtractionService:234: ExtractionService:180 joins `TierPrefix .. pet.Name` and needs it. Collapse double spaces on load at PAES:312 and 235-236. |
| C2 | confirmed | Mastery 35, Overclock 33/34, disclosure 40 and streak 45 are above 30. Equal order 30 (Exclusive shop, Season Pass, Forever Pack, Playtime, Gifting) needs a playtest. **Fix:** DisplayOrder 60 AND close the open window when the show starts (MonetizationUi:323-327 keeps `openModal`; add a small close function). Otherwise the last tap on AWESOME! can land on a Robux button underneath. |
| C3 | confirmed | No HudMode use in OVL; EggGambleController:175-184 does not hide this gui; HeistHudView:1186 can still launch. The baseline sheet shows the whole HUD through the dim. Blocking of the touch thumbstick needs a phone. **Fix:** as proposed, but leaving the lobby needs its own stop function, because `closeOverlay` (OVL:475-479) starts the next queued pet at once. `HudMode.Observe` also fires once on registration, so register after `buildUi`. |
| C4 | confirmed | Luminance: dimmed 0.023, cream flash 0.135, white flash 0.212, world 0.319. **Fix:** also skip the white flash at OVL:571 when the pet goes straight to the showcase. Both flashes fire in the same frame there, and a plain limiter would keep the white one and drop the coloured one at 491. |
| C5 | confirmed | CameraEngine:51/161/200. A hatch asks for at most 1.76, not 2.0; space reveals ask up to 3.8 (clamped to 2.5). Clearest symptom: the 0.22 dance pad shake (SkyBiomeController:1118) becomes strong. The fix works. **Better:** compare with the decayed value: `if shakeRemaining > 0 then shakeIntensity * shakeRemaining / shakeDuration else 0`, then `math.max(current, clamped)`. |
| C6 | confirmed | Fix is right. |
| C7 | confirmed | **Fix:** a special pet with an empty queue must keep at least 5.2 s (use max). Return from the frame handler right after `closeOverlay`, because the parts and the phase have changed. |
| C8 | confirmed | **Fix:** moving `phaseStartedAt` back ends only one phase, because each exit resets it (OVL:580, 729, 781), so up to 4 taps are needed. Use a `skipRequested` flag that runs every phase exit up to the reveal. Combine with C6 so the same tap cannot also dismiss. |
| C9 | confirmed | Fix is right. |
| C10 | confirmed | OVL:664-669 against LobbyShopAndPlotUI:2098-2130, 2645, 2839. Heals itself at the next launch or run (2360). Fix is right. No circular require: nobody requires OVL today, and nothing OVL requires leads back to LobbyShopAndPlotUI. |
| C11 | confirmed (geometry) | The audit's numbers are too low, see the table below. The baseline sheet agrees: the space egg's top piece ends flat at the badge, and a normal-size halo just fits. SECRET pets are affected too if they carry `IsHuge` (S16). Fix is right. |
| C12 | confirmed | Fix is right. The mute setting is the attribute `MusicMuted` (EggGambleController:219). |
| C13 | confirmed | **Better fix:** put the check inside `CameraEngine.TriggerShake` and `TriggerFovPunch`, because HeistJuiceController:435/444, SkyBiomeController:252/495/1105/1118, MovementController:594 and CameraEngine:237/239 ignore it too. Flash, rays and confetti still need the check in OVL. |
| C14 | confirmed | No `SelectedObject` or input sink anywhere in src/client. Fix is sound: HeistHudView:1177 respects `gameProcessed` and nobody else sets `ProximityPromptService.Enabled`. The InputContext sink API was not looked up: UNVERIFIED. |
| C15 | confirmed (geometry) | Gap between bar and shell (left/mid/right): Crack1 0.26/0.04/0.58, Crack2 0.10/-0.01/0.46, Crack3 0.50/-0.03/-0.11. So not all ends float; the right end of Crack3 is sunk. Fix is right. |
| C16 | needs runtime | In the .glb files the face parts are on -Z (`egg_chrono__belly` z -1.40 to -1.10, `egg_neon__dark` -1.35 to -1.05), `buildSpaceEgg` (965-968) does not turn them and the camera is on +Z. The axes after the Roblox import were not checked. The baseline sheet shows the fallback egg, so it proves nothing here. Fix is right if the import keeps the axes. |
| C17 | confirmed for sizes | The scale is at most 375/620 = 0.60, so the button is 27-31 px high. Portrait overflow needs a device test. Fix is right. |
| C18 | confirmed | PAES:1555-1603 before 1607. **Fix:** firing EggHatched first changes nothing, because it all happens in the same frame. Only the banner delay (about 5 s; the longest show reveals at 4.66 s) and holding back the player's own meadow pet help. |
| C19 | confirmed | GameConfig:132, PAES:947/1846, DevProductService:279, LobbyWorldBuilder `for slot = 1, 3`. Same root as S2. Fix is right, no price change. |
| C20 | confirmed | OVL:143-145, 504-508, 636-652; RewardConfig:115-121. Fix is right. Send the chance only for real rolls. |
| C21 | confirmed | LobbyShopAndPlotUI:2045-2051. Fix is right. |
| C22 | confirmed | OVL:392-400, 416-421. Fix is right. |
| C23 | confirmed | OVL:542, PetMutationConfig:104, RewardGrantService:63-76 and 88, PetFuseService:233. Fix is right. |
| C24 | confirmed (wasted build) | OVL:562-567, 622. Common egg 21 parts, Mythic 37. The real cost on a phone needs a profile. Fix is right. |
| C25 | confirmed | Not reachable today. Fix is right. |
| C26 | confirmed | PetEggHatchView:180-207 has no queue, PetEggSpawnService:209 allows a hatch every 0.5 s. Eggs spawn at least 16 studs apart (294), so it is rare. Fix is right. |

C11, highest point on screen (1.0 = edge of the viewport):

| Model | Highest point | Cut |
|---|---|---|
| Normal pet: ears / Cosmic halo / Mythic halo | 0.92 / 0.98 / 0.92 | fits |
| HUGE pet: ears / Cosmic halo / Mythic halo | 1.39 / 1.57 / 1.47 | always |
| Kapustochka crown, normal size | 1.44 | yes |
| Mythic egg star / Cosmic egg diamond | 1.26 / 1.26 | 97 % / 96 % of the wobble |
| Rare egg crystal | 1.12 | 39 % of the wobble |

### Missed by the audit
- **V1 MEDIUM** `OVL:1027, 1033`: AWESOME! is the button's own Text, and `StyleStudButton` adds a stud texture child that draws over it. The baseline sheet shows the text tinted green. EggGambleView:226 documents this exact problem. Fix: `Text = ""` plus a child label with a higher ZIndex.
- **V2 MEDIUM** `PAES:2609-2613` sends `Color`, but `HeistHudView:1166-1168` reads `AccentColor`. HUGE, SECRET, TITANIC and mutation banners never get their own colour. Fix: send `AccentColor`.
- **V3 LOW** `PetVisualBuilder:175`: same as server M7 ("Prismatic Hare" gets the gate-5 finish).
- **V4 LOW** `OVL:759-761`: the frame in which the egg pops shows the new pet unposed, with its back to the camera at 7.45 studs, before the camera jumps to 12 (771). Fix: pose the pet and the camera right after `build3DPet`.
- **V5 LOW** `OVL:775-777, 787-792`: the silhouette ends mid-sway (up to 14 degrees and 0.16 studs), but the spin starts from exactly 180 degrees and height 0, so the pet snaps. Fix: start the spin from the last pose.
- **V6 LOW** `OVL:524, 528, 535`: money is printed as raw digits ("+$810000/s"); the rest of the game uses `PetMutationConfig.FormatCash`. It also makes C17 worse. See server M2 for the value itself.
- **V7 LOW** `OVL:297-302`: `ScaleOverride` hides the weight, so a 100 kg TITANIC pet is as big as a 1 kg pet. In the meadow it is up to 2.4x (PetVisualBuilder:452-466). A bigger size needs the C11 framing fix first.
- **V8 LOW** `PAES:988`: the world sign says "Press E to Hatch!" to phone and gamepad players too.
- **V9 design question** `OVL:153-163`: the strength of the reveal follows only the pet's odds inside its egg, so a 1-in-6 Cosmic pet gets the same small show as a 1-in-6 Common pet. This matches SPEC:97, so the owner must decide.
- **V10 needs runtime** `RewardGrantService:83` through `DevProductService`: EggHatched fires inside the receipt handler, so the first pet of a paid pack may play behind Roblox's purchase window.
- **V11 MEDIUM, see server S4** `ExtractionService:151-191`: up to 0.5 s after the show starts, a bagged gate egg renames and re-rates the pet, so the overlay shows an old name and income. Names like "Golden HUGE X" also defeat `detectTierPrefix` (PetVisualBuilder:169-187).
