<!-- doc-meta: kind=spec status=active -->
# 工程性能、缓存与统一服务规范

[文档首页](../README.md) · [接口清单](api/integration.md) · [素材整理规范](../animation/assets.md) · [检查与验收](testing.md)

本规范沉淀《远征旅团 · Expedition Guild》跨模块工程约定，保证新增功能、页面与玩法域始终保持一致的架构风格、低待机功耗与零泄漏质量。

---

## 1. 核心系统服务骨架（零 Autoload 隔离约定）

- **禁止在 `project.godot` 注册全局 Autoload 单例**：所有跨系统服务统一由 `scripts/main.gd` 装配为 `AppServices` 实例并通过 `AppServices.install(self, services)` 挂载到场景树根元数据。
- **任意节点获取服务**：使用 `AppServices.of(self)` 沿父链查找；无头单元测试使用 `AppServices.push_test_scope(svc)` / `pop_test_scope()` 注入替身，确保测试 100% 隔离。
- 控制器在一次 `perform()` 内合并模型变化引起的界面刷新，在动作返回后同步展示最终状态。动作之外的状态变化仍立即刷新。 界面先投影营地条所需的业务域。管理页按声明补取其余业务域，商铺随本阵商铺入口呈现。
- [快照构建器](../../scripts/models/game_snapshot_builder.gd)按业务域缓存投影。输入包含跨域资源、运行时锁和营历日等依赖，以覆盖普通动作、自动产出和读档。成员的属性与成长预览按槽位复用。公开快照保持独立副本，控制器通过 `snapshot_revisions()` 读取版本并交给界面。运行入口通过 `GameModel.project_domains()` 取得指定业务域与版本。行囊和商铺构建共享的锻造投影，额外的页面投影只输出声明所需的字段。各页通过 `snapshot_domains()` 声明依赖，通过 `present_snapshot(snapshot, context)` 更新自己的控件。注册表记录已呈现版本，切页时按版本补刷，页面可声明环境版本依据，或通过 `snapshot_context_keys()` 指定影响呈现的控制器字段。

- `SaveStore` 同步写入经校验的 JSON，保存、备份和导出共用临时文件写入与发布。保存、重置、导入和恢复共用主档写入锁。写入时核对主档是否仍与读取或上次保存的内容相同，并检查主档及 `.bak` 的版本。导出目标须避开主档、恢复副本、内部临时文件、写入锁和重置备份。恢复时先比较备份文件名中的 Unix 秒，再比较同秒序号，兼容旧备份的微秒后缀。
- `SaveSchema` 负责版本检查、迁移调度和字段白名单组装。各业务域在 [save_validation](../../scripts/services/save_validation/) 实现 `validate_slice(source, result)`，只读解码数据并填写自己的字段。各域声明依赖和缺省字段，遵循 [组装顺序](../../scripts/services/save_schema.gd)。任一校验失败时丢弃组装结果。核心服务回归通过正常读盘入口验证 [v5–v16 合成存档](../../tests/fixtures/saves/README.md)。
- 控制器在成功操作后等待 1.5 秒合并保存，连续操作最多等待 10 秒。在线产出和远征入账也进入待保存队列。自动保存由主线程导出独立副本，交给 `WorkerService` 串行校验、编码和写盘。同一控制器只允许一笔写入在途，期间新增的变更保留到下一次保存。主线程收取结果后更新存档指纹、只读状态和提示。应用失焦时等在途任务结束并写入剩余变更，手动保存和退出时同步写入当前进度。重置、导入和恢复前也要等待旧任务结束。临时写入失败会保留待保存状态并重试，进入只读后停止自动保存。
- [save_migrations](../../scripts/services/save_migrations/) 按 v1–v6、v6–v11 和 v11–v15 分段保存历史转换，在链末接续 v15→v16。新增存档版本时更新 `SaveFormat.CURRENT_VERSION` 并接续迁移链，当前格式与文件读写共用该版本号。
- 营地环境由 `PageContract` 生成，由 `PageRegistry` 投递给各页的 `apply_environment_context()`。`GameModel` 按游戏时间和营地设置向 `CampCalendarModel` 查询当天的营历与祝福。在线产出和招贤读取模型结果，营地从快照取得同一结果并绘制天气。环境事件仅供表现层使用。新游戏、恢复和导入由 `SaveStore` 完成校验与写盘，成功后控制器统一退出经济测试模式、替换进度并更新备份信息。失败保留当前页面、测试模式和进度。模型通过 `replace_session()` 清理上一局的产出余数、远征占用、战利品及经济账本，同局恢复仍由 `restore_state()` 处理。换档会先调用各页的 `reset_session()` 清缓存，再用 `finish_session_reset(snapshot)` 复位控制项或按新快照设定默认选择。键盘 Esc 从 `InputRouter` 依优先级派发，优先处理确认弹窗、营地带状菜单、战斗定格卡和部署。
- 远征在模拟定步之外按展示节奏构建战斗快照，关卡结束立即发布完整状态。同一轮远征复用已解析的地图，传给战斗内核和界面的地图保持独立。营地产出按邻里、信物、护符及营历输入缓存收益倍率。雨雪过渡按墙钟采样，过渡期间以 15 Hz 更新天气表现，显隐和设置变化即时应用。远征表现层的撤退倒计时只在确认期间运行，离开战斗界面时解除确认。部署备战席单卡负责自身的立绘、提示与拖放数据。布阵、作战与自动出发倒计时均占用关卡，地图、备战与操作入口共用队伍忙碌判定。战斗结束帧将图鉴、奖励、药油和队伍阶段合并提交后统一通知界面与自动保存。营历偏移在应用设置或换档时校正，快照查询只计算有效日期。控制器解绑时仅断开自己建立的信号连接。退出时解除双队 provider 的共享引用，测试里的双队夹具同样清理各自的同伴列表。

- **核心服务清单**：
  - `AppEventBus`（`scripts/services/app_event_bus.gd`）：跨模块事件总线（`environment_changed / motion_changed / audio_requested / page_navigated / message_posted / action_executed / npc_feedback_emitted`）。
  - `AudioService`（`scripts/services/audio_service.gd` + `assets/audio/default_bus_layout.tres`）：`Master → UI / SFX / Ambient / BGM` 五轨总线管理；新增 `AudioStreamPlayer` 必须经 `AudioService.resolve_bus(...)` 指定分轨（UI 拟音走 `UI`，战斗特效走 `SFX`，自然白噪音走 `Ambient`，共享的营地与战斗配乐走 `BGM`），禁止硬编码 `&"Master"`。
  - `InputActions` & `InputRouter`（`scripts/services/input_actions.gd`、`input_router.gd`）：全局快捷键与 `Esc` 逐层返回必须通过语义动作与优先级栈注册（`MODAL=1000 > OVERLAY=700 > PAGE=500 > PAGE_FALLBACK=200 > WINDOW=100 > DOCK=10`），禁止在 `game_view.gd` 堆叠 `if active_page == ...` 级联分支。
  - `PageContract` & `PageRegistry`（`scripts/contracts/page_contract.gd`、`scripts/services/page_registry.gd`）：新增页面或常驻浮层必须注册至 `PageRegistry`，由正式游戏通过注册表工厂首次挂载锻造坊、行囊、道场、历书、商铺、功绩阁和图鉴，向它们应用当前动效和营地环境，再派发页面打开与焦点回调。注册表统一转发 `sound_requested`、单点广播 `broadcast_motion()` / `broadcast_environment()` / `reset_all_sessions()`，不再在 `game_view.gd` 手工逐个扇出。
  - 全局切页动作在 `InputActions.PAGE_BY_ACTION` 中显式绑定页面 ID。页内前后切换通过 `InputActions.tab_step()` 匹配当前绑定，返回键匹配完整修饰键状态。历书明确支持 Shift 加速翻季。页内键由当前页实现 `handle_shortcut(event, viewport) -> bool`，返回是否消费；独立预览通过 `PageContract.route_standalone_shortcut()` 调用同一入口。替换、注销页面和清理注册表时，由注册表断开该次注册的音效连接。
  - 桌面营地天气按墙钟采样。营地条或所在窗口隐藏时暂停其逐帧天气绘制，环境定时器继续同步游戏时间，重新显示时立即采样积水、积雪和降水。开启「减少动态效果」后继续暂停逐帧刷新。
  - `ActionRegistry`（`scripts/services/action_registry.gd` + `scripts/models/actions/*_actions.gd`）：新增玩法动作必须按业务域（`archive / npc / forge / bag_shop / roster / camp` 或新域）注册为独立 `*_actions.gd` 处理器，禁止往 `game_model.gd` 的 `availability()` / `execute()` 重新塞入巨型 `match` 分支。 注册动作和远征复合操作使用可嵌套的变更批次。模型通知和动作事件在外层提交后发送，控制器据此安排刷新和持久化。
  - `NotificationService` & `GameLogger`（`scripts/services/notification_service.gd`、`game_logger.gd`、`engine_logger_bridge.gd`）：用户提示走 `NotificationService`（分级、冷却去重、64 条历史）；调试与诊断日志走 `GameLogger`（512 条环形缓冲、会话级轮转 JSONL 落盘 `user://logs/session-*.jsonl` 上限 5 份 × 256 KB、5 秒刷屏折叠去重、敏感键与本机用户路径自动脱敏、经 Godot 4.7 原生 `OS.add_logger()` 桥接 `EngineLoggerBridge` 捕获引擎错误与堆栈、发生 `ERROR` 时按 60 秒冷却自动导出 `user://logs/last_error_bundle.json`，可通过设置页进度栏「日志目录」或开发者分区「导出诊断包」查看与导出）。运行时脚本禁止裸调 `print()`（由工程红线 14 守护）。
  - 战斗地形导航核已拆分为三层无环协作模块：`terrain.gd`（门面与查询入口）、`terrain_graph.gd`（静态可见性图与 APSP）与 `terrain_solver.gd`（攻击路由求解与热缓存验证）。
  - 界面与战斗拟音拆分至 `ui_audio.gd`（回放调度与领域音量）、`ui_audio_synth.gd`（纯程序化界面拟音合成）及 `battle_sfx.gd`（战斗优先级混音准入、声像与战鼓合成）。
  - 居所大厅与营地条的绘制与布局分别抽离至 `residence_hall_canvas.gd` 与 `camp_dock_layout.gd`；邻里情缘、12 节庆与闲趣小物文案外置至 `data/copy/npc_{romance,festivals,trinkets}.json`。
  - 诊断包保留最近 120 条日志。页面切换经事件总线记录来源页与目标页。读档记录来源、迁移前后版本、备份恢复原因或版本保护；写入失败记录错误码和失败阶段。远征记录队伍、关卡、随机种子、战果和实际入账。读档与写入诊断事件不附带存档原文或文件路径。

---

### 玩法配置

- [邻里档案与对白](../../data/camp_npcs.json)、[商铺商品与珍玩](../../data/bag_shop.json)和[角色、区域与成长配置](../../data/game_balance.json)按 [Schema](../../data/gameplay_schema.json) 在启动时校验。字段名尾部的 `?` 表示可省略，`*` 表示字典值共用同一种结构。整数与小数按字段类型恢复。错误记录文件和字段路径，校验失败时退出，避免载入或写入进度。
- `game_balance.json` 的 `economy` 集中维护扩建分段、产出周期、招募报价与刷新、成员修习和强化曲线。Schema 的 `$number` 节点声明数值类型和取值范围。价格取整、结算顺序、存档字段与结构性容量仍由代码维护。
- 邻里的个人档案、作息、对白和互动规则随同一记录维护，通用对白沿用共享模板。启动时核对 NPC、信物 ID、配色、加成与回礼键。人物正式名和招募职业池来自[角色表](../../data/characters.json)，旧档随机名仅用于兼容。商铺的 `rules` 维护价差、每日货架折扣与库存，库存上限与存档校验一致。
- [锻造坊配置](../../data/forge_workshop.json)包含熔炉材料与三档汇率、刀铭及分阶配方、研造费用、药油配方与胜场额度。刀铭、技艺与药油的名称和说明随锻造记录维护。启动时核对 ID、材料引用、档位数量与顺序。
- [战役配置](../../data/expedition/campaign.json)维护地域、关位默认规则、魔物席位、时限和奖励曲线。[正式关卡](../../data/expedition/stages/)逐关引用棋盘、波次、主题和地标。[布局库](../../data/expedition/layouts.json)维护棋盘几何与部署，[波次库](../../data/expedition/waves.json)维护敌阵与适配棋盘。游戏和编辑器共用[关卡解析](../../scripts/models/expedition/expedition_stage_files.gd)及战斗部署校验。
- [物品效果](../../data/item_effects.json)与[进度指标](../../data/progress_metrics.json)声明编辑器可选的行为。添加运行时提供者时，以行为定义验证参数与文案变量。显示、结算、保存和验证共用运行规则。
- [ModifierPipeline](../../scripts/models/modifier_pipeline.gd) 按声明顺序应用来源、属性、操作和数值。加成明细、远征部署和开战使用同一套刀铭及药油条目。在线营地产出、远征收入、招募、强化和交易折扣保留各自的叠加组与取整规则。离线产出继续沿用离线倍率，只共用原本适用的技艺条目。
- [RewardPipeline](../../scripts/models/reward_pipeline.gd) 从奖励包生成实际入账回执，由各来源指定账簿渠道及营历记账口径。首通、领取去重、包内随机掉落及其反馈仍由业务规则决定。
- 动作拒绝使用稳定的 `code` 和有序的 `args`。[CopyCatalog](../../scripts/contracts/copy_catalog.gd) 优先解析翻译键，以现有中文模板兜底。动作注册表生成旧界面仍使用的 `reason` 字段，兼容尚未迁移的业务校验。
- 数组的顺序参与候选轮换、关卡索引和商品抽选。存档引用的 ID 按兼容规则维护。实体正式名随各自记录维护。`Glossary` 统一解析公共词条和实体引用，Markdown 词典由同一数据生成。

## 2. 桌宠待机省电与热路径规范

- **隐藏即停 `_process`**：任何包含 `_process(delta)` 的页面或美术组件，必须在 `_ready()`、`NOTIFICATION_VISIBILITY_CHANGED` 与 `set_motion_enabled()` 中联动调用 `set_process(is_visible_in_tree() and motion_enabled ...)`，严禁隐藏节点仅靠 `if not is_visible_in_tree(): return` 每帧空转。
- [MotionGuard](../../scripts/views/shared/rendering/motion_guard.gd) 统一监听页面和原生窗口的可见性。调用方提供动效启用状态和播放条件。棋盘环境、历书雨幕、营地落叶与灯笼等装饰按 15 FPS 更新绘制，输入响应与战斗模拟维持原有节奏。管理窗口和页面的可见性共同决定装饰是否运行。远征战势条仅在闪光、首领掉血过渡或低血量脉动时逐帧更新；凯旋背景随胜利演出启停。
- **禁止在 `_draw()` 或高频切换路径重复分配资源**：
  - 阴影/边框绘制须复用静态或实例缓存（见 `WindowShadow._elevation_cache`、`GameView._chrome_frames`）。
  - 静态只读 JSON 配置（如 `data/map_art/*`、`data/characters.json`、`assets/battle/map_themes/fieldwork.json`）须采用进程级静态缓存单次解析（见 `BoardArtRenderer._shared_assets`、`CharacterNames.profiles()`），禁止每次实例化重读磁盘。
- 营地启动时只为居所登记人物卡，预览随名册显示的条目准备。图鉴首次显示时建立当前卷。通用图标先显示静态首帧，首次播放时组装动画帧；程序化界面音效按实际播放的音色和变体合成并复用。
- 角色素材基础目录和完整图录分别建立共享只读索引，页面实例各自保留显示状态。功绩图标像素验收从 `UIIcons.texture(id)` 取得游戏纹理，检查该纹理的像素。
- **静态缓存清理钩子**：持有 `Texture2D / StyleBox / Dictionary` 静态缓存的视图/渲染类，须提供 `static func clear_cache()` 或 `clear_caches()` 并在 `_static_init()` 向 [CacheRegistry](../../scripts/services/cache_registry.gd) 注册自己的清理函数，由 `main.gd::_exit_tree()` 统一清空，防止退出残留 `ObjectDB / RID`。

---

## 3. 单一真相源原语（DRY 约束）

| 能力 | 唯一真相源 | 禁止写法 | 门禁状态 |
| --- | --- | --- | --- |
| 数字千分位与精确缩写 | `CopyFormat.amount_exact()` / `amount_compact()` / `amount_short_exact()` | 在控制器或页面私自手写千分位格式化逻辑 | 评审约定 |
| 字体与字号体系 | `UI.Typography`（含 `CAPTION / BODY / ACTION / SECTION / HEADING / DISPLAY / PLAQUE / NUMERAL_SERIF`） | 在业务视图直接 `preload("res://assets/fonts/...")` | **红线 #4 强检** |
| 玩家文字的排版和测量 | `UI.set_copy()`、`UI.Typography.draw_text()`、`text_width()`。可编辑的搜索和日期保留原始文本 | 在视图直接覆盖显示控件的 `.text`，或用原生 `draw_string()`、`get_string_size()` 绕过共用排版 | **红线 #4 强检** |
| 通用图标与双面适配 | `UIIcons` / `UI.icon(id, surface)` / `UI.button_icon()` / `ItemIcons` | 在业务页面散落 `preload/load("res://assets/icons/...")` | **红线 #4 强检** |
| 安全补间重入 | `UIMotion.restart_tween(owner, slot)` / `UIMotion.kill_tween(owner, slot)` | 连续触发交互时直接裸调 `create_tween()` 不清理旧补间 | **棘轮 `=0` + 红线 #12** |
| 轻量圆角/面板样板 | `UI.make_box(bg, border, radius, border_w, pad_x, pad_y)` / `UI.flat_box(properties)` / `UI.floating_slip()` | 重复粘贴 8 行 `StyleBoxFlat.new()` 样板 | **棘轮 `=0` + 红线 #12** |

- `UI.make_box()` 和 `UI.flat_box()` 返回共享样式。同一组属性在缓存中复用同一资源。原地改色、改边距或改阴影时先复制资源。
- [PixelPainter](../../scripts/views/shared/rendering/pixel_painter.gd) 提供像素覆盖、透明合成、纸面染色与批量扫描线。各画面选择与其素材一致的混合规则。
- [InteriorStageBase](../../scripts/views/shared/rendering/interior_stage_base.gd) 提供背景着色器层、输入透明的叠层和昼夜、等级分档工具。每个舞台维护自己的构图、热区与交互。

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
  - `ForgeOperations`（`scripts/models/workshop/forge_operations.gd`）负责锻造坊的扣料、刀铭装配、技艺研究及药油胜场结算；报价和效果计算归 `ForgeWorkshop`。
  - `ShopTransactions`（`scripts/models/workshop/shop_transactions.gd`）处理商铺购货、招货和寄售。价格沿用 `BagShop` 的计算结果，四种寄售共用金币入账、销量统计、账簿与界面通知。
  - `BagItemUse`（`scripts/models/workshop/bag_item_use.gd`）按效果处理行囊物品。玩家操作仍经 `GameModel.execute()` 进入，物品使用成功后统一累计实际用量、发送提示并刷新界面。
  - `camp_occasion_transactions.gd` 负责行商购买和节庆祈福。动作预览与执行共用资格校验，实际结算复用资材入账逻辑，货品和节礼仍由 `CampHub` 生成。
  - 邻里每日茶兴、传闻、两难选择与茶会木材费用由 `camp_npc_daily_limits.gd` 计算。邻里快照复用本次汇总的信物加成，各次互动按当时的状态扣除茶兴。
  - `GameModel.tick()` 推进营地产出。正式战斗由远征 provider 推进，早期营地战斗仅由 [专项回归夹具](../../tests/fixtures/legacy_camp_battle/model.gd) 启动。
  - `CampTime`（`scripts/models/camp/camp_time.gd`）统一建营日期和累计时长的校验、旧档时长推算与模型恢复。文件白名单由存档的营历校验模块维护。
  - `ForgeWorkshop` 负责读档时解除已离队成员的刀铭归属。锻造坊按刃架顺序生成成员装备清单，同一快照只建立一次归属索引。
  - `CampResources`（`scripts/models/camp/camp_resources.gd`）处理资材数量、锻造坊付款和邻里收支。资源缺口按配方顺序显示，金币与木材按业务渠道进入账簿。
  - `RegionProgression`（`scripts/models/expedition/region_progression.gd`）统一记录区域胜场、首通和区域解锁。远征地图、读档与营地开战共用决斗准入规则，仅营地战斗胜利后按自动推进设置移动当前关卡。
  - `ExpeditionRewards`（`scripts/models/expedition/expedition_rewards.gd`）结算营地战斗与远征胜场。服务接收进度、账簿和营历日，按两条路径共用的秘银上限入账。远征回执由模型发布。战报使用实际入账数量，库房沿用基础金币、木材和实际收到的秘银。
  - `Recruitment`（`scripts/models/roster/recruitment.gd`）负责候选名册、天赋测定和招募。招募预览与入队结算共用报价、名额和职业上限判定。基础聘金与时令折后价由 `Data.recruit_cost()` 统一计算，招贤帖和账本共用折扣标注门槛。天赋测定和招贤馆换批共用免费冷却、报价与扣费规则。候选刷新与天赋洗练符共用同一套天赋种子规则。普通换批与招募道具共用空闲槽位重掷流程，道具单独应用首位候选人的天赋保底。
  - `MemberGrowth`（`scripts/models/roster/member_growth.gd`）负责成员修习、强化、突破、觉醒与专精。动作预览和结算共用条件与费用，强化按本次报价扣除金币和职业资材。
  - `CampProduction`（`scripts/models/camp/camp_production.gd`）负责在线营地产出、秘银计时和离线补发。两种结算共用职业资材发放逻辑。秘银在线与离线共用计时余数，离线按有效时长推进，仓满清零停表。实时计时与余数由模型实例持有，结算器只使用传入的参数。离线收益上限与独立的战斗速度按各自路径处理。
  - `DailyProductionLog`（`scripts/models/camp/daily_production_log.gd`）统一在线记账和离线跨日分摊，与存档校验共用产出字段清单。正常记账保留最近 365 条，读档沿用最多接收 400 条的兼容范围。
  - `BagArrangement`（`scripts/models/workshop/bag_arrangement.gd`）统一行囊珍玩陈设、信物佩带与珍藏锁定的预览和执行规则。
  - `PartyRosterRules`（`scripts/models/roster/party_roster_rules.gd`）：编队容量/费用预算、读档时按原顺序恢复两队、入队、退队、指定出征位、跨队调遣和整队互换的预览与执行、按地形持久化阵型；
  - 主界面通过 `project_domains(domains, since)` 获取相同数据域的增量。切换模型或首次读取时获取完整副本。五职业模式下，内置的旧养成操作已停用，余额变化仅更新成员材料数量。旧版模型和自定义操作仍按资源变化重算报价。装备和战斗修正另按成员、锻造、邻里及营地政令等输入缓存。悬浮提醒通过 `bag_badge` 仅读取已持有且未读的物品种类数，完整行囊仍使用 `bag`。邻里快照在复制列表后构建 `camp_npcs.by_id`。同一份快照内，索引和列表共用只读行。不同调用之间以及与缓存、模型之间保持隔离。
  - `GameSnapshotBuilder`（`scripts/models/game_snapshot_builder.gd`）：严格只读、零副作用的快照投影（`snapshot()` 绝不修改 `model.state`，子模型投影统一走只读读取副本）；
    成员和候选名册在同一次槽位遍历中共用正式名、天赋与解锁结果，换批和招贤帖的资格校验只检查空余槽位。每次构建总快照时，只生成一次锻造坊快照，供行囊和商铺读取。两页单独请求快照时自行生成锻造坊数据。属性与费用计算复用无状态的成长曲线实例。成员成长预览在本次刷新内复用当前、修习后和强化后的精确属性，攻击间隔仍按展示精度取整后求差。战斗属性映射只复制当前职业模板，成员面板与战斗共用射程公式，战斗映射最后加受击半径。
  - `scripts/models/actions/*_actions.gd`：6 个域动作处理器经 `ActionRegistry` 注册。查询和执行各解析一次处理器，只有未匹配动作才返回调用方指定的结果。功绩解锁与读档重建直接收集达成的 ID，功绩阁展示按同一进度规则生成界面行。图鉴和功绩奖励由 `ArchiveActions` 统一入账，各自保留领奖标记、账簿渠道与每日产出规则。远征遇敌与击破按批次写入图鉴，重复击破累计次数。图鉴快照在构建条目时统计分卷和首领进度，一次读取邻里账册，并向当前动作注册表查询待领奖励的提示，领奖只校验目标分卷。营火扩建的预览与执行由 `CampActions` 校验，消耗与界面共用 `Data.camp_upgrade_cost()`。
- **`GameView`（`scripts/views/shared/shell/game_view.gd`）**：
  - `GameModalController`（`scripts/views/shared/shell/game_modal_controller.gd`）：模态弹窗呈现、焦点捕获/恢复与导入导出存档对话；
  - `GameWindowShell`（`scripts/views/shared/shell/game_window_shell.gd`）：桌宠/悬浮/收折窗口切换、鼠标穿透多边形、浮窗状态条与管理窗外框 Chrome 缓存；
  - `GameViewSeasonalSlips`（`scripts/views/shared/shell/game_view_seasonal_slips.gd`）与 `GameViewPreferences`（`scripts/views/shared/shell/game_view_preferences.gd`）：岁时天象告知窗触发逻辑与设置偏好读写；
  - `RosterPagePresenter`（`scripts/views/residence/roster_page_presenter.gd`）：点将筛选排序、居所楼层分区、角色详情与装备强化面板刷新。
- **底层引擎服务（`scripts/services/` 与 `scripts/contracts/`）**：
  - `WorkerService`（`scripts/services/worker_service.gd`）：托管 Godot 4 `WorkerThreadPool` 后台任务，负责主线程延迟回传与退出排空（如 `UIAudio.warm_common_cues_async()`、`CampMusic` 音频预烘焙与 `ExpeditionDepartureLoader.prewarm_terrain_async()` 棋盘导航预热）；
  - `AudioService`（`scripts/services/audio_service.gd`）、`PolyphonicSfxPlayer`（`scripts/views/shared/audio/polyphonic_sfx_player.gd`）与 `CampAmbientAudio`：统一管理 5 轨总线、原生 `AudioEffectLimiter / AudioEffectLowPassFilter / AudioEffectReverb` 实时 DSP；`UIAudio` 正式使用 `AudioStreamPolyphonic`（UI 12 复音 + SFX 16 复音）在 `AudioServer` C++ 层混音，`CampAmbientAudio` 使用 `AudioStreamSynchronized` 合批 9 轨环境底噪并用 `AudioStreamRandomizer` 承载点状环境拟音；支持在 `assets/audio/` 下引入外部音乐与音频资产（受导出体积预算约束）；
  - `AppServices.engine_metrics()` 与 `Performance.add_custom_monitor()`：接入 Godot `Performance.get_monitor()`、`OS.get_memory_info()` 物理/可用内存快照与 5 条 `expedition/*` 原生自定义监控曲线（退出自动卸载，无泄漏）；`PreferencesStore.os_prefers_reduced_motion()` 首次启动尊重 `DisplayServer.accessibility_should_reduce_animation()`，`UIMotion` 对齐 `DisplayServer.screen_get_refresh_rate()`；
  - 全局着色器参数（`[shader_globals]`）：`ui_motion_enabled` 与 `ui_shader_time` 由 `UIMotion` 单点驱动 21 个界面/舞台着色器（静止内页如 `SettingsPage` 零 `_process()` 轮询），`shop_interior` / `shop_closeup` 直接消费 `camp_daylight`；
  - `GameCatalogView`、`CampNpcCatalogView` 与 `scripts/contracts/types/`（`BattleUnitSpec`、`EconomyDelta`）：视图只读契约门面与强类型 DTO，`StatMapper.to_unit_spec()` 与 `RewardPipeline.to_economy_delta()` / `grant_delta()` 分别贯通战斗与经济强类型边界；`scripts/views/` 已实现零直接 `preload("res://scripts/models/...")`、零深层 `$A/B/C/D+` 路径、零裸 `StyleBoxFlat.new()`、零裸 `create_tween()` 与零视图硬编码中文（`views_model_preload_max = 0`、`views_deep_node_path_max = 0`、`views_stylebox_flat_new_max = 0`、`views_bare_create_tween_max = 0`、`views_hardcoded_cjk_max = 0`），并统一通过 `UI.set_spacing()` / `UI.set_panel_style()` / `UI.set_ink()` 与 `Typography.apply(ctrl, role, size)` 收敛主题覆写；
  - 前台渲染默认上限为 60 FPS，设置页可选 30 或 60 FPS。营地空闲时上限为 30 FPS，整窗隐藏时为 15 FPS。远征快照独立按 20 Hz 推送。
  - 地形五层按首次构建时的局部像素绘制。镜头变化只调整节点变换和屏幕空间参数，着色器用 `geometry_cell` 还原格坐标。无灯源时跳过光晕层。
  - 角色预热由 `GameView.tick_display` 调用 `poll_prewarm()` 非阻塞收取结果，退出时调用 `poll_prewarm(true)` 收尾。战场按地图内容复用地形方案，单独更新视觉配置。命中轮廓按图集共享，射线只采样当前帧。
  - `ParticleBatch2D`（`scripts/views/shared/rendering/particle_batch_2d.gd`）、`BakedLayer2D`（`scripts/views/shared/rendering/baked_layer_2d.gd`）、`LitSpriteFactory`（`scripts/views/shared/rendering/lit_sprite_factory.gd`）、`CharacterLibrary.prewarm_async()` 与 `CanvasBatchUtils`：提供 Godot 4.7 `MultiMeshInstance2D` 2D 粒子合批（已接入营地环境粒子与远征战场火花/击倒碎屑）、`SubViewport UPDATE_ONCE` 静态层缓存（已接入营地山脊、庭院飞石与离线汇报天空层）、`CanvasTexture` 法线/灯笼 `PointLight2D` 工厂（已接入营地夜灯、庭院石灯笼与远征地图地标）及 `ResourceLoader.load_threaded_request()` 后台流式预热；4 张非像素远征手绘大底图/法线图启用 `VRAM Compressed`（像素精灵与图标严格保持 `Lossless + Nearest`）；
  - `assets/ui/game_theme.tres`：声明共享 `Theme` Type Variations（`VermilionStampLabel`、`WashiCaptionMuted`、`InkSectionTitle`、`WashiInkBodyLabel`、`WashiGoldValueLabel`），新控件优先声明 `theme_type_variation` 而非零散 `add_theme_*_override`；
  - `SettingsPage`（`scripts/views/settings/settings_page.gd`）：已拆分为页面主体、`SettingsPageChrome`（`settings_page_chrome.gd`，自定义 `StyleBox` 与接入 `CacheRegistry` 的像素图标缓存）与 `SettingsPageAlmanac`（`settings_page_almanac.gd`，开发者天象校准），消除深层 `$Main/Body/Pages/...` 节点路径；
  - `InputActions` 与 `GameText`：统一键鼠与手柄（`InputEventJoypadButton`）语义动作，并为 `GameText` 接入 `TranslationServer` 多语言叠加回退桥接；运行时字库由 `tools/fonts/subset_runtime_fonts.py --apply-runtime` 子集化（保留全部 `uid://`），并由 `export/convert_text_resources_to_binary=true` 导出二进制资源。
- **`CampVillagers`（`scripts/views/camp/courtyard/camp_villagers.gd`）**：
  - `CampVillagersSpecs`（`scripts/views/camp/courtyard/camp_villagers_specs.gd`）：调色板、常驻/过路小人人口规格表与节庆穿戴覆写；
  - `CampVillagersSim`（`scripts/views/camp/courtyard/camp_villagers_sim.gd`）：常驻居民、过路行人、宠物、巡夜人与环境粒子的帧步进模拟；
  - `CampVillagersRenderer`（`scripts/views/camp/courtyard/camp_villagers_renderer.gd`）：纯像素 CanvasItem 绘制层（小人、宠物、巡夜人、粒子、和纸气泡）。
- **`AlmanacPage`（`scripts/views/camp/almanac/almanac_page.gd`）**：
  - `AlmanacDaySheet`（`scripts/views/camp/almanac/almanac_day_sheet.gd`）：左页日签构建与刷新、月历格线与日格装饰、观景角标绘制。
- **`ResidenceHallStage`（`scripts/views/residence/residence_hall_stage.gd`）、`CampDock`（`scripts/views/camp/dock/camp_dock.gd`）、`BagPage`（`scripts/views/shop_bag/bag_page.gd`）与 `CampCalendarModel`（`scripts/models/camp/camp_calendar_model.gd`）**：
  - `ResidenceHallCanvas`（`scripts/views/residence/residence_hall_canvas.gd`）：居所地面标识、角色投影、名牌与匾额自绘；
  - `CampDockLayout`（`scripts/views/camp/dock/camp_dock_layout.gd`）与 `CampDockChrome`（`scripts/views/camp/dock/camp_dock_chrome.gd`）：桌面营地条建筑档位、顶栏装饰样式、街灯/地面光源与节庆徽章排布；
  - `BagDetailPresenter`（`scripts/views/shop_bag/bag_detail_presenter.gd`）：行囊右页详单、情境操作印章、挚友信物丝绦架与快捷寄售交互；
  - `CampCalendarPhenomena`（`scripts/models/camp/camp_calendar_phenomena.gd`）：无状态天文日月、日内微气候、天象奇观与时令祝福求值。
- **`UIAudio`（`scripts/views/shared/audio/ui_audio.gd`）与 `Terrain`（`scripts/battle_core/point_circle/terrain.gd`）**：
  - `UiAudioSynth`（`scripts/views/shared/audio/ui_audio_synth.gd`）与 `BattleSfx`（`scripts/views/expedition/battle/battle_sfx.gd`）：分离界面程序化波形合成与战斗打击/声道拟音；
  - `TerrainGraph`（`scripts/battle_core/point_circle/terrain_graph.gd`）与 `TerrainSolver`（`scripts/battle_core/point_circle/terrain_solver.gd`）：分离棋盘几何可视图构建与路由求解。
- **`CampManagement`（`scripts/views/camp/camp_management.gd`）**：
  - `CampManagementInteriors`（`scripts/views/camp/camp_management_interiors.gd`）：五厅室内结构、顶栏木牌导航、预览条与庭院热区构建；
  - `CampManagementPresenter`（`scripts/views/camp/camp_management_presenter.gd`）：扩建收益/耗材/容量卡片、库房货位木牌与账簿浮窗刷新；
  - `CampManagementCanvas`（`scripts/views/camp/camp_management_canvas.gd`）：障子转场幕布、檐廊木甲板、主殿卷轴木轴、竹筒水漏与朱印绘制。

- **图鉴**的页壳保留卷册切换、快捷键和返回信号。[卷册呈现器](../../scripts/views/codex/codex_volume_presenter.gd)处理条目投影、筛选和卡片列表，[详情呈现器](../../scripts/views/codex/codex_entry_presenter.gd)更新右页。[书册画布](../../scripts/views/codex/codex_page_canvas.gd)构建并绘制书页、卡框和书签，几何与卷册规格归 `codex_page_specs.gd`。
- **远征战场**的场景脚本保留输入入口、快照与绘制顺序。[HUD](../../scripts/views/expedition/battle/expedition_battle_hud.gd)呈现战势、单位详情和备战席，[战报呈现器](../../scripts/views/expedition/formation/expedition_report_presenter.gd)组织结算及演出。棋盘的[布阵交互](../../scripts/views/expedition/formation/expedition_deployment_presenter.gd)、[单位绘制](../../scripts/views/expedition/art/expedition_unit_canvas.gd)和[视觉效果](../../scripts/views/expedition/battle/expedition_battle_vfx.gd)按职责独立。
- **远征准备页**管理两队视图和出发信号。[编队呈现器](../../scripts/views/expedition/formation/expedition_formation_presenter.gd)更新选中队伍与补给，[地图画布](../../scripts/views/expedition/expedition_page_canvas.gd)构建换肤、地志和出发遮罩。[异步加载器](../../scripts/views/expedition/formation/expedition_departure_loader.gd)按请求检查取消并预热资源，成功后由页面派发出发信号。

---

## 6. 自动化门禁（棘轮基线）与一键验收命令

工程红线由 `tools/check_engineering_standards.py` 检查，存量债棘轮记录在 `tools/standards_ratchet.json`，只降不升。该检查由本地和 CI 共用的 `tools/run_qa.py` 执行。检查范围、通过条件、隔离存档、结果文件与发布门禁见[检查与验收](testing.md)。

缩小超大文件或继续迁移重复样式、补间实现后，用 `python3 tools/check_engineering_standards.py --update-ratchet` 收紧棘轮基线，再运行静态门禁。

## 编码规范

本规范定义《远征旅团》全仓日常编码风格与惯用法，供人类开发者与多 AI Agent（Codex / Claude Code / Antigravity / Cursor / Copilot）共同遵守。架构红线与性能约束见 [工程性能与统一服务规范](engineering-standards.md)。

---

## 一、文件编码、缩进与编译器红线

- **统一编码与缩进**（由 [.editorconfig](../../.editorconfig) 声明）：全仓 UTF-8 + LF + 文件尾单换行；`.gd` / `.gdshader` 使用 **Tab**（显示 4 宽），`.py` 使用 **4 空格**，`.json` / `.yml` / `.md` 使用 **2 空格**（`data/**/*.json` 由 `tools/format_data_json.py --check` 强检）。
- **零编译警告红线**（已在 [project.godot](../../project.godot) 升级为错误 `=2`）：严禁出现未使用的局部变量（`unused_variable`）、未使用局部常量（`unused_local_constant`）与不可达代码（`unreachable_code`）；确实忽略的回调参数统一用 `_` 前缀（如 `_delta: float`）。
- **100% 静态类型注解**（门禁 `scripts_untyped_params_max = 0`、`scripts_untyped_return_max = 0`）：`scripts/` 下所有函数参数与返回值必须显式标注类型（无返回写 `-> void`）；局部变量优先用 `:=` 推导或显式声明类型，集合优先写 `Array[String]`、`Array[Dictionary]` 等类型化数组。

---

## 二、命名规范（含红线 #19 自动门禁）

| 符号类别 | 命名风格 | 示例 | 门禁级别 |
| --- | --- | --- | --- |
| GDScript / Python 文件名 | `snake_case` | `camp_calendar_model.gd`、`check_docs_health.py` | **红线 #19 强检** |
| 目录名 | 业务/功能切片 `snake_case` | `scripts/views/shop_bag/`（禁 `utils`/`helpers`/`misc`/`common`） | **红线 #18 强检** |
| `class_name` / 内部类 / 枚举名 | `PascalCase` | `AppServices`、`BattleUnitSpec`、`enum PanelMode` | **红线 #19 强检** |
| 常量与枚举项 | `UPPER_SNAKE_CASE` | `CURRENT_VERSION`、`PRIORITY_MODAL` | 约定 |
| 预加载脚本/类常量 | `PascalCase` | `const UI := preload("res://scripts/views/shared/widgets/ui_theme.gd")` | 约定 |
| 公开函数与静态函数 | `snake_case` | `present_snapshot()`、`resolve_bus()` | **红线 #19 强检** |
| 私有字段与内部辅助函数 | `_snake_case` | `_state`、`_rebuild_layout()` | **红线 #19 强检** |
| 信号（`signal`） | 过去式 `snake_case` | `changed`、`page_navigated`、`action_executed`、`sound_requested` | **红线 #19 强检** |
| 信号回调 | `_on_<来源>_<事件>` | `_on_confirm_pressed()`、`_on_snapshot_changed()` | 约定 |
| 高频键 / 音频总线 / 动作域 | `StringName`（`&"..."`） | `&"camp"`、`&"UI"`、`&"info"` | 约定 |

---

## 三、GDScript 文件内部代码顺序

新建与重构脚本按 Godot 官方顺序组织，确保任意文件在 10 秒内定位接口与状态：

```gdscript
## 一句话说明本脚本职责与架构边界（100% 门禁必填，供 docs/development/api/ 与目录表自动抽取）。
class_name ExampleService
extends RefCounted

# 1. 信号（signal）
signal state_changed(revision: int)

# 2. 枚举与常量（enum / const，含预加载类常量）
enum Mode { IDLE, ACTIVE }
const MAX_ITEMS := 64

# 3. 导出属性、公开字段、私有字段、@onready 引用
@export var enabled: bool = true
var revision: int = 0
var _cache: Dictionary = {}

# 4. 生命周期方法（_static_init / _init / _ready / _exit_tree / _process / _draw）
static func _static_init() -> void:
	CacheRegistry.register(clear_cache)

# 5. 公开 API（带 ## 注释与完整类型签名）
## 重置内部缓存并递增修订号。
func reset() -> void:
	_cache.clear()
	revision += 1
	state_changed.emit(revision)

## 清理进程级静态缓存。
static func clear_cache() -> void:
	pass

# 6. 信号回调（_on_*）与私有辅助函数（_*）
func _on_source_updated() -> void:
	reset()
```

---

## 四、函数体量、控制流与模块拆分

- **优先早返回（Guard Clause）**：前置校验失败立即 `return`，控制正文缩进深度尽量不超过 **3 层**，避免多层嵌套 `if / else`。
- **单函数保持单一职责**：新建业务或布局函数建议控制在 **≤ 80 行**；超过 100 行且包含多个独立阶段（数据准备 / 节点搭建 / 绘制）时拆为语义明确的 `_build_*` / `_draw_*` 私有辅助函数。
- **单脚本与目录体量红线**：新建视图脚本不超过 **1,200 行**，全仓零 `>2,000` 行脚本；`scripts/` 单目录不超过 **24 份**逻辑脚本（舒适区 ≤ 15）、深度不超过 **4 层**。
- **无环协作者模式**：拆分出的 `RefCounted` 业务/渲染辅助类通过方法参数接收 `model` / `state` / `host`，**禁止持有反向强引用**以免退出时产生 `ObjectDB` 泄漏。
- **零重复造轮子**：数字排版、字体、图标、面板样式、补间与文案一律调用 [工程规范 §3 单源原语](#3-单一真相源原语dry-约束) 与 [UI 原语 API](api/ui-primitives.md)，严禁在视图内裸写 `StyleBoxFlat.new()`、`create_tween()`、`preload("res://assets/fonts/...")` 或硬编码中文。

---

## 五、注释、空安全与错误处理

- **`##` 面向接口，`#` 只写 Why**：
  - 顶部 `##` 注释 100% 必填；`scripts/services/`、`scripts/contracts/` 与 5 个 UI 原语门面的公开方法均建议补齐一行 `##` 说明，运行 `python3 tools/sync_docs_generated.py` 后自动进入 [API 参考手册](api/README.md)。
  - 实现内部仅在解释**设计取舍、边界前提、并发/时序约束**时写 `#` 注释，不写复述语法的废话注释；严禁提交成块注释掉的死代码或无上下文 `TODO`。
- **空安全与生命周期清理**：
  - 从 `Dictionary` 取值始终提供合理默认值并显式转类型（如 `int(data.get("count", 0))`、`String(data.get("id", ""))`）。
  - 跨帧回调、延迟调用与节点引用先判 `is_instance_valid(node)`；控制器或页面解绑时仅断开自己建立的信号连接。
- **显式错误与日志分级**：
  - 玩法动作失败统一返回 `{ok: false, code: "<stable_code>", args: [...]}`（供 `CopyCatalog` 解析提示），严禁静默吞掉非法输入。
  - 运行时日志走 `AppServices.of(self).logger`（`debug / info / warn / error`），禁止裸 `print()`；测试隔离统一使用 `AppServices.push_test_scope()` / `pop_test_scope()`。

---

## 六、Shader 与 Python 工具脚本规范

- **着色器（`*.gdshader`）**：
  - 归入对应模块 `shaders/` 或 `assets/ui/materials/`，严禁混放图片目录；跨着色器共享状态统一读取 `[shader_globals]`（`ui_motion_enabled`、`ui_shader_time`、`camp_*`），尊重「减少动态效果」开关；像素素材严格近邻采样（`filter_nearest`）。
- **工具脚本（`tools/**/*.py`）**：
  - 首行 `#!/usr/bin/env python3` + 模块 docstring + `from __future__ import annotations`；全函数写标准类型注解。
  - 仅依赖 Python 标准库（确需第三方库限定在隔离工具环境内）；路径统一用 `pathlib.Path`，文本读写显式指定 `encoding="utf-8"`。
  - 门禁脚本使用 `argparse`，通过返回退出码 `0`、违规返回非 `0` 并输出**可直接复制的自愈命令**；新增或修改门禁须配套 `tools/test_*.py` 单测并接入 `tools/run_qa.py`。

---

## 七、提交前一键自检

```sh
# 1. 代码规范、19 条硬红线（含命名规范）与棘轮校验
python3 tools/check_engineering_standards.py

# 2. JSON 格式、自动生成文档（含 docs/development/api/）与文档健康校验
python3 tools/format_data_json.py --check
python3 tools/sync_docs_generated.py --check
python3 tools/check_docs_health.py --check-generated

# 3. 增量或默认 QA（隔离存档）
python3 tools/run_qa.py --changed
```
