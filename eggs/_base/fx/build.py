"""Build the shared effect models: python eggs/_base/fx/build.py [name ...]

Evaluates every fx_*.sculta strictly, sets "k" so the longest side is 1 stud, writes build/<name>.glb and prints sizes.
"""
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "tools"))
import glb_dev

# These have a fixed size of their own
FIXED = {"fx_ring", "fx_ring_thick", "fx_beam"}


def evaluate(source, target):
    run = subprocess.run(["sculta", "eval", "--strict", "--scene", "--out", str(target), str(source)], capture_output=True, text=True)
    text = run.stdout + run.stderr
    ok = run.returncode == 0 and text.count("WT=ok NM=0 B=0") == text.count("WT=")
    notes = [line for line in text.splitlines() if "WARN" in line or "rror" in line]
    if not ok:
        raise RuntimeError(text)
    pos = np.concatenate([m["pos"][np.unique(m["tri"])] for m in glb_dev.meshes(target).values()])
    tris = sum(len(m["tri"]) for m in glb_dev.meshes(target).values())
    return pos.min(0), pos.max(0), tris, notes


failed = 0
(HERE / "build").mkdir(exist_ok=True)
for source in sorted(HERE.glob("fx_*.sculta")):
    if len(sys.argv) > 1 and source.stem not in sys.argv[1:]:
        continue
    target = HERE / "build" / f"{source.stem}.glb"
    try:
        low, high, tris, notes = evaluate(source, target)
        longest = max(high - low)
        if source.stem not in FIXED and abs(longest - 1) > 0.001:
            text = source.read_text(encoding="utf-8")
            old = float(re.search(r"^k = (\S+)$", text, re.M).group(1))
            source.write_text(re.sub(r"^k = \S+$", f"k = {old / longest:.4f}", text, count=1, flags=re.M), encoding="utf-8", newline="\n")
            low, high, tris, notes = evaluate(source, target)
    except RuntimeError as error:
        failed += 1
        print(f"{source.stem:15} FAILED\n{error}")
        continue
    size, mid = high - low, (high + low) / 2
    print(f"{source.stem:15}{tris:5} tris  " + " x ".join(f"{v:.3f}" for v in size) + f"  centre off by {np.abs(mid).max():.4f}", *notes)
sys.exit(1 if failed else 0)
