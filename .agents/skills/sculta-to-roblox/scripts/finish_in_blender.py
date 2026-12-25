#!/usr/bin/env python3
"""Headless Blender finisher for Sculta-exported .glb assets targeting Roblox Studio.

Works both ways:
  1) Standard Python launcher (auto-detects Blender on PATH or Program Files):
       python finish_in_blender.py input.glb --out output.glb
  2) Direct Blender invocation:
       blender -b --factory-startup --python finish_in_blender.py -- input.glb --out output.glb

Pipeline performed inside Blender:
  - Imports input .glb cleanly
  - Runs Smart UV Project on all mesh objects
  - Applies smooth shading + crisp hard-surface edge control (optional Bevel + EdgeSplit/WeightedNormal)
  - Configures Principled BSDF PBR materials for Sculta named slots (metal, grip, wood, glass, etc.)
  - Exports Roblox-ready Y-up .glb with modifiers applied
"""

from __future__ import annotations

import argparse
import glob
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path

PBR_PRESETS: dict[str, dict[str, object]] = {
    "metal": {"base_color": (0.58, 0.62, 0.68, 1.0), "metallic": 0.90, "roughness": 0.28},
    "steel": {"base_color": (0.55, 0.60, 0.66, 1.0), "metallic": 0.92, "roughness": 0.25},
    "iron": {"base_color": (0.35, 0.37, 0.40, 1.0), "metallic": 0.88, "roughness": 0.40},
    "brass": {"base_color": (0.78, 0.60, 0.24, 1.0), "metallic": 0.92, "roughness": 0.26},
    "gold": {"base_color": (0.92, 0.74, 0.25, 1.0), "metallic": 0.95, "roughness": 0.20},
    "grip": {"base_color": (0.12, 0.12, 0.14, 1.0), "metallic": 0.0, "roughness": 0.85},
    "rubber": {"base_color": (0.10, 0.10, 0.11, 1.0), "metallic": 0.0, "roughness": 0.88},
    "plastic": {"base_color": (0.28, 0.30, 0.34, 1.0), "metallic": 0.0, "roughness": 0.42},
    "wood": {"base_color": (0.36, 0.22, 0.12, 1.0), "metallic": 0.0, "roughness": 0.65},
    "glass": {"base_color": (0.72, 0.86, 0.95, 1.0), "metallic": 0.0, "roughness": 0.08},
    "emissive": {
        "base_color": (0.20, 0.85, 1.0, 1.0),
        "metallic": 0.0,
        "roughness": 0.25,
        "emission": (0.20, 0.85, 1.0, 1.0),
        "emission_strength": 2.0,
    },
    "glow": {
        "base_color": (1.0, 0.60, 0.15, 1.0),
        "metallic": 0.0,
        "roughness": 0.25,
        "emission": (1.0, 0.60, 0.15, 1.0),
        "emission_strength": 2.0,
    },
}


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Finish a Sculta .glb in headless Blender (Smart UV, Auto Smooth/Bevel, PBR materials)."
    )
    parser.add_argument("input_glb", type=Path, help="Input .glb path exported from Sculta.")
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output .glb path (default: overwrites input_glb or writes <stem>_finished.glb if --suffix is set).",
    )
    parser.add_argument(
        "--blender-exe",
        type=str,
        default=None,
        help="Explicit path to blender executable (auto-detected if omitted).",
    )
    parser.add_argument(
        "--angle-limit",
        type=float,
        default=66.0,
        help="Smart UV Project angle limit in degrees (default: 66.0).",
    )
    parser.add_argument(
        "--island-margin",
        type=float,
        default=0.02,
        help="Smart UV Project island margin (default: 0.02).",
    )
    parser.add_argument(
        "--auto-smooth-angle",
        type=float,
        default=35.0,
        help="Hard-edge split / auto-smooth angle threshold in degrees (default: 35.0).",
    )
    parser.add_argument(
        "--bevel-width",
        type=float,
        default=0.0,
        help="Optional Bevel modifier width in meters (default: 0.0 = disabled to preserve Sculta tri budget).",
    )
    parser.add_argument(
        "--bevel-segments",
        type=int,
        default=1,
        help="Bevel modifier segments when --bevel-width > 0 (default: 1).",
    )
    parser.add_argument(
        "--preserve-existing-pbr",
        action="store_true",
        help="Keep Sculta's imported Principled BSDF colors/roughness instead of overriding with slot presets.",
    )
    return parser


def find_blender_executable(explicit: str | None) -> str | None:
    if explicit and Path(explicit).is_file():
        return explicit
    on_path = shutil.which("blender")
    if on_path:
        return on_path
    if os.name == "nt":
        candidates = sorted(
            glob.glob(r"C:\Program Files\Blender Foundation\*\blender.exe"),
            reverse=True,
        )
        if candidates:
            return candidates[0]
    elif sys.platform == "darwin":
        mac_exe = "/Applications/Blender.app/Contents/MacOS/Blender"
        if Path(mac_exe).is_file():
            return mac_exe
    return None


def extract_script_argv() -> list[str]:
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1 :]
    return sys.argv[1:]


def match_pbr_preset(material_name: str) -> dict[str, object] | None:
    lower = material_name.lower()
    for key, preset in PBR_PRESETS.items():
        if key in lower:
            return preset
    return None


def run_in_blender(args: argparse.Namespace) -> int:
    import bpy  # type: ignore[import-not-found]

    input_path = args.input_glb.resolve()
    if not input_path.is_file():
        print(f"[ERROR] Input GLB not found: {input_path}", file=sys.stderr)
        return 1

    output_path = (args.out if args.out else input_path).resolve()
    output_path.parent.mkdir(parents=True, exist_ok=True)

    # Start from a completely empty scene
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Import GLB
    bpy.ops.import_scene.gltf(filepath=str(input_path))

    mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not mesh_objects:
        print("[ERROR] No mesh objects found after importing GLB.", file=sys.stderr)
        return 1

    angle_rad = math.radians(args.auto_smooth_angle)
    uv_angle_rad = math.radians(args.angle_limit)

    for obj in mesh_objects:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj

        # Ensure UV map exists & run Smart UV Project
        if not obj.data.uv_layers:
            obj.data.uv_layers.new(name="UVMap")
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(
            angle_limit=uv_angle_rad,
            island_margin=args.island_margin,
            area_weight=0.0,
            correct_aspect=True,
            scale_to_bounds=False,
        )
        bpy.ops.object.mode_set(mode="OBJECT")

        # Smooth shading + crisp hard-surface edge split (Blender 4.x / 5.x safe)
        bpy.ops.object.shade_smooth()

        if args.bevel_width > 0.0:
            bevel = obj.modifiers.new(name="AutoBevel", type="BEVEL")
            bevel.width = args.bevel_width
            bevel.segments = max(1, args.bevel_segments)
            bevel.limit_method = "ANGLE"
            bevel.angle_limit = angle_rad

        edge_split = obj.modifiers.new(name="AutoSmoothSplit", type="EDGE_SPLIT")
        edge_split.use_edge_angle = True
        edge_split.split_angle = angle_rad
        edge_split.use_edge_sharp = True

        # Ensure PBR Principled BSDF materials on Sculta named slots
        if not obj.data.materials:
            default_mat = bpy.data.materials.new(name="default_pbr")
            obj.data.materials.append(default_mat)

        for slot in obj.material_slots:
            mat = slot.material
            if mat is None:
                continue
            if mat.node_tree is None:
                mat.use_nodes = True
            nodes = mat.node_tree.nodes
            links = mat.node_tree.links

            bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
            output_node = next((n for n in nodes if n.type == "OUTPUT_MATERIAL"), None)
            if bsdf is None:
                bsdf = nodes.new(type="ShaderNodeBsdfPrincipled")
            if output_node is None:
                output_node = nodes.new(type="ShaderNodeOutputMaterial")
            if not any(l.to_node == output_node and l.from_node == bsdf for l in links):
                links.new(bsdf.outputs["BSDF"], output_node.inputs["Surface"])

            preset = match_pbr_preset(mat.name)
            if preset and not args.preserve_existing_pbr:
                bsdf.inputs["Base Color"].default_value = preset["base_color"]
                bsdf.inputs["Metallic"].default_value = float(preset["metallic"])
                bsdf.inputs["Roughness"].default_value = float(preset["roughness"])
                if "emission" in preset and "Emission Color" in bsdf.inputs:
                    bsdf.inputs["Emission Color"].default_value = preset["emission"]
                    bsdf.inputs["Emission Strength"].default_value = float(
                        preset.get("emission_strength", 1.0)
                    )

    # Export Roblox-ready GLB
    bpy.ops.export_scene.gltf(
        filepath=str(output_path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )

    print(f"[OK] Finished {len(mesh_objects)} mesh(es) in Blender -> {output_path}")
    return 0


def main() -> int:
    script_argv = extract_script_argv()
    parser = build_parser()
    args = parser.parse_args(script_argv)

    try:
        import bpy  # noqa: F401
        in_blender = True
    except ImportError:
        in_blender = False

    if in_blender:
        return run_in_blender(args)

    blender_exe = find_blender_executable(args.blender_exe)
    if not blender_exe:
        print(
            "[ERROR] Blender executable not found on PATH or in Program Files. "
            "Install Blender or pass --blender-exe <path>.",
            file=sys.stderr,
        )
        return 1

    cmd = [
        blender_exe,
        "--background",
        "--factory-startup",
        "--python",
        str(Path(__file__).resolve()),
        "--",
        *script_argv,
    ]
    print(f"[INFO] Launching headless Blender: {blender_exe}")
    proc = subprocess.run(cmd, check=False)
    return proc.returncode


if __name__ == "__main__":
    raise SystemExit(main())
