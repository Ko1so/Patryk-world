#!/usr/bin/env python3
"""Procedural Blender 5.x script to build the Sigma Patrik Bunny Test Pet.

Generates a Pet Simulator 99-style charcoal-black rounded cube bunny wearing
pixelated "Deal With It" sunglasses with white glint pixels, cute :3 bunny
mouth/nose/whiskers, recessed inner-ear cavities, stubby paws, fluffy tail,
and a chunky interlocking 3D metallic gold Cuban-link chain.

Roblox 3D Standards:
  - Scale: 1 stud = 0.28 m (~2.55 studs / 0.714 m tall including ears)
  - Axes: Blender +Z up -> glTF +Y up; Blender +Y front -> glTF -Z front
  - Origin: Bottom-center of combined bounding box (min_y=0, center_x=0, center_z=0)
  - Mesh budget: <= 3,000 tris per mesh object (0 warnings in validate_glb.py)

Usage:
  blender --background --python scripts/blender/build_test_sigma_pet.py -- \
    --out assets/models/test_sigma_patrik_pet.glb \
    --preview assets/raw_previews/test_sigma_patrik_pet_blender.png
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []

    parser = argparse.ArgumentParser(description="Build Sigma Patrik Bunny Test Pet in Blender.")
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("assets/models/test_sigma_patrik_pet.glb"),
        help="Output .glb file path.",
    )
    parser.add_argument(
        "--preview",
        type=Path,
        default=Path("assets/raw_previews/test_sigma_patrik_pet_blender.png"),
        help="Studio render preview PNG output path.",
    )
    parser.add_argument(
        "--samples",
        type=int,
        default=48,
        help="Cycles render samples for preview PNG (default: 48).",
    )
    return parser.parse_args(argv)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    base_color: tuple[float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.45,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.2,
    emission_color: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if emission_color is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_mesh_object(name: str, bm: bmesh.types.BMesh, material: bpy.types.Material) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def set_smooth_shading(obj: bpy.types.Object, smooth: bool = True) -> None:
    mesh = obj.data
    if isinstance(mesh, bpy.types.Mesh):
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
        mesh.update()


def apply_all_modifiers(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def join_objects(objs: list[bpy.types.Object], final_name: str) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = final_name
    joined.data.name = final_name
    return joined


def add_rounded_box(
    name: str,
    size: tuple[float, float, float],
    location: tuple[float, float, float],
    rotation_deg: tuple[float, float, float],
    bevel_width: float,
    bevel_segments: int,
    material: bpy.types.Material,
    subsurf_levels: int = 0,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel_width > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel_width,
            segments=bevel_segments,
            profile=0.55,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = create_mesh_object(name, bm, material)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rotation_deg), "XYZ")
    if subsurf_levels > 0:
        sub = obj.modifiers.new(name="Subsurf", type="SUBSURF")
        sub.levels = subsurf_levels
        sub.render_levels = subsurf_levels
        apply_all_modifiers(obj)
    set_smooth_shading(obj, True)
    return obj


def build_body_and_limbs(
    mat_body: bpy.types.Material,
    mat_inner_ear: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Build smooth rounded cube body, 4 stubby paws with toes, fluffy tail, and bunny ears."""
    created: list[bpy.types.Object] = []

    # 1. Main Pet Simulator 99 rounded cube torso (bottom of torso at Z = 0.050, top at Z = 0.450)
    # Center at Z = 0.250; size X=0.44, Y=0.41, Z=0.40
    body = add_rounded_box(
        name="PetBody",
        size=(0.44, 0.41, 0.40),
        location=(0.0, 0.0, 0.250),
        rotation_deg=(0.0, 0.0, 0.0),
        bevel_width=0.092,
        bevel_segments=3,
        material=mat_body,
        subsurf_levels=1,
    )
    created.append(body)

    # 2. Four cute stubby paws touching Z = 0.000 cleanly
    paw_coords = [
        ("PawFL", -0.118, 0.112, True),
        ("PawFR", 0.118, 0.112, True),
        ("PawBL", -0.118, -0.112, False),
        ("PawBR", 0.118, -0.112, False),
    ]
    for pname, px, py, is_front in paw_coords:
        paw = add_rounded_box(
            name=pname,
            size=(0.104, 0.106, 0.076),
            location=(px, py, 0.038),
            rotation_deg=(0.0, 0.0, 0.0),
            bevel_width=0.026,
            bevel_segments=2,
            material=mat_body,
            subsurf_levels=0,
        )
        created.append(paw)

        # Subtle sculpted cute rounded toes tucked cleanly into front paws
        if is_front:
            for ti, dx in enumerate((-0.026, 0.0, 0.026)):
                bm = bmesh.new()
                bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.017)
                bmesh.ops.scale(bm, vec=Vector((0.85, 0.90, 0.85)), verts=bm.verts)
                toe = create_mesh_object(f"{pname}_Toe{ti}", bm, mat_body)
                toe.location = Vector((px + dx, py + 0.036, 0.020))
                set_smooth_shading(toe, True)
                created.append(toe)

    # 3. Fluffy dark bunny tail on the back (-Y in Blender -> +Z back in glTF/Roblox)
    tail_puffs = [
        ((0.0, -0.214, 0.150), 0.050),
        ((-0.022, -0.218, 0.168), 0.036),
        ((0.022, -0.218, 0.164), 0.036),
        ((0.0, -0.226, 0.128), 0.034),
    ]
    for idx, (loc, rad) in enumerate(tail_puffs):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=rad)
        puff = create_mesh_object(f"TailPuff_{idx}", bm, mat_body)
        puff.location = Vector(loc)
        set_smooth_shading(puff, True)
        created.append(puff)

    # 4. Tall slightly outward-tilted chunky rounded bunny ears with recessed lighter grey inner cavities
    for side, sx, roll_deg in (("L", -1.0, -10.5), ("R", 1.0, 10.5)):
        ear_pivot = Vector((sx * 0.110, 0.008, 0.415))
        ear_rot = Euler((math.radians(-3.5), math.radians(roll_deg), math.radians(sx * 4.0)), "XYZ")
        ear_mat = Matrix.Translation(ear_pivot) @ ear_rot.to_matrix().to_4x4()

        # Outer ear silhouette (tapered softly toward the rounded top)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((0.136, 0.070, 0.305)), verts=bm.verts)
        bmesh.ops.translate(bm, vec=Vector((0.0, 0.0, 0.148)), verts=bm.verts)
        # Taper upper vertices slightly narrower for authentic bunny-ear silhouette
        for v in bm.verts:
            if v.co.z > 0.18:
                v.co.x *= 0.82
                v.co.y *= 0.86
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=0.026,
            segments=3,
            profile=0.55,
            affect="EDGES",
            clamp_overlap=True,
        )
        outer_ear = create_mesh_object(f"EarOuter_{side}", bm, mat_body)
        outer_ear.matrix_world = ear_mat
        set_smooth_shading(outer_ear, True)
        created.append(outer_ear)

        # Inner ear lighter charcoal recessed pad framed cleanly inside the raised dark ear rim
        bm_in = bmesh.new()
        bmesh.ops.create_cube(bm_in, size=1.0)
        bmesh.ops.scale(bm_in, vec=Vector((0.072, 0.016, 0.215)), verts=bm_in.verts)
        bmesh.ops.translate(bm_in, vec=Vector((0.0, 0.029, 0.140)), verts=bm_in.verts)
        for v in bm_in.verts:
            if v.co.z > 0.16:
                v.co.x *= 0.78
        bmesh.ops.bevel(
            bm_in,
            geom=list(bm_in.edges),
            offset=0.008,
            segments=2,
            profile=0.55,
            affect="EDGES",
            clamp_overlap=True,
        )
        inner_ear = create_mesh_object(f"EarInner_{side}", bm_in, mat_inner_ear)
        inner_ear.matrix_world = ear_mat
        set_smooth_shading(inner_ear, True)
        created.append(inner_ear)

    return created


def build_pixel_sunglasses(
    mat_frame: bpy.types.Material,
    mat_glint: bpy.types.Material,
) -> bpy.types.Object:
    """Build crisp stepped pixelated 'Deal With It' sunglasses + temple arms + white pixel glints."""
    parts: list[bpy.types.Object] = []

    # Pixel grid parameters on the front (+Y) face
    px = 0.0245  # pixel width/height in meters
    thick = 0.026  # frame front-to-back depth
    y_front = 0.222  # sits cleanly proud of the rounded body front (max Y ~ 0.205)
    z_top = 0.342

    # 19 columns centered around col 9 -> X = (col - 9) * px
    # Rows 0 (top bar) down to 4 (bottom stepped lens edge)
    # Row pattern matches the iconic Deal With It glasses in the reference image:
    lens_rows: dict[int, list[int]] = {
        0: list(range(0, 19)),  # Full solid top brow bar
        1: [1, 2, 3, 4, 5, 6, 7, 11, 12, 13, 14, 15, 16, 17],  # Full lenses, 3-px nose bridge gap
        2: [2, 3, 4, 5, 6, 7, 11, 12, 13, 14, 15, 16],  # Stepped outer corner
        3: [3, 4, 5, 6, 12, 13, 14, 15],  # Bottom lens step
    }

    # Build a single clean bmesh for all black lens/brow pixels (merges contiguous rows for low tri count!)
    bm_black = bmesh.new()
    for row, cols in lens_rows.items():
        # Group contiguous column runs so each horizontal strip is 1 box instead of 19 overlapping boxes!
        runs: list[tuple[int, int]] = []
        start = cols[0]
        prev = cols[0]
        for c in cols[1:]:
            if c == prev + 1:
                prev = c
            else:
                runs.append((start, prev))
                start = c
                prev = c
        runs.append((start, prev))

        zc = z_top - row * px
        for c0, c1 in runs:
            width = (c1 - c0 + 1) * px
            xc = ((c0 + c1) * 0.5 - 9.0) * px
            res = bmesh.ops.create_cube(bm_black, size=1.0)
            verts = res["verts"]
            bmesh.ops.scale(bm_black, vec=Vector((width, thick, px)), verts=verts)
            bmesh.ops.translate(bm_black, vec=Vector((xc, y_front, zc)), verts=verts)

    # Extra outer corner overhang pixels (row 1 at col 0 & col 18) for that sharp pixel brow wing
    for col in (0, 18):
        xc = (col - 9.0) * px
        res = bmesh.ops.create_cube(bm_black, size=1.0)
        verts = res["verts"]
        bmesh.ops.scale(bm_black, vec=Vector((px, thick, px * 0.75)), verts=verts)
        bmesh.ops.translate(bm_black, vec=Vector((xc, y_front, z_top - px * 0.88)), verts=verts)

    # Side temple arms extending backward along the sides of the head (X = ±0.228)
    for sx in (-1.0, 1.0):
        arm_x = sx * 0.228
        # Main straight temple arm
        res = bmesh.ops.create_cube(bm_black, size=1.0)
        verts = res["verts"]
        bmesh.ops.scale(bm_black, vec=Vector((0.020, 0.225, 0.024)), verts=verts)
        bmesh.ops.translate(bm_black, vec=Vector((arm_x, y_front - 0.112, z_top)), verts=verts)

        # Angled ear-hook tip dipping down slightly at the rear
        res_tip = bmesh.ops.create_cube(bm_black, size=1.0)
        verts_tip = res_tip["verts"]
        bmesh.ops.scale(bm_black, vec=Vector((0.020, 0.068, 0.024)), verts=verts_tip)
        bmesh.ops.rotate(
            bm_black,
            cent=Vector((0.0, 0.0, 0.0)),
            matrix=Euler((math.radians(32.0), 0.0, 0.0), "XYZ").to_matrix(),
            verts=verts_tip,
        )
        bmesh.ops.translate(bm_black, vec=Vector((arm_x, y_front - 0.238, z_top - 0.017)), verts=verts_tip)

    frame_obj = create_mesh_object("SunglassesFrame", bm_black, mat_frame)
    set_smooth_shading(frame_obj, False)
    parts.append(frame_obj)

    # White checkerboard pixel glints on BOTH lenses (proud of front face by 0.0025 m, zero z-fighting)
    # Matching the exact diagonal pixel-checkerboard sheen from the reference image:
    # Left lens cols 2..6, Right lens cols 12..16
    glint_coords = [
        # Left lens
        (1, 2), (1, 4),
        (2, 3), (2, 5),
        (3, 4), (3, 6),
        # Right lens
        (1, 12), (1, 14),
        (2, 13), (2, 15),
        (3, 14), (3, 16),
    ]
    bm_glint = bmesh.new()
    glint_size = px * 0.90
    glint_y = y_front + thick * 0.5 + 0.0022
    for row, col in glint_coords:
        xc = (col - 9.0) * px
        zc = z_top - row * px
        res = bmesh.ops.create_cube(bm_glint, size=1.0)
        verts = res["verts"]
        bmesh.ops.scale(bm_glint, vec=Vector((glint_size, 0.0045, glint_size)), verts=verts)
        bmesh.ops.translate(bm_glint, vec=Vector((xc, glint_y, zc)), verts=verts)

    glint_obj = create_mesh_object("SunglassesGlints", bm_glint, mat_glint)
    set_smooth_shading(glint_obj, False)
    parts.append(glint_obj)

    return join_objects(parts, "PixelSunglasses")


def build_tube_along_points(
    bm: bmesh.types.BMesh,
    points: list[Vector],
    radius: float,
    sides: int = 8,
) -> None:
    """Append a smooth rounded-cap 3D tube along a polyline into bm."""
    rings: list[list[bmesh.types.BMVert]] = []
    for i, pt in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == len(points) - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        up = Vector((0.0, 1.0, 0.0))
        if abs(tangent.dot(up)) > 0.95:
            up = Vector((0.0, 0.0, 1.0))
        normal = tangent.cross(up).normalized()
        binormal = tangent.cross(normal).normalized()

        ring: list[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            offset = (normal * math.cos(ang) + binormal * math.sin(ang)) * radius
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    # Cap both ends
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def build_face_details(mat_face: bpy.types.Material) -> bpy.types.Object:
    """Build cute rounded bunny nose, sculpted :3 smile, and cheek whiskers on front face (+Y)."""
    bm = bmesh.new()

    # 1. Cute rounded inverted-triangle bunny nose
    res = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=0.019)
    nose_verts = res["verts"]
    for v in nose_verts:
        # Flatten front-to-back and taper bottom slightly into a cute bunny nose
        v.co.x *= 1.18 if v.co.z > 0 else 0.72
        v.co.y *= 0.65
        v.co.z *= 0.88
    bmesh.ops.translate(bm, vec=Vector((0.0, 0.207, 0.232)), verts=nose_verts)

    # Helper to project (x, z) cleanly onto the rounded front face surface of the cube
    def front_pt(x: float, z: float, proud: float = 0.004) -> Vector:
        # Approximate rounded cube front bulge (flat center, gentle curve near edges)
        dx = max(0.0, abs(x) - 0.130)
        dz = max(0.0, abs(z - 0.250) - 0.115)
        y_surf = 0.205 - (dx * dx * 2.1 + dz * dz * 2.1)
        return Vector((x, y_surf + proud, z))

    # 2. Philtrum vertical stem down from nose
    build_tube_along_points(
        bm,
        [front_pt(0.0, 0.224), front_pt(0.0, 0.197)],
        radius=0.0055,
        sides=6,
    )

    # 3. Left & Right curved :3 bunny smile arcs
    for sx in (-1.0, 1.0):
        arc_pts: list[Vector] = []
        steps = 8
        for i in range(steps + 1):
            t = i / steps
            ang = math.pi * (1.0 - t)  # curves down and back up smoothly
            x = sx * (0.001 + t * 0.048)
            z = 0.201 - math.sin(ang) * 0.018
            arc_pts.append(front_pt(x, z))
        build_tube_along_points(bm, arc_pts, radius=0.0052, sides=6)

    # 4. Short cute whiskers on both cheeks (2 per side)
    for sx in (-1.0, 1.0):
        build_tube_along_points(
            bm,
            [front_pt(sx * 0.105, 0.222), front_pt(sx * 0.152, 0.230)],
            radius=0.0048,
            sides=6,
        )
        build_tube_along_points(
            bm,
            [front_pt(sx * 0.108, 0.200), front_pt(sx * 0.154, 0.190)],
            radius=0.0048,
            sides=6,
        )

    face_obj = create_mesh_object("FaceDetails", bm, mat_face)
    set_smooth_shading(face_obj, True)
    return face_obj


def add_cuban_link_to_bmesh(
    bm: bmesh.types.BMesh,
    center: Vector,
    tangent: Vector,
    outward: Vector,
    major_rx: float,
    major_ry: float,
    tube_r: float,
    twist_rad: float,
    u_segs: int = 10,
    v_segs: int = 6,
) -> None:
    """Create one chunky flattened oval Cuban-link torus directly into bm."""
    t_dir = tangent.normalized()
    n_dir = outward.normalized()
    # Orthonormal frame along chain curve
    b_dir = t_dir.cross(n_dir).normalized()
    n_dir = b_dir.cross(t_dir).normalized()

    # Rotate link around curve tangent for interlocking Cuban-link pitch
    cos_tw = math.cos(twist_rad)
    sin_tw = math.sin(twist_rad)
    n_rot = n_dir * cos_tw + b_dir * sin_tw
    b_rot = -n_dir * sin_tw + b_dir * cos_tw

    rings: list[list[bmesh.types.BMVert]] = []
    for i in range(u_segs):
        u = 2.0 * math.pi * i / u_segs
        cu, su = math.cos(u), math.sin(u)
        # Oval ring center point in the (t_dir, b_rot) plane
        spine = t_dir * (major_rx * cu) + b_rot * (major_ry * su)
        # Outward radial direction in the ring plane
        rad_dir = (t_dir * (cu / major_rx) + b_rot * (su / major_ry)).normalized()

        ring: list[bmesh.types.BMVert] = []
        for j in range(v_segs):
            v = 2.0 * math.pi * j / v_segs
            cv, sv = math.cos(v), math.sin(v)
            # Slightly flattened cross-section like a real Cuban curb link
            tube_off = rad_dir * (tube_r * cv * 1.12) + n_rot * (tube_r * sv * 0.78)
            ring.append(bm.verts.new(center + spine + tube_off))
        rings.append(ring)

    for i in range(u_segs):
        inext = (i + 1) % u_segs
        for j in range(v_segs):
            jnext = (j + 1) % v_segs
            bm.faces.new((rings[i][j], rings[inext][j], rings[inext][jnext], rings[i][jnext]))


def build_gold_cuban_chain(mat_gold: bpy.types.Material) -> bpy.types.Object:
    """Build a chunky 19-link 3D interlocking gold Cuban-link chain draped cleanly across the chest."""
    bm = bmesh.new()

    def chain_curve(t: float) -> Vector:
        # t in [-1, 1] sweeps smoothly across the front & rounded front-corners with zero body clipping!
        angle = t * math.radians(72.0)
        sx = math.sin(angle)
        cy = math.cos(angle)
        # Superellipse exponent 0.62 matches the rounded-cube corner bulge cleanly with generous clearance
        x = math.copysign(abs(sx) ** 0.62, sx) * 0.244
        y = (abs(cy) ** 0.62) * 0.236
        # Smooth draped catenary U-curve: lowest at center chest (Z = 0.114), rising up toward cheek corners
        z = 0.114 + (t * t) * 0.092
        return Vector((x, y, z))

    num_links = 19
    for idx in range(num_links):
        t = -1.0 + 2.0 * (idx / (num_links - 1))
        eps = 0.012
        p = chain_curve(t)
        p_prev = chain_curve(max(-1.0, t - eps))
        p_next = chain_curve(min(1.0, t + eps))
        tangent = (p_next - p_prev).normalized()

        # Outward surface normal pointing away from body center (0, 0, p.z)
        outward = Vector((p.x, p.y, 0.0)).normalized()
        # Alternating Cuban-link twist angles so every adjacent pair visibly interlocks!
        twist_rad = math.radians(36.0 if idx % 2 == 0 else -36.0)

        add_cuban_link_to_bmesh(
            bm=bm,
            center=p,
            tangent=tangent,
            outward=outward,
            major_rx=0.0295,
            major_ry=0.0185,
            tube_r=0.0102,
            twist_rad=twist_rad,
            u_segs=10,
            v_segs=6,
        )

    chain_obj = create_mesh_object("GoldCubanChain", bm, mat_gold)
    set_smooth_shading(chain_obj, True)
    return chain_obj


def normalize_bottom_center_origin(mesh_objs: list[bpy.types.Object]) -> tuple[Vector, Vector]:
    """Shift all mesh vertices so combined bbox has min_z=0, center_x=0, center_y=0, with identity transforms."""
    # First apply transforms so all geometry is in world space
    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    min_v = Vector((math.inf, math.inf, math.inf))
    max_v = Vector((-math.inf, -math.inf, -math.inf))
    for obj in mesh_objs:
        for v in obj.data.vertices:
            co = v.co
            min_v.x = min(min_v.x, co.x)
            min_v.y = min(min_v.y, co.y)
            min_v.z = min(min_v.z, co.z)
            max_v.x = max(max_v.x, co.x)
            max_v.y = max(max_v.y, co.y)
            max_v.z = max(max_v.z, co.z)

    shift = Vector((
        -(min_v.x + max_v.x) * 0.5,
        -(min_v.y + max_v.y) * 0.5,
        -min_v.z,
    ))
    for obj in mesh_objs:
        for v in obj.data.vertices:
            v.co += shift
        obj.data.update()

    new_min = min_v + shift
    new_max = max_v + shift
    return new_min, new_max


def smart_uv_unwrap(mesh_objs: list[bpy.types.Object]) -> None:
    for obj in mesh_objs:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")


def export_glb(mesh_objs: list[bpy.types.Object], out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]

    bpy.ops.export_scene.gltf(
        filepath=str(out_path.resolve()),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_animations=False,
    )


def render_studio_preview(
    bbox_min: Vector,
    bbox_max: Vector,
    preview_path: Path,
    samples: int,
) -> None:
    """Render a clean bright white studio 3/4 hero shot matching the reference image angle."""
    preview_path.parent.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene

    # Use Cycles CPU with OpenImageDenoise for crisp reflections on the gold chain & satin black body
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Bright studio white backdrop
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.94, 0.95, 0.97, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Soft studio floor shadow-catcher plane at Z = 0
    bm_floor = bmesh.new()
    bmesh.ops.create_grid(bm_floor, x_segments=1, y_segments=1, size=4.0)
    mat_floor = make_material("StudioFloor", (0.97, 0.97, 0.98), metallic=0.0, roughness=0.85)
    floor_obj = create_mesh_object("StudioFloor", bm_floor, mat_floor)
    floor_obj.location = Vector((0.0, 0.0, -0.001))

    # 3-Point Studio Softbox Lighting (warm rim highlight on top-left corner + crisp gold chain catchlights)
    lights_spec = [
        ("KeyLight", "AREA", (0.95, 1.35, 1.45), (0.0, 0.0, 0.34), 65.0, (1.0, 0.98, 0.95), 1.4),
        ("WarmRimLeft", "AREA", (-1.15, 0.75, 1.10), (0.0, 0.0, 0.36), 45.0, (1.0, 0.88, 0.72), 1.0),
        ("FillRight", "AREA", (1.20, -0.45, 0.70), (0.0, 0.0, 0.30), 28.0, (0.86, 0.92, 1.0), 1.2),
    ]
    for lname, ltype, loc, target, energy, color, size in lights_spec:
        ldata = bpy.data.lights.new(name=lname, type=ltype)
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name=lname, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = Vector(loc)
        direction = Vector(target) - lobj.location
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Hero 3/4 camera matching the reference image angle (front-left looking at +Y face!)
    center = (bbox_min + bbox_max) * 0.5
    cam_data = bpy.data.cameras.new("StudioCamera")
    cam_data.lens = 68.0
    cam_obj = bpy.data.objects.new("StudioCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = Vector((-0.78, 1.48, center.z + 0.24))
    look_dir = Vector((0.0, 0.02, center.z + 0.01)) - cam_obj.location
    cam_obj.rotation_euler = look_dir.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    scene.render.filepath = str(preview_path.resolve())
    bpy.ops.render.render(write_still=True)


def main() -> int:
    args = parse_args()
    clear_scene()

    # Author PBR materials in true linear RGB matching the Sigma Patrik Bunny reference image
    mat_body = make_material(
        "CharcoalVinylBody",
        base_color=(0.014, 0.015, 0.017),
        metallic=0.0,
        roughness=0.34,
        coat_weight=0.22,
        coat_roughness=0.24,
    )
    mat_inner_ear = make_material(
        "InnerEarSlate",
        base_color=(0.056, 0.059, 0.065),
        metallic=0.0,
        roughness=0.44,
    )
    mat_glasses = make_material(
        "PixelGlassesBlack",
        base_color=(0.004, 0.004, 0.005),
        metallic=0.04,
        roughness=0.18,
        coat_weight=0.28,
    )
    mat_glint = make_material(
        "PixelGlassesGlintWhite",
        base_color=(0.98, 0.99, 1.0),
        metallic=0.0,
        roughness=0.12,
        emission_color=(1.0, 1.0, 1.0),
        emission_strength=0.35,
    )
    mat_face = make_material(
        "FaceDetailsDark",
        base_color=(0.003, 0.003, 0.004),
        metallic=0.0,
        roughness=0.22,
    )
    mat_gold = make_material(
        "GoldCubanChain",
        base_color=(0.96, 0.62, 0.13),
        metallic=0.97,
        roughness=0.14,
    )

    # Build clean modular mesh groups (each <= 3,000 tris for 0 warnings in validate_glb.py)
    body_parts = build_body_and_limbs(mat_body, mat_inner_ear)
    body_obj = join_objects(body_parts, "SigmaPatrik_BodyAndEars")
    glasses_obj = build_pixel_sunglasses(mat_glasses, mat_glint)
    face_obj = build_face_details(mat_face)
    chain_obj = build_gold_cuban_chain(mat_gold)

    export_objs = [body_obj, glasses_obj, face_obj, chain_obj]

    # Align combined bounding box to bottom-center origin (min_z=0, center_x=0, center_y=0)
    bbox_min, bbox_max = normalize_bottom_center_origin(export_objs)

    # Unwrap clean UVs for Roblox PBR compatibility
    smart_uv_unwrap(export_objs)

    # Report per-mesh triangle counts before export
    total_tris = 0
    for obj in export_objs:
        tris = sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)
        total_tris += tris
        print(f"[BLENDER] Mesh '{obj.name}': {tris:,} tris")
    print(f"[BLENDER] Total triangles: {total_tris:,}")
    print(
        f"[BLENDER] Normalized BBox (Blender Z-up): min=({bbox_min.x:.4f}, {bbox_min.y:.4f}, {bbox_min.z:.4f}) "
        f"max=({bbox_max.x:.4f}, {bbox_max.y:.4f}, {bbox_max.z:.4f})"
    )

    # Export validated Roblox-ready .glb (Y-up, front facing -Z)
    export_glb(export_objs, args.out)
    print(f"[BLENDER] Exported GLB -> {args.out}")

    # Render bright studio 3/4 preview PNG (before deleting scene)
    render_studio_preview(bbox_min, bbox_max, args.preview, args.samples)
    print(f"[BLENDER] Rendered Preview -> {args.preview}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
