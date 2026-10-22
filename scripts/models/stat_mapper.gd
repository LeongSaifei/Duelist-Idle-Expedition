extends RefCounted
## 养成属性 → 2D 战斗属性的映射层（唯一接缝）。
##
## 这一层刻意不 preload 战斗核心：养成分支先能独立跑通与自测。
## BASELINE 是 battle_config.gd 四个职业基准的镜像，合并到
## feat/pve-core-and-level-tools 时，把 BASELINE 换成
## BATTLE_CONFIG.classes() 即可，其余逻辑不用动。
##
## 规则：
## - 只有生命、伤害、攻击间隔随养成变化，其余七项是职业身份，恒定。
## - 护甲（原防御）折算成有效生命：hp × (1 + (防御 - 1 级基础防御)/100)。
##   用"相对 1 级基础防御"的差值，保证 1 级时倍率正好是 1.0。

const Data = preload("res://scripts/models/game_data.gd")

const CLASS_OF := {
	"knight": "tank",
	"warden": "tank",
	"ranger": "archer",
	"rogue": "warrior",
	"mage": "mage",
	"cleric": "mage",
}

const BASELINE := {
	"tank": {"hp": 300.0, "damage": 12.0, "attack_interval": 1.2, "range": 0.15,
		"windup": 0.0, "backswing": 0.15, "move_speed": 1.5, "radius": 0.3,
		"projectile_speed": 0.0, "aoe_radius": 0.0},
	"warrior": {"hp": 180.0, "damage": 30.0, "attack_interval": 1.2, "range": 0.15,
		"windup": 0.0, "backswing": 0.15, "move_speed": 1.5, "radius": 0.3,
		"projectile_speed": 0.0, "aoe_radius": 0.0},
	"mage": {"hp": 100.0, "damage": 35.0, "attack_interval": 1.8, "range": 2.5,
		"windup": 0.3, "backswing": 0.2, "move_speed": 1.5, "radius": 0.3,
		"projectile_speed": 5.0, "aoe_radius": 0.8},
	"archer": {"hp": 100.0, "damage": 28.0, "attack_interval": 1.2, "range": 3.5,
		"windup": 0.2, "backswing": 0.15, "move_speed": 1.5, "radius": 0.3,
		"projectile_speed": 7.0, "aoe_radius": 0.0},
}


static func battle_class(hero_id: String) -> String:
	return String(CLASS_OF.get(hero_id, "warrior"))


## 把一名成员的养成状态翻译成战斗定义；1 级 0 强化时与基准完全一致。
## v2 起专精也在这里生效：射程/溅射/后摇/移速都是核心已有的字段。
static func definition(hero_id: String, member: Dictionary) -> Dictionary:
	var base_hero: Dictionary = Data.hero(hero_id)
	var baseline: Dictionary = BASELINE.get(battle_class(hero_id), BASELINE["warrior"])
	if base_hero.is_empty():
		return baseline.duplicate(true)
	var mult: Dictionary = Data.growth_multipliers(member)
	var spec: Dictionary = Data.spec_of(hero_id, String(member.get("spec", "")))
	var armor_total: float = Data.armor(int(member.get("level", 1))) + float(spec.get("armor", 0.0))
	var result := baseline.duplicate(true)
	if spec.has("backswing"):
		result["backswing"] = float(spec.backswing)
	if spec.has("move_speed"):
		result["move_speed"] = float(spec.move_speed)
	if spec.has("aoe_radius"):
		result["aoe_radius"] = float(spec.aoe_radius)
	result["range"] = snappedf(float(Data.stats_precise(member).range), 0.01)
	result["hp"] = snappedf(float(baseline.hp) * float(mult.hp) * (1.0 + armor_total / 100.0), 0.01)
	result["damage"] = snappedf(float(baseline.damage) * float(mult.damage), 0.01)
	var interval: float = float(baseline.attack_interval) * float(mult.interval)
	var floor_interval: float = float(result.windup) + float(result.backswing)
	result["attack_interval"] = snappedf(maxf(interval, floor_interval), 0.01)
	return result


## 战力粗估：攻击 × 生命，用于界面显示成长幅度（同归于尽时两者相等）。
static func power(hero_id: String, member: Dictionary) -> int:
	var definition_row := definition(hero_id, member)
	return int(round(float(definition_row.damage) * float(definition_row.hp) / maxf(0.01, float(definition_row.attack_interval))))
