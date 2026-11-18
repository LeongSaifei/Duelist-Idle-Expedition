"""Author 49 semantic, layered SVG hover animations from the original icons.
No image models/dependencies. Godot rasterizes the intermediate SVG frames.
"""
from pathlib import Path
import re, json, math, hashlib, xml.etree.ElementTree as ET
from generate_samurai_icons import icons, path, rect, line, INK, GOLD, LIGHT, RED, STEEL
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/animations/icons'
FRAMES_OUT=ROOT/'assets/ui/icons/frames'
FRAMES=16
PIXELS=48
# Per-icon gestures and timings are authored explicitly, never chosen at random.
GESTURES={
'home':('推开本阵门扉，暖光透出',.85), 'weapon':('太刀斜挥，留下一道刀光',.65),
'member':('兜甲点头，护颊轻动',.8), 'party':('两翼归队，前排挺身',.85),
'recruit':('阵旗旗面随风起伏',.95), 'book':('书页绕书脊翻过',.95),
'coin':('方孔金币翻转并闪光',.8), 'wood':('木束轻滚，木屑落下',.75),
'iron':('铁锭落定压缩，迸出火星',.7), 'metal':('秘银晶体浮起并折射',.95),
'hide':('兽皮轻展后收拢',.9), 'dust':('晶尘悬起并折光',1.05),
'ash':('灰缕缓缓升起',1.1), 'amber':('琥珀树脂缓慢折射',.95),
'armor':('肩甲微张，胸甲掠光',.8), 'accessory':('御守绕系绳摆动',1.0),
'skill':('战技星芒旋开，灵光迸发',.7), 'forge':('锻锤敲击铁砧，火星飞散',.8),
'camp':('内外火焰独立跃动，余烬升起',1.0), 'pvp':('双刀交错碰撞',.8),
'settings':('三个调节钮依次滑动',.9), 'save':('朱印落下，在卷宗上盖章',.8),
'move':('四向箭头沿拖动轨迹回正',.85), 'eye':('瞳孔扫视后眨眼',.95),
'exit':('箭头穿过鸟居离开',.85), 'compact':('小窗口收入右下角',.8),
'map':('地图轻展开，地标弹起',.9), 'start':('出发箭头冲过鸟居',.7),
'upgrade':('修习箭头上扬，升起两级光阶',.75), 'expand':('屋顶抬升，扩建标记展开',.85),
'reward':('礼盒掀盖，丝带扬起',.95), 'restore':('回溯箭头逆向回旋',.9),
'reset':('沙漏翻转，细沙流落',1.05), 'help':('指南卷轴展开，问号显露',.95),
'close':('叉形两段错开后收拢',.6), 'confirm':('勾号沿笔画重新落笔',.75),
'play':('播放箭头蓄力后前冲',.65), 'pause':('双竖线分开后制动',.65),
'previous':('前页箭头左探，留下页影',.7), 'next':('后页箭头右探，页影跟随',.75),
'room':('门扉向两侧开启，灯火亮起',.95), 'join':('加入箭头穿入门内',.85),
'monster':('鬼面眨眼，獠牙轻颤',.9), 'familiar':('狐耳摆动，灵狐眨眼',1.05),
'search':('镜片沿小弧线搜索，目标闪现',.9), 'health':('心脏双拍，心电光点经过',.95),
'defense':('盾牌偏转格挡，边缘迸光',.75), 'speed':('草履迈步，身后扬尘',.7),
'lock':('锁梁轻晃后锁身回稳，保持闭锁',.75),
}
assert GESTURES.keys()==icons.keys()

def group(art,x=0,y=0,a=0,sx=1,sy=1,cx=12,cy=12,opacity=1):
 return f'<g transform="translate({cx+x:.4f} {cy+y:.4f}) rotate({a:.4f}) scale({sx:.4f} {sy:.4f}) translate({-cx} {-cy})" opacity="{max(0,min(1,opacity)):.4f}">{art}</g>'
def dot(x,y,r=1,color=LIGHT,opacity=1):
 return f'<circle cx="{x:.3f}" cy="{y:.3f}" r="{r}" fill="{color}" opacity="{max(0,opacity):.3f}"/>'
def glow(d,opacity,color=LIGHT,width=1):
 return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" opacity="{max(0,opacity):.3f}"/>'
def sparks(x,y,t,strength):
 result=''
 for dx,dy,k in [(-1,-1,1),(1,-1,.85),(-1,.3,.6),(1,.5,.7)]:
  result+=dot(x+dx*(2+5*t)*k,y+dy*(2+5*t),.65,GOLD,strength*(1-t*.5))
 return result

def motion(key,raw,t):
 p=[ET.tostring(e,encoding='unicode') for e in ET.fromstring('<root>'+raw+'</root>')]
 b=math.sin(math.pi*t)**2
 s=math.sin(math.tau*t)*math.sin(math.pi*t)
 if key=='home':
  return ''.join(p[:2])+rect(10,14,4,7,LIGHT)+group(p[2],sx=1-.85*b,cx=10,cy=17)+dot(12.5,16,.7,GOLD,b)
 if key=='weapon':
  return glow('M3 17 Q7 5 19 3',b*.7,GOLD,1.1)+group(raw,a=-23*s-8*b)+glow('M5 19 Q10 8 21 6',b*.45,LIGHT,.7)
 if key=='member':
  return group(p[0]+p[2]+p[5],y=.7*b,sy=1-.04*b)+group(p[1],a=3*s,cy=8)+group(p[3],a=-5*b,cy=14)+group(p[4],a=5*b,cy=14)
 if key=='party':
  return group(p[0],x=.9*b)+group(p[1],x=-.9*b)+group(''.join(p[2:]),y=-.9*b,sy=1+.03*b,cy=21)+glow('M10 19 H14',b,LIGHT,.8)
 if key=='recruit':
  d=f'M6 3 C11 {3+1.2*s} 15 {3-1.2*s} 20 {3+.8*s} L18 {8+s} L20 {13+.7*s} C15 {13-1.2*s} 11 {13+1.2*s} 6 13 Z'
  return p[0]+path(d,RED)+group(p[2],x=.4*s,y=.6*s)
 if key=='book':
  flap=12+8*math.cos(math.tau*t)
  return raw+path(f'M12 6 L{flap:.3f} {5+b:.3f} L{flap:.3f} {18+b:.3f} L12 20 Z',LIGHT)+glow(f'M12 8 L{(12+flap)/2:.3f} 8 M12 11 L{(12+flap)/2:.3f} 11',b,GOLD,.7)
 if key=='coin':
  return group(raw,sx=.13+.87*abs(math.cos(math.tau*t)),a=3*s)+glow(f'M{5+14*t:.2f} 6 L{3+14*t:.2f} 16',b*.8,LIGHT,1.2)
 if key=='wood':
  return group(raw,a=5*s,x=.5*b,y=.4*b)+dot(4+3*t,16+4*t,.7,GOLD,b)+dot(18-2*t,18+3*t,.6,RED,b)
 if key=='iron':
  hit=math.exp(-((t-.62)/.1)**2)*b
  return group(raw,y=-1.8*b+1.6*hit,sy=1-.12*hit,cy=19)+sparks(12,18,t,hit)
 if key=='metal':
  return group(raw,a=8*s,y=-1.2*b)+glow(f'M{8+6*t:.2f} 5 L{4+6*t:.2f} 16',b,LIGHT,1)+dot(19,6,1,LIGHT,b)+dot(4,17,.7,GOLD,b)
 if key=='hide':
  return group(raw,sx=1+.06*b,sy=1-.035*b,a=2*s)
 if key=='dust':
  return p[0]+group(''.join(p[1:]),y=-1.2*b,a=5*s)+dot(18,6,.6,LIGHT,b)
 if key=='ash':
  return ''.join(p[:2])+group(p[2],y=-1.5*b,opacity=1-.25*b)+p[3]
 if key=='amber':
  return group(raw,a=4*s)+glow(f'M{8+6*t:.2f} 8 L{6+6*t:.2f} 17',b*.7,LIGHT,.8)
 if key=='armor':
  return group(p[0],sx=1+.035*b,cy=6)+group(''.join(p[1:]),sy=1+.04*b,cy=7)+glow(f'M9 {7+12*t:.2f} H15',b*.8,LIGHT,.9)
 if key=='accessory':
  return p[2]+group(p[0]+p[1],a=10*s,cx=12,cy=4)+glow('M12 3 Q15 2 17 4',b*.5,GOLD,.7)
 if key=='skill':
  return sparks(12,12,t,b*.8)+group(p[0],a=65*s,sx=1-.08*b,sy=1-.08*b)+group(p[1],a=-50*s)+dot(12,12,1.4,LIGHT,b)
 if key=='forge':
  hit=math.sin(math.pi*max(0,min(1,(t-.25)/.5)))**4 if .25<t<.75 else 0
  return p[0]+group(''.join(p[1:]),a=-25*s+12*b,cx=7,cy=12,y=hit*.5)+sparks(12,13,t,hit)
 if key=='camp':
  outer=f'M{11+s:.3f} {2+.8*b:.3f} L{17+.4*s:.3f} 8 L16 11 L20 9 L21 16 L17 21 H7 L3 16 L6 8 L{9+.5*s:.3f} 12 Z'
  inner=f'M{12-.7*s:.3f} {10-1.2*b:.3f} L16 17 L13 21 H10 L8 17 Z'
  return path(outer,RED)+path(inner,GOLD)+p[2]+dot(7+s,13-8*t,.7,GOLD,b)+dot(16-s,12-10*t,.6,RED,b)
 if key=='pvp':
  return group(''.join(p[:4]),a=13*b,cx=12,cy=12)+group(''.join(p[4:]),a=-13*b,cx=12,cy=12)+sparks(12,12,t,b)
 if key=='settings':
  return ''.join(p[:2])+group(p[2],x=3*s)+group(p[3],x=-4*s)+group(p[4],x=3*math.sin(4*math.pi*t)*b)
 if key=='save':
  return ''.join(p[:4])+group(''.join(p[4:]),y=-2.5*b,a=3*s,sx=1+.06*b,sy=1-.08*b,cx=14,cy=16)+glow('M10 11 H18 V19 H10 Z',b*.6,GOLD,.7)
 if key=='move':
  return group(raw,x=.9*math.sin(math.tau*t)*b,y=.9*math.cos(math.tau*t)*b)+dot(12,2,.7,LIGHT,b)+dot(22,12,.7,LIGHT,b)+dot(12,22,.7,LIGHT,b)+dot(2,12,.7,LIGHT,b)
 if key=='eye':
  blink=1-.84*math.sin(math.pi*t)**10
  return group(p[0],sy=blink)+group(''.join(p[1:]),x=.9*s,sy=blink)
 if key=='exit':
  return ''.join(p[:5])+group(p[5],x=2.1*b,opacity=1-.4*b)+group(p[5],x=-1.8*b,opacity=b*.2)
 if key=='compact':
  return group(''.join(p[:2]),sx=1-.12*b,sy=1-.12*b,cx=2,cy=3)+group(''.join(p[2:]),x=-3*b,y=-2*b,sx=1-.18*b,sy=1-.18*b,cx=21,cy=20)
 if key=='map':
  return group(''.join(p[:2]),sx=1-.08*b)+group(p[2],y=-2*b)+glow('M4 17 L8 15 L11 17 L17 15',b*.7,RED,.7)
 if key=='start':
  return ''.join(p[:5])+glow('M7 19 H11 M6 16 H9',b*.6,GOLD,.8)+group(p[5],x=2.3*b,y=-.5*b)
 if key=='upgrade':
  return p[2]+group(''.join(p[:2]),y=-2.1*b)+glow(f'M8 {18-3*b:.2f} L12 {14-3*b:.2f} L16 {18-3*b:.2f}',b*.6,LIGHT,.9)
 if key=='expand':
  return group(p[0],y=-1.3*b)+group(p[1],sx=1+.05*b,cy=21)+group(p[2],sx=1+.08*b,sy=1+.06*b,cx=12,cy=17)
 if key=='reward':
  return p[0]+p[2]+group(p[1]+p[3]+p[4],y=-1.7*b,a=-4*s,cy=6)+dot(11,9-3*b,.7,LIGHT,b)+dot(15,10-4*b,.6,GOLD,b)
 if key=='restore':
  return glow('M6 7 Q14 0 20 10',b*.4,GOLD,.8)+group(raw,a=-360*t)
 if key=='reset':
  return group(raw+dot(12,7+10*(t*2%1),.6,RED,b),a=360*t)
 if key=='help':
  return group(p[0],sx=1+.08*b)+group(p[1],x=-b)+group(p[2],x=b)+group(''.join(p[3:]),opacity=1-.35*b)+glow('M8 19 H16',b*.5,GOLD,.7)
 if key=='close':
  defs='<defs><clipPath id="upper"><rect x="0" y="0" width="24" height="12"/></clipPath><clipPath id="lower"><rect x="0" y="12" width="24" height="12"/></clipPath></defs>'
  return defs+group('<g clip-path="url(#upper)">'+raw+'</g>',y=-b,a=-9*s)+group('<g clip-path="url(#lower)">'+raw+'</g>',y=b,a=9*s)
 if key=='confirm':
  progress=.2+.8*t
  return group(raw,opacity=1-.55*b)+f'<path d="M4 12 L10 18 L20 6" fill="none" stroke="{GOLD}" stroke-width="3" stroke-dasharray="{29*progress:.3f} 40" opacity="{b:.3f}"/>'+dot(10+10*t,18-12*t,.8,LIGHT,b)
 if key=='play':
  return glow('M3 8 H7 M2 12 H6 M3 16 H7',b*.65,GOLD,.9)+group(raw,x=1.5*b,sx=1-.12*b,cx=7,cy=12)
 if key=='pause':
  return group(p[0],x=-b,y=.4*s)+group(p[1],x=b,y=-.4*s)+glow('M10 19 H14',b*.8,GOLD,1)
 if key=='previous':
  return group(raw,x=-1.5*b)+group(raw,x=2*b,opacity=b*.2)
 if key=='next':
  return group(raw,x=1.5*b)+group(raw,x=-2*b,opacity=b*.22)+dot(3,12,.6,GOLD,b*.5)
 if key=='room':
  doors=group(path('M8 14 H12 V21 H8 Z',RED),x=-2*b,opacity=b)+group(path('M12 14 H16 V21 H12 Z',RED),x=2*b,opacity=b)
  return ''.join(p[:5])+doors+group(p[5],opacity=.8+.2*b)+dot(12,16,1,LIGHT,b*.7)
 if key=='join':
  return ''.join(p[:5])+group(p[5],x=3.2*b)+dot(17,16,.8,LIGHT,b*.7)
 if key=='monster':
  return group(p[0],a=1.3*s)+group(p[1],sy=1-.7*b**4,cx=7,cy=12)+group(p[2],sy=1-.55*b**6,cx=17,cy=12)+group(p[3],y=.6*math.sin(6*math.pi*t)*b)
 if key=='familiar':
  head=path(f'M6 {3+1.5*s:.3f} L10 7 H14 L18 {3-1.5*s:.3f} L21 12 L18 18 L12 22 L6 18 L3 12 Z',LIGHT)
  return head+p[1]+group(p[2],sy=1-.7*b**5,cx=16,cy=13)+p[3]+dot(20,18-t*4,.6,GOLD,b)
 if key=='search':
  return group(raw,x=.8*math.sin(math.tau*t)*b,y=.8*math.cos(math.tau*t)*b)+glow('M6 8 Q8 5 11 7',b,LIGHT,.8)+glow('M7 10 H11 M9 8 V12',b*.6,RED,.6)
 if key=='health':
  beat=.045*math.sin(4*math.pi*t)*b
  return group(raw,sx=1+beat,sy=1+beat)+dot(5+15*t,11-(3 if .25<t<.4 else -3 if .4<t<.5 else 0),.7,LIGHT,b)
 if key=='defense':
  return group(raw,a=7*s,cx=12,cy=16)+glow(f'M{19+b:.2f} 7 L{22-b:.2f} 10 M20 12 L23 11',b,LIGHT,.8)
 if key=='speed':
  return group(p[0],y=-1.2*b,a=-7*b,cx=10,cy=16)+group(p[1],x=b)+group(p[2],x=-b)+dot(3,18,.7,GOLD,b)+dot(1.5,20,.5,RED,b)
 if key=='lock':
  return group(p[0],a=6*s,cx=12,cy=10)+group(''.join(p[1:]),x=.65*math.sin(6*math.pi*t)*b)
 raise KeyError(key)

def main():
 OUT.mkdir(parents=True,exist_ok=True)
 FRAMES_OUT.mkdir(parents=True,exist_ok=True)
 jobs=[]
 manifest_path=FRAMES_OUT/'manifest.json'
 manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
 for key,(caption,raw) in icons.items():
  description,duration=GESTURES[key]
  frames=[]
  for index in range(FRAMES):
   art=raw if index in [0,FRAMES-1] else motion(key,raw,index/(FRAMES-1))
   frames.append('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'+art+'</svg>')
  jobs.append({'key':key,'frames':frames})
  manifest[key]={'caption':caption,'gesture':description,'duration':duration,'frames':FRAMES,'frame_size':PIXELS,'logical_size':24,'atlas':key+'.png'}
 (ROOT/'.local/artifacts').mkdir(parents=True,exist_ok=True)
 (ROOT/'.local/artifacts/icon-animation-build.json').write_text(json.dumps(jobs,ensure_ascii=False))
 (FRAMES_OUT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
 # A single SpriteFrames bank keeps every atlas statically referenced for export.
 bank=OUT/'icon_animations.tres'
 previous=bank.read_text().splitlines()[0] if bank.exists() else '[gd_resource type="SpriteFrames" format=3]'
 text=previous+'\n\n'
 for key in icons:text+=f'[ext_resource type="Texture2D" path="res://assets/ui/icons/frames/{key}.png" id="atlas_{key}"]\n'
 for key in icons:
  for i in range(FRAMES):
   text+=f'\n[sub_resource type="AtlasTexture" id="{key}_{i}"]\natlas = ExtResource("atlas_{key}")\nregion = Rect2({i%4*PIXELS}, {i//4*PIXELS}, {PIXELS}, {PIXELS})\nfilter_clip = true\n'
 text+='\n[resource]\nanimations = [\n'
 for key in icons:
  info=manifest[key]
  entries=', '.join('{"duration": 1.0, "texture": SubResource("'+key+'_'+str(i)+'")}' for i in range(FRAMES))
  text+='{"frames": ['+entries+f'], "loop": false, "name": &"{key}", "speed": {FRAMES/info["duration"]:.8f}'+'},\n'
 text+=']\n'
 (OUT/'icon_animations.tres').write_text(text)
 # Atlas colors must never bleed between neighboring animation frames.
 for key in icons:
  source=f'res://assets/ui/icons/frames/{key}.png'
  cached=f'res://.godot/imported/{key}.png-{hashlib.md5(source.encode()).hexdigest()}.ctex'
  config=FRAMES_OUT/f'{key}.png.import'
  if config.exists():
   config.write_text(config.read_text().replace('process/fix_alpha_border=true','process/fix_alpha_border=false'))
  else:
   config.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\npath="{cached}"\n\n[deps]\n\nsource_file="{source}"\ndest_files=["{cached}"]\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=false\nprocess/fix_alpha_border=false\nprocess/premult_alpha=false\n')

 print(f'Authored {len(jobs)} distinct gestures, {len(jobs)*FRAMES} vector frames.')
if __name__=='__main__':main()
