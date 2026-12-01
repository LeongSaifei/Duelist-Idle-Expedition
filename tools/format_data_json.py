#!/usr/bin/env python3
"""Canonical JSON formatter and duplicate-key gate for data/**/*.json.

Enforces 2-space indentation, UTF-8 (ensure_ascii=False), LF line endings,
single trailing newline, and zero duplicate object keys across data/**/*.json.

Usage:
  python3 tools/format_data_json.py --check
  python3 tools/format_data_json.py --write
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "data"


def _reject_duplicate_keys(pairs: list[tuple[str, object]]) -> dict[str, object]:
    out: dict[str, object] = {}
    for key, value in pairs:
        if key in out:
            raise ValueError(f"duplicate JSON object key {key!r}")
        out[key] = value
    return out


def format_json_text(raw: str) -> str:
    """Parse with duplicate-key rejection and return canonical 2-space LF JSON."""
    payload = json.loads(raw, object_pairs_hook=_reject_duplicate_keys)
    return json.dumps(payload, indent=2, ensure_ascii=False) + "\n"


def iter_data_json(root: Path = ROOT) -> list[Path]:
    base = root / "data"
    if not base.is_dir():
        return []
    return sorted(base.rglob("*.json"))


def check_or_format(root: Path = ROOT, *, write: bool = False) -> tuple[list[str], int, int]:
    """Return (errors, total_files, reformatted_or_drifted_count)."""
    errors: list[str] = []
    files = iter_data_json(root)
    drifted = 0
    for jf in files:
        rel = jf.relative_to(root).as_posix()
        try:
            raw_bytes = jf.read_bytes()
            raw = raw_bytes.decode("utf-8")
            canonical = format_json_text(raw)
        except (UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
            errors.append(f"{rel}: {exc}")
            continue
        if b"\r\n" in raw_bytes or raw != canonical:
            drifted += 1
            if write:
                jf.write_text(canonical, encoding="utf-8", newline="\n")
            else:
                errors.append(f"{rel}: not canonically formatted (run: python3 tools/format_data_json.py --write)")
    return errors, len(files), drifted


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="Verify all data/**/*.json match canonical format.")
    mode.add_argument("--write", action="store_true", help="Rewrite non-canonical data/**/*.json in place.")
    args = parser.parse_args(argv)

    write = bool(args.write)
    errors, total, drifted = check_or_format(ROOT, write=write)
    if errors:
        print(f"DATA JSON FORMAT FAILED ({len(errors)} issue(s) across {total} files):", file=sys.stderr)
        for err in errors[:30]:
            print(f"  - {err}", file=sys.stderr)
        if len(errors) > 30:
            print(f"  ... and {len(errors) - 30} more", file=sys.stderr)
        return 1
    if write:
        print(f"DATA JSON FORMATTED: {drifted}/{total} file(s) normalized to canonical 2-space LF JSON.")
    else:
        print(f"DATA JSON FORMAT OK: {total} files verified (2-space LF, UTF-8, 0 duplicate keys).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
