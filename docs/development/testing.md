# 检查与验收

[开发文档](README.md) · [素材整理规范](../ASSET_ORGANIZATION.md)

从仓库根目录执行命令。以下 `Godot` 表示本机 Godot 4.7.2 可执行文件；macOS 通常为 `/Applications/Godot.app/Contents/MacOS/Godot`。

## 按改动选择检查

| 改动 | 检查 |
| --- | --- |
| 只改 Markdown 与文档目录 | 检查相对链接、导航、路径引用和 `git diff --check`；不必启动游戏 |
| 脚本、模型、组件 | 自动测试；涉及界面时增加真实窗口检查 |
| 运行图片、动画、资源路径 | 素材目录检查、Godot 导入、相关自动测试与回归 |
| 营地或界面布局、拖放与窗口 | 原生窗口验证命中、滚动、缩放和鼠标操作；截图检查排版 |
| 战斗、地图或核心接入 | 统一战斗检查与相关夹具；入口见战斗文档 |

## 基础命令

```sh
python3 tools/check_asset_layout.py
python3 tools/sprite_cleanup/sync_character_names.py --check
python3 -m unittest discover -s tools -p 'test_asset_layout.py'
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . -- --smoke-test --keyboard-smoke
git diff --check
```

目录或素材变化时按上述顺序执行。GitHub Actions（`.github/workflows/validate.yml`）还会自动拦截误提交的 `.local/`、`.tools/`、`.godot/` 与打包产物，并执行归档哈希与背景资源检查。界面冒烟使用图形窗口；`--headless` 不能替代原生鼠标、桌面隐藏和系统托盘验收。

## Windows 入口

```powershell
.\tools\Start-Game.ps1 -Test
.\tools\Start-Game.ps1 -SmokeTest
```

测试使用独立存档；截图输出到 `.local/artifacts/`。鼠标检查要求桌面解锁且游戏窗口无遮挡。`godot --path . -- --smoke-test --keyboard-smoke` 可检查键盘流程和渲染，不替代鼠标验收。

界面冒烟测试会开**真实窗口**逐个点按钮，因此带 300 秒看门狗：超时无条件退出，跑完自动清掉本次的临时存档，不会留下点了没反应的窗口。测试用例中途抛错时协程不会走到 `quit()`，这是看门狗存在的唯一理由。

## 专项入口

| 范围 | 命令或说明 |
| --- | --- |
| 旅团布局与真实拖放 | `Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test --drag-smoke` |
| 卡片悬浮与材质 | `Godot --path . --script tools/ui/preview_floating_cards.gd -- --smoke-test` |
| 居所页签、固定操作区与键盘培养 | `Godot --path . --script tests/ui/test_ui_polish.gd`（隔离模型；鼠标页签 + 键盘培养，可另加 `--headless`） |
| 界面可达性、资源缺口与建筑同步 | `Godot --path . --script tests/ui/test_ui_refinement.gd`（隔离模型；可加 `--headless`，覆盖扩建、缺口、单次命令、跨页建筑一致与功绩栏） |
| 设置导航、偏好与存档导入导出 | `Godot --path . --script tests/ui/test_settings_redesign.gd`（隔离模型；可加 `--headless`） |
| 本阵庭院、三厅室内与来访者 | `Godot --path . --script tests/ui/test_camp_management_ui.gd`（隔离模型；原生鼠标扩建/档案、键盘刷新/远征；可加 `--headless`） |
| 离线收益开场、全资源与减少动态 | `Godot --path . --script tests/ui/test_offline_receipt.gd`（隔离模型；金额动画、重开、八资源、动画中继续与减少动态；可加 `--headless`） |
| 异闻图鉴分卷、解锁、里程碑与跨页联动 | `Godot --headless --path . --script tests/ui/test_codex.gd`、`Godot --path . --script tools/ui/preview_codex.gd -- --smoke-test` |
| 全局主题、字体与成就像素图 | `tools/ui/preview_samurai_theme.gd -- --smoke-test`、`tests/ui/test_typography.gd`、`tests/ui/test_achievement_art.gd`、`tests/ui/test_overlay_scroll.gd` |
| 营地天气、日历与牌匾状态 | `Godot --headless --path . --script tests/ui/test_camp_dock.gd` |
| 战斗美术主题、镜头与表现 | `tests/battle_art/test_map_themes.gd`、`test_combat_presentation.gd`、`test_battle_camera.gd` |
| 角色图录与归档校验 | `Godot --headless --path . --script tests/sprites/test_gallery.gd`、`python3 tools/sprite_cleanup/verify_current.py --archive` |
| 背景资源 | [背景制作与验证](../../assets/backgrounds/authoring/README.md) |
| 战斗与开发工具 | `python3 tools/check_battle_integration.py --godot <Godot可执行文件路径>` |

卡片预览截图写入 `.local/artifacts/roster-redesign/` 与 `.local/artifacts/floating-cards/`。部分主题工具会更新 `docs/UI/` 中已跟踪的预览图，运行后检查 diff 再决定是否保留。

验证数量、失败项和性能数据随版本变化，历史数字见 [版本说明](../RELEASE_NOTES.md)。报告时记录执行环境、实际命令与失败内容，不把旧日志当成当前通过证明。
