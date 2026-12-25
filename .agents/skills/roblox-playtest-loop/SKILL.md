---
name: roblox-playtest-loop
description: >-
  Automated Roblox Studio verification loop: static lint/format checks, Rojo sync
  verification, playtest execution via Roblox_Studio MCP, console error triage,
  and visual/profiler inspection via robloxstudio-pro MCP. Use whenever testing
  or debugging Roblox Luau code, UI, or gameplay changes.
---

# Automated Roblox Playtest Loop

Run this closed-loop workflow after implementing or modifying gameplay systems, UI, or networking until checks and console output are completely clean.

## Step 1: Static Analysis & Formatting Gate
Run the workspace quality script first so syntax, lint, or formatting issues never reach Studio:
- Windows: `./scripts/check.ps1`
- macOS / Linux: `./scripts/check.sh`

If `selene src/` or `stylua --check src/` reports issues, fix them (e.g., `stylua src/` for formatting, manual fixes for Selene diagnostics) and re-run until exit code is `0`.

## Step 2: Verify Rojo Sync & Studio State
1. Verify `default.project.json` resolves cleanly with `rojo sourcemap default.project.json`.
2. Ensure `rojo serve` is running (or sync the latest edits into the open Roblox Studio place) and verify Studio is reachable via `Roblox_Studio` MCP (`get_studio_state`).
3. Before querying unfamiliar Roblox Engine APIs while fixing bugs, consult `context7` MCP.

## Step 3: Run Playtest & Inspect Console + Visuals
1. Start Play Solo (or Run Server) using `Roblox_Studio` MCP `start_stop_play`.
2. Wait briefly for server/client bootstrap scripts to initialize, then read all runtime logs via `Roblox_Studio` MCP `get_console_output`.
3. For UI layout, lighting, camera framing, or 3D asset placement checks, capture a viewport screenshot using `robloxstudio-pro` MCP (or `Roblox_Studio` `screen_capture`) and inspect the rendered image.
4. For server/client replication tests or frame-time profiling, use `robloxstudio-pro` MCP's multi-client / profiler tools.
5. Stop the playtest cleanly via `start_stop_play` once diagnostics are captured.

## Step 4: Autonomous Fix & Re-Verify Loop
1. If any runtime error, infinite yield (`Infinite yield possible on ...`), or unexpected warning appears in the Output console:
   - Trace the exact script path and line number back to `src/`.
   - Fix the root cause in `src/` (preserving `--!strict` typing and server-authoritative validation).
   - Re-run Steps 1–3 automatically.
2. Exit the loop ONLY when:
   - `./scripts/check.ps1` / `./scripts/check.sh` passes with 0 errors and 0 diffs.
   - Playtest Output console shows clean `[uus Server ...]` / `[uus Client ...]` bootstrap with 0 errors and 0 unexpected warnings.
   - Visual/screenshot checks (when applicable) confirm expected layout and orientation.
