# 启动与导出

[开发文档](README.md) · [检查与验收](testing.md)

以下命令从仓库根目录执行。项目固定使用 Godot 4.7.2 标准版。

## 启动游戏

双击 `Start-Game.cmd`。优先使用项目内 `.tools/Godot-4.7.2/` 的引擎；缺失时查找 `GODOT_PATH` 和系统 PATH，再自动下载并校验固定版本。首次准备需要联网。

启动时会保留一个控制台窗口，逐段报告进度（校验素材缓存 → 重建素材 → 启动引擎），游戏窗口真正出现后该窗口自动关闭。只有贴图、字体这类**需要 Godot 导入**的资源变化时才重扫素材库，约 20~40 秒，期间会显示引擎自己的百分比；改脚本或场景不触发重扫。要强制重建素材缓存用 `-Reimport`。

macOS 安装 Godot 到“应用程序”后，使用 `tools/启动游戏-macOS.command`。

macOS 菜单栏常驻山峰与剑图标，可显示营地、打开旅团／远征／设置、保存、切换悬浮窗、隐藏和保存后退出。应用菜单支持 `⌘,` 设置、`⌘S` 保存、`⌘0` 显示营地、`⌘1` 旅团、`⌘2` 远征；`⌘Q` 走正常保存流程。Dock 右键菜单也提供恢复营地与设置入口。

在 Godot 安装同版本导出模板后，选择 `macOS` 预设导出 Universal 应用（Apple Silicon / Intel），或运行：

```sh
mkdir -p .local/build/macos
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release macOS
```

输出为 `.local/build/macos/ExpeditionGuild.zip`，内含带原生图标的 `.app`。预设使用本地临时签名；公开分发仍需开发者签名与公证。应用图标源文件与重建命令见 [应用图标说明](../../assets/ui/icons/source/application/README.md)。

也可用 Godot 4.7.2 标准版导入 `project.godot`，按 F5 运行。中文使用仓库内的方正像素系列，数字与英文使用 Ronin UI；字号与字重见 [字体规范](../UI/typography.md)。

```powershell
.\tools\Start-Game.ps1 -Editor
.\tools\Start-Game.ps1 -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

## 存档与 Windows 导出

进度每 10 秒、手动保存和正常退出时写入 `user://expedition_v1.json`，保留 `.bak` 备份。Windows 通常位于 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`。新旅团会先独立备份；显示偏好保存在同目录 `interface_settings.cfg`。

安装 Godot 同版本导出模板后，使用 `Windows Desktop` 预设：

```powershell
New-Item -ItemType Directory -Force .local/build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

`.godot/`、`.tools/` 及 `.local/` 内的本地产物不提交。许可证见 [LICENSE](../../LICENSE)。

## 常用操作

数字键 1—6 依次打开远征、旅团、营地、竞技场、设置、成就；Esc 关闭弹窗或管理窗口。营地两侧提供悬浮窗、保存、隐藏、拖动、设置和退出入口。关闭管理窗口与隐藏营地不暂停产出。

旅团上下阵采用即时拖放；远征需要在准备页显式出发，具体见 [旅团整备](../UI/roster-preparation.md)。
