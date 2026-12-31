# Review of the 19 egg briefs

Reviewed: `eggs/BRIEFS.md`, `eggs/briefs.json`, all 21 `BRIEF.md` files, against `src/client/Hatch/*`, `EGG_GUIDE.md` (written while this review ran), `eggs/_base/tools/*`, `HatchSounds.luau`, `docs/PATRYK_STUDY.md` and the configs at commit 25db3d9. Nothing was repaired. Nothing was seen in Studio; everything below comes from reading the briefs and the code, plus small calculations.

**Verdict: needs fixes.** The ideas are strong and most eggs are clearly different. The numbers are clean. The problems are: what happens after the pop is written twice and contradicts itself, several things cannot be done with the system as it is, five eggs hide their own rarity light, and the shows share one skeleton.

## Checked and fine
- Own script, separate from the builder's: all 124 egg pets are covered, none missing or double. The ten space eggs keep weights and multipliers. The checker also covers 4 secret and 9 exclusive pets. 137 unique names.
- Weights sum to 1000 in all 19 eggs, exactly one pet under 1 %, average cash x1.135 to x1.149.
- `briefs.json` and the BRIEF.md files agree on timing, colours, weights, tiers and body plans.
- Settle of every tier is inside `HatchConfig.TierSeconds`. Pop < Card < Settle.
- No name of a real person is left. No trademark search was done.

## High

### H1. After the pop every brief has two different choreographies
Each pet has its own Reveal, and each egg has a last beat that also tells the pet what to do. `HatchReveal` adds a third one: the shared spin-jump. Nobody says which wins. Clear contradictions in the Legendary shows:

| Egg | The egg's last beat | The legendary pet's own reveal |
|---|---|---|
| Neon | "comes down the staircase, last step, pose" | Final Boss Dino is a floating head with two fists; "screen dark; fist left, fist right" |
| Cosmic | "walks out of the tunnel" | Multiverse King is a nesting doll, "the next larger one drops over it" |
| Creator | "takes the camera, puts it down, bows" in full light | Livestream Octopus "in the dark, eight small lamps" |
| Abyssal | "floats in front of the huge iris, then lit" | Abyss Angler "Darkness. The little fish says hello" |
| Infernal | "comes out of the glow" | Immortal Phoenix rises from ash on the anvil |
| Glacial | "stands in mirror-smooth ice" | Abominable Yeti: mountains come up first |
| Stellar | "turns on the top cake layer like a cake figure" | Birthday Cupcake Cat lands floor by floor |
| Common | "sinks slowly on a cloud bed" | Counting Sheep lands asleep, lambs fall on it |

HUGE pets of any weight also play the Legendary show, so its ending can never depend on a walking pet. `EGG_GUIDE.md` section 9 gives the split: the show owns `CF`, the pet's Reveal owns the parts and lasts 1.5 s.

**Change:** add to the house rules: "After Pop the egg only brings the pet to Home as one stiff piece (drop, rise, slide, float) and moves set, light and camera. Everything with limbs, props or acting belongs to the pet's Reveal and happens on the spot." Then rewrite the last beat of all 76 scenes to fit. Neon Legendary: "cubes build a round boss platform with a light ring, camera drops to floor height." Cosmic: "the portals close one behind the other and leave a ring of light on the nexus disc." Creator: "the house lights follow the pet; the selfie comes at Settle minus 0.8 s and is a camera move only."

### H2. The Secret scenes and the secret pets contradict each other
`_secrets/BRIEF.md`: the egg's scene ends at Pop, the rest belongs to the pet. All 19 egg briefs still stage the pet after Pop: "steps out along a petal", "steps down three ice steps", "steps over the threshold", "takes one selfie". The four secret pets are a gold monument, a lotus, a panther lying on a throne and a line drawing. None of them walks. The Phonk Sovereign and Void Bunny reveals start in total darkness, while Halo, Sunburst and Cloud end in a sunrise. Phonk Sovereign needs seven beats plus speakers plus a yawn; there are 2.3 to 2.9 s.

**Change:** end every Secret scene with the same hand-over: "0.4 s before Pop the stage dims to the secret palette and only the pet's own light remains; the egg's world comes back at Card." Phonk Sovereign: bars rise in three groups inside 0.9 s, speakers kick at 1.0 s, yawn moves to the idle.

### H3. Many reveals and idles need things a pet cannot do
`PetMotion.Reveal(pet, t)` only gets the pet. It has no props, light, darkness, particles or sound, and `Puppet` has no colour per part.
- Needs props that do not exist: Prank Monkey (present, glove on a spring), Doodle Chameleon (painted stroke), Arcade Dino (bonus block), Patrik Emperor (carpet, trumpet), Star Unicorn (rainbow curve), Tachyon Overlord (three fading copies), Secret Golden Patrik (gold bar as tall as a door, three nested shells).
- Needs darkness: Angler Fish, Abyss Angler, Livestream Octopus, Final Boss Dino, Phonk Sovereign, Void Bunny.
- Light that runs over one single part: Cyber Raccoon tail bands, Sun Lion mane rays, Emerald Ear kernels, Timeless Fox dial dots.
- Livestream Octopus: 12 planned parts plus eight lamps that light one by one is about 20 meshes; the limit is 16.

**Change:** either give Reveal the ctx (code decision) and list the props, or rewrite. Suggestions: Prank Monkey drops hanging from the balloon, which "pops" back to full size; Arcade Dino lands on its joystick, which bends and throws it upright; Emperor: the coat arrives first and he rises out of the collar; running light: one small glow part that travels along the tail, mane or dial; Octopus: two lamp groups (left four, right four).

### H4. Long, low pets are seen head-on
Pets face the camera, and `GetPetScale` uses only height and width. A crocodile of, for example, 1.6 x 1.3 x 5 studs becomes 16 studs deep, and the camera stands about 10 studs away. The length, which is the whole silhouette, points at the viewer. Affected: 24K Drip Croc, Boombox Dachshund ("the longest silhouette of all pets"), Volt Hare, Comet Corgi, Acid Axolotl, Frost Penguin, Galaxy Whale, Void Cabbage Hare.

**Change:** house rule: "A pet is at most 1.2 times as deep as it is high. Long pets are modelled side-on or in an S-curve, head turned to the viewer." Dachshund and croc: body across the picture. Corgi: comet tail curls up over its back.

### H5. Five eggs hide their own rarity light
The checker tests only the core light, not the world. Colour distance (Lab, under about 20 is hard to tell apart) between the main colour and a tier colour:

| Egg | Colour | Tier it looks like | Distance |
|---|---|---|---|
| Golden Patrik | accent `#F2B632`, golden egg | Legendary | 8 |
| Brainrot | main `#FFD21F` | Legendary | 10 |
| Mythic | main `#E85BE0` | Secret | 12 |
| Legendary | main `#F2A71B` | Legendary | 13 |
| Glacial | main `#5CC8F2` | Rare | 13 |

**Change:** Glacial main to pale mint ice `#BFE6DF` (distance 44). Mythic main to lilac `#B9A2FF` (53 from pink). Sunburst egg, blades and mirrors stay dull bronze `#B5622B` until the third mirror; real gold appears only in the Legendary show. Brainrot main to turquoise `#17B8A6`, yellow only as a small accent. Golden Patrik: room light goes down 40 % at the hint, so gold light on the walls and not on the egg carries the signal. Add this test to `check_briefs.py`.

### H6. Brainrot: the rarity hint is a yellow duck against a gold duck
Common is a plain yellow duck, Legendary a solid gold one, both in a yellow kitchen. On a phone that is the same duck.

**Change:** Common: small white duck. Rare: the same with a bow tie that glows blue. Legendary: gold, twice as big, with a crown, and it dents the lid.

### H7. Four eggs show blue (and gold) light in shows that end higher
Rarity light of the lower show lies inside the copied part: Epic (Legendary copies Rare to 2.15, blue at 1.20), Sunburst (to 2.30, blue at 1.30), Mythic (to 2.40, blue at 1.60), Event Horizon (to 2.20, blue at 1.50). Their Secret scenes copy it too (Epic, Sunburst and Void even the gold). In the other 15 eggs blue means "Rare, final". The house rule says the first real colour is the rarity light, `EGG_GUIDE.md` says "exactly once per show", and `ctx:TierHint()` can only show the true tier. North Pole Legendary does not say which colour rings 3 and 4 have.

**Change:** in these places write "as Rare, but strike 2 / mirror 2 / the floor inlay / the disc stays white". North Pole: rings 3 and 4 warm white.

### H8. The described cracks cannot be made with the shard tool
`bl_fracture.py` cuts every egg into 8 to 14 pieces with zigzag edges, spread evenly by chance, always outwards. Not possible with it: one clean line around the egg (Ice Ring, its signature), cracks along minute lines and twelve slices (Time Rift), along the lapis band (Sunburst), along the chevrons (Storm Volt), a straight line and two halves (Brainrot, Patrik), five map zones (Cosmic), pieces that tilt inwards (Event Horizon). `prop_ice_block` is also only two halves with a zigzag face, but the beats need a straight line, four pieces, a whole snowflake and a thousand slices.

**Change:** add a line "How it is made" to each crack section. Ice Ring, Brainrot, Patrik: own model `prop_egg_halves` (two halves) and no auto shards. Time Rift: `prop_dial_slices` with 12 parts. Ice Ring block: `prop_ice_block` with six wedge parts (2 + 2 + 2 = halves, four pieces or snowflake arms). The others: accept random shards and rewrite the text.

### H9. Props that the beats need are missing from the stage sets
- **Cosmic, already in the Common show:** the egg is "an origami egg", later jelly, stone and glass. None of these four eggs is in the prop list, and the signature moment is made of them. Add `prop_egg_paper`, `prop_egg_jelly`, `prop_egg_stone` (at most 1,200 triangles each).
- **Patrik Secret:** doll's house, side table, window and the giant Patrik are missing. The room wall only has a picture frame.
- Also missing: sack and nested boxes (North Pole), hand crank and city towers (Storm Volt), stone egg and moon disc (Sunburst), stadium (Creator), wooden door (Cosmic), slime hand (Toxic), blanket, fork, cup and night flower (Emerald), palace arches (Ice Ring), star and broken hammer (Forge).

`EGG_GUIDE.md` plans 2 to 5 props per egg; several stage sets already list 5 or 6.

**Change:** add a "Secret set" list with at most two new props per egg and cut what does not fit. Everything else must be blocks, tinted or scaled copies of listed props.

### H10. Abyssal: the legendary has the silhouette of a common pet
Angler Fish (13 %): ball with big underjaw, bent rod, lamp. Abyss Angler (0.2 %): big head with wide mouth, rod, lure. As a black shape it is the same fish.

**Change:** keep the Abyss Angler. Angler Fish becomes a narrow fish that walks upright on two fins and carries its lamp on a stick like a night watchman.

### H11. The shows share one skeleton
- **The whole world stops in silence, then the pop** in 8 of 19: Common, Epic, Brainrot, Stellar, Glacial, Chrono, Void, Patrik (Mythic too in its Rare show). For Epic, Brainrot, Glacial and Void the stop is the signature itself. A wind-up of 0.15 to 0.4 s as in `EGG_GUIDE.md` is fine; the silence as an event is not, when eight eggs have it.
- **Secret = light or colour goes out, a lonely egg, pink light** in 11 of 19: Emerald, North Pole, Storm Volt, Sunburst (eclipse), Creator, Mythic, Cosmic, Stellar, Arcade, Forge, Kraken. The rarest scenes feel the most alike.
- **Rare = the first try goes wrong, then again** in at least 9: Cloud, Brainrot, Sunburst, Creator, Sugar Comet, Ice Ring, Toxic, Arcade, Time Rift.

**Change:** silence stays only with Epic, Brainrot, Glacial, Void and Patrik. Cloud: three "ah" get faster and run straight into the sneeze. Sugar Comet: the ratchet speeds up to a whine. Time Rift: ticks speed up into a tone. Secret without darkness: Storm Volt: the rain turns round and falls upwards into the coil; Creator: the seats fill up one by one until the hall is full; Cosmic: all portals open at once and show our own lobby; Forge: the hammer breaks and the lava rises instead of the dark. Rare without failure: Sunburst: mirror 1 splits the beam and both halves climb the altar from two sides; Toxic: a second, blue bubble grows inside the first; Arcade: a lift block carries the egg one floor higher.

### H12. Time Rift Common: the signature is hidden behind the cover
The show starts together with a 0.24 s fade of the full-screen cover. The frozen explosion lasts 0.00-0.25 s, so in half of all hatches nobody sees the first half of "the same explosion twice".

**Change:** Common: 0.00-0.50 frozen, 0.50-0.90 rewind, 0.90-1.40 the hand runs to the quarter with two ticks, 1.40-1.50 pendulum at its turning point, Pop 1.50. House rule: nothing important before 0.25 s.

## Medium

- **M1. Sunburst and Halo are both a winged egg that opens its wings and beats them once** (Sunburst Common 1.10 and Rare 2.70, Halo Common 0.95), both with gold and a sunrise. The comparison table misses this pair. Sunburst: replace the scarab wings with three gold and lapis collar rings; each mirror lifts one ring, at the end they lock above the egg like a crown. That also puts the rarity hint on the egg.
- **M2. Two eyes open behind a veil** in Toxic (bubble skin), Forge (steam) and Kraken (wall), and Patrik's Secret has a giant eye at the window, which is Kraken's signature. Forge: no eyes. The steam tears open and the pet stands there glowing orange like a fresh casting and cools down into its own colours from feet to head (`Tint` and `TintAmount` exist). Patrik Secret: only the giant's ear tips and paw, which sets down the cabbage.
- **M3. Spectrum Kitsune is two other legendaries at once:** white fox (Timeless Fox) and closed fan that opens (Sunburst King). Better: **Spectrum Genie**: a small white crystal lamp, seven coloured ribbons of smoke rise from it and twist into one broad, white, horned figure with crossed arms. Own shape, same idea "white is all colours".
- **M4. Galaxy Patrik and Galaxy Sofa Patrik** both lie stiffly on their backs, in galaxy colours, and stay still upside-down. Galaxy Patrik: stands upright with a planet balanced on each ear tip and a third one looking for a place. He does not notice.
- **M5. 14 Patriks, and nearly all have the reveal "he is simply standing there".** Same joke in Santa, Bonk, Solar, First, Neon Phonk, Deadpan, Huge Cyber. Keep it for Deadpan and The First Patrik. Others get a transport: Santa is pulled out of the sack by his ears by a present; Solar is pushed in by the rolling sun disc; Bonk is hammered up out of the floor like a nail; Neon Phonk comes up with the membrane.
- **M6. Emerald Ear is not the best design of its egg.** A corn cob with face, arms and cape loses against the otter in the boba cup. Better: a slim emerald hare whose two giant ears are corn cobs with cut-gem kernels, the husks hang down as a long cape, popcorn pops from the ear tips. Keeps the name and the animal owners had. Mint Rabbit then gets a round, low body.
- **M7. The First Patrik** is a plain brown hare on a cushion, smaller than both rares of the egg. Make the hare constellation behind him a solid glowing outline 1.5 times his size that is always visible: small hare inside a giant hare of stars.
- **M8. Nine skies are dark, six of those violet** (North Pole, Storm Volt, Creator, Cosmic, Arcade, Void). Closest: North Pole/Creator, Creator/Void, Epic/Arcade. Creator: coral to cream studio backdrop `#FF8A6B` to `#FFD9C2` with dark lamp rails. Storm Volt: green-grey storm light `#16343A` to `#8FB8A0`, violet only in coils and bolts. North Pole: firelit brown `#6B3A22`. Void, Arcade and Kraken keep the dark.
- **M9. Arcade copies a famous platform game.** Egg hops over blocks, takes a star, a bonus block is hit from below with the head, by a green dinosaur with a cream belly. Stars become battery cells (three cells = one white, two blue, three gold), the bonus block becomes a coin-slot hatch that opens, Arcade Dino becomes orange with a violet belly and square plates.
- **M10. Creator Common: the signature does not fit.** The pet lands at about 1.80, the card slides in at 1.95, the selfie takes 0.35 s. Make the selfie the landing: 1.30-1.75 the pet drops right in front of the lens, face full screen, shutter click, 1.75-1.95 one step back.
- **M11. Brainrot 0.00-0.35 s:** walks in, trips, falls into the jar, and 0.24 s of it is under the cover. For all tiers: the egg already stands on the rim of the jar, one sneaker slips, plop.
- **M12. Portrait phones cut the wide lenses.** The camera is limited to 100 degrees. At 9:19.5 Void's 70 degrees keeps 58 % of the planned width, so the egg grows instead of staying the same size and the vertigo effect is gone; Toxic's 52 keeps 83 %, the 78 degree selfie 50 %. Void 26 to 44 degrees with a longer way; Toxic 44; selfie by moving close, not by lens.
- **M13. Forge Legendary:** light pumps three times in 1.2 s while the hall turns red. House rule: at most two changes a second; the research warns about saturated red. One slow swell from dark orange to yellow in 1.2 s. Arcade Legendary "the background turns red": make it magenta with a 0.4 s fade.
- **M14. Egg limits broken by the brief itself.** Cosmic: rings 3.6 wide turning on three axes are 3.6 deep (limit 3.0), and orb, window, galaxy, three rings and planets on each ring make 9 meshes (limit 8). Kraken: shell, two valves, four arms, starfish are 8, the mint glow dots make 9. Ice Ring runners 3.4 deep. Change: Cosmic outer ring 3.0 and planets in ring metal; Kraken arms in two pairs and dots painted; runners 2.9.
- **M15. The most important sounds are not in the bank:** duck squeak, cabbage crunch, sneeze, blender, quench steam, skate line. Find these six before building; if there is no good free sound, change the moment.
- **M16. "One note higher per step"** in North Pole, Emerald, Sunburst, Arcade, Halo and Storm Volt's hum. That is exactly the signal of `TierHint` (one rising bell per tier). Keep rising notes for the tier. North Pole: switch click and crackle; Sunburst: ting at the same pitch, longer each time; Halo: one chord tone per step, falling; Arcade: same beep.

## Low

- **L1.** Arcade crack 3: "blink at most 2 changes per second", but the beat lasts 0.25 s. Cubes slide out two by two instead.
- **L2.** Mythic: every pet is "a known creature of legend", Tachyon Overlord is not, and it is the 30 % pet with the biggest name. Change to **Crystal Gargoyle**: crouching, folded wings, spits a drop of light.
- **L3.** Cosmic hint says four worlds in Legendary, the beats cross three. Write three. Multiverse King: "five in all", the parts list has four kings. Add `king5` or write four.
- **L4.** Secret Phonk Sovereign: seven bars in the text, five in the parts. Write five.
- **L5.** Secret Kapustochka Emperor and Huge Kapustochka Emperor: opposite designs, nearly the same name. Exclusive one: **Huge Banquet Kapustochka**.
- **L6.** Pillow Pup is a square pillow that is a pet, close to a well-known toy brand of pillow pets. Rename **Snooze Pup** and make the body a rolled sleeping bag.
- **L7.** Halo Egg hovers 0.3 studs over the ground; `pack.py` rejects eggs that do not stand on 0. Add a small cloud puff as a foot, or let the show lift it.
- **L8.** Patrik Secret: the doll's house plays 1.2 s inside a locked wide shot; a tiny room on a side table is a few pixels on a phone. Put it on the carpet in front of the lens, 2.5 studs wide, lit from inside.

## Pairs of eggs judged too similar
Sunburst/Halo (wings, gold, sunrise). Toxic/Forge/Kraken (eyes behind a veil). Epic/Brainrot/Glacial/Void (everything stops). Creator/Void/Epic/Arcade/North Pole (dark violet sky). Mythic/Sunburst/Chrono (legendary pets). All other pairs differ enough in journey, entrance, camera and outline.

## Not checked
How anything looks or sounds in the game, triangle counts, trademarks, and whether the free Creator Store has the missing sounds.
