# Storm Volt Egg (`Epic`, folder `eggs/StormVoltEgg`)

Theme: **THUNDER STAGE** (was CYBER & GAMER).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 4, "The clap". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#16343A` | fills the screen between lobby and stage |
| Main | `#7434F2` | egg and biggest shapes |
| Accent | `#DFFF4F` | the one thing you should look at |
| Light | `#E9E2FF` | highlights, flash, card |
| Dark | `#120D2B` | shadows, outlines, pupils |

Core light `#B9A4FF` until the rarity light. Main sky, stops (height, colour): [-1, `#0E1F24`], [-0.1, `#16343A`], [0.12, `#8FB8A0`], [0.5, `#3C6460`], [1, `#16343A`]

## The egg
**Shape.** A tall capsule (3.6 high, 2.3 wide) in three parts: domed steel cap, a waist of five stacked copper coils that get narrower towards the middle, heavy base cup with three bolt feet. A ball electrode sits on top like a small head. Between the coils you see violet light.

**Materials.** Caps in dark violet enamel with volt-lime `#DFFF4F` warning chevrons, coils copper (metal), electrode chrome, light slits `glow` violet.

**Moving parts** (besides `shell`): `capTop`, `capBottom`, `coilA` (coils 1, 3, 5) and `coilB` (coils 2, 4), which turn against each other, `ball`.

**Idle.** The coils turn against each other in slow steps, a spark hops from ball to cap every second, the whole capsule hums 0.02 studs left and right.

**How it is made to crack:** auto, 10. The tool breaks the shell into zigzag pieces spread by chance, so no text and no beat depends on where a line runs. The coils and caps are own parts and do the readable movement.

**How it cracks**
1. 0.35: the lowest coil slides out of line, light in the gap.
2. 0.7: coils 2 to 4 follow, each a quarter turn wrong, the enamel splits along the chevrons.
3. 1.0: the caps are pushed apart and held only by arcs.

## Pets
**Family.** The night shift: animals that run on electricity and never sleep. Rule: every pet has one real gadget with a battery light, dark body, one bright signal colour. Phonk mood, cool not cute-loud.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Volt Hare** | - | 350 | 1 in 2.9 | x1 | Common | leaping hare seen from the side | `pet_volt_hare` |
| **Cyber Raccoon** | Cyber Cottontail | 270 | 1 in 3.7 | x1.05 | Common | biped with striped tail | `pet_cyber_raccoon` |
| **Thunder Bison** | Thunder Bunny | 190 | 1 in 5.3 | x1.1 | Common | heavy-shouldered quadruped | `pet_thunder_bison` |
| **Shuriken Bat** | Ninja Shadow Hare | 120 | 1 in 8.3 | x1.2 | Common | hanging winged biped | `pet_shuriken_bat` |
| **RGB Gamer Sloth** | RGB Gamer Bunny | 65 | 1 in 15 | x1.9 | Rare | sloth lying in a gaming chair | `pet_rgb_gamer_sloth` |
| **DJ Phonk Rabbit** | - | 5 | 1 in 200 | x6 | Legendary | DJ behind a floating deck | `pet_dj_phonk_rabbit` |

**Volt Hare** (Common). Silhouette: seen from the side in a long low leap, head turned to us, ears are two swept-back lightning bolts. Face: focused eyes, clenched grin. Colours: indigo, volt-lime ear bolts and paws. Idle: runs on the spot in short bursts, sparks at the feet. Reveal: a zigzag of three positions, each within 1 stud of Home, then the leap pose. Parts: torso, head, eyes, earL/R, legs front/back, tail.

**Cyber Raccoon** (Common). Silhouette: ringed tail with five light bands, visor instead of the face mask. Face: visor eyes that change shape (two blinks). Colours: graphite, cyan visor glow, white cheeks. Idle: tail bands light up one after another like a loading bar. Reveal: peeks out from behind its own tail, swings the tail aside; one glow band runs up it. Parts: torso, head, eyes, tail, armL/R, legL/R.

**Thunder Bison** (Common). Silhouette: storm cloud as mane and hump, small legs, coil horns. Face: calm heavy lids, steam from the nose. Colours: slate blue cloud, violet body, copper horns. Idle: a tiny bolt jumps from horn to horn, then it blinks at the thunder. Reveal: drops, the floor shakes, cloud mane arrives half a second later. Parts: torso, head, eyes, hornL/R, prop (mane), legs.

**Shuriken Bat** (Common). Silhouette: wings folded as a cloak, hangs upside-down from a hovering four-point star. Face: only the eyes are visible between cloak and headband. Colours: black-violet, volt-lime headband, steel star. Idle: star turns slowly, bat turns with it, always upside-down. Reveal: closed wings spin like a throwing star, stop dead, open. Parts: torso, head, eyes, wingL/R, prop (star).

**RGB Gamer Sloth** (Rare). Silhouette: tilted chair, one long arm hangs to the floor, headset, claws are light-up keys. Face: one eye open, relaxed smile. Colours: warm grey, chair black, key lights cyan, lime, orange. Idle: presses one key every two seconds, very slowly, the chair light changes. Reveal: the chair turns round to us on the spot; he lifts one claw. **Why it is the better design:** Whole piece of furniture with lights; the slowest pet in the fastest egg. Parts: torso, head, eyes, armL/R, chair, prop (keys).

**DJ Phonk Rabbit** (Legendary). Silhouette: curved mixing desk on a storm cloud, two records circle it like moons, tall ears clamped in giant headphones. Face: sunglasses pushed down, one raised eyebrow, half smile. Colours: black fur, violet gloss, volt-lime record labels, cyan needles. Idle: one hand on the record, ear and head nod on the beat, small bolts jump from the needles. Reveal: arrives with its back to us, drops the needle, turns round on the beat. **Why it is the better design:** It is the storm's conductor: desk, orbiting records and light all move to one rhythm. Parts: torso, head, eyes, earL/R, armL/R, desk, record1/2.

## Not to be confused with: Neon (Arcade Egg)
Both are electric. Storm Volt is weather and drums: hands of cloud, hard cuts, one blackout, one clap. Arcade is a game: flat, blocky, hopping, with tokens and three clicks.
