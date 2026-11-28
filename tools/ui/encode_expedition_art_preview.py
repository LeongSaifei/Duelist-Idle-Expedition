"""Create compact review boards from the actual fifty-icon atlas and engine captures."""
from pathlib import Path
import json
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / '.local/artifacts/expedition-50'

def main():
    regions = json.loads((ROOT / 'assets/backgrounds/metadata/expedition/regions.json').read_text())['regions']
    scenes = Image.new('RGB', (1000, 1410), '#ded9c9')
    for index in range(10):
        source = Image.open(OUT / f'region-{index:02d}.png').convert('RGB')
        source = source.resize((500,281), Image.Resampling.LANCZOS)
        scenes.paste(source, ((index % 2)*500, (index // 2)*282))
    scenes.save(OUT / 'scenes-overview.png')
    atlas = Image.open(ROOT / 'assets/ui/icons/frames/expedition/expedition_landmarks.png').convert('RGBA')
    icons = Image.new('RGB', (1520, 920), '#b0b8af')
    draw = ImageDraw.Draw(icons)
    font = ImageFont.truetype(str(ROOT/'archive/sources/fonts/noto/NotoSansSC-VF.ttf'), 13)
    for index in range(50):
        row, col = divmod(index, 5)
        sprite = atlas.crop((col*192, row*192, (col+1)*192, (row+1)*192))
        sprite = sprite.resize((144,144), Image.Resampling.NEAREST)
        x,y=(index%10)*152,(index//10)*184
        icons.paste(sprite,(x+4,y+4),sprite)
        caption=f'{index+1:02d} · {regions[index//5]["name"]}'
        draw.text((x+7,y+153),caption,fill='#273630',font=font)
    icons.save(OUT/'icons-50.png')
    paths=sorted((OUT/'frames').glob('frame-*.png'))
    assert len(paths)==180
    frames=[Image.open(path).convert('RGB') for path in paths]
    frames[0].save(OUT/'journey.webp',save_all=True,append_images=frames[1:],duration=100,loop=0,quality=84,method=4)
    print('Saved ten-scene overview, fifty-icon board and180-frame horizontal journey')

if __name__=='__main__':
    main()
