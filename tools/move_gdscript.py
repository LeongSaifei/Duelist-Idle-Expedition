#!/usr/bin/env python3
"""Atomic GDScript / tool-script mover with paired .uid preservation and repo-wide path rewriting.

Moves one or more files (and their sibling .uid files when present) via `git mv`,
then deterministically rewrites every static `res://<old>` and `<old>` reference
across scripts, scenes, resources, tests, tools, docs, and JSON registries.

Usage:
  python3 tools/move_gdscript.py scripts/a.gd scripts/sub/a.gd [--dry-run]
  python3 tools/move_gdscript.py --map moves.json [--dry-run]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

SCAN_ROOTS = (
    "scripts",
    "scenes",
    "tests",
    "tools",
    "assets",
    "docs",
    "addons",
    ".github",
    ".githooks",
    ".codex",
    ".agents",
    ".cursor",
)
ROOT_TEXT_FILES = ("AGENTS.md", "README.md", "CLAUDE.md", "project.godot", "export_presets.cfg")
TEXT_SUFFIXES = {
    ".gd", ".tscn", ".tres", ".gdshader", ".py", ".json", ".md", ".yml", ".yaml",
    ".toml", ".cfg", ".godot", ".mdc", ".txt", ".sh", ".ps1", ".js", ".css", ".html",
}
SKIP_DIRS = {".git", ".godot", ".local", ".tools", "archive", "outputs", "artifacts", "__pycache__"}


def _iter_rewrite_targets(root: Path) -> list[Path]:
    targets: list[Path] = []
    for name in ROOT_TEXT_FILES:
        p = root / name
        if p.is_file():
            targets.append(p)
    for folder in SCAN_ROOTS:
        base = root / folder
        if not base.is_dir():
            continue
        for p in sorted(base.rglob("*")):
            if not p.is_file():
                continue
            if any(part in SKIP_DIRS for part in p.relative_to(root).parts):
                continue
            if p.suffix in TEXT_SUFFIXES or p.parent.name == ".githooks":
                targets.append(p)
    return targets


def _git_or_shutil_move(root: Path, src: Path, dst: Path, *, use_git: bool) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    if use_git:
        proc = subprocess.run(
            ["git", "mv", src.relative_to(root).as_posix(), dst.relative_to(root).as_posix()],
            cwd=root,
            capture_output=True,
            text=True,
        )
        if proc.returncode == 0:
            return
        # Fallback to shutil.move for untracked files
        if "not under version control" not in proc.stderr:
            raise RuntimeError(f"git mv failed ({src} -> {dst}): {proc.stderr.strip()}")
    shutil.move(str(src), str(dst))


def apply_moves(
    mapping: dict[str, str],
    *,
    root: Path = ROOT,
    dry_run: bool = False,
    use_git: bool = True,
) -> tuple[int, int]:
    """Move all files in mapping (+ paired .uid) and rewrite repo references.

    Returns (moved_files_count, rewritten_files_count).
    """
    normalized: dict[str, str] = {}
    for raw_src, raw_dst in mapping.items():
        s = raw_src.strip().removeprefix("res://").lstrip("./")
        d = raw_dst.strip().removeprefix("res://").lstrip("./")
        if s == d:
            continue
        if not (root / s).is_file():
            raise FileNotFoundError(f"Source file not found: {s}")
        if (root / d).exists():
            raise FileExistsError(f"Destination already exists: {d}")
        normalized[s] = d

    if not normalized:
        return 0, 0

    moved = 0
    if not dry_run:
        for src_rel, dst_rel in normalized.items():
            src = root / src_rel
            dst = root / dst_rel
            _git_or_shutil_move(root, src, dst, use_git=use_git)
            moved += 1
            uid_src = Path(f"{src}.uid")
            if uid_src.is_file():
                _git_or_shutil_move(root, uid_src, Path(f"{dst}.uid"), use_git=use_git)
    else:
        moved = len(normalized)

    # Build compiled regex matching any moved repo-relative path at non-identifier boundaries.
    ordered_keys = sorted(normalized.keys(), key=len, reverse=True)
    alt = "|".join(re.escape(k) for k in ordered_keys)
    path_re = re.compile(rf"(?<![A-Za-z0-9_.-])({alt})(?![A-Za-z0-9_.-])")

    # Also handle run_qa.py short test keys for tests/**/*.gd (e.g. "ui/test_foo" -> "ui/camp/test_foo")
    short_test_map: dict[str, str] = {}
    for s, d in normalized.items():
        if s.startswith("tests/") and s.endswith(".gd") and d.startswith("tests/") and d.endswith(".gd"):
            short_test_map[s[len("tests/"):-3]] = d[len("tests/"):-3]
    short_re = None
    if short_test_map:
        short_keys = sorted(short_test_map.keys(), key=len, reverse=True)
        short_alt = "|".join(re.escape(k) for k in short_keys)
        short_re = re.compile(rf'(?<=")(?:{short_alt})(?=")')

    rewritten = 0
    for target in _iter_rewrite_targets(root):
        try:
            original = target.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        updated = path_re.sub(lambda m: normalized[m.group(1)], original)
        if short_re is not None and target.relative_to(root).as_posix() == "tools/run_qa.py":
            updated = short_re.sub(lambda m: short_test_map[m.group(0)], updated)
        if updated != original:
            rewritten += 1
            if not dry_run:
                target.write_text(updated, encoding="utf-8")

    return moved, rewritten


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--map", type=Path, help="JSON file mapping old_rel -> new_rel.")
    parser.add_argument("--dry-run", action="store_true", help="Preview move & rewrite counts without modifying files.")
    parser.add_argument("--no-git", action="store_true", help="Use shutil.move instead of git mv.")
    parser.add_argument("paths", nargs="*", help="Single move: <old_rel> <new_rel>.")
    args = parser.parse_args(argv)

    if args.map:
        mapping = json.loads(args.map.read_text(encoding="utf-8"))
        if not isinstance(mapping, dict):
            parser.error("--map JSON must be an object mapping old_rel -> new_rel")
    elif len(args.paths) == 2:
        mapping = {args.paths[0]: args.paths[1]}
    else:
        parser.error("Provide either --map <file.json> or <old_rel> <new_rel>")

    moved, rewritten = apply_moves(mapping, root=ROOT, dry_run=args.dry_run, use_git=not args.no_git)
    mode = "DRY-RUN" if args.dry_run else "MOVED"
    print(f"MOVE GDSCRIPT {mode}: {moved} script(s) moved (+ paired .uid), {rewritten} file(s) rewritten.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
