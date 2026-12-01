import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
import unittest
from PIL import Image
from grade_hd import preserve_alpha


class ToneAlphaTests(unittest.TestCase):
    def test_fractional_alpha_is_preserved_exactly(self):
        original = Image.new('RGBA', (4, 1))
        for x, alpha in enumerate([0, 1, 127, 255]):
            original.putpixel((x, 0), (12, 30, 50, alpha))
        result = preserve_alpha(original, Image.new('RGBA', original.size, (80, 90, 70, 200)))
        self.assertEqual(result.getchannel('A').tobytes(), original.getchannel('A').tobytes())
        self.assertEqual(result.getpixel((2, 0)), (80, 90, 70, 127))

    def test_glow_does_not_leave_rgb_or_alpha_in_transparent_padding(self):
        original = Image.new('RGBA', (3, 3), (30, 20, 10, 0))
        result = preserve_alpha(original, Image.new('RGBA', (3, 3), (200, 180, 100, 100)))
        self.assertEqual(result.tobytes(), original.tobytes())

    def test_original_and_filter_inputs_are_not_modified(self):
        original = Image.new('RGBA', (3, 3), (20, 30, 40, 128))
        filtered = Image.new('RGBA', (3, 3), (50, 60, 70, 255))
        a, b = original.tobytes(), filtered.tobytes()
        preserve_alpha(original, filtered)
        self.assertEqual(a, original.tobytes())
        self.assertEqual(b, filtered.tobytes())

    def test_canvas_change_is_rejected(self):
        with self.assertRaises(ValueError):
            preserve_alpha(Image.new('RGBA', (3, 3)), Image.new('RGBA', (4, 3)))


if __name__ == '__main__':
    unittest.main()
