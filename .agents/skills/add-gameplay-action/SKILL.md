---
name: add-gameplay-action
description: Add or modify a player management action in Duelist-Idle-Expedition via ActionRegistry domain handlers, typed rejection codes, API doc sync, and regression tests.
---

# Add or Modify a Gameplay Action

Follow this checklist whenever adding or modifying a player-triggered management action.

## 1. Locate Domain & Existing Context (1 Step)
```bash
python3 tools/doc_context.py scripts/models/actions/
```
Check existing action IDs in `docs/api/actions.md` (6 domains: `archive`, `bag_shop`, `camp`, `forge`, `npc`, `roster`).

## 2. Implement in Domain Handler (Never in `game_model.gd`)
1. Open the matching `scripts/models/actions/<domain>_actions.gd` (never add a giant `match action:` to `scripts/models/game_model.gd`).
2. Add the stable action ID string to `const ACTIONS: Array[String]` and implement both **availability** (pure read-only preview/quote) and **execute** (re-validates state, mutates inside a change batch, emits domain feedback).
3. Rejection results must return structured `{ok: false, code: "<stable_code>", args: [...]}` backed by `data/copy/*.json` via `CopyCatalog` (keep legacy `reason` only as generated fallback).
4. Keep 100% static parameter and return type annotations (`scripts_untyped_params_max = 0`), zero unused variables, and zero reverse references into `scripts/views/` or `scripts/controllers/`.
5. If adding a brand-new `*_actions.gd` file, run `Godot --headless --path . --import` to commit its `.gd.uid` and register it in `GameModel` initialization.

## 3. Sync API Docs & Verify
1. Refresh `docs/api/actions.md` and `docs/INTERFACES.md`:
   ```bash
   python3 tools/sync_docs_generated.py
   ```
2. Add or extend assertions in the corresponding `tests/gameplay/test_*.gd` or `tests/test_runner.gd` covering both valid execution and rejected edge cases.
3. Run fast incremental QA:
   ```bash
   python3 tools/run_qa.py --changed
   ```
