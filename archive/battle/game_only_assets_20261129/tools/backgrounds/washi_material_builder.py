"""Export Edo handscroll materials; palette metadata is shared with the atlas manifest."""
from PIL import Image, ImageDraw

PALETTE = {
    'TORINOKO': ['#E8DFC8', '#F4EEDB'], 'SUMI': ['#1C1C1C', '#23211E'],
    'AOTAKE_SEIJI': ['#7E9FA5', '#92B5B8'], 'HINOKI': ['#5A3E2B', '#463224'],
    'SHINSHU': ['#8F1D21', '#B83B26'], 'YAMABUKI': ['#FFA400'],
    'KARESANSUI': ['#D8CEB9'], 'HINOKI_MORNING': ['#6B523E', '#5A4535'], 'MORNING_IVORY': ['#DDD5C2'], 'CLIFF_MASS': ['#43484C','#2B2E33'], 'CLOUD_IVORY': ['#F0E8D5'], 'SCORCHED': ['#36302B'],
    'INLAY': ['#A8967A'], 'MOSS': ['#5C6B4E'], 'DISTANT_INK': ['#9E98A3'],
}


def build(source_dir, save, atlas, grounds):
    source = Image.open(source_dir/'washi_floor.png').convert('RGBA')
    slate = []
    for row, material in enumerate(['cedar', 'karesansui', 'slate']):
        for variant in range(4):
            bounds = (round(variant*source.width/4)+5, round(row*source.height/3)+5,
                      round((variant+1)*source.width/4)-5, round((row+1)*source.height/3)-5)
            tile = source.crop(bounds).resize((64, 64), Image.Resampling.LANCZOS)
            grooves = Image.new('RGBA', tile.size)
            draw = ImageDraw.Draw(grooves)
            seam = (196,185,163,43) if material == 'karesansui' else (62,45,34,64)
            draw.line((0,63,63,63), fill=seam, width=1)
            draw.line((63,0,63,63), fill=seam, width=1)
            if material != 'karesansui':
                draw.line((0,62,62,62), fill=(168,150,122,16), width=1)
            tile = Image.alpha_composite(tile, grooves)
            name = f'ground/{material}_{variant:02}'
            save(name, tile, kind='ground', passable=True, anchor=[0,0], palette=material)
            if name not in grounds: grounds.append(name)
            if material == 'slate': slate.append(tile)
    for variant in range(16):
        save(f'ground/stone_{variant:02}', slate[variant%4], kind='ground', passable=True, anchor=[0,0])
    sky = Image.open(source_dir/'fuji_wash.png').convert('RGBA')
    save('environment/washi_sky', sky, kind='background', anchor=[0,0])
    atlas('washi_sky', ['environment/washi_sky'], 1)
    source = Image.open(source_dir/'ukiyoe_clouds.png').convert('RGBA')
    crop = source.crop(source.getchannel('A').getbbox())
    crop.thumbnail((512,192), Image.Resampling.LANCZOS)
    cloud = Image.new('RGBA', (512,192))
    cloud.alpha_composite(crop, ((512-crop.width)//2,(192-crop.height)//2))
    save('environment/ukiyoe_clouds', cloud, kind='environment', anchor=[256,0])
    atlas('ukiyoe_clouds', ['environment/ukiyoe_clouds'], 1)
