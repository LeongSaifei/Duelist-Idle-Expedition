#!/usr/bin/env python3
"""Bake the reference filter stack into NEW single-pose assets only.

Uses native macOS Core Image; never filters legacy sheets or re-filters outputs.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
import platform
import re
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw
from asset_paths import ROOT, V2 as SOURCE, WORK, uri, resolve_version
from asset_paths import active_catalog, is_active_role

DEST = WORK / 'samurai_tone_v3'
URI = uri(DEST)
PROFILE = Path(__file__).with_name('tone_profile.json')
SWIFT = Path(__file__).with_name('apply_tone.swift')
BINARY = ROOT / '.tools/sprite_cleanup/apply_tone'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def preserve_alpha(source, filtered):
    original = np.array(source.convert('RGBA'))
    graded = np.array(filtered.convert('RGBA'))
    if original.shape != graded.shape:
        raise ValueError('Core Image changed the canvas dimensions')
    graded[:, :, 3] = original[:, :, 3]
    invisible = original[:, :, 3] == 0
    graded[invisible, :3] = original[invisible, :3]
    return Image.fromarray(graded)


def native_engine():
    if platform.system() != 'Darwin':
        raise ValueError('Rebuilding this exact filter stack requires macOS Core Image. Baked game PNGs run on every platform.')
    BINARY.parent.mkdir(parents=True, exist_ok=True)
    if not BINARY.exists() or BINARY.stat().st_mtime_ns < SWIFT.stat().st_mtime_ns:
        subprocess.run(['xcrun', 'swiftc', '-O', str(SWIFT), '-o', str(BINARY)], check=True)
    return BINARY


def preview(report):
    names = ['Treant', 'Ballista', 'Banshee', 'DrownedCaptain', 'Windrunner', 'SilverWolf']
    roles = sorted(report['roles'], key=lambda r: names.index(r['id'].split('/')[-1]) if r['id'].split('/')[-1] in names else len(names))[:6]
    if not roles:
        return
    canvas = Image.new('RGB', (960, ((len(roles)+1)//2)*290), '#e7dcc1')
    for index, role in enumerate(roles):
        frame = next((f for f in role['frames'] if f['action'].lower() == 'idle'), role['frames'][0])
        before = Image.open(resolve_version(frame['source_hd'])).convert('RGBA')
        after = Image.open(resolve_version(frame['output'])).convert('RGBA')
        box = before.getchannel('A').getbbox()
        b, a = before.crop(box), after.crop(box)
        factor = max(1, min(3, 200 // max(b.size)))
        b, a = [im.resize((im.width*factor, im.height*factor), Image.Resampling.NEAREST) for im in (b, a)]
        tile = Image.new('RGB', (480, 290), '#e7dcc1')
        draw = ImageDraw.Draw(tile)
        draw.text((12, 10), role['id'], fill='#43382d')
        draw.text((12, 30), 'BEFORE / C EXPORT', fill='#806e57')
        draw.text((252, 30), 'AFTER / REFERENCE TONE', fill='#914b3c')
        for offset, image in [(0, b), (240, a)]:
            tile.paste(image, (offset+(240-image.width)//2, 58+(220-image.height)//2), image)
        canvas.paste(tile, ((index%2)*480, (index//2)*290))
    output = ROOT / '.local/outputs/readability-study/tone-comparison.png'
    output.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(output)
    canvas.crop((0, 0, 960, 290)).save(output.with_name('tone-focus.png'))


def run(rebuild=False, profile_path=PROFILE):
    if DEST.exists() and any(DEST.iterdir()) and not rebuild:
        raise ValueError('Tone output already exists; use --rebuild. Input always comes from the ungraded HD export.')
    profile = json.loads(profile_path.read_text())
    source_report = json.loads((SOURCE / 'report.json').read_text())
    source_report['roles'] = [role for role in source_report['roles'] if is_active_role(role['id'])]
    source_report['frame_count'] = sum(len(role['frames']) for role in source_report['roles'])
    source_report['preserved_sheet_resources'] = [id for id in source_report.get('preserved_sheet_resources', []) if is_active_role(id)]
    catalog = active_catalog(json.loads((SOURCE / 'gallery_catalog.json').read_text()))
    jobs, frames = [], []
    # Resolve and hash every input before producing any game output.
    for role in source_report['roles']:
        for frame in role['frames']:
            source = resolve_version(frame['output'])
            if sha(source) != frame['sha256']:
                raise ValueError('HD input changed since export: ' + str(source))
            jobs.append({'input': str(source), 'density': role['pixel_density']})
            frames.append((role['id'], frame, source))
    engine = native_engine()
    with tempfile.TemporaryDirectory(prefix='duelist-tone-') as folder:
        temp = Path(folder)
        for index, job in enumerate(jobs):
            job['output'] = str(temp / f'{index:04d}.png')
        request = temp / 'request.json'
        request.write_text(json.dumps({'profile': profile, 'jobs': jobs}))
        subprocess.run([str(engine), str(request)], check=True)
        report = copy.deepcopy(source_report)
        report['method'] += ' -> screenshot reference Core Image stack'
        report['tone_profile_sha256'] = sha(profile_path)
        report['tone_profile'] = profile
        role_map = {r['id']: r for r in report['roles']}
        for role in role_map.values():
            role['frames'] = []
        for job, (id, frame, source) in zip(jobs, frames, strict=True):
            source_uri = frame['output']
            relative = source.relative_to(SOURCE / 'sprites')
            target = DEST / 'sprites' / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with Image.open(source) as original, Image.open(job['output']) as filtered:
                output = preserve_alpha(original, filtered)
            output.save(target)
            entry = copy.deepcopy(frame)
            entry['source_hd'] = source_uri
            entry['source_hd_sha256'] = frame['sha256']
            entry['output'] = URI + '/sprites/' + relative.as_posix()
            entry['sha256'] = sha(target)
            role_map[id]['frames'].append(entry)
        source_prefix = 'res://' + SOURCE.relative_to(ROOT).as_posix()
        ids = set(role_map)
        for role in catalog['roles']:
            if role['id'] not in ids:
                continue
            role['resource'] = str(role['resource']).replace(source_prefix, URI).replace('res://assets/pixel_style/samurai_hd_v2', URI)
            role['scene'] = str(role['scene']).replace(source_prefix, URI).replace('res://assets/pixel_style/samurai_hd_v2', URI)
            for filename in ['sprite_frames.tres', 'animated_sprite.tscn']:
                source = SOURCE / 'animations' / role['id'] / filename
                target = DEST / 'animations' / role['id'] / filename
                target.parent.mkdir(parents=True, exist_ok=True)
                text = re.sub(r'\s+uid="uid://[^\"]+"', '', source.read_text())
                target.write_text(text.replace(source_prefix, URI).replace('res://assets/pixel_style/samurai_hd_v2', URI))
        (DEST / 'gallery_catalog.json').write_text(json.dumps(catalog, ensure_ascii=False, indent=2)+'\n')
        (DEST / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
        (DEST / 'tone_profile.json').write_text(profile_path.read_text())
        preview(report)
    from publish_current import publish
    publish(color_mode='tone')
    print(f'Applied reference tone to {len(jobs)} PNGs / {len(role_map)} resources. Legacy sheets untouched.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rebuild', action='store_true')
    parser.add_argument('--profile', type=Path, default=PROFILE)
    args = parser.parse_args()
    try:
        run(args.rebuild, args.profile)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error)+'\n')
