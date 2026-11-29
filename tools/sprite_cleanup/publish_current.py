#!/usr/bin/env python3
"""Publish final textures to assets/sprites and one canonical animation directory."""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
import re
import shutil
from configure_pose_imports import configure
from PIL import Image
from asset_paths import character_path, ROOT, ARCHIVE, SOURCE_SPRITES, RUNTIME_SPRITES, RUNTIME_ANIMATIONS, V1, V3, resolve_version, version_dir
from asset_paths import active_catalog


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def texture_map(text):
    return dict((id, path) for path, id in re.findall(r'\[ext_resource type="Texture2D" path="([^\"]+)" id="([^\"]+)"\]', text))


def contract(text, scene, density):
    textures = texture_map(text)
    regions = {}
    for id, block in re.findall(r'\[sub_resource type="AtlasTexture" id="([^\"]+)"\](.*?)(?=\n\[|\Z)', text, re.S):
        region = re.search(r'region = Rect2\(([^)]+)\)', block)
        if region is None:
            raise ValueError('Atlas frame without explicit region: ' + id)
        regions[id] = [float(v.strip()) for v in region[1].split(',')][2:]
    animations = []
    pattern = r'"frames"\s*:\s*\[(.*?)\],\s*"loop"\s*:\s*(true|false|0|1),\s*"name"\s*:\s*&"([^\"]+)",\s*"speed"\s*:\s*([\d.eE+-]+)'
    for poses, loop, name, speed in re.findall(pattern, text, re.S):
        frames = []
        for duration, kind, id in re.findall(r'"duration"\s*:\s*([\d.eE+-]+),\s*"texture"\s*:\s*(SubResource|ExtResource)\("([^\"]+)"\)', poses):
            if kind == 'SubResource':
                size = regions[id]
            else:
                with Image.open(resolve_version(textures[id])) as image:
                    size = list(image.size)
            frames.append({'duration': float(duration), 'size': size})
        if not frames:
            raise ValueError('Animation has no recognized frames: ' + name)
        animations.append({'name': name, 'fps': float(speed), 'loop': loop in ['true', '1'], 'frames': frames})
    if not animations:
        raise ValueError('No animation definitions found')
    def vector(name, default):
        found = re.search(r'^'+name+r' = Vector2\(([^)]+)\)', scene, re.M)
        return [float(v.strip()) for v in found[1].split(',')] if found else default
    autoplay = re.search(r'^autoplay = "([^\"]*)"', scene, re.M)
    filtering = re.search(r'^texture_filter = (\d+)', scene, re.M)
    return {'pixel_density': density, 'animations': sorted(animations, key=lambda a:a['name']),
            'scene': {'scale': vector('scale', [1, 1]), 'offset': vector('offset', [0, 0]),
                      'centered': not bool(re.search(r'^centered = false', scene, re.M)),
                      'texture_filter': int(filtering[1]) if filtering else 0,
                      'autoplay': autoplay[1] if autoplay else ''}}


def publish(snapshot=None, color_mode='unfiltered'):
    # Re-resolve after the grade command creates a first working version.
    V1 = version_dir('samurai_dark_v1')
    if color_mode not in ('unfiltered', 'tone'):
        raise ValueError('Unknown color mode: ' + color_mode)
    V3 = version_dir('samurai_tone_v3' if color_mode == 'tone' else 'samurai_hd_v2')
    catalog = active_catalog(json.loads((V3 / 'gallery_catalog.json').read_text()))
    prepared, images, signatures = [], {}, {}
    for role in catalog['roles']:
        resource = resolve_version(role['resource'])
        scene = resolve_version(role['scene'])
        text, scene_text = resource.read_text(), scene.read_text()
        signatures[role['id']] = contract(text, scene_text, role.get('pixel_density', 1))
        replacements = {}
        for uri in texture_map(text).values():
            source = resolve_version(uri)
            # Both retained legacy and final graded assets share this structure.
            relative = Path(uri.split('/sprites/', 1)[1])
            target_uri = 'res://assets/characters/' + character_path(relative.as_posix())
            expected = {'sha256': sha(source), 'source_archive': str(source.relative_to(ROOT)),
                        'source_sha256': sha(source)}
            if target_uri in images and images[target_uri] != expected:
                raise ValueError('Conflicting texture destination: ' + target_uri)
            images[target_uri] = expected
            replacements[uri] = target_uri
        prepared.append((copy.deepcopy(role), text, scene_text, replacements))
    if snapshot:
        original = json.loads(Path(snapshot).read_text())
        if original != signatures:
            mismatches = [id for id in signatures if original.get(id) != signatures[id]]
            raise ValueError('Native animation contract mismatch: ' + repr(mismatches[:8]))
    current = RUNTIME_ANIMATIONS / 'gallery_catalog.json'
    if current.is_file():
        existing = {role['id'] for role in json.loads(current.read_text())['roles']}
        missing = existing - set(signatures)
        if missing:
            raise ValueError('Working export omits published resources; use per-character publishing instead: ' + repr(sorted(missing)[:8]))
    # All input hashes and contracts have been checked before updating runtime files.
    for uri, image in images.items():
        relative = Path(uri.removeprefix('res://assets/characters/'))
        target = RUNTIME_SPRITES / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / image['source_archive'], target)
        original_import = SOURCE_SPRITES / (relative.as_posix() + '.import')
        target_import = Path(str(target) + '.import')
        if original_import.exists() and not target_import.exists():
            shutil.copyfile(original_import, target_import)
    configure(RUNTIME_SPRITES)
    for role, text, scene_text, replacements in prepared:
        target = RUNTIME_ANIMATIONS / character_path(role['id'])
        target.mkdir(parents=True, exist_ok=True)
        for old, new in replacements.items():
            text = text.replace('path="'+old+'"', 'path="'+new+'"')
        text = re.sub(r'\s+uid="uid://[^\"]+"', '', text)
        text = re.sub(r'^metadata/pixel_density = .*\n', '', text, flags=re.M)
        text = text.replace('[resource]\n', '[resource]\nmetadata/pixel_density = '+str(float(role.get('pixel_density', 1)))+'\n', 1)
        (target / 'sprite_frames.tres').write_text(text)
        source_scene = role['resource']
        new_resource = 'res://assets/characters/' + character_path(role['id']) + '/sprite_frames.tres'
        scene_text = re.sub(r'\s+uid="uid://[^\"]+"', '', scene_text)
        (target / 'animated_sprite.tscn').write_text(scene_text.replace(source_scene, new_resource))
    for filename, source in [('catalog.json', V1), ('gallery_catalog.json', V3)]:
        values = active_catalog(json.loads((source / filename).read_text()))
        for role in values['roles']:
            role['resource'] = 'res://assets/characters/' + character_path(role['id']) + '/sprite_frames.tres'
            role['scene'] = 'res://assets/characters/' + character_path(role['id']) + '/animated_sprite.tscn'
            role['pixel_density'] = signatures[role['id']]['pixel_density']
            for action in role['animations']:
                if 'source' in action:
                    action['source'] = 'res://assets/characters/' + character_path(action['source'].split('/sprites/', 1)[1])
        (RUNTIME_ANIMATIONS / filename).write_text(json.dumps(values, ensure_ascii=False, indent=2)+'\n')
    manifest = {'schema_version': 1, 'roles': signatures, 'images': images,
                'archive': str(ARCHIVE.relative_to(ROOT)), 'character_count': catalog['character_count'],
                'effect_count': catalog['effect_count'], 'animation_count': catalog['animation_count']}
    manifest['color_policy'] = {'default': 'none' if color_mode == 'unfiltered' else 'tone',
                                'preserve_legacy_sheets': True}
    (RUNTIME_ANIMATIONS / 'asset_manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+'\n')
    print(f'Published {len(images)} textures / {len(prepared)} animation resources to canonical assets directories.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--snapshot', type=Path, help='Optional native before-move animation contract')
    parser.add_argument('--color-mode', choices=['unfiltered', 'tone'], default='unfiltered',
                        help='Publish C exports directly; tone is a historical opt-in')
    args = parser.parse_args()
    publish(args.snapshot, args.color_mode)
