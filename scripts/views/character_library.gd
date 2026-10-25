extends RefCounted
## Art catalog only. Gameplay modules bind members with hero.visual_id.
const CATALOG := "res://assets/animations/characters/catalog.json"
const NAMES := {
	"Berserker": "狂战", "Blademaster": "剑客", "Executioner": "判官", "SwordSaint": "剑圣", "Warlord": "战将",
	"Bulwark": "铁卫", "Cavalry": "重骑", "Commander": "统帅", "Paladin": "圣骑",
	"Sorcerer": "法师", "Warlock": "术士", "Necromancer": "死灵法师", "Evoker": "爆破法师",
	"Marksman": "神射手", "Skirmisher": "标枪使", "Assassin": "刺客", "Rogue": "游荡者",
	"Bomber": "投弹手", "Divider": "分裂怪", "Infiltrator": "潜伏者", "Shaman": "咒术师",
	"BladeCaller": "念刃使", "Scout": "斥候", "VoidMage": "虚空术士", "Trickster": "奇袭者", "Colossus": "巨兽",
}
const GROUPS := {"Samurai": "武士", "Knight": "骑士", "Warlock": "术士", "Ranger": "射手", "Assassin": "刺客", "Swamp": "沼泽", "Undead": "亡灵", "Void": "虚空"}
const ACTIONS := {"idle": "待机", "attack": "攻击", "attack1": "攻击一", "attack2": "攻击二", "death": "死亡", "hit": "受击", "walk": "行走", "run": "奔跑", "fall": "下落", "fly": "飞行", "fly_to_fall": "飞行转下落", "bomb": "炸弹", "spore": "孢子", "sword": "飞剑", "poison": "毒雾", "fireball_explode": "火球爆炸", "fireball_move": "火球飞行", "opening": "现身", "transform": "变形", "idle_closed": "待机·闭合", "idle_open": "待机·展开", "idle_transformed": "待机·变形"}
var entries: Dictionary = {}
var _frames: Dictionary = {}
var _bounds: Dictionary = {}
var _preview_extents: Dictionary = {}

func _init() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	for role in catalog.roles:
		entries[str(role.id)] = role

func roles(category: String) -> Array:
	var result: Array = []
	for id in entries:
		if str(id).begins_with(category + "/"):
			result.append(entries[id])
	return result

func title(id: String) -> String:
	return str(NAMES.get(id.get_file(), id.get_file()))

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
			extent = extent.max(bounds(str(role.id), &"idle").size)
		_preview_extents[category] = extent
	return _preview_extents[category]
