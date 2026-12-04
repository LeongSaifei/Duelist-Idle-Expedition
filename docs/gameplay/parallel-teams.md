<!-- doc-meta: kind=spec status=active -->
# 双队并行远征与 12 槽位编队规范

[玩法导航](README.md) · [旧旅团养成与共用经济](GROWTH_RULES.md) · [术语词典与文案规范](../GLOSSARY.md) · [远征整备](../UI/expedition-preparation.md)

本页定义现行 **甲队 / 乙队双队并行远征**、**12 槽位旅团编制**与**跨队编队调度**的数据边界与运行规则（核心源码见 `scripts/models/game_data.gd`、`game_model.gd`、`expedition_provider.gd`、`scripts/controllers/expedition_controller.gd` 与 `scripts/views/expedition/expedition_page.gd`）。

---

## 一、核心规则与容量上限

| 规则项 | 现行口径 | 说明 |
| --- | --- | --- |
| **双队编制** | **甲队**（`party`，下标 `0`）/ **乙队**（`party_b`，下标 `1`） | 两队收益完全平等（零折扣）；同一成员不可同时在两队，且两队不可同时攻打同一关 |
| **12 身份槽位** | `Data.SLOTS`（`knight`～`warden` + `s7`～`s12`） | 前 6 槽覆盖全部 6 种可玩职业（确保六条专属材料线）；后 6 槽允许职业重复，但 12 槽均绑定 `Data.VISUAL_POOLS` 中**全局不重复立绘与唯一正式名** |
| **旅团名额上限** | `roster_cap = min(12, 4 + floor(camp / 5))` | 硬上限 `ROSTER_LIMIT = 12`；开局 4 名额（赠 3 人，甲队上阵 2 人），乙队随时可编入闲置成员 |
| **单队席位与预算** | `party_cap = min(5, 2 + floor(camp / 4))`<br>`party_budget = 9 + (camp - 1)` | 甲队、乙队各自独立享有同额席位上限与费用预算 |
| **追随者与推进护栏** | `followers = cleared.size()` | 追随者只计首通关卡，双队重复刷关不抬高区域决斗解锁进度 |

---

## 二、存档结构与校验（现行 `SaveStore v17`）

- **持久化字段**：保留 `state.party` 为甲队（至少 1 名成员，不可为空），`state.party_b` 为乙队（默认 `[]`，允许为空）；战前排兵位置按地图 ID 存于 `state.formations`。
- **白名单与互斥校验**（[名册域](../../scripts/services/save_validation/roster.gd)与[阵型域](../../scripts/services/save_validation/formations.gd)）：
  - `party` 与 `party_b` 长度均 ≤ `Data.PARTY_LIMIT`（5），成员必须已招募、队内无重复且**两队交集必须为空**；
  - 历史进度经 [分段迁移链](../../scripts/services/save_migrations/chain.gd) 转至 v16，适用的旧档会补齐 `party_b` 和缺少的槽位，按规则恢复立绘与双方编队。
- **战备药油独立计数**：锻造坊战备药油按队独立存于 `state.forge.team_oils[0..1]`，仅该队远征胜利结算时扣 1 次（败退、撤退或「护油战鼓」护油生效时不扣次）。

---

## 三、编队动作契约（`GameModel.execute()`）

| 动作 | 载荷格式 | 语义与锁定约束 |
| --- | --- | --- |
| `party` | `slot_id@team` | 将成员加入或移出指定队伍（`team` 默认 `0`）；跨队重复由 `can_join()` 拦截 |
| `party_slot` | `slot_id@slot_idx@team` | 将成员放入指定队伍的指定顺位 |
| `party_assign` | `slot_id@target_team@target_slot` | 跨营直调、原位互换或下阵（`target_team = -1` 退回备战席），同时校验双方费用预算与出征锁 |
| `party_swap_teams` | `""` | 甲队与乙队整队互换（乙队非空且两队均未出征时可用） |

> **出征中锁定**：某队处于 `run.active()` 或结算倒计时期间，禁止修改该队阵容（撤退或结束本轮后解锁），绝不中断正在进行的战斗；启动、读档、切页与调整成员绝不自动触发战斗。

---

## 四、运行期多 Provider 架构与视图交互

- **每队独立 `ExpeditionProvider` 实例**：`scripts/main.gd::_setup_expedition_teams()` 按 `Data.EXPEDITION_TEAMS` 创建 2 个独立 Provider 实例并互挂 `peers`，各自维护独立 `Expedition` 运行态、波次与胜利后的 5 秒自动续战倒计时（`_repeat_clock`）；控制器通过 `.bind(team)` 路由信号，无需改写原有单队信号签名。
- **队伍状态**：`expedition_team_status.gd` 从各队战斗快照统一生成「闲置」「第 N 关」「战败」。战斗和胜利续战倒计时显示关名，战败停在战报时显示「战败」，布阵和其余待命情况显示「闲置」。
- **同关互斥门禁**：`_stage_gate(stage_index)` 检查 `occupied_by(stage_index)`；若另一队正在该关作战或处于结算倒计时，则阻止出发并在地图地标与状态栏标示占用队名（`甲队` / `乙队`）。
- **页面视图状态（`1120 × 700` 固定画布）**：
  - `viewing_team = -1` 显示远征舆图，`0 / 1` 显示对应队伍战场；
  - 舆图通过地标上方的队旗和同色关名展示作战队伍。点击底部队旗可查看该队正在进行的布阵、作战或结算；战场提供返回地图的入口。
  - 手动点击「出征」后自动切入该队战场；5 秒倒计时自动续战绝不抢夺玩家当前视图。战败立即解锁编队并保留战报，由玩家手动重试、重新布阵或返回舆图；
  - 底部 `PreparationRow` 提供 `[甲队]` / `[乙队]` 选队切签、编队拖拽与战备药油 / 符令快捷托盘。

---

## 五、相关测试

- 双队编队、同关互斥、跨队直调与存档迁移：`tests/test_runner.gd`、`tests/gameplay/test_lobby.gd`、`tests/ui/expedition/test_party_editing.gd`
- 远征界面与双队标签切换：`Godot --headless --path . --script tests/ui/expedition/test_expedition_redesign.gd`
