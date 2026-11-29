"""Compile ten art-only regions and shared atlases, preserving authored pixels."""
import hashlib
import json
from pathlib import Path
from PIL import Image
from build_expedition_layers import normals

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / '.local/artifacts/expedition/biomes'
TARGET = ROOT / 'assets/expedition/map/frames/biomes'
META = ROOT / 'assets/expedition/map/biomes.json'
BRIEF = ROOT / 'archive/sources/backgrounds/authoring/source/expedition/biomes/regions.art.json'
SIZE = (768, 384)

def main():
    TARGET.mkdir(parents=True, exist_ok=True)
    regions = json.loads(BRIEF.read_text())['regions']
    atlases = {role: Image.new('RGBA', (SIZE[0], SIZE[1] * len(regions)))
               for role in ['vista', 'strata']}
    normal_atlases = {role: Image.new('RGB', atlas.size, (128, 128, 255))
                      for role, atlas in atlases.items()}
    for row, region in enumerate(regions):
        for role in atlases:
            name = f"{region['id']}_{role}.png"
            image = Image.open(SOURCE / name).convert('RGBA').resize(SIZE, Image.Resampling.NEAREST)
            if role == 'vista':
                image.putalpha(image.getchannel('A').point(lambda alpha: 255 if alpha >= 220 else 0))
            else:
                image.putalpha(255)
            atlases[role].paste(image, (0, row * SIZE[1]))
            normal_atlases[role].paste(normals(image, .48), (0, row * SIZE[1]))
    atlas_files = {}
    for role in atlases:
        atlas_files[role] = {}
        for field, image, suffix in [('texture', atlases[role], ''), ('normal', normal_atlases[role], '_normal')]:
            path = TARGET / f'{role}_atlas{suffix}.png'
            image.save(path, optimize=True)
            atlas_files[role][field] = path.relative_to(ROOT).as_posix()
            atlas_files[role][field + '_sha256'] = hashlib.sha256(path.read_bytes()).hexdigest()
    runtime_regions = []
    for region in regions:
        item = {key: region[key] for key in [
            'id', 'index', 'name', 'prefix', 'stage_range', 'palette', 'sky',
            'sat', 'tint', 'scenery', 'climate']}
        for opt_key in ('time_of_day', 'night', 'ambient', 'sun', 'sun_energy'):
            if opt_key in region:
                item[opt_key] = region[opt_key]
        runtime_regions.append(item)
    (META.parent / 'regions.json').write_text(json.dumps({
        'scope': 'art only; gameplay catalogue is independent',
        'stages_per_region': 5, 'regions': runtime_regions,
    }, ensure_ascii=False, indent=2) + '\n')
    META.write_text(json.dumps({
        'generator': 'tools/backgrounds/build_expedition_biomes.py',
        'composition': 'continuous route mesh, ten regions, world-space ecotones shared by all layers',
        'region_count': len(regions), 'atlas_cell': list(SIZE),
        'atlases': atlas_files,
        'transition_half_width': 180, 'sun_direction': [-.55, -.36, 1.0],
        'source_colors': 'preserved; muted grading is applied only by expedition materials',
    }, ensure_ascii=False, indent=2) + '\n')
    print(f'Compiled {len(regions)} art regions, four shared atlas textures')

if __name__ == '__main__':
    main()
