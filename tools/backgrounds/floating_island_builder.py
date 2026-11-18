"""Export tile-sized modular cutouts from the preserved transparent cliff master."""
from PIL import Image, ImageChops, ImageDraw


def build(source_dir, save, atlas):
    source = Image.open(source_dir / 'floating_cliff.png').convert('RGBA')
    # The authored top attachment line is y=137; keep the entire hanging silhouette.
    strip = source.crop((0, 137, 1536, 809)).resize((384, 168), Image.Resampling.LANCZOS)
    names = []
    patches = [strip.crop((i*64, 0, (i+1)*64, 168)) for i in range(6)]
    # All variants use one shared RGBA edge column, including the transparent teeth.
    seam = Image.blend(strip.crop((0, 0, 1, 168)), strip.crop((383, 0, 384, 168)), .5)
    for i, patch in enumerate(patches):
        for d in range(4):
            blend = (4-d)/4
            for x in [d, 63-d]:
                band = Image.blend(patch.crop((x, 0, x+1, 168)), seam, blend)
                patch.paste(band, (x, 0))
        name = f'island/front_{i:02}'
        save(name, patch, kind='island_cliff', anchor=[0, 0], attachment_y=0, logical_width=1)
        names.append(name)
    for side, index in [('west', 1), ('east', 4)]:
        name = 'island/side_' + side
        save(name, patches[index], kind='island_cliff', anchor=[0, 0], attachment_y=0, logical_width=1)
        names.append(name)
    for corner, index in [('nw', 0), ('ne', 5), ('sw', 2), ('se', 3)]:
        patch = patches[index].copy()
        mask = Image.new('L', patch.size)
        points = [(0, 0), (64, 0), (64, 168), (34, 160), (12, 100)] if corner.endswith('w') else [(0, 0), (64, 0), (52, 100), (30, 160), (0, 168)]
        ImageDraw.Draw(mask).polygon(points, fill=255)
        patch.putalpha(ImageChops.multiply(patch.getchannel('A'), mask))
        name = 'island/corner_' + corner
        save(name, patch, kind='island_cliff', anchor=[0, 0], attachment_y=0, logical_width=1)
        names.append(name)
    # Thin back-facing edge cap; the back face is occluded by the island surface.
    for i in range(2):
        name = f'island/lip_{i:02}'
        save(name, patches[i].crop((0, 0, 64, 16)), kind='island_lip', anchor=[0, 0], attachment_y=0, logical_width=1)
        names.append(name)
    atlas('floating_island', names, 6)
    preview = Image.new('RGBA', (576, 618), (16, 28, 32, 255))
    draw = ImageDraw.Draw(preview)
    for i, name in enumerate(names):
        patch = Image.open(source_dir.parents[2] / 'frames/shrine_board' / (name + '.png'))
        x, y = (i % 6)*96+16, (i // 6)*206+8
        preview.alpha_composite(patch, (x, y))
        draw.text((x-8, y+174), name.split('/')[-1], fill=(210, 220, 220))
    preview_dir = source_dir.parents[2] / 'previews/shrine_board'
    preview.save(preview_dir / 'island_modules.png')
