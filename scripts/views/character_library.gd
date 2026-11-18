extends RefCounted
## Art catalog only. Gameplay modules bind members with hero.visual_id.
const CATALOG := "res://assets/animations/characters/catalog.json"
const GALLERY_CATALOG := "res://assets/animations/characters/gallery_catalog.json"
const Names = preload("res://scripts/models/character_names.gd")
const CATEGORIES := Names.CATEGORIES
const GROUPS := Names.GROUPS
const ACTIONS := {"acid_explode": "酸液溅射", "arc_attack": "电弧", "bolt_move": "弩矢飞行", "bottle_explode": "药瓶破裂", "charm_song": "海妖哀歌", "death_blast": "炽焰散尽", "death_explosion": "齿轮崩裂", "flame_breath": "冥火吐息", "flash_blind": "致盲闪光", "froststorm": "冰风暴", "ghost_anchor": "幽锚投掷", "ghost_anchor_impact": "幽锚落击", "ghost_anchor_move": "幽锚飞行", "gravitynet_open": "引力网展开", "hook_move": "锁链钩飞行", "laser_aim": "瞄准", "meteor_impact": "陨石落击", "meteor_move": "陨石飞行", "overload_pulse": "磁暴脉冲", "poisonspray_move": "毒液喷射", "rain_of_fire": "陨火降临", "revive": "复生", "rift_static": "地隙停驻", "shell_guard": "合螯格挡", "sporecloud": "孢子云", "starseed_move": "星核飞行", "steam_burst": "排汽", "tomb_static": "石碑静驻", "water_impact": "水弹溅射", "water_move": "水弹飞行", "acid_puddle": "酸蚀池", "attack_bow": "弓射", "bottle_impact": "药瓶碎裂", "bottle_move": "药瓶飞行", "dart_move": "毒镖飞行", "drink_potion": "饮用药剂", "elementburst": "元素迸发", "falcon_attack": "猎鹰啄击", "falcon_fly": "猎鹰盘旋", "fire_wave": "火浪喷射", "fist_impact": "拳劲命中", "ground_fire": "地面余火", "parry": "架势招架", "shell_explode": "炮弹爆裂", "shell_move": "炮弹飞行", "silence_cast": "缄默施咒", "silenceseal": "缄默印", "smoke_cloud": "毒烟", "step_dash": "踏风闪步", "trap_close": "陷阱闭合", "trap_open": "陷阱待发", "trap_poison": "剧毒陷阱", "vanish": "幻影隐匿", "wind_gust": "回旋风", "time_rewind": "时流回溯", "firewhip": "烈焰鞭弧", "whippull": "火鞭拉扯", "blackflame": "黑炎剑气", "lavaeruption": "熔岩喷涌", "eruption": "地裂喷涌", "fireballsmall": "小型火球", "fireballimpact": "火球命中", "hop": "挑衅跳跃", "barnaclearmor": "藤壶石甲", "waterdashvfx": "激流水纹", "waterdash": "激流突刺", "blackink": "深渊黑墨", "ink": "喷吐黑墨", "crawl": "爬行", "tidalwave": "怒海狂涛", "wave": "召唤巨浪", "matrixshield": "偏折力场", "lasershot": "激光微射", "lavaspill": "熔铁火海", "spew": "倾倒铁水", "gearburst": "齿轮爆发", "overload": "全面过载", "springcharge": "发条蓄能", "blackholevfx": "黑洞奇点", "blackhole": "凝聚黑洞", "phasetrail": "虚化残迹", "phase": "幽魂虚化", "mudpuddle": "泥泞沼泽", "pounce": "飞扑", "serumvfx": "活性血清", "heal": "注入血清", "bombmove": "跳雷飞行", "bombexplode": "集束爆炸", "poisonbottlemove": "毒瓶飞行", "poisonbottleimpact": "毒瓶破裂", "gascloud": "毒气云", "toss": "投掷毒瓶", "goldbarrier": "金刚壁垒", "shield": "护盾", "winespray": "酒雾喷洒", "drink": "饮酒回劲", "shuriken": "手里剑飞行", "logdecoy": "替身木桩", "shurikenthrow": "散射手里剑", "shadowstep": "暗影步", "runfast": "疾跑", "sniperarrow": "狙击重箭", "arrowimpact": "重箭命中", "aimvfx": "鹰眼瞄准", "arcaneshield": "奥术屏障", "arcaneburst": "奥术反冲", "hover": "悬浮移动", "lightningstrike": "雷霆轰击", "float": "浮空移动", "meteormove": "流星飞行", "meteorexplode": "流星爆裂", "burningground": "灼烧火海", "battleflag": "战旗飘扬", "flagplant": "插下战旗", "holybeam": "圣光十字", "block": "架戟格挡", "groundshatter": "碎地冲击", "dash": "居合突进", "flying_idle": "浮空待机", "float_idle": "漂浮待机", "frost_shield": "凝聚冰盾", "healing_flap": "治愈振翅", "wish_buff": "许愿祝福", "frost_breath": "寒气吐息", "ice_shield": "冰盾", "pollen": "磷粉散射", "healing_dust": "治疗磷粉", "orb_move": "光弹飞行", "orb_impact": "光弹命中", "wish_sigil": "祝福星纹", "move": "移动", "crouch": "蹲伏", "slide": "滑铲", "roll": "翻滚", "jump": "跳跃", "sitting": "坐下", "sleeping": "睡眠", "laying": "卧伏", "howl": "嚎叫", "cast": "施法", "charge": "冲锋", "smoke": "烟幕", "trap_place": "布设陷阱", "frost_cast": "极寒风暴", "spin": "旋风斩", "tomb_place": "树立墓碑", "gravity_net": "引力网", "infest": "寄生", "rift_open": "撕裂地隙", "spore_aura": "孢子雾", "arrow_move": "箭矢飞行", "arrow_static": "箭矢停驻", "run_fast": "疾跑", "attack3": "攻击三", "idle": "待机", "attack": "攻击", "attack1": "攻击一", "attack2": "攻击二", "death": "死亡", "hit": "受击", "walk": "行走", "run": "奔跑", "fall": "下落", "fly": "飞行", "fly_to_fall": "飞行转下落", "bomb": "炸弹", "spore": "孢子", "sword": "飞剑", "poison": "毒雾", "fireball_explode": "火球爆炸", "fireball_move": "火球飞行", "opening": "现身", "transform": "变形", "idle_closed": "待机·闭合", "idle_open": "待机·展开", "idle_transformed": "待机·变形"}
var entries: Dictionary = {}
var _frames: Dictionary = {}
var _bounds: Dictionary = {}
var _preview_extents: Dictionary = {}
var _animation_extents: Dictionary = {}

func _init(include_generated := false) -> void:
	var path := GALLERY_CATALOG if include_generated else CATALOG
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for role in catalog.roles:
		if CATEGORIES.has(str(role.id).get_slice("/", 0)):
			entries[str(role.id)] = role

func roles(category: String) -> Array:
	var result: Array = []
	for id in entries:
		if str(id).begins_with(category + "/") and not entries[id].has("parent_id"):
			result.append(entries[id])
	return result

func title(id: String) -> String:
	return Names.title(id)

func group_title(id: String) -> String:
	return Names.group_title(id)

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
				var texture := resource.get_frame_texture(action, index)
				var used: Rect2 = texture.get_meta("pose_bounds") if texture.has_meta("pose_bounds") else Rect2(texture.get_image().get_used_rect())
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
