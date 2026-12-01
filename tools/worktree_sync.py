#!/usr/bin/env python3
"""Multi-worktree and dual-agent synchronization preflight & semantic JSON audit tool.

Implements AGENTS.md §1.5 safely without ever mutating git history or overwriting files:
  --status                       Show all git worktrees, branches, HEADs, and dirty counts.
  --audit-merge <target_branch>  Compare HEAD vs <target_branch> from their merge-base,
                                 flag overlapping files, ratchet deltas, and ID-level
                                 changes in high-contention JSON registries.
  --verify-synced <ref_a> <ref_b> Verify two branches point to the same commit and all
                                 their worktrees are clean.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

ID_REGISTRIES: tuple[tuple[str, str | None], ...] = (
    ("data/characters.json", None),
    ("data/camp_npcs.json", "neighbors"),
    ("data/bag_shop.json", "items"),
    ("data/occasions.json", None),
    ("data/terms.json", None),
)


def _git(args: list[str], cwd: Path = ROOT) -> subprocess.CompletedProcess[str]:
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)


def list_worktrees() -> list[dict[str, str]]:
    proc = _git(["worktree", "list", "--porcelain"])
    if proc.returncode != 0:
        return []
    entries: list[dict[str, str]] = []
    cur: dict[str, str] = {}
    for line in proc.stdout.splitlines():
        if not line.strip():
            if cur:
                entries.append(cur)
                cur = {}
            continue
        k, _, v = line.partition(" ")
        cur[k] = v.strip()
    if cur:
        entries.append(cur)
    return entries


def _dirty_count(wt_path: Path) -> int:
    proc = _git(["status", "--porcelain"], cwd=wt_path)
    if proc.returncode != 0:
        return -1
    return len([l for l in proc.stdout.splitlines() if l.strip()])


def cmd_status() -> int:
    wts = list_worktrees()
    print(f"Active git worktrees ({len(wts)}):")
    for wt in wts:
        path = Path(wt.get("worktree", ""))
        branch = wt.get("branch", "(detached)").removeprefix("refs/heads/")
        head = wt.get("HEAD", "")[:12]
        dirty = _dirty_count(path) if path.is_dir() else -1
        state = "clean" if dirty == 0 else f"{dirty} dirty"
        print(f"  - {branch:<32} {head}  [{state:<10}]  {path}")
    return 0


def _git_json_at(ref: str, rel: str) -> object | None:
    proc = _git(["show", f"{ref}:{rel}"])
    if proc.returncode != 0 or not proc.stdout.strip():
        return None
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError:
        return None


def _extract_id_map(payload: object, key: str | None) -> dict[str, object]:
    target = payload.get(key) if (key and isinstance(payload, dict)) else payload
    if isinstance(target, dict):
        return {str(k): v for k, v in target.items()}
    if isinstance(target, list):
        out: dict[str, object] = {}
        for row in target:
            if isinstance(row, dict) and "id" in row:
                out[str(row["id"])] = row
        return out
    return {}


def cmd_audit_merge(target: str) -> int:
    mb_proc = _git(["merge-base", "HEAD", target])
    if mb_proc.returncode != 0:
        print(f"ERROR: cannot find merge-base between HEAD and {target}", file=sys.stderr)
        return 1
    base = mb_proc.stdout.strip()
    head = _git(["rev-parse", "HEAD"]).stdout.strip()
    them = _git(["rev-parse", target]).stdout.strip()
    ours_files = set(_git(["diff", "--name-only", f"{base}..{head}"]).stdout.splitlines())
    theirs_files = set(_git(["diff", "--name-only", f"{base}..{them}"]).stdout.splitlines())
    overlap = sorted(ours_files & theirs_files)

    print(f"Merge audit: HEAD ({head[:12]}) <-> {target} ({them[:12]}) | merge-base {base[:12]}")
    print(f"  Ours changed: {len(ours_files)} file(s) | Theirs changed: {len(theirs_files)} file(s) | Overlap: {len(overlap)} file(s)")
    if overlap:
        print("  Overlapping files (inspect carefully during three-way merge):")
        for f in overlap[:30]:
            print(f"    - {f}")
        if len(overlap) > 30:
            print(f"    ... +{len(overlap) - 30} more")

    # Semantic ID-level comparison for overlapping registries
    for rel, subkey in ID_REGISTRIES:
        if rel not in overlap:
            continue
        b_map = _extract_id_map(_git_json_at(base, rel), subkey)
        o_map = _extract_id_map(_git_json_at(head, rel), subkey)
        t_map = _extract_id_map(_git_json_at(them, rel), subkey)
        ours_changed_ids = {k for k in (set(b_map) | set(o_map)) if b_map.get(k) != o_map.get(k)}
        theirs_changed_ids = {k for k in (set(b_map) | set(t_map)) if b_map.get(k) != t_map.get(k)}
        both_ids = sorted(ours_changed_ids & theirs_changed_ids)
        only_ours = sorted(ours_changed_ids - theirs_changed_ids)
        only_theirs = sorted(theirs_changed_ids - ours_changed_ids)
        print(f"  [ID-Registry] {rel}: ours={len(only_ours)} | theirs={len(only_theirs)} | same-ID conflicts={len(both_ids)}")
        if both_ids:
            print(f"    Conflicting IDs: {', '.join(both_ids[:15])}")

    if "tools/standards_ratchet.json" in overlap:
        print("  [Ratchet] Both branches touched tools/standards_ratchet.json — keep the strictly LOWER value for every cap.")
    return 0


def cmd_verify_synced(ref_a: str, ref_b: str) -> int:
    sha_a = _git(["rev-parse", ref_a])
    sha_b = _git(["rev-parse", ref_b])
    if sha_a.returncode != 0 or sha_b.returncode != 0:
        print(f"ERROR: invalid branch ref ({ref_a} / {ref_b})", file=sys.stderr)
        return 1
    ha, hb = sha_a.stdout.strip(), sha_b.stdout.strip()
    errors: list[str] = []
    if ha != hb:
        errors.append(f"HEAD mismatch: {ref_a}={ha[:12]} != {ref_b}={hb[:12]}")
    for wt in list_worktrees():
        br = wt.get("branch", "").removeprefix("refs/heads/")
        if br in (ref_a, ref_b):
            dirty = _dirty_count(Path(wt["worktree"]))
            if dirty != 0:
                errors.append(f"Worktree for '{br}' is not clean ({dirty} modified/untracked files): {wt['worktree']}")
    if errors:
        print("WORKTREE SYNC CHECK FAILED:", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    print(f"WORKTREE SYNC OK: {ref_a} == {ref_b} == {ha[:12]} (all matching worktrees clean).")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--status", action="store_true", help="List all worktrees and dirty state.")
    mode.add_argument("--audit-merge", metavar="BRANCH", help="Audit merge overlap and ID-level JSON diff against BRANCH.")
    mode.add_argument("--verify-synced", nargs=2, metavar=("BRANCH_A", "BRANCH_B"), help="Verify two branches share HEAD and clean worktrees.")
    args = parser.parse_args(argv)
    if args.status:
        return cmd_status()
    if args.audit_merge:
        return cmd_audit_merge(args.audit_merge)
    return cmd_verify_synced(args.verify_synced[0], args.verify_synced[1])


if __name__ == "__main__":
    raise SystemExit(main())
