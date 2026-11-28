"""Compile reviewed seasonal backdrops and alpha props; keeps source artwork intact."""
from pathlib import Path
from PIL import Image, ImageOps
import json,hashlib,argparse
ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'assets/backgrounds'
SOURCE=ROOT/'archive/sources/backgrounds/authoring/source/map_themes'
OUT=BASE/'frames/map_themes'
MANIFEST=BASE/'metadata/map_themes/manifest.json'
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
    plan=json.loads((SOURCE/'prompts.json').read_text());assets={}
    for e in plan['entries']:
        if e['kind']=='material':
            src=SOURCE/(e['id']+'.png')
            material='slate' if e['id']=='temple_slate' else 'moss'
            target=BASE/'atlases/map_themes'/(material+'.png');target.parent.mkdir(parents=True,exist_ok=True)
            if not args.check:
                original=Image.open(src).convert('RGBA');width,height=original.size
                atlas=Image.new('RGBA',(256,64))
                for i in range(4):
                    x=(i%2)*width//2;y=(i//2)*height//2
                    tile=original.crop((x,y,x+width//2,y+height//2)).resize((64,64),Image.Resampling.LANCZOS)
                    atlas.alpha_composite(tile,(i*64,0))
                atlas.save(target)
            assert Image.open(target).size==(256,64)
            for i in range(4):
                assets[f'ground/{material}_{i:02d}']={'atlas':str(target.relative_to(ROOT)),'file':str(target.relative_to(ROOT)),'size':[64,64],'region':[i*64,0,64,64],'anchor':[0,0],'kind':'ground','source':'res://'+str(src.relative_to(ROOT)),'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'sha256':hashlib.sha256(target.read_bytes()).hexdigest()}
            continue
        src=SOURCE/(e['id']+'.png');target=OUT/(e['id']+'.png')
        size=(1536,1024) if e['kind']=='background' else (256,320)
        if not args.check:
            im=Image.open(src).convert('RGBA')
            if e['kind']=='background':im=ImageOps.fit(im,size,Image.Resampling.LANCZOS)
            else:
                assert im.getchannel('A').getextrema()[0]==0, f'Missing real transparency: {src}'
                bbox=im.getchannel('A').getbbox();im=im.crop(bbox)
                im.thumbnail((size[0]-16,size[1]-16),Image.Resampling.LANCZOS)
                tile=Image.new('RGBA',size);tile.alpha_composite(im,((size[0]-im.width)//2,size[1]-8-im.height));im=tile
            im.save(target)
        assert Image.open(target).size==size
        assets[('environment/' if e['kind']=='background' else 'perimeter/')+e['id']]={'atlas':str(target.relative_to(ROOT)),'file':str(target.relative_to(ROOT)),'size':list(size),'region':[0,0,*size],'anchor':[size[0]//2,size[1]-8] if e['kind']=='prop' else [0,0],'kind':e['kind'],'source':'res://'+str(src.relative_to(ROOT)),'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'sha256':hashlib.sha256(target.read_bytes()).hexdigest()}
    result={'version':1,'generator':'built-in image_gen','prompt_file':'res://archive/sources/backgrounds/authoring/source/map_themes/prompts.json','assets':assets}
    if args.check:assert json.loads(MANIFEST.read_text())==result,'Seasonal asset manifest differs'
    else:MANIFEST.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print(f'MAP THEME ASSETS {"CHECKED" if args.check else "COMPILED"}: {len(assets)}')
if __name__=='__main__':main()
