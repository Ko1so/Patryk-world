"""Finished models as arrays, exactly as pack.py puts them into the game, for the render tools."""
import json
import sys

import numpy as np

import pack
from common import ROOT, TOOLS, load_spec, model_files, newest, rel, run, shared_folders

# The guide says 1.2 and 0.12; the tools speak up a little later
DEEPEST, THINNEST = 1.25, 0.1
# A thin leaf of something bigger than this is far away or meant to be thin
BIG = 6


def load_file(folder, rarity, file, category):
    """One build/<file>.glb -> pack.py's model dict (meshes with pos around their middle, studs, Roblox axes)"""
    path = folder / "build" / f"{file}.glb"
    if not path.exists():
        return None
    problems, warnings = len(pack.problems), len(pack.warnings)
    model = pack.build_model(f"{rarity.lower()}_{file}", category, pack.load(path, category), pack.joints_of(folder / f"{file}.sculta"))
    model["problems"], model["warnings"] = pack.problems[problems:], pack.warnings[warnings:]
    del pack.problems[problems:], pack.warnings[warnings:]
    return model


def load_pack(folder):
    """-> {key in the pack: model}; missing files are left out"""
    spec, out = load_spec(folder), {}
    for key, file, category in model_files(folder, spec):
        model = load_file(folder, spec["rarity"], file, category)
        if model:
            out[key] = model
    return out | pack.domes_of(folder, spec)


def thickness(model, part, count=80):
    """Thickness of the model below points spread evenly over a part, in studs. Points under another surface are left out."""
    own = [m for m in model["meshes"] if m["part"] == part]
    tri = np.concatenate([(m["pos"] + m["offset"])[m["tri"]] for m in own])
    every = np.concatenate([(m["pos"] + m["offset"])[m["tri"]] for m in model["meshes"]])
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    area = np.linalg.norm(normal, axis=1)
    rng = np.random.default_rng(1)
    picks = rng.choice(len(tri), count, p=area / area.sum())
    a, b = rng.random(count), rng.random(count)
    a, b = np.where(a + b > 1, 1 - a, a), np.where(a + b > 1, 1 - b, b)
    way = -normal[picks] / area[picks, None]
    start = tri[picks, 0] + (tri[picks, 1] - tri[picks, 0]) * a[:, None] + (tri[picks, 2] - tri[picks, 0]) * b[:, None] + way * 1e-4
    e1, e2 = every[:, 1] - every[:, 0], every[:, 2] - every[:, 0]
    out = []
    for origin, d in zip(start, way):
        h = np.cross(d, e2)
        det = (e1 * h).sum(1)
        with np.errstate(divide="ignore", invalid="ignore"):
            s = origin - every[:, 0]
            u = (s * h).sum(1) / det
            q = np.cross(s, e1)
            v = (q @ d) / det
            t = (e2 * q).sum(1) / det
            hit = (np.abs(det) > 1e-12) & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0)
        order = np.argsort(t[hit])
        # det < 0: the ray leaves a closed surface there. The sum tells how many surfaces are around the start.
        steps = np.where(det[hit][order] < 0, -1, 1)
        around = -steps.sum()
        if around == 1:
            gone = np.flatnonzero(around + np.cumsum(steps) == 0)
            if len(gone):
                out.append(float(t[hit][order][gone[0]]))
    return np.array(out)


def advice(model):
    """What is allowed but usually looks wrong in the game -> list of texts"""
    out, name, category = list(model.get("warnings", [])), model["name"], model["category"]
    if category == "shards" or "_fx_" in name:
        return out
    _, tall, deep = model["size"]
    most = pack.LIMITS["set"], pack.MESHES["set"]
    if category == "prop" and (model["tris"] > most[0] or len(model["meshes"]) > most[1]):
        out.append(f"{name}: {model['tris']} triangles, {len(model['meshes'])} meshes: fine for one big thing in the middle, too much for a set "
                   f"piece that stands around several times (at most {most[0]} and {most[1]})")
    low = (model["center"] - model["size"] / 2)[1]
    if category == "set" and abs(low) > 0.1:
        out.append(f"{name}: lowest point is {low:.2f}: it will {'hang over' if low > 0 else 'sink into'} the ground")
    if category in ("set", "giant", "base") or max(model["size"]) > BIG:
        return out
    if category == "pet" and deep > DEEPEST * tall:
        out.append(f"{name}: {deep / tall:.2f} times as deep as high (at most 1.2): players see it from the front, turn it side-on or bend it")
    for part in model["parts"]:
        found = thickness(model, part) if any(m["part"] == part for m in model["meshes"]) else np.array([])
        thin = found[found < THINNEST]
        if len(found) > 10 and len(thin) > 0.35 * len(found):
            out.append(f"{name}: {part} is only {np.median(thin):.2f} studs thick on {100 * len(thin) / len(found):.0f} % of its surface (at least 0.12)")
    return out


def data_file(folder):
    return ROOT / f"src/shared/Data/HatchModels/{load_spec(folder)['rarity']}.luau"


def ensure_packed(folder, is_mine=True):
    """Runs pack.py when a model or pack.json is newer than the packed data. is_mine: tell what is wrong with it"""
    spec, target = load_spec(folder), data_file(folder)
    sources = [folder / "pack.json", TOOLS / "pack.py", *(folder / "build").glob("*.glb"), *folder.glob("*.sculta")]
    dev = ROOT / f"eggs/_base/testplace/dev/{spec['rarity']}.luau"
    if target.exists() and dev.exists() and target.stat().st_mtime >= newest(sources):
        return
    done = run([sys.executable, TOOLS / "pack.py", folder])
    for line in (done.stdout + done.stderr).splitlines():
        if is_mine and line.startswith("PROBLEM") or done.returncode not in (0, 1):
            print("pack: " + line)
    if not target.exists():
        print(f"pack: {rel(target)} was not written")


def all_packs(folder, guests=()):
    """The egg's own models, the shared ones and those of the guest folders -> {mesh name: mesh}"""
    meshes = {}
    for source in [folder, *[f for f in [*shared_folders(), *guests] if f != folder]]:
        ensure_packed(source, source == folder)
        for model in load_pack(source).values():
            meshes |= {mesh["name"]: mesh for mesh in model["meshes"]}
    return meshes


def save_meshes(path, meshes):
    """Arrays for bl_scene.load_meshes(). meshes: {name: mesh}"""
    arrays, info = {}, []
    for i, (name, m) in enumerate(meshes.items()):
        arrays |= {f"pos{i}": m["pos"].astype("f4"), f"nrm{i}": m["nrm"].astype("f4"), f"col{i}": m["col"].astype("f4"),
                   f"tri{i}": m["tri"].astype("i4")}
        info.append(dict(name=name, kind=m["kind"], color=[float(v) for v in m["color"]], size=[float(v) for v in m["size"]],
                         offset=[float(v) for v in m["offset"]]))
    arrays["info"] = np.frombuffer(json.dumps(info).encode(), "u1")
    np.savez(path, **arrays)
