"""Regression tests for the layout mistakes the asset policy must reject."""
from pathlib import Path
import hashlib
import json
import tempfile
import unittest
from check_asset_layout import ALMANAC_ARCHIVED_FILES, ALMANAC_AUTHORING_FILES, ALMANAC_STAMP_ARCHIVE, validate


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
        (self.source / 'combat').mkdir()
        (self.frames / 'combat').mkdir()
        (self.source / 'combat/weapon.svg').write_text('<svg/>')
        (self.source / 'catalog.json').write_text(json.dumps({'version': 1, 'categories': {'combat': '战斗'}, 'standalone_packs': {}, 'icons': {'weapon': {'category': 'combat', 'source': 'combat/weapon.svg', 'frames': 'combat/weapon.png'}}}))
        (self.source / 'manifest.json').write_text(json.dumps({'weapon': '太刀'}))
        (self.frames / 'combat/weapon.png').write_bytes(b'PNG fixture')
        (self.frames / 'manifest.json').write_text(json.dumps({'weapon': {'atlas': 'combat/weapon.png'}}))
        (self.animations / 'icon_animations.tres').write_text('[gd_resource type="SpriteFrames" format=3]\n')

        self.stamp_archive = self.root / ALMANAC_STAMP_ARCHIVE
        hashes = {}
        for name in sorted(ALMANAC_ARCHIVED_FILES):
            path = self.stamp_archive / name
            path.parent.mkdir(parents=True, exist_ok=True)
            contents = name.encode()
            path.write_bytes(contents)
            hashes[name] = hashlib.sha256(contents).hexdigest()
        (self.stamp_archive / 'archive_manifest.json').write_text(json.dumps({'algorithm': 'sha256', 'files': hashes}))
        for name in ALMANAC_AUTHORING_FILES:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text('Authoring fixture')

    def test_rejects_missing_archived_stamp_source(self):
        (self.stamp_archive / 'export_stamps.gd').unlink()
        self.assertTrue(any('protected almanac stamp archive source is missing' in item for item in validate(self.root)))

    def test_rejects_changed_archived_stamp_source(self):
        (self.stamp_archive / 'export_stamps.gd').write_text('changed')
        self.assertTrue(any('protected almanac stamp archive SHA-256 mismatch' in item for item in validate(self.root)))

    def test_rejects_shrinking_stamp_archive_manifest(self):
        path = self.stamp_archive / 'archive_manifest.json'
        content = json.loads(path.read_text())
        del content['files']['export_stamps.gd']
        path.write_text(json.dumps(content))
        self.assertTrue(any('must list all original source files' in item for item in validate(self.root)))

    def test_rejects_missing_stamp_builder(self):
        (self.root / 'tools/icons/build_almanac_stamps.gd').unlink()
        self.assertTrue(any('required almanac stamp authoring file is missing' in item for item in validate(self.root)))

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
        (self.source / 'combat/weapon.svg.import').write_text('source_file="res://old/weapon.svg"')
        self.assertTrue(any('source_file must follow' in item for item in validate(self.root)))

    def test_rejects_missing_animation_images(self):
        (self.frames / 'combat/weapon.png').unlink()
        self.assertTrue(any('must exist inside' in item for item in validate(self.root)))

    def test_rejects_missing_runtime_references(self):
        key = 'missing'
        (self.root / 'scripts/view.gd').write_text(f'const ICON = preload("res://assets/ui/icons/source/{key}.svg")')
        self.assertTrue(any('missing referenced' in item for item in validate(self.root)))

    def test_rejects_theme_misclassified_as_animation(self):
        (self.animations / 'theme.tres').write_text('[gd_resource type="Theme" format=3]\n')
        self.assertTrue(any('not an animation' in item for item in validate(self.root)))



    def test_rejects_loose_source_images(self):
        (self.source / 'extra.svg').write_text('<svg/>')
        self.assertTrue(any('loose or unregistered' in item for item in validate(self.root)))

    def test_rejects_unregistered_nested_source_images(self):
        (self.source / 'combat/extra.svg').write_text('<svg/>')
        self.assertTrue(any('loose or unregistered' in item for item in validate(self.root)))

    def test_rejects_catalog_category_mismatch(self):
        path = self.source / 'catalog.json'
        catalog = json.loads(path.read_text())
        catalog['icons']['weapon']['source'] = 'other/weapon.svg'
        path.write_text(json.dumps(catalog))
        self.assertTrue(any('category/filename' in item for item in validate(self.root)))

    def test_rejects_catalog_path_traversal(self):
        path = self.source / 'catalog.json'
        catalog = json.loads(path.read_text())
        catalog['icons']['weapon']['source'] = '../weapon.svg'
        path.write_text(json.dumps(catalog))
        self.assertTrue(any('category/filename' in item for item in validate(self.root)))

    def test_rejects_catalog_and_frame_manifest_disagreement(self):
        (self.frames / 'combat/other.png').write_bytes(b'PNG fixture')
        (self.frames / 'manifest.json').write_text(json.dumps({'weapon': {'atlas': 'combat/other.png'}}))
        self.assertTrue(any('paths must agree' in item for item in validate(self.root)))

    def test_rejects_unregistered_icon_ids(self):
        (self.source / 'manifest.json').write_text(json.dumps({'weapon': '太刀', 'new_icon': '新增'}))
        self.assertTrue(any('catalog IDs must match' in item for item in validate(self.root)))

    def test_accepts_explicit_standalone_pack(self):
        pack = self.source / 'application'
        pack.mkdir()
        (pack / 'mark.svg').write_text('<svg/>')
        (pack / 'manifest.json').write_text('{}')
        path = self.source / 'catalog.json'
        catalog = json.loads(path.read_text())
        catalog['standalone_packs']['application'] = '应用标志'
        path.write_text(json.dumps(catalog))
        self.assertEqual(validate(self.root), [])

    def test_rejects_duplicate_catalog_ids(self):
        path = self.source / 'catalog.json'
        text = path.read_text()
        entry = json.dumps({'category': 'combat', 'source': 'combat/weapon.svg', 'frames': 'combat/weapon.png'})
        path.write_text(text.replace('"icons": {', '"icons": {"weapon": ' + entry + ', ', 1))
        self.assertTrue(any('duplicate JSON key' in item for item in validate(self.root)))

if __name__ == '__main__':
    unittest.main()
