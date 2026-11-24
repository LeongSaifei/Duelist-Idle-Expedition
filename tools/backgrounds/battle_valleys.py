"""Pixel landscapes for upland worksites, lake margins and a glacial basin."""
import math
import random

from PIL import ImageColor, ImageDraw

from battle_horizons import W, H, atmosphere, mineral_grain
from build_marsh_ferry import mix


def hills(draw, seed, base, height, color):
    phase = seed % 31
    ridge = [(x, round(base + height*(.59*math.sin(x/72+phase)+.31*math.cos(x/32-phase)+.1*math.sin(x/11))))
             for x in range(-2, W+3, 2)]
    draw.polygon(ridge+[(W,H),(0,H)],fill=color)
    return ridge


def lotus_oxlakes(seed):
    im=atmosphere("#c4d0c3","#e2ddc7",seed)
    d=ImageDraw.Draw(im);rng=random.Random(seed)
    hills(d,seed,140,17,"#b8bfab")
    hills(d,seed+7,150,10,"#a8b29c")
    d.rectangle((0,159,W,H),fill="#a3b9ac")
    for i in range(380):
        x,y=rng.randrange(W),rng.randrange(160,H)
        d.line((x,y,x+rng.randrange(3,22),y),fill="#b9c6b6")
    for y in (175,199,237,301,366):
        scale=(y-125)/140
        for i in range(3):
            x=rng.randrange(-20,W);rx=int(rng.randrange(30,89)*scale)
            d.ellipse((x-rx,y-int(4*scale),x+rx,y+int(4*scale)),fill="#7e9583")
            for j in range(max(4,rx//2)):
                xx=x+rng.randint(-rx,rx); yy=y+rng.randint(1,4)
                h=max(2,int(rng.randrange(3,12)*scale))
                d.line((xx,yy,xx+1,yy-h),fill="#84947c")
                d.ellipse((xx-3*scale,yy-h-2*scale,xx+4*scale,yy-h),fill="#a2ac89")
    return mineral_grain(im,seed)


def chalk_benches(seed):
    im=atmosphere("#bec8c6","#e1dbca",seed);d=ImageDraw.Draw(im);rng=random.Random(seed)
    hills(d,seed,132,14,"#b8bbac")
    for k,(y,top,wall) in enumerate([(161,"#c8c6af","#a8ab9b"),(220,"#ccc6ab","#979d91"),(306,"#c4bba1","#8a9288")]):
        edge=[]
        for x in range(-8,W+12,6):
            depth=math.sin(x*.012+k*1.8)+.43*math.sin(x*.031-k)
            edge.append((x,y+round(depth*4)*5))
        d.polygon(edge+[(W,H),(0,H)],fill=wall)
        for x,z in edge:
            line=rng.randrange(4,19+k*5)
            d.line([(x,z+3),(x-2,z+line),(x-4,z+line+3)],fill=mix(ImageColor.getrgb(wall),(105,105,93),.23))
        d.line(edge,fill=top,width=3+k)
        apron=[(x,z+18+k*9+int(3*math.sin(x*.05))) for x,z in edge]
        d.polygon(apron+[(W,H),(0,H)],fill=top)
        for _ in range(60):
            x=rng.randrange(W); yy=apron[x//6][1]+rng.randint(1,24)
            d.line((x,yy,x+5+k,yy-1),fill=wall)
    return mineral_grain(im,seed)


def mulberry_vale(seed):
    im=atmosphere("#c4cdbc","#e4ddc5",seed);d=ImageDraw.Draw(im);rng=random.Random(seed)
    for k,(y,tone) in enumerate([(114,"#bcc5ac"),(146,"#abb69b"),(197,"#98a78b"),(274,"#859778"),(352,"#74896f")]):
        ridge=hills(d,seed+k,y,18+4*k,tone)
        for x,z in ridge[::4]:
            r=rng.randrange(2,5+k)
            d.ellipse((x-r,z-r,x+r,z+3),fill=tone)
        if k<2:continue
        for x in range(-6,W,32+k*2):
            if math.sin(x/53+k)<.13:continue
            yy=ridge[min(len(ridge)-1,(x+8)//2)][1]+18
            d.line((x,yy-4,x+28,yy),fill="#807e69")
            for dx in (1,10,19):
                d.polygon([(x+dx,yy-3),(x+dx+7,yy-2),(x+dx+6,yy+5),(x+dx-1,yy+3)],fill="#c9c6ab")
    for side in (0,W):
        for j in range(4):
            x=abs(side-rng.randrange(6,95));y=rng.randrange(290,H+12);r=rng.randint(12,24)
            d.line([(x,y),(x+2,y-10),(x-3,y-21)],fill="#77846c",width=3)
            for limb in (-1,1):
                d.line([(x+2,y-10),(x+limb*11,y-21)],fill="#77846c",width=2)
            for i in range(28):
                dx,dy=rng.randrange(-r,r),rng.randrange(-r//2,r//2)
                if dx*dx+3*dy*dy>r*r:continue
                d.ellipse((x+dx-5,y-22+dy-3,x+dx+5,y-22+dy+3),
                          fill=rng.choice(["#8d9c7d","#879678","#99a388"]))
    return mineral_grain(im,seed)


def tea_hills(seed):
    im=atmosphere("#c1cebd","#dadcc5",seed);d=ImageDraw.Draw(im)
    for k,(y,tone,row) in enumerate([(116,"#b4bea5","#a7b39d"),(145,"#a8b89c","#99ac91"),
            (189,"#99aa89","#889c7e"),(249,"#90a17d","#738d70"),(342,"#879671","#698269")]):
        crest=hills(d,seed+k,y,23+k*8,tone)
        for n in range(1,12):
            ridge=[(x,z+n*(3+k)+(n*n)//3+int(n*math.sin(x/81+k)*1.7)) for x,z in crest]
            d.line(ridge,fill=row,width=1+k//2)
            if k>1:d.line([(x,z-2) for x,z in ridge],fill=mix(ImageColor.getrgb(tone),(207,198,154),.36))
        if k>=2:
            # Access paths interrupt the contour hedges and follow the slope downhill.
            for start in (48+19*k,W-69-k*13):
                x=start; yy=crest[min(len(crest)-1,x//2)][1]+4
                path=[(x+round(11*math.sin(i*.23+k))+i//4,yy+i) for i in range(69)]
                d.line(path,fill=mix(ImageColor.getrgb(tone),(184,167,126),.46),width=k)
            for j in range(65):
                x=(j*157+23*k)%W
                yy=crest[x//2][1]+7+(j*13)%44
                d.line((x,yy,x+2,yy-1),fill=row)
    return mineral_grain(im,seed)


def icefall_basin(seed):
    im=atmosphere("#9fbac4","#dce2dc",seed);d=ImageDraw.Draw(im);rng=random.Random(seed)
    for k,(y,lit,shadow) in enumerate([(142,"#c6cfc9","#a0b3b8"),(202,"#becdce","#859da9"),(297,"#b2c4c5","#738e9e")]):
        x=-86
        while x<W:
            span=rng.randint(82,147);tip=x+int(span*rng.uniform(.31,.7))
            peak=y-rng.randrange(32,63)-int(30*abs(tip/W-.5))
            shoulder=(tip-14,peak+rng.randrange(9,18))
            ledge=(tip+int((x+span-tip)*.36),peak+int((y-peak)*.46))
            d.polygon([(x,y),(tip-27,peak+35),shoulder,(tip-5,peak+2),(tip,peak),
                       (tip+6,peak+12),ledge,(x+span,y)],fill=lit)
            spur=[(tip,peak),(tip+6,peak+12),ledge,(x+span,y),(tip+14,y-7),
                  (tip+18,peak+37),(tip+8,peak+24),(tip+10,peak+17)]
            d.polygon(spur,fill=shadow)
            for i in range(3,8):
                t=i/9; xx=tip+(x+span-tip)*t; yy=peak+(y-peak)*t
                d.line([(xx,yy+2),(xx-4,yy+5),(xx-3,yy+8),(xx-8,yy+12)],
                       fill=mix(ImageColor.getrgb(shadow),ImageColor.getrgb(lit),.64),width=1+k//2)
            d.line([shoulder,(tip-5,peak+2),(tip,peak)],fill="#dce2da",width=2)
            x+=span-8
        d.rectangle((0,y,W,H),fill=lit)
        for j in range(80):
            x=rng.randrange(W);yy=y+rng.randint(2,28)
            d.line([(x-6,yy-2),(x,yy),(x+9,yy-1)],fill=shadow)
    # Stepped seracs tower at the sides and open onto a pale moraine in the centre.
    for side in (-1,1):
        for j in range(12):
            x=j*12 if side<0 else W-j*12
            y=188+j*9+rng.randrange(-11,10);r=rng.randrange(8,19)
            d.polygon([(x-r,y),(x,y-7),(x+r,y-4),(x+r-4,y+26),(x-5,y+35)],fill="#9db5bd")
            d.line([(x-r,y),(x,y-7),(x+r,y-4)],fill="#d1dcda",width=2)
            d.line((x+2,y-4,x-3,y+23),fill="#b9ccce")
    return mineral_grain(im,seed)


def firing_hills(seed):
    im=atmosphere("#c5c3b8","#e4d6be",seed);d=ImageDraw.Draw(im);rng=random.Random(seed)
    for k,(y,tone,lee) in enumerate([(123,"#c5bda7","#b5af9b"),(170,"#b6a991","#a69780"),
                                      (230,"#ac997e","#94816f"),(323,"#a18b71","#877561")]):
        ridge=hills(d,seed+k,y,14+k*6,tone)
        for x,z in ridge[::6]:
            if math.sin(x/31+k)>.28:d.line([(x,z+4),(x+4,z+10),(x+6,z+23)],fill=lee)
        for j in range(2+k):
            x=rng.randint(8,W-8); z=ridge[x//2][1]+3; h=7+k*3
            d.rectangle((x-2,z-h,x+1,z),fill=lee)
            d.ellipse((x-10,z-4,x+3,z+4),fill=lee)
            for n in range(15):
                xx=x+n*(1+k*.23)+1.7*math.sin(n*.39);yy=z-h-n*1.57
                r=1+n*.31
                haze=mix(im.getpixel((int(xx)%W,int(yy))), (201,194,175),.46*(1-n/20))
                d.ellipse((xx-r*1.6,yy-r*.8,xx+r*1.4,yy+r*.8),fill=haze)
        for j in range(95):
            x=rng.randrange(W); z=ridge[x//2][1]+rng.randrange(4,32+k*7)
            d.line((x,z,x+rng.randint(2,9),z-rng.randint(0,2)),fill=mix(ImageColor.getrgb(tone),ImageColor.getrgb(lee),.45))
    return mineral_grain(im,seed)
