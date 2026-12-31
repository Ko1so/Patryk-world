# WORLD_API: what a show can use

The code is in `src/client/Hatch`; do not edit it, report bugs. Style and rules: `eggs/WORLD_SHOWS.md`. Pets, models and commands: `EGG_GUIDE.md`. **The pattern to copy is `eggs/_base/sample/show/show.luau`**: one function per beat, all times at the top. Look at its pictures in `eggs/_base/sample/show/captures/`. Where they disagree about functions or numbers, this file wins.

## 1. Basics

`show.luau` returns `{ Config, Compose, Reveal? }`. `Compose(ctx)` runs **once**, before the first frame, and writes everything on a timeline. No `Instance.new`, no `task.wait`, no `math.random` (use `ctx.Rng`), no "add a bit each frame": a skip jumps to the end and must land in the same picture.

- **Stage.** Ground under the egg is (0, 0, 0), +Y is up, the viewer looks from -Z. **+X is on the LEFT of the screen.** Models face -Z.
- **Angles** around the egg in degrees: `0` = straight behind it, `90` = left of the screen, `-90` = right, `180` = the viewer. (`at` in a sky recipe of `pack.json` counts the other way: + is right.)
- **Place** = a `Vector3`, a `CFrame`, a puppet, or a function that returns a `CFrame`. It is asked at the moment the effect begins.
- **Times** are seconds from the start of the show. `ctx.T.Pop` (egg opens), `ctx.T.Card` (colour, name, card), `ctx.T.Settle` (at rest).
- A **puppet** is a model on the stage: write `CF`, `Scale`, `Visible`, `Alpha` (0 solid, 1 gone), `Tint` + `TintAmount`, `Pose.<part>`, `PartScale.<part>`, `PartTint.<part>`, `PartAlpha.<part>`, `Hidden.<part>`, `KeepGlow` (tint leaves glow alone), `GlowTint`, `Dim` (0 = stays bright in a hush). `Add` and `AddScale` come on top and are reset every frame: write them in a `Loop`.

**The show does not know which egg it gets.** Egg and pets are made elsewhere and change: today the game builds them out of parts, later they are meshes. So:

- Move, lean, squash, swell, tint and light the **whole** egg (`CF`, `Scale`, `Add`, `AddScale`, `Tint`, `Alpha`). `CrackTo` and `Shatter` work with every egg.
- An egg built out of parts has one part, `shell`. Use `cap`, `nose`, `lid`, `petal1` only when they are there, and give the beat something to do without them. `check.py` fails a show that does not ask:
  `if ctx.Egg.Def.Parts.cap then ctx.Egg.Pose.cap = turn else ctx.Egg.Add = lean end`
- The same for `ctx.Pet`: only `body` is always there, not `head` or `eyes`. Never `ctx:Prop("egg")`, `"shards"` or `"pet:..."`: these models may not exist.
- Eggs are at most 3.6 wide, 3.9 high and 3 deep. For the top of the egg take `ctx.Egg.Def.Size.Y`, not a number.
- `ctx:Prop(name)` looks in the show pack first (`Show<Rarity>`), then in the pack of the pet, the egg pack, `Fx` and `World`.

| | Common | Rare | Legendary | Secret |
|---|---|---|---|---|
| `Settle` | 2.0 to 2.8 | 4.0 to 5.4 | 7.0 to 9.0 | 11 to 14 |
| `Card - Pop` | 0.5 to 0.7 | 0.9 to 1.3 | 1.6 to 2.2 | 2.4 to 3.2 |

`ctx.Tier`, `ctx.TierIndex` (1 to 4), `ctx.TierColor`, `ctx.Palette`, `ctx.Reduced`, `ctx.Quality` (1 to 3), `ctx.Rng`, `ctx.Egg`, `ctx.Pet`, `ctx.Pets`, `ctx.Home`, `ctx.Screen.Aspect`.

## 2. Timeline, camera and the small effects

```lua
ctx:Track(from, to, ease, function(alpha, elapsed) end)   -- a movement; stays at 1 after `to`, also after a skip
ctx:Loop(from, to, function(elapsed, dt) end)             -- every frame in that window
ctx:Late(from, to, function(elapsed) end)                 -- the same, after everything else: things that follow the camera
ctx:State(at, function() end)                             -- a change that must also happen after a skip (show, hide)
ctx:Cue(at, function() end)                               -- a one-off that a skip drops
ctx:Prop(name, cf?)  ctx:Block({ Shape, Size, Color, Material, Alpha, CF })   -- Shape Ball Block Cylinder (along X) Wedge
ctx:PointOf(puppet, part, point?)                         -- CFrame of a point of a part, now
ctx.Cam:Key(at, eye, target, fov?, ease?)                 -- ease "Flow" glides through the key
ctx.Cam:Cut(at, eye, target, fov?)                        -- `fov` is that of a wide screen, see below
ctx:CrackTo(from, to, amount, ease?)                      -- 0.35 hairline, 0.7 cracked, 1 about to burst
ctx:TierHint(at)                                          -- the rarity light: exactly once per show
ctx:Shatter(at, { Power, Up, Life, KeepBody }?)           -- usually at ctx.T.Pop
ctx:Chunks(at, { Model | Block, Count, From, Speed = { a, b }, Life = { a, b }, Up, Gravity, Drag, Scale = { a, b }, Spin, Floor, Colors, Radius })
ctx:Burst(at, "Glow" | "Spark" | "Smoke" | "Fire" | spec, place, count)
ctx:Like(name, changes)                                   -- one of those with other numbers: ctx:Like("Smoke", { Colors = {...} })
local stream = ctx:Stream(spec, cf, rate)                 -- then stream.On = true, stream.CF, stream.Rate in Track or State
ctx:Ring(at, { At, Color, To, From?, Life?, Turn? })
local rays = ctx:Rays({ At, Color, Count, Length, Width })   -- raise rays.Power from 0; rays.Turn
local light = ctx:Light({ CF, Color, Power, Range })      -- at most 2
ctx:Flash(at, color, strength, fade?)                     -- two per show at most; the shared pop from Rare up is one of them, weak and in the tier colour
ctx:Shake(at, power, seconds)                             -- 0.2 a tick, 1 the pop, 2 the biggest hit of a secret
ctx:LookTo(from, to, { Bloom, Tint, Brightness, Contrast, Saturation })
ctx:Sound(at, name, { Volume, Speed, Until, FadeOut }?)   -- names: eggs/_base/step2/sounds.md; list them in Config.Sounds
ctx:SoundHit(at, name, options?)                          -- starts early, so that its loudest moment falls on `at`
```
Eases: `Linear`, `In/Out/InOut` + `Sine Quad Cubic`, `In/Out` + `Quint Expo Back`, `OutElastic`, `OutBounce`, `Spring`, `Pulse`, `Hit`.

**Upright phones have almost no zoom.** The lens is opened there until the same width fits: 34 becomes 82, 45 about 98, 60 about 105, 74 about 107. Above 45 a bigger `fov` changes little at 9:19, so make a giant bigger or smaller by moving the camera, not only with the lens.

**The pop is shared.** `HatchReveal` puts a ball of light, a ring, light on the floor and the character and sparks on the egg at `ctx.T.Pop`. Your show adds the themed part (`Shatter`, `Chunks`, `Pillar`, sound), no second ball and no second flash.

## 3. World

```lua
ctx.World:Start({
	Sky = "Plaza",                  -- the real sky of the game, or the name of a dome
	Ground = Color3 | { Color3 }?,  -- plaza stone when left out
	Far = Color3?,                  -- land up to the horizon; plaza grass when left out
	Glow = Color3?,                 -- the light under the plates; from the palette when left out, never a tier colour
	Actor = true,                   -- false: no character
})
```
Call it first. It lays the floor (56 plates, 60 studs in every direction) and brings the character. Without it a show has the old stage: dome from the first frame, no floor, no character.
Example, the ordinary world: `ctx.World:Start({ Sky = "Plaza" })`

```lua
ctx.World:Sky(from, to, dome, {
	Kind = "Fade" | "Sweep" | "Iris" | "Fall",  -- Fade when left out
	From = "Top" | "Back" | "Horizon",          -- Iris: a bubble from above, a bubble from the horizon at Angle, petals all around
	Angle = 0,                                  -- where Sweep and Back begin
	Light = { ClockTime, SunPower, Ambient },   -- eases along; the light of Config when left out
}?)
ctx.World:Light(from, to, { ClockTime = 14, SunPower = 2.4, Ambient = Color3, Real = 0..1 })   -- Real 1 = light of the game
```
`Fall` drops the old sky, piece by piece; `Sweep` lets the new one rise over the horizon, piece after piece, round the player. `Fall`, `Sweep` and the petals of `Iris` have a bright edge in the light colour of the palette (not at quality 1). Take 0.4 s or more. `"Plaza"` as dome brings the real sky back. The shows of `eggs/SHOWS.md` do not use `Fall` (rule 6 there); it stays for others. Changes must not overlap: begin the next one when the last is done. Reduced motion always fades.
Example: `ctx.World:Sky(1.2, 2, "dome", { Kind = "Iris", From = "Back", Angle = 0, Light = { ClockTime = 18 } })`

```lua
ctx.World:Ground(from, to, {
	At = Place?,                                -- the wave starts here; the egg when left out
	Color = Color3 | { Color3 }?,
	Move = "None" | "Flip" | "Hop" | "Drop",    -- what a plate does when the wave gets there
	Height = 1.2,                               -- of that movement
	Rest = "Flat" | "Broken" | "Float" | "Gone",-- how the floor stays; as it was when left out
	Power = 1,                                  -- how strongly it is broken or floats
	Gap = 0..0.4,                               -- gaps between the plates, light shines through
	Glow = Color3 | "None"?, Far = Color3 | "None"?,
	Keep = 7,                                   -- plates nearer than this to the egg stay flat
})
```
Fields you leave out stay as they were. `Flip` lets the plates stand up towards the viewer, low enough to see over; their underside is never shown. `Gone` drops the floor and hides light and land too, unless you give them a colour; an island around the egg stays, and the plate on which the character ends. When the floor comes back after `Gone`, the plates in front of the egg fade in where they lie, the others rise. Plates between viewer and egg never rise. The first `Glow` of a show is there at once, later ones ease over. Reduced motion only changes colours.
Example: `ctx.World:Ground(1.2, 2, { At = spark, Color = { a, b }, Move = "Flip", Rest = "Broken", Gap = 0.1, Glow = orange })`

```lua
local set = ctx.World:Raise(at, {
	Model = "w_crystals" | { "w_spire", "w_rocks" },
	Count = 8, Ring = { 16, 40 }, Arc = { -110, 110 },   -- how many, nearest and farthest distance, angles
	Places = { CFrame }?,                                -- exact places instead of these three
	Scale = { 1, 1.8 },
	Color = Color3 | { Color3 }?, Amount = 0.85, Glow = Color3?,
	Haze = Color3?,                                      -- far pieces take this colour: use the horizon colour of the sky
	Way = "Grow" | "Rise" | "Fall", Order = "Wave" | "Sweep" | "Chance",
	Spread = 0.6, Seconds = 0.45,                        -- first to last piece, and one piece
	Face = "Chance" | "Egg" | "Viewer", Lean = 0,        -- degrees
	Far = false,                                         -- true: left out on quality 1
})
ctx.World:Sink(at, set, { Way = "Sink" | "Shrink" | "Fly", Seconds = 0.4, Spread = 0.4 }?)
```
Quality 1 gets half of `Count` (never fewer `Places`). `Sink` also works while the set is still coming up. `set.Pieces` are puppets: let them sway in a `ctx:Loop` through `Add`. Pieces that would hide the character at the card are moved aside by the shared part.
Example: `local wood = ctx.World:Raise(1.4, { Model = "w_tree_bare", Count = 12, Color = violet, Haze = pink, Way = "Rise" })`

## 4. Character

```lua
ctx:Act(at, pose, seconds?, ease?)          -- 0.3 s when left out
ctx:ActMove(at, seconds, to, how?)          -- to: CFrame, he looks along its -Z; "Walk" | "Hop" | "Slide" | "Fly"
ctx:ActLook(at, place?, seconds?)           -- head and chest follow; nil = straight ahead. He watches the egg by himself and lets go of what is hidden
```
Poses: `Stand LookUp StepBack Brace CoverEyes Reach RaiseArms Crouch Jump Fall Land Point Cheer Sit`, or your own: `{ RightUpperArm = CFrame.Angles(math.rad(120), 0, 0) }` (R15 names; the other joints rest).
`ctx.Actor` is his puppet (nil when a show has none), `ctx.ActorHome` = (3.1, 0, -2.9) beside the egg; set it **before** `World:Start`. At the pop the shared part throws him to a free place beside the pets, chosen for the shape of the screen, the number of pets and his height, and from the colour on he cheers. `ctx.ActorEnd` (CFrame) overrules that place; `ctx.OwnActor = true` leaves him to you.
Example: `ctx:Act(0.1, "LookUp") ctx:ActLook(0.05, spark) ctx:Act(turn, "StepBack", 0.25)`

He may be in the way: `StepBack` brings him nearer to the lens. Keep the camera at x between 0 and 3.6 when it is 11 or more studs away (from 3.6 on he covers the edge of the egg), and at x of 0 or below for a close-up, or move him first. The way into a pose may overlap an `ActMove`: the newest step decides where he stands. On upright phones a single pet fills the picture and hides most of him at the end; no beat may depend on seeing him there.

## 5. Big effects

```lua
ctx:Bolt(at, from, to, { Color, Width = 0.7, Life = 0.45, Forks = 0? }?)   -- Forks = 0: only the trunk
ctx:Pillar(at, { At = Place, Color, Radius = 1.6, Height = 90, Life = 0.9, Open = 0.12 })     -- colour of the tier when left out
ctx:Swirl(from, to, { Model = "fx_star" | Block = spec, Count = 40, At = Place, Way = "In" | "Out", Radius = { 0.8, 16 },
	Height = { 0.2, 5 }, Turns = 1.4, Colors, Scale = { 0.4, 0.9 } })
local rift = ctx:Rift(at, { At = CFrame, Size = 1, Color, Inside = Color3, Open = 0.35, Until = time?,
	Model = "w_rift" | "w_tear" })                                -- a slit 12 × 5, or a round opening 12 × 9

ctx:SpeedLines(from, to, { Color, Count = 26, Power = 1 }?)      -- while the camera flies; none with reduced motion
ctx:Hush(from, to, { Depth = 0.85, Fade = 0.28, Keep = { puppet }? }?)
```
`Hush`: all but the egg, the pet, bolts, pillars and `Keep` gets dark and calm; at `to` the light is back, so the hit belongs there. 0.4 to 0.7 s. `Keep` ends with the hush.
A bolt is 6 meshes (3 at quality 1). Its light lies on the floor at the height of `to`: aim at the top of a plate. An upright gate is `At = CFrame.new(...) * CFrame.Angles(0, 0, math.pi / 2)`, a big one `Size` 2 to 5; a rift is 5 meshes.
Examples: `ctx:Bolt(3, Vector3.new(-14, 34, 40), Vector3.new(-9, 0, 14))` · `ctx:Pillar(pop, { At = Vector3.new(0, 0, 3) })` · `ctx:Swirl(pop - 1.2, pop - 0.1, { Model = "fx_leaf", At = ctx.Egg })` · `ctx:Rift(4, { At = CFrame.new(0, 7, 9), Until = 5 })` · `ctx:SpeedLines(1.3, 2.1)` · `ctx:Hush(pop - 0.6, pop)`

Pieces of `Chunks` and `Swirl` shrink before they reach the lens. For your own flying things multiply `Scale` by `ctx:LensRoom(position)` (0 to 1).

## 6. Reveal (shared)

Between `Pop` and `Card`, from Rare up: the best pet arrives as a black shape with a bright rim, the odds climb to the true number, two eyes open, then colour, name and card. Common shows the pet at once. A pet without a rolled chance has no counter. The counter starts when the shape can be seen, so a slow `Arrival` (`Float`) shortens the climb. You choose:

| Field | Meaning |
|---|---|
| `ctx.Home` | CFrame where the pet lands |
| `ctx.Arrival` | `Jump` (default) `Drop` `Rise` `Slide` `Float` `Grow`; `ctx.ArrivalFrom` = start of Drop, Slide, Float, relative to Home |
| `ctx.RevealDim` | 0 to 1, how dark the world gets behind the shape; 0.55 |
| `ctx.RevealFx` | `"Full"` `"Light"` `"None"`: shared ring, sparks and light shafts |
| `ctx.OwnCamera = true` | you move the camera from `Pop` to `Settle` |

Example: `ctx.Arrival = "Drop" ctx.RevealDim = 0.7`. Never write numbers, odds or captions about luck yourself.
In `pets.luau`, `Reveal` and `Stage` begin at the colour, not at the pop. The eyes are found by the part `eyes`; a pet without one gives `Eyes = { Vector3, Vector3 }` (model space) and `EyeSize`.

## 7. Way in and out: `Config.Veil`

```lua
Veil = { Style = "Glass", Colors = { top, middle, bottom }?, Line = Color3? }        -- a pane that closes and shatters
Veil = { Style = "Pieces", Model = "fx_feather", Colors = {...}?, Count = 80 }       -- 40 to 90 pieces of any fx_ model, a third of that at quality 1
```
Colours come from the palette when left out and are never drawn brighter than two thirds. The first 0.3 s of a show lie behind the opening pieces.

## 8. Models of the kit

`w_` models stand on height 0 unless noted. Size in studs (wide, tall); parts in brackets.

- Land: `w_crystals` 9 × 8, `w_spire` 8 × 14, `w_rocks` 8 × 4, `w_grass` 2 × 2, `w_column` 7 × 10, `w_arch` 11 × 10, `w_gear` 12 × 12, `w_tree_bare` 9 × 10: made for a tint. `w_tree_round` 8 × 10, `w_tree_pine` 6 × 11, `w_palm` 8 × 11, `w_wave` 19 × 8 [water foam], `w_volcano` 18 × 10 [rock lava], `w_tower` 7 × 21 [wall windows], `w_cloudbank` 20 × 9: best without a tint or with `PartTint`. `w_island` 14 × 10, grass at height 0, rock below.
- Of the big effects, use them through `ctx:Rift` and `ctx:Bolt`: `w_rift`, `w_tear` 12 × 9 [rim inside heart edgeT edgeB], `w_lightning` 10 high, foot at the origin [core glow forks haze], `w_strike` 11 wide, lies flat [pool veins].
- Sky, pivot in the middle: `w_moon` 12, `w_planet` 18 [ball ring], `w_galaxy` 18, lies flat [armA armB armC core], `w_hole` 20 [discA discB discC ring ball]. Turn the discs and arms around Y at different speeds.
- Giants: `w_eye` 13, pivot in the middle [ball iris pupil shine lidT lidB]; turn `ball` to look around, shut with pitch `lidT` -48 and `lidB` +38 degrees, slit with `PartScale.pupil` = (0.35, 1.25, 1). `w_hand` (left, thumb on screen-left) and `w_hand_r` 8 × 11 [palm, thumb/index/middle/ring/little + A, B]; fist: fingers A pitch -72, B -85. `w_tentacle` 3 × 17 [seg1 foot .. seg8 tip].
- Small, about 1 stud: `fx_` + star star4 heart spark drop disc coin bolt leaf petal snow note bubble gem shard ice cloud feather gear confetti gumdrop flame crystal beam cube crown rock question glass slab splash comet paper sprinkle. `fx_splash` is heavy: a few, not dozens.

Skies: `"domes": { "dome": { "style": "clouds", "stops": [[-1, "#2a1d5c"], [0, "#ff9f6e"], [1, "#1c1450"]], "detail": "#ffd9b0" }, "dome_night": {...} }` in `pack.json`. Styles: clear clouds storm nebula rays aurora embers waves grid; all settings at the top of `tools/sky.py`.

**Limits in view** (quality 3 / quality 1): triangles 120,000 / 45,000, meshes 150 / 110, flying pieces 90 / 35. Pet, character, shards and floor alone take about 65. An egg and a pet that the game builds out of parts count as 27 meshes together, like finished ones. The sample show reaches 49,000 / 33,000 triangles and 130 / 107 meshes. Going over is a warning: put big sets behind `Far = true` and let `Sink` clear them. Every `Block` counts as a mesh, `SpeedLines` alone are 26.

**Own giants** are props of your show folder, listed under `giants` in `pack.json` (9,000 triangles, 14 meshes). Build them about 10 studs high and scale them up in the show. Examples: `prop_great_comet.sculta` and `prop_sky_fox.sculta` in the sample.

### How the sample gets its size

- **Far and big, not near and big.** The fox is 13 times its model, 128 studs behind the egg. Keep giants between 60 and 330 studs away; the sky begins at 370 (`ctx.SkyRadius` is 440, its clouds lie up to 14 % nearer).
- **Camera low** (height 1.4 to 1.7, never under 1.3), 16 to 18 studs back, `fov` 60 to 74, target 6 to 13 studs high. The character stands at about (2.7, 0, -5), between the camera and the egg.
- **Something that comes closer** needs a distance that shrinks by the same share each moment: `380 * math.exp(-2.4 * share)`. With an even speed it does nothing for long and then jumps.
- **First a shape, then a creature.** `PartTint` nearly black makes a giant a hole in the stars; `Hidden` keeps its lines and eyes back until their beat; then ease `PartTint` to its colour.
- **Room for the hit.** Move the character aside (`ActMove`, 0.5 s) before the camera goes in for the hush, or he stands in the lens.
- **One colour for each world.** Stone and blue sky, then violet and mint, then black and pink. The set avoids the tier colours blue (70, 190, 255), gold (255, 196, 44) and pink (255, 78, 214) until the rarity light has been seen.
- **Tell the same thing twice as large.** The falling star, the comet that flies by and the comet overhead are one idea in three sizes.

## 9. Preview

`python eggs/_base/tools/preview.py CloudEgg/show --tier Legendary`. Add `--aspect 9:19`, `--reduced`, `--count 8`, `--quality 1`. With reduced motion the camera stands on the first key inside a hush, giants turn pale while they cross the picture fast, and the pop is softer. The way in is at negative times, the way out from 1000 s on: `--times=-0.25,-0.1,0,1000.05,1000.15,1000.3`. `--finished` plays it with the finished models of the egg, when there are any. Then `check.py CloudEgg/show`.

## 10. A complete legendary show (skeleton)

The shortest show with all beats. The sample shows how far each of them can go.

It runs as it stands with two domes, `dome` and `dome_night`. Keep the order of the beats, replace every idea with those of your brief.

```lua
--!strict
-- Skeleton: a falling light turns the plaza into a dusk land, and the moon comes up to look at the egg.
local HatchContext = require(script.Parent.Parent:WaitForChild("HatchContext"))
local HatchReveal = require(script.Parent.Parent:WaitForChild("HatchReveal"))

type Context = HatchContext.Context

local rgb = Color3.fromRGB
local PALETTE = {
	Cover = rgb(96, 72, 190),
	Main = rgb(106, 92, 230),
	Accent = rgb(255, 172, 92),
	Light = rgb(255, 240, 214),
	Dark = rgb(38, 26, 92),
}
local DUSK = { rgb(150, 108, 190), rgb(128, 92, 176), rgb(174, 126, 204) }
local NIGHT = { rgb(52, 92, 150), rgb(40, 76, 134), rgb(66, 112, 170) }

local function Compose(ctx: Context)
	local pop, tier = ctx.T.Pop, ctx.TierIndex

	-- 1 Ordinary: our plaza, the character looks at the egg
	ctx.World:Start({ Sky = "Plaza" })
	ctx.Cam:Key(0, Vector3.new(1.4, 3.1, -13), Vector3.new(0.6, 2.2, 0), 46)

	-- 2 The wrong thing: a small light falls beside the egg
	local turn = 0.55
	local spark = ctx:Block({
		Shape = "Ball",
		Size = Vector3.one * 0.4,
		Color = PALETTE.Accent,
		Material = "Neon",
	})
	ctx:Track(0.05, turn, "InQuad", function(alpha)
		spark.CF = CFrame.new(-1.6 * alpha, 7 - 6.6 * alpha, -0.4)
	end)
	ctx:State(turn, function()
		spark.Visible = false
	end)
	ctx:Act(0.12, "LookUp")
	ctx:ActLook(0.05, spark)
	ctx:Sound(0.05, "FallingTone", { Volume = 0.5 })

	-- 3 Takeover: sky, light, floor and land in one wave from the place it hit
	local hit = Vector3.new(-1.6, 0.3, -0.4)
	local done = turn + 0.6
	ctx.World:Sky(turn, done, "dome", {
		Kind = "Sweep",
		Light = { ClockTime = 17, SunPower = 2, Ambient = rgb(150, 110, 170) },
	})
	ctx.World:Ground(turn, done, {
		At = hit,
		Color = DUSK,
		Move = "Flip",
		Rest = "Broken",
		Gap = 0.1,
		Glow = PALETTE.Accent,
		Far = rgb(108, 70, 150),
	})
	local land = ctx.World:Raise(turn + 0.15, {
		Model = { "w_spire", "w_rocks" },
		Count = 12,
		Ring = { 18, 42 },
		Color = { rgb(120, 80, 210), rgb(170, 96, 214) },
		Haze = rgb(224, 110, 150),
		Way = "Rise",
	})
	ctx:Ring(turn, { At = hit, Color = PALETTE.Accent, To = 9 })
	ctx:Shake(turn, 0.5, 0.4)
	ctx:SoundHit(turn, "GroundCrack")
	ctx:Act(turn + 0.05, "StepBack", 0.25)
	ctx:ActLook(turn + 0.05, ctx.Egg)

	-- 5 Rarity light: the same moment in every tier. A common egg opens right after it
	ctx:TierHint(turn + 0.4)

	if tier == 1 then
		ctx:CrackTo(turn + 0.3, pop, 1, "InQuad")
		ctx.Cam:Key(pop, Vector3.new(0.9, 2.5, -11.5), Vector3.new(0.2, 2, 0), 42)
	else
		-- "It is not over yet": the camera flies back and shows how big this is
		ctx:CrackTo(turn + 0.7, turn + 0.9, 0.35)
		ctx.Cam:Key(turn + 0.2, Vector3.new(1.8, 2.8, -11.4), Vector3.new(0.4, 2.2, 0), 46)
		ctx.Cam:Key(
			turn + 1.1,
			Vector3.new(2.6, 1.8, -15),
			Vector3.new(0.3, 4.5, 0),
			58,
			"InOutSine"
		)
		ctx:SpeedLines(turn + 0.3, turn + 1.1)
	end

	-- 4 The giant: only from Legendary up, a rarer show goes on where the others stop
	if tier >= 3 then
		local rise = turn + 1.2
		local moon = ctx:Prop("w_moon", CFrame.new(0, -70, 160))
		moon.Scale = Vector3.one * 10
		ctx:Track(rise, rise + 1.3, "OutCubic", function(alpha)
			moon.CF = CFrame.new(0, -70 + 122 * alpha, 160) * CFrame.Angles(0, 0.5 * alpha, 0)
		end)
		ctx.Cam:Key(rise + 1.2, Vector3.new(2.4, 1.2, -16), Vector3.new(0, 7.5, 0), 62, "InOutSine")
		ctx:Act(rise + 0.3, "Brace")
		ctx:ActLook(rise + 0.2, moon)
		ctx:Sound(rise, "GiantMoan")
		ctx:Bolt(
			rise + 1.4,
			Vector3.new(-14, 34, 40),
			Vector3.new(-10, 0, 16),
			{ Color = PALETTE.Light }
		)
		ctx:SoundHit(rise + 1.4, "LightningNear")
		if tier >= 4 then
			-- Secret: the world breaks once more
			local second = pop * 0.6
			ctx.World:Sink(second - 0.3, land, { Way = "Fly" })
			ctx.World:Sky(
				second,
				second + 0.9,
				"dome_night",
				{ Kind = "Fall", Light = { ClockTime = 14 } }
			)
			ctx.World:Ground(
				second,
				second + 0.9,
				{ Color = NIGHT, Rest = "Gone", Glow = rgb(120, 230, 255) }
			)
			ctx:Act(second, "RaiseArms", 0.4)
			ctx:SoundHit(second, "SkyTear")
		end
	end

	-- 6 Hush, then the hit
	if tier > 1 then
		ctx:Swirl(pop - 1.3, pop - 0.4, {
			At = ctx.Egg,
			Colors = { PALETTE.Accent, PALETTE.Light },
		})
		ctx.Cam:Key(pop - 0.55, Vector3.new(0, 2, -9), Vector3.new(0, 1.9, 0), 44, "InOutSine")
		ctx.Cam:Key(pop, Vector3.new(-0.2, 1.9, -8.2), Vector3.new(0, 1.9, 0), 42)
		ctx:Hush(pop - 0.6, pop)
		ctx:CrackTo(pop - 0.6, pop, 1, "InQuad")
		ctx:Act(pop - 0.55, "CoverEyes")
		ctx:Pillar(pop, { At = Vector3.new(0, 0, 3), Life = 0.7 })
		ctx:SoundHit(pop, "BigHit")
	end
	ctx:Shatter(pop)
	ctx:Chunks(pop, {
		Model = "fx_star",
		Count = 8 + 8 * tier,
		From = ctx.Egg,
		Speed = { 7, 13 },
		Up = 0.5,
		Life = { 0.8, 1.3 },
		Scale = { 0.4, 0.8 },
		Floor = 0.2,
		Colors = { PALETTE.Accent, PALETTE.Light },
	})

	-- 7 and 8 are shared: black shape, climbing odds, eyes, colour, card, the character cheers
	ctx.RevealDim = 0.6
end

local Show: HatchReveal.Show = {
	Config = {
		Title = "Skeleton",
		Palette = PALETTE,
		CoreColor = rgb(255, 214, 120),
		Timing = {
			Common = { Pop = 1.5, Card = 2.1, Settle = 2.6 },
			Rare = { Pop = 3.2, Card = 4.3, Settle = 5 },
			Legendary = { Pop = 5.6, Card = 7.5, Settle = 8.4 },
			Secret = { Pop = 8.8, Card = 11.6, Settle = 12.6 },
		},
		-- 9 Way out
		Veil = { Style = "Glass", Line = PALETTE.Light },
		Sounds = { "FallingTone", "GroundCrack", "GiantMoan", "LightningNear", "SkyTear", "BigHit" },
	},
	Compose = Compose,
}

return Show
```
