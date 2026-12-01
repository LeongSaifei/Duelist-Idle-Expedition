#!/usr/bin/env python3
import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Assemble and publish Batch 1 complete units: Kensei, Inquisitor, Guardian, Banneret."""
from __future__ import annotations

import json
from pathlib import Path

from asset_paths import ROOT
import build_batch_1x


def raw(unit: str, pose: str) -> str:
    return str(ROOT / f"docs/animation/sprite/concepts/{unit}/pixel_1x_20261127/raw/{pose}/000.png")


RECIPES = [
    {
        "unit_id": "Humans/Samurai/Kensei",
        "logical_body_height": 52,
        "base_target_h": 58,
        "n_colors": 18,
        "base_src": raw("Kensei", "Base"),
        "keyframes": {
            "Run_A": {"src": raw("Kensei", "Run_A"), "height": 56},
            "Run_B": {"src": raw("Kensei", "Run_B"), "height": 54},
            "Atk1_Wind": {"src": raw("Kensei", "Atk1_Wind"), "height": 63},
            "Atk2_Smash": {"src": raw("Kensei", "Atk2_Smash"), "height": 56},
            "Death_Mid": {"src": raw("Kensei", "Death_Mid"), "height": 48},
            "Death_Down": {"src": raw("Kensei", "Death_Down"), "height": 27},
        },
        "idle_rig": {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 7.5,
            "torso_split_y": 86,
            "head_split_y": 60,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [],
        },
        "actions": {
            "run": {
                "fps": 10.5,
                "loop": True,
                "frames": [
                    {"key": "Run_A"},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_B"},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": 1, "dy": 0}]},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                ],
            },
            "attack1": {
                "fps": 11.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Atk1_Wind", "dur": 1.35},
                    {
                        "key": "Atk2_Smash",
                        "dur": 0.75,
                        "ops": [
                            {"op": "arc", "center": [84, 70], "rx": 32, "ry": 28, "start": -115, "end": 42, "th": 5.4, "outer": "8a3038", "inner": "dce4ec", "tip": "fff8dc"},
                        ],
                    },
                    {
                        "key": "Atk2_Smash",
                        "dur": 1.3,
                        "ops": [
                            {"op": "arc", "center": [86, 72], "rx": 31, "ry": 25, "start": -40, "end": 45, "th": 2.6, "outer": "8a3038", "inner": "dce4ec"},
                        ],
                    },
                    {"key": "Atk2_Smash", "dur": 0.95, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "attack2": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Atk1_Wind", "dur": 1.45, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {
                        "key": "Atk2_Smash",
                        "dur": 0.75,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [86, 72], "rx": 34, "ry": 29, "start": -110, "end": 48, "th": 6.0, "outer": "b44432", "inner": "f4b860", "tip": "fff6d4"},
                        ],
                    },
                    {
                        "key": "Atk2_Smash",
                        "dur": 1.4,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 1},
                            {"op": "burst", "points": [[102, 100, "f4b860", 1], [108, 99, "fff6d4", 0], [96, 100, "b44432", 1], [112, 100, "b44432", 0]]},
                        ],
                    },
                    {"key": "Atk2_Smash", "dur": 1.0},
                    {"key": "Base", "dur": 0.95},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Death_Mid", "dur": 1.35},
                    {"key": "Death_Mid", "dur": 1.05, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Knight/Inquisitor",
        "logical_body_height": 52,
        "base_target_h": 52,
        "n_colors": 18,
        "base_src": raw("Inquisitor", "Base"),
        "keyframes": {
            "Run_A": {"src": raw("Inquisitor", "Run_A"), "height": 51},
            "Run_B": {"src": raw("Inquisitor", "Run_B"), "height": 51},
            "Atk_Flail": {"src": raw("Inquisitor", "Atk_Flail"), "height": 52},
            "Silence_Cast": {"src": raw("Inquisitor", "Silence_Cast"), "height": 52},
            "Death_Mid": {"src": raw("Inquisitor", "Death_Mid"), "height": 49},
            "Death_Down": {"src": raw("Inquisitor", "Death_Down"), "height": 25},
        },
        "idle_rig": {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 8.0,
            "torso_split_y": 87,
            "head_split_y": 64,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [
                {"name": "flail_sway", "rect": [55, 76, 70, 99], "dx_curve": [0, -1, -1, 0, 0, 1, 0, 0], "dy_curve": [0] * 8},
            ],
        },
        "actions": {
            "run": {
                "fps": 11.0,
                "loop": True,
                "frames": [
                    {"key": "Run_A"},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_B"},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 0, "dy": 0}]},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                ],
            },
            "attack": {
                "fps": 11.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.25, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {
                        "key": "Atk_Flail",
                        "dur": 0.75,
                        "ops": [
                            {"op": "arc", "center": [86, 74], "rx": 28, "ry": 24, "start": -115, "end": 55, "th": 5.0, "outer": "b83c1c", "inner": "f4a038", "tip": "fff4b8"},
                        ],
                    },
                    {
                        "key": "Atk_Flail",
                        "dur": 1.3,
                        "ops": [
                            {"op": "arc", "center": [88, 76], "rx": 27, "ry": 21, "start": -35, "end": 58, "th": 2.4, "outer": "b83c1c", "inner": "f4a038"},
                        ],
                    },
                    {"key": "Atk_Flail", "dur": 0.95, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "silence_cast": {
                "fps": 9.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Silence_Cast", "dur": 1.15, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {
                        "key": "Silence_Cast",
                        "dur": 1.0,
                        "ops": [
                            {"op": "burst", "points": [[104, 68, "d83878", 2], [104, 68, "ff9cc8", 1], [104, 68, "ffffff", 0], [104, 61, "d83878", 0], [104, 75, "d83878", 0], [111, 68, "d83878", 0]]},
                        ],
                    },
                    {
                        "key": "Silence_Cast",
                        "dur": 1.35,
                        "ops": [
                            {"op": "arc", "center": [104, 68], "rx": 11, "ry": 11, "start": -175, "end": 175, "th": 2.2, "outer": "a82864", "inner": "ff8ec4", "tip": "ffffff"},
                        ],
                    },
                    {"key": "Silence_Cast", "dur": 1.0},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Death_Mid", "dur": 1.0, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Death_Mid", "dur": 1.15, "ops": [{"op": "shift", "dx": -3, "dy": 2}]},
                    {"key": "Death_Down", "dur": 0.9, "ops": [{"op": "shift", "dx": -1, "dy": -2}]},
                    {"key": "Death_Down", "dur": 1.0},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Knight/Guardian",
        "logical_body_height": 52,
        "base_target_h": 59,
        "n_colors": 18,
        "base_src": raw("Guardian", "Base"),
        "keyframes": {
            "Run_A": {"src": raw("Guardian", "Run_A"), "height": 58},
            "Run_B": {"src": raw("Guardian", "Run_B"), "height": 58},
            "Atk_Thrust": {"src": raw("Guardian", "Atk_Thrust"), "height": 55},
            "Block": {"src": raw("Guardian", "Block"), "height": 57},
            "Death_Mid": {"src": raw("Guardian", "Death_Mid"), "height": 52},
            "Death_Down": {"src": raw("Guardian", "Death_Down"), "height": 26},
        },
        "idle_rig": {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 8.0,
            "torso_split_y": 87,
            "head_split_y": 60,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [
                {"name": "helm_plume", "rect": [60, 44, 74, 58], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
            ],
        },
        "actions": {
            "run": {
                "fps": 11.0,
                "loop": True,
                "frames": [
                    {"key": "Run_A"},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_B"},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 0, "dy": 0}]},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                ],
            },
            "attack1": {
                "fps": 11.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.25, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {
                        "key": "Atk_Thrust",
                        "dur": 0.75,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [92, 68], "rx": 28, "ry": 12, "start": -45, "end": 42, "th": 4.6, "outer": "5882b0", "inner": "dcecf8", "tip": "fff8d4"},
                        ],
                    },
                    {
                        "key": "Atk_Thrust",
                        "dur": 1.3,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [94, 68], "rx": 26, "ry": 10, "start": -15, "end": 35, "th": 2.4, "outer": "5882b0", "inner": "dcecf8"},
                        ],
                    },
                    {"key": "Atk_Thrust", "dur": 0.95},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "attack2": {
                "fps": 11.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.3, "ops": [{"op": "shift", "dx": -2, "dy": -1}]},
                    {
                        "key": "Atk_Thrust",
                        "dur": 0.75,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [88, 70], "rx": 32, "ry": 26, "start": -110, "end": 48, "th": 5.2, "outer": "c49a38", "inner": "f6df88", "tip": "fffbe4"},
                        ],
                    },
                    {
                        "key": "Atk_Thrust",
                        "dur": 1.3,
                        "ops": [
                            {"op": "shift", "dx": 1, "dy": 0},
                            {"op": "arc", "center": [90, 72], "rx": 30, "ry": 23, "start": -35, "end": 48, "th": 2.6, "outer": "c49a38", "inner": "f6df88"},
                        ],
                    },
                    {"key": "Atk_Thrust", "dur": 0.95},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "block": {
                "fps": 10.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Block", "dur": 1.0, "ops": [{"op": "shift", "dx": -1, "dy": 1}]},
                    {
                        "key": "Block",
                        "dur": 1.4,
                        "ops": [
                            {"op": "shift", "dx": -2, "dy": 1},
                            {"op": "arc", "center": [88, 74], "rx": 18, "ry": 24, "start": -72, "end": 72, "th": 3.4, "outer": "4c78b4", "inner": "c4e4ff", "tip": "fff8d4"},
                        ],
                    },
                    {
                        "key": "Block",
                        "dur": 1.4,
                        "ops": [
                            {"op": "shift", "dx": -2, "dy": 1},
                            {"op": "arc", "center": [89, 74], "rx": 19, "ry": 24, "start": -60, "end": 60, "th": 2.2, "outer": "c49a38", "inner": "f6df88"},
                        ],
                    },
                    {"key": "Block", "dur": 1.0, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Death_Mid", "dur": 1.35},
                    {"key": "Death_Mid", "dur": 1.05, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Knight/Banneret",
        "logical_body_height": 50,
        "base_target_h": 68,
        "n_colors": 18,
        "base_src": raw("Banneret", "Base"),
        "keyframes": {
            "Run_A": {"src": raw("Banneret", "Run_A"), "height": 62},
            "Run_B": {"src": raw("Banneret", "Run_B"), "height": 62},
            "Atk_Spear": {"src": raw("Banneret", "Atk_Spear"), "height": 53},
            "FlagPlant": {"src": raw("Banneret", "FlagPlant"), "height": 67},
            "Death_Mid": {"src": raw("Banneret", "Death_Mid"), "height": 60},
            "Death_Down": {"src": raw("Banneret", "Death_Down"), "height": 30},
        },
        "idle_rig": {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 8.0,
            "torso_split_y": 87,
            "head_split_y": 62,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [
                {"name": "banner_pennant", "rect": [55, 34, 92, 54], "dx_curve": [0, -1, -1, 0, 0, 1, 0, 0], "dy_curve": [0] * 8},
                {"name": "crimson_cape", "rect": [46, 66, 70, 92], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
            ],
        },
        "actions": {
            "run": {
                "fps": 11.0,
                "loop": True,
                "frames": [
                    {"key": "Run_A"},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_B"},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 0, "dy": 0}]},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                ],
            },
            "attack1": {
                "fps": 11.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.25, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {
                        "key": "Atk_Spear",
                        "dur": 0.75,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [96, 66], "rx": 28, "ry": 10, "start": -38, "end": 35, "th": 4.4, "outer": "9e2838", "inner": "f0d078", "tip": "fffbe0"},
                        ],
                    },
                    {
                        "key": "Atk_Spear",
                        "dur": 1.3,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [98, 66], "rx": 26, "ry": 8, "start": -15, "end": 28, "th": 2.2, "outer": "9e2838", "inner": "f0d078"},
                        ],
                    },
                    {"key": "Atk_Spear", "dur": 0.95},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "flagplant": {
                "fps": 9.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "FlagPlant", "dur": 1.0, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {
                        "key": "FlagPlant",
                        "dur": 1.3,
                        "ops": [
                            {"op": "burst", "points": [[98, 100, "f0d078", 1], [103, 99, "fffbe0", 0], [93, 100, "c43a48", 1], [80, 56, "f0d078", 0], [72, 52, "fffbe0", 0]]},
                        ],
                    },
                    {
                        "key": "FlagPlant",
                        "dur": 1.4,
                        "ops": [
                            {"op": "arc", "center": [84, 72], "rx": 26, "ry": 26, "start": -155, "end": -25, "th": 2.4, "outer": "b83240", "inner": "f0d078", "tip": "fffbe0"},
                        ],
                    },
                    {"key": "FlagPlant", "dur": 1.0},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Death_Mid", "dur": 1.1, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Death_Mid", "dur": 1.1, "ops": [{"op": "shift", "dx": -3, "dy": 2}]},
                    {"key": "Death_Down", "dur": 0.9, "ops": [{"op": "shift", "dx": 0, "dy": -2}]},
                    {"key": "Death_Down", "dur": 1.0},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
]


def main() -> None:
    for recipe in RECIPES:
        rep = build_batch_1x.build_and_publish_unit(recipe)
        print("PUBLISHED:", json.dumps(rep, ensure_ascii=False))


if __name__ == "__main__":
    main()
