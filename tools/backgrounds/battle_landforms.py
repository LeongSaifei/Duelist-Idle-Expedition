"""Pixel sections, banks and distant silhouettes for the expedition biome catalogue."""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageColor

from battle_deposits import DEPOSITS, deposit_floor, deposit_section, deposit_bank, deposit_margin
from build_marsh_ferry import Workbench, mix


def pigment(value):
    return np.array(ImageColor.getrgb(value))


def recipe_ground(image, style, seed):
    """Build on a torus so a cut at any cell boundary preserves the material."""
    rng=np.random.default_rng(seed)
    y,x=np.mgrid[:256,:256]
    base=np.asarray(image).astype(float)
    if style in ("halite","glass"):
        distances=[]
        for j in range(5):
            for i in range(5):
                px,py=(i+rng.uniform(.1,.9))*51.2,(j+rng.uniform(.1,.9))*51.2
                dx=(x-px+128)%256-128
                dy=(y-py+128)%256-128
                distances.append(dx**2+(dy*(1.35 if style=="halite" else 2.1)+dx*(.11 if style=="halite" else .87))**2)
        sites=np.stack(distances)
        first,second=np.sqrt(np.partition(sites,1,axis=0)[:2])
        seam=second-first
        facet=np.argmin(sites,axis=0)
        if style=="halite":
            relief=12*(seam<2.2)+6*(seam<4.6)-5*((seam>4.6)&(seam<6.1))+4*np.cos(facet)
        else:
            grain=np.cos((x*4+y*6)*math.tau/256+np.cos(y*math.tau/256)*2+facet)
            relief=9*np.cos(facet*2.6)+7*(grain>.86)-13*(seam<2)+4*((seam>2)&(seam<3.8))
        base+=relief[:,:,None]
    elif style=="stubble":
        windrow=(3*x+8*y+8*np.sin(x*math.tau/128))%256
        base+=(8*np.exp(-((windrow-45)/24)**2)-5*np.exp(-((windrow-80)/24)**2))[:,:,None]
    result=Image.fromarray(np.clip(base,0,255).astype("uint8"))
    d=ImageDraw.Draw(result)
    if style in ("shingle","stubble"):
        for _ in range(1700 if style=="shingle" else 870):
            px,py=map(int,rng.integers(0,256,2))
            c=result.getpixel((px,py))
            width=int(rng.integers(3,9))
            for dx in ([0,-256] if px+width>=256 else [0]):
                for dy in ([0,256] if py<=4 else [0]):
                    a,b=px+dx,py+dy
                    if style=="shingle":
                        rock=mix(c,[(165,160,142),(96,112,116),(131,123,119)][int(rng.integers(3))],.54)
                        d.ellipse((a,b-4,a+width,b),fill=mix(rock,(65,74,73),.32))
                        d.ellipse((a,b-4,a+width-1,b-1),fill=rock)
                        d.line((a+1,b-3,a+width//2,b-4),fill=mix(rock,(193,191,166),.36))
                    else:
                        d.line((a,b,a+2,b-3),fill=mix(c,(86,85,63),.44))
                        d.line((a+1,b-1,a+3,b-4),fill=mix(c,(209,192,142),.45))
    return result


def ground(image, family, style, seed):
    """Periodic relief at the scale of a fighter's stride. Keep the underlying recipe grain."""
    if style in DEPOSITS:
        return deposit_floor(image,style,seed)
    if style in ("halite","shingle","glass","stubble"):
        return recipe_ground(image,style,seed)
    y, x = np.mgrid[:256, :256]
    u, v = x*math.tau/256, y*math.tau/256
    rough = np.sin(3*u+2*v+.7*np.sin(5*v)) + .48*np.cos(7*u-v) + .21*np.sin(13*v+4*u)
    base = np.asarray(image).astype(float)
    if family == "grassland":
        lay = 2*u+3*v+1.25*np.sin(u-v)
        straw = np.clip(.28+.32*np.cos(lay)+.15*rough,0,.8)
        base += (pigment("#c1af7b")-base)*straw[:,:,None]
        base += (3*np.floor(2*np.sin(lay+.5*np.sin(2*v))))[:,:,None]
    elif family == "desert":
        wind = 3*v+u+1.6*np.sin(2*u)+.55*np.sin(u-v)
        ripple = (11*v+3*u+2.8*np.sin(2*u)+.62*np.sin(wind))
        drift = np.maximum(0,np.cos(wind))
        relief = 10*drift-8*np.maximum(0,np.cos(wind+.72))**5
        relief += (5*(np.cos(ripple)>.74)-4*(np.cos(ripple-.9)>.79))*(.25+.75*drift)
        base += relief[:,:,None]
    elif family == "coast":
        # Marine bedding dips across broad jointed slabs. The seaward face is
        # undercut, while its dry upper rim bleaches in the sun.
        bed = (x/64+y/128+.14*np.sin(2*u-v)+.06*rough)%1
        joint = (y/64-x/128+.12*np.cos(3*u+v))%1
        rock = np.clip(.7+.7*np.sin(u+v)+.4*np.cos(2*u-v),0,1)
        dry = np.clip((1-bed)*1.35,0,1)*rock
        base += (pigment("#b3ada0")-base)*(.60*dry)[:,:,None]
        relief = 14*(bed<.08) - 20*(bed>.87) - 10*((joint<.028)&(bed>.22))
        base += (relief*rock)[:,:,None]
    elif family == "volcanic":
        fold = 2*v+u+1.8*np.sin(u-v)+.48*np.sin(3*u)
        rope = np.cos(15*v+2*u+4*np.sin(2*u-v)+1.9*np.sin(fold))
        ridge = (np.maximum(0,rope)**4*13-np.maximum(0,-rope)**3*8)
        base += (ridge*np.clip(np.sin(fold)+.58,.08,1)+4*rough)[:,:,None]
    elif family == "woodland":
        hummock = np.sin(2*u+np.cos(v)) + .78*np.sin(3*v-u) + .35*rough
        turf = np.clip((hummock+.38)*1.4, 0, 1)
        clay = pigment("#847352") + (rough*3)[:, :, None]
        moss = pigment("#798158") + (np.floor(hummock*3)*3)[:, :, None]
        base = .52*base + .48*(clay + turf[:, :, None]*(moss-clay))
        base += (7*((hummock>-.50)&(hummock<-.36)))[:, :, None]
    elif family == "highlands":
        dip = y/32 + x/64 + .22*np.sin(2*u+v)+.11*rough
        bed = dip % 1
        plates = np.sin(2*u-v+.7*np.cos(v)) > -.12
        relief = (7*(bed<.1) - 11*(bed>.82) - 5*((bed>.68)&(bed<.81))) * plates
        base += relief[:, :, None] + (np.cos(np.floor(dip)*math.pi/2)*7)[:, :, None]
    elif family == "ruins":
        # Running bond with chipped corners and eroded joints. Retain planks at the dojo.
        if style != "planks":
            block_h = 32 if style != "brick" else 16
            row = y//block_h
            sx, sy = (x + row%2*32 + (row%4==2)*7)%64, y%block_h
            chip = np.maximum(0, 4-np.minimum(sx,63-sx)-np.minimum(sy,block_h-1-sy))
            joint = np.minimum.reduce([sx,63-sx,sy,block_h-1-sy])-chip
            wear = rough+.75*np.cos(v+u)
            brick = np.cos(((x+row%2*32+(row%4==2)*7)//64 % 4)*math.pi/2+row*math.pi/2)
            base = base*.66 + pigment("#9a9582")*.34
            base += (brick*6 + 13*((sy<4)|(sx<3)) - 34*(joint<1) - 11*(sy>block_h-5))[:, :, None]
            moss = np.clip(.8 - joint*.11 + .58*wear,0,.86)
            base += (pigment("#697553")-base)*moss[:, :, None]
    elif family == "caverns":
        # Calcite rimstone has a smooth basin floor and an asymmetric, scalloped lip.
        dish = np.sin(u+2*v+.66*np.sin(2*u))+.65*np.cos(2*u-v)+.17*rough
        ledge = (dish*2.2) % 1
        active = np.clip(.6+.65*np.sin(u-v),0,1)
        base = base*.65 + pigment("#676e67" if style=="mycelium" else "#687b88")*.35
        relief = (18*(ledge<.14) + 7*(ledge<.32) - 17*(ledge>.84) - 9*(dish<-.40))*active
        base += relief[:, :, None]
    elif family == "snowland":
        ridge = 2*u+4*v+.8*np.sin(u-v)
        base += (7*np.maximum(0,np.sin(ridge))**4 - 9*np.maximum(0,np.sin(ridge+.8))**8)[:, :, None]
    elif family == "wetland":
        silt = np.cos(v*7+u*2+2*np.sin(u))
        base += (9*(silt>.80)-6*(silt<-.75))[:, :, None]
    out = Image.fromarray(np.clip(base,0,255).astype("uint8"))
    d = ImageDraw.Draw(out)
    rng = random.Random(seed)
    for _ in range(74):
        px, py = rng.randint(9,245), rng.randint(10,245)
        col = out.getpixel((px,py))
        light = mix(col,(216,211,177),.26)
        dark = mix(col,(54,49,42),.29)
        if family == "grassland":
            for _ in range(rng.randrange(3,7)):
                bx,by=px+rng.randrange(-5,5),py+rng.randrange(-3,4)
                length=rng.randrange(3,8)
                d.line((bx,by,bx+length,by-2),fill=dark)
                d.line((bx+2,by-1,bx+length+2,by-3),fill=light)
        elif family == "woodland":
            # Short sprays of leaves nest in patches of duff, with the light on one edge.
            for j in range(rng.randrange(2,6)):
                dx,dy=px+rng.randrange(-5,6),py+rng.randrange(-4,5)
                lean=rng.choice([-1,1]); length=rng.randrange(3,8)
                d.polygon([(dx,dy+2),(dx+lean*length,dy-2),(dx+lean*2,dy+2)],fill=dark)
                d.line((dx,dy,dx+lean*(length-1),dy-3),fill=light)
        elif family=="coast":
            if rng.random()<.64:
                d.line([(px,py),(px+4,py-2),(px+7,py-2),(px+12,py-5)],fill=dark)
                d.line((px,py-1,px+4,py-3),fill=light)
            else:
                d.arc((px,py,px+3,py+2),140,340,fill=light)
        elif family=="ruins" and style!="planks" and rng.random()<.55:
            d.line([(px,py),(px+4,py+2),(px+7,py+2),(px+9,py+5)],fill=dark)
            d.line((px+1,py,px+4,py+1),fill=light)
        elif family in ["highlands","caverns","wetland","snowland"] and rng.random()<.5:
            d.polygon([(px-3,py),(px,py-2),(px+5,py-2),(px+3,py+1)],fill=dark)
            d.line((px-3,py-1,px+1,py-3),fill=light)
    return out


def section(image, family, seed, style=None):
    """A vertical cut reveals the material under the playing surface."""
    if style in DEPOSITS:
        return deposit_section(image,style,seed)
    rng=random.Random(seed)
    w,h=image.size
    d=ImageDraw.Draw(image)
    if style in ("halite","glass","shingle","stubble"):
        if style=="halite":
            for y in range(0,h,7):
                seam=[(x,y+round(2*math.sin(x*math.tau/128+y*.21))) for x in range(w)]
                d.line(seam,fill=rng.choice(["#a39f8d","#b6b19e","#827f72"]),width=rng.choice([1,2]))
        elif style=="glass":
            for x in range(-25,w,12):
                y=rng.randrange(-5,20); cut=rng.randrange(14,38)
                d.polygon([(x,y),(x+9,y-3),(x+4,y+cut),(x-10,y+cut+22)],fill=rng.choice(["#596069","#4d525e","#63696d"]))
                d.line([(x,y),(x-10,y+cut+22)],fill="#818a89")
        elif style=="shingle":
            for j in range(480):
                x=rng.randrange(w);y=rng.randrange(h);r=rng.randint(3,9)
                d.ellipse((x-r,y-2,x+r,y+2),fill=rng.choice(["#657576","#79817b","#8d877a","#5a696d"]))
                d.line((x-r+1,y-1,x-1,y-2),fill="#929689")
        else:
            for y in range(3,19,5):
                d.line([(x,y+round(2*math.sin(x*.06))) for x in range(w)],fill="#837a58",width=3)
            for x in range(0,w,4):
                deep=rng.randint(11,34)
                d.line([(x,4),(x+2,10),(x-2,deep)],fill=rng.choice(["#9c8964","#837354"]))
        return image
    if family=="grassland":
        # Deep dark topsoil over loess, with a thin, continuous sod cap.
        for y,amplitude,col in [(73,5,"#a79572"),(51,6,"#8f795e"),(28,3,"#73654e"),(15,2,"#635c47"),(5,1,"#97976d")]:
            edge=[(x,y+amplitude*math.sin(x*math.tau/w)+2*math.cos(x*math.tau/64)) for x in range(w)]
            d.polygon([(0,0),(w,0)]+edge[::-1],fill=col)
        for _ in range(205):
            x=rng.randrange(w);dy=rng.randrange(3,22);lean=rng.randrange(-4,4)
            d.line([(x,4),(x+lean,8),(x+lean-1,dy)],fill=rng.choice(["#928261","#797354","#b1a27a"]))
        for _ in range(460):
            x=rng.randrange(w);y=rng.randrange(30,88)
            col=image.getpixel((x,y));d.line((x,y,x+2,y),fill=mix(col,(77,67,56),.23))
    elif family in ("desert","coast","volcanic"):
        # Cross-bedded aeolian sand, marine chalk/flint and vesicular clinker
        # have different bedding, thickness and fracture patterns in section.
        beds={
            "desert": (13, ["#a48768","#b29a78","#897461","#b59875"]),
            "coast": (18, ["#a9ad9e","#929d95","#afb2a1","#738581"]),
            "volcanic": (11, ["#514e51","#685d5b","#75635b","#48474b"])
        }
        depth,tones=beds[family]
        for i,y in enumerate(range(-depth,h+depth,depth)):
            tilt = 8 if family=="desert" else 2
            top=[(x,y+round(tilt*math.sin(x*math.tau/256+i*.36)+2*math.sin(x*math.tau/64))) for x in range(w)]
            draw_color=tones[i%len(tones)]
            d.polygon(top+[(w,y+2*depth),(0,y+2*depth)],fill=draw_color)
            d.line(top,fill=mix(ImageColor.getrgb(draw_color),(204,185,155),.32))
            for _ in range(42):
                x=rng.randrange(w); py=top[x][1]+rng.randrange(2,depth)
                if family=="desert":
                    d.line((x,py,x+rng.randrange(4,16),py-2),fill="#9b8267")
                elif family=="coast":
                    d.line((x,py,x+2,py+3),fill="#7a847b")
                else:
                    r=rng.choice([1,2,3]);d.ellipse((x,py,x+r*2,py+r),fill="#413f43")
    elif family=="highlands":
        x=-7
        while x<w:
            width=rng.randint(9,23); cap=rng.randrange(2,17); foot=rng.randrange(66,109)
            tone=rng.choice(["#686563","#817770","#766e68","#635e5e"])
            d.polygon([(x,cap),(x+width//2,cap-4),(x+width,cap),(x+width-2,foot-6),(x+4,foot)],fill=tone)
            d.polygon([(x+width*.62,cap+4),(x+width,cap),(x+width-2,foot-6),(x+width*.54,foot-3)],fill="#514e50")
            d.polygon([(x,cap),(x+width//2,cap-4),(x+width,cap),(x+width*.62,cap+5),(x+2,cap+3)],fill="#a39783")
            for y in range(cap+12,foot-5,rng.randrange(13,24)):
                d.line([(x+1,y),(x+5,y+2),(x+width-2,y-1)],fill="#595553")
            x+=width
    elif family=="woodland":
        soil=[(x,round(29+4*math.sin(x*.044)+2*math.cos(x*.13))) for x in range(-2,w+3)]
        d.polygon([(0,0),(w,0)]+soil[::-1],fill="#75644d")
        for j in range(380):
            x=rng.randrange(w); y=rng.randrange(2,27)
            d.line((x,y,x+rng.randrange(1,6),y-1),fill=rng.choice(["#645740","#8b7959","#7e7352"]))
        d.line([(x,y+1) for x,y in soil],fill="#4d4c40",width=3)
        for x in range(-3,w,9):
            root=[(x,1)]
            for y in range(4,rng.randrange(17,57),4):
                root.append((root[-1][0]+rng.randrange(-3,4),y))
            d.line(root,fill="#4b4638",width=3)
            d.line([(a-1,b) for a,b in root[:-1]],fill="#a19469")
            a,b=root[len(root)//2];d.line([(a,b),(a+4,b+4),(a+5,b+9)],fill="#ad9b72")
        d.line([(x,4+int(2*math.sin(x*.18))) for x in range(w)],fill="#839168",width=6)
    elif family=="caverns":
        for x in range(-13,w,21):
            width=rng.randrange(9,19);y=rng.randrange(21,52); depth=rng.randrange(13,35)
            opening=[(x,y+depth),(x+2,y+9),(x+width*.43,y),(x+width*.77,y+5),(x+width,y+depth-3)]
            d.polygon(opening,fill="#414b49")
            d.line(opening[:-1],fill="#899183",width=2)
            for j in range(2, width,4):
                tip=y+rng.randrange(4,17)
                d.polygon([(x+j-2,y-4),(x+j+3,y-4),(x+j,tip)],fill="#929988")
                d.line((x+j-2,y-4,x+j,tip-1),fill="#acaf96")
    elif family=="ruins":
        # Offset ashlar courses rest on older rubble. Missing blocks expose the infill.
        for row in range(4):
            x=-rng.randint(7,27); y=row*12
            while x<w:
                width=rng.randrange(20,46); top=y+rng.choice([0,0,1])
                if rng.random()>.10:
                    face=mix((100,99,85),(151,145,122),rng.random())
                    pts=[(x+2,top),(x+width-4,top),(x+width-1,top+2),(x+width-2,top+9),(x+3,top+10),(x,top+7)]
                    d.polygon(pts,fill=face); d.line(pts[:2],fill=mix(face,(211,204,172),.54))
                    d.line(pts[3:5],fill="#595b4d")
                    if rng.random()<.30:d.line([(x+9,top),(x+7,top+4),(x+10,top+8)],fill="#747563")
                x+=width
    elif family=="snowland":
        x=0
        while x<w:
            width=rng.randrange(5,16);depth=rng.randrange(6,27)
            d.polygon([(x,0),(x+width,0),(x+width-3,6),(x+width//2,depth),(x+2,7)],fill="#a2b5b5")
            d.line((x+2,3,x+width//2,depth-2),fill="#c7d2cb")
            x+=width-1
        d.line([(x,2+int(2*math.cos(x*.07))) for x in range(w)],fill="#d4d8ca",width=5)
    elif family=="wetland":
        for row in range(6):
            pts=[(x,6+row*7+round(2*math.sin(x*.035+row))) for x in range(w)]
            d.line(pts,fill="#838372" if row%2 else "#5b6057",width=3)
    return image


def bank_strip(family, seed, style=None):
    """Four cells of river margin. Top is water, bottom is land; transparent at both ends in depth."""
    if style in DEPOSITS:
        return deposit_bank(style,seed)
    im=Image.new("RGBA",(256,32));d=ImageDraw.Draw(im);rng=random.Random(seed)
    crest=[(x,13+round(2*math.sin(x*math.tau/64)+math.sin(x*math.tau/16))) for x in range(256)]
    if style in ("halite","shingle","glass","stubble"):
        colors={"halite":("#90998c","#c9c7af","#e0dac0"),"shingle":("#617174","#92978b","#b9b7a3"),
                "glass":("#444c56","#626b75","#96a19d"),"stubble":("#655f4c","#8b825e","#bbac7b")}[style]
        d.line(crest,fill=colors[0],width=7)
        for x,y in crest[::4]:
            r=rng.randint(3,7)
            if style=="shingle":
                d.ellipse((x-r,y-1,x+r,y+4),fill=colors[1]);d.line((x-r+2,y,x,y-1),fill=colors[2])
            elif style=="stubble":
                d.line((x,y+5,x+3,y-r),fill=colors[1],width=2);d.line((x+1,y,x+4,y-r),fill=colors[2])
            else:
                tip=y-(r if style=="glass" else r//3)
                d.polygon([(x-2,y+5),(x+3,tip),(x+r+3,tip+1),(x+r,y+5)],fill=colors[1])
                d.line([(x-2,y+4),(x+3,tip),(x+r+2,tip)],fill=colors[2])
        return im
    if family=="grassland":
        d.line(crest,fill="#605f4b",width=6)
        d.line([(x,y+3) for x,y in crest],fill="#b0aa7e",width=2)
        for x,y in crest[::3]:
            length=rng.randrange(3,8)
            d.line([(x,y+3),(x+2,y+1),(x+length,y-2)],fill=rng.choice(["#999668","#bead7a","#83855f"]))
            if rng.random()<.32:
                d.line((x,y-1,x-1,y-5),fill="#9a8768")
    elif family in ("desert","coast","volcanic"):
        colors={"desert":("#8c7a62","#b4a081","#cbb391"),"coast":("#657b75","#819488","#c3c6ae"),
                "volcanic":("#48484c","#675d58","#998373")}[family]
        for shift,col,width in [(-2,colors[0],5),(2,colors[1],6),(5,colors[2],2)]:
            d.line([(x,y+shift) for x,y in crest],fill=col,width=width)
        for x,y in crest[::5]:
            if family=="coast":
                # Short wrack fronds attach at the high-water mark.
                tip=x+rng.randrange(3,9);d.line([(x,y+6),(x+3,y+2),(tip,y+1)],fill="#556d58",width=2)
                if x%3==0:d.arc((x,y,x+4,y+3),160,356,fill="#ded5b7")
            elif family=="volcanic":
                r=rng.randrange(2,6)
                d.polygon([(x-r,y),(x-1,y-r),(x+r,y-1),(x+2,y+3)],fill=colors[0])
                d.line((x-r,y,x-1,y-r),fill=colors[2])
            elif x%3==0:
                d.line((x,y+9,x+9,y+8),fill=colors[1])
    elif family in ["ruins","highlands"]:
        x=-9
        while x<256:
            w=rng.randint(13,29) if family=="ruins" else rng.randint(7,17)
            y=rng.randrange(8,13)
            shoulder=rng.randrange(1,4) if family=="ruins" else rng.randrange(3,8)
            base=rng.choice(["#828270","#929383","#777d6d"]) if family=="ruins" else rng.choice(["#817a73","#766d69","#918578"])
            deck=[(x,y+5),(x+shoulder,y),(x+w-4,y-1),(x+w,y+3),(x+w-2,y+11),(x+3,y+13)]
            d.polygon([(a,b-4) for a,b in deck],fill="#53594f")
            d.polygon(deck,fill=base);d.line(deck[1:4],fill="#b1ac94")
            if family=="ruins":d.line((x+4,y+10,x+w-5,y+9),fill="#747f5c",width=2)
            x+=w+1
    elif family=="caverns":
        for dy,color in [(-5,"#606b67"),(-2,"#a2a58c"),(0,"#727f75"),(4,"#a4a791"),(7,"#777d70")]:
            d.line([(x,y+dy+int(2*math.cos(x*.1))) for x,y in crest],fill=color,width=2)
    elif family=="snowland":
        d.polygon(crest+[(x,y+8) for x,y in reversed(crest)],fill="#b3c3be")
        d.line(crest,fill="#e0e2d1",width=3)
        for x,y in crest[::7]:d.line((x,y,x+3,y-3),fill="#a4babb")
    elif family=="woodland":
        d.line(crest,fill="#5f5945",width=6)
        for x,y in crest[::4]:
            dy=rng.randrange(4,11);dx=rng.randrange(-8,5)
            d.line([(x,y+4),(x+dx//2,y),(x+dx,y-dy)],fill=rng.choice(["#a2956c","#817554","#60583e"]))
            d.polygon([(x-3,y+5),(x+4,y+4),(x+7,y+8),(x,y+8)],fill=rng.choice(["#7d8961","#879168"]))
    else:
        for x,y in crest[::3]:
            r=rng.randrange(2,5)
            d.ellipse((x-r,y-2,x+r,y+2),fill=rng.choice(["#8f9380","#adb19a","#6d7a6f"]))
    return im


def distant_landforms(image, family, style, seed):
    if style in DEPOSITS:
        return image  # These plates already include their own foreground silhouette.
    rng=random.Random(seed)
    w,h=image.size
    d=ImageDraw.Draw(image)
    if family=="caverns":
        # Light comes through a recess in the back wall. Overlapping ceiling and
        # floor silhouettes leave increasingly narrow openings towards either side.
        for y in range(h):
            haze=math.exp(-((y-h*.49)/(h*.25))**2)
            d.line((0,y,w,y),fill=mix((92,112,111),(186,193,171),haze))
        for layer in range(3):
            tone=[(132,148,138),(105,124,117),(79,99,96)][layer]
            shadow=mix(tone,(55,71,71),.36)
            limits=[(75,255),(53,291),(27,339)][layer]
            ceiling=[]
            floor=[]
            for x in range(-2,w+3,2):
                edge=abs(2*x/w-1)**2
                drape=abs(math.sin(x*.032+2*layer+.7*math.sin(x*.087)))**9
                t=limits[0]+edge*(30+13*layer)+12*math.cos(x*.018+layer)+drape*(9+6*layer)
                b=limits[1]-edge*36+9*math.sin(x*.031+layer)
                ceiling.append((x,int(t)));floor.append((x,int(b)))
            d.polygon([(0,0),(w,0)]+ceiling[::-1],fill=tone)
            d.polygon(floor+[(w,h),(0,h)],fill=tone)
            for i in range(5+layer*2):
                x=rng.randrange(0,w);tx,top=ceiling[min(len(ceiling)-1,x//2)]
                length=rng.randrange(10,40);r=rng.randrange(3,11)
                pts=[(tx-r,top-6),(tx+r,top-8),(tx+3,top+length//2),(tx+1,top+length)]
                d.polygon(pts,fill=tone);d.line(pts[1:],fill=shadow)
            for side in [0,1]:
                for j in range(2):
                    x=[75,44,7][layer]+j*56+rng.randrange(-12,15)
                    if side:x=w-x
                    r=rng.randrange(12,23); top=ceiling[x//2][1]-6; bottom=floor[x//2][1]+6
                    points=[(x-r*2,top),(x+r*2,top-7),(x+r,top+32),(x+r*.54,bottom-29),(x+r*2,bottom),
                            (x-r*2,bottom+2),(x-r*.62,bottom-35),(x-r,top+25)]
                    d.polygon(points,fill=tone)
                    for k in range(2,6):
                        dx=k*r*.15
                        d.line([(x+dx*2,top),(x+dx*.6,top+32),(x+dx*.45,bottom-28),(x+dx*2,bottom)],fill=shadow,width=1)
        # Fluted calcareous folds only on the rock. The distant opening stays smooth.
        pixels=np.asarray(image).astype(float)
        yy,xx=np.mgrid[:h,:w]
        for z,bed in enumerate([(132,148,138),(105,124,117),(79,99,96)]):
            stone=np.all(pixels==bed,axis=2)
            scallop=np.sin(xx*.048+np.sin(yy*.019+xx*.022)*1.4)
            ribs=(np.sin(xx*.27+np.sin(yy*.049)+scallop*2)>.66)
            planes=np.floor((scallop+.38*np.cos(yy*.045+xx*.024))*2.5)
            grain=planes*2.3+ribs*(4+z*1.5)
            pixels+=np.where(stone,grain,0)[:,:,None]
        return Image.fromarray(np.clip(pixels,0,255).astype("uint8"))
    if family=="highlands":
        # Terraced mesas end abruptly at a chasm. Expose bedding on their vertical faces.
        sky=image.getpixel((w//2,110))
        for layer in range(3):
            base=[90,147,222][layer]
            for side in [0,1]:
                length=rng.randrange(112,212)+layer*9
                tone=mix(sky,(98,85,79),.27+layer*.14)
                def pt(x,y):return (w-x if side else x,y)
                knots=[(-4,base-12)]
                x=0;y=base
                while x<length:
                    x+=rng.randrange(14,38);knots.append((x,y+rng.randrange(-2,3)))
                    y+=rng.randrange(4,16);knots.append((x+rng.randrange(1,5),y))
                y+=18
                d.polygon([pt(a,b) for a,b in knots+[(x+6,y),(x+24,y+34),(-4,y+35)]],fill=tone)
                for k in [0,4,7,19,22]:
                    d.line([pt(a,b+k) for a,b in knots],fill=mix(tone,sky,.38 if k in [0,7] else .12),width=2 if k==0 else 1)
                for a,b in knots[1::2]:
                    d.polygon([pt(a,b+4),pt(a+5,b+8),pt(a+8,y+19),pt(a+3,y+16)],fill=mix(tone,(96,83,79),.26))
    elif family=="ruins":
        # A broken arcade on a distant embankment. Open bays reveal the actual vista.
        for side in [0,1]:
            start=-13 if side==0 else w-173
            base=159 if side==0 else 138
            col=mix(image.getpixel((max(0,start+30),base)),(76,78,70),.52)
            rim=mix(col,(209,203,175),.45)
            for i in range(5):
                x=start+i*35; y=base-i*2
                d.polygon([(x-2,y+37),(x,y+6),(x+6,y+5),(x+8,y+36)],fill=col)
                if i not in ([2,4] if side==0 else [0,3]):
                    lower=[(x+4+t,y+10-round(15*math.sqrt(max(0,1-((t-17)/17)**2)))) for t in range(35)]
                    d.polygon([(x,y-14),(x+38,y-16)]+lower[::-1],fill=col)
                    d.line(lower,fill=rim);d.line((x,y-15,x+37,y-17),fill=rim,width=2)
                    for t in range(6,34,7):
                        xx,yy=lower[t];d.line((xx,yy-1,xx+(t-17)*.15,yy-5),fill=rim)
                else:
                    for k in range(3):d.rectangle((x+k*2,y-6+k*3,x+9+k*2,y-4+k*3),fill=col)
                d.line((x-4,y+35,x+12,y+34),fill=rim)
            bank=[(start-7,base+37),(start+62,base+32),(start+116,base+34),(start+165,base+28),(start+188,base+36)]
            d.polygon(bank+[(start+224,h),(start-30,h)],fill=mix(col,rim,.62))
            for x in range(start,start+179,3):
                yy=base+37+int(3*math.cos(x*.073))
                d.line((x,yy,x+rng.randint(2,9),yy-2),fill=mix(col,rim,.41))
            for n in range(4):
                d.line([(a,b+18+n*13) for a,b in bank],fill=mix(col,rim,.76),width=2)
    elif family=="woodland":
        if style=="petals":
            return image
        for side in [0,1]:
            for layer in [0,1]:
                for _ in range(11-layer*3):
                    x=rng.randint(-16,116-layer*46)
                    if side:x=w-x
                    foot=rng.randrange(174,340); lean=rng.uniform(-.15,.11)
                    top=max(-18,foot-rng.randrange(125,280)); tone=[(152,166,144),(123,143,124)][layer]
                    width=2+layer
                    d.line((x,foot,x+lean*(foot-top),top),fill=tone,width=width)
                    for y in range(top+8,foot-12,rng.randrange(16,27)):
                        xx=x+lean*(foot-y);sgn=rng.choice([-1,1]); reach=rng.randrange(9,24)
                        d.line((xx-1,y,xx+width,y-1),fill=mix(tone,(218,215,185),.6))
                        d.line((xx,y,xx+sgn*reach,y-11),fill=tone)
                        for k in range(2,reach,4):
                            px=xx+sgn*k;py=y-k*11/reach
                            d.polygon([(px,py),(px+sgn*8,py-6),(px+sgn*4,py-1)],fill=tone)
                            d.polygon([(px,py),(px+sgn*7,py+4),(px+sgn*2,py+2)],fill=tone)
                        if y < foot-68 and rng.random()<.48:
                            for _ in range(8):
                                dx=rng.randint(-11,12);dy=rng.randint(-5,6)
                                a,b=xx+sgn*reach+dx,y-11+dy
                                d.polygon([(a,b),(a+sgn*5,b-3),(a+sgn*11,b-5),(a+sgn*6,b-1)],
                                          fill=mix(tone,(186,192,158),rng.uniform(.04,.32)))
    elif family=="snowland":
        for x in [10,75,w-128,w-38]:
            y=rng.randint(42,80);r=rng.randrange(39,73)
            d.polygon([(x-r,y+42),(x-5,y+4),(x,y),(x+r,y+47),(x+11,y+26),(x+3,y+12),(x-4,y+14)],fill="#c0c8c0")
            d.line([(x-r,y+42),(x-13,y+13),(x,y),(x+5,y+6)],fill="#e1e3d5",width=2)
    elif family=="wetland":
        for x in range(8,w-4,9):
            y=int(197+12*math.sin(x*.012))
            if math.cos(x*.046)>.3:
                d.line((x,y,x+11,y),fill="#c6cdb9")
    return image


def ground_detail(family, style, seed, variant):
    """Low relief at a scoured margin: sprites share the camp projection and contact shadow."""
    rng=random.Random(seed+variant*199)
    work=Workbench((96,48),(48,34),yaw=rng.uniform(-.28,.28))
    if style in DEPOSITS:
        return deposit_margin(work,style,rng,variant)
    if family=="grassland":
        for _ in range(28):
            x,y=rng.uniform(-17,12),rng.uniform(-6,6)
            h=rng.uniform(4,12);lean=rng.uniform(5,11)
            tip=(x+lean,y+1,h)
            work.face([(x-1,y,0),(x+2,y,h*.48),tip],rng.choice(["#969261","#787f58","#ac9e6b"]))
            if variant and rng.random()<.35:
                work.line([tip,(x+lean+3,y+1,h+1)],"#d2bd87",2)
    elif family=="desert":
        for j in range(2+variant):
            x,y=rng.randrange(-14,15),rng.randrange(-6,7)
            for _ in range(14):
                lean=rng.randrange(-8,13);h=rng.randrange(4,13)
                work.face([(x-1,y,0),(x+1,y,0),(x+lean,y+2,h)],rng.choice(["#998761","#bcab79","#7d785b"]))
    elif family=="coast":
        for _ in range(5+variant*2):
            x,y=rng.randrange(-21,18),rng.randrange(-8,7)
            shell=[(x,y,0)]+[(x+math.cos(a*.29)*5,y+math.sin(a*.29)*5,2) for a in range(11)]
            work.face(shell,"#c4bba1");work.line(shell[1:],"#989b89")
            for v in shell[2::3]:work.line([shell[0],v],"#e0d5b6")
    elif family=="volcanic":
        for _ in range(6+variant*2):
            x,y=rng.randrange(-20,20),rng.randrange(-8,8);r=rng.randrange(2,7)
            top=[(x-r,y,2),(x-1,y-3,r),(x+r,y-1,r-1),(x+2,y+3,2)]
            work.face([(a,b,0) for a,b,z in top],"#49474a")
            work.face(top,"#827369");work.line(top[:2],"#a18f79")
            work.line([(x,y,r),(x+2,y,r-1)],"#504a4b")
    elif family=="woodland":
        if variant==0:
            # Fern pinnae shorten towards the uncurling tip of each frond.
            for j in range(7):
                angle=j*math.tau/7+.27
                span=rng.randint(11,24)
                def frond(t):
                    return (math.cos(angle)*span*t,math.sin(angle)*span*t,3+13*math.sin(t*2.5))
                work.line([frond(k/8) for k in range(9)],"#8b9767")
                for k in range(1,8):
                    t=k/8; x,y,z=frond(t);reach=4.8*math.sin(t*2.8)
                    tip=frond(t+.10)
                    for side in [-1,1]:
                        pt=(tip[0]-side*reach*math.sin(angle),tip[1]+side*reach*math.cos(angle),z+1)
                        work.face([(x,y,z),pt,tip],"#82935f" if side<0 else "#627852")
        else:
            for j in range(5):
                angle=rng.uniform(-1.5,1.5);length=rng.randint(15,34)
                x,y=-12+j*2,3-j
                for k in range(4):
                    end=(x+math.cos(angle)*length/4,y+math.sin(angle)*length/4)
                    r=2.9-k*.63
                    work.face([(x,y-r,3),(end[0],end[1]-r*.78,1),(end[0],end[1]+r*.5,1),(x,y+r,2)],"#9b8765")
                    work.line([(x,y+r,1),(end[0],end[1]+r*.5,0)],"#645b47")
                    x,y=end;angle+=rng.uniform(-.45,.45)
    else:
        palettes={"highlands":("#716763","#b39b80"),"snowland":("#8e9d9c","#d8dacb"),
                  "ruins":("#767969","#aaa993"),"wetland":("#7f8370","#b4b297"),"caverns":("#737f75","#b3b6a0")}
        base,cap=[ImageColor.getrgb(k) for k in palettes[family]]
        for i in range(rng.randrange(4,8)):
            x,y=rng.uniform(-21,18),rng.uniform(-8,7)
            r=rng.uniform(3.5,9);rise=rng.uniform(1,4)
            if family=="caverns":
                # Pale shelf fungi spread in overlapping fans in the dark margins.
                if style=="mycelium":
                    rise+=3
                    work.line([(x,y,0),(x,y,rise)],"#a29e82",2)
                    outline=[(x,y,rise)]+[(x+math.cos(t*.33)*r,y+math.sin(t*.33)*r,rise+1) for t in range(10)]
                    work.face(outline,mix(cap,(165,137,109),rng.uniform(.3,.7)))
                    work.line(outline[1:],cap)
                    continue
                work.face([(x-r*.4,y,0),(x+r*.5,y+1,0),(x+r,y-2,r*1.6)],cap)
                work.face([(x+r*.5,y+1,0),(x+r,y,2),(x+r,y-2,r*1.6)],base)
                continue
            shape=[(-r,-r*.54),(r*.65,-r*.64),(r,.12*r),(.34*r,.49*r),(-r*.74,r*.44)]
            if family=="ruins":
                shape=[(-r,-.56*r),(.92*r,-.56*r),(.92*r,r*.21),(.63*r,r*.55),(-r,r*.55)]
            face=[(x+a,y+b,rise) for a,b in shape]
            work.face([(x+a,y+b,0) for a,b in shape],base)
            work.face(face,mix(base,cap,rng.uniform(.34,.74)))
            work.line(face[:2],cap)
            if family=="ruins" and i%2==0:
                work.line([(x-r*.7,y,rise),(x,y,rise),(x,y-r*.39,rise)],"#a6a384")
    return work.sprite()
