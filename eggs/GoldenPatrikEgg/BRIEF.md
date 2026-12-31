# Golden Patrik Egg (`Patrik`, folder `eggs/GoldenPatrikEgg`)

Theme: **PLANET PATRIK**.
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 19, "The blink". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#6B4226` | fills the screen between lobby and stage |
| Main | `#7FB845` | egg and biggest shapes |
| Accent | `#A63D4A` | the one thing you should look at |
| Light | `#FFF2D0` | highlights, flash, card |
| Dark | `#3A2016` | shadows, outlines, pupils |

Core light `#A8F06A` until the rarity light. Main sky, stops (height, colour): [-1, `#3E6B2A`], [-0.1, `#A8E063`], [0.12, `#FFE08A`], [0.5, `#5B7FD0`], [1, `#141E54`]

## The egg
**Shape.** A calm golden egg (2.35 high) with two long upright hare ears with dark tips (3.9 with ears; they are always up). On the front a face of the fewest possible lines: two wide dark eyes that look straight through you, a flat mouth. A collar of three cabbage leaves. No crown, no rings, no extras: the silhouette is ears and egg.

**Materials.** Gold as dull antique satin metal `#B98A3A`, no bright gold before the rarity light, ears hare brown with dark tips and cream insides, eyelids slightly darker gold, leaves fresh green.

**Moving parts** (besides `shell`): `earL`, `earR`, `lids` (open, they only close for the slow blink), `leaves`.

**Idle.** 95 % nothing. Every 5 s one ear flick. Every 9 s a blink with half speed. It never looks at anything.

**How it is made to crack:** hand, 2. It opens like a breakfast egg: one clean cut across the forehead. `shard01` is the cap with both ears, `shard02` the cup with the face, plus `core`. The cap falls off at Pop, the cup stays (`KeepBody`).

**How it cracks**
1. 0.35: a hairline starts above one eye. The face does not change.
2. 0.7: the hairline has gone once round the forehead, green light in it. The face does not change.
3. 1.0: the cap stands a finger off, light all round. One ear flick. The face does not change.

## Pets
**Family.** The house of Patrik: he himself and those who worship cabbage. Rule for every Patrik: lean wild hare, tall upright ears with dark tips, stiff arms, wide dark eyes straight ahead (thousand-yard stare, at most a slow blink), flat mouth. He never smiles, never waves, never hurries. All excitement happens around him.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Kapustochka Titan** | - | 500 | 1 in 2 | x1 | Common | cabbage ball with leaf fists | `pet_kapustochka_titan` |
| **Sofa Patrik** | - | 300 | 1 in 3.3 | x1.1 | Common | hare sitting on a sofa | `pet_sofa_patrik` |
| **Patrik Emperor** | - | 130 | 1 in 7.7 | x1.25 | Common | upright robed hare | `pet_patrik_emperor` |
| **Void Kapustochka Titan** | - | 50 | 1 in 20 | x1.75 | Rare | carnivorous cabbage plant | `pet_void_kapustochka_titan` |
| **Galaxy Sofa Patrik** | - | 18 | 1 in 56 | x2.5 | Rare | hare lying on a flying sofa across the picture | `pet_galaxy_sofa_patrik` |
| **The First Patrik** | - | 2 | 1 in 500 | x6 | Legendary | small wild hare inside a giant constellation of a hare | `pet_the_first_patrik` |

**Kapustochka Titan** (Common). Silhouette: thick round cabbage, four outer leaves as arms and shoulders, tiny feet. Face: grumpy brows, underlip. Colours: light and dark green, cream ribs. Idle: pounds one leaf fist into the other, a leaf falls off, it puts it back. Reveal: unrolls leaf by leaf on the spot, wants to look dangerous. Parts: torso, eyes, browL/R, leaf1-4, legL/R.

**Sofa Patrik** (Common). Silhouette: small patterned sofa, Patrik in the exact middle, paws on his knees. Face: flat mouth, stare straight ahead. Colours: hare brown, wine-red patterned sofa, wood. Idle: nothing, ear flick, blink. A cushion slides down very slowly. Reveal: the sofa lands with a thud, jumps once. He stays on it as if glued. Parts: sofa, cushion, torso, head, eyes, earL/R.

**Patrik Emperor** (Common). Silhouette: floor-length coat with cabbage-leaf collar, tall crown between the ears, sceptre with a cabbage. Face: as always. The crown is slightly crooked, he does not care. Colours: brown, burgundy coat, gold, green stones. Idle: stands. The sceptre slips, one paw catches it without him looking. Reveal: the coat stands there empty; he rises slowly out of the collar. Parts: torso, head, eyes, earL/R, crown, coat, prop (sceptre).

**Void Kapustochka Titan** (Rare). Silhouette: wide open leaf mouth with a starry sky as a throat, walks on four vine legs, leaf crown. Face: no eyes in the face; one single eye on a stalk that looks into its own mouth. Colours: black-violet leaves, neon green ribs and tongue light. Idle: mouth opens and closes, a small star flies out and is caught again. Reveal: a small closed cabbage opens: it is much bigger inside (`PartScale`). **Why it is the better design:** The nice cabbage becomes a creature: new body, depth inside the mouth, something you have not seen before. Parts: torso, leaf1-6, eye, tongue, leg1-4.

**Galaxy Sofa Patrik** (Rare). Silhouette: a long galaxy sofa hovers across the picture with two small rocket feet and a floor lamp as an antenna; Patrik lies on his back on it, arms at his sides, ears over the armrest at screen-left. Face: stares at the ceiling. There is no ceiling. Colours: deep blue sofa with stars, cyan fringe glow, brown hare. Idle: the sofa rocks as if in slow waves, the lamp nods, a remote control floats past; he lies still. Reveal: full brake on the spot: cushion, glasses and slippers fly forward and swing back. He does not move. **Why it is the better design:** A vehicle, a room and a sleeping place in one, with the best contrast between movement and Patrik. Parts: sofa, flame, lamp, torso, head, eyes, earL/R, prop (remote).

**The First Patrik** (Legendary). Silhouette: a giant hare made only of stars and thin straight lines between them, angular, 1.5 times as high as he is and always visible; inside it sits a small, perfectly simple, real-looking wild hare. No crown, no gold, no cushion. Face: wide dark eyes, wet nose, the very first stare. He looks at you, and only at you. Colours: warm hare brown, cream belly, dark ear tips; stars cream and pale green. Idle: he breathes. One paw twitch. The stars twinkle one after another and all go dim for a moment when he blinks. Reveal: the outline of stars draws itself round an empty place. Then he sits there and has been there all along. **Why it is the better design:** The rarest pet of the last egg wears nothing and does nothing; the sky itself has taken his shape. Best fur, best eyes. Parts: torso, head, eyes, earL/R, legs, tail, starsA, starsB, lines.

## Not to be confused with: Legendary (Sunburst Gold Egg)
That egg worships light. This one is dull antique gold and could not care less. All other shows build up tension by doing more; this one does it by doing nothing.
