"""Compile ten art-only regions and shared atlases, preserving authored pixels."""
import hashlib
import json
from pathlib import Path
from PIL import Image
from build_expedition_layers import normals

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'archive/sources/backgrounds/authoring/source/expedition/biomes'
TARGET = ROOT / 'assets/backgrounds/frames/expedition/biomes'
META = ROOT / 'assets/backgrounds/metadata/expedition/biomes.json'
BRIEF = SOURCE / 'regions.art.json'
SIZE = (768, 384)

def main():
    TARGET.mkdir(parents=True, exist_ok=True)
    regions = json.loads(BRIEF.read_text())['regions']
    atlases = {role: Image.new('RGBA', (SIZE[0], SIZE[1] * len(regions)))
               for role in ['vista', 'strata']}
    normal_atlases = {role: Image.new('RGB', atlas.size, (128, 128, 255))
                      for role, atlas in atlases.items()}
    entries = {}
    for row, region in enumerate(regions):
        biome = region['id']
        for role in ['vista', 'strata', 'fringe']:
            if role == 'fringe' and region.get('existing'):
                continue
            size = (192, 192) if role == 'fringe' else SIZE
            name = f'{biome}_{role}'
            source = SOURCE / f'{name}.png'
            image = Image.open(source).convert('RGBA')
            if role == 'fringe':
                image.putalpha(image.getchannel('A').point(lambda a: 255 if a >= 220 else 0))
                image = image.crop(image.getbbox())
                image.thumbnail((176, 168), Image.Resampling.NEAREST)
                canvas = Image.new('RGBA', size)
                canvas.alpha_composite(image, (96 - image.width // 2, 176 - image.height))
                image = canvas
            else:
                image = image.resize(size, Image.Resampling.NEAREST)
            if role in ['vista', 'fringe']:
                image.putalpha(image.getchannel('A').point(lambda a: 255 if a >= 220 else 0))
            else:
                image.putalpha(255)
            image.save(TARGET / f'{name}.png', optimize=True)
            normal = normals(image, .48)
            normal.save(TARGET / f'{name}_normal.png', optimize=True)
            if role in atlases:
                atlases[role].paste(image, (0, row * SIZE[1]))
                normal_atlases[role].paste(normal, (0, row * SIZE[1]))
            entries[name] = {
                'source': source.relative_to(ROOT).as_posix(),
                'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                'texture': (TARGET / f'{name}.png').relative_to(ROOT).as_posix(),
                'normal': (TARGET / f'{name}_normal.png').relative_to(ROOT).as_posix(),
                'native_size': list(size), 'sampling': 'nearest',
            }
    for role, atlas in atlases.items():
        atlas.save(TARGET / f'{role}_atlas.png', optimize=True)
        normal_atlases[role].save(TARGET / f'{role}_atlas_normal.png', optimize=True)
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
        'generation': 'built-in image_gen; prompts in source/expedition/biomes/prompts.json',
        'prompt_sets': ['archive/sources/backgrounds/authoring/source/expedition/biomes/prompts.json',
                        'archive/sources/backgrounds/authoring/source/expedition/biomes/expansion.prompts.json'],
        'composition': 'continuous route mesh, ten regions, world-space ecotones shared by all layers',
        'region_count': len(regions), 'atlas_cell': list(SIZE),
        'atlases': {role: {'texture': f'assets/backgrounds/frames/expedition/biomes/{role}_atlas.png',
                          'normal': f'assets/backgrounds/frames/expedition/biomes/{role}_atlas_normal.png'}
                    for role in atlases},
        'transition_half_width': 180, 'sun_direction': [-.55, -.36, 1.0],
        'source_colors': 'preserved; muted grading is applied only by expedition materials',
        'entries': entries,
    }, ensure_ascii=False, indent=2) + '\n')
    print(f'Compiled {len(regions)} art regions, {len(entries)} layered images and four shared atlas textures')

if __name__ == '__main__':
    main()
