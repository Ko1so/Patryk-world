#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "[1/2] Running selene src/..."
selene src/

echo "[2/2] Running stylua --check src/..."
stylua --check src/

echo "[PASS] All Luau quality checks passed."
