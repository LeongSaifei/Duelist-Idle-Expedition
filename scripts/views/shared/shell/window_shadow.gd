extends Control
## Two layers of soft warm-ink shadow for desktop windows.
## Renders into the parent native Window's transparent shadow gutter without touching inner art.

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")

@export var corner_radius := 4.0
@export var ambient_size := 16.0
@export var ambient_offset := Vector2(0.0, 6.0)
@export var ambient_alpha := 0.28
@export var contact_size := 4.0
@export var contact_offset := Vector2(0.0, 1.5)
@export var contact_alpha := 0.20

var _ambient_box: StyleBoxFlat
var _contact_box: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_rebuild_boxes()


func _rebuild_boxes() -> void:
	_ambient_box = _make_shadow_style(corner_radius, ambient_size, ambient_offset, ambient_alpha)
	_contact_box = _make_shadow_style(corner_radius, contact_size, contact_offset, contact_alpha)


func _draw() -> void:
	if size.x < 12.0 or size.y < 12.0:
		return
	if _ambient_box == null or _contact_box == null:
		_rebuild_boxes()
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(_ambient_box, rect)
	draw_style_box(_contact_box, rect)


static func _make_shadow_style(radius: float, sz: float, offset: Vector2, alpha: float) -> StyleBoxFlat:
	var r := roundi(radius)
	# A nearly transparent backing lets StyleBoxFlat render its soft shadow.
	return UI.flat_box({
		"draw_center": true,
		"bg_color": Color(0.10, 0.08, 0.06, 0.01),
		"corner_radius_top_left": r,
		"corner_radius_top_right": r,
		"corner_radius_bottom_left": r,
		"corner_radius_bottom_right": r,
		"corner_detail": 4,
		"anti_aliasing": true,
		"shadow_color": Color(0.05, 0.035, 0.02, alpha),
		"shadow_size": roundi(sz),
		"shadow_offset": offset,
	})


static var _elevation_cache: Dictionary = {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_elevation_cache.clear()


static func draw_elevation(canvas: CanvasItem, rect: Rect2, radius := 4.0, amb_size := 14.0, amb_offset := Vector2(0.0, 5.0), amb_alpha := 0.28, cont_size := 4.0, cont_alpha := 0.20) -> void:
	if rect.size.x < 12.0 or rect.size.y < 12.0:
		return
	var key := "%d|%d|%.1f,%.1f|%.3f|%d|%.3f" % [roundi(radius), roundi(amb_size), amb_offset.x, amb_offset.y, amb_alpha, roundi(cont_size), cont_alpha]
	var pair: Array = _elevation_cache.get(key, [])
	if pair.is_empty():
		pair = [
			_make_shadow_style(radius, amb_size, amb_offset, amb_alpha),
			_make_shadow_style(radius, cont_size, Vector2(0.0, 1.5), cont_alpha),
		]
		_elevation_cache[key] = pair
	canvas.draw_style_box(pair[0], rect)
	canvas.draw_style_box(pair[1], rect)
