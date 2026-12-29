#!/usr/bin/env python3
"""Antigravity PostToolUse hook: runs selene, stylua --check, and luau-lsp syntax check after .luau/.lua edits.

Follows the Antigravity hooks.json PostToolUse stdout contract:
  - Outputs {} when no Luau file was touched or all checks pass.
  - Outputs {"overwriteResult": "..."} with diagnostics if selene, stylua, or luau-lsp syntax check fails.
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

    repo_root = Path(__file__).resolve().parents[2]
    src_dir = repo_root / "src"
    if not src_dir.is_dir():
        print("{}")
        return 0

    tools_dir = repo_root / "tools"
    target_norm = target_path.replace("\\", "/")
    check_targets = ["src/"]
    if tools_dir.is_dir() and ("/tools/" in target_norm or target_norm.startswith("tools/")):
        check_targets.append("tools/")

    failures: list[str] = []
    cmds: list[list[str]] = []
    for folder in check_targets:
        cmds.append(["selene", folder])
    cmds.append(["stylua", "--check", *check_targets])

    for cmd in cmds:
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

    # Real luau-lsp syntax check on the edited file
    resolved_target = Path(target_path)
    if not resolved_target.is_absolute():
        resolved_target = repo_root / resolved_target
    if resolved_target.is_file():
        defs_path = repo_root / ".luau-lsp" / "globalTypes.d.luau"
        lsp_cmd = ["luau-lsp", "analyze", "--base-luaurc=.luaurc"]
        if defs_path.is_file():
            lsp_cmd.append(f"--definitions={defs_path}")
        else:
            lsp_cmd.append("--platform=standard")
        lsp_cmd.append(str(resolved_target))
        try:
            proc = subprocess.run(
                lsp_cmd,
                cwd=str(repo_root),
                capture_output=True,
                text=True,
                timeout=15,
                check=False,
            )
            combined = proc.stdout + "\n" + proc.stderr
            syntax_lines = [ln for ln in combined.splitlines() if "SyntaxError:" in ln]
            if syntax_lines:
                failures.append("$ luau-lsp analyze\n" + "\n".join(syntax_lines[:10]))
        except (FileNotFoundError, subprocess.TimeoutExpired):
            pass

    if not failures:
        print("{}")
        return 0

    report = (
        f"File updated ({target_path}), but automatic Luau quality checks failed:\n\n"
        + "\n\n".join(failures)
        + "\n\nFix these Selene/StyLua/Luau-LSP issues before finishing."
    )
    print(json.dumps({"overwriteResult": report}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
