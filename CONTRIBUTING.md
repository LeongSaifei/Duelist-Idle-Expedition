# 协作指南

## 1. 两步上手（首次 Clone 必做）

```bash
# 第一步：一次性启用跨 worktree 共享钩子（pre-commit / commit-msg / pre-push）与 git blame 忽略表
python3 tools/install_hooks.py

# 第二步：日常开发用智能增量快测，提 PR / 合并前跑默认或全量 QA（全程隔离存档）
python3 tools/run_qa.py --changed
python3 tools/run_qa.py              # 合并前建议加跑 --full
```

## 2. 提交与验证

开发守则见 [AGENTS.md](AGENTS.md)。Git 钩子检查提交格式、文档同步和工程约束，GitHub Actions 检查静态规则、游戏运行和 Windows 启动。

个人编辑器配置、Godot 缓存和本机环境文件由 `Repository files` 检查。即使用 Git 强制加入，这项检查也会失败。共享的 Git 配置、GitHub 工作流和 Godot 的 `.gdignore` 可以正常提交。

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

完整开发规范见 [AGENTS.md](AGENTS.md)、[代码编写规范](docs/development/engineering-standards.md#编码规范) 与 [文档导航](docs/README.md)；开工前可用 `python3 tools/doc_context.py <路径或符号>` 一步定位规范、API 与门禁。
