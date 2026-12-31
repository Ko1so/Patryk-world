# Exclusive pets (folder `eggs/_exclusives`)

Nine pets that are bought or earned with the pass: five in the Exclusive Egg (50 / 30 / 14 / 5 / 1 %), four in the Heist Pass and the Forever Pack. Odds, cash and rarity stay as they are; one name is new (Huge Banquet Kapustochka). They must never look like a recoloured egg pet, and their quality must be visible at once: people pay for them.

**What makes them one family.** The heist crew of Patrik: everyone has a vehicle, a stage or a tool. That is also the difference to all egg pets, which are only themselves. Rule for the five Patriks: see the Patrik rule in `eggs/GoldenPatrikEgg/BRIEF.md` (he never smiles, never hurries; everything happens around him).

**Rules for all nine**
- 4,600 triangles, 16 meshes, vehicles and props included.
- The silhouette is decided by the vehicle or tool; it has to be recognisable as a black shape at 64 pixels.
- No brand, no real car model, no logos, no text.

## Show
The whole hatch show (world, beats, camera, character, sounds, own models, skies): `eggs/SHOWS.md`, section 20, "The vault door". Colours of further skies: `eggs/briefs.json`.

These pets have no roll: no climbing odds, and their own label on the card instead of COMMON.

## Colours
| Role | Hex | Use |
|---|---|---|
| Cover | `#16202E` | fills the screen between lobby and stage |
| Main | `#C9A24B` | egg and biggest shapes |
| Accent | `#38E0C8` | the one thing you should look at |
| Light | `#FFF6DF` | highlights, flash, card |
| Dark | `#0C131D` | shadows, outlines, pupils |

Core light `#D8F7EE` until the rarity light. Main sky, stops (height, colour): [-1, `#0C131D`], [-0.1, `#1B2A3D`], [0.2, `#2F4A5E`], [0.6, `#1A2636`], [1, `#0C131D`]

## Pets

### Neon Phonk Patrik
`pet_neon_phonk_patrik`. Body plan: hare standing on a pumping subwoofer. Exclusive Egg 50 %, Legendary.

- **Silhouette.** Patrik upright on a round subwoofer as wide as he is tall. Neon tubes trace his ears, shoulders and arms like the lines of a night-time sign.
- **Face.** Flat mouth, wide dark eyes reflecting cyan. The loudest place in the world, and he hears nothing special.
- **Colours.** Violet-black fur, tubes magenta and cyan (glow), subwoofer black with a cyan ring.
- **Idle.** The membrane pumps, he goes up and down with it by a finger, stiff as a board; the tubes light up in time from the feet to the ear tips. One ear flick against the beat.
- **Reveal.** Comes up with the membrane of the subwoofer: once too far, then exactly right.
- **Why it is worth its place.** Entry pet of the Exclusive Egg and still a statement: own light, own stage, one clear joke.
- **Parts.** torso, head, eyes, earL/R, tubesA, tubesB, box, cone.

### Kapustochka Knight
`pet_kapustochka_knight`. Body plan: cabbage knight on a carrot hobby-horse. Exclusive Egg 30 %, Creator.

- **Silhouette.** A round little cabbage in leaf-plate armour rides a hobby-horse made from a carrot; leek as a lance, pot lid as a shield, a feather of chives on the helmet.
- **Face.** Under the visor only two very determined eyes; when it opens, a much too friendly smile.
- **Colours.** Cabbage green, silver steel, orange carrot horse with a wool mane, red ribbon.
- **Idle.** Rocks on the spot, the visor falls shut, it lifts it with the lance, the visor falls shut.
- **Reveal.** The hobby-horse rears on the spot, the visor falls shut.
- **Why it is worth its place.** The most heroic of the cabbages and the only pet that rides. Strong diagonal silhouette with the lance.
- **Parts.** torso, eyes, visor, armL/R, legL/R, prop (lance), shield, horse.

### Deadpan Patrik
`pet_deadpan_patrik`. Body plan: plain hare with a mug, and a shadow that dances. Exclusive Egg 14 % and Forever Pack 8, Mythic. The shadow is a thin solid (0.15 studs), 1.2 studs behind him, never a real light shadow.

- **Silhouette.** The plainest hare in the game: brown, upright, arms at his sides, a mug in one paw. Behind him stands his shadow, flat, violet-black, one and a half times his size, and it is having the night of its life.
- **Face.** The reference face for all Patriks: wide dark eyes straight ahead, flat mouth, thousand-yard stare.
- **Colours.** Hare brown, cream belly, white mug, shadow violet with a thin mint rim.
- **Idle.** He: nothing, sip every 9 s. The shadow: shuffle, spin, hands up; when he blinks it freezes in the same pose as he, and when he does not look it goes on.
- **Reveal.** He is simply standing there. The shadow arrives late and dances.
- **Why it is worth its place.** The purest form of the joke "everything happens around him", with a second character that you only notice at second glance.
- **Parts.** torso, head, eyes, earL/R, armR, mug, shTorso, shHead, shArmL/R, shLegs.

### Void Cabbage Hare
`pet_void_cabbage_hare`. Body plan: leaping hare wound out of dark cabbage leaves, seen from the side. Exclusive Egg 5 %, Cosmic.

- **Silhouette.** A long leaping hare on all fours whose body is wound from dark cabbage leaves like a wicker basket; through the gaps shines a green void. Leaf ears stream behind.
- **Face.** Two bright green eyes without pupils, alert, not evil; a small clover in the mouth.
- **Colours.** Aubergine leaves with lime veins, inside lime glow, violet ear tips.
- **Idle.** Runs on the spot in long leaps; with every leap two leaves come loose at the back, tumble along and wrap themselves on again at the front.
- **Reveal.** A heap of dark leaves winds itself up into a hare in mid-leap, on the spot.
- **Why it is worth its place.** The fastest silhouette among the exclusives; hollow body with light inside, the leaf motion never repeats.
- **Parts.** torso, core, head, eyes, earL/R, legFL/FR/BL/BR, leaf1-3, tail.

### Huge Banquet Kapustochka
`pet_huge_banquet_kapustochka`. Body plan: fat emperor on a litter carried by four sprouts. Exclusive Egg 1 %, Cosmic, always huge. Was "Huge Kapustochka Emperor". Different from the Secret one: that emperor is tiny and floats in a blossom.

- **Silhouette.** A mighty, very round cabbage emperor sits on a cushioned litter with a canopy, held up by four small sprouts whose legs tremble. Double chin of leaves, moustache of parsley, crown the size of a flower pot, a ring on every leaf finger.
- **Face.** Satisfied and sleepy, eyes almost closed with contentment; the four sprouts sweat and keep smiling.
- **Colours.** Rich green, purple cushions, gold wood, red canopy with cream fringe.
- **Idle.** The litter sways, one sprout sags, the others compensate, the canopy swings; he reaches for a grape without opening his eyes.
- **Reveal.** The litter sags to the floor, the four sprouts tremble, push, and hold.
- **Why it is worth its place.** One per cent, and it should look like it: a whole procession as one pet, five characters, the heaviest feeling in the game.
- **Parts.** litter, canopy, torso, head, eyes, brow, crown, armL/R, sproutFL/FR/BL/BR.

### Heist Courier Hare
`pet_heist_courier_hare`. Body plan: leaning hare on a scooter with an egg box. Heist Pass and Forever Pack 2, Epic. No company logos on the box.

- **Silhouette.** Seen from the side, head turned to us: slim hare in full forward lean on a small scooter, flight goggles, scarf standing out straight behind, a delivery box as big as the hare on its back with a glowing egg in it.
- **Face.** Goggles down, tongue at the corner of the mouth, total focus.
- **Colours.** Sand brown, blue scarf and box, yellow scooter, cream goggles.
- **Idle.** Leans left, leans right, the box lags behind, the egg looks out of the lid and ducks.
- **Reveal.** Side-on; the scooter dips, one black tyre mark (`ctx:Block`, Stage) behind it.
- **Why it is worth its place.** First pet of the pass: it tells you what the game is about (carry the egg, be fast).
- **Parts.** torso, head, eyes, earL/R, scarf, box, lid, scooter, wheelL/R, armL.

### Lockpick Bunny
`pet_lockpick_bunny`. Body plan: tiny burglar living in a giant padlock. Heist Pass and Forever Pack 4, Legendary.

- **Silhouette.** A big round brass padlock on two feet; its door stands open and in it sits a very small bunny with an eye mask. The shackle on top forms two loops like ears, two lockpicks stick in it like hatpins.
- **Face.** Caught-in-the-act grin, eyes left, eyes right.
- **Colours.** Brass (metal), dark blue-grey bunny, yellow mask, red velvet inside.
- **Idle.** Checks left and right, pulls the door shut; the lock tiptoes two steps; the door opens a crack.
- **Reveal.** A closed padlock. Click, click, clack: the shackle jumps up, the little door swings open, there it sits.
- **Why it is worth its place.** House and thief in one, a mechanism that really unlocks: the prop is the pet.
- **Parts.** torso (lock), shackle, door, bunny, eyes, bunnyEars, pickL/R, legL/R, coin.

### Getaway Patrik
`pet_getaway_patrik`. Body plan: hare at the wheel of a tiny overloaded car. Heist Pass and Forever Pack 6, Creator.

- **Silhouette.** Seen from the side, his head turned to us: a small rounded convertible (own design), far too small for him: his knees are at his ears. Back seat full of eggs in seat belts, a money bag on the bonnet, one paw on the wheel, the other hanging out of the window.
- **Face.** Flat mouth, stare straight ahead. Behind him somebody is chasing him. Not his problem.
- **Colours.** Brown hare, brick-red car, cream roof seam, eggs in six colours, chrome.
- **Idle.** Wheels turn, the car hops, eggs jump in their belts, exhaust puffs hearts of smoke; he changes gear once every 8 s, for no reason.
- **Reveal.** The car spins once on the spot, handbrake, side-on; one parcel falls off.
- **Why it is worth its place.** A whole film scene as a pet; the hardest-working car in the game with the calmest driver.
- **Parts.** car, wheelF, wheelB, torso, head, eyes, earL/R, armR, eggs1, eggs2, bag.

### Huge Cyber Patrik
`pet_huge_cyber_patrik`. Body plan: giant mech with a small hare in an armchair. Heist Pass tier 30, Mythic, always huge.

- **Silhouette.** A broad-shouldered mech with big fists, two antenna ears and a round glass cockpit in the chest; inside sits a normal small Patrik in a patterned armchair, one paw on a single red button.
- **Face.** The mech has a screen face that shows feelings (angry, delighted, heart). Patrik does not.
- **Colours.** Gunmetal and petrol, cyan light lines, orange warning stripes, armchair wine red.
- **Idle.** The mech flexes, cheers, checks its fists; Patrik sits. Every 10 s he presses the button: the mech freezes, he takes a sip, presses again.
- **Reveal.** The mech kneels and closes its glass over the armchair, stands up. He has not put the cup down.
- **Why it is worth its place.** Last reward of the pass: size, light, many moving plates, and in the middle of it the smallest and calmest character.
- **Parts.** torso, head, faceA, faceB, earL/R, armL/R, fistL/R, legL/R, chair (with Patrik), glass.
