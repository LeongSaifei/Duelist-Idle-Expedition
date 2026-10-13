extends RefCounted
## Data-only definitions: extend these tables to add classes and regions.

const HEROES = [
	{"id": "knight", "name": "莱恩", "job": "守卫", "role": "前排 · 坚守", "hp": 210, "atk": 15, "def": 7, "interval": 1.5, "color": "84b5cf", "skill": "盾击", "detail": "每第 4 次攻击造成双倍伤害。"},
	{"id": "ranger", "name": "希尔", "job": "游侠", "role": "后排 · 速射", "hp": 122, "atk": 22, "def": 2, "interval": 1.05, "color": "9bc383", "skill": "连射", "detail": "每第 4 次攻击连射，造成双倍伤害。"},
	{"id": "cleric", "name": "露米", "job": "牧师", "role": "后排 · 治愈", "hp": 140, "atk": 12, "def": 3, "interval": 1.6, "color": "ebcd87", "skill": "星光祈祷", "detail": "每第 3 次行动治疗生命比例最低的队友。"},
	{"id": "mage", "name": "薇拉", "job": "法师", "role": "后排 · 群攻", "hp": 105, "atk": 30, "def": 1, "interval": 1.9, "color": "b49ed8", "skill": "流星火花", "detail": "每第 3 次攻击对全体敌人造成伤害。"},
	{"id": "rogue", "name": "夜雀", "job": "刺客", "role": "前排 · 爆发", "hp": 135, "atk": 25, "def": 3, "interval": 1.2, "color": "d69bad", "skill": "影袭", "detail": "每第 4 次攻击造成三倍伤害。"},
	{"id": "warden", "name": "奥恩", "job": "森卫", "role": "前排 · 厚甲", "hp": 280, "atk": 12, "def": 11, "interval": 1.8, "color": "c7a67c", "skill": "树皮恢复", "detail": "每第 3 次攻击恢复自身生命。"}
]
const REGIONS = [
	{"name": "风语林地", "subtitle": "WHISPERING WOODS", "enemy": "苔原史莱姆", "boss": "古树守望者", "hp": 72, "atk": 10, "gold": 24, "wood": 4, "color": "76ad87"},
	{"name": "琥珀荒原", "subtitle": "AMBER HIGHLANDS", "enemy": "荒原掠夺者", "boss": "琥珀石像", "hp": 175, "atk": 19, "gold": 48, "wood": 8, "color": "c8a46d"},
	{"name": "暮色遗迹", "subtitle": "TWILIGHT RUINS", "enemy": "遗迹幽影", "boss": "星陨看守者", "hp": 335, "atk": 30, "gold": 82, "wood": 14, "color": "a49ccc"}
]
const MAX_LEVEL = 50
const MAX_GEAR = 10
const MAX_CAMP = 20

static func hero(id: String) -> Dictionary:
	for item in HEROES:
		if item.id == id:
			return item
	return {}

static func starting_state() -> Dictionary:
	var roster: Array = []
	for id in ["knight", "ranger", "cleric"]:
		roster.append({"id": id, "level": 1, "gear": 0})
	return {"version": 1, "gold": 160, "wood": 25, "camp": 1, "region": 0,
		"unlocked": 0, "stage": 1, "wins": 0, "roster": roster,
		"party": ["knight", "ranger", "cleric"], "auto_advance": true,
		"last_seen": int(Time.get_unix_time_from_system())}

static func stats(member: Dictionary) -> Dictionary:
	var base: Dictionary = hero(member.id)
	var level: int = int(member.level) - 1
	var gear: int = int(member.gear)
	return {"hp": int(base.hp) + level * 24 + gear * 12,
		"atk": int(base.atk) + level * 5 + gear * 7,
		"def": int(base.def) + level * 2 + gear * 2,
		"interval": float(base.interval)}

static func level_cost(member: Dictionary) -> int:
	return 35 + int(member.level) * 25

static func forge_cost(member: Dictionary) -> int:
	return 12 + int(member.gear) * 10

static func recruit_cost(roster_size: int) -> int:
	return 180 + maxi(0, roster_size - 3) * 120
