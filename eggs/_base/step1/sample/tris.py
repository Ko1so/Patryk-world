"""python tris.py file.glb ...  -> triangles per node"""
import json, struct, sys
for path in sys.argv[1:]:
    data = open(path, "rb").read()
    doc = json.loads(data[20:20 + struct.unpack_from("<I", data, 12)[0]])
    rows = {n["name"]: sum(doc["accessors"][p["indices"]]["count"] // 3 for p in doc["meshes"][n["mesh"]]["primitives"]) for n in doc["nodes"] if "mesh" in n}
    print(path, "TOTAL", sum(rows.values()), "meshes", len(rows))
    print("  " + " ".join(f"{k}:{v}" for k, v in rows.items()))
