# North Pole Egg (`Festive`, folder `eggs/NorthPoleEgg`)

Theme: **CHRISTMAS NIGHT** (was CHRISTMAS).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 3, "The Nutcracker". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#7A1326` | fills the screen between lobby and stage |
| Main | `#D9263B` | egg and biggest shapes |
| Accent | `#1F7A4D` | the one thing you should look at |
| Light | `#FFF4DF` | highlights, flash, card |
| Dark | `#2A1420` | shadows, outlines, pupils |

Core light `#FF7F6B` until the rarity light. Main sky, stops (height, colour): [-1, `#2E1A14`], [-0.1, `#6B3A22`], [0.2, `#8A5230`], [0.6, `#4A2A1E`], [1, `#2A1A16`]

## The egg
**Shape.** A Christmas bauble that is also a present: perfectly round body (2.9), gold cap with a hanger loop on top, quilted wrapping paper with stitched diamonds. A wide cream ribbon crosses it and ends in a bow wider than the egg's shoulders (3.4). A blank gift tag swings on the side.

**Materials.** Wrapping matte red with pine-green diamonds, ribbon cream satin (two tones), cap and loop dull brass (metal), no bright gold before the rarity light.

**Moving parts** (besides `shell`): `bowL`, `bowR`, `ribbon` (both ends), `tag`.

**Idle.** The tag swings, the bow loops flap once like ears when a floorboard creaks. The parcel shuffles a finger's width towards the character, stops, pretends nothing happened.

**How it is made to crack:** auto, 12. The tool breaks the shell into zigzag pieces spread by chance, so no text and no beat depends on where a line runs. The three stages below are ribbon, seams and lid; these are parts of their own.

**How it cracks**
1. 0.35: the ribbon ends unwind, a slit of ember light under the ribbon.
2. 0.7: the quilt seams split diamond by diamond.
3. 1.0: the lid lifts and drops, lifts and drops, held only by the bow. In the show the Nutcracker bites the bow, not the shell: the lid springs up at Pop.

## Pets
**Family.** Things that belong to Christmas night, each alive and up past bedtime. Rule: knitted, baked, carved or wrapped surfaces, warm light somewhere on every pet, red-green-cream only plus one own colour.

| Pet | Was | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|---|
| **Snowball Bunny** | Frosty Snow Bunny | 205 | 1 in 4.9 | x1 | Common | three stacked snowballs | `pet_snowball_bunny` |
| **Gingerbread Hopper** | - | 180 | 1 in 5.6 | x1 | Common | flat cookie figure | `pet_gingerbread_hopper` |
| **Jingle Mouse** | Jingle Bell Cottontail | 155 | 1 in 6.5 | x1 | Common | bell with feet | `pet_jingle_mouse` |
| **Workshop Squirrel** | Elf Helper Bunny | 135 | 1 in 7.4 | x1 | Common | biped with giant tail | `pet_workshop_squirrel` |
| **Grumpy Fir** | Grinchy Hare | 120 | 1 in 8.3 | x1.1 | Common | cone tree | `pet_grumpy_fir` |
| **Candy Cane Flamingo** | Candy Cane Rabbit | 90 | 1 in 11 | x1.3 | Rare | long-necked wader | `pet_candy_cane_flamingo` |
| **Lantern Reindeer** | Rudolph Hare | 68 | 1 in 15 | x1.5 | Rare | antlered quadruped | `pet_lantern_reindeer` |
| **Choo Choo Cub** | Polar Express Bunny | 41 | 1 in 24 | x1.9 | Rare | polar bear cub as a toy train | `pet_choo_choo_cub` |
| **Santa Patrik** | - | 6 | 1 in 167 | x6 | Legendary | rigid upright hare on a gift sack | `pet_santa_patrik` |

**Snowball Bunny** (Common). Silhouette: snowman stack with two twig ears and a small scarf. Face: coal eyes, carrot nose, crooked grin. Colours: snow white, red scarf, twig brown. Idle: top ball slides, ears hold it. Reveal: falls apart into three balls and stacks itself up again. Parts: torso, belly, head, eyes, earL/R, prop (scarf).

**Gingerbread Hopper** (Common). Silhouette: gingerbread figure, one bite missing from the hat. Face: icing eyes and smile, gumdrop buttons. Colours: gingerbread brown, white icing, three candy colours. Idle: hops flat-footed from side to side, crumbs. Reveal: lands edge-on, wobbles like a coin, falls flat, stands up. Parts: torso, head, eyes, armL/R, legL/R.

**Jingle Mouse** (Common). Silhouette: a gold sleigh bell; two round ears on top, the clapper is the feet. Face: tiny pointed snout, whiskers. Colours: polished gold metal, red bow, pink ears. Idle: swings and rings with each swing. Reveal: swings on the spot like a bell, left, right, left, stops upright, last ring. Parts: torso, eyes, earL/R, legs (clapper), tail.

**Workshop Squirrel** (Common). Silhouette: bushy tail taller than itself, long green pointed hat, small hammer. Face: busy eyes, pencil behind the ear, two teeth. Colours: russet, cream belly, green hat, red boots. Idle: taps the hammer, checks the result, nods. Reveal: turns once on its tail, the hammer flips and is caught. Parts: torso, head, eyes, tail, hat, armL/R, legL/R.

**Grumpy Fir** (Common). Silhouette: a small fir with stubby feet, tangled light chain it did not ask for. Face: heavy eyebrows, pout. Colours: pine green, snow edges, three warm bulbs. Idle: blows a snow lump off its brow. Reveal: the lights go on, it switches them off, they go on again. Parts: torso, eyes, browL/R, armL/R, prop (star).

**Candy Cane Flamingo** (Rare). Silhouette: the S-neck and the single standing leg are candy canes. Face: long lashes, dignified. Colours: white and red stripes, pink feathers. Idle: changes legs very elegantly. Reveal: unfolds its neck upwards, up and up. **Why it is the better design:** Tallest line in the family, reads at thumbnail size. Parts: torso, neck, head, eyes, wingL/R, legL/R.

**Lantern Reindeer** (Rare). Silhouette: wide antlers with four hanging lanterns. Face: gentle eyes, brown nose with snow on it. Colours: chestnut, cream chest, lantern amber (glow). Idle: lanterns swing one after another, light follows. Reveal: stamps once; the lanterns light up in order along the antlers (`PartTint`). **Why it is the better design:** Carries its own light and moves in four layers. Parts: torso, head, eyes, hornL/R, prop1-4, legs.

**Choo Choo Cub** (Rare). Silhouette: steam engine body on six wheels, bear head as the cab, chimney hat. Face: excited open mouth, rosy nose. Colours: cream fur, red boiler, brass (metal), black wheels. Idle: wheels turn, chimney puffs a ring. Reveal: the wheels spin on the spot, it leans forward, brakes, one puff of steam (Stage). **Why it is the better design:** Only pet on wheels; every part turns or puffs. Parts: torso, head, eyes, armL/R, wheel1-3, hat.

**Santa Patrik** (Legendary). Silhouette: tall dark-tipped ears through a red hat, coat to the floor, stands on a bulging sack with a kapustochka on top. Face: flat mouth, wide dark eyes, thousand-yard stare. Never smiles. Colours: hare brown, deep red coat, cream trim, gold buckle. Idle: nothing. One ear flick every 5 s. Around him snow falls upwards and presents hop out of the sack and back in. Reveal: only the closed sack. A small present on a ribbon pops out and pulls him up by the ears, stiff as a board. The sack closes under his feet. One blink. **Why it is the better design:** The only calm thing in a room full of magic; coat, sack and orbiting presents make him the biggest shape. Parts: torso, head, eyes, earL/R, hat, prop (sack), gift1-3.

## Not to be confused with: Glacial (Ice Ring Egg)
Both are winter. This one is indoors, brown and red, warm, about paper, wood and a bite. Ice Ring is outdoors, pale, about speed, silence and one clean slice.
