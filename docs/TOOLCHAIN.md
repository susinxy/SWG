# 工具链版本（唯一约定）
- 引擎版本：**Godot 4.7.1 stable**——与主人 Windows 端一致（2026-11-10 对齐）
- 本机唯一引擎：/home/susinxy/godot/godot（4.7.1 stable，系统里原有；曾误下载重复副本到 tools/godot，已删除）
- 无头测试直接宿主机跑；需要画面的录制走 docker+xvfb（挂载 ~/godot）
- 规则：以后所有测试与录制一律用 4.7.1；项目由 4.3 迁移而来，4 项自检在 4.7.1 全绿（2026-11-10）
- 升级需与主人商量（以主人电脑上的版本为准）
- 录帧渲染必须显式指定场景 res://scenes/m0.tscn（main.tscn 是像素管线旧脚本，会刷屏 save_png null 错误）
- 渲染容器命令: xvfb-run -a -s "-screen 0 1280x720x24" /gt/godot --path /w/game res://scenes/m0.tscn，env DEMO=mob/mobn/hit/hitn
- --headless 模式只有 dummy 渲染器，get_window().get_texture() 返回 null，存不了帧——录画面一律走 xvfb
- mob 演示三幕约 12 秒游戏时间: cap_every=6, cap_total=260, 正常版 10fps / 慢放版 5fps
