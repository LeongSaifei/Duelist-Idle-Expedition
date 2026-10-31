extends RefCounted
## Art catalog only. Gameplay modules bind members with hero.visual_id.
const CATALOG := "res://assets/animations/characters/catalog.json"
const GALLERY_CATALOG := "res://assets/animations/characters/gallery_catalog.json"
const CATEGORIES := {"Humans": "人类", "Monsters": "怪物", "Familiars": "灵宠"}
const NAMES := {
	"Berserker": "狂战", "Blademaster": "剑客", "Executioner": "判官", "SwordSaint": "剑圣", "Warlord": "战将",
	"Bulwark": "铁卫", "Cavalry": "重骑", "Commander": "统帅", "Paladin": "圣骑",
	"Sorcerer": "法师", "Warlock": "术士", "Necromancer": "死灵法师", "Evoker": "爆破法师",
	"Marksman": "神射手", "Skirmisher": "标枪使", "Assassin": "刺客", "Rogue": "游荡者",
	"Bomber": "投弹手", "Divider": "分裂怪", "Infiltrator": "潜伏者", "Shaman": "咒术师",
	"BladeCaller": "念刃使", "Scout": "斥候", "VoidMage": "虚空术士", "Trickster": "奇袭者", "Colossus": "巨兽",
}
const EXTRA_NAMES := {
	"FlameDancer": "烈焰魅魔",
	"BrimstoneDemon": "硫磺魔将",
	"MagmaColossus": "熔岩巨神",
	"FireImp": "烈焰炎鬼",
	"BarnacleGolem": "藤壶魔像",
	"DeepseaHunter": "深渊猎手",
	"Krakenspawn": "海妖幼体",
	"TideCaller": "潮汐先知",
	"ShieldDrone": "护盾工蜂",
	"FlameAutomaton": "炽炉傀儡",
	"ClockworkKing": "机巧工皇",
	"GearProwler": "齿轮潜伏",
	"VoidBehemoth": "虚空巨怪",
	"Wraith": "幽魂恶鬼",
	"MireFiend": "泥沼魔怪",
	"TigerClaw": "虎拳煞",
	"PlagueDoctor": "鸟嘴医者",
	"Bapper": "投弹工匠",
	"Toxicologist": "萃毒师",
	"ZenMaster": "禅心尊者",
	"DrunkenFist": "醉拳宗师",
	"Shinobi": "影忍",
	"Nightstalker": "夜行猎手",
	"Sharpshooter": "狙击手",
	"Archon": "执政官",
	"Electromancer": "雷鸣术士",
	"Pyromancer": "火炎术士",
	"Banneret": "执旗官",
	"Crusader": "十字军",
	"Guardian": "禁卫",
	"Kensei": "破军",
	"Abomination": "憎恶巨怪",
	"Banshee": "哀恸女妖",
	"DreadKnight": "天灾死骑",
	"Lich": "天灾巫妖",
	"BoneReaper": "白骨收割",
	"GraveDigger": "掘墓人",
	"RiftStalker": "裂隙刃魔",
	"AbyssTentacle": "深渊触手",
	"AstralDevourer": "星界噬者",
	"CosmicWeaver": "星界织机",
	"VoidLarva": "虚空幼虫",
	"RiftColossus": "裂隙巨神",
	"Basilisk": "石化巨蜥",
	"BogHag": "沼泽巫妪",
	"Hydra": "毒沼九头",
	"FungalGiant": "菌丝巨人",
	"Ballista": "重弩士",
	"Trapper": "荒原陷捕",
	"Windrunner": "风行者",
	"ShadowBlade": "影刃",
	"Poisoner": "剧毒使",
	"Duelist": "决斗家",
	"WarBear": "战熊",
	"SilverWolf": "银狼",
	"IronBoar": "铁鬃野猪",
	"SpiritStag": "灵鹿",
	"StormHawk": "雷鹰",
	"Treant": "树精守卫",
	"MadChemist": "疯狂炼金",
	"Pyromaniac": "纵火师",
	"PhantomThief": "幻影怪盗",
	"Inquisitor": "审判官",
	"IronFist": "铁拳",
	"WindDancer": "风舞者",
	"Cannoneer": "炮手",
	"Falconer": "驯鹰师",
	"Spellblade": "魔刃武士",
	"Ronin": "浪人",
	"Chronomancer": "时序法师",
	"AnglerCultist": "灯笼教徒",
	"CrabBrute": "巨钳蟹卫",
	"DrownedCaptain": "溺亡船长",
	"Siren": "海妖",
	"ClockworkSniper": "发条狙手",
	"SawbladeScamp": "锯刃小鬼",
	"SteamGoliath": "蒸汽巨像",
	"TeslaCore": "雷电核心",
	"Hellhound": "地狱猎犬",
	"PitLord": "深渊领主",
	"FlameDrake": "烈焰幼龙",
	"FrostWyrmling": "冰霜雏龙",
	"Disruptor": "干扰灵猫",
	"Enchanter": "魅惑灵猫",
	"FortunePriest": "祈福灵猫",
	"NightBlade": "夜刃灵猫",
	"Titan": "泰坦灵猫",
	"JadeMoth": "青翠仙蝶",
	"LanternDjinn": "古灯神怪",
	"Bodyguard": "护卫战犬",
	"IcePaladin": "冰甲战犬",
	"Priest": "祭司战犬",
	"ShockTrooper": "突击战犬",
	"WarBrawler": "斗士战犬",
	"WarRanger": "游猎战犬",
	"ArmoredPangolin": "铁甲穿山",
	"LavaLizard": "熔岩蜥蜴",
	"ShadowBat": "暗影蝙蝠",
	"SnowOwl": "雪鸮",
	"StaffMonkey": "棍猿",
	"ThunderFox": "雷狐",
}
const GROUPS := {"Samurai": "武士", "Knight": "骑士", "Warlock": "术士", "Ranger": "射手", "Assassin": "刺客", "Swamp": "沼泽", "Undead": "亡灵", "Void": "虚空", "Alchemist": "炼金", "Monk": "武僧", "Abyssal": "深海", "Clockwork": "发条", "Inferno": "炼狱", "Dragonkin": "龙裔", "Feline": "灵猫", "Spirits": "精灵", "Warhound": "战犬", "Wilderness": "山野"}
const ACTIONS := {"firewhip": "烈焰鞭弧", "whippull": "火鞭拉扯", "blackflame": "黑炎剑气", "lavaeruption": "熔岩喷涌", "eruption": "地裂喷涌", "fireballsmall": "小型火球", "fireballimpact": "火球命中", "hop": "挑衅跳跃", "barnaclearmor": "藤壶石甲", "waterdashvfx": "激流水纹", "waterdash": "激流突刺", "blackink": "深渊黑墨", "ink": "喷吐黑墨", "crawl": "爬行", "tidalwave": "怒海狂涛", "wave": "召唤巨浪", "matrixshield": "偏折力场", "lasershot": "激光微射", "lavaspill": "熔铁火海", "spew": "倾倒铁水", "gearburst": "齿轮爆发", "overload": "全面过载", "springcharge": "发条蓄能", "blackholevfx": "黑洞奇点", "blackhole": "凝聚黑洞", "phasetrail": "虚化残迹", "phase": "幽魂虚化", "mudpuddle": "泥泞沼泽", "pounce": "猛虎飞扑", "serumvfx": "活性血清", "heal": "注入血清", "bombmove": "跳雷飞行", "bombexplode": "集束爆炸", "poisonbottlemove": "毒瓶飞行", "poisonbottleimpact": "毒瓶破裂", "gascloud": "毒气云", "toss": "投掷毒瓶", "goldbarrier": "金刚壁垒", "shield": "护身结印", "winespray": "酒雾喷洒", "drink": "饮酒回劲", "shuriken": "手里剑飞行", "logdecoy": "替身木桩", "shurikenthrow": "散射手里剑", "shadowstep": "暗影步", "runfast": "疾跑", "sniperarrow": "狙击重箭", "arrowimpact": "重箭命中", "aimvfx": "鹰眼瞄准", "arcaneshield": "奥术屏障", "arcaneburst": "奥术反冲", "hover": "悬浮移动", "lightningstrike": "雷霆轰击", "float": "浮空移动", "meteormove": "流星飞行", "meteorexplode": "流星爆裂", "burningground": "灼烧火海", "battleflag": "战旗飘扬", "flagplant": "插下战旗", "holybeam": "圣光十字", "block": "架戟格挡", "groundshatter": "碎地冲击", "dash": "居合突进", "flying_idle": "浮空待机", "float_idle": "漂浮待机", "frost_shield": "凝聚冰盾", "healing_flap": "治愈振翅", "wish_buff": "许愿祝福", "frost_breath": "寒气吐息", "ice_shield": "冰盾", "pollen": "磷粉散射", "healing_dust": "治疗磷粉", "orb_move": "光弹飞行", "orb_impact": "光弹命中", "wish_sigil": "祝福星纹", "move": "移动", "crouch": "蹲伏", "slide": "滑铲", "roll": "翻滚", "jump": "跳跃", "sitting": "坐下", "sleeping": "睡眠", "laying": "卧伏", "howl": "嚎叫", "cast": "施法", "charge": "冲锋", "smoke": "烟幕", "trap_place": "布设陷阱", "frost_cast": "极寒风暴", "spin": "旋风斩", "tomb_place": "树立墓碑", "gravity_net": "引力网", "infest": "寄生", "rift_open": "撕裂地隙", "spore_aura": "孢子雾", "arrow_move": "箭矢飞行", "arrow_static": "箭矢停驻", "run_fast": "疾跑", "attack3": "攻击三", "idle": "待机", "attack": "攻击", "attack1": "攻击一", "attack2": "攻击二", "death": "死亡", "hit": "受击", "walk": "行走", "run": "奔跑", "fall": "下落", "fly": "飞行", "fly_to_fall": "飞行转下落", "bomb": "炸弹", "spore": "孢子", "sword": "飞剑", "poison": "毒雾", "fireball_explode": "火球爆炸", "fireball_move": "火球飞行", "opening": "现身", "transform": "变形", "idle_closed": "待机·闭合", "idle_open": "待机·展开", "idle_transformed": "待机·变形"}
var entries: Dictionary = {}
var _frames: Dictionary = {}
var _bounds: Dictionary = {}
var _preview_extents: Dictionary = {}
var _animation_extents: Dictionary = {}

func _init(include_generated := false) -> void:
	var path := GALLERY_CATALOG if include_generated else CATALOG
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for role in catalog.roles:
		entries[str(role.id)] = role

func roles(category: String) -> Array:
	var result: Array = []
	for id in entries:
		if str(id).begins_with(category + "/") and not entries[id].has("parent_id"):
			result.append(entries[id])
	return result

func title(id: String) -> String:
	return str(EXTRA_NAMES.get(id.get_file(), NAMES.get(id.get_file(), id.get_file())))

func group_title(id: String) -> String:
	return str(GROUPS.get(id.get_slice("/", 1), id.get_slice("/", 1)))

func frames(id: String) -> SpriteFrames:
	if not entries.has(id):
		return null
	if not _frames.has(id):
		_frames[id] = load(entries[id].resource) as SpriteFrames
	return _frames[id]

func bounds(id: String, action: StringName) -> Rect2:
	var key := id + ":" + str(action)
	if not _bounds.has(key):
		var resource := frames(id)
		var area := Rect2()
		if resource != null and resource.has_animation(action):
			for index in resource.get_frame_count(action):
				var used := Rect2(resource.get_frame_texture(action, index).get_image().get_used_rect())
				if used.has_area():
					area = area.merge(used) if area.has_area() else used
		_bounds[key] = area
	return _bounds[key]

## A shared pixel ruler keeps each category's source-art size relationships.
## Use visible idle art so transparent padding cannot change the ruler.
func preview_extent(category: String) -> Vector2:
	if not _preview_extents.has(category):
		var extent := Vector2.ONE
		for role in roles(category):
			extent = extent.max(bounds(str(role.id), default_action(str(role.id))).size / pixel_density(str(role.id)))
		_preview_extents[category] = extent
	return _preview_extents[category]

func default_action(id: String) -> StringName:
	var resource := frames(id)
	if resource == null:
		return &""
	if resource.has_animation(&"idle"):
		return &"idle"
	var names := resource.get_animation_names()
	return names[0] if not names.is_empty() else &""

func effects(id: String) -> Array:
	var result: Array = []
	for entry in entries.values():
		if entry.get("parent_id", "") == id:
			result.append(entry)
	return result


func pixel_density(id: String) -> float:
	return maxf(1.0, float(entries.get(id, {}).get("pixel_density", 1.0)))

## One shared canvas ruler for every actor and every action in a category.
func animation_extent(category: String) -> Vector2:
	if not _animation_extents.has(category):
		var extent := Vector2.ONE
		for role in roles(category):
			var id := str(role.id)
			for animation in role.animations:
				extent = extent.max(bounds(id,str(animation.name)).size/pixel_density(id))
		_animation_extents[category] = extent
	return _animation_extents[category]
