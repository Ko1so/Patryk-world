#!/usr/bin/env python3
"""Validate a .glb 3D model against Roblox Studio production constraints.

Uses Python standard library only (zero pip dependencies).
Checks:
  - GLB 2.0 binary structure and file size
  - Triangle count per mesh (<= 10,000 hard limit; <= 3,000 prop target)
  - World-space bounding box in meters and Roblox studs (1 stud = 0.28 m)
  - Bottom-center pivot alignment (min_y ~= 0, center_x ~= 0, center_z ~= 0)
  - Named material slots exported by Sculta / Blender
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
from pathlib import Path
from typing import Any

METERS_PER_STUD = 0.28
GLB_MAGIC = b"glTF"
CHUNK_JSON = 0x4E4F534A
CHUNK_BIN = 0x004E4942

COMPONENT_FORMATS = {
    5120: ("b", 1),  # BYTE
    5121: ("B", 1),  # UNSIGNED_BYTE
    5122: ("h", 2),  # SHORT
    5123: ("H", 2),  # UNSIGNED_SHORT
    5125: ("I", 4),  # UNSIGNED_INT
    5126: ("f", 4),  # FLOAT
}

TYPE_COUNTS = {
    "SCALAR": 1,
    "VEC2": 2,
    "VEC3": 3,
    "VEC4": 4,
    "MAT2": 4,
    "MAT3": 9,
    "MAT4": 16,
}


def mat4_identity() -> list[float]:
    return [
        1.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, 0.0, 0.0, 1.0,
    ]


def mat4_mul(a: list[float], b: list[float]) -> list[float]:
    """Multiply two column-major 4x4 matrices (glTF convention)."""
    out = [0.0] * 16
    for col in range(4):
        for row in range(4):
            out[col * 4 + row] = (
                a[0 * 4 + row] * b[col * 4 + 0]
                + a[1 * 4 + row] * b[col * 4 + 1]
                + a[2 * 4 + row] * b[col * 4 + 2]
                + a[3 * 4 + row] * b[col * 4 + 3]
            )
    return out


def mat4_from_trs(
    t: list[float] | None,
    r: list[float] | None,
    s: list[float] | None,
) -> list[float]:
    tx, ty, tz = t if t else (0.0, 0.0, 0.0)
    qx, qy, qz, qw = r if r else (0.0, 0.0, 0.0, 1.0)
    sx, sy, sz = s if s else (1.0, 1.0, 1.0)

    x2, y2, z2 = qx + qx, qy + qy, qz + qz
    xx, xy, xz = qx * x2, qx * y2, qx * z2
    yy, yz, zz = qy * y2, qy * z2, qz * z2
    wx, wy, wz = qw * x2, qw * y2, qw * z2

    return [
        (1.0 - (yy + zz)) * sx,
        (xy + wz) * sx,
        (xz - wy) * sx,
        0.0,
        (xy - wz) * sy,
        (1.0 - (xx + zz)) * sy,
        (yz + wx) * sy,
        0.0,
        (xz + wy) * sz,
        (yz - wx) * sz,
        (1.0 - (xx + yy)) * sz,
        0.0,
        tx,
        ty,
        tz,
        1.0,
    ]


def transform_point(m: list[float], p: tuple[float, float, float]) -> tuple[float, float, float]:
    x, y, z = p
    return (
        m[0] * x + m[4] * y + m[8] * z + m[12],
        m[1] * x + m[5] * y + m[9] * z + m[13],
        m[2] * x + m[6] * y + m[10] * z + m[14],
    )


def parse_glb(path: Path) -> tuple[dict[str, Any], bytes]:
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError("File is too small to be a valid GLB.")

    magic, version, total_len = struct.unpack_from("<4sII", data, 0)
    if magic != GLB_MAGIC:
        raise ValueError(f"Invalid GLB magic header: {magic!r} (expected b'glTF').")
    if version != 2:
        raise ValueError(f"Unsupported glTF version: {version} (expected 2).")
    if total_len > len(data):
        raise ValueError(f"Truncated GLB: header declares {total_len} bytes, file has {len(data)}.")

    offset = 12
    gltf_json: dict[str, Any] | None = None
    bin_chunk = b""

    while offset + 8 <= total_len:
        chunk_len, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        chunk_data = data[offset : offset + chunk_len]
        offset += chunk_len
        if chunk_type == CHUNK_JSON:
            gltf_json = json.loads(chunk_data.decode("utf-8"))
        elif chunk_type == CHUNK_BIN:
            bin_chunk = chunk_data

    if gltf_json is None:
        raise ValueError("GLB contains no JSON chunk.")
    return gltf_json, bin_chunk


def read_positions(
    gltf: dict[str, Any],
    bin_chunk: bytes,
    accessor_idx: int,
) -> list[tuple[float, float, float]]:
    accessors = gltf.get("accessors", [])
    buffer_views = gltf.get("bufferViews", [])
    acc = accessors[accessor_idx]

    if acc.get("type") != "VEC3":
        return []

    comp_type = acc["componentType"]
    if comp_type not in COMPONENT_FORMATS:
        return []
    fmt_char, comp_size = COMPONENT_FORMATS[comp_type]
    count = int(acc["count"])

    bv_idx = acc.get("bufferView")
    if bv_idx is None:
        return []
    bv = buffer_views[bv_idx]
    base_offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    stride = int(bv.get("byteStride") or (comp_size * 3))
    elem_fmt = f"<3{fmt_char}"

    pts: list[tuple[float, float, float]] = []
    for i in range(count):
        pos_off = base_offset + i * stride
        if pos_off + comp_size * 3 > len(bin_chunk):
            break
        x, y, z = struct.unpack_from(elem_fmt, bin_chunk, pos_off)
        pts.append((float(x), float(y), float(z)))
    return pts


def primitive_triangle_count(gltf: dict[str, Any], prim: dict[str, Any]) -> int:
    accessors = gltf.get("accessors", [])
    mode = int(prim.get("mode", 4))  # 4 = TRIANGLES
    if "indices" in prim:
        count = int(accessors[prim["indices"]]["count"])
    elif "POSITION" in prim.get("attributes", {}):
        count = int(accessors[prim["attributes"]["POSITION"]]["count"])
    else:
        return 0

    if mode == 4:  # TRIANGLES
        return count // 3
    if mode in (5, 6):  # TRIANGLE_STRIP / TRIANGLE_FAN
        return max(0, count - 2)
    return 0


def node_local_matrix(node: dict[str, Any]) -> list[float]:
    if "matrix" in node:
        return [float(v) for v in node["matrix"]]
    return mat4_from_trs(node.get("translation"), node.get("rotation"), node.get("scale"))


def collect_mesh_instances(gltf: dict[str, Any]) -> list[tuple[int, list[float]]]:
    nodes = gltf.get("nodes", [])
    scenes = gltf.get("scenes", [])
    if not nodes:
        return [(idx, mat4_identity()) for idx in range(len(gltf.get("meshes", [])))]

    root_indices: list[int]
    if scenes:
        scene_idx = int(gltf.get("scene", 0))
        root_indices = list(scenes[scene_idx].get("nodes", []))
    else:
        children_set = {c for n in nodes for c in n.get("children", [])}
        root_indices = [i for i in range(len(nodes)) if i not in children_set]

    instances: list[tuple[int, list[float]]] = []

    def walk(node_idx: int, parent_m: list[float]) -> None:
        node = nodes[node_idx]
        world_m = mat4_mul(parent_m, node_local_matrix(node))
        if "mesh" in node:
            instances.append((int(node["mesh"]), world_m))
        for child_idx in node.get("children", []):
            walk(int(child_idx), world_m)

    for root in root_indices:
        walk(int(root), mat4_identity())

    if not instances and gltf.get("meshes"):
        instances = [(idx, mat4_identity()) for idx in range(len(gltf["meshes"]))]
    return instances


def validate_glb(
    path: Path,
    max_tris: int,
    warn_tris: int,
    max_size_mb: float,
    origin_tol: float,
) -> int:
    errors: list[str] = []
    warnings: list[str] = []

    if not path.is_file():
        print(f"[ERROR] File not found: {path}", file=sys.stderr)
        return 1

    file_bytes = path.stat().st_size
    file_mb = file_bytes / (1024.0 * 1024.0)
    if file_mb > max_size_mb:
        errors.append(f"File size {file_mb:.2f} MB exceeds limit ({max_size_mb:.2f} MB).")

    try:
        gltf, bin_chunk = parse_glb(path)
    except Exception as exc:
        print(f"[ERROR] Failed to parse GLB '{path}': {exc}", file=sys.stderr)
        return 1

    meshes = gltf.get("meshes", [])
    materials = [m.get("name", f"<unnamed:{i}>") for i, m in enumerate(gltf.get("materials", []))]
    if not meshes:
        errors.append("GLB contains zero meshes.")

    mesh_tris: list[tuple[str, int]] = []
    total_tris = 0
    for idx, mesh in enumerate(meshes):
        m_name = mesh.get("name", f"mesh_{idx}")
        tris = sum(primitive_triangle_count(gltf, p) for p in mesh.get("primitives", []))
        mesh_tris.append((m_name, tris))
        total_tris += tris
        if tris > max_tris:
            errors.append(f"Mesh '{m_name}' has {tris:,} triangles (Roblox max: {max_tris:,}).")
        elif tris > warn_tris:
            warnings.append(
                f"Mesh '{m_name}' has {tris:,} triangles (recommended prop target <= {warn_tris:,})."
            )

    min_x = min_y = min_z = math.inf
    max_x = max_y = max_z = -math.inf
    vertex_count = 0

    for mesh_idx, world_m in collect_mesh_instances(gltf):
        mesh = meshes[mesh_idx]
        for prim in mesh.get("primitives", []):
            pos_idx = prim.get("attributes", {}).get("POSITION")
            if pos_idx is None:
                continue
            pts = read_positions(gltf, bin_chunk, int(pos_idx))
            for pt in pts:
                wx, wy, wz = transform_point(world_m, pt)
                vertex_count += 1
                if wx < min_x:
                    min_x = wx
                if wy < min_y:
                    min_y = wy
                if wz < min_z:
                    min_z = wz
                if wx > max_x:
                    max_x = wx
                if wy > max_y:
                    max_y = wy
                if wz > max_z:
                    max_z = wz

    print(f"=== Roblox GLB Validation: {path} ===")
    print(f"File size     : {file_bytes:,} bytes ({file_mb:.3f} MB)")
    print(f"Meshes        : {len(meshes)} | Total triangles: {total_tris:,} | Vertices: {vertex_count:,}")
    for m_name, tris in mesh_tris:
        print(f"  - {m_name}: {tris:,} tris")
    print(f"Materials     : {', '.join(materials) if materials else '(none)'}")

    if vertex_count == 0:
        errors.append("No vertex POSITION data found in GLB.")
    else:
        sx, sy, sz = max_x - min_x, max_y - min_y, max_z - min_z
        cx, cz = (min_x + max_x) * 0.5, (min_z + max_z) * 0.5

        print(
            f"BBox (meters) : min=({min_x:.4f}, {min_y:.4f}, {min_z:.4f}) "
            f"max=({max_x:.4f}, {max_y:.4f}, {max_z:.4f})"
        )
        print(f"Size (meters) : X={sx:.4f} m, Y={sy:.4f} m, Z={sz:.4f} m")
        print(
            f"Size (studs)  : X={sx / METERS_PER_STUD:.2f}, "
            f"Y={sy / METERS_PER_STUD:.2f}, Z={sz / METERS_PER_STUD:.2f} "
            f"(1 stud = {METERS_PER_STUD} m)"
        )
        print(f"Pivot check   : min_y={min_y:.4f} m, center_x={cx:.4f} m, center_z={cz:.4f} m")

        if abs(min_y) > origin_tol:
            errors.append(
                f"Origin is not at model bottom: min_y={min_y:.4f} m (tolerance +/-{origin_tol} m). "
                "Align bottom to z=0 in Sculta (align_z0(0)) before exporting."
            )
        if abs(cx) > origin_tol or abs(cz) > origin_tol:
            warnings.append(
                f"Model footprint is off-center in XZ: center=({cx:.4f}, {cz:.4f}) m "
                f"(tolerance +/-{origin_tol} m)."
            )

    for w in warnings:
        print(f"[WARN]  {w}")
    for e in errors:
        print(f"[FAIL]  {e}")

    if errors:
        print("RESULT: FAILED")
        return 1

    print("RESULT: PASS")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Validate a .glb mesh against Roblox Studio limits (stdlib only).",
    )
    parser.add_argument("glb_path", type=Path, help="Path to the .glb file to validate.")
    parser.add_argument(
        "--max-tris",
        type=int,
        default=10_000,
        help="Maximum triangles allowed per mesh (default: 10000, Roblox Studio cap).",
    )
    parser.add_argument(
        "--warn-tris",
        type=int,
        default=3_000,
        help="Recommended triangle budget warning threshold for props (default: 3000).",
    )
    parser.add_argument(
        "--max-size-mb",
        type=float,
        default=25.0,
        help="Maximum .glb file size in MB (default: 25.0).",
    )
    parser.add_argument(
        "--origin-tol",
        type=float,
        default=0.02,
        help="Allowed deviation in meters for bottom-center origin check (default: 0.02).",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    return validate_glb(
        path=args.glb_path,
        max_tris=args.max_tris,
        warn_tris=args.warn_tris,
        max_size_mb=args.max_size_mb,
        origin_tol=args.origin_tol,
    )


if __name__ == "__main__":
    raise SystemExit(main())
