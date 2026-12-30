"""Blender finishing for the Space Egg packs (run headless, never in the user's open Blender).

  blender -b --factory-startup --python scripts/space_pack/finish_packs.py -- <preview-dir> [model-filter]

Per model: fuse organic bodies into one smooth skin, bake ambient occlusion into vertex colours, reduce to
budget, and render a front preview. Without a filter it then writes assets/models/space/packs/space_pack_<rarity>.glb
with one mesh per material slot, named <model>__<slot>.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import models_a  # noqa: E402
import models_b  # noqa: E402

ROOT = HERE.parents[1]
SRC = ROOT / "assets/models/space"
PACKS = SRC / "packs"
MODELS = {**models_a.MODELS, **models_b.MODELS}
AREAS = {
    "stellar": ["gummy_bear", "donut_snail", "cupcake_cat"],
    "glacial": ["frost_penguin", "ice_seal", "snow_yeti"],
    "toxic": ["slime_blob", "mutant_frog", "acid_axolotl"],
    "neon": ["pixel_robot", "disco_dog", "arcade_dino"],
    "infernal": ["baby_dragon", "magma_golem", "phoenix_chick"],
    "abyssal": ["baby_kraken", "space_whale", "angler_fish"],
    "chrono": ["clockwork_owl", "gear_turtle", "hourglass_fox"],
    "void": ["void_cat", "shadow_serpent", "eclipse_moth"],
    "divine": ["star_unicorn", "cherub_lamb", "sun_lion"],
    "patrik": ["patrik_emperor", "cabbage_titan", "sofa_patrik"],
}
# Bodies whose separate balls should read as one soft skin. Boxy, rocky and thin-winged ones stay crisp.
FUSE = {
    "gummy_bear", "cupcake_cat", "frost_penguin", "ice_seal", "snow_yeti", "slime_blob", "mutant_frog",
    "acid_axolotl", "disco_dog", "baby_dragon", "phoenix_chick", "baby_kraken", "space_whale", "clockwork_owl",
    "gear_turtle", "hourglass_fox", "void_cat", "shadow_serpent", "star_unicorn", "sun_lion",
}
TRI_BUDGET = {"pet": 2700, "egg": 5200, "area": 6500}
SLOT_CAP = 3000
SKIN_TRIS = 1300

args = sys.argv[sys.argv.index("--") + 1:]
PREVIEW = Path(args[0])
FILTER = args[1] if len(args) > 1 else ""


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def apply_mod(obj, kind, **props):
    mod = obj.modifiers.new(kind, kind)
    for key, value in props.items():
        setattr(mod, key, value)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def import_model(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(SRC / f"{name}.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    for obj in meshes:
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = world
    for obj in new:
        if obj.type != "MESH":
            bpy.data.objects.remove(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    slots = {}
    for obj in meshes:
        slot = obj.name.split(".")[0]
        slot = slot if slot in dict((s, 1) for s, _, _ in MODELS[name]) else obj.data.materials[0].name.split(".")[0]
        slots[slot] = obj
    assert len(slots) == len(MODELS[name]), (name, [o.name for o in meshes])
    return slots


def finish(name):
    kind, label = name.split("_", 1)
    slots = import_model(name)
    colours = {slot: rgb for slot, _, rgb in MODELS[name]}
    for obj in slots.values():
        apply_mod(obj, "WELD", merge_threshold=0.0004)
    skin = "body" if "body" in slots else "glass"
    if label in FUSE:
        body = slots[skin]
        apply_mod(body, "REMESH", mode="VOXEL", voxel_size=0.018, use_smooth_shade=True)
        apply_mod(body, "SMOOTH", factor=0.5, iterations=7)
        if "belly" in slots:  # lift the patch off the smoothed skin so its outline stays clean
            slots["belly"].data.transform(Matrix.Translation((0, 0.014, 0)))
    total = sum(tris(o) for o in slots.values())
    fused = tris(slots[skin]) if label in FUSE else 0
    # The fused skin is very dense, so it gets its own target; the rest shares what is left of the budget.
    if fused:
        apply_mod(slots[skin], "DECIMATE", ratio=min(1, SKIN_TRIS / fused))
        total = total - fused + SKIN_TRIS
    for slot, obj in slots.items():
        count = tris(obj)
        ratio = min(1, TRI_BUDGET[kind] / total, SLOT_CAP / count)
        if ratio < 0.97 and count > 220 and not (fused and slot == skin):
            apply_mod(obj, "DECIMATE", ratio=ratio)
    for obj in slots.values():
        obj.data.shade_smooth()
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
    floor = min(v.co.z for o in slots.values() for v in o.data.vertices)
    for obj in slots.values():
        obj.data.transform(Matrix.Translation((0, 0, -floor)))
    bake(slots, colours, kind)
    for slot, obj in slots.items():
        obj.name = f"{name}__{slot}"
        obj.data.name = obj.name
    return slots


DIRS = []
for i in range(28):
    z = 1 - (2 * i + 1) / 28
    r, a = math.sqrt(1 - z * z), i * math.pi * (3 - math.sqrt(5))
    DIRS.append(Vector((r * math.cos(a), r * math.sin(a), z)))


def bake(slots, colours, kind):
    verts, faces = [], []
    for obj in slots.values():
        base = len(verts)
        verts += [v.co.copy() for v in obj.data.vertices]
        faces += [[base + i for i in p.vertices] for p in obj.data.polygons]
    tree = BVHTree.FromPolygons(verts, faces)
    low, high = min(v.z for v in verts), max(v.z for v in verts)
    reach = (high - low) * 0.22
    for slot, obj in slots.items():
        mesh = obj.data
        for layer in list(mesh.color_attributes):
            mesh.color_attributes.remove(layer)
        shade = mesh.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
        show = mesh.color_attributes.new("Preview", "BYTE_COLOR", "CORNER")
        values = []
        for v in mesh.vertices:
            hit = lit = 0
            for d in DIRS:
                if d.dot(v.normal) > 0.15:
                    lit += 1
                    if tree.ray_cast(v.co + v.normal * 0.006, d, reach)[0]:
                        hit += 1
            open_sky = 1 - hit / max(lit, 1)
            height = (v.co.z - low) / max(high - low, 1e-4)
            value = (0.62 + 0.38 * open_sky) * (0.86 + 0.14 * height)
            values.append(1.0 if slot in ("glow", "shine") else value)
        r, g, b = colours[slot]
        for loop in mesh.loops:
            k = values[loop.vertex_index]
            shade.data[loop.index].color = (k, k, k, 1)
            show.data[loop.index].color = (r * k, g * k, b * k, 1)


def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light, shading.color_type = "STUDIO", "VERTEX"
    shading.show_shadows = shading.show_cavity = False
    scene.render.resolution_x = scene.render.resolution_y = 420
    scene.view_settings.view_transform = "Standard"
    scene.world = scene.world or bpy.data.worlds.new("w")
    scene.world.color = (0.55, 0.6, 0.75)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    return scene, cam


def preview(name, slots, scene, cam):
    points = [v.co for o in slots.values() for v in o.data.vertices]
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    mid = (low + high) / 2
    aim = Vector((0.5, 1.0, 0.28)).normalized()
    cam.location = mid + aim * (high - low).length * 3
    cam.rotation_euler = (-aim).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = (high - low).length * 0.95
    cam.data.clip_end = 5000
    for obj in slots.values():
        obj.data.color_attributes.active_color = obj.data.color_attributes["Preview"]
    scene.render.filepath = str(PREVIEW / f"{name}.png")
    bpy.ops.render.render(write_still=True)


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
scene, cam = setup_render()
PACKS.mkdir(parents=True, exist_ok=True)
PREVIEW.mkdir(parents=True, exist_ok=True)
for area, pets in AREAS.items():
    pack = []
    for name in [f"pet_{p}" for p in pets] + [f"egg_{area}", f"area_{area}"]:
        if FILTER and FILTER not in name:
            continue
        slots = finish(name)
        preview(name, slots, scene, cam)
        counts = {s: tris(o) for s, o in slots.items()}
        print("DONE", name, sum(counts.values()), max(counts.values()))
        for obj in slots.values():
            obj.hide_render = True
            pack.append(obj)
    if FILTER:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for obj in pack:
        obj.data.color_attributes.remove(obj.data.color_attributes["Preview"])
        obj.data.color_attributes.active_color = obj.data.color_attributes["Color"]
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(PACKS / f"space_pack_{area}.glb"), export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
    )
