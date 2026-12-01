#!/usr/bin/env python3
"""Unit tests for the native 1x pixelize, idle synthesizer, action composer, and VFX migrator."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import compose_action_1x
import migrate_vfx_1x
import pixelize_1x
import synth_idle_1x


def _make_synthetic_hero_1x() -> Image.Image:
    """Create a 162x162 1x test warrior sprite with feet anchored at y=101."""
    arr = np.zeros((162, 162, 4), dtype=np.uint8)
    # Boots / shins (y=86..101)
    arr[86:102, 75:79] = [42, 34, 48, 255]
    arr[86:102, 83:87] = [42, 34, 48, 255]
    # Torso armor (y=64..86)
    arr[64:86, 73:89] = [88, 102, 128, 255]
    arr[66:80, 76:86] = [140, 160, 188, 255]
    # Cape on left (y=68..94)
    arr[68:95, 67:74] = [110, 38, 52, 255]
    # Head (y=52..64)
    arr[52:64, 76:86] = [215, 180, 152, 255]
    # Eye highlight
    arr[56:58, 82:84] = [245, 240, 210, 255]
    return Image.fromarray(arr, "RGBA")


class TestPixel1xPipeline(unittest.TestCase):
    def test_downsample_and_palette_lock(self):
        # Upscale synthetic hero 8x to simulate a high-res master
        hero_1x = _make_synthetic_hero_1x()
        arr = np.asarray(hero_1x)
        ys, xs = np.where(arr[:, :, 3] > 0)
        crop = hero_1x.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        hi = crop.resize((crop.width * 8, crop.height * 8), Image.Resampling.NEAREST)

        grid, meta = pixelize_1x.downsample_to_1x(hi, target_height=50)
        self.assertEqual(grid.shape[0], 50)
        pal = pixelize_1x.extract_adaptive_palette([grid], n_colors=18)
        self.assertLessEqual(len(pal), 18)
        clean = pixelize_1x.quantize_and_denoise_1x(grid, pal)
        # Strict binary alpha
        alpha = clean[:, :, 3]
        self.assertTrue(np.all((alpha == 0) | (alpha == 255)))
        placed = pixelize_1x.place_on_canvas(clean, canvas=(162, 162), pivot=(81, 101))
        py_ys, _ = np.where(placed[:, :, 3] > 0)
        self.assertEqual(int(py_ys.max()), 101)

    def test_synth_idle_grounded_zero_foot_drift(self):
        hero = _make_synthetic_hero_1x()
        frames, cfg = synth_idle_1x.synthesize_idle_frames(hero)
        self.assertEqual(len(frames), 8)
        foot_ys = []
        churns = []
        arrays = [np.asarray(f) for f in frames]
        for a in arrays:
            ys, _ = np.where(a[:, :, 3] > 0)
            foot_ys.append(int(ys.max()))
            # Binary alpha strictly preserved
            self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))
        self.assertEqual(max(foot_ys) - min(foot_ys), 0)
        for i in range(len(arrays)):
            a1, a2 = arrays[i], arrays[(i + 1) % len(arrays)]
            m1, m2 = a1[:, :, 3] > 0, a2[:, :, 3] > 0
            union = int(np.sum(m1 | m2))
            diff = (m1 != m2) | (m1 & m2 & np.any(a1[:, :, :3] != a2[:, :, :3], axis=2))
            churns.append(float(np.sum(diff)) / union)
        self.assertLess(float(np.mean(churns)), 0.30)

    def test_synth_hit_and_slash_arc(self):
        hero = _make_synthetic_hero_1x()
        frames, durs, fps = compose_action_1x.synthesize_hit_frames(hero)
        self.assertEqual(len(frames), 4)
        self.assertEqual(len(durs), 4)
        self.assertGreaterEqual(fps, 8.0)
        self.assertLessEqual(fps, 14.0)

        slashed = compose_action_1x.draw_pixel_slash_arc(
            hero, center=(84, 74), radius_x=24, radius_y=20,
            start_deg=-110, end_deg=45, thickness=4.5,
            outer_hex="3878a8", inner_hex="b8e8ff", tip_hex="ffffff"
        )
        s_arr = np.asarray(slashed)
        self.assertTrue(np.all((s_arr[:, :, 3] == 0) | (s_arr[:, :, 3] == 255)))
        self.assertGreater(int(np.sum(s_arr[:, :, 3] > 0)), int(np.sum(np.asarray(hero)[:, :, 3] > 0)))

    def test_migrate_vfx_preserves_blank_terminal(self):
        import tempfile
        with tempfile.TemporaryDirectory() as td:
            p0 = Path(td) / "000.png"
            p1 = Path(td) / "001.png"
            im0 = np.zeros((200, 200, 4), dtype=np.uint8)
            im0[80:120, 80:120] = [255, 220, 120, 255]
            Image.fromarray(im0, "RGBA").save(p0)
            Image.fromarray(np.zeros((200, 200, 4), dtype=np.uint8), "RGBA").save(p1)
            out, fps = migrate_vfx_1x.migrate_vfx_sequence([p0, p1], old_fps=30.0)
            self.assertEqual(out[0].size, (100, 100))
            self.assertEqual(out[1].size, (100, 100))
            self.assertEqual(int(np.sum(np.asarray(out[1])[:, :, 3] > 0)), 0)
            self.assertLessEqual(fps, 14.0)


if __name__ == "__main__":
    unittest.main()
