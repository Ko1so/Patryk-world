# Progress: engine (src/client/Hatch, lune, bl_show.py, WORLD_API.md)

Started 30 December 2026, 21:30.

## Design decisions
- Plates of `w_ground` are one puppet each (own small def), so the system only writes plates that move.
- `HatchPuppet.Solve` skips a puppet that has not changed; `HatchStage` writes only parts that moved.
- The avatar becomes a normal puppet: `HatchAvatar` (game only) clones the character, removes all joints, anchors every part and makes a ModelDef from the `*RigAttachment`s (same in Motor6D and AnimationConstraint rigs; R6 from its Motor6Ds). No waiting, no engine joints. Fallback: `w_dummy`.
- `ctx.World:Start{}` marks a world show. A show that never calls it works as before (dome from the first frame, no actor, no plates).
- Light of the stage is a value (`ctx.Sun`), sent to `Backend.ApplySun` every frame. `Real = 1` is the game's own light.
- Counter text comes from `HatchConfig.FormatOdds`, for the card as well: they can never differ.
- Veil pieces are puppets in front of the camera (`HatchVeil`), the preview shows them at negative times and from 1000 s on.

## Done
- read everything, WORLD_API.md first version

## Next
1. HatchTypes, HatchConfig, HatchPuppet, HatchStage, HatchContext  2. HatchWorld  3. HatchActor + HatchAvatar  4. HatchEffects
5. Reveal + counter  6. HatchVeil + Director  7. lune + bl_show  8. test show, pictures, checks  9. world_play.luau, final WORLD_API.md

## State 22:00
- offline preview runs again with the new backend (old shows look as before). Game side (HatchDirector) not adapted yet.
- For the tools agent: frames of `record` now have `Counter { Text, Color, Word, WordColor, Punch, Alpha }` (the climbing odds, drawn where the card
  comes later: middle at about (CardTop + 1) / 2) and `Sun`. `common.shared_folders()` already returns World.

## State 23:10
- Done: World, Actor, Effects, Climb (counter), Reveal, Camera (reduced), Avatar, Veil, Cover, Director (type-checked, never run in the game), veil in the lune recorder
  (times < 0 = way in, 1000+ = way out). Test show: `python eggs/_base/tests/world_show/run.py preview|check|clean`.
- Next: veil pictures upright/wide + Pieces; check.luau rules; all pictures (tiers, upright, reduced, count 8, quality 1, skip); checks; world_play.luau; final WORLD_API.md; `run.py clean`.

## State 02:20 (31 December, third run)
- Read all code again. Looked at: legendary, Glass veil wide and upright: good. Now: pictures of all variants, then Pieces, check.luau rules, checks, world_play.luau, final WORLD_API.md, clean.
- 02:50 Fixed after pictures: reduced motion no longer breaks the floor, flying things shrink before the lens (ctx:LensRoom), rim copy only the biggest mesh per part, veil never white (BRIGHTEST) and with depth, counter place in the preview. Looked at: all tiers, upright, reduced, count 8 quality 1, skip, Glass 16:9 / 9:19 / 21:9, Pieces feather and cube, old sample show.
- Next: check.luau rules for world shows (dome, budgets from HatchConfig), counter/skip tests, checks, world_play.luau, final WORLD_API.md, clean

## DONE (31 December, last run)
- Neighbouring skies no longer shine through each other (HatchWorld.Sky, looked at). Luck word uses the rounded number, like the text.
- WORLD_API.md final; its skeleton was run as a show in all four tiers and looked at. world_play.luau written, never run.
- run.py clean was called. Only a playtest is left: Director, Cover, Avatar, real light, counter layout, frame rate, sounds.
