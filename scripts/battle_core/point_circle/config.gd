extends RefCounted

## point-circle-battle-v1 strict configuration loader and validators.
##
## This is the isolated point-circle replacement for scripts/battle_core/battle_config.gd.
## The only persistent format is:
##
##   format    : "point-circle-battle-v1" (String)
##   map       : {id, name, width, height, deployment[, terrain]}
##   classes   : four class dictionaries with body_size and optional hurt metadata
##   placements: [{id, team, class_id, position[, body_size[, hurt_shape, hurt_radius]]}]
##   options   : {max_units, timeout, retarget_interval, random_seed, target_epsilon}
##
## `body_size` is DISPLAY bounds (and the rect hurt size); it is never movement
## clearance. Every unit moves as a mathematical center point.
##
## Optional class/placement hurt fields:
##   hurt_shape  : "circle" (default) or "rect"
##   hurt_radius : positive finite circle radius; default min(body_size)/2
## A rect hurt shape uses body_size/2 and therefore rejects hurt_radius. Rect
## targets must be static, so their effective class move_speed must be 0.
##
## Optional descriptive metadata `fixture_id` / `notes` is accepted and preserved in
## the normalized data for GUI/benchmark reporting, but it is not battle input.
##
## JSON positions/body_size are two-element arrays. Runtime values are Vector2.
## There is no radius fallback and no legacy-shape fallback: a legacy file must be
## converted explicitly before this loader accepts it.

const TEAM_RED := "red"
const TEAM_BLUE := "blue"

const FORMAT := "point-circle-battle-v1"

const CLASS_KEYS := ["tank", "warrior", "mage", "archer"]
const CLASS_FIELDS := [
	"hp",
	"damage",
	"attack_interval",
	"range",
	"windup",
	"backswing",
	"move_speed",
	"body_size",
	"projectile_speed",
	"aoe_radius"
]
## Optional hurt metadata accepted on classes and placements. It stays out of the
## required numeric field list above, but when present it is validated strictly.
const CLASS_OPTIONAL_FIELDS := ["hurt_shape", "hurt_radius"]
const HURT_SHAPES := ["circle", "rect"]

const REQUIRED_TOP_KEYS := ["format", "map", "classes", "placements", "options"]
## Root-generated fixtures carry these harmless descriptions. They are accepted as
## metadata but are not copied into the normalized battle data. Any other top-level
## field is still rejected, so a misspelled battle field cannot be ignored silently.
const OPTIONAL_TOP_KEYS := ["fixture_id", "notes"]
const TOP_KEYS := ["format", "map", "classes", "placements", "options", "fixture_id", "notes"]
const MapCrossings = preload("res://scripts/contracts/map_crossings.gd")
const MAP_KEYS := ["id", "name", "width", "height", "deployment", "terrain", "crossings", "visual"]
const PLACEMENT_KEYS := ["id", "team", "class_id", "position", "body_size", "hurt_shape", "hurt_radius"]
const OPTION_KEYS := ["max_units", "timeout", "retarget_interval", "random_seed", "target_epsilon"]

## Runtime/topology tolerances. The contract fixes the geometry tolerance at 1e-5.
const EPS := 1e-5
const NUMERIC_EPSILON := 1e-9
## Deployment stays grid-centered/one-unit-per-cell (legacy deployment rule). The
## continuous/overlapping-body rule applies to movement after the battle starts.
const CENTER_EPSILON := 1e-4
const DEFAULT_BODY_SIZE := Vector2(0.6, 0.6)


## Four class ids in UI order.
static func class_ids() -> Array[String]:
	var ids: Array[String] = []
	for class_id in CLASS_KEYS:
		ids.append(String(class_id))
	return ids


## Class definition field names, used by the GUI parameter/debug panels.
static func class_fields() -> Array[String]:
	var fields: Array[String] = []
	for field in CLASS_FIELDS:
		fields.append(String(field))
	return fields


## Default simulation options. Values match the original battle core; seed/tolerance
## are included so strict fixtures always carry the complete option set.
static func default_options() -> Dictionary:
	return {
		"max_units": 4,
		"timeout": 120.0,
		"retarget_interval": 0.2,
		"random_seed": 0,
		"target_epsilon": 1e-5
	}


## Default class statistics. The only rule changes versus the old circle battle are:
##   body_size = [0.6, 0.6] (old radius 0.3)
##   range = old range + old radius (exactly once)
## All other statistics are unchanged.
const _CLASS_DEFAULTS := {
	"tank": {
		"hp": 300.0,
		"damage": 20.0,
		"attack_interval": 1.8,
		"range": 0.45,
		"windup": 0.0,
		"backswing": 0.15,
		"move_speed": 1.0,
		"body_size": Vector2(0.6, 0.6),
		"hurt_shape": "circle",
		"projectile_speed": 0.0,
		"aoe_radius": 0.0
	},
	"warrior": {
		"hp": 180.0,
		"damage": 61.0,
		"attack_interval": 1.8,
		"range": 0.45,
		"windup": 0.0,
		"backswing": 0.15,
		"move_speed": 1.0,
		"body_size": Vector2(0.6, 0.6),
		"hurt_shape": "circle",
		"projectile_speed": 0.0,
		"aoe_radius": 0.0
	},
	"mage": {
		"hp": 100.0,
		"damage": 41.0,
		"attack_interval": 2.7,
		"range": 2.8,
		"windup": 0.3,
		"backswing": 0.2,
		"move_speed": 1.0,
		"body_size": Vector2(0.6, 0.6),
		"hurt_shape": "circle",
		"projectile_speed": 5.0,
		"aoe_radius": 0.8
	},
	"archer": {
		"hp": 100.0,
		"damage": 48.0,
		"attack_interval": 1.8,
		"range": 3.8,
		"windup": 0.2,
		"backswing": 0.15,
		"move_speed": 1.0,
		"body_size": Vector2(0.6, 0.6),
		"hurt_shape": "circle",
		"projectile_speed": 7.0,
		"aoe_radius": 0.0
	}
}


static func classes() -> Dictionary:
	return _CLASS_DEFAULTS.duplicate(true)


static func class_defaults(class_id: String) -> Dictionary:
	var row: Dictionary = _CLASS_DEFAULTS.get(class_id, _CLASS_DEFAULTS.warrior)
	return row.duplicate(true)


## Map presets for standalone GUI/tests. Fixtures are generated by the root; these
## are convenience maps only. Terrain uses '.' ground, '#' wall, 'F' fixed platform.
static func maps() -> Array:
	return [_normal_map(), _open_map()]


static func map_by_id(map_id: String) -> Dictionary:
	for map_data in maps():
		if String(map_data["id"]) == map_id:
			return map_data
	return {}


## Read and strictly normalize one point-circle-battle-v1 JSON file.
## Returns {"errors": Array[String], "data": Dictionary}; data is empty on error.
static func load_file(path: String) -> Dictionary:
	var errors: Array[String] = []
	if path.strip_edges().is_empty():
		errors.append(GameText.battle_ui("config.load_file"))
		return {"errors": errors, "data": {}}
	if not FileAccess.file_exists(path):
		errors.append(GameText.battle_ui("config.load_file_2") % path)
		return {"errors": errors, "data": {}}
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		errors.append(GameText.battle_ui("config.load_file_3") % path)
		return {"errors": errors, "data": {}}
	var json := JSON.new()
	var parse_error := json.parse(text)
	if parse_error != OK:
		errors.append(GameText.battle_ui("config.load_file_4") % [json.get_error_line(), json.get_error_message()])
		return {"errors": errors, "data": {}}
	return normalize(json.data)


## Strictly normalize an already-parsed dictionary. `data` may be a Variant so a
## non-object JSON value produces a readable error instead of a type crash.
static func normalize(data: Variant) -> Dictionary:
	var errors: Array[String] = []
	if typeof(data) != TYPE_DICTIONARY:
		errors.append(GameText.battle_ui("config.normalize"))
		return {"errors": errors, "data": {}}
	var root: Dictionary = data
	for raw_key in root.keys():
		var key: String = String(raw_key)
		if not TOP_KEYS.has(key):
			errors.append(GameText.battle_ui("config.normalize_2") % key)
	for required in REQUIRED_TOP_KEYS:
		if not root.has(required):
			errors.append(GameText.battle_ui("config.normalize_3") % required)
	for metadata_key in OPTIONAL_TOP_KEYS:
		if root.has(metadata_key) and typeof(root[metadata_key]) != TYPE_STRING:
			errors.append(GameText.battle_ui("config.normalize_4") % metadata_key)
	var format_raw = root.get("format", null)
	if typeof(format_raw) != TYPE_STRING:
		errors.append(GameText.battle_ui("config.normalize_5") % FORMAT)
	elif String(format_raw) != FORMAT:
		errors.append(GameText.battle_ui("config.normalize_6") % [FORMAT, String(format_raw)])

	var map_norm: Dictionary = {}
	if root.has("map"):
		map_norm = normalize_map(root["map"], errors)
	var classes_norm: Dictionary = {}
	if root.has("classes"):
		classes_norm = _normalize_classes(root["classes"], errors)

	var options_norm: Dictionary = default_options()
	if root.has("options"):
		options_norm = _normalize_options(root["options"], errors)

	var placements_norm: Array = []
	if root.has("placements"):
		placements_norm = _normalize_placements(root["placements"], classes_norm, errors)

	if not map_norm.is_empty() and not placements_norm.is_empty():
		errors.append_array(validate_deployment(map_norm, placements_norm, int(options_norm["max_units"]), classes_norm))

	if not errors.is_empty():
		return {"errors": errors, "data": {}}
	var data_out: Dictionary = {
		"format": FORMAT,
		"map": map_norm,
		"classes": classes_norm,
		"placements": placements_norm,
		"options": options_norm
	}
	# Preserve the optional descriptive metadata for the GUI/benchmark report. It is
	# not battle input and is absent from converter output.
	for metadata_key in OPTIONAL_TOP_KEYS:
		if root.has(metadata_key) and typeof(root[metadata_key]) == TYPE_STRING:
			data_out[metadata_key] = String(root[metadata_key])
	return {"errors": [], "data": data_out}


## Strict map validation and normalization. Unknown keys are rejected on purpose:
## silently ignoring a misspelled terrain field would change a battle's meaning.
static func normalize_map(raw: Variant, errors: Array[String]) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append(GameText.battle_ui("config.normalize_map"))
		return {}
	var source: Dictionary = raw
	for raw_key in source.keys():
		var key: String = String(raw_key)
		if not MAP_KEYS.has(key):
			errors.append(GameText.battle_ui("config.normalize_map_2") % key)

	var map_out: Dictionary = {}
	var id_raw = source.get("id", null)
	if typeof(id_raw) != TYPE_STRING or String(id_raw).strip_edges().is_empty():
		errors.append(GameText.battle_ui("config.normalize_map_3"))
	else:
		map_out["id"] = String(id_raw)
	var name_raw = source.get("name", null)
	if typeof(name_raw) != TYPE_STRING:
		errors.append(GameText.battle_ui("config.normalize_map_4"))
	else:
		map_out["name"] = String(name_raw)

	# JSON numbers arrive as float even when the file spells them as integers, so
	# accept finite integral numerics and normalize to int (strict: fractional values
	# are still rejected).
	var width := _normalize_integer(source.get("width", null), "map.width", errors)
	var height := _normalize_integer(source.get("height", null), "map.height", errors)
	if width <= 0:
		errors.append(GameText.battle_ui("config.normalize_map_5"))
	if height <= 0:
		errors.append(GameText.battle_ui("config.normalize_map_6"))
	map_out["width"] = width
	map_out["height"] = height

	var deployment_raw = source.get("deployment", null)
	if typeof(deployment_raw) != TYPE_ARRAY:
		errors.append(GameText.battle_ui("config.normalize_map_7"))
	else:
		var deployment: Array = deployment_raw
		var deployment_out: Array[String] = []
		if deployment.size() != height:
			errors.append(GameText.battle_ui("config.normalize_map_8"))
		for row_index in deployment.size():
			if typeof(deployment[row_index]) != TYPE_STRING:
				errors.append(GameText.battle_ui("config.normalize_map_9") % (row_index + 1))
				continue
			var line := String(deployment[row_index])
			if line.length() != width:
				errors.append(GameText.battle_ui("config.normalize_map_10") % (row_index + 1))
			for column_index in line.length():
				var code := line[column_index]
				if code != "0" and code != "1" and code != "2":
					errors.append(GameText.battle_ui("config.normalize_map_11") % [row_index + 1, column_index + 1])
					break
			deployment_out.append(line)
		if deployment_out.size() == height:
			map_out["deployment"] = deployment_out

	if source.has("terrain"):
		var terrain_raw = source["terrain"]
		if typeof(terrain_raw) != TYPE_ARRAY:
			errors.append(GameText.battle_ui("config.normalize_map_12"))
		else:
			var terrain: Array = terrain_raw
			var terrain_out: Array[String] = []
			if terrain.size() != height:
				errors.append(GameText.battle_ui("config.normalize_map_13"))
			for row_index in terrain.size():
				if typeof(terrain[row_index]) != TYPE_STRING:
					errors.append(GameText.battle_ui("config.normalize_map_14") % (row_index + 1))
					continue
				var line := String(terrain[row_index])
				if line.length() != width:
					errors.append(GameText.battle_ui("config.normalize_map_15") % (row_index + 1))
				for column_index in line.length():
					var kind := line[column_index]
					if kind != "." and kind != "#" and kind != "F":
						errors.append(GameText.battle_ui("config.normalize_map_16") % [row_index + 1, column_index + 1])
						break
				terrain_out.append(line)
			if terrain_out.size() == height:
				map_out["terrain"] = terrain_out
				_validate_wall_deployment(map_out, errors)
	# Optional presentation metadata is round-tripped, never read by simulation.
	if source.has("crossings"):
		map_out.crossings=source.crossings
		if errors.is_empty():
			MapCrossings.decode(map_out,errors)
			if errors.is_empty():map_out.crossings=source.crossings.duplicate(true)
	if source.has("visual"):
		if source.visual is Dictionary: map_out["visual"] = source.visual.duplicate(true)
		else: errors.append(GameText.battle_ui("board_art_config.validate"))
	return map_out


## A wall cell may not also be a deployment cell. Same rule as the old battle map.
static func _validate_wall_deployment(map_data: Dictionary, errors: Array[String]) -> void:
	if not map_data.has("terrain") or not map_data.has("deployment"):
		return
	var terrain: Array = map_data["terrain"]
	var deployment: Array = map_data["deployment"]
	for row_index in mini(terrain.size(), deployment.size()):
		var terrain_line := String(terrain[row_index])
		var deployment_line := String(deployment[row_index])
		for column_index in mini(terrain_line.length(), deployment_line.length()):
			if terrain_line[column_index] != "#":
				continue
			var code := deployment_line[column_index]
			if code == "1" or code == "2":
				errors.append(GameText.battle_ui("config.validate_wall_deployment") % [column_index, row_index])


static func _normalize_classes(raw: Variant, errors: Array[String]) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append(GameText.battle_ui("config.normalize_classes"))
		return {}
	var source: Dictionary = raw
	var known := class_ids()
	for raw_key in source.keys():
		var key: String = String(raw_key)
		if not known.has(key):
			errors.append(GameText.battle_ui("config.normalize_classes_2") % key)
	var result: Dictionary = {}
	for class_id in known:
		if not source.has(class_id):
			errors.append(GameText.battle_ui("battle_config.validate_classes_2") % class_id)
			continue
		var raw_definition = source[class_id]
		if typeof(raw_definition) != TYPE_DICTIONARY:
			errors.append(GameText.battle_ui("config.normalize_classes_3") % class_id)
			continue
		var definition: Dictionary = raw_definition
		var has_radius := false
		for raw_key in definition.keys():
			var field: String = String(raw_key)
			if field == "radius":
				has_radius = true
				continue
			if CLASS_OPTIONAL_FIELDS.has(field):
				continue
			if not CLASS_FIELDS.has(field):
				errors.append(GameText.battle_ui("config.normalize_classes_4") % [class_id, field])
		if has_radius:
			errors.append(GameText.battle_ui("config.normalize_classes_5") % class_id)
		var normalized: Dictionary = {}
		for field in CLASS_FIELDS:
			var field_name := String(field)
			if not definition.has(field_name):
				errors.append(GameText.battle_ui("battle_config.validate_class_definition") % [class_id, field_name])
				continue
			if field_name == "body_size":
				var body = _normalize_vec2(definition[field_name], GameText.battle_ui("config.normalize_classes.body") % class_id, errors)
				if typeof(body) == TYPE_VECTOR2:
					var body_vec: Vector2 = body
					if body_vec.x <= 0.0 or body_vec.y <= 0.0:
						errors.append(GameText.battle_ui("config.normalize_classes_6") % class_id)
					normalized["body_size"] = body_vec
				continue
			var number_raw = definition[field_name]
			if typeof(number_raw) != TYPE_INT and typeof(number_raw) != TYPE_FLOAT:
				errors.append(GameText.battle_ui("battle_config.validate_class_definition_2") % [class_id, field_name])
				continue
			var number := float(number_raw)
			if not is_finite(number):
				errors.append(GameText.battle_ui("battle_config.validate_class_definition_3") % [class_id, field_name])
				continue
			normalized[field_name] = number
		if normalized.has("body_size"):
			var body_vec: Vector2 = normalized["body_size"]
			var hurt := _normalize_hurt_fields(definition, GameText.battle_ui("config.normalize_classes.hurt") % class_id, body_vec, false, errors)
			for hurt_key in hurt.keys():
				normalized[hurt_key] = hurt[hurt_key]
			errors.append_array(validate_class_definition(class_id, normalized))
		result[class_id] = normalized
	return result


static func _normalize_placements(
	raw: Variant, classes: Dictionary, errors: Array[String]
) -> Array:
	if typeof(raw) != TYPE_ARRAY:
		errors.append(GameText.battle_ui("config.normalize_placements"))
		return []
	var source: Array = raw
	var result: Array = []
	var seen_ids: Dictionary = {}
	for index in source.size():
		var label := GameText.battle_ui("battle_config.validate_deployment.label") % (index + 1)
		var raw_placement = source[index]
		if typeof(raw_placement) != TYPE_DICTIONARY:
			errors.append(GameText.battle_ui("config.normalize_placements_2") % label)
			continue
		var placement: Dictionary = raw_placement
		for raw_key in placement.keys():
			var key: String = String(raw_key)
			if not PLACEMENT_KEYS.has(key):
				errors.append(GameText.battle_ui("config.normalize_placements_3") % [label, key])
		var normalized: Dictionary = {}
		var id_raw = placement.get("id", null)
		if typeof(id_raw) != TYPE_STRING or String(id_raw).is_empty():
			errors.append(GameText.battle_ui("battle_config.validate_deployment_4") % label)
		else:
			var unit_id := String(id_raw)
			if seen_ids.has(unit_id):
				errors.append(GameText.battle_ui("battle_config.validate_deployment_5") % unit_id)
			else:
				seen_ids[unit_id] = true
			normalized["id"] = unit_id
		var team_raw = placement.get("team", null)
		if typeof(team_raw) != TYPE_STRING:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_6") % label)
		else:
			var team := String(team_raw)
			if team != TEAM_RED and team != TEAM_BLUE:
				errors.append(GameText.battle_ui("battle_config.validate_deployment_7") % [label, team])
			else:
				normalized["team"] = team
		var class_raw = placement.get("class_id", null)
		if typeof(class_raw) != TYPE_STRING or String(class_raw).is_empty():
			errors.append(GameText.battle_ui("battle_config.validate_deployment_8") % label)
		else:
			var class_id := String(class_raw)
			if not classes.has(class_id):
				errors.append(GameText.battle_ui("battle_sim.validate_placements") % [label, class_id])
			else:
				normalized["class_id"] = class_id
		var position_raw = placement.get("position", null)
		var position = _normalize_vec2(position_raw, "%s.position" % label, errors)
		if typeof(position) == TYPE_VECTOR2:
			normalized["position"] = position
		var body_size: Vector2 = DEFAULT_BODY_SIZE
		if placement.has("body_size"):
			var override = _normalize_vec2(placement["body_size"], "%s.body_size" % label, errors)
			if typeof(override) == TYPE_VECTOR2:
				body_size = override
				if body_size.x <= 0.0 or body_size.y <= 0.0:
					errors.append(GameText.battle_ui("config.normalize_placements_4") % label)
		elif normalized.has("class_id") and classes.has(String(normalized["class_id"])):
			var definition = classes[String(normalized["class_id"])]
			if typeof(definition) == TYPE_DICTIONARY and definition.has("body_size"):
				var class_body = definition["body_size"]
				if typeof(class_body) == TYPE_VECTOR2:
					body_size = class_body
		normalized["body_size"] = body_size
		_normalize_placement_hurt(placement, normalized, classes, body_size, label, errors)
		result.append(normalized)
	return result


static func _normalize_options(raw: Variant, errors: Array[String]) -> Dictionary:
	var result := default_options()
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append(GameText.battle_ui("config.normalize_options"))
		return result
	var source: Dictionary = raw
	for raw_key in source.keys():
		var key: String = String(raw_key)
		if not OPTION_KEYS.has(key):
			errors.append(GameText.battle_ui("config.normalize_options_2") % key)
	if source.has("max_units"):
		var value := _normalize_integer(source["max_units"], "options.max_units", errors)
		if value < 1:
			errors.append(GameText.battle_ui("config.normalize_options_3"))
		else:
			result["max_units"] = value
	if source.has("timeout"):
		var value_raw = source["timeout"]
		if typeof(value_raw) != TYPE_INT and typeof(value_raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("config.normalize_options_4"))
		elif not is_finite(float(value_raw)) or float(value_raw) <= 0.0:
			errors.append(GameText.battle_ui("config.normalize_options_4"))
		else:
			result["timeout"] = float(value_raw)
	if source.has("retarget_interval"):
		var value_raw = source["retarget_interval"]
		if typeof(value_raw) != TYPE_INT and typeof(value_raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("config.normalize_options_5"))
		elif not is_finite(float(value_raw)) or float(value_raw) <= 0.0:
			errors.append(GameText.battle_ui("config.normalize_options_5"))
		else:
			result["retarget_interval"] = float(value_raw)
	if source.has("random_seed"):
		result["random_seed"] = _normalize_integer(source["random_seed"], "options.random_seed", errors)
	if source.has("target_epsilon"):
		var value_raw = source["target_epsilon"]
		if typeof(value_raw) != TYPE_INT and typeof(value_raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("config.normalize_options_6"))
		elif not is_finite(float(value_raw)) or float(value_raw) <= 0.0:
			errors.append(GameText.battle_ui("config.normalize_options_6"))
		else:
			result["target_epsilon"] = float(value_raw)
	return result


## JSON has no integer type: accept an integral numeric and normalize to int.
static func _normalize_integer(raw: Variant, label: String, errors: Array[String]) -> int:
	if typeof(raw) == TYPE_INT:
		return int(raw)
	if typeof(raw) == TYPE_FLOAT:
		var value := float(raw)
		if is_finite(value) and absf(value - roundf(value)) <= 1e-9:
			return int(roundf(value))
		errors.append(GameText.battle_ui("config.normalize_integer") % label)
		return 0
	errors.append(GameText.battle_ui("config.normalize_integer") % label)
	return 0


static func _normalize_vec2(raw: Variant, label: String, errors: Array[String]) -> Variant:
	var x := 0.0
	var y := 0.0
	if typeof(raw) == TYPE_VECTOR2:
		var vector: Vector2 = raw
		x = vector.x
		y = vector.y
	elif typeof(raw) == TYPE_ARRAY:
		var values: Array = raw
		if values.size() != 2:
			errors.append(GameText.battle_ui("config.normalize_vec2") % label)
			return null
		if not _is_number(values[0]) or not _is_number(values[1]):
			errors.append(GameText.battle_ui("config.normalize_vec2_2") % label)
			return null
		x = float(values[0])
		y = float(values[1])
	else:
		errors.append(GameText.battle_ui("config.normalize_vec2") % label)
		return null
	if not is_finite(x) or not is_finite(y):
		errors.append(GameText.battle_ui("config.normalize_vec2_3") % label)
		return null
	return Vector2(x, y)


static func _is_number(raw: Variant) -> bool:
	return typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT


## Validate and normalize optional class hurt metadata. The default circle radius
## is NOT materialized here: a placement-level default must follow the final display
## body_size, so an absent class radius stays absent (the placement fills it in).
static func _normalize_hurt_fields(
	source: Dictionary, label: String, body_size: Vector2, materialize_radius: bool, errors: Array[String]
) -> Dictionary:
	var shape := "circle"
	if source.has("hurt_shape"):
		var shape_raw = source["hurt_shape"]
		if typeof(shape_raw) != TYPE_STRING or not HURT_SHAPES.has(String(shape_raw)):
			errors.append(GameText.battle_ui("config.normalize_hurt_fields") % label)
		else:
			shape = String(shape_raw)
	var radius_defined := false
	var radius := 0.0
	if source.has("hurt_radius"):
		var radius_raw = source["hurt_radius"]
		if not _is_number(radius_raw):
			errors.append(GameText.battle_ui("config.normalize_hurt_fields_2") % label)
		else:
			var value := float(radius_raw)
			if not is_finite(value) or value <= 0.0:
				errors.append(GameText.battle_ui("config.normalize_hurt_fields_2") % label)
			else:
				radius = value
				radius_defined = true
	if shape == "rect" and source.has("hurt_radius"):
		errors.append(GameText.battle_ui("config.normalize_hurt_fields_3") % label)
	var result: Dictionary = {"hurt_shape": shape}
	if shape == "circle":
		if not radius_defined and materialize_radius:
			radius = _default_circle_radius(body_size)
		if radius_defined or materialize_radius:
			result["hurt_radius"] = radius
	return result


## Resolve one placement's effective hurt metadata. The placement value wins,
## otherwise the class value is inherited. A circle with neither defaults to
## min(effective display body_size)/2; a rect always uses body_size/2.
static func _normalize_placement_hurt(
	placement: Dictionary,
	normalized: Dictionary,
	classes: Dictionary,
	body_size: Vector2,
	label: String,
	errors: Array[String]
) -> void:
	var class_definition: Dictionary = {}
	var class_id := String(normalized.get("class_id", ""))
	if not class_id.is_empty() and classes.has(class_id):
		var raw_definition = classes[class_id]
		if typeof(raw_definition) == TYPE_DICTIONARY:
			class_definition = raw_definition
	var shape := String(class_definition.get("hurt_shape", "circle"))
	if shape != "circle" and shape != "rect":
		shape = "circle"
	if placement.has("hurt_shape"):
		var shape_raw = placement["hurt_shape"]
		if typeof(shape_raw) != TYPE_STRING or not HURT_SHAPES.has(String(shape_raw)):
			errors.append(GameText.battle_ui("config.normalize_placement_hurt") % label)
		else:
			shape = String(shape_raw)
	var radius_defined := false
	var radius := 0.0
	if placement.has("hurt_radius"):
		var radius_raw = placement["hurt_radius"]
		if not _is_number(radius_raw):
			errors.append(GameText.battle_ui("config.normalize_placement_hurt_2") % label)
		else:
			var value := float(radius_raw)
			if not is_finite(value) or value <= 0.0:
				errors.append(GameText.battle_ui("config.normalize_placement_hurt_2") % label)
			else:
				radius = value
				radius_defined = true
	var class_radius_defined := false
	if class_definition.has("hurt_radius"):
		var class_radius_raw = class_definition["hurt_radius"]
		if _is_number(class_radius_raw) and is_finite(float(class_radius_raw)) and float(class_radius_raw) > 0.0:
			class_radius_defined = true
			if not radius_defined:
				radius = float(class_radius_raw)
	if shape == "rect":
		if radius_defined or class_radius_defined:
			errors.append(GameText.battle_ui("config.normalize_hurt_fields_3") % label)
		normalized["hurt_shape"] = "rect"
		return
	normalized["hurt_shape"] = "circle"
	if not radius_defined and not class_radius_defined:
		radius = _default_circle_radius(body_size)
	normalized["hurt_radius"] = radius


## Circle hurt radius default: half of the smaller display dimension.
static func _default_circle_radius(body_size: Vector2) -> float:
	return maxf(0.0, minf(body_size.x, body_size.y) * 0.5)


# ---------------------------------------------------------------------------
# Public validators (signatures follow the original config where usable)
# ---------------------------------------------------------------------------

## Validate one class definition. `body_size` is required; `radius` is not a field
## and is reported as an unknown legacy field by the strict loader.
static func validate_class_definition(class_id: String, definition: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var values: Dictionary = {}
	for field in CLASS_FIELDS:
		var field_name := String(field)
		if not definition.has(field_name):
			errors.append(GameText.battle_ui("battle_config.validate_class_definition") % [class_id, field_name])
			continue
		var raw = definition[field_name]
		if field_name == "body_size":
			if typeof(raw) != TYPE_VECTOR2:
				errors.append(GameText.battle_ui("config.validate_class_definition") % class_id)
			else:
				var body: Vector2 = raw
				if not is_finite(body.x) or not is_finite(body.y) or body.x <= 0.0 or body.y <= 0.0:
					errors.append(GameText.battle_ui("config.validate_class_definition_2") % class_id)
				else:
					values[field_name] = body
			continue
		var raw_type := typeof(raw)
		if raw_type != TYPE_INT and raw_type != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_config.validate_class_definition_2") % [class_id, field_name])
			continue
		var number := float(raw)
		if not is_finite(number):
			errors.append(GameText.battle_ui("battle_config.validate_class_definition_3") % [class_id, field_name])
			continue
		values[field_name] = number
	if not errors.is_empty():
		return errors

	var is_melee := class_id == "tank" or class_id == "warrior"
	var is_ranged := class_id == "archer" or class_id == "mage"

	var hurt_shape := "circle"
	if definition.has("hurt_shape"):
		var shape_raw = definition["hurt_shape"]
		if typeof(shape_raw) != TYPE_STRING or not HURT_SHAPES.has(String(shape_raw)):
			errors.append(GameText.battle_ui("config.normalize_hurt_fields") % class_id)
		else:
			hurt_shape = String(shape_raw)
	var has_hurt_radius := definition.has("hurt_radius")
	if has_hurt_radius:
		var hurt_radius_raw = definition["hurt_radius"]
		if (
			not _is_number(hurt_radius_raw)
			or not is_finite(float(hurt_radius_raw))
			or float(hurt_radius_raw) <= 0.0
		):
			errors.append(GameText.battle_ui("config.normalize_hurt_fields_2") % class_id)
	if hurt_shape == "rect" and has_hurt_radius:
		errors.append(GameText.battle_ui("config.normalize_hurt_fields_3") % class_id)

	var hp := float(values["hp"])
	var damage := float(values["damage"])
	var attack_interval := float(values["attack_interval"])
	var attack_range := float(values["range"])
	var windup := float(values["windup"])
	var backswing := float(values["backswing"])
	var move_speed := float(values["move_speed"])
	var projectile_speed := float(values["projectile_speed"])
	var aoe_radius := float(values["aoe_radius"])

	if hp <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_4") % class_id)
	if hurt_shape == "rect":
		if absf(move_speed) > NUMERIC_EPSILON:
			errors.append(GameText.battle_ui("config.validate_class_definition_3") % class_id)
	elif move_speed <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_7") % class_id)
	if damage < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_8") % class_id)
	if attack_range < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_9") % class_id)
	if windup < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_10") % class_id)
	if backswing < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_11") % class_id)
	if aoe_radius < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_12") % class_id)
	if is_ranged and projectile_speed <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_13") % class_id)
	if not is_ranged and not is_melee and projectile_speed < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_14") % class_id)
	if attack_interval <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_15") % class_id)
	elif attack_interval + NUMERIC_EPSILON < windup + backswing:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_16") % class_id)
	if is_melee and windup > 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_17") % class_id)
	return errors


## Validate all four canonical classes; unknown class ids are rejected.
static func validate_classes(definitions: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if definitions.is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_classes"))
		return errors
	var known := class_ids()
	for class_id in known:
		if not definitions.has(class_id):
			errors.append(GameText.battle_ui("battle_config.validate_classes_2") % class_id)
			continue
		var definition = definitions[class_id]
		if typeof(definition) != TYPE_DICTIONARY:
			errors.append(GameText.battle_ui("battle_config.validate_classes_3") % class_id)
			continue
		errors.append_array(validate_class_definition(class_id, definition))
	for raw_key in definitions.keys():
		var key: String = String(raw_key)
		if not known.has(key):
			errors.append(GameText.battle_ui("battle_config.validate_classes_4") % key)
	return errors


## Validate a runtime map dictionary (width/height/deployment/terrain).
static func validate_map(map_data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if map_data.is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_map"))
		return errors
	if typeof(map_data.get("id", null)) != TYPE_STRING or String(map_data["id"]).strip_edges().is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_map_2"))
	if typeof(map_data.get("name", null)) != TYPE_STRING:
		errors.append(GameText.battle_ui("battle_config.validate_map_3"))
	var width_raw = map_data.get("width", null)
	var height_raw = map_data.get("height", null)
	if typeof(width_raw) != TYPE_INT or typeof(height_raw) != TYPE_INT:
		errors.append(GameText.battle_ui("battle_config.validate_map_4"))
		return errors
	var width := int(width_raw)
	var height := int(height_raw)
	if width <= 0 or height <= 0:
		errors.append(GameText.battle_ui("battle_config.validate_map_5"))
		return errors
	var deployment_raw = map_data.get("deployment", null)
	if typeof(deployment_raw) != TYPE_ARRAY:
		errors.append(GameText.battle_ui("battle_config.validate_map_6"))
		return errors
	var rows: Array = deployment_raw
	if rows.size() != height:
		errors.append(GameText.battle_ui("battle_config.validate_map_7"))
		return errors
	for row_index in rows.size():
		if typeof(rows[row_index]) != TYPE_STRING:
			errors.append(GameText.battle_ui("battle_config.validate_map_8") % (row_index + 1))
			continue
		var line := String(rows[row_index])
		if line.length() != width:
			errors.append(GameText.battle_ui("battle_config.validate_map_9") % (row_index + 1))
			continue
		for column_index in line.length():
			var code := line[column_index]
			if code != "0" and code != "1" and code != "2":
				errors.append(GameText.battle_ui("battle_config.validate_map_10") % [row_index + 1, column_index + 1])
				break
	if map_data.has("terrain"):
		var terrain_raw = map_data["terrain"]
		if typeof(terrain_raw) != TYPE_ARRAY:
			errors.append(GameText.battle_ui("config.validate_map"))
		else:
			var terrain_rows: Array = terrain_raw
			if terrain_rows.size() != height:
				errors.append(GameText.battle_ui("config.validate_map_2"))
			else:
				for row_index in terrain_rows.size():
					if typeof(terrain_rows[row_index]) != TYPE_STRING:
						errors.append(GameText.battle_ui("config.validate_map_3") % (row_index + 1))
						continue
					var terrain_line := String(terrain_rows[row_index])
					if terrain_line.length() != width:
						errors.append(GameText.battle_ui("config.validate_map_4") % (row_index + 1))
						continue
					var deployment_line := ""
					if row_index < rows.size() and typeof(rows[row_index]) == TYPE_STRING:
						deployment_line = String(rows[row_index])
					for column_index in terrain_line.length():
						var kind := terrain_line[column_index]
						if kind != "." and kind != "#" and kind != "F":
							errors.append(GameText.battle_ui("config.validate_map_5") % [row_index + 1, column_index + 1])
							break
						if kind == "#" and column_index < deployment_line.length():
							var code := deployment_line[column_index]
							if code == "1" or code == "2":
								errors.append(GameText.battle_ui("config.validate_map_6") % [column_index, row_index])
	return errors


## Validate deployment. Bodies may overlap freely and only the CENTER point is
## validated: it must sit in the owning team's deployment cell and outside wall
## interiors. Display extents (body_size) may overhang walls or the map border.
## Rect hurt targets must be static, so their effective class move_speed must be 0.
## `classes` may be empty for a placement-only validation; normalized placements
## already carry their effective hurt fields.
static func validate_deployment(
	map_data: Dictionary, placements: Array, max_units: int = 4, classes: Dictionary = {},
		required_teams: Array = [TEAM_RED, TEAM_BLUE]
) -> Array[String]:
	var errors: Array[String] = []
	if max_units <= 0:
		errors.append(GameText.battle_ui("battle_config.validate_deployment"))
		return errors
	if placements.is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_deployment_2"))
		return errors
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if width <= 0 or height <= 0:
		return errors
	var seen_ids: Dictionary = {}
	var occupied: Dictionary = {}
	var red_count := 0
	var blue_count := 0
	for index in placements.size():
		var label := GameText.battle_ui("battle_config.validate_deployment.label") % (index + 1)
		var raw = placements[index]
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_3") % label)
			continue
		var placement: Dictionary = raw
		if typeof(placement.get("id", null)) != TYPE_STRING or String(placement["id"]).is_empty():
			errors.append(GameText.battle_ui("battle_config.validate_deployment_4") % label)
		else:
			var unit_id := String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append(GameText.battle_ui("battle_config.validate_deployment_5") % unit_id)
			else:
				seen_ids[unit_id] = true
		var team := ""
		if typeof(placement.get("team", null)) != TYPE_STRING:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_6") % label)
		else:
			team = String(placement["team"])
			if team != TEAM_RED and team != TEAM_BLUE:
				errors.append(GameText.battle_ui("battle_config.validate_deployment_7") % [label, team])
				team = ""
		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING or String(placement["class_id"]).is_empty():
			errors.append(GameText.battle_ui("battle_config.validate_deployment_8") % label)
		else:
			class_id = String(placement["class_id"])
		var position_raw = placement.get("position", null)
		if typeof(position_raw) != TYPE_VECTOR2:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_9") % label)
			continue
		var position: Vector2 = position_raw
		if not is_finite(position.x) or not is_finite(position.y):
			errors.append(GameText.battle_ui("battle_config.validate_deployment_10") % label)
			continue
		var cell := Vector2i(int(floor(position.x)), int(floor(position.y)))
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_11") % label)
			continue
		var center := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
		if position.distance_to(center) > CENTER_EPSILON:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_12") % label)
		var cell_key := "%d,%d" % [cell.x, cell.y]
		if occupied.has(cell_key):
			errors.append(GameText.battle_ui("battle_config.validate_deployment_13") % [cell.x, cell.y])
		else:
			occupied[cell_key] = true
		var terrain_kind := terrain_kind_at(map_data, cell)
		if terrain_kind == "#":
			errors.append(GameText.battle_ui("config.validate_deployment") % [label, cell.x, cell.y])
		elif terrain_kind == "F":
			if class_id != "mage" and class_id != "archer":
				errors.append(GameText.battle_ui("config.validate_deployment_2") % [label, cell.x, cell.y])
		if team != "":
			if allowed_team_at(map_data, cell) != team:
				errors.append(GameText.battle_ui("battle_config.validate_deployment_14") % [label, cell.x, cell.y, team])
			if team == TEAM_RED:
				red_count += 1
			else:
				blue_count += 1
		# body_size is display bounds only. It must be a positive finite vector, but
		# it may overhang walls/borders: only the center point is validated.
		var body_size: Vector2 = DEFAULT_BODY_SIZE
		if placement.has("body_size"):
			if typeof(placement["body_size"]) != TYPE_VECTOR2:
				errors.append(GameText.battle_ui("config.validate_deployment_3") % label)
				continue
			body_size = placement["body_size"]
			if body_size.x <= 0.0 or body_size.y <= 0.0 or not is_finite(body_size.x) or not is_finite(body_size.y):
				errors.append(GameText.battle_ui("config.validate_deployment_4") % label)
				continue
		var class_definition: Dictionary = {}
		if not class_id.is_empty() and classes.has(class_id):
			var raw_definition = classes[class_id]
			if typeof(raw_definition) == TYPE_DICTIONARY:
				class_definition = raw_definition
		var effective_shape := String(class_definition.get("hurt_shape", "circle"))
		if effective_shape != "circle" and effective_shape != "rect":
			effective_shape = "circle"
		if placement.has("hurt_shape"):
			var shape_raw = placement["hurt_shape"]
			if typeof(shape_raw) != TYPE_STRING or not HURT_SHAPES.has(String(shape_raw)):
				errors.append(GameText.battle_ui("config.normalize_placement_hurt") % label)
			else:
				effective_shape = String(shape_raw)
		if placement.has("hurt_radius"):
			var radius_raw = placement["hurt_radius"]
			if (
				not _is_number(radius_raw)
				or not is_finite(float(radius_raw))
				or float(radius_raw) <= 0.0
			):
				errors.append(GameText.battle_ui("config.normalize_placement_hurt_2") % label)
		var radius_source := placement.has("hurt_radius") or class_definition.has("hurt_radius")
		if effective_shape == "rect":
			if radius_source:
				errors.append(GameText.battle_ui("config.normalize_hurt_fields_3") % label)
			if class_definition.has("move_speed"):
				var speed_raw = class_definition["move_speed"]
				if _is_number(speed_raw) and absf(float(speed_raw)) > NUMERIC_EPSILON:
					errors.append(GameText.battle_ui("config.validate_deployment_5") % label)
	if red_count == 0 and TEAM_RED in required_teams:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_15"))
	if blue_count == 0 and TEAM_BLUE in required_teams:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_16"))
	if red_count > max_units:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_17") % max_units)
	if blue_count > max_units:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_18") % max_units)
	return errors


# ---------------------------------------------------------------------------
# Map cell helpers (same notation as the old battle core)
# ---------------------------------------------------------------------------

static func deployment_code_at(map_data: Dictionary, cell: Vector2i) -> String:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if width <= 0 or height <= 0:
		return ""
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return ""
	var deployment = map_data.get("deployment", null)
	if typeof(deployment) != TYPE_ARRAY:
		return ""
	var rows: Array = deployment
	if cell.y >= rows.size():
		return ""
	if typeof(rows[cell.y]) != TYPE_STRING:
		return ""
	var line := String(rows[cell.y])
	if cell.x >= line.length():
		return ""
	return line[cell.x]


## '.' ground, '#' obstacle, 'F' fixed platform. Out of bounds is '#'.
static func terrain_kind_at(map_data: Dictionary, cell: Vector2i) -> String:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return "#"
	var terrain = map_data.get("terrain", null)
	if typeof(terrain) != TYPE_ARRAY:
		return "."
	var rows: Array = terrain
	if cell.y >= rows.size():
		return "."
	if typeof(rows[cell.y]) != TYPE_STRING:
		return "."
	var line := String(rows[cell.y])
	if cell.x >= line.length():
		return "."
	return line[cell.x]


static func allowed_team_at(map_data: Dictionary, cell: Vector2i) -> String:
	var code := deployment_code_at(map_data, cell)
	if code == "1":
		return TEAM_RED
	if code == "2":
		return TEAM_BLUE
	return ""


static func is_deployment_allowed(map_data: Dictionary, cell: Vector2i, team: String) -> bool:
	return allowed_team_at(map_data, cell) == team


# ---------------------------------------------------------------------------
# Preset maps
# ---------------------------------------------------------------------------

static func _normal_map() -> Dictionary:
	var rows: Array[String] = []
	for _index in 8:
		rows.append("1110000222")
	return {
		"id": "normal",
		"name": GameText.battle_ui("battle_config.normal_map.name"),
		"width": 10,
		"height": 8,
		"deployment": rows
	}


static func _open_map() -> Dictionary:
	var rows: Array[String] = []
	for _index in 10:
		rows.append("111100000002222")
	return {
		"id": "open15x10",
		"name": GameText.battle_ui("config.open_map.name"),
		"width": 15,
		"height": 10,
		"deployment": rows
	}


static func parse_runtime_options(options: Dictionary, errors: Array[String]) -> Dictionary:
	var defaults := default_options()
	var max_units := int(defaults["max_units"])
	var timeout := float(defaults["timeout"])
	var retarget_interval := float(defaults["retarget_interval"])
	var random_seed := int(defaults["random_seed"])
	var target_epsilon := float(defaults["target_epsilon"])
	var rescue_red := false
	var rescue_fraction := 0.30
	if options.has("rescue_red"):
		if typeof(options["rescue_red"]) != TYPE_BOOL:
			errors.append(GameText.battle_ui("battle_sim.parse_options_9"))
		else:
			rescue_red = bool(options["rescue_red"])
	if options.has("rescue_fraction"):
		var raw = options["rescue_fraction"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_10"))
		elif not is_finite(float(raw)) or float(raw) <= 0.0 or float(raw) > 1.0:
			errors.append(GameText.battle_ui("battle_sim.parse_options_10"))
		else:
			rescue_fraction = float(raw)
	if options.has("random_seed"):
		if typeof(options["random_seed"]) != TYPE_INT:
			errors.append(GameText.battle_ui("battle_sim.parse_options"))
		else:
			random_seed = options["random_seed"]
	if options.has("target_epsilon"):
		var raw = options["target_epsilon"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_2"))
		elif not is_finite(float(raw)) or float(raw) <= 0.0:
			errors.append(GameText.battle_ui("battle_sim.parse_options_2"))
		else:
			target_epsilon = float(raw)
	if options.has("max_units"):
		var raw = options["max_units"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_3"))
		else:
			var value := float(raw)
			if not is_finite(value) or value < 1.0 or absf(value - roundf(value)) > 1e-6:
				errors.append(GameText.battle_ui("battle_sim.parse_options_4"))
			else:
				max_units = int(roundf(value))
	if options.has("timeout"):
		var raw = options["timeout"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_5"))
		else:
			var value := float(raw)
			if not is_finite(value) or value <= 0.0:
				errors.append(GameText.battle_ui("battle_sim.parse_options_6"))
			else:
				timeout = value
	if options.has("retarget_interval"):
		var raw = options["retarget_interval"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_7"))
		else:
			var value := float(raw)
			if not is_finite(value) or value <= 0.0:
				errors.append(GameText.battle_ui("battle_sim.parse_options_8"))
			else:
				retarget_interval = value
	return {
		"random_seed": random_seed,
		"target_epsilon": target_epsilon,
		"max_units": max_units,
		"timeout": timeout,
		"retarget_interval": retarget_interval,
		"rescue_red": rescue_red,
		"rescue_fraction": rescue_fraction,
	}
