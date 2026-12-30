#!/usr/bin/env python3
"""Builds the Space Egg content packs: tables -> .sculta -> strict .glb -> validated.

  python scripts/space_pack/build.py [name-filter]

Writes assets/sculta/space/<name>.sculta and assets/models/space/<name>.glb. Blender merges them into
upload packs afterwards (scripts/space_pack/finish_packs.py).
"""
import json
import re
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import kit  # noqa: E402
import models_a  # noqa: E402
import models_b  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/sculta/space"
OUT = ROOT / "assets/models/space"
MODELS = {**models_a.MODELS, **models_b.MODELS}
MAX_TRIS = 10_000


def floor_height(path: Path) -> float:
    """Lowest exported Y (metres), so the whole model can be lifted to stand exactly on the floor."""
    data = path.read_bytes()
    doc = json.loads(data[20 : 20 + struct.unpack_from("<I", data, 12)[0]])
    return min(
        doc["accessors"][p["attributes"]["POSITION"]]["min"][1] for m in doc["meshes"] for p in m["primitives"]
    )


def build(name: str, lift: float = 0.0) -> str:
    parts = MODELS[name]
    kind, label = name.split("_", 1)
    title = f"{label.replace('_', ' ').title()} ({kind}) - Space Egg expansion, M16-01"
    source = SRC / f"{name}.sculta"
    source.write_text(kit.to_source(name, parts, title, lift), encoding="utf-8", newline="\n")
    run = subprocess.run(
        ["sculta", "eval", "--strict", "--scene", "--out", str(OUT / f"{name}.glb"), str(source)],
        capture_output=True, text=True, encoding="utf-8",
    )
    log = run.stdout + run.stderr
    rows = re.findall(r"^- (\w+): V=\d+ F=(\d+) WT=(\w+) NM=(\d+) B=(\d+)", log, re.M)
    bad = [r for r in rows if r[2] != "ok" or r[3] != "0" or r[4] != "0"]
    if run.returncode != 0 or len(rows) != len(parts) or bad:
        return f"FAIL {name}: {len(rows)}/{len(parts)} parts\n{log[:900]}"
    low = floor_height(OUT / f"{name}.glb")
    if abs(low) > 0.002 and lift == 0.0:
        return build(name, -low / 0.28)
    return f"ok   {name}: {len(rows)} parts, {sum(int(r[1]) for r in rows)} faces"


def main() -> int:
    SRC.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    wanted = [n for n in MODELS if len(sys.argv) < 2 or sys.argv[1] in n]
    with ThreadPoolExecutor(8) as pool:
        results = list(pool.map(build, wanted))
    print("\n".join(results))
    return 1 if any(r.startswith("FAIL") for r in results) else 0


if __name__ == "__main__":
    raise SystemExit(main())
