# Creator tools

They build the models of a hatch show (or of an egg and its pets), take pictures of them, play the show and check it, all without Roblox Studio. Art style and rules: `EGG_GUIDE.md` and `eggs/WORLD_SHOWS.md`. What a show can do: `eggs/_base/WORLD_API.md`.

```sh
T="c:/Roblox studio production/uus/eggs/_base/tools"
```

There are two kinds of folders. Give a tool the name or the path; every tool prints its options with `--help`.

| Folder | What is in it | Goes to |
|---|---|---|
| **Show folder** `CloudEgg/show`, `sample/show` | `pack.json` with `Show<Rarity>`, giants, props, skies, `show.luau`. No egg, no pets | `Hatch/Eggs/<Rarity>.luau`, pack `Show<Rarity>` |
| **Egg folder** `CloudEgg`, `sample` | egg and pet models, `pets.luau` | `Hatch/Pets/<Rarity>.luau`, pack `<Rarity>` |

**The usual round of a show:** `build` → `look` → `preview` (each tier, wide and upright) → `check` → `install`. For an egg folder: `build` → `look` → `motion` (each pet) → `install`. Pictures go to `captures/` of that folder. Look at every one. How a show is made, step by step: `EGG_GUIDE.md`, "Making a show".

**Which egg is in the picture?** The one that players have today. `lune/today.luau` runs the game's own `EggModelFactory` and `PetVisualBuilder` and hands the result through the game's adapter (`HatchAdopt`, `HatchShell`, `HatchPetMotion`) to the show. With `--finished` it is the built egg and pet of the egg folder. `preview.py CloudEgg` means `CloudEgg/show --finished` when the egg folder has no `show.luau` itself.

@@TIMES@@

With several people at work, waiting for Blender comes on top. The tools say so.

## Commands

### build.py: models

```sh
python "$T/build.py" CloudEgg              # everything that changed
python "$T/build.py" CloudEgg bunny        # only models with "bunny" in the name
python "$T/build.py" CloudEgg egg --force  # again, although nothing changed
```

Runs Sculta in strict mode, finishes the models in Blender (edges, soft shadow, paint), breaks the egg into shards and calls `pack.py`. Prints one line per model:

```
model                            tris  meshes  open   size (studs, w x h x d)
egg_shards                       7328      13     0   2.70 x 3.30 x 2.70   built
pet_comet_fennec                 4514      18     0   2.99 x 4.26 x 3.62   unchanged
```

`open` must be 0: open edges are holes. Then follow lines that begin with

- `PROBLEM`: a limit is broken or something is missing. Exit code 1, `install.py` refuses.
- `WARN`: allowed, but usually wrong. A pet deeper than 1.25 times its height, a part thinner than 0.1 studs, a set piece that does not stand on 0, a mesh without `__slot`.

### look.py: how it looks

```sh
python "$T/look.py" CloudEgg/show            # giants and props of the show
python "$T/look.py" CloudEgg                 # all models of the egg folder, also the cracked egg
python "$T/look.py" CloudEgg bunny           # one
python "$T/look.py" CloudEgg egg_shards      # the cracked egg, closed
python "$T/look.py" --family CloudEgg        # captures/family.png: all pets at one scale, in colour and in black
```

`captures/look_<name>.png`: four views, the black shape, a thumbnail and the triangles of each part. Pets also in gold and dark matter: only the coat may change colour, the face must still read.

### motion.py: how a pet moves

```sh
python "$T/motion.py" CloudEgg "Cloud Bunny"
python "$T/motion.py" CloudEgg --all --no-picture    # only the numbers
```

`captures/motion_<pet>.png`: eight pictures of `Reveal` over its `RevealSeconds`, twelve of one `Idle` loop. The numbers come from 60 seconds of `Idle`: loop length, lowest point, parts that never move, jumps, parts that leave their joint. `PartTint` is shown. A `Stage` is not: see it with `preview.py --pet`.

### preview.py: the real show as a contact sheet

```sh
python "$T/preview.py" CloudEgg/show --tier Legendary                    # 20 pictures over the whole show
python "$T/preview.py" CloudEgg/show --tier Legendary --aspect 9:19      # upright phone
python "$T/preview.py" CloudEgg/show --tier Rare --strip 2.4             # 8 pictures around one moment, 0.06 s apart
python "$T/preview.py" CloudEgg/show --tier Secret --count 8 --events    # eight pets; prints every sound, burst and flash
python "$T/preview.py" CloudEgg/show --tier Secret --pet "Pet Name"      # any pet of the game, also secret and exclusive ones
python "$T/preview.py" CloudEgg/show --tier Rare --reduced --quality 1   # reduced motion on a weak phone
python "$T/preview.py" CloudEgg/show --tier Rare --skip-at 1.5           # the player skips
python "$T/preview.py" CloudEgg/show --tier Rare --finished              # with the finished models of the egg folder
python "$T/preview.py" CloudEgg/show --tier Rare --width 960 --fine      # big and smooth, for a last look
```

Runs the same code as the game, in Lune, and renders it in Blender. The first line it prints tells how the pet arrives and when Pop, Card and Settle are. `PROBLEM` means that a model or a sound does not exist, or that the show uses a part that the egg does not have. The secret show is played with a secret pet, because only those get it.

`--times=0,0.5,2` shows exact seconds. The way in lies before 0 and the way out from 1000 s on: `--times=-0.25,-0.1,0,1000.05,1000.3` (mind the `=`).

What the pictures cannot show: sound, Roblox's own light and bloom, and the exact look of particles.

### check.py: plays everything and measures

```sh
python "$T/check.py" CloudEgg/show                 # before every install
python "$T/check.py" CloudEgg/show --quick         # one pet, normal settings, while you work
python "$T/check.py" CloudEgg/show --tier Secret
python "$T/check.py" _secrets --host sample        # a folder of pets without an egg: its pets in the show of another egg
```

Plays each tier with one pet and with eight, normal, with reduced motion and at the lowest quality, one HUGE pet, once per tier with the finished models of the egg folder (when there are any), twice in a row, and skipped at five moments. The vault has only a Rare and a Legendary show.

- The first table counts the whole stage, also what is behind the camera.
- **The second table counts what the camera sees at the heaviest moment**, at quality 3 on a computer and at quality 1 on a phone. Limits: 120,000 / 45,000 triangles, 150 / 110 meshes (`HatchConfig.Budget`); every further pet of a multi-hatch may add 4,600 triangles and 19 meshes. Today's egg, its cracks and its pet are 60 to 90 small parts; they are not the show's doing and count as 27 meshes. When it is too much, a `WARN` names the three biggest models of that moment.
- `FAIL` must be fixed: length of a tier, `TierHint` not exactly once, a missing model or sound, a pet outside the picture or under the card, a skip that ends differently, anything that still changes after Settle, and **a part of the egg or the pet that the model does not have** (`ctx.Egg.Pose.cap` without asking `if ctx.Egg.Def.Parts.cap then`).
- `WARN` is worth a look: too much in view, the time from Pop to Card, too many flying pieces.

### install.py: into the game

```sh
python "$T/install.py" CloudEgg/show --check    # all checks, formats nothing and copies nothing
python "$T/install.py" CloudEgg/show            # the show and its models
python "$T/install.py" CloudEgg                 # pets.luau and the pack of the egg
```

Formats the script, runs Selene, the type check, `pack.py` and `check.py`, then copies `show.luau` to `src/client/Hatch/Eggs/<Rarity>.luau` (without the word `Show`; the vault: `Exclusives.luau`) and `pets.luau` to `src/client/Hatch/Pets/`. Copies nothing when one step fails. The second line of a copy names its source: edit that one. `eggs/_secrets/show` has no `show.luau`, so only its pack is written. The meshes still have to be uploaded: `src/shared/Assets/HatchPacks/<Pack>.rbxm`.

### The small ones

| Command | What it does |
|---|---|
| `python "$T/pack.py" CloudEgg --check` | Table of sizes against the limits, writes nothing. Without `--check` it writes `src/shared/Data/HatchModels/<Rarity>.luau`, `eggs/_base/testplace/dev/<Rarity>.luau` and `assets/models/hatch/hatch_<rarity>.glb`. `build.py` does that for you. |
| `python "$T/typecheck.py" CloudEgg/show` | Types of `show.luau`, or of `pets.luau` in an egg folder. Prints `no type errors` or one line per error. Without a folder: the shared hatch code. |
| `python "$T/pets_to_config.py" --check` | Do the game's pet names and odds match `eggs/briefs.json`? **Without `--check` it writes `CorePetConfig.luau` and `PetRenames.luau`.** |
| `python "$T/blender.py" --status` | Who has Blender and who waits. |
| `python "$T/glb_dev.py" <out folder> <pack.glb>` | Mesh data for the local test place. `pack.py` calls it. |

## pack.json

A show folder:

```json
{ "rarity": "ShowCommon",
  "shared": true,
  "pets": {},
  "props": ["giant_sleeper", "prop_pillow", "w_kite"],
  "giants": { "Sleeper": ["giant_sleeper"] },
  "domes": { "dome": { "radius": 150, "style": "clouds", "stops": [[-1, "#ffbe78"], [0, "#ff9ec4"], [1, "#1a1050"]] } } }
```

An egg folder:

```json
{ "rarity": "Common",
  "pets":  { "Cloud Bunny": "pet_cloud_bunny" },
  "tiers": { "Cloud Bunny": "Common" } }
```

| Key | Meaning |
|---|---|
| `rarity` | One word; the name of all files made for the game. `Show<Rarity>` in a show folder |
| `shared` | `true` in a show folder (and in the shared packs `fx` and `world`): no egg is expected |
| `stand_in` | Only the sample needs it: the egg of the game that plays its part (`Cosmic`) |
| `pets` | Name in the game → file |
| `tiers` | Which show the tools use for a pet. Only needed when the pet is not in `eggs/briefs.json` |
| `props` | All other models. `w_*` are set pieces that stand around several times and have the smaller limit |
| `giants` | Models that together are one giant: bigger limit, counted together |
| `domes` | Several skies by name, each plain or painted: `{ "dome": { "style": "aurora", ... }, "dome_deep": {...} }`. All settings: top of `sky.py`; pictures: `python "$T/sky.py" <egg folder>` |
| `shards` | `false`: the egg opens and never breaks (a vault door). No cracks, no `egg_shards`. `ctx:Shatter` would only make such an egg vanish: leave it out |
| `base` | Only for the shared pack `world` |

| Limit | Triangles | Meshes |
|---|---|---|
| Pet | 4,600 | 16, and up to 3 more for the coat |
| Egg (3.6 wide, 3.9 high, 3.0 deep) | 3,600 | 8 |
| Shards | 9,500 | 40 |
| Prop | 3,200 | 8 |
| Set piece (`w_*`), only a warning | 1,500 | 3 |
| Giant, all its models together | 9,000 | 14 |
| Sky dome | 8,000 | 1 plain, 12 painted (with a `style`) |

The numbers live at the top of `pack.py`.

## Names and lines in a .sculta file

**The name before the `=` counts, not the one inside `mat()`:** `earL__fur = ... | mat("fur", ...)` is slot `fur` of part `earL`. Start helper shapes with `_`, or a second copy of them ends up in the model.

- **Parameters of a `def` can be seen inside other functions.** A parameter called `x` breaks `mirror(x)` in a helper that is called there ("expected string"): use other names.
- Slots `glow*`, `glass*` and `metal*` keep their own material. `sky*` is only special in a sky dome.
- **The coat** is the slot that covers most of a pet. Gold, silver, diamond and dark matter pets recolour it and nothing else. Name it with `#@coat <slot>` when the tool picks the wrong one.

| Line | Meaning |
|---|---|
| `#@joint <part> <x> <y> <z> [parent]` | Where a part turns, in studs, Sculta axes (front = +Y, up = +Z). Every moving part needs one |
| `#@tris <n>` | Triangles of this model |
| `#@shade <slot> <#bottom> <#top>` | Vertical gradient |
| `#@fade <slot> <#front> ... <#back>` | Gradient from front to back, 2 to 6 colours: tails, flames, beams. `#@shade` and `#@fade` work on glow slots too |
| `#@coat <slot>` | Pet: the slot that changes with gold and diamond |
| `#@soft off` | No painted shadow |
| `#@shards <n>`, `#@seed <n>` | Egg: number of pieces (8 to 14 look best, 6 to 16 work), another way to break |
| `#@inner <#colour>` | Egg: inside of the shell |
| `#@include <file.sculta>` | Puts that file here |

## Cracks made by hand

Normally the tool breaks the egg. When it should open in its own way (a zigzag, a lid, petals), model the pieces yourself:

1. `cp eggs/_base/sample/egg_shards.example.sculta eggs/<Egg>/egg_shards.sculta`. The example opens the egg in two zigzag halves with sponge cake inside.
2. Pieces are `shard01__<slot>`, `shard02__<slot>` and so on, 2 to 16, without a gap. `core__glow` is the light inside; the tool makes one when you leave it out.
3. `#@include egg.sculta` gives you the shapes of the egg. A slot that the egg has too takes paint and shading from the egg, so the closed pieces look like the whole one. Any other slot is only seen inside.
4. `build.py <Egg> egg`, then `look.py <Egg> egg_shards`: closed, no seam may show. Then `preview.py <Egg> --tier Common --strip <pop>`.

Pieces need thickness (cut the egg with a smaller egg), and `open` must be 0.

## Several people on one PC

- Each egg has its own folder, its own files and its own temporary folders. Two people can run any tool at the same time, even on the same egg. Generated files are written beside the old one and swapped in at once, so nobody reads half a file.
- **Blender runs for two at a time.** The rest stand in line: `waiting for Blender, 12 s so far: busy with CloudEgg preview Rare for 8 s ...; I am next`. An egg that already has a job stands behind the others. On a strong PC `HATCH_BLENDER_SLOTS=3` lets more in; it must be the same for everyone.
- When a tool is killed, its place is freed by the next one that looks. Nothing has to be deleted by hand.
- Blender runs without a window and at low priority. It never touches a Blender that somebody has open. Another program: `HATCH_BLENDER="C:/.../blender.exe"`.
- A changed tool or engine changes the results. When a show suddenly fails with an error inside `src/client/Hatch/`, somebody is working on the engine: read `eggs/_base/step2/progress_engine.md` before you search in your own show.

## Files

| File | Job |
|---|---|
| `build.py`, `bl_build.py`, `bl_finish.py`, `bl_fracture.py` | Sculta, finish, cracks |
| `pack.py`, `glb_dev.py`, `models.py` | Game data, limits, reading models back |
| `look.py`, `bl_look.py`, `motion.py`, `preview.py`, `show_run.py`, `bl_show.py`, `bl_scene.py` | Pictures |
| `check.py`, `typecheck.py`, `install.py` | Checks and copying |
| `lune/` | Runs the real hatch modules outside Roblox; `today.luau` builds the egg and the pets that players have now |
| `blender.py`, `common.py` | Blender queue, shared helpers |
| `rokit.toml` | Version of Lune |
