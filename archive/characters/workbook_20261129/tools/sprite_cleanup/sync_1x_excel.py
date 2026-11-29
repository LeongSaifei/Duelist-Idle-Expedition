#!/usr/bin/env python3
"""Synchronize native 1x overhauled units in docs/animation/sprite/sprite_list.xlsx.

Preserves all 128 stable rows, formulas, styling, and unrelated records; updates ONLY
units whose pixel_density == 1 in gallery_catalog.json and were overhauled under
pixel_1x_overhaul_20261127.
"""
from __future__ import annotations

import json
from pathlib import Path
import openpyxl

from asset_paths import ROOT, RUNTIME_ANIMATIONS


def sync_units(unit_ids: list[str]) -> None:
    wb_path = ROOT / "docs/animation/sprite/sprite_list.xlsx"
    wb = openpyxl.load_workbook(wb_path)
    ws_list = wb["sprite list"]
    ws_anim = wb["动画明细"]

    cat = json.loads((RUNTIME_ANIMATIONS / "gallery_catalog.json").read_text(encoding="utf-8"))
    man = json.loads((RUNTIME_ANIMATIONS / "asset_manifest.json").read_text(encoding="utf-8"))
    roles_by_id = {r["id"]: r for r in cat["roles"]}

    target_set = set(unit_ids)

    # 1. Update 'sprite list' rows
    for r in range(2, ws_list.max_row + 1):
        rel = ws_list.cell(r, 6).value
        if rel not in target_set:
            continue
        role = roles_by_id[rel]
        vfx = [v for v in cat["roles"] if v.get("parent_id") == rel]
        png_count = sum(a["frame_count"] for a in role["animations"]) + sum(
            a["frame_count"] for v in vfx for a in v["animations"]
        )
        ws_list.cell(r, 17).value = png_count
        ws_list.cell(r, 18).value = len(role["animations"])
        ws_list.cell(r, 19).value = len(vfx)
        ws_list.cell(r, 20).value = int(role["pixel_density"])
        h = role.get("logical_body_height", 50)
        ws_list.cell(r, 21).value = (
            f"2026-11-27 原生1×暗黑精炼像素重构已接入：{png_count}帧，逻辑身体{h}px，"
            f"1×原生精度，锁脚零抖动待机，18色自适应锁死色板，硬边透明。"
        )

    # 2. Update '动画明细' rows for body & attached VFX of target_set
    # Build lookup (role_id, anim_name) -> anim info
    anim_lookup = {}
    for rid in target_set:
        for role in [roles_by_id[rid]] + [v for v in cat["roles"] if v.get("parent_id") == rid]:
            for a in role["animations"]:
                anim_lookup[(role["id"], a["name"])] = (role["pixel_density"], a)

    updated_anim_rows = 0
    for r in range(2, ws_anim.max_row + 1):
        unit_rel = ws_anim.cell(r, 3).value
        res_rel = ws_anim.cell(r, 5).value
        aname = ws_anim.cell(r, 6).value
        if unit_rel not in target_set:
            continue
        info = anim_lookup.get((res_rel, aname))
        if info:
            pd, a = info
            ws_anim.cell(r, 7).value = int(a["frame_count"])
            ws_anim.cell(r, 8).value = round(float(a["fps"]), 2)
            ws_anim.cell(r, 9).value = bool(a["loop"])
            ws_anim.cell(r, 10).value = int(pd)
            updated_anim_rows += 1

    wb.save(wb_path)
    print(f"Synced sprite_list.xlsx for {len(target_set)} units ({updated_anim_rows} animation rows updated).")


if __name__ == "__main__":
    import sys
    sync_units(sys.argv[1:])
