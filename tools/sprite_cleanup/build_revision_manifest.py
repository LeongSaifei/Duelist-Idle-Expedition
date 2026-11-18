#!/usr/bin/env python3
"""Compile complete reviewed poses using explicit hand-annotated rulers/roots.

Never measures alpha bounds, fits a pose, synthesizes missing frames or alters
images. The separate revision publisher validates history before runtime writes.
"""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]


def dump(path,data):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')


def compile_unit(unit,plan_dir,annotations):
    plans=json.loads((plan_dir/'main_plans.json').read_text())
    plan=next(p for p in plans if p['unit']==unit)
    effects=[p for p in json.loads((plan_dir/'effect_plans.json').read_text()) if p['unit']==unit]
    concept=Path(plan['concept']);notes=json.loads(annotations.read_text())
    if notes['unit']!=unit:raise ValueError('Anchor annotations belong to another role')
    records=[];used_sources=set();used_hashes=set()

    def one_role(role_plan,geometry,is_effect=False):
        effect=role_plan.get('effect','')
        prefix='FX/'+effect+'/' if is_effect else ''
        config={'schema_version':1,'unit_name':plan['name']+effect,'alpha_threshold':128,
                'processing':{'character_colors':18,'alpha_mode':'binary','alpha_threshold':128},
                'canvas':role_plan.get('canvas',[162,162]),
                'pivot':role_plan.get('pivot',[81,101]),
                'scale_reference':{'source':geometry['reference_source'],
                    'body_height_px':geometry['reference_height_px'],
                    'target_height_px':role_plan['target_height']},
                'calibration_notes':geometry['notes'],'animations':{}}
        if is_effect:config['scale_reference']['source']='../'+config['scale_reference']['source']
        for action,a in role_plan['actions'].items():
            frames=[]
            overrides=geometry.get('frames',{}).get(a['folder'],[])
            if action=='death' and len(overrides)!=a['count']:
                raise ValueError('Every collapse pose requires a reviewed explicit floor root')
            source_indices=a.get('source_indices',list(range(a['count'])))
            if len(source_indices)!=a['count'] or len(set(source_indices))!=len(source_indices):
                raise ValueError('Expected an explicit unique accepted-source sequence')
            for i,source_index in enumerate(source_indices):
                relative=f"raw/{prefix}{a['folder']}/{source_index:03d}.png"
                source=concept/relative
                record=concept/'generation_records'/prefix/a['folder']/f'{source_index:03d}.json'
                if not source.is_file() or not record.is_file():
                    raise ValueError('Missing independent source/record: '+relative)
                data=json.loads(record.read_text())
                # Accepted technical repairs live alongside their untouched raw
                # originals so historical HD fingerprints remain reproducible.
                source=concept/data.get('source',relative)
                relative=source.resolve().relative_to(concept.resolve()).as_posix()
                if not source.is_file():raise ValueError('Missing accepted master: '+relative)
                empty=bool(a.get('terminal_blank') and i==a['count']-1)
                if empty:
                    if Image.open(source).convert('RGBA').getchannel('A').getbbox() is not None:
                        raise ValueError('Planned transparent terminal is visible: '+relative)
                digest=hashlib.sha256(source.read_bytes()).hexdigest()
                if digest!=data['source_sha256']:raise ValueError('Source changed since generation: '+relative)
                if empty and not data.get('planned_empty'):
                    raise ValueError('Expected an explicit transparent terminal record: '+relative)
                if str(source) in used_sources or (not empty and digest in used_hashes):
                    raise ValueError('Duplicated independent master: '+relative)
                used_sources.add(str(source))
                if not empty:used_hashes.add(digest)
                records.append(data)
                anchor=overrides[i] if i<len(overrides) else geometry['root']
                durations=a.get('frame_durations',[1]*a['count'])
                frame={'source':('../' if is_effect else '')+relative,'anchor':anchor,'duration':durations[i]}
                if empty:frame['allow_empty']=True
                calibration=geometry.get('source_pixel_ratios',{}).get(a['folder'],[])
                if i<len(calibration):frame['source_pixel_ratio']=calibration[i]
                frames.append(frame)
            config['animations'][a.get('runtime_folder',a['folder'])]={'fps':a['fps'],'loop':a['loop'],'frames':frames}
        return config

    main=one_role(plan,notes['main'])
    main['effects']=[]
    prepared=[]
    for fx in effects:
        config=one_role(fx,notes['effects'][fx['effect']],True)
        relative='effects/'+fx['effect']+'.json'
        prepared.append((concept/relative,config));main['effects'].append({'id':fx['id'],'manifest':relative})
    # Every source and manual note has passed before changing authoring manifests.
    for path,config in prepared:dump(path,config)
    dump(concept/'animation.json',main)
    dump(concept/'prompts.json',{'generator':'built-in image_gen','unit':unit,
        'style_reference':'res://.agents/skills/sprite-forge/references/simple_pixel_reference.png',
        'canonical_reference':notes['main']['reference_source'],'entries':records})
    return {'unit':unit,'sources':len(records),'roles':1+len(effects),'manifest':str(concept/'animation.json')}


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--unit',required=True);p.add_argument('--plan-dir',type=Path,required=True)
    p.add_argument('--anchors',type=Path,required=True)
    a=p.parse_args();print(json.dumps(compile_unit(a.unit,a.plan_dir,a.anchors),ensure_ascii=False))
