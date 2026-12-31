"""mk.py <pet file name>: head part, lib and body of a pet source are put together. Scratch helper."""
import sys
from pathlib import Path
here = Path(__file__).parent
for name in sys.argv[1:]:
    text = (here / f"{name}.txt").read_text(encoding="utf-8")
    (here.parent / f"{name}.sculta").write_text(text.replace("@LIB@", (here / "lib.txt").read_text(encoding="utf-8").strip()), encoding="utf-8", newline="\n")
