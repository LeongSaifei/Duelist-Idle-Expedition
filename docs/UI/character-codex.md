# 角色图鉴 · 旅团异闻录

入口：远征地图右上角「角色图鉴」。按可翻阅的角色图录组织内容：左侧卷目、中间角色展示、右侧本传。暖纸色、朱砂色选中态、淡墨鸟居和日轮替换原来的深色面板。

![角色图鉴预览](character-codex-preview.png)

## 内容与交互

- 人类、妖异、灵宠三卷，共 96 个角色：33 / 35 / 28。
- 搜索中文名、英文名或系谱；系谱筛选随当前卷切换。
- 同类别卡片共用像素比例和脚底基线；附属特效收在角色动作菜单里。
- 中间大图支持动作选择、重播、暂停和倍速；显示角色定位。
- 左右翻页按钮在筛选结果内循环，并将左侧列表滚到对应条目。
- 右侧提供本传、归属、系谱、定位、拿手招式、交战心得及旅人手记。
- 「演示招式」直接播放该角色已存在的代表动画。只有日常动作的灵宠显示「查看动作」，仅有待机的条目禁用招式演示。
- 窄窗口保留角色与播放控制，长篇资料可独立滚动。无搜索结果时隐藏旧条目，关闭图鉴后暂停动画。
- 图鉴的纸面主题作用于当前管理窗口；返回地图或切换其他管理页时恢复原有主题。

## 数据与资源

`data/character_almanac.json` 是 96 个角色按完整 ID 区分的展示文案：`summary`、`role`、`skill_name`、`skill`、`advice`、`story`，可选 `action` 指定代表动作。定位、招式和故事属于图鉴设定文案，不写入战斗模型，也不从图像推断生命、伤害、价格或概率。已有战斗系统可继续通过 `set_enemy_details` 提供真实属性。

完整图鉴运行时使用 `assets/animations/characters/gallery_catalog.json`；所有当前贴图统一位于 `assets/sprites/`，动画与独立场景统一位于 `assets/animations/characters/`。早期多帧图集保持原样，后期独立帧使用二倍精度和统一调色锐化，显示时按 pixel_density 保持体型比例。旧原图和 V1/V2/V3 已归档到 `archive/character_assets_20261026/`，不导入或打包。当前共 96 个角色、55 套附属特效、682 个动作。

新增资源后依次运行：

```sh
Godot --headless --path . --script tools/sprite_cleanup/generate_gallery_catalog.gd
./tools/sprite_cleanup/cleanup_sprites.sh --all
# 使用带 Pillow/numpy 的 Python
python3 tools/sprite_cleanup/promote.py
./tools/sprite_cleanup/cleanup_sprites.sh --hd --rebuild
./tools/sprite_cleanup/cleanup_sprites.sh --tone --rebuild
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/sprites/test_gallery.gd
```

## 在编辑器中修改

- `scenes/ui/components/enemy_gallery.tscn`：三栏布局及右侧资料的固定节点。
- `scripts/views/enemy_gallery.gd`：筛选、翻页、文案绑定及播放交互。
- `scripts/views/codex_stage.gd`：固定纸纤维、日轮与既有鸟居素材的淡墨绘制，不依赖生图。
- `assets/ui/codex/`：独立主题、纸面与边框资源，继续使用项目的六种方正像素字体语义。
- `tools/ui/build_codex_theme.gd`：重建图鉴主题；不修改全局游戏主题。

专项测试遍历所有角色、动作与文案，检查像素比例、播放、搜索、代表招式、短窗口可达性。界面冒烟测试额外检查翻页、滚动阅读、原生鼠标交互及退出图鉴后的主题恢复。

## 与武者名录共用

图鉴与名录继承同一个 `CharacterBrowser`，组合相同的索引、角色播放器和资料面板子场景。图鉴仅添加分类和本传内容；名录添加出阵快捷选择、养成属性、招募/升级/兵装强化及上阵按钮。暂停、倍速、重播、翻页、像素比例和小窗口适配由共用组件负责。编辑路径与扩展点见 [场景编辑规范](scene-editing.md#武者名录与图鉴的共用组件)。
