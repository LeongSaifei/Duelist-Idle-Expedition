<!-- doc-meta: kind=runbook status=active -->
# 启动与导出

[开发文档](README.md) · [检查与验收](testing.md)

以下命令从仓库根目录执行。项目固定使用 Godot 4.7.2 标准版。

## 启动游戏

双击 `Start-Game.cmd`。优先使用项目内 `.tools/Godot-4.7.2/` 的引擎；缺失时查找 `GODOT_PATH` 和系统 PATH，再自动下载并校验固定版本。首次准备需要联网。

启动时会保留一个控制台窗口，逐段报告进度（校验素材缓存 → 重建素材 → 启动引擎），游戏窗口真正出现后该窗口自动关闭。只有贴图、字体这类**需要 Godot 导入**的资源变化时才重扫素材库，约 20~40 秒，期间会显示引擎自己的百分比；改脚本或场景不触发重扫。要强制重建素材缓存用 `-Reimport`。

macOS 安装 Godot 到“应用程序”后，双击或运行仓库根目录的 `Start-Game.command`。启动脚本会先刷新脚本类索引并导入有变动的资源，再打开游戏窗口。

macOS 菜单栏常驻山峰与剑图标，可显示营地、打开旅团／远征／图鉴／成就／设置、保存、切换悬浮窗、隐藏和保存后退出。应用菜单支持 `⌘,` 设置、`⌘S` 保存、`⌘0` 显示营地、`⌘1` 旅团、`⌘2` 远征、`⌘3` 图鉴；`⌘Q` 走正常保存流程。Dock 右键菜单也提供恢复营地与设置入口。

在 Godot 安装同版本导出模板后，选择 `macOS` 预设导出 Universal 应用（Apple Silicon / Intel），或运行：

```sh
mkdir -p .local/build/macos
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release macOS
```

输出为 `.local/build/macos/ExpeditionGuild.zip`，内含带原生图标的 `.app`。预设使用本地临时签名；公开分发仍需开发者签名与公证。应用图标源文件与重建命令见 [应用图标说明](../../assets/icons/application/README.md)。

也可用 Godot 4.7.2 标准版导入 `project.godot`，按 F5 运行。界面采用随项目打包的专用数字/拉丁（Crimson Pro / IBM Plex Sans，全角色开启等宽数字）+ 中文双字族回退（Noto Serif SC / Noto Sans SC）可变字体；字号与字重见 [字体规范](../UI/typography.md)。

```powershell
.\tools\Start-Game.ps1 -Editor
.\tools\Start-Game.ps1 -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

## 存档与 Windows 导出

进度写入 `user://expedition_v1.json`（格式 v16）。普通操作等待约 1.5 秒合并保存，连续操作最多等待 10 秒。失焦时会尝试写入待保存进度，手动保存和退出则立即尝试写盘。写入会保留经校验的上一份主档作为 `.bak`。如遇损坏或升级异常，按 [存档损坏修复手册](save-repair.md) 排查。Windows 默认存档目录为 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`，macOS 为 `~/Library/Application Support/Godot/app_userdata/远征旅团 · Expedition Guild/`。可以在 **设置 → 旅团档案** 点击「打开存档目录」、执行「导出存档… / 导入存档…」或从「旧档回溯」恢复最近一份新旅团备份。显示、帧率上限、独立置顶、主音量、界面微音效、自然环境音与历书偏好保存在同目录 `interface_settings.cfg`，可在设置页「恢复默认偏好」而不影响旅团存档。

安装 Godot 同版本导出模板后，使用 `Windows Desktop` 预设：

```powershell
New-Item -ItemType Directory -Force .local/build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

`.godot/`、`.tools/` 及 `.local/` 内的本地产物不提交。许可证见 [LICENSE](../../LICENSE)。

## 常用操作

数字键 1—9 依次打开远征、居所、本阵、对战、设置、成就、历书、图鉴与锻造坊，数字键 `0` 直达商铺、`B` 键直达行囊；`Esc` 逐层收起抽屉/详情/弹窗或关闭无顶栏管理窗口（固定画布 `1120 × 700`，小屏等比缩放）。营地条顶栏提供直达标签，左上角按钮可直达本阵与历书，两侧提供悬浮窗、保存、隐藏、拖动、设置和退出入口。关闭管理窗口与隐藏营地不暂停产出。

居所整备支持多楼层室内大厅交互与即时拖放编队；远征需要在准备页显式出发，具体见 [旅团整备](../UI/roster-preparation.md) 与 [本阵庭院](../UI/camp-headquarters.md)。
