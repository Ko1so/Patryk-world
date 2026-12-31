# Event Horizon Egg (`Void`, folder `eggs/EventHorizonEgg`)

Theme: **BLACK HOLE**.
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Functions: `EGG_GUIDE.md`, sections 6 and 9. Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 17, "Plop". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#12081F` | fills the screen between lobby and stage |
| Main | `#2A1248` | egg rim, platform, biggest shapes |
| Accent | `#FF8A2E` | embers in the disc and rims, small |
| Light | `#EADCFF` | stars, highlights, the white garden, card |
| Dark | `#05020A` | egg, shadows, pupils |

Core light `#9B5CFF` until the rarity light. Main sky, stops (height, colour): [-1, `#05020A`], [-0.15, `#170A2C`], [0.05, `#3A1A63`], [0.3, `#140A28`], [1, `#05020A`]

## The egg
**Shape.** A black egg, 3.1 high and 2.4 wide, so smooth that it reads as a hole. Around its waist a tilted disc, 3.4 wide and at most 3.0 deep. Upright behind it a thin ring of light, 3.4 high, that outlines the egg and closes over its top. At the upper screen-right a bite is missing from the shell; its crumbs drift in a spiral towards the ring. Black shape: an egg inside a ring, cut by a tilted disc.

**Materials.** Shell `#05020A` with a painted violet edge (`#2A1248` to `#5B2A96`), so it never loses its shape against the sky. Disc `glow`, dull burnt orange (`#C9651F`, brighter embers in Accent). Ring `glow` `#EADCFF`. Crumbs dark violet with one bright edge.

**Moving parts** (besides `shell`): `disc`, `lens` (the upright ring), `crumbs1`, `crumbs2`. Five meshes.

**Idle.** The egg itself never moves. Disc and crumbs turn around it, the crumbs a little too fast; every few seconds one group of crumbs shrinks to nothing and starts again at the bite.

**How it cracks** (`auto, 12`: the tool's random zigzag)
1. 0.35: dark cracks without any light. A `State` at 0 sets `ctx.CoreColor` to Dark for that.
2. 0.7: a thin violet glow deep in the cracks. Six short `fx_beam` threads run from the shell INTO the egg.
3. 1.0: the light of the tier, but still drawn inwards. The cracks open and nothing flies out.

**How it is made.** In the show the egg first grows with everything it eats (its giant copy is `giant_void_egg`). The pieces are never pulled inwards one by one. For the collapse the WHOLE egg shrinks: 0.1 s up to 1.08, then `Scale` to 0.02 around its middle (1.55 above the ground) while it spins; the disc and then the ring go last. At Pop `Scale` jumps back to 1 in the same frame in which `Shatter` throws the 12 pieces out. Set `AllowOffscreen = true` in `Config`: for a moment there is nothing to see, and that is meant.

## Pets
**Family.** What lives where light cannot escape. Black bodies always with a bright violet or orange rim line and a soft inner gradient, so the shape stays readable; large quiet eyes; no movement is in a hurry. All entrances happen on the spot. Only the Supernova Moth uses `Stage`, for its three waves; nobody darkens anything.

| Pet | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|
| **Void Cat** | 500 | 1 in 2 | x1 | Common | sitting cat with a waist ring | `pet_void_cat` |
| **Shadow Serpent** | 300 | 1 in 3.3 | x1.1 | Common | coiled snake with a hood | `pet_shadow_serpent` |
| **Eclipse Moth** | 130 | 1 in 7.7 | x1.25 | Common | fluffy six-legged moth on foot | `pet_eclipse_moth` |
| **Singularity Cat** | 50 | 1 in 20 | x1.75 | Rare | perfect ball cat with an accretion disc | `pet_singularity_cat` |
| **Antimatter Serpent** | 18 | 1 in 56 | x2.5 | Rare | ring serpent biting its own tail | `pet_antimatter_serpent` |
| **Supernova Moth** | 2 | 1 in 500 | x6 | Legendary | six-winged stained-glass star | `pet_supernova_moth` |

**Void Cat** (Common). Silhouette: slim, tall ears, a light ring tilted round its waist, tail with a light tip. Face: big violet slit eyes, tiny smile. Colours: black-violet, magenta ring. Idle: the tail tip writes a circle, then the ring tips over to the other side. Reveal: only the ring lies there, flat; ears come up through it, then the head, then the rest; the ring stays at the waist (0.7). Parts: torso, head, eyes, earL/R, legs, tail, ring.

**Shadow Serpent** (Common). Silhouette: two wide coils, on top a big rounded head with a raised hood. Face: friendly slit eyes, forked tongue tip. Colours: deep violet, pale belly plates, orange hood drawing. Idle: the head sways, tongue out, the hood opens a little. Reveal: a flat spiral; it winds itself up coil by coil, head last, the hood snaps open. Parts: torso (lower coil), seg2, head, jaw, eyes, hoodL/R, tail.

**Eclipse Moth** (Common). Silhouette: thick fur collar, wings folded over its back like a tent, a small ring-shaped lamp on a stalk before its forehead. Face: very large round eyes, feather feelers. Colours: plum, cream collar, orange rings on the wings, lamp pale violet. Idle: rubs its feelers, opens the wings by a finger, looks at its lamp, closes them. Reveal: flutters half a stud up, bumps into its own lamp, sits down, the lamp swings on. Parts: torso, head, eyes, antennaL/R, wingL/R, legsA, legsB, lamp.

**Singularity Cat** (Rare). Silhouette: a cat curled up so tightly that it is a ball: two ear tips, one tail line, and round it a wide burning disc. The disc is tipped 60 degrees towards us: 4.6 wide but only 2.4 deep. Face: one eye open. Colours: deepest black, burning orange disc, violet rim. Idle: the disc turns, a shoe, a cup and a star circle in it; it yawns and one of them is gone; later it is back. Reveal: a point, a ring, a ball; the ears pop out last. **Why it is the better design:** the egg itself as a cat: simplest shape, strongest light, best joke. Parts: torso, eyes, earL/R, jaw, disc, bit1-3.

**Antimatter Serpent** (Rare). Silhouette: a white serpent as a perfect standing ring, inside it a view into another starry sky. Face: calm red eyes, holds its tail tip like a pacifier. Colours: white, dark plates, thin rim in magenta and cyan. Idle: the ring turns slowly (one turn in 24 s); whenever the head is at the top it lets go, says something, bites again. Reveal: two half rings one stud apart snap together, the sky lights up inside (`PartTint`). **Why it is the better design:** the family turned inside out: white instead of black, a ring instead of a body, a window instead of a belly. Parts: window (the hub, everything hangs on it), seg1-6, head, jaw, eyes.

**Supernova Moth** (Legendary). Black shape: six-pointed star of wings with a tiny body. Three pairs of wings of different size, 5.4 studs across, each like a church window with a galaxy in it. Face: small, peaceful, white eyes like stars. Colours: white-gold body, wings from orange over magenta to violet, dark veins. Idle: the pairs beat one after another like a slow flower; with each round one light runs outwards, pair by pair (`PartTint`). Reveal: closed to a slim white bud; the pairs open at 0.15, 0.45 and 0.8, smallest first. `Stage`: one `ctx:Ring` and a few `Glow` sparks per pair, each ring larger, each with `PrismSweep`, the last with `ImpactBig`. **Why it is the better design:** after so much darkness the biggest light: it is the explosion the egg never had. Parts: torso, head, eyes, antennas, wing1L/R, wing2L/R, wing3L/R.

## Not to be confused with: Abyssal (Kraken Pearl Egg) and Cosmic
Abyssal shows more and more; here there is less and less until nothing is left. Cosmic is a trip through many places; this is one place that is eaten.
