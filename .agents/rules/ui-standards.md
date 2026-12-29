---
trigger: glob
globs: "src/client/UI/**/*.luau, src/client/Controllers/*Hud*.luau, src/client/Controllers/*UI*.luau, src/client/Controllers/FTUEController.luau, src/client/Controllers/LobbyConversionController.luau"
description: Enforce cohesive Studded Cartoon Simulator UI standards, mobile-safe layout, centralized assets, and leak-free connection cleanup across all client UI files.
---

# Client UI & HUD Production Standards

1. **Use `CartoonUiTheme` (Zero Raw Ad-Hoc Styling):**
   - Always build new modals, buttons, headers, toggles, corners, strokes, and text outlines via `src/client/UI/CartoonUiTheme.luau` (`CreateDarkModal`, `CreateStudHeader`, `StyleStudButton`, `CreateStudToggle`, `AddCorner`, `AddBorderStroke`, `AddTextOutline`, `AddStudSurface`).
   - Do NOT scatter raw `rbxassetid://` strings across UI scripts — add shared 2D icons to `CartoonUiTheme.Assets` (or Asphalt-generated `src/shared/Assets.luau` once Open Cloud sync is enabled).

2. **Safe Insets & Mobile-First Ergonomics (60 FPS):**
   - Every `ScreenGui` MUST set `ResetOnSpawn = false`, `ZIndexBehavior = Enum.ZIndexBehavior.Sibling`, and `ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets` (except full-bleed edge vignettes/speedlines that intentionally cover the topbar).
   - Every interactive touch button on mobile MUST be at least `52 × 52 px` and MUST NOT overlap the Roblox top-left chat/menu or bottom-right mobile thumbstick/jump button.
   - Avoid fragile fixed-pixel layouts that clip on small phones (`640×360`–`844×390`): pair modals with `UIScale` or responsive `UDim2` + `UISizeConstraint` so panels stay readable on both 16:9 desktop and compact phones.

3. **Zero Memory & Connection Leaks:**
   - Every `:Connect(...)` created inside a UI module or controller MUST be stored in a `Janitor` or explicit `connections: { RBXScriptConnection }` table and disconnected in `Destroy()` / `Cleanup()` (or via `instance.Destroying:Once(...)` for helper widgets).
   - Never call `Instance.new`, `FindFirstChild`, or `GetChildren` inside `RunService.RenderStepped` / `Heartbeat` UI loops; pre-allocate UI pools (confetti, floating text, speedlines) and cache character/instance references via events.

4. **Visual Verification Before Merging:**
   - After editing any UI file, run `./scripts/check.ps1` (or `.sh`) and follow `.agents/skills/ui-polish-loop/SKILL.md` to capture and inspect a Studio screenshot before marking the task done.
