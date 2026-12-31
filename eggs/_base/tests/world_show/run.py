"""Engine test: a show that uses everything of WORLD_API.md once. Not an egg of the game.

  python run.py preview --tier Legendary [options of preview.py]      python run.py check [options of check.py]
  python run.py clean     deletes everything the test wrote outside this folder

The models are those of the sample egg, the skies come from sky.py."""
import runpy
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1] / "tools"
sys.dont_write_bytecode = True
sys.path.insert(0, str(TOOLS))

import models
import pack
from common import ROOT, load_spec

def write_pack():
    (HERE / "build").mkdir(exist_ok=True)
    for file in (HERE.parents[1] / "sample").glob("**/build/*.glb"):
        if not (HERE / "build" / file.name).exists():
            shutil.copy(file, HERE / "build")
    old, sys.argv = sys.argv, ["pack.py", str(HERE)]
    try:
        pack.main()
    except SystemExit:
        pass
    sys.argv = old
    del pack.problems[:], pack.warnings[:]


def written():
    rarity = load_spec(HERE)["rarity"]
    return [ROOT / f"src/shared/Data/HatchModels/{rarity}.luau", ROOT / f"eggs/_base/testplace/dev/{rarity}.luau",
            ROOT / f"assets/models/hatch/hatch_{rarity.lower()}.glb"]


ensure = models.ensure_packed
models.ensure_packed = lambda folder, is_mine=True: None if folder == HERE else ensure(folder, is_mine)
what = sys.argv[1] if len(sys.argv) > 1 else ""
if what == "clean":
    for path in written():
        path.unlink(missing_ok=True)
    shutil.rmtree(HERE / "build", ignore_errors=True)
elif what in ("preview", "check"):
    if not all(path.exists() for path in written()):
        write_pack()
    sys.argv = [f"{what}.py", str(HERE), *sys.argv[2:]]
    runpy.run_path(str(TOOLS / f"{what}.py"), run_name="__main__")
else:
    print(__doc__)
