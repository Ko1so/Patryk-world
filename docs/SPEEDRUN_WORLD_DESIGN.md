# SPEEDRUN_WORLD_DESIGN.md — Speed Run 4 Level Architecture & Biome Standard (Patrik World)

> **Source of Truth for All Worlds, Courses, Biomes & Map Builders**  
> **Studio:** Rewol Studio — *Patrik World* (Roblox)  
> **Canonical Visual Reference:** Studied directly from *ROBLOX Speed Run 4 All Levels 0–45* (`youtube.com/watch?v=CENgZw-JQzM`, Levels 1 Grassy Hills, 2 Western Desert, 8 Poison Factory, 13 Forest Kingdom, 14 Black Void, 22 Cyber Overdrive).  
> **MANDATORY RULE:** Never build generic floating-micro-pad obbies, narrow 18-stud curved ribbons with sawtooth notches, mid-stage checkpoints, or neon borders on nature terrain. Every stage in *Patrik World* MUST follow the **Expansive Speed Run 4 Macro-World Standard** below.

---

## 1. Visual Study Findings from Reference Video (`CENgZw-JQzM`)
Analyzing 54+ frames across Levels 0–45 revealed **five decisive traits** that separate real *Speed Run 4* maps from narrow obby tracks:
1. **Huge, Expansive Platform Scale (38–68+ Studs Wide):** Platforms are massive meadows, wide mesas, sweeping plazas, and giant concrete slabs — 8× to 14× wider than the Roblox character. Even "narrow" tension beams are crisp `10–12`-stud contrast bridges sandwiched between `48–56`-stud wide landings.
2. **Enclosed Monumental World Bowls (Never Floating in Empty Space):** Every biome is framed on BOTH sides by towering environmental walls and layered cliffs — terraced green hills & alpine peaks (Grassy Hills), towering sandstone canyon cliffs & pyramids (Western Desert), colossal grey concrete factory walls with glowing green acid waterfalls pouring from above (Poison Factory), and towering pitch-black wireframe city monoliths with glowing floating diamonds (Black Void).
3. **Zero Mid-Stage Checkpoints (Pure Start-to-Finish Flow):** Stages run non-stop from a huge wide **Start Plaza** (solid yellow Start Strip) straight to the classic **Finish Archway** (~25–35 seconds, ~850–1,050 studs). Falling into the hazard floor immediately zips you cleanly back to the Start Line — keeping runs thrilling, fast, and uncluttered.
4. **Zero Sawtooth Curve Seams:** Real Speed Run 4 avoids jagged rotated-rectangle ribbons. Directional changes use **massive wide corner plazas (`52×52`)**, **flush stepped L/S switchbacks**, **diagonal landings onto huge angled plateaus**, and **triple-lane parallel peninsula valleys** where players choose Left / Center / Right at full speed.
5. **On-Terrain Slalom & Wide-to-Narrow Pacing:** Wide terrains feature clean readable obstacles right on the surface — scattered blocky trees on grassy hills, cacti on desert dunes, concrete blocks/pipes in the acid factory, and wireframe gates in the dark void — alternating wide open speed meadows with narrow high-tension beams and giant momentum ramps.

---

## 2. Core Speed Run 4 Level Design Pillars (Non-Negotiable)

### Pillar 1 — Expansive Macro Geometry & Zero Checkpoints
- **No Checkpoints:** Do NOT spawn `Checkpoint` pads mid-stage. Falling into `StageHazardFloor` / `KillBrick` respawns the player immediately at the stage's `Spawn` Start Plaza and resets the run timer cleanly.
- **Massive Widths:** Start/Finish Plazas are **`56×44` studs**; main meadows, ramps, switchbacks, and slalom plateaus are **`40–58` studs wide**; branching peninsulas are **3 parallel `16`-stud wide fingers**; high-tension contrast beams are **`10–12` studs wide**.
- **Full-Length Stages:** Target **~850–1,050 studs** per stage (~24–32 seconds at `34–42` WalkSpeed) so every biome feels like a real adventure rather than a 6-second hallway.
- **Flush Wedge Math (Zero Toe-Snag):** Every `WedgePart` ramp aligns strictly flush with entry & exit surfaces (`0.0`-stud lip, zero Z-fighting).
- **Mathematical Jump Fairness:** Every jump gap stays at **≤ 58 %** of theoretical flat jump reach (`airTime = 2 * sqrt(2 * JumpHeight / Gravity)`, `maxReach = WalkSpeed * airTime`) so standard players clear every jump smoothly at full momentum.

### Pillar 2 — Grounded Monumental Scale & Valley Framing
- Platforms are NEVER thin floating coasters. Every meadow, ramp, mesa, peninsula, and plaza features an overhanging top crust + **2-stratum deep grounded cliffs** extending cleanly below the continuous **Hazard Floor** (`bottomY = hazardY - 8`).
- Both flanks of every stage are enclosed by **monumental biome canyon/factory/void walls** (`CanCollide = false`, `CanQuery = false`) so the horizon looks deep, layered, and completely alive.

### Pillar 3 — Strict Biome Containment (2,200+ Stud Separation) & Zero Neon Clutter
- Every World is strictly isolated (`2,200+` studs apart in `BiomeConfig.luau`) with zero neighbor-biome bleed:
  1. **`GrassyKapustochkaHills` (`World1`, `WalkSpeed = 34`, `Water`):** Expansive lush `Grass` hills & triple peninsula valleys over deep earthen cliffs, towering terraced valley walls, alpine peaks, stylized trees on the wide meadows, bright blue sky & water sea.
  2. **`SlavicDesertCanyon` (`World2`, `WalkSpeed = 36`, `Water`):** Expansive `Sand` & `Sandstone` mesas, wide sand ramps, slalom cacti ON the desert runways, towering canyon walls enclosing the turquoise oasis river, stepped desert pyramids on the horizon.
  3. **`CabbageAcidFactory` (`World3`, `WalkSpeed = 38`, `Acid`):** Enclosed inside colossal grey `Concrete` & `Metal` factory walls; wide concrete slabs narrowing into steel beams over a glowing neon-green bubbling `Acid` floor with tall vertical glowing acid waterfalls pouring from ceiling pipes.
  4. **`PatrikDarkVoid` (`World4`, `WalkSpeed = 42`, `Void`):** Pitch-black cosmic sky & abyss; huge matte-black `SmoothPlastic` slabs and ramps with razor-sharp white/cyan `SelectionBox` outlines, towering wireframe city monoliths, and glowing white floating diamond crystals.
- **Zero Neon Clutter Rule:** NEVER put neon trim borders on grass, sand, dirt, or concrete terrain. Reserve `Neon` strictly for intentional cyber/void highlights, glowing acid, speed/bounce pads, portals, and Kapustochka collectibles.

### Pillar 4 — Clear Sightlines, Landmarks & Parabolic Kapustochka Guides
- **Start Plaza:** Wide `56×44` safe grounded deck with a bold **solid yellow Start Strip**, Lobby return portal, standing Patrik at `PatrikAnchor`, and a dramatic panoramic view down the first giant ramp/valley.
- **Finish Landmark:** Wide `56×44` Finish Plateau crowned by an unmistakable **Stone/Biome Finish Archway** (`StageFinishPortal` + `BossTrigger`) visible from hundreds of studs away, connecting seamlessly into the grounded Boss Track.
- **Parabolic Kapustochka Lines:** Place collectible **Kapustochka** cabbages along optimal speed-running lines (smooth jump arcs over gaps, ramp crests, and the riskier lane of triple peninsulas).

---

## 3. Hybrid Studio-First Workflow (`ServerStorage/Worlds/`)
`SpeedRunMapBuilder.luau` checks `ServerStorage/Worlds/<WorldId>` first before generating, so any handcrafted Studio override is respected automatically, while the built-in generator produces full, finished, playable Speed Run 4 worlds out of the box with zero manual Studio work required.
