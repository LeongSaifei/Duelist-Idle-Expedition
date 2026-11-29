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
        import shutil
        self.icons = self.root / 'assets/icons'
        shutil.copytree(Path(__file__).resolve().parents[1] / 'assets/icons', self.icons)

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

    def test_current_layout(self):
        self.assertEqual(validate(self.root), [])

    def test_new_static_icon_needs_only_a_file(self):
        from icons.build_icon_index import build
        folder = self.icons / 'controls/example'
        folder.mkdir()
        (folder/'icon.svg').write_text('<svg/>')
        outputs = build(self.icons)
        self.assertIn('controls/example', outputs['index.gd'])
        self.assertNotIn('atlas_example', outputs['icon_animations.tres'])
        self.assertTrue(any('stale icon index' in msg for msg in validate(self.root)))

    def test_namespaces_can_share_a_basename(self):
        from icons.build_icon_index import build
        for purpose in ['controls', 'combat']:
            folder = self.icons/purpose/'counter'
            folder.mkdir()
            (folder/'icon.svg').write_text('<svg/>')
        index = build(self.icons)['index.gd']
        self.assertIn('"controls/counter": "controls__counter"', index)
        self.assertIn('"combat/counter": "combat__counter"', index)

    def test_grid_pack_checks_bounds(self):
        from icons.build_icon_index import build
        path = self.icons/'items/pack.json'
        pack = json.loads(path.read_text())
        pack['cells']['outside'] = [999, 0]
        path.write_text(json.dumps(pack))
        with self.assertRaisesRegex(ValueError, 'outside atlas'):
            build(self.icons)

    def test_missing_neutral(self):
        (self.icons/'controls/back/icon.svg').unlink()
        self.assertTrue(any('expected' in msg for msg in validate(self.root)))

    def test_duplicate_static_file(self):
        (self.icons/'controls/back/icon.png').touch()
        self.assertTrue(any('expected' in msg for msg in validate(self.root)))

    def test_rejects_stale_image_import_source(self):
        (self.icons/'controls/back/icon.svg.import').write_text('source_file="old"')
        self.assertTrue(any('source_file must follow' in msg for msg in validate(self.root)))

if __name__ == '__main__':
    unittest.main()
