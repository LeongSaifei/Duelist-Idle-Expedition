# 远征操作与像素地标

[图标目录指南](../../README.md) · [远征 50 关美术库](../../../../docs/UI/expedition-art-catalog.md)

远征操作沿用现有 SVG 与按钮动画。关卡地标使用正面 2D 像素画法，10 个区域共 50 张独立图片，逐关登记，绑定正式远征 `stage_001`–`stage_050`。

地标接触表为 `assets/icons/expedition/landmarks/originals/expedition_landmark_sheet.png`，50 张分离原图与共用运行图集可查阅 `assets/icons/_generated/source/catalog.json`（旧版 50 关 AI 生图提示词 `landmarks.{camp,expansion}-prompts.json` 已归档至 `archive/ui/retired_expedition_shaders_and_prompts_20261128/`）。

运行图集 `expedition_landmarks.png` 为 960×1920，5 列 × 10 行，每格 192×192，脚底锚点 (96,176)，区域与原图哈希记录在 [landmarks.json](landmarks.json)。使用近邻采样与二值透明（0/255），保留原图色彩与分离小组件；普通窗口显示 96 逻辑像素，紧凑窗口显示 32 逻辑像素。

重建命令为 `uv run --with pillow python tools/icons/build_expedition_landmarks.py`（若需重新生成 2026-11-27 和风将棋木棋地标源图，先执行 `tools/icons/generate_shogi_landmarks.py`）。普通重建保留各张独立原图的修改；`--extract-sheet` 仅用于明确从汇总表恢复原图。完整 10 区域 50 关说明见 [远征 50 关美术库](../../../../docs/UI/expedition-art-catalog.md)。

原五张插画、旧图集、提示词及哈希记录保存在 `archive/ui/expedition_landmarks_illustrated/`；更早的低色数像素原图保存在 `archive/ui/expedition_landmarks_before_camp_20261112/`；2026-11-27 升级将棋木棋前的地标素材保存在 `archive/icons/expedition_landmarks_before_shogi_20261127/`。原资源路径的导入身份继续保留。

下表列出远征按钮与前三区域地标示例；其余七个区域（苍苇泽地、幽菌岩窟、苍晶深窟、霜枝寒林、寂雪群岭、玄岩裂谷、灰烬古垒，各 5 关）均共用同一张 [expedition_landmarks.png](expedition_landmarks.png)，完整 ID 索引见 [assets/icons/_generated/source/catalog.json](../../_generated/source/catalog.json) 与 [landmarks.json](landmarks.json)。

| ID | 名称 | 运行图片 |
| --- | --- | --- |
| `map` | 远征地图 | [map.png](../map/hover.png) |
| `start` | 出征 | [start.png](../start/hover.png) |
| `retry` | 重试关卡 | [retry.png](../retry/hover.png) |
| `retreat` | 撤离战斗 | [retreat.png](../retreat/hover.png) |
| `expedition_pass` | 风林 · 纵深推进 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_duel` | 风林 · 区域决斗 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_outpost` | 风林 · 外围巡哨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_camp` | 风林 · 前锋营寨 | [expedition_landmarks.png](expedition_landmarks.png) |
| `expedition_supply` | 风林 · 补给截断 | [expedition_landmarks.png](expedition_landmarks.png) |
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
