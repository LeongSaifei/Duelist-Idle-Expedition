# 战斗核心接口文档（旧实验与 PvE）

> 本文主体整理于 2026-10-22，保留 v4/v5/v6 实验核心与旧 PvE 的接口细节。“当前正式 PvE”等称呼是当时的状态，`experiments/` 中部分路径不在当前仓库。正式养成远征现已接入 v28，当前入口见 [战斗接入导航](integration.md)，核心说明见 [v28](BATTLE_CORE_V28.md) 和 [缓冲 API](BATTLE_CORE_BUFFERING.md)。不要据此替换当前游戏调用链。

历史接入过程见 [养成演进记录](../gameplay/GROWTH_SYSTEM.md) §17。


更新：2026-10-22。本文根据当前本地源码整理，描述已经实现的接口，不代表未来接口承诺。代码路径以仓库根目录为基准。适用 Godot 4.7.2 / GDScript。

## 1. 先选择正确的调用链

| 用途 | 入口 | 当前几何/功能 | 接入建议 |
| --- | --- | --- | --- |
| 当前正式 PvE 关卡、波次、复活与结算 | `scripts/pve/pve_sim.gd` | 继承正式 `scripts/battle_core/battle_sim.gd`，仍是圆形移动体/半径参数 | PvE 界面和关卡系统使用本入口 |
| 正式底层红蓝对战 | `scripts/battle_core/battle_sim.gd` | 圆形移动体；原 Battle Lab 已标为废弃 | 维护既有调用，不要误认为最新实验核心 |
| 点寻路＋受击形状实验基线 | `experiments/square_core/point_circle_v4/sim.gd` | 点移动、圆/静态矩形受击、每 tick 重选目标 | 最新实验体系的对照基线 |
| 网格可见性实验 | `experiments/square_core/point_circle_v5_grid/sim.gd` | v4 上替换运行时可见性为网格遍历 | 独立实验；本轮未获得性能收益 |
| 角区间可见性实验 | `experiments/square_core/point_circle_v6_polar/sim.gd` | v5 上增加逐导航顶点的角区间二分查询 | 独立实验；不确定情况回退网格 |

**v4/v5/v6 尚未接入正式 PvE。** 同名 `start()` 或 `snapshot()` 不代表配置格式、移动几何和玩法相同。不能只替换一个 `preload`，就让现有 PvE 自动获得点寻路。

下文第2—8节以 point-circle v4/v5/v6 为主，第9节说明正式 PvE 接口。一个实例的 `config.gd`、`sim.gd`、`terrain.gd`、`hurt_geometry.gd` 必须来自同一个版本目录。

## 2. 通用约定与生命周期

- 模拟器是 `RefCounted`，不是场景节点，无需 `add_child()`。
- 固定步长 `STEP = 1.0 / 60.0` 秒。`step()` **没有 delta 参数**，每次精确推进一个 tick。
- 状态机：`idle` → 成功初始化后 `running` → `finished`。未开始或已结束时，`step()` 不推进状态。
- 坐标：左上为原点，x向右、y向下；1格=1世界单位。格子 `(cx,cy)` 的部署位置为 `Vector2(cx+0.5,cy+0.5)`。
- 部署吸附格心、一格一人；开战后连续移动，单位可重叠。单位之间不构成导航障碍。
- 暂停、倍速、重置按钮、输入和结果展示由外层驱动负责。核心没有 `pause()`、`resume()`、`set_speed()` 或 `reset()` 方法。
- 重开：再次成功调用 `start(...)`，或创建新实例。失败初始化返回错误，不应被视为新战斗已经开始。
- 初始化同步进行，可能包含昂贵的导航预处理。外层应进入加载状态，不要把加载耗时算入战斗用时。
- 核心不读取墙钟和全局随机数；文件读取由配置层完成。相同输入、种子、核心代码和运行环境可复现；不承诺跨版本或任意平台逐位一致。
- 不直接修改 `_units`、`_terrain`、缓存等下划线成员；这些不是稳定接入接口。当前没有完整内部状态存档/恢复接口。

## 3. 模拟器公开接口

| 方法 | 返回 | 语义 |
| --- | --- | --- |
| `start(map: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {})` | `Array[String]` | 空数组=成功；非空=错误信息。`definitions` 为空时使用本版本默认职业表 |
| `step()` | `void` | 精确推进1 tick；不依赖渲染帧率 |
| `snapshot()` | `Dictionary` | 新建的展示数据；不清空事件。不是可用于恢复内部状态的完整存档 |
| `drain_events()` | `Array` | 取出自上次消费以来的事件副本，并清空队列 |
| `get_status()` | `String` | `idle` / `running` / `finished` |
| `get_result()` | `String` | 未结束为 `""`；底层对战结束为 `red` / `blue` / `draw` |
| `class_definitions()` | `Dictionary` | 本场使用的职业参数深副本 |
| `get_targeting_stats()` | `Dictionary` | 索敌诊断计数副本，不是游戏状态/评分接口 |
| `get_stage_stats()` | `Dictionary` | v4方案2帧内几何复用计数，不进入快照/事件 |

`start()` 的验证通过后才提交新对局；验证失败时旧对局可能仍在运行，调用方必须显式处理错误。不要捕获错误后继续把旧快照展示为新关卡。

底层对战的结算与PvE不同：一方或双方无人存活且弹体清完后结算；双方皆灭为 `draw`。到达超时时间的 tick 先处理攻击/伤害，再以 `draw` 结束，不能套用PvE胜负规则。

### 3.1 options

| 字段 | 默认值 | 要求/用途 |
| --- | --- | --- |
| `max_units` | `4` | 每队正整数上限，双方各至少1人；不是双方总人数 |
| `timeout` | `120.0` | 正有限秒数；最终转为整数tick |
| `retarget_interval` | `0.2` | 保留的正有限配置；v4/v5/v6仍每tick重选，不能用它降低重选频率。它参与路径缓存刷新周期 |
| `random_seed` | `0` | 运行时要求整数；0也是一个固定种子，并不表示自动按时间随机 |
| `target_epsilon` | `1e-5` | 正有限数；索敌近等距候选的随机选择容差，不是墙体几何容差 |

时间种子由驱动层生成一次并传入，之后记录到复现数据；不要每帧重新播种。

时间量化需区分：超时在底层 `start()` 中为 `max(1, round(timeout/STEP))`；前摇/后摇/攻击间隔等正时长使用 `ceil(seconds/STEP - 1e-6)`，零时长为0。有效攻击间隔至少1tick，且不小于量化后前摇与后摇之和。

## 4. 输入数据

### 4.1 map

| 字段 | 类型 | 含义 |
| --- | --- | --- |
| `id`, `name` | `String` | 地图标识和展示名称 |
| `width`, `height` | 正整数 | 棋盘格数 |
| `deployment` | `Array[String]` | 长度为height，每行width个字符：`1`红方可部署、`2`蓝方可部署、`0`不可部署 |
| `terrain` | `Array[String]` | 地形层；`.`地面、`#`障碍、`F`固定远程位；可省略为全地面 |

部署层与地形层相互独立。`0`只是不能初始部署，通常仍可通行；`#`不能部署且阻挡移动；`F`只允许法师/射手部署，部署者固定，但该格本身不阻挡其他地面单位，也不阻挡弹体。

实验核心按数学中心点检查移动与地图边界；显示身体可以伸入墙面或越出地图。障碍贴住地图边缘时，该段边缘不可通行，不能沿宽度为零的缝绕过障碍；开放的地图边缘和地图内部的墙面接触仍允许。相邻障碍的内部公共边属于整片墙的内部，不能作为通道；加载时生成可重叠的矩形覆盖，由可站立、扫掠、导航图与可见性缓存共同使用。墙不遮挡攻击视线或弹道，移动可见性检测不能当作远程攻击LOS规则。

### 4.2 placements

运行时数组元素：

```gdscript
{
    "id": "red_1",                       # 全场唯一、非空字符串
    "team": "red",                      # red / blue
    "class_id": "warrior",              # tank / warrior / mage / archer
    "position": Vector2(0.5, 1.5)
}
```

实验版可额外指定 `body_size: Vector2`、`hurt_shape: String`、`hurt_radius: float`。优先级为部署项覆盖职业定义；圆受击半径未明确指定时按 `min(body_size.x, body_size.y)/2` 解析。不要从 `snapshot()` 直接拼回部署项：快照包含额外字段且位置可能已经离开格心。

`hurt_shape="rect"` 时不允许再提供 `hurt_radius`，矩形半尺寸来自 `body_size/2`，对应职业 `move_speed` 必须为0。普通移动兵种使用圆受击；`body_size`不是移动碰撞箱。

### 4.3 definitions

键为四个职业ID的职业表。建议从同版本 `Config.classes()` 获取再修改，不手工拼残缺表。JSON配置加载器要求四职业配置齐全。

| 字段 | 单位/含义 |
| --- | --- |
| `hp` | 初始/最大生命，正数 |
| `damage` | 每次命中伤害，允许0 |
| `attack_interval` | 攻击释放间隔，秒 |
| `range` | 攻击者中心到目标受击形状边缘的距离，格 |
| `windup`, `backswing` | 前摇/后摇，秒；近战要求0前摇 |
| `move_speed` | 格/模拟秒；0表示不移动 |
| `body_size` | 正尺寸 `Vector2`，展示尺寸/矩形受击尺寸 |
| `projectile_speed` | 格/模拟秒；远程弹速须满足配置校验 |
| `aoe_radius` | 圆形AOE半径，格 |
| `hurt_shape` | 可选：`circle` / `rect` |
| `hurt_radius` | 可选：圆受击半径，正有限数 |

当前职业ID决定攻击种类：坦克/战士近战、法师火球AOE、射手追踪箭。这里没有自定义技能列表或自由注册新职业的接口。

## 5. 快照与事件

### 5.1 snapshot()

顶层固定字段：

| 字段 | 类型 | 含义 |
| --- | --- | --- |
| `random_seed`, `target_epsilon` | int / float | 本场复现参数 |
| `tick` | int | 已完成步数，初始化为0 |
| `time` | float | 底层对战为 `tick * STEP`，模拟秒 |
| `status`, `result` | String | 状态与结果 |
| `units` | Array[Dictionary] | 单位展示数据，包含已死亡单位 |
| `projectiles` | Array[Dictionary] | 当前仍存在的弹体 |

实验版单位字段：`id, team, class_id, position:Vector2, body_size:Vector2, hurt_shape, hurt_radius, hp, max_hp, range, fixed, target_id, phase`。

`phase`可能为 `idle / moving / windup / backswing / cooldown / dead`。`cooldown`表示已处于攻击范围内等待释放窗口，不表示必定静止到下一次攻击。`target_id=""`表示当前无目标。

弹体字段：`id, team, kind, position:Vector2, destination:Vector2, target_id, aoe_radius`；`kind`为 `arrow` 或 `fireball`。快照不暴露弹体完整伤害/速度及内部计时数据。

可以修改返回的展示数据而不反写核心，但它不是不可变对象；多个展示消费者共享同一份返回值时仍需自行约定。JSON持久化须显式把 `Vector2` 转成 `[x,y]`，并处理导航查询中的 `INF`，不要依赖自动字符串化。

### 5.2 drain_events()

每条事件公共字段：`tick:int, time:float, type:String`。事件时间是产生事件的当前tick起点，刚执行完 `step()` 后快照tick已加1；二者相差一个步长是正常的，不要自行校正事件时间。

| type | 附加字段 |
| --- | --- |
| `attack` | `source_id, target_id, kind, position`；表示攻击释放，不是前摇开始 |
| `projectile_spawn` | `projectile_id, source_id, target_id, team, kind, position, destination, aoe_radius` |
| `hit` | `source_id, target_id, position, kind, aoe_radius`；火球爆点的target_id可为空 |
| `damage` | `source_id, target_id, amount, position, kind`；一个AOE可能对应多条伤害 |
| `death` | `unit_id, team, class_id, position` |
| `result` | 底层对战为 `result`；PvE还有reason、clear_time |

事件是增量反馈，快照是当前状态。多步追帧时应按顺序消费/汇总每步事件，不能只读取最后一帧事件。`drain_events()`只有一个队列，建议由统一驱动消费后分发，避免UI、录像、日志分别调用导致互相“抢走”事件。核心队列不会自动限制为10/300条；那是界面日志策略，外层需及时消费。

### 5.3 索敌与攻击约定

- v4/v5/v6中，存活且不在前摇/后摇的单位每tick重选目标。
- 先选当前可攻击目标，按中心到目标受击边缘最近；否则比较到任一合法攻击位置的路径长度，不可达者排除。近等距再按现有规则筛选并用本场种子RNG抽样。
- 固定输出位只选当前能攻击的目标，不移动追敌。
- 前摇开始后锁定目标，发射时不因目标离开射程而取消；目标已死/失效则取消。法师爆点取释放时位置；箭追踪锁定目标，不会因为其他单位经过而改打其他人。
- 后摇期间不移动。移动决策读取同一tick初位置，再统一提交；同tick伤害先收集、后统一处理死亡。
- 圆目标普通攻击有效距离为 `range + target.hurt_radius`，不再加攻击者自身尺寸；矩形目标为中心到目标AABB距离≤range，攻击位置集合是圆角矩形。

## 6. 最小接入示例

### 6.1 初始化实验核心

```gdscript
const CoreConfig = preload("res://experiments/square_core/point_circle_v4/config.gd")
const CoreSim = preload("res://experiments/square_core/point_circle_v4/sim.gd")

var sim = CoreSim.new()
var battle_paused := false
var speed := 1.0
var accumulator := 0.0

func begin_example() -> Array[String]:
    var map := {
        "id": "api_example", "name": "接口示例",
        "width": 5, "height": 3,
        "deployment": ["11022", "11022", "11022"],
        "terrain": [".....", "..#..", "....."]
    }
    var placements := [
        {"id": "r1", "team": "red", "class_id": "tank", "position": Vector2(0.5, 1.5)},
        {"id": "b1", "team": "blue", "class_id": "warrior", "position": Vector2(4.5, 1.5)}
    ]
    var errors: Array[String] = sim.start(
        map, placements, CoreConfig.classes(),
        {"max_units": 1, "timeout": 120.0, "random_seed": 20261022}
    )
    if errors.is_empty():
        accumulator = 0.0
    return errors
```

切换v5/v6时，两处preload都换成同一版本目录。这里选择v4是性能对照基线，不是在承诺v4已经满足hardest最大20ms目标。

### 6.2 外层固定步驱动

```gdscript
func advance_view(delta: float) -> Dictionary:
    var events: Array = []
    if not battle_paused and sim.get_status() == "running":
        accumulator += delta * speed
        var steps := 0
        while accumulator >= CoreSim.STEP and steps < 8 and sim.get_status() == "running":
            sim.step()
            events.append_array(sim.drain_events())
            accumulator -= CoreSim.STEP
            steps += 1
    return {"snapshot": sim.snapshot(), "events": events}
```

这是驱动函数片段，由宿主 `_process`/`_physics_process` 调用。8步是示例追帧上限，不是核心参数；剩余积压仍保留，不能偷偷扩大STEP或清零积压来假装不卡顿。单步按钮暂停时直接调用一次 `step()` 并消费事件。重开时清理驱动层积压和旧表现对象。

竞速以同版本的模拟tick/通关时间计分，不以设备真实耗时计分。倍速只影响墙钟推进速度，不应改变同输入的模拟结果。

### 6.3 从实验JSON加载

```gdscript
var loaded: Dictionary = CoreConfig.load_file(
    "res://experiments/square_core/point_circle_v4/fixture_normal.json"
)
if loaded.errors.is_empty():
    var data: Dictionary = loaded.data
    var errors: Array[String] = sim.start(data.map, data.placements, data.classes, data.options)
    # 只有errors为空才切换界面为运行状态。
```

配置层：`load_file(path:String)->Dictionary`、`normalize(data:Variant)->Dictionary`，统一返回 `{errors:Array, data:Dictionary}`，失败时data为空。`normalize`校验JSON格式并将二元素坐标数组转为运行时Vector2，不是任意版本的迁移器。

实验文件 `format="point-circle-battle-v1"`，必需顶层键为 `format,map,classes,placements,options`；可选说明键 `fixture_id,notes`。JSON中的position/body_size使用 `[x,y]`，不接受旧职业字段 `radius`。未知字段可能被严格拒绝。

地图可携带 `map.crossings` 标注桥面和陆路。文件加载器校验其格子范围，战斗内核继续从 `terrain` 读取通行性与定点格。标注格式见[关卡美术与主题](MAP_THEMES.md)。

## 7. 导航与受击几何接口（高级接入）

普通战斗接入只调用Sim；关卡工具、调试器或独立几何实验需要时才直接使用Terrain。不要从外部并行改写同一个Terrain的缓存。

| Terrain方法 | 返回/说明 |
| --- | --- |
| `configure(map:Dictionary)` | 重置并配置地图，旧查询缓存失效 |
| `prepare_navigation(body_sizes:Array)` | 预处理；点核心传 `[Vector2.ZERO]`。仅有一个点导航配置，body_size不增加移动净空 |
| `kind_at(cell:Vector2i)` | `.` / `#` / `F`，越界视为墙 |
| `is_fixed(position:Vector2)` | 是否固定输出位 |
| `position_clear(position:Vector2, body_size:Vector2 = Vector2.ZERO)` | 数学中心是否合法；body_size为兼容参数，忽略 |
| `segment_clear(a:Vector2,b:Vector2,body_size:Vector2 = Vector2.ZERO)` | 线段移动净空，允许接触边界/角；不是攻击遮挡检测 |
| `can_attack(unit:Dictionary,target:Dictionary)` | 基于受击形状的攻击范围判定 |
| `route_to_point(unit:Dictionary,destination:Vector2)` | `{reachable:bool,distance:float,path:Array[Vector2]}` |
| `route_to_attack(unit:Dictionary,target:Dictionary)` | 同上；目的地是合法攻击位置，不一定是敌人中心 |
| `distance_to_attack(unit:Dictionary,target:Dictionary)` | 只求距离，返回float；不可达为INF，不生成最终路径数组 |
| `distance_to_attack_bounded(unit:Dictionary,target:Dictionary,max_distance:float)` | 有限返回值是精确距离；INF可能是不可达，也可能证明超出上界＋内部余量，不能一律视为不可达 |
| `attack_route_upper_bound(unit:Dictionary,target:Dictionary)` | 经当前几何验证的可行路线长度上界，或INF；不是精确最短距离，也不是可以直接拿来索敌的结果 |
| `advance(position:Vector2,path:Array,distance:float)` | 返回沿折线前进后的Vector2，不修改传入单位 |
| `begin_query_batch()` | 单次索敌阶段的批次边界；Sim自行调用，外部不要在其阶段中插入 |
| `debug_graph(body_size:Vector2 = Vector2.ZERO)` | 点导航图展示数据，非可修改内部图接口 |
| `navigation_stats()` | 预处理/缓存/查询计数，用于诊断；不是逐函数毫秒数 |

路径不含起点，通常包含终点；起终点已重合时成功路径也可以为空。失败路径 `{reachable:false,distance:INF,path:[]}`。位置与长度单位均为格。单位查询字典至少要提供合法position；涉及追击时还要提供正确range、move_speed、fixed及目标受击元数据，缺字段默认值可能令单位被视为不可移动。建议使用经配置初始化的数据，不拼“只有position”的攻击查询。

`hurt_geometry.gd`的静态辅助函数：`shape_of`、`radius_of`、`half_of`、`attack_reach`、`edge_distance`、`can_attack`、`area_hits`、`swept_hit_fraction`。最后一个返回首次命中的线段参数 `t∈[0,1]`，无命中为INF；它不是世界距离。导航可见性与hurt几何职责独立。

## 8. v5/v6加速模块接口边界

| 模块/方法 | 含义 |
| --- | --- |
| v5 `GridVisibility.configure(width:int,height:int,original_rects:Array,clear_rects:Array)` | 建立占用位图和格子→矩形索引；两矩形数组按索引对应 |
| `GridVisibility.segment_clear(a:Vector2,b:Vector2)->bool` | 需已配置；调用方负责地图边界前置检查。模块保留有限数检查，不是任意地图输入的完整验证器 |
| v6 `PolarVisibility.configure(vertices:Array,clear_rects:Array,bounds:Rect2)` | 建立每个导航顶点的有序角事件与区间解析支持边 |
| `PolarVisibility.try_segment(a:Vector2,b:Vector2)->int` | `1`可见、`0`阻挡、`-1`无可信答案，必须回退网格；不能把-1当作bool使用 |
| 两模块的 `stats()` / `set_counters_enabled(bool)` | 诊断；验收跑分默认关闭计数 |

`segment_clear_trusted` / `try_segment_trusted` 只供Terrain内部：调用前已保证地图配置就绪、坐标有限且在允许边界内。独立工具优先使用防御入口并自行完成边界校验。

角表只按精确Vector2匹配已有导航顶点；不能把“接近整点”的坐标四舍五入后查表。不是所有整点都必然有表。事件方向、近轴、窄区间和浮点边界会返回-1。区间内用解析支持边求距离，不能用相邻 `(theta,length)` 做线性插值。

截至本次测试，hardest开场最大耗时≤20ms仍未达到，v5/v6没有测出加速。性能数据和正确性证据见 `.local/artifacts/square_core/point_circle_visibility_v5_v6/REPORT.md`；不要把诊断计数、快照格式或版本名称当作性能保证。

## 9. 正式PvE接口

### 9.1 初始化调用链

```gdscript
const PveLevel = preload("res://scripts/pve/pve_level.gd")
const PveSim = preload("res://scripts/pve/pve_sim.gd")

var pve = PveSim.new()

func begin_pve(level_path: String, roster_path: String) -> Array:
    var loaded: Dictionary = PveLevel.load_level(level_path)
    if not loaded.errors.is_empty():
        return loaded.errors
    var roster: Dictionary = PveLevel.load_roster(roster_path, loaded.level)
    if not roster.errors.is_empty():
        return roster.errors
    return pve.start_level(loaded.level, roster.placements)
```

现有配套文件例如：`data/pve/levels/level_04_wave_chain.json` 与 `data/pve/rosters/roster_04_wave_chain.json`。

`start_level(level:Dictionary,placements:Array,definitions:Dictionary = {},options:Dictionary = {})->Array[String]`。玩家只提供红方阵容，蓝方由关卡生成表创建。请调用 `start_level`，不要调用继承的 `start` 来绕过波次/复活初始化。

默认definitions来自正式 `scripts/battle_core/battle_config.gd`，仍使用 **radius** 字段；不要传实验版的body_size/hurt_shape参数表。`start_level`当前只从options读取 `random_seed` 和 `target_epsilon`；timeout、max_units由关卡rules决定，retarget_interval也不是该入口的覆盖参数。

### 9.2 文件、关卡和阵容工具

| PveLevel静态方法 | 返回 |
| --- | --- |
| `load_level(path:String)` | `{level:Dictionary,errors:Array}`；已验证并normalize |
| `validate(level:Variant)` | `Array[String]`；检查当前关卡格式 |
| `normalize(level:Dictionary)` | 标准化关卡Dictionary；不替代validate |
| `map_for(level:Dictionary)` | 转为底层战斗地图 |
| `validate_roster(level:Dictionary,placements:Array,definitions:Dictionary = {})` | `Array[String]` |
| `decode_roster(level:Dictionary,data:Variant)` | `{placements:Array,errors:Array}`；JSON cell→运行时Vector2 |
| `encode_roster(level:Dictionary,placements:Array)` | roster JSON字典；无法按格心编码时可能为空 |
| `load_roster(path:String,level:Dictionary)` | `{placements:Array,errors:Array}` |
| `save_level(path:String,level:Dictionary)` | `Array[String]` |
| `save_roster(path:String,level:Dictionary,placements:Array)` | `Array[String]` |

PvE关卡使用 `schema_version=1`，不是 `point-circle-battle-v1`。完整关卡/布阵字段和AI编辑约束见 `archive/docs/pve-legacy/PVE_LEVEL_FORMAT.md` 及 `data/pve/level.schema.json`，实际校验以PveLevel为准。

没有waves时spawns.time为开局绝对时间；有waves时time为本波相对时间，清波后等待该波wait_after_clear再启动下一波。最后一波不执行结束后的等待。波间等待也计入总用时，不能据静态预览推算下一波的绝对启动时刻。

### 9.3 推进、快照与结算

PvE继承 `step / snapshot / drain_events / get_status / get_result / class_definitions`。固定步驱动方式同第6节。运行中不要混用PveSim与实验Sim的状态。

| 字段 | PvE含义 |
| --- | --- |
| `status` | 同底层：idle/running/finished |
| `result` | 未结束为空；结束为 `victory` / `defeat`，没有red/blue/draw |
| `time` | 展示/评分时间；敌人全清后冻结为clear_time |
| `elapsed_time` | 实际已推进模拟秒，胜利尾段仍可能增加；不是墙钟时间 |
| `time_frozen` | 敌人已全清或已finished；不意味着胜利尾段必须停止step |
| `phase` | `combat / wave_wait / last_stand / victory_tail / finished` |
| `reason` | 通常结束后为 `all_enemies_defeated / timeout / party_wiped / stalemate`，未结算可为空 |
| `timeout` | 当前关卡时限，模拟秒 |
| `spawned_enemies, total_enemies, killed_enemies` | 敌人生成/计划/击杀数量 |
| `next_spawn_time` | 已知的下次全局模拟生成时刻；-1表示未知或没有，不能统一理解为不会再出怪 |
| `players` | 每玩家 `{id,class_id,deaths,revives_left,alive,revive_in}`；revive_in无计时为-1 |
| `wave_mode` | 是否清波衔接 |
| 波次模式附加字段 | `wave_index`从1开始、`wave_count,current_wave_id,wave_started_at,wave_wait_remaining,wave_results`；无需等待时wave_wait_remaining为-1 |

PvE单位快照来自正式底层，包含 `radius`，没有实验版 `body_size/hurt_shape/hurt_radius`。`wave_results`元素含 `id,name,started_at,cleared_at,duration,wait_after_clear`，时长均为模拟秒。复活沿用玩家id，但新生命不能继续承受上一条追踪箭的锁定。

额外事件：

| type | 附加字段 |
| --- | --- |
| `spawn` | `unit_id,template_id,wave,position,team` |
| `revive` | `unit_id,position,team` |
| `wave_start` | `wave_id,wave_index,wave_count` |
| `wave_clear` | `wave_id,wave_index,wave_count,clear_time,duration,wait_after_clear` |
| `clear` | `clear_time` |
| `result` | `result,reason,clear_time`；失败时clear_time可能为-1 |

当前结算规则：

1. 当步效果处理后，全部计划敌人已生成且全部被击杀，冻结通关用时；存在敌方残留弹体则进入victory_tail，继续step直至尾段清完。此后胜利不撤销，最后同归于尽仍通关。
2. 未达成通关时，到达时限以timeout失败；因此时限最后一步恰好清场可以通关。
3. 玩家全灭且无待复活，先等待我方仍可能造成伤害的弹体，进入last_stand；救场清敌转胜利，未清敌且超时仍失败。
4. 当前波无待生成/待复活/波间等待/弹体或未来伤害/未完成前后摇，双方均无未来行动机会时，以stalemate失败。零伤害但能行动的组合仍交给超时。

`has_pending_damage(team:String)->bool`是未来持续伤害的扩展钩子，目前主要检查弹体；不是已实现灼烧/DoT系统。增加持续效果后必须同时维护推进和该钩子，否则可能提前判负或僵局。

**0.5秒结果展示延迟属于PveTester界面，不属于PveSim。** `status==finished`时应立即停止模拟；界面可以再用真实时间延迟展示。反之，只有time_frozen而status仍running时必须继续推进胜利尾段。

## 10. 尚未提供的接口与维护要求

- 暂无统一的“正式/实验核心适配器”、完整状态恢复、热更新地图、运行中改职业参数、网络同步或联网匹配接口。
- 未来PvP若采用同关卡竞速，应先固定相同关卡、职业数值、规则版本和种子，再比较PvE的冻结通关时间；当前没有签名、反作弊或权威服务端验证。
- 核心版本、配置格式、受击几何、时间量化或结算顺序改变时，需要更新本文件和对应回归测试。尤其不能只保持方法签名不变就宣称行为兼容。
- 更新顺序：公开签名 → 输入/快照/事件字段 → 时序与错误语义 → 可运行示例 → 版本迁移说明。性能统计必须区分初始化、Sim.step和UI/日志，不把headless计时当完整游戏FPS保证。

### 源码核对入口

point-circle各版本目录中的 `config.gd / sim.gd / terrain.gd / hurt_geometry.gd`；v5的 `grid_visibility.gd`；v6的 `polar_visibility.gd`；正式 `scripts/battle_core/battle_sim.gd`、`scripts/pve/pve_sim.gd`、`scripts/pve/pve_level.gd`。本文件未变更这些接口，只整理当前事实。
