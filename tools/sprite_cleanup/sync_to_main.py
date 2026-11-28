#!/usr/bin/env python3
"""Glossary-safe incremental sync from sprite overhaul worktree -> main workspace.

Guarantees:
  1. Pre-sync Glossary Guard: verifies all 6 canonical glossary.gd job names
     (重卫 / 弓侍 / 祈师 / 术师 / 暗忍 / 统帅) exist intact in sprite_list.xlsx & character_names.gd
     so old job names can NEVER regress into the main workspace.
  2. Never touches protected historical archives (character_assets_20261026/, retired_familiars_20261111/),
     never overwrites archive/README.md (already merged), and never syncs .DS_Store/.tools/.local/.godot.
  3. Also syncs gitignored pixel_1x_20261127 raw concept masters.
  4. Runs check_asset_layout.py, verify_current.py --archive, sync_character_names.py,
     and check_glossary.py --docs in the main workspace after syncing.
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

import openpyxl

DEFAULT_SRC = Path("/Users/wangyanlin/.gemini/antigravity/worktrees/Duelist-Idle-Expedition/sprite_idle_animation_fix")
DEFAULT_DST = Path("/Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition")

PROTECTED_PREFIXES = (
    "archive/character_assets_20261026/",
    "archive/retired_familiars_20261111/",
)

CANONICAL_JOB_NAMES = {
    "Humans/Knight/Bulwark": "重卫",
    "Humans/Ranger/Marksman": "弓侍",
    "Humans/Knight/Paladin": "祈师",
    "Humans/Warlock/Sorcerer": "术师",
    "Humans/Assassin/Assassin": "暗忍",
    "Humans/Knight/Commander": "统帅",
}


def verify_glossary_guard(repo: Path) -> None:
    """Abort if any of the 6 canonical glossary job names regressed in sprite_list.xlsx or character_names.gd."""
    xlsx = repo / "docs/animation/sprite/sprite_list.xlsx"
    wb = openpyxl.load_workbook(xlsx, data_only=True)
    ws = wb["sprite list"]
    xl_map = {ws.cell(r, 6).value: ws.cell(r, 4).value for r in range(2, ws.max_row + 1)}
    cn_text = (repo / "scripts/models/character_names.gd").read_text(encoding="utf-8")

    for role_id, expected_name in CANONICAL_JOB_NAMES.items():
        actual_xl = xl_map.get(role_id)
        if actual_xl != expected_name:
            raise RuntimeError(f"GLOSSARY GUARD FAILED in {xlsx}: {role_id} is {actual_xl!r}, expected {expected_name!r}")
        if f'"{role_id}": "{expected_name}"' not in cn_text:
            raise RuntimeError(f"GLOSSARY GUARD FAILED in character_names.gd: missing {role_id} -> {expected_name}")
    print("GLOSSARY GUARD OK: all 6 canonical playable job names intact.")


def sync_worktree_to_main(src: Path, dst: Path, skip_validate: bool = False) -> tuple[int, int, int]:
    verify_glossary_guard(src)

    out = subprocess.check_output(
        ["git", "-C", str(src), "-c", "core.quotepath=false", "status", "--porcelain", "-uall"],
        text=True,
    )
    copied = deleted = 0
    for line in out.splitlines():
        if not line:
            continue
        code, rel = line[:2], line[3:]
        if " -> " in rel:
            rel = rel.split(" -> ", 1)[1]
        if rel == "archive/README.md":
            continue
        if any(rel.startswith(p) for p in PROTECTED_PREFIXES):
            raise RuntimeError(f"Refusing to touch protected archive: {rel}")
        if ".DS_Store" in rel or rel.startswith((".tools/", ".local/", ".godot/")):
            raise RuntimeError(f"Refusing to sync forbidden path: {rel}")

        sp, dp = src / rel, dst / rel
        if "D" in code and not sp.exists():
            if dp.exists() or dp.is_symlink():
                dp.unlink()
                deleted += 1
        elif sp.is_file():
            dp.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(sp, dp)
            copied += 1

    # Sync gitignored raw concept masters under pixel_1x_20261127
    concept_copied = 0
    concepts_root = src / "docs/animation/sprite/concepts"
    if concepts_root.is_dir():
        for d in sorted(concepts_root.rglob("pixel_1x_20261127")):
            if not d.is_dir():
                continue
            for f in sorted(d.rglob("*")):
                if not f.is_file() or f.name == ".DS_Store" or f.suffix in (".import", ".uid"):
                    continue
                rel = f.relative_to(src)
                dp = dst / rel
                dp.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(f, dp)
                concept_copied += 1

    print(f"SYNC COMPLETE: copied={copied}, deleted={deleted}, raw_concepts={concept_copied}")

    if not skip_validate:
        verify_glossary_guard(dst)
        checks = [
            [sys.executable, "tools/check_asset_layout.py"],
            [sys.executable, "tools/sprite_cleanup/verify_current.py", "--archive"],
            [sys.executable, "tools/sprite_cleanup/sync_character_names.py"],
            [sys.executable, "tools/check_glossary.py", "--docs"],
        ]
        for cmd in checks:
            subprocess.check_call(cmd, cwd=str(dst))
        print("MAIN WORKSPACE VALIDATIONS PASSED.")

    return copied, deleted, concept_copied


def main() -> int:
    ap = argparse.ArgumentParser(description="Glossary-safe incremental sync to main workspace")
    ap.add_argument("--src", type=Path, default=DEFAULT_SRC)
    ap.add_argument("--dst", type=Path, default=DEFAULT_DST)
    ap.add_argument("--skip-validate", action="store_true")
    args = ap.parse_args()
    sync_worktree_to_main(args.src, args.dst, skip_validate=args.skip_validate)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
