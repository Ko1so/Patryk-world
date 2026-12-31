"""Blender side of the render tools: a scene that looks like Roblox.

Everything is in Roblox coordinates (studs, +Y up, -Z = front), nothing is converted: Blender does not care which axis
is up, so nothing can get mirrored on the way. Colours come in as sRGB 0..1 and are shown as the game shows them:
sun x colour + ambient x colour, Neon unlit. Tune the numbers below when a Studio picture shows a difference.
"""
import json
import math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

SUN_GAIN = 0.33        # light on a surface facing the sun per point of Lighting.Brightness (1 = its own colour)
LIGHT_GAIN = 260.0     # Blender watts for a PointLight of Brightness 1 and Range 14
BLOOM_START = 1.0
# On-screen brightness of Neon against the set value (HatchConfig.luau)
NEON_IN = [0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.52]
NEON_OUT = [0, 0.005, 0.047, 0.125, 0.208, 0.306, 0.427, 0.584, 0.753, 0.93, 1.0]
NEON_BOOST = 1.12      # HatchStage.luau: glow parts are set a bit brighter than wanted
GLASS_KINDS = ("glass", "Glass", "Ice")
_materials = {}


def lin(c):
    c = np.asarray(c, "f8")
    return np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.maximum(c, 0)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * np.power(np.maximum(c, 1e-9), 1 / 2.4) - 0.055)


def neon(color):
    """Wanted colour of a glow part -> what the game shows (sRGB, may pass 1)"""
    value = np.interp(color, NEON_OUT, NEON_IN) * NEON_BOOST
    return np.where(value > 0.52, 1 + (value - 0.52) * 2.5, np.interp(value, NEON_IN, NEON_OUT))


def reset(width, height, samples=16, transparent=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = samples
    for name, value in (("use_shadows", True), ("shadow_ray_count", 1), ("shadow_step_count", 4), ("use_raytracing", False),
                        ("use_gtao", False)):
        if hasattr(scene.eevee, name):
            setattr(scene.eevee, name, value)
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = transparent
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.render.use_compositing = scene.render.use_sequencer = False
    world = bpy.data.worlds.new("world")
    scene.world = world
    world.use_nodes = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.clip_start, cam.data.clip_end = 0.05, 2000
    cam.data.sensor_fit = "VERTICAL"
    scene.collection.objects.link(cam)
    scene.camera = cam
    return scene


def set_light(ambient, sun_power, sun_direction):
    """ambient: sRGB. sun_direction: from the stage to the sun."""
    scene = bpy.context.scene
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (*[float(v) for v in lin(ambient)], 1)
    background.inputs["Strength"].default_value = 1
    lamp = bpy.data.objects.get("sun") or bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    if lamp.name not in scene.collection.objects:
        scene.collection.objects.link(lamp)
    lamp.data.energy = math.pi * SUN_GAIN * sun_power
    lamp.data.angle = 0.03
    lamp.rotation_euler = Vector(sun_direction).to_track_quat("Z", "Y").to_euler()


def sun_direction(clock_time, latitude=0):
    """What Lighting:GetSunDirection() returns, by a formula from the DevForum (not checked in Studio)."""
    tilt, turn = math.radians(latitude - 23.5), math.radians((clock_time - 6) * 15)
    return Vector((math.cos(tilt) * math.cos(turn), math.cos(tilt) * math.sin(turn), math.sin(tilt)))


def material(kind, is_clear=False):
    """kind: skin, metal, glass, glow, sky or a block material. Colour = object colour x vertex colour, alpha = object alpha.
    is_clear: for parts one can see through (sorted and blended instead of dithered)."""
    is_clear = is_clear or kind in GLASS_KINDS
    if (kind, is_clear) in _materials:
        return _materials[kind, is_clear]
    mat = bpy.data.materials.new(kind)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    info = nodes.new("ShaderNodeObjectInfo")
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Col"
    mix = nodes.new("ShaderNodeVectorMath")
    mix.operation = "MULTIPLY"
    links.new(info.outputs["Color"], mix.inputs[0])
    links.new(paint.outputs["Color"], mix.inputs[1])
    if kind in ("glow", "sky", "Neon"):
        surface = nodes.new("ShaderNodeEmission")
        links.new(mix.outputs[0], surface.inputs["Color"])
    else:
        surface = nodes.new("ShaderNodeBsdfPrincipled")
        links.new(mix.outputs[0], surface.inputs["Base Color"])
        rough, metal, shine = {"metal": (0.28, 0.45, 0.5), "Metal": (0.28, 0.45, 0.5), "Foil": (0.18, 0.6, 0.6), "glass": (0.08, 0, 0.5),
                               "Glass": (0.08, 0, 0.5), "Ice": (0.15, 0, 0.5), "Sand": (0.95, 0, 0.05), "Wood": (0.8, 0, 0.1),
                               "Fabric": (1, 0, 0)}.get(kind, (0.45, 0, 0.28))
        surface.inputs["Roughness"].default_value = rough
        surface.inputs["Metallic"].default_value = metal
        surface.inputs["Specular IOR Level"].default_value = shine
    clear = nodes.new("ShaderNodeBsdfTransparent")
    blend = nodes.new("ShaderNodeMixShader")
    links.new(info.outputs["Alpha"], blend.inputs[0])
    links.new(clear.outputs[0], blend.inputs[1])
    links.new(surface.outputs[0], blend.inputs[2])
    links.new(blend.outputs[0], out.inputs["Surface"])
    mat.surface_render_method = "BLENDED" if is_clear else "DITHERED"
    mat.show_transparent_back = False
    mat.use_backface_culling = kind != "sky"
    _materials[kind, is_clear] = mat
    return mat


def sprite_material(image):
    """Particles and rays. Vertex colour = light to add, vertex alpha = how much of the background it hides."""
    mat = bpy.data.materials.new("sprite")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out, tex, paint = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeVertexColor")
    tex.image, tex.extension, paint.layer_name = image, "CLIP", "Col"
    light = nodes.new("ShaderNodeVectorMath")
    light.operation = "SCALE"
    links.new(paint.outputs["Color"], light.inputs[0])
    links.new(tex.outputs["Color"], light.inputs["Scale"])
    glow = nodes.new("ShaderNodeEmission")
    links.new(light.outputs[0], glow.inputs["Color"])
    hide = nodes.new("ShaderNodeMath")
    hide.operation = "MULTIPLY"
    links.new(paint.outputs["Alpha"], hide.inputs[0])
    links.new(tex.outputs["Color"], hide.inputs[1])
    keep = nodes.new("ShaderNodeMath")
    keep.operation = "SUBTRACT"
    keep.inputs[0].default_value = 1
    links.new(hide.outputs[0], keep.inputs[1])
    clear, add = nodes.new("ShaderNodeBsdfTransparent"), nodes.new("ShaderNodeAddShader")
    links.new(keep.outputs[0], clear.inputs["Color"])
    links.new(glow.outputs[0], add.inputs[0])
    links.new(clear.outputs[0], add.inputs[1])
    links.new(add.outputs[0], out.inputs["Surface"])
    mat.surface_render_method = "BLENDED"
    mat.show_transparent_back = True
    return mat


def make_mesh(name, pos, tri, nrm=None, col=None):
    mesh = bpy.data.meshes.new(name)
    mesh.vertices.add(len(pos))
    mesh.vertices.foreach_set("co", np.asarray(pos, "f4").ravel())
    mesh.loops.add(len(tri) * 3)
    mesh.loops.foreach_set("vertex_index", np.asarray(tri, "i4").ravel())
    mesh.polygons.add(len(tri))
    mesh.polygons.foreach_set("loop_start", np.arange(len(tri), dtype="i4") * 3)
    mesh.update(calc_edges=True)
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    rgba = np.ones((len(pos), 4), "f4")
    if col is not None:
        rgba[:, :3] = lin(col)
    layer.data.foreach_set("color", rgba.ravel())
    if nrm is not None:
        mesh.shade_smooth()
        # Blender takes a normal of another length for another direction
        nrm = np.asarray(nrm, "f8")
        nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=1), 1e-9)[:, None]
        mesh.normals_split_custom_set_from_vertices(nrm.tolist())
    return mesh


def load_meshes(path):
    """-> {name: dict(mesh, kind, color, size, offset)}; each mesh is a unit: scaled to size 1 on every axis"""
    data, out = np.load(path), {}
    for i, info in enumerate(json.loads(data["info"].tobytes())):
        size = np.maximum(np.array(info["size"]), 1e-4)
        nrm = data[f"nrm{i}"]
        col = data[f"col{i}"]
        if info["kind"] == "sky":  # packed as Neon set values
            col = np.interp(col, NEON_IN, NEON_OUT)
        elif info["kind"] == "glow":  # from_neon: painted glow (world/kit.py) holds shares of the brightest set value, 0.52
            col = np.interp(np.asarray(col) * 0.52, NEON_IN, NEON_OUT)
        mesh = make_mesh(info["name"], data[f"pos{i}"] / size, data[f"tri{i}"], nrm * size, col)
        mesh.materials.append(material(info["kind"]))
        out[info["name"]] = {**info, "mesh": mesh}
    return out


def primitive(shape):
    """Roblox parts of size 1: Ball, Block, Cylinder (along X), Wedge (high side at the back, +Z)"""
    if shape == "Ball":
        n, m = 24, 14
        pos = [(math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n) / 2, -math.cos(math.pi * j / m) / 2,
                math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n) / 2) for j in range(m + 1) for i in range(n)]
        tri = []
        for j in range(m):
            for i in range(n):
                a, b, c, d = j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i
                tri += [(a, c, b), (a, d, c)]
        return make_mesh(shape, pos, tri, np.array(pos) * 2)
    if shape == "Cylinder":
        n = 32
        ring = [(math.cos(2 * math.pi * i / n) / 2, math.sin(2 * math.pi * i / n) / 2) for i in range(n)]
        pos, nrm, tri = [], [], []
        for x in (-0.5, 0.5):
            pos += [(x, y, z) for y, z in ring]
            nrm += [(0, y * 2, z * 2) for y, z in ring]
        for i in range(n):
            j = (i + 1) % n
            tri += [(i, n + j, n + i), (i, j, n + j)]
        for x in (-0.5, 0.5):
            at = len(pos)
            pos += [(x, 0, 0)] + [(x, y, z) for y, z in ring]
            nrm += [(x * 2, 0, 0)] * (n + 1)
            for i in range(n):
                a, b = at + 1 + i, at + 1 + (i + 1) % n
                tri.append((at, a, b) if x > 0 else (at, b, a))
        return make_mesh(shape, pos, tri, nrm)
    if shape == "Wedge":
        faces = [[(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5)], [(-.5, -.5, .5), (.5, -.5, .5), (.5, .5, .5), (-.5, .5, .5)],
                 [(-.5, -.5, -.5), (-.5, .5, .5), (.5, .5, .5), (.5, -.5, -.5)], [(-.5, -.5, -.5), (-.5, -.5, .5), (-.5, .5, .5)],
                 [(.5, -.5, -.5), (.5, .5, .5), (.5, -.5, .5)]]
    else:
        s = 0.5
        faces = [[(-s, -s, -s), (s, -s, -s), (s, -s, s), (-s, -s, s)], [(-s, s, -s), (-s, s, s), (s, s, s), (s, s, -s)],
                 [(-s, -s, s), (s, -s, s), (s, s, s), (-s, s, s)], [(-s, -s, -s), (-s, s, -s), (s, s, -s), (s, -s, -s)],
                 [(-s, -s, -s), (-s, -s, s), (-s, s, s), (-s, s, -s)], [(s, -s, -s), (s, s, -s), (s, s, s), (s, -s, s)]]
    pos, nrm, tri = [], [], []
    for face in faces:
        at = len(pos)
        a, b, c = (Vector(p) for p in face[:3])
        n = (b - a).cross(c - a).normalized()
        pos += face
        nrm += [tuple(n)] * len(face)
        tri += [(at, at + i, at + i + 1) for i in range(1, len(face) - 1)]
    return make_mesh(shape, pos, tri, nrm)


def place(obj, cf, size, color, alpha=1.0, is_neon=False):
    """cf: 12 numbers as CFrame:GetComponents(). color: sRGB."""
    x, y, z, *r = cf
    obj.matrix_world = Matrix(((r[0] * size[0], r[1] * size[1], r[2] * size[2], x), (r[3] * size[0], r[4] * size[1], r[5] * size[2], y),
                               (r[6] * size[0], r[7] * size[1], r[8] * size[2], z), (0, 0, 0, 1)))
    obj.color = (*[float(v) for v in lin(neon(color) if is_neon else color)], alpha)


def aim(cf, fov):
    """Roblox and Blender cameras both look along their own -Z with +Y up. fov: vertical, degrees."""
    cam = bpy.context.scene.camera
    place(cam, cf, (1, 1, 1), (1, 1, 1))
    cam.data.angle = math.radians(fov)


def blur(image, radius):
    """Three box blurs, close to a Gaussian"""
    size = max(1, int(radius))
    for axis in (0, 1):
        for _ in range(3):
            pad = [(0, 0)] * 3
            pad[axis] = (size + 1, size)
            total = np.cumsum(np.pad(image, pad, mode="edge"), axis=axis)
            n = image.shape[axis]
            a = np.take(total, range(2 * size + 1, 2 * size + 1 + n), axis=axis)
            image = (a - np.take(total, range(n), axis=axis)) / (2 * size + 1)
    return image


def shoot(path, look=None, flash=None):
    """Renders the frame -> 8-bit PNG at path, with bloom, picture settings and flash as in the game."""
    scene = bpy.context.scene
    settings = scene.render.image_settings
    settings.file_format = "OPEN_EXR"
    settings.color_depth = "16"
    settings.color_mode = "RGBA"
    raw = Path(path).with_suffix(".exr")
    scene.render.filepath = str(raw)
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(str(raw))
    width, height = picture.size
    data = np.empty(width * height * 4, "f4")
    picture.pixels.foreach_get(data)
    bpy.data.images.remove(picture)
    raw.unlink()
    data = data.reshape(height, width, 4)[::-1].astype("f8")
    rgb, alpha = data[:, :, :3], data[:, :, 3:]
    look = look or {}
    power = look.get("Bloom", 0.35)
    if power > 0.01:
        bright = np.minimum(np.maximum(rgb - BLOOM_START, 0), 2)
        rgb = rgb + (blur(bright, height * 0.012) * 0.6 + blur(bright, height * 0.04) * 0.8) * power * 2
    out = np.clip(srgb(rgb), 0, 1)
    out = (out + look.get("Brightness", 0) - 0.5) * (1 + look.get("Contrast", 0)) + 0.5
    grey = (out * [0.299, 0.587, 0.114]).sum(2, keepdims=True)
    out = (grey + (out - grey) * (1 + look.get("Saturation", 0))) * look.get("Tint", (1, 1, 1))
    if flash:
        out = out + (np.array(flash[:3]) - out) * flash[3]
    out = np.concatenate([np.clip(out, 0, 1), np.clip(alpha, 0, 1)], 2)
    np.save(path, np.round(out * 255).astype("u1"))
