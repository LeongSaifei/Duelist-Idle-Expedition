#!/usr/bin/env python3
"""Configure repository-shared git hooks (.githooks/) for all worktrees.

Usage:
  python3 tools/install_hooks.py
"""
from __future__ import annotations

import os
from pathlib import Path
import stat
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
HOOKS_DIR = ROOT / ".githooks"


def main() -> int:
    if not HOOKS_DIR.is_dir():
        print(f"ERROR: missing {HOOKS_DIR}")
        return 1
    for hook in sorted(HOOKS_DIR.iterdir()):
        if hook.is_file():
            mode = hook.stat().st_mode
            hook.chmod(mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    proc = subprocess.run(["git", "config", "core.hooksPath", ".githooks"], cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != 0:
        print(f"ERROR: git config core.hooksPath failed: {proc.stderr.strip()}")
        return proc.returncode
    active = subprocess.check_output(["git", "config", "--get", "core.hooksPath"], cwd=ROOT, text=True).strip()
    blame_note = ""
    if (ROOT / ".git-blame-ignore-revs").is_file():
        subprocess.run(
            ["git", "config", "blame.ignoreRevsFile", ".git-blame-ignore-revs"],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        blame_note = "; blame.ignoreRevsFile=.git-blame-ignore-revs"
    print(f"GIT HOOKS INSTALLED: core.hooksPath={active} (shared across main repo & all worktrees{blame_note})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
