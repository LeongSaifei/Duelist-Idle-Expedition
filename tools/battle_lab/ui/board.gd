extends Control
## Standalone battle board. Draw-only view for the point-circle lab.
##
## Data flows in through set_view(); this node never mutates it and never calls
## the simulation or playback core. Clicks are forwarded as signals so the main
## controller owns all editing rules.

signal cell_clicked(cell: Vector2i, button: int)
signal unit_clicked(id: String)
signal unit_dragged(id: String,cell: Vector2i)

signal perimeter_clicked(side: String,index: int,button: int)

const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const ArtLayout = preload("res://scripts/battle_art/board_art_layout.gd")
const ArtRenderer = preload("res://scripts/battle_art/board_art_renderer.gd")
const ArtConfig = preload("res://scripts/battle_art/board_art_config.gd")
const Effects = preload("res://scripts/battle_art/board_art_effects.gd")
var _effects: Node2D
var art_mode := "play"
var zoom := 1.0
var pan := Vector2.ZERO
var _art = ArtRenderer.new()
var _clock := 0.0
var _hover := Vector2i(-1,-1)
var _deploy_opacity:=0.0
var _drag_candidate:=""
var _dragging_unit:=false
var _drag_start:=Vector2.ZERO

func _ready() -> void:
	clip_contents=true
	_effects=Effects.new();add_child(_effects);_effects.setup(self,_art)

func set_motion_enabled(value: bool) -> void:
	if is_instance_valid(_effects):_effects.motion_override=value

func _process(delta: float) -> void:
	var before := int(_clock*4.0)
	_clock+=delta
	var opacity:=move_toward(_deploy_opacity,1.0 if _preparing else 0.0,delta*5.0)
	if opacity!=_deploy_opacity:_deploy_opacity=opacity;queue_redraw()
	if before!=int(_clock*4.0) and not _map_data.is_empty():queue_redraw()

func reset_camera() -> void:
	zoom=1.0;pan=Vector2.ZERO;queue_redraw()
	for child in get_children():
		if child is CanvasItem:child.queue_redraw()

## Frame the complete island face and visible scenery using the same cell coordinates
## as drawing and picking. This is a preview camera, independent of combat framing.
func fit_art_camera() -> void:
	reset_camera()
	if size.x<=0 or size.y<=0 or not _layout():return
	var bounds:=Rect2(Vector2.ZERO,Vector2(_map_data.width,_map_data.height))
	var style:=ArtConfig.settings(_map_data)
	if style.perimeter:
		var island: Dictionary=_art.plan(_map_data).island
		for face in island.faces:
			for point in face.points:bounds=bounds.expand(point)
		if island.faces.is_empty():bounds=bounds.grow(1.0)
		for item in _art.perimeter_items(_map_data):bounds=bounds.merge(item.rect)
	var target_cell:=minf(size.x/bounds.size.x,size.y/bounds.size.y)*.90
	zoom=clampf(target_cell/_cell,.5,6.0)
	_layout()
	pan=size*.5-(_origin+bounds.get_center()*_cell)
	queue_redraw()

func grid_geometry() -> Rect2:
	_layout()
	return Rect2(_origin,_map_px)

func cell_at_local(at: Vector2) -> Vector2i:
	if not Rect2(Vector2.ZERO,size).has_point(at):return Vector2i(-1,-1)
	return ArtLayout.cell_at(grid_geometry(),Vector2i(int(_map_data.get("width",0)),int(_map_data.get("height",0))),at)

func _get_tooltip(at: Vector2) -> String:
	if _map_data.is_empty():return tooltip_text
	var hint:=ArtConfig.station_hint(_map_data,cell_at_local(at))
	return tooltip_text if hint.is_empty() else hint

func _hover_allowed() -> bool:
	if ArtConfig.terrain(_map_data,_hover)=="#":return false
	for unit in _visible_units():
		if str(unit.get("id",""))!=_selected_id:continue
		if not Config.is_deployment_allowed(_map_data,_hover,str(unit.get("team","red"))):return false
		if ArtConfig.terrain(_map_data,_hover)=="F" and not unit.get("class_id","") in ["mage","archer"]:return false
		for other in _visible_units():
			if str(other.get("id",""))!=_selected_id and Vector2i(_position_of(other).floor())==_hover:return false
	return true

const MARGIN := 18.0
const COL_BG := Color("E8DFC8")
const COL_GROUND := Color("1c2a34")
const COL_GRID := Color("394853")
const COL_WALL := Color("566575")
const COL_FIXED := Color("3a4a58")
const COL_GRID_EDGE := Color("5d7488")
const COL_RED := Color("ec6069")
const COL_BLUE := Color("60a5ef")
const COL_NEUTRAL := Color("8fa0ad")
const COL_SELECTED := Color("ffd75e")
const COL_RANGE := Color("ffd75e")
const COL_PROJECTILE := Color("ffcb66")
const COL_TEXT_SHADOW := Color(0.02, 0.03, 0.04, 0.85)
const CLASS_LABELS := {
	"tank": "坦克",
	"warrior": "战士",
	"mage": "法师",
	"archer": "射手",
}
const DEFAULT_BODY := Vector2(0.6, 0.6)

## Optional attack-range overlay for the selected unit. Public and redraw-safe.
var show_ranges: bool = false:
	set(value):
		show_ranges = value
		queue_redraw()

var _map_data: Dictionary = {}
var _snapshot: Dictionary = {}
var _placements: Array = []
var _preparing: bool = false
var _selected_id: String = ""
var _cell: float = 0.0
var _origin: Vector2 = Vector2.ZERO
var _map_px: Vector2 = Vector2.ZERO
var _class_cache: Dictionary = {}


## Replace the current view. All arguments are read-only for this node.
func set_view(
	map_data: Dictionary,
	snapshot: Dictionary,
	placements: Array,
	preparing: bool,
	selected_id: String
) -> void:
	if _map_data.is_empty():_deploy_opacity=1.0 if preparing else 0.0
	_map_data = map_data
	_snapshot = snapshot
	_placements = placements
	_preparing = preparing
	if not preparing:_drag_candidate="";_dragging_unit=false
	_selected_id = selected_id
	queue_redraw()


func set_classes(definitions: Dictionary) -> void:
	_class_cache = definitions
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _layout() -> bool:
	var width := int(_map_data.get("width", 0))
	var height := int(_map_data.get("height", 0))
	if width <= 0 or height <= 0:
		return false
	var settings:=ArtConfig.settings(_map_data)
	var rect := ArtLayout.fitted(size,Vector2i(width,height),bool(settings.perimeter),zoom,pan,settings.edge_style=="floating")
	var cell_size := rect.size.x/width
	if not is_finite(cell_size) or cell_size <= 0.0:
		return false
	_cell = cell_size
	_map_px = Vector2(float(width), float(height)) * cell_size
	_origin = rect.position
	return true


func _cell_rect(x: int, y: int) -> Rect2:
	return Rect2(_origin + Vector2(float(x), float(y)) * _cell, Vector2.ONE * _cell)


func _class_defs() -> Dictionary:
	if _class_cache.is_empty():
		_class_cache = Config.classes()
	return _class_cache


# ---------------------------------------------------------------------------
# Draw
# ---------------------------------------------------------------------------

func _draw() -> void:
	if not _layout():
		draw_rect(Rect2(Vector2.ZERO, size), COL_BG, true)
		if is_instance_valid(_effects):_effects.visible=false
		return
	var _width := int(_map_data.get("width", 0))
	var _height := int(_map_data.get("height", 0))
	var use_effects: bool=is_instance_valid(_effects) and _effects.sync(_map_data,Rect2(_origin,_map_px),art_mode)
	if use_effects:_art.draw_marks(self,_map_data,Rect2(_origin,_map_px),_preparing,art_mode,_deploy_opacity)
	else:
		draw_rect(Rect2(Vector2.ZERO,size),COL_BG,true)
		_art.draw(self,_map_data,Rect2(_origin,_map_px),_preparing,art_mode,_effects.clock if is_instance_valid(_effects) else _clock,_deploy_opacity)
	if _hover.x>=0 and _preparing and _dragging_unit:
		var allowed := _hover_allowed()
		ArtRenderer.placement_marks(self,_cell_rect(_hover.x,_hover.y).grow(-2),allowed)

	var units := _visible_units()
	var selected: Dictionary = {}
	for unit in units:
		if _selected_id != "" and String(unit.get("id", "")) == _selected_id:
			selected = unit
			break
	if not selected.is_empty():
		_draw_selected_range(selected)
	for unit in units:
		_draw_unit(unit, not selected.is_empty() and String(unit.get("id", "")) == _selected_id)
	_draw_projectiles()


func _draw_cell(x: int, y: int, deploy_alpha: float) -> void:
	var cell := Vector2i(x, y)
	var rect := _cell_rect(x, y)
	var terrain := Config.terrain_kind_at(_map_data, cell)
	var base := COL_GROUND
	var is_fixed := false
	if terrain == "#":
		base = COL_WALL
	elif terrain == "F":
		base = COL_FIXED
		is_fixed = true
	draw_rect(rect, base, true)
	var code := Config.deployment_code_at(_map_data, cell)
	if code == "1":
		draw_rect(rect, Color(COL_RED, deploy_alpha), true)
	elif code == "2":
		draw_rect(rect, Color(COL_BLUE, deploy_alpha), true)
	elif code == "0":
		draw_rect(rect, Color(COL_NEUTRAL, deploy_alpha * 0.45), true)
	if is_fixed:
		var inset := rect.size * 0.28
		var a := rect.position + inset
		var b := rect.position + rect.size - inset
		draw_line(a, b, Color(0.62, 0.72, 0.82, 0.45), 1.0, true)
		draw_line(Vector2(b.x, a.y), Vector2(a.x, b.y), Color(0.62, 0.72, 0.82, 0.45), 1.0, true)
	draw_rect(rect, COL_GRID, false, 1.0)


func _visible_units() -> Array:
	var result: Array = []
	if _preparing:
		var preview_units: Array = _snapshot.get("units", [])
		if not preview_units.is_empty():
			return preview_units
		for raw in _placements:
			if typeof(raw) == TYPE_DICTIONARY:
				result.append(raw)
		return result
	var raw_units = _snapshot.get("units", [])
	if typeof(raw_units) != TYPE_ARRAY:
		return result
	for raw in raw_units:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		if _number(raw.get("hp", 1.0), 1.0) <= 0.0:
			continue
		result.append(raw)
	return result


func _draw_unit(unit: Dictionary, selected: bool) -> void:
	var at := _origin + _position_of(unit) * _cell
	var team := String(unit.get("team", ""))
	var tint := COL_NEUTRAL
	if team == "red":
		tint = COL_RED
	elif team == "blue":
		tint = COL_BLUE
	var body := _body_of(unit)
	var shape := _hurt_shape(unit)
	var hurt_radius := _hurt_radius(unit, body)
	var ring_radius := _cell * 0.46
	if shape == "rect":
		var dims := Vector2(maxf(body.x, 0.05), maxf(body.y, 0.05)) * _cell
		var hurt_rect := Rect2(at - dims * 0.5, dims)
		draw_rect(hurt_rect, Color(tint, 0.26), true)
		draw_rect(hurt_rect, tint, false, 2.0)
		ring_radius = maxf(dims.x, dims.y) * 0.55 + 3.0
	else:
		var radius := maxf(hurt_radius, 0.02) * _cell
		draw_circle(at, radius, Color(tint, 0.26))
		draw_arc(at, radius, 0.0, TAU, 48, tint, 2.0, true)
		ring_radius = maxf(radius + 4.0, ring_radius)
	if selected:
		draw_arc(at, ring_radius, 0.0, TAU, 56, COL_SELECTED, 2.5, true)
	_draw_class_label(unit, at, tint)
	_draw_hp(unit, at, body, shape, hurt_radius, tint, selected)
	draw_circle(at, 2.5, Color(1.0, 1.0, 1.0, 0.95))


func _draw_class_label(unit: Dictionary, at: Vector2, tint: Color) -> void:
	var label := _label_for(String(unit.get("class_id", "")))
	if label.is_empty():
		return
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var font_size := int(clampf(_cell * 0.32, 9.0, 16.0))
	var text_width := _cell * 0.9
	var baseline := at + Vector2(-text_width * 0.5, float(font_size) * 0.36)
	draw_string(font, baseline + Vector2(1.0, 1.0), label, HORIZONTAL_ALIGNMENT_CENTER, text_width, font_size, COL_TEXT_SHADOW)
	draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, text_width, font_size, tint)


func _draw_hp(
	unit: Dictionary,
	at: Vector2,
	body: Vector2,
	shape: String,
	hurt_radius: float,
	tint: Color,
	selected: bool
) -> void:
	var max_hp := _max_hp_of(unit)
	var hp := _hp_of(unit, max_hp)
	var top := at.y - _cell * 0.35
	if shape == "rect":
		top = at.y - maxf(body.y, 0.05) * 0.5 * _cell
	else:
		top = at.y - maxf(hurt_radius, 0.02) * _cell
	var bar_width := maxf(_cell * 0.86, 18.0)
	var bar_height := clampf(_cell * 0.11, 3.0, 5.0)
	var bar := Rect2(Vector2(at.x - bar_width * 0.5, top - 8.0), Vector2(bar_width, bar_height))
	draw_rect(bar, Color("202a34"), true)
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	if ratio > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), tint, true)
	draw_rect(bar, Color("0b1117"), false, 1.0)
	if not selected:
		return
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var font_size := int(clampf(_cell * 0.25, 9.0, 13.0))
	var text := "HP %d/%d" % [int(round(hp)), int(round(max_hp))]
	var text_width := bar_width * 2.2
	draw_string(
		font,
		Vector2(at.x - text_width * 0.5, bar.position.y - 4.0),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		text_width,
		font_size,
		Color(1.0, 0.92, 0.7)
	)


func _draw_selected_range(unit: Dictionary) -> void:
	if not show_ranges:
		return
	var attack_range := _range_of(unit)
	if attack_range <= 0.0:
		return
	var at := _origin + _position_of(unit) * _cell
	var radius := attack_range * _cell
	draw_circle(at, radius, Color(COL_RANGE, 0.05))
	draw_arc(at, radius, 0.0, TAU, 72, Color(COL_RANGE, 0.55), 1.5, true)


func _draw_projectiles() -> void:
	var raw_projectiles = _snapshot.get("projectiles", [])
	if typeof(raw_projectiles) != TYPE_ARRAY:
		return
	var radius := clampf(_cell * 0.07, 2.0, 4.0)
	for raw in raw_projectiles:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var at := _origin + _position_of(raw) * _cell
		draw_circle(at, radius, COL_PROJECTILE)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover=cell_at_local(event.position)
		if _preparing and not _drag_candidate.is_empty() and event.button_mask&MOUSE_BUTTON_MASK_LEFT and event.position.distance_to(_drag_start)>5.0:_dragging_unit=true
		if event.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
			pan+=event.relative
			for child in get_children():
				if child is CanvasItem:child.queue_redraw()
		queue_redraw()
		return
	var mouse := event as InputEventMouseButton
	if mouse == null:return
	if mouse.button_index==MOUSE_BUTTON_LEFT and not mouse.pressed:
		var drop:=cell_at_local(mouse.position)
		if _dragging_unit and _preparing and drop.x>=0:
			_hover=drop
			if _hover_allowed():unit_dragged.emit(_drag_candidate,drop)
		_drag_candidate="";_dragging_unit=false;queue_redraw();return
	if not mouse.pressed:return
	if mouse.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if not _layout():return
		var before := (mouse.position-_origin)/_cell
		zoom=clampf(zoom*(1.15 if mouse.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.15),.5,6.0)
		_layout()
		pan+=mouse.position-(_origin+before*_cell)
		queue_redraw()
		for child in get_children():
			if child is CanvasItem:child.queue_redraw()
		accept_event()
		return
	if mouse.button_index != MOUSE_BUTTON_LEFT and mouse.button_index != MOUSE_BUTTON_RIGHT:
		return
	if not _layout():
		return
	var world := (mouse.position - _origin) / _cell
	var hit_id := _nearest_unit_id(world)
	if not hit_id.is_empty():
		if _preparing and mouse.button_index==MOUSE_BUTTON_LEFT:_drag_candidate=hit_id;_drag_start=mouse.position
		unit_clicked.emit(hit_id)
	var cell := Vector2i(int(floor(world.x)), int(floor(world.y)))
	var width := int(_map_data.get("width", 0))
	var height := int(_map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		if _preparing:
			var side: String="north" if world.y<0 else "south" if world.y>=height else "west" if world.x<0 else "east"
			var index: int=clampi(cell.x,0,width-1) if side in ["north","south"] else clampi(cell.y,0,height-1)
			perimeter_clicked.emit(side,index,mouse.button_index)
		return
	cell_clicked.emit(cell, mouse.button_index)


func _nearest_unit_id(world: Vector2) -> String:
	var best_id := ""
	var best_distance := INF
	for unit in _visible_units():
		var unit_id := String(unit.get("id", ""))
		if unit_id.is_empty():
			continue
		var distance := world.distance_to(_position_of(unit))
		var body := _body_of(unit)
		var reach := maxf(0.55, maxf(body.x, body.y) * 0.5 + 0.15)
		if _hurt_shape(unit) == "circle":
			reach = maxf(0.55, _hurt_radius(unit, body) + 0.15)
		if distance <= reach and distance < best_distance:
			best_distance = distance
			best_id = unit_id
	return best_id


# ---------------------------------------------------------------------------
# Data helpers (read-only)
# ---------------------------------------------------------------------------

func _position_of(unit: Dictionary) -> Vector2:
	return _as_vec2(unit.get("position", null), Vector2.ZERO)


func _body_of(unit: Dictionary) -> Vector2:
	var body := _as_vec2(unit.get("body_size", null), DEFAULT_BODY)
	if body.x <= 0.0 or body.y <= 0.0:
		return DEFAULT_BODY
	return body


func _as_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if typeof(raw) == TYPE_VECTOR2:
		var value: Vector2 = raw
		if is_finite(value.x) and is_finite(value.y):
			return value
		return fallback
	if typeof(raw) == TYPE_ARRAY:
		var parts: Array = raw
		if parts.size() >= 2 and _is_number(parts[0]) and _is_number(parts[1]):
			var array_value := Vector2(float(parts[0]), float(parts[1]))
			if is_finite(array_value.x) and is_finite(array_value.y):
				return array_value
	return fallback


func _is_number(raw: Variant) -> bool:
	return typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT


func _number(raw: Variant, fallback: float) -> float:
	if not _is_number(raw):
		return fallback
	var value := float(raw)
	if not is_finite(value):
		return fallback
	return value


func _hurt_shape(unit: Dictionary) -> String:
	return "rect" if String(unit.get("hurt_shape", "circle")) == "rect" else "circle"


func _hurt_radius(unit: Dictionary, body: Vector2) -> float:
	var raw = unit.get("hurt_radius", null)
	if _is_number(raw) and float(raw) > 0.0:
		return float(raw)
	return minf(body.x, body.y) * 0.5


func _class_hp(class_id: String) -> float:
	var definitions := _class_defs()
	if definitions.has(class_id):
		var definition = definitions[class_id]
		if typeof(definition) == TYPE_DICTIONARY:
			return maxf(1.0, _number(definition.get("hp", null), 1.0))
	return 1.0


func _max_hp_of(unit: Dictionary) -> float:
	var raw = unit.get("max_hp", null)
	if _is_number(raw) and float(raw) > 0.0:
		return float(raw)
	var hp = unit.get("hp", null)
	if _is_number(hp) and float(hp) > 0.0:
		return float(hp)
	return _class_hp(String(unit.get("class_id", "")))


func _hp_of(unit: Dictionary, max_hp: float) -> float:
	var raw = unit.get("hp", null)
	if _is_number(raw) and is_finite(float(raw)):
		return clampf(float(raw), 0.0, max_hp)
	# Preparing placements carry no live HP; show the canonical class HP.
	return max_hp


func _range_of(unit: Dictionary) -> float:
	var raw = unit.get("attack_range", null)
	if not _is_number(raw) or float(raw) <= 0.0:
		raw = unit.get("range", null)
	if _is_number(raw) and float(raw) > 0.0:
		return float(raw)
	var definitions := _class_defs()
	var class_id := String(unit.get("class_id", ""))
	if definitions.has(class_id):
		var definition = definitions[class_id]
		if typeof(definition) == TYPE_DICTIONARY:
			return maxf(0.0, _number(definition.get("range", null), 0.0))
	return 0.0


func _label_for(class_id: String) -> String:
	var label := String(CLASS_LABELS.get(class_id, ""))
	if label.is_empty():
		return class_id.substr(0, 1).to_upper()
	var font := ThemeDB.fallback_font
	if font != null and not font.has_char(label.unicode_at(0)):
		return class_id.substr(0, 1).to_upper()
	return label
