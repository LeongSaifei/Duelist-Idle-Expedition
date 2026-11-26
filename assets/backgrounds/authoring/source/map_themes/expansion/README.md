# 新增战斗场景素材

本组使用内置`image_gen`逐件生成8张和纸远景、16个透明场景物件，共24张原图。完整提示词、源图目标路径和物件分类见[prompts.json](prompts.json)。

继续采用现有战斗的浮岛棋盘、斜俯视环境物件和和纸远景模式。背景中央保持留白，物件统一左上侧光，地表效果、昼夜、风、水、雾和灯光由原有8个渲染层处理。角色与HUD不使用环境夜色材质。

| 场景 | 远景 | 新物件 |
| --- | --- | --- |
| `art_reed_marsh` | `reed_mist.png` | `marsh_pavilion.png`、`reed_willow.png` |
| `art_fungal_karst` | `karst_ink.png` | `cave_watchhouse.png`、`fungal_stone.png` |
| `art_crystal_depths` | `quartz_haze.png` | `quartz_gate.png`、`quartz_cluster.png` |
| `art_frost_forest` | `frost_forest_ink.png` | `frost_guardhouse.png`、`frost_cypress.png` |
| `art_snow_pass` | `snow_pass_ink.png` | `snow_pass_gate.png`、`snow_cairn.png` |
| `art_basalt_rift` | `basalt_ink.png` | `basalt_shrine.png`、`basalt_columns.png` |
| `art_ashen_fortress` | `ashen_ink.png` | `ash_bastion.png`、`dead_cypress.png` |
| `art_river_sanctuary` | `river_sanctuary_ink.png` | `river_pavilion.png`、`moss_arch.png` |

编译器为`tools/backgrounds/build_battle_scenes.py`。运行图在`assets/backgrounds/frames/map_themes/expansion/`，远景1536×1024；物件256×320、脚底锚点(128,312)，保留原透明通道，等比缩放后底部锚定。清单及源图/运行图SHA-256在`assets/backgrounds/metadata/map_themes/expansion.json`。

场景配方在`data/map_art/themes.json`，外围组件编排在`data/map_art/scene_expansion.json`。`assignments.json`仅调整已有远征关卡的外观绑定，不改地图、河流、部署、导航、角色动画、敌人或奖励。

```sh
uv run --with pillow python tools/backgrounds/build_battle_scenes.py
uv run --with pillow python tools/backgrounds/build_battle_scenes.py --check
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --path . scenes/dev/battle/combat_preview.tscn
```

战斗预览顶部可切换全部 30 套战斗美术方案（含本组新增 8 组），继续支持滚轮缩放、中键拖动、F 复位、空格暂停和 R 重播。关卡美术编辑器也可选择新方案并逐件绘制新增外围物件。
