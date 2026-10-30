extends RefCounted
## 养成属性 → 2D 战斗属性的映射层（唯一接缝）。
##
## 基准直接取自战斗内核的 config.gd，不再自己抄一份镜像。
##
## 规则：
## - 生命、伤害、攻击间隔随养成变化，其余字段是职业身份，恒定。
## - **武器**（每个职业一把）加伤害、缩攻击间隔；**盔甲**（全旅团共用一件）给固定减伤
##   `toughness`，内核按"每一下少挨 N 点、最少 1 点"结算。
##   装备物品化之前，护甲是折算成有效生命 `hp × (1 + 护甲/100)` 的 —— 那条路没了：
##   一件所有人共用的装备按比例减伤，等于给血多的前排发更多红利。
## - 射程要加一个受击半径再交给内核：养成里的 number 是「格」的口径
##   （旧内核按边缘到边缘判定，实际中心距 = 射程 + 双方半径），
##   新内核按「中心 → 目标受击圆表面」判定，所以存进去的射程要补上自己这一侧半径，
##   两种口径算出来的可攻击距离才一致。

const Data = preload("res://scripts/models/game_data.gd")
const BATTLE_CONFIG = preload("res://scripts/battle_core/point_circle/config.gd")

const CLASS_OF := {
	"knight": "tank",
	"warden": "tank",
	"ranger": "archer",
	"rogue": "warrior",
	"mage": "mage",
	"cleric": "mage",
}

## body_size 0.6 的半径。旧核心的 radius 也是 0.3，所以射程口径的差值正好是它。
const HURT_RADIUS := 0.3


static func battle_class(hero_id: String) -> String:
	return String(CLASS_OF.get(hero_id, "warrior"))


## 槽位 id + 成员 → **职业**（archetype）。
##
## `id` 是身份（存档键 / 队伍名单 / 名册键），`archetype` 才是职业
## （数值模板 / 立绘 / 武器 / 专精 / 材料线）。开局掷槽位时这两者是独立的：
## 槽位 "knight" 上坐的可能是"埃德加·统领"，槽位 "ranger" 可能是"莱恩·法师"。
## 成员没有 `archetype`（旧存档、测试夹具）时回落到"槽位号即职业"，
## 与 `Data.archetype_of_member()` 完全同一口径。
static func archetype_of(hero_id: String, member: Dictionary) -> String:
	if not member.is_empty():
		var stored := Data.archetype_of_member(member)
		if not stored.is_empty():
			return stored
	return hero_id


## 某个战斗职业的基准数值（内核 config.gd 的真相，不在这里另存一份）。
static func baseline(class_id: String) -> Dictionary:
	return BATTLE_CONFIG.classes().get(class_id, BATTLE_CONFIG.classes()["warrior"])


## 把一名成员的养成状态翻译成战斗定义；1 级 0 强化时与基准完全一致。
## 专精也在这里生效：射程/溅射/后摇/移速都是内核已有的字段。
##
## `hero_id` 是**槽位 id**（存档键 / 队伍名单里的身份），`member.archetype` 才是职业。
## 两者不是一回事：开局掷槽位时槽位号与职业是两条独立的线，槽位 "knight" 上坐的
## 可能是"埃德加·统领"。所以职业一律从成员身上取，`hero_id` 只在成员缺失时兜底
## （旧存档、测试夹具里没绑 archetype 的场合）。
##
## `armor_gear` 是那件共用白纸盔甲的强化等级（全旅团状态，不在成员身上）。
static func definition(hero_id: String, member: Dictionary, armor_gear := 0) -> Dictionary:
	var archetype := archetype_of(hero_id, member)
	var base_hero: Dictionary = Data.hero(archetype)
	var result := baseline(battle_class(archetype)).duplicate(true)
	if base_hero.is_empty():
		return result
	var mult: Dictionary = Data.growth_multipliers(member)
	var precise: Dictionary = Data.stats_precise(member, armor_gear)
	var spec: Dictionary = Data.spec_of(archetype, String(member.get("spec", "")))
	if spec.has("backswing"):
		result["backswing"] = float(spec.backswing)
	if spec.has("move_speed"):
		result["move_speed"] = float(spec.move_speed)
	if spec.has("aoe_radius"):
		result["aoe_radius"] = float(spec.aoe_radius)
	result["range"] = snappedf(float(precise.range) + HURT_RADIUS, 0.01)
	result["hp"] = snappedf(float(result.hp) * float(mult.hp), 0.01)
	result["damage"] = snappedf(float(result.damage) * float(mult.damage), 0.01)
	# 固定减伤走内核的可选字段 toughness。**只在大于 0 时写**：
	# 缺省不写，1 级 0 强化时这份定义才和内核基准逐位相等（有测试钉着这一条）。
	var toughness := snappedf(float(precise.toughness), 0.1)
	if toughness > 0.0:
		result["toughness"] = toughness
	var interval: float = float(result.attack_interval) * float(mult.interval)
	var floor_interval: float = float(result.windup) + float(result.backswing)
	result["attack_interval"] = snappedf(maxf(interval, floor_interval), 0.01)
	return result


## 战力粗估：攻击 × 生命，用于界面显示成长幅度（同归于尽时两者相等）。
## 韧性按"等效生命"折算进去 —— 否则强化盔甲在战力上看不出任何变化，
## 而它明明让全队每一下少挨一截。折算口径：韧性 T 对抗"每下 D 点"的敌人时，
## 等效生命是 ×D/(D-T)，这里取一个中段 D = 20 做常数，只用于展示。
const REFERENCE_HIT := 20.0


static func power(hero_id: String, member: Dictionary, armor_gear := 0) -> int:
	var definition_row := definition(hero_id, member, armor_gear)
	var eff_hp := float(definition_row.hp)
	var toughness := float(definition_row.get("toughness", 0.0))
	if toughness > 0.0:
		eff_hp *= REFERENCE_HIT / maxf(1.0, REFERENCE_HIT - toughness)
	return int(round(float(definition_row.damage) * eff_hp
		/ maxf(0.01, float(definition_row.attack_interval))))
