#!/usr/bin/env python3
import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Assemble and publish Batch 3 Rangers (Ballista, Trapper, Windrunner, Cannoneer, Falconer, Sharpshooter)."""
from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw

from asset_paths import character_path, ROOT
import build_batch_1x

ART = Path("/Users/wangyanlin/.gemini/antigravity/brain/4338a5e2-e82f-4f2d-aa6d-797eda6d34c6")


def std_run(fps: float = 11.0) -> dict:
    return {
        "fps": fps,
        "loop": True,
        "frames": [
            {"key": "Run_A"},
            {"key": "Run_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
            {"key": "Run_B"},
            {"key": "Run_B", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
            {"key": "Run_A"},
            {"key": "Run_B", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
        ],
    }


def std_death_from_down() -> dict:
    return {
        "fps": 8.0,
        "loop": False,
        "frames": [
            {"key": "Hit_Flash", "dur": 0.7},
            {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
            {"key": "Base", "dur": 0.95, "ops": [{"op": "shift", "dx": -4, "dy": 3}]},
            {"key": "Death_Down", "dur": 0.9, "ops": [{"op": "shift", "dx": -1, "dy": -3}]},
            {"key": "Death_Down", "dur": 1.0},
            {"key": "Death_Down", "dur": 1.8},
        ],
    }


RECIPES = [
    {
        "unit_id": "Humans/Ranger/Ballista",
        "logical_body_height": 48,
        "base_target_h": 48,
        "n_colors": 18,
        "base_src": str(ART / "ballista_base_1795799184828.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "ballista_run_a_1795799203222.jpg"), "height": 48},
            "Run_B": {"src": str(ART / "ballista_run_b_1795799246617.jpg"), "height": 48},
            "Atk": {"src": str(ART / "ballista_atk_1795799219445.jpg"), "height": 48},
            "Death_Down": {"src": str(ART / "ballista_death_down_1795799227209.jpg"), "height": 24},
        },
        "idle_rig": {"mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 89, "head_split_y": 66, "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0], "secondary_regions": []},
        "actions": {
            "run": std_run(10.5),
            "attack": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Base", "dur": 1.25, "ops": [{"op": "shift", "dx": 1, "dy": 0}]},
                    {"key": "Atk", "dur": 0.8, "ops": [{"op": "shift", "dx": -2, "dy": 0}, {"op": "arc", "center": [104, 76], "rx": 14, "ry": 14, "start": -68, "end": 68, "th": 3.0, "outer": "b88848", "inner": "d8be80", "tip": "f2eace"}, {"op": "burst", "points": [[112, 76, "f2eace", 1], [116, 76, "d8be80", 0]]}]},
                    {"key": "Atk", "dur": 1.25, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 1.0, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Ranger/Trapper",
        "logical_body_height": 40,
        "base_target_h": 42,
        "n_colors": 18,
        "base_src": str(ART / "trapper_base_1795799190609.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "trapper_run_a_1795799214236.jpg"), "height": 41},
            "Run_B": {"src": str(ART / "trapper_run_b_1795799223546.jpg"), "height": 42},
            "Atk": {"src": str(ART / "trapper_atk_1795799232031.jpg"), "height": 42},
            "Place": {"src": str(ART / "trapper_place_1795799240501.jpg"), "height": 34},
            "Death_Down": {"src": str(ART / "trapper_death_down_1795799248029.jpg"), "height": 21},
        },
        "idle_rig": {"mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 71, "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0], "secondary_regions": []},
        "actions": {
            "run": std_run(11.5),
            "attack": {
                "fps": 11.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "arc", "center": [88, 80], "rx": 22, "ry": 15, "start": -75, "end": 55, "th": 3.8, "outer": "5c8848", "inner": "d8e4c8", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.2},
                    {"key": "Atk", "dur": 0.9, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "trap_place": {
                "fps": 9.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Place", "dur": 1.0, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Place", "dur": 1.35, "ops": [{"op": "burst", "points": [[98, 100, "c8d0d8", 1], [102, 99, "fff6d0", 0], [95, 100, "689c48", 0]]}]},
                    {"key": "Place", "dur": 1.25},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -1, "dy": 1}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Ranger/Windrunner",
        "logical_body_height": 40,
        "base_target_h": 43,
        "n_colors": 18,
        "base_src": str(ART / "windrunner_base_1795799195407.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "windrunner_run_a_1795799215590.jpg"), "height": 42},
            "Run_B": {"src": str(ART / "windrunner_run_b_1795799223455.jpg"), "height": 42},
            "Atk": {"src": str(ART / "windrunner_atk_1795799231291.jpg"), "height": 43},
            "Death_Down": {"src": str(ART / "windrunner_death_down_1795799239984.jpg"), "height": 21},
        },
        "idle_rig": {
            "mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 71,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [{"name": "emerald_cloak", "rect": [56, 74, 72, 95], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8}],
        },
        "actions": {
            "run": std_run(12.0),  # Fixes legacy 48 FPS bug!
            "attack1": {
                "fps": 12.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Atk", "dur": 1.15, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "arc", "center": [96, 76], "rx": 16, "ry": 15, "start": -68, "end": 68, "th": 3.0, "outer": "488870", "inner": "9cd4be", "tip": "f2eace"}]},
                    {"key": "Atk", "dur": 1.15},
                    {"key": "Base", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "attack2": {
                "fps": 12.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Atk", "dur": 1.1, "ops": [{"op": "shift", "dx": -1, "dy": -2}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "shift", "dx": 1, "dy": -2}, {"op": "arc", "center": [96, 74], "rx": 16, "ry": 14, "start": -65, "end": 65, "th": 3.0, "outer": "3c9870", "inner": "a8f4d0", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.15, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Base", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Ranger/Cannoneer",
        "logical_body_height": 48,
        "base_target_h": 49,
        "n_colors": 18,
        "base_src": str(ART / "cannoneer_base_1795799196303.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "cannoneer_run_a_1795799213358.jpg"), "height": 48},
            "Run_B": {"src": str(ART / "cannoneer_run_b_1795799221498.jpg"), "height": 48},
            "Atk": {"src": str(ART / "cannoneer_atk_1795799252932.jpg"), "height": 50},
            "Death_Down": {"src": str(ART / "cannoneer_death_down_1795799238380.jpg"), "height": 25},
        },
        "idle_rig": {"mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 89, "head_split_y": 65, "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0], "secondary_regions": []},
        "actions": {
            "run": std_run(10.0),
            "attack": {
                "fps": 10.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Base", "dur": 1.3, "ops": [{"op": "shift", "dx": 1, "dy": 1}]},
                    {"key": "Atk", "dur": 0.8, "ops": [{"op": "shift", "dx": -3, "dy": 0}, {"op": "burst", "points": [[112, 68, "f8a838", 2], [116, 68, "fff8d4", 1], [118, 66, "ffffff", 0], [110, 64, "c84820", 1]]}]},
                    {"key": "Atk", "dur": 1.35, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Base", "dur": 1.0, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Ranger/Falconer",
        "logical_body_height": 42,
        "base_target_h": 44,
        "n_colors": 18,
        "base_src": str(ART / "falconer_base_1795799202415.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "falconer_run_a_1795799224249.jpg"), "height": 43},
            "Run_B": {"src": str(ART / "falconer_run_b_1795799232570.jpg"), "height": 43},
            "Atk_Cmd": {"src": str(ART / "falconer_atk_cmd_1795799240915.jpg"), "height": 46},
            "Atk_Bow": {"src": str(ART / "falconer_atk_bow_1795799249668.jpg"), "height": 44},
            "Death_Down": {"src": str(ART / "falconer_death_down_1795799256756.jpg"), "height": 22},
        },
        "idle_rig": {"mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 68, "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0], "secondary_regions": []},
        "actions": {
            "run": std_run(11.5),
            "attack": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Atk_Cmd", "dur": 0.85, "ops": [{"op": "arc", "center": [96, 68], "rx": 18, "ry": 12, "start": -55, "end": 45, "th": 2.8, "outer": "9e7840", "inner": "f0dc98", "tip": "ffffff"}]},
                    {"key": "Atk_Cmd", "dur": 1.3},
                    {"key": "Atk_Cmd", "dur": 0.95, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "attack_bow": {
                "fps": 11.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Atk_Bow", "dur": 1.2, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Atk_Bow", "dur": 0.75, "ops": [{"op": "burst", "points": [[104, 74, "f0dc98", 1], [108, 74, "ffffff", 0]]}]},
                    {"key": "Atk_Bow", "dur": 1.2},
                    {"key": "Base", "dur": 0.9},
                    {"key": "Base", "dur": 0.85},
                ],
            },
            "death": std_death_from_down(),
        },
    },
    {
        "unit_id": "Humans/Ranger/Sharpshooter",
        "logical_body_height": 40,
        "base_target_h": 44,
        "n_colors": 18,
        "base_src": str(ART / "sharpshooter_base_1795799208757.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "sharpshooter_run_a_1795799226736.jpg"), "height": 43},
            "Run_B": {"src": str(ART / "sharpshooter_run_b_1795799235004.jpg"), "height": 43},
            "Atk": {"src": str(ART / "sharpshooter_atk_1795799243107.jpg"), "height": 38},
            "Death_Down": {"src": str(ART / "sharpshooter_death_down_1795799249935.jpg"), "height": 21},
        },
        "idle_rig": {"mode": "grounded", "n_frames": 8, "fps": 8.0, "torso_split_y": 90, "head_split_y": 70, "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0], "secondary_regions": []},
        "actions": {
            "run": std_run(11.5),
            "attack": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Atk", "dur": 1.45, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "arc", "center": [100, 80], "rx": 15, "ry": 13, "start": -62, "end": 62, "th": 3.0, "outer": "8c9868", "inner": "d8d4a0", "tip": "f2eace"}, {"op": "burst", "points": [[112, 80, "f2eace", 1], [117, 80, "d8d4a0", 0]]}]},
                    {"key": "Atk", "dur": 1.25},
                    {"key": "Base", "dur": 0.95},
                    {"key": "Base", "dur": 0.85},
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

    # Build Batch 3 visual comparison
    backup = Path("archive/character_revisions/pixel_1x_overhaul_20261127")
    def crop_norm(im, pd, lb=76, out=228):
        bp = lb * pd
        patch = Image.new("RGBA", (bp, bp), (0, 0, 0, 0))
        patch.paste(im, (-(81*pd - bp//2), -(101*pd - int(bp*0.88))))
        return patch.resize((out, out), Image.NEAREST)
    cell, hdr = 228, 24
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
    sheet.save(ART / "batch3_before_after.png")
    print("Saved batch3_before_after.png")


if __name__ == "__main__":
    main()
