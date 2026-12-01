import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Technical repairs must not overwrite masters used by historical exports."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from PIL import Image, ImageDraw
from build_revision_manifest import compile_unit


class RepairProvenanceTest(unittest.TestCase):
    def test_accepted_repair_keeps_raw_history_and_cannot_escape_concept(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);concept=root/'concept';plans=root/'plans';plans.mkdir()
            unit='Humans/Assassin/Probe'
            def save(relative,rect,color):
                path=concept/relative;path.parent.mkdir(parents=True,exist_ok=True)
                image=Image.new('RGBA',(16,16));ImageDraw.Draw(image).rectangle(rect,fill=color)
                image.save(path)
                return path,hashlib.sha256(path.read_bytes()).hexdigest()
            idle,idle_hash=save('raw/Idle/000.png',(6,3,9,13),'navy')
            extra,extra_hash=save('raw/Idle/002.png',(6,3,9,13),'teal')
            original,original_hash=save('raw/Death/000.png',(2,9,13,13),'green')
            repair,repair_hash=save('technical_repairs/Death/000.png',(3,10,13,13),'green')
            for action,source,digest in [('Idle',idle,idle_hash),('Death',repair,repair_hash)]:
                record=concept/'generation_records'/action/'000.json';record.parent.mkdir(parents=True,exist_ok=True)
                record.write_text(json.dumps({'source':str(source.relative_to(concept)),
                    'source_sha256':digest,'prompt':'Technical fixture'}))
            (concept/'generation_records/Idle/002.json').write_text(json.dumps({
                'source':'raw/Idle/002.png','source_sha256':extra_hash,'prompt':'Accepted independent state'}))
            plan={'unit':unit,'name':'Probe','concept':str(concept),'target_height':40,
                  'actions':{a.lower():{'folder':a,'count':1,'fps':8,'loop':a=='Idle'} for a in ['Idle','Death']}}
            plan['actions']['idle'].update(count=2,source_indices=[0,2])
            (plans/'main_plans.json').write_text(json.dumps([plan]));(plans/'effect_plans.json').write_text('[]')
            anchors=concept/'anchors.json';anchors.write_text(json.dumps({'unit':unit,'main':{
                'reference_source':'raw/Idle/000.png','reference_height_px':11,'root':[8,14],
                'notes':'Manual fixture','frames':{'Death':[[8,14]]}},'effects':{}}))
            compile_unit(unit,plans,anchors)
            manifest=json.loads((concept/'animation.json').read_text())
            self.assertEqual(manifest['canvas'],[162,162])
            self.assertEqual(manifest['pivot'],[81,101])
            self.assertEqual(manifest['animations']['Death']['frames'][0]['source'],
                             'technical_repairs/Death/000.png')
            self.assertEqual(manifest['animations']['Idle']['frames'][1]['source'],'raw/Idle/002.png')
            self.assertEqual(hashlib.sha256(original.read_bytes()).hexdigest(),original_hash)
            # Small/floating monsters retain their own canvas and root.
            plan.update(canvas=[100,100],pivot=[50,64])
            (plans/'main_plans.json').write_text(json.dumps([plan]))
            updated_notes=json.loads(anchors.read_text())
            updated_notes['main']['reference_source']='raw/Idle/002.png'
            anchors.write_text(json.dumps(updated_notes))
            compile_unit(unit,plans,anchors)
            small=json.loads((concept/'animation.json').read_text())
            self.assertEqual(small['canvas'],[100,100])
            self.assertEqual(small['pivot'],[50,64])
            self.assertEqual(json.loads((concept/'prompts.json').read_text())['canonical_reference'],
                             'raw/Idle/002.png')
            record=concept/'generation_records/Death/000.json'
            data=json.loads(record.read_text());data['source']='../outside.png';record.write_text(json.dumps(data))
            with self.assertRaises(ValueError):compile_unit(unit,plans,anchors)


if __name__=='__main__':unittest.main()
