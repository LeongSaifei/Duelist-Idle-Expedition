# 工程目录

[开发文档](README.md) · [场景导航](../../scenes/README.md) · [素材规范](../ASSET_ORGANIZATION.md)

## 代码

| 路径 | 职责 |
| --- | --- |
| `scripts/main.gd` | 创建模块、连接控制器与界面，作为模块接入入口 |
| `scripts/contracts/` | 统一术语词典、格式与通俗文案（`glossary.gd`、`copy_format.gd`、`copy_catalog.gd`）、页面统一契约（`page_contract.gd`）、玩法、远征、功绩阁（`achievement_contract.gd`）、营地历书（`almanac_contract.gd`）、异闻图鉴（`codex_contract.gd`）、居所（`residence_contract.gd`）、兵装锻坊（`forge_contract.gd`）与本阵跨系统中枢（`camp_contract.gd`）契约及战斗地图通路标注校验，未实现的入口默认不可用 |
| `scripts/models/` | 游戏状态、配置、玩法规则、按业务域拆分的动作处理器（`actions/*_actions.gd`）、兵装锻坊（`forge_workshop.gd`）、随身行囊与万屋商铺（`bag_shop.gd`）、本阵跨系统中枢（`camp_hub.gd`）、成就判定、确定性营地历法（`camp_calendar_model.gd`）、远征模型、异闻图鉴模型与器物图录（`codex.gd` + `codex_item_catalog.gd`）、营地邻里与信物模型（`camp_npcs.gd` + `camp_npc_roster_ext.gd` + `camp_npc_keepsakes.gd`）与角色正式名表（`character_names.gd`） |
| `scripts/views/` | 数据展示、各拟物室内页面与舞台、随身行囊与万屋商铺（`bag_page.gd`、`shop_{page,stage,interior_art,craft_chrome}.gd`、`item_icons.gd`）、兵装锻坊（`forge_{page,workshop_stage,interior_art,craft_buttons}.gd`）、异闻图鉴（`codex_{page,book_chrome,items_spread,regions_spread,region_art,almanac_spread,card,habitat}.gd`、`almanac_solar_stamps.gd`）、本阵跨系统中枢与触感微效（`camp_courtyard_heroes.gd`、`camp_tactile_fx.gd`、`seasonal_slip_toast.gd`）、营地邻里茶亭/高精立绘/就地菜单/抉择托盘/信物/迎新与全场景驻留（`camp_{npc_panel,npc_sprites,npc_portrait,npc_quick_menu,npc_dilemma_tray,npc_keepsake_icons,welcome_ceremony,courtyard_neighbors,venue_neighbors,tea_artifacts,tea_artifact_btn}.gd`）、本阵专属器物按钮（`camp_craft_buttons.gd`）、和纸弹窗与离线「归营围炉」明信片（`confirmation_dialog.gd`、`offline_camp_vignette.gd`）、营地日历/天气/活态小人（`camp_villagers.gd`）、和风微音效（`ui_audio.gd`）、窗口和交互信号 |
| `scripts/controllers/` | 操作执行、刷新、保存、退出与模块绑定 |
| `scripts/services/` | 零 Autoload 服务骨架（`AppServices`、`AppEventBus`、`AudioService`、`InputRouter`、`InputActions`、`PageRegistry`、`ActionRegistry`、`NotificationService`、`GameLogger`）、存档（v15）与显示设置读写（详见 [工程性能与统一服务规范](engineering-standards.md)） |
| `scripts/dev/` | 仅 `--tune` 测试期启用的进程外本地回环数值调参服务（`tuning_server.gd`，配套 `tools/Tuning-Window.{cmd,ps1}`，不进导出包） |
| `scripts/battle_core/` | 战斗模拟核心（`point_circle/` v28 及旧 `battle_sim.gd`），调用链见战斗文档 |
| `scripts/battle_art/` | 战斗棋盘美术配置、布局规划、水系、岛体、像素轮廓受击（`impact_silhouette.gd`）、着色与实战预览 |
| `scripts/battle_lab/`、`scripts/pve/` | 独立战斗测试台与旧 PvE 工具支持脚本 |
| `scripts/backgrounds/`、`scripts/sprites/` | 背景与角色素材路径及辅助脚本 |
| `scripts/legacy/` | 未接入当前界面的旧战斗显示参考 |
| `addons/trimmed_pose/` | Godot 编辑器导入插件：裁切角色独立帧透明留白并保留原画布信息 |
| `data/` | 角色图鉴文案、正式远征布局（`expedition/`）、关卡外观方案（`map_art/`）与旧 PvE 关卡（`pve/`） |

View 显示数据副本并发出操作信号，Controller 调用 Model 并保存。对接约定见 [接口清单](../INTERFACES.md)。

## 场景

`scenes/main.tscn` 是游戏入口，`scenes/ui/game_view.tscn` 是正式界面的组合根。

- `scenes/camp/`：营地建筑、景物与前景。
- `scenes/ui/windows/`：管理窗口、悬浮窗、确认弹窗。
- `scenes/ui/pages/`：居所大厅（`residence_page.tscn` / `roster_page.tscn`）、兵装锻坊（`forge_page.tscn`）、随身行囊（`bag_page.tscn`）、万屋商铺（`shop_page.tscn`）、保留的旧怪物浏览页（`monster_page.tscn`）、远征、本阵、对战沙盘、设置与营地历书（`almanac_page.tscn`）；功绩阁与异闻图鉴由脚本动态挂载。
- `scenes/ui/components/`：名录、角色展示、资料区、上阵栏、远征准备、离线收益等复用组件。
- `scenes/dev/previews/`：角色与背景预览、远征 50 关美术画廊、战斗棋盘参考与横版美术示例。
- `scenes/dev/battle/`：正式战斗表现预览、关卡美术编辑器、战斗实验室、PvE 编辑器与测试器。

固定节点主要保存在 `.tscn`；数据卡片、整备页的信息栏重排、属性分组和部分装饰由表现脚本在运行时创建。编辑时同时参考 [场景编辑](../UI/scene-editing.md)。

## 素材、文档与本地产物

| 路径 | 内容 |
| --- | --- |
| `assets/sprites/` | 正式像素角色 PNG（`Humans/`、`Monsters/`） |
| `assets/animations/characters/` | 角色 SpriteFrames、场景、图录与清单 |
| `assets/backgrounds/` | 背景图片、制作源图、切片、营地光照/屋面图集与动画帧 |
| `assets/animations/backgrounds/` | 背景纹理定义与可复用场景 |
| `assets/shaders/battle/` | 战斗地面、水系、岛体、氛围、植被与角色 Shader |
| `assets/ui/cards/` | 人物与怪物插画封面、提示词、来源清单与参考图 |
| `assets/ui/shaders/` | UI 纸面、卡片光影、各拟物室内舞台、远征地图及营地光照天气材质 |
| `assets/ui/`、`assets/fonts/` | 主题、无描边样式、室内像素图集（`samurai/{camp,residence,textures}/`）、图标与双轨混排字体（`numerals/` Crimson Pro & IBM Plex Sans + `noto/` Noto Serif/Sans SC + `plaque/` 建筑匾额毛笔楷书）；细分规则见素材规范 |
| `tools/` | 启动、安装与检查；制作工具按用途放入子目录 |
| `tests/` | 测试入口与界面、战斗核心、战斗美术、角色、背景专项检查 |
| `docs/` | 当前维护指南、设计资料和历史记录 |
| `archive/` | 历史素材、停用灵宠与参考工程，不参与当前游戏运行 |
| `.local/artifacts/` | 本地截图、日志和验证输出 |
| `.local/build/` | 应用导出结果 |
| `.local/archive/` | 本地旧安装包与检查记录 |

`.godot/`、`.tools/`、`.local/` 是本地产物，不提交。图片、Godot 动画和制作记录的完整规则见 [素材整理规范](../ASSET_ORGANIZATION.md)。
