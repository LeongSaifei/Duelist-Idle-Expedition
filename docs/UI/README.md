<!-- doc-meta: kind=index status=active -->
# 界面设计与维护

[文档首页](../README.md) · [场景导航](../../scenes/README.md)

当前正式界面遵循 [设计理念与视觉规范](design-principles.md)，采用无顶栏 `1120 × 700` 固定画布、Crimson Pro / IBM Plex Sans + 方正筑紫明朝 / 霞鹜文楷 双轨混排字体、暖米和纸与木构材质光影、零外描边层级及全站近邻像素图标。历史截图可能与当前版本不同。设计总纲规定全局规则，默认主题提供控件外观，各界面的样式、文案和同屏验收规则见对应专题。

## 当前指南

| 文档 | 内容 |
| --- | --- |
| [设计理念与排版规范](design-principles.md) | 全站统一视觉哲学、画布共轴对齐、文字基线与字号下限、深浅对比度、像素图标、50 人大数据量交互、Tooltip 白名单与验收门禁 |
| [本阵设计与接口](camp-headquarters.md) | 活态庭院、五厅拟物室内（库房/主殿/招贤/茶亭/商铺）、器物按钮谱系、交互契约与模块接口 |
| [锻造坊](forge-workshop.md) | 全景工坊 ⇄ 四座近景器物互动台面、50 枚刀铭刃架与 50 人兵阁悬札名牌墙、双折百炼秘传器谱、1:1 像素图标与文案单源规范 |
| [行囊排版与设计规范](bag-immersion.md) | 俯视旅人案几 1120×700 网格预算、三大微缩实景舞台（床之间壁龛 / 织锦角带丝绦 / 案头静物）、字号与光影红线、统一接口契约 |
| [商铺设计、排版与接口规范](shop-immersion-spec.md) | 商铺特写案台双轨字族排版、16 张 2× 像素材质谱系、纯加法 GPU 烛火光影、弹簧微物理与模块统一接口契约 |
| [场景编辑](scene-editing.md) | 场景入口、固定与动态节点、布局适配、替换素材 |
| [居所设计、排版与接口规范](roster-preparation.md) | 1120×700 多楼层町家大厅、6 席真比例站位、396px 胡桃木和纸卷宗、排版与 7 档图标表面规范、昼夜活态、16 组拟音与统一接口契约 |
| [远征整备](expedition-preparation.md) | 行军绘卷、50 关长路线、关卡简报、编队与资源加载 |
| [远征与战斗界面规范](expedition-battle-ui.md) | 拟物器物谱系（14 件 1× 器物）、无边框柔雾顶栏、深胡桃木漆案、光学居中排版、静默退隐与模块接口 |
| [远征 50 关美术库](expedition-art-catalog.md) | 10 组路线地貌、50 张独立地标与预览入口 |
| [设置页面](settings.md) | 像素书斋手记设计规范、朱砂焦点预算、五卷架构、公共接口与偏好持久化契约 |
| [历书设计与接口](almanac.md) | 双开线装历书、浅色桧木拟物按钮、四级节庆标记、月历⇄七日预报、24h 曲线悬停读数与契约接口 |
| [天象告知窗与观天排版规范](weather-showcase.md) | 独立居中浮世绘天象告知窗（零抢焦不遮营地）、和纸光影与字号排版 token、图标尺寸阶梯、节能生命周期与统一气候接口 |
| [营地天气与四季](../gameplay/CAMP_WEATHER.md) | 营地日历、月历窗口、17 种天气、24 节气、风与气温、地表积水冰雪及历书预览 |
| [功绩阁](achievements.md) | 暖杉木绘马挂架、五态桧木绘马牌、62 枚像素徽章管线、键盘导航与微音效（规则见 [成就系统](../gameplay/ACHIEVEMENTS.md)） |
| [图鉴设计与接口](codex-system-design.md) | 对开和装《图鉴》六卷（魔物/人物/邻里/器物 108 件/地志/岁时 53 条）、实景像素栖境、书房微物理音效与完整接口契约 |
| [默认主题与共享样式](samurai-theme.md) | 基础控件默认外观、共享函数与材质参考 |
| [字体规范](typography.md) | Crimson Pro / IBM Plex Sans 数字拉丁双轨 + 方正筑紫明朝 / 霞鹜文楷 回退、等宽字号与渲染 |
| [资源图标](resource-icons.md) | 图标清晰度、全部材料、费用与奖励的统一显示 |
| [动效规范](motion.md) | 操作反馈、减少动态效果、帧率和验证 |

## 视图模块与着色器分布（自动生成）

<!-- GENERATED:BEGIN:ui_module_map -->
> 以下界面模块分布由 `python3 tools/sync_docs_generated.py` 直接扫描 `scripts/views/`、`scenes/ui/pages/` 与 `assets/` 生成。

| 视图目录 | 职责域 | 脚本数 | 关联着色器 |
| --- | --- | --- | --- |
| `scripts/views/camp/` | 营地、本阵、历书、邻里与天气 | **6** 份脚本 | **14** 份 |
| `scripts/views/codex/` | 图鉴与功绩阁 | **24** 份脚本 | **2** 份 |
| `scripts/views/expedition/` | 远征地图、双队整备、战场与演武沙盘 | **4** 份脚本 | **7** 份 |
| `scripts/views/forge/` | 锻造坊与近景工位 | **10** 份脚本 | **2** 份 |
| `scripts/views/residence/` | 居所大厅与角色名册 | **7** 份脚本 | **3** 份 |
| `scripts/views/settings/` | settings | **5** 份脚本 | **1** 份 |
| `scripts/views/shared/` | 界面组合根、设置、窗口、主题与音频 | **0** 份脚本 | **7** 份 |
| `scripts/views/shop_bag/` | 行囊案几与商铺特写 | **11** 份脚本 | **3** 份 |

现行页面场景（`scenes/ui/pages/`，共 **10** 份）：`almanac_page.tscn`、`bag_page.tscn`、`camp_page.tscn`、`expedition_page.tscn`、`forge_page.tscn`、`pvp_page.tscn`、`residence_page.tscn`、`roster_page.tscn`、`settings_page.tscn`、`shop_page.tscn`。
<!-- GENERATED:END:ui_module_map -->

## 按效果定位实现

| 内容 | 入口 |
| --- | --- |
| 全局主题与样式 | `assets/ui/game_theme.tres`、`assets/ui/controls/`、`scripts/views/shared/widgets/ui_theme.gd`、`scripts/views/shared/rendering/samurai_style_box.gd` |
| 公共纸面与昼夜穿透材质 | `scripts/views/shared/rendering/ui_surface_effects.gd`、`assets/ui/materials/paper_surface.gdshader` |
| 卡片颗粒、光照与柔和投影 | `scripts/views/shared/characters/character_card.gd`、`assets/ui/materials/floating_card_*.gdshader` |
| 居所多楼层室内大厅、契约与 2.5D 光影 | `scripts/contracts/residence_contract.gd`、`scripts/views/residence/residence_hall_stage.gd`、`residence_interior_art.gd`、`weapon_forge_art.gd`、`assets/residence/shaders/{residence_interior,residence_actor_lit,residence_actor_shadow}.gdshader` |
| 锻造坊室内舞台、契约与四座近景器物台面 | `scripts/contracts/forge_contract.gd`、`scripts/models/workshop/forge_workshop.gd`、`scripts/views/forge/forge_{page,workshop_stage,interior_art,craft_buttons,closeup_base,anvil_table,closeup_tables,scroll_blueprint,roster_wall}.gd`、`assets/forge/shaders/forge_{interior,closeup}.gdshader`、`scenes/ui/pages/forge_page.tscn` |
| 行囊、商铺与 54 枚像素物品图集 | `scripts/models/workshop/bag_shop.gd`、`scripts/views/shared/icons/item_icons.gd`、`scripts/views/shop_bag/bag_{page,desk_chrome,scene_dioramas}.gd`、`assets/bag/shaders/bag_desk.gdshader`、`scripts/views/shop_bag/shop_{page,stage,interior_art,closeup_stage,closeup_draw}.gd`、`assets/shop/shaders/shop_{interior,closeup}.gdshader`、`assets/shop/closeup/`、`scenes/ui/pages/{bag,shop}_page.tscn` |
| 本阵庭院、专属器物按钮与五厅室内 | `scripts/views/camp/camp_management.gd`、`camp_management_input.gd`、`camp_room_transitions.gd`、`camp_craft_buttons.gd`、`camp_estate_backdrop.gd`、`camp_overview_art.gd`、`camp_main_hall_stage.gd`、`camp_storehouse_stage.gd`、`recruit_teahouse_stage.gd`、`camp_recruit_dossier.gd`、`camp_npc_panel.gd`、`camp_neighbor_dossier.gd`、`assets/camp/shaders/{camp_backdrop,camp_overview}.gdshader`、`assets/camp/main_hall/main_hall_interior.gdshader`、`assets/camp/storehouse/storehouse_interior.gdshader`、`assets/camp/teahouse/{recruit_teahouse,teahouse_actor_light}.gdshader` |
| 角色展示台、远山与水岸 | `scripts/views/codex/codex_stage.gd`、`assets/ui/materials/portrait_stage_light.gdshader` |
| 独立历书、天象告知窗与案台设置 | `scripts/contracts/almanac_contract.gd`、`scripts/views/camp/almanac_*.gd`、`scripts/views/shared/widgets/seasonal_slip_toast.gd`、`settings_desk_art.gd`、`settings_folio_art.gd`、`assets/almanac/shaders/almanac_book.gdshader`、`assets/settings/shaders/settings_desk.gdshader` |
| 功绩阁绘马挂架与五态绘马牌 | `scripts/contracts/achievement_contract.gd`、`scripts/views/codex/achievement_{page,card,badge}.gd`、`assets/icons/achievements/`、`assets/icons/achievements/categories/` |
| 营地建筑、桌面小人与悬浮反馈 | `scripts/views/camp/dock/camp_facility.gd`、`scripts/views/camp/dock/camp_dock.gd`、`scripts/views/camp/courtyard/camp_villagers.gd`、`assets/camp/shaders/camp_building.gdshader` |
| 营地景物、四季天气与动态 | `scripts/models/camp/camp_calendar_model.gd`、`scripts/views/camp/dock/camp_scenery.gd`、`camp_calendar.gd`、`camp_weather_transition.gd`、`camp_falling_leaves.gd`、`camp_thunder.gd`、`camp_ambient_audio.gd`、`camp_texture_motion.gd`、`assets/camp/shaders/camp_*.gdshader` |
| 远征舆图与战斗拟物器物层 | `scripts/views/expedition/expedition_{artifacts,artifact_btn,battle_layer,battle_hud,hud_widgets,deploy_bench_card,report_presenter}.gd` |
| 案头演武对阵沙盘（PvP） | `scripts/views/expedition/pvp_page.gd`、`scenes/ui/pages/pvp_page.tscn` |
| 图鉴对开博物帖、栖境与契约 | `scripts/contracts/codex_contract.gd`、`scripts/models/codex/codex.gd`、`scripts/views/codex/codex_{page,page_canvas,book_chrome,desk_art,icons,margin_slip,interactive_layer,items_spread,regions_spread,almanac_spread,card,habitat}.gd`、`assets/codex/shaders/{codex_book,codex_figure_depth}.gdshader` |
| 手抄和纸弹窗与离线「归营围炉」明信片 | `scripts/views/shared/widgets/confirmation_dialog.gd`、`scripts/views/camp/halls/offline_receipt.gd`、`scripts/views/camp/halls/offline_camp_vignette.gd` |
| 公共按钮反馈、微音效与减少动态 | `scripts/views/shared/rendering/ui_motion.gd`、`scripts/views/shared/widgets/ui_button_feedback.gd`、`scripts/views/shared/audio/ui_audio.gd` |

原生窗口预览和回归命令见 [检查与验收](../development/testing.md)。界面图片、动画和 Shader 的放置规则见 [素材规范](../ASSET_ORGANIZATION.md)。

## 营地光照与气候图集

营地建筑、树叶、草地与道路通过 `assets/camp/shaders/camp_lighting.gdshaderinc` 共用 2D 光照场（基于 1280×160 设计画布，默认 `lighting_strength = 0.8`），与 20 分钟昼夜循环及 17 种四季天气联动（完整气候与历书规则见 [营地天气与四季](../gameplay/CAMP_WEATHER.md)）：

- 建筑窗光使用对应建筑的光照遮罩。石井按建筑几何同步生成屋面遮罩，雨雪使用营地共用天气算法。
- **减少动态效果**：静止云层、树叶、粒子、溅水与滴水，保留湿地、积雪与缓慢昼夜过渡。

隔离对照与录屏（不读写玩家存档，输出至 `.local/artifacts/camp-lighting/` 与 `camp-polish/frames/`）：

```sh
Godot --path . --script tools/ui/previews/preview_camp_effects.gd -- --smoke-test --lighting-compare --record
```

## 历史方案与阶段记录

- [早期暗色管理界面](../../archive/docs/ui/dark-art-direction.md)（已归档）：保留为早期设计演变记录，不能用于判断当前配色、选中样式和上下阵流程。
- [UI 与美术复查修正（2026-11-08～11-11）](../../archive/docs/ui/ui-refinement-20261108.md)（已归档）：保留为阶段复查与验收记录；当前视觉与布局以 [设计理念与视觉规范](design-principles.md) 和各专题指南为准。

历史预览图已统一归档至 `archive/ui/legacy_doc_previews_20261127/`；运行界面与源码决定当前效果。
