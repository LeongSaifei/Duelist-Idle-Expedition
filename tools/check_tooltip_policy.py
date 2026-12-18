#!/usr/bin/env python3
"""Enforce the tooltip rules documented in docs/UI/design-principles.md."""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHORTAGE_API = "scripts/views/shared/widgets/resource_tooltip.gd"
SHORTAGE_LABEL = "scripts/views/shared/widgets/resource_text.gd"
APPROVED_SLIPS = {
    "scripts/views/camp/neighbors/camp_neighbor_dossier.gd",
    "scripts/views/camp/neighbors/camp_npc_dilemma_tray.gd",
    "scripts/views/camp/neighbors/camp_npc_panel.gd",
    "scripts/views/camp/neighbors/camp_npc_quick_menu.gd",
    "scripts/views/camp/neighbors/camp_tea_artifacts.gd",
    "scripts/views/forge/forge_workshop_stage.gd",
    "scripts/views/shop_bag/shop_stage.gd",
}
COURTYARD_NAME_SOURCES = {
    "scripts/views/camp/courtyard/camp_courtyard_neighbors.gd",
    "scripts/views/camp/courtyard/camp_courtyard_heroes.gd",
    "scripts/views/camp/atmosphere/camp_overview_art.gd",
}
NATIVE = re.compile(
    r'\b(?:tooltip_text|tooltip)\s*(?:=|\+=)(?!=)|["\']tooltip_text["\']'
    r'|\b(?:set_tooltip_text|set_item_tooltip|_make_custom_tooltip|_get_tooltip)\s*\('
)
INLINE = re.compile(r'\[hint=|[\x22\x27]\[hint\]|\b(?:push_hint|tooltip_hint)\b', re.IGNORECASE)
CUSTOM_SLIP = re.compile(
    r'\b(?:draw_action_slip|_draw_hover_slip|_sync_hover_slip)\b|HoverPlacement\.for_canvas\('
)


def main() -> int:
    errors = []
    for directory, pattern in (("scripts", "*.gd"), ("scenes", "*.tscn"), ("data/copy/scenes", "*.json")):
        for path in sorted((ROOT / directory).rglob(pattern)):
            name = path.relative_to(ROOT).as_posix()
            for line_no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                line = raw.strip()
                if line.startswith("#"):
                    continue
                shortage_label_hook = name == SHORTAGE_LABEL and line.startswith("func _make_custom_tooltip(")
                icon_hook = name == "scripts/views/shared/widgets/level_copy.gd" and line.startswith("func _get_tooltip(")
                if NATIVE.search(line) and name != SHORTAGE_API and not shortage_label_hook and not icon_hook:
                    errors.append((name, line_no, "native tooltip outside the shortage component"))
                if INLINE.search(line):
                    errors.append((name, line_no, "inline hover tooltip"))
                if "CourtyardLabels.draw_name(" in line and name not in COURTYARD_NAME_SOURCES:
                    errors.append((name, line_no, "courtyard name tag outside the approved views"))
                if name not in APPROVED_SLIPS and CUSTOM_SLIP.search(line):
                    errors.append((name, line_no, "custom hover slip outside the approved views"))
    for name, line, reason in errors:
        print(f"{name}:{line}: {reason}")
    if errors:
        return 1
    print("Tooltip policy OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
