"""Resolve registered icon paths from the shared catalog; never guess a category.

The catalog is data-only so Python generators, layout validation and editors can
use the same paths without importing drawing code or any rendering dependency.
"""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[2]
SOURCE_ROOT = ROOT / 'assets/ui/icons/source'
FRAMES_ROOT = ROOT / 'assets/ui/icons/frames'
CATALOG = json.loads((SOURCE_ROOT / 'catalog.json').read_text(encoding='utf-8'))
ICONS = CATALOG['icons']


def relative(key: str, field: str) -> str:
    value = ICONS[key][field]
    path = Path(value)
    if path.is_absolute() or '..' in path.parts or len(path.parts) != 2:
        raise ValueError(f'Icon {key}: {field} must be category/filename')
    if path.parts[0] != ICONS[key]['category']:
        raise ValueError(f'Icon {key}: inconsistent category for {field}')
    return path.as_posix()


def source_file(key: str) -> Path:
    return SOURCE_ROOT / relative(key, 'source')


def frame_file(key: str) -> Path:
    return FRAMES_ROOT / relative(key, 'frames')


def source_uri(key: str) -> str:
    return 'res://' + source_file(key).relative_to(ROOT).as_posix()


def frame_uri(key: str) -> str:
    return 'res://' + frame_file(key).relative_to(ROOT).as_posix()
