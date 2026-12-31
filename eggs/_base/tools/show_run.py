"""Starts lune/run.luau and puts a sheet of rendered frames together. Used by preview.py, motion.py and check.py."""
import difflib
import json
import math
import re
import shutil
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import blender
import models
from common import (EGGS, ROOT, TOOLS, die, finished_of, font, guest_folders, is_show, load_spec, pet_folders, run, shared_folders, show_folder,
                    target_of)

DEFAULT_AMBIENT = [150 / 255, 150 / 255, 165 / 255]   # HatchStage.luau
TIERS = ["Common", "Rare", "Legendary", "Secret"]
BLOCK_TRIS = {"Block": 12, "Wedge": 8, "Cylinder": 96, "Ball": 400}
# The parts of an egg or a pet that the game builds itself (HatchAdopt.luau)
PART_TRIS = {f"part:{shape}": tris for shape, tris in {**BLOCK_TRIS, "Mesh": 400}.items()}
VAULT = "Exclusives"
CORNERS = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], "f8")


def base_job(folder, visitors=(), finished=False):
    """visitors: folders of pets that come to this egg besides the secret and the exclusive ones.
    finished: a show folder is played with the finished egg and pets of its egg, not with those the game builds today"""
    spec = load_spec(folder)

    def file(where, name):
        return (where / name).as_posix() if (where / name).exists() else None
    others = [f for f in dict.fromkeys([*guest_folders(), *visitors]) if f != folder]
    guests = [dict(rarity=load_spec(f)["rarity"], pets=file(f, "pets.luau")) for f in others]
    more = {}
    if is_show(spec):
        home = finished_of(folder, spec) if finished else None
        secrets = show_folder("ShowSecrets")
        more = dict(showPack=spec["rarity"], finished=home is not None, factory=spec.get("stand_in", target_of(spec)),
                    secretsPack="ShowSecrets" if secrets and secrets != folder and models.data_file(secrets).exists() else None)
        return dict(root=ROOT.as_posix(), rarity=target_of(spec), shared=[load_spec(f)["rarity"] for f in shared_folders()], guests=guests,
                    show=file(folder, "show.luau"), pets=file(home, "pets.luau") if home else None, **more)
    return dict(root=ROOT.as_posix(), rarity=spec["rarity"], shared=[load_spec(f)["rarity"] for f in shared_folders() if f != folder],
                guests=guests, show=file(folder, "show.luau"), pets=file(folder, "pets.luau"))


def companions(folder, visitors=(), finished=False):
    """Folders whose models a show can meet besides its own and the shared ones"""
    spec = load_spec(folder)
    more = [finished_of(folder, spec)] if finished else []
    secrets = show_folder("ShowSecrets") if is_show(spec) else None
    return [f for f in dict.fromkeys([*visitors, *more, secrets]) if f and f != folder]


def hatch_config():
    """The limits of HatchConfig.luau -> {quality: (triangles, meshes, flying pieces)}, {tier: (least, most seconds from Pop to Card)}"""
    text = (ROOT / "src/shared/Config/HatchConfig.luau").read_text(encoding="utf-8")
    rows = re.findall(r"\{ Triangles = (\d+), Meshes = (\d+), Pieces = (\d+)", text)
    block = re.search(r"local POP_TO_CARD\b.*?\n\}", text, re.S)
    after = re.findall(r"(\w+) = \{ Min = ([\d.]+), Max = ([\d.]+) \}", block[0]) if block else []
    if len(rows) != 3 or len(after) != len(TIERS):
        die("cannot read BUDGET and POP_TO_CARD in src/shared/Config/HatchConfig.luau: were they written in another way? See show_run.hatch_config()")
    return {i + 1: tuple(map(int, row)) for i, row in enumerate(rows)}, {tier: (float(low), float(high)) for tier, low, high in after}


def screen(aspect, pets=()):
    """Size of the player's screen in points and the place of the card on it, as HatchView.luau works it out:
    a computer is 720 points high, a phone 390 points on its short side. The card lists every other pet once."""
    others = len(set(pets[1:]))
    if aspect >= 1.9:
        width, height = 390 * aspect, 390
    elif aspect > 1:
        width, height = 720 * aspect, 720
    else:
        width, height = 390, 390 / aspect
    scale = min(max(min(height / 720, width / 584), 0.55), 1.25)
    tall = 232 + (38 * min((others + 2) // 3, 2) if others else 0)
    return dict(Aspect=aspect, CardTop=(height - 18 - tall * scale) / height, Height=height, Scale=scale, Tall=tall)


def no_sound(name):
    path = ROOT / "src/shared/Config/HatchSounds.luau"
    known = re.findall(r"(?m)^\t([A-Z]\w*) = ", path.read_text(encoding="utf-8")) if path.exists() else []
    near = [k for k in known if name.lower()[:4] in k.lower()] or difflib.get_close_matches(name, known, 4, 0.4)
    return f'there is no sound "{name}" in HatchSounds.luau' + (f"; close ones: {', '.join(near[:5])}" if near else "")


def lune(job):
    """-> the decoded answer of lune/run.luau; stops with its error text"""
    folder = Path(tempfile.mkdtemp(prefix="hatch_lune_"))
    try:
        job = {**job, "out": (folder / "out.json").as_posix()}
        (folder / "job.json").write_text(json.dumps(job), encoding="utf-8")
        done = run(["lune", "run", "lune/run.luau", "--", (folder / "job.json").as_posix()], cwd=TOOLS)
        said = done.stdout.strip()
        if said:
            print(said)
        if not (folder / "out.json").exists():
            die(f"Lune failed: {(done.stderr or done.stdout)[-2000:]}")
        answer = json.loads((folder / "out.json").read_text(encoding="utf-8"))
        return answer
    finally:
        shutil.rmtree(folder, ignore_errors=True)


def briefs():
    try:
        return json.loads((EGGS / "briefs.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def planned_pets(key):
    """{name: tier} out of eggs/briefs.json; the names are those of the game (pets_to_config.py --check)"""
    return {pet["name"]: pet.get("tier") for pet in briefs().get(key, {}).get("pets", [])}


def tiers_of(folder):
    """Tier of each pet: "tiers" in pack.json ({ "Comet Fennec": "Rare" }), else eggs/briefs.json"""
    spec = load_spec(folder)
    if is_show(spec):
        if target_of(spec) == VAULT:
            return {name: visit_vault(name)[0] for name in planned_pets("_exclusives")}
        # The secret show belongs to the secret pets alone
        own = planned_pets(spec.get("stand_in", target_of(spec)))
        return {**own, **{name: "Secret" for name in planned_pets("_secrets")}}
    known = planned_pets(folder.name) or planned_pets(spec["rarity"])
    return {name: tier for name, tier in {**known, **spec.get("tiers", {})}.items() if tier in TIERS}


def tiers_in(folder):
    """The shows an egg can play: the vault opens for a Normal (Rare) or a Huge (Legendary) pet only"""
    spec = load_spec(folder)
    return ["Rare", "Legendary"] if is_show(spec) and target_of(spec) == VAULT else TIERS


def built_pets(folder):
    return [name for name, file in load_spec(folder).get("pets", {}).items() if (folder / "build" / f"{file}.glb").exists()]


def visitors():
    """{pet: folder} of every built pet: first those that really come out of any egg, then those of the other eggs"""
    found = {}
    for folder in dict.fromkeys([*guest_folders(), *pet_folders()]):
        for name in built_pets(folder):
            found.setdefault(name, folder)
    return found


def visit_vault(name):
    huge = name.startswith("Huge ")
    return "Legendary" if huge else "Rare", huge


def visit(name, folder):
    """How the server gives such a pet out (HatchConfig.GetTier) -> tier of its show, is it HUGE"""
    if load_spec(folder)["rarity"] == "Secrets":
        return "Secret", True
    return visit_vault(name)


def is_huge(name):
    """A secret pet and a "Huge ..." of the vault are always big"""
    return name in planned_pets("_secrets") or name.startswith("Huge ")


def find_pet(folder, name):
    """-> (exact name, folder it lives in). The own pets come first, a part of the name is enough"""
    own = {pet: folder for pet in load_spec(folder).get("pets", {})}
    every = {**visitors(), **own}
    if is_show(load_spec(folder)):
        # The game builds every pet that has no finished model yet, so all of them can be seen
        own = {pet: folder for pet in tiers_of(folder)}
        every = {**{pet: folder for key in briefs() for pet in planned_pets(key)}, **every, **own}
    for names in (list(own), [n for n in every if n not in own]):
        found = [n for n in names if n.lower() == name.lower()] or [n for n in names if name.lower() in n.lower()]
        if found:
            return found[0], every[found[0]]
    planned = [f"{pet['name']} ({key})" for key, plan in briefs().items() for pet in plan.get("pets", []) if name.lower() in pet["name"].lower()]
    if planned:
        die(f"{', '.join(planned[:3])}: planned in eggs/briefs.json, but its model is not built yet")
    die(f'no pet "{name}"; there are: {", ".join([*own, *[n for n in every if n not in own]])}')


def pick_pets(folder, tier, hero=None, count=1):
    """Pets of a hatch, the best one first"""
    if is_show(load_spec(folder)):
        tiers = tiers_of(folder)
        best = hero or next((p for p, of in tiers.items() if of == tier), next(iter(tiers)))
        others = [p for p, of in tiers.items() if p != best and of != "Secret"]
        return [best] + [others[i % len(others)] for i in range(count - 1)]
    pets = list(load_spec(folder).get("pets", {}))
    if not pets and not hero:
        die("pack.json lists no pets")
    if not hero:
        tiers = tiers_of(folder)
        same = [p for p in pets if tiers.get(p) == tier]
        # Without "tiers" the order in pack.json counts: common pets first, the secret one last
        place = min(round(TIERS.index(tier) / 3 * (len(pets) - 1)), len(pets) - 1)
        hero = same[0] if same else pets[place]
    others = [p for p in pets if p != hero] or [hero]
    return [hero] + [others[i % len(others)] for i in range(count - 1)]


def render(answer, meshes, width, height, samples, owner, label, ambient=None, sun_power=None, clock=None, hide_dome=False):
    """-> list of RGB images, one per frame"""
    folder = Path(tempfile.mkdtemp(prefix="hatch_show_"))
    try:
        names = {item[0] for frame in answer["Frames"] for item in frame["Items"]}
        models.save_meshes(folder / "meshes.npz", {n: m for n, m in meshes.items() if n in names})
        (folder / "frames.json").write_text(json.dumps(answer), encoding="utf-8")
        turn = math.radians(((clock or 14.4) - 6) * 15)
        tilt = math.radians(-23.5)
        sun = [math.cos(tilt) * math.cos(turn), math.cos(tilt) * math.sin(turn), math.sin(tilt)]
        said = blender.run("bl_show.py", dict(meshes=str(folder / "meshes.npz"), frames=str(folder / "frames.json"), width=width, height=height,
                                              samples=samples, out=folder.as_posix(), ambient=ambient or DEFAULT_AMBIENT,
                                              sun_power=sun_power or 2.4, sun=sun, hide_dome=hide_dome), owner, label)
        for line in said:
            print("blender: " + line)
        return [Image.fromarray(np.load(folder / f"frame_{i:03d}.npy")[:, :, :3]) for i in range(len(answer["Frames"]))]
    finally:
        shutil.rmtree(folder, ignore_errors=True)


def in_view(frame, aspect, tris):
    """Everything whose box touches the picture, as Roblox sorts it out -> {model: [meshes, triangles]}"""
    if not frame["Items"]:
        return {}
    place = np.array([item[2] for item in frame["Items"]], "f8")
    half = np.array([item[3] for item in frame["Items"]], "f8") / 2
    # The eight corners of every box, seen from the camera
    corners = place[:, None, :3] + np.einsum("nij,nkj->nki", place[:, 3:].reshape(-1, 3, 3), CORNERS * half[:, None])
    eye = np.array(frame["Camera"], "f8")
    seen = (corners - eye[:3]) @ eye[3:].reshape(3, 3)
    depth, high = -seen[..., 2], math.tan(math.radians(frame["Fov"]) / 2)
    outside = (depth < 0).all(1)
    for side, reach in ((seen[..., 0], high * aspect), (seen[..., 1], high)):
        outside |= (side > depth * reach).all(1) | (-side > depth * reach).all(1)
    out = {}
    for item, is_out in zip(frame["Items"], outside):
        if not is_out:
            entry = out.setdefault(item[0].split("__")[0], [0, 0])
            entry[0] += 1
            entry[1] += tris.get(item[0], BLOCK_TRIS.get(item[0], PART_TRIS.get(item[0], 0)))
    return out


def write(image, at, text, size, fill=(255, 255, 255), anchor="la", stroke=2):
    ImageDraw.Draw(image).text(at, text, fill=fill, font=font(size), anchor=anchor, stroke_width=stroke, stroke_fill=(16, 14, 24))


def draw_screen(image, frame, answer):
    """The parts of HatchView that hide something: caption, climbing odds and card, about where the game puts them"""
    width, height = image.size
    place = answer.get("Screen") or screen(width / height)
    points = height / place["Height"]
    if frame.get("Caption"):
        color = tuple(int(v * 255) for v in frame["Caption"]["Color"])
        write(image, (width / 2, height * 0.2), frame["Caption"]["Text"], max(int(58 * points), 10), color, "mm", max(int(3 * points), 1))
    counter = frame.get("Counter")
    if counter and counter["Alpha"] < 0.9:
        # HatchView.buildCounter: 560 x 156, 62 points above the lower edge, both lines scaled into their box
        scale = place["Scale"] * points
        top = height - 62 * points - 156 * scale
        for text, color, y, tall, punch in ((counter["Text"], counter["Color"], 48, 92, 0.12), (counter["Word"], counter["WordColor"], 124, 52, 0.35)):
            if text:
                size = tall * 0.84 * scale
                size *= min(560 * scale / max(font(max(int(size), 8)).getlength(text), 1), 1) * (1 + punch * counter["Punch"])
                write(image, (width / 2, top + y * scale), text, max(int(size), 8), tuple(int(v * 255) for v in color), "mm", max(int(4 * scale), 1))
    if frame.get("Card"):
        scale = place["Scale"] * points
        w, h, bottom = 560 * scale, place["Tall"] * scale, height - 18 * points
        draw = ImageDraw.Draw(image, "RGBA")
        tier = tuple(int(v * 255) for v in answer["TierColor"])
        box = [width / 2 - w / 2, bottom - h, width / 2 + w / 2, bottom]
        draw.rounded_rectangle(box, 16 * scale, fill=(28, 26, 48, 205), outline=(*tier, 255), width=max(int(4 * scale), 1))
        write(image, (width / 2, box[1] + 26 * scale), answer["TierLabel"], max(int(24 * scale), 8), tier, "mm", 1)
        write(image, (width / 2, box[1] + 80 * scale), answer["PetLabel"], max(int(44 * scale), 9), (255, 255, 255), "mm", 1)


def sheet(images, labels, columns, title):
    width, height = images[0].size
    rows = (len(images) + columns - 1) // columns
    out = Image.new("RGB", (columns * width + (columns - 1) * 4, rows * (height + 4) + 26), (18, 18, 24))
    write(out, (8, 4), title, 15, stroke=0)
    for i, (image, label) in enumerate(zip(images, labels)):
        size = 15 if width > 300 else 12
        write(image, (6, 4), label[0], size)
        write(image, (6, 4 + size + 3), label[1], size - 1, (255, 226, 120))
        out.paste(image, (i % columns * (width + 4), 26 + i // columns * (height + 4)))
    return out
