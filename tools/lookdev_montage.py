#!/usr/bin/env python3
# E13 look-dev 2x2 拼图: raw/pixel/lut/full 同灰盒四档
from PIL import Image, ImageDraw, ImageFont
import os, sys
os.chdir(os.path.join(os.path.dirname(__file__), '..'))
stages = [("raw", "1 raw baseline"), ("pixel", "2 + pixel grain"), ("lut", "3 + LUT"), ("full", "4 + night/fires (FULL)"), ("flat", "5 + quantize8 + dither (FLAT)"), ("n2", "6 FLAT + night (N2 = ALL)")]
imgs = []
for k, _ in stages:
    p = f"shots/lookdev_{k}.png"
    if not os.path.exists(p):
        sys.exit(f"缺片: {p}")
    im = Image.open(p).convert("RGB")
    im = im.resize((960, 540), Image.LANCZOS)
    imgs.append((im, _))
cell_w, cell_h, bar = 960, 540, 34
cols, rows = 3, 2
grid = Image.new("RGB", (cell_w * cols + 12 * (cols - 1), (cell_h + bar) * rows + 12 * (rows - 1)), (18, 18, 24))
d = ImageDraw.Draw(grid)
try:
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
except Exception:
    f = ImageFont.load_default()
for i, (im, label) in enumerate(imgs):
    x = (i % cols) * (cell_w + 12)
    y = (i // cols) * (cell_h + bar + 12)
    d.text((x + 8, y + 4), label, fill=(255, 230, 140), font=f)
    grid.paste(im, (x, y + bar))
grid.save("shots/lookdev_grid.png")
print("MONTAGE OK shots/lookdev_grid.png")
