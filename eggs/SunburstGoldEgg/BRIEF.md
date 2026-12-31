# Sunburst Gold Egg (`Legendary`, folder `eggs/SunburstGoldEgg`)

Theme: **SUN TEMPLE** (was ROYAL & DRIP). House rules, limits and the reasons for every decision: `eggs/BRIEFS.md`. How to build: `EGG_GUIDE.md`. Places are (x, y, z) in studs, the viewer stands on -Z, **+X is screen-left**.

`Legendary` is only the key of this egg. The Legendary show is one of its four shows.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 6, "The sun is brought". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#E9C9A0` | fills the screen between lobby and stage |
| Main | `#B5622B` | dull bronze: egg, blades, mirrors; terracotta walls |
| Accent | `#1E5FBF` | lapis: collar plates, capitals, mosaic |
| Light | `#FFF1CC` | the beam, highlights, flash, card |
| Dark | `#5A2A12` | shadows, outlines, pupils |

Core light `#FF8F7D` until the rarity light. Main sky, stops (height, colour): [-1, `#5A2A12`], [-0.06, `#B5622B`], [0.08, `#F2B59A`], [0.35, `#D98A86`], [0.75, `#7D5AA6`], [1, `#4A3C8A`]

**Nothing shines gold before the gold light.** Before sunrise the gold egg looks like bronze. The exact paint and tint are in "The egg" below: real gold with lapis under a tint over the whole model: on painted meshes a tint multiplies, so gold becomes `#B5622B` and lapis stays dark blue. Only the Legendary show takes the tint away. The sun is coral, never yellow. So the egg in the incubator is gold and needs no second model.

## The egg
**Paint.** Egg, blades and mirrors in their real gold `#FFC24A` with lapis, every slot with a `#@shade`; `Tint` `#B58295` with `TintAmount` 1 over the whole model until the gold light.

**Shape.** A tall smooth egg (3.2 high, on a stepped stone foot) that wears a wide pharaoh collar: three rows of plates round its belly, 3.6 wide. Behind it stands a folded fan of sun blades, a narrow bundle whose tip is the highest point (3.9). A small carved sun disc on the brow. No wings, and nothing above its head.

**Materials.** Shell gold metal with thin lapis lines. Collar plates gold and lapis in turn, foot sandstone.

**Moving parts** besides `shell`: `rowA` (top), `rowB`, `rowC` (one part per row), `disc`, `fan` (the closed bundle, one part), `foot`. The open fan is 11 copies of `prop_sun_blade`; swap them in when the last second begins.

**At rest** the disc turns one tooth further every half second.

**How it cracks**
1. 0.35: hairlines, coral light in them; one row of the collar is open.
2. 0.7: the pieces stand off, the disc turns faster.
3. 1.0: light between all pieces, the fan starts to move.

**How it is made:** auto, 12. The tool breaks the shell by chance, so no text and no beat depends on where a line runs. A row opens like a sunflower: `PartScale` (1.25, 1, 1.25), half a plate of turn and 0.25 down, so it lies wider and lower than before.

At the break the system drops the tint, and the pieces would fly in shining gold. In Common, Rare and Secret call `Shatter` with `Life` 0.01 and let 14 `fx_shard` in bronze and terracotta fly instead (`ctx:Chunks`). The Legendary show uses the real pieces.

## Pets
**Family.** The treasure keepers: each one guards a different piece of the pharaoh's treasure and has become as vain as the treasure. Every pet wears real gold (metal slot) and lapis blue, chin up.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Gold Chain Bulldog** | Gold Chain Bunny | 380 | 1 in 2.6 | x1 | Common | wide low quadruped | `pet_gold_chain_bulldog` |
| **Pharaoh Camel** | Pharaoh Bunny | 300 | 1 in 3.3 | x1.05 | Common | two-humped long-legged camel | `pet_pharaoh_camel` |
| **24K Drip Croc** | 24K Drip Hare | 200 | 1 in 5 | x1.1 | Common | crocodile across the picture with its head turned to us | `pet_24k_drip_croc` |
| **Samurai Beetle** | Samurai Rabbit | 80 | 1 in 12 | x1.5 | Rare | upright six-legged beetle | `pet_samurai_beetle` |
| **Solar Patrik** | - | 36 | 1 in 28 | x2.5 | Rare | rigid hare on top of an upright sun wheel | `pet_solar_patrik` |
| **Sunburst King** | - | 4 | 1 in 250 | x6 | Legendary | peacock with a sun-ray tail fan | `pet_sunburst_king` |

Nobody in this family needs `Stage`.

**Gold Chain Bulldog** (Common). Silhouette: sits facing us, chest as wide as a door, a chain with links as big as its paws. Face: underbite, sleepy pride. Colours: sand brown, white chest, gold chain, lapis tag. Idle: the chain swings, it lifts its chin so that you can see it better. Reveal: the chain drops onto its neck, clonk, the dog sags, then the chin comes up again. Parts: torso, head, jaw, eyes, prop (chain), legs.

**Pharaoh Camel** (Common). Silhouette: seen from the side, head turned to us; striped royal headcloth, a tiny golden saddle throne between the humps. Face: long lashes, chewing, unimpressed. Colours: camel beige, lapis and gold stripes. Idle: chews, one knee knocks against the other. Reveal: lies folded up, unfolds the front legs, then the back legs, much too tall. Parts: torso, neck, head, eyes, legsF, legsB, prop (throne).

**24K Drip Croc** (Common). Silhouette: lies across the picture, head at screen-left and turned to us, tail curled up at the other end; puffy gold jacket, a row of gold teeth. Face: grin from ear to ear. Colours: deep green, gold jacket and teeth, lapis zip. Idle: opens the mouth, ting, closes it, very pleased. Reveal: lies flat; lifts only head and tail; the jaw snaps shut and the teeth gleam. Parts: torso, head, jaw, eyes, tail, prop (jacket), legs.

**Samurai Beetle** (Rare). Silhouette: rhinoceros horn as a helmet crest, layered wing cases as armour, two pairs of arms. Face: calm slit eyes under the helmet rim. Colours: lacquer black, gold edges, lapis cords. Idle: all four hands rest on two small swords; it bows a finger's width. Reveal: wing cases wide open and trembling, then they close plate by plate and all four hands go to the swords. **Why it is the better design:** armour that is part of the animal, and the first real pose with dignity. Parts: torso, head, eyes, horn, armL/R, arm2L/R, wingL/R, legs.

**Solar Patrik** (Rare). Silhouette: Patrik stands on top of an upright golden wheel with short flames round its rim, like on a circus ball. Face: flat mouth, thousand-yard stare. Colours: hare brown, white-gold collar, wheel gold with a coral rim and lapis hub. Idle: the wheel turns a little to the left, a little to the right; he flicks one ear away from the heat. Reveal: the wheel rolls one stud to the side and back and carries him along (`Add` on the whole pet, `wheel` turns to match). He has not noticed. Blink. **Why it is the better design:** he rides the biggest light in the egg and could not care less. Parts: torso, head, eyes, earL/R, wheel, flames.

**Sunburst King** (Legendary). Silhouette: slim bird before a three-quarter disc of 13 blades, each with a lapis eye. Face: slim head, crown of three thin feathers, eyes closed until the fan is open. Colours: white-gold body, lapis throat, blades gold and coral. Idle: the fan closes to a bundle and opens blade by blade like a hand of cards; one bright blade travels round. Reveal: stands with the closed bundle, looks at us, then FAN: open in 0.4 s (0.3 to 0.7), eyes open last. **Why it is the better design:** the egg's own sun blades have become a living tail, one gesture that fills the screen. Parts: torso, neck, head, eyes, crown, legs, ray0 (middle blade), rayL1-3, rayR1-3 (two neighbouring blades each: a mirrored pair in one part could not open to both sides).

## Not to be confused with: Divine (Halo Egg)
Both have warm light. The temple goes forward: an aisle, columns, a beetle that pushes the sun; it is terracotta and lapis. The Halo Egg goes up, is pearl and rose, and has no sun.
