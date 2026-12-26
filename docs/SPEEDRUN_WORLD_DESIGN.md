# SPEEDRUN_WORLD_DESIGN.md — Speed Run 4 Level Architecture & Biome Standard (Patrik World)

> **Source of Truth for All Worlds, Courses, Biomes & Map Builders**  
> **Studio:** Rewol Studio — *Patrik World* (Roblox)  
> **MANDATORY RULE:** Never build generic floating-micro-pad "AI obby slop" (thin floating squares in a straight line, yellow neon borders on nature terrain, flat grey voids, or copy-pasted tiny voxel islands). Every stage in *Patrik World* MUST follow the **Speed Run 4 Macro-World Standard** below.

---

## 1. Root-Cause Audit of the Old Map Generation (Why We Pivoted)
Inspecting the legacy world pipeline revealed four specific causes of the blocky "AI obby" look:
1. **`WorldVisualPolishService.luau` (`polishPlatformDecks`)**: Automatically wrapped every horizontal platform across Worlds 1–3 with glowing neon-yellow/green `TrimL`/`TrimR` edge bars, forced `Cobblestone` material onto decks, and spawned 16+ copy-pasted 4-box floating voxel islands around Lobby and World 1.
2. **Thin Floating Micro-Pads in a Straight Line**: Legacy parkour builders placed `2.5`-stud-thick `10×10` platforms straight along `+Z` with zero terrain depth, zero `WedgePart` slopes, and zero sweeping turns.
3. **Flat Translucent Hazard Sheets**: `WorldVisualPolishService` converted `KillBrick` planes into `0.82`-transparency `ForceField` rectangles instead of rich biome-themed Water, Acid, Lava, or Abyssal Void floors.
4. **Single Static Lighting Preset**: `LightingPresetService` applied one daylight preset globally instead of per-biome `Lighting` + `Atmosphere` + `ColorCorrection` transitions.

---

## 2. Core Speed Run 4 Level Design Pillars (Non-Negotiable)

### Pillar 1 — Momentum-First Geometry
- Courses are built for **continuous high-speed running** (`WalkSpeed` **32–42**), NOT stop-and-go precision hopping.
- Use **wide runways (14–28 studs wide)**, sweeping curved turns (`±22°`–`±35°`), flush uphill/downhill **`WedgePart` ramps**, alternating wide-to-narrow **Split Beams** (risk/reward lanes), and exhilarating **long momentum jumps**.
- **Mathematical Jump Fairness:** Every jump gap is computed directly from the biome's `WalkSpeed` and `JumpHeight` (`airTime = 2 * sqrt(2 * JumpHeight / Gravity)`, `maxHorizontalReach = WalkSpeed * airTime`). Standard gaps stay at **≤ 58 %** of base reach (speed-boosted gaps at **≤ 65 %** of boosted reach) so no jump ever requires frame-perfect input.
- **Flush Wedge Math (Zero Toe-Snag):** Every `WedgePart` ramp aligns strictly flush with both the lower entry deck and upper crest deck (`0.0`-stud lip, zero Z-fighting).

### Pillar 2 — Grounded Monumental Scale (Zero Floating Micro-Pads)
- Platforms are NEVER thin `2`-stud floating coasters.
- Every terrain block, mesa, ramp, cliff island, and finish terrace extends **deep downward** into the biome's continuous **Hazard Floor** (`bottomY = hazardFloorY - 6`), creating genuine 3D verticality, monumental cliffs, and grounded architectural weight.
- Keep part counts lean for `StreamingEnabled` & mobile performance: use large grounded `Part` / `WedgePart` volumes rather than hundreds of tiny voxels. Anchor all geometry (`Anchored = true`) and set decorative background props to `CanCollide = false`, `CanQuery = false`.

### Pillar 3 — Strict Biome Containment & Zero Neon Clutter
- Every World/Stage has a **strictly contained biome identity** defined in `src/shared/Config/BiomeConfig.luau`:
  1. **`GrassyKapustochkaHills` (`World1`):** Lush `Grass` tops over deep brown `Ground` cliffs, bright blue sky, turquoise `Water` hazard floor, stylized rolling trees, wide sweeping hills, standing Patrik at the Start Zone.
  2. **`SlavicDesertCanyon` (`World2`):** Warm `Sand` & `Sandstone` canyon mesas, angled desert ramps, canyon pillars rising from shimmering oasis `Water`, stylized cacti, warm golden sun.
  3. **`CabbageAcidFactory` (`World3`):** Industrial `Concrete` & `Metal` catwalks, steel ramps, glowing neon-green `Acid` floor with glowing acid waterfalls & pipes, misty toxic atmosphere.
  4. **`PatrikDarkVoid` (`World4`):** Pitch-black cosmic sky, matte dark `SmoothPlastic` monoliths with crisp high-contrast white/cyan `SelectionBox` / edge outlines, floating geometric monoliths, intense *PATRICK FUNK* energy.
- **Zero Neon Clutter Rule:** NEVER slap neon-yellow borders onto grass, sand, dirt, or stone platforms. Reserve `Enum.Material.Neon` strictly for intentional cyber/void outlines, acid/lava hazards, speed/bounce pads, portals, and Kapustochka glow.
- **Smooth Biome Lighting:** `BiomeLightingController` smoothly tweens `Lighting`, `Atmosphere`, `BloomEffect`, `ColorCorrectionEffect`, and `Sky` whenever a player enters a new biome — zero popping or flickering.

### Pillar 4 — Clear Sightlines, Landmarks & Parabolic Sight-Guides
- **Start Zone:** Every stage begins on a wide, safe grounded deck (`30×28` studs) featuring a crisp **yellow start strip**, Lobby return portal, Patrik hub anchor (`PatrikAnchor`), and an unobstructed view of the first sweeping ramp.
- **Finish Landmark:** Every stage culminates in a wide Finish Island crowned by an unmistakable monumental **Finish Archway Portal** (`StageFinishPortal` + `BossTrigger`) that validates stage completion and unlocks progression.
- **Parabolic Kapustochka Lines:** Place collectible **Kapustochka** cabbages along optimal speed-running trajectories — smooth parabolic arcs over momentum gaps and along ramp crests — so players intuitively read where to run and jump at `40` WalkSpeed without stopping.

---

## 3. Hybrid Studio-First Workflow (`ServerStorage/Worlds/`)
`SpeedRunMapBuilder.luau` strictly protects handcrafted Studio work:
1. On server startup, for each World (`World1`–`World4`), `SpeedRunMapBuilder` FIRST checks **`ServerStorage/Worlds/<WorldId>`** (or `<BiomeId>`).
2. **If a handcrafted map exists in `ServerStorage/Worlds/`**, it clones that map directly into `Workspace/Worlds/<WorldId>` and **NEVER overwrites or alters it**.
3. **If no handcrafted map exists yet**, `SpeedRunMapBuilder` generates a clean, grounded Speed Run 4 macro blockout using our parametric segment engine (`StartPlatform`, `WideRamp`, `MomentumGap`, `CurveSection`, `SplitBeam`, `FinishIsland`, `HazardFloor`).

### 3-Person Team Sculpting Checklist (Turning a Blockout into a Handcrafted Map)
1. Start Play Solo or Run Server in Roblox Studio so `SpeedRunMapBuilder` generates `Workspace/Worlds/<WorldId>`.
2. Copy the generated `<WorldId>` folder/model from `Workspace/Worlds/` while running, stop Play, and paste it into **`ServerStorage/Worlds/<WorldId>`**.
3. Sculpt custom props, meshes (`assets/models/*.glb`), trees, rocks, and landmarks on top of the blockout in Studio — keeping required tags intact (`StageHazardFloor`, `StageFinishPortal`, `Checkpoint`, `Kapustochka`, `BossTrigger`, `Spawn`).
4. Save the place (or export `WorldX.rbxm`). On the next run, `SpeedRunMapBuilder` detects `ServerStorage/Worlds/<WorldId>` automatically and loads your handcrafted version!
