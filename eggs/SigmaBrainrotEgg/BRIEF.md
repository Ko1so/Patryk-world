# Sigma Brainrot Egg (`Brainrot`, folder `eggs/SigmaBrainrotEgg`)

Theme: **NONSENSE KITCHEN** (was BRAINROT). House rules, limits and the reasons for every decision: `eggs/BRIEFS.md`. How to build: `EGG_GUIDE.md`. Places are (x, y, z) in studs, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 5, "The duck". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#BFF2E4` | fills the screen between lobby and stage |
| Main | `#17B8A6` | walls, counter, blender foot |
| Accent | `#FF6B4A` | the one small loud thing: bill of the duck, tie, knob |
| Light | `#FFFBE8` | second tile colour, fridge, highlights, card |
| Dark | `#2B2140` | shadows, outlines, pupils |

Core light `#F4FFD0` until the rarity light. Main sky, stops (height, colour): [-1, `#0F8F82`], [-0.1, `#17B8A6`], [0.1, `#FFF6DC`], [0.55, `#D6F5EA`], [1, `#9FE3D3`]

No yellow and no gold on the set, the egg or the duck: that would look like the Legendary light.

## The egg
**Shape.** An egg stuck together from three thirds that do not match: watermelon top with two googly eyes of different size, checked shirt with a tomato tie in the middle, silver disco tiles at the bottom. Two short legs in oversized sneakers. No mouth. 3.5 high with legs, 2.7 wide, 2.5 deep.

**Materials.** Matte skin with hard colour breaks. Melon green in two tones, shirt cream and turquoise, tiles pale grey-violet, two torn strips of cream tape across the seams, sneakers white and turquoise.

**Moving parts:** `shell` (all three thirds), `pupils`, `legL`, `legR`.

**Idle.** It taps one sneaker and the pupils roll into the wrong corners.

**How it cracks**
1. 0.35: the thirds twist a few degrees against each other, the tape is torn, a thin line of light in both seams.
2. 0.7: they sit crooked, the seams are 0.15 wide.
3. 1.0: a badly stacked pile of plates, the seams are 0.3 wide.

**How it is made:** hand, 3. `egg_shards.sculta` has `shard01` (top with eyes and crossed pupils), `shard02` (middle with tie), `shard03` (bottom with both legs) and `core`. Flat closed cuts; the inside of all three is melon flesh `#E0563C` with dark seeds. It was a melon all along.

The system moves real shards by itself, always outwards and down through the floor. Here the thirds have to turn against each other and then lie on the kitchen floor. So the show uses its own copy: from the first dead stop on `ctx.Egg.Visible = false`, and `ctx:Prop("shards")` is posed part by part, with the seams driven by `ctx.Crack` and `PartTint.core = ctx.CoreColor`. Keep `ctx.Egg.CF` in the same place (light and rings follow it), still call `CrackTo` and `Shatter`.

## Pets
**Family.** Two things that never belonged together, glued into one animal that finds this completely normal. One object, one animal, one serious face. All of them are our own, no internet characters.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Baguette Goose** | Skibidi Bunny | 170 | 1 in 5.9 | x1 | Common | long-necked bird | `pet_baguette_goose` |
| **Cha-Cha Cactus** | Ballerina Capuchina | 150 | 1 in 6.7 | x1 | Common | plant column with arms | `pet_cha_cha_cactus` |
| **Spaghetti Poodle** | Tralalero Hare | 135 | 1 in 7.4 | x1 | Common | tall groomed quadruped | `pet_spaghetti_poodle` |
| **Traffic Cone Pony** | Bombardiro Rabbit | 125 | 1 in 8 | x1 | Common | barrel-bodied pony | `pet_traffic_cone_pony` |
| **Office Boss Crab** | Ohio Boss Bunny | 118 | 1 in 8.5 | x1.1 | Common | crab on a swivel chair | `pet_office_boss_crab` |
| **Rizz Lizard** | Rizzler Cottontail | 112 | 1 in 8.9 | x1.1 | Common | long lizard leaning on one elbow | `pet_rizz_lizard` |
| **Sigma Llama** | Sigma Mewing Hare | 85 | 1 in 12 | x1.3 | Rare | tall-necked wool block | `pet_sigma_llama` |
| **Ramen Jellyfish** | Cappuccino Assassino | 62 | 1 in 16 | x1.5 | Rare | floating bowl with noodle tentacles | `pet_ramen_jellyfish` |
| **Bonk Patrik** | Tung Tung Patrik | 38 | 1 in 26 | x2 | Rare | rigid upright hare under a toy hammer | `pet_bonk_patrik` |
| **Definitely Human** | Grimace Shake Bunny | 5 | 1 in 200 | x6 | Legendary | three pigeons in a trench coat | `pet_definitely_human` |

Nobody in this family needs `Stage`.

**Baguette Goose** (Common). Silhouette: the neck is a full-length baguette, a paper bag as a skirt. Face: judging side-eye. Colours: crust brown, white body, orange feet. Idle: turns its head slowly to look at you, looks away again, disappointed. Reveal: body first, then the neck keeps growing out of the bag, a little too long, and settles. Parts: torso, neck, head, eyes, wingL/R, legL/R.

**Cha-Cha Cactus** (Common). Silhouette: cactus in a pot, two maracas for hands, flower behind the ear. Face: eyes closed, deep in the music. Colours: green, terracotta pot, coral flower. Idle: sways for two beats, shakes on the third. Reveal: the pot stands, the body screws itself up out of it, maracas last. Parts: torso, eyes, armL/R, prop (flower), pot.

**Spaghetti Poodle** (Common). Silhouette: seen from the side, head turned to us; pompoms are meatballs, coat and ears are spaghetti loops, a fork as a hair clip. Face: nose high, eyes half shut. Colours: pale pasta `#F0D9A0`, tomato red, basil bow. Idle: a noodle slides off its ear, it slurps it back. Reveal: stands in profile like at a dog show, turns the head, pose. Parts: torso, head, eyes, earL/R, tail, legs.

**Traffic Cone Pony** (Common). Silhouette: short barrel body, a traffic cone as its horn; it is sure it is a unicorn. Face: sparkling eyes, heroic smile. Colours: white, orange cone with a white band, turquoise mane. Idle: tosses its mane, the cone slips over its eyes, it pushes it up. Reveal: gallops on the spot, the cone drops onto its head last. Parts: torso, head, eyes, horn (cone), tail, legs.

**Office Boss Crab** (Common). Silhouette: wide claws, tie, chair with a high back. Face: stressed eyes on stalks. Colours: coral red, grey chair, turquoise tie. Idle: turns half round, comes back, snaps once. Reveal: one full circle on the chair, stops facing us, straightens the tie. Parts: torso, eyes, clawL/R, chair, prop (tie).

**Rizz Lizard** (Common). Silhouette: lies across the picture in an S on one elbow, big quiff, rose in its mouth. Face: one raised eyebrow. Colours: turquoise, cream belly, black hair, red rose. Idle: eyebrow up, eyebrow down, the tail tip draws a heart. Reveal: lies flat, props its head on its hand, quiff springs up, eyebrow last. Parts: torso, head, eyes, brow, tail, armL, prop (rose).

**Sigma Llama** (Rare). Silhouette: square jaw as wide as its neck, blunt fringe over the eyes. Face: chews sideways, looks past you. Colours: charcoal wool, cream face, brass ear ring. Idle: chews left, chews right, stops, thinks, goes on. Reveal: stands with its back to us, turns only the head, then, because we are still there, the rest. **Why it is the better design:** the jaw is its own part and carries the joke. Parts: torso, neck, head, jaw, eyes, earL/R, legs.

**Ramen Jellyfish** (Rare). Silhouette: a ramen bowl turned over as the bell, six thick noodles hang down, half an egg and a fish-cake swirl as cheeks. Face: peaceful smile. Colours: red lacquer bowl, cream noodles, egg white, dark green seaweed. Idle: pulses, the noodles follow in a wave. Reveal: stands there as an ordinary bowl of soup; turns over, the noodles fall out, and it floats. **Why it is the better design:** the only one that floats. Parts: torso (bowl), eyes, noodle1-6, prop (egg and swirl).

**Bonk Patrik** (Rare). Silhouette: Patrik upright, a huge toy hammer floats above him. Face: flat mouth, thousand-yard stare. Never changes. Colours: hare brown, dark ear tips, hammer red and cream. Idle: every 4 s the hammer bonks him, ears bend and spring back. He does not notice. Reveal: he sticks in the floor like a nail, 1.5 deep (`Add`). Three bonks, with each he comes half a stud further UP, stiff as he is. One blink. **Why it is the better design:** a complete little comedy act, and it is Patrik. Parts: torso, head, eyes, earL/R, prop (hammer).

**Definitely Human** (Legendary). Silhouette: tall trench coat with a hat on bird feet. Between the buttons a second face looks out. Face: the top one smiles far too politely, the middle one panics. Colours: beige coat (this is the coat slot), grey pigeons with green-violet necks, brown hat. Idle: the three storeys of the coat never agree on a direction, all three correct it; the middle one closes the coat again and again. Reveal: the empty coat stands for a moment, collapses, fills up from below: one, two, three, hat. **Why it is the better design:** three characters, a costume and a story in one shape; everyone wants to show it to a friend. Parts: coat1-3, head, head2, eyes, hat, armL/R, legs.

## Not to be confused with: Toxic (Toxic Ooze Egg)
Both are messy. The kitchen is dry comedy with hard objects, a dead stop and a giant that never moves. Toxic is wet, pressure builds without a pause, and its giant looks back at us.
