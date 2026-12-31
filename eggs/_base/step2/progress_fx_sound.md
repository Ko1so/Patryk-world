# Progress: shared effect models and sound bank

30 December 2026, evening run (second agent). Tools: scratchpad `mysnd/tool` (s2.py search, get2.py download, an2.py numbers, pic.py pictures, plan.py + cal.py volumes, verify.py, write.py, bank.py, doc.py).

Done:
- review_fx.md: problems 1, 2, 3, 5, 6, 7, 8 were fixed by the agent before me; checked again (30 models evaluate strictly, equal to build/, preview looked at)
- sounds the briefs name: were in the bank already (189 names)

Next:
1. Find, measure and add the sounds of the world shows (eggs/WORLD_SHOWS.md)
2. sound_meter.luau listens only 5 s: listen to the whole sound (review 4)
3. sounds.md: new section, table "which step of a show needs what"
4. A few more effect models for the world shows (glass splinter, slab, ...)

State: candidates picked (scratchpad mysnd/picks.txt, names with w in front), downloads running
Measured numbers of all candidates: scratchpad mysnd/measured_world.txt, pictures w1..w8.png. Next: choose, plan.py, cal.py, verify.py
Choices so far (id, start): SkyTurn 9120704346, GroundCrack 9114220331, RockSplit 9113219397, StonePlates 9118655392, SlabDrop 9119186434, BigRumble 9125615158 (loop), LightningNear 9116282544 @1.78, ThunderFar 9119841549 @1.1, Riser2 9120746491, Riser3 9125626784, Riser5 9046338207, HushIn 9118158795 @1.0; GlassWall 9113966183 or 9114614830 + GlassRain 9118763694; BigHit still open (1837829615, 9114225758)
Final choice (26 names, id @start): SkyTurn 9120704346, SkyTear 9113716564 @.66, GroundCrack 9114220331, RockSplit 9113219397, StonePlates 9118655392, SlabDrop 9119186434, BigRumble 9125615158 loop, LightningNear 9116282544 @1.78, ThunderFar 9119841549 @1.1, GlassWall 9114600574 @.6, GlassRain 9118763010 @.85, Riser2 9120746491, Riser3 9125626784, Riser5 9046338207, HushIn 9118158795, BigHit 9114363843 @.3, RockBlast 9114224721, GiantMoan 9125456190 slow, GiantTalk 9126210261, GiantPurr 9120047259, ChoirSwell 1841760054, KidsAah 9113786045, KidsYeah 1841221347, FallWind 9119462416 loop, WindRush 9125633095 @2.3, SplashGiant 9114587362 @.37, WaveRoar 9120617523, CountTick 9120917794, EyesOpen 9125635430, Flutter 9113992820, FlutterMany 9125386815, FireWhoosh 9114439216, FireJet 9114446277, WingBeat 9120773998 (or 9120781350), GrowLoop 9112747580
HatchSounds.luau: 35 new names written (scratchpad tool/write_world.py). Next: sounds.md, sound_meter.luau, fx models
Extra after reading progress_shows.md (21:50): searching PaperTear, SandPour, GiantBell, MetalBoom (9116892199), GearsTurn, GiantClap. Also: lower 5 volumes whose peaks clip (CameraShutter, GlassShatter, Fizz, Crank, ClockTick)
HatchSounds.luau: 40 new names, 5 volumes lowered. Next: sounds.md (doc_world.py), sound_meter.luau, fx models
sounds.md done (doc_world.py), sound_meter.luau done. Next: typecheck, fx models
fx models: adding fx_glass, fx_slab, fx_splash, fx_comet, fx_paper, fx_sprinkle (sources, pack.json, build, pack, preview.png, pictures)
fx models DONE: six new ones (36 in all), built, packed, --check passes, preview.png renewed. Typecheck, stylua, selene, rojo build pass
Use: fx_glass (flat splinter, way out), fx_slab (piece of floor, smooth side up), fx_splash (1,105 triangles: use a few, not dozens), fx_comet (glow, falls head down without turning), fx_paper (torn wrapping paper), fx_sprinkle (long axis up)
Open: import hatch_fx.glb again (the place has only the first 30), run sound_meter in Studio, let a person listen, add the six names to the lists in EGG_GUIDE.md / BRIEFS.md
