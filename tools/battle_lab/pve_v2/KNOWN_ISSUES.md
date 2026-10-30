# PvE v2 已知问题与限制

更新：2026-10-28。范围仅 `tools/battle_lab/pve_v2/`。旧 PvE、共享核心、旧教程均未改动。

## 已确认实现、但需读者知道的边界

1. **僵局只由超时收尾**：己方全灭且无己方有效余伤会**立即**判 `party_dead`（契约要求）；
   但"己方存活却永远走不到/打不到敌人"这类僵局不做每 tick 可达性搜索，走到本波截止步由
   `timeout` 收尾。理由：避免每 tick O(玩家×敌人) 全图寻路；契约允许超时收尾。
2. **索敌零随机**：v2 重写 `_select_enemy_id`，epsilon 平手改为确定性几何（前向角、顺时针侧、
   自然 id）；路线等长"严格更短才替换、相等保留先到者"。旧模式的随机抽样仍在旧代码里。
3. **terrain 等键稳定性**：共享 `scripts/battle_core/point_circle/terrain.gd` 的
   `sort_custom` 等键顺序不稳定，v2 用 `v2_sim.gd` 内的 `V2StableTerrain` 覆盖
   `_sort_candidate_indices`（相等 lower 按候选下标升序）并由 `_reset_terrain` 实际使用；
   其余等键排序点逐条结论见 `HANDOFF_B.md` §5（共享文件未改）。
4. **重整动画中的画面是展示近似**：2 秒 reorganize 的中点用 `body_size=2*radius`、`fixed` 由
   F 格+远程职业推导重建阵容与敌阵；动画结束后第一帧开波帧会以 `v2_run` 真值覆盖。
   仅影响动画期间画面，不影响模拟、碰撞、计分。
5. **预览空阵容**：`v2_preview_model.build` 对空 placements 跳过 `validate_roster`，
   走 `engine_setup(..., {"allow_empty_placement": true})` 展示完整敌阵/图鉴；实战开场仍然拒绝空阵容。
   空阵容下点单位不伪造目标/路线，只给"没有红方单位"文案。
6. **id 约束**：玩家 `p<n>`、敌人 `e<n>`，全关卡唯一；敌人 `unit_id` 跨波连续 `e1..eN`。
7. **v2_sim 不做关卡校验**：部署互斥/对角缝/重复格/旧格式拒绝由 `v2_level` 在载入、保存、开战、预览前执行；
   直接用 `v2_sim.start_wave` 的调用方必须自己先过 `v2_level.engine_setup`。
8. **样例关胜负**：`data/levels/sample_v2_01.json` 的"红方能赢"最初只是静态估算，
   已通过独立验收：v2_run 跑到 end 帧得到 victory。它是功能样例，不是职业必要性或平衡承诺。
9. **转换器产物**：`convert_legacy.py` 的测试会在
   `.local/artifacts/pve_v2_20261028/convert_tests/` 留下少量空目录（沙箱 ACL 无法删除），
   属运行产物，不进源码、不影响仓库。
10. **JSON Schema 是文档性**：`data/*.schema.json` 描述结构；权威校验始终是 `v2_level.validate()`。

11. **两处已知测试精度问题（不影响功能，G 审计 §7 P1）**：
    - `test_v2_sim.gd:387` S6 的 clear_tick 断言用 40..44 区间，实测精确值 42；
    - `test_v2_sim.gd:401` `tail_events_seen >= 0` 是恒真断言（尾段正确性由 `test_v2_acceptance` 独立覆盖）。
    另有 4 项建议补充的直接断言（跨波 dead 重置、目标离开射程重锁、retry 从 wave1、等长路线保前者），
    详见 `.local/tasks/pve_v2_20261028/AUDIT_G.md` §7。均不阻塞放行。

## 测试环境注意

- 本机无 `pwsh`，且默认执行策略禁止直接执行 `.ps1`；统一用
  `powershell -NoProfile -ExecutionPolicy Bypass -File tools/battle_lab/pve_v2/tests/run_v2_tests.ps1 -Case <名>`。
- 该脚本用命名互斥串行化 Godot（本机内存有限），并隔离 `APPDATA`、把日志/JSON 落到
  `.local/artifacts/pve_v2_20261028/`；只忽略已知的根证书库 ERROR。