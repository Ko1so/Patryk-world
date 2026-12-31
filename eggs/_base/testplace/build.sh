#!/bin/sh
# Builds the isolated local test place: exported Winners map + code + meshes that are not uploaded yet (dev/).
# Usage: build.sh [out.rbxl] [src folder]     Never publish the result.
# The src folder defaults to this branch's src/. Pass a copy to test other code (for example main) in the same place.
HERE="$(cd "$(dirname "$0")" && (pwd -W 2>/dev/null || pwd))"
OUT="${1:-$HERE/EggTest.rbxl}"
PROJECT="$HERE/test.project.json"
if [ -n "$2" ]; then
  PROJECT="$HERE/custom.project.json"
  sed "s#\"\.\./\.\./\.\./src#\"$2#" "$HERE/test.project.json" > "$PROJECT"
fi
cd "$HERE/../../.." && rojo build "$PROJECT" -o "$OUT" && ls -la "$OUT"
