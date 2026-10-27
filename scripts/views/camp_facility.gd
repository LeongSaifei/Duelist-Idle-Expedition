@tool
extends Button
## A building group is one entrance; decorations never create extra click targets.
const Typography = preload("res://scripts/views/typography.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const DESIGN_SIZE := Vector2(260, 144)
@export var kind := "roster"
## The first two pieces are the buildings; supporting props keep their own size.
@export_range(0.5, 2.0, 0.02) var structure_scale := 1.0:
	set(value):
		structure_scale = value
		queue_redraw()
@export var caption := "居所":
	set(value):
		caption = value
		queue_redraw()
# Supplied by the dock in local coordinates so resizing cannot detach the feet.
var plaque_icon: Texture2D:
	set(value):
		plaque_icon = value
		queue_redraw()
var ground_y := -1.0
# Preserve the existing single-texture handoff; null restores the default group.
@export var artwork: Texture2D:
	set(value):
		artwork = value
		queue_redraw()
# Back-to-front pieces: texture, ground anchor, maximum drawing size.
@export var pieces: Array = []:
	set(value):
		pieces = value
		queue_redraw()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toggle_mode = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(queue_redraw)

func _art_pieces() -> Array:
	if artwork != null:
		return [[artwork, Vector2(130, 140), Vector2(238, 136)]]
	return pieces

func piece_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var scale_factor := minf(size.x / DESIGN_SIZE.x, (size.y - 16) / DESIGN_SIZE.y)
	var origin_x := (size.x - DESIGN_SIZE.x * scale_factor) / 2
	var baseline := ground_y if ground_y >= 0 else size.y - 18
	var visible_pieces := _art_pieces()
	for index in visible_pieces.size():
		var piece: Array = visible_pieces[index]
		var texture: Texture2D = piece[0]
		var room: Vector2 = piece[2] * scale_factor
		if artwork == null and index < 2:
			room *= structure_scale
		var anchor: Vector2 = piece[1]
		var foot := Vector2(origin_x + anchor.x * scale_factor, baseline - 2 + (anchor.y - 140) * scale_factor)
		# Fit the enlarged roofs inside this entrance without moving foundations.
		room.x = minf(room.x, maxf(1.0, 2.0 * minf(foot.x - 2, size.x - foot.x - 2)))
		room.y = minf(room.y, maxf(1.0, foot.y - 2))
		var fit := minf(room.x / texture.get_width(), room.y / texture.get_height())
		var factor := floorf(fit) if fit >= 1.0 else 1.0 / ceilf(1.0 / maxf(fit, 0.001))
		var extent := (texture.get_size() * factor).floor()
		result.append(Rect2((foot - Vector2(extent.x / 2, extent.y)).floor(), extent))
	return result

func _draw() -> void:
	var rectangles := piece_rects()
	var visible_pieces := _art_pieces()
	# Short stepped contact shadows sit underneath the foundations, not the roofs.
	for rect in rectangles:
		var inset := maxf(2, floorf(rect.size.x * 0.08))
		var shadow := Rect2(rect.position.x + inset, rect.end.y - 1, rect.size.x - inset * 2, 3)
		draw_rect(shadow.grow_individual(2, -1, 2, -1), Color("53634430"))
		draw_rect(shadow, Color("53634445"))
	for i in visible_pieces.size():
		draw_texture_rect(visible_pieces[i][0], rectangles[i], false)
	var sign := Rect2(Vector2(roundf((size.x - 82) / 2), size.y - 19), Vector2(82, 18))
	var highlight := is_hovered() or has_focus() or button_pressed
	UI.pixel_box("fff0c9" if highlight else "e9d7ae", "94774d" if highlight else "95856a", 3).draw(get_canvas_item(), sign)
	var font: Font = Typography.CAPTION
	var baseline := sign.position.y + floorf((sign.size.y - font.get_height(12)) / 2) + font.get_ascent(12)
	var symbol: String = {"roster": "member", "forge": "forge", "camp": "camp", "pvp": "pvp"}.get(kind, "home")
	draw_texture_rect(plaque_icon if plaque_icon != null else UI.icon(symbol), Rect2(sign.position + Vector2(5, 1), Vector2(16, 16)), false)
	draw_string(font, Vector2(sign.position.x + 24, baseline), caption, HORIZONTAL_ALIGNMENT_CENTER, 54, 12, Color("34443e"))
