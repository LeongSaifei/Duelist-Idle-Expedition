# 界面设计与维护

[文档首页](../README.md) · [场景导航](../../scenes/README.md)

当前正式界面遵循 [设计理念与视觉规范](design-principles.md)，采用无顶栏 `1120 × 700` 固定画布、Crimson Pro / IBM Plex Sans + Noto Serif/Sans SC 双轨混排字体、暖米和纸与木构材质光影、零外描边层级及全站近邻像素图标。历史截图可能与当前版本不同。

## 当前指南

| 文档 | 内容 |
| --- | --- |
| [设计理念与视觉规范](design-principles.md) | 无边框材质光影、无顶栏窗口、底层 Design System、五级按钮与全像素图标规范 |
| [本阵庭院](camp-headquarters.md) | 全屏活态庭院、土蔵库房、等比来访者与右侧按需悬浮抽屉 |
| [场景编辑](scene-editing.md) | 场景入口、固定与动态节点、布局适配、替换素材 |
| [旅团整备](roster-preparation.md) | 三栏布局、插画卡片、拖放编队与动画比例 |
| [远征整备](expedition-preparation.md) | 行军绘卷、50 关长路线、关卡简报、编队与资源加载 |
| [远征 50 关美术库](expedition-art-catalog.md) | 10 组路线地貌、50 张独立地标与预览入口 |
| [设置页面](settings.md) | 分区导航、营地历书、窗口偏好、旅团档案与开发工具 |
| [营地天气与四季](../gameplay/CAMP_WEATHER.md) | 营地日历、月历窗口、17 种天气、24 节气、风与气温、地表积水冰雪及历书预览 |
| [成就册](../gameplay/ACHIEVEMENTS.md) | 神社绘马挂架、40 条成就与 40 枚像素徽章、阶段筛选、手动领奖与秘闻遮蔽 |
| [异闻图鉴](codex-system-design.md) | 顶栏入口、纯像素博物书案、系谱像素栖境标本墙、右侧「博物详录」抽屉与跨界面联动 |
| [角色图鉴](character-codex.md) | 图录数据、名称表、展示文案与共用组件维护说明 |
| [统一主题](samurai-theme.md) | 全局 Theme、公共样式、边框与纸面 |
| [字体规范](typography.md) | Crimson Pro / IBM Plex Sans 数字拉丁双轨 + Noto Serif/Sans SC 回退、等宽字号与渲染 |
| [资源图标](resource-icons.md) | 图标清晰度、全部材料、费用与奖励的统一显示 |
| [动效规范](motion.md) | 操作反馈、减少动态效果、帧率和验证 |

## 按效果定位实现

| 内容 | 入口 |
| --- | --- |
| 全局主题与样式 | `assets/ui/game_theme.tres`、`assets/ui/samurai/`、`scripts/views/ui_theme.gd`、`scripts/views/samurai_style_box.gd` |
| 公共纸面与昼夜穿透材质 | `scripts/views/ui_surface_effects.gd`、`assets/ui/shaders/paper_surface.gdshader` |
| 卡片颗粒、光照与柔和投影 | `scripts/views/character_card.gd`、`assets/ui/shaders/floating_card_*.gdshader` |
| 居所多楼层室内大厅与兵装图集 | `scripts/views/residence_hall_stage.gd`、`residence_interior_art.gd`、`weapon_forge_art.gd`、`assets/ui/shaders/residence_interior.gdshader` |
| 本阵庭院、专属器物按钮与库房/茶寮室内 | `scripts/views/camp_management.gd`、`camp_craft_buttons.gd`、`camp_estate_backdrop.gd`、`camp_storehouse_stage.gd`、`recruit_teahouse_stage.gd`、`assets/ui/shaders/{storehouse_interior,recruit_teahouse}.gdshader` |
| 角色展示台、远山与水岸 | `scripts/views/codex_stage.gd`、`assets/ui/shaders/portrait_stage_light.gdshader` |
| 独立营地历书与案台设置 | `scripts/views/almanac_*.gd`、`settings_desk_art.gd`、`settings_folio_art.gd`、`assets/ui/shaders/{almanac_book,settings_desk}.gdshader` |
| 营地建筑、桌面小人与悬浮反馈 | `scripts/views/camp_facility.gd`、`scripts/views/camp_dock.gd`、`scripts/views/camp_villagers.gd`、`assets/ui/shaders/camp_building.gdshader` |
| 营地景物、四季天气与动态 | `scripts/views/camp_scenery.gd`、`camp_calendar.gd`、`camp_weather_transition.gd`、`camp_falling_leaves.gd`、`camp_thunder.gd`、`camp_ambient_audio.gd`、`camp_texture_motion.gd`、`assets/ui/shaders/camp_*.gdshader` |
| 案头演武对阵沙盘（PvP） | `scripts/views/pvp_page.gd`、`scenes/ui/pages/pvp_page.tscn` |
| 异闻图鉴博物书案、栖境与详录抽屉 | `scripts/models/codex.gd`、`scripts/views/codex_page.gd`、`scripts/views/codex_card.gd`、`scripts/views/codex_habitat.gd` |
| 手抄和纸弹窗与离线「归营围炉」明信片 | `scripts/views/confirmation_dialog.gd`、`scripts/views/offline_receipt.gd`、`scripts/views/offline_camp_vignette.gd` |
| 公共按钮反馈、微音效与减少动态 | `scripts/views/ui_motion.gd`、`scripts/views/ui_button_feedback.gd`、`scripts/views/ui_audio.gd` |

原生窗口预览和回归命令见 [检查与验收](../development/testing.md)。界面图片、动画和 Shader 的放置规则见 [素材规范](../ASSET_ORGANIZATION.md)。

## 营地光照与气候图集

营地建筑、树叶、草地与道路通过 `assets/ui/shaders/camp_lighting.gdshaderinc` 共用 2D 光照场（基于 1280×160 设计画布，默认 `lighting_strength = 0.8`），与 20 分钟昼夜循环及 17 种四季天气联动（完整气候与历书规则见 [营地天气与四季](../gameplay/CAMP_WEATHER.md)）：

- **窗光与投光**：窗格、灯笼和室内开口登记在 `assets/backgrounds/metadata/camp_lighting/windows.json`（前 39 格对应 Lv.1–39 本阵，营地条与管理页共用），修改后运行 `python3 tools/backgrounds/build_camp_window_atlas.py`。
- **屋面雨雪与滴水**：屋面区域登记在 `assets/backgrounds/metadata/camp_lighting/roofs.json`，修改后运行 `python3 tools/backgrounds/build_camp_roof_atlas.py`。
- **减少动态效果**：静止云层、树叶、粒子、溅水与滴水，保留湿地、积雪与缓慢昼夜过渡。

隔离对照与录屏（不读写玩家存档，输出至 `.local/artifacts/camp-lighting/` 与 `camp-polish/frames/`）：

```sh
Godot --path . --script tools/ui/preview_camp_effects.gd -- --smoke-test --lighting-compare --record
```

## 历史方案与阶段记录

- [早期暗色管理界面](../../archive/docs/ui/dark-art-direction.md)（已归档）：保留为早期设计演变记录，不能用于判断当前配色、选中样式和上下阵流程。
- [UI 与美术复查修正（2026-11-08～11-11）](../../archive/docs/ui/ui-refinement-20261108.md)（已归档）：保留为阶段复查与验收记录；当前视觉与布局以 [设计理念与视觉规范](design-principles.md) 和各专题指南为准。

历史预览图已统一归档至 `archive/ui/legacy_doc_previews_20261127/`；运行界面与源码决定当前效果。
