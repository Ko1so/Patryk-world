# CLAUDE.md

`AGENTS.md` and `.agents/rules/` are the team's shared rules and are imported here. Change shared rules there, not in this file. This file adds what Claude needs on top: which tool to use when, and rules for saving, purchases and team safety.

@AGENTS.md
@.agents/rules/luau-strict.md
@.agents/rules/roblox-security-perf.md
@.agents/rules/3d-asset-roblox.md

## Before editing

1. Run `git fetch origin`, then `git status -sb` and `git rev-list --left-right --count origin/main...HEAD`. If the branch is behind `main`, tell the user before editing. Start new work on a branch from the latest `main`, never directly on `main`.
2. Check what teammates are doing with `python .agents/skills/team-sync/scripts/team_sync.py read --limit 10` and the `tasks` command. Don't edit files someone else has claimed.
3. Claim the task (`claim <ID>`) or announce the work (`send --tag WIP "..."`) before editing, and `finish` or `send --tag DONE` afterwards. If the user asked only for a review, don't post.
4. Read the docs in `docs/` that `AGENTS.md` lists for the area being changed.

Never read or print `.env.local`, not even with the values masked. The scripts load it themselves.

## Which tool to use

Use the right tool for the job instead of guessing or working from memory.

| Job | Use | Without the MCP |
|---|---|---|
| Roblox, Luau or Blender API details | `context7` | Official docs on the web |
| Inspect Studio, run Luau, play/stop, console | `Roblox_Studio` | Ask the user to check in Studio |
| Screenshots, profiling, multiplayer tests, device simulation | `robloxstudio-pro` | `Roblox_Studio` `screen_capture` for screenshots |
| Hard-surface props, landmarks, weapons, eggs, stylized pets | `sculta`, always first | `sculta eval --strict` in the terminal |
| UVs, textures, organic shapes, rigging, final polish | `blender` | `.agents/skills/sculta-to-roblox/scripts/finish_in_blender.py` |
| HUD, menus, icons, layout | `figma` | Ask for a screenshot or an exported frame |
| Luau lint and format | `./scripts/check.ps1` | `./scripts/check.sh` on macOS/Linux |
| Code sync to Studio | Rojo | None; don't paste scripts into Studio by hand |
| Upload images and audio | Asphalt (`asphalt.toml`, needs `ASPHALT_API_KEY`) | Ask the user to upload |
| Team status and claims | `team_sync.py` | None; tell the user if it fails |

If an MCP is missing or not signed in, say so and use the fallback. Never claim a check was done when it wasn't.

Follow the matching workflow in `.agents/skills/` by reading its `SKILL.md`: `sculta`, `sculta-to-roblox`, `roblox-playtest-loop`, `team-sync`.

### Sculta and Blender
- Pipeline: `.sculta` source → strict evaluation → look at the 4-view preview → export `.glb` → `validate_glb.py` → Blender polish if needed → validate again.
- Commit the `.sculta` source together with its `.glb`.
- In the user's open Blender, look at the scene first and never delete or overwrite objects you didn't create.

### Figma
- When there is a Figma design, read its layout, variables and a screenshot before writing UI code.
- Figma's generated code is web code. Use it only as a reference and build the UI in Luau.
- Translate auto layout to `UIListLayout`/`UIPadding`, and constraints to `AnchorPoint` plus `UDim2` scale, with `UIAspectRatioConstraint`/`UISizeConstraint` where needed.
- Reuse `src/client/UI/CartoonUiTheme.luau` for colours, strokes, buttons and icons instead of hardcoding new styles.
- Check the result at desktop and phone size. Nothing may be cut off, overlap, or sit under Roblox's own top bar or touch controls.
- Don't change the team's Figma files unless the user asks.

### Studio and Rojo
- Git is the source of truth for code. Edit `src/`, never only the script inside Studio.
- **Never run `rojo serve` from an outdated branch.** Studio is a shared Team Create place, and syncing old code can overwrite or remove teammates' scripts.
- Treat Edit mode as shared: inspect freely, but ask before changing or deleting anything in the place.
- Always stop a playtest you started, even if a step fails, and confirm Studio is back in Edit mode.

## Coding rules beyond the shared ones

### Structure
- One responsibility per module. New server services, worlds and client controllers use the auto-loader lifecycle (`Order`, `Init`, `Start`, `OnPlayerAdded`, `OnPlayerRemoving`, `OnShutdown`).
- Search for an existing helper before writing a new one. Use `src/shared/Utils/Janitor.luau` for cleanup.
- Get remotes through the existing registries (`src/shared/Net/Remotes.luau`, `src/shared/Remotes/Registry.luau`), never by creating them ad hoc.
- Keep prices, rewards, odds and tuning values in `src/shared/Config/` or `src/shared/Data/`.
- The new Pupupomppu game and the older boss/parkour game run side by side with separate currencies and saves. Check which one a feature belongs to before touching money, pets or shops.
- Player-facing text is in English.
- Before calling a function on another module, confirm it exists under that exact name. Don't hide a missing function behind a `typeof(x) == "function"` check.

### Saving player data
- A failed load is not a new player. If loading fails after retries, never save a default profile over the real one: block saving for that session and tell the player.
- Use `UpdateAsync` for player profiles, with retries and backoff.
- Save on leave and in `OnShutdown`. Save players in parallel at shutdown.
- Anything a player earns or buys must survive a rejoin. Attributes and module tables are not storage.
- When the profile shape changes, keep old saves loading correctly.

### Purchases
- `ProcessReceipt` returns `PurchaseGranted` only after the reward is saved. Store the receipt ID in the same profile write as the reward, so a retry can neither lose nor duplicate it.
- Every product needs a working path from purchase to use. Test that the bought item can actually be used.
- One-time offers are checked against saved data, not server memory.
- Show the odds before any purchase with a random result, and check `PolicyService` for players who can't be offered paid random items.
- Never invent product or gamepass IDs. Leave them at `0` and tell the user which are missing.

## Before saying it's done

1. `./scripts/check.ps1` passes. It covers lint and format only, not types, so also fix type errors in the code you touched.
2. `rojo build default.project.json` succeeds. Write the output outside the repo.
3. For gameplay or UI changes: playtest, read the server and client logs, and take a screenshot of visual changes. "Studio access to APIs is not allowed" is expected in Studio when API access is off; it means saving was not tested.
4. For PvP, stealing, trading or anything replicated: test with at least two players.
5. Update the docs and `docs/done/<ID>.txt` as `AGENTS.md` requires.
6. Report plainly what was tested, what wasn't, and anything that failed.

Commit, push, open PRs or publish the place only when the user asks.
