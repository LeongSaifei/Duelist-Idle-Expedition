extends RefCounted
## Shared loader and schema validator for per-stage expedition configs under data/expedition/stages/.

const Catalog = preload("res://scripts/models/expedition/expedition_catalog.gd")
const SchemaCheck = preload("res://scripts/contracts/catalog_schema.gd")
const DIRECTORY := "res://data/expedition/stages/"
const WAVES := "res://data/expedition/waves.json"


static func path_for(id: String) -> String:
	return DIRECTORY + id + ".json"


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


static func prepare(campaign: Dictionary, layouts: Dictionary, errors: Array[String], wave_schema: Variant,
		read_override := Callable()) -> Dictionary:
	var source := read_override if read_override.is_valid() else read
	if not layouts.get("maps") is Dictionary:
		errors.append(Catalog.LAYOUTS_PATH + ": missing board library")
		return {}
	_bind(campaign, layouts, errors, source, wave_schema)
	if not errors.is_empty():
		return {}
	var boards := Catalog.prepare_layouts(campaign, layouts, errors)
	Catalog.validate(campaign, boards, errors)
	return boards


static func _bind(campaign: Dictionary, layouts: Dictionary, errors: Array[String], source: Callable,
		wave_schema: Variant) -> void:
	var library: Dictionary = source.call(WAVES)
	for key: String in library:
		var spec: Variant = library[key]
		if not spec is Dictionary or not spec.get("boards") is Array or spec.boards.is_empty():
			errors.append(WAVES + "/" + key + ": missing compatible boards")
			continue
		for id: Variant in spec.boards:
			if not id is String or not layouts.maps.has(id):
				errors.append(WAVES + "/" + key + ": unknown compatible board " + str(id))
		SchemaCheck.check(spec.get("template"), wave_schema, WAVES + "/" + key, errors)
		var variants: Variant = spec.get("by_board", {})
		if not variants is Dictionary:
			errors.append(WAVES + "/" + key + ": invalid board variants")
			continue
		for id: String in variants:
			if id not in spec.boards:
				errors.append(WAVES + "/" + key + ": board variant is incompatible " + id)
			SchemaCheck.check(variants[id], wave_schema, WAVES + "/" + key + "/by_board/" + id, errors)
	if not errors.is_empty():
		return
	var records := {}
	var board_routes := {}
	var templates := []
	var overrides := {}
	for slot in range(1, 6):
		var wave: Dictionary = library.get("wave_slot_%d" % slot, {})
		var template: Variant = wave.get("template")
		if not template is Dictionary or not template.get("waves") is Array:
			errors.append(WAVES + ": missing template for slot %d" % slot)
			return
		templates.append(template)
	var landmarks: Dictionary = source.call("res://assets/icons/expedition/landmarks/landmarks.json")
	for region in campaign.regions.size():
		for slot in range(1, 6):
			var id := "stage_%03d" % (region * 5 + slot)
			var path := path_for(id)
			var row: Dictionary = source.call(path)
			if row.get("id") != id or row.get("region") != region or row.get("slot") != slot:
				errors.append(path + ": invalid id, region or slot")
				continue
			var wave: Variant = library.get(row.get("waves"), {})
			var map_id: String = str(row.get("board", ""))
			if not wave is Dictionary or not wave.get("boards") is Array or not map_id in wave.boards:
				errors.append(path + ": incompatible board and wave set")
				continue
			if not layouts.maps.has(map_id) or not landmarks.has(row.get("landmark")) or not row.get("art") is Dictionary:
				errors.append(path + ": unknown board, landmark or missing art")
				continue
			if row.get("unlock") != ("duel" if slot == 5 else "region" if slot == 1 else "previous") or row.get("reward") != "regional":
				errors.append(path + ": unsupported gate or reward rule")
				continue
			var template: Variant = wave.get("by_board", {}).get(map_id, wave.get("template"))
			if not template is Dictionary or not template.get("waves") is Array:
				errors.append(path + ": missing waves")
				continue
			records[id] = row
			board_routes[id] = map_id
			if row.waves != "wave_slot_%d" % slot or wave.get("by_board", {}).has(map_id):
				overrides[id] = template
	if not errors.is_empty():
		return
	campaign.stage_templates = templates
	campaign.stage_overrides = overrides
	campaign.stage_records = records
	layouts.by_stage = board_routes
	layouts.default_by_slot = []
	for slot in range(1, 6):
		layouts.default_by_slot.append(board_routes["stage_%03d" % slot])
