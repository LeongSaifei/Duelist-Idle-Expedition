"""Unit tests for tools/move_gdscript.py atomic move and reference rewriting."""
from __future__ import annotations

from pathlib import Path
import tempfile
import unittest

from move_gdscript import apply_moves


class MoveGdscriptTests(unittest.TestCase):
    def test_moves_script_and_uid_and_rewrites_all_reference_forms(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            (root / "scripts/views/camp").mkdir(parents=True)
            (root / "scenes/ui").mkdir(parents=True)
            (root / "docs").mkdir(parents=True)
            (root / "tools").mkdir(parents=True)

            (root / "scripts/views/camp/foo.gd").write_text("extends Control\n", encoding="utf-8")
            (root / "scripts/views/camp/foo.gd.uid").write_text("uid://abc123\n", encoding="utf-8")
            (root / "scripts/views/camp/bar.gd").write_text(
                'const Foo = preload("res://scripts/views/camp/foo.gd")\n', encoding="utf-8"
            )
            (root / "scenes/ui/test.tscn").write_text(
                '[ext_resource type="Script" path="res://scripts/views/camp/foo.gd" id="1"]\n',
                encoding="utf-8",
            )
            (root / "docs/note.md").write_text(
                "See [foo.gd](../scripts/views/camp/foo.gd) and `scripts/views/camp/foo.gd`.\n",
                encoding="utf-8",
            )
            (root / "tools/standards_ratchet.json").write_text(
                '{"core_hubs_max_lines": {"scripts/views/camp/foo.gd": 100}}\n',
                encoding="utf-8",
            )

            moved, rewritten = apply_moves(
                {"scripts/views/camp/foo.gd": "scripts/views/camp/almanac/foo.gd"},
                root=root,
                use_git=False,
            )
            self.assertEqual(moved, 1)
            self.assertEqual(rewritten, 4)
            self.assertFalse((root / "scripts/views/camp/foo.gd").exists())
            self.assertTrue((root / "scripts/views/camp/almanac/foo.gd").is_file())
            self.assertEqual(
                (root / "scripts/views/camp/almanac/foo.gd.uid").read_text(encoding="utf-8"),
                "uid://abc123\n",
            )
            self.assertIn(
                'preload("res://scripts/views/camp/almanac/foo.gd")',
                (root / "scripts/views/camp/bar.gd").read_text(encoding="utf-8"),
            )
            self.assertIn(
                'path="res://scripts/views/camp/almanac/foo.gd"',
                (root / "scenes/ui/test.tscn").read_text(encoding="utf-8"),
            )
            self.assertIn(
                "../scripts/views/camp/almanac/foo.gd",
                (root / "docs/note.md").read_text(encoding="utf-8"),
            )
            self.assertIn(
                '"scripts/views/camp/almanac/foo.gd"',
                (root / "tools/standards_ratchet.json").read_text(encoding="utf-8"),
            )


if __name__ == "__main__":
    unittest.main()
