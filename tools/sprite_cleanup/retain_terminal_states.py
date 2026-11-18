#!/usr/bin/env python3
"""Retain intentional invisible terminal states and their original hold times.

Creates only explicitly planned all-transparent technical frames. Drawn states
already occupying the terminal slot are preserved separately, never discarded.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]


def dump(path,data):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')


def retain(plan_dir,backup):
    units=json.loads((plan_dir/'inventory.json').read_text())['units']
    main=json.loads((plan_dir/'main_plans.json').read_text())
    effects=json.loads((plan_dir/'effect_plans.json').read_text())
    signatures=json.loads((backup/'assets/animations/characters/asset_manifest.json').read_text())['roles']
    descriptors={p['unit']:p for p in main}
    descriptors.update({p['id']:p for p in effects})
    changed=[]
    for unit in units:
        roles=[unit['role'],*unit['effects']]
        for role in roles:
            id=role['id'];plan=descriptors[id]
            for action,definition in plan['actions'].items():
                original_root=backup/'assets/sprites'/id
                folders=[d.name for d in original_root.iterdir() if d.is_dir()]
                definition['runtime_folder']=next((f for f in folders if f.casefold()==definition['folder'].casefold()),definition['folder'])
                old=next((a for a in signatures[id]['animations'] if a['name']==action),None)
                if old is None:continue  # Newly supplied movement has no old terminal.
                number=len(old['frames'])-1
                relative=Path(id)/definition['runtime_folder']/f'{number:03d}.png'
                original=backup/'assets/sprites'/relative
                if not original.is_file():continue
                if Image.open(original).convert('RGBA').getchannel('A').getbbox() is not None:continue
                old_empty=float(old['frames'][-1]['duration'])/float(old['fps'])
                old_visible=sum(float(f['duration']) for f in old['frames'][:-1])/float(old['fps'])
                if old_visible<=0:raise ValueError('Cannot infer an all-empty action: '+id+'/'+action)
                count=int(definition['count']);fps=(count-1)/old_visible
                definition.update(fps=fps,terminal_blank=True,
                    frame_durations=[1]*(count-1)+[old_empty*fps],
                    old_visible_seconds=old_visible,old_terminal_blank_seconds=old_empty)
                prefix='FX/'+plan['effect']+'/' if plan.get('effect') else ''
                path=Path(prefix)/definition['folder']/f'{count-1:03d}'
                concept=Path(plan['concept']);source=concept/'raw'/path.with_suffix('.png')
                metadata=concept/'generation_records'/path.with_suffix('.json')
                if source.exists() and Image.open(source).convert('RGBA').getchannel('A').getbbox() is not None:
                    digest=hashlib.sha256(source.read_bytes()).hexdigest()
                    unused=concept/'unused_drawn_states'/path.parent/(path.name+'_'+digest+'.png')
                    unused.parent.mkdir(parents=True,exist_ok=True)
                    if not unused.exists():shutil.copyfile(source,unused)
                    if metadata.exists():
                        data=json.loads(metadata.read_text())
                        data.update(source=str(unused.relative_to(concept)),superseded_source=str(source.relative_to(concept)))
                        dump(unused.with_suffix('.json'),data)
                # Keep the original raw path intact for any previously exported
                # C report. The accepted terminal can use a separate technical
                # file while the drawn mother remains available for provenance.
                if source.exists() and Image.open(source).convert('RGBA').getchannel('A').getbbox() is not None:
                    source=concept/'technical_frames'/path.with_suffix('.png')
                source.parent.mkdir(parents=True,exist_ok=True)
                Image.new('RGBA',(1254,1254),(0,0,0,0)).save(source)
                dump(metadata,{'unit':unit['id'],'role_id':id,'action':str(path.parent),
                    'index':count-1,'runtime_action':action,
                    'kind':'character' if id==unit['id'] else 'effect',
                    'generator':'procedural-transparent-terminal','planned_empty':True,
                    'source':str(source.relative_to(concept)),
                    'source_size':[1254,1254],'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),
                    'pose':'Intentional invisible terminal retained from the original animation.',
                    'prompt':'No generated drawing: an explicit transparent terminal preserves disappearance and the original hold time.',
                    'original_terminal':str(relative),'old_visible_seconds':old_visible,
                    'old_terminal_blank_seconds':old_empty})
                changed.append({'id':id,'action':action,'fps':fps,'visible_seconds':old_visible,'blank_seconds':old_empty})
    dump(plan_dir/'main_plans.json',main);dump(plan_dir/'effect_plans.json',effects)
    dump(plan_dir/'retained_terminal_states.json',changed)
    return changed


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--plan-dir',type=Path,required=True);p.add_argument('--backup',type=Path,required=True)
    a=p.parse_args();print(json.dumps(retain(a.plan_dir,a.backup),ensure_ascii=False,indent=2))
