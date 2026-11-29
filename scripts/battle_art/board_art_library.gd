extends RefCounted
## Theme recipes and per-level appearance only. No geometry is stored here.
const Data = preload("res://scripts/models/game_data.gd")
static var LIGHT_LABELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["board_art_library.light_labels"])
const CATALOG := "res://data/map_art/themes.json"
const StageFiles = preload("res://scripts/models/expedition_stage_files.gd")
const ASSIGNMENTS := "res://data/map_art/assignments.json"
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

static func theme_ids() -> Array:
	if _catalog.is_empty(): catalog()
	return _catalog.themes.keys()

static func canonical_recipe(id: String) -> String:
	return id if id.begins_with("art_") else "art_"+id

# Read-only migration for externally saved v1 maps. New assignments always store theme.
const LEGACY_DEFAULTS := {
	"biome_woodland":"art_summer_grove",
	"biome_wetland":"art_reed_marsh",
	"biome_snowland":"art_snow_pass",
	"biome_highlands":"art_basalt_rift",
	"biome_caverns":"art_fungal_karst",
	"biome_ruins":"art_overgrown",
	"biome_desert":"art_crescent_dunes",
	"biome_coast":"art_tide_pools",
	"biome_volcanic":"art_cinder_caldera",
	"biome_grassland":"art_wind_steppe"
}

static func selected_recipe(selection: Dictionary) -> String:
	if selection.has("theme"): return canonical_recipe(str(selection.theme))
	if selection.has("biome"):
		return str(LEGACY_DEFAULTS.get("biome_"+str(selection.biome).trim_prefix("biome_"),""))
	return "art_shrine"

static func selection_errors(selection: Dictionary) -> Array[String]:
	var theme := selected_recipe(selection)
	if theme not in theme_ids(): return [GameText.battle_ui("board_art_library.selection_errors") + theme]
	return []

static func recipe(id: String) -> Dictionary:
	if _catalog.is_empty():catalog()
	return _catalog.themes.get(canonical_recipe(id),{}).duplicate(true)

static func preset(id: String) -> Dictionary:
	var result := recipe(id)
	result.erase("render")
	result.theme = canonical_recipe(id) if not result.is_empty() else "art_shrine"
	return result

static func assignments(path: String = ASSIGNMENTS) -> Dictionary:
	return _levels(path).duplicate(true)

static func _levels(path: String) -> Dictionary:
	var stamp := int(FileAccess.get_modified_time(path)) if FileAccess.file_exists(path) else 0
	if path != ASSIGNMENTS or _stamp != stamp or _assignments.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		var raw = parsed.get("levels",{}) if parsed is Dictionary else {}
		var levels := {}
		if raw is Dictionary:
			for id in raw:
				var key := Data.canonical_stage_id(str(id))
				if key!=id and raw.has(key): continue
				levels[key]=appearance_only(raw[id]) if raw[id] is Dictionary else raw[id]
		if path == ASSIGNMENTS:
			for index in Data.REGIONS.size() * Data.STAGES_PER_REGION:
				var id := "stage_%03d" % (index + 1)
				var row := StageFiles.read(StageFiles.path_for(id))
				if row.get("art") is Dictionary:
					levels[id] = appearance_only(row.art)
		for id in levels.keys():
			var errors := selection_errors(levels[id]) if levels[id] is Dictionary else [GameText.battle_ui("board_art_library.levels.errors")]
			if not errors.is_empty():
				push_error("关卡 %s 外观：%s" % [id,"，".join(errors)])
		if path != ASSIGNMENTS: return levels
		_assignments = levels
		_stamp = stamp
	return _assignments

# Decode old portable maps on input. Current recipes own their effects directly.
static func migrate_surface(visual: Dictionary) -> Dictionary:
	if not visual.has("season") and visual.get("weather")!="auto": return visual
	var skin := visual.duplicate(true)
	var id := selected_recipe(skin)
	var preset_data := recipe(id)
	var cover: String = preset_data.get("ground_cover","leaves")
	if skin.has("season"):
		var covers := {"spring":"petals","summer":"none","autumn":"leaves","winter":"frost"}
		var old = skin.season
		if not covers.has(old): return skin # The schema validator reports the invalid field.
		cover = covers[old]
		skin.ground_cover = cover
		skin.rim_tree = {"spring":"sakura","summer":"bamboo","autumn":"maple","winter":"snow_pine"}[old]
		skin.erase("season")
	# These v1 recipes inherited automatic particles when a map omitted weather.
	var inherited := id in ["art_shrine","art_overgrown","art_spring_shrine","art_summer_grove","art_autumn_court","art_winter_shrine","art_moonlit_shrine","art_mist_valley"]
	if skin.get("weather")=="auto" or (inherited and not skin.has("weather")):
		skin.weather = {"petals":"petals","none":"night_fireflies","leaves":"leaves","frost":"snow"}.get(cover,"night_fireflies")
	return skin

# Older map documents keep their authored decks in visual.bridges. Treat them as
# source geometry when applying/replacing a skin, including an imported appearance.
static func appearance_only(visual: Dictionary) -> Dictionary:
	var skin:=migrate_surface(visual).duplicate(true)
	if skin.has("biome"):
		skin.theme=selected_recipe(skin)
		skin.erase("biome")
	if skin.has("theme"): skin.theme=canonical_recipe(str(skin.theme))
	skin.erase("bridges")
	skin.erase("crossings")
	return skin

static func with_appearance(map_data: Dictionary, skin: Dictionary, replace:=false) -> Dictionary:
	var result:=map_data.duplicate(true)
	var source: Dictionary=result.get("visual",{})
	var clean := appearance_only(skin)
	var visual: Dictionary={} if replace or clean.has("theme") else appearance_only(source)
	visual.merge(clean,true)
	if source.has("bridges"):visual.bridges=source.bridges
	result.visual=visual
	return result

static func apply_to_map(map_data: Dictionary, level_id: String, path: String = ASSIGNMENTS) -> Dictionary:
	var overrides = _levels(path).get(Data.canonical_stage_id(level_id),{})
	if overrides is Dictionary and not overrides.is_empty() and selection_errors(overrides).is_empty():
		return with_appearance(map_data,overrides)
	return map_data.duplicate(true)

static func assignment_file(level_id: String, path: String = ASSIGNMENTS) -> String:
	var id := Data.canonical_stage_id(level_id)
	var formal := StageFiles.path_for(id)
	return formal if path == ASSIGNMENTS and id.begins_with("stage_") and id.trim_prefix("stage_").is_valid_int() and FileAccess.file_exists(formal) else path


static func save_assignment(level_id: String, visual: Dictionary, path: String = ASSIGNMENTS, expected := "") -> Array[String]:
	if level_id.strip_edges().is_empty(): return [GameText.battle_ui("board_art_library.save_assignment")]
	for forbidden in ["width","height","terrain","deployment","placements","rules","map","crossings"]:
		if visual.has(forbidden):return [GameText.battle_ui("board_art_library.save_assignment_2")+forbidden]
	var errors := selection_errors(visual)
	if not errors.is_empty(): return errors
	var destination := assignment_file(level_id, path)
	var current := FileAccess.get_sha256(destination) if FileAccess.file_exists(destination) else "missing"
	if not expected.is_empty() and current != expected:
		return [GameText.battle_ui("board_art_library.save_assignment_conflict")]
	var document := StageFiles.read(destination) if current != "missing" else {"version": 1, "levels": {}}
	var id := Data.canonical_stage_id(level_id)
	var skin := appearance_only(visual)
	skin.theme = selected_recipe(visual)
	if destination != path:
		if document.get("id") != id:
			return [GameText.battle_ui("board_art_library.save_assignment_3")]
		document.art = skin
	else:
		if not document.get("levels") is Dictionary or document.get("version", 1) != 1:
			return [GameText.battle_ui("board_art_library.save_assignment_3")]
		document.levels[id] = skin
	var absolute := ProjectSettings.globalize_path(destination)
	var temp := "%s.%d.%d.tmp" % [absolute, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null: return [GameText.battle_ui("board_art_library.save_assignment_4")+str(FileAccess.get_open_error())]
	if not file.store_string(JSON.stringify(document,"  ",false,true)+"\n"):
		file.close()
		DirAccess.remove_absolute(temp)
		return [GameText.battle_ui("board_art_library.save_assignment_5")]
	file.close()
	var latest := FileAccess.get_sha256(destination) if FileAccess.file_exists(destination) else "missing"
	if latest != current:
		DirAccess.remove_absolute(temp)
		return [GameText.battle_ui("board_art_library.save_assignment_conflict")]
	var error := DirAccess.rename_absolute(temp,absolute)
	if error != OK:
		DirAccess.remove_absolute(temp)
		return [GameText.battle_ui("board_art_library.save_assignment_6")+str(error)]
	_stamp = -1
	return []


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_dressings.clear()
	_catalog.clear()
	_assignments.clear()
	_stamp = -1
