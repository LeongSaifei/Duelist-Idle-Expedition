# 成员对接接口清单

[文档首页](README.md) · [工程目录](development/project-structure.md) · [战斗接入](battle/integration.md)

下文 `shell` 指主场景 `scripts/main.gd` 实例；在其 `_ready()` 完成后接入。只列已有接口和待提供内容。

## MVC 模块接入

| 位置 | 成员工作范围 |
| --- | --- |
| `scripts/contracts/gameplay_module.gd` | 玩法模块基类；组员实现规则后，在 `main.gd` 替换默认 `Model` 和需要的存档服务 |
| `scripts/models/` | 当前原型规则；升级、队伍限制、产出、战斗算法和数值由玩法成员维护 |
| `scripts/views/` | 窗口、按钮、页面；读取快照副本，不修改模型、不读写存档 |
| `scripts/controllers/` | 接收界面请求、调用模块、刷新结果；不计算伤害或费用 |
| `scripts/services/` | 存档和显示设置；新增持久字段由对应模块与存档成员共同接入 |

玩法契约（方法参数以基类为准）：

| 方法／信号 | 约定 |
| --- | --- |
| `snapshot()` | 返回下表显示快照，不包含可变模型引用；视图不获取 `state` |
| `availability(action, id)` / `execute(action, id)` | 返回 `{ok: bool, reason: String, cost: int}`；执行时重新校验，不能依赖此前查询结果 |
| `changed` / `message(text)` | 状态变化后刷新界面／显示操作反馈 |
| `tick(delta)` / `progress()` | 更新模块／返回 `{fraction: float, remaining: float}`；当前进度用于营地产出 |
| `export_state()` / `restore_state(state)` | 导出／恢复独立状态副本；读档不自动开始战斗 |
| `initial_state()` / `apply_offline(now)` | 新旅团状态／离线结算结果 `{seconds, gold, wood}`，资源只结算一次 |

`snapshot()` 字段（当前居所与营地页面消费的结构）：

| 字段 | 内容 |
| --- | --- |
| `gold`, `wood`, `roster_count`, `party_limit` | 整数 |
| `party` | 上阵 ID 数组 |
| `catalog` | 当前可展示的职业数组；每项 `{id, name, job, role, skill, detail}`；本次运行期间 ID 集合固定 |
| `members[id]` | `{hero, member, display_member, owned, stats, actions, level_at_limit, gear_at_limit, level_growth, gear_growth}` |
| `member` / `display_member` | `{id, level, gear}`；未拥有时 `member={}`，`display_member` 提供预览数据 |
| `stats` / `level_growth` / `gear_growth` | 属性 `{hp, atk, def, interval}`；成长差值仅 `{hp, atk, def}` |
| `members[id].actions` | `upgrade / recruit / party / forge` 对应的可用性结果 |
| `camp` | `{level, period, gold_per_tick, wood_per_tick, gold_growth, wood_growth, at_limit, upgrade: {gold, wood}, action}` |

`game_model.gd` 是该契约的原型实现；具体数值和规则不是框架约束。替换模块时需配套相应存档服务；当前存档只识别原型格式。存档服务提供 `read`、`write`、`replace_with_backup`、`warning` 和 `writable`，替换失败不得覆盖当前内存状态。

## PvE：关卡、编队、战斗

当前主游戏的远征模型位于 `scripts/models/expedition.gd`，调用 `scripts/battle_core/point_circle/` v28 核心，保留单单位 `placement.definition` 数值覆盖。`GameData.EXPEDITION_ENABLED` 仍控制远征开放，本次工具整合不修改该开关。v28 地图开发工具在 `tools/battle_lab/`；旧波次、复活关卡工具在 `tools/pve/`、`scripts/pve/`，它们使用 `scripts/battle_core/battle_sim.gd`，不直接替换主游戏模型。两种关卡格式与工具入口应分开使用。

入口：`shell.expedition`，实现位于 `scripts/views/expedition_page.gd`。

推荐继承 `scripts/contracts/expedition_module.gd`，实现选择、校验和启动流程，然后调用 `shell.bind_expedition(provider)`。控制器负责以下信号连接；更换或移除模块时自动断开旧连接。传 `null` 移除模块并禁用入口，不负责取消成员模块后台任务，后台任务由成员自行管理。

| 远征模块提供 | 用途 |
| --- | --- |
| `is_available()` / `availability_changed(available)` | 初始可用状态／运行期间开放或关闭入口 |
| `preparation()` | 当前摘要 `{stage: String, team: String, valid: bool, reason: String}` |
| `map_presentation()` / `map_changed(texture, locations, selected_id)` | 返回或推送地图纹理、关卡列表与选中 ID |
| `request_stage_selection()` / `request_stage(id)` / `request_team_selection()` / `request_start()` | 响应玩家选关、编队与显式出发操作；具体流程由 PvE 实现 |
| `preparation_changed(stage, team, valid, reason)` | 更新选择结果和开始条件 |
| `battle_changed(snapshot)` | 推送当前战斗帧快照；空字典表示回到准备地图 |
| `abort_run()` / `settle_map()` / `settle_retry()` / `settle_next()` | 中止远征并返回地图／结算面板的返回、重玩、下一关出口 |
| `activity_changed(title, description, fraction)` / `activity_cleared` | 更新／清除悬浮窗活动 |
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

- 关卡 ID、队伍 ID、校验、战斗和奖励由 PvE 模块持有；界面只显示摘要、发送请求。
- 先连接信号，再开放入口。点击开始后按钮立即禁用；需要重试时由 PvE 再次调用 `set_preparation(...)`。
- 启动、读档、切页、修改成员不启动战斗。`game_model.gd` 的 `begin_battle()` 是旧原型入口，当前界面未调用。

## PvE：悬浮窗进度

入口：`shell.floating_status`，实现位于 `scripts/views/floating_status.gd`。

| 接口 | 参数／约定 |
| --- | --- |
| `set_activity(title: String, description: String, fraction := -1.0)` | `fraction` 为 0—1；未知进度传 `-1`，隐藏进度条 |
| `clear_activity()` | 活动结束或取消时调用，恢复营地状态 |

显示活动不会开始战斗、计算奖励或修改资源；资源余额继续读取模型。临时活动不存档，重启后由 PvE 恢复真实状态再推送。

## 美术：营地背景、设施

当前营地由可编辑场景组合，不再通过 `shell.nav[id].artwork` 动态替换建筑图。原来的四季单图交付约定属于早期方案，当前编辑入口见 [场景导航](../scenes/README.md) 与 [场景编辑](UI/scene-editing.md)。

| 接入点 | 输入／约定 |
| --- | --- |
| `shell.camp_dock.set_background(texture: Texture2D)` | 保留的静态背景纹理接口，不负责生成四季动画或布局 |
| `scenes/camp/camp_dock.tscn` | 各建筑的独立透明贴图、影子、牌匾与入口范围；在场景中编辑 |
| `scenes/camp/camp_scenery.tscn`、`camp_foreground.tscn` | 远景、树木、地面与前景景物 |
| 角色像素动画 | `CharacterLibrary` 读取 `assets/animations/characters/gallery_catalog.json`，图片在 `assets/sprites/` |
| 插画封面 | `assets/ui/cards/humans/` 与 `assets/ui/cards/monsters/`；角色对应关系与来源见各自 manifest |
| 材质与交互 | `scripts/views/camp_*.gd`、`assets/ui/shaders/`；保留场景 Metadata 与固定点击区域 |

新增或移动素材前阅读 [素材整理规范](ASSET_ORGANIZATION.md)。运行图片和 Godot 动画定义分目录，建筑保持透明，图标动画不作用于建筑主体。

## 养成与数值

入口：`shell.actions`，实现位于 `scripts/controllers/game_actions.gd`。这是直接转发到玩法模块的底层入口；完整操作及保存流程使用 `shell.controller.perform(action, id)`。界面操作通过信号进入控制器；旅团上下阵通过拖放直接执行并保存，不弹二次确认，执行时仍重新校验。

| 接口 | 返回／约定 |
| --- | --- |
| `availability(action: String, id := "") -> Dictionary` | `{ok: bool, reason: String, cost: int}`，查询当前能否执行 |
| `perform(action: String, id := "") -> Dictionary` | 重新校验并调用模型，返回同一结构 |
| `action` | `upgrade` 升级、`recruit` 招募、`party` / `party_slot` 上下阵与调整站位、`forge` 强化、`camp` 扩建、`breakthrough` 突破、`awaken` 觉醒、`spec` 专精、`talent` 天赋刷新、`lobby` 刷新来访者、`npc_interact` 营地邻里互动、`claim_achievement` 领取成就奖励、`claim_codex_milestone` 领取图鉴里程碑奖励、`codex_read` 标记图鉴条目已读 |
| `id` | 成员操作使用槽位 ID（`knight / ranger / cleric / mage / rogue / warden`，实际职业由槽位 `archetype` 决定）；`spec` 为 `槽位ID@专精ID`；`npc_interact` 为 `邻里ID@动作`（`talk / gift / story`，规则见 [营地邻里与活态小人](gameplay/CAMP_NPCS.md)）；`claim_achievement` 为成就 ID；`claim_codex_milestone` 为里程碑 ID；`codex_read` 为 `分卷@视觉ID`；`camp` 与 `lobby` 不需要 ID |
| 配置与计算 | 原型数值在 `scripts/models/game_data.gd`；规则在 `scripts/models/game_model.gd` |

`cost` 是主要资源费用；营地同时消耗金币、木材和铁锭，完整条件由模型校验。界面不能直接改余额；模型通过 `changed` 刷新显示、通过 `message(text)` 发送反馈。

## 存档

| 接口／文件 | 约定 |
| --- | --- |
| `SaveStore.read() -> Dictionary` | 读取并校验；必要时恢复 `.bak` 备份 |
| `SaveStore.write(state: Dictionary) -> Error` | 写入前校验；调用方检查是否返回 `OK` |
| `SaveStore.replace_with_backup(prev, init)` / `restore_latest()` | 新旅团前自动留存 `.before-reset-*` 备份；支持回溯最近一份重置备份 |
| `SaveStore.export_to_file(state, dest_path)` / `import_from_file(src_path, current)` | 导出当前进度到外部文件；导入外部存档时严格校验/迁移，覆盖前自动留存旧档备份（由 `GameController.export_save_to_path` / `import_save_from_path` 驱动） |
| `user://expedition_v1.json` | 游戏进度，当前存档格式为 v10（`SaveStore.CURRENT_VERSION = 10`，含待领成就、建营时间戳、营历每日产出账本、异闻图鉴 `codex` 与营地邻里情谊 `npc_bonds`），支持从 v1–v9 自动迁移 |
| `user://interface_settings.cfg` | 独立于旅团进度的偏好配置（`PreferencesStore`）：营地尺寸、帧率上限、管理窗口/营地条独立置顶、减少动态、主音量、界面微音效、雷声闪电、自然白噪音环境音、气候纪事与历书校准状态 |

新增角色实例、装备、关卡进度等持久字段，需同步修改 `save_store.gd` 的校验与迁移。当前校验不会自动保留任意新增字段。

## PvP、独立装备背包：尚无接口

| 模块 | 对接成员需提供 |
| --- | --- |
| PvP | 房间创建／加入／退出／准备操作，房间状态，双方阵容、战斗状态、结果及错误／断线通知 |
| 独立装备背包 | 装备实例 ID、归属、槽位、属性；穿戴、卸下、强化、出售操作及结果 |

当前 PvP 创建／加入按钮禁用，装备只有原型强化等级。具体方法名、消息结构和网络协议尚未确定，不能仅解禁按钮当作已接入。

远征准备页的地点条目可选携带 `region_name / region_index / waves / description / terrain_name / reward / enemy_visuals` 作为展示与素材预备信息。没有 `position` 的条目自动形成可横移长路线，`route_index` 可指定排列顺序，`landmark_kind` 指定复用地标，`route_focus` 指定首次浏览章节；旧的归一化位置地图仍受支持。视图只创建可见段按钮，关卡数量不限制为五个。原有选择、校验、启动信号不变；视图不会重算奖励和关卡门槛。资源准备与角色卡投影说明见 [远征整备](UI/expedition-preparation.md)。
