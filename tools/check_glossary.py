#!/usr/bin/env python3
"""Static anti-drift linter for game terminology and copy contracts.

Reads public terms and retired names from data/terms.json and entity names from their owning records,
then scans runtime string literals in scripts/, UI texts in scenes/, and data/ catalogs for
retired or drifting terminology. Optionally checks active docs/ with --docs.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

import glossary_markdown
from copy_terms import ACHIEVEMENT_NAME_LIMIT, LEVEL_REFERENCE, PUBLIC_TERMS, is_achievement_name, read_terms

ROOT = Path(__file__).resolve().parent.parent

# Legitimate non-conflicting compound words that happen to contain a retired substring.
ALLOWED_COMPOUNDS = {
    "统领": ("队列统领", "阵线统领", "恶魔统领"),
    "守望": ("古树守望者", "守望相助"),
    "一队": ("另一队", "哪一队", "这一队", "那一队", "每一队"),
    "万屋": ("万屋女将",),
}
STANDALONE_PAGE_LABELS = {"功绩", "演武"}

# Files/directories intentionally excluded from runtime literal scanning.
SKIP_SCRIPT_FILES = {
    "scripts/contracts/glossary.gd",
    "scripts/contracts/copy_format.gd",
}
SKIP_DIRS = {"legacy", "battle_lab", "pve", "dev", "archive", ".git", ".godot", ".local", ".tools"}

STRING_LITERAL_RE = re.compile(r'"((?:[^"\\]|\\.)*)"')
TSCN_TEXT_RE = re.compile(r'^\s*(?:text|tooltip_text|placeholder_text|title)\s*=\s*"((?:[^"\\]|\\.)*)"')


def strip_allowed(text: str, term: str) -> str:
    cleaned = text
    for ok in ALLOWED_COMPOUNDS.get(term, ()):
        cleaned = cleaned.replace(ok, "")
    if term in STANDALONE_PAGE_LABELS:
        # Detect standalone labels and common references to page controls.
        label = re.escape(term)
        context = rf"(?<![\u3400-\u9fff]){label}(?![\u3400-\u9fff])|{label}(?=页面|入口|按钮|牌匾|窗口|界面)"
        if not re.search(context, cleaned):
            return ""
    return cleaned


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
    data_root = ROOT / "data"
    names = ("characters.json", "camp_npcs.json", "camp_npc_stories.json", "occasions.json", "bag_shop.json", "game_balance.json", "forge_workshop.json", "expedition/campaign.json")
    from copy_terms import DESCRIPTION_FIELDS, resolve, supports_copy

    terms = read_terms(ROOT)
    for path in [*(data_root / name for name in names), *sorted((data_root / "copy").rglob("*.json"))]:
        if not path.exists():
            continue
        rel = path.relative_to(ROOT).as_posix()
        source = path.read_text(encoding="utf-8", errors="ignore")
        if rel == "data/game_balance.json":
            for row in json.loads(source)["achievements"]:
                if not is_achievement_name(row["name"]):
                    violations.append(f"{rel}:{row['id']}: 功绩名称须为 1–{ACHIEVEMENT_NAME_LIMIT} 个字符的单行文字")
        if rel == "data/occasions.json":
            for row in json.loads(source):
                if "short" in row:
                    violations.append(f"{rel}:{row['id']}: 节庆名称统一使用 name，请删除 short")
        if "[[term:" in source or "[[icon:" in source:
            def check_references(value, parts=()):
                if isinstance(value, dict):
                    for key, child in value.items():
                        check_references(child, (*parts, key))
                elif isinstance(value, list):
                    for index, child in enumerate(value):
                        check_references(child, (*parts, index))
                elif isinstance(value, str) and ("[[term:" in value or "[[icon:" in value):
                    if not supports_copy(rel, parts):
                        violations.append(f"{rel}:{parts}: 字段不支持术语或图标引用")
            check_references(json.loads(source))
        for lineno, line in enumerate(source.splitlines(), 1):
            if "[[term:" in line or "[[icon:" in line:
                try:
                    if not path.is_relative_to(data_root / "copy") and rel not in DESCRIPTION_FIELDS and rel != "data/characters.json":
                        raise ValueError("此文件不支持术语或图标引用")
                    line = resolve(line, terms)
                except ValueError as exc:
                    violations.append(f"{rel}:{lineno}: {exc}")
            for bad, good in retired.items():
                if bad in strip_allowed(line, bad):
                    violations.append(f"{rel}:{lineno}: retired term '{bad}' -> '{good}' in {line.strip()[:80]}")
    return violations


def check_copy_bindings() -> list[str]:
    errors: list[str] = []
    catalogs = {}
    copy_dir = ROOT / "data/copy"
    for path in copy_dir.rglob("*.json"):
        try:
            catalogs[path.relative_to(copy_dir).with_suffix("").as_posix()] = json.loads(path.read_text())
        except ValueError as error:
            errors.append(f"{path.relative_to(ROOT)}: {error}")

    lookup = re.compile(r'GameText\.(\w+)\("([^"]+)"')
    for path in (ROOT / "scripts").rglob("*.gd"):
        for domain, key in lookup.findall(path.read_text()):
            if not isinstance(catalogs.get(domain, {}).get(key), str):
                errors.append(f"{path.relative_to(ROOT)}: missing string {domain}/{key}")

    for path in (ROOT / "scenes").rglob("*.tscn"):
        source = path.read_text()
        if '"@copy"' not in source:
            continue
        table = f"scenes/{path.stem}"
        markers = set()
        node = "."
        for line in source.splitlines():
            if line.startswith("[node "):
                name = re.search(r' name="([^"]+)"', line)[1]
                parent = re.search(r' parent="([^"]+)"', line)
                node = (Path(parent[1]) / name).as_posix() if parent else "."
            elif line.endswith(' = "@copy"'):
                markers.add((node, line.split(" = ", 1)[0]))
        entries = {(node, prop) for node, props in catalogs.get(table, {}).items() for prop in props}
        if markers != entries or f'res://data/copy/{table}.json' not in source:
            errors.append(f"{path.relative_to(ROOT)}: JSON scene bindings differ: {sorted(markers ^ entries)}")
    return errors


def scan_markdown(source, path, retired, terms):
    errors = []
    fence = None
    for line_no, line in enumerate(source.splitlines(), 1):
        marker = re.match(r"^\s*(\x60{3,}|~{3,})(.*)$", line)
        if marker and fence is None:
            fence = marker[1]
            continue
        if fence is not None:
            if marker and marker[1].startswith(fence) and not marker[2].strip():
                fence = None
            continue
        labels = list(glossary_markdown.TERM_LABEL.finditer(line))
        if line.count("<!-- term:") != len(labels):
            errors.append(f"{path}:{line_no}: 术语标记必须紧跟加粗或中文引号包围的名称")
        for match in labels:
            name = match[1] or match[2]
            key = match[3]
            if key not in terms:
                errors.append(f"{path}:{line_no}: 未知术语 ID {key}")
            elif terms[key] != name:
                errors.append(f"{path}:{line_no}: {key} 写成「{name}」，应为「{terms[key]}」")
        for bad, good in retired.items():
            if bad in strip_allowed(line, bad):
                errors.append(f"{path}:{line_no}: 淘汰术语「{bad}」，请用「{good}」")
    return errors


def scan_docs(retired, terms):
    violations = []
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*.md"],
        cwd=ROOT,
    ).decode("utf-8").split("\0")
    for rel in sorted(set(paths) - {""}):
        path = ROOT / rel
        if rel.startswith(("archive/", "docs/releases/")) or "concepts" in path.parts or not path.is_file():
            continue
        # The glossary deliberately displays retired names in its comparisons.
        rules = {} if rel == glossary_markdown.DOCUMENT else retired
        violations.extend(scan_markdown(path.read_text(encoding="utf-8"), rel, rules, terms))
    return violations


def check_catalog_invariants(terms, public) -> list[str]:
    errors: list[str] = []
    resources = set(public["buckets"]["RESOURCES"].values())
    def registry(bucket):
        return {key.split("/", 1)[1]: name for key, name in terms.items() if key.startswith(bucket + "/")}

    items, keepsakes, npc_names, npc_titles = map(
        registry, ("ITEMS", "KEEPSAKES", "NPC_NAMES", "NPC_TITLES")
    )

    if not items:
        errors.append("Glossary.ITEMS is empty")
    seen_items: set[str] = set()
    for iid, nm in items.items():
        if not nm.strip() or nm in seen_items:
            errors.append(f"Glossary.ITEMS empty or duplicate name: {iid} -> '{nm}'")
        seen_items.add(nm)

    seen_ks: set[str] = set()
    for kid, nm in keepsakes.items():
        if not nm.strip() or nm in seen_ks:
            errors.append(f"Glossary.KEEPSAKES empty or duplicate name: {kid} -> '{nm}'")
        seen_ks.add(nm)
        for rv in resources:
            if rv in nm:
                errors.append(f"Glossary.KEEPSAKES '{nm}' collides with resource '{rv}'")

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

    # These catalogs resolve their display strings by ID at startup.
    for filename, tables, expected, reserved in [
        ("bag_shop.json", ("items",), items, set()),
        ("camp_npcs.json", ("neighbors",), npc_names, set()),
        ("camp_npcs.json", ("keepsakes",), keepsakes, set()),
        ("forge_workshop.json", ("inscriptions",), registry("INSCRIPTIONS"), set()),
        ("forge_workshop.json", ("doctrines",), registry("DOCTRINES"), set()),
        ("forge_workshop.json", ("oils",), registry("OILS"), set()),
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
    return errors


CJK_RE = re.compile(r"[\u4e00-\u9fff]")
BBCODE_RE = re.compile(r"\[/?[a-zA-Z0-9_=#:.\s-]+\]")
ASCII_MINUS_RE = re.compile(r"(?:^|[\s\u4e00-\u9fff（(])-(?:\d|%[dsf.])")
ASCII_X_RE = re.compile(r"(?:^|[\s\u4e00-\u9fff])x(?:\d|%d)", re.I)
LEVEL_LITERAL_RE = re.compile(r"(?<![a-z0-9_])lv[.．]?[ \t\u2004]*(?:\d|%d|\{[a-z_]+\})", re.I)

CHINESE_LEVEL_RE = re.compile(r"(?:%[ds]|[0-9]+|[零〇一二三四五六七八九十百两]+|\{[a-z_]+\})[ \t\u2004]*级")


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
                    if LEVEL_LITERAL_RE.search(lit) or CHINESE_LEVEL_RE.search(lit) or lit in {"LV", "lv", "Lv."}:
                        violations.append(f"{rel}:{lineno}: use CopyFormat.level() for level text")
                    if not CJK_RE.search(lit):
                        continue
                    clean = BBCODE_RE.sub("", lit)
                    if ASCII_MINUS_RE.search(clean) and not re.search(r"\d-\d", clean):
                        violations.append(f"{rel}:{lineno}: use Unicode minus '−' instead of '-' in \"{lit[:70]}\"")
                    if ASCII_X_RE.search(clean) and not re.search(r"\d+[xX]\d+", clean):
                        violations.append(f"{rel}:{lineno}: use '×' instead of 'x' in \"{lit[:70]}\"")
                    if "->" in clean:
                        violations.append(f"{rel}:{lineno}: use '→' instead of '->' in \"{lit[:70]}\"")
    return violations


COPY_CORNER_QUOTES_RE = re.compile(r"[「」『』]|\\u(?:300c|300d|300e|300f)", re.IGNORECASE)


def scan_copy_punctuation() -> list[str]:
    """Check punctuation in authored game text and runtime literals."""
    violations = []
    legacy_separator = re.compile(r"[\u00b7\u2009]|\\u(?:00b7|2009)", re.IGNORECASE)
    gd_tokens = re.compile(STRING_LITERAL_RE.pattern + r"|#.*$")
    assets = ROOT / "assets/icons"
    inputs = [
        *(ROOT / "scripts").rglob("*.gd"),
        *(ROOT / "scenes").rglob("*.tscn"),
        *(ROOT / "data").rglob("*.json"),
        assets / "_generated/source/manifest.json",
        assets / "_generated/frames/manifest.json",
        assets / "expedition/landmarks/landmarks.json",
    ]
    for path in sorted(inputs):
        rel = path.relative_to(ROOT).as_posix()
        if any(part in SKIP_DIRS for part in path.relative_to(ROOT).parts):
            continue
        for line_no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            parts = [line]
            if path.suffix == ".gd":
                parts = [match[1] for match in gd_tokens.finditer(line) if match[1] is not None]
            if path.suffix == ".json":
                if LEVEL_LITERAL_RE.search(line) or CHINESE_LEVEL_RE.search(line):
                    violations.append(f"{rel}:{line_no}: use [[level:…]] for level text")
                if "[[level:" in LEVEL_REFERENCE.sub("", line):
                    violations.append(f"{rel}:{line_no}: invalid [[level:…]] reference")
            if any(COPY_CORNER_QUOTES_RE.search(part) for part in parts):
                violations.append(f"{rel}:{line_no}: 玩家可见文案使用中文双引号“”及内层单引号‘’")
            if any(legacy_separator.search(part) for part in parts):
                if rel == "scripts/contracts/copy_spacing.gd" and line.startswith(
                    ("const LEGACY_GAP :=", "const LEGACY_THIN_SPACE :=")
                ):
                    continue
                violations.append(f"{rel}:{line_no}: use U+2004, CopyFormat.meta() or CopyFormat.join_meta() for parallel copy")
    return violations


def main() -> int:
    parser = argparse.ArgumentParser(description="Check codebase and docs against Glossary retired terms.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--docs", action="store_true", help="Check generated tables and scan active Markdown.")
    mode.add_argument("--write-docs", action="store_true", help="Refresh generated Markdown tables.")
    args = parser.parse_args()

    public = json.loads((ROOT / PUBLIC_TERMS).read_bytes())
    retired = public["RETIRED_TERMS"]
    terms = read_terms(ROOT)

    if args.docs or args.write_docs:
        try:
            doc_errors = glossary_markdown.sync(ROOT, terms, write=args.write_docs)
        except (KeyError, TypeError, ValueError) as exc:
            doc_errors = [f"{glossary_markdown.DOCUMENT}:1: 无法生成术语表：{exc}"]
        if args.write_docs:
            for error in doc_errors:
                print(error)
            if not doc_errors:
                print(f"已同步 {glossary_markdown.DOCUMENT}")
            return int(bool(doc_errors))

    errors: list[str] = []
    errors.extend(check_catalog_invariants(terms, public))
    errors.extend(scan_copy_format_symbols())
    errors.extend(scan_copy_punctuation())
    errors.extend(scan_scripts(retired))
    errors.extend(scan_scenes(retired))
    errors.extend(scan_data(retired))
    errors.extend(check_copy_bindings())
    if args.docs:
        errors.extend(doc_errors)
        errors.extend(scan_docs(retired, terms))

    if errors:
        print(f"GLOSSARY CHECK FAILED ({len(errors)} issue(s)):")
        for err in errors[:120]:
            print("  " + err)
        if len(errors) > 120:
            print(f"  ... ({len(errors) - 120} more)")
        return 1

    scope = "scripts, scenes, data, docs" if args.docs else "scripts, scenes, data"
    keepsakes = sum(key.startswith("KEEPSAKES/") for key in terms)
    neighbors = sum(key.startswith("NPC_NAMES/") for key in terms)
    jobs = sum(key.startswith("JOBS/") for key in terms)
    print(f"GLOSSARY OK: {len(retired)} retired-term rules, CopyFormat symbols, CopyCatalog, item IDs, "
          f"{keepsakes} keepsakes, {neighbors} NPCs & {jobs} jobs verified across {scope}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
