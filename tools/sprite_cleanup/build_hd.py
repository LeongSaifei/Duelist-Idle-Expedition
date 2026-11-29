#!/usr/bin/env python3
"""C export: re-render single-pose assets from raw masters at 2x pixel density.

Legacy multi-frame PNG sheets keep their existing resources and bytes.
Requires local master PNGs referenced by the original export reports.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re

import numpy as np
from PIL import Image
from asset_paths import SOURCE_ANIMATIONS, STAGED_ANIMATIONS, V1, WORK, uri, is_active_role, active_catalog
import cleanup

ROOT = cleanup.ROOT
SOURCE = SOURCE_ANIMATIONS
BASE = V1
DEST = WORK / 'samurai_hd_v2'
URI = uri(DEST)
DENSITY = 2


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def master_path(value):
    original = Path(value)
    if original.is_file():
        return original
    # Original authoring reports may contain the author's absolute project path.
    marker = '/docs/'
    if marker in value:
        relocated = ROOT / 'docs' / value.split(marker, 1)[1]
        if relocated.is_file():
            return relocated
    raise ValueError(f'Missing master PNG: {value}. Restore the authoring masters; do not upscale the small game PNG.')


def render_pose(image, frame, canvas, pivot, alpha_threshold=1):
    scale = float(frame['scale']) * DENSITY
    scaled = image.convert('RGBA').resize(tuple(max(1, round(v * scale)) for v in image.size), Image.Resampling.BOX)
    origin = tuple(round(pivot[i] + frame['offset'][i] * DENSITY - frame['source_anchor'][i] * scale) for i in (0, 1))
    bounds = scaled.getchannel('A').point(lambda a: 255 if a >= alpha_threshold else 0).getbbox()
    if bounds:
        visible = (origin[0] + bounds[0], origin[1] + bounds[1], origin[0] + bounds[2], origin[1] + bounds[3])
        if min(visible[:2]) < 0 or visible[2] > canvas[0] or visible[3] > canvas[1]:
            raise ValueError(f'Pose exceeds its fixed canvas: {visible} vs {canvas}')
    result = Image.new('RGBA', canvas)
    if bounds:
        result.alpha_composite(scaled.crop(bounds), (origin[0] + bounds[0], origin[1] + bounds[1]))
    return result


def role_processing(defaults, report):
    """Retain authored color/alpha constraints when rebuilding mixed styles."""
    overrides = report.get('processing', {})
    if not isinstance(overrides, dict) or set(overrides) - {'character_colors','alpha_mode','alpha_threshold'}:
        raise ValueError('Unsupported per-role processing settings')
    result = {**defaults, **overrides}
    if type(result['character_colors']) is not int or not 1 <= result['character_colors'] <= len(result['palette']):
        raise ValueError('Invalid per-role color budget')
    if 'alpha_threshold' in result and (type(result['alpha_threshold']) is not int or not 1 <= result['alpha_threshold'] <= 255):
        raise ValueError('Invalid per-role alpha threshold')
    if 'alpha_mode' in overrides and overrides['alpha_mode'] != 'binary':
        raise ValueError('Only an explicit binary-alpha override is supported')
    return result


def collect_sources():
    """Staged new/revised units override matching archive IDs without editing history."""
    resources = {}
    for root in [SOURCE, STAGED_ANIMATIONS]:
        for resource in sorted(root.rglob('sprite_frames.tres')):
            id = resource.parent.relative_to(root).as_posix()
            parts = id.split('/')
            if len(parts) < 2 or parts[0] not in ['Humans', 'Monsters', 'Familiars']:
                raise ValueError('Expected Category/Subclass/Unit[/Effect]: ' + id)
            if not is_active_role(id):
                continue
            resources[id] = resource
    return resources


def run(rebuild=False):
    if DEST.exists() and any(DEST.iterdir()) and not rebuild:
        raise ValueError('HD directory already exists; use --rebuild to regenerate managed outputs')
    config = json.loads(cleanup.STYLE.read_text())
    palette = np.array([tuple(bytes.fromhex(c)) for c in config['palette']], dtype=np.uint8)
    labs = cleanup.oklab(palette)
    plans, preserved = [], []
    # Preflight all sources and exact texture coverage before writing output.
    for id, resource in sorted(collect_sources().items()):
        if 'type="AtlasTexture"' in resource.read_text():
            preserved.append(id)
            continue
        report = json.loads(resource.with_name('export_report.json').read_text())
        frames = report['frames']
        originals = set(re.findall(r'path="(res://[^\"]+\.png)"', resource.read_text()))
        if {f['output'] for f in frames} != originals:
            raise ValueError('Export report does not cover current frame textures: ' + id)
        for frame in frames:
            frame['_master'] = master_path(frame['source'])
        plans.append((id, report, resource))
    source_fingerprints = {}
    report = {'method': 'C: master -> BOX area reduction -> fixed palette -> bounded cleanup',
              'pixel_density': DENSITY, 'style_sha256': sha(cleanup.STYLE),
              'preserved_sheet_resources': preserved, 'roles': [], 'frame_count': 0}
    subsets = {}
    for id, original, source_resource in plans:
        effective = role_processing(config, original)
        canvas = tuple(v * DENSITY for v in original['canvas'])
        pivot = tuple(v * DENSITY for v in original['pivot'])
        poses, histogram = [], np.zeros(len(palette))
        for frame in original['frames']:
            source = frame['_master']
            with Image.open(source) as raw:
                pose = render_pose(raw, frame, canvas, pivot,
                    effective.get('alpha_threshold',128) if effective.get('alpha_mode') == 'binary' else 1)
            poses.append((frame, pose))
            histogram += cleanup.palette_histogram(pose, labs, effective.get('alpha_threshold', 1))
        indices = cleanup.choose_palette(histogram, labs, effective['character_colors'])
        subsets[id] = indices
        chosen = palette[indices]
        entry = {'id': id, 'pixel_density': DENSITY, 'canvas': canvas, 'pivot': pivot, 'source_report': str(source_resource.with_name('export_report.json').relative_to(ROOT)), 'processing': original.get('processing',{}), 'frames': []}
        for frame, pose in poses:
            after, _ = cleanup.clean_frame(pose, chosen, effective)
            if effective.get('alpha_mode') == 'binary' and frame.get('visible_bounds') is not None and after.getchannel('A').getbbox() is None:
                raise ValueError(f"Visible pose disappeared after binary-alpha reduction: {id}/{frame['action']}/{frame['frame']}")
            relative = Path(frame['output'].split('/sprites/', 1)[1])
            target = DEST / 'sprites' / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            after.save(target)
            source = frame['_master']
            key = source.relative_to(ROOT).as_posix()
            if key not in source_fingerprints:
                source_fingerprints[key] = sha(source)
            entry['frames'].append({'action': frame['action'], 'frame': frame['frame'],
                                    'master': key, 'output': URI + '/sprites/' + relative.as_posix(),
                                    'sha256': sha(target), 'master_sha256': source_fingerprints[key],
                                    'source_anchor': frame['source_anchor'], 'offset': frame['offset'],
                                    'master_scale': frame['scale'] * DENSITY})
        # Animation definitions are copied verbatim, only texture paths change.
        target = DEST / 'animations' / id / 'sprite_frames.tres'
        target.parent.mkdir(parents=True, exist_ok=True)
        staged = source_resource.is_relative_to(STAGED_ANIMATIONS)
        template = source_resource if staged else BASE / 'animations' / id / 'sprite_frames.tres'
        source_text = template.read_text()
        text = source_text
        text = re.sub(r'\s+uid="uid://[^\"]+"', '', text)
        for texture_uri in re.findall(r'path="(res://[^\"]+\.png)"', text):
            relative = texture_uri.split('/sprites/', 1)[1]
            text = text.replace('path="'+texture_uri+'"', 'path="'+URI+'/sprites/'+relative+'"')
        target.write_text(text)
        template_scene = template.with_name('animated_sprite.tscn')
        source_scene = template_scene.read_text()
        text = source_scene
        text = re.sub(r'\s+uid="uid://[^\"]+"', '', text)
        text = re.sub(r'(\[ext_resource type="SpriteFrames" path=")[^\"]+("[^\n]*\])', lambda m: m[1] + URI + '/animations/' + id + '/sprite_frames.tres' + m[2], text)
        text = re.sub(r'^offset = Vector2\([^\n]+\)$', f'offset = Vector2({-pivot[0]}, {-pivot[1]})', text, flags=re.M)
        text = text.replace('texture_filter = 1\n', 'texture_filter = 1\nscale = Vector2(0.5, 0.5)\n')
        target.with_name('animated_sprite.tscn').write_text(text)
        report['roles'].append(entry)
        report['frame_count'] += len(poses)
        print(f'{id}: {len(poses)} master poses -> {canvas[0]}x{canvas[1]}', flush=True)
    updated = {id for id, _, _ in plans}
    catalog = active_catalog(json.loads((BASE / 'gallery_catalog.json').read_text()))
    by_id = {entry['id']: entry for entry in catalog['roles']}
    from publish_current import contract
    for id, original, resource in plans:
        if id not in by_id or resource.is_relative_to(STAGED_ANIMATIONS):
            signature = contract(resource.read_text(), resource.with_name('animated_sprite.tscn').read_text(), 1)
            replacement = {'id': id, 'name': id.split('/')[-1], 'animations': [
                {'name': a['name'], 'frame_count': len(a['frames']), 'fps': a['fps'], 'loop': a['loop']}
                for a in signature['animations']]}
            parent = id.rpartition('/')[0]
            if parent in updated or parent in by_id:
                replacement['parent_id'] = parent
            by_id[id] = replacement
    catalog['roles'] = sorted(by_id.values(), key=lambda r:r['id'])
    catalog['character_count'] = sum('parent_id' not in r for r in catalog['roles'])
    catalog['effect_count'] = len(catalog['roles']) - catalog['character_count']
    catalog['animation_count'] = sum(len(r['animations']) for r in catalog['roles'])
    for entry in catalog['roles']:
        density = DENSITY if entry['id'] in updated else 1
        entry['pixel_density'] = density
        if density > 1:
            entry['resource'] = URI + '/animations/' + entry['id'] + '/sprite_frames.tres'
            entry['scene'] = URI + '/animations/' + entry['id'] + '/animated_sprite.tscn'
    (DEST / 'gallery_catalog.json').write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n')
    (DEST / 'palettes.json').write_text(json.dumps(subsets, indent=2) + '\n')
    (DEST / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    (DEST / 'style.json').write_text(cleanup.STYLE.read_text())
    print(f'Updated {len(plans)} single-pose resources / {report["frame_count"]} frames; {len(preserved)} legacy sheets unchanged.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rebuild', action='store_true')
    args = parser.parse_args()
    try:
        run(args.rebuild)
    except (ValueError, OSError) as error:
        parser.exit(1, str(error) + '\n')
