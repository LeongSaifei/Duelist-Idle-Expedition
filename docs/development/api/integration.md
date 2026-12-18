<!-- doc-meta: kind=reference status=active -->
# 成员对接接口清单

[文档首页](../../README.md) · [API 参考手册（自动生成）](README.md) · [工程目录](../project-structure.md) · [战斗接入](../../gameplay/battle/integration.md)

下文 `shell` 指主场景 `scripts/main.gd` 实例；在其 `_ready()` 完成后接入。本页维护**手写架构语义与接入边界**；服务、契约、动作域、共享 UI 原语与内容编辑器 HTTP 的精确方法签名与路由表由源码自动抽取至 [docs/development/api/](README.md)。

> **TL;DR（30 秒不变量速览）**
> 1. **零 Autoload + 严格 6 层 DAG**：跨系统服务一律经 `AppServices.of(self)` 获取；`views` 只消费快照副本并发信号，严禁直接 `preload("res://scripts/models/...")`。
> 2. **玩法动作与快照边界**：玩家操作统一走 `GameModel.availability/execute(action, id)` → `ActionRegistry`（6 域）；`snapshot()` 必须纯只读零副作用；启动/读档/切页绝不自动开战。
> 3. **精确签名查 `docs/development/api/`**：先跑 `python3 tools/doc_context.py <路径或符号>` 定位目标章节与门禁，改接口后必跑 `python3 tools/sync_docs_generated.py`。

## 核心系统服务骨架（`AppServices / AppEventBus / AudioService / InputRouter / PageRegistry / ActionRegistry`）

跨模块通用基础设施统一收口于非 Autoload 显式容器 `AppServices`（由 `scripts/main.gd` 装配并挂载在场景树根元数据中，保证无头单元测试 100% 隔离）：

| 服务／契约 | 路径 | 职责与约定 |
| --- | --- | --- |
| `AppServices` | `scripts/services/app_services.gd` | 显式服务容器，持有 `bus / audio / input / pages / actions / notifications / logger`；通过 `AppServices.install(root, svc)` 挂载、`AppServices.of(node)` 沿场景树查找，测试可用 `push_test_scope / pop_test_scope` 隔离注入 |
| `AppEventBus` | `scripts/services/app_event_bus.gd` | 类型化跨系统事件总线：`environment_changed`、`motion_changed`、`audio_requested(domain, kind)`、`page_navigated`、`message_posted`、`action_executed`、`npc_feedback_emitted` |
| `AudioService` + 五轨总线 | `scripts/services/audio_service.gd`、`assets/audio/default_bus_layout.tres` | 建立 `Master → UI / SFX / Ambient / BGM` 五轨总线，收编 `UiAudio`、`CampAmbientAudio`、`ExpeditionAmbientAudio`、`CampThunder`，提供 `play(domain, kind)`、`set_bus_volume/muted`、`duck_ambient` 与音频偏好读写；各轨控制及播放入口见[游戏音频](../audio.md) |
| `InputActions` + `InputRouter` | `scripts/services/input_actions.gd`、`scripts/services/input_router.gd` | 规范 `InputMap` 语义动作表（`nav_back`、`nav_page_1..9`、`nav_bag`、`nav_shop`、`nav_tab_prev/next` 等，支持 `rebind / export_overrides / apply_overrides`）与声明式优先级 `Esc` 返回栈（`PRIORITY_MODAL=1000 > OVERLAY=700 > PAGE=500 > PAGE_FALLBACK=200 > WINDOW=100 > DOCK=10`） |
| `PageContract` + `PageRegistry` | `scripts/contracts/page_contract.gd`、`scripts/services/page_registry.gd` | 页面声明 `snapshot_domains()` 并实现 `present_snapshot()`，注册表按依赖版本安排刷新。统一投递环境，分两阶段复位页面会话，并负责音效、动态效果与 Esc 路由。替换或注销时解除原页面的音效订阅。页内按键由注册表调用当前页的 `handle_shortcut(event, viewport)`，返回是否已处理。 |
| `ActionRegistry` + 域处理器 | `scripts/services/action_registry.gd`、`scripts/models/actions/{archive,npc,forge,bag_shop,roster,camp}_actions.gd` | 按 6 大业务域（`archive / npc / forge / bag_shop / roster / camp`）注册玩法动作的 `availability` 与 `execute` 处理器，执行后向 `AppEventBus.action_executed` 发射结构化领域事件 |
| `NotificationService` | `scripts/services/notification_service.gd` | 统一通知队列、级别分级（`info / success / warning / critical / seasonal`）、冷却去重、64 条历史环形缓冲与 `Toast / SeasonalSlip` 呈现器绑定，并同步监听 `AppEventBus.message_posted` |
| `GameLogger` | `scripts/services/game_logger.gd` | 分级结构化诊断日志（`DEBUG / INFO / WARN / ERROR`，512 条环形缓冲），自动订阅 `action_executed / page_navigated / message_posted`，另记录存档读取与迁移、写入失败阶段和远征开战与结算。可调用 `AppServices.export_diagnostic_bundle(path)` 导出最近 120 条日志 |

## 图标与文字排版

| 接口 | 用途 |
| --- | --- |
| `UIIcons.texture_at(id, size_px, surface, variant)` | 按图标原登记尺寸取独立图稿 |
| `UIIcons.text_texture(id, font_size, surface, variant)` | 按实际字号取图，缺档时登记并缓存由最近稿派生的同字号纹理 |
| `UI.button_icon()` / `UI.Typography.fit_label_icon()` | 图文按钮与手工横排 |
| `UI.Typography.icon_text_width()` / `draw_icon_text()` | 自绘图文的测量与绘制，图标由字号入口取图 |
| `UI.set_copy()` / `CopyFormat.inline_icon()` | 段落内联图标、等级和普通文字。纯文本控件读替代文字 |

字号、深浅底色与文案标记见[图标与混排规范](../../UI/design-principles.md#资源图标)。

## MVC 模块接入

| 位置 | 成员工作范围 |
| --- | --- |
| `scripts/contracts/gameplay_module.gd` | 玩法模块基类；组员实现规则后，在 `main.gd` 替换默认 `Model` 和需要的存档服务 |
| `scripts/models/` | 旅团状态、业务域动作、产出与结算。静态数值和内容由配置表供给，战斗算法位于 `scripts/battle_core/` |
| `scripts/views/` | 窗口、按钮、页面；读取快照副本，不修改模型、不读写存档 |
| `scripts/controllers/` | 接收界面请求、调用模块、刷新结果；不计算伤害或费用 |
| `scripts/services/` | 存档和显示设置；新增持久字段由对应模块与存档成员共同接入 |

远征战利品由 `scripts/models/expedition/expedition_drops.gd` 提供 `entries_for_stage(stage_index, first_clear)`、`roll(state, stage_index, first_clear)`、`validate()` 与 `clear_cache()`。`roll()` 只返回潜在来源和 `{物品 ID: 数量}`，不修改存档；`ExpeditionRewards.grant()` 负责合并现有奖励并通过 `Rewards.credit()` 实际入账，结算快照读取 `drop_items / drop_count / drop_text`。逐敌配置和示例见[远征战利品与功能物品](../../gameplay/EXPEDITION_DROPS.md)。

三种功能物品共用 `BagItemUse` 的 `supply` 处理器和 `scripts/models/expedition/expedition_supplies.gd`。`bag_use` 的 `id@option` 分别为 `药包／食盒ID@队伍索引:稳定关卡ID[:cancel]`、`merchant_order_tag@supplies|gifts|cancel`。预备不扣库存，实际 `revive`、真实货架生成和 `ExpeditionFeast.settle()` 才是消耗点。`ExpeditionProvider.preparation().supplies` 给行装浮签提供只读状态，成功的 `bag_use` 经主场景调用 `ExpeditionProvider.refresh_preparation()` 刷新两队快照；`camp_hub.last_feast / feast_seq` 与 `settlement.feast` 给庭院和战报提供共宴记录。完整边界见[功能物品现行规则](../../gameplay/EXPEDITION_DROPS.md#8-三种功能物品现行规则)。

玩法契约（方法参数以基类为准）：

| 方法／信号 | 约定 |
| --- | --- |
| `snapshot()` / `snapshot_revisions()` | 返回独立的显示快照和分域版本。控制器交给界面注册表按页刷新 |
| `availability(action, id)` / `execute(action, id)` | 返回 `ok`、页面兼容字段 `reason` 及适用的报价。已迁移的失败结果包含 `code` 与 `args`，由 `CopyCatalog` 解析。执行时重新校验 |
| `changed` / `message(text)` | 状态变化后刷新界面／显示操作反馈 |
| `tick(delta)` / `progress()` | 更新模块／返回 `{fraction: float, remaining: float}`；当前进度用于营地产出 |
| `export_state()` / `restore_state(state)` | 导出／恢复独立状态副本；读档不自动开始战斗 |
| `initial_state()` / `apply_offline(now)` | 新旅团状态／离线结算结果 `{seconds, gold, wood}`，资源只结算一次 |

`SaveStore.write_runs()` 在主存档写锁内保存同名 `.runs` 文件。`read_runs()` 只接受与主存档 SHA-256 一致的断点。存档格式仍为 v17。空闲、已撤退或仅在布阵的队伍没有断点。

`/api/v2/upload` 用 `revision` 校验版本，`away=true` 将离线计时交给服务器，最多 8 小时。服务器用同一战斗核心续跑，按版本写入。下载时补算最后一段时间并交还控制权，客户端不再补算这段离线收益。联网服务使用单个进程，启动时从 SQLite 恢复未过期房间并重算中断的竞速。

`snapshot()` 字段（当前居所与营地页面消费的结构）：

| 字段 | 内容 |
| --- | --- |
| `gold`, `wood`, `roster_count`, `party_limit` | 整数 |
| `party` | 上阵 ID 数组 |
| `catalog` | 当前槽位对应的角色目录。每项包含 `id`、`visual_id`、正式名和职业，招募候选换批可更新角色映射 |
| `members[id]` | `{hero, member, display_member, owned, unlocked, unlock_text, unlock_hint, stats, talent, talent_tiers, actions, level_cap, level_at_limit, gear_cap, gear_at_limit, level_growth, gear_growth, material, material_name, material_have}` |
| `member` / `display_member` | `{id, level, gear}`；未拥有时 `member={}`，`display_member` 提供预览数据 |
| `stats` / `level_growth` / `gear_growth` | 属性 `{hp, atk, def, interval}`；成长差值 `{hp, atk, def}` |
| `members[id].actions` | `upgrade / recruit / party / forge` 对应的可用性结果 |
| `camp` / `camp_at_maximum` | `{level, period, gold_per_tick, wood_per_tick, gold_growth, wood_growth, at_limit, upgrade: {gold, wood}, action}`；`camp_at_maximum` 标识本阵是否已达最高档 |
| `teams` / `material_rows` / `economy` | 双队编制（甲队 / 乙队）、职业材料实时存量与本阵/旅团产出汇总 |
| `residence_slots_per_floor` / `residence_floors_unlocked` / `residence_floors_max` / `residence_next_floor_camp` | 居所每层席位（6 席）、当前解锁层数、最大层数与下层解锁本阵门槛 |
| `camp_npcs` | 营地邻里情谊、每日茶兴、社交抉择、送行御守、36 件挚友信物与迎新状态只读快照，严格遵守 `scripts/contracts/camp_npc_contract.gd`；字段定义见下方「营地邻里与挚友信物契约与接口」（规则见 [营地邻里、活态小人与挚友信物](../../gameplay/CAMP_NPCS.md)） |
| `forge` | 锻造坊只读快照，严格遵守 `scripts/contracts/forge_contract.gd`；字段定义见下方「锻造坊契约与接口」 |
| `achievements` | 功绩阁只读快照，严格遵守 `scripts/contracts/achievement_contract.gd`；字段定义见下方「功绩阁与成就契约」 |
| `codex` | 图鉴只读快照，严格遵守 `scripts/contracts/codex_contract.gd`；字段定义见下方「图鉴契约与接口」 |

`game_model.gd` 是该契约的当前实现。替换玩法模块时，需提供与该模块状态兼容的持久化服务。存档服务提供 `read`、`write`、`replace_with_backup`、`warning` 和 `writable`，替换失败不得覆盖当前内存状态。

## PvE：关卡、编队、战斗

当前主游戏的远征模型位于 `scripts/models/expedition/expedition.gd`，调用 `scripts/battle_core/point_circle/` v28 核心，保留单单位 `placement.definition` 数值覆盖。`GameData.EXPEDITION_ENABLED` 控制正式远征入口。正式关卡、敌阵、波次与奖励来自 [campaign.json](../../../data/expedition/campaign.json)，布局来自 [layouts.json](../../../data/expedition/layouts.json)。v28 地图开发工具在 `tools/battle_lab/`；旧波次、复活关卡工具在 `tools/pve/`，它们使用 `scripts/battle_core/battle_sim.gd`，不直接替换主游戏模型。两种关卡格式与工具入口应分开使用。

入口：`shell.expedition`，实现位于 `scripts/views/expedition/expedition_page.gd`。

远征 provider 实现 `scripts/contracts/expedition_module.gd`。正式入口由主场景填充 `expedition_providers`，再调用无参数的 `shell.bind_expedition()`。测试或独立接入可直接用 `ExpeditionController.bind_provider(provider)` 绑定单队，或用 `bind_providers(list)` 绑定多队。更换或解绑时控制器断开旧信号，provider 自行管理运行状态。

正式实现 `ExpeditionProvider.team_phase()` 返回待命、布阵、作战或自动出发倒计时。以下查询均返回 `{ok, reason}`，页面通过地图与备战快照使用查询结果。

| 队伍规则查询 | 用途 |
|---|---|
| `can_select_stage(index)` | 判断本队能否切换浏览目标。待命时可查看锁定或被占用的关卡。 |
| `can_deploy(index)` | 判断能否进入布阵。地图可用性和备战有效性取此结果，空队也可进入布阵补员。 |
| `can_start(index, confirm_formation = false)` | 判断队伍能否开战，要求至少一名队员。确认布阵时传入 `true`，只允许当前正在布阵的关卡。 |
| `occupies_stage(index)` | 判断本队是否占用指定关卡，提供带队名和阶段的占用原因。另一队通过此查询判断准入。 |

| 远征模块提供 | 用途 |
| --- | --- |
| `is_available()` / `availability_changed(available)` | 初始可用状态／运行期间开放或关闭入口 |
| `preparation()` | 当前摘要 `{stage: String, team: String, valid: bool, reason: String}` |
| `map_presentation()` / `map_changed(texture, locations, selected_id)` | 返回或推送地图纹理、关卡列表与选中 ID |
| `request_stage_selection()` / `request_stage(id)` / `request_team_selection()` / `request_deploy()` / `request_start()` | 响应玩家选关、编队、战前排兵布阵与显式出发操作；手动进关先入 `phase="deploy"` 布阵态，自动续战直启战斗 |
| `move_deployment(hero_id, cell)` / `deploy_bench_hero(hero_id, cell)` / `recall_deployed_hero(hero_id)` / `quick_deploy_bench_hero(hero_id)` / `reset_deployment()` / `confirm_deployment()` / `cancel_deployment()` / `redeploy_current()` | 关内战前排兵布阵与纯备战席直拖编队（场上调位/互换、备战席拖入上阵/原地替换、拖出红区或右键下阵、双击快登、重置默认阵型、确认开战、取消返图，及暂停/结算一键调阵） |
| 布阵快照 `bench_members` | 每个备战成员的 `deploy_targets` 为允许追加或替换的格子，`can_quick_deploy` 表示可双击加入空格。界面按合法格子置灰，执行时再次验证。 |
| `preparation_changed(stage, team, valid, reason)` | 更新选择结果和开始条件 |
| `battle_changed(snapshot)` | 推送布阵、战斗或结算快照（`phase="deploy"` 表示布阵）；`progress` 为 0 到 1 的模拟进度，空字典表示回到准备地图。只有胜利自动续战时 `settlement.auto` 为真。 |
| `abort_run()` / `settle_map()` / `settle_retry()` / `settle_next()` | 中止远征并返回地图／结算面板的返回、重玩、下一关出口 |
| `reset_session()` | 新旅团时清理旧关卡、任务和活动，取消旧的异步回调 |

以下直接操作页面的接口继续保留；使用绑定方式时不要重复手动连接同一请求。

| 接口 | 方向 | 用途 |
| --- | --- | --- |
| `stage_selection_requested()` 信号 | 界面 → PvE | 玩家点击选择关卡，无参数 |
| `team_selection_requested()` 信号 | 界面 → PvE | 玩家点击选择队伍，无参数 |
| `start_requested()` 信号 | 界面 → PvE | 玩家主动开始，无参数 |
| `set_provider_available(available: bool)` | PvE → 界面 | 接入完成后开放入口；传 `false` 同时清空准备状态 |
| `set_preparation(stage_text: String, team_text: String, valid: bool, reason: String)` | PvE → 界面 | 更新关卡、队伍摘要、是否允许开始及状态文字 |
| `reset_preparation()` | PvE → 界面 | 清除准备状态 |
| `team_status_changed(team, snapshot)` | 远征页面 → 营地条和小悬浮窗 | 按队转发战斗快照，营地条与远征界面共用 [队伍状态契约](../../../scripts/contracts/expedition_team_status.gd) 读取「闲置」「第 N 关」「战败」。 |
| `expedition_team_requested(team)` | 营地条 → `GameView` | 点击展开菜单的队伍按钮，转给 `ExpeditionPage.view_team_from_camp(team)`。有战场或战报时直接查看，闲置时打开舆图并选中该队。 |

- 关卡 ID、队伍 ID、校验、战斗和奖励由 PvE 模块持有；界面只显示摘要、发送请求。
- 先连接信号，再开放入口。点击开始后按钮立即禁用；需要重试时由 PvE 再次调用 `set_preparation(...)`。
- 启动、读档、切页、修改成员不启动战斗。`game_model.gd` 的 `begin_battle()` 是旧原型入口，当前界面未调用。

### 战斗表现与动画子系统契约（纯 View / Shader / Procedural Audio）

正式战场视图 `expedition_battle.gd` 将动画状态机、打击爆发、光学深度与战斗音效解耦至四组独立模块，严守「零 `battle_core` 仿真影响、零 `view_zoom`/`view_pan` 改写、零额外 `_combat_light` 光槽占用、完整响应 `set_motion_enabled(false)`」约束；详细视觉与音频规则见 [正式远征角色与战斗表现](../../gameplay/battle/integration.md#战斗表现) 与 [游戏音频](../audio.md)。

| 模块 / 契约 | 路径 | 统一接口与职责 |
| --- | --- | --- |
| `CharacterMotionContract` | `scripts/contracts/character_motion_contract.gd`、`data/expedition/character_motion.json` | 100 名现役角色动作与表现参数唯一契约（`validate(lib)`、`hit_clip`、`guard_clip`、`dash_clip`、`skill_clip`、`weapon_socket`、`locomotion_spec`、`windup_spec`、`afterimage_spec` 及 74 名 `[NEW]` 角色 `v6` 连招接触帧） |
| `ActorMotion` | `scripts/views/expedition/battle/expedition_actor_motion.gd` | 生命周期：`clear()`、`on_motion_disabled(host = null)`、`erase_unit(id)`、`advance(host, delta)`；事件：`on_hit(...) -> String`（返回格挡动作名）、`on_swing(...)`、`resolve_override_clip(...)`、`apply_shader_motion(...)`、`draw_ground_layer(...)`、`draw_overlay_layer(...)` |
| `ImpactPolish` | `scripts/views/expedition/battle/expedition_impact_polish.gd` | 生命周期：`clear()`、`on_motion_disabled(host = null)`、`erase_unit(id)`、`advance(delta)`、`advance_hitstop_frame(delta)`；能力：三拍星芒爆发、重力弹跳碎屑、波次战场痕迹、双阶段闪光色 `flash_color_for(id)`、顿帧受击微震 `jitter_offset_for(host, id)`、强对比剑戟杀帧（38% / 26%）、地面冲击波与弹簧微缩放 `zoom_punch` |
| `VfxDepth` | `scripts/views/expedition/battle/expedition_vfx_depth.gd` | 生命周期：`clear()`、`on_motion_disabled(host = null)`、`erase_unit(id)`、`advance(delta)`；能力：浮世绘变宽新月斩波、6 点历史曲线拖尾与 2.5D 投射物地面投影、`_overlay` 子级高斯加法辉光层 `draw_bloom_layer`（`CombatBloom`）、水面涟漪/气浪、首领前摇危险闪星 `poll_danger_glints`、0.85s 元素残留态、和风墨烬粒子与 `GameText.battle_ui` 挡/反/御微印 |
| `BattleSfx` | `scripts/views/expedition/battle/battle_sfx.gd` | 战斗音效分类与 22.05 kHz 程序化合成（含 `parry_clang / guard_block / shell_deflect / heavy_sub / finisher_zing / danger_glint / dissolve_ash`）、5 档平滑立体声像 `side_sample(source, side)`（`-2..+2`）与 `DUCK_WINDOW_MS = 180` / `DUCK_DB = -3.5` 重击混音闪避常量 |
| `ExpeditionBattle` 画布变换与着色器接口 | `scripts/views/expedition/battle/expedition_battle.gd`、`assets/battle/shaders/actor.gdshader` | `world_draw_transform() -> Transform2D` 统一供应震屏与 `zoom_punch` 矩阵给四层节点及地面/阴影自绘；`actor.gdshader` 暴露 `hit_flash / hit_flash_color / reaction_pose / motion_pose / turn_squeeze / dissolve / dissolve_edge_color / low_hp_pulse / status_tint` 九组正交 uniform |

## PvE：小悬浮窗队伍状态与全入口契约

入口为 `shell.floating_status`，实现位于 `scripts/views/shared/shell/floating_status.gd`（无状态像素微景与竹筒水漏绘制拆分于 `scripts/views/shared/shell/floating_diorama_art.gd`）。远征控制器转接每队的 `team_status_changed(team, snapshot)`，小悬浮窗调用 `set_expedition_team_status(team, snapshot)` 更新抬头；两队均闲置时显示「营地休整」。营地产出倒计时、竹筒水漏进度、金币/木材与秘银上限分别由 `set_camp_status()`、`set_metals_status(metals, metal_cap)` 更新，动画循环经 `PageRegistry` 的 `motion_method = &"set_motion_enabled"` 接入「减少动态效果」与可见性门控。

新增交互信号（View → `GameView`）：`page_requested(page_key)`（底部黑檀木屉 10 枚像素徽章直达对应面板）、`team_requested(team_idx)`（点击甲/乙队状态直达远征并聚焦该队）、`reminder_requested(reminder_id)`（点击高优先级待办直达对应面板/房间）、`sound_requested(kind)`（经 `BUS_UI` 轻柔播放拟物交互微音效，受 `ui_sfx_enabled` 与后台静默约束）。

`WindowMode` 新增 `_conceal_return_compact` 与 `should_wake_on_app_focus()`：macOS 后台静默隐藏保持 `borderless = true`、`transparent = true`、`unfocusable = true` 与 `2 × 2` 零面积鼠标穿透，彻底消除原生标题栏残影，并在菜单栏或 Dock 唤回时恢复隐藏前形态（完整营地或小悬浮窗）。

### 营地节日氛围、节庆 BGM 与环境音效契约

- `MusicScores.occasion_track(occasion_id)`（`scripts/views/shared/audio/music_scores.gd`）：将 12 项节日与岁时事件映射至 5 首和风节庆原声乐章（`festival_festive` / `festival_blossom` / `festival_starlight` / `festival_spooky` / `festival_winter`）；`CampMusic.set_context(..., active_occasion)` 在桌面营地（`dock`）自动平滑切入对应节庆乐章，本阵庭院（`camp`）保留独立曲目并在节庆日于乐句落拍轻缀神乐铃余韵。
- `CampAmbientAudio`（`scripts/views/camp/atmosphere/camp_ambient_audio.gd`）与 `ProceduralFoley`（`scripts/views/shared/audio/procedural_foley.gd`）：覆盖全部 12 项节日与岁时事件的专属环境点声库（`festival_*` 共 9 组程序化合成变体）与 `trigger_festival_burst(occasion_id)` 热闹度脉冲；`UIAudio.ritual_cue_for(occasion_id)` 按节日路由专属祈福仪式音效。
- `CampDock` 新增 `occasion_changed(festival_id, event_id)`、`scenery_audio_requested(kind)`（风铃轻掠反馈）与 `trigger_festival_celebration(occ_id)`；`CampFestivalDecor` 新增全 12 节日的 `draw_atmosphere_wash()` 大气染韵/地面光池倒影与 `draw_celebration_burst()` 4.5 秒祈福庆典演出；小悬浮窗通过 `GameWindowShell.update_floating()` 同步映射活跃节日微景。

### 小悬浮窗待办接口

`GameView._refresh_floating_reminders()` 在小悬浮窗可见时补取 `FloatingReminders.SNAPSHOT_DOMAINS` 声明的业务域，并将合并后的只读快照交给 `FloatingStatus.present_reminders(snapshot)`。`GameSnapshotBuilder` 按业务域构建和缓存快照，在输入变化后重新生成相应部分。远征的即时状态通过 `team_status_changed` 独立更新，由 `TeamStatus.kind()` 解析。

`FloatingReminders.collect(snapshot, defeated_teams)` 是待办统一查询接口，返回按优先顺序插入的 `Dictionary[String, String]`，键为稳定 ID，值为已格式化文案。结果随源状态更新，无独立存档。

| 优先顺序 | ID | 状态与维护方 |
| --- | --- | --- |
| 1 | `defeated` | `ExpeditionController` 转发队伍战斗快照变化，按 `TeamStatus.kind()` 统计战败队伍 |
| 2 | `achievements` | `achievements.pending_count`，由 `Achievements.build_snapshot()` 投影未领取奖励 |
| 3 | `festival_ritual` | `camp_hub.ritual_active` 与 `camp_hub.ritual_claimed`，由 `CampHub.snapshot()` 汇总营地节庆祈福待领状态 |
| 4 | `expansion` | `camp.action.available`，由 `GameModel.availability("camp")` 按扩建条件计算 |
| 5 | `neighbors` | `camp_npcs.has_attention`，由 `CampNpcs.snapshot()` 汇总可拜访、生辰、伴侣手作、佳节、心愿、委托与小传状态，按「生辰 > 伴侣手作 > 佳节待庆 > 邻里待访」动态呈现文案 |
| 6 | `metals` | `metals` 与 `metal_cap`，由营地生产及库存动作维护，快照提供现量与上限 |
| 7 | `caravan` | `camp_hub.caravan_active` 与 `caravan_offers[].bought`，由 `CampHub.snapshot()` 提供行商营业和购买状态 |
| 8 | `bag` | `bag.unseen_count`，由 `BagShop.snapshot_bag()` 汇总新物，查看后由行囊动作更新 |

视图只排版上述结果，将能放下的完整条目排在同一行。新增约定见[小悬浮窗待办规范](../../UI/README.md#小悬浮窗待办)。

## 美术：营地背景、设施

当前营地由可编辑场景组合，不再通过 `shell.nav[id].artwork` 动态替换建筑图。原来的四季单图交付约定属于早期方案，当前编辑入口见 [场景导航](../../../scenes/README.md) 与 [场景编辑](../../UI/scene-editing.md)。

| 接入点 | 输入／约定 |
| --- | --- |
| `shell.camp_dock.set_background(texture: Texture2D)` | 保留的静态背景纹理接口，不负责生成四季动画或布局 |
| `scenes/camp/camp_dock.tscn` | 各建筑的独立透明贴图、影子、牌匾与入口范围；在场景中编辑 |
| `scenes/camp/camp_scenery.tscn`、`camp_foreground.tscn` | 远景、树木、地面与前景景物 |
| 角色像素动画 | `CharacterLibrary` 读取 `assets/characters/gallery_catalog.json`，图片在 `assets/characters/` |
| 插画封面 | `assets/ui/cards/humans/` 与 `assets/ui/cards/monsters/`；角色对应关系与来源见各自 manifest |
| 材质与交互 | `scripts/views/camp/camp_*.gd`、`assets/camp/shaders/`；保留场景 Metadata 与固定点击区域 |
| 活态演出与案头互动 | `CampLivingFx`（`scripts/views/camp/atmosphere/camp_living_fx.gd`）统一承接桌面营地产出微粒、扩建/凯旋全村欢呼庆典、案头微互动（左键抚宠就地回应、点石灯/铁炉拨火、节庆点击天空放烟花/天灯/花雪）、黄昏 5 盏路灯自西向东点亮与 4 档营地成长景致；`CampDock.set_growth_progress(level, unlocked)` 与 `CampDock.trigger_milestone_celebration(kind)` 负责驱动 |

新增或移动素材前阅读 [素材整理规范](../../animation/assets.md)。运行图片和 Godot 动画定义分目录，建筑保持透明，图标动画不作用于建筑主体。

## 养成与数值

入口：`shell.actions`，实现位于 `scripts/controllers/game_actions.gd`。这是直接转发到玩法模块的底层入口；完整操作及保存流程使用 `shell.controller.perform(action, id)`。界面操作通过信号进入控制器；旅团上下阵通过拖放直接执行并保存，不弹二次确认，执行时仍重新校验。

| 接口 | 返回／约定 |
| --- | --- |
| `availability(action: String, id := "") -> Dictionary` | `{ok: bool, reason: String, cost: int}`，查询当前能否执行 |
| `perform(action: String, id := "") -> Dictionary` | 重新校验并调用模型，返回同一结构 |
| `action` | `upgrade` 升级、`recruit` 招募、`party` / `party_slot` 上下阵与调整站位、`forge` 强化、`camp` 扩建、`camp_decree` 本阵炉火施策、`breakthrough` 突破、`awaken` 觉醒、`spec` 专精、`talent` 天赋刷新、`lobby` 刷新来访者、`npc_interact` 营地邻里互动、`npc_welcome_ack` 确认邻里迎新、`bag_equip_keepsake` 随身佩带/卸下挚友信物、`bag_use` 使用行囊物品、`shop_*` 商铺采买/招货/寄售、`camp_caravan_buy` 集市限购兑换、`camp_festival_ritual` 岁时庭院礼仪互动、`forge_smelt` 熔炉转料、`forge_craft_inscription` 铸造刀铭、`forge_upgrade_inscription` 精锻刀铭、`forge_equip_inscription` / `forge_unequip_inscription` 佩卸刀铭、`forge_salvage_inscription` 熔毁返料、`forge_research` 工坊技艺、`forge_brew_oil` 熬制药油、`forge_apply_oil` 队伍涂油、`claim_achievement` 领取成就奖励、`claim_codex_milestone` 领取图鉴里程碑奖励 |
| `id` | 成员操作使用槽位 ID（`knight / ranger / cleric / mage / rogue / warden`，实际职业由槽位 `archetype` 决定）；`spec` 为 `槽位ID@专精ID`；`npc_interact` 为 `邻里ID@动作`（`greet / play / gift / favor / toast / lesson / rumor / charm / keepsake / wake / moment:<key> / venue:<venue_id>`，以及 `all@tea_party`、`all@dilemma:<pair_id>:<a\|b>`，兼容旧 `talk`）；`npc_welcome_ack` 为本阵解锁档位（`6 / 12 / 21 / 30`）；`bag_equip_keepsake` 为信物 ID（`ks_*`）；`camp_caravan_buy` 为货单槽位 ID（`supply / barter / curio`）；`camp_festival_ritual` 为节日/特别事件 ID；`camp_decree` 为施策 ID（`harvest / martial / talent`）；`lobby` 可选传偏好 ID（空字符串、`need_mat` 或六职业 ID）；`forge_smelt` 为 `源料@目标料@炉次`；`forge_equip_inscription` 为 `刀铭UID@成员ID`；`forge_apply_oil` 为 `药油ID@队伍索引`；`claim_achievement` 为成就 ID；`claim_codex_milestone` 为里程碑 ID；`camp` 不需要 ID |
| 配置与计算 | 原型数值在 `scripts/models/game_data.gd`；规则在 `scripts/models/game_model.gd` |

`cost` 是主要资源费用；营地同时消耗金币、木材和铁锭，完整条件由模型校验。界面不能直接改余额；模型通过 `changed` 刷新显示、通过 `message(text)` 发送反馈。

## 居所：多楼层大厅与卷宗抽屉

入口：`shell.view.pages.roster`（`scripts/views/residence/residence_page.gd`）、室内舞台 `hall_stage`（`scripts/views/residence/residence_hall_stage.gd`）与右侧卷宗抽屉 `refs.roster_browser`（`scripts/views/residence/roster_page.gd`）。完整视觉规范、交互契约与快照结构见 [居所设计规范与接口](../../UI/README.md#居所)。

| 接口／信号 | 方向 | 用途与约定 |
| --- | --- | --- |
| `ResidenceContract`（`scripts/contracts/residence_contract.gd`） | 公共契约 | `SLOTS_PER_FLOOR := 6`、`UNIFORM_HERO_ZOOM := 1.25`、`DRAWER_WIDTH_PX := 396.0`、`SOUND_*` / `VALID_SOUNDS` / `AUDIO_SPECS`（16 项居所音效）、`LIFE_STATE_*` / `EMOTE_*`（昼夜天气原地活态作息与无框像素意象）、`MOTION` 时序表及 `validate_hall_entry()` / `validate_stage_state()` |
| `pages.roster.present_hall(library, owned_entries, other_entries, selected_id, unlocked_floors, next_floor_camp)` / `present_npcs(full_snapshot)` | 视图协调 → 居所 | 默认仅展示已招募成员，按本阵解锁层数（`residence_floors_unlocked`，6 席/层：前排 4 + 后排素障子 2，矮前高后合照排阵）开放楼层与箱阶梯；空高楼层展示居中暖米和纸虚席签；一楼底部木质回廊（`ResidenceNeighbors`，`y=0.980..0.985`）同步展示巡游来访邻人且零遮挡前排铭牌与抽屉 |
| `pages.roster.set_environment(daylight, season, camp_level, moon_phase)` / `set_npc_environment(...)` / `handle_escape()` | 视图协调 → 居所 | 同步昼夜、四季窗景、建筑档位（1–39 映射 0–4 档）、月相与 `residence_actor_lit/shadow.gdshader` 2.5D 三点室内受光与帧同步剪影投地影；离页与隐藏窗口时 `_process()` 完全静默；`handle_escape()` 优先收起邻人就地菜单 |
| `hall_stage.character_clicked(visual_id)` / `empty_clicked` / `floor_changed(idx, total)` / `prop_interacted(kind)` / `feedback_audio_requested(kind)` | 居所舞台 → 视图协调 | 角色/脚下木札点选与二次点同人收抽屉、空白/右键收抽屉、仅手动切层（`last_floor_change_manual == true`）时自动收旧抽屉、器物（`lantern_sway / hearth_crackle / blade_ring / incense_chime`）与悬停/边界微音效（`UiAudio.play_residence()`） |
| `hall_stage.focus_visual(visual_id, animate)` / `go_to_floor(idx, animate, user_initiated)` / `get_stage_state()` / `play_level_up_effect(...)` / `play_forge_effect(...)` / `play_recruit_effect(...)` | 视图协调 → 居所舞台 | 自动跨层聚焦/庆祝传 `user_initiated = false` 保留当前展开抽屉；`0.23s` 淡滑切层并立即同步 `_layout_floor_actors()` 消除旧层残影；状态契约查询；原地三段弹性起跳与马善政书法特效、非循环演武动作轮换 |
| `roster_browser.present_growth(data, gold, camp_at_max)` / `set_drawer_open(open, animate)` / `set_growth_tab_silent(idx)` | 视图协调 → 卷宗抽屉 | 刷新 `Lv X/Y` 凹木印牌、折耳图标卷签（`档案 / 装备` + `0.13s` 淡入）、属性增量、三列天赋刻度条、装备展台（双层刀光 + 新铆钉闪耀）、本阵封顶直达条、隐藏窗安全长按连发 |
| `roster_browser.camp_expand_requested` / `forge_workshop_requested(member_id)` / `drawer_closed` / `tab_audio_requested(kind)` | 卷宗抽屉 → 视图协调 | 一键跳主殿扩建、锻造坊刀铭工位、收起抽屉（`drawer_close`）与专属和风音效（`drawer_open / drawer_close / paper / level_up / forge_anvil / recruit_seal / locked_thud`） |

## 锻造坊契约与接口

锻造坊跨模型、视图与音频三层的工位键、操作动作、工坊音效事件与快照结构校验统一收口于 `scripts/contracts/forge_contract.gd`（唯一契约真相源）；完整美术管线、四大工位与键鼠体验见 [锻造坊](../../UI/README.md#锻造坊)。

| 模块 | 接口 / 信号 | 方向与约定 |
| --- | --- | --- |
| `ForgeContract` (`scripts/contracts/forge_contract.gd`) | `VALID_STATIONS`、`VALID_ACTIONS`、`VALID_SOUNDS`、`SNAPSHOT_KEYS`、`UNLOCK_KEYS`、`GENZO_KEYS`、`SMELT_RATIO_KEYS`、`DOCTRINE_KEYS`、`EQUIP_TARGET_KEYS`、`TABLE_INTERFACE_METHODS`、`validate_snapshot(snap)` | 定义四工位（`smelt / inscriptions / doctrines / oils`）、10 项 `forge_*` 动作、20 类工坊与器物 Foley 音效事件、10 项近景台面统一方法契约及 `snapshot().forge` 完整不变量校验（禁含秘银、源藏折扣 `0..20%`、药油场次 `>= 3`、淬火天时布尔、6 铭刻/4 技艺/4 药油与成员立绘/铭刻键完整） |
| `ForgeWorkshop` (`scripts/models/workshop/forge_workshop.gd`) | `MAX_INSCRIPTIONS := 50`、`default_state`、`ensure_state`、`smelt_quote`、`inscription_cost`、`inscription_salvage_yield`、`doctrine_cost`、`oil_cost`、`combat_mods_for`、`member_inscription_snapshot`、`snapshot(model)` | 纯数据规则模型（零 `scripts/views/` 依赖）；承载 50 枚刀铭实体库（含 `equip_targets[].{team, visual_id, inscription_kind}` 队籍/立绘/佩戴铭刻投影、`recipes[].tier_effects` 三阶预览、`quench_weather` 淬火天时标记）、六系确定性转料、四线工坊技艺、双队胜场药油与铁匠源藏情谊金币折扣 |
| `ForgePage` (`scripts/views/forge/forge_page.gd`) | 信号：`forge_action_requested(action, payload)`、`bag_item_use_requested(item_id)`、`npc_interact_requested(npc_id, verb)`、`npc_codex_requested(npc_id)`、`npc_veranda_requested(npc_id)`、`camp_expand_requested`、`camp_requested`、`sound_requested(kind)`、`station_changed(station_key)`；方法：`render / present / present_snapshot / snapshot_domains`、`open_station(key, focus_member, target_mat)`、`open_smelt_for(mat)`、`open_inscriptions_for(member_id)`、`close_drawer()`、`step_station(dir)`、`handle_escape()`、`handle_confirm()`、`handle_shortcut(event, viewport)`、`is_drawer_open()`、`set_motion_enabled(enabled)`、`set_environment / apply_environment_context / set_npc_environment`、`show_npc_result(result)` | `1120 × 700` 无顶栏锻造坊主视图（全景工坊 ⇄ 4 座全幅近景器物台面）；未解锁工位由全幅拦截遮罩覆盖防穿透点击；经 `_has_blocking_overlay()` 统一协调子浮层快捷键与滚轮让行；`station_changed` 驱动 `CampAmbientAudio.set_forge_station()` 分工位调制炉火与铜釜环境声；铁匠源藏复用统一 `CampNpcQuickMenu`（含檐廊同游跳转）；全工坊控件声明 `ui_custom_audio = true` 杜绝双响 |
| `ForgeCloseupBase` / `ForgeAnvilTable` / `ForgeCloseupTables` / `ForgeScrollBlueprint` / `ForgeRosterWall` (`scripts/views/forge/forge_{closeup_base,anvil_table,closeup_tables,scroll_blueprint,roster_wall}.gd`) | 统一公开接口：`present_state(data)`、`get_primary_control()`、`get_cost_row()`、`get_output_label()`、`get_salvage_control()`、`set_daylight(dl)`、`set_motion_enabled(enabled)`、`has_blocking_overlay()`、`handle_escape()`、`reset_transient_state()`；`ForgeAnvilTable` 扩展：`is_salvage_armed()`、`is_quench_weather_active()`、`is_roster_book_open()`、`open_roster_book() / close_roster_book()`、`set_equip_targets_preview(targets)`、`set_roster_book_filter(squad, job, query)`、`get_crest_rail_state()`；`ForgeRosterWall.hero_portrait(visual_id, job_id)` / `clear_cache()`（已注册 `CacheRegistry`） | 四座 `1120 × 700` 沉浸器物台面（熔炉 / 刀铭铁砧含 50 枚刃架、三阶图谱预览、淬火天时与 4 列像素立绘兵阁悬札名牌墙 / 双折百炼秘传器谱与四幅动态器图 / 药油红铜大釜），统一挂载 `forge_closeup.gdshader` 与 `6 px` 抗震屏出血，严格遵循 1:1 注册图标与 `GameText.forge_ui()` 文案单源，零跨类私有字段访问 |
| `ForgeWorkshopStage` (`scripts/views/forge/forge_workshop_stage.gd`) | 信号：`station_clicked(key)`、`genzo_clicked`、`empty_clicked`、`feedback_audio_requested(kind)`；方法：`apply_snapshot(forge)`、`set_zoom_focus(key, t)`、`set_drawer_focus(key, width)`、`trigger_fx(key)`、`set_environment(...)`、`set_motion_enabled(enabled)`、`genzo_anchor_pos()`、`set_quick_menu_open(open)`、`show_genzo_bubble(...)` | 全幅 `560 × 350 × 2×` 锻造坊全景舞台 + 实时 GPU 光影（`forge_interior.gdshader`）+ 镜头锚点推近过渡 + 3× `NEAREST` 铁匠源藏（含头顶气泡与奖励浮字）+ 渐显悬停杉木名札 + 分工位粒子 |
| `UiAudio` (`scripts/views/shared/audio/ui_audio.gd`) | `FORGE_VOLUME_DB`、`play_forge(kind: String)` | 集中管理 20 类工坊程序化器物音效（含玉钢非谐波钢砧 `forge_anvil` 及新增 `bellows_draw / molten_pour / quench_hiss / cork_pop / oil_pour` 5 类近景 Foley，全量 `_smooth_edges` 消爆音） |

## 本阵：活态庭院、五厅室内与跨系统中枢

入口：`shell.view.pages.camp`（`scripts/views/camp/camp_management.gd`），统筹庭院舞台（`camp_overview_art.gd` / `camp_estate_backdrop.gd`）、跨系统中枢契约与规则（`scripts/contracts/camp_contract.gd` + `scripts/models/camp/camp_hub.gd`）、闲暇串门队员（`camp_courtyard_heroes.gd`）、专属器物按钮渲染（`camp_craft_buttons.gd`）与五间子厅（主殿扩建卷轴、`camp_storehouse_stage.gd`、`recruit_teahouse_stage.gd` + `camp_recruit_dossier.gd`、`camp_npc_panel.gd` + `camp_neighbor_dossier.gd`、`shop_page.gd` 商铺含整合的行商特惠摊）。完整视觉规范、交互契约与各子模块 API 见 [本阵设计与接口](../../UI/README.md#本阵)。

| 接口／信号 | 方向 | 用途与约定 |
| --- | --- | --- |
| `CampContract` (`scripts/contracts/camp_contract.gd`) & `CampHub` (`scripts/models/camp/camp_hub.gd`) | 契约与模型 | 定义本阵五厅枚举（`store / expansion / visitors / neighbors / shop`）、行商特惠（`camp_caravan_buy`，整合至商铺第 4 工位，每日确定性 3 笔限购 `supply / barter / curio`）、11 项岁时庭院礼仪（`camp_festival_ritual`，每日首点领奖、复点重放庆典）、主殿「炉火施策」（`camp_decree`，`harvest / martial / talent` 三选一免费切换，默认 `harvest` 兼容旧 v16 存档）、闲暇串门队员、远征战利品序号与 `validate_hub_snapshot()` 契约校验 |
| `pages.camp.present(snapshot)` / `present_materials(snapshot)` / `present_courtyard_visitors(rows)` / `update_progress(progress)` / `set_offline_reward(reward)` | 视图协调 → 本阵 | 单向刷新庭院、主殿自适应卷轴、库房 8 货格、来访者与闲暇队员站位、竹筒水漏进度、商铺与离线账簿（天幕零多余浮钮，只读快照，不改模型不写盘） |
| `pages.camp.set_environment(...)` / `set_npc_env_context(dl, env, season)` / `set_occasion(fest, ev, term_decor)` / `set_growth_progress(level, unlocked)` / `trigger_festival_celebration(occasion_id)` / `set_motion_enabled(enabled)` | 视图协调 → 本阵 | 同步昼夜、四季天气、NPC 节气上下文、节庆天幕色罩与 4.5 秒庭院庆典演出、4 档成长景致（石灯/朱红锦幡/檐饰）与减少动态开关至庭院天幕、邻里、五间子厅（含嵌入商铺）与闲暇队员 |
| `pages.camp.open_drawer(tab, instant)` / `toggle_drawer(tab)` / `open_neighbor(npc_id, instant)` / `open_shop_station(station, instant)` / `bind_shop_panel(panel)` / `handle_escape()` | 视图协调 ↔ 本阵 | 在庭院（`""`）与五厅（`"store" / "expansion" / "visitors" / "neighbors" / "shop"`）间以统一障子门与五枚图标挂札顶栏（`庭院` + `库房·主殿·招贤·邻里·商铺`）流转；`Q / E` 五厅轮切、`←/→` 或 `A/D` 切厅内工位/来客/邻里，`Esc` 与右键按「转场 → 庭院浮层/子抽屉/账簿/折帖/铃子小茶托 → 庭院」逐层返回 |
| `pages.camp.apply_npc_feedback(result)` / `step_teahouse_candidate(dir)` / `neighbors_panel.step_neighbor(dir)` | 视图协调 / 输入 → 子厅 | 播放邻里互动气泡/特效与键盘左右轮切来客或邻里 |
| `pages.camp.recruit_requested(hero_id)` / `npc_interact_requested(npc_id, verb)` / `npc_codex_requested(npc_id)` / `festival_ritual_requested(occasion_id)` / `forge_smelt_requested(mat_id)` / `sound_requested(kind)` | 本阵 → 视图协调 | 提交招募、邻里互动、节庆祈福、库房账簿直达熔炉与程序化微音效请求（行商兑换统一经 `ShopPage.shop_action_requested("camp_caravan_buy", ...)`） |

## 营地邻里与挚友信物契约与接口

营地邻里系统的动作名、22 项互动动词、9 处场所（含商铺与锻造坊）、三进茶亭、21 件非矩形实体器物与 `snapshot().camp_npcs` 快照结构校验统一收口于 `scripts/contracts/camp_npc_contract.gd`（唯一契约真相源）；完整 36 位邻里名录、作息矩阵、22 对社交抉择、54 件小物/节庆物品、21 位适龄情缘、36 人营历生辰、12×3 个人羁绊小传、36 件满级信物与存档规范见 [营地邻里、活态小人与挚友信物](../../gameplay/CAMP_NPCS.md)，行囊「小物/信物」联动见 [行囊与商铺](../../UI/README.md#行囊)。

| 模块 | 接口 / 信号 | 方向与约定 |
| --- | --- | --- |
| `CampNpcContract` (`scripts/contracts/camp_npc_contract.gd`) | `VALID_ACTIONS`、`VALID_VERBS`（22 动词，含 `birthday / story`）、`VALID_VENUES`、`VERANDA_WING_NAMES`、`VALID_ARTIFACTS`（21 器物，含 `birthday_mochi / story_scroll`）、`TOTAL_NPCS := 36`、`MAX_EQUIPPED_KEEPSAKES := 3`、`format_interact_id / format_venue_verb / format_moment_verb / format_dilemma_verb / format_festival_verb / format_date_verb / format_story_verb`、`validate_snapshot(snap)` | 统一定义 `npc_interact / npc_welcome_ack / bag_equip_keepsake` 协议、9 处互动场所（含 `shop` 与 `forge`）与 `snapshot().camp_npcs` 全量 4.0–6.0 计数、茶兴守恒及信物佩带不变量校验 |
| `CampNpcs` (`scripts/models/neighbors/camp_npcs.gd` + `camp_npc_roster_ext.gd`) | `NPCS`、`npc_of(id)`、`is_known(id)`、`is_unlocked(id, camp)`、`bond_level_for(pts)`、`current_schedule_for(id, env, dl)`、`venue_cast(venue_id, camp, env, dl)`、`action_cost_items(id, verb, snap)`、`action_plain_ui(id, verb, snap, venue_id, env)`、`active_festival_id(env, snap)`、`owned_bag_gifts(snap, npc_id, env)`、`faction_blessings(state)`、`active_charm(state, day)`、`active_dilemmas_in_venue(...)`、`pending_welcome_tier(state, camp)`、`tea_spirit_max / remaining`、`is_verb_unlocked(verb, lvl)`、`reward_mult_for(verb, lvl)`、`record_news(state, kind, day)` / `news_today(state, day)`、`contextual_line(id, env, verb, idx, lvl, day, news)` / `feedback_line(result, env)`、`snapshot(state, camp, day, env)` | 纯数据模型（零 `scripts/views/` 依赖，NPC 与信物均 O(1) 索引）；驱动 36 位具名邻里零分身调度、茶兴节律、情谊分级解锁（Lv 1 同游/对酌 / Lv 2 请教 / Lv 3 心动约会 / Lv 4 成婚与回礼翻倍）、三档语气对白与营中大事贺词、22 对社交抉择、茶案/小茶托统一送礼排序（保护已锁与独件陈设）、4 派系常驻赋能与每日送行御守 |
| `CampNpcKeepsakes` (`scripts/models/neighbors/camp_npc_keepsakes.gd`) | `KEEPSAKES`（36 件）、`keepsake_of_npc(npc_id)`、`keepsake_of_id(ks_id)`、`is_known`、`owned_ids`、`equipped_ids`、`is_owned`、`is_npc_claimed`、`is_equipped`、`can_claim_for(state, npc_id, lvl)`、`total_bonuses(state)`、`active_bonus_summary(state)` | 纯数据模型；管理 Lv 5 满级 0 代价信物领取判定、3 槽佩带上限、收录常驻 + 随身佩带双层轻松挂机加成（接入 `GameModel` 与 `BagShop`，带零套利软上限）与实时生效总加成摘要 |
| `CampNpcTrinkets` (`scripts/models/neighbors/camp_npc_trinkets.gd`) / `CampNpcRomance` (`camp_npc_romance.gd`) / `CampNpcFestivals` (`camp_npc_festivals.gd`) | `Trinkets.item_def / is_trinket_id / is_festival_item / festival_item_for / roll_interaction_drop / evaluate_regift / clear_cache`；`Romance.is_romanceable / can_date / resolve_date_choice / can_marry / spouse_bonuses / spouse_bonus_summary`；`Festivals.is_known_festival / festival_spec / festival_name / festival_item_id / festival_party_caption / festival_line_for / stroll_spec_of` | 纯数据规则模块（零循环依赖）；分别承载 54 件小物/节庆物品的掉落转赠（接入 `CacheRegistry`）、21 位适龄邻里情缘约会与三派伴侣双人羁绊、12 大节庆实时名称（读自 `Glossary.OCCASIONS`）与全 36 位邻里「结伴同游」库 |
| `CampNpcQuickMenu` (`scripts/views/camp/neighbors/camp_npc_quick_menu.gd`) / `CampNpcDilemmaTray` (`camp_npc_dilemma_tray.gd`) / `CampNpcDateTray` (`camp_npc_date_tray.gd`) / `CampWeddingCeremony` (`camp_wedding_ceremony.gd`) | 信号：`interact_requested(npc_id, verb)`、`codex_jump_requested(npc_id)`、`cycle_requested(dir)`、`closed` / `choice_selected(...)` / `dismissed`；方法：`open_near(..., perk_badge)`、`refresh_if_open(..., perk_badge)`、`set_perk_badge(text)`、`close_menu()`、`open_for(npc_id)`、`begin_wedding(npc_id, summary)`、`handle_escape()`、`set_motion_enabled(enabled)` | 全 6 处漫游建筑 + 商铺铃子 + 锻造坊源藏统一复用的就地漆木小茶托（含节庆提灯与送礼小物，多器物自适应宽度）、双人评理托盘、三选一约会折帖与和风祝言成婚演出 |
| `CampNeighborsStage` (`scripts/views/camp/neighbors/camp_neighbors_stage.gd`) / `CampNeighborDossier` (`camp_neighbor_dossier.gd`) / `CampNpcPanel` (`camp_npc_panel.gd`) | 信号：`npc_clicked(id)`、`empty_clicked`、`wing_changed(idx)`、`interact_requested(id, verb)`、`codex_jump_requested(id)`；方法：`step_wing(dir, animate)`、`can_slide_left() / can_slide_right()`、`select_npc(id, animate)`、`present_neighbor(snap, id, env, dl)`、`apply_interaction_feedback(result)` | 三进实景障子拉门茶亭（`前廊茶席 ↔ 花庭别苑 ↔ 坊肆檐廊`，0.25s 合拉转场）与底部升起素面漆木茶案 19 件实体器物台（含节庆提灯、结伴同游、直挂送礼小物与情缘交互） |
| `CampWelcomeCeremony` (`camp_welcome_ceremony.gd`) / `CampVenueNeighbors` (`camp_venue_neighbors.gd`) / `CampVillagers` (`camp_villagers.gd`) | `CampWelcomeCeremony.begin_ceremony(tier, npc_ids)` / `handle_escape()`；`CampVenueNeighbors.configure(venue_id)` / `present(snap)` / `set_environment(dl, env)`；`CampVillagers.pick_npc_at(pos)` / `show_speech_bubble(id, line)` / `trigger_tier_welcome(ids)` | 营地 Lv 6/12/21/30 首次归庭迎新演出、各建筑实时漫游邻里与桌面营地条活态小人（`MOUSE_FILTER_IGNORE`） |
| `CampTeaArtifacts` (`camp_tea_artifacts.gd`) / `keepsake_icons.gd` / `trinket_icons.gd` | `CampTeaArtifacts.get_texture(kind, variant)` / `get_cost_icon(kind)` / `draw_action_slip(...)` / `draw_tea_spirit_beads(...)`；`assets/icons/keepsakes/provider.json`（36 信物）与 `assets/icons/items/provider.json`（55 小物/节庆物品/同心结）均经 `UIIcons.item_at()` / `ItemIcons` 统一取图 | 19 件非矩形物理器物 + 行动浮签 + 青瓷茶兴珠绘制，及全 91 枚程序绘制 `32×32` 近邻像素图标（已注册 `CacheRegistry` 与共享图标目录） |

## 功绩阁与成就契约

功绩阁跨模型、视图与音频三层的常量、状态机与快照结构统一收口于 `scripts/contracts/achievement_contract.gd`（唯一契约真相源）；玩法规则见 [成就系统](../../gameplay/ACHIEVEMENTS.md)，视觉与交互见 [功绩阁界面与美术](../../UI/README.md#功绩阁)。

### 1. 契约枚举与常量（`scripts/contracts/achievement_contract.gd`）

| 符号 | 定义 | 用途 |
| --- | --- | --- |
| `STAGE_ALL` / `STAGE_CAMP` / `STAGE_TRAINING` / `STAGE_JOURNEY` / `STAGE_SEASONS` / `STAGE_SECRET` | `0 / 1 / 2 / 3 / 5 / 4`（导航序 `VALID_STAGES`、条目阶段集 `ROW_STAGES`） | 阶段筛选与分类木札页签 ID |
| `PlaqueState` | `IN_PROGRESS`、`PENDING`、`BLOCKED`、`CLAIMED`、`MASKED` | 绘马牌唯一五态生命周期枚举 |
| `SOUND_*` | `ema_hover`、`ema_tap`、`ema_blind_tap`、`focus_tick`、`claim_celebrate`、`claim_secret`、`milestone_chime`、`locked_thud`（集合 `VALID_SOUNDS`） | `AchievementPage.sound_requested` 事件名与 `UiAudio.play_achievement()` 键 |
| `resolve_plaque_state(...)` / `is_state_unlocked(s)` / `is_state_actionable(s)` | 静态纯函数 | 由布尔状态推导 `PlaqueState` 并判断解锁 / 可直接领奖 |
| `make_row(...)` / `make_snapshot(...)` / `validate_snapshot(snap)` | 静态纯函数 | 构造规范化行与快照，或在测试中逐项断言契约完整性（通过返回空数组） |

### 2. `snapshot().achievements` 结构

顶层字段（`SNAPSHOT_KEYS`）：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `rows` | `Array[Dictionary]` | 全部 62 条规范化成就行，顺序与 `GameData.ACHIEVEMENTS` 一致 |
| `stages` | `Array[Dictionary]` | 阶段元信息副本（`{id, name, note}`） |
| `unlocked` / `total` | `int` | 公开成就已解锁数 / 公开成就总数（42）；不含秘闻 |
| `secret_unlocked` / `secret_total` | `int` | 秘闻已发现数 / 秘闻总数（20）；这两项数值保留在快照内，功绩阁分类标题只显示「秘闻」 |
| `pending_count` | `int` | 当前已解锁且待领取的条目数 |

单行字段（`ROW_KEYS`，共 14 项）：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` / `name` / `desc` | `String` | 成就 ID、标题与描述；`MASKED` 态强制覆写为 `？？？` 与 `做到之后才会显现` |
| `stage` | `int` | 所属阶段（`ROW_STAGES`：`1 / 2 / 3 / 5 / 4`） |
| `secret` | `bool` | 是否为隐藏秘闻（替代旧版 `hidden` 行键） |
| `unlocked` | `bool` | 是否已永久解锁（替代旧版 `done` 行键） |
| `pending` / `claimed` | `bool` | 是否待领取 / 是否已领取（`pending` 与 `claimed` 互斥，且仅当 `unlocked == true` 时可为真） |
| `state` | `int`（`PlaqueState`） | 该行对应的唯一五态值，由 `resolve_plaque_state()` 确定 |
| `progress` / `goal` | `int` | 当前进度（截断至 `0..goal`，`MASKED` 强制为 `0`）与目标值（`>= 1`） |
| `reward` / `reward_text` | `Dictionary` / `String` | 奖励字典副本与可读文案；`MASKED` 态强制为 `{}` 与 `""` |
| `claim_reason` | `String` | 恒存在；仅当 `pending == true` 且当前不可领取（如秘银库存已满）时为非空阻断原因，其余情况为 `""` |

### 3. 模型与历法分层边界

| 模块 | 公开静态方法 / 职责 | 分层约束 |
| --- | --- | --- |
| `scripts/models/achievements.gd` | `catalog()`、`stages()`、`entry_of(id)`、`is_secret(id)`、`evaluate(state)`、`build_snapshot(state, pending_ids, claim_reason_fn)`、`newly_unlocked(state, already)`、`reward_of(id)`、`reward_text(id)`、`reward_label(reward)`、`stage_info(stage)`、`is_known(id)`、`name_of(id)` | 严禁 `preload` 或依赖任何 `scripts/views/` 脚本；天气/节假日/事件计数内置确定性缓存 |
| `scripts/models/camp/camp_calendar_model.gd` | 纯确定性历法、17 种天气、24 节气、节假日、特殊事件与月相计算 | 供 `achievements.gd` 与其他模型直接引用 |
| `scripts/views/camp/atmosphere/camp_calendar.gd` | `extends "res://scripts/models/camp/camp_calendar_model.gd"` | 视图侧兼容薄导出层，不复制历法算法 |

### 4. 视图与音频严格接口

| 组件 | 接口 / 信号 | 约定 |
| --- | --- | --- |
| `AchievementPage` (`scripts/views/codex/achievement_page.gd`) | 信号：`claim_requested(id)`、`sound_requested(kind)`、`npc_interact_requested(npc_id, verb)`、`npc_codex_requested(npc_id)`、`npc_veranda_requested(npc_id)`；方法：`render(data)`、`reset_session()`、`select_stage(id, interactive)`、`show_pending_reward(cycle)`、`focus_default_card(prefer_pending)`、`set_environment(daylight)`、`set_shrine_theme(enabled)`、`set_motion_enabled(enabled)`、`present_npcs(snapshot)`、`set_npc_environment(daylight, env)`、`apply_npc_feedback(result)`、`handle_escape()`、`get_selected_stage()`、`has_pending_rewards()` | 由 `GameView` 调用；切页与会话重置（`prepare_session_reset`）自动清场瞬态特效、防重领并收起檐廊邻里菜单 |
| `AchievementCard` (`scripts/views/codex/achievement_card.gd`) | `apply_state(next_state: int, is_secret := false)`、`set_grain_variant(variant: int)`；查询：`is_unlocked()`、`is_masked()`、`is_pending()`、`is_claim_blocked()`、`is_claimed()`、`is_actionable()`；动效：`play_reveal()`、`play_claim_animation()`、`play_wake_sway()`、`play_tap_sway()`、`play_locked_shake()` | 已移除旧版多布尔 `set_earned(...)` 及零散状态布尔字段，复用单个 `EmaPlaqueStyleBox` 并统一读取 `plaque_state` |
| `AchievementBadge` (`scripts/views/codex/achievement_badge.gd`) | `apply_state(id: String, next_state: int, is_secret := false)`；查询：`is_unlocked()`、`is_masked()`；动效：`set_hovered(active)`、`set_motion_enabled(enabled)`、`celebrate()` | 已移除旧版 `configure(id, done, hidden)` 与 `unlocked` 属性 |
| `UiAudio` (`scripts/views/shared/audio/ui_audio.gd`) | `ACHIEVEMENT_VOLUME_DB`、`play_achievement(kind: String)` | 集中管理 8 种功绩阁音效音量，由 `GameView` 响应 `sound_requested` 直接转发 |

## 图鉴契约与接口

图鉴跨模型、视图与音频三层的分卷、状态、音效事件与快照校验统一收口于 `scripts/contracts/codex_contract.gd`（唯一契约真相源）；完整装帧规范、微物理与音效矩阵见 [图鉴设计规范与接口契约](../../UI/README.md#图鉴)。

| 模块 | 接口 / 信号 | 方向与约定 |
| --- | --- | --- |
| `CodexContract` (`scripts/contracts/codex_contract.gd`) | `VALID_VOLUMES`、`DATA_VOLUMES`、`VALID_STATES`、`VALID_SOUNDS`、`validate_snapshot(snap)` | 定义六卷（`monsters / humans / neighbors / items / regions / almanac`）、条目/器物/地域三阶探索态、固定书房音效及由 `is_valid_sound()` 校验的动态招式键及 `snapshot().codex` 结构与计数不变量校验 |
| `Codex` (`scripts/models/codex/codex.gd`) | `encounter_catalog()`、`playable_monster_ids()`、`boss_monster_ids()`、`playable_human_ids()`、`playable_neighbor_ids()`、`stage_monster_entries(idx)`、`sync_from_progress(state)`、`record_monster_seen / defeated`、`record_human_recruited`、`record_neighbor_met`、`snapshot(state)` | 纯数据模型，严禁依赖任何 `scripts/views/` 脚本；收录赏金由功绩阁呈现 |
| `GameView` (`scripts/views/shared/shell/game_view.gd`) | `open_codex_entry(volume, visual_id)`、`open_codex_almanac(sub_filter)` | 供远征战帖、战斗结算、居所传记、本阵邻里与历书直达图鉴 |
| `CodexPage` (`scripts/views/codex/codex_page.gd`) | 信号：`roster_inspect_requested(member_id)`、`neighbor_visit_requested(npc_id)`、`expedition_stage_requested(stage_id)`、`sound_requested(kind)`；方法：`render(presentation)`、`play_book_open()`、`set_environment(daylight)`、`set_climate_chronicle(chronicle)`、`set_current_solar_term(term_name)`、`set_motion_enabled(enabled)`、`open_entry(...)`、`open_almanac_chronicle(...)`、`handle_escape()`、`handle_shortcut(event, viewport)` | 常驻对开和装《图鉴》主视图（书帧与御朱印折本分别委托 `codex_book_chrome.gd` / `codex_almanac_spread.gd`）；支持出没关直达选关（不开战）与防抖滚轮翻页 |
| `CodexCard` / `CodexHabitat` | `CodexCard.configure(...)` / `set_selected` / `set_motion_enabled`；`CodexHabitat.configure(...)` / `set_daylight` / `pulse_signature` / `card_texture(...)` | 三阶纸本贴画标本片与 `TEXTURE_FILTER_NEAREST` 实景像素拼贴栖境 |
| `UiAudio` (`scripts/views/shared/audio/ui_audio.gd`) | `CODEX_VOLUME_DB`、`play_codex(kind: String)` | 路由图鉴书房与角色演武的程序化音效（含 `book_open / volume_turn / page_flip / ink_brush`），悬停全程静音 |

## 历书与天象契约

历书跨历法模型、视图、桌面条与音频的常量、视图模式、音效事件及数据结构校验统一收口于 `scripts/contracts/almanac_contract.gd`（唯一契约真相源）；完整装帧规范、零跳动顶底栏布局与键鼠交互矩阵见 [历书设计与接口规范](../../UI/README.md#历书)，天气与四季规则见 [营地天气与四季](../../gameplay/CAMP_WEATHER.md)。

| 模块 | 接口 / 信号 | 方向与约定 |
| --- | --- | --- |
| `AlmanacContract` (`scripts/contracts/almanac_contract.gd`) | `VIEW_CALENDAR / VIEW_FORECAST`、`VALID_VIEW_MODES`、`VALID_PRAYER_MODES`、`SYNOPTIC_SPELLS_COUNT`、`CHRONICLE_KEYS`、`VALID_OCCASION_KINDS`、`VALID_SOUNDS`、`CONDITIONS_KEYS`、`BLESSING_KEYS`、`is_valid_prayer_mode(m)`、`normalize_chronicle(raw)`、`validate_chronicle(c)`、`validate_blessing(b)`、`validate_conditions(cond)` | 定义月历/预报双视图、晴天娃娃三态、5 大多日锋面、岁时纪事四桶归一化（`phenomena / spells / terms / occasions`）、纯正向天时增益（`>= 1.0x`）与 `conditions` 结构校验 |
| `CampCalendarModel` (`scripts/models/camp/camp_calendar_model.gd`) / `CampCalendar` (`scripts/views/camp/atmosphere/camp_calendar.gd`) | `date_dict`、`format_date`、`solar_term_at`、`moon_phase_at`、`celestial_at`、`daylight_at_minute`、`phenomena_at`、`daily_phenomenon_windows`、`camp_festival_at`、`camp_special_event_at`、`real_world_festival_for_date`、`synoptic_spell_at`、`set_weather_prayer`、`clear_expired_prayer`、`weather_prayer_state`、`restore_weather_prayer`、`climate_blessing_at`、`conditions`、`daily_temperature_bounds`、`hourly_temperature_curve`、`context_of`、`weather_category_for`、`is_quench_weather`、`weather_resonance_matched`、`expedition_weather_bonus`、`vista_atmosphere`、`daily_conditions_light` | 纯确定性 120 日营历与跨系统气候联动单源入口（四季 × 30 日、24 节气、17 种天气、5 大多日锋面季候期、8 大节假日、4 类周期事件、明日晴天娃娃祈天微调、锻造淬火与远征天时战利判定、画窗大气参数派生）；模型层零 `scripts/views/` 依赖，`camp_calendar.gd` 仅作视图侧薄继承导出 |
| `AlmanacPage` (`scripts/views/camp/almanac/almanac_page.gd`) | 信号：`page_turned(kind)`、`codex_chronicle_requested(sub_filter)`、`weather_prayer_toggled(mode)`；方法：`bind_window(...)`、`present(...)`、`play_book_open()`、`show_today(animate := true)`、`select_day(day_num, animate)`、`set_view_mode(mode, animate)`、`set_motion_enabled(enabled)`、`set_chronicle_open(open)`、`handle_shortcut(event, viewport)`、`handle_escape()` | 由 `GameView` 强契约调用（开页静默 `show_today(false)` 后播 `play_book_open()`）；支持防跳动锚位顶栏、底左季汇/节庆直达、多日锋面连续色带、顶栏晴天娃娃祈天钮、24h 曲线悬停轻拂、翻季左右页智能联动、阻尼书签/双页淡入与全页右键快捷返回 |
| `AlmanacArt` (`scripts/views/camp/almanac/almanac_art.gd`) / `SeasonalSlipToast` (`scripts/views/shared/widgets/seasonal_slip_toast.gd`) / `WindowMode` (`scripts/views/shared/shell/window_mode.gd`) / `CampTactileFx` (`scripts/views/camp/atmosphere/camp_tactile_fx.gd`) | `AlmanacVistaWindow`、`AlmanacThermalCurve`（信号 `scrub_hour_changed(hour)` / `scrub_changed(active, min, pinned)`，方法 `set_phenomena_windows` / `pin_minute` / `unpin`）、`AlmanacCraftButtonBox`、`teru_bozu_icon_texture`、`calendar_icon_texture(id)`、`spell_stamp_texture`、`solar_term_stamp_texture`、`distant_cloud_watermark_texture`、`hanko_today_texture`、`phenomenon_stamp_texture`、`occasion_stamp_texture`、`moon_phase_icon_texture`；`SeasonalSlipToast.present_slip(..., context)` / `dismiss(...)`；`WindowMode.sync_showcase()`；`CampTactileFx.brush_at(...)` / `set_motion_enabled(...)` | 承载 2× `NEAREST` 浮世绘风物窗、24h 水墨曲线、浅色桧木和纸拟物按钮、独立无焦透明 `SeasonalShowcaseWindow` 居中立绘告知卡（详见 [天象告知窗与观天排版规范](../../UI/README.md#天象)）及桌面 100% 静音微互动 |
| `UiAudio` / `CampAmbientAudio` | `UiAudio.ALMANAC_VOLUME_DB`、`play_almanac(kind)`；`CampAmbientAudio.set_conditions(...)` / `target_levels()` | 响应 `AlmanacContract.VALID_SOUNDS` 全部 8 类书房拟音（`book_open / month / day / seal / ink_brush / focus_tick / curve_tick / boundary`）；桌面营地条按实时天气、风力、季节、气温、昼夜与节庆驱动 7 层零外部素材自然白噪音 |

## 居所契约与接口

居所跨舞台布局、2.5D 室内光影、右侧卷宗、昼夜活态与 16 组程序化拟音的常量与校验统一收口于 `scripts/contracts/residence_contract.gd`（唯一契约真相源）；完整画布几何、排版规范、图标表面适配与动效矩阵见 [居所界面设计、排版规范与接口契约](../../UI/README.md#居所)。

| 模块 | 接口 / 信号 | 方向与约定 |
| --- | --- | --- |
| `ResidenceContract` (`scripts/contracts/residence_contract.gd`) | `SLOTS_PER_FLOOR`、`UNIFORM_HERO_ZOOM`、`DRAWER_WIDTH_PX`、`BACK_ROW_NY / FRONT_ROW_NY / SINGLE_ROW_NY`、`NAMEPLATE_MIN_FONT_PX`、`VALID_SOUNDS`（16 项）、`AUDIO_SPECS`、`MOTION`、`VALID_LIFE_STATES`、`VALID_EMOTES`、`make_hall_entry`、`validate_hall_entry`、`validate_stage_state` | 定义每层 6 席双排纵深、铭牌 `>= 10 px` 字号底线、16 组拟音规格与昼夜生活态合法集合 |
| `ResidencePage` (`scripts/views/residence/residence_page.gd`) | 信号：`action_requested(action, id)`、`visual_shortcut_requested(id)`、`sound_requested(kind)`（经 `PageRegistry` 注册 `AudioService.DOMAIN_RESIDENCE`）、`npc_{interact,codex,veranda}_requested`；方法：`snapshot_domains()`（`["common", "roster", "bag", "neighbors"]`）、`present_snapshot`、`apply_environment_context`、`set_npc_motion_enabled`、`handle_escape`、`handle_shortcut`、`finish_session_reset` | 由 `GameView` 与 `PageRegistry` 统一管理生命周期、气候环境与音效域路由，与远征编队严格解耦 |
| `ResidenceHallStage` (`scripts/views/residence/residence_hall_stage.gd`) | `present_roster`、`go_to_floor`、`focus_visual`、`set_drawer_transition / inset`、`play_reaction`、`play_{level_up,forge,recruit}_effect`、`ordered_floor_visuals`、`actor_nameplate_rects`、`wall_plaque_rect`、`get_stage_state`、`trigger_life_beat`、`wake_visual`、`get_actor_life_state`、`active_life_emote_count` | 承载 560×350 2× `NEAREST` 多楼层室内、真比例立绘、2.5D 光影/轮廓影与零自动音频原地生活态 |
| `RosterPage` / `RosterPagePresenter` | `set_drawer_open`、`set_growth_tab_silent`、`present_growth`、`pulse_action_button`、`nudge_blocked_action`；`refresh_roster`、`refresh_details`、`refresh_equipment`、`bind_availability` | 承载 396 px 单层胡桃木和纸卷宗、档案/装备折耳木签、洗髓符、战技条、资材短缺悬停与长按连点加速 |
| `ResidenceInteriorArt` / `WeaponForgeArt` | `get_room_texture(floor, tier, db, season, stairs, moon_phase)`、`clear_cache()`；`present(visual_id, job, level, cap, mat)`、`_classify(visual_id, job)` | 室内四季昼夜月相合成（含 1F/2F/3F 室外窗景）与覆盖 50 名同伴的 8 系 4 阶像素武器展台 |
| `UiAudio` (`scripts/views/shared/audio/ui_audio.gd`) | `RESIDENCE_VOLUME_DB`、`play_residence(kind: String)` | 响应 `ResidenceContract.VALID_SOUNDS` 全部 16 组居所程序化拟音，经 `AudioService.DOMAIN_RESIDENCE` 统一调度 |

## 统一术语与文案契约（`Glossary` / `CopyFormat` / `CopyCatalog`）

模型与视图共用以下语言接口。
- `scripts/contracts/glossary.gd`：统一术语读取与解析接口。公共词条和淘汰词来自 [terms.json](../../../data/terms.json)，实体正式名来自其业务记录。脚本按 ID 读取，模板用 `[[term:类别/ID]]`。
- `scripts/contracts/copy_format.gd`：数字、符号与标点排版接口（`Lv N`、`×N`、减号 `−`、资材有序输出与按钮长度校验）；
- `scripts/contracts/copy_catalog.gd`：读取按用途组织的 [共用文案 JSON](../../../data/copy/)，向模型与视图提供原有的键和格式接口。
- `scripts/contracts/game_text.gd` 提供页面文字、悬停提示和 NPC 对白模板。场景默认文字由 `scene_copy.gd` 从同名场景文案表按节点路径和属性填入。

`ResourceText` 负责呈现文案中的 `[[icon:资源ID]]`，支持费用和奖励的图文混排。

完整对照表与写作规范见 [术语词典与文案规范](../glossary.md)，静态检查命令为 `python3 tools/check_glossary.py --docs`。

## 存档

| 接口／文件 | 约定 |
| --- | --- |
| `SaveStore.read() -> Dictionary` | 读取并校验；必要时恢复 `.bak` 备份 |
| `SaveStore.write(state: Dictionary) -> Error` | 校验后在写入锁内更新。主档已被其他实例更新时返回 `ERR_BUSY` 并将本会话设为只读。锁暂时被占用时也返回 `ERR_BUSY`，此时允许稍后重试。主档或 `.bak` 版本过高时返回 `ERR_UNAUTHORIZED` |
| `SaveStore.replace_with_backup(prev, init)` / `restore_latest()` | 新旅团前自动留存 `.before-reset-*` 备份；支持回溯最近一份重置备份 |
| `SaveStore.export_to_file(state, dest_path)` / `import_from_file(src_path, current)` | 导出当前进度到外部文件；导入外部存档时严格校验/迁移，覆盖前自动留存旧档备份（由 `GameController.export_save_to_path` / `import_save_from_path` 驱动） |
| `user://account.session` | 自动登录凭证独立于存档、偏好和导出文件。Windows 保存当前用户的 DPAPI 密文，macOS 保存钥匙串条目的随机标识。启动时后台请求 `/api/v2/info` 校验。退出账号或收到认证失效响应时清除。 |
| `user://expedition_v1.json` | 游戏进度，当前存档格式为 v17（`SaveStore.CURRENT_VERSION = 17`，含双队 `party_b`、12 槽位、待领成就、建营时间戳、营历每日产出账本、图鉴 `codex`、营地邻里情谊 `npc_bonds`、锻造坊 `forge`、战前布阵 `formations`、本阵跨系统中枢 `camp_hub` 与行囊/商铺 `inventory`（含 `displayed_curios / locked_items / unseen / drum_wins / temper_ready`） / `shop`），支持从 v1–v15 自动迁移 |
| `user://interface_settings.cfg` | 独立于旅团进度的偏好配置（`PreferencesStore.read()` / `write()` / `defaults()`，严格按 `DISPLAY_KEYS` 白名单校验）：营地尺寸、帧率上限、管理窗口/营地条独立置顶、减少动态、主音量、背景音乐音量、战斗声、界面微音效、雷声闪电、自然白噪音环境音、气候纪事与历书校准状态（完整字段表与 `SettingsPage` 信号/方法/元数据契约见 [设置页面设计规范与接口契约](../../UI/README.md#设置)） |

v16 的 `camp_production` 保存未满一轮的产出秒数、专属素材轮次和金币、木材及专属素材的小数加成余量。在线运行、读档和离线结算沿用这份进度。v1–v15 没有记录的余量在迁移时从零开始。

新增持久字段时，更新 [对应域校验器](../../../scripts/services/save_validation/)、[适用的历史迁移](../../../scripts/services/save_migrations/)及[存档样本](../../../tests/fixtures/saves/README.md)。`SaveSchema` 按域校验并组装白名单结果，只有完整通过才交给模型。

## 全局着色器参数与业务动作域（自动生成）

### 全局着色器参数（`project.godot` `[shader_globals]`）

<!-- GENERATED:BEGIN:shader_globals -->
> 以下全局着色器参数由 `python3 tools/sync_docs_generated.py` 直接从 `project.godot` `[shader_globals]` 提取。

| 参数名 | GLSL 类型 | 默认值 |
| --- | --- | --- |
| `camp_wind` | `float` | `0.0` |
| `camp_precipitation` | `vec2` | `Vector2(0, 0)` |
| `camp_roof_drip` | `float` | `0.0` |
| `camp_snow_depth` | `vec2` | `Vector2(0, 0)` |
| `camp_ice` | `vec2` | `Vector2(0, 0)` |
| `camp_wetness` | `float` | `0.0` |
| `camp_lightning` | `vec2` | `Vector2(-1, 0)` |
| `camp_storm` | `vec3` | `Vector3(0, 0, 0)` |
| `camp_climate` | `vec4` | `Vector4(0, 0, 0, 0)` |
| `camp_daylight` | `vec3` | `Vector3(0, 0, 0)` |
| `camp_night_schedule` | `vec4` | `Vector4(0, 0, 0, 1)` |
| `camp_moon` | `vec2` | `Vector2(0.5, 1)` |
| `camp_phenomena` | `vec4` | `Vector4(0, 0, 0, 0)` |
| `camp_celestial` | `vec4` | `Vector4(0.5, 0.72, 0.25, -0.5)` |
| `camp_frost` | `float` | `0.0` |
| `camp_phenomena_ext` | `vec4` | `Vector4(0, 0, 0, 0)` |
| `camp_microclimate` | `vec4` | `Vector4(0.5, 0, 0, 0)` |
| `camp_rare_weather` | `vec4` | `Vector4(0, 0, 0, 0)` |
| `ui_motion_enabled` | `float` | `1.0` |
| `ui_shader_time` | `float` | `0.0` |
<!-- GENERATED:END:shader_globals -->

### 业务动作处理器（`scripts/models/actions/*_actions.gd`）

<!-- GENERATED:BEGIN:action_domains -->
> 以下业务动作域清单由 `python3 tools/sync_docs_generated.py` 自动扫描 `scripts/models/actions/*_actions.gd` 生成。

| 动作模块 | 职责摘要 | 已注册动作 |
| --- | --- | --- |
| `scripts/models/actions/archive_actions.gd` | Domain ActionRegistry handlers for achievements & codex archive actions. | 见源码 |
| `scripts/models/actions/bag_shop_actions.gd` | Domain ActionRegistry handlers for Bag inventory, Yorozuya Shop, and Caravan trading actions. | 见源码 |
| `scripts/models/actions/camp_actions.gd` | Domain ActionRegistry handlers for camp headquarters expansion and visitor lobby refresh. | 见源码 |
| `scripts/models/actions/five_class_actions.gd` | 复核报价，执行职业养成、招募、装备与营地操作。 | 见源码 |
| `scripts/models/actions/forge_actions.gd` | Domain ActionRegistry handlers for Forge Workshop actions (smelting, inscriptions, doctrines, oils). | 见源码 |
| `scripts/models/actions/npc_actions.gd` | Domain ActionRegistry handlers for camp neighbors & seasonal courtyard ritual actions. | 见源码 |
| `scripts/models/actions/roster_actions.gd` | Domain ActionRegistry handlers for roster growth, recruitment, specialization, and party formation. | 见源码 |
<!-- GENERATED:END:action_domains -->

## PvP：尚无接口

| 模块 | 对接成员需提供 |
| --- | --- |
| PvP | 房间创建／加入／退出／准备操作，房间状态，双方阵容、战斗状态、结果及错误／断线通知 |
| 独立装备行囊 | 装备实例 ID、归属、槽位、属性；穿戴、卸下、强化、出售操作及结果 |

当前 PvP 创建／加入按钮禁用，装备只有原型强化等级。具体方法名、消息结构和网络协议尚未确定，不能仅解禁按钮当作已接入。

远征准备页的地点条目以 `unlocked` 表示关卡可解锁后的展示状态，以 `available` 表示当前队伍可以选关。战报快照的 `settlement.materials` 与 `settlement.items` 来自实际入账回执。

远征准备页的地点条目可选携带 `region_name / region_index / waves / description / terrain_name / reward / enemy_visuals` 作为展示与素材预备信息。没有 `position` 的条目自动形成可横移长路线，`route_index` 可指定排列顺序，`landmark_kind` 指定复用地标，`route_focus` 指定首次浏览章节；旧的归一化位置地图仍受支持。视图只创建可见段按钮，关卡数量不限制为五个。原有选择、校验、启动信号不变；视图不会重算奖励和关卡门槛。资源准备与角色卡投影说明见 [远征整备](../../UI/README.md#远征整备)。
