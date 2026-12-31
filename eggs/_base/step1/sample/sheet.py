"""Contact sheet: python sheet.py out.png <cols> <cell> label=img[,img,img] ...  (images in one job are tiled side by side)"""
import sys
from PIL import Image, ImageDraw, ImageFont

out, cols, cell, jobs = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
tiles = []
for job in jobs:
    label, _, paths = job.partition("=")
    imgs = [Image.open(p).convert("RGB").resize((cell, cell), Image.LANCZOS) for p in paths.split(",")]
    tile = Image.new("RGB", (cell * len(imgs), cell + 22), (30, 30, 36))
    for i, img in enumerate(imgs):
        tile.paste(img, (i * cell, 22))
    ImageDraw.Draw(tile).text((6, 4), label, fill=(255, 255, 255), font=ImageFont.load_default(14))
    tiles.append(tile)
w = max(t.width for t in tiles) + 6
rows = (len(tiles) + cols - 1) // cols
sheet = Image.new("RGB", (w * cols, rows * (cell + 28)), (12, 12, 16))
for i, tile in enumerate(tiles):
    sheet.paste(tile, ((i % cols) * w, (i // cols) * (cell + 28)))
sheet.save(out)
