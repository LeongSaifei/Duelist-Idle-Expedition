# COORDINATOR — PvE parity (2026-10-28)

角色：轻量协调者（新上下文 1/10）。只读 CONTRACT.md，只转发任务卡，不改代码。
所有实现所有权已分开：A/B/C/D/E 各自文件互不重叠；root 负责入口、启动脚本与本地集成实测。

## Agent 状态

| 卡 | 范围（见各自卡） | Subagent ID | 状态 |
|---|---|---|---|
| A_DATA | A_DATA.md | b6cf35bf-6658-43c1-96c4-354eb92284e1 | **完成 11:1x**（full_precision 已修；未跑 Godot） |
| B_CORE | B_CORE.md | c3a1b033-2536-476e-9a75-86e66b971123 | **完成 11:0x**（seed 缺陷已修；未跑 Godot） |
| C_TESTER | C_TESTER.md | e713585f-7fd3-4a77-be25-3e6be30fd66f | **完成 11:0x**（仅静态检查；未跑 Godot） |
| D_EDITOR | D_EDITOR.md | ac44b7d3-2e80-409e-8d30-f597c62a97b4 | **完成 11:0x**（仅静态检查；UI 未实测） |
| E_PREVIEW | E_PREVIEW.md | 02345f8f-d3b3-444a-8345-69ce3689abd9 | **完成 11:02**（仅静态检查；待 root 实测） |
| F_TESTS | F_TESTS.md | cdb99c70-8264-4912-8f90-06cc2c48c66e | **完成 11:3x**（仅测试自身 fixtures 修正；未跑 Godot） |

启动时间：2026-10-28T10:52+08:00（Asia/Shanghai）。

## 下发给 worker 的统一约束
- 只读 CONTRACT.md + 自己的卡 + 必要最小代码；不读旧聊天、不读 LOCAL_IDEAS.md。
- 不嵌套 subagent、不执行 Git、不运行 Godot、不并发跑重型测试（root 集成后统一实测）。
- 只写自己卡允许的文件；发现别人文件的问题只写进交接，不代改。
- 保留：现有 point_circle 核心；未提交职业调整 tank7 / warrior24 hp160 / mage12 / archer15。
- 禁止对角缝地图保存/加载/启动；地图合法性复用 tools/battle_lab/scripts/map_legality.gd。
- 依赖他人模块时按 CONTRACT.md「统一接口」先按合同假设接口，不等不代做。
- 完成后写交接（<=800字，位于同目录，卡上未指定则 `<卡名>_HANDOFF.md`），写完即停。

## 接口基线（来自 CONTRACT.md）
- schema_version=1；stats.radius 仅为圆形受击半径/绘制尺寸，不作寻路碰撞半径；range 为攻击者中心到目标受击边缘距离，不自动加减半径。
- compat_config.gd：静态 classes/class_ids/class_fields/validate_classes/map + 部署辅助；classes 由最新核心默认值转换出 10 个标量（body_size->radius）；to_point_classes 把 radius->body_size/hurt_radius 并保留 range。
- PveSim extends res://scripts/battle_core/point_circle/sim.gd；start_level(...) -> Array[String]；step/snapshot/drain_events/get_status/get_result 同核心。
- BufferedPlayback（归 B）：begin_level(...) + advance/pause/resume/single_step/reset/close/status/snapshot/drain_events/diagnostics；预填 60 / capacity 180；后台线程独占 PveSim。
- UI 公开接口同旧 Tester；main.tscn 由 root 创建用 pve_tester.gd；编辑器 editor.tscn 独立，预览全屏 overlay 且退出恢复草稿/阵容/种子。

## 补充接口（root 转达，已转发对应 worker，未新增代理）
- D_EDITOR：新增 `signal back_requested` 与 `func request_back() -> void`；脏文档先确认，确认后才 emit；严禁在 request_back 内直接退出整个应用（不 quit/不切主场景）；界面"返回战斗台"按钮调用 request_back。root 负责嵌入 editor 并连接 back_requested 恢复红蓝台。
- C_TESTER：现有 `back_requested` / `set_back_available(true)` 保留不变。
- B_CORE：优先把 BufferedPlayback 确切方法签名（参数名/默认值/返回类型/信号）写进 B_CORE.md 卡，供 C 照读；实现可随后继续。

## C_TESTER 完成要点
- pve_tester.gd 战斗切到固定 1x 后台 BufferedPlayback（advance/pause/resume/single_step/close 走 B 卡），删除倍率、旧导航预热、UI 自行 step；日志 10/300（展开自动 pause、收起不 resume）、阵容独立读写、seed/新种子/重试、输入锁、0.5s 真实结果显示保留；职业默认只读 compat（warrior160 等）；新增 BufferLabel/DefaultsLabel，**移除 SpeedOption**；预览优先 set_context（1/2/3 参自适应）并兼容 set_level；back_requested / set_back_available / 旧 API 保留。
- board_view.gd：绘制半径取 point snapshot radius（回退 body_size/hurt_radius）；调试射程环改用 range（不再加自身半径）。
- is_loading()/loading_progress() 改报缓冲状态（status/queued/prefill/capacity）。
- 待 root：旧测试若引用 SpeedOption 需同步修改；E 的 set_context 为 2 参版本，与 C 的自适应调用兼容。

## A_DATA 完成要点
- 新增 pve/compat_config.gd（旧 UI shim）：classes/class_ids/class_fields（10 标量含 radius）/validate_classes/validate_class_definition、default_map/maps、deployment_code(_at)/terrain_kind_at/allowed_team_at/is_deployment_allowed/player_cell_allowed、validate_map、to_point_classes/to_point_class/to_point_template(s)/point_to_legacy。职业数值全从 point_circle/config.gd 现算（radius=min(body_size)/2，float32 原值 0.300000011920929），未硬编码、未改 config。
- pve_level.gd：删旧 battle_terrain 圆 position_clear 预热，改用 point_circle/terrain.gd 点 position_clear（每次只建 1 个地形实例，不 prepare_navigation、不构图）；出生/部署改点语义；map_for 只输出红方 1；新增 point_classes(definitions={}) / point_enemy_classes(level)；_validate_terrain 追加 map_legality.validate_map。
- _write_json 改为 JSON.stringify(data,"\t",false,true) full_precision；save_level 写 normalize(level)，load_level 返回 normalize(parsed)。
- data/levels/hard_7x10_6v10.json 六处对角缝已重排为 15 障碍无缝隙布局（id/rules/spawns/roster 未动；fixtures 旧副本未动）；level.schema.json 与注释统一新语义口径。
- 待 root 实测确认 T13 往返；B 注意 template.stats(radius) 不能直喂核心，用 Level.point_classes()/point_enemy_classes(resolved)。

## B_CORE 完成要点
- 修复：pve_sim.gd start_level 的 options.random_seed / target_epsilon 不再强转，取原始 Variant 交父类 _parse_options 校验；失败路径在提交前返回，不碰 _map/_terrain/_units/_rng/_events/_tick、不调 _reset_terrain()（出生 F 判定用局部 Terrain 探针）。T11 五项应转 PASS。
- 交付：pve_sim.gd（重写移植 + 修复）、buffered_sim.gd（worker 调 start_level）、buffered_playback.gd（begin_level/pause/resume/single_step/reset/status/drain_events/diagnostics，固定 1x）。
- 遗留：T13 三项 "round trip equals normalize" 在 pve_level save/load（A 文件，已转告 A 与 full_precision 同源排查）；T15 level_03_siege「必胜阵容」在 point 模型下 17/24 团灭，疑 fixture 预期过期，待 root 判定（合同已声明旧碰撞战果不保证）。

## D_EDITOR 完成要点
- 仅改 tools/battle_lab/pve/pve_editor.gd。新增 `signal back_requested`、`func request_back() -> void`：有弹窗直接返回；战斗测试/情报预览未退出时拒绝并提示；先 flush 未提交输入判 dirty，脏才确认，确认后 emit；不脏直接 emit；绝不 quit/切场景。
- 工具栏新增「返回战斗台」按钮（node name BackToLabButton）只调 request_back。
- 接线（root）：editor.tscn 根 Control 挂该脚本，connect("back_requested", 恢复红蓝台)；隐藏编辑器保留内存草稿。
- 职业默认全取 compat_config.classes/class_ids/class_fields（编辑器内旧数值常量已删）；保存/打开/战斗测试统一 _validate_level + map_legality.validate_map，对角缝拒绝落盘/启动，保存失败不写盘。
- 情报预览改调 set_level(normalized 副本, [])，顺序 add_child → full rect → set_level。

## 遗留给 root 的两项（C 已停写，未代改）
1) pve_tester.gd:1967 附近地形文案仍旧语义（"墙挡近战"），应为"墙只挡移动，索敌/近战/弹体/AOE 无视墙，F 可被近战和远程攻击"。
2) ~~hard_7x10_6v10.json 对角缝~~ → A 已重排为 15 障碍无缝布局（fixtures 下旧副本未动，如需同步由 root 决定）。

## root 首轮实测（2026-10-28 11:0x）
- 新 main / editor 场景均可 headless 启动；适配旧测试：预览模型 122/122、预览 board 58/58 通过。
- 缺陷1（→B）：start_level 的 options.random_seed 被 int() 强转，错误字符串被接受并重置旧对局。要求把原 Variant 交给 _parse_options 校验，失败须保持状态/RNG/events。日志 .local/artifacts/pve-parity-20261028/test_pve_core.log。
- 缺陷2（→A）：_write_json 仍 JSON.stringify(data,"\t",false)，compat 派生 radius≈0.300000011920929 往返丢精度，致 core 3 项 + waves 1 项失败。改为 full_precision=true，不四舍五入。旧第三示例阵容降伤后失败属平衡变化，不凑旧 golden，root 分类。
- 已通知 C/D/F 收尾交接后停写，root 接手集成；未增代理。

## root 第二轮实测（2026-10-28 11:2x）
- A/B 修复后：旧 core 仅剩**旧第三关平衡预期 2 失败**（352 通过）；种子校验与精度往返问题已通过。
- F 规则首轮 70/81，日志 .local/artifacts/pve-parity-20261028/test_pve_rules.json / .log。已让 F 核对测试自身：①class_ids 可能 Array[String] vs Array 比较；②negative seam 误用会标记成功的 _start helper；③nav fixture 墙格部署非法；④schedule/wave 时刻需读真实事件确认。要求不先改实现凑测试，修完交接即停。
- 资源约束：root 需尽快接手（电量 16%→13%），不再增代理。
- 末条转 F：test_pve_ui.gd:399 `var seed_before := tester.current_seed()` 推导失败，改显式 `var seed_before: int`，并顺手扫同类 := 推断；规则 fixtures 修完即交接停止，UI 其余运行交 root。C/D/E 已停，A 已停，B 已停；仅 F 收尾。

## 最终状态：全部 worker 已停止（协调结束）
- F 修测试自身：class_ids 改逐元素比较；schedule:all_killed 跑到真正结束且 attack_interval=STEP；waves 用事件 started_at/cleared_at 推 0.1/0.3 等待；nav fixture 改仅 row3 可部署、修 actually_moved 起点采样；seam 负例直调 start_level 断言报错+快照不变；UI 的 seed_before 及同处变量显式类型。
- 待 root 实测：rules 复跑（waves 节奏/nav 取点/seam 是否接入 Level.validate）、UI 首轮（依赖节点名 Start/Pause/Reset/LogToggle/LogLabel、open_intel_preview/can_preview_intel、SpeedOption 已移除）。
- 待 root 决策：旧第三关平衡 2 失败归类、pve_tester.gd:1967 地形文案、fixtures/ 下 hard_7x10_6v10 旧副本。

## 记录
- 5 个 worker 已并行启动，初始状态 running。
- 已向 D/B/C 转发上述接口补充。
- 新增 F_TESTS（第 6 个 worker，总计 1+5+1=7/10）：只写 tools/battle_lab/pve/tests/ 下 headless 规则/UI 验收测试，不改实现、不运行 Godot，root 统一跑。
- E_PREVIEW 完成（pve_preview.gd / pve_preview_model.gd 注释 / board 未改）：文案改为新语义（range=中心→受击边缘只加目标半径；radius=受击与绘制、非寻路碰撞；墙只挡移动；出生受击圆不得压墙/越界），新增 set_context/get_state 兼容接口，0.2s 空档等原契约不变。未跑 Godot；依赖 A 的 compat_config.gd 才能加载。已把 A/D 待改点转发给 A、D。
- B_CORE 已将 BufferedPlayback 确切签名写入 B_CORE.md 末尾（RefCounted、不发信号、advance 返回 {session_id,tick,snapshot,events} 包数组、single_step 仅暂停态、预填60/容量180、固定1x、无 tick0 包），已转告 C_TESTER 与 F_TESTS 照读。
- 待 root：入口/启动脚本、集成、Godot 实测、entry 与 check 脚本。
