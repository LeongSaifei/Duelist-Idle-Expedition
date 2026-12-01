# AGENTS.md / 远征旅团开发守则

本文件是全仓开发与多 AI Agent（Codex / Antigravity）协作铁律，适用于功能、数值、文案、界面、素材和文档改动。专题细节见 [文档导航](docs/README.md)，文档写法与自动生成流程见 [文档编写指南](docs/development/documentation-guide.md)。开工前读取对应规范，交付时确保代码、配置、文档与验收回执对应同一次变更。

## 1. 开工到合并

1. **确认位置和基线。** 先用 `git status --short --branch` 和 `git worktree list` 核对当前工作树、分支及已有改动。独立任务用独立工作树，已有任务继续使用对应工作树。网页编辑器以顶栏路径标明实际写入位置。
2. **先查定义与受影响文档。** 新增内容先查 [内容注册指南](docs/development/content-registration.md)，沿稳定 ID 追到游戏加载、编辑器与存档引用；改界面先读 [设计规范](docs/UI/design-principles.md) 与对应页面专题（[界面导航](docs/UI/README.md)）；改素材先读 [素材规范](docs/ASSET_ORGANIZATION.md)；按 [docs/doc_map.json](docs/doc_map.json) 确认本任务关联的权威文档。
3. **更新定义、校验与文档。** 优先复用现有处理器和契约门面；新增字段、效果或关联时，同步核对执行、展示、编辑器验证、导入与旧档兼容。`data/**/*.json` 保持 2 空格 UTF-8 LF（`python3 tools/format_data_json.py --check`）；接口、流程或目录变化同一次提交更新对应正文，涉及自动生成区块运行 `python3 tools/sync_docs_generated.py`；入口变化同步 `README.md`。
4. **验收并附回执。** 按第 7 节验证受影响流程（支持 `python3 tools/run_qa.py --changed` 增量快测与 `--verify-receipt` 校验防篡改摘要）。交付说明写清分支、提交 SHA、回执 Profile、实际通过的门禁与 `receipt.md` 路径，以及尚存风险。
5. **双向同步先比较再合并。** 先用 `python3 tools/worktree_sync.py --status` 与 `--audit-merge <目标分支>` 比对共同基线、重叠文件与稳定 ID 表（角色/邻里/物品/词条）字段级差异；并发改动做三路合并并保留两边合法修改。两边对齐后运行 `python3 tools/worktree_sync.py --verify-synced <分支A> <分支B>` 核对 `HEAD` 与工作区状态。严禁用整文件覆盖或 `reset` 吞掉另一边改动。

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

## 3. 术语、文案与排版

- **术语按 ID 引用。** 脚本调用 `Glossary`，JSON 用 `[[term:类别/ID]]`，正式页面名在导航、牌匾、提示和正文统一。先改公共词条或实体记录，废弃称呼加入淘汰规则；运行 `python3 tools/check_glossary.py --write-docs` 生成 [术语表](docs/GLOSSARY.md)，再用 `python3 tools/check_glossary.py --docs` 校验活跃文档与文案。普通 Markdown 出现易漂移页面名沿用词典的 [ID 标记写法](docs/GLOSSARY.md)。禁止手改生成区、另设名称表或放宽淘汰规则。
- **玩家可见文案 100% 数据外置。** 视图脚本保持零硬编码中文（`views_hardcoded_cjk_max = 0`）；界面与反馈写入 `data/copy/` 并经 `CopyCatalog`、`GameText` 或场景文案接口读取，实体说明和剧情归所属记录。游戏文案用中文双引号“”引用，内层用单引号‘’，动态整句引用走 `CopyFormat.quote()`。
- **按钮写动作，提示写原因与下一步。** 普通说明尽量一句讲清，单条非指南文案不超过 75 字，费用、门槛、对象与不可逆后果必须写明。费用和奖励用 `ResourceText` 与 `[[icon:资源ID]]`；并列字段用 `CopyFormat.meta()` / `join_meta()`，禁用中圆点。显示控件统一走 `UI.set_copy()`，自绘与测宽统一走 `UI.Typography`，可编辑输入保留原始文本。
- **等级排版统一。** 脚本用 `CopyFormat.level()`，JSON 用 `[[level:5]]` / `[[level:%d]]` / `[[level:{level}]]`；独立读数用 `LevelBadge`，自绘用 `UI.Typography.draw_level()`。具体等级统一用无点 `Lv N`，术语与文档健康门禁检查旧式 `Lv.N` 与数字加“级”。仅桌面营地条和小悬浮窗共用的营地图章可双色。
- **情谊数值留给玩家探索。** 对白、悬停、按钮、飘字、图鉴、物品说明与账本一律隐藏情谊点数、单次增减、升阶门槛和情谊倍率，仅用邻里反应、称号与已达阶位表达变化。

## 4. 玩法架构、引擎服务与存档

- **严格 6 层 DAG 与玩家主动开战。** `battle_core`/`services`/`models`/`contracts` 严禁反向依赖 `views`/`controllers`；`views` 只消费快照副本并发信号，严禁直接 `preload("res://scripts/models/...")`（只读查表走 `GameCatalogView` / `CampNpcCatalogView`）。全仓脚本保持 100% 静态类型注解（`scripts_untyped_params_max = 0`）与零未使用变量（`project.godot` 已启用 `unused_variable=2`、`unreachable_code=2`、`unused_local_constant=2`）。玩家管理动作由控制器经 `GameModel.execute()` 和 `ActionRegistry` 执行，新增动作归 `scripts/models/actions/`。启动、读档、切页、选关和调整编队不得自行开战。
- **零 Autoload 与统一服务底座。** 禁止在 `project.godot` 新增 Autoload。跨系统经 `AppServices.of(self)` 获取服务，测试用 `push_test_scope()` / `pop_test_scope()` 隔离。页面注册到 `PageRegistry`，快捷键与 `Esc` 注册到 `InputRouter`。运行日志统一走 `GameLogger`（已桥接 `OS.add_logger()` 与 `ScriptBacktrace` 脱敏 JSONL 轮转，运行时禁裸 `print()`）；诊断与监控走 `AppServices.engine_metrics()`（含 `OS.get_memory_info()`）与 `Performance.add_custom_monitor()`。后台任务走 `WorkerService`（`WorkerThreadPool`），角色帧预热走 `CharacterLibrary.prewarm_async()`（`ResourceLoader.load_threaded_request`）。
- **音频架构与资产政策。** 分轨走 `AudioService.resolve_bus()`（5 轨总线 + Limiter/LowPass/Reverb DSP），UI/SFX 走 `PolyphonicSfxPlayer`（`AudioStreamPolyphonic`），营地循环底噪走 `AudioStreamSynchronized` + `AudioStreamRandomizer`，严格响应隐藏静默与设置节能策略。允许按需引入音乐与音频资产（归入 `assets/audio/` 并受导出体积预算约束），同时保留项目内程序化拟音能力。
- **隐藏视图真休眠与着色器全局化。** 隐藏或开启「减少动态效果」（首次启动自动遵循 `DisplayServer.accessibility_should_reduce_animation()`）时立即停掉非必要轮询与动效；跨着色器共享状态统一走 `[shader_globals]`（`ui_motion_enabled`、`ui_shader_time`、`camp_*`），禁止多节点重复 `_process()` 推送全局状态。高频绘制优先复用 `BakedLayer2D`（`SubViewport UPDATE_ONCE`）、`ParticleBatch2D`（`MultiMeshInstance2D`）与 `LitSpriteFactory`，静态缓存提供 `clear_cache()` 并接入 `CacheRegistry`，详见 [工程性能规范](docs/development/engineering-standards.md)。
- **兼容旧存档并隔离验证。** 现用 `SaveStore.CURRENT_VERSION = 16`，进度为 `user://expedition_v1.json`，偏好为 `user://interface_settings.cfg`。持久结构变更同步域校验、兼容迁移、存档样本与文档。游戏测试、工具验证、预览及截图一律用 [隔离存档](docs/development/testing.md)，禁止读写玩家真实存档。

## 5. 界面边界

- **管理界面固定逻辑画布 1120 × 700。** 小屏等比缩放，禁止加窄屏重排分支或全局顶栏；桌面营地条、快捷键与 `Esc` 保持可用。
- **和纸与木构表达层次。** 用材质、明度、柔和投影与方向高光表达层次，禁止给面板、卡片、按钮、木牌和输入框加显性外框、双线框或粗横条（键盘焦点环保留）。优先使用 `assets/ui/game_theme.tres` 的 `Theme` Type Variations 与 `UI.set_spacing()` / `UI.set_panel_style()` / `UI.set_ink()` / `Typography.apply()`，零裸 `StyleBoxFlat.new()` 与零裸 `create_tween()`（统一走 `UIMotion` / `TweenSlots`）。显示字体用 Crimson Pro + 方正FW筑紫A老明朝简D，正文用 IBM Plex Sans + 霞鹜文楷，实体木匾用字酷堂匡山楷书；像素素材严格近邻采样。
- **图鉴详情。** 正式名下说明一律进入共享 `CodexFactTable`（每行最多五项），故事区用黑体正文只展示背景与角色原话；技能说明、未读角标与重复领奖已移除。见 [图鉴规范](docs/UI/codex-system-design.md)。
- **小悬浮窗待办统一登记。** 通过 `FloatingReminders.collect()` 汇总持续提醒，新增待办在同一处登记稳定 ID、状态来源和优先顺序，文案入 `data/copy/interface.json`，空态显示「放松一下吧」。见 [小悬浮窗待办规范](docs/UI/settings.md#小悬浮窗待办)。
- **默认禁用悬停提示。** 仅保留资材不足（`ResourceTooltip.set_shortages()`）、庭院节庆祈福器物名称、邻里手绘姓名与行动浮签（`Artifacts.draw_action_slip()`）、商铺与锻造坊现有舞台浮签。原生、富文本和手绘提示同守白名单，定位走 `HoverPlacement`。新增例外须经维护者批准并同步门禁。见 [悬停提示规范](docs/UI/design-principles.md#tooltip-悬停提示)。

## 6. 素材、脚本与仓库清洁

- 角色动画与特效归 `assets/characters/{Humans,Monsters}/<角色>/`，通用图标交付 12/14/16/18/20/22/24 px 七档并运行 `python3 tools/icons/build_icon_index.py --rebuild-sizes`；场景用 `RegisteredIcon`，脚本用 `UIIcons.texture_at()`。像素精灵与图标保持 `Lossless + Nearest`，仅非像素大背景允许 `VRAM Compressed`。
- **目录组织规范与原子搬迁。** `scripts/` 单目录逻辑源码不超过 **24 份**（舒适区 ≤ 15，不含配对 `.uid`）、目录深度不超过 **4 层**，按业务子域/功能切片分组，禁建 `utils/`、`helpers/`、`misc/`、`common/` 等垃圾桶目录，域入口保留在顶层；同构批量数据/资产目录（`data/expedition/stages/`、`data/copy/**`、`assets/**`、`tests/fixtures/**`）豁免。移动脚本统一使用 `python3 tools/move_gdscript.py` 原子同移 `.gd` + `.gd.uid` 并重写全仓静态引用，再跑 `Godot --headless --path . --import` 与 `test_compile_all`。
- 新增或移动 `.gd` / 素材必须保留或经 Godot 无头导入生成配对的 `.gd.uid` / `.import`，保持 100% 顶部 `##` 契约注释覆盖。归档前确认零引用，连同导入元数据按原路径归档并更新 [归档索引](archive/README.md)；受 SHA-256 保护的历史归档严禁改动。
- 保持 `docs/`、`archive/`、`outputs/`、`artifacts/` 的 `.gdignore`。严禁提交缓存、临时配置、截图或构建产物（统一归 `.godot/`、`.tools/`、`.local/`）。

## 7. 交付验收与门禁纪律

| 改动类型 | 必跑检查与同步动作 |
| --- | --- |
| 文档与代码→文档同步 | `python3 tools/sync_docs_generated.py`（刷新 11 个自动生成区块，含多 Agent 守则同步）、`python3 tools/check_docs_health.py --check-generated`、`python3 tools/check_docs_health.py --changed`、`python3 tools/check_glossary.py --docs` 与 `git diff --check`。 |
| 日常开发 / 合并或重大改动 | 先安装共享钩子 `python3 tools/install_hooks.py`（激活 `pre-commit` / `commit-msg` / `pre-push` 与 `.git-blame-ignore-revs`），内循环用 `python3 tools/run_qa.py --changed`，交付跑 `python3 tools/run_qa.py`（合并前跑 `--full` 并用 `--verify-receipt` 核验 Receipt 2.0 摘要），附当前 `HEAD` 对应的 `receipt.md` 回执。 |
| 内容注册、编辑器、数据或测试 | `python3 tools/format_data_json.py --check`、`python3 tools/check_content_pipeline.py` 与 `python3 tools/check_test_wiring.py`（新建测试必接线，零孤儿）；角色改动跑 `python3 tools/check_characters.py`；涉及保存覆盖写入、重载、读档与并发冲突。 |
| 界面、文案与字库 | 用隔离存档实机检查受影响页面（1120 × 700 布局、字体、对比度、图标、空态、受阻与不可逆操作）；新增生僻汉字若触发 `test_font_coverage` 缺字，运行 `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime`。 |
| 素材、资源路径或归档 | 运行 `python3 tools/check_asset_layout.py` 与 `Godot --headless --path . --import`；涉及角色目录或历史归档加跑 `python3 tools/sprite_cleanup/verify_current.py --archive`。 |

**红线纪律**：共享 `.githooks/pre-commit` 与 `.codex/hooks/codex_guard.py` 强制执行静态门禁与棘轮单调性；严禁使用 `--no-verify` 绕过钩子，严禁手工调高 `tools/standards_ratchet.json`（仅允许减债后经 `--update-ratchet` 收紧）。专项命令与 CI 范围见 [检查与验收](docs/development/testing.md)。
