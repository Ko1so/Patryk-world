# Review of eggs/SHOWS.md (critic, 31 December 2026)

Verdict: **needs fixes before anybody builds.** The ideas are good; most problems are framing, seconds and counts.
Read: SHOWS.md, WORLD_SHOWS.md, WORLD_API.md, EGG_GUIDE.md, briefs.json, HatchWorld/Camera/Climb/Actor/Veil/Config, clip pictures (first sheet of all seven, second of 2 and 4, fast sheet of 3).
How: camera numbers of the giant shots were projected with the rules of `HatchCamera` (16:9 and 9:19); meshes counted from the kit GLBs; gaps between beats by script. **Nothing was seen in motion**, no show exists yet, no sound was listened to.
Picture coordinates below: -1 to 1 is inside the picture.

## Good, keep
Cloud (sleeping face, sneeze), Toxic (professor, cork), Festive (box in a box), Infernal (kind smith), Neon (level is a face), Void (plop), Brainrot (duck, forty bows), Stellar trick candle, Toxic bubble on the nose, Cosmic giant of ourselves. Common shows of Cloud, Toxic, Stellar and Festive stay nice the hundredth time. Sound names all exist. Pop, Card and Settle are inside the limits everywhere.

## A. The giant is not in the picture
1. **Patrik (critical).** Mountain 130 high at z 100, camera locked at 48 degrees: at 16:9 a point 40 high is at y 0.80, 65 high at 1.30, the top at 2.65. Ears, eyes and moon are never seen, so the blink is invisible. -> Mountain 44 high, eyes at 18 to 24, ears end at 42, moon at 40 beside an ear. Same place, same locked camera.
2. **Mythic (critical).** Ring of radius 60. From (0, 34, -30) its sides are at x 1.68, the front is behind the camera; from "30 high" the far edge is at y 4.4 to 5.7. Nobody sees a ring, a gap or a bite. -> The serpent coils in on the climb: ring radius 17, body 3 thick, top view from 52 high at 46 degrees; as a horizon line it stays big before that.
3. **Divine (critical).** Looking straight up only the inside is seen (sides of the rim at 0.9, far edge behind the picture); from the side the near rim is at y 1.74 and the crown out. It is never a bell, only a pale ceiling. -> First the inside, then a smaller bell, 34 wide and 38 high, rim at height 16, 34 behind: from the planned place (6, 2, -26) it is whole (rim -0.36 to -0.66, crown 0.51); aim a little lower so that the player is not cut. The outline must be seen once, before the stroke.
4. **Epic (high).** Hands 30 wide clap "over the egg", picture top there is about 11.5 high: only finger bits, or they cover egg and pet. -> Clap 40 behind the egg at height 20 (0.45 in the picture); the ring of rain comes forward.
5. **Glacial (medium).** In the view from above (0, 26, -26) the 40-high skate is at y 2.9: the pirouette is not seen. -> Pirouette from low first (0.5 s), then up when only the drawing matters.
6. **Vault (high).** A door 60 high, 30 behind, that falls flat reaches z -30: over player, home and camera. "A hand in front of him" is impossible. -> Hinge line 64 behind, upper edge lands at z 4 behind him; pet comes over it. Normal: only a small round wicket (7 high, 9 behind) in the big door falls.

## B. Same for all shows
7. **The first idea is hidden (high).** All 20 shows start the wrong thing at 0.00 and the reaction at 0.35 to 0.55. The veil opens until 0.30 and EGG_GUIDE says nothing important before 0.25. Worst in Chrono (broken egg gone again at 0.36). The clips stand still 0.75 to 1.25 s. -> 0.00 something calm moves, 0.25 to 0.30 the wrong thing, 0.65 reaction, 0.90 takeover, 0.45 s long. Common about Pop 1.95, Card 2.5, Settle 2.8; other tiers move by the same 0.25 to 0.3 (Settle stays inside the limits by shortening the longest beat).
8. **`Fall` is the same picture five times (high).** A dome has 12 wedges from top to horizon; `poseFalling` drops them. Paper strips, cloth, paint, pixels row by row and a drain cannot come from that. -> Each gets its own near layer, the sky behind changes with Fade: Festive 8 paper strips, Creator one cloth in 3 folds, Neon 40 cubes in rows (20 on weak phones), Toxic 10 long drips, Void swirl plus shrinking dome.
9. **`dome_noon` will not look like the sky of the game (high).** Real sky: ClockTime 15.7, atmosphere, clouds; the text says noon. In 0 to 0.35 s the player sees the sky change before anything is wrong; Neon and Toxic also need a black square / a green hole at 0.00, when the painted sky is not there yet. -> With 8 the painted sky is not needed; square and hole are props in front of the real sky. Write "afternoon", not "noon".
10. **One giant shot for all (high).** Cloud, Brainrot, Creator, Toxic, Neon, Infernal, Chrono, Void, Cosmic, Abyssal, Legendary and vault pull back to about (4, 3, -22), 50 degrees, and in most of them "what we took for X is the giant". The table of cameras hides that. -> Give the reveal shot itself a column and let no more than three share it: Brainrot dead centre and symmetric; Creator the counter-shot first; Toxic from outside through the goggles; Infernal starts on one lens of the glasses; Void no pull-back, a sideways ride along a wall that does not end; Chrono seen from the side; Cosmic turns round in flight.
11. **Twelve jokes have no time (high).** Jokes must end before Settle: 0.4 s in Abyssal, 0.5 in Void and Patrik, 0.7 in Chrono (twelve strokes, door, cuckoo) and Infernal, while card, pet move and cheer also start. -> Allow one joke from Card + 1.2 to Card + 3.0, after Settle, once, cut by a tap. Settle numbers stay.
12. **Faces and hair he does not have (high).** The puppet turns joints only. Eyes shut and mouth open in the photo (the whole joke of Creator), cheeks round, only the eyes move, squints, hair grows, hair floats or blows. -> Say it with arms, body, props. Creator joke: the microphone from the first second hangs exactly in front of his face in the photo.
13. **Extra copies of the player (high).** Mythic puts six ghosts of him on the mirror, Patrik nests him four times, Creator needs him in the photo, Cosmic as a mountain. API has one actor; one avatar is 15 body meshes and more. The fallback for Cosmic, `w_dummy`, is a mountain without a face: that is scary. -> Mythic: ghost eggs only. Patrik: one real level, the inner pictures one flat model `prop_tiny_room`. Cosmic without the wish: no face, one giant hand (`w_hand`, his skin colour) and his shadow, which copies his wave.
14. **Too many meshes (high).** Before any set piece: 56 plates, 12 sky pieces, avatar 15+, egg up to 8, 2 floor discs = 93 (those behind the camera do not count, but wide shots see most). Quality 1 allows 70, and the kit keeps all 56 plates there because all lie within 40 studs. Kraken adds 5 x 16 = 80; forty ducks x 4 parts = 160. -> Weak phones: outer plates as one mesh per ring. Kraken: 3 real tentacles, far arms as one mesh each. Ducks: 6 with parts, the rest rows as one mesh. Every section gets a line "meshes at the fullest moment".
15. **Secret Pop is written twice (high).** 19 Pop rows let the pet rise with ImpactBig; rule 13 and sections 21 to 24 say the egg is open and empty and the pet module leads. Then two biggest hits stand 0.3 s apart (Golden Patrik lands at p 0.12) and the child sees an empty egg after ten seconds. -> The egg's show ends in its hush; the Pop is the entrance of the secret pet (point, green light, eyes, shadow of the bar) and the shell opens because of it. One ImpactBig, owned by the pet. Mark the old rows "only for another pet".
16. **Small sound, then big hit (medium).** Void plop, Toxic pip, Chrono tk, Glacial tick, Infernal ting, Brainrot squeak, Emperor pip: seven times the same trick, five times with the big hit 0.1 to 0.2 s later. -> Keep it for Void, Brainrot and Emperor. Infernal star: a real strike with light through all peaks. Chrono: the glass turns over and everything falls at once. Toxic: the professor laughs and that bursts the bubble.

## C. Comfort and fear
17. **Brainrot spins (critical).** Common: one full turn of the camera in 0.32 s, about 1,100 degrees a second, in nine of ten hatches; Legendary two turns in 0.9 s. The law forbids fast spinning. -> Camera stands. Only the kitchen floor turns like a cake plate, a quarter turn in 0.4 s; the duck grows behind passing junk.
18. **Void flashes (high).** Common: afternoon, violet storm, empty pale page, world, all between 0.72 and 1.8 s; the page comes in 0.28 s (sky changes need 0.4) and is brighter than the veil may be (0.66). -> No page in Common: the egg eats its ring, then itself, a small dark drop falls, plop. Page from Rare up, fading in 0.45 s, colour about `#B9A8D8`.
19. **Epic Common (medium):** black and back in 0.22 s, every hatch, plus two cuts. -> Dim to 60 % over 0.35 s, one cut only.
20. **Mythic Common (medium):** up 13 studs, 30 degrees roll and down again in about a second. -> Top view only from Rare up; Common stays low, ghosts fold in from the sides.
21. **Common Secret (medium):** the giant breathes the player in through its nose: being swallowed, the thing rule 12 forbids, and small children may not like it. -> A dream bubble grows out of the nightcap and he floats into it.

## D. Too near to a clip
22. **Epic (high).** Rain clouds from above over the grey floor, dark storm, floor cracked with violet light, bolts: that is the first four seconds of clip 4. -> Drum skins in cream with volt-green light underneath, sky petrol, no bolts at all; the light comes from the palms of the hands.
23. **Abyssal (medium).** Secret: something enormous rises out of a still night sea: clip 3. In the same egg hatches the Abyss Angler (giant mouth, living lure in the dark), the creature of that clip. -> Secret comes up into a pink morning over shallow water, birds, the kraken is an island with a palm on it. Angler: keep it round, bright and toy-like, and never let a light hang in front of a mouth in the show.

## E. Honest?
24. **Rare Secret, yes / no petals (medium).** It plays a draw that is over: "no" says it could have gone wrong, and without words a child only sees petals. -> The glove counts five petals, each lands bigger than the last, the fifth is the pet's blanket.
25. **Void Bunny (medium).** Counter runs "exactly as long as the line", and the line hesitates: the counter would wait before the end. Law and `HatchClimb` say it runs evenly. -> Counter stops at the true odds first, then the line waits and draws the second ear.
Nothing else pretends that a better result was close.

## F. Seconds that do not add up
26. (high) **Infernal Secret:** "as Legendary, but at the last blow the hammer breaks": last blow is 6.30, hidden world 5.90, camera copy ends 5.40. Blow, look at the handle, glasses, thumb need 1.6 s. **Divine Secret:** stroke is 6.50, camera turns after the ring at 6.20, world changes at 6.90, "silence, we wait" is 0.4 s. **Patrik Secret:** sigh, reach, remote between 5.20 and 5.60, and Patrik never hurries. -> Infernal blow 4.9, chimney 6.6. Divine stroke 5.4, silence to 6.6. Patrik remote 4.4 to 5.6. Write the own rows instead of "as Legendary".
27. (medium) Brainrot Rare 1.10 to 1.95 (turn, stop, search left and right) and Stellar Rare 1.12 to 2.05 (miss, pause, crash, return): four beats in 0.9 s, the pause is the joke. -> One thing less each, pause at least 0.4 s.

## G. Not possible as written
28. (medium) **No mirrors:** he sees himself in the mythic floor, waves at his reflection in the spoon, meets his mirror image on the vault. -> Light spots on his clothes; the spoon shows a painted sky and nods back; the torch shows a painted scratch that looks like a rabbit.
29. (medium) **Skies that are not in the pack:** Chrono wipes a time of day per swing and pulls evening, noon and morning (one main dome, one for the Secret); Patrik zaps to sea, snow and cake (one dome plus test card). -> Tint the 12 sky pieces one after the other with `PartTint` (time of day), and let Patrik's television and the light change, not the world.
30. (medium) **Props nobody builds:** goggles, wool hat, party hat, old hat, birds from the lashes, giant hands of Cosmic. Hats also cut through the player's own hats. -> List or delete them; hold hats in the hand.
31. (medium) **Hidden worlds without room for the four secret pets:** Emperor needs 22 studs, Golden Patrik golden plates, Sovereign three pairs of set pieces. Toxic (bubble on a nose), Abyssal (a hand), Neon (coin tray), Mythic (shell) have none. -> A table 19 x 4: floor, free width, what stands in for plates and pairs.
32. (low) **Duck:** "small yellow" in the opening, orange `#FF6B4A` as the giant, "always the same model". Take orange everywhere.
33. (low) **Tier colours in the set:** pink sky in Stellar (Secret pink), gold world in Legendary (gold), cyan in Neon (Rare blue). -> Dim the set 25 % for 0.3 s at TierHint.

## The nine-year-old, in one line each
| Show | Legendary | Secret |
|---|---|---|
| Common | WOW | scream, after 21 |
| Rare | WOW | nice, unclear petals (24) |
| Festive | WOW | scream |
| Epic | loud, hands not seen (4) | scream |
| Brainrot | laugh, sick from turning (17) | scream |
| Legendary | beautiful, slow walk | laugh (cat) |
| Creator | WOW | good |
| Mythic | confusing (2) | scream (knock from outside) |
| Cosmic | WOW | scream, if the face works (13) |
| Stellar | good | scream (candle) |
| Glacial | WOW | good |
| Toxic | WOW | scream |
| Neon | WOW | scream |
| Infernal | WOW | quiet end (16) |
| Abyssal | WOW | good, clip (23) |
| Chrono | clever, opening not understood (7) | good, long |
| Void | WOW | calm |
| Divine | pale ceiling (3) | **weakest:** twelve far bells, little happens |
| Patrik | nothing to see (1) | laugh |
| Vault | WOW, after 6 | - |

34. (medium) **Divine Secret** needs an event: let the echo bells swing in from the horizon and stand round the player as close as houses, each rings when he points at it, the last one is the egg.
