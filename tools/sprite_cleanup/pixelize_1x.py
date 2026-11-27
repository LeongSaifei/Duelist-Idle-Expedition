#!/usr/bin/env python3
"""Native 1x pixel-art downsampler & adaptive dark-fantasy palette quantizer.

Turns high-resolution transparent single-pose masters into crisp native 1x sprites
aligned to the #1-#26 benchmark standard:
- Grid-phase-aligned medoid cell sampling (no muddy BOX blending or 0.5px mixels)
- Per-character adaptive 14-22 color OKLab palette with accent/highlight preservation
- Palette locking across all actions of the same unit (zero cross-frame color flicker)
- Binary alpha (0/255), conservative orphan-speckle denoising, exact pivot placement
"""
from __future__ import annotations

import json
from pathlib import Path
from typing import Iterable, Sequence

import numpy as np
from PIL import Image

from cleanup import oklab, nearest


def extract_solid_bg_to_rgba(
    image: Image.Image,
    bg_tolerance: float = 34.0,
    defringe_px: int = 1,
) -> Image.Image:
    """Convert a JPG/opaque image on a uniform solid background (green/magenta/white/beige)
    into a clean transparent RGBA image using border flood-fill + chroma-spill defringe.
    If the image already has real transparent corners, returns it unchanged.
    """
    arr = np.asarray(image.convert("RGBA")).copy()
    h, w = arr.shape[:2]
    corners = np.array([arr[0, 0], arr[0, w - 1], arr[h - 1, 0], arr[h - 1, w - 1]])
    if np.mean(corners[:, 3]) < 128:
        return Image.fromarray(arr, "RGBA")

    # Estimate uniform background RGB from image border ring
    border = np.concatenate(
        [arr[0, :, :3], arr[h - 1, :, :3], arr[:, 0, :3], arr[:, w - 1, :3]], axis=0
    )
    bg_rgb = np.median(border, axis=0).astype(np.float32)

    rgb_f = arr[:, :, :3].astype(np.float32)
    dist = np.sqrt(np.sum((rgb_f - bg_rgb[None, None, :]) ** 2, axis=2))
    # Also detect pure chroma-key green/magenta spill even slightly inside tolerance
    is_green_key = (bg_rgb[1] > 180) and (bg_rgb[0] < 90) and (bg_rgb[2] < 90)
    is_magenta_key = (bg_rgb[0] > 180) and (bg_rgb[2] > 180) and (bg_rgb[1] < 90)

    cand = dist <= bg_tolerance
    if is_green_key:
        cand |= (rgb_f[:, :, 1] - np.maximum(rgb_f[:, :, 0], rgb_f[:, :, 2])) > 55.0
    elif is_magenta_key:
        cand |= (np.minimum(rgb_f[:, :, 0], rgb_f[:, :, 2]) - rgb_f[:, :, 1]) > 55.0

    # Flood-fill from all 4 borders so enclosed white/light armor pixels (e.g. Crusader white tabard!)
    # are NEVER mistakenly punched out!
    bg_mask = np.zeros((h, w), dtype=bool)
    stack: list[tuple[int, int]] = []
    for x in range(w):
        if cand[0, x] and not bg_mask[0, x]:
            bg_mask[0, x] = True
            stack.append((0, x))
        if cand[h - 1, x] and not bg_mask[h - 1, x]:
            bg_mask[h - 1, x] = True
            stack.append((h - 1, x))
    for y in range(h):
        if cand[y, 0] and not bg_mask[y, 0]:
            bg_mask[y, 0] = True
            stack.append((y, 0))
        if cand[y, w - 1] and not bg_mask[y, w - 1]:
            bg_mask[y, w - 1] = True
            stack.append((y, w - 1))

    while stack:
        cy, cx = stack.pop()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg_mask[ny, nx] and cand[ny, nx]:
                bg_mask[ny, nx] = True
                stack.append((ny, nx))

    # Also remove enclosed chroma-key green/magenta holes (e.g., gap between legs & scythes!)
    if is_green_key or is_magenta_key:
        bg_mask |= cand

    # Defringe 1px JPEG compression halo adjacent to background
    if defringe_px > 0:
        padded = np.pad(bg_mask, 1, constant_values=True)
        adj_bg = (
            padded[:-2, 1:-1]
            | padded[2:, 1:-1]
            | padded[1:-1, :-2]
            | padded[1:-1, 2:]
        )
        fringe = (~bg_mask) & adj_bg & (dist <= bg_tolerance * 1.9)
        if is_green_key:
            fringe |= (~bg_mask) & adj_bg & ((rgb_f[:, :, 1] - np.maximum(rgb_f[:, :, 0], rgb_f[:, :, 2])) > 25.0)
        elif is_magenta_key:
            fringe |= (~bg_mask) & adj_bg & ((np.minimum(rgb_f[:, :, 0], rgb_f[:, :, 2]) - rgb_f[:, :, 1]) > 25.0)
        bg_mask |= fringe

    arr[bg_mask] = 0
    arr[~bg_mask, 3] = 255
    return Image.fromarray(arr, "RGBA")


def defringe_alpha(rgba: np.ndarray, alpha_cutoff: int = 96) -> np.ndarray:
    """Zero out semi-transparent halo fringe and keep crisp solid foreground."""
    out = rgba.copy()
    mask = out[:, :, 3] >= alpha_cutoff
    out[~mask] = 0
    out[mask, 3] = 255
    return out


def remove_alpha_dust(rgba: np.ndarray, min_component_pixels: int = 4) -> np.ndarray:
    """Remove tiny disconnected 1-3px alpha dust specks while keeping main body."""
    out = rgba.copy()
    mask = out[:, :, 3] > 0
    h, w = mask.shape
    if not mask.any():
        return out
    visited = np.zeros((h, w), dtype=bool)
    components = []
    ys_all, xs_all = np.where(mask)
    for y0, x0 in zip(ys_all, xs_all):
        if visited[y0, x0]:
            continue
        stack = [(int(y0), int(x0))]
        visited[y0, x0] = True
        comp = []
        while stack:
            cy, cx = stack.pop()
            comp.append((cy, cx))
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    if mask[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        stack.append((ny, nx))
        components.append(comp)
    if not components:
        return out
    largest = max(len(c) for c in components)
    threshold = min(min_component_pixels, max(1, largest // 4))
    for comp in components:
        if len(comp) < threshold:
            for cy, cx in comp:
                out[cy, cx] = 0
    return out


def _sample_grid(
    rgba: np.ndarray,
    out_w: int,
    out_h: int,
    phase_x: float,
    phase_y: float,
    alpha_coverage: float = 0.42,
) -> tuple[np.ndarray, float]:
    """Sample source RGBA onto an (out_h, out_w) 1x grid using cell medoid RGB."""
    src_h, src_w = rgba.shape[:2]
    step_x = src_w / float(out_w)
    step_y = src_h / float(out_h)
    out = np.zeros((out_h, out_w, 4), dtype=np.uint8)
    total_var = 0.0
    var_count = 0

    for oy in range(out_h):
        y0 = max(0, int(np.floor((oy + phase_y - 0.5) * step_y)))
        y1 = min(src_h, int(np.ceil((oy + phase_y + 0.5) * step_y)))
        if y1 <= y0:
            y1 = min(src_h, y0 + 1)
        for ox in range(out_w):
            x0 = max(0, int(np.floor((ox + phase_x - 0.5) * step_x)))
            x1 = min(src_w, int(np.ceil((ox + phase_x + 0.5) * step_x)))
            if x1 <= x0:
                x1 = min(src_w, x0 + 1)
            cell = rgba[y0:y1, x0:x1]
            alpha = cell[:, :, 3]
            opaque = alpha >= 128
            cov = float(np.mean(opaque))
            if cov < alpha_coverage:
                continue
            pixels = cell[opaque][:, :3]
            if len(pixels) == 1:
                out[oy, ox, :3] = pixels[0]
                out[oy, ox, 3] = 255
                continue
            # Use trimmed median to pick actual source medoid pixel (prevents muddy blends)
            med = np.median(pixels, axis=0)
            dists = np.sum((pixels.astype(np.float32) - med[None, :]) ** 2, axis=1)
            best_idx = int(np.argmin(dists))
            out[oy, ox, :3] = pixels[best_idx]
            out[oy, ox, 3] = 255
            total_var += float(np.mean(dists))
            var_count += 1
    score = total_var / max(1, var_count)
    return out, score


def downsample_to_1x(
    image: Image.Image,
    target_height: int,
    source_body_span: tuple[int, int] | None = None,
    alpha_cutoff: int = 96,
    alpha_coverage: float = 0.42,
    search_phase: bool = True,
    bg_tolerance: float = 34.0,
) -> tuple[np.ndarray, dict]:
    """Phase-aligned medoid downsample so logical height matches target_height."""
    rgba_im = extract_solid_bg_to_rgba(image, bg_tolerance=bg_tolerance)
    rgba = defringe_alpha(np.asarray(rgba_im.convert("RGBA")), alpha_cutoff=alpha_cutoff)
    mask = rgba[:, :, 3] > 0
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return np.zeros((1, 1, 4), dtype=np.uint8), {"scale": 1.0, "src_bbox": [0, 0, 0, 0]}

    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    crop = rgba[y0:y1, x0:x1]
    crop_h, crop_w = crop.shape[:2]

    if source_body_span is not None:
        span_h = max(1, int(source_body_span[1] - source_body_span[0]))
    else:
        span_h = crop_h

    scale = float(target_height) / float(span_h)
    out_h = max(1, int(round(crop_h * scale)))
    out_w = max(1, int(round(crop_w * scale)))

    best_grid = None
    best_score = float("inf")
    best_phase = (0.5, 0.5)
    phases = [0.25, 0.5, 0.75] if search_phase else [0.5]
    for py in phases:
        for px in phases:
            grid, score = _sample_grid(crop, out_w, out_h, px, py, alpha_coverage=alpha_coverage)
            if score < best_score:
                best_score = score
                best_grid = grid
                best_phase = (px, py)

    best_grid = remove_alpha_dust(best_grid, min_component_pixels=3)
    meta = {
        "scale": scale,
        "src_bbox": [x0, y0, x1, y1],
        "out_size": [int(best_grid.shape[1]), int(best_grid.shape[0])],
        "phase": list(best_phase),
    }
    return best_grid, meta


def extract_adaptive_palette(
    rgba_images: Sequence[np.ndarray],
    n_colors: int = 18,
    accent_boost: float = 2.5,
) -> np.ndarray:
    """Extract a crisp 14-22 color dark-fantasy palette in OKLab with highlight/accent protection."""
    all_rgb = []
    for arr in rgba_images:
        mask = arr[:, :, 3] > 127
        if mask.any():
            all_rgb.append(arr[mask][:, :3])
    if not all_rgb:
        return np.array([[24, 22, 30]], dtype=np.uint8)

    pixels = np.concatenate(all_rgb, axis=0)
    unique_rgb, counts = np.unique(pixels, axis=0, return_counts=True)
    if len(unique_rgb) <= n_colors:
        return unique_rgb.astype(np.uint8)

    labs = oklab(unique_rgb)
    # Boost weight of high-chroma and bright specular accents so eyes/blades/runes keep crisp colors
    chroma = np.sqrt(labs[:, 1] ** 2 + labs[:, 2] ** 2)
    lightness = labs[:, 0]
    salience = 1.0 + accent_boost * (
        np.clip((chroma - 0.08) * 5.0, 0.0, 1.5)
        + np.clip((lightness - 0.72) * 3.0, 0.0, 1.2)
    )
    weights = counts.astype(np.float64) * salience

    # Deterministic weighted k-means++ initialization in OKLab
    k = min(n_colors, len(unique_rgb))
    chosen = [int(np.argmax(weights))]
    dist2 = np.sum((labs - labs[chosen[0]]) ** 2, axis=1)
    for _ in range(k - 1):
        scores = dist2 * np.sqrt(weights)
        scores[chosen] = -1.0
        nxt = int(np.argmax(scores))
        if scores[nxt] <= 1e-12:
            break
        chosen.append(nxt)
        d_new = np.sum((labs - labs[nxt]) ** 2, axis=1)
        dist2 = np.minimum(dist2, d_new)

    centers = labs[chosen].copy()
    # Weighted Lloyd refinement
    for _ in range(15):
        dmat = np.sum((labs[:, None, :] - centers[None, :, :]) ** 2, axis=2)
        assign = np.argmin(dmat, axis=1)
        new_centers = centers.copy()
        for ci in range(len(centers)):
            members = assign == ci
            if np.any(members):
                w_m = weights[members]
                new_centers[ci] = np.sum(labs[members] * w_m[:, None], axis=0) / np.sum(w_m)
        if np.allclose(centers, new_centers, atol=1e-5):
            break
        centers = new_centers

    # Snap each center to its nearest real source pixel (medoid) to keep pure crisp pigments
    final_rgb = []
    seen = set()
    for ci in range(len(centers)):
        d_c = np.sum((labs - centers[ci]) ** 2, axis=1)
        idx = int(np.argmin(d_c))
        rgb_t = tuple(int(v) for v in unique_rgb[idx])
        if rgb_t not in seen:
            seen.add(rgb_t)
            final_rgb.append(rgb_t)
    # Sort by luminance ascending for readable palette inspection
    final_arr = np.array(final_rgb, dtype=np.uint8)
    lum = 0.299 * final_arr[:, 0] + 0.587 * final_arr[:, 1] + 0.114 * final_arr[:, 2]
    return final_arr[np.argsort(lum)]


def quantize_and_denoise_1x(
    rgba: np.ndarray,
    palette: np.ndarray,
    passes: int = 2,
    max_color_dist: float = 0.14,
) -> np.ndarray:
    """Map opaque pixels to locked palette and clean isolated 1px speckles."""
    out = rgba.copy()
    mask = out[:, :, 3] >= 128
    out[~mask] = 0
    out[mask, 3] = 255
    if not mask.any():
        return out

    pal_lab = oklab(palette)
    unique_rgb, inv = np.unique(out[:, :, :3][mask], axis=0, return_inverse=True)
    ids = np.full(mask.shape, -1, dtype=np.int16)
    ids[mask] = nearest(unique_rgb, pal_lab)[inv]

    pal_dist = np.sqrt(np.sum((pal_lab[:, None, :] - pal_lab[None, :, :]) ** 2, axis=2))
    h, w = mask.shape
    for _ in range(passes):
        padded_id = np.pad(ids, 1, constant_values=-1)
        padded_m = np.pad(mask, 1, constant_values=False)
        counts = np.zeros((len(palette), h, w), dtype=np.uint8)
        opaque_n = np.zeros((h, w), dtype=np.uint8)
        for dy in range(3):
            for dx in range(3):
                if dy == 1 and dx == 1:
                    continue
                nb = padded_id[dy : dy + h, dx : dx + w]
                vm = padded_m[dy : dy + h, dx : dx + w]
                opaque_n += vm
                for c in range(len(palette)):
                    counts[c] += vm & (nb == c)
        safe_ids = np.where(mask, ids, 0)
        own = np.take_along_axis(counts, safe_ids[None], axis=0)[0]
        best_c = np.argmax(counts, axis=0)
        best_n = np.take_along_axis(counts, best_c[None], axis=0)[0]
        # Only replace isolated interior speckles (own == 0, strong majority >= 5, close in OKLab)
        # Protects 1px eyes, thin weapon edges, and silhouettes!
        dist_to_best = pal_dist[safe_ids, best_c]
        replace = mask & (opaque_n >= 6) & (own == 0) & (best_n >= 5) & (dist_to_best <= max_color_dist)
        ids[replace] = best_c[replace]

    out[:, :, :3][mask] = palette[ids[mask]]
    return out


def place_on_canvas(
    rgba_1x: np.ndarray,
    canvas: tuple[int, int] = (162, 162),
    pivot: tuple[int, int] = (81, 101),
    offset: tuple[int, int] = (0, 0),
    anchor_mode: str = "foot_center",
    explicit_foot_x: int | None = None,
) -> np.ndarray:
    """Place a cropped 1x sprite onto a fixed logical canvas anchored at pivot."""
    cw, ch = canvas
    px, py = pivot
    ox, oy = offset
    out = np.zeros((ch, cw, 4), dtype=np.uint8)
    mask = rgba_1x[:, :, 3] > 0
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return out

    sh, sw = rgba_1x.shape[:2]
    y_foot = int(ys.max())
    if explicit_foot_x is not None:
        x_anchor = int(explicit_foot_x)
    elif anchor_mode == "foot_center":
        foot_band = ys >= max(int(ys.min()), y_foot - max(2, int(0.12 * (y_foot - int(ys.min())))))
        x_anchor = int(round(float(np.mean(xs[foot_band]))))
    elif anchor_mode == "bbox_center":
        x_anchor = int(round((int(xs.min()) + int(xs.max())) / 2.0))
    else:
        x_anchor = sw // 2

    # Bottom-most opaque pixel lands at pivot_y + oy (matching #1-#26 ground line)
    dst_x0 = px + ox - x_anchor
    dst_y0 = py + oy - y_foot

    # Clip cleanly into canvas bounds
    sx0 = max(0, -dst_x0)
    sy0 = max(0, -dst_y0)
    dx0 = max(0, dst_x0)
    dy0 = max(0, dst_y0)
    copy_w = min(sw - sx0, cw - dx0)
    copy_h = min(sh - sy0, ch - dy0)
    if copy_w > 0 and copy_h > 0:
        out[dy0 : dy0 + copy_h, dx0 : dx0 + copy_w] = rgba_1x[sy0 : sy0 + copy_h, sx0 : sx0 + copy_w]
    return out


def palette_to_hex(palette: np.ndarray) -> list[str]:
    return [f"{int(r):02x}{int(g):02x}{int(b):02x}" for r, g, b in palette]


def hex_to_palette(hex_colors: Iterable[str]) -> np.ndarray:
    return np.array([tuple(bytes.fromhex(h.lstrip("#"))) for h in hex_colors], dtype=np.uint8)


def pixelize_master_to_canvas(
    master_path: Path,
    target_height: int,
    canvas: tuple[int, int] = (162, 162),
    pivot: tuple[int, int] = (81, 101),
    offset: tuple[int, int] = (0, 0),
    locked_palette: np.ndarray | None = None,
    n_colors: int = 18,
    source_body_span: tuple[int, int] | None = None,
    anchor_mode: str = "foot_center",
) -> tuple[Image.Image, np.ndarray, dict]:
    """Full end-to-end 1x pixelization of one transparent master PNG."""
    with Image.open(master_path) as raw:
        grid, meta = downsample_to_1x(raw, target_height=target_height, source_body_span=source_body_span)
    palette = locked_palette if locked_palette is not None else extract_adaptive_palette([grid], n_colors=n_colors)
    clean = quantize_and_denoise_1x(grid, palette, passes=2)
    placed = place_on_canvas(clean, canvas=canvas, pivot=pivot, offset=offset, anchor_mode=anchor_mode)
    meta["palette"] = palette_to_hex(palette)
    return Image.fromarray(placed, "RGBA"), palette, meta
