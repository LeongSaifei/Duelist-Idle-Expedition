"""Build the expedition arenas from pixel geometry. Coordinates use the ferry's camera."""
import json
import math
import random
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageColor, ImageDraw

import battle_crossing_art as crossings
from battle_valleys import lotus_oxlakes, chalk_benches, mulberry_vale, tea_hills, icefall_basin, firing_hills
from battle_escarpments import escarpment
from battle_landforms import ground, section, bank_strip, distant_landforms, ground_detail
from build_marsh_ferry import ROOT, Workbench, blank, mix
from battle_horizons import (dune_sea, sea_stacks, caldera_rim, rolling_downs,
                             salt_mesas, shingle_spit, glass_escarpment, cut_fields)

OUT = Path("assets/battle/map_themes/frames/fieldwork")
CATALOG = ROOT / "assets/battle/map_themes/fieldwork.json"
TAU = math.tau


@dataclass(frozen=True)
class Biome:
    ground: str
    horizon: str
    bed: str
    light: str
    accent: str
    sky: str


# Colours describe the local rock and reflected light, shared by the island and vista.
BIOMES = {
    "spring_shrine": Biome("petals", "orchard", "#817c69", "#b6b19a", "#c99c9e", "#e4d9c8"),
    "summer_grove": Biome("bamboo", "bamboo", "#666e54", "#a6a889", "#8d9b63", "#d2dbbe"),
    "river_sanctuary": Biome("alluvium", "delta", "#647872", "#aab7a0", "#78a59e", "#d4dbcc"),
    "moonlit_shrine": Biome("orbit", "observatory", "#474e61", "#91969b", "#b7a06c", "#bdced2"),
    "frost_forest": Biome("needles", "conifers", "#71827f", "#c0c4af", "#9eafb1", "#d7dfd6"),
    "basalt_rift": Biome("columns", "mesas", "#514f55", "#89817b", "#ba8062", "#d9c4ad"),
    "snow_pass": Biome("drifts", "alpine", "#8a999e", "#d4d6c7", "#a77d5c", "#dfe5df"),
    "fungal_karst": Biome("mycelium", "karst", "#606c62", "#9aa391", "#c29476", "#c4cec3"),
    "crystal_depths": Biome("cleavage", "geodes", "#556a77", "#9aafaf", "#8fc4c0", "#b7cbd0"),
    "winter_shrine": Biome("rakes", "foothills", "#929589", "#cccbb4", "#8e9e9b", "#e4e4d6"),
    "mist_valley": Biome("scree", "pillars", "#77847c", "#b0b3a0", "#a38d70", "#d9ded1"),
    "autumn_court": Biome("planks", "terraces", "#7d6854", "#b09775", "#ba8357", "#e5d2b6"),
    "overgrown": Biome("roots", "ruins", "#64725e", "#a5aa86", "#8fa476", "#d5d8bc"),
    "ashen_fortress": Biome("brick", "ramparts", "#70645e", "#a59280", "#b78c68", "#d7ccc0"),
    "shrine": Biome("flags", "ridge", "#797b73", "#b0ab98", "#a29168", "#dedbc7"),
    "crescent_dunes": Biome("sand", "dune_sea", "#998160", "#d3bd91", "#b58c68", "#e7d8b9"),
    "tide_pools": Biome("reef", "sea_stacks", "#657d79", "#a9afa0", "#bca58b", "#c8d9d7"),
    "wind_steppe": Biome("fescue", "rolling_downs", "#707454", "#b3af76", "#cab582", "#d6d9c9"),
    "cinder_caldera": Biome("ropes", "caldera_rim", "#504c50", "#938278", "#b67a59", "#cfc1b5"),
    "salt_pan": Biome("halite", "salt_mesas", "#91938a", "#d9d0b6", "#c7c4a9", "#d6d8c6"),
    "shingle_inlet": Biome("shingle", "shingle_spit", "#596c70", "#a5ac9e", "#b69b80", "#ccd6c9"),
    "obsidian_flow": Biome("glass", "glass_escarpment", "#424750", "#80898a", "#89969e", "#c1c6bf"),
    "hay_meadow": Biome("stubble", "cut_fields", "#7b7658", "#b8ad7c", "#ccb888", "#d3d6bc"),
    "lotus_backwater": Biome("silt", "lotus_oxlakes", "#67766a", "#a2aa8b", "#b19d8f", "#d7dbca"),
    "fossil_quarry": Biome("shell_bed", "chalk_benches", "#888779", "#c4bda4", "#ac9b7d", "#dbdace"),
    "paper_yard": Biome("cane_mat", "mulberry_vale", "#867b60", "#b4aa85", "#c7c0a5", "#d9dcc6"),
    "tea_terraces": Biome("tea_loam", "tea_hills", "#726e54", "#ada684", "#8d9a70", "#d5dcc9"),
    "glacial_cirque": Biome("blue_ice", "icefall_basin", "#6d8e9c", "#bdcccd", "#98b9c3", "#d8e1df"),
    "kiln_yard": Biome("chamotte", "firing_hills", "#826554", "#ad9681", "#b18b72", "#d9caba"),
}


def rgb(c):
    return ImageColor.getrgb(c) if isinstance(c, str) else c


def tint(c, strength):
    return mix(rgb(c), (236, 226, 197) if strength > 0 else (39, 43, 44), abs(strength))


def ring(x, y, z, rx, ry, n=12):
    return [(x+rx*math.cos(TAU*i/n), y+ry*math.sin(TAU*i/n), z) for i in range(n)]


def vessel(s, x, y, profile, color, sides=12, aspect=.83):
    """Turn a profile into faceted stone, ceramic or metal with a directional key."""
    rings = [ring(x, y, z, r, r*aspect, sides) for z, r in profile]
    for low, high in zip(rings, rings[1:]):
        for i in sorted(range(sides), key=lambda j: s.point(*low[j])[1]):
            j = (i+1) % sides
            light = -.26*math.cos(TAU*(i+.5)/sides)-.14*math.sin(TAU*(i+.5)/sides)
            s.face([low[i], low[j], high[j], high[i]], tint(color, light))
    s.face(rings[-1], tint(color, .32))
    return rings[-1]


def block(s, x, y, z, w, d, h, color):
    base = [(x-w/2,y-d/2,z),(x+w/2,y-d/2,z),(x+w/2,y+d/2,z),(x-w/2,y+d/2,z)]
    top = [(a,b,c+h) for a,b,c in base]
    for i in (1,2):
        j=(i+1)%4
        s.face([base[i],base[j],top[j],top[i]], tint(color, [-.22,-.35,-.10,.06][i]))
    s.face(top, tint(color,.23))
    s.line([top[3],top[0],top[1]],tint(color,.44))


def wheel(s,x,y,z,r,metal=False,phase=0):
    edge = "#a6936f" if metal else "#957652"
    for depth in [-2,2]:
        pts=[(x+r*math.cos(TAU*i/36),y+depth,z+r*math.sin(TAU*i/36)) for i in range(37)]
        for i in range(10):
            a=TAU*(i+phase)/10
            tip=(x+r*math.cos(a),y+depth,z+r*math.sin(a))
            s.line([(x,y+depth,z),tip],tint(edge,.12),2)
            if not metal:s.line([tip,(tip[0],y+depth+8,tip[2])],tint(edge,-.38),4)
        s.line(pts,tint(edge,-.52),4)
        s.line(pts,tint(edge,.22),2)
    s.line([(x,y-5,z),(x,y+8,z)],"#d0b78a",4)


def crystal(s,x,y,h,r,color,lean=0):
    low=ring(x,y,0,r*.85,r*.72,6)
    high=ring(x+lean,y,h*.73,r,r*.72,6)
    for i in [4,5,3,0,2,1]:
        j=(i+1)%6
        shade=[-.26,.04,.24,.48,-.19,-.34][i]
        s.face([low[i],low[j],high[j],high[i]],tint(color,shade))
        s.face([high[i],high[j],(x+lean*.8,y-1,h)],tint(color,shade+.18))


def masonry(s,x,y,n,c):
    for row in range(n):
        for j in range(3 if row%2==0 else 2):
            block(s,x+(j-(1 if row%2==0 else .5))*9,y,row*5,8,11,5,tint(c,.08*((j+row)%3)))


def verge(s, b, seed, spread=1):
    """Broken turf, rock shelves and foliage sharing the object's projected footprint."""
    rng=random.Random(seed)
    floor=b.ground
    for i in range(58):
        u=rng.uniform(-1,1)
        x,y=u*34*spread,rng.uniform(-11,11)*(1-u*u)**.5
        r=rng.uniform(2,8)
        color=tint(mix(rgb(b.bed),rgb(b.light),rng.random()*.52),rng.uniform(-.17,.07))
        s.face([(x-r,y,0),(x-r*.5,y-r*.6,0),(x+r*.7,y-r*.4,0),(x+r,y,0),(x,y+r*.5,0)],color)
    for j in range(12):
        x,y=rng.uniform(-27,28)*spread,rng.uniform(-7,8)
        r=rng.uniform(2,6)
        if floor in ["columns","cleavage","scree","orbit","drifts","flags","alluvium","brick","sand","reef","ropes","halite","shingle","glass","shell_bed","blue_ice","chamotte","cane_mat"]:
            if floor=="cleavage" and j%4==0:
                crystal(s,x,y,r*1.7,r*.65,b.accent,-1)
            else:
                vessel(s,x,y,[(0,r),(r*.38,r*.92),(r*.7,r*.56)],tint(b.bed,rng.uniform(-.2,.12)),6)
            if floor=="drifts":s.line([(x-r*.5,y,r*.72),(x+r*.4,y-1,r*.72)],"#d0d3c9")
        elif floor=="mycelium":
            for k in range(3):
                xx=x+k*2;h=rng.uniform(1,6)
                s.line([(xx,y,0),(xx,y,h)],"#b5b395")
                vessel(s,xx,y,[(h,2),(h+1,2.3),(h+2,.8)],tint(b.accent,-.12),7)
        else:
            for k in range(7):
                dx=rng.uniform(-4,4);h=rng.uniform(3,10)
                tip=(x+dx*1.8,y+rng.uniform(-2,2),h)
                stem=tint(mix(rgb(b.bed),(117,125,83),.48),rng.uniform(-.29,.21))
                s.face([(x+dx*.3,y,0),(x+dx*.7+1,y,h*.62),tip],stem)
    return s


def landmark(theme, satellite=False, phase=0):
    b=BIOMES[theme]
    s=Workbench((132,88),(61,64),yaw=.28)
    rng=random.Random(832)
    verge(s,b,seed=453 if satellite else 819,spread=.63 if satellite else 1.0)
    stone,wood,bronze=b.bed,"#8e7253","#a48f66"
    if theme=="spring_shrine":
        # Split stone lantern: tiered hexagonal cap and pierced firebox.
        for x,y,h in ([(-13,-2,1),(15,5,.68)] if not satellite else [(0,0,.77)]):
            vessel(s,x,y,[(0,13*h),(4*h,13*h),(7*h,7*h),(24*h,5*h),(27*h,12*h)],stone,8)
            block(s,x,y,27*h,16*h,13*h,11*h,"#806e5c")
            block(s,x,y+6*h,29*h,7*h,2,6*h,"#dfc495")
            vessel(s,x,y,[(38*h,15*h),(40*h,15*h),(47*h,4*h),(52*h,2*h)],stone,8)
        for i in range(24):
            x,y=rng.randrange(-21,25),rng.randrange(5,17)
            s.line([(x,y,0),(x+2,y+1,0)],b.accent)
    elif theme=="summer_grove":
        if not satellite:
            for x in [-14,14]:s.post(x,0,0,22,3)
            wheel(s,0,1,23,21,phase=phase)
            block(s,0,12,0,41,6,3,wood)
        else:
            for i in range(7):
                h=12+(i*13)%24
                for z in range(0,h,8):vessel(s,i*3-9,i%3,[(z,2),(min(z+8,h),2)],"#839066",6)
                s.line([(i*3-9,0,h*.6),(i*3-3,0,h*.8)],"#879467")
    elif theme=="river_sanctuary":
        if not satellite:
            for i in range(4):block(s,0,-i*6,i*3,47-i*3,8,4,stone)
            for x in [-18,18]:masonry(s,x,-14,3,stone)
            for x in range(-12,15,4):s.post(x,-13,8,18,1)
            block(s,0,-13,25,41,5,4,wood)
            wheel(s,0,-13,32,8,True)
        else:
            vessel(s,0,0,[(0,10),(3,13),(8,17),(11,17)],stone)
            s.face(ring(0,0,11,13,10),b.accent)
            s.line([(-9,0,12),(0,-3,12),(7,-2,12)],"#cad0b9")
    elif theme=="moonlit_shrine":
        vessel(s,0,0,[(0,20),(3,20),(6,15),(8,15)],stone)
        if satellite:
            for r in [6,10,13]:s.line(ring(0,0,9,r,r,18)+[ring(0,0,9,r,r,18)[0]],bronze)
            s.face([(0,-2,9),(0,-2,24),(8,1,9)],bronze)
        else:
            vessel(s,0,0,[(8,7),(12,4),(21,4)],bronze)
            for tilt in [-.85,.85,.08+TAU*phase]:
                pts=[(18*math.cos(a)*math.cos(tilt),18*math.cos(a)*math.sin(tilt),33+18*math.sin(a)) for a in np.linspace(0,TAU,65)]
                s.line(pts,"#554e44",3);s.line(pts,"#cbb585",1)
            vessel(s,0,0,[(27,2),(31,6),(36,4),(38,1)],"#8caaac")
    elif theme=="frost_forest":
        # Felled logs have split bark, visible end grain, and a dusting on the top.
        for x,y,z,l in ([(-20,-9,0,42),(-22,1,0,40),(-18,-4,7,35)] if not satellite else [(-10,0,0,22)]):
            p=[(x,y+6*math.cos(a),z+6+6*math.sin(a)) for a in np.linspace(0,TAU,13)]
            q=[(a+l,b,c) for a,b,c in p]
            for i in range(12):s.face([p[i],q[i],q[i+1],p[i+1]],tint(wood,(p[i][2]-z-6)/18))
            s.face(q,"#c4b48e");s.line(q,"#796850")
            for radius in [2,4]:
                s.line([(x+l,y+radius*math.cos(a),z+6+radius*math.sin(a)) for a in np.linspace(.4,5.8,14)],"#937b5c")
            for dz in [3,6,8]:
                s.line([(x+3,y+5,z+dz),(x+l*.4,y+6,z+dz+1),(x+l-4,y+5,z+dz)],tint(wood,-.24))
            for dy in [-2,1,3]:s.line([(x,y+dy,z+12),(x+l-3,y+dy,z+12)],"#bac6bd")
        if not satellite:
            for x in [-23,20]:s.post(x,5,0,14,2)
            s.line([(-3,2,12),(3,2,33)],wood,3)
            s.face([(-1,2,25),(6,2,29),(11,2,26),(8,2,21)],"#718482")
    elif theme=="basalt_rift":
        for x,y,h,r in ([(-14,-4,33,9),(0,-8,45,10),(14,-3,28,9),(-4,5,20,9),(10,9,11,8)] if not satellite else [(-7,0,9,10),(7,-2,16,7)]):
            vessel(s,x,y,[(0,r+2),(3,r),(h,r)],stone,6)
            for k in range(6):
                z=rng.uniform(2,h-2);dx=rng.uniform(-.55,.55)*r
                s.line([(x+dx-1,y+.72*r,z),(x+dx,y+.78*r,z+2),(x+dx+2,y+.68*r,z+3)],tint(stone,-.24))
            for j in range(4):
                dx,dy=rng.uniform(-.54,.40)*r,rng.uniform(-.46,.34)*r
                s.line([(x+dx,y+dy,h+.3),(x+dx+3,y+dy+1,h+.3)],tint(stone,.43))
            s.line([(x-r*.4,y+r*.8,2),(x-r*.4,y+r*.8,h-1)],tint(stone,.24))
            if h>25:s.line([(x+2,y+r,2),(x+1,y+r,11),(x+3,y+r,15)],b.accent)
    elif theme=="snow_pass":
        if satellite:
            for z,r,dx in [(0,13,0),(7,10,-1),(13,7,1),(19,4,0)]:vessel(s,dx,0,[(z,r),(z+3,r+1),(z+6,r-2)],stone,7)
        else:
            for y in [-9,9]:
                s.line([(-24,y,8),(-18,y,2),(17,y,2),(25,y,8)],tint(wood,-.32),3)
                for x in [-14,15]:s.post(x,y,2,5,2)
            for y in [-7,-3,1,5,9]:block(s,0,y,7,39,3,2,wood)
            block(s,-2,0,10,24,15,11,"#9e8c71")
            for x in [-10,6]:s.line([(x,-7,18),(x,-7,22),(x,8,22),(x,8,10)],"#d0c4a4",2)
            s.post(16,-7,8,30,1);s.face([(16,-7,38),(29,-6,35),(17,-7,31)],b.accent)
    elif theme=="fungal_karst":
        for x,y,h,r in ([(-16,-6,25,13),(3,-7,42,22),(17,5,19,12),(-9,9,12,8)] if not satellite else [(-7,0,12,9),(5,1,20,12)]):
            vessel(s,x,y,[(0,r*.32),(3,r*.42),(h,r*.15)],"#b2a791",9)
            vessel(s,x,y,[(h-4,r*.57),(h-2,r),(h,r),(h+4,r*.75),(h+6,r*.24)],b.accent,18)
            for i in range(9):
                a=TAU*i/9
                s.line([(x+r*.47*math.cos(a),y+r*.36*math.sin(a),h+5),(x+r*.78*math.cos(a),y+r*.6*math.sin(a),h+2)],"#d0b396")
    elif theme=="crystal_depths":
        for x,y,h,r,dx in ([(-14,-3,26,8,-7),(0,-5,46,11,5),(14,1,33,8,9),(-5,8,17,6,-4)] if not satellite else [(-6,0,13,6,-4),(4,1,22,7,3)]):
            crystal(s,x,y,h,r,b.accent,dx)
    elif theme=="winter_shrine":
        if not satellite:
            for i in range(12):
                a=TAU*i/12
                block(s,14*math.cos(a),11*math.sin(a),0,9,8,8,stone)
            for x in [-19,19]:s.post(x,-2,0,35,3)
            block(s,0,-2,31,45,5,5,wood)
            for x in range(-5,7,2):s.line([(x,-1,30),(x,-1,37)],"#c2ae8b",2)
            s.line([(0,0,33),(0,0,8)],"#d2c3a0")
        else:vessel(s,0,0,[(0,13),(4,12),(8,6),(12,5),(15,8),(18,5),(24,2)],stone,8)
    elif theme=="mist_valley":
        if not satellite:
            for x in [-15,16]:s.post(x,0,0,19,3)
            block(s,0,0,15,39,6,5,wood)
            for x in range(-9,10,2):s.line([(x,-3,21),(x,4,18),(x,4,11)],"#bfa780",2)
            wheel(s,18,1,17,12,True)
            s.line([(-4,2,16),(-7,8,3),(-20,12,0)],"#b5a27e",2)
        else:
            for r in range(6,14,2):s.line(ring(0,0,2,r,r*.8,22)+[(r,0,2)],"#b69b74",2)
    elif theme=="autumn_court":
        for x,y,r in ([(0,0,18)] if not satellite else [(-7,0,8),(7,-3,7)]):
            if not satellite:
                for leg in [-12,12]:s.post(leg,0,0,21,3)
            z=22 if not satellite else 9
            pts=[(x+r*math.cos(a),y,z+r*math.sin(a)) for a in np.linspace(0,TAU,49)]
            s.face(pts,"#b09870");s.line(pts,"#715c47",3)
            for frac in [.76,.51,.24]:
                s.line([(x+r*frac*math.cos(a),y+1,z+r*frac*math.sin(a)) for a in np.linspace(0,TAU,49)],"#8b6b50",2)
            s.line([(x-2,y+1,z-1),(x+6,y+4,z+3)],"#b16248",2)
    elif theme=="overgrown":
        for x in [-17,16] if not satellite else [0]:
            masonry(s,x,0,5 if x<0 else 3,stone)
            if x<0:block(s,x+4,0,25,27,12,5,stone)
            for k in range(8):
                a=x+rng.randrange(-9,9)
                s.line([(a,3,21 if x<0 else 13),(a+3,6,11),(a-1,6,6),(a+2,10,1),(a+9,13,0)],tint(b.accent,rng.uniform(-.3,.15)),2)
    elif theme=="ashen_fortress":
        if not satellite:
            for y in [-7,7]:
                block(s,0,y,4,43,4,4,wood)
                s.line([(-16,y,8),(-2,y,28),(14,y,8)],wood,4)
            s.line([(-19,0,8),(20,0,37)],wood,5)
            vessel(s,18,0,[(34,6),(37,8),(39,8)],"#756b58")
            wheel(s,-13,8,6,6);wheel(s,14,8,6,6)
        else:masonry(s,0,0,3,stone)
    elif theme=="crescent_dunes":
        if satellite:
            for x,y,h in [(-10,2,12),(6,1,23),(15,4,9)]:
                vessel(s,x,y,[(0,8),(h*.32,5),(h*.63,9),(h,4)],b.accent,7)
        else:
            # Wind-cut arch in cross-bedded sandstone, with a clear opening.
            def contour(t, outer, depth):
                a=math.pi*t
                r=27 if outer else 16
                return (r*math.cos(a)+4*math.sin(2*a),depth, max(0,(r+8*outer)*math.sin(a)))
            for i in range(18):
                a,c=i/18,(i+1)/18
                top=[contour(a,1,-6),contour(c,1,-6),contour(c,1,6),contour(a,1,6)]
                face=[top[3],top[2],contour(c,0,6),contour(a,0,6)]
                s.face(top,tint(b.light,.10+.13*math.cos(math.pi*c)))
                s.face(face,tint(b.accent,-.12+.13*math.cos(math.pi*c)))
                s.line(face[2:],tint(b.bed,-.22))
                vein=[tuple(.6*a+.4*z for a,z in zip(u,v)) for u,v in zip(face[:2],face[2:][::-1])]
                s.line(vein,tint(b.light,-.08))
    elif theme=="tide_pools":
        if satellite:
            # A fan of limpets and barnacles on an exposed ledge.
            vessel(s,0,0,[(0,20),(4,21),(7,15)],b.bed,8,.54)
            for j in range(11):
                x,y=rng.uniform(-12,12),rng.uniform(-4,4)
                cap=vessel(s,x,y,[(7,3.4),(11,2.0)],"#bcb5a0",6)
                s.face([(x+(a-x)*.56,y+(b-y)*.56,z) for a,b,z in cap],"#696f67")
        else:
            # Bleached ribs recur along a receding spine, embedded at both ends.
            for j in range(8):
                x=-25+7*j
                height=12+16*math.sin((j+.7)*math.pi/9)
                vessel(s,x,-1,[(0,4),(4,5),(7,3)],"#b6ae92",7)
                for side in (-1,1):
                    rib=[(x+4*t,side*(3+14*math.sin(t*1.67)),3+height*math.sin(t*2.25)) for t in np.linspace(0,1,9)]
                    s.line(rib,"#797869",4)
                    s.line([(a-1,b,c+1) for a,b,c in rib],"#d4cbb0",2)
    elif theme=="wind_steppe":
        if satellite:
            # Long seed heads bow beyond the mound, reducing its apparent weight.
            for _ in range(34):
                x,y=rng.uniform(-15,14),rng.uniform(-6,5)
                h=rng.uniform(10,28);reach=rng.uniform(7,17)
                tip=(x+reach,y+2,h)
                s.line([(x,y,0),(x+reach*.27,y,h*.67),tip],"#878156")
                s.line([tip,(x+reach+4,y+2,h-1)],"#cbb884",2)
        else:
            # A route marker tied with faded strips of linen. Static stone and
            # moving cloth share the same footing, projection and cast shadow.
            for x,y,z,r in [(-4,0,0,15),(-5,0,5,12),(-3,0,10,9)]:
                vessel(s,x,y,[(z,r),(z+3,r*.94),(z+5,r*.67)],"#888479",7)
            s.line([(-4,0,13),(-5,0,40),(-3,0,52)],"#69614b",3)
            for height,length,pigment in [(36,18,"#a07c66"),(46,26,"#aeb8a5"),(51,31,"#d1c397")]:
                edge=[]
                for j in range(17):
                    t=j/16
                    wave=math.sin(t*6.8-phase*TAU)
                    edge.append((-4+length*t,1+t*2,height+t*(wave*3.2-5)))
                lower=[(x,y,z-3.7*(1-i/18)) for i,(x,y,z) in enumerate(edge)]
                s.face(edge+lower[::-1],pigment)
                s.line(edge,tint(pigment,.29))
    elif theme=="cinder_caldera":
        for x,y,r,h in ([(-11,-4,18,30),(12,5,11,13)] if not satellite else [(-6,1,12,9),(9,4,6,6)]):
            lip=vessel(s,x,y,[(0,r*1.3),(h*.26,r),(h*.56,r*.64),(h*.86,r*.67),(h,r*.53)],b.bed,9)
            s.face([(x+(a-x)*.77,y+(v-y)*.77,z) for a,v,z in lip],"#39393b")
            s.line(lip[1:5],"#b18c66",2)
            for k in range(5):
                a=k*.61
                s.line([(x+r*math.cos(a)*f,y+r*math.sin(a)*f,z*h) for f,z in [(.54,.88),(.65,.61),(.84,.38),(1.19,.10)]],tint(b.accent,-.32))
    elif theme=="salt_pan":
        # Halite steps have square growth faces and shallow recessed hopper centres.
        for x,y,z,w in ([(-15,-4,0,23),(-14,-5,8,16),(6,-6,0,24),(7,-6,10,16),
                         (8,-6,18,10),(0,7,0,16),(19,6,0,12)] if not satellite else [(-7,0,0,13),(4,6,0,10)]):
            height=w*.39
            block(s,x,y,z,w,w*.88,height,"#aaa999")
            for inset in (1,3):
                width=w-2*inset
                if width<3:continue
                lip=[(x+u*width/2,y+v*width*.43,z+height) for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]]
                s.line(lip+[lip[0]],"#e0d8bc" if inset==1 else "#a6a99b")
    elif theme=="shingle_inlet":
        if satellite:
            for x,y,h in [(-12,2,7),(2,0,12),(13,5,6)]:
                s.line([(x-6,y,0),(x,y,h),(x+4,y-2,h+2)],"#a99f89",3)
        else:
            # Run aground: a missing bow leaves the rising ribs and keel visible.
            ribs=[]
            for j in range(9):
                x=-27+j*6
                breadth=5+8*math.sin(j*math.pi/9)
                h=8+abs(j-4)*1.7
                rib=[(x,-breadth,h+2),(x,-breadth*.7,4),(x,0,2),(x,breadth*.6,5),(x,breadth,h)]
                s.line(rib,"#625d50",4)
                s.line([(a-1,b,c+1) for a,b,c in rib],"#b2a58a",2)
                ribs.append(rib)
            for idx in (0,1,3,4):
                edge=[r[idx] for r in ribs[:(9 if idx<2 else 6)]]
                s.line(edge,"#746954",4)
                s.line([(x,y,z+2) for x,y,z in edge],"#a99b7d",1)
    elif theme=="obsidian_flow":
        for x,y,h,w in ([(-14,-4,31,14),(0,-6,49,17),(14,4,24,12),(-10,9,15,10)]
                        if not satellite else [(-8,0,15,10),(4,4,22,8),(14,4,9,6)]):
            heel=(x-w,y+3,0); toe=(x+w,y+2,0); tip=(x+h*.28,y-1,h)
            ridge=(x+2,y+5,h*.42)
            s.face([heel,tip,ridge], "#747e84")
            s.face([ridge,tip,toe,(x+1,y+7,0)], "#49505d")
            s.face([heel,ridge,(x+1,y+7,0)], "#555d63")
            s.line([heel,tip],"#a2adaa")
            for t in (.28,.45,.60):
                s.line([(x+w*.6,y+3,h*t*.37),(x+w*.3,y+4,h*t*.66),(x+w*.18,y+4,h*t*.88)],"#626c74")
    elif theme=="hay_meadow":
        for x,y,h,r in ([(-12,-3,31,15),(12,5,21,13)] if not satellite else [(-6,2,16,7),(5,5,14,6)]):
            vessel(s,x,y,[(0,r*.83),(h*.17,r),(h*.52,r*.83),(h*.85,r*.41),(h,2)],"#a89a66",11)
            for j in range(42):
                a=rng.uniform(0,math.pi)
                bx=x+r*math.cos(a);by=y+r*.83*math.sin(a)
                s.line([(x+(bx-x)*.38,y+(by-y)*.38,h*.82),(x+(bx-x)*.82,y+(by-y)*.82,h*.47),
                        (bx+rng.uniform(-2,2),by,rng.uniform(1,5))],rng.choice(["#b4a372","#c5b782","#968658"]))
            s.line([(x,y,h-2),(x,y,h+5)],wood,2)
            if satellite:s.line(ring(x,y,h*.53,r*.81,r*.66)[:7],"#70664c",2)
    elif theme=="lotus_backwater":
        pads=[(-18,-6,24,12),(0,-9,31,11),(14,0,19,13),(-10,9,12,10),(13,9,7,9)]
        for x,y,h,r in (pads if not satellite else [(-8,-1,9,8),(5,3,13,7)]):
            sway=1.5*math.sin(TAU*phase+x)
            cx=x+sway
            s.line([(x,y,0),(x-2,y,h*.45),(cx,y+1,h)],"#697755",2)
            rim=ring(cx,y,h,r,r*.72,14)
            heart=(cx,y,h-2)
            for j in range(1,14):
                a,bottom=rim[j],rim[(j+1)%14]
                s.face([heart,a,bottom],tint("#839273",.12*math.cos(j*.45)))
                if j%3==1:s.line([heart,a],"#a4ab85")
        if not satellite:
            s.line([(5,3,0),(4,4,17),(5,3,32)],"#788666",2)
            for j in range(10):
                a=j*TAU/10
                petal=(5+7*math.cos(a),3+4*math.sin(a),37+2*math.sin(a))
                s.face([(5,3,31),(3+3*math.cos(a),3+3*math.sin(a),34),petal,(7+3*math.cos(a),3+3*math.sin(a),34)],"#c8aa9d" if j%2 else "#e1cabb")
    elif theme=="fossil_quarry":
        for x,y,r in ([(-7,-1,22),(18,8,9)] if not satellite else [(-3,1,12),(10,5,6)]):
            # The bedding plane is pitched towards the camera; the coil lies on that plane.
            def bed(u,v):
                return (x+u,y-v*.26,2+v)
            outline=[(-r,0),(-r*.87,r*.91),(-r*.38,r*1.65),(r*.54,r*1.56),(r,r*.78),(r*.82,0)]
            face=[bed(u,v) for u,v in outline]
            s.face([(a-3,b-5,c+2) for a,b,c in face],"#d2c9af")
            s.face(face,"#a69f87");s.line(face[:4],"#d1cab1",2)
            spiral=[]
            for j in range(100):
                t=j/99;ang=t*TAU*1.76
                radius=r*(.04+.68*t*t)
                u=radius*math.cos(ang);v=r*.79+radius*math.sin(ang)
                spiral.append(bed(u,v))
                if j>52 and j%4==0:
                    s.line([bed(u*.78,r*.79+(v-r*.79)*.78),bed(u,v)],"#ded0b0")
            s.line(spiral,"#756f60",2);s.line([(a-.7,b,c+1) for a,b,c in spiral],"#c9b995")
            for u,v in [(-.73,.75),(.17,1.41),(.48,.25)]:
                s.line([bed(u*r,v*r),bed((u+.12)*r,(v+.04)*r),bed((u+.21)*r,(v+.03)*r)],"#8a8672")
        if not satellite:
            s.line([(-24,8,0),(-20,5,13),(-19,4,19)],"#8a7054",3)
            s.line([(-25,4,18),(-19,4,20),(-12,5,18)],"#767c77",3)
    elif theme=="paper_yard":
        if satellite:
            # A deckle and a shallow tub of pale fibre.
            block(s,0,0,0,29,17,5,wood)
            block(s,0,0,5,25,13,1,"#b7b8a1")
            for i in range(-10,12,3):s.line([(i,-5,7),(i,5,7)],"#9b957a")
        else:
            for x in (-27,26):
                s.post(x,0,0,38,2)
                s.line([(x,0,15),(x+5,9,0)],wood,3)
            s.line([(-29,0,37),(0,0,34),(28,0,37)],"#685e4b",2)
            for j,x in enumerate((-23,-7,10)):
                z=34+abs(x)*.08
                corners=[(x,0,z),(x+14,0,z),(x+14,3+math.sin(phase*TAU+j)*2,z-18-j),(x+8,2,z-21),(x,2+math.sin(phase*TAU+j+.8)*2,z-20)]
                s.face(corners,["#c8be9e","#d8ceb4","#c6c4ad"][j]);s.line(corners[:2],"#ede1c6")
                s.line([corners[1],corners[2]],"#aaa38b")
                s.line([(x+5,1,z-3),(x+5,2,z-14)],"#d6ceb7")
    elif theme=="tea_terraces":
        if not satellite:
            for shift in (-7,7):
                for j in range(6):
                    x=-23+j*8;y=shift+.008*x*x
                    h=rng.uniform(13,18)
                    vessel(s,x,y,[(0,5),(h*.42,8),(h*.76,8.5),(h,4)],tint("#697c54",rng.uniform(-.10,.10)),9)
                    for k in range(9):
                        xx=x+rng.uniform(-6,6); yy=y+rng.uniform(-4,3)
                        s.line([(xx,yy,h-2),(xx+3,yy-1,h)],rng.choice(["#9ba57b","#83976a","#b0b28a"]))
        else:
            basket=vessel(s,-2,1,[(0,6),(3,8),(12,10),(14,11)],"#ac936c",12)
            s.face([(a*.77,b*.77,c) for a,b,c in basket],"#6b775b")
            for z in (4,7,10):s.line(ring(-2,1,z,7+z*.2,6+z*.12,12)[:7],"#806c51")
            s.line([(-12,1,13),(-10,1,21),(-2,1,25),(6,1,21),(8,1,13)],"#9a8966",2)
    elif theme=="glacial_cirque":
        for x,y,r,h in ([(-16,-6,12,28),(1,-7,15,39),(16,1,10,23),(-6,8,11,16)] if not satellite else [(-7,1,8,12),(7,4,6,9)]):
            low=ring(x,y,0,r,r*.73,5)
            top=[(a-3,v-2,h+(j%3)*2) for j,(a,v,_) in enumerate(low)]
            for j in (3,4,0,2,1):
                n=(j+1)%5
                s.face([low[j],low[n],top[n],top[j]],["#8ea9b4","#9ab3bc","#afc6c8","#7e99aa","#9db7c1"][j])
            s.face(top,"#d0dcda");s.line(top[:3],"#e5e6dc",2)
            s.line([(x+2,y+r*.68,h-4),(x,y+r*.72,h*.67),(x+1,y+r*.67,h*.46)],"#b5caca")
    elif theme=="kiln_yard":
        if not satellite:
            vessel(s,9,-5,[(0,8),(15,7),(34,4.7),(41,5.3),(43,5)],"#94775e",8)
            vessel(s,-5,3,[(0,20),(7,22),(15,19),(21,14),(25,6)],"#a58a70",11)
            for z,r in ((5,22),(11,20),(17,17)):
                s.line(ring(-5,3,z,r,r*.83,16)[:9],"#806d5a")
            arch=[(-13,18,1),(-13,18,7),(-10,18,12),(-5,18,14),(0,18,12),(3,18,7),(3,18,1)]
            s.face(arch,"#534c43");s.line(arch,"#c2a184",3)
            s.line([(-11,18,2),(-6,18,4),(1,18,2)],"#ce976a",2)
        else:
            for x,y,h in [(-9,-2,17),(6,3,13),(15,8,7)]:
                lip=vessel(s,x,y,[(0,4),(h*.22,7),(h*.55,8),(h*.78,4),(h,4.8)],"#ab886d",10)
                s.face([(x+(a-x)*.66,y+(v-y)*.66,z) for a,v,z in lip],"#6d5e50")
    elif theme=="shrine":
        if satellite:vessel(s,0,0,[(0,11),(3,11),(5,7),(8,13),(14,15)],bronze)
        else:
            for x in [-17,17]:s.post(x,0,0,40,3)
            block(s,0,0,38,44,6,4,wood)
            vessel(s,0,0,[(8,15),(10,15),(12,12),(28,10),(32,7),(35,3)],"#829183")
            for z,r in [(11,14),(18,11),(25,10)]:s.line(ring(0,0,z,r,r*.83)+[(r,0,z)],"#b3ae87")
            s.line([(0,0,35),(0,0,39)],bronze,2)
    return s.sprite()


def surface(b, seed):
    """A periodic four-cell field. Its sixteen cuts reconnect at any board size."""
    rng=np.random.default_rng(seed)
    y,x=np.mgrid[0:256,0:256]
    a,beta=x*TAU/256,y*TAU/256
    warp=np.sin(a*2+np.sin(beta*2))
    grain=.47+.035*warp+.032*np.cos(beta*3+warp)+.018*np.sin(a*5+beta*4)
    grain+=rng.normal(0,.026,(256,256))
    material=b.ground
    if material in ["columns","cleavage","alluvium","scree","flags"]:
        sites=[]
        divisions=8 if material in ["alluvium","scree"] else 5
        span=256/divisions
        for j in range(divisions):
            for i in range(divisions):
                px,py=(i+rng.uniform(.1,.9))*span,(j+rng.uniform(.1,.9))*span
                dx=(x-px+128)%256-128;dy=(y-py+128)%256-128
                sites.append(dx**2+(dy*(1.46 if material!="columns" else 1.05)+dx*(.65 if material=="cleavage" else .08))**2)
        near=np.partition(np.stack(sites),1,axis=0)[:2]
        gap=np.sqrt(near[1])-np.sqrt(near[0])
        strength={"columns":.38,"cleavage":.30,"alluvium":.16,"scree":.12,"flags":.30}[material]
        grain-=strength*(gap<1.7)
        grain+=.11*((gap>=1.7)&(gap<4.2))
        grain+=.10*np.cos(np.argmin(sites,axis=0)*12.1)
        if material=="cleavage":grain+=.17*(np.cos(a*7+beta*3+warp*.2)>.985)
    elif material in ["rakes","drifts","orbit"]:
        if material=="orbit":
            radial=np.hypot((x-128)*.8,y-128)
            grain+=.16*(np.abs(radial%19-1)<.9)*(radial<106)
        else:
            ridge=np.cos((beta*13+warp*2.5) if material=="rakes" else (beta*5+a*2+warp))
            grain+=.14*(ridge>.8)-.08*(ridge<-.8)
    elif material in ["planks","brick"]:
        height=16
        length=128 if material=="planks" else 32
        course=y//height
        seam=(x+(course%2)*(length//2)+((course*17)%4 if material=="planks" else 0))%length
        grain-=.28*((y%height==0)|(seam<1))
        grain+=.16*(y%height==1)+.08*np.sin(course*3)
        if material=="planks":grain+=.10*np.cos(beta*60+warp*2)
    else:
        grain+=.055*np.floor((np.sin(a*3+beta+warp)+np.cos(beta*5)) * 2)/4
    lo,hi=np.array(rgb(b.bed)),np.array(rgb(b.light))
    image=Image.fromarray((lo+(hi-lo)*np.clip(grain,0,1)[:,:,None]).astype('uint8'))
    d=ImageDraw.Draw(image)
    for i in range(540):
        xx,yy=map(int,rng.integers(0,256,2));c=image.getpixel((xx,yy))
        d.line((xx,yy,xx+int(rng.integers(1,5)),yy-1),fill=tint(c,rng.uniform(-.16,.17)))
    # Debris is scaled to the same timber nails and stone chips as the landmarks.
    for i in range(30):
        xx,yy=map(int,rng.integers(4,251,2))
        c=mix(image.getpixel((xx,yy)),rgb(b.accent),.50)
        if material=="petals":
            d.line((xx,yy,xx+2,yy-1),fill=c,width=2)
            if i%4==0:d.point((xx+4,yy+2),fill=b.accent)
        elif material in ["needles","bamboo"]:
            d.line((xx-3,yy+1,xx+4,yy-3),fill=tint(c,-.22))
            d.polygon([(xx,yy),(xx+5,yy-5),(xx+3,yy-1)],fill=tint(c,.18))
        elif material in ["mycelium","roots"]:
            for branch in [-1,1]:
                offset=rng.integers(-3,4)
                d.line([(xx-3,yy+2),(xx,yy),(xx+offset,yy-2),(xx+branch*3,yy-4)],fill=mix(image.getpixel((xx,yy)),c,.56))
        elif material in ["drifts","rakes","orbit"]:
            d.line((xx,yy,xx+4,yy-1),fill=tint(c,.25))
        elif i%3==0:
            d.polygon([(xx-2,yy),(xx,yy-2),(xx+4,yy-1),(xx+2,yy+1)],fill=tint(c,-.10))
            d.line((xx-2,yy,xx,yy-2),fill=tint(c,.24))
    return image


HORIZONS = {f.__name__: f for f in (dune_sea, sea_stacks, caldera_rim, rolling_downs,
                                    salt_mesas, shingle_spit, glass_escarpment, cut_fields,
                                    lotus_oxlakes, chalk_benches, mulberry_vale, tea_hills, icefall_basin, firing_hills)}


def vista(b, seed):
    """Ink silhouettes, atmospheric separation and near banks on a 3:2 canvas."""
    if b.horizon in HORIZONS:
        return HORIZONS[b.horizon](seed)
    rng=random.Random(seed)
    w,h=576,384
    im=Image.new("RGB",(w,h))
    d=ImageDraw.Draw(im)
    sky=rgb(b.sky)
    for y in range(h):d.line((0,y,w,y),fill=mix(tint(sky,.51),sky,min(1,y/220)))
    for i in range(120):
        x,y=rng.randrange(w),rng.randrange(15,100)
        d.line((x,y,x+rng.randrange(6,45),y),fill=tint(sky,.43))
    kind=b.horizon
    for layer in range(4):
        level=[109,155,205,318][layer]
        weight=[.16,.24,.33,.46][layer]
        color=mix(sky,rgb(b.bed),weight)
        shade=mix(sky,rgb(b.bed),weight+.085)
        # Non-periodic ridgelines. Multiple scales preserve broad silhouettes and broken edges.
        xs=np.arange(w+4)
        rough=np.zeros(len(xs))
        for span,amp in [(121,20),(53,13),(21,6),(8,2.3),(3,.9)]:
            stops=np.arange(0,w+4+span,span)
            rough+=np.interp(xs,stops,[rng.uniform(-amp,amp) for _ in stops])
        highland=kind in ["geodes","alpine","pillars","karst","mesas","foothills","ridge"]
        if highland:
            for _ in range(4+layer):
                center=rng.randint(-40,w+40)
                radius=rng.randrange(15,62) if kind in ["karst","pillars"] else rng.randrange(35,115)
                t=np.maximum(0,1-np.abs(xs-center)/radius)
                profile=np.minimum(t*2.7,1) if kind in ["mesas","karst","pillars"] else t
                rough+=profile*rng.uniform(17,55)
        ridge=[]
        for x in range(0,w+3,2):
            envelope=.35+.65*abs(2*x/w-1)**1.3
            height=(21+rough[x])*envelope
            if kind=="delta":height=height*.36+4*math.sin(x*.011)
            ridge.append((x,int(level-height)))
        d.polygon(ridge+[(w+3,h),(0,h)],fill=color)
        # Weathered facets follow actual local summits; pale strata break up long planes.
        for i,(x,y) in enumerate(ridge[2:-2],2):
            if highland and ridge[i-1][1]>=y and ridge[i+1][1]>y and rng.random()<.6:
                length=rng.randrange(9,40)
                path=[(x,y+1)]
                for dy in range(4,length,4):path.append((path[-1][0]+rng.randrange(-1,5),y+dy))
                d.polygon(path+[(x+rng.randrange(0,8),y+length//2)],fill=shade)
                if kind=="alpine" or kind=="foothills":d.line(path[:3],fill=mix(color,(237,238,222),.54))
            if kind in ["orchard","conifers","bamboo","ruins","ramparts","observatory","terraces","foothills","ridge"]:
                grove=math.sin(x*.031+layer*2)+.6*math.sin(x*.073)
                if grove>.30 and rng.random()>.42:
                    ht=rng.randrange(3,11+layer*2)
                    if kind=="orchard":
                        d.line((x,y+2,x+1,y-ht*.65),fill=shade)
                        for j in range(4):
                            dx,dy=rng.randrange(-4,4),rng.randrange(-3,3)
                            d.ellipse((x+dx-2,y-ht+dy,x+dx+4,y-ht+dy+4),fill=mix(shade,rgb(b.accent),.21))
                    elif kind in ["conifers","foothills","ridge","observatory"]:
                        for j in [1,.7,.43]:
                            d.polygon([(x+1,y-ht-2),(x-ht*.27*j,y-ht*(1-j)),(x+ht*.34*j,y-ht*(1-j)-1)],fill=shade)
                    elif kind=="bamboo":
                        d.line((x,y+1,x+2,y-ht),fill=shade)
                        for k in [2,5,7]:d.line((x+1,y-ht+k,x+4,y-ht+k-2),fill=shade)
                    elif kind in ["ruins","ramparts"] and i%5==0:
                        d.rectangle((x,y-ht//2,x+6,y+1),fill=shade)
            if i%2==0:
                yy=y+rng.randrange(4,35)
                d.line((x,yy,x+rng.randrange(1,7),yy+rng.choice([0,0,1])),fill=mix(color,shade,.46))
        if kind=="terraces":
            for terrace in [7,15,23]:
                d.line([(x,y+terrace) for x,y in ridge],fill=mix(color,shade,.59))
        # Low mist separates consecutive silhouettes and softens the horizon.
        for i in range(70):
            x=rng.randrange(w);y=level+rng.randrange(2,19)
            d.line((x,y,x+rng.randrange(5,45),y),fill=mix(im.getpixel((x,y)),sky,.38))
    if kind in ["geodes","karst"]:
        for side in [-1,1]:
            length=rng.randrange(78,160)
            ceiling=[]
            for t in range(length):
                x=t if side<0 else w-1-t
                ceiling.append((x,round(3+(1-t/length)**1.5*(22+6*math.sin(t*.19)))))
            d.polygon(ceiling+[(ceiling[-1][0],0),(ceiling[0][0],0)],fill=mix(sky,rgb(b.bed),.49))
            for i in range(16):
                x,y=rng.choice(ceiling);r=rng.randrange(2,6);length=rng.randrange(5,21)
                d.polygon([(x-r,y-4),(x+r,y-4),(x+1,y+length)],fill=mix(sky,rgb(b.bed),.46))
                d.line((x-r,y-2,x+1,y+length),fill=mix(sky,rgb(b.bed),.32))
    # The closest banks enter from the sides, leaving the fighters a quiet centre.
    for side in [-1,1]:
        far=rng.randint(77,136)
        def side_x(x):
            return x if side<0 else w-1-x
        coast=[]
        for x in range(far):
            y=int(150+117*(x/far)**.86+5*math.sin(x*.08)+2*math.sin(x*.31))
            if kind in ["delta","terraces","orchard"]:y=int(221+33*x/far+3*math.sin(x*.06))
            coast.append((side_x(x),y))
        earth=mix(sky,rgb(b.bed),.45)
        ink=mix(sky,rgb(b.bed),.57)
        if kind in ["delta","terraces","orchard"]:
            d.polygon(coast+[(side_x(far+8),271),(side_x(0),283)],fill=earth)
            for x,y in coast[::4]:
                d.line((x,y+4,x+side*7,y+3),fill=ink)
                if kind=="delta" and rng.random()>.37:
                    d.line((x,y,x+2,y-rng.randint(2,9)),fill=ink)
                elif kind=="orchard" and rng.random()>.71:
                    ht=rng.randint(8,18)
                    d.line((x,y,x+2,y-ht//2),fill=ink,width=2)
                    for j in range(7):
                        dx,dy=rng.randint(-6,6),rng.randint(-4,3)
                        d.ellipse((x+dx-3,y-ht+dy,x+dx+4,y-ht+dy+4),fill=mix(earth,rgb(b.accent),.23+j*.025))
            continue
        d.polygon(coast+[(side_x(far-7),h),(side_x(0),h)],fill=earth)
        if kind in ["geodes","karst","pillars","alpine","mesas","foothills","ridge"]:
            for i in range(3,far-4):
                x,y=coast[i]
                if i%6==0:
                    length=rng.randint(8,42)
                    d.polygon([(x,y),(x+side*4,y+6),(x+side*13,y+length),(x+side*7,y+length//2)],fill=ink)
                if kind=="alpine" and i%4==0:
                    d.line((x,y,x+side*3,y+6),fill=mix(sky,(242,240,221),.65),width=2)
                if i%3==0:
                    yy=y+rng.randrange(6,43);d.line((x,yy,x-side*5,yy+1),fill=mix(earth,sky,.29))
        elif kind in ["conifers","bamboo","observatory"]:
            for i in range(4,far-4,4):
                x,y=coast[i];ht=rng.randint(8,29)
                if kind=="bamboo":
                    d.line((x,y,x-side*3,y-ht),fill=ink,width=2)
                    for j in range(4,ht,4):d.line((x,y-j,x+side*6,y-j-3),fill=ink)
                elif rng.random()>.28:
                    for k in [1,.73,.46]:
                        d.polygon([(x+1,y-ht),(x-ht*.25*k,y-ht*(1-k)),(x+ht*.34*k,y-ht*(1-k)-2)],fill=ink)
        elif kind in ["ruins","ramparts"]:
            for i in range(5,far-7,12):
                x,y=coast[i];ht=rng.randrange(5,13)
                for j in range(0,ht,3):
                    d.rectangle((x-5,y-j-2,x+4,y-j),fill=ink)
                    d.point((x+j%4-2,y-j),fill=earth)
    return im


def cliff(b, seed):
    rng=random.Random(seed)
    w,h=256,96
    im=Image.new("RGB",(w,h),tint(b.bed,-.32))
    d=ImageDraw.Draw(im)
    columns=b.ground in ["columns","cleavage","mycelium","scree"]
    for row in range(8):
        x=-rng.randint(4,40);top=row*14-6
        while x<w:
            width=rng.randint(8,20) if columns else rng.randint(22,51)
            edge=top+rng.randint(-3,2)
            color=tint(b.bed,rng.uniform(-.38,-.07))
            pts=[(x,edge+2),(x+3,edge),(x+width-2,edge-1),(x+width,edge+5),(x+width-4,edge+15),(x+2,edge+14)]
            d.polygon(pts,fill=color);d.line(pts[:3],fill=tint(color,.19))
            d.polygon([pts[2],pts[3],pts[4],(x+width-7,edge+11)],fill=tint(color,-.22))
            x+=width
    return im


def main():
    folder=ROOT/OUT
    folder.mkdir(parents=True,exist_ok=True)
    assets={}
    def entry(key,file,box,anchor=(0,0)):
        assets[key]={"atlas":str(OUT/file),"region":list(box),"size":list(box[2:]),"anchor":list(anchor)}
    recipes=json.loads((ROOT/"data/map_art/themes.json").read_text())["themes"]
    for theme,b in BIOMES.items():
        family=recipes["art_"+theme]["render"]["landform"]
        seed=sum((i+1)*ord(c) for i,c in enumerate(theme))
        prefix="field/"+theme+"/"
        sheet=blank(512,256)
        sheet.paste(ground(surface(b,seed),family,b.ground,seed),(0,0))
        bank = crossings.bank(bank_strip(family,seed,b.ground), b, crossings.DESIGNS[theme][1], seed)
        sheet.paste(bank,(256,201))
        sheet = crossings.build(sheet, b, theme, seed, lambda name, box: entry(prefix+name, theme+".png", box))
        entry(prefix+"bank",theme+".png",(256,201,256,32))
        for j in range(4):
            for i in range(4):entry(prefix+"soil_%d"%(j*4+i),theme+".png",(i*64,j*64,64,64))
        for i,key in enumerate(["landmark","detail"]):
            sheet.paste(landmark(theme,bool(i)),(256,i*88))
            entry(prefix+key,theme+".png",(256,i*88,132,88),(61,64))
            # Attach the light to the pixel projection of the firebox, lens or crystal.
            emitter={
                "spring_shrine": ((0,5,24) if i else (-13,4,32),"#ecc58b"),
                "moonlit_shrine": ((0,0,32),"#b5c9ca"),
                "crystal_depths": ((4,1,14) if i else (3,-4,31),"#92c7cf"),
            }.get(theme)
            if theme=="kiln_yard" and not i: emitter=((-5,18,4),"#d79e71")
            if emitter and not (theme=="moonlit_shrine" and i):
                place,color=emitter
                assets[prefix+key]["emitter"]=Workbench((1,1),(61,64),.28).point(*place)
                assets[prefix+key]["light_color"]=color
        edge=Workbench((96,52),(44,34),yaw=.28)
        verge(edge,b,seed,spread=1.23)
        sheet.paste(edge.sprite(),(396,0))
        entry(prefix+"verge",theme+".png",(396,0,96,52),(44,34))
        for variation in range(2):
            y=57+variation*50
            sheet.paste(ground_detail(family,b.ground,seed,variation),(396,y))
            entry(prefix+"margin_"+str(variation),theme+".png",(396,y,96,48),(48,34))
        sheet.save(folder/(theme+".png"))
        if theme in ["summer_grove","moonlit_shrine","wind_steppe","lotus_backwater","paper_yard"]:
            file=theme+"_motion.png"
            frames=blank(132*8,88)
            for i in range(8):
                frames.paste(landmark(theme,phase=i/8),(132*i,0))
                entry(prefix+"motion_%d"%i,file,(132*i,0,132,88),(61,64))
            frames.save(folder/file)
        rock = section(cliff(b,seed),family,seed,b.ground)
        cut = escarpment(rock, b.ground, b.bed, b.light, b.accent, seed)
        for key,image in [("vista",distant_landforms(vista(b,seed),family,b.ground,seed)),
                          ("cliff",rock), ("escarpment",cut)]:
            if key == "cliff" and theme in {"crescent_dunes","hay_meadow","moonlit_shrine","river_sanctuary","spring_shrine","tea_terraces"}:
                continue
            file=theme+"_"+key+".png"
            image.save(folder/file)
            entry(prefix+key,file,(0,0,*image.size))
            if key=="vista" and b.horizon in HORIZONS:
                entry("environment/"+b.horizon,file,(0,0,*image.size))
    records=",\n".join("    "+json.dumps(k)+": "+json.dumps(v) for k,v in assets.items())
    CATALOG.write_text('{\n  "generator": "tools/backgrounds/build_battle_biomes.py",\n  "assets": {\n'+records+"\n  }\n}\n")


if __name__=="__main__":
    main()
