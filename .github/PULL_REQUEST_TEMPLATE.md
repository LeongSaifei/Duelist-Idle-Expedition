## 改动概要
<!-- 说明本次改动的背景、影响范围与核心变更 -->

## 规范与门禁自检（人类 & AI Agent 必填）
- [ ] 已安装并触发本地钩子（`python3 tools/install_hooks.py`）
- [ ] 未新增 `project.godot` Autoload、未调高 `tools/standards_ratchet.json` 基线、未削弱门禁脚本
- [ ] 所有新增/移动的 `.gd` / 资源已运行 `Godot --headless --path . --import` 并提交配对 `.gd.uid`
- [ ] 涉及文案/术语改动已跑 `python3 tools/check_glossary.py --docs` 且 `test_font_coverage` 通过
- [ ] 涉及界面改动已在 1120 × 700 隔离存档下实机复核

## 机器签名 QA 验收回执
<!-- 请直接粘贴本次 HEAD 提交下 `python3 tools/run_qa.py` 生成的 `.local/artifacts/qa/run-*/receipt.md` 内容 -->

```markdown
（粘贴 receipt.md 内容）
```

## 尚存风险 / 后续事项
<!-- 如有未覆盖的手工检查或后续计划，请明确列出 -->
