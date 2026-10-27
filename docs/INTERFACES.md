# 成员对接接口清单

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
| `request_stage_selection()` / `request_team_selection()` / `request_start()` | 响应玩家操作；具体流程由 PvE 实现 |
| `preparation_changed(stage, team, valid, reason)` | 更新选择结果和开始条件 |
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

| 接入点 | 输入／约定 |
| --- | --- |
| `shell.camp_dock.set_background(texture: Texture2D)` | 静态背景纹理；等比填满、横向居中裁切、纵向底部对齐 |
| `shell.nav[id].artwork = texture`，随后 `queue_redraw()` | 透明设施纹理；底部居中、等比显示；`id` 为 `roster`、`forge`、`camp`、`pvp` |
| 四季背景 | 当前交付画布约定为 **2560×256 PNG**，四季尺寸与地面高度一致；按钮、文字、建筑、角色不合入背景 |
| 背景显示区 | 标准 1280×128 逻辑像素；整条营地 1280×160，顶部占 32，两侧按钮栏各占 36；小屏营地高 136，背景高 104 |
| 构图安全区 | 重点景物放在中央，两侧允许裁切；建议地面从原图 y=192 附近开始 |
| 设施素材 | 每个设施独立透明 PNG，底部中心对齐；四季变体保持相同画布与底部基线 |
| 头像、立绘、角色动画 | 尚无统一素材加载接口；需与角色／战斗模块确认格式后接入 |
| 季节动画、视差、自动轮换 | 尚未实现；当前接口仅切换静态背景 |

```gdscript
# 素材路径为接入示例，文件由美术成员提供。
shell.camp_dock.set_background(load("res://assets/camp/spring.png"))
shell.nav.roster.artwork = load("res://assets/camp/residence.png")
shell.nav.roster.queue_redraw()
```

## 养成与数值

入口：`shell.actions`，实现位于 `scripts/controllers/game_actions.gd`。这是直接转发到玩法模块的底层入口；完整操作及保存流程使用 `shell.controller.perform(action, id)`。界面按钮通过信号进入控制器，队伍调整先确认再执行。

| 接口 | 返回／约定 |
| --- | --- |
| `availability(action: String, id := "") -> Dictionary` | `{ok: bool, reason: String, cost: int}`，查询当前能否执行 |
| `perform(action: String, id := "") -> Dictionary` | 重新校验并调用模型，返回同一结构 |
| `action` | `upgrade` 升级、`recruit` 招募、`party` 上下阵、`forge` 强化、`camp` 扩建 |
| `id` | 当前为职业 ID：`knight / ranger / cleric / mage / rogue / warden`；`camp` 不需要 ID |
| 配置与计算 | 原型数值在 `scripts/models/game_data.gd`；规则在 `scripts/models/game_model.gd` |

`cost` 是主要资源费用；营地同时消耗金币和木材，完整条件由模型校验。界面不能直接改余额；模型通过 `changed` 刷新显示、通过 `message(text)` 发送反馈。

## 存档

| 接口／文件 | 约定 |
| --- | --- |
| `SaveStore.read() -> Dictionary` | 读取并校验；必要时恢复备份 |
| `SaveStore.write(state: Dictionary) -> Error` | 写入前校验；调用方检查是否返回 `OK` |
| `user://expedition_v1.json` | 游戏进度，当前保持 v0.0 格式兼容 |
| `user://interface_settings.cfg` | 窗口形态、位置、缩放等显示偏好 |

新增角色实例、装备、关卡进度等持久字段，需同步修改 `save_store.gd` 的校验与迁移。当前校验不会自动保留任意新增字段。

## PvP、独立装备背包：尚无接口

| 模块 | 对接成员需提供 |
| --- | --- |
| PvP | 房间创建／加入／退出／准备操作，房间状态，双方阵容、战斗状态、结果及错误／断线通知 |
| 独立装备背包 | 装备实例 ID、归属、槽位、属性；穿戴、卸下、强化、出售操作及结果 |

当前 PvP 创建／加入按钮禁用，装备只有原型强化等级。具体方法名、消息结构和网络协议尚未确定，不能仅解禁按钮当作已接入。
