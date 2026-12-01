#!/usr/bin/env python3
"""Harvest repository glyph coverage and subset bundled CJK/display TTFs with fontTools.

Usage:
  python3 tools/fonts/subset_runtime_fonts.py --dry-run
  python3 tools/fonts/subset_runtime_fonts.py --subset-to .local/artifacts/font_subsets
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]

SOURCE_FONTS = (
    ("lxgw_wenkai", "assets/fonts/wenkai/LXGWWenKai-Regular.ttf"),
    ("zhuzi_a_old_mincho_d", "assets/fonts/mincho/FZFWZhuZiAOldMinchoD.TTF"),
    ("plaque_calligraphy", "assets/fonts/plaque/ZKTKuangSKSJW.TTF"),
    ("noto_sans_sc", "archive/sources/fonts/noto/NotoSansSC-VF.ttf"),
    ("noto_serif_sc", "archive/sources/fonts/noto/NotoSerifSC-VF.ttf"),
)

SCAN_GLOBS = (
    ("data", "*.json"),
    ("scripts", "*.gd"),
    ("scenes", "*.tscn"),
)

# Common CJK punctuation, fullwidth symbols, Japanese kana, and UI glyphs always kept.
EXTRA_UNICODE_RANGES = (
    (0x0020, 0x007E),  # Printable ASCII
    (0x00A0, 0x00FF),  # Latin-1 Supplement (° × ÷ · etc.)
    (0x2000, 0x206F),  # General punctuation (en/em/four-per-em space, quotes, dashes)
    (0x2190, 0x21FF),  # Arrows
    (0x2500, 0x257F),  # Box drawing
    (0x2600, 0x26FF),  # Misc symbols
    (0x3000, 0x303F),  # CJK symbols & punctuation
    (0xFF00, 0xFFEF),  # Halfwidth & fullwidth forms
)


def gb2312_tier1_chars() -> set[str]:
    """Decode GB2312 level-1 (3,755 most common Simplified Chinese characters)."""
    chars: set[str] = set()
    for high in range(0xB0, 0xD8):
        for low in range(0xA1, 0xFF):
            if high == 0xD7 and low >= 0xFA:
                continue
            try:
                chars.add(bytes([high, low]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    return chars


def harvest_repo_chars(root: Path = ROOT, include_gb2312: bool = True) -> dict[str, object]:
    repo_chars: set[str] = set()
    files_scanned = 0
    for folder, pattern in SCAN_GLOBS:
        base = root / folder
        if not base.is_dir():
            continue
        for path in sorted(base.rglob(pattern)):
            if not path.is_file():
                continue
            files_scanned += 1
            text = path.read_text(encoding="utf-8", errors="ignore")
            repo_chars.update(ch for ch in text if ord(ch) >= 0x20)

    charset = set(repo_chars)
    for lo, hi in EXTRA_UNICODE_RANGES:
        for cp in range(lo, hi + 1):
            charset.add(chr(cp))
    if include_gb2312:
        charset.update(gb2312_tier1_chars())

    return {
        "files_scanned": files_scanned,
        "repo_unique_chars": len(repo_chars),
        "total_subset_chars": len(charset),
        "chars": "".join(sorted(charset)),
    }


def run_subset(output_dir: Path, root: Path = ROOT, include_gb2312: bool = True) -> dict[str, object]:
    pyftsubset = shutil.which("pyftsubset")
    if not pyftsubset:
        raise RuntimeError("pyftsubset (fontTools) not found on PATH.")
    harvest = harvest_repo_chars(root, include_gb2312=include_gb2312)
    output_dir.mkdir(parents=True, exist_ok=True)
    charset_file = output_dir / "charset.txt"
    charset_file.write_text(str(harvest["chars"]), encoding="utf-8")

    results = []
    total_before = 0
    total_after = 0
    for name, rel in SOURCE_FONTS:
        src = root / rel
        if not src.is_file():
            continue
        out_font = output_dir / f"{name}{src.suffix.lower()}"
        cmd = [
            pyftsubset,
            str(src),
            f"--text-file={charset_file}",
            f"--output-file={out_font}",
            "--layout-features=*",
            "--glyph-names",
            "--symbol-cmap",
            "--legacy-cmap",
            "--notdef-glyph",
            "--notdef-outline",
            "--recommended-glyphs",
        ]
        subprocess.run(cmd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        before_b = src.stat().st_size
        after_b = out_font.stat().st_size
        total_before += before_b
        total_after += after_b
        results.append({
            "name": name,
            "source": rel,
            "before_mb": round(before_b / 1048576.0, 2),
            "after_mb": round(after_b / 1048576.0, 2),
            "saved_pct": round((1.0 - after_b / max(1, before_b)) * 100.0, 1),
        })

    report = {
        "files_scanned": harvest["files_scanned"],
        "repo_unique_chars": harvest["repo_unique_chars"],
        "total_subset_chars": harvest["total_subset_chars"],
        "total_before_mb": round(total_before / 1048576.0, 2),
        "total_after_mb": round(total_after / 1048576.0, 2),
        "saved_mb": round((total_before - total_after) / 1048576.0, 2),
        "fonts": results,
    }
    (output_dir / "subset_report.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="Only harvest repo glyph coverage and print summary.")
    parser.add_argument("--subset-to", type=Path, help="Output directory for subsetted TTF fonts and report.")
    parser.add_argument("--apply-runtime", action="store_true", help="Subset fonts and rebuild assets/fonts/runtime/*.res via Godot.")
    parser.add_argument("--godot", default="/Applications/Godot.app/Contents/MacOS/Godot", help="Path to Godot binary for --apply-runtime.")
    parser.add_argument("--no-gb2312", action="store_true", help="Exclude GB2312 Tier-1 safety padding.")
    args = parser.parse_args()

    if args.apply_runtime:
        out_dir = (args.subset_to or (ROOT / ".local/artifacts/font_subsets")).resolve()
        report = run_subset(out_dir, ROOT, include_gb2312=not args.no_gb2312)
        godot = shutil.which("godot") or args.godot
        for script in ("res://tools/fonts/build_readable_ui.gd", "res://tools/fonts/build_plaque_font.gd"):
            subprocess.run(
                [godot, "--headless", "--path", str(ROOT), "--script", script, "--", f"--subset-dir={out_dir}"],
                check=True,
            )
        rt_bytes = sum(p.stat().st_size for p in (ROOT / "assets/fonts/runtime").glob("*.res"))
        print(
            f"FONT RUNTIME APPLIED: subsets={report['total_after_mb']:.2f} MB, "
            f"assets/fonts/runtime/*.res={rt_bytes / 1048576.0:.2f} MB ({report['total_subset_chars']} glyphs)"
        )
        return 0

    if args.subset_to:
        report = run_subset(args.subset_to.resolve(), ROOT, include_gb2312=not args.no_gb2312)
        print(
            f"FONT SUBSET OK: {report['total_before_mb']:.2f} MB -> {report['total_after_mb']:.2f} MB "
            f"(saved {report['saved_mb']:.2f} MB, {report['total_subset_chars']} glyphs across {len(report['fonts'])} fonts)"
        )
        return 0

    harvest = harvest_repo_chars(ROOT, include_gb2312=not args.no_gb2312)
    print(
        f"FONT CHARSET OK: scanned {harvest['files_scanned']} files, "
        f"repo_unique={harvest['repo_unique_chars']}, total_subset={harvest['total_subset_chars']} glyphs"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
