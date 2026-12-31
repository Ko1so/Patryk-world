# Dragon Forge Egg (`Infernal`, folder `eggs/DragonForgeEgg`)

Theme: **DRAGON FORGE**.
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 14, "The last blow". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#3A0F12` | fills the screen between lobby and stage |
| Main | `#4B3A3C` | egg and biggest shapes |
| Accent | `#FF6A2A` | the one thing you should look at |
| Light | `#FFE9C9` | highlights, flash, card |
| Dark | `#1E1216` | shadows, outlines, pupils |

Core light `#FF6A2A` until the rarity light. Main sky, stops (height, colour): [-1, `#FF6A2A`], [-0.35, `#9E2A16`], [0, `#4A1518`], [0.5, `#22101A`], [1, `#120A14`]

## The egg
**Shape.** A heavy, bottom-wide egg (3.4 high, 3.0 wide) of overlapping dragon scales that lie like roof tiles. Two thick curved ram horns (each one smooth, tapered body) frame it. Three iron bands and a ring on the front; it stands in a square iron foot like the foot of an anvil.

**Materials.** Scales dark basalt with ember-red edges, glowing seams `glow` orange between the rows, horns bone with black tips, bands raw iron (metal).

**Moving parts** (besides `shell`): `horns`, `rowTop`, `rowMid`, `rowLow` (rows of scales that can lift), `ring`.

**Idle.** The rows of scales lift and fall like the flank of a sleeping dragon, the seams glow brighter with every breath, the ring clinks.

**How it is made to crack:** auto, 12. The tool breaks the shell into zigzag pieces spread by chance, so no text and no beat depends on where a line runs. Heat goes from dark orange to cream white, never through yellow. The pet stands in the glow like a fresh casting and cools to its own colours in 0.6 s (whole pet `Tint` `#FF7A2E`, `TintAmount` 1 to 0).

**How it cracks**
1. 0.35: after blow one: a dent with a star of glowing lines.
2. 0.7: after blow two: one iron band bursts, scales stand up.
3. 1.0: after the last blow: the whole egg is cream-white hot, horns laid back, bands gone.

## Pets
**Family.** Made here: dragon, stone and firebird, each fresh from the fire. Rule: dark outside, glowing inside (light in throat, chest or seams), rounded hands and paws against sharp horns.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Baby Dragon** | - | 500 | 1 in 2 | x1 | Common | sitting big-headed dragon | `pet_baby_dragon` |
| **Magma Golem** | - | 300 | 1 in 3.3 | x1.1 | Common | stove-bellied boulder biped | `pet_magma_golem` |
| **Phoenix Chick** | - | 130 | 1 in 7.7 | x1.25 | Common | round chick | `pet_phoenix_chick` |
| **Blue Flame Dragon** | - | 50 | 1 in 20 | x1.75 | Rare | long coiled flying dragon | `pet_blue_flame_dragon` |
| **Obsidian Golem** | - | 18 | 1 in 56 | x2.5 | Rare | floating knight of loose shards | `pet_obsidian_golem` |
| **Immortal Phoenix** | - | 2 | 1 in 500 | x6 | Legendary | grand firebird with spread wings | `pet_immortal_phoenix` |

**Baby Dragon** (Common). Silhouette: head as big as the body, tiny bat wings, horns like buds. Face: round eyes, one fang, smoke from one nostril. Colours: ember red, sand belly, dark wings. Idle: hiccup: small smoke ring, is startled by it. Reveal: sneezes a small flame, looks very pleased with itself. Parts: torso, head, eyes, jaw, hornL/R, wingL/R, armL/R, legL/R, tail.

**Magma Golem** (Common). Silhouette: round rock body with an oven door as a belly, short legs, fists like potatoes. Face: two embers for eyes, wide friendly mouth of light. Colours: basalt, orange seams, iron oven door. Idle: the door opens by itself, it pushes it shut, warms its hands on it. Reveal: single stones land and stack up, the oven goes on last. Parts: torso, door, eyes, armL/R, legL/R, hat (rock).

**Phoenix Chick** (Common). Silhouette: ball of down with a flame crest and stubby wings, still a piece of shell on its head. Face: beak open, eyes shining. Colours: orange, yellow belly, glow crest. Idle: beats its wings, lifts off by a finger, falls on its bottom. Reveal: shell hat pops off, crest lights up like a match. Parts: torso, eyes, jaw, hat, crest, wingL/R, legL/R.

**Blue Flame Dragon** (Rare). Silhouette: snake-like dragon in a knot of two loops, whiskers, mane of blue flames, holds a burning pearl. Face: wise narrow eyes, calm smile. Colours: cobalt, light blue belly, white-blue glow mane. Idle: the loops move through each other, the pearl circles from claw to claw. Reveal: a closed coil in the shape of a flame; it unwinds. **Why it is the better design:** From toddler to old master: long line, flowing segments, own light in the coldest colour of the forge. Parts: head, jaw, eyes, seg1-5, mane, armL/R, tail, prop (pearl).

**Obsidian Golem** (Rare). Silhouette: pieces of volcanic glass held around a violet core without touching: mask, breastplate, two blade arms, no legs. Face: narrow glowing slits in a smooth mask. Colours: black glass with violet edges, violet glow core. Idle: the pieces breathe apart and together, a small blade halo turns over its head. Reveal: black splinters shoot in from all sides and stop dead in the right place. **Why it is the better design:** Pure design: gaps as a silhouette, light between the parts, no weight at all. Parts: core, mask, eyes, chest, bladeL/R, shard1-4, halo.

**Immortal Phoenix** (Legendary). Silhouette: wings wide open like a gate, five tail plumes hang down to the floor like a train, sun crest. Face: noble head, closed eyes that open at the end. Colours: white and pale gold feathers, cyan glow core, orange tips. Idle: slow wing beats; every 12 s it folds down to a small heap of embers (chick eyes look out) and rises again. Reveal: closed wings like a heap of embers; neck, wings, one single great beat. **Why it is the better design:** The only pet with a life cycle in its idle; the largest wings in the game. Parts: torso, neck, head, eyes, crest, wingL1/L2, wingR1/R2, tail1-3, ash.

## Not to be confused with: Glacial (Ice Ring Egg)
Opposites on purpose. There one line without force; here only force, rhythm and heat, struck from below. Nothing here is light or elegant.
