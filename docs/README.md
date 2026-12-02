<!-- doc-meta: kind=index status=active -->
# 文档导航与架构总览

[项目首页](../README.md) · [开发守则](../AGENTS.md) · [术语词典与文案规范](GLOSSARY.md) · [文档编写指南](development/documentation-guide.md) · [版本说明](RELEASE_NOTES.md) · [场景导航](../scenes/README.md)

本目录按「**总纲铁律 → 代码自动生成真值 → 现行单正文规范 → 历史快照与归档**」四层组织，并通过 [doc_map.json](doc_map.json)、[sync_docs_generated.py](../tools/sync_docs_generated.py) 与 [check_docs_health.py](../tools/check_docs_health.py) 保证**单正文、零断链、零死路径、变更自动提醒**。

---

## 一、文档架构图

```mermaid
flowchart TB
    Root["根目录入口\nREADME.md（项目首页） / AGENTS.md（开发与 Agent 守则）"]
    Core["全仓总纲（docs/ 根目录）\nGLOSSARY.md · INTERFACES.md · ASSET_ORGANIZATION.md · doc_map.json"]
    Auto["代码驱动自动生成层\nsync_docs_generated.py（19 区块，含 docs/api/、测试矩阵与 llms.txt） + check_glossary.py --write-docs"]
    Dev["development/\n启动导出 · 内容注册 · 工程规范 · 验收 · 文档指南 · 存档修复"]
    UI["UI/\n设计理念 · 各页单正文规范（图鉴/行囊/商铺/本阵/锻造/居所/远征/历书/设置）"]
    GP["gameplay/\n现行养成经济 · 双队远征 · 战利品 · 成就 · 36 邻里 · 四季天气"]
    BT["battle/\n战斗接入 · v28 核心 · 缓冲 · 战斗表现 · 地图主题与编辑器"]
    Art["animation/\n角色表 data/characters.json · 重绘与背景制作资料"]
    Hist["历史快照与归档（status=historical，只读参考）\nRELEASE_NOTES.md · almanac-production-history.md · archive/"]

    Root --> Core
    Auto -.->|"自动同步真值表"| Core
    Auto -.->|"自动同步真值表"| Dev
    Auto -.->|"自动同步真值表"| UI
    Auto -.->|"自动同步真值表"| GP
    Core --> Dev
    Core --> UI
    Core --> GP
    Core --> BT
    Core --> Art
    Core -.-> Hist
```

---

## 二、按任务快速查找

| 想做什么 | 先读入口 | 配套文档 |
| --- | --- | --- |
| 了解项目全貌、快捷键与启动方式 | [项目首页](../README.md) | [启动与导出](development/getting-started.md) |
| 新手 / AI Agent 开工前必读守则 | [AGENTS.md](../AGENTS.md) | [代码编写规范](development/coding-style.md) · [术语词典与文案规范](GLOSSARY.md) |
| 新增、改写或自动同步项目文档 | [文档编写与自动化维护指南](development/documentation-guide.md) | [代码→文档映射表](doc_map.json) |
| 打开网页编辑器，查找、编辑与验证游戏内容 | [网页内容编辑器](development/content-registration.md#使用本地内容编辑器) | [根目录启动入口](../README.md#网页内容编辑器) |
| 新增成就、物品、邻里、角色、魔物、关卡或美术，核对图鉴收录 | [游戏内容注册指南](development/content-registration.md) | [检查与验收](development/testing.md) |
| 新增或修改术语、文案、角色正式名 | [术语词典与文案规范](GLOSSARY.md) | [图鉴设计规范](UI/codex-system-design.md) |
| 了解代码分层、实时规模、服务目录与场景 | [工程目录与运行链路](development/project-structure.md) | [场景导航](../scenes/README.md) |
| 接入跨系统服务、性能优化、着色器全局化与 DRY 约束 | [工程性能与统一服务规范](development/engineering-standards.md) | [接口清单](INTERFACES.md) |
| 对接玩法模型、动作域、`shader_globals` 与存档 v16 | [接口清单](INTERFACES.md) | [API 参考手册](api/README.md) · [存档损坏修复手册](development/save-repair.md) |
| 编写场景配乐、器物拟音、角色招式或音频资产 | [游戏音频](development/audio.md) | [动效与音频设置](UI/motion.md) |
| 修改任意游戏界面、主题、字体或动效 | [界面文档导航](UI/README.md) | [界面设计理念与排版规范](UI/design-principles.md) |
| 查养成数值、锻造坊、行囊/商铺、成就、36 邻里或天气 | [玩法文档导航](gameplay/README.md) | [现行养成与经济规则](gameplay/GROWTH_RULES.md) |
| 开发战斗内核、表现、地图主题与编辑器 | [战斗文档导航](battle/README.md) | [战斗接入导航](battle/integration.md) |
| 查角色名表、像素重绘记录与背景资料 | [动画与美术资料](animation/README.md) | [素材整理规范](ASSET_ORGANIZATION.md) |
| 新增、移动、重命名或归档素材 | [素材整理规范](ASSET_ORGANIZATION.md) | [素材归档总录](../archive/README.md) |
| 运行词典、文档健康、素材、回归测试与实机预览 | [检查与验收](development/testing.md) | [测试覆盖矩阵与发版清单](development/test-matrix.md) · [版本说明](RELEASE_NOTES.md) |

---

## 三、各子目录职责与权威边界

| 目录 / 文件 | `kind / status` | 职责说明 |
| --- | --- | --- |
| `docs/GLOSSARY.md` | `generated` | 自动生成的术语表、正式名引用、文案、排版与情谊保密规则 |
| `docs/INTERFACES.md` | `reference / active` | 玩法模型、契约层、只读快照、存档 v16、自动生成的 `shader_globals` 与业务动作域 |
| [api/](api/README.md) | `generated` | 代码驱动自动生成的 API 参考手册（服务、契约、动作域、共享 UI 原语与内容编辑器 HTTP 路由） |
| `docs/ASSET_ORGANIZATION.md` | `spec / active` | 动画、图标、字体、背景与归档目录边界，及 `.import` / `.uid` / `.gdignore` 规范 |
| `docs/doc_map.json` | 机器映射表 | 代码/数据路径 glob → 权威文档映射，供 `check_docs_health.py --changed` 使用 |
| `docs/RELEASE_NOTES.md` | `changelog / historical` | 历史集成交付记录（冻结只读） |
| [development/](development/README.md) | 开发与运维 | 启动导出、内容注册、实时目录与服务清单、工程性能、验收门禁、文档编写指南与存档救援 |
| [UI/](UI/README.md) | 界面与视觉 | 全局设计理念与各页单正文规范（本阵/居所/锻造坊/行囊/商铺/远征/历书/图鉴/功绩阁/设置） |
| [gameplay/](gameplay/README.md) | 玩法与数值 | 现行养成经济、双队远征、远征战利品、成就、36 位邻里与信物、四季天气与历法 |
| [battle/](battle/README.md) | 战斗与地图 | 战斗接入链路、v28 模拟核心、预计算缓冲、战斗表现、30 套地图美术主题与编辑器 |
| [animation/](animation/README.md) | 美术资料 | 100 角色名表 `data/characters.json`、重绘与背景制作资料（不作运行根目录） |
| [archive/](../archive/README.md) | 静态归档 | 历史归档文档与废弃素材（受 SHA-256 哈希保护，严禁改动） |

---

## 四、文档维护约定

1. **单正文 + 元信息标头**：一个主题只维护一份现行正文，所有 `docs/**/*.md` 首行须带 `<!-- doc-meta: kind=... status=... -->`；新增文档须放入对应分类目录并在本页或所属子目录 `README.md` 登记，同时在 [doc_map.json](doc_map.json) 补充路径映射。
2. **现行与历史严格分离**：现行规范始终与当前源码、存档版本（`SaveStore v16`）及配置数据一致；历史记录与复盘标记 `status=historical`，豁免旧路径告警但不作现行契约。
3. **术语、健康与自动生成三门禁**：改术语后跑 `python3 tools/check_glossary.py --write-docs`；改门禁/服务/着色器全局参数/邻里/掉落后跑 `python3 tools/sync_docs_generated.py`；提交前通过 `python3 tools/check_docs_health.py --check-generated`（校验相对链接、`#锚点`、代码路径、无旧式 `Lv.N`、无孤儿、生成区同步）、`python3 tools/check_docs_health.py --changed`、`python3 tools/check_glossary.py --docs` 与 `git diff --check`。详细写法与模板见 [文档编写与自动化维护指南](development/documentation-guide.md)。
4. **目录隔离与母图保护**：`docs/` 保持 `.gdignore` 且禁止残留 `.import` / `.uid`；不得为整理文档移动 `animation/sprite/concepts/` 的母图与相对路径，也不得改写 `archive/` 历史哈希。
