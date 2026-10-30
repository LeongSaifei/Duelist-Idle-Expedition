"""Check the repository's icon/image versus Godot animation directory contract."""
from pathlib import Path
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
IMAGE_EXTENSIONS = {'.png', '.svg', '.jpg', '.jpeg', '.webp', '.gif', '.bmp'}
TEXT_EXTENSIONS = {'.gd', '.py', '.tscn', '.tres', '.json', '.import'}
RESOURCE_EXTENSIONS = {'.tres', '.res', '.tscn'}
RESOURCE_TYPES = {'SpriteFrames', 'AnimatedTexture', 'AtlasTexture', 'Animation', 'AnimationLibrary', 'ImageTexture'}


def validate(root: Path) -> list[str]:
    errors = []
    icons = root / 'assets/ui/icons'
    source = icons / 'source'
    frames = icons / 'frames'
    animations = root / 'assets/animations/icons'
    obsolete = '/'.join(('assets', 'animation', ''))

    def error(path: Path, message: str) -> None:
        errors.append(f'{path.relative_to(root)}: {message}')

    def manifest(path: Path) -> dict:
        try:
            result = json.loads(path.read_text(encoding='utf-8'))
            if not isinstance(result, dict):
                raise ValueError('expected an object')
            return result
        except (OSError, ValueError) as exc:
            error(path, f'invalid or missing manifest ({exc})')
            return {}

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
    source_ids = {p.stem for p in source.iterdir() if p.is_file() and p.suffix.lower() in IMAGE_EXTENSIONS} if source.is_dir() else set()
    if source_ids != set(originals):
        error(source / 'manifest.json', 'static image IDs must match the source image filenames')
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
