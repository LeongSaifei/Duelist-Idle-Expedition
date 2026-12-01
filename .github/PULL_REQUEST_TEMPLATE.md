## 改动概要
<!-- 说明本次改动的背景、影响范围与核心变更 -->

## 规范与门禁自检（人类 & AI Agent 必填）
- [ ] 已安装并触发本地钩子（`python3 tools/install_hooks.py`），未绕过 `.githooks/`（禁用 `--no-verify`）
- [ ] 未新增 `project.godot` Autoload、未违反 6 层 DAG 依赖、未调高 `tools/standards_ratchet.json` 基线、未削弱门禁脚本
- [ ] 所有新增/移动的 `.gd` / `.gdshader` 已运行 `Godot --headless --path . --import` 并提交配对 `.uid`（零孤儿/重复 UID）
- [ ] 涉及 `data/` 或文档改动已跑 `python3 tools/format_data_json.py --check`、`python3 tools/sync_docs_generated.py --check`、`python3 tools/check_docs_health.py --check-generated`、`python3 tools/check_glossary.py --docs`
- [ ] 新增测试已接入 `tools/run_qa.py` / `tests/test_runner.gd` / `tests/test_registry.json`（`python3 tools/check_test_wiring.py` 通过）
- [ ] 涉及界面改动已在 1120 × 700 隔离存档下实机复核

## Receipt 2.0 机器签名 QA 验收回执
<!-- 请直接粘贴本次 HEAD 下 `python3 tools/run_qa.py`（合并前推荐 `--full`）生成的 `.local/artifacts/qa/run-*/receipt.md` 内容，并标明 Profile 与 Integrity SHA-256 -->

```markdown
（粘贴 receipt.md 内容）
```

## 尚存风险 / 后续事项
<!-- 如有未覆盖的手工检查或后续计划，请明确列出 -->
