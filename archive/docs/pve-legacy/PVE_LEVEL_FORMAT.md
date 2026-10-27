# PvE 关卡与阵容格式（schema v1）

本文说明 `data/pve/levels/*.json`（关卡）与 `data/pve/rosters/*.json`（玩家布阵）两个 JSON 文档格式、
硬约束，以及本仓库随附的三关内容、各自的设计意图与已实测可通关的布阵。

权威契约见 `archive/docs/pve-legacy/PVE_CONTRACT.md`（"JSON schema v1" 与 "Rules (authoritative)"）；
机器可读 schema 见 `data/pve/level.schema.json`、`data/pve/roster.schema.json`；
实际校验以 `scripts/pve/pve_level.gd` 的 `validate()` / `validate_roster()` 为准（schema 文件只是文档）。

加载流程（任何界面/脚本都应遵循）：

1. `PveLevel.load_level(path)` —— 读文件、`validate`、`normalize`；返回 `{level, errors}`，失败时 `level` 为空。
2. `PveLevel.decode_roster(level, json)` 或 `PveLevel.load_roster(path, level)` —— 得到运行时
   `placements: [{id, team:"red", class_id, position:Vector2(cell.x+0.5, cell.y+0.5)}]`。
3. `PveSim.start_level(level, placements)` —— 校验并开始（默认用 `rules.default_seed`）。
4. 循环 `step()` 直到 `get_status() == "finished"`，用 `get_result()` 读取 `victory` / `defeat`。

---

## 1. 关卡 JSON

```json
{
	"schema_version": 1,
	"id": "lvl_01_patrol",
	"name": "第一关：蜂群与重装",
	"description": "可选，作者注记",
	"map": {
		"width": 10,
		"height": 7,
		"deployment": ["1100000000", "1100000000", "1100000000", "1100000000", "1100000000", "1100000000", "1100000000"]
	},
	"rules": {
		"max_units": 4,
		"timeout": 60,
		"revives": 1,
		"revive_delay": 3,
		"default_seed": 20261018
	},
	"enemy_templates": {
		"swarmling": {"class_id": "warrior", "stats": {"hp": 12, "damage": 4}}
	},
	"spawns": [
		{"id": "swarm_pack_a", "time": 1.0, "template_id": "swarmling", "cell": [8, 2], "count": 12, "interval": 0.15, "wave": "swarm_a"}
	]
}
```

（上方 `enemy_templates.stats` 只写了两个字段用于示意；真实文件中 10 个统计字段必须全部给出，见 1.4 节。）

### 1.1 顶层字段

| 字段 | 必填 | 说明 |
| --- | --- | --- |
| `schema_version` | 是 | 只支持 `1`。 |
| `id` | 是 | 非空字符串，全局唯一；roster 的 `level_id` 必须与它一致。 |
| `name` | 是 | 字符串，显示名。 |
| `description` | 否 | 字符串，作者注记，不参与模拟。 |
| `map` | 是 | 见 1.2。 |
| `rules` | 是 | 见 1.3；对象内各字段可省略，省略时用默认值补齐。 |
| `enemy_templates` | 是 | 至少一个模板，见 1.4。 |
| `spawns` | 是 | 至少一条排程，见 1.5。 |

不允许未知字段：顶层、`map`、`rules`、每个模板、每个 spawn、每条 placement 出现多余键都会被
`validate()` 以字段路径报错。

### 1.2 `map` 与 `0/1` 部署语义

- `width`、`height`：整数，每维 `1..32`。
- `deployment`：字符串数组，行数必须等于 `height`，每行长度必须等于 `width`，
  每行**只允许**字符 `0` 和 `1`（不允许其它数字或字符）。
  - `1` = 允许**红方玩家**在该格部署；`0` = 该格不可部署玩家。
  - 语义是"部署格标记"，不是障碍：所有格子都可通行，单位可以走过 `0` 格，没有墙、碰撞体或目标点。
  - 至少需要一个 `1`，否则关卡非法。
  - 敌兵生成格 `spawns[].cell` **不受** `0/1` 限制（任意棋盘内格都可以），因为 `0/1` 只约束玩家。
  - 部署区形状决定关卡压力方向：贴边（如第一、三关左两列）是单向防守；居中（如第二关中间四列）
    会让两侧同时接敌，是"双向支援"关卡的必要条件。
- 玩家布阵时单位必须落在 `1` 格且一格一人；身体（半径）还必须完整在棋盘内（见第 3 节）。

### 1.3 `rules`

| 字段 | 默认 | 范围 | 说明 |
| --- | --- | --- | --- |
| `max_units` | 4 | `1..12` | 红方玩家单位数上限；roster 人数超过即非法。 |
| `timeout` | 120 | `> 0` 且 `<= 3600`（秒） | 硬性截止时间；达到即判 `defeat`（`reason: "timeout"`）。 |
| `revives` | 2 | `0..20` | 每名玩家的**额外命数**；`2` 表示最多 3 条命。死亡后按 `revive_delay` 在部署原点满血复活。 |
| `revive_delay` | 5 | `0..3600`（秒） | 死亡到复活的等待时间；`0` 也需要下一 tick 才复活。 |
| `default_seed` | 0 | 整数，绝对值 `<= 9007199254740991` | 默认随机种子：只影响等距索敌的随机抽样，不影响数值公式。**关卡必须显式写明**，复现结果依赖它。 |

规则补充（与模拟器实现一致）：玩家死亡计入 `deaths` 并扣 `revives_left`；敌兵永不复活；
玩家复活后满血、无无敌帧，且在下一 tick 才回到原点；胜利后显示时间冻结，但敌方残留弹体仍需结算
（victory tail）。

### 1.4 `enemy_templates` 与统计字段

`enemy_templates` 是 `template_id -> {class_id, stats}` 的字典，`template_id` 非空且唯一（字典键天然唯一）。

- `class_id`：必须是 `tank`、`warrior`、`mage`、`archer` 之一；决定攻击形态
  （`tank/warrior` 近战、`archer` 箭矢、`mage` 火球 AOE），**不看数值反推**。
- `stats`：必须**完整**给出下列 10 个字段，全部为有限数值，不接受未知统计字段：

| 字段 | 含义 | 校验要点 |
| --- | --- | --- |
| `hp` | 最大生命值 | 必须为正 |
| `damage` | 单次伤害 | `>= 0` |
| `attack_interval` | 两次出手的间隔（秒） | 必须为正，且 `>= windup + backswing` |
| `range` | 攻击距离（边缘到边缘） | `>= 0`；近战一般 `0.15` |
| `windup` | 前摇（秒），前摇中不可移动 | `>= 0`；**近战 `tank/warrior` 必须为 0** |
| `backswing` | 后摇（秒），后摇中不可移动 | `>= 0` |
| `move_speed` | 移动速度（格/秒） | 必须为正 |
| `radius` | 身体半径（格） | 必须为正且 `<= 0.5` |
| `projectile_speed` | 弹体速度（格/秒） | 远程（`archer/mage`）必须为正；近战填 0 |
| `aoe_radius` | 火球爆炸半径 | `>= 0`；仅 `mage` 生效，非法师填 0 |

模板只描述敌人。玩家四职业的基础参数固定来自 `scripts/battle_core/battle_config.gd`，
关卡**不能**也不应该覆盖玩家职业数值；`definitions` 参数留给未来扩展。

### 1.5 `spawns` 与时间语义

每条 spawn 描述一组敌兵：

| 字段 | 必填 | 默认 | 说明 |
| --- | --- | --- | --- |
| `id` | 是 | — | 非空且在 spawns 内唯一；用于生成敌兵单位 id（`__enemy/<id>/<序号>`）。 |
| `time` | 是 | — | **从战斗开始的绝对时间（秒）**；与死亡数、上一波是否清空完全无关。`>= 0`。 |
| `template_id` | 是 | — | 必须引用 `enemy_templates` 中存在的模板。 |
| `cell` | 是 | — | `[x, y]` 两个整数，必须在棋盘内（`x 0..width-1`，`y 0..height-1`）；允许重叠、允许与其他敌兵共格。 |
| `count` | 否 | 1 | `1..512`，本条排程生成的敌兵数量。 |
| `interval` | 否 | 0 | `>= 0`，同一条内相邻敌兵的间隔秒数；`0` 表示同一 tick 全部生成。 |
| `wave` | 否 | — | 作者注记字符串，会写进 `spawn` 事件，便于 UI 分组显示；不参与模拟逻辑。 |

生成时刻与约束：

- 第 `i` 个（`0 <= i < count`）敌兵的绝对时间为 `time + i * interval`；
- 时间换算为 tick 使用 `ceil(seconds / STEP)`（`STEP = 1/60`），即"不早于该时刻的第一个 tick"；
- 最后生成的敌兵时间 `last = time + (count - 1) * interval` **必须严格早于 `rules.timeout`**
  （`last < timeout`），否则关卡非法——这样"最后一波一定有机会登场"；
- 至少一条排程、至少一名敌兵；所有敌兵总数（`count` 之和）`<= 512`；
- 全关卡 spawn 记录会按 `(tick, spawn.id, 生成序号)` 排序后执行，与文件内书写顺序无关；
- 到点生成是该 tick 的第一步，之后才是索敌/移动/攻击；
- 短 `interval` + 密排 `time` 会让波及叠加（上一波未清空，下一波已登场），这是第三关的核心手法；
- 伤害/时间全部有限，不允许 `NaN`/`inf`；JSON 里整数可以写成 `1` 或 `1.0`，但字符串 `"1"` 与布尔值都不接受。

---

## 2. 硬约束速查

| 约束 | 值 |
| --- | --- |
| 地图每维 | `1..32` |
| 部署行 | 行数 = `height`，每行长度 = `width`，字符仅 `0/1`，至少一个 `1` |
| `rules.max_units` | `1..12` |
| `rules.timeout` | `> 0` 且 `<= 3600` |
| `rules.revives` | `0..20` |
| `rules.revive_delay` | `0..3600` |
| 敌兵总数 | `<= 512` |
| 最后生成时间 | `last`（最后一名敌兵的生成时刻）严格早于 `timeout` |
| id | 关卡 id、spawn id、模板 id、placement id 各自非空唯一 |
| 模板引用 | `spawns[].template_id` 必须存在 |
| 近战 `windup` | `tank/warrior` 必须为 `0` |
| 远程 `projectile_speed` | `archer/mage` 必须为正 |
| 数值 | 全部有限；整数字段必须是数学上取整的数值 |

---

## 3. 玩家布阵（roster）JSON

```json
{
	"schema_version": 1,
	"level_id": "lvl_01_patrol",
	"placements": [
		{"id": "p1_warrior", "class_id": "warrior", "cell": [1, 3]},
		{"id": "p2_mage", "class_id": "mage", "cell": [0, 2]}
	]
}
```

- `schema_version`：只支持 `1`。
- `level_id`：必须与所加载关卡的 `id` 完全一致，否则拒绝。
- `placements`：至少 1 名、至多 `rules.max_units` 名；
  - `id` 非空且文档内唯一；
  - `class_id` 必须是 `tank/warrior/mage/archer` 之一；
  - `cell` 必须是 `[x, y]` 整数，格子在棋盘内、部署字符为 `1`、一格一人；
  - 运行时位置 = 格心 `Vector2(cell.x + 0.5, cell.y + 0.5)`，**不接受**未吸附格心的坐标；
  - 单位的身体半径也必须完整在棋盘内（例如半径 `0.3` 的单位放在第 0 列/第 0 行是合法的，
    因为 `0.5 - 0.3 = 0.2 > 0`）。
- 不允许未知字段；不做静默裁剪或重定位：任何不合法都返回错误而不是"就近安放"。
- 玩家职业数值固定为 `battle_config.gd` 的四职业初值，roster 只能选职业，不能改数值。

---

## 4. 随附三关：三个策略验收样例

三关不是"同一套防线靠扩量变难"，而是各突出一个不同的决策点：

| 编号 | 策略 | 关卡 id | 关卡文件 | 布阵文件 |
| --- | --- | --- | --- | --- |
| ① | 群攻 vs 单体取舍 | `lvl_01_patrol` | `level_01_patrol.json` | `roster_01_patrol.json` |
| ② | 双向支援 | `lvl_02_breach` | `level_02_breach.json` | `roster_02_breach.json` |
| ③ | 增援叠加 + 复活空窗 | `lvl_03_siege` | `level_03_siege.json` | `roster_03_siege.json` |

所有数值都在本仓库 `artifacts/p4_run.gd` 临时运行器中实跑验证：关卡 JSON → `validate`/`normalize`
→ roster JSON → `decode_roster` → `start_level` → 循环 `step()` 到 `finished` → 断言 `victory`
（第三关额外断言"至少一条 `death` 事件 + 至少一条 `revive` 事件"）。
每关固定使用自己的 `rules.default_seed`，结果可复现。

### 4.1 关卡一览

| 关卡文件 | id | 默认种子 | 地图 | `max_units` | `timeout` | `revives` / `revive_delay` | wave 数 | 敌兵总数 | 最后生成 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `level_01_patrol.json` | `lvl_01_patrol` | 20261018 | 10x7（左两列） | 4 | 60 | 1 / 3s | 5 | 36 | 29.65s |
| `level_02_breach.json` | `lvl_02_breach` | 20261019 | 12x7（正中四列） | 4 | 75 | 1 / 4s | 8 | 18 | 32.60s |
| `level_03_siege.json` | `lvl_03_siege` | 20261020 | 12x8（左两列） | 4 | 60 | 2 / 3s | 8 | 24 | 15.60s |

#### ① `lvl_01_patrol` —— 群攻 vs 单体取舍

- 阵型：三波密集 `swarmling`（`hp=12`、同格、同速、彼此重叠）+ 夹着两个 `brute`（`hp=300` 单体高血量），
  最后一波在 29.65s 登场，共 36 名敌兵。
- 设计意图：蜂群单体血量只有 12，法师火球（伤害 35 + `aoe_radius=0.8`）一次能覆盖多只，
  射手（伤害 28、单目标）必须逐个点杀；反过来打 300 血的 `brute` 时，射手的单位时间输出更高。
  于是"多带法师还是多带射手"在同一关里有明确取舍，而不是纯数值堆叠。
- 可观察差异（运行器内的诊断布阵，非产品文件，同一关卡、同一种子）：
  - `warrior + 3 archers`（纯单体）：`victory`，36/36，用时 **34.733s**，战中阵亡 1 人并消耗 1 次复活；
  - `warrior + 3 mages`（纯 AOE）：`victory`，36/36，用时 **31.183s**，0 阵亡；
  - 正式布阵（2 法师 + 1 射手）与纯 AOE 同用时 31.183s、0 阵亡，但前排 `warrior` 只剩 76/180。
  纯单体阵容明显更慢且要付出复活代价，这就是"群攻 vs 单体"的可观察差异。

#### ② `lvl_02_breach` —— 双向支援

- 阵型：`map.deployment` 只有正中四列（第 4-7 列）是 `1`，左右两侧全部是 `0`（不可部署）。
- 敌兵**同时**从最左（cell x=0）与最右（cell x=11）等量出现：两侧各 3 名 `raider` → 各 2 名
  `skirmisher`（敌方射手）→ 各 2 名 `brute` → 各 2 名 `raider`，共 8 条 spawn、18 名敌兵，
  左右对称（同一侧的 time 完全相同，最后一批在 32.60s）。
- 设计意图：玩家被夹在中线，任何偏侧的布阵都会让另一侧直接压到中线上；两个近战分守两侧，
  远程各覆盖一边，是最直观的"同时支援两侧"的解法。
- 实测伤害分布印证了两侧都在交火：左翼 `archer` 掉到 92/100、右翼 `mage` 掉到 68/100，
  两名 `warrior` 分别 93/180 与 109/180。

#### ③ `lvl_03_siege` —— 增援叠加 + 复活空窗

- 阵型：8 条 spawn 以 `time` 间隔 2 秒、条内 `interval` 仅 0.3-0.6 秒连续投放，共 24 名敌兵
  （`raider` 近战 / `marksman` 敌方射手 / `pyromancer` 敌方火法 AOE / `brute` 重装），
  最后一波在 15.60 秒登场，远早于 `timeout=60`。
- 设计意图：上一波通常还没清空，下一波就已经叠加进来；敌方 `pyromancer` 的 `aoe_radius=1.1`
  会覆盖扎堆的玩家阵型，前排脆弱单位必定被打死，随后按 `revive_delay=3` 秒在初始部署点满血复活，
  复活空窗期内敌人继续压上，形成"倒下一个 → 空窗 → 补位"的节奏。该关必须真的死人、消耗复活，
  否则视为未达标。
- 实测死亡/复活时间线（同一个单位的两条记录间隔约 3.0 秒，即 `revive_delay`）：

| 单位 | 死亡时刻 | 复活时刻 | 结束状态 |
| --- | --- | --- | --- |
| `p1_tank` (tank) | 13.30 | 16.32 | deaths=2，revives_left=0，alive |
| `p4_warrior` (warrior) | 15.43 | 18.45 | deaths=2，revives_left=0，alive |
| `p3_mage` (mage) | 17.87 | 20.88 | deaths=1，revives_left=1，alive |
| `p2_archer` (archer) | 18.22 | 21.23 | deaths=1，revives_left=1，alive |
| `p1_tank` (tank) | 22.67 | 25.68 | 第二次死亡 → 第二次复活 |
| `p4_warrior` (warrior) | 24.37 | 27.38 | 第二次死亡 → 第二次复活 |

  共 **6 次 `death` 事件、6 次 `revive` 事件**，坦克与战士各耗尽 2 次复活机会后仍以胜利收场。

### 4.2 布阵构成

| 布阵文件 | 人数 | 职业构成（格坐标） |
| --- | --- | --- |
| `roster_01_patrol.json` | 4 | warrior `(1,3)`、mage `(0,2)`、mage `(0,4)`、archer `(0,3)` |
| `roster_02_breach.json` | 4 | warrior `(5,2)`、warrior `(6,4)`、archer `(4,3)`、mage `(7,3)` |
| `roster_03_siege.json` | 4 | tank `(0,4)`、archer `(1,4)`、mage `(0,5)`、warrior `(0,6)` |

三份布阵人数都等于各关 `max_units`；`cell` 全部落在该关 `1` 格、一格一人、身体完整在棋盘内。

### 4.3 实测结果

`elapsed_time` 为模拟实际时长（秒），`displayed_time` 在全部敌兵被击杀时冻结；`tick` 为结束时的定长步数。

| 关卡 | 策略 | result | reason | elapsed_time | tick | killed/total | spawned | 玩家死亡 | 复活事件 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `lvl_01_patrol` | ① | `victory` | `all_enemies_defeated` | 31.183 | 1871 | 36/36 | 36 | 0 | 0 |
| `lvl_02_breach` | ② | `victory` | `all_enemies_defeated` | 34.933 | 2096 | 18/18 | 18 | 0 | 0 |
| `lvl_03_siege` | ③ | `victory` | `all_enemies_defeated` | 28.133 | 1688 | 24/24 | 24 | **6** | **6** |

三关均为 `victory`，胜利时 `snapshot()` 为 `status: "finished"`、`time_frozen: true`、
`killed_enemies == total_enemies == spawned_enemies`；第三关额外满足"真实死亡 + 消耗复活 + 最终胜利"。

### 4.4 复验方法

临时运行器 `artifacts/p4_run.gd`（Git 忽略，不属于产品代码，不实现任何产品逻辑）串联上述流程并断言；
它还会为第一关额外跑两个诊断布阵（纯单体 / 纯 AOE），以及为第三关强制检查 death/revive 事件。
运行命令（注意 `APPDATA` 隔离到 `artifacts/test-appdata`）：

```powershell
$env:APPDATA='D:\notes\session5\practice\Duelist-Idle-Expedition\artifacts\test-appdata'
& 'D:\notes\session5\practice\Duelist-Idle-Expedition\.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' `
  --headless --path 'D:\notes\session5\practice\Duelist-Idle-Expedition' `
  --script res://.local/artifacts/p4_run.gd `
  --log-file 'D:\notes\session5\practice\Duelist-Idle-Expedition\artifacts\p4-run2.log'
```

退出码 `0` 表示三关全部 `victory` 且第三关出现 death + revive；任何一项失败都会打印 `FAIL:` 并以非 0 退出。

---

## 5. 修改关卡时的注意事项

- 改 `spawns[].time` / `count` / `interval` 后，记得重新核对 `last = time + (count - 1) * interval`
  仍严格小于 `timeout`，并重跑验证。
- `rules.timeout` 只是硬截止；胜利判定是"所有已计划敌兵都已生成且被击杀"，即使早于 `timeout` 也会立刻胜利。
- 波次之间如果棋盘上暂时没有敌兵，玩家会按原速走回初始部署点（不回复生命、不重置冷却），
  下一波生成会打断回程；因此波次间隔不要设得过大，否则只是浪费时间。
- 想把"复活空窗"演示出来，需要让敌方输出集中到单个单位上（本文第三关用敌方火法的 AOE +
  密集近战叠加实现），只提高总敌兵数量通常只会拉长战斗、不会制造死亡。
- 使用 `rules.default_seed` 之外的种子（在 UI 里改种子）会改变等距索敌的随机抽样，
  可能让原本的险胜变成失败；关卡文件里的种子是"已验证种子"，改动后请重跑验证。
- 玩家布阵的位置会显著影响结果：远程单位会在进入射程后停步，近战单位继续前压，因此远程单位
  通常更晚被贴脸；反过来若前排被清空，敌人会立刻转向后排。改动布阵后同样需要重跑验证。
