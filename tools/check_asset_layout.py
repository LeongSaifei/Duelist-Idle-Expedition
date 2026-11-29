"""Check the repository's icon/image versus Godot animation directory contract."""
from pathlib import Path
import hashlib
import json
import re
import sys
from icons.build_icon_index import PURPOSES, build

ROOT = Path(__file__).resolve().parents[1]
TEXT_EXTENSIONS = {'.gd', '.py', '.tscn', '.tres', '.json', '.import', '.gdshader', '.gdshaderinc'}


ALMANAC_STAMP_ARCHIVE = Path('archive/ui/almanac_stamp_generators_20261128')
ALMANAC_ARCHIVED_FILES = {
    'README.md',
    'export_stamps.gd',
    'scripts/views/almanac_art.gd',
    'scripts/views/almanac_solar_stamps.gd',
    'scripts/views/almanac_solar_stamps.gd.uid',
    'scripts/views/codex_almanac_art.gd',
}
ALMANAC_AUTHORING_FILES = (
    'assets/icons/almanac/README.md',
    'tools/icons/build_almanac_stamps.gd',
)


def validate(root: Path) -> list[str]:
    errors = []
    # Retired character images and animations must never return to runtime.
    for obsolete in ('assets/sprites', 'assets/animations/characters'):
        if (root / obsolete).exists():
            errors.append(f'{obsolete}: put character images and animations together in assets/characters/')
    if (root / 'assets/characters/Familiars').exists():
        errors.append('Retired familiars belong in archive/')
    for name in ['catalog.json', 'gallery_catalog.json', 'asset_manifest.json']:
        catalog_path = root / 'assets/characters' / name
        if catalog_path.is_file():
            content = json.loads(catalog_path.read_text())
            roles = content.get('roles', [])
            ids = roles.keys() if isinstance(roles, dict) else (role['id'] for role in roles)
            if any(id.startswith('Familiars/') for id in ids):
                errors.append(f'{catalog_path.relative_to(root)}: retired familiar is still in runtime catalog')
    icons = root / 'assets/icons'

    def error(path: Path, message: str) -> None:
        errors.append(f'{path.relative_to(root)}: {message}')

    def manifest(path: Path) -> dict:
        try:
            def unique_pairs(pairs):
                result = {}
                for key, value in pairs:
                    if key in result:
                        raise ValueError(f'duplicate JSON key {key!r}')
                    result[key] = value
                return result
            result = json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique_pairs)
            if not isinstance(result, dict):
                raise ValueError('expected an object')
            return result
        except (OSError, ValueError) as exc:
            error(path, f'invalid or missing manifest ({exc})')
            return {}

    # The historical generators are the only source for the original stamp artwork.
    archive = root / ALMANAC_STAMP_ARCHIVE
    archive_manifest = archive / 'archive_manifest.json'
    archive_metadata = manifest(archive_manifest)
    digests = archive_metadata.get('files')
    if archive_metadata.get('algorithm') != 'sha256' or not isinstance(digests, dict) or set(digests) != ALMANAC_ARCHIVED_FILES:
        error(archive_manifest, 'protected almanac stamp archive must list all original source files with SHA-256')
        digests = {}
    for name in sorted(ALMANAC_ARCHIVED_FILES):
        path = archive / name
        if path.is_symlink() or not path.is_file():
            error(path, 'protected almanac stamp archive source is missing or replaced with a symlink')
        elif name in digests and hashlib.sha256(path.read_bytes()).hexdigest() != digests[name]:
            error(path, 'protected almanac stamp archive SHA-256 mismatch')
    for name in ALMANAC_AUTHORING_FILES:
        path = root / name
        if not path.is_file():
            error(path, 'required almanac stamp authoring file is missing')

    docs = root / 'docs'
    if docs.is_dir():
        for path in docs.iterdir():
            if path.name.casefold() == 'animation' and path.name != 'animation':
                error(path, 'art documentation must use the lowercase docs/animation directory')

    for name in ('assets/ui/icons', 'assets/animations', 'assets/animation', 'assets/backgrounds',
                 'assets/shaders', 'assets/ui/shaders', 'assets/ui/samurai', 'assets/ui/codex'):
        if (root / name).exists():
            error(root/name, 'retired layout; use the owning asset directory')
    for folder in icons.iterdir() if icons.exists() else []:
        if folder.is_dir() and folder.name not in (*PURPOSES, '_generated'):
            error(folder, 'unknown icon purpose')
    owned = ('camp', 'battle', 'expedition', 'residence', 'forge', 'shop', 'ui', 'codex', 'almanac', 'settings')
    for path in (root / 'assets').rglob('*.import'):
        if path.relative_to(root / 'assets').parts[0] not in (*owned, 'icons'):
            continue
        image = path.with_suffix('')
        uri = 'res://' + image.relative_to(root).as_posix()
        if not image.is_file() or f'source_file="{uri}"' not in path.read_text():
            error(path, 'source_file must follow the image location')
    try:
        for name, content in build(icons).items():
            path = icons / '_generated' / name
            if not path.is_file() or path.read_text() != content:
                error(path, 'stale icon index; run python3 tools/icons/build_icon_index.py')
    except (ValueError, OSError, TypeError, KeyError) as exc:
        errors.append(str(exc))
    pattern = re.compile(r"""res://assets/icons/[^"'\s)\]>]+""")
    retired_uri = re.compile(r'res://assets/(?:backgrounds|shaders|ui/(?:shaders|samurai|codex))/')
    owned_uri = re.compile(r'["\']res://(assets/(?:' + '|'.join(owned) + r')/[^"\']+\.(?:gdshaderinc|gdshader|tres|tscn|png|svg|json))["\']')
    for area in ['scripts', 'scenes', 'tests', 'assets', 'tools']:
        for path in (root/area).rglob('*'):
            if path.suffix not in TEXT_EXTENSIONS:
                continue
            if path == Path(__file__).resolve():
                continue
            contents = path.read_text()
            if retired_uri.search(contents):
                error(path, 'reference to a retired asset directory')
            for name in owned_uri.findall(contents):
                if not any(char in name for char in ('%', '{', '*')) and not (root / name).is_file():
                    error(path, f'missing module resource: {name}')
            for uri in pattern.findall(contents) if area != 'tools' else ():
                if area in ("scripts", "scenes") and Path(uri).suffix in (".png", ".svg"):
                    error(path, f"bind the registered icon ID instead of its image path: {uri}")
                target = root / uri.removeprefix('res://')
                if target.suffix and not any(c in uri for c in ('%', '{', '*')) and not target.exists():
                    error(path, f'missing referenced icon resource: {uri}')
    for path in (root / 'assets/battle').glob('*/*.json'):
        entries = manifest(path).get('assets', {})
        for key, entry in entries.items():
            atlas = entry.get('atlas')
            if atlas and not (root / atlas).is_file():
                error(path, f'{key}: missing atlas {atlas}')
    return errors


def main() -> int:
    errors = validate(ROOT)
    if errors:
        print('ASSET LAYOUT FAILED')
        for item in errors:
            print(' - ' + item)
        return 1
    print('ASSET LAYOUT OK: icon packages, generated indexes and protected artwork verified.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
