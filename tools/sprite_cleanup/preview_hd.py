"""Create matched-scale C-export comparisons without modifying game assets."""
from pathlib import Path
import json
import math
from PIL import Image, ImageDraw
from asset_paths import ROOT, V2 as DEST, V1 as BASE, resolve_version

report = json.loads((DEST / 'report.json').read_text())
selected = ['Treant', 'DrownedCaptain', 'Banshee', 'Ballista', 'Windrunner', 'SilverWolf']
tiles = []
for name in selected:
    role = next(r for r in report['roles'] if r['id'].split('/')[-1] == name)
    frame = next((f for f in role['frames'] if f['action'].lower() == 'idle'), role['frames'][0])
    hd_path = resolve_version(frame['output'])
    relative = hd_path.relative_to(DEST / 'sprites')
    before = Image.open(BASE / 'sprites' / relative).convert('RGBA')
    after = Image.open(hd_path).convert('RGBA')
    old_box = before.getchannel('A').getbbox()
    new_box = after.getchannel('A').getbbox()
    box = (min(old_box[0], math.floor(new_box[0]/2))-2, min(old_box[1], math.floor(new_box[1]/2))-2,
           max(old_box[2], math.ceil(new_box[2]/2))+2, max(old_box[3], math.ceil(new_box[3]/2))+2)
    before = before.crop(box)
    after = after.crop(tuple(v*2 for v in box))
    factor = max(2, min(6, int(200/max(before.size))//2*2))
    b = before.resize((before.width*factor, before.height*factor), Image.Resampling.NEAREST)
    a = after.resize(b.size, Image.Resampling.NEAREST)
    tile = Image.new('RGB', (480, 290), '#e7dcc1')
    draw = ImageDraw.Draw(tile)
    draw.text((12, 10), role['id'], fill='#43382d')
    draw.text((12, 30), 'BEFORE / 1x', fill='#806e57')
    draw.text((252, 30), 'C EXPORT / 2x', fill='#914b3c')
    for offset, image in [(0, b), (240, a)]:
        tile.paste(image, (offset+(240-image.width)//2, 58+(220-image.height)//2), image)
    tiles.append(tile)
canvas = Image.new('RGB', (960, 290*3), '#e7dcc1')
for index, tile in enumerate(tiles):
    canvas.paste(tile, ((index%2)*480, (index//2)*290))
output = ROOT / '.local/outputs/readability-study/c-export-comparison.png'
output.parent.mkdir(parents=True, exist_ok=True)
canvas.save(output)
canvas.crop((0, 0, 960, 290)).save(output.with_name('c-export-focus.png'))
print(output)
