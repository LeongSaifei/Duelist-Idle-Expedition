"""Export cohesive shrine/player/enemy silhouettes into the existing board atlas package."""
from PIL import Image


def build(source_dir, save, atlas):
    names=[]
    for name, size in [('shrine_precinct',(192,256)),('jinmaku_camp',(256,192)),('yagura_gate',(192,256))]:
        source=Image.open(source_dir/(name+'.png')).convert('RGBA')
        crop=source.crop(source.getchannel('A').getbbox())
        crop.thumbnail((size[0]-8,size[1]-8),Image.Resampling.LANCZOS)
        image=Image.new('RGBA',size)
        image.alpha_composite(crop,((size[0]-crop.width)//2,size[1]-8-crop.height))
        asset='perimeter/'+name
        save(asset,image,kind='environment',anchor=[size[0]//2,size[1]-8],placement='outside_logical_board')
        names.append(asset)
    atlas('shrine_precinct',names,3)
