#!/usr/bin/env python3
# 立面立体感分析器(E35y): 输入主人F10实机图, 自动定位楼并输出垂直亮度剖面
# 用法: python3 tools/facade_profile.py <图1=立体感在> <图2=立体感失>
# 输出: 每栋楼的顶带/侧带亮度 + 地面投影影有无 → 直接判"影子没了"还是"明暗没了"还是"几何没了"
import sys
from PIL import Image

def lum(c): return 0.299*c[0]+0.587*c[1]+0.114*c[2]

def analyze(path):
    im = Image.open(path).convert("RGB")
    W, H = im.size
    px = im.load()
    print(f"\n=== {path} ({W}x{H}) ===")
    # 楼色特征: 棕(201,151,106)±30 与 蓝灰(107,127,148)±30 —— 找大块
    for name, ref in [("棕楼", (201,151,106)), ("蓝灰楼", (107,127,148))]:
        pts = [(x, y) for y in range(0, H, 6) for x in range(0, W, 6)
               if all(abs(px[x,y][i]-ref[i]) < 34 for i in range(3))]
        if len(pts) < 30:
            print(f"  {name}: 未见(或<30px)")
            continue
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        bx0, bx1, by0, by1 = min(xs), max(xs), min(ys), max(ys)
        # 垂直剖面: 楼包围盒内每1/6高度行的均亮
        prof = []
        for k in range(6):
            y0 = by0 + (by1-by0)*k//6; y1 = by0 + (by1-by0)*(k+1)//6
            vals = [lum(px[x, y]) for y in range(y0, max(y1, y0+1), 3)
                    for x in range(bx0, bx1, 3)
                    if all(abs(px[x,y][i]-ref[i]) < 50 for i in range(3))]
            prof.append(round(sum(vals)/max(1,len(vals))))
        print(f"  {name}: 屏区 x{bx0}-{bx1} y{by0}-{by1} 尺寸{bx1-bx0}x{by1-by0} 垂直剖面(上→下)={prof}")
        # 剖面平坦=几何在但明暗没了; 只有上带=立面被挤出画面; 剖面数值高=洗亮
    # 地面影: 草地色(154,138,106)±25 之外的暗地面占比(楼脚周围)
    dark_ground = 0; tot = 0
    for y in range(0, H, 8):
        for x in range(0, W, 8):
            c = px[x, y]
            g = lum(c)
            if abs(c[0]-154) < 40 and abs(c[1]-138) < 40:
                tot += 1
                if g < 95:
                    dark_ground += 1
    print(f"  地面暗斑(投影影)占比: {100*dark_ground//max(1,tot)}% (地面样本{tot})")

if __name__ == "__main__":
    for p in sys.argv[1:]:
        analyze(p)
