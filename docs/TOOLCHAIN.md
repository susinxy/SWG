# 工具链
## 游戏信息分层规矩(E45.2, 主人 2026-12-04 定"要有个说法")
| 层 | 内容 | 规则 |
|---|---|---|
| **玩家信息**(默认可见) | 伤害飘字、附效角标(破甲/出血/灼烧/中毒/迟缓/虚弱)、名牌血韧条、克制图例、Lv/经验 | 中文、fusion12 全量字体、分区排版(左角标/右数字3轨) |
| **机制隐身**(不显形) | 易伤窗等内部短态(hidden=true) | 玩家不需要看见, 引擎内部生效 |
| **调试信息**(默认关) | STATE行/光影档提示/性能浮窗(F5)/F10取证 | 仅显式操作(tour/F5/F10)才出现, 正常游玩零出现 |
新增任何屏幕文本必须先归层; 调试文本混进战斗=违规(表检/评审拦)。

版本（唯一约定）
- 引擎版本：**Godot 4.7.1 stable**——与主人 Windows 端一致（2026-11-10 对齐）
- 本机唯一引擎：/home/susinxy/godot/godot（4.7.1 stable，系统里原有；曾误下载重复副本到 tools/godot，已删除）
- 无头测试直接宿主机跑；需要画面的录制走 docker+xvfb（挂载 ~/godot）
- 规则：以后所有测试与录制一律用 4.7.1；项目由 4.3 迁移而来，4 项自检在 4.7.1 全绿（2026-11-10）
- 升级需与主人商量（以主人电脑上的版本为准）
- 录帧渲染必须显式指定场景 res://scenes/m0.tscn（main.tscn 是像素管线旧脚本，会刷屏 save_png null 错误）
- 渲染容器命令: xvfb-run -a -s "-screen 0 1280x720x24" /gt/godot --path /w/game res://scenes/m0.tscn，env DEMO=mob/mobn/hit/hitn
- --headless 模式只有 dummy 渲染器，get_window().get_texture() 返回 null，存不了帧——录画面一律走 xvfb
- mob 演示三幕约 12 秒游戏时间: cap_every=6, cap_total=260, 正常版 10fps / 慢放版 5fps
