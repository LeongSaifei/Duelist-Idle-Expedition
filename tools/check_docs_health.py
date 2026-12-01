#!/usr/bin/env python3
"""Automated documentation health gate and code->doc impact mapper.

Checks:
  1. Relative Markdown links and GitHub-style `#anchor` targets across AGENTS.md, README.md, and docs/**/*.md.
  2. Backtick repository paths (`scripts/...`, `scenes/...`, `data/...`, `assets/...`, `tools/...`, `tests/...`)
     inside `status=active` docs (skips placeholders and `status=historical` docs).
  3. Zero orphan docs under `docs/**/*.md` (every non-README doc must be linked from a README or AGENTS.md).
  4. Valid `<!-- doc-meta: kind=... status=... -->` headers on all `docs/**/*.md`.
  5. Optional `--check-generated`: verifies all `<!-- GENERATED:BEGIN:... -->` blocks match `tools/sync_docs_generated.py`.
  6. Optional `--changed` / `--staged`: maps modified files through `docs/doc_map.json` to report impacted docs.
"""
from __future__ import annotations

import argparse
from fnmatch import fnmatch
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
DOC_MAP_PATH = ROOT / "docs/doc_map.json"

META_RX = re.compile(r"^\s*<!--\s*doc-meta:\s*([^>]+?)\s*-->")
MD_LINK_RX = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
CODE_PATH_RX = re.compile(r"`((?:scripts|scenes|data|assets|tools|tests|docs)/[A-Za-z0-9_./-]+\.[A-Za-z0-9_]+)`")
INLINE_CODE_RX = re.compile(r"`[^`\n]+`")
LEGACY_LEVEL_RX = re.compile(r"\bLv\.\s*\d")
FENCE_RX = re.compile(r"```[\s\S]*?```")
VALID_KINDS = {"spec", "generated", "runbook", "reference", "index", "changelog", "postmortem"}
VALID_STATUSES = {"active", "generated", "historical"}
PLACEHOLDER_TOKENS = ("NNN", "xxx", "XXX", "example", "<", ">", "*", "{", "}")


def slugify_heading(heading: str) -> str:
    """GitHub-compatible heading slugifier supporting CJK and ASCII."""
    s = re.sub(r"^#{1,6}\s*", "", heading.strip()).lower()
    s = re.sub(r"[`*_~\[\]()（）:：.,，。、/\\!?！？\"'“”‘’《》「」【】+·•—–]", "", s)
    s = re.sub(r"\s+", "-", s)
    return s


def extract_anchors(text: str) -> set[str]:
    clean = FENCE_RX.sub("", text)
    anchors: set[str] = set()
    seen: dict[str, int] = {}
    for heading in re.findall(r"^#{1,6}\s+(.+)$", clean, re.M):
        base = slugify_heading(heading)
        if not base:
            continue
        idx = seen.get(base, 0)
        seen[base] = idx + 1
        anchors.add(base if idx == 0 else f"{base}-{idx}")
    return anchors


def parse_doc_meta(text: str) -> dict[str, str]:
    first_lines = "\n".join(text.splitlines()[:3])
    m = META_RX.search(first_lines)
    if not m:
        return {}
    out: dict[str, str] = {}
    for part in m.group(1).split():
        if "=" in part:
            k, v = part.split("=", 1)
            out[k.strip()] = v.strip()
    return out


def _matches_glob(rel_path: str, pattern: str) -> bool:
    if pattern.endswith("/**"):
        prefix = pattern[:-3].rstrip("/") + "/"
        return rel_path.startswith(prefix)
    return fnmatch(rel_path, pattern)


def compute_impacted_docs(changed_paths: list[str], root: Path = ROOT) -> dict[str, list[str]]:
    """Map changed repo paths -> list of authoritative docs via docs/doc_map.json."""
    map_file = root / "docs/doc_map.json"
    if not map_file.exists():
        return {}
    data = json.loads(map_file.read_text(encoding="utf-8"))
    impacted: dict[str, list[str]] = {}
    for rule in data.get("rules", []):
        patterns = rule.get("paths", [])
        docs = rule.get("docs", [])
        matched = [p for p in changed_paths if any(_matches_glob(p, pat) for pat in patterns)]
        if matched:
            for d in docs:
                impacted.setdefault(d, [])
                for mp in matched:
                    if mp not in impacted[d]:
                        impacted[d].append(mp)
    return impacted


def check_docs(root: Path = ROOT, check_generated: bool = False) -> tuple[list[str], dict[str, int]]:
    docs = sorted((root / "docs").rglob("*.md"))
    top_md = [root / name for name in ("AGENTS.md", "README.md") if (root / name).exists()]
    all_md = top_md + docs

    errors: list[str] = []
    anchors_by_rel: dict[str, set[str]] = {}
    meta_by_rel: dict[str, dict[str, str]] = {}

    for p in all_md:
        rel = p.relative_to(root).as_posix()
        txt = p.read_text(encoding="utf-8", errors="ignore")
        anchors_by_rel[rel] = extract_anchors(txt)
        if rel.startswith("docs/"):
            meta = parse_doc_meta(txt)
            meta_by_rel[rel] = meta
            if not meta:
                errors.append(f"{rel}: missing `<!-- doc-meta: kind=... status=... -->` header")
            else:
                if meta.get("kind") not in VALID_KINDS:
                    errors.append(f"{rel}: invalid doc-meta kind={meta.get('kind')!r}")
                if meta.get("status") not in VALID_STATUSES:
                    errors.append(f"{rel}: invalid doc-meta status={meta.get('status')!r}")

    # 1 & 2. Relative links, #anchors, and active-doc backtick repo paths
    linked_docs: set[str] = set()
    link_count = 0
    for p in all_md:
        rel = p.relative_to(root).as_posix()
        txt = p.read_text(encoding="utf-8", errors="ignore")
        clean = FENCE_RX.sub("", txt)
        status = meta_by_rel.get(rel, {}).get("status", "active")
        is_index = rel in ("AGENTS.md", "README.md") or rel.endswith("/README.md")

        for m in MD_LINK_RX.finditer(clean):
            href = m.group(1).strip()
            if not href or href.startswith(("http://", "https://", "mailto:", "file://")):
                continue
            link_count += 1
            file_part, _, anchor_part = href.partition("#")
            if file_part:
                target_path = (p.parent / file_part).resolve()
                try:
                    target_rel = target_path.relative_to(root.resolve()).as_posix()
                except ValueError:
                    errors.append(f"{rel}: link escapes repository ({href})")
                    continue
                if not target_path.exists():
                    errors.append(f"{rel}: broken relative link ({href}) -> missing `{target_rel}`")
                    continue
                if is_index and target_rel.startswith("docs/") and target_rel.endswith(".md"):
                    linked_docs.add(target_rel)
            else:
                target_rel = rel

            if anchor_part and target_rel in anchors_by_rel:
                if anchor_part.lower() not in anchors_by_rel[target_rel]:
                    errors.append(f"{rel}: broken anchor link ({href}) in `{target_rel}`")

        if status == "active":
            for m in CODE_PATH_RX.finditer(clean):
                ref = m.group(1)
                if any(tok in ref for tok in PLACEHOLDER_TOKENS):
                    continue
                if not (root / ref).exists():
                    errors.append(f"{rel}: dead path reference `{ref}`")
            prose_only = INLINE_CODE_RX.sub("", clean)
            for m in LEGACY_LEVEL_RX.finditer(prose_only):
                errors.append(f"{rel}: legacy level format `{m.group(0)}` (use `Lv N` without dot)")

    # 3. Orphan check for docs/**/*.md (non-README files must be indexed from at least one README/AGENTS)
    for p in docs:
        rel = p.relative_to(root).as_posix()
        if rel.endswith("/README.md") or rel == "docs/README.md":
            continue
        if rel not in linked_docs:
            errors.append(f"{rel}: orphan doc not linked from docs/README.md, subdir README.md, or AGENTS.md")

    # 4. Validate doc_map.json targets exist
    map_file = root / "docs/doc_map.json"
    if map_file.exists():
        data = json.loads(map_file.read_text(encoding="utf-8"))
        for rule in data.get("rules", []):
            for doc_rel in rule.get("docs", []):
                if not (root / doc_rel).exists():
                    errors.append(f"docs/doc_map.json: rule '{rule.get('id')}' references missing doc `{doc_rel}`")

    # 5. Generated blocks sync check
    if check_generated:
        sys.path.insert(0, str(root / "tools"))
        import sync_docs_generated  # type: ignore

        errors.extend(sync_docs_generated.sync_all(check_only=True))

    stats = {
        "docs": len(docs),
        "links": link_count,
        "active": sum(1 for m in meta_by_rel.values() if m.get("status") == "active"),
        "historical": sum(1 for m in meta_by_rel.values() if m.get("status") == "historical"),
    }
    return errors, stats


def _git_changed_files(staged_only: bool, base_ref: str | None = None) -> list[str]:
    if base_ref:
        cmd = ["git", "diff", "--name-only", f"{base_ref}...HEAD"]
    else:
        cmd = ["git", "diff", "--cached", "--name-only"] if staged_only else ["git", "status", "--porcelain"]
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != 0:
        return []
    files: list[str] = []
    for line in proc.stdout.splitlines():
        if staged_only or base_ref:
            p = line.strip()
        else:
            p = line[3:].strip()
            if " -> " in p:
                p = p.split(" -> ", 1)[1].strip()
        if p:
            files.append(p)
    return files


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Validate docs health and code->doc change impact.")
    parser.add_argument("--check-generated", action="store_true", help="Also verify auto-generated doc blocks are up to date.")
    parser.add_argument("--changed", action="store_true", help="Print docs impacted by working-tree changes.")
    parser.add_argument("--staged", action="store_true", help="Print docs impacted by staged git changes.")
    parser.add_argument("--base", help="Print docs impacted by git diff <base>...HEAD (used in PR CI).")
    args = parser.parse_args(argv)

    if args.changed or args.staged or args.base:
        changed = _git_changed_files(staged_only=args.staged, base_ref=args.base)
        impacted = compute_impacted_docs(changed)
        changed_set = set(changed)
        if impacted:
            untouched = {d: srcs for d, srcs in impacted.items() if d not in changed_set}
            if untouched:
                print("[docs-impact] Modified code/data maps to these authoritative docs (review if behavior/contracts changed):")
                for doc_rel, srcs in sorted(untouched.items()):
                    sample = ", ".join(srcs[:3]) + (" ..." if len(srcs) > 3 else "")
                    print(f"  - {doc_rel}  (triggered by: {sample})")
            else:
                print(f"[docs-impact] All {len(impacted)} impacted doc(s) are already included in this change.")
        else:
            print("[docs-impact] No mapped docs affected by current changes.")
        if not args.check_generated:
            return 0

    errors, stats = check_docs(ROOT, check_generated=args.check_generated)
    if errors:
        for err in errors:
            print(f"DOCS HEALTH ERROR: {err}", file=sys.stderr)
        print(f"DOCS HEALTH FAILED: {len(errors)} issue(s) across {stats['docs']} docs.", file=sys.stderr)
        return 1
    print(
        f"DOCS HEALTH OK: {stats['docs']} docs ({stats['active']} active, {stats['historical']} historical), "
        f"{stats['links']} links/anchors verified, 0 dead paths, 0 orphans."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
