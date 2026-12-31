# Review: shared effect models and sound bank

30 December 2026, 10:30-10:50. Review only, nothing was changed. Verdict: usable, with 3 medium and 5 low problems.

`HatchSounds.luau` was changed at 10:41, while I was reviewing: 69 `Start` values, `Hit` values and measured volumes were added. All sound results below are for that version. The ids did not change.

## Problems

| # | Severity | Where | Problem | Fix |
|---|---|---|---|---|
| 1 | medium | HatchSounds: Impact, Heartbeat, Bass808, BassDrop, Rumble, BlackHoleDrone, SpaceDrone | Almost all of their energy is below 300 Hz. Without it they lose 24-40 dB (Impact -16 to -41 dB, Heartbeat -18 to -45, Rumble -19 to -58); the median of the bank loses about 2. Phone speakers barely play that range, so these will probably be close to silent on phones. The phone part is inferred, not tested. | Use a hit and a heartbeat with more middle range, or play a second sound with them (Impact + Thud: Thud and Boom keep their middle range). Do not use the drones as the only cue. Raising Volume does not help. |
| 2 | medium | HatchSounds: FireLoop, Volume 5.6 | The file is very quiet with sharp crackles. At this volume the crackles reach 1.5 x full scale at 0.1-0.3 s, right when the loop starts, and 3.7 x at 7.3 s. That can be heard as a loud pop or distortion. | Pick a steadier fire file, or lower Volume to about 1.5. |
| 3 | medium | step2/sounds.md | Out of date since 10:41. 102 of 103 volumes differ from the bank, the 69 Start values and the Hit values are missing, and it still says that the volumes are guesses. 8 lengths are off by 0.5 s or more because they come from the store text: RevealCommon 3.4 s (table 2), RevealSecret 3.7 (3), Twinkle 1.4 (2.1), Drumroll 9.2 (5), Fanfare 3.1 (2), Gong 3.6 (6.1), Rewind 7.6 (7), ChurchBell 4.2 (4.9). | Rewrite "Played as" and "Length" from the module and the real files. Correct the introduction. |
| 4 | low | HatchSounds: GlassChime, Hit 4.56 | The strongest chime comes 6.6 s after the start and is 6 dB louder than the one at 4.56 s. `sound_meter.luau` listens for only 6 s. The same limit affects Kraken (2.92, really 5.87) and WhaleSong (4.86, really 5.85), but there the difference is 1 dB or less. | Remove Hit from GlassChime, or start later in the file. Let the meter listen to the whole sound. |
| 5 | low | HatchSounds: IceShatter | Uses broken glass, although the same free library has real ice. | For example 9114856103 "Ice Block Drop To Concrete Shatter 1", Start 0.64: exists, audio, free, ProSoundEffects, 2.5 s, audible 0.64-1.04 s. Measure its volume again. |
| 6 | low | fx_crown.sculta | From the front the five points are lopsided: left edge, left of the middle, right. No point faces the front. The ring centre is also 0.043 studs beside the pivot, so a spinning crown wobbles. | Turn the wall and the tips by 18 degrees around Z so that one point faces +Y, and keep the ring centre on x = 0, y = 0. Then build and pack again. |
| 7 | low | fx_cube.sculta | The corners show hard triangles instead of being round, because the smoothing angle of 40 is just under the 41 degrees between corner and edge. | `fin(..., 50)`. Tried on a copy: smooth corners, still WT=ok, 92 triangles. |
| 8 | low | fx_note.sculta | The stems are not bevelled. They cut into the bevel of the beam (visible notches at both outer corners), and their square feet stick out below the note heads. Not visible at 60 px, visible when large. | Bevel the stems, make them slightly narrower than the beam end, and end them inside the heads. |

## Models: what was checked

- All 30 sources evaluated again with `sculta eval --strict` on copies: exit 0, WT=ok NM=0 B=0 for every part. The fresh results match `build/*.glb` and the packed `hatch_fx.glb`.
- Packed file: 30 meshes, one per model, no inverted normals, bounding box centre at 0 for all.
- fx_ring: outer radius 1.0000, 2 x 0.12 x 2 studs, flat on the ground.
- Triangles: 52 (fx_bolt) to 392. fx_bolt is under the 60 asked for, which does not matter for its shape.
- Rendered from the packed file with an own rasteriser from three angles, and at 60 px on a dark and a light background. Glow models were drawn as flat shapes, because Neon has no shading. All 30 are recognisable.
- `?` and the notes read the right way round from the front (-Z).
- Kinds are right for pack.py: 7 glow, 2 glass, 1 metal, 20 skin. `pack.py --check` exits 0.
- `scripts/validate_glb.py` fails on `hatch_fx.glb` only because the pivot is in the middle and not at the bottom. That is intended here.

## Sounds: what was checked

- All 103 ids on two public Roblox endpoints: they exist, are audio, public and free, from verified creators (Roblox, ProSoundEffects, APMOfficial). Titles match the table.
- All 103 files decoded and measured (length, silence, loudness, peaks). Nobody has listened to them.
- No hit sound starts late any more. In the first version Shatter came 0.3 s late, ThunderCrack 0.5 s and AirHorn 0.9 s; the new Start values fix that.
- Length: the long files used for short effects have one (Fizz, Applause, AirHorn, Rewind and others). Drumroll is a 9.2 s file without Length, but it is silent after about 3.4 s.
- All 12 loops are marked and are 13.8 s or longer. A show lasts at most 10.4 s, so the loop point is not reached inside a show. Only ToxicBubble (13.9 s) and ClockTick (13.8 s) could reach it if they play on into the card, and both have about a second of silence there.
- Volumes up to 8 are valid: the documented range of AudioPlayer.Volume is 0 to 10.
- ClockTick: the measurement shows no music under the ticks (it is 40 dB quieter between them). It ticks every 0.22 s with some gaps, so it is a fast watch and not one tick per second.
- Module: `--!strict`, table and rows frozen, stylua, selene and luau-lsp pass on the 10:41 version. A full `rojo build` passed on the earlier version.
- Every name used by the code in `src/client/Hatch` exists. The theme sections cover all 19 eggs.

## Not checked

- Nothing was played or imported in Roblox Studio, and no phone was used.
- I did not have the builder's original list of required names, so I checked against the names in the code and the 19 themes.
