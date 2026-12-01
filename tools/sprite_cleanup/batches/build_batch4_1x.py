#!/usr/bin/env python3
import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Assemble and publish Batch 4 Assassins (ShadowBlade, Poisoner, Duelist, PhantomThief, Nightstalker, Shinobi)."""
from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw

from asset_paths import character_path
import build_batch_1x
from build_batch3_1x import std_run, std_death_from_down

ART = Path("/Users/wangyanlin/.gemini/antigravity/brain/4338a5e2-e82f-4f2d-aa6d-797eda6d34c6")

RECIPES = [
    {
        "unit_id": "Humans/Assassin/ShadowBlade",
        "logical_body_height": 38,
        "base_target_h": 40,
        "n_colors": 18,
        "base_src": str(ART / "shadowblade_base_1795799403915.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "shadowblade_run_a_1795799423477.jpg"), "height": 39},
            "Run_B": {"src": str(ART / "shadowblade_run_b_1795799465027.jpg"), "height": 39},
            "Atk": {"src": str(ART / "shadowblade_atk_1795799439561.jpg"), "height": 40},
            "Death_Down": {"src": str(ART / "shadowblade_death_down_1795799447962.jpg"), "height": 20},
        },
        "idle_rig": {
            "mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 72,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [{"name": "scarf", "rect": [55, 68, 72, 86], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8}],
        },
        "actions": {
            "run": std_run(12.0),
            "attack1": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "arc", "center": [88, 78], "rx": 24, "ry": 18, "start": -95, "end": 65, "th": 4.2, "outer": "603488", "inner": "d0b4f8", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.2, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "arc", "center": [90, 80], "rx": 22, "ry": 15, "start": -35, "end": 60, "th": 2.2, "outer": "603488", "inner": "d0b4f8"}]},
                    {"key": "Atk", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "attack2": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Run_A", "dur": 1.0, "ops": [{"op": "ghost", "key": "Base", "dx": -5, "dy": 0, "tint": "5c3484"}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 3, "dy": 0}, {"op": "arc", "center": [88, 78], "rx": 26, "ry": 16, "start": 70, "end": -95, "th": 4.4, "outer": "a82848", "inner": "f8b4d0", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.25, "ops": [{"op": "shift", "dx": 2, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "crouch": {
                "fps": 10.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.2, "ops": [{"op": "shift", "dx": 0, "dy": 2}]},
                    {"key": "Base", "dur": 1.4, "ops": [{"op": "shift", "dx": 1, "dy": 3}]},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                ],
            },
            "slide": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.7},
                    {"key": "Run_A", "dur": 0.9, "ops": [{"op": "shift", "dx": 1, "dy": 3}, {"op": "ghost", "key": "Base", "dx": -6, "dy": 1, "tint": "5c3484"}]},
                    {"key": "Atk", "dur": 1.15, "ops": [{"op": "shift", "dx": 3, "dy": 3}, {"op": "ghost", "key": "Run_A", "dx": -8, "dy": 2, "tint": "982848"}]},
                    {"key": "Run_B", "dur": 0.95, "ops": [{"op": "shift", "dx": 2, "dy": 2}, {"op": "ghost", "key": "Atk", "dx": -6, "dy": 2, "tint": "5c3484"}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Assassin/Poisoner",
        "logical_body_height": 38,
        "base_target_h": 40,
        "n_colors": 18,
        "base_src": str(ART / "poisoner_base_1795799410714.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "poisoner_run_a_1795799430803.jpg"), "height": 39},
            "Run_B": {"src": str(ART / "poisoner_run_b_1795799439400.jpg"), "height": 39},
            "Atk": {"src": str(ART / "poisoner_atk_1795799447310.jpg"), "height": 40},
            "Death_Down": {"src": str(ART / "poisoner_death_down_1795799455360.jpg"), "height": 20},
        },
        "idle_rig": {"mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 72, "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0], "secondary_regions": []},
        "actions": {
            "run": std_run(12.0),
            "attack": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "arc", "center": [88, 80], "rx": 24, "ry": 15, "start": -75, "end": 55, "th": 4.0, "outer": "3c8c38", "inner": "9cf068", "tip": "ecffc8"}]},
                    {"key": "Atk", "dur": 1.2, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "burst", "points": [[104, 82, "9cf068", 1], [108, 78, "3c8c38", 0]]}]},
                    {"key": "Atk", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "roll": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Run_A", "dur": 0.9, "ops": [{"op": "shift", "dx": 2, "dy": 4}, {"op": "ghost", "key": "Base", "dx": -5, "dy": 1, "tint": "4c7840"}]},
                    {"key": "Run_B", "dur": 0.95, "ops": [{"op": "shift", "dx": 4, "dy": 5}, {"op": "ghost", "key": "Run_A", "dx": -6, "dy": 3, "tint": "4c7840"}]},
                    {"key": "Atk", "dur": 0.95, "ops": [{"op": "shift", "dx": 2, "dy": 2}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "smoke": {
                "fps": 10.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.0, "ops": [{"op": "shift", "dx": -1, "dy": 2}]},
                    {"key": "Atk", "dur": 1.0, "ops": [{"op": "burst", "points": [[92, 92, "68b850", 2], [98, 88, "9cf068", 2], [86, 94, "3c7838", 2], [102, 94, "68b850", 1]]}]},
                    {"key": "Base", "dur": 1.25, "ops": [{"op": "shift", "dx": -2, "dy": 0}, {"op": "burst", "points": [[94, 84, "68b850", 2], [102, 82, "9cf068", 1], [88, 88, "3c7838", 2]]}]},
                    {"key": "Base", "dur": 0.95},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Assassin/Duelist",
        "logical_body_height": 48,
        "base_target_h": 50,
        "n_colors": 18,
        "base_src": str(ART / "duelist_base_1795799415286.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "duelist_run_a_1795799431995.jpg"), "height": 49},
            "Run_B": {"src": str(ART / "duelist_run_b_1795799484526.jpg"), "height": 49},
            "Atk": {"src": str(ART / "duelist_atk_1795799470261.jpg"), "height": 46},
            "Death_Down": {"src": str(ART / "duelist_death_down_1795799445105.jpg"), "height": 24},
        },
        "idle_rig": {
            "mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 87, "head_split_y": 64,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [{"name": "cape", "rect": [55, 68, 72, 92], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8}],
        },
        "actions": {
            "run": std_run(12.0),
            "attack1": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.7, "ops": [{"op": "shift", "dx": 3, "dy": 0}, {"op": "arc", "center": [96, 74], "rx": 32, "ry": 8, "start": -28, "end": 28, "th": 3.8, "outer": "9e283c", "inner": "dce8f4", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.25, "ops": [{"op": "shift", "dx": 3, "dy": 0}, {"op": "burst", "points": [[122, 74, "ffffff", 1], [126, 74, "dce8f4", 0], [120, 70, "c4384c", 0]]}]},
                    {"key": "Atk", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "attack2": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.1, "ops": [{"op": "shift", "dx": -1, "dy": -1}, {"op": "arc", "center": [90, 72], "rx": 14, "ry": 18, "start": -65, "end": 65, "th": 2.4, "outer": "889cb4", "inner": "ffffff"}]},
                    {"key": "Atk", "dur": 0.7, "ops": [{"op": "shift", "dx": 4, "dy": 0}, {"op": "arc", "center": [96, 74], "rx": 34, "ry": 12, "start": -45, "end": 42, "th": 4.4, "outer": "a82840", "inner": "f4dce4", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.25, "ops": [{"op": "shift", "dx": 3, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Assassin/PhantomThief",
        "logical_body_height": 38,
        "base_target_h": 43,
        "n_colors": 18,
        "base_src": str(ART / "phantomthief_base_1795799416081.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "phantomthief_run_a_1795799438288.jpg"), "height": 42},
            "Run_B": {"src": str(ART / "phantomthief_run_b_1795799446226.jpg"), "height": 42},
            "Atk": {"src": str(ART / "phantomthief_atk_1795799475726.jpg"), "height": 43},
            "Death_Down": {"src": str(ART / "phantomthief_death_down_1795799460672.jpg"), "height": 21},
        },
        "idle_rig": {
            "mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 89, "head_split_y": 68,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [{"name": "cape", "rect": [55, 70, 72, 95], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8}],
        },
        "actions": {
            "run": std_run(12.0),
            "attack": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "arc", "center": [88, 78], "rx": 24, "ry": 18, "start": -95, "end": 55, "th": 4.0, "outer": "8c3468", "inner": "f0c4e8", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.25},
                    {"key": "Atk", "dur": 0.9, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "vanish": {
                "fps": 11.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "ghost", "key": "Base", "dx": -3, "dy": 0, "tint": "8c3468"}]},
                    {"key": "Run_A", "dur": 0.9, "ops": [{"op": "burst", "points": [[81, 80, "8c3468", 3], [84, 74, "d898c8", 2], [77, 84, "582450", 2]]}]},
                    {"key": "Base", "dur": 0.85, "ops": [{"op": "flash", "hex": "d898e0", "blend": 0.85}]},
                    {"key": "Base", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -2}, {"op": "burst", "points": [[81, 78, "d898e0", 2], [86, 72, "ffffff", 0], [76, 82, "8c3468", 1]]}]},
                    {"blank": True, "dur": 1.5},  # Preserves original terminal vanish blank state!
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Assassin/Nightstalker",
        "logical_body_height": 38,
        "base_target_h": 40,
        "n_colors": 18,
        "base_src": str(ART / "nightstalker_base_1795799425019.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "nightstalker_run_a_1795799445167.jpg"), "height": 39},
            "Run_B": {"src": str(ART / "nightstalker_run_b_1795799516611.jpg"), "height": 39},
            "Atk": {"src": str(ART / "nightstalker_atk_1795799501063.jpg"), "height": 40},
            "Death_Down": {"src": str(ART / "nightstalker_death_down_1795799472234.jpg"), "height": 20},
        },
        "idle_rig": {
            "mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 72,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [{"name": "scarf", "rect": [55, 68, 72, 86], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8}],
        },
        "actions": {
            "runfast": std_run(13.0),
            "attack1": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "arc", "center": [88, 78], "rx": 24, "ry": 18, "start": -95, "end": 60, "th": 4.4, "outer": "9e2034", "inner": "f4a8b8", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.2, "ops": [{"op": "shift", "dx": 2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "attack2": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Run_A", "dur": 1.0, "ops": [{"op": "ghost", "key": "Base", "dx": -5, "dy": 0, "tint": "702040"}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 3, "dy": 0}, {"op": "arc", "center": [90, 76], "rx": 26, "ry": 16, "start": -80, "end": 50, "th": 3.6, "outer": "9e2034", "inner": "ffffff"}, {"op": "arc", "center": [90, 82], "rx": 24, "ry": 14, "start": -50, "end": 75, "th": 3.6, "outer": "582858", "inner": "f4a8b8"}]},
                    {"key": "Atk", "dur": 1.25},
                    {"key": "Base", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "shadowstep": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Run_A", "dur": 0.85, "ops": [{"op": "ghost", "key": "Base", "dx": -6, "dy": 0, "tint": "582858"}]},
                    {"key": "Run_B", "dur": 0.9, "ops": [{"op": "shift", "dx": 3, "dy": 0}, {"op": "ghost", "key": "Run_A", "dx": -9, "dy": 0, "tint": "9e2034"}, {"op": "ghost", "key": "Base", "dx": -14, "dy": 0, "tint": "582858"}]},
                    {"key": "Atk", "dur": 1.15, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "ghost", "key": "Run_B", "dx": -6, "dy": 0, "tint": "582858"}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Assassin/Shinobi",
        "logical_body_height": 38,
        "base_target_h": 40,
        "n_colors": 18,
        "base_src": str(ART / "shinobi_base_1795799427014.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "shinobi_run_a_1795799444229.jpg"), "height": 39},
            "Run_B": {"src": str(ART / "shinobi_run_b_1795799452972.jpg"), "height": 39},
            "Atk": {"src": str(ART / "shinobi_atk_1795799461189.jpg"), "height": 40},
            "Death_Down": {"src": str(ART / "shinobi_death_down_1795799470270.jpg"), "height": 20},
        },
        "idle_rig": {
            "mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 72,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [{"name": "headband", "rect": [55, 64, 72, 76], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8}],
        },
        "actions": {
            "run": std_run(12.0),
            "attack1": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "arc", "center": [88, 78], "rx": 24, "ry": 16, "start": -80, "end": 55, "th": 4.0, "outer": "a83474", "inner": "dce4f0", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.2},
                    {"key": "Atk", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "shurikenthrow": {
                "fps": 12.0, "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.0, "ops": [{"op": "shift", "dx": -2, "dy": -1}]},
                    {"key": "Atk", "dur": 0.8, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "burst", "points": [[106, 76, "dce8f4", 1], [112, 74, "ffffff", 0], [110, 80, "a83474", 0]]}]},
                    {"key": "Atk", "dur": 1.2},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
]


def main() -> None:
    for recipe in RECIPES:
        rep = build_batch_1x.build_and_publish_unit(recipe)
        print("PUBLISHED:", json.dumps(rep, ensure_ascii=False))

    backup = Path("archive/character_revisions/pixel_1x_overhaul_20261127")
    def crop_norm(im, pd, lb=72, out=216):
        bp = lb * pd
        patch = Image.new("RGBA", (bp, bp), (0, 0, 0, 0))
        patch.paste(im, (-(81*pd - bp//2), -(101*pd - int(bp*0.88))))
        return patch.resize((out, out), Image.NEAREST)
    cell, hdr = 216, 24
    sheet = Image.new("RGBA", (6 * cell, 2 * (cell + hdr)), (236, 229, 212, 255))
    d = ImageDraw.Draw(sheet)
    for ci, rec in enumerate(RECIPES):
        rel = rec["unit_id"]
        un = rel.split("/")[-1]
        x0 = ci * cell
        sheet.alpha_composite(crop_norm(Image.open(backup / f"assets/sprites/{rel}/Idle/000.png").convert("RGBA"), 2), (x0, hdr))
        d.rectangle([x0, 0, x0+cell, hdr], fill=(120, 44, 42, 255)); d.text((x0+6, 5), f"BEFORE 2x: {un}", fill=(252,240,236,255))
        y1 = cell + hdr
        sheet.alpha_composite(crop_norm(Image.open(f"assets/characters/{character_path(rel)}/Idle/000.png").convert("RGBA"), 1), (x0, y1+hdr))
        d.rectangle([x0, y1, x0+cell, y1+hdr], fill=(42, 78, 92, 255)); d.text((x0+6, y1+5), f"AFTER 1x: {un}", fill=(240,248,252,255))
    sheet.save(ART / "batch4_before_after.png")
    print("Saved batch4_before_after.png")


if __name__ == "__main__":
    main()
