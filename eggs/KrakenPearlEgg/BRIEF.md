# Kraken Pearl Egg (`Abyssal`, folder `eggs/KrakenPearlEgg`)

Theme: **DEEP SPACE OCEAN**.
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 15, "The pearl lights up". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#0A2A5C` | fills the screen between lobby and stage |
| Main | `#173F7F` | egg and biggest shapes |
| Accent | `#FF8FA3` | the one thing you should look at |
| Light | `#DFFBF4` | highlights, flash, card |
| Dark | `#071633` | shadows, outlines, pupils |

Core light `#7CFFD8` until the rarity light. Main sky, stops (height, colour): [-1, `#050B1C`], [-0.2, `#0A1E44`], [0.2, `#173F7F`], [0.6, `#2C6A9E`], [1, `#5FB7B8`]

## The egg
**Shape.** Two ribbed clam halves standing upright and slightly open (3.4 wide, 3.3 high) and in the gap a big pearl; four curled, truly tapering tentacles with suction cups hold it from below, built as two pairs. A starfish sits crooked on the hinge like a hairclip.

**Materials.** Clam outside deep blue with coral-pink rib edges, inside pearly white; pearl light with a painted colour film; tentacles violet to coral at the tips; small mint dots, painted. At most eight meshes.

**Moving parts** (besides `shell`): `valveL`, `valveR` (clam halves, hinge at the back), `armsA`, `armsB` (two arms each), `star`. The pearl is the part `shell`: the pearl is the egg, the clam is its armour.

**Idle.** The clam breathes: two degrees open, shut, a bubble rises. The tips of the arms curl in turn. The starfish slips and climbs back.

**How it is made to crack:** auto, 10. The tool breaks the shell into zigzag pieces spread by chance, so no text and no beat depends on where a line runs. `Shatter` with `KeepBody`: only the pearl breaks, the clam stays and opens.

**How it cracks**
1. 0.35: the clam snaps shut; a fine line on the pearl throws mint light through the zigzag of the edge.
2. 0.7: the arms squeeze, the clam grinds, a net of cracks covers the pearl.
3. 1.0: the arms let go, the clam halves push open against the water, pearl light like a lamp.

## Pets
**Family.** The deep, but friendly. Rule: dark bodies with their own small lights (glow dots along the sides), big eyes for the dark, everything floats: no pet stands on the ground with its full weight.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Baby Kraken** | - | 500 | 1 in 2 | x1 | Common | head with eight short arms | `pet_baby_kraken` |
| **Space Whale** | - | 300 | 1 in 3.3 | x1.1 | Common | round floating whale | `pet_space_whale` |
| **Angler Fish** | - | 130 | 1 in 7.7 | x1.25 | Common | narrow upright fish on two fins with a lantern pole | `pet_angler_fish` |
| **Royal Kraken** | - | 50 | 1 in 20 | x1.75 | Rare | nautilus with a spiral shell throne | `pet_royal_kraken` |
| **Galaxy Whale** | - | 18 | 1 in 56 | x2.5 | Rare | long whale in an arc across the picture with an airship cabin | `pet_galaxy_whale` |
| **Abyss Angler** | - | 2 | 1 in 500 | x6 | Legendary | giant mouth with a living lure | `pet_abyss_angler` |

**Baby Kraken** (Common). Silhouette: big soft head, arms like a skirt, a tiny captain's cap. Face: big eyes, small sideways smile. Colours: violet, coral suction cups, mint dots. Idle: hops up with a pump of all arms, sinks. Reveal: a puff of ink (Stage), it puts its cap straight. Parts: torso, eyes, hat, arm1-8.

**Space Whale** (Common). Seen from the side, head turned to us. Silhouette: belly bigger than everything else, tail flukes like a heart, fountain of stars. Face: small kind eyes, long smile line. Colours: blue, white ribbed belly, star freckles. Idle: slow nodding, fluke beats, fountain. Reveal: opens its mouth, spits out a star (Stage). Parts: torso, jaw, eyes, wingL/R, tail1, tail2, prop (fountain).

**Angler Fish** (Common). Silhouette: a narrow fish that walks upright on two fins like a night watchman and carries a lantern on a long pole. Face: round attentive eyes under a small peaked cap of scales, five round teeth. Colours: teal, coral fins, warm mint lamp. Idle: two steps on the spot, lifts the lantern, looks left, looks right, nods: all quiet. Reveal: its lamp goes on (`PartTint`), lights up its own face, and it is startled. The stage stays lit. Parts: torso, jaw, eyes, pole, lamp, wingL/R, legL/R, tail.

**Royal Kraken** (Rare). Silhouette: an ammonite shell in crimson and gold as a throne, the kraken looks out of the opening, arms as a fringe, crown. Face: raised brow, waiting for you to bow. Colours: crimson, gold stripes, cream arms. Idle: the shell rolls half a turn and back, two arms fan it air. Reveal: closed shell, upright; the arms roll out, crown last. **Why it is the better design:** Hard and soft in one shape: a big readable spiral plus living arms. Parts: shell, torso, eyes, brow, crown, arm1-6.

**Galaxy Whale** (Rare). Silhouette: a stretched humpback whale in an arc across the picture, head at screen-left and turned to us, long wing fins, a small lit cabin under its belly, two mini fish as pilots. Face: half-closed old eyes, scars like constellations. Colours: night violet, pink belly, warm cabin lamps, star map skin. Idle: glides, long fins beat slowly, the cabin swings after, the pilots wave. Reveal: one wave runs through the long body; the cabin swings after it. **Why it is the better design:** Scale and story: a whole journey hangs under it, slowest and largest movement in the family. Parts: torso, jaw, eyes, wingL/R, tail1, tail2, cabin, pilots.

**Abyss Angler** (Legendary). Silhouette: a ball-round toy fish with a mouth as wide as the pet; on a short springy rod in front of it dances a tiny striped fish. Face: round friendly eyes high on the head, six blunt round teeth, an embarrassed smile. Colours: bright cobalt blue with coral lips and fins and big mint dots, coral throat with stars inside; the little fish is striped cream and mint. It is NOT a lamp: painted skin, no glow, no dark pet with a light in front of its mouth, nothing swallows anything (one of the clips shows such a creature, ours must never be taken for it). Idle: the little fish dances; the big mouth opens slowly behind it; the fish turns round, taps it on the nose, mouth shuts. Reveal: in full light the pet is a closed blue ball and the little fish says hello alone; then the ball opens, first the teeth, then the smile. **Why it is the better design:** Two pets in one, a joke with a happy ending, and the roundest shape of the family. Parts: torso, jaw, eyes, browL/R, rod, lure, lure_eyes, wingL/R, tail.

## Not to be confused with: Void (Event Horizon Egg)
Both are dark and big. The Abyss is alive, wet, slow and friendly, and its lights go on row by row. Event Horizon is empty, eats its lights and ends in brightness.
