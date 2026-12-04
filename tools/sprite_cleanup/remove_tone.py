"""Restore pre-filter C exports selected by stable sprite-list IDs, without resampling."""
import argparse
from contextlib import closing
import hashlib
import json
from pathlib import Path
import shutil

from PIL import Image
import openpyxl

from asset_paths import ROOT, character_path


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def unfiltered_path(value):
    return (value.replace('samurai_tone_v3', 'samurai_hd_v2')
            .replace('_tone/', '_hd/').replace('ronin_tone_', 'ronin_hd_'))


def restore(project, source_root, workbook, minimum, maximum, output, apply=False):
    project, source_root, output = map(lambda p: Path(p).resolve(), (project, source_root, output))
    with closing(openpyxl.load_workbook(workbook, read_only=True, data_only=True)) as book:
        sheet = book['sprite list']
        units = {row[5]: {'number': row[0], 'name': row[3]}
                 for row in sheet.iter_rows(min_row=2, values_only=True)
                 if isinstance(row[0], int) and minimum <= row[0] <= maximum}
    if not units:
        raise ValueError('No character IDs selected')
    by_folder = {character_path(unit): unit for unit in units}
    manifest_path = project / 'assets/characters/asset_manifest.json'
    if not manifest_path.exists():
        manifest_path = project / 'assets/animations/characters/asset_manifest.json'
    inventory = json.loads(manifest_path.read_text())
    jobs, skipped, reports = [], [], {}
    for uri, entry in inventory['images'].items():
        if uri.startswith('res://assets/characters/'):
            category, folder, filename = uri.removeprefix('res://assets/characters/').split('/', 2)
            unit = by_folder.get(category + '/' + folder, '')
            relative = unit + '/' + filename
        else:
            relative = uri.removeprefix('res://assets/sprites/')
            unit = '/'.join(relative.split('/')[:3])
        if unit not in units:
            continue
        target = project / uri.removeprefix('res://')
        if sha(target) != entry['sha256']:
            raise ValueError('Published PNG differs from manifest; preserve local edits: ' + uri)
        previous = entry['source_archive']
        path = unfiltered_path(previous)
        if path == previous:
            skipped.append(uri)
            continue
        candidates = [source_root / path, project / path]
        prefix = '.tools/sprite_cleanup/work/versions/'
        if path.startswith(prefix):
            candidates += [root / 'archive/character_assets_20261026/versions' / path[len(prefix):]
                           for root in (source_root, project)]
        source = next((p for p in candidates if p.is_file()), None)
        if source is None:
            raise FileNotFoundError('Pre-filter export missing: ' + path)
        version = Path(source.as_posix().rsplit('/sprites/', 1)[0])
        report = version / 'report.json'
        if report not in reports:
            data = json.loads(report.read_text())
            reports[report] = {frame['output'].split('/sprites/', 1)[1]: frame['sha256']
                               for role in data['roles'] for frame in role['frames']}
        digest = sha(source)
        if reports[report].get(relative) != digest:
            raise ValueError('Pre-filter export differs from its HD report: ' + str(source))
        with Image.open(source) as before, Image.open(target) as after:
            if before.size != after.size or before.mode != 'RGBA' or after.mode != 'RGBA':
                raise ValueError('Canvas or RGBA mode changed: ' + uri)
            if before.getchannel('A').tobytes() != after.getchannel('A').tobytes():
                raise ValueError('Pre-filter alpha differs from published alpha: ' + uri)
        jobs.append((uri, target, source, path, digest))
    if not jobs:
        return {'selected_characters': len(units), 'restored_images': 0,
                'already_unfiltered_images': len(skipped)}
    if not apply:
        return {'selected_characters': len(units), 'ready_images': len(jobs),
                'already_unfiltered_images': len(skipped)}
    output.mkdir(parents=True, exist_ok=True)
    if (output / 'before').exists():
        raise ValueError('Use a fresh report directory; previous recovery files exist')
    # Validate every source first, then preserve all current bytes before overwriting any PNG.
    for _, target, _, _, _ in jobs:
        backup = output / 'before' / target.relative_to(project)
        backup.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(target, backup)
    shutil.copy2(manifest_path, output / 'asset_manifest.before.json')
    for uri, target, source, path, digest in jobs:
        entry = inventory['images'][uri]
        if not (project / path).is_file():
            (project / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, project / path)
        shutil.copy2(source, target)
        entry['previous_color_source'] = {key: entry[key] for key in ('sha256', 'source_archive', 'source_sha256')}
        entry.update(sha256=digest, source_archive=path, source_sha256=digest, color_processing='none')
    inventory['color_policy'] = {'default': 'none', 'updated_date': '2026-10-30',
                                 'selection': f'sprite_list IDs {minimum}-{maximum}',
                                 'preserve_legacy_sheets': True}
    manifest_path.write_text(json.dumps(inventory, ensure_ascii=False, indent=2) + '\n')
    result = {'selected_characters': len(units), 'restored_characters': sorted({
        by_folder['/'.join(uri.removeprefix('res://assets/characters/').split('/')[:2])]
        if uri.startswith('res://assets/characters/') else '/'.join(uri.removeprefix('res://assets/sprites/').split('/')[:3])
        for uri, *_ in jobs}),
        'restored_images': len(jobs), 'already_unfiltered_images': len(skipped),
        'units': units, 'images': {uri: {'before_sha256': inventory['images'][uri]['previous_color_source']['sha256'],
                                      'after_sha256': digest, 'source': path}
                                 for uri, _, _, path, digest in jobs}}
    (output / 'report.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n')
    return {key: value for key, value in result.items() if key not in ('units', 'images', 'restored_characters')}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project-root', type=Path, default=ROOT)
    parser.add_argument('--source-root', type=Path, default=ROOT)
    parser.add_argument('--workbook', type=Path, default=ROOT / 'archive/characters/workbook_20261129/docs/animation/sprite/sprite_list.xlsx')
    parser.add_argument('--min-id', type=int, default=39)
    parser.add_argument('--max-id', type=int, default=128)
    parser.add_argument('--output', type=Path, default=ROOT / '.local/outputs/remove-sprite-filters-20261030')
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    print(json.dumps(restore(args.project_root, args.source_root, args.workbook, args.min_id,
                             args.max_id, args.output, args.apply), ensure_ascii=False))
