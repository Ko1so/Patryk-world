"""Headless turntable renderer that approximates how a GLB reads in Roblox (SmoothPlastic / Neon / Glass).

  blender -b --factory-startup --python render_glb.py -- <out-dir> <views> <size> <job> [<job> ...]
  views: comma list of front34,front,side,back34,top34      job: path.glb[@prefix][=outname]
  @prefix renders only the nodes whose name starts with prefix (one model out of a pack).
Space-pack GLBs (white + AO vertex colour) get their slot colours from scripts/space_pack/models_*.py.
Front of a model is glTF -Z = Blender +Y.
"""
import math
import sys
from pathlib import Path

sys.dont_write_bytecode = True
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT, VIEWS, SIZE, JOBS = Path(args[0]).resolve(), args[1].split(","), int(args[2]), args[3:]
OUT.mkdir(parents=True, exist_ok=True)
AIM = {"front34": (0.55, 1.0, 0.30), "front": (0, 1, 0.12), "side": (1, 0.05, 0.12), "back34": (-0.6, -1.0, 0.35),
       "top34": (0.5, 0.9, 0.9)}
SLOT_COLOURS = {}
try:
    here = Path(__file__).resolve().parents[4] / "scripts/space_pack"
    sys.path.insert(0, str(here))
    import models_a, models_b
    for model, parts in {**models_a.MODELS, **models_b.MODELS}.items():
        for slot, _, rgb in parts:
            SLOT_COLOURS[f"{model}__{slot}"] = rgb
except Exception as err:  # the sample renders do not need the tables
    print("no space_pack tables", err)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 32
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.view_settings.view_transform = "Standard"
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.42, 0.55, 0.78, 1)
bg.inputs["Strength"].default_value = 0.75
for energy, rot in ((3.0, (50, 0, 150)), (0.7, (60, 0, -120))):
    lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    lamp.data.energy = energy
    lamp.data.angle = 0.15
    lamp.rotation_euler = [math.radians(a) for a in rot]
    scene.collection.objects.link(lamp)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens = 70
scene.collection.objects.link(cam)
scene.camera = cam


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(obj, slot, rgb):
    mat = bpy.data.materials.new(slot)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    colour = (*[lin(c) for c in rgb], 1)
    bsdf.inputs["Base Color"].default_value = colour
    if obj.data.color_attributes:
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = obj.data.color_attributes[0].name
        mix = nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs["Factor"].default_value = 1
        socks = [s for s in mix.inputs if s.type == "RGBA"]
        socks[0].default_value = colour
        links.new(attr.outputs["Color"], socks[1])
        links.new(next(s for s in mix.outputs if s.type == "RGBA"), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.08 if slot in ("dark", "glass", "shine", "eye") else 0.42
    if slot == "metal":
        bsdf.inputs["Metallic"].default_value = 0.7
        bsdf.inputs["Roughness"].default_value = 0.3
    if slot == "glow":
        bsdf.inputs["Emission Color"].default_value = colour
        bsdf.inputs["Emission Strength"].default_value = 1.2
    if slot == "glass":
        bsdf.inputs["Alpha"].default_value = 0.78
        mat.surface_render_method = "BLENDED"
    obj.data.materials.clear()
    obj.data.materials.append(mat)


for job in JOBS:
    path, _, name = job.partition("=")
    path, _, prefix = path.partition("@")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = []
    for obj in new:
        if obj.type != "MESH":
            continue
        if prefix and not obj.name.startswith(prefix + "__"):
            obj.hide_render = True
            continue
        meshes.append(obj)
        if obj.name in SLOT_COLOURS:
            material(obj, obj.name.split("__")[1], SLOT_COLOURS[obj.name])
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    low = Vector([min(p[i] for p in pts) for i in range(3)])
    high = Vector([max(p[i] for p in pts) for i in range(3)])
    mid, diag = (low + high) / 2, (high - low).length
    for view in VIEWS:
        aim = Vector(AIM[view]).normalized()
        cam.location = mid + aim * diag * 2.25
        cam.rotation_euler = (-aim).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_end = diag * 10
        scene.render.filepath = str(OUT / f"{name or prefix or Path(path).stem}_{view}.png")
        bpy.ops.render.render(write_still=True)
    for obj in new:
        bpy.data.objects.remove(obj)
print("RENDERED", len(JOBS))
