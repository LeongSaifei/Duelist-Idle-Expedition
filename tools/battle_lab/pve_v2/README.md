# PvE v2（新版关卡模式）

新版 PvE 工具与旧版 `tools/battle_lab/pve/` **并存**：旧入口、旧关卡（`schema_version: 1`）、旧教程全部保留且不改动。v2 只认 `schema_version: 2`，加载旧文件会明确报错。

## 启动

由 root 维护的外部启动器：

- `launch-pve-v2.cmd` → `res://tools/battle_lab/pve_v2/main.tscn`（测试器）
- `launch-pve-v2-editor.cmd` → `res://tools/battle_lab/pve_v2/editor.tscn`（编辑器）
- 也可在红蓝战斗台顶部“PvE v2”菜单里直接打开 `pve_v2_tester.gd` / `pve_v2_editor.gd`（root 已接好）。

## 新模式规则

- 固定 1 倍速；后台有限缓冲预取（60 tick 预填 / 180 tick 容量），不改变战斗结果。
- 一关一套阵容，开战后不可改；重试总是从第 1 波、保留开战前阵容与种子。
- 每波敌人**同时**全部存在、各占不同格；波内无复活、无生成时间/数量/间隔字段。
- 每波开始时全队满血、回原位、攻击冷却重置；地形与规则同一关卡一致。
- 清空当波敌人即锁定该波胜利（包含最后一波同归于尽）：冻结计分用时、停止超时判定，等敌方有效余弹播完（可能伤害玩家但不能逆转），随后冻结画面 0.5 真实秒；非末波再播 2 秒重组动画（淡出→恢复阵容与新敌阵→淡入，期间不移动不攻击），末波 0.5 秒后出最终结果。
- 己方先全灭：还有己方有效伤害就继续等（计时与截止继续），反杀则照常过关；确定再无伤害则失败。
- 总时限 = 各波**有效战斗时间之和**（不含胜利尾段、0.5 秒、2 秒与加载）；截止步先结算伤害；中间波刚好在截止步清除 → 整关超时，只有末波在截止步清除才算通关。

## 索敌与路线（v2 专属，旧模式不变）

先取当前可攻击者（到目标受击边缘最近），否则取到任一合法攻击位最短路线的敌人；攻击锁定与前后摇承诺沿用旧规则。仅把“epsilon 内平手”从随机抽样换成确定性几何：

1. 离本方前向（红 +x / 蓝 -x）绝对角度偏移更小者优先；
2. 偏移相同优先顺时针一侧（红向下、蓝向上）；
3. 仍相同按稳定编号。
4. 路线等长：严格更短才替换，相等保留先到者；不枚举等长路径、不最小化拐弯、几何热循环里不加 atan2。

## 文件格式

关卡与阵容见 `data/level.schema.json`、`data/roster.schema.json`，示例见 `data/levels/sample_v2_01.json` 与 `data/rosters/roster_sample_v2_01.json`。

要点：

- 顶层严格键集：`schema_version/id/name/description/map/rules/enemy_templates/waves`。
- `rules` 只有 `max_units/timeout/default_seed`（没有复活与清波等待字段）。
- `waves[].enemies[].{id,template_id,cell}`，波内不同格、可跨波复用。
- **整个部署区**（`deployment` 为 1 的每一格）不得与任一波敌人格重叠，不只是实际玩家格。
- `stats` 沿用标量约定：`radius` 只影响受击/绘制，不影响点寻路；`range` 是攻击者中心到目标受击边缘。
- 地形对角缝在载入、保存、开战、预览前都会检查；非法文件不会破坏当前文档（事务性载入）。

## 旧格式转换

```
C:/ProgramData/Miniconda3/python.exe tools/battle_lab/pve_v2/convert_legacy.py --help
C:/ProgramData/Miniconda3/python.exe tools/battle_lab/pve_v2/convert_legacy.py tools/battle_lab/pve/data/levels/level_04_wave_chain.json --out tools/battle_lab/pve_v2/data/levels/converted_04.json
```

每个旧波只保留“最早实际生成时间”的那批记录：首条 `count>1` 只留最早一个（`interval==0` 时同格去重为 1），同时间同格按源顺序第一个胜出，保留批次时间平移到 0，其余实体全部丢弃并逐条报告原因；旧复活/等待字段移除并报告。绝不覆盖输入。

## 预览

只做静态情报：选波、完整敌阵、当前准备阵容、敌人图鉴全数值与规则；点任一单位显示初始追击目标、实际初始路线与射程（射程内直接标注可攻击、不画路线；无目标给出明确文案）。没有时间轴/回放/生成闪烁，不预测首击，与实战共用同一候选函数。

## 编辑器

地形/部署画笔、每波敌人放置、模板数值、规则、增删与排序波、JSON 载入/保存。非法重叠/对角缝/重复立刻报错；脏草稿关闭需确认；预览只对“已保存且未修改”的文档开放，测试器可直接测草稿。

## 测试

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools/battle_lab/pve_v2/tests/run_v2_tests.ps1 -All
```

脚本逐用例串行跑 headless Godot（跨进程互斥，避免本机内存不足），隔离 APPDATA，日志与结果 JSON 落在 `.local/artifacts/pve_v2_20261028/`。

**全量 = `-All`（8 个 .gd 用例，850 checks）+ Python 转换器测试 7 条**，后者单独跑：

```
C:/ProgramData/Miniconda3/python.exe tools/battle_lab/pve_v2/tests/test_convert_legacy.py
```

旧模式回归仍用 `tools/battle_lab/Start-BattleLab.ps1 -Test`（旧 14 组由 root 执行）。
测试精度与注释级的已知改进项见 `.local/tasks/pve_v2_20261028/AUDIT_G.md` §7 与 `KNOWN_ISSUES.md`。

## 边界

本目录不改 `scripts/battle_core/**`、`tools/battle_lab/pve/**`、旧教程或正式远征；不接正式游戏、不做平衡性调整。

## 本地交付验证

新版8组共856项检查及转换器7项测试通过，真实渲染截图已核验。试玩样例与验证范围见 [验收记录](ACCEPTANCE.md)，规则见 [玩法规范](../../../docs/battle/PVE_V2_RULES.md)。本次未上传GitHub。
普通单位受击半径固定为 **0.3 格**（包括固定远程位上的单位）。`v2_level.gd` 在加载、保存和开战配置时统一校验；JSON Schema 同步约束，编辑器半径只读。旧关卡显式转换时统一半径，并在转换报告 notices 中记录数值调整。底层核心仍保留自定义受击形状接口；当前 PvE v2 关卡尚无特殊体型 Boss 格式。

情报预览进入后在后台线程逐波计算所有敌我单位的初始追击目标与路线，按单位陆续缓存。页面显示“路线加载中：已完成/总数”；点击未完成单位显示加载中并在结果返回后自动刷新。完成后点击和切波只读缓存。更换关卡或阵容会取消旧任务并重建缓存，退出预览后后台任务在当前计算结束处取消并回收，不阻塞关闭操作。无玩家阵容时只展示静态情报，不计算追击。

预览任务与实际整关帧流分别持有一个 `v2_navigation_cache.gd`：首波预处理导航图、全对最短路及可见性表一次，后续波次从查询前的静态快照复制到独立 terrain。复制不带入上一波目标/来源缓存、图附件、阻挡提示或诊断计数。地图内容或预处理选项改变会重建；重新打开预览或新开一局创建新缓存，不跨线程共享整个模拟器。

地图合法性补充（2026-10-30）：所有非障碍格（包括F、不可部署空地与未使用区域）必须四方向连通，且至少有一个非障碍格。对角接触不视为连通，禁止对角缝的既有规则保留。共享map_legality.gd在加载、保存及开战前校验；旧格式显式转换也拒绝不连通地图。
