"""Turn finished .glb packs into Luau data for the LOCAL TEST PLACE only (no upload needed).

  python glb_dev.py <out_folder> <pack.glb> [<pack.glb> ...]

Writes one ModuleScript per pack: { ["<node name>"] = "<base64>" }. The dev loader in the test place rebuilds the meshes
with EditableMesh. The published game never ships these files; it uses uploaded mesh ids.

Binary per mesh, little endian: u16 vertices, u16 triangles, then per vertex 3 f32 position (studs), 3 i16 normal,
3 u8 sRGB colour, 1 u8 pad, then per triangle 3 u16 indices.
"""
import base64
import json
import struct
import sys
from pathlib import Path

import numpy as np

STUD = 0.28
CTYPE = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    raw = Path(path).read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    blob = raw[20 + size + 8:]
    return doc, blob


def accessor(doc, blob, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    dtype, width = np.dtype(CTYPE[acc["componentType"]]), WIDTH[acc["type"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride") or dtype.itemsize * width
    rows = np.ndarray((acc["count"], width), dtype, blob, start, (stride, dtype.itemsize)).copy()
    if acc.get("normalized"):
        rows = rows.astype("f8") / np.iinfo(dtype).max
    return rows


def srgb(c):
    c = np.clip(np.asarray(c, "f8"), 0, 1)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * np.power(np.maximum(c, 1e-9), 1 / 2.4) - 0.055)


def meshes(path):
    """name -> dict(pos in studs, nrm, col sRGB 0..1, tri, base sRGB colour, material name)"""
    doc, blob = read_glb(path)
    out = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        for k in ("translation", "rotation", "scale", "matrix"):
            if k in node:
                identity = {"translation": [0, 0, 0], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}.get(k)
                if identity is None or not np.allclose(node[k], identity, atol=1e-6):
                    raise SystemExit(f"{path}: node {node['name']} has a transform ({k}); bake it first")
        prims = doc["meshes"][node["mesh"]]["primitives"]
        if len(prims) != 1:
            raise SystemExit(f"{path}: node {node['name']} has {len(prims)} materials; use one mesh per slot")
        prim = prims[0]
        attr = prim["attributes"]
        pos = accessor(doc, blob, attr["POSITION"]).astype("f8") / STUD
        nrm = accessor(doc, blob, attr["NORMAL"]).astype("f8")
        col = accessor(doc, blob, attr["COLOR_0"])[:, :3] if "COLOR_0" in attr else np.ones((len(pos), 3))
        tri = accessor(doc, blob, prim["indices"]).reshape(-1, 3).astype("i8")
        mat = doc["materials"][prim["material"]] if "material" in prim else {}
        base = mat.get("pbrMetallicRoughness", {}).get("baseColorFactor", [1, 1, 1, 1])[:3]
        out[node["name"]] = dict(pos=pos, nrm=nrm, col=srgb(col), tri=tri, base=srgb(base), mat=mat.get("name", ""))
    return out


def encode(m):
    n, t = len(m["pos"]), len(m["tri"])
    if n > 65535 or t > 20000:
        raise SystemExit("mesh too large")
    vert = np.zeros(n, dtype=[("p", "<f4", 3), ("n", "<i2", 3), ("c", "u1", 3), ("x", "u1")])
    vert["p"] = m["pos"]
    vert["n"] = np.clip(np.round(m["nrm"] * 32767), -32767, 32767)
    vert["c"] = np.round(m["col"] * 255)
    return base64.b64encode(struct.pack("<HH", n, t) + vert.tobytes() + m["tri"].astype("<u2").tobytes()).decode()


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1].startswith("-"):
        raise SystemExit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for path in sys.argv[2:]:
        rows = [f'\t["{name}"] = "{encode(m)}",' for name, m in meshes(path).items()]
        (out / (Path(path).stem + ".luau")).write_text("return {\n" + "\n".join(rows) + "\n}\n", encoding="utf-8", newline="\n")
        print(path, len(rows), "meshes")
