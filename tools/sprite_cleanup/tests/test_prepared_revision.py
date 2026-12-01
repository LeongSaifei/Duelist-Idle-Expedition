import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Do not publish a prepared build when its reviewed provenance has changed."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import revise_single_unit as revision


class PreparedRevisionTests(unittest.TestCase):
    def setUp(self):
        self.temporary=tempfile.TemporaryDirectory()
        self.root=Path(self.temporary.name)
        self.directory=self.root/'.tools/sprite_cleanup/work/versions/reviewed/Unit_hd'
        self.directory.mkdir(parents=True)
        self.source=self.root/'concept/idle.png'
        self.source.parent.mkdir()
        self.source.write_bytes(b'unchanged master')
        self.manifest=self.source.with_name('animation.json')
        self.manifest.write_text(json.dumps({'canvas':[162,162],'pivot':[81,101],
            'animations':{'Idle':{'frames':[{'source':'idle.png','anchor':[625,1140]}]}}}))
        self.output=self.directory/'sprites/Monsters/Inferno/Probe/Idle/000.png'
        self.output.parent.mkdir(parents=True)
        self.output.write_bytes(b'previously reviewed C output')
        self.style=self.root/'style.json'
        self.style.write_text('{"colors":18}')
        self.report={'method':'C: original-color pipeline','pixel_density':2,
            'style_sha256':self.digest(self.style),'frame_count':1,
            'roles':[{'id':'Monsters/Inferno/Probe','canvas':[324,324],'pivot':[162,202],
                'frames':[{'action':'Idle','frame':0,'source_anchor':[625,1140],
                    'output':'res://'+self.output.relative_to(self.root).as_posix(),
                    'master_sha256':self.digest(self.source),'sha256':self.digest(self.output)}]}]}
        self.save_report()
        self.patch=patch.object(revision,'ROOT',self.root)
        self.patch.start()

    def tearDown(self):
        self.patch.stop()
        self.temporary.cleanup()

    @staticmethod
    def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()

    def save_report(self):
        (self.directory/'report.json').write_text(json.dumps(self.report))

    def validate(self):
        return revision.validate_prepared_hd(self.directory,[('Monsters/Inferno/Probe',self.manifest)],self.style)

    def test_accepts_the_exact_reviewed_build(self):
        self.assertEqual(self.validate(),self.directory.resolve())

    def test_rejects_a_changed_master(self):
        self.source.write_bytes(b'new unreviewed pose')
        with self.assertRaisesRegex(ValueError,'checksum'):self.validate()

    def test_rejects_a_changed_output(self):
        self.output.write_bytes(b'new unreviewed pixels')
        with self.assertRaisesRegex(ValueError,'checksum'):self.validate()

    def test_rejects_root_or_density_drift(self):
        self.report['roles'][0]['pivot']=[162,200]
        self.save_report()
        with self.assertRaisesRegex(ValueError,'pivot'):self.validate()

    def test_rejects_a_postprocessed_variant(self):
        self.report['method']='tone / sharpen'
        self.save_report()
        with self.assertRaisesRegex(ValueError,'original-color'):self.validate()

    def test_rejects_a_different_style(self):
        self.style.write_text('{"colors":24}')
        with self.assertRaisesRegex(ValueError,'different style'):self.validate()

    def test_rejects_outputs_outside_the_prepared_build(self):
        self.report['roles'][0]['frames'][0]['output']='res://elsewhere.png'
        self.save_report()
        with self.assertRaises(ValueError):self.validate()


if __name__=='__main__':unittest.main()
