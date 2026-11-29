"""Compile eight additional arena scenery sets using the existing battle asset contract."""
from pathlib import Path
from PIL import Image, ImageOps
from build_map_themes import check_published
import argparse
import hashlib
import json

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'archive/sources/backgrounds/authoring/source/map_themes/expansion'
OUT=ROOT/'assets/battle/map_themes/frames/expansion'
MANIFEST=ROOT/'assets/battle/map_themes/expansion.json'

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true');args=parser.parse_args()
    if args.check:
        check_published(MANIFEST)
        if not (SOURCE / 'prompts.json').is_file():
            return
    published = json.loads(MANIFEST.read_text())['assets']
    entries=json.loads((SOURCE/'prompts.json').read_text())['entries']
    assets={};OUT.mkdir(parents=True,exist_ok=True)
    for entry in entries:
        source=SOURCE/(entry['id']+'.png');target=OUT/source.name
        background=entry['kind']=='background'
        key = 'environment/' + entry['id']
        if background and key in published:
            assets[key] = published[key]
            continue
        size=(1536,1024) if background else (256,320)
        if not args.check:
            image=Image.open(source).convert('RGBA')
            if background:
                image=ImageOps.fit(image,size,Image.Resampling.LANCZOS)
                assert image.getchannel('A').getextrema()[0]>=250,'Background must be opaque'
            else:
                assert image.getchannel('A').getextrema()[0]==0,'Prop requires real transparency'
                image=image.crop(image.getchannel('A').getbbox())
                image.thumbnail((240,304),Image.Resampling.LANCZOS)
                canvas=Image.new('RGBA',size)
                canvas.alpha_composite(image,((256-image.width)//2,312-image.height));image=canvas
            image.save(target,optimize=True)
        assert Image.open(target).size==size
        assets[('environment/' if background else 'perimeter/')+entry['id']]={
            'atlas':target.relative_to(ROOT).as_posix(),'file':target.relative_to(ROOT).as_posix(),
            'size':list(size),'region':[0,0,*size],'anchor':[0,0] if background else [128,312],
            'kind':entry['kind'],'role':entry.get('role','background'),
            'source':source.relative_to(ROOT).as_posix(),
            'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),
            'sha256':hashlib.sha256(target.read_bytes()).hexdigest()}
    result={'version':1,'generator':'built-in image_gen',
            'prompt_file':'archive/sources/backgrounds/authoring/source/map_themes/expansion/prompts.json',
            'assets':assets}
    if args.check:assert json.loads(MANIFEST.read_text())==result,'Arena expansion manifest differs'
    else:MANIFEST.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print(f'BATTLE SCENE ASSETS {"CHECKED" if args.check else "COMPILED"}:8 backdrops,16 transparent props')

if __name__=='__main__':main()
