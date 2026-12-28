#!/usr/bin/env python3
# E66出厂包解剖: 从exe尾部提取Godot pck, 列出文件清单+断言关键资产在场
import sys, struct, re

path = sys.argv[1]
must = sys.argv[2:] if len(sys.argv) > 2 else ["shaders/fire_shadow_blob.gdshader"]
data = open(path, "rb").read()
off = data.rfind(b"GDPC")
if off < 0:
    print("PACK ANCHOR NOT FOUND")
    sys.exit(1)
p = data[off:]
print("pck at +%d size=%d ver=%d" % (off, len(p), struct.unpack("<I", p[4:8])[0]))
# 文件名在pck里以明文路径出现, 直接扫
names = set(re.findall(rb"[a-z0-9_/.-]{6,64}\.(?:gdshader|gd|json|tscn|tres|glb|png|wav|ttf)", p, re.I))
found = {}
for m in must:
    hit = any(n.decode(errors="ignore").endswith(m) or m in n.decode(errors="ignore") for n in names)
    found[m] = hit
    print(("PACK OK  " if hit else "PACK MISS") + " " + m)
print("PACK files=", len(names))
sys.exit(0 if all(found.values()) else 2)
