"""Blender side of build.py: the shards of an egg, plus a glowing core.

fracture() breaks a finished egg by itself. Every cut plane goes through the egg's centre, so shell and decorations of one shard share the same walls and all shards
move straight outwards without scraping. Each shard is a cluster of small cells: that gives zigzag edges.
The slot "body" (or the biggest one) is the ovoid and becomes the shell; every other slot rides on the shard below it.
Decorations must be thin in the source (cut away with an egg of inflation -0.05), or they stick into the core.

adopt() takes shards that somebody modelled (egg_shards.sculta) and gives them the paint and the normals of the finished
egg wherever they lie on its skin, so the closed shards look like the whole egg.
"""
import math
import random
import re

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

from bl_finish import LAYER, STUD, apply_mod, box_volume, bvh, is_riding, linear, load, remove_folds, slot_of, tris, whiten

WALL = 0.90   # inner shell surface = outer * WALL
CORE = 0.86
SHARDS_MAX = 9300
# How flat (degrees) neighbours must be to become one face. Small keeps the painted gradient, big saves triangles.
FLAT = (1, 2, 3.5, 5, 7)
INSIDE = 14
CORE_TRIS = 500
TOUCH = 0.05 * STUD   # a hand-made shard closer than this to the egg's skin is part of the skin


def sphere_points(count, jitter, rng):
    points = []
    for i in range(count):
        z = 1 - (2 * i + 1) / count
        r, a = math.sqrt(1 - z * z), i * math.pi * (3 - math.sqrt(5))
        p = Vector((r * math.cos(a), r * math.sin(a), z)) + Vector([rng.uniform(-jitter, jitter) for _ in range(3)])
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


def make_shell(bm, centre, colour, mark):
    """Outer skin -> closed shard: scaled inner skin plus walls. All walls are radial, so neighbours match."""
    border = [e for e in bm.edges if len(e.link_faces) == 1]
    twin = {}
    for v in bm.verts[:]:
        twin[v] = bm.verts.new(centre + (v.co - centre) * WALL)
        twin[v][colour] = v[colour]
    inside = [bm.faces.new([twin[v] for v in reversed(face.verts)]) for face in bm.faces[:]]
    for face in inside:
        face[mark] = 1
    bm.normal_update()
    # Nobody looks closely at the inside: a third of its triangles is enough
    within = [e for e in {e for f in inside for e in f.edges} if len(e.link_faces) == 2]
    rim = {v for e in border for v in e.verts}
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(INSIDE), use_dissolve_boundaries=False, edges=within,
                             verts=[new for old, new in twin.items() if old not in rim])
    for edge in border:
        loop = edge.link_loops[0]
        a, b = loop.vert, loop.link_loop_next.vert
        bm.faces.new([b, a, twin[a], twin[b]])[mark] = 1


def blend(whole, face, point):
    """Colour and normal of a mesh at a point of one of its faces"""
    loops = whole.polygons[face].loop_indices
    corners = [whole.loops[i].vertex_index for i in loops]
    weights = poly_3d_calc([whole.vertices[i].co for i in corners], point)
    paint = whole.color_attributes[LAYER].data
    colour = [sum(paint[i].color[c] * w for i, w in zip(corners, weights)) for c in range(3)]
    return colour, sum((whole.corner_normals[i].vector * w for i, w in zip(loops, weights)), Vector()).normalized()


def add_object(bm, name, material, inner=None, smooth=None, reach=5e-4):
    """inner: linear colour of walls and inside; None = the shell's own colour, a little darker; "same" = no change.
    smooth: (tree, mesh) of the uncut egg; its normals count where the shard is closer than reach."""
    bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    remove_folds(bm)
    bad = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if material:
        mesh.materials.append(material)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    points = mesh.color_attributes.get(LAYER)
    marks = mesh.attributes.get("inner")
    if points:
        # One colour per corner, so the wall keeps a clean edge against the outside
        source = [tuple(c.color) for c in points.data]
        is_inner = [bool(m.value) for m in marks.data] if marks else [False] * len(mesh.polygons)
        mesh.color_attributes.remove(points)
        layer = mesh.color_attributes.new(LAYER, "FLOAT_COLOR", "CORNER")
        for poly in mesh.polygons:
            for k in poly.loop_indices:
                c = source[mesh.loops[k].vertex_index]
                if is_inner[poly.index] and inner != "same":
                    c = (*inner, 1) if inner else (c[0] * 0.72, c[1] * 0.72, c[2] * 0.72, 1)
                layer.data[k].color = c
        mesh.color_attributes.active_color = layer
    if smooth:  # normals of the uncut mesh: closed shards show no seams
        tree, whole = smooth
        normals = []
        for loop in mesh.loops:
            normal = mesh.corner_normals[loop.index].vector.copy()
            flat, point = mesh.polygons[loop.index // 3], mesh.vertices[loop.vertex_index].co
            # A little towards the middle of the face: on a hard edge two faces of the egg are equally near
            hit, _, face, dist = tree.find_nearest(point.lerp(flat.center, 0.02))
            if dist < reach:
                near = blend(whole, face, hit)[1]
                if near.dot(flat.normal) > 0.8:
                    normal = near
            normals.append(normal)
        mesh.normals_split_custom_set(normals)
    return obj, bad


def prepare(finished, job):
    """-> (slots {slot: (bmesh, material)}, slot of the shell, {slot: (tree, mesh) of the uncut egg}, colour of the inside)"""
    inner = [linear(c) for c in job["inner"]] if job.get("inner") else None
    # Named parts (a crown, wings) stay on the egg and are moved by the show
    riding = {node: obj for node, obj in finished.items() if is_riding(node, job["name"])}
    if not riding:
        raise RuntimeError("the egg has no shell: name its slots body, belly... or shell__body")
    shell = next((slot_of(n) for n in riding if slot_of(n) == "body"), None) or slot_of(
        max(riding, key=lambda n: box_volume(riding[n].data)))
    slots, uncut = {}, {}
    for node, obj in riding.items():
        slot = slot_of(node)
        if inner and slot == shell:
            bake_base(obj)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-5)
        bm.normal_update()
        bm.faces.layers.int.new("inner")
        slots[slot] = (bm, obj.data.materials[0] if obj.data.materials else None)
        uncut[slot] = (bvh(obj.data), obj.data.copy())
    return slots, shell, uncut, inner


def flatten(piece, angle):
    """Joins faces that lie flat beside each other; the border is never touched."""
    bmesh.ops.dissolve_limit(piece, angle_limit=math.radians(angle), use_dissolve_boundaries=False,
                             verts=[v for v in piece.verts if not v.is_boundary],
                             edges=[e for e in piece.edges if len(e.link_faces) == 2])


def close(piece, mark):
    """Caps a cut decoration"""
    rim = [e for e in piece.edges if len(e.link_faces) == 1]
    if not rim:
        return
    old = set(piece.faces)
    bmesh.ops.holes_fill(piece, edges=rim, sides=0)
    rest = [e for e in piece.edges if len(e.link_faces) == 1]
    if rest:
        bmesh.ops.triangle_fill(piece, edges=rest, use_beauty=True)
    todo = {f for f in piece.faces if f not in old}
    for face in todo:
        face[mark] = 1
    # A new face looks the same way out as its neighbour when they run along the shared edge in opposite directions
    edge_of = list(rim)
    while edge_of:
        around = []
        for edge in edge_of:
            if len(edge.link_loops) == 2:
                a, b = edge.link_loops
                if (a.face in todo) != (b.face in todo):
                    new = a.face if a.face in todo else b.face
                    if a.vert == b.vert:
                        new.normal_flip()
                    todo.discard(new)
                    around += new.edges
        edge_of = around


def cost(pieces):
    return sum(len(f.verts) - 2 for *_, bm in pieces for f in bm.faces)


def make_core(body, centre, name):
    core = body.copy()
    bmesh.ops.scale(core, vec=Vector((CORE,) * 3), space=Matrix.Translation(-centre), verts=core.verts[:])
    return core_object(core, name)


def core_object(core, name):
    paint = core.verts.layers.float_color.get(LAYER) or core.verts.layers.float_color.new(LAYER)
    for v in core.verts:
        v[paint] = (1, 1, 1, 1)
    glow = bpy.data.materials.new("glow")
    glow.use_nodes = True
    bsdf = next(n for n in glow.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = bsdf.inputs["Emission Color"].default_value = (1.0, 0.78, 0.25, 1)
    bsdf.inputs["Emission Strength"].default_value = 1
    obj = add_object(core, f"{name}__core__glow", glow)[0]
    # Only its outline is seen
    if tris(obj.data) > CORE_TRIS:
        apply_mod(obj, "DECIMATE", ratio=CORE_TRIS / tris(obj.data))
    return obj


def middle_of(body):
    heights = [v.co.z for v in body.verts]
    return Vector((0, 0, (min(heights) + max(heights)) / 2))


def fracture(finished, job):
    """finished: objects from bl_finish.finish(). -> (list of new objects, open edges)"""
    name, shards, rng = job["shards_name"], job.get("shards", 12), random.Random(job.get("seed", 7))
    slots, shell, uncut, inner = prepare(finished, job)
    body = slots[shell][0]
    centre = middle_of(body)
    cells = shards * 5
    macro, micro = sphere_points(shards, 0.18, rng), sphere_points(cells, 0.13, rng)
    owner = [max(range(shards), key=lambda k: macro[k].dot(p)) for p in micro]
    cut, made, leaks = [], [], 0
    for k in range(shards):
        mine = [i for i in range(cells) if owner[i] == k]
        for slot, (bm, _) in slots.items():
            # Nearest neighbours first: most of the mesh is gone after the first cuts
            piece = join([cut_cell(bm, centre, micro[i], sorted((micro[j] for j in range(cells) if j != i
                          and micro[i].dot(micro[j]) > 0.1), key=lambda p: -p.dot(micro[i]))) for i in mine])
            if piece.faces:
                cut.append((k, slot, piece))
            else:
                piece.free()
    core = make_core(body, centre, name)
    # Lines between the small cells of one shard go away, and as much detail as the budget asks for
    for angle in FLAT:
        trial = [(k, slot, piece.copy()) for k, slot, piece in cut]
        for _, slot, piece in trial:
            flatten(piece, angle)
            mark = piece.faces.layers.int["inner"]
            if slot == shell:
                make_shell(piece, centre, piece.verts.layers.float_color[LAYER], mark)
            else:
                close(piece, mark)
        if cost(trial) + tris(core.data) <= SHARDS_MAX or angle == FLAT[-1]:
            break
        for *_, piece in trial:
            piece.free()
    for *_, piece in cut:
        piece.free()
    for k, slot, piece in trial:
        is_shell = slot == shell
        obj, bad = add_object(piece, f"{name}__shard{k + 1:02d}__{slot}", slots[slot][1], inner if is_shell else None, uncut[slot])
        made.append(obj)
        leaks += bad
    made.append(core)
    for bm, _ in slots.values():
        bm.free()
    return made, leaks


def sample(uncut, point):
    """The painted egg at the spot nearest to a point -> (colour, normal, distance)"""
    tree, whole = uncut
    hit, _, face, dist = tree.find_nearest(point)
    return *blend(whole, face, hit), dist


def adopt(finished, job):
    """Shards modelled by hand. -> (list of new objects, open edges)"""
    name = job["shards_name"]
    slots, shell, uncut, inner = prepare(finished, job)
    centre = middle_of(slots[shell][0])
    given = load(job["shards_src"], keep=True)
    shards, core = {}, None
    for node, obj in given.items():
        m = re.fullmatch(r"(shard\d\d|core)__(\w+?)(?:\.\d+)?", node)
        if m and m[1] == "core":
            core = obj
        elif m:
            shards[m[1], m[2]] = obj
        elif node.split(".")[0] not in job["shards_ignore"]:
            raise RuntimeError(f"egg_shards.sculta: part {node} is no shard; names are shard01__<slot>, shard02__<slot>... and core__glow")
    count = len({part for part, _ in shards})
    if sorted({part for part, _ in shards}) != [f"shard{i + 1:02d}" for i in range(count)] or not 2 <= count <= 16:
        raise RuntimeError(f"egg_shards.sculta: needs 2 to 16 shards called shard01, shard02... without a gap, has "
                           + (", ".join(sorted({part for part, _ in shards})) or "none"))
    spans = {}
    for (_, slot), obj in shards.items():
        heights = [v.co.z for v in obj.data.vertices]
        low, high = spans.get(slot, (1e9, -1e9))
        spans[slot] = (min(low, *heights), max(high, *heights))
    made, leaks, pieces = [], 0, []
    for (part, slot), obj in sorted(shards.items()):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.normal_update()
        paint, mark = bm.verts.layers.float_color.new(LAYER), bm.faces.layers.int.new("inner")
        if slot in uncut:
            for v in bm.verts:
                v[paint] = (*sample(uncut[slot], v.co)[0], 1)
            for face in bm.faces:
                middle = face.calc_center_median()
                near = [sample(uncut[slot], v.co.lerp(middle, 0.1)) for v in face.verts]
                if not all(dist < TOUCH and normal.dot(face.normal) > 0.5 for _, normal, dist in near):
                    face[mark] = 1
        else:  # a colour that only the inside has, like the crumb of a cake
            ramp, (low, high) = job["shards_shade"].get(slot), spans[slot]
            for v in bm.verts:
                t = (v.co.z - low) / max(high - low, 1e-6)
                v[paint] = (*([linear(a + (b - a) * t) for a, b in zip(*ramp)] if ramp else (1, 1, 1)), 1)
            if ramp:
                whiten(obj)
            for face in bm.faces:
                face[mark] = 1
        pieces.append((part, slot, obj, bm))
    core = make_core(slots[shell][0], centre, name) if core is None else core_object(as_bmesh(core), name)
    for angle in FLAT:
        trial = [(part, slot, obj, bm.copy()) for part, slot, obj, bm in pieces]
        for *_, bm in trial:
            lighten(bm, angle, INSIDE)
        total = cost(trial) + tris(core.data)
        if total <= SHARDS_MAX or angle == FLAT[-1]:
            break
        for *_, bm in trial:
            bm.free()
    for *_, bm in pieces:
        bm.free()
    most = ", ".join(f"{part}__{slot} {n}" for n, part, slot in sorted(((cost([(bm,)]), part, slot) for part, slot, _, bm in trial), reverse=True)[:4])
    for part, slot, obj, bm in trial:
        material = slots[slot][1] if slot in slots else (obj.data.materials[0] if obj.data.materials else None)
        result, bad = add_object(bm, f"{name}__{part}__{slot}", material, "same" if slot not in slots else inner if slot == shell else None,
                                 uncut.get(slot), TOUCH)
        if total > SHARDS_MAX:
            apply_mod(result, "DECIMATE", ratio=SHARDS_MAX / total * 0.97)
        made.append(result)
        leaks += bad
    if total > SHARDS_MAX:
        print(f"@@ NOTE {name}: {total} triangles in the source ({most}), made lighter to {SHARDS_MAX}: the cracks will not close cleanly."
              " Use fewer segments")
    report_gap(name, slots, made)
    made.append(core)
    for obj in given.values():
        bpy.data.objects.remove(obj)
    for bm, _ in slots.values():
        bm.free()
    return made, leaks


def lighten(bm, outside, inside):
    """Joins faces that lie flat beside each other (degrees). The line between skin and cut stays as it is."""
    mark = bm.faces.layers.int["inner"]
    for angle, side in ((outside, 0), (inside, 1)):
        faces = [f for f in bm.faces if f[mark] == side]
        within = [e for e in {e for f in faces for e in f.edges} if len(e.link_faces) == 2 and all(f[mark] == side for f in e.link_faces)]
        corners = [v for v in {v for f in faces for v in f.verts} if all(f[mark] == side for f in v.link_faces)]
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), use_dissolve_boundaries=False, verts=corners, edges=within)


def as_bmesh(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    return bm


def report_gap(name, slots, made):
    """The whole egg turns into the closed shards at the first crack: nobody may see a jump"""
    points, faces = [], []
    for obj in made:
        base = len(points)
        points += [v.co.copy() for v in obj.data.vertices]
        faces += [[base + i for i in p.vertices] for p in obj.data.polygons]
    tree = BVHTree.FromPolygons(points, faces)
    worst, where = max(((tree.find_nearest(v.co)[3], v.co.copy()) for bm, _ in slots.values() for v in bm.verts), key=lambda x: x[0])
    skin = [t for t in (BVHTree.FromBMesh(bm) for bm, _ in slots.values())]

    def outside(p):
        near = [t.find_nearest(p) for t in skin]
        return 0 if any((p - at).dot(normal) < 0 for at, normal, _, _ in near) else min(hit[3] for hit in near)
    out, spot = max(((outside(p), p) for p in points), key=lambda x: x[0])
    for gap, at, text in ((worst, where, "the closed shards do not reach the skin of the egg"), (out, spot, "the shards stick out of the egg")):
        if gap > TOUCH:
            print(f"@@ NOTE {name}: {text}, by up to {gap / STUD:.2f} studs near ({at.x / STUD:.1f}, {at.y / STUD:.1f}, {at.z / STUD:.1f}):"
                  " the egg will jump at the first crack")


def bake_base(obj):
    """Moves the slot's colour from the material into the vertices, so walls can have any colour."""
    mat = obj.data.materials[0]
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    base = tuple(bsdf.inputs["Base Color"].default_value)[:3]
    for c in obj.data.color_attributes[LAYER].data:
        c.color = (*[a * b for a, b in zip(c.color, base)], 1)
    whiten(obj)
