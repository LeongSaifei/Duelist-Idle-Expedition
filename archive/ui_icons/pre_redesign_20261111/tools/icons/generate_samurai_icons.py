"""Rebuild the project's original 24px samurai UI icons; no external packages."""
from pathlib import Path
import json, hashlib

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/ui/icons/source'
INK, GOLD, LIGHT, RED, STEEL = '#302b2b', '#c5aa76', '#efe0ba', '#ab5748', '#91aaa5'

def path(d, fill=GOLD):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="1" stroke-linejoin="miter"/>'
def rect(x,y,w,h,fill=GOLD):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" stroke="{INK}" stroke-width="1"/>'
def line(d, color=LIGHT, width=1):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"/>'

katana = path('M8 16 L17 4 L21 2 L20 7 L10 18 Z', STEEL)+line('M10 15 L19 4')+path('M5 14 L12 19 L10 21 L3 16 Z')+path('M5 17 L8 19 L4 23 L1 21 Z',RED)
kabuto = path('M4 14 L6 7 L10 5 L14 5 L18 7 L20 14 L17 17 L7 17 Z',STEEL)+path('M3 3 L8 8 L12 6 L16 8 L21 3 L19 10 L14 12 L10 12 L5 10 Z')+rect(9,13,6,6,INK)+path('M4 14 L8 15 L8 21 L3 19 Z',RED)+path('M16 15 L20 14 L21 19 L16 21 Z',RED)+line('M10 15 H14')
flag = rect(4,2,2,20,STEEL)+path('M6 3 H20 L18 8 L20 13 H6 Z',RED)+path('M10 6 H15 V10 H10 Z')
scroll = rect(5,5,14,14,LIGHT)+rect(3,3,3,18)+rect(18,3,3,18)+line('M8 8 H16 M8 11 H14 M8 14 H16',RED)
torii = path('M2 3 L12 5 L22 3 L21 7 H3 Z',RED)+rect(5,7,3,15,RED)+rect(16,7,3,15,RED)+rect(2,10,20,3)+rect(10,7,4,3)
icons = {
 'home': ('本阵',path('M2 11 L12 3 L22 11 H19 V21 H5 V11 Z',RED)+path('M2 11 L12 3 L22 11 L19 12 L12 7 L5 12 Z')+rect(10,14,4,7,INK)),
 'weapon': ('太刀',katana),
 'member': ('武者',kabuto),
 'party': ('阵容',path('M2 8 L6 4 L10 8 V12 H2 Z',STEEL)+path('M14 8 L18 4 L22 8 V12 H14 Z',STEEL)+path('M6 17 L8 12 L12 10 L16 12 L18 17 V22 H6 Z',RED)+path('M8 12 L6 8 L12 10 L18 8 L16 12 Z')+line('M10 16 H14 M10 19 H14')),
 'recruit': ('招募',flag),
 'book': ('图鉴',path('M2 5 L10 4 L12 6 L14 4 L22 5 V20 L14 19 L12 21 L10 19 L2 20 Z',LIGHT)+line('M12 6 V20',RED)+line('M5 8 H9 M5 11 H9 M15 8 H19 M15 11 H19',GOLD)),
 'coin': ('金币',path('M7 2 H17 L22 7 V17 L17 22 H7 L2 17 V7 Z')+path('M10 9 H15 V15 H9 V9 Z',INK)+line('M5 8 L8 5 H16 M19 16 L16 19 H8',LIGHT)),
 'wood': ('木材',path('M3 14 L13 4 L20 6 L22 13 L12 22 L5 20 Z',RED)+path('M3 14 L10 15 L12 22 L5 20 Z')+line('M7 14 L16 5 M11 17 L20 9 M6 17 L9 18',LIGHT)),
 'iron': ('铁锭',path('M3 12 L7 6 H18 L22 12 L19 19 H5 Z',STEEL)+path('M3 12 H16 L19 19 H5 Z','#65746c')+line('M7 8 H17 M17 12 L20 8',LIGHT)),
 'metal': ('秘银',path('M12 2 L19 7 L21 15 L12 22 L3 15 L5 7 Z',STEEL)+line('M12 3 L8 10 L12 21 L16 10 Z M5 8 L16 10 L20 15',LIGHT)),
 'hide': ('兽皮',path('M5 3 L9 5 H15 L19 3 L22 7 L18 11 L20 20 L15 22 L12 19 L9 22 L4 20 L6 11 L2 7 Z','#9b7050')+path('M8 7 H16 L15 17 L12 15 L9 17 Z','#c3a276')+line('M9 9 L11 12 M15 9 L13 12',INK)),
 'dust': ('晶尘',path('M4 13 H20 L18 21 H6 Z',STEEL)+path('M12 2 L16 7 L12 12 L8 7 Z','#9587a3')+path('M5 6 L7 8 L5 10 L3 8 Z',LIGHT)+line('M10 16 H15',LIGHT)),
 'ash': ('圣灰',path('M3 13 H21 L18 21 H6 Z','#765b48')+path('M4 13 L8 10 L12 12 L15 9 L20 13 Z',LIGHT)+line('M10 8 Q7 5 11 2 M15 7 Q18 4 15 2',STEEL)+line('M8 17 H16',GOLD)),
 'amber': ('琥珀脂',path('M12 2 L18 9 L20 15 L17 21 H7 L4 15 L6 9 Z','#b47d3b')+path('M12 6 L15 12 L16 17 L12 19 L8 17 L9 12 Z','#ddb776')+line('M9 10 L7 15 M15 13 L14 16',LIGHT)),
 'armor': ('胴甲',path('M6 3 L10 5 H14 L18 3 L22 8 L18 12 V21 H6 V12 L2 8 Z',RED)+rect(8,7,8,12)+line('M8 10 H16 M8 13 H16 M8 16 H16',INK)),
 'accessory': ('御守',path('M7 8 L12 4 L17 8 L19 21 H5 Z',RED)+path('M9 11 H15 V17 H9 Z',LIGHT)+line('M12 4 V2 H17 V6 H12',GOLD)),
 'skill': ('战技',path('M12 2 L14 9 L22 6 L17 12 L22 18 L14 16 L12 23 L9 16 L2 18 L7 12 L2 6 L10 9 Z',RED)+path('M12 7 L16 12 L12 17 L8 12 Z')),
 'forge': ('锻造',path('M3 14 H21 L17 18 V21 H7 V18 Z',STEEL)+path('M9 2 L17 7 L14 11 L6 6 Z')+path('M9 7 L12 9 L6 16 L3 14 Z',RED)),
 'camp': ('营火',path('M11 2 L17 8 L16 11 L20 9 L21 16 L17 21 H7 L3 16 L6 8 L9 12 Z',RED)+path('M12 10 L16 17 L13 21 H10 L8 17 Z')+line('M3 22 H21',GOLD,2)),
 'pvp': ('切磋',katana+path('M3 2 L7 4 L18 18 L16 20 L4 7 Z',LIGHT)+path('M14 18 L19 14 L21 16 L16 21 Z',RED)),
 'settings': ('设置',path('M3 4 H21 V20 H3 Z',STEEL)+line('M6 8 H18 M6 12 H18 M6 16 H18',INK,2)+rect(8,6,3,4)+rect(14,10,3,4,RED)+rect(7,14,3,4)),
 'save': ('存档',scroll+rect(11,12,6,6,RED)+line('M13 14 H15 V16 H13 Z')),
 'move': ('拖动',path('M12 1 L16 5 H13 V11 H19 V8 L23 12 L19 16 V13 H13 V19 H16 L12 23 L8 19 H11 V13 H5 V16 L1 12 L5 8 V11 H11 V5 H8 Z')),
 'eye': ('隐藏',path('M2 12 L7 6 H17 L22 12 L17 18 H7 Z',LIGHT)+path('M9 8 H15 L17 12 L15 16 H9 L7 12 Z',RED)+rect(11,10,2,4,INK)),
 'exit': ('退出',torii+path('M11 14 H17 V11 L22 16 L17 21 V18 H11 Z',LIGHT)),
 'compact': ('悬浮窗',rect(2,3,20,17,STEEL)+rect(3,4,18,3,RED)+rect(11,11,10,9)+line('M14 14 H18 V18',INK)),
 'map': ('关卡',path('M2 5 L8 3 L16 6 L22 3 V19 L16 22 L8 19 L2 21 Z',LIGHT)+line('M8 3 V19 M16 6 V22',GOLD)+path('M9 9 L12 7 L15 9 L15 12 L12 16 L9 12 Z',RED)),
 'start': ('出发',torii+path('M10 13 L18 17 L10 22 Z',LIGHT)),
 'upgrade': ('修习',path('M12 2 L21 11 H16 V21 H8 V11 H3 Z')+line('M11 8 H13 V18',LIGHT)+rect(3,21,18,2,RED)),
 'expand': ('扩建',path('M2 12 L12 3 L22 12 Z',RED)+rect(5,12,14,9)+path('M10 13 H14 V16 H17 V19 H14 V22 H10 V19 H7 V16 H10 Z',LIGHT)),
 'reward': ('收益',path('M4 9 H20 V21 H4 Z')+rect(3,6,18,4,RED)+rect(10,6,4,15,RED)+path('M12 6 L7 2 L4 4 L7 6 Z',LIGHT)+path('M12 6 L17 2 L20 4 L17 6 Z',LIGHT)),
 'restore': ('恢复',path('M4 9 L10 4 H17 L21 9 V17 L16 21 H8 L4 17 L7 14 L10 18 H15 L18 15 V10 L15 7 H11 L8 10 L12 12 H2 V2 Z')),
 'reset': ('重置',path('M5 3 H19 V7 H17 L14 12 L17 17 H19 V21 H5 V17 H7 L10 12 L7 7 H5 Z',STEEL)+path('M8 6 H16 L12 11 Z')+path('M12 14 L16 19 H8 Z',RED)),
 'help': ('指南',scroll+line('M10 8 H14 V11 L12 13 V14 M12 16 V17',RED,2)),
 'close': ('关闭',path('M5 3 L12 10 L19 3 L22 6 L15 13 L21 19 L18 22 L12 16 L6 22 L3 19 L9 13 L2 6 Z',RED)),
 'confirm': ('确认',path('M2 12 L6 8 L10 13 L19 3 L23 7 L10 22 Z')),
 'play': ('播放',path('M7 3 L22 12 L7 21 Z')),
 'pause': ('暂停',rect(5,3,5,18)+rect(14,3,5,18,RED)),
 'previous': ('前页',path('M16 2 L5 12 L16 22 L20 18 L13 12 L20 6 Z')),
 'next': ('后页',path('M8 2 L19 12 L8 22 L4 18 L11 12 L4 6 Z')),
 'room': ('房间',torii+rect(10,15,4,6,LIGHT)),
 'join': ('加入',torii+path('M1 15 H8 V12 L13 17 L8 22 V19 H1 Z',LIGHT)),
 'monster': ('妖异',path('M3 2 L9 7 H15 L21 2 L20 16 L16 22 H8 L4 16 Z',RED)+path('M6 10 L10 12 L8 14 L5 12 Z',LIGHT)+path('M18 10 L14 12 L16 14 L19 12 Z',LIGHT)+line('M9 18 H15 M10 16 V20 M14 16 V20',INK)),
 'familiar': ('灵宠',path('M6 3 L10 7 H14 L18 3 L21 12 L18 18 L12 22 L6 18 L3 12 Z',LIGHT)+path('M5 11 L10 13 L8 15 Z',RED)+path('M19 11 L14 13 L16 15 Z',RED)+path('M10 17 H14 L12 20 Z',INK)),
 'search': ('检索',path('M5 3 H13 L17 7 V14 L13 18 H5 L1 14 V7 Z',STEEL)+path('M5 6 H12 L14 8 V13 L12 15 H5 L4 13 V8 Z',INK)+path('M15 15 L22 21 L20 23 L13 17 Z',RED)),
 'health': ('生命',path('M12 6 L8 2 L3 3 L1 9 L4 15 L12 22 L20 15 L23 9 L21 3 L16 2 Z',RED)+line('M5 11 H9 L11 7 L14 16 L16 11 H20',LIGHT)),
 'defense': ('防御',path('M3 4 L12 1 L21 4 V13 L18 19 L12 23 L6 19 L3 13 Z',STEEL)+path('M7 7 L12 5 L17 7 V13 L12 18 L7 13 Z')+line('M12 7 V16',LIGHT)),
 'speed': ('行动',path('M2 10 L14 3 L22 8 L10 16 Z',LIGHT)+path('M10 16 L14 18 L22 10 L21 17 L14 22 L5 19 Z',RED)+line('M1 5 H8 M1 17 H5',GOLD,2)),
 'lock': ('未解锁',path('M6 11 V6 L9 2 H15 L18 6 V11 H15 V7 L13 5 H11 L9 7 V11 Z',STEEL)+rect(4,10,16,12)+rect(11,14,2,5,INK)),
}

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    for key, (_, art) in icons.items():
        (OUT/f'{key}.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">{art}</svg>\n')
    manifest_path = OUT/'manifest.json'
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    manifest.update({k:v[0] for k,v in icons.items()})
    manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    for svg in OUT.glob('*.svg'):
        config=svg.with_suffix('.svg.import')
        if config.exists():
            config.write_text(config.read_text().replace('svg/scale=1.0','svg/scale=2.0'))
        else:
            source='res://'+str(svg.relative_to(ROOT))
            cached='res://.godot/imported/'+svg.name+'-'+hashlib.md5(source.encode()).hexdigest()+'.ctex'
            config.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\npath="{cached}"\n\n[deps]\n\nsource_file="{source}"\ndest_files=["{cached}"]\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=false\nprocess/fix_alpha_border=true\nsvg/scale=2.0\n')
    print(f'Generated {len(icons)} icons in {OUT}')

if __name__=='__main__':
    main()
