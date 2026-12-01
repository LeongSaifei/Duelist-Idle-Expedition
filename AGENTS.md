# AGENTS.md / 远征旅团开发守则

本文件是全仓约定，适用于功能、数值、文案、界面、素材和文档改动。专题细节见[文档导航](docs/README.md)。工作前读取对应规范，交付时让代码、配置、文档和验收结果对应同一次变更。

## 1. 开工到合并

1. **确认位置和基线。** 先用 `git status --short --branch` 和 `git worktree list` 核对当前工作树、分支及已有改动。独立任务用独立工作树。已有任务继续使用对应工作树。网页编辑器以顶栏路径标明实际写入位置。
2. **找到定义和读者。** 新增内容先查[内容注册指南](docs/development/content-registration.md)，用现有条目的稳定 ID 追到游戏加载、编辑器和存档引用。改界面先读[设计规范](docs/UI/design-principles.md)和[页面专题](docs/UI/README.md)，改素材先读[素材规范](docs/ASSET_ORGANIZATION.md)。
3. **更新定义、校验和文档。** 能复用的规则先在现有处理器里配置。新增字段、效果或关联时，同时核对执行、展示、编辑器验证、导入和旧数据兼容。接口、流程、目录变更更新对应正文，入口变化同步 README。词典生成规则见第 3 节。
4. **检查并记录结果。** 按第 7 节验证受影响的流程。交付说明写清实际通过的检查、尚存的问题和所在分支。
5. **双向同步先比较再合并。** 比对分支共同基线、提交及两边未提交差异。遇并发改动做三路合并，角色表等按稳定 ID 合并记录，保留两边合法修改。两边对齐后分别核对 `HEAD` 与工作区状态。禁止用整文件覆盖或重置吞掉另一边改动。

## 2. 内容单源与扩展

| 内容 | 唯一维护入口与边界 |
| --- | --- |
| 公共术语与淘汰词 | `data/terms.json`。实体正式名在所属记录，运行时由 `Glossary` 统一解析。 |
| 人物、魔物、邻里 | `data/characters.json` 维护正式名、六职业或魔物族群、档案与图鉴资料。邻里的个人作息、对白和图鉴资料写入 `data/camp_npcs.json` 对应记录，共用或双人对白留在共享定义。信物用 `npc_id` 关联。邻里姓名用好读、好记的和风名字，职务和尊称独立维护。历史工作簿只用于查资料。 |
| 物品、锻件、节庆 | `data/bag_shop.json`、`data/forge_workshop.json`、`data/occasions.json` 的业务记录维护正式名、说明及各自图鉴资料。节庆和营地事件统一使用 `name`，跨处文案按 `OCCASIONS/ID` 引用。图鉴由内容来源构建，禁止新增重复的物品或邻里图鉴名册。独立的收集奖励规则见[内容注册指南](docs/development/content-registration.md#图鉴如何收录)。 |
| 物品效果、功绩条件 | `data/item_effects.json` 声明行为及参数，由 `BagItemUse` 实施。运行结果、预览和可计算说明共用同一规则。功绩记录引用 `data/progress_metrics.json` 已登记的条件。新增机制实现一次处理器或进度提供者，并同时接入校验、编辑器与回归。 |
| 正式远征 | `data/expedition/stages/stage_*.json` 一关一文件，引用棋盘库、波次库、主题库和地标。波次声明兼容棋盘。修改共享波次要核对所有受影响的关卡，单关调整可复制波次。游戏和编辑器验证共用 `expedition_stage_files.gd` 的解析与校验。 `data/pve/levels/` 是独立测试用例。 |
| 内容编辑器 | 预览、直接保存和 AI 交付复用同一发布校验。写入前核对当前修订及被引用的共享资源。发生冲突保留草稿，按磁盘最新内容应用修改。待补全字段留在本地草稿和任务书，通过校验后才进入正式配置。 |

**ID 是引用契约。** 改显示名时保留已发布的关卡、角色、物品、功绩和邻里 ID。确需更换标识时，更新各处引用与存档迁移，并用旧档验证。

## 3. 术语、文案与排版

- **术语按 ID 引用。** 脚本调用 `Glossary`，JSON 用 `[[term:类别/ID]]`，正式页面名在导航、牌匾、提示和正文统一。先改公共词条或实体所属记录，把确认废弃的称呼加入淘汰规则。运行 `python3 tools/check_glossary.py --write-docs` 生成[术语表](docs/GLOSSARY.md)，再运行 `python3 tools/check_glossary.py --docs` 检查活跃文档与文案。普通 Markdown 出现容易漂移的页面名时沿用词典的 [ID 标记写法](docs/GLOSSARY.md)。禁止手改生成区域、在页面另设名称表或放宽淘汰规则来通过检查。
- **玩家可见文案由数据维护。** 界面与反馈按用途写入 `data/copy/`，实体说明和专属剧情写在所属记录。优先复用 `CopyCatalog`、`GameText` 和场景文案接口。NPC 动态对白与允许的悬停用模板，代码负责选句、填参和渲染。迁移保留原有数量、对象与格式占位符。剧情原句按语义核对。游戏文案用中文双引号“”引用，内层用单引号‘’，动态整句引用走 `CopyFormat.quote()`。
- **按钮写动作，提示写原因与下一步。** 普通说明尽量一句讲清，单条非指南文案不超过 75 字。费用、门槛、对象和不可逆后果必须写明。费用和奖励使用 `ResourceText` 与 `[[icon:资源ID]]`，保留数量占位符；并列字段使用 `CopyFormat.meta()` 或 `join_meta()`。字段内中英数字及图标使用随字号计算的小间距，独立字段使用更宽的间距。 显示控件统一使用 `UI.set_copy()`，自绘和测宽统一使用 `UI.Typography`，可编辑输入保留原始文本。玩家可见文字禁用中圆点和页面私定的固定间隔，详见[排版规范](docs/GLOSSARY.md)。
- **等级排版统一。** 脚本用 `CopyFormat.level()`，JSON 用 `[[level:5]]`、`[[level:%d]]` 或 `[[level:{level}]]`。独立读数用 `LevelBadge`，场景自绘用 `UI.Typography.draw_level()`，按钮和普通正文用 `UI.set_copy()`，内嵌图文用 `ResourceText.set_description()`。具体等级统一用 `Lv N`，术语门禁检查旧写法与数字加“级”。`Lv` 和数字之间的间距由共用排版生成。仅桌面营地条和小悬浮窗共用的营地图章可以双色。
- **情谊数值留给玩家探索。** 对白、悬停、按钮、飘字、图鉴、物品说明和账本一律隐藏情谊点数、单次增减、升阶门槛和情谊倍率。用邻里反应、称号及已达到的阶位表达变化。

## 4. 玩法架构与存档

- **严格 MVC，玩家主动开战。** 视图只消费快照副本并发信号。玩家的管理动作由控制器经 `GameModel.execute()` 和 `ActionRegistry` 校验执行，新增动作归对应的 `scripts/models/actions/`。产出与战斗结算由业务域推进，持久化由控制器调度。启动、读档、切页、选关和调整编队不得自行开战。
- **服务与页面有明确入口。** 禁止在 `project.godot` 新增 Autoload。跨系统用 `AppServices.of(self)`，测试用 `push_test_scope()` 与 `pop_test_scope()` 隔离。页面注册到 `PageRegistry` 并声明快照域、表现、环境与会话复位。全局快捷键和 `Esc` 注册到 `InputRouter`。分轨走 `AudioService.resolve_bus()`，响应隐藏静默及设置中的节能策略；允许引入音乐与音频资产（归入 `assets/audio/` 并受导出体积预算约束），也可保留项目内程序化拟音实现。
- **隐藏视图主动停更。** 隐藏或开启「减少动态效果」时停掉相应非必要轮询和动效。绘制和高频路径避免重复分配资源或读静态 JSON。静态缓存提供 `clear_cache()` 并接入统一清理。复用格式、字体、图标、补间和样式入口，详见[工程性能规范](docs/development/engineering-standards.md)。
- **兼容旧存档并隔离验证。** 现用 `SaveStore.CURRENT_VERSION = 16`，进度为 `user://expedition_v1.json`，偏好为独立文件 `user://interface_settings.cfg`。持久结构变更同步域校验、兼容迁移、存档样本与文档。游戏测试、工具验证、预览及截图一律用[隔离存档](docs/development/testing.md)，禁止读写玩家真实存档。

## 5. 界面边界

- **管理界面固定逻辑画布 1120 × 700。** 小屏等比缩放，禁止加窄屏重排分支或全局顶栏。桌面营地条、快捷键和 `Esc` 保持可用。
- **和纸与木构表达层次。** 用材质、明度、柔和投影和方向高光。禁止给面板、卡片、按钮、木牌和输入框加显性外框、双线框或粗横条，键盘焦点环保留。复用 `UI.Typography`、`UIIcons`、`UIMotion` 和 `UI.make_box()`，基础控件样式来自 `assets/ui/game_theme.tres`。显示字体用 Crimson Pro 及 方正FW筑紫A老明朝简D，正文用 IBM Plex Sans 及 霞鹜文楷，实体木匾用字酷堂匡山楷书。像素素材用近邻采样。专题改动保持各页自身风格和职责。
- **图鉴详情**。正式名下的说明一律进入共享资料表，每行最多五项。故事区用黑体正文，只显示背景和角色原话。技能说明、未读与图鉴回程入口已移除。见[图鉴规范](docs/UI/codex-system-design.md)。
- **小悬浮窗待办统一登记。** 通过 `FloatingReminders.collect()` 汇总业务快照中的持续提醒。新增待办在同一处登记稳定 ID、状态来源和优先顺序，文案写入 `data/copy/interface.json`，验证出现、清除和超宽时的行为。页面只消费汇总，沿优先顺序显示一行完整条目，超宽项及其后的条目省略。空态显示「放松一下吧」。详见[小悬浮窗待办规范](docs/UI/settings.md#小悬浮窗待办)。
- **默认禁用悬停提示。** 仅保留费用项资材不足（`ResourceTooltip.set_shortages()`）、庭院节庆祈福器物的悬停名称、邻里手绘姓名与状态浮签及行动提示（`Artifacts.draw_action_slip()`）、商铺与锻造坊现有舞台浮签。原生、富文本和手绘提示同守白名单。允许的浮签使用 `HoverPlacement` 定位，顶部不足向下翻，左右收进画布。必要信息放在正文、反馈或点击后的详情。新增例外须经项目维护者批准，并同步规范与检查门禁。见[悬停提示规范](docs/UI/design-principles.md#tooltip-悬停提示)。

## 6. 素材与仓库清洁

- 角色动画与特效放在 `assets/characters/{Humans,Monsters}/<角色>/`。图标按用途和 ID 放在 `assets/icons/` 对应包。通用图标交付 12、14、16、18、20、22、24 像素七档，特殊尺寸须在原包登记并适配后使用。运行 `python3 tools/icons/build_icon_index.py --rebuild-sizes` 生成尺寸图集与共享索引。场景用 `RegisteredIcon` 声明尺寸，脚本用 `UIIcons.texture_at()`。平台启动及导出按平台要求引用文件。页面素材归对应的专题目录。营地前景装饰由 `camp_decoration_art.gd` 绘制，天气使用营地共享着色器。清理素材时从正式游戏入口核对实际绘制。
- 移动素材保留 `.import` 和 `.uid` 身份，更新引用、生成器、清单和文档，再用 Godot 导入。保持帧序、速度、像素密度和锚点。归档前核对脚本、场景、测试和 UID 均无引用，连同导入元数据按原路径归档，附说明与 SHA-256 清单，并更新[归档索引](archive/README.md)。受哈希保护的历史归档禁止改动。
- 保持 `docs/`、`archive/`、`outputs/`、`artifacts/` 的 `.gdignore`。禁止提交缓存、临时配置、截图或构建产物，统一存入 `.godot/`、`.tools/` 或 `.local/`。

## 7. 交付验收

| 改动 | 应完成的检查 |
| --- | --- |
| 文档 | `python3 tools/check_glossary.py --docs`、相对链接和 `git diff --check`。 |
| 日常开发 / 合并或重大改动 | 先安装共享钩子 `python3 tools/install_hooks.py`，再用隔离存档运行 `python3 tools/run_qa.py` / `python3 tools/run_qa.py --full`，交付时附上当前 `HEAD` 对应的 `receipt.md` 验收回执。遇到失败先定位原因，工程棘轮只降不升（由 `check_ratchet_monotonic.py` 与 CI 强制校验）。 |
| 内容注册、编辑器或玩法 | 跑相应回归并走实际入口。涉及保存时覆盖写入、重载、读档及适用的并发冲突。角色改动跑 `python3 tools/check_characters.py`。 |
| 界面、文案渲染 | 用隔离存档实机检查受影响页面，在 1120 × 700 逻辑画布复核布局、字体、对比度、图标和占位符。覆盖适用的空态、受阻、已领取及不可逆操作。 |
| 素材、资源路径或归档 | 运行 `python3 tools/check_asset_layout.py` 及 Godot 无头导入。涉及角色目录或历史归档，加跑 `python3 tools/sprite_cleanup/verify_current.py --archive`。 |

专项命令与 CI 范围见[检查与验收](docs/development/testing.md)。维护文档时核对实现和命令，历史记录保留当时的时间与基线。
