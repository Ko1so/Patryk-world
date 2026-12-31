# Arcade Egg (`Neon`, folder `eggs/ArcadeEgg`)

Theme: **ARCADE STATION**.
The house rules in `eggs/BRIEFS.md` count for everything here. Sizes are in studs, width x height x depth. The ground is y = 0, the viewer stands on -Z, **+X is screen-left**. Nothing in this brief has been seen in the game yet.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 13, "Three clicks". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#0E0B26` | fills the screen between lobby and stage |
| Main | `#8E8AA8` | cubes of the egg, cabinets |
| Accent | `#23E6F2` | floor lines, light bands: the one thing you should look at |
| Light | `#F2FBFF` | tokens before the hint, flash, card |
| Dark | `#080616` | shadows, outlines, pupils |

Core light `#7DFF6A` until the rarity light. Main sky, stops (height, colour): [-1, `#05040F`], [-0.05, `#2B1266`], [0.02, `#7A1FA8`], [0.2, `#1B1450`], [1, `#07061A`]

## The egg
**Shape.** A stepped voxel egg (3.4 x 3.7 x 2.9 with the stick) of rounded cubes, no smooth curve anywhere. Screen on the front (1.4 wide) with a pixel face, joystick on top, two big buttons as cheeks, coin slot as a navel. No other egg has steps in its outline.

**Materials.** Cubes console grey with a thin lighter edge, so that the egg stands out from the black world; two light bands painted cyan; face `glow` green, few large pixels; buttons magenta and cream; ball of the stick coral.

**Parts and meshes (5 of 8).** `shell` (all cubes, screen, slot), `faceA` and `faceB` (two expressions, one is hidden), `buttons`, `stick`.

**Idle.** Two-frame animation on purpose: it hops in steps, never smoothly. One step takes 0.05 s, then it rests, at most 8 steps a second. The face blinks, the stick moves by itself.

**How it is made to crack:** `hand, 14`, square groups of cubes: four at the bottom, six in the middle, four on top. In `egg_shards.sculta` every group gets a `#@joint` that lies straight left, right, up, in front of or behind the middle of the egg. `Shatter` pushes a piece away from the middle through its joint, so all pieces leave at right angles.
1. 0.35: single groups slide out like drawers.
2. 0.7: the three layers have jumped a quarter turn out of place, green light between them.
3. 1.0: they snap back, one after the other, bottom to top: click, click, click. A combination lock.

**How the layers turn.** The system owns the real shards, so the show turns a copy: `ctx:Prop("shards")` for the cubes and `ctx:Prop("egg")` with `Hidden.shell` for face, buttons and stick (they ride with their layer). Hide the real egg while the copies play, swap back 0.05 s before Pop: by then every layer is in its right place and nobody sees the change. Set `Config.AllowOffscreen = true`, or `check.py` misses the egg. The swap and `Shatter` after it were tried with the sample egg in the offline check, on every skip.

## Pets
**Family.** Characters from games that never existed. Rounded cubes and straight edges, one screen or light on each. They move in clear steps: 0.1 s of movement, then rest. No jump within one frame, `motion.py` reports it. Only the Legendary moves smoothly. No pet of this egg uses `Stage`.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Pixel Robot** | - | 500 | 1 in 2 | x1 | Common | cube robot biped | `pet_pixel_robot` |
| **Disco Dog** | - | 300 | 1 in 3.3 | x1.1 | Common | dancing biped dog | `pet_disco_dog` |
| **Arcade Dino** | - | 130 | 1 in 7.7 | x1.25 | Common | stout square-spiked dinosaur hugging a joystick | `pet_arcade_dino` |
| **Glitch Robot** | - | 50 | 1 in 20 | x1.75 | Rare | sliced floating robot | `pet_glitch_robot` |
| **Boombox Dachshund** | Phonk DJ Dog | 18 | 1 in 56 | x2.5 | Rare | extra-long dog across the picture with a boombox as its middle | `pet_boombox_dachshund` |
| **Final Boss Dino** | - | 2 | 1 in 500 | x6 | Legendary | giant floating head with two fists | `pet_final_boss_dino` |

**Pixel Robot** (Common). Silhouette: cube head with a large screen, antenna ball, thick short arms. Face: a pixel smile that changes into a heart (`PartScale` swaps the two). Colours: white-lilac shell, magenta hands, cyan screen. Idle: marches on the spot, eight steps in two seconds; every 6 s the heart. Reveal: builds itself from below, legs, body, arms, head, 0.1 s each, last the antenna; then the smile switches on. Parts: torso, head, eyes, heart, antenna, armL/R, legL/R.

**Disco Dog** (Common). Silhouette: mirror-ball helmet that leaves the face free, flared trousers, one arm up, the other on the hip. Face: sunglasses pushed up on the forehead, happy eyes. Colours: violet fur, white muzzle, magenta trousers, silver facets. Idle: arm up, arm down, hip left, hip right. Reveal: starts on its knees, slides one stud towards us, springs up, points at the ceiling. Parts: torso, head, eyes, hat, armL/R, legL/R, tail.

**Arcade Dino** (Common). Silhouette: stout body, a row of square plates down the back, short arms round a joystick as tall as itself that stands on its own box. Face: eyes in front, one tooth, the tip of the tongue at the corner of the mouth from concentration. Colours: orange skin, violet belly, cyan plates, coral ball. Idle: pulls the stick left, right, and leans with it. Reveal: lands belly first on the ball of the stick; the stick bends down and throws it upright; it hangs on, wobbling. Parts: torso, head, jaw, eyes, armL/R, legL/R, tail, stick, box.

**Glitch Robot** (Rare). Silhouette: head and body cut into five slices that never sit exactly on top of each other, 0.05 of air between them. Face: one eye lower than the other, unsure smile. Colours: black, red edges on the left, green edges on the right, white face. Idle: a slice slips to the side and comes back; every 7 s the face looks backwards for a moment. Reveal: three wrong places within 1.5 studs, 0.12 s each, every time with the slices in another order, then the right one. **Worth the odds:** no other pet is broken on purpose. Parts: torso (middle slice), slice1, slice2, slice4, slice5, eyes, antenna.

**Boombox Dachshund** (Rare). Silhouette: across the picture (5.4 x 3.2 x 1.8), head at screen-left and turned to us; the middle of the sausage is a boombox with two speakers and a handle; four sneakers. Face: eyes half closed, gold tooth, nodding. Colours: black fur, cyan speaker rings, magenta tail, cream paws. Build front, box and back with a seam of 0.05 between them, so that they may slide. Idle: the front nods on one, the back on two, the speakers push, the cassette flap talks. Reveal: front half and back half stand 1 stud apart from the box; snap, snap, click: one dog. **Worth the odds:** the longest outline of all pets and two halves with their own beat. Parts: torso (box), front, back, head, eyes, earL/R, speakerL/R, flap, tail.

**Final Boss Dino** (Legendary). Silhouette: a horned dinosaur head with a pixel crown floats between two iron fists, a ring of three hearts turns above it. Face: furious eyebrows; when it thinks nobody is looking, it waves. Colours: crimson skin, gold jaw, violet light in the throat, black iron fists. Idle: the fists drum on the ground in turn, smoothly and heavily; the hearts circle; the throat light swells; every 9 s one small wave. Reveal, in full light: left fist comes down (0.15), right fist (0.35), the head comes up between them from low behind the fists (0.35 to 0.65), a roar without a sound, a wave. **Worth the odds:** it IS the last boss: three floating bodies, its own heart display, menacing and sweet at once. Parts: torso (head), jaw, throat, eyes, browL/R, crown, fistL/R, hearts.

## Not to be confused with: Epic (Storm Volt Egg)
Here nothing is weather; it is a game with rules, right angles and stepwise movement, and the big moment is a change of dimension, not a beat.
