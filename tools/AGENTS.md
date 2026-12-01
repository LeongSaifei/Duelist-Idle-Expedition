# tools/ 门禁与工具守则（Codex 就近生效 · 防改裁判红线）

本目录包含仓库的自动化质量裁判、文档生成与协同工具脚本，受 `.github/CODEOWNERS` 与 CI 保护：

1. **严禁为通过测试而削弱裁判**：不得放宽 `check_engineering_standards.py`、`check_export_budget.py`、`check_glossary.py`、`check_tooltip_policy.py`、`check_ratchet_monotonic.py`、`check_docs_health.py`、`check_test_wiring.py`、`format_data_json.py` 或 `run_qa.py` 中的校验规则与淘汰词。
2. **棘轮只降不升**：严禁调高 `tools/standards_ratchet.json` 中的任何上限或传入 `--allow-increase`。仅当你的重构真正降低了技术债指标时，才运行 `python3 tools/check_engineering_standards.py --update-ratchet` 收紧基线。
3. **代码与文档自动生成同步**：增删 QA 门禁、服务/动作域、UI 模块、邻里/掉落数据或 AI 守则后，运行 `python3 tools/sync_docs_generated.py` 刷新所有自动生成区块，并用 `python3 tools/check_docs_health.py --check-generated` 校验。
4. **改动工具必须自测**：修改任何门禁脚本后，必须运行 `python3 -m unittest discover -s tools -p 'test_*.py'` 及 `python3 tools/run_qa.py --static` 验证通过。
