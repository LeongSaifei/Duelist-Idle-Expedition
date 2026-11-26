# 关卡美术编辑器

[战斗导航](README.md) · [远征布局与美术手册](MAP_THEMES.md) · [战斗表现](COMBAT_PRESENTATION.md)

## 快速启动：为正式关卡配置外观

在 Godot 打开 `scenes/dev/battle/map_art_editor.tscn` 按 **F6**（或命令行运行 `Godot --path . res://scenes/dev/battle/map_art_editor.tscn`）：从正式关卡列表选一关，再选 `art_*` 美术方案与清晨 / 白昼 / 黄昏 / 月夜四档光照；滚轮缩放、中键平移预览，点击「保存样式」写入 `data/map_art/assignments.json`，点「还原」放弃未保存修改。完整配方与保存流程见 [打开与保存](MAP_THEMES.md#打开与保存)。

## 战斗测试台逻辑地图编辑（兼容工具）

在 [战斗测试台](../../tools/battle_lab/README.md) 点击「编辑地图…」可打开草稿逻辑编辑器（`tools/battle_lab/ui/map_art_editor.gd`）。「应用」将校验通过的草稿交给独立测试台试打，**不会覆盖正式远征关卡定义**；仅「另存为 JSON」写盘。

- **尺寸与地形**：支持 `1～32` 格任意长宽，格子恒为正方形；画笔含河流、陆地、红/蓝/禁止部署、固定远程位（`F`），左键拖画、右键擦除，实时标红禁止的 2×2 对角缝。滚轮缩放、中键平移、「适应窗口」复位；支持 40 步撤销/重做与示例载入。
- **美术与外围笔刷**：可切换「美术与部署 / 纯美术 / 逻辑格」视图，修改主题、细节种子、外围开关与「悬浮空岛 / 石庭地面」边缘样式；手绘地面材质/装饰默认锁定并在重新生成时保留，外围笔刷可固定松树、枫树、门庭、石塔、阵幕、瞭望橹、石灯或留白。
- **桥梁工具**：支持横/纵方向、木桥/石桥及 `1～4` 格跨度，放置时将对应河格转为可通行陆地并保留桥下连续水面；撤销可恢复整次修改。

## 浮世绘卷默认渲染、空岛与动态光影

基础神社棋盘默认采用 **暖和纸 + 淡墨富士远景 + 浮世绘卷云海**，自动铺地跟随部署元数据（我方桧木、敌方焦木/暖石、中立枯山水加同心弧纹与景石/汀步），外围按场景组布置鸟居、五重石塔、阵幕枪架、石垣瞭望橹与矮石垣/木护栏；正式远征的 30 套主题方案在此管线上按配方替换地表、水系、岛缘与远景（详见 [MAP_THEMES.md](MAP_THEMES.md)）。

- **悬浮空岛（`board_art_island.gd`）**：默认以整体青墨斧劈石体（`island_mass.gdshader`）与河口水幕托底，下缘渐隐入暖白卷云海（`air.gdshader`）；外围自然裁切不改变矩形逻辑棋盘与碰撞。旧岩壁与古根素材仍保存在库中供兼容参考。
- **多层光影与显式时钟（`board_art_effects.gd`、`board_art_life.gd`）**：提供清晨 / 白昼 / 黄昏 / 月夜光照预设及光度、风、雾参数；灯笼使用真实 `PointLight2D`（仅作用于地面 mask=2，不影响角色与 HUD），枫松与战旗采用根部固定风动，飘叶使用 `GPUParticles2D`。所有 Shader 与粒子共享显式时钟，关闭动态、开启「减少动态效果」或隐藏窗口即同时冻结；关闭光影回退纯贴图绘制。各 Shader 职责见 [战斗背景 Shader](../../assets/shaders/battle/README.md)。
- **2.5D 参考预览**：顶部「2.5D 场景预览」独立打开 [武士空岛参考场景](../../assets/backgrounds/metadata/samurai_island/README.md)（静态构图参考，不改变草稿或正式战斗投影）。

## 地图 JSON 格式（`point-circle-battle-v1`）

在地图文档 `map` 中附加可选 `visual` 对象（旧地图可原样加载；底层战斗核心保留元数据但不读取它）：

```json
{
  "version": 1,
  "theme": "shrine",
  "seed": 20261101,
  "perimeter": true,
  "edge_style": "floating",
  "effects": {
    "enabled": true, "motion": true, "profile": "morning",
    "strength": 0.85, "wind": 0.55, "fog": 0.22
  },
  "cells": { "2,3": {"material": "slate", "variant": 1, "locked": true} },
  "rim_overrides": {"north:3": "maple"},
  "bridges": [
    {"cell": [4,3], "direction": "horizontal", "style": "stone", "span": 1}
  ]
}
```

坐标从 0 开始；桥覆盖格在 `terrain` 中须为 `.`，桥下水域由桥元数据或 `map.crossings` 推导恢复显示，渲染器不修改通行性与碰撞。

## 架构与素材构建

| 模块 / 路径 | 职责 |
| --- | --- |
| `scripts/battle_art/board_art_config.gd`、`board_art_library.gd` | 外观配置、严格校验、主题目录与桥/裁剪规则 |
| `scripts/battle_art/board_art_layout.gd`、`board_art_island.gd`、`board_art_rivers.gd`、`board_art_scatter.gd`、`marsh_ferry.gd` | 正方形布局、精确水域与流向、空岛拓扑、地表散点与苇沼渡口规划 |
| `scripts/battle_art/board_art_renderer.gd`、`board_art_effects.gd`、`board_art_life.gd` | 编辑器、测试台与正式战斗共用的只读分层绘制、光照遮罩、灯光与粒子管理 |
| `tools/battle_lab/ui/map_theme_editor.gd`、`map_art_editor.gd` | 正式关卡外观编辑器与测试台逻辑地图编辑器界面 |
| `assets/backgrounds/{frames,atlases,metadata}/shrine_board/`、`tools/backgrounds/build_shrine_board.py` | 基础神社棋盘素材、色表与统一构建入口（调用 `floating_island` / `temple_material` / `washi_material` / `ishi_bridge` / `precinct` 子导出器）；固定画幅参考场景见 [shrine_board/README.md](../../assets/backgrounds/metadata/shrine_board/README.md) |

## 验证

```sh
python3 tools/check_asset_layout.py
uv run --with pillow python tools/backgrounds/build_shrine_board.py --check
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/battle_art/test_board_art.gd
Godot --headless --path . --script tests/battle_art/test_board_effects.gd
Godot --headless --path . --script tests/battle_art/test_board_island.gd
Godot --headless --path . --script tests/battle_art/test_map_themes.gd
Godot --path . --script tools/backgrounds/capture_adaptive_boards.gd
Godot --path . --script tools/backgrounds/capture_board_shaders.gd
```

原生截图与动图均输出至 `.local/artifacts/`，基础棋盘详细验收记录见 [shrine_board/VALIDATION.md](../../assets/backgrounds/metadata/shrine_board/VALIDATION.md)。
