# 战斗测试台


独立开发工具，复用仓库的 `scripts/battle_core/point_circle/` v28 缓冲核心，不改变正式游戏的启动场景。固定1倍速；不包含旧PvE关卡格式、波次、复活或正式游戏养成流程。

## 启动

需要 Godot4.7.2。Windows双击本目录 **launch.cmd**，或从仓库根目录运行：

```powershell
.\tools\battle_lab\Start-BattleLab.ps1
# 显式指定引擎也可以：
.\tools\battle_lab\Start-BattleLab.ps1 -GodotPath 'C:\Godot\Godot.exe'
```

启动器依次查找仓库 `.tools/Godot-4.7.2/Godot_v4.7.2-stable_win64.exe`、`GODOT_PATH` 环境变量和PATH上的 `godot`。找不到时可先运行仓库已有的 `tools/Install-Godot.ps1`。启动器不自动下载软件。

其他系统或已配置命令行引擎，可在仓库根目录运行：

```sh
godot --path . res://tools/battle_lab/main.tscn
```

工具场景启动时自行恢复普通窗口、1280×820画布和非透明背景，避免沿用桌面挂机游戏的细长透明窗口。只在工具进程中修改窗口设置。

## 战斗测试

- 默认7×10正常伤害6v10；下拉框另有15×10正常、静止矩形Boss、7×10压力和hardest压力地图。
- 准备阶段选择阵营与职业，左键空格添加；选中单位后左键空格移动，右键删除。只能在合法部署格操作。
- “开始战斗”先在后台准备60步，再按1倍速播放；队列容量180步。支持暂停、手动继续、单步和重置。重置保留本局开战前的布阵、种子。
- 单位可点击查看生命、目标、阶段；勾选“选中单位射程”显示范围。T/W/M/A分别表示坦克/战士/法师/射手。
- 诊断包含队列余量、欠载次数及最近120次消费耗时。该耗时不是后台总计算量，也不是整款游戏的性能保证。日志仅保留最近10条。
- 高生命零伤害预设用于观察持续负载，会等到超时；不是正常职业平衡示例。

## 回归检查

```powershell
.\tools\battle_lab\Start-BattleLab.ps1 -Test
.\tools\battle_lab\Start-BattleLab.ps1 -SmokeTest
```


Windows启动器将日志、测试结果、工具偏好及user://数据隔离到仓库忽略的 `.local/artifacts/battle_lab/`。直接使用Godot命令启动时，user://仍采用Godot的默认用户目录。引擎、缓存、运行报告、截图、编辑草稿及本地备份不随工具源码提交。

核心接口见 [缓冲核心文档](../../docs/gameplay/battle/BATTLE_CORE_BUFFERING.md)。

边界寻路回归（51项，含四个边缘及正常7×10关卡600步重复模拟）：

```sh
godot --headless --path . --script res://tests/battle_core/test_map_border.gd
```

墙体并集回归：

```sh
godot --headless --path . --script res://tests/battle_core/test_wall_union.gd
```

障碍由可重叠矩形覆盖，内部公共边不会变成通道；正常外轮廓的贴墙接触、点移动和圆形受击规则保持不变。此修复不改变独立对打的平局规则或正式远征的胜负包装。
