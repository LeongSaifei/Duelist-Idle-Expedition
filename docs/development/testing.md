# 检查与验收

[开发文档](README.md) · [素材整理规范](../ASSET_ORGANIZATION.md) · [统一术语词典与文案规范](../GLOSSARY.md)

从仓库根目录执行命令。以下 `Godot` 表示本机 Godot 4.7.2 可执行文件；macOS 通常为 `/Applications/Godot.app/Contents/MacOS/Godot`。

## 按改动选择检查

| 改动 | 检查 |
| --- | --- |
| 只改 Markdown 与文档目录 | 检查相对链接、导航、路径引用，运行 `python3 tools/check_glossary.py --docs` 和 `git diff --check` |
| 内容注册、编辑器保存或 AI 交付 | 跑编辑器回归，核对预览差异、提交后重载、Godot 实读和共享依赖冲突。待补草稿应继续保留。 |
| 术语、文案、模型、界面 | `python3 tools/check_glossary.py --docs`、角色名表检查、自动测试；涉及界面时增加真实窗口检查 |
| 运行图片、动画、资源路径 | 素材目录检查、Godot 导入、相关自动测试与回归 |
| 营地或界面布局、拖放与窗口 | 原生窗口验证命中、滚动、缩放和鼠标操作；截图检查排版 |
| 战斗、地图或核心接入 | 统一战斗检查与相关夹具；入口见战斗文档 |

## 一键 QA 与基础命令

运行 `python3 tools/run_qa.py` 或 `--full` 时，启动器复制当前工作区到临时项目，为该次运行建立独立的 `user://` 和导入缓存，并在结束时清理。工作区已有的 `override.cfg` 仅用于本地游戏，QA 使用自己的配置。全量验收先导入再运行回归；日常验收在缺少导入缓存时也先导入。`--static` 只运行 Python 门禁。可通过 `GODOT_BIN` 指定引擎。每项门禁默认限时 180 秒，Godot 导入限时 300 秒，主回归套件限时 600 秒。超时计为该项失败并保留最后的输出，后续门禁继续运行。

手工单跑下文的 Godot 命令、预览或截图时，使用专用测试副本，并在副本的 `override.cfg` 设置 `application/config/use_custom_user_dir=true` 和独立的 `application/config/custom_user_dir_name`。

```sh
# 日常开发一键 QA（静态门禁 + 5 套核心 Godot 回归）
python3 tools/run_qa.py
# 合并或重大改动前全量 QA（另含编辑器、导入、棋盘、背景与综合回归）
python3 tools/run_qa.py --full
python3 tools/run_qa.py --full --native
```

按单项独立执行的基础命令：

```sh
python3 tools/check_engineering_standards.py
python3 tools/check_tooltip_policy.py
python3 tools/check_glossary.py --docs
python3 tools/check_characters.py
python3 tools/check_asset_layout.py
python3 -m unittest discover -s tools -p 'test_asset_layout.py'
python3 -m unittest discover -s tools/content_editor
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . -- --smoke-test --keyboard-smoke
git diff --check
```

先在 `data/terms.json` 或实体所属记录修改术语，再运行 `python3 tools/check_glossary.py --write-docs` 生成词典表。CI 会在推送和拉取请求时检查生成区域及活跃文档。旧称或术语标记不一致时，按文件和行号修正文案，历史例外按术语规范处理。

目录或素材变化时按上述顺序执行。GitHub Actions（`.github/workflows/validate.yml`）还会自动拦截误提交的 `.local/`、`.tools/`、`.godot/` 与打包产物，并执行归档哈希与背景资源检查。界面冒烟使用图形窗口；`--headless` 不能替代原生鼠标、桌面隐藏和系统托盘验收。

完整桌面验收可在同一入口加 `--native`。它在隔离项目中依次运行原生鼠标、键盘冒烟，并对营地首帧和各个按需挂载的页面首次打开记录三次独立启动的中位数。运行时保持桌面解锁、游戏窗口无遮挡。

原生键盘冒烟使用隔离存档，从功绩绘马、居所楼层、本阵主殿和远征双队编成等实际入口检查操作。默认的 `Godot --path . -- --smoke-test` 使用原生窗口鼠标输入，加 `--keyboard-smoke` 可复测键盘路径。两种完整运行都应输出 `UI_SMOKE_COMPLETE`、`failures=0` 并以 0 退出。可加 `--expedition-only` 单测正式远征地图的选关和出发按钮，测试会接收出发信号以免进入战斗；`--layout-only --interact` 在模拟屏幕尺寸下验证视口交互。

## Windows 入口

```powershell
.\tools\Start-Game.ps1 -Test
.\tools\Start-Game.ps1 -SmokeTest
```

先按上面的步骤设置独立存档路径，再运行上述入口。截图输出到 `.local/artifacts/`。鼠标检查要求桌面解锁且游戏窗口无遮挡。`godot --path . -- --smoke-test --keyboard-smoke` 可检查键盘流程和渲染，不替代鼠标验收。

界面冒烟测试会开**真实窗口**逐个点按钮，因此带 300 秒看门狗：超时无条件退出，跑完自动清掉本次的临时存档，不会留下点了没反应的窗口。测试用例中途抛错时协程不会走到 `quit()`，这是看门狗存在的唯一理由。

## 专项入口

| 范围 | 命令或说明 |
| --- | --- |
| 旅团布局与真实拖放 | `Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test --drag-smoke` |
| Tooltip 白名单与实机悬停 | `python3 tools/check_tooltip_policy.py`，再用 `Godot --path . --script tests/ui/test_label_tooltips.gd` 验证资材缺口和普通控件。 |
| 卡片悬浮与材质 | `Godot --path . --script tools/ui/preview_floating_cards.gd -- --smoke-test` |
| 居所页签、固定操作区与键盘培养 | `Godot --path . --script tests/ui/test_ui_polish.gd`（隔离模型；鼠标页签 + 键盘培养，可另加 `--headless`） |
| 界面可达性、资源缺口与建筑同步 | `Godot --path . --script tests/ui/test_ui_refinement.gd`（隔离模型；可加 `--headless`，覆盖扩建、缺口、单次命令、跨页建筑一致与功绩栏） |
| 设置导航、偏好与存档导入导出 | `Godot --path . --script tests/ui/test_settings_redesign.gd`（隔离模型；可加 `--headless`） |
| 本阵庭院、五厅室内与来访者 | `Godot --path . --script tests/ui/test_camp_management_ui.gd`（隔离模型；原生鼠标扩建/档案、键盘刷新/远征；可加 `--headless`） |
| 锻造坊契约、工位折帖、音效与联动 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_forge_workshop.gd` 与 `tests/ui/test_forge_workshop_ui.gd`；实机截图预览 `Godot --path . --script tools/ui/preview_forge_workshop.gd -- --smoke-test` |
| 行囊、商铺与零套利交易 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_bag_shop.gd` 与 `tests/ui/test_bag_shop_ui.gd`；实机截图预览 `Godot --path . --script tools/ui/preview_bag_shop.gd -- --smoke-test` |
| 远征战利品与胜利结算 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_expedition_drops.gd`，覆盖 40 种普通魔物／10 种首领／10 区共享拾遗／180 件物品、逐击杀三层独立多掉、普通遗留 10–20 个、秘藏 1%、区域三档有效概率与单件上限、确定性、首通、实际入账、堆叠上限、寄售与物品卷；表和接口见[掉落专题](../gameplay/EXPEDITION_DROPS.md) |
| 四种远征功能物品 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_expedition_supplies.gd`，覆盖预备／取消／切关、成功开战、30% 救援与跨波一次、寄售预留、货签真实生成、节庆胜败边界、每日共宴与存档拒脏；另用隔离存档复核行装菜单、货签菜单和庭院共宴 |
| 离线收益开场、全资源与减少动态 | `Godot --path . --script tests/ui/test_offline_receipt.gd`（隔离模型；金额动画、重开、八资源、动画中继续与减少动态；可加 `--headless`） |
| 场景配乐、角色招式与分轨静音 | [音频验收路线](audio.md#验收)覆盖同职业辨声、图鉴与实战开关、跨窗口续播与混战优先级 |
| 图鉴契约、微物理音效与跨页联动 | 随 `tests/test_runner.gd` 运行 `tests/ui/test_codex.gd`（`RefCounted` 模块）、`Godot --headless --path . --script tests/ui/test_ui_refinement.gd`、`Godot --path . --script tools/ui/preview_codex.gd` |
| 功绩阁绘马架、五态交互与 62 徽章 | `tools/ui/preview_achievement_page.gd -- --smoke-test`、`tests/ui/test_achievement_art.gd`、`tests/ui/test_achievement_layout.gd`、`Godot --path . -- --smoke-test --keyboard-smoke --achievements-only` |
| 全局主题、字体与滚动条 | `tools/ui/preview_samurai_theme.gd -- --smoke-test`、`tests/ui/test_typography.gd`、`tests/ui/test_overlay_scroll.gd` |
| 营地天气、日历与牌匾状态 | `Godot --headless --path . --script tests/ui/test_camp_dock.gd` |
| 战斗美术主题、镜头与表现 | `tests/battle_art/test_map_themes.gd`、`test_combat_presentation.gd`、`test_battle_camera.gd` |
| 角色图录与归档校验 | `Godot --headless --path . --script tests/sprites/test_gallery.gd`、`python3 tools/sprite_cleanup/verify_current.py --archive` |
| 背景资源 | [背景制作与验证](../animation/background/README.md)，覆盖营地程序化装饰的帧、天气材质、播放控制与石井屋面几何 |
| 战斗与开发工具 | `python3 tools/check_battle_integration.py --godot <Godot可执行文件路径>` |

卡片预览截图写入 `.local/artifacts/roster-redesign/` 与 `.local/artifacts/floating-cards/`。部分主题工具会更新 `docs/UI/` 中已跟踪的预览图，运行后检查 diff 再决定是否保留。

单独运行的界面专项可能覆盖一键 QA 之外的场景，报告中需分别列出结果。验证数量、失败项和性能数据随版本变化，历史数字见 [版本说明](../RELEASE_NOTES.md)。报告时记录执行环境、实际命令与失败内容，不把旧日志当成当前通过证明。

全量 QA 同时运行图标登记与内容编辑器回归，覆盖跨来源重名、生成中断回滚、页面直引图片、独立物品图标预览目录与正式 ID 写入。

完整 QA 会检查编辑器恢复场景时的重复弹窗报错，以及主回归退出时 Godot 报出的对象、资源与 RID 泄漏。
