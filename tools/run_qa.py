#!/usr/bin/env python3
"""Unified one-command QA runner for Duelist-Idle-Expedition.

Modes:
  python3 tools/run_qa.py           # Fast gate (~25s): Python static gates + core Godot suites
  python3 tools/run_qa.py --full    # Full gate (~2.5m): Fast gate + test_runner.gd + art/board/import gates
  python3 tools/run_qa.py --static  # Static Python gates only (~2s)
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _find_godot() -> str:
    env_bin = os.environ.get("GODOT_BIN", "").strip()
    if env_bin and Path(env_bin).exists():
        return env_bin
    mac_bin = Path("/Applications/Godot.app/Contents/MacOS/Godot")
    if mac_bin.exists():
        return str(mac_bin)
    found = shutil.which("godot") or shutil.which("godot4")
    if found:
        return found
    raise FileNotFoundError("Godot binary not found; set GODOT_BIN or install /Applications/Godot.app")


def _run_step(name: str, cmd: list[str], fail_patterns: tuple[str, ...] = ()) -> tuple[bool, float, str]:
    t0 = time.monotonic()
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    dt = time.monotonic() - t0
    combined = (proc.stdout or "") + ("\n" + proc.stderr if proc.stderr else "")
    ok = proc.returncode == 0
    for pat in fail_patterns:
        if pat in combined:
            ok = False
    lines = [l for l in combined.splitlines() if l.strip()]
    if ok:
        summary = lines[-1] if lines else f"exit={proc.returncode}"
        return ok, dt, summary
    important = [
        l for l in lines
        if any(tok in l for tok in ("FAIL:", "SCRIPT ERROR", "Parse Error", "Compile Error", "RESULT:", "FAILED"))
    ][:12]
    tail_lines = lines[-6:]
    chosen = important + [l for l in tail_lines if l not in important]
    return ok, dt, "\n".join(chosen) if chosen else f"exit={proc.returncode}"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--static", action="store_true", help="Run only Python static gates.")
    parser.add_argument("--full", action="store_true", help="Run full regression suite including test_runner.gd and asset/import checks.")
    args = parser.parse_args()

    py = sys.executable
    steps: list[tuple[str, list[str], tuple[str, ...]]] = [
        ("asset_layout", [py, "tools/check_asset_layout.py"], ()),
        ("glossary", [py, "tools/check_glossary.py", "--docs"], ()),
        ("character_names", [py, "tools/check_characters.py"], ()),
        ("engineering_standards", [py, "tools/check_engineering_standards.py"], ()),
        ("tooltip_policy", [py, "tools/check_tooltip_policy.py"], ()),
    ]

    if not args.static:
        godot = _find_godot()
        base = [godot, "--headless", "--path", "."]
        steps.extend([
            ("test_core_services", base + ["-s", "res://tests/architecture/test_core_services.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_expedition_dual_roster", base + ["-s", "res://tests/gameplay/test_expedition_dual_roster.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_settings_redesign", base + ["-s", "res://tests/ui/test_settings_redesign.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_offline_receipt", base + ["-s", "res://tests/ui/test_offline_receipt.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_camp_management_ui", base + ["-s", "res://tests/ui/test_camp_management_ui.gd"], ("SCRIPT ERROR", "FAIL:")),
        ])
        if args.full:
            steps.extend([
                ("icon_registration_tests", [py, "-m", "unittest", "discover", "-s", "tools", "-p", "test_asset_layout.py"], ()),
                ("content_editor_tests", [py, "-m", "unittest", "discover", "-s", "tools/content_editor", "-p", "test_*.py"], ()),
                ("godot_import_uid", base + ["--import"], ("UID duplicate", "SCRIPT ERROR")),
                ("test_board_island", base + ["-s", "res://tests/battle_art/test_board_island.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_background_assets", base + ["-s", "res://tests/backgrounds/test_background_assets.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_background_animations", base + ["-s", "res://tests/backgrounds/test_background_animations.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_runner", base + ["-s", "res://tests/test_runner.gd"], ("SCRIPT ERROR", "FAIL:")),
            ])

    failed: list[str] = []
    total_t = 0.0
    print(f"Running {len(steps)} QA gate(s)...")
    for name, cmd, pats in steps:
        ok, dt, info = _run_step(name, cmd, pats)
        total_t += dt
        tag = "PASS" if ok else "FAIL"
        print(f"[{tag}] {name:<28} ({dt:5.1f}s)  {info.splitlines()[-1] if ok else ''}")
        if not ok:
            failed.append(name)
            for line in info.splitlines():
                print(f"       {line}")

    print("-" * 72)
    if failed:
        print(f"QA FAILED: {len(failed)}/{len(steps)} gate(s) failed in {total_t:.1f}s -> {', '.join(failed)}")
        return 1
    print(f"QA PASSED: {len(steps)}/{len(steps)} gate(s) passed in {total_t:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
