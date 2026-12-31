"""Proves that the parts move on their own: poses them around the #@joint lines of the .sculta source and renders.

  blender -b --factory-startup --python pose_test.py -- <pet.glb> <source.sculta> <out dir>
Same maths as Roblox needs: world = root * joint * pose * joint:Inverse() * offset
"""
import math
import re
import runpy
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

glb, source, out = sys.argv[sys.argv.index("--") + 1:]
here = Path(__file__).resolve().parent
joints = {m[0]: Vector([float(v) * 0.28 for v in m[1].split()]) for m in re.findall(r"#@joint (\w+) (.+)", Path(source).read_text(encoding="utf-8"))}
HEAD = ("head", "eyes", "earL", "earR")
# part -> (rotation in degrees, scale); parts in HEAD also follow the head
POSES = {
    "happy": {"head": ((0, 10, 0), 1), "earL": ((0, 14, 0), 1), "earR": ((-18, 10, 0), 1), "armL": ((95, 0, -20), 1),
              "armR": ((60, 0, 25), 1), "tail": ((0, 0, 28), 1), "legL": ((25, 0, 0), 1)},
    "blink": {"head": ((-8, -8, 0), 1), "eyes": ((0, 0, 0), (1, 1, 0.12)), "earL": ((10, 55, 0), 1), "earR": ((10, -55, 0), 1),
              "tail": ((-15, 0, -20), 1)},
}


def around(point, rotation, scale):
    scale = Vector((scale,) * 3) if isinstance(scale, (int, float)) else Vector(scale)
    turn = Euler([math.radians(a) for a in rotation]).to_matrix().to_4x4()
    return Matrix.Translation(point) @ turn @ Matrix.Diagonal((*scale, 1)) @ Matrix.Translation(-point)


jobs = []
for pose, moves in POSES.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(glb).resolve()))
    for obj in bpy.context.scene.objects:
        part = obj.name.split("__")[-2]
        matrix = around(joints[part], *moves[part]) if part in moves else Matrix.Identity(4)
        if part in HEAD and part != "head":
            matrix = around(joints["head"], *moves["head"]) @ matrix
        obj.data.transform(matrix)
    path = Path(out).resolve() / f"pose_{pose}.glb"
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    jobs.append(str(path))
sys.argv = [sys.argv[0], "--", out, "front34,front", "700", *jobs]
runpy.run_path(str(here / "render_glb.py"), run_name="__main__")
