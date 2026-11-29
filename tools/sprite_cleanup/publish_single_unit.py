#!/usr/bin/env python3
"""Publish one new character and its explicit effects through the existing C pipeline.

The manifest may list effects as [{"id": ".../Effect", "manifest": "effects/Effect.json"}].
Only these resources and the shared inventory metadata are written at runtime.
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
import grade_hd
import publish_current
from configure_pose_imports import configure
from asset_paths import character_path, ROOT, uri, is_active_role


def dump(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')


def publish(unit, manifest, stamp, apply_tone=False):
    if not is_active_role(unit):
        raise ValueError('Retired category cannot be published: ' + unit)
    manifest = manifest.resolve()
    config = json.loads(manifest.read_text())
    if not re.fullmatch(r'(Humans|Monsters|Familiars)/(?:[A-Za-z]+/)?[A-Z][A-Za-z]*', unit):
        raise ValueError('Expected Category/Character ID')
    jobs = [(unit, manifest)]
    for effect in config.get('effects', []):
        if not effect['id'].startswith(unit + '/') or effect['id'].count('/') != unit.count('/') + 1:
            raise ValueError('An effect must belong directly to the requested unit')
        jobs.append((effect['id'], manifest.parent / effect['manifest']))
    if len(set(id for id, _ in jobs)) != len(jobs):
        raise ValueError('Duplicate resource IDs')
    work = ROOT / '.tools/sprite_cleanup/work'
    spec = importlib.util.spec_from_file_location('anchored_export', ROOT / '.agents/skills/sprite-forge/scripts/export_animation.py')
    exporter = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(exporter)
    baseline = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
                for directory in ('assets/characters',)
                for p in (ROOT / directory).rglob('*') if p.is_file()
                and p.name not in ('gallery_catalog.json', 'asset_manifest.json')}
    for id, source_manifest in jobs:
        if (ROOT / 'assets/characters' / character_path(id) / 'sprite_frames.tres').exists():
            raise ValueError('Resource already published; preserve its history before replacing: ' + id)
        exporter.export(source_manifest, work / 'source/sprites' / id,
                        work / 'source/animations/characters' / id, ROOT, dry_run=True)
    sources = {}
    for id, source_manifest in jobs:
        exporter.export(source_manifest, work / 'source/sprites' / id,
                        work / 'source/animations/characters' / id, ROOT)
        sources[id] = work / 'source/animations/characters' / id / 'sprite_frames.tres'
    hd = work / 'versions' / stamp / (unit.split('/')[-1] + '_hd')
    tone = hd.with_name(unit.split('/')[-1] + '_tone')
    build_hd.DEST, build_hd.URI = hd, uri(hd)
    build_hd.collect_sources = lambda: sources
    build_hd.run()
    final = hd
    if apply_tone:
        grade_hd.SOURCE, grade_hd.DEST, grade_hd.URI = hd, tone, uri(tone)
        grade_hd.preview = lambda report: None
        original_publish = publish_current.publish
        publish_current.publish = lambda **kwargs: None
        try:
            grade_hd.run()
        finally:
            publish_current.publish = original_publish
        final = tone
    produced = json.loads((final / 'gallery_catalog.json').read_text())
    prepared, images, signatures = [], {}, {}
    for role in produced['roles']:
        id = role['id']
        if id not in sources:
            continue
        resource = final / 'animations' / id / 'sprite_frames.tres'
        text, scene = resource.read_text(), resource.with_name('animated_sprite.tscn').read_text()
        signatures[id] = publish_current.contract(text, scene, 2)
        for source_uri in publish_current.texture_map(text).values():
            source = ROOT / source_uri.removeprefix('res://')
            target_uri = 'res://assets/characters/' + character_path(source_uri.split('/sprites/', 1)[1])
            target = ROOT / target_uri.removeprefix('res://')
            if target.exists():
                raise ValueError('Refusing to overwrite existing PNG: ' + target_uri)
            digest = hashlib.sha256(source.read_bytes()).hexdigest()
            images[target_uri] = {'sha256': digest, 'source_archive': str(source.relative_to(ROOT)),
                                  'source_sha256': digest, 'color_processing': 'tone' if apply_tone else 'none'}
            text = text.replace('path="' + source_uri + '"', 'path="' + target_uri + '"')
        runtime_resource = 'res://assets/characters/' + character_path(id) + '/sprite_frames.tres'
        scene = scene.replace(role['resource'], runtime_resource)
        text = re.sub(r'\s+uid="uid://[^\"]+"', '', text)
        text = text.replace('[resource]\n', '[resource]\nmetadata/pixel_density = 2.0\n', 1)
        role = copy.deepcopy(role)
        role.update(resource=runtime_resource, scene='res://assets/characters/' + character_path(id) + '/animated_sprite.tscn', pixel_density=2)
        prepared.append((role, text, scene))
    catalog_path = ROOT / 'assets/characters/gallery_catalog.json'
    catalog = json.loads(catalog_path.read_text())
    if any(r['id'] in sources for r in catalog['roles']):
        raise ValueError('A resource was concurrently added to the current catalog')
    for target_uri, image in images.items():
        target = ROOT / target_uri.removeprefix('res://')
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / image['source_archive'], target)
    for role, text, scene in prepared:
        target = ROOT / 'assets/characters' / character_path(role['id'])
        target.mkdir(parents=True, exist_ok=True)
        (target / 'sprite_frames.tres').write_text(text)
        (target / 'animated_sprite.tscn').write_text(scene)
        catalog['roles'].append(role)
    configure(ROOT / 'assets/characters' / character_path(unit))
    catalog['roles'].sort(key=lambda r: r['id'])
    catalog['character_count'] = sum('parent_id' not in r for r in catalog['roles'])
    catalog['effect_count'] = len(catalog['roles']) - catalog['character_count']
    catalog['animation_count'] = sum(len(r['animations']) for r in catalog['roles'])
    manifest_path = catalog_path.with_name('asset_manifest.json')
    inventory = json.loads(manifest_path.read_text())
    inventory['roles'].update(signatures)
    inventory['images'].update(images)
    for key in ('character_count', 'effect_count', 'animation_count'):
        inventory[key] = catalog[key]
    dump(catalog_path, catalog)
    dump(manifest_path, inventory)
    for relative, digest in baseline.items():
        assert hashlib.sha256((ROOT / relative).read_bytes()).hexdigest() == digest, relative
    dump(manifest.parent / 'delivery.json', {'unit': unit, 'pixel_density': 2,
         'logical_canvas': config['canvas'], 'resource_canvas': [v * 2 for v in config['canvas']],
         'logical_pivot': config['pivot'], 'resource_pivot': [v * 2 for v in config['pivot']],
         'frame_count': len(images), 'roles': [r for r, _, _ in prepared],
         'processing_report': str((final / 'report.json').relative_to(ROOT)),
         'color_processing': 'tone' if apply_tone else 'none', 'preserved_files': len(baseline)})
    print(f'Published {unit}: {len(images)} frames / {len(prepared)} resources; preserved {len(baseline)} existing files.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--unit', required=True)
    parser.add_argument('--manifest', required=True, type=Path)
    parser.add_argument('--stamp', default='batch_98_113_20261028')
    parser.add_argument('--apply-tone', action='store_true', help='Explicit historical filter opt-in; disabled by default')
    args = parser.parse_args()
    if not re.fullmatch(r'[A-Za-z0-9_-]+', args.stamp):
        parser.error('stamp must be a single safe directory name')
    publish(args.unit, args.manifest, args.stamp, args.apply_tone)
