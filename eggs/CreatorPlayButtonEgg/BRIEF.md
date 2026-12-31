# Creator Studio Egg (`Creator`, folder `eggs/CreatorPlayButtonEgg`)

Theme: **LIVE STUDIO** (was YOUTUBER & STREAMER). Name was "Creator PlayButton Egg".
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 7, "The snapshot". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#FFD9C2` | fills the screen between lobby and stage |
| Main | `#FF8A6B` | egg and biggest shapes |
| Accent | `#2FD9C4` | the one thing you should look at |
| Light | `#FFF3EA` | highlights, flash, card |
| Dark | `#3A2140` | shadows, outlines, pupils |

Core light `#FFE9E0` until the rarity light. Main sky, stops (height, colour): [-1, `#7A3B3A`], [-0.05, `#FF8A6B`], [0.2, `#FFB394`], [0.6, `#FFD9C2`], [1, `#FFEBDD`]

## The egg
**Shape.** An egg turned into an old studio camera: a big round lens with six iris blades sits in the front (1.5 wide, slightly low, like one curious eye), a clapperboard is its hat, two film reels are its ears, three short tripod legs carry it (3.7 high with hat).

**Materials.** Dark aubergine enamel body `#3A2140` with a cream stripe, so that it stands out from the coral hall, iris blades dark steel (metal), lens ring chrome, clapper black and white stripes, reels cream, a small tally lamp `glow` on the brow.

**Moving parts** (besides `shell`): `iris` (closed iris as one disc), `clapper`, `reelL`, `reelR`, `legs`, `lamp`. At Pop the closed iris is hidden behind the snapshot, nobody sees blades move on the egg.

**Idle.** The iris narrows and widens like a pupil and follows things that move; reels turn a little when it is nervous; it straightens its tripod legs.

**How it is made to crack:** auto, 12. The tool breaks the shell into zigzag pieces spread by chance, so no text and no beat depends on where a line runs. The iris on the egg is the thing that opens.

**How it cracks**
1. 0.35: the iris closes, a line of light between the blades.
2. 0.7: the enamel splits along the cream stripe, reels spin.
3. 1.0: the iris is forced wide open, light shines out like from a projector.

## Pets
**Family.** All pets of this egg look straight ahead for the first 0.45 s of their entrance and act after it: that is the look for the photo. The whole crew of a channel, one animal per type of show. They are types, not people: no resemblance to any real creator, no logos. Rule: each pet holds or wears one tool of the trade and has a very big mouth or very big eyes.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Reaction Parrot** | PewDieHare | 190 | 1 in 5.3 | x1 | Common | perched bird | `pet_reaction_parrot` |
| **Hype Meerkat** | IShowHop | 170 | 1 in 5.9 | x1 | Common | tall thin upright | `pet_hype_meerkat` |
| **Unboxing Hedgehog** | CaseHop | 155 | 1 in 6.5 | x1 | Common | round body in a cardboard box | `pet_unboxing_hedgehog` |
| **Prank Monkey** | Flamingo Hare | 140 | 1 in 7.1 | x1.05 | Common | long-armed swinger | `pet_prank_monkey` |
| **Doodle Chameleon** | Sketchy Bunny | 125 | 1 in 8 | x1.1 | Common | curled-tail climber on a pencil | `pet_doodle_chameleon` |
| **All-Nighter Panda** | Kai Hopnat | 94 | 1 in 11 | x1.25 | Rare | seated heavy biped | `pet_all_nighter_panda` |
| **Ragequit Rhino** | Jynxzi Hare | 75 | 1 in 13 | x1.5 | Rare | short stocky biped | `pet_ragequit_rhino` |
| **Giveaway Elephant** | MrFeast Bunny | 47 | 1 in 21 | x2 | Rare | show-host elephant | `pet_giveaway_elephant` |
| **Livestream Octopus** | KreekHop | 4 | 1 in 250 | x6 | Legendary | eight-armed one-man studio | `pet_livestream_octopus` |

**Reaction Parrot** (Common). Silhouette: sits on a boom microphone, crest shoots up with every reaction. Face: beak wide open, hands-on-cheeks wings. Colours: coral, cream crest, mint wing tips. Idle: looks at us, looks away, looks back: crest up. Reveal: sits on the microphone and looks at us (0.45 s), gets a fright, tips over backwards, climbs back up. Parts: torso, head, jaw, eyes, crest, wingL/R, prop (mic).

**Hype Meerkat** (Common). Silhouette: stretched neck, cap on backwards, trainers. Face: huge pupils, open grin. Colours: sand, black eye patches, mint cap. Idle: bobs up and down on its toes, looks left, right, left. Reveal: shoots up like a spring, much too high. Parts: torso, head, eyes, hat, armL/R, legL/R.

**Unboxing Hedgehog** (Common). Silhouette: box with open flaps, spines full of paper scraps and tape. Face: curious round eyes just over the edge. Colours: cardboard, brown spines, cream face. Idle: throws a paper ball out, dives in, comes up again. Reveal: a closed box lands, the flaps burst open. Parts: box, flap1-4, head, eyes, armL/R.

**Prank Monkey** (Common). Silhouette: hangs by its tail from a balloon, arms longer than its body. Face: suppressed giggle, puffed cheeks. Colours: chestnut, cream face, mint balloon. Idle: tips the balloon, covers its mouth with both hands. Reveal: hangs from a flat balloon; three puffs blow it up, with each puff the monkey goes up a little and the cheeks get rounder. Parts: torso, head, eyes, armL/R, tail, prop (balloon).

**Doodle Chameleon** (Common). Silhouette: sits on a pencil as long as itself, tail rolled up like a paint brush. Face: each eye looks in a different direction. Colours: teal, changes to coral stripe by stripe. Idle: one eye checks the left, one the right; the brush tail dabs. Reveal: the tail dabs: ten coral `ctx:Block` strokes appear behind it one after another (Stage). Then it changes its first stripe. Parts: torso, head, eyeL, eyeR, tail, legs, prop (pencil).

**All-Nighter Panda** (Rare). Silhouette: sunk into a pile of blankets, headset, steaming mug larger than its head. Face: the dark eye patches are really from lack of sleep; one eye open. Colours: black, white, coral blanket. Idle: falls asleep, head sinks, snaps up, takes a sip. Reveal: blanket pile lands, a paw comes out, then the mug, then the face. **Why it is the better design:** Funny and cosy at once: a layered pile with three moving parts and the best tired face in the game. Parts: torso, head, eyes, armL/R, prop (mug), blanket.

**Ragequit Rhino** (Rare). Silhouette: a game controller is stuck on its horn, headset crooked. Face: steam from the nostrils, trembling lower lip. Colours: blue-grey, coral headset, mint buttons (glow). Idle: breathes in, breathes out, tries to get the controller off, nearly explodes. Reveal: stomps on the spot, floor shakes, turns away offended, turns back. **Why it is the better design:** One prop tells the whole story, and the pet acts through four moods in a loop. Parts: torso, head, jaw, eyes, earL/R, armL/R, legL/R, prop (controller).

**Giveaway Elephant** (Rare). Silhouette: top hat, trunk holds a present, ears are wide curtains. Face: warm show smile, one tooth of gold. Colours: lilac-grey, coral waistcoat, gold tooth. Idle: puts the present down, pushes it towards you, takes a bow. Reveal: the trunk goes up, trumpets, confetti (Stage). **Why it is the better design:** Biggest silhouette with the ears spread; trunk in three segments moves like an arm. Parts: torso, head, eyes, earL/R, trunk1-3, hat, prop (gift).

**Livestream Octopus** (Legendary). Silhouette: each arm runs one device: camera, microphone, ring light, clapper, mixer, phone, mug, spotlight; sits on a director's chair. Face: calm professional smile, headset, eyes follow you. Colours: coral with mint suction cups, white ring light glow. Idle: all eight arms work independently; every few seconds all devices point at the pet itself, lights on. Reveal: in full light. Four lamps on the left go on, four on the right (`PartTint` on two groups), all point at itself. **Why it is the better design:** The whole crew in a single pet, eight separate motions and its own lighting. The lamps are two groups, `lampsL` and `lampsR`. Parts: head, eyes, arm1-8, chair, lampsL, lampsR.

## Not to be confused with: Epic (Storm Volt Egg)
Both are shows with lamps. Storm Volt is dark, on the beat and without comedy. Here the hall is light coral, everything is about being seen, and the hit is a picture that stands still.
