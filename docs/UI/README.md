<!-- doc-meta: kind=index status=active -->
# 界面设计与维护

[文档首页](../README.md) · [场景导航](../../scenes/README.md)

## 当前指南

| 要查什么 | 文档 |
| --- | --- |
| 画布、主题、字体、图标和动效 | [设计与排版](design-principles.md) · [共享主题](samurai-theme.md) · [字体](typography.md) · [资源图标](resource-icons.md) · [动效](motion.md) |
| 查看和培养角色、查询收藏 | [居所](roster-preparation.md) · [图鉴](codex-system-design.md) |
| 营地建筑、装备、购物和行囊 | [本阵](camp-headquarters.md) · [锻造坊](forge-workshop.md) · [商铺](shop-immersion-spec.md) · [行囊](bag-immersion.md) |
| 选择关卡、编队和查看战斗 | [远征整备](expedition-preparation.md) · [战斗界面](expedition-battle-ui.md) · [关卡美术](expedition-art-catalog.md) |
| 查看日历、天气和季节 | [历书](almanac.md) · [天象窗口](weather-showcase.md) · [营地天气规则](../gameplay/CAMP_WEATHER.md) |
| 查看成就和奖励 | [功绩阁](achievements.md) · [成就规则](../gameplay/ACHIEVEMENTS.md) |
| 修改设置或编辑页面 | [设置页面](settings.md) · [场景编辑](scene-editing.md) |

## 视图模块与着色器分布（自动生成）

<!-- GENERATED:BEGIN:ui_module_map -->
> 以下界面模块分布由 `python3 tools/sync_docs_generated.py` 直接扫描 `scripts/views/`、`scenes/ui/pages/` 与 `assets/` 生成。

| 视图目录 | 职责域 | 脚本数 | 关联着色器 |
| --- | --- | --- | --- |
| `scripts/views/camp/` | 营地、本阵、历书、邻里与天气 | **6** 份脚本 | **14** 份 |
| `scripts/views/codex/` | 图鉴与功绩阁 | **24** 份脚本 | — |
| `scripts/views/expedition/` | 远征地图、双队整备、战场与演武沙盘 | **4** 份脚本 | **6** 份 |
| `scripts/views/forge/` | 锻造坊与近景工位 | **10** 份脚本 | **2** 份 |
| `scripts/views/residence/` | 居所大厅与角色名册 | **9** 份脚本 | **3** 份 |
| `scripts/views/settings/` | settings | **5** 份脚本 | — |
| `scripts/views/shared/` | 界面组合根、设置、窗口、主题与音频 | **0** 份脚本 | **9** 份 |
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
| 行囊、商铺与 54 枚像素物品图集 | `scripts/models/workshop/bag_shop.gd`、`scripts/views/shared/icons/item_icons.gd`、`scripts/views/shop_bag/bag_{page,desk_chrome,scene_dioramas}.gd`、`assets/shop/shaders/bag_desk.gdshader`、`scripts/views/shop_bag/shop_{page,stage,interior_art,closeup_stage,closeup_draw}.gd`、`assets/shop/shaders/shop_{interior,closeup}.gdshader`、`assets/shop/closeup/`、`scenes/ui/pages/{bag,shop}_page.tscn` |
| 本阵庭院、专属器物按钮与五厅室内 | `scripts/views/camp/camp_management.gd`、`camp_management_input.gd`、`camp_room_transitions.gd`、`camp_craft_buttons.gd`、`camp_estate_backdrop.gd`、`camp_overview_art.gd`、`camp_main_hall_stage.gd`、`camp_storehouse_stage.gd`、`recruit_teahouse_stage.gd`、`camp_recruit_dossier.gd`、`camp_npc_panel.gd`、`camp_neighbor_dossier.gd`、`assets/camp/shaders/{camp_backdrop,camp_overview}.gdshader`、`assets/camp/shaders/main_hall_interior.gdshader`、`assets/camp/shaders/storehouse_interior.gdshader`、`assets/camp/teahouse/{recruit_teahouse,teahouse_actor_light}.gdshader` |
| 角色展示台、远山与水岸 | `scripts/views/codex/codex_stage.gd`、`assets/ui/materials/portrait_stage_light.gdshader` |
| 独立历书、天象告知窗与案台设置 | `scripts/contracts/almanac_contract.gd`、`scripts/views/camp/almanac_*.gd`、`scripts/views/shared/widgets/seasonal_slip_toast.gd`、`settings_desk_art.gd`、`settings_folio_art.gd`、`assets/camp/shaders/almanac_book.gdshader`、`assets/ui/materials/settings_desk.gdshader` |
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
