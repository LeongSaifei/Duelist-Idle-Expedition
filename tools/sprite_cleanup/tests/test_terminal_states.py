import sys as _sys; from pathlib import Path as _Path; _sys.path.insert(0, str(_Path(__file__).resolve().parent.parent))
"""Regression coverage for preserving invisible animation endings."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from PIL import Image
from retain_terminal_states import retain


class TerminalStatesTest(unittest.TestCase):
    def test_preserves_hold_timing_drawn_source_and_folder_case(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            plan_dir, backup, concept = root/'plan', root/'backup', root/'concept'
            plan_dir.mkdir()
            unit = 'Humans/Assassin/Probe'
            (plan_dir/'inventory.json').write_text(json.dumps({'units': [
                {'id': unit, 'role': {'id': unit}, 'effects': []}]}))
            plan = {'unit': unit, 'concept': str(concept), 'actions': {
                'vanish': {'folder': 'Vanish', 'count': 6, 'fps': 12},
                'run': {'folder': 'Run', 'count': 8, 'fps': 12}}}
            (plan_dir/'main_plans.json').write_text(json.dumps([plan]))
            (plan_dir/'effect_plans.json').write_text('[]')
            old = backup/'assets/sprites'/unit/'vanish'
            old.mkdir(parents=True)
            Image.new('RGBA', (10, 10), (30, 40, 50, 255)).save(old/'000.png')
            Image.new('RGBA', (10, 10)).save(old/'001.png')
            manifest = backup/'assets/animations/characters/asset_manifest.json'
            manifest.parent.mkdir(parents=True)
            manifest.write_text(json.dumps({'roles': {unit: {'animations': [
                {'name': 'vanish', 'fps': 8, 'frames': [
                    {'duration': 3}, {'duration': 2}]}]}}}))
            drawn = concept/'raw/Vanish/005.png'
            drawn.parent.mkdir(parents=True)
            Image.new('RGBA', (12, 12), (100, 20, 40, 255)).save(drawn)
            digest = hashlib.sha256(drawn.read_bytes()).hexdigest()
            record = concept/'generation_records/Vanish/005.json'
            record.parent.mkdir(parents=True)
            record.write_text(json.dumps({'source': 'raw/Vanish/005.png',
                'source_sha256': digest, 'prompt': 'Original accepted pose'}))

            retained = retain(plan_dir, backup)
            updated = json.loads((plan_dir/'main_plans.json').read_text())[0]
            action = updated['actions']['vanish']
            self.assertEqual(action['runtime_folder'], 'vanish')
            self.assertEqual(updated['actions']['run']['runtime_folder'], 'Run')
            self.assertAlmostEqual(sum(action['frame_durations'][:-1])/action['fps'], 3/8)
            self.assertAlmostEqual(action['frame_durations'][-1]/action['fps'], 2/8)
            self.assertEqual(len(retained), 1)
            self.assertEqual(hashlib.sha256(drawn.read_bytes()).hexdigest(), digest)
            accepted = json.loads(record.read_text())
            terminal = concept/accepted['source']
            self.assertTrue(accepted['planned_empty'])
            self.assertIn('technical_frames', accepted['source'])
            self.assertIsNone(Image.open(terminal).getchannel('A').getbbox())
            self.assertTrue(list((concept/'unused_drawn_states/Vanish').glob('*.json')))
            # Running the maintenance operation twice cannot alter the drawing.
            retain(plan_dir, backup)
            self.assertEqual(hashlib.sha256(drawn.read_bytes()).hexdigest(), digest)


if __name__ == '__main__':
    unittest.main()
