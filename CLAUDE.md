# CLAUDE.md — Expedition Guild Agent Entrypoint

Read [AGENTS.md](AGENTS.md) first before modifying any file. `AGENTS.md` is the single source of truth for all gameplay, UI, copy, asset, and architecture rules in this repository.

## Non-Negotiable Machine-Enforced Red Lines
<!-- GENERATED:BEGIN:agent_guardrails_claude -->
1. **Zero Autoloads & 6-Layer DAG**: never add `[autoload]` entries in `project.godot`; access services via `AppServices.of(self)`. Enforce strict one-way dependencies (`battle_core`/`services`/`models`/`contracts` never depend on `views`/`controllers`; `views` never preload `scripts/models/` directly — route read-only catalog reads through `GameCatalogView` / `scripts/contracts/`).
2. **Never Tamper with Gates or Ratchets**: never bypass hooks (`--no-verify` / `-n`), weaken `tools/check_*.py`, or raise ceilings in `tools/standards_ratchet.json` (`--allow-increase` is human-only). Keep `views_hardcoded_cjk_max = 0`, `scripts_untyped_params_max = 0`, `scripts_untyped_return_max = 0`, and zero unused variables.
3. **Paired `.gd.uid` & Zero Duplicate/Orphan UIDs**: every new or moved `.gd` / `.gdshader` under `scripts/`, `tests/`, `addons/`, `tools/`, or `assets/` must run `Godot --headless --path . --import` and commit its sibling `.uid`.
4. **Copy, Typography, Data & Docs SSOT**: set player-facing text via `UI.set_copy()`, `UI.Typography`, `Glossary`, `CopyFormat`, and `data/copy/*.json` (2-space LF JSON checked by `tools/format_data_json.py --check`). Sync code-driven doc blocks with `python3 tools/sync_docs_generated.py`, validate `python3 tools/check_docs_health.py --check-generated` and `python3 tools/check_glossary.py --docs`, and rebuild font subsets via `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime` if `test_font_coverage` reports missing glyphs.
5. **Isolated QA & Receipt Before Delivery**: always verify with isolated saves via `python3 tools/run_qa.py` (or `--changed` during inner-loop iteration, `--full` before merge) and attach the generated `receipt.md` summary for the current `HEAD`. Never touch real player saves.
<!-- GENERATED:END:agent_guardrails_claude -->

## One-Time Local Hook Setup
```bash
python3 tools/install_hooks.py
```
