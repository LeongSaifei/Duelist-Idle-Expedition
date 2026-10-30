"""Regression tests for the layout mistakes the asset policy must reject."""
from pathlib import Path
import json
import tempfile
import unittest
from check_asset_layout import validate


class AssetLayoutTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.source = self.root / 'assets/ui/icons/source'
        self.frames = self.root / 'assets/ui/icons/frames'
        self.animations = self.root / 'assets/animations/icons'
        for folder in [self.source, self.frames, self.animations, self.root / 'scripts']:
            folder.mkdir(parents=True, exist_ok=True)
        (self.source / 'weapon.svg').write_text('<svg/>')
        (self.source / 'manifest.json').write_text(json.dumps({'weapon': '太刀'}))
        (self.frames / 'weapon.png').write_bytes(b'PNG fixture')
        (self.frames / 'manifest.json').write_text(json.dumps({'weapon': {'atlas': 'weapon.png'}}))
        (self.animations / 'icon_animations.tres').write_text('[gd_resource type="SpriteFrames" format=3]\n')

    def test_accepts_image_and_resource_separation(self):
        self.assertEqual(validate(self.root), [])

    def test_rejects_singular_directory(self):
        (self.root / 'assets' / 'animation').mkdir()
        self.assertTrue(any('plural' in item for item in validate(self.root)))

    def test_rejects_uppercase_art_documentation_directory(self):
        (self.root / 'docs' / 'animation'.upper()).mkdir(parents=True)
        self.assertTrue(any('lowercase docs/animation' in item for item in validate(self.root)))

    def test_rejects_png_mixed_with_godot_resources(self):
        (self.animations / 'weapon.png').write_bytes(b'PNG fixture')
        self.assertTrue(any('not images' in item for item in validate(self.root)))

    def test_rejects_godot_resources_in_image_directory(self):
        (self.frames / 'frames.tres').write_text('[gd_resource type="SpriteFrames"]')
        self.assertTrue(any('Godot icon animation resources belong' in item for item in validate(self.root)))

    def test_rejects_unnecessary_style_prefix(self):
        (self.root / 'assets/ui/icons/samurai').mkdir()
        self.assertTrue(any('style-prefix' in item for item in validate(self.root)))

    def test_rejects_outdated_generator_output(self):
        wrong = 'assets/' + 'animation/icons'
        (self.root / 'scripts/generator.py').write_text(f"OUT = ROOT / '{wrong}'\n")
        self.assertTrue(any('active reference' in item for item in validate(self.root)))

    def test_rejects_stale_image_import_source(self):
        (self.source / 'weapon.svg.import').write_text('source_file="res://old/weapon.svg"')
        self.assertTrue(any('source_file must follow' in item for item in validate(self.root)))

    def test_rejects_missing_animation_images(self):
        (self.frames / 'weapon.png').unlink()
        self.assertTrue(any('must exist inside' in item for item in validate(self.root)))

    def test_rejects_missing_runtime_references(self):
        key = 'missing'
        (self.root / 'scripts/view.gd').write_text(f'const ICON = preload("res://assets/ui/icons/source/{key}.svg")')
        self.assertTrue(any('missing referenced' in item for item in validate(self.root)))

    def test_rejects_theme_misclassified_as_animation(self):
        (self.animations / 'theme.tres').write_text('[gd_resource type="Theme" format=3]\n')
        self.assertTrue(any('not an animation' in item for item in validate(self.root)))


if __name__ == '__main__':
    unittest.main()
