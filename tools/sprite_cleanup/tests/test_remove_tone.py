import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Restoration must use authenticated exports and preserve scope, alpha and contracts."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import openpyxl
from PIL import Image

from remove_tone import restore


class RestoreToneTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.inventory = {'roles': {'unchanged': {'fps': 8, 'pivot': [10, 20]}}, 'images': {}}
        book = openpyxl.Workbook()
        book.active.title = 'sprite list'
        book.active.append(['id', 'faction', 'class', 'cn', 'en', 'path'])
        for number, name in ((1, 'Legacy'), (39, 'ActorOne'), (40, 'ActorTwo')):
            unit = 'Humans/Samurai/' + name
            book.active.append([number, 'Humans', 'Samurai', name, name, unit])
            rel = unit + '/Idle/000.png'
            target = self.root / 'assets/sprites' / rel
            target.parent.mkdir(parents=True)
            Image.new('RGBA', (8, 8), (180, 50, 20, 127)).save(target)
            toned = '.tools/sprite_cleanup/work/versions/demo/' + name + '_tone/sprites/' + rel
            self.inventory['images']['res://assets/sprites/' + rel] = {
                'sha256': self.sha(target), 'source_sha256': self.sha(target), 'source_archive': toned}
            hd = self.root / toned.replace('_tone/', '_hd/')
            hd.parent.mkdir(parents=True)
            Image.new('RGBA', (8, 8), (50, 100, 180, 127)).save(hd)
            report = Path(hd.as_posix().rsplit('/sprites/')[0]) / 'report.json'
            report.write_text(json.dumps({'roles': [{'frames': [{'output': 'res://' + hd.relative_to(self.root).as_posix(),
                                                                  'sha256': self.sha(hd)}]}]}))
        self.book = self.root / 'inventory.xlsx'
        book.save(self.book)
        self.manifest = self.root / 'assets/animations/characters/asset_manifest.json'
        self.manifest.parent.mkdir(parents=True)
        self.manifest.write_text(json.dumps(self.inventory))

    @staticmethod
    def sha(path):
        return hashlib.sha256(path.read_bytes()).hexdigest()

    def run_restore(self, apply=True):
        return restore(self.root, self.root, self.book, 39, 40, self.root / 'recovery', apply)

    def test_scope_alpha_contracts_and_repeat(self):
        legacy = self.root / 'assets/sprites/Humans/Samurai/Legacy/Idle/000.png'
        original = self.sha(legacy)
        result = self.run_restore()
        self.assertEqual(result['restored_images'], 2)
        self.assertEqual(self.sha(legacy), original)
        current = json.loads(self.manifest.read_text())
        self.assertEqual(current['roles'], self.inventory['roles'])
        target = self.root / 'assets/sprites/Humans/Samurai/ActorOne/Idle/000.png'
        with Image.open(target) as image:
            self.assertEqual(image.getpixel((0, 0)), (50, 100, 180, 127))
        self.assertEqual(self.run_restore()['restored_images'], 0)

    def test_all_sources_checked_before_any_runtime_write(self):
        source = self.root / '.tools/sprite_cleanup/work/versions/demo/ActorTwo_hd/sprites/Humans/Samurai/ActorTwo/Idle/000.png'
        source.write_bytes(b'changed source')
        before = {uri: self.sha(self.root / uri.removeprefix('res://')) for uri in self.inventory['images']}
        with self.assertRaisesRegex(ValueError, 'differs from its HD report'):
            self.run_restore()
        self.assertFalse((self.root / 'recovery').exists())
        self.assertEqual(before, {uri: self.sha(self.root / uri.removeprefix('res://')) for uri in before})

    def test_preflight_does_not_write(self):
        before = self.manifest.read_bytes()
        self.assertEqual(self.run_restore(False)['ready_images'], 2)
        self.assertEqual(self.manifest.read_bytes(), before)
        self.assertFalse((self.root / 'recovery').exists())


if __name__ == '__main__':
    unittest.main()
