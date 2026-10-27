"""Canonical runtime paths and byte-preserved authoring archives."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
ARCHIVE = ROOT / 'archive/character_assets_20261026'
SOURCE_SPRITES = ARCHIVE / 'source/sprites'
SOURCE_ANIMATIONS = ARCHIVE / 'source/animations/characters'
WORK = ROOT / '.tools/sprite_cleanup/work/versions'
STAGED_ANIMATIONS = ROOT / '.tools/sprite_cleanup/work/source/animations/characters'

def version_dir(name):
    candidate = WORK / name
    return candidate if (candidate / 'gallery_catalog.json').exists() else ARCHIVE / 'versions' / name

V1 = version_dir('samurai_dark_v1')
V2 = version_dir('samurai_hd_v2')
V3 = version_dir('samurai_tone_v3')
RUNTIME_SPRITES = ROOT / 'assets/sprites'
RUNTIME_ANIMATIONS = ROOT / 'assets/animations/characters'


def uri(path):
    return 'res://' + path.relative_to(ROOT).as_posix()


def resolve_version(value):
    """Archived metadata retains its historical URI for exact byte preservation."""
    if value.startswith('res://assets/pixel_style/'):
        return ARCHIVE / 'versions' / value.removeprefix('res://assets/pixel_style/')
    return ROOT / value.removeprefix('res://')


def resolve_source(value):
    if value.startswith('res://assets/sprites/'):
        return SOURCE_SPRITES / value.removeprefix('res://assets/sprites/')
    return ROOT / value.removeprefix('res://')
