#!/usr/bin/env python3
# 立面立体感分析器v2(E35y): 遮罩驱动——realmask里圈实体blob, 到realshot同区量垂直亮度剖面
# 用法: python3 tools/facade_profile2.py <realshot.png> <realmask.png>
import sys
from PIL import Image

def lum(c): return 0.299*c[0] + 0.587*c[1] + 0.114*c[2]

def blobs(ent, min_size=80):
    seen = set(); out = []
    for seed in ent:
        if seed in seen: continue
        stack = [seed]; comp = []
        while stack:
            x, y = stack.pop()
            if (x, y) in seen or (x, y) not in ent: continue
            seen.add((x, y)); comp.append((x, y))
            stack += [(x+1,y),(x-1,y),(x,y+1),(x,y-1)]
        if len(comp) >= min_size: out.append(comp)
    return out

shot = Image.open(sys.argv[1]).convert("RGB")
mask = Image.open(sys.argv[2]).convert("RGB")
sx, sy = shot.size; mx, my = mask.size
scale = sx / mx
spx = shot.load(); mpx = mask.load()
ent = {(x, y) for y in range(my) for x in range(mx)
       if not (mpx[x, y][0] > 200 and mpx[x, y][1] < 60 and mpx[x, y][2] > 200)}
print(f"实体px={len(ent)} 遮罩{mx}x{my}→主图{sx}x{sy}")
bl = sorted(blobs(ent), key=len, reverse=True)
for i, b in enumerate(bl[:6]):
    xs = [p[0] for p in b]; ys = [p[1] for p in b]
    x0, x1 = int(min(xs)*scale), int(max(xs)*scale)
    y0, y1 = int(min(ys)*scale), int(max(ys)*scale)
    # 垂直剖面6段: 只取blob轮廓内的行(用mask行覆盖判定)
    prof = []
    for k in range(6):
        ry0 = y0 + (y1-y0)*k//6; ry1 = y0 + (y1-y0)*(k+1)//6
        vals = [lum(spx[x, y]) for y in range(ry0, max(ry1, ry0+1), 4)
                for x in range(x0, max(x1, x0+1), 4)
                if 0 <= x < sx and 0 <= y < sy and (x//int(scale), y//int(scale)) in ent]
        prof.append(round(sum(vals)/max(1, len(vals))))
    rng = max(prof) - min(prof)
    tag = "立体在(剖面有台阶)" if rng >= 18 else "平面化!(剖面平——立体感没了)"
    print(f"blob{i}: 屏x{x0}-{x1} y{y0}-{y1} 剖面={prof} 极差={rng} → {tag}")
