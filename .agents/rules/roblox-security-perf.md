---
trigger: model_decision
description: Load when designing or implementing Roblox server/client networking, RemoteEvents, gameplay loops, physics, RunService handlers, spawning systems, or performance-critical Luau code.
---

# Roblox Security & Runtime Performance Rules

## Server-Authoritative Security (Zero Trust on Client Data)
1. **Never trust client inputs**: Treat all `RemoteEvent` and `RemoteFunction` arguments as untrusted, potentially spoofed data.
2. **Validate at the server boundary**:
   - Runtime-check every argument's `typeof(...)`, finite numbers (`x == x` and `math.abs(x) < math.huge`), string lengths, and enum/ID allowlists.
   - Verify spatial feasibility (magnitude / raycast distance against `Config.MaxInteractDistanceStuds` from the server-observed character root).
   - Enforce per-player server-side cooldowns and rate limits using `os.clock()`.
   - Verify ownership, team, state machine phase, and currency/inventory balances strictly on the server before mutating state.
3. **Never let clients pass damage numbers, prices, reward amounts, or arbitrary Instance references without ownership/whitelist verification.**

## Hot-Path Performance (`Heartbeat` / `RenderStepped` / `PreSimulation`)
1. **No heavy work in frame loops**:
   - NEVER run deep `FindFirstChild` chains, `GetDescendants()`, `Instance.new`, or large table allocations inside `RunService.Heartbeat`, `RenderStepped`, `PreRender`, or `PreSimulation`.
   - Cache service references, instance references, and reusable scratch tables outside the loop.
2. **Batch transforms & pool frequent objects**:
   - Use `workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)` when updating many moving parts per frame.
   - Use object pools for high-frequency projectiles, hit VFX, particles, and debris instead of rapid `Instance.new()` + `Destroy()` churn.
3. **Event-driven over polling**: Prefer signals (`Changed`, `GetAttributeChangedSignal`, `CollectionService:GetInstanceAddedSignal`) over `while task.wait() do` polling loops.
