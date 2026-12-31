"""Blender side of build.py: makes a dense Sculta export light, and paints soft shadow and gradients on its vertices.

Per mesh: weld, dissolve faces buried inside a bigger mesh of the same part, decimate to a share of the budget, copy the
dense normals onto the light mesh, sink skin that lies under a patch, paint. Geometry stays in model space (no node
transforms). Colours are stored per vertex (POINT), linear, so cutting the mesh later keeps them on every new face.
"""
import math
import re

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
from mathutils.kdtree import KDTree

STUD = 0.28
LAYER = "Color"
# How much a triangle matters to the player: the face first. First match wins; tested against "<part>__<slot>".
IMPORTANCE = (
    (r"^(head|face|jaw|snout|beak|muzzle).*__(dark|mouth|tongue|nose|teeth|brow|lip|smile|iris|shine|eye)", 2.6),
    (r"^(jaw|snout|beak|muzzle|mouth|nose|brow|mask|face)", 1.9),
    (r"^head__(glow|metal)", 1.5),
    (r"^head", 1.6),
    (r"^(ear|horn|hat|crown|hair|antenna|halo|mane|crest)", 1.05),
    (r"^(leg|foot)", 1.0),
    (r"^(torso|body|belly)", 0.85),
    (r".", 0.9),
)
UNPAINTED = ("glow", "glass")
# Neon shows a colour much darker than it is set (HatchConfig.luau): painted glow holds shares of the brightest set value
NEON_IN = (0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.52)
NEON_OUT = (0, 0.005, 0.047, 0.125, 0.208, 0.306, 0.427, 0.584, 0.753, 0.93, 1.0)


def is_riding(node, model):
    """Parts of the egg that break into shards; named parts (a crown, wings) stay on it"""
    return part_of(node) in ("", model, "shell")


def tris(mesh):
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def to_neon(c):
    for i in range(1, len(NEON_OUT)):
        if c <= NEON_OUT[i]:
            t = (c - NEON_OUT[i - 1]) / (NEON_OUT[i] - NEON_OUT[i - 1])
            return (NEON_IN[i - 1] + (NEON_IN[i] - NEON_IN[i - 1]) * t) / NEON_IN[-1]
    return 1.0


def blend(colours, t):
    """Colour at t = 0..1 on an even row of colours"""
    at = min(max(t, 0), 1) * (len(colours) - 1)
    i = min(int(at), len(colours) - 2)
    return [a + (b - a) * (at - i) for a, b in zip(colours[i], colours[i + 1])]


def slot_of(name):
    return re.sub(r"\.\d+$", "", name).split("__")[-1]


def part_of(name):
    bits = name.split("__")
    return bits[-2] if len(bits) > 1 else ""


def select_only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_mod(obj, kind, **props):
    mod = obj.modifiers.new(kind, kind)
    for k, v in props.items():
        setattr(mod, k, v)
    select_only(obj)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def bvh(mesh):
    return BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [list(p.vertices) for p in mesh.polygons])


def load(path, keep=False):
    """The model's meshes without transforms, each with its own data, in a fresh scene. keep: beside what is there.
    -> {node name: object}"""
    if not keep:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    old = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    objs = {}
    for obj in [o for o in bpy.context.scene.objects if o not in old]:
        if obj.type != "MESH":
            bpy.data.objects.remove(obj)
            continue
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.data = obj.data.copy()  # Sculta shares one mesh between identical or mirrored parts
        obj.data.transform(world)
        if world.determinant() < 0:
            obj.data.flip_normals()
        obj.matrix_world = Matrix.Identity(4)
        objs[obj.name] = obj
    for obj in objs.values():
        while obj.data.color_attributes:
            obj.data.color_attributes.remove(obj.data.color_attributes[0])
        if obj.data.has_custom_normals:
            select_only(obj)
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
        apply_mod(obj, "WELD", merge_threshold=0.00005)
    return objs


def box_volume(mesh):
    cos = [v.co for v in mesh.vertices]
    size = [max(c[i] for c in cos) - min(c[i] for c in cos) for i in range(3)]
    return size[0] * size[1] * size[2]


def inside(tree, point, margin):
    """Deeper than margin below the closed surface behind tree."""
    hit, normal, _, dist = tree.find_nearest(point)
    return hit is not None and dist > margin and (point - hit).dot(normal) < 0


def drop_hidden(obj, trees):
    """One big face replaces everything that lies inside the skin; the mesh stays closed."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    hidden = {v for v in bm.verts if any(inside(tree, v.co, 0.006 * STUD) for tree in trees)}
    faces = [f for f in bm.faces if all(v in hidden for v in f.verts)]
    if 3 < len(faces) < len(bm.faces):
        bmesh.ops.dissolve_faces(bm, faces=faces, use_verts=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(obj.data)
    bm.free()


def detail(mesh):
    """How many triangles the shape needs: bending summed over the surface. A ball needs more than a flat plate."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bend = sum(e.calc_length() * min(abs(e.calc_face_angle_signed(0)), 1.2) for e in bm.edges if len(e.link_faces) == 2)
    area = sum(f.calc_area() for f in bm.faces)
    bm.free()
    # Rough voxel surfaces bend a lot without having more shape: the area keeps the number honest
    return min(bend, 11 * math.sqrt(area)) * 0.5 + 2.5 * math.sqrt(area)


def shares(objs, budget, fixed, shell=(), shell_max=None):
    """Triangles per mesh; meshes that need less than their share leave the rest to the others.
    shell_max: most triangles for the parts of an egg that turn into shards."""
    have = {n: tris(o.data) for n, o in objs.items()}
    want = {n: have[n] for n in fixed}
    left = budget - sum(want.values())
    weight = {}
    for n, o in objs.items():
        if n not in want:
            key = f"{part_of(n)}__{slot_of(n)}"
            weight[n] = detail(o.data) * next(w for pattern, w in IMPORTANCE if re.search(pattern, key))
    while weight:
        total = sum(weight.values())
        small = [n for n in weight if have[n] <= max(left * weight[n] / total, 24)]
        if not small:
            break
        for n in small:
            want[n] = have[n]
            left -= have[n]
            del weight[n]
    total = sum(weight.values()) or 1
    for n, w in weight.items():
        want[n] = max(left * w / total, 24)
    much = sum(want[n] for n in shell)
    if shell_max and much > shell_max:
        want |= {n: max(want[n] * shell_max / much, 24) for n in shell}
    return want


def mirrored(a, b, size):
    """Is b the mirror image (x -> -x) of a?"""
    tree = KDTree(len(b.vertices))
    for i, v in enumerate(b.vertices):
        tree.insert(v.co, i)
    tree.balance()
    step = max(1, len(a.vertices) // 200)
    picks = [a.vertices[i].co for i in range(0, len(a.vertices), step)]
    near = sum(1 for p in picks if tree.find((-p.x, p.y, p.z))[2] < size * 0.012)
    return near > 0.95 * len(picks)


def smooth_normals(obj, dense, tree):
    """Dense-mesh normals wherever they roughly agree, so silhouettes stay light and shading stays round."""
    mesh = obj.data
    select_only(obj)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    own = [n.vector.copy() for n in mesh.corner_normals]
    known, result = {}, []
    for loop in mesh.loops:
        index, normal = loop.vertex_index, own[loop.index]
        if index not in known:
            hit, _, face, _ = tree.find_nearest(mesh.vertices[index].co)
            known[index] = None
            if hit is not None:
                ring = [dense.vertices[i] for i in dense.polygons[face].vertices]
                weights = poly_3d_calc([v.co for v in ring], hit)
                known[index] = sum((v.normal * w for v, w in zip(ring, weights)), Vector()).normalized()
        smooth = known[index]
        result.append(smooth if smooth is not None and smooth.dot(normal) > 0.86 else normal)
    mesh.normals_split_custom_set(result)


def sink_under(obj, covers):
    """Skin under a patch moves inwards a little: a light skin would otherwise poke through the patch."""
    for v in obj.data.vertices:
        for tree in covers:
            hit, normal, _, _ = tree.ray_cast(v.co - v.normal * 0.02 * STUD, v.normal, 0.14 * STUD)
            if hit is not None and normal.dot(v.normal) > 0.3:
                v.co -= v.normal * 0.035 * STUD
                break


DIRS = []
for _i in range(48):
    _z = 1 - (2 * _i + 1) / 48
    _r, _a = math.sqrt(1 - _z * _z), _i * math.pi * (3 - math.sqrt(5))
    DIRS.append(Vector((_r * math.cos(_a), _r * math.sin(_a), _z)))


def soft_shadow(mesh, tree, reach):
    """One value per vertex: how much of the sky it sees"""
    light, is_covered = [], []
    for v in mesh.vertices:
        hits = seen = 0
        origin = v.co + v.normal * 0.02 * STUD
        for d in DIRS:
            weight = d.dot(v.normal)
            if weight > 0.1:
                seen += weight
                if tree.ray_cast(origin, d, reach)[0]:
                    hits += weight
        light.append(1 - hits / max(seen, 1e-6))
        is_covered.append(tree.ray_cast(origin, v.normal, 0.25 * STUD)[0] is not None)
    around = [[] for _ in mesh.vertices]
    for edge in mesh.edges:
        a, b = edge.vertices
        around[a].append(b)
        around[b].append(a)
    # Nobody sees a vertex under a patch, but its darkness would run out over the big triangles beside the patch
    todo = {i for i, covered in enumerate(is_covered) if covered}
    while todo:
        ready = {i: [light[j] for j in around[i] if j not in todo] for i in todo}
        ready = {i: values for i, values in ready.items() if values}
        if not ready:
            break
        for i, values in ready.items():
            light[i] = sum(values) / len(values)
        todo -= set(ready)
    soft = [(k + sum(light[j] for j in ring) / len(ring)) / 2 if ring else k for k, ring in zip(light, around)]
    return [0.62 + 0.38 * k for k in soft]


def paint(objs, shade, soft=True, fade=None):
    """Vertex colour = gradient of the slot x soft shadow. A slot with a gradient gets a white material.
    shade: from the lowest to the highest point of the slot, fade: from its front (+Y) to its back"""
    fade = fade or {}
    verts, faces = [], []
    for name, obj in objs.items():
        # Eyes blink, glow and glass let light through: no shadow of them on the rest
        if part_of(name).startswith("eye") or slot_of(name).startswith(UNPAINTED):
            continue
        base = len(verts)
        verts += [v.co.copy() for v in obj.data.vertices]
        faces += [[base + i for i in p.vertices] for p in obj.data.polygons]
    tree = BVHTree.FromPolygons(verts, faces) if faces else None
    every = [v.co.z for o in objs.values() for v in o.data.vertices]
    low, high = min(every), max(max(every), min(every) + 1e-4)
    reach = (high - low) * 0.16
    spans = {}
    for name, obj in objs.items():
        axis = 1 if slot_of(name) in fade else 2
        zs = [v.co[axis] for v in obj.data.vertices]
        a, b = spans.get(slot_of(name), (1e9, -1e9))
        spans[slot_of(name)] = (min(a, *zs), max(b, *zs))
    for name, obj in objs.items():
        mesh, slot = obj.data, slot_of(name)
        flat = tree is None or not soft or slot.startswith(UNPAINTED + ("shine", "iris")) or part_of(name).startswith("eye")
        ramp = fade[slot][::-1] if slot in fade else shade.get(slot)
        axis = 1 if slot in fade else 2
        z0, z1 = spans[slot]
        layer = mesh.color_attributes.new(LAYER, "FLOAT_COLOR", "POINT")
        shadow = [1.0] * len(mesh.vertices) if flat else soft_shadow(mesh, tree, reach)
        for v, k in zip(mesh.vertices, shadow):
            if not flat:
                k *= 0.88 + 0.12 * (v.co.z - low) / (high - low)
            colour = (k, k, k)
            if ramp:
                colour = blend(ramp, (v.co[axis] - z0) / max(z1 - z0, 1e-6))
                if slot.startswith("glow"):
                    colour = [to_neon(c) for c in colour]
                colour = [k * linear(c) for c in colour]
            layer.data[v.index].color = (*colour, 1)
        mesh.color_attributes.active_color = layer
        if ramp:
            whiten(obj)


def whiten(obj):
    mat = obj.data.materials[0].copy() if obj.data.materials and obj.data.materials[0] else bpy.data.materials.new("white")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for link in list(bsdf.inputs["Base Color"].links):
        mat.node_tree.links.remove(link)
    bsdf.inputs["Base Color"].default_value = (1, 1, 1, 1)
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def remove_folds(bm):
    """Two triangles on the same three corners, back to back: decimating leaves them on the symmetry plane, and the
    exporter keeps only one of them, which is a hole. -> were there any?"""
    seen, folds = {}, []
    for face in bm.faces:
        twin = seen.pop(frozenset(face.verts), None)
        if twin:
            folds += [twin, face]
        else:
            seen[frozenset(face.verts)] = face
    if folds:
        bmesh.ops.delete(bm, geom=folds, context="FACES")
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-7)
    return bool(folds)


def drop_folds(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    if remove_folds(bm):
        bm.to_mesh(mesh)
    bm.free()


def open_edges(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bad = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    bm.free()
    return bad


def export(path, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_animations=False, export_skins=False, export_morph=False)


def finish(job):
    """-> {node name: object}; the finished meshes stay in the scene"""
    objs = load(job["src"])
    if not objs:
        raise RuntimeError("the model has no meshes")
    budget = job["budget"]
    dense = {n: o.data.copy() for n, o in objs.items()}
    trees = {n: bvh(m) for n, m in dense.items()}
    volume = {n: box_volume(m) for n, m in dense.items()}
    is_pet = job["kind"] == "pet"
    solid = [n for n in objs if not slot_of(n).startswith(("glass", "glow"))]
    shell_max = job.get("shell_max")
    shell = [n for n in objs if is_riding(n, job["name"])]
    done = {}
    if is_pet or shell_max or sum(tris(o.data) for o in objs.values()) > budget:
        for name, obj in objs.items():
            part = part_of(name)
            # Eye layers lie a hair apart: only the head may hide a part of them, never another layer
            home = "head" if part.startswith("eye") else part
            behind = [trees[n] for n in solid if n != name and part_of(n) == home and volume[n] > volume[name] * 1.2]
            if behind:
                drop_hidden(obj, behind)
        fixed = [n for n in objs if part_of(n).startswith("eye")] if is_pet else []
        eyes = sum(tris(objs[n].data) for n in fixed)
        if eyes > budget * 0.34:
            print(f"@@ NOTE {job['name']}: the eyes take {eyes} of {budget} triangles; use fewer segments in the source")
        goal = budget
        for _ in range(3):
            for name, want in shares(objs, goal, fixed, shell, shell_max).items():
                obj = objs[name]
                twin = re.sub(r"(L|R)(__|$)", lambda m: ("R" if m[1] == "L" else "L") + m[2], name, count=1)
                size = volume[name] ** (1 / 3) or 0.1
                if twin in done and twin != name and mirrored(dense[twin], dense[name], size):
                    materials = list(obj.data.materials)
                    obj.data = objs[twin].data.copy()
                    obj.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
                    obj.data.flip_normals()
                    obj.data.materials.clear()
                    for mat in materials:
                        obj.data.materials.append(mat)
                    continue
                have = tris(obj.data)
                if have > want * 1.03:
                    apply_mod(obj, "DECIMATE", ratio=want / have, symmetry_axis="X",
                              use_symmetry=mirrored(dense[name], dense[name], size))
                done[name] = True
            total = sum(tris(o.data) for o in objs.values())
            if total <= budget:
                break
            goal, done = goal - (total - budget) * 1.1 - 10, {}
    for name, obj in objs.items():
        apply_mod(obj, "TRIANGULATE")
        drop_folds(obj.data)
        smooth_normals(obj, dense[name], trees[name])
    if is_pet:
        for name in solid:
            if part_of(name).startswith("eye"):
                continue
            covers = [trees[n] for n in objs if n != name and part_of(n) == part_of(name) and volume[n] < volume[name] * 0.85]
            if covers:
                normals = [n.vector.copy() for n in objs[name].data.corner_normals]
                sink_under(objs[name], covers)
                objs[name].data.normals_split_custom_set(normals)
    paint(objs, job.get("shade", {}), job.get("soft", True), job.get("fade"))
    for name, obj in objs.items():
        obj.name = obj.data.name = f"{job['name']}__{re.sub(r'[.][0-9]+$', '', name)}"
    return {o.name: o for o in objs.values()}
