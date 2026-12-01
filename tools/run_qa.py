#!/usr/bin/env python3
"""Run the same repository, Godot and desktop checks locally and in CI."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
GODOT_VERSION = "4.7.2"
ENGINE_ERROR = re.compile(
    r"^\s*(?:(?:USER |SCRIPT |SHADER )?ERROR:|FAIL:|UI_SMOKE_TIMEOUT:)"
    r"|UID duplicate|were leaked at exit|was leaked at exit|resources? still in use at exit"
    r"|RIDs? of type|RID allocations of type|Attempting to parent and popup a dialog that already has a parent",
    re.MULTILINE | re.IGNORECASE,
)
ANSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
CHECKS = r"[1-9]\d* checks, 0 failures"
ARTIFACT_PATHS = (
    ".local", ".tools", ".godot", "build", "artifacts", "outputs",
    ":(top,exclude).local/.gdignore", ":(top,exclude)artifacts/.gdignore", ":(top,exclude)outputs/.gdignore",
    *(f":(icase,glob)**/ExpeditionGuild*.{suffix}" for suffix in ("exe", "msi", "zip", "dmg", "pck")),
)


@dataclass(frozen=True)
class Gate:
    name: str
    command: list[str]
    engine: bool = False
    completion: str | None = None
    timeout: int = 180


def _find_godot() -> str:
    candidate = os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
    if not candidate and sys.platform == "darwin":
        candidate = "/Applications/Godot.app/Contents/MacOS/Godot"
    if not candidate or not Path(candidate).is_file():
        raise FileNotFoundError("Godot not found. Set GODOT_BIN to the Godot executable.")
    return str(Path(candidate).resolve())


def _user_data_home() -> Path:
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support"
    if os.name == "nt":
        return Path(os.environ["APPDATA"])
    return Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")


def _isolated_project(stack: ExitStack, *, warm: bool = False) -> tuple[Path, Path]:
    """Copy inputs to a temporary project and give it a unique user://."""
    data_home = _user_data_home()
    data_home.mkdir(parents=True, exist_ok=True)
    user = Path(stack.enter_context(tempfile.TemporaryDirectory(prefix="duelist-qa-", dir=data_home)))
    project = Path(stack.enter_context(tempfile.TemporaryDirectory(prefix="duelist-project-")))
    for source in ROOT.iterdir():
        if source.name == "override.cfg" or (source.name.startswith(".") and not (warm and source.name == ".godot")):
            continue
        if source.is_dir():
            shutil.copytree(source, project / source.name, ignore=shutil.ignore_patterns("__pycache__", ".DS_Store"))
        else:
            shutil.copy2(source, project / source.name)
    (project / "override.cfg").write_text(
        '[application]\nconfig/use_custom_user_dir=true\n'
        f'config/custom_user_dir_name="{user.name}"\n', encoding="utf-8"
    )
    return project, user


def _judge(gate: Gate, code: int, log: str) -> list[str]:
    plain = ANSI.sub("", log)
    errors = [f"exit status {code}"] if code else []
    if gate.engine:
        errors.extend(line.strip() for line in plain.splitlines() if ENGINE_ERROR.search(line))
    if gate.completion and not re.search(gate.completion, plain, re.MULTILINE):
        errors.append(f"missing successful completion matching {gate.completion}")
    return errors


def _run_gate(gate: Gate, cwd: Path, env: dict[str, str], output: Path) -> dict:
    started = time.monotonic()
    log_path = output / f"{gate.name}.log"
    with log_path.open("wb") as raw:
        try:
            proc = subprocess.run(gate.command, cwd=cwd, env=env, stdout=raw, stderr=subprocess.STDOUT,
                                  timeout=gate.timeout)
            code = proc.returncode
            problem = None
        except subprocess.TimeoutExpired:
            code, problem = None, f"timed out after {gate.timeout}s"
        except OSError as exc:
            code, problem = None, str(exc)
    log = log_path.read_text(encoding="utf-8", errors="replace")
    errors = [problem] if problem else _judge(gate, code, log)
    plain = ANSI.sub("", log)
    match = re.search(gate.completion, plain, re.MULTILINE) if gate.completion else None
    summary = match[0].strip() if match else next((line for line in reversed(plain.splitlines()) if line.strip()), "")
    return {"name": gate.name, "status": "fail" if errors else "pass",
            "seconds": round(time.monotonic() - started, 2), "exit_code": code,
            "errors": errors, "log": log_path.name, "summary": summary}


def _static_gates() -> list[Gate]:
    py = sys.executable
    return [
        Gate("qa_contract_tests", _unittest("tools", "test_run_qa.py")),
        Gate("asset_layout", [py, "tools/check_asset_layout.py"]),
        Gate("character_names", [py, "tools/check_characters.py"]),
        Gate("glossary", [py, "tools/check_glossary.py", "--docs"]),
        Gate("docs_health", [py, "tools/check_docs_health.py", "--check-generated"]),
        Gate("docs_health_tests", _unittest("tools", "test_docs_health.py")),
        Gate("engineering_standards", [py, "tools/check_engineering_standards.py"]),
        Gate("ratchet_monotonic", [py, "tools/check_ratchet_monotonic.py"]),
        Gate("export_budget", [py, "tools/check_export_budget.py"]),
        Gate("content_pipeline", [py, "tools/check_content_pipeline.py"]),
        Gate("p2_gate_tests", _unittest("tools", "test_p2_gates.py")),
        Gate("tooltip_policy", [py, "tools/check_tooltip_policy.py"]),
        Gate("icon_registration_tests", _unittest("tools", "test_asset_layout.py")),
        Gate("glossary_tests", _unittest("tools", "test_glossary_markdown.py")),
        Gate("sprite_archive_tests", _unittest("tools/sprite_cleanup", "test_archive.py")),
        Gate("sprite_archive", [py, "tools/sprite_cleanup/verify_current.py", "--archive"]),
    ]


def _unittest(folder: str, pattern: str = "test_*.py") -> list[str]:
    return [sys.executable, "-m", "unittest", "discover", "-s", folder, "-p", pattern]


def _runtime_gates(base: list[str], engine: str, full: bool, output: Path) -> list[Gate]:
    suites = (
        ("mixed_copy_layout", "ui/test_mixed_copy_layout", f"MIXED_COPY_LAYOUT: {CHECKS}$"),
        ("test_font_coverage", "ui/test_font_coverage", rf"FONT_COVERAGE: {CHECKS} \(.+\)$"),
        ("test_core_services", "architecture/test_core_services", r"CORE_SERVICES_TEST_COMPLETE checks=[1-9]\d* failures=0$"),
        ("test_perf_budget", "architecture/test_perf_budget", r"PERF_BUDGET_COMPLETE checks=[1-9]\d* failures=0$"),
        ("test_expedition_dual_roster", "gameplay/test_expedition_dual_roster", f"RESULT: {CHECKS}$"),
        ("test_settings_redesign", "ui/test_settings_redesign", f"RESULT: {CHECKS} \\(headless\\)$"),
        ("test_offline_receipt", "ui/test_offline_receipt", f"OFFLINE_RECEIPT: {CHECKS} \\(headless\\)$"),
        ("test_camp_management_ui", "ui/test_camp_management_ui", f"CAMP_MANAGEMENT_UI: {CHECKS} \\(headless\\)$"),
    )
    extended = (
        ("test_combat_camera_tracking", "battle_art/test_combat_camera_tracking", r"COMBAT_CAMERA_TRACKING_RESULT failures=0$"),
        ("test_battle_effects", "battle_art/test_battle_effects", r"BATTLE_EFFECTS_RESULT failures=0$"),
        ("test_actor_animation_v2", "battle_art/test_actor_animation_v2", f"ANIMATION_V2_RESULT: {CHECKS}$"),
        ("test_impact_vfx_polish", "battle_art/test_impact_vfx_polish", f"IMPACT_VFX_POLISH_RESULT: {CHECKS}$"),
        ("test_combat_vfx_3_0", "battle_art/test_combat_vfx_3_0", f"COMBAT_VFX_3_0_RESULT: {CHECKS}$"),
        ("test_projectile_art", "battle_art/test_projectile_art", r"PROJECTILE_ART_RESULT .* failures=0$"),
        ("test_battle_locomotion", "battle_art/test_battle_locomotion", f"RESULT: {CHECKS}$"),
        ("test_board_island", "battle_art/test_board_island", f"RESULT: {CHECKS}$"),
        ("camp_roof_masks", "backgrounds/test_camp_roof_masks", r"CAMP_ROOF_MASKS_COMPLETE levels=[1-9]\d*$"),
        ("test_background_assets", "backgrounds/test_background_assets", r"BACKGROUND_ASSET_TEST_COMPLETE distinct_props=[1-9]\d*$"),
        ("test_background_animations", "backgrounds/test_background_animations", r"BACKGROUND_ANIMATION_TEST_COMPLETE .* motion=true$"),
        ("character_gallery", "sprites/test_gallery", f"GALLERY: {CHECKS}$"),
        ("test_runner", "test_runner", f"RESULT: {CHECKS}$"),
    )
    gates = [Gate(name, base + ["--script", f"res://tests/{script}.gd"], True, f"^{marker}",
                  600 if name == "test_runner" else 180)
             for name, script, marker in suites + (extended if full else ())]
    if full:
        gates.extend([
            Gate("content_editor_tests", _unittest("tools/content_editor")),
            Gate("battle_integration", [sys.executable, "tools/check_battle_integration.py", "--godot", engine,
                 "--qa-snapshot", "--output-dir", str(output / "battle-integration")], completion=r"^BATTLE_INTEGRATION: [1-9]\d* suites, 0 failures$", timeout=600),
        ])
    return gates


def _desktop_gates(base: list[str], audit_dir: Path | None) -> list[Gate]:
    smoke = base + ["--", "--smoke-test"]
    gates = []
    for mode, extra, sentinel in (("mouse", [], "native_mouse"), ("keyboard", ["--keyboard-smoke"], "keyboard")):
        command = smoke + extra
        if audit_dir:
            capture = audit_dir / f"native-{mode}.json"
            capture.unlink(missing_ok=True)
            command += [f"--icon-size-audit={capture}"]
        gates.append(Gate(f"native_{mode}", command, True,
            rf"^UI_SMOKE_COMPLETE input={sentinel} checks=[1-9]\d* failures=0$", 330))
    gates.append(Gate("native_mixed_copy", base + ["--script", "res://tests/ui/test_mixed_copy_layout.gd"],
                      True, f"^MIXED_COPY_LAYOUT: {CHECKS}$"))
    for index in range(1, 4):
        gates.append(Gate(f"native_startup_{index}", base + ["--script", "res://tests/ui/benchmark_startup.gd"],
                          True, r"^STARTUP_TIMINGS \{.+\}$", 90))
    if audit_dir:
        gates.append(Gate("icon_size_report", [sys.executable, "tools/icons/report_icon_sizes.py",
            str(audit_dir / "native-mouse.json"), str(audit_dir / "native-keyboard.json"),
            "--output", str(audit_dir / "icon-size-usage.csv")]))
    return gates


def _write_receipt(results: list[dict], output: Path, environment: dict, failed: list[str]) -> Path:
    observed = len([row for row in results if row["status"] == "pass"])
    status = "FAILED" if failed else "PASSED"
    lines = [
        f"# QA Delivery Receipt ({status}: {observed}/{len(results)})",
        "",
        f"- **Branch**: `{environment.get('branch', 'unknown')}`",
        f"- **Commit**: `{environment.get('revision', 'unknown')[:12]}` ({'dirty' if environment.get('dirty') else 'clean'})",
        f"- **Platform / Python**: `{environment.get('platform', '')}` / `{environment.get('python', '')}`",
    ]
    if environment.get("godot"):
        lines.append(f"- **Godot**: `{environment['godot']}`")
    ratchet_path = ROOT / "tools" / "standards_ratchet.json"
    if ratchet_path.is_file():
        ratchet = json.loads(ratchet_path.read_text(encoding="utf-8"))
        lines.append(
            f"- **Ratchet**: `>2000L={ratchet.get('max_large_script_count')}`, "
            f"`model_preload={ratchet.get('views_model_preload_max')}`, "
            f"`deep_path={ratchet.get('views_deep_node_path_max')}`, "
            f"`StyleBoxFlat={ratchet.get('views_stylebox_flat_new_max')}`, "
            f"`tween={ratchet.get('views_bare_create_tween_max')}`, "
            f"`theme_override={ratchet.get('views_theme_override_max')}`"
        )
    lines.extend(["", "| Gate | Status | Time | Summary |", "| --- | --- | ---: | --- |"])
    for row in results:
        summary = str(row.get("summary", "")).replace("|", "\\|")
        lines.append(f"| `{row['name']}` | **{row['status'].upper()}** | {row.get('seconds', 0):.1f}s | {summary} |")
    receipt_path = output / "receipt.md"
    receipt_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return receipt_path


def _result_summary(results: list[dict], output: Path, environment: dict) -> int:
    failed = [row["name"] for row in results if row["status"] == "fail"]
    (output / "summary.json").write_text(json.dumps({"environment": environment, "gates": results},
                                                    indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    receipt_path = _write_receipt(results, output, environment, failed)
    startup = [row for row in results if row["name"].startswith("native_startup_") and row["status"] == "pass"]
    if len(startup) == 3:
        samples = [json.loads(row["summary"].split("STARTUP_TIMINGS ", 1)[1]) for row in startup]
        print("Startup medians: " + ", ".join(f"{key}={statistics.median(s[key] for s in samples):.0f} ms"
                                              for key in samples[0]))
    observed = len([row for row in results if row["status"] == "pass"])
    print(f"QA {'FAILED' if failed else 'PASSED'}: {observed}/{len(results)} passed. Logs: {output}", flush=True)
    print(f"Receipt: {receipt_path}", flush=True)
    if failed:
        print("Failed: " + ", ".join(failed), flush=True)
    return int(bool(failed))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument("--static", action="store_true", help="Run only repository checks.")
    scope.add_argument("--runtime-only", action="store_true", help="Run Godot checks without the static checks.")
    parser.add_argument("--full", action="store_true", help="Run the complete suite from a cold import.")
    parser.add_argument("--native", action="store_true", help="Also run native mouse, keyboard and startup checks.")
    parser.add_argument("--gate", action="append", help="Run a named gate and its import prerequisite. Repeat to add more.")
    parser.add_argument("--output-dir", type=Path, help="Directory for raw logs, screenshots and summary.json.")
    parser.add_argument("--icon-size-audit-dir", type=Path, help="Write icon captures and the combined CSV here when the icon reporter is installed.")
    args = parser.parse_args()
    audit = args.icon_size_audit_dir
    if (args.static and (args.full or args.native)) or (audit and not args.native):
        parser.error("static, full and native flags are incompatible in that combination")
    if audit:
        if not (ROOT / "tools/icons/report_icon_sizes.py").is_file():
            parser.error("the icon size reporter is not installed in this checkout")
        audit = audit.resolve()
        audit.mkdir(parents=True, exist_ok=True)
    output = args.output_dir.resolve() if args.output_dir else ROOT / ".local/artifacts/qa"
    output.mkdir(parents=True, exist_ok=True)
    if not args.output_dir:
        output = Path(tempfile.mkdtemp(prefix="run-", dir=output))
    env = dict(os.environ)
    branch = subprocess.check_output(["git", "rev-parse", "--abbrev-ref", "HEAD"], cwd=ROOT, text=True).strip()
    dirty = bool(subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT, text=True).strip())
    context = {"platform": sys.platform, "python": sys.version.split()[0],
               "branch": branch, "dirty": dirty,
               "revision": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()}
    results: list[dict] = []

    def run(gate: Gate, cwd: Path = ROOT) -> bool:
        row = _run_gate(gate, cwd, env, output)
        results.append(row)
        print(f"[{row['status'].upper()}] {gate.name:<28} ({row['seconds']:5.1f}s) {row['summary']}", flush=True)
        for error in row["errors"][:8]:
            print(f"       {error}", flush=True)
        return row["status"] == "pass"

    static = _static_gates()
    if (not args.gate and not args.runtime_only) or "tracked_artifacts" in (args.gate or []):
        found = subprocess.check_output(["git", "ls-files", "--", *ARTIFACT_PATHS], cwd=ROOT, text=True)
        row = {"name": "tracked_artifacts", "status": "fail" if found else "pass",
               "seconds": 0, "errors": found.splitlines(), "log": "tracked_artifacts.log"}
        (output / row["log"]).write_text(found, encoding="utf-8")
        results.append(row)
        print(f"[{row['status'].upper()}] tracked_artifacts", flush=True)
    static_names = {gate.name for gate in static} | {"tracked_artifacts"}
    requested = set(args.gate or [])
    for gate in static:
        if (not requested and not args.runtime_only) or gate.name in requested:
            run(gate)
    if args.static or requested and requested <= static_names:
        if requested - static_names:
            parser.error(f"unknown static gate: {', '.join(sorted(requested - static_names))}")
        return _result_summary(results, output, context)

    try:
        engine = _find_godot()
        env["GODOT_BIN"] = engine
    except OSError as exc:
        parser.error(str(exc))
    version_gate = Gate("godot_version", [engine, "--version"], completion=rf"^{re.escape(GODOT_VERSION)}\.stable\..+$")
    if not run(version_gate):
        return _result_summary(results, output, context)
    context["godot"] = results[-1]["summary"]
    with ExitStack() as stack:
        cold = args.full or "godot_import_uid" in requested
        project, _ = _isolated_project(stack, warm=not cold)
        base = [engine, "--headless", "--path", str(project)]
        gates = _runtime_gates(base, engine, args.full or bool(requested), output)
        if args.native or any(name.startswith("native_") for name in requested):
            gates += _desktop_gates([engine, "--path", str(project)], audit)
        known = static_names | {gate.name for gate in gates} | {"godot_version", "godot_import_uid"}
        if requested - known:
            parser.error(f"unknown gate: {', '.join(sorted(requested - known))}")
        if cold or not (project / ".godot/global_script_class_cache.cfg").is_file():
            imported = run(Gate("godot_import_uid", base + ["--import"], True,
                                r"\[ DONE \].*first_scan_filesystem", 300), project)
            if not imported:
                return _result_summary(results, output, context)
        # Shell-independent Python tools and Godot share the same snapshot and user directory.
        for gate in gates:
            if not requested or gate.name in requested:
                run(gate, project)
        artifacts = project / ".local/artifacts"
        if artifacts.is_dir():
            shutil.copytree(artifacts, output / "desktop", dirs_exist_ok=True)
    return _result_summary(results, output, context)


if __name__ == "__main__":
    sys.exit(main())
