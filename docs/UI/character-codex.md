# 角色图鉴 · 旅团异闻录

入口：远征地图右上角「角色图鉴」。按可翻阅的角色图录组织内容：左侧卷目、中间角色展示、右侧本传。采用暖纸色、墨色文字、淡墨鸟居和日轮；卡片反馈与纸面光影沿用当前共用组件。

![角色图鉴历史预览](character-codex-preview.png)

上图为早期布局快照，当前主题与卡片效果见 [界面文档](README.md)。

## 内容与交互

- 人类、魔物、灵宠三卷，当前共 128 个本体角色：50 / 50 / 28；数量以正式图录为准。
- 搜索中文名、英文名或系谱；系谱筛选随当前卷切换。
- 同类别卡片共用像素比例和脚底基线；附属特效收在角色动作菜单里。
- 中间大图支持动作选择、重播、暂停和倍速；显示角色定位。
- 左右翻页按钮在筛选结果内循环，并将左侧列表滚到对应条目。
- 右侧提供本传、归属、系谱、定位、拿手招式、交战心得及旅人手记。
- 「演示招式」直接播放该角色已存在的代表动画。只有日常动作的灵宠显示「查看动作」，仅有待机的条目禁用招式演示。
- 窄窗口保留角色与播放控制，长篇资料可独立滚动。无搜索结果时隐藏旧条目，关闭图鉴后暂停动画。
- 图鉴与其他管理页面共享 `assets/ui/game_theme.tres`；页面切换不替换窗口主题。

## 数据与资源

角色正式名、一级阵营和二级类别以 `docs/animation/sprite/sprite_list.xlsx` 为唯一来源。修改表格后执行 `python3 tools/sprite_cleanup/sync_character_names.py`，生成 `scripts/models/character_names.gd`；`--check` 校验名称同步和完整图录覆盖。居所、图鉴与玩法模板共用此表；存档的随机人名保留为昵称，不覆盖正式名。

`data/character_almanac.json` 保存按完整 ID 区分的展示文案：`summary`、`role`、`skill_name`、`skill`、`advice`、`story`，可选 `action` 指定代表动作。定位、招式和故事属于图鉴设定文案，不写入战斗模型，也不从图像推断生命、伤害、价格或概率。已有战斗系统可继续通过 `set_enemy_details` 提供真实属性。

完整图鉴运行时读取 `assets/animations/characters/gallery_catalog.json`，角色 PNG 位于 `assets/sprites/`，动画定义与独立场景位于 `assets/animations/characters/`。显示时按 `pixel_density` 保持体型比例。当前资源统计与颜色来源见 [美术资料](../animation/README.md)，具体动作、FPS 和循环以图录及 SpriteFrames 为准。

新增资源先遵循 [素材整理规范](../ASSET_ORGANIZATION.md) 和 [角色处理工具](../../tools/sprite_cleanup/README.md) 中的发布流程。当前 HD 正式素材保留滤镜前原色，不应为了更新图鉴批量执行旧调色流程。发布后更新展示文案、重新导入并运行图录与界面检查。

## 在编辑器中修改

- `scenes/ui/components/enemy_gallery.tscn`：三栏布局及右侧资料的固定节点。
- `scripts/views/enemy_gallery.gd`：筛选、翻页、文案绑定及播放交互。
- `scripts/views/codex_stage.gd`：固定纸纤维、日轮与既有鸟居素材的淡墨绘制，不依赖生图。
- `assets/ui/codex/`：保留共用纸面、舞台样式和历史主题；当前全局主题为 `assets/ui/game_theme.tres`，字体遵循 [字体规范](typography.md)。
- `tools/ui/build_codex_theme.gd`：重建保留的图鉴资源；不替代当前全局主题。

专项测试遍历所有角色、动作与文案，检查像素比例、播放、搜索、代表招式、短窗口可达性。界面冒烟测试额外检查翻页、滚动阅读、原生鼠标交互及页面间共享主题。

## 与武者名录共用

图鉴与名录继承同一个 `CharacterBrowser`，组合相同的索引、角色播放器和资料面板子场景。图鉴仅添加分类和本传内容；名录添加拖放上阵栏、养成属性与招募/升级/兵装强化。图鉴保留播放控件，旅团改用动画区右键菜单，并使用覆盖所有本体动作的共同比例尺；页面特化行为见 [旅团整备](roster-preparation.md)。编辑路径与扩展点见 [场景编辑规范](scene-editing.md#武者名录与图鉴的共用组件)。
