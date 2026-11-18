#!/usr/bin/env python3
# E13 look-dev 2x2 拼图: raw/pixel/lut/full 同灰盒四档
from PIL import Image, ImageDraw, ImageFont
import os, sys
os.chdir(os.path.join(os.path.dirname(__file__), '..'))
stages = [("raw", "1 raw  baseline"), ("pixel", "2 + pixel grain"), ("lut", "3 + quarantine LUT"), ("full", "4 + night/fires/flicker (FULL)")]
imgs = []
for k, _ in stages:
    p = f"shots/lookdev_{k}.png"
    if not os.path.exists(p):
        sys.exit(f"缺片: {p}")
    im = Image.open(p).convert("RGB")
    im = im.resize((960, 540), Image.LANCZOS)
    imgs.append((im, _))
cell_w, cell_h, bar = 960, 540, 34
grid = Image.new("RGB", (cell_w * 2 + 12, (cell_h + bar) * 2 + 12), (18, 18, 24))
d = ImageDraw.Draw(grid)
try:
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
except Exception:
    f = ImageFont.load_default()
for i, (im, label) in enumerate(imgs):
    x = (i % 2) * (cell_w + 12)
    y = (i // 2) * (cell_h + bar + 12)
    d.text((x + 8, y + 4), label, fill=(255, 230, 140), font=f)
    grid.paste(im, (x, y + bar))
grid.save("shots/lookdev_2x2.png")
print("MONTAGE OK shots/lookdev_2x2.png")
