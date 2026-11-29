"""Export quiet 64px temple floors and a transparent hanging-root module."""
from PIL import Image, ImageDraw


def build(source_dir, save, atlas, grounds):
    source = Image.open(source_dir / 'temple_floor.png').convert('RGBA')
    tiles = {}
    for row, material in enumerate(['slate', 'cedar']):
        for variant in range(4):
            box = (round(variant*source.width/4)+5, round(row*source.height/2)+5,
                   round((variant+1)*source.width/4)-5, round((row+1)*source.height/2)-5)
            tile = source.crop(box).resize((64, 64), Image.Resampling.LANCZOS)
            # One subdued pixel of inlay, no baked black gutters from the master sheet.
            draw = ImageDraw.Draw(tile)
            seam = (27, 47, 51, 255) if material == 'slate' else (53, 37, 29, 255)
            draw.line((0, 63, 63, 63), fill=seam)
            draw.line((63, 0, 63, 63), fill=seam)
            name = f'ground/{material}_{variant:02}'
            save(name, tile, kind='ground', passable=True, anchor=[0, 0])
            if name not in grounds:
                grounds.append(name)
            tiles[variant] = tile if material == 'slate' else tiles.get(variant)
    # Existing locked stone IDs retain their indices and use clean slate faces.
    for variant in range(16):
        save(f'ground/stone_{variant:02}', tiles[variant % 4], kind='ground', passable=True, anchor=[0, 0])
    source = Image.open(source_dir / 'ancient_roots.png').convert('RGBA')
    crop = source.crop(source.getchannel('A').getbbox())
    crop.thumbnail((128, 192), Image.Resampling.LANCZOS)
    root = Image.new('RGBA', (128, 192))
    root.alpha_composite(crop, ((128-crop.width)//2, 0))
    save('island/ancient_roots', root, kind='environment', anchor=[64, 0], placement='south_cliff')
    atlas('ancient_roots', ['island/ancient_roots'], 1)


def build_props(source_dir, save, atlas):
    for filename, name, size, foot in [
        ('flat_pebble.png', 'banks/flat_pebble', (40, 24), False),
        ('majestic_torii.png', 'perimeter/gate', (128, 192), True),
    ]:
        source = Image.open(source_dir / filename).convert('RGBA')
        crop = source.crop(source.getchannel('A').getbbox())
        crop.thumbnail((size[0], size[1]-8 if foot else size[1]), Image.Resampling.LANCZOS)
        image = Image.new('RGBA', size)
        y = size[1]-8-crop.height if foot else (size[1]-crop.height)//2
        image.alpha_composite(crop, ((size[0]-crop.width)//2, y))
        save(name, image, kind='environment', anchor=[size[0]//2, size[1]-8 if foot else size[1]//2])
    atlas('temple_props', ['banks/flat_pebble', 'perimeter/gate'], 2)
