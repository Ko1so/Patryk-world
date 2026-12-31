"""Splits a finished egg into shards that fit together exactly, plus a glowing core. Headless Blender.

  blender -b --factory-startup --python fracture_egg.py -- <egg.glb> <out.glb> <model name> [shards=12] [seed=7]

Every cut plane goes through the egg's centre, so shell and decorations of one shard share the same walls and all
shards move straight outwards without scraping. Each shard is a cluster of small cells: that gives zigzag edges.
Out: <name>__shardNN__<slot> and <name>__core__glow, all in model space (no node transforms).
Input slots: "body" is the ovoid and becomes the shell; every other slot rides on the shard below it.
Decorations must be thin in the source (cut away with an egg of inflation -0.05), or they stick into the core.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, NAME = Path(args[0]).resolve(), Path(args[1]).resolve(), args[2]
SHARDS = int(args[3]) if len(args) > 3 else 12
random.seed(int(args[4]) if len(args) > 4 else 7)
CELLS = SHARDS * 5
WALL = 0.90   # inner shell surface = outer * WALL
CORE = 0.86


def sphere_points(count, jitter):
    points = []
    for i in range(count):
        z = 1 - (2 * i + 1) / count
        r, a = math.sqrt(1 - z * z), i * math.pi * (3 - math.sqrt(5))
        p = Vector((r * math.cos(a), r * math.sin(a), z)) + Vector([random.uniform(-jitter, jitter) for _ in range(3)])
        points.append(p.normalized())
    return points


def cut_cell(source, centre, me, others):
    bm = source.copy()
    for other in others:
        if not bm.verts:
            break
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-7, plane_co=centre,
                               plane_no=(other - me).normalized(), clear_outer=True)
    return bm


def join(parts):
    bm = bmesh.new()
    for part in parts:
        mesh = bpy.data.meshes.new("tmp")
        part.to_mesh(mesh)
        part.free()
        bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-5)
    return bm


def make_shell(bm, centre):
    """Outer skin -> closed shard: scaled inner skin plus walls. All walls are radial, so neighbours match."""
    border = [e for e in bm.edges if len(e.link_faces) == 1]
    twin = {v: bm.verts.new(centre + (v.co - centre) * WALL) for v in bm.verts[:]}
    for face in bm.faces[:]:
        bm.faces.new([twin[v] for v in reversed(face.verts)])
    for edge in border:
        loop = edge.link_loops[0]
        a, b = loop.vert, loop.link_loop_next.vert
        bm.faces.new([b, a, twin[a], twin[b]])


def add_object(bm, name, material, smooth_tree=None, smooth_mesh=None):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bad = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mesh.shade_smooth()
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    if smooth_tree:  # normals of the whole egg: closed shards show no seams
        normals = []
        for loop in mesh.loops:
            normal = mesh.corner_normals[loop.index].vector.copy()
            co = mesh.vertices[loop.vertex_index].co
            hit, _, face, dist = smooth_tree.find_nearest(co)
            if dist < 1e-4:
                ring = [smooth_mesh.vertices[i] for i in smooth_mesh.polygons[face].vertices]
                weights = poly_3d_calc([v.co for v in ring], hit)
                smooth = sum((v.normal * w for v, w in zip(ring, weights)), Vector()).normalized()
                if smooth.dot(mesh.polygons[loop.index // 3].normal) > 0.8:
                    normal = smooth
            normals.append(normal)
        mesh.normals_split_custom_set(normals)
    obj.select_set(False)
    return obj, bad


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SRC))
slots = {}
for obj in list(bpy.context.scene.objects):
    if obj.type != "MESH":
        continue
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-5)
    bm.normal_update()
    slots[obj.name.split("__")[-1].split(".")[0]] = (bm, obj.data.materials[0])
for obj in list(bpy.context.scene.objects):
    bpy.data.objects.remove(obj)
body, body_mat = slots["body"]
whole = bpy.data.meshes.new("whole")
body.to_mesh(whole)
tree = BVHTree.FromBMesh(body)
low, high = min(v.co.z for v in body.verts), max(v.co.z for v in body.verts)
centre = Vector((0, 0, (low + high) / 2))

macro = sphere_points(SHARDS, 0.18)
micro = sphere_points(CELLS, 0.13)
owner = [max(range(SHARDS), key=lambda k: macro[k].dot(p)) for p in micro]
count = leaks = 0
for k in range(SHARDS):
    mine = [i for i in range(CELLS) if owner[i] == k]
    for slot, (bm, material) in slots.items():
        cells = [cut_cell(bm, centre, micro[i], [micro[j] for j in range(CELLS) if j != i and micro[i].dot(micro[j]) > 0.1]) for i in mine]
        piece = join(cells)
        if not piece.faces:
            piece.free()
            continue
        # Lines between the small cells of one shard go away; the shard border is never touched
        inner = [e for e in piece.edges if len(e.link_faces) == 2]
        bmesh.ops.dissolve_limit(piece, angle_limit=math.radians(7 if slot == "body" else 3), use_dissolve_boundaries=False,
                                 verts=[v for v in piece.verts if not v.is_boundary], edges=inner)
        if slot == "body":
            make_shell(piece, centre)
        else:
            rim = [e for e in piece.edges if len(e.link_faces) == 1]
            if rim:
                bmesh.ops.triangle_fill(piece, edges=rim, use_beauty=True)
                bmesh.ops.holes_fill(piece, edges=[e for e in piece.edges if len(e.link_faces) == 1], sides=0)
        obj, bad = add_object(piece, f"{NAME}__shard{k + 1:02d}__{slot}", material, tree if slot == "body" else None, whole)
        leaks += bad
        if bad:
            print("open", obj.name, bad)
        count += 1
core = body.copy()
bmesh.ops.scale(core, vec=Vector((CORE,) * 3), space=Matrix.Translation(-centre), verts=core.verts[:])
glow = bpy.data.materials.new("glow")
glow.use_nodes = True
bsdf = next(n for n in glow.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = bsdf.inputs["Emission Color"].default_value = (1.0, 0.78, 0.25, 1)
bsdf.inputs["Emission Strength"].default_value = 1.6
add_object(core, f"{NAME}__core__glow", glow)
tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_apply=True)
print("FRACTURED", NAME, "shards", SHARDS, "meshes", count + 1, "tris", tris, "open edges", leaks)
