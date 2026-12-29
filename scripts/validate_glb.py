#!/usr/bin/env python3
"""Convenience wrapper forwarding to .agents/skills/sculta-to-roblox/scripts/validate_glb.py."""

from __future__ import annotations

import pathlib
import runpy
import sys

TARGET = (
    pathlib.Path(__file__).resolve().parent.parent
    / ".agents"
    / "skills"
    / "sculta-to-roblox"
    / "scripts"
    / "validate_glb.py"
)

if not TARGET.is_file():
    print(f"ERROR: Target validator not found: {TARGET}", file=sys.stderr)
    sys.exit(1)

runpy.run_path(str(TARGET), run_name="__main__")
