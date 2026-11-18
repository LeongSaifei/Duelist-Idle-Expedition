# 远征操作与像素地标

远征操作沿用现有 SVG 与按钮动画。美术库包含十个区域共50张独立正面2D像素地标，每五张对应一个场景；正式关卡内容仍由原玩法库独立提供。

前15张保留营地参考原图，提示词见 [landmarks.camp-prompts.json](landmarks.camp-prompts.json)。新增35张逐件使用内置image_gen生成，提示词与目标原图路径见 [landmarks.expansion-prompts.json](landmarks.expansion-prompts.json)。`expedition_landmark_sheet.png` 是编译器汇总的50张接触表，各原图、接触表与运行图集均登记在 `source/catalog.json`。

运行图集为960×1920，5列×10行，每格192×192，脚底锚点 (96,176)。前3行保持原像素不变。保留原图色彩，近邻采样；普通窗口显示96逻辑像素，紧凑窗口显示32逻辑像素。普通窗口地标按钮为128×146，路线间隔196逻辑像素。

完整分组、素材与预览入口见 [50关美术库](../../../../../docs/UI/expedition-art-catalog.md)。后35个槽位的`stage_id`仅为未来美术绑定预留，不添加敌人、掉落、关卡规则或解锁内容。

通过 `uv run --with pillow python tools/icons/build_expedition_landmarks.py` 重建。编译器保留整张透明剪影，包括分离的木箱、栏杆、苔草等细节；不再用“最大连通块”删去这些小组件，也不强制压到32色。透明为0、实体为255。`--extract-sheet` 仅用于明确从汇总表恢复原图的操作，普通重建不使用。

原五张插画、旧图集、提示词及哈希记录保存在 `archive/ui/expedition_landmarks_illustrated/`。原资源路径的导入身份继续保留。

此前的低色数像素原图和提示词保存在 `archive/ui/expedition_landmarks_before_camp_20261112/`；旧 `landmarks.palette.json` 仍供早期小型篝火配景重建使用，不限制当前地标颜色。

| ID | 名称 | 原图 |
| --- | --- | --- |
| `map` | 远征地图 | [map.svg](map.svg) |
| `start` | 出征 | [start.svg](start.svg) |
| `retry` | 重试关卡 | [retry.svg](retry.svg) |
| `retreat` | 撤离战斗 | [retreat.svg](retreat.svg) |
| `expedition_pass` | 风语林地 · 纵深推进 | [expedition_pass.png](expedition_pass.png) |
| `expedition_duel` | 风语林地 · 区域决斗 | [expedition_duel.png](expedition_duel.png) |
| `expedition_outpost` | 风语林地 · 外围巡哨 | [expedition_outpost.png](expedition_outpost.png) |
| `expedition_camp` | 风语林地 · 前锋营寨 | [expedition_camp.png](expedition_camp.png) |
| `expedition_supply` | 风语林地 · 补给截断 | [expedition_supply.png](expedition_supply.png) |
| `expedition_landmark_sheet` | 远征像素地标母版 | [expedition_landmark_sheet.png](expedition_landmark_sheet.png) |
| `expedition_highland_outpost` | 琥珀荒原 · 外围巡哨 | [expedition_highland_outpost.png](expedition_highland_outpost.png) |
| `expedition_highland_pass` | 琥珀荒原 · 纵深推进 | [expedition_highland_pass.png](expedition_highland_pass.png) |
| `expedition_highland_supply` | 琥珀荒原 · 补给截断 | [expedition_highland_supply.png](expedition_highland_supply.png) |
| `expedition_highland_camp` | 琥珀荒原 · 前锋营寨 | [expedition_highland_camp.png](expedition_highland_camp.png) |
| `expedition_highland_duel` | 琥珀荒原 · 区域决斗 | [expedition_highland_duel.png](expedition_highland_duel.png) |
| `expedition_ruins_outpost` | 暮色遗迹 · 外围巡哨 | [expedition_ruins_outpost.png](expedition_ruins_outpost.png) |
| `expedition_ruins_pass` | 暮色遗迹 · 纵深推进 | [expedition_ruins_pass.png](expedition_ruins_pass.png) |
| `expedition_ruins_supply` | 暮色遗迹 · 补给截断 | [expedition_ruins_supply.png](expedition_ruins_supply.png) |
| `expedition_ruins_camp` | 暮色遗迹 · 前锋营寨 | [expedition_ruins_camp.png](expedition_ruins_camp.png) |
| `expedition_ruins_duel` | 暮色遗迹 · 区域决斗 | [expedition_ruins_duel.png](expedition_ruins_duel.png) |
