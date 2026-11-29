#!/usr/bin/env python3
"""Build modular 64px shrine terrain from preserved AI art. Requires Pillow.

uv run --with pillow python tools/backgrounds/build_shrine_board.py
uv run --with pillow python tools/backgrounds/build_shrine_board.py --check
"""
from pathlib import Path
import hashlib
import json
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[2]
BG = ROOT / '.local/artifacts/shrine_board'
SOURCE = ROOT / 'archive/sources/backgrounds/authoring/source/shrine_board'
FRAMES = BG / 'frames/shrine_board'
ATLASES = BG / 'atlases/shrine_board'
PREVIEW = BG / 'previews/shrine_board'
META = BG / 'metadata/shrine_board'
ANIM = ROOT / '.local/artifacts/shrine_board/animations/textures/shrine_board'
SIZE = 64
N, E, S, W, NE, SE, SW, NW = (1 << i for i in range(8))
PROPS = ['stone_lantern', 'war_banner', 'fence_horizontal', 'fence_upright',
         'mossy_rocks', 'root_stump', 'ruined_pillar', 'shrub',
         'maple_leaves', 'abandoned_spear', 'reeds', 'shrine_fragment']
records = {}
images = {}


def rel(path):
    return path.relative_to(ROOT).as_posix()


def save(name, image, **metadata):
    path = FRAMES / (name + '.png')
    path.parent.mkdir(parents=True, exist_ok=True)
    image = image.convert('RGBA')
    image.save(path)
    images[name] = image
    records[name] = dict(file=rel(path), size=list(image.size), **metadata)


def normalize_mask(value):
    for diagonal, a, b in [(NE, N, E), (SE, S, E), (SW, S, W), (NW, N, W)]:
        if not (value & a and value & b):
            value &= ~diagonal
    return value


MASKS = sorted({normalize_mask(i) for i in range(256)})


def shape(bits, inset=12, radius=8, natural=False):
    """47-blob topology; outer/inner corners share identical edge profiles."""
    left = 0 if bits & W else inset
    right = SIZE if bits & E else SIZE - inset
    top = 0 if bits & N else inset
    bottom = SIZE if bits & S else SIZE - inset
    mask = Image.new('L', (SIZE, SIZE))
    px = mask.load()
    for y in range(SIZE):
        for x in range(SIZE):
            xx, yy = x + .5, y + .5
            jx = round(1.4*math.sin(x*math.tau/63)+.7*math.sin(x*math.tau*3/63)) if natural else 0
            jy = round(1.4*math.sin(y*math.tau/63)+.7*math.sin(y*math.tau*3/63)) if natural else 0
            inside = (left + (jy if not bits&W else 0) <= xx < right + (jy if not bits&E else 0)
                      and top + (jx if not bits&N else 0) <= yy < bottom + (jx if not bits&S else 0))
            for a, b, diagonal, cx, cy in [
                (W, N, NW, left, top), (E, N, NE, right, top),
                (W, S, SW, left, bottom), (E, S, SE, right, bottom)]:
                if not bits & a and not bits & b:
                    center_x = cx + radius if a == W else cx - radius
                    center_y = cy + radius if b == N else cy - radius
                    at_corner = (xx < center_x if a == W else xx > center_x) and (yy < center_y if b == N else yy > center_y)
                    if at_corner and math.hypot(xx-center_x, yy-center_y) > radius:
                        inside = False
                elif bits & a and bits & b and not bits & diagonal:
                    if math.hypot(xx-cx, yy-cy) < radius:
                        inside = False
            px[x, y] = 255 if inside else 0
    return mask


def periodic_patch(source, material, variant):
    """Mirror a patch into a periodic master; variants share an 8px edge band."""
    w, h = source.size
    qx, qy = material % 2, material // 2
    half = source.crop((qx*w//2+12, qy*h//2+12, (qx+1)*w//2-12, (qy+1)*h//2-12))
    def sample(v):
        x = (v * 83 + 21) % (half.width - 128)
        y = (v * 57 + 35) % (half.height - 128)
        return half.crop((x, y, x+128, y+128)).resize((32, 32), Image.Resampling.NEAREST)
    def mirror(patch):
        out = Image.new('RGB', (64, 64))
        out.paste(patch, (0, 0)); out.paste(ImageOps.mirror(patch), (32, 0))
        out.paste(ImageOps.flip(out.crop((0, 0, 64, 32))), (0, 32))
        return out
    master = mirror(sample(0))
    v = variant + 1
    x, y = (v*83+21) % (half.width-192), (v*57+35) % (half.height-192)
    other = half.crop((x,y,x+192,y+192)).resize((64,64),Image.Resampling.NEAREST)
    blend = Image.new('L', (64, 64))
    blend.putdata([int(255 * min(1, max(0, (min(x,y,63-x,63-y)-4)/8))) for y in range(64) for x in range(64)])
    out = Image.composite(other, master, blend)
    # Reduce microcontrast so characters and projectiles remain readable.
    out = out.point(lambda v: round((v-100)*.72+100))
    out = ImageEnhance.Color(out).enhance(.78)
    return out.convert('RGBA')


def atlas(name, names, columns=8):
    width = max(images[n].width for n in names)
    height = max(images[n].height for n in names)
    out = Image.new('RGBA', (columns*width, math.ceil(len(names)/columns)*height))
    for i, n in enumerate(names):
        x, y = i % columns * width, i // columns * height
        out.paste(images[n], (x, y))
        records[n]['atlas'] = rel(ATLASES / (name+'.png'))
        records[n]['region'] = [x, y, images[n].width, images[n].height]
    out.save(ATLASES / (name+'.png'))


def stone_slab(source, variant):
    """Cut a complete authored slab. Never sample, mirror or synthesize its face."""
    col, row = variant % 4, variant // 4
    bounds = (round(col*source.width/4), round(row*source.height/4),
              round((col+1)*source.width/4), round((row+1)*source.height/4))
    return source.crop(bounds).resize((64,64),Image.Resampling.LANCZOS).convert('RGBA')


def build():
    for path in (FRAMES, ATLASES, PREVIEW, META, ANIM):
        path.mkdir(parents=True, exist_ok=True)
    source = Image.open(SOURCE / 'terrain_surfaces.png').convert('RGB')
    slabs = Image.open(SOURCE / 'stone_slabs.png').convert('RGB')
    grounds = []
    for material, count, index in [('stone',16,0), ('earth',4,2), ('moss',4,3)]:
        for v in range(count):
            name = f'ground/{material}_{v:02}'
            tile = stone_slab(slabs,v) if material=='stone' else periodic_patch(source,index,v)
            save(name, tile, kind='ground', passable=True, anchor=[0,0])
            grounds.append(name)
    paving = Image.open(SOURCE/'paving_variants.png').convert('RGB')
    for row,material in enumerate(['slate','sandstone','broken','reclaimed']):
        for v in range(4):
            name=f'ground/{material}_{v:02}'
            save(name,stone_slab(paving,row*4+v),kind='ground',passable=True,anchor=[0,0])
            grounds.append(name)
    from temple_material_builder import build as build_temple_materials
    build_temple_materials(SOURCE, save, atlas, grounds)
    from washi_material_builder import build as build_washi_materials
    build_washi_materials(SOURCE, save, atlas, grounds)
    atlas('ground', grounds)
    stone = images['ground/stone_00']
    for material in ['earth', 'moss']:
        names = []
        for bits in MASKS:
            tile = images[f'ground/{material}_00'].copy()
            tile.putalpha(shape(bits, 5, 10))
            name = f'transitions/{material}_{bits:03}'
            save(name, tile, kind='ground_overlay', neighbor_mask=bits, anchor=[0,0])
            names.append(name)
        atlas(material+'_transitions', names)
    water = periodic_patch(source, 1, 0)
    bank_rock = periodic_patch(source,0,0)
    river_names = []
    for bits in MASKS:
        mask = shape(bits,natural=True)
        contracted = mask.filter(ImageFilter.MinFilter(9))
        expanded = mask.filter(ImageFilter.MaxFilter(17))
        shore = ImageChops.subtract(expanded, mask)
        depth = ImageChops.subtract(mask, contracted)
        for frame in range(4):
            tile = stone.copy()
            flow = ImageChops.offset(water, frame*16, 0)
            tile.paste(flow, (0,0), mask)
            tile.paste((10,30,32,255), (0,0,64,64), depth.point(lambda x: x*3//4))
            tile.paste(bank_rock, (0,0), shore)
            rim = ImageChops.subtract(expanded, expanded.filter(ImageFilter.MinFilter(3)))
            tile.paste((132,122,93,255), (0,0,64,64), rim.point(lambda a: a//2))
            # Sparse foam belongs to water edge, not a continuous bright outline.
            foam = Image.new('RGBA', (64,64))
            d = ImageDraw.Draw(foam)
            for y in range(2,64,8):
                for x in range(2,64,8):
                    if depth.getpixel((x,y)) and (x+y+frame*8)%24 == 4:
                        d.line((x,y,x+2,y), fill=(113,164,152,155))
            foam.putalpha(ImageChops.multiply(foam.getchannel('A'), mask))
            tile.alpha_composite(foam)
            name = f'river/river_{bits:03}_{frame}'
            save(name, tile, kind='river', neighbor_mask=bits, frame=frame, fps=4, loop=True, passable=False, anchor=[0,0])
            river_names.append(name)
    # Four consecutive columns per shape, one row per shape: animation-friendly layout.
    atlas('river_animated', river_names, 4)
    build_props()
    build_details()
    build_effects()
    build_animation_resource()
    build_preview()
    build_adaptive_props()
    from temple_material_builder import build_props as build_temple_props
    build_temple_props(SOURCE, save, atlas)
    from precinct_builder import build as build_precinct
    build_precinct(SOURCE, save, atlas)
    from floating_island_builder import build as build_floating_island
    build_floating_island(SOURCE, save, atlas, FRAMES, PREVIEW)
    from ishi_bridge_builder import build as build_ishi
    build_ishi(SOURCE, save, atlas)
    manifest = dict(version=3, theme='shrine_board', tile_size=[64,64], filter='nearest',
                    neighbor_bits=dict(N=N,E=E,S=S,W=W,NE=NE,SE=SE,SW=SW,NW=NW),
                    blob_masks=MASKS, seed=20261101,
                    notes='Diagonal bits apply only when both adjacent cardinal bits are set. Neighbor means same terrain. Metadata passable is descriptive, not connected to the battle simulator.',
                    assets=records)
    from washi_material_builder import PALETTE
    manifest['palette'] = PALETTE
    manifest['art_direction'] = 'Edo ukiyo-e handscroll, washi and sumi pixel wash'
    (META/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    hashes = {rel(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(SOURCE.glob('*.png'))}
    (META/'source_hashes.json').write_text(json.dumps(hashes,indent=2)+'\n')


def build_props():
    source = Image.open(SOURCE/'props.png').convert('RGBA')
    # Audited crop bands: generated objects do not lie on exact 1/3 boundaries.
    rows = [0, round(source.height*.37), round(source.height*.685), source.height]
    for i, name in enumerate(PROPS):
        col, row = i%4, i//4
        crop = source.crop((round(col*source.width/4), rows[row], round((col+1)*source.width/4), rows[row+1]))
        bbox = crop.getchannel('A').point(lambda a:255 if a>40 else 0).getbbox()
        if not bbox:
            raise ValueError(f'Empty sprite: {name}')
        crop = crop.crop(bbox)
        scale = min(112/crop.width, 112/crop.height)
        crop = crop.resize((max(1,round(crop.width*scale)),max(1,round(crop.height*scale))), Image.Resampling.NEAREST)
        canvas = Image.new('RGBA',(128,128))
        canvas.alpha_composite(crop,((128-crop.width)//2,120-crop.height))
        save('props/'+name,canvas,kind='decoration',anchor=[64,120],footprint='visual_only')
    atlas('props', ['props/'+n for n in PROPS],4)


def build_adaptive_props():
    source=Image.open(SOURCE/'adaptive_props.png').convert('RGBA')
    from shrine_scene_builder import cut_sprite
    # Audited column/row gutters: the canopy columns are wider than masonry columns.
    cols=[0,round(source.width*.28646),round(source.width*.52083),round(source.width*.75),source.width]
    rows=[0,round(source.height*.55664),source.height]
    names=['pine','maple','wall','gate','boulder','shrub','banner_fence','steps']
    for i,name in enumerate(names):
        col,row=i%4,i//4
        image=cut_sprite(source,(cols[col],rows[row],cols[col+1],rows[row+1]),(128,192))
        save('perimeter/'+name,image,kind='environment',anchor=[64,184],placement='outside_logical_board')
    atlas('adaptive_perimeter',['perimeter/'+name for name in names],4)


def build_details():
    rng = random.Random(20261101)
    for i in range(8):
        tile=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(tile)
        if i<4:
            for _ in range(6):
                x,y=rng.randrange(10,54),rng.randrange(10,54)
                d.polygon([(x,y-2),(x+3,y),(x+1,y+2),(x-2,y+1)],fill=rng.choice([(128,56,32,210),(158,73,37,220),(101,64,39,210)]))
        elif i<6:
            points=[(rng.randrange(12,52),8)]
            for y in range(16,57,8):
                points.append((max(8,min(56,points[-1][0]+rng.randrange(-9,10))),y))
            d.line(points,fill=(44,41,35,165),width=1)
        else:
            d.ellipse((14,17,48,46),fill=(28,29,26,45))
            for _ in range(25):
                x,y=rng.randrange(17,47),rng.randrange(20,44)
                d.point((x,y),fill=(28,28,25,rng.randrange(30,90)))
        save(f'decals/decal_{i:02}',tile,kind='decal',anchor=[0,0])
    atlas('decals',[f'decals/decal_{i:02}' for i in range(8)])
    # Perimeter overlays: bits describe exposed board edges. Place over outermost ground cells.
    names=[]
    for bits in range(16):
        tile=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(tile)
        if bits&N:
            d.rectangle((0,0,63,3),fill=(49,47,39,255)); d.line((0,4,63,4),fill=(148,137,106,255))
        if bits&S:
            d.rectangle((0,56,63,63),fill=(45,44,38,255)); d.line((0,55,63,55),fill=(140,127,94,255))
            for x in range(0,64,16): d.line((x,57,x,63),fill=(29,32,29,255))
        if bits&W:
            d.rectangle((0,0,3,63),fill=(55,54,43,255)); d.line((4,0,4,63),fill=(134,126,94,255))
        if bits&E:
            d.rectangle((58,0,63,63),fill=(40,43,37,255)); d.line((57,0,57,63),fill=(126,117,87,255))
        name=f'edges/edge_{bits:02}';save(name,tile,kind='perimeter_overlay',exposed_edges=bits,anchor=[0,0]);names.append(name)
    atlas('edges',names)


def build_animation_resource():
    path='res://'+rel(ATLASES/'river_animated.png')
    lines=['[gd_resource type="SpriteFrames" load_steps=190 format=3]', '',f'[ext_resource type="Texture2D" path="{path}" id="1"]','']
    for row,bits in enumerate(MASKS):
        for f in range(4):
            lines += [f'[sub_resource type="AtlasTexture" id="river_{bits}_{f}"]', 'atlas = ExtResource("1")',f'region = Rect2({f*64}, {row*64}, 64, 64)','']
    lines += ['[resource]','animations = [']
    for i,bits in enumerate(MASKS):
        frames=', '.join('{"duration": 1.0, "texture": SubResource("river_'+str(bits)+'_'+str(f)+'")}' for f in range(4))
        lines += ['{',f'"frames": [{frames}],','"loop": true,',f'"name": &"river_{bits:03}",','"speed": 4.0','}'+(',' if i<len(MASKS)-1 else '')]
    lines += [']','']
    (ANIM/'river_frames.tres').write_text('\n'.join(lines))


def build_effects():
    names=[]
    for kind in ['lantern_glow','mist']:
        for f in range(4):
            w,h=(128,128) if kind=='lantern_glow' else (256,128)
            tile=Image.new('RGBA',(w,h)); pixels=tile.load()
            for y in range(h):
                for x in range(w):
                    if kind=='lantern_glow':
                        dist=math.hypot(x-63.5,y-63.5)/60
                        alpha=round(max(0,1-dist)**2*[44,51,57,49][f])
                        pixels[x,y]=(235,155,58,alpha)
                    else:
                        xx=(x+f*64)%256
                        cloud=.5+.22*math.sin(xx*math.tau/256)+.17*math.cos(xx*math.tau/128+y/25)
                        vertical=max(0,1-abs(y-63.5)/63.5)**2
                        pixels[x,y]=(130,151,149,round(27*cloud*vertical))
            name=f'effects/{kind}_{f}'
            save(name,tile,kind='effect',frame=f,fps=4 if kind=='lantern_glow' else 2,loop=True,anchor=[w//2,h//2])
            names.append(name)
    atlas('effects',names,4)
    lines=['[gd_resource type="SpriteFrames" load_steps=10 format=3]','',
           '[ext_resource type="Texture2D" path="res://'+rel(ATLASES/'effects.png')+'" id="1"]','']
    for i,name in enumerate(names):
        x,y,w,h=records[name]['region']
        lines += [f'[sub_resource type="AtlasTexture" id="effect_{i}"]','atlas = ExtResource("1")',f'region = Rect2({x}, {y}, {w}, {h})','']
    lines += ['[resource]','animations = [']
    for row,kind in enumerate(['lantern_glow','mist']):
        frame_list=', '.join('{"duration": 1.0, "texture": SubResource("effect_'+str(row*4+f)+'")}' for f in range(4))
        lines += ['{',f'"frames": [{frame_list}],','"loop": true,',f'"name": &"{kind}",',f'"speed": {4.0 if row==0 else 2.0}','}'+(',' if row==0 else '')]
    lines += [']','']
    (ANIM/'effects_frames.tres').write_text('\n'.join(lines))


def board_mask(cells,x,y):
    offsets=[(0,-1,N),(1,0,E),(0,1,S),(-1,0,W),(1,-1,NE),(1,1,SE),(-1,1,SW),(-1,-1,NW)]
    return normalize_mask(sum(bit for dx,dy,bit in offsets if (x+dx,y+dy) in cells))


def build_preview():
    study=Image.new('RGBA',(8*64,5*64))
    for y in range(5):
        for x in range(8):
            pick=random.Random(20261101+x*91+y*313)
            v=pick.randrange(8) if pick.random()<.85 else pick.randrange(8,12)
            if y==4 and x in [0,7]: v=12+x%4
            study.paste(images[f'ground/stone_{v:02}'],(x*64,y*64))
    study.resize((1024,640),Image.Resampling.NEAREST).save(PREVIEW/'floor_study.png')
    from shrine_scene_builder import build_scene
    build_scene(images,records,save,atlas)


def check():
    manifest=json.loads((META/'manifest.json').read_text())
    assert len(MASKS)==47
    for name,entry in manifest['assets'].items():
        path=ROOT/entry['file']; im=Image.open(path)
        assert list(im.size)==entry['size'],name
        assert im.mode=='RGBA',name
        if entry['kind'] in ['ground','ground_overlay','river','perimeter_overlay','decal']: assert im.size==(64,64),name
        sheet=Image.open(ROOT/entry['atlas'])
        x,y,w,h=entry['region']
        assert sheet.crop((x,y,x+w,y+h)).tobytes()==im.tobytes(),name
        if entry['kind'] in ['decoration','ground_overlay','structure','bank_overlay','environment','scene_layer','decal','effect'] and entry.get('neighbor_mask') != 255:
            assert im.getchannel('A').getextrema()[0]==0,name
    # Continuous materials match at edges. Slab joints are individually authored artwork.
    for kind,count in [('earth',4),('moss',4)]:
        master=Image.open(FRAMES/f'ground/{kind}_00.png')
        for v in range(count):
            im=Image.open(FRAMES/f'ground/{kind}_{v:02}.png')
            assert im.crop((0,0,1,64)).tobytes()==master.crop((63,0,64,64)).tobytes()
            assert im.crop((0,0,64,1)).tobytes()==master.crop((0,63,64,64)).tobytes()
    cliff_edge = Image.open(FRAMES/'island/front_00.png').crop((0,0,1,168)).tobytes()
    for variant in range(6):
        cliff = Image.open(FRAMES/f'island/front_{variant:02}.png')
        assert cliff.size == (64,168)
        assert cliff.getchannel('A').getextrema()[0] == 0
        assert cliff.crop((0,0,1,168)).tobytes() == cliff_edge
        assert cliff.crop((63,0,64,168)).tobytes() == cliff_edge
    # Exhaust all compatible neighbor configurations; shoreline geometry must agree.
    offsets=[(E,W,[(63,y) for y in range(64)],[(0,y) for y in range(64)],[(NE,N),(SE,S)],[(N,NW),(S,SW)]),
             (S,N,[(x,63) for x in range(64)],[(x,0) for x in range(64)],[(SW,W),(SE,E)],[(W,NW),(E,NE)])]
    comparisons=0
    for a,b,edge_a,edge_b,pairs1,pairs2 in offsets:
        for m in MASKS:
            if not m&a: continue
            for n in MASKS:
                if not n&b: continue
                if not all(bool(m&i)==bool(n&j) for i,j in pairs1+pairs2): continue
                aa,bb=shape(m,natural=True),shape(n,natural=True)
                assert [aa.getpixel(p) for p in edge_a]==[bb.getpixel(p) for p in edge_b],(m,n)
                comparisons+=1
    for p,h in json.loads((META/'source_hashes.json').read_text()).items():
        assert hashlib.sha256((ROOT/p).read_bytes()).hexdigest()==h,p
    described={entry['file'] for entry in manifest['assets'].values()}
    actual={rel(p) for p in FRAMES.rglob('*.png')}
    assert described==actual, ('Unmanaged or missing frame images',actual^described)
    layout=json.loads((META/'example_layout.json').read_text())
    bridges={tuple(cell) for item in layout['bridges'] for cell in item['walkable_cells']}
    walkable={tuple(cell['cell']) for cell in layout['cells'] if not cell['river']}|bridges
    visited={(1,1)}; pending=[(1,1)]
    while pending:
        x,y=pending.pop()
        for neighbor in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)]:
            if neighbor in walkable and neighbor not in visited:
                visited.add(neighbor);pending.append(neighbor)
    assert (14,7) in visited, 'Example banks must be connected through a bridge'
    for item in layout['bridges']:
        assert all(tuple(cell) in walkable for cell in item['walkable_cells'])
    scene=PREVIEW/'shrine_board.tscn'
    assert scene.is_file()
    print(f'PASS: {len(manifest["assets"])} assets, 47 blob configurations, {comparisons} compatible shoreline seams; atlas regions, alpha, square dimensions, material seams and source hashes verified.')


if __name__=='__main__':
    if '--check' in sys.argv:
        from build_map_themes import check_published
        check_published(ROOT / 'assets/battle/shrine_board/manifest.json')
    else:
        build()
        check()
