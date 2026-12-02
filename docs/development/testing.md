<!-- doc-meta: kind=runbook status=active -->
# 检查与验收

[开发文档](README.md) · [测试覆盖矩阵与编写规范](test-matrix.md) · [素材整理规范](../ASSET_ORGANIZATION.md) · [统一术语词典与文案规范](../GLOSSARY.md)

从仓库根目录执行命令。以下 `Godot` 表示本机 Godot 4.7.2 可执行文件；macOS 通常为 `/Applications/Godot.app/Contents/MacOS/Godot`。

## 按改动选择检查

| 改动 | 检查 |
| --- | --- |
| 只改 Markdown 与文档目录 | 运行 `python3 tools/check_docs_health.py --check-generated`、`python3 tools/check_glossary.py --docs` 和 `git diff --check` |
| 内容注册、编辑器保存或 AI 交付 | 跑编辑器回归，核对预览差异、提交后重载、Godot 实读和共享依赖冲突。待补草稿应继续保留。 |
| 术语、文案、模型、界面 | `python3 tools/check_glossary.py --docs`、角色名表检查、自动测试；涉及界面时增加真实窗口检查 |
| 运行图片、动画、资源路径 | 素材目录检查、Godot 导入、相关自动测试与回归 |
| 营地或界面布局、拖放与窗口 | 原生窗口验证命中、滚动、缩放和鼠标操作；截图检查排版 |
| 战斗、地图或核心接入 | 统一战斗检查与相关夹具；入口见战斗文档 |

## 一键 QA 与基础命令

本地和 GitHub Actions 使用同一套 `tools/run_qa.py` 检查定义。日常开发使用已有缓存的临时副本。全量和 CI 从空导入缓存开始，运行目录和 `user://` 均与玩家存档隔离。静态检查在工作区执行，运行时和编辑器测试在临时项目执行。可通过 `GODOT_BIN` 指定 Godot 4.7.2 stable。

首次克隆或多人/多 Agent 协作开发前，运行一次本地钩子安装命令，即可通过共享的 `core.hooksPath=.githooks` 对主仓库与所有 `git worktree` 同时启用 `pre-commit`（<3 秒纯静态、`.gd.uid` 配对与防棘轮倒退检查）与 `pre-push`（静态全量 + 核心引擎冒烟）：

```sh
python3 tools/install_hooks.py
```

| 阶段 | 命令或 GitHub 检查 | 覆盖范围 |
| --- | --- | --- |
| 日常开发 | `python3 tools/run_qa.py` | 静态规则（含防棘轮倒退、导出包体预算、内容管线含采集/掉落跨表校验）和核心运行回归（含数据表与视图脚本字库字形覆盖、无头性能基准门禁），自动生成绑定当前 `HEAD` 的 `receipt.md` 验收回执 |
| 静态门禁 | `python3 tools/run_qa.py --static`，**QA / Static** | 素材、术语、角色、19 条工程硬红线（含 6 层 DAG、零孤儿测试、命名卫生、图标/字体直载禁令、静态 `res://` 与 `.uid` 完整性、运行时禁裸 `print()`）、棘轮单调性（含 `views_hardcoded_cjk_max`）、导出包体预算、内容管线跨表引用、悬停规则、归档哈希及误提交产物；PR 阶段同时核对新增视图脚本零债务与零硬编码中文 |
| 合并前 | `python3 tools/run_qa.py --full`，**QA / Headless** | 冷导入、核心与综合回归、编辑器、棋盘、角色图录、背景和战斗专项。CI 已独立执行静态作业，因此运行时作业使用 `--full --runtime-only` |
| Windows 源码启动 | **QA / Windows launcher** | Windows 本机启动、首次导入、复用与修复缓存 |
| 原生桌面 | `python3 tools/run_qa.py --full --native` | 原生窗口鼠标和键盘、窗口切换、启动与首次打开计时 |
| 发布前 | **Verify release packages** | Windows 和 macOS 使用正式预设导出并运行成品，在隔离目录验证进入营地、加载图标、写入及重读存档、正常退出 |

Godot 门禁要求退出码为 0、输出该用例的成功完成标记，并且日志无运行错误、导入错误或退出泄漏。失败用例在自己的测试进程中检查预期错误。默认单项限时 180 秒，冷导入限时 300 秒，综合回归和战斗集成各限时 600 秒。冷导入失败时，依赖导入的测试停止运行。

每次执行保存原始日志和 `summary.json`，原生运行还保留截图。默认位置为 `.local/artifacts/qa/run-*/`，CI 每项上传自己的验收文件。用 `--output-dir` 指定结果位置，或用 `--gate` 复验单项。例如：

```sh
python3 tools/run_qa.py --gate godot_import_uid
python3 tools/run_qa.py --gate native_mouse
python3 tools/run_qa.py --full --native
```

手工单跑下文的 Godot 命令、预览或截图时，使用专用测试副本，并在副本的 `override.cfg` 设置 `application/config/use_custom_user_dir=true` 和独立的 `application/config/custom_user_dir_name`。

先在 `data/terms.json` 或实体所属记录修改术语，再运行 `python3 tools/check_glossary.py --write-docs` 生成词典表。CI 会在推送和拉取请求时检查生成区域及活跃文档。旧称或术语标记不一致时，按文件和行号修正文案，历史例外按术语规范处理。

[验证工作流](../../.github/workflows/validate.yml)在拉取请求和 `main` 提交后运行。仓库管理员在三项固定名称的检查跑通后，使用 [main 规则集定义](../../.github/main-ruleset.json)启用拉取请求与必过检查。若仓库已有同名规则，更新已有规则。启用后核对 `main` 的适用规则和下一条拉取请求的必过项。

[发布包工作流](../../.github/workflows/release-smoke.yml)随版本标签运行，也可手动执行。结果以发布候选提交为准。测试导出使用正式预设并写入独立的测试专用存档目录。验收作业上传日志及结论。

完整桌面验收可在同一入口加 `--native`。它在隔离项目中依次运行原生鼠标、键盘冒烟，并对营地首帧和各个按需挂载的页面首次打开记录三次独立启动的中位数。运行时保持桌面解锁、游戏窗口无遮挡。

原生键盘冒烟使用隔离存档，从功绩绘马、居所楼层、本阵主殿和远征双队编成等实际入口检查操作。默认的 `Godot --path . -- --smoke-test` 使用原生窗口鼠标输入，加 `--keyboard-smoke` 可复测键盘路径。两种完整运行都应输出 `UI_SMOKE_COMPLETE`、`failures=0` 并以 0 退出。可加 `--expedition-only` 单测正式远征地图的选关和出发按钮，测试会接收出发信号以免进入战斗；`--layout-only --interact` 在模拟屏幕尺寸下验证视口交互。

## 自动生成的门禁清单

<!-- GENERATED:BEGIN:qa_gates -->
> 以下清单由 `python3 tools/sync_docs_generated.py` 直接读取 `tools/run_qa.py` 生成（当前共 **21** 项静态门禁、**9** 项默认运行时门禁、**24** 项 `--full` 扩展运行时门禁）。

| 门禁 ID | 执行阶段 | 超时上限 |
| --- | --- | --- |
| `qa_contract_tests` | 静态（`--static` / 默认） | `180s` |
| `move_gdscript_tests` | 静态（`--static` / 默认） | `180s` |
| `asset_layout` | 静态（`--static` / 默认） | `180s` |
| `character_names` | 静态（`--static` / 默认） | `180s` |
| `glossary` | 静态（`--static` / 默认） | `180s` |
| `docs_health` | 静态（`--static` / 默认） | `180s` |
| `docs_health_tests` | 静态（`--static` / 默认） | `180s` |
| `engineering_standards` | 静态（`--static` / 默认） | `180s` |
| `ratchet_monotonic` | 静态（`--static` / 默认） | `180s` |
| `data_json_format` | 静态（`--static` / 默认） | `180s` |
| `test_wiring` | 静态（`--static` / 默认） | `180s` |
| `export_budget` | 静态（`--static` / 默认） | `180s` |
| `content_pipeline` | 静态（`--static` / 默认） | `180s` |
| `p2_gate_tests` | 静态（`--static` / 默认） | `180s` |
| `content_editor_tests` | 静态（`--static` / 默认） | `180s` |
| `tooltip_policy` | 静态（`--static` / 默认） | `180s` |
| `icon_registration_tests` | 静态（`--static` / 默认） | `180s` |
| `glossary_tests` | 静态（`--static` / 默认） | `180s` |
| `sprite_cleanup_tests` | 静态（`--static` / 默认） | `180s` |
| `sprite_forge_tests` | 静态（`--static` / 默认） | `180s` |
| `sprite_archive` | 静态（`--static` / 默认） | `180s` |
| `test_compile_all` | 核心运行（默认） | `180s` |
| `mixed_copy_layout` | 核心运行（默认） | `180s` |
| `test_font_coverage` | 核心运行（默认） | `180s` |
| `test_core_services` | 核心运行（默认） | `180s` |
| `test_perf_budget` | 核心运行（默认） | `180s` |
| `test_expedition_dual_roster` | 核心运行（默认） | `180s` |
| `test_settings_redesign` | 核心运行（默认） | `180s` |
| `test_offline_receipt` | 核心运行（默认） | `180s` |
| `test_camp_management_ui` | 核心运行（默认） | `180s` |
| `test_combat_camera_tracking` | 全量运行（`--full`） | `180s` |
| `test_battle_effects` | 全量运行（`--full`） | `180s` |
| `test_actor_animation_v2` | 全量运行（`--full`） | `180s` |
| `test_impact_vfx_polish` | 全量运行（`--full`） | `180s` |
| `test_combat_vfx_3_0` | 全量运行（`--full`） | `180s` |
| `test_projectile_art` | 全量运行（`--full`） | `180s` |
| `test_battle_locomotion` | 全量运行（`--full`） | `180s` |
| `test_board_island` | 全量运行（`--full`） | `180s` |
| `test_arena_drag` | 全量运行（`--full`） | `180s` |
| `test_battle_camera` | 全量运行（`--full`） | `180s` |
| `test_board_art` | 全量运行（`--full`） | `180s` |
| `test_board_effects` | 全量运行（`--full`） | `180s` |
| `test_bridge_footing` | 全量运行（`--full`） | `180s` |
| `test_combat_cohesion` | 全量运行（`--full`） | `180s` |
| `test_hover_movement_path` | 全量运行（`--full`） | `180s` |
| `test_map_themes` | 全量运行（`--full`） | `180s` |
| `camp_roof_masks` | 全量运行（`--full`） | `180s` |
| `test_background_assets` | 全量运行（`--full`） | `180s` |
| `test_background_animations` | 全量运行（`--full`） | `180s` |
| `character_gallery` | 全量运行（`--full`） | `180s` |
| `test_human_movement` | 全量运行（`--full`） | `180s` |
| `test_sprite_animations` | 全量运行（`--full`） | `180s` |
| `test_runner` | 全量运行（`--full`） | `600s` |
| `battle_integration` | 全量运行（`--full`） | `600s` |
<!-- GENERATED:END:qa_gates -->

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
| 旅团布局与真实拖放 | `Godot --path . --script tools/ui/previews/preview_roster_redesign.gd -- --smoke-test --drag-smoke` |
| Tooltip 白名单与实机悬停 | `python3 tools/check_tooltip_policy.py`，再用 `Godot --path . --script tests/ui/shared/test_label_tooltips.gd` 验证资材缺口和普通控件。 |
| 卡片悬浮与材质 | `Godot --path . --script tools/ui/previews/preview_floating_cards.gd -- --smoke-test` |
| 居所页签、固定操作区与键盘培养 | `Godot --path . --script tests/ui/shared/test_ui_polish.gd`（隔离模型；鼠标页签 + 键盘培养，可另加 `--headless`） |
| 界面可达性、资源缺口与建筑同步 | `Godot --path . --script tests/ui/shared/test_ui_refinement.gd`（隔离模型；可加 `--headless`，覆盖扩建、缺口、单次命令、跨页建筑一致与功绩栏） |
| 设置导航、偏好与存档导入导出 | `Godot --path . --script tests/ui/shared/test_settings_redesign.gd`（隔离模型；可加 `--headless`） |
| 本阵庭院、五厅室内与来访者 | `Godot --path . --script tests/ui/camp/test_camp_management_ui.gd`（隔离模型；原生鼠标扩建/档案、键盘刷新/远征；可加 `--headless`） |
| 锻造坊契约、工位折帖、音效与联动 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_forge_workshop.gd` 与 `tests/ui/shop_codex/test_forge_workshop_ui.gd`；实机截图预览 `Godot --path . --script tools/ui/previews/preview_forge_workshop.gd -- --smoke-test` |
| 行囊、商铺与零套利交易 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_bag_shop.gd` 与 `tests/ui/shop_codex/test_bag_shop_ui.gd`；实机截图预览 `Godot --path . --script tools/ui/previews/preview_bag_shop.gd -- --smoke-test` |
| 远征战利品与胜利结算 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_expedition_drops.gd`，覆盖 40 种普通魔物／10 种首领／10 区共享拾遗／180 件物品、逐击杀三层独立多掉、普通遗留 10–20 个、秘藏 1%、区域三档有效概率与单件上限、确定性、首通、实际入账、堆叠上限、寄售与物品卷；表和接口见[掉落专题](../gameplay/EXPEDITION_DROPS.md) |
| 四种远征功能物品 | 随 `tests/test_runner.gd` 运行 `tests/gameplay/test_expedition_supplies.gd`，覆盖预备／取消／切关、成功开战、30% 救援与跨波一次、寄售预留、货签真实生成、节庆胜败边界、每日共宴与存档拒脏；另用隔离存档复核行装菜单、货签菜单和庭院共宴 |
| 离线收益开场、全资源与减少动态 | `Godot --path . --script tests/ui/camp/test_offline_receipt.gd`（隔离模型；金额动画、重开、八资源、动画中继续与减少动态；可加 `--headless`） |
| 场景配乐、角色招式与分轨静音 | [音频验收路线](audio.md#验收)覆盖同职业辨声、图鉴与实战开关、跨窗口续播与混战优先级 |
| 图鉴契约、微物理音效与跨页联动 | 随 `tests/test_runner.gd` 运行 `tests/ui/shop_codex/test_codex.gd`（`RefCounted` 模块）、`Godot --headless --path . --script tests/ui/shared/test_ui_refinement.gd`、`Godot --path . --script tools/ui/previews/preview_codex.gd` |
| 功绩阁绘马架、五态交互与 62 徽章 | `tools/ui/previews/preview_achievement_page.gd -- --smoke-test`、`tests/ui/shop_codex/test_achievement_art.gd`、`tests/ui/shop_codex/test_achievement_layout.gd`、`Godot --path . -- --smoke-test --keyboard-smoke --achievements-only` |
| 全局主题、字体与滚动条 | `tools/ui/previews/preview_samurai_theme.gd -- --smoke-test`、`tests/ui/shared/test_typography.gd`、`tests/ui/shared/test_overlay_scroll.gd` |
| 营地天气、日历与牌匾状态 | `Godot --headless --path . --script tests/ui/camp/test_camp_dock.gd` |
| 战斗美术主题、镜头与表现 | `tests/battle_art/test_map_themes.gd`、`test_combat_presentation.gd`、`test_battle_camera.gd`、`test_actor_animation_v2.gd`、`test_impact_vfx_polish.gd`、`test_combat_vfx_3_0.gd` |
| 角色图录与归档校验 | `Godot --headless --path . --script tests/sprites/test_gallery.gd`、`python3 tools/sprite_cleanup/verify_current.py --archive` |
| 背景资源 | [背景制作与验证](../animation/background/README.md)，覆盖营地程序化装饰的帧、天气材质、播放控制与石井屋面几何 |
| 战斗与开发工具 | `python3 tools/check_battle_integration.py --godot <Godot可执行文件路径>` |

卡片预览截图写入 `.local/artifacts/roster-redesign/` 与 `.local/artifacts/floating-cards/`。部分主题工具会更新 `docs/UI/` 中已跟踪的预览图，运行后检查 diff 再决定是否保留。

单独运行的界面专项可能覆盖一键 QA 之外的场景，报告中需分别列出结果。验证数量、失败项和性能数据随版本变化，历史数字见 [版本说明](../RELEASE_NOTES.md)。报告时记录执行环境、实际命令与失败内容，不把旧日志当成当前通过证明。

全量 QA 同时运行图标登记与内容编辑器回归，覆盖跨来源重名、生成中断回滚、页面直引图片、独立物品图标预览目录与正式 ID 写入。

完整 QA 会检查编辑器恢复场景时的重复弹窗报错，以及主回归退出时 Godot 报出的对象、资源与 RID 泄漏。
