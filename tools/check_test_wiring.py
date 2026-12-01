#!/usr/bin/env python3
"""Ensure every test file in the repository is wired into QA or explicitly registered.

Prevents "orphan tests" (written once and never executed by CI or local QA).
Checks:
  - tests/**/test_*.gd
  - tools/**/test_*.py
  - .agents/**/test_*.py
"""
from __future__ import annotations

import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]


def check_test_wiring(root: Path = ROOT) -> tuple[list[str], dict[str, int]]:
    errors: list[str] = []
    registry_path = root / "tests" / "test_registry.json"
    registry: dict[str, list[str]] = {}
    if not registry_path.is_file():
        errors.append("Missing tests/test_registry.json")
    else:
        raw = json.loads(registry_path.read_text(encoding="utf-8"))
        for bucket in ("native", "manual_bench"):
            entries = raw.get(bucket, [])
            if isinstance(entries, list):
                registry[bucket] = [str(x) for x in entries]
                for rel in registry[bucket]:
                    if not (root / rel).is_file():
                        errors.append(f"tests/test_registry.json:{bucket} references missing file '{rel}'")

    registered_set = set(registry.get("native", [])) | set(registry.get("manual_bench", []))

    wired_sources = "\n".join(
        (root / p).read_text(encoding="utf-8")
        for p in ("tools/run_qa.py", "tests/test_runner.gd", "tools/check_battle_integration.py")
        if (root / p).is_file()
    )

    gd_tests = sorted(p.relative_to(root).as_posix() for p in (root / "tests").rglob("test_*.gd"))
    for rel in gd_tests:
        sub = rel.removeprefix("tests/")
        stem = Path(rel).stem
        if rel in registered_set or sub in wired_sources or stem in wired_sources:
            continue
        errors.append(
            f"Unwired GDScript test '{rel}': wire into tools/run_qa.py, tests/test_runner.gd, "
            f"or register under native/manual_bench in tests/test_registry.json"
        )

    py_tests = sorted(p.relative_to(root).as_posix() for p in (root / "tools").rglob("test_*.py"))
    agents_dir = root / ".agents"
    if agents_dir.is_dir():
        py_tests.extend(sorted(p.relative_to(root).as_posix() for p in agents_dir.rglob("test_*.py")))

    # Directories discovered wholesale via `unittest discover -s <dir>` in run_qa.py
    discovered_dirs: list[str] = []
    for folder in ("tools/content_editor", "tools/sprite_cleanup/tests", "tools/sprite_cleanup", ".agents/skills/sprite-forge/scripts"):
        if f'"{folder}"' in wired_sources:
            discovered_dirs.append(folder + "/")

    for rel in py_tests:
        name = Path(rel).name
        if name in wired_sources or any(rel.startswith(d) for d in discovered_dirs):
            continue
        errors.append(
            f"Unwired Python test '{rel}': add to tools/run_qa.py _static_gates() so CI executes it"
        )

    stats = {
        "gd_tests": len(gd_tests),
        "py_tests": len(py_tests),
        "registered_non_headless": len(registered_set),
    }
    return errors, stats


def main() -> int:
    errors, stats = check_test_wiring(ROOT)
    if errors:
        print(f"TEST WIRING FAILED ({len(errors)} unwired/invalid test(s)):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1
    print(
        f"TEST WIRING OK: {stats['gd_tests']} GDScript tests and {stats['py_tests']} Python tests "
        f"accounted for ({stats['registered_non_headless']} native/bench registered, 0 orphans)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
