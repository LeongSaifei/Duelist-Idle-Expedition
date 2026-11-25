# 双队并行远征与标签页（方案 + 落地记录）

**状态：已实现（2026-11-25）。** 本文写作时是一份方案，落地过程中两处口径被调整过（旅团人数上限、
槽位与职业解耦），正文已按最终实现改正。细节仍以源码与测试为准。

日期：2026-11-25。适用范围：`scripts/models/expedition_provider.gd` 一线、存档结构、远征页面与旅团名额。

已确认的口径（2026-11-25 定）：

- 最多 **2 队**，同一成员不能同时在两队。
- **两队不能打同一关**（同一时刻一关只归一队）。
- **二队与一队完全平等，任何奖励都不打折**。
- **旅团人数上限抬到 12**（当前营火满级够 10 人 = 两队各 5）；二队随时可用，只要人手够。
- 出征流程：地图底部选队 → 点关卡 → 出征 → **界面自动挪到这一队的战场**，顶部标签行保留「地图」，
  随时点回去改选关卡（自动挂机再开一场时不抢视图）。
- 一队打起来之后，**在地图上点别的关卡不会把这一队换走** —— 退出战斗只能点该队标签里的撤退，
  或者关掉整个关卡界面。二队同理。
- 战斗界面顶部显示这一场的参战成员（名字 + 职业）。

## 1. 现状盘点：人数到底被什么卡住

| 量 | 改动前 | 改动后 | 位置 |
| --- | --- | --- | --- |
| 旅团总人数上限 `roster_cap` | `min(6, 4 + camp/6)`，营火 12 级起封顶 6 | `min(12, 4 + camp/5)`，营火 30 级 10 人、40 级 12 人 | `game_data.gd` |
| 旅团硬上限 `ROSTER_LIMIT` | **6** | **12** | `game_data.gd` |
| 身份槽位 `SLOTS` | **6 个**，且必须是六职业的一个排列 | **12 个**；前 6 个职业各一，后 6 个允许重复 | `game_data.gd` |
| 单队上限 `party_cap` | `min(5, 2 + camp/4)` | 不变 | `game_data.gd` |
| 单队费用预算 `party_budget` | `9 + (camp-1)` | 不变（每队各算一份） | `game_data.gd` |
| 运行态 | 一个 `run` + 一个 `stage_index` | 每队一个 provider 实例 | `expedition_provider.gd` |

**为什么原来是 6，以及怎么解开的。** 原来是三重夹：

1. `ROSTER_LIMIT = 6`，`roster_cap()` 到 6 就封顶；
2. `Data.SLOTS` 只有 6 个槽位身份，存档校验要求成员 id 属于 `SLOTS` 且**不重复** —— 第 7 个人没有 id 可用；
3. 真正卡死的是**槽位与职业被捆成"一职业一人"**：六个槽位就是六职业的一个排列，
   所以人数天花板天然等于职业数（6）。而旅团网格又是**一张立绘一张卡**，
   同职业的两个人会挤在同一张卡上互相顶掉 —— 这就是当初不敢放开重复的原因。

解开办法不是硬加两个槽位，而是**把"身份"和"职业"拆开**：

- 槽位（身份）有 12 个，各自有名字和**专属立绘**，一辈子不变；
- 职业只有 6 种，可以重复；前 6 个槽位仍然把六职业各排一次，保证这一局六条材料线都拿得到；
- 立绘跟着**槽位**走、全局不重复（`VISUAL_POOLS`），所以同职业的两个人长得不一样，
  网格上不会有第二个人消失。

## 2. 数值后果

两队平等、不打折，意味着满编双队的刷关产出约是现在的 1.8–2 倍（视两队实力差）。这会加快营火与材料的推进速度。按你的要求不做折扣，也不动关卡奖励；如果之后觉得太快，可调的是关卡奖励或营火成本，不是"给二队偷偷打折"——那会让玩家觉得二队是次等公民。

另一个不变量：**追随者只看首通**（`followers() = cleared.size()`），双队刷关不会让决斗门槛变松，"原地刷钱刷出 Boss"这条路依然堵着。

另一个不变量：**追随者只看首通**（`followers() = cleared.size()`），双队刷关不会让决斗门槛变松，"原地刷钱刷出 Boss"这条路依然堵着。

## 3. 数据层：存档结构

### 3.1 字段

不重构成 `teams: [[],[]]`，而是保留 `party` 当一队、新增 `party_b` 当二队：

```gdscript
state.party    # 一队：沿用，不动（game_model.gd 里 22 处引用 + 测试引用全部继续有效）
state.party_b  # 二队：默认 []，空数组表示"二队没编人"
```

理由：`state.party` 被 22 处代码引用（编队、快照、居所、成就、导出），改名等于把一次功能开发做成一次全仓重构。等真要做 3 队时再统一成数组。

### 3.2 校验（`save_store.gd`）

在现有 `party` 校验之后追加：

- `party_b` 必须是数组，**允许为空**，长度 ≤ `Data.PARTY_LIMIT`。
- 每个 id 必须存在于 `roster`、不能重复。
- **`party` 与 `party_b` 交集必须为空** —— 这是"人员不能重复"的第一道执法点；运行时 `can_join()` 再挡一次。

一队仍要求非空（保持现状），二队可以为空。

### 3.3 版本与迁移

- `CURRENT_VERSION` 6 → **7**；`_migrate()` 补 `if migrated.version < 7: migrated.party_b = []`；`Data.starting_state()` 的 `version` 改 7 并加 `"party_b": []`。
- 代价：v7 存档在旧版客户端里会命中"存档来自较新版本，已暂停自动保存"（`save_store.gd:99`）。选它而不是"不抬版本号"，是因为另一条路会**静默丢掉二队编制**——旧代码不认识 `party_b`，读进来正常跑，下次保存就把它覆盖掉了。宁可让旧客户端响一声。
- 代码回退不受影响：v7 档在旧代码里只是多一个未知键，`validate()` 不因为多余字段判损坏。

### 3.4 编队动作

`execute(action, id)` 的 `id@option` 编码扩一层：

- `party_slot` 接受 `角色@槽位@队伍`（`parts[2]`，缺省 0）；
- `party`（加入/移出）接受 `角色@队伍`。

`availability()` 按队伍取 `party_cap()` / `party_budget()` / 该队当前成员；跨队重复返回"该成员已在第 X 队"。

模型侧新增 `party_of(team)`、`party_cost_of(team)`、`party_cap_of(team)`（两队同额，真正卡总数的是旅团人数）、`can_join(team, id) -> {ok, reason}`。

## 4. 运行层：每队一个 provider 实例

### 4.1 结构

**最终没有做成"一个 provider 里挂多条 lane"，而是每队一个 provider 实例。**
两种做法都能跑，选后者的理由是改动面积：lane 化要把 `run / stage_index / _seed / _repeat_clock /
_last_snap / _settle_advance / _countdown_shown / _result_text / _push_clock` 全部搬进一个子对象，
再把每一步都改成"循环里的第几个"，等于把整个结算逻辑重新排一遍；而一个实例一份状态天然就是对的。

```gdscript
func _init(game_model: RefCounted, team_index := 0) -> void:
	model = game_model
	team = team_index

var team := 0
var peers: Array = []      # 同场的其他队，只用来回答"这一关是不是别人在打"
```

`main.gd::_setup_expedition_teams()` 建 `Data.EXPEDITION_TEAMS` 个实例、互挂 `peers`、
一次性 `bind_providers([...])`，`_process` 里逐个 `tick`。

### 4.2 信号签名一个都没改

```gdscript
signal battle_changed(snapshot: Dictionary)      # 原样
signal activity_changed(title, description, fraction)  # 原样
```

方案里原本打算给每个信号加 `team` 首参，落地时改成了**控制器用 `.bind(i)` 绑定下标**：
provider 自己的快照签名保持单队时的样子，`i` 由连接时固定下来。
好处是所有现有直调（测试里 9 处 `Provider.new`、6 处 `_settle()` 直调）都不用改；
代价是 `unbind` 不能用 `is_connected(method)`（绑过的可调用体已经不是方法本身），
只能遍历 `get_connections()` 按方法名前缀断（见 `expedition_controller.gd::unbind_provider`）。

同一个原因，`signals.ui` 一侧也保持了原样：`page.set_map(..., team_index := 0)` 这类
带默认值的尾参只用于"按队存进字典"，不是新协议。

### 4.3 空转与占用

- 空闲 provider（`run` 不活跃且没有倒计时）不推任何战斗快照，标签也不显示。
- `_stage_gate(index)` 先问 `occupied_by(index)`：该关号已被另一队占用（对方 `run.active()`
  或还在结算倒计时里）时返回 `{"ok": false, "reason": "一队正在此关作战。"}`。
  **自己不算占用**，否则玩家刚点完一关就再也打不开它。
- `map_presentation()` 每个 location 增两个字段：`"busy_team"`（-1 空闲）、`"busy_label"`（"二队"），界面不拼文案。
- 注意：`request_stage()` **不查门禁**（选关只是挪光标），门禁在 `preparation().valid` 与
  `request_start()` 两处生效。所以"选中一关"和"打这一关"是两个动作，地图上钉子会被禁用，
  但状态栏会给出一句能读懂的理由。

### 4.4 结算与自动继续

每队一套 `_repeat_clock`，互不干扰。结算面板只在**正在看这一队**时显示；否则该队照常算奖励、
照常 5 秒后自动进入下一关/重开，只在标签上亮角标。`settle_map / settle_retry / settle_next / abort_run`
作用在 `page.viewing_team` 那一队上（看地图时退回 `selected_team`）。

## 5. 界面

### 5.0 视图状态

页面只需要两个状态，加一个"在看哪一队"：

```gdscript
var viewing_team := -1   # -1 = 地图；0/1 = 正在看第 N 队的战场
```

- **出征会把界面挪到这一队的战场**（2026-11-25 用户改的口径，早前是"出征后留在地图"）。
  玩家刚点了出征，想看的就是打起来的样子；顶部标签行整体保留，点「地图」随时回去改选关卡。
- 落点是 `ExpeditionController._on_start()` → `page.focus_team(selected_team)`。
  `focus_team()` 只在 `team_snaps` 里真有这一队时才切 —— 出征被拒（没编队 / 关卡锁着）时
  没有战场快照，切过去只会是一片空白，比不切更糟。
- **自动挂机不走这条路**：倒计时结束自己再开一场时不抢视图。玩家那时可能正站在地图上看，
  把他拽回战场等于抹掉他刚做的操作。
- 点标签 → `viewing_team = 该队`；点标签「地图」或结算面板的「返回地图」→ `viewing_team = -1`。
- 该队 `settle_map()` 或撤退后，标签消失；若正在看它，自动回地图。

### 5.1 顶部标签行

新增 `scripts/views/expedition_team_tabs.gd`，插在 `ExpeditionPreparation/FullView` 里、`ArenaHost` **之前**（地图和战斗都在它下面，切页时标签不消失）。复用现成 `TabButton` 主题变体 + `ButtonGroup`（`residence_page.tscn` 的 People/Monsters 就是这个写法）。

标签构成：固定第一个 `地图`，后面每个**有战场**的队伍一个（`run.active()` 或倒计时中）。

| 状态 | 文案 | 视觉 |
| --- | --- | --- |
| 地图 | `地图` | 选中态加底 |
| 战斗中 | `一队 · 风语林地 3` | 红点 |
| 结算 / 倒计时 | `一队 · 战报 3s` | 金点 |
| 非当前视图有新战报 | 同上 + 角标 `!` | 金点闪一次 |

紧凑模式（`size.y < 400 or size.x < 800`，见 `expedition_page.gd:108`）只显示 `一队` + 状态点，关卡名进 tooltip。标签行固定 22px，最小窗口 760×300（`window_layout.gd:9`）下不能靠挤掉地图来塞它，`map_view` 的高度下限从 96 收到 88。

### 5.2 底部选队

`PreparationRow` 左侧加一列 `队伍：[一队 4/4] [二队 2/4]`（两个 `TabButton`）。点它切换**操作对象**：

- 编队网格（`party_grid` + `formation` 拖拽）显示该队的成员；
- 关卡摘要显示该队的 `stage_index` 与奖励；
- 「出征」= `request_start(selected_team)`。

顶部标签与底部选队是两件事，但互相联动：点顶部标签看二队的战场时，底部同时切到二队，看完可以直接接着编队；底部切队不改变顶部视图。

**队伍空了怎么办**：选中队伍没有成员时，关卡摘要位置显示 `无可用队伍`，出征按钮禁用，理由写在现有 `status` 行（"这一队还没有人，从右侧把成员拖进来"）。二队初始就是空的，玩家第一次点二队会看到这句话。

#### 5.2.1 编队的三个手势（2026-11-25 补齐）

| 手势 | 结果 |
| --- | --- |
| 开编队面板 → 点候选架上的人 → 点空出征位 | 放进那个位置（`party_slot_requested`，带 `team`） |
| 开编队面板 → **直接点一个已有人的出征位** | **把 TA 移出这一队**（`party_removal_requested`，带 `team`） |
| 不开面板 → 点已有人的出征位 | 跳到居所并选中这位成员（看详情） |

第二条以前是**死点击**（什么都不发生）：模型层 `toggle_party(id, team)` 早就支持两队，但没有任何 UI 路径把 `team` 传下去，于是成员一旦进了二队就再也拿不出来 —— 居所那条"拖回名录"只认一队。一队至少留 1 人由模型拦（"至少保留 1 名出战成员"）。

候选架同时把**被另一队带走的人**排到后面、打上 `一队` / `二队` 角标并禁用（tooltip 写"已在二队 · 先从那一队移出"）。以前他们和待命的人长得一模一样，点下去才被拒，给空队编队时只能一个个试。

### 5.3 地图队标

`busy_team >= 0` 的钉子画队色边框 + 队名角标；点它 = 切到那一队的战场（不是"再开一队"）。被另一队占用的钉子点击无效，提示占用方。

### 5.4 战斗界面顶部的参战名单

`expedition_battle_layer.gd` 的 HUD 现在是"标题 + 波次行"两行，加第三行：

```
参战  阿岚 · 剑士   小满 · 游侠   白露 · 牧师
```

- 数据由 provider 放进快照（`snapshot["roster_line"] = [{name, job}, ...]`），界面不查 `Data`。职业必须走 `Data.archetype_of_member(member)`，不能拿 `member.id` 当职业（那是槽位号）。
- 字号 10，单行、不换行、超宽截断，完整名单进 tooltip。
- 战场高度 < 120 时退化成 `参战 3 人`（tooltip 仍是全名），避免 HUD 吃掉战场。这个阈值需要目测调一次。

### 5.5 浮窗

`floating_status` 那行 `编队 4/4 · 费用 12/13` 改成 `一队 4/4 · 二队 2/4`；进度条跟随**选中的队伍**；另一队有事件（通关/失败）时闪一行提示，点了进远征页并切到那队。

居所页本轮不改（它继续代表一队），但在编队区加一行提示：`二队在远征页的底部切换`。

## 6. 逐文件改动清单（实际）

| 文件 | 改什么 |
| --- | --- |
| `scripts/models/game_data.gd` | `EXPEDITION_TEAMS` / `PARTY_KEYS`；`starting_state` 版本 7 + `party_b`；`SLOTS` 6→12；`VISUAL_POOLS`；`default_archetype` / `visual_of_slot`；`slot_hero` 覆盖立绘；`roll_slots` 12 槽可重复；`normalize_slots` 改成"修非法值 + 补不撞的立绘"；`ROSTER_LIMIT` 12 + `ROSTER_STEP` 5 |
| `scripts/models/game_model.gd` | `party_key` / `party_of` / `available_members` / `can_join` / `party_cost_of` / `party_cost_delta` / `teams_snapshot` / `_team_from_parts` / `_team_label`；`toggle_party(id, team)`；`execute` 的 `party_slot` 与 `party` 读队伍号；`availability` 跨队判定；`restore_state` 双队夹紧 + 跨队去重；`snapshot` 增 `teams` |
| `scripts/services/save_store.gd` | `CURRENT_VERSION = 7`；双队循环校验 + `claimed` 互斥；`_migrate_v6` 补 `party_b`；`_slots_block` 透传 `visual` |
| `scripts/models/expedition_provider.gd` | `team` / `peers`；`occupied_by`；`_stage_gate` 占用门禁；`map_presentation` 的 `busy_team` / `busy_label`；`_party_ids` 按队取；`roster_line`；`_decorate`；`_team_text` 带队名与空队文案 |
| `scripts/controllers/expedition_controller.gd` | `bind_providers` + `.bind(i)`；`provider_at` / `_active` / `_viewing`；按队转发；`unbind` 按方法名前缀断连 |
| `scripts/views/expedition_page.gd` | `selected_team` / `viewing_team`；`team_snaps` / `team_maps` / `team_prep`；标签行与底部选队；`focus_team()` 出征后跳战场；按队刷新编队/摘要 |
| `scripts/views/expedition_team_tabs.gd`（新） | 标签行：地图 + 各队状态、角标、`drop_extra` |
| `scripts/views/expedition_battle_layer.gd` | HUD 带「一队/二队」+ 第三行参战名单 + 低高度退化成「参战 N 人」；结算标题带队名 |
| `scripts/views/party_lineup.gd` | `present(..., caption)`：居所那条固定显示「一队出阵」，不再假装是全部编制 |
| `scripts/views/game_view.gd` | 浮窗两队人数与费用 tooltip；卡片状态写「Lv.N · 一队/二队」；图录已上阵角标取两队之和 |
| `scripts/main.gd` | `_setup_expedition_teams()`：建实例、互挂 `peers`、`bind_providers`、逐帧 tick |
| `tests/test_runner.gd` | 新增 `_test_expedition_two_teams()`（10 条）；`_test_unlocks` / `_test_slots_repair` 改成新契约（12 槽、可重复职业、立绘不撞） |
| `tests/gameplay/test_lobby.gd` | `_roll_shape` 改成 12 槽：名字/立绘唯一、前六槽仍是六职业各一 |

## 7. 实施顺序与验收结果

| 阶段 | 内容 | 结果 |
| --- | --- | --- |
| P0 存档 | `party_b` + 版本 7 + 迁移 + 互斥校验 | 完成，`test_saves` / `_test_migration` 绿 |
| P1 双实例 | 每队一个 provider，`team = 0` 时行为与旧版逐位一致 | 完成 |
| P2 双队运行 | 两套 tick、占用门禁、成员互斥、每队 preparation | 完成，`_test_expedition_two_teams` 绿 |
| P3 槽位扩容 | 12 槽位、职业可重复、立绘与槽位绑定、招募上限 12 | 完成，`_test_unlocks` / `_test_slots_repair` / `_roll_shape` 绿 |
| P4 界面 | 顶部标签、底部选队、出征后跳战场（地图标签保留）、空队文案、战场名单 | 完成，人工目测 760×300 与常规窗口 |
| P5 回归 | 全量 + `ui_refinement` + `ui_smoke` | 全量 **1706 项 / 0 失败**；`ui_refinement` 93 项；`ui_smoke` 仍是那 18 项历史红 |

## 8. 测试计划（实际落地）

新增 `_test_expedition_two_teams()`，12 条断言：

1. 每个 provider 只读自己那一队的编队（两队**人数故意不同**，否则读错也看不出来）。
2. `roster_line` 的 job 取的是**按本局槽位映射算出来的职业**，不是槽位号。
3. 摘要文案点名"一队/二队"。
4. 一队正常开战。
5. 开战快照本身带 `team_label` 与这一场的 `roster_line`（HUD 只读快照，不自己查模型）。
6. 同一关：二队能选中但打不开，理由里点名谁在打。
7. 二队 `request_start()` 不会加入同一关。
8. `occupied_by` 只认别人，不认自己。
9. 换一关之后两队 `run.active()` 同时为真、`stage_index` 不同。
10. 一队结算只给自己上倒计时，二队 `_repeat_clock` 仍是 0。
11. 同一关、同样首通状态，两队结算的金币/木材/秘银**逐位相等**。
12. 空队文案是"无可用队伍"，不是"出战 0 人"。

**变异验证**（逐条做过，把 bug 放回去都会变红）：

| 变异 | 变红的断言 |
| --- | --- |
| `_stage_gate` 不看 `occupied_by` | 6、7、8 |
| `occupied_by` 不跳过 `self` | 8 |
| `_party_ids` 读回共享的 `state.party` | 1 |
| `roster_line` 用槽位号当职业（`hero.id`） | 2 |
| `_team_text` 空队写成"出战 0 人" | 12 |
| `_decorate` 不写 `team_label` | 5 |
| 二队结算乘 0.5 | 11 |

两条**差点漏掉**的教训，记在这里免得下次重犯：

- 断言 1 最初两队都是 2 人，`_party_ids` 读错也照样绿 —— 断言必须让"对/错两条路"结果不同。
- 断言 2 最初用默认身份（槽位号 == 职业）测，且拿 `job != id` 当条件，同样是恒真 ——
  必须**先掷一批身份**并要求二号位掷到的职业组和游侠不同（一号位被开局规则钉死在前排，测不出来）。

## 9. 风险与回退

| 风险 | 应对 |
| --- | --- |
| 两队同时 tick 顶爆帧时间 | P2 结束前用 `docs/battle/BATTLE_CORE_BUFFERING_METRICS.json` 同一口径实测；超过 8ms 就把非当前视图的那队降到 30Hz 逻辑步进（视觉看不出来） |
| v7 存档让旧客户端停写 | 提交前提醒组员同步；`.before-reset-` 备份机制不变 |
| 出征后自动跳战场，玩家想改选关卡却找不到地图 | 标签行常驻「地图」，点一下就在；被拒（没编队/关卡锁着）时不跳，不会停在空白战场 |
| 打起来之后手滑点别的钉子把队伍挪走 | `request_stage()` 在 `run.active()` / 倒计时期间直接拒绝，并提示"先到该队标签里撤退"；开战后 `_emit_map()` 让钉子当场熄掉（2026-11-25 修复，旧行为是"静默中止再切过去"） |
| 1100 行难以回退 | 本地按 P0–P5 分五次提交，推送时 squash 成一条 |

## 10. 提交计划

- 目标分支：直接进 `main`（与其他组员一致）。
- 提交信息草稿：`feat(expedition): 双队并行远征 + 标签页与底部选队`
  正文写清：`party`/`party_b` 与存档 v7、同关占用、两队完全平等（无折扣）、出征后跳战场的视图规则、非当前队不推快照的原因、战场名单口径、测试与变异验证结果。
- 推送前必跑：全量单测、`tests/ui/test_ui_refinement.gd`、`--smoke-test`（18 项历史红逐条对照）。
