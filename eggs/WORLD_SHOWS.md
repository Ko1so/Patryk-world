# World shows: the style of every hatch from 30 December 2026

The user sent seven clips and said that our hatches must feel like them. This file is what we take from them. It wins over `EGG_GUIDE.md`, `eggs/BRIEFS.md` and the single briefs wherever they disagree about the **show** (length, size of the stage, camera, reveal). Everything they say about models, pets, names, odds, rarity light, comfort and quality stays.

Pictures of the clips: `eggs/_base/ref/clip1...clip7` (four frames a second, `_fast` = ten a second; on this computer only, never commit them). Look at them with the Read tool before you design or build a show. **Learn the craft, never copy a scene.** The clips belong to other people: no show of ours may be recognised as one of them. Different creatures, different choreography, our own worlds.

## 1. What makes the clips work

| # | What we see | Where | Why it hits |
|---|---|---|---|
| 1 | It starts in the ordinary world, with the player's own character, and nothing happens for a moment | all | The change is only big when there was something normal before it |
| 2 | One small wrong thing: a dot of light, a ring in the solid floor, a thin line in the sky | 2, 3, 5, 6 | A question. The eye goes there by itself |
| 3 | The wrong thing takes over everything: sky, light and ground turn into another world within 0.5 to 1 s, spreading from one point | all | The whole screen changes, not only the egg |
| 4 | Enormous next to tiny: a wave, a black hole, titans, an eye as big as the sky, seen from low behind a small character | 1, 2, 3, 5, 6 | Size. Nothing on a table can feel like this |
| 5 | The ground takes part: it cracks, splits into plates, lifts, glows from below | 1, 2, 4, 5 | The place where you stand is no longer safe |
| 6 | The camera tells it: it starts behind the character, falls or flies with them, then pulls back and shows how big the thing really is | 1, 3, 6 | The pull-back is the "oh!" |
| 7 | Hush. Everything shrinks to a point and gets dark and still for 0.4 to 0.7 s, then the biggest hit | 2 (13.7 to 15.2 s), 5 (3.6 to 4.9 s) | The hit is as big as the silence before it |
| 8 | Few colours per moment, and the next moment has other ones | all | It reads at once on a phone |
| 9 | The fake world breaks like glass, or falls apart into feathers, and the ordinary world is behind it | 1, 2 | A clean, surprising way out |
| 10 | After something epic a small funny thing: the giant's bait turns out to hold a tiny fish | 3 | You smile, and you want to see it again |
| 11 | The odds climb: black shape, "1 in 6", "1 in 1,001 LUCKY!", "1 in 259,987 MEGA LUCKY!", black, two eyes open, colour, name | 7 | The rarer the pet, the longer the climb. You feel the luck |

## 2. The grammar of our shows

Every show tells the story of its brief in these steps. How each step looks is different in every egg.

1. **Ordinary.** Our plaza floor under the real sky of the game. The egg stands on its place, the player's own character stands beside it. The first movement comes within 0.15 s.
2. **The wrong thing.** Small, close to the egg, in the character's view. The character reacts (looks up, steps back, covers the eyes, reaches out).
3. **Takeover.** Sky, light and ground become the world of the egg, spreading from the wrong thing.
4. **The giant.** One thing far bigger than the player, made for this egg. The camera pulls back or looks up.
5. **Rarity light.** `ctx:TierHint`, exactly once, as before.
6. **Hush, then the hit.** The egg opens. This is `ctx.T.Pop`.
7. **Black shape and the climb.** From Rare up the pet first is a dark shape with a bright rim. The counter climbs to the true odds and stops there. Two eyes light up, then colour, name and card at `ctx.T.Card`.
8. **Joy.** The pet does its move, the character cheers, the world of the egg stays around them, calmer, until the player continues.
9. **Way out.** The picture breaks (glass, petals, pixels, feathers, whatever fits the egg) and the real game is behind it.

| | Common | Rare | Legendary | Secret |
|---|---|---|---|---|
| Steps | 1, 3 in one breath, 5, 6, 8, 9 | 1 to 3, a small 4, 5 to 9 | 1 to 9, the full giant | 1 to 9, then the world breaks once more and a second, hidden world is behind it: the giant of the secret |
| Rest reached (`Settle`) | 2.0 to 2.8 s | 4.0 to 5.4 s | 7.0 to 9.0 s | 11 to 14 s |
| From Pop to Card | 0.5 to 0.7 s | 0.9 to 1.3 s | 1.6 to 2.2 s | 2.4 to 3.2 s |

Common stays short: it is seen a hundred times. Its beauty is one perfect second. The first beats are the same in all tiers, so nobody knows the result early; a rarer show goes on where the common one would have stopped ("it is not over yet!").

## 3. Honest excitement

Children play this. The thrill comes from beauty, size, surprise and real luck, never from a trick.

- The counter climbs from 1 to the true odds that the server sent and stops exactly there. It never slows down in front of a better value, never passes it and comes back, never shows what "nearly" came out.
- No show suggests that a better pet was close, or that the next egg is luckier.
- No countdown, no offer and no price in or right after a show. The card has one quiet button to go on; when another egg is ready it may say so.
- Pets without a roll (gift, fuse, pack) have no counter.
- Everything can be skipped at any moment.

## 4. What the shared system gives you

Built in `src/client/Hatch` by the engine track, models in `eggs/_base/world` (pack `World`, names begin with `w_`). The exact and final list with examples is in `eggs/_base/WORLD_API.md`; that file wins over this section.

**World** `ctx.World`
- `World:Sky(from, to, dome, how)`: the dome of the egg takes over. `how.Kind` is `"Fade"`, `"Sweep"` (round the horizon), `"Iris"` (from the top or from the horizon) or `"Fall"` (pieces of the old sky drop). `"Plaza"` is the real sky of the game. An egg may have several domes.
- `World:Ground(from, to, spec)`: the floor is a mosaic of plates over a glowing under-disc. The change runs out from a point as a wave. Plates can flip, open glowing gaps, lift, float, sink and come back.
- `World:Raise(at, spec)` / `World:Sink(at, set)`: set pieces grow out of the ground or fall from the sky around the stage, in a wave, a sweep or by chance.
- `World:Light(from, to, spec)`: sun, ambient, time of day.

**Character** `ctx.Actor`: the player's own avatar as a puppet, `ctx:Act(at, pose, seconds)` with ready poses (stand, look up, step back, brace, cover eyes, reach, raise both arms, crouch, jump, fall, land, point, cheer, sit), and own poses by joint.

**Effects** `ctx:Bolt` (lightning), `ctx:Pillar` (beam of light), `ctx:Swirl` (many small things on spiral arms, in or out), `ctx:Rift` (a tear with something behind it), `ctx:SpeedLines`, `ctx:Hush` (everything dims to one point and is still), and all effects of `EGG_GUIDE.md`.

**Reveal** The black shape, the climbing odds and the eyes are shared, so players learn to read them. A show sets the mood behind them and may choose where the camera is.

**Way in and way out** `Config.Veil`: the pieces that cover and uncover the picture.

## 5. Building big things cheaply

- Big is distance and contrast, not detail. A mountain is 300 triangles, dark at the bottom, light at the edge, half hidden in haze, with one bright thing in front of it.
- A giant shows only what the camera sees: head and hands of a titan, the eye and the lids, one arm of the kraken. The rest is dark or behind the horizon.
- Three layers: near things frame the picture (dark, out of focus in colour), the character and the egg in the middle, the giant behind.
- Reuse with scale, turn and tint: five crystals are a cave, one tree is a wood.
- Painted colours (vertex colours) carry everything. There are no own textures.

| Limit | Quality 3 | Quality 1 (weak phone) |
|---|---|---|
| Triangles in view | 120,000 | 45,000 |
| Meshes in view | 150 | 110 |
| Flying pieces | 90 | 35 |
| Dome | 8,000 triangles | the same |
| One set piece | 1,500 triangles, 3 meshes | the same |
| The giant of an egg | 9,000 triangles, 14 meshes | the same |

## 6. Comfort stays

At most two soft flashes per show, one second apart, strength up to 0.55. A white hit is a bright picture that eases away, not a strobe. Nothing blinks more than twice a second: lightning appears, stays 0.15 s or longer and fades, it does not flicker. The sky changes over 0.4 s or more. No strong red over the whole picture. With reduced motion the camera stands still, the ground does not break, and the sky fades.

## 7. Phones

An upright phone shows a narrow slice. The egg, the character, the pet and the point of every beat stay within 3 studs of the middle line. A giant must be recognisable by its middle: an eye, a face, a gate. Try every show upright.
