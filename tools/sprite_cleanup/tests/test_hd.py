import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
import unittest
from PIL import Image
from build_hd import render_pose, role_processing


class HDExportTests(unittest.TestCase):
    def test_role_style_survives_a_mixed_style_rebuild(self):
        defaults = {'palette': ['000000']*24, 'character_colors':24}
        self.assertEqual(role_processing(defaults, {}), defaults)
        authored = role_processing(defaults, {'processing': {
            'character_colors':18, 'alpha_mode':'binary', 'alpha_threshold':128}})
        self.assertEqual(authored['character_colors'],18)
        self.assertEqual(authored['alpha_threshold'],128)
        self.assertEqual(defaults['character_colors'],24)
        for overrides in [{'palette': []}, {'character_colors':25}, {'alpha_threshold':0}]:
            with self.assertRaises(ValueError):
                role_processing(defaults, {'processing':overrides})
    def frame(self, **kwargs):
        return dict(scale=0.25, source_anchor=[0, 0], offset=[0, 0], **kwargs)

    def test_area_reduction_averages_details_instead_of_selecting_one_pixel(self):
        image = Image.new('RGBA', (8, 8))
        for y in range(8):
            for x in range(8):
                value = 255 if (x+y) % 2 else 0
                image.putpixel((x, y), (value, value, value, 255))
        result = render_pose(image, self.frame(), (4, 4), (0, 0))
        self.assertIn(result.getpixel((0, 0))[0], [127, 128])
        self.assertNotEqual(result.tobytes(), image.resize((4, 4), Image.Resampling.NEAREST).tobytes())

    def test_logical_offset_is_doubled_with_the_anchor(self):
        image = Image.new('RGBA', (8, 8))
        image.putpixel((4, 4), (255, 0, 0, 255))
        frame = dict(scale=0.5, source_anchor=[4, 4], offset=[1, -1])
        result = render_pose(image, frame, (16, 16), (8, 8))
        self.assertEqual(result.getchannel('A').getbbox(), (10, 6, 11, 7))

    def test_overflow_is_rejected_instead_of_auto_fitting(self):
        image = Image.new('RGBA', (8, 8), 'white')
        frame = self.frame()
        frame['offset'] = [10, 0]
        with self.assertRaises(ValueError):
            render_pose(image, frame, (4, 4), (0, 0))

    def test_empty_frame_preserves_fixed_canvas(self):
        result = render_pose(Image.new('RGBA', (8, 8)), self.frame(), (12, 16), (0, 0))
        self.assertEqual(result.size, (12, 16))
        self.assertIsNone(result.getchannel('A').getbbox())

    def test_binary_profile_ignores_only_subthreshold_overflow(self):
        image = Image.new('RGBA', (16, 16))
        image.putpixel((8, 8), (100, 80, 60, 255))
        image.putpixel((0, 0), (100, 80, 60, 1))
        frame = dict(scale=0.5, source_anchor=[8, 8], offset=[0, 0])
        with self.assertRaises(ValueError):
            render_pose(image, frame, (8, 8), (2, 2))
        result = render_pose(image, frame, (8, 8), (2, 2), 128)
        self.assertEqual(result.getchannel('A').getbbox(), (2, 2, 3, 3))
        image.putpixel((0, 0), (100, 80, 60, 255))
        with self.assertRaises(ValueError):
            render_pose(image, frame, (8, 8), (2, 2), 128)

    def test_render_is_deterministic(self):
        image = Image.new('RGBA', (8, 8), (80, 110, 60, 128))
        a = render_pose(image, self.frame(), (4, 4), (0, 0))
        b = render_pose(image, self.frame(), (4, 4), (0, 0))
        self.assertEqual(a.tobytes(), b.tobytes())


if __name__ == '__main__':
    unittest.main()
