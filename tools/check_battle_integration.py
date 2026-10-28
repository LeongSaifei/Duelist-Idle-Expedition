"""Run the shared core and standalone authoring suites with isolated output."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
SUITES = (
    "tests/battle_core/test_point_circle.gd",
    "tests/battle_core/test_map_border.gd",
    "tests/battle_core/test_wall_union.gd",
    "tests/battle_core/test_v28_digest.gd",
    "tests/battle_core/test_buffered_core.gd",
    "tests/battle_core/test_buffered_lifecycle.gd",
    "tests/battle_core/test_team_integration.gd",
    "tools/battle_lab/tests/test_lab.gd",
    "tools/battle_lab/tests/test_map_gates.gd",
    "tools/battle_lab/tests/test_map_editor.gd",
    "tools/battle_lab/tests/test_map_editor_integration.gd",
    "tests/battle_core/test_battle_core.gd",
    "tests/battle_core/test_battle_core_boundaries.gd",
    "tests/battle_core/test_battle_core_symmetry.gd",
    "tests/battle_core/test_battle_lab_input.gd",
    "tests/battle_core/test_battle_lab_smoke.gd",
    "tests/pve/test_pve_core.gd",
    "tests/pve/test_pve_integration.gd",
    "tests/pve/test_pve_tools.gd",
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--suite", choices=SUITES, action="append")
    args = parser.parse_args()
    engine = Path(args.godot).resolve()
    if engine.name.endswith("_console.exe"):
        engine = engine.with_name(engine.name.replace("_console.exe", ".exe"))
    if not engine.is_file():
        parser.error("Godot executable does not exist")
    output = ROOT / ".local/artifacts/battle-integration"
    output.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    for key in ("APPDATA", "XDG_DATA_HOME"):
        directory = output / key.lower()
        directory.mkdir(exist_ok=True)
        env[key] = str(directory)
    results = []
    for suite in args.suite or SUITES:
        name = Path(suite).stem
        print(f"RUN {suite}", flush=True)
        started = time.monotonic()
        command = [str(engine), "--headless", "--path", str(ROOT), "--script", suite,
                   "--", f"--out={output / (name + '.json')}"]
        try:
            run = subprocess.run(command, cwd=ROOT, env=env, capture_output=True,
                                 text=True, encoding="utf-8", errors="replace", timeout=300)
            log = run.stdout + run.stderr
            passed = run.returncode == 0 and "ERROR:" not in log
        except subprocess.TimeoutExpired as error:
            log = f"TIMEOUT after {error.timeout} seconds"
            passed = False
        (output / (name + ".log")).write_text(log, encoding="utf-8")
        results.append({"suite": suite, "passed": passed,
                        "seconds": round(time.monotonic() - started, 2)})
        print(f"{'PASS' if passed else 'FAIL'} {name} ({results[-1]['seconds']}s)", flush=True)
        if not passed:
            print(log[-6000:], flush=True)
    (output / "summary.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    failures = sum(not item["passed"] for item in results)
    print(f"BATTLE_INTEGRATION: {len(results)} suites, {failures} failures", flush=True)
    return int(failures > 0)


if __name__ == "__main__":
    raise SystemExit(main())
