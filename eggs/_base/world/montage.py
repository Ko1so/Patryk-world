"""python montage.py out.png name name ...   puts several look_ pictures on one sheet"""
import sys
from pathlib import Path
from PIL import Image
here = Path(__file__).resolve().parent / "captures"
tiles = [Image.open(here / f"look_{n}.png").convert("RGB").resize((1000, 516), Image.LANCZOS) for n in sys.argv[2:]]
out = Image.new("RGB", (2000, 516 * -(-len(tiles) // 2)))
for i, t in enumerate(tiles):
    out.paste(t, (i % 2 * 1000, i // 2 * 516))
out.save(sys.argv[1])
