"""Assemble the shrine terrain, bank, bridge and environment layers from real assets."""
from pathlib import Path
import json
import random
import math
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
BG = ROOT/'.local/artifacts/shrine_board'
SOURCE = ROOT/'archive/sources/backgrounds/authoring/source/shrine_board'
PREVIEW = BG/'previews/shrine_board'
META = BG/'metadata/shrine_board'
WIDTH, HEIGHT = 1408, 1152
ORIGIN = (192, 288)
COLS, ROWS, TILE = 16, 9, 64
N,E,S,W,NE,SE,SW,NW = (1<<i for i in range(8))


def cut_sprite(source, bounds, size):
    crop=source.crop(bounds).convert('RGBA')
    box=crop.getchannel('A').point(lambda a:255 if a>32 else 0).getbbox()
    if box is None: raise ValueError('Empty authored module')
    crop=crop.crop(box)
    scale=min((size[0]-4)/crop.width,(size[1]-4)/crop.height)
    crop=crop.resize((max(1,round(crop.width*scale)),max(1,round(crop.height*scale))),Image.Resampling.LANCZOS)
    out=Image.new('RGBA',size)
    out.alpha_composite(crop,((size[0]-crop.width)//2,(size[1]-crop.height)//2))
    return out


def modules(save,atlas,images):
    source=Image.open(SOURCE/'bank_modules.png').convert('RGBA')
    names=['east','west','south','north','convex_nw','convex_ne','convex_sw','convex_se',
           'concave_nw','concave_ne','concave_sw','concave_se']
    for i,name in enumerate(names):
        col,row=i%4,i//4
        bounds=(round(col*source.width/4),round(row*source.height/3),
                round((col+1)*source.width/4),round((row+1)*source.height/3))
        size=(48,96) if i<2 else (96,48) if i<4 else (64,64)
        anchor={'concave_nw':[20,20],'concave_ne':[44,20],
                'concave_sw':[20,44],'concave_se':[44,44]}.get(name,[size[0]//2,size[1]//2])
        save('banks/'+name,cut_sprite(source,bounds,size),kind='bank_overlay',
             anchor=anchor,water_direction=name,extends_across_cell=True)
    atlas('banks',['banks/'+n for n in names],4)
    source=Image.open(SOURCE/'bridges_depth.png').convert('RGBA')
    names=['horizontal','wood_horizontal','vertical','wood_vertical']
    for i,name in enumerate(names):
        col,row=i%2,i//2
        # Audited gap between horizontal bridge bottoms and vertical bridge tops.
        bands=[0,410,source.height]
        bounds=(round(col*source.width/2),bands[row],
                round((col+1)*source.width/2),bands[row+1])
        size=(192,128) if row==0 else (128,192)
        save('bridges/'+name,cut_sprite(source,bounds,size),kind='structure',
             anchor=[size[0]//2,size[1]//2],passable=True,
             logical_footprint=[2,1] if row==0 else [1,2],shadow_included=True)
    atlas('bridges',['bridges/'+n for n in names],4)
    source=Image.open(SOURCE/'environment_frame.png').convert('RGBA')
    # No nonuniform stretching: preserve the authored source at native pixel density.
    if source.width>WIDTH or source.height>HEIGHT: raise ValueError('Frame exceeds authored canvas')
    frame=Image.new('RGBA',(WIDTH,HEIGHT));frame.alpha_composite(source,(0,0))
    save('environment/frame',frame,kind='environment',anchor=[0,0],layout='fixed_frame_16x9')
    for name,x,y in [('nw',0,0),('ne',WIDTH//2,0),('sw',0,HEIGHT//2),('se',WIDTH//2,HEIGHT//2)]:
        save('environment/quadrant_'+name,frame.crop((x,y,x+WIDTH//2,y+HEIGHT//2)),
             kind='environment',anchor=[0,0],placement=[x,y])
    atlas('environment_quadrants',['environment/quadrant_'+n for n in ['nw','ne','sw','se']],2)
    # The full frame is an alternative to the four quadrants, never draw both.
    atlas('environment_frame',['environment/frame'],1)
    source=Image.open(SOURCE/'waterfall.png').convert('RGBA')
    save('environment/waterfall',cut_sprite(source,(0,0,*source.size),(192,288)),
         kind='environment',anchor=[96,12],placement='river_exit')
    atlas('waterfall',['environment/waterfall'],1)


def neighbor_mask(cells,x,y):
    offsets=[(0,-1,N),(1,0,E),(0,1,S),(-1,0,W),(1,-1,NE),(1,1,SE),(-1,1,SW),(-1,-1,NW)]
    result=sum(bit for dx,dy,bit in offsets if (x+dx,y+dy) in cells)
    for diagonal,a,b in [(NE,N,E),(SE,S,E),(SW,S,W),(NW,N,W)]:
        if not (result&a and result&b):result&=~diagonal
    return result


def place_center(layer,image,center):
    layer.alpha_composite(image,(round(center[0]-image.width/2),round(center[1]-image.height/2)))


def build_scene(images,records,save,atlas):
    modules(save,atlas,images)
    river={(x,y) for y in range(ROWS) for x in ([7,8] if y<3 or y>5 else [8,9])}
    earth={(x,y) for x,y in [(2,3),(3,3),(4,3),(2,4),(3,4),(4,4),(3,5),(4,5),(5,5),
                            (11,1),(12,1),(11,2),(12,2),(13,2),(12,3),(13,3),
                            (10,6),(11,6),(12,6),(11,7),(12,7)]}
    moss={(x,y) for y in range(ROWS) for x in range(COLS)
          if x in [0,1,COLS-2,COLS-1] or y in [0,ROWS-1]}
    moss|={(5,1),(6,1),(6,2),(6,3),(10,4),(10,5),(9,6),(5,7),(6,7),(6,8)}
    terrain=Image.new('RGBA',(WIDTH,HEIGHT));layout=[]
    # A decorative paved apron sits outside the logical board under the irregular frame.
    for y in range(-1,ROWS+1):
        for x in range(-1,COLS+1):
            rng=random.Random(20261101+x*193+y*357)
            v=rng.randrange(8) if rng.random()<.7 else rng.randrange(8,16)
            ground=f'ground/stone_{v:02}'
            if (x,y) in earth:
                ground=f'ground/broken_{rng.randrange(4):02}'
            elif y in [2,7] and (3<=x<=6 or 10<=x<=13):
                ground=f'ground/sandstone_{rng.randrange(4):02}'
            elif (2<=x<=4 and 1<=y<=2) or (11<=x<=13 and 5<=y<=6):
                ground=f'ground/slate_{rng.randrange(4):02}'
            elif (x,y) in moss and rng.random()<.65:
                ground=f'ground/reclaimed_{rng.randrange(4):02}'
            tile=images[ground].copy()
            for kind,cells,strength in [('earth',earth,210),('moss',moss,175)]:
                if (x,y) in cells:
                    overlay=images[f'transitions/{kind}_{neighbor_mask(cells,x,y):03}'].copy()
                    effective=strength//2 if 'broken' in ground or 'reclaimed' in ground else strength
                    overlay.putalpha(overlay.getchannel('A').filter(ImageFilter.GaussianBlur(1.6)).point(lambda a:a*effective//255))
                    tile.alpha_composite(overlay)
            pos=(ORIGIN[0]+x*64,ORIGIN[1]+y*64)
            terrain.alpha_composite(tile,pos)
            if 0<=x<COLS and 0<=y<ROWS:
                layout.append(dict(cell=[x,y],ground=ground,
                                   earth=(x,y) in earth,moss=(x,y) in moss,
                                   river=(x,y) in river,deployable=1<=x<=14 and 1<=y<=7 and (x,y) not in river))
    # Water is a continuous world-space material, not a per-cell inset canal.
    source=Image.open(SOURCE/'terrain_surfaces.png').convert('RGBA')
    water=source.crop((source.width//2+8,8,source.width-8,source.height//2-8)).resize((128,128),Image.Resampling.LANCZOS)
    water_mask=Image.new('L',(WIDTH,HEIGHT));d=ImageDraw.Draw(water_mask)
    for x,y in river:
        px,py=ORIGIN[0]+x*64,ORIGIN[1]+y*64
        d.rectangle((px,py,px+63,py+63),fill=255)
    # Continue to the rim; the waterfall overlays the lower cliff.
    d.rectangle((ORIGIN[0]+7*64,ORIGIN[1]-32,ORIGIN[0]+9*64-1,ORIGIN[1]),fill=255)
    d.rectangle((ORIGIN[0]+7*64,ORIGIN[1]+ROWS*64-1,ORIGIN[0]+9*64-1,ORIGIN[1]+ROWS*64+20),fill=255)
    shore=Image.new('RGBA',(WIDTH,HEIGHT));bank_placements=[]
    for x,y in sorted(river,key=lambda p:(p[1],p[0])):
        px,py=ORIGIN[0]+x*64,ORIGIN[1]+y*64
        for dx,dy,name,cx,cy in [(-1,0,'east',px,py+32),(1,0,'west',px+64,py+32),
                                 (0,-1,'south',px+32,py),(0,1,'north',px+32,py+64)]:
            if (x+dx,y+dy) not in river and 0<=y+dy<ROWS:
                place_center(shore,images['banks/'+name],(cx,cy))
                bank_placements.append(dict(asset='banks/'+name,center=[cx,cy]))
    # Authoring corners cover straight-strip junctions, with an explicit 2x2 water test.
    for vy in range(1,ROWS):
        for vx in range(1,COLS):
            around=[(vx-1,vy-1),(vx,vy-1),(vx-1,vy),(vx,vy)]
            wet=[p in river for p in around]
            if sum(wet) in [1,3]:
                lone=wet.index(True) if sum(wet)==1 else wet.index(False)
                # Concave source artwork names the land-facing L, opposite the single wet quadrant.
                orientation=['se','sw','ne','nw'][lone] if sum(wet)==1 else ['nw','ne','sw','se'][lone]
                name=('concave_' if sum(wet)==1 else 'convex_')+orientation
                center=(ORIGIN[0]+vx*64,ORIGIN[1]+vy*64)
                anchor=records['banks/'+name]['anchor']
                shore.alpha_composite(images['banks/'+name],(center[0]-anchor[0],center[1]-anchor[1]))
                bank_placements.append(dict(asset='banks/'+name,center=list(center)))
    bridges=Image.new('RGBA',(WIDTH,HEIGHT));bridge_placements=[]
    for kind,y in [('horizontal',2),('wood_horizontal',7)]:
        center=(ORIGIN[0]+8*64,ORIGIN[1]+y*64+32)
        place_center(bridges,images['bridges/'+kind],center)
        bridge_placements.append(dict(asset='bridges/'+kind,center=list(center),walkable_cells=[[7,y],[8,y]]))
    accents=Image.new('RGBA',(WIDTH,HEIGHT))
    # Reeds and roots grow on the bank, not in the units' central fighting lanes.
    for name,x,y,scale in [('reeds',6.25,1,.60),('reeds',10,4,.65),('mossy_rocks',6.1,5.9,.55),
                           ('root_stump',10.2,6.7,.55),('shrub',1.4,6.7,.65),('maple_leaves',3,1,.5),
                           ('abandoned_spear',12.7,6.2,.5),('maple_leaves',12,4,.45)]:
        sprite=images['props/'+name]
        sprite=sprite.resize((round(128*scale),round(128*scale)),Image.Resampling.LANCZOS)
        center=(ORIGIN[0]+x*64,ORIGIN[1]+y*64)
        place_center(accents,sprite,center)
    waterfall=Image.new('RGBA',(WIDTH,HEIGHT))
    waterfall.alpha_composite(images['environment/waterfall'],(ORIGIN[0]+8*64-96,ORIGIN[1]+ROWS*64-20))
    static_layers={'terrain':terrain,'shoreline':shore,'bridges':bridges,'accents':accents,'waterfall':waterfall}
    for name,layer in static_layers.items():
        save('scene_layers/'+name,layer,kind='scene_layer',anchor=[0,0])
    # Save map-level water plates for the native scene, retain tile-level water as library assets.
    frames=[]
    for frame in range(4):
        flow=Image.new('RGBA',(WIDTH,HEIGHT))
        for y in range(0,HEIGHT,128):
            for x in range(-128,WIDTH,128): flow.alpha_composite(water,(x+frame*32,y))
        flow.putalpha(water_mask)
        save(f'scene_layers/water_{frame}',flow,kind='scene_layer',anchor=[0,0],frame=frame,fps=4,loop=True)
        out=Image.new('RGBA',(WIDTH,HEIGHT),(15,25,30,255))
        for layer in [terrain,flow,shore,bridges,accents,images['environment/frame'],waterfall]:out.alpha_composite(layer)
        frames.append(out)
    atlas('scene_layers',['scene_layers/'+n for n in list(static_layers)+[f'water_{i}' for i in range(4)]],3)
    frames[0].save(PREVIEW/'assembled_0.png')
    frames[0].save(PREVIEW/'assembled.gif',save_all=True,append_images=frames[1:],duration=250,loop=0)
    frames[0].crop((ORIGIN[0]+5*64,ORIGIN[1]+64,ORIGIN[0]+11*64,ORIGIN[1]+8*64)).resize((768,896),Image.Resampling.NEAREST).save(PREVIEW/'river_bridge_detail.png')
    terrain.crop((ORIGIN[0]+64,ORIGIN[1]+64,ORIGIN[0]+6*64,ORIGIN[1]+7*64)).resize((640,768),Image.Resampling.NEAREST).save(PREVIEW/'terrain_detail.png')
    (META/'example_layout.json').write_text(json.dumps(dict(version=3,width=COLS,height=ROWS,tile_size=64,
        origin=list(ORIGIN),canvas_size=[WIDTH,HEIGHT],safe_deployment_rect=[1,1,14,7],seed=20261101,
        cells=layout,banks=bank_placements,bridges=bridge_placements,
        layer_order=['terrain','water','shoreline','bridges','accents','environment/frame','waterfall']),indent=2)+'\n')
    write_native_scene(records)


def write_native_scene(records):
    root=ROOT/'.local/artifacts/shrine_board/animations'
    scene_path=PREVIEW/'shrine_board.tscn'
    resource=root/'textures/shrine_board/scene_water_frames.tres'
    scene_path.parent.mkdir(parents=True,exist_ok=True)
    lines=['[gd_resource type="SpriteFrames" load_steps=5 format=3]','']
    for frame in range(4):
        path=records[f'scene_layers/water_{frame}']['file']
        lines.append(f'[ext_resource type="Texture2D" path="res://{path}" id="{frame+1}"]')
    frames=', '.join('{"duration": 1.0, "texture": ExtResource("'+str(i+1)+'")}' for i in range(4))
    lines+=['','[resource]',f'animations = [{{"frames": [{frames}], "loop": true, "name": &"flow", "speed": 4.0}}]','']
    resource.write_text('\n'.join(lines))
    layers=['terrain','shoreline','bridges','accents','waterfall']
    paths=[records['scene_layers/'+n]['file'] for n in layers]+[records['environment/frame']['file']]
    lines=['[gd_scene load_steps=8 format=3]','']
    for i,path in enumerate(paths):lines.append(f'[ext_resource type="Texture2D" path="res://{path}" id="{i+1}"]')
    lines+=['[ext_resource type="SpriteFrames" path="res://.local/artifacts/shrine_board/animations/textures/shrine_board/scene_water_frames.tres" id="7"]','',
            '[node name="ShrineBoard" type="Node2D"]','texture_filter = 1','metadata/canvas_size = Vector2i(1408, 1152)',
            'metadata/tile_size = Vector2i(64, 64)','metadata/board_origin = Vector2i(192, 288)',
            'metadata/safe_deployment_rect = Rect2i(1, 1, 14, 7)','',
            '[node name="Backdrop" type="Polygon2D" parent="."]',
            'polygon = PackedVector2Array(0, 0, 1408, 0, 1408, 1152, 0, 1152)',
            'color = Color(0.058824, 0.098039, 0.117647, 1)','']
    for name,ext in [('Terrain',1),('Water',None),('Shoreline',2),('Bridges',3),('Accents',4),('Environment',6),('Waterfall',5)]:
        if ext is None:
            lines+=['[node name="Water" type="AnimatedSprite2D" parent="."]','sprite_frames = ExtResource("7")','animation = &"flow"','autoplay = "flow"','centered = false','']
        else:lines += [f'[node name="{name}" type="Sprite2D" parent="."]',f'texture = ExtResource("{ext}")','centered = false','']
    scene_path.write_text('\n'.join(lines))
