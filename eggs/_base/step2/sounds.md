# Hatch sounds

229 names, 229 different assets. The game reads them from `src/shared/Config/HatchSounds.luau`; this page is written from that file.

- **Nobody has listened to any of these sounds.** They were picked by title, description, length, loudness curve and spectrogram. Listen to them in Studio before release, first to the 77 names with a note in the last column.
- Every id was checked on 30 December 2026 through Roblox's public web pages for assets: it exists, it is audio, it is free and public, and its creator is Roblox, Pro Sound Effects (`ProSoundEffects`) or APM Music (`APMOfficial`). The last two are Roblox's licensed partner libraries. No community uploads are used.
- Every file was downloaded, decoded and measured. "Length" is the real length of the file.
- "Played as": the volume brings a big hit to about 0.22 (loudest 50 ms, RMS), a normal sound to 0.12, a small tick to 0.07 and a loop to 0.04 on average. "from" and "for" are seconds in the file, before the speed is applied. "hits at" is the real time from Play to the strongest moment; `ctx:SoundHit()` lands that moment on a beat.
- Phone speakers play almost nothing below 300 Hz. "A phone loses N dB" is calculated by taking everything below 300 Hz away; it was not tried on a phone. Bass808, BassDrop, Rumble, BlackHoleDrone and SpaceDrone are nearly silent there and always need a brighter sound on top. BigRumble is a rumble that phones do play; Impact and Heartbeat were replaced by recordings with enough middle range.
- Looped sounds never end by themselves. Give them an end time. Only NeonHum, ArcadeTune and GrowLoop are described as loops; the others may have a seam.
- To swap a sound, change the id in the Luau file, measure Volume, Start and Hit again, and change the row here.

## Every hatch

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| Pop | 9119669380 | Suction Pop 4 (SFX) | ProSoundEffects | 0.5 s | volume 1.2 | Toy pop gun / cork pop, short and dry | - |
| RevealCommon | 1841209857 | Simple Chimes | APMOfficial | 3.4 s | volume 0.58, from 0.07 s | Simple, childlike chime for small reveals | - |
| RevealRare | 1839997962 | Right Answer | APMOfficial | 5.1 s | volume 0.77, for 3 s, hits at 0.08 s | "Right answer" with sparkling synths, brighter than the common chime | - |
| RevealLegendary | 1845287239 | Triumphant Fanfare | APMOfficial | 5.3 s | volume 0.94, from 0.46 s | Brass fanfare with trumpet and French horn | - |
| RevealSecret | 1839997821 | Rising Bumper 2 | APMOfficial | 3.7 s | volume 0.73, hits at 0.58 s | Monumental sting with rising choir and falling strings | - |
| TierNote | 9126073064 | Synth Sparkle Tone High Pitch Bell Tone Ding (SFX) | ProSoundEffects | 1.1 s | volume 1.7, from 0.08 s | Single clean bell ding, so it can be pitched up step by step | The exact musical note is unknown |
| Skip | 15675012262 | Roblox_UI_Whoosh_04 | Roblox | 0.4 s | volume 0.34 | Roblox UI whoosh, under a second | - |
| CardIn | 15675046931 | Roblox_UI_Sweep | Roblox | 0.6 s | volume 0.49, from 0.08 s | Roblox UI sweep for a card sliding in | - |
| Whoosh | 9120704978 | Whooshes Fast Wipes Quick Airy Slices 3 (SFX) | ProSoundEffects | 0.4 s | volume 1.4, from 0.05 s | Quick airy slice | - |
| WhooshBig | 9126229255 | Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) | ProSoundEffects | 1.0 s | volume 0.58, from 0.1 s | Fast swoosh with a thud in it | - |
| WhooshSoft | 9114373678 | Fast Pass By Airy Whooshes Windy 4 (SFX) | ProSoundEffects | 0.9 s | volume 2.5, speed 0.85, from 0.26 s | Airy, windy pass-by, slowed down a little | - |
| Impact | 9118614058 | Rock Impact 23 (SFX) | ProSoundEffects | 2.2 s | volume 0.44, from 0.1 s | Rock hitting rock: a hard hit that keeps its body on a phone speaker | A rock hit, so a little drier than the old boom |
| ImpactBig | 9116384485 | Magic Burst 1 (SFX) | ProSoundEffects | 3.2 s | volume 0.53, from 0.1 s | Magic burst with a ringing tail | Could be more "magic" than "heavy" |
| Boom | 9125404320 | Boom Impact Deep Distant Thumping Hits Boomi (SFX) | ProSoundEffects | 3.0 s | volume 0.93, from 0.04 s | Deep, distant boom with a long tail | Deep: a phone loses about 10 dB |
| Thud | 9126267420 | Wood Hit Giant Wood Beam Dull Thuds Knocks 1 (SFX) | ProSoundEffects | 0.8 s | volume 0.91 | Dull knock on a big wooden beam | - |
| Crack1 | 9113959737 | Crack Egg Crunchy 15 (SFX) | ProSoundEffects | 1.1 s | volume 1.4, speed 1.12, from 0.16 s | Real egg crack, pitched up so that it sounds small | - |
| Crack2 | 9113959332 | Crack Egg Crunchy 9 (SFX) | ProSoundEffects | 1.1 s | volume 1.1, from 0.18 s | Real egg crack, second stage | - |
| Crack3 | 9113959343 | Crack Egg Crunchy 11 (SFX) | ProSoundEffects | 1.0 s | volume 1.3, speed 0.85, from 0.15 s | Real egg crack with crushing and breaking, pitched down so that it sounds big | - |
| Shatter | 9117859890 | Pottery Breaks 1 (SFX) | ProSoundEffects | 2.4 s | volume 0.97, speed 1.1, from 0.31 s | Pottery breaking into many pieces, the closest match to a thick egg shell | - |
| Rumble | 9112775165 | Earthquake Rumble 1 (SFX) | ProSoundEffects | 36.0 s | volume 0.49, looped | Earthquake rumble | Nearly silent on a phone (loses 38 dB): always play a brighter sound on top |
| Riser | 9125806037 | Rising Whoosh Hissing Build Up Ascending Swo (SFX) | ProSoundEffects | 2.1 s | volume 2.2, from 0.08 s, hits at 1.74 s | Hissing whoosh that builds up | - |
| RiserLong | 9125626779 | Light Cone Suck Synth And Reverse Cymbal Bui (SFX) | ProSoundEffects | 5.5 s | volume 0.81, from 1.04 s, hits at 3.84 s | Synth and reverse cymbal build-up | - |
| Heartbeat | 9043365953 | HEARTBEAT 04-Alien Heartbeat | APMOfficial | 14.4 s | volume 0.85, speed 1.5, from 9.68 s, for 0.7 s | One beat cut out of a slow heartbeat recording, sped up a little; play it once per beat | A designed "alien" heartbeat, not a recorded heart. Still deep: a phone loses about 3 dB, the old whomp lost 24 |
| Twinkle | 9116394545 | Magic Glows Soft Clusters Of Chiming Hits 1 (SFX) | ProSoundEffects | 1.4 s | volume 5.3 | Soft cluster of chimes | - |
| Sparkle | 9126072453 | Synth Sparkle Tone High Pitch Bell Tone Burs (SFX) | ProSoundEffects | 1.4 s | volume 0.4, from 0.23 s | High bell-tone burst | - |
| Shine | 1840571101 | Editor's Sparkle (B) | APMOfficial | 4.0 s | volume 2.1, from 0.43 s, for 3 s | "Editor's Sparkle", the classic glint | - |
| Drumroll | 1842251033 | Snare Drum Roll | APMOfficial | 9.2 s | volume 0.38, from 0.34 s, hits at 3.13 s | Snare drum roll, long roll | Deep: a phone loses about 6 dB |
| Fanfare | 1842335078 | Cartoon Fanfare (c) | APMOfficial | 3.1 s | volume 2.6, from 0.44 s, hits at 1.01 s | Short cartoon trumpet announcement | - |
| Cheer | 9120974378 | Wrestling Crowd 3 (SFX) | ProSoundEffects | 4.3 s | volume 0.66, from 0.39 s, hits at 1.44 s | Arena crowd surge with cheering and clapping | - |
| Wobble | 9112752910 | Bubble Wobble Comic Bloops Slight Rhythm 4 (SFX) | ProSoundEffects | 0.7 s | volume 0.77, from 0.05 s | Comic bubble wobble | - |
| Boing | 12222124 | Short spring sound.wav | Roblox | 0.6 s | volume 0.69, from 0.08 s | Classic Roblox short spring sound | - |
| Click | 15675059323 | Roblox_UI_Bright_Click | Roblox | 0.4 s | volume 0.38 | Roblox UI bright click | - |
| Lock | 16480560696 | Audio/Roblox_Pinball_Giant_Button_Press_02 | Roblox | 0.5 s | volume 1.1 | Big mechanical button press from Roblox's pinball kit | A button, not a real lock |
| Charge | 9125973984 | Spaceship Blast High Pitch Energy Charge Up  (SFX) | ProSoundEffects | 1.4 s | volume 1.3, from 0.14 s, hits at 0.44 s | High-pitched energy charge-up | Comes from a spaceship blast, so it may end in a shot |
| PowerUp | 9119816546 | Synth Power Up Multi Tone Wind Ups Rise 2 (SFX) | ProSoundEffects | 2.7 s | volume 1.7, from 0.48 s | Synth wind-up that rises in several tones | - |
| Kick | 1837831424 | KICK-Air Kick 01 | APMOfficial | 0.9 s | volume 0.52 | Single dance kick, for a dull rhythm or a pulse | Deep: a phone loses about 7 dB |
| Breath | 9113585957 | Breath Exhale 16 (SFX) | ProSoundEffects | 2.8 s | volume 8, from 0.06 s, hits at 0.12 s | One calm breath | The file is very quiet, so it needs a high volume and may hiss |
| BrassSwell | 9040539322 | Seeds Of Injustice Brass Swell | APMOfficial | 5.6 s | volume 0.98, from 0.54 s, hits at 1.32 s | Brass chord that swells, without a melody | - |
| CymbalSwell | 1847543083 | Cymbal Swell G | APMOfficial | 7.3 s | volume 0.29, from 0.28 s, for 1.8 s, hits at 0.42 s | Soft cymbal swell, quiet enough for a feather | A roll with mallets, not a brush |

## Wind and clouds

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| WindGust | 9125357686 | Airy Whoosh Bys Deep Windy Hum Light Rumble  (SFX) | ProSoundEffects | 5.2 s | volume 0.66, from 1.81 s, hits at 0.66 s | Airy whoosh with a deep windy hum | Deep: a phone loses about 10 dB |
| WindLoop | 9114057104 | Desert Wind Whistley Light Gusts 1 (SFX) | ProSoundEffects | 37.4 s | volume 7.1, looped | Light whistling gusts | Not marked as a seamless loop |
| CloudPuff | 9125640290 | Magic Poofs Short Breathy Bursts Wheezy Punc (SFX) | ProSoundEffects | 1.0 s | volume 0.74, speed 0.85, hits at 0.08 s | Breathy puff of air, slowed down so that it sounds soft | - |
| RainLoop | 9112853286 | Rain Heavy 2 (SFX) | ProSoundEffects | 48.8 s | volume 4.3, looped | Steady heavy rain | Not marked as a seamless loop |

## Forest and magic nature

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| Leaves | 9114518260 | Foliage Movement 2 (SFX) | ProSoundEffects | 2.5 s | volume 8, from 0.3 s | Light rustle of leaves and branches | - |
| Birds | 9113844972 | Cockatiel Bird Interior Whistling Chirps 1 (SFX) | ProSoundEffects | 3.4 s | volume 0.85, from 0.17 s | Whistling bird chirps | - |
| FairyDust | 9114369623 | Fairy Dust 1 (SFX) | ProSoundEffects | 4.5 s | volume 0.67, from 0.11 s, hits at 1.11 s | Falling chimes, magic dust | - |
| Plop | 9114176192 | Drip Plop Series Of Dribbles 10 (SFX) | ProSoundEffects | 0.8 s | volume 1.2 | One round drop with a rising end | - |
| WaterDrop | 9120510269 | Water Drip Cu Single Drips Constant 9 (SFX) | Roblox | 1.1 s | volume 1.2, from 0.04 s | Single water drop; pitch it up step by step | - |
| StretchCreak | 9118745995 | Rubber Stretch 16 (SFX) | ProSoundEffects | 2.2 s | volume 2, from 0.12 s | Rubber being pulled: something grows, a bubble under tension | - |
| Popcorn | 9117845085 | Popping Corn 4 (SFX) | ProSoundEffects | 18.0 s | volume 0.58, from 0.45 s, for 4 s, hits at 0.38 s | Popcorn popping in a pan | - |

## Snow and train

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| SleighBells | 9114826043 | Horse Bells Sleigh Shaking Movement 2 (SFX) | ProSoundEffects | 5.3 s | volume 1.1, from 0.89 s, hits at 2.13 s | Shaken horse sleigh bells | - |
| SnowImpact | 9119316414 | Snow Impact Big Hits Semi- Deep 1 (SFX) | ProSoundEffects | 2.1 s | volume 2.9, from 0.05 s, hits at 0.58 s | Big soft hit into snow | - |
| TrainWhistle | 9119627875 | Steam Train Whistle Single Blows Airy 1 (SFX) | ProSoundEffects | 2.8 s | volume 4.2, from 0.22 s | Steam train whistle, single blow | - |
| DoorKnock | 9120918534 | Wood Knock Knocking On Wooden Door Hits 6 (SFX) | ProSoundEffects | 1.5 s | volume 0.69 | Four quick knocks on wood | - |
| FabricSlide | 9113824230 | Cloth Movement 24 (SFX) | ProSoundEffects | 0.9 s | volume 2, from 0.24 s, hits at 0.36 s | Cloth pulled along: ribbon, silk, rustle at a microphone | - |
| HeavyStep | 9125813054 | Robot Footsteps On Wood Various Constant Spe (SFX) | ProSoundEffects | 0.9 s | volume 1.1, speed 0.8, hits at 0.05 s | One heavy step on wooden boards, slowed down | Made for a robot, so there may be some metal in it |

## Thunder and neon

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| ThunderCrack | 9126070137 | Synth Lightning Crack Sharp Some Rolling Tai (SFX) | ProSoundEffects | 4.4 s | volume 1.6, from 0.5 s | Sharp synth lightning strike with a rolling tail | - |
| ThunderRoll | 12222030 | HalloweenThunder.wav | Roblox | 3.7 s | volume 0.5, from 0.18 s, hits at 1 s | Roblox thunder, softer and further away | Has some rain in it. Deep: a phone loses about 7 dB |
| ElectricZap | 9116276288 | Lightning Flashes Quick Electrical Bursts 14 (SFX) | ProSoundEffects | 0.9 s | volume 0.57, from 0.13 s | Short electric burst | - |
| NeonHum | 9112889082 | Transformer Hum 1 (SFX) | ProSoundEffects | 36.0 s | volume 3, looped | Steady transformer hum, described as a loop | Deep: a phone loses about 7 dB |
| MetalClamp | 9116724635 | Metal Latches 13 (SFX) | ProSoundEffects | 2.4 s | volume 0.62, from 0.14 s | Metal clamp closing | - |

## Funny

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| SlideWhistle | 9119198140 | Slide Whistle 4 (SFX) | ProSoundEffects | 1.3 s | volume 3.1, from 0.12 s | Slide whistle going down; SlideWhistleUp goes up | - |
| Honk | 9113438365 | Bike Horn Squeeze 2 (SFX) | ProSoundEffects | 1.3 s | volume 1.2 | Squeezed bike horn | - |
| VinylScratch | 9118090423 | Record Scratch Variety Pack 4 (SFX) | ProSoundEffects | 0.9 s | volume 0.64, from 0.35 s | Record scratch | - |
| AirHorn | 9113071764 | Air Horn Various Lengths 2 (SFX) | ProSoundEffects | 3.5 s | volume 0.42, from 0.9 s, for 1.6 s | Stadium air horn | - |
| BassDrop | 1835344220 | Super Predator Bass Drop | APMOfficial | 2.4 s | volume 0.57, from 0.18 s | Short dubstep bass drop | Nearly silent on a phone (loses 26 dB): always play a brighter sound on top |
| DuckSqueak | 9125994553 | Squeeze Toy Squeaky Rubber With Noisemaker H (SFX) | ProSoundEffects | 0.6 s | volume 0.34 | Squeezed rubber toy with a squeaker; change the speed for other sizes | - |
| CabbageCrunch | 9113660777 | Cactus Crunches 3 (SFX) | ProSoundEffects | 0.5 s | volume 1.1, speed 0.85, from 0.04 s, hits at 0.09 s | Crisp vegetable crunch, slowed down a little | The recording is a cactus; no free cabbage or lettuce was found |
| SneezeBuild | 9119304603 | Sneezing Comical 4 (SFX) | ProSoundEffects | 3.3 s | volume 3.9, from 0.2 s, for 0.85 s, hits at 0.52 s | The "ah, ah" in front of the sneeze | Two quiet breaths with a voice |
| Sneeze | 9119304618 | Sneezing Comical 3 (SFX) | ProSoundEffects | 2.1 s | volume 1.2, speed 1.2, from 0.06 s, hits at 0.46 s | Comical sneeze, pitched up a little | A human voice |
| SlideWhistleUp | 9119198132 | Slide Whistle 5 (SFX) | ProSoundEffects | 1.5 s | volume 5.2, for 1.1 s | Slide whistle going up; the older SlideWhistle goes down | - |
| BlenderWhirr | 9113456590 | Blender Turn On 2 (SFX) | ProSoundEffects | 13.1 s | volume 0.25, from 0.08 s | Kitchen blender running for 13 s; stop it with an end time | - |
| VacuumWindUp | 9116989956 | Motor Wind Up 6 (SFX) | ProSoundEffects | 8.8 s | volume 2.6, speed 1.6, from 0.46 s, hits at 1.94 s | Motor winding up, like a vacuum cleaner starting | A motor, not a vacuum cleaner |
| SneakerSqueak | 9119303968 | Sneaker Squeak Long Rubbery Squeak 1 (SFX) | ProSoundEffects | 6.1 s | volume 0.88, from 2.7 s, for 0.5 s | One squeak of a sports shoe on a hall floor | - |
| GlassClonk | 9114603580 | Glass Door Hit 1 (SFX) | ProSoundEffects | 1.0 s | volume 0.79 | Dull knock against a glass pane | A glass door |
| WoodTock | 9119982224 | Temple Block Small Wooden Pinging Impacts 8 (SFX) | ProSoundEffects | 1.5 s | volume 0.86 | Small wooden thing hitting wood, dry | - |
| Fly | 9113414362 | Bee Various Buzzing Actions 6 (SFX) | ProSoundEffects | 3.2 s | volume 1.5, from 0.18 s | Insect passing by | A bee: the real fly recordings are too quiet to use |
| ToyTada | 1845399641 | Ta Dah | APMOfficial | 5.3 s | volume 0.59, speed 1.35, from 0.24 s | Tiny "ta-da", pitched up so that it sounds like a toy | The instrument is unknown |
| BalloonLeak | 9114828285 | Hose Stress Faucet Under Pressure Thin 2 (SFX) | ProSoundEffects | 4.0 s | volume 0.59, from 0.12 s, for 1.6 s, hits at 0.18 s | Air squealing out of a small hole | A hose under pressure, not a balloon |
| Gulp | 9113859745 | Comic Gulp Swallow Ice Cube 1 (SFX) | ProSoundEffects | 1.7 s | volume 2.4, hits at 0.06 s | Comic gulp | - |
| FrameFall | 9117339138 | Picture Frame 4 (SFX) | ProSoundEffects | 1.6 s | volume 0.93, from 0.62 s, hits at 0.18 s | Picture frame dropping | - |
| CardboardFlop | 9113720176 | Cardboard Box 10 (SFX) | ProSoundEffects | 0.9 s | volume 0.58 | Cardboard falling flat | - |
| LampPull | 9116216027 | Lamp Switch Pull Chain Slow Fast Pulls 15 (SFX) | ProSoundEffects | 0.7 s | volume 1.4, from 0.14 s | Pull switch of a lamp | - |
| TvOff | 9119974486 | Television Turn On And Off 7 (SFX) | ProSoundEffects | 5.0 s | volume 1.2, from 3.15 s, for 1.1 s, hits at 0.3 s | Old television: short hum, then switched off | Hum and click only, no falling tone |

## Sun and gold

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| CoinShower | 9113849583 | Coin Throws 2 (SFX) | ProSoundEffects | 2.2 s | volume 0.43 | Handful of coins thrown down | - |
| TrumpetCall | 1845349688 | Trumpet Call | APMOfficial | 5.8 s | volume 0.72, from 0.22 s | Trumpet and horn call | - |
| GoldShimmer | 9119448154 | Sparkle Bell Tree Wind Chimes 2 (SFX) | ProSoundEffects | 5.0 s | volume 1, from 1.78 s, hits at 0.37 s | Bell tree sweep | - |
| StoneGrind | 9113807053 | Cinder Block Slide On Stone Surface Course 3 (SFX) | ProSoundEffects | 6.5 s | volume 1.2, from 0.16 s | Heavy stone sliding on stone: doors and lids | - |
| BladeFan | 9113453649 | Blade Scrape Slide Metal Bar Against Knife 5 (SFX) | ProSoundEffects | 2.1 s | volume 0.76, from 0.4 s, for 1.2 s, hits at 0.08 s | Blade sliding along metal with a ring after it | - |
| BowedSwell | 1843084109 | Deep String Swell | APMOfficial | 13.8 s | volume 0.61, from 1.1 s, for 6 s, hits at 3.14 s | Deep string note that swells | - |
| TempleDrum | 9125513939 | Drum Tom Tom Single Hits Bent Drum Head Stri (SFX) | ProSoundEffects | 3.2 s | volume 0.4, speed 0.8 | One low drum hit, slowed down | A tom, not a temple drum. Deep: a phone loses about 6 dB |

## Camera and stage

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| CameraShutter | 9113678227 | Camera Shutter 1 (SFX) | ProSoundEffects | 1.3 s | volume 4.4, from 0.35 s | Single camera shutter | - |
| Notification | 17208361335 | Roblox GUI - Notification High | Roblox | 1.5 s | volume 0.3 | Roblox high notification tone | - |
| Clapper | 9120916820 | Wood Impacts 13 (SFX) | ProSoundEffects | 0.5 s | volume 0.98, speed 1.15 | Single wood-on-wood hit | A wood hit standing in for a film clapper |
| Applause | 9113138035 | Applause Tight 4 (SFX) | ProSoundEffects | 16.4 s | volume 0.89, from 0.18 s, for 5 s | Tight applause | - |
| SwitchClunk | 9113809147 | Circuit Breaker Door 9 (SFX) | ProSoundEffects | 0.7 s | volume 1.5, speed 0.75, from 0.06 s | Big switch, slowed down so that it sounds heavy | - |
| CurtainRail | 9114018695 | Curtains Curtain Hardware Rattle 5 (SFX) | ProSoundEffects | 4.3 s | volume 0.64, from 0.45 s | Curtain pulled along its rail | - |
| MicBump | 9116917659 | Microphone Stand Drop To Studio Floor 1 (SFX) | ProSoundEffects | 1.4 s | volume 0.34, from 0.34 s | Knock against a microphone | A microphone stand that falls |
| FireworksFar | 9112780898 | Fireworks Sparse 2 (SFX) | ProSoundEffects | 39.6 s | volume 2.2, looped | Fireworks far away, 40 s | - |

## Crystal and glass

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| CrystalTink | 9114619224 | Glass Tinks 5 (SFX) | ProSoundEffects | 2.8 s | volume 1.9, from 0.08 s | Clear glass tinks | - |
| GlassChime | 9120749869 | Wind Chimes 1 (SFX) | ProSoundEffects | 7.5 s | volume 2.4, from 0.11 s | Wind chimes that move all the time | - |
| CrystalGlow | 9125602386 | Heavenly Harmonic Presence Glowing Crystal R (SFX) | ProSoundEffects | 36.0 s | volume 0.4, looped | Heavenly glowing-crystal pad | - |
| GlassShatter | 9114592510 | Glass Breaks 7 (SFX) | ProSoundEffects | 2.1 s | volume 1.9, from 0.43 s | Glass breaking | - |
| PrismSweep | 9125646918 | Magic Whooshes Pass Bys Metallic Shimmering  (SFX) | ProSoundEffects | 1.8 s | volume 3.1, from 0.58 s, hits at 0.75 s | Metallic, shimmering magic whoosh | - |
| GlassHarp | 9126203855 | Wave Tone Constant Clean Hum Random Pitch Be (SFX) | ProSoundEffects | 4.7 s | volume 4.7, from 1.05 s | One steady clean tone, close to E5; change the speed for other notes and stack it for a chord | An electronic tone, not a real glass |
| GlassChord | 1841209807 | Glass Crystal | APMOfficial | 6.1 s | volume 0.67, from 0.08 s | Clear glass notes with a long end | - |
| Chandelier | 9113782586 | Chandelier Shakes Tinkles Glass Rattle 5 (SFX) | ProSoundEffects | 10.5 s | volume 1.4, from 0.5 s, for 2.6 s, hits at 0.5 s | Glass drops of a chandelier shaking | - |
| ReverseGlass | 9119031599 | Shaft Of Light 1 (SFX) | ProSoundEffects | 2.3 s | volume 0.94, from 0.55 s, for 0.92 s, hits at 0.74 s | Glassy shimmer that swells and stops dead: splinters flying together | Judged by its shape, the title is "Shaft Of Light" |

## Space

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| Warp | 9126102694 | Time Warp Searing Build Up Large Suck Rumble (SFX) | ProSoundEffects | 2.9 s | volume 0.47, from 0.25 s | Time warp: build-up with a big suck | Deep: a phone loses about 12 dB |
| Portal | 9125626856 | Light Cone Suck Synth And Reverse Cymbal Bui (SFX) | ProSoundEffects | 3.1 s | volume 0.6, from 1.11 s, hits at 1.89 s | Short synth and reverse cymbal suck | - |
| SpaceDrone | 9116386800 | Magic Force Field Constant 1 (SFX) | ProSoundEffects | 36.0 s | volume 0.58, speed 0.8, looped | Constant magic force field | Nearly silent on a phone (loses 28 dB): always play a brighter sound on top |
| HelmetBreath | 9113073932 | Air Regulator Scuba Tank 4 (SFX) | ProSoundEffects | 5.3 s | volume 0.29, speed 0.8, from 0.46 s, hits at 0.8 s | Breath through a diving regulator, slowed down | - |
| FallingTone | 125883627164334 | Slow slide down | APMOfficial | 6.3 s | volume 0.22, speed 0.5, from 0.9 s, for 3.3 s | One smooth tone that sinks for more than six seconds | - |
| PianoNote | 9120217547 | Toy Piano Grand Hitting Each Key 3 (SFX) | ProSoundEffects | 2.3 s | volume 2.9, speed 0.75, from 0.32 s | One key of a toy piano, slowed down | A toy piano, so thinner than a real one |
| PaperFold | 9118835414 | Scrapbook Open And Turn Pages 2 (SFX) | ProSoundEffects | 1.5 s | volume 1.1, from 0.74 s, hits at 0.08 s | Crisp paper | The page of a scrapbook being turned |
| StoneRoll | 9118662215 | Rock Rolls Down Long Concrete Chute Tumble 1 (SFX) | ProSoundEffects | 3.5 s | volume 1.4 | Rock rolling with gravel | - |
| DoorHandle | 9114138202 | Door Knob Jiggle 4 (SFX) | ProSoundEffects | 2.0 s | volume 0.56, from 0.28 s, hits at 0.32 s | Real door handle | - |

## Candy

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| CandyPop | 9113263444 | Balloon Pop 2 (SFX) | ProSoundEffects | 0.5 s | volume 0.32, speed 1.2 | Balloon pop, pitched up | May be sharp |
| Fizz | 9113040641 | Acid Sizzle Baking Soda In Vinegar 1 (SFX) | ProSoundEffects | 21.0 s | volume 6, speed 1.15, from 0.05 s, for 3 s, hits at 1.21 s | Baking soda fizzing in vinegar | - |
| CandyMachine | 9113704271 | Candy Machine Coin Drops Insert Vending 7 (SFX) | ProSoundEffects | 1.3 s | volume 1.1, from 0.3 s | Coin going into a candy machine | - |
| Crank | 9117044099 | Music Box Winding Up 4 (SFX) | ProSoundEffects | 1.6 s | volume 4.9, from 0.3 s | Winding up a music box | - |
| Splotch | 9117141485 | Oatmeal Glop 3 (SFX) | ProSoundEffects | 2.1 s | volume 1.9, from 0.04 s | Thick porridge dropping: a wide, soft plop | Deep: a phone loses about 8 dB |
| FallingWhistle | 9114447104 | Fireworks Fast 2 (SFX) | ProSoundEffects | 5.3 s | volume 0.78, from 0.28 s | Whistle of something falling out of the sky, 4 s | - |
| JarLid | 9116734709 | Metallic Squeaks Shrill Unscrewing 3 (SFX) | ProSoundEffects | 1.7 s | volume 1.7, from 0.08 s, for 1.1 s, hits at 0.36 s | Squeaky metal lid being unscrewed | - |
| Sprinkles | 9114185957 | Dropping Beads 4 (SFX) | ProSoundEffects | 1.7 s | volume 1.4, from 0.08 s, for 0.85 s | A few beads falling on a hard surface | - |
| MatchStrike | 9120930155 | Wood Matches 1 (SFX) | ProSoundEffects | 8.6 s | volume 2.8, from 3.31 s, for 2 s | One match being struck | - |

## Ice

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| IceCrack | 9114858583 | Ice Crackle Large Block Cracks 1 (SFX) | ProSoundEffects | 4.0 s | volume 0.39, from 0.37 s | Large ice block cracking | - |
| Frost | 9114617437 | Glass Stress 2 (SFX) | ProSoundEffects | 0.9 s | volume 0.25, speed 1.2, from 0.12 s | Glass under stress, standing in for frost | Glass, not ice |
| IceShatter | 9114856534 | Ice Block Drop To Concrete Shatter 6 (SFX) | ProSoundEffects | 2.7 s | volume 0.88, from 0.42 s | A real ice block breaking on concrete | - |
| SkateScrape | 9114867753 | Ice Skate Hockey Pass Bys 1 (SFX) | ProSoundEffects | 4.9 s | volume 2, from 2.2 s, for 1.2 s, hits at 0.52 s | Skate blade cutting the ice when it brakes | - |
| SkateGlide | 9114868849 | Ice Skates 2 (SFX) | ProSoundEffects | 28.2 s | volume 3.6, looped | Skates gliding on ice; change the speed with the skater | Not marked as a seamless loop |
| FrostCrackle | 9125611419 | Ice Freeze Large Piece Crackles Liquid Nitro (SFX) | ProSoundEffects | 2.5 s | volume 0.16, from 0.24 s, for 2.1 s | Ice freezing, fine crackling | - |

## Toxic

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| ToxicBubble | 9112752575 | Bubbles Dribble Small Bloops 3 (SFX) | ProSoundEffects | 13.9 s | volume 1.1, looped | Small dribbling bubbles | Not marked as a seamless loop |
| SlimeSplat | 9119990528 | Tentacle Slime 2 (SFX) | ProSoundEffects | 1.5 s | volume 2.3, from 0.33 s | Gooey, juicy tentacle slime | - |
| HazardAlarm | 9114024708 | Damage Zone Alarm 1 (SFX) | ProSoundEffects | 36.0 s | volume 0.33, looped | Damage zone alarm | - |
| PipeGurgle | 9125498759 | Drain Bubbling Liquid Gurgle Emptying Drain  (SFX) | ProSoundEffects | 1.9 s | volume 0.56, from 0.18 s | Water gurgling in a pipe | - |
| ValveSqueak | 9126154210 | Valve Squeak Slow Metal Squeaks Valve Turnin (SFX) | ProSoundEffects | 1.4 s | volume 0.32, from 0.16 s | Squeaky quarter turn | - |
| Splat | 9113663579 | Cake Wet Splats 5 (SFX) | ProSoundEffects | 1.4 s | volume 0.63, from 0.28 s | One wet splat; the older SlimeSplat is longer and deeper | A cake |
| Squeegee | 9114617172 | Glass Squeak 1 (SFX) | ProSoundEffects | 0.8 s | volume 2.7 | Rubber wiper on glass | - |

## Arcade

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| ArcadeBlip | 16480578302 | Audio/Roblox_Pinball_8Bit_Blip_10 | Roblox | 1.2 s | volume 0.46 | 8-bit blip from Roblox's pinball kit | - |
| CoinInsert | 16480549189 | Audio/Roblox_Pinball_Token_Insert_03 | Roblox | 1.9 s | volume 0.61, from 0.06 s, hits at 0.34 s | Token going into the machine | - |
| LevelUp | 16480577565 | Audio/Roblox_Pinball_8Bit_Riser_04 | Roblox | 2.9 s | volume 0.43 | 8-bit riser from the same kit | A rising sweep, not a level-up melody |
| ArcadeTune | 16480577096 | Audio/Roblox_Pinball_8Bit_Tone_Loop_03 | Roblox | 13.2 s | volume 0.39, looped | 8-bit tone loop from Roblox's pinball kit; stops when the picture stops | Deep: a phone loses about 8 dB |
| PlasticBricks | 9117507083 | Plastic Drop 4 (SFX) | ProSoundEffects | 4.4 s | volume 0.92, from 1.26 s | Plastic pieces falling on a floor | - |

## Forge and dragon

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| Hammer | 9113445305 | Blacksmith Anvil Hammer Hits 1 (SFX) | ProSoundEffects | 1.4 s | volume 0.7 | Blacksmith hammer on an anvil | - |
| FireBurst | 9117983605 | Pyro Fire Ball Burst 9 (SFX) | ProSoundEffects | 1.5 s | volume 0.59, from 0.37 s | Short burst of a fire ball | Deep: a phone loses about 14 dB |
| FireLoop | 9118030782 | Rain Of Fire 3 (SFX) | ProSoundEffects | 56.0 s | volume 2.2, looped | Many small bursts of fire, steady enough for a bed | Not marked as a seamless loop. After 28 s single crackles get loud enough to clip, so stop it before that |
| LavaLoop | 9112823197 | Lava Rumble 1 (SFX) | ProSoundEffects | 51.0 s | volume 0.43, looped | Lava rumble | Deep: a phone loses about 7 dB |
| DragonRoar | 9120031442 | Thunder With Lion Roar Searing Blast Growl 3 (SFX) | Roblox | 4.1 s | volume 1.9, speed 0.9, from 0.25 s, hits at 0.37 s | Lion roar mixed with thunder, slowed down a little | Deep: a phone loses about 7 dB |
| Portcullis | 9116635534 | Metal Grate Movement With Chain Rattling 1 (SFX) | ProSoundEffects | 2.7 s | volume 0.79, from 0.12 s | Iron gate with its chain | - |
| Bellows | 9113419156 | Bellows Mechanical Pumping 1 (SFX) | ProSoundEffects | 3.1 s | volume 4.4, from 0.66 s, for 0.62 s, hits at 0.28 s | One pump of a bellows | - |
| Quench | 9118883047 | Searing Bursts 13 (SFX) | ProSoundEffects | 2.7 s | volume 1, from 0.24 s, hits at 0.16 s | Searing burst that goes from sharp to soft: hot metal in water | Not a recording of real quenching |
| DragonGrowl | 9126100408 | Thunder With Lion Roar Growl Low Rumble Roar (SFX) | ProSoundEffects | 2.2 s | volume 0.59, speed 0.9, from 0.2 s, hits at 0.9 s | Low lion growl mixed with thunder | Deep: a phone loses about 7 dB |
| HammerBreak | 9116775177 | Metal Pop Snap Stress 5 (SFX) | ProSoundEffects | 2.1 s | volume 2.4, from 0.05 s, for 0.75 s | Metal thing breaking with a dull sound | - |

## Underwater

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| BubblesRise | 9125409816 | Bubbles Small Underwater Above Water Quality (SFX) | ProSoundEffects | 4.3 s | volume 0.87, from 0.03 s, hits at 0.45 s | Small underwater bubbles | - |
| BubblePop | 17208204604 | Roblox GUI - Bubble | Roblox | 0.5 s | volume 0.85 | Roblox UI bubble | - |
| Sonar | 9113406902 | Beeps Ui 3 (SFX) | ProSoundEffects | 3.4 s | volume 1.2, from 0.07 s, for 1.5 s | Short sonar-like beeps | Described as interface beeps, not a real ping |
| WhaleSong | 9114160616 | Double Conch Shell Blowing Into Shell 3 (SFX) | ProSoundEffects | 7.5 s | volume 0.85, speed 0.8, from 0.38 s, for 5 s, hits at 4.86 s | Low conch shell call | A conch, but the classifier tags it as whale song. Deep: a phone loses about 11 dB |
| Kraken | 9114166996 | Dragon Wailing 2 (SFX) | ProSoundEffects | 4.3 s | volume 2.1, speed 0.6, from 0.23 s, hits at 2.92 s | Dragon wail slowed down to a huge deep groan | - |
| Splash | 9120585252 | Water Splash Big Water Splash Dive In 1 (SFX) | ProSoundEffects | 3.6 s | volume 1.4, from 0.12 s, hits at 0.22 s | Something big diving in | - |
| UnderwaterLoop | 9126147241 | Underwater Movement Gurgly Mysterious Cu Boa (SFX) | ProSoundEffects | 43.2 s | volume 0.55, looped | Water moving around the ears, 43 s | Not marked as a seamless loop. Deep: a phone loses about 5 dB |
| LeatherCreak | 9125408271 | Brush Scrub Rubbing On Leather Seat Cushion  (SFX) | ProSoundEffects | 1.5 s | volume 0.75, from 0.06 s | Rubbing on leather: an arm pulled over stone | - |
| ClamSnap | 9120873624 | Wooden Chest Open Close Cedar Box 5 (SFX) | ProSoundEffects | 2.1 s | volume 0.61, from 0.54 s | Heavy wooden box snapping shut | Deep: a phone loses about 11 dB, so put a CrystalTink or Clapper on top |

## Clock and time

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| ClockTick | 1835342630 | Deadly Heist Clock Ticking | APMOfficial | 13.8 s | volume 2.7, looped | Ticking clock, one tick every 0.22 s | From a heist music album, but no music was found under the ticks |
| Gong | 9114630450 | Gong Hit Resonant Trail 3 (SFX) | ProSoundEffects | 3.6 s | volume 1.2 | Resonant gong hit | - |
| Rewind | 1846572638 | Rewind Effect | APMOfficial | 7.6 s | volume 0.44, from 0.63 s, for 3 s, hits at 2.34 s | Comic tape rewind | - |
| ClockTock | 9113816628 | Clock Mechanism 1 (SFX) | ProSoundEffects | 1.3 s | volume 0.92, from 0.15 s, for 0.16 s | One tick of a clock mechanism with a small metal ring after it | - |
| TickDry | 12221976 | clickfast.wav | Roblox | 0.1 s | volume 0.34 | The driest and smallest tick of the bank | - |
| ClockStrike | 9113816348 | Clock Chimes 2 (SFX) | ProSoundEffects | 59.1 s | volume 0.64, speed 0.8, from 0.04 s, for 4.1 s | One stroke of a grandfather clock, slowed down | - |
| MetalSpring | 9116849304 | Metal Spring 2 (SFX) | ProSoundEffects | 9.5 s | volume 0.16, speed 1.6, from 0.66 s, for 1.2 s | Spring that trembles, pitched up so that it sounds small | - |
| CoinRoll | 9116741903 | Metal Lid Wobble Spin Settle Rotate 1 (SFX) | ProSoundEffects | 7.3 s | volume 0.81, speed 1.4, from 0.9 s | Metal disc that wobbles faster and faster until it lies still | The lid of a pot, pitched up |
| SafeDial | 9118728130 | Rotary Switch 8 (SFX) | ProSoundEffects | 1.7 s | volume 1.4, from 0.02 s | One click of a turning dial | - |
| SafeBolt | 9119242238 | Small Safe 1 (SFX) | ProSoundEffects | 2.5 s | volume 0.79, from 1.24 s, hits at 0.42 s | Bolts of a small safe | - |

## Black hole

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| BlackHoleDrone | 9112795571 | Hollow Rumble 2 (SFX) | ProSoundEffects | 76.8 s | volume 0.64, speed 0.75, looped | Hollow rumble slowed down | Nearly silent on a phone (loses 37 dB): always play a brighter sound on top |
| ReverseSuck | 9118159096 | Reverse Suck 2 (SFX) | ProSoundEffects | 1.5 s | volume 1.2, from 0.06 s, hits at 0.87 s | Reversed suck | - |
| ReverseBoom | 9120768742 | Wind Suck Backwards Swooshing Build Up 2 (SFX) | ProSoundEffects | 3.6 s | volume 1.7, from 0.9 s, hits at 2.42 s | Wind that builds up backwards and stops: an explosion played in reverse | Judged by its shape and title |

## Choir and bells

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| Choir | 9114792002 | Heavenly Presence Thick Melodic Choir Pad 3 (SFX) | ProSoundEffects | 36.0 s | volume 0.52, looped | Heavenly choir pad | - |
| HarpGliss | 1840525338 | Harp Glissando (B) | APMOfficial | 8.4 s | volume 4.5, from 0.33 s, for 4 s | Harp glissando | - |
| ChurchBell | 9113804401 | Church Bell Soft Clanking Hits 2 (SFX) | ProSoundEffects | 4.2 s | volume 1.2 | Soft church bell | - |
| HarpNote | 1846712272 | Harp Effect 8 | APMOfficial | 11.2 s | volume 0.63, from 0.22 s, for 0.6 s | First note of a harp run, about F5; change the speed for other notes | - |
| HandBell | 9113584742 | Brass Hand Bell 1 (SFX) | ProSoundEffects | 6.6 s | volume 0.56 | Small hand bell | - |
| ChimeNote | 9114133866 | Door Chime Single Dings 5 (SFX) | ProSoundEffects | 12.2 s | volume 1.7, from 0.28 s, for 2.4 s | One warm ding of a door chime | - |
| MusicBoxNote | 9117043866 | Music Box Swan Lake Single Notes 20 (SFX) | ProSoundEffects | 3.9 s | volume 0.69, from 0.58 s | One note of a music box, about C#6 | - |
| GlockenspielRun | 1842312835 | Glockenspiel Sounds (a) | APMOfficial | 4.8 s | volume 0.92, hits at 0.74 s | Short rising run on a glockenspiel | - |
| WingsOpen | 9120772265 | Wing Flaps 5 (SFX) | ProSoundEffects | 0.8 s | volume 0.41, from 0.06 s, hits at 0.12 s | Big soft wings opening | - |

## Phonk

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| PhonkBeat | 1837647906 | 808 Jam | APMOfficial | 7.6 s | volume 0.37, hits at 0.08 s | Electronic 808 beat | Dance style, not real phonk |
| Bass808 | 9039929772 | Infinity Blast 808 | APMOfficial | 3.8 s | volume 0.51, from 0.43 s | 808 bass hit | Nearly silent on a phone (loses 24 dB): always play a brighter sound on top |
| PhonkCowbell | 9114575782 | Giant Cow Bell Bursts Of Thin Tin Rattling 1 (SFX) | ProSoundEffects | 4.0 s | volume 1.4, from 0.08 s, for 1.5 s, hits at 0.35 s | Real cowbell for the phonk accent | A rattling cow bell, not the tuned phonk cowbell |
| NeedleDrop | 9125795875 | Record Player Ge Wildcat Portable Needle Dow (SFX) | ProSoundEffects | 2.5 s | volume 1.1, from 0.04 s, for 1.58 s, hits at 0.22 s | Needle set down on a record, then crackle | - |

## World shows

For the shows of `eggs/WORLD_SHOWS.md`, added on 30 December 2026 in the evening. Riser2, Riser3, Riser5 and HushIn "hit" at the moment they stop: `ctx:SoundHit(at, "Riser3")` starts 3 s before `at` and is silent from `at` on.

| Name | Id | Title | Creator | Length | Played as | Why | Uncertain |
|---|---|---|---|---|---|---|---|
| SkyTurn | 9120704346 | Whoosh Deep Booming Blast Reversed At Tail 1 (SFX) | ProSoundEffects | 3.1 s | volume 0.77, from 0.05 s, hits at 0.5 s | Deep whoosh with a body, for a sky that turns into another one | - |
| SkyTear | 9113716564 | Canvas Rip Big Thick Canvas Tears 1 (SFX) | ProSoundEffects | 3.3 s | volume 0.26, speed 0.7, from 0.66 s, hits at 0.55 s | Thick canvas tearing, slowed down so that it sounds big: a rift opens | Real cloth; put an ElectricZap or SkyTurn under it |
| LightningNear | 9116282544 | Lightning Strike Sharp Hissing Crack 1 (SFX) | ProSoundEffects | 9.1 s | volume 0.64, from 1.76 s, for 4.5 s, hits at 0.06 s | Lightning striking right here: sharp crack, then a long roll | - |
| ThunderFar | 9119841549 | Synth Thunder Tubular Cracks Rolls 7 (SFX) | ProSoundEffects | 9.0 s | volume 1.2, from 1.05 s, for 4 s, hits at 0.5 s | Thunder far away, starts soft and rolls out | - |
| WindRush | 9125633095 | Lung Wind Whoosh Breathy Blasts Arctic Chill (SFX) | ProSoundEffects | 10.1 s | volume 1.8, from 2.2 s, for 3.4 s, hits at 1.6 s | One big gust that comes, passes and is gone | - |
| FallWind | 9119462416 | Spiraling Wind Data Tunnel Travelling 2 (SFX) | ProSoundEffects | 18.0 s | volume 0.73, looped | Air rushing past while something falls or flies fast | Has a soft synthetic whistle in it. Not marked as a seamless loop |
| GroundCrack | 9114220331 | Earthquake Cracking 3 (SFX) | ProSoundEffects | 7.6 s | volume 1.9, from 0.1 s, hits at 0.65 s | The ground breaks open: cracking and debris for 4 s | - |
| RockSplit | 9113219397 | Avalanche Rock Cracks 2 (SFX) | ProSoundEffects | 4.5 s | volume 1.8, from 0.28 s, for 2.2 s | Three single stone cracks, one after the other | - |
| StonePlates | 9118655392 | Rock Movement 4 (SFX) | ProSoundEffects | 10.1 s | volume 1.6, from 6.95 s | Stone plates grinding along each other, two pushes | Small stones recorded very close |
| SlabDrop | 9119186434 | Slab Drop Debris 2 (SFX) | ProSoundEffects | 1.9 s | volume 0.69, from 0.43 s | A slab of stone lands, small pieces follow | - |
| BigRumble | 9125615158 | Jupiter Destroy Rumble And Roar Bubbling Mag (SFX) | ProSoundEffects | 36.0 s | volume 1.6, looped | Slow big rumble that phones can play too; use it instead of Rumble | Recorded for a planet that breaks up, with some air in it. Not marked as a seamless loop |
| GrowLoop | 9112747580 | Beanstalk Growth 1 (SFX) | ProSoundEffects | 56.0 s | volume 0.39, looped | Plants shooting up: crunching and crackling | - |
| Riser2 | 9120746491 | Whooshy Magic Sucks Somewhat Phasey 1 (SFX) | ProSoundEffects | 4.7 s | volume 3.2, from 1.95 s, hits at 2 s | Build-up of exactly 2 s that stops dead | - |
| Riser3 | 9125626784 | Light Cone Suck Synth And Reverse Cymbal Bui (SFX) | ProSoundEffects | 5.7 s | volume 0.63, from 2.3 s, hits at 3 s | Build-up of exactly 3 s that stops dead | - |
| Riser5 | 9046338207 | Smoldering Fate Rise | APMOfficial | 9.0 s | volume 1.1, from 2.5 s, hits at 5 s | Build-up of exactly 5 s, steepest in the last second, stops dead | - |
| KidsAah | 9113786045 | Childrens Voices 6 (SFX) | ProSoundEffects | 3.1 s | volume 0.75, from 0.84 s, hits at 1.45 s | A group of children: "aaah", rising for 1.5 s | Human voices |
| HushIn | 9118158795 | Reverse Suck 1 (SFX) | ProSoundEffects | 2.3 s | volume 0.45, from 1 s, for 0.87 s, hits at 0.85 s | Air sucked in and cut off: everything after it is silence | - |
| BigHit | 9114363843 | Explosive Boom 1 (SFX) | ProSoundEffects | 7.6 s | volume 0.72, from 0.3 s | The biggest hit of a show: hard attack, 4 s of tail, enough middle range for phones | - |
| RockBlast | 9114224721 | Earthquake Explosion 1 (SFX) | ProSoundEffects | 6.1 s | volume 0.7 | Hit with stone and debris bursting out | - |
| MetalBoom | 9114225758 | Echoing Metal Bangs 5 (SFX) | ProSoundEffects | 6.2 s | volume 1.1, from 0.29 s | Huge sheet of metal hits the ground and echoes: a vault door, a giant machine | - |
| GlassWall | 9114600574 | Glass Crash 2 (SFX) | ProSoundEffects | 13.7 s | volume 0.64, from 0.58 s, for 5.2 s | A big wall of glass gives way and keeps falling for 5 s | Has some thunking in it; put a GlassShatter on its start |
| GlassRain | 9118763010 | Safety Glass 1 (SFX) | ProSoundEffects | 5.0 s | volume 0.68, from 0.85 s, hits at 0.08 s | A pane bursts and its splinters rain down | - |
| PaperTear | 9117203567 | Paper Bag Rips 13 (SFX) | ProSoundEffects | 3.0 s | volume 0.97, from 0.23 s, for 1.1 s | Wrapping paper ripped open in one pull | A paper bag |
| GiantMoan | 9125456190 | Contrabass Clarinet Simulated Whale Sounds 1 (SFX) | ProSoundEffects | 2.3 s | volume 0.73, speed 0.55, from 0.15 s, hits at 1.36 s | Long friendly call of something enormous, like a whale | A contrabass clarinet, slowed down a lot |
| GiantTalk | 9126210261 | Whale Vocal Underwater Talk With Sea Creatur (SFX) | ProSoundEffects | 9.9 s | volume 1.7, speed 0.8, from 2.05 s, for 1.15 s, hits at 0.55 s | Something huge mumbles two words | An imitated whale voice, sounds nearly human |
| GiantPurr | 9120047259 | Tiger Pitched Down 11 (SFX) | ProSoundEffects | 5.1 s | volume 0.96, from 0.15 s, for 2.75 s | Big cat purring and growling, deep and slow | A tiger pitched down; keep it quiet, or it sounds angry. Deep: a phone loses about 7 dB |
| GiantBell | 9113804189 | Church Bell Single Hits Double At Head 3 (SFX) | ProSoundEffects | 7.8 s | volume 2, speed 0.5 | One stroke of a bell as big as a house, rings for 5 s | A church bell at half speed |
| GearsTurn | 9116908667 | Metal Winch Gears 1 (SFX) | ProSoundEffects | 18.4 s | volume 1.2, speed 0.75, from 0.5 s | Heavy gears turning, 18 s; stop it with an end time | A winch, slowed down |
| ChoirSwell | 1842131508 | Fourth Choral (sting a) | APMOfficial | 10.1 s | volume 1.4, from 0.2 s, for 5 s, hits at 0.85 s | Choir on one bright major chord that opens and fades | Cut out of a longer piece |
| SplashGiant | 9114587362 | Giant Splash 2 (SFX) | ProSoundEffects | 6.9 s | volume 0.41, from 0.36 s | Something enormous falls into the water, 4 s of spray | - |
| WaveRoar | 9120617523 | Waves Med To Large 5 (SFX) | ProSoundEffects | 7.5 s | volume 1.6, from 0.15 s, hits at 3.25 s | A big wave rolls in, highest after 3 s, and runs out | - |
| FireWhoosh | 9114439216 | Fire Whoosh 4 (SFX) | ProSoundEffects | 6.3 s | volume 0.64, from 1.1 s, hits at 0.9 s | Wall of fire sweeping past, 3 s | - |
| FireJet | 9114446277 | Fire Whoosh 6 (SFX) | ProSoundEffects | 1.5 s | volume 0.84, from 0.18 s, for 0.4 s, hits at 0.06 s | One short jet of flame | - |
| WingBeat | 9120773998 | Wing Flaps 15 (SFX) | ProSoundEffects | 2.3 s | volume 0.34, from 0.05 s, for 0.42 s, hits at 0.14 s | One beat of giant wings; play it once per beat, lower speed = bigger | Deep: a phone loses about 7 dB |
| Flutter | 9113992820 | Creature Wings 5 (SFX) | ProSoundEffects | 2.4 s | volume 0.78, from 0.6 s, for 1.3 s | Feathers or petals fluttering past | - |
| FlutterMany | 9125386815 | Bat Noises Bursts Of Wings Flapping Fast Awa (SFX) | ProSoundEffects | 2.6 s | volume 2.5, from 0.2 s | A whole swarm of small wings, feathers or pixels breaking apart | - |
| SandPour | 9118029577 | Raining Sand 2 (SFX) | ProSoundEffects | 5.4 s | volume 4.2, from 0.72 s | Sand raining down for 3 s | - |
| CountTick | 9120917794 | Wood Impacts Soft Impacts On Temple Blocks 5 (SFX) | ProSoundEffects | 0.5 s | volume 0.75, for 0.22 s | Soft wooden tick for the climbing odds; raise the speed with the number | - |
| EyesOpen | 9125635430 | Magical Exit Sparkling Pass Bys Clinking Chi (SFX) | ProSoundEffects | 3.5 s | volume 0.42, from 0.18 s, for 1.6 s, hits at 0.32 s | Short shimmer: two eyes light up in the dark | - |
| KidsYeah | 1841221347 | Yeah | APMOfficial | 2.9 s | volume 0.54, from 0.05 s, hits at 0.12 s | Children shout "yeah!" | Human voices |

## Which step of a show needs what

The steps are those of `eggs/WORLD_SHOWS.md`. A suggestion, the brief wins. No more than four sounds at once, and only one of them big.

| Step | Names |
|---|---|
| Ordinary: the plaza | Birds (quiet), WindLoop (quiet) |
| The wrong thing | Twinkle, TickDry, CrystalTink or one small sound of the egg; only one |
| Sky changes | SkyTurn on the first moment of the change; SkyTear for a rift; WindGust for a soft one in Common |
| Glowing or splitting ground | RockSplit (three first cracks), GroundCrack, StonePlates while plates move, SlabDrop when one lands, BigRumble below it all |
| Storm | ThunderFar before, LightningNear on the bolt, ThunderRoll after, RainLoop |
| The giant appears | BigRumble or Riser5 while it comes, KidsAah when we see all of it, ChoirSwell if it is beautiful, GiantMoan, GiantTalk or GiantPurr if it lives |
| Falling, flying | FallWind as long as it lasts, WindRush for things that pass |
| Build-up | Riser2 (Common, Rare), Riser3 (Legendary), Riser5 (Secret), always with SoundHit on the beginning of the hush |
| Hush | HushIn with SoundHit on its beginning, then 0.3 s nothing at all; Heartbeat once if it is long |
| The hit | BigHit with the sound of the egg on top; RockBlast for stone, MetalBoom for metal, SplashGiant for water, FireWhoosh for fire. Impact for smaller ones |
| Climbing odds | CountTick with a speed from 1 to 2 as the number grows, at most 12 per second, TierNote on the true number |
| Two eyes light up | EyesOpen |
| Joy | KidsYeah or Cheer, not both; Pop and Reveal sounds come from the shared part |
| The world breaks | GlassWall with GlassShatter on its start, GlassRain for a smaller pane, FlutterMany for feathers, petals and pixels, PaperTear for paper, SandPour for sand |

## Sounds for the new giants

Written from the first list of the show director (`progress_shows.md`); if a show changes, its brief wins.

| Show | Names |
|---|---|
| Common, the Sleeper and his sneeze | GiantPurr (quiet), SneezeBuild and Sneeze at speed 0.6, WindRush, CloudPuff |
| Rare, the Bloom | GrowLoop, StretchCreak, Leaves, Flutter |
| Festive, the Nutcracker | GearsTurn, WoodTock and Clapper at speed 0.5 for the bite, PaperTear |
| Epic, hands of storm cloud | ThunderFar, LightningNear, BigHit for the clap, RainLoop |
| Brainrot, the duck | DuckSqueak at a lower speed after every stop, PlasticBricks |
| Legendary, the Scarab | StonePlates, SandPour, BrassSwell, ChoirSwell |
| Creator, the studio camera | GearsTurn (quiet), CameraShutter with SwitchClunk, CurtainRail |
| Mythic, the glass serpent | GlassHarp, GlassChord, GlassRain |
| Cosmic, the Great Gyroscope | GearsTurn, FallWind, MetalBoom |
| Stellar, the Spoon | CrystalTink at speed 0.6, Splotch, Pop |
| Glacial, the Skate | SkateScrape, IceCrack, FrostCrackle |
| Toxic, the Professor | GiantTalk, Pop, Squeegee |
| Neon, the level is a face | SwitchClunk, ArcadeBlip, FlutterMany |
| Infernal, the Smith | Hammer at speed 0.6 with BigHit, FireWhoosh, FireJet, GiantPurr |
| Abyssal, the kraken | GiantMoan, Kraken, WaveRoar, SplashGiant, UnderwaterLoop |
| Chrono, the Pendulum | SkyTurn at speed 0.8 per swing, ClockStrike, ReverseGlass |
| Void, the egg itself | ReverseSuck, HushIn, then nothing, Plop |
| Divine, the Bell | GiantBell, WingBeat, Flutter, ChoirSwell |
| Patrik | LampPull, CardboardFlop, Click |
| Exclusives, the vault door | SafeDial, SafeBolt, MetalBoom, BladeFan |

## Which egg needs what

Every line of the 19 briefs (and of `eggs/_exclusives`) that asks for a sound, and the names that fit it. A suggestion: the shows may choose differently.

| Egg | The brief asks for | Names |
|---|---|---|
| ArcadeEgg | beeps, one tone higher per platform | ArcadeBlip |
|  | two-note pling of the star | CoinInsert |
|  | music bed that stops with the picture | ArcadeTune |
|  | the hall opens | **Gap:** nothing to play, this is an effect on the sound (reverb) |
|  | cabinets switching on | SwitchClunk, NeonHum |
|  | plastic bricks on a floor | PlasticBricks |
|  | television being switched off | TvOff |
| CloudEgg | slow sleepy breathing | Breath |
|  | feather, bristle brush on cymbal | CymbalSwell (quiet) |
|  | "ah... ah..." | SneezeBuild, SlideWhistleUp |
|  | air being sucked in, cut off dead | VacuumWindUp |
|  | the sneeze | Sneeze, Pop, WhooshSoft |
|  | music-box note per lamb | MusicBoxNote |
|  | two warm glockenspiel notes | ChimeNote (twice, second one faster), GlockenspielRun |
| CreatorPlayButtonEgg | three wooden clicks | WoodTock |
|  | curtain rail | CurtainRail |
|  | spotlights | SwitchClunk |
|  | CLACK of the clapperboard | Clapper |
|  | warm cheer | Cheer, Applause |
|  | camera being grabbed | FabricSlide, MicBump |
|  | shutter of the selfie | CameraShutter |
| DragonForgeEgg | portcullis and chains | Portcullis |
|  | CLANG, each blow deeper | Hammer (lower speed per blow) |
|  | the hall answers | Hammer (quiet and later), Portcullis (quiet) |
|  | bellows, fire answers | Bellows, FireBurst |
|  | quench | Quench |
|  | low growl from the egg | DragonGrowl |
|  | hammer breaking | HammerBreak |
| EmeraldSkyEgg | soft plop into earth | Plop, Thud |
|  | three water drops, rising | WaterDrop |
|  | rubbery creak of something growing | StretchCreak |
|  | wind rushing down | WindGust, FallingWhistle |
|  | leaves unrolling | PaperFold, Leaves |
|  | bloom, a deep warm bell | ChurchBell, Gong, Leaves |
|  | popcorn | Popcorn |
| EventHorizonEgg | breath in a helmet | HelmetBreath |
|  | low tone that never arrives | FallingTone |
|  | stones far away, cut off | StoneRoll (short end time) |
|  | suction that gets faster | ReverseSuck, VacuumWindUp |
|  | silence | nothing |
|  | everything played backwards | ReverseBoom, ReverseGlass |
|  | one soft piano-like note | PianoNote |
| GoldenPatrikEgg | lamp pull-switch, room tone, television hum | LampPull, NeonHum (quiet) |
|  | small cabbage rolling over carpet | **Gap:** no recording; FabricSlide and a quiet Thud come closest |
|  | CRUNCH | CabbageCrunch |
|  | picture frame, then cardboard walls | FrameFall, CardboardFlop |
|  | far fireworks with a dull bass rhythm | FireworksFar, Kick (quiet) |
|  | eyelid, a very quiet click | TickDry |
| HaloEgg | one harp-like note per step | HarpNote (faster per step) |
|  | high soft wind | WindLoop |
|  | feathers, silk through a hand | FabricSlide |
|  | small hand bells | HandBell |
|  | muffled heartbeat | Heartbeat |
|  | wings opening, a long breath out | WingsOpen, Breath |
|  | tiny sound of a feather landing | CymbalSwell (very quiet) |
| IceRingEgg | steel runners on ice | SkateGlide |
|  | wind that suddenly ends | WindLoop |
|  | frost, fine crackling | FrostCrackle |
|  | knocks from inside, dull | DoorKnock, Thud |
|  | the line, a skate blade | SkateScrape |
|  | TICK, very small, very dry | TickDry |
|  | glass-harp notes | GlassHarp |
| KrakenPearlEgg | sub-bass hum, water in the ears | UnderwaterLoop, BigRumble |
|  | ping, answered once | Sonar |
|  | arms, leather on stone | LeatherCreak |
|  | clam, heavy wooden box | ClamSnap with Clapper on top |
|  | stone lids, deep grinding | StoneGrind |
|  | one slow heartbeat | Heartbeat |
|  | bubbles in a rising row | BubblePop, BubblesRise |
| MultiverseCosmicEgg | portal that turns inside out | Portal, Warp |
|  | paper world | PaperFold |
|  | jelly world, two boings | Boing, Wobble |
|  | stone world | StoneRoll |
|  | the same crack four times | Crack2 |
|  | choir-like chord, very short | Choir (short end time), RevealSecret |
|  | knocking on wood, door handle | DoorKnock, DoorHandle |
| NorthPoleEgg | wind and rattling in a shaft, thump | WindGust, MetalClamp, SnowImpact |
|  | fire crackle bed | FireLoop |
|  | click plus bell note per tree ring | Click, ChimeNote (faster per ring) |
|  | ribbon, long fabric slide | FabricSlide |
|  | lid knocks from inside | DoorKnock, WoodTock |
|  | spring boing with sleigh bells | Boing, SleighBells |
|  | slow heavy steps on boards | HeavyStep |
| PrismaticMythicEgg | one bright glass note | GlassChord |
|  | wet finger on a glass rim, six voices | GlassHarp (six speeds) |
|  | small crystal clicks | CrystalTink |
|  | harmony slides down until one voice is left | GlassHarp, FallingTone |
|  | all six notes become one | GlassHarp (one speed), GlassChord |
|  | chandelier shiver | Chandelier |
|  | last note, one octave up | GlassChord (speed 2) |
| SigmaBrainrotEgg | squeaky sneaker steps, a trip, clonk into glass | SneakerSqueak, Thud, GlassClonk |
|  | blender motor, pitch climbs | BlenderWhirr |
|  | tock, tock, tock | WoodTock |
|  | a fly in the silence | Fly |
|  | THE squeak of a rubber duck | DuckSqueak |
|  | two dull wooden clonks | Thud, WoodTock |
|  | tiny "ta-da" | ToyTada |
| StormVoltEgg | two heavy metal clamps | MetalClamp |
|  | transformer hum that climbs | NeonHum |
|  | thunder crack, short roll | ThunderCrack, ThunderRoll |
|  | cowbell pattern | PhonkCowbell |
|  | only rain, then a heartbeat-like kick | RainLoop, Kick |
|  | the drop, 808 with a metal hit | Bass808 with Hammer on top |
|  | needle on vinyl | NeedleDrop, VinylScratch |
| SugarCometEgg | fizz with a falling whistle | Fizz, FallingWhistle |
|  | deep SPLOTCH | Splotch with SlimeSplat on top |
|  | heavy plops | Plop, Splotch |
|  | cherry, a small tick | TickDry |
|  | squeaky jar lid, ratchet | JarLid, Crank |
|  | cork pop with sprinkles on porcelain | Pop, Sprinkles |
|  | seven matches | MatchStrike |
| SunburstGoldEgg | heavy stone doors on sand | StoneGrind |
|  | glass-like ting per mirror, rising | CrystalTink, GlassChord |
|  | deep bowed string that swells | BowedSwell |
|  | metal blades fanning open | BladeFan |
|  | low temple drum | TempleDrum |
|  | sunrise chord | BrassSwell |
|  | eclipse, one octave down | BrassSwell (speed 0.5) |
| TimeRiftEgg | TICK with a small spring after-tone | ClockTock |
|  | explosion played backwards, ends with a click | ReverseBoom, Click |
|  | stuck hand, metallic tremble | MetalSpring |
|  | clock strokes, deep and warm | ClockStrike |
|  | glass flying together | ReverseGlass |
|  | stroke thirteen, slightly out of tune | ClockStrike (speed 0.76) |
| ToxicOozeEgg | pipe swallowing, big gulp, plop | PipeGurgle, Gulp, Plop |
|  | valve wheel, squeaky quarter turns | ValveSqueak |
|  | bubble growing | StretchCreak, ToxicBubble |
|  | leaking balloon | BalloonLeak |
|  | muffled heartbeat | Heartbeat |
|  | POP, wet and wide, then four splats | Pop with SlimeSplat, Splat |
|  | squeegee on glass | Squeegee |
| _exclusives | dial clicks | SafeDial |
|  | heavy bolts | SafeBolt |
|  | rolling coin | CoinRoll |
