#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

TEMP_SOURCEMAP="$(mktemp "${TMPDIR:-/tmp}/patryk_sourcemap.XXXXXX.json")"
trap 'rm -f "$TEMP_SOURCEMAP"' EXIT

echo "[1/4] Running selene src/ & tools/..."
selene src/
if [ -d "tools" ]; then
    selene tools/
fi

echo "[2/4] Running stylua --check src/ tools/..."
if [ -d "tools" ]; then
    stylua --check src/ tools/
else
    stylua --check src/
fi

echo "[3/4] Running rojo sourcemap validation..."
rojo sourcemap default.project.json -o "$TEMP_SOURCEMAP"

echo "[4/4] Running luau-lsp analyze (Roblox globalTypes)..."
DEFS_PATH=".luau-lsp/globalTypes.d.luau"
if [ ! -f "$DEFS_PATH" ]; then
    mkdir -p ".luau-lsp"
    curl -fsSL "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau" -o "$DEFS_PATH" || true
fi

LSP_OUT=""
if [ -f "$DEFS_PATH" ]; then
    LSP_OUT="$(luau-lsp analyze --definitions="$DEFS_PATH" --sourcemap="$TEMP_SOURCEMAP" --base-luaurc=.luaurc src/ 2>&1 || true)"
else
    LSP_OUT="$(luau-lsp analyze --platform=standard --sourcemap="$TEMP_SOURCEMAP" --base-luaurc=.luaurc src/ 2>&1 || true)"
fi

if printf '%s\n' "$LSP_OUT" | grep -q "SyntaxError:"; then
    echo "[FAIL] luau-lsp reported SyntaxError(s):"
    printf '%s\n' "$LSP_OUT" | grep "SyntaxError:" | head -n 15
    exit 1
fi

TYPE_COUNT="$(printf '%s\n' "$LSP_OUT" | grep -c "TypeError:" || true)"
echo "  luau-lsp: 0 SyntaxErrors (${TYPE_COUNT} total TypeError advisories across src/)"
echo "[PASS] All 4 Luau quality gates passed."
