extends RefCounted
## Shared presentation constants for this surface.


const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const STAT_LABELS := {"hp": "生命", "damage": "攻击", "attack_interval": "间隔", "range": "射程"}
const CLASS_NAMES := {"tank": "重卫", "warrior": "战士", "archer": "射手", "mage": "术士"}
const RETURN_LABELS := {"expedition": "返回远征", "roster": "返回居所", "almanac": "返回历书", "camp": "返回邻里", "camp_neighbors": "返回邻里", "regions": "返回地志", "bag": "返回行囊", "shop": "返回万屋", "forge": "返回锻坊"}
const VOLUME_CYCLE := CodexContract.VALID_VOLUMES
const VOLUME_TABS := [
	{"id": CodexContract.VOLUME_MONSTERS, "label": "魔\n物", "title": "魔物卷", "tip": "魔物卷 · 远征魔物与区域首领", "bg": Color("654c39")},
	{"id": CodexContract.VOLUME_HUMANS, "label": "人\n物", "title": "人物卷", "tip": "人物卷 · 旅团成员与更多人物", "bg": Color("4e5a63")},
	{"id": CodexContract.VOLUME_NEIGHBORS, "label": "邻\n里", "title": "邻里卷", "tip": "邻里卷 · 营地居民与小动物", "bg": Color("5b614b")},
	{"id": CodexContract.VOLUME_ITEMS, "label": "器\n物", "title": "器物卷", "tip": "器物卷 · 资材、补给、礼盒、珍玩与兵装", "bg": Color("7a5b3b")},
	{"id": CodexContract.VOLUME_REGIONS, "label": "地\n志", "title": "地志卷", "tip": "地志卷 · 十大远征地区风貌与关卡", "bg": Color("3f5e5c")},
	{"id": CodexContract.VOLUME_ALMANAC, "label": "岁\n时", "title": "岁时卷", "tip": "岁时卷 · 天象、季候天气、二十四节气与节庆", "bg": Color("72493d")},
]

const BOOK_LEFT := 38.0
const BOOK_TOP := 24.0
const BOOK_RIGHT_MARGIN := 92.0
const BOOK_BOTTOM_MARGIN := 38.0
const SPINE_RATIO := 0.486
const PAGE_PAD_OUTER := 22.0
const PAGE_PAD_GUTTER := 24.0
const PAGE_PAD_TOP := 18.0
const PAGE_PAD_BOTTOM := 18.0
const CARD_GAP_H := 10
const CARD_GAP_V := 12
const MAX_ACTION_CHIPS := 3
const WHEEL_FLIP_COOLDOWN_MS := 220
