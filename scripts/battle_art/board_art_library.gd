extends RefCounted
## Theme recipes and per-level appearance only. No geometry is stored here.
const CATALOG := "res://data/map_art/themes.json"
const ASSIGNMENTS := "res://data/map_art/assignments.json"
const THEME_IDS := ["shrine","overgrown","spring_shrine","summer_grove","autumn_court","winter_shrine","moonlit_shrine","mist_valley","reed_marsh","fungal_karst","crystal_depths","frost_forest","snow_pass","basalt_rift","ashen_fortress","river_sanctuary"]
const SCENE_EXPANSION := "res://data/map_art/scene_expansion.json"
static var _dressings: Dictionary={}
static var _catalog: Dictionary = {}
static var _assignments: Dictionary = {}
static var _stamp := -1

static func dressing_recipe(id: String) -> Dictionary:
	if _dressings.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(SCENE_EXPANSION))
		if parsed is Dictionary:
			for scene in parsed.get("scenes",[]):_dressings[str(scene.dressing)]=scene
	return _dressings.get(id,{}).duplicate(true)

static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if parsed is Dictionary: _catalog = parsed
	return _catalog.duplicate(true)

static func recipe(id: String) -> Dictionary:
	if _catalog.is_empty():catalog()
	return _catalog.get("themes",{}).get(id,{}).duplicate(true)

static func preset(id: String) -> Dictionary:
	var result := recipe(id)
	result.erase("name")
	result.theme = id if id in THEME_IDS else "shrine"
	return result

static func assignments(path: String = ASSIGNMENTS) -> Dictionary:
	return _levels(path).duplicate(true)

static func _levels(path: String) -> Dictionary:
	var stamp := int(FileAccess.get_modified_time(path)) if FileAccess.file_exists(path) else 0
	if path != ASSIGNMENTS or _stamp != stamp or _assignments.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		var raw = parsed.get("levels",{}) if parsed is Dictionary else {}
		var levels: Dictionary = raw if raw is Dictionary else {}
		if path != ASSIGNMENTS: return levels
		_assignments = levels
		_stamp = stamp
	return _assignments

static func apply_to_map(map_data: Dictionary, level_id: String, path: String = ASSIGNMENTS) -> Dictionary:
	var result := map_data.duplicate(true)
	var overrides = _levels(path).get(level_id,{})
	if overrides is Dictionary and not overrides.is_empty():
		var visual: Dictionary = result.get("visual",{}).duplicate(true)
		visual.merge(overrides.duplicate(true),true)
		result.visual = visual
	return result

static func save_assignment(level_id: String, visual: Dictionary, path: String = ASSIGNMENTS) -> Array[String]:
	if level_id.strip_edges().is_empty(): return ["关卡 ID 不能为空"]
	for forbidden in ["width","height","terrain","deployment","placements","rules","map"]:
		if visual.has(forbidden):return ["关卡外观配置不能保存地图规格或规则："+forbidden]
	var levels := assignments(path)
	levels[level_id] = visual.duplicate(true)
	var absolute := ProjectSettings.globalize_path(path)
	var temp := absolute+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null: return ["无法保存关卡美术配置："+str(FileAccess.get_open_error())]
	file.store_string(JSON.stringify({"version":1,"levels":levels},"  ",false,true)+"\n")
	file.close()
	var error := DirAccess.rename_absolute(temp,absolute)
	if error != OK:
		DirAccess.remove_absolute(temp)
		return ["无法替换关卡美术配置："+str(error)]
	_stamp = -1
	return []
