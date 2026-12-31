"""Type check of the hatch system with real types.

  python typecheck.py                       the shared hatch system
  python typecheck.py <Egg>/show            show.luau while it is still in the show folder
  python typecheck.py <egg folder>          the same for pets.luau (and show.luau)
  python typecheck.py <paths...>            any files of src/

For egg folders the Rojo sourcemap gets extra entries, as if the files were already installed. Exit code 1 on errors.
"""
import json
import os
import re
import sys
import tempfile
from pathlib import Path

from common import ROOT, die, find_egg, is_show, load_spec, rel, run, target_of

DEFAULT = ["src/client/Hatch", "src/shared/Config/HatchConfig.luau", "src/shared/Utils/HatchModels.luau"]


def child(node, name, class_name="Folder"):
    for c in node.setdefault("children", []):
        if c["name"] == name:
            return c
    node["children"].append({"name": name, "className": class_name})
    return node["children"][-1]


def check(targets):
    """-> list of error lines"""
    handle, name = tempfile.mkstemp(prefix="hatch_map_", suffix=".json")
    os.close(handle)
    source_map = Path(name)
    try:
        done = run(["rojo", "sourcemap", "default.project.json", "-o", source_map])
        if done.returncode:
            die("rojo sourcemap failed: " + done.stderr.strip())
        tree = json.loads(source_map.read_text(encoding="utf-8"))
        files = []
        for target in targets:
            folder = find_egg(target)
            if folder is None:
                path = next((p for p in (ROOT / target, Path(target)) if p.exists()), None) or die(f"{target} does not exist")
                files.append(rel(path))
                continue
            spec = load_spec(folder)
            rarity = target_of(spec)
            hatch = tree
            for step in ("StarterPlayer", "StarterPlayerScripts", "Client", "Hatch"):
                hatch = child(hatch, step)
            for file, place in (("show.luau", "Eggs"), ("pets.luau", "Pets")):
                if file == "pets.luau" and is_show(spec):
                    continue
                if not (folder / file).exists():
                    print(f"note: {rel(folder)} has no {file}")
                    continue
                home = child(hatch, place)
                home["children"] = [c for c in home.get("children", []) if c["name"] != rarity]
                home["children"].append({"name": rarity, "className": "ModuleScript", "filePaths": [rel(folder / file)]})
                files.append(rel(folder / file))
        if not files:
            die("nothing to check")
        source_map.write_text(json.dumps(tree), encoding="utf-8")
        done = run(["luau-lsp", "analyze", "--definitions=.luau-lsp/globalTypes.d.luau", f"--sourcemap={source_map}", *files])
        out, others, keep = [], set(), False
        for line in (done.stdout + done.stderr).splitlines():
            if not line.strip() or line.startswith(("[INFO]", "[WARN]")):
                continue
            line = line.replace("\\", "/")
            line = re.sub(r"^.*?/((?:src|eggs)/)", r"\1", line)
            line = re.sub(r" \[game[^\]]*\]", "", line)
            place = re.match(r"([^\s(]+)\(\d+,\d+\)", line)
            if place:
                keep = any(place[1] == f or place[1].startswith(f.rstrip("/") + "/") for f in files)
                if not keep:
                    others.add(place[1])
            if keep or not place and not others:
                out.append(line)
        if others:
            print("note: errors in other files, not shown: " + ", ".join(sorted(others)))
        if done.returncode and not out and not others:
            out.append(f"luau-lsp failed ({done.returncode})")
        return out
    finally:
        source_map.unlink(missing_ok=True)


if __name__ == "__main__":
    if sys.argv[1:2] in (["-h"], ["--help"]):
        print(__doc__)
        sys.exit(0)
    found = check(sys.argv[1:] or DEFAULT)
    print("\n".join(found) if found else "no type errors")
    sys.exit(1 if found else 0)
