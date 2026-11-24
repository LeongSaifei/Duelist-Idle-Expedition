"""Check the ten-region/fifty-landmark art contract, independently of battle data."""
import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))

def check():
    regions = read('assets/backgrounds/metadata/expedition/regions.json')['regions']
    assert len(regions) == 10 and len({r['id'] for r in regions}) == 10
    for i, region in enumerate(regions):
        assert region['index'] == i and region['stage_range'] == [i * 5 + 1, i * 5 + 5]
    entries = read('assets/ui/icons/frames/expedition/landmarks.json')
    assert len(entries) == 50
    assert {e['art_index'] for e in entries.values()} == set(range(50))
    atlas = Image.open(ROOT / 'assets/ui/icons/frames/expedition/expedition_landmarks.png').convert('RGBA')
    assert atlas.size == (960, 1920)
    source_hashes = set()
    atlas_hashes = set()
    for key, entry in entries.items():
        row, column = divmod(entry['art_index'], 5)
        assert entry['stage_id'] == f"stage_{entry['art_index']+1:03d}"
        assert entry['region_index'] == row and entry['foot'] == [96, 176]
        assert entry['region'] == [column*192, row*192, 192, 192]
        source = ROOT / 'assets/ui/icons/source' / entry['source']
        source_alpha = Image.open(source).convert('RGBA').getchannel('A')
        assert source_alpha.getextrema()[0] == 0 and source_alpha.getextrema()[1] >= 220, f'Missing transparent cutout: {key}'
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        assert digest == entry['source_sha256']
        assert digest not in source_hashes, f'Repeated authored image: {key}'
        source_hashes.add(digest)
        cell = atlas.crop((column*192, row*192, (column+1)*192, (row+1)*192))
        alpha = cell.getchannel('A')
        assert set(alpha.tobytes()) == {0,255}, f'Nonbinary alpha: {key}'
        bounds = alpha.getbbox()
        assert bounds and bounds[0] >= 8 and bounds[2] <= 184
        assert bounds[1] >= 16 and bounds[3] <= 176, f'Broken foot anchor: {key}'
        digest = hashlib.sha256(cell.tobytes()).hexdigest()
        assert digest not in atlas_hashes, f'Duplicate atlas cell: {key}'
        atlas_hashes.add(digest)
    biome_meta = read('assets/backgrounds/metadata/expedition/biomes.json')
    assert biome_meta['region_count'] == 10 and len(biome_meta['entries']) == 27
    for name, entry in biome_meta['entries'].items():
        source = ROOT / entry['source']
        assert hashlib.sha256(source.read_bytes()).hexdigest() == entry['source_sha256']
        for field in ['texture','normal']:
            with Image.open(ROOT / entry[field]) as image:
                assert list(image.size) == entry['native_size'], (name, field)
    for role in ['vista','strata']:
        for field in ['texture','normal']:
            with Image.open(ROOT / biome_meta['atlases'][role][field]) as image:
                assert image.size == (768,3840)
    previous = ROOT / '.local/artifacts/expedition-50/original-landmarks.png'
    if previous.exists():
        assert atlas.crop((0,0,960,576)).tobytes() == Image.open(previous).convert('RGBA').tobytes(), 'Accepted first fifteen icons changed'
    print('EXPEDITION ART OK:10 paired scenes,50 unique192px icons,27 layered images,shared atlas paths,transparent feet,source hashes')

if __name__ == '__main__':
    check()
