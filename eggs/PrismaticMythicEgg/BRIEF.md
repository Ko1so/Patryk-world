# Prismatic Mythic Egg (`Mythic`, folder `eggs/PrismaticMythicEgg`)

Theme: **CRYSTAL MYTHS** (was MYTHIC MEME).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 8, "Six become one". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#E6DEFF` | fills the screen between lobby and stage |
| Main | `#B9A2FF` | egg and biggest shapes |
| Accent | `#45E0E8` | the one thing you should look at |
| Light | `#FFFFFF` | highlights, flash, card |
| Dark | `#4B1E6B` | shadows, outlines, pupils |

Core light `#F4F0FF` until the rarity light. Main sky, stops (height, colour): [-1, `#3B2A86`], [-0.3, `#7C63D6`], [0.05, `#B9A2FF`], [0.45, `#DCD2FF`], [1, `#F9F6FF`]

## The egg
**Shape.** A tall double pyramid of crystal, more jewel than egg (3.7 high, 2.4 wide): 12 large facets that never quite touch, they float a finger's width from the core like a jewel mid-explosion. Three small loose crystals circle the tip.

**Materials.** Every facet one clear colour of the spectrum in pastel, white bevels (vertex colours; only the three small crystals are glass). Core `glow` white. Thin gold claw at the bottom.

**Moving parts** (besides `shell`): `ringA` to `ringD` (three facets each, from the foot to the tip), `crystals`, `claw`. When cracks show, the 12 facets are the 12 shards, so each one moves alone.

**Idle.** Facets breathe out and in, one after another, so that a wave of colour runs up the egg; the small crystals circle at different speeds.

**How it is made to crack:** hand, 12. The twelve facets are the pieces: `egg_shards.sculta` with `shard01` to `shard12` and `core`, clean flat cuts, no zigzag.

**How it cracks**
1. 0.35: the gaps between the facets get wider and stay wide.
2. 0.7: every facet turns a little around its own axis, white rays between them.
3. 1.0: the facets stand in rings like a chandelier, the core is almost free.

## Pets
**Family.** Old myths cut from crystal, with perfectly straight faces. Rule: each pet is a known creature of legend (never a brand), has at least one crystal part that carries the spectrum, and takes itself very seriously.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Marble Minotaur** | GigaChad Patrik | 400 | 1 in 2.5 | x1 | Common | huge-shouldered biped | `pet_marble_minotaur` |
| **Crystal Gargoyle** | - | 300 | 1 in 3.3 | x1.05 | Common | crouching gargoyle with folded wings | `pet_crystal_gargoyle` |
| **Prism Jackalope** | Prismatic Hare | 190 | 1 in 5.3 | x1.1 | Common | antlered hare on all fours | `pet_prism_jackalope` |
| **Kapustochka Hydra** | Kapustochka God | 72 | 1 in 14 | x1.6 | Rare | three-headed hydra | `pet_kapustochka_hydra` |
| **Sigma Patrik Prime** | - | 35 | 1 in 29 | x2.5 | Rare | marble bust on a floating pedestal | `pet_sigma_patrik_prime` |
| **Spectrum Genie** | Ultra Instinct Bunny | 3 | 1 in 333 | x6 | Legendary | horned genie twisted out of seven ribbons of smoke | `pet_spectrum_genie` |

**Marble Minotaur** (Common). Silhouette: statue torso three times as wide as its hips, tiny legs, big horns, crack lines filled with gold. Face: carved noble face, forgets to look tough and smiles. Colours: white marble, gold veins, violet crystal horns. Idle: changes pose like a statue: click, hold, click, hold. Reveal: lands as a statue on a small plinth, dust falls off, eyes open. Parts: torso, head, eyes, hornL/R, armL/R, legL/R.

**Crystal Gargoyle** (Common). Silhouette: a crouching creature cut from smoky crystal, two pointed ears, folded wings that stand up like a collar, chin on its knees. Face: heavy brow, bored eyes, one small fang. Colours: smoky violet with clear lilac edges, mint light in the throat. Idle: sits like a rain spout on a roof; every 6 s it spits one drop of light, watches it fall and looks innocent. Reveal: crouches as a closed stone block, the wings snap open and fold again, it spits one drop of light (`Stage`). Parts: torso, head, jaw, eyes, wingL/R, armL/R, legs, tail.

**Prism Jackalope** (Common). Silhouette: wide crystal antlers like a crown of icicles, thick winter coat. Face: alert dark eyes, small serious mouth. Colours: snow white, pink ears, spectrum antlers. Idle: turns the antlers through the light, a stripe of colour walks over the floor. Reveal: one hop on the spot; its antlers throw a fan of seven `fx_beam` (`Stage`). Parts: torso, head, eyes, earL/R, hornL/R, legs, tail.

**Kapustochka Hydra** (Rare). Silhouette: three cabbage heads on long green necks from one leaf-scaled body, each with a crystal dew drop on the brow. Face: one sleepy, one furious, one delighted. Colours: cabbage green, pale leaf veins, lilac crystals. Idle: the heads quarrel in silence: the furious one bites a leaf of the sleepy one, the happy one looks at us. Reveal: one head comes out, looks, calls the second; both pull the third. **Why it is the better design:** Three faces, three moods, one body: it plays a scene with itself. Parts: torso, neck1-3, head1-3 (with eyes), tail, legs.

**Sigma Patrik Prime** (Rare). Silhouette: only head, ears and chest as a monument, no arms, no legs; the pedestal does the moving. Face: flat mouth, thousand-yard stare, chiselled. Colours: white marble with hare-brown shading, spectrum rim on the ears, gold plinth. Idle: does nothing at all; the pedestal turns, sinks, rises, and gives up. Reveal: stands with his back to us. The pedestal turns him round. He would have come round by himself. Probably. **Why it is the better design:** The purest joke in the egg: a masterpiece of a statue of somebody who does not care. Parts: torso, head, eyes, earL/R, plinth, ring.

**Spectrum Genie** (Legendary). Silhouette: a small white crystal lamp; out of its spout rise seven ribbons of coloured smoke that twist into one column and become broad shoulders, two curved horns and crossed arms, all far larger than the lamp. Face: calm half-shut eyes, one raised brow, the smile of somebody who has heard every wish. Colours: seven clear colours in the ribbons, white where they meet, so face, shoulders and arms are white with a lilac shade; lamp white with mint light. Idle: the ribbons turn round each other without end, each keeps its colour; every 8 s he uncrosses one arm, looks at his nails and crosses it again. Reveal: only the lamp. Seven ribbons of colour rise, twist together, and where they meet it is white: shoulders, horns, crossed arms. **Why it is the better design:** The egg's whole idea in one figure: all colours together are white light, and it can be seen in motion all the time. Parts: lamp, ribbon1-7, torso, head, eyes, horns, arms.

## Not to be confused with: Cosmic (Multiverse Cosmic Egg)
Both play with rings. Here the ring lies flat round us, we stand still in its middle and look down on a picture. In the Multiverse Egg we fall through the rings and see their machine from outside.
