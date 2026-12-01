#!/usr/bin/env python3
"""Build and launch the exported package in a disposable project and user directory."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
from hashlib import file_digest
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
from zipfile import ZipFile

from run_qa import GODOT_VERSION, Gate, _find_godot, _isolated_project, _judge, _run_gate

TEMPLATE_SHA256 = "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"
COMPLETE = r"^RELEASE_SMOKE_COMPLETE camp=1 resources=1 save=1 reload=1$"


def _extract_template(archive: Path, directory: Path, name: str) -> Path:
    with archive.open("rb") as file:
        digest = file_digest(file, "sha256").hexdigest()
    if digest != TEMPLATE_SHA256:
        raise ValueError(f"Godot {GODOT_VERSION} export templates failed SHA-256 verification.")
    with ZipFile(archive) as source:
        template = source.extract(f"templates/{name}", directory)
    return Path(template)


def _configure(project: Path, user: Path, template: Path, index: int) -> None:
    # Export project.godot contains the test-only user directory. The tracked preset and project stay untouched.
    config = project / "project.godot"
    txt = config.read_text(encoding="utf-8")
    settings = f'config/use_custom_user_dir=true\nconfig/custom_user_dir_name="{user.name}"'
    config.write_text(txt.replace("[application]", f"[application]\n{settings}", 1), encoding="utf-8")
    (project / "override.cfg").unlink()
    config = project / "export_presets.cfg"
    before, key, after = config.read_text(encoding="utf-8").partition(f"[preset.{index}.options]")
    if not key:
        raise ValueError("Could not locate export preset options.")
    options, separator, rest = after.partition("\n[preset.")
    setting = f'custom_template/release="{template.as_posix()}"'
    if 'custom_template/release=""' in options:
        options = options.replace('custom_template/release=""', setting, 1)
    else:
        options = "\n" + setting + options
    if index == 1:
        options = f'\ncustom_template/debug="{template.as_posix()}"' + options
    after = options + separator + rest
    config.write_text(before + key + after, encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--templates", type=Path, required=True, help="Official Godot export_templates.tpz.")
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=True)
    mac = sys.platform == "darwin"
    if not mac and sys.platform != "win32":
        parser.error("Run the package smoke on Windows or macOS.")
    engine = _find_godot()
    if not subprocess.check_output([engine, "--version"], text=True).startswith(f"{GODOT_VERSION}.stable."):
        parser.error(f"Expected Godot {GODOT_VERSION} stable.")
    preset = "macOS" if mac else "Windows Desktop"
    results = []
    with ExitStack() as stack:
        project, user = _isolated_project(stack)
        template = _extract_template(args.templates.resolve(), project / ".templates",
                                     "macos.zip" if mac else "windows_release_x86_64.exe")
        _configure(project, user, template, int(mac))

        def record(row: dict) -> bool:
            results.append(row)
            (output / "summary.json").write_text(json.dumps({"preset": preset, "gates": results}, indent=2) + "\n", encoding="utf-8")
            print(f"[{row['status']}] {row['name']}: {row['summary']}", flush=True)
            for error in row["errors"][:8]:
                print(error, flush=True)
            return row["status"] == "pass"

        def run(gate: Gate) -> bool:
            return record(_run_gate(gate, project, dict(os.environ), output))

        package = project / ".build"
        package.mkdir()
        product = package / ("ExpeditionGuild.zip" if mac else "ExpeditionGuild.exe")
        base = [engine, "--headless", "--path", str(project)]
        if not run(Gate("export_budget", [sys.executable, "tools/check_export_budget.py"])):
            return 1
        if not run(Gate("package_import", base + ["--import"], True, r"\[ DONE \].*first_scan_filesystem", 300)):
            return 1
        if not run(Gate("package_export", base + ["--export-release", preset, str(product)], True, timeout=360)):
            return 1
        executable = product
        if mac:
            expanded = package / "expanded"
            subprocess.run(["ditto", "-x", "-k", str(product), str(expanded)], check=True)
            app = next(expanded.glob("*.app"))
            info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
            executable = app / "Contents/MacOS" / info["CFBundleExecutable"]
        if not executable.is_file():
            raise FileNotFoundError(f"Exported executable missing: {executable}")
        # On Windows the GUI executable writes its standard Godot log to the explicitly selected file.
        if not run(Gate("package_runtime", [str(executable), "--headless",
                    "--log-file", str(output / "package-engine.log"), "--", f"--release-smoke={user.name}"],
                    timeout=120)):
            return 1
        log_path = output / "package-engine.log"
        game_log = log_path.read_text(encoding="utf-8", errors="replace") if log_path.is_file() else ""
        errors = _judge(Gate("package_engine", [], True, COMPLETE), 0, game_log)
        if not (user / "expedition_v1.json").is_file():
            errors.append(f"Exported game did not persist a save under {user.name}.")
        return int(not record({"name": "package_engine", "status": "fail" if errors else "pass", "errors": errors,
                               "log": log_path.name, "summary": "Exported game reached camp, saved and read it back." if not errors else ""}))


if __name__ == "__main__":
    raise SystemExit(main())
