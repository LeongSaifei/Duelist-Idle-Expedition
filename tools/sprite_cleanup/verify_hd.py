"""Audit C-export hashes, fixed canvases, anchors and palette coverage."""
from pathlib import Path
import hashlib
import json
import numpy as np
from PIL import Image
from asset_paths import ROOT, V2 as DEST, SOURCE_ANIMATIONS as SOURCE, V1 as BASE, resolve_version
from asset_paths import is_active_role

report = json.loads((DEST / 'report.json').read_text())
config = json.loads((DEST / 'style.json').read_text())
palette = {tuple(bytes.fromhex(color)) for color in config['palette']}
count = 0
master_hashes = {}
roles = [role for role in report['roles'] if is_active_role(role['id'])]
for role in roles:
    source_path = ROOT / role['source_report'] if 'source_report' in role else SOURCE / role['id'] / 'export_report.json'
    source = json.loads(source_path.read_text())
    assert role['canvas'] == [v*2 for v in source['canvas']], role['id']
    assert role['pivot'] == [v*2 for v in source['pivot']], role['id']
    for frame, original in zip(role['frames'], source['frames'], strict=True):
        path = resolve_version(frame['output'])
        assert hashlib.sha256(path.read_bytes()).hexdigest() == frame['sha256'], path
        master = ROOT / frame['master']
        if master not in master_hashes:
            master_hashes[master] = hashlib.sha256(master.read_bytes()).hexdigest()
        assert master_hashes[master] == frame['master_sha256'], master
        assert frame['source_anchor'] == original['source_anchor'] and frame['offset'] == original['offset'], path
        assert frame['master_scale'] == original['scale'] * 2, path
        with Image.open(path) as image:
            assert list(image.size) == role['canvas'], path
            assert image.mode == 'RGBA', path
            rgba = np.asarray(image)
            colors = set(map(tuple, np.unique(rgba[:, :, :3][rgba[:, :, 3] > 0], axis=0)))
            assert colors.issubset(palette) and len(colors) <= config['character_colors'], path
        count += 1
catalog = json.loads((DEST / 'gallery_catalog.json').read_text())
preserved = [id for id in report['preserved_sheet_resources'] if is_active_role(id)]
for id in preserved:
    entry = next(r for r in catalog['roles'] if r['id'] == id)
    assert entry['resource'] == 'res://assets/pixel_style/samurai_dark_v1/animations/' + id + '/sprite_frames.tres', id
    assert entry['pixel_density'] == 1, id
assert count == sum(len(role['frames']) for role in roles)
print(f'Verified {count} active HD frames / {len(roles)} resources; all {len(preserved)} active legacy references preserved.')
