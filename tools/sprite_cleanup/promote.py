#!/usr/bin/env python3
"""Publish verified cleanup copies as game assets, retaining original artwork."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
from asset_paths import SOURCE_SPRITES, SOURCE_ANIMATIONS, WORK, uri, active_catalog

ROOT = Path(__file__).resolve().parents[2]
DEST = WORK / 'samurai_dark_v1'
URI = uri(DEST)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def without_uids(text):
    # A copied resource must never resolve a source texture through its original UID.
    return re.sub(r'\s+uid="uid://[^"]+"', '', text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, default=ROOT / '.local/outputs/sprite_cleanup/v1')
    args = parser.parse_args()
    report = json.loads((args.input / 'report.json').read_text())
    report['roles'] = active_catalog({'roles': report['roles']})['roles']
    gallery = active_catalog(json.loads((SOURCE_ANIMATIONS / 'gallery_catalog.json').read_text()))
    expected = {r['id'] for r in gallery['roles'] if 'parent_id' not in r}
    if {r['id'] for r in report['roles']} != expected:
        raise ValueError('Promotion requires a full cleanup report: run cleanup.py --all first')
    if report['style_sha256'] != digest(Path(__file__).with_name('style.json')):
        raise ValueError('Style changed since cleanup; regenerate a complete verified output first')
    textures = {}
    resources = {}
    # Validate the complete delivery before copying anything into assets.
    for role in report['roles']:
        for image in role['images']:
            source, cleaned = ROOT / image['source'], Path(image['output'])
            if digest(source) != image['source_sha256'] or digest(cleaned) != image['output_sha256']:
                raise ValueError('Image changed since cleanup: ' + image['source'])
            relative = source.relative_to(SOURCE_SPRITES)
            textures['res://' + cleaned.relative_to(ROOT).as_posix()] = (cleaned, relative)
        for resource in role['resources']:
            path = Path(resource)
            relative = path.relative_to(args.input.resolve() / 'animations')
            resources[relative.parent.as_posix()] = (path, relative)
    if set(resources) != {r['id'] for r in gallery['roles']}:
        raise ValueError('Missing character or effect animation resources')
    for cleaned, relative in textures.values():
        target = DEST / 'sprites' / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(cleaned, target)
    remap = {uri: URI + '/sprites/' + relative.as_posix() for uri, (_, relative) in textures.items()}
    for role, (resource, relative) in resources.items():
        text = without_uids(resource.read_text())
        for source in re.findall(r'path="(res://[^"]+\.png)"', text):
            if source not in remap:
                raise ValueError('Unmapped cleanup texture: ' + source)
            text = text.replace('path="' + source + '"', 'path="' + remap[source] + '"')
        target = DEST / 'animations' / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text)
        original_scene = SOURCE_ANIMATIONS / role / 'animated_sprite.tscn'
        text = without_uids(original_scene.read_text())
        text = text.replace('res://assets/animations/characters/' + role + '/sprite_frames.tres', URI + '/animations/' + role + '/sprite_frames.tres')
        target.with_name('animated_sprite.tscn').write_text(text)
    for filename in ['catalog.json', 'gallery_catalog.json']:
        catalog = active_catalog(json.loads((SOURCE_ANIMATIONS / filename).read_text()))
        for role in catalog['roles']:
            role['resource'] = URI + '/animations/' + role['id'] + '/sprite_frames.tres'
            role['scene'] = URI + '/animations/' + role['id'] + '/animated_sprite.tscn'
            for action in role['animations']:
                if 'source' in action:
                    action['source'] = action['source'].replace('res://assets/sprites/', URI + '/sprites/')
        (DEST / filename).write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n')
    for filename in ['palettes.json']:
        shutil.copyfile(args.input / filename, DEST / filename)
    (DEST / 'style.json').write_text(Path(__file__).with_name('style.json').read_text())
    (DEST / 'manifest.json').write_text(json.dumps({
        'style': report['style'], 'style_sha256': report['style_sha256'],
        'characters': len(report['roles']), 'textures': len(textures), 'resources': len(resources),
        'source_report': '.local/outputs/sprite_cleanup/v1/report.json',
        'originals': 'res://assets/animations/characters/',
    }, indent=2) + '\n')
    print(f'Published {len(textures)} textures and {len(resources)} animation scenes to {DEST}')


if __name__ == '__main__':
    main()
