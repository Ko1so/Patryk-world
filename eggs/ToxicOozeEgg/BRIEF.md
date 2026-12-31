# Toxic Ooze Egg (`Toxic`, folder `eggs/ToxicOozeEgg`)

Theme: **SLIME LAB** (was SLIME PLANET).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 12, "The cork". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#D9FF6B` | fills the screen between lobby and stage |
| Main | `#86D92B` | egg and biggest shapes |
| Accent | `#8E4DE0` | the one thing you should look at |
| Light | `#F6FFD9` | highlights, flash, card |
| Dark | `#2A2340` | shadows, outlines, pupils |

Core light `#B6FF3C` until the rarity light. Main sky, stops (height, colour): [-1, `#22301C`], [-0.1, `#3E6B2A`], [0.15, `#86B83C`], [0.55, `#4B7A3A`], [1, `#24333A`]

## The egg
**Shape.** Half egg, half pressure barrel (3.4 high): dark violet body with three riveted bands, a round valve wheel as a nose, a slime cap that runs down in thick, rounded tongues of different length. One porthole with a slime level that rises. A short bent pipe end on top like a tuft of hair.

**Materials.** Barrel satin dark violet, bands and wheel dull rust-orange metal, slime opaque and glossy (never glass) with painted light rim, porthole `glow` lime.

**Moving parts** (besides `shell`): `wheel`, `slimecap`, `dripL`, `dripR` (stretch and shorten), `level`.

**Idle.** A drip gets longer and shorter without ever falling; the wheel twitches; every three seconds a bubble goes up in the porthole and the egg burps very quietly.

**How it is made to crack:** auto, 10. The tool breaks the shell into zigzag pieces spread by chance, so no text and no beat depends on where a line runs.

**How it cracks**
1. 0.35: a rivet flies off, slime squeezes out of the hole.
2. 0.7: the bands stretch apart, lime light and thick tongues between them.
3. 1.0: the barrel is round like a balloon, only the wheel still holds it.

## Pets
**Family.** Experiments that turned out nicer than planned. Rule: opaque glossy jelly surfaces with a bright rim, one thing too many (an eye, a pair of gills, a leg) and everybody is in a good mood.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Slime Blob** | - | 500 | 1 in 2 | x1 | Common | one-piece dome | `pet_slime_blob` |
| **Mutant Frog** | - | 300 | 1 in 3.3 | x1.1 | Common | wide squat frog | `pet_mutant_frog` |
| **Acid Axolotl** | - | 130 | 1 in 7.7 | x1.25 | Common | S-curved swimmer seen from the side | `pet_acid_axolotl` |
| **Nuclear Slime** | - | 50 | 1 in 20 | x1.75 | Rare | slime in a walking barrel | `pet_nuclear_slime` |
| **Radioactive Frog** | - | 18 | 1 in 56 | x2.5 | Rare | upright biped in a hazard suit | `pet_radioactive_frog` |
| **Plasma Axolotl** | - | 2 | 1 in 500 | x6 | Legendary | winged eel-like serpent | `pet_plasma_axolotl` |

**Slime Blob** (Common). Silhouette: a drop that sits, one curl on top, puddle edge as feet. Face: huge eyes far apart, tiny smile. Colours: lime with a light rim, violet cheeks. Idle: sinks, rises, the curl follows. Reveal: drops as a flat puddle and builds itself up. Parts: torso, eyes, hat (curl), base.

**Mutant Frog** (Common). Silhouette: three eyes on top like lamps, mouth from ear to ear. Face: each eye blinks on its own. Colours: green, cream belly, violet warts with glow. Idle: throat swells, eyes blink in turn. Reveal: tongue shoots out first, grabs the floor and pulls the frog after it. Parts: torso, jaw, eyeL, eyeM, eyeR, armL/R, legL/R, tongue.

**Acid Axolotl** (Common). Silhouette: seen from the side as an S in the air, head turned to us: flat broad smile, six feather gills like a collar, paddle tail, one light band painted along the body. Face: widest smile in the game, pink cheeks. Colours: rose, lime gills, white belly. Idle: gills wave, tail paddles, legs hang. Reveal: swims on the spot in the air, notices that there is no water, falls down. Parts: torso, head, eyes, gillL/R, tail, legs.

**Nuclear Slime** (Rare). Silhouette: a cracked yellow barrel on two robot legs, slime looks out of the lid as if out of a bath tub, lid as hat. Face: very proud, one eye bigger. Colours: amber slime, yellow-black barrel, orange glow in the cracks. Idle: slime sloshes from side to side, the legs try to keep balance. Reveal: a closed barrel; legs fold out, the slime plops up with the lid on its head. **Why it is the better design:** Two bodies that work against each other: heavy machine, soft driver. Parts: barrel, legL/R, torso (slime), eyes, hat (lid).

**Radioactive Frog** (Rare). Silhouette: frog in a much too big protective suit with a round glass helmet and tank on its back; glowing hands. Face: serious scientist look, helmet fogs up. Colours: violet suit, lime glow stripes, dark green frog, glass helmet. Idle: wipes the fog from the helmet, checks a glowing test tube, nods. Reveal: stumbles over its own boots, holds the tube up: safe. **Why it is the better design:** A costume with a story, glass helmet, own lamp: the experiment has become the scientist. Parts: torso, head, eyes, helmet, armL/R, legL/R, tank, prop (tube).

**Plasma Axolotl** (Legendary). Silhouette: hovers in a wide S; gills have become six flame-shaped plasma wings, a ring of four plasma orbs circles the tail. Face: same friendly wide smile, eyes glowing. Colours: deep indigo, cyan plasma, magenta wing roots, white core lines. Idle: wings beat in a wave from front to back, orbs jump from orbit to orbit. Reveal: shoots up out of the slime, all wings open at once, drops of slime hang around it. **Why it is the better design:** The sweetest pet of the egg turned into a small god: six wings, light of its own, and still that smile. Parts: torso, seg2, tail, head, eyes, wing1-3L/R, orbs.

## Not to be confused with: Brainrot (Sigma Brainrot Egg)
That one is dry, hard objects and a sudden stop. Here everything is round, wet and only ever gets bigger, and the giant on the other side of the glass is a friend.
