"""Isolated end-to-end skill smoke test. No AI calls or game asset writes.

Requires Pillow/numpy and a local Godot executable. Default publication uses no filters.
"""
from pathlib import Path
import tempfile,shutil,json,subprocess,sys,hashlib
from PIL import Image,ImageDraw
real=Path(__file__).resolve().parents[2]
root=Path(tempfile.mkdtemp(prefix='sprite-skill-forward-')).resolve();log=[]
py=sys.executable
stage=root/'.tools/sprite_cleanup/work/source'
archive=root/'archive/character_assets_20261026'
legacy_id='Humans/Knight/LegacyProbe'
for source in (real/'tools/sprite_cleanup').iterdir():
 if source.suffix in ['.py','.swift','.json','.txt']:
  target=root/'tools/sprite_cleanup'/source.name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
def call(args):
 p=subprocess.run(args,cwd=root,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=90)
 log.append(p.stdout)
 if p.returncode:raise RuntimeError(p.stdout)
# Minimal untouched multi-frame sheet to prove mixed density and archive preservation.
v1=archive/'versions/samurai_dark_v1';sprite=v1/'sprites'/legacy_id/'Idle.png';sprite.parent.mkdir(parents=True,exist_ok=True)
Image.new('RGBA',(16,8),(90,120,140,255)).save(sprite)
uri='res://assets/pixel_style/samurai_dark_v1'
text=f'''[gd_resource type="SpriteFrames" load_steps=4 format=3]
[ext_resource type="Texture2D" path="{uri}/sprites/{legacy_id}/Idle.png" id="sheet"]
[sub_resource type="AtlasTexture" id="f0"]
atlas = ExtResource("sheet")
region = Rect2(0, 0, 8, 8)
[sub_resource type="AtlasTexture" id="f1"]
atlas = ExtResource("sheet")
region = Rect2(8, 0, 8, 8)
[resource]
animations = [{{"frames": [{{"duration": 1, "texture": SubResource("f0")}}, {{"duration": 2, "texture": SubResource("f1")}}],
"loop": true, "name": &"idle", "speed": 4}}]
'''
scene=f'''[gd_scene load_steps=2 format=3]
[ext_resource type="SpriteFrames" path="{uri}/animations/{legacy_id}/sprite_frames.tres" id="frames"]
[node name="LegacyProbe" type="AnimatedSprite2D"]
texture_filter = 1
sprite_frames = ExtResource("frames")
animation = &"idle"
autoplay = "idle"
'''
for directory in [v1/'animations'/legacy_id,archive/'source/animations/characters'/legacy_id]:
 directory.mkdir(parents=True,exist_ok=True);(directory/'sprite_frames.tres').write_text(text);(directory/'animated_sprite.tscn').write_text(scene)
role={'id':legacy_id,'name':'LegacyProbe','resource':f'{uri}/animations/{legacy_id}/sprite_frames.tres','scene':f'{uri}/animations/{legacy_id}/animated_sprite.tscn','animations':[{'name':'idle','frame_count':2,'fps':4,'loop':True,'source':f'{uri}/sprites/{legacy_id}/Idle.png','frame_size':[8,8]}]}
for name in ['catalog.json','gallery_catalog.json']:
 (v1/name).write_text(json.dumps({'roles':[role],'character_count':1,'effect_count':0,'animation_count':1}))
archive_sha={str(p.relative_to(archive)):hashlib.sha256(p.read_bytes()).hexdigest() for p in archive.rglob('*') if p.is_file()}
# Use the skill's own anchored exporter, not a fabricated final resource.
for id,unit,canvas,pivot,target in [('Humans/Assassin/SkillProbe','SkillProbe',[32,32],[16,24],8),('Humans/Assassin/SkillProbe/TestSpark','TestSpark',[16,16],[8,10],4)]:
 concept=root/'docs/animation/sprite/concepts'/unit;concept.mkdir(parents=True,exist_ok=True)
 for i in [0,1]:
  image=Image.new('RGBA',(32,32));draw=ImageDraw.Draw(image);draw.rectangle((8+i,8,23,23),fill=(150,80+i*20,60,255));image.save(concept/f'{i}.png')
 manifest={'schema_version':1,'unit_name':unit,'canvas':canvas,'pivot':pivot,'scale_reference':{'source':'0.png','body_height_px':16,'target_height_px':target},'animations':{'Idle':{'fps':4,'loop':True,'frames':[{'source':'0.png','anchor':[16,24],'duration':2}]},'Attack1':{'fps':8,'loop':False,'frames':[{'source':'1.png','anchor':[16,24],'duration':1}]}}}
 path=concept/'animation.json';path.write_text(json.dumps(manifest))
 call([py,str(real/'.agents/skills/sprite-forge/scripts/export_animation.py'),'--project-root',str(root),'--manifest',str(path),'--sprite-dir',str(stage/'sprites'/id),'--animation-dir',str(stage/'animations/characters'/id)])
call([py,'tools/sprite_cleanup/build_hd.py'])
call([py,'tools/sprite_cleanup/publish_current.py'])
call([py,'tools/sprite_cleanup/verify_current.py'])
cat=json.loads((root/'assets/characters/gallery_catalog.json').read_text());assert (cat['character_count'],cat['effect_count'])==(2,1)
new=next(r for r in cat['roles'] if r['id'].endswith('/SkillProbe'));fx=next(r for r in cat['roles'] if r['id'].endswith('/TestSpark'))
assert fx['parent_id']==new['id'] and new['pixel_density']==2
assert Image.open(root/'assets/characters/Humans/SkillProbe/Idle/000.png').size==(64,64)
assert Image.open(root/'assets/characters/Humans/SkillProbe/TestSpark/Idle/000.png').size==(32,32)
hd_png=root/'.tools/sprite_cleanup/work/versions/samurai_hd_v2/sprites/Humans/Assassin/SkillProbe/Idle/000.png'
assert hd_png.read_bytes()==(root/'assets/characters/Humans/SkillProbe/Idle/000.png').read_bytes()
assert not (root/'.tools/sprite_cleanup/work/versions/samurai_tone_v3').exists()
assert hashlib.sha256((root/'assets/characters'/'Humans'/legacy_id.split('/')[-1]/'Idle.png').read_bytes()).digest()==hashlib.sha256(sprite.read_bytes()).digest()
for relative,expected in archive_sha.items():assert hashlib.sha256((archive/relative).read_bytes()).hexdigest()==expected
# Also exercise the per-character publisher: both it and global publication must default to HD bytes.
exporter=root/'.agents/skills/sprite-forge/scripts/export_animation.py'
exporter.parent.mkdir(parents=True,exist_ok=True)
shutil.copy2(real/'.agents/skills/sprite-forge/scripts/export_animation.py',exporter)
concept=root/'docs/animation/sprite/concepts/PublishedProbe'
shutil.copytree(root/'docs/animation/sprite/concepts/SkillProbe',concept)
manifest=json.loads((concept/'animation.json').read_text())
manifest['unit_name']='PublishedProbe'
manifest['processing']={'character_colors':18,'alpha_mode':'binary','alpha_threshold':128}
manifest['alpha_threshold']=128
manifest['effects']=[{'id':'Humans/PublishedProbe/TestSpark','manifest':'../TestSpark/animation.json'}]
(concept/'animation.json').write_text(json.dumps(manifest))
before={str(p.relative_to(root/'assets')):hashlib.sha256(p.read_bytes()).hexdigest()
        for p in (root/'assets').rglob('*') if p.is_file() and p.name not in ('gallery_catalog.json','asset_manifest.json')}
call([py,'tools/sprite_cleanup/publish_single_unit.py','--unit','Humans/PublishedProbe',
      '--manifest',str(concept/'animation.json'),'--stamp','no_filter_probe'])
for relative,expected in before.items():assert hashlib.sha256((root/'assets'/relative).read_bytes()).hexdigest()==expected
delivery=json.loads((concept/'delivery.json').read_text());assert delivery['color_processing']=='none'
hd_png=root/'.tools/sprite_cleanup/work/versions/no_filter_probe/PublishedProbe_hd/sprites/Humans/PublishedProbe/Idle/000.png'
assert hd_png.read_bytes()==(root/'assets/characters/Humans/PublishedProbe/Idle/000.png').read_bytes()
assert not (root/'.tools/sprite_cleanup/work/versions/no_filter_probe/PublishedProbe_tone').exists()
# Revisions must refuse missing history before touching runtime, and replace only
# the requested existing character and explicitly owned effect after backup.
backup=root/'archive/character_revisions/probe'
before={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest()
        for p in (root/'assets').rglob('*') if p.is_file()}
args=[py,'tools/sprite_cleanup/revise_single_unit.py','--unit','Humans/PublishedProbe',
      '--manifest',str(concept/'animation.json'),'--stamp','revision_probe','--backup',str(backup)]
rejected=subprocess.run(args,cwd=root,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
assert rejected.returncode != 0 and 'Missing or mismatched history backup' in rejected.stdout
for relative,expected in before.items():assert hashlib.sha256((root/relative).read_bytes()).hexdigest()==expected
for relative in before:
 target=backup/relative;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(root/relative,target)
manifest['animations']['Idle']['frames']=[{'source':'0.png','anchor':[16,24],'duration':1},
                                        {'source':'1.png','anchor':[16,24],'duration':1}]
(concept/'animation.json').write_text(json.dumps(manifest))
# Finder metadata is not an art resource and must not require a history backup.
(root/'assets/characters/Humans/PublishedProbe/.DS_Store').write_bytes(b'finder metadata')
call(args)
prefixes=['assets/characters/Humans/PublishedProbe/']
for relative,expected in before.items():
 if any(relative.startswith(p) for p in prefixes) or Path(relative).name in ['asset_manifest.json','gallery_catalog.json']:continue
 assert hashlib.sha256((root/relative).read_bytes()).hexdigest()==expected
call([py,'tools/sprite_cleanup/verify_current.py'])
revised=json.loads((root/'assets/characters/gallery_catalog.json').read_text())
role=next(r for r in revised['roles'] if r['id']=='Humans/PublishedProbe')
assert next(a for a in role['animations'] if a['name']=='idle')['frame_count']==2
assert (root/'.tools/sprite_cleanup/work/history/revision_probe/sprites/Humans/PublishedProbe/Idle/000.png').exists()
# A later whole-project rebuild must keep the revised role's authored style,
# while legacy/default roles and every already-published PNG remain unchanged.
before_rebuild={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest()
                for p in (root/'assets/characters').rglob('*.png')}
call([py,'tools/sprite_cleanup/build_hd.py','--rebuild'])
mixed=json.loads((root/'.tools/sprite_cleanup/work/versions/samurai_hd_v2/report.json').read_text())
probe=next(r for r in mixed['roles'] if r['id']=='Humans/PublishedProbe')
assert probe['processing']['character_colors']==18 and probe['processing']['alpha_threshold']==128
call([py,'tools/sprite_cleanup/publish_current.py'])
for relative,expected in before_rebuild.items():
 assert hashlib.sha256((root/relative).read_bytes()).hexdigest()==expected
(root/'project.godot').write_text('config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
script=root/'scripts/views/shared/characters/character_library.gd';script.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(real/'scripts/views/shared/characters/character_library.gd',script)
for rel in ('scripts/models/roster/character_names.gd', 'scripts/contracts/glossary.gd', 'scripts/contracts/copy_spacing.gd', 'data/characters.json'):
 target=root/rel;target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(real/rel,target)
shutil.copytree(real/'data/copy',root/'data/copy')
(root/'probe.gd').write_text('''extends SceneTree
const Library = preload("res://scripts/views/shared/characters/character_library.gd")
func _initialize() -> void:
 var lib := Library.new(true)
 assert(lib.entries.size() == 5)
 assert(lib.roles("Humans").size() == 3)
 assert(lib.effects("Humans/Assassin/SkillProbe").size() == 1)
 assert(lib.pixel_density("Humans/Assassin/SkillProbe") == 2)
 for id in lib.entries:
  assert(lib.frames(id) != null)
 var actor = load("res://assets/characters/Humans/SkillProbe/animated_sprite.tscn").instantiate()
 assert(actor.scale == Vector2(0.5, 0.5))
 assert(actor.offset == Vector2(-32, -48))
 actor.free()
 print("FORWARD_NATIVE_OK")
 quit()
''')
import os
engine=os.environ.get('SPRITE_FORGE_GODOT') or shutil.which('Godot') or shutil.which('godot') or '/Applications/Godot.app/Contents/MacOS/Godot';call([engine,'--headless','--path',str(root),'--editor','--import','--quit']);call([engine,'--headless','--path',str(root),'--script','probe.gd'])
if 'FORWARD_NATIVE_OK' not in log[-1]:raise RuntimeError(log[-1])
(root/'forward.log').write_text('\n'.join(log));print('PASS: legacy sheet + new character + owned effect, source export -> HD -> unfiltered publication -> native Godot; archives unchanged.');print('Isolated project:',root)
