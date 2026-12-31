# Cloud Egg (`Common`, folder `eggs/CloudEgg`)

Theme: **BEDTIME CLOUDS** (was CLASSIC).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Ground is y = 0, the viewer stands on -Z, **+X is screen-left**. Places are (x, y, z) in studs, sizes are width x height x depth.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 1, "The sneeze". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#DCE8FF` | fills the screen between lobby and stage |
| Main | `#B9D2FF` | duvet, cap and biggest shapes |
| Accent | `#FFB7C9` | the one thing you should look at: nose, pompom, cheeks |
| Light | `#FFFDF4` | highlights, flash, card |
| Dark | `#4A6FA8` | shadows, outlines, pupils |

Core light `#FFF1CF` until the rarity light. Main sky, stops (height, colour): [-1, `#FFF3DC`], [-0.05, `#FFD9C2`], [0.12, `#FBD7DC`], [0.6, `#CDC3EE`], [1, `#A9A8E4`]

## The egg
**Shape.** Wider than tall: a soft bun with a nightcap that flops over to screen-left, 3.5 x 3.5 x 2.7 in all. Five round cloud lobes on each side hug the lower half like a duvet. On the front two closed eyes (thick navy arcs), a button nose, two blush spots. The face IS the front, so the egg reads from any distance.

**Materials.** All soft matte skin, no glow: light only comes through the cracks. Bun warm white, duvet periwinkle `#7C8FDD` at the bottom fading to nearly white, cap `#7C8FDD` and white in three wide stripes, pompom blush pink.

**Moving parts** (besides `shell`): `cap`, `captip` (child of cap), `pompom` (child of captip), `nose`, `duvetL`, `duvetR`.

**Idle.** Breathes once every 1.6 s (chest swells 3 %), cap tip and pompom follow 0.2 s late, the nose twitches every fourth breath.

**How it is made to crack:** auto, 12. Zigzag pieces spread by chance, the ones at the front come loose first. `Shatter` with `KeepBody`: cap and pompom are shot straight up out of the picture, the duvet halves swing open, the nose goes at once; all of them are hidden 0.4 s after the pop.

1. 0.35: hairlines around the face, the nose is pushed up, the cap tip lifts off the shoulder.
2. 0.7: cream light between the pieces, the whole egg is puffed out sideways (`AddScale` 1.08), the cap stands half up.
3. 1.0: every piece is lifted off, the cap stands straight up like an exclamation mark.

**Already there** (first try, before the usage limit): `egg.sculta` is good. Still to change: blue of cap and duvet to `#7C8FDD` (today's sky blue looks like the Rare light), `#@shards 12`. `pet_cloud_bunny.sculta` hides under a white lump: rename the helper `torso` to `_torso`, and the slot `sky` to another name, because `sky` is a reserved material.

## Pets
**Family.** Everything you find between your pillow and your breakfast, alive. Rule: every pet is one bed or breakfast object with a face, rounded like a bath toy, always a little sleepy (heavy upper eyelid).

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Cloud Bunny** | - | 340 | 1 in 2.9 | x1 | Common | round biped bunny | `pet_cloud_bunny` |
| **Snooze Pup** | Puff Hare | 260 | 1 in 3.8 | x1 | Common | puppy in an upright sleeping bag | `pet_snooze_pup` |
| **Dew Duck** | Dew Hop | 200 | 1 in 5 | x1 | Common | sitting bird | `pet_dew_duck` |
| **Mallow Hamster** | Marshmallow Bunny | 130 | 1 in 7.7 | x1.25 | Common | stacked column | `pet_mallow_hamster` |
| **Toaster Rabbit** | - | 62 | 1 in 16 | x2 | Rare | box on short legs | `pet_toaster_rabbit` |
| **Counting Sheep** | Sleepy Cottontail | 8 | 1 in 125 | x6 | Legendary | wool ball with three orbiting lambs | `pet_counting_sheep` |

Seconds in the reveals count from the start of the entrance (pop in Common, colour from Rare up). Only the Dew Duck uses `Stage`.

**Cloud Bunny** (Common). Silhouette: two fat ears made of three stacked puffs each. Face: half-open eyes, tiny yawning mouth. Colours: white shaded pale blue, blue ear tips and feet, pink nose. Idle: floats 0.2 up and down, the ears drift after it and their tips even later; every 6 s a tiny sneeze throws it back a finger's width. Reveal: falls on its bottom, bounces twice, ears arrive last, looks surprised. Parts: torso, head, eyes, earL/R, tipL/R, armL/R, legL/R, tail.

**Snooze Pup** (Common). Silhouette: an upright quilted sleeping bag with a round hood, two long floppy ears hang out of it, eight toes look out below. Face: big wet nose, tongue tip, one eye never quite open. Colours: periwinkle quilt with blush piping, cream puppy. Idle: one sack-race hop, then it leans over, further and further, dozing, and jerks upright. Reveal: the bag stands there zipped up; 0.2 it bends, the zip runs down and the flaps fold open; 0.45 a nose, 0.6 the whole face; then the ears flop out. Parts: bag, flapL/R, zip, head, eyes, earL/R, feet.

**Dew Duck** (Common). Silhouette: a duckling whose head curl is one big water drop. Face: round calm eyes, short wide bill. Colours: butter yellow, clear blue drop (glass), orange bill. Idle: the drop swings a beat late; every 5 s the duck balances it from one side of the head to the other. Reveal: shakes itself from tail to head. Stage: six `fx_drop` fly off at 0.5 and vanish on the ground. Parts: torso, head, eyes, drop, wingL/R, tail, feet.

**Mallow Hamster** (Common). Silhouette: two marshmallows on top of each other, toasted brown edge on the upper one. Face: bulging cheeks with crumbs. Colours: pink and white, caramel rim. Idle: the upper marshmallow slides a little to the side and is pushed back with both paws. Reveal: the lower half is there first, the head comes down on it at 0.4, squashes, and is straightened with both paws. Parts: torso, head, eyes, armL/R, feet.

**Toaster Rabbit** (Rare). Silhouette: a round-shouldered toaster on short legs, the two ears are slices of toast in the slots. Face: on the front plate, the lever at the side is its one raised eyebrow. Colours: mint enamel, chrome trim (metal), golden toast. Idle: the toast ears sink slowly, the lever goes down, orange glow in the slots, ping, up again. Reveal: ears deep in the slots, lever down; 0.5 PING: both shoot up, one flips over in the air and lands back in its slot. **Why it is worth it:** the first pet with a machine inside, and a joke with timing. Parts: torso, trim, eyes, earL/R, lever, glowslots, legL/R.

**Counting Sheep** (Legendary). Black shape: wool ball with a nightcap under an arc of three small lambs. Face: white, long lashes, dreamy smile. Colours: midnight blue wool with glowing cream stars, blue nightcap, white lambs. Idle: sleeps standing while the lambs jump over it one at a time; after the third it nods off, wakes, and starts again. Reveal: asleep; the lambs hop onto its back at 0.5, 0.8 and 1.1, it opens one eye, then the other. **Why it is worth it:** four characters in one pet, its own night sky, and a loop that tells a joke. Parts: torso, glowstars, head, eyes, hat, hattip, legs, lamb1, lamb2, lamb3.

## Not to be confused with: Divine (Halo Egg)
Both have clouds and light. Here the clouds are bedding and a face, everything is round, quick and silly, and a sneeze blows it away. In the Halo Egg everything is slow, tall and solemn, we lose our weight, and a bell answers.
