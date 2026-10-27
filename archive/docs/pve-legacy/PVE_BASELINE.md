# PvE 短交接基线

更新：2026-10-19。这里只记录本次交付时点的快照；下一任务开始必须检查实际 Git 状态，不能把本文当作实时状态。

## 当前状态

- 仓库：`D:\notes\session5\practice\Duelist-Idle-Expedition`。
- 分支：`feat/battle-core-lab`；上一推送基线 `373bd7f`。
- PvE首版已交付，本快照时点改动未提交/未推送。不得清理或覆盖这些改动。
- 上轮dsh已用5个开发/审查代理+1个独立测试代理，均已停写。没有剩余授权名额；后续是否新建以用户新的明确授权为准。

## 只读入口索引

| 需要处理的内容 | 文件 |
| --- | --- |
| JSON校验、规范化、关卡/阵容IO | `scripts/pve/pve_level.gd` |
| PvE模型与结算 | `scripts/pve/pve_sim.gd` |
| 复用的二维战斗 | `scripts/battle_core/battle_sim.gd` |
| 编辑器 / 测试器 | `scripts/pve/pve_editor.gd` / `pve_tester.gd` |
| 样例 / Schema | `data/pve/levels/`、`rosters/`、`*.schema.json` |
| 本轮需求 / 接口 / 格式 | `archive/docs/pve-legacy/PVE_REQUIREMENTS.md`、`PVE_CONTRACT.md`、`PVE_LEVEL_FORMAT.md` |
| 启动与使用 / 已有验收 | `archive/docs/pve-legacy/PVE_LAB.md`、`PVE_ACCEPTANCE.md` |

按任务选择相关文件，不要求全部全文阅读。API签名和行为以实际代码及对应任务约束核对。

## 不能破坏的行为

- 全图可走，部署区仅限制玩家开局布阵；固定绝对时间表，未来增援尚未出现时不能通关。
- 默认每人额外复活2次；在原部署点满血复活；波间自动回位，不回血。
- 全部计划敌人死亡锁定通关，同归于尽仍胜；冻结成绩和超时判定，敌方余弹结算不能逆转胜利。
- 玩家无存活/待复活者但仍有己方伤害时等待反杀；截止步伤害先算，未通关即超时并冻结场景。
- 模型结束立即冻结，界面延迟0.5秒实际时间展示。种子可复现；运行/暂停期间均锁定部署及加载。
- 关卡和布阵JSON分离；失败加载/保存保留原内容，未改动精确数值不能因UI显示而被截断。
- 保留原远征入口、逻辑与实际存档。旧红蓝Battle Lab已标“已废弃”。

## 已有检查（快照，不等于后续修改已验证）

- `tools/pve/Start-Pve.ps1 -Test`：核心354、集成30项通过。
- `tools/pve/Start-Pve.ps1 -SmokeTest`：图形56项通过。
- 原功能回归469项通过；日志与截图在忽略目录 `artifacts/`。
- 测试APPDATA隔离到 `artifacts/test-appdata`。不要访问实际用户存档。

## 下一任务的权限

本文不授权任何文件写入、创建代理或Git操作，具体范围由该任务卡指定。私人 `LOCAL_IDEAS.md` 不读取、不上传。实现者完成后写短交接并停写，等待Codex复核。
