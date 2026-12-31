#!/bin/bash
# bash run.sh   (from this folder) -> pure Sculta GLB, Blender-finished GLB, renders of both
set -e
cd "$(dirname "$0")"
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; T="$(mktemp -d -p .)"
sculta eval --strict --scene --out pet_comet_fennec_sculta.glb comet_fennec.sculta | grep -E "^ERR|^OK|WT=[^o]|NM=[1-9]"
sed 's/^HI = 0/HI = 1/' comet_fennec.sculta > "$T/hi.sculta"
sculta eval --strict --scene --out pet_comet_fennec_hi.glb "$T/hi.sculta" | grep -E "^ERR|^OK|WT=[^o]|NM=[1-9]"
rm -r "$T"
"$B" -b --factory-startup --python finish_pet.py -- pet_comet_fennec_hi.glb pet_comet_fennec.glb pet_comet_fennec 5200 2>&1 | grep -E "Error|Traceback|FINISHED|line"
"$B" -b --factory-startup --python render_glb.py -- ../renders/sample front34,front,side,back34 700 pet_comet_fennec_sculta.glb pet_comet_fennec.glb 2>&1 | grep -E "Error|Traceback|RENDERED|line"
