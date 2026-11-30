#!/usr/bin/env python3
"""Unified one-command QA runner for Duelist-Idle-Expedition.

Modes:
  python3 tools/run_qa.py           # Fast gate (~25s): Python static gates + core Godot suites
  python3 tools/run_qa.py --full    # Full gate (~2.5m): Fast gate + test_runner.gd + art/board/import gates
  python3 tools/run_qa.py --static  # Static Python gates only (~2s)
"""
from __future__ import annotations

import argparse
import json
import statistics
import os
import shutil
import subprocess
import sys
import tempfile
import time
from contextlib import ExitStack
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXIT_LEAK_MESSAGES = ("were leaked at exit", "was leaked at exit", "resources still in use at exit",
                      "resource still in use at exit", "RIDs of type", "RID allocations of type")
DUPLICATE_DIALOG = "Attempting to parent and popup a dialog that already has a parent"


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


def _isolated_project(stack: ExitStack) -> Path:
    """Give this run its own project cache, editor layout copy and user://."""
    if sys.platform == "darwin":
        data_home = Path.home() / "Library/Application Support"
    elif os.name == "nt":
        data_home = Path(os.environ["APPDATA"])
    else:
        data_home = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    data_home.mkdir(parents=True, exist_ok=True)
    user_dir = Path(stack.enter_context(tempfile.TemporaryDirectory(prefix="duelist-qa-", dir=data_home)))
    project = Path(stack.enter_context(tempfile.TemporaryDirectory(prefix="duelist-project-")))
    for source in ROOT.iterdir():
        if source.name == "override.cfg" or (source.name.startswith(".") and source.name != ".godot"):
            continue
        target = project / source.name
        if source.is_dir():
            shutil.copytree(source, target, ignore=shutil.ignore_patterns("__pycache__", ".DS_Store"))
        else:
            shutil.copy2(source, target)
    (project / "override.cfg").write_text(
        '[application]\nconfig/use_custom_user_dir=true\n'
        f'config/custom_user_dir_name="{user_dir.name}"\n', encoding="utf-8"
    )
    return project


GATE_TIMEOUTS = {"test_runner": 600, "godot_import_uid": 300, "native_mouse": 330, "native_keyboard": 330}
DEFAULT_GATE_TIMEOUT = 180


def _run_step(name: str, cmd: list[str], fail_patterns: tuple[str, ...] = ()) -> tuple[bool, float, str]:
    t0 = time.monotonic()
    limit = GATE_TIMEOUTS.get(name, DEFAULT_GATE_TIMEOUT)
    try:
        proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=limit)
    except subprocess.TimeoutExpired as exc:
        logs = []
        for stream in (exc.stdout, exc.stderr):
            if stream:
                logs.extend(stream.decode(errors="replace").splitlines()[-10:])
        return False, time.monotonic() - t0, "\n".join([f"{name} timed out after {limit}s", *logs])
    dt = time.monotonic() - t0
    combined = (proc.stdout or "") + ("\n" + proc.stderr if proc.stderr else "")
    unknown_icon_size = "Unregistered display size for icon"
    ok = proc.returncode == 0 and unknown_icon_size not in combined
    for pat in fail_patterns:
        if pat in combined:
            ok = False
    lines = [l for l in combined.splitlines() if l.strip()]
    if ok:
        summary = lines[-1] if lines else f"exit={proc.returncode}"
        return ok, dt, summary
    important = [
        l for l in lines
        if any(tok in l for tok in ("FAIL:", "SCRIPT ERROR", "Parse Error", "Compile Error", "RESULT:", "FAILED", unknown_icon_size, DUPLICATE_DIALOG, *EXIT_LEAK_MESSAGES))
    ][:12]
    tail_lines = lines[-6:]
    chosen = important + [l for l in tail_lines if l not in important]
    return ok, dt, "\n".join(chosen) if chosen else f"exit={proc.returncode}"


def _startup_timings(native: list[str]) -> str:
    samples = []
    for _ in range(3):
        proc = subprocess.run(native + ["-s", "res://tests/ui/benchmark_startup.gd"],
                              cwd=ROOT, capture_output=True, text=True, timeout=90)
        row = next((line.removeprefix("STARTUP_TIMINGS ") for line in proc.stdout.splitlines()
                    if line.startswith("STARTUP_TIMINGS ")), None)
        if proc.returncode or row is None or "SCRIPT ERROR" in proc.stderr:
            raise ValueError((proc.stderr or proc.stdout)[-1500:])
        samples.append(json.loads(row))
    return ", ".join(f"{key}={statistics.median(sample[key] for sample in samples):.0f} ms"
                     for key in samples[0])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--static", action="store_true", help="Run only Python static gates.")
    parser.add_argument("--full", action="store_true", help="Run full regression suite including test_runner.gd and asset/import checks.")
    parser.add_argument("--native", action="store_true", help="Run native mouse and keyboard smoke plus startup timings on the local desktop.")
    parser.add_argument("--icon-size-audit-dir", type=Path, help="Write native icon size captures and the combined CSV to this folder.")
    args = parser.parse_args()
    if args.static and args.native:
        parser.error("--native requires the Godot runtime")
    if args.icon_size_audit_dir and not args.native:
        parser.error("--icon-size-audit-dir requires --native")

    with ExitStack() as stack:
        project = None if args.static else _isolated_project(stack)
        return _run_gates(args, project)


def _run_gates(args: argparse.Namespace, project: Path | None) -> int:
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
        base = [godot, "--headless", "--path", str(project)]
        if args.full or not (project / ".godot/global_script_class_cache.cfg").is_file():
            steps.append(("godot_import_uid", base + ["--import"], ("UID duplicate", "SCRIPT ERROR", DUPLICATE_DIALOG)))
        steps.extend([
            ("test_core_services", base + ["-s", "res://tests/architecture/test_core_services.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("mixed_copy_layout", base + ["-s", "res://tests/ui/test_mixed_copy_layout.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_expedition_dual_roster", base + ["-s", "res://tests/gameplay/test_expedition_dual_roster.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_settings_redesign", base + ["-s", "res://tests/ui/test_settings_redesign.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_offline_receipt", base + ["-s", "res://tests/ui/test_offline_receipt.gd"], ("SCRIPT ERROR", "FAIL:")),
            ("test_camp_management_ui", base + ["-s", "res://tests/ui/test_camp_management_ui.gd"], ("SCRIPT ERROR", "FAIL:")),
        ])
        if args.full:
            steps.extend([
                ("icon_registration_tests", [py, "-m", "unittest", "discover", "-s", "tools", "-p", "test_asset_layout.py"], ()),
                ("content_editor_tests", [py, "-m", "unittest", "discover", "-s", "tools/content_editor", "-p", "test_*.py"], ()),
                ("test_combat_camera_tracking", base + ["-s", "res://tests/battle_art/test_combat_camera_tracking.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_battle_effects", base + ["-s", "res://tests/battle_art/test_battle_effects.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_projectile_art", base + ["-s", "res://tests/battle_art/test_projectile_art.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_battle_locomotion", base + ["-s", "res://tests/battle_art/test_battle_locomotion.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_board_island", base + ["-s", "res://tests/battle_art/test_board_island.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("camp_roof_masks", base + ["-s", "res://tests/backgrounds/test_camp_roof_masks.gd"], ("SCRIPT ERROR", "ERROR:")),
                ("test_background_assets", base + ["-s", "res://tests/backgrounds/test_background_assets.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_background_animations", base + ["-s", "res://tests/backgrounds/test_background_animations.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("test_runner", base + ["-s", "res://tests/test_runner.gd"], ("SCRIPT ERROR", "FAIL:", *EXIT_LEAK_MESSAGES)),
            ])

        if args.native:
            native = [godot, "--path", str(project)]
            smoke = native + ["--", "--smoke-test"]
            mouse_args, keyboard_args = smoke, smoke + ["--keyboard-smoke"]
            if args.icon_size_audit_dir:
                audit_dir = args.icon_size_audit_dir.resolve()
                audit_dir.mkdir(parents=True, exist_ok=True)
                mouse_capture = audit_dir / "native-mouse.json"
                keyboard_capture = audit_dir / "native-keyboard.json"
                for capture in [mouse_capture, keyboard_capture]:
                    capture.unlink(missing_ok=True)
                mouse_args = mouse_args + [f"--icon-size-audit={mouse_capture}"]
                keyboard_args = keyboard_args + [f"--icon-size-audit={keyboard_capture}"]
            steps.extend([
                ("native_mouse", mouse_args, ("UI FAILED", "SCRIPT ERROR", "UI_SMOKE_TIMEOUT")),
                ("native_mixed_copy", native + ["-s", "res://tests/ui/test_mixed_copy_layout.gd"], ("SCRIPT ERROR", "FAIL:")),
                ("native_keyboard", keyboard_args, ("UI FAILED", "SCRIPT ERROR", "UI_SMOKE_TIMEOUT")),
            ])
            if args.icon_size_audit_dir:
                steps.append(("icon_size_report", [py, "tools/icons/report_icon_sizes.py", str(mouse_capture),
                    str(keyboard_capture), "--output", str(audit_dir / "icon-size-usage.csv")], ()))

    failed: list[str] = []
    total_t = 0.0
    gate_count = len(steps) + int(args.native)
    print(f"Running {gate_count} QA gate(s)...")
    for name, cmd, pats in steps:
        ok, dt, info = _run_step(name, cmd, pats)
        total_t += dt
        tag = "PASS" if ok else "FAIL"
        print(f"[{tag}] {name:<28} ({dt:5.1f}s)  {info.splitlines()[-1] if ok else ''}")
        if not ok:
            failed.append(name)
            for line in info.splitlines():
                print(f"       {line}")

    if args.native:
        started = time.monotonic()
        try:
            timings = _startup_timings(native)
        except (ValueError, OSError, subprocess.SubprocessError) as exc:
            failed.append("native_startup")
            print(f"[FAIL] native_startup  {exc}")
        else:
            print(f"[PASS] native_startup  {timings}")
        total_t += time.monotonic() - started
    print("-" * 72)
    if failed:
        print(f"QA FAILED: {len(failed)}/{gate_count} gate(s) failed in {total_t:.1f}s -> {', '.join(failed)}")
        return 1
    print(f"QA PASSED: {gate_count}/{gate_count} gate(s) passed in {total_t:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
