# Multiverse Cosmic Egg (`Cosmic`, folder `eggs/MultiverseCosmicEgg`)

Theme: **DOORS OF THE MULTIVERSE** (was COSMIC SECRET).
The house rules in `eggs/BRIEFS.md` count for everything here. Sizes are in studs, width x height x depth. The ground is y = 0, the viewer stands on -Z, **+X is screen-left**. Nothing in this brief has been seen in the game yet.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 9, "The fall through the door". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#1A1C5E` | fills the screen between lobby and stage |
| Main | `#3B4BE0` | orb of the egg, nexus disc |
| Accent | `#FFB08A` | the one thing you should look at: fold lines, the engraved ring |
| Light | `#E6F7FF` | portal frames and rims before the hint, flash, card |
| Dark | `#0D0E33` | shadows, outlines, pupils |

Core light `#8CFFE6` until the rarity light. Main sky, stops (height, colour): [-1, `#0B0C2E`], [-0.2, `#1F1F6E`], [0.1, `#4B39B8`], [0.4, `#2A6FC4`], [1, `#0E1440`]

## The egg
**Shape.** A glass-look orb (2.1) with a small galaxy on its front, held in a gyroscope of three nested, egg-shaped rings. The outer ring is 3.0 wide and 3.6 high. As long as the rings turn there is no egg to see: the egg outline appears only when they stand in one plane.

**Planets** are 0.45 wide knobs on the axles, made of the metal of the ring they sit on. They are the bearings of the gyroscope, so they never scrape. The lowest one, flattened, is the foot on the ground.

**Materials.** Orb deep blue skin, painted like a globe with five seas in five blues and a thin bright rim; one round window (1.4) of real glass on the front. Galaxy: a thin spiral relief in aqua `glow` under the window, curved like the orb, so that it can turn. Rings: silver-blue metal, each planet painted in another tone.

**Parts and meshes (6 of 8).** `shell` (skin and glass), `galaxy`, `ring1` (outer, turns round the upright axis), `ring2` (child of ring1, turns round the left-right axis), `ring3` (child of ring2, upright axis). Every ring is 0.12 thick.

**Idle.** The rings turn slowly, the galaxy turns against them, the planets ride along like the lights of a fairground ride.

**How it is made to crack:** `auto, 12`. The tool breaks the orb in random zigzags. The rings are own parts and stay whole until the pop.
1. 0.35: ring 1 stops with a clack and faces us, hairlines on the orb.
2. 0.7: ring 2 stops, pieces lift, aqua light. Hide `galaxy`, the core takes over.
3. 1.0: ring 3 stops, all three stand in one plane: now it has the outline of an egg.

## Pets
**Family.** The court of the multiverse. Every pet is a thing of the sky with a rank at court; dark bodies with inner stars and one light rim, so that they never disappear in the dark. No pet of this egg uses `Stage`. All entrances happen on the spot and take 1.5 s.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Comet Corgi** | Black Hole Bunny | 410 | 1 in 2.4 | x1 | Common | short-legged dog with a comet tail curled over its back | `pet_comet_corgi` |
| **Moon Rabbit** | Chronos Rabbit | 300 | 1 in 3.3 | x1.05 | Common | round crouching rabbit with a mallet | `pet_moon_rabbit` |
| **Astral Kapustochka** | - | 180 | 1 in 5.6 | x1.1 | Common | cabbage planet with a leaf ring | `pet_astral_kapustochka` |
| **Nebula Empress** | - | 72 | 1 in 14 | x1.6 | Rare | upright seahorse | `pet_nebula_empress` |
| **Galaxy Patrik** | - | 35 | 1 in 29 | x2.5 | Rare | rigid upright hare with a planet balanced on each ear | `pet_galaxy_patrik` |
| **Multiverse King** | - | 3 | 1 in 333 | x6 | Legendary | nesting doll | `pet_multiverse_king` |

**Comet Corgi** (Common). Silhouette: big head on a loaf with four stumps, seen from the front; behind it the tail rises like a question mark, higher than the ears, its tip over the left ear. At most as deep as high. Face: tongue out, one ear always down. Colours: cream and aqua, blue ice tail with a glow tip. Idle: the tail tip swings left, he looks left; right, he looks right; every 6 s one full turn after it, then he forgets why. Reveal: brakes with all four paws; the comet tail swings over its head and back. Parts: torso, head, eyes, earL/R, tail1, tail2, tip, legs.

**Moon Rabbit** (Common). Silhouette: body like a full moon with craters, long soft ears lying back, wooden mallet and bowl in front. Face: gentle closed-eye smile. Colours: moon grey-white, blue crater shadows, wood. Idle: pounds the bowl twice, tastes, nods. Reveal: a closed full moon that turns once on the spot; ears flap out, then the face comes round, last the mallet goes up. Parts: torso, head, eyes, earL/R, armL/R, prop (mallet), bowl.

**Astral Kapustochka** (Common). Silhouette: a cabbage ball whose outer leaves have become a flat ring, tilted towards us by 20 degrees. Face: tiny and content, asleep on one side. Colours: green-blue leaves, aqua veins, star dots. Idle: the ring turns, a small moon (a sprout) circles slightly too fast. Reveal: a closed ball; the leaves fold open one after another, the ring spreads out. Parts: torso, eyes, leaf1-4, ring, prop (moon).

**Nebula Empress** (Rare). Silhouette: rolled tail, high crown, fins like a floating robe with three veils. Face: lowered eyelids, chin up. Colours: violet to deep blue, peach veils, gold crown, star freckles. Idle: the veils move one after another like slow breathing; the tail rolls up and opens. Reveal: wrapped in her own train; it opens downwards, then she turns her head. **Worth the odds:** the first real gown in the game. Parts: torso, head, eyes, crown, veil1-3, wingL/R, tail1-2.

**Galaxy Patrik** (Rare). Silhouette: Patrik, stiff as a post, arms at his sides, on each ear tip a planet as wide as his head, one of them with a ring. Face: flat mouth, wide open eyes. Colours: black-violet with a spiral galaxy, brown rim, dark ear tips; planets peach and mint. Idle: the planets turn; the third circles his head and tries to land every 8 s; one slow blink; once an ear flicks, its planet hops and lands again. He notices nothing. Reveal: he stands. One planet settles on the left ear tip, one on the right, the third bounces off his head and looks for another place. **Worth the odds:** a whole galaxy as fur, and no pet does less with it. Parts: torso, head, eyes, earL/R, planetL/R, planet3.

**Multiverse King** (Legendary). Silhouette: a skittle-shaped nesting doll whose upper half lifts off. Four kings in all, one inside the other: royal, jelly, stone, paper. Faces: royal is stern, jelly beams, stone is stone, the small paper king is asleep. Colours: royal blue and gold; jelly mint; stone grey; paper cream. Idle: the lids open like a fountain, each king pops up on top of the next, all look at us, all go back in. Reveal: the smallest king stands alone; the halves of the next larger one close round him (base from below, lid from 1.5 studs above) at 0.25, 0.45 and 0.65 s, each with a squash; at 0.9 the crown drops on. **Worth the odds:** four kings in one pet, one for every world of the egg. Parts: base1, lid1, base2, lid2, base3, lid3, king4, eyes, crown.

## Not to be confused with: Void (Event Horizon Egg)
Both take the floor away. Multiverse is a colourful fall outwards, past many worlds, and ends with a landing. Event Horizon stays in one place, everything goes inwards, and it ends on an empty page.
