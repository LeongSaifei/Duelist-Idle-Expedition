#!/usr/bin/env python3
"""Automated engineering standards gate for Duelist-Idle-Expedition.

Enforces docs/development/engineering-standards.md:
  1. Hard red lines (zero tolerance; any violation fails with non-zero exit code).
  2. Ratchet baselines in tools/standards_ratchet.json (existing migration debt may
     only stay flat or shrink; regressions fail immediately).

Usage:
  python3 tools/check_engineering_standards.py
  python3 tools/check_engineering_standards.py --update-ratchet
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RATCHET_PATH = ROOT / "tools" / "standards_ratchet.json"
RAW_THREAD_WHITELIST = {"scripts/battle_core/point_circle/buffered_sim.gd"}
PRINT_WHITELIST = {
    "scripts/services/game_logger.gd",
    "scripts/main.gd",
    "scripts/sprites/sprite_animation_preview.gd",
    "scripts/backgrounds/animation_preview.gd",
}
NEW_VIEW_MAX_LINES = 1200
CJK_CHAR_RE = re.compile(r"[\u4e00-\u9fff]")


def _extract_gd_string_literals(line: str) -> list[str]:
    """Extract string literal contents from a GDScript line, ignoring comments."""
    out: list[str] = []
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if ch == "#":
            break
        if ch in ('"', "'"):
            quote = ch
            i += 1
            buf: list[str] = []
            while i < n:
                c = line[i]
                if c == "\\" and i + 1 < n:
                    buf.append(line[i + 1])
                    i += 2
                    continue
                if c == quote:
                    i += 1
                    break
                buf.append(c)
                i += 1
            out.append("".join(buf))
            continue
        i += 1
    return out


def _strip_gd_strings_and_comments(line: str) -> str:
    """Return code outside string literals and comments for reliable token matching."""
    out: list[str] = []
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if ch == "#":
            break
        if ch in ('"', "'"):
            quote = ch
            i += 1
            while i < n:
                if line[i] == "\\" and i + 1 < n:
                    i += 2
                    continue
                if line[i] == quote:
                    i += 1
                    break
                i += 1
            out.append('""')
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def _iter_gd_files(subdir: str = "scripts") -> list[Path]:
    base = ROOT / subdir
    if not base.exists():
        return []
    return sorted(base.rglob("*.gd"))


def check_hard_red_lines() -> list[str]:
    errors: list[str] = []

    # 1. Zero Autoloads + required audio bus layout in project.godot
    proj_path = ROOT / "project.godot"
    if not proj_path.exists():
        errors.append("Missing project.godot")
    else:
        proj = proj_path.read_text(encoding="utf-8")
        autoload_match = re.search(r"(?ms)^\[autoload\]\s*(.*?)(?=^\[|\Z)", proj)
        if autoload_match:
            entries = [
                line.strip()
                for line in autoload_match.group(1).splitlines()
                if line.strip() and not line.strip().startswith(";")
            ]
            if entries:
                errors.append(f"project.godot defines forbidden Autoload(s): {entries}")
        if 'default_bus_layout="res://assets/audio/default_bus_layout.tres"' not in proj:
            errors.append(
                'project.godot must configure buses/default_bus_layout="res://assets/audio/default_bus_layout.tres"'
            )
        if not (ROOT / "assets/audio/default_bus_layout.tres").exists():
            errors.append("Missing assets/audio/default_bus_layout.tres")

    # 2. .gdignore protection on non-runtime directories (prevents Godot UID duplicates)
    for folder in ("archive", "docs", "outputs", "artifacts"):
        d = ROOT / folder
        if d.exists() and not (d / ".gdignore").exists():
            errors.append(f"Non-runtime directory '{folder}/' is missing .gdignore")

    # 3. No scripts/legacy/ directory revival
    legacy_dir = ROOT / "scripts" / "legacy"
    if legacy_dir.exists() and any(legacy_dir.rglob("*.gd")):
        errors.append("scripts/legacy/ contains .gd files (archive dead scripts under archive/ instead)")

    # 4. Typography SSOT: one font, copy, measurement and drawing entry point.
    font_re = re.compile(r'(?:preload|load)\(\s*["\']res://assets/fonts/')
    raw_draw_re = re.compile(r"\b(?:draw_string|get_string_size)\s*\(")
    raw_copy_re = re.compile(r"\b(\w+)\.text\s*=(?!=)")
    editable_inputs = {
        "scripts/views/shared/settings_page.gd": {"date_input"},
        "scripts/views/shared/game_view.gd": {"search"},
        "scripts/views/residence/residence_page.gd": {"search"},
        "scripts/views/codex/enemy_gallery.gd": {"search"},
    }
    for gd in _iter_gd_files("scripts"):
        rel = gd.relative_to(ROOT).as_posix()
        if rel == "scripts/views/shared/typography.gd":
            continue
        text = gd.read_text(encoding="utf-8")
        for idx, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            if font_re.search(line):
                errors.append(f"{rel}:{idx}: direct font load forbidden (use Typography.*): {line.strip()}")
            if rel.startswith("scripts/views/") and raw_draw_re.search(line):
                errors.append(f"{rel}:{idx}: measure and draw player text with Typography.*")
            if rel.startswith("scripts/views/") and rel != "scripts/views/shared/level_copy.gd":
                for assignment in raw_copy_re.finditer(line):
                    if assignment.group(1) not in editable_inputs.get(rel, set()):
                        errors.append(f"{rel}:{idx}: set visible text with UI.set_copy()")

    # 5. Audio bus SSOT: no hardcoded Master bus assignment on AudioStreamPlayer
    master_bus_re = re.compile(r'\.bus\s*=\s*&?["\']Master["\']')
    for gd in _iter_gd_files("scripts"):
        rel = gd.relative_to(ROOT).as_posix()
        text = gd.read_text(encoding="utf-8")
        for idx, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            if master_bus_re.search(line):
                errors.append(f"{rel}:{idx}: hardcoded Master bus forbidden (use AudioService.BUS_*): {line.strip()}")

    # 6. Action dispatch architecture: game_model.gd must not regrow giant `match action:`
    gm_path = ROOT / "scripts/models/game_model.gd"
    if gm_path.exists():
        gm_text = gm_path.read_text(encoding="utf-8")
        if re.search(r"^\s*match\s+action\s*:", gm_text, re.M):
            errors.append("scripts/models/game_model.gd must dispatch via ActionRegistry, not `match action:`")

    # 7. Canonical Escape routing: game_view.gd must not regress to raw KEY_ESCAPE checks
    gv_path = ROOT / "scripts/views/shared/game_view.gd"
    if gv_path.exists():
        gv_text = gv_path.read_text(encoding="utf-8")
        for idx, line in enumerate(gv_text.splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            if "KEY_ESCAPE" in line:
                errors.append(f"scripts/views/shared/game_view.gd:{idx}: raw KEY_ESCAPE forbidden (use InputActions/InputRouter)")

    # 8. Snapshot read-only purity guard
    purity_checks = [
        ("scripts/models/camp_npcs.gd", "static func snapshot(", "ensure_state(state)"),
        ("scripts/models/camp_hub.gd", "static func snapshot(", "ensure_state(state)"),
        ("scripts/models/forge_workshop.gd", "static func snapshot(", "ensure_state(state)"),
        ("scripts/models/bag_shop.gd", "static func snapshot_bag(", "ensure_inventory(st)"),
        ("scripts/models/bag_shop.gd", "static func snapshot_shop(", "ensure_shop(st)"),
        ("scripts/models/bag_shop.gd", "static func snapshot_shop(", "ensure_daily_offers(st"),
    ]
    for rel, fn_sig, forbidden in purity_checks:
        p = ROOT / rel
        if not p.exists():
            continue
        lines = p.read_text(encoding="utf-8").splitlines()
        in_fn = False
        for idx, line in enumerate(lines, 1):
            if line.startswith(fn_sig):
                in_fn = True
                continue
            if in_fn and (line.startswith("func ") or line.startswith("static func ")):
                break
            if in_fn and not line.lstrip().startswith("#") and forbidden in line:
                errors.append(f"{rel}:{idx}: read-only snapshot() must not mutate live state via '{forbidden}'")

    # 9. Every scripts/**/*.gd must have a sibling .gd.uid (prevents broken scene/UID refs on merge)
    for gd in _iter_gd_files("scripts"):
        if not Path(f"{gd}.uid").exists():
            rel = gd.relative_to(ROOT).as_posix()
            errors.append(f"{rel}: missing sibling .gd.uid (run Godot --headless --path . --import)")

    # 10. Raw Thread.new() forbidden outside dedicated Semaphore worker whitelist (use WorkerService)
    for gd in _iter_gd_files("scripts"):
        rel = gd.relative_to(ROOT).as_posix()
        if rel in RAW_THREAD_WHITELIST:
            continue
        for idx, line in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            if not line.lstrip().startswith("#") and "Thread.new(" in line:
                errors.append(f"{rel}:{idx}: raw Thread.new() forbidden (use WorkerService / WorkerThreadPool)")

    # 11. View scripts defining static clear_cache* must register with CacheRegistry
    clear_cache_re = re.compile(r"^\s*static\s+func\s+clear_caches?\s*\(", re.M)
    for gd in _iter_gd_files("scripts/views"):
        rel = gd.relative_to(ROOT).as_posix()
        if rel == "scripts/views/shared/presentation_caches.gd":
            continue
        text = gd.read_text(encoding="utf-8")
        if clear_cache_re.search(text) and "CacheRegistry" not in text and "cache_registry.gd" not in text:
            errors.append(f"{rel}: defines static clear_cache() without CacheRegistry.register() (risk of exit RID leak)")

    # 13. Resource integrity: static res:// existence, .gdshader.uid pairing, zero duplicate class_name
    gd_res_re = re.compile(r'(?:preload|load|ResourceLoader\.load)\(\s*["\'](res://[^"\']+)["\']')
    ext_res_re = re.compile(r'path="(res://[^"]+)"')
    class_name_re = re.compile(r"^\s*class_name\s+([A-Za-z_][A-Za-z0-9_]*)", re.M)
    seen_class_names: dict[str, str] = {}
    for gd in _iter_gd_files("scripts"):
        rel = gd.relative_to(ROOT).as_posix()
        text = gd.read_text(encoding="utf-8")
        cn_match = class_name_re.search(text)
        if cn_match:
            cname = cn_match.group(1)
            if cname in seen_class_names:
                errors.append(f"{rel}: duplicate class_name '{cname}' (already declared in {seen_class_names[cname]})")
            else:
                seen_class_names[cname] = rel
        for idx, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            for m in gd_res_re.finditer(line):
                raw = m.group(1)
                if "%" in raw or raw.endswith("/"):
                    continue
                target = raw[len("res://"):]
                if not (ROOT / target).exists():
                    errors.append(f"{rel}:{idx}: missing static resource '{raw}'")
    for folder, glob_pat in (("scenes", "*.tscn"), ("assets", "*.tres")):
        base_dir = ROOT / folder
        if not base_dir.exists():
            continue
        for res_file in sorted(base_dir.rglob(glob_pat)):
            rel = res_file.relative_to(ROOT).as_posix()
            for idx, line in enumerate(res_file.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
                for m in ext_res_re.finditer(line):
                    raw = m.group(1)
                    target = raw[len("res://"):]
                    if not (ROOT / target).exists():
                        errors.append(f"{rel}:{idx}: missing ext_resource '{raw}'")
    assets_dir = ROOT / "assets"
    if assets_dir.exists():
        for shader in sorted(assets_dir.rglob("*.gdshader")):
            if not Path(f"{shader}.uid").exists():
                rel = shader.relative_to(ROOT).as_posix()
                errors.append(f"{rel}: missing sibling .gdshader.uid (run Godot --headless --path . --import)")

    # 14. Structured logging discipline: ban raw print() in scripts/ outside explicit whitelist
    raw_print_re = re.compile(r"\bprint\s*\(")
    for gd in _iter_gd_files("scripts"):
        rel = gd.relative_to(ROOT).as_posix()
        if rel in PRINT_WHITELIST:
            continue
        for idx, line in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            code = _strip_gd_strings_and_comments(line)
            if raw_print_re.search(code):
                errors.append(f"{rel}:{idx}: raw print() forbidden in runtime scripts (use AppServices.of(self).logger)")

    return errors


def check_new_view_files(base_ref: str | None = None, staged: bool = False) -> list[str]:
    """Red line 12: brand-new scripts/views/**/*.gd files must introduce zero legacy debt."""
    if not base_ref and not staged:
        return []
    cmd = ["git", "diff", "--name-only", "--diff-filter=A"]
    if staged:
        cmd.append("--cached")
    elif base_ref:
        cmd.append(f"{base_ref}...HEAD")
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != 0:
        return []

    errors: list[str] = []
    model_preload_re = re.compile(r'preload\(\s*["\']res://scripts/models/')
    deep_path_re = re.compile(r'\$[A-Za-z0-9_]+(?:/[A-Za-z0-9_]+){3,}')
    for rel in [line.strip() for line in proc.stdout.splitlines() if line.strip()]:
        if not (rel.startswith("scripts/views/") and rel.endswith(".gd")):
            continue
        p = ROOT / rel
        if not p.is_file():
            continue
        lines = p.read_text(encoding="utf-8").splitlines()
        if len(lines) > NEW_VIEW_MAX_LINES:
            errors.append(f"{rel}: new view script exceeds {NEW_VIEW_MAX_LINES} lines ({len(lines)}L); split by responsibility")
        for idx, line in enumerate(lines, 1):
            if line.lstrip().startswith("#"):
                continue
            if model_preload_re.search(line):
                errors.append(f"{rel}:{idx}: new view script must not preload scripts/models/ directly (use GameCatalogView / contracts)")
            if deep_path_re.search(line):
                errors.append(f"{rel}:{idx}: new view script must not use deep $A/B/C/D+ paths (use %UniqueName or parent-relative refs)")
            if "StyleBoxFlat.new()" in line:
                errors.append(f"{rel}:{idx}: new view script must use UI.make_box() / UI.flat_box() instead of StyleBoxFlat.new()")
            if "create_tween()" in line:
                errors.append(f"{rel}:{idx}: new view script must use TweenSlots.restart_tween() instead of bare create_tween()")
            for literal in _extract_gd_string_literals(line):
                if CJK_CHAR_RE.search(literal):
                    errors.append(
                        f"{rel}:{idx}: new view script must not hardcode CJK copy {literal!r} (move to data/copy/ and use GameText)"
                    )
    return errors


def measure_ratchet_metrics() -> dict:
    large_scripts: dict[str, int] = {}
    stylebox_flat_count = 0
    bare_tween_count = 0
    view_model_preload_count = 0
    view_deep_node_path_count = 0
    view_theme_override_count = 0
    view_hardcoded_cjk_count = 0
    model_preload_re = re.compile(r'preload\(\s*["\']res://scripts/models/')
    deep_path_re = re.compile(r'\$[A-Za-z0-9_]+(?:/[A-Za-z0-9_]+){3,}')
    theme_override_re = re.compile(r'add_theme_[a-z_]+_override\(')

    for gd in _iter_gd_files("scripts"):
        rel = gd.relative_to(ROOT).as_posix()
        text = gd.read_text(encoding="utf-8")
        lines = text.splitlines()
        if len(lines) > 2000:
            large_scripts[rel] = len(lines)
        if rel.startswith("scripts/views/"):
            for line in lines:
                stripped = line.lstrip()
                if stripped.startswith("#"):
                    continue
                if "StyleBoxFlat.new()" in line and rel != "scripts/views/shared/ui_theme.gd":
                    stylebox_flat_count += 1
                if "create_tween()" in line and rel not in (
                    "scripts/views/shared/ui_motion.gd",
                    "scripts/views/shared/tween_slots.gd",
                ):
                    bare_tween_count += 1
                if model_preload_re.search(line):
                    view_model_preload_count += 1
                view_deep_node_path_count += len(deep_path_re.findall(line))
                view_theme_override_count += len(theme_override_re.findall(line))
                for literal in _extract_gd_string_literals(line):
                    if CJK_CHAR_RE.search(literal):
                        view_hardcoded_cjk_count += 1

    # Also track the 7 core refactored hubs explicitly even after they drop below 2,000 lines
    tracked_hubs = {}
    for rel in (
        "scripts/models/game_model.gd",
        "scripts/models/camp_calendar_model.gd",
        "scripts/views/shared/game_view.gd",
        "scripts/views/camp/camp_villagers.gd",
        "scripts/views/camp/camp_management.gd",
        "scripts/views/camp/camp_dock.gd",
        "scripts/views/shop_bag/bag_page.gd",
    ):
        p = ROOT / rel
        if p.exists():
            tracked_hubs[rel] = len(p.read_text(encoding="utf-8").splitlines())

    return {
        "max_large_script_count": len(large_scripts),
        "large_scripts_max_lines": dict(sorted(large_scripts.items())),
        "core_hubs_max_lines": tracked_hubs,
        "views_stylebox_flat_new_max": stylebox_flat_count,
        "views_bare_create_tween_max": bare_tween_count,
        "views_model_preload_max": view_model_preload_count,
        "views_deep_node_path_max": view_deep_node_path_count,
        "views_theme_override_max": view_theme_override_count,
        "views_hardcoded_cjk_max": view_hardcoded_cjk_count,
    }


def check_ratchet(current: dict, baseline: dict) -> list[str]:
    errors: list[str] = []

    if current["max_large_script_count"] > baseline["max_large_script_count"]:
        errors.append(
            f"Scripts >2000 lines grew: {current['max_large_script_count']} > baseline {baseline['max_large_script_count']}"
        )

    base_large: dict[str, int] = baseline.get("large_scripts_max_lines", {})
    for rel, count in current["large_scripts_max_lines"].items():
        if rel not in base_large:
            errors.append(f"New oversized script (>2000L) introduced: {rel} ({count}L)")
        elif count > base_large[rel]:
            errors.append(f"Oversized script grew: {rel} ({count}L > baseline {base_large[rel]}L)")

    base_hubs: dict[str, int] = baseline.get("core_hubs_max_lines", {})
    for rel, count in current["core_hubs_max_lines"].items():
        if rel in base_hubs and count > base_hubs[rel]:
            errors.append(f"Core hub grew past ratchet cap: {rel} ({count}L > baseline {base_hubs[rel]}L)")

    if current["views_stylebox_flat_new_max"] > baseline["views_stylebox_flat_new_max"]:
        errors.append(
            f"Raw StyleBoxFlat.new() in scripts/views/ grew: {current['views_stylebox_flat_new_max']} > "
            f"baseline {baseline['views_stylebox_flat_new_max']} (use UI.make_box)"
        )

    if current["views_bare_create_tween_max"] > baseline["views_bare_create_tween_max"]:
        errors.append(
            f"Bare create_tween() in scripts/views/ grew: {current['views_bare_create_tween_max']} > "
            f"baseline {baseline['views_bare_create_tween_max']} (use UIMotion.restart_tween)"
        )

    if "views_model_preload_max" in baseline and current["views_model_preload_max"] > baseline["views_model_preload_max"]:
        errors.append(
            f"Direct scripts/views -> scripts/models preload grew: {current['views_model_preload_max']} > "
            f"baseline {baseline['views_model_preload_max']} (route through scripts/contracts/)"
        )

    if "views_deep_node_path_max" in baseline and current["views_deep_node_path_max"] > baseline["views_deep_node_path_max"]:
        errors.append(
            f"Deep $A/B/C/D+ node paths in scripts/views/ grew: {current['views_deep_node_path_max']} > "
            f"baseline {baseline['views_deep_node_path_max']} (prefer %UniqueName or @export)"
        )

    if "views_theme_override_max" in baseline and current["views_theme_override_max"] > baseline["views_theme_override_max"]:
        errors.append(
            f"Manual add_theme_*_override() in scripts/views/ grew: {current['views_theme_override_max']} > "
            f"baseline {baseline['views_theme_override_max']} (prefer game_theme.tres Type Variations)"
        )

    if "views_hardcoded_cjk_max" in baseline and current["views_hardcoded_cjk_max"] > baseline["views_hardcoded_cjk_max"]:
        errors.append(
            f"Hardcoded CJK string literals in scripts/views/ grew: {current['views_hardcoded_cjk_max']} > "
            f"baseline {baseline['views_hardcoded_cjk_max']} (move player copy to data/copy/ and use GameText)"
        )

    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--update-ratchet",
        action="store_true",
        help="Tighten tools/standards_ratchet.json to current metrics (refuses increases unless --allow-increase).",
    )
    parser.add_argument(
        "--allow-increase",
        action="store_true",
        help="Explicit human override allowing --update-ratchet to raise a metric baseline.",
    )
    parser.add_argument(
        "--base",
        help="Git base ref for checking Red Line 12 (zero debt in newly added view scripts).",
    )
    parser.add_argument(
        "--staged",
        action="store_true",
        help="Check Red Line 12 on newly staged view scripts (used by pre-commit hook).",
    )
    args = parser.parse_args(argv)

    red_errors = check_hard_red_lines()
    red_errors.extend(check_new_view_files(base_ref=args.base, staged=args.staged))
    current = measure_ratchet_metrics()

    if args.update_ratchet:
        if RATCHET_PATH.exists() and not args.allow_increase:
            prev = json.loads(RATCHET_PATH.read_text(encoding="utf-8"))
            regressions = check_ratchet(current, prev)
            if regressions:
                print("REFUSING --update-ratchet: current metrics regressed above baseline (fix regressions instead of loosening ratchets):")
                for err in regressions:
                    print(f"  - {err}")
                return 1
        RATCHET_PATH.write_text(json.dumps(current, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Updated ratchet baseline -> {RATCHET_PATH.relative_to(ROOT).as_posix()}")

    ratchet_errors: list[str] = []
    if not RATCHET_PATH.exists():
        ratchet_errors.append(
            "Missing tools/standards_ratchet.json (run with --update-ratchet to initialize baseline)"
        )
    else:
        baseline = json.loads(RATCHET_PATH.read_text(encoding="utf-8"))
        ratchet_errors = check_ratchet(current, baseline)

    all_errors = red_errors + ratchet_errors
    if all_errors:
        print(f"ENGINEERING STANDARDS CHECK FAILED ({len(all_errors)} issue(s)):")
        for err in all_errors:
            print(f"  - {err}")
        return 1

    print(
        "ENGINEERING STANDARDS OK: 14 hard red lines passed; ratchet metrics "
        f"(>2000L scripts={current['max_large_script_count']}, "
        f"StyleBoxFlat.new={current['views_stylebox_flat_new_max']}, "
        f"create_tween={current['views_bare_create_tween_max']}, "
        f"hardcoded_cjk={current['views_hardcoded_cjk_max']}) within baseline."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
