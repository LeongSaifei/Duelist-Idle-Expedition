"""Check the repository's icon/image versus Godot animation directory contract."""
from concurrent.futures import ThreadPoolExecutor
from itertools import islice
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


def _read_sources(directory: Path):
    """Bound the read-ahead and preserve traversal and diagnostic order."""
    checker = Path(__file__).resolve()
    paths = (path for path in directory.rglob('*')
             if path.suffix in TEXT_EXTENSIONS and path != checker)
    with ThreadPoolExecutor(max_workers=8) as pool:
        while batch := list(islice(paths, 64)):
            yield from zip(batch, pool.map(Path.read_text, batch))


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

    allowed_asset_roots = {
        'audio', 'battle', 'camp', 'characters', 'expedition',
        'fonts', 'forge', 'icons', 'residence', 'shop', 'ui',
    }
    assets_root = root / 'assets'
    if assets_root.is_dir():
        for entry in sorted(assets_root.iterdir()):
            if entry.name.startswith('.'):
                continue
            if entry.is_dir() and entry.name not in allowed_asset_roots:
                error(entry, f'unapproved top-level assets/ directory (allowed: {sorted(allowed_asset_roots)})')
            elif entry.is_file() and entry.name != 'README.md':
                error(entry, 'stray file at assets/ root (place under an owning assets/<domain>/ directory)')

    for name in ('assets/ui/icons', 'assets/animations', 'assets/animation', 'assets/backgrounds',
                 'assets/shaders', 'assets/ui/shaders', 'assets/ui/samurai', 'assets/ui/codex',
                 'assets/almanac', 'assets/bag', 'assets/codex', 'assets/settings'):
        if (root / name).exists():
            error(root/name, 'retired layout; use the owning asset directory')

    # Keep page images cleanly separated from shaders (no loose PNGs at page root, no shaders in image dirs)
    for page in ('forge', 'residence', 'shop'):
        pdir = assets_root / page
        if pdir.is_dir():
            for loose_png in sorted(pdir.glob('*.png')):
                error(loose_png, f'loose PNG at assets/{page}/ root (place under interior/ or closeup/)')
            for img_sub in ('interior', 'closeup'):
                sdir = pdir / img_sub
                if sdir.is_dir():
                    for stray_sh in sorted(sdir.glob('*.gdshader*')):
                        error(stray_sh, f'shader mixed into image directory (move to assets/{page}/shaders/)')
    for room in ('main_hall', 'storehouse', 'teahouse'):
        rdir = assets_root / 'camp' / room
        if rdir.is_dir():
            for stray_sh in sorted(rdir.glob('*.gdshader*')):
                error(stray_sh, 'shader mixed into camp room image directory (move to assets/camp/shaders/)')

    for folder in icons.iterdir() if icons.exists() else []:
        if folder.is_dir() and folder.name not in (*PURPOSES, '_generated'):
            error(folder, 'unknown icon purpose')
    owned = ('camp', 'battle', 'expedition', 'residence', 'forge', 'shop', 'ui')
    for path in (root / 'assets').rglob('*.import'):
        if path.relative_to(root / 'assets').parts[0] not in (*owned, 'icons'):
            continue
        image = path.with_suffix('')
        uri = 'res://' + image.relative_to(root).as_posix()
        if not image.is_file() or f'source_file="{uri}"' not in path.read_text():
            error(path, 'source_file must follow the image location')
    icon_sizes = {}
    try:
        outputs = build(icons)
        icon_sizes = json.loads(outputs["directory.json"])
        for name, content in outputs.items():
            path = icons / '_generated' / name
            if not path.is_file() or path.read_text() != content:
                error(path, 'stale icon index; run python3 tools/icons/build_icon_index.py')
    except (ValueError, OSError, TypeError, KeyError) as exc:
        errors.append(str(exc))
    pattern = re.compile(r"""res://assets/icons/[^"'\s)\]>]+""")
    native_icon_access = {
        "scripts/views/camp/almanac/almanac_art.gd",  # Cropped 1:1 calendar label artwork.
        "scripts/views/shared/icons/icon_animation_player.gd",  # Original artwork for authoring previews.
        "scripts/views/shared/shell/window_mode.gd",  # Native application and status indicators.
    }
    unsized_icon = re.compile(r"\b(?:UI\.icon|UI\.resource_icon|UI(?:\.Icons|Icons)\.(?:texture|resolve|get_texture|item)|ItemIcons\.texture|UIResources\.icon)\s*\(")
    retired_uri = re.compile(r'res://assets/(?:backgrounds|shaders|almanac|bag|codex|settings|ui/(?:shaders|samurai|codex))/')
    owned_uri = re.compile(r'["\']res://(assets/(?:' + '|'.join(owned) + r')/[^"\']+\.(?:gdshaderinc|gdshader|tres|tscn|png|svg|json))["\']')
    for area in ['scripts', 'scenes', 'tests', 'assets', 'tools']:
        for path, contents in _read_sources(root / area):
            relative = path.relative_to(root).as_posix()
            if relative.startswith("scripts/views/") and path.suffix == ".gd" and relative not in native_icon_access:
                if any(unsized_icon.search(line) for line in contents.splitlines() if not line.lstrip().startswith("#")):
                    error(path, "use a registered display size to draw a UI icon")
            if icon_sizes and path.suffix in ('.tscn', '.tres') and 'registered_icon.gd' in contents:
                registered_extents = {}
                for block in re.split(r'(?m)(?=^\[)', contents):
                    icon_id = re.search(r'(?m)^icon_id = "([^"]+)"', block)
                    if icon_id is None:
                        continue
                    size = re.search(r'(?m)^size_px = (\d+)$', block)
                    height = re.search(r'(?m)^height_px = (\d+)$', block)
                    variant = re.search(r'(?m)^variant = &"([^"]+)"', block)
                    info = icon_sizes.get(icon_id[1], {})
                    sizes = info.get("sizes", [])
                    if variant and variant[1] == "inventory":
                        sizes = info.get("variant_sizes", {}).get("inventory", sizes if icon_id[1].startswith("items/") else [])
                    extent = None if size is None else int(size[1])
                    if height and height[1] != "0" and extent != int(height[1]):
                        extent = f"{extent}x{height[1]}"
                    if extent not in sizes:
                        error(path, f'unregistered scene icon size: {icon_id[1]}')
                    resource = re.search(r'^\[sub_resource[^\n]*\bid="([^"]+)"', block)
                    if resource and extent in sizes:
                        registered_extents[resource[1]] = extent
                for block in re.split(r'(?m)(?=^\[node )', contents):
                    node = re.match(r'^\[node name="([^"]+)" type="([^"]+)"', block)
                    if not node:
                        continue
                    props = dict(re.findall(r'(?m)^([\w/]+) = ([^\n]+)$', block))
                    property_name = {"TextureRect": "texture", "LineEdit": "right_icon"}.get(node[2], "icon")
                    binding = re.fullmatch(r'SubResource\("([^"]+)"\)', props.get(property_name, ""))
                    if not binding or binding[1] not in registered_extents:
                        continue
                    extent = registered_extents[binding[1]]
                    width = int(str(extent).split("x")[0])
                    limit = int(props.get("theme_override_constants/icon_max_width", "0"))
                    if limit > 0 and (limit < width or (limit != width and props.get("expand_icon") == "true")):
                        error(path, f'scene icon display size mismatch: {node[1]} uses {extent}px art with a {limit}px width limit')
                    if node[2] == "LineEdit" and props.get("icon_expand_mode", "0") != "0":
                        error(path, f'scene icon display size mismatch: {node[1]} scales registered art with its text')
                    if node[2] == "TextureRect" and props.get("stretch_mode", "0") not in {"1", "2", "3"}:
                        axes = (("left", "right"), ("top", "bottom"))
                        if props.get("layout_mode") == "0" and all(
                            float(props.get(f"anchor_{start}", "0")) == float(props.get(f"anchor_{end}", "0"))
                            for start, end in axes
                        ):
                            box = tuple(float(props.get(f"offset_{end}", "0")) - float(props.get(f"offset_{start}", "0"))
                                        for start, end in axes)
                            height = int(str(extent).split("x")[-1])
                            if min(box) > 0 and box != (width, height):
                                error(path, f'scene icon display size mismatch: {node[1]} scales {extent}px art to {box[0]:g}×{box[1]:g}px')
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
