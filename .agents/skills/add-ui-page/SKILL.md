---
name: add-ui-page
description: Build or modify a management UI page, modal, or shared widget in Duelist-Idle-Expedition while obeying the 1120x700 canvas, 6-layer DAG, PageRegistry/InputRouter, UI/Typography/UIIcons/TweenSlots SSOT, and zero hardcoded CJK red lines.
---

# Build or Modify a Management UI Page / Widget

Follow this checklist whenever creating or modifying scripts under `scripts/views/` or scenes under `scenes/ui/`.

## 1. Resolve Context & Existing Primitives
```bash
python3 tools/doc_context.py scripts/views/
```
Review `docs/api/ui-primitives.md` and `scripts/views/AGENTS.md` before writing UI code.

## 2. Hard Architecture & Visual Red Lines
1. **Strict 6-Layer DAG**: never `preload("res://scripts/models/...")` or `scripts/controllers/` from `scripts/views/`; read snapshots passed to `present_snapshot(snapshot, context)` or query read-only facades (`GameCatalogView`, `CampNpcCatalogView`).
2. **Fixed 1120 × 700 Canvas**: never add narrow-screen reflow branches or a global top bar.
3. **SSOT UI Primitives (Zero Raw Boilerplate)**:
   - Text: `UI.set_copy()` (never raw `label.text = ...` outside whitelisted editable inputs); custom drawing via `UI.Typography.draw_text()` / `text_width()`.
   - Zero hardcoded Chinese strings in `scripts/views/` (`views_hardcoded_cjk_max = 0`) — put copy in `data/copy/*.json`.
   - Fonts & Icons: never `preload("res://assets/fonts/...")` or `preload("res://assets/icons/...")` — use `UI.Typography.*` and `UIIcons` / `UI.icon()` / `ItemIcons`.
   - Boxes & Tweens: never `StyleBoxFlat.new()` (use `UI.make_box()` / `UI.flat_box()`, `.duplicate()` before mutating) and never bare `create_tween()` (use `TweenSlots.restart_tween()` / `UIMotion`).
   - Theme: prefer `assets/ui/game_theme.tres` Type Variations over `add_theme_*_override()`.
4. **Lifecycle, Dormancy & Size Caps**:
   - Register pages with `PageRegistry` (`snapshot_domains()`, `present_snapshot()`, `reset_session()`, `finish_session_reset()`) and shortcuts/`Esc` with `InputRouter`.
   - Guard `_process()` with `MotionGuard` so hidden views or Reduced Motion truly sleep.
   - Register any `static func clear_cache()` via `CacheRegistry.register(clear_cache)` in `_static_init()`.
   - Keep new view scripts ≤ 1,200 lines, zero 4-level `$A/B/C/D+` paths, 100% typed params/returns, and `snake_case` filenames / `PascalCase` `class_name`.
5. **Tooltips Whitelist**: tooltips are disabled by default outside `docs/UI/design-principles.md#tooltip-悬停提示`.

## 3. Import UID & Verify
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
python3 tools/check_engineering_standards.py --staged
python3 tools/run_qa.py --changed
```
