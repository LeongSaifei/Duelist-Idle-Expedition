class_name BattleUnitSpec
extends RefCounted
## Typed immutable-style DTO for a unit entering point-circle battle simulation.
## Bridges Dictionary-based JSON/save data and strongly typed GDScript consumers.

var unit_id: StringName = &""
var side: int = 0
var job_id: StringName = &""
var visual_id: String = ""
var level: int = 1
var max_hp: float = 100.0
var attack: float = 10.0
var defense: float = 0.0
var attack_interval: float = 1.0
var move_speed: float = 90.0
var reach: float = 42.0
var hurt_radius: float = 14.0
var body_size: Vector2 = Vector2(18.0, 18.0)
var spawn_pos: Vector2 = Vector2.ZERO
var tags: Dictionary[StringName, int] = {}


static func from_dict(raw: Dictionary) -> RefCounted:
	var spec := new()
	spec.unit_id = StringName(String(raw.get("id", "")))
	spec.side = int(raw.get("side", 0))
	spec.job_id = StringName(String(raw.get("job", raw.get("class_id", ""))))
	spec.visual_id = String(raw.get("visual_id", raw.get("art_id", "")))
	spec.level = maxi(1, int(raw.get("level", 1)))
	spec.max_hp = maxf(1.0, float(raw.get("max_hp", raw.get("hp", 100.0))))
	spec.attack = maxf(0.0, float(raw.get("attack", raw.get("atk", 10.0))))
	spec.defense = maxf(0.0, float(raw.get("defense", raw.get("def", 0.0))))
	spec.attack_interval = maxf(0.05, float(raw.get("attack_interval", 1.0)))
	spec.move_speed = maxf(0.0, float(raw.get("move_speed", 90.0)))
	spec.reach = maxf(0.0, float(raw.get("reach", 42.0)))
	spec.hurt_radius = maxf(1.0, float(raw.get("hurt_radius", 14.0)))
	var bs: Variant = raw.get("body_size", Vector2(18.0, 18.0))
	if bs is Vector2:
		spec.body_size = bs
	var pos: Variant = raw.get("position", Vector2.ZERO)
	if pos is Vector2:
		spec.spawn_pos = pos
	return spec


func to_dict() -> Dictionary:
	return {
		"id": String(unit_id),
		"side": side,
		"job": String(job_id),
		"visual_id": visual_id,
		"level": level,
		"max_hp": max_hp,
		"attack": attack,
		"defense": defense,
		"attack_interval": attack_interval,
		"move_speed": move_speed,
		"reach": reach,
		"hurt_radius": hurt_radius,
		"body_size": body_size,
		"position": spawn_pos,
	}
