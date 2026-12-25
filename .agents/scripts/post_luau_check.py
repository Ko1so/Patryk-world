#!/usr/bin/env python3
"""Antigravity PostToolUse hook: runs selene and stylua --check after .luau/.lua edits.

Follows the Antigravity hooks.json PostToolUse stdout contract:
  - Outputs {} when no Luau file was touched or all checks pass.
  - Outputs {"overwriteResult": "..."} with diagnostics if selene or stylua fails.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path


def main() -> int:
    raw = sys.stdin.read()
    try:
        payload = json.loads(raw) if raw.strip() else {}
    except json.JSONDecodeError:
        print("{}")
        return 0

    args = payload.get("toolCall", {}).get("args", {})
    target_path = (
        args.get("Path")
        or args.get("path")
        or args.get("TargetFile")
        or ""
    )

    if not isinstance(target_path, str) or not target_path.lower().endswith((".luau", ".lua")):
        print("{}")
        return 0

    # Working directory of hooks.json is .agents/, so project root is its parent.
    repo_root = Path(__file__).resolve().parents[2]
    src_dir = repo_root / "src"
    if not src_dir.is_dir():
        print("{}")
        return 0

    failures: list[str] = []
    for cmd in (["selene", "src/"], ["stylua", "--check", "src/"]):
        try:
            proc = subprocess.run(
                cmd,
                cwd=str(repo_root),
                capture_output=True,
                text=True,
                timeout=15,
                check=False,
            )
        except (FileNotFoundError, subprocess.TimeoutExpired):
            continue

        if proc.returncode != 0:
            out = (proc.stdout + "\n" + proc.stderr).strip()
            failures.append(f"$ {' '.join(cmd)}\n{out}")

    if not failures:
        print("{}")
        return 0

    report = (
        f"File updated ({target_path}), but automatic Luau quality checks failed:\n\n"
        + "\n\n".join(failures)
        + "\n\nFix these Selene/StyLua issues before finishing."
    )
    print(json.dumps({"overwriteResult": report}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
