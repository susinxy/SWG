#!/usr/bin/env python3
# 出厂验货门(11-16 v20案后立): 解剖exe内嵌资源清单, 与基准exe对比+关键指纹必查。以后每次导出必跑。
# 用法: python3 tools/verify_artifact.py build/jianghu_v21.exe --baseline build/jianghu_v20.exe
import re, sys
def manifest(f):
    d = open(f, 'rb').read()
    return set(n.decode() for n in re.findall(rb'\.godot/(?:imported|exported)/[A-Za-z0-9_./\-]+', d))
new = sys.argv[1]
m_new = manifest(new)
print(f"新包资源数={len(m_new)} 文件={new}")
if '--baseline' in sys.argv:
    base = sys.argv[sys.argv.index('--baseline')+1]
    m_base = manifest(base)
    missing = sorted(m_base - m_new)
    if missing:
        print("!!!MISSING vs baseline:"); [print("  ", x) for x in missing]; sys.exit(1)
    print(f"基准对比通过: 基准{len(m_base)}项全在新包")
for must in ['maria_0', 'maria_2', 'maria_scene']:
    if not any(must in x for x in m_new):
        print("!!!关键资源缺失:", must); sys.exit(1)
# .import 漂移检查: 导出/导入流程若改写了 art 下 .import(如etc2重写事故), 必须人工确认
import subprocess
drift = subprocess.run(['git', 'status', '--porcelain', 'art/'], capture_output=True, text=True).stdout.strip()
if drift:
    print("!!!IMPORT漂移(导出流程改写了资产配置, 需人工确认再出厂):")
    print(drift)
    sys.exit(2)
print("ARTIFACT_VERIFY PASS (无.import漂移)")
