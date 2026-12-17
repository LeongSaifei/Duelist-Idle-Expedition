extends RefCounted
## 养成属性 → 2D 战斗属性的映射层（唯一接缝）。
##
## 基准直接取自战斗内核的 config.gd，不再自己抄一份镜像。
##
## 规则：
## - 只有生命、伤害、攻击间隔随养成变化，其余字段是职业身份，恒定。
## - 护甲（原防御）折算成有效生命：hp × (1 + (防御 - 1 级基础防御)/100)。
##   用"相对 1 级基础防御"的差值，保证 1 级时倍率正好是 1.0。
## - 射程要加一个受击半径再交给内核：养成里的 number 是「格」的口径
##   （旧内核按边缘到边缘判定，实际中心距 = 射程 + 双方半径），
##   新内核按「中心 → 目标受击圆表面」判定，所以存进去的射程要补上自己这一侧半径，
##   两种口径算出来的可攻击距离才一致。

const CharacterNames = preload("res://scripts/models/roster/character_names.gd")
const Data = preload("res://scripts/models/game_data.gd")
const BATTLE_CONFIG = preload("res://scripts/battle_core/point_circle/config.gd")
const BattleUnitSpecScript = preload("res://scripts/contracts/types/battle_unit_spec.gd")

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


static func expedition_class_override(visual: String) -> String:
	return String(CharacterNames.records.get(visual, {}).get("expedition_class", ""))


static func battle_class(hero_id: String, visual := "") -> String:
	var override := expedition_class_override(visual)
	return String(CLASS_OF.get(hero_id, "warrior")) if override.is_empty() else override


## 某个战斗职业的基准数值（内核 config.gd 的真相，不在这里另存一份）。
static func baseline(class_id: String) -> Dictionary:
	return BATTLE_CONFIG.class_defaults(class_id)


## 把一名成员的养成状态翻译成战斗定义；1 级 0 强化时与基准完全一致。
## 专精与锻造坊（刀铭 / 研造 / 战备油膏）均落到内核已有的 8 项原生字段，零侵入战斗内核。
static func definition(hero_id: String, member: Dictionary, combat_mods := {}) -> Dictionary:
	var base_hero: Dictionary = Data.hero(hero_id)
	var result := baseline(battle_class(hero_id))
	if base_hero.is_empty():
		return result
	if member.has("five"):
		var p: Dictionary = member.five
		result.hp = p.hp
		result.damage = p.atk
		result.attack_interval = p.interval
		result.range = float(p.range) + HURT_RADIUS
		return result
	var mult: Dictionary = Data.growth_multipliers(member, combat_mods)
	var spec: Dictionary = Data.spec_of(hero_id, String(member.get("spec", "")))
	var armor_total: float = Data.armor(int(member.get("level", 1))) + float(spec.get("armor", 0.0)) + float(combat_mods.get("armor", 0.0))
	if spec.has("backswing"):
		result["backswing"] = float(spec.backswing)
	if float(combat_mods.get("backswing_sub", 0.0)) > 0.0:
		result["backswing"] = snappedf(maxf(0.05, float(result.backswing) - float(combat_mods.backswing_sub)), 0.01)
	if spec.has("move_speed"):
		result["move_speed"] = float(spec.move_speed)
	if float(combat_mods.get("move_speed_add", 0.0)) > 0.0:
		result["move_speed"] = snappedf(float(result.move_speed) + float(combat_mods.move_speed_add), 0.01)
	if spec.has("aoe_radius"):
		result["aoe_radius"] = float(spec.aoe_radius)
	if float(result.aoe_radius) > 0.0 and float(combat_mods.get("aoe_radius_add", 0.0)) > 0.0:
		result["aoe_radius"] = snappedf(float(result.aoe_radius) + float(combat_mods.aoe_radius_add), 0.01)
	# 战斗模板和成员职业可分别指定，射程随成员本身的职业与专精。
	var member_arch := Data.archetype_of_member(member)
	var range_base := base_hero if member_arch == hero_id else Data.hero(member_arch)
	var range_spec := spec if member_arch == hero_id else Data.spec_of(member_arch, String(member.get("spec", "")))
	result["range"] = snappedf(Data.attack_range(range_base, range_spec, combat_mods) + HURT_RADIUS, 0.01)
	result["hp"] = snappedf(float(result.hp) * float(mult.hp) * (1.0 + armor_total / 100.0) * float(combat_mods.get("def_mult", 1.0)), 0.01)
	result["damage"] = snappedf(float(result.damage) * float(mult.damage), 0.01)
	var interval: float = float(result.attack_interval) * float(mult.interval)
	var floor_interval: float = float(result.windup) + float(result.backswing)
	result["attack_interval"] = snappedf(maxf(interval, floor_interval), 0.01)
	return result


## Keep the member's growth and tempo while matching the pose's attack shape.
static func expedition_definition(hero_id: String, member: Dictionary, visual: String, combat_mods := {}) -> Dictionary:
	var result := definition(hero_id, member, combat_mods) if not member.is_empty() else baseline(battle_class(hero_id))
	var override := expedition_class_override(visual)
	if not override.is_empty() and not member.has("five"):
		apply_attack_shape(result, override)
		var range_add := float(combat_mods.get("range_add", 0.0))
		if range_add != 0.0:
			result.range = snappedf(float(result.range) + range_add, 0.01)
		var aoe_add := float(combat_mods.get("aoe_radius_add", 0.0))
		if float(result.aoe_radius) > 0.0 and aoe_add > 0.0:
			result.aoe_radius = snappedf(float(result.aoe_radius) + aoe_add, 0.01)
	return result


static func apply_attack_shape(result: Dictionary, class_id: String) -> void:
	var attack := baseline(class_id)
	for field in ["range", "windup", "projectile_speed", "aoe_radius"]:
		result[field] = attack[field]


## 战力粗估：攻击 × 生命，用于界面显示成长幅度（同归于尽时两者相等）。
static func power(hero_id: String, member: Dictionary, combat_mods := {}) -> int:
	var definition_row := definition(hero_id, member, combat_mods)
	return int(round(float(definition_row.damage) * float(definition_row.hp) / maxf(0.01, float(definition_row.attack_interval))))


## Builds a validated, strongly-typed BattleUnitSpec DTO for a hero member entering battle.
static func to_unit_spec(hero_id: String, member: Dictionary, visual := "", side := 0, combat_mods := {}) -> RefCounted:
	var def := expedition_definition(hero_id, member, visual, combat_mods)
	return BattleUnitSpecScript.from_dict({
		"id": String(member.get("id", hero_id)),
		"side": side,
		"job": battle_class(hero_id, visual),
		"visual_id": visual if not visual.is_empty() else String(member.get("visual_id", "")),
		"level": int(member.get("level", 1)),
		"max_hp": float(def.get("hp", 100.0)),
		"attack": float(def.get("damage", 10.0)),
		"attack_interval": float(def.get("attack_interval", 1.0)),
		"move_speed": float(def.get("move_speed", 1.0)),
		"attack_range": float(def.get("range", 1.0)),
		"hurt_radius": HURT_RADIUS,
		"splash_radius": float(def.get("aoe_radius", 0.0)),
		"projectile_speed": float(def.get("projectile_speed", 0.0)),
	})
