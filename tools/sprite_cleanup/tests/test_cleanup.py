import json
from pathlib import Path
import sys
import unittest

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import cleanup


class CleanupTests(unittest.TestCase):
    def setUp(self):
        self.config = json.loads(cleanup.STYLE.read_text())
        self.palette = np.array([[40, 46, 49], [55, 61, 65], [230, 225, 210]], dtype=np.uint8)

    def test_transparent_image_is_exact(self):
        image = Image.new("RGBA", (8, 8), (79, 22, 30, 0))
        after, count = cleanup.clean_frame(image, self.palette, self.config)
        self.assertEqual(after.tobytes(), image.tobytes())
        self.assertEqual(count, 0)

    def test_alpha_and_shape_are_exact(self):
        rng = np.random.default_rng(18)
        raw = rng.integers(0, 256, (15, 20, 4), dtype=np.uint8)
        after, _ = cleanup.clean_frame(Image.fromarray(raw), self.palette, self.config)
        self.assertTrue(np.array_equal(np.asarray(after)[:, :, 3], raw[:, :, 3]))
        self.assertEqual(after.size, (20, 15))

    def test_opt_in_binary_alpha_removes_edge_dust_without_moving_pixels(self):
        image = Image.new("RGBA", (7, 1))
        alphas = [0, 1, 64, 127, 128, 200, 255]
        for x, alpha in enumerate(alphas):
            image.putpixel((x, 0), (*self.palette[0], alpha))
        config = dict(self.config, alpha_mode="binary", alpha_threshold=128)
        after, _ = cleanup.clean_frame(image, self.palette, config)
        self.assertEqual(after.size, image.size)
        self.assertEqual(list(after.getchannel("A").get_flattened_data()), [0, 0, 0, 0, 255, 255, 255])
        self.assertEqual(after.getchannel("A").getbbox(), (4, 0, 7, 1))
        self.assertEqual(after.getpixel((3, 0)), (0, 0, 0, 0))

    def test_binary_alpha_palette_ignores_transparent_edge_colors(self):
        image = Image.new("RGBA", (10, 1), (*self.palette[2], 12))
        image.putpixel((9, 0), (*self.palette[0], 255))
        labs = cleanup.oklab(self.palette)
        strict = cleanup.palette_histogram(image, labs, alpha_threshold=128)
        legacy = cleanup.palette_histogram(image, labs)
        self.assertEqual(strict.tolist(), [1, 0, 0])
        self.assertEqual(legacy.tolist(), [1, 0, 9])

    def test_outputs_use_only_selected_palette(self):
        raw = np.random.default_rng(1).integers(0, 256, (20, 20, 4), dtype=np.uint8)
        raw[:, :, 3] = 255
        after, _ = cleanup.clean_frame(Image.fromarray(raw), self.palette, self.config)
        self.assertTrue(set(after.convert("RGB").get_flattened_data()).issubset(set(map(tuple, self.palette))))

    def test_low_contrast_internal_speck_is_merged(self):
        image = Image.new("RGBA", (9, 9), (*self.palette[0], 255))
        image.putpixel((4, 4), (*self.palette[1], 255))
        after, _ = cleanup.clean_frame(image, self.palette, self.config)
        self.assertEqual(after.getpixel((4, 4)), image.getpixel((0, 0)))

    def test_high_contrast_eye_is_preserved(self):
        image = Image.new("RGBA", (9, 9), (*self.palette[0], 255))
        image.putpixel((4, 4), (*self.palette[2], 255))
        after, _ = cleanup.clean_frame(image, self.palette, self.config)
        self.assertEqual(after.getpixel((4, 4)), image.getpixel((4, 4)))

    def test_thin_silhouette_is_preserved(self):
        image = Image.new("RGBA", (10, 10))
        for x in range(1, 9):
            image.putpixel((x, x), (*self.palette[x % 2], 255))
        after, _ = cleanup.clean_frame(image, self.palette, self.config)
        self.assertEqual(after.tobytes(), image.tobytes())

    def test_sheet_frames_do_not_influence_each_other(self):
        raw = np.random.default_rng(25).integers(0, 256, (8, 16, 4), dtype=np.uint8)
        raw[:, :, 3] = 255
        image = Image.fromarray(raw)
        sheet, _ = cleanup.process_image(image, self.palette, self.config, (8, 8))
        for x in [0, 8]:
            single, _ = cleanup.clean_frame(image.crop((x, 0, x + 8, 8)), self.palette, self.config)
            self.assertEqual(single.tobytes(), sheet.crop((x, 0, x + 8, 8)).tobytes())

    def test_palette_covers_rare_accent(self):
        hist = np.array([10000, 0, 1])
        self.assertEqual(cleanup.choose_palette(hist, cleanup.oklab(self.palette), 2), [0, 2])

    def test_deterministic(self):
        image = Image.fromarray(np.random.default_rng(10).integers(0, 256, (16, 16, 4), dtype=np.uint8))
        first, _ = cleanup.clean_frame(image, self.palette, self.config)
        second, _ = cleanup.clean_frame(image, self.palette, self.config)
        self.assertEqual(first.tobytes(), second.tobytes())


if __name__ == "__main__":
    unittest.main()
