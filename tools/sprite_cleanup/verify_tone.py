"""Check native tone delivery, unmodified HD inputs and preserved alpha/timing."""
import hashlib
import json
from pathlib import Path
import re
import numpy as np
from PIL import Image
from grade_hd import PROFILE
from asset_paths import ROOT, V2 as SOURCE, V3 as DEST, resolve_version, uri
URI = uri(DEST)

report = json.loads((DEST / 'report.json').read_text())
assert hashlib.sha256(PROFILE.read_bytes()).hexdigest() == report['tone_profile_sha256']
count = changed = 0
for role in report['roles']:
    for frame in role['frames']:
        source = resolve_version(frame['source_hd'])
        target = resolve_version(frame['output'])
        assert hashlib.sha256(source.read_bytes()).hexdigest() == frame['source_hd_sha256'], source
        assert hashlib.sha256(target.read_bytes()).hexdigest() == frame['sha256'], target
        with Image.open(source) as original, Image.open(target) as result:
            a = np.array(original.convert('RGBA'))
            b = np.array(result.convert('RGBA'))
            assert a.shape == b.shape, target
            assert np.array_equal(a[:, :, 3], b[:, :, 3]), target
            assert np.array_equal(a[a[:, :, 3] == 0], b[a[:, :, 3] == 0]), target
            changed += int(not np.array_equal(a, b))
        count += 1
    for name in ['sprite_frames.tres', 'animated_sprite.tscn']:
        a = (SOURCE / 'animations' / role['id'] / name).read_text()
        b = (DEST / 'animations' / role['id'] / name).read_text()
        source_uri = 'res://' + SOURCE.relative_to(ROOT).as_posix()
        a = re.sub(r'\s+uid="uid://[^\"]+"', '', a)
        # Archives retain the historical URI spellings unchanged.
        historical = 'res://assets/pixel_style/'
        normalized_a = re.sub(r'res://(?:assets/pixel_style|archive/character_assets_20261026/versions|\.tools/sprite_cleanup/work/versions)/samurai_(?:hd_v2|tone_v3)', 'VERSION', a)
        normalized_b = re.sub(r'res://(?:assets/pixel_style|archive/character_assets_20261026/versions|\.tools/sprite_cleanup/work/versions)/samurai_(?:hd_v2|tone_v3)', 'VERSION', b)
        assert normalized_a == normalized_b, role['id']
old = json.loads((SOURCE / 'gallery_catalog.json').read_text())
new = json.loads((DEST / 'gallery_catalog.json').read_text())
for id in report['preserved_sheet_resources']:
    assert next(r for r in old['roles'] if r['id'] == id) == next(r for r in new['roles'] if r['id'] == id), id
assert count == report['frame_count']
print(f'TONE: {count} PNGs verified, {changed} changed; all canvases/alpha/anchors/timing preserved; {len(report["preserved_sheet_resources"])} legacy entries untouched.')
