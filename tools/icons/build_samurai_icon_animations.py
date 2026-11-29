"""Build the layered SVG field-kit gestures; Godot rasterizes 16 vector frames.
Every animation starts/ends at the exact source SVG. No shared moving texture.
"""
from pathlib import Path
import json, math, hashlib
from icon_paths import frame_file, frame_uri
from generate_samurai_icons import icons, LAYERS, svg, path, line, dot, GOLD, LIGHT, RED
ROOT=Path(__file__).resolve().parents[2]
FRAMES=16
PIXELS=48


def group(art,x=0,y=0,a=0,sx=1,sy=1,cx=12,cy=12,opacity=1):
 return f'<g transform="translate({cx+x:.4f} {cy+y:.4f}) rotate({a:.4f}) scale({sx:.4f} {sy:.4f}) translate({-cx} {-cy})" opacity="{max(0,min(1,opacity)):.4f}">{art}</g>'

def motion(key, raw, t):
 b=math.sin(math.pi*t)**2
 s=math.sin(math.tau*t)*math.sin(math.pi*t)
 q=math.sin(math.pi*t)**10
 parts=dict(LAYERS[key])
 extra=''
 def move(name,**params): parts[name]=group(parts[name],**params)
 def all_parts(**params):
  for name in parts: move(name,**params)
 if key=='coin':
  all_parts(sx=.22+.78*abs(math.cos(math.tau*t)),a=2*s)
 elif key=='wood':
  move('rear',a=-3*s,cx=12,cy=15);move('front',a=4*s,y=.4*b,cy=18);move('cord',a=3*s,y=.3*b,cy=18)
 elif key=='iron':
  hit=math.exp(-((t-.62)/.1)**2)*b
  move('upper',y=-1.5*b+1.4*hit);move('lower',sy=1-.05*hit,cy=20)
 elif key=='metal':
  move('crystal',y=-1*b,a=4*s);move('veins',y=-b,opacity=1-.45*b)
 elif key=='hide':
  move('fold',sx=1+.07*b,sy=1-.04*b,cx=6,cy=6);move('tie',a=6*s,cx=12,cy=4)
 elif key=='dust':
  move('grains',y=-1.8*b,x=.4*s);move('mouth',sy=1+.07*b,cy=9)
 elif key=='ash':move('smoke',y=-1.7*b,sx=1+.12*b,opacity=1-.3*b,cy=14)
 elif key=='amber':
  move('light',x=1.2*s,opacity=1-.6*b);move('inclusion',opacity=1-.35*b)
 elif key=='weapon':all_parts(a=-12*s-3*b,sx=1-.06*b,sy=1-.06*b)
 elif key=='member':
  move('head',y=.65*b,a=2*s,cx=12,cy=13);move('mantle',sy=1+.025*b,cy=21)
 elif key=='party':
  move('left',x=.6*b);move('right',x=-.6*b);move('leader',y=-.7*b)
 elif key=='armor':
  move('plates',sy=1+.04*b,cy=7);move('straps',sy=1-.04*b,cy=6)
 elif key=='skill':
  move('ring',a=-35*b);move('seal',a=9*s,sx=1+.04*b,sy=1+.04*b);move('core',sx=1+.6*b,sy=1+.6*b)
 elif key=='health':
  beat=.05*math.sin(4*math.pi*t)*b
  all_parts(sx=1+beat,sy=1+beat)
 elif key=='defense':
  all_parts(a=6*s,cx=12,cy=17);move('boss',opacity=1-.2*b)
 elif key=='speed':move('hand',a=360*t,cx=12,cy=13.2)
 elif key=='home':
  # Warm inner wall is drawn beneath the hinged door, never outside the house.
  parts['door']=path('M13.4 13.1 H16.7 V20.7 H13.4 Z',LIGHT,'none',0)+group(parts['door'],sx=1-.78*b,cx=13.3,cy=17)
 elif key=='camp':
  move('outer',sx=1+.04*s,sy=1-.1*b,a=2*s,cy=19);move('inner',x=.5*s,sy=1+.12*b,cy=19)
  extra=group(dot(9+.8*s,8-4*t,.45,GOLD)+dot(16-.5*s,11-4*t,.35,RED),opacity=b)
 elif key=='forge':
  angle=-24*s+8*b
  move('handle',a=angle,cx=6,cy=14);move('hammer',a=angle,cx=6,cy=14)
  hit=math.exp(-((t-.64)/.08)**2)
  extra=group(line('M15 13 L17 11 M17 15 L20 14 M12 13 L11 11',GOLD,.65),opacity=hit)
 elif key=='recruit':
  move('paper',sx=1+.03*b,cy=4);move('seal',y=-1.4*b,sx=1+.06*b,sy=1+.06*b,cx=15.9,cy=16.6)
 elif key=='book':
  move('right',sx=1-1.6*b,cx=12,cy=12);move('ribbon',a=5*s,cx=16,cy=5)
 elif key=='map':
  move('sheet',sx=1+.025*b);move('pin',y=-1.1*b)
 elif key=='start':
  move('banner',sy=1+.12*s,cx=14.7,cy=4);move('steps',x=.7*b,y=-b)
 elif key=='upgrade':move('arrow',y=-1.2*b)
 elif key=='expand':
  move('roof',y=-1.1*b);move('mark',sx=1+.08*b,sy=1+.08*b,cx=17.6,cy=17.8)
 elif key=='reward':
  move('neck',y=-.65*b,sx=1+.06*b,cy=9);move('tag',a=10*s,cx=12,cy=9);move('sack',sx=1+.025*b,cy=21)
 elif key=='save':move('seal',y=-1.5*b,a=3*s,cx=16,cy=16)
 elif key=='restore':
  move('ledger',sx=1+.05*b,cx=19);move('arrow',a=-16*s,cx=8,cy=13)
 elif key=='reset':all_parts(a=360*t,sx=1-.12*b,sy=1-.12*b)
 elif key=='help':
  move('page',sx=1+.05*b);move('question',opacity=1-.4*b)
 elif key=='settings':move('cog',a=45*b)
 elif key=='move':all_parts(x=.8*s,y=.6*math.sin(4*math.pi*t)*b)
 elif key=='eye':
  move('lid',sy=1-.77*q);move('iris',sx=1-.05*b,sy=1-.87*q,x=.8*s);move('brow',y=.4*b)
 elif key=='exit':move('arrow',x=1.2*b)
 elif key=='compact':move('small',x=-1.2*b,y=-1.3*b,sx=1-.12*b,sy=1-.12*b,cx=21,cy=21)
 elif key=='pvp':
  move('left',a=8*s);move('right',a=-8*s)
 elif key=='room':move('sign',a=7*s,cx=12,cy=7)
 elif key=='join':move('arrow',x=-1.6*b)
 elif key=='close':
  move('stroke_a',a=4*s,y=-.5*b);move('stroke_b',a=-4*s,y=.5*b)
 elif key=='confirm':move('check',y=-.8*b,a=-3*s)
 elif key=='play':move('glyph',x=1.1*b,sx=1-.08*b,cx=7)
 elif key=='pause':
  move('left',x=-.65*b);move('right',x=.65*b)
 elif key=='previous':move('glyph',x=-1.1*b)
 elif key=='next':move('glyph',x=1.1*b)
 elif key=='search':
  all_parts(x=.5*s,y=-.6*b)
  extra=group(line('M7 11 L12 7',LIGHT,.9),opacity=b)
 elif key=='lock':
  move('shackle',a=4*s,cx=12,cy=10);move('body',x=.3*s);move('key',x=.3*s)
 elif key=='monster':
  move('eyes',sy=1-.65*q,cx=12,cy=12);move('fangs',y=.35*math.sin(4*math.pi*t)*b)
 elif key=='refresh':
  move('slips',y=-1.3*b,a=4*s,cx=13,cy=11);move('arrow',a=-8*s,cx=7,cy=10)
 elif key=='training':
  move('target',a=7*s,cx=12,cy=13);move('arms',a=3*s,cx=12,cy=13)
 elif key=='classes':
  move('bow',a=-6*s,cx=12,cy=19);move('staff',y=-.6*b);move('blade',a=6*s,cx=12,cy=19)
 elif key=='history':
  move('page',sx=1-.08*b,cx=4);move('clock',a=-12*s,cx=17,cy=16.9)
 elif key=='retry':move('arrow',a=-360*(t-math.sin(math.tau*t)/math.tau),sx=1-.18*b,sy=1-.18*b)
 elif key=='replay':move('arrow',a=-360*(t-math.sin(math.tau*t)/math.tau),sx=1-.18*b,sy=1-.18*b)
 elif key=='back':move('arrow',x=-.8*b)
 elif key=='retreat':
  move('banner',sy=1+.1*s,cx=9,cy=6);move('arrow',x=-.5*b)
 elif key=='display':move('scene',x=.45*s,sy=1+.04*b,cy=15)
 elif key=='pin':all_parts(y=.6*b,x=-.5*b)
 elif key=='motion':
  move('leaf',a=9*s,x=.5*b,y=-.4*b);move('air',sx=1+.03*b,opacity=1-.2*b)
 elif key=='tools':move('tool',a=9*s,cx=11,cy=17)
 elif key=='folder':move('front',sy=1-.15*b,cy=20.4)
 elif key=='inscription':
  move('blade',a=-7*s,cx=12,cy=12);move('runes',a=-7*s,cx=12,cy=12,opacity=1-.55*b);move('tassel',a=9*s,cx=7,cy=18)
 elif key=='smelt':
  move('flames',sy=1+.16*b,sx=1+.06*s,cy=11);move('molten',sx=1+.04*b,cy=11)
  extra=group(dot(10+1.1*s,7.6-2.4*t,.55,GOLD)+dot(14-0.9*s,8.2-2.6*t,.45,LIGHT),opacity=b)
 elif key=='doctrine':
  move('scroll',sx=1+.04*b,cx=11);move('brush',x=-1.4*b,y=.9*b,a=-8*s,cx=16,cy=14)
 elif key=='oil':
  move('bottle',a=8*s,cx=12,cy=15);move('stopper',a=8*s,y=-.8*b,cx=12,cy=15);move('drop',y=1.6*b,opacity=1-.3*b)
 elif key=='almanac':
  move('page',sy=1-.04*b,cy=6);move('moon',sx=1+.14*b,sy=1+.14*b,cx=12,cy=14.5)
 elif key=='ema':
  move('board',a=9*s,cx=12,cy=6.5);move('seal',a=9*s,cx=12,cy=6.5)
 elif key=='tea':
  move('steam',y=-1.5*b,sx=1+.12*b,opacity=1-.35*b,cy=11);move('bowl',sy=1+.02*b,cy=19)
 elif key=='gift':
  move('box',y=-.9*b,sy=1+.03*b,cy=20);move('bow',y=-1.4*b,sx=1+.10*b,cx=12,cy=7)
 elif key=='bond':
  move('petals',sx=1+.06*b,sy=1+.06*b,a=5*s,cx=12,cy=12);move('core',sx=1+.14*b,sy=1+.14*b,cx=12,cy=12);move('tassel',a=8*s,cx=12,cy=18)
 elif key=='audio':
  move('bell',a=10*s,cx=12,cy=6);move('waves',sx=1+.12*b,opacity=1-.35*b,cx=12,cy=11.6)
 elif key=='mute':
  move('slash',a=5*s,cx=12,cy=12);move('bell',x=.5*s)
 elif key=='export':
  move('arrow',y=-1.4*b);move('tray',sy=1+.03*b,cy=20)
 elif key=='import':
  move('arrow',y=1.4*b);move('tray',sy=1-.04*b,cy=20)
 elif key=='fast_forward':
  move('left',x=1.2*b);move('right',x=1.4*math.sin(math.pi*min(1.0,t*1.15))**2)
 elif key=='bag':
  move('flap',y=-1.1*b,sy=1-.06*b,cy=8.2);move('clasp',y=-.9*b,sx=1+.08*b)
 elif key=='shop':
  move('noren',a=5*s,sy=1-.06*b,cx=12,cy=8.4);move('roof',y=-.35*b)
 else:raise KeyError(key)
 return ''.join(f'<g id="{name}">{art}</g>' for name,art in parts.items())+extra

def main():
 jobs=[]
 for key,(caption,raw) in icons.items():
  frames=[]
  for index in range(FRAMES):
   art=raw if index in [0,FRAMES-1] else motion(key,raw,index/(FRAMES-1))
   frames.append(svg(art))
  jobs.append({'key':key,'atlas':frame_uri(key),'frames':frames})

 (ROOT/'.local/artifacts').mkdir(parents=True,exist_ok=True)
 (ROOT/'.local/artifacts/icon-animation-build.json').write_text(json.dumps(jobs,ensure_ascii=False))
 # Atlas colors must never bleed between neighboring animation frames.
 for key in icons:
  source=frame_uri(key)
  cached=f'res://.godot/imported/{key}.png-{hashlib.md5(source.encode()).hexdigest()}.ctex'
  frame_file(key).parent.mkdir(parents=True,exist_ok=True)
  config=Path(str(frame_file(key))+'.import')
  if config.exists():
   config.write_text(config.read_text().replace('process/fix_alpha_border=true','process/fix_alpha_border=false'))
  else:
   config.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\npath="{cached}"\n\n[deps]\n\nsource_file="{source}"\ndest_files=["{cached}"]\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=false\nprocess/fix_alpha_border=false\nprocess/premult_alpha=false\n')

 print(f'Authored {len(jobs)} distinct gestures, {len(jobs)*FRAMES} vector frames.')
if __name__=='__main__':main()
