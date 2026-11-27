"""Build the layered SVG field-kit gestures; Godot rasterizes 16 vector frames.
Every animation starts/ends at the exact source SVG. No shared moving texture.
"""
from pathlib import Path
import json, math, hashlib
from icon_paths import frame_file, frame_uri, relative
from generate_samurai_icons import icons, LAYERS, svg, path, line, dot, GOLD, LIGHT, RED
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/animations/icons'
FRAMES_OUT=ROOT/'assets/ui/icons/frames'
FRAMES=16
PIXELS=48
GESTURES={
'coin':('方孔铜钱沿竖轴翻转，金属刻面转光',.8),
'wood':('前后木段轻滚，束绳随木料回落',.75),
'iron':('上层铁锭轻落，下层承接震动',.7),
'metal':('矿石上的秘银晶簇浮起，晶面折光',.95),
'hide':('皮革折角舒展，绑带随之摆动',.9),
'dust':('晶尘从袋口缓缓悬起再落下',1.05),
'ash':('灰碗保持不动，两缕烟灰徐徐上升',1.1),
'amber':('琥珀包裹的枝纹透光，亮面偏转',.95),
'weapon':('刀刃划过短弧，刀镡与柄随腕回正',.65),
'member':('旅者轻轻颔首，披肩随呼吸起伏',.8),
'party':('两侧队员靠拢，领队向前一步',.85),
'armor':('胸前甲片起伏，肩带收紧',.8),
'skill':('符印展开，外环逆向回转',.7),
'health':('红色心脏轻缓双拍，亮纹随之起伏',.95),
'defense':('盾面偏转格挡，盾心反射亮光',.75),
'speed':('计时表指针转过一圈归零',.7),
'home':('本阵木门沿门轴打开，内室暖光透出',.85),
'camp':('内外焰独立摇曳，余烬升离木柴',1),
'forge':('锻锤抬起后敲向铁砧，短促火星散开',.8),
'recruit':('招募文书展开，朱色录用印落定',.95),
'book':('右页沿书脊翻过，书签轻晃',.95),
'map':('地图折痕舒展，路线末端地标抬起',.9),
'start':('出征旗迎风展开，足印沿前路迈进',.7),
'upgrade':('升级箭头从底座上升再落稳',.75),
'expand':('屋顶向上抬起，扩建印记放大',.85),
'reward':('行囊口轻张，结绳与收获签摆动',.95),
'save':('旅程卷宗不动，蜡封由高处压下',.8),
'restore':('存档卷页展开，恢复箭头沿弧线回转',.9),
'reset':('沙漏缓缓翻转一周，细沙随之下落',1.05),
'help':('操作卷轴横向展开，问号浮现',.95),
'settings':('旧金属齿轮围绕固定铜轴转动',.9),
'move':('四向罗盘沿拖动轨迹短移回正',.85),
'eye':('眼睑轻合一次，瞳孔回到中央',.95),
'exit':('木门保持开启，箭头穿门向外移动',.85),
'compact':('小窗沿对角线向角落收拢',.8),
'pvp':('两柄练习剑向中心交击后分开',.8),
'room':('客栈木牌绕挂钩轻轻摆动',.95),
'join':('绿色加入箭头穿入木门内侧',.85),
'close':('交叉两笔轻错位，随后严整合拢',.6),
'confirm':('确认勾按笔势轻抬再落稳',.75),
'play':('播放铜标蓄力并向右推进',.65),
'pause':('双竖杆略分开，稳稳停住',.65),
'previous':('纸质前项箭头向左探出后回位',.7),
'next':('纸质后项箭头向右探出后回位',.75),
'search':('镜面沿小弧搜索，镜内扫过亮线',.9),
'lock':('闭锁锁梁轻试后归位，锁孔始终闭合',.75),
'monster':('鬼面眼神眯起，獠牙轻动',.9),
'refresh':('签筒保持稳固，竹签上下错落抽动',.95),
 'training':('木桩草靶受击偏转，横臂随之轻震',.8),
'classes':('弓、杖与刀三类兵器依次舒展',.9),
'history':('结算卷页轻翻，记录表针回转',.9),
'retry':('检查点旗不动，重试环箭绕旗回转',.85),
'replay':('播放符号固定，重播弧线绕其转动',.85),
'back':('返回箭沿弯折方向向左轻移',.75),
'retreat':('白旗轻卷，撤离箭向后退回',.9),
'display':('木框屏幕保持静止，屏内远山轻移',.9),
'pin':('铜图钉向下按入，再轻轻回弹',.7),
'motion':('叶片随风偏转，细风线舒展回收',1),
 'tools':('木工直角尺固定，量规绕支点轻摆',.85),
}
GESTURES['folder']=('账单目录前封轻轻展开，内页可见',.85)
GESTURES['inscription']=('铭纹刀身轻晃，金光沿铭槽流转',.85)
GESTURES['smelt']=('坩埚炭焰跃动，熔金表面起微光',.9)
GESTURES['doctrine']=('兵装研造卷轴微展，墨笔轻点落图',.9)
GESTURES['oil']=('陶釉药瓶轻倾，琥珀油滴晶莹微坠',.9)
GESTURES['almanac']=('和纸历书轻颤，月相金徽浮光',.95)
GESTURES['ema']=('桧木绘马绕红绳挂孔左右轻摆回稳',.95)
GESTURES['tea']=('抹茶陶碗静置，两缕茶烟徐徐上升',1.05)
GESTURES['gift']=('风吕敷礼匣轻抬，顶部金结轻颤',.85)
GESTURES['bond']=('红梅同心结微微舒绽，金穗轻晃',.95)
GESTURES['audio']=('古铜摇铃左右轻摆，清音纹向外荡开',.85)
GESTURES['mute']=('静音朱斜线轻震回正，摇铃静止无声',.75)
GESTURES['export']=('导出铜箭自木匣向上探出再回稳',.8)
GESTURES['import']=('导入翠箭自上方沉入木匣归档',.8)
GESTURES['fast_forward']=('双枚疾风箭标依次向右推进后归位',.7)
GESTURES['bag']=('行囊皮盖轻启，铜扣闪光回扣',.85)
GESTURES['shop']=('万屋暖帘随风轻摆，屋檐微亮',.9)
assert GESTURES.keys()==icons.keys()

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
   frames.append(svg(art))
  jobs.append({'key':key,'atlas':frame_uri(key),'frames':frames})
  manifest[key]={'caption':caption,'gesture':description,'duration':duration,'frames':FRAMES,'frame_size':PIXELS,'logical_size':24,'atlas':relative(key,'frames')}
 (ROOT/'.local/artifacts').mkdir(parents=True,exist_ok=True)
 (ROOT/'.local/artifacts/icon-animation-build.json').write_text(json.dumps(jobs,ensure_ascii=False))
 (FRAMES_OUT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
 # A single SpriteFrames bank keeps every atlas statically referenced for export.
 bank=OUT/'icon_animations.tres'
 previous=bank.read_text().splitlines()[0] if bank.exists() else '[gd_resource type="SpriteFrames" format=3]'
 text=previous+'\n\n'
 for key in icons:text+=f'[ext_resource type="Texture2D" path="{frame_uri(key)}" id="atlas_{key}"]\n'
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
