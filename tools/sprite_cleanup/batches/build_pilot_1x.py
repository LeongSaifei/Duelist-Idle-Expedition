#!/usr/bin/env python3
import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Assemble and publish the 4 Stage-1 Pilot units + 3 attached VFX at native 1x."""
from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageOps

from asset_paths import character_path, ROOT, RUNTIME_SPRITES
import compose_action_1x
import migrate_vfx_1x
import pixelize_1x
import revise_pixel_1x
import synth_idle_1x

BACKUP_DIR = ROOT / "archive/character_revisions/pixel_1x_overhaul_20261127"
WORK_ROOT = ROOT / ".tools/sprite_cleanup/work/pixel_1x_20261127"


def _vfx_source_dir(rel_subpath: str) -> Path:
    """Read immutable 2x VFX masters from archive backup when re-running idempotently."""
    archived = BACKUP_DIR / "assets/sprites" / rel_subpath
    if archived.is_dir() and any(archived.glob("*.png")):
        return archived
    return RUNTIME_SPRITES / character_path(rel_subpath)


def _save_seq(out_dir: Path, frames: list[Image.Image], durations: list[float]) -> list[dict[str, Any]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    result = []
    for idx, (im, dur) in enumerate(zip(frames, durations)):
        fn = f"{idx:03d}.png"
        p = out_dir / fn
        im.save(p)
        result.append({"file": fn, "src_path": p, "duration": float(dur)})
    return result


def _load_and_pixelize_keys(
    unit_name: str,
    base_target_h: int,
    n_colors: int,
    key_heights: dict[str, int],
) -> tuple[Image.Image, np.ndarray, dict[str, Image.Image]]:
    import rig_bake_1x as _rb
    raw_root = ROOT / f"docs/animation/sprite/concepts/{unit_name}/pixel_1x_20261127/raw"
    base_raw, _, _ = pixelize_1x.pixelize_master_to_canvas(
        raw_root / "Base/000.png",
        target_height=base_target_h,
        canvas=(162, 162),
        pivot=(81, 101),
        n_colors=n_colors,
    )
    base_arr, pal = _rb.harmonize_to_house_style(
        np.asarray(base_raw),
        max_sat=0.56,
        sat_scale=0.82,
        n_colors=14,
    )
    base_im = Image.fromarray(base_arr, "RGBA")
    keys = {}
    for kname, th in key_heights.items():
        im_raw, _, _ = pixelize_1x.pixelize_master_to_canvas(
            raw_root / f"{kname}/000.png",
            target_height=th,
            canvas=(162, 162),
            pivot=(81, 101),
            n_colors=18,
        )
        im_arr, _ = _rb.harmonize_to_house_style(
            np.asarray(im_raw),
            max_sat=0.56,
            sat_scale=0.82,
            locked_palette=pal,
        )
        keys[kname] = Image.fromarray(im_arr, "RGBA")
    return base_im, pal, keys


def _add_steam_burst_fx(im: Image.Image, frame_phase: int) -> Image.Image:
    """Draw crisp 1x pixel steam clouds & ember sparks bursting from SteamGoliath."""
    arr = np.asarray(im.convert("RGBA")).copy()
    h, w = arr.shape[:2]
    steam_light = (232, 228, 214, 255)
    steam_mid = (168, 172, 174, 255)
    ember = (242, 152, 52, 255)
    hot = (255, 226, 128, 255)

    def dot(x: int, y: int, col: tuple[int, int, int, int], r: int = 0) -> None:
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if abs(dx) + abs(dy) <= r + 1:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        arr[ny, nx] = col

    if frame_phase == 1:
        # Chimney + chest core vents start puffing
        for cx, cy in [(64, 42), (71, 38), (82, 65)]:
            dot(cx, cy, steam_light, 1)
            dot(cx + 1, cy - 2, ember, 0)
    elif frame_phase == 2:
        # Peak pressurized steam burst
        for cx, cy, r in [(58, 36, 2), (69, 31, 2), (96, 56, 2), (60, 62, 2), (82, 65, 2)]:
            dot(cx, cy, steam_mid, r)
            dot(cx, cy - 1, steam_light, max(0, r - 1))
        for ex, ey in [(84, 62), (92, 60), (75, 58), (64, 46), (102, 66)]:
            dot(ex, ey, hot, 0)
            dot(ex + 1, ey, ember, 0)
    elif frame_phase == 3:
        # Rising dissipating wisps
        for cx, cy in [(54, 30), (68, 24), (102, 50), (54, 56), (86, 54)]:
            dot(cx, cy, steam_mid, 1)
            dot(cx, cy - 1, steam_light, 0)
    return Image.fromarray(arr, "RGBA")


def build_spellblade() -> dict[str, Any]:
    unit_id = "Humans/Samurai/Spellblade"
    base, pal, k = _load_and_pixelize_keys(
        "Spellblade",
        base_target_h=50,
        n_colors=18,
        key_heights={
            "Run_A": 48,
            "Run_B": 49,
            "Atk1": 50,
            "Atk2": 43,
            "Death_Mid": 41,
            "Death_Down": 25,
        },
    )
    out = WORK_ROOT / "Spellblade/assembled"
    shift = compose_action_1x.shift_sprite
    arc = compose_action_1x.draw_pixel_slash_arc
    ghost = compose_action_1x.overlay_afterimage

    # Idle: feet locked 0px, breathing + ivory haori tail flutter
    idle_rig = {
        "mode": "grounded",
        "n_frames": 8,
        "fps": 8.0,
        "torso_split_y": 87,
        "head_split_y": 65,
        "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
        "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
        "secondary_regions": [
            {"name": "haori_tail", "rect": [55, 76, 73, 94], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
        ],
    }
    idle_f, _ = synth_idle_1x.synthesize_idle_frames(base, idle_rig)
    hit_f, hit_d, hit_fps = compose_action_1x.synthesize_hit_frames(base)

    # Run (6f, 11 fps)
    run_f = [k["Run_A"], shift(k["Run_A"], 1, -1), k["Run_B"], shift(k["Run_B"], 1, 0), shift(k["Run_A"], 0, -1), shift(k["Run_B"], -1, 0)]

    # Attack1: sweeping Blademaster-style bone-ivory & muted ember overhead cleave
    atk1_smear = arc(k["Atk1"], center=(86, 72), radius_x=34, radius_y=26, start_deg=-148, end_deg=60, thickness=5.4, outer_hex="c8521c", inner_hex="e09856", tip_hex="f2eace")
    atk1_after = arc(k["Atk1"], center=(88, 72), radius_x=35, radius_y=27, start_deg=-130, end_deg=64, thickness=2.6, outer_hex="c8521c", inner_hex="e09856", thin_sliver=True)
    atk1_f = [base, shift(base, -2, 0), atk1_smear, atk1_after, shift(k["Atk1"], -1, 0), base]
    atk1_d = [0.8, 1.25, 0.85, 1.15, 0.95, 0.9]

    # Attack2: dual frost + ember cross-cleave + subtle #01-#26 ember/frost wisps
    import rig_bake_1x as _rb
    atk2_smear = arc(k["Atk2"], center=(88, 76), radius_x=34, radius_y=20, start_deg=110, end_deg=-48, thickness=4.6, outer_hex="2a8ea8", inner_hex="9ed6e0", tip_hex="f2eace")
    atk2_smear = arc(atk2_smear, center=(86, 68), radius_x=36, radius_y=24, start_deg=-155, end_deg=32, thickness=5.0, outer_hex="c8521c", inner_hex="e09856", tip_hex="f2eace")
    a2s_arr, a2s_v = np.asarray(atk2_smear).copy(), np.zeros((162, 162, 4), dtype=np.uint8)
    _rb.draw_faction_signature_vfx(a2s_v, "inferno", (96.0, 68.0), phase=0, scale=0.9)
    atk2_smear = Image.fromarray(_rb.alpha_over_hard(a2s_arr, a2s_v), "RGBA")
    atk2_after = arc(k["Atk2"], center=(90, 76), radius_x=35, radius_y=21, start_deg=88, end_deg=-52, thickness=2.4, outer_hex="2a8ea8", inner_hex="9ed6e0", thin_sliver=True)
    atk2_after = arc(atk2_after, center=(88, 68), radius_x=37, radius_y=25, start_deg=-138, end_deg=36, thickness=2.4, outer_hex="c8521c", inner_hex="e09856", thin_sliver=True)
    a2a_arr, a2a_v = np.asarray(atk2_after).copy(), np.zeros((162, 162, 4), dtype=np.uint8)
    _rb.draw_faction_signature_vfx(a2a_v, "abyssal", (98.0, 72.0), phase=1, scale=0.85)
    atk2_after = Image.fromarray(_rb.alpha_over_hard(a2a_arr, a2a_v), "RGBA")
    atk2_f = [base, shift(base, -2, 1), atk2_smear, atk2_after, shift(k["Atk2"], -1, 0), base]
    atk2_d = [0.8, 1.2, 0.85, 1.15, 0.95, 0.9]

    # Dash: swift elemental lunge with pixel afterimages
    dash_f = [
        base,
        ghost(k["Run_A"], base, -5, 0, "52b8d8"),
        ghost(ghost(k["Atk2"], k["Run_A"], -6, 0, "52b8d8"), base, -11, 0, "d87830"),
        ghost(k["Run_B"], k["Atk2"], -5, 0, "d87830"),
        base,
    ]
    dash_d = [0.7, 0.9, 1.1, 0.9, 0.9]

    # Death
    death_f = [hit_f[0], shift(base, -2, 0), k["Death_Mid"], shift(k["Death_Mid"], 0, 1), shift(k["Death_Down"], 0, -1), k["Death_Down"]]
    death_d = [0.7, 0.9, 1.25, 1.0, 0.85, 1.8]

    body_anims = [
        {"name": "idle", "folder": "Idle", "fps": 8.0, "loop": True, "frames": _save_seq(out / "Idle", idle_f, [1.0] * len(idle_f))},
        {"name": "run", "folder": "Run", "fps": 10.0, "loop": True, "frames": _save_seq(out / "Run", run_f, [1.0] * len(run_f))},
        {"name": "attack1", "folder": "Attack1", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Attack1", atk1_f, atk1_d)},
        {"name": "attack2", "folder": "Attack2", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Attack2", atk2_f, atk2_d)},
        {"name": "dash", "folder": "Dash", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Dash", dash_f, dash_d)},
        {"name": "hit", "folder": "Hit", "fps": hit_fps, "loop": False, "frames": _save_seq(out / "Hit", hit_f, hit_d)},
        {"name": "death", "folder": "Death", "fps": 8.0, "loop": False, "frames": _save_seq(out / "Death", death_f, death_d)},
    ]

    # Migrate ElementBurst VFX -> 1x (100x100, pivot 50,50)
    vfx_src = sorted(_vfx_source_dir(f"{unit_id}/ElementBurst/ElementBurst").glob("*.png"))
    vfx_frames, vfx_fps = migrate_vfx_1x.migrate_vfx_sequence(vfx_src, n_colors=16, target_fps=10.5)
    vfx_anims = [
        {"name": "elementburst", "folder": "ElementBurst", "fps": vfx_fps, "loop": False, "frames": _save_seq(out / "VFX_ElementBurst", vfx_frames, [1.0] * len(vfx_frames))}
    ]

    return {
        unit_id: {"canvas": [162, 162], "pivot": [81, 101], "logical_body_height": 50, "is_effect": False, "animations": body_anims},
        f"{unit_id}/ElementBurst": {"canvas": [100, 100], "pivot": [50, 50], "is_effect": True, "animations": vfx_anims},
    }


def build_crusader() -> dict[str, Any]:
    unit_id = "Humans/Knight/Crusader"
    base, pal, k = _load_and_pixelize_keys(
        "Crusader",
        base_target_h=54,
        n_colors=18,
        key_heights={
            "Run_A": 53,
            "Run_B": 54,
            "Atk1_Wind": 62,
            "Atk2_Cleave": 54,
            "Death_Mid": 46,
            "Death_Down": 26,
        },
    )
    out = WORK_ROOT / "Crusader/assembled"
    shift = compose_action_1x.shift_sprite
    arc = compose_action_1x.draw_pixel_slash_arc

    idle_rig = {
        "mode": "grounded",
        "n_frames": 8,
        "fps": 8.0,
        "torso_split_y": 87,
        "head_split_y": 62,
        "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
        "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
        "secondary_regions": [
            {"name": "crimson_cloak", "rect": [60, 74, 72, 95], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
        ],
    }
    idle_f, _ = synth_idle_1x.synthesize_idle_frames(base, idle_rig)
    hit_f, hit_d, hit_fps = compose_action_1x.synthesize_hit_frames(base)

    run_f = [k["Run_A"], shift(k["Run_A"], 1, -1), shift(base, 1, 0), k["Run_B"], shift(k["Run_B"], 1, -1), shift(k["Run_A"], -1, 0)]

    # Attack1: heavy overhead bone-ivory cleave + waning sliver
    atk1_smear = arc(k["Atk2_Cleave"], center=(84, 70), radius_x=29, radius_y=27, start_deg=-124, end_deg=48, thickness=5.2, outer_hex="7894b0", inner_hex="dce8f2", tip_hex="f2eace")
    atk1_after = arc(k["Atk2_Cleave"], center=(86, 72), radius_x=30, radius_y=28, start_deg=-105, end_deg=52, thickness=2.6, outer_hex="7894b0", inner_hex="dce8f2", thin_sliver=True)
    atk1_f = [base, k["Atk1_Wind"], atk1_smear, atk1_after, shift(k["Atk2_Cleave"], -1, 0), base]
    atk1_d = [0.8, 1.4, 0.85, 1.2, 0.95, 0.9]

    # Attack2: radiant muted-gold holy sweep + waning sliver
    atk2_smear = arc(shift(k["Atk2_Cleave"], 2, 0), center=(86, 76), radius_x=31, radius_y=18, start_deg=-75, end_deg=52, thickness=5.2, outer_hex="c49434", inner_hex="d8be7c", tip_hex="f2eace")
    atk2_after = arc(shift(k["Atk2_Cleave"], 2, 0), center=(88, 76), radius_x=32, radius_y=19, start_deg=-55, end_deg=54, thickness=2.6, outer_hex="c49434", inner_hex="d8be7c", thin_sliver=True)
    atk2_f = [base, shift(k["Atk1_Wind"], -1, 0), atk2_smear, atk2_after, k["Atk2_Cleave"], base]
    atk2_d = [0.8, 1.25, 0.85, 1.2, 0.95, 0.9]

    death_f = [hit_f[0], shift(base, -2, 0), k["Death_Mid"], shift(k["Death_Mid"], 0, 1), shift(k["Death_Down"], 0, -1), k["Death_Down"]]
    death_d = [0.7, 0.9, 1.4, 1.1, 0.85, 1.8]

    body_anims = [
        {"name": "idle", "folder": "Idle", "fps": 8.0, "loop": True, "frames": _save_seq(out / "Idle", idle_f, [1.0] * len(idle_f))},
        {"name": "run", "folder": "Run", "fps": 10.0, "loop": True, "frames": _save_seq(out / "Run", run_f, [1.0] * len(run_f))},
        {"name": "attack1", "folder": "Attack1", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Attack1", atk1_f, atk1_d)},
        {"name": "attack2", "folder": "Attack2", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Attack2", atk2_f, atk2_d)},
        {"name": "hit", "folder": "Hit", "fps": hit_fps, "loop": False, "frames": _save_seq(out / "Hit", hit_f, hit_d)},
        {"name": "death", "folder": "Death", "fps": 8.0, "loop": False, "frames": _save_seq(out / "Death", death_f, death_d)},
    ]

    # Migrate HolyBeam VFX -> 1x (162x162, pivot 81,101), preserving blank 005.png hold!
    vfx_src = sorted(_vfx_source_dir(f"{unit_id}/HolyBeam/HolyBeam").glob("*.png"))
    vfx_frames, vfx_fps = migrate_vfx_1x.migrate_vfx_sequence(vfx_src, n_colors=16, target_fps=12.0)
    vfx_durs = [1.0] * (len(vfx_frames) - 1) + [2.5]
    vfx_anims = [
        {"name": "holybeam", "folder": "HolyBeam", "fps": vfx_fps, "loop": False, "frames": _save_seq(out / "VFX_HolyBeam", vfx_frames, vfx_durs)}
    ]

    return {
        unit_id: {"canvas": [162, 162], "pivot": [81, 101], "logical_body_height": 52, "is_effect": False, "animations": body_anims},
        f"{unit_id}/HolyBeam": {"canvas": [162, 162], "pivot": [81, 101], "is_effect": True, "animations": vfx_anims},
    }


def build_steamgoliath() -> dict[str, Any]:
    unit_id = "Monsters/Clockwork/SteamGoliath"
    base, pal, k = _load_and_pixelize_keys(
        "SteamGoliath",
        base_target_h=64,
        n_colors=18,
        key_heights={
            "Walk_A": 64,
            "Walk_B": 63,
            "Atk_Wind": 73,
            "Atk_Slam": 62,
            "Death_Mid": 54,
            "Death_Down": 36,
        },
    )
    out = WORK_ROOT / "SteamGoliath/assembled"
    shift = compose_action_1x.shift_sprite
    arc = compose_action_1x.draw_pixel_slash_arc

    # Idle: feet locked 0px, heavy piston torso heave + crisp rising 1px chimney steam puffs
    idle_rig = {
        "mode": "grounded",
        "n_frames": 8,
        "fps": 7.5,
        "torso_split_y": 87,
        "head_split_y": 54,
        "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
        "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
        "secondary_regions": [],
        "sparks": [
            {"frames": [[65, 42, "d8d4c4"], [64, 41, "a8aca8"], [63, 40, "a8aca8"], None, None, None, None, None]},
            {"frames": [None, None, None, [72, 40, "d8d4c4"], [71, 39, "a8aca8"], [70, 39, "a8aca8"], None, None]},
        ],
    }
    idle_f, _ = synth_idle_1x.synthesize_idle_frames(base, idle_rig)
    hit_f, hit_d, hit_fps = compose_action_1x.synthesize_hit_frames(base)

    # Heavy mechanical stomp walk
    walk_f = [base, k["Walk_A"], shift(k["Walk_A"], 1, -1), k["Walk_B"], shift(k["Walk_B"], 0, 1), shift(base, 1, 0)]

    # Attack: massive overhead hammer slam + bold bone-ivory smash crescent + waning sliver
    slam_smear = arc(k["Atk_Slam"], center=(86, 70), radius_x=38, radius_y=32, start_deg=-130, end_deg=44, thickness=6.2, outer_hex="a85622", inner_hex="d8a868", tip_hex="f2eace")
    slam_impact = arc(_add_steam_burst_fx(shift(k["Atk_Slam"], 0, 1), 1), center=(88, 70), radius_x=40, radius_y=33, start_deg=-112, end_deg=48, thickness=2.8, outer_hex="a85622", inner_hex="d8a868", thin_sliver=True)
    atk_f = [base, k["Atk_Wind"], slam_smear, slam_impact, k["Atk_Slam"], base]
    atk_d = [0.9, 1.4, 0.9, 1.3, 1.0, 1.0]

    # Steam burst special
    burst_f = [
        base,
        shift(base, 0, 1),
        _add_steam_burst_fx(shift(k["Atk_Wind"], 0, 1), 1),
        _add_steam_burst_fx(base, 2),
        _add_steam_burst_fx(base, 3),
        base,
    ]
    burst_d = [0.85, 1.15, 0.9, 1.35, 1.0, 0.9]

    death_f = [hit_f[0], shift(base, -2, 0), k["Death_Mid"], shift(k["Death_Mid"], 0, 1), shift(k["Death_Down"], 0, -1), k["Death_Down"]]
    death_d = [0.7, 0.9, 1.35, 1.1, 0.85, 1.8]

    body_anims = [
        {"name": "idle", "folder": "Idle", "fps": 7.5, "loop": True, "frames": _save_seq(out / "Idle", idle_f, [1.0] * len(idle_f))},
        {"name": "walk", "folder": "Walk", "fps": 8.5, "loop": True, "frames": _save_seq(out / "Walk", walk_f, [1.0] * len(walk_f))},
        {"name": "attack", "folder": "Attack", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Attack", atk_f, atk_d)},
        {"name": "steam_burst", "folder": "Steam_Burst", "fps": 9.5, "loop": False, "frames": _save_seq(out / "Steam_Burst", burst_f, burst_d)},
        {"name": "hit", "folder": "Hit", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Hit", hit_f, hit_d)},
        {"name": "death", "folder": "Death", "fps": 8.0, "loop": False, "frames": _save_seq(out / "Death", death_f, death_d)},
    ]

    # Migrate SteamCloud VFX -> 1x (162x162, pivot 81,81)
    vfx_src = sorted(_vfx_source_dir(f"{unit_id}/SteamCloud/Steam_Burst").glob("*.png"))
    vfx_frames, vfx_fps = migrate_vfx_1x.migrate_vfx_sequence(vfx_src, n_colors=16, target_fps=10.5)
    vfx_anims = [
        {"name": "steam_burst", "folder": "Steam_Burst", "fps": vfx_fps, "loop": False, "frames": _save_seq(out / "VFX_SteamCloud", vfx_frames, [1.0] * len(vfx_frames))}
    ]

    return {
        unit_id: {"canvas": [162, 162], "pivot": [81, 101], "logical_body_height": 64, "is_effect": False, "animations": body_anims},
        f"{unit_id}/SteamCloud": {"canvas": [162, 162], "pivot": [81, 81], "is_effect": True, "animations": vfx_anims},
    }


def build_bonereaper() -> dict[str, Any]:
    unit_id = "Monsters/Undead/BoneReaper"
    base, pal, k = _load_and_pixelize_keys(
        "BoneReaper",
        base_target_h=62,
        n_colors=18,
        key_heights={
            "Walk_A": 60,
            "Walk_B": 61,
            "Atk_Slash": 58,
            "Spin_Whirl": 56,
            "Death_Mid": 50,
            "Death_Down": 26,
        },
    )
    out = WORK_ROOT / "BoneReaper/assembled"
    shift = compose_action_1x.shift_sprite
    arc = compose_action_1x.draw_pixel_slash_arc
    ghost = compose_action_1x.overlay_afterimage

    idle_rig = {
        "mode": "grounded",
        "n_frames": 8,
        "fps": 8.0,
        "torso_split_y": 85,
        "head_split_y": 58,
        "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
        "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
        "secondary_regions": [
            {"name": "tattered_skirt", "rect": [58, 74, 78, 95], "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0], "dy_curve": [0] * 8},
        ],
    }
    idle_f, _ = synth_idle_1x.synthesize_idle_frames(base, idle_rig)
    hit_f, hit_d, hit_fps = compose_action_1x.synthesize_hit_frames(base)

    # Stalking undead walk
    walk_f = [base, shift(k["Walk_A"], 1, -1), shift(k["Walk_A"], 2, 0), shift(k["Walk_B"], 1, 0), shift(k["Walk_B"], 0, -1), base]

    # Attack1: savage four-scythe X-slash + waning sliver
    slash1 = arc(k["Atk_Slash"], center=(90, 72), radius_x=29, radius_y=24, start_deg=-118, end_deg=58, thickness=4.8, outer_hex="5a385c", inner_hex="c8d4e0", tip_hex="f2eace")
    slash1 = arc(slash1, center=(90, 78), radius_x=26, radius_y=18, start_deg=-45, end_deg=72, thickness=3.8, outer_hex="7c3040", inner_hex="c8d4e0", tip_hex="f2eace")
    slash2 = arc(shift(k["Atk_Slash"], 1, 0), center=(92, 74), radius_x=30, radius_y=25, start_deg=-100, end_deg=60, thickness=2.4, outer_hex="5a385c", inner_hex="c8d4e0", thin_sliver=True)
    atk_f = [base, shift(k["Walk_A"], -2, 0), slash1, slash2, k["Walk_B"], base]
    atk_d = [0.8, 1.2, 0.85, 1.2, 0.95, 0.9]

    # Spin: whirling 4-scythe cyclone + #12 Necromancer dark plum smoke wisps
    import rig_bake_1x as _rb
    spin_a = arc(ghost(k["Spin_Whirl"], base, -3, 0, "583a5e"), center=(81, 70), radius_x=33, radius_y=14, start_deg=-170, end_deg=25, thickness=4.2, outer_hex="5a385c", inner_hex="d2dce8", tip_hex="f2eace")
    sa_arr, sa_v = np.asarray(spin_a).copy(), np.zeros((162, 162, 4), dtype=np.uint8)
    _rb.draw_faction_signature_vfx(sa_v, "undead", (92.0, 68.0), phase=0, scale=0.95)
    spin_a = Image.fromarray(_rb.alpha_over_hard(sa_arr, sa_v), "RGBA")
    spin_flip = ImageOps.mirror(k["Spin_Whirl"])
    spin_b = arc(ghost(spin_flip, k["Spin_Whirl"], 3, 0, "7c3040"), center=(81, 74), radius_x=33, radius_y=14, start_deg=10, end_deg=205, thickness=4.2, outer_hex="7c3040", inner_hex="d2dce8", tip_hex="f2eace")
    sb_arr, sb_v = np.asarray(spin_b).copy(), np.zeros((162, 162, 4), dtype=np.uint8)
    _rb.draw_faction_signature_vfx(sb_v, "undead", (94.0, 72.0), phase=1, scale=0.95)
    spin_b = Image.fromarray(_rb.alpha_over_hard(sb_arr, sb_v), "RGBA")
    spin_f = [base, k["Spin_Whirl"], spin_a, spin_b, k["Atk_Slash"], base]
    spin_d = [0.75, 0.9, 0.85, 0.85, 1.1, 0.9]

    death_f = [hit_f[0], shift(base, -2, 0), k["Death_Mid"], shift(k["Death_Mid"], 0, 1), shift(k["Death_Down"], 0, -1), k["Death_Down"]]
    death_d = [0.7, 0.9, 1.25, 1.0, 0.85, 1.8]

    body_anims = [
        {"name": "idle", "folder": "Idle", "fps": 8.0, "loop": True, "frames": _save_seq(out / "Idle", idle_f, [1.0] * len(idle_f))},
        {"name": "walk", "folder": "Walk", "fps": 9.0, "loop": True, "frames": _save_seq(out / "Walk", walk_f, [1.0] * len(walk_f))},
        {"name": "attack1", "folder": "Attack1", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Attack1", atk_f, atk_d)},
        {"name": "spin", "folder": "Spin", "fps": 10.0, "loop": False, "frames": _save_seq(out / "Spin", spin_f, spin_d)},
        {"name": "hit", "folder": "Hit", "fps": hit_fps, "loop": False, "frames": _save_seq(out / "Hit", hit_f, hit_d)},
        {"name": "death", "folder": "Death", "fps": 8.0, "loop": False, "frames": _save_seq(out / "Death", death_f, death_d)},
    ]

    return {
        unit_id: {"canvas": [162, 162], "pivot": [81, 101], "logical_body_height": 52, "is_effect": False, "animations": body_anims},
    }


def main() -> None:
    builders = [
        ("Humans/Samurai/Spellblade", build_spellblade),
        ("Humans/Knight/Crusader", build_crusader),
        ("Monsters/Clockwork/SteamGoliath", build_steamgoliath),
        ("Monsters/Undead/BoneReaper", build_bonereaper),
    ]
    for unit_id, fn in builders:
        staged = fn()
        report = revise_pixel_1x.publish_unit_1x(unit_id, staged, BACKUP_DIR)
        print("PUBLISHED:", json.dumps(report, ensure_ascii=False))


if __name__ == "__main__":
    main()
