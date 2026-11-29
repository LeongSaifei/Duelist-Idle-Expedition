"""Compile generated, transparent Ishi-bashi cutouts; no artistic repainting."""
from pathlib import Path
import json
import hashlib
from PIL import Image

def build(source, save, atlas):
    names=[]
    for direction,extent in [('horizontal',(192,128)),('vertical',(128,192))]:
        original=Image.open(source/f'ishi_{direction}.png').convert('RGBA')
        image=original.crop(original.getchannel('A').getbbox())
        fit=min((extent[0]-16)/image.width,(extent[1]-16)/image.height)
        image=image.resize((max(1,round(image.width*fit)),max(1,round(image.height*fit))),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',extent)
        canvas.alpha_composite(image,((extent[0]-image.width)//2,(extent[1]-image.height)//2))
        name=f'bridges/ishi_{direction}';names.append(name)
        save(name,canvas,kind='structure',anchor=[extent[0]//2,extent[1]//2],passable=True,logical_footprint=[1,1],shadow_included=True)
    atlas('ishi_bridges',names,2)

if __name__=='__main__':
    import build_shrine_board as base
    build(base.SOURCE,base.save,base.atlas)
    path=base.META/'manifest.json';manifest=json.loads(path.read_text())
    manifest['assets'].update(base.records);path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    path=base.META/'source_hashes.json';hashes=json.loads(path.read_text())
    for direction in ['horizontal','vertical']:
        file=base.SOURCE/f'ishi_{direction}.png';hashes[base.rel(file)]=hashlib.sha256(file.read_bytes()).hexdigest()
    path.write_text(json.dumps(hashes,indent=2)+'\n')
    print('ISHI BRIDGES COMPILED: 2 transparent sprites + atlas + manifest')
