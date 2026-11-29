# 关卡外观配置

`themes.json` 保存可组合主题。正式远征通过[逐关配置](../expedition/stages/)的 `art` 引用主题并指定局部外观。独立测试场景可沿用 `assignments.json`。棋盘尺寸、地形和通行规则在[棋盘库](../expedition/layouts.json)。

在 `scenes/dev/battle/map_art_editor.tscn` 按 F6，选择关卡后“保存到此关卡”。新增关卡从正式目录自动列入；未知 ID 在无配置时沿用源图/默认外观。原始地图文件始终是几何规格的唯一来源。

正式关卡键使用 `stage_NNN`，开发样例使用 `stage_demo_NNN`。方案直接指定飘落物、地表点缀和外围树种。每关的 `theme` 直接填美术方案 ID（`art_*`）。布局在 `data/expedition/layouts.json` 中独立选择。逐关配置见 [Excel 对照表](../../docs/battle/expedition_ids.xlsx)。

旧版外观里的 `season` 和 `weather: "auto"` 在读取时换算为具体效果。旧文件单独指定的细雨、轻雪等仍优先使用。编辑器保存时会写入方案 ID 和相对方案的差异。

字段和完整流程见 [关卡主题说明](../../docs/battle/MAP_THEMES.md)。
