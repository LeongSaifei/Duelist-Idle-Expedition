import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Archived categories must survive as history without being republished."""
from copy import deepcopy
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from asset_paths import active_catalog, is_active_role
import build_hd
from publish_single_unit import publish
from revise_single_unit import revise


class RetiredCategoryTests(unittest.TestCase):
    def test_old_catalog_filters_parents_and_effects_without_mutating_history(self):
        clip={'frame_count': 8}
        original={'roles':[
            {'id':'Humans/Assassin/ShadowBlade','animations':[clip],'logical_body_height':38},
            {'id':'Familiars/Feline/ShadowBlade','animations':[clip]},
            {'id':'Familiars/Spirits/JadeMoth/Pollen','parent_id':'Familiars/Spirits/JadeMoth','animations':[clip]}],
            'character_count':2,'effect_count':1,'animation_count':3,'role_count':3,'frame_count':24}
        before=deepcopy(original)
        current=active_catalog(original)
        self.assertEqual(original,before)
        self.assertEqual(current['roles'],before['roles'][:1])
        self.assertEqual([current[k] for k in ['character_count','effect_count','animation_count','role_count','frame_count']],[1,0,1,1,8])

    def test_source_discovery_ignores_archived_family_inputs(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            for folder in ['history','staging']:
                for id in ['Humans/Assassin/ShadowBlade','Familiars/Feline/ShadowBlade','Familiars/Feline/ShadowBlade/VFX']:
                    p=root/folder/id/'sprite_frames.tres';p.parent.mkdir(parents=True);p.write_text('historical fixture')
            with patch.object(build_hd,'SOURCE',root/'history'),patch.object(build_hd,'STAGED_ANIMATIONS',root/'staging'):
                sources=build_hd.collect_sources()
            self.assertEqual(set(sources),{'Humans/Assassin/ShadowBlade'})
            self.assertTrue(next(iter(sources.values())).is_relative_to(root/'staging'))

    def test_publishers_reject_retired_category_before_any_io(self):
        unit='Familiars/Feline/ShadowBlade'
        self.assertFalse(is_active_role(unit))
        with self.assertRaisesRegex(ValueError,'Retired category'):
            publish(unit,Path('/missing/manifest.json'),'retired')
        with self.assertRaisesRegex(ValueError,'Retired category'):
            revise(unit,Path('/missing/manifest.json'),'retired',Path('/missing/backup'))


if __name__ == '__main__':
    unittest.main()
