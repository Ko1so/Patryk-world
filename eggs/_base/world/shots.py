"""Pictures of the world kit, shaded about like in Roblox.

  python shots.py look <names...>     captures/look_<name>.png: four sides, black shapes, two tints, size next to the dummy
  python shots.py <scene>             captures/<scene>.png; scenes are the functions named scene_* in scenes.py
"""
import math
import shutil
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "tools")]
import blender  # noqa: E402
import kit  # noqa: E402
import look  # noqa: E402
import models  # noqa: E402
from common import die, save_image  # noqa: E402

_cache = {}
DAY = dict(ambient=(0.60, 0.63, 0.72), sun=2.3, sun_way=(-0.45, 0.8, -0.55), back=(128, 160, 196))


def model(name, folder=HERE):
    if (folder, name) not in _cache:
        import json
        spec = json.loads((folder / "pack.json").read_text(encoding="utf-8")) if (folder / "pack.json").exists() else {"rarity": "World"}
        import pack
        found = models.load_file(folder, spec["rarity"], name, pack.category_of(spec, name))
        found = found or die(f"{name}: build it first")
        # bl_scene shows vertex colours of glow parts as they are; the files hold what the game needs (kit.to_neon)
        if folder == HERE and "from_neon" not in (HERE.parent / "tools/bl_scene.py").read_text(encoding="utf-8"):
            for mesh in found["meshes"]:
                if mesh["kind"] == "glow":
                    mesh["col"] = kit.from_neon(mesh["col"])
        _cache[folder, name] = found
    return _cache[folder, name]


def turn(yaw=0, pitch=0, roll=0):
    """Degrees, like CFrame.fromEulerAnglesYXZ"""
    y, x, z = (math.radians(v) for v in (yaw, pitch, roll))
    ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    rx = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    rz = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return ry @ rx @ rz


def put(name, at=(0, 0, 0), yaw=0, pitch=0, roll=0, scale=1, tint=None, amount=1, pose=None, hide=(), parts=None, folder=HERE, part_scale=None):
    """-> the finished meshes of one model, placed. pose: {part: (yaw, pitch, roll[, x, y, z])}, parts: {part: colour}"""
    m, pose, out = model(name, folder), pose or {}, []
    world = {}

    def frame(part):
        if part not in world:
            joint, parent = m["parts"][part]
            joint, base = np.array(joint, "f8"), (np.eye(3), np.zeros(3)) if parent is None else frame(parent)
            p = pose.get(part, (0, 0, 0))
            r = turn(*p[:3])
            shift = np.array(p[3:6]) if len(p) > 3 else 0
            world[part] = (base[0] @ r, base[1] + base[0] @ (joint + shift - r @ joint))
        return world[part]
    root, size = turn(yaw, pitch, roll), np.ones(3) * scale
    for mesh in m["meshes"]:
        if mesh["part"] in hide:
            continue
        r, t = frame(mesh["part"])
        k = np.ones(3) * (part_scale or {}).get(mesh["part"], 1)
        joint = np.array(m["parts"][mesh["part"]][0])
        mid = r @ (joint + (mesh["offset"] - joint) * k) + t
        colour = np.array((parts or {}).get(mesh["part"], mesh["color"]), "f8")
        if tint is not None:
            colour = colour + (np.array(tint) - colour) * amount
        place = np.array(at, "f8") + root @ (mid * size)
        full = root @ r
        out.append(dict(mesh=mesh["name"], cf=[*place, *full.ravel()], size=(mesh["size"] * size * k).tolist(), color=colour.tolist(),
                        _mesh=mesh))
    return out


def shoot(scenes, label="world", samples=16):
    """scenes: [dict(name, size, eye, target, fov, items, ...)] -> {name: RGBA array}"""
    folder = Path(tempfile.mkdtemp(prefix="world_shots_"))
    try:
        meshes, jobs = {}, []
        for s in scenes:
            for item in s["items"]:
                meshes[item["mesh"]] = item["_mesh"]
            jobs.append({**DAY, **s, "items": [{k: v for k, v in i.items() if k != "_mesh"} for i in s["items"]]})
        models.save_meshes(folder / "meshes.npz", meshes)
        blender.run(str(HERE / "bl_shots.py"), dict(meshes=str(folder / "meshes.npz"), scenes=jobs, out=folder.as_posix(), samples=samples),
                    "world", label[:60])
        out = {s["name"]: np.load(folder / f"{s['name']}.npy") for s in scenes}
        print(f"blender {blender.run.seconds:.1f} s" + blender.waited())
        return out
    finally:
        shutil.rmtree(folder, ignore_errors=True)


def flat(data, back=DAY["back"]):
    return look.picture(data, back)


VIEWS = {"front34": (-0.55, 0.3, -1), "front": (0, 0.06, -1), "side": (-1, 0.1, 0.02), "back34": (0.6, 0.45, 1)}
CELL = 420


def look_models(names, folder=HERE):
    scenes = []
    for name in names:
        m = model(name, folder)
        low, high = m["center"] - m["size"] / 2, m["center"] + m["size"] / 2
        mid, reach = (low + high) / 2, np.linalg.norm(m["size"])
        away = reach * 0.5 / math.tan(math.radians(12)) * 0.98
        shots = [("front34", None), ("front", None), ("side", None), ("back34", None), ("front34", (0.98, 0.42, 0.3)), ("front34", (0.3, 0.36, 0.72))]
        for i, (view, tint) in enumerate(shots):
            way = np.array(VIEWS[view], "f8")
            eye = mid + way / np.linalg.norm(way) * away
            scenes.append(dict(name=f"{name}_{i}", size=(CELL, CELL), eye=eye.tolist(), target=mid.tolist(), fov=24, bloom=0.2,
                               items=put(name, tint=tint, folder=folder)))
        # Size: beside the stand-in of the player, seen with the lens of the show
        far = max(m["size"][1] * 1.5, m["size"][0] * 1.1, 9)
        if (HERE / "build/w_dummy.glb").exists():
            scenes.append(dict(name=f"{name}_6", size=(CELL, CELL), eye=(0, 5, -16), target=(0, 4 + m["size"][1] * 0.1, 0), fov=42,
                               items=put("w_dummy", (4.2, 0, 1), yaw=200) + put(name, (-1, -low[1] if low[1] < -0.3 and m["size"][1] < 40 else 0, far + m["size"][2] / 2), folder=folder)))
    done = shoot(scenes, "look " + ", ".join(names))
    for name in names:
        m = model(name, folder)
        out = Image.new("RGB", (CELL * 4, CELL * 2 + 26), (236, 238, 242))
        for i in range(4):
            cell = flat(done[f"{name}_{i}"])
            look.label(cell, list(VIEWS)[i])
            out.paste(cell, (i * CELL, 26))
        half = CELL // 2
        for i in range(4):
            out.paste(look.shape(done[f"{name}_{i}"]).resize((half, half), Image.LANCZOS), ((i % 2) * half, 26 + CELL + (i // 2) * half))
        for k, i in enumerate((4, 5, 6)):
            if f"{name}_{i}" in done:
                out.paste(flat(done[f"{name}_{i}"], (28, 24, 48) if i < 6 else DAY["back"]), ((k + 1) * CELL, 26 + CELL))
        size = " x ".join(f"{v:.1f}" for v in m["size"])
        look.label(out, f"{name}   {m['tris']} triangles, {len(m['meshes'])} meshes, {size} studs   parts: {', '.join(m['parts'])}"[:230], (8, 4), 14, look.INK)
        save_image(out, folder / "captures" / f"look_{name}.png")
        for problem in m["problems"]:
            print("PROBLEM", problem)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    if sys.argv[1] == "look":
        look_models(sys.argv[2:] or sorted(p.stem for p in (HERE / "build").glob("w_*.glb")))
    else:
        import scenes
        for word in sys.argv[1:]:
            getattr(scenes, "scene_" + word)()
