#!/usr/bin/env python3
"""Zero-quota native 1x compiler for the remaining 49 units using pre-simple_pixel dark-fantasy archives.

For each unit:
- Preserves exact logical canvas (162x162 or 100x100), pivot, action names, folder names, and terminal blank frames
- Downsamples archived rich dark-fantasy 2x frames onto an exact 1x grid using medoid cell sampling + subtle shadow clarity lift
- Extracts a locked 18-color per-unit OKLab palette from Base and applies it uniformly to EVERY action frame (zero cross-frame flicker)
- Synthesizes zero-jitter Idle (grounded 0px foot-lock or floating hover) & crisp Hit directly from 1x Base
- Compiles Run/Walk/Float/Attack/Special/Death with healthy 8-12 FPS & punchy duration curves
- Migrates all attached 2x VFX cleanly to native 1x
- Atomically backs up current simple_pixel runtime assets & publishes native 1x via revise_pixel_1x
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

from asset_paths import character_path, ROOT, RUNTIME_ANIMATIONS, RUNTIME_SPRITES
import build_batch_1x
import compose_action_1x
import migrate_vfx_1x
import pixelize_1x
import revise_pixel_1x
import rig_bake_1x
import synth_idle_1x

FACTION_ARC_HEX: dict[str, str] = {
    "Alchemist": "98ce94",
    "Swamp": "92c686",
    "Undead": "b0a2cc",
    "Void": "a88ace",
    "Clockwork": "d4b276",
    "Abyssal": "94ccd6",
    "Inferno": "da8e5c",
    "Monk": "d4ba7e",
}

BACKUP_DIR = ROOT / "archive/character_revisions/pixel_1x_overhaul_20261127"
WORK_ROOT = ROOT / ".tools/sprite_cleanup/work/pixel_1x_20261127"

FLOATING_UNITS = {
    "Humans/Monk/ZenMaster",
    "Monsters/Undead/Banshee",
    "Monsters/Undead/Lich",
    "Monsters/Undead/Wraith",
    "Monsters/Void/CosmicWeaver",
    "Monsters/Clockwork/TeslaCore",
    "Monsters/Clockwork/ClockworkKing",
    "Monsters/Clockwork/ShieldDrone",
    "Monsters/Abyssal/Siren",
    "Monsters/Abyssal/TideCaller",
}


def _lift_dark_shadows(rgba: np.ndarray) -> np.ndarray:
    """Gentle shadow/midtone clarity lift for archived tone_v3 dark masters so they match #1-#26 contrast."""
    out = rgba.copy()
    mask = out[:, :, 3] > 127
    if not mask.any():
        return out
    rgb = out[mask][:, :3].astype(np.float32) / 255.0
    # Slight gamma lift (0.90) + tiny saturation clarity so dark armor/cloth separates cleanly
    lifted = np.power(np.clip(rgb, 0.0, 1.0), 0.90)
    gray = (0.299 * lifted[:, 0] + 0.587 * lifted[:, 1] + 0.114 * lifted[:, 2])[:, None]
    boosted = np.clip(gray + (lifted - gray) * 1.12, 0.0, 1.0)
    out[mask, :3] = np.round(boosted * 255.0).astype(np.uint8)
    return out


def downsample_canvas_2x_to_1x(image: Image.Image) -> np.ndarray:
    """Exact canvas-preserving 2x2 -> 1x medoid cell sampling (preserves exact world pivot & hover height)."""
    arr = pixelize_1x.defringe_alpha(np.asarray(image.convert("RGBA")), alpha_cutoff=96)
    h, w = arr.shape[:2]
    oh, ow = max(1, h // 2), max(1, w // 2)
    out = np.zeros((oh, ow, 4), dtype=np.uint8)
    # Vectorized 2x2 block extraction for speed across 49 units!
    blocks = arr[: oh * 2, : ow * 2].reshape(oh, 2, ow, 2, 4).transpose(0, 2, 1, 3, 4).reshape(oh, ow, 4, 4)
    op = blocks[:, :, :, 3] >= 128
    op_count = np.sum(op, axis=2)
    valid = op_count >= 2
    ys, xs = np.where(valid)
    for y, x in zip(ys, xs):
        b = blocks[y, x]
        pix = b[b[:, 3] >= 128][:, :3]
        if len(pix) == 1:
            out[y, x, :3] = pix[0]
        else:
            # Pick medoid pixel closest to median (or bright highlight if strong specular)
            med = np.median(pix, axis=0)
            dists = np.sum((pix.astype(np.float32) - med[None, :]) ** 2, axis=1)
            out[y, x, :3] = pix[int(np.argmin(dists))]
        out[y, x, 3] = 255
    out = pixelize_1x.remove_alpha_dust(out, min_component_pixels=2)
    return _lift_dark_shadows(out)


def synthesize_grounded_move(base_1x: Image.Image, n_frames: int = 6, stride_px: int = 2) -> list[Image.Image]:
    """Synthesize a clean 1x grounded walk/run/crawl cycle from a single 1x Base Pose (zero identity boiling)."""
    base = np.asarray(base_1x.convert("RGBA"))
    h, w = base.shape[:2]
    ys, xs = np.where(base[:, :, 3] > 0)
    if len(ys) == 0:
        return [base_1x.copy() for _ in range(n_frames)]
    y_top, y_bot = int(ys.min()), int(ys.max())
    bh = max(1, y_bot - y_top + 1)
    x_mid = int(round((int(xs.min()) + int(xs.max())) / 2.0))
    leg_split = y_top + int(round(bh * 0.72))

    # 6-frame stride rhythm: bob up/down 1px, forward torso lean, alternating front/back leg pixel shift
    bob_curve = [0, -1, 0, 0, -1, 0]
    lean_curve = [1, 2, 1, 1, 2, 1]
    left_leg_dx = [-stride_px, 0, stride_px, stride_px, 0, -stride_px]
    right_leg_dx = [stride_px, 0, -stride_px, -stride_px, 0, stride_px]
    left_leg_dy = [0, -1, 0, 0, 0, -1]
    right_leg_dy = [0, 0, -1, 0, -1, 0]

    frames = []
    for fi in range(n_frames):
        out = np.zeros_like(base)
        bob = bob_curve[fi % len(bob_curve)]
        lean = lean_curve[fi % len(lean_curve)]
        ldx, ldy = left_leg_dx[fi % 6], left_leg_dy[fi % 6]
        rdx, rdy = right_leg_dx[fi % 6], right_leg_dy[fi % 6]

        # Legs layer (split left/right around x_mid)
        for y in range(leg_split, y_bot + 1):
            for x in range(w):
                if base[y, x, 3] == 0:
                    continue
                if x < x_mid:
                    nx, ny = x + ldx, y + ldy
                else:
                    nx, ny = x + rdx, y + rdy
                if 0 <= nx < w and 0 <= ny < h:
                    out[ny, nx] = base[y, x]

        # Upper body layer with gentle forward lean & vertical bounce
        for y in range(y_top, leg_split + 1):
            frac = max(0.0, 1.0 - (y - y_top) / float(max(1, leg_split - y_top)))
            dx = int(round(lean * frac))
            ny = y + bob
            if not (0 <= ny < h):
                continue
            for x in range(w):
                if base[y, x, 3] > 0:
                    nx = x + dx
                    if 0 <= nx < w:
                        out[ny, nx] = base[y, x]
        frames.append(Image.fromarray(out, "RGBA"))
    return frames


def synthesize_generic_death(base_1x: Image.Image) -> tuple[list[Image.Image], list[float]]:
    """Fallback crisp collapse/shutdown sequence when archive lacks Death (e.g. TeslaCore)."""
    flash = compose_action_1x.tint_hit_flash(base_1x, (244, 240, 224), 0.85)
    f0 = compose_action_1x.shift_sprite(flash, -2, 0)
    f1 = compose_action_1x.shift_sprite(base_1x, -3, 2)
    f2 = compose_action_1x.shift_sprite(base_1x, -2, 6)
    f3 = compose_action_1x.tint_hit_flash(compose_action_1x.shift_sprite(base_1x, -1, 10), (42, 46, 56), 0.55)
    f4 = compose_action_1x.tint_hit_flash(compose_action_1x.shift_sprite(base_1x, 0, 13), (30, 34, 42), 0.72)
    f5 = compose_action_1x.tint_hit_flash(compose_action_1x.shift_sprite(base_1x, 0, 14), (24, 26, 34), 0.82)
    return [f0, f1, f2, f3, f4, f5], [0.75, 0.9, 1.0, 1.1, 1.1, 1.8]


def _find_archive_unit_root(unit_id: str) -> Path:
    for rev in ("humans_simple_20261109", "monsters_simple_20261110"):
        p = ROOT / "archive/character_revisions" / rev / "assets/sprites" / unit_id
        if p.is_dir():
            return p
    raise FileNotFoundError(f"Pre-simple_pixel archive not found for {unit_id}")


def _find_archive_action_pngs(arch_root: Path, action_name: str) -> list[Path] | None:
    norm = action_name.lower().replace("_", "")
    for d in sorted(arch_root.iterdir()):
        if d.is_dir() and d.name.lower().replace("_", "") == norm:
            pngs = sorted(d.glob("*.png"))
            if pngs:
                return pngs
    return None


def _sample_keyframes(paths: list[Path], max_frames: int = 6) -> list[Path]:
    if len(paths) <= max_frames:
        return paths
    idxs = sorted({int(round(i * (len(paths) - 1) / float(max_frames - 1))) for i in range(max_frames)})
    return [paths[i] for i in idxs]


def _pick_fps_and_durs(action_name: str, n_frames: int, old_fps: float, is_loop: bool, has_blank_tail: bool) -> tuple[float, list[float]]:
    an = action_name.lower()
    durs = [1.0] * n_frames
    if an == "death":
        fps = 8.0
        if n_frames >= 4:
            durs = [0.8] + [1.0] * (n_frames - 2) + [1.6]
    elif an in ("run", "runfast"):
        fps = 10.0
    elif an in ("walk", "crawl", "move"):
        fps = 9.0
    elif an in ("float", "hover", "fly"):
        fps = 9.0
    elif an.startswith("attack"):
        fps = 10.0
        if n_frames == 6:
            durs = [0.85, 1.2, 0.85, 1.2, 0.95, 0.9]
        elif n_frames == 5:
            durs = [0.85, 1.15, 0.85, 1.2, 0.95]
    else:
        fps = min(10.0, max(8.0, float(old_fps)))
    if has_blank_tail and n_frames >= 1:
        durs[-1] = 1.6
    return fps, durs


def _overlay_archive_house_crescent(
    frames_1x: list[Image.Image],
    action_name: str,
    unit_id: str,
    canvas: tuple[int, int],
    has_blank_tail: bool,
) -> list[Image.Image]:
    """Add #02 Blademaster sweeping bone-ivory crescent + waning sliver on attack peak frames."""
    an = action_name.lower()
    if not an.startswith("attack") or len(frames_1x) < 3:
        return frames_1x

    subclass = unit_id.split("/")[1]
    accent_hex = FACTION_ARC_HEX.get(subclass, "d4ba7e")
    out = list(frames_1x)
    # Determine strike peak index cleanly (usually middle frame, avoiding blank terminal frame)
    usable = len(out) - (1 if has_blank_tail else 0)
    if usable < 2:
        return out
    peak_i = min(usable - 1, max(1, usable // 2))
    arr_p = np.asarray(out[peak_i])
    ys, xs = np.where(arr_p[:, :, 3] > 127)
    if len(xs) == 0:
        return out

    cx = int(round((int(xs.min()) + int(xs.max())) * 0.52)) + (4 if canvas[0] >= 140 else 2)
    cy = int(round((int(ys.min()) + int(ys.max())) * 0.50))
    bw = int(xs.max() - xs.min() + 1)
    bh = int(ys.max() - ys.min() + 1)
    rx = max(14.0, min(32.0 if canvas[0] >= 140 else 22.0, bw * 0.62))
    ry = max(12.0, min(26.0 if canvas[0] >= 140 else 18.0, bh * 0.56))

    is_alt = an.endswith("2")
    start_deg = 105.0 if is_alt else -138.0
    end_deg = -62.0 if is_alt else 54.0

    out[peak_i] = compose_action_1x.draw_pixel_slash_arc(
        out[peak_i],
        center=(cx, cy),
        radius_x=rx,
        radius_y=ry,
        start_deg=start_deg,
        end_deg=end_deg,
        thickness=4.6 if canvas[0] >= 140 else 3.4,
        outer_hex=accent_hex,
        inner_hex=accent_hex,
        tip_hex="f2eace",
        thin_sliver=False,
    )
    if is_alt:
        arr_p2 = np.asarray(out[peak_i]).copy()
        v_p2 = np.zeros_like(arr_p2)
        rig_bake_1x.draw_faction_signature_vfx(v_p2, subclass, (float(cx + 4), float(cy)), phase=0, scale=(0.72 if canvas[0] <= 100 else 0.95))
        out[peak_i] = Image.fromarray(rig_bake_1x.alpha_over_hard(arr_p2, v_p2), "RGBA")
    if peak_i + 1 < usable:
        arr_n = np.asarray(out[peak_i + 1])
        if np.any(arr_n[:, :, 3] > 127):
            out[peak_i + 1] = compose_action_1x.draw_pixel_slash_arc(
                out[peak_i + 1],
                center=(cx + 2, cy),
                radius_x=rx,
                radius_y=ry,
                start_deg=start_deg + (16.0 if not is_alt else -16.0),
                end_deg=end_deg + (4.0 if not is_alt else -4.0),
                thickness=2.2,
                outer_hex=accent_hex,
                inner_hex=accent_hex,
                tip_hex="f2eace",
                thin_sliver=True,
            )
            if is_alt:
                arr_n2 = np.asarray(out[peak_i + 1]).copy()
                v_n2 = np.zeros_like(arr_n2)
                rig_bake_1x.draw_faction_signature_vfx(v_n2, subclass, (float(cx + 6), float(cy)), phase=1, scale=(0.72 if canvas[0] <= 100 else 0.95))
                out[peak_i + 1] = Image.fromarray(rig_bake_1x.alpha_over_hard(arr_n2, v_n2), "RGBA")
    return out


def compile_and_publish_unit(unit_id: str) -> dict[str, Any]:
    (body_role, body_man), vfx_roles = build_batch_1x._discover_existing_contract(unit_id)
    unit_name = unit_id.split("/")[-1]
    stage_dir = WORK_ROOT / unit_name / "assembled"
    stage_dir.mkdir(parents=True, exist_ok=True)

    # Exact logical canvas & pivot from manifest
    old_pd = float(body_man.get("pixel_density", 2))
    div = 2 if old_pd >= 2.0 else 1
    first_sz = body_man["animations"][0]["frames"][0]["size"]
    canvas = (int(first_sz[0] // div), int(first_sz[1] // div))
    old_off = body_man["scene"]["offset"]
    pivot = (int(round(-old_off[0] / div)), int(round(-old_off[1] / div)))

    arch_root = _find_archive_unit_root(unit_id)
    idle_src = arch_root / "Idle/000.png"
    with Image.open(idle_src) as raw_idle:
        base_grid = downsample_canvas_2x_to_1x(raw_idle)
    # Harmonize strictly into #1-#26 14-color dusky dark-fantasy palette
    base_clean, pal = rig_bake_1x.harmonize_to_house_style(
        base_grid,
        max_sat=0.56,
        sat_scale=0.84,
        n_colors=14,
    )
    base_clean = pixelize_1x.remove_alpha_dust(base_clean, min_component_pixels=2)
    base_im = Image.fromarray(base_clean, "RGBA")

    # Logical height metric
    ys_b, _ = np.where(base_clean[:, :, 3] > 0)
    computed_h = int(ys_b.max() - ys_b.min() + 1) if len(ys_b) else 48
    logical_h = int(body_role.get("logical_body_height") or computed_h)

    is_floating = unit_id in FLOATING_UNITS
    if is_floating:
        hover_c = [0, 0, 0, -1, -1, -1, 0, 0] if canvas[0] <= 100 else [0, 0, -1, -1, -2, -1, -1, 0]
        idle_rig = {
            "mode": "floating",
            "n_frames": 8,
            "fps": 7.5,
            "hover_curve": hover_c,
            "tail_split_y": None,
        }
    else:
        # Grounded: auto rig with feet locked 0.0px & subtle torso/head breathing
        y_top, y_bot = int(ys_b.min()), int(ys_b.max())
        bh = max(1, y_bot - y_top + 1)
        idle_rig = {
            "mode": "grounded",
            "n_frames": 8,
            "fps": 8.0,
            "torso_split_y": y_top + int(round(bh * 0.74)),
            "head_split_y": y_top + int(round(bh * 0.32)),
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
            "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [],
        }
    idle_frames, idle_cfg = synth_idle_1x.synthesize_idle_frames(base_im, idle_rig)
    hit_frames, hit_durs, hit_fps = compose_action_1x.synthesize_hit_frames(base_im)

    body_anims = []
    for existing_anim in body_man["animations"]:
        aname = existing_anim["name"]
        folder = build_batch_1x._resolve_folder_case(unit_id, aname)

        # Check if current runtime action ends in an intentional blank frame
        cur_dir = (BACKUP_DIR / "assets/sprites" / unit_id / folder)
        if not cur_dir.is_dir():
            cur_dir = RUNTIME_SPRITES / character_path(unit_id) / folder
        cur_pngs = sorted(cur_dir.glob("*.png")) if cur_dir.is_dir() else []
        has_blank_tail = False
        if cur_pngs:
            with Image.open(cur_pngs[-1]) as last_im:
                if not np.any(np.asarray(last_im.convert("RGBA"))[:, :, 3] > 0):
                    has_blank_tail = True

        if aname == "idle":
            body_anims.append({
                "name": aname,
                "folder": folder,
                "fps": float(idle_cfg.get("fps", 8.0)),
                "loop": True,
                "frames": build_batch_1x._save_seq(stage_dir / folder, idle_frames, [1.0] * len(idle_frames)),
            })
        elif aname == "hit":
            body_anims.append({
                "name": aname,
                "folder": folder,
                "fps": float(hit_fps),
                "loop": False,
                "frames": build_batch_1x._save_seq(stage_dir / folder, hit_frames, hit_durs),
            })
        else:
            arch_pngs = _find_archive_action_pngs(arch_root, aname)
            if arch_pngs:
                chosen = _sample_keyframes(arch_pngs, max_frames=6)
                frames_1x = []
                for p in chosen:
                    with Image.open(p) as im:
                        arr = np.asarray(im.convert("RGBA"))
                        if not np.any(arr[:, :, 3] > 0):
                            frames_1x.append(Image.new("RGBA", canvas, (0, 0, 0, 0)))
                        else:
                            g = downsample_canvas_2x_to_1x(im)
                            q, _ = rig_bake_1x.harmonize_to_house_style(g, max_sat=0.56, sat_scale=0.84, locked_palette=pal)
                            q = pixelize_1x.remove_alpha_dust(q, min_component_pixels=2)
                            frames_1x.append(Image.fromarray(q, "RGBA"))
                # Preserve intentional blank terminal frame if current runtime had one and archive didn't
                if has_blank_tail and np.any(np.asarray(frames_1x[-1])[:, :, 3] > 0):
                    frames_1x[-1] = Image.new("RGBA", canvas, (0, 0, 0, 0))
                frames_1x = _overlay_archive_house_crescent(frames_1x, aname, unit_id, canvas, has_blank_tail)
                fps, durs = _pick_fps_and_durs(aname, len(frames_1x), existing_anim["fps"], existing_anim["loop"], has_blank_tail)
                body_anims.append({
                    "name": aname,
                    "folder": folder,
                    "fps": fps,
                    "loop": bool(existing_anim["loop"]),
                    "frames": build_batch_1x._save_seq(stage_dir / folder, frames_1x, durs),
                })
            elif aname in ("float", "hover", "fly"):
                fm_frames, fm_durs, fm_fps = compose_action_1x.synthesize_floating_move(base_im, lean_px=2, n_frames=6)
                body_anims.append({
                    "name": aname,
                    "folder": folder,
                    "fps": fm_fps,
                    "loop": True,
                    "frames": build_batch_1x._save_seq(stage_dir / folder, fm_frames, fm_durs),
                })
            elif aname in ("run", "walk", "crawl", "move"):
                stride = 2 if canvas[0] >= 140 else 1
                gm_frames = synthesize_grounded_move(base_im, n_frames=6, stride_px=stride)
                fps = 10.0 if aname == "run" else 9.0
                body_anims.append({
                    "name": aname,
                    "folder": folder,
                    "fps": fps,
                    "loop": True,
                    "frames": build_batch_1x._save_seq(stage_dir / folder, gm_frames, [1.0] * len(gm_frames)),
                })
            elif aname == "death":
                d_frames, d_durs = synthesize_generic_death(base_im)
                if has_blank_tail:
                    d_frames[-1] = Image.new("RGBA", canvas, (0, 0, 0, 0))
                body_anims.append({
                    "name": aname,
                    "folder": folder,
                    "fps": 8.0,
                    "loop": False,
                    "frames": build_batch_1x._save_seq(stage_dir / folder, d_frames, d_durs),
                })
            else:
                raise ValueError(f"Unhandled missing archive action {unit_id}/{aname}")

    staged_roles: dict[str, Any] = {
        unit_id: {
            "canvas": list(canvas),
            "pivot": list(pivot),
            "logical_body_height": logical_h,
            "is_effect": False,
            "animations": body_anims,
        }
    }

    # Migrate all attached VFX cleanly to native 1x
    for v_role, v_man in vfx_roles:
        vid = v_role["id"]
        vname = v_role["name"]
        v_pd = float(v_man.get("pixel_density", 2))
        v_div = 2 if v_pd >= 2.0 else 1
        v_off = v_man["scene"]["offset"]
        v_anims = []
        v_canvas = None
        v_pivot = None
        for va in v_man["animations"]:
            vaname = va["name"]
            vfolder = build_batch_1x._resolve_folder_case(vid, vaname)
            osz = va["frames"][0]["size"]
            v_canvas = [int(osz[0] // v_div), int(osz[1] // v_div)]
            v_pivot = [int(round(-v_off[0] / v_div)), int(round(-v_off[1] / v_div))]
            src_dir = build_batch_1x._vfx_source_dir(f"{vid}/{vfolder}")
            src_pngs = sorted(src_dir.glob("*.png"))
            v_frames, v_fps = migrate_vfx_1x.migrate_vfx_sequence(
                src_pngs,
                n_colors=16,
                target_fps=min(12.0, max(8.0, float(va["fps"]))),
            )
            v_durs = [float(f["duration"]) for f in va["frames"]]
            if len(v_durs) != len(v_frames):
                v_durs = [1.0] * len(v_frames)
            v_anims.append({
                "name": vaname,
                "folder": vfolder,
                "fps": v_fps,
                "loop": bool(va["loop"]),
                "frames": build_batch_1x._save_seq(stage_dir / f"VFX_{vname}_{vaname}", v_frames, v_durs),
            })
        staged_roles[vid] = {
            "canvas": v_canvas,
            "pivot": v_pivot,
            "is_effect": True,
            "animations": v_anims,
        }

    return revise_pixel_1x.publish_unit_1x(unit_id, staged_roles, BACKUP_DIR)


def main() -> None:
    ap = argparse.ArgumentParser(description="Compile archive-sourced units into #1-#26 14-color native 1x")
    ap.add_argument("--recompile-archive", action="store_true", help="Recompile all units currently listed under archive_dark_fantasy_1x_recompiled")
    ap.add_argument("--units", nargs="*", help="Explicit unit IDs to compile")
    args = ap.parse_args()

    prog = json.loads((ROOT / "docs/animation/sprite/pixel_1x_overhaul_progress.json").read_text(encoding="utf-8"))
    if args.units:
        rem = list(args.units)
    elif args.recompile_archive:
        rem = list(prog.get("method_breakdown", {}).get("archive_dark_fantasy_1x_recompiled", []))
    else:
        rem = [u for b in prog.get("pending_batches", {}).values() for u in b]
    print(f"Compiling & publishing {len(rem)} archive units to #1-#26 house-style native 1x...")
    for idx, uid in enumerate(rem, 1):
        rep = compile_and_publish_unit(uid)
        print(f"[{idx:02d}/{len(rem)}] PUBLISHED {uid}: {rep['frame_count']} frames / {len(rep['roles'])} roles")


if __name__ == "__main__":
    main()
