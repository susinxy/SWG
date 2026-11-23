import re
p = "scripts/core/settings_menu.gd"
s = open(p, encoding="utf-8").read()

# 主切换路: 替换损坏的inner行
bad1 = '\t\t\tvar inner := "ping 127.0.0.1 -n 3 > nul & start "" "" + exe + "" " + " ".join(args)'
good1 = '\t\t\tvar inner := "ping 127.0.0.1 -n 3 > nul & start \\"\\" \\"" + exe + "\\" " + " ".join(args)'
assert bad1 in s, "B1丢"
s = s.replace(bad1, good1, 1)

# 看门狗路
bad2 = '\t\tvar inner2 := "ping 127.0.0.1 -n 3 > nul & start "" "" + exe2 + "" --rendering-method " + RM_NAMES[0]'
good2 = '\t\tvar inner2 := "ping 127.0.0.1 -n 3 > nul & start \\"\\" \\"" + exe2 + "\\" --rendering-method " + RM_NAMES[0]'
if bad2 in s:
    s = s.replace(bad2, good2, 1)
    print("inner2修")

open(p, "w", encoding="utf-8").write(s)
print("inner修 OK")
