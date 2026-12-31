# Progress: creator tools (Python part)

Finished 30 December 2026, 21:57. Files: `eggs/_base/tools/*.py` (not `lune/**`, `bl_show.py`, `sky.py`, `bl_sky.py`), `eggs/_base/tools/README.md`, `eggs/_base/sample/` (not `show.luau`).

## Done
- pack.py: coat split (one colour for the whole coat, `Coat = true`), sky slots only in domes, WARN list, `"shards": false`, `"giants"`, new limits. `domes_of()` is the one place for skies: sky.py hooks in there
- build, look, motion, preview, check, install run on the sample; pictures looked at (gold and dark pet, wide, upright, eight pets, strip, reduced quality)
- guests of other packs, Stage, PartTint, RevealSeconds, eggs without shards, hand-made cracks (`sample/egg_shards.example.sculta`): tested
- warnings tested with wrong models on purpose: too deep, too thin, egg above the ground, set piece in the ground, mesh without `__slot`
- check.py: second table with what the camera really sees; limits and Pop to Card come from HatchConfig (`show_run.hatch_config()`)
- Blender: two slots, queue, low priority. Four tool chains side by side ran clean
- pets_to_config.py: `--help` no longer writes
- README.md; everything called ToolTest deleted

## For others
- engine: `sample/show.luau` still has the old lengths, so check.py says FAIL and install.py refuses. With 2.9/3.9/4.4, 5.2/7/7.6 and 8.6/11.4/12 it passes
- engine: times before 0 and from 1000 s on are passed on by preview.py; `lune/record.luau` still raises them to 0 and plays 1000 s
- engine: the outline counts the best pet twice (36 meshes); with the shards that is 71 of 70 at quality 1
- guide: EGG_GUIDE.md section 5 says `mat("earL__fur")` names a piece. The name before the `=` counts. Section 4 has the old dome and stage limits
