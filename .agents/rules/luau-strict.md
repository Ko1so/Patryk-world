---
trigger: glob
globs: "*.luau, *.lua"
description: Enforce strict Luau typing, modern task library usage, explicit contracts, and leak-free cleanup in all Luau source files.
---

# Strict Luau Coding Standards

1. **Strict Mode Mandatory**: Every `.luau` file MUST begin with `--!strict` on line 1. Never downgrade to `--!nonstrict` or `--!nocheck`.
2. **Modern Task Library Only**:
   - Always use `task.wait`, `task.spawn`, `task.defer`, and `task.delay`.
   - NEVER use legacy globals `wait()`, `spawn()`, or `delay()`.
3. **Explicit Type Annotations**:
   - Annotate all public function parameters and return types explicitly.
   - Define and export payload types for every `RemoteEvent` / `RemoteFunction` in `src/shared/Types.luau` and validate runtime payloads on the receiving boundary.
   - Avoid `any` except at untyped external boundaries where data is immediately narrowed with type guards.
4. **CollectionService & Memory-Safe Cleanup**:
   - Tag world gameplay entities with `CollectionService` instead of duplicating per-instance scripts.
   - Every `RBXScriptConnection`, spawned task, or temporary instance created for a player/entity MUST be tracked and cleaned up via a Maid/Trove pattern or explicit `:Disconnect()` / `task.cancel()` on `PlayerRemoving`, `InstanceRemovedSignal`, or `Destroying`.
5. **Formatting & Linting**:
   - Code must pass `selene src/` and `stylua --check src/` with zero warnings or errors.
