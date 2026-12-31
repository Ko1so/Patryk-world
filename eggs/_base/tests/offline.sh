#!/bin/sh
# Runs the server bug checks outside Studio, in several processes at the same time.
# Usage: offline.sh [src folder]
# The src folder defaults to this branch's src/. Pass a copy of old code to see the checks fail there.
HERE="$(cd "$(dirname "$0")" && (pwd -W 2>/dev/null || pwd))"
SRC="${1:-$HERE/../../../src}"
PARTS=6
OUT="$(mktemp -d)"
cd "$HERE/../tools" || exit 1
IDS="$(grep -ho '^check("[^"]*"' "$HERE/server_bugs.luau" "$HERE/offline.luau" | sed 's/check("//; s/"//')"
part=0
while [ $part -lt $PARTS ]; do
  only="$(echo "$IDS" | awk -v n=$PARTS -v k=$part 'NR % n == k' | paste -sd, -)"
  lune run "$HERE/offline.luau" "$SRC" "$HERE" "$only" > "$OUT/$part.txt" 2>&1 &
  part=$((part + 1))
done
wait
cat "$OUT"/*.txt | grep -v "^recording$\|^TOTAL\|passed, client recorder"
passed="$(cat "$OUT"/*.txt | grep "^TOTAL" | awk '{ n += $2 } END { print n + 0 }')"
echo "TOTAL $passed of $(echo "$IDS" | wc -l | tr -d ' ') passed"
rm -r "$OUT"
