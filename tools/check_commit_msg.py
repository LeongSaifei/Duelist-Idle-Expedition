#!/usr/bin/env python3
"""Shared commit-message and PR-title validator for local .githooks/commit-msg and GitHub CI.

Enforces Conventional Commits (<type>(<scope>): <summary>), allows Chinese/English summaries,
permits Git-generated Merge/Revert messages, and rejects empty, WIP/fixup, or conflict-marker text.

Usage:
  python3 tools/check_commit_msg.py --file <commit_msg_file>
  python3 tools/check_commit_msg.py --title "<pr_title>"
  python3 tools/check_commit_msg.py --range origin/main..HEAD
"""
from __future__ import annotations

import argparse
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

CONVENTIONAL_RE = re.compile(
    r"^(feat|fix|refactor|docs|chore|test|perf|ci|build|style|art)(\([a-zA-Z0-9_./-]+\))?!?: .+"
)
GIT_AUTO_RE = re.compile(r'^(Merge |Revert ")')
WIP_RE = re.compile(r"^(wip|tmp|temp|fixup!|squash!)\b", re.IGNORECASE)
CONFLICT_RE = re.compile(r"^(<<<<<<<|=======|>>>>>>>)", re.MULTILINE)


def validate_message(text: str) -> list[str]:
    """Validate a full commit message or single PR title. Returns list of errors."""
    errors: list[str] = []
    if CONFLICT_RE.search(text):
        errors.append("Commit message contains merge conflict markers.")
    non_comment = [line.rstrip("\r") for line in text.splitlines() if not line.lstrip().startswith("#")]
    subject = non_comment[0].strip() if non_comment else ""
    if not subject:
        errors.append("Empty commit subject.")
        return errors
    if GIT_AUTO_RE.match(subject):
        return errors
    if WIP_RE.match(subject):
        errors.append(f"Rejecting temporary WIP/fixup subject: {subject!r}")
        return errors
    if not CONVENTIONAL_RE.match(subject):
        errors.append(
            "Subject must follow Conventional Commits `<type>(<scope>): <summary>` "
            "(types: feat, fix, refactor, docs, chore, test, perf, ci, build, style, art). "
            f"Got: {subject!r}"
        )
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--file", type=Path, help="Commit message file path (used by .githooks/commit-msg).")
    mode.add_argument("--title", help="Single-line PR title or commit subject to validate.")
    mode.add_argument("--range", help="Git revision range (e.g. origin/main..HEAD) to validate every commit.")
    args = parser.parse_args(argv)

    all_errors: list[str] = []
    if args.file:
        if not args.file.is_file():
            return 0
        all_errors.extend(validate_message(args.file.read_text(encoding="utf-8", errors="replace")))
    elif args.title is not None:
        all_errors.extend(validate_message(args.title))
    elif args.range:
        proc = subprocess.run(
            ["git", "log", "--format=%H%x1f%B%x1e", args.range],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            print(f"COMMIT CHECK FAILED: git log {args.range} failed: {proc.stderr.strip()}", file=sys.stderr)
            return 1
        for entry in proc.stdout.split("\x1e"):
            entry = entry.strip()
            if not entry or "\x1f" not in entry:
                continue
            sha, msg = entry.split("\x1f", 1)
            for err in validate_message(msg):
                all_errors.append(f"{sha[:10]}: {err}")

    if all_errors:
        print("[commit-msg] CHECK FAILED:", file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
