extends RefCounted
## Optional, simulation-independent metadata inside map.visual.
const MATERIALS := ["stone", "slate", "cedar", "karesansui", "sandstone", "broken", "reclaimed", "earth", "moss"]
const DECORATIONS := ["none", "reeds", "mossy_rocks", "root_stump", "shrub", "maple_leaves", "abandoned_spear", "stone_lantern", "war_banner"]
const Library = preload("res://scripts/battle_art/board_art_library.gd")
static var THEMES: Array:
	get: return Library.theme_ids()
const PERIMETER_PROPS := ["pine","maple","sakura","bamboo","snow_pine","stone_basin","wall","gate","boulder","shrub","banner_fence","steps","shrine_precinct","jinmaku_camp","yagura_gate","none","marsh_pavilion","reed_willow","cave_watchhouse","fungal_stone","quartz_gate","quartz_cluster","frost_guardhouse","frost_cypress","snow_pass_gate","snow_cairn","basalt_shrine","basalt_columns","ash_bastion","dead_cypress","river_pavilion","moss_arch"]
const LIGHT_PROFILES := ["morning","day","dusk","night"]
const GROUND_COVERS := ["none","petals","leaves","frost","sand_ribs","tide_wrack","salt_bloom","cinder_scree","stubble","paper_fibres","reed_litter","tea_litter"]
const RIM_TREES := ["sakura","bamboo","maple","snow_pine"]
const BACKGROUNDS := ["washi_fuji","spring_mist","summer_peaks","autumn_mountains","winter_mountains","reed_mist","karst_ink","quartz_haze","frost_forest_ink","snow_pass_ink","basalt_ink","ashen_ink","river_sanctuary_ink","dune_sea","sea_stacks","caldera_rim","rolling_downs","salt_mesas","shingle_spit","glass_escarpment","cut_fields","lotus_oxlakes","chalk_benches","mulberry_vale","tea_hills","icefall_basin","firing_hills"]
const DRESSINGS := ["shrine","woodland","zen","fortress","minimal","marsh","karst","crystal","frost","snow_pass","basalt","ashen","river_ruins"]
const FLOOR_STYLES := ["temple","slate","moss","cedar","wet_wood","karst","basalt","ruins","sandstone","turf"]
const WEATHER := ["night_fireflies","none","petals","leaves","snow","fireflies","rain","spores","ash","wind_sand","sea_spray","chaff","paper_slips","cinders","catkins"]
const EDGE_STYLES := ["floating","garden"]

static func effects_defaults() -> Dictionary:
	return {"enabled":true,"motion":true,"profile":"morning","strength":0.85,"wind":0.55,"fog":0.22}

static func defaults() -> Dictionary:
	return {"version": 1, "theme": "art_shrine", "ground_cover":"leaves", "rim_tree":"maple", "background":"washi_fuji", "dressing":"shrine", "floor_style":"temple", "weather":"leaves", "decor_density":0.7, "seed": 20261101, "perimeter": true, "edge_style":"floating", "cells": {}, "bridges": [], "rim_overrides": {}, "effects":effects_defaults()}

static func rim_valid(map_data: Dictionary,name: String) -> bool:
	var parts:=name.split(":")
	if parts.size()!=2 or not parts[0] in ["north","south","west","east"] or not parts[1].is_valid_int():return false
	var index:=int(parts[1])
	var count:=int(map_data.get("width",0)) if parts[0] in ["north","south"] else int(map_data.get("height",0))
	return index>=0 and index<count and parts[1]==str(index)

static func settings(map_data: Dictionary) -> Dictionary:
	var result := defaults()
	var raw = map_data.get("visual", {})
	if raw is Dictionary:
		raw = Library.migrate_surface(raw)
		var preset := Library.preset(Library.selected_recipe(raw))
		result.merge(preset,true)
		for key in result:
			if key=="theme" or not raw.has(key): continue
			if key == "effects" and raw.effects is Dictionary:
				result.effects.merge(raw.effects,true)
			else:
				result[key] = raw[key]
	if result.effects is Dictionary:
		var fx:=effects_defaults()
		fx.merge(result.effects,true);result.effects=fx
	return result.duplicate(true)

static func key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]

static func station_hint(map_data: Dictionary, cell: Vector2i) -> String:
	if terrain(map_data,cell)=="F":
		return GameText.battle_ui("board_art_config.station_hint")
	return ""

static func is_marsh_island(art: Dictionary) -> bool:
	return art.theme=="art_reed_marsh" and art.dressing=="marsh" and art.perimeter and art.edge_style=="floating"

# A custom editor dressing keeps its explicit scenery. Stock biome presets use fieldwork.
static func field_theme(art: Dictionary) -> String:
	if art.theme=="art_reed_marsh" or art.dressing!=Library.recipe(art.theme).get("dressing",""):
		return ""
	return str(art.theme).trim_prefix("art_")

static func normalized(map_data: Dictionary) -> Dictionary:
	var art:=settings(map_data)
	art.version=int(art.version);art.seed=int(art.seed)
	for name in ["strength","wind","fog"]:art.effects[name]=float(art.effects[name])
	for item in art.cells.values():
		if item.has("variant"):item.variant=int(item.variant)
	for bridge in art.bridges:
		bridge.cell=[int(bridge.cell[0]),int(bridge.cell[1])]
		bridge.span=int(bridge.get("span",1))
	return art

# Store only deviations so revising a shared recipe also updates its consumers.
static func assignment(map_data: Dictionary) -> Dictionary:
	var art := normalized(map_data)
	var selection := {"theme":art.theme}
	var baseline := normalized({"visual":selection})
	for key in Library.appearance_only(art):
		if key == "effects":
			var changes := {}
			for effect in art.effects:
				if art.effects[effect] != baseline.effects[effect]:
					changes[effect] = art.effects[effect]
			if not changes.is_empty(): selection.effects = changes
		elif key != "theme" and art[key] != baseline[key]:
			selection[key] = art[key]
	return selection

static func parse_cell(value: String) -> Vector2i:
	var parts := value.split(",")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return Vector2i(-1,-1)
	return Vector2i(int(parts[0]), int(parts[1]))

static func bridge_cells(bridge: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var raw = bridge.get("cell", [])
	if not raw is Array or raw.size() != 2: return result
	if not (raw[0] is int or raw[0] is float) or not (raw[1] is int or raw[1] is float): return result
	var first := Vector2i(int(raw[0]), int(raw[1]))
	var step := Vector2i.RIGHT if bridge.get("direction", "horizontal") == "horizontal" else Vector2i.DOWN
	var span = bridge.get("span", 1)
	if not span is int and not span is float: return result
	for i in range(clampi(int(span), 1, 4)): result.append(first+step*i)
	return result

static func terrain(map_data: Dictionary, cell: Vector2i) -> String:
	if cell.x<0 or cell.y<0 or cell.x>=int(map_data.get("width",0)) or cell.y>=int(map_data.get("height",0)): return ""
	var rows = map_data.get("terrain", [])
	if rows is Array and cell.y<rows.size() and rows[cell.y] is String and cell.x<rows[cell.y].length(): return rows[cell.y][cell.x]
	return "."

static func validate(map_data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not map_data.has("visual"): return errors
	var raw = map_data.visual
	if not raw is Dictionary: return [GameText.battle_ui("board_art_config.validate")]
	raw = Library.migrate_surface(raw)
	var schema := defaults()
	for name in raw:
		if name != "biome" and not schema.has(name): errors.append(GameText.battle_ui("board_art_config.validate_2") % name)
	if raw.get("version",1) != 1: errors.append(GameText.battle_ui("board_art_config.validate_3"))
	errors.append_array(Library.selection_errors(raw))
	for spec in [["ground_cover",GROUND_COVERS],["rim_tree",RIM_TREES],["background",BACKGROUNDS],["dressing",DRESSINGS],["floor_style",FLOOR_STYLES],["weather",WEATHER]]:
		if raw.has(spec[0]) and not raw[spec[0]] in spec[1]: errors.append(GameText.battle_ui("board_art_config.validate_4")+str(spec[0]))
	var density = raw.get("decor_density",0.7)
	if not (density is int or density is float) or not is_finite(float(density)) or float(density)<0 or float(density)>1: errors.append(GameText.battle_ui("board_art_config.validate_5"))
	var seed = raw.get("seed",20261101)
	if not (seed is int or seed is float) or not is_finite(float(seed)) or float(seed)!=floor(float(seed)) or abs(float(seed))>2147483647: errors.append(GameText.battle_ui("board_art_config.validate_6"))
	if not raw.get("perimeter",true) is bool: errors.append(GameText.battle_ui("board_art_config.validate_7"))
	if not raw.get("edge_style","floating") in EDGE_STYLES:errors.append(GameText.battle_ui("board_art_config.validate_8"))
	var effects=raw.get("effects",{})
	if not effects is Dictionary:errors.append(GameText.battle_ui("board_art_config.validate_9"))
	else:
		for name in effects:
			if not effects_defaults().has(name):errors.append(GameText.battle_ui("board_art_config.validate_10")%name)
		for name in ["enabled","motion"]:
			if effects.has(name) and not effects[name] is bool:errors.append(GameText.battle_ui("board_art_config.validate_11"))
		if not effects.get("profile","dusk") in LIGHT_PROFILES:errors.append(GameText.battle_ui("board_art_config.validate_12"))
		for name in ["strength","wind","fog"]:
			if not effects.has(name):continue
			var value=effects[name]
			if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0 or float(value)>1.0:errors.append(GameText.battle_ui("board_art_config.validate_13"))
	var rim=raw.get("rim_overrides",{})
	if not rim is Dictionary:errors.append(GameText.battle_ui("board_art_config.validate_14"))
	else:
		for name in rim:
			if not rim_valid(map_data,str(name)) or not rim[name] in PERIMETER_PROPS:errors.append(GameText.battle_ui("board_art_config.validate_15")%name)
	var cells = raw.get("cells",{})
	if not cells is Dictionary: errors.append(GameText.battle_ui("board_art_config.validate_16"))
	else:
		for name in cells:
			var cell := parse_cell(str(name))
			if str(name)!=key(cell):errors.append(GameText.battle_ui("board_art_config.validate_17"))
			if terrain(map_data,cell).is_empty(): errors.append(GameText.battle_ui("board_art_config.validate_18") % name)
			var item = cells[name]
			if not item is Dictionary:
				errors.append(GameText.battle_ui("board_art_config.validate_19") % name);continue
			for field in item:
				if not field in ["material","variant","decoration","locked"]: errors.append(GameText.battle_ui("board_art_config.validate_20") % field)
			if item.has("material") and not item.material in MATERIALS: errors.append(GameText.battle_ui("board_art_config.validate_21"))
			if item.has("variant"):
				if not item.has("material"):errors.append(GameText.battle_ui("board_art_config.validate_22"))
				var variant=item.variant
				if not (variant is int or variant is float) or not is_finite(float(variant)) or float(variant)!=floor(float(variant)) or float(variant)<0 or float(variant)>=(16 if item.get("material","stone")=="stone" else 4):errors.append(GameText.battle_ui("board_art_config.validate_23"))
			if item.has("decoration") and not item.decoration in DECORATIONS: errors.append(GameText.battle_ui("board_art_config.validate_24"))
			if item.has("locked") and not item.locked is bool: errors.append(GameText.battle_ui("board_art_config.validate_25"))
			if terrain(map_data,cell)=="#" and item.get("decoration","none")!="none": errors.append(GameText.battle_ui("board_art_config.validate_26"))
	var bridges = raw.get("bridges",[])
	if not bridges is Array: errors.append(GameText.battle_ui("board_art_config.validate_27"));return errors
	var occupied := {}
	for item in bridges:
		if not item is Dictionary: errors.append(GameText.battle_ui("board_art_config.validate_28"));continue
		for field in item:
			if not field in ["cell","direction","style","span"]:errors.append(GameText.battle_ui("board_art_config.validate_29")%field)
		if not item.get("direction","") in ["horizontal","vertical"] or not item.get("style","") in ["stone","wood"]: errors.append(GameText.battle_ui("board_art_config.validate_30"))
		var span = item.get("span",1)
		if not (span is int or span is float) or not is_finite(float(span)) or float(span)!=floor(float(span)) or float(span)<1 or float(span)>4: errors.append(GameText.battle_ui("board_art_config.validate_31"))
		var position = item.get("cell",[])
		if not position is Array or position.size()!=2: errors.append(GameText.battle_ui("board_art_config.validate_32"));continue
		var valid_position := true
		for number in position:
			if not (number is int or number is float) or not is_finite(float(number)) or float(number)!=floor(float(number)): valid_position=false
		if not valid_position: errors.append(GameText.battle_ui("board_art_config.validate_32"));continue
		for cell in bridge_cells(item):
			if terrain(map_data,cell)!=".": errors.append(GameText.battle_ui("board_art_config.validate_33") % key(cell))
			if occupied.has(cell): errors.append(GameText.battle_ui("board_art_config.validate_34"))
			occupied[cell]=true
	return errors

static func trim(map_data: Dictionary) -> void:
	if not map_data.has("visual"): return
	var art := settings(map_data)
	for name in art.rim_overrides.keys():
		if not rim_valid(map_data,str(name)):art.rim_overrides.erase(name)
	for name in art.cells.keys():
		if terrain(map_data,parse_cell(name)).is_empty(): art.cells.erase(name)
	var kept := []
	for bridge in art.bridges:
		var inside := true
		for cell in bridge_cells(bridge):
			if terrain(map_data,cell).is_empty(): inside=false
		if inside: kept.append(bridge)
		else:
			for cell in bridge_cells(bridge):
				if not terrain(map_data,cell).is_empty(): set_terrain(map_data,cell,"#")
	art.bridges=kept
	map_data.visual=art

static func set_terrain(map_data: Dictionary, cell: Vector2i, value: String) -> void:
	if terrain(map_data,cell).is_empty(): return
	if not map_data.has("terrain"):
		map_data.terrain=[]
		for y in int(map_data.height): map_data.terrain.append(".".repeat(int(map_data.width)))
	var row: String=map_data.terrain[cell.y]
	map_data.terrain[cell.y]=row.substr(0,cell.x)+value+row.substr(cell.x+1)
	if value=="#" and map_data.has("deployment") and cell.y<map_data.deployment.size():
		var deploy: String=map_data.deployment[cell.y]
		if cell.x<deploy.length():map_data.deployment[cell.y]=deploy.substr(0,cell.x)+"0"+deploy.substr(cell.x+1)
