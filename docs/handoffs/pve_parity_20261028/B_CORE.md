# B_CORE
先读同目录CONTRACT.md，按需读参考文件。

所有权：tools/battle_lab/pve/pve_sim.gd、buffered_sim.gd、buffered_playback.gd。将已复制最新旧PvE sim完整移植至最新point_circle父类，依赖A的compat和level。自己unit构造应具备父类所需body_size/hurt_shape/hurt_radius/fixed全部字段，terrain只预处理一次point图；清理所有旧radii/NavigationAtlas hook。保留合法路径归位、每tick索敌、复活生命代际箭清理、waves和完整结算/僵局。start_level校验失败必须不改变旧战斗/RNG/terrain；先validate再提交。动态敌方/复活加入后清理失效route/stage缓存，避免复用旧生命。通用缓冲脚本复制当前point版本，worker.start_level而不是start，预填/队列保留。尽早在本卡写确切Playback接口供C使用。可参考point核心构造/position_toward_point/has_pending_damage等实际符号，缺的局部补足，不能改父类。

## C 使用的确切 Playback 接口（已定稿，先于实现写入）
文件 tools/battle_lab/pve/buffered_playback.gd，class extends RefCounted，主线程独占，
**不 emit 任何信号**（无 signal 声明）；后台线程只跑 PveSim。事件只随包/队列交给主线程。

```gdscript
func begin_level(level: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {}, buffer_options: Dictionary = {}) -> Array[String]
func advance(delta: float) -> Array[Dictionary]
func pause() -> void
func resume() -> void
func set_paused(value: bool) -> void            # pause/resume 的等价开关（兼容旧调用）
func single_step() -> Dictionary                # 仅暂停时有效；返回 1 个包或 {}
func step_once() -> Dictionary                  # single_step 的别名，语义相同
func reset() -> void                            # = close()：清空显示/队列/统计，可再次 begin_level
func close() -> void                            # 幂等；关闭后台线程
func status() -> String                         # idle/loading/buffering/playing/paused/finished/error/stopped
func get_status() -> String                     # status() 的别名
func snapshot() -> Dictionary                   # 当前已消费到的不可变快照深拷贝；未开始时 {}
func drain_events() -> Array                    # 返回并清空“已消费包”内的事件（tick/time/type/...）
func get_result() -> String                     # 仅 status()=="finished" 后暴露，否则 ""
func get_errors() -> Array[String]
func diagnostics() -> Dictionary                # {producer, displayed_tick, underflow_count, budget_limited_calls, consumed_ticks, errors}
func get_stats() -> Dictionary                  # 兼容旧适配器；= 诊断主体（不含 errors）
```

约定：
- advance() 返回**本次消费的包** `{session_id,tick,snapshot,events}`，每包只返回一次；
  首个就绪帧只安装 tick0 快照并返回 []；加载期间不累积墙钟。
- 预填 60 / 环形容量 180（与 point_circle/buffered_sim 默认一致），可由 buffer_options 覆盖；
  status=="buffering" 表示欠载，不要补帧，也不要把未来包提前展示。
- 战斗固定 1x：不提供倍速接口（无 set_speed）；step_once 仅在暂停时可用。
- 尚无 tick0 包；tick0 由 snapshot() 在首次就绪后给出（tick==0）。
- 结果只从 get_result()/snapshot()["result"] 在 finished 后取，禁止提前读取生产者结果。

补充（C 必读）：
- 关卡/阵容/数值校验在**后台 worker**里做，所以 begin_level() 的返回数组通常为空；
  输入错误的权威来源是 advance() 后的 status()=="error" 与 get_errors()（事件/错误只会随包推进出现）。
  想显示"开始失败：…"，请在 advance() 返回后检查 status()/get_errors() 再进战斗。
- 包的 snapshot 就是 PveSim.snapshot()：含 tick/status/result/units(带 radius)/projectiles/
  phase("combat"/"wave_wait"/"last_stand"/"victory_tail"/"finished")/reason/spawned_enemies/
  total_enemies/killed_enemies/next_spawn_time/elapsed_time/time_frozen/players/wave_*。
- 事件（packet["events"] 或 drain_events()，二者只选一个用）类型：spawn/revive/wave_start/
  wave_clear/clear/attack/hit/projectile_spawn/damage/death/result。

## 交接
状态：实现完成，未跑 Godot（按合同由 root 统一实测）。

改动文件（只动本卡范围）：
- tools/battle_lab/pve/pve_sim.gd：整份重写移植到 point 核心。父类 start() 不参与，start_level 先
  validate（level/compat classes/roster/options）全通过后才提交；旧圆形避障、NavigationAtlas、
  多半径预热、_radii_from_units 全删；_reset_terrain() 复用父类唯一 ZERO 点图预处理。
  单位由父类 _resolve_body_size/_resolve_hurt_fields 构造，含 body_size/hurt_shape/hurt_radius/
  fixed/range 等全部 point 字段；range 原值（中心到受击边缘）。
- tools/battle_lab/pve/buffered_sim.gd：核心版复制，仅 worker 改 PveSim.start_level(level,…)；
  预填60/容量180/环形队列/线程关闭语义不变。
- tools/battle_lab/pve/buffered_playback.gd：核心版复制，start→begin_level，新增 pause/resume/
  single_step/reset/status/drain_events/diagnostics，去掉倍速接口（固定1x）。
- 本卡：Playback 精确接口 + C 必读补充。

对外接口：见上方两节；PveSim.start_level(level,placements,definitions={},options={})->Array[String]；
snapshot 含 phase/reason/players/wave_*/spawned/killed/next_spawn_time/time_frozen，units 补 radius；
事件 spawn/revive/wave_start/wave_clear/clear/result；result="victory"/"defeat"，
reason="all_enemies_defeated"/"party_wiped"/"stalemate"/"timeout"。

首轮实测修复（root 反馈）：options.random_seed/target_epsilon 现以**原始 Variant** 交给 _parse_options，
不再 int()/float() 强转；"bad"/0.0 等非法值在提交前返回错误，旧对局/RNG 流/events 队列完全不变
（对应 T11 的 5 项失败）。

已知未验证项：
- 未编译/未运行：GDScript 类型推导、多行 lambda、super 调用、动态 Dictionary 访问均未实测。
- 用 A 的 compat_config.classes/validate_classes/to_point_classes/to_point_templates 与 pve_level
  validate/normalize/validate_roster/map_for 的合同签名；未改 A 文件。
- 线程版开战错误是异步的（advance 后 status()=="error"）。
- PveSim._classes/class_definitions() 现在返回 point 定义（旧 UI 若需 radius，用 compat.classes）。

给别人：
- C：按钮开战走 BufferedPlayback.begin_level；同步 PveSim.start_level 仅留给纯测试。旧的
  _navigation_radii()/prepare_navigation_step 预热门禁已无意义（point 只预热 ZERO），请删掉或绕过；
  start_level 是同步重活（建点图），不要放主线程按钮里。不要调 set_speed。事件二选一
  （packet.events 或 drain_events()）。
- D/E：预览/编辑器不要驱动 PveSim；关卡 schema 未改，sim 只读关卡，不写文件。
- root：固定 1x；未触碰 config 数值（tank7/warrior24/hp160/mage12/archer15 未改）；日志/UI 未动。
  日志里另两类失败不在本卡文件：T13 的 3 项是 pve_level 的 save/load 往返（A 文件）；
  T15 level_03_siege「claimed winning roster」=旧碰撞模型战绩预期，按合同新 point 模型本就不保证
  旧战果（17/24 团灭），需 root 决定改 fixture 还是改阵容，我没有改动该断言或关卡。