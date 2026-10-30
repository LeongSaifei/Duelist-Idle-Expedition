# F_TESTS 独立新测试编写
读同目录CONTRACT.md；只写 tools/battle_lab/pve/tests/ 下新测试和本卡交接，不改实现、不运行Godot（root统一跑）、不开子代理/Git/不读LOCAL_IDEAS。
目标：为本轮迁移编写两个headless SceneTree脚本 test_pve_rules.gd 和 test_pve_ui.gd，--out=JSON，可退出码准确。以公开Level/PveSim/BufferedPlayback/Tester/Editor/Preview为主。使用小地图和显式数值，避免旧职业平衡golden。参考.local/pve_parity_reference/tests/pve里的旧测试但仅摘相关案例。
规则必须覆盖：全部计划怪物生成前不胜、逐波清完才启动下波且等待不同、玩家死亡有限复活、末波同归于尽胜、截止步杀完胜/否则超时冻结、败前己方弹体反杀、胜利敌方余弹不逆转且成绩冻结、同种子确定性/失败start保持现有战斗、点寻路绕墙/地图边界不穿、对角缝拒绝、最新默认7/24/12/15+160。
UI覆盖：阵容独立保存加载且失败保留、预览仅布阵阶段/返回保种子阵容、保存后未改才预览、日志默认10/展开300自动pause且收起仍pause、固定1x不出现战斗倍速、前后0.2预览空档/0秒出怪可拖、红蓝入口已有root负责可单测可选、buffer相对于同步确定性与reset/close释放线程。B/C模块可能暂未完成，先按CONTRACT及B卡精确API设计，避免断言私有实现。
单个测试控制30秒内，小地图不要每个断言重建复杂图。GDScript Variant请显式类型，quit后return，动态load检查。完成交接说明实际未运行，由root运行，不虚报通过。

## 交接
状态：两测试已写盘，**我未实际运行 Godot，待 root 统一实测**，不虚报通过。

文件：tools/battle_lab/pve/tests/test_pve_rules.gd（81项）、test_pve_ui.gd。
rules：默认7/24/12/15+warrior160、JSON精度严格往返；全生成前不胜；三波0.1/0.3按真实事件时刻推下波；有限复活；末波同归于尽胜；截止步胜/超时冻结；败前弹体反杀；胜利余弹不逆转且成绩冻结；同种子确定性；非法level/roster/random_seed失败start保留旧战斗；绕墙单缺口/边界；对角缝Level/MapLegality/load/save/start拒绝。
ui：Tester API、阵容独立保存加载且失败保留、日志10/300展开自动pause收起仍pause、预览仅准备阶段且返回保种子阵容、Editor保存后未改才可预览、无战斗倍速、预览首尾0.2与0秒可拖、buffer与同步快照/事件一致、reset/close后可重开。300条日志夹具仅_append_log注入、只读LogLabel文本。

root首轮rules 70/81，已只改测试自身（不迁就实现）：class_ids逐元素；schedule跑到真正结束；waves用started_at/cleared_at算等待；nav部署格改合法；seam负例直接start_level断言错误且状态不变。修后未复跑，可能仍失败：waves节奏/导航缺口取点、seam是否已接入Level.validate。UI未跑，风险在C/D/E节点名与SpeedOption是否已删。

报告写 .local/artifacts/pve-parity-20261028/。
