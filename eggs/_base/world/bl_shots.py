"""Blender side of shots.py. Job: { meshes, out, scenes: [ {name, size, eye, target, fov, up?, back, ambient, sun, sun_way, items: [...]} ] }"""
import json
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import bl_scene  # noqa: E402

job = json.loads(Path(sys.argv[-1]).read_text(encoding="utf-8"))
scene = bl_scene.reset(100, 100, job.get("samples", 16), True)
library = bl_scene.load_meshes(job["meshes"])
for shot in job["scenes"]:
    scene.render.resolution_x, scene.render.resolution_y = shot["size"]
    bl_scene.set_light(shot["ambient"], shot["sun"], shot["sun_way"])
    objs = []
    for item in shot["items"]:
        info = library[item["mesh"]]
        obj = bpy.data.objects.new(item["mesh"], info["mesh"])
        scene.collection.objects.link(obj)
        glow = info["kind"] == "glow"
        bl_scene.place(obj, item["cf"], item["size"], item["color"], item.get("alpha", 0.45 if info["kind"] == "glass" else 1), glow)
        obj.visible_shadow = info["kind"] in ("skin", "metal")
        objs.append(obj)
    eye, target = Vector(shot["eye"]), Vector(shot["target"])
    back = (eye - target).normalized()
    right = Vector(shot.get("up", (0, 1, 0))).cross(back).normalized()
    up = back.cross(right)
    bl_scene.aim((*eye, right.x, up.x, back.x, right.y, up.y, back.y, right.z, up.z, back.z), shot["fov"])
    bl_scene.shoot(f"{job['out']}/{shot['name']}.npy", {"Bloom": shot.get("bloom", 0.35)})
    for obj in objs:
        bpy.data.objects.remove(obj)
print("@@ rendered", len(job["scenes"]))
