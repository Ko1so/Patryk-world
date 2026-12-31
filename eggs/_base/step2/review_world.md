# Review of the world shows (engine, kit, tools, sample)

Reviewer: a new creator who used only the five guides and made the egg "Sample2" (egg, 5 hand-made shards, copied fennec, storm and rays domes, a manta as giant, Rare and Legendary, both veils, every kind of Sky and Ground). It is deleted again. Nothing was repaired.

**Verdict: needs fixes, no blocker.** The guides and tools are enough to make a show in one go. The engine is solid in state, skip and clean-up. What is weak is the picture at five moments: SpeedLines on upright phones, the Flip floor, plates that come back through the camera, the pop itself, and the character at the card.

Offline only. **Not tested:** anything in Roblox (real Lighting, bloom, particles, UI, frame rate and memory of phones, restore after death), all avatar cases (only read), the sounds (nobody listened).

## Scores (sample show and kit against eggs/_base/ref)
| | 1-10 | Why |
|---|---|---|
| Impact | 7 | Takeover, sky change and giant work; the secret fox is an 8. The comet is a flat cyan tongue when it passes overhead (Legendary 4.45 s). The pop is weaker than any of the clips. |
| Timing | 8 | Quick first beat, a real hush, steady climb. The counter can start before the shape is in the picture. |
| Beauty | 6.5 | Skies 8 to 9, veil 8. Flat neon without glow around it, dark crystals without light edges, few particles, grey flash, black plate walls. |
| Readability | 8 | Egg and pet always clear, upright too. The character is cropped or hidden at the end. |

Kit: skies 8-9, Iris 8, Glass and Pieces veil 8, land 7, Fall and Sweep 6, floor Flip 5, Rift 5, Bolt 5.

## Problems
High
1. **engine, HatchEffects SpeedLines.** The ring is worked out with the unfitted fov and an aspect of at least 0.6 (lines 383-384). Upright, `Camera.Fit` widens the picture, so the lines cross egg and character. Use `HatchCamera.Fit(fov, aspect)` and the true aspect.
2. **engine, HatchWorld Ground after `Rest = "Gone"`.** With `Rest = "Flat"` afterwards the plates near the camera fly up through it: dark slabs fill the picture (2.95-3.05 s of the kinds test), check.py: FAIL "the camera is 0.0 studs from the ground (world_w_ground_p13) at 3.00 s". WORLD_API says "Plates between viewer and egg never rise". Fade or put back plates in front of the egg without a flight.
3. **engine/kit, `Move = "Flip"`.** The dark undersides stand up as black and brown walls and hide horizon, giant and sky change (sample 0.75-0.87 s, sample2 4.5-4.95 s). Lower and smaller turns far away, underside in the lit colour of the show.
4. **engine, pop.** The flash veils the picture in grey, the core of the egg is a flat shape. This is the most important frame. Short pure white or tier colour, a ring, light on the character and floor, more and bigger debris in the first 0.15 s.

Medium
5. **engine, character at the card.** Wide: head cut off at the top (Common, Rare, Legendary of both shows). x8: behind the pets. Upright: behind the pet. The joy beat is lost. Pick place and camera of the card from the character's height.
6. **engine, counter and Arrival.** With `Drop` "1 in 2" shows over an empty pillar (Rare 3.60 s); with Jump the head is out of the picture. CountFrom should wait for the arrival.
7. **engine, HatchCamera `still()` (reduced motion).** Keys less than HOLD_SECONDS before the next one are dropped: the close-up at Pop - 0.55 vanishes, the egg is tiny in the hush. Keep the key that lies in the hush. Giants still cross at full speed.
8. **engine, first colour of the floor.** The pale yellow UNDER_GLOW shines for about 0.2 s between the plates before the colour of the show arrives; near gold, before the tier hint. Set the colour at once or document `Start = { Glow }`.
9. **kit, Rift.** `Inside` is multiplied with a mesh that is painted dark purple (discs.py): apricot stays purple. Paint it white. It is also always the same small flat slit.
10. **engine/kit, Bolt.** Thin and quickly gone next to the clips; about 30 meshes at quality 3, not documented. Thicker trunk, light on the floor, a flash of the sky; fewer meshes.
11. **engine, Sky Fall and Sweep.** Straight edges: triangles like shark fins at Fall (2.15-2.35 s), a hard upright rectangle at Sweep (5.10-5.20 s, sample 0.69 s). A bright rim on the edge would make it look meant.
12. **docs/engine, fov upright.** MAX_FOV 100: every fov above about 45 looks the same at 9:19, the recommended 60-74 give no zoom. Say it, or let the camera move closer.
13. **engine, veil on weak phones.** 40 to 90 pieces at every quality: 113 meshes at quality 1, limit 110. Fewer pieces at quality 1.
14. **engine, HatchAvatar (read, not tested).** Joints are removed and parts anchored: layered clothing may stay in its rest shape. Scale is limited to 0.4-1.6: a 2-stud avatar stays about 3.2 high; no limit for the width. More than 14 accessories are dropped. Neon parts are not dimmed. Must be tried in Studio with R6, layered clothing, a tiny, a huge and a wide avatar.
15. **sample, comet.** Plain blue cone up close; needs layers, sparks and a hot core.

Low
16. engine: Hush `Keep` sets `Dim = 0` and never gives it back; the kept thing outshines the pet in the reveal.
17. engine: x8 wide, the 7th pet floats alone above and overlaps the character.
18. engine: `CinematicSilence` stays on when a Common follows a Legendary under the same cover; the camera always goes back to a fixed fov; quality is read once per show.
19. engine: post effects that other code adds during a show are not paused.
20. engine: preload leaves out `Fx` and the pack of a guest or secret pet but loads all World models; only the floor mesh is checked, any other missing World mesh is silently invisible.
21. engine: HatchAudio with all 3 voices busy: the old fade can turn down the new sound.
22. engine: `StepBack` during an `ActMove` ends elsewhere after a skip; a `Sink` that ends before its `Raise` shows the piece again (both read, not seen).
23. engine: `ActLook` follows an invisible puppet; document or let go.
24. tools: `install.py --check` "copies nothing" but formats show.luau and writes the pack. Say so or do not.
25. tools: `look.py <egg>` leaves out the hand-made shards.
26. docs: Hush lists `Color`, HushSpec has none. SHOWS.md rule 6 forbids Sky "Fall", API and sample use it. SHOWS.md puts the opening camera at x 4.5, the API between 0 and 2.6. SHOWS.md "Pop at 0.65/0.90" against 0.6 in the sample. WORLD_SHOWS.md still has 70 meshes, only the API says 110.
27. docs: README should name the words Sculta keeps for itself (`section` failed).
28. kit: the eyes of the sample pet take 1,688 of 4,550 triangles; everybody copies it.

## Tested and good
- **Counter** (real engine in Lune): 0.13 Common: no counter (by design); 0.13 Rare: ends at 1 in 7.7; 0.0025: 1 in 400; 0.0004: 1 in 2,500; 1e-7: 1 in 10,000,000; nil: no counter. Card and counter use the same FormatOdds, so they agree.
- **Skip:** 46 moments per show, sample Rare/Legendary/Secret and Sample2 Rare/Legendary, 23 moments with 8 pets: the end is always the same as without a skip.
- check.py main version: 27 shows, 0 failures, 1 warning (point 13), 30 s. No NaN, nothing moves after Settle.
- Read, looks right: death and abort, a show during a show, Lighting given back, the dummy when the avatar cannot be copied, cost per frame (a few ms in Lune at the worst; says little about a phone).
- Tools: build 5-14 s, preview, motion, sky, look all worked at the first try, messages are clear.
