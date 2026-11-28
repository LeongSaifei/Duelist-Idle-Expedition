#!/usr/bin/env python3
"""Action composer for native 1x sprites: crisp Hit, Run, Attack smears, and pacing.

- Synthesizes identity-locked 1x Hit animations directly from the hero base pose
  (knockback recoil + #1-#26 white/warm impact flash frame + settle).
- Composes Attack / Special / Run / Death sequences from a compact set of 1x
  palette-locked keyframes with optional pixel-perfect 1x slash smear arcs,
  motion afterimages, and non-uniform frame duration pacing curves.
"""
from __future__ import annotations

import math
from typing import Any, Sequence

import numpy as np
from PIL import Image, ImageDraw


def _desaturate_house(rgb: tuple[int, int, int], max_sat: float = 0.50) -> tuple[int, int, int]:
    """Clamp accent RGB to #1-#26 dark-fantasy saturation range."""
    r, g, b = rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0
    cmax = max(r, g, b)
    cmin = min(r, g, b)
    sat = (cmax - cmin) / cmax if cmax > 1e-5 else 0.0
    if sat > max_sat:
        sc = max_sat / sat
        r = cmax - (cmax - r) * sc
        g = cmax - (cmax - g) * sc
        b = cmax - (cmax - b) * sc
    return (int(round(r * 255)), int(round(g * 255)), int(round(b * 255)))


HOUSE_IVORY_RGB: tuple[int, int, int] = (242, 234, 206)


def shift_sprite(image: Image.Image, dx: int, dy: int) -> Image.Image:
    """Shift an entire 1x sprite by exact integer pixels."""
    arr = np.asarray(image.convert("RGBA"))
    h, w = arr.shape[:2]
    out = np.zeros_like(arr)
    ys, xs = np.where(arr[:, :, 3] > 0)
    if len(ys) == 0:
        return Image.fromarray(out, "RGBA")
    nys, nxs = ys + dy, xs + dx
    valid = (nys >= 0) & (nys < h) & (nxs >= 0) & (nxs < w)
    out[nys[valid], nxs[valid]] = arr[ys[valid], xs[valid]]
    return Image.fromarray(out, "RGBA")


def tint_hit_flash(
    image: Image.Image,
    flash_rgb: tuple[int, int, int] = HOUSE_IVORY_RGB,
    blend: float = 0.92,
) -> Image.Image:
    """Create a crisp #02 Blademaster / #03 Executioner warm bone-ivory hit silhouette (binary alpha)."""
    arr = np.asarray(image.convert("RGBA")).copy()
    mask = arr[:, :, 3] > 0
    if not mask.any():
        return Image.fromarray(arr, "RGBA")
    fg = arr[mask][:, :3].astype(np.float32)
    target = np.array(flash_rgb, dtype=np.float32)
    mixed = np.clip(np.round(fg * (1.0 - blend) + target * blend), 0, 255).astype(np.uint8)
    arr[mask, :3] = mixed
    arr[mask, 3] = 255
    return Image.fromarray(arr, "RGBA")


def synthesize_hit_frames(
    base_image: Image.Image,
    recoil_dir: int = -1,
    flash_rgb: tuple[int, int, int] = HOUSE_IVORY_RGB,
) -> tuple[list[Image.Image], list[float], float]:
    """Generate 4 crisp 1x Hit frames directly from base sprite (zero identity drift)."""
    # F0: sharp knockback + #02 Blademaster bone-ivory silhouette; F1: peak recoil; F2: recover; F3: settle
    f0 = tint_hit_flash(shift_sprite(base_image, recoil_dir * 2, 0), flash_rgb=flash_rgb, blend=0.95)
    f1 = shift_sprite(base_image, recoil_dir * 3, 0)
    f2 = shift_sprite(base_image, recoil_dir * 1, 0)
    f3 = base_image.convert("RGBA").copy()
    return [f0, f1, f2, f3], [1.0, 1.1, 0.9, 1.0], 10.0


def draw_pixel_slash_arc(
    image: Image.Image,
    center: tuple[int, int],
    radius_x: float,
    radius_y: float,
    start_deg: float,
    end_deg: float,
    thickness: float,
    outer_hex: str,
    inner_hex: str,
    tip_hex: str | None = None,
    thin_sliver: bool = False,
) -> Image.Image:
    """Overlay a razor-clean #02 Blademaster / #05 Warlord solid bone-ivory sweeping crescent smear.

    Uses solid parchment-ivory (#F2EACE) as the primary sweeping crescent mass with a subtle
    1-2px muted inner-edge accent derived from inner_hex (clamped to #1-#26 saturation).
    When thin_sliver=True, draws the iconic #02 Blademaster follow-through 1-3px waning arc.
    """
    arr = np.asarray(image.convert("RGBA")).copy()
    h, w = arr.shape[:2]
    cx, cy = float(center[0]), float(center[1])
    raw_accent = tuple(bytes.fromhex(inner_hex.lstrip("#")))
    accent_rgb = _desaturate_house(raw_accent, max_sat=0.48)

    # Slightly expand arc reach to match #02 Blademaster / #05 Warlord sweeping silhouette ratio
    rx = float(radius_x) * (1.22 if thin_sliver else 1.18)
    ry = float(radius_y) * (1.18 if thin_sliver else 1.15)

    a0 = math.radians(start_deg)
    a1 = math.radians(end_deg)
    samples = 64
    outer_pts, inner_pts = [], []
    if thin_sliver:
        thick_ratio = 0.13
    else:
        thick_ratio = min(0.42, max(0.20, (thickness * 1.55) / max(8.0, min(rx, ry))))

    for i in range(samples + 1):
        u = i / float(samples)
        ang = a0 + (a1 - a0) * u
        ca, sa = math.cos(ang), math.sin(ang)
        outer_pts.append((cx + rx * ca, cy + ry * sa))
        if thin_sliver:
            env = (math.sin(u * math.pi) ** 0.75) * (0.25 + 0.75 * u)
        else:
            env = (u ** 0.65) * (math.sin(min(1.0, u * 0.92 + 0.04) * math.pi) ** 0.55)
        th = thick_ratio * env
        inner_pts.append((cx + rx * (1.0 - th) * ca, cy + ry * (1.0 - th) * sa))

    poly = outer_pts + list(reversed(inner_pts))
    mask_im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask_im).polygon([(round(x), round(y)) for x, y in poly], fill=255)
    mask = np.asarray(mask_im) > 127

    arr[mask] = [HOUSE_IVORY_RGB[0], HOUSE_IVORY_RGB[1], HOUSE_IVORY_RGB[2], 255]

    in_im = Image.new("L", (w, h), 0)
    dr_in = ImageDraw.Draw(in_im)
    for i in range(len(inner_pts) - 1):
        dr_in.line(
            [(round(inner_pts[i][0]), round(inner_pts[i][1])),
             (round(inner_pts[i + 1][0]), round(inner_pts[i + 1][1]))],
            fill=255,
            width=1 if thin_sliver else 2,
        )
    in_band = mask & (np.asarray(in_im) > 127)
    arr[in_band] = [accent_rgb[0], accent_rgb[1], accent_rgb[2], 255]
    return Image.fromarray(arr, "RGBA")


def overlay_afterimage(
    base_frame: Image.Image,
    ghost_frame: Image.Image,
    dx: int,
    dy: int,
    tint_hex: str,
) -> Image.Image:
    """Place a clean 1x pixel silhouette afterimage BEHIND base_frame (for Dash/Spin)."""
    fg = np.asarray(base_frame.convert("RGBA")).copy()
    gh = np.asarray(shift_sprite(ghost_frame, dx, dy).convert("RGBA"))
    r, g, b = bytes.fromhex(tint_hex.lstrip("#"))
    gh_mask = (gh[:, :, 3] > 0) & (fg[:, :, 3] == 0)
    # Sparse 1x checkerboard dither keeps afterimage airy without semi-transparency
    h, w = fg.shape[:2]
    yy, xx = np.indices((h, w))
    checker = ((xx + yy) % 2) == 0
    place = gh_mask & checker
    fg[place] = [r, g, b, 255]
    return Image.fromarray(fg, "RGBA")


def synthesize_floating_move(
    base_image: Image.Image,
    lean_px: int = 2,
    n_frames: int = 6,
) -> tuple[list[Image.Image], list[float], float]:
    """Synthesize a crisp forward-leaning floating/gliding move cycle from 1x base pose."""
    base = np.asarray(base_image.convert("RGBA"))
    h, w = base.shape[:2]
    ys, xs = np.where(base[:, :, 3] > 0)
    if len(ys) == 0:
        return [base_image.copy() for _ in range(n_frames)], [1.0] * n_frames, 10.0
    y_top, y_bot = int(ys.min()), int(ys.max())
    bh = max(1, y_bot - y_top + 1)
    hover = [0, -1, -2, -1, 0, 1]
    frames = []
    for fi in range(n_frames):
        dy = hover[fi % len(hover)]
        out = np.zeros_like(base)
        for y in range(y_top, y_bot + 1):
            # Forward shear: top leans right by +lean_px, bottom trails left by -lean_px
            frac = (y - y_top) / float(bh)
            dx = int(round(lean_px * (1.0 - 2.0 * frac)))
            if frac > 0.65:
                dx += -1 if (fi % 2 == 0) else 0
            ny = y + dy
            if not (0 <= ny < h):
                continue
            row = base[y]
            for x in range(w):
                if row[x, 3] > 0:
                    nx = x + dx
                    if 0 <= nx < w:
                        out[ny, nx] = row[x]
        frames.append(Image.fromarray(out, "RGBA"))
    return frames, [1.0] * n_frames, 10.0
