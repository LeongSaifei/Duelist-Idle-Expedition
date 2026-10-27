# 二维战斗测试台

本轮只实现二维自动战斗核心和本机红蓝双方测试台，不接入远征进度或玩家存档。完整规则见 [BATTLE_CORE_REQUIREMENTS.md](BATTLE_CORE_REQUIREMENTS.md)。

## 启动

在仓库根目录双击 `tools/pve/tools\pve\Start-BattleLab.cmd`。使用项目已有的 Godot 引擎；原 `Start-Game.cmd` 入口保留。

```powershell
# 显式运行测试台
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\pve\Start-BattleLab.ps1

# 无图形战斗回归
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\pve\Start-BattleLab.ps1 -Test

# 测试台冒烟与截图
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\pve\Start-BattleLab.ps1 -SmokeTest
```

## 准备与对战

选择地图、阵营和职业，在允许部署的格子点击放置；拖动已有单位到空格换位，右键删除。默认每队4人且允许重复职业。参数面板双方共用，只能在准备阶段编辑，下一次开始生效。

点击开始后自动战斗。暂停不允许修改阵容或参数；单步推进一个固定模拟步。0.5/1/2倍只改变观看速度。重置恢复上次开战前阵容并清空战斗状态；清空阵容是另一项操作。换地图需确认，会清空双方阵容但保留职业参数。

单位允许重叠，这是当前原型的规则。身体半径只用于射程、AOE和调试，不代表碰撞阻挡。范围与目标显示可开关；事件日志、血条与伤害飘字用于观察实际命中和结算。

关闭后不保存本次布阵与调参；没有玩家存档迁移或覆盖。地图仅加载配置和预设，不提供图形编辑器。

## 职业与攻击

坦克高生命近战低伤，战士中生命近战高伤，法师低生命中远程圆形范围伤害，射手低生命远程单体。四职业初值可调整，不代表已经平衡。

近战零前摇；远程前摇开始后目标走远仍发射。法师在发射瞬间记录落点，移动中的敌人可躲开；射手弹体追踪原目标。所有攻击都有不可移动的短暂后摇，弹体可穿过单位，攻击者死亡不取消已发射弹体。

## 验证口径

自动检查验证规则与状态；脚本触发按钮不等于真实鼠标端到端验证。实际执行结果和界面截图会记录在验收报告中，不以此使用说明代替测试通过证明。

点击已有单位会自动选中其阵营，红蓝双方均可拖动；新单位仍只能部署到所选阵营允许的空格。战斗期间地图确认回调与人数回调也有状态守卫。小数伤害在日志和飘字中保留，不强制显示为整数。

输入链检查命令：

```powershell
.\.tools\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/battle_core/test_battle_lab_input.gd
```

## 同帧移动与等距随机索敌（v2）

所有单位先根据同一帧初位置计算移动意图，再统一提交，避免先处理阵营改变后处理阵营的观测。最近敌人按身体边缘距离计算；与实际最小距离的差严格小于 epsilon（默认 0.00001 格）的敌人，进入等概率随机候选。只有索敌/重选时抽样，射程内仍锁定。

侧栏默认启用“时间种子”：每次开战生成新种子，并显示在旁边输入框与开战日志。要复现，先记下种子；重置后关闭“时间种子”，保留或输入该整数，再以相同地图、单位 ID/布阵、职业参数和规则版本开战。暂停和倍速不改变随机过程。种子支持 64 位有符号整数，运行时不可编辑。核心 API 调用者须显式传 random_seed，省略时为 0。target_epsilon 可通过核心 options 调整。

等距随机会让镜像布阵出现不同选择，因此单局不保证平局；这与修复移动更新顺序偏差是两回事。v1 对局不可作为 v2 逐帧回放。新增 tests/battle_core/test_battle_core_symmetry.gd 已纳入启动脚本 -Test。
