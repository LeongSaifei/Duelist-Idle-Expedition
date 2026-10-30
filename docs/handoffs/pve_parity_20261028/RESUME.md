# 已完成 — 2026-10-28恢复后验收通过

电量81%、接通电源后继续。规则81/81、UI87/87、入口19/19，完整12组47788项及2个启动检查通过；真实截图复验完成。最终说明见tools/battle_lab/pve/ACCEPTANCE.md。未commit/push，dsh均已停止。下方为暂停时的历史检查点，待办已完成。

---

# 电量8%暂停检查点 — 2026-10-28

用户任务：使当前tools/battle_lab测试台功能至少齐平旧PvE台；查旧grill记录。授权 <=10 dsh，已用协调1+5实现+1测试=7，全部停止（COORDINATOR.md确认）。当前因电量8%暂停，不自动继续。

## 已落盘
- tools/battle_lab/pve/：从c3e320ea stash及^3提取最新旧PvE源码后移植：compat_config/pve_level、继承最新point_circle的pve_sim、独立后台缓冲/播放器、测试器/board、编辑器、完整情报预览、数据样例/schema、独立main/editor场景与scene_host。
- 原红蓝lab顶部新增PvE测试/编辑入口；返回保留准备数据；编辑器脏文档窗口关闭host处理。
- Start-BattleLab.ps1新增 -Mode Pve/Editor 和新测试入口，两个launch-pve*.cmd，README。
- 旧圆寻路未恢复，当前point核心（墙并集/边界修复）保留，未提交职业调整7/24/12/15、战士160保留。旧scripts/pve/、正式游戏未改。未commit/push。
- 新JSON沿用旧PvE schema1，radius是受击/显示不参与点寻路；range中心至目标边缘不自动加减。A修复JSON full_precision，B修复非法种子不能强转。

## 已实测
日志统一.local/artifacts/pve-parity-20261028/（忽略已知根CA读取错误，其他SCRIPT ERROR等严格算失败）。
- 原红蓝test_lab 22/22，地图编辑集成15/15。
- 新UI/缓冲独立test_pve_ui 87/87，最终最近一次无脚本错误（先前String(int)测试helper已改str）。包括缓冲同步一致/结果不提前暴露/reset/close。
- 旧新路径适配core 352/354；仅旧level_03_siege预期必胜的2断言失败，当前降伤/点模型下17/24团灭，归平衡变化不要改核心凑旧golden。
- 旧waves适配58/58，level_04_wave_chain当前玩家默认阵容胜，成绩24.833s，等待1.5/3s。
- 预览模型122/122、board58/58。
- 新规则test_pve_rules最近80/81，唯一nav:crossed_through_gap断言不当：采样越墙上边后第一位置x1.99434，但真实运动子段与y=2交点应为x2。已把断言改为previous_position->position线段与y=2交点，最后这一补丁**因电量到8%尚未重跑**。请先检查previous_position初始化放在正确nav循环，再跑。
- 新main/editor headless启动成功；真实图形截过tester/editor/preview三图（.local/artifacts/.../*.png），但发现继承正式游戏羊皮纸+像素字体导致白字白底/可读性差。
- root新增tool_theme.gd，从ThemeDB.get_default_theme().duplicate(true)+SystemFont(Microsoft YaHei/Segoe UI/Arial)隔离主题，并给pve_tester/editor/preview加_enter_tree应用。新主题在UI脚本87项中已编译通过，但**尚未重新图形截图复验**。现png仍是旧坏主题，不能当最终图。

## 恢复顺序
1. 用户充电并明确继续后，确认电量/AC；不新开dsh，余3名额备用。
2. 先读本检查点与F测试交接/当前diff。运行work/pve_parity_20261028/run_checks.py tools/battle_lab/pve/tests/test_pve_rules.gd，修正最后测试自身坐标交点计算，不放宽墙体合法性。
3. 重跑图形capture.gd（.local/artifacts下）并view_image三图；确认新主题实际可读，必要时修复布局/字体。scene_host窗口1280x850。root还需核验editor脏关闭取消不导致后续返回误退出，及红蓝入口返回/窗口模式。
4. 跑Start-BattleLab.ps1 -Test全部8组（含两墙测试）和新Pve/Editor SmokeTest；原核心回归按需。旧core样例2平衡断言单独记录，不宣称全部老样例仍能赢。写最终ACCEPTANCE.md/报告，git diff --check。
5. 整理新目录中历史样例说明，确认不把未重新平衡的四教程误标为新版通过；未授权push，不push。

## 入口/实现细节
- tools/battle_lab/pve/README.md，docs/handoffs/pve_parity_20261028/CONTRACT.md与A/B/C/D/E/F卡为分工/接口。
- 最新旧参考只读.local/pve_parity_reference/，workspace work/pve_parity_20261028/reference/也有。
- root辅助脚本work/pve_parity_20261028/setup.py（勿重跑会覆盖）、integrate_entries.py（勿重跑重复注入）、run_checks.py。
- scene_host.gd包装独立tester/editor；lab.gd嵌入工具。editor.request_back带dirty确认；host/lab新增窗口关闭路由，并监听ConfirmationDialog.canceled清_closing。需最终交互复验。
- 预算观测：dsh起¥22.61，中途¥16.89，非最终账单，token显示大量缓存，勿把各会话总量当增量相加。
