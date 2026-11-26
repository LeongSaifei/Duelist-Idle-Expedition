"""Normalize five image_gen originals onto one shared category-icon pixel grid.

Only transparent crop, nearest resampling and padding; originals stay unchanged.
Run with Pillow installed: python3 tools/icons/build_achievement_categories.py
"""
from pathlib import Path
import hashlib
import json
from PIL import Image
from icon_paths import source_file, frame_file, relative

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'assets/ui/icons/source'
FRAMES = ROOT / 'assets/ui/icons/frames'

def main():
    plan = json.loads((SOURCE / 'achievement_categories/prompts.json').read_text())
    originals = json.loads((SOURCE / 'manifest.json').read_text())
    frames = json.loads((FRAMES / 'manifest.json').read_text())
    entries = {}
    for job in plan['entries']:
        source = source_file(job['id'])
        original = Image.open(source).convert('RGBA')
        alpha = original.getchannel('A')
        if alpha.getextrema()[0] != 0:
            raise ValueError(f'Expected transparent generated original: {source}')
        bounds = alpha.point(lambda value: 255 if value > 16 else 0).getbbox()
        if bounds is None:
            raise ValueError(f'Empty icon: {source}')
        image = original.crop(bounds)
        factor = 40 / max(image.size)
        image = image.resize((max(1, round(image.width * factor)), max(1, round(image.height * factor))), Image.Resampling.NEAREST)
        canvas = Image.new('RGBA', (48, 48))
        canvas.alpha_composite(image, ((48-image.width)//2, (48-image.height)//2))
        canvas = canvas.resize((96, 96), Image.Resampling.NEAREST)
        destination = frame_file(job['id'])
        destination.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(destination, optimize=True)
        metadata = {'caption': job['caption'], 'kind': 'static_category',
                    'atlas': relative(job['id'], 'frames'), 'region': [0, 0, 96, 96],
                    'source': relative(job['id'], 'source'), 'source_crop': list(bounds),
                    'design_grid': [48, 48], 'logical_size': 26,
                    'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                    'sha256': hashlib.sha256(destination.read_bytes()).hexdigest()}
        originals[job['id']] = job['caption']
        frames[job['id']] = metadata
        entries[job['id']] = metadata
    for path, data in [(SOURCE/'manifest.json', originals), (FRAMES/'manifest.json', frames),
                       (FRAMES/'achievement_categories/manifest.json', entries)]:
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n')
    print(f'ACHIEVEMENT CATEGORIES COMPILED: {len(entries)} transparent 96px icons, shared 48px design grid')

if __name__ == '__main__':
    main()
