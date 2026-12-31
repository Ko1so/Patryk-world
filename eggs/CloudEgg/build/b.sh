#!/bin/sh
# build + look: b.sh names...
T="C:/Roblox studio production/uus/eggs/_base/tools"; E="C:/Roblox studio production/uus/eggs/CloudEgg"
python "$T/build.py" "$E" "$@" --no-pack 2>&1 | grep -v "^note: pack.json" && python "$T/look.py" "$E" "$@" 2>&1
