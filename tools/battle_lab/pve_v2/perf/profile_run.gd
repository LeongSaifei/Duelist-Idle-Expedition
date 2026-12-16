extends "res://tools/battle_lab/pve_v2/v2_run.gd"
## Separate instrumented pass. Counters are inclusive, never added to the baseline.
var timings := {"move":0, "select":0, "route":0, "release":0, "projectile":0, "damage":0, "snapshot":0}

func _create_sim():
	var measured := Measured.new()
	measured.times = timings
	return measured

class Measured extends "res://tools/battle_lab/pve_v2/v2_sim.gd":
	var times: Dictionary

	func _update_targets_and_movement(tick: int) -> void:
		var t := Time.get_ticks_usec()
		super._update_targets_and_movement(tick)
		times.move += Time.get_ticks_usec()-t

	func _select_enemy_id(unit: Dictionary, unit_index: int = -1) -> String:
		var t := Time.get_ticks_usec()
		var id := super._select_enemy_id(unit,unit_index)
		times.select += Time.get_ticks_usec()-t
		return id

	func _position_toward(unit: Dictionary, target: Dictionary, known_attackable: int = KNOWN_ATTACK_UNKNOWN) -> Vector2:
		var t := Time.get_ticks_usec()
		var point := super._position_toward(unit,target,known_attackable)
		times.route += Time.get_ticks_usec()-t
		return point

	func _resolve_releases(tick: int, pending_damage: Array) -> void:
		var t := Time.get_ticks_usec()
		super._resolve_releases(tick,pending_damage)
		times.release += Time.get_ticks_usec()-t

	func _advance_projectiles(tick: int, pending_damage: Array) -> void:
		var t := Time.get_ticks_usec()
		super._advance_projectiles(tick,pending_damage)
		times.projectile += Time.get_ticks_usec()-t

	func _apply_damage(pending_damage: Array, tick: int) -> void:
		var t := Time.get_ticks_usec()
		super._apply_damage(pending_damage,tick)
		times.damage += Time.get_ticks_usec()-t

	func snapshot() -> Dictionary:
		var t := Time.get_ticks_usec()
		var state := super.snapshot()
		times.snapshot += Time.get_ticks_usec()-t
		return state
