"""Check the repository's icon/image versus Godot animation directory contract."""
from pathlib import Path
import hashlib
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
IMAGE_EXTENSIONS = {'.png', '.svg', '.jpg', '.jpeg', '.webp', '.gif', '.bmp'}
TEXT_EXTENSIONS = {'.gd', '.py', '.tscn', '.tres', '.json', '.import'}
RESOURCE_EXTENSIONS = {'.tres', '.res', '.tscn'}
RESOURCE_TYPES = {'SpriteFrames', 'AnimatedTexture', 'AtlasTexture', 'Animation', 'AnimationLibrary', 'ImageTexture'}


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
    'assets/ui/icons/source/almanac/README.md',
    'tools/icons/build_almanac_stamps.gd',
)


def validate(root: Path) -> list[str]:
    errors = []
    # Retired character images and animations must never return to runtime.
    for base in ['assets/sprites', 'assets/animations/characters']:
        retired = root / base / 'Familiars'
        if retired.exists():
            errors.append(f'{retired.relative_to(root)}: retired familiars belong in archive/')
    for name in ['catalog.json', 'gallery_catalog.json', 'asset_manifest.json']:
        catalog_path = root / 'assets/animations/characters' / name
        if catalog_path.is_file():
            content = json.loads(catalog_path.read_text())
            roles = content.get('roles', [])
            ids = roles.keys() if isinstance(roles, dict) else (role['id'] for role in roles)
            if any(id.startswith('Familiars/') for id in ids):
                errors.append(f'{catalog_path.relative_to(root)}: retired familiar is still in runtime catalog')
    icons = root / 'assets/ui/icons'
    source = icons / 'source'
    frames = icons / 'frames'
    animations = root / 'assets/animations/icons'
    obsolete = '/'.join(('assets', 'animation', ''))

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

    for path in [source, frames, animations]:
        if not path.is_dir():
            error(path, 'required asset directory is missing')
    if (root / 'assets' / 'animation').exists():
        error(root / 'assets' / 'animation', 'use the existing plural animations directory')
    if icons.is_dir():
        for path in icons.iterdir():
            if not path.name.startswith('.') and path.name not in {'source', 'frames', 'README.md'}:
                error(path, 'classify icon images under source/ or frames/; do not add style-prefix layers')
    for folder in [source, frames]:
        for path in folder.rglob('*'):
            if path.is_file() and path.suffix.lower() in RESOURCE_EXTENSIONS:
                error(path, 'Godot icon animation resources belong in assets/animations/icons/')
            if path.is_file() and path.suffix == '.import':
                image = path.with_suffix('')
                expected = 'res://' + image.relative_to(root).as_posix()
                if not image.is_file():
                    error(path, 'orphan import settings without the corresponding image')
                elif f'source_file="{expected}"' not in path.read_text(encoding='utf-8'):
                    error(path, 'source_file must follow the image location')
    for path in animations.rglob('*'):
        if not path.is_file() or path.name.startswith('.'):
            continue
        if path.suffix.lower() not in RESOURCE_EXTENSIONS | {'.md', '.uid'}:
            error(path, 'this directory stores Godot animation definitions, not images or image manifests')
        if path.suffix == '.tres':
            header = path.read_text(encoding='utf-8').splitlines()[0]
            match = re.search(r'\[gd_resource type="([^"]+)"', header)
            if not match or match[1] not in RESOURCE_TYPES:
                error(path, 'resource is not an animation/associated texture definition')

    originals = manifest(source / 'manifest.json')
    animated = manifest(frames / 'manifest.json')
    catalog_path = source / 'catalog.json'
    catalog = manifest(catalog_path)
    if catalog.get('version') != 1:
        error(catalog_path, 'unsupported or missing catalog version')
    registered = catalog.get('icons', {})
    categories = catalog.get('categories', {})
    standalone = catalog.get('standalone_packs', {})
    if not all(isinstance(value, dict) for value in [registered, categories, standalone]):
        error(catalog_path, 'icons, categories and standalone_packs must be objects')
        registered, categories, standalone = {}, {}, {}
    if set(registered) != set(originals):
        error(catalog_path, 'catalog IDs must match the static image manifest')
    described_sources = set()
    for key, entry in registered.items():
        if not isinstance(entry, dict):
            error(catalog_path, f'invalid catalog entry for {key!r}')
            continue
        category = entry.get('category')
        if category not in categories:
            error(catalog_path, f'unregistered category for {key!r}')
        for field, base in [('source', source), ('frames', frames)]:
            filename = entry.get(field, '')
            path = Path(filename) if isinstance(filename, str) else Path()
            if path.is_absolute() or '..' in path.parts or len(path.parts) != 2 or path.parts[0] != category:
                error(catalog_path, f'{key!r}: {field} must be category/filename')
                continue
            if not (base / path).is_file() or path.suffix.lower() not in IMAGE_EXTENSIONS:
                error(catalog_path, f'{key!r}: missing registered {field} image {filename!r}')
            if field == 'source':
                if filename in described_sources or path.stem != key:
                    error(catalog_path, f'{key!r}: source must have a unique matching image ID')
                described_sources.add(filename)
        if not isinstance(animated.get(key), dict) or animated[key].get('atlas') != entry.get('frames'):
            error(catalog_path, f'{key!r}: frame manifest and catalog paths must agree')
    # Badge/application families maintain their own metadata and image formats.
    # Their roots are explicit, so newly added unregistered directories cannot
    # silently escape the recursive source-image inventory.
    for folder in standalone:
        if Path(folder).is_absolute() or len(Path(folder).parts) != 1 or folder in categories or not (source / folder / 'manifest.json').is_file():
            error(catalog_path, f'invalid standalone pack {folder!r}')
    actual_sources = {p.relative_to(source).as_posix() for p in source.rglob('*')
                      if p.is_file() and p.suffix.lower() in IMAGE_EXTENSIONS
                      and p.relative_to(source).parts[0] not in standalone}
    if actual_sources != described_sources:
        error(catalog_path, 'source image files must match the categorized catalog; no loose or unregistered images')
    described_images = set()
    for key, entry in animated.items():
        if key not in originals:
            error(frames / 'manifest.json', f'animated icon {key!r} has no original image')
        if not isinstance(entry, dict):
            error(frames / 'manifest.json', f'animation {key!r} must contain image metadata')
            continue
        files = [entry['atlas']] if 'atlas' in entry else entry.get('files', [])
        if not files or not isinstance(files, list):
            error(frames / 'manifest.json', f'animation {key!r} must name its atlas or frame files')
            continue
        for filename in files:
            if not isinstance(filename, str):
                error(frames / 'manifest.json', f'invalid image filename for {key!r}')
                continue
            image = frames / filename
            if image.resolve().is_relative_to(frames.resolve()) and image.is_file() and image.suffix.lower() in IMAGE_EXTENSIONS:
                described_images.add(image.relative_to(frames).as_posix())
            else:
                error(frames / 'manifest.json', f'image {filename!r} must exist inside the frame image directory')
    actual_frames = {p.relative_to(frames).as_posix() for p in frames.rglob('*') if p.is_file() and p.suffix.lower() in IMAGE_EXTENSIONS}
    if actual_frames != described_images:
        error(frames / 'manifest.json', 'frame image files must match the animation image manifest')

    # Historical prose may discuss old paths; active source/import references may not.
    reference = re.compile(r'''res://assets/(?:ui/icons|animations/icons)/[^"'\s)\]>]+''')
    for area in ['scripts', 'tools', 'tests', 'scenes', 'assets']:
        for path in (root / area).rglob('*'):
            if not path.is_file() or path.suffix not in TEXT_EXTENSIONS:
                continue
            if any(part in {'.git', '.godot', '__pycache__', 'godot_autobattler_reference-main'} for part in path.relative_to(root).parts):
                continue
            text = path.read_text(encoding='utf-8')
            if obsolete in text:
                error(path, 'active reference still uses the obsolete singular animation directory')
            for match in reference.finditer(text):
                uri = match[0]
                target = root / uri.removeprefix('res://')
                if uri.startswith('res://assets/animations/icons/') and target.suffix.lower() in IMAGE_EXTENSIONS:
                    error(path, f'animation definition references an image in the wrong category: {uri}')
                if not any(marker in uri for marker in ('%', '{', '}', '*')) and not target.exists():
                    error(path, f'missing referenced icon resource: {uri}')
    return errors


def main() -> int:
    errors = validate(ROOT)
    if errors:
        print('ASSET LAYOUT FAILED')
        for item in errors:
            print(' - ' + item)
        return 1
    print('ASSET LAYOUT OK: original images, frame images and Godot animation resources are separated.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
