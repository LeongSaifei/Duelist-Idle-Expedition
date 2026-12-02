<!-- doc-meta: kind=spec status=active -->
# 代码编写规范（GDScript / Shader / Python）

[开发文档](README.md) · [工程性能与统一服务规范](engineering-standards.md) · [API 参考手册](../api/README.md) · [开发守则](../../AGENTS.md)

本规范定义《远征旅团》全仓日常编码风格与惯用法，供人类开发者与多 AI Agent（Codex / Claude Code / Antigravity / Cursor / Copilot）共同遵守。架构红线与性能约束见 [工程性能与统一服务规范](engineering-standards.md)。

---

## 一、文件编码、缩进与编译器红线

- **统一编码与缩进**（由 [.editorconfig](../../.editorconfig) 声明）：全仓 UTF-8 + LF + 文件尾单换行；`.gd` / `.gdshader` 使用 **Tab**（显示 4 宽），`.py` 使用 **4 空格**，`.json` / `.yml` / `.md` 使用 **2 空格**（`data/**/*.json` 由 `tools/format_data_json.py --check` 强检）。
- **零编译警告红线**（已在 [project.godot](../../project.godot) 升级为错误 `=2`）：严禁出现未使用的局部变量（`unused_variable`）、未使用局部常量（`unused_local_constant`）与不可达代码（`unreachable_code`）；确实忽略的回调参数统一用 `_` 前缀（如 `_delta: float`）。
- **100% 静态类型注解**（门禁 `scripts_untyped_params_max = 0`、`scripts_untyped_return_max = 0`）：`scripts/` 下所有函数参数与返回值必须显式标注类型（无返回写 `-> void`）；局部变量优先用 `:=` 推导或显式声明类型，集合优先写 `Array[String]`、`Array[Dictionary]` 等类型化数组。

---

## 二、命名规范（含红线 #19 自动门禁）

| 符号类别 | 命名风格 | 示例 | 门禁级别 |
| --- | --- | --- | --- |
| GDScript / Python 文件名 | `snake_case` | `camp_calendar_model.gd`、`check_docs_health.py` | **红线 #19 强检** |
| 目录名 | 业务/功能切片 `snake_case` | `scripts/views/shop_bag/`（禁 `utils`/`helpers`/`misc`/`common`） | **红线 #18 强检** |
| `class_name` / 内部类 / 枚举名 | `PascalCase` | `AppServices`、`BattleUnitSpec`、`enum PanelMode` | **红线 #19 强检** |
| 常量与枚举项 | `UPPER_SNAKE_CASE` | `CURRENT_VERSION`、`PRIORITY_MODAL` | 约定 |
| 预加载脚本/类常量 | `PascalCase` | `const UI := preload("res://scripts/views/shared/widgets/ui_theme.gd")` | 约定 |
| 公开函数与静态函数 | `snake_case` | `present_snapshot()`、`resolve_bus()` | **红线 #19 强检** |
| 私有字段与内部辅助函数 | `_snake_case` | `_state`、`_rebuild_layout()` | **红线 #19 强检** |
| 信号（`signal`） | 过去式 `snake_case` | `changed`、`page_navigated`、`action_executed`、`sound_requested` | **红线 #19 强检** |
| 信号回调 | `_on_<来源>_<事件>` | `_on_confirm_pressed()`、`_on_snapshot_changed()` | 约定 |
| 高频键 / 音频总线 / 动作域 | `StringName`（`&"..."`） | `&"camp"`、`&"UI"`、`&"info"` | 约定 |

---

## 三、GDScript 文件内部代码顺序

新建与重构脚本按 Godot 官方顺序组织，确保任意文件在 10 秒内定位接口与状态：

```gdscript
## 一句话说明本脚本职责与架构边界（100% 门禁必填，供 docs/api/ 与目录表自动抽取）。
class_name ExampleService
extends RefCounted

# 1. 信号（signal）
signal state_changed(revision: int)

# 2. 枚举与常量（enum / const，含预加载类常量）
enum Mode { IDLE, ACTIVE }
const MAX_ITEMS := 64

# 3. 导出属性、公开字段、私有字段、@onready 引用
@export var enabled: bool = true
var revision: int = 0
var _cache: Dictionary = {}

# 4. 生命周期方法（_static_init / _init / _ready / _exit_tree / _process / _draw）
static func _static_init() -> void:
	CacheRegistry.register(clear_cache)

# 5. 公开 API（带 ## 注释与完整类型签名）
## 重置内部缓存并递增修订号。
func reset() -> void:
	_cache.clear()
	revision += 1
	state_changed.emit(revision)

## 清理进程级静态缓存。
static func clear_cache() -> void:
	pass

# 6. 信号回调（_on_*）与私有辅助函数（_*）
func _on_source_updated() -> void:
	reset()
```

---

## 四、函数体量、控制流与模块拆分

- **优先早返回（Guard Clause）**：前置校验失败立即 `return`，控制正文缩进深度尽量不超过 **3 层**，避免多层嵌套 `if / else`。
- **单函数保持单一职责**：新建业务或布局函数建议控制在 **≤ 80 行**；超过 100 行且包含多个独立阶段（数据准备 / 节点搭建 / 绘制）时拆为语义明确的 `_build_*` / `_draw_*` 私有辅助函数。
- **单脚本与目录体量红线**：新建视图脚本不超过 **1,200 行**，全仓零 `>2,000` 行脚本；`scripts/` 单目录不超过 **24 份**逻辑脚本（舒适区 ≤ 15）、深度不超过 **4 层**。
- **无环协作者模式**：拆分出的 `RefCounted` 业务/渲染辅助类通过方法参数接收 `model` / `state` / `host`，**禁止持有反向强引用**以免退出时产生 `ObjectDB` 泄漏。
- **零重复造轮子**：数字排版、字体、图标、面板样式、补间与文案一律调用 [工程规范 §3 单源原语](engineering-standards.md#3-单一真相源原语dry-约束) 与 [UI 原语 API](../api/ui-primitives.md)，严禁在视图内裸写 `StyleBoxFlat.new()`、`create_tween()`、`preload("res://assets/fonts/...")` 或硬编码中文。

---

## 五、注释、空安全与错误处理

- **`##` 面向接口，`#` 只写 Why**：
  - 顶部 `##` 注释 100% 必填；`scripts/services/`、`scripts/contracts/` 与 5 个 UI 原语门面的公开方法均建议补齐一行 `##` 说明，运行 `python3 tools/sync_docs_generated.py` 后自动进入 [API 参考手册](../api/README.md)。
  - 实现内部仅在解释**设计取舍、边界前提、并发/时序约束**时写 `#` 注释，不写复述语法的废话注释；严禁提交成块注释掉的死代码或无上下文 `TODO`。
- **空安全与生命周期清理**：
  - 从 `Dictionary` 取值始终提供合理默认值并显式转类型（如 `int(data.get("count", 0))`、`String(data.get("id", ""))`）。
  - 跨帧回调、延迟调用与节点引用先判 `is_instance_valid(node)`；控制器或页面解绑时仅断开自己建立的信号连接。
- **显式错误与日志分级**：
  - 玩法动作失败统一返回 `{ok: false, code: "<stable_code>", args: [...]}`（供 `CopyCatalog` 解析提示），严禁静默吞掉非法输入。
  - 运行时日志走 `AppServices.of(self).logger`（`debug / info / warn / error`），禁止裸 `print()`；测试隔离统一使用 `AppServices.push_test_scope()` / `pop_test_scope()`。

---

## 六、Shader 与 Python 工具脚本规范

- **着色器（`*.gdshader`）**：
  - 归入对应模块 `shaders/` 或 `assets/ui/materials/`，严禁混放图片目录；跨着色器共享状态统一读取 `[shader_globals]`（`ui_motion_enabled`、`ui_shader_time`、`camp_*`），尊重「减少动态效果」开关；像素素材严格近邻采样（`filter_nearest`）。
- **工具脚本（`tools/**/*.py`）**：
  - 首行 `#!/usr/bin/env python3` + 模块 docstring + `from __future__ import annotations`；全函数写标准类型注解。
  - 仅依赖 Python 标准库（确需第三方库限定在隔离工具环境内）；路径统一用 `pathlib.Path`，文本读写显式指定 `encoding="utf-8"`。
  - 门禁脚本使用 `argparse`，通过返回退出码 `0`、违规返回非 `0` 并输出**可直接复制的自愈命令**；新增或修改门禁须配套 `tools/test_*.py` 单测并接入 `tools/run_qa.py`。

---

## 七、提交前一键自检

```sh
# 1. 代码规范、19 条硬红线（含命名规范）与棘轮校验
python3 tools/check_engineering_standards.py

# 2. JSON 格式、自动生成文档（含 docs/api/）与文档健康校验
python3 tools/format_data_json.py --check
python3 tools/sync_docs_generated.py --check
python3 tools/check_docs_health.py --check-generated

# 3. 增量或默认 QA（隔离存档）
python3 tools/run_qa.py --changed
```
