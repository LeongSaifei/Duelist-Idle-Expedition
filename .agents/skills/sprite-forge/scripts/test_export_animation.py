"""Isolated geometry/resource checks; no generated character assets are modified."""
import copy
import json
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

from export_animation import export


class FixedFrameExportTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.raw = self.root / 'raw'
        self.raw.mkdir()
        for name, rect, size in (
            ('idle', (90, 60, 109, 159), (200, 200)),
            ('crouch', (90, 100, 129, 159), (200, 200)),
            ('zoom', (180, 120, 219, 319), (400, 400)),
        ):
            image = Image.new('RGBA', size)
            ImageDraw.Draw(image).rectangle(rect, fill=(80, 100, 160, 255))
            image.save(self.raw / f'{name}.png')
        self.config = {
            'schema_version': 1, 'unit_name': 'TestUnit', 'canvas': [162, 162],
            'pivot': [81, 101],
            'scale_reference': {'source': 'raw/idle.png', 'body_height_px': 100,
                                'target_height_px': 50},
            'animations': {
                'Idle': {'fps': 6, 'loop': True, 'frames': [
                    {'source': 'raw/idle.png', 'anchor': [100, 160], 'duration': 2}]},
                'Crouch': {'fps': 8, 'loop': False, 'frames': [
                    {'source': 'raw/crouch.png', 'anchor': [100, 160]}]},
                'Jump': {'fps': 8, 'loop': False, 'frames': [
                    {'source': 'raw/idle.png', 'anchor': [100, 160], 'offset': [0, -8]}]},
                'Zoom': {'fps': 8, 'loop': False, 'frames': [
                    {'source': 'raw/zoom.png', 'anchor': [200, 320], 'source_pixel_ratio': 2}]},
            },
        }
        self.manifest = self.root / 'animation.json'
        self.sprites = self.root / 'assets/sprites/TestUnit'
        self.anim = self.root / 'assets/animations/TestUnit'

    def run_export(self, dry_run=False):
        self.manifest.write_text(json.dumps(self.config))
        return export(self.manifest, self.sprites, self.anim, self.root, dry_run)

    def frame(self, action):
        with Image.open(self.sprites / action / '000.png') as image:
            self.assertEqual(image.size, (162, 162))
            self.assertEqual(image.mode, 'RGBA')
            self.assertEqual(image.getchannel('A').getextrema(), (0, 255))
            return image.copy()

    def test_shared_scale_anchors_and_godot_resources(self):
        report = self.run_export()
        idle, crouch, jump, zoom = [self.frame(a) for a in ('Idle', 'Crouch', 'Jump', 'Zoom')]
        ib = idle.getchannel('A').getbbox()
        cb = crouch.getchannel('A').getbbox()
        jb = jump.getchannel('A').getbbox()
        self.assertEqual(ib, (76, 51, 86, 101))
        self.assertEqual(cb[3] - cb[1], 30)  # Never stretch crouch to 50px.
        self.assertEqual(cb[3], 101)
        self.assertEqual(jb[3], 93)  # Never snap airborne feet to baseline.
        self.assertEqual(idle.tobytes(), zoom.tobytes())
        self.assertEqual(report['frame_count'], 4)
        scene = (self.anim / 'animated_sprite.tscn').read_text()
        self.assertIn('centered = false', scene)
        self.assertIn('offset = Vector2(-81, -101)', scene)
        tres = (self.anim / 'sprite_frames.tres').read_text()
        self.assertIn('"duration": 2', tres)
        self.assertIn('"loop": false', tres)
        self.assertIn('res://assets/sprites/TestUnit/Crouch/000.png', tres)

    def test_preflight_does_not_write(self):
        self.run_export(dry_run=True)
        self.assertFalse(self.sprites.exists())
        self.assertFalse(self.anim.exists())

    def test_authored_processing_survives_export_report(self):
        settings = {'character_colors':18, 'alpha_mode':'binary', 'alpha_threshold':128}
        self.config['processing'] = settings
        self.run_export()
        report = json.loads((self.anim/'export_report.json').read_text())
        self.assertEqual(report['processing'],settings)

    def test_overflow_rejects_before_writing_any_frames(self):
        self.config['animations']['Crouch']['frames'][0]['offset'] = [500, 0]
        with self.assertRaisesRegex(ValueError, 'overflow'):
            self.run_export()
        self.assertFalse(self.sprites.exists())
        self.assertFalse(self.anim.exists())

    def test_opaque_background_and_empty_sampling_fail(self):
        Image.new('RGBA', (200, 200), (0, 0, 0, 255)).save(self.raw / 'bad.png')
        self.config['animations']['Crouch']['frames'][0]['source'] = 'raw/bad.png'
        with self.assertRaisesRegex(ValueError, 'transparent pixels'):
            self.run_export()
        Image.new('RGBA', (200, 200)).save(self.raw / 'bad.png')
        with self.assertRaisesRegex(ValueError, 'empty'):
            self.run_export()

    def test_explicit_binary_visibility_does_not_fit_opaque_overflow(self):
        image = Image.open(self.raw/'idle.png').convert('RGBA')
        image.putpixel((1, 1), (80, 100, 160, 1))
        image.save(self.raw/'idle.png')
        self.config['canvas'] = [20, 60]
        self.config['pivot'] = [10, 59]
        self.config['animations'] = {'Idle': self.config['animations']['Idle']}
        with self.assertRaisesRegex(ValueError, 'overflow'):
            self.run_export(dry_run=True)
        self.config['alpha_threshold'] = 128
        self.run_export(dry_run=True)
        image.putpixel((1, 1), (80, 100, 160, 255))
        image.save(self.raw/'idle.png')
        with self.assertRaisesRegex(ValueError, 'overflow'):
            self.run_export(dry_run=True)

    def test_pet_canvas_and_custom_pivot(self):
        self.config['canvas'] = [90, 90]
        self.config['pivot'] = [45, 58]
        self.config['scale_reference']['target_height_px'] = 24
        report = self.run_export()
        self.assertEqual(report['canvas'], (90, 90))
        with Image.open(self.sprites / 'Idle/000.png') as image:
            self.assertEqual(image.size, (90, 90))
            self.assertEqual(image.getchannel('A').getbbox()[3], 58)

    def test_invalid_timing_and_existing_outputs_fail(self):
        original = copy.deepcopy(self.config)
        self.config['animations']['Idle']['frames'][0]['duration'] = 0
        with self.assertRaisesRegex(ValueError, 'duration'):
            self.run_export()
        self.config = original
        self.run_export()
        old_bytes = (self.sprites / 'Idle/000.png').read_bytes()
        with self.assertRaisesRegex(ValueError, 'new or empty'):
            self.run_export()
        self.assertEqual((self.sprites / 'Idle/000.png').read_bytes(), old_bytes)

    def test_character_folder_contains_frames_and_scene(self):
        self.manifest.write_text(json.dumps(self.config))
        export(self.manifest, self.sprites, self.sprites, self.root)
        self.assertTrue((self.sprites / "Idle/000.png").is_file())
        self.assertTrue((self.sprites / "sprite_frames.tres").is_file())
        self.assertTrue((self.sprites / "animated_sprite.tscn").is_file())


if __name__ == '__main__':
    unittest.main()
