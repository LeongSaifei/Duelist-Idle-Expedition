#!/usr/bin/env python3
"""Ensure tools/standards_ratchet.json never moves backwards (strictly monotonic).

Compares the target ratchet JSON (working tree or --staged index) against a base
git revision (default: origin/main, origin/codex/fix-issues-25-29, or HEAD).
Any increase in a numeric cap or newly introduced oversized script fails with
exit code 1 so neither humans nor AI agents can silently relax standards.

Usage:
  python3 tools/check_ratchet_monotonic.py
  python3 tools/check_ratchet_monotonic.py --staged
  python3 tools/check_ratchet_monotonic.py --base origin/main
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
RATCHET_REL = "tools/standards_ratchet.json"
RATCHET_PATH = ROOT / RATCHET_REL

NUMERIC_CAPS = (
    "max_large_script_count",
    "views_stylebox_flat_new_max",
    "views_bare_create_tween_max",
    "views_model_preload_max",
    "views_deep_node_path_max",
    "views_theme_override_max",
    "views_hardcoded_cjk_max",
    "scripts_untyped_params_max",
    "scripts_untyped_return_max",
)


def compare_ratchets(base: dict, candidate: dict) -> list[str]:
    """Return errors if any ratchet cap in `candidate` is looser than `base`."""
    errors: list[str] = []
    for key in NUMERIC_CAPS:
        if key in base:
            if key not in candidate:
                errors.append(f"Ratchet key removed: {key} (base={base[key]})")
            elif int(candidate[key]) > int(base[key]):
                errors.append(
                    f"Ratchet cap increased: {key} {base[key]} -> {candidate[key]} (ratchets may only stay flat or decrease)"
                )

    base_large: dict = base.get("large_scripts_max_lines", {})
    cand_large: dict = candidate.get("large_scripts_max_lines", {})
    for rel, limit in cand_large.items():
        if rel not in base_large:
            errors.append(f"New oversized script added to ratchet: {rel} ({limit}L)")
        elif int(limit) > int(base_large[rel]):
            errors.append(f"Oversized script cap increased: {rel} {base_large[rel]}L -> {limit}L")

    base_hubs: dict = base.get("core_hubs_max_lines", {})
    cand_hubs: dict = candidate.get("core_hubs_max_lines", {})
    cand_hubs_by_name = {Path(k).name: (k, v) for k, v in cand_hubs.items()}
    for rel, base_limit in base_hubs.items():
        if rel in cand_hubs:
            if int(cand_hubs[rel]) > int(base_limit):
                errors.append(f"Core hub cap increased: {rel} {base_limit}L -> {cand_hubs[rel]}L")
        elif Path(rel).name in cand_hubs_by_name:
            new_rel, new_limit = cand_hubs_by_name[Path(rel).name]
            if int(new_limit) > int(base_limit):
                errors.append(f"Moved core hub cap increased: {rel} -> {new_rel} {base_limit}L -> {new_limit}L")
        else:
            errors.append(f"Tracked core hub removed from ratchet: {rel}")

    base_1500: dict = base.get("large_scripts_1500_max_lines", {})
    cand_1500: dict = candidate.get("large_scripts_1500_max_lines", {})
    if base_1500:
        base_1500_by_name = {Path(k).name: (k, v) for k, v in base_1500.items()}
        for rel, limit in cand_1500.items():
            if rel in base_1500:
                if int(limit) > int(base_1500[rel]):
                    errors.append(f">1500L script cap increased: {rel} {base_1500[rel]}L -> {limit}L")
            elif Path(rel).name in base_1500_by_name:
                old_rel, old_limit = base_1500_by_name[Path(rel).name]
                if int(limit) > int(old_limit):
                    errors.append(f"Moved >1500L script cap increased: {old_rel} -> {rel} {old_limit}L -> {limit}L")
            else:
                errors.append(f"New >1500L script added to ratchet: {rel} ({limit}L)")

    base_dirs: dict = base.get("code_dir_max_files", {})
    cand_dirs: dict = candidate.get("code_dir_max_files", {})
    if base_dirs:
        for rel, limit in cand_dirs.items():
            if rel not in base_dirs:
                errors.append(f"New overcrowded directory (>24 files) added to ratchet: {rel} ({limit} files)")
            elif int(limit) > int(base_dirs[rel]):
                errors.append(f"Overcrowded directory cap increased: {rel} {base_dirs[rel]} -> {limit}")

    return errors


def _git_show_json(spec: str) -> dict | None:
    proc = subprocess.run(["git", "show", spec], cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != 0 or not proc.stdout.strip():
        return None
    return json.loads(proc.stdout)


def _resolve_base_ref(explicit: str | None) -> str:
    if explicit:
        return explicit
    gh_base = os.environ.get("GITHUB_BASE_REF", "").strip()
    if gh_base:
        for candidate in (f"origin/{gh_base}", gh_base):
            if subprocess.run(["git", "rev-parse", "--verify", "--quiet", candidate], cwd=ROOT).returncode == 0:
                return candidate
    return "HEAD"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", help="Git ref to compare against (default: GITHUB_BASE_REF or HEAD).")
    parser.add_argument("--staged", action="store_true", help="Read candidate ratchet from git index (:0) instead of working tree.")
    args = parser.parse_args(argv)

    base_ref = _resolve_base_ref(args.base)
    merge_base = base_ref
    if base_ref != "HEAD":
        mb = subprocess.run(["git", "merge-base", base_ref, "HEAD"], cwd=ROOT, capture_output=True, text=True)
        if mb.returncode == 0 and mb.stdout.strip():
            merge_base = mb.stdout.strip()

    base_data = _git_show_json(f"{merge_base}:{RATCHET_REL}")
    if base_data is None:
        print(f"RATCHET MONOTONIC OK: no baseline in {base_ref} yet (initial introduction).")
        return 0

    if args.staged:
        cand_data = _git_show_json(f":{RATCHET_REL}")
        if cand_data is None:
            print(f"RATCHET MONOTONIC FAILED: {RATCHET_REL} missing from staged index.")
            return 1
    else:
        if not RATCHET_PATH.is_file():
            print(f"RATCHET MONOTONIC FAILED: {RATCHET_REL} missing from working tree.")
            return 1
        cand_data = json.loads(RATCHET_PATH.read_text(encoding="utf-8"))

    errors = compare_ratchets(base_data, cand_data)
    if errors:
        print(f"RATCHET MONOTONIC FAILED vs {base_ref} ({len(errors)} issue(s)):")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(f"RATCHET MONOTONIC OK: {RATCHET_REL} is non-increasing vs {base_ref}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
