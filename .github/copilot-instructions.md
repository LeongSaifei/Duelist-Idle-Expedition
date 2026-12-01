# GitHub Copilot Instructions — Duelist-Idle-Expedition

Follow [AGENTS.md](../AGENTS.md) as the single source of truth for this repository.

## Mandatory Engineering Guardrails
1. **No Autoloads** in `project.godot`; use `AppServices.of(self)` and `push_test_scope()` / `pop_test_scope()` in tests.
2. **Never relax ratchets or gate scripts**: `tools/standards_ratchet.json` is strictly monotonic (downward only) and enforced by `tools/check_ratchet_monotonic.py`.
3. **New GDScript files** under `scripts/` require paired `.gd.uid` files (`Godot --headless --path . --import`).
4. **UI & Copy**: use `UI.set_copy()`, `UI.Typography`, `UI.make_box()`, `TweenSlots.restart_tween()`, `AudioService.resolve_bus()`, and `GameCatalogView` for read-only metadata.
5. **Acceptance**: run `python3 tools/run_qa.py` (isolated saves) before opening a PR or reporting completion, and attach the generated `receipt.md` summary.
