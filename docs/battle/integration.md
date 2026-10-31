# 当前战斗接入

[战斗导航](README.md) · [模块接口](../INTERFACES.md)

核对依据：当前源码。正式远征、独立实验室与旧 PvE 工具是不同调用链，不能仅因方法同名而互换配置或模块。

| 用途 | 调用链 | 说明 |
| --- | --- | --- |
| 正式养成远征 | `scripts/models/expedition_provider.gd` → `expedition.gd` → `scripts/battle_core/point_circle/sim.gd` | Provider 连接准备、地图与结算；Expedition 生成单位、组织波次并交给 v28 同步核心 |
| v28 独立地图实验室 | `tools/battle_lab/` → `scripts/battle_core/point_circle/` | 独立布阵、地图 JSON 与缓冲播放验证；不替代玩家存档和正式养成模型 |
| 旧 PvE 编辑器/测试器 | `tools/pve/`、`scripts/pve/` → `scripts/battle_core/battle_sim.gd` | 保留旧波次、复活与圆形核心验证流程；配置与正式远征分开 |

## 模块边界

正式模块契约为 `scripts/contracts/expedition_module.gd`。外部模块通过 `shell.bind_expedition(provider)` 绑定，界面发出选择与出发请求，模型负责合法性、战斗和奖励。准备状态、活动进度与战斗显示通过契约信号传递。具体方法与信号见 [接口清单](../INTERFACES.md)。

启动、读档、切页和成员调整不开始战斗；玩家在远征准备中显式出发。单单位数值映射保留 `placement.definition` 覆盖，相关适配见 `scripts/models/stat_mapper.gd` 与 `expedition.gd`。

## 查看核心 API

- 同步核心的最小调用与生命周期见 [v28 检查点说明](BATTLE_CORE_V28.md)；其中“尚未接入”的描述只适用于当日交付。
- 独立后台队列与播放接口见 [缓冲 API](BATTLE_CORE_BUFFERING.md)，其验收范围不能直接当成正式远征的运行模式。
- [旧实验与 PvE 接口](BATTLE_CORE_API.md) 保留 v4/v5/v6 和旧 PvE 的详细格式；其中 `experiments/` 路径属于历史，不是当前主游戏入口。
- 工具操作、夹具与回归入口见 [实验室说明](../../tools/battle_lab/README.md) 和 [检查与验收](../development/testing.md)。
