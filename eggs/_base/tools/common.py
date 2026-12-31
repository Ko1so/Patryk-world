"""Shared helpers of the egg tools: paths, pack.json, contact sheets, clear errors."""
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
for stream in (sys.stdout, sys.stderr):
    stream.reconfigure(encoding="utf-8", errors="replace", line_buffering=True)

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parents[2]
EGGS = ROOT / "eggs"
# Whoever works at this PC comes first
POLITE = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
sys.path.insert(0, str(TOOLS))


def die(message, code=2):
    print("ERROR " + str(message))
    sys.exit(code)


def rel(path):
    try:
        return Path(path).resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return str(path)


def find_egg(text):
    """Accepts a path or just the name of a folder in eggs/ -> the folder or None.
    CloudEgg/show is the show of an egg; plain CloudEgg means it too as long as the egg has no pack.json of its own"""
    options = (Path(text), EGGS / text, EGGS / "_base" / text, ROOT / text)
    for option in (*options, *(o / "show" for o in options)):
        if (option / "pack.json").is_file():
            return option.resolve()
    return None


def egg_folder(text):
    return find_egg(text) or die(f"{text}: no pack.json there. Give an egg folder, for example eggs/_base/sample")


def load_spec(folder):
    path = folder / "pack.json"
    try:
        spec = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as err:
        die(f"{rel(path)} line {err.lineno}: {err.msg}")
    if not isinstance(spec.get("rarity"), str) or not spec["rarity"].isidentifier():
        die(f'{rel(path)}: "rarity" must be one word, for example "Stellar"')
    return spec


def is_show(spec):
    """A folder eggs/<Egg>/show: show.luau, giants, props and skies, no egg and no pets"""
    return bool(spec.get("shared")) and spec["rarity"].startswith("Show") and spec["rarity"] != "Show"


def target_of(spec):
    """The name of the show in the game: "ShowCommon" -> "Common" (src/client/Hatch/Eggs/Common.luau)"""
    return spec["rarity"][4:] if is_show(spec) else spec["rarity"]


def owner_of(folder):
    """Folder name for people: CloudEgg/show, not show"""
    return f"{folder.parent.name}/{folder.name}" if folder.name == "show" else folder.name


def finished_of(folder, spec):
    """The folder with finished egg and pet models that belongs to a show folder -> folder or None while there are none"""
    home = folder.parent
    if not is_show(spec) or not (home / "pack.json").is_file():
        return None
    own = load_spec(home)
    return home if own["rarity"] == target_of(spec) and (home / "build/egg.glb").exists() else None


def play_folder(folder):
    """Where the show of this egg is written -> (folder, is it played with the finished models of the egg).
    An egg folder whose show lies in show/ stands for that show with its own egg and pets"""
    inner = folder / "show"
    if not (folder / "show.luau").exists() and (inner / "show.luau").exists() and finished_of(inner, load_spec(inner)) == folder:
        return inner, True
    return folder, False


def show_folder(rarity):
    """The folder whose pack.json says this rarity, for example "ShowSecrets" -> folder or None"""
    for path in [*EGGS.glob("*/show/pack.json"), *EGGS.glob("_base/*/show/pack.json")]:
        try:
            if json.loads(path.read_text(encoding="utf-8")).get("rarity") == rarity:
                return path.parent
        except (OSError, json.JSONDecodeError):
            pass
    return None


def model_files(folder, spec):
    """Everything pack.json expects: [(key in the pack, file name, category)]"""
    from pack import category_of, has_egg, has_shards
    out = [("egg", "egg", "egg")] if has_egg(folder, spec) else []
    out += [("shards", "egg_shards", "shards")] if out and has_shards(spec) else []
    out += [("pet:" + name, file, "pet") for name, file in spec.get("pets", {}).items()]
    return out + [(file, file, category_of(spec, file)) for file in spec.get("props", [])]


def _specs():
    for path in sorted(EGGS.glob("*/pack.json")) + sorted(EGGS.glob("_base/*/pack.json")):
        try:
            yield path.parent, json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            pass


def shared_folders():
    """Packs that every show can use: the fx_ models, and the w_ models of the world"""
    return [folder for folder, spec in _specs() if spec.get("shared")]


def guest_folders():
    """The secret and the exclusive pets: they can come out of any egg"""
    from pack import GUESTS
    found = {spec.get("rarity"): folder for folder, spec in _specs()}
    return [found[name] for name in GUESTS if name in found]


def pet_folders():
    """Every folder with pets; the ones in eggs/ first, the sample last"""
    return [folder for folder, spec in _specs() if spec.get("pets")]


def run(args, cwd=ROOT, **kw):
    """subprocess.run with text output; explains a missing program."""
    program = shutil.which(args[0]) or args[0]
    try:
        return subprocess.run([program, *map(str, args[1:])], cwd=cwd, capture_output=True, text=True,
                              encoding="utf-8", errors="replace", creationflags=POLITE, **kw)
    except FileNotFoundError:
        die(f"program not found: {args[0]}")


def hex_rgb(text):
    text = text.strip().lstrip("#")
    if len(text) != 6:
        raise ValueError(f"'{text}' is not a colour like #ffcc00")
    return tuple(int(text[i:i + 2], 16) / 255 for i in (0, 2, 4))


def newest(paths):
    return max((p.stat().st_mtime for p in paths if p.exists()), default=0)


def font(size):
    from PIL import ImageFont
    for name in ("arialbd.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def save_image(image, path):
    """Never leaves half a file behind, also when another program has the old one open."""
    path.parent.mkdir(parents=True, exist_ok=True)
    part = path.with_name(f"{path.stem}.{os.getpid()}.tmp.png")
    image.save(part)
    try:
        os.replace(part, path)
    except PermissionError:
        path.unlink(missing_ok=True)
        os.replace(part, path)
    print("wrote", rel(path), f"{image.width}x{image.height}")
