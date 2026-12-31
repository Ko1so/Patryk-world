# Halo Egg (`Divine`, folder `eggs/HaloEgg`)

Theme: **GATES OF DAWN** (was HEAVEN'S GATE).
Rules, sizes and limits that count for every egg: `eggs/BRIEFS.md`, section "House rules". Functions: `EGG_GUIDE.md`, sections 6 and 9. Stage space: ground is y = 0, the viewer stands on -Z, **+X is screen-left**.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 18, "The bell". Colours of further skies: `eggs/briefs.json`.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#FFF4E4` | fills the screen between lobby and stage |
| Main | `#FFD9C9` | pearl, clouds, biggest shapes |
| Accent | `#D98FA8` | rose gold: band, step edges, bells |
| Light | `#FFFFFF` | feathers, first halo, card |
| Dark | `#8A6A9E` | shadows between feathers, cracks |

Core light `#FFF6E8` until the rarity light. Main sky, stops (height, colour): [-1, `#FFE6C7`], [-0.1, `#FFD0C4`], [0.2, `#E9C6F0`], [0.6, `#C3CFFF`], [1, `#F7F3FF`]

Nothing on the set is gold. Gold light exists only in the Legendary show, from its hint on.

## The egg
**Shape.** The only slender egg of the game: pearl, 3.0 high and 1.9 wide. Two wings with real layered feathers lie crossed round it like a cloak and leave only the top and a narrow strip of pearl free. A thin halo hangs tilted over it. It stands on a small cloud. With cloud and halo 3.9 high, wrapped up 2.3 wide. Black shape: a slim drop with feather edges under a ring, on a puff.

**Materials.** Pearl with a painted film from rose to pale blue; feathers white with lavender shadows between the rows; rose-gold band round the waist (metal); halo `glow`, pearl white.

**Moving parts** (besides `shell`): `wingL`, `wingR`, `tipL`, `tipR` (outer feathers, children of the wings), `halo`, `foot` (the cloud). Eight meshes with the band. `foot` makes it stand on 0 when it is carried; in the show `Hidden.foot` is set and the egg floats 0.8 above the ground. `halo` has the profile of `fx_ring_thick`, so its copies match.

**Idle.** Rises and sinks very slowly (3 s), the feather tips lift one after another as if somebody were stroking them, the halo turns with a small wobble.

**How it cracks** (`auto, 12`: the tool's random zigzag)
1. 0.35: a fine pale line, seen in the strip between the wings.
2. 0.7: lines all over the pearl, soft rays come out between the feathers.
3. 1.0: the wings are shut tight (the hush of the show), light comes through every feather, and the pearl is so bright that its cracks look like dark threads.

**How it is made.** It breaks behind the wings while they open: `Shatter` at Pop with `Power` 0.3 and `Life` 0.3. What we see afterwards are 14 `fx_shard` in pearl that float away (`Chunks` with `Gravity` 0, `Drag` 3).

## Pets
**Family.** Those who guard the morning. White, pearl or night-violet bodies, one halo or ray each, feathers in clean rows, very clear noble outlines. Dignified, but each has one small weakness. All entrances happen on the spot; no pet of this egg needs `Stage`.

| Pet | Weight | Odds | Cash | Tier | Body plan | File |
|---|---|---|---|---|---|---|
| **Star Unicorn** | 500 | 1 in 2 | x1 | Common | standing pony | `pet_star_unicorn` |
| **Cherub Lamb** | 300 | 1 in 3.3 | x1.1 | Common | round woolly ball with tiny wings | `pet_cherub_lamb` |
| **Sun Lion** | 130 | 1 in 7.7 | x1.25 | Common | sitting lion cub | `pet_sun_lion` |
| **Nightmare Unicorn** | 50 | 1 in 20 | x1.75 | Rare | rearing horse with bat wings | `pet_nightmare_unicorn` |
| **Archangel Lamb** | 18 | 1 in 56 | x2.5 | Rare | upright knight with four wings | `pet_archangel_lamb` |
| **Eternal Lion** | 2 | 1 in 500 | x6 | Legendary | resting lion across the picture with three turning rings round its head | `pet_eternal_lion` |

**Star Unicorn** (Common). Silhouette: short body on slim legs, long wavy mane in one big swing, spiral horn. Face: long lashes, soft smile. Colours: white, pink-lilac mane, rose-gold hooves and horn. Idle: paws the ground, the mane follows late, the horn tip glints. Reveal: a small light climbs the horn from root to tip, then one toss of the mane. Parts: torso, head, eyes, horn, glint, mane, legFL/FR/BL/BR, tail.

**Cherub Lamb** (Common). Silhouette: wool like whipped cream, wings far too small, the halo hangs over one ear. Face: rosy, sleepy, very sweet. Colours: cream white, rose skin, pale gold halo. Idle: beats its wings with all its might, lifts off by a finger, sinks again. Reveal: bounces twice on its wool; the halo comes after, misses, hangs over the ear. Parts: torso, head, eyes, wingL/R, halo, legs.

**Sun Lion** (Common). Silhouette: mane like a sun with twelve rays, paws too big. Face: open and friendly, crown crooked. Colours: honey, orange mane, cream belly. Idle: cleans one paw; now and then one light wanders round the mane. Reveal: head bowed; one light runs once round the mane, then the face comes up. Parts: torso, head, eyes, mane, glint, crown, armL/R, tail.

**Nightmare Unicorn** (Rare). Silhouette: on its hind legs, wide leather wings, mane of violet curls like smoke, a broken halo on the horn. Face: glowing eyes, and a small daisy behind one ear. Colours: night violet, magenta glow, silver horn. Idle: snorts, one wing beat, checks whether the daisy is still there. Reveal: a closed dark bundle of wings; it rears up out of them and holds the pose. **Why it is the better design:** the black sheep of the family: strongest contrast of the egg, a pose full of force, a tender secret. Parts: torso, head, eyes, horn, mane, wingL/R, legFL/FR, legsBack, tail.

**Archangel Lamb** (Rare). Silhouette: a small lamb in plate armour, four long narrow wings, a long trumpet, a shield with a sun. Face: determined, in a helmet much too large. Colours: white wool, gold armour, sky-blue cloth. Idle: the four wings beat in pairs, trumpet up, trumpet down, the visor falls shut, it pushes it up. Reveal: stands very straight, sets the shield down, the visor falls shut; one paw pushes it up. **Why it is the better design:** from a ball of wool to a hero, with a real pose and still a joke. Parts: torso, head, eyes, visor, wing1L/R, wing2L/R, armL (shield), armR (trumpet), legs.

**Eternal Lion** (Legendary). Black shape: long low lying lion with rings round the head only. Lies across the picture, 5.4 wide, head at screen-left and turned to us, paws crossed. Its mane is three light rings with rays, one inside the other, that turn against each other round the head like a celestial clock. Between its paws sleeps a tiny cub. Face: closed eyes with fine gold lines; when they open, all rings stop. Colours: ivory, sky-blue shadows, rings white-gold `glow`, gold lines on the paws. Idle: it breathes, the rings turn, the cub moves in its sleep and the lion lays a paw over it. Reveal: head low, no rings; three rings fold up round the head at 0.2, 0.5 and 0.8, and in their centre it opens its eyes at 1.2. **Why it is the better design:** total calm as the highest rank: the greatest halo of the game, and it protects something very small. Parts: torso, head, eyes, ring1-3, pawL/R, tail, cub, cloud.

## Not to be confused with: Legendary (Sunburst Gold Egg) and Common (Cloud Egg)
The temple has a sun and a walk; here is neither, nothing is gold before the gold light. Cloud Egg is bed, sneeze, comedy. Here nothing is fast: the only show without shaking and without debris.
