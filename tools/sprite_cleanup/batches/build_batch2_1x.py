#!/usr/bin/env python3
import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Assemble and publish Ronin + Batch 2 Warlocks (Chronomancer, Pyromancer, Electromancer, Archon)."""
from __future__ import annotations

import json
from pathlib import Path

from asset_paths import ROOT
import build_batch_1x

ART = Path("/Users/wangyanlin/.gemini/antigravity/brain/4338a5e2-e82f-4f2d-aa6d-797eda6d34c6")


def raw(unit: str, pose: str) -> str:
    return str(ROOT / f"docs/animation/sprite/concepts/{unit}/pixel_1x_20261127/raw/{pose}/000.png")


RECIPES = [
    {
        "unit_id": "Humans/Samurai/Ronin",
        "logical_body_height": 50,
        "base_target_h": 52,
        "n_colors": 18,
        "base_src": raw("Ronin", "Base"),
        "keyframes": {
            "Run_A": {"src": raw("Ronin", "Run_A"), "height": 49},
            "Run_B": {"src": raw("Ronin", "Run_B"), "height": 49},
            "Atk1_Slash": {"src": raw("Ronin", "Atk1_Slash"), "height": 46},
            "Atk2_Rise": {"src": raw("Ronin", "Atk2_Rise"), "height": 55},
            "Death_Mid": {"src": str(ART / "ronin_death_mid_1795798953170.jpg"), "height": 42},
            "Death_Down": {"src": str(ART / "ronin_death_down_1795798961805.jpg"), "height": 24},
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
                {"name": "obi_tail", "rect": [58, 72, 73, 91], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
            ],
        },
        "actions": {
            "run": {
                "fps": 11.5,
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
                "fps": 12.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.75},
                    {"key": "Base", "dur": 1.25, "ops": [{"op": "shift", "dx": -2, "dy": 1}]},
                    {
                        "key": "Atk1_Slash",
                        "dur": 0.7,
                        "ops": [
                            {"op": "shift", "dx": 3, "dy": 0},
                            {"op": "arc", "center": [88, 78], "rx": 32, "ry": 14, "start": -48, "end": 40, "th": 4.8, "outer": "8c2c3c", "inner": "dce8f4", "tip": "ffffff"},
                        ],
                    },
                    {
                        "key": "Atk1_Slash",
                        "dur": 1.3,
                        "ops": [
                            {"op": "shift", "dx": 3, "dy": 0},
                            {"op": "arc", "center": [90, 78], "rx": 30, "ry": 12, "start": -15, "end": 35, "th": 2.2, "outer": "8c2c3c", "inner": "dce8f4"},
                        ],
                    },
                    {"key": "Atk1_Slash", "dur": 0.9},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "attack2": {
                "fps": 11.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Atk1_Slash", "dur": 1.1, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {
                        "key": "Atk2_Rise",
                        "dur": 0.75,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [86, 72], "rx": 28, "ry": 26, "start": 65, "end": -105, "th": 4.8, "outer": "48688c", "inner": "dcecf8", "tip": "ffffff"},
                        ],
                    },
                    {
                        "key": "Atk2_Rise",
                        "dur": 1.25,
                        "ops": [
                            {"op": "shift", "dx": 2, "dy": 0},
                            {"op": "arc", "center": [88, 70], "rx": 26, "ry": 24, "start": -25, "end": -105, "th": 2.2, "outer": "48688c", "inner": "dcecf8"},
                        ],
                    },
                    {"key": "Atk2_Rise", "dur": 0.9},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "dash": {
                "fps": 12.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.7},
                    {"key": "Run_A", "dur": 0.9, "ops": [{"op": "ghost", "key": "Base", "dx": -6, "dy": 0, "tint": "48688c"}]},
                    {"key": "Atk1_Slash", "dur": 1.1, "ops": [{"op": "shift", "dx": 2, "dy": 0}, {"op": "ghost", "key": "Run_A", "dx": -7, "dy": 0, "tint": "9c3244"}, {"op": "ghost", "key": "Base", "dx": -12, "dy": 0, "tint": "48688c"}]},
                    {"key": "Run_B", "dur": 0.9, "ops": [{"op": "ghost", "key": "Atk1_Slash", "dx": -5, "dy": 0, "tint": "9c3244"}]},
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
                    {"key": "Death_Mid", "dur": 1.0, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Warlock/Chronomancer",
        "logical_body_height": 61,
        "base_target_h": 61,
        "n_colors": 18,
        "base_src": str(ART / "chronomancer_base_1795798957253.jpg"),
        "keyframes": {
            "Run_A": {"src": str(ART / "chronomancer_run_a_1795798980595.jpg"), "height": 59},
            "Run_B": {"src": str(ART / "chronomancer_run_b_1795798989282.jpg"), "height": 59},
            "Atk": {"src": str(ART / "chronomancer_atk_1795799001106.jpg"), "height": 60},
            "Rewind": {"src": str(ART / "chronomancer_rewind_1795799008893.jpg"), "height": 63},
            "Death_Mid": {"src": str(ART / "chronomancer_death_mid_1795799017010.jpg"), "height": 50},
            "Death_Down": {"src": str(ART / "chronomancer_death_down_1795799026200.jpg"), "height": 26},
        },
        "idle_rig": {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 8.0,
            "torso_split_y": 89,
            "head_split_y": 56,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [
                {"name": "robe_hem", "rect": [58, 72, 72, 95], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
            ],
        },
        "actions": {
            "run": {
                "fps": 10.5,
                "loop": True,
                "frames": [
                    {"key": "Run_A"},
                    {"key": "Run_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_B"},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Run_A"},
                    {"key": "Run_B", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                ],
            },
            "attack": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Atk", "dur": 0.85, "ops": [{"op": "arc", "center": [104, 66], "rx": 12, "ry": 12, "start": -160, "end": 160, "th": 2.4, "outer": "389888", "inner": "f4d678", "tip": "fffce0"}]},
                    {"key": "Atk", "dur": 1.3},
                    {"key": "Atk", "dur": 0.95, "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "time_rewind": {
                "fps": 9.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Rewind", "dur": 1.1},
                    {"key": "Rewind", "dur": 1.25, "ops": [{"op": "arc", "center": [81, 66], "rx": 24, "ry": 24, "start": -175, "end": 175, "th": 2.4, "outer": "389888", "inner": "f4d678", "tip": "fffce0"}]},
                    {"key": "Rewind", "dur": 1.3, "ops": [{"op": "arc", "center": [81, 66], "rx": 28, "ry": 28, "start": -150, "end": 150, "th": 2.0, "outer": "389888", "inner": "98e8d4"}]},
                    {"key": "Rewind", "dur": 1.0},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -2, "dy": 0}]},
                    {"key": "Death_Mid", "dur": 1.3},
                    {"key": "Death_Mid", "dur": 1.0, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Warlock/Pyromancer",
        "logical_body_height": 61,
        "base_target_h": 62,
        "n_colors": 18,
        "base_src": str(ART / "pyromancer_base_1795798961485.jpg"),
        "keyframes": {
            "Walk_A": {"src": str(ART / "pyromancer_walk_a_1795798981122.jpg"), "height": 61},
            "Walk_B": {"src": str(ART / "pyromancer_walk_b_1795798989370.jpg"), "height": 61},
            "Atk": {"src": str(ART / "pyromancer_atk_1795799029539.jpg"), "height": 64},
            "Death_Mid": {"src": str(ART / "pyromancer_death_mid_1795799005235.jpg"), "height": 54},
            "Death_Down": {"src": str(ART / "pyromancer_death_down_1795799013248.jpg"), "height": 26},
        },
        "idle_rig": {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 8.0,
            "torso_split_y": 89,
            "head_split_y": 56,
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [
                {"name": "robe_tail", "rect": [58, 74, 72, 95], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
            ],
        },
        "actions": {
            "walk": {
                "fps": 9.5,
                "loop": True,
                "frames": [
                    {"key": "Walk_A"},
                    {"key": "Walk_A", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Base"},
                    {"key": "Walk_B"},
                    {"key": "Walk_B", "ops": [{"op": "shift", "dx": 1, "dy": -1}]},
                    {"key": "Base", "ops": [{"op": "shift", "dx": -1, "dy": 0}]},
                ],
            },
            "attack": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Base", "dur": 1.2, "ops": [{"op": "shift", "dx": -1, "dy": -1}]},
                    {"key": "Atk", "dur": 0.8, "ops": [{"op": "arc", "center": [96, 66], "rx": 18, "ry": 16, "start": -95, "end": 75, "th": 4.2, "outer": "c8421a", "inner": "f8a838", "tip": "fff6c4"}]},
                    {"key": "Atk", "dur": 1.35, "ops": [{"op": "burst", "points": [[108, 66, "f8a838", 2], [108, 66, "fff6c4", 1], [114, 62, "c8421a", 1], [112, 72, "f8a838", 0]]}]},
                    {"key": "Atk", "dur": 0.95},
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
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -2}]},
                    {"key": "Death_Down", "dur": 1.0},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Warlock/Electromancer",
        "logical_body_height": 61,
        "base_target_h": 58,
        "base_offset": [0, -4],
        "n_colors": 18,
        "base_src": str(ART / "electromancer_base_1795798966410.jpg"),
        "keyframes": {
            "Atk": {"src": str(ART / "electromancer_atk_1795798987438.jpg"), "height": 58, "offset": [0, -4]},
            "Death_Mid": {"src": str(ART / "electromancer_death_mid_1795798995601.jpg"), "height": 48},
            "Death_Down": {"src": str(ART / "electromancer_death_down_1795799003117.jpg"), "height": 25},
        },
        "idle_rig": {
            "mode": "floating",
            "n_frames": 8,
            "fps": 7.5,
            "hover_curve": [0, 0, -1, -1, -2, -1, -1, 0],
            "tail_split_y": 84,
            "tail_dx_curve": [0, 0, -1, -1, 0, 0, 0, 0],
        },
        "actions": {
            "float": {"synth": "floating_move", "lean_px": 2, "n_frames": 6, "fps": 10.0, "loop": True},
            "attack": {
                "fps": 11.0,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.8},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -2, "dy": -1}]},
                    {"key": "Atk", "dur": 0.75, "ops": [{"op": "arc", "center": [98, 66], "rx": 20, "ry": 14, "start": -70, "end": 70, "th": 3.8, "outer": "3888c8", "inner": "9ceeff", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.3, "ops": [{"op": "burst", "points": [[110, 64, "9ceeff", 1], [116, 62, "ffffff", 0], [114, 70, "3888c8", 1], [104, 58, "9ceeff", 0]]}]},
                    {"key": "Atk", "dur": 0.95},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -2, "dy": 2}]},
                    {"key": "Death_Mid", "dur": 1.3},
                    {"key": "Death_Mid", "dur": 1.0, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
                    {"key": "Death_Down", "dur": 1.8},
                ],
            },
        },
    },
    {
        "unit_id": "Humans/Warlock/Archon",
        "logical_body_height": 61,
        "base_target_h": 62,
        "base_offset": [0, -4],
        "n_colors": 18,
        "base_src": str(ART / "archon_base_1795798972455.jpg"),
        "keyframes": {
            "Atk": {"src": str(ART / "archon_atk_1795798992671.jpg"), "height": 62, "offset": [0, -4]},
            "Death_Mid": {"src": str(ART / "archon_death_mid_1795799000088.jpg"), "height": 50},
            "Death_Down": {"src": str(ART / "archon_death_down_1795799005939.jpg"), "height": 26},
        },
        "idle_rig": {
            "mode": "floating",
            "n_frames": 8,
            "fps": 7.5,
            "hover_curve": [0, 0, -1, -1, -2, -1, -1, 0],
            "tail_split_y": 84,
            "tail_dx_curve": [0, 0, -1, -1, 0, 0, 0, 0],
        },
        "actions": {
            "hover": {"synth": "floating_move", "lean_px": 2, "n_frames": 6, "fps": 10.0, "loop": True},
            "attack": {
                "fps": 10.5,
                "loop": False,
                "frames": [
                    {"key": "Base", "dur": 0.85},
                    {"key": "Base", "dur": 1.15, "ops": [{"op": "shift", "dx": -1, "dy": -1}]},
                    {"key": "Atk", "dur": 0.8, "ops": [{"op": "arc", "center": [102, 64], "rx": 14, "ry": 14, "start": -175, "end": 175, "th": 2.6, "outer": "7e44a8", "inner": "e0b8ff", "tip": "ffffff"}]},
                    {"key": "Atk", "dur": 1.35, "ops": [{"op": "arc", "center": [104, 64], "rx": 18, "ry": 18, "start": -145, "end": 145, "th": 2.0, "outer": "7e44a8", "inner": "e0b8ff"}]},
                    {"key": "Atk", "dur": 0.95},
                    {"key": "Base", "dur": 0.9},
                ],
            },
            "death": {
                "fps": 8.0,
                "loop": False,
                "frames": [
                    {"key": "Hit_Flash", "dur": 0.7},
                    {"key": "Base", "dur": 0.9, "ops": [{"op": "shift", "dx": -2, "dy": 2}]},
                    {"key": "Death_Mid", "dur": 1.3},
                    {"key": "Death_Mid", "dur": 1.0, "ops": [{"op": "shift", "dx": 0, "dy": 1}]},
                    {"key": "Death_Down", "dur": 0.85, "ops": [{"op": "shift", "dx": 0, "dy": -1}]},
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
