# AGENTS.md / 远征旅团开发与协同守则

本文件是全仓开发与多人 / 多 AI Agent（Codex、Claude Code、Antigravity、Cursor、GitHub Copilot 等）协作的唯一最高宪法，适用于功能、数值、文案、界面、素材、测试与文档改动。快速上手见 [协作指南](CONTRIBUTING.md)，日常编码风格见 [代码编写规范](docs/development/coding-style.md)，专题规范见 [文档导航](docs/README.md)，文档写法与自动生成流程见 [文档编写指南](docs/development/documentation-guide.md)；修改 `scripts/views/`、`scripts/models/`、`tools/` 时须同时遵守各目录下就近生效的子 `AGENTS.md`。

---

## 1. 核心协同标准（多人与多 Agent 协作铁律）

任何人类协作者或 AI Agent 进入本仓库协作，必须遵守以下 6 条协同契约：

| 协同维度 | 强制标准与操作命令 |
| --- | --- |
| **1. 工作树与任务隔离** | 开工先跑 `git status --short --branch` 与 `python3 tools/worktree_sync.py --status` 核对位置、分支与基线。独立任务使用独立分支/工作树，已有任务延续原工作树；多 Agent 并行时明确各自文件/模块边界，避免并发改同一大文件或同一实体 ID。网页编辑器以顶栏路径标明实际写入工作树。 |
| **2. 四层防线与禁改裁判** | 首次 clone 必跑 `python3 tools/install_hooks.py` 激活共享 `.githooks/`（`pre-commit` / `commit-msg` / `pre-push`）与 `.git-blame-ignore-revs`；Codex（`.codex/hooks.json`）、Antigravity（`.agents/hooks.json`）与 Claude Code（`.claude/settings.json`）三端共用 `.codex/hooks/codex_guard.py` 自动加载开局上下文与收尾门禁。**严禁**使用 `--no-verify` / `-n` 绕过钩子，**严禁**削弱 `tools/check_*.py` / `tools/run_qa.py` 或手工抬高 `tools/standards_ratchet.json`（仅减债后经 `--update-ratchet` 收紧）。治理文件、`project.godot`、`export_presets.cfg` 与 `data/terms.json` 受 `.github/CODEOWNERS` 保护。 |
| **3. 提交与搬迁契约** | 提交与 PR 标题一律遵循 Conventional Commits（`<type>(<scope>): <简述>`，支持中英文，由 `tools/check_commit_msg.py` 在本地与 CI 双重强制，禁空标题/`WIP`/`fixup!`/冲突标记）。批量格式化（登记 `.git-blame-ignore-revs`）与目录重构尽量独立提交，不与业务逻辑混写。移动脚本用 `python3 tools/move_gdscript.py` 原子同移 `.gd` + `.gd.uid`；移动素材同步更新 `.import` 的 `source_file` 与生成脚本输出路径。 |
| **4. 高冲突文件三路合并** | `data/characters.json`、`data/camp_npcs.json`、`data/bag_shop.json`、`data/terms.json`、`data/copy/*.json` 统一保持 2 空格 UTF-8 LF（`python3 tools/format_data_json.py --check`）。跨分支/双工作区合并前必跑 `python3 tools/worktree_sync.py --audit-merge <目标分支>` 核对共同基线、重叠文件与稳定 ID 字段级差异；棘轮文件冲突一律取**更低（更严格）**上限；严禁整文件覆盖或 `reset` 吞掉对方合法修改；对齐后跑 `--verify-synced <分支A> <分支B>`。 |
| **5. 代码·数据·文档·测试闭环** | 开工前先看 [llms.txt](llms.txt) 或跑 `python3 tools/doc_context.py <路径或符号>` 一步锁定就近守则、权威文档、Skill 与门禁。接口、数据、目录或门禁变更须同提交更新正文并跑 `python3 tools/sync_docs_generated.py`（刷新 19 处自动生成区块，含 [API 参考手册](docs/api/README.md)、[测试覆盖矩阵](docs/development/test-matrix.md)、`llms.txt` 与 `CLAUDE.md` / Cursor / Copilot 守则同步）；入口变化同步 `README.md`；新建测试必须接入 QA 或 `tests/test_registry.json`（`check_test_wiring.py` 零孤儿）。 |
| **6. 可信交付与交接回执** | 严禁口头宣称“已验证”或引用旧提交日志。每次交付 / PR 必须附当前 `HEAD` 跑出的 **Receipt 2.0** 要素：**分支、提交 SHA、工作区洁净度、验收 Profile（`changed` / `default` / `full`）、实际通过门禁、`Integrity SHA-256`、`receipt.md` 路径，以及尚存风险/未覆盖项**。内循环用 `run_qa.py --changed`，交付用 `run_qa.py`，合并前跑 `run_qa.py --full` 并过 `--verify-receipt --require-clean --min-profile full`；最终合入以 GitHub Actions 远端绿灯为准。 |

---

## 2. 内容单源与扩展

| 内容 | 唯一维护入口与边界 |
| --- | --- |
| 公共术语与淘汰词 | `data/terms.json`。实体正式名在所属记录，运行时由 `Glossary` 统一解析。 |
| 人物、魔物、邻里 | `data/characters.json` 维护正式名、六职业或魔物族群、档案与图鉴资料。邻里作息、对白和图鉴资料写入 `data/camp_npcs.json` 对应记录，共用或双人对白留在共享定义，信物用 `npc_id` 关联。邻里姓名用好读、好记的和风名字，职务与尊称独立维护。历史工作簿只用于查资料。 |
| 物品、锻件、节庆 | `data/bag_shop.json`、`data/forge_workshop.json`、`data/occasions.json` 维护正式名、说明及各自图鉴资料。节庆和营地事件统一使用 `name`，跨处文案按 `OCCASIONS/ID` 引用。图鉴由内容来源构建，禁止新增重复的物品或邻里图鉴名册。收集奖励规则见 [内容注册指南](docs/development/content-registration.md#图鉴如何收录)。 |
| 物品效果、功绩条件 | `data/item_effects.json` 声明行为及参数，由 `BagItemUse` 实施，运行结果、预览和说明共用同一规则。功绩记录引用 `data/progress_metrics.json` 已登记条件。新增机制实现一次处理器或进度提供者，并同步接入校验、编辑器与回归。 |
| 正式远征 | `data/expedition/stages/stage_*.json` 一关一文件，引用棋盘库、波次库、主题库与地标。修改共享波次核对所有受影响关卡，单关调整可复制波次。游戏与编辑器共用 `expedition_stage_files.gd` 校验；`data/pve/levels/` 是独立测试用例。 |
| 内容编辑器 | 预览、直接保存和 AI 交付复用同一发布校验。写入前核对修订与共享依赖；冲突保留草稿并按磁盘最新内容应用修改。待补全字段留在草稿与任务书，通过校验后才进入正式配置。 |

**ID 是引用契约。** 改显示名时保留已发布的关卡、角色、物品、功绩和邻里 ID；确需更换标识时同步更新各处引用与存档迁移，并用旧档验证。

---

## 3. 术语、文案与排版

- **术语按 ID 引用。** 脚本调用 `Glossary`，JSON 用 `[[term:类别/ID]]`，正式页面名在导航、牌匾、提示和正文统一。先改公共词条或实体记录，废弃称呼加入淘汰规则；运行 `python3 tools/check_glossary.py --write-docs` 生成 [术语表](docs/GLOSSARY.md)，再用 `python3 tools/check_glossary.py --docs` 校验活跃文档与文案。普通 Markdown 出现易漂移页面名沿用词典的 [ID 标记写法](docs/GLOSSARY.md)。禁止手改生成区、另设名称表或放宽淘汰规则。
- **玩家可见文案 100% 数据外置。** 视图脚本保持零硬编码中文（`views_hardcoded_cjk_max = 0`）；界面与反馈写入 `data/copy/` 并经 `CopyCatalog`、`GameText` 或场景文案接口读取，实体说明和剧情归所属记录。游戏文案用中文双引号“”引用，内层用单引号‘’，动态整句引用走 `CopyFormat.quote()`。
- **按钮写动作，提示写原因与下一步。** 普通说明尽量一句讲清，单条非指南文案不超过 75 字，费用、门槛、对象与不可逆后果必须写明。费用和奖励用 `ResourceText` 与 `[[icon:资源ID]]`；并列字段用 `CopyFormat.meta()` / `join_meta()`，禁用中圆点。显示控件统一走 `UI.set_copy()`，自绘与测宽统一走 `UI.Typography`，可编辑输入保留原始文本。
- **等级排版统一。** 脚本用 `CopyFormat.level()`，JSON 用 `[[level:5]]` / `[[level:%d]]` / `[[level:{level}]]`；独立读数用 `LevelBadge`，自绘用 `UI.Typography.draw_level()`。具体等级统一用无点 `Lv N`，术语与文档健康门禁检查旧式 `Lv.N` 与数字加“级”。仅桌面营地条和小悬浮窗共用的营地图章可双色。
- **情谊数值留给玩家探索。** 对白、悬停、按钮、飘字、图鉴、物品说明与账本一律隐藏情谊点数、单次增减、升阶门槛和情谊倍率，仅用邻里反应、称号与已达阶位表达变化。

---

## 4. 玩法架构、引擎服务与存档

- **严格 6 层 DAG 与玩家主动开战。** `battle_core`/`services`/`models`/`contracts` 严禁反向依赖 `views`/`controllers`；`views` 只消费快照副本并发信号，严禁直接 `preload("res://scripts/models/...")`（只读查表走 `GameCatalogView` / `CampNpcCatalogView`）。全仓脚本保持 100% 静态类型注解（`scripts_untyped_params_max = 0`）与零未使用变量（`project.godot` 已启用 `unused_variable=2`、`unreachable_code=2`、`unused_local_constant=2`）。玩家管理动作由控制器经 `GameModel.execute()` 和 `ActionRegistry` 执行，新增动作归 `scripts/models/actions/`。启动、读档、切页、选关和调整编队不得自行开战。
- **零 Autoload 与统一服务底座。** 禁止在 `project.godot` 新增 Autoload。跨系统经 `AppServices.of(self)` 获取服务，测试用 `push_test_scope()` / `pop_test_scope()` 隔离。页面注册到 `PageRegistry`，快捷键与 `Esc` 注册到 `InputRouter`。运行日志统一走 `GameLogger`（已桥接 `OS.add_logger()` 与 `ScriptBacktrace` 脱敏 JSONL 轮转，运行时禁裸 `print()`）；诊断与监控走 `AppServices.engine_metrics()`（含 `OS.get_memory_info()`）与 `Performance.add_custom_monitor()`。后台任务走 `WorkerService`（`WorkerThreadPool`），角色帧预热走 `CharacterLibrary.prewarm_async()`（`ResourceLoader.load_threaded_request`）。
- **音频架构与资产政策。** 分轨走 `AudioService.resolve_bus()`（5 轨总线 + Limiter/LowPass/Reverb DSP），UI/SFX 走 `PolyphonicSfxPlayer`（`AudioStreamPolyphonic`），营地循环底噪走 `AudioStreamSynchronized` + `AudioStreamRandomizer`，严格响应隐藏静默与设置节能策略。允许按需引入音乐与音频资产（归入 `assets/audio/` 并受导出体积预算约束），同时保留项目内程序化拟音能力。
- **隐藏视图真休眠与着色器全局化。** 隐藏或开启「减少动态效果」（首次启动自动遵循 `DisplayServer.accessibility_should_reduce_animation()`）时立即停掉非必要轮询与动效；跨着色器共享状态统一走 `[shader_globals]`（`ui_motion_enabled`、`ui_shader_time`、`camp_*`），禁止多节点重复 `_process()` 推送全局状态。高频绘制优先复用 `BakedLayer2D`（`SubViewport UPDATE_ONCE`）、`ParticleBatch2D`（`MultiMeshInstance2D`）与 `LitSpriteFactory`，静态缓存提供 `clear_cache()` 并接入 `CacheRegistry`，详见 [工程性能规范](docs/development/engineering-standards.md)。
- **兼容旧存档并隔离验证。** 现用 `SaveStore.CURRENT_VERSION = 17`，进度为 `user://expedition_v1.json`，偏好为 `user://interface_settings.cfg`。持久结构变更同步域校验、兼容迁移、存档样本（`tests/fixtures/saves/v<N>.json` 由门禁强绑）与文档。游戏测试、工具验证、预览及截图一律用 [隔离存档](docs/development/testing.md)，禁止读写玩家真实存档。

---

## 5. 界面边界

- **管理界面固定逻辑画布 1120 × 700。** 小屏等比缩放，禁止加窄屏重排分支或全局顶栏；桌面营地条、快捷键与 `Esc` 保持可用。
- **和纸与木构表达层次。** 用材质、明度、柔和投影与方向高光表达层次，禁止给面板、卡片、按钮、木牌和输入框加显性外框、双线框或粗横条（键盘焦点环保留）。优先使用 `assets/ui/game_theme.tres` 的 `Theme` Type Variations 与 `UI.set_spacing()` / `UI.set_panel_style()` / `UI.set_ink()` / `Typography.apply()`，零裸 `StyleBoxFlat.new()` 与零裸 `create_tween()`（统一走 `UIMotion` / `TweenSlots`）。显示字体用 Crimson Pro + 方正FW筑紫A老明朝简D，正文用 IBM Plex Sans + 霞鹜文楷，实体木匾用字酷堂匡山楷书；像素素材严格近邻采样。
- **图鉴详情。** 正式名下说明一律进入共享 `CodexFactTable`（每行最多五项），故事区用黑体正文只展示背景与角色原话；技能说明、未读角标与重复领奖已移除。见 [图鉴规范](docs/UI/codex-system-design.md)。
- **小悬浮窗待办统一登记。** 通过 `FloatingReminders.collect()` 汇总持续提醒，新增待办在同一处登记稳定 ID、状态来源和优先顺序，文案入 `data/copy/interface.json`，空态显示「放松一下吧」。见 [小悬浮窗待办规范](docs/UI/settings.md#小悬浮窗待办)。
- **默认禁用悬停提示。** 仅保留资材不足（`ResourceTooltip.set_shortages()`）、庭院节庆祈福器物名称、邻里手绘姓名与行动浮签（`Artifacts.draw_action_slip()`）、商铺与锻造坊现有舞台浮签。原生、富文本和手绘提示同守白名单，定位走 `HoverPlacement`。新增例外须经维护者批准并同步门禁。见 [悬停提示规范](docs/UI/design-principles.md#tooltip-悬停提示)。

---

## 6. 素材、脚本与目录清洁

- **`assets/` 顶层白名单与图/着色器分轨。** `assets/` 仅允许 11 个登记顶层目录（`audio`/`battle`/`camp`/`characters`/`expedition`/`fonts`/`forge`/`icons`/`residence`/`shop`/`ui`，见 [assets/README.md](assets/README.md) 与 [素材规范](docs/ASSET_ORGANIZATION.md)），禁止新增未登记顶层目录或散放文件；页面图片归 `interior/` / `closeup/`，着色器归 `shaders/` 或 `ui/materials/`，严禁 `.gdshader` 混入图片目录。角色动画归 `assets/characters/{Humans,Monsters}/<角色>/`，通用图标交付 12–24 px 七档并跑 `python3 tools/icons/build_icon_index.py --rebuild-sizes`；像素精灵与图标保持 `Lossless + Nearest`。
- **代码目录组织规范与原子搬迁。** `scripts/` 单目录逻辑源码不超过 **24 份**（舒适区 ≤ 15，不含配对 `.uid`）、目录深度不超过 **4 层**，按业务子域/功能切片分组，禁建 `utils/`、`helpers/`、`misc/`、`common/` 等垃圾桶目录，域入口保留在顶层；同构批量数据/资产目录（`data/expedition/stages/`、`data/copy/**`、`assets/**`、`tests/fixtures/**`）豁免。移动脚本统一使用 `python3 tools/move_gdscript.py` 原子同移 `.gd` + `.gd.uid` 并重写全仓静态引用，再跑 `Godot --headless --path . --import` 与 `test_compile_all`。
- **元数据与归档完整性。** 新增或移动 `.gd` / 素材必须保留或经 Godot 无头导入生成配对 `.uid` / `.import`，保持 100% 顶部 `##` 契约注释覆盖。归档前确认零引用，连同导入元数据按原路径归档并更新 [归档索引](archive/README.md)；受 SHA-256 保护的历史归档严禁改动。
- **忽略与清洁边界。** 保持 `docs/`、`archive/`、`outputs/`、`artifacts/` 的 `.gdignore`。严禁提交缓存、临时配置、截图或构建产物（统一归 `.godot/`、`.tools/`、`.local/`）。

---

## 7. 交付验收速查表

| 改动类型 | 必跑检查与同步动作 |
| --- | --- |
| 文档与代码→文档同步 | `python3 tools/sync_docs_generated.py`（刷新 19 处自动生成区块，含 `docs/api/`、测试覆盖矩阵与 `llms.txt`）、`python3 tools/check_docs_health.py --check-generated`、`python3 tools/check_docs_health.py --changed`、`python3 tools/check_glossary.py --docs` 与 `git diff --check`。 |
| 日常开发 / 合并或重大改动 | 内循环 `python3 tools/run_qa.py --changed`，交付 `python3 tools/run_qa.py`，合并前 `python3 tools/run_qa.py --full` + `python3 tools/run_qa.py --verify-receipt <run_dir> --require-clean --min-profile full`。 |
| 内容、编辑器、数据或测试 | `python3 tools/format_data_json.py --check`、`python3 tools/check_content_pipeline.py`、`python3 tools/check_test_wiring.py`；角色改动加跑 `python3 tools/check_characters.py`；保存逻辑覆盖写入、重载、读档与并发冲突。 |
| 界面、文案与字库 | 用隔离存档实机检查受影响页面（1120 × 700 布局、字体、对比度、图标、空态、受阻与不可逆操作）；新增生僻汉字缺字跑 `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime`。 |
| 素材、资源路径或归档 | `python3 tools/check_asset_layout.py`、`python3 tools/check_export_budget.py` 与 `Godot --headless --path . --import`；涉及角色或历史归档加跑 `python3 tools/sprite_cleanup/verify_current.py --archive`。 |

专项验收命令、报错自愈表与 CI 范围详见 [检查与验收](docs/development/testing.md) 与 [协作指南](CONTRIBUTING.md)。
