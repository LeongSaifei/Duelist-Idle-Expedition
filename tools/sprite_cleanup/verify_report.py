"""Verify a cleanup delivery against untouched originals and the fixed palette."""
import hashlib
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image
from asset_paths import resolve_source

ROOT = Path(__file__).resolve().parents[2]
report_path = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".local/outputs/sprite_cleanup/v1/report.json"
report = json.loads(report_path.read_text())
config = json.loads((Path(__file__).parent / "style.json").read_text())
assert report['style_sha256'] == hashlib.sha256((Path(__file__).parent / 'style.json').read_bytes()).hexdigest(), 'Style fingerprint changed'
palette = {tuple(bytes.fromhex(color)) for color in config['palette']}
count = 0
for role in report['roles']:
    for item in role['images']:
        source = resolve_source('res://' + item['source'])
        target = Path(item['output'])
        assert hashlib.sha256(source.read_bytes()).hexdigest() == item['source_sha256'], source
        assert hashlib.sha256(target.read_bytes()).hexdigest() == item['output_sha256'], target
        before = np.array(Image.open(source).convert('RGBA'))
        after = np.array(Image.open(target).convert('RGBA'))
        assert before.shape == after.shape, target
        assert np.array_equal(before[:, :, 3], after[:, :, 3]), target
        colors = set(map(tuple, np.unique(after[:, :, :3][after[:, :, 3] > 0], axis=0)))
        assert colors.issubset(palette), target
        assert len(colors) <= config['character_colors'], target
        count += 1
print(f'Verified {len(report["roles"])} characters / {count} images: source hashes, dimensions, alpha and palette.')
