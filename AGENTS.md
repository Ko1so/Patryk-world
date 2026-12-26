# AGENTS.md — Roblox Studio 2026 Production Workspace

## Project Documentation (Source of Truth)
Before designing or implementing gameplay features, always read and follow the project docs in `docs/`:
- `docs/PUPUPOMPPU_SPEC.md` — **ACTIVE MVP v2 SPEC (PIVOT):** Safe Home Lobby (Lane A), Sky Heist & Steal-an-Egg PvP (Lane B), and 850-stud Tachyon Flow Escape Track + Physics-Free CFrame AI (Lane C). Always read this before starting any `P0..P4` task!
- `docs/PATRYK_STUDY.md` — **MANDATORY CHARACTER & TONE RULE:** Before creating any NPC dialogue, quest, world concept, UI copy, or audio trigger for Patrik World, always read `docs/PATRYK_STUDY.md` to stay 100% faithful to Patryk's character and meme tone.
- `docs/SPEEDRUN_WORLD_DESIGN.md` — **MANDATORY LEVEL ARCHITECTURE RULE:** Before creating, editing, or polishing any World, course, biome, or lighting preset, always read `docs/SPEEDRUN_WORLD_DESIGN.md`. Never create generic floating micro-pads, straight-line obbies, or neon borders on terrain platforms; always use grounded Speed Run 4 macro geometry, strict biome containment, and the hybrid `ServerStorage/Worlds/` workflow.
- `docs/GDD.md` — Game concept, core loop (Parkour + PvP Disruption + Instanced Running Boss Fights + Shoes/Weapons/Pets + Boss Rush), worlds, and MVP scope.
- `docs/ARCHITECTURE.md` — Server Services, Client Controllers, Shared Types/Data, Remotes, `UseJumpPower = false` (`JumpHeight`) physics standard, and `CollectionService` workspace contracts.
- `docs/ROADMAP.md` & `docs/tasks.json` — 3-lane parallel implementation plan (Vaihe 0 + Sprintit 1–4) and machine-readable TeamSync task queue.
Keep these docs updated if architecture or MVP scope changes.

## Architecture & Rojo Map
- **Server-authoritative design**: All gameplay state, economy, combat validation, boss HP/loot, cooldowns, and permissions live on the server. Clients send intent and render local boss visuals/predictions/UI only.
- **Strict typed Luau**: All `.luau` files use `--!strict` (`.luaurc` enforces `strict` + `lintErrors: true`). Shared contracts live in `src/shared/Types.luau`, `src/shared/Remotes/Registry.luau`, and `src/shared/Data/`.
- **Rojo project map** (`default.project.json`):
  - `src/server/` (`Services/`, `Worlds/`, `init.server.luau`) → `ServerScriptService.Server`
  - `src/client/` (`Controllers/`, `UI/`, `init.client.luau`) → `StarterPlayer.StarterPlayerScripts.Client`
  - `src/shared/` (`Types.luau`, `Config.luau`, `Remotes/`, `Data/`, `Config/`) → `ReplicatedStorage.Shared`
  - `assets/sculta/` → Sculta `.sculta` source scripts
  - `assets/models/` → Validated `.glb` meshes ready for Roblox 3D Importer
  - `assets/raw/` → Textures, audio, and SVGs managed by Asphalt (`asphalt.toml`)

## Mandatory Documentation Lookup (Context7)
- **ALWAYS query `context7` MCP** before using unfamiliar, newly released, or version-sensitive Roblox Engine APIs, Luau standard library additions, or Blender 5.x Python (`bpy`) APIs. Never guess method signatures or deprecated properties.

## 3D Scale & Coordinate Standard
- **Scale**: `1 stud = 0.28 meters` (`1 meter ≈ 3.5714 studs`).
- **Axes**: Exported `.glb` files must be **Y-up**, facing **-Z** (Roblox front standard). Note: Sculta models internally in Z-up and exports glTF as Y-up.
- **Origin / Pivot**: Bottom-center of the model bounding box (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`) so props snap cleanly onto floors and surfaces in Studio.

## Dual Roblox MCP Workflow
- **`Roblox_Studio` (official Quick Connect MCP)**: Use for everyday Studio inspection, instance editing, Luau execution (`execute_luau`), Play/Stop (`start_stop_play`), console log checks (`get_console_output`), and place saves.
- **`robloxstudio-pro` (`@chrrxs/robloxstudio-mcp`)**: Use for visual viewport screenshots, performance profiling, and multi-client / server-client integration testing.
- **`sculta` MCP**: Use for watertight hard-surface 3D props, weapons, shoes, pets, gadgets, and stylized bosses with 4-view studio PNG previews.
- **`blender` MCP / headless Blender**: Use for UV unwrapping, smoothing/bevels, PBR material setup, and final `.glb` polish.

## Mandatory Quality Gate
- A `PostToolUse` hook (`.agents/hooks.json`) runs `selene` and `stylua --check` automatically after `.luau` edits.
- **Before finishing any task that touches Luau code**, always run `./scripts/check.ps1` (Windows) or `./scripts/check.sh` (macOS/Linux) and confirm 0 errors and 0 formatting diffs.
