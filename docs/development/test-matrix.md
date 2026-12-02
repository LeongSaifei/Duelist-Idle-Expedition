<!-- doc-meta: kind=reference status=active -->
# 测试覆盖矩阵、编写规范与发版验收清单

[开发文档](README.md) · [检查与验收](testing.md) · [代码编写规范](coding-style.md) · [API 参考手册](../api/README.md)

本页与 [检查与验收](testing.md) 配套：前者说明怎么跑 QA 命令与 CI 流水线，本页维护**实时测试资产覆盖矩阵（自动生成）**、**新测试编写与接入规范**以及**发版前手工探索性验收 Checklist**。

---

## 一、功能域 ↔ 自动化测试覆盖矩阵

<!-- GENERATED:BEGIN:test_coverage_matrix -->
> 以下实时覆盖矩阵由 `python3 tools/sync_docs_generated.py` 直接扫描 `tests/`、`tools/`、`tools/run_qa.py` 与 `tests/test_registry.json` 生成（共 **88** 份 GDScript 测试、**21** 份 Python 测试，其中 **13** 份原生桌面测试、**3** 份手工基准，`check_test_wiring.py` 强制 0 孤儿）；严禁手工修改生成区。

| 功能域 | 测试路径 | 文件数 | 自动执行通道 | 核心验证范围 |
| --- | --- | --- | --- | --- |
| 核心服务、编译与性能 | `tests/architecture/` | 3 | 默认回归（`run_qa`） | 全脚本静态编译、AppServices/SaveStore v5–v16 迁移与损坏档、性能预算 |
| 玩法模型与成长经济 | `tests/gameplay/` · `tests/models/` | 8 | `test_runner`（`--full`） / 默认回归（`run_qa`） | 本阵、招贤、锻造坊、行囊/商铺、采集、战利品掉落与功能补给 |
| 综合回归主控与基建（5,404+ 断言） | `tests/test_runner.gd` · `tests/test_framework.gd` | 2 | `test_runner`（`--full`） / 全量运行（`--full`） | 断言基建与经济、养成、编队、图鉴、功绩阁、邻里、排版与布局端到端串联回归 |
| 营地与邻里界面 | `tests/ui/camp/` | 6 | `test_runner`（`--full`） / 原生桌面（`--native`） / 默认回归（`run_qa`） | 本阵大厅、桌面营地条、36 邻里互动、历书与天气表现 |
| 远征与编队界面 | `tests/ui/expedition/` | 7 | `test_runner`（`--full`） / 原生桌面（`--native`） | 双队远征、编队拖放、备战成长面板、角色预览与地标 |
| 商铺、行囊、锻造与图鉴界面 | `tests/ui/shop_codex/` | 5 | `test_runner`（`--full`） | 行囊、商铺、锻造坊、图鉴分卷、功绩阁排版与徽章像素验收 |
| 共享 UI 架构、排版、图标与设置 | `tests/ui/shared/` | 16 | `test_runner`（`--full`） / 原生桌面（`--native`） / 默认回归（`run_qa`） | 1120 × 700 几何不变量、字库覆盖、混排、图标动效、设置页与主题 |
| 战斗核心与 PVE 关卡 | `tests/battle_core/` · `tests/pve/` | 15 | `battle_integration`（`--full`） | 点圆碰撞、地形导航、预计算缓冲、技能数值与关卡集成 |
| 战斗表现与地图主题 | `tests/battle_art/` | 18 | 全量运行（`--full`） / 原生桌面（`--native`） | 镜头追踪、受击特效、抛射物、地图岛屿、桥梁落脚与 30 套主题 |
| 角色精灵与背景资产 | `tests/sprites/` · `tests/backgrounds/` | 8 | `test_runner`（`--full`） / 全量运行（`--full`） | 高清角色帧、动作样式、行走周期、背景图层与动态动画 |
| 静态门禁、文档与内容编辑器（Python） | `tools/**/test_*.py` · `.agents/**/test_*.py` | 21 | 静态门禁（`--static` / CI） | QA 契约、工程红线、棘轮单调性、文档健康、术语、图标、精灵与编辑器 |

### 非无头原生与基准测试登记表（`tests/test_registry.json`）

| 类别 | 测试脚本 | 运行条件 |
| --- | --- | --- |
| 原生桌面（`native`） | `tests/battle_art/test_battle_ui_interactions.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/battle_art/test_combat_presentation.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/camp/test_headquarters_colors.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/camp/test_headquarters_layout.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/expedition/test_expedition_landmarks.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/expedition/test_expedition_redesign.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/expedition/test_expedition_scroll.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/shared/test_bgm_transitions.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/shared/test_label_tooltips.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/shared/test_macos_desktop.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/shared/test_resource_hover.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/shared/test_ui_polish.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 原生桌面（`native`） | `tests/ui/shared/test_ui_refinement.gd` | 需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行 |
| 手工基准（`manual_bench`） | `tests/battle_core/bench_buffered_core.gd` | 性能基准或桌面冒烟入口，按需手工执行 |
| 手工基准（`manual_bench`） | `tests/ui/shared/benchmark_startup.gd` | 性能基准或桌面冒烟入口，按需手工执行 |
| 手工基准（`manual_bench`） | `tests/ui/shared/ui_smoke.gd` | 性能基准或桌面冒烟入口，按需手工执行 |
<!-- GENERATED:END:test_coverage_matrix -->

---

## 二、新增测试编写与接入规范

### 1. 隔离与卫生铁律
- **严禁触碰玩家真实存档**：所有 Godot 测试必须在 `run_qa.py` 临时项目目录或隔离 `user://` 下运行；跨系统服务测试统一用 `AppServices.push_test_scope(svc)` / `pop_test_scope()` 隔离，结束时释放节点并清理静态缓存，确保退出无 `ObjectDB / RID` 泄漏。
- **零孤儿测试门禁（`check_test_wiring.py`）**：新建任何 `tests/**/test_*.gd` 或 `tools/**/test_*.py` 后，**必须**接入以下通道之一，否则门禁直接拦截：
  1. **日常高频/核心回归**：注册进 `tools/run_qa.py` 默认门禁列表或 `tests/test_runner.gd`；
  2. **耗时/专项无头回归**：注册进 `tools/run_qa.py` 的 `if full:` 区块或 `tools/check_battle_integration.py`；
  3. **纯静态/工具单测**：在 `tools/run_qa.py` `_static_gates()` 注册 `unittest` 门禁；
  4. **依赖真实窗口或音频上下文的测试**：在 [test_registry.json](../../tests/test_registry.json) 的 `native` 或 `manual_bench` 中显式登记。
- **配对 `.gd.uid`**：新建 `tests/**/*.gd` 后运行 `Godot --headless --path . --import` 生成并提交 `.gd.uid`。

### 2. 无头 GDScript 测试最小模板

```gdscript
## <一句话说明本测试覆盖的模块与边界>
extends SceneTree

const AppServicesScript := preload("res://scripts/services/app_services.gd")
var _failures := 0
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(cond: bool, desc: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("FAIL: " + desc)

func _run() -> void:
	var svc := AppServicesScript.new()
	AppServicesScript.push_test_scope(svc)
	# ... 构造纯模型 / 契约 / 视图断言 ...
	_check(true, "example invariant holds")
	AppServicesScript.pop_test_scope()
	svc.dispose()
	print("EXAMPLE_TEST_OK checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
```

### 3. Python 工具单测模板
- 放置于 `tools/test_<topic>.py`，继承 `unittest.TestCase`，使用 `tempfile.TemporaryDirectory()` 隔离临时文件，不依赖外部网络或本机绝对路径，并在 `tools/run_qa.py` `_static_gates()` 登记执行。

---

## 三、发版前手工探索性验收 Checklist

以下体验维度无法由 Linux 无头 CI 完全替代，每次正式发版或大改动合入前须在目标桌面（macOS / Windows）逐项核对：

- [ ] **桌宠窗口与鼠标穿透**：底部桌面营地条置顶/透明无黑边、空白区域正确穿透到下层应用、点击建筑与邻里热区响应准确；切小悬浮窗与收折/展开无闪烁。
- [ ] **1120 × 700 固定画布与多屏缩放**：在 1080p / 2K / Retina（HiDPI）屏幕下等比缩放清晰，像素精灵严格近邻采样无发糊，切页、弹窗与滚动条无裁切。
- [ ] **快捷键与 `Esc` 逐层返回**：管理页快捷键、`Tab` 切页、模态确认弹窗、`Esc` 逐层退出与桌面营地条联动正常，无焦点丢失。
- [ ] **五轨音频与节能静默**：`UI` / `SFX` / `Ambient` / `BGM` 音量滑块与静音开关即时生效；窗口隐藏或开启「减少动态效果」后环境音静默、逐帧动画停转、CPU 占用回落至待机水平。
- [ ] **存档兼容与救援**：在隔离目录用旧版存档（`tests/fixtures/saves/`）实测升级读档、自动保存、失焦立即落盘、手动导出/导入与损坏档备份恢复，确认读档后不会自行开战。
- [ ] **成品包首启与日志脱敏**：运行 `release-smoke` 导出的 Windows / macOS 成品包，确认首启无缺字（生僻字/标点完整）、无控制台报错，且设置页「导出诊断包」中不含本机用户名或存档原文。
