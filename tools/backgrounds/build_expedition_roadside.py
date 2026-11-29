"""Camp-matched cutouts: preserve source colors, discrete pixels and full silhouettes."""
import hashlib
import json
from pathlib import Path
from PIL import Image
from build_expedition_layers import normals

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'archive/sources/backgrounds/authoring/source/expedition/roadside'
TARGET=ROOT/'.local/artifacts/expedition/legacy/frames/roadside'
LAYERS=ROOT/'.local/artifacts/expedition/legacy/frames/layers'
NAMES=['reed_clump','moss_boulders','road_shrine','rope_fence','supply_stack','flower_bank']

def main():
    TARGET.mkdir(parents=True,exist_ok=True)
    atlas=Image.new('RGBA',(384,256))
    entries={}
    for index,name in enumerate(NAMES):
        source=SOURCE/(name+'.png')
        image=Image.open(source).convert('RGBA')
        image.putalpha(image.getchannel('A').point(lambda a:255 if a>=220 else 0))
        image=image.crop(image.getbbox());image.thumbnail((120,108),Image.Resampling.NEAREST)
        x,y=(index%3)*128,(index//3)*128
        atlas.alpha_composite(image,(x+64-image.width//2,y+116-image.height))
        entries[name]={'source':source.relative_to(ROOT).as_posix(),'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),
                       'region':[x,y,128,128],'foot':[64,116]}
    atlas.save(TARGET/'roadside.png',optimize=True)
    normals(atlas,.45).save(TARGET/'roadside_normal.png',optimize=True)
    landmarks=Image.open(ROOT/'assets/icons/expedition/landmarks/expedition_landmarks.png').convert('RGBA')
    normals(landmarks,.45).save(ROOT/'assets/expedition/map/frames/layers/landmarks_normal.png',optimize=True)
    normals(Image.open(ROOT/'.local/artifacts/expedition/legacy/frames/scenery.png').convert('RGBA'),.45).save(LAYERS/'scenery_normal.png',optimize=True)
    # Retain the newer cloud/river drawings at a finer native grid with their
    # original colors, rather than forcing the coarse valley palette onto them.
    for name,size in [('cloud_banks',(720,96)),('creek',(768,224))]:
        path=SOURCE/'creek_detail.png' if name=='creek' else ROOT/'archive/sources/backgrounds/authoring/source/expedition/layers'/(name+'.png')
        original=Image.open(path).convert('RGBA')
        original.putalpha(original.getchannel('A').point(lambda a:255 if a>=220 else 0))
        canvas=Image.new('RGBA',size)
        if name=='cloud_banks':
            from build_expedition_landmarks import isolated_sprite
            for row in range(3):
                image=original.crop((0,round(row*original.height/3),original.width,round((row+1)*original.height/3)))
                image=isolated_sprite(image);image.thumbnail((224,76),Image.Resampling.NEAREST)
                canvas.alpha_composite(image,(row*240+(240-image.width)//2,(96-image.height)//2))
        else:
            image=original.crop(original.getbbox());image.thumbnail((size[0],size[1]),Image.Resampling.NEAREST)
            canvas.alpha_composite(image,((size[0]-image.width)//2,(size[1]-image.height)//2))
        canvas.save(LAYERS/(name+'.png'),optimize=True)
        normals(canvas,.45).save(LAYERS/(name+'_normal.png'),optimize=True)
        if name=='creek':
            mask=Image.new('L',size)
            for y in range(size[1]):
                for x in range(size[0]):
                    r,g,b,a=canvas.getpixel((x,y))
                    if a and b>r+8 and g>r+4:mask.putpixel((x,y),255)
            mask.save(LAYERS/'creek_water_mask.png',optimize=True)
    layer_meta=ROOT/'.local/artifacts/expedition/legacy/layers.json'
    metadata=json.loads(layer_meta.read_text())
    metadata['active_composition']='ten world-anchored expedition art regions with continuous textured strata and matched foregrounds'
    metadata['palette']='source colors preserved; expedition-only muted biome shader grading'
    metadata['biomes']='assets/expedition/map/biomes.json'
    for name in ['distant_ridges','valley_terrain','near_canopy','ground_aprons']:
        metadata['layers'][name]['active']=False
    metadata['layers']['cloud_banks']['native_size']=[720,96]
    metadata['layers']['creek']['native_size']=[768,224]
    metadata['layers']['creek']['source']='archive/sources/backgrounds/authoring/source/expedition/roadside/creek_detail.png'
    metadata['layers']['creek']['sha256']=hashlib.sha256((SOURCE/'creek_detail.png').read_bytes()).hexdigest()
    metadata['active_camp_animations']=['mid/maple_tree','mid/boulder','mid/stone_pagoda']
    layer_meta.write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+'\n')
    (ROOT/'.local/artifacts/expedition/legacy/roadside.json').write_text(json.dumps({
       'palette':'authored camp colors preserved','native_cell':[128,128],
       'atlas':'.local/artifacts/expedition/legacy/frames/roadside/roadside.png','entries':entries,
       'camp_animations':'original frame order and duration, sampled on expedition clock'},ensure_ascii=False,indent=2)+'\n')
    print('Compiled6 camp-style props, finer cloud/creek cutouts and192-pixel landmark normals')

if __name__=='__main__':main()
