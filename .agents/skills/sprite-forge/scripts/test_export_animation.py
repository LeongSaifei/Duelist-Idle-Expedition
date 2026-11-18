"""Isolated geometry/resource checks; no generated character assets are modified."""
import copy
import json
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

from export_animation import export
from register_sprite import classify_sprites, sync_single_workbook, sync_animation_details


class FixedFrameExportTest(unittest.TestCase):
    def test_animation_sync_retains_archived_identities_and_paths(self):
        from openpyxl import Workbook
        from openpyxl.worksheet.table import Table
        from openpyxl.worksheet.filters import AutoFilter
        wb=Workbook();main=wb.active;main.title='sprite list'
        main.append(['header']*21)
        main.append([37,None,None,'影刃',None,'Humans/Assassin/ShadowBlade'])
        main.append([96,None,None,'影刃',None,'Familiars/Feline/ShadowBlade'])
        details=wb.create_sheet('动画明细');details.append(['header']*12)
        historical=[96,'影刃','Familiars/Feline/ShadowBlade','角色本体','Familiars/Feline/ShadowBlade','idle',4,6,True,1,'archive/pet/sprite_frames.tres','archive/pet/animated_sprite.tscn']
        details.append(historical);details.add_table(Table(displayName='SpriteAnimations',ref='A1:L2',autoFilter=AutoFilter(ref='A1:L2')))
        active={'id':'Humans/Assassin/ShadowBlade','resource':'res://human.tres','scene':'res://human.tscn','animations':[{'name':'run','frame_count':8,'fps':8,'loop':True}]}
        sync_animation_details(wb,[active])
        self.assertIn(tuple(historical),list(details.values))
        self.assertEqual(main.cell(3,1).value,96)
        self.assertEqual(details.max_row,3)
        self.assertEqual(details.tables['SpriteAnimations'].ref,'A1:L3')

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.raw = self.root / 'raw'
        self.raw.mkdir()
        for name, rect, size in (
            ('idle', (90, 60, 109, 159), (200, 200)),
            ('crouch', (90, 100, 129, 159), (200, 200)),
            ('zoom', (180, 120, 219, 319), (400, 400)),
        ):
            image = Image.new('RGBA', size)
            ImageDraw.Draw(image).rectangle(rect, fill=(80, 100, 160, 255))
            image.save(self.raw / f'{name}.png')
        self.config = {
            'schema_version': 1, 'unit_name': 'TestUnit', 'canvas': [162, 162],
            'pivot': [81, 101],
            'scale_reference': {'source': 'raw/idle.png', 'body_height_px': 100,
                                'target_height_px': 50},
            'animations': {
                'Idle': {'fps': 6, 'loop': True, 'frames': [
                    {'source': 'raw/idle.png', 'anchor': [100, 160], 'duration': 2}]},
                'Crouch': {'fps': 8, 'loop': False, 'frames': [
                    {'source': 'raw/crouch.png', 'anchor': [100, 160]}]},
                'Jump': {'fps': 8, 'loop': False, 'frames': [
                    {'source': 'raw/idle.png', 'anchor': [100, 160], 'offset': [0, -8]}]},
                'Zoom': {'fps': 8, 'loop': False, 'frames': [
                    {'source': 'raw/zoom.png', 'anchor': [200, 320], 'source_pixel_ratio': 2}]},
            },
        }
        self.manifest = self.root / 'animation.json'
        self.sprites = self.root / 'assets/sprites/TestUnit'
        self.anim = self.root / 'assets/animations/TestUnit'

    def run_export(self, dry_run=False):
        self.manifest.write_text(json.dumps(self.config))
        return export(self.manifest, self.sprites, self.anim, self.root, dry_run)

    def frame(self, action):
        with Image.open(self.sprites / action / '000.png') as image:
            self.assertEqual(image.size, (162, 162))
            self.assertEqual(image.mode, 'RGBA')
            self.assertEqual(image.getchannel('A').getextrema(), (0, 255))
            return image.copy()

    def test_shared_scale_anchors_and_godot_resources(self):
        report = self.run_export()
        idle, crouch, jump, zoom = [self.frame(a) for a in ('Idle', 'Crouch', 'Jump', 'Zoom')]
        ib = idle.getchannel('A').getbbox()
        cb = crouch.getchannel('A').getbbox()
        jb = jump.getchannel('A').getbbox()
        self.assertEqual(ib, (76, 51, 86, 101))
        self.assertEqual(cb[3] - cb[1], 30)  # Never stretch crouch to 50px.
        self.assertEqual(cb[3], 101)
        self.assertEqual(jb[3], 93)  # Never snap airborne feet to baseline.
        self.assertEqual(idle.tobytes(), zoom.tobytes())
        self.assertEqual(report['frame_count'], 4)
        scene = (self.anim / 'animated_sprite.tscn').read_text()
        self.assertIn('centered = false', scene)
        self.assertIn('offset = Vector2(-81, -101)', scene)
        tres = (self.anim / 'sprite_frames.tres').read_text()
        self.assertIn('"duration": 2', tres)
        self.assertIn('"loop": false', tres)
        self.assertIn('res://assets/sprites/TestUnit/Crouch/000.png', tres)

    def test_preflight_does_not_write(self):
        self.run_export(dry_run=True)
        self.assertFalse(self.sprites.exists())
        self.assertFalse(self.anim.exists())

    def test_authored_processing_survives_export_report(self):
        settings = {'character_colors':18, 'alpha_mode':'binary', 'alpha_threshold':128}
        self.config['processing'] = settings
        self.run_export()
        report = json.loads((self.anim/'export_report.json').read_text())
        self.assertEqual(report['processing'],settings)

    def test_overflow_rejects_before_writing_any_frames(self):
        self.config['animations']['Crouch']['frames'][0]['offset'] = [500, 0]
        with self.assertRaisesRegex(ValueError, 'overflow'):
            self.run_export()
        self.assertFalse(self.sprites.exists())
        self.assertFalse(self.anim.exists())

    def test_opaque_background_and_empty_sampling_fail(self):
        Image.new('RGBA', (200, 200), (0, 0, 0, 255)).save(self.raw / 'bad.png')
        self.config['animations']['Crouch']['frames'][0]['source'] = 'raw/bad.png'
        with self.assertRaisesRegex(ValueError, 'transparent pixels'):
            self.run_export()
        Image.new('RGBA', (200, 200)).save(self.raw / 'bad.png')
        with self.assertRaisesRegex(ValueError, 'empty'):
            self.run_export()

    def test_explicit_binary_visibility_does_not_fit_opaque_overflow(self):
        image = Image.open(self.raw/'idle.png').convert('RGBA')
        image.putpixel((1, 1), (80, 100, 160, 1))
        image.save(self.raw/'idle.png')
        self.config['canvas'] = [20, 60]
        self.config['pivot'] = [10, 59]
        self.config['animations'] = {'Idle': self.config['animations']['Idle']}
        with self.assertRaisesRegex(ValueError, 'overflow'):
            self.run_export(dry_run=True)
        self.config['alpha_threshold'] = 128
        self.run_export(dry_run=True)
        image.putpixel((1, 1), (80, 100, 160, 255))
        image.save(self.raw/'idle.png')
        with self.assertRaisesRegex(ValueError, 'overflow'):
            self.run_export(dry_run=True)

    def test_pet_canvas_and_custom_pivot(self):
        self.config['canvas'] = [90, 90]
        self.config['pivot'] = [45, 58]
        self.config['scale_reference']['target_height_px'] = 24
        report = self.run_export()
        self.assertEqual(report['canvas'], (90, 90))
        with Image.open(self.sprites / 'Idle/000.png') as image:
            self.assertEqual(image.size, (90, 90))
            self.assertEqual(image.getchannel('A').getbbox()[3], 58)

    def test_invalid_timing_and_existing_outputs_fail(self):
        original = copy.deepcopy(self.config)
        self.config['animations']['Idle']['frames'][0]['duration'] = 0
        with self.assertRaisesRegex(ValueError, 'duration'):
            self.run_export()
        self.config = original
        self.run_export()
        old_bytes = (self.sprites / 'Idle/000.png').read_bytes()
        with self.assertRaisesRegex(ValueError, 'new or empty'):
            self.run_export()
        self.assertEqual((self.sprites / 'Idle/000.png').read_bytes(), old_bytes)

    def test_recursive_workbook_inventory(self):
        from openpyxl import Workbook, load_workbook
        self.run_export()
        wb = Workbook()
        wb.active.title = 'sprite list'
        wb.active.append([f'field{i}' for i in range(16)])
        wb.create_sheet('架构统计 (Overview)').append(['faction', 'subclass', 'count'])
        path = self.root / 'inventory.xlsx'
        wb.save(path)
        sync_single_workbook(path, self.sprites, 'Humans', 'Assassin', 'TestUnit', '测试')
        saved = load_workbook(path)
        self.assertIn('Idle/000.png', saved['sprite list'].cell(2, 9).value)
        self.assertIn('Crouch/000.png', saved['sprite list'].cell(2, 14).value)
        self.assertEqual(classify_sprites([Path('Attack1.png')], 'Old')['attack'], 'Attack1.png')

    def test_compact_inventory_updates_animation_detail_and_totals(self):
        from unittest.mock import patch
        from openpyxl import Workbook, load_workbook
        from openpyxl.worksheet.table import Table
        self.run_export()
        # Use the production layout without depending on any actual character files.
        sprite_folder = self.root / 'assets/sprites/Humans/Assassin/TestUnit'
        sprite_folder.parent.mkdir(parents=True)
        self.sprites.rename(sprite_folder)
        role_id = 'Humans/Assassin/TestUnit'
        roles = [{'id': role_id, 'pixel_density': 2, 'resource': 'res://test.tres',
                  'scene': 'res://test.tscn', 'animations': [
                      {'name': 'idle', 'fps': 6, 'frame_count': 1, 'loop': True},
                      {'name': 'crouch', 'fps': 8, 'frame_count': 1, 'loop': False}]}]
        catalog = self.root / 'assets/animations/characters/gallery_catalog.json'
        catalog.parent.mkdir(parents=True)
        catalog.write_text(json.dumps({'roles': roles}))
        wb = Workbook()
        sheet = wb.active
        sheet.title = 'sprite list'
        headers = [f'field{i}' for i in range(21)]
        headers[8], headers[16] = '待机动作', 'PNG数量'
        sheet.append(headers)
        sheet.append([1, '人类 (Humans)', '刺客 (Assassin)', '测试', 'TestUnit', role_id,
                      '保留技能', '保留动作需求'] + [None]*7 + ['保留机制'] + [0]*4 + ['已发布'])
        sheet.add_table(Table(displayName='SpriteInventory', ref='A1:U2'))
        overview = wb.create_sheet('架构统计 (Overview)')
        overview.append([f'overview{i}' for i in range(9)])
        overview.append(['人类 (Humans)', '刺客 (Assassin)', 1])
        overview.append(['合计'])
        overview.add_table(Table(displayName='SpriteOverview', ref='A1:I2'))
        animations = wb.create_sheet('动画明细')
        animations.append([f'animation{i}' for i in range(12)])
        animations.append([None]*12)
        animations.add_table(Table(displayName='SpriteAnimations', ref='A1:L2'))
        path = self.root / 'compact.xlsx'
        wb.save(path)
        with patch('register_sprite.PROJECT', self.root):
            sync_single_workbook(path, sprite_folder, 'Humans', 'Assassin', 'TestUnit', '测试')
        result = load_workbook(path)
        self.assertEqual(result['sprite list']['I2'].value, 'idle')
        self.assertEqual(result['sprite list']['N2'].value, 'crouch')
        self.assertEqual(result['sprite list']['G2'].value, '保留技能')
        self.assertEqual(result['sprite list']['P2'].value, '保留机制')
        self.assertEqual(result['动画明细'].max_row, 3)
        self.assertEqual(result['动画明细'].tables['SpriteAnimations'].ref, 'A1:L3')
        self.assertEqual(result['动画明细']['I2'].value, True)
        self.assertEqual(result['架构统计 (Overview)']['G3'].value, '=SUM(G2:G2)')
        self.assertIn('$Q$2:$Q$2', result['架构统计 (Overview)']['G2'].value)


if __name__ == '__main__':
    unittest.main()
