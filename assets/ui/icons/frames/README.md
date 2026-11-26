# 图标运行图片与帧图集

目录按用途与 `../source/` 对齐，分类说明和扩展步骤见 [总指南](../README.md)。`.import` 与图片同目录，Godot 动画资源放在 `assets/animations/icons/`。

## 清单与路径

根 `manifest.json` 覆盖 118 个条目：62 个通用动画、5 个成就分类、50 个逐关远征地标与 1 张地标母版。`atlas` 相对 `frames/` 根目录；`source`（若存在）相对 `source/` 根目录，均包含分类前缀。必须与 `source/catalog.json` 中的路径一致。

- 通用动画：六个分类目录，每张透明 PNG 为 192×192，4×4 布局，每帧 48×48，共 16 帧。62 张图集总计 992 帧，首尾精确等于原始 SVG 的 2× 栅格化结果。帧序、时长、单次播放语义和 24px 逻辑面积由根清单记录。
- `achievement_categories/`：五张静态 96×96 分类图片与补充 `manifest.json`，类型 `static_category`。
- `expedition/expedition_landmarks.png`：10 个区域共 50 张地标共用的透明图集（960×1920，5×10 帧各 192×192），类型 `static_landmark`；区域与脚底锚点在 `expedition/landmarks.json`。同目录的 map/start/retry/retreat PNG 仍属于通用按钮动画。

动画图集关闭 Mipmap 与整图透明边缘扩散，避免相邻帧串色；运行时裁出单帧并共享纹理。成就 / 地标静态图片不加入按钮动画库。

## 重建与预览

```sh
python3 tools/icons/generate_samurai_icons.py
python3 tools/icons/build_samurai_icon_animations.py
Godot --headless --path . --script tools/icons/compile_pixel_icons.gd
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --path . --script tools/icons/preview_samurai_icon_animations.gd
```

全站界面图标统一使用 `TEXTURE_FILTER_NEAREST` 近邻像素采样；旧栅格化脚本 `tools/icons/rasterize_samurai_icon_animations.gd` 保留兼容。动画 SVG 中间帧和截图写入 `.local/artifacts/`，不混入本目录。完整预览同时播放所有图标仅用于审阅；游戏按悬停 / 点击分别触发，并遵循减少动态效果设置。独立静态图片使用专用编译器，见总指南。
