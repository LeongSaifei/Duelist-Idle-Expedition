"""Author the 24-unit, layered SVG field-kit used by the game UI.

Original vector artwork: warm ink edges, worn brass, parchment, leather and iron.
Named layers are also the source of the semantic one-shot animations. No raster
tracing, embedded fonts, external images, filters or third-party Python modules.
"""
from pathlib import Path
import hashlib
import json
import math
from icon_paths import source_file, source_uri

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/ui/icons/source'
INK = '#2f241c'
SOFT = '#6e5a44'
LIGHT = '#faf1d8'
GOLD = '#d4a652'
RED = '#a84232'
STEEL = '#8aa39b'

PALETTES = {
 'brass': ('#f5df96', '#cfa456', '#8f6934'),
 'paper': ('#fbf3de', '#e6d6b5', '#bda680'),
 'iron': ('#d4e0da', '#91a59d', '#586b64'),
 'wood': ('#ce9f72', '#9c6e46', '#69462b'),
 'lacquer': ('#cc634f', '#a64333', '#6e2a20'),
 'leather': ('#deb982', '#b38954', '#7e5a36'),
 'jade': ('#b8ccb0', '#7c9970', '#4d6947'),
 'crystal': ('#d6f0ea', '#8ec2b8', '#52877f'),
 'amethyst': ('#d6c4e3', '#9d84b3', '#6d5782'),
 'amber': ('#f5d27a', '#d49a3d', '#945f26'),
}
DEFS = '<defs>' + ''.join(
 f'<linearGradient id="{key}" x1="0" y1="0" x2="0.75" y2="1">'
 f'<stop offset="0" stop-color="{a}"/><stop offset="0.53" stop-color="{b}"/>'
 f'<stop offset="1" stop-color="{c}"/></linearGradient>' for key,(a,b,c) in PALETTES.items()) + '</defs>'

def paint(value):
 return f'url(#{value})' if value in PALETTES else value

def path(d, fill='brass', stroke=INK, width=.8, **attrs):
 extra = ''.join(f' {k.replace("_","-")}="{v}"' for k,v in attrs.items())
 return f'<path d="{d}" fill="{paint(fill)}" stroke="{stroke}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"{extra}/>'

def line(d, color=SOFT, width=.65, **attrs):
 return path(d,'none',color,width,**attrs)

def rect(x,y,w,h,fill='brass',rx=.7,stroke=INK,width=.8):
 return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{paint(fill)}" stroke="{stroke}" stroke-width="{width}"/>'

def ellipse(x,y,rx,ry,fill='brass',stroke=INK,width=.8):
 return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{paint(fill)}" stroke="{stroke}" stroke-width="{width}"/>'

def dot(x,y,r=.6,color=LIGHT):
 return ellipse(x,y,r,r,color,'none',0)

# Each component is intentionally named: the animation builder moves a hinge,
# cord, page, spark or tool, rather than stretching a finished bitmap.
LAYERS = {}
icons = {}
def add(symbol, caption, **parts):
 LAYERS[symbol] = parts
 icons[symbol] = (caption, ''.join(f'<g id="{name}">{art}</g>' for name,art in parts.items()))

def svg(art):
 return f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">{DEFS}{art}</svg>\n'

def chevron(direction):
 return path('M14.8 4.5 Q10.3 7.8 6.8 12 Q10.4 16.4 14.8 19.5 L17.2 17.2 L12.1 12 L17.2 6.8 Z' if direction<0 else 'M9.2 4.5 Q13.7 7.8 17.2 12 Q13.6 16.4 9.2 19.5 L6.8 17.2 L11.9 12 L6.8 6.8 Z','paper')

# Resource silhouettes keep their natural material colours; none share a base.
coin = 'M12 3.1 C17.1 3.1 21.1 7 21.1 12.1 C21.1 17.2 17 21.1 12 21.1 C6.9 21.1 2.9 17.1 2.9 12.1 C2.9 7 6.9 3.1 12 3.1 Z M9.4 9.5 H14.5 V14.6 H9.4 Z'
add('coin','金币',
 edge=path(coin,'#967246',fill_rule='evenodd',transform='translate(0 .65)'),
 face=path(coin,'brass',fill_rule='evenodd'),
 engraving=line('M5.1 10.6 A7.1 7.1 0 0 1 10.6 5.2 M13.6 19 A7.1 7.1 0 0 0 18.8 13.8',LIGHT,.75)+line('M7.1 7.1 L8.2 7.7 M16.9 7.2 L16.2 8.2 M7.2 16.9 L8.2 16.3 M16.4 16.7 L17.2 16',SOFT,.7)+line('M9.5 15.7 H15.6 V9.7',LIGHT,.55))
add('wood','木材',
 rear=path('M5.2 8.2 L15.8 3.8 Q18.8 3.5 20 6.2 L20.7 12.5 L9.2 17.3 Z','wood')+line('M8 8 L17.7 4.7 M12.8 11.7 L19.4 8.6',LIGHT,.55),
 front=path('M3.4 12.4 L15.7 7.1 Q18.3 7 19.1 9.9 L20.2 16 L8.1 21.1 Z','wood')+ellipse(5.8,16.8,3.1,4.2,'leather')+ellipse(5.8,16.8,1.6,2.4,'none',SOFT,.6)+line('M10 14.5 L17.7 11 M11.7 17.5 L18.9 14.4',LIGHT,.55),
 cord=path('M10.3 9.4 L12.5 8.5 L14.7 18.1 L12.6 19 Z','paper',SOFT,.6)+line('M11 10 L13.6 18',SOFT,.55))
add('iron','铁锭',
 lower=path('M2.8 14.8 L6.1 10.9 H17.8 L21.1 15 L18.5 20.5 H5.5 Z','iron')+path('M2.8 14.8 H17.7 L18.5 20.5 H5.5 Z','#7c8d83')+line('M6.5 18.8 H15.8',LIGHT,.55),
 upper=path('M5 8 L8 4.5 H17.2 L20.2 8.2 L17.9 13.5 H7 Z','iron')+path('M5 8 H17.6 L17.9 13.5 H7 Z','#a3b3a7')+line('M8 6.1 H15.8 M9 11.4 L11.4 11',LIGHT,.65))
add('metal','秘银',
 stone=path('M3.2 15.7 L5.1 9.3 L9.1 10.4 L12.8 3 L18.7 6.3 L21.1 15.8 L16.5 20.8 L7.4 20.4 Z','iron'),
 crystal=path('M12.8 3 L18.7 6.3 L16 13.1 L13.1 18.2 L8.2 13.6 Z','crystal')+path('M18.7 6.3 L21.1 15.8 L13.1 18.2 L16 13.1 Z','#8eafa2')+path('M5.1 9.3 L8.2 13.6 L7.4 20.4 L3.2 15.7 Z','#b9cdc0'),
 veins=line('M12.8 3.7 L12 10.2 L13.1 17 M5.7 10.5 L6.6 14.8 M16.1 13.1 L19.4 15.6',LIGHT,.7)+dot(17.1,8.2,.55))
add('hide','兽皮',
 back=path('M5.8 4.5 L9 5.3 L15.1 5.1 L18.3 3.8 L20.2 7.1 L17.5 10.7 L19 19.1 L15.8 21 L12.2 18.5 L8.5 20.6 L4.8 18.5 L6.7 10.6 L3.2 7.7 Z','leather'),
 fold=path('M8.3 6.7 Q11.7 9 16.8 6 L15.8 16.9 L12 15.2 L8.3 17.2 Z','#d9bb8e')+line('M9.7 9.1 Q12.5 10 15.3 8.3 M8.7 18 L9.4 17.5 M15.6 19 L16 18 M6.6 14.2 L7.4 14 M17.6 13.2 L16.8 13.4',SOFT,.55),
 tie=path('M9.4 6.3 L14.4 5.8 L14.1 8.1 L9.8 8.4 Z','lacquer',SOFT,.55))
add('dust','晶尘',
 bag=path('M8.4 10 L15.6 9.7 Q19.2 13.1 19.1 17.7 Q17.8 21 11.7 21 Q6 21.2 4.9 18 Q5 13.4 8.4 10 Z','amethyst')+line('M8 13.1 Q7 15.6 7.5 18.2 M10.6 19.1 Q13.2 19.6 15.5 18.3',LIGHT,.6),
 mouth=path('M8.2 7.7 L10.2 6.9 L12.1 8.1 L14.1 6.5 L16.1 7.4 L15.5 10.2 L8.5 10.6 Z','paper')+line('M8 10.7 Q11.5 9.6 16.2 10.1',SOFT,1.0),
 grains=path('M11.8 2.7 L13.9 4.8 L12 7 L9.9 4.9 Z','amethyst',SOFT,.55)+path('M6 4.2 L7.6 5.6 L6.5 7.5 L4.8 6 Z','crystal',SOFT,.5)+dot(17.5,4.4,.65,GOLD)+dot(18.8,8.3,.45,LIGHT))
add('ash','圣灰',
 bowl=path('M3.4 12.9 H20.6 Q19.9 19.8 15.5 20.3 H8.5 Q4.6 18.9 3.4 12.9 Z','iron')+path('M6.3 16.4 Q11.7 19 18.3 16.3 L16.8 19.7 H8.2 Z','#778c7e')+line('M9 18.8 H14.7',GOLD,.7),
 ash=ellipse(12,12.7,8.7,2.1,'paper')+path('M5.2 12.7 L9.3 10.3 L11.8 11.1 L14.9 9.5 L18.8 12.8 Z','#e5dfc9',SOFT,.5)+dot(11,12.1,.4,SOFT)+dot(15.4,12,.35,SOFT),
 smoke=line('M9 8.8 C6.9 6.8 10.5 5.2 9.5 3.1 M14.3 8 C16.9 6.3 13.7 5.2 15.3 2.7','#aeb8a4',.9))
add('amber','琥珀脂',
 rim=path('M8.1 3.6 L15.6 3 L20.2 8.6 L19.5 16.3 L14.8 21 L7 19.6 L3.7 13.6 L4.4 7.4 Z','amber'),
 face=path('M8.1 3.6 L15.6 3 L17.8 8.9 L15.9 16.5 L8.2 17.8 L5.7 12.8 Z','#e0b968',SOFT,.4)+path('M17.8 8.9 L20.2 8.6 L19.5 16.3 L14.8 21 L15.9 16.5 Z','#b9853f',SOFT,.35),
 inclusion=line('M10.9 8.4 L12.2 15.1 M9.6 10.6 L13.8 9.5 M10.4 13 L14.1 12.1','#82613c',.6)+ellipse(12.2,11.8,.7,1.1,'#8c673c','none',0),
 light=line('M7.4 7.7 L6.3 11.7 M8.4 5.8 L11.3 5.2',LIGHT,.8))

# Equipment and creature statistics.
add('weapon','攻击 / 武器',
 blade=path('M8.4 15.4 L17.8 4.3 L21.1 2.9 L20.2 7 L10.3 17.2 Z','iron')+line('M10.2 14.8 L19.6 4.7',LIGHT,.7),
 guard=path('M5.9 13.7 L12.1 18.5 L10.8 20 L4.8 15.4 Z','brass'),
 grip=path('M5.2 16 L8.7 18.7 L5.3 22 L2.2 19.5 Z','lacquer')+line('M4.2 18 L6.2 19.6 M5.7 16.8 L7.6 18.4',LIGHT,.55))
add('member','成员',
 mantle=path('M4.8 20.9 L5.7 16.7 Q7 13.3 11.8 13.1 Q17.3 13.1 18.7 16.9 L19.5 21 Z','lacquer')+path('M8.7 14.4 L11.9 18.7 L15.3 14.3 L16.9 21 H7.1 Z','iron')+line('M12 18.5 V21',SOFT,.7),
 head=path('M7.5 7.4 Q8.3 3.2 12 3.2 Q16 3.2 16.5 7.6 L15.8 11.3 L13.3 14.2 H10.8 L8.2 11.6 Z','paper')+path('M7.6 7.8 Q9.6 2.5 13 3.3 Q16.7 4 16.5 8 L13.6 7.2 L11.9 5.9 L9.8 8.7 Z','wood')+line('M10 10.1 H10.8 M13.5 10.1 H14.2',INK,.65))
add('party','编队',
 left=path('M3.4 9.7 Q3.2 7 6 6.6 Q8.5 6.7 8.8 9.6 L7.8 12 H4.6 Z','iron')+path('M2.6 13.5 L6.1 12.1 L9.2 13.7 L8.4 18.4 H3 Z','jade'),
 right=path('M15.2 9.7 Q15.1 7.1 18 6.6 Q20.6 7 20.6 9.9 L19.4 12.2 H16.5 Z','iron')+path('M14.7 13.5 L18 12.2 L21.5 13.6 L21.1 18.5 H15.3 Z','jade'),
 leader=ellipse(12,8.4,3,3.8,'paper')+path('M6.7 21 L7.7 15.4 L12 12.4 L16.5 15.4 L17.4 21 Z','lacquer')+path('M9.3 15.1 L12 18.4 L14.6 15.1 L15.4 21 H8.6 Z','brass'))
add('armor','兵装',
 body=path('M6.4 4 L9.5 5.4 H14.4 L17.6 4 L20.8 8.7 L17.7 11.4 L18.5 20.4 Q12 22 5.4 20.3 L6.3 11.3 L3.2 8.6 Z','iron'),
 plates=path('M8.5 7.5 H15.4 L16.4 18.5 H7.7 Z','lacquer')+line('M8.3 10.2 H15.6 M8.1 13 H15.9 M7.9 15.8 H16.1',LIGHT,.65)+line('M10.2 8.6 V17.4 M13.8 8.6 V17.4',SOFT,.45),
 straps=path('M5.1 7.2 L7.6 6.2 L8 10 L5.6 11 Z','leather')+path('M16.4 6.2 L18.8 7.1 L18.1 11 L15.9 10 Z','leather'))

# Travel, records and camp actions.
add('home','本阵',
 house=path('M5 11.4 H19 V20.8 H5 Z','wood')+rect(7.1,13,3.4,5.1,'paper',.2)+rect(13.3,13,3.5,7.9,'#594a3a',.2)+line('M8.8 13 V18 M7.2 15.4 H10.4',SOFT,.55),
 roof=path('M2.7 11.3 Q7.4 7.7 11.9 3.7 Q16.3 7.9 21.4 11.2 L18.7 12.6 L11.9 7.5 L5.2 12.6 Z','leather')+line('M6.2 10.2 L11.8 5.5 L17.9 10',LIGHT,.6),
 door=rect(13.3,13,3.5,7.9,'wood',.2)+dot(14.2,17,.35,LIGHT),
 step=path('M4 20.7 H20 L21 22 H3 Z','iron',SOFT,.65))
add('camp','营火',
 logs=path('M3.6 19.1 L18.6 16.9 L20.5 19.6 L5 22 Z','wood')+path('M4.9 16.8 L21 20 L19.7 22 L3.4 19 Z','wood')+line('M6.9 19.2 L16.4 20.5',LIGHT,.5),
 outer=path('M12 2.7 Q16.5 6 16.2 10.2 L19.1 8.8 Q22.6 16.3 16 19.2 Q11.8 21.2 7 18.7 Q2 15.4 6.5 8.4 L8 12 Q11.7 8.3 12 2.7 Z','lacquer'),
 inner=path('M12.4 9.6 Q17.2 14 14.9 18.8 Q11.8 20.2 9.2 17.8 Q7.8 15.7 10.1 13 L10.7 15.2 Q12.7 12.7 12.4 9.6 Z','brass'))
add('forge','锻造',
 anvil=path('M3.1 14.3 H21 L18.3 17 L15.8 17.6 V20.3 H18 V21.7 H6 V20.3 H8.2 V17.6 L5.3 17 Z','iron')+line('M7.1 15.4 H17.7',LIGHT,.65),
 handle=path('M7.7 7.8 L10.7 9.3 L6.5 15.1 L4.4 13.9 Z','wood'),
 hammer=path('M7.1 3.5 L17.7 7.9 L16.1 11 L5.8 6.7 Z','iron')+path('M8.3 4 L9 7.9 L6.4 6.7 L7.7 3.6 Z','brass'))
add('recruit','招募',
 paper=path('M5.7 3.9 L17 3.3 L18.9 6.2 L18.2 20.5 L5.2 21 Z','paper')+line('M8.2 7 H15.1 M8 10 H13.3 M7.8 13 H13.2',SOFT,.7),
 seal=ellipse(15.9,16.6,3.6,3.8,'lacquer')+line('M14.2 16.6 H17.6 M15.9 14.9 V18.3',LIGHT,.8),
 fold=path('M17 3.3 L18.9 6.2 L15.8 6.4 Z','leather',SOFT,.55))
add('book','图鉴',
 binding=path('M2.8 5.6 Q7.1 4 11.9 6 Q16.9 3.9 21.3 5.4 V19.7 Q16.3 18.1 12 20.6 Q7.1 18.3 2.8 20.2 Z','wood'),
 left=path('M4.2 5.1 Q8 4.3 11.9 6.3 V18.9 Q7.5 17.4 4.2 18.4 Z','paper')+line('M6 8.2 L9.6 8.9 M6 11.2 L9.6 11.8 M6 14.1 L9.5 14.8',SOFT,.6),
 right=path('M12 6.3 Q16 4.4 19.7 5.1 V18.3 Q16 17.4 12 18.9 Z','paper')+line('M14.1 8.7 L17.8 8.1 M14.1 11.7 L17.8 11.1 M14.1 14.7 L17.8 14.1',SOFT,.6),
 ribbon=path('M15.1 4.9 L17.1 4.6 V12 L16.1 11 L15.1 12.1 Z','lacquer',SOFT,.5))
add('map','远征地图',
 sheet=path('M3 5.4 L8.5 3.5 L15.3 5.4 L21 3.9 V19.8 L15.5 21.2 L8.4 19.6 L3 21 Z','paper')+line('M8.5 4.3 V18.9 M15.3 6.2 V20.4',SOFT,.5),
 route=line('M5.4 16.9 C6.6 12.9 11.3 16.9 12.7 12.4 C13.8 9.4 17.2 12.2 18 7.8',RED,.95,stroke_dasharray='1.4 1.7'),
 pin=path('M17.8 5.6 Q21.5 5.8 20.8 9 Q20.2 10.7 18.2 13 Q16 10.5 15.6 9 Q14.6 6.4 17.8 5.6 Z','lacquer')+dot(18.2,8.4,.75,LIGHT))
add('start','出征',
 road=path('M3.4 20.8 Q7.2 14.9 11 14.9 Q14.5 14.5 17 9.4 L20.3 11 Q17.6 17.2 12.3 17.3 Q9.4 17.3 7.1 21.5 Z','paper')+line('M6.5 19.5 Q9.4 15.5 12.6 16.2',SOFT,.65),
 pole=line('M14.5 3.2 V13.8',INK,1.15),
 banner=path('M14.7 3.6 H21.2 L19.6 6.1 L21 8.7 H14.7 Z','lacquer')+line('M16.3 5.1 H18.9',LIGHT,.7),
 steps=path('M3.6 10.9 L5.8 10.7 L6.5 13.1 L4.4 13.6 Z','wood',SOFT,.55)+path('M7 8.6 L9 9 L8.6 11.3 L6.5 11 Z','wood',SOFT,.55))
add('upgrade','修习升级',
 base=path('M4.4 19 L12 16.6 L19.6 19 L12 21.8 Z','paper')+line('M7.2 20.1 L11.9 18.6 L16.5 20',SOFT,.55),
 arrow=path('M11.9 3.1 L19.7 11.1 L16.4 13 L13.7 10.2 V17.4 L10.1 18.4 V10.2 L7.3 13 L4.2 11.1 Z','brass')+line('M11.8 7 V14.7',LIGHT,.75))
add('expand','扩建',
 frame=path('M5.8 11.2 H18.2 V20.7 H5.8 Z','wood')+line('M8 13.4 V18.5 M16 13.4 V18.5',LIGHT,.6),
 roof=path('M3.1 11.6 L11.9 3.9 L20.9 11.5 L18.5 13 L11.9 7.3 L5.5 13 Z','leather')+line('M6.2 10.7 L11.9 5.7 L17.6 10.6',LIGHT,.65),
 mark=ellipse(17.6,17.8,4.1,4.1,'paper')+line('M15.4 17.8 H19.8 M17.6 15.6 V20',RED,1.1))
add('reward','收获',
 sack=path('M7.8 8.9 L15.8 8.6 Q20.9 13.4 19.8 18.4 Q18.3 21.5 11.6 21.3 Q5.4 21.2 4.2 18.4 Q3.4 13.8 7.8 8.9 Z','leather')+line('M7.2 12.5 Q5.5 16.4 7.4 18.9 M9.2 19.2 Q13 20.1 15.7 18.8',LIGHT,.7),
 neck=path('M7.3 3.5 L10.8 4.9 L14.7 3 L17 4.5 L15.6 8.7 L8 9.1 Z','paper')+line('M7.2 9.1 Q11 7.9 16.8 8.5',RED,1.2),
 tag=path('M12.2 9 L16.1 10.4 L16.7 15.3 L12.3 16.1 L10.4 12.3 Z','lacquer',SOFT,.65)+dot(13.5,12.2,.7,LIGHT))
add('save','保存旅程',
 scroll=path('M5.1 4.6 Q4.3 2.4 7.5 2.8 H18.2 V19.3 Q18.1 21.5 15.5 21.4 H5.4 Q3.4 20.9 3.8 18.9 V17 H15.6 V6 H6.7 Z','paper')+line('M7.5 7.8 H14.7 M7.5 10.6 H13.4 M6.5 19.3 H13.8',SOFT,.65),
 seal=ellipse(16.4,16.1,3.7,3.7,'lacquer')+path('M14.4 18.7 L15.1 22 L16.7 20.6 L18.5 21.8 L18.8 18.3 Z','lacquer',SOFT,.5)+line('M15 16.1 L16 17.1 L18 14.9',LIGHT,.7))
add('restore','恢复存档',
 ledger=path('M7.6 4.3 H19.1 V18.5 L8 20.4 Z','paper')+line('M11 7.4 H16.8 M11 10.4 H16.8 M11 13.4 H14.7',SOFT,.65),
 arrow=path('M6.9 7.2 Q2.2 9.2 2.8 14.1 Q3.1 19 8.8 20.9 L10 18.2 Q5.6 16.9 5.5 13.9 Q5.3 11.5 7.6 10.3 L8.7 13.2 L12 6 L4.2 4.4 Z','jade'))
add('reset','重新启程',
 frame=path('M6.2 3 H17.7 V5.2 H16.3 Q17 9.3 13.3 12 Q17 14.6 16.3 18.9 H18 V21 H6 V18.9 H7.7 Q7.1 14.7 10.7 12 Q7.2 9.3 7.8 5.2 H6.2 Z','iron'),
 sand=path('M9.3 5.7 H14.8 Q14.8 8.9 12 10.4 Q9.2 8.8 9.3 5.7 Z','brass')+path('M12 14.1 L15.1 18.6 H8.9 Z','brass')+line('M12 10.5 V14.5',GOLD,.55),
 bars=line('M6.6 4.2 H17.2 M6.5 19.8 H17.5',LIGHT,.55))
add('help','操作指南',
 page=path('M5 4.4 H18.7 V20.8 H5 Z','paper')+rect(3.2,3.1,3.4,18.7,'wood',1)+rect(17.4,3.1,3.4,18.7,'wood',1),
 question=line('M9.3 8.4 Q9.6 5.7 12.6 6.2 Q16 6.7 14.6 9.7 Q14.1 10.7 12.2 11.7 V14',RED,1.35)+dot(12.2,16.8,.85,RED))
def _gear_path(cx=12.0, cy=12.0, teeth=6, r_out=9.3, r_in=6.5, tip_half=11.0, base_half=16.5):
 pts = []
 for i in range(teeth):
  a = i * (360.0 / teeth) - 90.0
  for deg, r in [(a - base_half, r_in), (a - tip_half, r_out), (a + tip_half, r_out), (a + base_half, r_in)]:
   rad = math.radians(deg)
   pts.append(f'{cx + r * math.cos(rad):.2f} {cy + r * math.sin(rad):.2f}')
 return 'M' + ' L'.join(pts) + ' Z'

_gear_ring = 'M12 7.4 A4.6 4.6 0 1 1 11.99 7.4 Z M12 10.0 A2.0 2.0 0 1 0 12.01 10.0 Z'
add('settings','设置',
 cog=path(_gear_path(),'iron'),
 hub=path(_gear_ring,'brass',fill_rule='evenodd')+line('M9.4 9.7 A3.6 3.6 0 0 1 13.6 8.6',LIGHT,.75))
add('move','移动窗口',
 compass=path('M12 2.3 L15.1 6.3 L13.2 6.1 V10.7 H17.6 V8.7 L21.8 12 L17.6 15.2 V13.2 H13.2 V17.6 H15.2 L12 21.9 L8.8 17.6 H10.7 V13.2 H6.2 V15.1 L2.2 12 L6.2 8.8 V10.7 H10.7 V6.1 H8.9 Z','paper'),
 hub=ellipse(12,12,2.6,2.6,'brass')+dot(12,12,.6,LIGHT))
add('eye','隐藏窗口',
 lid=path('M2.9 12 Q6.8 6.6 12 6.5 Q17.1 6.6 21.1 12 Q17.5 17.3 12 17.5 Q6.9 17.3 2.9 12 Z','paper'),
 iris=ellipse(12,12,3.8,4.1,'jade')+ellipse(12,12,1.45,2.1,'#514539','none',0)+dot(13.1,10.7,.75,LIGHT),
 brow=line('M6 6.1 Q11.9 2.8 18 6.1',SOFT,.8))
add('exit','退出游戏',
 door=path('M4.6 4 H15.7 V20.7 H4.6 Z','wood')+path('M7 6.7 H13.7 V18.8 H7 Z','#64513e')+path('M7 6.7 L10.2 8.4 V18.2 L7 18.8 Z','leather')+dot(9,13.2,.4,LIGHT),
 arrow=path('M12 10.4 H17 V7.9 L22 12.1 L17 16.6 V13.9 H12 Z','paper'))
add('compact','悬浮窗口',
 frame=rect(2.8,3.2,17.4,14.2,'paper',1.2)+path('M2.8 4.4 Q2.8 3.2 4.0 3.2 H19.0 Q20.2 3.2 20.2 4.4 V6.6 H2.8 Z','wood')+line('M6.6 9.0 L11.4 12.8 M11.4 9.5 V12.8 H8.0',RED,1.35),
 small=rect(10.8,12.8,10.4,8.0,'brass',1.1)+line('M12.6 14.9 H19.4',LIGHT,.85)+dot(18.2,18.2,.9,RED))
add('pvp','切磋',
 left=path('M4.1 3.8 L7.9 5.1 L17.4 17 L15.2 18.8 L5 7.9 Z','iron')+path('M13.4 18.1 L18 14.4 L19.5 16.1 L15 20 Z','brass')+path('M16 19.1 L18 17.4 L21.1 20.7 L19 22 Z','lacquer'),
 right=path('M19.8 3.8 L16.1 5.1 L6.5 17 L8.8 18.8 L19 7.9 Z','iron')+path('M10.6 18.1 L6 14.4 L4.5 16.1 L9 20 Z','brass')+path('M8 19.1 L6 17.4 L2.9 20.7 L5 22 Z','lacquer'))
add('room','房间',
 bracket=line('M4.2 3.6 H19.7 M6.2 3.8 V7 M17.6 3.8 V7',SOFT,1.1),
 sign=path('M4.7 7.2 H19.3 V20.9 H4.7 Z','wood')+path('M7.7 12 L12 8.8 L16.4 12 V18.1 H7.7 Z','paper')+rect(10.8,13.1,2.8,5,'lacquer',.3)+line('M6.8 19.3 H17.5',LIGHT,.55))
add('join','加入房间',
 outer=path('M3.5 4.4 H11.7 V7 H6.1 V18.2 H11.7 V20.8 H3.5 Z','wood'),
 arrow=path('M8.4 10.3 H15.8 V6.8 L21.7 12.4 L15.8 18 V14.4 H8.4 Z','jade')+line('M11 11.7 H17.4',LIGHT,.7))
add('close','关闭',
 stroke_a=path('M5.1 3.9 L20 18.7 L18.2 21 L3.2 6.3 Z','lacquer'),
 stroke_b=path('M18.9 3.7 L21 5.4 L5.7 21 L3.3 18.9 Z','lacquer')+line('M5.1 18.7 L18.4 5.8',LIGHT,.55))
add('confirm','确认',
 check=path('M2.8 12.4 L5.9 9.5 L10 14 L18.7 3.9 L21.5 6.5 L10.1 20.2 Z','brass')+line('M5.3 12.4 L10 17.3 L19.1 6.2',LIGHT,.65))
add('play','播放',
 glyph=path('M7 3.9 Q7.2 3.5 8 4.1 L20.5 11.4 Q21.3 12 20.5 12.7 L8 20 Q7 20.5 7 19.5 Z','brass')+line('M9.4 7.8 L16.5 12 L9.4 16.3',LIGHT,.65))
add('pause','暂停',
 left=rect(5,4.1,4.9,15.8,'brass',.7)+line('M6.5 6.2 V17.7',LIGHT,.6),
 right=rect(14.1,4.1,4.9,15.8,'iron',.7)+line('M15.6 6.2 V17.7',LIGHT,.6))
add('previous','上一项',glyph=chevron(-1)+line('M14.3 7.1 L10.2 12 L14.3 16.8',LIGHT,.65))
add('next','下一项',glyph=chevron(1)+line('M9.7 7.1 L13.8 12 L9.7 16.8',LIGHT,.65))
add('search','搜索',
 handle=path('M14.9 15.1 L17 13.4 L22 19.4 L19.6 21.7 Z','wood')+line('M18.3 17.1 L20 19.1',LIGHT,.65),
 lens=ellipse(9.5,9.7,6.7,6.8,'brass')+ellipse(9.5,9.7,4.6,4.7,'iron',SOFT,.7)+line('M6.8 8.6 Q7.8 6.2 10.8 7.1',LIGHT,.85))
add('lock','未解锁',
 shackle=path('M6.7 10.4 V7.5 Q6.7 2.6 12 2.6 Q17.3 2.6 17.3 7.5 V10.4 H14.9 V7.4 Q14.7 5.1 12 5.1 Q9.3 5.1 9.1 7.5 V10.4 Z','iron'),
 body=path('M4.5 10.1 H19.5 V20.5 Q12 22.1 4.5 20.5 Z','brass')+line('M6.7 11.7 H17.4',LIGHT,.7),
 key=ellipse(12,14.5,1.4,1.4,'#69543b',SOFT,.45)+path('M11.4 15.4 H12.6 L13 18 H11 Z','#69543b',SOFT,.45))
add('monster','魔物',
 horns=path('M6.4 8 L3.3 3 L3.8 11.7 L7.8 12 Z','leather')+path('M17.6 8 L20.7 3 L20.2 11.7 L16.2 12 Z','leather'),
 face=path('M5.5 9.1 L8.5 5.5 L15.6 5.4 L18.6 9.1 L18.4 16.4 L14.8 21 H9.1 L5.6 16.4 Z','lacquer'),
 eyes=path('M7.3 10.3 L10.4 11.5 L9.3 13.3 L6.9 12.4 Z','paper')+path('M16.7 10.3 L13.6 11.5 L14.7 13.3 L17.1 12.4 Z','paper'),
 fangs=path('M9.1 16.2 L10.5 16.7 L9.7 19 Z','paper',SOFT,.5)+path('M14.9 16.2 L13.5 16.7 L14.3 19 Z','paper',SOFT,.5))

# Separate symbols for formerly unrelated actions that shared one old glyph.
add('refresh','刷新天赋',
 cup=path('M7.2 10.9 L17.8 10.1 L16.7 20.8 L9 21.4 Z','wood')+line('M10 13.3 L11 19.3 M14.7 12.9 L14.1 19.5',LIGHT,.6),
 slips=path('M8.7 3.4 L11 3.1 L12.1 11.2 L9.6 11.5 Z','paper')+path('M12.5 4.1 L15 3.7 L15.5 10.8 L13.2 11.1 Z','paper')+path('M16.7 4.5 L18.7 5.4 L16.8 10.7 L15.1 10.4 Z','paper'),
 arrow=line('M4.6 14.1 Q1.5 6.6 7.4 4.2 M5 3.7 L7.9 3.9 L7.1 6.7',RED,1.1))
add('training','修习上限',
 post=path('M10.6 4.3 H13.3 V21.4 H10.6 Z','wood')+line('M8.2 21.5 H15.8',SOFT,1.1),
 target=ellipse(12,8.8,5.1,5.5,'leather')+ellipse(12,8.8,2.5,2.8,'lacquer',SOFT,.65)+dot(12,8.8,.7,LIGHT),
 arms=line('M4.4 14.2 L19.6 12.8',SOFT,2.2)+line('M4.9 13.7 L19.1 12.3',LIGHT,.5))
add('classes','职业种类',
 bow=path('M5.9 4 Q1.6 10.4 5.8 18.6 L7.2 18 Q3.9 10.9 7.1 4.6 Z','wood')+line('M6.7 4.4 L6.5 18.1',LIGHT,.6),
 staff=line('M18.1 7.5 L20 20.6',SOFT,1.6)+ellipse(17.8,5.4,2.4,2.7,'amethyst')+line('M16.6 4.2 L18 3.7',LIGHT,.6),
 blade=path('M10.6 3.6 L12 2.6 L13.6 3.7 L13.1 15 H11 Z','iron')+path('M9.2 15 H14.7 V17 H9.2 Z','brass')+rect(11,17,2.2,4,'lacquer',.3))
add('history','结算记录',
 page=path('M4.7 3.3 H16.8 L19 5.7 V20.9 H4.7 Z','paper')+line('M7.5 7.7 H14.8 M7.5 10.6 H12.5 M7.5 13.5 H11.2',SOFT,.7),
 clock=ellipse(17,16.9,4.1,4.1,'iron')+line('M17 14.7 V16.9 L19 18',LIGHT,.85))
add('retry','重试关卡',
 flag=line('M11 7.7 V17.9',SOFT,1.1)+path('M11.2 8 H17 L15.8 10.4 L16.9 12.7 H11.2 Z','lacquer'),
 arrow=path('M18.8 5.9 Q12.7 1 6.7 5.6 Q1.2 10.2 4.7 17.9 Q8.8 23.3 16.2 20.5 L15.2 18.3 Q9.1 20.6 6.6 16.3 Q3.7 11.2 8.3 7.2 Q12.6 3.7 17 7.4 L14.7 9.3 H20.3 V4.3 Z','brass'))
add('replay','重播动作',
 arrow=path('M7.4 4.4 Q14.5 1.2 19.4 6.4 Q24.2 11.9 19.3 18.3 Q14.9 23.1 7.6 20.6 L8.5 18 Q14.5 20.2 17.5 16.6 Q21 12 17.5 8.2 Q14 4.4 8.6 6.8 L10 9.2 H3.5 V2.9 Z','iron'),
 play=path('M10 8.6 L16 12.5 L10 16.4 Z','brass'))
add('back','返回',
 arrow=path('M10.3 4.4 L2.9 11.3 L10.3 18.2 V13.8 H13.7 Q18.6 13.8 19.7 20.1 Q22.5 10.4 14.4 9.2 H10.3 Z','paper')+line('M6.6 11.2 H13.4 Q17.4 11.1 18.9 14.2',LIGHT,.7))
add('retreat','撤离战斗',
 pole=line('M9.1 3.2 V20.5',SOFT,1.2),
 banner=path('M9.3 4.4 L20.3 6.1 L17.3 9.2 L19.3 13.2 L9.3 11.8 Z','paper')+line('M12 6.9 L16.5 7.7',SOFT,.65),
 arrow=path('M8.5 13.6 L2.8 17.8 L8.5 21.1 V18.9 H14.3 V16.3 H8.5 Z','lacquer'))
add('display','显示设置',
 frame=rect(3.0,3.8,18.0,14.2,'wood',.4)+rect(4.8,5.4,14.4,10.8,'paper',.2)+line('M12 5.4 V16.2',SOFT,.7),
 scene=path('M5.2 15.6 L9.2 10.2 L12.2 13.4 L15.5 9.0 L18.8 15.6 Z','jade',INK,.55)+dot(8.2,8.2,1.2,GOLD),
 stand=path('M5.0 18.0 H7.8 V21.2 H4.4 V19.6 H5.0 Z','wood')+path('M16.2 18.0 H19.0 V19.6 H19.6 V21.2 H16.2 Z','wood')+line('M7.8 19.2 H16.2',INK,.9))
add('pin','窗口置顶',
 point=path('M10.3 14 L12.4 16 L5.2 22 Z','iron'),
 head=path('M14.4 3 L21.1 9.2 L19.4 11 L17.2 10.4 L13.6 14.5 L14.6 16.7 L12.9 18.4 L5.8 11.8 L7.6 10 L9.8 10.8 L13.3 6.8 L12.5 4.9 Z','brass')+line('M14.5 5.4 L18.7 9.4',LIGHT,.8))
add('motion','动态效果',
 leaf=path('M5.1 13.6 Q6.8 5.4 16.8 4.4 Q16.4 14.9 7.9 16.1 Z','jade')+line('M6.7 14.7 L13.7 7.4 M9.4 11.7 L9.1 8.3 M9.5 11.7 L13 11.9',LIGHT,.65),
 air=line('M3.4 5.4 Q7.1 2.3 11.7 2.9 M3.1 18.2 Q10.6 22.9 18.5 17.6 M16.7 15.4 Q20.5 13.8 21.4 10.3',SOFT,.85))
add('tools','开发工具',
 square=path('M5.1 3.2 H9.4 V16.8 H20.5 V21 H5.1 Z','wood')+line('M7.3 6 V7 M7.3 10 V11 M7.3 14 V15 M11.9 18.9 H13 M16 18.9 H17',LIGHT,.65),
 tool=path('M15.9 3.1 L18 4.8 L16.7 8.2 L13.6 11.4 L12.1 18 L9.9 17.6 L11 10.1 L14.3 6.9 Z','iron')+line('M14.2 9.3 L16.3 7.3',LIGHT,.65))

add('folder','打开目录',
 back=path('M3.1 5 H9.6 L11.3 7 H20.6 V20.2 H3.1 Z','wood'),
 front=path('M3.4 10 H21.8 L19.9 20.4 H2.4 Z','paper')+line('M5.4 12 H18.9',LIGHT,.7))

# Expanded Edo domain icons: Forge stations, Camp social/almanac/ema, Audio & Save I/O.
add('inscription','刀铭',
 blade=path('M6.8 16.8 L16.2 4.6 L20.2 3.8 L19.4 7.8 L10.0 19.4 Z','iron')+line('M9.2 15.8 L17.6 6.2',LIGHT,.7),
 runes=line('M11.6 12.6 L13.4 10.6 M14.2 9.6 L15.8 7.8',GOLD,1.15)+dot(16.8,6.5,.65,GOLD),
 tassel=path('M4.0 18.2 L7.2 15.6 L9.4 17.8 L6.2 20.6 Z','lacquer')+line('M4.6 19.6 L3.6 21.0',GOLD,.8))
add('smelt','熔炉',
 crucible=path('M4.4 11.2 H19.6 L18.0 20.2 H6.0 Z','iron')+path('M5.6 12.4 H18.4 L17.4 18.6 H6.6 Z','#586b64')+line('M7.0 19.2 H17.0',SOFT,.8),
 molten=ellipse(12,11.2,7.2,2.1,'amber')+ellipse(12,11.0,4.6,1.1,'brass','none',0),
 flames=path('M8.0 10.4 Q9.4 6.2 12.0 4.0 Q14.8 6.4 16.0 10.4 Z','lacquer')+path('M10.0 10.4 Q11.4 7.4 12.2 6.0 Q13.4 7.8 14.0 10.4 Z','brass'))
add('doctrine','军械研造',
 scroll=path('M4.2 4.8 H18.2 V19.2 H4.2 Z','paper')+rect(3.0,3.8,16.4,2.4,'wood',.6)+rect(3.0,17.8,16.4,2.4,'wood',.6)+line('M6.8 8.8 H14.8 M6.8 11.8 H13.0 M6.8 14.8 H11.6',SOFT,.8),
 brush=path('M14.2 14.4 L19.6 8.2 L21.0 9.6 L15.6 15.8 L13.4 16.6 Z','lacquer')+dot(13.6,16.4,.7,INK))
add('oil','战备油膏',
 bottle=path('M9.4 6.6 H14.6 V9.4 L18.2 13.0 Q19.2 18.6 15.4 20.4 H8.6 Q4.8 18.6 5.8 13.0 L9.4 9.4 Z','jade')+path('M7.2 14.6 H16.8 Q16.8 18.4 14.2 19.2 H9.8 Q7.2 18.4 7.2 14.6 Z','amber',SOFT,.5),
 stopper=rect(9.6,3.8,4.8,3.0,'wood',.6),
 drop=path('M18.0 6.2 Q19.8 8.4 18.0 10.2 Q16.2 8.4 18.0 6.2 Z','amber',INK,.65))
add('almanac','营地历书',
 page=rect(4.0,5.0,16.0,15.6,'paper',.9)+path('M4.0 5.0 H20.0 V9.4 H4.0 Z','lacquer')+dot(8.2,7.2,.8,LIGHT)+dot(15.8,7.2,.8,LIGHT),
 rings=line('M8.2 3.4 V6.4 M15.8 3.4 V6.4',GOLD,1.3),
 moon=path('M12.6 11.6 A3.4 3.4 0 1 0 15.4 16.6 A2.6 2.6 0 1 1 12.6 11.6 Z','brass',INK,.65)+line('M7.2 18.0 H16.8',SOFT,.7))
add('ema','功绩绘马',
 cord=line('M9.4 5.6 Q12.0 2.4 14.6 5.6',RED,1.1),
 board=path('M12.0 5.4 L19.8 9.2 V19.8 H4.2 V9.2 Z','wood')+path('M12.0 6.6 L18.4 9.8 V18.4 H5.6 V9.8 Z','leather',SOFT,.45)+dot(12.0,8.2,.8,INK),
 seal=rect(9.4,11.6,5.2,5.0,'lacquer',.4)+line('M10.6 14.1 H13.4 M12.0 12.6 V15.6',LIGHT,.7))
add('tea','茶话',
 bowl=path('M4.2 11.6 H19.8 Q19.2 18.8 15.2 20.2 H8.8 Q4.8 18.8 4.2 11.6 Z','wood')+ellipse(12,11.6,7.8,2.2,'jade')+line('M7.4 17.6 Q12.0 19.0 16.6 17.6',LIGHT,.6),
 steam=line('M9.2 8.4 C7.8 6.8 10.6 5.4 9.4 3.6 M14.8 8.4 C16.2 6.8 13.4 5.4 14.6 3.6',LIGHT,.95))
add('gift','赠礼',
 box=rect(4.2,9.2,15.6,11.2,'lacquer',.9)+rect(3.4,7.4,17.2,3.4,'lacquer',.7)+path('M10.4 7.4 H13.6 V20.4 H10.4 Z','brass',INK,.65)+path('M4.2 13.6 H19.8 V15.8 H4.2 Z','brass',INK,.55),
 bow=path('M12.0 7.4 Q8.4 3.4 6.6 5.6 Q6.4 7.8 11.2 7.6 Z','brass')+path('M12.0 7.4 Q15.6 3.4 17.4 5.6 Q17.6 7.8 12.8 7.6 Z','brass'))
add('bond','情谊',
 petals=ellipse(12.0,7.2,3.1,3.1,'lacquer')+ellipse(7.4,10.6,3.1,3.1,'lacquer')+ellipse(16.6,10.6,3.1,3.1,'lacquer')+ellipse(9.2,15.8,3.1,3.1,'lacquer')+ellipse(14.8,15.8,3.1,3.1,'lacquer'),
 core=ellipse(12.0,11.8,2.8,2.8,'brass')+dot(12.0,11.8,.9,LIGHT),
 tassel=line('M10.2 18.4 L8.8 20.8 M13.8 18.4 L15.2 20.8',GOLD,1.1))
add('audio','声响',
 bell=path('M12.0 4.4 Q16.6 5.4 16.8 11.8 L18.4 15.8 H5.6 L7.2 11.8 Q7.4 5.4 12.0 4.4 Z','brass')+ellipse(12.0,17.2,2.2,2.0,'wood')+dot(12.0,4.0,.9,GOLD),
 waves=line('M19.2 8.2 Q21.2 11.6 19.2 15.0 M4.8 8.2 Q2.8 11.6 4.8 15.0',GOLD,1.1))
add('mute','静音',
 bell=path('M12.0 4.4 Q16.6 5.4 16.8 11.8 L18.4 15.8 H5.6 L7.2 11.8 Q7.4 5.4 12.0 4.4 Z','iron')+ellipse(12.0,17.2,2.2,2.0,'wood'),
 slash=line('M4.6 4.8 L19.4 19.4',RED,2.2)+line('M5.0 4.4 L19.8 19.0',LIGHT,.65))
add('export','导出存档',
 tray=path('M4.0 12.6 H6.8 V17.6 H17.2 V12.6 H20.0 V20.4 H4.0 Z','wood')+line('M7.0 18.8 H17.0',LIGHT,.65),
 arrow=path('M12.0 3.6 L17.6 9.4 H14.2 V15.4 H9.8 V9.4 H6.4 Z','brass'))
add('import','导入存档',
 tray=path('M4.0 12.6 H6.8 V17.6 H17.2 V12.6 H20.0 V20.4 H4.0 Z','wood')+line('M7.0 18.8 H17.0',LIGHT,.65),
 arrow=path('M9.8 3.6 H14.2 V9.6 H17.6 L12.0 15.4 L6.4 9.6 H9.8 Z','jade'))
add('fast_forward','战斗倍速',
 left=path('M4.2 5.4 L12.4 12.0 L4.2 18.6 Z','brass'),
 right=path('M11.8 5.4 L20.0 12.0 L11.8 18.6 Z','brass'))
add('bag','行囊',
 body=path('M5.2 9.4 Q5 19.6 7.4 20.6 H16.6 Q19 19.6 18.8 9.4 Z','leather')+line('M7.4 16.8 H16.6',SOFT,.65),
 flap=path('M4.6 8.2 Q12 5.4 19.4 8.2 L18.2 13.6 Q12 15.2 5.8 13.6 Z','wood')+path('M8.8 6.4 Q12 3.2 15.2 6.4','none',INK,1.3),
 clasp=rect(10.6,12.2,2.8,3.2,'brass',.4)+dot(12,13.8,.5,LIGHT))
add('shop','万屋',
 roof=path('M2.6 8.2 L5.2 4.2 H18.8 L21.4 8.2 Z','lacquer')+line('M5.4 6.2 H18.6',LIGHT,.65),
 noren=rect(4.2,8.4,4.8,6.0,'jade',.2)+rect(9.6,8.4,4.8,6.0,'jade',.2)+rect(15.0,8.4,4.8,6.0,'jade',.2)+line('M6.6 10.2 V12.6 M12 10.2 V12.6 M17.4 10.2 V12.6',LIGHT,.65),
 counter=rect(3.8,14.8,16.4,5.6,'wood',.3)+rect(6.2,16.2,11.6,2.2,'brass',.3))


def main():
 OUT.mkdir(parents=True, exist_ok=True)
 for key,(_,art) in icons.items():
  destination=source_file(key)
  destination.parent.mkdir(parents=True,exist_ok=True)
  destination.write_text(svg(art),encoding='utf-8')
 manifest_path=OUT/'manifest.json'
 manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
 manifest.update({key:value[0] for key,value in icons.items()})
 manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 for key in icons:
  source=source_uri(key)
  config=Path(str(source_file(key))+'.import')
  if config.exists():
   # Preserve every existing import UID and the established 2x density.
   config.write_text(config.read_text().replace('svg/scale=1.0','svg/scale=2.0'))
  else:
   cached=f'res://.godot/imported/{key}.svg-{hashlib.md5(source.encode()).hexdigest()}.ctex'
   config.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\npath="{cached}"\n\n[deps]\n\nsource_file="{source}"\ndest_files=["{cached}"]\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=false\nprocess/fix_alpha_border=true\nsvg/scale=2.0\n')
 print(f'Generated {len(icons)} layered SVG icons (24 logical units / 48 raster pixels).')

if __name__=='__main__':main()
