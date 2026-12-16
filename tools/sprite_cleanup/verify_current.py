"""Audit canonical image bytes and optional byte-preserved authoring archives."""
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
import re
from pathlib import Path
from asset_paths import ROOT, ARCHIVE, RUNTIME_ANIMATIONS, character_path

_RES_PNG_RE = re.compile(r'path="(res://assets/characters/[^"]+\.png)"')


def verify_archived_files(directory: Path) -> int:
    archive = json.loads((directory / 'archive_manifest.json').read_text())
    def verify_entry(item):
        relative, expected = item
        assert '.DS_Store' not in Path(relative).parts, f'Finder metadata must not be archived: {relative}'
        path = directory / relative
        assert not path.is_symlink(), f'Archive must contain self-contained files, not symlinks: {path}'
        assert path.is_file(), f'Archive file missing: {path}'
        assert hashlib.sha256(path.read_bytes()).hexdigest() == expected, path
    with ThreadPoolExecutor(max_workers=12) as pool:
        list(pool.map(verify_entry, archive['files'].items()))
    return len(archive['files'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', action='store_true')
    args = parser.parse_args()
    manifest = json.loads((RUNTIME_ANIMATIONS / 'asset_manifest.json').read_text())
    verified_pngs = 0
    if 'images' in manifest:
        def verify_image(item):
            uri, expected = item
            path = ROOT / uri.removeprefix('res://')
            assert uri.startswith('res://assets/characters/'), uri
            assert hashlib.sha256(path.read_bytes()).hexdigest() == expected['sha256'], path
        with ThreadPoolExecutor(max_workers=12) as pool:
            list(pool.map(verify_image, manifest['images'].items()))
        verified_pngs = len(manifest['images'])
    else:
        assert 'roles' in manifest and manifest['roles'], 'asset_manifest.json missing roles'
        for role_id in manifest['roles']:
            role_dir = RUNTIME_ANIMATIONS / character_path(role_id)
            assert (role_dir / 'sprite_frames.tres').is_file(), f'Missing sprite_frames.tres for {role_id}: {role_dir}'
            assert (role_dir / 'animated_sprite.tscn').is_file(), f'Missing animated_sprite.tscn for {role_id}: {role_dir}'
    for filename in ['catalog.json', 'gallery_catalog.json']:
        catalog = json.loads((RUNTIME_ANIMATIONS / filename).read_text())
        for role in catalog['roles']:
            assert role['resource'].startswith('res://assets/characters/'), role['id']
            assert role['scene'].startswith('res://assets/characters/'), role['id']
    referenced_pngs: set[str] = set()
    def verify_resource(path):
        references = set()
        text = path.read_text()
        assert 'res://archive/' not in text and 'res://assets/pixel_style/' not in text and 'res://.tools/' not in text, path
        if path.suffix == '.tres':
            for uri in _RES_PNG_RE.findall(text):
                png_path = ROOT / uri.removeprefix('res://')
                assert png_path.is_file() and png_path.stat().st_size > 0, f'Missing runtime sprite PNG: {uri}'
                references.add(uri)
        return references

    resources = (path for path in RUNTIME_ANIMATIONS.rglob('*') if path.suffix in ['.tres', '.tscn'])
    with ThreadPoolExecutor(max_workers=12) as pool:
        for references in pool.map(verify_resource, resources):
            referenced_pngs.update(references)
    if not verified_pngs:
        verified_pngs = len(referenced_pngs)
    print(f'Canonical runtime: {verified_pngs} exact PNGs / {len(manifest["roles"])} resources; no archive references.')
    if args.archive:
        count = verify_archived_files(ARCHIVE)
        print(f'Archive: {count} original files preserved byte-for-byte.')


if __name__ == '__main__':
    main()
