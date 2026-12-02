# 贡献与多 Agent 协作指南（CONTRIBUTING）

欢迎参与 **远征旅团（Duelist-Idle-Expedition）** 的开发。无论你是人类开发者，还是使用 Codex、Claude Code、Antigravity、Cursor、GitHub Copilot 等 AI Agent，只需遵守下面 **两步接入 + 四层防线**，所有规范均由脚本与 CI 自动兜底，无需死记硬背。

---

## 1. 两步上手（首次 Clone 必做）

```bash
# 第一步：一次性启用跨 worktree 共享钩子（pre-commit / commit-msg / pre-push）与 git blame 忽略表
python3 tools/install_hooks.py

# 第二步：日常开发用智能增量快测，提 PR / 合并前跑默认或全量 QA（全程隔离存档）
python3 tools/run_qa.py --changed
python3 tools/run_qa.py              # 合并前建议加跑 --full
```

> **提示**：仓库已为 **Codex**（`.codex/hooks.json`）、**Antigravity**（`.agents/hooks.json`）与 **Claude Code**（`.claude/settings.json`）配置三端共用的运行期钩子与 `.agents/skills/` 技能包，签出后自动挂载；Cursor 与 Copilot 会自动加载 `.cursor/rules/project-standards.mdc` 与 `.github/copilot-instructions.md`。

---

## 2. 四层质量防线（为什么任何 Agent 都绕不过）

1. **上下文入口（单源同步）**：`AGENTS.md`（含 `scripts/views/`、`scripts/models/`、`tools/` 子目录守则）、`CLAUDE.md`、`.cursor/rules/`、`.github/copilot-instructions.md` 由 `tools/sync_docs_generated.py` 保持一致。
2. **本地与 Agent 运行期钩子**：`.githooks/`（`pre-commit` / `commit-msg` / `pre-push`）与 `.codex/hooks/codex_guard.py` 拦截 `--no-verify`、棘轮回退与提交格式违规。
3. **远端不可绕过 CI**：GitHub Actions（`.github/workflows/validate.yml`）在云端独立运行全套静态门禁、PR 提交规范、棘轮单调性、文档健康、冷导入 `--full` 回归与 Windows 启动验证；门禁、钩子、CI 与 `AGENTS.md` 均受 `.github/CODEOWNERS` 保护。
4. **编译器与报错自愈**：`project.godot` 已将未使用变量、不可达代码、未使用局部常量设为编译错误（`=2`）；任何门禁报错均附带精确修复命令。

---

## 3. 常见门禁报错与一键自愈命令

| 报错来源 | 一键修复命令 |
| --- | --- |
| 新增/移动 `.gd` 或 `.gdshader` 缺 `.uid` | `Godot --headless --path . --import`（移动脚本统一用 `python3 tools/move_gdscript.py`） |
| `data_json_format` 报错 | `python3 tools/format_data_json.py --write` |
| `docs_health` 提示自动生成区块过期 | `python3 tools/sync_docs_generated.py` |
| `glossary` 命中淘汰术语或需刷新词典 | 改用正式词条或运行 `python3 tools/check_glossary.py --write-docs` |
| `test_font_coverage` 报新增生僻汉字缺字 | `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime` |
| `asset_layout` 报图标索引过期 | `python3 tools/icons/build_icon_index.py --rebuild-sizes` |
| `test_wiring` 报新建测试未接入 QA | 将测试接入 `tools/run_qa.py`、`tests/test_runner.gd` 或 `tests/test_registry.json` |
| 重构降低了技术债需要收紧棘轮 | `python3 tools/check_engineering_standards.py --update-ratchet`（严禁手工抬高上限） |
| 双 worktree / 双分支同步合并 | `python3 tools/worktree_sync.py --audit-merge <目标分支>` |

---

## 4. 提交规范与维护者分支保护提醒

- **提交标题与 PR 标题**：遵循轻量 Conventional Commits（`<type>(<scope>): <简述>`，支持中英文，允许类型：`feat`、`fix`、`refactor`、`docs`、`chore`、`test`、`perf`、`ci`、`build`、`style`、`art`，禁止空标题、`WIP` 与冲突标记）。
- **多人协作开启分支保护**：仓库维护者在引入外部协作者时，应在 GitHub `Settings → Rules → Rulesets` 导入 [.github/main-ruleset.json](.github/main-ruleset.json)，并将 `require_code_owner_review` 设为 `true`、`required_approving_review_count` 设为 `1`，同时覆盖所有集成分支，防止门禁与裁判脚本被静默削弱。

完整开发规范见 [AGENTS.md](AGENTS.md)、[AI 文档地图](llms.txt)、[代码编写规范](docs/development/coding-style.md) 与 [文档导航](docs/README.md)；开工前可用 `python3 tools/doc_context.py <路径或符号>` 一步定位规范、API 与门禁。
