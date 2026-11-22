# 色板美术工作流（E22·主人11-22指令: 美术只碰美学）

## 唯一事实源
`art/palette/jianghu24.gpl`（GIMP/Aseprite/Krita 通用色板格式）

## 美术（您）的操作——全程零代码
1. **改色**: Aseprite 打开色板（调色板→导入色板→jianghu24.gpl），挑颜色、改颜色，存回 .gpl
   （或直接告诉我要的感觉: "夜再冷些/火再艳些"，我代调）
2. **应用**: `python3 tools/palette_tool.py import`（自动校验: 板长/格式/色距过近警告，错误拦停零静默）
3. **看图**: `bash tools/palette_preview.sh` → `shots/palette_preview.png`（色块表+白天+夜景三合一）
4. 不满意回到第1步循环。

## 机制件
- `tools/palette_tool.py`: export(style→gpl) / import(gpl→校验→style) / check(只查)
- `tools/palette_preview.sh`: 渲染预览对图（容器渲染+合成）
- 引擎侧: palette_mode 开关 + 板长24守卫(配错回旧档并报错) + OKLab CPU预计算(帧预算安全)

## 契约
- 板长=24（shader uniform 与守卫一致；改板长需同步改三处，默认别动）
- 槽位语义: 0-7 冷色阶(夜/影/金属) 8-11 草绿阶 12-16 暖火阶 17-18 肤色 19-21 血色 22-23 木土阶
