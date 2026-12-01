#!/usr/bin/env python3
"""Option C v2 Production Engine: Single 1x Base Sprite + 2D Hierarchical Rig + #1-#26 House-Style VFX.

Calibrated directly to the empirical visual DNA of the 26 original benchmark characters
(#01 Berserker through #26 Colossus):
  - 14-color muted dusky dark-fantasy palette (med_sat ~0.35, p90_sat <= 0.56, cool plum-slate shadows)
  - Hard binary alpha (Alpha in {0, 255}, zero semi-transparent pixels)
  - 4x EPX RotSprite pixel-art rotation (zero anti-aliasing blur, zero mixels)
  - Grounded 0.0px foot-lock for Idle (8 FPS, zero ambient glitter clutter)
  - Signature #02 Blademaster / #05 Warlord sweeping solid bone-ivory (#F2EACE) slash crescent
    followed by a razor-thin waning sliver + #01 Berserker 1px elemental wisps
  - #02 Blademaster 1-frame solid bone-ivory Hit silhouette
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

from asset_paths import ROOT
import build_batch_1x
import migrate_vfx_1x
import pixelize_1x
import revise_pixel_1x

HOUSE_IVORY: tuple[int, int, int, int] = (242, 234, 206, 255)
HOUSE_INK: tuple[int, int, int, int] = (34, 28, 46, 255)
HOUSE_DUST: tuple[int, int, int, int] = (146, 134, 124, 255)


# ---------------------------------------------------------------------------
# 1. #1-#26 House-Style Palette Harmonizer
# ---------------------------------------------------------------------------

def harmonize_to_house_style(
    rgba: np.ndarray,
    max_sat: float = 0.56,
    sat_scale: float = 0.82,
    shadow_tint: tuple[float, float, float] = (34.0, 28.0, 46.0),
    n_colors: int = 14,
    locked_palette: np.ndarray | None = None,
) -> tuple[np.ndarray, np.ndarray]:
    """Grade a 1x RGBA sprite into the #1-#26 muted dark-fantasy palette (returns graded_arr, palette_rgb)."""
    out = rgba.copy()
    occ = out[:, :, 3] > 127
    if not np.any(occ):
        pal = locked_palette if locked_palette is not None else np.zeros((0, 3), dtype=np.uint8)
        return out, pal

    rgb = out[occ, :3].astype(np.float32) / 255.0
    cmax = rgb.max(axis=1)
    cmin = rgb.min(axis=1)
    delta = cmax - cmin
    sat = np.where(cmax > 1e-5, delta / np.maximum(cmax, 1e-5), 0.0)
    val = cmax

    new_sat = np.minimum(max_sat, sat * sat_scale)
    scale_s = np.where(sat > 1e-5, new_sat / np.maximum(sat, 1e-5), 1.0)
    rgb_desat = val[:, None] - (val[:, None] - rgb) * scale_s[:, None]

    luma = 0.299 * rgb_desat[:, 0] + 0.587 * rgb_desat[:, 1] + 0.114 * rgb_desat[:, 2]
    dark_w = np.clip((0.28 - luma) / 0.28, 0.0, 1.0) * 0.36
    st = np.array(shadow_tint, dtype=np.float32) / 255.0
    rgb_graded = rgb_desat * (1.0 - dark_w[:, None]) + st[None, :] * dark_w[:, None]
    rgb_graded = np.clip(rgb_graded * 0.97, 0.0, 1.0)
    pix = np.rint(rgb_graded * 255.0).astype(np.uint8)

    if locked_palette is not None and len(locked_palette) > 0:
        pal_f = locked_palette.astype(np.float32)
        d2 = np.sum((pix[:, None, :].astype(np.float32) - pal_f[None, :, :]) ** 2, axis=-1)
        q_rgb = locked_palette[np.argmin(d2, axis=1)]
        pal_out = locked_palette.astype(np.uint8)
    else:
        strip = Image.fromarray(pix.reshape(1, -1, 3), mode="RGB").quantize(
            colors=max(2, n_colors),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        )
        q_rgb = np.array(strip.convert("RGB")).reshape(-1, 3)
        pal_out = np.unique(q_rgb, axis=0).astype(np.uint8)

    out[occ, :3] = q_rgb
    out[occ, 3] = 255
    out[~occ] = 0
    return out, pal_out


def desaturate_rgb_to_house(rgb: tuple[int, int, int], max_sat: float = 0.52) -> tuple[int, int, int, int]:
    """Clamp any accent RGB into #1-#26 dark-fantasy saturation ceiling."""
    r, g, b = rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0
    cmax = max(r, g, b)
    cmin = min(r, g, b)
    sat = (cmax - cmin) / cmax if cmax > 1e-5 else 0.0
    if sat > max_sat:
        sc = max_sat / sat
        r = cmax - (cmax - r) * sc
        g = cmax - (cmax - g) * sc
        b = cmax - (cmax - b) * sc
    return (int(round(r * 255)), int(round(g * 255)), int(round(b * 255)), 255)


# ---------------------------------------------------------------------------
# 1b. Option C v4 Shadow-Anchored Adaptive Palette Profiles (#01-#38 Calibrated)
# ---------------------------------------------------------------------------

COLOR_PROFILES: dict[str, dict[str, float | int]] = {
    "human_martial":   {"med_L": 0.27, "p90_L": 0.64, "sat_boost": 1.16, "max_sat": 0.62, "n_colors": 16},
    "human_bright":    {"med_L": 0.33, "p90_L": 0.72, "sat_boost": 1.24, "max_sat": 0.66, "n_colors": 16},
    "monster_vivid":   {"med_L": 0.34, "p90_L": 0.68, "sat_boost": 1.26, "max_sat": 0.66, "n_colors": 12},
    "monster_inferno": {"med_L": 0.28, "p90_L": 0.74, "sat_boost": 1.38, "max_sat": 0.76, "n_colors": 12},
    "monster_arcane":  {"med_L": 0.30, "p90_L": 0.68, "sat_boost": 1.24, "max_sat": 0.64, "n_colors": 12},
}


def default_color_profile_for_unit(unit_id: str) -> str:
    parts = unit_id.split("/")
    cat = parts[0] if len(parts) >= 1 else "Humans"
    fac = parts[1] if len(parts) >= 2 else ""
    if cat == "Humans":
        return "human_martial" if fac in ("Samurai", "Assassin") else "human_bright"
    if fac == "Inferno":
        return "monster_inferno"
    if fac in ("Undead", "Void"):
        return "monster_arcane"
    return "monster_vivid"


def grade_to_original_profile(
    rgba: np.ndarray,
    profile_name: str = "human_bright",
    locked_palette: np.ndarray | None = None,
    overrides: dict[str, float | int] | None = None,
) -> tuple[np.ndarray, np.ndarray]:
    """Shadow-anchoring S-curve luminance/saturation grading calibrated to #01-#38 originals.

    Keeps deep shadows crisp (no milky gray fog), opens crushed midtones, stretches highlights
    to #01-#26 brightness (p90_L ~0.62-0.76), and quantizes to 16 cols (Humans) / 12 cols (Monsters).
    Supports per-unit `overrides` (med_L, p90_L, sat_boost, max_sat, max_gain, p10_anchor, n_colors).
    """
    prof = dict(COLOR_PROFILES.get(profile_name, COLOR_PROFILES["human_bright"]))
    if overrides:
        prof.update(overrides)
    out = rgba.copy()
    occ = out[:, :, 3] > 127
    if not np.any(occ):
        pal = locked_palette if locked_palette is not None else np.zeros((0, 3), dtype=np.uint8)
        return out, pal

    rgb = out[occ, :3].astype(np.float32) / 255.0
    lum = 0.2126 * rgb[:, 0] + 0.7152 * rgb[:, 1] + 0.0722 * rgb[:, 2]
    p10_L = float(np.percentile(lum, 10))
    p90_L = float(np.percentile(lum, 90))

    target_med = float(prof["med_L"])
    target_p90 = float(prof["p90_L"])
    max_gain = float(prof.get("max_gain", 2.05))

    # Pure multiplicative highlight stretch anchored at black (preserves hue ratios & crisp shadows)
    gain = 1.0
    if p90_L < target_p90 and p90_L > 0.05:
        gain = float(np.clip(target_p90 / p90_L, 1.0, max_gain))
    rgb_g = np.clip(rgb * gain, 0.0, 1.0)

    lum_g = 0.2126 * rgb_g[:, 0] + 0.7152 * rgb_g[:, 1] + 0.0722 * rgb_g[:, 2]
    med_g = float(np.median(lum_g))
    if med_g < target_med * 0.90 and med_g > 0.03:
        desired = med_g + (target_med - med_g) * 0.55
        gamma = float(np.clip(math.log(max(0.05, desired)) / math.log(max(0.03, med_g)), 0.70, 1.0))
        rgb_g = np.power(rgb_g, gamma)

    # Re-anchor shadow toe so deepest pixels remain dark & punchy (never washed-out gray/lilac)
    lum_g2 = 0.2126 * rgb_g[:, 0] + 0.7152 * rgb_g[:, 1] + 0.0722 * rgb_g[:, 2]
    p10_g2 = float(np.percentile(lum_g2, 10))
    p10_cap = float(prof.get("p10_anchor", 0.16))
    if p10_g2 > p10_cap:
        toe_strength = float(np.clip((p10_g2 - p10_cap) * 2.2, 0.18, 0.48))
        toe_w = np.clip((0.32 - lum_g2) / 0.32, 0.0, 1.0)
        rgb_g = np.clip(rgb_g * (1.0 - toe_strength * toe_w[:, None]), 0.0, 1.0)

    # Restore vivid saturation within #01-#26 natural ceiling
    cmax = rgb_g.max(axis=1)
    cmin = rgb_g.min(axis=1)
    sat = np.where(cmax > 1e-5, (cmax - cmin) / np.maximum(cmax, 1e-5), 0.0)
    p90_s = float(np.percentile(sat, 90))
    max_sat = float(prof["max_sat"])
    eff_boost = float(prof["sat_boost"]) if p90_s < max_sat * 0.85 else 1.0
    if p90_s < 0.32:
        eff_boost = max(eff_boost, 1.44)
    new_sat = np.minimum(max_sat, sat * eff_boost)
    scale_s = np.where(sat > 1e-5, new_sat / np.maximum(sat, 1e-5), 1.0)
    rgb_s = np.clip(cmax[:, None] - (cmax[:, None] - rgb_g) * scale_s[:, None], 0.0, 1.0)

    pix = np.rint(rgb_s * 255.0).astype(np.uint8)
    if locked_palette is not None and len(locked_palette) > 0:
        pal_f = locked_palette.astype(np.float32)
        d2 = np.sum((pix[:, None, :].astype(np.float32) - pal_f[None, :, :]) ** 2, axis=-1)
        q_rgb = locked_palette[np.argmin(d2, axis=1)]
        pal_out = locked_palette.astype(np.uint8)
    else:
        strip = Image.fromarray(pix.reshape(1, -1, 3), mode="RGB").quantize(
            colors=int(prof["n_colors"]),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        )
        q_rgb = np.array(strip.convert("RGB")).reshape(-1, 3)
        pal_out = np.unique(q_rgb, axis=0).astype(np.uint8)

    out[occ, :3] = q_rgb
    out[occ, 3] = 255
    out[~occ] = 0
    return out, pal_out


# ---------------------------------------------------------------------------
# 2. Crisp 1x RotSprite (4x EPX) Rotation & Cleanup
# ---------------------------------------------------------------------------

def _scale2x_epx(arr: np.ndarray) -> np.ndarray:
    out = np.repeat(np.repeat(arr, 2, axis=0), 2, axis=1)
    p = np.pad(arr, ((1, 1), (1, 1), (0, 0)), mode="edge")
    A = p[0:-2, 1:-1]
    B = p[1:-1, 2:]
    D = p[2:, 1:-1]
    E = p[1:-1, 0:-2]

    cond = (~np.all(A == D, axis=-1)) & (~np.all(E == B, axis=-1))
    m00 = np.all(A == E, axis=-1) & cond
    m01 = np.all(A == B, axis=-1) & cond
    m10 = np.all(D == E, axis=-1) & cond
    m11 = np.all(D == B, axis=-1) & cond

    out[0::2, 0::2][m00] = A[m00]
    out[0::2, 1::2][m01] = B[m01]
    out[1::2, 0::2][m10] = E[m10]
    out[1::2, 1::2][m11] = D[m11]
    return out


def rotate_part_rotsprite(
    part_rgba: np.ndarray,
    pivot_xy: tuple[float, float],
    angle_deg: float,
    world_pivot_xy: tuple[float, float],
    canvas_size: tuple[int, int] = (162, 162),
    scale_x: float = 1.0,
    scale_y: float = 1.0,
) -> np.ndarray:
    """RotSprite-style 4x EPX nearest-neighbor rotation onto native 1x grid (strict binary alpha)."""
    cw, ch = canvas_size
    out = np.zeros((ch, cw, 4), dtype=np.uint8)
    ys, xs = np.where(part_rgba[:, :, 3] > 127)
    if len(xs) == 0:
        return out

    x0 = max(0, int(xs.min()) - 2)
    y0 = max(0, int(ys.min()) - 2)
    x1 = min(part_rgba.shape[1], int(xs.max()) + 3)
    y1 = min(part_rgba.shape[0], int(ys.max()) + 3)
    crop = part_rgba[y0:y1, x0:x1]
    px_local = pivot_xy[0] - x0
    py_local = pivot_xy[1] - y0

    if abs(angle_deg) < 0.5 and abs(scale_x - 1.0) < 0.02 and abs(scale_y - 1.0) < 0.02:
        dx = int(round(world_pivot_xy[0] - px_local))
        dy = int(round(world_pivot_xy[1] - py_local))
        ch_c, cw_c = crop.shape[:2]
        sx0 = max(0, -dx)
        sy0 = max(0, -dy)
        sx1 = min(cw_c, cw - dx)
        sy1 = min(ch_c, ch - dy)
        if sx1 > sx0 and sy1 > sy0:
            out[dy + sy0 : dy + sy1, dx + sx0 : dx + sx1] = crop[sy0:sy1, sx0:sx1]
            out[out[:, :, 3] <= 127] = 0
            out[out[:, :, 3] > 127, 3] = 255
        return out

    up = _scale2x_epx(_scale2x_epx(crop))
    sf = 4.0
    up_h, up_w = up.shape[:2]
    up_px, up_py = px_local * sf, py_local * sf

    rad = math.radians(angle_deg)
    cos_a, sin_a = math.cos(rad), math.sin(rad)

    corners = np.array([
        [0 - px_local, 0 - py_local],
        [crop.shape[1] - px_local, 0 - py_local],
        [0 - px_local, crop.shape[0] - py_local],
        [crop.shape[1] - px_local, crop.shape[0] - py_local],
    ], dtype=np.float64)
    corners[:, 0] *= scale_x
    corners[:, 1] *= scale_y
    rx = corners[:, 0] * cos_a - corners[:, 1] * sin_a + world_pivot_xy[0]
    ry = corners[:, 0] * sin_a + corners[:, 1] * cos_a + world_pivot_xy[1]

    wx0 = max(0, int(math.floor(rx.min())) - 1)
    wy0 = max(0, int(math.floor(ry.min())) - 1)
    wx1 = min(cw, int(math.ceil(rx.max())) + 2)
    wy1 = min(ch, int(math.ceil(ry.max())) + 2)
    if wx1 <= wx0 or wy1 <= wy0:
        return out

    gx, gy = np.meshgrid(np.arange(wx0, wx1, dtype=np.float64), np.arange(wy0, wy1, dtype=np.float64))
    dx = gx - world_pivot_xy[0]
    dy = gy - world_pivot_xy[1]
    lx = (dx * cos_a + dy * sin_a) / max(0.05, scale_x)
    ly = (-dx * sin_a + dy * cos_a) / max(0.05, scale_y)

    ux = np.rint(lx * sf + up_px).astype(np.int32)
    uy = np.rint(ly * sf + up_py).astype(np.int32)
    valid = (ux >= 0) & (ux < up_w) & (uy >= 0) & (uy < up_h)
    sub = np.zeros((wy1 - wy0, wx1 - wx0, 4), dtype=np.uint8)
    sub[valid] = up[uy[valid], ux[valid]]
    sub[sub[:, :, 3] <= 127] = 0
    sub[sub[:, :, 3] > 127, 3] = 255
    out[wy0:wy1, wx0:wx1] = sub
    return out


def alpha_over_hard(dst: np.ndarray, src: np.ndarray) -> np.ndarray:
    mask = src[:, :, 3] > 127
    dst[mask] = src[mask]
    dst[mask, 3] = 255
    return dst


def clean_orphans_1x(arr: np.ndarray) -> np.ndarray:
    out = arr.copy()
    occ = out[:, :, 3] > 127
    p = np.pad(occ, 1, mode="constant", constant_values=False)
    n4 = p[:-2, 1:-1].astype(np.int8) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
    out[occ & (n4 == 0)] = 0
    return out


def repair_pinholes_1x(arr: np.ndarray) -> np.ndarray:
    out = arr.copy()
    occ = out[:, :, 3] > 127
    p = np.pad(occ, 1, mode="constant", constant_values=False)
    n4 = p[:-2, 1:-1].astype(np.int8) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
    pinhole = (~occ) & (n4 == 4)
    if np.any(pinhole):
        ys, xs = np.where(pinhole)
        out[ys, xs] = out[ys - 1, xs]
        out[ys, xs, 3] = 255
    return out


def patch_joint_cap(
    rgba: np.ndarray,
    cx: float,
    cy: float,
    radius: float,
    color: tuple[int, int, int, int],
    only_empty: bool = True,
) -> None:
    """Pad a circular joint cap around a limb pivot so rotations up to +-90 deg leave zero gap cracks."""
    h, w = rgba.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    m = ((xx - cx) ** 2 + (yy - cy) ** 2) <= radius * radius
    if only_empty:
        m &= rgba[:, :, 3] <= 127
    rgba[m] = color


def sample_median_color(rgba: np.ndarray, cx: int, cy: int, r: int = 3) -> tuple[int, int, int, int]:
    """Sample nearest opaque pixel color around (cx, cy) for clean joint caps / occlusion inpainting."""
    h, w = rgba.shape[:2]
    x0, x1 = max(0, cx - r), min(w, cx + r + 1)
    y0, y1 = max(0, cy - r), min(h, cy + r + 1)
    patch = rgba[y0:y1, x0:x1]
    occ = patch[:, :, 3] > 127
    if np.any(occ):
        med = np.median(patch[occ, :3], axis=0)
        return (int(round(med[0])), int(round(med[1])), int(round(med[2])), 255)
    return HOUSE_INK


# ---------------------------------------------------------------------------
# 3. Hierarchical 2D Bone Rig & Keyframe Evaluator
# ---------------------------------------------------------------------------

@dataclass
class BoneSpec:
    name: str
    parent: str | None
    rest_pivot: tuple[float, float]
    draw_order: int
    part_rgba: np.ndarray | None = None
    sockets: dict[str, tuple[float, float]] = field(default_factory=dict)


@dataclass
class PoseTrack:
    rot: dict[str, float] = field(default_factory=dict)
    dx: dict[str, float] = field(default_factory=dict)
    dy: dict[str, float] = field(default_factory=dict)
    sx: dict[str, float] = field(default_factory=dict)
    sy: dict[str, float] = field(default_factory=dict)


def eval_keyframes(keyframes: list[tuple[float, dict[str, dict[str, float]]]], t: float) -> PoseTrack:
    if t <= keyframes[0][0]:
        kf = keyframes[0][1]
        return PoseTrack(**{ch: dict(kf.get(ch, {})) for ch in ("rot", "dx", "dy", "sx", "sy")})
    if t >= keyframes[-1][0]:
        kf = keyframes[-1][1]
        return PoseTrack(**{ch: dict(kf.get(ch, {})) for ch in ("rot", "dx", "dy", "sx", "sy")})

    for i in range(len(keyframes) - 1):
        t0, k0 = keyframes[i]
        t1, k1 = keyframes[i + 1]
        if t0 <= t <= t1:
            u = (t - t0) / max(1e-6, t1 - t0)
            u = u * u * (3.0 - 2.0 * u)
            res: dict[str, dict[str, float]] = {}
            for ch in ("rot", "dx", "dy", "sx", "sy"):
                d0 = k0.get(ch, {})
                d1 = k1.get(ch, {})
                default = 1.0 if ch in ("sx", "sy") else 0.0
                keys = set(d0) | set(d1)
                res[ch] = {bn: d0.get(bn, default) + (d1.get(bn, default) - d0.get(bn, default)) * u for bn in keys}
            return PoseTrack(**res)
    return PoseTrack()


class SkeletonRig:
    def __init__(self, bones: list[BoneSpec], canvas_size: tuple[int, int] = (162, 162)):
        self.bones = {b.name: b for b in bones}
        self.order = [b.name for b in bones]
        self.draw_list = sorted([b for b in bones if b.part_rgba is not None], key=lambda b: b.draw_order)
        self.canvas_size = canvas_size

    def evaluate(
        self, pose: PoseTrack
    ) -> tuple[dict[str, tuple[float, float, float, float, float]], dict[str, tuple[float, float]]]:
        world: dict[str, tuple[float, float, float, float, float]] = {}
        sockets: dict[str, tuple[float, float]] = {}

        for name in self.order:
            b = self.bones[name]
            ldx = pose.dx.get(name, 0.0)
            ldy = pose.dy.get(name, 0.0)
            lrot = pose.rot.get(name, 0.0)
            lsx = pose.sx.get(name, 1.0)
            lsy = pose.sy.get(name, 1.0)

            if b.parent is None:
                wx, wy = b.rest_pivot[0] + ldx, b.rest_pivot[1] + ldy
                wrot, wsx, wsy = lrot, lsx, lsy
            else:
                pb = self.bones[b.parent]
                pwx, pwy, pwrot, pwsx, pwsy = world[b.parent]
                rel_x = (b.rest_pivot[0] - pb.rest_pivot[0]) * pwsx + ldx
                rel_y = (b.rest_pivot[1] - pb.rest_pivot[1]) * pwsy + ldy
                rad = math.radians(pwrot)
                wx = pwx + rel_x * math.cos(rad) - rel_y * math.sin(rad)
                wy = pwy + rel_x * math.sin(rad) + rel_y * math.cos(rad)
                wrot = pwrot + lrot
                wsx, wsy = pwsx * lsx, pwsy * lsy

            world[name] = (wx, wy, wrot, wsx, wsy)

            rad_w = math.radians(wrot)
            for sname, srest in b.sockets.items():
                srx = (srest[0] - b.rest_pivot[0]) * wsx
                sry = (srest[1] - b.rest_pivot[1]) * wsy
                swx = wx + srx * math.cos(rad_w) - sry * math.sin(rad_w)
                swy = wy + srx * math.sin(rad_w) + sry * math.cos(rad_w)
                sockets[sname] = (swx, swy)

        return world, sockets

    def render(
        self,
        pose: PoseTrack,
        foot_lock_y: int | None = None,
        solid_silhouette_rgba: tuple[int, int, int, int] | None = None,
    ) -> tuple[np.ndarray, dict[str, tuple[float, float]]]:
        world, sockets = self.evaluate(pose)
        cw, ch = self.canvas_size
        canvas = np.zeros((ch, cw, 4), dtype=np.uint8)
        for b in self.draw_list:
            wx, wy, wrot, wsx, wsy = world[b.name]
            layer = rotate_part_rotsprite(
                b.part_rgba,
                b.rest_pivot,
                wrot,
                (wx, wy),
                canvas_size=self.canvas_size,
                scale_x=wsx,
                scale_y=wsy,
            )
            alpha_over_hard(canvas, layer)

        canvas = repair_pinholes_1x(clean_orphans_1x(canvas))

        if foot_lock_y is not None:
            ys = np.where(canvas[:, :, 3] > 127)[0]
            if len(ys) > 0:
                shift = foot_lock_y - int(ys.max())
                if shift != 0:
                    shifted = np.zeros_like(canvas)
                    if shift > 0:
                        shifted[shift:, :] = canvas[:-shift, :]
                    else:
                        shifted[:shift, :] = canvas[-shift:, :]
                    canvas = shifted
                    sockets = {k: (v[0], v[1] + shift) for k, v in sockets.items()}

        if solid_silhouette_rgba is not None:
            occ = canvas[:, :, 3] > 127
            canvas[occ] = solid_silhouette_rgba

        return canvas, sockets


# ---------------------------------------------------------------------------
# 4. #1-#26 House-Style VFX Primitives (Blademaster Crescent + Berserker Wisp)
# ---------------------------------------------------------------------------

def put_px(arr: np.ndarray, x: int, y: int, rgba: tuple[int, int, int, int]) -> None:
    if 0 <= x < arr.shape[1] and 0 <= y < arr.shape[0]:
        arr[y, x] = rgba


def draw_line_1x(arr: np.ndarray, x0: int, y0: int, x1: int, y1: int, rgba: tuple[int, int, int, int]) -> None:
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx - dy
    x, y = x0, y0
    while True:
        put_px(arr, x, y, rgba)
        if x == x1 and y == y1:
            break
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x += sx
        if e2 < dx:
            err += dx
            y += sy


def draw_house_crescent(
    vfx: np.ndarray,
    center: tuple[float, float],
    outer_rx: float,
    outer_ry: float,
    angle_start_deg: float,
    angle_end_deg: float,
    thickness_ratio: float = 0.38,
    inner_offset: tuple[float, float] = (-5.0, 2.0),
    main_color: tuple[int, int, int, int] = HOUSE_IVORY,
    edge_tint: tuple[int, int, int, int] | None = None,
    taper_power: float = 0.65,
    thin_sliver: bool = False,
) -> None:
    """Signature #02 Blademaster / #05 Warlord razor-clean solid bone-ivory parabolic crescent."""
    cx, cy = center
    a0 = math.radians(angle_start_deg)
    a1 = math.radians(angle_end_deg)
    samples = 72
    outer_pts, inner_pts = [], []

    for i in range(samples + 1):
        u = i / samples
        ang = a0 + (a1 - a0) * u
        ca, sa = math.cos(ang), math.sin(ang)
        outer_pts.append((cx + outer_rx * ca, cy + outer_ry * sa))

        if thin_sliver:
            env = (math.sin(u * math.pi) ** 0.75) * (0.25 + 0.75 * u)
            thick = max(0.0, thickness_ratio * env)
        else:
            env = (u ** taper_power) * (math.sin(min(1.0, u * 0.92 + 0.04) * math.pi) ** 0.55)
            thick = thickness_ratio * env

        ix = cx + inner_offset[0] * (1.0 - 0.35 * u) + outer_rx * (1.0 - thick) * ca
        iy = cy + inner_offset[1] * (1.0 - 0.35 * u) + outer_ry * (1.0 - thick) * sa
        inner_pts.append((ix, iy))

    poly = outer_pts + list(reversed(inner_pts))
    mask_im = Image.new("L", (vfx.shape[1], vfx.shape[0]), 0)
    ImageDraw.Draw(mask_im).polygon([(round(x), round(y)) for x, y in poly], fill=255)
    mask = np.array(mask_im) > 127

    vfx[mask] = main_color
    if edge_tint is not None:
        inner_mask_im = Image.new("L", (vfx.shape[1], vfx.shape[0]), 0)
        dr_in = ImageDraw.Draw(inner_mask_im)
        for i in range(len(inner_pts) - 1):
            dr_in.line(
                [(round(inner_pts[i][0]), round(inner_pts[i][1])),
                 (round(inner_pts[i + 1][0]), round(inner_pts[i + 1][1]))],
                fill=255,
                width=2,
            )
        in_band = mask & (np.array(inner_mask_im) > 127)
        vfx[in_band] = edge_tint


def draw_berserker_wisp(
    vfx: np.ndarray,
    pts: list[tuple[float, float]],
    color: tuple[int, int, int, int],
) -> None:
    """Thin 1px elemental crackle/wind/smoke wisp inspired by #01 Berserker & #12 Necromancer."""
    for i in range(len(pts) - 1):
        draw_line_1x(
            vfx,
            int(round(pts[i][0])), int(round(pts[i][1])),
            int(round(pts[i + 1][0])), int(round(pts[i + 1][1])),
            color,
        )


def draw_dharma_ring(
    vfx: np.ndarray,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    color: tuple[int, int, int, int],
    accent: tuple[int, int, int, int] | None = None,
    thickness: int = 2,
) -> None:
    """Crisp 1x elliptical barrier/shield/cast aura ring (strict binary alpha)."""
    steps = max(48, int(max(rx, ry) * 6))
    for i in range(steps):
        a = 2.0 * math.pi * i / steps
        ca, sa = math.cos(a), math.sin(a)
        for t in range(thickness):
            px_i = int(round(cx + (rx - t) * ca))
            py_i = int(round(cy + (ry - t) * sa))
            put_px(vfx, px_i, py_i, accent if (accent is not None and t == 1) else color)


def draw_faction_signature_vfx(
    vfx: np.ndarray,
    faction: str,
    origin: tuple[float, float],
    phase: int = 0,
    scale: float = 1.0,
) -> None:
    """Overlay #01-#26 authentic faction-signature pixel VFX for Attack2 / Special frames.

    Strictly 1x binary alpha and clamped to #1-#26 low-saturation dark-fantasy palette:
      - Undead / Void / Warlock : #12 Necromancer curling dusky plum-violet smoke tendrils
      - Clockwork / Electro     : #01 Berserker jagged 1px pale celadon lightning & steam wisps
      - Inferno / Pyromancer    : muted terracotta/ochre rising ember wisps
      - Alchemist / Swamp       : muted bog-sage toxic mist rings & floating droplets
      - Abyssal                 : muted seafoam crest curls & spray pixels
      - Martial / Default       : crisp bone-ivory + muted gold chi/wind streaks
    """
    ox, oy = origin
    f = faction.lower()
    s = max(0.6, float(scale))

    if f in ("undead", "void", "warlock"):
        # #12 Necromancer curling dusky violet-plum smoke wisps
        c_dark = (58, 42, 74, 255)
        c_mid = (112, 82, 132, 255)
        c_hi = (186, 162, 198, 255)
        drift = phase * 3.0 * s
        for k, sign in enumerate((-1.0, 1.0)):
            pts = [
                (ox + (4 + drift) * s, oy + sign * 4 * s),
                (ox + (11 + drift) * s, oy + sign * 11 * s),
                (ox + (18 + drift) * s, oy + sign * 8 * s),
                (ox + (24 + drift) * s, oy + sign * 14 * s),
            ]
            draw_berserker_wisp(vfx, pts, c_dark if phase > 0 else c_mid)
            if phase == 0:
                draw_berserker_wisp(vfx, [(x, y - 1) for x, y in pts[:3]], c_hi)
            # Curling smoke blob (2x2 pixel puff)
            bx, by = int(round(pts[-1][0])), int(round(pts[-1][1]))
            for dy in (0, 1):
                for dx in (0, 1):
                    put_px(vfx, bx + dx, by + dy, c_mid if (dx + dy) == 0 else c_dark)
    elif f in ("clockwork", "electromancer"):
        # #01 Berserker jagged 1px celadon-ivory lightning crackle + steam puffs
        c_bolt = (164, 214, 198, 255)
        c_steam = (176, 174, 166, 255)
        drift = phase * 4.0 * s
        draw_berserker_wisp(vfx, [
            (ox + (2 + drift) * s, oy - 12 * s),
            (ox + (9 + drift) * s, oy - 7 * s),
            (ox + (6 + drift) * s, oy - 2 * s),
            (ox + (15 + drift) * s, oy + 4 * s),
        ], HOUSE_IVORY if phase == 0 else c_bolt)
        draw_berserker_wisp(vfx, [
            (ox + (8 + drift) * s, oy + 10 * s),
            (ox + (15 + drift) * s, oy + 6 * s),
            (ox + (19 + drift) * s, oy + 12 * s),
        ], c_bolt)
        if phase == 1:
            put_px(vfx, int(round(ox + 20 * s)), int(round(oy - 10 * s)), c_steam)
            put_px(vfx, int(round(ox + 21 * s)), int(round(oy - 11 * s)), HOUSE_IVORY)
    elif f in ("inferno", "pyromancer"):
        # Muted terracotta/ochre rising ember plumes
        c_deep = (158, 72, 46, 255)
        c_mid = (212, 138, 76, 255)
        drift = phase * 3.5 * s
        for off_y, off_x in [(-12, 8), (-4, 16), (6, 12), (14, 6)]:
            ex = ox + (off_x + drift) * s
            ey = oy + (off_y - phase * 4.0) * s
            draw_berserker_wisp(vfx, [(ex, ey), (ex + 3 * s, ey - 4 * s), (ex + 1 * s, ey - 7 * s)], c_mid if phase == 0 else c_deep)
            if phase == 0:
                put_px(vfx, int(round(ex)), int(round(ey)), HOUSE_IVORY)
    elif f in ("alchemist", "swamp", "poisoner"):
        # Muted bog-sage rising toxin droplets & hollow mist rings
        c_dark = (78, 114, 78, 255)
        c_mid = (146, 194, 138, 255)
        drift = phase * 4.0 * s
        for rx, ry, r_rad in [(12, -8, 3), (20, 2, 2), (14, 10, 2)]:
            cx_b = int(round(ox + (rx + drift) * s))
            cy_b = int(round(oy + (ry - phase * 3.0) * s))
            if r_rad >= 3 and phase == 0:
                draw_dharma_ring(vfx, cx_b, cy_b, 3.0, 3.0, c_mid, thickness=1)
                put_px(vfx, cx_b - 1, cy_b - 1, HOUSE_IVORY)
            else:
                put_px(vfx, cx_b, cy_b, c_mid if phase == 0 else c_dark)
                put_px(vfx, cx_b + 1, cy_b, c_dark)
    elif f == "abyssal":
        # Muted seafoam wave curls & droplet spray
        c_deep = (72, 120, 136, 255)
        c_foam = (156, 206, 214, 255)
        drift = phase * 4.0 * s
        draw_berserker_wisp(vfx, [
            (ox + (6 + drift) * s, oy - 10 * s),
            (ox + (15 + drift) * s, oy - 13 * s),
            (ox + (22 + drift) * s, oy - 8 * s),
            (ox + (19 + drift) * s, oy - 4 * s),
        ], c_foam if phase == 0 else c_deep)
        draw_berserker_wisp(vfx, [
            (ox + (8 + drift) * s, oy + 10 * s),
            (ox + (18 + drift) * s, oy + 12 * s),
            (ox + (23 + drift) * s, oy + 7 * s),
        ], c_deep)
        put_px(vfx, int(round(ox + (25 + drift) * s)), int(round(oy - 6 * s)), HOUSE_IVORY)
    else:
        # Crisp #01 Berserker martial/steel kinetic streaks
        c_tint = (212, 186, 126, 255)
        drift = phase * 4.0 * s
        draw_berserker_wisp(vfx, [(ox + (6 + drift) * s, oy - 11 * s), (ox + (18 + drift) * s, oy - 13 * s)], HOUSE_IVORY if phase == 0 else c_tint)
        draw_berserker_wisp(vfx, [(ox + (10 + drift) * s, oy + 10 * s), (ox + (21 + drift) * s, oy + 8 * s)], c_tint)


def _count_significant_components(arr: np.ndarray, min_pixels: int = 4) -> int:
    """Count 8-connected opaque islands with >= min_pixels (detects limb detachment / torn parts)."""
    occ = arr[:, :, 3] > 127
    h, w = occ.shape
    visited = np.zeros((h, w), dtype=bool)
    count = 0
    ys, xs = np.where(occ)
    for sy, sx in zip(ys, xs):
        if visited[sy, sx]:
            continue
        stack = [(int(sy), int(sx))]
        visited[sy, sx] = True
        sz = 0
        while stack:
            cy, cx = stack.pop()
            sz += 1
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    if occ[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        stack.append((ny, nx))
        if sz >= min_pixels:
            count += 1
    return count


def check_limb_cohesion(
    base_arr: np.ndarray,
    body_frames: list[np.ndarray],
    max_extra_components: int = 2,
    min_pixels: int = 5,
) -> tuple[bool, int, int]:
    """Anti-detachment gate: verify skeletal poses never fragment the body into detached floating limbs.

    Returns (passed, base_components, max_observed_components).
    """
    base_c = _count_significant_components(base_arr, min_pixels=min_pixels)
    max_c = base_c
    for fr in body_frames:
        c = _count_significant_components(fr, min_pixels=min_pixels)
        if c > max_c:
            max_c = c
    return (max_c <= base_c + max_extra_components), base_c, max_c


# ---------------------------------------------------------------------------
# 5. General-Purpose Humanoid / Floating / Monster Auto-Segmenter
# ---------------------------------------------------------------------------

def auto_segment_humanoid(
    base_rgba: np.ndarray,
    floating: bool = False,
    cloth_side: str = "center",  # "center", "left", "none"
    harmonize: bool = True,
    n_colors: int = 14,
) -> tuple[SkeletonRig, np.ndarray, np.ndarray]:
    """Automatically segment any 1x standing or floating humanoid sprite into a 7-part SkeletonRig.

    Uses bounding-box proportional anatomy bands + joint cap padding so any single-image AI Base
    sprite (Alchemist, Monk, Samurai, Knight, Undead, Clockwork, etc.) immediately gets clean
    hierarchical skeletal animation with zero occlusion cracks.
    """
    if harmonize:
        base, pal = harmonize_to_house_style(base_rgba, n_colors=n_colors)
    else:
        base = base_rgba.copy()
        occ0 = base[:, :, 3] > 127
        pal = np.unique(base[occ0, :3].reshape(-1, 3), axis=0) if np.any(occ0) else np.zeros((0, 3), dtype=np.uint8)

    h, w = base.shape[:2]
    occ = base[:, :, 3] > 127
    ys, xs = np.where(occ)
    if len(xs) == 0:
        raise ValueError("Cannot rig an empty sprite.")

    y_top, y_bot = int(ys.min()), int(ys.max())
    x_min, x_max = int(xs.min()), int(xs.max())
    bh = max(12, y_bot - y_top + 1)

    # Find torso horizontal center from chest band (25%..50% down from top)
    chest_y0 = y_top + int(bh * 0.24)
    chest_y1 = y_top + int(bh * 0.52)
    chest_xs = np.where(occ[chest_y0:chest_y1, :])[1]
    cx = float(np.median(chest_xs)) if len(chest_xs) else (x_min + x_max) * 0.5
    torso_half_w = max(4.5, min(9.0, (x_max - x_min) * 0.20))

    neck_y = y_top + int(round(bh * 0.21))
    hip_y = y_top + int(round(bh * 0.54))
    sh_y = y_top + int(round(bh * 0.28))

    yy, xx = np.mgrid[0:h, 0:w]

    # For floating lotus/robe characters (e.g., ZenMaster, Banshee, Lich, VoidMage):
    # Keep head + upper torso + left/right arms + flowing lower robe skirt so robes billow organically!
    if floating:
        m_head = occ & (yy <= neck_y) & (xx >= cx - torso_half_w - 2) & (xx <= cx + torso_half_w + 2)
        m_arm_front = occ & (xx > cx + torso_half_w * 0.85) & (yy >= neck_y - 2) & (yy <= hip_y + 4)
        m_arm_back = occ & (xx < cx - torso_half_w * 0.85) & (yy >= neck_y - 2) & (yy <= hip_y + 4)
        m_robe = occ & (yy > hip_y)
        m_torso = occ & ~(m_head | m_arm_front | m_arm_back | m_robe)

        def cut(m: np.ndarray) -> np.ndarray:
            p = np.zeros_like(base)
            p[m] = base[m]
            return p

        p_head, p_torso = cut(m_head), cut(m_torso)
        p_af, p_ab, p_robe = cut(m_arm_front), cut(m_arm_back), cut(m_robe)

        c_neck = sample_median_color(base, int(cx), neck_y)
        c_sh_l = sample_median_color(base, int(cx - torso_half_w), sh_y)
        c_sh_r = sample_median_color(base, int(cx + torso_half_w), sh_y)
        c_hip = sample_median_color(base, int(cx), hip_y)

        patch_joint_cap(p_head, cx, neck_y + 1, 2.2, c_neck)
        patch_joint_cap(p_ab, cx - torso_half_w * 0.85, sh_y, 3.0, c_sh_l)
        patch_joint_cap(p_af, cx + torso_half_w * 0.85, sh_y, 3.0, c_sh_r)
        patch_joint_cap(p_robe, cx, hip_y, 3.5, c_hip)

        front_xs = np.where(m_arm_front)[1]
        front_ys = np.where(m_arm_front)[0]
        fx = float(front_xs.max()) if len(front_xs) else cx + 12.0
        fy = float(np.median(front_ys)) if len(front_ys) else float(sh_y)

        bones = [
            BoneSpec("root", None, (cx, float(y_bot)), 0),
            BoneSpec("pelvis", "root", (cx, float(hip_y)), 0),
            BoneSpec("cloth", "pelvis", (cx, float(hip_y)), 12, p_robe, sockets={"cloth_tip": (cx, float(y_bot))}),
            BoneSpec("torso", "pelvis", (cx, float(hip_y - 1)), 20, p_torso, sockets={"chest": (cx, float((neck_y + hip_y) * 0.5))}),
            BoneSpec("head", "torso", (cx, float(neck_y)), 24, p_head, sockets={"crown": (cx, float(y_top))}),
            BoneSpec("arm_front", "torso", (cx + torso_half_w * 0.85, float(sh_y)), 18, p_af, sockets={"hand_front": (fx, fy)}),
            BoneSpec("arm_back", "torso", (cx - torso_half_w * 0.85, float(sh_y)), 28, p_ab, sockets={"hand_back": (float(x_min + 2), float(sh_y))}),
        ]
        return SkeletonRig(bones, canvas_size=(w, h)), base, pal

    # Grounded bipedal humanoid segmentation
    m_head = occ & (yy <= neck_y) & (xx >= cx - torso_half_w - 2) & (xx <= cx + torso_half_w + 3)
    m_arm_front = occ & (xx > cx + torso_half_w * 0.90) & (yy >= y_top + 2) & (yy <= hip_y + 3)
    m_arm_back = occ & (xx < cx - torso_half_w * 0.85) & (yy >= y_top + 2) & (yy <= hip_y + 3)

    if cloth_side == "center":
        m_cloth = occ & (yy >= hip_y) & (yy <= y_bot - 4) & (xx >= cx - 3.5) & (xx <= cx + 3.5)
    elif cloth_side == "left":
        m_cloth = occ & (yy >= hip_y) & (yy <= y_bot - 5) & (xx < cx - 5.0)
    else:
        m_cloth = np.zeros_like(occ)

    m_leg_back = occ & (yy >= hip_y) & (xx <= cx) & (~m_cloth)
    m_leg_front = occ & (yy >= hip_y) & (xx > cx) & (~m_cloth)
    m_torso = occ & ~(m_head | m_arm_front | m_arm_back | m_cloth | m_leg_back | m_leg_front)

    def cut(m: np.ndarray) -> np.ndarray:
        p = np.zeros_like(base)
        p[m] = base[m]
        return p

    p_head, p_torso = cut(m_head), cut(m_torso)
    p_af, p_ab = cut(m_arm_front), cut(m_arm_back)
    p_lb, p_lf = cut(m_leg_back), cut(m_leg_front)
    p_cloth = cut(m_cloth) if np.any(m_cloth) else None

    c_neck = sample_median_color(base, int(cx), neck_y)
    c_sh_l = sample_median_color(base, int(cx - torso_half_w), sh_y)
    c_sh_r = sample_median_color(base, int(cx + torso_half_w), sh_y)
    c_hip_l = sample_median_color(base, int(cx - 4), hip_y + 2)
    c_hip_r = sample_median_color(base, int(cx + 4), hip_y + 2)

    patch_joint_cap(p_head, cx, neck_y + 1, 2.4, c_neck)
    patch_joint_cap(p_ab, cx - torso_half_w * 0.78, sh_y, 3.6, c_sh_l)
    patch_joint_cap(p_af, cx + torso_half_w * 0.80, sh_y, 3.6, c_sh_r)
    patch_joint_cap(p_lb, cx - 4.0, hip_y + 1, 4.0, c_hip_l)
    patch_joint_cap(p_lf, cx + 4.0, hip_y + 1, 4.0, c_hip_r)
    if p_cloth is not None:
        patch_joint_cap(p_cloth, cx - (4.0 if cloth_side == "left" else 0.0), hip_y, 2.5, sample_median_color(base, int(cx), hip_y))

    af_xs, af_ys = np.where(m_arm_front)[1], np.where(m_arm_front)[0]
    ab_xs, ab_ys = np.where(m_arm_back)[1], np.where(m_arm_back)[0]
    fx = float(af_xs.max()) if len(af_xs) else cx + 12.0
    fy = float(np.median(af_ys)) if len(af_ys) else float(sh_y)
    bx = float(ab_xs.min()) if len(ab_xs) else cx - 10.0
    by = float(np.median(ab_ys)) if len(ab_ys) else float(sh_y)

    bones = [
        BoneSpec("root", None, (cx, float(y_bot)), 0),
        BoneSpec("pelvis", "root", (cx, float(hip_y)), 0),
        BoneSpec("leg_back", "pelvis", (cx - 4.0, float(hip_y + 1)), 10, p_lb, sockets={"foot_back": (float(x_min + 3), float(y_bot))}),
        BoneSpec("leg_front", "pelvis", (cx + 4.0, float(hip_y + 1)), 12, p_lf, sockets={"foot_front": (float(x_max - 3), float(y_bot))}),
    ]
    if p_cloth is not None:
        cloth_px = cx - 4.0 if cloth_side == "left" else cx
        bones.append(BoneSpec("cloth", "pelvis", (cloth_px, float(hip_y)), 16, p_cloth))
    bones.extend([
        BoneSpec("torso", "pelvis", (cx, float(hip_y - 1)), 20, p_torso, sockets={"chest": (cx, float((neck_y + hip_y) * 0.5))}),
        BoneSpec("head", "torso", (cx, float(neck_y)), 24, p_head, sockets={"crown": (cx, float(y_top))}),
        BoneSpec("arm_front", "torso", (cx + torso_half_w * 0.80, float(sh_y)), 18, p_af, sockets={"hand_front": (fx, fy)}),
        BoneSpec("arm_back", "torso", (cx - torso_half_w * 0.78, float(sh_y)), 28, p_ab, sockets={"hand_back": (bx, by)}),
    ])
    return SkeletonRig(bones, canvas_size=(w, h)), base, pal


def auto_segment_quadruped(
    base_rgba: np.ndarray,
    harmonize: bool = True,
    n_colors: int = 14,
) -> tuple[SkeletonRig, np.ndarray, np.ndarray]:
    """Segment horizontal beasts/quadrupeds (Hellhound, Basilisk, GearProwler, CrabBrute, etc.).

    Uses the SAME canonical bone names (pelvis, torso, head, arm_front, arm_back, leg_front, leg_back, cloth)
    mapped onto beast anatomy:
      - head      = front head/snout/jaws (right 30% of X, upper 68% of Y)
      - cloth     = rear tail/spines (left 24% of X, upper 72% of Y)
      - leg_front = front paws/claws (right half of lower 34% of Y)
      - leg_back  = rear legs (left half of lower 34% of Y)
      - torso     = central ribcage/back/shell
    """
    if harmonize:
        base, pal = harmonize_to_house_style(base_rgba, n_colors=n_colors)
    else:
        base = base_rgba.copy()
        occ0 = base[:, :, 3] > 127
        pal = np.unique(base[occ0, :3].reshape(-1, 3), axis=0) if np.any(occ0) else np.zeros((0, 3), dtype=np.uint8)

    h, w = base.shape[:2]
    occ = base[:, :, 3] > 127
    ys, xs = np.where(occ)
    if len(xs) == 0:
        raise ValueError("Cannot rig an empty quadruped sprite.")

    y_top, y_bot = int(ys.min()), int(ys.max())
    x_min, x_max = int(xs.min()), int(xs.max())
    bw = max(12, x_max - x_min + 1)
    bh = max(10, y_bot - y_top + 1)
    cx = (x_min + x_max) * 0.5
    cy = y_top + bh * 0.52

    leg_y = y_top + int(round(bh * 0.66))
    head_x = x_min + int(round(bw * 0.68))
    tail_x = x_min + int(round(bw * 0.24))

    yy, xx = np.mgrid[0:h, 0:w]
    m_leg_back = occ & (yy >= leg_y) & (xx <= cx)
    m_leg_front = occ & (yy >= leg_y) & (xx > cx)
    m_head = occ & (xx >= head_x) & (yy < leg_y + 2)
    m_tail = occ & (xx <= tail_x) & (yy < leg_y + 2)
    m_torso = occ & ~(m_leg_back | m_leg_front | m_head | m_tail)

    def cut(m: np.ndarray) -> np.ndarray:
        p = np.zeros_like(base)
        p[m] = base[m]
        return p

    p_head, p_tail = cut(m_head), cut(m_tail)
    p_lb, p_lf = cut(m_leg_back), cut(m_leg_front)
    p_torso = cut(m_torso)

    c_body = sample_median_color(base, int(cx), int(cy), 3)
    patch_joint_cap(p_head, head_x, cy - 1, 3.2, sample_median_color(base, head_x, int(cy), 2))
    patch_joint_cap(p_tail, tail_x, cy, 2.8, sample_median_color(base, tail_x, int(cy), 2))
    patch_joint_cap(p_lb, x_min + bw * 0.32, leg_y, 3.6, c_body)
    patch_joint_cap(p_lf, x_min + bw * 0.72, leg_y, 3.6, c_body)

    bones = [
        BoneSpec("root", None, (cx, float(y_bot)), 0),
        BoneSpec("pelvis", "root", (cx, float(cy)), 0),
        BoneSpec("cloth", "pelvis", (float(tail_x), float(cy)), 8, p_tail),
        BoneSpec("leg_back", "pelvis", (x_min + bw * 0.32, float(leg_y)), 10, p_lb),
        BoneSpec("leg_front", "pelvis", (x_min + bw * 0.72, float(leg_y)), 12, p_lf),
        BoneSpec("torso", "pelvis", (cx, float(cy)), 20, p_torso, sockets={"chest": (cx, float(cy))}),
        BoneSpec("head", "torso", (float(head_x), float(cy - 1)), 24, p_head, sockets={"hand_front": (float(x_max), float(cy - 1))}),
    ]
    return SkeletonRig(bones, canvas_size=(w, h)), base, pal


def auto_segment_amorphous(
    base_rgba: np.ndarray,
    floating: bool = False,
    harmonize: bool = True,
    n_colors: int = 14,
) -> tuple[SkeletonRig, np.ndarray, np.ndarray]:
    """Segment tentacles, multi-head serpents, larvae, or mechanical drones into 3 chained spline segments."""
    if harmonize:
        base, pal = harmonize_to_house_style(base_rgba, n_colors=n_colors)
    else:
        base = base_rgba.copy()
        occ0 = base[:, :, 3] > 127
        pal = np.unique(base[occ0, :3].reshape(-1, 3), axis=0) if np.any(occ0) else np.zeros((0, 3), dtype=np.uint8)

    h, w = base.shape[:2]
    occ = base[:, :, 3] > 127
    ys, xs = np.where(occ)
    if len(xs) == 0:
        raise ValueError("Cannot rig an empty amorphous sprite.")

    y_top, y_bot = int(ys.min()), int(ys.max())
    x_min, x_max = int(xs.min()), int(xs.max())
    bh = max(12, y_bot - y_top + 1)
    cx = float(np.median(xs))
    y_mid1 = y_top + int(round(bh * 0.36))
    y_mid2 = y_top + int(round(bh * 0.68))

    yy, _ = np.mgrid[0:h, 0:w]
    m_top = occ & (yy <= y_mid1)
    m_mid = occ & (yy > y_mid1) & (yy <= y_mid2)
    m_bot = occ & (yy > y_mid2)

    def cut(m: np.ndarray) -> np.ndarray:
        p = np.zeros_like(base)
        p[m] = base[m]
        return p

    p_top, p_mid, p_bot = cut(m_top), cut(m_mid), cut(m_bot)
    patch_joint_cap(p_top, cx, y_mid1, 3.2, sample_median_color(base, int(cx), y_mid1, 2))
    patch_joint_cap(p_mid, cx, y_mid2, 3.4, sample_median_color(base, int(cx), y_mid2, 2))

    bones = [
        BoneSpec("root", None, (cx, float(y_bot)), 0),
        BoneSpec("pelvis", "root", (cx, float(y_mid2)), 10, p_bot),
        BoneSpec("torso", "pelvis", (cx, float(y_mid2)), 18, p_mid, sockets={"chest": (cx, float((y_mid1 + y_mid2) * 0.5))}),
        BoneSpec("head", "torso", (cx, float(y_mid1)), 24, p_top, sockets={"hand_front": (float(x_max), float((y_top + y_mid1) * 0.5))}),
    ]
    return SkeletonRig(bones, canvas_size=(w, h)), base, pal


# ---------------------------------------------------------------------------
# 6. Reusable #1-#26 House-Style Animation Bakers
# ---------------------------------------------------------------------------

def bake_idle_house(
    rig: SkeletonRig,
    floating: bool = False,
    foot_lock_y: int = 101,
    n_frames: int = 8,
    sway_amp: float = 1.0,
) -> tuple[list[Image.Image], list[float], float]:
    """Grounded 0.0px foot-lock (or serene floating hover) Idle matching #1-#26 8 FPS discipline."""
    frames = []
    for i in range(n_frames):
        ph = 2.0 * math.pi * i / n_frames
        b = math.sin(ph)
        g = math.sin(ph - 0.5)
        cl = math.sin(ph - 1.0)
        if floating:
            # Serene 2px peak-to-peak floating hover (smooth dwell at apex/trough keeps churn ~16-20%)
            hover_seq = (0, 0, -1, -1, -1, -1, 0, 0)
            hover_dy = hover_seq[i % len(hover_seq)]
            pose = PoseTrack(
                dy={"pelvis": hover_dy},
                rot={
                    "torso": 0.4 * b * sway_amp,
                    "head": -0.4 * b * sway_amp,
                    "arm_front": -1.0 * g * sway_amp,
                    "arm_back": 1.0 * g * sway_amp,
                    "cloth": 1.8 * cl * sway_amp,
                },
            )
            arr, _ = rig.render(pose, foot_lock_y=None)
        else:
            # Smooth grounded dwell curve keeps idle churn silky (~14-19%) while retaining lively breath & cloth sway
            torso_dy_seq = (0, 0, 1, 1, 1, 0, 0, 0)
            arm_dy_seq = (0, 0, 0, 1, 1, 1, 0, 0)
            pose = PoseTrack(
                dy={"torso": torso_dy_seq[i % 8], "head": 0, "arm_front": arm_dy_seq[i % 8]},
                rot={
                    "torso": 0.65 * b * sway_amp,
                    "head": -0.7 * b * sway_amp,
                    "arm_front": -1.8 * g * sway_amp,
                    "arm_back": 1.5 * g * sway_amp,
                    "cloth": 3.4 * cl * sway_amp,
                },
            )
            arr, _ = rig.render(pose, foot_lock_y=foot_lock_y)
        frames.append(Image.fromarray(arr, "RGBA"))
    return frames, [1.0] * n_frames, 8.0


def bake_run_house(
    rig: SkeletonRig,
    floating: bool = False,
    foot_y: int = 101,
    n_frames: int = 6,
) -> tuple[list[Image.Image], list[float], float]:
    frames = []
    for i in range(n_frames):
        ph = 2.0 * math.pi * i / n_frames
        s, c = math.sin(ph), math.cos(ph)
        if floating:
            pose = PoseTrack(
                dy={"pelvis": round(-1.8 * s)},
                rot={"torso": 10.0 + 2.0 * c, "head": -7.0, "arm_front": -6.0 + 4.0 * s, "arm_back": 12.0 - 4.0 * s, "cloth": 14.0 + 5.0 * c},
            )
            arr, _ = rig.render(pose)
        else:
            pose = PoseTrack(
                dy={"pelvis": -abs(s) * 2.0, "torso": 0.4},
                rot={
                    "torso": 12.0 + 2.5 * c, "head": -9.0,
                    "leg_front": -22.0 * s, "leg_back": 22.0 * s,
                    "arm_front": 20.0 * s - 6.0, "arm_back": -20.0 * s + 8.0,
                    "cloth": 20.0 + 8.0 * c,
                },
            )
            arr, _ = rig.render(pose)
            if i in (0, 3):
                vfx = np.zeros_like(arr)
                put_px(vfx, 73, foot_y - 1, HOUSE_DUST)
                put_px(vfx, 71, foot_y - 2, HOUSE_DUST)
                alpha_over_hard(arr, vfx)
        frames.append(Image.fromarray(arr, "RGBA"))
    return frames, [1.0] * n_frames, 10.0


def bake_hit_house(rig: SkeletonRig) -> tuple[list[Image.Image], list[float], float]:
    """Authentic #02 Blademaster 4-frame hit: F0 solid warm-ivory silhouette + knockback -> recover."""
    hit_kf = [
        (0.0, {"rot": {"torso": -15, "head": -18, "arm_front": -20, "arm_back": 18, "cloth": -18}, "dx": {"pelvis": -5}, "dy": {"pelvis": -1}}),
        (1.0, {"rot": {"torso": -21, "head": -24, "arm_front": -28, "arm_back": 26, "cloth": -24}, "dx": {"pelvis": -7}, "dy": {"pelvis": 0}}),
        (2.0, {"rot": {"torso": -9, "head": -10, "arm_front": -10, "arm_back": 8, "cloth": -9}, "dx": {"pelvis": -3}, "dy": {"pelvis": 1}}),
        (3.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
    ]
    frames = []
    for i in range(4):
        arr, _ = rig.render(eval_keyframes(hit_kf, float(i)), solid_silhouette_rgba=(HOUSE_IVORY if i == 0 else None))
        frames.append(Image.fromarray(arr, "RGBA"))
    return frames, [1.0, 1.1, 0.9, 1.0], 10.0


def bake_death_house(rig: SkeletonRig, floating: bool = False) -> tuple[list[Image.Image], list[float], float]:
    if floating:
        death_kf = [
            (0.0, {"rot": {"torso": -12, "head": -16, "arm_front": -18, "arm_back": 18}, "dx": {"pelvis": -3}, "dy": {"pelvis": -2}}),
            (1.0, {"rot": {"pelvis": -18, "torso": -18, "head": -24, "arm_front": 20, "arm_back": 28, "cloth": -14}, "dx": {"pelvis": -6}, "dy": {"pelvis": 4}}),
            (2.0, {"rot": {"pelvis": -46, "torso": -12, "head": -18, "arm_front": 36, "arm_back": 38, "cloth": -8}, "dx": {"pelvis": -10}, "dy": {"pelvis": 10}}),
            (3.0, {"rot": {"pelvis": -76, "torso": -6, "head": -12, "arm_front": 48, "arm_back": 34}, "dx": {"pelvis": -13}, "dy": {"pelvis": 16}}),
            (4.0, {"rot": {"pelvis": -88, "torso": -4, "head": -6, "arm_front": 54, "arm_back": 28}, "dx": {"pelvis": -14}, "dy": {"pelvis": 18}}),
            (5.0, {"rot": {"pelvis": -90, "torso": -4, "head": -6, "arm_front": 56, "arm_back": 26}, "dx": {"pelvis": -14}, "dy": {"pelvis": 18}}),
        ]
    else:
        death_kf = [
            (0.0, {"rot": {"pelvis": -8, "torso": -16, "head": -20, "arm_front": -18, "arm_back": 22}, "dx": {"pelvis": -4}, "dy": {"pelvis": 0}}),
            (1.0, {"rot": {"pelvis": -18, "torso": -22, "head": -28, "arm_front": 20, "arm_back": 34, "leg_front": 22, "leg_back": -14}, "dx": {"pelvis": -8}, "dy": {"pelvis": 6}}),
            (2.0, {"rot": {"pelvis": -45, "torso": -15, "head": -22, "arm_front": 40, "arm_back": 46, "leg_front": 30, "leg_back": -12}, "dx": {"pelvis": -12}, "dy": {"pelvis": 13}}),
            (3.0, {"rot": {"pelvis": -78, "torso": -8, "head": -14, "arm_front": 52, "arm_back": 38, "leg_front": 16, "leg_back": -6}, "dx": {"pelvis": -15}, "dy": {"pelvis": 18}}),
            (4.0, {"rot": {"pelvis": -88, "torso": -4, "head": -8, "arm_front": 58, "arm_back": 32, "leg_front": 8, "leg_back": -4}, "dx": {"pelvis": -16}, "dy": {"pelvis": 19}}),
            (5.0, {"rot": {"pelvis": -90, "torso": -4, "head": -6, "arm_front": 60, "arm_back": 30, "leg_front": 6, "leg_back": -4}, "dx": {"pelvis": -16}, "dy": {"pelvis": 19}}),
        ]
    frames = [Image.fromarray(rig.render(eval_keyframes(death_kf, float(i)))[0], "RGBA") for i in range(6)]
    return frames, [0.9, 1.0, 1.0, 1.1, 1.2, 1.5], 8.0


def bake_strike_house(
    rig: SkeletonRig,
    style: str = "horizontal",  # "horizontal", "uppercut", "overhead", "claw", "palm_wave", "parry", "dash", "drink", "shield", "pounce", "throw", "bite", "lash", "cast", "slam"
    accent_rgb: tuple[int, int, int] = (212, 186, 126),
    floating: bool = False,
    arc_scale: float = 1.0,
    faction_vfx: str | None = None,
) -> tuple[list[Image.Image], list[float], float]:
    """Bake a 6-frame #1-#26 house-style combat/special action with bone-ivory crescent + waning sliver."""
    edge_col = desaturate_rgb_to_house(accent_rgb, max_sat=0.52)

    if style == "horizontal":
        kf = [
            (0.0, {"rot": {"torso": -12, "head": 6, "arm_front": -24, "arm_back": 24, "leg_front": 6, "leg_back": -8, "cloth": -10},
                   "dx": {"pelvis": -4, "arm_front": -1}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": -18, "head": 9, "arm_front": -38, "arm_back": 34, "leg_front": 10, "leg_back": -12, "cloth": -16},
                   "dx": {"pelvis": -6, "arm_front": -2}, "dy": {"pelvis": 2}}),
            (2.0, {"rot": {"torso": 20, "head": -10, "arm_front": 6, "arm_back": -34, "leg_front": -14, "leg_back": 16, "cloth": 34},
                   "dx": {"pelvis": 7, "arm_front": 2}, "dy": {"pelvis": 1}, "sx": {"arm_front": 1.24}}),
            (3.0, {"rot": {"torso": 23, "head": -12, "arm_front": 10, "arm_back": -38, "leg_front": -16, "leg_back": 18, "cloth": 38},
                   "dx": {"pelvis": 8, "arm_front": 2}, "dy": {"pelvis": 1}, "sx": {"arm_front": 1.15}}),
            (4.0, {"rot": {"torso": 9, "head": -4, "arm_front": 3, "arm_back": -12, "leg_front": -6, "leg_back": 8, "cloth": 14},
                   "dx": {"pelvis": 3, "arm_front": 1}, "dy": {"pelvis": 0}, "sx": {"arm_front": 1.04}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "leg_front": 0, "leg_back": 0, "cloth": 0},
                   "dx": {"pelvis": 0, "arm_front": 0}, "dy": {"pelvis": 0}, "sx": {"arm_front": 1.0}}),
        ]
    elif style == "uppercut":
        kf = [
            (0.0, {"rot": {"torso": 15, "head": -8, "arm_back": 28, "arm_front": 22, "leg_front": -12, "leg_back": 10, "cloth": 16},
                   "dx": {"pelvis": -2}, "dy": {"pelvis": 4}}),
            (1.0, {"rot": {"torso": 21, "head": -11, "arm_back": 42, "arm_front": 32, "leg_front": -16, "leg_back": 14, "cloth": 22},
                   "dx": {"pelvis": -1}, "dy": {"pelvis": 6}}),
            (2.0, {"rot": {"torso": -16, "head": 6, "arm_back": -88, "arm_front": -68, "leg_front": 16, "leg_back": -18, "cloth": -28},
                   "dx": {"pelvis": 6}, "dy": {"pelvis": -9}, "sx": {"arm_front": 1.12}}),
            (3.0, {"rot": {"torso": -20, "head": 8, "arm_back": -100, "arm_front": -80, "leg_front": 18, "leg_back": -22, "cloth": -32},
                   "dx": {"pelvis": 8}, "dy": {"pelvis": -10}, "sx": {"arm_front": 1.06}}),
            (4.0, {"rot": {"torso": 4, "head": -2, "arm_back": -16, "arm_front": -14, "leg_front": -6, "leg_back": 6, "cloth": 12},
                   "dx": {"pelvis": 3}, "dy": {"pelvis": 2}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_back": 0, "arm_front": 0, "leg_front": 0, "leg_back": 0, "cloth": 0},
                   "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style in ("overhead", "claw"):
        kf = [
            (0.0, {"rot": {"torso": -14, "head": 7, "arm_front": -58, "arm_back": 18, "leg_front": 8, "leg_back": -10, "cloth": -14},
                   "dx": {"pelvis": -4}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": -20, "head": 10, "arm_front": -78, "arm_back": 26, "leg_front": 12, "leg_back": -14, "cloth": -20},
                   "dx": {"pelvis": -6}, "dy": {"pelvis": 2}}),
            (2.0, {"rot": {"torso": 20, "head": -11, "arm_front": 48, "arm_back": -26, "leg_front": -14, "leg_back": 16, "cloth": 32},
                   "dx": {"pelvis": 8}, "dy": {"pelvis": 1}}),
            (3.0, {"rot": {"torso": 24, "head": -13, "arm_front": 62, "arm_back": -32, "leg_front": -16, "leg_back": 18, "cloth": 38},
                   "dx": {"pelvis": 10}, "dy": {"pelvis": 2}}),
            (4.0, {"rot": {"torso": 9, "head": -4, "arm_front": 20, "arm_back": -8, "leg_front": -6, "leg_back": 8, "cloth": 14},
                   "dx": {"pelvis": 4}, "dy": {"pelvis": 0}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "leg_front": 0, "leg_back": 0, "cloth": 0},
                   "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "palm_wave":
        kf = [
            (0.0, {"rot": {"torso": -10, "head": 4, "arm_front": -24, "arm_back": -14, "cloth": -8}, "dx": {"pelvis": -3}, "dy": {"pelvis": -2}}),
            (1.0, {"rot": {"torso": -14, "head": 6, "arm_front": -34, "arm_back": -20, "cloth": -12}, "dx": {"pelvis": -5}, "dy": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 14, "head": -6, "arm_front": 12, "arm_back": 8, "cloth": 18}, "dx": {"pelvis": 6, "arm_front": 2}, "dy": {"pelvis": -1}}),
            (3.0, {"rot": {"torso": 16, "head": -7, "arm_front": 16, "arm_back": 10, "cloth": 22}, "dx": {"pelvis": 7, "arm_front": 2}, "dy": {"pelvis": 0}}),
            (4.0, {"rot": {"torso": 6, "head": -2, "arm_front": 6, "arm_back": 4, "cloth": 8}, "dx": {"pelvis": 2}, "dy": {"pelvis": -1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "parry":
        kf = [
            (0.0, {"rot": {"torso": -6, "head": 3, "arm_front": -22, "arm_back": -24, "cloth": -6}, "dx": {"pelvis": -2}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": -10, "head": 4, "arm_front": -36, "arm_back": -32, "cloth": -10}, "dx": {"pelvis": -3}, "dy": {"pelvis": 2}}),
            (2.0, {"rot": {"torso": -4, "head": 2, "arm_front": -30, "arm_back": -28, "cloth": -8}, "dx": {"pelvis": -1}, "dy": {"pelvis": 1}}),
            (3.0, {"rot": {"torso": -4, "head": 2, "arm_front": -28, "arm_back": -24, "cloth": -6}, "dx": {"pelvis": -1}, "dy": {"pelvis": 1}}),
            (4.0, {"rot": {"torso": -2, "head": 1, "arm_front": -12, "arm_back": -10, "cloth": -3}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style in ("dash", "pounce"):
        leap_y = -11 if style == "pounce" else -3
        kf = [
            (0.0, {"rot": {"torso": 16, "head": -8, "leg_front": -12, "leg_back": 12, "arm_front": -18, "arm_back": 22, "cloth": 16}, "dx": {"pelvis": -4}, "dy": {"pelvis": 4}}),
            (1.0, {"rot": {"torso": 26, "head": -14, "leg_front": -24, "leg_back": 26, "arm_front": 20, "arm_back": -30, "cloth": 36}, "dx": {"pelvis": 8}, "dy": {"pelvis": leap_y}}),
            (2.0, {"rot": {"torso": 28, "head": -15, "leg_front": -26, "leg_back": 28, "arm_front": 26, "arm_back": -36, "cloth": 42}, "dx": {"pelvis": 14}, "dy": {"pelvis": leap_y}}),
            (3.0, {"rot": {"torso": 18, "head": -9, "leg_front": -14, "leg_back": 16, "arm_front": 12, "arm_back": -18, "cloth": 24}, "dx": {"pelvis": 10}, "dy": {"pelvis": 1}}),
            (4.0, {"rot": {"torso": 6, "head": -3, "leg_front": -4, "leg_back": 6, "arm_front": 4, "arm_back": -6, "cloth": 10}, "dx": {"pelvis": 4}, "dy": {"pelvis": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "leg_front": 0, "leg_back": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "drink":
        kf = [
            (0.0, {"rot": {"torso": -6, "head": -8, "arm_back": 16, "arm_front": 8, "cloth": -6}, "dx": {"pelvis": -1}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": -14, "head": -22, "arm_back": 36, "arm_front": 14, "cloth": -14}, "dx": {"pelvis": -2}, "dy": {"pelvis": 1}}),
            (2.0, {"rot": {"torso": -18, "head": -28, "arm_back": 44, "arm_front": 18, "cloth": -18}, "dx": {"pelvis": -3}, "dy": {"pelvis": 2}}),
            (3.0, {"rot": {"torso": -14, "head": -20, "arm_back": 34, "arm_front": 14, "cloth": -12}, "dx": {"pelvis": -2}, "dy": {"pelvis": 1}}),
            (4.0, {"rot": {"torso": 8, "head": -4, "arm_back": -10, "arm_front": -12, "cloth": 12}, "dx": {"pelvis": 2}, "dy": {"pelvis": 0}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_back": 0, "arm_front": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "shield":
        kf = [
            (0.0, {"rot": {"torso": -4, "head": 2, "arm_front": -14, "arm_back": 14}, "dy": {"pelvis": -1}}),
            (1.0, {"rot": {"torso": 0, "head": 0, "arm_front": -24, "arm_back": 24}, "dy": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 0, "head": 0, "arm_front": -26, "arm_back": 26}, "dy": {"pelvis": -4}}),
            (3.0, {"rot": {"torso": 0, "head": 0, "arm_front": -24, "arm_back": 24}, "dy": {"pelvis": -3}}),
            (4.0, {"rot": {"torso": 0, "head": 0, "arm_front": -10, "arm_back": 10}, "dy": {"pelvis": -1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "throw":
        kf = [
            (0.0, {"rot": {"torso": -14, "head": 6, "arm_front": -46, "arm_back": 18, "cloth": -12}, "dx": {"pelvis": -4}}),
            (1.0, {"rot": {"torso": -20, "head": 9, "arm_front": -68, "arm_back": 26, "cloth": -18}, "dx": {"pelvis": -6}}),
            (2.0, {"rot": {"torso": 18, "head": -9, "arm_front": 32, "arm_back": -22, "cloth": 24}, "dx": {"pelvis": 6}}),
            (3.0, {"rot": {"torso": 20, "head": -10, "arm_front": 40, "arm_back": -26, "cloth": 28}, "dx": {"pelvis": 7}}),
            (4.0, {"rot": {"torso": 8, "head": -4, "arm_front": 12, "arm_back": -8, "cloth": 10}, "dx": {"pelvis": 3}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}}),
        ]
    elif style == "bite":
        kf = [
            (0.0, {"rot": {"torso": -10, "head": -16, "leg_front": 10, "leg_back": -10, "cloth": 14}, "dx": {"pelvis": -5}, "dy": {"pelvis": 2}}),
            (1.0, {"rot": {"torso": -14, "head": -22, "leg_front": 14, "leg_back": -14, "cloth": 22}, "dx": {"pelvis": -7}, "dy": {"pelvis": 3}}),
            (2.0, {"rot": {"torso": 14, "head": 18, "leg_front": -18, "leg_back": 20, "cloth": -24}, "dx": {"pelvis": 10}, "dy": {"pelvis": -2}}),
            (3.0, {"rot": {"torso": 16, "head": 22, "leg_front": -20, "leg_back": 22, "cloth": -28}, "dx": {"pelvis": 11}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 6, "head": 8, "leg_front": -6, "leg_back": 8, "cloth": -10}, "dx": {"pelvis": 4}, "dy": {"pelvis": 0}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "leg_front": 0, "leg_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "lash":
        kf = [
            (0.0, {"rot": {"torso": -16, "head": -24}, "dx": {"pelvis": -3}}),
            (1.0, {"rot": {"torso": -24, "head": -36}, "dx": {"pelvis": -5}}),
            (2.0, {"rot": {"torso": 22, "head": 34}, "dx": {"pelvis": 8}}),
            (3.0, {"rot": {"torso": 26, "head": 40}, "dx": {"pelvis": 10}}),
            (4.0, {"rot": {"torso": 10, "head": 14}, "dx": {"pelvis": 4}}),
            (5.0, {"rot": {"torso": 0, "head": 0}, "dx": {"pelvis": 0}}),
        ]
    elif style == "cast":
        kf = [
            (0.0, {"rot": {"torso": -8, "head": -6, "arm_front": -30, "arm_back": -20, "cloth": -10}, "dy": {"pelvis": -1}}),
            (1.0, {"rot": {"torso": -12, "head": -10, "arm_front": -48, "arm_back": -30, "cloth": -14}, "dy": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 12, "head": 4, "arm_front": 14, "arm_back": 8, "cloth": 20}, "dx": {"pelvis": 4}, "dy": {"pelvis": -2}}),
            (3.0, {"rot": {"torso": 14, "head": 5, "arm_front": 18, "arm_back": 10, "cloth": 24}, "dx": {"pelvis": 5}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 5, "head": 2, "arm_front": 6, "arm_back": 4, "cloth": 8}, "dx": {"pelvis": 2}, "dy": {"pelvis": 0}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    elif style == "slam":
        kf = [
            (0.0, {"rot": {"torso": -16, "head": 6, "arm_front": -66, "arm_back": -56, "cloth": -14}, "dx": {"pelvis": -4}, "dy": {"pelvis": -2}}),
            (1.0, {"rot": {"torso": -22, "head": 10, "arm_front": -88, "arm_back": -74, "cloth": -20}, "dx": {"pelvis": -6}, "dy": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 24, "head": -12, "arm_front": 58, "arm_back": 46, "cloth": 34}, "dx": {"pelvis": 9}, "dy": {"pelvis": 3}}),
            (3.0, {"rot": {"torso": 26, "head": -14, "arm_front": 66, "arm_back": 54, "cloth": 38}, "dx": {"pelvis": 10}, "dy": {"pelvis": 3}}),
            (4.0, {"rot": {"torso": 10, "head": -5, "arm_front": 20, "arm_back": 16, "cloth": 14}, "dx": {"pelvis": 4}, "dy": {"pelvis": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}, "dx": {"pelvis": 0}, "dy": {"pelvis": 0}}),
        ]
    else:
        raise ValueError(f"Unknown strike style: {style}")

    frames = []
    for i in range(6):
        arr, socks = rig.render(eval_keyframes(kf, float(i)))
        vfx = np.zeros_like(arr)
        fx, fy = socks.get("hand_front", socks.get("chest", (94.0, 68.0)))
        cx_c, cy_c = socks.get("chest", (83.0, 68.0))

        if style == "horizontal":
            if i == 2:
                draw_house_crescent(vfx, (fx - 12, fy + 4), 32, 24, -138, 44, 0.40, (-5, 2), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(fx + 4, fy - 7), (fx + 10, fy - 11), (fx + 15, fy - 8)], HOUSE_IVORY)
            elif i == 3:
                draw_house_crescent(vfx, (fx - 10, fy + 4), 34, 25, -118, 48, 0.14, (-2, 1), HOUSE_IVORY, edge_col, thin_sliver=True)
                draw_berserker_wisp(vfx, [(fx + 10, fy - 12), (fx + 16, fy - 14)], edge_col)
        elif style == "uppercut":
            if i == 2:
                draw_house_crescent(vfx, (fx - 12, fy + 18), 28, 32, 85, -92, 0.38, (-4, 4), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(fx + 6, fy + 18), (fx + 14, fy + 8), (fx + 12, fy - 4)], edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (fx - 10, fy + 16), 30, 34, 55, -98, 0.14, (-2, 2), HOUSE_IVORY, edge_col, thin_sliver=True)
                draw_berserker_wisp(vfx, [(fx + 10, fy - 4), (fx + 15, fy - 11)], HOUSE_IVORY)
        elif style == "overhead":
            if i == 2:
                draw_house_crescent(vfx, (cx_c + 4, cy_c + 2), 40 * arc_scale, 31 * arc_scale, -150, 62, 0.40, (-7 * arc_scale, 3 * arc_scale), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(cx_c + 34 * arc_scale, cy_c - 18 * arc_scale), (cx_c + 40 * arc_scale, cy_c - 22 * arc_scale)], edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (cx_c + 6, cy_c + 2), 42 * arc_scale, 32 * arc_scale, -134, 68, 0.14, (-3 * arc_scale, 1 * arc_scale), HOUSE_IVORY, edge_col, thin_sliver=True)
        elif style == "claw":
            if i == 2:
                # Triple parallel bone-ivory claw rakes + sweeping crescent!
                draw_house_crescent(vfx, (cx_c + 6, cy_c + 2), 36, 28, -142, 54, 0.32, (-6, 2), HOUSE_IVORY, edge_col)
                for dy_c in (-6, 0, 6):
                    draw_berserker_wisp(vfx, [(fx - 4, fy - 10 + dy_c), (fx + 12, fy - 2 + dy_c), (fx + 18, fy + 8 + dy_c)], HOUSE_IVORY if dy_c == 0 else edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (cx_c + 8, cy_c + 2), 38, 29, -124, 58, 0.12, (-2, 1), HOUSE_IVORY, edge_col, thin_sliver=True)
                for dy_c in (-5, 5):
                    draw_berserker_wisp(vfx, [(fx + 8, fy - 4 + dy_c), (fx + 18, fy + 6 + dy_c)], edge_col)
        elif style == "palm_wave":
            if i == 2:
                draw_house_crescent(vfx, (fx - 8, fy + 2), 26, 28, -82, 82, 0.36, (-4, 0), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(fx + 10, fy - 14), (fx + 18, fy - 18), (fx + 22, fy - 12)], edge_col)
                draw_berserker_wisp(vfx, [(fx + 10, fy + 14), (fx + 18, fy + 18)], edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (fx - 4, fy + 2), 31, 31, -76, 76, 0.13, (-2, 0), HOUSE_IVORY, edge_col, thin_sliver=True)
        elif style == "parry":
            if i in (1, 2):
                draw_house_crescent(vfx, (fx - 4, fy + 2), 18, 22, -74, 74, 0.24 if i == 1 else 0.13, (-2, 0), HOUSE_IVORY, edge_col, thin_sliver=(i == 2))
        elif style in ("dash", "pounce"):
            if i in (1, 2):
                if style == "pounce":
                    draw_house_crescent(vfx, (cx_c + 8, cy_c), 34, 24, -120, 48, 0.34 if i == 2 else 0.18, (-5, 2), HOUSE_IVORY, edge_col, thin_sliver=(i == 1))
                else:
                    # Crisp #01 Berserker horizontal wind stream wisps behind dashing body
                    for wy_off in (-10, 0, 10):
                        draw_berserker_wisp(vfx, [(cx_c - 26, cy_c + wy_off), (cx_c - 10, cy_c + wy_off - 2)], HOUSE_IVORY if wy_off == 0 else edge_col)
        elif style == "drink":
            if i in (2, 3):
                # Subtle amber droplet/steam wisp rising off wine gourd
                draw_berserker_wisp(vfx, [(cx_c - 8, cy_c - 14), (cx_c - 6, cy_c - 19), (cx_c - 9, cy_c - 23)], edge_col)
                put_px(vfx, int(cx_c - 2), int(cy_c - 12), HOUSE_IVORY)
        elif style == "shield":
            if i in (1, 2, 3):
                rx = (22.0 + (i - 1) * 3.0) * arc_scale
                ry = (28.0 + (i - 1) * 2.5) * arc_scale
                draw_dharma_ring(vfx, cx_c, cy_c + 4, rx, ry, HOUSE_IVORY if i == 2 else edge_col, accent=edge_col, thickness=(2 if i == 2 else 1))
        elif style == "throw":
            if i == 2:
                draw_house_crescent(vfx, (fx - 6, fy + 4), 22 * arc_scale, 20 * arc_scale, -110, 48, 0.28, (-3, 1), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(fx + 8, fy - 4), (fx + 16, fy - 6), (fx + 21, fy - 2)], edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (fx - 4, fy + 4), 24 * arc_scale, 21 * arc_scale, -92, 52, 0.12, (-1, 0), HOUSE_IVORY, edge_col, thin_sliver=True)
        elif style == "bite":
            if i == 2:
                draw_house_crescent(vfx, (fx - 6, fy), 24 * arc_scale, 20 * arc_scale, -125, 42, 0.36, (-4, 2), HOUSE_IVORY, edge_col)
                draw_house_crescent(vfx, (fx - 6, fy + 4), 22 * arc_scale, 16 * arc_scale, 125, -35, 0.30, (-4, -2), HOUSE_IVORY, edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (fx - 4, fy), 26 * arc_scale, 21 * arc_scale, -108, 48, 0.13, (-2, 1), HOUSE_IVORY, edge_col, thin_sliver=True)
        elif style == "lash":
            if i == 2:
                draw_house_crescent(vfx, (cx_c + 6, cy_c), 34 * arc_scale, 26 * arc_scale, -148, 56, 0.36, (-6, 2), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(fx + 6, fy - 8), (fx + 14, fy - 12), (fx + 18, fy - 6)], edge_col)
            elif i == 3:
                draw_house_crescent(vfx, (cx_c + 8, cy_c), 36 * arc_scale, 27 * arc_scale, -132, 62, 0.13, (-2, 1), HOUSE_IVORY, edge_col, thin_sliver=True)
        elif style == "cast":
            if i == 2:
                draw_house_crescent(vfx, (fx - 8, fy), 28 * arc_scale, 28 * arc_scale, -96, 88, 0.32, (-4, 0), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(fx + 8, fy - 16), (fx + 16, fy - 20), (fx + 20, fy - 12)], edge_col)
                draw_berserker_wisp(vfx, [(fx + 8, fy + 16), (fx + 16, fy + 19)], HOUSE_IVORY)
            elif i == 3:
                draw_house_crescent(vfx, (fx - 6, fy), 31 * arc_scale, 30 * arc_scale, -84, 84, 0.12, (-2, 0), HOUSE_IVORY, edge_col, thin_sliver=True)
        elif style == "slam":
            if i == 2:
                draw_house_crescent(vfx, (cx_c + 8, cy_c + 2), 42 * arc_scale, 34 * arc_scale, -146, 52, 0.42, (-7, 3), HOUSE_IVORY, edge_col)
                draw_berserker_wisp(vfx, [(cx_c + 24, cy_c + 24), (cx_c + 34, cy_c + 22), (cx_c + 38, cy_c + 26)], HOUSE_DUST)
            elif i == 3:
                draw_house_crescent(vfx, (cx_c + 10, cy_c + 2), 44 * arc_scale, 35 * arc_scale, -130, 56, 0.14, (-3, 1), HOUSE_IVORY, edge_col, thin_sliver=True)

        if faction_vfx and i in (2, 3):
            draw_faction_signature_vfx(vfx, faction_vfx, (fx, fy), phase=(i - 2), scale=arc_scale)

        alpha_over_hard(arr, vfx)
        frames.append(Image.fromarray(arr, "RGBA"))

    durs = [0.9, 1.1, 1.15, 0.9, 0.95, 1.0]
    fps = 10.0 if style not in ("drink", "shield", "parry") else 9.0
    return frames, durs, fps


# ---------------------------------------------------------------------------
# 6b. Option C v4 Weapon / Role / Monster Authentic Combat VFX & Bakers
# ---------------------------------------------------------------------------

def _v4_disc(vfx: np.ndarray, cx: float, cy: float, r: float, col: tuple[int, int, int, int]) -> None:
    h, w = vfx.shape[:2]
    x0, x1 = max(0, int(math.floor(cx - r))), min(w, int(math.ceil(cx + r)) + 1)
    y0, y1 = max(0, int(math.floor(cy - r))), min(h, int(math.ceil(cy + r)) + 1)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1]
    m = ((xx - cx) ** 2 + (yy - cy) ** 2) <= r * r
    vfx[y0:y1, x0:x1][m] = col


def _v4_poly(vfx: np.ndarray, pts: list[tuple[float, float]], col: tuple[int, int, int, int]) -> None:
    mask_im = Image.new("L", (vfx.shape[1], vfx.shape[0]), 0)
    ImageDraw.Draw(mask_im).polygon([(round(x), round(y)) for x, y in pts], fill=255)
    vfx[np.array(mask_im) > 127] = col


def _v4_spark_cross(
    vfx: np.ndarray,
    cx: float,
    cy: float,
    r: int,
    col: tuple[int, int, int, int],
    core: tuple[int, int, int, int] = (250, 246, 228, 255),
) -> None:
    ix, iy = int(round(cx)), int(round(cy))
    for d in range(-r, r + 1):
        put_px(vfx, ix + d, iy, col)
        put_px(vfx, ix, iy + d, col)
    put_px(vfx, ix, iy, core)


def _v4_accent_triad(rgb: tuple[int, int, int]) -> tuple[tuple[int, int, int, int], tuple[int, int, int, int], tuple[int, int, int, int]]:
    r, g, b = rgb
    core = (min(255, int(r * 0.30 + 255 * 0.70)), min(255, int(g * 0.30 + 255 * 0.70)), min(255, int(b * 0.30 + 255 * 0.70)), 255)
    mid = (int(r), int(g), int(b), 255)
    deep = (max(24, int(r * 0.56)), max(24, int(g * 0.56)), max(24, int(b * 0.56)), 255)
    return core, mid, deep


def _v4_find_right_tip(
    arr: np.ndarray,
    origin_rel: tuple[float, float] | None = None,
) -> tuple[float, float, float, float, float]:
    """Return (x_tip, y_tip, cx, y_mid, y_top) from rendered silhouette (with optional per-unit rel bbox override)."""
    ys, xs = np.where(arr[:, :, 3] > 127)
    if len(xs) == 0:
        return 96.0, 68.0, 81.0, 68.0, 48.0
    x_min, x_max = float(xs.min()), float(xs.max())
    y_top, y_bot = float(ys.min()), float(ys.max())
    cx = float(np.median(xs))
    y_mid = float(np.median(ys))
    if origin_rel is not None:
        rx, ry = origin_rel
        return x_min + (x_max - x_min) * rx, y_top + (y_bot - y_top) * ry, cx, y_mid, y_top
    tip_mask = xs >= (x_max - 4.0)
    y_tip = float(np.median(ys[tip_mask]))
    return x_max, y_tip, cx, y_mid, y_top


def draw_v4_vfx(
    vfx: np.ndarray,
    frame_idx: int,
    archetype: str,
    body_arr: np.ndarray,
    accent_rgb: tuple[int, int, int],
    foot_y: int = 101,
    scale: float = 1.0,
    element: str = "arcane",
    origin_rel: tuple[float, float] | None = None,
) -> None:
    """Draw authentic 1x weapon/role/monster VFX aligned pixel-exact to the rendered body.

    Includes 18 bespoke v5 signature VFX (replacing generic ground rings) + calibrated weapon tips.
    """
    i = frame_idx
    core, mid, deep = _v4_accent_triad(accent_rgb)
    ivory = (246, 240, 218, 255)
    s = max(0.60, float(scale))
    x_tip, y_tip, cx_c, y_mid, y_top = _v4_find_right_tip(body_arr, origin_rel=origin_rel)

    if archetype in ("blade_horizontal", "horizontal"):
        if i == 2:
            draw_house_crescent(vfx, (cx_c + 4, y_mid + 1), 30 * s, 22 * s, -135, 44, 0.36, (-5 * s, 2 * s), ivory, mid)
            if element == "fire":
                for ex, ey in [(26, -12), (32, -3), (28, 10)]:
                    _v4_disc(vfx, cx_c + ex * s, y_mid + ey * s, 1.3, deep)
                    put_px(vfx, int(cx_c + ex * s), int(y_mid + ey * s), mid)
        elif i == 3:
            draw_house_crescent(vfx, (cx_c + 6, y_mid + 1), 32 * s, 23 * s, -118, 48, 0.13, (-2 * s, 1 * s), ivory, mid, thin_sliver=True)

    elif archetype in ("blade_overhead", "overhead"):
        if i == 2:
            draw_house_crescent(vfx, (cx_c + 4, y_mid), 34 * s, 27 * s, -144, 54, 0.38, (-6 * s, 2 * s), ivory, mid)
        elif i == 3:
            draw_house_crescent(vfx, (cx_c + 6, y_mid), 36 * s, 28 * s, -126, 58, 0.13, (-2 * s, 1 * s), ivory, mid, thin_sliver=True)

    elif archetype in ("blade_uppercut", "uppercut"):
        if i == 2:
            draw_house_crescent(vfx, (cx_c + 4, y_mid + 4), 28 * s, 30 * s, 82, -92, 0.36, (-4 * s, 4 * s), ivory, mid)
        elif i == 3:
            draw_house_crescent(vfx, (cx_c + 6, y_mid + 2), 30 * s, 32 * s, 54, -96, 0.13, (-2 * s, 2 * s), ivory, mid, thin_sliver=True)

    elif archetype == "spear_thrust":
        mx, my = x_tip - 5.0, y_tip
        if i == 2:
            _v4_poly(vfx, [(mx - 5 * s, my - 1), (mx + 16 * s, my - 2.6 * s), (mx + 26 * s, my),
                           (mx + 16 * s, my + 2.6 * s), (mx - 5 * s, my + 1)], mid)
            _v4_poly(vfx, [(mx, my), (mx + 15 * s, my - 1.2 * s), (mx + 25 * s, my),
                           (mx + 15 * s, my + 1.2 * s)], ivory)
            _v4_spark_cross(vfx, mx + 24 * s, my, 4, ivory, core)
        elif i == 3:
            draw_line_1x(vfx, int(mx + 4), int(my), int(mx + 26 * s), int(my), ivory)
            draw_line_1x(vfx, int(mx + 8), int(my - 3), int(mx + 20 * s), int(my - 3), mid)
            draw_line_1x(vfx, int(mx + 8), int(my + 3), int(mx + 20 * s), int(my + 3), mid)

    elif archetype in ("heavy_slam", "slam"):
        gx, gy = cx_c + 12.0 * s, float(foot_y)
        if i == 2:
            _v4_poly(vfx, [(gx - 20 * s, gy), (gx - 9 * s, gy - 5 * s), (gx + 9 * s, gy - 5 * s),
                           (gx + 22 * s, gy), (gx + 12 * s, gy + 2), (gx - 12 * s, gy + 2)], deep)
            _v4_poly(vfx, [(gx - 12 * s, gy - 1), (gx, gy - 6 * s), (gx + 14 * s, gy - 1), (gx, gy + 1)], mid)
            draw_line_1x(vfx, int(gx - 9 * s), int(gy - 2), int(gx + 11 * s), int(gy - 2), core)
            for dx_p, dy_p in [(-14, -11), (-6, -17), (5, -19), (15, -14), (20, -8)]:
                _v4_disc(vfx, gx + dx_p * s, gy + dy_p * s, 1.5 * s, mid if dy_p < -13 else deep)
                put_px(vfx, int(gx + dx_p * s), int(gy + dy_p * s), core)
            draw_berserker_wisp(vfx, [(gx + 2, gy - 4), (gx + 6 * s, gy - 15 * s)], ivory)
            draw_berserker_wisp(vfx, [(gx - 4, gy - 4), (gx - 9 * s, gy - 13 * s)], mid)
        elif i == 3:
            draw_line_1x(vfx, int(gx - 22 * s), int(gy), int(gx + 24 * s), int(gy), deep)
            for dx_p, dy_p in [(-16, -15), (-3, -20), (9, -22), (19, -15)]:
                _v4_disc(vfx, gx + dx_p * s, gy + dy_p * s, 1.2 * s, mid)

    elif archetype == "magma_eruption":
        # 3 erupting molten lava geyser pillars bursting upward from the ground!
        gx, gy = cx_c + 10.0 * s, float(foot_y)
        if i == 2:
            for ox_g, h_g, w_g in [(-8, 22, 3.2), (6, 30, 4.0), (19, 20, 3.0)]:
                _v4_poly(vfx, [(gx + (ox_g - w_g) * s, gy), (gx + (ox_g - w_g * 0.5) * s, gy - h_g * s),
                               (gx + (ox_g + w_g * 0.5) * s, gy - h_g * s), (gx + (ox_g + w_g) * s, gy)], deep)
                _v4_poly(vfx, [(gx + (ox_g - w_g * 0.5) * s, gy), (gx + ox_g * s, gy - (h_g - 2) * s),
                               (gx + (ox_g + w_g * 0.5) * s, gy)], mid)
                draw_line_1x(vfx, int(gx + ox_g * s), int(gy - 2), int(gx + ox_g * s), int(gy - (h_g - 5) * s), core)
                _v4_disc(vfx, gx + ox_g * s, gy - (h_g + 3) * s, 1.6 * s, ivory)
        elif i == 3:
            for ox_g, dy_g in [(-10, -24), (2, -32), (8, -28), (18, -22), (24, -14)]:
                _v4_disc(vfx, gx + ox_g * s, gy + dy_g * s, 1.6 * s, mid)
                put_px(vfx, int(gx + ox_g * s), int(gy + dy_g * s), core)

    elif archetype in ("fist_punch", "palm_wave"):
        # Redesigned crisp martial-arts kinetic impact starburst + tight shock-ring + rapid speedlines
        mx, my = x_tip + 3.0 * s, y_tip
        if i == 2:
            _v4_poly(vfx, [(mx - 3 * s, my - 2), (mx + 5 * s, my - 9 * s), (mx + 6 * s, my - 3 * s),
                           (mx + 16 * s, my), (mx + 6 * s, my + 3 * s), (mx + 5 * s, my + 9 * s), (mx - 3 * s, my + 2)], mid)
            _v4_poly(vfx, [(mx, my - 1), (mx + 4 * s, my - 5 * s), (mx + 12 * s, my), (mx + 4 * s, my + 5 * s), (mx, my + 1)], ivory)
            draw_dharma_ring(vfx, mx + 5 * s, my, 4.5 * s, 9.5 * s, core, thickness=1)
            draw_line_1x(vfx, int(mx - 10 * s), int(my - 4), int(mx - 1 * s), int(my - 4), mid)
            draw_line_1x(vfx, int(mx - 12 * s), int(my + 4), int(mx - 2 * s), int(my + 4), core)
        elif i == 3:
            draw_dharma_ring(vfx, mx + 9 * s, my, 6.0 * s, 12.5 * s, deep, thickness=1)
            _v4_spark_cross(vfx, mx + 14 * s, my - 4 * s, 2, core, ivory)
            _v4_spark_cross(vfx, mx + 12 * s, my + 5 * s, 2, mid, ivory)

    elif archetype == "pincer_crush":
        # Heavy crushing claw-snap starburst + opposing vertical clamp arcs!
        mx, my = x_tip + 2.0 * s, y_tip
        if i == 2:
            _v4_poly(vfx, [(mx - 6 * s, my - 11 * s), (mx + 6 * s, my - 9 * s), (mx + 10 * s, my - 2 * s), (mx - 2 * s, my - 4 * s)], mid)
            _v4_poly(vfx, [(mx - 6 * s, my + 11 * s), (mx + 6 * s, my + 9 * s), (mx + 10 * s, my + 2 * s), (mx - 2 * s, my + 4 * s)], mid)
            _v4_spark_cross(vfx, mx + 6 * s, my, 6, ivory, core)
            draw_dharma_ring(vfx, mx + 5 * s, my, 8.5 * s, 8.5 * s, core, thickness=1)
        elif i == 3:
            draw_dharma_ring(vfx, mx + 6 * s, my, 12.0 * s, 12.0 * s, deep, thickness=1)
            _v4_spark_cross(vfx, mx + 11 * s, my - 5 * s, 2, mid, ivory)
            _v4_spark_cross(vfx, mx + 11 * s, my + 5 * s, 2, mid, ivory)

    elif archetype == "saw_sparks":
        # Rapid metallic spark spray flying off spinning circular buzzsaws!
        mx, my = x_tip + 1.0, y_tip
        if i in (2, 3):
            shift = 0 if i == 2 else 5 * s
            for dx_s, dy_s, ln_s in [(2, -8, 11), (4, -3, 15), (3, 3, 14), (1, 8, 10)]:
                x0_s, y0_s = mx + (dx_s + shift) * s, my + dy_s * s
                x1_s, y1_s = x0_s + ln_s * s, y0_s + (dy_s * 0.45) * s
                draw_line_1x(vfx, int(x0_s), int(y0_s), int(x1_s), int(y1_s), ivory if abs(dy_s) <= 3 else mid)
                put_px(vfx, int(x1_s), int(y1_s), core)
            if i == 2:
                _v4_spark_cross(vfx, mx + 2, my, 4, mid, ivory)

    elif archetype == "laser_pulse":
        # Crisp twin cyan-ivory energy pulse bolts (ShieldDrone LaserShot)
        mx, my = x_tip + 2.0, y_tip
        if i == 2:
            for dy_p in (-4, 4):
                _v4_poly(vfx, [(mx, my + dy_p - 1), (mx + 18 * s, my + dy_p - 1.5), (mx + 22 * s, my + dy_p),
                               (mx + 18 * s, my + dy_p + 1.5), (mx, my + dy_p + 1)], mid)
                draw_line_1x(vfx, int(mx + 2), int(my + dy_p), int(mx + 20 * s), int(my + dy_p), ivory)
            _v4_spark_cross(vfx, mx + 1, my, 3, core, ivory)
        elif i == 3:
            for dy_p in (-4, 4):
                draw_line_1x(vfx, int(mx + 12 * s), int(my + dy_p), int(mx + 28 * s), int(my + dy_p), core)

    elif archetype in ("claw_rake", "claw"):
        mx, my = x_tip - 2.0, y_mid
        if i == 2:
            for idx_c, (ox_c, oy_c, ln_c) in enumerate([(-2, -10, 20), (1, -2, 24), (-1, 6, 19)]):
                pts = [
                    (mx + ox_c * s, my + (oy_c - 6) * s),
                    (mx + (ox_c + ln_c * 0.55) * s, my + (oy_c + 1) * s),
                    (mx + (ox_c + ln_c) * s, my + (oy_c + 10) * s),
                ]
                draw_berserker_wisp(vfx, pts, ivory if idx_c == 1 else mid)
                draw_berserker_wisp(vfx, [(x + 1, y) for x, y in pts], core if idx_c == 1 else deep)
        elif i == 3:
            for ox_c, oy_c, ln_c in [(2, -7, 17), (4, 1, 20), (2, 8, 16)]:
                draw_berserker_wisp(vfx, [(mx + (ox_c + 4) * s, my + (oy_c - 1) * s), (mx + (ox_c + ln_c) * s, my + (oy_c + 9) * s)], deep)

    elif archetype == "ranged_bow":
        mx, my = x_tip + 1.0, y_tip
        if i == 1:
            _v4_spark_cross(vfx, mx - 1, my, 2, ivory, core)
        elif i == 2:
            draw_line_1x(vfx, int(mx + 1), int(my), int(mx + 18 * s), int(my), ivory)
            draw_line_1x(vfx, int(mx + 4), int(my - 1), int(mx + 14 * s), int(my - 1), mid)
            _v4_spark_cross(vfx, mx + 1, my, 3, mid, ivory)
        elif i == 3:
            draw_line_1x(vfx, int(mx + 12 * s), int(my), int(mx + 24 * s), int(my), mid)

    elif archetype == "ranged_gun":
        mx, my = x_tip + 1.0, y_tip
        if i == 2:
            _v4_poly(vfx, [(mx, my - 2), (mx + 12 * s, my - 6 * s), (mx + 9 * s, my - 1),
                           (mx + 18 * s, my), (mx + 9 * s, my + 1), (mx + 12 * s, my + 6 * s), (mx, my + 2)], mid)
            _v4_poly(vfx, [(mx, my - 1), (mx + 10 * s, my), (mx, my + 1)], core)
            _v4_spark_cross(vfx, mx + 2, my, 3, ivory, core)
        elif i == 3:
            _v4_disc(vfx, mx + 7 * s, my - 3 * s, 2.8 * s, (176, 172, 168, 255))
            _v4_disc(vfx, mx + 13 * s, my - 5 * s, 1.8 * s, (128, 124, 130, 255))
            put_px(vfx, int(mx + 16 * s), int(my - 2 * s), mid)

    elif archetype == "laser_aim":
        mx, my = x_tip + 1.0, y_tip
        end_x = int(min(vfx.shape[1] - 3, mx + 36 * s))
        if i in (1, 2):
            draw_line_1x(vfx, int(mx), int(my), end_x, int(my), (222, 72, 66, 255))
            if i == 2:
                _v4_spark_cross(vfx, end_x - 3, my, 4, (246, 118, 92, 255), ivory)
                _v4_disc(vfx, mx + 1, my, 1.8, ivory)
        elif i == 3:
            draw_line_1x(vfx, int(mx), int(my - 1), end_x, int(my - 1), mid)
            draw_line_1x(vfx, int(mx), int(my), end_x, int(my), ivory)
            draw_line_1x(vfx, int(mx), int(my + 1), end_x, int(my + 1), mid)

    elif archetype in ("ranged_throw", "throw"):
        mx, my = x_tip + 2.0, y_tip - 2.0
        if i == 2:
            draw_berserker_wisp(vfx, [(x_tip - 8, y_tip - 8), (x_tip, y_tip - 7), (mx + 9 * s, my - 2)], mid)
            _v4_disc(vfx, mx + 11 * s, my - 2, 2.5 * s, mid)
            _v4_disc(vfx, mx + 10 * s, my - 3, 1.2 * s, core)
        elif i == 3:
            _v4_disc(vfx, mx + 20 * s, my, 2.0 * s, mid)
            put_px(vfx, int(mx + 14 * s), int(my - 2), deep)
            put_px(vfx, int(mx + 10 * s), int(my - 3), mid)

    elif archetype == "hook_chain":
        # Horizontal linked chain + hook/anchor glint flying forward (Abomination / DrownedCaptain)
        mx, my = x_tip + 1.0, y_tip
        if i in (2, 3):
            ln = 24 * s if i == 2 else 30 * s
            for step in range(0, int(ln), 4):
                cx_l = mx + step
                put_px(vfx, int(cx_l), int(my), deep)
                put_px(vfx, int(cx_l + 1), int(my - 1), mid)
                put_px(vfx, int(cx_l + 2), int(my), ivory if step % 8 == 0 else mid)
                put_px(vfx, int(cx_l + 1), int(my + 1), deep)
            # Curved hook/anchor claw at tip
            hx = mx + ln
            draw_berserker_wisp(vfx, [(hx, my - 4 * s), (hx + 4 * s, my), (hx, my + 4 * s), (hx - 3 * s, my + 3 * s)], ivory)
            _v4_spark_cross(vfx, hx + 3 * s, my, 2, mid, core)

    elif archetype in ("magic_orb", "cast"):
        ox, oy = x_tip + 5.0 * s, max(y_top + 4.0, y_tip - 2.0 * s)
        if i == 1:
            _v4_disc(vfx, ox, oy, 4.0 * s, deep)
            _v4_disc(vfx, ox, oy, 2.5 * s, mid)
            _v4_disc(vfx, ox, oy, 1.2 * s, core)
            for ang in (0.5, 2.1, 3.8, 5.3):
                put_px(vfx, int(ox + 8 * s * math.cos(ang)), int(oy + 8 * s * math.sin(ang)), core)
        elif i == 2:
            _v4_disc(vfx, ox + 4 * s, oy, 7.2 * s, deep)
            _v4_disc(vfx, ox + 4 * s, oy, 5.2 * s, mid)
            _v4_disc(vfx, ox + 3 * s, oy - 1, 2.6 * s, core)
            if element == "electric":
                draw_berserker_wisp(vfx, [(ox - 2 * s, oy - 7 * s), (ox + 6 * s, oy - 11 * s), (ox + 4 * s, oy - 5 * s), (ox + 13 * s, oy - 8 * s)], core)
                draw_berserker_wisp(vfx, [(ox + 9 * s, oy + 5 * s), (ox + 15 * s, oy + 2 * s), (ox + 13 * s, oy + 9 * s)], mid)
            else:
                draw_berserker_wisp(vfx, [(ox - 2 * s, oy - 6 * s), (ox + 5 * s, oy - 10 * s), (ox + 12 * s, oy - 7 * s)], core)
                draw_berserker_wisp(vfx, [(ox + 10 * s, oy + 4 * s), (ox + 15 * s, oy + 8 * s), (ox + 11 * s, oy + 11 * s)], mid)
            _v4_spark_cross(vfx, ox + 12 * s, oy - 1, 2, core, ivory)
        elif i == 3:
            _v4_disc(vfx, ox + 7 * s, oy, 4.2 * s, deep)
            draw_dharma_ring(vfx, ox + 7 * s, oy, 9.8 * s, 9.8 * s, mid, thickness=1)
            for dx_s, dy_s in [(13, -7), (16, 2), (11, 9), (2, -10)]:
                put_px(vfx, int(ox + dx_s * s), int(oy + dy_s * s), core)

    elif archetype == "blackhole_vortex":
        # Dark obsidian singularity core ringed by swirling violet accretion arcs!
        ox, oy = x_tip + 9.0 * s, y_mid - 2.0 * s
        if i in (1, 2, 3):
            r_core = (4.0 if i == 1 else (6.5 if i == 2 else 5.0)) * s
            draw_dharma_ring(vfx, ox, oy, r_core + 4.5 * s, r_core + 3.0 * s, deep, thickness=1)
            draw_dharma_ring(vfx, ox, oy, r_core + 2.2 * s, r_core + 1.8 * s, mid, accent=core, thickness=2)
            _v4_disc(vfx, ox, oy, r_core, (24, 18, 34, 255))
            if i == 2:
                draw_berserker_wisp(vfx, [(ox - 11 * s, oy - 6 * s), (ox - 2 * s, oy - 11 * s), (ox + 9 * s, oy - 7 * s)], core)
                draw_berserker_wisp(vfx, [(ox + 11 * s, oy + 6 * s), (ox + 2 * s, oy + 11 * s), (ox - 9 * s, oy + 7 * s)], mid)

    elif archetype == "rift_crack":
        # Jagged glowing dimensional rift splitting vertically in front of RiftColossus!
        ox, oy = x_tip + 8.0 * s, y_mid
        if i in (2, 3):
            pts = [(ox + 2 * s, oy - 22 * s), (ox - 3 * s, oy - 11 * s), (ox + 4 * s, oy - 2 * s),
                   (ox - 2 * s, oy + 9 * s), (ox + 3 * s, oy + 20 * s)]
            for dx_r in (-2, -1, 0, 1, 2):
                col_r = ivory if dx_r == 0 else (core if abs(dx_r) == 1 else deep)
                if i == 3 and abs(dx_r) == 2:
                    continue
                draw_berserker_wisp(vfx, [(x + dx_r, y) for x, y in pts], col_r)
            if i == 2:
                _v4_spark_cross(vfx, ox + 2 * s, oy - 2 * s, 5, mid, ivory)

    elif archetype == "gravity_web":
        # Glowing amethyst radial spiderweb/gravity lattice for CosmicWeaver!
        ox, oy = x_tip + 8.0 * s, y_mid
        if i in (2, 3):
            r_web = (16.0 if i == 2 else 19.0) * s
            for deg in range(0, 360, 45):
                a = math.radians(deg)
                draw_line_1x(vfx, int(ox), int(oy), int(ox + r_web * math.cos(a)), int(oy + r_web * math.sin(a)), deep if i == 3 else mid)
            draw_dharma_ring(vfx, ox, oy, r_web * 0.50, r_web * 0.50, core if i == 2 else mid, thickness=1)
            draw_dharma_ring(vfx, ox, oy, r_web * 0.90, r_web * 0.90, mid if i == 2 else deep, thickness=1)
            if i == 2:
                _v4_disc(vfx, ox, oy, 2.5 * s, ivory)

    elif archetype == "meteor_rain":
        # Diagonal descending fiery meteors for PitLord Rain_Of_Fire!
        ox, oy = cx_c + 14.0 * s, y_mid
        if i in (2, 3):
            shift = 0 if i == 2 else 8 * s
            for mx_m, my_m in [(-4, -18), (12, -24), (22, -10)]:
                x0_m, y0_m = ox + (mx_m - 8 + shift * 0.5) * s, oy + (my_m - 10 + shift) * s
                x1_m, y1_m = ox + (mx_m + 4 + shift * 0.5) * s, oy + (my_m + 6 + shift) * s
                draw_line_1x(vfx, int(x0_m), int(y0_m), int(x1_m), int(y1_m), deep)
                draw_line_1x(vfx, int(x0_m + 1), int(y0_m), int(x1_m + 1), int(y1_m), mid)
                _v4_disc(vfx, x1_m, y1_m, 2.6 * s, mid)
                _v4_disc(vfx, x1_m, y1_m, 1.3 * s, core)

    elif archetype == "lure_flash":
        # Blinding 8-ray starburst explosion right at AnglerCultist's head lure!
        ox, oy = x_tip + 1.0, y_tip
        if i == 1:
            _v4_disc(vfx, ox, oy, 3.0 * s, core)
        elif i == 2:
            for deg in range(0, 360, 45):
                a = math.radians(deg)
                ln_r = (16.0 if deg % 90 == 0 else 11.0) * s
                draw_line_1x(vfx, int(ox), int(oy), int(ox + ln_r * math.cos(a)), int(oy + ln_r * math.sin(a)), ivory if deg % 90 == 0 else core)
            _v4_disc(vfx, ox, oy, 4.5 * s, ivory)
            draw_dharma_ring(vfx, ox, oy, 11.0 * s, 11.0 * s, mid, thickness=1)
        elif i == 3:
            draw_dharma_ring(vfx, ox, oy, 15.0 * s, 15.0 * s, core, thickness=1)

    elif archetype == "heal_cross":
        # Rising emerald-ivory medical '+' crosses for PlagueDoctor Heal!
        if i in (1, 2, 3):
            rise = (i - 1) * 5.0 * s
            for dx_h, dy_h, sz in [(-10, -8, 2), (2, -18, 3), (12, -10, 2)]:
                _v4_spark_cross(vfx, cx_c + dx_h * s, y_mid + dy_h * s - rise, sz, mid if i != 2 else core, ivory)

    elif archetype == "regen_spiral":
        # Rising emerald twin-helix vitality motes for Hydra Revive!
        if i in (1, 2, 3):
            rise = (i - 1) * 5.0 * s
            for k in range(6):
                u = k / 5.0
                ang = u * math.pi * 2.0 + i * 0.9
                px_h = cx_c + math.cos(ang) * 12.0 * s
                py_h = float(foot_y) - 4.0 - u * 26.0 * s - rise * 0.4
                _v4_disc(vfx, px_h, py_h, 1.5, core if k % 2 == 0 else mid)

    elif archetype == "grave_summon":
        # Upturned grave-dirt clods + rising ghostly bone-green wisps for GraveDigger Tomb_Place!
        gx, gy = x_tip + 6.0 * s, float(foot_y)
        if i in (2, 3):
            rise = 0 if i == 2 else -5 * s
            draw_line_1x(vfx, int(gx - 10 * s), int(gy), int(gx + 10 * s), int(gy), (108, 92, 78, 255))
            for dx_g, dy_g in [(-6, -6), (0, -13), (6, -8)]:
                draw_berserker_wisp(vfx, [(gx + dx_g * s, gy - 2), (gx + (dx_g + 2) * s, gy + (dy_g + rise) * s)], core if dx_g == 0 else mid)
                _v4_disc(vfx, gx + dx_g * s, gy - 3, 1.4, (132, 114, 96, 255))

    elif archetype == "steam_vent":
        # Billowing warm-ivory steam puffs + golden gear sparks (SteamGoliath / ClockworkKing)!
        if i in (1, 2, 3):
            rise = (i - 1) * 4.5 * s
            for dx_st, dy_st, r_st in [(-12, -16, 3.6), (12, -16, 3.6), (-16, -24, 2.8), (16, -24, 2.8)]:
                _v4_disc(vfx, cx_c + dx_st * s, y_mid + dy_st * s - rise, r_st * s, (196, 194, 186, 255) if i < 3 else (148, 146, 144, 255))
                if i == 2:
                    _v4_disc(vfx, cx_c + dx_st * s - 1, y_mid + dy_st * s - rise - 1, r_st * 0.5 * s, ivory)
            if i == 2:
                _v4_spark_cross(vfx, cx_c - 15 * s, y_mid - 4 * s, 2, mid, core)
                _v4_spark_cross(vfx, cx_c + 15 * s, y_mid - 4 * s, 2, mid, core)

    elif archetype == "vanish_smoke":
        # Swirling violet phantom smoke burst (PhantomThief Vanish)
        if i in (1, 2, 3):
            spread = i * 4.0 * s
            for ang_d, r_p in [(0, 4.2), (72, 3.6), (144, 4.0), (216, 3.4), (288, 3.8)]:
                a = math.radians(ang_d + i * 24)
                _v4_disc(vfx, cx_c + (6 + spread) * math.cos(a), y_mid + (6 + spread) * math.sin(a), r_p * s, deep if i == 3 else mid)
            if i == 2:
                _v4_spark_cross(vfx, cx_c, y_mid - 6 * s, 3, core, ivory)

    elif archetype == "silence_seal":
        # Floating rose-violet arcane silence seal in front of Inquisitor!
        ox, oy = x_tip + 7.0 * s, y_mid - 3.0 * s
        if i in (1, 2, 3):
            r_s = (7.0 + i * 2.2) * s
            draw_dharma_ring(vfx, ox, oy, r_s, r_s, core if i == 2 else mid, accent=deep, thickness=2 if i == 2 else 1)
            if i == 2:
                draw_line_1x(vfx, int(ox - r_s * 0.65), int(oy - r_s * 0.65), int(ox + r_s * 0.65), int(oy + r_s * 0.65), ivory)
                draw_line_1x(vfx, int(ox - r_s * 0.65), int(oy + r_s * 0.65), int(ox + r_s * 0.65), int(oy - r_s * 0.65), ivory)

    elif archetype == "time_clock":
        # Golden concentric clock-rune ring + hands for Chronomancer Time_Rewind!
        ox, oy = cx_c + 4.0 * s, y_mid - 2.0 * s
        if i in (1, 2, 3):
            r_c = (13.0 + i * 2.0) * s
            draw_dharma_ring(vfx, ox, oy, r_c, r_c, core if i == 2 else mid, thickness=1)
            if i == 2:
                draw_line_1x(vfx, int(ox), int(oy), int(ox), int(oy - r_c * 0.7), ivory)
                draw_line_1x(vfx, int(ox), int(oy), int(ox + r_c * 0.5), int(oy - r_c * 0.2), core)
                for ang in (0.0, 1.57, 3.14, 4.71):
                    put_px(vfx, int(ox + r_c * 0.85 * math.cos(ang)), int(oy + r_c * 0.85 * math.sin(ang)), ivory)

    elif archetype == "flag_rally":
        # Radiating golden rally beams above Banneret's war banner (NO flat white floor oval!)
        ox, oy = cx_c + 4.0 * s, y_top + 6.0 * s
        if i in (1, 2, 3):
            for deg in (-150, -115, -65, -30):
                a = math.radians(deg)
                r0 = (4 + i * 2) * s
                r1 = (12 + i * 4) * s
                draw_line_1x(vfx, int(ox + r0 * math.cos(a)), int(oy + r0 * math.sin(a)),
                             int(ox + r1 * math.cos(a)), int(oy + r1 * math.sin(a)), ivory if i == 2 else mid)
            if i == 2:
                _v4_spark_cross(vfx, ox, oy, 3, core, ivory)

    elif archetype == "trap_snap":
        # Ground-level metallic bear-trap snap spark + dust puff in front of Trapper!
        gx, gy = x_tip + 4.0 * s, float(foot_y) - 2.0
        if i in (2, 3):
            _v4_spark_cross(vfx, gx, gy, 4 if i == 2 else 2, mid, ivory)
            draw_line_1x(vfx, int(gx - 6 * s), int(gy + 1), int(gx + 6 * s), int(gy + 1), (156, 152, 146, 255))

    elif archetype == "ink_splatter":
        # Authentic dark abyssal ink-black/indigo splatters for Krakenspawn Ink!
        mx, my = x_tip + 2.0, y_tip
        if i in (2, 3):
            shift = 0 if i == 2 else 7 * s
            ink_dark = (26, 24, 42, 255)
            ink_mid = (52, 48, 82, 255)
            ink_hi = (108, 122, 166, 255)
            for bx, by, br in [(7, -5, 3.8), (15, 1, 4.6), (21, -4, 3.0), (12, 6, 3.0), (24, 4, 2.5)]:
                _v4_disc(vfx, mx + (bx + shift) * s, my + by * s, br * s, ink_dark)
                _v4_disc(vfx, mx + (bx + shift - 1) * s, my + (by - 1) * s, br * 0.55 * s, ink_mid)
                if i == 2:
                    put_px(vfx, int(mx + (bx + shift - 1) * s), int(my + (by - 1) * s), ink_hi)

    elif archetype == "tidal_wave":
        # Sculpted curling Hokusai-style seafoam crest wave for TideCaller Wave!
        mx, my = x_tip + 2.0, y_mid + 4.0 * s
        if i == 2:
            # Wave body arc curling over at top
            _v4_poly(vfx, [(mx, my + 8 * s), (mx + 6 * s, my - 4 * s), (mx + 14 * s, my - 12 * s),
                           (mx + 24 * s, my - 11 * s), (mx + 27 * s, my - 4 * s), (mx + 21 * s, my - 6 * s),
                           (mx + 16 * s, my - 1 * s), (mx + 25 * s, my + 8 * s)], deep)
            _v4_poly(vfx, [(mx + 3 * s, my + 6 * s), (mx + 10 * s, my - 6 * s), (mx + 18 * s, my - 10 * s),
                           (mx + 24 * s, my - 8 * s), (mx + 15 * s, my - 2 * s), (mx + 20 * s, my + 6 * s)], mid)
            draw_berserker_wisp(vfx, [(mx + 7 * s, my - 5 * s), (mx + 15 * s, my - 12 * s), (mx + 24 * s, my - 11 * s), (mx + 27 * s, my - 5 * s)], ivory)
            for dx_w, dy_w in [(28, -9), (30, -3), (26, -13), (21, -14)]:
                put_px(vfx, int(mx + dx_w * s), int(my + dy_w * s), core)
        elif i == 3:
            for dx_w, dy_w, r_w in [(14, -9, 1.8), (22, -11, 2.0), (29, -5, 1.8), (26, 2, 1.6), (18, 6, 1.5)]:
                _v4_disc(vfx, mx + dx_w * s, my + dy_w * s, r_w * s, core if dy_w < -4 else mid)

    elif archetype == "triple_venom_bite":
        # Staggered 3-head venomous fang snaps + green venom droplets for Hydra!
        mx, my = x_tip + 2.0, y_mid - 2.0
        if i == 2:
            for ox_h, oy_h in [(-2, -10), (4, -1), (0, 8)]:
                _v4_poly(vfx, [(mx + ox_h * s, my + (oy_h - 4) * s), (mx + (ox_h + 9) * s, my + oy_h * s), (mx + ox_h * s, my + (oy_h + 4) * s)], mid)
                _v4_spark_cross(vfx, mx + (ox_h + 7) * s, my + oy_h * s, 2, ivory, core)
        elif i == 3:
            for dx_v, dy_v in [(8, -11), (15, -2), (11, 9), (17, 4)]:
                _v4_disc(vfx, mx + dx_v * s, my + dy_v * s, 1.5 * s, mid)
                put_px(vfx, int(mx + dx_v * s), int(my + dy_v * s), core)

    elif archetype == "hover_glide":
        # Pure serene floating glide — 2 subtle trailing aura motes, ZERO floor circle!
        if i in (1, 2, 3):
            put_px(vfx, int(cx_c - 10 * s), int(y_mid + (4 - i) * s), mid)
            put_px(vfx, int(cx_c + 9 * s), int(y_mid + (2 - i) * s), core)

    elif archetype == "breath_stream":
        mx, my = x_tip + 1.0, y_tip
        if element == "fire":
            if i == 2:
                _v4_poly(vfx, [(mx, my - 2), (mx + 12 * s, my - 8 * s), (mx + 24 * s, my - 5 * s),
                               (mx + 30 * s, my), (mx + 22 * s, my + 6 * s), (mx + 10 * s, my + 7 * s), (mx, my + 2)], deep)
                _v4_poly(vfx, [(mx, my - 1), (mx + 12 * s, my - 4 * s), (mx + 22 * s, my - 1 * s),
                               (mx + 18 * s, my + 3 * s), (mx + 9 * s, my + 3 * s), (mx, my + 1)], mid)
                _v4_poly(vfx, [(mx + 1, my), (mx + 10 * s, my - 2 * s), (mx + 16 * s, my), (mx + 9 * s, my + 2 * s)], core)
                for ex, ey in [(26, -8), (32, -1), (27, 6)]:
                    _v4_disc(vfx, mx + ex * s, my + ey * s, 1.5, mid)
            elif i == 3:
                for cx_f, cy_f, rf, col in [(14, -3, 3.6, deep), (21, -1, 4.0, mid), (27, -4, 2.8, deep), (24, 4, 2.3, mid), (18, 0, 1.8, core)]:
                    _v4_disc(vfx, mx + cx_f * s, my + cy_f * s, rf * s, col)
        elif element == "frost":
            if i == 2:
                for ang_d, ln in [(-24, 22), (-8, 28), (8, 26), (24, 20)]:
                    a = math.radians(ang_d)
                    ca, sa = math.cos(a), math.sin(a)
                    px_n, py_n = -sa, ca
                    _v4_poly(vfx, [
                        (mx + 2 * ca, my + 2 * sa),
                        (mx + ln * 0.62 * s * ca + 2.2 * px_n, my + ln * 0.62 * s * sa + 2.2 * py_n),
                        (mx + ln * s * ca, my + ln * s * sa),
                        (mx + ln * 0.62 * s * ca - 2.2 * px_n, my + ln * 0.62 * s * sa - 2.2 * py_n),
                    ], mid)
                    draw_line_1x(vfx, int(mx + 3 * ca), int(my + 3 * sa), int(mx + (ln - 2) * s * ca), int(my + (ln - 2) * s * sa), core)
            elif i == 3:
                for dx_f, dy_f in [(14, -9), (22, -3), (20, 6), (16, 10), (27, 1)]:
                    _v4_spark_cross(vfx, mx + dx_f * s, my + dy_f * s, 2, mid, core)
        elif element == "sonic":
            if i in (2, 3):
                shift = 0 if i == 2 else 6 * s
                for rad, col in [(8 * s + shift, core), (15 * s + shift, mid), (22 * s + shift, deep)]:
                    for k in range(-22, 23):
                        a = math.radians(k * 2.3)
                        px_i = int(round(mx + rad * math.cos(a)))
                        py_i = int(round(my + rad * 0.85 * math.sin(a)))
                        put_px(vfx, px_i, py_i, col)
                        if rad < 17 * s:
                            put_px(vfx, px_i + 1, py_i, col)
        else:  # toxin / spore / smoke cloud
            if i in (2, 3):
                shift = 0 if i == 2 else 6 * s
                for bx, by, br in [(8, -5, 3.8), (16, 1, 4.8), (22, -4, 3.3), (12, 6, 3.0), (24, 4, 2.8)]:
                    _v4_disc(vfx, mx + (bx + shift) * s, my + by * s, br * s, deep if i == 3 else mid)
                    if i == 2:
                        draw_dharma_ring(vfx, mx + (bx + shift) * s, my + by * s, br * s, br * s, core, thickness=1)

    elif archetype in ("monster_bite", "bite"):
        mx, my = x_tip + 5.0 * s, y_tip
        if i == 2:
            _v4_poly(vfx, [(mx - 5 * s, my - 10 * s), (mx + 4 * s, my - 8 * s), (mx + 11 * s, my - 2 * s),
                           (mx + 2 * s, my - 3 * s), (mx - 1 * s, my - 2 * s), (mx - 4 * s, my - 5 * s)], ivory)
            _v4_poly(vfx, [(mx - 5 * s, my + 10 * s), (mx + 4 * s, my + 8 * s), (mx + 11 * s, my + 2 * s),
                           (mx + 2 * s, my + 3 * s), (mx - 1 * s, my + 2 * s), (mx - 4 * s, my + 5 * s)], mid)
            _v4_spark_cross(vfx, mx + 5 * s, my, 4, mid, core)
        elif i == 3:
            _v4_spark_cross(vfx, mx + 7 * s, my, 3, deep, mid)
            draw_berserker_wisp(vfx, [(mx - 2, my - 7 * s), (mx + 7 * s, my - 2)], ivory)
            draw_berserker_wisp(vfx, [(mx - 2, my + 7 * s), (mx + 7 * s, my + 2)], mid)

    elif archetype in ("whip_lash", "lash"):
        mx, my = x_tip - 2.0, y_tip
        if i == 2:
            pts = [(mx + (k / 17.0) * 28 * s, my - math.sin((k / 17.0) * math.pi * 1.65) * 10 * s + (k / 17.0) * 2 * s) for k in range(18)]
            draw_berserker_wisp(vfx, pts, mid)
            draw_berserker_wisp(vfx, [(x, y - 1) for x, y in pts[4:]], core)
            _v4_spark_cross(vfx, pts[-1][0], pts[-1][1], 4, mid, ivory)
        elif i == 3:
            pts = [(mx + ((k / 14.0) * 30 + 2) * s, my + math.sin((k / 14.0) * math.pi * 1.4) * 6 * s) for k in range(15)]
            draw_berserker_wisp(vfx, pts[4:], deep)
            _v4_spark_cross(vfx, pts[-1][0], pts[-1][1], 3, mid, core)

    elif archetype == "shield":
        if i in (1, 2, 3):
            rx = (21.0 + (i - 1) * 2.5) * s
            ry = (26.0 + (i - 1) * 2.0) * s
            draw_dharma_ring(vfx, cx_c, y_mid, rx, ry, core if i == 2 else mid, accent=deep, thickness=(2 if i == 2 else 1))

    elif archetype == "parry":
        if i in (1, 2):
            _v4_spark_cross(vfx, x_tip + 2, y_tip, 5 if i == 1 else 3, mid, ivory)
            draw_line_1x(vfx, int(x_tip + 3), int(y_tip - 9 * s), int(x_tip + 3), int(y_tip + 9 * s), core if i == 1 else deep)

    elif archetype == "drink":
        if i in (2, 3):
            rise = 0 if i == 2 else -5 * s
            for dx_d, dy_d in [(-6, -12), (2, -16), (8, -10)]:
                _v4_disc(vfx, cx_c + dx_d * s, y_top + (dy_d + rise) * s, 1.5, core if dy_d < -13 else mid)
                put_px(vfx, int(cx_c + dx_d * s), int(y_top + (dy_d + rise - 2) * s), ivory)

    elif archetype == "dash":
        if i in (1, 2):
            for wy_off in (-10, -2, 8):
                draw_berserker_wisp(vfx, [(cx_c - 26 * s, y_mid + wy_off * s), (cx_c - 10 * s, y_mid + (wy_off - 1) * s)], core if wy_off == -2 else mid)

    elif archetype == "pounce":
        if i in (1, 2):
            for ox_c, oy_c in [(-6, -8), (0, 0), (-4, 8)]:
                draw_berserker_wisp(vfx, [(x_tip + ox_c * s, y_mid + (oy_c - 4) * s), (x_tip + (ox_c + 16) * s, y_mid + (oy_c + 6) * s)], core if oy_c == 0 else mid)

    else:  # fallback support_aura
        if i in (1, 2, 3):
            rise = (i - 1) * 5.0 * s
            for dx_m, dy_m in [(-11, -8), (0, -16), (11, -10), (-6, -22), (7, -20)]:
                px_m, py_m = cx_c + dx_m * s, y_mid + dy_m * s - rise
                if i == 2 and abs(dx_m) <= 6:
                    _v4_spark_cross(vfx, px_m, py_m, 2, mid, core)
                else:
                    put_px(vfx, int(px_m), int(py_m), core if i == 2 else mid)


def bake_v4_strike(
    rig: SkeletonRig,
    archetype: str,
    accent_rgb: tuple[int, int, int],
    foot_y: int = 101,
    scale: float = 1.0,
    element: str = "arcane",
    origin_rel: tuple[float, float] | None = None,
) -> tuple[list[Image.Image], list[float], float]:
    """Bake a 6-frame v4 combat/skill action with weapon-accurate motion + pixel-exact VFX."""
    if archetype == "ranged_gun":
        kf = [
            (0.0, {"rot": {"torso": -2, "head": 1, "arm_front": -2}}),
            (1.0, {"rot": {"torso": -3, "head": 2, "arm_front": -3}, "dx": {"pelvis": 1}}),
            (2.0, {"rot": {"torso": -9, "head": -3, "arm_front": -6, "arm_back": 8}, "dx": {"pelvis": -4}}),
            (3.0, {"rot": {"torso": -6, "head": -2, "arm_front": -4}, "dx": {"pelvis": -2}}),
            (4.0, {"rot": {"torso": -2, "head": 0, "arm_front": -1}, "dx": {"pelvis": -1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0}, "dx": {"pelvis": 0}}),
        ]
    elif archetype == "laser_aim":
        kf = [
            (0.0, {"rot": {"torso": 3, "head": -2}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": 4, "head": -2}, "dy": {"pelvis": 1}}),
            (2.0, {"rot": {"torso": 4, "head": -2}, "dy": {"pelvis": 1}}),
            (3.0, {"rot": {"torso": -8, "head": -3, "arm_front": -6}, "dx": {"pelvis": -4}}),
            (4.0, {"rot": {"torso": -2, "head": -1}, "dx": {"pelvis": -1}}),
            (5.0, {"rot": {"torso": 0, "head": 0}, "dx": {"pelvis": 0}}),
        ]
    elif archetype == "ranged_bow":
        kf = [
            (0.0, {"rot": {"torso": -5, "head": 3, "arm_back": 20}, "dx": {"pelvis": -2}}),
            (1.0, {"rot": {"torso": -8, "head": 5, "arm_back": 32}, "dx": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 3, "head": -2, "arm_back": -14}, "dx": {"pelvis": 1}}),
            (3.0, {"rot": {"torso": 1, "head": -1, "arm_back": -8}}),
            (4.0, {"rot": {"torso": 0, "head": 0, "arm_back": -2}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_back": 0}}),
        ]
    elif archetype in ("ranged_throw", "throw"):
        kf = [
            (0.0, {"rot": {"torso": -10, "head": 5, "arm_front": -36, "arm_back": 14}, "dx": {"pelvis": -3}}),
            (1.0, {"rot": {"torso": -15, "head": 7, "arm_front": -54, "arm_back": 20}, "dx": {"pelvis": -5}}),
            (2.0, {"rot": {"torso": 16, "head": -7, "arm_front": 24, "arm_back": -18}, "dx": {"pelvis": 5}}),
            (3.0, {"rot": {"torso": 12, "head": -5, "arm_front": 18, "arm_back": -14}, "dx": {"pelvis": 4}}),
            (4.0, {"rot": {"torso": 4, "head": -2, "arm_front": 6, "arm_back": -5}, "dx": {"pelvis": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0}}),
        ]
    elif archetype == "spear_thrust":
        kf = [
            (0.0, {"rot": {"torso": -8, "head": 4, "arm_front": -10, "arm_back": 16}, "dx": {"pelvis": -4, "arm_front": -2}}),
            (1.0, {"rot": {"torso": -12, "head": 6, "arm_front": -14, "arm_back": 24}, "dx": {"pelvis": -6, "arm_front": -3}}),
            (2.0, {"rot": {"torso": 16, "head": -8, "arm_front": 4, "arm_back": -24}, "dx": {"pelvis": 8, "arm_front": 4}, "sx": {"arm_front": 1.14}}),
            (3.0, {"rot": {"torso": 14, "head": -7, "arm_front": 3, "arm_back": -20}, "dx": {"pelvis": 6, "arm_front": 3}, "sx": {"arm_front": 1.08}}),
            (4.0, {"rot": {"torso": 5, "head": -2, "arm_front": 1, "arm_back": -7}, "dx": {"pelvis": 2, "arm_front": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0}}),
        ]
    elif archetype in ("magic_orb", "cast"):
        kf = [
            (0.0, {"rot": {"torso": -7, "head": -3, "arm_front": -18, "arm_back": -10, "cloth": -6}, "dy": {"pelvis": -1}}),
            (1.0, {"rot": {"torso": -10, "head": -5, "arm_front": -28, "arm_back": -16, "cloth": -10}, "dy": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 10, "head": 2, "arm_front": 8, "arm_back": 4, "cloth": 16}, "dx": {"pelvis": 3}, "dy": {"pelvis": -2}}),
            (3.0, {"rot": {"torso": 8, "head": 2, "arm_front": 10, "arm_back": 4, "cloth": 14}, "dx": {"pelvis": 2}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 3, "head": 0, "arm_front": 3, "arm_back": 2, "cloth": 5}, "dx": {"pelvis": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}}),
        ]
    elif archetype == "breath_stream":
        kf = [
            (0.0, {"rot": {"torso": -9, "head": -12, "cloth": -8}, "dx": {"pelvis": -3}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": -12, "head": -18, "cloth": -12}, "dx": {"pelvis": -5}, "dy": {"pelvis": 2}}),
            (2.0, {"rot": {"torso": 12, "head": 12, "cloth": 16}, "dx": {"pelvis": 5}, "dy": {"pelvis": -1}}),
            (3.0, {"rot": {"torso": 14, "head": 14, "cloth": 20}, "dx": {"pelvis": 6}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 5, "head": 5, "cloth": 6}, "dx": {"pelvis": 2}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "cloth": 0}}),
        ]
    elif archetype in ("monster_bite", "bite"):
        kf = [
            (0.0, {"rot": {"torso": -9, "head": -12, "leg_front": 8, "leg_back": -8, "cloth": 10}, "dx": {"pelvis": -4}, "dy": {"pelvis": 2}}),
            (1.0, {"rot": {"torso": -12, "head": -18, "leg_front": 12, "leg_back": -12, "cloth": 16}, "dx": {"pelvis": -6}, "dy": {"pelvis": 3}}),
            (2.0, {"rot": {"torso": 12, "head": 18, "leg_front": -14, "leg_back": 14, "cloth": -18}, "dx": {"pelvis": 9}, "dy": {"pelvis": -2}}),
            (3.0, {"rot": {"torso": 10, "head": 14, "leg_front": -12, "leg_back": 12, "cloth": -14}, "dx": {"pelvis": 7}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 4, "head": 5, "leg_front": -4, "leg_back": 4, "cloth": -5}, "dx": {"pelvis": 3}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "leg_front": 0, "leg_back": 0, "cloth": 0}}),
        ]
    elif archetype in ("dash", "pounce"):
        leap_y = -9 if archetype == "pounce" else -2
        kf = [
            (0.0, {"rot": {"torso": 14, "head": -7, "cloth": 14}, "dx": {"pelvis": -4}, "dy": {"pelvis": 3}}),
            (1.0, {"rot": {"torso": 22, "head": -11, "cloth": 30}, "dx": {"pelvis": 7}, "dy": {"pelvis": leap_y}}),
            (2.0, {"rot": {"torso": 24, "head": -12, "cloth": 34}, "dx": {"pelvis": 12}, "dy": {"pelvis": leap_y}}),
            (3.0, {"rot": {"torso": 14, "head": -7, "cloth": 20}, "dx": {"pelvis": 8}, "dy": {"pelvis": 1}}),
            (4.0, {"rot": {"torso": 5, "head": -2, "cloth": 8}, "dx": {"pelvis": 3}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "cloth": 0}}),
        ]
    elif archetype in ("shield", "support_aura", "parry", "drink", "heal_cross", "regen_spiral", "grave_summon",
                       "steam_vent", "vanish_smoke", "silence_seal", "time_clock", "flag_rally", "trap_snap",
                       "lure_flash", "hover_glide"):
        dy_peak = -2 if archetype in ("shield", "support_aura", "hover_glide", "steam_vent", "flag_rally", "time_clock") else 1
        kf = [
            (0.0, {"rot": {"torso": -3, "head": -2, "arm_front": -10, "arm_back": 8}, "dy": {"pelvis": 0}}),
            (1.0, {"rot": {"torso": -5, "head": -4, "arm_front": -18, "arm_back": 14}, "dy": {"pelvis": dy_peak}}),
            (2.0, {"rot": {"torso": -3, "head": -3, "arm_front": -20, "arm_back": 16}, "dy": {"pelvis": dy_peak}}),
            (3.0, {"rot": {"torso": -2, "head": -2, "arm_front": -14, "arm_back": 10}, "dy": {"pelvis": dy_peak}}),
            (4.0, {"rot": {"torso": 0, "head": 0, "arm_front": -6, "arm_back": 4}, "dy": {"pelvis": 0}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0}, "dy": {"pelvis": 0}}),
        ]
    else:  # blade_*, heavy_slam, magma_eruption, fist_punch, pincer_crush, saw_sparks, claw_rake, whip_lash, hook_chain, etc.
        kf = [
            (0.0, {"rot": {"torso": -12, "head": 5, "arm_front": -40, "arm_back": 16, "cloth": -10}, "dx": {"pelvis": -3}}),
            (1.0, {"rot": {"torso": -18, "head": 8, "arm_front": -56, "arm_back": 22, "cloth": -16}, "dx": {"pelvis": -5}}),
            (2.0, {"rot": {"torso": 18, "head": -9, "arm_front": 34, "arm_back": -22, "cloth": 26}, "dx": {"pelvis": 7}, "dy": {"pelvis": 1}}),
            (3.0, {"rot": {"torso": 20, "head": -10, "arm_front": 40, "arm_back": -26, "cloth": 30}, "dx": {"pelvis": 8}, "dy": {"pelvis": 1}}),
            (4.0, {"rot": {"torso": 8, "head": -4, "arm_front": 14, "arm_back": -8, "cloth": 10}, "dx": {"pelvis": 3}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}}),
        ]

    frames: list[Image.Image] = []
    for i in range(6):
        arr, _ = rig.render(eval_keyframes(kf, float(i)))
        vfx = np.zeros_like(arr)
        draw_v4_vfx(vfx, i, archetype, arr, accent_rgb, foot_y=foot_y, scale=scale, element=element, origin_rel=origin_rel)
        alpha_over_hard(arr, vfx)
        frames.append(Image.fromarray(arr, "RGBA"))
    durs = [0.9, 1.1, 1.15, 0.9, 0.95, 1.0]
    fps = 10.0 if archetype not in ("drink", "shield", "parry", "support_aura", "hover_glide", "heal_cross") else 9.0
    return frames, durs, fps


# ---------------------------------------------------------------------------
# 6b. Option C v6 Engine: 8-10f Weight-Classed Budgets + Binary-Alpha Pixel Smear
# ---------------------------------------------------------------------------

V6_IVORY: tuple[int, int, int, int] = (242, 234, 206, 255)
V6_INK: tuple[int, int, int, int] = (34, 28, 36, 255)

V6_BUDGETS: dict[str, dict[str, Any]] = {
    "agile": {
        "n_frames": 8,
        "smear_frame": 2,
        "contact_frame": 3,
        "fps": 13.0,
        "durs": [0.76, 0.92, 0.65, 1.24, 0.86, 0.78, 0.72, 0.68],
        "vfx_phase": [0, 1, 2, 2, 3, 3, 4, 5],
        "t_curve": [0.0, 1.0, 1.78, 2.08, 2.85, 3.35, 4.15, 5.0],
    },
    "martial": {
        "n_frames": 8,
        "smear_frame": 2,
        "contact_frame": 3,
        "fps": 11.5,
        "durs": [0.84, 1.08, 0.68, 1.26, 0.92, 0.84, 0.78, 0.74],
        "vfx_phase": [0, 1, 2, 2, 3, 3, 4, 5],
        "t_curve": [0.0, 1.0, 1.80, 2.10, 2.90, 3.40, 4.20, 5.0],
    },
    "precision": {
        "n_frames": 8,
        "smear_frame": 2,
        "contact_frame": 3,
        "fps": 11.5,
        "durs": [0.82, 1.06, 0.66, 1.20, 0.88, 0.82, 0.78, 0.74],
        "vfx_phase": [0, 1, 2, 2, 3, 3, 4, 5],
        "t_curve": [0.0, 1.0, 1.82, 2.12, 2.90, 3.45, 4.20, 5.0],
    },
    "caster": {
        "n_frames": 8,
        "smear_frame": 3,
        "contact_frame": 3,
        "fps": 11.0,
        "durs": [0.82, 0.96, 1.14, 1.22, 0.92, 0.86, 0.80, 0.76],
        "vfx_phase": [0, 0, 1, 2, 3, 3, 4, 5],
        "t_curve": [0.0, 0.55, 1.10, 2.05, 2.85, 3.45, 4.25, 5.0],
    },
    "titan": {
        "n_frames": 10,
        "smear_frame": 4,
        "contact_frame": 5,
        "fps": 10.5,
        "durs": [0.92, 1.04, 1.18, 1.32, 0.68, 1.34, 1.02, 0.94, 0.86, 0.80],
        "vfx_phase": [0, 0, 1, 1, 2, 2, 3, 3, 4, 5],
        "t_curve": [0.0, 0.38, 0.78, 1.18, 1.82, 2.15, 2.90, 3.45, 4.25, 5.0],
    },
}


def _v6_draw_crescent_smear(
    vfx: np.ndarray,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    a0_deg: float,
    a1_deg: float,
    thickness: float,
    core: tuple[int, int, int, int],
    mid: tuple[int, int, int, int],
    dark: tuple[int, int, int, int],
    is_contact: bool = False,
) -> None:
    """Draw a razor-sharp binary-alpha pixel smear arc with ivory leading edge and speed streaks."""
    steps = max(24, int(round(max(rx, ry) * 2.2)))
    for s in range(steps + 1):
        u = s / float(steps)
        ang = math.radians(a0_deg + (a1_deg - a0_deg) * u)
        # Taper cleanly at tail (u->0), peak near leading tip (u~0.78..0.95)
        taper = math.sin(math.pi * min(1.0, u ** 0.72))
        w = max(1.0, thickness * (0.28 + 0.72 * taper))
        nx, ny = math.cos(ang), math.sin(ang)
        bx, by = cx + nx * rx, cy + ny * ry
        # Draw inner-to-outer stepped thickness bands (strictly binary alpha 255)
        half = int(round(w))
        for k in range(-half, half + 1):
            px = int(round(bx - nx * k))
            py = int(round(by - ny * k))
            if k <= -half + 1 and u > 0.30:
                col = V6_IVORY if (u > 0.55 or is_contact) else core
            elif k >= half and u < 0.85:
                col = dark
            else:
                col = core if u > 0.62 else mid
            put_px(vfx, px, py, col)
    # 2 trailing pixel speed streaks behind the smear crescent (snappy comic/pixel motion feel)
    if not is_contact:
        for idx, frac in enumerate((0.28, 0.58)):
            ang = math.radians(a0_deg + (a1_deg - a0_deg) * frac)
            tang_x, tang_y = -math.sin(ang), math.cos(ang)
            if a1_deg < a0_deg:
                tang_x, tang_y = -tang_x, -tang_y
            sx = cx + math.cos(ang) * (rx * (0.88 - idx * 0.12))
            sy = cy + math.sin(ang) * (ry * (0.88 - idx * 0.12))
            ln = max(4.0, rx * 0.36)
            draw_line_1x(
                vfx,
                int(round(sx)),
                int(round(sy)),
                int(round(sx - tang_x * ln)),
                int(round(sy - tang_y * ln)),
                core if idx == 0 else mid,
            )


def draw_v6_motion_smear(
    vfx: np.ndarray,
    archetype: str,
    actor_arr: np.ndarray,
    accent_rgb: tuple[int, int, int],
    foot_y: int = 101,
    scale: float = 1.0,
    origin_rel: tuple[float, float] | None = None,
    is_contact: bool = False,
) -> None:
    """Draw strictly binary-alpha (0/255) pixel motion smear tailored to the weapon archetype."""
    core, mid, dark = _v4_accent_triad(accent_rgb)
    tx, ty, cx, cy, y_top = _v4_find_right_tip(actor_arr, origin_rel=origin_rel)
    ys_a, xs_a = np.where(actor_arr[:, :, 3] > 127)
    bw = float(xs_a.max() - xs_a.min() + 1) if len(xs_a) else 32.0
    bh = float(ys_a.max() - ys_a.min() + 1) if len(ys_a) else max(24.0, float(foot_y) - y_top)
    s = max(0.65, min(1.35, float(scale)))
    lead = V6_IVORY if is_contact else core

    if archetype in ("blade_overhead", "heavy_cleave"):
        _v6_draw_crescent_smear(
            vfx,
            cx + 4.0 * s,
            cy - 2.0 * s,
            max(16.0, bw * 0.62) * s,
            max(18.0, bh * 0.54) * s,
            -112.0 if not is_contact else -68.0,
            28.0 if not is_contact else 38.0,
            2.6 * s if not is_contact else 1.8 * s,
            core, mid, dark, is_contact=is_contact,
        )
    elif archetype in ("blade_uppercut", "rising_slash"):
        _v6_draw_crescent_smear(
            vfx,
            cx + 5.0 * s,
            cy + 2.0 * s,
            max(16.0, bw * 0.60) * s,
            max(18.0, bh * 0.52) * s,
            64.0 if not is_contact else 24.0,
            -82.0 if not is_contact else -92.0,
            2.5 * s if not is_contact else 1.7 * s,
            core, mid, dark, is_contact=is_contact,
        )
    elif archetype in ("blade_horizontal", "blade_combo", "whip_lash"):
        _v6_draw_crescent_smear(
            vfx,
            cx + 6.0 * s,
            ty + 1.0 * s,
            max(19.0, bw * 0.72) * s,
            max(9.0, bh * 0.24) * s,
            -42.0 if not is_contact else -18.0,
            34.0 if not is_contact else 42.0,
            2.3 * s if not is_contact else 1.6 * s,
            core, mid, dark, is_contact=is_contact,
        )
    elif archetype in ("spear_thrust", "fist_punch"):
        reach = max(16.0, bw * 0.68) * s
        y0 = ty
        # Sharp stepped kinetic thrust streaks + ivory leading tip
        draw_line_1x(vfx, int(round(tx - 6 * s)), int(round(y0)), int(round(tx + reach)), int(round(y0)), V6_IVORY)
        draw_line_1x(vfx, int(round(tx - 4 * s)), int(round(y0 - 1)), int(round(tx + reach * 0.86)), int(round(y0 - 1)), core)
        draw_line_1x(vfx, int(round(tx - 4 * s)), int(round(y0 + 1)), int(round(tx + reach * 0.86)), int(round(y0 + 1)), core)
        if not is_contact:
            draw_line_1x(vfx, int(round(tx - 9 * s)), int(round(y0 - 4 * s)), int(round(tx + reach * 0.58)), int(round(y0 - 2 * s)), mid)
            draw_line_1x(vfx, int(round(tx - 9 * s)), int(round(y0 + 4 * s)), int(round(tx + reach * 0.58)), int(round(y0 + 2 * s)), mid)
        else:
            _v4_spark_cross(vfx, tx + reach * 0.92, y0, max(3, int(round(4.5 * s))), V6_IVORY, core)
    elif archetype in ("heavy_slam", "magma_eruption", "pincer_crush"):
        sx = tx + 4.0 * s
        bot_y = float(foot_y) - 1.0
        if not is_contact:
            # Curved overhead-to-ground heavy slam wedge + ground shock ring (no rigid vertical pole)
            _v6_draw_crescent_smear(
                vfx,
                cx + 4.0 * s,
                cy + 2.0 * s,
                max(17.0, bw * 0.56) * s,
                max(18.0, bh * 0.50) * s,
                -108.0,
                42.0,
                3.0 * s,
                core, mid, dark, is_contact=False,
            )
            _v6_draw_crescent_smear(vfx, sx, bot_y - 2.0 * s, 16.0 * s, 5.0 * s, -170.0, -10.0, 1.8 * s, core, mid, dark, is_contact=False)
        else:
            # Earth-shaking twin ground shock wings at foot_y
            for side in (-1.0, 1.0):
                draw_line_1x(vfx, int(round(sx)), int(round(bot_y)), int(round(sx + side * 18.0 * s)), int(round(bot_y - 4.0 * s)), V6_IVORY)
                draw_line_1x(vfx, int(round(sx)), int(round(bot_y - 1)), int(round(sx + side * 14.0 * s)), int(round(bot_y - 8.0 * s)), core)
            _v4_spark_cross(vfx, sx, bot_y - 2.0, max(3, int(round(5.0 * s))), V6_IVORY, core)
    elif archetype in ("claw_rake",):
        span = max(14.0, bw * 0.54) * s
        for idx, off in enumerate((-5.0 * s, 0.0, 5.0 * s)):
            x0 = tx - 4.0 * s + idx * 2.0
            y0 = ty - 9.0 * s + off
            x1 = x0 + span
            y1 = y0 + 13.0 * s
            draw_line_1x(vfx, int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1)), V6_IVORY if idx == 1 else core)
            draw_line_1x(vfx, int(round(x0 - 1)), int(round(y0 + 1)), int(round(x1 - 1)), int(round(y1 + 1)), mid if idx == 1 else dark)
    elif archetype in ("monster_bite", "bite", "triple_venom_bite"):
        jx = tx + 6.0 * s
        jy = ty
        # Upper + lower snapping fang smear arcs
        _v6_draw_crescent_smear(vfx, jx - 2.0 * s, jy - 5.0 * s, 12.0 * s, 7.0 * s, -110.0, 20.0, 1.8 * s, core, mid, dark, is_contact=is_contact)
        _v6_draw_crescent_smear(vfx, jx - 2.0 * s, jy + 5.0 * s, 12.0 * s, 7.0 * s, 110.0, -20.0, 1.8 * s, core, mid, dark, is_contact=is_contact)
        if is_contact:
            _v4_spark_cross(vfx, jx + 8.0 * s, jy, max(3, int(round(4.0 * s))), V6_IVORY, core)
    elif archetype in ("ranged_bow",):
        reach = max(14.0, bw * 0.62) * s
        # Crisp bowstring release flash + stepped ivory arrow velocity streak
        draw_line_1x(vfx, int(round(tx)), int(round(ty)), int(round(tx + reach)), int(round(ty)), V6_IVORY)
        draw_line_1x(vfx, int(round(tx + 2 * s)), int(round(ty - 1)), int(round(tx + reach * 0.78)), int(round(ty - 1)), core)
        if not is_contact:
            draw_line_1x(vfx, int(round(tx - 2 * s)), int(round(ty - 4 * s)), int(round(tx + 3 * s)), int(round(ty)), mid)
            draw_line_1x(vfx, int(round(tx - 2 * s)), int(round(ty + 4 * s)), int(round(tx + 3 * s)), int(round(ty)), mid)
        else:
            _v4_spark_cross(vfx, tx + 2.0 * s, ty, max(3, int(round(4.0 * s))), V6_IVORY, core)
    elif archetype in ("ranged_gun", "laser_aim", "laser_pulse"):
        reach = max(16.0, bw * 0.68) * s
        # Sharp stepped muzzle flash diamond + tracer line
        _v4_spark_cross(vfx, tx + 2.0 * s, ty, max(4, int(round((5.5 if is_contact else 4.5) * s))), V6_IVORY, lead)
        draw_line_1x(vfx, int(round(tx + 2 * s)), int(round(ty)), int(round(tx + reach)), int(round(ty)), V6_IVORY if is_contact else core)
        draw_line_1x(vfx, int(round(tx + 3 * s)), int(round(ty - 1)), int(round(tx + reach * 0.72)), int(round(ty - 2 * s)), mid)
        draw_line_1x(vfx, int(round(tx + 3 * s)), int(round(ty + 1)), int(round(tx + reach * 0.72)), int(round(ty + 2 * s)), mid)
    elif archetype in ("saw_sparks",):
        _v6_draw_crescent_smear(vfx, tx + 2.0 * s, ty, 12.0 * s, 11.0 * s, -85.0, 85.0, 2.0 * s, core, mid, dark, is_contact=is_contact)
        _v4_spark_cross(vfx, tx + 10.0 * s, ty - 2.0 * s, max(3, int(round(4.0 * s))), V6_IVORY, core)
    else:
        # Caster / breath / ranged release kinetic flash + burst streaks
        _v4_spark_cross(vfx, tx + 3.0 * s, ty, max(4, int(round(6.0 * s))), V6_IVORY, lead)
        for ang_deg in (-36.0, -12.0, 12.0, 36.0):
            rad = math.radians(ang_deg)
            ln = (12.0 if not is_contact else 16.0) * s
            draw_line_1x(
                vfx,
                int(round(tx + 2.0 * s)),
                int(round(ty)),
                int(round(tx + 2.0 * s + math.cos(rad) * ln)),
                int(round(ty + math.sin(rad) * ln)),
                V6_IVORY if abs(ang_deg) < 20.0 else core,
            )


def _v6_keyframes_for(archetype: str) -> list[tuple[float, dict[str, dict[str, float]]]]:
    """Canonical 0..5 motion timeline keyframes (extended cleanly for uppercut/combo variants)."""
    if archetype in ("ranged_gun", "laser_aim", "laser_pulse"):
        return [
            (0.0, {"rot": {"torso": -2, "head": 1, "arm_front": -2}}),
            (1.0, {"rot": {"torso": -3, "head": 2, "arm_front": -3}, "dx": {"pelvis": 1}}),
            (2.0, {"rot": {"torso": -10, "head": -3, "arm_front": -6, "arm_back": 8}, "dx": {"pelvis": -4}}),
            (3.0, {"rot": {"torso": -7, "head": -2, "arm_front": -4}, "dx": {"pelvis": -3}}),
            (4.0, {"rot": {"torso": -2, "head": 0, "arm_front": -1}, "dx": {"pelvis": -1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0}, "dx": {"pelvis": 0}}),
        ]
    if archetype == "ranged_bow":
        return [
            (0.0, {"rot": {"torso": -5, "head": 3, "arm_back": 22}, "dx": {"pelvis": -2}}),
            (1.0, {"rot": {"torso": -9, "head": 5, "arm_back": 34}, "dx": {"pelvis": -3}}),
            (2.0, {"rot": {"torso": 4, "head": -2, "arm_back": -16}, "dx": {"pelvis": 2}}),
            (3.0, {"rot": {"torso": 2, "head": -1, "arm_back": -8}}),
            (4.0, {"rot": {"torso": 0, "head": 0, "arm_back": -2}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_back": 0}}),
        ]
    if archetype == "blade_uppercut":
        return [
            (0.0, {"rot": {"torso": 10, "head": -4, "arm_front": 36, "arm_back": -12, "cloth": 8}, "dx": {"pelvis": -2}, "dy": {"pelvis": 2}}),
            (1.0, {"rot": {"torso": 16, "head": -6, "arm_front": 52, "arm_back": -18, "cloth": 14}, "dx": {"pelvis": -4}, "dy": {"pelvis": 3}}),
            (2.0, {"rot": {"torso": -14, "head": 6, "arm_front": -46, "arm_back": 22, "cloth": -24}, "dx": {"pelvis": 6}, "dy": {"pelvis": -2}}),
            (3.0, {"rot": {"torso": -18, "head": 8, "arm_front": -54, "arm_back": 26, "cloth": -28}, "dx": {"pelvis": 7}, "dy": {"pelvis": -2}}),
            (4.0, {"rot": {"torso": -6, "head": 2, "arm_front": -18, "arm_back": 8, "cloth": -10}, "dx": {"pelvis": 2}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}}),
        ]
    if archetype in ("ranged_throw", "throw"):
        return [
            (0.0, {"rot": {"torso": -10, "head": 5, "arm_front": -36, "arm_back": 14}, "dx": {"pelvis": -3}}),
            (1.0, {"rot": {"torso": -16, "head": 8, "arm_front": -56, "arm_back": 22}, "dx": {"pelvis": -5}}),
            (2.0, {"rot": {"torso": 16, "head": -7, "arm_front": 26, "arm_back": -18}, "dx": {"pelvis": 5}}),
            (3.0, {"rot": {"torso": 12, "head": -5, "arm_front": 18, "arm_back": -14}, "dx": {"pelvis": 4}}),
            (4.0, {"rot": {"torso": 4, "head": -2, "arm_front": 6, "arm_back": -5}, "dx": {"pelvis": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0}}),
        ]
    if archetype == "spear_thrust":
        return [
            (0.0, {"rot": {"torso": -8, "head": 4, "arm_front": -10, "arm_back": 16}, "dx": {"pelvis": -4, "arm_front": -2}}),
            (1.0, {"rot": {"torso": -13, "head": 6, "arm_front": -15, "arm_back": 25}, "dx": {"pelvis": -6, "arm_front": -3}}),
            (2.0, {"rot": {"torso": 17, "head": -8, "arm_front": 4, "arm_back": -25}, "dx": {"pelvis": 9, "arm_front": 5}, "sx": {"arm_front": 1.15}}),
            (3.0, {"rot": {"torso": 14, "head": -7, "arm_front": 3, "arm_back": -20}, "dx": {"pelvis": 6, "arm_front": 3}, "sx": {"arm_front": 1.08}}),
            (4.0, {"rot": {"torso": 5, "head": -2, "arm_front": 1, "arm_back": -7}, "dx": {"pelvis": 2, "arm_front": 1}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0}}),
        ]
    if archetype in ("magic_orb", "cast", "breath_stream"):
        return [
            (0.0, {"rot": {"torso": -8, "head": -6, "arm_front": -16, "cloth": -8}, "dx": {"pelvis": -2}, "dy": {"pelvis": 1}}),
            (1.0, {"rot": {"torso": -13, "head": -12, "arm_front": -28, "cloth": -14}, "dx": {"pelvis": -5}, "dy": {"pelvis": 2}}),
            (2.0, {"rot": {"torso": 13, "head": 10, "arm_front": 10, "cloth": 18}, "dx": {"pelvis": 5}, "dy": {"pelvis": -1}}),
            (3.0, {"rot": {"torso": 14, "head": 12, "arm_front": 12, "cloth": 20}, "dx": {"pelvis": 6}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 5, "head": 4, "arm_front": 4, "cloth": 6}, "dx": {"pelvis": 2}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "cloth": 0}}),
        ]
    if archetype in ("monster_bite", "bite", "triple_venom_bite"):
        return [
            (0.0, {"rot": {"torso": -9, "head": -12, "leg_front": 8, "leg_back": -8, "cloth": 10}, "dx": {"pelvis": -4}, "dy": {"pelvis": 2}}),
            (1.0, {"rot": {"torso": -14, "head": -20, "leg_front": 13, "leg_back": -13, "cloth": 18}, "dx": {"pelvis": -7}, "dy": {"pelvis": 3}}),
            (2.0, {"rot": {"torso": 14, "head": 20, "leg_front": -15, "leg_back": 15, "cloth": -20}, "dx": {"pelvis": 10}, "dy": {"pelvis": -2}}),
            (3.0, {"rot": {"torso": 11, "head": 15, "leg_front": -12, "leg_back": 12, "cloth": -14}, "dx": {"pelvis": 7}, "dy": {"pelvis": -1}}),
            (4.0, {"rot": {"torso": 4, "head": 5, "leg_front": -4, "leg_back": 4, "cloth": -5}, "dx": {"pelvis": 3}}),
            (5.0, {"rot": {"torso": 0, "head": 0, "leg_front": 0, "leg_back": 0, "cloth": 0}}),
        ]
    return [
        (0.0, {"rot": {"torso": -12, "head": 5, "arm_front": -40, "arm_back": 16, "cloth": -10}, "dx": {"pelvis": -3}}),
        (1.0, {"rot": {"torso": -19, "head": 8, "arm_front": -58, "arm_back": 24, "cloth": -18}, "dx": {"pelvis": -6}}),
        (2.0, {"rot": {"torso": 19, "head": -9, "arm_front": 36, "arm_back": -24, "cloth": 28}, "dx": {"pelvis": 8}, "dy": {"pelvis": 1}}),
        (3.0, {"rot": {"torso": 21, "head": -10, "arm_front": 42, "arm_back": -26, "cloth": 32}, "dx": {"pelvis": 9}, "dy": {"pelvis": 1}}),
        (4.0, {"rot": {"torso": 8, "head": -4, "arm_front": 14, "arm_back": -8, "cloth": 10}, "dx": {"pelvis": 3}}),
        (5.0, {"rot": {"torso": 0, "head": 0, "arm_front": 0, "arm_back": 0, "cloth": 0}}),
    ]


def bake_v6_strike(
    rig: SkeletonRig,
    archetype: str,
    accent_rgb: tuple[int, int, int],
    weight_class: str = "martial",
    foot_y: int = 101,
    scale: float = 1.0,
    element: str = "arcane",
    origin_rel: tuple[float, float] | None = None,
) -> tuple[list[Image.Image], list[float], float, int]:
    """Bake an Option C v6 8-10f skeletal strike with binary-alpha Motion Smear.

    Returns (frames, durations, fps, contact_frame).
    """
    budget = V6_BUDGETS.get(weight_class, V6_BUDGETS["martial"])
    n_frames = int(budget["n_frames"])
    smear_idx = int(budget["smear_frame"])
    contact_idx = int(budget["contact_frame"])
    vfx_phases: list[int] = budget["vfx_phase"]
    t_curve: list[float] = budget["t_curve"]
    kf = _v6_keyframes_for(archetype)
    v4_arch = "blade_horizontal" if archetype == "blade_uppercut" else archetype

    frames: list[Image.Image] = []
    for i in range(n_frames):
        t = min(5.0, max(0.0, float(t_curve[i])))
        arr, _ = rig.render(eval_keyframes(kf, t))
        vfx = np.zeros_like(arr)
        draw_v4_vfx(vfx, vfx_phases[i], v4_arch, arr, accent_rgb, foot_y=foot_y, scale=scale, element=element, origin_rel=origin_rel)
        if i == smear_idx:
            draw_v6_motion_smear(vfx, archetype, arr, accent_rgb, foot_y=foot_y, scale=scale, origin_rel=origin_rel, is_contact=False)
        elif i == contact_idx:
            draw_v6_motion_smear(vfx, archetype, arr, accent_rgb, foot_y=foot_y, scale=scale, origin_rel=origin_rel, is_contact=True)
        alpha_over_hard(arr, vfx)
        frames.append(Image.fromarray(arr, "RGBA"))
    return frames, list(budget["durs"]), float(budget["fps"]), contact_idx


def bake_v6_multipose_strike(
    base_im: Image.Image,
    archetype: str,
    accent_rgb: tuple[int, int, int],
    weight_class: str = "martial",
    foot_y: int = 101,
    scale: float = 1.0,
    element: str = "arcane",
    origin_rel: tuple[float, float] | None = None,
    wind_im: Image.Image | None = None,
    peak_im: Image.Image | None = None,
) -> tuple[list[Image.Image], list[float], float, int]:
    """Bake an Option C v6 8-10f strike for multipose/layered units preserving hand-drawn poses."""
    import compose_action_1x

    budget = V6_BUDGETS.get(weight_class, V6_BUDGETS["martial"])
    n_frames = int(budget["n_frames"])
    smear_idx = int(budget["smear_frame"])
    contact_idx = int(budget["contact_frame"])
    vfx_phases: list[int] = budget["vfx_phase"]
    v4_arch = "blade_horizontal" if archetype == "blade_uppercut" else archetype

    # Build weight-classed body motion offsets (anticipation -> smear lunge -> impact overshoot -> settle)
    if n_frames == 10:
        if archetype in ("heavy_slam", "magma_eruption", "pincer_crush"):
            shifts = [(-1, 0), (-2, -1), (-4, -2), (-5, -3), (3, 0), (5, 1), (4, 1), (3, 0), (1, 0), (0, 0)]
        elif archetype in ("ranged_gun", "laser_aim", "laser_pulse"):
            shifts = [(0, 0), (1, 0), (1, 0), (2, 0), (-4, 0), (-5, 0), (-3, 0), (-2, 0), (-1, 0), (0, 0)]
        elif archetype in ("magic_orb", "cast", "breath_stream"):
            shifts = [(-1, 0), (-2, 0), (-3, -1), (-4, -1), (3, 0), (4, 0), (3, 0), (2, 0), (1, 0), (0, 0)]
        elif archetype in ("monster_bite", "bite", "triple_venom_bite"):
            shifts = [(-2, 0), (-4, 1), (-6, 2), (-7, 2), (6, -1), (9, -1), (6, 0), (4, 0), (2, 0), (0, 0)]
        elif archetype == "blade_uppercut":
            shifts = [(-1, 1), (-2, 1), (-3, 2), (-4, 2), (4, -1), (6, -2), (4, -1), (3, 0), (1, 0), (0, 0)]
        else:
            shifts = [(-1, 0), (-2, 0), (-4, 1), (-5, 1), (5, 0), (7, 0), (5, 0), (3, 0), (1, 0), (0, 0)]
    else:
        if archetype == "spear_thrust":
            shifts = [(-2, 0), (-5, 0), (5, 0), (7, 0), (5, 0), (3, 0), (1, 0), (0, 0)]
        elif archetype in ("ranged_gun", "laser_aim", "laser_pulse"):
            shifts = [(0, 0), (1, 0), (-3, 0), (-4, 0), (-3, 0), (-2, 0), (-1, 0), (0, 0)]
        elif archetype == "ranged_bow":
            shifts = [(-1, 0), (-3, 0), (1, 0), (2, 0), (1, 0), (0, 0), (0, 0), (0, 0)]
        elif archetype == "blade_uppercut":
            shifts = [(-1, 1), (-3, 2), (4, -1), (5, -2), (4, -1), (2, 0), (1, 0), (0, 0)]
        elif archetype in ("ranged_throw", "breath_stream", "magic_orb", "cast"):
            shifts = [(-1, 0), (-2, 0), (-3, 0), (3, 0), (2, 0), (1, 0), (0, 0), (0, 0)]
        elif archetype in ("monster_bite", "bite"):
            shifts = [(-2, 1), (-5, 2), (6, -1), (8, -1), (5, 0), (3, 0), (1, 0), (0, 0)]
        else:
            shifts = [(-2, 0), (-4, 1), (4, 0), (6, 0), (4, 0), (2, 0), (1, 0), (0, 0)]

    frames: list[Image.Image] = []
    for i in range(n_frames):
        dx, dy = shifts[i]
        if peak_im is not None:
            if i < smear_idx:
                src_base = wind_im if wind_im is not None else base_im
                src_im = compose_action_1x.shift_sprite(src_base, max(-3, dx // 2), dy)
            elif i <= contact_idx + 1:
                src_im = compose_action_1x.shift_sprite(peak_im, max(-2, min(4, dx // 2 + 1)), dy)
            elif i == n_frames - 1:
                src_im = base_im.copy()
            else:
                src_im = compose_action_1x.shift_sprite(base_im, max(0, dx // 2), 0)
        else:
            src_im = compose_action_1x.shift_sprite(base_im, dx, dy)
        arr = np.asarray(src_im).copy()
        vfx = np.zeros_like(arr)
        draw_v4_vfx(vfx, vfx_phases[i], v4_arch, arr, accent_rgb, foot_y=foot_y, scale=scale, element=element, origin_rel=origin_rel)
        if i == smear_idx:
            draw_v6_motion_smear(vfx, archetype, arr, accent_rgb, foot_y=foot_y, scale=scale, origin_rel=origin_rel, is_contact=False)
        elif i == contact_idx:
            draw_v6_motion_smear(vfx, archetype, arr, accent_rgb, foot_y=foot_y, scale=scale, origin_rel=origin_rel, is_contact=True)
        alpha_over_hard(arr, vfx)
        frames.append(Image.fromarray(arr, "RGBA"))
    return frames, list(budget["durs"]), float(budget["fps"]), contact_idx


# ---------------------------------------------------------------------------
# 7. Atomic Publisher Wrapper (1 Base Raw Image -> Full 1x Unit + Migrated VFX)
# ---------------------------------------------------------------------------

def publish_rigged_unit_1x(
    unit_id: str,
    rig: SkeletonRig,
    action_styles: dict[str, tuple[str, tuple[int, int, int]]],
    logical_body_height: int,
    pivot: tuple[int, int] = (81, 101),
    canvas: tuple[int, int] = (162, 162),
    floating: bool = False,
    sway_amp: float = 1.0,
    arc_scale: float = 1.0,
) -> dict[str, Any]:
    """Compile all contract actions from SkeletonRig + migrate attached VFX + publish atomically."""
    unit_name = unit_id.split("/")[-1]
    (body_role, body_man), vfx_roles = build_batch_1x._discover_existing_contract(unit_id)
    stage_dir = build_batch_1x.WORK_ROOT / unit_name / "rig_v2"
    stage_dir.mkdir(parents=True, exist_ok=True)

    body_anims = []
    for existing_anim in body_man["animations"]:
        aname = existing_anim["name"]
        folder = build_batch_1x._resolve_folder_case(unit_id, aname)
        if aname == "idle":
            frames, durs, fps = bake_idle_house(rig, floating=floating, foot_lock_y=pivot[1], sway_amp=sway_amp)
            loop = True
        elif aname in ("run", "walk", "float", "move", "crawl", "fly"):
            frames, durs, fps = bake_run_house(rig, floating=(floating or aname in ("float", "fly")), foot_y=pivot[1])
            loop = True
        elif aname == "hit":
            frames, durs, fps = bake_hit_house(rig)
            loop = False
        elif aname == "death":
            frames, durs, fps = bake_death_house(rig, floating=floating)
            loop = False
        elif aname in action_styles:
            spec_a = action_styles[aname]
            st = spec_a[0]
            accent = spec_a[1]
            elem = spec_a[2] if len(spec_a) >= 3 else "arcane"
            orig_rel = spec_a[3] if len(spec_a) >= 4 else None
            frames, durs, fps = bake_v4_strike(
                rig,
                archetype=st,
                accent_rgb=accent,
                foot_y=pivot[1],
                scale=arc_scale,
                element=elem,
                origin_rel=orig_rel,
            )
            loop = bool(existing_anim["loop"])
        else:
            frames, durs, fps = bake_v4_strike(rig, archetype="blade_horizontal", accent_rgb=(220, 194, 134), foot_y=pivot[1], scale=arc_scale)
            loop = bool(existing_anim["loop"])

        body_anims.append({
            "name": aname,
            "folder": folder,
            "fps": fps,
            "loop": loop,
            "frames": build_batch_1x._save_seq(stage_dir / folder, frames, durs),
        })

    staged_roles: dict[str, Any] = {
        unit_id: {
            "canvas": list(canvas),
            "pivot": list(pivot),
            "logical_body_height": int(logical_body_height),
            "is_effect": False,
            "animations": body_anims,
        }
    }

    # Migrate all attached VFX idempotently from BACKUP_DIR to native 1x
    for v_role, v_man in vfx_roles:
        vid = v_role["id"]
        vname = v_role["name"]
        old_pd = float(v_man.get("pixel_density", 2))
        old_scene_off = v_man["scene"]["offset"]
        v_anims = []
        v_canvas = None
        v_pivot = None
        for va in v_man["animations"]:
            vaname = va["name"]
            vfolder = build_batch_1x._resolve_folder_case(vid, vaname)
            old_sz = va["frames"][0]["size"]
            div = 2 if old_pd >= 2.0 else 1
            v_canvas = [int(old_sz[0] // div), int(old_sz[1] // div)]
            v_pivot = [int(round(-old_scene_off[0] / div)), int(round(-old_scene_off[1] / div))]
            src_dir = build_batch_1x._vfx_source_dir(f"{vid}/{vfolder}")
            src_pngs = sorted(src_dir.glob("*.png"))
            v_frames, v_fps = migrate_vfx_1x.migrate_vfx_sequence(
                src_pngs,
                n_colors=14,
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

    return revise_pixel_1x.publish_unit_1x(unit_id, staged_roles, build_batch_1x.BACKUP_DIR)
