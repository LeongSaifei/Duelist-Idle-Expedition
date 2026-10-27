# PvE 关卡编辑与测试

## 启动

- 双击项目根目录 `tools/pve/tools\pve\Start-PveEditor.cmd` 打开关卡编辑器。
- 双击 `tools/pve/tools\pve\Start-PveTester.cmd` 打开独立测试器。
- 已有Godot位于 `.tools/Godot-4.7.2/`；也可设置 `GODOT_PATH` 或向 `tools/pve/Start-Pve.ps1` 传 `-GodotPath`。
- 原 `tools/pve/tools\pve\Start-BattleLab.cmd` 是标为“已废弃”的红蓝对打开发工具；旧远征 `Start-Game.cmd` 保持独立。

## 关卡编辑器

1. 新建关卡，或点“打开”选择 `data/pve/levels/` 下的JSON。
2. 在棋盘点击/拖动切换可部署区，右键设为不可部署；修改尺寸、规则和敌人模板。
3. 在出怪记录中设置绝对时间、模板、格子、数量与间隔。选中记录会在棋盘显示出生点，也可拖动标记。复制记录会生成新ID。
4. 点击“一键预览”把当前内存草稿交给测试器，不必先保存。返回后草稿仍保留。
5. 校验通过才可保存。格式/字段/模板引用/越界等错误会具体指出位置；失败保存不会覆盖原文件。

`0/1` 只限制玩家布阵，开战后全图可走。敌人可在任意地图格出生，包括玩家部署格和已有单位所在格。缩小地图不会悄悄删除越界出怪记录；必须处理校验错误才能保存。

## 关卡测试器

1. “加载关卡”选择关卡JSON，只读查看规则、模板和时间表。
2. 左键部署所选职业，点玩家选中，拖动换位，右键删除。允许重复职业，一格一人，遵守人数上限。
3. “快速布阵”提供起点，之后可自行调整；三关已验证获胜的布阵请用“加载阵容”选择 `data/pve/rosters/` 中对应文件。
4. 开始后可以暂停、单步、0.5/1/2倍速及显示目标/范围；阵容、关卡与种子锁定。暂停仍不可改队伍。
5. 默认使用关卡固定种子。重置回准备阶段，恢复开战前布阵及实际种子；重试直接以相同阵容和种子重开。“新种子”是主动改变随机条件。
6. “保存阵容”生成独立JSON，不改关卡。载入错误关卡的阵容、非法格子或超员会明确拒绝，不自动删人/挪位。

界面显示玩家死亡次数、剩余额外复活次数、复活倒计时及敌人击杀/计划数。事件日志最多显示最近300条。

## 关卡与布阵文件

三套配对文件：

| 关卡 | 对应已验证布阵 |
| --- | --- |
| `data/pve/levels/level_01_patrol.json` | `data/pve/rosters/roster_01_patrol.json` |
| `data/pve/levels/level_02_breach.json` | `data/pve/rosters/roster_02_breach.json` |
| `data/pve/levels/level_03_siege.json` | `data/pve/rosters/roster_03_siege.json` |

具体策略与实测记录见 `PVE_LEVEL_FORMAT.md` 和 `PVE_ACCEPTANCE.md`。文件ID必须匹配，不能只靠文件名判断。不会自动记录玩家进度或写入原远征存档。

关卡采用schema_version=1；随项目附 `data/pve/level.schema.json`、`roster.schema.json`。格式详见 `PVE_LEVEL_FORMAT.md`。JSON Schema提供结构约束，运行时另检查跨字段的模板引用、地图尺寸/坐标、总敌人数与末次生成时间等。规范整数经过加载会转换为Godot整型；不接受数字字符串或未知拼写字段。

给AI编辑时提供关卡JSON、Schema及格式文档；修改之后用编辑器重新打开进行权威校验，再试运行。每关敌人模板目前放在关卡内部，外部共享模板库留待后续。

## 时间与结算

- 出怪时间从开战起算，与上一波是否死亡无关；count默认1，interval默认0。count>1且interval=0表示同刻生成。
- 玩家默认有2次额外复活，即共3条命；死后默认等5秒，在原部署点满血复活，无无敌。可按关卡调整。
- 波间玩家自动回部署点，不回血、不刷新冷却；未来增援尚未出现时不会通关。
- 全部计划敌人死亡，冻结成绩时间和超时判定；敌方余弹可继续飞，即使造成全队死亡仍然通关。
- 玩家彻底团灭后若还有己方伤害，继续计时等待反杀；若没能在截止步前清掉所有计划敌人，超时失败。
- 截止步已到期伤害先结算，因此截止步完成击杀可通关。超时失败后弹体和场景立即冻结，不能事后反杀。
- 剩余伤害结束后锁定结果、冻结模型；UI等待0.5秒实际时间显示结果。等待不受播放倍率或暂停影响。
- 计时器同时用文字和颜色标识战斗中、等待反杀、用时已冻结、超时。当前无灼烧等持续伤害，仅预留待伤害判断扩展点。

## 自动检查

```powershell
.\tools\pve\Start-Pve.ps1 -Test
.\tools\pve\Start-Pve.ps1 -SmokeTest -Headless
.\tools\pve\Start-Pve.ps1 -SmokeTest
```

测试入口隔离APPDATA到 `artifacts/test-appdata`，生成日志与截图到Git忽略的 `artifacts/`。图形冒烟图为 `pve_editor.png`、`pve_tester_setup.png`、`pve_tester_result.png`、`pve_tester_timeout.png`。输入检查通过Godot Viewport事件流，不等同于原生Windows鼠标自动化验证。

个人想法文件 `LOCAL_IDEAS.md` 由本地Git排除规则忽略，不属于关卡格式或共享文档。
