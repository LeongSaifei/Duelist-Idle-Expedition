# Duelist-Idle-Expedition · 远征旅团

Windows 桌面放置游戏，Godot 4.7.2 / GDScript。当前为 v0.1 界面框架，保留原型养成功能；关卡选择、战斗、PvP 联网和正式美术待成员接入。

成员对接见 [接口清单](docs/INTERFACES.md)。仓库说明文档仅保留本 README 和接口清单，未经明确允许不新增文档。

## 启动

双击 `Start-Game.cmd`。优先使用项目内 `.tools/Godot-4.7.2/` 的引擎；缺失时查找 `GODOT_PATH` 和系统 PATH，再自动下载并校验固定版本。首次准备需要联网。

也可用 Godot 4.7.2 标准版导入 `project.godot`，按 F5 运行。中文字体优先使用 Microsoft YaHei。

```powershell
.\tools\Start-Game.ps1 -Editor
.\tools\Start-Game.ps1 -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

## 操作与当前范围

- CAMP／BATTLE 在营地上沿正中，金币／木材在右上角；点击设施打开独立管理窗口。
- 左侧：悬浮窗、保存、眼睛隐藏／恢复。右侧：拖动、设置、电源退出。
- 按 1—6 切换页面，Esc 关闭弹窗或管理窗口；关闭面板和隐藏营地不暂停产出。
- 已接通招募、升级、上下阵、原型装备强化、营地扩建及离线收益；没有独立装备背包。
- 远征准备和 PvP 提供界面入口，未接入的按钮禁用。启动、读档、切页和调整成员均不开始战斗。
- 风景、设施剪影和角色展示为占位，可通过接口替换。

## 代码位置

| 路径 | 内容 |
| --- | --- |
| `scripts/main.gd` | 主界面、导航、弹窗、输入和循环 |
| `scripts/ui/` | 远征准备、营地、悬浮窗、窗口适配、操作校验和主题 |
| `scripts/game_data.gd` | 原型角色、地区及成长数值 |
| `scripts/game_model.gd` | 养成、营地产出、离线收益和旧战斗模拟 |
| `scripts/save_store.gd` | 存档校验、备份与版本保护 |
| `scripts/battle_view.gd` | 旧战斗显示，当前界面不加载 |
| `assets/`、`scenes/` | 素材与场景 |
| `tests/`、`tools/` | 检查与启动工具 |

## 检查

```powershell
.\tools\Start-Game.ps1 -Test
.\tools\Start-Game.ps1 -SmokeTest
```

测试使用独立存档；截图输出到 `artifacts/`。鼠标检查要求桌面解锁且游戏窗口无遮挡。`godot --path . -- --smoke-test --keyboard-smoke` 可检查键盘流程和渲染，不替代鼠标验收。

## 存档与导出

进度每 10 秒、手动保存和正常退出时写入 `user://expedition_v1.json`，保留 `.bak` 备份。Windows 通常位于 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`。新旅团会先独立备份；显示偏好保存在同目录 `interface_settings.cfg`。

安装 Godot 同版本导出模板后，使用 `Windows Desktop` 预设：

```powershell
New-Item -ItemType Directory -Force build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

`.godot/`、`.tools/`、`artifacts/`、`build/` 不提交。许可证见 [LICENSE](LICENSE)。
