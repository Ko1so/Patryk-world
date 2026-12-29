---
name: ui-polish-loop
description: Closed-loop Roblox UI/HUD quality verification: theme compliance, mobile ergonomics, static lint/LSP gate, live Studio playtest screenshot inspection, and overlap/clipping triage. Use whenever creating or modifying any client UI, modal, or HUD.
---

# Roblox UI Polish & Visual Verification Loop

Follow this exact closed loop whenever creating or editing files in `src/client/UI/` or HUD controllers in `src/client/Controllers/`.

## Step 1: Theme, Layout & Cleanup Self-Audit
1. Confirm all buttons, headers, modals, and strokes use `src/client/UI/CartoonUiTheme.luau` (`CartoonUiTheme.Assets` + `CartoonUiTheme.Palette`).
2. Confirm every `ScreenGui` sets `ResetOnSpawn = false`, `ZIndexBehavior = Enum.ZIndexBehavior.Sibling`, and `ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets`.
3. Confirm every touch button is ≥ `52 × 52 px`, modals use `UIScale` / `UISizeConstraint`, and every `:Connect(...)` is disconnected via `Janitor`, `Destroy()`, or `Destroying:Once(...)`.
4. Confirm zero `Instance.new` / `FindFirstChild` / `GetChildren` calls inside `RenderStepped` / `Heartbeat`.

## Step 2: Static Quality Gate
Run the full 4-step quality gate:
```powershell
.\scripts\check.ps1
```
(macOS/Linux: `./scripts/check.sh`)
Fix all `selene`, `stylua`, `rojo sourcemap`, and `luau-lsp` syntax errors before launching Studio.

## Step 3: Live Playtest & Console Check
1. Confirm Rojo sync is up to date (or pull on the Team Create Rojo host).
2. Start Playtest via `Roblox_Studio.start_stop_play` (`mode = "start_play"`).
3. Inspect `Roblox_Studio.get_console_output` and verify **0 client/server UI errors** and **0 DataStore/loop warnings**.

## Step 4: Visual Screenshot & Mobile Inspection
1. Capture the active viewport using `Roblox_Studio.screen_capture` (and `robloxstudio-pro.capture_device_matrix` when connected to inspect desktop + phone + tablet aspect ratios).
2. Visually inspect the captured image(s) for:
   - Text clipping or overflow outside buttons/cards
   - Overlap with Roblox CoreGui topbar, chat window, or mobile jump button
   - Contrast and readability against bright Lobby grass and dark Void/Space skies
   - Alignment of badges, timers, and `X` close buttons
3. If any defect appears, fix it in Luau, re-run Step 2, and re-capture until clean.

## Step 5: Stop Playtest Cleanly
Stop Playtest via `Roblox_Studio.start_stop_play` (`mode = "stop"`) when finished.
