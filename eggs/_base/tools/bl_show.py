"""Blender side of preview.py and motion.py. Job: { meshes, frames (json file), width, height, samples, out, ambient,
sun_power, sun, hide_dome? }. Frames as written by lune/recorder.luau."""
import json
import math
import sys
import time
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import numpy as np
from mathutils import Matrix, Vector

import bl_scene

CELLS = {"Glow": 0, "Spark": 1, "Smoke": 2, "Fire": 3, "Ray": 4}
CELL = 96
SHAPES = ("Ball", "Block", "Cylinder", "Wedge")
# "part:Ball": a part of an egg or pet as the game builds it today. Its ball fills the whole size, whatever the sides are
PART = "part:"
NO_SHADOW = ("glow", "glass", "sky", "Neon", "Glass")
# Light of the lobby (VisualAtmosphereController.luau) and a stand-in for its sky: height, colour
PLAZA = dict(ClockTime=15.7, SunPower=2.3, Ambient=[155 / 255, 182 / 255, 220 / 255])
PLAZA_SKY = ((0, (0.80, 0.88, 0.93)), (0.06, (0.70, 0.84, 0.95)), (0.3, (0.42, 0.68, 0.94)), (1, (0.22, 0.46, 0.84)))
NIGHT = 0.88            # HatchStage.luau


def atlas():
    """Stand-ins for the particle textures of Roblox, side by side in one picture"""
    axis = (np.arange(CELL) + 0.5) / CELL * 2 - 1
    x, y = np.meshgrid(axis, axis)
    r = np.sqrt(x * x + y * y)
    edge = np.clip((1 - r) / 0.15, 0, 1)
    glow = np.clip(1 - r, 0, 1) ** 1.7
    rays = 0.05 / (np.abs(x) + 0.05) * np.clip(1 - np.abs(y), 0, 1) ** 1.5 + 0.05 / (np.abs(y) + 0.05) * np.clip(1 - np.abs(x), 0, 1) ** 1.5
    spark = np.clip(rays * 0.75 + np.clip(1 - r * 1.8, 0, 1) ** 2, 0, 1) * np.clip((1 - np.maximum(np.abs(x), np.abs(y))) / 0.1, 0, 1)
    smoke, fire = np.zeros_like(x), np.zeros_like(x)
    rng = np.random.default_rng(3)
    for _ in range(26):
        a, d, s = rng.uniform(0, 6.283), rng.uniform(0, 0.45), rng.uniform(0.18, 0.34)
        smoke += 0.33 * np.exp(-((x - d * math.cos(a)) ** 2 + (y - d * math.sin(a)) ** 2) / (s * s))
    for _ in range(16):
        a, d, s = rng.uniform(0, 6.283), rng.uniform(0, 0.4), rng.uniform(0.12, 0.26)
        fire += 0.5 * np.exp(-((x - d * math.cos(a)) ** 2 + (y - d * math.sin(a)) ** 2) / (s * s))
    ray = np.exp(-(x / 0.42) ** 2) * np.clip((1 - np.abs(x)) / 0.2, 0, 1)
    row = np.concatenate([glow, spark, np.clip(smoke, 0, 1) * edge, np.clip(fire, 0, 1) * edge, ray], axis=1)
    image = bpy.data.images.new("atlas", row.shape[1], row.shape[0], float_buffer=True, is_data=True)
    rgba = np.ones((*row.shape, 4), "f4")
    rgba[:, :, :3] = row[:, :, None]
    image.pixels.foreach_set(rgba.ravel())
    image.update()
    return image


def real_sky():
    """The camera sees the sky of the game wherever no dome is; the light still comes from set_light()"""
    tree = bpy.context.scene.world.node_tree
    nodes, links = tree.nodes, tree.links
    out = next(n for n in nodes if n.type == "OUTPUT_WORLD")
    light = next(n for n in nodes if n.type == "BACKGROUND")
    picture = nodes.new("ShaderNodeEmission")
    ramp, split, where, path, mix = (nodes.new("ShaderNode" + n) for n in ("ValToRGB", "SeparateXYZ", "TexCoord", "LightPath", "MixShader"))
    while len(ramp.color_ramp.elements) < len(PLAZA_SKY):
        ramp.color_ramp.elements.new(0.5)
    for element, (at, color) in zip(ramp.color_ramp.elements, PLAZA_SKY):
        element.position, element.color = at, (*[float(v) for v in bl_scene.lin(color)], 1)
    links.new(where.outputs["Generated"], split.inputs[0])
    links.new(split.outputs["Y"], ramp.inputs[0])
    links.new(ramp.outputs[0], picture.inputs["Color"])
    links.new(path.outputs["Is Camera Ray"], mix.inputs[0])
    links.new(light.outputs[0], mix.inputs[1])
    links.new(picture.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    return picture


def light_up(sun, sky):
    """Light of one frame, mixed from the show's and the game's as HatchStage.luau does it"""
    real, power = min(max(sun["Real"], 0), 1), 1 - NIGHT * min(max(sun["Dim"], 0), 1)
    clock = sun["ClockTime"] + (PLAZA["ClockTime"] - sun["ClockTime"]) * real
    bright = (sun["SunPower"] + (PLAZA["SunPower"] - sun["SunPower"]) * real) * power
    ambient = [(a + (b - a) * real) * power for a, b in zip(sun["Ambient"], PLAZA["Ambient"])]
    bl_scene.set_light(ambient, bright, bl_scene.sun_direction(clock))
    sky.inputs["Strength"].default_value = 1 - (1 - power) * 0.9


def sprites(frame, material):
    """All particles and light shafts of a frame as one mesh, far ones first"""
    m = frame["Camera"]
    eye, right, up = np.array(m[:3]), np.array([m[3], m[6], m[9]]), np.array([m[4], m[7], m[10]])
    back = np.array([m[5], m[8], m[11]])
    quads = []
    for x, y, z, size, turn, color, alpha, texture, light in frame["Particles"]:
        at, a = np.array([x, y, z]), math.radians(turn)
        depth = -np.dot(at - eye, back)
        if depth < 0.1:
            continue
        u = (right * math.cos(a) + up * math.sin(a)) * size / 2
        v = (up * math.cos(a) - right * math.sin(a)) * size / 2
        shine = bl_scene.lin(color) * alpha * (light + (1 - light) * 0.9)
        paint = [(*shine, alpha * (1 - light))] * 4
        quads.append((depth, [at - u - v, at + u - v, at + u + v, at - u + v], CELLS.get(texture, 0), (0, 1), paint))
    for ray in frame["Rays"]:
        c = ray["CF"]
        base = np.array(c[:3])
        side, high = np.array([c[3], c[6], c[9]]), np.array([c[4], c[7], c[10]])
        color = bl_scene.lin(ray["Color"])
        for i in range(1, ray["Count"] + 1):
            angle = ray["Turn"] + i / ray["Count"] * math.pi * 2
            way = high * math.cos(angle) - side * math.sin(angle)
            across = np.cross(way, eye - (base + way * ray["Length"] / 2))
            across /= max(np.linalg.norm(across), 1e-6)
            steps = [(0, ray["Power"] * 0.8), (0.5, ray["Power"] * 0.4), (1, 0)]
            for (f0, a0), (f1, a1) in zip(steps, steps[1:]):
                p0, p1 = base + way * ray["Length"] * f0, base + way * ray["Length"] * f1
                w0, w1 = (ray["Width"] * (0.15 + 0.85 * f) / 2 for f in (f0, f1))
                paint = [(*(color * a), 0) for a in (a0, a0, a1, a1)]
                quads.append((-np.dot((p0 + p1) / 2 - eye, back), [p0 - across * w0, p0 + across * w0, p1 + across * w1, p1 - across * w1],
                              CELLS["Ray"], (0.45, 0.55), paint))
    if not quads:
        return None
    quads.sort(key=lambda q: -q[0])
    count = len(quads)
    mesh = bpy.data.meshes.new("sprites")
    mesh.vertices.add(count * 4)
    mesh.vertices.foreach_set("co", np.array([p for q in quads for p in q[1]], "f4").ravel())
    mesh.loops.add(count * 4)
    mesh.loops.foreach_set("vertex_index", np.arange(count * 4, dtype="i4"))
    mesh.polygons.add(count)
    mesh.polygons.foreach_set("loop_start", np.arange(count, dtype="i4") * 4)
    mesh.update(calc_edges=True)
    uv, pad = [], 1 / CELL
    for _, _, cell, (v0, v1), _ in quads:
        a, b = (cell + pad) / len(CELLS), (cell + 1 - pad) / len(CELLS)
        uv += [(a, v0), (b, v0), (b, v1), (a, v1)]
    mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uv, "f4").ravel())
    mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array([c for q in quads for c in q[4]], "f4").ravel())
    mesh.materials.append(material)
    obj = bpy.data.objects.new("sprites", mesh)
    obj.visible_shadow = False
    bpy.context.scene.collection.objects.link(obj)
    return obj


job = json.loads(Path(sys.argv[-1]).read_text(encoding="utf-8"))
frames = json.loads(Path(job["frames"]).read_text(encoding="utf-8"))["Frames"]
scene = bl_scene.reset(job["width"], job["height"], job["samples"])
scene.camera.data.sensor_fit = "VERTICAL"
bl_scene.set_light(job["ambient"], job["sun_power"], job["sun"])
library = bl_scene.load_meshes(job["meshes"])
sky = real_sky()
# A sky that comes as a bubble is seen from the inside only, as in the game
bl_scene.material("sky").use_backface_culling = True
bl_scene.material("sky", True).use_backface_culling = True
sprite_material = bl_scene.sprite_material(atlas())
pool, lamps, unknown = {}, [], set()


def template(name, kind):
    if name in library:
        return library[name]["mesh"]
    plain = name.removeprefix(PART).replace("Mesh", "Ball") if name.startswith(PART) else name
    shape = plain if plain in SHAPES else ("Ring" if name == "missing_ring" else "Block")
    key = f"{shape}/{kind}"
    if key not in library:
        mesh = bl_scene.primitive("Block" if shape == "Ring" else shape)
        if shape == "Ring":
            n = 40
            pos = [(math.cos(i / n * 2 * math.pi) * r / 2, 0, math.sin(i / n * 2 * math.pi) * r / 2) for r in (0.86, 1) for i in range(n)]
            tri = [t for i in range(n) for t in ((i, n + (i + 1) % n, n + i), (i, (i + 1) % n, n + (i + 1) % n))]
            mesh = bl_scene.make_mesh("ring", pos, tri + [t[::-1] for t in tri])
        mesh.materials.append(bl_scene.material(kind))
        library[key] = {"mesh": mesh}
        if plain not in SHAPES and not name.startswith("missing"):
            unknown.add(name)
    return library[key]["mesh"]


begin = time.time()
for index, frame in enumerate(frames):
    used = {}
    if frame.get("Sun"):
        light_up(frame["Sun"], sky)
    for name, kind, cf, size, color, alpha in frame["Items"]:
        if kind == "sky" and job.get("hide_dome"):
            continue
        if name == "Ball":  # Roblox draws a ball with the shortest side
            size = [min(size)] * 3
        elif name in ("Cylinder", PART + "Cylinder"):
            size = [size[0], min(size[1:]), min(size[1:])]
        key = (name, kind)
        spare = pool.setdefault(key, [])
        at = used.get(key, 0)
        used[key] = at + 1
        if at >= len(spare):
            obj = bpy.data.objects.new(name, template(name, kind))
            scene.collection.objects.link(obj)
            obj.visible_shadow = kind not in NO_SHADOW
            obj.material_slots[0].link = "OBJECT"
            spare.append(obj)
        obj = spare[at]
        obj.hide_render = False
        coat = bl_scene.material(kind, alpha > 0.02)
        if obj.material_slots[0].material != coat:
            obj.material_slots[0].material = coat
        bl_scene.place(obj, cf, size, color, 1 - alpha, kind in ("glow", "Neon"))
    for key, spare in pool.items():
        for obj in spare[used.get(key, 0):]:
            obj.hide_render = True
    while len(lamps) < len(frame["Lights"]):
        lamp = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "POINT"))
        lamp.data.use_shadow = False
        lamp.data.shadow_soft_size = 0.3
        lamp.data.use_custom_distance = True
        scene.collection.objects.link(lamp)
        lamps.append(lamp)
    for i, lamp in enumerate(lamps):
        lamp.hide_render = i >= len(frame["Lights"])
        if not lamp.hide_render:
            at, color, power, reach = frame["Lights"][i]
            lamp.matrix_world = Matrix.Translation(at)
            lamp.data.color = [float(v) for v in bl_scene.lin(color)]
            lamp.data.energy = bl_scene.LIGHT_GAIN * power * (reach / 14) ** 2
            lamp.data.cutoff_distance = reach
    bl_scene.aim(frame["Camera"], frame["Fov"])
    cloud = sprites(frame, sprite_material)
    bl_scene.shoot(f"{job['out']}/frame_{index:03d}.npy", frame.get("Look"), frame.get("Flash"))
    if cloud:
        bpy.data.meshes.remove(cloud.data)
for name in sorted(unknown):
    print("@@ no mesh for", name)
print(f"@@ rendered {len(frames)} frames in {time.time() - begin:.1f} s")
