# SHOWS: all hatch shows, one section each

Written on 30 December 2026 by the show director, after the seven clips the user sent; corrected on 31 December after an independent review (`eggs/_base/step2/review_shows.md`). Framing was calculated with the rules of `HatchCamera`, mesh counts are estimates. **Nothing here has been seen in motion yet.** `eggs/WORLD_SHOWS.md` is the law (grammar, honesty, limits, comfort), `eggs/_base/WORLD_API.md` says which functions exist, this file says what happens. Egg model, colours, cracks and pets stand in `eggs/<Egg>/BRIEF.md`. `python eggs/check_briefs.py` compares all of them.

The idea behind all shows: **the plaza the player just stood on is what changes.** Nobody is taken to a table with a small scene on it. Something tiny is wrong, it takes over sky and ground, and behind it is something enormous that belongs to this egg and to no other.

## How to read a section

- **Beats.** Seconds from the start of the show. A row lasts until the next row of the same tier. Rows `all` are the opening: identical in every tier, down to the camera. It has always four beats: 0.00 something calm moves (the veil opens until 0.30, so nothing that matters is here), 0.28 the wrong thing, 0.65 the reaction, 0.90 the takeover (0.4 to 0.5 s long). The vault: 0.00, 0.30, 0.80, 1.35. (The sample show takes over at 0.60; for the eggs these times here count.) After them each tier has its own rows; a rarer tier goes on where the Common one would have opened. Pop, Card and Settle of a tier are exactly the numbers in the line above the table.
- **Camera.** `eye > target, lens`. Lens is the vertical field of view in degrees (26 long, 50 wide). "stays" = no new key. "cut" = `Cam:Cut`, everything else flows. **End view** = `(0, 3.4, -13) > (0, 2.7, 0), 34`; from the Pop on the camera is on the way there. Numbers are a start, the picture decides. An opening eye with x above 3.6 at 10 to 12 studs lets the character cover the edge of the egg (calculated): take 3.4 to 3.6 there, or move `ctx.ActorHome`.
- **Character.** Names with a capital (`Stand LookUp StepBack Brace CoverEyes Reach RaiseArms Crouch Jump Fall Land Point Cheer Sit`) are ready poses; everything else is an own pose or movement. He stands at `ctx.ActorHome` when nothing else is said and never between camera and pet. He is the player: curious, brave, a bit clumsy, never hurt, never made fun of. **He is a puppet of joints: no face, no hair, no cloth moves.** What he feels is told with arms, body, steps and props. No hat or glasses are put on him: they would cut through his own.
- **Sound.** Names from `src/shared/Config/HatchSounds.luau`. "low", "quiet", "small" = other speed or volume of the same sound. "silence" = every loop of the show ends there. Counter, eyes, reveal and card have their own sounds in the shared part.
- **Stage.** Egg on (0, 0, 0), viewer at -Z, **+X is on the left of the screen**, angles as in WORLD_API. "60 behind" = z 60. Sizes in studs, the character is about 5 high.
- **Joke a to b.** In the Card row of a Legendary: a small joke that plays once after Settle, see rule 4.
- **Meshes in view at the fullest moment.** Estimate without flying pieces. Counted as seen by a wide shot: 87 at quality 3 (56 plates, 2 floor discs, 5 of 12 sky pieces, 16 of the character, 8 of the egg) and 48 at quality 1 (18 plates, see the wishes), plus giant, kit and props. At the Pop the pet and the pieces of the shell add about 22, the narrower lens takes about as many plates out of the picture. Limits: 150 and 110.
- **Domes.** "`A` to `B`" = colour at the zenith to colour at the horizon. The colours of a main `dome` stand in the brief and in `briefs.json`.

## What holds in every show

1. Until `TierHint` every light has a colour of the world or white. TierHint comes exactly once per tier; the text says where it sits.
2. A Secret looks like a Legendary up to the moment where the Legendary light would come. It does not come; the world breaks open once more instead. It is a real surprise, nothing on the way hints at it, and nothing says that a lower result was "nearly" more.
3. Pop to Card is shared (black shape, climb of the true odds, eyes). The show only sets place, camera and mood; `Black shape and joy` says which. No counter for pets without a roll.
4. Card, pet movement and cheer start together, so nothing else happens there. **One small joke may follow, once, between Card + 1.2 s and Card + 3.0 s, never before Settle.** A tap ends it like everything else, Settle does not wait for it, and the picture must also be complete without it. After it only calm loops go on.
5. At the hit one `ctx:Flash` of at most 0.5, or none (Rare, Mythic, Abyssal, Divine, Patrik: none). In the Creator show the flash is the snapshot. No other flashes anywhere.
6. **No sky falls in pieces.** `Kind = "Fall"` exists in the API and the sample shows it, these shows do not use it. The real sky has no pieces, and the 12 pieces of a dome would look the same in every egg. Where the old sky is torn, runs or drops, an own near layer does it in front of the real sky (paper strips, a cloth, drips, pixels, a spiral), and the sky behind it changes with `Fade`. No painted copy of the afternoon sky: the player would see the change (the game runs at ClockTime 15.7 with atmosphere).
7. A dome is there one at a time, two only during a change. The second one of a show belongs to its Secret and is loaded with it.
8. Dark near things frame the picture left and right in every wide shot (kit pieces at 8 to 12 studs beside the camera, dark tint), the giant stands behind in the haze colour of the dome.
9. Giants are built from big simple parts, each its own colour: dark below, light at the edge, one bright spot. Most of them only slide, turn and blink.
10. Quality 1 and reduced motion keep story, light, hint, hush and hit. Only number, distance and movement get less. Speech and sound stay.
11. Upright phone: everything that a beat is about is within 3 studs of the middle line; giants read by their middle.
12. Nothing here may look like one of the clips: no galaxy that turns into a hole and breaks like glass, no fish that swallows the player, no wings in six colours, no slash with an eye behind it, no pair of white and dark titans, no web of lightning, no clock gate in the sky, no seasons in sectors.
13. The Secret rows of an egg are written for any pet. When the best pet is one of the four secret ones (today always), the egg's show ends in its hush with the closed egg in its hidden world. The Pop is the entrance of the secret pet, it opens the shell (sections 21 to 24, from Pop - 0.4 s to Settle). The Pop rows marked "only for another pet" do not play then. There is exactly one `ImpactBig` in the whole show and it belongs to the pet.
14. At `TierHint` the set gets 25 % darker for 0.3 s and comes back. This matters most where the world has a colour near a tier light: Stellar (pink), Legendary (warm gold), Neon (cyan).
15. The tiny sound at the biggest moment is a trick that works once. Only Void (plop), Brainrot (squeak) and the Kapustochka Emperor (pip) use it.
16. The picture never turns fast: no full turn of the camera, roll at most 15 degrees, at most one cut in a Common. If something must spin, the set spins and the camera stands.
17. There is one character. No second copy of him, no mirror, no reflection: the stage is painted meshes.

## Wishes to the engine

Each has a fallback, so nobody has to wait.

| Wish | For | Without it |
|---|---|---|
| Weak phones: the floor as 18 plates and one flat ring (today `SMALL_GROUND` 40 keeps all 56, about half of the budget of 110) | all | the show sends the outer plates away with the takeover (`Rest = "Gone"`, `Keep` 18) and gives `Far` the colour of the floor |
| A second, very large copy of the avatar with his face | Cosmic, Secret | one giant hand and his shadow, as written |
| Set pieces of the running show readable for the `Stage` of a secret pet | Secret Phonk Sovereign | the pet brings four `fx_cube` bars per side |
| `Stage` of a pet may set beats before `from` (0.4 s) | all secret pets | the egg's own show dims the light and the pet begins at the Pop |
| The floor turns as one piece | Brainrot, Chrono Secret | the show turns `ctx.World.Plates`, set and egg together in a `ctx:Loop` through `Add` |
| Camera path fixed for upright pictures (`Cam:Key` with a second eye for narrow screens) | Legendary aisle | the shared narrowing of the lens |

# The shows

## 1. Common: Cloud Egg, "The sneeze"
> The soft hills on the horizon turn out to be a sleeping face, and the feather is flying straight at its nose.
- **Feeling:** cosy, then helpless giggling. **From the clips:** lesson 2 and 4: a feather is the smallest possible beginning, a face made of hills the biggest possible end.
- **Pop / Card / Settle:** Common 1.85 / 2.40 / 2.80 · Rare 3.50 / 4.50 / 5.10 · Legendary 6.00 / 7.80 / 8.90 · Secret 9.80 / 12.40 / 13.50
- **Ordinary and the wrong thing:** Afternoon on the plaza, the egg sleeps with its nightcap on. One white feather comes down out of a sky without a bird.
- **Takeover:** When the feather touches the nose, dawn clouds swell up over the horizon behind the egg and close above us (Iris, Back, angle 0, 0.45 s). The plates hop away from the egg in a wave and come down as mattresses: cream `#FFF3DC`, blush `#FFD9C2`, pale blue `#B9D2FF`.
- **The giant:** **The Sleeper**, `giant_sleeper`: a face lying on its back, 120 wide, 34 high, 70 behind the egg. Before it moves you take it for three cloud hills: cheek, nose, cheek, with a nightcap as a far mountain. It breathes (chest hill up 3 %, 2.4 s), the nose twitches, lids stay shut the whole show. Parts `cheekL cheekR nose browL browR lidL lidR mouth cap captip`.
- **Hush and hit:** The breath is held: every cloud, feather and star hangs in the air pulled towards the nose, 0.5 s without any movement. Then the sneeze: a wall of clouds blows from the back to the front and past us, the sky is suddenly wide and clean.
- **Black shape and joy:** Quiet blue morning after the sneeze, clouds far apart. The pet stands with ruffled fur, the character wipes his face with his arm, two pillows land.
- **Way out:** Cloud puffs (`fx_cloud`, cream to pale blue) drift together and part like a curtain of steam.
- **Domes:** `dome` clouds: colours of the brief; `dome_dream` clouds: `#2B3A7A` to `#7F8CD0`, only Secret.
- **Own models:** giant `giant_sleeper`; props `prop_pillow`, `prop_moon_lamp`; only Secret `prop_dream_moon`. **Kit and shared:** `w_cloudbank` (9 around, 24 to 40 out), `w_moon`; `fx_feather`, `fx_cloud`, `fx_star4`.
- **Quality 1:** 4 cloud banks, no pillow copies. **Reduced motion:** camera stands at the first eye, plates only change colour, sky fades in 0.6 s, clouds fade instead of flying past.
- **Meshes in view at the fullest moment:** quality 3 about 112, quality 1 about 64. Pull-back of the Legendary: giant 10, cloud banks 9 (4), pillows 4 (none), lamp 2
- **Upright phone:** Nose of the Sleeper exactly behind the egg: it alone reads as a face with the two lids; cheeks may be cut off.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The egg sleeps, its chest swells and sinks once | (4.5, 3.2, -11) > (0.3, 2.3, 0), 38, slow drift in | Stand, looks at it | Birds, Breath |
| all | 0.28 | One white feather comes down out of the empty sky, very near to us | stays | ActLook follows the feather | WhooshSoft quiet |
| all | 0.65 | It lands on the nose, the nose twitches twice | stays | bends down to it, own pose with hands on his knees | SneezeBuild |
| all | 0.90 | Takeover: clouds climb, plates hop into mattresses | back and up to (4, 4.6, -13), 44 | StepBack, wobbles on his mattress | CloudPuff three times, WhooshSoft |
| Common | 1.40 | "Ah": the egg swells to 1.40, near puffs are pulled in. TierHint in the moon lamp | push to (2.6, 2.8, -9), 38 | Brace | Breath, higher |
| Common | 1.65 | Held breath | stays | shoulders up, both hands over his ears | silence |
| Common | 1.85 | **Pop**: the egg sneezes itself open, cap shot straight up, pet jumps | kick back to (0, 3.4, -13) > (0, 2.7, 0), 34 | CoverEyes, then Cheer at 2.10 | Sneeze, CloudPuff |
| Rare | 1.40 | The same "ah", but it comes to nothing. The egg smacks its lips, the feather floats up again | push to (2.6, 2.8, -9), then tilts up after the feather | Brace, then lets his arms sink | Breath, BalloonLeak very quiet |
| Rare | 2.15 | The middle hill behind the egg lifts: it is a nose. It sniffs, the mattresses slide a hand towards it | low (3.4, 1.8, -10) > (0, 6, 40), 46 | turns round slowly, LookUp | GiantPurr, WindGust |
| Rare | 2.90 | TierHint in the light between the hills. Clouds stream to the nose | back to (3, 3, -11) > (0, 3, 0), 40 | Brace, leans against the pull | SneezeBuild |
| Rare | 3.25 | Held breath | stays | one hand on the egg | silence |
| Rare | 3.50 | **Pop**: egg and hill sneeze at the same time, pet slides out on a cloud | kick back to the end view | CoverEyes, is pushed back half a stud | Sneeze, WindRush |
| Legendary | 1.40 | As Rare: false alarm, the feather floats off to the back | follows the feather through the air, (2, 5, -6) > feather, 40 | shades his eyes with one hand | Breath, WindLoop |
| Legendary | 2.60 | Pull-back and up: three hills, a cap, two lids. The whole horizon is a face. The feather lands on its nose | Flow to (5, 7, -24) > (0, 12, 60), 50 | tiny in front of it, StepBack | GiantPurr, ChoirSwell |
| Legendary | 3.70 | The Sleeper breathes in: clouds, day light and pillows are pulled over our heads to the back. At 4.80 TierHint between its brows | slides 4 studs with the wind, (3, 2.2, -9) > (0, 8, 60), 46 | dug in, feet slide through the mattress | WindRush, Riser3, SneezeBuild |
| Legendary | 5.50 | Held breath: clouds, feathers and stars hang pulled towards the nose | stays | flat on his stomach, holds on to the egg | silence, one Heartbeat |
| Legendary | 6.00 | **Pop**: the sneeze. A wall of clouds runs over us, the egg opens in it | kick back to (0, 3, -15) > (0, 4, 0), 38 | tumbles once, sits up | Sneeze, BigHit, CloudPuff |
| Legendary | 7.80 | **Card.** The clouds sail far apart. **Joke 9.10 to 10.60:** the giant pulls the nearest cloud bank over its nose like a blanket, and from the character comes a tiny "tchi" | end view | Cheer; in the joke one tiny jerk forward, hands on his knees | GiantPurr, Sneeze small and high |
| Secret | 1.40 | As Legendary up to the breath, but no light comes and no sneeze. The Sleeper breathes out, turns over by a hand and dreams: out of the tip of its nightcap grows a bubble, blue as the night | as Legendary to 4.80, then up along the cap | slides, stops, LookUp | WindRush, Breath deep, StretchCreak soft |
| Secret | 4.70 | The bubble sinks down to us, as big as a house, and takes egg and character in as softly as a pillow | goes in with them, (3, 3, -13) > (0, 5, 0), 44 | reaches a finger through its skin, floats up, Fly | BubblesRise, HushIn |
| Secret | 5.60 | **Hidden world**: inside the dream. Deep blue, mattresses float, a huge moon rises that wears the egg's own sleeping face and nightcap | (4, 2.4, -14) > (0, 16, 60), 46 | floats, lands softly, LookUp | MusicBoxNote, Choir |
| Secret | 7.70 | The same feather comes down in front of the moon. TierHint as a thin ring round the moon | slow push | points at it with both hands | FairyDust |
| Secret | 8.60 | Moon and egg say "ah" together, stars are pulled in | (2.6, 2.6, -10) > (0, 5, 0), 40 | Brace | SneezeBuild lower, SneezeBuild |
| Secret | 9.35 | Held breath | stays | both hands in front of his face | silence |
| Secret | 9.80 | **Pop**, only for another pet: the moon sneezes in three crescents, stars rain, egg opens | back to the end view | RaiseArms, stars fall on him | Sneeze, ImpactBig, GlassChime |

## 2. Rare: Emerald Sky Egg, "The Bloom"
> You stand on a plant that shoots through three layers of clouds, and at the top a flower as wide as the sky opens for you.
- **Feeling:** the stomach drop of a very fast lift, then sunlight. **From the clips:** lesson 5 and 6: the ground is the vehicle; the camera only shows how high we are when the ride is already over.
- **Pop / Card / Settle:** Common 1.90 / 2.50 / 2.80 · Rare 3.60 / 4.70 / 5.30 · Legendary 6.20 / 8.10 / 9.00 · Secret 10.10 / 12.70 / 13.70
- **Ordinary and the wrong thing:** The egg stands on the plaza like a dropped bulb. Then a small green sprout pushes out of the joint in front of the character's foot, looks left, looks right.
- **Takeover:** He bends down to it, it shoots past his nose: green runs out over the plates, they lift and float as a round lawn (`#2FBF71`, `#C9F6CF`), and a clear summer sky sweeps once round the horizon, starting where the sprout stands (Sweep, angle 150, 0.5 s).
- **The giant:** **The Bloom**, `giant_bloom`: seven coral petals, each 45 long, and a cream heart, 130 wide when open, 60 behind the egg and 20 above us. Closed it hangs over the clouds like a coral tower. It opens like an eye in slow motion, one petal after another within 0.5 s. Parts `petal1` to `petal7`, `heart`, `cup`.
- **Hush and hit:** At the top the lift stops. For 0.5 s nothing weighs anything: character, egg, leaves and drops hang a hand above the grass. Then the petals fold open without a bang, pollen rolls out as one soft ring.
- **Black shape and joy:** Warm light above the clouds, dome tint `#FFE6C0`. Pollen sinks. The pet stands on the grass in the middle of the flower light, the character lies on his back in the lawn for a moment.
- **Way out:** Coral and cream petals (`fx_petal`) fall thicker and thicker until they are the picture, a gust takes them.
- **Domes:** `dome` clear: colours of the brief.
- **Own models:** giant `giant_bloom`; props `prop_stalk_piece`, `prop_rain_cloud`, `prop_bean_flower`; only Secret `prop_giant_blanket`. **Kit and shared:** `w_tree_round` (8), `w_grass` (14), `w_island` (5), `w_cloudbank` (3 rings of 6 that pass us), `w_hand` in a garden glove; `fx_leaf`, `fx_drop`, `fx_petal`.
- **Quality 1:** Two cloud rings of 3, no islands. **Reduced motion:** no ride; the clouds sink slowly past a standing camera and the plates stay flat.
- **Meshes in view at the fullest moment:** quality 3 about 136, quality 1 about 68. The Bloom above the lawn: giant 9, trees 8 (2), grass 14 (4), cloud ring 6 (3), stalk 4. The islands are gone by then
- **Upright phone:** The stalk is the middle line; from the Bloom the heart and the three upper petals must be enough.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The egg lies there like a bulb, one husk leaf nods in the wind | (4, 2.2, -10) > (1, 1, -2), 36 | Stand, bends towards the egg | Birds, Leaves quiet |
| all | 0.28 | A small green sprout pushes out of the joint in front of his foot and looks left, then right | stays | sees it, lifts his foot | Plop, StretchCreak quiet |
| all | 0.65 | It waves at him. He bends down | push to (3, 1.6, -8) | Crouch, one finger out | Wobble |
| all | 0.90 | Takeover: it shoots up past his nose, lawn and summer sky run round the horizon | tips up with the sprout to (3, 3, -12) > (0, 4, 0), 44 | falls on his behind, Sit | SlideWhistleUp, Leaves, SkyTurn |
| Common | 1.40 | The husks let go two by two. TierHint in the bean flower under the egg | (2.4, 3, -10) > (0, 2.6, 0), 38 | up on his knees | StretchCreak |
| Common | 1.70 | The lawn drops a hand and floats, everything is light | stays | lifts off by a finger | HushIn short |
| Common | 1.90 | **Pop**: a coral flower opens round the egg, the pet jumps out of it | glides to the end view | RaiseArms, Cheer at 2.20 | CandyPop, Leaves |
| Rare | 1.40 | The lawn jerks once like a lift, and goes up. Trees and plaza grass sink away below | stays with the lawn, (3.4, 3, -12) > (0, 3, 0), 44 | Brace, then looks over the edge | GrowLoop, WindRush |
| Rare | 2.30 | Straight through one layer of clouds, drops on the lens edge | tips up (2, 1.4, -10) > (0, 12, 10), 48 | one arm over his head | WindGust, CloudPuff |
| Rare | 2.95 | TierHint shines down from above, a coral petal tip hangs into the picture | back down to the egg, 40 | LookUp | HarpGliss |
| Rare | 3.30 | The lift stops, all things hang | stays | floats, arms out | HushIn |
| Rare | 3.60 | **Pop**: a flower as big as the lawn opens under them, the pet slides down a petal | rises to the end view | Land, Cheer | ImpactBig soft, Twinkle |
| Legendary | 1.40 | As Rare, but it gets faster: first layer, second layer, neighbours' islands rush down | as Rare, lens opens to 50 | lies flat, holds on to the grass | GrowLoop, FallWind |
| Legendary | 3.10 | Third layer. Golden evening above it, and a coral tower that hangs in the sky | out to (7, 2, -20) > (0, 30, 60), 50: he is a dot on a green coin | kneels, LookUp | ChoirSwell |
| Legendary | 4.10 | The tower bends down to us and looks, curious, without a face. At 4.90 TierHint runs along the petal edges | slow push, tilts with it | reaches up, Reach | GiantMoan friendly and high, HarpGliss |
| Legendary | 5.60 | The lift is empty: everything hangs | (3, 2, -11) > (0, 4, 0), 40 | floats on his back, swims one stroke | HushIn |
| Legendary | 6.20 | **Pop**: seven petals unfold over the whole sky, the pet rises in the light of the heart | slow back to (0, 2.6, -17) > (0, 7, 0), 42 | lands on his feet, arms wide | BowedSwell, BigHit soft |
| Legendary | 8.10 | **Card.** Pollen sinks through the light, one last petal sails down into the grass beside the pet | end view | Cheer, then holds his hands into the pollen | Twinkle, Birds quiet |
| Secret | 1.40 | As Legendary; the tower bends down, but instead of the light a shadow falls on it | as Legendary to 4.90 | LookUp | GrowLoop, FallWind |
| Secret | 5.20 | A gardener's glove as big as a house comes down, takes the stalk between two fingers and plucks us | shakes softly, (6, 4, -18) > (0, 14, 20), 50 | hugs the egg | StretchCreak, Pop, WindRush |
| Secret | 6.20 | **Hidden world**: a picnic of giants above the clouds, checked blanket up to the horizon, a cup like a tower. We lie on the blanket | high (0, 22, -26) > (0, 2, 6), 46, sinks to (3, 3, -12) | rolls off, stands up very small | FabricSlide, Birds deep and slow |
| Secret | 7.50 | The glove counts on its petals: one, two, three, four, five. Each lands beside us like a sail, each bigger than the last; the fifth covers the egg like a blanket. TierHint shines through it | side to side with each petal, then back to the egg | follows them with his head, is lifted a hand by the wind of the fifth | SnowImpact soft five times, each deeper, HarpNote on the last |
| Secret | 9.60 | The glove folds its fingers and waits. The blanket breathes. Pollen hangs | stays | holds both thumbs | HushIn |
| Secret | 10.10 | **Pop**, only for another pet: the fifth petal lifts by itself, the pet has been under it all the time and grows | back to the end view | Jump with both arms up | GlassChord, ImpactBig |

## 3. Festive: North Pole Egg, "The Nutcracker"
> You pull a ribbon that hangs out of the sky, and the whole sky is wrapping paper.
- **Feeling:** Christmas morning, five in the morning, much too awake. **From the clips:** lesson 9 turned round: the ordinary world is the wrapping, and we tear it ourselves.
- **Pop / Card / Settle:** Common 1.95 / 2.55 / 2.80 · Rare 3.70 / 4.80 / 5.40 · Legendary 6.00 / 7.90 / 9.00 · Secret 10.00 / 12.60 / 13.70
- **Ordinary and the wrong thing:** The parcel egg stands on the plaza. Above it a red ribbon end comes down out of the blue sky and swings in front of the character's face.
- **Takeover:** He pulls. Eight strips of sky-blue wrapping paper with a fine pattern of white stars, each as high as the picture, tear off in front of the real sky and fall towards us, one after the other from the middle outwards (0.5 s). Behind them the sky has changed (Fade): a warm dark room at night, firelight from below. The plates flip over and are floorboards (`#8A5230`, `#6B3A22`); we are as small as toys. Nobody sees the paper before the ribbon is pulled: the strips stand up with the first crease at 0.65.
- **The giant:** **The Nutcracker**, `giant_nutcracker`: a painted wooden soldier, friendly round eyes, white wool beard, jaw with a lever. His size is the tier: knee-high in a Common, twice the character in a Rare, house-high from Legendary on, where he kneels so that his head (26 wide, 30 high) stands behind the egg. Parts `head hat beard jaw browL browR eyes lever body armL armR handL handR`.
- **Hush and hit:** All lights on the tree look down, the fire holds still, the open jaw waits above the egg. Then one bite: a single dry crack, and the jaw stops exactly on the pet.
- **Black shape and joy:** Firelight and slow snow outside a window. Paper strips lie around like autumn leaves. The pet stands on the lower row of teeth as on a balcony, then on the floor.
- **Way out:** Scraps of wrapping paper (`fx_confetti`, red, pine green, cream) cover the picture and are torn away from the middle.
- **Domes:** `dome` embers: firelight from below, few sparks; `#2E1A14` to `#8A5230`; `dome_snow` clear: `#17173A` to `#4A5FA8`, snow night, only Secret.
- **Own models:** giant `giant_nutcracker`; props `prop_ribbon_end`, `prop_paper_strip` (8 copies), `prop_ornament`, `prop_fire_glow`, `prop_window`; only Secret `prop_box_wall`. **Kit and shared:** `w_tree_pine` (one, 60 high, 50 behind, turned dark; two more as edges), `w_hand` in a wool mitten (2), `w_moon`; `fx_confetti`, `fx_snow`, `fx_ring_thick` as tree baubles.
- **Quality 1:** One tree, its lights as 3 rows in one mesh each, 6 paper strips; in the Secret one mitten instead of two. **Reduced motion:** strips fade away instead of falling, plates change colour, the bite is a cut from open to shut.
- **Meshes in view at the fullest moment:** quality 3 about 133, quality 1 about 68. The kneeling Nutcracker: giant 13, trees 3 (1), baubles 24 (3 rows), window, fire and ribbon 3. Secret: two mittens 32 (one, 16), box walls 4
- **Upright phone:** Head, eyes and jaw in the middle carry it; tree and fire may be outside.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The parcel stands in the sun, its bow trembles in the wind | (4.2, 3, -11.5) > (0.8, 3, 0), 38 | Stand, walks a finger along the bow | Birds, SleighBells very quiet |
| all | 0.28 | A red ribbon end comes down out of the blue and swings in front of his face | stays | ActLook up along the ribbon | SleighBells one hit, FabricSlide |
| all | 0.65 | He takes it and pulls. A crease runs through the sky from the ribbon upwards, the light of eight paper strips fades in over the blue | push in 1 stud | Reach, then a pull with the whole body | StretchCreak |
| all | 0.90 | Takeover: the strips tear off and fall, boards flip out from under him | swings up to (4, 4.4, -13), 46 | stumbles back with a metre of ribbon in his hands | SkyTear, PaperFold, WoodTock run |
| Common | 1.45 | A knee-high nutcracker marches up to the egg. TierHint in the five lowest baubles | low (2.6, 1.8, -9) > (0, 1.8, 0), 36 | Crouch, curious | WoodTock four steps |
| Common | 1.75 | He opens his jaw at the ribbon | stays | holds his breath | silence, FireLoop low |
| Common | 1.95 | **Pop**: bite into the ribbon, bow flies open, lid springs, pet jumps | up to the end view | claps his hands, Cheer at 2.25 | WoodTock hard, CandyPop |
| Rare | 1.45 | The little one marches up, bites, and breaks a tooth. He looks at us, ashamed | as Common | shrugs | WoodTock, Click |
| Rare | 2.20 | Steps. His big brother comes, twice as high as the character, and salutes | (4, 2, -12) > (0, 4, 3), 44 | salutes too | HeavyStep three times, TrumpetCall |
| Rare | 3.00 | He bends over the egg, TierHint climbs half the tree | push to (3, 2.6, -10) > (0, 3, 0), 38 | StepBack | SleighBells |
| Rare | 3.40 | Jaw open, wait | stays | bites on his fingers | silence, FireLoop low |
| Rare | 3.70 | **Pop**: the bite, the pet drops out of the lifted lid | end view | Jump | ClamSnap, CandyPop |
| Legendary | 1.45 | The little one breaks a tooth, the big brother too. Both look up at the same time | as Rare, quicker | looks up last | WoodTock, HeavyStep |
| Legendary | 2.85 | What we took for the dark tree trunk behind us is a boot. The floor trembles, he kneels down: hat, eyes, beard slide into the picture | tilts up from (3, 1.4, -12), 50, then back with his head to (5, 5, -20) | StepBack between his fingers | HeavyStep slow, StonePlates, SlabDrop |
| Legendary | 4.30 | He puts the egg on his lower teeth. The character runs to the lever. TierHint climbs the tree up to the star | (4, 5, -15) > (0, 6, 6), 44 | ActMove to the lever, Reach | SleighBells rising, Crank |
| Legendary | 5.50 | Everything looks at the egg | slow push | hangs on the lever | silence, FireLoop low |
| Legendary | 6.00 | **Pop**: he lets himself fall, the jaw bites once, paper and light fly, the jaw lifts with the pet on it | short nod, then (0, 5, -16) > (0, 4.5, 2), 38 | swings on the lever | BigHit, ClamSnap, CandyPop |
| Legendary | 7.90 | **Card.** The tree lights burn on. **Joke 9.20 to 10.60:** the giant salutes so smartly that his beard falls off | end view | Cheer; in the joke he holds the beard in front of his face | WoodTock, Plop |
| Secret | 1.45 | As Legendary up to the lever, but it does not move: the whole room does | as Legendary to 4.30 | pulls, looks at us | WoodTock, HeavyStep |
| Secret | 5.30 | The ceiling opens along four edges: we were in a box in a box | straight up from (1, 1.5, -8) > (0, 40, 10), 50 | LookUp, arm over his eyes | JarLid slow, PaperFold |
| Secret | 6.10 | **Hidden world**: a snow night as big as a sky, two wool mittens hold our box, flakes as big as plates sail in | back to (6, 8, -24) > (0, 16, 40), 50 | turns in a circle, catches a flake | Choir, WindLoop, SnowImpact soft |
| Secret | 7.50 | A mitten lifts the parcel by its bow and shakes it gently at an ear we do not see. TierHint inside it, through the quilting | follows it up and down | follows with his head | SleighBells, StretchCreak |
| Secret | 9.50 | It is set down in the snow. The mittens wait, folded | (2.6, 2.6, -11) > (0, 2.6, 0), 38 | folds his hands the same way | silence |
| Secret | 10.00 | **Pop**, only for another pet: the ribbon runs off by itself all the way to the horizon, four walls fall outwards, the pet grows | end view, 2 studs further back | Jump, then falls into the snow | FabricSlide long, ImpactBig, ChimeNote |

## 4. Epic: Storm Volt Egg, "The clap"
> Two hands made of storm play the plaza like a drum, and then the light goes out.
- **Feeling:** standing in front of the speakers one second before the drop. **From the clips:** lesson 7: the hush is a real blackout, and the hit is a clap as wide as the sky behind the egg.
- **Pop / Card / Settle:** Common 1.90 / 2.45 / 2.80 · Rare 3.60 / 4.60 / 5.20 · Legendary 6.20 / 8.00 / 9.00 · Secret 10.20 / 12.70 / 13.80
- **Ordinary and the wrong thing:** Blue sky, the capsule egg hums. A raincloud as big as a fist floats in at chest height, stops above the egg and drums on it with two drops.
- **Takeover:** He holds a hand under it and it drums on his palm. The beat runs out through the floor as a ring: plate after plate jumps, splits off and is the skin of a drum, cream `#FFF1CC` and bone `#E6D8B8`, volt-green light in the gaps (`#DFFF4F`, Rest Broken). Where the ring reaches the horizon, petrol clouds stand up all round like people in an arena and close above us (Iris, Horizon, 0.5 s; `#16343A` to `#8FB8A0`). No bolt ever comes out of this sky: all light comes from below and from the palms of the hands.
- **The giant:** **The Drummer**, `giant_cloud_hands`: only two forearms and hands of storm cloud, each hand 28 wide, that come out of the cloud wall 40 behind the egg. Built on the joints of `w_hand`, skin of round cloud lobes, volt-coloured light in the palms. They tap, drum with flat palms, wait, clap. No body, no face. The clap happens 40 behind the egg at height 18: in the picture just above egg and pet, finger tips below the upper edge. Parts per hand `arm palm f1a f1b f2a f2b thumb`.
- **Hush and hit:** Blackout: the light goes down over 0.35 s, rain and hum are gone, only the core of the egg beats twice. Then both hands clap behind the egg, the rain stands still in the air as a ring round their palms and is thrown forward over egg and player.
- **Black shape and joy:** Rain stops, the wet skins shine, single plates still nod to a beat. The storm glows from inside like a lamp shop.
- **Way out:** Fat cartoon bolts (`fx_bolt`, volt yellow, violet, white) slam in from left and right like the teeth of a zip and open again.
- **Domes:** `dome` storm: colours of the brief; `dome_root` storm: turned upside down, `#120D2B` to `#7434F2`, only Secret.
- **Own models:** giant `giant_cloud_hands`; props `prop_lightning_rod`, `prop_speaker_tower`, `prop_drum_stick`; only Secret `prop_spark_leaf`. **Kit and shared:** `w_cloudbank` (7, dark, upper edge), `w_tower` (9, equaliser on the horizon), `w_hand` as measure; `fx_drop`, `fx_note`, `fx_ring`.
- **Quality 1:** 2 towers, no cloud banks, 20 drops. **Reduced motion:** plates do not move, they light up on the beat; no cuts, one view; the light sinks over 0.5 s.
- **Meshes in view at the fullest moment:** quality 3 about 129, quality 1 about 69. Drum solo: giant 14, towers 9 (2), cloud banks 7 (none), rods 3
- **Upright phone:** Both hands come together in the middle; the rods stand left and right behind the egg within 3 studs.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The capsule hums in the sun, its coils turn a step | (4, 3.4, -11) > (0.4, 3, 0), 38 | Stand, nods to the hum | NeonHum very quiet |
| all | 0.28 | A raincloud as big as a fist floats in at chest height, stops above the egg and drums on it with two drops: tip, tip | stays | looks at it, looks at the blue sky | WaterDrop twice, RainLoop very quiet |
| all | 0.65 | He holds his hand under it: tip, tip on his palm | push to (3.4, 3, -9.5) | Reach, palm up | WaterDrop |
| all | 0.90 | Takeover: the beat runs out through the plates, they are drum skins, petrol clouds stand up round the horizon | falls back to (4, 4, -13.5) > (0, 4, 0), 46 | ducks, Crouch | TempleDrum, StonePlates, ThunderRoll low |
| Common | 1.40 | Two beats, the rods load from below. TierHint on the tip of the first rod | glides to (-3, 2.4, -10) > (0, 2.4, 0), 38 | nods along | Kick twice |
| Common | 1.65 | The light sinks to 60 % over 0.25 s, the core beats once | stays | stands still | Heartbeat |
| Common | 1.90 | **Pop**: the little cloud claps two hands no bigger than leaves, light is back over 0.35 s, pet drops in | cut to the end view, the only cut | jumps back, Cheer at 2.15 | Applause one clap, BassDrop, PhonkCowbell |
| Rare | 1.40 | Two beats, the light does not sink. A shadow with five fingers lies on the clouds | glides to (-3, 2.4, -10) | LookUp slowly | Kick twice, ThunderFar |
| Rare | 2.20 | One giant finger taps the horizon: a wave runs through the plates and lifts everybody | (3, 2, -13) > (0, 8, 30), 48 | is thrown up a hand, Land | TempleDrum, StonePlates |
| Rare | 2.90 | It taps again. Light springs from the skins up two rods, TierHint on their tips | cut (4, 2.6, -10) > (0, 3, 0), 38 | CoverEyes | TempleDrum, Charge |
| Rare | 3.30 | Blackout, the core beats | stays | outline, arms half up | Heartbeat |
| Rare | 3.60 | **Pop**: finger snap, the drop, the pet slides through the splashing water | cut to the end view | RaiseArms on the beat | Clapper, BassDrop, PhonkBeat to 4.90 |
| Legendary | 1.40 | Finger taps as in Rare, but both hands come out of the ceiling | cuts as Rare | StepBack | TempleDrum, ThunderFar |
| Legendary | 2.70 | Drum solo: left, right, left-left, right. Every hit is one view, plates and skyline jump like an equaliser | hard cuts, one per hit: (5, 2, -14), (-6, 6, -16), (0, 14, -12) down on the plates, 46 | jumps from plate to plate, own pose with bent knees | TempleDrum, Kick, StonePlates, RiserLong |
| Legendary | 4.80 | The hands go up out of sight. TierHint: all three rods, light runs up them | (3, 1.6, -11) > (0, 14, 20), 50, rises | LookUp, waits | Charge, Riser3 |
| Legendary | 5.60 | Blackout, two heartbeats, one raindrop | stays, black | outline, does not dare to move | Heartbeat twice, WaterDrop |
| Legendary | 6.20 | **Pop**: THE CLAP behind the egg. Light leaves the palms, the rain stands as a ring and flies forward over us, the pet drops with the beat | cut to (0, 3, -16) > (0, 5, 0), 42 | blown on his back, gets up dancing | BigHit, BassDrop, PhonkBeat to 8.90 |
| Legendary | 8.00 | **Card.** Single skins still nod to the beat. **Joke 9.30 to 10.70:** one huge finger comes back down, very carefully, and taps a triangle as big as a teacup: "ting" | end view | Cheer; in the joke he freezes, points at the finger | HandBell |
| Secret | 1.40 | As Legendary; the hands go up, but the clap hits the floor instead: plates tip, we fall through the drum | as Legendary to 4.80, then turns with him | Fall | TempleDrum, SlabDrop deep, FallWind |
| Secret | 5.70 | **Hidden world**: the underside of the storm. Rain falls upwards, the city hangs from the sky, one seed of light lies in the wet floor | (4, 3, -14) > (0, 6, 0), 46, upright again | lands on his feet, holds a hand out: drops leave it | HushIn, RainLoop backwards in pitch, GlassHarp |
| Secret | 6.70 | The seed grows a tree of lightning: trunk, branches, twigs, each bolt stays and glows. 60 high | back and up to (6, 5, -22) > (0, 24, 20), 50 | steps back in time with the branches | ElectricZap rising, NeonHum, Choir |
| Secret | 8.40 | It gets leaves of sparks. TierHint runs from the roots to the last twig | slow tilt up | touches the trunk, springs back a hand, touches it again | PowerUp, ChimeNote |
| Secret | 9.65 | The tree goes out twig by twig, down to one spark over the egg | down to (3, 2.6, -11) > (0, 3, 0), 40 | breathes out | NeonHum falling, Heartbeat |
| Secret | 10.20 | **Pop**, only for another pet: the spark lands, all leaves light up at once and fall as rain, the pet floats out of them | end view | RaiseArms, turns in the light | ImpactBig, BassDrop, HarpGliss |

## 5. Brainrot: Sigma Brainrot Egg, "The duck"
> Every time you look away the rubber duck is bigger.
- **Feeling:** trying not to laugh in class. **From the clips:** lesson 10 all the way through: the giant is the joke, and the joke gets a bigger set than any monster.
- **Pop / Card / Settle:** Common 1.80 / 2.35 / 2.75 · Rare 3.60 / 4.60 / 5.20 · Legendary 6.30 / 8.10 / 9.00 · Secret 10.00 / 12.60 / 13.70
- **Ordinary and the wrong thing:** Plaza, afternoon. The egg in sneakers taps its foot. Then a small orange rubber duck stands next to it. It was not there a moment ago. It looks straight ahead.
- **Takeover:** He looks at the duck, at us, at the duck. In that second the sky behind him is a wall of turquoise tiles (Fade, 0.4 s, nobody comments on it) and the plates have flipped to a kitchen floor in cream and teal (`#FFF6DC`, `#17B8A6`). A fridge walks past in the back.
- **The giant:** **The Duck**, `giant_duck`: smooth rubber duck in warm orange `#FF6B4A` with a cream beak, painted eyes that never move. Palm-sized, then as tall as the character, then as big as a house (60 high, 55 behind the egg), always the same model, always a little closer. It never moves while it is in the picture. Parts `body head beak eyes`.
- **Hush and hit:** **The camera never turns with the kitchen.** Only the floor with everything on it turns like a cake plate, a quarter turn in 0.4 s, and then stops dead in full light: egg, toast, traffic cone and character stand still in the air exactly where they were, one spoon falls, tock, tock, tock. While things pass in front of the duck, it grows. Then the smallest squeak of the game comes out of the biggest duck.
- **Black shape and joy:** Bright kitchen, no shadow of drama. The three melon thirds of the egg lie there like bowls, the pet looks as if it had always been there.
- **Way out:** Question marks (`fx_question`, teal, coral, cream) pop up one beside the other until nothing else is left, and all go "pop" at once.
- **Domes:** `dome` grid: kitchen tiles, joints `#D6F5EA`, colours of the brief; `dome_foam` waves: bath foam `#FFFBE8` to `#9FE3D3`, only Secret.
- **Own models:** giant `giant_duck`; props `prop_junk_a`, `prop_junk_b`, `prop_fridge`, `prop_mixer_whisk`; only Secret `prop_bath_plug`, `prop_duck_row` (one mesh: a whole row of far ducks that bows as one). **Kit and shared:** `w_wave` (6, foam white, Secret); `fx_question`, `fx_bubble`, `fx_cube`.
- **Quality 1:** 6 things in the air instead of 14, no fridge; Secret with 2 real ducks and 4 rows instead of 6 and 5. **Reduced motion:** nothing turns, the kitchen changes in soft fades, the duck simply grows between them.
- **Meshes in view at the fullest moment:** quality 3 about 127, quality 1 about 64. Secret: 6 ducks with moving parts 24 (2), rows 5 (4), waves 6 (2). Legendary: giant 4, things in the air 14, fridge 2, whisk 1
- **Upright phone:** The duck is always exactly behind the egg; beak and eyes fill the narrow picture and are still a duck.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The egg in its sneakers taps its foot. The place beside it is empty | (3.8, 2.8, -11) > (0.6, 2, 0), 38 | Stand, looks at the shoes | SneakerSqueak twice |
| all | 0.28 | It taps again, and beside it stands a small orange rubber duck. Nobody has seen it come | stays | ActLook at the duck | DuckSqueak very quiet |
| all | 0.65 | He looks at us, then back. The duck is one step closer | stays, does not help him | turns his head to us and back | silence of a breath, Fly |
| all | 0.90 | Takeover: tiles for a sky, floor flips to a chessboard, nobody comments on it | stays: (3.8, 2.8, -11) > (0.6, 2.2, 0), 40 | StepBack, looks at the floor | WoodTock, SwitchClunk |
| Common | 1.30 | The floor turns a quarter, 0.35 s; the fridge passes in front of the duck and it is a head higher. TierHint in the joints of the tiles | glides to (0, 3.2, -12.5) > (0, 2.4, 0), 38 | runs on the spot against the floor | BlenderWhirr, Riser |
| Common | 1.65 | Dead stop, a spoon hangs in the air | stays | freezes on one leg | WoodTock twice |
| Common | 1.80 | **Pop**: tiny squeak, the egg falls apart in three thirds, the pet grows out of the middle one | end view | shrugs, Cheer at 2.15 | DuckSqueak, Plop |
| Rare | 1.30 | A quarter turn, dead stop, no squeak. The place of the duck is empty. Nothing happens for half a second | glides to (0, 3.2, -12.5) > (0, 2.4, 0), 38, stands | looks at the empty place | BlenderWhirr, WoodTock, silence |
| Rare | 2.15 | It stands behind him and is as big as he is | slow pan to (3.6, 2.6, -11) > (1.4, 2.6, 0), 36 | notices it slowly, StepBack | Honk, muffled |
| Rare | 2.60 | Another quarter turn, toast and cone lift off. TierHint in the joints | back to (0, 3.2, -12.5), stands | holds on to the duck | VacuumWindUp, BlenderWhirr |
| Rare | 3.25 | Dead stop, all things in the air stand | stays | hangs in the air sideways | WoodTock three times |
| Rare | 3.60 | **Pop**: squeak. All things fall, the pet slides in on a slice of toast | end view | falls on his feet, looks proud | DuckSqueak, Clapper |
| Legendary | 1.30 | Quarter turn, dead stop: the duck is as big as he is. Pause. Quarter turn, dead stop: it is as big as the fridge | glides to (0, 3.2, -13) > (0, 3, 0), 40, stands | tries to catch it with a sudden look | BlenderWhirr, WoodTock, VinylScratch |
| Legendary | 2.80 | It is gone. Slow look round: window, fridge, floor. A shadow falls on us | slow pan with his look, (2, 2.4, -12), 40 | LookUp very slowly | Fly, WoodTock |
| Legendary | 3.70 | The turquoise wall behind the egg was not free, it was behind a duck as big as a house | dead centre and symmetrical, straight back: (0, 3, -25) > (0, 22, 50), 50 | tiny between its shadow and the egg | BassDrop, Honk very deep |
| Legendary | 4.50 | The mixer goes mad: the floor makes one slow half turn in 1 s, half the kitchen flies in rings round the duck. At 5.20 TierHint in every joint of the wall | stands | flies along, sits on the toast | BlenderWhirr, VacuumWindUp, Riser5 |
| Legendary | 5.70 | Dead stop in full light | stays | stands still in mid-air, arms out | WoodTock, WoodTock, WoodTock |
| Legendary | 6.30 | **Pop**: the giant is pressed down by a hair and says the smallest squeak in the world. Everything falls, the pet rises out of the melon | one nod of a hair, end view, 2 studs back | lands in a pile of toast | DuckSqueak tiny, then GlassClonk, Splat, WoodTock |
| Legendary | 8.10 | **Card.** The duck looks straight ahead. **Joke 9.40 to 10.40:** a second squeak, by mistake | stays | Cheer; in the joke he turns to the duck | DuckSqueak |
| Secret | 1.30 | As Legendary, but at the dead stop somebody pulls a plug: floor, tiles and duck run in a whirl down a hole | as Legendary to 5.00, then sinks straight down with the whirl, no roll | Fall, waves | BlenderWhirr, PipeGurgle, ReverseSuck |
| Secret | 5.70 | **Hidden world**: a warm sea of bath foam up to the horizon, and on it ducks, row behind row. All look straight ahead | (4, 4, -18) > (0, 6, 30), 50 | swims to the egg, sits on it | Splash, UnderwaterLoop, one DuckSqueak far away |
| Secret | 7.20 | He looks away for a second. All of them look at us | stands; the ducks turn while a foam hill passes | turns his head and freezes | NeedleDrop, then nothing |
| Secret | 8.10 | The first duck bows, then the row behind it, wave by wave to the horizon. TierHint runs with the wave | rises to (3, 9, -20) | bows too, politely | TempleDrum, Choir quiet, serious |
| Secret | 9.40 | Dead stop: foam, drops and ducks | stops dead, down to (0, 3.2, -13) | in the middle of the bow | WoodTock three times |
| Secret | 10.00 | **Pop**, only for another pet: all squeaks as one chord, the pet grows out of the middle | end view | Cheer in the foam | DuckSqueak as a chord, ImpactBig, BubblePop |

## 6. Legendary: Sunburst Gold Egg, "The sun is brought"
> Your egg's shadow gets up, walks away over the plaza and comes back with the sun.
- **Feeling:** standing in a cathedral when the first light comes through the door. **From the clips:** lesson 6: one long walk behind the character, and only at its end we see what has been pushing the light.
- **Pop / Card / Settle:** Common 1.95 / 2.55 / 2.80 · Rare 3.70 / 4.80 / 5.40 · Legendary 6.40 / 8.40 / 9.00 · Secret 10.20 / 12.90 / 14.00
- **Ordinary and the wrong thing:** Late light on the plaza, the egg throws a long shadow. Then the shadow twitches, gets six legs and walks off alone.
- **Takeover:** It runs to the horizon and pulls the evening behind it like a cloth (Sweep, angle -90, 0.5 s): apricot, rose, violet. Plates sink in two steps and leave an aisle of sandstone (`#E9C9A0`, `#B5622B`), columns rise left and right, sand runs out of the joints.
- **The giant:** **The Scarab**, `giant_scarab`: a stone beetle, lapis blue wing cases with worn edges, 80 wide, 90 behind the egg on the ridge at the end of the aisle. It rolls the sun ball (`fx` sphere, 40 wide, coral `#FF8F7D`) up the ridge with its hind legs, patient like a workman. Parts `body wingcaseL wingcaseR head leg1` to `leg6`, `sun`.
- **Hush and hit:** The beetle stands in front of the sun. Only a thread of light still touches the egg, thin as a hair, sand stops running. Then it steps aside and light arrives: no bang, the whole aisle is lit from back to front in 0.35 s and the fan of blades opens with it.
- **Black shape and joy:** Long warm evening light, dust hangs in it, columns glow at one edge. The pet stands in front of the sun ball, the character shades his eyes with one arm.
- **Way out:** Sandstone blocks (`fx_rock`, apricot, rust, cream) push together to a wall, which runs down as sand.
- **Domes:** `dome` rays: sun low behind the ridge, colours of the brief; `dome_moon` clear: silver night `#2C3558` to `#B9C4D8`, only Secret, no black.
- **Own models:** giant `giant_scarab`; props `prop_sun_blade`, `prop_shadow_beetle`, `prop_sand_fall`, `prop_altar`; only Secret `prop_stone_cat`, `prop_stone_egg`. **Kit and shared:** `w_column` (10 in pairs along the aisle), `w_arch` (1), `w_rocks` (6, dunes), `w_palm` (4, edges); `fx_rock`, `fx_beam`.
- **Quality 1:** 6 columns, no palms, one sand fall. **Reduced motion:** no walk; the light edge still wanders up the aisle, plates stay level, sky fades.
- **Meshes in view at the fullest moment:** quality 3 about 131, quality 1 about 67. The Scarab on the ridge: giant 11, columns 10 (6), arch 1, dunes 6 (none), palms 4 (none), sand fall and altar 4 (2)
- **Upright phone:** Aisle, egg, ridge and sun are one line in the middle; columns only frame.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The egg throws a long shadow over the stone, a leaf rolls through it | (4.6, 5, -11) > (0.8, 0.6, 1), 40, looks down | Stand, looks at the egg | Birds, WindLoop quiet |
| all | 0.28 | The shadow twitches. Legs come out of it, one after the other | stays | looks at the ground | StoneGrind quiet, Flutter |
| all | 0.65 | The shadow gets up and walks past his feet | follows it, tips up | lifts one foot out of its way | TickDry run |
| all | 0.90 | Takeover: evening is pulled round the horizon, steps sink, columns rise | behind him: (2.4, 3, -14) > (0, 3, 6), 44 | turns after it, StepBack | SkyTurn, StonePlates, StoneGrind |
| Common | 1.40 | A finger of light creeps up to the altar. TierHint in the collar of the egg | (2.4, 2.6, -10) > (0, 2.6, 0), 38 | ActLook along the light | GoldShimmer |
| Common | 1.70 | The light thins to a thread | stays | one hand up | CymbalSwell reversed, quiet |
| Common | 1.95 | **Pop**: light arrives, the fan opens blade by blade, the pet jumps out of the collar | end view | CoverEyes, then Cheer at 2.30 | BladeFan, HarpGliss |
| Rare | 1.40 | The light creeps up one side of the aisle, stops at a column, waits. He walks after it | walks behind him, (2.2, 2.8, -13), slow | ActMove, Walk, 3 studs | StoneGrind, WindLoop |
| Rare | 2.30 | Behind the column a small beetle rolls a small sun. It bumps into his foot and goes round it | low (3, 1.2, -9) > (0, 1.2, 1), 38 | Crouch, makes room | StoneRoll, TickDry |
| Rare | 2.95 | It pushes the ball up the altar steps. TierHint in the collar | (2.4, 2.6, -11), 38 | walks beside it, one hand behind the ball | StoneRoll, GoldShimmer |
| Rare | 3.35 | The ball covers the egg, only a thread of light | stays | waits | silence, Sprinkles as sand |
| Rare | 3.70 | **Pop**: the ball rolls over the top, light arrives, the pet drops out of it | end view | Cheer | BladeFan, BrassSwell |
| Legendary | 1.40 | The long walk: columns pass, sand falls run dry, the light goes ahead of him | one shot behind him, (1.8, 3, -15) to (1.8, 2.6, -12), 42, egg always in the middle | ActMove, Walk, touches a column | HeavyStep small, TempleDrum slow, WindLoop |
| Legendary | 3.20 | The ridge at the end moves. It is a back. Six legs as long as columns find their place | tilts up, (2, 1.8, -12) > (0, 20, 80), 50 | StepBack, looks up | StonePlates, BigRumble, GiantMoan |
| Legendary | 4.10 | The Scarab pushes the sun up over the ridge, step by step. At 5.20 TierHint in all three rows of the collar | slow back to (3, 4, -20) > (0, 16, 70), 50 | kneels on one knee | TempleDrum, BrassSwell, ChoirSwell |
| Legendary | 5.80 | It stands before the sun: a black beetle with a burning edge, one thread of light on the egg | down to (1.6, 2.4, -12) > (0, 3, 0), 40 | stretches his hand into the thread | silence, Sprinkles as sand |
| Legendary | 6.40 | **Pop**: it steps aside. Light runs up the aisle, eleven blades open, bronze turns to gold, the pet rises before the sun | slow back to (0, 3, -16) > (0, 5, 0), 40 | RaiseArms, long shadow behind him | BladeFan, BigHit soft, TrumpetCall |
| Legendary | 8.40 | **Card.** The scarab folds its legs and is a hill again, wing cases glow | end view | Cheer | GoldShimmer |
| Secret | 1.40 | As Legendary; but the beetle rolls the sun over the other side of the ridge. It is gone. Blue silver night comes up the aisle | as Legendary to 5.20, then stands | looks after it, scratches his head | BrassSwell sinking, WindLoop |
| Secret | 5.95 | **Hidden world**: the temple by moonlight is older: behind the altar lies a stone cat as big as the gate, asleep since ever | (4, 3, -18) > (0, 12, 24), 48 | on tiptoe, own pose | HushIn, GlassHarp, GiantPurr |
| Secret | 7.25 | One eye opens, then the other. It looks at the egg. TierHint in the slits of its eyes | push to (2, 3, -13) > (0, 9, 20), 42 | stands like a statue | StoneGrind, EyesOpen |
| Secret | 8.45 | Without taking its eyes off us it lifts a paw and pushes the egg to the edge of the altar. A bit more. A bit more | from the side (-8, 2.6, -8) > (0, 3, 0), 38 | waves: no, no | StoneGrind three short ones |
| Secret | 9.70 | The egg tips and falls, very slowly | sinks with it | dives for it, own pose lying in the air | FallWind thin, no other sound |
| Secret | 10.20 | **Pop**, only for another pet: it hits the step. The shell was only a lid, a round stone egg inside it opens, silver light, the pet rises. The cat looks elsewhere | end view | on his stomach, looks up, Cheer | SlabDrop, GlassChord, GiantPurr |

## 7. Creator: Creator Studio Egg, "The snapshot"
> The sky over the plaza is a painted cloth, and behind it a camera as big as a house has been filming you.
- **Feeling:** stage fright and showing off at the same time. **From the clips:** lesson 1 taken apart: the ordinary world is the set, and the reveal is the studio around it.
- **Pop / Card / Settle:** Common 1.95 / 2.50 / 2.80 · Rare 3.50 / 4.60 / 5.20 · Legendary 6.10 / 7.90 / 9.00 · Secret 9.90 / 12.30 / 13.50
- **Ordinary and the wrong thing:** The camera egg on its tripod legs looks at the character. A microphone on a long pole dips into the picture from above and hangs exactly in front of his face, as it must never happen.
- **Takeover:** He taps the microphone: feedback squeal. The sky gets a fold: a painted cloth in three folds as wide as the picture has come in front of it (visible brush strokes, `#3E8FE0` to `#BFE3F8`), it comes loose at the top and falls down fold by fold (0.5 s). Behind it the sky has changed (Fade): a coral studio hall with light beams. The floor stays where it is and only changes colour, coral disc with mint tape marks (`#FF8A6B`, `#2FD9C4`).
- **The giant:** **The Big Camera**, `giant_studio_camera`: 60 high, 50 behind the egg, a lens 30 wide with six iris blades, two reels like Ferris wheels, a lamp with doors. It turns its head to the character, the iris narrows with interest, it nods for "action". Parts `body lens blade1` to `blade6`, `reelL reelR lamp`.
- **Hush and hit:** Quiet on set: the iris closes, all beams go out one after another, the picture is a round spot the size of the egg. Then the snapshot: one soft flash, the picture stands still for 0.25 s with a cream photo frame round it, and inside the photo the egg is open.
- **Black shape and joy:** Spotlights swing slowly, a wall of little screens at the back shows the colour of the pet. Paper bits on the floor, no more flashes.
- **Way out:** Hearts (`fx_heart`, coral, mint, cream) rise from the bottom of the screen like live reactions until they cover it.
- **Domes:** `dome` rays: spotlight beams in the haze of the hall, colours of the brief; `dome_stadium` clear: evening blue `#24305E` to `#8E6FB0`, only Secret.
- **Own models:** giant `giant_studio_camera`; props `prop_microphone`, `prop_spotlight`, `prop_photo_frame`, `prop_clapperboard`, `prop_sky_cloth` (parts `fold1` to `fold3`); only Secret `prop_stand_row`. **Kit and shared:** none of the ground pieces; `fx_beam`, `fx_heart`, `fx_star4`, `fx_confetti`; the wall of little screens is made of `ctx:Block`.
- **Quality 1:** 3 spotlights, screen wall as one plate, 24 drone lights. **Reduced motion:** the cloth fades, no frozen picture, the frame fades in, no jerks of the zoom.
- **Meshes in view at the fullest moment:** quality 3 about 121, quality 1 about 67. The Big Camera: giant 11, spotlights 5 (3), screens 9 (1), frame, clapperboard and microphone 4. Drone lights are flying pieces
- **Upright phone:** The lens is a circle in the middle; frame and end view are made for the upright picture first.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The camera egg looks at him, its reels turn once | (3.6, 2.8, -11) > (0.8, 2.8, 0), 38 | Stand, straightens up for the egg | Click, NeonHum quiet |
| all | 0.28 | A microphone on a long pole dips into the picture from above, exactly in front of his face | stays | leans to the left to see past it, it follows | NeonHum, MicBump small |
| all | 0.65 | He pushes it away with one finger. Squeal, and a fold runs through the sky: the cloth fades in over the blue | push 1 stud | Reach, one finger | MicBump |
| all | 0.90 | Takeover: the cloth comes loose and falls in three folds, dust, beams, a studio | up and back to (4, 4.4, -14), 46 | ducks, then takes a bow by reflex | CurtainRail, FabricSlide, SlabDrop soft |
| Common | 1.40 | The clapperboard snaps shut. TierHint in the lamp of the egg | crane to (2, 2.8, -9.5) > (0, 2.8, 0), 36 | strikes a pose | Clapper |
| Common | 1.70 | Beams go out, round spot on the egg | stays | holds the pose, breath in | silence, NeonHum |
| Common | 1.95 | **Pop**: snapshot, frame, the pet is in the photo and comes out of it | nose to nose (0.6, 3, -7) > (0, 2.9, 0), 34, then end view | caught in the pose, Cheer at 2.20 | CameraShutter, Applause |
| Rare | 1.40 | The clapper sticks. He helps, it snaps his finger | crane as Common | shakes his hand | ValveSqueak, Clapper |
| Rare | 2.05 | A second light goes on, a third, they fight over who may light him | slow half circle to (-3, 3, -11) | turns from one to the other, bows | SwitchClunk three times |
| Rare | 2.75 | All agree on the egg. TierHint in every spotlight | push to (0.8, 2.8, -10) | points at the egg | Drumroll |
| Rare | 3.20 | Quiet on set, round spot | stays | finger to his lips | silence, NeonHum |
| Rare | 3.50 | **Pop**: snapshot, the frame stands crooked, the pet leans on it | nose to nose, then end view | Cheer | CameraShutter, Applause, Fanfare |
| Legendary | 1.40 | Spotlights quarrel as in Rare, then all go to the back wall, afraid | as Rare | shades his eyes | SwitchClunk, NeonHum |
| Legendary | 2.70 | Cut: we look out of something round and dark. He and the egg stand tiny in our iris, and we zoom in on him with jerks | counter-shot first: cut to (0, 24, 46) > (0, 1, 0), 26 | looks round: who? me? | ValveSqueak three times, MetalClamp |
| Legendary | 3.80 | Now from his side: the back wall is a lens as big as a house, six blades, two reels like Ferris wheels. It nods: action | cut back to (5, 2.6, -25) > (0, 20, 45), 50 | StepBack, then strikes three poses | BassDrop, StoneGrind, CameraShutter |
| Legendary | 4.80 | Drums. TierHint in the lens and both reels | cut back to (3, 2.4, -12) > (0, 4, 0), 40 | RaiseArms, conducts | Drumroll, CymbalSwell |
| Legendary | 5.55 | The iris closes round the egg | stays | freezes in his best pose | silence, NeonHum |
| Legendary | 6.10 | **Pop**: snapshot, a frame as big as the hall, the pet steps out of it | nose to nose, then end view | falls out of his pose, hops | CameraShutter, BigHit, Applause, Cheer |
| Legendary | 7.90 | **Card.** Spotlights swing slowly. **Joke 9.20 to 10.80:** the photo frame sinks round the character himself, he strikes his best pose, and exactly at the click the microphone of the first second hangs in front of his face again | end view, frame round him at the side | Cheer; in the joke pose, then pushes the microphone away | Notification, ToyTada |
| Secret | 1.40 | As Legendary, but the lens does not stop zooming: we fly through it | as Legendary to 4.80, then forward through the iris | runs along, jumps | ValveSqueak, Riser5, Warp |
| Secret | 5.50 | **Hidden world**: out of the lens into an evening stadium under a huge sky, rows of little eggs as audience | (4, 3, -18) > (0, 14, 40), 50 | stands on the pitch, turns once | Cheer far away, WindLoop, HushIn |
| Secret | 6.60 | A light rises from the grass, then forty. They fly in lines and draw an egg into the sky | slow, (3, 2, -16) > (0, 24, 50), 50 | LookUp, follows one with his finger | ChimeNote run, Choir |
| Secret | 8.10 | The egg of lights gets a crack drawn into it. TierHint fills the lines | push up | both hands on his cheeks | GlassHarp, Riser3 |
| Secret | 9.40 | All lights go out, the stadium holds its breath | sinks to (0, 3, -13) | whispers to the egg | silence |
| Secret | 9.90 | **Pop**, only for another pet: the lights come on as the pet's outline, fall down and wrap round it, it rises from the pitch | end view | Jump, wave runs through the stands | CameraShutter, ImpactBig, KidsYeah |

## 8. Mythic: Prismatic Mythic Egg, "Six become one"
> Look down into a kaleidoscope with your own egg in it, while a glass serpent coils in from the horizon and closes its ring round you.
- **Feeling:** holding your breath over something very fine. **From the clips:** lesson 4 without a monster shot: the giant lies round us as a ring, and we only see it from above.
- **Pop / Card / Settle:** Common 1.90 / 2.50 / 2.80 · Rare 3.65 / 4.75 / 5.35 · Legendary 6.30 / 8.20 / 9.00 · Secret 10.20 / 13.00 / 14.00
- **Ordinary and the wrong thing:** The crystal egg stands in the sun of the plaza. One glass scale, thin as a leaf, falls out of the blue, lands on its edge beside it and spins like a coin.
- **Takeover:** It spins faster and throws a ring of coloured light spots. Where they reach the horizon, lilac folds of light grow up (Iris, Horizon, 0.5 s), and the plates turn over: their other side is pale mother-of-pearl (`#DCD2FF`, `#F9F6FF`; painted, nothing is reflected).
- **The giant:** **The Glass Serpent**, `giant_glass_serpent`: a chain of facetted pieces, 107 long, body 3 thick, transparent lilac with a mint spine, small friendly head with a crest, eyes closed like a cat in the sun. First it is only a mint line on the horizon behind the egg (its pieces lie on a circle of radius 60 and cover 100 degrees of it). It coils in while we rise: the radius shrinks to 17, the same length now goes all the way round. It moves only along itself. Parts `head jaw crest seg1` to `seg10`, `tail`; the pieces are placed on the circle in a loop.
- **Hush and hit:** Six notes slide together into one, six ghost eggs fold into the middle, the colours go pale over 0.4 s and it is quite still. Then the serpent's nose touches its tail: a clean small clack, and the twelve facets of the egg stand apart in the air.
- **Black shape and joy:** Slow lilac light, coloured spots wander over the pearl floor. The serpent sleeps on, its ring turns by a finger a second.
- **Way out:** Crystals (`fx_crystal`, lilac, mint, white) shoot in from the edge in a six-fold star and fold back.
- **Domes:** `dome` aurora: folds of lilac light, colours of the brief; `dome_shell` clear: inside of an egg shell: `#4B1E6B` to `#E6DEFF`, thin light from outside, only Secret.
- **Own models:** giant `giant_glass_serpent`; props `prop_glass_scale`, `prop_ghost_egg`, `prop_light_spot`; only Secret `prop_shell_lid`. **Kit and shared:** `w_crystals` (12, behind the ring); `fx_beam`, `fx_crystal`, `fx_gem`.
- **Quality 1:** Three ghost eggs instead of six, 5 crystals. **Reduced motion:** no roll of the camera, no top view; the ghosts fade together.
- **Meshes in view at the fullest moment:** quality 3 about 120, quality 1 about 69. Closing ring: giant 14, crystals 12 (4), ghost eggs 6 (3), scale
- **Upright phone:** Top view is round and fits; the serpent's head passes right behind the egg.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The crystal egg stands in the sun, its facets breathe apart by a finger | (3.8, 2.4, -10.5) > (0.8, 1.2, -1), 34 | Stand, looks at it | GlassHarp quiet, Birds |
| all | 0.28 | A glass scale, thin as a leaf, falls out of the blue, lands on its edge beside it and spins like a coin | stays | looks down at it | CrystalTink |
| all | 0.65 | It throws coloured light spots over his clothes and the egg | push 1 stud | holds his hand into the light | PrismSweep |
| all | 0.90 | Takeover: lilac folds grow from the horizon, plates turn over and are pale as mother-of-pearl | back to (3, 3.6, -12.5) > (0, 2, 0), 42 | StepBack, coloured spots wander over him | GlassChime run, SkyTurn soft |
| Common | 1.40 | Six ghost eggs stand round the real one. TierHint as the colour of their edges | stays low, a little closer: (2.4, 3.4, -11) > (0, 2.4, 0), 40 | arms out, stands in the pattern too | PrismSweep, ChimeNote |
| Common | 1.70 | They fold into it from both sides like the pages of a book, pale, still | stays | stands still | GlassHarp, one note |
| Common | 1.90 | **Pop**: clack, twelve facets stand apart, the pet grows in between | end view | CoverEyes, Cheer at 2.25 | GlassClonk, GlassChord |
| Rare | 1.40 | Six ghosts dance, five fold in. The sixth goes on dancing, notices it, hurries in and bumps against the egg | over the egg: (0.1, 15, -4) > (0, 1, 0), 42, slow roll of 15 degrees in 0.9 s | counts with his finger | ChimeNote five times, late sixth |
| Rare | 2.35 | The bump wakes something: a mint line slides along the horizon behind the egg | down to (3.4, 2.6, -12) > (0, 6, 40), 46 | turns after it | CrystalGlow, GlassHarp deep |
| Rare | 2.95 | TierHint runs through all facets in turn | round the egg, a quarter circle | turns with it | PrismSweep |
| Rare | 3.35 | Six notes into one, pale, still | up to (0.1, 13, -5) > (0, 1.4, 0), 40 | arms close to his body | GlassHarp |
| Rare | 3.65 | **Pop**: clack, the facets stand apart in two rings, the pet grows | curve down to the end view | Cheer | GlassClonk, GlassChord, Twinkle |
| Legendary | 1.40 | The dance; the sixth ghost bumps; the mint line moves on all sides | as Rare | turns round once completely | ChimeNote, GlassHarp deep |
| Legendary | 2.70 | We rise. The mint line leaves the horizon and comes in, longer and longer: it is a body, and it goes all the way round us | up to (0, 52, -5) > (0, 0, 1), 46, the ring fills three quarters of the picture | a dot in the pattern | ChoirSwell, StoneGrind as glass |
| Legendary | 3.80 | Its head glides past behind the egg, as high as the character, eye closed, crest full of light | down to (3, 2, -13) > (0, 4, 20), 44 | reaches out, almost touches it | GiantPurr high, GlassHarp |
| Legendary | 4.90 | Head follows tail, the gap gets smaller. TierHint runs once round the whole serpent | top view again, (0, 52, -5) > (0, 0, 1), 46, rolls 15 degrees | turns on the spot after the head | PrismSweep, Riser2 |
| Legendary | 5.75 | Pale, one note, nose and tail a finger apart | comes down on the axis to 30 high, the ring touches the edge of the picture | arms close to his body | GlassHarp, one note |
| Legendary | 6.30 | **Pop**: clack. The ring is closed, a ring of colours runs inwards, the facets stand apart, the pet floats down between them | curve down to (0, 3, -15) > (0, 3.6, 0), 38 | RaiseArms, colours run over him | GlassClonk, BigHit bright, GlassChord |
| Legendary | 8.20 | **Card.** The serpent lays its chin on its tail and sleeps on | end view | Cheer | Chandelier, GiantPurr |
| Secret | 1.40 | As Legendary, but when nose and tail meet, the ring closes the sky as well: folds of light grow together over us, it gets quiet and round | as Legendary to 4.90, then looks up | LookUp, follows the edge that closes | PrismSweep, ReverseGlass, Lock deep |
| Secret | 5.65 | **Hidden world**: we are inside an egg. A lilac shell all round, veins of light in it, from outside a warm shine | (4, 3, -15) > (0, 14, 20), 50 | knocks on the wall of the shell, own pose | HushIn, Heartbeat slow and friendly |
| Secret | 7.10 | Somebody outside knocks back: tap, tap. Each tap a small star of cracks above us | tilts from tap to tap | knocks, listens with his ear on it | DoorKnock, Crack1, Crack2 |
| Secret | 8.50 | The cracks meet in a ring. TierHint shines in through them, on the egg in the middle | turns slowly under the dome of the shell | runs to the egg, hand on it | Crack3, GlassHarp, Riser3 |
| Secret | 9.70 | Tap. Nothing. Dust of light sinks | (1.6, 2.6, -11), 38 | looks up, waits | silence |
| Secret | 10.20 | **Pop**, only for another pet: the lid of the sky is lifted off, morning falls in, both eggs, the big and the small one, open in the same second | end view, far up the shell edge | RaiseArms, shades his eyes with one arm | Shatter deep, ImpactBig, Choir |

## 9. Cosmic: Multiverse Cosmic Egg, "The fall through the door"
> One plate of the plaza has a door handle.
- **Feeling:** jumping from the ten-metre board, and then flying. **From the clips:** lesson 5 and 6: the ground is a door; we fall with the character, and in the fall down becomes forward.
- **Pop / Card / Settle:** Common 1.95 / 2.55 / 2.80 · Rare 3.70 / 4.80 / 5.40 · Legendary 6.60 / 8.50 / 9.00 · Secret 10.40 / 13.20 / 14.00
- **Ordinary and the wrong thing:** The egg stands on the plaza. Then something glints: the plate in front of the character has a brass handle and a small keyhole, as if it had always been a door.
- **Takeover:** He bends down and opens it a hand wide: starlight. Then the plate gives way, all plates drop, and while we fall, night comes up from the horizon and closes over us (Iris, Horizon, 0.5 s): ultramarine, violet, a peach-coloured nebula. No ground, no land (Rest Gone, Far None).
- **The giant:** **The Great Gyroscope**, `giant_gyroscope`: three rings, the largest 170 wide, slowly turning in each other round a small peach sun, 90 away, small worlds sit on them like beads (snow ball, desert, sea, a cube). The egg's own rings are its little picture. Parts `ringA ringB ringC sun world1` to `world6`.
- **The giant of ourselves:** seen as one hand (`w_hand`, skin colour of the avatar) and as his shadow, a flat dark copy of `w_dummy` 40 long on the plates that repeats every pose 0.2 s later. No face. If the engine gets a second avatar, his own face may bend over the horizon; without it there is NO mountain without a face.
- **Hush and hit:** The three rings turn until they are one single thin line across the sky, our fall slows down to nothing, everybody floats with loose arms. Then gravity comes back: the egg falls, a round door mat catches it, and it lands: that knock opens it.
- **Black shape and joy:** We stand on the round door mat (an island of plates) in space, small doors with light in them drift far away, the gyroscope opens again behind the pet.
- **Way out:** Rings (`fx_ring`, ultramarine, peach, mint) fly over the picture from the middle to the edge like doors we pass.
- **Domes:** `dome` nebula: colours of the brief; `dome_plaza_big` clear: afternoon blue of the plaza, `#9FD0F5` to `#E9F4FF`, only Secret.
- **Own models:** giant `giant_gyroscope`; props `prop_floor_door`, `prop_door_mat`, `prop_far_door`, `prop_world_cube`; only Secret `prop_mini_gyroscope`. **Kit and shared:** `w_planet` (3), `w_moon`, `w_hand` and `w_dummy` (Secret), `w_island` (6, pass by); `fx_star`, `fx_ring`, `fx_beam`.
- **Quality 1:** Two rings, 3 worlds, no far doors. **Reduced motion:** no fall; night fades in, the rings turn round a standing camera.
- **Meshes in view at the fullest moment:** quality 3 about 121, quality 1 about 68. Secret: plates are back, hand 16, shadow 15, gyroscope toy 3 (weak phones: the shadow is one flat piece). In the flight there are no plates: about 70
- **Upright phone:** The fall is upright anyway; ring centre, sun and egg are one line.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The egg's rings turn on the plaza, all as always | (4, 4.2, -9.5) > (1.6, 0.4, -2), 36, looks down | Stand, looks at the egg | Birds, Shine short |
| all | 0.28 | In the plate in front of his feet a brass handle glints, and starlight stands in a small keyhole | stays | sees it, bends over | DoorHandle, Twinkle quiet |
| all | 0.65 | He pulls it open a hand wide, light falls on his face | push 1.5 studs | Crouch, Reach | DoorHandle, StretchCreak |
| all | 0.90 | Takeover: all plates drop, we fall, the night closes over us | falls with him, tips over until down is forward, 50 | Fall, arms and legs out | SlabDrop, FallWind, Warp |
| Common | 1.40 | One ring rushes past. TierHint in the galaxy of the egg | beside him, (3, 2.6, -11) > (0, 2.6, 0), 42 | swims towards the egg | Portal, WindRush |
| Common | 1.70 | The fall slows down to nothing | stays | loose arms | HushIn |
| Common | 1.95 | **Pop**: the egg lands on the door mat, that knock opens it, the pet jumps up | end view | Land on one knee, Cheer at 2.35 | DoorKnock once, SnowImpact dry, Twinkle |
| Rare | 1.40 | Past a snow world: flakes and cold light for a moment, the egg wears a cap of snow | flies behind him, (1, 3, -14) > (0, 2, 6), 50 | turns on his back, waves | Portal, SleighBells |
| Rare | 2.20 | The egg brakes in front of the next ring and does not want to. He pushes it through | (4, 3, -10), 40 | ActMove, Fly, pushes with his shoulder | StretchCreak, Pop |
| Rare | 2.90 | A sea world: drops as round as marbles. TierHint in the galaxy of the egg | flies past under the drops | catches one | WaterDrop, Portal |
| Rare | 3.35 | The fall slows down | stays | hangs upside down | HushIn |
| Rare | 3.70 | **Pop**: the landing, the pet slides out along the ring | end view | Land, Cheer | DoorKnock, ImpactBig |
| Legendary | 1.40 | Snow world, desert world, one breath each. Everything outside the rings is only blue haze | one flight without a cut, leans 12 degrees into each curve, no full roll | Fly pose, arms along the body | Portal twice, WindRush |
| Legendary | 3.05 | The haze tears open: the rings were the inside of a machine as big as a solar system | turns round him in flight: from his side (-14, 3, 6) > (0, 3, 0), 44 in 1.1 s to (6, 4, -26) > (0, 14, 80), 50 | brakes with his arms, turns round, stares | ChoirSwell, StoneGrind, BassDrop |
| Legendary | 4.35 | It turns for us, worlds click past the sun like beads. At 5.20 TierHint runs round all three rings | slow half circle | points from one world to the next | Gong, ClockTock slow, Riser2 |
| Legendary | 6.00 | Three rings become one line, nobody weighs anything | (2.4, 2.8, -12) > (0, 3, 0), 40 | floats beside the egg, head to head | HushIn, HelmetBreath |
| Legendary | 6.60 | **Pop**: gravity is back. The egg falls through all rings, lands on the mat and opens, the rings spring apart, the pet floats up | falls with it, stops hard, (0, 3, -15) > (0, 4, 0), 40 | Land, rolls over | FallWind, DoorKnock, BigHit |
| Legendary | 8.50 | **Card.** The worlds stand in a row behind the pet like lamps | end view | Cheer | Twinkle, SpaceDrone quiet |
| Secret | 1.40 | As Legendary, but the machine gets smaller and smaller below us, and stands on something: a stone floor with joints | as Legendary to 5.20, then back and back | looks down between his feet | Gong, Riser5 |
| Secret | 6.00 | **Hidden world**: afternoon. The gyroscope is a toy on the plaza. A shadow falls over it: a hand as big as a house comes over the edge of the plaza, in the player's own skin colour, and rests there | (3, 2, -16) > (0, 20, 50), 50 | slowly raises his hand. The shadow on the plates raises its hand too | Birds very deep, GiantTalk, HushIn |
| Secret | 7.45 | The giant of ourselves opens the handle in the floor beside us with two huge fingers. TierHint shines up out of the door | tilts down along the arm | points at the door, the shadow too | DoorHandle deep, StretchCreak |
| Secret | 8.95 | Shadow and character bend over the light at the same moment and hold their breath | rises to (0, 24, -14) > (0, 0, 2), 44 | Crouch, the shadow as well | HelmetBreath, silence |
| Secret | 10.40 | **Pop**, only for another pet: the egg jumps out of the door, lands between small and big, opens; both jump back, the pet slides in | end view, the giant hand behind | StepBack, Cheer, the shadow one beat later | DoorKnock, ImpactBig, KidsYeah |

## 10. Stellar: Sugar Comet Egg, "Tap, tap, crown"
> The egg runs away from you, and everything it runs past turns into dessert.
- **Feeling:** chasing an ice-cream van, and catching it. **From the clips:** lesson 3: the takeover has a runner; the world is not switched, it is painted behind a comet.
- **Pop / Card / Settle:** Common 1.90 / 2.50 / 2.80 · Rare 3.60 / 4.60 / 5.20 · Legendary 6.10 / 7.90 / 9.00 · Secret 10.00 / 12.50 / 13.60
- **Ordinary and the wrong thing:** The soft-serve egg on the plaza rocks like a runner before the start. Then three sugar sprinkles fall out of the blue sky, one lands on the character's nose.
- **Takeover:** The egg shoots off, a sugar comet on the ground, once round the character and once round the horizon. Behind it the sky is strawberry milk in waves (Sweep, angle 60, 0.5 s: `#FF9EC4`, `#C98AE8`, `#FFBE8A`), and the plates hop up in its wake as biscuits, waffles and slices of cake.
- **The giant:** **The Spoon**, `giant_spoon`: one silver dessert spoon, 95 long, bowl 26 wide with a painted pink sky on it. It comes down out of the clouds, 30 behind the egg, held by nobody, as polite as a waiter. It taps, scoops, wipes its rim on the horizon. Parts `bowl neck handle cream`.
- **Hush and hit:** Two taps on the egg's top: tick, tick. The spoon waits above it, sprinkles stop in the air, the ratchet of the swirl is wound to the end. Then the frosting splashes up as a crown, as when a drop falls into milk, and stands there; the swirl sits askew on one of its points.
- **Black shape and joy:** Pink afternoon, sprinkles come down slowly, frosting drips from the biscuits. The pet sits in the frosting crown.
- **Way out:** Gumdrops (`fx_gumdrop`, pink, mint, cream) roll in from below, pile up to the top edge and roll away.
- **Domes:** `dome` waves: strawberry milk, colours of the brief; `dome_party` clear: evening plum `#5A2A7A` to `#F2A0C8`, only Secret.
- **Own models:** giant `giant_spoon`; props `prop_frosting_crown`, `prop_biscuit`, `prop_lollipop_tree`, `prop_cherry`; only Secret `prop_birthday_cake`. **Kit and shared:** `w_rocks` as chocolate (6), `w_wave` as cream (4); `fx_gumdrop`, `fx_star`, `fx_ring_thick`.
- **Quality 1:** 3 biscuits, no waves, 24 sprinkles. **Reduced motion:** the egg runs only once round the character, sky fades, camera does not pan.
- **Meshes in view at the fullest moment:** quality 3 about 123, quality 1 about 63. The Spoon over the table: giant 4, biscuits 8 (3), lollipop trees 6 (2), chocolate rocks 6 (4), cream waves 8 (none), crown and cherry 4 (2)
- **Upright phone:** The run goes near the middle: in front of and behind the character, never wider than 3 studs.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The soft-serve egg rocks a little, like a runner who warms up | (3.8, 1.8, -11) > (0.4, 2, 0), 38, low on the ground | Stand, watches it | StretchCreak quiet, Birds |
| all | 0.28 | Then three sugar sprinkles fall out of the blue, one lands on his nose | stays | one hand up to his nose | Sprinkles |
| all | 0.65 | Ready, steady: it leans right back | stays | bends his knees too, hands forward | Crank run |
| all | 0.90 | Takeover: it races round him and round the horizon, sky and biscuits come up behind it | stands on the ground and pans after it, 46 | turns on the spot after it, sways | FallingWhistle, WhooshBig, CandyMachine |
| Common | 1.40 | It crashes into the last biscuit in front of him, splash of icing. TierHint in the sugar tail | pan ends at (3, 2.4, -10) > (0, 2.4, 0), 38 | ducks behind his arms | Splotch, SneakerSqueak |
| Common | 1.70 | Sprinkles stand in the air, the swirl is wound up | stays | one finger comes near | Crank, silence |
| Common | 1.90 | **Pop**: he taps it, tick, and a crown of frosting splashes up and stands, the pet jumps out of it | end view | Reach, falls on his behind, Cheer at 2.20 | GlassClonk, Splotch, Twinkle |
| Rare | 1.40 | It misses the biscuit, runs past him and out of the picture. Nothing. Far away a crash | pans after it, loses it, stands on the empty place for 0.5 s | looks after it, shrugs in the pause | FallingWhistle, silence, SlabDrop far |
| Rare | 2.35 | It is back, puffed, with a waffle on its head. Behind it a silver edge as long as the horizon lifts and sinks again | tips up a little, 44 | StepBack | GlassClonk deep, WhooshSoft |
| Rare | 2.90 | The egg winds up its swirl. TierHint climbs from the tail to the tip | push to (2.6, 2.4, -10), 38 | kneels down beside it | Crank faster, Riser |
| Rare | 3.35 | Wound to the end, sprinkles stand | stays | fingers in his ears | silence |
| Rare | 3.60 | **Pop**: tick, a crown with two rows splashes up, the pet slides down the icing | end view | Jump, catches the cherry | GlassClonk, CandyPop, Splotch |
| Legendary | 1.40 | It misses, crashes, comes back, and behind it a whole table rises: biscuits like hills, cream like clouds | pans, then lifts to (5, 5, -18), 48 | runs beside the egg for three steps | FallingWhistle, GrowLoop, CandyMachine |
| Legendary | 2.90 | The Spoon comes to us: out of the pink clouds, slow, shining, as long as a ship, handle first. A pink evening is painted in its bowl | stands and lets it come into the picture from above: (3, 2.6, -20) > (0, 17, 30), 50 | LookUp, waves. The Spoon nods back | WhooshBig slow, GlassChord, ChoirSwell |
| Legendary | 4.10 | It takes a dab of cream from a hill and puts it on the egg. At 4.90 TierHint climbs tail, swirl, cherry | follows the bowl down, (4, 4, -13) | rubs his belly, own pose | Splotch, Riser2 |
| Legendary | 5.20 | Tick. Tick. It waits above the egg | (2.4, 2.6, -10) > (0, 3, 0), 38 | counts on two fingers | GlassClonk, GlassClonk, silence |
| Legendary | 6.10 | **Pop**: the frosting splashes up in three rows, higher than the Spoon, and stands like a crown, the pet rises on the highest row | nod up with the highest points, back to the end view | sits in icing up to his belt | SplashGiant, BigHit soft, Splotch, Fanfare |
| Legendary | 7.90 | **Card.** Frosting drips from the biscuits. **Joke 9.20 to 10.50:** the Spoon takes one tiny bit of frosting from the edge, stops, and wiggles with delight | end view | Cheer; in the joke he offers it more | GlassClonk, Wobble |
| Secret | 1.40 | As Legendary, but the cream dab from the Spoon grows: hills, table and we are lifted by a dough that rises and rises | as Legendary to 4.80, then up with him | sinks in, climbs out | StretchCreak, GrowLoop, Riser5 |
| Secret | 5.40 | **Hidden world**: a birthday evening. We stand on a cake that reaches to the horizon, in the middle one candle like a tower | (5, 4, -20) > (0, 22, 40), 50 | runs round once, amazed | MatchStrike, FireWhoosh, KidsAah |
| Secret | 6.90 | He takes a deep breath and blows. The flame, as big as a house, goes flat and is out. Smoke, dark blue evening | behind him, (1.6, 2.8, -10) > (0, 20, 40), 46 | own pose: hands on knees, blows | Breath, WindRush, Quench quiet |
| Secret | 8.10 | Puff: the candle lights itself again. He blows. Puff. It was a trick candle. TierHint in the new flame | stays, small push each time | blows, hands on hips, blows again | Breath, FireWhoosh, DuckSqueak |
| Secret | 9.50 | The flame gets small, jumps off the wick and sits down on the egg's cherry | follows the spark down | holds his hands round it | ChimeNote run down, silence |
| Secret | 10.00 | **Pop**, only for another pet: tick, seven rows of frosting splash up with a small light on every point, the pet rises | end view | RaiseArms | SplashGiant, ImpactBig, FireworksFar, KidsYeah |

## 11. Glacial: Ice Ring Egg, "One perfect slice"
> A white line draws itself through the plaza, and something very big and very elegant is drawing it.
- **Feeling:** cold clear air, and awe. **From the clips:** lesson 2 and 7: the wrong thing is a line, it stays a line the whole show, and in the end the line is all there is.
- **Pop / Card / Settle:** Common 1.90 / 2.45 / 2.80 · Rare 3.70 / 4.70 / 5.30 · Legendary 6.50 / 8.30 / 9.00 · Secret 10.40 / 13.00 / 14.00
- **Ordinary and the wrong thing:** The ice egg stands on its runners on the warm stone and drips. With a fine scratching sound a white line begins at the character's shoe and goes on by itself.
- **Takeover:** It runs between his feet, round the egg and out to the horizon; where it goes the sky turns with it (Sweep, angle 0, 0.5 s): pale morning, jade ice, one low coral sun stripe (`#E9F7F2`, `#BFE6DF`, `#FF7A59`). The plates stay where they are and glaze over like a lake (Move None), the joints freeze shut.
- **The giant:** **The Skate**, `giant_skate`: a single old-fashioned ice skate, blade 60 long and thin as paper, boot of clear ice with laces of frost, 40 high. Nobody is in it. It glides round us at 35 to 70 studs, leans into its curves, and draws. Parts `blade boot tongue lace cuff`.
- **Hush and hit:** First the wind stops, then the scratching, then his breath: sound is simply gone for 0.5 s, only the white line moves up the egg from foot to tip. Then the slice: one long bright stroke of the blade, and with it every sound comes back at once, wind, ice and far bells. In the same frame the two halves part and glide away from each other.
- **Black shape and joy:** Clear cold air, flakes stand almost still. The halves lie like two bowls on the ice, small mist rises from the pet, the character slips once.
- **Way out:** Plates of ice (`fx_ice`, white, jade) freeze over from the edges until the window is white, then someone breathes on it and it melts from the middle.
- **Domes:** `dome` aurora: thin jade ribbons on a pale morning, colours of the brief; `dome_paper` clear: paper white `#F4FAF8` to pale jade `#BFE6DF`, only Secret.
- **Own models:** giant `giant_skate`; props `prop_ice_line`, `prop_snowflake_drawing`, `prop_snow_flag`; only Secret `prop_popup_arch`, `prop_popup_tower`. **Kit and shared:** `w_spire` (8, ice teeth on the horizon), `w_crystals` (6), `w_tree_bare` (5, white); `fx_snow`, `fx_ice`.
- **Quality 1:** 4 spires, no trees, 16 flakes. **Reduced motion:** line appears in one go, camera stands, the Skate glides past once in the back.
- **Meshes in view at the fullest moment:** quality 3 about 119, quality 1 about 65. Secret: arches and towers 14 (6), spires 8 (4), trees 5 (none), line and flake 3. Legendary is lower: giant 5
- **Upright phone:** The Skate's closest pass is right behind the egg: blade below, boot above, both in the slice.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The ice egg stands on its runners on the warm stone and drips | (3.6, 2, -10) > (1.4, 0.4, -1.4), 36 | Stand, holds a hand under the drop | WaterDrop, Birds |
| all | 0.28 | With a fine scratch a white line begins at his shoe and goes on by itself | stays | looks down, lifts the foot | SkateScrape quiet |
| all | 0.65 | It goes round the egg in one stroke | follows it low over the floor | turns with it, one leg up | SkateScrape |
| all | 0.90 | Takeover: it shoots to the horizon, sky and lake follow | bobsled run after it, 0.6 high, tips up to (3, 3, -13) > (0, 3, 0), 48 | slips, arms like windmills | SkateGlide, IceCrack, SkyTurn |
| Common | 1.40 | The line comes back and stands at the egg's foot. TierHint in the line itself | (2.4, 2.4, -10) > (0, 2.4, 0), 38 | stands very still so as not to slip | Frost, SkateScrape |
| Common | 1.65 | Sound gone. The line climbs up the egg | stays | stands like a statue | silence |
| Common | 1.90 | **Pop**: the slice, sound is back, the halves glide apart, the pet slides out between them | end view | slides back a stud, Cheer at 2.15 | SkateGlide, IceShatter, WindRush |
| Rare | 1.40 | A knock from inside. The line stops, turns round, starts again exactly there | (2.4, 2.4, -10) | puts his ear on the ice, pulls it away with a jerk | GlassClonk, SkateScrape |
| Rare | 2.25 | Behind him a blade as high as a door cuts past through the morning mist and is gone | (3.4, 2.2, -12) > (0, 4, 14), 46 | StepBack, turns after it | SkateGlide deep, WindRush |
| Rare | 2.90 | The line draws a star of six arms round the egg. TierHint in its arms | rises a little, circle by circle | hops from arm to arm | SkateScrape six times, FrostCrackle |
| Rare | 3.35 | Sound gone, the line climbs | stays | hand on his mouth | silence |
| Rare | 3.70 | **Pop**: the slice, sound is back, two halves, the pet grows out of the mist between | end view | slides on his knees, Cheer | SkateGlide, IceShatter, ChimeNote |
| Legendary | 1.40 | Line and we chase over the lake: curve, curve, jump over a crack | bobsled, 0.8 high, 50, leans into the curves | ActMove, Slide, sits on his behind, arms up | SkateGlide, WindRush, SkateScrape |
| Legendary | 2.90 | Beside us runs the thing that makes the line: a Skate as big as a ship, nobody in it | rides beside it, low: (5, 1.2, -16) > (0, 16, 30), 50 | slides along next to it, LookUp | SkateGlide deep, GlassHarp, ChoirSwell |
| Legendary | 4.10 | It goes up on its tip: a pirouette from blade to cuff, ice dust as a pillar round it | low, stands 0.6 s: (4, 1.4, -19) > (0, 16, 30), 50; then rises in 0.7 s to (0, 26, -26) > (0, 0, 4), 50 | turns with it, falls over | SkateGlide rising, Riser2 |
| Legendary | 5.10 | From above: the lines are a snowflake as big as the lake, the egg its middle. TierHint runs through all arms inwards | stands above: only the drawing matters, the Skate is out of the picture | a dot, RaiseArms | FrostCrackle, HarpGliss |
| Legendary | 5.90 | Sound gone. The Skate stands still on its tip behind the egg | sinks to (2, 2.6, -11), 38 | does not breathe | silence |
| Legendary | 6.50 | **Pop**: it passes the egg once, blade a hair away, and every sound is back. Egg, snowflake and mist part in two halves, the pet rises | end view, 2 studs back | looks left, right, then Cheer | SkateGlide, BigHit bright, IceShatter, GlassChord |
| Legendary | 8.30 | **Card.** The Skate bows with its tip and glides off into the mist | end view | bows, does not fall | SkateGlide quiet |
| Secret | 1.40 | As Legendary to the view from above. The Skate goes over the middle line of the flake once more, deeper | as Legendary to 5.60 | on his stomach, looks into the cut | SkateScrape deep, IceCrack |
| Secret | 6.00 | **Hidden world**: the lake folds up along its lines like a pop-up book. Arches, towers, a palace of white paper-thin ice rise round us | we sink into the middle of it: (4, 3, -20) > (0, 18, 40), 50 | in the middle of the fold, falls to the good side | PaperFold run, FrostCrackle, GlassChord |
| Secret | 7.50 | Page after page: gate, stair, hall. Every fold clicks, light falls through the cut-out windows | slow forward through two arches | walks, strokes the walls | PaperFold, GlockenspielRun, Choir |
| Secret | 8.80 | In the last hall the egg stands under a cut-out snowflake. TierHint shines through it on the floor | (2, 2.8, -12) > (0, 3.4, 0), 38 | steps into the pattern of light | ChimeNote, Riser2 |
| Secret | 9.85 | Sound gone, the line climbs once more | stays | hands at his mouth, calls, no sound comes | silence |
| Secret | 10.40 | **Pop**, only for another pet: the slice. The whole palace opens in two halves like a book, morning sun and every sound fall in, the pet floats in the fold | end view | RaiseArms | SkateGlide, ImpactBig bright, PaperFold deep, Choir |

## 12. Toxic: Toxic Ooze Egg, "The cork"
> The sky drips, and when the green runs off you are standing in a jar on somebody's desk.
- **Feeling:** lovely disgust, the kind you want to touch. **From the clips:** lesson 4: the enormous one looks at us kindly through glass; size becomes funny, not dangerous.
- **Pop / Card / Settle:** Common 1.95 / 2.50 / 2.80 · Rare 3.70 / 4.70 / 5.30 · Legendary 6.10 / 7.90 / 9.00 · Secret 10.10 / 12.60 / 13.70
- **Ordinary and the wrong thing:** The barrel egg burps quietly. Then a thick drop comes loose from the blue sky, falls, and lands on the character's shoulder. It is sky blue. Where it was there is a green hole (a flat glowing `fx_disc` 12 behind the egg, in front of the real sky).
- **Takeover:** Ten drips as long as the picture (`fx_drop`, stretched, sky blue `#3E8FE0` to `#BFE3F8`, each at its own speed) run down in front of us like wet paint and leave green behind them; the sky changes behind them (Fade, 0.5 s) to glowing green clouds of a laboratory. The plates sink a hand deep and slime closes over the joints (`#86D92B`, `#B6FF3C`, violet bubbles `#8E4DE0`); each plate is a small island.
- **The giant:** **The Professor**, `giant_professor`: a good-natured slime with a bald head like a pudding, round goggles, a bow tie, 75 wide, 40 behind the egg on the other side of a curved glass wall. He bends down, his eyes get big behind the goggles, he taps the glass, writes something down. Parts `head goggles eyeL eyeR lids mouth tie handL handR pencil`.
- **Hush and hit:** The bubble round the egg is blown up until its skin squeaks flat against the glass, needles stand at the stop, the cork in the lid above us creaks and stops creaking. Then it flies: the pressure goes up and out, slime rises as a column, the egg opens in it.
- **Black shape and joy:** Pressure is gone, everything drips and giggles. Violet bubbles rise slowly, the Professor's glasses are green all over.
- **Way out:** Slime drops (`fx_drop`, lime, green, violet) run down the screen and close it; a rubber wiper takes them off in one stroke.
- **Domes:** `dome` clouds: green glowing clouds, colours of the brief; `dome_desk` clear: warm desk lamp evening `#5A4A3A` to `#F2D9A0`, out of focus, only Secret.
- **Own models:** giant `giant_professor`; props `prop_jar_wall`, `prop_slime_bubble`, `prop_pressure_gauge`, `prop_cork`; only Secret `prop_soap_ring`. **Kit and shared:** `w_island` (5, slime-topped), `w_rocks` (4, jelly); `fx_bubble`, `fx_drop`.
- **Quality 1:** Jar wall as 6 staves, 12 bubbles, 6 drips, no islands. **Reduced motion:** the sky fades to green, nothing presses on the lens, no cut to the outside, the wiper is a soft fade.
- **Meshes in view at the fullest moment:** quality 3 about 129, quality 1 about 68. The Professor at the glass: giant 10, jar wall 12 (6), islands 10 (none), jelly rocks 4 (none), bubble skins 3, gauge and cork 3 (1)
- **Upright phone:** Goggles and mouth are 22 wide in the middle; bubble and egg in front of them.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The barrel egg burps, a small bubble sits on its valve | (3.8, 2.6, -11) > (0.8, 4, 0), 40 | Stand, steps back by a hand | ToxicBubble quiet, Birds |
| all | 0.28 | High over the egg a thick sky-blue drop comes loose, gets longer, falls, and lands on his shoulder. Where it was there is a small green hole | tips up to the hole, (3.8, 2.6, -11) > (0.8, 4.4, 0), 40 | holds out his hand: rain? | StretchCreak, Splat |
| all | 0.65 | He looks up at the green hole: its lower edge runs | stays | LookUp, wipes it, sticks to it | Splat |
| all | 0.90 | Takeover: ten long drips of sky run down in front of us, plates sink, slime comes up through the joints | is pushed back to (4, 4, -14), 46 | pulls his feet out one by one | SlimeSplat, PipeGurgle, SlabDrop soft |
| Common | 1.40 | The egg blows a bubble as big as itself. TierHint in the skin of the bubble | pushed back by it, half a stud | leans forward, pokes it | StretchCreak, ToxicBubble |
| Common | 1.70 | The skin squeaks flat, stops | stays | one finger on the bubble, stops | SneakerSqueak long, silence |
| Common | 1.95 | **Pop**: the valve wheel flies like a cork, bubble bursts, the pet drops into the puddle | end view, three small splats at the edge | falls on his behind, a splash of slime lands beside him, Cheer at 2.50 | CandyPop, Splat |
| Rare | 1.40 | The bubble shrinks again: the egg has the hiccups. Hic. Two small ones | nods with each hiccup | pats it on the back | BubblePop, Wobble |
| Rare | 2.25 | A finger taps the air behind the egg: tock, tock. The air is glass, waves run through the slime | (3, 2.4, -12) > (0, 6, 20), 46 | turns round, StepBack | GlassClonk deep, UnderwaterLoop |
| Rare | 2.90 | A bubble in the bubble in the bubble. TierHint in the outer skin | pushed back 2 studs | is lifted by it, feet in the air | StretchCreak, Riser |
| Rare | 3.35 | The skins squeak flat, stop | stays | flat against the bubble, arms wide | SneakerSqueak long, silence |
| Rare | 3.70 | **Pop**: all three at once, the pet slides out on the slime | end view | lands sitting, Cheer | Pop, SlimeSplat |
| Legendary | 1.40 | Hiccups, then the light goes green to yellow: somebody has pulled a lamp nearer | as Rare | shades his eyes | Wobble, LampPull |
| Legendary | 2.55 | Cut: from outside, through a round lens. Two tiny figures in a jar on a table: the egg and he. The lens tilts, somebody is looking at them | from behind the goggles, a dark round rim in front: (0, 20, 56) > (0, 3, 0), 40 | turns round, StepBack | GlassClonk deep, UnderwaterLoop |
| Legendary | 3.10 | Counter-shot: behind the glass goggles as big as houses with friendly eyes. He raises one finger: hello | cut to (3.4, 3, -19) > (0, 16.5, 40), 50, stands | waves carefully | GiantTalk, BassDrop |
| Legendary | 3.70 | He looks at the egg, nods, turns a wheel outside. The bubble grows, takes the character and half the islands with it | is pushed back by the skin, 4 studs | floats inside, swims | ValveSqueak, Bellows, GrowLoop |
| Legendary | 4.70 | The gauge climbs. TierHint fills all skins one after another | pushed against the glass | waves both arms at the Professor | Riser3, PipeGurgle |
| Legendary | 5.50 | Needle at the stop, cork creaks, stops | flat view through the skin | crosses his fingers | ValveSqueak, silence |
| Legendary | 6.10 | **Pop**: the cork flies out of the top of the world, slime follows it as a column, the pet rises in it | tilts up after the cork, back to the end view | rides on the column, Land | Pop deep, BigHit, SlimeSplat |
| Legendary | 7.90 | **Card.** Violet bubbles rise. **Joke 9.20 to 10.40:** the cork comes down again, exactly on the Professor's head. Tonk | end view, goggles above | Cheer; in the joke he pulls his head in | WoodTock deep, GiantTalk |
| Secret | 1.40 | As Legendary, but the cork holds. The bubble squeezes itself through the neck of the jar with us inside | as Legendary to 5.10, then up with it | presses his hands against the skin | StretchCreak long, BalloonLeak, Riser5 |
| Secret | 5.90 | **Hidden world**: outside. Warm lamplight, books like cliffs, and our bubble sails over the desk, thin and full of colours | (4, 2, -16) > (0, 8, 40), 50, floats | sits down in the bubble, looks out | MusicBoxNote, HushIn, WindLoop quiet |
| Secret | 7.30 | It lands on the tip of the Professor's nose, which is a green hill 30 wide. His eyes left and right of us look at it, both at once. TierHint in the colours of the bubble | (0, 4, -20) > (0, 10, 26), 48 | waves at each eye in turn | Wobble, GiantPurr |
| Secret | 8.50 | He must laugh, he must not laugh. The hill trembles | trembles by a hair | one finger up: psst | GiantTalk pressed, SneezeBuild low |
| Secret | 9.60 | He holds his breath. The bubble stands still | (2, 2.6, -11), 38 | holds on to the egg | silence |
| Secret | 10.10 | **Pop**, only for another pet: he laughs. The laugh bursts the bubble, its colours fly out as one big ring over the desk, the pet floats down like on a parachute | end view | floats down, Land | GiantTalk loud, BubblePop, ImpactBig, GlassChime |

## 13. Neon: Arcade Egg, "Three clicks"
> One pixel of the sky is missing, and then the whole world falls down in blocks and stands up again as a game.
- **Feeling:** last coin, last life, best run. **From the clips:** lesson 3 and 6: the takeover takes away a dimension, the camera gives it back.
- **Pop / Card / Settle:** Common 1.95 / 2.55 / 2.80 · Rare 3.70 / 4.70 / 5.30 · Legendary 6.40 / 8.20 / 9.00 · Secret 10.40 / 13.00 / 14.00
- **Ordinary and the wrong thing:** The voxel egg blinks on the plaza. Then one square of the blue sky high behind it is simply black, with a green edge (a flat black block 14 behind the egg, in front of the real sky).
- **Takeover:** The square drops out of the sky and lands between them: "blip". Then sky-blue square pixels (40 `fx_cube` in 5 rows, `#3E8FE0` to `#BFE3F8`) stand in front of the whole picture and fall row by row from the top, 0.5 s; the sky behind them has changed (Fade) to a dark violet grid. The plates hop up in steps of 0.05 s, one stud each, and the camera has turned flat: side view, no depth, the world is a 2D game.
- **The giant:** **The Boss Level**, `giant_block_face`: what looks like platforms, ladders and clouds of a level in the flat view is, as soon as the camera swings round, a face of blocks 70 wide in five layers, 30 to 90 behind the egg. Two windows are eyes, a lift is the mouth, a bridge the eyebrows. Parts `browL browR eyeL eyeR nose mouthT mouthB cheekL cheekR chin`.
- **Hush and hit:** Pause. The picture freezes in the middle of a jump, colours go down to three greys, only a cursor blinks (once a second), music is cut off. Then the three layers of the egg turn into place: click, click, click, and it opens like a combination lock, straight into depth.
- **Black shape and joy:** The grid floor glows quietly, the tune plays on softly. The pet stands in real light with real round shadows and looks as if it had left the game.
- **Way out:** Pixels (`fx_cube`, violet, cyan, near black) fall in from the top row by row, and drop away again row by row.
- **Domes:** `dome` grid: grid of light over a dark violet hall, colours of the brief; `dome_hall` embers: dark arcade hall, small lights of far machines `#080616` to `#3A1F6E`, only Secret.
- **Own models:** giant `giant_block_face`; props `prop_level_blocks`, `prop_token`, `prop_pixel_cloud`, `prop_lift`; only Secret `prop_cabinet`. **Kit and shared:** `w_tower` (6, skyline in the grid); `fx_cube`, `fx_coin`, `fx_star4`.
- **Quality 1:** Three layers of the face, 20 pixels in 4 rows. **Reduced motion:** no swing; a cross-fade from the side view to the end view, plates only change colour.
- **Meshes in view at the fullest moment:** quality 3 about 123, quality 1 about 64. The level turns into a face: giant 10, skyline 12 (2), blocks 6 (3), tokens 3 (1), lift and clouds 5 (none)
- **Upright phone:** Side view follows the egg with 3 studs to each side; the face has eyes and mouth inside 18 studs.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The voxel egg blinks, its stick tips left and right | (3.8, 3, -12) > (0, 5, 0), 40 | Stand, looks at the stick | ArcadeBlip quiet, Birds |
| all | 0.28 | High behind it one square of the blue sky goes black, with a green edge that blinks once | tips up a little to the square | tilts his head | ArcadeBlip |
| all | 0.65 | It falls out and lands at his feet, a black cube | tips down with it | jumps back a step, own pose stiff like a sprite | FallingTone short, ArcadeBlip |
| all | 0.90 | Takeover: the sky falls down in pixels, row by row, plates hop, the view turns flat | turns into the side view (0, 3, -60) > (0, 3, 0), 9 | moves in steps from now on | PlasticBricks run, ArcadeTune starts |
| Common | 1.40 | The egg hops over one block, the token drops into its slot. TierHint in the token | stays flat, 1 stud along | hops after it, two-frame walk | CoinInsert, ArcadeBlip |
| Common | 1.70 | Pause, three greys | frozen | in the middle of the jump | tune cut off, silence |
| Common | 1.95 | **Pop**: click click click, the view swings into depth, the pet drops in round and real | swings in 0.35 s to the end view, 34 | is round again, looks at his hands, Cheer at 2.35 | SafeBolt three times, LevelUp |
| Rare | 1.40 | The egg jumps, bumps its head, slides down. Second try with a run-up | flat, follows | shows it how to jump | ArcadeBlip, Boing, ArcadeBlip |
| Rare | 2.20 | A lift carries them one floor up, past a window that opens and shuts like an eye | flat, rises 8 studs | looks back at the window | LevelUp quiet, SwitchClunk |
| Rare | 2.90 | Two tokens in a row. TierHint in both | flat, 7 | catches one himself | CoinInsert twice |
| Rare | 3.35 | Pause, three greys | frozen | hangs in the air, fist up | silence |
| Rare | 3.70 | **Pop**: three clicks, the view swings, the pet drops into depth | swings to the end view | Land, Cheer | SafeBolt three times, LevelUp, BassDrop |
| Legendary | 1.40 | Bump, lift, a run over three bridges: the best second of a jump-and-run | flat, quick, 8 | jumps in time with the egg | ArcadeTune faster, ArcadeBlip |
| Legendary | 2.80 | The view tears loose and swings: the level has depth, and its windows, bridge and lift are a face | swings to (4, 3, -22) > (0, 16, 50), 50 | still flat for a moment, then round, StepBack | VinylScratch, BassDrop, PlasticBricks deep |
| Legendary | 3.90 | The face counts its layers into place, eyebrows up, looks at the egg, politely opens its mouth: on the tongue lies the last token | slow push | points at himself: me? | PlasticBricks, NeonHum, TempleDrum |
| Legendary | 4.90 | He takes it, throws, it flies in slow motion into the slot. TierHint in token, slot, all layers | follows the token, 36 | throws, own pose | CoinInsert, PowerUp, Riser5 |
| Legendary | 5.80 | Pause. Even the face stands still with one eyebrow up. The cursor blinks once | frozen, greys | arm still stretched out | silence |
| Legendary | 6.40 | **Pop**: click, click, click, colours are back all at once, blocks jump apart into a skyline, the pet rises between them | swings a quarter round to the end view | RaiseArms, LevelUp jump | SafeBolt three times, BigHit, LevelUp |
| Legendary | 8.20 | **Card.** The face puts its blocks back and wears the pet's colour as a hat | end view | Cheer | ArcadeTune soft |
| Secret | 1.40 | As Legendary, but the token falls past the slot, through the floor, out of the lower edge of the picture. He looks after it and jumps | as Legendary to 4.90, then straight down | Jump, head first | FallingTone long, TvOff |
| Secret | 5.70 | **Hidden world**: a dark arcade hall. The game was the screen of a cabinet as high as a tower; its light falls on us, we stand on the coin tray | (5, 2.6, -20) > (0, 26, 40), 50 | gets up, real, small, LookUp | HushIn, NeonHum, ArcadeTune thin as through a wall |
| Secret | 7.10 | The token rolls round us, falls over. He lifts it with both arms, it is as big as he is, and carries it to the slot | low (3, 1.4, -11), 42 | ActMove, Walk, carries a weight | CoinRoll, HeavyStep |
| Secret | 8.40 | It drops in. Lamp after lamp the whole hall wakes up, rows of machines to the horizon. TierHint in the big start button under the egg | rises to (0, 9, -22) | jumps on the button with both feet | CoinInsert deep, SwitchClunk run, Riser5 |
| Secret | 9.80 | Pause. The hall stands still, all screens grey | frozen | in the middle of the second jump | silence |
| Secret | 10.40 | **Pop**, only for another pet: three clicks as big as doors, the screen opens to the front, the pet slides out of its own game into the hall | end view | falls on his behind, Cheer | SafeBolt three times deep, ImpactBig, LevelUp |

## 14. Infernal: Dragon Forge Egg, "The last blow"
> Somebody is hammering under the plaza, and with every blow the floor jumps a little higher.
- **Feeling:** warm face, trembling belly. **From the clips:** lesson 5: the ground is struck from below, and the glow in its cracks is the light of a workshop.
- **Pop / Card / Settle:** Common 1.90 / 2.45 / 2.80 · Rare 3.70 / 4.80 / 5.40 · Legendary 6.30 / 8.10 / 9.00 · Secret 10.30 / 12.90 / 14.00
- **Ordinary and the wrong thing:** The egg stands in its anvil foot on the plaza and smokes a little. Then: bong, from below. The plates jump by a finger, dust comes out of the joints.
- **Takeover:** Bong. The plates break apart from the middle and stay crooked, orange light stands in every gap (`#FF6A2A`, Rest Broken, Gap 0.3). The sky burns down to embers and dark aubergine in 0.5 s (Fade): not a sky any more but the smoke-black roof of a forge with sparks under it.
- **The giant:** **The Smith**, `giant_old_dragon`: a very old, very kind dragon, only head, neck and one forearm come up out of the smoke 40 behind the egg. Head 34 long, moss-green scales burnt dark at the edge, half-moon glasses on a chain, a white beard of smoke. In the paw a hammer as big as a cart. Parts `head jaw glasses eyes lids hornL hornR neck arm paw hammer`.
- **Hush and hit:** The hammer hangs at the highest point, sparks stand in the air, the fire holds its breath and burns blue for 0.5 s. Then the last blow: no fire ball, one ring of light that runs out through the plates and puts them all back straight.
- **Black shape and joy:** The floor is whole again, cooling from orange to grey at the edges. Sparks sink like snow. The pet still glows at its rims for a second.
- **Way out:** Flames (`fx_flame`, orange, coral, dark aubergine; calm, large) burn through the picture from the lower edge like paper.
- **Domes:** `dome` embers: sparks under a black roof, colours of the brief; `dome_star_forge` nebula: night blue `#141033` with warm stars `#FFB070`, only Secret.
- **Own models:** giant `giant_old_dragon`; props `prop_anvil_big`, `prop_chain`, `prop_hammer`, `prop_bellows`; only Secret `prop_chain_star`. **Kit and shared:** `w_volcano` (2, as chimneys far back), `w_spire` (6), `w_rocks` (6), `w_arch` (1, fire door); `fx_flame`, `fx_spark`, `fx_ring`.
- **Quality 1:** No volcanoes, 3 spires, 24 sparks. **Reduced motion:** plates only glow at the joints, no shake, camera at its last position from the start.
- **Meshes in view at the fullest moment:** quality 3 about 121, quality 1 about 66. The Smith over the anvil: giant 11, chimneys 4 (none), spires 6 (3), rocks 6 (3), fire door, chains and bellows 7 (1)
- **Upright phone:** Hammer, egg and snout are one line; glasses and beard stay in the narrow picture.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The egg stands in its anvil foot, a thread of smoke rises from its horns | (4.4, 3, -13.5) > (0.3, 2.2, 0), 40 | Stand, warms his hands on it | FireLoop very quiet, Birds |
| all | 0.28 | Bong, from below. The plates hop by a finger, dust comes out of the joints | stays | looks at his feet | Hammer muffled, BigRumble quiet |
| all | 0.65 | Bong, higher, light in the joints | one step closer (cut inside the same line) | lies down, puts his ear on the floor | Hammer, StonePlates |
| all | 0.90 | Takeover: bong, the plates break, the sky burns down, sparks rise | one step closer, tips up, 46 | thrown up a hand, StepBack | HammerBreak, GroundCrack, FireBurst |
| Common | 1.40 | Chains bring a small hammer. TierHint in the seams between the scales | (2.4, 2.4, -9.5) > (0, 2.4, 0), 36 | CoverEyes with one hand | Bellows, Charge |
| Common | 1.70 | It hangs, sparks stand | stays | both hands over his ears | FireLoop stops |
| Common | 1.90 | **Pop**: the blow, a ring of light puts the plates straight, the pet grows out of the glow | one nod, end view | blown dust, Cheer at 2.25 | Hammer, FireWhoosh, Quench |
| Rare | 1.40 | The small hammer strikes and bounces off. The egg has jumped and stands crooked | (2.4, 2.4, -9.5) | puts it straight, shakes his hand | Hammer, MetalSpring, Quench short |
| Rare | 2.25 | A claw as big as the character comes out of the smoke and moves the egg to the middle, with two finger tips | (3.4, 2.6, -11.5) > (0, 3.4, 4), 44 | StepBack, stands to attention | DragonGrowl kind, StoneGrind |
| Rare | 2.90 | Two chains lift the big hammer. TierHint in seams and ring | one step closer | ducks behind his arm | MetalClamp, Riser2 |
| Rare | 3.35 | It hangs, sparks stand, fire is blue | stays | looks out over his arm | FireLoop stops |
| Rare | 3.70 | **Pop**: the blow, the ring of light runs to the horizon, the pet grows | one nod, end view | Jump, Cheer | HammerBreak, FireJet, Quench |
| Legendary | 1.40 | The small hammer bounces off, the big one too. Pause. Behind the smoke somebody sighs | one step closer per blow, then none | looks slowly over his shoulder | Hammer, HammerBreak, DragonGrowl |
| Legendary | 2.60 | Something round glows in the smoke: we take it for a lamp. It moves: it is one glass of a pair of glasses, and behind it an eye opens. What we took for the furnace is a mouth | begins close on the glass, (3, 11, 12) > (4, 14, 30), 30; then back past egg and character to (4, 2.6, -20) > (0, 13, 38), 50 | StepBack, then a small bow | Bellows deep, GiantMoan, ChoirSwell |
| Legendary | 3.80 | He blows on the egg, gently, as on a soup. It gets red, orange, cream white | round the egg a quarter circle, 40 | turns away from the heat, arm in front of his face | FireLoop, FireJet quiet, Bellows |
| Legendary | 4.70 | He lifts the hammer. TierHint in seams, ring and horns | tilts up with it | counts with him on his fingers | Riser3, MetalClamp |
| Legendary | 5.65 | It hangs, sparks stand, fire is blue, a small egg of light is painted on his glasses | (2, 2.6, -10.5), 38 | stands on tiptoe | FireLoop stops, silence |
| Legendary | 6.30 | **Pop**: the last blow. One ring of light puts the floor straight as far as we see, the pet grows out of the white glow | nod, then back to (0, 3, -15.5) > (0, 4, 0), 40 | thrown on his back, arms up | BigHit, HammerBreak, FireJet, BrassSwell |
| Legendary | 8.10 | **Card.** Sparks sink like snow. **Joke 9.40 to 11.00:** the Smith hiccups. A smoke ring comes out, sails over, and settles round the character's neck | end view | Cheer; in the joke he looks down at the ring | DragonGrowl short, CloudPuff |
| Secret | 1.40 | As Legendary to the Smith's breath: both hammers bounce off, the sigh, the glasses, he blows on the egg | as Legendary to 4.30 | as Legendary | Hammer, HammerBreak, DragonGrowl, GiantMoan, Bellows |
| Secret | 4.30 | He lifts the hammer. No light comes with it | tilts up with it, (3, 2.4, -13) > (0, 9, 20), 46 | counts with him on his fingers | MetalClamp, Riser2 |
| Secret | 4.90 | The blow, and the hammer breaks. The head rolls away, floor and egg stay as they are | one nod, stays | hops with the floor, looks after it | HammerBreak, MetalSpring, StoneRoll |
| Secret | 5.50 | The Smith looks at the handle, pushes his glasses up, and points to the chimney with his thumb | stays | looks at the handle too, nods | silence, DragonGrowl puzzled |
| Secret | 6.60 | **Hidden world**: up the chimney with sparks into a second forge under the open night sky, anvils on peaks, stars hang on hooks | rises past 30 studs of brick in 0.9 s, then (4, 3, -20) > (0, 24, 50), 50 | rides on the anvil | WindRush, FireWhoosh, Choir |
| Secret | 7.90 | Two chains reach up and pull down a star, hand over hand. It hums. TierHint is its colour | follows the chain up and down | helps pulling | Crank, NeonHum rising, Riser5 |
| Secret | 9.30 | The star hangs over the egg like a hammer. Even the dragon shuts his eyes | (2, 2.6, -11) > (0, 4, 0), 38 | CoverEyes | silence, NeonHum alone |
| Secret | 10.30 | **Pop**, only for another pet: the star strikes. A real blow: light bursts out of the egg, runs through every peak to the horizon and lights them one behind the other, the pet drops down out of the star | end view | is pushed back a stud, RaiseArms | HammerBreak, ImpactBig, BrassSwell, Quench |

## 15. Abyssal: Kraken Pearl Egg, "The pearl lights up"
> Far down in the dark small lights go on, one after the other, and they do not stop.
- **Feeling:** goose bumps, then trust. **From the clips:** lesson 3 and 4: we never see the giant itself, only its lights, and the player puts the shape together.
- **Pop / Card / Settle:** Common 1.90 / 2.55 / 2.80 · Rare 3.60 / 4.80 / 5.40 · Legendary 6.60 / 8.60 / 9.00 · Secret 10.40 / 13.20 / 14.00
- **Ordinary and the wrong thing:** Bright afternoon, the clam egg stands dry on the plaza. The character breathes out, and his breath is a bubble. He looks after it. It rises, wobbling, very slowly.
- **Takeover:** The bubble touches the sky and the sky is a surface: from there the sea closes over us (Iris, Top, 0.5 s), sunlight becomes a small far disc in waves. The plates sink a step with us (Move Drop) and are sand and shells, blue gets deeper with every second (`#5FB7B8`, `#2C6A9E`, `#071633`).
- **The giant:** **The Kraken**, `giant_kraken`: larger than the picture on all sides, 50 to 110 behind the egg. All one sees is rings of light, mint and coral, that go on in rows along arms as thick as towers; between them only dark blue. In the light of the pearl for one second the whole: a round forehead, two sleepy half-shut eyes, a smile. Built with 2 real `w_tentacle` chains in front and 5 far arms (`prop_far_arm`, one mesh each) behind them. Parts `head lids eyes ringsA` to `ringsE` (glow) `armTip`.
- **Hush and hit:** Now the lights go out again, one by one, in the order in which they came, until only the grey pearl is left and one bubble stands beside it, 0.6 s. Then the pearl lights up: no bang, one soft wave of light goes through all the water, the clam lets go, the shell comes apart like petals under water.
- **Black shape and joy:** Calm sea-green light from the pearl core, sand sinks, small bubbles. The arm tip stays in the picture like a friend's hand on the shoulder.
- **Way out:** Bubbles (`fx_bubble`, mint, blue, coral) rise from below, press together and burst from the middle, sunlight behind them.
- **Domes:** `dome` waves: rows of soft waves, bright spot at the top, colours of the brief; `dome_surface` clouds: a clear pink morning, `#BFD8E6` to `#FFC4B0`, only Secret.
- **Own models:** giant `giant_kraken`; props `prop_kelp`, `prop_shell_plate`, `prop_light_ring`, `prop_sun_disc_water`, `prop_far_arm`; only Secret `prop_open_hand`. **Kit and shared:** `w_tentacle` (2), `w_rocks` (6, reef), `w_wave` (3, Secret), `w_palm` (1, Secret); `fx_bubble`, `fx_ring_thick`.
- **Quality 1:** No real arms, 5 far arms, 20 rings, 12 bubbles. **Reduced motion:** no sinking; the water gets darker round a standing camera, rings fade in by rows.
- **Meshes in view at the fullest moment:** quality 3 about 144, quality 1 about 66. The glide back: giant 9, two arms 32 (none), far arms 5, reef 6 (4), kelp and light rings 5 (none)
- **Upright phone:** The middle arm and the forehead are straight behind the egg; rings run downwards along the picture.
- **Never:** a light that hangs in front of a mouth, and nothing that rises out of a dark sea at night. The kraken has no open mouth in any shot.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The clam opens a finger and shuts again, all dry in the sun | (3.8, 3, -10.5) > (1, 3.4, -1), 36 | Stand, bends towards it | ClamSnap quiet, Birds |
| all | 0.28 | He breathes out, and his breath is a bubble. It passes his eyes | stays | breathes out, follows it with his head | Breath, BubblePop tiny |
| all | 0.65 | It rises, wobbling, very slowly | tips up after the bubble | LookUp, one hand after it | BubblesRise, ClamSnap quiet |
| all | 0.90 | Takeover: the sea closes from above, plates sink, sand whirls up | sinks with him, back to (4, 4, -14) > (0, 4, 0), 46 | both hands over his mouth, arms and legs drift | Splash, UnderwaterLoop |
| Common | 1.45 | Three rings of light go on behind the egg. TierHint in their middle | glides a little back | turns his head to them | Sonar, CrystalGlow |
| Common | 1.70 | They go out, a bubble stands | stays | lets go one bubble | silence, one low Heartbeat |
| Common | 1.90 | **Pop**: the pearl lights up, the clam opens, the pet rises out of the light | end view | RaiseArms slow as in water, Cheer at 2.40 | CrystalGlow, GlassChord, BubblesRise |
| Rare | 1.45 | Three rings, then a row of ten, then the row moves | glides back, (3.6, 3, -13) > (0, 5, 14), 46 | swims a stroke backwards | Sonar, WhaleSong far |
| Rare | 2.20 | A narrow arm tip with coral rings comes from behind, lifts the egg, holds it to where an ear might be, puts it down again | (3, 2.6, -11) > (0, 3, 0), 40 | keeps quite still, only his head follows | LeatherCreak, UnderwaterLoop |
| Rare | 2.80 | It tickles the clam. TierHint in the rings of the tip | small half circle | wriggles, lots of bubbles | StretchCreak, CrystalGlow |
| Rare | 3.20 | The rings go out, tip last | stays | both hands over his mouth | silence, one low Heartbeat |
| Rare | 3.60 | **Pop**: the pearl lights up, wave of light, the pet slides out along the arm | end view | Cheer slow, floats up a little | CrystalGlow, GlassChord, WhaleSong |
| Legendary | 1.45 | Deeper: kelp, reef and the last blue pass upwards. Rings, rows, rows of rows | sinks, one long shot back from here on | floats beside the egg, Fall slow | UnderwaterLoop, Sonar, WhaleSong |
| Legendary | 3.05 | We glide back and back. There is always one more row. The lights are arms, the arms meet high above, left and right of the picture | (6, 4, -34) > (0, 16, 50), 50 at the end | a small shadow in front of a city of light | WhaleSong, ChoirSwell, BigRumble quiet |
| Legendary | 4.70 | They all breathe in the same rhythm, brighter, darker. TierHint runs from the farthest ring down to the pearl | still, 1 s without any movement | LookUp, turns once | Heartbeat slow, HarpGliss |
| Legendary | 5.60 | Out, one row after another, out | down to (2.4, 2.8, -12) > (0, 3, 0), 40 | moves close to the egg | Sonar falling, silence |
| Legendary | 6.60 | **Pop**: the pearl lights up. The wave of light runs over forehead, sleepy eyes, smile, and on into the sea, the pet floats out of the clam | slow back to (0, 3, -17) > (0, 7, 0), 42 | sees it, does not run, waves | CrystalGlow, BowedSwell, BigHit very soft, WhaleSong |
| Legendary | 8.60 | **Card.** Sand sinks, the rings breathe quietly. **Joke 9.90 to 11.10:** the arm tip pats the character's head, twice, like a small dog's | end view | Cheer; in the joke he goes down a hand with each pat | Wobble, BubblePop |
| Secret | 1.45 | As Legendary to the dark. But the last light is not the pearl: it is a ring in the sand under our feet, then one more | as Legendary to 5.60, then looks down, (2, 9, -12) | lifts one foot, then the other | WhaleSong, Sonar, LeatherCreak |
| Secret | 6.15 | The sand slides off. We have been standing on its open hand the whole time. It lifts us, up, up | rises with us, 50, water rushes down past us | Sit, holds on to the egg | BigRumble, WaveRoar, Riser5 |
| Secret | 7.35 | **Hidden world**: through the surface into a pink morning. Shallow water, clear and warm, sand shines through it, a line of birds (`fx_feather`, far away), and the hand holds us a little above the waves | (5, 4, -22) > (0, 12, 50), 50 | arms wide, LookUp | SplashGiant, Birds, Choir |
| Secret | 8.60 | What we took for an island behind us is its head: round, a single palm on top, lids shut in the sun, small waves run off it. TierHint is a road of light on the water, from the horizon to the egg | still, (4, 3, -20) > (0, 9, 40), 50 | sits down beside the egg, legs over the edge | WhaleSong near, HarpNote |
| Secret | 9.80 | The waves stand still | (2.4, 2.8, -12), 38 | leans his head on the egg | silence, one low Heartbeat |
| Secret | 10.40 | **Pop**, only for another pet: the pearl lights up and the light runs over the whole water to the horizon, the pet rises over the hand | end view | gets up, RaiseArms | CrystalGlow, ImpactBig soft, GlassChord, Choir |

## 16. Chrono: Time Rift Egg, "The same explosion twice"
> The egg is already broken when the show begins.
- **Feeling:** "wait, what?", and then the click when it makes sense. **From the clips:** lesson 1 played backwards: we start with the hit and have to earn it.
- **Pop / Card / Settle:** Common 2.00 / 2.55 / 2.80 · Rare 3.70 / 4.80 / 5.40 · Legendary 6.40 / 8.30 / 9.00 · Secret 10.30 / 13.00 / 14.00
- **Ordinary and the wrong thing:** The plaza, afternoon, but in the place of the egg twelve pieces hang in the air round an empty middle, and the plates under it are cracked. The character stands there with his hands half up: he has missed it. The picture stands long enough to be understood: nothing runs back before 0.65.
- **Takeover:** Tick. Everything runs back: pieces fly in, cracks in the plates close (Rest Broken to Flat), the character walks two steps backwards, and the light runs back round the horizon (Sweep backwards, angle 180, 0.5 s) until we stand in a petrol-coloured clock hall (`#1F7A80`, `#C08E55`).
- **The giant:** **The Pendulum**, `giant_pendulum`: a copper rod that comes out of the clouds, 110 long, with a bob 28 wide that has a small door in it. It swings between us and the horizon, 45 behind the egg, 4 s per swing in the Legendary; every pass wipes one time of day over the sky: the 12 pieces of the one dome are tinted one after the other as the bob goes past (evening `#8A6A9E`, morning `#FFF0D2`, back to petrol; `PartTint`), there is no further sky. No dial and no gate anywhere. Parts `rod bob door cuckoo weight`.
- **Hush and hit:** The pendulum hangs at its turning point and does not come back, ticking stops, dust stands in the air, 0.5 s. Then the same explosion as in the first picture, piece for piece, same directions, same crack in the plates, only that this time the pet stands in the middle.
- **Black shape and joy:** Hall in petrol and copper, gears turn slowly at the horizon, time runs normally again: tick, tock, a little too contented.
- **Way out:** Glass (`Style = "Glass"`, petrol, cream, line of light mint): the pieces fly together to a whole pane, stand for a blink, and it slides up like a watch glass.
- **Domes:** `dome` nebula: petrol night with circles of star tracks, colours of the brief; `dome_sand` rays: sand gold-brown `#C08E55` to `#FFF0D2`, light from above, only Secret.
- **Own models:** giant `giant_pendulum`; props `prop_gear_big`, `prop_glass_bell`, `prop_key`; only Secret `prop_hourglass_neck`, `prop_sand_stream`. **Kit and shared:** `w_gear` (6, on the horizon, half sunk), `w_column` (6, copper); `fx_gear`, `fx_rock`.
- **Quality 1:** 3 gears, no columns, 6 sky pieces are tinted in pairs. **Reduced motion:** pieces fade out and in instead of flying, camera does not swing or tilt, the hall does not turn, pendulum moves small.
- **Meshes in view at the fullest moment:** quality 3 about 121, quality 1 about 68. The first and the last picture: twelve pieces 12, pendulum 5, gears 6 (3), columns 6 (none), big gear, bell and key 5 (none)
- **Upright phone:** Rod and bob swing across the narrow picture: seen at the left, in the middle, at the right; the door is in the middle.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | In the place of the egg twelve pieces hang in the air round an empty middle, smoke stands between them, the plates below are cracked. Nothing moves but the smoke | (3.6, 3, -12) > (0, 2.6, 0), 38, swings slowly to the right | own pose: hands half up, leaning back | Shatter, only its tail |
| all | 0.28 | Tick. All twelve pieces tremble at the same time | swings on | looks at the pieces, looks at us | TickDry |
| all | 0.65 | Tick. They start to go back | swings on | looks to us: what? | TickDry, Rewind |
| all | 0.90 | Takeover: egg, plates and sun run back | swings to the left side (-3.6, 3, -12), 44 | two steps backwards, ActMove, Walk | Rewind, SkyTurn, ReverseGlass |
| Common | 1.40 | The egg is whole, the key turns once. TierHint in the dial | at the lowest point: (0, 2.8, -10), 36 | counts on his fingers | ClockTock, MetalSpring |
| Common | 1.75 | Tick missing. The view hangs at its turning point | hangs at (2.6, 2.8, -10) | both arms half up, ready | silence |
| Common | 2.00 | **Pop**: the same explosion again, with the pet in it, it grows out of the middle | end view | Cheer at 2.55 out of exactly the pose of the first picture | Shatter, HandBell |
| Rare | 1.40 | The key jumps, everything runs forward too fast: his shadow runs round him three times, three days in one second | swings twice, faster | turns after his own shadow | MetalSpring, Rewind fast, ClockTick run |
| Rare | 2.30 | He holds the hand of the egg still with one finger. Behind him a shadow swings through the hall, there, and back | (3.4, 2.6, -11.5) > (0, 6, 20), 44 | Reach, looks after the shadow | WhooshBig slow, ClockTock deep |
| Rare | 2.95 | He lets go: normal speed. TierHint in dial and gears | swings slowly back to the middle | steps back carefully | ClockTock, Riser2 |
| Rare | 3.40 | The tick is missing | hangs at the turning point | one finger up | silence |
| Rare | 3.70 | **Pop**: the same explosion, the pet grows in the middle | end view | the pose of the first picture | Shatter, ClockStrike once |
| Legendary | 1.40 | It does not stop at the whole egg: clock hands run back, the egg becomes a drawing of chalk lines on the floor, the hall a scaffold | swings, each swing 20 years | looks at the chalk lines, lifts his feet over them | Rewind, ClockTick backwards, StoneGrind |
| Legendary | 3.00 | A shadow, a wind, and the bob of a pendulum as big as a house comes along its arc out of the dark and passes close behind the egg | from the side: glides to (-11, 4, -20) > (1, 9, 14), 50 and stands: the bob crosses the picture from right to left | ducks, LookUp | WindRush, ClockTock very deep, ChoirSwell |
| Legendary | 4.20 | With each pass it wipes a time over the sky and builds the egg: chalk, frame, shell, gears. At 5.15 TierHint in all moving parts | back to the front: (4, 3, -18) > (0, 10, 40), 48, moves a stud against the bob with each pass | hands a gear to the empty place | ClockTock deep, MetalClamp, Riser3 |
| Legendary | 5.80 | It hangs at the highest point, does not come back | hangs too, tilted (12 degrees) | stands crooked with the picture | silence |
| Legendary | 6.40 | **Pop**: it falls, passes the middle, and there is the picture from the first second, piece for piece, with the pet growing in it | upright with one jerk, 2 studs further back than at 0.00 | recognises it, points, RaiseArms | BigHit, Shatter, Gong |
| Legendary | 8.30 | **Card.** Time runs normally again. **Joke 9.60 to 11.30:** twelve heavy strokes are due. The hall trembles, the door in the bob opens, and a cuckoo as small as a thumb says it once | end view | Cheer; in the joke both hands over his ears, then he takes one away | ClockStrike, ToyTada quiet |
| Secret | 1.40 | As Legendary. But at the highest point the pendulum falls the other way, and the hall turns with it: gears and columns wander once round us like the spokes of a wheel, sand runs out of the joints into the sky | as Legendary to 5.15, then stands upright; only the hall turns | walks on the spot as on a turning floor | StoneGrind, Sprinkles, Riser5 |
| Secret | 6.30 | **Hidden world**: we stand in the lower half of an hourglass as big as a valley. Sand falls as a pillar of light on the egg and covers it | (5, 3, -20) > (0, 26, 30), 50 | digs with both hands | HushIn, Sprinkles loop, GlassHarp |
| Secret | 7.50 | Only the hanger ring looks out of the hill of sand. He digs, more runs after. He knocks on the glass: it stays as it is | (3, 2.6, -13) > (0, 5, 0), 42 | digs, wipes his arm over his forehead, knocks | Sprinkles loop, GlassClonk, ClockTock slow |
| Secret | 8.70 | The stream gets thin. TierHint in every grain that still falls | (2.4, 2.8, -11.5), 40 | sits down on the hill, Sit | HarpGliss, ClockTock slow |
| Secret | 9.70 | The last grain hangs in the neck and does not fall | looks up along the thread, then down | LookUp, hand open under it | silence |
| Secret | 10.30 | **Pop**, only for another pet: the glass is turned over, and everything falls at once, upwards: the hill lifts off the egg and shoots up through the neck, the light with it, and there is the first picture for the third time, with the best pet in it | end view, the frame of 0.00; the camera does not turn | the pose of the first picture | Gong, ImpactBig, Shatter, WindRush |

## 17. Void: Event Horizon Egg, "Plop"
> This egg does not open. It eats the plaza, the sky and finally itself, and then you are alone on an empty page.
- **Feeling:** how far will it go, and a laugh of relief. **From the clips:** lesson 7 taken to its end: the hush is a completely empty pale picture, and the biggest hit is the smallest sound.
- **Pop / Card / Settle:** Common 2.00 / 2.55 / 2.80 · Rare 3.70 / 4.80 / 5.40 · Legendary 6.60 / 8.50 / 9.00 · Secret 10.40 / 13.10 / 14.00
- **Ordinary and the wrong thing:** The black egg stands on the plaza with its ring of light. A green leaf slides over the stone, faster and faster, into the egg, and is gone. The egg looks innocent.
- **Takeover:** It takes a breath. Blue scraps of light, leaves and dust run in spirals into it like water into a drain (`ctx:Swirl` Way In, colours of the real sky), the sky fades to a slow violet storm behind them (Fade, 0.5 s), and plate after plate tips over and slides in (Rest Gone, wave from outside to inside, Keep 5). When it eats the storm (Rare and higher), the dome itself shrinks: its puppet is scaled down towards the egg in 0.5 s, and the page is behind it.
- **The giant:** **The egg itself**, `giant_void_egg`: with every thing it eats it grows, until it stands 90 high behind the plates, its front 14 behind us, a smooth black wall with one thin upright line of light `#FF8A2E` at its edge and a ring of crumbs. No disc of stars, no spiral. Parts `body edge crumbsA crumbsB lid` (a mouth is never shown).
- **Hush and hit:** From Rare up: it eats the storm, the light, its own ring, itself. What is left is an empty, softly lit page `#B9A8D8` that fades in over 0.45 s, no horizon, no sound, only the character, who looks to all sides and shrugs, 0.7 s. Then one black drop falls from above: plop. Out of its rings everything comes back. **Common has no page:** the egg eats its ring and then itself in the violet storm, a small dark drop falls, plop.
- **Black shape and joy:** The world comes back tidied up and in its right place, calm violet evening. The pet is still a black shape on the pale page when the odds climb: the best view of it in the game.
- **Way out:** Black round discs (`fx_disc`, near black, violet) shrink the picture to a point; the point opens as a ring, and there is the plaza, leaf included.
- **Domes:** `dome` storm: slow violet storm turning inwards, colours of the brief; `dome_page` clear: empty page, `#B9A8D8` to `#CBBCE4`; `dome_tree` clear: pearl grey `#C6BAE0` to `#DDD4EE`, only Secret.
- **Own models:** giant `giant_void_egg`; props `prop_crumb_ring`, `prop_black_drop`, `prop_plate_loose`; only Secret `prop_sky_tree`, `prop_sky_fruit`. **Kit and shared:** `w_rocks` (8, are eaten), `w_island` (3, are eaten), `w_hole` is NOT used; `fx_leaf`, `fx_disc`, `fx_ring_thick`.
- **Quality 1:** 12 plates move, the others fade, 20 pieces in the spiral. **Reduced motion:** the sky fades to the page in 0.8 s, nothing flies, the view does not ride along the wall, the drop still falls.
- **Meshes in view at the fullest moment:** quality 3 about 108, quality 1 about 61. Before the last bites: giant 5, rocks 8 (4), islands 6 (none), crumb rings and leaf 3. On the page: about 30
- **Upright phone:** Egg, character and drop are on the middle line; the page is the same in every format.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The black egg stands on the plaza, its ring of light turns | (4, 2.4, -11) > (0.4, 1.6, 0), 38 | Stand, walks a finger along the ring | SpaceDrone quiet, Birds |
| all | 0.28 | A green leaf slides over the stone, faster and faster, into the egg, and is gone | stays | looks after it | Leaves, Gulp small |
| all | 0.65 | The egg looks innocent. He looks into it from the side | push 1 stud, lens a little wider | bends forward, holds his head with one hand | SpaceDrone, FabricSlide |
| all | 0.90 | Takeover: it breathes in. Air, dust and light run into it, plate after plate tips over and slides in, a violet storm stands behind | vertigo: eye back to -14, lens 30 to 46, the egg stays the same size | leans against it, one foot on the last plate, Brace | ReverseSuck, WindRush, StonePlates |
| Common | 1.40 | It eats its own ring, thread by thread. TierHint in the last thread of light | stays | slides one stud | ReverseSuck higher |
| Common | 1.70 | It looks for more. There is only itself: it slips into itself, a dark point stays in the air, storm light, no sound | still | shrugs | SlideWhistle quiet, silence |
| Common | 2.00 | **Pop**: the point falls as a small dark drop: plop. Rings run out, the plates are back, the pet floats up out of the drop | end view | looks down, then up, Cheer at 2.40 | Plop, 0.1 s later Twinkle |
| Rare | 1.40 | It is full. It burps a small stone out again. The stone tries to get away on tiptoe | (3, 2, -10) > (1, 1, 0), 38 | makes room for the stone | BlackHoleDrone, Gulp, StoneRoll |
| Rare | 2.10 | Gulp. It has grown and is as high as the character twice. Next is the storm sky | vertigo once more, lens 34 to 46 | StepBack, holds on to a plate | Gulp, ReverseSuck, BigRumble |
| Rare | 2.80 | The storm goes in like a scarf. TierHint in the last thread of light | stays | is pulled long: feet first | ReverseSuck, Riser2 |
| Rare | 3.15 | The page fades in: nothing | still | turns once, coughs quietly | silence |
| Rare | 3.70 | **Pop**: plop, black shape on the pale page, the world comes back round it from inside to outside | end view | StepBack, then Cheer | Plop, 0.1 s later ReverseBoom soft, Twinkle |
| Legendary | 1.40 | Burp, stone, gulp. Now rocks, islands, the land up to the horizon. After each bite it is bigger | vertigo in three steps, each wider | holds on to the last plates, crawls | Gulp, ReverseSuck, RockSplit |
| Legendary | 3.00 | We are the size of a crumb. A black wall slides past behind him, on and on, it has no end. Only when we stop does its edge stand there, glowing | rides sideways, no pull-back: (14, 3, -14) > (14, 5, 14) in 1.0 s to (-14, 3, -14) > (-14, 5, 14), 50, he passes through the middle of the picture; then turns to (3, 2.6, -17) > (0, 9, 14) | small and upright in front of it, walks along with us three steps | BlackHoleDrone, BigRumble, ChoirSwell |
| Legendary | 4.20 | He holds the leaf out to it, the last thing there is. It bends down and takes it, very politely. TierHint runs round its edge, then it goes out | (2.6, 2.4, -11) > (0, 5, 6), 42 | Reach, hand flat like for a horse | Leaves, Gulp tiny, HarpNote |
| Legendary | 5.10 | It looks round for more. There is only itself. It shrugs and slips into itself, from top to bottom | slow push to the point | waves to it | SlideWhistle, ReverseSuck, silence |
| Legendary | 5.70 | The page. Nothing. He sits down | still, 0.9 s | Sit, elbows on his knees | silence |
| Legendary | 6.60 | **Pop**: plop. Drop, ring, second ring, and on it the pet grows as the blackest shape on the palest ground, plates, land and storm come back in rings | slow back to (0, 3, -16) > (0, 4, 0), 40 | jumps up, spins round, everything is back | Plop, 0.15 s later BigHit, ReverseBoom |
| Legendary | 8.50 | **Card.** Everything is back in its place. **Joke 9.80 to 11.20:** the small stone comes back last and lies down where it was | end view | Cheer; in the joke he nods to the stone | StoneRoll, WoodTock |
| Secret | 1.40 | As Legendary to the page. No drop. Instead a seed lies there, black and small. He waits, he waters it with nothing, he waits | as Legendary to 5.70, then stays | Crouch, taps his foot, looks at us | silence, then Plop very quiet |
| Secret | 6.80 | **Hidden world**: the seed grows a tree of pearl-grey lines over the page, and its fruits are skies: a clear day, a storm, a sunset, a night, each as big as a house | back and up to (5, 5, -24) > (0, 26, 30), 50 | StepBack, goes round the trunk | GrowLoop, GlassHarp, Choir |
| Secret | 8.10 | He may look into them: inside each a small sun, small rain, small stars. TierHint in the ripest one | slow past three fruits, 40 | both hands on the glass | GlassChime, RainLoop tiny, HarpNote |
| Secret | 9.40 | The ripest one lets go and falls, without a sound | sinks with it to (2.4, 3, -12) | holds his arms out | silence |
| Secret | 10.40 | **Pop**, only for another pet: plop. The fruit sky opens as a real sky over everything, the page has colour again, the pet rises out of the drop | end view | RaiseArms, turns under the new sky | Plop, 0.2 s later ImpactBig, Birds, Choir |

## 18. Divine: Halo Egg, "The bell"
> Your feet leave the ground, quite gently, and behind the clouds hangs a bell as big as a church, with your egg on its thread.
- **Feeling:** being carried. **From the clips:** lesson 6 without speed: the camera stays low and is lifted like a held breath.
- **Pop / Card / Settle:** Common 1.90 / 2.50 / 2.80 · Rare 3.60 / 4.80 / 5.40 · Legendary 6.50 / 8.50 / 9.00 · Secret 10.30 / 13.00 / 14.00
- **Ordinary and the wrong thing:** Plaza, afternoon. The winged egg sleeps on its small cloud. Then the character's shadow gets smaller: he looks down, his feet are a hand above the stone. He paddles.
- **Takeover:** Light opens above him like a well (Iris, Top, 0.5 s): peach, rose, lilac rays. The plates come loose and float as broad pale steps in a wide spiral (Rest Float, `#FFF4E4`, `#FFD9C9`), low cloud where the grass was.
- **The giant:** **The Bell**, `giant_bell`: rose-gold and pearl, 34 wide at the rim, 38 high, hangs without a beam with its rim at height 16, its middle 34 behind the egg; feather relief round the rim, its mouth full of light. It is seen whole, from crown to rim, before it ever moves: everybody must know that it is a bell. **The egg is its clapper**: a long thread of light comes out of its mouth down to the ring of the egg like the string of a kite. Parts `bell rim relief inner thread crown`.
- **Hush and hit:** The bell swings out and stays there, a big soft pause; the egg shuts its wings, feathers lie on every ear, all is muffled. Then the stroke: a tone, not a bang. One see-through ring runs through the clouds, everything it touches gets lighter, the wings open. Nothing shakes.
- **Black shape and joy:** The tone hangs in the air for as long as the card stands. Warm cream light from above, slow feathers. The character floats a hand above the step and has stopped to paddle.
- **Way out:** Feathers (`fx_feather`, white, peach, lilac) fall softly past, close the picture like a pillow and are breathed away.
- **Domes:** `dome` rays: wide rays from the top, colours of the brief; `dome_echo` aurora: deep dawn `#8A6A9E` with folds of peach `#FFD9C9`, only Secret.
- **Own models:** giant `giant_bell`; props `prop_step`, `prop_halo_ring`, `prop_light_thread`; only Secret `prop_echo_bell`. **Kit and shared:** `w_cloudbank` (8, low), `w_column` (6, broken, float), `w_island` (3); `fx_feather`, `fx_ring_thick`.
- **Quality 1:** 4 cloud banks, no columns, 5 echo bells, 20 feathers. **Reduced motion:** he stays on the ground, the bell only fades in and rings, no spiral.
- **Meshes in view at the fullest moment:** quality 3 about 121, quality 1 about 63. Bell, egg and steps: giant 6, clouds 8 (4), columns 6 (none), islands 6 (none), steps, halos 8 (5). Secret: eight bells 16 (5 bells, 10)
- **Upright phone:** Bell, thread, egg and character are one line; the bell is 0.55 of the half picture wide.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The winged egg sleeps on its small cloud, one feather trembles | (3.4, 1.2, -10) > (0.8, 2.2, -0.6), 38, low | Stand, listens to it breathe | Breath, Birds |
| all | 0.28 | His shadow gets smaller: his feet leave the stone, quite gently | stays | looks down, paddles, own pose | WhooshSoft, HarpNote |
| all | 0.65 | The egg on its cloud rises too and sleeps on | tips up | holds on to its wing tip | Flutter, Breath |
| all | 0.90 | Takeover: the light opens from above, plates float up as steps | is lifted: (3, 2, -13) > (0, 7, 0), 48 | arms out, stops paddling | ChoirSwell, StonePlates soft, HarpGliss |
| Common | 1.45 | A halo comes down over the egg. TierHint in it | looks up, (2, 1.6, -10) > (0, 3.4, 0), 38 | folds his hands | ChimeNote, GlassHarp |
| Common | 1.70 | The wings shut, everything muffled | stays | hangs quite still in the air | silence, soft wind |
| Common | 1.90 | **Pop**: a small clear stroke, the wings open, the pet floats out | end view, still a hand above the step | arms open, Cheer at 2.50 | HandBell, WingsOpen |
| Rare | 1.45 | Shy, it wraps itself in tighter. One feather falls in front of him, he blows it up again | (2, 1.8, -10), 38 | blows, the feather dances | Flutter, Breath, HarpNote |
| Rare | 2.20 | A thread of light comes down out of the clouds, takes the egg by its ring and lifts it a stud | tilts up along the thread, 48 | holds on below, is lifted along | StretchCreak high, ChoirSwell quiet |
| Rare | 2.80 | Two halos. TierHint in both | comes to rest at (2.4, 2, -11.5) > (0, 3.6, 0), 40 | floats on his back | ChimeNote twice |
| Rare | 3.20 | The egg swings out and stays there, muffled | stays | hands on his ears | silence, soft wind |
| Rare | 3.60 | **Pop**: it swings back, a stroke, a ring runs through the clouds, the pet floats out of the wings | end view | is rocked, Cheer | ChurchBell soft, WingsOpen |
| Legendary | 1.45 | Up the spiral of steps, no weight, past low clouds; the egg goes ahead on its thread and turns its back on us | lifted all the time, looks up, 48 | ActMove, Fly, touches the steps with his toes | HarpGliss, WindLoop, Choir quiet |
| Legendary | 3.10 | The clouds part to both sides, and behind them hangs a bell, whole, dark against the light, so big that single clouds rest on its shoulders | slides out to the side and stands: (6, 2, -26) > (0, 17, 20), 50, bell, egg and he in one picture | LookUp, arms sink | ChoirSwell, BowedSwell |
| Legendary | 4.50 | Light goes on inside it, the thread comes down and hooks into the egg's ring. Three halos come down. TierHint runs round the rim of the bell | slow push to (4.5, 2.2, -23) > (0, 16.5, 20), 50 | gives the egg a push with one finger | Lock soft, ChimeNote three times, Riser2 |
| Legendary | 5.70 | The bell swings out to the back and stays there, the thread is tight, feathers on all ears | stays | floats, head back | silence, soft wind |
| Legendary | 6.50 | **Pop**: it comes back, the thread pulls once at the egg: the stroke. The ring runs through the whole sky, clouds shine up behind it, the wings open wide, the pet floats down | gentle fall to (0, 2.8, -16) > (0, 4.4, 0), 40 | is carried up by the ring and set down | ChurchBell, BigHit very soft, WingsOpen, Choir |
| Legendary | 8.50 | **Card.** The tone goes on, the bell turns slowly | end view | Cheer, slowly | ChurchBell tail, FlutterMany quiet |
| Secret | 1.45 | As Legendary: the clouds part, the bell, the thread. But no light runs round its rim | as Legendary to 4.50 | as Legendary | HarpGliss, WindLoop, ChoirSwell |
| Secret | 4.60 | The bell swings out and stays | stays | floats, head back | silence, soft wind |
| Secret | 5.40 | The stroke. The ring runs out through the clouds, over the edge of the sky, gone. The wings stay shut | turns 40 degrees after the ring | listens, hand at his ear | ChurchBell, ChurchBell tail |
| Secret | 6.10 | Nothing. He looks at the egg, the egg sleeps | stays | shrugs, floats back to the egg | silence |
| Secret | 6.60 | **Hidden world**: the echo comes back, and it is bigger than the call. The sky turns deep dawn, and out of all directions eight bells as high as houses swing in from the horizon, brake, and stand round us in a ring, close enough to touch | low, (3, 2.2, -15) > (0, 6, 8), 50, turns a quarter with them | turns with them, arms half up | WhooshBig, ChurchBell deep, BigRumble quiet, Choir |
| Secret | 7.90 | He points at one: it rings. At the next: it rings. He spreads his arms and turns, and all of them ring in turn. TierHint runs with it from bell to bell | turns after his finger, 48 | Point, Point, then turns with open arms | ChurchBell for each bell, all the same note, soft |
| Secret | 9.40 | All bells swing out and stay. Seven have rung: the eighth, the smallest, is the egg | (2.4, 2.6, -12) > (0, 3.6, 0), 38 | turns to the egg, lifts one finger | silence, soft wind |
| Secret | 10.30 | **Pop**, only for another pet: he points at it. Eight bells and the egg strike together, one chord, the wings open, light goes up to the top of the sky, the pet floats in it | end view | is lifted a stud, RaiseArms | GlassChord, ImpactBig soft, Choir, WingsOpen |

## 19. Patrik: Golden Patrik Egg, "The blink"
> Nothing happens. It happens for quite a long time. Then he blinks.
- **Feeling:** the laugh that you cannot hold any more. **From the clips:** lesson 10 as a whole show: all the size and all the patience of an epic for one eyelid.
- **Pop / Card / Settle:** Common 1.85 / 2.45 / 2.80 · Rare 3.80 / 4.80 / 5.40 · Legendary 6.60 / 8.50 / 9.00 · Secret 10.60 / 13.30 / 14.00
- **Ordinary and the wrong thing:** The golden egg with hare ears sits on the plaza. Beside it stands a floor lamp. It is broad daylight. The lamp goes on.
- **Takeover:** Nothing dramatic: click, and the light is that of a living room at eight in the evening (Fade, 0.5 s). Three walls of cardboard with wallpaper in cabbage green, 12 high and 8 behind the egg, rise out of the floor (they fill the picture and hide the mountain), a sofa is under the egg, a small television runs. The plates do not move, they are now a carpet (Move None, `#6B4226`, `#A63D4A`).
- **The giant:** **The Mountain**, `giant_patrik_mountain`: when the walls fall, the same scene stands outside once more, 44 high and 90 wide, 100 behind the egg: a mountain with two hare ears as peaks (tips at 42), two calm dark eyes as lakes at 20 to 26, a flat mouth as a ledge at 14, a cabbage as a moon at 38 beside the left ear. In the locked picture (lens 48) the ears end at 0.84 of the half picture, the eyes stand at about 0.45, above the head of every pet. He does nothing. Parts `mountain earL earR lidL lidR mouth moon arm remote`; arm and remote are hidden until the Secret.
- **Hush and hit:** Waiting. The television has gone off, the lamp hums, nobody moves, and it takes a little longer than is comfortable (0.9 s). Then a blink: the lids go down, stay, go up. With the soft "clack" of the lids the cap of the egg falls off.
- **Black shape and joy:** Evening on the mountain meadow, the living room without walls stands in it. All is quiet, the pet sits as if it had always been there. He is not impressed.
- **Way out:** Cabbage leaves (`fx_leaf`, light and dark green, one with a bite) are laid over the picture one by one, unhurried, then all fall off at once.
- **Domes:** `dome` clouds: evening over low clouds, colours of the brief; `dome_test` grid: test card of six calm colour fields `#4E5F86` `#7FA7A0` `#7FB845` `#C9B27A` `#A87A8C` `#E8DCC0`, only Secret.
- **Own models:** giant `giant_patrik_mountain`; props `prop_sofa`, `prop_room_wall`, `prop_lamp`, `prop_tv`, `prop_kapustochka`; only Secret `prop_tiny_room` (one flat painted model: our room as a picture, used twice, one inside the other; there is no second character). **Kit and shared:** `w_tree_pine` (10, tiny, on the mountain), `w_cloudbank` (4, low), `w_moon` under the cabbage; `fx_leaf`.
- **Quality 1:** No trees, 2 cloud banks. **Reduced motion:** the same show; only the walls fade away instead of falling.
- **Meshes in view at the fullest moment:** quality 3 about 131, quality 1 about 68. The mountain behind the room: giant 7, room and furniture 13, cabbage 2, trees 20 (none), cloud banks 4 (none)
- **Upright phone:** Egg, television edge and the face of the mountain are one line; ears and moon fit above.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | The golden egg with hare ears sits there. Beside it stands a floor lamp. Nothing else | LOCKED for the whole show: (0, 3.2, -14) > (0, 2.8, 0), 36 | Stand, looks at the lamp | Birds, Fly far away |
| all | 0.28 | The lamp goes on, in broad daylight | locked | looks at the lamp, at the sun, at the lamp | LampPull, NeonHum quiet |
| all | 0.65 | The egg does nothing | locked | looks at us | Fly far away |
| all | 0.90 | Takeover: evening light, three cardboard walls come up, sofa, television | locked | sits down by reflex, Sit on the arm of the sofa | CardboardFlop, SwitchClunk, WoodTock |
| Common | 1.35 | The television shows one colour. TierHint is that colour | locked | watches television | TvOff backwards, NeonHum |
| Common | 1.60 | Waiting | locked | does not move | NeonHum, then nothing |
| Common | 1.85 | **Pop**: the egg blinks. Its cap falls off, the pet sits in the cup and grows | locked | turns his head, Cheer at 2.25 with one arm | WoodTock, Plop |
| Rare | 1.35 | A small cabbage rolls in, stops, looks at the egg. The egg does not look at it | locked | moves up on the sofa | StoneRoll as cabbage, Fly |
| Rare | 2.30 | It moves one centimetre closer, by itself. Behind the wall something goes "mm", very deep | locked | looks at the wall, at us | Click, GiantTalk one syllable |
| Rare | 2.80 | The television changes its colour. TierHint on the whole room | locked | leans forward | SwitchClunk, NeonHum |
| Rare | 3.20 | Waiting. The fly stops too | locked | does not move | nothing |
| Rare | 3.80 | **Pop**: blink. The cap falls off, the back wall falls over as well, evening behind it, the pet grows in the cup | locked | jumps up, Cheer | WoodTock, CardboardFlop |
| Legendary | 1.35 | Cabbage, one centimetre, "mm". The picture on the wall hangs crooked. It is put straight, from outside | locked | points at it | Click, GiantTalk, FrameFall quiet |
| Legendary | 2.70 | The left wall falls over. The right wall falls over. Meadow, evening. Nobody says a word | locked | follows them with his head | CardboardFlop, pause, CardboardFlop |
| Legendary | 3.80 | The back wall falls over. Behind it sits a mountain with hare ears, in the same pose, with the same face | locked; the lens opens from 36 to 48 and stays there up to Settle, nothing else | turns round slowly, sits down again | CardboardFlop, BassDrop, ChoirSwell |
| Legendary | 4.80 | Two pairs of eyes look past us. TierHint goes on in the television and in the moon at once | locked | looks from one to the other | SwitchClunk, Gong |
| Legendary | 5.50 | Waiting. Long | locked | puts his chin on his hand | NeonHum, then nothing, 1.1 s |
| Legendary | 6.60 | **Pop**: the mountain blinks. A warm wind comes over the meadow, the cap falls off, the pet grows in the cup | locked, one small nod | blown off the sofa, RaiseArms | WoodTock very deep, BigHit dull, WindGust |
| Legendary | 8.50 | **Card.** Evening. Nobody says anything. **Joke 10.00 to 10.80:** the cabbage moon moves one centimetre closer | locked | Cheer; in the joke he does not dare to look | Click |
| Secret | 1.35 | As Legendary: cabbage, one centimetre, the walls fall over, the mountain. But neither television nor moon changes its light | locked, lens as Legendary to 3.80 | as Legendary | Click, CardboardFlop three times, BassDrop |
| Secret | 4.40 | The mountain sighs. It takes its time. Then it reaches behind itself and has a remote control as big as a street | locked | sinks lower into the sofa | GiantTalk, StoneGrind slow |
| Secret | 5.60 | Click: the television shows the sea, and the room is blue. He looks. Click: snow, the room is white. Click: a cake, the room is pink-brown. Each 0.7 s with soft fades. He is not interested | locked, only the television and the light in the room change | looks at the television, at the mountain, at the television | SwitchClunk three times, UnderwaterLoop, SleighBells, ArcadeTune |
| Secret | 7.90 | **Hidden world**: click. A test card with calm colours for a sky, and before it a television as big as a house. In it is our room, with sofa and television, and in that one our room once more | locked; the big television comes closer, 0.8 s | waves at the small room, nobody waves back | NeonHum, HushIn, Notification |
| Secret | 9.10 | He has found his programme. The ears go up. TierHint in all televisions | locked | LookUp, sits up straight | GiantPurr, ChimeNote |
| Secret | 9.70 | Waiting | locked | does not move | nothing |
| Secret | 10.60 | **Pop**, only for another pet: all blink, the mountain, the television, the egg. The cap falls, in the small rooms too, the pet grows in the cup before the big screen | locked | RaiseArms | WoodTock three times quick, ImpactBig, Applause one clap |

## 20. Exclusives: the vault, "The vault door"
> There is a keyhole in the sky, and the key has just landed at your feet.
- **Feeling:** a heist that goes right. **From the clips:** lesson 2 and 4: the smallest key and the biggest door of the game, joined by one trick of perspective.
- **Pop / Card / Settle:** Normal 3.65 / 4.75 / 5.35 · Huge 6.20 / 8.00 / 9.00
- **Ordinary and the wrong thing:** Plaza, afternoon, no egg. In the blue sky is a dark keyhole, as large as a cloud. A brass key falls out of it, bounces twice, lies there.
- **Takeover:** He picks it up, holds it to the sky with one eye shut, and turns it: far up the keyhole turns with it. Steel plates close over the sky from the top like a shutter (Iris, Top, 0.5 s, petrol steel `#1B2A3D`, `#2F4A5E`), the plates turn over ring by ring and are a round vault floor (Move Flip, dark stone with brass joints `#C9A24B`). Walls of deposit boxes rise, and 9 behind the middle a steel wall with a small round door in it.
- **The giant:** **The Vault Door**, `giant_vault_door`: round steel door, 60 wide and 4 thick, hinge line on the floor 64 behind the middle, spoke wheel as big as a mill wheel, eight bolts. Before it stands only the porch, `prop_wicket_wall`: a steel wall with a round door 7 high. It does the egg's job: wheel and bolts are the cracks, light in the gap is the core light. A Normal opens the small door, a Huge finds out that it was only the porch. Parts `door wheel bolt1` to `bolt8`, `rim`.
- **Hush and hit:** Everything stops, and he puts his ear on the steel; we hear that somebody on the other side is doing the same. Then the door does not open: it falls, flat, towards us, and its wind blows out all lamps but one. The small door lands with its edge at z 2; the big one turns on its hinge line 64 behind, its upper edge lands at z 4 and sinks 3 into the plates. Nothing ever lands on pet, player or camera: what is left is a round steel floor, one stud high, that begins right behind them.
- **Black shape and joy:** The door lies there as a stage up to the horizon, velvet light behind it, boxes stand open, one coin rolls for a long time. The pet has come over the door to its place before its edge.
- **Way out:** Cog wheels (`fx_gear`, brass, steel, mint) turn in from all edges and close like a lock, then turn back.
- **Domes:** `dome` clear: dark petrol hall, colours of the brief.
- **Own models:** giant `giant_vault_door`; props `prop_sky_key`, `prop_deposit_boxes`, `prop_torch_beam`, `prop_velvet_niche`, `prop_wicket_wall`. **Kit and shared:** `w_column` (6, steel); `fx_coin`, `fx_gear`, `fx_beam`.
- **Quality 1:** Two walls of boxes, 12 coins. **Reduced motion:** the door slides aside instead of falling, plates only change colour, torch stands still.
- **Meshes in view at the fullest moment:** quality 3 about 115, quality 1 about 62. The big door in the hall: giant 11, boxes 8 (2), columns 6 (none), wicket wall, torch, key and niche 5 (1); there is no egg
- **Upright phone:** Wheel, gap and pet are in the middle; walls of boxes only frame.

| Tier | s | What happens | Camera | Character | Sound |
|---|---|---|---|---|---|
| all | 0.00 | An empty plaza, no egg. A cloud shadow crosses it | (4, 2.6, -11) > (0.6, 3.4, 0), 44 | Stand, looks round for the egg | Birds, WindLoop quiet |
| all | 0.30 | A dark keyhole, as large as a cloud, stands in the blue sky, and a brass key falls out of it and bounces twice | stays | LookUp, then down at the key | CoinRoll short, CrystalTink |
| all | 0.80 | He holds it against the sky and turns it, the keyhole turns too | behind his shoulder, key in front of the keyhole: (2.6, 5, -5) > (0, 40, 80), 50 | own pose: arm up, the key before his face | Lock, SafeDial |
| all | 1.35 | Takeover: steel closes over the sky, the floor turns over, dark. He switches on a torch | back to (3.4, 3, -13), 44 | own pose with torch, StepBack | MetalClamp run, StonePlates, SwitchClunk |
| Normal | 2.00 | The beam wanders over steel: a bolt, a wheel, a scratch that looks like a rabbit. Two bolts of a small round door shoot back | follows the beam, always a little late, 36 | ActLook along the beam | SafeDial, SafeBolt twice |
| Normal | 2.80 | The wheel turns a quarter by itself. TierHint in the gap | push to (2, 2.8, -11) > (0, 4, 10), 40 | StepBack | Crank, Charge |
| Normal | 3.30 | He listens at the door. Somebody listens back | stays | ear on the steel, own pose | silence, two small knocks |
| Normal | 3.65 | **Pop**: the small door falls flat, its edge stops at z 2, just behind him, light, the pet slides out over it | end view | is blown a step forward, CoverEyes, then Cheer | SlabDrop, WindRush, CoinRoll |
| Huge | 2.00 | Beam, bolts, one, two, three. The fourth does not want to | follows the beam | shakes the bolt | SafeDial, SafeBolt, ValveSqueak |
| Huge | 2.95 | The lamps go on, and the steel wall with the small door sinks into the floor: it was only the porch. Far behind it stands the real door, as big as a house | back to (5, 3, -26) > (0, 22, 40), 50 | small in front of it, LookUp | SwitchClunk run, BassDrop, ChoirSwell |
| Huge | 3.90 | From inside something very large leans on it. The steel bulges, rivets sing | slow push | StepBack, then pushes against it | MetalClamp deep, StoneGrind, BigRumble |
| Huge | 4.70 | The boxes spring open in a wave from the outside inwards, the wheel spins free. TierHint in the whole rim | turns with the wave | turns with it | PlasticBricks as tin, Riser3, SafeBolt eight times |
| Huge | 5.60 | The wheel stops. He listens at the floor. Somebody listens back, further up | stays | Crouch, ear on the floor, looks up along the door | silence, two very deep knocks |
| Huge | 6.20 | **Pop**: the door falls towards us on its hinge line, lands with its edge at z 4, just behind him, a wave of dust and coins goes over us, the pet comes up over the edge, taller than the small door was | (0, 3.4, -17) > (0, 6, 0), 42 | stands exactly in front of it, looks left, right | BigHit, SlabDrop, WindRush, CoinShower |
| Huge | 8.00 | **Card.** One coin rolls round the whole floor and stops at his shoe | end view | Cheer, puts his foot on it | CoinRoll |

## 21. Secrets: Secret Golden Patrik, "Wealth"
> A gold bar as tall as a door falls into the picture, and then it grows ears.
- **Feeling:** so rich that it is silly. **From the clips:** lesson 7 and 10: the heaviest hit of the game, and what stands in it is bored.
- **Times:** `p` is the share of the time from Pop (0) to Card (1) of the egg's Secret show, 2.4 to 3.2 s. Settle is 0.9 to 1.1 s after the Card.
- **Hand-over:** the egg's show ends in its hush, 0.4 s before its Pop, with the closed egg in its hidden world; its own Pop row does not play. From there this pet leads (`RevealFx = "Light"`, `Stage` and `Reveal` of its module; `Stage` gets the time of the Pop and begins 0.4 s before it). The Pop is its entrance, and the shell opens because of it. Own light `#FFE08A` as a rim on every world.
- **The world answers:** The hidden world goes quiet and gets a warm reflection: every plate near the pet turns to dull gold in a ring that runs out to 14 studs (tint only, no flip) and back at the Card. The sky keeps its colours, 40 % darker, with one broad beam from above.
- **Black shape and climb:** The bar itself is the black shape: a plain slab, dark, with a gold rim. Two ears push out of its top while the odds climb, so the shape turns into a hare before our eyes. Eyes: left first, 0.3 s later right.
- **Hush and hit:** nothing moves round the bar; the hit is the heaviest thud, exactly at the Pop.
- **Joy:** He does nothing. Four cabbages roll in and bow one after the other. A coin forms on an ear tip, falls, a cabbage carries it off. The character bows too, too deeply, and falls over.
- **After Settle, and after a skip:** Pose of the idle: he stands, the cabbages bow every 4 s, the coin every 11 s. A skip shows him gold, both ears up, the four cabbages in place, no bar.
- **Room it needs:** 6 wide, 12 high, free above the egg up to 20 (the bar falls through there). Set pieces of the egg closer than 7 studs sink before the Pop.
- **Way out:** the veil of the egg.
- **Sky:** no dome of its own; the hidden dome of the egg stays and takes the colours: dull gold on the dark colours of the world.
- **Own models** (pack Secrets): `prop_gold_bar`, `prop_gold_shell`. **Shared:** `fx_coin`, `fx_beam`, `fx_ring_thick`.
- **Quality 1:** No gold plates, 8 coins. **Reduced motion:** the bar fades in standing, no nod of the camera, the shells fade instead of sinking.
- **Upright phone:** A slab is made for the upright picture; the cabbages stand in front of him, not beside him.
- **Not to be mixed up:** Not Golden Patrik's egg show (a mountain that blinks) and not The First Patrik (small, wild, no gold). In the Patrik egg the big television shows the bar as well.

| p | What happens | Camera | Character | Sound |
|---|---|---|---|---|
| -0.15 | The egg stands still in its hush. A square shadow gets bigger on the plates round it | the hush view of the egg | looks at the shadow, then up | FallingTone |
| 0.00 | The gold bar lands on the egg: this opens it, the pieces roll out to all sides. Everything hops once, then nothing moves | one nod, (0, 3, -15) > (0, 4, 0), 38 | hops with it, Land | SlabDrop, ImpactBig |
| 0.20 | The counter climbs. Ting: one ear. Ting: the other | still | walks round the bar once, ActMove | CrystalTink, CrystalTink higher, CountTick from the shared part |
| 0.55 | The bar begins to run: three nested shells sink one after the other and become the folds of a cloak | slow push to -13 | catches a drop, it is a coin | GoldShimmer, FabricSlide deep |
| 0.80 | The odds stand. One free brown ear flicks. The eyes open, one, two | still | stops moving | EyesOpen, silence |
| 1.00 | **Card**: colour, he blinks once | end view | RaiseArms | GoldShimmer, BrassSwell |

## 22. Secrets: Secret Kapustochka Emperor, "Scale"
> The biggest thing you have ever pulled opens, layer by layer, and says "pip".
- **Feeling:** awe that turns into love at first sight. **From the clips:** lesson 4 upside down: enormous comes first, tiny is the prize.
- **Times:** `p` is the share of the time from Pop (0) to Card (1) of the egg's Secret show, 2.4 to 3.2 s. Settle is 0.9 to 1.1 s after the Card.
- **Hand-over:** the egg's show ends in its hush, 0.4 s before its Pop, with the closed egg in its hidden world; its own Pop row does not play. From there this pet leads (`RevealFx = "Light"`, `Stage` and `Reveal` of its module; `Stage` gets the time of the Pop and begins 0.4 s before it). The Pop is its entrance, and the shell opens because of it. Own light `#8CFF6A` as a rim on every world.
- **The world answers:** The hidden world makes room: ground and light turn leaf green in slow rings, set pieces near the middle sink a step as if they knelt. Veins of light run from the pet out to the horizon like the veins of a leaf (6 `fx_beam`, flat on the floor).
- **Black shape and climb:** A closed cabbage as big as the picture (scale 3.2 of the pet), black with a green-gold rim, breathing. The odds climb on it like on a hill. The rows open while they climb; in the light of the last one stands a very small second black shape with a crown that is too large.
- **Hush and hit:** light and a dot with a crown; the hit is a pip. The one big sound of the show belongs to the third row, before the silence.
- **Joy:** The emperor lifts its sceptre (a chive), all twelve leaves salute, the crown slips over its eyes. It points at the character: he must salute as well. Then it nods, satisfied.
- **After Settle, and after a skip:** The three rows breathe against each other, the sprout gives orders. A skip shows all rows open, crown on, veins gone.
- **Room it needs:** 22 wide while it opens, 12 wide at rest. The egg's set pieces up to 12 studs out sink or bow before the first row falls.
- **Way out:** the veil of the egg.
- **Sky:** no dome of its own; the hidden dome of the egg stays and takes the colours: emerald and gold veins, cream heart.
- **Own models** (pack Secrets): `prop_leaf_row`. **Shared:** `fx_leaf`, `fx_beam`, `fx_ring`.
- **Quality 1:** Rows as three meshes, no veins. **Reduced motion:** rows open without the drum nod, the push at the end is a cut.
- **Upright phone:** Outer leaves may be cut off left and right, they make it bigger; the sprout is exactly in the middle.
- **Not to be mixed up:** Not the exclusive Huge Banquet Kapustochka (fat, on a litter) and not the Bloom of the Emerald egg (petals far away in the sky): here the leaves are so close that they push the character back.

| p | What happens | Camera | Character | Sound |
|---|---|---|---|---|
| -0.15 | A green light goes on in the closed egg, its veins run out over the floor | the hush view of the egg | looks at the light between his feet | HushIn, StretchCreak soft |
| 0.00 | Something round pushes the shell apart from inside and does not stop growing, the pieces slide down its sides | back to (0, 3, -19) > (0, 6, 0), 44 | StepBack, StepBack, StepBack | GrowLoop, BigRumble |
| 0.22 | The counter climbs. Row one falls open, four leaves like barn doors | one nod | pushed back by a leaf, slides | TempleDrum, CabbageCrunch deep |
| 0.42 | Row two | one nod, a step closer | holds on to its edge | TempleDrum lower, StonePlates soft |
| 0.62 | Row three. Light. We expect a monster | a step closer, 38 | CoverEyes | TempleDrum lowest, ImpactBig, Riser2 |
| 0.80 | The odds stand. In the light: a dot with a crown | quick quiet push to (0, 3, -9) > (0, 3, 0), 30 | takes his hands down | silence |
| 0.90 | Two eyes, extremely strict | still | leans forward | EyesOpen, then "pip": DuckSqueak very small and high |
| 1.00 | **Card**: colour, crown slips | back to the end view | Cheer, then salutes | TrumpetCall, ToyTada |

## 23. Secrets: Secret Phonk Sovereign, "Power"
> The whole hidden world becomes an equaliser, and the one it plays for yawns.
- **Feeling:** the moment when the bass comes in. **From the clips:** lesson 8: one colour per beat, five beats, then all of them at once.
- **Times:** `p` is the share of the time from Pop (0) to Card (1) of the egg's Secret show, 2.4 to 3.2 s. Settle is 0.9 to 1.1 s after the Card.
- **Hand-over:** the egg's show ends in its hush, 0.4 s before its Pop, with the closed egg in its hidden world; its own Pop row does not play. From there this pet leads (`RevealFx = "Light"`, `Stage` and `Reveal` of its module; `Stage` gets the time of the Pop and begins 0.4 s before it). The Pop is its entrance, and the shell opens because of it. Own light `#7A3BFF` as a rim on every world.
- **The world answers:** Every set piece of the hidden world is now part of the music: on each beat the next pair jumps by a stud (`Add` on `set.Pieces`), plates hop in rings. Light is violet to magenta, dark but never black. When the panther lifts a paw everything stops.
- **Black shape and climb:** First only two narrow eyes in the dark, on purpose earlier than with other pets, then a mane of five bars behind them, one per beat, and the odds climb with the bars. The body stays black with a violet rim until the Card.
- **Hush and hit:** a lifted paw stops the world; the hit is the paw comes down.
- **Joy:** It yawns, lays its chin on its paws, the tail tip marks beats two and four. It lifts a paw: music, bars, character stop. Paw down: all goes on. The character dances and is stopped in the middle of it.
- **After Settle, and after a skip:** Membranes and bars go on playing, the panther moves only its eyes. A skip shows throne, light and all five bars at rest height, nothing jumping in the world.
- **Room it needs:** 9 wide, 7 high; it needs the set pieces behind it, so the egg's show leaves at least three pairs standing at its Pop.
- **Way out:** the veil of the egg.
- **Sky:** no dome of its own; the hidden dome of the egg stays and takes the colours: violet to magenta to white, cyan rings.
- **Own models** (pack Secrets): `prop_bar_light`. **Shared:** `fx_note`, `fx_ring`, `fx_cube`.
- **Quality 1:** Three pairs of set pieces jump, no plates. **Reduced motion:** nothing jumps, things light up on the beat; the light changes softly, twice a second at most.
- **Upright phone:** Head and bars are 6 wide; the ends of the throne may be cut off.
- **Not to be mixed up:** DJ Phonk Rabbit works for the music, Neon Phonk Patrik ignores it, the Sovereign owns it. In the Storm Volt egg the bolts of the tree take over the part of the bars.

| p | What happens | Camera | Character | Sound |
|---|---|---|---|---|
| -0.15 | The light goes down like in a theatre in 0.4 s. The egg is only an outline | the hush view of the egg | stands still | BassDrop falling, silence |
| 0.00 | Two eyes, half shut, open in the dark inside the shell; the first beat pushes the shell off like a coat | stays | sees them | Kick, Crack3 low |
| 0.15 | Beat one: a bar of light. Beat two: the next. The counter climbs with them | still, one small nod per beat | knees start to go along | PhonkCowbell, Kick on every beat |
| 0.50 | Bar four and five: a mane, the world behind it jumps along | slow back to (0, 2.4, -17) > (0, 4.4, 0), 40 | dances, own pose, two beats | PhonkBeat, Kick |
| 0.80 | The odds stand. Paw up: everything stops in the air | still | stops on one leg | NeedleDrop, silence |
| 0.90 | The eyes open fully | still | does not dare to put his foot down | EyesOpen |
| 1.00 | **Card**: paw down, light from below, throne, panther, all of it, a yawn | one nod, end view 2 studs further back | jumps into the beat | Bass808, ImpactBig, PhonkBeat to the end, DragonGrowl small as a purr |

## 24. Secrets: Secret Void Bunny, "Mystery"
> Everything goes out, and one point of light begins to draw your pet into the air.
- **Feeling:** very quiet happiness. **From the clips:** lesson 11: here the black shape is not covered up, it is drawn, stroke by stroke, while the odds climb.
- **Times:** `p` is the share of the time from Pop (0) to Card (1) of the egg's Secret show, 2.4 to 3.2 s. Settle is 0.9 to 1.1 s after the Card.
- **Hand-over:** the egg's show ends in its hush, 0.4 s before its Pop, with the closed egg in its hidden world; its own Pop row does not play. From there this pet leads (`RevealFx = "Light"`, `Stage` and `Reveal` of its module; `Stage` gets the time of the Pop and begins 0.4 s before it). The Pop is its entrance, and the shell opens because of it. Own light `#FF8CF0` as a rim on every world.
- **The world answers:** The hidden world becomes a sketch of itself: colours drain into dark violet in 0.5 s, plates sink a hand and only their edges glow a little (Glow at 15 %). Nothing is destroyed; at the Card the colours run back from the bunny outwards.
- **Black shape and climb:** There is no filled shape at first. The line draws: back, tail, paw, paw, chest, head, one ear. The counter runs evenly beside it and stops at the true odds (p 0.55, `HatchClimb`). Then the line hesitates and draws the second ear: the pause comes when the odds already stand, so it promises nothing. Then the inside fills with deep black, and that is the black shape.
- **Hush and hit:** the line hesitates before the second ear; the hit is the line closes.
- **Joy:** Stars drift inside the bunny as in a window. It tilts its head and the line follows a moment later. It jumps once over the character, its line stays in the air for 0.4 s. He draws a small heart into the air with his finger, it stays too.
- **After Settle, and after a skip:** A bright point runs along the line every 3 s. A skip shows the whole line, stars inside, the colours of the world back.
- **Room it needs:** 6 wide, 7 high, and calm: every loop of the egg's show (swirls, streams) ends at its Pop.
- **Way out:** the veil of the egg.
- **Sky:** no dome of its own; the hidden dome of the egg stays and takes the colours: white to magenta on dark violet, stars in cyan and pink.
- **Own models** (pack Secrets): `prop_line_spark`, `prop_line_heart`. **Shared:** `fx_star4`, `fx_spark`, `fx_ring`.
- **Quality 1:** Line in 6 parts as it is, 10 stars. **Reduced motion:** the parts of the line fade in one after the other, the jump is left out.
- **Upright phone:** The bunny is drawn crouching, 5 wide; line and head stay in the middle.
- **Not to be mixed up:** Not Galaxy Patrik (solid body with stars) and not Singularity Cat (ball with a disc). In the Event Horizon egg it is drawn in dark ink on the pale page and gets its light at the Card.

| p | What happens | Camera | Character | Sound |
|---|---|---|---|---|
| -0.15 | Colours drain. One point of light goes on above the closed egg | the hush view of the egg, very slow push | reaches for it | HushIn, GlassHarp |
| 0.00 | The point touches the shell, and it opens without a sound, piece by piece, like a hand | stays | takes his hand back | CrystalTink |
| 0.12 | The point runs: the back, the tail. The counter climbs | follows the point by half a stud | turns his head with the point | ChimeNote rising with every stroke |
| 0.40 | Paw, paw, chest, head, one ear. The counter runs evenly and stops at the true odds: it is over before the drawing is | push to -12 | draws along in the air with his finger | ChimeNote, HarpNote |
| 0.62 | The odds stand. Only now the line hesitates: one ear is missing. Then it draws the second | still | points: there is one missing | ChimeNote, pause, ChimeNote higher |
| 0.80 | The line is closed, the inside fills with black | still | steps back to see all of it | GlassChord, silence |
| 0.90 | Two calm white eyes. They blink | still | waves, very small | EyesOpen |
| 1.00 | **Card**: stars rise inside, the ring in its chest begins to turn, colours run back into the world | end view | hands on his heart, then Cheer | ImpactBig soft, Choir, HarpGliss |

# Comparison

## All shows side by side

No two rows may say the same in more than one column, and the kinds in front of the colon (sky, ground), the style of the main dome and the model of the way out are never shared twice by the same pair. The checker looks at both. The shot that shows the giant for the first time has a column of its own: at most three eggs share its kind (the words before the colon, `revealShot` in `briefs.json`).

| Egg | Takeover: sky | Takeover: ground | Giant | Movement | Camera | Reveal of the giant | Hush | Hit | Way out | Colours, moment by moment |
|---|---|---|---|---|---|---|---|---|---|---|
| **Cloud Egg** (Common) | Iris, Back: dawn clouds swell up behind the egg | Hop, Flat: plates come down as mattresses | a face of cloud hills | breathing in | floats after a feather | Follows: the feather rises and with it the view, until the horizon is a face | held breath, everything hangs | a sneeze | cloud puffs drift apart (`fx_cloud`) | sky blue; cream and blush; pale blue; clean morning |
| **Emerald Sky Egg** (Rare) | Sweep, angle 150: summer runs round the horizon after a sprout | None, Float: a round lawn that goes up like a lift | a flower as wide as the sky | shooting upwards | a lift beside the plant | Pull-back: out and up, he is a dot on a green coin | weightless at the top | petals unfold | petals fall until a gust takes them (`fx_petal`) | stone grey; fresh greens; white clouds; coral on evening cream |
| **North Pole Egg** (Festive) | Fade behind eight strips of blue wrapping paper that tear off | Flip, Flat: plates are floorboards on their other side | a kneeling wooden soldier | tearing off paper | a toy looking up from the floorboards | Tilt up: from the boot over the beard to the hat | the open jaw waits | one bite | scraps of paper are torn from the middle (`fx_confetti`) | sky blue; firelight brown; pine green and red; cream candle light |
| **Storm Volt Egg** (Epic) | Iris, Horizon: petrol clouds stand up like people in an arena | Hop, Broken: the beat turns plates into drum skins over volt-green light | two hands of storm cloud | loading in beats | one hard cut per drum beat | Cuts: one hard cut per drum beat, the hands are in every one | blackout, only the core beats | a clap as wide as the sky | fat bolts open like a zip (`fx_bolt`) | sky blue; petrol and cream; black; volt and violet on wet skins |
| **Sigma Brainrot Egg** (Brainrot) | Fade: suddenly it is a tiled wall, nobody comments on it | Flip, Flat: kitchen chessboard | a rubber duck as big as a house | stop and go like a cake plate | stands still while the kitchen turns | Dead centre: symmetrical, straight back, nobody says a word | dead stop in full light | a tiny squeak | question marks go pop (`fx_question`) | sky blue; turquoise tiles; coral duck; cream melon |
| **Sunburst Gold Egg** (Legendary) | Sweep, angle -90: the shadow pulls the evening round | Drop, Flat: an aisle sinks in two steps | a stone scarab that rolls the sun | light wanders forward | one long walk behind the character | Tilt up: along the aisle to the ridge that moves | one thread of light is left | light arrives | sandstone runs down as sand (`fx_rock`) | late gold on grey stone; apricot, rose, violet; lapis against coral; warm cream |
| **Creator Studio Egg** (Creator) | Fade behind a painted cloth that falls in three folds | None, Flat: stays, only its paint changes | a studio camera as big as a house | cloth falling, lights swinging | counter-shot through the giant lens, ends nose to nose | Counter-shot: first we are the lens, then we see it | round spot, quiet on set | a snapshot that stands still | hearts of the live chat rise (`fx_heart`) | sky blue; coral hall; mint tape; cream photo |
| **Prismatic Mythic Egg** (Mythic) | Iris, Horizon: folds of lilac light grow like petals | Flip, Flat: mother-of-pearl on the other side of the plates | a glass serpent that coils in from the horizon | mirrored turning | straight up until the ring fits the picture | Top view: we rise until the ring closes in the picture | six notes slide into one, pale and still | a clean clack, facets stand apart | crystals fold in a six-pointed star (`fx_crystal`) | sky blue; lilac and mint on pearl; nearly no colour; all colours as small spots |
| **Multiverse Cosmic Egg** (Cosmic) | Iris, Horizon: night closes round us while we fall | Drop, Gone: all plates drop, nothing is left | a gyroscope with worlds as beads | falling | falls with the character until down is forward | Round him: the view turns round him in flight and finds the machine behind us | weight is gone, three rings are one line | a landing | rings fly past like doors (`fx_ring`) | grey stone with a slit of light; ultramarine and violet; peach sun; mint on night blue |
| **Sugar Comet Egg** (Stellar) | Sweep, angle 60: strawberry milk is painted behind the runner | Hop, Flat: biscuits hop up in its wake | a polite silver spoon | racing and splashing | stands on the ground and pans after the runner | It comes to us: the view stands, the Spoon comes down into it | two taps, then the ratchet is wound to the end | a crown of frosting splashes up | gumdrops pile up and roll away (`fx_gumdrop`) | sky blue; strawberry milk; biscuit and cream; silver and mint |
| **Ice Ring Egg** (Glacial) | Sweep, angle 0: the line takes the sky along | None, Flat: glazes over, no plate moves | an ice skate as big as a ship | sliding | bobsled low over the ice, then from high above | Ride beside: low next to the blade, then a stop for the pirouette | every sound is gone | one slice, and every sound comes back | a frozen window melts from a breath (`fx_ice`) | warm grey stone; jade and white; one coral stripe; pure white |
| **Toxic Ooze Egg** (Toxic) | Fade behind ten long drips of wet sky | Drop, Flat: plates sink, slime closes the joints | a slime professor outside the jar | swelling | is pushed back by the bubble | Counter-shot: from outside through the goggles, then his face | the skin squeaks flat and stops | a cork out of the lid of the world | slime runs down, a wiper takes it off (`fx_drop`) | sky blue paint; glowing greens; violet bubbles; lamp yellow |
| **Arcade Egg** (Neon) | Fade behind square pixels that fall row by row | Hop, Flat: plates hop in steps of a sprite | a level that is a face | hopping in steps | flat side view that swings into depth | Swing: flat side view that swings into depth | pause: frozen in the jump, three greys | three clicks of a lock | pixels stack up and drop (`fx_cube`) | sky blue with one black square; cyan on dark violet; three greys; full colour |
| **Dragon Forge Egg** (Infernal) | Fade: burns down to embers | Drop, Broken: broken from below, orange gaps | an old dragon with glasses | hammering | one step closer with every blow | Detail first: one glass of the glasses, then all of him | the hammer hangs, the fire is blue and still | the last blow | burns through like paper (`fx_flame`) | grey stone; orange gaps on aubergine; blue flame; cream white metal |
| **Kraken Pearl Egg** (Abyssal) | Iris, Top: the sea closes over us from a bubble | Drop, Flat: sinks with us, sand and shells | a kraken made only of rings of light | sinking | one endless glide backwards | Pull-back: endless, there is always one more row | the lights go out one by one | the pearl lights up, soft | bubbles burst from the middle (`fx_bubble`) | sky blue; sea green to deep blue; mint and coral dots in the dark; pearl light |
| **Time Rift Egg** (Chrono) | Sweep, angle 180: the sun runs backwards | None, Broken: broken from the start, mends itself | a pendulum with a small door in it | there and back | swings against the pendulum | From the side: the bob crosses the picture from right to left | it hangs at its turning point, the tick is missing | the same explosion a second time | glass flies together and slides up (`Glass`) | sky blue; every time of day in one second; petrol and copper; mint and cream |
| **Event Horizon Egg** (Void) | Fade behind a spiral that runs into the egg | Drop, Gone: plate after plate is eaten | the egg itself, grown by everything it eats | everything slides inwards | vertigo: back and wider while the egg keeps its size | Sideways ride: along a wall that does not end | an empty pale page (Common: only a point) | one drop: plop | discs shrink to a point that opens as a ring (`fx_disc`) | sky blue; violet storm; black with a thin orange edge; pale empty page |
| **Halo Egg** (Divine) | Iris, Top: a well of light opens above | None, Float: plates float as wide steps | a bell with the egg as its clapper | being lifted | low from the side, lifted like a held breath | From the side: bell, thread, egg and he in one picture | muffled, feathers on every ear | one bell stroke that shakes nothing | feathers, breathed away (`fx_feather`) | sky blue; peach, rose, lilac; rose gold; cream white |
| **Golden Patrik Egg** (Patrik) | Fade: somebody has switched on the evening | None, Flat: does not move, is a carpet now | a mountain with hare ears that does nothing | none at all | one locked shot | Locked: only the lens opens | waiting longer than is comfortable | a blink | cabbage leaves are laid down one by one (`fx_leaf`) | daylight with a lamp on; cabbage green and carpet red; evening blue; six calm test colours |
| **the vault** (_exclusives) | Iris, Top: steel shutters close | Flip, Flat: ring by ring to a vault floor | a round vault door as big as a house | turning and unlocking | follows a torch beam that knows too little | Pull-back: the lamps go on, the porch sinks | two people listen at the same door | the door falls flat | cog wheels close like a lock (`fx_gear`) | sky blue; petrol steel; brass and mint; velvet light |

## The four secret pets

| Secret pet | What is big | Movement | Camera | Hush | Hit | Colours |
|---|---|---|---|---|---|---|
| **Secret Golden Patrik** | a gold bar as tall as a door | falling, then melting | stands still in front of a slab | nothing moves round the bar | the heaviest thud | dull gold on the dark colours of the world |
| **Secret Kapustochka Emperor** | a cabbage as big as the picture | opening in rows | back first, then very close | light and a dot with a crown | a pip | emerald and gold veins, cream heart |
| **Secret Phonk Sovereign** | a mane of five bars of light | jumping on the beat | one nod per beat | a lifted paw stops the world | the paw comes down | violet to magenta to white, cyan rings |
| **Secret Void Bunny** | one line of light | drawing | follows a point of light | the odds stand, the line hesitates before the second ear | the line closes | white to magenta on dark violet, stars in cyan and pink |

## Domes

| Egg | Main sky | Others |
|---|---|---|
| Common | clouds | `dome_dream` clouds |
| Rare | clear | - |
| Festive | embers | `dome_snow` clear |
| Epic | storm | `dome_root` storm |
| Brainrot | grid | `dome_foam` waves |
| Legendary | rays | `dome_moon` clear |
| Creator | rays | `dome_stadium` clear |
| Mythic | aurora | `dome_shell` clear |
| Cosmic | nebula | `dome_plaza_big` clear |
| Stellar | waves | `dome_party` clear |
| Glacial | aurora | `dome_paper` clear |
| Toxic | clouds | `dome_desk` clear |
| Neon | grid | `dome_hall` embers |
| Infernal | embers | `dome_star_forge` nebula |
| Abyssal | waves | `dome_surface` clouds |
| Chrono | nebula | `dome_sand` rays |
| Void | storm | `dome_page` clear, `dome_tree` clear |
| Divine | rays | `dome_echo` aurora |
| Patrik | clouds | `dome_test` grid |
| _exclusives | clear | - |

## Legendaries that end with a small joke

| Egg | The joke, once, from Card + 1.2 to Card + 3.0 |
|---|---|
| Common | the giant pulls a cloud over its nose and the character sneezes a tiny tchi |
| Festive | he salutes so smartly that his beard falls off |
| Epic | after the drum solo of the century one huge finger taps a tiny triangle |
| Brainrot | after the giant squeak a second one comes out by mistake |
| Creator | the frame sinks round the character, and at the click the microphone hangs in front of his face again |
| Stellar | the spoon steals a bit of frosting and wiggles with delight |
| Toxic | the cork comes down again, exactly on the professor's head |
| Infernal | the smith hiccups and his smoke ring lands round the character's neck |
| Abyssal | the arm tip pats the character's head twice |
| Chrono | the hall trembles for twelve strokes and a cuckoo as small as a thumb comes out |
| Void | the small stone comes back last and lies down where it was |
| Patrik | the cabbage moon moves one centimetre closer |

The others end calm on purpose: a joke after every show is no joke.

## The hidden worlds of the Secrets

| Egg | What is behind the world | How we get there |
|---|---|---|
| Common | The dream with the moon that has the egg's face | a dream bubble grows out of the nightcap and takes us in: in the dream the moon wears the egg's face |
| Rare | The picnic blanket of the giants | a gardener's glove plucks us and counts five petals, the fifth is a blanket |
| Festive | The snow night in which two mittens hold our box | the room is a box, two mittens lift its lid and shake the parcel |
| Epic | The underside of the storm with the tree of lightning | we fall through the drum: rain falls upwards and a tree of lightning grows |
| Brainrot | The bath sea full of ducks | somebody pulls the plug, and in the bath below rows of ducks bow |
| Legendary | The temple by moonlight with the stone cat | the sun is gone, and in the moonlight a stone cat pushes the egg off the altar |
| Creator | The evening stadium with the drawing lights | we fly through the lens into a stadium where lights draw the egg in the sky |
| Mythic | The inside of the big egg | the ring closes over us: we are inside an egg and somebody knocks from outside |
| Cosmic | The plaza where the player is the giant | the machine is a toy on the plaza, and our own giant hand opens the door beside us |
| Stellar | The birthday cake as wide as the horizon | the dough rises into a birthday cake with a candle like a tower, and it is a trick candle |
| Glacial | The pop-up palace of thin ice | the lake folds up along its lines like a pop-up book and is a palace |
| Toxic | The desk by lamplight, on the tip of the professor's nose | the bubble lands on the professor's nose, and his laugh bursts it |
| Neon | The dark arcade hall in front of the cabinet | the token falls out of the picture: the game was the screen of a cabinet as high as a tower |
| Infernal | The forge under the open night sky | the hammer breaks, so they go up the chimney and strike with a star |
| Abyssal | The shallow sea in a pink morning, on the kraken's hand | we have been standing on its open hand, and it lifts us into a pink morning |
| Chrono | The inside of the hourglass | we stand in an hourglass as big as a valley, and somebody turns it over |
| Void | The pale page with the tree of skies | on the empty page a tree grows whose fruits are skies |
| Divine | The dawn in the ring of the eight echo bells | the stroke opens nothing, but its echo comes back as eight bells that stand round us |
| Patrik | The test card with a television in which our own room stands | the mountain has a remote control and is not interested in our world |

## Room for the four secret pets in the 19 hidden worlds

The egg's show must leave its hidden world like this when it ends in its hush. The free width is in studs round the egg; the Emperor needs 22 while it opens. A floor that is not made of plates is still built from the plates of `World:Ground`, tinted, so that gold rings and jumping rings work everywhere. The Sovereign uses three pairs left and right; where the pieces cannot be reached, the pet brings its own `fx_cube` bars. For the Void Bunny everything in the last column stops at Pop - 0.4 s.

| Egg | Floor and free width | What turns to gold for Golden Patrik | What makes room for the Emperor | The three pairs of the Sovereign | What stops for the Void Bunny |
|---|---|---|---|---|---|
| Common | mattresses on dark blue, 40 | mattress covers | mattresses float outwards | cloud banks | the falling stars |
| Rare | picnic blanket, 60 | the squares of the blanket | cup and petals slide back | petals that stand like sails | the pollen |
| Festive | snow, 50 | snow plates | the mittens lift the box walls away | baubles in the snow | the flakes |
| Epic | wet drum floor, 40 | drum skins | nothing stands nearer than 14 | branches of the tree, left and right | the rain |
| Brainrot | a raft of bath foam, 26 | foam plates | foam sinks, ducks swim back | the three nearest pairs of ducks | foam and drops |
| Legendary | temple floor, 30 | sandstone plates | the altar sinks | columns by moonlight | the dust |
| Creator | the pitch, 60 | squares of the pitch | nothing stands nearer than 20 | floodlights on the stands | the drawing lights |
| Mythic | pearl floor inside the shell, 36 | pearl plates | crystals fold away | crystals along the wall | dust of light |
| Cosmic | the plaza, 60 | plaza plates | the toy gyroscope is pushed aside | the three toy worlds and their rings | the light in the door |
| Stellar | icing on the cake, 40 | icing plates | the candle stands 24 behind | the small candles of the cake | sprinkles and smoke |
| Glacial | the palace hall, 28 | floor tiles of ice | arches fold back flat | the towers on both sides | ice dust |
| Toxic | the nose, a green hill of 30 | slime plates on the hill (tint) | the hill flattens a little, nothing stands on it | his two hands beside the nose, three finger pairs | the small bubbles |
| Neon | the coin tray, 34, dark metal plates | tray plates | the token rolls aside | lamps of the machines left and right | the picture on the screen |
| Infernal | forge on a peak, 26 | stone plates | anvils and chains sink | the peaks left and right | sparks |
| Abyssal | the open hand, a sand floor of 28 between the fingers | sand plates | the fingers open flat | the fingers | the waves (they stand still) |
| Chrono | sand floor of the hourglass, 34 | the hill of sand, tint | the hill has just shot upwards | gears half sunk in the sand | the falling sand |
| Void | the page, no edge | no plates: a gold ring runs over the page | the branches lift | the fruits of the tree | the light in the fruits |
| Divine | floating steps, 26 | the steps | steps drift outwards | the echo bells | the feathers |
| Patrik | meadow before the big television, 50 | carpet and meadow plates | sofa and lamp slide aside | sofa and lamp, two trees, the ears of the mountain | the television |
