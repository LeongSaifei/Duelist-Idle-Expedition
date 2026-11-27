"""Compile independent image_gen layers, masks and material normals on one pixel grid."""
import hashlib
import json
import math
import sys
from pathlib import Path
from PIL import Image, ImageFilter

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/icons'))
from build_expedition_landmarks import isolated_sprite
SOURCE=ROOT/'archive/sources/backgrounds/authoring/source/expedition/layers'
TARGET=ROOT/'assets/backgrounds/frames/expedition/layers'
METADATA=ROOT/'assets/backgrounds/metadata/expedition/layers.json'
SIZES={'distant_ridges':(640,360),'valley_terrain':(640,360),'near_canopy':(640,360),
       'cloud_banks':(480,64),'creek':(512,192),'ground_aprons':(384,64),'falling_leaves':(64,32)}

def normals(image, strength=.55):
    grey=image.convert('L').filter(ImageFilter.GaussianBlur(1.2))
    out=Image.new('RGB',image.size,(128,128,255))
    for y in range(image.height):
        for x in range(image.width):
            dx=(grey.getpixel((min(image.width-1,x+1),y))-grey.getpixel((max(0,x-1),y)))/255*strength
            dy=(grey.getpixel((x,min(image.height-1,y+1)))-grey.getpixel((x,max(0,y-1))))/255*strength
            z=1/math.sqrt(1+dx*dx+dy*dy)
            out.putpixel((x,y),(round((.5-dx*z*.5)*255),round((.5-dy*z*.5)*255),round((.5+z*.5)*255)))
    return out

def main():
    if '--historical-layers' not in sys.argv:
        from build_expedition_roadside import main as build_camp_assets
        build_camp_assets()
        from build_expedition_biomes import main as build_biome_assets
        build_biome_assets()
        return
    TARGET.mkdir(parents=True,exist_ok=True)
    reference=Image.open(ROOT/'assets/backgrounds/frames/expedition/mountain_valley.png').convert('RGB')
    palette=reference.quantize(colors=56,method=Image.Quantize.MEDIANCUT)
    entries={}
    for name,size in SIZES.items():
        path=SOURCE/(name+'.png')
        original=Image.open(path).convert('RGBA')
        cutoff=250 if name in ['distant_ridges','valley_terrain'] else 220
        alpha=original.getchannel('A').point(lambda a:255 if a>=cutoff else 0)
        if name in ['distant_ridges','valley_terrain']:
            # Both authored planes extend to the bottom. Keep their top contour
            # while closing stray interior alpha pinholes from generation.
            for x in range(original.width):
                first=next((y for y in range(original.height) if alpha.getpixel((x,y))),None)
                if first is not None:
                    for y in range(first,original.height):alpha.putpixel((x,y),255)
        original.putalpha(alpha)
        if name=='cloud_banks':
            image=Image.new('RGBA',size)
            for row in range(3):
                crop=original.crop((0,round(row*original.height/3),original.width,round((row+1)*original.height/3)))
                crop=isolated_sprite(crop)
                crop.thumbnail((150,54),Image.Resampling.NEAREST)
                image.alpha_composite(crop,(row*160+(160-crop.width)//2,(64-crop.height)//2))
        elif name in ['ground_aprons','falling_leaves']:
            columns,rows=(3,1) if name=='ground_aprons' else (4,2)
            cell=(size[0]//columns,size[1]//rows)
            image=Image.new('RGBA',size)
            for index in range(columns*rows):
                column,row=index%columns,index//columns
                crop=original.crop((round(column*original.width/columns),round(row*original.height/rows),round((column+1)*original.width/columns),round((row+1)*original.height/rows)))
                if crop.getbbox():crop=crop.crop(crop.getbbox())
                crop.thumbnail((cell[0]-4,cell[1]-4),Image.Resampling.NEAREST)
                image.alpha_composite(crop,(column*cell[0]+(cell[0]-crop.width)//2,row*cell[1]+(cell[1]-crop.height)//2))
        else:
            if name=='creek' and original.getbbox():original=original.crop(original.getbbox())
            image=original.resize(size,Image.Resampling.NEAREST)
        alpha=image.getchannel('A')
        image=image.convert('RGB').quantize(palette=palette,dither=Image.Dither.NONE).convert('RGBA')
        image.putalpha(alpha)
        image.save(TARGET/(name+'.png'),optimize=True)
        if name=='cloud_banks':
            shadow=Image.new('RGBA',size,(255,255,255,0))
            shadow.putalpha(alpha.filter(ImageFilter.GaussianBlur(7)))
            shadow.save(TARGET/'cloud_shadow.png',optimize=True)
        normals(image).save(TARGET/(name+'_normal.png'),optimize=True)
        if name=='creek':
            mask=Image.new('L',size)
            for y in range(size[1]):
                for x in range(size[0]):
                    r,g,b,a=image.getpixel((x,y))
                    if a and b>r+8 and g>r+4:mask.putpixel((x,y),255)
            mask.save(TARGET/'creek_water_mask.png',optimize=True)
        entries[name]={'source':path.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
                       'texture':(TARGET/(name+'.png')).relative_to(ROOT).as_posix(),
                       'normal':(TARGET/(name+'_normal.png')).relative_to(ROOT).as_posix(),'native_size':list(size)}
    # Existing props and buildings keep their exact source art, frame order and foot anchors.
    for name,path in [('scenery',ROOT/'assets/backgrounds/frames/expedition/scenery.png'),
                      ('landmarks',ROOT/'assets/ui/icons/frames/expedition/expedition_landmarks.png')]:
        normals(Image.open(path).convert('RGBA'),.85).save(TARGET/(name+'_normal.png'),optimize=True)
    METADATA.write_text(json.dumps({'reference':'archive/sources/backgrounds/authoring/source/expedition/sunlit_valley.png',
       'sampling':'nearest','alpha':'binary','sun_direction':[-.55,-.36,1.0],
       'terrain_foot':[64,37],'leaf_cell':[16,16],'leaf_frames':8,'layers':entries},ensure_ascii=False,indent=2)+'\n')
    print('Compiled7 independent pixel layers, normal maps and creek mask; original assets preserved')

if __name__=='__main__':main()
