# EGG_GUIDE: how a hatch show, an egg and its pets are made

For everyone who builds an egg, its pets or its hatch show. Read this, your `eggs/<Egg>/BRIEF.md`, the house rules in `eggs/BRIEFS.md` and the finished example (named at the end) before you start. Progress and decisions: `EGG_PROGRESS.md`.

## Making a show

**This is our work now.** The user designs the egg and pet models in other chats. We deliver the hatch animation, it goes live before those models exist, and it must pick them up by itself later. Everything here that is about models of eggs and pets (parts of sections 1, 3, 4, 5 and 9) is for whoever makes those.

**The folder** is `eggs/<Egg>/show/`:

| File | What it is |
|---|---|
| `pack.json` | `"rarity": "Show<Rarity>"`, `"shared": true`, `"pets": {}`, then `props`, `giants`, `domes`. Never an egg or a pet |
| `giant_<name>.sculta`, `prop_<name>.sculta` | The models that only this show has |
| `show.luau` | `Config` and `Compose(ctx)` |
| `build/`, `captures/` | Made by the tools |

`<Rarity>` is the key of the egg in the game: CloudEgg has `ShowCommon`, IceRingEgg has `ShowGlacial`. The vault for the exclusive pets is `eggs/_exclusives/show/` with `ShowExclusives`, and only has a Rare show (Normal pet) and a Legendary one (Huge pet). `eggs/_secrets/show/` with `ShowSecrets` holds the props that the secret pets bring along and has no `show.luau`. The show itself is installed under the name of the egg: `src/client/Hatch/Eggs/Common.luau`.

**Any egg, any pet.** The tools play the show with the real egg and pets that the game builds out of parts today, through the same adapter as the game. A show never depends on a part of one egg model (cap, nose, lid): see section 1 of `WORLD_API.md`. `--finished` plays it with the models of the egg folder, when there are any; `check.py` does both.

**Order of work.** `S="CloudEgg/show"`, `T` as in section 2.

1. Read the show in `eggs/SHOWS.md`, the law in `eggs/WORLD_SHOWS.md`, then `eggs/_base/WORLD_API.md` and `eggs/_base/sample/show/show.luau`. Look at the pictures of the sample.
2. Models: `build.py $S`, then `look.py $S`, one after the other. The giant first: when it is not impressive as a black shape, nothing later saves it.
3. Write the Common show, one function per beat, all times at the top. `preview.py $S --tier Common`. Then go on with Rare, Legendary and Secret: a rarer show begins with the same beats.
4. While you work: `check.py $S --quick`, and `preview.py $S --tier Rare --strip 2.4` for a single beat.
5. All tiers wide and upright (`--aspect 9:19`), eight pets (`--count 8`), `--reduced`, `--quality 1`, one with another pet (`--pet "..."`), the way in and out. Look at every picture.
6. `check.py $S`, then `install.py $S --check`. `install.py $S` copies it into the game.

**Limits.** Length: Common 2 to 2.8 s, Rare 4 to 5.4, Legendary 7 to 9, Secret 11 to 14. In view: 120,000 triangles, 150 meshes, 90 flying pieces; on a weak phone (quality 1) 45,000, 110 and 35. Giant 9,000 triangles and 14 meshes, prop 3,200 and 8. At most two flashes, `TierHint` exactly once. No `FAIL` in `check.py`; explain every `WARN` you leave.

**What the reviewer looks at** (somebody else, from the pictures and later in the game; section 10 has the scores):

- Does it begin in our ordinary plaza, and does the whole world change?
- Is the giant enormous, behind a small character, and read at once, upright too?
- Is there a hush before the hit, and is the hit the brightest moment?
- Can you see the egg and what happens to it in every beat, also with a plain egg and with another pet?
- Is the pet at the end whole, from the front, above the card?
- Is every tier clearly bigger than the one before, and is the tier unknown until the rarity light?
- Could it be the show of another egg? Then it is not finished.

## 1. What one egg consists of

| File in `eggs/<Egg>/` | What it is |
|---|---|
| `BRIEF.md` | The design. Change it when a better idea wins, and say so. |
| `show/` | The hatch show with its own pack, see "Making a show" |
| `pack.json` | Rarity key, egg and pet names |
| `egg.sculta` | The egg. The build tool makes the cracked version from it. |
| `pet_<name>.sculta` | One file per pet |
| `prop_<name>.sculta` | Only things that a pet brings along in its `Stage` |
| `pets.luau` | `Idle` and `Reveal` movement of every pet |
| `build/`, `captures/` | Made by the tools |

Work only in your own egg folder. Never edit `src/client/Hatch/*`: these modules are shared by every egg. Report a bug in them instead.

## 2. Commands

Run from Git Bash. Full list with run times: `eggs/_base/tools/README.md`.

```sh
T="c:/Roblox studio production/uus/eggs/_base/tools"; E="c:/Roblox studio production/uus/eggs/CloudEgg"
python "$T/build.py" "$E" [names]              # Sculta -> Blender finish -> pack, only what changed
python "$T/look.py" "$E" [names]               # four views, black shape, thumbnail
python "$T/look.py" --family "$E"              # all pets side by side
python "$T/motion.py" "$E" "Cloud Bunny"       # Reveal and Idle as pictures, and 60 s of numbers
python "$T/preview.py" "$E/show" --tier Legendary          # the real show as a contact sheet
python "$T/preview.py" "$E/show" --tier Rare --strip 2.4    # eight pictures around one beat
python "$T/check.py" "$E/show"                 # plays every version and lists what is wrong
python "$T/install.py" "$E/show"               # copies the finished code into src/ (the egg folder: its pets.luau)
```

Look at every picture yourself with the Read tool. A picture nobody looked at proves nothing.

## 3. Art style

**One sentence:** glossy vinyl toys from a cartoon, big heads, clear faces, soft edges, strong flat colours with a painted gradient.

- **Shape first.** Every egg and pet must be recognisable as a black shape at 64 pixels. If two shapes look alike, change the body, not the colour.
- **Proportions.** Head 45 to 60 % of the height, short limbs, thick ends (paws, tips). Nothing thinner than 0.12 studs.
- **Faces.** Eyes sit low and wide, about a quarter of the head height each, dark with one large and one small white shine. Every pet has its own expression. A face must read at 100 pixels. Give eyes and mouth real relief of 0.02 to 0.05 studs; never let two surfaces share the same plane.
- **Edges.** Bevel every hard edge. Bodies come from `blend()`, `loft()` and `revolve()`, never from bare boxes and balls.
- **Colour.** Three main colours and one accent per model, from the palette of the brief. Use `#@shade` for a vertical gradient on big surfaces, darker at the bottom. Avoid pure white and pure black: `#FFFDF4` and `#1B1830` look better.
- **Rarity is design.** A rarer pet has a richer shape, more moving parts and a better idea. Never just another colour or more glow. The legendary pet must be the one a player shows to a friend.
- **Kinds.** `skin` (soft plastic) for nearly everything, `glow` only where light is the idea, `glass` and `metal` for accents.
- No text, digits or logos on models. No real persons, no brands, no characters from elsewhere. Every Patrik follows `docs/PATRYK_STUDY.md`: he never smiles and never hurries.

## 4. Size limits

| Thing | Limit |
|---|---|
| Pet | 4,600 triangles, 16 meshes (the tool may add up to 3 for the coat) |
| Egg | 3,600 triangles, 8 meshes, at most 3.6 wide, 3.9 tall, 3.0 deep |
| Shards | 9,500 triangles, 40 meshes |
| Prop | 3,200 triangles, 8 meshes |
| Set piece that stands around several times (`w_*`) | 1,500 triangles, 3 meshes |
| The giant of the show, all its models together (`giants` in `pack.json`) | 9,000 triangles, 14 meshes |
| Sky dome | 8,000 triangles; 1 mesh, or 12 when it is painted (`style`) |
| An egg and a pet that the game builds out of parts | count as 27 meshes together, like finished ones |
| What the camera sees at once, one pet | quality 3: 120,000 triangles, 150 meshes, 90 flying pieces. Quality 1: 45,000, 110, 35 |
| Every further pet of a multi-hatch | 4,600 triangles and 19 meshes more |
| Effects | 80 particles per burst, 2 lights |

`build.py` measures the models, `check.py` the view. The limits of the view live in `HatchConfig.Budget`.

1 unit = 1 stud in all our files. Models stand on the ground (lowest point 0), centred, and face -Z in the game (+Y in Sculta). `fx_` models have their pivot in the middle.

## 5. Sculta sources

- Name every piece `<part>__<slot>`, for example `mat("earL__fur", ...)`. A part is what moves, a slot is a colour. Slots that begin with `glow`, `glass` or `metal` get that material; all other slots of a part become one mesh with painted colours.
- **Every top-level name becomes a mesh.** Start the names of helper shapes with `_` (`_puffs`, `_body`), or a second, unnamed copy of the shape ends up in the model.
- **The coat.** Players own gold, silver, diamond and prismatic versions of every pet: the game recolours the slot that covers most of the pet and leaves the rest alone. Use one slot name for the main fur, skin or shell on all parts, and name it with `#@coat <slot>` when it is not the biggest one. Look at your pet once in gold: it must still read.
- A helper written with `def` may not have the name of a built-in, or Sculta stops with "cannot redefine built-in". Easy to hit: `section shell tube cone loft text color scale group mirror gear thread add cut`.
- **Painted colours:** `#@shade <slot> <#bottom> <#top>` from bottom to top, `#@fade <slot> <#front> ... <#back>` (2 to 6 colours) from front to back, for tails, flames and beams. Both work on glow slots too.
- **Parts of a giant** are what the show moves: give each a `#@joint` and a name that the show can use (`lidT`, `wheel`, `jaw`). Build it about 10 studs high, the show scales it up.
- Units in the source are studs; scale the finished model by 0.28 at the end. Copy the pattern of `eggs/_base/sample/pet_comet_fennec.sculta`: colour patches are cut from a slightly inflated copy of the skin below them, so they sit on it with a clean edge.
- Joints: `#@joint <part> <x> <y> <z> [parent]`. Put a joint inside both shapes (hip, neck, ear root) so no gap opens when the part turns.
- Mirrored parts end in `L` and `R`. **L is +X, and +X is on the left of the screen.** Build with mirrors only for the shape, then check the tufts and badges by eye.
- Blinking comes free when a part is called `eyes`.
- Evaluate with `--strict`: `WT=ok NM=0 B=0`. No open edges, no inside-out faces.

## 6. The show

**Every hatch is a world show now.** What it tells, how long it lasts and how it feels: `eggs/WORLD_SHOWS.md`. Every function with its parameters, the models of the kit and a short complete show: `eggs/_base/WORLD_API.md`, which wins over this section. The pattern to copy: `eggs/_base/sample/show/show.luau`.

`show.luau` returns `{ Config, Compose, Reveal? }`. It must be written as if it lay in `src/client/Hatch/Eggs/`.

```lua
--!strict
-- Cloud Egg: a sleepy egg sneezes its whole cloud bank away.
local HatchContext = require(script.Parent.Parent:WaitForChild("HatchContext"))
type Context = HatchContext.Context
local rgb = Color3.fromRGB

local Show = {}

Show.Config = {
	Title = "Cloud Egg",
	Palette = { Cover = ..., Main = ..., Accent = ..., Light = ..., Dark = ... },
	CoreColor = rgb(255, 241, 207),
	ClockTime = 9,
	Timing = {
		-- Settle: Common 2 to 2.8, Rare 4 to 5.4, Legendary 7 to 9, Secret 11 to 14.
		-- Card - Pop: 0.5 to 0.7, 0.9 to 1.3, 1.6 to 2.2, 2.4 to 3.2
		Common = { Pop = 1.5, Card = 2.1, Settle = 2.6 },
		Rare = ..., Legendary = ..., Secret = ...,
	},
	-- The way in and out: a pane of glass, or 40 to 90 pieces of an fx_ model
	Veil = { Style = "Pieces", Model = "fx_cloud" },
	Sounds = { "WindLoop", "CloudPuff" }, -- every name the show plays, so they load early
}

function Show.Compose(ctx: Context)
	ctx.World:Start({ Sky = "Plaza" }) -- first: our plaza, the real sky, the player's own character
	-- everything from the first frame to ctx.T.Pop
end

return Show
```

**Stage.** Ground under the egg is (0, 0, 0). The viewer looks from -Z. +X is screen-left. Keep the wedge between the viewer and the pet empty (|x| < 4, z from -30 to -3), and let the floor reach at least 25 studs towards the viewer: with many pets the camera steps far back.

**Time.** `ctx.T.Pop`, `ctx.T.Card`, `ctx.T.Settle`. Write beats as shares of `Pop` or as fixed seconds from the brief. All movement must be a function of time, never "add a bit each frame", because a skip jumps to the end.

| Function | Use |
|---|---|
| `ctx:Track(from, to, ease, fn(alpha, elapsed))` | A movement with a beginning and an end. After `to` it stays at 1. |
| `ctx:Loop(from, to, fn(elapsed, dt))` | Runs every frame in that window |
| `ctx:State(at, fn)` | A change that must also happen after a skip (show, hide, attach) |
| `ctx:Cue(at, fn)` | A one-off that is dropped when it is skipped (sound, burst) |
| `ctx:Prop(name, cf)` / `ctx:Block(spec)` | A model of the pack, or a simple shape. A cylinder lies along X. |
| `ctx.Egg`, `ctx.Pet`, `ctx.Pets`, `ctx.Dome` | Puppets. Write `CF`, `Scale`, `Add`, `AddScale`, `Visible`, `Alpha`, `Tint`, `TintAmount`, `Pose.<part>`, `PartScale.<part>`, `Hidden.<part>` |
| `ctx.World:Sky`, `:Light`, `:Ground`, `:Raise`, `:Sink` | The world of the egg takes over: sky, light, a floor of plates, set pieces |
| `ctx:Act`, `ctx:ActMove`, `ctx:ActLook` | The player's character: poses, ways, where he looks |
| `ctx:Bolt`, `ctx:Pillar`, `ctx:Swirl`, `ctx:Rift`, `ctx:SpeedLines`, `ctx:Hush` | Lightning, light pillar, spiral, tear in the air, speed lines, darkness and silence before the hit |
| `ctx:PointOf(puppet, part, point)` | Where a point of a part is right now |
| `ctx:CrackTo(from, to, value)` | Opens the cracks: 0.35, 0.7, 1 |
| `ctx:TierHint(at)` | The rarity light, the same signal in all eggs. Exactly once per show. |
| `ctx:Shatter(at, options)` | Breaks the egg, usually at `ctx.T.Pop` |
| `ctx:Chunks(at, spec)` | Little models that fly out: the themed part of an explosion |
| `ctx:Burst(at, spec, place, count)` / `ctx:Stream(spec, cf)` | Particles once, or a steady flow. `ctx:Like("Smoke", { ... })` changes a ready-made one. |
| `ctx:Ring`, `ctx:Rays`, `ctx:Light`, `ctx:Flash`, `ctx:Shake`, `ctx:LookTo` | Shockwave, light shafts, light, soft flash, shake, picture mood |
| `ctx.Cam:Key(at, eye, target, fov, ease)`, `ctx.Cam:Cut(...)` | The camera path. `"Flow"` glides through a key. |
| `ctx:Sound(at, name, options)` | Plays a sound of the bank `HatchSounds` |
| `ctx:SoundHit(at, name, options)` | Starts it early, so that its strongest moment falls on `at` |
| `ctx.Home` | Where the pet lands. The camera ends in front of it, facing its front. |
| `ctx.Arrival`, `ctx.ArrivalFrom` | How the pet gets to Home: `"Jump"` out of the egg (default), `"Drop"` from above, `"Rise"` out of the ground, `"Slide"` in from the side, `"Float"` down slowly, `"Grow"` on the spot. `ArrivalFrom` is the start of Drop, Slide and Float, relative to Home. |
| `ctx.Reduced`, `ctx.Quality`, `ctx.Rng` | Reduced motion, 1 to 3, the only allowed source of chance |

**What the shared part already does** (`HatchReveal`): the pet arrives at `ctx.Home` as `ctx.Arrival` says and lands with a squash, ring, sparks, `Pop` and `Reveal<Tier>` sounds, one flash from Rare up, light shafts from Legendary up, the ball of light with its ring and debris at the pop, the last camera move, blinking, the card. From Rare up the pet first stands there as a black shape while the odds climb to the true number, then the eyes open and the colour comes at `Card`; `ctx.RevealDim` says how dark the world gets behind it. The character is thrown aside at the pop to a free place beside the pets and cheers at the end. The other pets of a multi-hatch always hop out behind it. `Show.Reveal(ctx)` replaces the arrival of the best pet when no `Arrival` fits, `ctx.RevealFx = "Light"` or `"None"` when the show brings its own effects, `ctx.OwnCamera = true` when it moves the camera itself up to `Settle`.

**Who does what after the pop.** Any pet of the egg can hatch in any tier (a HUGE pet always plays the Legendary show), so the show never tells a pet to walk, dance or act:

- The **show** brings the pet to Home as one stiff piece, and moves set, light and camera.
- The **pet** acts on the spot: limbs, face, props, its own lamp (`pets.luau`, section 9).
- The **secret pet** brings its own mood. A secret show ends with a hand-over: in the hush before `Pop` (0.4 to 0.7 s, `ctx:Hush`) the stage dims and only the light in the egg stays; from `Card` on the world of the egg comes back.

**The secret show** goes on where the legendary one stops: the world breaks once more, and a second, hidden world with its own giant is behind it. 11 to 14 seconds.

## 7. Good timing

- Something moves in the first 0.15 seconds. No slow fade-ins. But the cover fades away until 0.25 s, so nothing important happens before that.
- The rarity light is the first real colour change of a show. Before it, every hit, lamp and spark stays white or in the colours of the world, never blue, gold or pink. The set may not have the colour of a tier either, or nobody sees the hint.
- One idea at a time. The eye needs about 0.25 s to find a new thing.
- Before every big moment: a wind-up (0.15 to 0.4 s, the other way), then stillness, then the hit in 1 to 3 frames, then a soft settling. The stillness is what makes it big.
- Picture, sound and shake of a hit belong to the same frame.
- Each suspense beat is clearly bigger than the one before: higher, brighter, closer, louder.
- Things overlap: the ears arrive after the head, the cap after the egg.
- Never lie: hints only climb and stop at the real rarity. Never write odds or words about luck yourself, the shared counter does that.
- Tiers share their first beats second by second. A rarer show goes on where the common one would have opened.
- Change the colours from beat to beat, and use few in each. Small before big, dark before bright, still before loud.
- Nothing important outside |x| < 3, or it is lost on an upright phone.

## 8. Comfort and speed

- At most two flashes per show including the shared one, at least 1 s apart, strength up to 0.55, fade 0.3 s or longer. The system enforces this.
- Nothing blinks more than twice a second. No fast full-screen colour changes, no fast spinning of the whole picture.
- Lightning appears, stays 0.15 s or longer and fades. The sky changes over 0.4 s or more. No strong red over the whole picture.
- Reduced motion: no shake, no roll, no camera flights, the ground does not break, the sky fades. The system does this. Check it with `--reduced`, because the camera then only cuts from key to key.
- On an upright phone a longer or wider lens changes little: move the camera instead (`WORLD_API.md`, section 2).
- Quality 1 has fewer pieces, particles and set pieces, and no far floor. The show must still make sense.
- No `Instance.new`, no `task.wait`, no own connections in a show or a pet motion. The system creates, moves and removes everything.

## 9. Pet movement

`pets.luau` returns `{ ["Cloud Bunny"] = { Idle = function(pet, t) ... end, Reveal = function(pet, t) ... end, Stage = ... } }`.

- `Idle` runs forever and also plays in the meadow, so it must be calm, must repeat smoothly and must cost little. `Reveal` runs once for 1.5 s from the pop, or for `RevealSeconds`.
- Write only `Pose`, `PartScale`, `PartTint` (colour of one part, for a lamp that lights up), `Add` and `AddScale`. They come on top of the arrival. `CF`, `Scale` and `Hidden` belong to the show.
- Optional: `Stage = function(ctx, pet, from) ... end` adds props, light, darkness, particles and sound to the entrance, with the functions of section 6 and models of the pack. It runs once while the show is built; `from` is the pop. Only the best pet of a hatch gets it, never the others and never the meadow, so `Reveal` must also look right without it. Everything it adds must be gone or at rest by `ctx.T.Settle`.
- A pet is at most 1.2 times as deep (front to back) as it is high. Players see it from the front: build long animals side-on or in an S-curve, with the head turned to the viewer.
- Every pet moves in its own way. "Bobs up and down" alone is not a movement. Combine a slow body movement, a late second movement (ears, tail) and one small joke every few seconds.
- `Reveal` ends in the pose in which `Idle` begins.

## 10. Quality gate

A creator is done when all of this is true:
1. `build.py` and `check.py` report no failure.
2. Every picture was looked at: `look` for every model, `look --family`, `motion` for every pet, `preview` of all four tiers, upright (`--aspect 9:19`), eight pets (`--count 8`), `--reduced` and `--quality 1`, a strip with a picture every 0.1 s around the takeover, the giant and the hit (`--times=`), and the way in and out (`--times=-0.1,0.05,1000.1,1000.3`).
3. `install.py --check` passes.
4. The show was compared with the clips in `eggs/_base/ref/` and with the sample: ordinary world, wrong thing, takeover, giant behind a small character, hush, hit, black shape, way out. All of it reads in the still pictures, upright too.
5. A `REPORT.md` in the egg folder names what is good, what is weak and what was not tested.

Then somebody else judges it from real captures in the game. **Nobody approves their own work.** Scores from 1 to 10, everything below 8 goes back, at most three rounds:

| Score | 10 means |
|---|---|
| Silhouette | Egg and every pet are recognised at once as black shapes, none looks like another |
| Timing | Every beat can be read, builds up and lands with its sound |
| Impact | The signature moment makes you say "wow", the giant looks enormous, and the rarer tiers are clearly bigger |
| Originality | Nobody could mistake it for another egg or another game |
| Readability | On a small phone you always know what is happening and what you got |
| Polish | No gap, no clipping, no floating part, no jump, no empty picture, no leftovers |

In the game the integrator also tests every tier, 1 and 8 pets, a skip at every beat, phones upright and sideways, 20 hatches in a row, death and leaving in the middle (`eggs/_base/tests/hatch_client.luau`).

The finished example is `eggs/_base/sample/`: an egg and a pet, and in `show/` two giants, two painted skies and a show in all four tiers.
