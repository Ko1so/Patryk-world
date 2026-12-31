#!/bin/sh
# Packs this branch's code, the tests and the meshes that are not uploaded yet into sync.rbxm, for the place "eggtest"
# (never for Winners). Then, in the open eggtest place: import sync.rbxm into ServerStorage and run sync.luau in Edit.
# Usage: sync.sh [src folder]
HERE="$(cd "$(dirname "$0")" && (pwd -W 2>/dev/null || pwd))"
PROJECT="$HERE/sync.project.json"
if [ -n "$1" ]; then
  PROJECT="$HERE/custom.project.json"
  sed "s#\"\.\./\.\./\.\./src#\"$1#" "$HERE/sync.project.json" > "$PROJECT"
fi
cd "$HERE/../../.." && rojo build "$PROJECT" -o "$HERE/sync.rbxm" && ls -la "$HERE/sync.rbxm"
