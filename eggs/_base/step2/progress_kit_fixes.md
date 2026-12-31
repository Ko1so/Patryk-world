# Progress: repairs in the world kit and tools (31 December, after review_world.md)
- started: read everything. Order: rift, tools, pet eyes, comet, bolt models
- DONE: install.py --check read-only, look.py shows egg_shards, new line `#@fade` (build.py, bl_finish.py), sample comet (5 meshes, 7,076 tris) and pet eyes (1,166 tris), looked at
- (the next step, rift and lightning, is done too, see below)
- DONE: w_rift (inside painted grey, own colour purple, new part `heart` = white stars), new w_tear, w_lightning, w_strike (storm.py), packed, pictures rift.png, storm.png, glow.png looked at

## For the engine agent (HatchEffects.luau and WORLD_API.md are not my files, so this is not done)
1. **Rift**: `Inside` now works without a change in the code. Wanted: `Model: string?` in RiftSpec (`ctx:Prop(spec.Model or "w_rift", spec.At)`).
   `w_tear` has the same parts and is a round opening, 12 x 8.8 (hole 10 x 6.2). Upright gate: `At = CFrame.new(...) * CFrame.Angles(0, 0, math.pi / 2)`.
   Big: `Size` 2 to 5. Real size of w_rift: 12.2 x 4.9 with cracks and flaps, the opening 10 x 2.7 (the comment in RiftSpec says 2.4 wide).
   One rift is 5 meshes, 2,250 triangles.
2. **Bolt**: today 15 pieces x 2 = 30 meshes at quality 3 (9 + 2 forks x 3), 9 at quality 1. This replacement was played in a
   throw-away show in the real engine (quality 3 and 1, straight, leaning and lying bolt; pictures looked at): 6 meshes, 1,512 triangles;
   at quality 1 it is 3. The light on the floor lies at the height of `to`; on broken or floating plates it is partly covered, so aim at
   the top of a plate. `Jag` has no effect any more. For light in the sky a show may add `ctx.World:Light` for 0.4 s, not a flash.

```luau
-- One stretched model instead of 30 blocks: 4 meshes, 6 with the light on the floor (2 and 3 at quality 1)
function HatchEffects.Bolt(ctx: any, at: number, from: Place, to: Place, spec: BoltSpec?)
	local given: BoltSpec = spec or {}
	local color = given.Color or Color3.fromRGB(190, 222, 255)
	-- The trunk of the model is about 0.4 thick
	local width = (given.Width or 0.7) / 0.4
	local life = math.max(given.Life or 0.45, 0.3)
	local bolt: Puppet = ctx:Prop("w_lightning")
	local light: Puppet = ctx:Prop("w_strike")
	local isWeak = ctx.Quality <= 1
	for _, puppet in { bolt, light } do
		puppet.Visible = false
		puppet.Dim = 0
	end
	bolt.PartTint.glow, bolt.PartTint.haze, light.PartTint.pool = color, color, color
	bolt.PartAlpha.glow, bolt.PartAlpha.haze, light.PartAlpha.pool = 0.55, 0.55, 0.5
	bolt.Hidden.glow, bolt.Hidden.haze, light.Hidden.veins = isWeak, isWeak, isWeak
	bolt.Hidden.forks = given.Forks == 0
	if isWeak then
		-- No coloured rim there, so the bolt itself takes the colour
		bolt.PartTint.core, bolt.PartTint.forks = color:Lerp(WHITE, 0.35), color:Lerp(WHITE, 0.35)
	end
	-- Every bolt looks a little different
	local turned = CFrame.Angles(0, ctx.Rng:NextNumber(-0.5, 0.5) + ctx.Rng:NextInteger(0, 1) * math.pi, 0)
	local length, isDown = 1, false
	ctx:State(at, function()
		local a, b = ctx.PlaceOf(from).Position, ctx.PlaceOf(to).Position
		local up = a - b
		length = up.Magnitude
		-- Only a bolt that comes down on the floor leaves light there
		isDown = b.Y < 1.5 and up.Y > length * 0.5
		local turn = if length < 0.01 or up.Unit.Y > 0.999
			then CFrame.identity
			else CFrame.fromAxisAngle(Vector3.yAxis:Cross(up).Unit, math.acos(math.clamp(up.Unit.Y, -1, 1)))
		bolt.CF = CFrame.new(b) * turn * turned
		light.CF = CFrame.new(b.X, math.max(b.Y, 0) + 0.12, b.Z) * turned
	end)
	ctx:Track(at, at + life, "Linear", function(alpha: number)
		-- Holds for the first half, at least 0.15 s, then gets thin and clear
		local hold = math.max(0.5, 0.15 / life)
		local gone = math.max(0, (alpha - hold) / (1 - hold))
		local isOn = alpha < 1 and not ctx.IsSeeking
		local thick = width * (1 - 0.6 * gone)
		bolt.Visible = isOn
		light.Visible = isOn and isDown
		bolt.Scale = Vector3.new(thick, length / 10, thick)
		light.Scale = Vector3.one * width * (0.8 + 0.3 * alpha)
		bolt.Alpha, light.Alpha = gone, gone
	end)
end
```

## For the docs (WORLD_API.md, tools/README.md)
- Kit: `w_tear` 12 x 9 [rim inside heart edgeT edgeB], `w_lightning` 10 high, foot at the origin [core glow forks haze], stretch Y alone;
  `w_strike` 11 wide, lies flat [pool veins], both with `PartAlpha` about 0.5 on glow, haze and pool
- `#@fade <slot> <#front> ... <#back>` (2 to 6 colours): gradient from front to back; works on glow slots, also `#@shade` does now
- look.py without names also shows egg_shards; install.py --check formats and copies nothing

## State: all done except the engine and doc lines above
- Touched outside the listed files: eggs/_base/sample/{prop_great_comet,pet_comet_fennec}.sculta with their builds and pictures (the review names them)
- check.py sample: 0 failures, 2 warnings, both appeared with the engine repair: "inside the box around dome_glow" at 0.87 s, 111 meshes of 110 at the pop (6.07 s, quality 1)
- The World and Sample packs changed: hatch_world.glb and hatch_sample.glb must be imported into the place again. Nothing was seen in Roblox
