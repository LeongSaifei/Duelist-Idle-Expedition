#!/usr/bin/env python3
"""Verify export_presets.cfg filter hygiene, font exclusion, and asset/data size budgets."""
from __future__ import annotations

import fnmatch
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
EXPORT_PRESETS = ROOT / "export_presets.cfg"
ASSETS_DIR = ROOT / "assets"
FONTS_DIR = ASSETS_DIR / "fonts"
DATA_DIR = ROOT / "data"

# Raw font files actively preloaded at runtime (everything else must be compiled to .res and excluded).
ALLOWED_RUNTIME_RAW_FONTS = {
    "assets/fonts/numerals/CrimsonPro-VF.ttf",
}

# Explicit byte budgets (ratchet-style ceilings to prevent accidental asset bloat).
MAX_INCLUDED_ASSETS_MB = 95.0
MAX_INCLUDED_FONTS_MB = 56.0
MAX_DATA_MB = 5.0

REQUIRED_EXCLUDED_PATTERNS = (
    "archive/*",
    "tests/*",
    "docs/*",
    "tools/*",
    "assets/fonts/wenkai/*.ttf",
    "assets/fonts/mincho/*.TTF",
    "assets/fonts/plaque/*.TTF",
    "assets/fonts/numerals/IBMPlexSans-VF.ttf",
)


def _parse_presets(text: str) -> list[dict[str, str]]:
    presets: list[dict[str, str]] = []
    current: dict[str, str] | None = None
    for raw in text.splitlines():
        line = raw.strip()
        if re.match(r"^\[preset\.\d+\]$", line):
            current = {}
            presets.append(current)
            continue
        if line.startswith("["):
            current = None
            continue
        if current is None or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip()
        if len(value) >= 2 and value[0] == '"' and value[-1] == '"':
            value = value[1:-1]
        current[key] = value
    return presets


def _split_csv(value: str) -> list[str]:
    return [item.strip() for item in value.split(",") if item.strip()]


def _matches_any(rel_posix: str, patterns: list[str]) -> bool:
    return any(fnmatch.fnmatchcase(rel_posix, pat) for pat in patterns)


def _inside_gdignore(path: Path) -> bool:
    cur = path.parent
    while cur != ROOT and cur != cur.parent:
        if (cur / ".gdignore").is_file():
            return True
        cur = cur.parent
    return False


def main() -> int:
    errors: list[str] = []
    if not EXPORT_PRESETS.is_file():
        print("EXPORT BUDGET FAILED: export_presets.cfg not found", file=sys.stderr)
        return 1

    proj_path = ROOT / "project.godot"
    if proj_path.is_file():
        proj_txt = proj_path.read_text(encoding="utf-8")
        if "export/convert_text_resources_to_binary=true" not in proj_txt:
            errors.append("project.godot should set export/convert_text_resources_to_binary=true for binary release export.")

    presets = _parse_presets(EXPORT_PRESETS.read_text(encoding="utf-8"))
    if len(presets) < 2:
        errors.append(f"Expected at least 2 export presets (Windows/macOS), found {len(presets)}.")

    include_sets = []
    exclude_sets = []
    for preset in presets:
        name = preset.get("name", "<unnamed>")
        inc = _split_csv(preset.get("include_filter", ""))
        exc = _split_csv(preset.get("exclude_filter", ""))
        include_sets.append((name, inc))
        exclude_sets.append((name, exc))
        for required in REQUIRED_EXCLUDED_PATTERNS:
            if required not in exc:
                errors.append(f"Preset '{name}' missing required exclude_filter entry: {required}")

    # Enforce cross-platform filter parity so Windows and macOS never drift.
    if len(include_sets) >= 2:
        base_name, base_inc = include_sets[0]
        for other_name, other_inc in include_sets[1:]:
            if other_inc != base_inc:
                errors.append(f"include_filter drift between '{base_name}' and '{other_name}'.")
        base_name, base_exc = exclude_sets[0]
        for other_name, other_exc in exclude_sets[1:]:
            if other_exc != base_exc:
                errors.append(f"exclude_filter drift between '{base_name}' and '{other_name}'.")

    inc_patterns = include_sets[0][1] if include_sets else []
    exc_patterns = exclude_sets[0][1] if exclude_sets else []

    # Verify raw font files: every non-allowed TTF/OTF must be excluded by exclude_filter.
    for path in sorted(FONTS_DIR.rglob("*")):
        if not path.is_file():
            continue
        if path.suffix.lower() not in {".ttf", ".otf"}:
            continue
        rel = path.relative_to(ROOT).as_posix()
        if rel in ALLOWED_RUNTIME_RAW_FONTS:
            if _matches_any(rel, exc_patterns):
                errors.append(f"Runtime-required raw font is excluded by export_presets.cfg: {rel}")
        else:
            if not _matches_any(rel, exc_patterns):
                errors.append(f"Unused raw font leaks into export (add to exclude_filter): {rel}")

    # Verify all data/**/*.json parse cleanly and non-pve gameplay JSONs are covered by include_filter.
    json_count = 0
    data_bytes = 0
    for path in sorted(DATA_DIR.rglob("*.json")):
        rel = path.relative_to(ROOT).as_posix()
        data_bytes += path.stat().st_size
        json_count += 1
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:  # noqa: BLE001
            errors.append(f"Invalid JSON in {rel}: {exc}")
        if not rel.startswith("data/pve/") and not _matches_any(rel, inc_patterns):
            errors.append(f"Runtime data JSON not matched by export include_filter: {rel}")

    # Compute included vs excluded asset footprint.
    included_assets = 0
    excluded_assets = 0
    included_fonts = 0
    for path in ASSETS_DIR.rglob("*"):
        if not path.is_file() or path.name.startswith("."):
            continue
        rel = path.relative_to(ROOT).as_posix()
        size = path.stat().st_size
        is_excluded = _matches_any(rel, exc_patterns) or _inside_gdignore(path)
        if is_excluded:
            excluded_assets += size
            continue
        included_assets += size
        if path.is_relative_to(FONTS_DIR):
            included_fonts += size

    assets_mb = included_assets / (1024.0 * 1024.0)
    fonts_mb = included_fonts / (1024.0 * 1024.0)
    excluded_mb = excluded_assets / (1024.0 * 1024.0)
    data_mb = data_bytes / (1024.0 * 1024.0)

    if assets_mb > MAX_INCLUDED_ASSETS_MB:
        errors.append(f"Included assets footprint {assets_mb:.2f} MB exceeds budget {MAX_INCLUDED_ASSETS_MB:.2f} MB.")
    if fonts_mb > MAX_INCLUDED_FONTS_MB:
        errors.append(f"Included fonts footprint {fonts_mb:.2f} MB exceeds budget {MAX_INCLUDED_FONTS_MB:.2f} MB.")
    if data_mb > MAX_DATA_MB:
        errors.append(f"Data JSON footprint {data_mb:.2f} MB exceeds budget {MAX_DATA_MB:.2f} MB.")

    if errors:
        print("EXPORT BUDGET FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(
        f"EXPORT BUDGET OK: assets={assets_mb:.2f} MB "
        f"(fonts={fonts_mb:.2f} MB, excluded={excluded_mb:.2f} MB across {len(presets)} presets), "
        f"data={data_mb:.2f} MB ({json_count} JSON files)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
