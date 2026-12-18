"""Regression tests for the layout mistakes the asset policy must reject."""
from pathlib import Path
import hashlib
import json
import shutil
import tempfile
import time
import unittest
from check_asset_layout import ALMANAC_ARCHIVED_FILES, ALMANAC_AUTHORING_FILES, ALMANAC_STAMP_ARCHIVE, validate


class AssetLayoutTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Keep a single private tree. Each case borrows it and undoes its edits
        # before returning it, even if an assertion fails.
        tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(tmp.cleanup)
        cls.icon_tree = Path(tmp.name) / 'icons'
        shutil.copytree(Path(__file__).resolve().parents[1] / 'assets/icons', cls.icon_tree)

    def edit_icon(self, name):
        path = self.icons / name
        if path.exists():
            self.addCleanup(path.write_bytes, path.read_bytes())
        else:
            self.addCleanup(path.unlink, missing_ok=True)
        return path

    def new_folder(self, folder):
        folder.mkdir()
        self.addCleanup(lambda: shutil.rmtree(folder) if folder.exists() else None)

    @staticmethod
    def _move_icons(source: Path, target: Path) -> None:
        # Windows can briefly keep a handle open after the fixture files close.
        for delay in (0.025, 0.05, 0.1, 0.2):
            try:
                source.rename(target)
                return
            except PermissionError as error:
                if getattr(error, 'winerror', None) not in (5, 32) or target.exists():
                    raise
                time.sleep(delay)
        source.rename(target)

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.icons = self.root / 'assets/icons'
        self.icons.parent.mkdir()
        self._move_icons(self.icon_tree, self.icons)
        self.addCleanup(self._move_icons, self.icons, self.icon_tree)
        normal = Path("assets/expedition/map/frames/layers/landmarks_normal.png")
        (self.root / normal).parent.mkdir(parents=True)
        shutil.copyfile(Path(__file__).resolve().parents[1] / normal, self.root / normal)

        (self.root/"data").mkdir()
        shutil.copyfile(Path(__file__).resolve().parents[1]/"data/camp_npcs.json",self.root/"data/camp_npcs.json")
        shutil.copyfile(Path(__file__).resolve().parents[1]/"data/bag_shop.json",self.root/"data/bag_shop.json")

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
        self.new_folder(folder)
        (folder/'icon.svg').write_text('<svg/>')
        outputs = build(self.icons, include_sizes=False)
        self.assertIn('controls/example', outputs['index.gd'])
        self.assertNotIn('atlas_example', outputs['icon_animations.tres'])
        self.assertTrue(any('do not cover every general icon' in msg for msg in validate(self.root)))

    def test_cross_family_duplicates_report_both_sources(self):
        from icons.build_icon_index import build
        for id, owner in [('achievements/achievement_camp', 'categories/manifest.json'),
                          ('almanac/weather_0', 'almanac/provider.json'),
                          ('items/timber_bundle', 'items/pack.json'),
                          ('expedition/expedition_outpost', 'landmarks/landmarks.json')]:
            with self.subTest(id=id):
                folder = self.icons/id
                self.new_folder(folder)
                (folder/'icon.png').touch()
                with self.assertRaises(ValueError) as caught:
                    build(self.icons)
                self.assertIn(id+'/icon.png',str(caught.exception))
                self.assertIn(owner,str(caught.exception))
                (folder/'icon.png').unlink()
                folder.rmdir()

    def test_page_cannot_reference_even_an_existing_image(self):
        page = self.root/'scenes/example.tscn'
        page.parent.mkdir()
        page.write_text('[ext_resource type="Texture2D" path="res://assets/icons/controls/back/icon.svg" id="1"]')
        self.assertTrue(any('bind the registered icon ID' in msg for msg in validate(self.root)))

    def test_scene_rejects_undeclared_icon_size(self):
        scene = self.root / "scenes/example.tscn"
        scene.parent.mkdir()
        scene.write_text(
            '[ext_resource type="Script" path="res://scripts/views/shared/icons/registered_icon.gd" id="1"]\n'
            '[sub_resource type="AtlasTexture" id="badge"]\n'
            'script = ExtResource("1")\nsize_px = 15\nicon_id = "controls/back"\n'
        )
        self.assertTrue(any("unregistered scene icon size" in error for error in validate(self.root)))

    def test_scene_rejects_scaling_registered_icon_to_different_size(self):
        scene = self.root / "scenes/example.tscn"
        scene.parent.mkdir()
        scene.write_text(
            '[ext_resource type="Script" path="res://scripts/views/shared/icons/registered_icon.gd" id="1"]\n'
            '[sub_resource type="AtlasTexture" id="badge"]\n'
            'script = ExtResource("1")\nsize_px = 20\nicon_id = "controls/back"\n'
            '[node name="Marker" type="TextureRect"]\nlayout_mode = 0\n'
            'offset_right = 16.0\noffset_bottom = 16.0\nstretch_mode = 5\ntexture = SubResource("badge")\n'
        )
        self.assertTrue(any("scales 20px art to 16×16px" in error for error in validate(self.root)))

    def test_index_publication_rolls_back_failed_replacement(self):
        from icons.build_icon_index import publish
        from unittest.mock import patch
        import os
        dest = self.root/'example'
        publish(dest, {'a':'old', 'b':'original'})
        replace = os.replace
        def fail_second(source, target):
            if target.name == 'b':
                raise OSError('write failed')
            replace(source, target)
        with patch('icons.build_icon_index.os.replace', side_effect=fail_second):
            with self.assertRaises(OSError):
                publish(dest, {'a':'new', 'b':'replacement'})
        self.assertEqual((dest/'a').read_text(), 'old')
        self.assertEqual((dest/'b').read_text(), 'original')

    def test_namespaces_can_share_a_basename(self):
        from icons.build_icon_index import build
        for purpose in ['controls', 'combat']:
            folder = self.icons/purpose/'counter'
            self.new_folder(folder)
            (folder/'icon.svg').write_text('<svg/>')
        index = build(self.icons, include_sizes=False)['index.gd']
        self.assertIn('"controls/counter": "controls__counter"', index)
        self.assertIn('"combat/counter": "combat__counter"', index)

    def test_grid_pack_checks_bounds(self):
        from icons.build_icon_index import build
        path = self.edit_icon('items/pack.json')
        pack = json.loads(path.read_text())
        pack['cells']['outside'] = [999, 0]
        path.write_text(json.dumps(pack))
        with self.assertRaisesRegex(ValueError, 'outside atlas'):
            build(self.icons)

    def test_missing_neutral(self):
        self.edit_icon('controls/back/icon.svg').unlink()
        self.assertTrue(any('expected' in msg for msg in validate(self.root)))

    def test_duplicate_static_file(self):
        self.edit_icon('controls/back/icon.png').touch()
        self.assertTrue(any('expected' in msg for msg in validate(self.root)))

    def test_rejects_stale_image_import_source(self):
        self.edit_icon('controls/back/icon.svg.import').write_text('source_file="old"')
        self.assertTrue(any('source_file must follow' in msg for msg in validate(self.root)))

if __name__ == '__main__':
    unittest.main()
