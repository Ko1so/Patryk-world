# Secret pets (folder `eggs/_secrets`)

Four flagships. Today they come only from heist eggs of Epic or better (0.08 % base, 0.5 % cap, one of the four with equal chance, 4x cash, always HUGE). Every egg has a Secret show all the same, so nothing breaks if that rule changes. Odds, cash and names stay as they are.

**What makes them one family.** Each of the four answers the question "what is bigger than a legendary?" in a different way: wealth (Golden Patrik), scale (Kapustochka Emperor), power (Phonk Sovereign), mystery (Void Bunny). Each one works through ONE clear idea, not through more decoration.

**Rules for all four**
- They appear inside 19 different worlds, so they bring their own rim light: a thin edge in `#FF4ED6` or their own light colour painted into the outline side of the skin. Test each one on a white, a dark and an orange background.
- The egg's Secret show ends in its hush, with the closed egg in its hidden world. The Pop is the entrance of the pet: it opens the shell, and from Pop - 0.4 s to Settle the pet leads. Beats in `eggs/SHOWS.md`, `RevealFx = "Light"`, props and light through `Stage`. Exactly one `ImpactBig` in the whole show, and it is the pet's. What stands in each of the 19 worlds: table "Room for the four secret pets" at the end of `eggs/SHOWS.md`. No walking, no steps.
- Models of their entrances (pack Secrets): `prop_gold_bar`, `prop_gold_shell`, `prop_leaf_row`, `prop_bar_light`, `prop_line_spark`, `prop_line_heart`.
- Budget as for every pet: 4,600 triangles, 16 meshes. Quality goes into the face, clean curves and the idle.
- They are always shown HUGE (1.22x in the show, 3.5x in the world): bevels and outlines must also look good at 12 studs height.
- Body plans must stay unique in the whole game.

## Show
How they come, from 0.4 s before the Pop to Settle, in every egg: `eggs/SHOWS.md`, sections 21 to 24.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#1A0B24` | fills the screen between lobby and stage |
| Main | `#FF4ED6` | egg and biggest shapes |
| Accent | `#FFE08A` | the one thing you should look at |
| Light | `#FFF2FB` | highlights, flash, card |
| Dark | `#120616` | shadows, outlines, pupils |

Core light `#FF9AE6` until the rarity light. Main sky, stops (height, colour): [-1, `#120616`], [-0.1, `#3A1150`], [0.15, `#7A2A8E`], [0.6, `#2B1248`], [1, `#120616`]

## Pets

### Secret Golden Patrik
`pet_secret_golden_patrik`. Body plan: solid gold hare monument with four bowing cabbages. Not to be confused with The First Patrik (small, wild, no gold on him) and Patrik Emperor (robe, crown, sceptre).

- **Silhouette.** Patrik, taller and narrower than any other hare, on a low round step. Liquid gold has run over him and set: long smooth folds from the shoulders to the floor like a cloak, thick drops at the ear tips. Four fist-sized kapustochkas stand around him.
- **Face.** Flat mouth, wide dark eyes. The left eye and the tip of one ear are not covered by gold: brown fur, dark tip. Somebody poured gold over him and he did not think it was worth moving for.
- **Colours.** Polished gold (metal) with warm orange in the folds, hare brown at the free ear and eye, fresh green cabbages, cream step.
- **Idle.** He does nothing. Every 4 s the cabbages bow one after another in a wave. Every 11 s a coin forms at one ear tip, falls, bounces twice, and is carried away by a cabbage. One ear flick (the brown tip) every 7 s.
- **Reveal.** A gold bar as tall as a door lands on the closed egg and opens it (`prop_gold_bar`, `Stage`). Two ears push out of its top, ting, ting. Three nested shells (`prop_gold_shell`) run down one after the other and become the folds of his cloak. One brown ear flicks, the eyes open, left first. With the colour he blinks once and the four cabbages bow.
- **Why it is worth its place.** The joke, the wealth and the character in one picture. It must look expensive: long clean reflections, no ornaments, one single detail that breaks the gold.
- **Parts.** torso, cloak, head, eyes, earL/R, step, cab1-4, coin.

### Secret Kapustochka Emperor
`pet_secret_kapustochka_emperor`. Body plan: three-row leaf lotus with a tiny floating sprout emperor. The exclusive Huge Banquet Kapustochka is the opposite: heavy, fat, carried on a litter. Here the emperor floats and is tiny. Group leaves in pairs if the mesh limit gets tight.

- **Silhouette.** A gigantic opened cabbage blossom of twelve leaves in three rows, twice as wide as high. In the middle, hovering, a baby sprout no bigger than an egg, wearing a crown that is three times too large and holding a sceptre that is really a chive.
- **Face.** The sprout looks extremely strict: tiny brows, tiny pout, cheeks puffed. The crown slips over its eyes and it pushes it up again.
- **Colours.** Outer leaves deep emerald with gold veins, inner leaves lighter to pale lime, blossom heart cream with soft glow, crown gold with pink stones.
- **Idle.** The three rows breathe against each other (outer 6 degrees, middle 10, inner 14). The sprout gives orders: points left, a leaf moves; points right, a leaf moves; the crown slips.
- **Reveal.** A closed black cabbage as big as the picture (`prop_leaf_row`, `Stage`); three rows of leaves fall open like barn doors, and in the light stands a dot with a crown. Pip. With the colour the crown slips and the leaves salute.
- **Why it is worth its place.** Largest shape, smallest hero: the biggest build-up of the game for the tiniest face, which is why nobody forgets it.
- **Parts.** leafA, leafB, leafC, leafD (outer), leafE, leafF, leafG (middle), leafH, leafI (inner), torso (sprout), eyes, crown, prop (chive).

### Secret Phonk Sovereign
`pet_secret_phonk_sovereign`. Body plan: chrome panther lying on a speaker throne. Five bar parts are enough (outer bars in pairs). DJ Phonk Rabbit works for the music, the Sovereign owns it. Neon Phonk Patrik ignores it.

- **Silhouette.** A long black panther lies across a throne of two huge subwoofers, front paws crossed, tail hanging down. Its mane is an equaliser: five bars that stand up like a crown of light behind the head. A cowbell hangs at the collar.
- **Face.** Narrow glowing eyes, chin on the paws, a single gold fang. Bored royalty; the eyebrows move on the beat.
- **Colours.** Black chrome with violet and magenta edge lights, bars from violet through magenta to white, membrane rings cyan, gold fang and bell.
- **Idle.** Everything around it plays: membranes push, bars jump, the tail tip marks the second and fourth beat. The panther itself moves only its eyes. Every 8 beats it lifts one paw, and the music (only the bars) stops until the paw comes down again.
- **Reveal.** Two half-shut eyes in the dusk, then five bars of light behind them, one per beat (`prop_bar_light`, `Stage`). One paw goes up: everything stops. With the colour the paw comes down, the light goes on from below, and it yawns.
- **Why it is worth its place.** Rules by stillness: it controls the beat instead of dancing to it. Its equaliser crown makes it recognisable from across the whole map.
- **Parts.** throne, coneL/R, torso, head, jaw, eyes, pawR, tail, bars1-5.

### Secret Void Bunny
`pet_secret_void_bunny`. Body plan: bunny drawn in the air with one line of light. Not the same as Galaxy Patrik (solid body with galaxy paint) and Singularity Cat (ball with a disc). The line has to be a real tube of constant thickness (0.12 studs), closed, no gaps.

- **Silhouette.** A crouching bunny that consists only of its outline: one thick unbroken line of light in space that forms ears, back, tail, paws and face. Inside: nothing, a deep black with two slowly drifting star fields. In the chest a tiny black hole with a ring as a heart.
- **Face.** Two calm white eyes and a small three-stroke mouth, also just line. It tilts its head and the line follows a moment later.
- **Colours.** Line white to magenta, inside black-violet with cyan and pink stars, heart ring orange.
- **Idle.** A brighter point of light runs along the line all the way round every 3 s; the ears are redrawn slightly differently each time. The stars inside move slower than the bunny (it is a window, not fur). Heartbeat: the ring pulls the line inwards by a hair.
- **Reveal.** A point of light (`prop_line_spark`, `Stage`) draws it: back, tail, paws, chest, head, one ear, while the counter runs evenly to the true odds. Only when the odds stand does it hesitate, and draw the second ear. The inside fills with black, two white eyes open. With the colour stars rise inside and the ring in its chest (`prop_line_heart`) turns.
- **Why it is worth its place.** It is the only pet that is drawn instead of built. No other animal in the game has this silhouette, and the reveal is the pet itself.
- **Parts.** inside, line1-6, earL/R, eyes, mouth, heart, tail.
