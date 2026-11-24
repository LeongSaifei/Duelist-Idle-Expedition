"""Rasterize the reed ferry's scenery from geometry, yarn curves and sediment layers."""
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw
from battle_escarpments import escarpment

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = Path("assets/backgrounds/frames/map_themes/marsh_ferry")
CATALOG = ROOT / "assets/backgrounds/metadata/map_themes/marsh_ferry.json"
INK, WOOD, HONEY, FLAX = "#453e32", "#796247", "#ac9168", "#d0bd90"
TAU = math.tau


def mix(a, b, t):
    return tuple(round(x + (y-x)*max(0, min(1, t))) for x, y in zip(a, b))


def blank(w, h):
    return Image.new("RGBA", (w, h))


class Workbench:
    """One parallel projection for poles, woven traps, lamps and their footings."""
    def __init__(self, size, origin, yaw=0):
        self.image = blank(*size)
        self.draw = ImageDraw.Draw(self.image)
        self.shadow = blank(*size)
        self.shade = ImageDraw.Draw(self.shadow)
        self.origin = origin
        self.cos, self.sin = math.cos(yaw), math.sin(yaw)

    def point(self, x, y, z):
        return (round(self.origin[0]+x*self.cos-y*self.sin),
                round(self.origin[1]+.58*(x*self.sin+y*self.cos)-.81*z))

    def contact(self, x, y, z):
        px, py = self.point(x, y, 0)
        return round(px+.29*z), round(py+.18*z)

    def sprite(self):
        return Image.alpha_composite(self.shadow, self.image)

    def line(self, points, color, width=1):
        self.shade.line([self.contact(*p) for p in points], fill=(53,47,37,52), width=width)
        self.draw.line([self.point(*p) for p in points], fill=color, width=width)

    def face(self, points, color):
        self.shade.polygon([self.contact(*p) for p in points], fill=(53,47,37,52))
        self.draw.polygon([self.point(*p) for p in points], fill=color)

    def post(self, x, y, z, height, r):
        self.face([(x-r,y-r,z),(x+r,y-r,z),(x+r,y+r,z),(x-r,y+r,z)], HONEY)
        self.face([(x-r,y+r,z),(x+r,y+r,z),(x+r,y+r,z+height),(x-r,y+r,z+height)], WOOD)
        self.face([(x+r,y-r,z),(x+r,y+r,z),(x+r,y+r,z+height),(x+r,y-r,z+height)], INK)
        self.face([(x-r,y-r,z+height),(x+r,y-r,z+height),(x+r,y+r,z+height),(x-r,y+r,z+height)], FLAX)
        self.line([(x-r,y+r,z+2),(x-r,y+r,z+height-1)], HONEY)

    def wicker(self, x, y, length, radius):
        # Long conical eel creel lying on its side, with a dark, recessed throat.
        def ring(t, angle, scale=1):
            r=radius*(.46+.54*math.sin((.18+.74*t)*math.pi/2))*scale
            return (x+length*t+math.cos(angle)*r*.21,
                    y+t*length*.27+math.cos(angle)*r,
                    radius+math.sin(angle)*r)
        for i in range(24):
            a, b = TAU*i/24, TAU*(i+1)/24
            shade=(86,70,49) if math.sin(a)<0 else (146,121,81)
            self.face([ring(0,a),ring(1,a),ring(1,b),ring(0,b)], shade)
        for i in range(1,14):
            self.line([ring(i/14, math.pi*(j/20-.04)) for j in range(24)], HONEY if i%3 else WOOD)
        for i in range(9):
            angle=math.pi*(i/9-.22)
            self.line([ring(t/8,angle) for t in range(9)], "#b7a17b")
        self.face([ring(1,TAU*j/32) for j in range(32)], INK)
        self.line([ring(1,TAU*j/32) for j in range(33)], FLAX)
        self.line([ring(1,TAU*j/32,.67) for j in range(33)], "#806e53")


def net_rack():
    s=Workbench((140,96),(69,75),yaw=-.23)
    for x in [-42,42]:
        s.line([(x,-18,0),(x,0,58)], INK, 5)
        s.line([(x-1,-18,0),(x-1,0,58)], HONEY, 2)
        s.line([(x,-13,10),(x,13,10)],WOOD,3)
    def hem(u,v):
        sag=math.sin(math.pi*u)
        x=-40+80*u+v*2*math.sin(u*TAU)
        y=1+7*v**2+4*sag*v
        z=52-9*sag-v*(16+22*sag+7*math.sin(u*TAU-.6))
        return x,y,z
    # Indigo selvage, open diamond mesh and a weighted, scalloped lower edge.
    for v0,v1,color in [(0,.14,"#526968"),(.14,.21,"#82908a")]:
        s.face([hem(i/24,v0) for i in range(25)]+[hem(i/24,v1) for i in reversed(range(25))],color)
    for slope in [-.26,.26]:
        for k in range(-5,21):
            strand=[]
            for j in range(41):
                v=j/40
                u=k/15+v*slope
                if 0<=u<=1: strand.append(hem(u,v))
            if len(strand)>1:s.line(strand, "#62716a" if slope<0 else "#7e8878")
    # A spare length of indigo sailcloth hangs over one end of the rack.
    sail=[(-40,-1,56),(-22,-1,56),(-21,3,28),(-26,4,26),(-32,4,29),(-39,5,24)]
    s.face(sail,"#425650")
    s.face([(-35,0,54),(-31,0,54),(-29,4,28),(-33,4,29)],"#526860")
    s.line([(-39,4,29),(-32,3,34),(-26,3,31),(-22,3,33)],"#9aab95")
    for v,c in [(0,FLAX),(1,"#666e60")]:
        s.line([hem(i/40,v) for i in range(41)],c,2)
    for i in range(1,12):
        x,y=s.point(*hem(i/12,1))
        s.draw.ellipse((x-1,y,x+1,y+2), fill=INK)
        if i%2:
            x,y=s.point(*hem(i/12,0))
            s.draw.ellipse((x-2,y-1,x+2,y+1), fill="#c7a579")
    for x in [-42,42]:
        s.line([(x,12,0),(x,0,58)],INK,5)
        s.line([(x-1,12,1),(x-1,0,57)],HONEY,2)
        for z in [47,49,51]:
            s.line([(x-3,2,z),(x+2,2,z+1)],FLAX)
    s.line([(-49,0,56),(50,0,56)],WOOD,4)
    s.line([(-49,-1,58),(50,-1,58)],"#b39d78")
    for x in [-43,-41,-24,40,42]:
        s.line([(x,-2,58),(x+1,2,54)],FLAX)
    s.line([(41,4,47),(52,14,0)],WOOD)
    s.post(52,14,0,5,2)
    # A hand-line coiled beside the foot and a spare wicker trap.
    for i in range(3):
        s.line([(-36+(8-i*1.7)*math.cos(j*TAU/28),17+(5-i)*math.sin(j*TAU/28),1) for j in range(29)],HONEY)
    s.wicker(10,12,22,7)
    return s.sprite()


def rushes(s, x, y, count, seed, height):
    rng=random.Random(seed)
    for i in range(count):
        dx,dy=rng.uniform(-12,12),rng.uniform(-6,6)
        lean=dx*.63+rng.uniform(-5,6)
        h=height*rng.uniform(.42,1)
        a=(x+dx,y+dy,0)
        b=(x+dx+lean*.32,y+dy,h*.67)
        c=(x+dx+lean,y+dy,h)
        color=rng.choice(["#676c4f","#878663","#9a9670","#aa9f77"])
        s.face([a,(b[0]+1.4,b[1],b[2]),c,b],color)
        if i%4==0:
            s.line([b,c],color)
            s.line([c,(c[0]+1.6,c[1],h+4)],"#a48a5e",2)
            s.line([(c[0]-.6,c[1],h+2),(c[0]+.8,c[1],h+5)],FLAX)


def trap_bank():
    s=Workbench((100,70),(50,49),yaw=-.49)
    rushes(s,13,-9,32,21,34)
    s.wicker(-31,-9,36,10)
    s.wicker(-19,9,33,8)
    s.line([(-20,16,1),(-13,20,1),(3,17,1),(12,12,3)],"#b29a6e")
    return s.sprite()


def rock(s,x,y,r):
    rim=[(-1,0),(-.66,-.85),(.24,-1),(.89,-.46),(1,.25),(.42,.84),(-.49,.9)]
    base=[(x+a*r,y+b*r*.68,0) for a,b in rim]
    top=[(x+(a*.77-.06)*r,y+(b*.82-.06)*r*.68,r*(.32+.12*math.cos(i)))
         for i,(a,b) in enumerate(rim)]
    for i in [1,2,0,3,6,4,5]:
        j=(i+1)%len(rim)
        s.face([base[i],base[j],top[j],top[i]], ["#766f59","#605d50","#615e50","#5a594c","#666352","#77715b","#827c64"][i])
    s.face(top,"#96917b")
    s.face([top[0],top[1],top[2],(x,y,r*.42)],"#b0a991")
    s.line([top[6],top[5],top[4]],"#a29b83")


def bank(sedges):
    s=Workbench((88,58),(39,43))
    if sedges:rushes(s,-9,-7,32,43,40)
    rock(s,-8,1,17)
    rock(s,10,9,10)
    rock(s,24,2,6)
    return s.sprite()


def lamp():
    s=Workbench((27,46),(13,42))
    s.post(0,0,0,20,2)
    s.post(0,0,18,3,6)
    for x in [-4,4]:s.post(x,0,21,12,1)
    s.face([(-4,1,21),(4,1,21),(4,1,32),(-4,1,32)],"#d5b67d")
    s.line([(0,2,22),(0,2,32)],WOOD)
    s.line([(-4,2,26),(4,2,26)],HONEY)
    s.face([(-8,2,32),(0,-2,39),(8,2,32),(0,6,31)],"#625f4f")
    s.line([(-8,2,32),(0,-2,39)],"#a79f81")
    return s.sprite()


def backdrop():
    rng=random.Random(725)
    w,h=768,512
    im=Image.new("RGB",(w,h));d=ImageDraw.Draw(im)
    for y in range(h):
        color=mix((236,222,194),(177,193,178),min(1,y/h*1.10))
        d.line((0,y,w,y),fill=color)
    # A long horizontal cloud bank softens the dawn light above the distant flats.
    for i in range(185):
        x,y=rng.randrange(w),rng.randrange(18,142)
        length=rng.randint(14,85)
        field=math.sin(x*.016+y*.079)+.55*math.sin(x*.031-y*.09)
        if field>.42:
            d.line((x,y,x+length,y),fill=mix(im.getpixel((x,y)),(249,236,209),.24))
    for i in range(440):
        x,y=rng.randrange(w),rng.randrange(104,h)
        length=rng.randrange(2,30)
        d.line((x,y,x+length,y),fill=mix(im.getpixel((x,y)),(248,235,203),rng.uniform(.12,.42)))
    # A succession of ochre reed beds alternates with open channels. Individual
    # silhouettes fork at different lengths on each side of the river.
    for layer,(level,land,reed) in enumerate([(109,"#c6c9b6","#c4c7b0"),(139,"#b9c0ae","#b4bba5"),
                                               (192,"#acb6a0","#a6ad94"),(277,"#adb49b","#9ca48a"),
                                               (406,"#a7af94","#999e84")]):
        for side in [-1,1]:
            shore=rng.randint(130,326) if layer<4 else rng.randint(90,180)
            base=level+rng.randint(-16,16)
            lip,bank=[],[]
            phase=rng.random()*TAU
            for i in range(shore+1):
                x=i if side<0 else w-1-i
                envelope=(1-i/shore)**.75
                tuft=math.sin(i*.073+phase)*.45+.38*math.sin(i*.023-phase)
                crest=base-round(envelope*(5+12*tuft))
                lip.append((x,crest))
                bank.append((x,base+round(envelope*(7+layer*.9+3*math.sin(i*.021)))))
            d.polygon(lip+bank[::-1],fill=land)
            for i,(x,y) in enumerate(lip):
                group=(1-i/shore)**.55*max(0,math.sin(i*.067+phase)+.45*math.sin(i*.15))
                if group>.12 and rng.random()<.69:
                    height=max(1,rng.randrange(2,8)*group*(.8+layer*.17))
                    d.line((x,y+2,x+round(height*.32),y-height),fill=reed)
                    if height>5:d.line((x+1,y-height,x+3,y-height-2),fill=reed)
                if i%3==0:
                    bx,by=bank[i]
                    d.line((bx,by+2,bx+(1 if side<0 else -1)*rng.randrange(2,11),by+2),
                           fill=mix(im.getpixel((bx,min(h-1,by))), (229,224,197),.5))
            for i in range(48):
                x=rng.randrange(shore)
                y=base+rng.randrange(5,22)
                if side>0:x=w-1-x
                d.line((x,y,x+rng.randrange(3,26),y),fill="#d3d3bb")
    # Near reeds frame the bottom corners, in the same projection as the arena reeds.
    for side in [-1,1]:
        for i in range(125):
            u=rng.random()
            x=int(u**1.6*154)
            y=h+rng.randrange(-8,25)
            height=(1-u*.87)*rng.uniform(19,73)
            if side>0:x=w-1-x
            lean=height*(.14+.36*math.sin(i*1.21))
            tip=(x+round(lean),y-round(height))
            d.polygon([(x-2,y),(x+lean*.31,y-height*.58),tip,(x+2,y)], fill=rng.choice(["#aeb199","#b4b69c","#bbc0a8"]))
            if i%5==0:d.line([tip,(tip[0]+2,tip[1]-4)], fill="#aaa990",width=2)
    for x,y,span in [(126,103,6),(145,99,4),(161,109,4),(584,133,5)]:
        d.line([(x-span,y-2),(x-2,y-1),(x,y+1),(x+2,y-1),(x+span,y-2)],fill="#9da595")
    return im


def terrain():
    rng=random.Random(125)
    atlas=Image.new("RGB",(256,256))
    palettes=[((88,68,48),(149,124,88)),((107,95,74),(156,143,108)),
              ((94,94,71),(139,140,103)),((77,100,95),(129,148,133))]
    for row,(dark,light) in enumerate(palettes):
        for variant in range(4):
            tile=Image.new("RGB",(64,64));d=ImageDraw.Draw(tile)
            for y in range(64):
                for x in range(64):
                    a,b=x*TAU/64,y*TAU/64
                    grain=.52+.13*math.sin(a+variant+math.sin(b))+.09*math.cos(2*b-a)+rng.uniform(-.055,.055)
                    if row==0:grain+=.12*math.sin(8*b+1.2*math.sin(a))
                    tile.putpixel((x,y),mix(dark,light,grain))
            for i in range(72):
                x,y=rng.randrange(64),rng.randrange(64)
                c=mix(dark,light,rng.uniform(.24,.79))
                d.line((x,y,x+rng.randint(2,11) if row in [0,3] else x+rng.randrange(1,4),y),fill=c)
            atlas.paste(tile,(64*variant,64*row))
    return atlas


def strata():
    rng=random.Random(611)
    w,h=512,160
    im=Image.new("RGB",(w,h));d=ImageDraw.Draw(im)
    lines=[[(j+1)*16+4*math.sin(x*.017+j*.8)+2*math.cos(x*.043+j) for x in range(w)] for j in range(10)]
    for y in range(h):
        for x in range(w):
            layer=next((j for j,line in enumerate(lines) if y<line[x]),9)
            inset=lines[layer][x]-y
            shade=.4+.17*math.sin(x*.035+layer)+.15*math.cos(layer*3)+rng.uniform(-.10,.10)
            if inset<2:shade+=.29
            if inset>13:shade-=.23
            a,b=((70,62,45),(133,120,79)) if layer<2 else ((69,68,61),(148,141,119))
            im.putpixel((x,y),mix(a,b,shade))
    for j,line in enumerate(lines[:-1]):
        for x in range(rng.randrange(12),w,27+j%4*6):
            y=int(line[x]);dx=rng.randrange(3,9)
            d.line([(x,y-1),(x+dx,y-6),(x+dx-1,y-9),(x+dx+3,y-14)],fill="#57564b")
            d.line((x+dx+1,y-6,x+dx+3,y-9),fill="#99947e")
    # Fine roots break through the upper peat. Their forks stop above the shale.
    for start in range(4,w,9):
        x=start+rng.randrange(-3,3)
        strand=[(x,1)]
        for y in range(4,rng.randrange(13,30),3):
            strand.append((strand[-1][0]+rng.randrange(-2,3),y))
        d.line(strand,fill="#544d3e",width=2)
        d.line([(xx-1,yy) for xx,yy in strand[:-1]],fill="#a79a75")
        xx,yy=strand[len(strand)//2]
        d.line([(xx,yy),(xx+3,yy+2),(xx+5,yy+7)],fill="#8c8262")
    return im


def mist():
    im=blank(192,72)
    for y in range(im.height):
        for x in range(im.width):
            wave=math.sin(x*.08)*.06+math.cos(x*.15)*.035
            r=((x-96)/96)**2+((y-40)/24+wave)**2
            im.putpixel((x,y),(221,219,194,round(118*max(0,1-r)**2)))
    return im


def main():
    folder=ROOT/OUTPUT
    folder.mkdir(parents=True,exist_ok=True)
    entries={}
    def register(name,file,box,anchor=(0,0)):
        x,y,w,h=box
        entries["ferry/"+name]={"atlas":str(OUTPUT/file),"region":[x,y,w,h],"size":[w,h],"anchor":list(anchor)}
    atlas=blank(256,192)
    pebble=Workbench((20,12),(10,8));rock(pebble,0,0,8)
    for name,sprite,x,y,anchor in [
        ("net_rack",net_rack(),0,0,(69,75)),("wicker_traps",trap_bank(),144,0,(50,49)),
        ("rush_shelf",bank(True),0,100,(39,43)),("stone_shelf",bank(False),90,100,(39,43)),
        ("lamp",lamp(),185,90,(13,42)),("pebble",pebble.sprite(),218,100,(10,8))]:
        atlas.paste(sprite,(x,y))
        register(name,"gear.png",(x,y,*sprite.size),anchor)
    atlas.save(folder/"gear.png")
    terrain().save(folder/"materials.png")
    for row,kind in enumerate(["cedar","earth","moss","water"]):
        for i in range(4):register(f"{kind}_{i:02}","materials.png",(i*64,row*64,64,64))
    shale = strata()
    cut = escarpment(shale, "reed", "#766852", "#aa9a74", "#968969", 611)
    for name,image in [("backwater",backdrop()),("strata",shale),("escarpment",cut),("mist",mist())]:
        file=name+".png"
        image.save(folder/file)
        register(name,file,(0,0,*image.size))
    CATALOG.write_text(json.dumps({"generator":"tools/backgrounds/build_marsh_ferry.py","assets":entries},indent=2)+"\n")


if __name__=="__main__":
    main()
