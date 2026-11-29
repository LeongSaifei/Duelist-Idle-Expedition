#!/usr/bin/env python3
"""Data-driven native 1x batch builder & publisher for the 74-unit overhaul.

Given a unit recipe dict (raw JPG paths, target heights, idle rig, action sequences,
slash/effect overlays, and auto-detected attached VFX), this engine:
1. Extracts clean RGBA masters from chroma-key JPGs into docs/animation/sprite/concepts/<Unit>/pixel_1x_20261127/raw/
2. Pixelizes Base Pose to native 1x & extracts locked 14-22 color dark-fantasy palette
3. Pixelizes all action keyframes using that EXACT locked palette
4. Synthesizes zero-jitter Idle & crisp Hit directly from the 1x Base Pose
5. Composes Run/Walk/Float/Attack/Special/Death with 1x smears, afterimages, and duration curves
6. Migrates all attached 2x VFX cleanly to native 1x (idempotently from archive backup, preserving terminal blank frames)
7. Publishes atomically via revise_pixel_1x.publish_unit_1x()
"""
from __future__ import annotations

import json
import os
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageOps

from asset_paths import character_path, ROOT, RUNTIME_ANIMATIONS, RUNTIME_SPRITES
import compose_action_1x
import migrate_vfx_1x
import pixelize_1x
import revise_pixel_1x
import synth_idle_1x

BACKUP_DIR = ROOT / "archive/character_revisions/pixel_1x_overhaul_20261127"
WORK_ROOT = ROOT / ".tools/sprite_cleanup/work/pixel_1x_20261127"


def _save_seq(out_dir: Path, frames: list[Image.Image], durations: list[float]) -> list[dict[str, Any]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    res = []
    for i, (im, dur) in enumerate(zip(frames, durations)):
        fn = f"{i:03d}.png"
        p = out_dir / fn
        im.save(p)
        res.append({"file": fn, "src_path": p, "duration": float(dur)})
    return res


def _vfx_source_dir(rel_subpath: str) -> Path:
    archived = BACKUP_DIR / "assets/sprites" / rel_subpath
    if archived.is_dir() and any(archived.glob("*.png")):
        return archived
    return RUNTIME_SPRITES / character_path(rel_subpath)


def _extract_master(src_path: Path, dst_path: Path, bg_tolerance: float = 36.0) -> Path:
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(src_path) as src:
        rgba = pixelize_1x.extract_solid_bg_to_rgba(src, bg_tolerance=bg_tolerance)
        # Handle pure-white interior holes on white-bg sources safely
        s_arr = np.asarray(src.convert("RGB"))
        border = np.concatenate([s_arr[0], s_arr[-1], s_arr[:, 0], s_arr[:, -1]], axis=0)
        bg_med = np.median(border, axis=0)
        if np.all(bg_med > 248):
            r_arr = np.asarray(rgba).copy()
            pure_w = (r_arr[:, :, 3] > 0) & (r_arr[:, :, 0] >= 248) & (r_arr[:, :, 1] >= 248) & (r_arr[:, :, 2] >= 248)
            r_arr[pure_w] = 0
            rgba = Image.fromarray(r_arr, "RGBA")
        elif np.all(np.abs(bg_med - 128) < 12):
            r_arr = np.asarray(rgba).copy()
            d_g = np.sqrt(np.sum((r_arr[:, :, :3].astype(float) - bg_med[None, None, :]) ** 2, axis=2))
            r_arr[(r_arr[:, :, 3] > 0) & (d_g < 18.0)] = 0
            rgba = Image.fromarray(r_arr, "RGBA")
        rgba.save(dst_path)
    return dst_path


def _apply_fx_ops(im: Image.Image, ops: list[dict[str, Any]], key_map: dict[str, Image.Image]) -> Image.Image:
    cur = im
    for op in ops:
        kind = op["op"]
        if kind == "shift":
            cur = compose_action_1x.shift_sprite(cur, int(op.get("dx", 0)), int(op.get("dy", 0)))
        elif kind == "mirror":
            cur = ImageOps.mirror(cur)
        elif kind == "arc":
            cur = compose_action_1x.draw_pixel_slash_arc(
                cur,
                center=tuple(op["center"]),
                radius_x=float(op["rx"]),
                radius_y=float(op["ry"]),
                start_deg=float(op["start"]),
                end_deg=float(op["end"]),
                thickness=float(op["th"]),
                outer_hex=op["outer"],
                inner_hex=op["inner"],
                tip_hex=op.get("tip"),
                thin_sliver=bool(op.get("thin_sliver", False)),
            )
        elif kind == "ghost":
            g_im = key_map[op["key"]]
            cur = compose_action_1x.overlay_afterimage(cur, g_im, int(op.get("dx", -4)), int(op.get("dy", 0)), op["tint"])
        elif kind == "flash":
            rgb = tuple(bytes.fromhex(op.get("hex", "f4eee0").lstrip("#")))
            cur = compose_action_1x.tint_hit_flash(cur, flash_rgb=rgb, blend=float(op.get("blend", 0.78)))
        elif kind == "burst":
            arr = np.asarray(cur.convert("RGBA")).copy()
            h, w = arr.shape[:2]
            for pt in op["points"]:
                cx, cy, hx, r = int(pt[0]), int(pt[1]), pt[2], int(pt[3]) if len(pt) > 3 else 0
                rgb = tuple(bytes.fromhex(hx.lstrip("#")))
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        if abs(dx) + abs(dy) <= r + 1:
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < w and 0 <= ny < h:
                                arr[ny, nx] = [rgb[0], rgb[1], rgb[2], 255]
            cur = Image.fromarray(arr, "RGBA")
    return cur


def _discover_existing_contract(unit_id: str) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    """Read current catalog + manifest for unit_id and all its attached VFX."""
    cat = json.loads((RUNTIME_ANIMATIONS / "gallery_catalog.json").read_text(encoding="utf-8"))
    man = json.loads((RUNTIME_ANIMATIONS / "asset_manifest.json").read_text(encoding="utf-8"))
    body = None
    vfx_list = []
    for role in cat["roles"]:
        if role["id"] == unit_id:
            body = (role, man["roles"][unit_id])
        elif role.get("parent_id") == unit_id:
            vfx_list.append((role, man["roles"][role["id"]]))
    if body is None:
        raise ValueError(f"Unit not found in catalog: {unit_id}")
    return body, vfx_list


def _resolve_folder_case(role_id: str, action_name: str) -> str:
    """Preserve exact folder capitalization from archived/runtime sprite_frames.tres or filesystem."""
    import re
    for tres_base in (BACKUP_DIR / "assets/animations/characters", RUNTIME_ANIMATIONS):
        tres = tres_base / (character_path(role_id) if tres_base == RUNTIME_ANIMATIONS else role_id) / "sprite_frames.tres"
        if tres.is_file():
            text = tres.read_text(encoding="utf-8")
            ext = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource\s+[^\]]*path="([^"]+)"[^\]]*id="([^"]+)"', text)}
            m = re.search(r'"frames"\s*:\s*\[([^\]]*)\],\s*"loop"\s*:\s*(?:true|false),\s*"name"\s*:\s*&"' + re.escape(action_name) + r'"', text, re.S)
            if m:
                tm = re.search(r'ExtResource\("([^"]+)"\)', m.group(1))
                if tm and tm.group(1) in ext:
                    uri = ext[tm.group(1)]
                    prefix = (f"res://assets/characters/{character_path(role_id)}/" if tres_base == RUNTIME_ANIMATIONS else f"res://assets/sprites/{role_id}/")
                    if uri.startswith(prefix):
                        return uri[len(prefix):].split("/", 1)[0]
    for root_base in (BACKUP_DIR / "assets/sprites", RUNTIME_SPRITES):
        d = root_base / (character_path(role_id) if root_base == RUNTIME_SPRITES else role_id)
        if d.is_dir():
            for child in sorted(d.iterdir()):
                if child.is_dir() and child.name.lower() == action_name.lower():
                    return child.name
            norm = action_name.lower().replace("_", "")
            for child in sorted(d.iterdir()):
                if child.is_dir() and child.name.lower().replace("_", "") == norm:
                    return child.name
    return action_name.capitalize()


def build_and_publish_unit(recipe: dict[str, Any]) -> dict[str, Any]:
    """Build & publish a single unit + all its attached VFX from a recipe dict."""
    unit_id: str = recipe["unit_id"]
    unit_name = unit_id.split("/")[-1]
    canvas = tuple(recipe.get("canvas", [162, 162]))
    pivot = tuple(recipe.get("pivot", [81, 101]))
    logical_h = int(recipe["logical_body_height"])
    base_h = int(recipe.get("base_target_h", logical_h))
    n_colors = int(recipe.get("n_colors", 18))

    (body_role, body_man), vfx_roles = _discover_existing_contract(unit_id)

    raw_root = ROOT / f"docs/animation/sprite/concepts/{unit_name}/pixel_1x_20261127/raw"
    stage_dir = WORK_ROOT / unit_name / "assembled"
    stage_dir.mkdir(parents=True, exist_ok=True)

    # 1. Extract and pixelize Base Pose, then harmonize strictly into #1-#26 14-color dusky house style
    import rig_bake_1x as _rb
    base_raw = _extract_master(Path(recipe["base_src"]), raw_root / "Base/000.png")
    base_im_raw, _, meta = pixelize_1x.pixelize_master_to_canvas(
        base_raw,
        target_height=base_h,
        canvas=canvas,
        pivot=pivot,
        offset=tuple(recipe.get("base_offset", [0, 0])),
        n_colors=n_colors,
    )
    base_h_arr, pal = _rb.harmonize_to_house_style(
        np.asarray(base_im_raw),
        max_sat=0.56,
        sat_scale=0.82,
        n_colors=14,
    )
    base_im = Image.fromarray(base_h_arr, "RGBA")
    key_map: dict[str, Image.Image] = {"Base": base_im}

    # 2. Extract and pixelize all action keyframes using that EXACT harmonized 14-color palette
    for kname, kspec in recipe.get("keyframes", {}).items():
        kraw = _extract_master(Path(kspec["src"]), raw_root / f"{kname}/000.png")
        kim_raw, _, _ = pixelize_1x.pixelize_master_to_canvas(
            kraw,
            target_height=int(kspec["height"]),
            canvas=canvas,
            pivot=pivot,
            offset=tuple(kspec.get("offset", [0, 0])),
            n_colors=18,
        )
        kim_arr, _ = _rb.harmonize_to_house_style(
            np.asarray(kim_raw),
            max_sat=0.56,
            sat_scale=0.82,
            locked_palette=pal,
        )
        key_map[kname] = Image.fromarray(kim_arr, "RGBA")

    # 3. Synthesize Idle & Hit from 1x Base Pose
    idle_frames, idle_cfg = synth_idle_1x.synthesize_idle_frames(base_im, recipe.get("idle_rig"))
    hit_frames, hit_durs, hit_fps = compose_action_1x.synthesize_hit_frames(
        base_im,
        flash_rgb=tuple(bytes.fromhex(recipe.get("hit_flash_hex", "f4eee0").lstrip("#"))),
    )
    key_map["Hit_Flash"] = hit_frames[0]

    # 4. Build all required body animations (preserving exact action names & folder capitalization!)
    body_anims = []
    action_recipes = recipe.get("actions", {})
    for existing_anim in body_man["animations"]:
        aname = existing_anim["name"]
        folder = _resolve_folder_case(unit_id, aname)
        if aname == "idle":
            fps = float(recipe.get("idle_fps", idle_cfg.get("fps", 8.0)))
            body_anims.append({
                "name": aname,
                "folder": folder,
                "fps": fps,
                "loop": True,
                "frames": _save_seq(stage_dir / folder, idle_frames, [1.0] * len(idle_frames)),
            })
        elif aname == "hit":
            body_anims.append({
                "name": aname,
                "folder": folder,
                "fps": float(recipe.get("hit_fps", hit_fps)),
                "loop": False,
                "frames": _save_seq(stage_dir / folder, hit_frames, hit_durs),
            })
        elif aname in action_recipes:
            ar = action_recipes[aname]
            if ar.get("synth") == "floating_move":
                fm_frames, fm_durs, fm_fps = compose_action_1x.synthesize_floating_move(
                    base_im,
                    lean_px=int(ar.get("lean_px", 2)),
                    n_frames=int(ar.get("n_frames", 6)),
                )
                body_anims.append({
                    "name": aname,
                    "folder": folder,
                    "fps": float(ar.get("fps", fm_fps)),
                    "loop": bool(ar.get("loop", existing_anim["loop"])),
                    "frames": _save_seq(stage_dir / folder, fm_frames, fm_durs),
                })
                continue
            frames_out = []
            durs_out = []
            ar_frames = ar["frames"]
            pending_sliver_ops: list[dict[str, Any]] = []
            for fspec in ar_frames:
                if fspec.get("blank"):
                    frames_out.append(Image.new("RGBA", canvas, (0, 0, 0, 0)))
                    pending_sliver_ops = []
                else:
                    im = key_map[fspec["key"]]
                    ops = list(fspec.get("ops") or [])
                    has_arc = any(op.get("op") == "arc" for op in ops)
                    # Auto-inject #02 Blademaster waning bone-ivory sliver on follow-through frame
                    if pending_sliver_ops and not has_arc:
                        ops = ops + pending_sliver_ops
                    if ops:
                        im = _apply_fx_ops(im, ops, key_map)
                    # Branch 3 rule: Attack2 / Special frames with arc/burst receive subtle #01-#26 faction VFX!
                    is_skill = aname.lower() not in ("idle", "run", "walk", "float", "move", "hit", "death", "attack", "attack1")
                    has_fx_trigger = has_arc or any(op.get("op") == "burst" for op in ops)
                    if is_skill and (has_fx_trigger or pending_sliver_ops):
                        subclass = unit_id.split("/")[1]
                        f_key = unit_id.split("/")[-1].lower()
                        fac = f_key if f_key in ("electromancer", "pyromancer", "poisoner") else subclass
                        arr_f = np.asarray(im.convert("RGBA")).copy()
                        v_lay = np.zeros_like(arr_f)
                        _rb.draw_faction_signature_vfx(v_lay, fac, (94.0, 72.0), phase=(0 if has_fx_trigger else 1), scale=0.95)
                        im = Image.fromarray(_rb.alpha_over_hard(arr_f, v_lay), "RGBA")
                    frames_out.append(im)
                    if has_arc:
                        pending_sliver_ops = [
                            {**op, "thin_sliver": True}
                            for op in (fspec.get("ops") or [])
                            if op.get("op") == "arc" and not op.get("thin_sliver")
                        ]
                    else:
                        pending_sliver_ops = []
                durs_out.append(float(fspec.get("dur", 1.0)))
            # Normalize action pacing to #1-#26 crisp cadence (8fps death, 10fps combat/run)
            norm_fps = float(ar["fps"])
            if aname == "death":
                norm_fps = 8.0
            elif norm_fps > 10.0:
                norm_fps = 10.0
            body_anims.append({
                "name": aname,
                "folder": folder,
                "fps": norm_fps,
                "loop": bool(ar.get("loop", existing_anim["loop"])),
                "frames": _save_seq(stage_dir / folder, frames_out, durs_out),
            })
        else:
            raise ValueError(f"Missing action recipe for {unit_id}/{aname}")

    staged_roles: dict[str, Any] = {
        unit_id: {
            "canvas": list(canvas),
            "pivot": list(pivot),
            "logical_body_height": logical_h,
            "is_effect": False,
            "animations": body_anims,
        }
    }

    # 5. Migrate all attached VFX cleanly to native 1x
    vfx_overrides = recipe.get("vfx_overrides", {})
    for v_role, v_man in vfx_roles:
        vid = v_role["id"]
        vname = v_role["name"]
        # Determine logical 1x canvas & pivot from archived 2x manifest (or existing 1x if re-running)
        old_pd = float(v_man.get("pixel_density", 2))
        old_scene_off = v_man["scene"]["offset"]
        v_anims = []
        v_canvas = None
        v_pivot = None
        for va in v_man["animations"]:
            vaname = va["name"]
            vfolder = _resolve_folder_case(vid, vaname)
            old_sz = va["frames"][0]["size"]
            div = 2 if old_pd >= 2.0 else 1
            v_canvas = [int(old_sz[0] // div), int(old_sz[1] // div)]
            v_pivot = [int(round(-old_scene_off[0] / div)), int(round(-old_scene_off[1] / div))]

            ov = vfx_overrides.get(vname)
            if ov and ov.get("custom_frames"):
                # Redrawn VFX frames from custom 1x sources
                c_frames = []
                c_durs = []
                for cf in ov["custom_frames"]:
                    if cf.get("blank"):
                        c_frames.append(Image.new("RGBA", tuple(v_canvas), (0, 0, 0, 0)))
                    else:
                        c_raw = _extract_master(Path(cf["src"]), raw_root / f"VFX_{vname}_{len(c_frames)}/000.png")
                        cim, _, _ = pixelize_1x.pixelize_master_to_canvas(
                            c_raw,
                            target_height=int(cf["height"]),
                            canvas=tuple(v_canvas),
                            pivot=tuple(v_pivot),
                            offset=tuple(cf.get("offset", [0, 0])),
                            n_colors=int(ov.get("n_colors", 16)),
                            anchor_mode="bbox_center",
                        )
                        c_frames.append(cim)
                    c_durs.append(float(cf.get("dur", 1.0)))
                v_fps = float(ov.get("fps", 10.0))
                v_anims.append({
                    "name": vaname,
                    "folder": vfolder,
                    "fps": v_fps,
                    "loop": bool(va["loop"]),
                    "frames": _save_seq(stage_dir / f"VFX_{vname}_{vaname}", c_frames, c_durs),
                })
            else:
                src_dir = _vfx_source_dir(f"{vid}/{vfolder}")
                src_pngs = sorted(src_dir.glob("*.png"))
                v_frames, v_fps = migrate_vfx_1x.migrate_vfx_sequence(
                    src_pngs,
                    n_colors=16,
                    target_fps=min(12.0, max(8.0, float(va["fps"]))),
                )
                v_durs = [float(f["duration"]) for f in va["frames"]]
                # Pad/trim durations if frame count matches
                if len(v_durs) != len(v_frames):
                    v_durs = [1.0] * len(v_frames)
                v_anims.append({
                    "name": vaname,
                    "folder": vfolder,
                    "fps": v_fps,
                    "loop": bool(va["loop"]),
                    "frames": _save_seq(stage_dir / f"VFX_{vname}_{vaname}", v_frames, v_durs),
                })

        staged_roles[vid] = {
            "canvas": v_canvas,
            "pivot": v_pivot,
            "is_effect": True,
            "animations": v_anims,
        }

    return revise_pixel_1x.publish_unit_1x(unit_id, staged_roles, BACKUP_DIR)
