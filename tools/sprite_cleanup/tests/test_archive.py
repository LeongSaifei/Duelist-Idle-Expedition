import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Archive portability regressions; no image libraries or Godot required."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from verify_current import verify_archived_files


class ArchiveTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.archive = self.root / 'archive'
        self.archive.mkdir()
        self.data = b'workbook snapshot'
        (self.archive / 'archive_manifest.json').write_text(json.dumps({
            'files': {'sprite list.xlsx': hashlib.sha256(self.data).hexdigest()}}))
        self.file = self.archive / 'sprite list.xlsx'

    def test_regular_snapshot_is_portable_and_verified(self):
        self.file.write_bytes(self.data)
        self.assertEqual(verify_archived_files(self.archive), 1)

    def test_changed_contents_are_rejected(self):
        self.file.write_bytes(b'changed')
        with self.assertRaises(AssertionError):
            verify_archived_files(self.archive)

    def test_unlisted_finder_metadata_does_not_affect_assets(self):
        self.file.write_bytes(self.data)
        metadata = self.archive / '.DS_Store'
        for contents in [b'Finder layout', b'updated layout']:
            metadata.write_bytes(contents)
            self.assertEqual(verify_archived_files(self.archive), 1)

    def test_finder_metadata_cannot_enter_manifest(self):
        self.file.write_bytes(self.data)
        for relative in ['.DS_Store', 'source/sprites/.DS_Store']:
            with self.subTest(relative=relative):
                path = self.archive / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b'Finder layout')
                (self.archive / 'archive_manifest.json').write_text(json.dumps({
                    'files': {relative: hashlib.sha256(path.read_bytes()).hexdigest()}}))
                with self.assertRaisesRegex(AssertionError, 'Finder metadata must not be archived'):
                    verify_archived_files(self.archive)

    def test_missing_file_names_the_missing_snapshot(self):
        with self.assertRaisesRegex(AssertionError, 'Archive file missing:.*sprite list.xlsx'):
            verify_archived_files(self.archive)

    def test_live_and_broken_absolute_links_are_rejected(self):
        external = self.root / 'only-on-author-machine.xlsx'
        external.write_bytes(self.data)
        try:
            self.file.symlink_to(external)
        except OSError as error:
            if getattr(error, 'winerror', None) == 1314:
                self.skipTest('Windows requires Developer Mode or privileges to create symlinks')
            raise
        for target_exists in [True, False]:
            if not target_exists:
                external.unlink()
            with self.assertRaisesRegex(AssertionError, 'not symlinks'):
                verify_archived_files(self.archive)
