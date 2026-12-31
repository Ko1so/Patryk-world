# Sugar Comet Egg (`Stellar`, folder `eggs/SugarCometEgg`)

Theme: **CANDY COMETS**.
The house rules in `eggs/BRIEFS.md` count for everything here. Sizes are in studs, width x height x depth. The ground is y = 0, the viewer stands on -Z, **+X is screen-left**. Nothing in this brief has been seen in the game yet.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 10, "Tap, tap, crown". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#FFD0E6` | fills the screen between lobby and stage |
| Main | `#FFA3CB` | strawberry glaze of the egg and the cake |
| Accent | `#5FE0D0` | the one thing you should look at: the mint sugar tail |
| Light | `#FFF6E6` | frosting, crown, flash, card |
| Dark | `#7A2E6E` | shadows, the hole, pupils |

Core light `#FFD9C7` until the rarity light. Main sky, stops (height, colour): [-1, `#FFBE8A`], [-0.1, `#FF9EC4`], [0.15, `#C98AE8`], [0.55, `#6B4BC0`], [1, `#2C1F78`]

## The egg
**Shape.** A leaning egg (3.4 x 3.3 x 2.6) with a head and a tail. The head is a glazed strawberry ball. Frosting swirls up from it into a soft-serve tip, bent like a flame in the wind. Three ribbons of coarse sugar crystals trail up to screen-left, short on the resting egg. It leans 12 degrees to screen-right, as if it wanted to go, and stands on a flat puddle of glaze.

**Materials.** All `skin`: pink glaze with a painted highlight, cream frosting in one continuous spiral (one piece that really flows, not separate pills), mint crystals, few thin sprinkles, a dark red cherry on the tip.

**Parts and meshes (6 of 8).** `shell` (glaze ball and puddle), `swirl` (upper half, turns round its own axis), `cherry` (child of swirl), `trail1` to `trail3`. In flight the trails grow to 2.5 times their size (`PartScale`); a stream of cream and mint sparks makes the rest of the tail.

**Idle.** Rocks forward and back like a runner before the start, the cherry wobbles after it.

**How it is made to crack:** `auto, 12`. The tool breaks the glaze ball in random zigzags. The swirl is an own part and is the cork.
1. 0.35: thin sugar-glass cracks, white and sharp.
2. 0.7: glaze pieces lift off, peach light and a little steam from the still warm sponge.
3. 1.0: the swirl comes loose and turns by itself, like a lid being unscrewed.

**The cork.** `ctx:Shatter(pop, { KeepBody = true })` keeps the swirl on stage: it shoots 9 studs up with the cherry in 0.35 s (`Pose.swirl`), the trails are hidden at once, the egg is switched off at pop + 0.4. In the show the swirl comes down again (a copy, `ctx:Prop("egg")` with the other parts hidden) and lands askew on a point of the frosting crown.

## Pets
**Family.** The dessert table after midnight. Every pet is a real dessert first and an animal second; you should want to bite it. Shiny glaze, thick frosting, no thin parts. No pet of this egg uses `Stage`. All entrances happen on the spot and take 1.5 s.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Gummy Bear** | - | 500 | 1 in 2 | x1 | Common | sitting toddler bear | `pet_gummy_bear` |
| **Donut Snail** | - | 300 | 1 in 3.3 | x1.1 | Common | snail with a donut shell | `pet_donut_snail` |
| **Cupcake Cat** | - | 130 | 1 in 7.7 | x1.25 | Common | cat sitting in a cupcake | `pet_cupcake_cat` |
| **Galaxy Gummy Bear** | - | 50 | 1 in 20 | x1.75 | Rare | big bear on all fours with a cub | `pet_galaxy_gummy_bear` |
| **Triple Choco Moose** | Triple Choco Snail | 18 | 1 in 56 | x2.5 | Rare | antlered moose | `pet_triple_choco_moose` |
| **Birthday Cupcake Cat** | - | 2 | 1 in 500 | x6 | Legendary | rotating three-storey cupcake tower with three cats | `pet_birthday_cupcake_cat` |

**Gummy Bear** (Common). Silhouette: round tummy, short raised arms, ears like buttons, sitting. Face: big happy eyes, open smile. Colours: strawberry red with a light rim, pink muzzle. Idle: the tummy bounces, he squeezes himself, springs back. Reveal: sits flat like a dropped jelly, bounces twice, arms up. Parts: torso, head, eyes, earL/R, armL/R, legL/R.

**Donut Snail** (Common). Silhouette: a thick glazed donut, upright, its hole facing us, on a cookie-dough snail that stands across the picture, head at screen-left and turned to us. Face: eyes on stalks, crooked smile. Colours: dough beige, pink glaze, mint sprinkles. Idle: the donut turns slowly, both eyes look at it and follow. Reveal: the donut stands alone, spins once, the snail pokes out, eyes last. Parts: torso, head, eyeL, eyeR, shell.

**Cupcake Cat** (Common). Silhouette: cat head and two paws out of a frosting swirl, cherry between the ears. Face: cosy smile, one ear forward. Colours: caramel cat, cream frosting, mint paper cup. Idle: sinks into the frosting up to the eyes, comes up again. Reveal: only the cup; a cream swirl shoots up, the cat pops out of it, cherry last. Parts: torso (cup), frosting, head, eyes, earL/R, armL/R, tail.

**Galaxy Gummy Bear** (Rare). Silhouette: a heavy bear on all fours, across the picture, head at screen-left and turned to us; small planets and stars set into its back; a tiny red gummy cub rides on it. Face: calm motherly eyes; the cub waves. Colours: blueberry violet, aqua belly, sugar stars. Idle: walks on the spot in slow motion, the cub slides and holds on to an ear. Reveal: stands heavily, one wave runs through the jelly from back to nose, the cub drops onto its back from 1.5 studs above and bounces. **Worth the odds:** two characters and a night sky inside the jelly. Parts: torso, head, eyes, earL/R, legFL/FR/BL/BR, cub.

**Triple Choco Moose** (Rare). Silhouette: gigantic antlers of three kinds of chocolate with rigid drops, wider than the body is high; short body, seen from the front, wafer-roll hooves. Face: long and friendly, chocolate milk moustache. Colours: dark, milk and white chocolate in clean layers, copper wrapper scarf. Idle: tries to lick a drop from its antler, never gets it. Reveal: he lifts his head: too heavy. Second try, free. **Worth the odds:** the widest silhouette of the family and a silly face. Parts: torso, head, jaw, eyes, hornL/R, legs, prop (scarf).

**Birthday Cupcake Cat** (Legendary). Silhouette: a three-storey cake tower with candles and a cat on top. Mother cat with a party hat, two kittens look out of the lower floors, seven candles round the second one. Face: mother beams, kittens peek left and right. Colours: white cake, cream and mint frosting, candle flames in `glow`. Idle: the floors turn against each other like a music box, the kittens appear and duck. Reveal: the storeys land on each other at 0.1, 0.25 and 0.4, the cat on top at 0.55, at 0.9 all flames jump up, the kittens look out. **Worth the odds:** a small carousel with three characters: the biggest party in the game. Parts: tier1-3, head, eyes, hat, armL/R, kitten1, kitten2, candles, flames.

## Not to be confused with: Common (Cloud Egg)
Both are soft and sweet. The Cloud Egg is sleepy and holds its breath. The Sugar Comet starts at a run, and its hit is a splash that stands still.
