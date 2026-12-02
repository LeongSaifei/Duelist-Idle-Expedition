---
name: add-content-entity
description: Add or update characters, monsters, camp neighbors, items, forge recipes, occasions, achievements, or expedition stages in Duelist-Idle-Expedition while preserving SSOT JSON, glossary, codex, font coverage, and content-pipeline invariants.
---

# Add or Update a Content Entity

Follow this checklist whenever adding or editing game content data under `data/`.

## 1. Confirm Single Source of Truth (SSOT)
- **Terms & retired words**: `data/terms.json` (never invent duplicate name tables; reference cross-entity names via `[[term:CATEGORY/ID]]`).
- **Characters / Monsters**: `data/characters.json` (animation frames under `assets/characters/{Humans,Monsters}/<name>/`).
- **Camp Neighbors & Keepsakes**: `data/camp_npcs.json` (keepsakes linked via `npc_id`; never expose raw bond numbers/thresholds/deltas in copy).
- **Items / Shop / Effects**: `data/bag_shop.json` + `data/item_effects.json`.
- **Forge Workshop**: `data/forge_workshop.json`.
- **Occasions / Festivals**: `data/occasions.json` (use `name` field; reference via `OCCASIONS/ID`).
- **Expedition Stages**: `data/expedition/stages/stage_*.json` (shared waves affect all referencing stages—duplicate a wave if tuning one stage only).
- **Player Copy**: `data/copy/*.json` (Chinese double quotes `“”`, levels via `[[level:N]]`, costs via `[[icon:ID]]`, no `·` middle dot—use `CopyFormat.meta()`).

## 2. Preserve ID Contracts & Formatting
- **IDs are contracts**: keep published entity IDs unchanged when renaming display names; if an ID must change, update all references + save migration + `tests/fixtures/saves/`.
- Format all edited JSON cleanly (2-space UTF-8 LF, zero duplicate keys):
  ```bash
  python3 tools/format_data_json.py --write
  ```

## 3. Sync Glossary, Docs & Fonts, Then Verify
```bash
python3 tools/check_glossary.py --write-docs
python3 tools/sync_docs_generated.py
python3 tools/check_content_pipeline.py
python3 tools/check_glossary.py --docs
python3 tools/run_qa.py --changed
```
- If `test_font_coverage` reports newly introduced rare Chinese characters missing from runtime font subsets, rebuild cleanly with:
  ```bash
  python3 tools/fonts/subset_runtime_fonts.py --apply-runtime
  ```
