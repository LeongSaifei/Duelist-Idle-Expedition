"""Native-resolution atmospheric plates for dunes, a tidal shelf and a caldera."""
import math
import random

import numpy as np
from PIL import Image, ImageColor, ImageDraw

from build_marsh_ferry import mix

W, H = 576, 384


def atmosphere(zenith, haze, seed):
    top, low = map(ImageColor.getrgb, (zenith, haze))
    image = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(image)
    for y in range(H):
        draw.line((0, y, W, y), fill=mix(top, low, min(1, y / 170)))
    rng = random.Random(seed)
    for _ in range(95):
        x, y = rng.randrange(W), rng.randrange(102)
        draw.line((x, y, x + rng.randrange(5, 40), y), fill=mix(image.getpixel((x,y)), low, .19))
    return image


def dune_sea(seed):
    image = atmosphere("#c6c6b6", "#eadabe", seed)
    rng = random.Random(seed)
    for layer, (baseline, height, light, lee) in enumerate([
        (120, 19, "#d4c8b2", "#c6baa3"), (156, 35, "#d8c5a6", "#bcaf97"),
        (202, 46, "#d4b991", "#b19a81"), (278, 69, "#c7aa85", "#a68a73"),
        (382, 72, "#ba9e79", "#96806a")
    ]):
        # Each downwind face tapers into the next basin. Relief fades with depth.
        width=rng.uniform(155,275)
        x=np.arange(W)
        phase=2*math.pi*x/width + rng.uniform(0,6) + .9*np.sin(x/115+layer)
        profile=.52+.34*np.sin(phase)+.14*np.sin(2*phase+.7)
        ridge=baseline-height*profile
        y=np.arange(H)[:,None]
        depth=(y-ridge)/height
        shoulder=np.clip((np.cos(phase+.65+depth*1.8)-.08)*2.6,0,1)
        pigment=np.asarray(ImageColor.getrgb(light))
        contrast=np.asarray(ImageColor.getrgb(lee))-pigment
        shade=np.clip(shoulder*(1-np.maximum(depth,0)*.83),0,1)
        fine=np.sin(y*1.08+x*.13+np.sin(x*.026)*4)*1.3
        relief=3*np.cos(phase-depth)+np.where(depth<.018,4,0)+fine*(layer/4)
        sand=pigment+contrast*shade[:,:,None]+relief[:,:,None]
        image=Image.fromarray(np.where((depth>=0)[:,:,None],sand,np.asarray(image)).astype("uint8"))
    return mineral_grain(image,seed)


def sea_stacks(seed):
    image=atmosphere("#bacdd0","#dde2d5",seed)
    draw=ImageDraw.Draw(image)
    rng=random.Random(seed)
    for y in range(139,H):
        draw.line((0,y,W,y),fill=mix((166,190,185),(103,142,140),(y-139)/(H-139)))
    for _ in range(1100):
        y=rng.randrange(140,H)
        x=rng.randrange(W)
        draw.line((x,y,x+rng.randint(2,14),y),fill=mix(image.getpixel((x,y)),(220,222,200),rng.uniform(.10,.45)))
    # A receding headland interrupts the horizon and leaves open water centrally.
    for side in (-1,1):
        length=172 if side==-1 else 101
        line=[(x if side==-1 else W-x,139-12*(1-x/length)**.8-3*math.sin(x*.041)*(1-x/length)) for x in range(length+1)]
        draw.polygon(line+[(line[-1][0],142),(line[0][0],145)],fill="#a9bab1")
    for layer,(y0,height,width,rock,shade) in enumerate([
        (146,22,22,"#b4c1b6","#9cafa8"),(175,46,20,"#92a69c","#7e948e"),
        (231,83,32,"#788b83","#647972"),(320,108,44,"#697d75","#556b66")
    ]):
        for side in (-1,1):
            count=[3,2,2,1][layer] if side==-1 else [2,3,1,1][layer]
            for j in range(count):
                distance=[16,53,14,-8][layer]+j*rng.randint(36,82)+rng.randrange(-19,22)
                cx=distance if side==-1 else W-distance
                y=y0+rng.randint(-7,12); h=height*rng.uniform(.41,1.1); r=width*rng.uniform(.53,1.65)
                if layer==3 and side==1:
                    r,h=85,69
                # Vary the summit and taper independently from the basal apron.
                profile=[(-1.25,0),(-.82,-.12),(-.74,-.39),(-.63,-.66),(-.4,-.95),
                         (-.16,-1),(.23,-.94),(.58,-.69),(.50,-.42),(.78,-.12),(1.18,0)]
                pts=[(cx+r*(a+rng.uniform(-.10,.10)),y+h*(b+rng.uniform(-.05,.05))) for a,b in profile]
                ocean=image.copy() if layer==3 and side==1 else None
                draw.polygon(pts,fill=rock)
                draw.polygon(pts[6:]+[(cx+.11*r,y),(cx+.29*r,y-h*.49)],fill=shade)
                for _ in range(round(r*h/36)):
                    px,py=round(cx+r*rng.uniform(-1,1)),round(y-rng.random()*h)
                    if 0<=px<W and image.getpixel((px,py)) in (ImageColor.getrgb(rock),ImageColor.getrgb(shade)):
                        col=image.getpixel((px,py))
                        draw.line((px,py,px+rng.randrange(1,5),py-1),fill=mix(col,(188,185,152),.22))
                if ocean:
                    opening=[(cx-r*.61,y+2),(cx-r*.55,y-h*.25),(cx-r*.38,y-h*.48),
                             (cx-r*.17,y-h*.51),(cx+r*.08,y-h*.30),(cx+r*.18,y+2)]
                    mask=Image.new("L",image.size);ImageDraw.Draw(mask).polygon(opening,fill=255)
                    image.paste(ocean,mask=mask)
                    draw.line(opening[:-1],fill=shade,width=2)
                draw.arc((cx-r*1.6,y-4,cx+r*1.8,y+6),4,174,fill="#c6cfc0",width=2)
    return mineral_grain(image,seed)


def caldera_rim(seed):
    image=atmosphere("#b2aeb4","#e1cfb9",seed)
    yy,xx=np.mgrid[:H,:W]
    pixels=np.asarray(image).astype(float)
    t=(135-yy)/120
    axis=189+98*t*t+12*np.sin(t*6)
    turbulence=np.sin(xx*.16+yy*.12)+.6*np.sin(xx*.30-yy*.18)+.5*np.sin(yy*.074)
    fog=np.exp(-((xx-axis)/(6+22*np.clip(t,0,1)))**2)
    fog*=np.clip(t*12,0,1)*np.clip((1-t)*3,0,1)*(.27+.095*turbulence)
    pixels+=(np.array([117,111,114])-pixels)*fog[:,:,None]
    image=Image.fromarray(pixels.astype("uint8"))
    draw=ImageDraw.Draw(image)
    for layer,(baseline,peak,rock,shade) in enumerate([
        (160,49,"#b6aaa2","#a69a93"),(210,101,"#a19793","#847e7c"),
        (294,113,"#827a79","#69676a"),(387,106,"#706765","#58585a")
    ]):
        cx=[330,182,530,0][layer]; span=[198,248,269,192][layer]; rim=span*.19
        ridge=[]
        for x in range(W):
            distance=abs(x-cx)
            slope=max(0,1-(distance-rim)/(span-rim))**1.4 if distance>rim else .79+.21*(distance/rim)**2
            y=baseline-peak*slope-6*math.sin(x*.029+layer)-3*math.sin(x*.081+layer)-1.5*math.cos(x*.17)
            ridge.append((x,round(y)))
        draw.polygon(ridge+[(W,H),(0,H)],fill=rock)
        # Erosion follows the cone downslope, with shadow tapering into the ash fan.
        xgrid=np.arange(W)[None,:]
        depth=yy-np.array([y for _,y in ridge])[None,:]
        slope=np.clip((xgrid-cx)/span,-1,1)
        drainage=xgrid-depth*slope*.98+3*np.sin(depth*.063+xgrid*.055)+4*np.sin(xgrid*.033)
        gully=(np.sin(drainage*.093)+.48*np.cos(drainage*.238)+.17*np.cos(drainage*.63))
        occlusion=np.clip((gully+.28)*.71,0,1)*np.exp(-np.maximum(0,depth)/(24+layer*11))
        pigment=np.array(ImageColor.getrgb(rock)); shadow=np.array(ImageColor.getrgb(shade))
        face=pigment+(shadow-pigment)*occlusion[:,:,None]+(2*np.cos(drainage*.27))[:,:,None]
        image=Image.fromarray(np.where((depth>=0)[:,:,None],face,np.asarray(image)).astype("uint8"))
        draw=ImageDraw.Draw(image)
        draw.line(ridge,fill=mix(ImageColor.getrgb(rock),(220,195,168),.24))
    return mineral_grain(image,seed)


def rolling_downs(seed):
    image = atmosphere("#bdced0", "#e6e1cb", seed)
    rng = random.Random(seed)
    # Low banks of cumulus catch daylight along their upper, windward edge.
    draw = ImageDraw.Draw(image)
    for left,level,span in [(-29,69,151),(183,107,84),(379,81,121),(487,104,102)]:
        crest=[]
        for step in range(span+1):
            t=step/span
            crown=(math.sin(math.pi*t)**.72)*(8+5*math.sin(13*t)+3*math.sin(26*t))
            crest.append((left+step,round(level-crown)))
        draw.polygon(crest+[(left+span,level),(left+span*.32,level+2),(left,level)],fill="#d9dfd4")
        draw.line(crest,fill="#e4e7da")
    x = np.arange(W)
    y = np.arange(H)[:, None]
    # The slopes are broad enough to keep the horizon open behind a battle.
    for layer, (foot, height, color) in enumerate([
        (143, 14, "#b7c2af"), (173, 23, "#aab5a0"), (203, 30, "#99a58c"),
        (252, 38, "#9da480"), (318, 48, "#919771")
    ]):
        phase = rng.uniform(0, math.tau)
        rise = x / (71+layer*9) + phase
        ridge = foot + height*(.72*np.sin(rise)+.23*np.cos(x/48-phase))
        depth = y-ridge
        swath = np.sin(x*.024 + depth*.12 + .95*np.sin(x*.018+phase))
        wash = (4*np.cos(rise) + np.clip(depth/32,0,1)*3*swath)[:,:,None]
        face = np.array(ImageColor.getrgb(color)) + wash
        image = Image.fromarray(np.where((depth>=0)[:,:,None],face,np.asarray(image)).astype("uint8"))
        draw = ImageDraw.Draw(image)
        for _ in range(60*layer):
            px = rng.randrange(W)
            py = round(ridge[px])+rng.randrange(2,48)
            if py>=H: continue
            blade = mix(image.getpixel((px,py)), (193,183,140), .37)
            draw.line((px,py,px+1+layer,py-1-layer//2),fill=blade)
    for _ in range(170):
        px=rng.randrange(W); py=rng.randrange(338,H+7)
        for _ in range(4):
            bx=px+rng.randrange(-5,6); h=rng.randrange(4,12)
            draw.line([(bx,py),(bx+2,py-h//2),(bx+6,py-h)],fill="#8c906d")
            draw.line((bx+6,py-h,bx+9,py-h+1),fill="#b1a67d")
    return mineral_grain(image,seed)


def mineral_grain(image, seed):
    # Broken dry-brush marks remain visible on the near planes and dissolve into haze.
    y,x=np.mgrid[:H,:W]
    tooth=np.random.default_rng(seed).normal(0,1.6,(H,W))
    tooth += 1.6*np.sin(x*.047+y*.036+np.sin(y*.095)*2)
    value=np.asarray(image)+tooth[:,:,None]*(.29+.71*y/H)[:,:,None]
    return Image.fromarray(np.clip(value,0,255).astype("uint8"))


def salt_mesas(seed):
    image = atmosphere("#bacac8", "#e7e2ca", seed)
    d = ImageDraw.Draw(image)
    rng = random.Random(seed)
    for horizon, pigment, lee in [(118, "#c8c6b5", "#b1b5aa"), (154, "#b9b09c", "#9c9f95")]:
        for x in range(-40, W, 72):
            y = horizon-rng.randint(4, 28)
            shelf = rng.randrange(18, 52)
            d.polygon([(x-20,horizon),(x,y+7),(x+3,y),(x+shelf,y),(x+shelf+16,horizon)],fill=pigment)
            d.polygon([(x+shelf-4,y),(x+shelf,y),(x+shelf+16,horizon),(x+shelf-10,horizon)],fill=lee)
    d.rectangle((0,154,W,H),fill="#c9c5ac")
    for y in range(159,H):
        t=(y-154)/(H-154)
        edge = 185+150*math.sin(t*7+.8)+44*math.sin(t*12)
        d.line((edge,y,edge+38+180*t,y),fill="#a1b3aa")
        if y%max(2,int(6*t))==0:
            d.line((edge-28*t,y,edge+11*t,y),fill="#e0d9ba",width=1)
    # Dry hexagonal crust compresses into a few broken lines near the horizon.
    for _ in range(320):
        x,y=rng.randrange(W),rng.randrange(157,H)
        if image.getpixel((x,y))!=(201,197,172):continue
        radius=2+int((y-154)*rng.uniform(.02,.13))
        d.line([(x-radius,y),(x-radius//2,y-1-radius//6),(x+radius//2,y-1-radius//6),(x+radius,y)],
               fill=mix((201,197,172),(235,227,199),rng.uniform(.24,.54)))
    return mineral_grain(image,seed)


def shingle_spit(seed):
    image = atmosphere("#a9c0c6","#e0dfcc",seed)
    d=ImageDraw.Draw(image)
    d.rectangle((0,129,W,H),fill="#93aca8")
    rng=random.Random(seed)
    for layer,(base,reach,rise,color) in enumerate([(135,438,27,"#a8b7aa"),(175,315,43,"#869b90"),(229,228,65,"#75877b")]):
        ridge=[(x,base-rise*(1-x/reach)**.84*(.72+.19*math.cos(x/49+layer))) for x in range(0,reach+1,2)]
        shore=ridge+[(reach+12,base+1),(reach*.62,base+5),(0,base+13)]
        d.polygon(shore,fill=color)
        d.line(shore[-4:],fill="#d0c8ac",width=2)
    for y in range(145,H):
        edge=W+28-152*((y-145)/(H-145))**1.2+22*math.sin(y*.045)
        d.line((edge,y,W,y),fill="#9c9b88")
        if y%3==0:
            x=rng.randrange(0,W)
            if image.getpixel((x,y))== (147,172,168):
                d.line((x,y,x+rng.randint(4,24),y),fill="#a9bbb1")
            d.line((edge-6,y,edge+2,y),fill="#d8d7c4")
    # Low offshore rocks break the sea into headland, wake and open water.
    for _ in range(62):
        x,y=rng.randrange(W),rng.randrange(140,H)
        if image.getpixel((x,y))!=(147,172,168):continue
        r=max(2,round((y-118)*rng.uniform(.015,.062)))
        d.arc((x-2*r,y-r//3,x+2*r,y+r//2),5,170,fill="#bdc9bb")
        if rng.random()<.52:
            d.polygon([(x-r,y),(x-r//3,y-max(2,r//3)),(x+r//2,y-r//4),(x+r,y)],fill="#778d87")
            d.line((x-r,y-1,x-r//3,y-max(2,r//3)),fill="#adb7a7")
    return mineral_grain(image,seed)


def glass_escarpment(seed):
    image=atmosphere("#98a8ad","#c8c7bb",seed)
    d=ImageDraw.Draw(image)
    rng=random.Random(seed)
    for baseline,step,top,face in [(130,44,"#a6afab","#919b98"),(189,57,"#8b9394","#777d82"),(266,81,"#737c80","#565d67"),(356,93,"#626970","#494e59")]:
        x=-75
        while x<W:
            span=rng.randrange(step,step+35)
            height=rng.randrange(step//2,step)
            ledge=[(x,baseline),(x+span*.18,baseline-height*.60),(x+span*.75,baseline-height),(x+span,baseline-height+5)]
            d.polygon(ledge+[(x+span,H),(x,H)],fill=top)
            d.polygon([ledge[2],ledge[3],(x+span,baseline+23),(x+span*.43,baseline+53)],fill=face)
            d.line(ledge[1:3],fill=mix(ImageColor.getrgb(top),(211,210,195),.27))
            for _ in range(span//3):
                # Talus catches light just below each shelf, with a few long shear lines.
                xx=x+rng.randint(1,span)
                yy=baseline+rng.randint(0,22)
                size=rng.randint(1,5)
                d.polygon([(xx-size,yy),(xx,yy-size),(xx+size,yy)],fill=mix(ImageColor.getrgb(face),ImageColor.getrgb(top),.48))
            for j in range(2,8):
                t=j/9
                xx=x+span*(.76+.22*t)
                yy=baseline-height+5*t+6
                d.line([(xx,yy),(xx-3,yy+height*.20),(xx-span*.13,yy+height*.47)],
                       fill=mix(ImageColor.getrgb(face),ImageColor.getrgb(top),.32))
            x+=span
    return mineral_grain(image,seed)


def cut_fields(seed):
    image=atmosphere("#bdc9ba","#e0ddc1",seed)
    d=ImageDraw.Draw(image)
    rng=random.Random(seed)
    for k,(base,tone,furrow) in enumerate([(130,"#b4b8a0","#a9ac92"),(165,"#a8ac8b","#969b7e"),(218,"#afab85","#929774"),(295,"#aaa07a","#918a68"),(379,"#999472","#7f8364")]):
        def ridge(x):
            return int(base+12*math.sin(x/86+k)+8*math.cos(x/54+k*.7))
        edge=[(x,ridge(x)) for x in range(0,W+2,2)]
        d.polygon(edge+[(W,H),(0,H)],fill=tone)
        for x in range(-45,W,13+4*k):
            d.line([(x,ridge(x)+3),(x-12,ridge(x)+26),(x-42,ridge(x)+66)],fill=furrow,width=1+k//2)
        for x in range(4,W,11+3*k):
            if math.cos(x/86+k)>.30:
                y=ridge(x)
                d.line((x,y,x,y-rng.randrange(2,5+k)),fill=furrow)
        for x in range(rng.randrange(9,34),W,32+k*9):
            y=ridge(x)+9+k
            if math.sin(x*.034+k)<.08:continue
            r=1+k
            d.polygon([(x-r-1,y),(x-r,y-2),(x,y-r-2),(x+r,y-1),(x+r+1,y)],fill=furrow)
            d.line((x-r,y-1,x,y-r-2),fill=mix(ImageColor.getrgb(tone),(209,194,146),.63))
    return mineral_grain(image,seed)
