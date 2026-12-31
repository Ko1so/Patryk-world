"""Headless Blender finisher for a pet made of animated parts ("<part>__<slot>" nodes, dense Sculta export).

  blender -b --factory-startup --python finish_pet.py -- <in_hi.glb> <out.glb> <model name> [total tris]

Per mesh: weld, dissolve faces buried inside the skin below, decimate to a budget (mirror-symmetric where the
part is centred), copy the dense mesh's normals onto the light one, bake soft AO into vertex colours.
Geometry stays in model space (no node transforms), so scripts/space_pack/write_looks.py still accepts it.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, NAME = Path(args[0]).resolve(), Path(args[1]).resolve(), args[2]
TOTAL = int(args[3]) if len(args) > 3 else 5800
STUD = 0.28
# Share of the budget per mesh: the face first, hidden or tiny things last. Unknown meshes get DEFAULT.
SHARE = {
    "head__body": 20, "head__belly": 7, "head__blush": 3.4, "head__dark": 5, "head__tongue": 1.2, "head__glow": 2.6,
    "eyes__dark": 14, "eyes__iris": 5.5, "eyes__shine": 4.5, "ear__body": 5, "ear__belly": 1.8, "torso__body": 8,
    "torso__belly": 3.4, "arm__body": 3.2, "arm__accent": 2.4, "leg__accent": 2.6, "tail__body": 7, "tail__belly": 2.6,
}
DEFAULT = 3
CENTRED = ("head", "torso", "eyes")
SKIN = "body"


def key(name):
    part, slot = name.split("__")
    return (part[:-1] if part[-1] in "LR" else part) + "__" + slot


def tris(mesh):
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def apply_mod(obj, kind, **props):
    mod = obj.modifiers.new(kind, kind)
    for k, v in props.items():
        setattr(mod, k, v)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def bvh(mesh):
    return BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [list(p.vertices) for p in mesh.polygons])


def inside(tree, point, margin):
    """Deeper than margin below the closed surface behind tree."""
    hit, normal, _, dist = tree.find_nearest(point)
    return hit is not None and dist > margin and (point - hit).dot(normal) < 0


def drop_hidden(obj, tree):
    """One big face replaces everything that lies inside the skin; the mesh stays closed."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    faces = [f for f in bm.faces if all(inside(tree, v.co, 0.006 * STUD) for v in f.verts)]
    if len(faces) > 3:
        bmesh.ops.dissolve_faces(bm, faces=faces, use_verts=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(obj.data)
    bm.free()


def copy_normals(obj, dense):
    """Dense-mesh normals wherever they roughly agree, so silhouettes stay light and shading stays round."""
    tree = bvh(dense)
    mesh = obj.data
    mesh.shade_smooth()
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    own = [n.vector.copy() for n in mesh.corner_normals]
    result = []
    for loop in mesh.loops:
        normal = own[loop.index]
        hit, _, face, _ = tree.find_nearest(mesh.vertices[loop.vertex_index].co)
        if hit is not None:
            ring = [dense.vertices[i] for i in dense.polygons[face].vertices]
            weights = poly_3d_calc([v.co for v in ring], hit)
            smooth = sum((v.normal * w for v, w in zip(ring, weights)), Vector()).normalized()
            if smooth.dot(normal) > 0.86:
                normal = smooth
        result.append(normal)
    mesh.normals_split_custom_set(result)


DIRS = []
for i in range(48):
    z = 1 - (2 * i + 1) / 48
    r, a = math.sqrt(1 - z * z), i * math.pi * (3 - math.sqrt(5))
    DIRS.append(Vector((r * math.cos(a), r * math.sin(a), z)))


def bake_ao(objs):
    verts, faces = [], []
    for obj in objs:
        if obj.name.startswith("eyes"):
            continue  # they blink: their shadow must not stay on the face
        base = len(verts)
        verts += [v.co.copy() for v in obj.data.vertices]
        faces += [[base + i for i in p.vertices] for p in obj.data.polygons]
    tree = BVHTree.FromPolygons(verts, faces)
    low, high = min(v.z for v in verts), max(v.z for v in verts)
    reach = (high - low) * 0.16
    for obj in objs:
        mesh, slot = obj.data, obj.name.split("__")[1]
        flat = slot in ("glow", "shine", "iris") or obj.name.startswith("eyes")
        while mesh.color_attributes:
            mesh.color_attributes.remove(mesh.color_attributes[0])
        values = []
        for v in mesh.vertices:
            hits = seen = 0
            for d in DIRS:
                weight = d.dot(v.normal)
                if weight > 0.1:
                    seen += weight
                    if not flat and tree.ray_cast(v.co + v.normal * 0.02 * STUD, d, reach)[0]:
                        hits += weight
            values.append(1.0 if flat else (0.7 + 0.3 * (1 - hits / max(seen, 1e-6))) * (0.9 + 0.1 * (v.co.z - low) / (high - low)))
        layer = mesh.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
        for loop in mesh.loops:
            k = values[loop.vertex_index]
            layer.data[loop.index].color = (k, k, k, 1)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SRC))
objs = {}
for obj in list(bpy.context.scene.objects):
    if obj.type == "MESH":
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.data = obj.data.copy()  # Sculta shares one mesh between identical or mirrored parts
        obj.data.transform(world)
        if world.determinant() < 0:
            obj.data.flip_normals()
        obj.matrix_world = Matrix.Identity(4)
        objs[obj.name] = obj
    else:
        bpy.data.objects.remove(obj)
for obj in objs.values():
    if obj.data.has_custom_normals:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    apply_mod(obj, "WELD", merge_threshold=0.00005)
dense = {name: obj.data.copy() for name, obj in objs.items()}
skins = {name.split("__")[0]: bvh(mesh) for name, mesh in dense.items() if name.endswith("__" + SKIN)}
skins["eyes"] = skins.get("head")
whole = sum(SHARE.get(key(n), DEFAULT) for n in objs)
for name, obj in objs.items():
    part, slot = name.split("__")
    if slot != SKIN and skins.get(part):
        drop_hidden(obj, skins[part])
    want = TOTAL * SHARE.get(key(name), DEFAULT) / whole
    have = tris(obj.data)
    if part != "eyes" and have > want * 1.03:  # eyes are authored light in Sculta; decimating them shows as corners
        apply_mod(obj, "DECIMATE", ratio=want / have, use_symmetry=part in CENTRED, symmetry_axis="X")
    apply_mod(obj, "TRIANGULATE")
    copy_normals(obj, dense[name])
bake_ao(list(objs.values()))
open_edges = {}
for name, obj in objs.items():
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bad = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    bm.free()
    if bad:
        open_edges[name] = bad
    obj.name = obj.data.name = f"{NAME}__{name}"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("FINISHED", NAME, "tris", sum(tris(o.data) for o in objs.values()), "meshes", len(objs), "non-manifold edges", open_edges or 0)
