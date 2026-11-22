#!/usr/bin/env python3
# 色板美术工作台(主人11-22指令: 美术只碰美学不碰码)
# 用法:
#   python3 tools/palette_tool.py export          # style.json → art/palette/jianghu24.gpl
#   python3 tools/palette_tool.py import [gpl]    # gpl → 校验 → style.json (默认jianghu24.gpl)
#   python3 tools/palette_tool.py check  [gpl]    # 只校验不写(长度/格式/色距过近警告)
import json, sys, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STYLE = os.path.join(ROOT, "data/config/style.json")
GPL_DEF = os.path.join(ROOT, "art/palette/jianghu24.gpl")
GPL_DIR = os.path.join(ROOT, "art/palette")
N = 24  # 板长契约(与grade.gdshader守卫一致)

def read_gpl(path):
    hexes = []
    for ln in open(path, encoding="utf-8"):
        ln = ln.strip()
        if not ln or ln.startswith("#") or ln.startswith("GIMP") or ln.startswith("Name") or ln.startswith("Columns"):
            continue
        parts = ln.split()
        if len(parts) >= 3:
            try:
                r, g, b = int(parts[0]), int(parts[1]), int(parts[2])
            except ValueError:
                continue
            hexes.append(f"#{r:02x}{g:02x}{b:02x}")
    return hexes

def to_lab(hx):
    # OKLab(与引擎同公式)供色距检查
    def s2l(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (s2l(int(hx[i:i+2], 16)) for i in (1, 3, 5))
    l = 0.4122214708*r + 0.5363325363*g + 0.0514459929*b
    m = 0.2119034982*r + 0.6806995451*g + 0.1073969566*b
    s = 0.0883024619*r + 0.2817188376*g + 0.6299787005*b
    l, m, s = (x ** (1/3) if x > 0 else -((-x) ** (1/3)) for x in (l, m, s))
    return (0.2104542553*l + 0.7936177850*m - 0.0040720468*s,
            1.9779984951*l - 2.4285922050*m + 0.4505937099*s,
            0.0259040371*l + 0.7827717662*m - 0.8086757660*s)

def check(hexes):
    errs, warns = [], []
    if len(hexes) != N:
        errs.append(f"板长{len(hexes)}≠{N}契约(引擎侧会禁用色板档)")
    for i, h in enumerate(hexes):
        if not (isinstance(h, str) and len(h) == 7 and h[0] == "#"):
            errs.append(f"Slot{i} 非法hex: {h}")
    lab = [to_lab(h) for h in hexes[:N]]
    for i in range(len(lab)):
        for j in range(i+1, len(lab)):
            d = sum((a-b)**2 for a, b in zip(lab[i], lab[j])) ** 0.5
            if d < 0.02:
                warns.append(f"Slot{i}({hexes[i]})与Slot{j}({hexes[j]})色距{d:.3f}<0.02: 近乎重复=浪费板位")
    return errs, warns

def export():
    st = json.load(open(STYLE, encoding="utf-8"))
    pal = st.get("palette", [])
    lines = ["GIMP Palette", "Name: Jianghu24", "Columns: 8", "#"]
    for i, h in enumerate(pal):
        r, g, b = (int(h[j:j+2], 16) for j in (1, 3, 5))
        lines.append(f"{r:3d} {g:3d} {b:3d} Slot{i:02d} {h}")
    open(GPL_DEF, "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print(f"EXPORT OK: {len(pal)}色 → {os.path.relpath(GPL_DEF, ROOT)}")

def scene_of(path):
    import os as _os
    b = _os.path.basename(path)
    m2 = __import__("re").match("palette_(.+)\\.gpl", b)
    return m2.group(1) if m2 else None

def import_gpl(path):
    hexes = read_gpl(path)
    errs, warns = check(hexes)
    for w in warns:
        print("WARN:", w)
    if errs:
        for e in errs:
            print("ERROR:", e)
        print("IMPORT FAILED(不写表——零静默)")
        sys.exit(1)
    st = json.load(open(STYLE, encoding="utf-8"))
    sc = scene_of(path)
    if sc:
        old = st.setdefault("palette_scenes", {}).get(sc, [])
        st["palette_scenes"][sc] = hexes
    else:
        old = st.get("palette", [])
        st["palette"] = hexes
    json.dump(st, open(STYLE, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    changed = sum(1 for a, b in zip(old, hexes) if a != b)
    tgt = f"palette_scenes.{sc}" if sc else "palette"
    print(f"IMPORT OK: {os.path.relpath(path, ROOT)} → style.json[{tgt}] ({changed}色变动; 警告不拦停, 错误拦停)")

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "export"
    if cmd == "export":
        export()
    elif cmd == "import":
        import_gpl(sys.argv[2] if len(sys.argv) > 2 else GPL_DEF)
    elif cmd == "check":
        hexes = read_gpl(sys.argv[2] if len(sys.argv) > 2 else GPL_DEF)
        errs, warns = check(hexes)
        for w in warns:
            print("WARN:", w)
        for e in errs:
            print("ERROR:", e)
        print("CHECK:", "FAIL" if errs else f"OK({len(hexes)}色)")
