"""Blender side of look.py. Job: { meshes, size, views, out, models: [ {name, meshes: [...], low, high, frame?, coat?, finishes?} ] }"""
import json
import math
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
from mathutils import Vector

import bl_scene

# Direction from the model to the camera, Roblox axes (front = -Z)
VIEWS = {"front34": (-0.55, 0.32, -1), "front": (0, 0.12, -1), "side": (-1, 0.12, -0.03), "back34": (0.6, 0.38, 1)}
FOV = 24

job = json.loads(Path(sys.argv[-1]).read_text(encoding="utf-8"))
scene = bl_scene.reset(job["size"], job["size"], 24, True)
bl_scene.set_light((0.66, 0.67, 0.72), 2.1, (-0.5, 0.9, -0.75))
library = bl_scene.load_meshes(job["meshes"])
for model in job["models"]:
    objs, coat = [], []
    for name in model["meshes"]:
        info = library[name]
        obj = bpy.data.objects.new(name, info["mesh"])
        scene.collection.objects.link(obj)
        bl_scene.place(obj, (*info["offset"], 1, 0, 0, 0, 1, 0, 0, 0, 1), info["size"], info["color"],
                       0.65 if info["kind"] == "glass" else 1, info["kind"] == "glow")
        objs.append(obj)
        if name in model.get("coat", ()):
            coat.append((obj, info))
    low, high = Vector(model["low"]), Vector(model["high"])
    middle = (low + high) / 2
    reach = model.get("frame") or (high - low).length
    finishes = model.get("finishes", {})
    for view in [*job["views"], *finishes]:
        if view in finishes:
            look = finishes[view]
            for obj, info in coat:
                obj.material_slots[0].link = "OBJECT"
                obj.material_slots[0].material = bl_scene.material(look["kind"])
                bl_scene.place(obj, (*info["offset"], 1, 0, 0, 0, 1, 0, 0, 0, 1), info["size"], look["color"], 1, look["kind"] == "Neon")
        way = Vector(VIEWS.get(view, VIEWS["front34"])).normalized()
        eye = middle + way * reach * 0.5 / math.tan(math.radians(FOV / 2)) * 1.02
        back = way
        right = Vector((0, 1, 0)).cross(back).normalized()
        up = back.cross(right)
        bl_scene.aim((*eye, right.x, up.x, back.x, right.y, up.y, back.y, right.z, up.z, back.z), FOV)
        bl_scene.shoot(f"{job['out']}/{model['name']}_{view}.npy", {"Bloom": 0.2})
    for obj in objs:
        bpy.data.objects.remove(obj)
print("@@ rendered", len(job["models"]) * len(job["views"]))
