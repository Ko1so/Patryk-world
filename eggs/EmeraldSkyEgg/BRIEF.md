# Emerald Sky Egg (`Rare`, folder `eggs/EmeraldSkyEgg`)

Theme: **PICNIC GARDEN** (was NATURE & FOOD).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Ground is y = 0, the viewer stands on -Z, **+X is screen-left**. Places are (x, y, z) in studs, sizes are width x height x depth.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 2, "The Bloom". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#CFF7D8` | fills the screen between lobby and stage |
| Main | `#2FBF71` | egg, stalk and biggest shapes |
| Accent | `#FF8A5C` | the one thing you should look at: the flower |
| Light | `#FFF9DC` | highlights, flash, card |
| Dark | `#14563F` | shadows, outlines, pupils |

Core light `#C8FF7A` until the rarity light. Main sky, stops (height, colour): [-1, `#E9FFD9`], [-0.08, `#C9F6CF`], [0.15, `#8FE6D8`], [0.6, `#45B9C9`], [1, `#2A8FB5`]

## The egg
**Shape.** A flower bulb: narrow foot, wide shoulders, pointed top, 2.6 x 3.4 x 2.6. The shell is an emerald with large flat facets; four thick husk leaves clasp it from below and curl outwards at the tips. A two-leaf sprout stands on top like a pair of ears.

**Materials.** Everything skin: facets in three greens (one colour per facet), husk leaves matte with a light centre rib and a thin cream rim, sprout bright lime. No gold on it: gold belongs to the Legendary light.

**Moving parts** (besides `shell`): `sproutL`, `sproutR`, `husk1` to `husk4` (each hinged at the foot, so they open like petals).

**Idle.** The sprout turns towards the light and springs back; the husk tips open and close 3 degrees like breathing.

**How it is made to crack:** auto, 12. The facets break into zigzag pieces spread by chance. The husks are parts of their own and snap off one by one: they fold down 100 degrees round their hinge and stay hanging under the egg. `Shatter` with `KeepBody`; husks and sprout are hidden 0.4 s after the pop, under the flying leaves.

1. 0.35: `husk1` and `husk2` let go, a snap each; lime hairlines in the gem.
2. 0.7: `husk3` and `husk4` let go too, the gem stands bare and the pieces come loose.
3. 1.0: light from every gap, the sprout stands stiff like two fingers in a socket.

## Pets
**Family.** Half plant, half snack. Rule: every pet has one leafy part (ears, cape, tail) and one edible part, and looks fresh, shiny and a bit proud.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Moss Hopper** | - | 330 | 1 in 3 | x1 | Common | cricket with folded hind legs | `pet_moss_hopper` |
| **Mint Rabbit** | - | 270 | 1 in 3.7 | x1 | Common | loaf-shaped rabbit under two propeller leaf ears | `pet_mint_rabbit` |
| **Taco Armadillo** | Taco Hare | 190 | 1 in 5.3 | x1.1 | Common | shell-backed quadruped | `pet_taco_armadillo` |
| **Pizza Ray** | Pizza Slice Bunny | 128 | 1 in 7.8 | x1.15 | Common | flat gliding triangle | `pet_pizza_ray` |
| **Boba Otter** | Boba Tea Bunny | 75 | 1 in 13 | x2 | Rare | otter floating in a cup | `pet_boba_otter` |
| **Emerald Ear** | - | 7 | 1 in 143 | x6 | Legendary | slim hare with two corn-cob ears and a husk cape | `pet_emerald_ear` |

Seconds in the reveals count from the start of the entrance (pop in Common, colour from Rare up). Only Emerald Ear uses `Stage`.

**Moss Hopper** (Common). Silhouette: two high knees above a mossy hump, long feelers. Face: wide gap-toothed grin, big side eyes. Colours: moss green, lime belly, coral feeler tips and flower. Idle: feelers sweep, a tiny flower on its back opens and closes; when it closes, the hopper hiccups. Reveal: crouches deep, one giant hop straight up (1.5 studs, stretched), lands on the same spot, the feelers arrive late. Parts: torso, head, eyes, antennaL/R, flower, legL/R, armL/R.

**Mint Rabbit** (Common). Silhouette: a low loaf of bread that is a rabbit, under two huge serrated mint leaves, together as wide as the pet is high. Face: fresh round eyes, one front tooth. Colours: mint green, white belly, dark green nose. Idle: sniffs; the leaves slowly start to turn, lift it a finger's width, it notices and sits down again. Reveal: the leaf ears start like a propeller and lift it a hand's width; at 0.9 they stop and it plops into its loaf shape. Parts: torso, eyes, nose, rotor (stem on the head), earL/R (children of rotor), tail.

**Taco Armadillo** (Common). Built side-on, head at screen-left and turned to us. Silhouette: the half moon of a taco shell as armour, lettuce frill along the edge. Face: narrow snout, sleepy happy eyes. Colours: corn yellow, lettuce green, tomato red. Idle: the shell rattles, a lettuce leaf slips out and is pulled back in. Reveal: a closed taco rocks on its round back, tips upright, 0.5 head and legs pop out, tail last. Parts: shell, torso, head, eyes, filling, leaf, tail, legsF, legsB.

**Pizza Ray** (Common). Silhouette: an upright pizza slice that swims like a manta: the crust is the forehead, the tip hangs down, cheese drips are the tail. Face: eyes on the crust, cheerful wide mouth below. Colours: golden cheese, red salami spots, basil leaf fins. Idle: hovers, both basil fins wave, the cheese drips bounce; now and then a salami slice slides and is pushed back with a fin. Reveal: one backflip on the spot, the crust flaps behind. Parts: torso, crust, eyes, finL/R, salami, drip1, drip2.

**Boba Otter** (Rare). Silhouette: a big cup with a thick straw, the otter lies on its back at the rim hugging one tapioca pearl. Face: blissful closed eyes that open wide. Colours: milk-tea beige, brown pearls, coral straw, clear cup (glass). Idle: bobs up and down, the pearls inside rise and sink against it, it taps its pearl on its belly. Reveal: the lid is on; at 0.4 the otter pops up through it, pearl held high, the lid lands on its head and slides off. **Why it is worth it:** the only pet with a see-through vessel and things moving inside. Parts: cup, tea, straw, lid, torso, head, eyes, armL/R, pearl, pearls, tail.

**Emerald Ear** (Legendary). Black shape: slim hare with two giant knobbly cobs as ears and a cape to the ground. The ears are corn cobs with cut-gem kernels and take half the height, the husks hang down from them as a cape. Face: proud half-closed eyes, small smug smile. Colours: emerald, cream silk hair, cream-rimmed green husks, white popcorn. Idle: one row of light runs up the kernels; every 5 s a popcorn jumps from the right ear tip and lands in its mouth. Reveal: cape closed like a bud; 0.35 it snaps open, 0.5-0.9 the row of light runs up both cobs. Stage: at 0.9 and 1.1 ten popcorns (`fx_cloud`, cream, 0.3 big) jump from the ear tips. **Why it is worth it:** the egg's own gem comes alive, jewels, cape and snack in one clear shape, and it makes its own confetti. Parts: torso, head, eyes, earL/R, glowrowL/R, capeL, capeR, capeB, armL/R, legs, popcorn.

## Not to be confused with: Divine (Halo Egg)
Both go up. Here a plant throws the lawn upwards at speed and the stomach stays below; in the Halo Egg we are lifted like a breath, without any speed.
