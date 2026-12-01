#!/usr/bin/env python3
"""Cross-table content pipeline validator for NPC copy, markup tokens, and expedition stages."""
from __future__ import annotations

import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]

BOND_LEAK_RE = re.compile(r"(?:情谊|好感)(?:值|度)?\s*[+＋\-－]\s*\d+|(?:情谊值|好感度|好感值)\s*[:：]?\s*\d+")
VALID_TOKEN_PREFIXES = ("term:", "icon:", "level:")


def _iter_strings(obj, path: str = ""):
    if isinstance(obj, str):
        yield path, obj
    elif isinstance(obj, dict):
        for k, v in obj.items():
            sub = f"{path}.{k}" if path else str(k)
            yield from _iter_strings(v, sub)
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            yield from _iter_strings(v, f"{path}[{i}]")


def check_markup_tokens(text: str) -> list[str]:
    """Return list of syntax errors for [[...]] tokens in a copy string."""
    errs: list[str] = []
    pos = 0
    while True:
        start = text.find("[[", pos)
        close = text.find("]]", pos)
        if start == -1 and close == -1:
            break
        if close != -1 and (start == -1 or close < start):
            errs.append(f"unmatched ']]' at offset {close}")
            pos = close + 2
            continue
        end = text.find("]]", start + 2)
        if end == -1:
            errs.append(f"unclosed '[[' at offset {start}")
            break
        nested = text.find("[[", start + 2, end)
        if nested != -1:
            errs.append(f"nested '[[' before ']]' at offset {nested}")
        inner = text[start + 2 : end]
        if not inner.startswith(VALID_TOKEN_PREFIXES):
            errs.append(f"unknown token prefix '[[{inner}]]'")
        pos = end + 2
    return errs


def validate_repo(root: Path = ROOT) -> tuple[list[str], dict[str, int]]:
    errors: list[str] = []
    data = root / "data"

    # Load primary registries
    camp_npcs = json.loads((data / "camp_npcs.json").read_text(encoding="utf-8"))
    npc_ids = {row["id"] for row in camp_npcs.get("neighbors", []) if isinstance(row, dict) and "id" in row}
    occasions_raw = json.loads((data / "occasions.json").read_text(encoding="utf-8"))
    occasion_ids = {row["id"] for row in occasions_raw if isinstance(row, dict) and "id" in row}
    bag_shop = json.loads((data / "bag_shop.json").read_text(encoding="utf-8"))
    items_raw = bag_shop.get("items", {})
    if isinstance(items_raw, dict):
        item_ids = set(items_raw.keys())
    else:
        item_ids = {row["id"] for row in items_raw if isinstance(row, dict) and "id" in row}

    # 1. Validate NPC 4.0-6.0 story/copy tables (camp_npc_stories.json + copy/npc_trinkets.json)
    stories_path = data / "camp_npc_stories.json"
    trinkets_path = data / "copy" / "npc_trinkets.json"

    stories = json.loads(stories_path.read_text(encoding="utf-8"))
    date_keys = set(stories.get("romance_dates", {}).keys())
    vow_keys = set(stories.get("wedding_vows", {}).keys())
    whisper_keys = set(stories.get("spouse_whispers_by_id", {}).keys())
    bday_keys = set(stories.get("birthdays", {}).keys())
    if not date_keys:
        errors.append("camp_npc_stories.json: romance_dates is empty")
    for label, keyset in (
        ("birthdays", bday_keys),
        ("romance_dates", date_keys),
        ("wedding_vows", vow_keys),
        ("spouse_whispers_by_id", whisper_keys),
    ):
        unknown = sorted(keyset - npc_ids)
        if unknown:
            errors.append(f"camp_npc_stories.json:{label} references unknown npc_id(s): {unknown}")
    missing_bdays = sorted(npc_ids - bday_keys)
    if missing_bdays:
        errors.append(f"camp_npc_stories.json:birthdays missing neighbor(s): {missing_bdays}")
    if date_keys != vow_keys or date_keys != whisper_keys:
        errors.append(
            f"camp_npc_stories.json: romanceable NPC sets disagree "
            f"(dates={len(date_keys)}, vows={len(vow_keys)}, whispers={len(whisper_keys)})"
        )

    fest_map = stories.get("festival_specs", {})
    unknown_fests = sorted(set(fest_map.keys()) - occasion_ids)
    if unknown_fests:
        errors.append(f"camp_npc_stories.json:festival_specs references unknown occasion_id(s): {unknown_fests}")
    for fid, fspec in fest_map.items():
        if not isinstance(fspec, dict):
            errors.append(f"camp_npc_stories.json:festival_specs.{fid} must be an object")
            continue
        item_id = fspec.get("item_id", "")
        if item_id and item_id not in item_ids:
            errors.append(f"camp_npc_stories.json:festival_specs.{fid}.item_id '{item_id}' not found in data/bag_shop.json")
    stroll_keys = set(stories.get("stroll_specs", {}).keys())
    unknown_strolls = sorted(stroll_keys - npc_ids)
    missing_strolls = sorted(npc_ids - stroll_keys)
    if unknown_strolls:
        errors.append(f"camp_npc_stories.json:stroll_specs references unknown npc_id(s): {unknown_strolls}")
    if missing_strolls:
        errors.append(f"camp_npc_stories.json:stroll_specs missing neighbor(s): {missing_strolls}")

    trinkets = json.loads(trinkets_path.read_text(encoding="utf-8"))
    fav_keys = set(trinkets.get("favorite_reactions", {}).keys()) - {"default"}
    unknown_favs = sorted(fav_keys - npc_ids)
    if unknown_favs:
        errors.append(f"npc_trinkets.json:favorite_reactions references unknown npc_id(s): {unknown_favs}")

    # Zero bond-number leaks in NPC story/trinket copy tables
    for p, obj in ((stories_path, stories), (trinkets_path, trinkets)):
        rel = p.relative_to(root).as_posix()
        for key_path, text in _iter_strings(obj):
            if BOND_LEAK_RE.search(text):
                errors.append(f"{rel}:{key_path} exposes raw bond value/delta: {text!r}")

    # 2. Validate markup token balance across ALL data/copy/**/*.json
    copy_files = sorted((data / "copy").rglob("*.json"))
    copy_string_count = 0
    for cf in copy_files:
        rel = cf.relative_to(root).as_posix()
        payload = json.loads(cf.read_text(encoding="utf-8"))
        for key_path, text in _iter_strings(payload):
            copy_string_count += 1
            for terr in check_markup_tokens(text):
                errors.append(f"{rel}:{key_path}: {terr}")

    # 3. Validate expedition stages cross-references against layouts.json & waves.json
    layouts = json.loads((data / "expedition" / "layouts.json").read_text(encoding="utf-8"))
    board_ids = set(layouts.get("maps", {}).keys())
    waves_lib = json.loads((data / "expedition" / "waves.json").read_text(encoding="utf-8"))
    wave_ids = set(waves_lib.keys())
    stage_files = sorted((data / "expedition" / "stages").glob("stage_*.json"))
    seen_stage_ids: set[str] = set()
    for sf in stage_files:
        rel = sf.relative_to(root).as_posix()
        st = json.loads(sf.read_text(encoding="utf-8"))
        sid = str(st.get("id", ""))
        if not sid:
            errors.append(f"{rel}: missing stage id")
        elif sid in seen_stage_ids:
            errors.append(f"{rel}: duplicate stage id '{sid}'")
        seen_stage_ids.add(sid)
        board = st.get("board")
        if isinstance(board, str) and board not in board_ids:
            errors.append(f"{rel}: unknown board '{board}' (not in data/expedition/layouts.json)")
        waves = st.get("waves")
        if isinstance(waves, str) and waves not in wave_ids:
            errors.append(f"{rel}: unknown waves '{waves}' (not in data/expedition/waves.json)")

    stats = {
        "npcs": len(npc_ids),
        "occasions": len(occasion_ids),
        "copy_files": len(copy_files),
        "copy_strings": copy_string_count,
        "stages": len(stage_files),
    }
    return errors, stats


def main() -> int:
    errors, stats = validate_repo(ROOT)
    if errors:
        print("CONTENT PIPELINE FAILED:", file=sys.stderr)
        for err in errors[:30]:
            print(f"  - {err}", file=sys.stderr)
        if len(errors) > 30:
            print(f"  ... and {len(errors) - 30} more errors", file=sys.stderr)
        return 1
    print(
        f"CONTENT PIPELINE OK: {stats['npcs']} NPCs, {stats['occasions']} occasions, "
        f"{stats['copy_files']} copy tables ({stats['copy_strings']} strings), "
        f"{stats['stages']} stages verified."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
