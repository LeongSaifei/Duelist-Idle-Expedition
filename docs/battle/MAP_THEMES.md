# 关卡美术与主题

## 打开与保存

在 Godot 打开 `scenes/dev/battle/map_art_editor.tscn`，按 **F6**。工作区使用系统字体，不读取玩家存档。左侧选择正式远征关卡或 PvE 样例，也可以载入其他地图 JSON；右侧滚轮缩放、中键拖动，“适应窗口”复位。

定位：**地图源文件决定地图；美术编辑器为这张地图配置外观**。地图尺寸、地形、河流、部署位置、固定位置和桥梁通行状态均只读。工作区没有新建地图、调整尺寸、河流或部署画笔。原测试台保留独立逻辑编辑能力，不能把两种工具混用。

1. 选择关卡或载入源地图，确认显示的长宽规格。
2. 选择主题方案，再按需独立调整季节、清晨/白昼/黄昏/月夜、背景、地面、外围景组及飘落物。
3. 用局部美术笔刷固定材质、装饰或外围物件；右键恢复自动外观。自动方案优先保留手绘覆盖。撤销/重做仅作用于当前地图草稿。
4. **保存到此关卡**写入 `data/map_art/assignments.json` 的关卡 ID 条目。游戏重新进入关卡时加载配置；地图源文件和玩家存档不变。
5. **导出外观**只输出 `{version, level_id, visual}`，便于分享/版本控制；通过“载入地图文件”也可导入同关卡的外观文件。不同关卡的外观导入会被拒绝。切换关卡若有未保存修改会提示确认。

源地图支持战斗测试台 JSON、`data/pve/levels/` 的 PvE 关卡 JSON，以及符合内核格式（含 `id`、`name`、`width`、`height`、`deployment`）的地图对象。尺寸范围由源格式决定：现有 PvE 格式为每边 1–32 格，内核地图可载入更宽的规格，已验证 48×10；美术工作区不套用旧逻辑编辑器的 32 格裁剪上限。所有格子保持正方形，不会为适配主题静默裁剪、补格或改变源规则。导入非法文件保留当前草稿。

## 已有方案

| 主题 | 季节/光照 | 地面和外围 |
| --- | --- | --- |
| 春樱庭院 | 春 / 清晨 | 木与砂庭、樱树、门庭、落樱 |
| 夏山竹影 | 夏 / 白昼 | 青灰石与苔石、竹丛、山林 |
| 秋枫演武 | 秋 / 黄昏 | 杉木演武台、枫树、阵幕关卡 |
| 冬雪禅院 | 冬 / 白昼 | 板岩、雪松、手水钵、轻雪 |
| 月下神社 | 夏 / 月夜 | 板岩门庭、冷月光、暖灯、萤火 |
| 雾谷静庭 | 春 / 清晨 | 疏景留白、砂庭、较浓薄雾 |
| 神社石庭、苔庭遗迹 | 兼容旧地图 | 保留旧主题 ID |
| 苇沼栈庭 | 夏 / 清晨 | 苔痕旧栈、水榭、古柳与细雨 |
| 幽菌石窟 | 夏 / 清晨 | 岩窟石地、矿道木舍、菌架与孢子 |
| 苍晶回廊 | 夏 / 月夜 | 青灰石台、苍晶石门、晶簇与微光 |
| 霜林哨庭 | 冬 / 清晨 | 苔石、霜林哨舍、寒松与轻雪 |
| 雪岭关台 | 冬 / 白昼 | 板岩、雪关石门、寒岭石龛与轻雪 |
| 玄岩营垒 | 秋 / 黄昏 | 玄岩裂台、石祠、岩柱与轻灰 |
| 灰烬古垒 | 秋 / 清晨 | 残院旧石、古垒残楼、枯柏与轻灰 |
| 溪谷残院 | 夏 / 清晨 | 残院旧石、溪畔残亭与苔痕残拱 |

当前共16套主题，新增8套继续采用浮岛棋盘、斜俯视外围物件、和纸远景与原有8个渲染层。新增24张独立原图及完整提示词见[战斗场景扩充素材](../../assets/backgrounds/authoring/source/map_themes/expansion/README.md)。真实战斗预览`scenes/dev/battle/combat_preview.tscn`的顶部选择器可切换全部主题；不读取玩家存档。

以上是可编辑的组合方案。季节与昼夜互相独立：可以使用春季月夜或冬季黄昏。远景提供富士和纸、樱山薄雾、青山远岫、秋岭古寺、雪岭寒松；外围使用门庭、山林、禅庭、阵幕关卡和疏景等少量完整景组，不按边长随机堆满物件。手绘外围可以选樱树、竹丛、雪松、手水钵以及原有物件。

冬季水面仍是原河流，不产生结冰通路。落樱、枫叶、雪和萤火均为表现；灯光、风动、水波与云雾共用可冻结的表现时钟，关闭动态时冻结。角色、血条、HUD 不使用环境夜色材质，保证可读性。

## 数据与扩展

- `data/map_art/themes.json`：主题组合和中文选项名；没有地图尺寸或通行数据。
- `data/map_art/assignments.json`：以稳定关卡 ID 为键的美术配置。相同 `map.id` 的不同远征关卡也可以有不同主题。
- `data/map_art/scene_expansion.json`：新增8组场景的物件与气氛说明，外围编排仍按原地图尺寸适配。
- `scripts/battle_art/board_art_config.gd`：`map.visual` 的默认值、合并、严格校验。旧配置未写新字段时按对应主题回退。
- `scripts/battle_art/board_art_library.gd`：关卡外观读取与独立保存。远征 `map_of`、PvE `map_for` 与测试台文档载入共同使用。
- `tools/battle_lab/ui/map_theme_editor.gd`：主要美术工作区；保存前还核对整张源地图（除 `visual` 外）未改变。

新关卡加入现有关卡目录后会自动出现在选择器中，配置按 ID 保存，不按当前五个节点或某张地图的长宽硬编码。外部地图也可以载入并按其 ID 保存。新增美术主题需要补充配方、有效 ID 枚举与对应素材；已有背景、季节、昼夜和景组可直接组合。

## 原创素材与重建

本轮内置 image_gen 原创源图与完整提示词在 `assets/backgrounds/authoring/source/map_themes/`，包含四张远景、四个透明组件和两张石材母版。运行图片在 `frames/map_themes/`，板岩/苔石图集在 `atlases/map_themes/`，清单与 SHA-256 在 `metadata/map_themes/manifest.json`。编译使用 Pillow，不修改源图或旧资源身份：

```sh
python3 tools/backgrounds/build_map_themes.py
python3 tools/backgrounds/build_map_themes.py --check
python3 tools/backgrounds/build_battle_scenes.py
python3 tools/backgrounds/build_battle_scenes.py --check
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/battle_art/test_map_themes.gd
Godot --headless --path . --script tests/battle_art/test_board_art.gd
Godot --headless --path . --script tests/battle_art/test_board_effects.gd
Godot --path . --script tools/backgrounds/capture_map_themes.gd
Godot --path . --script tools/backgrounds/smoke_map_themes.gd
Godot --path . --script tools/backgrounds/capture_battle_scene_expansion.gd
```

原生检查输出在 `.local/artifacts/map-themes-20261109/`。专项测试覆盖主题在不同固定尺寸地图上的渲染、禁止几何修改、单关卡保存、外观文件往返、错关卡拒绝、源地图不变和战斗结果不变。
