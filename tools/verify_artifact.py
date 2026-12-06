#!/usr/bin/env python3
# 出厂验货门(11-16 v20案后立): 解剖exe内嵌资源清单, 与基准exe对比+关键指纹必查。以后每次导出必跑。
# 用法: python3 tools/verify_artifact.py build/jianghu_v21.exe --baseline build/jianghu_v20.exe
import re, sys
def manifest(f):
    d = open(f, 'rb').read()
    # 以已知扩展名收尾, 不吃相邻字节(v22案: 贪婪匹配把后续 "01." 拼进路径造成假 MISSING)
    return set(n.decode() for n in re.findall(rb'\.godot/(?:imported|exported)/[A-Za-z0-9_./\-]+\.(?:scn|ctex|res|tex|import)', d))
new = sys.argv[1]
m_new = manifest(new)
print(f"新包资源数={len(m_new)} 文件={new}")
if '--baseline' in sys.argv:
    base = sys.argv[sys.argv.index('--baseline')+1]
    m_base = manifest(base)
    missing = sorted(m_base - m_new)
    # E46e: --allow-missing=有意删除豁免(演示资产退役等), 逗号分隔子串
    allow = [x for x in (sys.argv[sys.argv.index('--allow-missing')+1].split(",") if '--allow-missing' in sys.argv else []) if x]
    missing = [x for x in missing if not any(a in x for a in allow)]
    if missing:
        print("!!!MISSING vs baseline:"); [print("  ", x) for x in missing]; sys.exit(1)
    print(f"基准对比通过: 基准{len(m_base)}项全在新包")
    import hashlib
    h_new = hashlib.md5(open(new,'rb').read()).hexdigest()
    h_base = hashlib.md5(open(base,'rb').read()).hexdigest()
    if h_new == h_base:
        print("!!!假交付警报(回退包请带--expect-identical豁免): 新包与基准字节级相同(源码改动未进包或修复为空操作), 拦停")
        sys.exit(3)
for must in ['maria_0', 'maria_2', 'maria_scene', 'barbarian_scene', 'b_char_0']:
    if not any(must in x for x in m_new):
        print("!!!关键资源缺失:", must); sys.exit(1)
# .import 漂移检查: 只拦「修改/删除」(etc2重写事故类); 新增文件(??)属正常接入, 列出但不拦停
import subprocess
st = subprocess.run(['git', 'status', '--porcelain', 'art/'], capture_output=True, text=True).stdout.strip()
drift = "\n".join(l for l in st.splitlines() if l.strip() and not l.startswith('??'))
newf = "\n".join(l for l in st.splitlines() if l.startswith('??'))
if newf:
    print(f"新增资产 {len(newf.splitlines())} 行(不拦停)")
if drift:
    print("!!!IMPORT漂移(导出流程改写了既有资产配置, 需人工确认再出厂):")
    print(drift)
    sys.exit(2)
# 新资产也不许戴 etc2 面具出厂: 全库 png.import 必须无损(compress/mode=0), v19事故类的结构防线
import glob
bad = [p for p in glob.glob('art/**/*.png.import', recursive=True) if 'compress/mode=0' not in open(p).read()]
if bad:
    print("!!!NONLOSSLESS_MISSING:", bad)
    sys.exit(1)
print("ARTIFACT_VERIFY PASS (无.import漂移)")
