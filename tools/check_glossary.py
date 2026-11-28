#!/usr/bin/env python3
"""Static anti-drift linter for game terminology and copy contracts.

Reads RETIRED_TERMS and JOBS directly from scripts/contracts/glossary.gd (single source of truth),
then scans runtime string literals in scripts/, UI texts in scenes/, and data/ catalogs for
retired or drifting terminology. Optionally checks active docs/ with --docs.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GLOSSARY_GD = ROOT / "scripts/contracts/glossary.gd"
NAMES_GD = ROOT / "scripts/models/character_names.gd"

# Legitimate non-conflicting compound words that happen to contain a retired substring.
ALLOWED_COMPOUNDS = {
    "统领": ("队列统领", "阵线统领", "恶魔统领"),
    "守望": ("古树守望者", "守望相助"),
    "一队": ("另一队", "哪一队", "这一队", "那一队", "每一队"),
}

# Files/directories intentionally excluded from runtime literal scanning.
SKIP_SCRIPT_FILES = {
    "scripts/contracts/glossary.gd",
    "scripts/contracts/copy_format.gd",
}
SKIP_DIRS = {"legacy", "battle_lab", "pve", "dev", "archive", ".git", ".godot", ".local", ".tools"}

# Historical docs excluded from --docs check.
HISTORICAL_DOCS = {
    "docs/GLOSSARY.md",
    "docs/gameplay/GROWTH_SYSTEM.md",
    "docs/gameplay/parallel-teams.md",
}

STRING_LITERAL_RE = re.compile(r'"((?:[^"\\]|\\.)*)"')
TSCN_TEXT_RE = re.compile(r'^\s*(?:text|tooltip_text|placeholder_text|title)\s*=\s*"((?:[^"\\]|\\.)*)"')


def parse_gd_dict(text: str, const_name: str) -> dict[str, str]:
    m = re.search(rf"const\s+{const_name}\s*:?=\s*\{{(.*?)\n\}}", text, re.S)
    if not m:
        raise RuntimeError(f"Could not find `const {const_name}` in {GLOSSARY_GD}")
    return dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', m.group(1)))


def strip_allowed(text: str, term: str) -> str:
    cleaned = text
    for ok in ALLOWED_COMPOUNDS.get(term, ()):
        cleaned = cleaned.replace(ok, "")
    return cleaned


def check_character_names_sync(jobs: dict[str, str]) -> list[str]:
    errors: list[str] = []
    if not NAMES_GD.exists():
        return [f"Missing {NAMES_GD.relative_to(ROOT)}"]
    names_text = NAMES_GD.read_text(encoding="utf-8")
    expected_visuals = {
        "knight": "Humans/Knight/Bulwark",
        "ranger": "Humans/Ranger/Marksman",
        "cleric": "Humans/Knight/Paladin",
        "mage": "Humans/Warlock/Sorcerer",
        "rogue": "Humans/Assassin/Assassin",
        "warden": "Humans/Knight/Commander",
    }
    for jid, vid in expected_visuals.items():
        canonical = jobs.get(jid, "")
        m = re.search(rf'"{re.escape(vid)}"\s*:\s*"([^"]+)"', names_text)
        actual = m.group(1) if m else "<missing>"
        if actual != canonical:
            errors.append(
                f"character_names.gd mismatch for {jid} ({vid}): expected '{canonical}' from Glossary, got '{actual}'"
            )
    return errors


def scan_scripts(retired: dict[str, str]) -> list[str]:
    violations: list[str] = []
    for path in sorted((ROOT / "scripts").rglob("*.gd")):
        rel = path.relative_to(ROOT).as_posix()
        if rel in SKIP_SCRIPT_FILES or any(part in SKIP_DIRS for part in path.parts):
            continue
        for lineno, raw_line in enumerate(path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            stripped = raw_line.lstrip()
            if stripped.startswith("#"):
                continue
            # Only scan string literals on code lines (ignore trailing comments).
            code_part = raw_line.split("#", 1)[0]
            for m in STRING_LITERAL_RE.finditer(code_part):
                lit = m.group(1)
                for bad, good in retired.items():
                    if bad in strip_allowed(lit, bad):
                        violations.append(f"{rel}:{lineno}: retired term '{bad}' -> '{good}' in \"{lit[:80]}\"")
    return violations


def scan_scenes(retired: dict[str, str]) -> list[str]:
    violations: list[str] = []
    for path in sorted((ROOT / "scenes").rglob("*.tscn")):
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        rel = path.relative_to(ROOT).as_posix()
        for lineno, line in enumerate(path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            m = TSCN_TEXT_RE.match(line)
            if not m:
                continue
            lit = m.group(1)
            for bad, good in retired.items():
                if bad in strip_allowed(lit, bad):
                    violations.append(f"{rel}:{lineno}: retired term '{bad}' -> '{good}' in \"{lit[:80]}\"")
    return violations


def scan_data(retired: dict[str, str]) -> list[str]:
    violations: list[str] = []
    for name in ("character_almanac.json", "character_codex.json", "camp_npcs.json", "bag_shop.json", "game_balance.json", "forge_workshop.json", "expedition/campaign.json"):
        path = ROOT / "data" / name
        if not path.exists():
            continue
        rel = path.relative_to(ROOT).as_posix()
        for lineno, line in enumerate(path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            for bad, good in retired.items():
                if bad in strip_allowed(line, bad):
                    violations.append(f"{rel}:{lineno}: retired term '{bad}' -> '{good}' in {line.strip()[:80]}")
    return violations


def scan_docs(retired: dict[str, str]) -> list[str]:
    violations: list[str] = []
    doc_paths = [ROOT / "README.md", ROOT / "AGENTS.md", ROOT / "scenes/README.md"]
    for p in sorted((ROOT / "docs").rglob("*.md")):
        rel = p.relative_to(ROOT).as_posix()
        if rel in HISTORICAL_DOCS or rel.startswith("docs/releases/") or "concepts" in p.parts:
            continue
        doc_paths.append(p)
    for path in doc_paths:
        if not path.exists():
            continue
        rel = path.relative_to(ROOT).as_posix()
        in_code = False
        for lineno, line in enumerate(path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            if line.strip().startswith("```"):
                in_code = not in_code
                continue
            if in_code:
                continue
            for bad, good in retired.items():
                if bad in strip_allowed(line, bad):
                    violations.append(f"{rel}:{lineno}: retired term '{bad}' -> '{good}'")
    return violations


def check_catalog_invariants(glossary_text: str) -> list[str]:
    errors: list[str] = []
    resources = set(parse_gd_dict(glossary_text, "RESOURCES").values())
    items = parse_gd_dict(glossary_text, "ITEMS")
    keepsakes = parse_gd_dict(glossary_text, "KEEPSAKES")
    npc_names = parse_gd_dict(glossary_text, "NPC_NAMES")
    npc_titles = parse_gd_dict(glossary_text, "NPC_TITLES")

    if len(items) != 28:
        errors.append(f"Glossary.ITEMS expected 28 entries, got {len(items)}")
    seen_items: set[str] = set()
    for iid, nm in items.items():
        if len(nm) != 4 or nm in seen_items:
            errors.append(f"Glossary.ITEMS invalid/duplicate 4-char name: {iid} -> '{nm}'")
        seen_items.add(nm)

    if len(keepsakes) != 36:
        errors.append(f"Glossary.KEEPSAKES expected 36 entries, got {len(keepsakes)}")
    seen_ks: set[str] = set()
    for kid, nm in keepsakes.items():
        if len(nm) != 4 or nm in seen_ks:
            errors.append(f"Glossary.KEEPSAKES invalid/duplicate 4-char name: {kid} -> '{nm}'")
        seen_ks.add(nm)
        for rv in resources:
            if rv in nm:
                errors.append(f"Glossary.KEEPSAKES '{nm}' collides with resource '{rv}'")

    if len(npc_names) != 36 or len(npc_titles) != 36:
        errors.append(f"Glossary NPC tables expected 36 entries, got names={len(npc_names)} titles={len(npc_titles)}")
    seen_npcs: set[str] = set()
    for nid, nm in npc_names.items():
        if not nm or nm in seen_npcs:
            errors.append(f"Glossary.NPC_NAMES duplicate/empty: {nid} -> '{nm}'")
        seen_npcs.add(nm)
        if nm in resources:
            errors.append(f"Glossary.NPC_NAMES '{nm}' collides with resource name")
        title = npc_titles.get(nid, "")
        if len(title) != 4:
            errors.append(f"Glossary.NPC_TITLES must be 4 chars: {nid} -> '{title}'")

    # Verify core models bind to Glossary rather than duplicating hardcoded item/NPC names.
    bindings = [
        ("scripts/models/codex_item_catalog.gd", "Glossary.", 45),
        ("scripts/models/codex_item_catalog.gd", "CopyCatalog.", 45),
    ]
    for rel, needle, expected_min in bindings:
        p = ROOT / rel
        cnt = p.read_text(encoding="utf-8").count(needle)
        if cnt < expected_min:
            errors.append(f"{rel}: expected >= {expected_min} '{needle}' bindings, got {cnt}")
    # These catalogs resolve their display strings by ID at startup.
    for filename, tables, expected, reserved in [
        ("bag_shop.json", ("items",), items, {"name", "desc"}),
        ("camp_npcs.json", ("base", "extra"), npc_names, {"name", "title"}),
        ("camp_npcs.json", ("keepsakes",), parse_gd_dict(glossary_text, "KEEPSAKES"), {"name"}),
        ("forge_workshop.json", ("inscriptions",), parse_gd_dict(glossary_text, "INSCRIPTIONS"), {"name", "desc"}),
        ("forge_workshop.json", ("doctrines",), parse_gd_dict(glossary_text, "DOCTRINES"), {"name", "desc"}),
        ("forge_workshop.json", ("oils",), parse_gd_dict(glossary_text, "OILS"), {"name", "desc"}),
    ]:
        try:
            catalog = json.loads((ROOT / "data" / filename).read_text(encoding="utf-8"))
            rows = [row for table in tables for row in catalog[table]]
            ids = [row["id"] for row in rows]
            if len(ids) != len(expected) or set(ids) != set(expected):
                errors.append(f"data/{filename}: IDs must match the Glossary exactly")
            if any(reserved.intersection(row) for row in rows):
                errors.append(f"data/{filename}: display strings must resolve from the canonical catalogs")
        except (OSError, ValueError, KeyError, TypeError) as error:
            errors.append(f"data/{filename}: {error}")
    cc_path = ROOT / "scripts/contracts/copy_catalog.gd"
    if not cc_path.exists():
        errors.append("Missing scripts/contracts/copy_catalog.gd")
    else:
        retired = parse_gd_dict(glossary_text, "RETIRED_TERMS")
        for lineno, raw_line in enumerate(cc_path.read_text(encoding="utf-8").splitlines(), 1):
            if raw_line.lstrip().startswith("#"):
                continue
            code_part = raw_line.split("#", 1)[0]
            for m in STRING_LITERAL_RE.finditer(code_part):
                lit = m.group(1)
                for bad, good in retired.items():
                    if bad in strip_allowed(lit, bad):
                        errors.append(f"scripts/contracts/copy_catalog.gd:{lineno}: retired term '{bad}' -> '{good}'")
    return errors


CJK_RE = re.compile(r"[\u4e00-\u9fff]")
BBCODE_RE = re.compile(r"\[/?[a-zA-Z0-9_=#:.\s-]+\]")
ASCII_MINUS_RE = re.compile(r"(?:^|[\s\u4e00-\u9fff（(])-(?:\d|%[dsf.])")
ASCII_X_RE = re.compile(r"(?:^|[\s\u4e00-\u9fff])x(?:\d|%d)", re.I)
NON_CANON_LV_RE = re.compile(r"\b(?:LV\.\d+|Lv\s+\d+|lv\.?\d+)\b")


def scan_copy_format_symbols() -> list[str]:
    violations: list[str] = []
    skip_fmt = SKIP_SCRIPT_FILES | {"scripts/battle_art/board_art_config.gd"}
    for base, glob_pat in ((ROOT / "scripts", "*.gd"), (ROOT / "scenes", "*.tscn")):
        for path in sorted(base.rglob(glob_pat)):
            rel = path.relative_to(ROOT).as_posix()
            if rel in skip_fmt or any(part in SKIP_DIRS or part == "battle_core" for part in path.parts):
                continue
            for lineno, raw_line in enumerate(path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
                if path.suffix == ".gd":
                    if raw_line.lstrip().startswith("#"):
                        continue
                    code_part = raw_line.split("#", 1)[0]
                    matches = [m.group(1) for m in STRING_LITERAL_RE.finditer(code_part)]
                else:
                    m = TSCN_TEXT_RE.match(raw_line)
                    matches = [m.group(1)] if m else []
                for lit in matches:
                    if not CJK_RE.search(lit):
                        continue
                    clean = BBCODE_RE.sub("", lit)
                    if ASCII_MINUS_RE.search(clean) and not re.search(r"\d-\d", clean):
                        violations.append(f"{rel}:{lineno}: use Unicode minus '−' instead of '-' in \"{lit[:70]}\"")
                    if ASCII_X_RE.search(clean) and not re.search(r"\d+[xX]\d+", clean):
                        violations.append(f"{rel}:{lineno}: use '×' instead of 'x' in \"{lit[:70]}\"")
                    if "->" in clean:
                        violations.append(f"{rel}:{lineno}: use '→' instead of '->' in \"{lit[:70]}\"")
                    if NON_CANON_LV_RE.search(clean):
                        violations.append(f"{rel}:{lineno}: use canonical 'Lv.N' in \"{lit[:70]}\"")
    return violations


def main() -> int:
    parser = argparse.ArgumentParser(description="Check codebase and docs against Glossary retired terms.")
    parser.add_argument("--docs", action="store_true", help="Also scan active Markdown documentation.")
    args = parser.parse_args()

    glossary_text = GLOSSARY_GD.read_text(encoding="utf-8")
    retired = parse_gd_dict(glossary_text, "RETIRED_TERMS")
    jobs = parse_gd_dict(glossary_text, "JOBS")

    errors: list[str] = []
    errors.extend(check_character_names_sync(jobs))
    errors.extend(check_catalog_invariants(glossary_text))
    errors.extend(scan_copy_format_symbols())
    errors.extend(scan_scripts(retired))
    errors.extend(scan_scenes(retired))
    errors.extend(scan_data(retired))
    if args.docs:
        errors.extend(scan_docs(retired))

    if errors:
        print(f"GLOSSARY CHECK FAILED ({len(errors)} issue(s)):")
        for err in errors[:120]:
            print("  " + err)
        if len(errors) > 120:
            print(f"  ... ({len(errors) - 120} more)")
        return 1

    scope = "scripts, scenes, data, docs" if args.docs else "scripts, scenes, data"
    print(f"GLOSSARY OK: {len(retired)} retired-term rules, CopyFormat symbols, CopyCatalog, 28 items, 36 keepsakes, 36 NPCs & 6 jobs verified across {scope}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
