extends "res://scripts/models/expedition/expedition.gd"
## A disposable practice encounter. No campaign provider, saved roster, drops or unlocks.
const Art := preload("res://scripts/battle_art/board_art_library.gd")
const WarriorBoss := preload("res://scripts/battle_core/pve_v2/warrior_boss.gd")
const HEROES := {
	"warrior": "Humans/Samurai/Blademaster", "tank": "Humans/Knight/Bulwark",
	"mage": "Humans/Warlock/Sorcerer", "priest": "Humans/Monk/ZenMaster",
	"archer": "Humans/Ranger/Marksman"
}
const CATALOGUE := "res://data/expedition/training.json"
var lesson := -1
var preview_wave := 0
var paused := false
var speed := 1
var cells := {}
var _allowed := []
var _appearance := 0
var _encounter := 0


static func catalogue() -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE))
	if not raw is Dictionary or not raw.has("lessons"): return {}
	return raw


## Borrow only the landscape and landmark fields. Practice has no campaign gates or drops.
static func locations(book: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in book.lessons.size():
		var spec: Dictionary = book.lessons[index]
		var duel := index >= 16
		var region := index - 12 if duel else floori(index / 4.0)
		var source := map_location(region * 5 + (4 if duel else index % 4), false)
		var key := "training.name%d" % index
		result.append({"id": spec.id, "label": GameText.battle_ui(key), "route_index": index,
			"stage": index + 1, "region_index": region, "region_name": source.region_name,
			"region_color": source.region_color, "landmark_id": source.landmark_id,
			"landmark_kind": source.landmark_kind, "duel": duel, "waves": spec.waves.size(),
			"available": true, "unlocked": true, "cleared": false})
	return result


static func _unpack_definitions(source: Dictionary) -> Dictionary:
	var definitions := source.duplicate(true)
	for key: String in definitions:
		var stats: Dictionary = definitions[key]
		stats.body_size = Vector2(stats.body_size[0], stats.body_size[1])
	return definitions


func prepare(book: Dictionary, index: int, generation: int) -> void:
	lesson = index
	_encounter = generation
	var spec: Dictionary = book.lessons[index]
	_appearance = (index % 10) * 5
	_stage_map = Art.apply_selection(spec.map, {"theme": spec.theme})
	_stage_map.id = spec.id
	_allowed = deployable_cells(_stage_map).all
	_stage_labels = {"id": spec.id, "name": spec.id, "waves": spec.waves.size(), "reward": {}}
	_setup = {"map": spec.map.duplicate(true), "classes": _unpack_definitions(book.classes),
		"templates": _unpack_definitions(spec.templates), "placements": [], "waves": spec.waves.duplicate(true),
		"rules": spec.rules.duplicate(), "wave_count": spec.waves.size(), "errors": []}
	for key: String in ["total_ticks", "default_seed", "max_units"]:
		_setup.rules[key] = int(_setup.rules[key])
	_setup.map.width = int(spec.map.width)
	_setup.map.height = int(spec.map.height)
	for wave: Dictionary in _setup.waves:
		for enemy: Dictionary in wave.enemies:
			enemy.cell = Vector2i(enemy.cell[0], enemy.cell[1])
			enemy.position = Vector2(enemy.cell) + Vector2.ONE * 0.5
			enemy.stats = _setup.templates[enemy.template_id]


func edit(cell: Vector2i, role: String, fixed: bool) -> String:
	if _stage >= 0 or not HEROES.has(role) or cell not in _allowed: return "invalid"
	if cells.has(cell):
		cells.erase(cell)
	elif cells.size() >= int(_setup.rules.max_units):
		return "full"
	else:
		cells[cell] = {"class_id": role, "fixed": fixed and role in ["archer", "mage"]}
	_place()
	return ""


func _place() -> void:
	_setup.placements = []
	for cell: Vector2i in cells:
		var row: Dictionary = cells[cell]
		_setup.placements.append({"id": "p%d" % (_setup.placements.size() + 1), "team": "red",
			"class_id": row.class_id, "position": Vector2(cell) + Vector2.ONE * 0.5, "fixed": row.fixed})


func launch() -> bool:
	if _stage >= 0 or cells.is_empty(): return false
	_play = Session.new()
	var errors := _play.begin(_setup)
	if not errors.is_empty():
		close()
		return false
	_stage = 0
	_frame = _play.playback_snapshot(true)
	_install_wave()
	return true


func _install_wave() -> void:
	_wave = int(_frame.wave_index) - 1
	for cache: Dictionary in [_visuals, _bosses, _unit_meta, _swings, _swing_ticks]:
		cache.clear()
	for effects: Array in [_hits, _damage_popups, _heals, _falls]:
		effects.clear()
	for row: Dictionary in _setup.placements:
		_visuals[row.id] = HEROES[row.class_id]
	for row: Dictionary in _setup.waves[_wave].enemies:
		_visuals[row.unit_id] = enemy_visual(_appearance, row.class_id, row.has("boss"))
		if row.has("boss"): _bosses[row.unit_id] = true


func _preview_unit(id: String, role: String, pos: Vector2, stats: Dictionary, fixed: bool, ally: bool, boss := false) -> Dictionary:
	var unit := stats.duplicate()
	unit.merge({"id": id, "class_id": role, "team": "red" if ally else "blue", "position": pos,
		"cell": Vector2i(pos), "fixed": fixed, "max_hp": stats.hp, "phase": "idle", "boss": boss,
		"visual": HEROES[role] if ally else enemy_visual(_appearance, role, boss)}, true)
	if ally: unit.hero_id = id
	return unit


func _preview() -> Dictionary:
	var units := []
	var positions := {}
	for row: Dictionary in _setup.placements:
		units.append(_preview_unit(row.id, row.class_id, row.position, _setup.classes[row.class_id], row.fixed, true))
		positions[row.id] = Vector2i(row.position)
	for row: Dictionary in _setup.waves[preview_wave].enemies:
		var pos: Vector2 = row.position
		if row.get("boss", "") in ["mage_boss", "priest_boss", "tank_boss"]: pos += Vector2.ONE
		units.append(_preview_unit(row.unit_id, row.class_id, pos, row.stats, row.fixed, false, row.has("boss")))
		if row.get("boss") == WarriorBoss.PROFILE:
			var i := 0
			for cell: Vector2i in WarriorBoss.clone_cells(row.cell):
				i += 1
				units.append(_preview_unit("%s_clone_%d" % [row.unit_id, i], row.class_id,
					Vector2(cell) + Vector2.ONE * 0.5, row.stats, true, false))
	return {"map": _stage_map, "stage_id": _stage_labels.id, "region": region_of(_appearance),
		"phase": "deploy", "deploy_cells": _allowed, "fixed_cells": [], "placements": positions,
		"wave": preview_wave, "waves": _setup.waves.size(), "units": units, "projectiles": [],
		"hits": [], "damage_popups": [], "swings": {}, "finished": false, "elapsed": 0.0}


func presentation() -> Dictionary:
	var display := _preview() if _stage < 0 else snapshot()
	if _stage >= 0:
		display.phase = "combat"
		for unit: Dictionary in display.units:
			if unit.visual == "":
				unit.visual = enemy_visual(_appearance, String(unit.get("class_id", "warrior")))
		for key: String in ["artillery", "mage_bosses", "warrior_bosses", "priest_bosses", "tank_bosses"]:
			if _frame.has(key): display[key] = _frame[key].duplicate(true)
	display.merge({"lesson": lesson, "encounter_id": _encounter, "paused": paused, "speed": speed,
		"used": cells.size(), "limit": _setup.rules.max_units, "core_v2": true}, true)
	return display.duplicate(true) if _stage < 0 else display
