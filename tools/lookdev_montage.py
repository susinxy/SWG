#!/usr/bin/env python3
# E13 look-dev 2x2 拼图: raw/pixel/lut/full 同灰盒四档
from PIL import Image, ImageDraw, ImageFont
import os, sys
os.chdir(os.path.join(os.path.dirname(__file__), '..'))
import sys
LBL = {"raw": "1 raw baseline", "pixel": "2 grain x3 (current)", "lut": "3 + LUT", "full": "4 night/fires",
       "flat": "5 quant8+dither (REJECTED: fabric)", "n2": "6 night all-on (REJECTED: fabric)",
       "fine": "7 HD grain x2 + LUT", "q12": "8 x2 + 16lv + edge-dither", "night3": "9 night x2 + 16lv + edge-dither"}
sel = sys.argv[1:] or list(LBL.keys())
stages = [(k, LBL[k]) for k in sel]
imgs = []
for k, _ in stages:
    p = f"shots/lookdev_{k}.png"
    if not os.path.exists(p):
        sys.exit(f"缺片: {p}")
    im = Image.open(p).convert("RGB")
    im = im.resize((1280, 720), Image.NEAREST)  # 2x最近邻: 颗粒/抖动点阵必须原样可见
    imgs.append((im, _))
cell_w, cell_h, bar = 1280, 720, 40
cols, rows = 2, 3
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
