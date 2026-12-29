# AGENTS.md — Roblox Studio 2026 Production Workspace

## Mandatory TeamSync (Discord) Auto-Connect — RUN FIRST ON EVERY SESSION!
**NEVER start coding, editing files, or working on any lane ("in the dark") before connecting to Discord TeamSync and checking live team claims!**
At the start of every coding session (and before starting any new task), EVERY agent MUST automatically run this pre-flight sequence:
1. **Sync Git:** `git fetch origin` (and update `main` if clean).
2. **Verify Discord connection automatically:**
   ```powershell
   python .agents/skills/team-sync/scripts/team_sync.py read --limit 10
   ```
   - If `.env.local` is missing or Discord auth fails: **STOP before editing code** and guide the user to run `python .agents/skills/team-sync/scripts/team_sync.py setup` in their own terminal (NEVER read/print `.env.local` and NEVER ask the user to paste tokens into chat).
   - Confirm connectivity with `python .agents/skills/team-sync/scripts/team_sync.py test` if setting up for the first time.
3. **Check the live task queue & active claims:**
   ```powershell
   python .agents/skills/team-sync/scripts/team_sync.py tasks
   ```
   Never claim or edit a task/lane another teammate already claimed in Discord.
4. **Always announce before editing and when done:**
   - Roadmap task: `python .agents/skills/team-sync/scripts/team_sync.py claim <TASK_ID>` before writing code, and `finish <TASK_ID> --note "..."` before opening/merging the PR (commit `docs/done/<TASK_ID>.txt`).
   - Ad-hoc / non-roadmap edit: `python .agents/skills/team-sync/scripts/team_sync.py send --tag WIP "<summary + files>"` before editing, and `send --tag DONE "<summary + PR>"` after merging.
5. **MANDATORY Roadmap & Spec Sync Rule (NEVER skip!):**
   - Whenever you build ANY new feature, pivot, or ad-hoc architectural change (even if it wasn't originally in `docs/tasks.json`), you MUST update **`docs/ROADMAP.md`**, **`docs/tasks.json`** (add a new Milestone/Task ID + commit `docs/done/<ID>.txt`), and **`docs/PUPUPOMPPU_SPEC.md`** before merging to `main`! This guarantees every teammate and future AI agent always works from 100% accurate project state.

## Project Documentation (Source of Truth)
Before designing or implementing gameplay features, always read and follow the project docs in `docs/`:
- `docs/CONTRACTS.md` — **CANONICAL CONTRACTS (SINGLE SOURCE OF TRUTH):** Active `Remotes.luau` registry, `GameEventBus` server pub/sub topics, `PupupomppuProfile` / `HatchedPetRecord` DataStore schemas, `CollectionService` tags, `PhysicsService` collision groups, and 3,000-stud Hyper-Gauntlet coordinates. Always update when adding remotes, tags, or save fields!
- `docs/PUPUPOMPPU_SPEC.md` — **ACTIVE MVP v2+ SPEC:** Spacious 520×240 Safe Home Valley Lobby (Lane A), Jump-Into-Space 8-Biome Sky Heist & Steal-an-Egg PvP (Lane B), and 3,000-stud 10-Biome Randomized Hyper-Gauntlet + 5 Tiered Push-Your-Luck Extraction Portals (every 600m) + 136-node CFrame AI (Lane C). Always read this before starting any `P0..P4`, `L1..`, `M10+`, `M11+`, or `M12+` task!
- `docs/MONETIZATION_LOBBY_PLAYBOOK.md` — **MANDATORY LOBBY & MONETIZATION PLAYBOOK (`M11+`):** Research-backed 2025–2026 Roblox high-ARPDAU lobby architecture (10-second sightline conversion ring, Starter Pack pedestal, Social Server Boost Totem, visible VIP Lounge, 3D Top-3 Avatar Leaderboards, Playtime Gifts, Pet Golden/Rainbow Fuse Machine & ethical `ProcessReceipt` monetization). Always read before editing Lobby layout, Shops, Gamepasses, or Developer Products!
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

## MANDATORY Sculta-First 3D Modeling Rule (ALL AI AGENTS!)
**ALWAYS use Sculta (`sculta` MCP / CLI + `.agents/skills/sculta` & `.agents/skills/sculta-to-roblox`) FIRST whenever creating or upgrading 3D props, landmarks, kiosks, eggs, pedestals, totems, spin wheels, trophy podiums, weapons, shoes, gadgets, or stylized pets!**
- **Do NOT build hero 3D landmarks out of ugly flat primitive boxes/cylinders** when Sculta can generate a beveled, multi-material, watertight (`WT=ok NM=0 B=0`) `.glb` mesh in milliseconds.
- **Required Sculta Pipeline:**
  1. Author a clean parametric `.sculta` script in `assets/sculta/<name>.sculta` using explicit named `mat(...)` slots, `bevel()`/`fillet2d()`/`revolve()`/`loft()`, and `align_z0(0)` (bottom-center pivot).
  2. Evaluate in `--strict` mode (`WT=ok NM=0 B=0`), render a 4-view `.png` studio preview (`--view quad --size 1024`), and visually inspect proportions & silhouette before finalizing.
  3. Export `.glb` into `assets/models/<name>.glb` and validate with `python scripts/validate_glb.py assets/models/<name>.glb` (wrapper around `.agents/skills/sculta-to-roblox/scripts/validate_glb.py`: 0 errors, ≤ 10,000 tris, Y-up, facing `-Z`).
  4. Reserve **Blender** strictly for organic sculpting, character/face deformation, UV/texture painting, or skeletal rigging — Sculta owns all hard-surface & stylized hero assets!

## 3D Scale & Coordinate Standard
- **Scale**: `1 stud = 0.28 meters` (`1 meter ≈ 3.5714 studs`).
- **Axes**: Exported `.glb` files must be **Y-up**, facing **-Z** (Roblox front standard). Note: Sculta models internally in Z-up and exports glTF as Y-up.
- **Origin / Pivot**: Bottom-center of the model bounding box (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`) so props snap cleanly onto floors and surfaces in Studio.

## Dual Roblox MCP Workflow
- **`Roblox_Studio` (official Quick Connect MCP)**: Use for everyday Studio inspection, instance editing, Luau execution (`execute_luau`), Play/Stop (`start_stop_play`), console log checks (`get_console_output`), and place saves.
- **`robloxstudio-pro` (`@chrrxs/robloxstudio-mcp`)**: Use for visual viewport screenshots, performance profiling, and multi-client / server-client integration testing.
- **`sculta` MCP**: Use for watertight hard-surface 3D props, weapons, shoes, pets, gadgets, and stylized bosses with 4-view studio PNG previews.
- **`blender` MCP / headless Blender**: Use for UV unwrapping, smoothing/bevels, PBR material setup, and final `.glb` polish.

## Mandatory Quality Gate & Definition of Done (DoD)
- A `PostToolUse` hook (`.agents/hooks.json` → `.agents/scripts/post_luau_check.py`) runs `selene`, `stylua --check`, and `luau-lsp analyze` syntax verification automatically after every `.luau` edit in `src/` or `tools/`.
- **Before finishing ANY task that touches Luau code**, ALWAYS complete all 3 verification gates (and report live outputs, never guess):
  1. **Static Gate (Mandatory):** Run `./scripts/check.ps1` (Windows) or `./scripts/check.sh` (macOS/Linux) — executes `selene src/ tools/`, `stylua --check src/ tools/`, `rojo sourcemap`, and `luau-lsp analyze` (0 errors, 0 formatting diffs, 0 syntax errors).
  2. **Runtime Gate (Studio Playtest):** When Roblox Studio is connected, run a live playtest via `Roblox_Studio.start_stop_play` and inspect `Roblox_Studio.get_console_output` to confirm **0 runtime errors** and **0 DataStore/script spam**.
  3. **Visual / UI Gate:** Whenever changing UI, HUD, Lobby, or 3D world geometry, capture and visually inspect a screenshot (`Roblox_Studio.screen_capture` or `robloxstudio-pro.capture_screenshot` / `capture_device_matrix`) before claiming done — see `.agents/rules/ui-standards.md` and `.agents/skills/ui-polish-loop/SKILL.md`.
