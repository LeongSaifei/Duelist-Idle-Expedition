# 远征操作与像素地标

远征操作沿用现有 SVG 与按钮动画。关卡地标使用正面 2D 像素画法，三个区域共 15 张独立图片，逐关登记。

地标母版为 `source/expedition/expedition_landmark_sheet.png`，完整提示词在 `landmarks.prompts.json`，共享 32 色表在 `landmarks.palette.json`。母版、15 张分离原图与共用运行图集均登记在 `source/catalog.json`。

运行图集为 320×192，5 列 × 3 行，每格 64×64，脚底锚点 (32,58)。使用近邻采样，标准窗口按 1× 逻辑尺寸、紧凑窗口按 0.5× 展示；屏幕输出继续遵循游戏 DPI。

首次从母版提取原图使用 `uv run --with pillow python tools/icons/build_expedition_landmarks.py --extract-sheet`。普通重建省略 `--extract-sheet`，保留各张原图的独立修改。编译时提取主轮廓、清除相邻格零散像素，使用固定色表且关闭抖动，透明像素为 0，实体像素为 255。

原五张插画、旧图集、提示词及哈希记录保存在 `archive/ui/expedition_landmarks_illustrated/`。原资源路径的导入身份继续保留。

| ID | 名称 | 运行图片 |
| --- | --- | --- |
| `map` | 远征地图 | [map.png](map.png) |
| `start` | 出征 | [start.png](start.png) |
| `retry` | 重试关卡 | [retry.png](retry.png) |
| `retreat` | 撤离战斗 | [retreat.png](retreat.png) |
| `expedition_pass` | 风语林地 · 纵深推进 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_duel` | 风语林地 · 区域决斗 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_outpost` | 风语林地 · 外围巡哨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_camp` | 风语林地 · 前锋营寨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_supply` | 风语林地 · 补给截断 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_landmark_sheet` | 远征像素地标母版 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_highland_outpost` | 琥珀荒原 · 外围巡哨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_highland_pass` | 琥珀荒原 · 纵深推进 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_highland_supply` | 琥珀荒原 · 补给截断 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_highland_camp` | 琥珀荒原 · 前锋营寨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_highland_duel` | 琥珀荒原 · 区域决斗 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_ruins_outpost` | 暮色遗迹 · 外围巡哨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_ruins_pass` | 暮色遗迹 · 纵深推进 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_ruins_supply` | 暮色遗迹 · 补给截断 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_ruins_camp` | 暮色遗迹 · 前锋营寨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_ruins_duel` | 暮色遗迹 · 区域决斗 | [expedition_landmarks.png](expedition_landmarks.png) |
