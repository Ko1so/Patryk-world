"""Pack the finished models of one egg for the game.

  python pack.py <egg folder> [--check]

Reads <egg folder>/pack.json and <egg folder>/build/*.glb and writes
  src/shared/Data/HatchModels/<Rarity>.luau      sizes, joints, colours (committed)
  eggs/_base/testplace/dev/<Rarity>.luau         mesh data for the LOCAL TEST PLACE only (git-ignored)
  assets/models/hatch/hatch_<rarity>.glb         the file to upload (committed)
and prints a budget table. Exit code 1 when a limit is broken.

pack.json:
  { "rarity": "Stellar",
    "pets":  { "Comet Fennec": "pet_comet_fennec", ... },     name in the game -> build/<file>.glb
    "props": ["prop_ufo", ...],                                build/<file>.glb, used as ctx:Prop("prop_ufo")
    "dome":  { "radius": 150, "stops": [[-1,"#1b1035"],[0,"#b95ac8"],[1,"#1e1450"]] } }
  "domes": { "dome": { "radius": 150, "style": "clouds", "stops": [...], "detail": "#fff6e0", "seed": 3 }, "dome_night": {...} }
                                              painted skies of 12 gores, all settings in sky.py; without "style" a plain dome
  "shards": false                             this egg opens instead of breaking (a vault door): no cracks, no egg_shards
  "giants": { "Kraken": ["prop_kraken_head", "prop_kraken_arm"] }      props that together are one giant (bigger limit)
  "base":   ["w_ground", ...]                 shared pack World only: things that are there once and may have many meshes
  "tiers":  { "Comet Fennec": "Rare" }        which show the preview tools use for a pet; else eggs/briefs.json counts
build/egg.glb and build/egg_shards.glb are always expected, but not for shared packs ("shared": true) and not for the
packs "Secrets" and "Exclusives" (pets of any egg) as long as they have no egg.sculta.

Node names: <part>__<slot> (a leading "<file>__" is dropped). Slots glow*, glass* and metal* keep their own material, in a
dome also sky*; every other slot of a part is merged into one "skin" mesh with its colours painted on the vertices.
The slot that covers most of a pet is its coat, or name one with "#@coat <slot>". It gets meshes of its own ("coat"),
because gold, silver and diamond pets recolour it.
Joints come from "#@joint <part> <x> <y> <z> [parent]" lines in <egg folder>/<file>.sculta (Sculta axes, studs).
"""
import json
import math
import os
import re
import struct
import sys
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import glb_dev

ROOT = Path(__file__).resolve().parents[3]
STUD = 0.28
# EGG_GUIDE.md section 4; set piece, giant and dome from eggs/WORLD_SHOWS.md section 5
LIMITS = {"pet": 4600, "egg": 3600, "shards": 9500, "prop": 3200, "set": 1500, "giant": 9000, "base": 6000, "dome": 8000, "gores": 8000}
MESHES = {"pet": 16, "egg": 8, "shards": 40, "prop": 8, "set": 3, "giant": 14, "base": 60, "dome": 1, "gores": 12}
COAT_EXTRA = 3   # more meshes for pets whose coat shares a part with other colours
EGG_SIZE = (3.6, 3.9, 3.0)   # studs: wide, tall, deep. Players carry it and it stands in the incubator
KINDS = ("glow", "glass", "metal", "sky")
HEAD_PARTS = re.compile(r"^(eyes?|eyeL|eyeR|ear[LR]?|jaw|horn.*|hat.*|crown.*|hair.*|antenna.*|brow.*|snout|beak)$")
# On-screen brightness of Neon against the set value, measured in Studio (see HatchConfig.luau)
NEON_IN = [0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.52]
NEON_OUT = [0, 0.005, 0.047, 0.125, 0.208, 0.306, 0.427, 0.584, 0.753, 0.93, 1.0]
GUESTS = ("Secrets", "Exclusives")   # their pets come out of other eggs, see HatchModels.FindPet
problems, warnings = [], []


def has_egg(folder, spec):
    if spec.get("shared"):
        return False
    return spec["rarity"] not in GUESTS or (folder / "egg.sculta").exists() or (folder / "build/egg.glb").exists()


def has_shards(spec):
    return spec.get("shards", True) is not False


def giants_of(spec):
    """-> {name of the giant: [files]}"""
    return {name: [files] if isinstance(files, str) else list(files) for name, files in spec.get("giants", {}).items()}


def category_of(spec, file):
    """Which limits a model in build/ has: pet, egg, shards, giant, base (the floor and other things that are there once),
    set (one of the many things around the stage) or prop"""
    if file in ("egg", "egg_shards"):
        return "egg" if file == "egg" else "shards"
    if file.startswith("pet_"):
        return "pet"
    if any(file in files for files in giants_of(spec).values()):
        return "giant"
    if file in spec.get("base", []):
        return "base"
    return "set" if file.startswith("w_") else "prop"


def save(path, data):
    """In one step: another tool may be reading the old file"""
    path.parent.mkdir(parents=True, exist_ok=True)
    part = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    part.write_bytes(data)
    for attempt in range(40):
        try:
            os.replace(part, path)
            return
        except PermissionError:  # Windows: somebody has it open
            time.sleep(0.05)
    os.remove(part)
    raise SystemExit(f"ERROR cannot write {path}: another program keeps it open")


def hex_rgb(text):
    text = text.lstrip("#")
    return np.array([int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def joints_of(path):
    """part -> (joint in Roblox axes, parent)"""
    out = {}
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            m = re.match(r"#@joint\s+(\w+)\s+(\S+)\s+(\S+)\s+(\S+)(?:\s+(\w+))?", line)
            if m:
                x, y, z = (float(m.group(i)) for i in (2, 3, 4))
                out[m.group(1)] = ((x, z, -y), m.group(5))
    return out


def kind_of(slot, category):
    for kind in KINDS:
        # A pet may have a slot "skyblue"; only a dome is a sky
        if slot.startswith(kind) and (kind != "sky" or category == "dome"):
            return kind
    return "skin"


def area(m):
    a, b, c = (m["pos"][m["tri"][:, i]] for i in range(3))
    return float(np.linalg.norm(np.cross(b - a, c - a), axis=1).sum()) / 2


def coat_parts(entries, source, meshes):
    """The slot that covers most of a pet is its coat: gold and diamond finishes recolour it. -> slot, parts where the
    coat gets a mesh of its own. A part that also has other colours needs one mesh more, so small ones may go without."""
    size, mixed = {}, {}
    for part, slot, kind, m in entries:
        if kind in ("skin", "metal") and not part.startswith("eye"):
            size[slot] = size.get(slot, 0) + area(m)
    named = re.search(r"(?m)^\s*#@coat\s+(\w+)", source.read_text(encoding="utf-8")) if source.exists() else None
    if named and not any(slot == named[1] for _, slot, _, _ in entries):
        problems.append(f"{source.name}: #@coat {named[1]}: no part uses that slot; there are: "
                        + ", ".join(sorted({slot for _, slot, _, _ in entries})))
        named = None
    if not size and not named:
        return None, set()
    coat = named[1] if named else max(size, key=size.get)
    own = set()
    for part in {e[0] for e in entries}:
        slots = {(slot, kind) for p, slot, kind, _ in entries if p == part}
        kinds = {kind for slot, kind in slots if slot == coat}
        if kinds and any(slot != coat and kind in kinds for slot, kind in slots):
            mixed[part] = sum(area(m) for p, slot, _, m in entries if p == part and slot == coat)
        elif kinds:
            own.add(part)
    order = sorted(mixed, key=mixed.get, reverse=True)
    room = max(0, MESHES["pet"] + COAT_EXTRA - meshes)
    if order[room:]:
        warnings.append(f"{source.stem}: too many meshes to split off the coat of {', '.join(order[room:])}: "
                        "gold and diamond pets keep the normal colour there")
    return coat, own | set(order[:room])


def load(path, category):
    """-> list of (part, kind, colour, pos, nrm, col, tri, is coat) with one entry per finished mesh"""
    source = path.parent.parent / f"{path.stem}.sculta"
    groups, entries = {}, []
    for name, m in glb_dev.meshes(path).items():
        bits = name.split("__")
        if bits[0] == path.stem or len(bits) > 2:
            bits = bits[1:]
        if len(bits) == 1:
            if category == "pet":
                warnings.append(f'{path.stem}: mesh "{bits[0]}" has no "__slot" in its name. A helper shape? Then start its name '
                                f'with "_", or a second copy of it ends up in the pet. Else write <part>__<slot> = ... : the name '
                                f'before the "=" counts, not the one in mat()')
            bits = ["shell" if category == "egg" else "body", bits[0]]
        part, slot = bits[0], re.sub(r"\.\d+$", "", bits[1])
        entries.append((part, slot, kind_of(slot, category), m))

    def key_of(part, slot, kind, m):
        return part, kind, tuple(np.round(m["base"], 2)) if kind in ("glow", "glass") else None, slot == coat and part in own

    coat, own = None, set()
    if category == "pet":
        coat, own = coat_parts(entries, source, len({key_of(*e) for e in entries}))
    for entry in entries:
        groups.setdefault(key_of(*entry), []).append(entry[3])
    painted = [(m["col"] * m["base"]).max(0) for key, items in groups.items() if key[3] for m in items]
    coat_colour = np.maximum(np.max(painted, 0), 1 / 255) if painted else None
    out = []
    for key, items in groups.items():
        part, kind, _, is_coat = key
        bases = {tuple(np.round(m["base"], 3)) for m in items}
        single = len(bases) == 1 and kind != "sky"
        pos, nrm, col, tri, start = [], [], [], [], 0
        for m in items:
            pos.append(m["pos"]); nrm.append(m["nrm"]); tri.append(m["tri"] + start)
            shade = m["col"] if single else m["col"] * m["base"]
            if kind == "sky":
                shade = np.interp(shade, NEON_OUT, NEON_IN)
            col.append(shade)
            start += len(m["pos"])
        colour = items[0]["base"] if single else np.ones(3)
        if is_coat:
            # One colour for the whole coat; only light and shade stay painted, also under a "#@shade"
            col = [np.concatenate(col) * colour / coat_colour]
            colour = coat_colour
        out.append((part, kind, colour, *map(np.concatenate, (pos, nrm, col, tri)), is_coat))
    return out


def make_dome(spec):
    seg, rings, radius = 40, 24, spec.get("radius", 150)
    stops = sorted((h, hex_rgb(c)) for h, c in spec["stops"])
    heights = [h for h, _ in stops]
    pos, col, tri = [], [], []
    for r in range(rings + 1):
        y = math.sin((r / rings - 0.5) * math.pi)
        flat = math.sqrt(max(0, 1 - y * y))
        c = [np.interp(y, heights, [s[1][k] for s in stops]) for k in range(3)]
        for s in range(seg):
            a = s / seg * 2 * math.pi
            pos.append((radius * flat * math.cos(a), radius * y, radius * flat * math.sin(a)))
            col.append(np.interp(c, NEON_OUT, NEON_IN))
    for r in range(rings):
        for s in range(seg):
            a, b, c, d = r * seg + s, (r + 1) * seg + s, (r + 1) * seg + (s + 1) % seg, r * seg + (s + 1) % seg
            tri += [(c, b, a), (d, c, a)]
    pos = np.array(pos, "f8")
    return [("dome", "sky", np.ones(3), pos, -pos / radius, np.array(col), np.array(tri, "i8"))]


def build_model(name, category, parts, joints):
    used = sorted({p[0] for p in parts})
    meshes, everything, tris, seen = [], [], 0, {}
    for part, kind, colour, pos, nrm, col, tri, *coat in parts:
        is_coat = coat == [True]
        # drop degenerate triangles, Roblox rejects them
        a, b, c = (pos[tri[:, i]] for i in range(3))
        tri = tri[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-7]
        if not len(tri):
            continue
        low, high = pos[np.unique(tri)].min(0), pos[np.unique(tri)].max(0)
        mid = (low + high) / 2
        key = f"{name}__{part}__{'coat' if is_coat else kind}"
        seen[key] = seen.get(key, 0) + 1
        if seen[key] > 1:
            key += str(seen[key])
        meshes.append(dict(name=key, part=part, kind=kind, color=colour, size=high - low, offset=mid,
                           pos=pos - mid, nrm=nrm, col=np.clip(col, 0, 1), tri=tri, coat=is_coat))
        everything += [low, high]
        tris += len(tri)
        if len(tri) > 10000:
            problems.append(f"{key}: {len(tri)} triangles in one mesh (house limit 10,000)")
    low, high = np.min(everything, 0), np.max(everything, 0)
    table, loose = {}, []
    for part in used:
        joint, parent = joints.get(part, (None, None))
        if joint is None:
            own = [m for m in meshes if m["part"] == part]
            joint = np.mean([m["offset"] for m in own], 0) if own else (0, 0, 0)
            if category == "pet" and part not in ("torso", "body") and not part.startswith("shard"):
                loose.append(part)
        if parent is None and category == "pet":
            root = "torso" if "torso" in used else ("body" if "body" in used else None)
            if HEAD_PARTS.match(part) and "head" in used:
                parent = "head"
            elif part != root and not part.startswith("leg"):
                parent = root
        if parent is not None and parent not in used:
            problems.append(f"{name}: parent {parent} of {part} does not exist")
            parent = None
        table[part] = (joint, parent)
    if loose:
        problems.append(f"{name}: no #@joint line for {', '.join(loose)}: they turn around their middle")
    limit, count = LIMITS[category], MESHES[category] + (COAT_EXTRA if category == "pet" else 0)
    # The ground of the world kit is a w_ model too, and no set piece: only a warning
    found = warnings if category == "set" else problems
    if tris > limit:
        found.append(f"{name}: {tris} triangles, limit {limit}")
    if len(meshes) > count:
        found.append(f"{name}: {len(meshes)} meshes, limit {count}")
    if category == "egg":
        for word, value, most in zip(("wide", "tall", "deep"), high - low, EGG_SIZE):
            if value > most + 0.02:
                problems.append(f"{name}: {value:.2f} studs {word}, limit {most}")
    if category in ("pet", "egg") and abs(low[1]) > 0.06:
        problems.append(f"{name}: lowest point is {low[1]:.2f}, must stand on 0")
    return dict(name=name, category=category, size=high - low, center=(low + high) / 2, parts=table,
                meshes=meshes, tris=tris)


def domes_of(folder, spec):
    """All skies of an egg -> {key in the pack: model}. The render tools use it too, so add new kinds of skies here"""
    out = {}
    for key, recipe in {"dome": spec.get("dome"), **spec.get("domes", {})}.items():
        if not recipe:
            continue
        name = f"{spec['rarity'].lower()}_{key}"
        if "style" in recipe:
            import sky
            out[key] = build_model(name, "gores", sky.make(recipe), sky.joints(recipe))
        else:
            out[key] = build_model(name, "dome", make_dome(recipe), {})
    return out


def num(v):
    text = f"{v:.4f}".rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


def vec(v):
    return "Vector3.new(" + ", ".join(num(x) for x in v) + ")"


def rgb(c):
    return "Color3.fromRGB(" + ", ".join(str(int(round(float(x) * 255))) for x in c) + ")"


def write_luau(path, rarity, models):
    rows = ["--!strict", "-- GENERATED by eggs/_base/tools/pack.py. Do not edit: change the model and pack again.", "",
            "return {"]
    for key, model in models.items():
        rows += [f'\t["{key}"] = {{', f'\t\tName = "{model["name"]}",', f"\t\tSize = {vec(model['size'])},",
                 f"\t\tCenter = {vec(model['center'])},", "\t\tParts = {"]
        for part, (joint, parent) in model["parts"].items():
            tail = f', Parent = "{parent}"' if parent else ""
            rows.append(f"\t\t\t{part} = {{ Joint = {vec(joint)}{tail} }},")
        rows += ["\t\t},", "\t\tMeshes = {"]
        for m in model["meshes"]:
            rows += ["\t\t\t{", f'\t\t\t\tName = "{m["name"]}",', f'\t\t\t\tPart = "{m["part"]}",',
                     f'\t\t\t\tKind = "{m["kind"]}",', f"\t\t\t\tColor = {rgb(m['color'])},",
                     f"\t\t\t\tSize = {vec(m['size'])},", f"\t\t\t\tOffset = {vec(m['offset'])},"]
            rows += (["\t\t\t\tCoat = true,"] if m["coat"] else []) + ["\t\t\t},"]
        rows += ["\t\t},", "\t},"]
    save(path, "\n".join(rows + ["}", ""]).encode())


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def write_glb(path, models):
    blob, views, accessors, meshes, nodes, materials = bytearray(), [], [], [], [], []

    def put(array, target, kind, ctype, normalized=False, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes, "target": target})
        blob.extend(array.tobytes())
        acc = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(array), "type": kind}
        if normalized:
            acc["normalized"] = True
        if bounds:
            acc["min"], acc["max"] = array.min(0).tolist(), array.max(0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    for model in models.values():
        for m in model["meshes"]:
            colour = np.ones((len(m["pos"]), 4))
            colour[:, :3] = linear(m["col"])
            attr = {"POSITION": put(((m["pos"] + m["offset"]) * STUD).astype("<f4"), 34962, "VEC3", 5126, bounds=True),
                    "NORMAL": put(m["nrm"].astype("<f4"), 34962, "VEC3", 5126),
                    "COLOR_0": put(np.round(colour * 65535).astype("<u2"), 34962, "VEC4", 5123, normalized=True)}
            index = put(m["tri"].astype("<u4").reshape(-1), 34963, "SCALAR", 5125)
            materials.append({"name": m["name"], "pbrMetallicRoughness": {
                "baseColorFactor": [*map(float, linear(np.asarray(m["color"], "f8"))), 1], "metallicFactor": 0, "roughnessFactor": 0.5}})
            meshes.append({"name": m["name"], "primitives": [{"attributes": attr, "indices": index, "material": len(materials) - 1}]})
            nodes.append({"name": m["name"], "mesh": len(meshes) - 1})
    while len(blob) % 4:
        blob.append(0)
    doc = {"asset": {"version": "2.0", "generator": "eggs/_base/tools/pack.py"}, "scene": 0,
           "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "materials": materials,
           "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    save(path, struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A)
         + text + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1 or set(sys.argv[1:]) - {"--check", *args}:
        print(__doc__)
        sys.exit(2)
    check = "--check" in sys.argv
    from common import egg_folder  # it imports this file too
    folder = egg_folder(args[0])
    spec = json.loads((folder / "pack.json").read_text(encoding="utf-8"))
    rarity, build, models = spec["rarity"], folder / "build", {}

    def add(key, file, category):
        path = build / f"{file}.glb"
        if not path.exists():
            problems.append(f"missing {path.relative_to(folder)}")
            return
        name = f"{rarity.lower()}_{file}"
        source = folder / f"{file}.sculta"
        models[key] = build_model(name, category, load(path, category), joints_of(source))

    if has_egg(folder, spec):
        add("egg", "egg", "egg")
        if has_shards(spec):
            add("shards", "egg_shards", "shards")
    for pet, file in spec.get("pets", {}).items():
        add("pet:" + pet, file, "pet")
    for file in spec.get("props", []):
        add(file, file, category_of(spec, file))
    for giant, files in giants_of(spec).items():
        for file in set(files) - set(spec.get("props", [])):
            problems.append(f'giant {giant}: {file} is not in "props"')
        own = [models[file] for file in files if file in models]
        tris, meshes = sum(m["tris"] for m in own), sum(len(m["meshes"]) for m in own)
        if len(own) > 1 and (tris > LIMITS["giant"] or meshes > MESHES["giant"]):
            problems.append(f"giant {giant}: {tris} triangles and {meshes} meshes together, limit {LIMITS['giant']} and {MESHES['giant']}")
    models |= domes_of(folder, spec)

    print(f"{'model':34}{'tris':>7}{'meshes':>8}   size (studs)")
    for key, m in models.items():
        print(f"{key:34}{m['tris']:7}{len(m['meshes']):8}   " + " x ".join(f"{v:.2f}" for v in m["size"]))
    if not check and models:
        write_luau(ROOT / f"src/shared/Data/HatchModels/{rarity}.luau", rarity, models)
        write_glb(ROOT / f"assets/models/hatch/hatch_{rarity.lower()}.glb", models)
        dev = ROOT / f"eggs/_base/testplace/dev/{rarity}.luau"
        rows = [f'\t["{m["name"]}"] = "{glb_dev.encode(m)}",' for model in models.values() for m in model["meshes"]]
        save(dev, ("return {\n" + "\n".join(rows) + "\n}\n").encode())
        print("wrote", rarity, f"{(ROOT / f'assets/models/hatch/hatch_{rarity.lower()}.glb').stat().st_size / 1e6:.2f} MB")
    for w in warnings:
        print("WARN", w)
    for p in problems:
        print("PROBLEM", p)
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
