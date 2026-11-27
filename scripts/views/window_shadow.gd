extends Control
## Unified two-stage warm-ink desktop window elevation shadow + whisper-fine 1px outer rim.
## Renders into the parent native Window's transparent shadow gutter without touching inner art.

@export var corner_radius := 4.0
@export var ambient_size := 16.0
@export var ambient_offset := Vector2(0.0, 6.0)
@export var ambient_alpha := 0.28
@export var contact_size := 4.0
@export var contact_offset := Vector2(0.0, 1.5)
@export var contact_alpha := 0.20
@export var rim_alpha := 0.24

var _ambient_box: StyleBoxFlat
var _contact_box: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_rebuild_boxes()


func _rebuild_boxes() -> void:
	_ambient_box = make_ambient_style(corner_radius, ambient_size, ambient_offset, ambient_alpha)
	_contact_box = make_contact_style(corner_radius, contact_size, contact_offset, contact_alpha, rim_alpha)


func _draw() -> void:
	if size.x < 12.0 or size.y < 12.0:
		return
	if _ambient_box == null or _contact_box == null:
		_rebuild_boxes()
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(_ambient_box, rect)
	draw_style_box(_contact_box, rect)


static func make_ambient_style(radius := 4.0, sz := 16.0, offset := Vector2(0.0, 6.0), alpha := 0.28) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = true
	# Keep a 1px inset opaque warm-ink backing behind opaque panels so StyleBoxFlat's GPU shadow
	# renders cleanly at full smoothness on every backend, without ever peeking past rounded corners.
	sb.bg_color = Color(0.10, 0.08, 0.06, 0.01)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(roundi(radius))
	sb.corner_detail = 4
	sb.anti_aliasing = true
	sb.shadow_color = Color(0.05, 0.035, 0.02, alpha)
	sb.shadow_size = roundi(sz)
	sb.shadow_offset = offset
	return sb


static func make_contact_style(radius := 4.0, sz := 4.0, offset := Vector2(0.0, 1.5), alpha := 0.20, outer_rim_alpha := 0.24) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(1 if outer_rim_alpha > 0.0 else 0)
	sb.border_color = Color(0.09, 0.06, 0.035, outer_rim_alpha)
	sb.set_expand_margin_all(1.0 if outer_rim_alpha > 0.0 else 0.0)
	sb.set_corner_radius_all(roundi(radius) + (1 if outer_rim_alpha > 0.0 else 0))
	sb.corner_detail = 4
	sb.anti_aliasing = true
	sb.shadow_color = Color(0.06, 0.04, 0.02, alpha)
	sb.shadow_size = roundi(sz)
	sb.shadow_offset = offset
	return sb


static var _elevation_cache: Dictionary = {}


static func clear_cache() -> void:
	_elevation_cache.clear()


static func draw_elevation(canvas: CanvasItem, rect: Rect2, radius := 4.0, amb_size := 14.0, amb_offset := Vector2(0.0, 5.0), amb_alpha := 0.28, cont_size := 4.0, cont_alpha := 0.20, outer_rim_alpha := 0.24) -> void:
	if rect.size.x < 12.0 or rect.size.y < 12.0:
		return
	var key := "%d|%d|%.1f,%.1f|%.3f|%d|%.3f|%.3f" % [roundi(radius), roundi(amb_size), amb_offset.x, amb_offset.y, amb_alpha, roundi(cont_size), cont_alpha, outer_rim_alpha]
	var pair: Array = _elevation_cache.get(key, [])
	if pair.is_empty():
		pair = [
			make_ambient_style(radius, amb_size, amb_offset, amb_alpha),
			make_contact_style(radius, cont_size, Vector2(0.0, 1.5), cont_alpha, outer_rim_alpha),
		]
		_elevation_cache[key] = pair
	canvas.draw_style_box(pair[0], rect)
	canvas.draw_style_box(pair[1], rect)
