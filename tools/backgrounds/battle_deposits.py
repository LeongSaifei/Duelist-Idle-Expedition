"""Tileable battle surfaces and exposed cut banks, at the field atlas' native scale."""
import math
import random

import numpy as np
from PIL import Image, ImageDraw

from build_marsh_ferry import mix

# Dark undercut, matrix and upper lip of the same deposit.
DEPOSITS = {
    "silt": ("#626e60","#85927a","#a7ae8e"),
    "shell_bed": ("#7a796c","#a7a38f","#d1c8ab"),
    "cane_mat": ("#716654","#978568","#b9aa85"),
    "tea_loam": ("#675e4d","#897e60","#a3a47c"),
    "blue_ice": ("#677e90","#93b0bc","#c7d6d6"),
    "chamotte": ("#715a4e","#a1826b","#c3a389"),
}


def deposit_floor(image, style, seed):
    rng=random.Random(seed)
    y,x=np.mgrid[:256,:256]
    u,v=x*math.tau/256,y*math.tau/256
    if style=="cane_mat":
        # Over-under joins and offset lashings on the hurdles used for draining pulp.
        bands=(y//4+x//16)%2
        relief=3*bands-6*(y%4==0)+2*(y%4==1)-5*(x%64<2)+2*(x%64==2)
    elif style=="blue_ice":
        cleavage=3*u-2*v+.58*np.sin(3*v)+.32*np.sin(2*u-v)
        stress=np.abs(np.sin(cleavage))
        relief=8*np.cos(u+v)**3+10*(stress<.095)-5*((stress>=.095)&(stress<.18))
    elif style=="tea_loam":
        contour=(y+12*np.sin(u)+x*.5)%64
        relief=6*np.exp(-((contour-12)/6)**2)-7*np.exp(-((contour-20)/4)**2)+3*np.cos(3*u+v)
    elif style=="shell_bed":
        layer=np.cos(2*u+5*v+.53*np.sin(u-v))
        relief=4*np.floor(layer*1.7)+5*(layer>.95)
    elif style=="silt":
        curl=np.sin(5*v+2*u+1.3*np.cos(2*u+v))
        relief=4*curl+3*np.cos(3*u-2*v)-3*(curl<-.91)
    else:
        # Crushed fired clay with broad dark patches of spent fuel.
        bed=np.sin(2*v+3*u+.7*np.sin(v))+.65*np.sin(4*v-u)
        relief=3*bed-7*np.clip(bed-.25,0,1)
    im=Image.fromarray(np.clip(np.asarray(image).astype(float)+relief[:,:,None],0,255).astype('uint8'))
    d=ImageDraw.Draw(im)
    for _ in range(84):
        px,py=rng.randint(8,247),rng.randint(8,247)
        c=im.getpixel((px,py)); dark=mix(c,(75,77,67),.26);lit=mix(c,(212,204,170),.36)
        if style=="shell_bed":
            r=rng.randint(3,7)
            pts=[(px+math.cos(j*.47)*r*j/20,py+math.sin(j*.47)*r*j/28) for j in range(21)]
            d.line(pts,fill=lit);d.line([(a,b+1) for a,b in pts[11:]],fill=dark)
        elif style=="chamotte":
            r=rng.randrange(2,6);d.polygon([(px-r,py+1),(px,py-2),(px+r,py-1),(px+1,py+3)],fill=dark)
            d.line((px-r,py,px,py-2),fill=lit)
        elif style=="tea_loam":
            d.polygon([(px-3,py+1),(px-1,py-2),(px+4,py-3),(px+1,py)],fill=mix(c,(100,115,70),.66))
        elif style=="blue_ice":
            d.line([(px-5,py+4),(px,py),(px+1,py-3)],fill=mix(c,(201,218,216),.42))
        elif style=="silt":
            d.arc((px-5,py-2,px+6,py+3),18,146,fill=dark)
        elif px%3==0:
            d.line((px,py,px+3,py-3),fill=lit)
    return im


def deposit_bank(style,seed):
    rng=random.Random(seed)
    im=Image.new("RGBA",(256,32));d=ImageDraw.Draw(im)
    dark,mid,light=DEPOSITS[style]
    edge=[(x,14+round(1.6*math.sin(math.tau*x/64))) for x in range(256)]
    d.line(edge,fill=dark,width=5)
    d.line([(x,y+3) for x,y in edge],fill=mid,width=4)
    for x,y in edge[::7]:
        r=rng.randint(3,7)
        if style=="silt":
            d.pieslice((x-r,y-r,x+r,y+1),25,325,fill="#849775");d.line((x-r+2,y-2,x,y-3),fill="#aeb498")
        elif style=="shell_bed":
            d.polygon([(x-3,y+3),(x,y-2),(x+r,y-3),(x+r+2,y+1)],fill=light)
            d.arc((x-1,y-3,x+5,y+1),175,355,fill=mid)
        elif style=="cane_mat":
            d.line((x-3,y+4,x+3,y-2),fill=light,width=3);d.line((x,y+1,x+3,y+4),fill=dark)
        elif style=="tea_loam":
            d.line([(x,y+4),(x-2,y),(x+1,y-r)],fill=light)
            d.polygon([(x+1,y+2),(x+2,y-2),(x+7,y-4),(x+4,y)],fill="#85936f")
        elif style=="blue_ice":
            d.polygon([(x-3,y+3),(x+1,y-r),(x+r,y-1),(x+r+2,y+3)],fill=mid)
            d.line([(x-3,y+2),(x+1,y-r),(x+r,y-1)],fill=light)
        else:
            d.polygon([(x-3,y+1),(x+1,y-r//2),(x+r,y),(x+2,y+4)],fill=mid)
            d.line((x-3,y,x+1,y-r//2),fill=light)
    return im


def deposit_section(image,style,seed):
    rng=random.Random(seed);d=ImageDraw.Draw(image);dark,mid,light=DEPOSITS[style]
    w,h=image.size
    if style in ("silt","shell_bed","tea_loam"):
        for y in range(3,h,7 if style=="shell_bed" else 11):
            points=[(x,y+round(3*math.sin(x*math.tau/128+y*.14))+round(math.sin(x*math.tau/32))) for x in range(w)]
            d.line(points,fill=mid if y%3 else light,width=2)
        if style=="tea_loam":
            for x in range(2,w,5):
                d.line([(x,2),(x+2,8),(x-1,rng.randrange(13,28))],fill=light)
    elif style=="blue_ice":
        for x in range(-10,w,12):
            yy=rng.randrange(-4,17);depth=rng.randrange(26,74)
            d.polygon([(x-3,yy),(x+9,yy-5),(x+7,yy+depth),(x,yy+depth+7)],fill=mid)
            d.line([(x-3,yy),(x+9,yy-5),(x+7,yy+depth*.65)],fill=light)
    elif style=="cane_mat":
        for x in range(0,w,7):
            d.line([(x,1),(x+1,8),(x-1,rng.randrange(9,17))],fill=rng.choice((mid,light)),width=2)
        for y in (17,21,37,69):d.line((0,y,w,y+1),fill=dark,width=2)
    else:
        for _ in range(360):
            x,y=rng.randrange(w),rng.randrange(h);r=rng.randrange(2,7)
            d.polygon([(x-r,y),(x,y-r//2),(x+r,y),(x+1,y+r//2)],fill=rng.choice((mid,dark)))
            if r>4:d.line((x-r,y-1,x,y-r//2),fill=light)
    return image


def deposit_margin(work, style, rng, variant):
    """Small, low-contrast debris near the outer rim at the same scale as the landmark."""
    dark,mid,light=DEPOSITS[style]
    for i in range(4+variant*2):
        x,y=rng.uniform(-17,16),rng.uniform(-6,6)
        r=rng.uniform(2.5,5.5)
        if style=="silt":
            # Spent lotus pods lean out of the mud; a small broken rim shows the seed holes.
            h=rng.uniform(4,12)
            work.line([(x,y,0),(x+1,y,h)],mid)
            cup=[(x+1+r*math.cos(j*math.tau/8),y+r*.75*math.sin(j*math.tau/8),h) for j in range(8)]
            work.face(cup,light)
            for dx in (-1,1):work.line([(x+1+dx,y,h),(x+1+dx,y+1,h)],dark)
        elif style=="shell_bed":
            ribs=[(x+r*math.cos(j*math.pi/10),y-r*.65*math.sin(j*math.pi/10),2) for j in range(11)]
            foot=(x,y+r*.6,0)
            work.face([foot]+ribs,light)
            for pt in ribs[::3]:work.line([foot,pt],mid)
        elif style=="cane_mat":
            # Cut canes, still tied together after stripping the bark.
            for j in range(3):
                work.line([(x-r,y+j,1),(x+r+3,y+j+1,1)],light,2)
            work.line([(x,y,2),(x-1,y+3,2)],dark,2)
        elif style=="tea_loam":
            work.line([(x-r,y,0),(x+r,y+1,2)],dark)
            for j in range(4):
                dx=x-r+j*r*.5;sgn=(-1)**j
                work.face([(dx,y,1),(dx+1,y+sgn*3,2),(dx+4,y+sgn*4,3),(dx+3,y,2)],"#82936d")
        else:
            h=r*1.75 if style=="blue_ice" else r*.45
            pts=[(x-r,y,0),(x-r*.3,y-2,h),(x+r,y-1,h*.42),(x+r*.5,y+3,0)]
            work.face(pts,mid);work.line(pts[:3],light)
            work.face([pts[1],pts[2],pts[3]],dark)
    return work.sprite()
