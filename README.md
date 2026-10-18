# Duelist-Idle-Expedition · 远征旅团

## 二维PvE关卡工具（当前开发入口）

- `Start-PveEditor.cmd`：关卡JSON编辑器，地图/部署区、敌人模板与固定时间出怪，支持未保存草稿一键预览。
- `Start-PveTester.cmd`：加载关卡与独立玩家布阵，测试有限复活、波间回位和固定种子；暂停、单步、倍速及延迟结算。
- 三个示例关卡位于 `data/pve/levels/`，配套布阵位于 `data/pve/rosters/`。使用说明见 [PvE工具手册](docs/PVE_LAB.md)，AI编辑格式见 [JSON格式](docs/PVE_LEVEL_FORMAT.md)。
- 原 `Start-BattleLab.cmd` 红蓝对打台标为“已废弃”；下方原远征入口仍保留，PvE工具不接入其存档。

团队开发中的 Windows 2D 放置远征游戏。使用 **Godot 4.7.2 / GDScript / Compatibility 渲染器**。当前是 v0.1 可玩原型，以《幻想放置远征队》的桌面挂机、职业组队和营地养成为玩法参考；角色名称、数值、界面与程序绘制的像素图形均为本项目新增内容。

## 立即试玩

双击根目录的 **`Start-Game.cmd`**。启动入口优先使用项目内 `.tools/Godot-4.7.2/` 的独立引擎，再查找 `GODOT_PATH`、本机开发工具目录和 PATH 中的 `godot`。均不存在时，会自动从 Godot 官方 GitHub Release 下载固定版本并校验 SHA-256，再启动游戏；首次准备需要联网下载约 86 MB，无需手动配置环境变量。

引擎解压在项目内，不修改系统设置，`.tools/` 不提交到 Git。离线机器可提前把官方 Windows x64 标准版 ZIP 中的两个 EXE 解压到 `.tools/Godot-4.7.2/`。

其他团队成员请安装 [Godot 4.7.2 标准版](https://github.com/godotengine/godot/releases/tag/4.7.2-stable)，在项目管理器导入 `project.godot`，按 **F6/F5** 运行主场景。无需 Node.js、Python 或第三方插件。

也可以指定编辑器位置：

```powershell
.\tools\Start-Game.ps1 -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
.\tools\Start-Game.ps1 -Editor
.\tools\Start-Game.ps1 -Test
```

中文字体使用系统字体，优先 Microsoft YaHei。在非 Windows 平台运行时应安装 Noto Sans CJK SC 或其他中文系统字体。桌面停靠以 Windows 为验证目标。

## 已实现的玩法

- 守卫、游侠、牧师、法师、刺客、森卫 6 个职业；初始拥有 3 名成员，最多 4 人同时出战。
- 按上阵顺序决定承伤顺序；职业拥有连击、治疗、群攻等不同技能。
- 3 个地区，每区 5 关；第 5 关为首领，击败后解锁下一区域。
- 自动战斗、自动推进或当前关卡循环刷取；支持暂停、1/2 倍战斗速度。
- 消耗金币升级、木材强化装备、招募新职业、扩建营地。
- 营地每 5 秒产出资源；暂停战斗仍会生产，离线按营地等级结算，最多 8 小时。
- 普通窗口和屏幕底部置顶窗口切换；空格暂停/继续，Esc 退出桌面模式。
- 每 10 秒、手动保存和正常关闭时保存。损坏存档可从上一份备份恢复。

开始后小队自动战斗。初始 160 金币、25 木材，可以先升级守卫或强化游侠，再积攒金币招募法师。卡关时关闭“自动推进”，或点击已解锁地区返回第 1 关积累资源。阵容调整会重新开始当前战斗；至少保留 1 名成员。

职业说明可悬停成员名称查看，升级和强化按钮可悬停查看货币种类。角色最高 50 级，装备最高 +10，营地最高 20 级。最后地区首领可重复挑战。

## 目录与验证

| 路径 | 职责 |
| --- | --- |
| `scripts/game_data.gd` | 职业、地区、初始状态与成长数值 |
| `scripts/game_model.gd` | 无场景依赖的战斗、经济与离线计算 |
| `scripts/save_store.gd` | 存档格式校验、备份和版本保护 |
| `scripts/battle_view.gd` | 原创程序像素绘制、生命条和伤害反馈 |
| `scripts/main.gd` | Godot 界面、窗口模式、输入和游戏循环 |
| `tests/test_runner.gd` | 战斗、养成、阵容、离线和存档回归检查 |
| `docs/ROADMAP.md` | 首版边界与后续里程碑 |

```powershell
# 模拟与存档检查，不需要图形窗口
godot --headless --path . --script tests/test_runner.gd

# 实际渲染与按钮连接检查，使用独立测试存档，并自动退出
godot --path . -- --smoke-test
```

第二条命令会把完整窗口和桌面模式截图保存到 `artifacts/`。测试覆盖真实按钮回调及可见按钮是否落在窗口内，不是鼠标点击端到端测试。测试存档与玩家存档分离。截图、编辑器缓存和构建产物已从 Git 排除。

玩家存档为 `user://expedition_v1.json`，在 Windows 通常位于 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`。同目录保留 `.bak` 备份；无可用备份的损坏文件保留为 `.damaged`。未来版本存档会阻止旧版本覆盖。

## Windows 导出

项目包含 `Windows Desktop` 导出预设。在 Godot 中安装 **同版本导出模板**，再通过“项目 → 导出”生成 `build/windows/ExpeditionGuild.exe`。命令行方式：

```powershell
New-Item -ItemType Directory -Force build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

## 当前边界

这是验证核心循环的原型，尚未覆盖参考游戏完整内容：没有 91 职业/转职树、随机装备背包与附魔、三队并行、追随者战法、任务剧情、音效、Steam 集成及透明背景/鼠标穿透。离线只结算营地产出，不模拟战斗。美术目前采用程序绘制的简化占位素材。

开发参考：[游戏官方介绍](https://store.steampowered.com/app/4282780/?l=schinese)、[Godot 窗口管理](https://docs.godotengine.org/en/stable/classes/class_displayserver.html)、[Windows 导出说明](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html)。

代码沿用仓库现有 MIT 许可证，见 `LICENSE`。
