#!/usr/bin/env python3
"""Replace a reviewed unit and its explicit effects with verified history retained.

Uses the existing anchored exporter and C pipeline. Does not regenerate images,
change other characters, edit the workbook, or apply tone/sharpen filters.
"""
import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import shutil

import build_hd
import publish_current
from configure_pose_imports import configure
from asset_paths import character_path, ROOT, uri, is_active_role


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def dump(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n')


def validate_revision_paths(old_textures, new_textures):
    """Case-only path changes can delete the new file on macOS; keep identities."""
    folded = {path.casefold(): path for path in new_textures}
    if len(folded) != len(new_textures):
        raise ValueError('New texture paths differ only in case')
    for old in old_textures:
        new = folded.get(old.casefold())
        if new is not None and new != old:
            raise ValueError('Preserve original texture path case: '+old+' -> '+new)


def retain_uid(text, old):
    match = re.search(r'uid="(uid://[^\"]+)"', old.splitlines()[0])
    if match and 'uid=' not in text.splitlines()[0]:
        first, rest = text.split('\n', 1)
        text = first[:-1]+' uid="'+match[1]+'"]\n'+rest
    return text


def validate_prepared_hd(directory, jobs, style=None):
    """Reuse exactly the reviewed C output, checking its source provenance first."""
    directory=directory.resolve()
    directory.relative_to((ROOT/'.tools/sprite_cleanup/work/versions').resolve())
    report=json.loads((directory/'report.json').read_text())
    if report.get('pixel_density')!=2 or not report.get('method','').startswith('C:'):
        raise ValueError('Prepared output must use the original-color C pipeline')
    if style and report.get('style_sha256')!=sha(style.resolve()):
        raise ValueError('Prepared C output uses a different style')
    configs={id:json.loads(path.read_text()) for id,path in jobs}
    if {role['id'] for role in report['roles']}!=set(configs):
        raise ValueError('Prepared output does not cover the requested roles')
    total=0
    for role in report['roles']:
        config=configs[role['id']]
        manifest=dict(jobs)[role['id']]
        expected={(action,i):frame for action,clip in config['animations'].items()
                  for i,frame in enumerate(clip['frames'])}
        if role['canvas']!=[n*2 for n in config['canvas']] or role['pivot']!=[n*2 for n in config['pivot']]:
            raise ValueError('Prepared canvas or pivot changed: '+role['id'])
        actual={(frame['action'],frame['frame']):frame for frame in role['frames']}
        if actual.keys()!=expected.keys():
            raise ValueError('Prepared frames do not match the source manifest')
        for key,frame in actual.items():
            source=(manifest.parent/expected[key]['source']).resolve()
            output=(ROOT/frame['output'].removeprefix('res://')).resolve()
            output.relative_to(directory/'sprites')
            if sha(source)!=frame['master_sha256'] or sha(output)!=frame['sha256']:
                raise ValueError('Prepared source/output checksum changed: '+str(output))
            if frame['source_anchor']!=expected[key]['anchor']:
                raise ValueError('Prepared root differs from the reviewed manifest')
        total+=len(actual)
    if total!=report['frame_count']:
        raise ValueError('Prepared frame count mismatch')
    return directory


def revise(unit, manifest, stamp, backup, style=None, prepared_hd=None):
    if not is_active_role(unit):
        raise ValueError('Retired category cannot be published: ' + unit)
    if not re.fullmatch(r'(Humans|Monsters|Familiars)/(?:[A-Za-z]+/)?[A-Z][A-Za-z]*', unit):
        raise ValueError('Expected a full canonical unit ID')
    if not re.fullmatch(r'[A-Za-z0-9_-]+', stamp):
        raise ValueError('Stamp must be one safe directory name')
    manifest, backup = manifest.resolve(), backup.resolve()
    config = json.loads(manifest.read_text())
    jobs = [(unit, manifest)]
    for effect in config.get('effects', []):
        if not effect['id'].startswith(unit+'/') or effect['id'].count('/') != unit.count('/') + 1:
            raise ValueError('Effects must belong directly to this unit')
        jobs.append((effect['id'], manifest.parent/effect['manifest']))
    if len(set(id for id, _ in jobs)) != len(jobs):
        raise ValueError('Duplicate role IDs')
    if prepared_hd is not None:
        prepared_hd=validate_prepared_hd(prepared_hd,jobs,style)
    selected = {id for id, _ in jobs}
    catalog_path = ROOT/'assets/characters/gallery_catalog.json'
    inventory_path = catalog_path.with_name('asset_manifest.json')
    catalog, inventory = json.loads(catalog_path.read_text()), json.loads(inventory_path.read_text())
    existing = {r['id']: r for r in catalog['roles']}
    if not selected <= set(existing):
        raise ValueError('This revision entry requires existing roles')
    baseline, old_textures = {}, set()
    for base in ['assets/characters']:
        for path in (ROOT/base).rglob('*'):
            if not path.is_file() or path.name in ['gallery_catalog.json','asset_manifest.json','.DS_Store']:
                continue
            relative = path.relative_to(ROOT)
            belongs = any(relative.as_posix().startswith(base+'/'+character_path(id)+'/') for id in selected)
            if belongs:
                archived = backup/relative
                if not archived.is_file() or sha(path) != sha(archived):
                    raise ValueError('Missing or mismatched history backup: '+str(relative))
            else:
                baseline[relative.as_posix()] = sha(path)
    for id in selected:
        resource = ROOT/'assets/characters'/character_path(id)/'sprite_frames.tres'
        old_textures.update(publish_current.texture_map(resource.read_text()).values())
    spec = importlib.util.spec_from_file_location('anchored_export',ROOT/'.agents/skills/sprite-forge/scripts/export_animation.py')
    exporter = importlib.util.module_from_spec(spec);spec.loader.exec_module(exporter)
    work = ROOT/'.tools/sprite_cleanup/work'
    # Sources are staged in fresh directories. Existing authoring is never discarded.
    for id, source_manifest in jobs:
        for kind, relative in [('sprites',id),('animations/characters',id)]:
            source = work/'source'/kind/relative
            if source.exists() and any(source.iterdir()):
                history = work/'history'/stamp/kind/relative
                if history.exists():raise ValueError('Staging history already exists: '+str(history))
                history.parent.mkdir(parents=True,exist_ok=True);shutil.move(str(source),str(history))
        exporter.export(source_manifest,work/'source/sprites'/id,work/'source/animations/characters'/id,ROOT,dry_run=True)
    sources = {}
    for id, source_manifest in jobs:
        exporter.export(source_manifest,work/'source/sprites'/id,work/'source/animations/characters'/id,ROOT)
        sources[id] = work/'source/animations/characters'/id/'sprite_frames.tres'
    hd = prepared_hd or work/'versions'/stamp/(unit.split('/')[-1]+'_hd')
    if prepared_hd is None:
        build_hd.DEST, build_hd.URI = hd, uri(hd)
        build_hd.collect_sources = lambda: sources
        if style:build_hd.cleanup.STYLE = style.resolve()
        build_hd.run()
    produced = json.loads((hd/'gallery_catalog.json').read_text())
    prepared, images, signatures = [], {}, {}
    for role in produced['roles']:
        id = role['id']
        if id not in selected:continue
        resource = hd/'animations'/id/'sprite_frames.tres'
        text, scene = resource.read_text(), resource.with_name('animated_sprite.tscn').read_text()
        signatures[id] = publish_current.contract(text,scene,2)
        for source_uri in publish_current.texture_map(text).values():
            source = ROOT/source_uri.removeprefix('res://')
            target_uri = 'res://assets/characters/' + character_path(source_uri.split('/sprites/',1)[1])
            digest = sha(source)
            images[target_uri] = {'sha256':digest,'source_archive':str(source.relative_to(ROOT)),
                                  'source_sha256':digest,'color_processing':'none'}
            text = text.replace('path="'+source_uri+'"','path="'+target_uri+'"')
        runtime = 'res://assets/characters/'+character_path(id) +'/sprite_frames.tres'
        scene = scene.replace(role['resource'],runtime)
        text = re.sub(r'^metadata/pixel_density = .*\n','',text,flags=re.M)
        text = text.replace('[resource]\n','[resource]\nmetadata/pixel_density = 2.0\n',1)
        target = ROOT/'assets/characters'/character_path(id)
        text = retain_uid(text,(target/'sprite_frames.tres').read_text())
        scene = retain_uid(scene,(target/'animated_sprite.tscn').read_text())
        updated = copy.deepcopy(existing[id]);updated.update(copy.deepcopy(role))
        updated.update(resource=runtime,scene='res://assets/characters/'+character_path(id) +'/animated_sprite.tscn',pixel_density=2)
        authored=json.loads(dict(jobs)[id].read_text())
        updated.update(logical_canvas=authored['canvas'],logical_pivot=authored['pivot'])
        if id==unit:updated['logical_body_height']=authored['scale_reference']['target_height_px']
        prepared.append((updated,text,scene))
    if selected != set(signatures):raise ValueError('HD output does not cover the complete requested revision')
    validate_revision_paths(old_textures, images)
    # All sources, output canvases and backups have passed before touching runtime.
    for target_uri, record in images.items():
        target = ROOT/target_uri.removeprefix('res://');target.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(ROOT/record['source_archive'],target)
    for obsolete in old_textures-set(images):
        target = ROOT/obsolete.removeprefix('res://')
        target.unlink(missing_ok=True);Path(str(target)+'.import').unlink(missing_ok=True)
    for target_uri, record in images.items():
        target = ROOT/target_uri.removeprefix('res://')
        if not target.is_file() or sha(target) != record['sha256']:
            raise AssertionError('Published texture missing or changed: '+target_uri)
    configure(ROOT / 'assets/characters' / character_path(unit))
    updated_roles = {r['id']:r for r,_,_ in prepared}
    for role,text,scene in prepared:
        target = ROOT/'assets/characters'/character_path(role['id'])
        (target/'sprite_frames.tres').write_text(text);(target/'animated_sprite.tscn').write_text(scene)
    catalog['roles'] = [updated_roles.get(r['id'],r) for r in catalog['roles']]
    catalog['animation_count'] = sum(len(r['animations']) for r in catalog['roles'])
    for key in old_textures:inventory['images'].pop(key,None)
    inventory['images'].update(images);inventory['roles'].update(signatures)
    inventory['animation_count'] = catalog['animation_count']
    dump(catalog_path,catalog);dump(inventory_path,inventory)
    for relative,digest in baseline.items():
        if sha(ROOT/relative) != digest:raise AssertionError('Unrelated asset changed: '+relative)
    dump(manifest.parent/'delivery.json',{'unit':unit,'roles':sorted(selected),'frame_count':len(images),
         'logical_body_height':config['scale_reference']['target_height_px'],
         'logical_canvas':config['canvas'],'logical_pivot':config['pivot'],'pixel_density':2,
         'resource_canvas':[v*2 for v in config['canvas']],'resource_pivot':[v*2 for v in config['pivot']],
         'color_processing':'none','processing_report':str((hd/'report.json').relative_to(ROOT)),
         'history':str(backup.relative_to(ROOT)),'preserved_unrelated_files':len(baseline)})
    print(f'Revised {unit}: {len(images)} frames / {len(selected)} resources; preserved {len(baseline)} unrelated files.')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--unit',required=True);p.add_argument('--manifest',type=Path,required=True)
    p.add_argument('--stamp',required=True);p.add_argument('--backup',type=Path,required=True)
    p.add_argument('--style',type=Path)
    p.add_argument('--prepared-hd',type=Path,help='Publish an already reviewed C build after checking source and output hashes')
    a = p.parse_args();revise(a.unit,a.manifest,a.stamp,a.backup,a.style,a.prepared_hd)
