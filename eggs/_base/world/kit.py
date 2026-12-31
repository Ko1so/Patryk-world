"""Shared helpers of the world kit: noise, painted light, clean .glb files. Studs, Roblox axes (+Y up, front = -Z)."""
import json
import math
import struct
import subprocess
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent / "tools"
sys.path.insert(0, str(TOOLS))
import glb_dev  # noqa: E402

STUD = glb_dev.STUD


# ---- numbers -------------------------------------------------------------------------------------------------------

def mix(a, b, t):
    return a + (b - a) * t


def smooth(low, high, x):
    t = np.clip((np.asarray(x, "f8") - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, "f8")
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def rgb(text):
    text = text.lstrip("#")
    return np.array([int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def _hash(ix, iy, iz, seed):
    ix, iy, iz = (np.atleast_1d(v) for v in (ix, iy, iz))   # arrays wrap around silently, single numbers complain
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 16)) * 2246822519) & 0xFFFFFFFF
    out = ((h ^ (h >> 13)) & 0xFFFFFF) / 0xFFFFFF
    return out


def noise(p, seed=0):
    """Smooth value noise, 0..1. p: (..., 3)"""
    p = np.asarray(p, "f8")
    base = np.floor(np.atleast_2d(p)).astype("i8").reshape(p.shape)
    f = p - base
    f = f * f * f * (f * (f * 6 - 15) + 10)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                weight = ((f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1])
                          * (f[..., 2] if dz else 1 - f[..., 2]))
                out = out + weight * _hash(base[..., 0] + dx, base[..., 1] + dy, base[..., 2] + dz, seed)
    return out


def seal(pos, tri, angle=40, base=(1, 1, 1)):
    """Turns every loose fan or sheet of triangles so that the mesh is closed and looks outwards"""
    tri = np.array(tri)
    _, weld = np.unique(np.round(np.asarray(pos) * 20000).astype("i8"), axis=0, return_inverse=True)
    t = weld.reshape(-1)[tri]
    edges, turned, done = {}, np.zeros(len(tri), bool), np.zeros(len(tri), bool)
    for i, row in enumerate(t):
        for a, b in ((row[0], row[1]), (row[1], row[2]), (row[2], row[0])):
            edges.setdefault((min(a, b), max(a, b)), []).append((i, a < b))
    for start in range(len(tri)):
        if done[start]:
            continue
        done[start], todo = True, [start]
        while todo:
            i = todo.pop()
            row = t[i]
            for a, b in ((row[0], row[1]), (row[1], row[2]), (row[2], row[0])):
                near = edges[min(a, b), max(a, b)]
                if len(near) != 2:
                    continue
                mine = next(way for n, way in near if n == i)
                other, way = next(((n, w) for n, w in near if n != i), (None, None))
                if other is not None and not done[other]:
                    turned[other] = turned[i] ^ (way == mine)
                    done[other] = True
                    todo.append(other)
    tri[turned] = tri[turned][:, ::-1]
    mesh = solid(pos, tri, angle, base)
    return mesh if volume(mesh) > 0 else solid(pos, tri[:, ::-1], angle, base)


def fbm(p, octaves=4, seed=0, gain=0.5, step=2.03):
    p = np.asarray(p, "f8")
    out, power, total = 0, 1, 0
    for i in range(octaves):
        out = out + power * noise(p * step ** i + 17.3 * i, seed + i)
        total += power
        power *= gain
    return out / total


def turn_x(p, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return np.stack([p[:, 0], c * p[:, 1] - s * p[:, 2], s * p[:, 1] + c * p[:, 2]], 1)


def turn_z(p, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return np.stack([c * p[:, 0] - s * p[:, 1], s * p[:, 0] + c * p[:, 1], p[:, 2]], 1)


# ---- meshes: dict(pos, nrm, tri, col, base) ------------------------------------------------------------------------

def normals(pos, tri, angle=40):
    """Splits vertices at hard edges -> (index of the old vertex per new vertex, normals, triangles)"""
    pos, tri = np.asarray(pos, "f8"), np.asarray(tri, "i8")
    a, b, c = (pos[tri[:, i]] for i in range(3))
    face = np.cross(b - a, c - a)
    way = unit(face)
    _, weld = np.unique(np.round(pos * 20000).astype("i8"), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    around = [[] for _ in range(weld.max() + 1)]
    for t, row in enumerate(tri):
        for v in row:
            around[weld[v]].append(t)
    limit = math.cos(math.radians(angle))
    keep, new_nrm, new_tri, seen = [], [], np.empty_like(tri), {}
    for t, row in enumerate(tri):
        for k, v in enumerate(row):
            near = around[weld[v]]
            close = [n for n in near if way[n] @ way[t] >= limit]
            n = face[close].sum(0)
            size = np.linalg.norm(n)
            n = n / size if size > 1e-12 else way[t]
            key = (v, *np.round(n, 3))
            if key not in seen:
                seen[key] = len(keep)
                keep.append(v)
                new_nrm.append(n)
            new_tri[t, k] = seen[key]
    return np.array(keep), np.array(new_nrm), new_tri


def solid(pos, tri, angle=40, base=(1, 1, 1)):
    keep, nrm, tri = normals(pos, tri, angle)
    pos = np.asarray(pos, "f8")[keep]
    return dict(pos=pos, nrm=nrm, tri=tri, col=np.ones((len(pos), 3)), base=np.array(base, "f8"), keep=keep)


def join(items):
    pos, nrm, col, tri, start = [], [], [], [], 0
    for m in items:
        pos.append(m["pos"]); nrm.append(m["nrm"]); col.append(m["col"]); tri.append(np.asarray(m["tri"]) + start)
        start += len(m["pos"])
    return dict(pos=np.concatenate(pos), nrm=np.concatenate(nrm), col=np.concatenate(col), tri=np.concatenate(tri), base=items[0]["base"])


def open_edges(mesh):
    _, index = np.unique(np.round(mesh["pos"] * 20000).astype("i8"), axis=0, return_inverse=True)
    tri = index.reshape(-1)[mesh["tri"]]
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    way = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    n = index.max() + 1
    forward, count = np.unique(way[:, 0] * n + way[:, 1], return_counts=True)
    back = np.unique(way[:, 1] * n + way[:, 0])
    return int((~np.isin(forward, back)).sum() + (count > 1).sum())


def volume(mesh):
    a, b, c = (mesh["pos"][mesh["tri"][:, i]] for i in range(3))
    return float((a * np.cross(b, c)).sum() / 6)


# ---- painted light -------------------------------------------------------------------------------------------------

_z = 1 - (2 * np.arange(40) + 1) / 40
_a = np.arange(40) * math.pi * (3 - math.sqrt(5))
DIRS = np.stack([np.sqrt(1 - _z ** 2) * np.cos(_a), _z, np.sqrt(1 - _z ** 2) * np.sin(_a)], 1)


def openness(pos, nrm, solids, reach, ground=None):
    """How much of the sky each vertex sees, 0..1. solids: meshes that cast the shadow; ground: height of a floor"""
    every = np.concatenate([m["pos"][m["tri"]] for m in solids]).astype("f4")
    middle = every.mean(1)
    size = np.linalg.norm(every - middle[:, None], axis=2).max(1)
    key = np.round(np.concatenate([pos * 500, nrm * 20], 1)).astype("i8")
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    start = (pos[first] + nrm[first] * reach * 0.012).astype("f4")
    way = nrm[first].astype("f4")
    seen, light = np.zeros(len(first)), np.zeros(len(first))
    # Groups of neighbours, each only against the triangles that are near enough
    groups = [np.arange(len(first))]
    while max(map(len, groups)) > 160:
        groups = [half for g in groups for half in (np.array_split(
            g[np.argsort(start[g, np.argmax(np.ptp(start[g], axis=0))])], 2) if len(g) > 160 else [g])]
    for group in groups:
        centre = start[group].mean(0)
        room = np.linalg.norm(start[group] - centre, axis=1).max() + reach
        tri = every[np.linalg.norm(middle - centre, axis=1) < room + size]
        e1, e2, a0 = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0], tri[:, 0]
        s = start[group][:, None] - a0[None]
        q = np.cross(s, e1[None])
        far = (q * e2).sum(2)
        for d in DIRS.astype("f4"):
            weight = way[group] @ d
            up = weight > 0.08
            if not up.any():
                continue
            h = np.cross(d, e2)
            det = (e1 * h).sum(1)
            good = np.abs(det) > 1e-9
            inv = np.where(good, 1 / np.where(good, det, 1), 0)
            u, v, t = np.einsum("vtk,tk->vt", s[up], h) * inv, (q[up] @ d) * inv, far[up] * inv
            hit = ((u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4) & (t < reach) & good).any(1)
            if ground is not None and d[1] < 0:
                hit |= (start[group][up, 1] - ground) / -d[1] < reach
            seen[group[up]] += weight[up]
            light[group[up]] += weight[up] * ~hit
    return (light / np.maximum(seen, 1e-9))[back.reshape(-1)]


def bend(mesh):
    """Per vertex: > 0 on outer edges and tips, < 0 in folds. About -1..1"""
    pos, tri = mesh["pos"], mesh["tri"]
    _, weld = np.unique(np.round(pos * 20000).astype("i8"), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    n = weld.max() + 1
    a, b, c = (pos[tri[:, i]] for i in range(3))
    face = np.cross(b - a, c - a)
    way, total = np.zeros((n, 3)), np.zeros(n)
    for i in range(3):
        np.add.at(way, weld[tri[:, i]], face)
    way = unit(way)
    place = np.zeros((n, 3))
    place[weld] = pos
    out = np.zeros(n)
    t = weld[tri]
    for i, j in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)):
        d = place[t[:, j]] - place[t[:, i]]
        np.add.at(out, t[:, i], -(unit(d) * way[t[:, i]]).sum(1))
        np.add.at(total, t[:, i], 1)
    return np.clip(out / np.maximum(total, 1) * 2.2, -1, 1)[weld]


def facets(mesh):
    """Flat faces of a chiselled shape -> (face number per vertex, narrow = share 0..1 that says "this is a bevel")"""
    tri, pos = mesh["tri"], mesh["pos"]
    group = np.arange(len(pos))
    while True:   # connected through shared vertices = same smooth face
        low = group[tri].min(1)
        new = group.copy()
        np.minimum.at(new, tri.reshape(-1), np.repeat(low, 3))
        new = new[new]
        if (new == group).all():
            break
        group = new
    _, group = np.unique(group, return_inverse=True)
    a, b, c = (pos[tri[:, i]] for i in range(3))
    area = np.zeros(group.max() + 1)
    np.add.at(area, group[tri[:, 0]], np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2)
    low, high = np.full((len(area), 3), 1e9), np.full((len(area), 3), -1e9)
    np.minimum.at(low, group, pos)
    np.maximum.at(high, group, pos)
    return group, area / np.maximum(np.linalg.norm(high - low, axis=1), 1e-9)


def chisel(mesh, amount=0.12, edge=0.2, narrow=0.12, seed=3):
    """Every flat face gets its own brightness and the bevels between them catch the light"""
    group, width = facets(mesh)
    rng = np.random.default_rng(seed)
    own = rng.uniform(-amount, amount, len(width))
    k = np.where(width < narrow, edge, own)
    return k[group]


COOL, WARM = np.array([0.74, 0.84, 1.0]), np.array([1.0, 0.975, 0.92])


def tone(k, cool=COOL, warm=WARM):
    """Brightness -> colour: the shadows lean to the cool side, the light to the warm one"""
    k = np.clip(k, 0, 1)[:, None]
    return k * mix(np.asarray(cool), np.asarray(warm), smooth(0.25, 0.95, k))


def light_up(mesh, solids=None, foot=0.5, top=1.0, up=0.16, edge=0.12, shade=0.55, reach=None, low=None, high=None,
             spots=0.06, grain=0.35, seed=1, ground=None, cool=COOL, warm=WARM, curve=0.8, facet=0, narrow=0.12):
    """Paints a mesh: dark foot, lit top, soft shadow in the folds, light edges, a little variation"""
    pos, nrm = mesh["pos"], mesh["nrm"]
    solids = solids or [mesh]
    every = np.concatenate([m["pos"] for m in solids])
    low = every[:, 1].min() if low is None else low
    high = every[:, 1].max() if high is None else high
    size = np.linalg.norm(every.max(0) - every.min(0))
    h = np.clip((pos[:, 1] - low) / max(high - low, 1e-6), 0, 1)
    k = mix(foot, top, h ** curve)
    if shade:
        k = k * mix(1 - shade, 1, openness(pos, nrm, solids, reach or size * 0.22, ground))
    k = k + up * nrm[:, 1] * mix(0.6, 1, h) + edge * np.maximum(bend(mesh), -0.6)
    k = k + spots * (fbm(pos * grain * 10 / size + seed * 3.7, 3, seed) - 0.5) * 2
    if facet:
        k = k + chisel(mesh, facet, edge * 1.6, narrow, seed) * mix(0.6, 1, h)
    mesh["col"] = tone(np.clip(k, 0.06, 1), cool, warm)
    return mesh


# ---- files ---------------------------------------------------------------------------------------------------------

def linear(c):
    c = np.asarray(c, "f8")
    return np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4)


# On-screen brightness of Neon against the set value, as in HatchConfig.luau
NEON_IN = [0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.52]
NEON_OUT = [0, 0.005, 0.047, 0.125, 0.208, 0.306, 0.427, 0.584, 0.753, 0.93, 1.0]


def to_neon(col):
    """Wanted colour on a glow part -> the vertex colour that shows it. The game multiplies vertex and part colour and
    then brightens both: without this all painted glow would come out far too dark. White stays white."""
    return np.interp(col, NEON_OUT, NEON_IN) / 0.52


def from_neon(col):
    return np.interp(np.asarray(col) * 0.52, NEON_IN, NEON_OUT)


def write_glb(path, parts):
    """parts: {"<part>__<slot>": mesh}"""
    blob, views, accessors, meshes, nodes, materials = bytearray(), [], [], [], [], []

    def put(array, target, kind, ctype, normalized=False, bounds=False):
        blob.extend(b"\0" * (-len(blob) % 4))
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes, "target": target})
        blob.extend(array.tobytes())
        acc = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(array), "type": kind}
        if normalized:
            acc["normalized"] = True
        if bounds:
            acc["min"], acc["max"] = array.min(0).tolist(), array.max(0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    for name, m in parts.items():
        colour = np.ones((len(m["pos"]), 4))
        colour[:, :3] = linear(np.clip(to_neon(m["col"]) if name.split("__")[-1].startswith("glow") else m["col"], 0, 1))
        attr = {"POSITION": put((m["pos"] * STUD).astype("<f4"), 34962, "VEC3", 5126, bounds=True),
                "NORMAL": put(m["nrm"].astype("<f4"), 34962, "VEC3", 5126),
                "COLOR_0": put(np.round(colour * 65535).astype("<u2"), 34962, "VEC4", 5123, normalized=True)}
        index = put(np.asarray(m["tri"]).astype("<u4").reshape(-1), 34963, "SCALAR", 5125)
        materials.append({"name": name, "pbrMetallicRoughness": {
            "baseColorFactor": [*map(float, linear(m["base"])), 1], "metallicFactor": 0, "roughnessFactor": 0.5}})
        meshes.append({"name": name, "primitives": [{"attributes": attr, "indices": index, "material": len(materials) - 1}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
    blob.extend(b"\0" * (-len(blob) % 4))
    doc = {"asset": {"version": "2.0", "generator": "eggs/_base/world/kit.py"}, "scene": 0,
           "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "materials": materials,
           "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A)
                     + text + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def read(path):
    """Like glb_dev.meshes, but also for files whose nodes have transforms (Sculta shares one mesh between equal parts)"""
    doc, blob = glb_dev.read_glb(path)
    out = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        if "matrix" in node:
            full = np.array(node["matrix"], "f8").reshape(4, 4).T
            turn, shift = full[:3, :3], full[:3, 3]
        else:
            x, y, z, w = node.get("rotation", (0, 0, 0, 1))
            turn = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                             [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                             [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(node.get("scale", (1, 1, 1)))
            shift = np.array(node.get("translation", (0, 0, 0)), "f8")
        prim = doc["meshes"][node["mesh"]]["primitives"][0]
        attr = prim["attributes"]
        pos = glb_dev.accessor(doc, blob, attr["POSITION"]).astype("f8") @ turn.T + shift
        nrm = unit(glb_dev.accessor(doc, blob, attr["NORMAL"]).astype("f8") @ np.linalg.inv(turn))
        tri = glb_dev.accessor(doc, blob, prim["indices"]).reshape(-1, 3).astype("i8")
        if np.linalg.det(turn) < 0:
            tri = tri[:, ::-1]
        base = doc["materials"][prim["material"]].get("pbrMetallicRoughness", {}).get("baseColorFactor", [1, 1, 1, 1])[:3]
        out[node["name"]] = dict(pos=pos / STUD, nrm=nrm, tri=tri, col=np.ones((len(pos), 3)), base=glb_dev.srgb(base))
    return out


def sculta(source, target):
    """Evaluates a source strictly -> {"<part>__<slot>": mesh}; stops with Sculta's own words when it is not clean"""
    target.parent.mkdir(parents=True, exist_ok=True)
    run = subprocess.run(["sculta", "eval", "--strict", "--scene", "--out", str(target), str(source)], capture_output=True,
                         text=True, encoding="utf-8", errors="replace")
    said = run.stdout + run.stderr
    if run.returncode or said.count("WT=ok NM=0 B=0") != said.count("WT="):
        raise RuntimeError(f"{source.name}\n{said}")
    return read(target)
