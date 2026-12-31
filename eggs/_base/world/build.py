"""Builds the world kit: python eggs/_base/world/build.py [names...] [--no-pack]

w_<name>.sculta is evaluated strictly and painted by its recipe in paint.py; the rest comes from mosaic.py and discs.py, giants.py, land.py and storm.py.
Writes build/<name>.glb, prints sizes and checks (triangles, meshes, open edges), then packs everything.
"""
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import kit  # noqa: E402


def sources():
    import discs
    import giants
    import land
    import mosaic
    import shell
    import storm
    out = {**mosaic.MODELS, **discs.MODELS, **giants.MODELS, **land.MODELS, **storm.MODELS, **shell.MODELS}
    return {**out, **{p.stem: p for p in sorted(HERE.glob("w_*.sculta")) if "#@joints only" not in p.read_text(encoding="utf-8")}}


def make(name):
    begin = time.time()
    try:
        source = sources()[name]
        if callable(source):
            parts = source()
        else:
            import paint
            target = HERE / "build/.hi" / f"{name}.glb"
            parts = paint.paint(name, kit.sculta(source, target))
        kit.write_glb(HERE / "build" / f"{name}.glb", parts)
    except Exception as err:
        import traceback
        return name, None, f"{type(err).__name__}: {err}" + "" if isinstance(err, RuntimeError) else traceback.format_exc()
    every = np.concatenate([m["pos"] for m in parts.values()])
    tris = sum(len(m["tri"]) for m in parts.values())
    leaks = {part: kit.open_edges(m) for part, m in parts.items()}
    wrong = [part for part, m in parts.items() if not leaks[part] and kit.volume(m) < 0]
    text = (f"{name:14}{tris:6} tris {len(parts):3} meshes   " + " x ".join(f"{v:.2f}" for v in every.max(0) - every.min(0))
            + f"   y {every[:, 1].min():.2f}..{every[:, 1].max():.2f}   {time.time() - begin:.1f} s")
    if any(leaks.values()):
        text += "   open edges: " + ", ".join(f"{p} {n}" for p, n in leaks.items() if n)[:160]
    if wrong:
        text += "   INSIDE OUT: " + ", ".join(wrong)
    return name, tris, text


if __name__ == "__main__":
    wanted = [a for a in sys.argv[1:] if not a.startswith("--")]
    names = [n for n in sources() if not wanted or n in wanted]
    failed = 0
    with ProcessPoolExecutor(min(10, max(1, len(names)))) as pool:
        for name, tris, text in pool.map(make, names):
            failed += tris is None
            print(text if tris is not None else f"FAILED {name} {text}")
    if "--no-pack" not in sys.argv and not failed:
        run = kit.subprocess.run([sys.executable, str(kit.TOOLS / "pack.py"), str(HERE)], capture_output=True, text=True, encoding="utf-8")
        print("\n".join(line for line in (run.stdout + run.stderr).splitlines()
                        if line.startswith(("PROBLEM", "WARN", "wrote", "Trace")) or run.returncode not in (0, 1)))
        failed += run.returncode
    sys.exit(1 if failed else 0)
