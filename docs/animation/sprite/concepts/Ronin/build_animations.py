#!/usr/bin/env python3
"""Export Ronin through the existing pipeline without rebuilding other units."""
from pathlib import Path
import copy
import hashlib
import importlib.util
import json
import re
import shutil
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
UNIT = 'Humans/Samurai/Ronin'
sys.path.insert(0, str(ROOT / 'tools/sprite_cleanup'))
import build_hd
import grade_hd
import publish_current
from asset_paths import uri


def dump(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')


def main():
    baseline = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
                for directory in ('assets/sprites', 'assets/animations/characters')
                for p in (ROOT / directory).rglob('*') if p.is_file()
                and p.name not in ('gallery_catalog.json', 'asset_manifest.json')}
    work = ROOT / '.tools/sprite_cleanup/work'
    staged_images = work / 'source/sprites' / UNIT
    staged_animations = work / 'source/animations/characters' / UNIT
    if staged_images.exists() or staged_animations.exists():
        raise ValueError('Ronin staging already exists; preserve it before rebuilding.')
    spec = importlib.util.spec_from_file_location('anchored_export', ROOT / '.agents/skills/sprite-forge/scripts/export_animation.py')
    exporter = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(exporter)
    exporter.export(HERE / 'animation.json', staged_images, staged_animations, ROOT, dry_run=True)
    exporter.export(HERE / 'animation.json', staged_images, staged_animations, ROOT)

    # Keep shared working versions and all existing runtime resources untouched.
    hd = work / 'versions/ronin_hd_20261028'
    tone = work / 'versions/ronin_tone_20261028'
    build_hd.DEST = hd
    build_hd.URI = uri(hd)
    build_hd.collect_sources = lambda: {UNIT: staged_animations / 'sprite_frames.tres'}
    build_hd.run()
    grade_hd.SOURCE = hd
    grade_hd.DEST = tone
    grade_hd.URI = uri(tone)
    grade_hd.preview = lambda report: None
    original_publish = publish_current.publish
    publish_current.publish = lambda: None
    try:
        grade_hd.run()
    finally:
        publish_current.publish = original_publish

    report = json.loads((tone / 'report.json').read_text())
    role = next(r for r in json.loads((tone / 'gallery_catalog.json').read_text())['roles'] if r['id'] == UNIT)
    source_resource = tone / 'animations' / UNIT / 'sprite_frames.tres'
    source_scene = source_resource.with_name('animated_sprite.tscn')
    text, scene = source_resource.read_text(), source_scene.read_text()
    signature = publish_current.contract(text, scene, 2)
    textures = publish_current.texture_map(text)
    new_images = {}
    for source_uri in textures.values():
        source = ROOT / source_uri.removeprefix('res://')
        relative = source_uri.split('/sprites/', 1)[1]
        target_uri = 'res://assets/sprites/' + relative
        target = ROOT / target_uri.removeprefix('res://')
        if target.exists():
            raise ValueError('Refusing to overwrite an existing sprite: ' + str(target))
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        new_images[target_uri] = {'sha256': digest, 'source_archive': str(source.relative_to(ROOT)), 'source_sha256': digest}
        text = text.replace('path="' + source_uri + '"', 'path="' + target_uri + '"')
    text = re.sub(r'\s+uid="uid://[^\"]+"', '', text)
    text = text.replace('[resource]\n', '[resource]\nmetadata/pixel_density = 2.0\n', 1)
    animation_dir = ROOT / 'assets/animations/characters' / UNIT
    animation_dir.mkdir(parents=True, exist_ok=True)
    (animation_dir / 'sprite_frames.tres').write_text(text)
    runtime_resource = 'res://assets/animations/characters/' + UNIT + '/sprite_frames.tres'
    (animation_dir / 'animated_sprite.tscn').write_text(scene.replace(role['resource'], runtime_resource))
    role = copy.deepcopy(role)
    role['resource'] = runtime_resource
    role['scene'] = 'res://assets/animations/characters/' + UNIT + '/animated_sprite.tscn'
    role['pixel_density'] = 2
    catalog_path = ROOT / 'assets/animations/characters/gallery_catalog.json'
    catalog = json.loads(catalog_path.read_text())
    assert not any(r['id'] == UNIT for r in catalog['roles'])
    catalog['roles'].append(role)
    catalog['roles'].sort(key=lambda r: r['id'])
    catalog['character_count'] = sum('parent_id' not in r for r in catalog['roles'])
    catalog['effect_count'] = len(catalog['roles']) - catalog['character_count']
    catalog['animation_count'] = sum(len(r['animations']) for r in catalog['roles'])
    dump(catalog_path, catalog)
    manifest_path = catalog_path.with_name('asset_manifest.json')
    manifest = json.loads(manifest_path.read_text())
    manifest['roles'][UNIT] = signature
    manifest['images'].update(new_images)
    for key in ('character_count', 'effect_count', 'animation_count'):
        manifest[key] = catalog[key]
    dump(manifest_path, manifest)
    dump(HERE / 'delivery.json', {'unit': UNIT, 'logical_canvas': [162, 162], 'resource_canvas': [324, 324], 'logical_pivot': [81, 101], 'resource_pivot': [162, 202], 'pixel_density': 2, 'frame_count': report['frame_count'], 'animations': role['animations'], 'tone_report': str((tone / 'report.json').relative_to(ROOT))})
    for relative, digest in baseline.items():
        assert hashlib.sha256((ROOT / relative).read_bytes()).hexdigest() == digest, relative
    print('Preserved existing runtime files byte-for-byte:', len(baseline))
    print('Published only Ronin:', report['frame_count'], 'frames')


if __name__ == '__main__':
    main()
