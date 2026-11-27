#!/usr/bin/env python3
"""Migrate legacy 2x attached VFX frames cleanly to native 1x pixel art.

- Downsamples 2x VFX frames onto an exact 1x logical grid with binary alpha
- Removes 1px speckle noise while protecting crisp emissive cores
- Normalizes abnormal FPS (e.g. 30 FPS -> 10-12 FPS) and preserves terminal blank holds
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

from pixelize_1x import defringe_alpha, remove_alpha_dust, extract_adaptive_palette, quantize_and_denoise_1x


def downsample_vfx_frame_2x_to_1x(image: Image.Image) -> np.ndarray:
    """Convert a 2x VFX PNG (e.g. 324x324 or 200x200) to exact 1x logical canvas (162x162 or 100x100)."""
    arr = defringe_alpha(np.asarray(image.convert("RGBA")), alpha_cutoff=96)
    h, w = arr.shape[:2]
    oh, ow = max(1, h // 2), max(1, w // 2)
    out = np.zeros((oh, ow, 4), dtype=np.uint8)
    for oy in range(oh):
        for ox in range(ow):
            block = arr[oy * 2 : oy * 2 + 2, ox * 2 : ox * 2 + 2]
            opaque = block[:, :, 3] >= 128
            n_op = int(np.sum(opaque))
            if n_op < 2:
                continue
            pix = block[opaque][:, :3]
            # For glowing VFX, preserve brightest crisp pixel in 2x2 block if high-luminance core
            lum = 0.299 * pix[:, 0] + 0.587 * pix[:, 1] + 0.114 * pix[:, 2]
            if float(np.max(lum)) >= 195.0:
                chosen = pix[int(np.argmax(lum))]
            else:
                med = np.median(pix, axis=0)
                dists = np.sum((pix.astype(np.float32) - med[None, :]) ** 2, axis=1)
                chosen = pix[int(np.argmin(dists))]
            out[oy, ox, :3] = chosen
            out[oy, ox, 3] = 255
    return remove_alpha_dust(out, min_component_pixels=2)


def migrate_vfx_sequence(
    source_paths: list[Path],
    n_colors: int = 16,
    target_fps: float | None = None,
    old_fps: float = 10.0,
) -> tuple[list[Image.Image], float]:
    """Migrate a full VFX action sequence from 2x to clean 1x with shared palette."""
    grids = []
    for p in source_paths:
        with Image.open(p) as im:
            arr = np.asarray(im.convert("RGBA"))
            if not np.any(arr[:, :, 3] > 0):
                # Preserve intentional transparent terminal frames verbatim at 1x canvas
                h, w = arr.shape[:2]
                grids.append(np.zeros((max(1, h // 2), max(1, w // 2), 4), dtype=np.uint8))
            else:
                grids.append(downsample_vfx_frame_2x_to_1x(im))

    non_empty = [g for g in grids if np.any(g[:, :, 3] > 0)]
    palette = extract_adaptive_palette(non_empty, n_colors=n_colors, accent_boost=3.0) if non_empty else np.array([[255, 255, 255]], dtype=np.uint8)
    cleaned = [
        Image.fromarray(quantize_and_denoise_1x(g, palette, passes=1) if np.any(g[:, :, 3] > 0) else g, "RGBA")
        for g in grids
    ]
    fps = float(target_fps) if target_fps is not None else min(14.0, max(8.0, float(old_fps)))
    return cleaned, fps
