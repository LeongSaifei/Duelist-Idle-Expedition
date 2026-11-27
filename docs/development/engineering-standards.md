# 工程性能、缓存与统一服务规范

[文档首页](../README.md) · [接口清单](../INTERFACES.md) · [素材整理规范](../ASSET_ORGANIZATION.md) · [检查与验收](testing.md)

本规范沉淀《远征旅团 · Expedition Guild》跨模块工程约定，保证新增功能、页面与玩法域始终保持一致的架构风格、低待机功耗与零泄漏质量。

---

## 1. 核心系统服务骨架（零 Autoload 隔离约定）

- **禁止在 `project.godot` 注册全局 Autoload 单例**：所有跨系统服务统一由 `scripts/main.gd` 装配为 `AppServices` 实例并通过 `AppServices.install(self, services)` 挂载到场景树根元数据。
- **任意节点获取服务**：使用 `AppServices.of(self)` 沿父链查找；无头单元测试使用 `AppServices.push_test_scope(svc)` / `pop_test_scope()` 注入替身，确保测试 100% 隔离。
- **核心服务清单**：
  - `AppEventBus`（`scripts/services/app_event_bus.gd`）：跨模块事件总线（`environment_changed / motion_changed / audio_requested / page_navigated / message_posted / action_executed / npc_feedback_emitted`）。
  - `AudioService`（`scripts/services/audio_service.gd` + `assets/audio/default_bus_layout.tres`）：`Master → UI / SFX / Ambient / BGM` 五轨总线管理；新增 `AudioStreamPlayer` 必须经 `AudioService.resolve_bus(...)` 指定分轨（UI 拟音走 `UI`，战斗特效走 `SFX`，自然白噪音走 `Ambient`），禁止硬编码 `&"Master"`。
  - `InputActions` & `InputRouter`（`scripts/services/input_actions.gd`、`input_router.gd`）：全局快捷键与 `Esc` 逐层返回必须通过语义动作与优先级栈注册（`MODAL=1000 > OVERLAY=700 > PAGE=500 > PAGE_FALLBACK=200 > WINDOW=100 > DOCK=10`），禁止在 `game_view.gd` 堆叠 `if active_page == ...` 级联分支。
  - `PageContract` & `PageRegistry`（`scripts/contracts/page_contract.gd`、`scripts/services/page_registry.gd`）：新增页面或常驻浮层必须注册至 `PageRegistry`，由注册表统一转发 `sound_requested`、单点广播 `broadcast_motion()` / `broadcast_environment()` / `reset_all_sessions()`，不再在 `game_view.gd` 手工逐个扇出。
  - `ActionRegistry`（`scripts/services/action_registry.gd` + `scripts/models/actions/*_actions.gd`）：新增玩法动作必须按业务域（`archive / npc / forge / bag_shop / roster / camp` 或新域）注册为独立 `*_actions.gd` 处理器，禁止往 `game_model.gd` 的 `availability()` / `execute()` 重新塞入巨型 `match` 分支。
  - `NotificationService` & `GameLogger`（`scripts/services/notification_service.gd`、`game_logger.gd`）：用户提示走 `NotificationService`（分级、冷却去重、64 条历史），调试与诊断日志走 `GameLogger`（512 条环形缓冲 + `AppServices.export_diagnostic_bundle(path)` 一键导出）。

---

## 2. 桌宠待机省电与热路径规范

- **隐藏即停 `_process`**：任何包含 `_process(delta)` 的页面或美术组件，必须在 `_ready()`、`NOTIFICATION_VISIBILITY_CHANGED` 与 `set_motion_enabled()` 中联动调用 `set_process(is_visible_in_tree() and motion_enabled ...)`，严禁隐藏节点仅靠 `if not is_visible_in_tree(): return` 每帧空转。
- **禁止在 `_draw()` 或高频切换路径重复分配资源**：
  - 阴影/边框绘制须复用静态或实例缓存（见 `WindowShadow._elevation_cache`、`GameView._chrome_frames`）。
  - 静态只读 JSON 配置（如 `data/map_art/*`、`data/character_almanac.json`、`assets/backgrounds/metadata/*/manifest.json`）须采用进程级静态缓存单次解析（见 `BoardArtRenderer._shared_assets`、`EnemyGallery._almanac_cache`），禁止每次实例化重读磁盘。
- **静态缓存清理钩子**：持有 `Texture2D / StyleBox / Dictionary` 静态缓存的视图/渲染类，须提供 `static func clear_cache()` 或 `clear_caches()` 并在 `main.gd::_exit_tree()` 统一清空，防止退出残留 `ObjectDB / RID`。

---

## 3. 单一真相源原语（DRY 约束）

| 能力 | 唯一真相源 | 禁止写法 |
| --- | --- | --- |
| 数字千分位与精确缩写 | `CopyFormat.amount_exact()` / `amount_compact()` / `amount_short_exact()` | 在控制器或页面私自手写 `_grouped` / `_number` |
| 字体与字号体系 | `UI.Typography`（含 `CAPTION / BODY / ACTION / SECTION / HEADING / DISPLAY / PLAQUE / NUMERAL_SERIF`） | 在业务视图直接 `preload("res://assets/fonts/...")` |
| 通用图标与双面适配 | `UIIcons` / `UI.icon(id, surface)` / `UI.button_icon()` / `ItemIcons` | 在业务页面散落 `preload("res://assets/ui/icons/...")` |
| 安全补间重入 | `UIMotion.restart_tween(owner, slot)` / `UIMotion.kill_tween(owner, slot)` | 连续触发交互时直接裸调 `create_tween()` 不清理旧补间 |
| 轻量圆角/面板样板 | `UI.make_box(bg, border, radius, border_w, pad_x, pad_y)` / `UI.floating_slip()` | 重复粘贴 8 行 `StyleBoxFlat.new()` 样板 |

---

## 4. 目录隔离、死代码清理与导出边界

- **非运行目录必须放置 `.gdignore`**：`archive/`、`docs/`、`outputs/`、`artifacts/` 均须保持 `.gdignore`，防止 Godot 扫描无关文件或产生 `UID duplicate` 警告。
- **导出包排除清单**：`export_presets.cfg` 必须排除 `archive/*,.local/*,outputs/*,artifacts/*,tests/*,docs/*,tools/*,addons/trimmed_pose/*,.github/*,README.md,Start-Game.cmd,Start-Game.command`。
- **零引用脚本归档**：经全仓（`scripts / scenes / tests / tools`）确认零引用的废弃脚本不得滞留 `scripts/`，应连同 `.uid` 迁入 `archive/legacy_scripts_YYYYMMDD/` 并在 `archive/README.md` 登记。

---

## 5. 核心枢纽模块化边界与零环引用约定

为避免单体枢纽脚本无限膨胀、保证局部改动可独立测试，四大核心枢纽已按职责拆分为无环协作模块（**协作模块统一以方法参数接收 `model` / `view` / `host`，禁止 `RefCounted` 持有反向强引用导致 `ObjectDB` 泄漏**）：

- **`GameModel`（`scripts/models/game_model.gd`）**：
  - `EconomyLedger`（`scripts/models/economy_ledger.gd`）：经济测试开关、资产快照回滚、CSV 记账与脏档清洗；
  - `PartyRosterRules`（`scripts/models/party_roster_rules.gd`）：编队容量/费用预算、跨队调遣与互换、按地形持久化阵型；
  - `GameSnapshotBuilder`（`scripts/models/game_snapshot_builder.gd`）：严格只读、零副作用的快照投影（`snapshot()` 绝不修改 `model.state`，子模型投影统一走只读读取副本）；
  - `scripts/models/actions/*_actions.gd`：6 个域动作处理器经 `ActionRegistry` 注册。
- **`GameView`（`scripts/views/game_view.gd`）**：
  - `GameModalController`（`scripts/views/game_modal_controller.gd`）：模态弹窗呈现、焦点捕获/恢复与导入导出存档对话；
  - `GameWindowShell`（`scripts/views/game_window_shell.gd`）：桌宠/悬浮/收折窗口切换、鼠标穿透多边形、浮窗状态条与管理窗外框 Chrome 缓存；
  - `RosterPagePresenter`（`scripts/views/roster_page_presenter.gd`）：点将筛选排序、居所楼层分区、角色详情与兵装强化面板刷新。
- **`CampVillagers`（`scripts/views/camp_villagers.gd`）**：
  - `CampVillagersSpecs`（`scripts/views/camp_villagers_specs.gd`）：调色板、常驻/过路小人人口规格表与节庆穿戴覆写；
  - `CampVillagersRenderer`（`scripts/views/camp_villagers_renderer.gd`）：纯像素 CanvasItem 绘制层（小人、宠物、巡夜人、粒子、和纸气泡）。
- **`CampManagement`（`scripts/views/camp_management.gd`）**：
  - `CampManagementInteriors`（`scripts/views/camp_management_interiors.gd`）：五厅室内结构、顶栏木牌导航、预览条与庭院热区构建；
  - `CampManagementPresenter`（`scripts/views/camp_management_presenter.gd`）：扩建收益/耗材/容量卡片、库房货位木牌与账簿浮窗刷新；
  - `CampManagementCanvas`（`scripts/views/camp_management_canvas.gd`）：障子转场幕布、檐廊木甲板、主殿卷轴木轴、竹筒水漏与朱印绘制。

---

## 6. 自动化门禁（棘轮基线）与一键验收命令

本仓通过 `tools/check_engineering_standards.py`（硬红线零容忍 + `tools/standards_ratchet.json` 存量债棘轮基线，只降不升）与 `tools/run_qa.py` 提供自动化验收：

```sh
# 快速门禁（~25s）：资产布局 + 术语 + 角色名表 + 工程规范 + 5 套核心 Godot 回归
python3 tools/run_qa.py

# 仅跑静态门禁（~3s）
python3 tools/run_qa.py --static

# 全量回归门禁（含 Godot --import UID 检查、test_runner.gd 3164 项、棋盘与背景测试）
python3 tools/run_qa.py --full

# 压低超大文件行数或进一步迁移 UI.make_box / UIMotion.restart_tween 后收紧棘轮基线
python3 tools/check_engineering_standards.py --update-ratchet
```
