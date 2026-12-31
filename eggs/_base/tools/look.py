"""Pictures of the finished models, shaded about like in Roblox.

  python look.py <egg folder> [names...]     captures/look_<name>.png: four views, black shape, 96 px thumbnail; pets
                                             also as gold and dark matter version (only the coat changes)
  python look.py --family <egg folder>       captures/family.png: all pets at the same scale, in colour and in black

Works on build/*.glb; run build.py first. Names as in build.py; without names it shows every model.
egg_shards shows the cracked egg closed.
"""
import shutil
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import blender
import models
from common import die, egg_folder, font, load_spec, newest, owner_of, save_image
from pack import category_of

BACK, PAPER, INK = (128, 142, 164), (236, 238, 242), (24, 26, 32)
CELL = 480
# TIER_FINISHES in PetVisualBuilder.luau
FINISHES = {"gold": ((255, 206, 52), "Metal"), "dark": ((24, 10, 44), "Neon")}


def picture(data, back=BACK):
    """RGBA array -> image on a plain background"""
    alpha = data[:, :, 3:].astype("f8") / 255
    return Image.fromarray(np.round(data[:, :, :3] * alpha + np.array(back) * (1 - alpha)).astype("u1"))


def shape(data):
    alpha = data[:, :, 3:].astype("f8") / 255
    return Image.fromarray(np.round(np.array(INK) * alpha + np.array(PAPER) * (1 - alpha)).astype("u1").repeat(1, 2))


def label(image, text, at=(8, 6), size=16, fill=(255, 255, 255)):
    ImageDraw.Draw(image).text(at, text, fill=fill, font=font(size), stroke_width=0 if fill == INK else 2, stroke_fill=(0, 0, 0))


def render(owner, entries, views, frame=None, finishes=()):
    """entries: [(name, model)] -> {(name, view or finish): RGBA array}"""
    folder = Path(tempfile.mkdtemp(prefix="hatch_look_"))
    try:
        meshes, jobs = {}, []
        for name, model in entries:
            meshes |= {m["name"]: m for m in model["meshes"]}
            low, high = model["center"] - model["size"] / 2, model["center"] + model["size"] / 2
            jobs.append(dict(name=name, meshes=[m["name"] for m in model["meshes"]], low=low.tolist(), high=high.tolist(), frame=frame))
            if model["category"] == "pet":
                jobs[-1].update(coat=[m["name"] for m in model["meshes"] if m["coat"]],
                                finishes={f: dict(color=[v / 255 for v in FINISHES[f][0]], kind=FINISHES[f][1]) for f in finishes})
        models.save_meshes(folder / "meshes.npz", meshes)
        blender.run("bl_look.py", dict(meshes=str(folder / "meshes.npz"), size=CELL, views=views, models=jobs, out=folder.as_posix()),
                    owner, "look " + ", ".join(n for n, _ in entries)[:60])
        return {(n, v): np.load(folder / f"{n}_{v}.npy") for n, m in entries for v in [*views, *(finishes if m["category"] == "pet" else ())]}
    finally:
        shutil.rmtree(folder, ignore_errors=True)


def sheet(name, model, shots):
    side = 208
    out = Image.new("RGB", (CELL * 2 + side, CELL * 2), PAPER)
    for i, view in enumerate(("front34", "front", "side", "back34")):
        cell = picture(shots[name, view])
        label(cell, view)
        out.paste(cell, (i % 2 * CELL, i // 2 * CELL))
    x = CELL * 2 + 8
    out.paste(shape(shots[name, "front34"]).resize((192, 192), Image.LANCZOS), (x, 8))
    out.paste(shape(shots[name, "front"]).resize((192, 192), Image.LANCZOS), (x, 204))
    out.paste(picture(shots[name, "front34"]).resize((96, 96), Image.LANCZOS), (x, 404))
    out.paste(picture(shots[name, "front34"], (40, 30, 70)).resize((96, 96), Image.LANCZOS), (x + 96, 404))
    top = 510
    if (name, "gold") in shots:
        for i, finish in enumerate(FINISHES):
            out.paste(picture(shots[name, finish]).resize((96, 96), Image.LANCZOS), (x + 96 * i, 504))
        top = 608
    size = model["size"]
    rows = [name, f"{model['tris']} triangles", f"{len(model['meshes'])} meshes", f"{size[0]:.2f} w {size[1]:.2f} h {size[2]:.2f} d", ""]
    counts = {}
    for m in model["meshes"]:
        counts.setdefault(m["part"], [0, set()])
        counts[m["part"]][0] += len(m["tri"])
        counts[m["part"]][1].add(m["kind"])
    rows += [f"{p}: {n}" + "".join(f" +{k}" for k in sorted(kinds - {'skin'})) for p, (n, kinds) in counts.items()]
    for i, row in enumerate(rows[:(CELL * 2 - top) // 17]):
        label(out, row[:30], (x, top + i * 17), 13, INK)
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    if not args or flags - {"--family"}:
        print(__doc__)
        sys.exit(2)
    folder, names = egg_folder(args[0]), args[1:]
    spec, build = load_spec(folder), folder / "build"
    kinds = {p.stem: category_of(spec, p.stem) for p in sorted(build.glob("*.glb"))}
    if "--family" in flags:
        entries = []
        for pet, file in spec.get("pets", {}).items():
            model = models.load_file(folder, spec["rarity"], file, "pet")
            print(f"note: {pet}: build/{file}.glb is missing") if model is None else entries.append((pet, model))
        if not entries:
            die("no finished pets in build/")
        frame = max(np.linalg.norm(m["size"]) for _, m in entries)
        shots = render(owner_of(folder), [(n.replace(" ", "_"), m) for n, m in entries], ["front34", "front"], frame)
        cell = max(180, min(CELL, 1800 // len(entries)))
        out = Image.new("RGB", (cell * len(entries), cell * 2 + cell // 2), PAPER)
        for i, (name, _) in enumerate(entries):
            data = shots[name.replace(" ", "_"), "front34"]
            tile = picture(data).resize((cell, cell), Image.LANCZOS)
            label(tile, name)
            out.paste(tile, (i * cell, 0))
            out.paste(shape(data).resize((cell, cell), Image.LANCZOS), (i * cell, cell))
            out.paste(picture(shots[name.replace(" ", "_"), "front"]).resize((cell // 2, cell // 2), Image.LANCZOS), (i * cell + cell // 4, cell * 2))
        save_image(out, folder / "captures" / "family.png")
        return
    wanted = [n for n in kinds if not names or any(q == n or (q in n and q not in kinds) for q in names)]
    if not wanted:
        die(f"nothing to show; build/ has: {', '.join(kinds) or 'no models, run build.py first'}")
    entries = []
    for name in wanted:
        source = folder / f"{name}.sculta"
        if source.exists() and source.stat().st_mtime > newest([build / f"{name}.glb"]):
            print(f"note: {name}.sculta is newer than its model, run build.py")
        entries.append((name, models.load_file(folder, spec["rarity"], name, kinds[name])))
    shots = render(owner_of(folder), entries, ["front34", "front", "side", "back34"], finishes=tuple(FINISHES))
    print(f"blender {blender.run.seconds:.1f} s" + (f", waited {blender.run.waited:.0f} s for it" if blender.run.waited > 1 else ""))
    for name, model in entries:
        save_image(sheet(name, model, shots), folder / "captures" / f"look_{name}.png")
        for problem in model["problems"]:
            print("PROBLEM", problem)
        for text in models.advice(model):
            print("WARN", text)


if __name__ == "__main__":
    main()
