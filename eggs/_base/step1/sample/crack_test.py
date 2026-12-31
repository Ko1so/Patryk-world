"""Renders the crack stages of a fractured egg: blender -b --factory-startup --python crack_test.py -- <shards.glb> <out dir>"""
import math
import runpy
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

glb, out = sys.argv[sys.argv.index("--") + 1:]
here = Path(__file__).resolve().parent
S = 0.28
# stage -> (share of shards that are loose, push in studs, tilt in degrees)
STAGES = {"0_whole": (0, 0, 0), "1_hairline": (0.35, 0.05, 1.5), "2_cracked": (0.7, 0.12, 4), "3_bulging": (1, 0.24, 7), "4_burst": (1, 1.15, 38)}
jobs = []
for stage, (share, push, tilt) in STAGES.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(glb).resolve()))
    shards = {}
    for obj in bpy.context.scene.objects:
        part = obj.name.split("__")[1]
        if part != "core":
            shards.setdefault(part, []).append(obj)
    centre = Vector((0, 0, 1.65 * S))
    mids = {}
    for part, objs in shards.items():
        pts = [v.co for o in objs for v in o.data.vertices]
        mids[part] = sum(pts, Vector()) / len(pts)
    # shards in front and near the middle loosen first: that is where the player looks
    order = sorted(shards, key=lambda p: (mids[p] - centre).normalized().dot(Vector((0.35, 0.9, 0.25))), reverse=True)
    for i, part in enumerate(order):
        if i >= share * len(order):
            continue
        ease = 1 - 0.5 * i / len(order)
        axis = (mids[part] - centre).normalized()
        spin = axis.cross(Vector((0, 0, 1)) if i % 2 else Vector((1, 0, 0))).normalized()
        move = Matrix.Translation(mids[part] + axis * push * S * ease) @ Matrix.Rotation(math.radians(tilt * ease), 4, spin) @ Matrix.Translation(-mids[part])
        for obj in shards[part]:
            obj.data.transform(move)
    path = Path(out).resolve() / f"crack_{stage}.glb"
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True)
    jobs.append(str(path))
sys.argv = [sys.argv[0], "--", out, "front34", "600", *jobs]
runpy.run_path(str(here / "render_glb.py"), run_name="__main__")
