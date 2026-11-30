"""Verify the shared core and authoring suites in an isolated project."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import re

from run_qa import CHECKS, Gate, ROOT, _isolated_project, _run_gate

SUMMARY = r"^SUMMARY pass=[1-9]\d* fail=0$"
SUITES = {
    "tests/battle_core/test_point_circle.gd": None,  # Writes a structured result.
    "tests/battle_core/test_map_border.gd": r'^\{"checks":[1-9]\d*,"failures":\[\]\}$',
    "tests/battle_core/test_wall_union.gd": r'^\{"checks":[1-9]\d*,"failure_count":0,"failures":\[\]\}$',
    "tests/battle_core/test_v28_digest.gd": r"^V28_RELOCATION_DIGEST_OK .+$",
    "tests/battle_core/test_buffered_core.gd": r"^W3_BUFFERED_TESTS_OK checks=[1-9]\d* elapsed_ms=\d+$",
    "tests/battle_core/test_buffered_lifecycle.gd": r"^BUFFER_LIFECYCLE_FALLBACK_OK loading/full$",
    "tests/battle_core/test_team_integration.gd": f"^TEAM_INTEGRATION: {CHECKS}$",
    "tools/battle_lab/tests/test_lab.gd": r"^Battle lab: ([1-9]\d*)/\1 checks passed in \d+ ms$",
    "tools/battle_lab/tests/test_map_gates.gd": r"^MAP_GATES [1-9]\d* failures=\[\]$",
    "tests/battle_core/test_battle_core.gd": SUMMARY,
    "tests/battle_core/test_battle_core_boundaries.gd": f"^EDGE RESULT: {CHECKS}$",
    "tests/battle_core/test_battle_core_symmetry.gd": SUMMARY,
    "tests/battle_core/test_battle_lab_input.gd": f"^INPUT RESULT: {CHECKS}$",
    "tests/battle_core/test_battle_lab_smoke.gd": f"^LAB SMOKE RESULT: {CHECKS}$",
    "tests/pve/test_pve_core.gd": SUMMARY,
    "tests/pve/test_pve_integration.gd": f"^PVE INTEGRATION RESULT: {CHECKS}$",
    "tests/pve/test_pve_tools.gd": f"^PVE TOOLS RESULT: {CHECKS}$",
}


def _point_circle_passed(path: Path) -> bool:
    try:
        report = json.loads(path.read_text(encoding="utf-8"))
        return report["schema"] == "point_circle_w3_tests" and bool(report["checks"]) and not report["failures"]
    except (OSError, ValueError, TypeError, KeyError):
        return False


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--suite", choices=SUITES, action="append")
    parser.add_argument("--output-dir", type=Path, default=ROOT / ".local/artifacts/battle-integration")
    parser.add_argument("--qa-snapshot", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    engine = args.godot.resolve()
    if engine.name.endswith("_console.exe"):
        engine = engine.with_name(engine.name.replace("_console.exe", ".exe"))
    if not engine.is_file():
        parser.error("Godot executable does not exist")
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    results = []
    with ExitStack() as stack:
        if args.qa_snapshot:
            settings = ROOT / "override.cfg"
            if not settings.is_file() or not re.search(r'^config/custom_user_dir_name="duelist-qa-[^"]+"$',
                                                        settings.read_text(encoding="utf-8"), re.MULTILINE):
                parser.error("--qa-snapshot requires the runner's isolated user directory")
            project = ROOT
        else:
            project, _ = _isolated_project(stack, warm=True)
        base = [str(engine), "--headless", "--path", str(project)]
        if not (project / ".godot/global_script_class_cache.cfg").is_file():
            setup = _run_gate(Gate("import", base + ["--import"], True, r"\[ DONE \].*first_scan_filesystem", 300),
                              project, env, output)
            if setup["status"] == "fail":
                print("\n".join(setup["errors"]), flush=True)
                return 1
        for suite in args.suite or SUITES:
            name = Path(suite).stem
            report = output / f"{name}.json"
            report.unlink(missing_ok=True)
            print(f"RUN {suite}", flush=True)
            gate = Gate(name, base + ["--script", suite, "--", f"--out={report}"], True, SUITES[suite], 300)
            result = _run_gate(gate, project, env, output)
            if not SUITES[suite] and not _point_circle_passed(report):
                result["errors"].append("missing successful point-circle report")
                result["status"] = "fail"
            results.append(result)
            print(f"{result['status'].upper()} {name} ({result['seconds']}s)", flush=True)
            if result["status"] == "fail":
                print("\n".join(result["errors"][:8]), flush=True)
    (output / "summary.json").write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    failures = sum(item["status"] == "fail" for item in results)
    print(f"BATTLE_INTEGRATION: {len(results)} suites, {failures} failures", flush=True)
    return int(failures > 0)


if __name__ == "__main__":
    raise SystemExit(main())
