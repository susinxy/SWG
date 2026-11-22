#!/usr/bin/env python3
# 合成预览图: 色块表 + 白天/夜景场景截图 三合一
import json, os
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
st = json.load(open(os.path.join(ROOT, "data/config/style.json"), encoding="utf-8"))
pal = st.get("palette", [])
W, H = 640, 360
board = Image.new("RGB", (W, 96), (20, 20, 24))
d = ImageDraw.Draw(board)
cw = W // 8
for i, hx in enumerate(pal):
    x, y = (i % 8) * cw, (i // 8) * 32
    d.rectangle([x+2, y+2, x+cw-2, y+28], fill=hx)
img = Image.new("RGB", (W, 96 + H * 2 + 8), (12, 12, 16))
img.paste(board, (0, 0))
for k, f in enumerate(["s1_day_palette", "s2_night_palette"]):
    p = f"/tmp/shot_{f}.png"
    if os.path.exists(p):
        img.paste(Image.open(p).convert("RGB").resize((W, H)), (0, 96 + k * (H + 8)))
out = os.path.join(ROOT, "shots/palette_preview.png")
os.makedirs(os.path.dirname(out), exist_ok=True)
img.save(out)
print("PREVIEW OK:", out)
