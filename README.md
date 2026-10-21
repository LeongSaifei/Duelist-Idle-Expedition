# Duelist-Idle-Expedition · 远征旅团

团队开发中的 Windows 2D 放置远征游戏。使用 **Godot 4.7.2 / GDScript / Compatibility 渲染器**。当前为 **v0.1 界面框架版本**，以《幻想放置远征队》的桌面挂机、职业组队和营地养成为玩法参考；角色名称、数值、界面与程序绘制的像素图形均为本项目新增内容。

版本改动见 [CHANGELOG.md](CHANGELOG.md)，团队接入点见 [docs/UI.md](docs/UI.md)，后续工作见 [docs/TODO.md](docs/TODO.md)。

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

## 当前界面框架

- 守卫、游侠、牧师、法师、刺客、森卫 6 个职业；初始拥有 3 名成员，最多 4 人同时出战。
- 远征准备页保留“选择关卡、选择队伍、开始远征”的界面与事件接口，具体关卡与 PvE 流程由负责成员接入。
- 启动、读档和新旅团均为待命状态；当前没有战斗画面，未接入的远征按钮保持禁用。
- 消耗金币升级、木材强化装备、招募新职业、扩建营地。
- 营地每 5 秒产出资源；暂停战斗仍会生产，离线按营地等级结算，最多 8 小时。
- 常驻营地条可拖动，点击设施直接打开独立管理窗口，Esc 关闭面板。可收为 360×208 的小悬浮窗，并记住两种形态各自的位置。
- 窗口自动适配屏幕可用区域与系统缩放；小屏幕使用紧凑排版。设置可调整界面大小、恢复窗口布局，标题栏 ↘ 可拖动调整管理窗口。
- 每 10 秒、手动保存和正常关闭时保存。损坏存档可从上一份备份恢复。

初始 160 金币、25 木材，可验证升级、招募、强化和营地管理。打开游戏或调整成员不会开始战斗；远征模块接入后，由玩家选择具体关卡和队伍并主动开始。旧版地区与自动战斗模型保留用于回归验证，不作为当前界面的默认流程。

底部常驻营地／远征切换、资源栏和居所／工坊／营火／竞技场入口；设置与保存位于右侧。底部条和管理面板是两个独立的系统窗口：点击设施打开面板，关闭面板后露出桌面或其他软件，只保留底部条，没有覆盖桌面的游戏背景。居所使用成员格子、角色与装备、属性三栏，窗口内提供成员／已编队／招募标签；升级与编队操作位于角色下方。角色最高 50 级，装备最高 +10，营地最高 20 级，均为现有原型数据。

当前交付的是界面操作框架，使用浅色硬边框；设施图形、头像、立绘和地图由团队后续替换占位区域。按 1—6 打开管理窗口，Esc 关闭确认弹窗或管理窗口。营地右侧集中放置移动、悬浮窗、设置、保存和退出按钮；按住四向箭头移动窗口，不弹出拖动教学提示。悬浮窗按钮将长条缩成通知卡片大小，原长条不再占用屏幕。小窗右上角同样提供移动、设置和退出，下方保留“展开营地”和远征入口；空闲时显示编队、资源和下次产出倒计时，活动进度由 PvE 模块通过独立显示接口提供，当前不模拟战斗。关闭管理面板不退出游戏，营地产出与自动保存继续运行；右侧退出按钮先保存再关闭，保存失败时可以取消退出。确认框出现时阻挡游戏窗口的操作。显示偏好记住营地条／悬浮窗形态和各自位置。

对战页目前仅提供入口布局与当前阵容展示，创建／加入按钮明确禁用；独立装备背包也尚未开放。界面模块与团队接入边界见 [docs/UI.md](docs/UI.md)。

## 目录与验证

| 路径 | 职责 |
| --- | --- |
| `scripts/game_data.gd` | 职业、地区、初始状态与成长数值 |
| `scripts/game_model.gd` | 默认待命；保留原型战斗、经济与离线计算 |
| `scripts/save_store.gd` | 存档格式校验、备份和版本保护 |
| `scripts/battle_view.gd` | 旧原型战斗显示，当前界面不加载 |
| `scripts/main.gd` | 六页界面、导航、弹窗、输入和游戏循环 |
| `scripts/ui/expedition_page.gd` | 远征准备容器、选择请求与开始请求；不包含 PvE 规则 |
| `scripts/ui/ui_theme.gd` | 共用配色、按钮与面板样式 |
| `scripts/ui/game_actions.gd` | 界面操作入口、可执行条件与失败原因 |
| `scripts/ui/window_mode.gd` | 底部条、管理窗口、确认窗口的位置、大小与置顶 |
| `scripts/ui/floating_status.gd` | 小悬浮窗、空闲产出状态与外部活动进度显示接口 |
| `scripts/ui/window_layout.gd` | 分辨率、系统缩放与可用工作区的布局计算 |
| `scripts/ui/input_surface.gd` | 各独立窗口的键盘输入路由 |
| `tests/test_runner.gd` | 战斗、养成、阵容、离线和存档回归检查 |
| `tests/ui_smoke.gd` | 页面、鼠标／键盘事件、确认流程与截图检查 |
| `docs/ROADMAP.md` | 首版边界与后续里程碑 |

```powershell
# 模拟与存档检查，不需要图形窗口
godot --headless --path . --script tests/test_runner.gd

# 实际渲染与按钮连接检查，使用独立测试存档，并自动退出
godot --path . -- --smoke-test
```

第二条命令会把六页界面、弹窗、小窗口和桌面模式截图保存到 `artifacts/`。检查通过 Godot Viewport 投递鼠标／键盘事件，覆盖命中按钮、禁用状态、弹窗拦截、搜索、存档和窗口恢复；不代表外部操作系统输入、多显示器或全部 DPI 已人工验证。测试存档与玩家存档分离。截图、编辑器缓存和构建产物已从 Git 排除。

玩家存档为 `user://expedition_v1.json`，在 Windows 通常位于 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`。同目录保留 `.bak` 备份；无可用备份的损坏文件保留为 `.damaged`。未来版本存档会阻止旧版本覆盖。

显示设置独立保存在 `user://interface_settings.cfg`，不改变 v0.0 的游戏存档结构。确认“开始新旅团”前，旧进度写入 `expedition_v1.json.before-reset-*.json`；任一步写入失败都会取消重置。

## Windows 导出

项目包含 `Windows Desktop` 导出预设。在 Godot 中安装 **同版本导出模板**，再通过“项目 → 导出”生成 `build/windows/ExpeditionGuild.exe`。命令行方式：

```powershell
New-Item -ItemType Directory -Force build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

## 当前边界

当前 v0.1 延续 v0.0 的养成功能与存档格式，远征选择与战斗尚未接入。尚未覆盖参考游戏完整内容：没有 91 职业/转职树、随机装备背包与附魔、三队并行、追随者战法、任务剧情、音效、Steam 集成及透明背景/鼠标穿透。离线只结算营地产出，不模拟战斗；美术资源待团队后续提供。

开发参考：[游戏官方介绍](https://store.steampowered.com/app/4282780/?l=schinese)、[Godot 窗口管理](https://docs.godotengine.org/en/stable/classes/class_displayserver.html)、[Windows 导出说明](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html)。

代码沿用仓库现有 MIT 许可证，见 `LICENSE`。
