import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""A case-only rename must never erase freshly published textures."""
import unittest
from revise_single_unit import validate_revision_paths


class RevisionPathsTests(unittest.TestCase):
    def test_rejects_case_only_alias_before_publication(self):
        old='res://assets/sprites/Humans/Alchemist/Toxicologist/PoisonBottleMove/PoisonBottleMove/000.png'
        with self.assertRaisesRegex(ValueError,'Preserve original texture path case'):
            validate_revision_paths({old},{old.replace('/PoisonBottleMove/000','/Poisonbottlemove/000')})

    def test_preserves_existing_paths_while_adding_new_frames(self):
        validate_revision_paths({'res://unit/Idle/000.png'},
                                {'res://unit/Idle/000.png','res://unit/Idle/001.png'})


if __name__=='__main__':unittest.main()
