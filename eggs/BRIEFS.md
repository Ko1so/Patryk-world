# All hatch briefs at a glance

19 eggs, 124 egg pets, 4 secret pets, 9 exclusive pets. These are design plans: all times are targets until a show has been seen in motion.

| Where | What stands there |
|---|---|
| `eggs/WORLD_SHOWS.md` | The law of the shows: grammar, honest excitement, limits, comfort |
| `eggs/SHOWS.md` | Every show, beat by beat, one section per egg, for the vault and for each secret pet |
| `eggs/<Folder>/BRIEF.md` | Colours, egg model, cracks and pets of one egg |
| `eggs/briefs.json` | The same facts as data for tools. Names, files, colours and times are taken from there word for word |
| this file | House rules, comparison of all eggs, names, odds, renames |

If two of them disagree about a show, `WORLD_SHOWS.md` wins, then `SHOWS.md`.

- `python eggs/check_briefs.py` compares all of them.
- `python eggs/check_briefs.py --packs` also compares the `pack.json` of every egg that has one.

## House rules

They count for every brief in this folder. A brief only says what is different.

**Space and size**
- Stage space: the ground under the egg is (0, 0, 0), everything faces -Z, the viewer stands on -Z, so **+X is screen-left**. All "left" and "right" are screen directions.
- Every show begins on the plaza where the player stands. The egg is already there: it does not fly in, and nobody is taken to a small set on a table.
- Egg model: at most 3.6 wide, 3.9 tall and 3.0 deep with all ornaments, lowest point on the ground. Players carry the same model and it stands in the incubator, so nothing may stick out further. Wider things (wings, rays, rings) start folded or belong to the show.
- Pets are 4.2 studs tall on the stage, HUGE and secret pets 1.22 times that. A pet is at most 1.2 times as deep as it is high: long animals stand across the picture (head at screen-left, face turned to us) or in an S-curve.
- Upright phone first: everything that a beat is about stays within 3 studs left and right of the middle line. Things further out are atmosphere, giants are read by their middle.
- Lens between 26 and 50 degrees (only the flat picture of the Arcade Egg uses less). A wide or close effect comes from moving the camera, because an upright phone cuts wide lenses.

**Budget**
- Triangles and meshes: pet 4,600 and 16, egg 3,600 and 8, all shards together 9,500 and 40, sky dome 8,000 and 12, a set piece that stands in numbers 1,500 and 3, a single prop 3,200 and 8, the giant 9,000 and 14.
- In view at quality 3: 120,000 triangles, 150 meshes, 90 flying pieces. At quality 1 (weak phone): 45,000, 110 and 35. Every section of `SHOWS.md` says what goes first and how many meshes are in view at the fullest moment (estimates).
- One moving part in one material kind (skin, glow, glass, metal) is one mesh. A second kind on the same part costs a second mesh. So: small lights, eye shines and rims are painted into the skin; real `glow` only where the light itself is the idea.
- A light that runs over a pet (tail bands, mane, dial, kernels) is one small glow part that travels, not ten lamps.
- The parts line of a pet is the plan with the most parts. Join parts when the mesh limit gets tight, but keep the ones named in Idle.
- One giant and at most six props per egg, the ones only the Secret needs included. Everything else is the kit `w_`, a shared `fx_` model, a `ctx:Block` or a tinted, scaled copy.
- At most two lights, the egg's own core light included.
- Rigid parts only: no skinning, no cloth. Bending is done with two to four segments.

**The egg**
- The part `shell` disappears and becomes the shards at the first crack. Ornaments that must survive the crack belong in other parts; `Shatter` hides them too unless `KeepBody` is set.
- Three crack stages at 0.35, 0.7 and 1.0. The egg must look different at each one, not only more broken.
- Cracks are made in one of two ways, and the brief says which. **Auto**: the tool breaks the egg into 8 to 14 pieces with zigzag edges, spread by chance; no text may promise where a line runs. **Hand**: an own `egg_shards.sculta` with the parts `shard01`, `shard02` and so on, and `core`; clean lines, slices and halves are possible.

**Honest excitement**
- The veil opens until 0.30 s. Every show begins the same way: 0.00 something calm moves, 0.28 the wrong thing, 0.65 the reaction, 0.90 the takeover. Nothing that matters happens before 0.25 s.
- The opening is the same in all tiers, down to the camera. Nobody can know the result from the first frame.
- `ctx:TierHint()` comes exactly once per show, also in Common (white). It is the first real colour of rarity. Before it every lamp, spark and hit is white or in the colours of the world; after it tier light uses `ctx.TierColor`, never a fixed blue, gold or pink.
- A show that goes higher repeats the beats of the lower one WITHOUT its rarity light. A Secret looks like a Legendary until the world breaks open once more.
- The counter climbs from 1 to the true odds and stops exactly there. Nothing slows down in front of a better value, nothing says "nearly", no next egg is luckier. No offer, price or countdown in or after a show. Pets without a roll have no counter.
- The world may not look like a rarity light (blue `#46BEFF`, gold `#FFC42C`, pink `#FF4ED6`): main, accent, cover and every colour of the main sky keep a distance of at least 20 (CIE Lab). The checker tests it. Yellow and gold things on the set are painted dull until the gold light has come.
- Rising notes belong to `TierHint` and to the shared counter. Steps, lamps, drops and blows repeat the same note or get rougher, longer or lower. Smooth glides (a creaking stalk, a stretched skin) are fine.
- HUGE pets of any weight get the Legendary show of their egg.

**Times**

Pop = the shell opens. Card = colour, name and rarity. Settle = the pet is at rest, end of the animation.

| | Common | Rare | Legendary | Secret |
|---|---|---|---|---|
| Settle, seconds | 2 to 2.8 | 4 to 5.4 | 7 to 9 | 11 to 14 |
| Pop to Card, seconds | 0.5 to 0.7 | 0.9 to 1.3 | 1.6 to 2.2 | 2.4 to 3.2 |

**Hush and hit**
- Every show has a hush: the last moment before the Pop in which nothing moves. Each egg has its own (table "The turning points"), and none is explained.
- The hit is one thing, and no two eggs have the same. One flash of at most 0.5 there, or none. A tiny sound as the biggest hit belongs to Void, Brainrot and the Kapustochka Emperor only.
- One small joke may follow a Legendary, once, from Card + 1.2 to Card + 3.0 s and after Settle. A tap ends it.
- The character has no face, hair or cloth that moves, and there is only one of him: no copy, no mirror.
- The picture never turns fast: the set may spin, the camera does not. The camera rolls at most 15 degrees.

**From the pop to the pet**
- Pop to Card is shared: black shape, true odds, eyes. A show sets place, camera and mood and brings the pet to Home as one stiff piece (`ctx.Arrival`, table "How the pet gets to its place").
- Everything with limbs, face, props or acting belongs to the pet's `Reveal` in `pets.luau`. It starts **at the colour (Card) from Rare up, and at the pop in Common**. Seconds in an entrance count from there.
- An entrance happens on the spot: `Add` moves the pet at most 1.5 studs away from Home. No walking in, no lap round the picture. In Common a pet can be recognised as a whole 0.7 s after the pop; what comes later is a flourish.
- `Stage` (props, light, darkness, particles, sound for one pet) only works for the best pet of a hatch. `Reveal` must look right without it.
- Only two pets may take the light away for a moment: Secret Phonk Sovereign and Secret Void Bunny, until the Card.
- **The Secret show** opens a hidden world, exactly one per egg. When the best pet is one of the four secret ones, the egg's show ends in its hush with the closed egg there; the Pop is the entrance of that pet, it opens the shell, and sections 21 to 24 of `SHOWS.md` lead until Settle. Only the Arcade has a dark hidden world. What the pets find in each world: table "Room for the four secret pets" at the end of `SHOWS.md`.

**Comfort**
- At most two soft flashes per show, at least 1 s apart, strength up to 0.55, fade at least 0.3 s. Blinking parts change at most twice a second. The sky changes over 0.4 s or more. Never a strong red over the whole picture.
- Everything can be skipped at any time. A skip lands on the finished picture with the card.
- With reduced motion: no roll, no shake, no camera flights; the camera stands at its last position, the ground does not break, skies fade.

**Look**
- No text, digits or logos on 3D models. Player-facing text is on the card only.
- No real persons, no brands, no existing characters, nothing copied from the clips. Everything here is our own.
- Every pet must be recognisable as a black shape at 64 pixels, and no body plan is used twice in the whole game.
- Patrik rule: lean wild hare, tall upright ears with dark tips, stiff arms, wide dark eyes straight ahead (thousand-yard stare, at most a slow blink), flat mouth. He never smiles, never waves, never hurries. Everything exciting happens around him. See `docs/PATRYK_STUDY.md`.
- Base pet names must not start with HUGE, Huge, Cosmic, Dark Matter, Prismatic, Rainbow, Diamond, Golden, Silver or Secret: the game puts those words in front itself. The four secret and two "Huge" exclusive pets are the known exceptions.

## Comparison

No two eggs share a journey, an entrance, a signature moment, a camera idea, a rarity hint, a hush, an outline or a main colour. The checker compares the texts and the colours; whether two ideas feel alike was judged by reading. Sky, ground, giants, ways out and colours of the shows are compared in `eggs/SHOWS.md`.

### Story and movement

| Egg | Journey | Entrance | Main motion | Signature moment | Camera journey |
|---|---|---|---|---|---|
| **Cloud Egg** (Common) | Waking up | Stands asleep on the plaza, the feather comes to it | Breathing in | The sneeze | Floats after a feather |
| **Emerald Sky Egg** (Rare) | Growing | Lies on the plaza like a dropped bulb, the sprout comes to it | Shooting upwards | The Bloom | A lift beside the plant |
| **North Pole Egg** (Festive) | A delivery that unwraps itself | Stands on the plaza as a parcel, its ribbon end hangs out of the sky | Tearing off and unwrapping | The Nutcracker | A toy looking up from the floorboards |
| **Storm Volt Egg** (Epic) | Charging up | Hums on the plaza, a tiny cloud comes to rain on it | Loading in beats | The clap | One hard cut per drum beat |
| **Sigma Brainrot Egg** (Brainrot) | Being mixed | Stands on the plaza in its sneakers and taps its foot | Turning like a cake plate, stopping dead | The duck | Stands still while the kitchen turns |
| **Sunburst Gold Egg** (Legendary) | The light finds its way | Stands on the plaza, its shadow leaves without it | Light wandering forward, then a fan | The sun is brought | One long walk behind the character |
| **Creator Studio Egg** (Creator) | Countdown to going live | Stands on its tripod on the plaza and looks at the character | Pulling aside, swinging lights | The snapshot | Counter-shot through the giant lens, ends nose to nose |
| **Prismatic Mythic Egg** (Mythic) | Splitting and merging | Stands in the sun of the plaza, a glass scale falls beside it | Mirrored turning | Six become one | Straight up until the ring fits the picture |
| **Multiverse Cosmic Egg** (Cosmic) | Travelling through worlds | Stands on the plaza beside a floor plate with a door handle | Falling, then flying forward through rings | The fall through the door | Falls with the character until down is forward |
| **Sugar Comet Egg** (Stellar) | A crash landing | Stands on the plaza and rocks like a runner before the start | Racing and splashing | Tap, tap, crown | Stands on the ground and pans after the runner |
| **Ice Ring Egg** (Glacial) | A race that ends in stillness | Stands on its runners on the warm stone and drips | Sliding | One perfect slice | Bobsled low over the ice, then from high above |
| **Toxic Ooze Egg** (Toxic) | Pressure building up | Stands on the plaza and burps, the sky begins to drip | Swelling | The cork | Is pushed back by the bubble |
| **Arcade Egg** (Neon) | A video game level | Stands on the plaza and blinks, one pixel of the sky is missing | Hopping in steps | Three clicks | Flat side view that swings into depth |
| **Dragon Forge Egg** (Infernal) | Being forged | Stands in its anvil foot on the plaza, the blows come from below | Hammering | The last blow | One step closer with every blow |
| **Kraken Pearl Egg** (Abyssal) | Going down and being watched | Stands dry on the plaza, the sea comes to it | Sinking and drifting | The pearl lights up | One endless glide backwards |
| **Time Rift Egg** (Chrono) | Time running backwards | Hangs in the air in twelve pieces when the show begins | Rewinding, then ticking | The same explosion twice | Swings against the pendulum |
| **Event Horizon Egg** (Void) | Everything falls inwards | Stands on the plaza and eats a leaf | Being pulled in | Plop | Vertigo: back and wider while the egg keeps its size |
| **Halo Egg** (Divine) | Being lifted up | Sleeps on its small cloud on the plaza and rises with the character | Floating and unfolding | The bell | Low from the side, lifted like a held breath |
| **Golden Patrik Egg** (Patrik) | Waiting | Sits on the plaza beside a floor lamp | Not moving at all | The blink | One locked shot |

### Look and family

| Egg | Theme | Main | Accent | Light | Dark | Core light | Egg outline | Pet family |
|---|---|---|---|---|---|---|---|---|
| **Common** | BEDTIME CLOUDS | `#B9D2FF` | `#FFB7C9` | `#FFFDF4` | `#4A6FA8` | `#FFF1CF` | Fat sleeping cloud bun with a drooping nightcap | Everything you find between your pillow and your breakfast, alive |
| **Rare** | PICNIC GARDEN | `#2FBF71` | `#FF8A5C` | `#FFF9DC` | `#14563F` | `#C8FF7A` | Cut emerald bulb in four husk leaves with a two-leaf sprout | Half plant, half snack |
| **Festive** | CHRISTMAS NIGHT | `#D9263B` | `#1F7A4D` | `#FFF4DF` | `#2A1420` | `#FF7F6B` | Wrapped bauble with a huge ribbon bow | Things that belong to Christmas night, each alive and up past bedtime |
| **Epic** | THUNDER STAGE | `#7434F2` | `#DFFF4F` | `#E9E2FF` | `#120D2B` | `#B9A4FF` | Stacked-coil capsule with copper rings between two metal caps | The night shift |
| **Brainrot** | NONSENSE KITCHEN | `#17B8A6` | `#FF6B4A` | `#FFFBE8` | `#2B2140` | `#F4FFD0` | Patched-together egg on two sneaker legs with googly eyes | Two things that never belonged together, glued into one animal that finds this completely normal |
| **Legendary** | SUN TEMPLE | `#B5622B` | `#1E5FBF` | `#FFF1CC` | `#5A2A12` | `#FF8F7D` | Gold egg in a wide three-row pharaoh collar before a folded fan of sun blades | The treasure keepers |
| **Creator** | LIVE STUDIO | `#FF8A6B` | `#2FD9C4` | `#FFF3EA` | `#3A2140` | `#FFE9E0` | Camera egg on a tripod with an iris lens and a clapperboard hat | The whole crew of a channel, one animal per type of show |
| **Mythic** | CRYSTAL MYTHS | `#B9A2FF` | `#45E0E8` | `#FFFFFF` | `#4B1E6B` | `#F4F0FF` | Faceted crystal whose pieces float around a bright core | Old myths cut from crystal, with perfectly straight faces |
| **Cosmic** | DOORS OF THE MULTIVERSE | `#3B4BE0` | `#FFB08A` | `#E6F7FF` | `#0D0E33` | `#8CFFE6` | Glass orb with a small galaxy inside three gyroscope rings with planets like knobs | The court of the multiverse |
| **Stellar** | CANDY COMETS | `#FFA3CB` | `#5FE0D0` | `#FFF6E6` | `#7A2E6E` | `#FFD9C7` | Soft-serve swirl egg with a sugar-crystal comet tail | The dessert table after midnight |
| **Glacial** | FROZEN RINGS | `#BFE6DF` | `#FF7A59` | `#FFFFFF` | `#1B3A73` | `#E6FBFF` | Ice block egg on sled runners with an icicle crown | Those who live where nobody else wants to live, and find it cosy |
| **Toxic** | SLIME LAB | `#86D92B` | `#8E4DE0` | `#F6FFD9` | `#2A2340` | `#B6FF3C` | Barrel egg with a valve wheel and running slime cap | Experiments that turned out nicer than planned |
| **Neon** | ARCADE STATION | `#8E8AA8` | `#23E6F2` | `#F2FBFF` | `#080616` | `#7DFF6A` | Voxel egg with a screen face, joystick and coin slot | Characters from games that never existed |
| **Infernal** | DRAGON FORGE | `#4B3A3C` | `#FF6A2A` | `#FFE9C9` | `#1E1216` | `#FF6A2A` | Dragon-scale egg with ram horns, chained and rooted in an anvil foot | Made here |
| **Abyssal** | DEEP SPACE OCEAN | `#173F7F` | `#FF8FA3` | `#DFFBF4` | `#071633` | `#7CFFD8` | Giant clam holding a pearl, wrapped in curled kraken arms | The deep, but friendly |
| **Chrono** | CLOCKWORK RIFT | `#1F7A80` | `#C08E55` | `#FFF0D2` | `#1B1440` | `#8CF0B8` | Pocket-watch egg with a dial, gear collar and hanger ring | Things that measure time, as animals |
| **Void** | BLACK HOLE | `#2A1248` | `#FF8A2E` | `#EADCFF` | `#05020A` | `#9B5CFF` | Black egg-shaped hole inside an upright light ring and a tilted disc | What lives where light cannot escape |
| **Divine** | GATES OF DAWN | `#FFD9C9` | `#D98FA8` | `#FFFFFF` | `#8A6A9E` | `#FFF6E8` | Slender pearl egg wrapped in two feathered wings under a halo, on a small cloud | Those who guard the morning |
| **Patrik** | PLANET PATRIK | `#7FB845` | `#A63D4A` | `#FFF2D0` | `#3A2016` | `#A8F06A` | Golden egg with two dark-tipped hare ears and a bored face | The house of Patrik |

### The rarity hint

What carries the rarity light. It comes once per show, shortly before the hush. Common is white.

| Egg | The hint |
|---|---|
| **Common** | Where the light sits: lamp, hills, between the brows, round the moon |
| **Rare** | How high we are when the light comes from above |
| **Festive** | How far the lights climb up the tree and how tall the nutcracker is |
| **Epic** | How many lightning rods are loaded |
| **Brainrot** | How much of the tile joints lights up behind the duck |
| **Legendary** | How many rows of the collar burn |
| **Creator** | How many lamps of the studio burn |
| **Mythic** | How far the light runs: ghosts, facets, once round the serpent |
| **Cosmic** | How many rings the light runs round |
| **Stellar** | How high the light climbs: tail, swirl, cherry |
| **Glacial** | What the line has drawn when it lights up |
| **Toxic** | How many skins of the bubble light up |
| **Neon** | How many tokens carry the light |
| **Infernal** | Where the glow sits: seams, ring, horns |
| **Abyssal** | How far away the rings are that send the light |
| **Chrono** | How many moving parts of the clock carry the light |
| **Void** | Where the last thread of light goes out |
| **Divine** | How many halos hang over the egg |
| **Patrik** | Which things are switched on: television, room, moon |

### The turning points

| Egg | The hush before the pop | Rare | Legendary | Secret |
|---|---|---|---|---|
| **Common** | Held breath: everything hangs in the air on its way to the nose | The first ah comes to nothing and the hill behind the egg turns out to be a nose | The whole horizon is a sleeping face and it breathes in | A dream bubble grows out of the nightcap and takes us in: in the dream the moon wears the egg's face |
| **Rare** | Weightless: the lift stops and everything hangs a hand above the grass | The lawn itself goes up like a lift through a layer of clouds | Above the third layer a closed flower as big as a tower bends down to us | A gardener's glove plucks us and counts five petals, the fifth is a blanket |
| **Festive** | Every light looks at the egg between the open teeth | The small nutcracker breaks a tooth and fetches his big brother | The tree trunk behind us is a boot, and he kneels down | The room is a box, two mittens lift its lid and shake the parcel |
| **Epic** | The light sinks, only the core of the egg beats | A shadow with five fingers lies on the clouds and one finger taps the horizon | Two hands of cloud come out of the storm and play the floor as a drum | We fall through the drum: rain falls upwards and a tree of lightning grows |
| **Brainrot** | Dead stop in full light, everything hangs, tock, tock, tock | After the stop the duck is gone, and stands behind the character as big as he is | The empty turquoise wall was not free: a duck as big as a house stood in front of it | Somebody pulls the plug, and in the bath below rows of ducks bow |
| **Legendary** | The beetle stands before the sun, one thread of light is left on the egg | A small beetle rolls a small sun up the altar and has to go round the character's foot | The ridge at the end of the aisle is the back of a stone beetle that pushes the sun over it | The sun is gone, and in the moonlight a stone cat pushes the egg off the altar |
| **Creator** | The iris closes round the egg: quiet on set | Three spotlights fight over who may light the character | We look at ourselves through a lens, and it belongs to a camera as big as a house | We fly through the lens into a stadium where lights draw the egg in the sky |
| **Mythic** | Six notes become one and the colours go pale | Five ghosts fold in, the sixth goes on dancing and has to hurry | The mint line on the horizon is a serpent of glass that coils in round us | The ring closes over us: we are inside an egg and somebody knocks from outside |
| **Cosmic** | The fall stops, three rings turn into one line | The egg does not want to go through the next ring and is pushed | The rings we fell through belong to a machine as big as a solar system | The machine is a toy on the plaza, and our own giant hand opens the door beside us |
| **Stellar** | Tick, tick, and the spoon waits while the swirl is wound up | It misses the biscuit, crashes somewhere outside the picture and comes back puffed | A spoon as long as a ship comes out of the pink clouds, held by nobody | The dough rises into a birthday cake with a candle like a tower, and it is a trick candle |
| **Glacial** | No sound at all, only the white line climbs up the egg | Somebody knocks from inside, and the line starts again exactly there | A skate as big as a ship draws a snowflake on the lake, and we see it from above | The lake folds up along its lines like a pop-up book and is a palace |
| **Toxic** | Needle at the stop, the cork stops creaking | The egg has the hiccups and a finger taps the air: it is glass | Behind the green mist is a glass wall, and behind it a kind professor with goggles like houses | The bubble lands on the professor's nose, and his laugh bursts it |
| **Neon** | Pause: the picture freezes in the middle of a jump | The egg bumps its head and needs a run-up, a window watches the lift like an eye | The view swings round and the level is a face of blocks that holds the last token on its tongue | The token falls out of the picture: the game was the screen of a cabinet as high as a tower |
| **Infernal** | The hammer hangs at its highest point, the fire burns blue | The hammer bounces off, and a claw moves the egg straight with two finger tips | A lamp in the smoke is one glass of a pair of glasses: an old dragon is the smith | The hammer breaks, so they go up the chimney and strike with a star |
| **Abyssal** | The lights go out in the order in which they came, a grey pearl is left | An arm tip lifts the egg, listens to it and tickles it | We glide back and there is always one more row of lights: it is larger than the picture | We have been standing on its open hand, and it lifts us into a pink morning |
| **Chrono** | The pendulum hangs at its turning point and the tick is missing | Everything runs forward too fast, and the character holds the hand of the clock with one finger | The rewind does not stop at the egg: it becomes chalk lines, and a pendulum as big as a house builds it again | We stand in an hourglass as big as a valley, and somebody turns it over |
| **Void** | An empty pale page, no sound, only the character | It is full and burps, a small stone tries to get away on tiptoe | It eats land and storm, stands before us like a wall, and politely takes the last leaf | On the empty page a tree grows whose fruits are skies |
| **Divine** | The bell swings out and stays, everything sounds muffled | It wraps itself in shyly, and a thread of light takes it by its ring | Behind the clouds hangs a whole bell, and a thread makes the egg its clapper | The stroke opens nothing, but its echo comes back as eight bells that stand round us |
| **Patrik** | Waiting, a little longer than is comfortable | A small cabbage moves one centimetre closer by itself | The walls fall over one by one, and outside sits a mountain with the same face | The mountain has a remote control and is not interested in our world |

### The legendary pets as black shapes

| Egg | Pet | Black shape | How it moves |
|---|---|---|---|
| **Common** | Counting Sheep | Wool ball with a nightcap under an arc of three small lambs | Sleeps standing, three lambs jump round it |
| **Rare** | Emerald Ear | Slim hare with two giant knobbly cobs as ears and a cape to the ground | One light runs up the cobs, popcorn leaves the tips |
| **Festive** | Santa Patrik | Upright hare with a hat on top of a bulging sack | Nothing moves but the sack |
| **Epic** | DJ Phonk Rabbit | Wide curved desk on a cloud with a record on each side | The records turn, the desk pumps on the beat |
| **Brainrot** | Definitely Human | Tall trench coat with a hat on bird feet | The three storeys of the coat never agree on a direction |
| **Legendary** | Sunburst King | Slim bird before a three-quarter disc of 13 blades | The fan closes to a bundle and opens blade by blade |
| **Creator** | Livestream Octopus | Director's chair with eight arms, a device at the end of each | Eight arms work at eight different things |
| **Mythic** | Spectrum Genie | Small lamp, a twisted column of ribbons, broad shoulders, horns and crossed arms | Seven coloured ribbons turn round each other and stay white where they meet |
| **Cosmic** | Multiverse King | Skittle-shaped nesting doll whose upper half lifts off | The halves lift, a smaller king looks out |
| **Stellar** | Birthday Cupcake Cat | Three-storey cake tower with candles and a cat on top | The three storeys turn against each other like a music box |
| **Glacial** | Abominable Yeti | Mountain range standing on two fists | Breathes, and avalanches slide off its shoulders |
| **Toxic** | Plasma Axolotl | S-curve in the air with six flame wings | Swims a slow wave from nose to tail |
| **Neon** | Final Boss Dino | Floating horned head between two floating fists | The fists act for the whole body |
| **Infernal** | Immortal Phoenix | Two wings raised like a U, five plumes to the ground like a train | One slow wing beat, embers fall from the train |
| **Abyssal** | Abyss Angler | Mouth as wide as the pet with a tiny fish on a rod in front of it | The small fish plays the friendly one, the mouth waits |
| **Chrono** | Timeless Fox | Slim sitting fox with two long straight tails that stand like clock hands | The two tails tick like hands |
| **Void** | Supernova Moth | Six-pointed star of wings with a tiny body | Three pairs of wings beat one after another |
| **Divine** | Eternal Lion | Long low lying lion with rings round the head only | Only the rings and the breath move |
| **Patrik** | The First Patrik | Giant angular constellation of a hare with a small hare sitting in it | The stars twinkle, he does not |

### Eggs that could be mixed up

| Egg | Closest to | What keeps them apart |
|---|---|---|
| Common | Divine (Halo Egg) | Both have clouds and light. Here the clouds are bedding and a face, everything is round, quick and silly, and a sneeze blows it away. In the Halo Egg everything is slow, tall and solemn, we lose our weight, and a bell answers. |
| Rare | Divine (Halo Egg) | Both go up. Here a plant throws the lawn upwards at speed and the stomach stays below; in the Halo Egg we are lifted like a breath, without any speed. |
| Festive | Glacial (Ice Ring Egg) | Both are winter. This one is indoors, brown and red, warm, about paper, wood and a bite. Ice Ring is outdoors, pale, about speed, silence and one clean slice. |
| Epic | Neon (Arcade Egg) | Both are electric. Storm Volt is weather and drums: hands of cloud, hard cuts, one blackout, one clap. Arcade is a game: flat, blocky, hopping, with tokens and three clicks. |
| Brainrot | Toxic (Toxic Ooze Egg) | Both are messy. The kitchen is dry comedy with hard objects, a dead stop and a giant that never moves. Toxic is wet, pressure builds without a pause, and its giant looks back at us. |
| Legendary | Divine (Halo Egg) | Both have warm light. The temple goes forward: an aisle, columns, a beetle that pushes the sun; it is terracotta and lapis. The Halo Egg goes up, is pearl and rose, and has no sun. |
| Creator | Epic (Storm Volt Egg) | Both are shows with lamps. Storm Volt is dark, on the beat and without comedy. Here the hall is light coral, everything is about being seen, and the hit is a picture that stands still. |
| Mythic | Cosmic (Multiverse Cosmic Egg) | Both play with rings. Here the ring lies flat round us, we stand still in its middle and look down on a picture. In the Multiverse Egg we fall through the rings and see their machine from outside. |
| Cosmic | Void (Event Horizon Egg) | Both take the floor away. Multiverse is a colourful fall outwards, past many worlds, and ends with a landing. Event Horizon stays in one place, everything goes inwards, and it ends on an empty page. |
| Stellar | Common (Cloud Egg) | Both are soft and sweet. The Cloud Egg is sleepy and holds its breath. The Sugar Comet starts at a run, and its hit is a splash that stands still. |
| Glacial | Festive (North Pole Egg) | That one is a warm room, wrapping paper and a wooden jaw. Here is no room, hardly any colour, no force: speed, then no sound at all, then one line. |
| Toxic | Brainrot (Sigma Brainrot Egg) | That one is dry, hard objects and a sudden stop. Here everything is round, wet and only ever gets bigger, and the giant on the other side of the glass is a friend. |
| Neon | Epic (Storm Volt Egg) | Here nothing is weather; it is a game with rules, right angles and stepwise movement, and the big moment is a change of dimension, not a beat. |
| Infernal | Glacial (Ice Ring Egg) | Opposites on purpose. There one line without force; here only force, rhythm and heat, struck from below. Nothing here is light or elegant. |
| Abyssal | Void (Event Horizon Egg) | Both are dark and big. The Abyss is alive, wet, slow and friendly, and its lights go on row by row. Event Horizon is empty, eats its lights and ends in brightness. |
| Chrono | Legendary (Sunburst Gold Egg) | Both have metal and discs. The temple goes forward towards the light; here the story starts at the end and everything runs back and forth. Petrol night instead of terracotta evening. |
| Void | Abyssal (Kraken Pearl Egg) and Cosmic | Abyssal shows more and more; here there is less and less until nothing is left. Cosmic is a trip through many places; this is one place that is eaten. |
| Divine | Legendary (Sunburst Gold Egg) and Common (Cloud Egg) | The temple has a sun and a walk; here is neither, nothing is gold before the gold light. Cloud Egg is bed, sneeze, comedy. Here nothing is fast: the only show without shaking and without debris. |
| Patrik | Legendary (Sunburst Gold Egg) | That egg worships light. This one is dull antique gold and could not care less. All other shows build up tension by doing more; this one does it by doing nothing. |

## Decisions that stay

From the review of 30 December 2026. What it said about the shows of that time is replaced by `eggs/SHOWS.md`; colours, bodies, entrances, names and cracks stay.

### Colours that changed

Everything that is not listed stays. The reason: the colour was too close to a rarity light, or the picture too close to another egg.

| Egg | Colours | New sky (height, colour) |
|---|---|---|
| Cloud Egg | Cover `#BFE9FF` -> `#DCE8FF`; Main `#8FD8FF` -> `#B9D2FF` | [-1, `#FFF3DC`], [-0.05, `#FFD9C2`], [0.12, `#FBD7DC`], [0.6, `#CDC3EE`], [1, `#A9A8E4`] |
| North Pole Egg | same | [-1, `#2E1A14`], [-0.1, `#6B3A22`], [0.2, `#8A5230`], [0.6, `#4A2A1E`], [1, `#2A1A16`] |
| Storm Volt Egg | Cover `#1B1540` -> `#16343A`; Accent `#FFE14A` -> `#DFFF4F` | [-1, `#0E1F24`], [-0.1, `#16343A`], [0.12, `#8FB8A0`], [0.5, `#3C6460`], [1, `#16343A`] |
| Sigma Brainrot Egg | Cover `#FFE24D` -> `#BFF2E4`; Main `#FFD21F` -> `#17B8A6`; Accent `#19C6C9` -> `#FF6B4A`; Core light `#7CFFCF` -> `#F4FFD0` | [-1, `#0F8F82`], [-0.1, `#17B8A6`], [0.1, `#FFF6DC`], [0.55, `#D6F5EA`], [1, `#9FE3D3`] |
| Sunburst Gold Egg | Cover `#F6C667` -> `#E9C9A0`; Main `#F2A71B` -> `#B5622B` | [-1, `#5A2A12`], [-0.06, `#B5622B`], [0.08, `#F2B59A`], [0.35, `#D98A86`], [0.75, `#7D5AA6`], [1, `#4A3C8A`] |
| Creator Studio Egg | Cover `#2A1230` -> `#FFD9C2`; Main `#FF5A4E` -> `#FF8A6B`; Accent `#38D6E8` -> `#2FD9C4`; Dark `#1E1626` -> `#3A2140` | [-1, `#7A3B3A`], [-0.05, `#FF8A6B`], [0.2, `#FFB394`], [0.6, `#FFD9C2`], [1, `#FFEBDD`] |
| Prismatic Mythic Egg | Cover `#F7D9FF` -> `#E6DEFF`; Main `#E85BE0` -> `#B9A2FF` | [-1, `#3B2A86`], [-0.3, `#7C63D6`], [0.05, `#B9A2FF`], [0.45, `#DCD2FF`], [1, `#F9F6FF`] |
| Multiverse Cosmic Egg | Accent `#FF7AD9` -> `#FFB08A` | same |
| Sugar Comet Egg | Main `#FF80C4` -> `#FFA3CB` | same |
| Ice Ring Egg | Cover `#DDF6FF` -> `#E9F7F2`; Main `#5CC8F2` -> `#BFE6DF` | [-1, `#5F7F88`], [-0.15, `#8FB4B6`], [0.08, `#E9F7F2`], [0.3, `#BFE6DF`], [1, `#86A9B3`] |
| Arcade Egg | Main `#CFCBEF` -> `#8E8AA8` | same |
| Dragon Forge Egg | Main `#E2471F` -> `#4B3A3C`; Accent `#FFB347` -> `#FF6A2A` | same |
| Kraken Pearl Egg | Main `#1B6FC2` -> `#173F7F` | [-1, `#050B1C`], [-0.2, `#0A1E44`], [0.2, `#173F7F`], [0.6, `#2C6A9E`], [1, `#5FB7B8`] |
| Time Rift Egg | Accent `#E0A44A` -> `#C08E55` | same |
| Halo Egg | Accent `#F0B74A` -> `#D98FA8` | [-1, `#FFE6C7`], [-0.1, `#FFD0C4`], [0.2, `#E9C6F0`], [0.6, `#C3CFFF`], [1, `#F7F3FF`] |
| Golden Patrik Egg | Accent `#F2B632` -> `#A63D4A` | same |

### How the pet gets to its place

`ctx.Arrival` per tier, in the order Common, Rare, Legendary, Secret. "Own" = the show has its own `Show.Reveal`. HUGE pets use the Legendary column. From where: see the Pop rows in `eggs/SHOWS.md`.

| Egg | C | R | L | S |
|---|---|---|---|---|
| **Common** | Jump | Slide | Float | Drop |
| **Rare** | Jump | Slide | Rise | Grow |
| **Festive** | Jump | Drop | Rise | Grow |
| **Epic** | Drop | Slide | Drop | Float |
| **Brainrot** | Grow | Slide | Rise | Grow |
| **Legendary** | Jump | Drop | Rise | Rise |
| **Creator** | Own | Own | Own | Rise |
| **Mythic** | Grow | Grow | Float | Grow |
| **Cosmic** | Jump | Slide | Float | Slide |
| **Stellar** | Jump | Slide | Rise | Rise |
| **Glacial** | Slide | Grow | Rise | Float |
| **Toxic** | Drop | Slide | Rise | Float |
| **Neon** | Drop | Drop | Rise | Slide |
| **Infernal** | Grow | Grow | Grow | Drop |
| **Abyssal** | Rise | Slide | Float | Rise |
| **Chrono** | Grow | Grow | Grow | Grow |
| **Void** | Float | Grow | Grow | Rise |
| **Divine** | Float | Float | Float | Float |
| **Patrik** | Grow | Grow | Grow | Grow |

### What is built

The complete list of own models per egg. A prop belongs to one show only.

| Egg | Cracks | Giant | Props | Only for the Secret |
|---|---|---|---|---|
| **Common** | auto, 12 | `giant_sleeper` | `prop_pillow`, `prop_moon_lamp` | `prop_dream_moon` |
| **Rare** | auto, 12 | `giant_bloom` | `prop_stalk_piece`, `prop_rain_cloud`, `prop_bean_flower` | `prop_giant_blanket` |
| **Festive** | auto, 12 | `giant_nutcracker` | `prop_ribbon_end`, `prop_ornament`, `prop_fire_glow`, `prop_window`, `prop_paper_strip` | `prop_box_wall` |
| **Epic** | auto, 10 | `giant_cloud_hands` | `prop_lightning_rod`, `prop_speaker_tower`, `prop_drum_stick` | `prop_spark_leaf` |
| **Brainrot** | hand, 3 (the three thirds of the egg) | `giant_duck` | `prop_junk_a`, `prop_junk_b`, `prop_fridge`, `prop_mixer_whisk` | `prop_bath_plug`, `prop_duck_row` |
| **Legendary** | auto, 12 | `giant_scarab` | `prop_sun_blade`, `prop_shadow_beetle`, `prop_sand_fall`, `prop_altar` | `prop_stone_cat`, `prop_stone_egg` |
| **Creator** | auto, 12 | `giant_studio_camera` | `prop_microphone`, `prop_spotlight`, `prop_photo_frame`, `prop_clapperboard`, `prop_sky_cloth` | `prop_stand_row` |
| **Mythic** | hand, 12 (the twelve facets) | `giant_glass_serpent` | `prop_glass_scale`, `prop_ghost_egg`, `prop_light_spot` | `prop_shell_lid` |
| **Cosmic** | auto, 12 | `giant_gyroscope` | `prop_floor_door`, `prop_door_mat`, `prop_far_door`, `prop_world_cube` | `prop_mini_gyroscope` |
| **Stellar** | auto, 12 | `giant_spoon` | `prop_frosting_crown`, `prop_biscuit`, `prop_lollipop_tree`, `prop_cherry` | `prop_birthday_cake` |
| **Glacial** | hand, 2 (two halves, left and right) | `giant_skate` | `prop_ice_line`, `prop_snowflake_drawing`, `prop_snow_flag` | `prop_popup_arch`, `prop_popup_tower` |
| **Toxic** | auto, 10 | `giant_professor` | `prop_jar_wall`, `prop_slime_bubble`, `prop_pressure_gauge`, `prop_cork` | `prop_soap_ring` |
| **Neon** | hand, 14 (square groups of cubes) | `giant_block_face` | `prop_level_blocks`, `prop_token`, `prop_pixel_cloud`, `prop_lift` | `prop_cabinet` |
| **Infernal** | auto, 12 | `giant_old_dragon` | `prop_anvil_big`, `prop_chain`, `prop_hammer`, `prop_bellows` | `prop_chain_star` |
| **Abyssal** | auto, 10 | `giant_kraken` | `prop_kelp`, `prop_shell_plate`, `prop_light_ring`, `prop_sun_disc_water`, `prop_far_arm` | `prop_open_hand` |
| **Chrono** | hand, 12 (twelve slices round the dial) | `giant_pendulum` | `prop_gear_big`, `prop_glass_bell`, `prop_key` | `prop_hourglass_neck`, `prop_sand_stream` |
| **Void** | auto, 12 | `giant_void_egg` | `prop_crumb_ring`, `prop_black_drop`, `prop_plate_loose` | `prop_sky_tree`, `prop_sky_fruit` |
| **Divine** | auto, 12 | `giant_bell` | `prop_step`, `prop_halo_ring`, `prop_light_thread` | `prop_echo_bell` |
| **Patrik** | hand, 2 (cap and cup, like a breakfast egg) | `giant_patrik_mountain` | `prop_sofa`, `prop_room_wall`, `prop_lamp`, `prop_tv`, `prop_kapustochka` | `prop_tiny_room` |
| **_exclusives** | - | `giant_vault_door` | `prop_sky_key`, `prop_deposit_boxes`, `prop_torch_beam`, `prop_velvet_niche`, `prop_wicket_wall` | - |
| **_secrets** | - | - | `prop_gold_bar`, `prop_gold_shell`, `prop_leaf_row`, `prop_bar_light`, `prop_line_spark`, `prop_line_heart` | - |

### New body plans

These pets keep their weight, cash and tier and get another body than in the first draft of the briefs.

| Egg | Pet | First draft | Now |
|---|---|---|---|
| Common | Snooze Pup | Flat square quadruped | Puppy in an upright sleeping bag |
| Rare | Mint Rabbit | Small biped rabbit | Loaf-shaped rabbit under two propeller leaf ears |
| Rare | Emerald Ear | Standing cob with a husk cape | Slim hare with two corn-cob ears and a husk cape |
| Epic | Volt Hare | Leaping quadruped hare | Leaping hare seen from the side |
| Legendary | 24K Drip Croc | Long low crocodile | Crocodile across the picture with its head turned to us |
| Legendary | Solar Patrik | Rigid upright hare in front of a sun disc | Rigid hare on top of an upright sun wheel |
| Mythic | Crystal Gargoyle | One-eyed floating crystal star | Crouching gargoyle with folded wings |
| Mythic | Spectrum Genie | Slender fox with seven tails | Horned genie twisted out of seven ribbons of smoke |
| Cosmic | Comet Corgi | Short-legged long dog | Short-legged dog with a comet tail curled over its back |
| Cosmic | Galaxy Patrik | Rigid hare floating flat like a plank | Rigid upright hare with a planet balanced on each ear |
| Glacial | Frost Penguin | Penguin lying on its belly | Penguin sliding on its belly, seen from the side |
| Toxic | Acid Axolotl | Low long swimmer | S-curved swimmer seen from the side |
| Neon | Arcade Dino | Small stout dinosaur | Stout square-spiked dinosaur hugging a joystick |
| Neon | Boombox Dachshund | Extra-long low dog | Extra-long dog across the picture with a boombox as its middle |
| Abyssal | Angler Fish | Round fish with a lamp | Narrow upright fish on two fins with a lantern pole |
| Abyssal | Galaxy Whale | Long whale carrying an airship cabin | Long whale in an arc across the picture with an airship cabin |
| Chrono | Timeless Fox | Fox on a floating dial with clock-hand tails | Sitting fox on a flat floating dial with two clock-hand tails |
| Divine | Eternal Lion | Resting lion with a mane of turning rings | Resting lion across the picture with three turning rings round its head |
| Patrik | Galaxy Sofa Patrik | Hare lying on a flying sofa | Hare lying on a flying sofa across the picture |
| Patrik | The First Patrik | Small wild hare on all fours | Small wild hare inside a giant constellation of a hare |
| Exclusives | Void Cabbage Hare | Running hare wound out of dark cabbage leaves | Leaping hare wound out of dark cabbage leaves, seen from the side |

### New entrances

Only the pets whose entrance changes or was in doubt. All others keep theirs. Seconds count from the start of the entrance (house rules, "From the pop to the pet"). What the four secret pets do from Pop to Card stands in `eggs/SHOWS.md`.

| Egg | Pet | Entrance |
|---|---|---|
| Common | Snooze Pup | The sleeping bag stands there zipped up. It bends, the zip runs down, a nose, then the face. |
| Common | Dew Duck | Shakes itself from tail to head; the six drops are `fx_drop` from Stage. |
| Rare | Moss Hopper | One giant hop straight up, lands on the same spot, the feelers arrive late. |
| Rare | Mint Rabbit | The leaf ears start like a propeller, lift it a hand's width, then it plops into its loaf shape. |
| Rare | Pizza Ray | One backflip on the spot, the crust flaps behind. |
| Rare | Emerald Ear | Cape closed. It snaps open, one row of light runs up the cobs, popcorn leaves the ear tips (Stage). |
| Festive | Jingle Mouse | Swings on the spot like a bell, left, right, left, stops upright, last ring. |
| Festive | Workshop Squirrel | Turns once on its tail, the hammer flips and is caught. |
| Festive | Lantern Reindeer | Stamps once; the lanterns light up in order along the antlers (`PartTint`). |
| Festive | Choo Choo Cub | The wheels spin on the spot, it leans forward, brakes, one puff of steam (Stage). |
| Festive | Santa Patrik | Only the closed sack. A small present on a ribbon pops out and pulls him up by the ears, stiff as a board. The sack closes under his feet. One blink. |
| Epic | Volt Hare | A zigzag of three positions, each within 1 stud of Home, then the leap pose. |
| Epic | Cyber Raccoon | Peeks out from behind its own tail, swings the tail aside; one glow band runs up it. |
| Epic | Shuriken Bat | Closed wings spin like a throwing star, stop dead, open. |
| Epic | RGB Gamer Sloth | The chair turns round to us on the spot; he lifts one claw. |
| Brainrot | Office Boss Crab | Turns one full circle on the chair, stops facing us. |
| Brainrot | Spaghetti Poodle | Stands in profile like at a dog show, turns the head, pose. |
| Brainrot | Ramen Jellyfish | The bowl stands upside-down, turns over, the noodles fall out of it, it floats. |
| Brainrot | Bonk Patrik | The toy hammer hits three times. With each bonk he comes a third further UP out of the floor, stiff as a nail. One blink. |
| Legendary | 24K Drip Croc | Lies flat; lifts only head and tail; the jaw snaps shut: ting, the teeth gleam. |
| Legendary | Solar Patrik | The sun wheel rolls one stud to the side and back under his feet and stops. He has not noticed. |
| Creator | Reaction Parrot | Sits on the microphone and looks at us (0.45 s), gets a fright, tips over backwards, climbs back up. |
| Creator | Prank Monkey | Hangs from a flat balloon; three puffs blow it up, with each puff the monkey goes up a little and the cheeks get rounder. |
| Creator | Doodle Chameleon | The tail dabs: ten coral `ctx:Block` strokes appear behind it one after another (Stage). Then it changes its first stripe. |
| Creator | Giveaway Elephant | The trunk goes up, trumpets, confetti (Stage). |
| Creator | Livestream Octopus | In full light. Four lamps on the left go on, four on the right (`PartTint` on two groups), all point at itself. |
| Mythic | Crystal Gargoyle | Crouches as a closed stone block, wings snap open and fold again, it spits one drop of light (Stage). |
| Mythic | Prism Jackalope | One hop; its antlers throw a fan of seven `fx_beam` (Stage). |
| Mythic | Sigma Patrik Prime | Stands with his back to us. The pedestal turns him round. He would have come round by himself. Probably. |
| Mythic | Spectrum Genie | Only the lamp. Seven ribbons of colour rise, twist together, and where they meet it is white: shoulders, horns, crossed arms. |
| Cosmic | Comet Corgi | Brakes with all four paws; the comet tail swings over its head and back. |
| Cosmic | Nebula Empress | Wrapped in her own train; it opens downwards, then she turns her head. |
| Cosmic | Galaxy Patrik | Stands. One planet settles on the left ear tip, one on the right, the third bounces off his head and looks for another place. He does not notice. |
| Cosmic | Multiverse King | The smallest king stands alone; the next larger halves close round him, three times. Four kings in all: royal, jelly, stone, paper. |
| Stellar | Donut Snail | The donut stands alone, spins once, the snail pokes out, eyes last. |
| Stellar | Triple Choco Moose | He lifts his head: too heavy. Second try, free. |
| Glacial | Frost Penguin | Slides one stud too far on its belly and paddles back. |
| Glacial | Ice Seal | Unrolls from a ball on the spot and catches the snowball. |
| Glacial | Snow Yeti | A snow pile with two horns. Two hands come out, take the horns and pull the rest up. |
| Glacial | Aurora Seal | One loop on the spot through its own ring. |
| Glacial | Abominable Yeti | The mountains grow, it lifts itself onto its fists, last the face turns to us. |
| Toxic | Acid Axolotl | Swims on the spot in the air, notices that there is no water, falls down. |
| Toxic | Nuclear Slime | A closed barrel; legs fold out, the slime plops up with the lid on its head. |
| Toxic | Radioactive Frog | Stumbles over its own boots, holds the tube up: safe. |
| Neon | Arcade Dino | Lands on its own joystick; the stick bends and throws it upright. |
| Neon | Glitch Robot | Three wrong places within 1.5 studs, then the right one. |
| Neon | Boombox Dachshund | Front half and back half stand apart, snap together, click. |
| Neon | Final Boss Dino | In the light. Fist left, fist right, the head comes up between them, roars without sound, waves. |
| Infernal | Blue Flame Dragon | A closed coil in the shape of a flame; it unwinds. |
| Infernal | Immortal Phoenix | Closed wings like a heap of embers; neck, wings, one single great beat. |
| Abyssal | Baby Kraken | A puff of ink (Stage), it puts its cap straight. |
| Abyssal | Space Whale | Opens its mouth, spits out a star (Stage). |
| Abyssal | Angler Fish | Its lamp goes on (`PartTint`), lights up its own face, and it is startled. The stage stays lit. |
| Abyssal | Royal Kraken | Closed shell, upright; the arms roll out, crown last. |
| Abyssal | Galaxy Whale | One wave runs through the long body; the cabin swings after it. |
| Abyssal | Abyss Angler | In full light: a big blue ball with a little striped fish dancing before it. The fish says hello, the ball opens: a mouth as wide as the pet, six round teeth, an embarrassed smile. |
| Chrono | Gear Turtle | Stands on its rim like a wheel, tips over, looks out. |
| Chrono | Quantum Turtle | One turtle; a second one appears on it, and a third (`PartScale`, no fading). |
| Chrono | Timeless Fox | Sits on the flat dial, both tails down; they whip up and stop at twelve. |
| Void | Eclipse Moth | Flutters half a stud up, bumps into its own lamp, sits down. |
| Void | Antimatter Serpent | Two half rings one stud apart snap together, the sky lights up inside. |
| Void | Supernova Moth | Three pairs of wings open one after another, each with a wave (Stage). No darkness. |
| Divine | Star Unicorn | The horn lights up from root to tip, one toss of the mane. No rainbow. |
| Divine | Sun Lion | One light runs once round the mane, then the face comes up. |
| Divine | Nightmare Unicorn | Closed bat wings; it rears up out of them and holds. |
| Divine | Eternal Lion | Three rings fold up round its head; in their centre it opens its eyes. |
| Patrik | Kapustochka Titan | Unrolls leaf by leaf on the spot, wants to look dangerous. |
| Patrik | Patrik Emperor | The coat stands there empty; he rises slowly out of the collar. |
| Patrik | Void Kapustochka Titan | A small closed cabbage opens: it is much bigger inside (`PartScale`). |
| Patrik | Galaxy Sofa Patrik | Full brake on the spot: cushion, glasses and slippers fly forward and swing back. He does not move. |
| Patrik | The First Patrik | The outline of stars draws itself round an empty place. Then he sits there and has been there all along. |
| Secret | Secret Golden Patrik | A gold bar as tall as a door lands on the open egg (`prop_gold_bar`, `Stage`). Two ears push out of its top, ting, ting. Three nested shells (`prop_gold_shell`) run down one after the other and become the folds of his cloak. One brown ear flicks, the eyes open, left first. With the colour he blinks once and the four cabbages bow. |
| Secret | Secret Kapustochka Emperor | A closed black cabbage as big as the picture (`prop_leaf_row`, `Stage`); three rows of leaves fall open like barn doors, and in the light stands a dot with a crown. Pip. With the colour the crown slips and the leaves salute. |
| Secret | Secret Phonk Sovereign | Two half-shut eyes in the dusk, then five bars of light behind them, one per beat (`prop_bar_light`, `Stage`). One paw goes up: everything stops. With the colour the paw comes down, the light goes on from below, and it yawns. |
| Secret | Secret Void Bunny | A point of light (`prop_line_spark`, `Stage`) draws it: back, tail, paws, chest, head, one ear. It hesitates. The second ear. The inside fills with black, two white eyes open. With the colour stars rise inside and the ring in its chest (`prop_line_heart`) turns. |
| Exclusive | Neon Phonk Patrik | Comes up with the membrane of the subwoofer: once too far, then exactly right. |
| Exclusive | Kapustochka Knight | The hobby-horse rears on the spot, the visor falls shut. |
| Exclusive | Deadpan Patrik | He is simply standing there. The shadow arrives late and dances. |
| Exclusive | Void Cabbage Hare | A heap of dark leaves winds itself up into a hare in mid-leap, on the spot. |
| Exclusive | Huge Banquet Kapustochka | The litter sags to the floor, the four sprouts tremble, push, and hold. |
| Exclusive | Heist Courier Hare | Side-on; the scooter dips, one black tyre mark (`ctx:Block`, Stage) behind it. |
| Exclusive | Lockpick Bunny | A closed padlock. Click, click, clack: the shackle jumps up, the little door swings open, there it sits. |
| Exclusive | Getaway Patrik | The car spins once on the spot, handbrake, side-on; one parcel falls off. |
| Exclusive | Huge Cyber Patrik | The mech kneels and closes its glass over the armchair, stands up. He has not put the cup down. |

### The 14 Patriks

The face never changes. What brings him does.

| Pet | How he gets there |
|---|---|
| Santa Patrik | Is pulled out of the sack by his ears |
| Bonk Patrik | Is hammered up out of the floor like a nail |
| Solar Patrik | A sun wheel rolls under his feet |
| Sigma Patrik Prime | His pedestal turns him round |
| Galaxy Patrik | Planets land on his ears |
| Sofa Patrik | The sofa thuds down, he is glued to it |
| Patrik Emperor | Rises out of his own collar |
| Galaxy Sofa Patrik | Brakes; everything flies forward but him |
| The First Patrik | Has been there all along (allowed) |
| Secret Golden Patrik | A gold bar melts and he is inside |
| Neon Phonk Patrik | Comes up with the membrane |
| Deadpan Patrik | Is simply standing there (allowed) |
| Getaway Patrik | One spin with the car |
| Huge Cyber Patrik | A mech closes its glass over his armchair |

## Odds and cash

Weights of an egg sum to 1000. Average cash = the average multiplier over all hatches. The nine core eggs (Common to Cosmic) have equal odds and no multipliers today, so this is how much more they would earn. The ten space eggs (Stellar to Patrik) keep today's odds and multipliers.

| Egg | Pets | Common | Rare | Legendary | Average cash | Settle C / R / L / S |
|---|---|---|---|---|---|---|
| Common | 6 | Cloud Bunny 34 % x1, Snooze Pup 26 % x1, Dew Duck 20 % x1, Mallow Hamster 13 % x1.25 | Toaster Rabbit 6.2 % x2 | Counting Sheep 0.8 % x6 | x1.135 | 2.80 / 5.10 / 8.90 / 13.50 |
| Rare | 6 | Moss Hopper 33 % x1, Mint Rabbit 27 % x1, Taco Armadillo 19 % x1.1, Pizza Ray 12.8 % x1.15 | Boba Otter 7.5 % x2 | Emerald Ear 0.7 % x6 | x1.148 | 2.80 / 5.30 / 9.00 / 13.70 |
| Festive | 9 | Snowball Bunny 20.5 % x1, Gingerbread Hopper 18 % x1, Jingle Mouse 15.5 % x1, Workshop Squirrel 13.5 % x1, Grumpy Fir 12 % x1.1 | Candy Cane Flamingo 9 % x1.3, Lantern Reindeer 6.8 % x1.5, Choo Choo Cub 4.1 % x1.9 | Santa Patrik 0.6 % x6 | x1.140 | 2.80 / 5.40 / 9.00 / 13.70 |
| Epic | 6 | Volt Hare 35 % x1, Cyber Raccoon 27 % x1.05, Thunder Bison 19 % x1.1, Shuriken Bat 12 % x1.2 | RGB Gamer Sloth 6.5 % x1.9 | DJ Phonk Rabbit 0.5 % x6 | x1.140 | 2.80 / 5.20 / 9.00 / 13.80 |
| Brainrot | 10 | Baguette Goose 17 % x1, Cha-Cha Cactus 15 % x1, Spaghetti Poodle 13.5 % x1, Traffic Cone Pony 12.5 % x1, Office Boss Crab 11.8 % x1.1, Rizz Lizard 11.2 % x1.1 | Sigma Llama 8.5 % x1.3, Ramen Jellyfish 6.2 % x1.5, Bonk Patrik 3.8 % x2 | Definitely Human 0.5 % x6 | x1.143 | 2.75 / 5.20 / 9.00 / 13.70 |
| Legendary | 6 | Gold Chain Bulldog 38 % x1, Pharaoh Camel 30 % x1.05, 24K Drip Croc 20 % x1.1 | Samurai Beetle 8 % x1.5, Solar Patrik 3.6 % x2.5 | Sunburst King 0.4 % x6 | x1.149 | 2.80 / 5.40 / 9.00 / 14.00 |
| Creator | 9 | Reaction Parrot 19 % x1, Hype Meerkat 17 % x1, Unboxing Hedgehog 15.5 % x1, Prank Monkey 14 % x1.05, Doodle Chameleon 12.5 % x1.1 | All-Nighter Panda 9.4 % x1.25, Ragequit Rhino 7.5 % x1.5, Giveaway Elephant 4.7 % x2 | Livestream Octopus 0.4 % x6 | x1.147 | 2.80 / 5.20 / 9.00 / 13.50 |
| Mythic | 6 | Marble Minotaur 40 % x1, Crystal Gargoyle 30 % x1.05, Prism Jackalope 19 % x1.1 | Kapustochka Hydra 7.2 % x1.6, Sigma Patrik Prime 3.5 % x2.5 | Spectrum Genie 0.3 % x6 | x1.145 | 2.80 / 5.35 / 9.00 / 14.00 |
| Cosmic | 6 | Comet Corgi 41 % x1, Moon Rabbit 30 % x1.05, Astral Kapustochka 18 % x1.1 | Nebula Empress 7.2 % x1.6, Galaxy Patrik 3.5 % x2.5 | Multiverse King 0.3 % x6 | x1.144 | 2.80 / 5.40 / 9.00 / 14.00 |
| Stellar | 6 | Gummy Bear 50 % x1, Donut Snail 30 % x1.1, Cupcake Cat 13 % x1.25 | Galaxy Gummy Bear 5 % x1.75, Triple Choco Moose 1.8 % x2.5 | Birthday Cupcake Cat 0.2 % x6 | x1.137 | 2.80 / 5.20 / 9.00 / 13.60 |
| Glacial | 6 | Frost Penguin 50 % x1, Ice Seal 30 % x1.1, Snow Yeti 13 % x1.25 | Emperor Penguin 5 % x1.75, Aurora Seal 1.8 % x2.5 | Abominable Yeti 0.2 % x6 | x1.137 | 2.80 / 5.30 / 9.00 / 14.00 |
| Toxic | 6 | Slime Blob 50 % x1, Mutant Frog 30 % x1.1, Acid Axolotl 13 % x1.25 | Nuclear Slime 5 % x1.75, Radioactive Frog 1.8 % x2.5 | Plasma Axolotl 0.2 % x6 | x1.137 | 2.80 / 5.30 / 9.00 / 13.70 |
| Neon | 6 | Pixel Robot 50 % x1, Disco Dog 30 % x1.1, Arcade Dino 13 % x1.25 | Glitch Robot 5 % x1.75, Boombox Dachshund 1.8 % x2.5 | Final Boss Dino 0.2 % x6 | x1.137 | 2.80 / 5.30 / 9.00 / 14.00 |
| Infernal | 6 | Baby Dragon 50 % x1, Magma Golem 30 % x1.1, Phoenix Chick 13 % x1.25 | Blue Flame Dragon 5 % x1.75, Obsidian Golem 1.8 % x2.5 | Immortal Phoenix 0.2 % x6 | x1.137 | 2.80 / 5.40 / 9.00 / 14.00 |
| Abyssal | 6 | Baby Kraken 50 % x1, Space Whale 30 % x1.1, Angler Fish 13 % x1.25 | Royal Kraken 5 % x1.75, Galaxy Whale 1.8 % x2.5 | Abyss Angler 0.2 % x6 | x1.137 | 2.80 / 5.40 / 9.00 / 14.00 |
| Chrono | 6 | Clockwork Owl 50 % x1, Gear Turtle 30 % x1.1, Hourglass Fox 13 % x1.25 | Midnight Owl 5 % x1.75, Quantum Turtle 1.8 % x2.5 | Timeless Fox 0.2 % x6 | x1.137 | 2.80 / 5.40 / 9.00 / 14.00 |
| Void | 6 | Void Cat 50 % x1, Shadow Serpent 30 % x1.1, Eclipse Moth 13 % x1.25 | Singularity Cat 5 % x1.75, Antimatter Serpent 1.8 % x2.5 | Supernova Moth 0.2 % x6 | x1.137 | 2.80 / 5.40 / 9.00 / 14.00 |
| Divine | 6 | Star Unicorn 50 % x1, Cherub Lamb 30 % x1.1, Sun Lion 13 % x1.25 | Nightmare Unicorn 5 % x1.75, Archangel Lamb 1.8 % x2.5 | Eternal Lion 0.2 % x6 | x1.137 | 2.80 / 5.40 / 9.00 / 14.00 |
| Patrik | 6 | Kapustochka Titan 50 % x1, Sofa Patrik 30 % x1.1, Patrik Emperor 13 % x1.25 | Void Kapustochka Titan 5 % x1.75, Galaxy Sofa Patrik 1.8 % x2.5 | The First Patrik 0.2 % x6 | x1.137 | 2.80 / 5.40 / 9.00 / 14.00 |

## Full rename list

50 of 124 egg pets and 1 of 9 exclusive pets get a new name. "Old name" is the name in the live game. The internal keys of the eggs do not change. The 4 secret pets and the other 8 exclusive pets keep their names and get new models. Old names in saves must keep loading and show the new pet.

| Egg | Old name | New name | Weight | Cash |
|---|---|---|---|---|
| Common | Puff Hare | **Snooze Pup** | 260 | x1 |
| Common | Dew Hop | **Dew Duck** | 200 | x1 |
| Common | Marshmallow Bunny | **Mallow Hamster** | 130 | x1.25 |
| Common | Sleepy Cottontail | **Counting Sheep** | 8 | x6 |
| Rare | Taco Hare | **Taco Armadillo** | 190 | x1.1 |
| Rare | Pizza Slice Bunny | **Pizza Ray** | 128 | x1.15 |
| Rare | Boba Tea Bunny | **Boba Otter** | 75 | x2 |
| Festive | Frosty Snow Bunny | **Snowball Bunny** | 205 | x1 |
| Festive | Jingle Bell Cottontail | **Jingle Mouse** | 155 | x1 |
| Festive | Elf Helper Bunny | **Workshop Squirrel** | 135 | x1 |
| Festive | Grinchy Hare | **Grumpy Fir** | 120 | x1.1 |
| Festive | Candy Cane Rabbit | **Candy Cane Flamingo** | 90 | x1.3 |
| Festive | Rudolph Hare | **Lantern Reindeer** | 68 | x1.5 |
| Festive | Polar Express Bunny | **Choo Choo Cub** | 41 | x1.9 |
| Epic | Cyber Cottontail | **Cyber Raccoon** | 270 | x1.05 |
| Epic | Thunder Bunny | **Thunder Bison** | 190 | x1.1 |
| Epic | Ninja Shadow Hare | **Shuriken Bat** | 120 | x1.2 |
| Epic | RGB Gamer Bunny | **RGB Gamer Sloth** | 65 | x1.9 |
| Brainrot | Skibidi Bunny | **Baguette Goose** | 170 | x1 |
| Brainrot | Ballerina Capuchina | **Cha-Cha Cactus** | 150 | x1 |
| Brainrot | Tralalero Hare | **Spaghetti Poodle** | 135 | x1 |
| Brainrot | Bombardiro Rabbit | **Traffic Cone Pony** | 125 | x1 |
| Brainrot | Ohio Boss Bunny | **Office Boss Crab** | 118 | x1.1 |
| Brainrot | Rizzler Cottontail | **Rizz Lizard** | 112 | x1.1 |
| Brainrot | Sigma Mewing Hare | **Sigma Llama** | 85 | x1.3 |
| Brainrot | Cappuccino Assassino | **Ramen Jellyfish** | 62 | x1.5 |
| Brainrot | Tung Tung Patrik | **Bonk Patrik** | 38 | x2 |
| Brainrot | Grimace Shake Bunny | **Definitely Human** | 5 | x6 |
| Legendary | Gold Chain Bunny | **Gold Chain Bulldog** | 380 | x1 |
| Legendary | Pharaoh Bunny | **Pharaoh Camel** | 300 | x1.05 |
| Legendary | 24K Drip Hare | **24K Drip Croc** | 200 | x1.1 |
| Legendary | Samurai Rabbit | **Samurai Beetle** | 80 | x1.5 |
| Creator | PewDieHare | **Reaction Parrot** | 190 | x1 |
| Creator | IShowHop | **Hype Meerkat** | 170 | x1 |
| Creator | CaseHop | **Unboxing Hedgehog** | 155 | x1 |
| Creator | Flamingo Hare | **Prank Monkey** | 140 | x1.05 |
| Creator | Sketchy Bunny | **Doodle Chameleon** | 125 | x1.1 |
| Creator | Kai Hopnat | **All-Nighter Panda** | 94 | x1.25 |
| Creator | Jynxzi Hare | **Ragequit Rhino** | 75 | x1.5 |
| Creator | MrFeast Bunny | **Giveaway Elephant** | 47 | x2 |
| Creator | KreekHop | **Livestream Octopus** | 4 | x6 |
| Mythic | GigaChad Patrik | **Marble Minotaur** | 400 | x1 |
| Mythic | Tachyon Overlord | **Crystal Gargoyle** | 300 | x1.05 |
| Mythic | Prismatic Hare | **Prism Jackalope** | 190 | x1.1 |
| Mythic | Kapustochka God | **Kapustochka Hydra** | 72 | x1.6 |
| Mythic | Ultra Instinct Bunny | **Spectrum Genie** | 3 | x6 |
| Cosmic | Black Hole Bunny | **Comet Corgi** | 410 | x1 |
| Cosmic | Chronos Rabbit | **Moon Rabbit** | 300 | x1.05 |
| Stellar | Triple Choco Snail | **Triple Choco Moose** | 18 | x2.5 |
| Neon | Phonk DJ Dog | **Boombox Dachshund** | 18 | x2.5 |
| Exclusive | Huge Kapustochka Emperor | **Huge Banquet Kapustochka** | as today | as today |

Changed since the first draft of this list: Puff Hare -> Snooze Pup, Tachyon Overlord -> Crystal Gargoyle, Ultra Instinct Bunny -> Spectrum Genie, Huge Kapustochka Emperor -> Huge Banquet Kapustochka.

**Egg names**

| Key | Old | New |
|---|---|---|
| Creator | Creator PlayButton Egg | **Creator Studio Egg** |

**Theme tags**

| Key | Old | New |
|---|---|---|
| Common | CLASSIC | **BEDTIME CLOUDS** |
| Rare | NATURE & FOOD | **PICNIC GARDEN** |
| Festive | CHRISTMAS | **CHRISTMAS NIGHT** |
| Epic | CYBER & GAMER | **THUNDER STAGE** |
| Brainrot | BRAINROT | **NONSENSE KITCHEN** |
| Legendary | ROYAL & DRIP | **SUN TEMPLE** |
| Creator | YOUTUBER & STREAMER | **LIVE STUDIO** |
| Mythic | MYTHIC MEME | **CRYSTAL MYTHS** |
| Cosmic | COSMIC SECRET | **DOORS OF THE MULTIVERSE** |
| Toxic | SLIME PLANET | **SLIME LAB** |
| Divine | HEAVEN'S GATE | **GATES OF DAWN** |

**Names that stay**

- Common: Cloud Bunny, Toaster Rabbit
- Rare: Moss Hopper, Mint Rabbit, Emerald Ear
- Festive: Gingerbread Hopper, Santa Patrik
- Epic: Volt Hare, DJ Phonk Rabbit
- Brainrot: none
- Legendary: Solar Patrik, Sunburst King
- Creator: none
- Mythic: Sigma Patrik Prime
- Cosmic: Astral Kapustochka, Nebula Empress, Galaxy Patrik, Multiverse King
- Stellar: Gummy Bear, Donut Snail, Cupcake Cat, Galaxy Gummy Bear, Birthday Cupcake Cat
- Glacial: Frost Penguin, Ice Seal, Snow Yeti, Emperor Penguin, Aurora Seal, Abominable Yeti
- Toxic: Slime Blob, Mutant Frog, Acid Axolotl, Nuclear Slime, Radioactive Frog, Plasma Axolotl
- Neon: Pixel Robot, Disco Dog, Arcade Dino, Glitch Robot, Final Boss Dino
- Infernal: Baby Dragon, Magma Golem, Phoenix Chick, Blue Flame Dragon, Obsidian Golem, Immortal Phoenix
- Abyssal: Baby Kraken, Space Whale, Angler Fish, Royal Kraken, Galaxy Whale, Abyss Angler
- Chrono: Clockwork Owl, Gear Turtle, Hourglass Fox, Midnight Owl, Quantum Turtle, Timeless Fox
- Void: Void Cat, Shadow Serpent, Eclipse Moth, Singularity Cat, Antimatter Serpent, Supernova Moth
- Divine: Star Unicorn, Cherub Lamb, Sun Lion, Nightmare Unicorn, Archangel Lamb, Eternal Lion
- Patrik: Kapustochka Titan, Sofa Patrik, Patrik Emperor, Void Kapustochka Titan, Galaxy Sofa Patrik, The First Patrik
- Secret: Secret Golden Patrik, Secret Kapustochka Emperor, Secret Phonk Sovereign, Secret Void Bunny
- Exclusive: Neon Phonk Patrik, Kapustochka Knight, Deadpan Patrik, Void Cabbage Hare, Heist Courier Hare, Lockpick Bunny, Getaway Patrik, Huge Cyber Patrik

## For the people who build it into the game

- The core eggs had no weights and no multipliers before M18. The odds shown in the shop must come from the same table the server rolls with.
- `PlotAndEconomyService` rounds cash to whole numbers. With the Common egg's base of 4, multipliers under 1.125 change nothing.
- Pets that players own keep their stored cash per second. Only name and look change.
- Some old names now belong to a rare or legendary design: owners of the old pet get that look without having rolled those odds. If that is not wanted, map the old name to another pet of the same egg.
- Secret pets come only from heist eggs of Epic or better today, so the Secret shows of Common, Rare and Festive are only seen if that rule changes.
- Exclusive pets have no odds. They get the vault show (`SHOWS.md`, section 20) and their own label on the card, never COMMON.
- The area name "Heaven's Gate" in `SpaceEggConfig` is also the name of a cult known for a mass suicide. The theme tag is already GATES OF DAWN; the display name should follow, the key can stay.
