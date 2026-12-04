<!-- doc-meta: kind=runbook status=active -->
# 文档编写与自动化维护指南

[开发文档](README.md) · [文档首页](../README.md) · [开发守则](../../AGENTS.md) · [检查与验收](testing.md)

本指南规定《远征旅团》文档的写作标准、代码驱动自动生成区块与变更同步流程，供人类开发者与多 AI Agent（Codex / Antigravity）共同遵守。

---

## 一、四种文档体裁与 `doc-meta` 标头

每份 `docs/**/*.md` 首行必须包含标准化元信息注释（GitHub/IDE 不可见，供 `tools/check_docs_health.py` 自动校验）：

```markdown
<!-- doc-meta: kind=spec status=active -->
```

| `kind` | `status` | 适用场景 | 写法与篇幅要求 |
| --- | --- | --- | --- |
| `spec` | `active` | 页面/玩法/架构现行规范（如 `UI/*.md`、`gameplay/*.md`） | **建议 ≤ 180 行**；写设计定位、不变量、接口入口链接、验收命令；不抄代码、不记版本流水账 |
| `generated` | `generated` | 全量或局部由脚本生成的真值表（如 `GLOSSARY.md`） | 严禁手改 `<!-- GENERATED:BEGIN:... -->` 区块，改源码/数据后跑生成脚本 |
| `runbook` | `active` | 启动、内容注册、验收、存档修复等操作手册 | 按「前提 → 可复制命令 → 预期结果」编写，不堆砌设计史 |
| `reference` / `index` | `active` | `README.md` 导航页、`INTERFACES.md`、`project-structure.md` | 易变统计与目录表优先走 `sync_docs_generated.py` 自动生成 |
| `changelog` / `postmortem` | `historical` | 发行记录、历史故障复盘（如 `RELEASE_NOTES.md`、[历书故障复盘](../../archive/docs/ui/almanac-production-history.md)） | 标注日期与冻结基线；豁免旧代码路径告警，但仍强检文档间相对链接 |

---

## 二、6 条写作铁律

1. **一主题一正文**：一个页面或业务系统只维护 1 份现行 `spec`，禁止把“排版”和“系统设计”拆成两份互相重复的文档。
2. **前 30 行不变量前置（面向 AI 快速点读）**：每份活跃规范或长参考页必须在顶部前 30 行给出核心不变量（TL;DR）与精确代码/API 入口，方便人类与 AI 局部读取即可避坑。
3. **写 Why 与不变量，不抄代码**：解释设计取舍与不可突破的契约边界；具体字段和实现用相对链接或反引号路径指向最新源码。
4. **局部契约贴代码写**：单脚本职责、线程安全与缓存清理约定直接写在脚本顶部 `##` 注释中（由 `sync_docs_generated.py` 自动汇总进目录与 `docs/api/`）。
5. **易变事实交给脚本生成**：禁止手抄 QA 门禁总数、存档版本号、角色/关卡/着色器数量、API 签名或测试文件清单。
6. **代码与文档同一次提交更新**：改接口、流程或目录时，同步更新关联文档并跑通健康门禁。

---

## 三、标准 `spec` 骨架模板（可直接复制）

```markdown
<!-- doc-meta: kind=spec status=active -->
# <模块/页面名>设计、排版与接口规范

[上级导航](README.md) · [设计理念](design-principles.md) · [文档首页](../README.md)

## 一、设计定位与克制边界
- 不变量 1 / 2 / 3（严禁突破的红线）

## 二、核心布局 / 规则与交互
- 关键空间几何、状态转换或数值边界（易变统计引用数据源，不手抄）

## 三、模块入口与契约
| 层级 | 文件 | 职责 |
| --- | --- | --- |

## 四、验收命令
- 可直接复制的隔离存档 QA 与预览命令
```

---

## 四、自动化工具链速查

```sh
# 0. 开工前 1 步定位上下文（适合 AI 与人类：输入路径或关键词，输出守则/规范/API/行号/门禁）
python3 tools/doc_context.py scripts/views/forge/forge_page.gd
python3 tools/doc_context.py forge_smelt

# 1. 改了代码/数据/门禁后，一键同步所有代码驱动的自动生成文档区块（含 docs/api/ 与 llms.txt）
python3 tools/sync_docs_generated.py

# 2. 改了术语或实体名后，同步术语词典
python3 tools/check_glossary.py --write-docs

# 3. 查看本次改动影响了哪些权威文档（由 docs/doc_map.json 驱动）
python3 tools/check_docs_health.py --changed

# 4. 校验全仓文档健康（断链 / 断 #锚点 / 死代码路径 / 孤儿文档 / 生成区同步）
python3 tools/check_docs_health.py --check-generated
```

`docs_health` 与 `docs_health_tests` 已纳入 `python3 tools/run_qa.py`、`.githooks/pre-commit` 与 `.codex/hooks/codex_guard.py`；新增系统或页面文档时，同步登记一条映射规则到 [doc_map.json](../doc_map.json)。
