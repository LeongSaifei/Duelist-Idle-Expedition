# 文档导航与架构总览

[项目首页](../README.md) · [开发守则](../AGENTS.md) · [术语词典与文案规范](GLOSSARY.md) · [版本说明](RELEASE_NOTES.md) · [场景导航](../scenes/README.md)

本目录按「**总纲与铁律 → 现行规范 → 美术资料 → 历史快照与归档**」四层组织，保证每个主题只维护一份现行权威正文，避免多处复制导致漂移。

---

## 一、文档架构图

```mermaid
flowchart TB
    Root["根目录入口\nREADME.md（项目首页） / AGENTS.md（开发守则）"]
    Core["全仓总纲（docs/ 根目录）\nGLOSSARY.md · INTERFACES.md · ASSET_ORGANIZATION.md · RELEASE_NOTES.md"]
    Dev["development/\n启动导出 · 内容注册与编辑器 · 工程规范 · 验收与存档修复"]
    UI["UI/\n设计理念 · 11 页界面规范 · 主题 / 字体 / 图标 / 动效"]
    GP["gameplay/\n现行养成经济 · 双队远征 · 成就 · 邻里与信物 · 四季天气"]
    BT["battle/\n战斗接入 · v28 核心 · 缓冲 · 战斗表现 · 地图主题与编辑器"]
    Art["animation/\n角色表 data/characters.json · 重绘记录 · 背景制作资料"]
    Hist["历史快照与归档（只读参考）\narchive/docs/ · archive/"]

    Root --> Core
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
| 新手/AI Agent 开工前必读守则 | [AGENTS.md](../AGENTS.md) | [术语词典与文案规范](GLOSSARY.md) |
| 打开网页编辑器，查找、编辑与验证游戏内容 | [网页内容编辑器](development/content-registration.md#使用本地内容编辑器) | [根目录启动入口](../README.md#网页内容编辑器) |
| 新增成就、物品、邻里、角色、魔物、关卡或美术，核对图鉴收录 | [游戏内容注册指南](development/content-registration.md) | [检查与验收](development/testing.md) |
| 新增或修改术语、文案、角色正式名 | [术语词典与文案规范](GLOSSARY.md) | [角色图鉴与数据](UI/character-codex.md) |
| 了解代码分层、场景与目录职责 | [工程目录与运行链路](development/project-structure.md#当前运行链路) | [场景导航](../scenes/README.md) |
| 接入跨系统服务、性能优化与 DRY 约束 | [工程性能与统一服务规范](development/engineering-standards.md) | [接口清单](INTERFACES.md) |
| 对接玩法模型、快照 Schema 与存档 v16 | [接口清单](INTERFACES.md) | [存档损坏修复手册](development/save-repair.md) |
| 编写场景配乐、器物声或角色招式音效 | [游戏音频](development/audio.md) | [声音设置](UI/settings.md#配乐与混音) |
| 修改任意游戏界面、主题、字体或动效 | [界面文档导航](UI/README.md) | [界面设计理念与视觉规范](UI/design-principles.md) |
| 查养成数值、锻造坊、行囊商铺、成就、邻里或天气 | [玩法文档导航](gameplay/README.md) | [现行养成与经济规则](gameplay/GROWTH_RULES.md) |
| 开发战斗内核、表现、地图主题与编辑器 | [战斗文档导航](battle/README.md) | [战斗接入导航](battle/integration.md) |
| 查角色名表、像素重绘记录与背景资料 | [动画与美术资料](animation/README.md) | [素材整理规范](ASSET_ORGANIZATION.md) |
| 新增、移动、重命名或归档素材 | [素材整理规范](ASSET_ORGANIZATION.md) | [素材归档总录](../archive/README.md) |
| 运行词典、素材、回归测试与实机预览 | [检查与验收](development/testing.md) | [版本说明](RELEASE_NOTES.md) |

---

## 三、各子目录职责与权威边界

| 目录 / 文件 | 类型 | 职责说明 |
| --- | --- | --- |
| `docs/GLOSSARY.md` | **现行权威** | 自动生成的术语表、正式名引用、文案、排版与情谊保密规则 |
| `docs/INTERFACES.md` | **现行权威** | 玩法模型、契约层、只读快照 Schema、存档 v16 与模块对外接口清单 |
| `docs/ASSET_ORGANIZATION.md` | **现行权威** | 动画、图标、字体、背景与归档目录边界，及 `.import` / `.uid` / `.gdignore` 规范 |
| `docs/RELEASE_NOTES.md` | **现行摘要** | 近期集成交付总览与历史交付索引 |
| [development/](development/README.md) | **开发与运维** | 启动导出、内容注册与编辑器、核心服务与省电规范、验收及存档救援 |
| [UI/](UI/README.md) | **界面与视觉** | 设计理念、各页面（本阵/居所/锻造坊/行囊商铺/远征/历书/图鉴/功绩阁/设置）规范与主题字体动效 |
| [gameplay/](gameplay/README.md) | **玩法与数值** | 现行养成与经济规则、双队并行远征、62 项成就、36 位邻里与信物、四季天气与历法 |
| [battle/](battle/README.md) | **战斗与地图** | 战斗接入链路、v28 模拟核心、预计算缓冲、战斗表现、30 套地图美术主题与编辑器 |
| [animation/](animation/README.md) | **美术资料** | 100 角色唯一名表 `data/characters.json`、简约像素重绘记录、制作元数据与背景参考（不作运行根目录） |
| [archive/](../archive/README.md) | **静态归档** | 历史文档归档（[`legacy_docs_20261128/`](../archive/docs/legacy_docs_20261128/README.md) 等）、零引用废弃素材、停用灵宠与旧皮肤（部分受 SHA-256 哈希保护，严禁改动） |

---

## 四、文档维护约定

1. **单正文 + 导航索引**：一个主题只维护一份现行正文，根目录 `README.md` 与各子目录 `README.md` 只承担导航与摘要职责；新增文档须放入对应分类目录并在本页或所属子目录 `README.md` 登记链接。
2. **现行与历史严格分离**：现行规范始终与当前源码、存档版本（`SaveStore v16`）及契约数据口径一致；历史方案、性能样本与批次记录明确标注日期或「已冻结」，不把历史数字当成当前规则。
3. **术语与链接双门禁**：改术语时修改 `data/terms.json` 或所属内容记录，用 `python3 tools/check_glossary.py --write-docs` 更新[术语词典](GLOSSARY.md)，再用 `python3 tools/check_glossary.py --docs` 检查活跃文档；文档内统一使用相对链接，移动文章必须同步更新所有引用且确认 `git diff --check` 无告警。
4. **目录隔离与母图保护**：`docs/` 保持 `.gdignore` 且禁止残留 `.import` / `.uid`；不得为整理文档而移动 `animation/sprite/concepts/` 的母图与相对路径，也不得改写 `archive/` 历史哈希。
