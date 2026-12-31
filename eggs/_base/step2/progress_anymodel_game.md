# Progress: any model, game track (31 December)

## CONTRACT for the tools track (binding; ask here before changing it)
**Packs.** `ctx` option `Packs` in this order: `Show<Rarity>`, pack of the best pet (if any), `ShowSecrets` (only when the best pet is secret), egg pack `<Rarity>` (if any), `Fx`, `World`. `ctx:Prop`, `FindDef`, domes and veil models use the first hit.

**MeshDef gets new optional fields** (`HatchTypes`, `HatchModels`), so a def can describe a plain part:
- `Name = "part:Ball" | "part:Block" | "part:Cylinder" | "part:Wedge" | "part:Mesh"`: not in any pack. Ball = ellipsoid that fills `Size`, Cylinder lies along X, Mesh = unknown shape, draw an ellipsoid.
- `Turn` (rotation at rest), `Alpha` (see-through), `Unlit` (Neon): as the avatar has them already.
- `Source: BasePart?`: what the game clones. The recorder ignores it.
- `Kind` is `skin`, `glow`, `glass` or `metal` as always.

**Stand-in egg** = `HatchAdopt.Egg(model: Model) -> ModelDef?` from any Model (offline: `EggModelFactory.BuildEggModel(rarity)`): bottom centre in the origin, front to -Z, fits 3.6 x 3.9 x 3.0, one part `shell` (Joint 0,0,0) that holds everything. No `cap`, no `nose`, no `lid`.

**Cracks and break** = `HatchShell.New(eggDef, world: PackDef?, light: Color3?) -> { Cracks: ModelDef, Shards: ModelDef? }`. `Cracks` has parts `crack1..n` of `part:Block` with Kind `glow` on the surface of the egg. `Shards` is `w_eggshell` of the World pack (parts `shard..`, `core`), sized to the egg and in its colours; nil when the model is missing.
Give both to `HatchContext.new` as `CracksDef` and `ShardsDef`. With `CracksDef` the shards stay hidden until `ctx:Shatter`. A pack egg has no `CracksDef` and works as before.

**Stand-in pet** = `HatchAdopt.Pet(model: Model, maxParts: number?) -> ModelDef?` (offline: `PetVisualBuilder.Build(folder, name, rarity).Model`): bottom centre in the origin, front to -Z, own size. Parts: `body` always; `head`, `eyes`, `earL`, `earR`, `tail`, `wingL`, `wingR`, `armL`, `armR`, `legL`, `legR` when parts with such names exist.
Movement: `HatchPetMotion.For(def) -> PetMotion` (Idle, Reveal, Eyes, EyeSize). The lookup given to `HatchReveal.Compose` returns the pet's own motion from `pets.luau`, or this one for an adopted def.

None of the four modules needs a running game: they work on `@lune/roblox` instances too.

## Log
- contract written
2026-12-31 07:35 main session: print() of a client module is not readable from outside, so world_play must also append its lines to workspace attribute WorldPlay, and take a second argument "tiers" | "breaks" (each about a minute). Done in my scratch copy only; please do it in eggs/_base/tests/world_play.luau.
- HatchAdopt, HatchShell, HatchPetMotion, HatchPartCopy, HatchCast written; Context (CracksDef), Stage, Climb, Puppet (Solid), Director, HatchModels wired. Left: w_eggshell mesh, drop-in files + docs, world_play, offline check, pictures
- w_eggshell in World pack (eggs/_base/world/shell.py); previews of 5 eggs looked at, good. Next: drop-in files (DropInModels.luau), docs, world_play, offline check
