"""Combine the fixed icon directory with size requests captured from the game."""

import argparse
from collections import defaultdict
import csv
import json
from pathlib import Path

from icon_paths import ICON_ROOT


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", nargs="+", type=Path, help="JSON from --icon-size-audit")
    parser.add_argument("-o", "--output", required=True, type=Path)
    args = parser.parse_args()

    icons = json.loads((ICON_ROOT / "_generated/directory.json").read_text(encoding="utf-8"))
    registered = set()
    for icon_id, entry in icons.items():
        variants = entry.get("variants", [])
        if entry["owner"] != "almanac/stamps.tres":
            variants = {"default", *variants}
        for variant in variants:
            sizes = entry.get("variant_sizes", {}).get(variant, entry.get("sizes", []))
            registered.update((icon_id, variant, str(size)) for size in sizes)

    usage = defaultdict(lambda: {"count": 0, "fixed": False, "sources": set(), "surfaces": set(), "runs": set()})
    for capture in args.captures:
        for record in json.loads(capture.read_text()):
            key = (record["id"], record["variant"], record["size"])
            row = usage[key]
            row["count"] += record["requests"]
            row["runs"].add(capture.stem)
            row["surfaces"].add(record["surface"] or "light")
            if record["text_source"]:
                row["sources"].add(record["text_source"])
            else:
                row["fixed"] = True

    keys = registered | usage.keys()
    # Keep platform artwork visible in the directory even though it has no UI size.
    keys |= {(icon_id, "default", "") for icon_id, entry in icons.items() if not entry.get("sizes")}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", encoding="utf-8-sig", newline="") as file:
        writer = csv.writer(file)
        writer.writerow(["icon_id", "variant", "display_px", "fixed_registration", "fixed_request",
                         "text_source_px", "request_count", "surfaces", "runs", "owner"])
        for key in sorted(keys, key=lambda key: (*key[:2], tuple(map(int, key[2].split("x"))) if key[2] else ())):
            icon_id, variant, size = key
            row = usage[key]
            writer.writerow([icon_id, variant, size, int(key in registered), int(row["fixed"]),
                             " ".join(map(str, sorted(row["sources"]))), row["count"],
                             " ".join(sorted(row["surfaces"])), " ".join(sorted(row["runs"])),
                             icons.get(icon_id, {}).get("owner", "")])
    print(f"Icon sizes: {len(keys)} rows across {len(icons)} registered IDs.")


if __name__ == "__main__":
    main()
