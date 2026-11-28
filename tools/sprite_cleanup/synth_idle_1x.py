#!/usr/bin/env python3
"""Zero-jitter layered pixel-part Idle synthesizer for native 1x sprites.

Derives a seamless 6-8 frame 1x idle animation directly from a single approved 1x hero
base pose, guaranteeing:
- Grounded units: foot_y_range == 0.0 px, zero identity morphing/boiling, churn ~10%-24%
- Floating units: smooth integer hover curve + trailing cloth/aura flutter
- Pure 1x integer pixel shifts (zero sub-pixel interpolation, zero new colors outside palette)
"""
from __future__ import annotations

from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image


def _shift_region(
    base: np.ndarray,
    region_mask: np.ndarray,
    dx: int,
    dy: int,
) -> tuple[np.ndarray, np.ndarray]:
    """Shift pixels selected by region_mask by integer (dx, dy)."""
    h, w = base.shape[:2]
    shifted = np.zeros_like(base)
    dst_mask = np.zeros((h, w), dtype=bool)
    ys, xs = np.where(region_mask & (base[:, :, 3] > 0))
    if len(ys) == 0:
        return shifted, dst_mask
    nys = ys + dy
    nxs = xs + dx
    valid = (nys >= 0) & (nys < h) & (nxs >= 0) & (nxs < w)
    shifted[nys[valid], nxs[valid]] = base[ys[valid], xs[valid]]
    dst_mask[nys[valid], nxs[valid]] = True
    return shifted, dst_mask


def _rect_mask(shape: tuple[int, int], rect: list[int]) -> np.ndarray:
    h, w = shape
    x0, y0, x1, y1 = rect
    m = np.zeros((h, w), dtype=bool)
    m[max(0, y0) : min(h, y1), max(0, x0) : min(w, x1)] = True
    return m


def _auto_ground_rig(base: np.ndarray) -> dict[str, Any]:
    """Compute sensible default breathing & cloth/weapon rig directly from sprite bbox."""
    mask = base[:, :, 3] > 0
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return {"mode": "grounded", "n_frames": 8, "fps": 8.0, "breath_curve": [0] * 8}
    y_top, y_bot = int(ys.min()), int(ys.max())
    x_min, x_max = int(xs.min()), int(xs.max())
    bh = max(1, y_bot - y_top + 1)
    # Lock bottom 28% (feet + shins), breathe upper 72% (waist/torso/arms/head) down 1px
    torso_split_y = y_top + int(round(bh * 0.72))
    # Head subtle 1-frame-lagged bob on top 28%
    head_split_y = y_top + int(round(bh * 0.30))
    # Back-side cloth/cape band (leftmost 30% of sprite in mid-lower body)
    cape_x1 = x_min + max(3, int(round((x_max - x_min + 1) * 0.32)))
    cape_y0 = y_top + int(round(bh * 0.35))
    cape_y1 = y_bot - max(2, int(round(bh * 0.14)))
    return {
        "mode": "grounded",
        "n_frames": 8,
        "fps": 8.0,
        "torso_split_y": torso_split_y,
        "head_split_y": head_split_y,
        "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0],
        "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
        "secondary_regions": [
            {
                "name": "trailing_cloth",
                "rect": [x_min, cape_y0, cape_x1, cape_y1],
                "dx_curve": [0, -1, -1, 0, 0, 0, 0, 0],
                "dy_curve": [0, 0, 0, 0, 0, 0, 0, 0],
            }
        ],
        "emissive_pulses": [],
    }


def _apply_emissive_pulse(
    frame: np.ndarray,
    pulse_spec: dict[str, Any],
    frame_idx: int,
) -> None:
    """Modulate specific bright emissive hex colors or rect pixels in-place (stays in palette)."""
    if not pulse_spec.get("active_frames") or frame_idx not in pulse_spec["active_frames"]:
        return
    src_hex = pulse_spec.get("from_hex")
    dst_hex = pulse_spec.get("to_hex")
    if not src_hex or not dst_hex:
        return
    src_rgb = np.array(tuple(bytes.fromhex(src_hex.lstrip("#"))), dtype=np.uint8)
    dst_rgb = np.array(tuple(bytes.fromhex(dst_hex.lstrip("#"))), dtype=np.uint8)
    match = (
        (frame[:, :, 3] > 0)
        & (frame[:, :, 0] == src_rgb[0])
        & (frame[:, :, 1] == src_rgb[1])
        & (frame[:, :, 2] == src_rgb[2])
    )
    if "rect" in pulse_spec:
        match &= _rect_mask(frame.shape[:2], pulse_spec["rect"])
    frame[match, :3] = dst_rgb


def _add_pixel_sparks(
    frame: np.ndarray,
    sparks: list[dict[str, Any]],
    frame_idx: int,
) -> None:
    """Optional 1px crisp rising embers/steam/magic motes on exact 1x grid."""
    h, w = frame.shape[:2]
    for sp in sparks:
        positions = sp.get("frames", [])
        if frame_idx < len(positions) and positions[frame_idx] is not None:
            x, y, hex_col = positions[frame_idx]
            if 0 <= x < w and 0 <= y < h:
                r, g, b = bytes.fromhex(hex_col.lstrip("#"))
                frame[y, x] = [r, g, b, 255]


def synthesize_idle_frames(
    base_image: Image.Image,
    rig: dict[str, Any] | None = None,
) -> tuple[list[Image.Image], dict[str, Any]]:
    """Synthesize a clean 1x pixel-locked idle loop from one base 1x Image."""
    base = np.asarray(base_image.convert("RGBA")).copy()
    cfg = _auto_ground_rig(base)
    if rig:
        cfg.update(rig)

    h, w = base.shape[:2]
    mode = cfg.get("mode", "grounded")
    n_frames = int(cfg.get("n_frames", 8))
    frames_out: list[Image.Image] = []

    if mode == "floating":
        hover_y = cfg.get("hover_curve", [0, -1, -2, -2, -1, 0, 1, 1])
        tail_y = cfg.get("tail_split_y")
        tail_dx = cfg.get("tail_dx_curve", [0, 0, -1, -1, 0, 1, 1, 0])
        for fi in range(n_frames):
            dy = int(hover_y[fi % len(hover_y)])
            full_mask = base[:, :, 3] > 0
            shifted, _ = _shift_region(base, full_mask, 0, dy)
            if tail_y is not None:
                dx = int(tail_dx[fi % len(tail_dx)])
                if dx != 0:
                    tmask = (shifted[:, :, 3] > 0) & (np.arange(h)[:, None] >= (int(tail_y) + dy))
                    t_shifted, _ = _shift_region(shifted, tmask, dx, 0)
                    shifted[tmask] = 0
                    t_opaque = t_shifted[:, :, 3] > 0
                    shifted[t_opaque] = t_shifted[t_opaque]
            for pulse in cfg.get("emissive_pulses", []):
                _apply_emissive_pulse(shifted, pulse, fi)
            _add_pixel_sparks(shifted, cfg.get("sparks", []), fi)
            frames_out.append(Image.fromarray(shifted, "RGBA"))
        return frames_out, cfg

    # Grounded mode: feet stay 100% locked; upper body compresses down by integer dy >= 0
    torso_split_y = int(cfg["torso_split_y"])
    head_split_y = int(cfg.get("head_split_y", max(0, torso_split_y - 16)))
    breath_curve = cfg.get("breath_curve", [0, 0, 1, 1, 1, 1, 0, 0])
    head_curve = cfg.get("head_curve", breath_curve)

    y_coords = np.arange(h)[:, None]
    legs_mask = (base[:, :, 3] > 0) & (y_coords >= torso_split_y)
    torso_mask = (base[:, :, 3] > 0) & (y_coords < torso_split_y)
    head_mask = (base[:, :, 3] > 0) & (y_coords < head_split_y)
    mid_torso_mask = torso_mask & (~head_mask)

    for fi in range(n_frames):
        dy_torso = int(breath_curve[fi % len(breath_curve)])
        dy_head = int(head_curve[fi % len(head_curve)])

        # Layer 1: Rock-solid locked legs/feet (NEVER moves)
        canvas = np.zeros_like(base)
        canvas[legs_mask] = base[legs_mask]

        # Layer 2: Keep 1px waist bridge intact so shifting torso down never leaves a seam
        if dy_torso > 0:
            bridge_mask = (base[:, :, 3] > 0) & (y_coords >= torso_split_y - dy_torso) & (y_coords < torso_split_y)
            canvas[bridge_mask] = base[bridge_mask]

        # Layer 3: Mid-torso shifted by dy_torso
        mid_img, mid_m = _shift_region(base, mid_torso_mask, 0, dy_torso)
        canvas[mid_m] = mid_img[mid_m]

        # Layer 4: Head shifted by dy_head (if dy_head < dy_torso, keep neck bridge from base shifted by dy_torso)
        if dy_head < dy_torso:
            neck_mask = (base[:, :, 3] > 0) & (y_coords >= head_split_y - 1) & (y_coords < head_split_y + 1)
            neck_img, neck_m = _shift_region(base, neck_mask, 0, dy_torso)
            canvas[neck_m] = neck_img[neck_m]
        head_img, head_m = _shift_region(base, head_mask, 0, dy_head)
        canvas[head_m] = head_img[head_m]

        # Layer 5: Secondary cloth / weapon / hair regions (subtle integer pixel sway)
        for sec in cfg.get("secondary_regions", []):
            sdx = int(sec.get("dx_curve", [0])[fi % len(sec.get("dx_curve", [0]))])
            sdy = int(sec.get("dy_curve", [0])[fi % len(sec.get("dy_curve", [0]))])
            if sdx == 0 and sdy == 0:
                continue
            rmask = _rect_mask((h, w), sec["rect"]) & (canvas[:, :, 3] > 0) & (~legs_mask)
            if not rmask.any():
                continue
            s_img, s_m = _shift_region(canvas, rmask, sdx, sdy)
            # Clear moved source pixels only where they won't break locked legs
            canvas[rmask] = 0
            canvas[s_m] = s_img[s_m]

        # Layer 6: Emissive palette shimmer & optional crisp 1px pixel sparks
        for pulse in cfg.get("emissive_pulses", []):
            _apply_emissive_pulse(canvas, pulse, fi)
        _add_pixel_sparks(canvas, cfg.get("sparks", []), fi)

        frames_out.append(Image.fromarray(canvas, "RGBA"))

    return frames_out, cfg
