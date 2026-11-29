# AGENTS.md · 远征旅团开发与协作铁律

本文件为《远征旅团 · Duelist-Idle-Expedition》仓库级强制约定。**任何新增功能、界面修改、素材变更、数值扩展或文档更新，都必须先遵守以下规则。** 完整文档入口见 [文档导航](docs/README.md)。

---

## 1. 术语、文案与词典维护铁律

新增功能、改界面、加物品/NPC/职业或改文档前，先查阅 [术语词典与文案规范](docs/GLOSSARY.md)：

- **有新术语必更新词典（三同步铁律）**：凡新增或修改任何游戏术语（资材、职业、角色正式名、页面/建筑/工位、物品/刀铭/药油/技艺/信物/珍玩套组、品质档位、NPC/头衔/互动动作、地域、图鉴分卷、功绩分类、气候系统等），**必须同步完成三件事**：
  1. 更新运行时唯一真相源：`scripts/contracts/glossary.gd`（含 `RETIRED_TERMS` 与 `validate_self()`）、`scripts/contracts/copy_format.gd`、`scripts/contracts/copy_catalog.gd`；100 位角色/魔物正式名只改 `docs/animation/sprite/sprite_list.xlsx` 并运行 `python3 tools/sprite_cleanup/sync_character_names.py`；
  2. 运行 `python3 tools/check_glossary.py --write-docs` 生成 [docs/GLOSSARY.md](docs/GLOSSARY.md) 的术语表，并更新对应业务文档；
  3. 提交或同步前必跑 `python3 tools/check_glossary.py --docs` 与回归测试通过。**严禁只在单个页面或文档里私自造词或改名。**
- **术语雅而短、文案白而明**：固定专名保持和风精炼且全仓单源引用；说明、空态引导、操作提示、拦截反馈与 NPC 互动说明必须通俗易懂、一句讲清（收口至 `CopyCatalog` 或 `CampNpcs.action_plain_ui()`，单条非指南文案 ≤ 75 字、零淘汰词）。NPC 小茶托顶栏只显纯净姓名与情谊（不拼冗长 `姓名 · 职业`），悬停必配和纸白话说明与消耗图标（`Artifacts.draw_action_slip()`）。
- **槽位 / 职业 / 系谱 / 立绘四层边界**：招贤馆、居所、远征、战斗、战报与招募账本统一经 `Data.slot_hero()` / `Data.visual_name()` 按 `visual_id` 显示 `character_names.gd` 中的唯一正式名（确保 12 槽位零重名、与图鉴 100% 同名）。历史随机 `nickname` 仅保留旧档兼容、**严禁显示**；系谱（美术分类）与职业（数值模板）并非 1:1，不得混用。

---

## 2. 界面设计与视觉约定

修改或设计游戏界面前，先阅读 [界面设计理念与视觉规范](docs/UI/design-principles.md)，再从 [界面文档导航](docs/UI/README.md) 找到对应子界面的规范。

- **禁止显性外描边边框**：禁止给面板、抽屉、卡片、按钮、木牌、输入框绘制外线框、像素边框、双线内框或卡片顶部粗横条（唯一例外是键盘导航无障碍焦点环）。层次感必须靠 **和纸/木纹物理材质、明度沉降、多层柔和 AO 投影与顶部方向高光** 表达。
- **明亮克制、低视觉疲劳**：阅读与交互面优先暖米和纸配深墨褐字色，避免漆黑底板配高饱和亮线框；夜景氛围保持通透。
- **唯一固定画布 `1120 × 700`**：所有管理界面统一锁定 `1120 × 700`（`unresizable = true`，小屏按比例缩放画布而非重排），**不再适配 `760×300` 等最小/窄窗口**，禁止新增紧凑窗口重排分支。
- **无顶栏纯净窗口**：管理窗口不设顶部标题栏、左侧标题文案与顶部页签条；靠顶沿隐形拖带拖动、桌面营地条或快捷键 **`1–9`**（远征 / 居所 / 本阵 / 道场 / 设置 / 功绩阁 / 历书 / 图鉴 / 锻造坊）、**`0`**（商铺）、**`B`**（行囊）切页，**`Esc`** 逐层返回或收合。
- **双轨字体与零外部音频**：`display / heading / section` 用 Crimson Pro（`lnum=1`/`tnum=1`）回退 Noto Serif SC；`body / action / caption` 用 IBM Plex Sans（`tnum=1`）回退 Noto Sans SC；场景实体木匾专用 `assets/fonts/plaque/` 毛笔楷书，禁止回退已归档像素字体。全站零外部音频文件，程序化微音效走 `ui_audio.gd`、自然白噪音走 `camp_ambient_audio.gd`，严格响应「减少动态效果」、隐藏静默与 `60/30 FPS` 节能策略。
- **默认主题与子界面样式**：`assets/ui/game_theme.tres` 提供基础控件的默认外观，`scripts/views/shared/ui_theme.gd` 提供共享配色和绘制函数。子界面可按专题规范定义材质、用色、字号、间距、控件外观与文案语气，遵守全局字体、术语、数字排版和交互要求。同一子界面的同类元素共用组件、样式或文案入口。只影响一个子界面的调整在对应代码和文档内完成。
- **所有界面默认禁用 Tooltip。** 资材不足时，可在对应费用项显示缺少的数量和资材图标（`ResourceTooltip.set_shortages()`）。保留邻里的手绘姓名与状态浮签，互动菜单可说明具体行动、消耗或今日互动余次（`Artifacts.draw_action_slip()`）。商铺和锻造坊舞台保留现有手绘浮签。其余界面和场景一律禁止悬停浮注，包括按钮、建筑、卡片、库存、快捷键和一般禁用原因。自绘浮签、富文本内联提示与原生 Tooltip 适用同一规则。必要信息应放在正文、操作反馈或点击打开的详情中。规则及验收见[悬停提示规范](docs/UI/design-principles.md#tooltip-悬停提示)。
- **像素图标规范**：通用 UI、物品图标（46 枚 `32×32`）与气象图标复用现有资源入口，采用和风器物意象与 `TEXTURE_FILTER_NEAREST` 近邻采样。专用图标按素材规范维护，禁止在页面脚本里私造内联 SVG。
- **场景沉浸与职责清晰**：拒绝办公软件表单式排版。本阵保持全屏活态庭院 + 底部檐廊条 + 室内五厅（主殿 / 库房 / 招贤馆 / 茶亭 / 商铺），居所专注多楼层町家旅团整备，锻造坊承接熔炉 / 刀铭 / 技艺 / 药油交互，行囊与商铺承接全仓器物收纳、床之间珍玩陈设与零套利交易，图鉴统一归口独立《图鉴》。

---

## 3. 架构、工程性能与存档边界

核心服务骨架、待机省电与 DRY 约束细则另见 [工程性能与统一服务规范](docs/development/engineering-standards.md)：

- **严格 MVC 与零自动开战**：View 只消费 `GameModel.snapshot()` 副本并发出信号，绝不直接修改模型或读写存档；玩家管理操作经控制器调用 `GameModel.execute()` 校验执行，营地产出与战斗结算由业务模块推进，控制器统一调度持久化。启动、读档、切页与调整成员**绝不自动触发战斗**。
- **零 Autoload 服务隔离与域化扩展**：禁止在 `project.godot` 注册全局 Autoload 单例；跨系统服务统一经 `AppServices.of(self)` 获取（测试期用 `push_test_scope()` / `pop_test_scope()` 隔离）。新增音频必须经 `AudioService.resolve_bus()` 分轨（`UI / SFX / Ambient / BGM`）；新增全局快捷键与 `Esc` 栈注册到 `InputRouter`；新增页面注册到 `PageRegistry`，由页面声明快照域并实现呈现、环境应用与适用的会话复位入口；新增玩法动作按域拆分至 `scripts/models/actions/*_actions.gd` 注册到 `ActionRegistry`，不再往 `game_model.gd` 堆叠巨型 `match`。
- **待机省电、DRY 与零泄漏**：含 `_process()` 的视图或动画组件必须在隐藏或开启「减少动态效果」时主动 `set_process(false)`，严禁隐藏节点每帧空转；禁止在 `_draw()` 或高频路径重复分配资源或重读静态 JSON；持有静态纹理/样式缓存的类必须提供 `clear_cache()` 并在退出时统一清理；数字格式化、字体、图标、重入补间与样式盒必须复用 `CopyFormat` / `UI.Typography` / `UIIcons` / `UIMotion` / `UI.make_box`。
- **存档演进与测试隔离**：游戏进度现行格式为 **`SaveStore.CURRENT_VERSION = 15`**（`user://expedition_v1.json`，偏好独立存于 `user://interface_settings.cfg`）。新增持久字段必须同步更新 `scripts/services/save_validation/` 对应域的白名单校验、`scripts/services/save_migrations/` 的兼容迁移与存档样本。所有测试、预览与截图工具一律使用隔离存档，**严禁读写或覆盖玩家真实存档**。

---

## 4. 素材整理与归档约定

新增、移动、重命名、归档或重新生成素材之前，先阅读 [素材整理规范](docs/ASSET_ORGANIZATION.md)：

- **目录与职责分离**：动画根目录必须是 `assets/animations/`（复数，禁建 `assets/animation/`）；图标原图放 `assets/ui/icons/source/`、序列帧/图集放 `assets/ui/icons/frames/` 并在 `source/catalog.json` 登记，禁止新增 `icons/samurai/` 类风格前缀层；图标 Godot 动画放 `assets/animations/icons/`，PNG/SVG 不得混入。角色现役类别仅限 `Humans` / `Monsters`（灵宠已归档，不得恢复）。
- **路径变更同步**：移动资源须保留 `.import` / `.uid` 身份，同步更新生成器、运行引用、清单、测试与文档并由 Godot 重新导入；不得破坏帧序、循环、速度、像素密度、锚点或透明背景。
- **过时素材归档与仓库清洁**：经全仓脚本、场景、测试与 UID 核验零引用的过时素材/脚本，连同 `.import` / `.uid` 按原路径归档至 `archive/<category>/<name>_YYYYMMDD/`，附 `README.md` 与 SHA-256 `archive_manifest.json`（排除 `.DS_Store`）并更新 [archive/README.md](archive/README.md)。**严禁改动受哈希保护的历史归档**（`archive/character_assets_20261026/`、`archive/retired_familiars_20261111/`、`archive/ui/almanac_stamp_generators_20261128/`）。岁时印章的素材 README 与现行生成脚本由素材门禁检查，后续改稿复用生成脚本。`docs/`、`archive/`、`outputs/`、`artifacts/` 须保持 `.gdignore`，禁止在 `docs/` 残留 `.import` / `.uid`；本地缓存、截图与构建产物统一放 `.godot/`、`.tools/`、`.local/`，严禁提交。

---

## 5. 并行 Worktree 协作与变更验收

- **并行工作树防覆盖纪律**：独立任务在独立 worktree 开发；向主工作区同步前必须先比对文件修改时间与 `diff`，遇并发改动必须执行无损三路合并，严禁盲目整文件覆盖。二进制表 `docs/animation/sprite/sprite_list.xlsx` 严禁用旧分支整表覆盖，必须基于主分支最新表增量修改后重跑 `sync_character_names.py`。
- **必过验收清单**（完整专项命令见 [检查与验收](docs/development/testing.md) 与 [工程规范](docs/development/engineering-standards.md)）：
  - **一键 QA 门禁**：日常开发跑 `python3 tools/run_qa.py`（静态门禁 + 5 套核心 Godot 回归），合并/重大改动前跑 `python3 tools/run_qa.py --full`（含 `test_runner.gd`、`--import` UID 查重与棋盘/背景套件）；
  - **工程规范与棘轮门禁**：`python3 tools/check_engineering_standards.py`（零 Autoload / 字体与音频总线单源 / `.gdignore` / 快照只读纯度硬阻断 + 超大脚本行数/`StyleBoxFlat.new()`/`create_tween()` 棘轮只降不升）；
  - **术语与名表**：`python3 tools/check_glossary.py --docs` 与 `python3 tools/sprite_cleanup/sync_character_names.py --check`；
  - **素材与归档**：`python3 tools/check_asset_layout.py`、Godot 无头导入（`--headless --path . --editor --import --quit`）；涉及角色目录或历史归档时加跑 `python3 tools/sprite_cleanup/verify_current.py --archive`；
  - **视觉与文档**：UI 改动须截取实机运行图逐页复核光影、对比度与排版；功能、接口、存档版本或目录变更须同步更新对应文档，确认相对链接有效且 `git diff --check` 无告警。
