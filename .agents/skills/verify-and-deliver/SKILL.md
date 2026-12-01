---
name: verify-and-deliver
description: Standardized pre-commit, QA verification, and delivery-receipt protocol for any AI agent or developer finishing a task in Duelist-Idle-Expedition.
---

# Verify and Deliver Protocol

Run this checklist **before** claiming a task is complete, opening a PR, or merging into an integration branch.

## 1. Sync & Hygiene Pre-Check
1. Inspect workspace and branch state:
   ```bash
   git status --short --branch
   git diff --check
   ```
2. Ensure local git hooks are active (shared across all worktrees):
   ```bash
   python3 tools/install_hooks.py
   ```
3. If you added or moved any `.gd`, `.tscn`, `.tres`, or asset file, run headless Godot import so `.gd.uid` / `.import` files and global script class caches stay fresh:
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
   ```

## 2. Static & Monotonic Ratchet Gates
Run the fast static verification suite:
```bash
python3 tools/run_qa.py --static
python3 tools/check_ratchet_monotonic.py
python3 tools/check_docs_health.py --changed
```
- **If `docs_health` flags stale generated blocks**: run `python3 tools/sync_docs_generated.py` and review the diff.
- **If `check_docs_health.py --changed` lists impacted docs**: review and update those 1–2 docs when behavior/contracts changed.
- **If a ratchet check fails**: fix your regression! **Never** raise baselines in `tools/standards_ratchet.json`.
- **If you reduced debt**: tighten the baseline cleanly via `python3 tools/check_engineering_standards.py --update-ratchet`.
- **If you added new Chinese copy** and `test_font_coverage` flags missing glyphs: run `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime`.

## 3. Runtime & Regression Verification
- Inner-loop fast incremental check (all static + only impacted runtime gates via `tests/test_map.json`):
  ```bash
  python3 tools/run_qa.py --changed
  ```
- Daily full default suite:
  ```bash
  python3 tools/run_qa.py
  ```
- Before merging into `codex/*` or `main`, or after touching core gameplay/UI/saves:
  ```bash
  python3 tools/run_qa.py --full
  ```
  (and use `python3 tools/worktree_sync.py --audit-merge <target>` before merging across worktrees).

## 4. Receipt 2.0 Machine-Signed Delivery Receipt
Every `tools/run_qa.py` run writes a structured `receipt.md` and `summary.json` (with `Profile` and `Integrity SHA-256`) under `.local/artifacts/qa/run-*/`.
Verify any receipt before delivery:
```bash
python3 tools/run_qa.py --verify-receipt .local/artifacts/qa/run-<id> --min-profile default
```
In your final delivery message or PR description:
1. Report the exact commit SHA (`git rev-parse --short HEAD`), branch name, and receipt `Profile` / `Integrity SHA-256`.
2. Quote the actual passed gates from `receipt.md` (never cite stale logs from earlier commits).
3. Explicitly list any remaining risks, skipped manual checks, or follow-up items.
