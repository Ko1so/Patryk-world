# Asset pipeline audit and new pet recipe (M18, step 1)

Everything here was run and looked at on 2026-12-30 with Sculta 0.5.1 and headless Blender 5.3. Nothing was tested inside Roblox Studio; points that need that are listed in section 7.

## 1. Short version

- The 40 existing space eggs and pets are better than "programmer art", but not release quality as a set: 11 can stay, 13 need targeted fixes, 16 need rework.
- **No existing pet can be animated.** Every model is one mesh per colour slot for the whole body, so ears, arms, head and tail cannot move on their own.
- The most common flaw, ragged edges around bellies, masks and mouths, has one cause and one fix (section 4).
- **Recommended recipe: Sculta source, dense export, headless Blender finish.** Proven with a sample pet: 5,768 triangles, 23 closed meshes, about 15 to 25 seconds of machine time.
- Crack stages work without extra textures: split the shell with planes through the egg's centre over a glowing core. Proven on a new egg and tried on three shipped ones.
- The 64 core pets and 9 core eggs have no meshes at all. They are built from parts in `PetVisualBuilder.luau` and `EggModelFactory.luau`.

## 2. How a model gets into the game today

| Step | File | What happens |
|---|---|---|
| 1. Tables | `scripts/space_pack/models_a.py`, `models_b.py` | Each model is a list of `(slot, Sculta expression, colour)`. Units are studs, front is +Y, floor is z = 0. |
| 2. Prelude | `scripts/space_pack/kit.py` | Shared macros. `ball` is a sphere with 18 segments (line 4); `fin` scales by 0.28 and smooths at 48 degrees (line 26). |
| 3. Build | `scripts/space_pack/build.py` | Writes `assets/sculta/space/<model>.sculta`, runs `sculta eval --strict --scene` (line 45), checks every part is watertight, rebuilds once with a lift if the lowest point is off the floor (line 54). Output: `assets/models/space/<model>.glb`, one node per slot. |
| 4. Finish | `scripts/space_pack/finish_packs.py` (headless Blender) | See below. Output: ten `assets/models/space/packs/space_pack_<area>.glb`, each with 3 pets, 1 egg and 1 landmark. |
| 5. Looks | `scripts/space_pack/write_looks.py` | Generates `src/shared/Data/SpaceModelLooks.luau`: pack name, size in studs, colour per slot. |
| 6. Upload | by hand, task M16-02 in `docs/tasks.json` | Import the ten packs, export one `.rbxm` per pack to `src/shared/Assets/SpacePacks`. **Not done:** that folder does not exist, so the game shows fallbacks. |
| 7. Runtime | `src/shared/Utils/SpaceModels.luau` | Finds `<model>__<slot>` (line 44), clones, sets colour and material (lines 90-96), returns the offset from the model origin (line 103). If one slot is missing the whole model falls back (line 47). |

**What the Blender step does** (`finish_packs.py`): welds; for the 20 pets in `FUSE` (line 39) voxel-remeshes the body at 0.018 m and smooths it 7 times (lines 100-101); decimates the skin to 1,300 triangles and the model to 2,700 (pet), 5,200 (egg) or 6,500 (landmark) (lines 44-46); smooth shading at 42 degrees; moves the model onto the floor; bakes ambient occlusion into vertex colours (line 163); names meshes `<model>__<slot>` (line 126). It makes no UVs and no textures. Colour is applied in Roblox through `Part.Color`.

**Conventions to keep**

- Scale: 1 stud = 0.28 m in the GLB. The importer's *Scale Unit* defaults to Studs, so it must be set to Meters at upload ([3D Importer](https://create.roblox.com/docs/art/modeling/3d-importer.md)). Whether Meters gives exactly 0.28 m per stud: UNVERIFIED.
- Front: +Y in Sculta and Blender, -Z in glTF and Roblox.
- Pivot: bottom centre, geometry in model space, **no node transforms**. `write_looks.py` line 30 stops if a node has one.
- Slot materials (`SpaceModels.luau` line 21): `glow` is Neon, `glass` is Glass, `metal` is Metal, the rest SmoothPlastic.
- Eggs are centred by the code, not the mesh: `SPACE_EGG_CENTER = (0, -1.65, 0)` (`EggModelFactory.luau` line 947). New eggs must stay about 3.3 studs tall or that constant must change.

**Two other finishing scripts, not for this job.** `.agents/skills/sculta-to-roblox/scripts/finish_in_blender.py` is a generic hard-surface pass (Smart UV, edge split at 35 degrees). It replaces a slot's own colour with a preset when the slot name contains `metal`, `gold`, `glass`, `glow` and similar, unless `--preserve-existing-pbr` is given. `scripts/blender/build_test_sigma_pet.py` builds one bunny entirely in Blender.

**Triangle limit.** Roblox's documentation now says "Individual meshes can not exceed 20,000 triangles" ([specifications](https://create.roblox.com/docs/art/modeling/specifications.md)). The project rule is 10,000. Every mesh here is at or below 3,000, so nothing depends on it.

## 3. Quality of the existing models

Rendered from the finished packs, i.e. what the game would show after upload. Sheets: `renders/sheet_1_stellar_glacial.png` to `sheet_5_divine_patrik.png`, close-ups in `renders/closeup_flaws.png`. White models look transparent from behind in these renders: that is the renderer's even background light, not a mesh fault.

KEEP = shape and face are good enough to ship as a static model. FIX = keep the design, repair named parts. REWORK = redesign with the new recipe.

### Eggs

| Model | Verdict | Raw tris | Pack tris | Slots (tris) | Why |
|---|---|---|---|---|---|
| egg_chrono | **KEEP** | 9,760 | 5,246 | belly 108, body 448, glow 2594, metal 2096 | Best egg. Clock face, gears and ring read at once from any distance. |
| egg_neon | **KEEP** | 3,630 | 3,626 | accent 1122, body 840, dark 92, glow 1296, shine 276 | Clear theme, crisp. The pixel face is small; make it about 1.5x. |
| egg_toxic | **KEEP** | 7,884 | 4,870 | accent 604, body 554, glass 712, glow 3000 | Clean silhouette, slime drips read well, good contrast. Trim the glow slot (3,000 tris). |
| egg_divine | **FIX** | 9,852 | 5,098 | body 444, glow 494, metal 3000, shine 1160 | Good idea and shape. Wings are flat discs; give them real feathers. |
| egg_abyssal | **REWORK** | 7,388 | 5,194 | accent 1544, body 594, glow 1786, shine 1270 | Weakest egg. Tentacles are straight pipes with flat cut ends; the crown is white balls. |
| egg_glacial | **REWORK** | 2,164 | 2,164 | accent 448, belly 696, body 840, glow 180 | Icicles float below the snow cap with a visible gap. Crystals and colours are fine. |
| egg_infernal | **REWORK** | 9,524 | 5,194 | accent 1376, body 464, glow 810, horn 2544 | Horns are bead chains (18 spheres each), top flame is a blob, scales are lumpy balls. Strong silhouette worth keeping. |
| egg_patrik | **REWORK** | 8,508 | 5,268 | accent 1116, belly 184, body 514, dark 608, glow 2590, metal 256 | Rings cut across a tiny face; ears, crown, cabbage and rings compete. |
| egg_stellar | **REWORK** | 5,032 | 5,030 | accent 1120, belly 2514, body 840, glow 556 | Cream "drips" look like separate white pills stuck on; no flow. Half the triangles sit there. |
| egg_void | **REWORK** | 3,750 | 3,726 | accent 704, body 840, dark 80, glow 2102 | Egg itself is a plain black ovoid; the ring does all the work and the cracks show only in front. |

### Pets

| Model | Verdict | Raw tris | Pack tris | Slots (tris) | Why |
|---|---|---|---|---|---|
| pet_baby_kraken | **KEEP** | 8,918 | 3,486 | accent 566, body 1300, dark 348, glow 990, shine 282 | Big head, big eyes, clear silhouette. The mouth is a ring; replace it. |
| pet_cabbage_titan | **KEEP** | 6,466 | 2,694 | accent 1050, belly 356, body 756, dark 114, glow 302, metal 116 | Funny grumpy face, good character. The crown balances on a stem. |
| pet_cherub_lamb | **KEEP** | 9,284 | 2,694 | belly 358, body 1264, dark 314, glow 130, shine 628 | Cute, fluffy silhouette. Square legs and disc wings are minor. |
| pet_cupcake_cat | **KEEP** | 5,662 | 3,338 | accent 288, belly 516, body 1300, dark 546, glow 324, shine 364 | Charming, instantly readable. Arms are only nubs. |
| pet_gear_turtle | **KEEP** | 8,460 | 3,506 | accent 132, belly 132, body 1300, dark 266, glow 132, metal 1278, shine 266 | Good shell and gears; no mouth. |
| pet_pixel_robot | **KEEP** | 2,582 | 2,582 | accent 1142, body 436, dark 276, glow 728 | Best hard-surface pet: readable screen face, clean bevels. |
| pet_star_unicorn | **KEEP** | 8,552 | 3,706 | accent 762, body 1300, dark 476, glow 250, metal 208, shine 710 | Clear read. Face small, wings are discs. |
| pet_sun_lion | **KEEP** | 9,830 | 3,558 | accent 1114, belly 354, body 1300, dark 362, glow 94, metal 92, shine 242 | Best organic pet: mane, crown, friendly face. |
| pet_acid_axolotl | **FIX** | 7,612 | 3,442 | accent 1156, belly 306, body 1298, dark 376, shine 306 | Mouth patch reads as a moustache; no smile. |
| pet_baby_dragon | **FIX** | 9,540 | 3,552 | accent 1374, belly 368, body 1300, dark 246, shine 264 | Good face; wings are flat slabs, belly edge ragged. |
| pet_clockwork_owl | **FIX** | 7,312 | 3,502 | belly 136, body 1300, dark 272, glow 272, metal 1250, shine 272 | Gear glasses are excellent; belly is a jagged polygon. |
| pet_donut_snail | **FIX** | 5,728 | 2,694 | accent 582, belly 370, body 774, dark 510, glow 118, shine 340 | Fun; donut outline is visibly polygonal, mouth is a black slab. |
| pet_frost_penguin | **FIX** | 5,362 | 3,364 | accent 396, belly 570, body 1300, dark 370, glow 80, scarf 278, shine 370 | Appealing, but eye masks and belly have ragged edges. |
| pet_gummy_bear | **FIX** | 7,132 | 3,370 | accent 518, belly 690, body 1300, dark 518, shine 344 | Good face; belly outline is jagged. |
| pet_hourglass_fox | **FIX** | 5,918 | 3,366 | belly 522, body 1300, dark 522, glass 116, glow 222, metal 336, shine 348 | Clever idea; the tail floats beside the model with a gap. |
| pet_ice_seal | **FIX** | 6,086 | 3,364 | accent 526, belly 514, body 1300, dark 526, glow 148, shine 350 | Nice face; small ragged edge under the chin. |
| pet_mutant_frog | **FIX** | 8,104 | 3,398 | belly 278, body 1300, dark 662, glow 662, shine 496 | Great character; pupils and belly outline are broken polygons. |
| pet_phoenix_chick | **FIX** | 13,540 | 3,730 | accent 276, belly 220, body 1300, dark 144, glow 1646, shine 144 | Good base; polygonal eyes, zigzag belly, shapeless crest and tail. |
| pet_space_whale | **FIX** | 6,810 | 3,436 | belly 154, body 1300, dark 308, glow 1366, shine 308 | Good shape; eyes too low and far apart, ragged mouth line. |
| pet_void_cat | **FIX** | 4,974 | 3,192 | accent 286, body 1300, dark 446, glow 1160 | Good pose and ring; near-black body loses its shape. |
| pet_angler_fish | **REWORK** | 4,650 | 2,696 | accent 212, body 1044, dark 630, glow 210, shine 600 | Good lamp; teeth are a mess and it reads scary rather than cute. |
| pet_arcade_dino | **REWORK** | 2,240 | 2,240 | belly 184, body 860, dark 368, glow 460, shine 368 | Eyes sit on the sides of the head, so there is no face from the front. |
| pet_disco_dog | **REWORK** | 5,370 | 3,256 | accent 730, belly 446, body 1300, dark 222, glow 374, shine 184 | Visor hides the eyes, headphones hover off the head. |
| pet_eclipse_moth | **REWORK** | 6,264 | 2,696 | accent 574, body 334, dark 624, glow 1164 | Blank yellow eyes, no mouth, only 334 tris on the body. |
| pet_magma_golem | **REWORK** | 3,936 | 2,716 | accent 60, body 610, glow 2046 | Pile of coal balls; dot eyes, no expression. |
| pet_patrik_emperor | **REWORK** | 6,220 | 2,696 | accent 240, belly 160, body 612, dark 434, glow 1098, metal 152 | Blocky style clashes with the others; tiny eyes, cape is a slab. |
| pet_shadow_serpent | **REWORK** | 13,610 | 3,632 | accent 1124, belly 100, body 1300, dark 200, glow 908 | Head tiny against the coils; the face is lost at pet size. |
| pet_slime_blob | **REWORK** | 6,628 | 3,266 | dark 548, glass 1300, glow 810, shine 608 | Glass body: insides and face mix together. Use an opaque jelly look. |
| pet_snow_yeti | **REWORK** | 9,726 | 3,600 | accent 1188, belly 548, body 1300, dark 328, shine 236 | Face patch is a jagged polygon; eyes small; body is one white mass. |
| pet_sofa_patrik | **REWORK** | 7,100 | 2,694 | accent 148, belly 140, body 532, dark 380, glow 256, pattern 1238 | Same blocky hare on a sofa; the face is a few pixels at pet size. |

The three rare pets of each area reuse the same three models in other colours, so these 30 meshes cover all 60 space pets.

### Flaws that repeat

1. **Ragged colour patches** (penguin, yeti, chick, owl, frog, bear, whale). Belly and mask are separate balls that graze the skin at a flat angle, and both surfaces are then decimated separately.
2. **Polygonal eyes.** Eyes are 18-segment balls that share the general decimation budget. The face is where players look, so it should be the last place to save.
3. **Small eyes, few mouths.** Most pets have no real mouth, no cheeks and no iris colour.
4. **Bead-chain horns** (`spike` in `kit.py` is 18 spheres in a row).
5. **Flat wings and capes.**
6. **Mixed styles:** round toy animals next to blocky hares and dinos.

Other models, for reference (`renders/other_models.png`): `king_patrik_pet`, `patrik_hare` and `world1_gear_pet` are low-poly block figures (488 to 1,188 tris) and do not match. `test_sigma_patrik_pet` (5,860 tris) is clean and close to release quality. `egg_rocket` is good.

## 4. The better recipe, proven with a sample

Sample: **Comet Fennec**, source `sample/comet_fennec.sculta`. Result: `sample/pet_comet_fennec.glb`. Pictures: `renders/sample_final.png`, `renders/sample_same_budget.png`.

### Rules that make the difference

1. **Skins are functions of an inflation `g`.** `headskin(0)` is the skin. A patch is `headskin(0.02) | intersect(cutter)`. It follows the skin exactly and its outline is one clean curve. Used for face mask, cheeks, mouth, star, belly, paws, inner ears and tail tip.
2. **Blend with `smooth_add(other, r, voxel_size=0.05)`** (studs). Coarser voxels leave visible ripples; `subsurf` on a coarse blend does not remove them. Go fine, then decimate.
3. **Eyes are three stacked domes** (dark, iris, pupil) plus two white highlights. The sphere's pole faces the viewer, so the outline is round with few triangles. Leave at least 0.02 studs between layers, or they cut through each other. Never decimate the eyes.
4. **Proportions:** head about 60 % of the height without ears, eyes about a third of the head height, eyes low and wide, cheeks below the outer eye corners, open smile with a tongue.
5. **One mesh per moving part and slot**, named `<part>__<slot>`. Overlap parts generously at the joints.
6. **Joints are written in the source** as `#@joint earL 0.56 -0.02 2.95` lines, so code and mesh share one source.

### Pure Sculta or Blender finish?

| | A: pure Sculta | B: Sculta + headless Blender |
|---|---|---|
| Triangles | 8,462 normal, 5,628 at the same budget | **5,768** |
| Look at the same budget | Slightly angular belly and patches, star loses its shape, left and right differ | Round shading, clean patches, symmetric |
| Budget control | A ratio per part, by trial | Exact target, shared by importance |
| Shadow in vertex colours | `vcolor(ao=)` exists, not tested | Yes, eyes excluded so a blink leaves no stain |
| Machine time per pet | 10 to 18 s | 10 to 15 s Sculta + 6 to 7 s Blender |
| Closed meshes | 23 of 23 | 23 of 23 (0 non-manifold edges) |

**B is release quality and is the one to use.** A is close, and is fine for quick previews. The Blender step (`sample/finish_pet.py`) dissolves faces hidden inside the skin, decimates symmetrically, copies the dense model's normals onto the light mesh, and bakes soft shadow. Subdivision is not part of it: it adds triangles without adding shape once the source is dense.

The bigger gain comes from the source rules above, not from Blender: A at 5,628 triangles already beats the shipped pets.

### Commands

```bash
cd "c:/Roblox studio production/uus/eggs/_base/step1/sample"
bash run.sh                 # both versions + renders, 30 to 47 s in total

# or step by step, for a new pet:
sculta eval --strict --scene --out preview.glb my_pet.sculta        # HI = 0, quick look
sed 's/^HI = 0/HI = 1/' my_pet.sculta > my_pet_hi.sculta
sculta eval --strict --scene --out my_pet_hi.glb my_pet_hi.sculta   # dense export, about 1 MB
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
"$B" -b --factory-startup --python finish_pet.py -- my_pet_hi.glb pet_my_pet.glb pet_my_pet 5200
"$B" -b --factory-startup --python render_glb.py -- out front34,front,side,back34 700 pet_my_pet.glb
"$B" -b --factory-startup --python pose_test.py -- pet_my_pet.glb my_pet.sculta out
python sheet.py sheet.png 2 600 "front=out/pet_my_pet_front.png" "side=out/pet_my_pet_side.png"
```

The last number of `finish_pet.py` is the target for everything except the eyes' extra detail; 5200 gives 5,768.

### Scripts in `sample/`

| File | Use |
|---|---|
| `comet_fennec.sculta` | Copy this as the starting point for a pet |
| `finish_pet.py` | Blender finish. Budget shares per part are in `SHARE` |
| `render_glb.py` | Renders any GLB, or one model of a pack (`pack.glb@pet_name`) |
| `pose_test.py` | Moves the parts around their joints and renders: proves a pet animates |
| `comet_egg.sculta`, `fracture_egg.py`, `crack_test.py` | Egg, shard splitter, crack stage renders |
| `sheet.py`, `tris.py` | Contact sheets, triangle counts |

### Lessons that cost time

- `prism` is a built-in name in Sculta; a macro cannot use it.
- Sculta's GLB shares one mesh between identical or mirrored parts. In Blender, make them single-user before editing.
- Blender's render output resolves relative paths against the drive root. Use absolute paths.
- With a chibi head, arms raised more than about 60 degrees go into the cheeks (see the happy pose). Swing arms outwards, or move them out while they rise.

## 5. Recommendations

### Triangle budgets

| Asset | Budget | Evidence |
|---|---|---|
| Pet for hatch, inspect and follow | 5,000 to 6,000 | Sample 5,768 |
| Pet for crowds (plot meadow), one mesh per slot | 2,500 to 3,000 | Shipped packs: 2,240 to 3,730 |
| Whole egg | 2,000 to 3,500 | Sample 2,434; `egg_glacial` 2,164 |
| Shattered egg, loaded only for the hatch | 8,000 to 10,000 | Sample 8,080 with 12 shards |
| One mesh | under 3,000 | Largest shipped slot is 3,000 |

The mesh count matters more than the triangles. Roblox ranks draw calls above triangle count and merges identical meshes that share an asset ID ([docs](https://create.roblox.com/docs/performance-optimization/improve.md)). The sample has 23 meshes against 4 to 7 for a shipped pet. That is fine for one hero pet, but not for a meadow full of them. So export **two versions from the same source**: an animated hero, and a merged crowd version named exactly as today.

### Slots

`body`, `belly`, `accent`, `dark`, `iris`, `shine`, `blush`, `glow`, `metal`, `glass`. Put the tongue in `blush`. Use at most 8 per pet. `body` stays the slot that Golden, Diamond and other finishes are painted on (`SpaceModels.GetSkinSlot`).

### Names

- Animated: `<model>__<part>__<slot>`, for example `pet_comet_fennec__earL__belly`.
- Crowd version and whole eggs: `<model>__<slot>`, unchanged.
- Parts: `torso`, `head`, `eyes`, `jaw`, `earL/R`, `armL/R`, `legL/R`, `wingL/R`, `tail`, `prop`. `eyes` is separate so a blink is just a squash.
- Eggs: `<model>__shard01__<slot>` and `<model>__core__glow`.

Code needed: `SpaceModels.luau` line 44 looks for two-part names and `SlotPart` has no part name; add `PartName` and `Joint`. `write_looks.py` should also write joints. Pose formula: `world = root * joint * pose * joint:Inverse() * Offset`, with ears and eyes also multiplied by the head's pose. This fits the existing one-call-per-frame `BulkMoveTo` in `PlotPetMeadowController` and `ActiveBuddyController`.

### Atlas texture or colour slots: keep colour slots

- Recolours and finishes already work by setting `Part.Color` and `Material` per slot (`SpaceModels.Copy`, `buildSpacePet`). With an atlas each recolour becomes another texture.
- Neon and Glass are part materials. One textured mesh cannot be part neon.
- `SurfaceAppearance` has a `TintMask` mode ([AlphaMode](https://create.roblox.com/docs/reference/engine/enums/AlphaMode.md)), but it gives one tint per mesh.
- Flat colours suit the style, need no texture upload and stay sharp up close.
- Keep the soft shadow in vertex colours. The importer reads them unless *Ignore Vertex Colors* is on, and a community guide says they are multiplied with the part's colour ([guide](https://devforum.roblox.com/t/vertex-colored-meshes-using-blender-and-studio/3050119)).

An atlas is only worth trying for the crowd version, if mesh count turns out to be a problem.

### Crack stages

Proven in `renders/sample_crack_stages.png` with `sample/fracture_egg.py`:

1. The shell is the egg's surface plus a copy scaled to 90 %.
2. 60 small cells are grouped into 12 shards, which gives zigzag edges.
3. **Every cut plane passes through the egg's centre.** Neighbouring walls therefore match exactly, decorations are cut by the same planes, and each shard can move straight out without scraping.
4. The shell keeps the whole egg's normals, so the closed version shows no seams.
5. A core at 86 % in the `glow` slot shines through as soon as shards move.

| Stage | Loose shards | Push (studs) | Tilt (degrees) |
|---|---|---|---|
| Whole | 0 | 0 | 0 |
| Hairline | 35 % | 0.05 | 1.5 |
| Cracked | 70 % | 0.12 | 4 |
| Bulging | all | 0.24 | 7 |
| Burst | all | 1.15 and flying | 38 and spinning |

No meshes are swapped between stages; only shard positions change. Loosen the shards facing the camera first. Show the normal egg until the first crack, then swap in the shards.

**Decorations must be thin:** end each one with `| cut(egg(-0.05))`. Otherwise it reaches into the core and shows its inside when the egg opens.

The splitter also ran on three shipped eggs (`renders/existing_eggs_cracked.png`) and gives a usable result, but with 54 to 120 open edges and small dents, because their decorations are solid balls. They need the thin-decoration change first. The sample egg has 5 open edges, all in decorations; its shell is closed.

## 6. Suggested order

1. Move `finish_pet.py`, `fracture_egg.py` and `render_glb.py` into `scripts/`, with the macros from the samples in `kit.py`.
2. Extend `SpaceModels.luau` and `write_looks.py` for parts and joints.
3. Import the sample pet and shattered egg into the test place and check section 7 **before** 19 eggs are made this way.
4. Then models: new eggs and hero pets with this recipe; re-cut patches on the FIX list; redesign the REWORK list.

## 7. Not verified

- Nothing was imported into Roblox. Unknown: the look of the soft shadow, whether imported normals are kept, and the size after import.
- That vertex colours are multiplied with `Part.Color` comes from a community guide, not official documentation.
- Neon and Glass inside a ViewportFrame were not checked. The core may look flat there.
- The frame cost of 23-mesh pets and 28-mesh eggs on phones was not measured.
- Renders use Blender lighting, so colours in Roblox will differ somewhat.
- Verdicts in section 3 are one reviewer's judgement from still pictures.

`renders/` is about 39 MB and `eggs/` is not in `.gitignore`: decide before committing.
