# Time Rift Egg (`Chrono`, folder `eggs/TimeRiftEgg`)

Theme: **CLOCKWORK RIFT**.
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 16, "The same explosion twice". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#0F3A40` | fills the screen between lobby and stage |
| Main | `#1F7A80` | egg and biggest shapes |
| Accent | `#C08E55` | the one thing you should look at |
| Light | `#FFF0D2` | highlights, flash, card |
| Dark | `#1B1440` | shadows, outlines, pupils |

Core light `#8CF0B8` until the rarity light. Main sky, stops (height, colour): [-1, `#1B1440`], [-0.1, `#23305E`], [0.1, `#2F6F78`], [0.4, `#1D3A5C`], [1, `#0F1030`]

## The egg
**Shape.** Keep the idea of today's egg (the best of the old ones): egg body with a large clock face on the front (1.6 wide), a gear collar at the top with a hanger ring, a gear foot (total 3.7 high). New: a small window in the side with a turning wheel behind it, and a wind-up key at the back that you see when it turns.

**Materials.** Body dark teal enamel with fine engraved lines, dial ivory without numbers (12 raised dots), hands and dots `glow`, gears and ring copper-brown brass `#C08E55` (metal), not gold.

**Moving parts** (besides `shell`): `gearTop`, `gearBase` (turn against each other), `handHour`, `handMinute`, `key`.

**Idle.** The minute hand moves in ticks with a small spring back; on every tick both gears turn one tooth; the ring swings after.

**How it is made to crack:** hand, 12. Twelve slices round the dial, like a cake seen from the front: `shard01` to `shard12` and `core`. The show begins with exactly these pieces in the air and an empty middle, and every tier ends in the same picture with the pet in that place.

**How it cracks**
1. 0.35: the enamel cracks exactly along the engraved minute lines, always starting where the minute hand points.
2. 0.7: a quarter of the dial stands open like a slice of cake.
3. 1.0: all twelve slices are loose and tick outwards, one per tick.

## Pets
**Family.** Things that measure time, as animals. Rule: warm brass (metal) and one wind-up or swinging part on every pet; they move in ticks, the higher tiers glide.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Clockwork Owl** | - | 500 | 1 in 2 | x1 | Common | round perched wind-up owl | `pet_clockwork_owl` |
| **Gear Turtle** | - | 300 | 1 in 3.3 | x1.1 | Common | low domed quadruped | `pet_gear_turtle` |
| **Hourglass Fox** | - | 130 | 1 in 7.7 | x1.25 | Common | fox with an hourglass body | `pet_hourglass_fox` |
| **Midnight Owl** | - | 50 | 1 in 20 | x1.75 | Rare | cuckoo clock house with an owl inside | `pet_midnight_owl` |
| **Quantum Turtle** | - | 18 | 1 in 56 | x2.5 | Rare | tower of three turtles | `pet_quantum_turtle` |
| **Timeless Fox** | - | 2 | 1 in 500 | x6 | Legendary | sitting fox on a flat floating dial with two clock-hand tails | `pet_timeless_fox` |

**Clockwork Owl** (Common). Silhouette: gear wheels as glasses, a key in its back, sits on a pencil-thin perch. Face: iris made of two rings that turn against each other. Colours: walnut brown, brass, ivory belly. Idle: head turns in ticks, three to the left, three back. Reveal: key spins, wings rattle, stops, blinks click-clack. Parts: torso, head, eyes, wingL/R, legs, key.

**Gear Turtle** (Common). Silhouette: gear wheel as the rim of its shell, clock spring visible in the middle. Face: calm, crumpled smile. Colours: olive, teal shell, brass teeth. Idle: shell rim turns one tooth, the turtle takes one step for it. Reveal: stands on its rim like a wheel, tips over, looks out. Parts: torso, shell, head, eyes, legFL/FR/BL/BR, tail.

**Hourglass Fox** (Common). Silhouette: head and paws on top of a glass body with sand, tail as a hook around the frame. Face: sly side look. Colours: orange fox, brass frame, mint sand (glow). Idle: turns itself upside-down when the sand has run through, hangs on for a moment. Reveal: falls as an empty glass, sand runs in, fox pops up on top. Parts: torso (glass and frame), sand, head, eyes, earL/R, armL/R, tail.

**Midnight Owl** (Rare). Silhouette: small gabled clock house on two bird feet, roof ears, pendulum underneath; the owl lives behind the shutters. Face: you only see eyes in the dark until it comes out: monocle, important look. Colours: midnight blue, moon-silver ornaments, magenta window light. Idle: pendulum swings; the shutters open, the owl slides out, looks, slides in. Reveal: a closed house lands. Knock. Shutters fly open, owl at the end of its spring. **Why it is the better design:** A house, a mechanism and a character; the pet has an entrance of its own again and again. Parts: house, shutterL/R, pendulum, owl, eyes, wingL/R, legs.

**Quantum Turtle** (Rare). Silhouette: three turtles on top of each other, each a size smaller, like three moments of one animal. Face: the lowest patient, the middle one surprised, the top one happy. Colours: turquoise, mint glow edges, dark shells with star grids. Idle: the order changes: the top one shrinks to nothing and grows again at the bottom, the tower moves up by one step (size, never transparency). Reveal: one turtle; a second one appears on it, and a third (`PartScale`, no fading). **Why it is the better design:** One animal in three places at once: an endless tower that is always moving on. Parts: turtle1, turtle2, turtle3, eyes1, eyes2, eyes3, ring.

**Timeless Fox** (Legendary). Silhouette: a slim fox sits on a round dial that floats flat under it; its two long straight tails, one long and one short, stand up behind it like the hands of a clock. No fan, no upright dial. Face: eyes closed, serene; opens them when both hands point up. Colours: silver-white fur, teal shadows, brass tips, dial with mint dots. Idle: the tails sweep like hands, without a tick, the dots on the dial light up as they pass; when both meet at the top a soft ring of light runs over the dial. Reveal: sits on the flat dial, both tails down; they whip up and stop at twelve. **Why it is the better design:** The only one in the family that time obeys: smoothest movement and a real working clock (it can show the player's local time). Parts: torso, head, eyes, earL/R, tailHour, tailMinute, dial, legs.

## Not to be confused with: Legendary (Sunburst Gold Egg)
Both have metal and discs. The temple goes forward towards the light; here the story starts at the end and everything runs back and forth. Petrol night instead of terracotta evening.
