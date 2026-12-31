"""Blender side of build.py. Job: { "models": [ {kind, name, src, out, budget, shade, ...} ] }"""
import json
import sys
import time
import traceback
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bl_finish
import bl_fracture

LIMIT = bl_fracture.SHARDS_MAX


def shards_of(objs, model):
    """-> (finished egg, its shards, open edges); breaks a lighter shell when the shards get too heavy"""
    if model.get("shards_src"):
        return objs, *bl_fracture.adopt(objs, model)
    for attempt in range(3):
        pieces, leaks = bl_fracture.fracture(objs, model)
        count = sum(bl_finish.tris(o.data) for o in pieces)
        if count <= LIMIT or attempt == 2:
            return objs, pieces, leaks
        shell = sum(bl_finish.tris(o.data) for n, o in objs.items() if bl_finish.is_riding(n, model["name"]))
        model["shell_max"] = shell * LIMIT / count * 0.97
        print(f"@@ NOTE {model['name']}: {count} triangles in the shards, making the shell lighter ({shell} -> {model['shell_max']:.0f})")
        objs = bl_finish.finish(model)


job = json.loads(Path(sys.argv[-1]).read_text(encoding="utf-8"))
for model in job["models"]:
    begin = time.time()
    try:
        objs, pieces = bl_finish.finish(model), None
        if model.get("shards_out"):
            objs, pieces, leaks = shards_of(objs, model)
        for name, obj in objs.items():
            bad = bl_finish.open_edges(obj.data)
            if bad:
                print(f"@@ OPEN {model['name']} {name.split('__', 1)[-1]} {bad}")
        bl_finish.export(model["out"], objs.values())
        if pieces:
            bl_finish.export(model["shards_out"], pieces)
            if leaks:
                print(f"@@ OPEN {model['shards_name']} all {leaks}")
        print(f"@@ DONE {model['name']} {time.time() - begin:.1f}")
    except Exception as err:
        line = traceback.extract_tb(err.__traceback__)[-1]
        print(f"@@ FAIL {model['name']} {type(err).__name__}: {err} ({Path(line.filename).name}:{line.lineno})")
