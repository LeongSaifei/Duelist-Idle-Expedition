extends RefCounted
## Data-only definitions: extend these tables to add classes and regions.

## 成长曲线通过策略对象提供，换曲线不需要改模型与界面。
const Growth = preload("res://scripts/models/growth_curve.gd")
const CURVE_KIND := Growth.KIND_EXPONENTIAL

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

const MAX_LEVEL := 50
const MAX_GEAR := 10
const MAX_CAMP := 20

## 成就表：只描述"已经做到的事"，不给数值奖励，因此不影响平衡。
## kind 决定判定口径，见 achievements.gd 的 _progress。
const ACHIEVEMENTS = [
	{"id": "first_party", "name": "初结旅团", "desc": "招募第 4 名成员", "kind": "roster", "goal": 4},
	{"id": "full_roster", "name": "群英荟萃", "desc": "集齐全部 6 名成员", "kind": "roster", "goal": 6},
	{"id": "level_5", "name": "小有所成", "desc": "任意成员达到 Lv.5", "kind": "any_level", "goal": 5},
	{"id": "level_10", "name": "独当一面", "desc": "任意成员达到 Lv.10", "kind": "any_level", "goal": 10},
	{"id": "level_25", "name": "旅团中坚", "desc": "任意成员达到 Lv.25", "kind": "any_level", "goal": 25},
	{"id": "level_50", "name": "登峰造极", "desc": "任意成员达到 Lv.50", "kind": "any_level", "goal": 50},
	{"id": "gear_5", "name": "初试锋芒", "desc": "任意成员装备强化到 +5", "kind": "any_gear", "goal": 5},
	{"id": "gear_10", "name": "百炼成钢", "desc": "任意成员装备强化到 +10", "kind": "any_gear", "goal": 10},
	{"id": "camp_5", "name": "薪火渐旺", "desc": "营火扩建到 Lv.5", "kind": "camp", "goal": 5},
	{"id": "camp_10", "name": "灯火可亲", "desc": "营火扩建到 Lv.10", "kind": "camp", "goal": 10},
	{"id": "camp_20", "name": "灯火通明", "desc": "营火扩建到 Lv.20", "kind": "camp", "goal": 20},
	{"id": "gold_10000", "name": "小有积蓄", "desc": "同时持有 10,000 金币", "kind": "gold", "goal": 10000},
	{"id": "all_level_10", "name": "齐头并进", "desc": "所有已招募成员达到 Lv.10", "kind": "all_level", "goal": 10}
]

## 护甲：每级 +0.8，折算成有效生命。战斗核心没有防御属性，
## 所以防御在这里被重新定义为"等价生命"，映射见 stat_mapper.gd。
const ARMOR_PER_LEVEL := 0.8

## 等级上限闸门：营地等级决定队伍能练到多少级。
## 营地 1 级 → 上限 4 级；营地 20 级 → 上限 50 级。
const LEVEL_CAP_BASE := 2.0
const LEVEL_CAP_PER_CAMP := 2.4

const CAMP_GOLD_PER_LEVEL := 3
const CAMP_WOOD_PER_LEVEL := 1
const CAMP_UPGRADE_GOLD_PER_LEVEL := 120
const CAMP_UPGRADE_WOOD_PER_LEVEL := 60
const PARTY_LIMIT := 4


static func curve() -> RefCounted:
	return Growth.make(CURVE_KIND)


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
		"achievements": [],
		"last_seen": int(Time.get_unix_time_from_system())}


## 队伍当前可练到的等级上限，由营地等级决定。
static func level_cap(camp_level: int) -> int:
	return clampi(int(LEVEL_CAP_BASE + LEVEL_CAP_PER_CAMP * camp_level), 1, MAX_LEVEL)


## 反查：想练到 level 级，营地至少要几级。用于提示玩家缺什么。
static func camp_for_level(level: int) -> int:
	if level <= level_cap(1):
		return 1
	return clampi(ceili((level - LEVEL_CAP_BASE) / LEVEL_CAP_PER_CAMP), 1, MAX_CAMP)


static func armor(level: int) -> float:
	return ARMOR_PER_LEVEL * maxi(0, level - 1)


static func growth_multipliers(member: Dictionary) -> Dictionary:
	var strategy := curve()
	var level_mult: float = strategy.level_mult(int(member.level))
	var gear_mult: float = strategy.gear_mult(int(member.gear))
	return {"hp": level_mult * gear_mult,
		"damage": level_mult * gear_mult,
		"interval": strategy.gear_interval_mult(int(member.gear))}


static func stats(member: Dictionary) -> Dictionary:
	var precise := stats_precise(member)
	return {"hp": int(round(float(precise.hp))), "atk": int(round(float(precise.atk))),
		"def": int(round(float(precise.def))), "interval": snappedf(float(precise.interval), 0.01)}


## 未取整的属性，供成长预览使用：低攻击力的角色每级增量不足 1 点时，
## 直接显示整数会变成"+0"，看起来像没成长。
static func stats_precise(member: Dictionary) -> Dictionary:
	var base: Dictionary = hero(member.id)
	if base.is_empty():
		return {"hp": 0.0, "atk": 0.0, "def": 0.0, "interval": 1.0}
	var mult: Dictionary = growth_multipliers(member)
	return {"hp": float(base.hp) * float(mult.hp),
		"atk": float(base.atk) * float(mult.damage),
		"def": float(base.def) + armor(int(member.level)),
		"interval": float(base.interval) * float(mult.interval)}


static func level_cost(member: Dictionary) -> int:
	return curve().level_cost(int(member.level))


static func forge_cost(member: Dictionary) -> int:
	return curve().forge_cost(int(member.gear))


static func recruit_cost(roster_size: int) -> int:
	return 180 + maxi(0, roster_size - 3) * 120


static func camp_gold(camp_level: int) -> int:
	return camp_level * CAMP_GOLD_PER_LEVEL


static func camp_wood(camp_level: int) -> int:
	return camp_level * CAMP_WOOD_PER_LEVEL


static func camp_upgrade_gold(camp_level: int) -> int:
	return camp_level * CAMP_UPGRADE_GOLD_PER_LEVEL


static func camp_upgrade_wood(camp_level: int) -> int:
	return camp_level * CAMP_UPGRADE_WOOD_PER_LEVEL
