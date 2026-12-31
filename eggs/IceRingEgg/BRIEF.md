# Ice Ring Egg (`Glacial`, folder `eggs/IceRingEgg`)

Theme: **FROZEN RINGS**.
The house rules in `eggs/BRIEFS.md` count for everything here. Sizes are in studs, width x height x depth. The ground is y = 0, the viewer stands on -Z, **+X is screen-left**. Nothing in this brief has been seen in the game yet.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 11, "One perfect slice". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#E9F7F2` | fills the screen between lobby and stage |
| Main | `#BFE6DF` | mint ice: egg, block, track |
| Accent | `#FF7A59` | the one thing you should look at: runners, flag. The only warm colour |
| Light | `#FFFFFF` | the line, snow, card |
| Dark | `#1B3A73` | shadows, inner cracks, pupils |

Core light `#E6FBFF` until the rarity light. Main sky, stops (height, colour): [-1, `#5F7F88`], [-0.15, `#8FB4B6`], [0.08, `#E9F7F2`], [0.3, `#BFE6DF`], [1, `#86A9B3`]

No strong ice blue anywhere on the set: blue belongs to the Rare light.

## The egg
**Shape.** A squat egg of mint ice (3.2 x 3.6 x 2.9). A thick snow cap covers the upper third and really grips the shell; the icicles on its rim are one piece with it. Five crystals grow out of the shell through the cap as a crown. Below, two curved sled runners, at most 2.9 deep: it is built to slide.

**Materials.** Ice as opaque skin with painted inner cracks and a white edge, only the crown is real glass; snow matte; runners coral enamel.

**Parts and meshes (4 of 8).** `shell` (ice as skin, crown as glass), `snowcap`, `runners`.

**Idle.** Glides a hand's width forward and back on its runners without a sound, breath rises from the snow cap.

**How it is made to crack:** `hand, 2`. An own `egg_shards.sculta` with `shard01` (left half), `shard02` (right half) and `core`. One flat cut from front to back through the middle (the plane x = 0), inside a clean ice wall 0.3 thick. The cut runs between the crystals of the crown: two go left, three go right. No zigzag, no splinters.
1. 0.35: one fine white line down the middle, everything else is untouched.
2. 0.7: the seam opens by a hair, white light in it.
3. 1.0: the two halves stand two fingers apart, light in a razor-sharp gap.

At Pop the slice brings every sound back, the halves slide apart and stay on the ice like two bowls. The shards of the system fall through the floor, so the show poses a copy: `ctx:Prop("shards")`, `shard01` and `shard02` glide 3 studs to the sides and tip over slowly; the real pieces vanish in the same frame (`ctx:Shatter(pop, { Life = 0.01 })`).

## Pets
**Family.** Those who live where nobody else wants to live, and find it cosy. Compact warm bodies against ice; each has one coral-red knitted or enamel detail. No pet of this egg uses `Stage`. All entrances happen on the spot and take 1.5 s.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Frost Penguin** | - | 500 | 1 in 2 | x1 | Common | penguin sliding on its belly, seen from the side | `pet_frost_penguin` |
| **Ice Seal** | - | 300 | 1 in 3.3 | x1.1 | Common | round seal pup balancing | `pet_ice_seal` |
| **Snow Yeti** | - | 130 | 1 in 7.7 | x1.25 | Common | ball of fur with arms | `pet_snow_yeti` |
| **Emperor Penguin** | - | 50 | 1 in 20 | x1.75 | Rare | very tall upright penguin with cloak | `pet_emperor_penguin` |
| **Aurora Seal** | - | 18 | 1 in 56 | x2.5 | Rare | flying ribbon-bodied seal | `pet_aurora_seal` |
| **Abominable Yeti** | - | 2 | 1 in 500 | x6 | Legendary | knuckle-walking mountain | `pet_abominable_yeti` |

**Frost Penguin** (Common). Silhouette: a torpedo across the picture, head at screen-left and lifted, turned to us; one flipper up, both feet in the air, goggles on the forehead. Face: thrilled eyes, beak open. Colours: navy, white belly, orange beak, coral scarf. Idle: paddles with its feet, rocks on its belly, the scarf follows late. Reveal: slides one stud too far on its belly and paddles back. Parts: torso, head, eyes, jaw, wingL/R, legL/R, scarf.

**Ice Seal** (Common). Silhouette: almost a ball, small flippers, a snowball on its nose. Face: very large wet eyes, whisker dots. Colours: silver grey, white muzzle, icy freckles, coral knitted collar. Idle: balances, the ball rolls to its brow and back to the nose. Reveal: a closed ball on the spot, unrolls and catches the snowball. Parts: torso, head, eyes, wingL/R, tail, scarf (collar), prop (ball).

**Snow Yeti** (Common). Silhouette: a snowball with long arms to the ground, tiny feet and two small horns. Face: blue face, one fang, shy smile. Colours: white fur in big soft tufts, sky blue face and hands, coral mitten strings. Idle: hugs itself, shakes snow off. Reveal: a flat snow pile with two horns (`PartScale.torso`, a third of its height). Two hands come out, take the horns and pull the rest up; the face comes last. No eyes in the snow. Parts: torso, eyes, hornL/R, armL/R, legL/R.

**Emperor Penguin** (Rare). Silhouette: narrow and high like a tower, a floor-length cloak of ice feathers, crystal crown, a chick on its feet. Face: stern, half-lowered lids; the chick beams. Colours: midnight, dull gold neck patch, violet cloak with a coral seam, glass crown. Idle: stands. The chick looks out left, looks out right; one wing pushes it back in. Reveal: cloak closed, then a slow opening; the chick waves. **Worth the odds:** a real ruler with posture, and a second small character. Parts: torso, head, eyes, crown, wingL/R (cloak), chick, legL/R.

**Aurora Seal** (Rare). Silhouette: a long body in five segments floats across the picture in an S, fins like hanging curtains of light, a ring of light round its middle. Face: dreamy, half-closed eyes, long lashes. Colours: deep teal, fins from green to violet with glow edges, star dots, one coral bead on the tail. Idle: swims on the spot, the wave runs from head to tail, the curtains follow. Reveal: one loop on the spot through its own ring (the ring stands still, the body turns). **Worth the odds:** weightless, the most beautiful movement of the family. Parts: torso, head, eyes, seg2-4, tail, finL/R, ring.

**Abominable Yeti** (Legendary). Silhouette: a mountain range standing on two fists: three snow peaks as shoulders, a small fir wood, a hut with a lit window, a cable car as big as a fingernail. Face: ancient and gentle, pale eyes under heavy brows, icicle beard. Colours: glacier blue skin, snow fur, dark rock, one coral window. Idle: breathes: the peaks rise and fall, small avalanches slide off its shoulders, the cable car goes up and down. Reveal: the mountains grow out of the floor, it lifts itself onto its fists (0.6), last the face turns to us. **Worth the odds:** you only see after a second that the landscape is alive. Parts: torso, peak, head, jaw, eyes, browL/R, armL/R, legL/R, prop (cable car).

## Not to be confused with: Festive (North Pole Egg)
That one is a warm room, wrapping paper and a wooden jaw. Here is no room, hardly any colour, no force: speed, then no sound at all, then one line.
