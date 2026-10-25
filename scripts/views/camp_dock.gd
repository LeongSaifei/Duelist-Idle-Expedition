@tool
extends Control
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## Scene strip composition. Seasonal background and facility textures are replaceable.
const TOP := 32.0
const RAIL := 36.0
const TAB_WIDTH := 176.0
var refs := {}
var nav := {}
var background_texture: Texture2D
var scenery: Control
var foreground_scenery: Control
var message_timer: Timer
var save_failed := false
var resource_width := 220.0
var status_width := 210.0

func _ready() -> void:
	refs = Bindings.collect(self, "dock_ref")
	nav = Bindings.collect(self, "dock_nav")
	scenery = $Scenery
	foreground_scenery = $ForegroundScenery
	message_timer = $MessageTimer
	message_timer.timeout.connect(func(): refs.toast.visible = false; _update_status())
	for button in [refs.home, nav.expedition]:
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.toggled.connect(func(_pressed): queue_redraw())
	resized.connect(arrange)
	arrange()

func arrange() -> void:
	if refs.is_empty() or size.x < 400 or size.y < 128:
		return
	status_width = minf(210, (size.x - TAB_WIDTH * 2) / 2 - 12)
	resource_width = minf(220, (size.x - TAB_WIDTH * 2) / 2 - 12)
	for key in ["roster", "forge", "camp", "pvp"]:
		var facility: Button = nav[key]
		facility.ground_y = scenery.position.y + scenery.ground_level() - facility.position.y
		facility.queue_redraw()
	queue_redraw()

func set_background(texture: Texture2D) -> void:
	background_texture = texture
	if is_instance_valid(scenery):
		scenery.visible = texture == null
	if is_instance_valid(foreground_scenery):
		foreground_scenery.visible = texture == null
	queue_redraw()

func show_message(value: String) -> void:
	refs.toast.text = value
	refs.toast.visible = true
	message_timer.start()
	_update_status()

func set_save_failed(failed: bool) -> void:
	save_failed = failed
	_update_status()

func _update_status() -> void:
	refs.save_status.visible = save_failed
	refs.camp_badge.visible = not save_failed and not refs.toast.visible
	if save_failed:
		refs.toast.visible = false

func window_polygon() -> PackedVector2Array:
	var w := size.x
	return PackedVector2Array([Vector2(0, TOP), Vector2(0, 8), Vector2(status_width, 8), Vector2(status_width, TOP), Vector2(w / 2 - TAB_WIDTH, TOP), Vector2(w / 2 - TAB_WIDTH + 15, 0), Vector2(w / 2 + TAB_WIDTH - 15, 0), Vector2(w / 2 + TAB_WIDTH, TOP), Vector2(w - resource_width, TOP), Vector2(w - resource_width, 8), Vector2(w, 8), Vector2(w, size.y), Vector2(0, size.y)])

func _shape(points: Array, fill: Color, border := Color("8b9075")) -> void:
	var polygon := PackedVector2Array(points)
	draw_colored_polygon(polygon, fill)
	polygon.append(polygon[0])
	draw_polyline(polygon, border, 2.0, false)

func _draw() -> void:
	if refs.is_empty() or size.x < 1:
		return
	var w := size.x
	var h := size.y
	var scene := Rect2(0, TOP, w, h - TOP)
	if background_texture != null:
		# Cover without stretching; keep the ground at the bottom when height changes.
		var extent := background_texture.get_size()
		var factor := maxf(scene.size.x / extent.x, scene.size.y / extent.y)
		var crop := scene.size / factor
		draw_texture_rect_region(background_texture, scene, Rect2(Vector2((extent.x - crop.x) / 2, extent.y - crop.y), crop))
	else:
		draw_rect(scene, Color("d8e9e5"))
	draw_rect(scene, Color("84957b"), false, 2)
	for x in [0.0, w - RAIL]:
		draw_rect(Rect2(x, TOP, RAIL, h - TOP), Color("d9c99e"))
		draw_rect(Rect2(x, TOP, RAIL, h - TOP), Color("8c8c6e"), false, 1.5)
	_shape([Vector2(0, 8), Vector2(status_width - 5, 8), Vector2(status_width, TOP), Vector2(0, TOP)], Color("eee6cc"))
	_shape([Vector2(w - resource_width + 5, 8), Vector2(w, 8), Vector2(w, TOP), Vector2(w - resource_width, TOP)], Color("eee6cc"))
	for i in range(2):
		var button: Button = refs.home if i == 0 else nav.expedition
		var active := button.button_pressed or button.is_hovered() or button.has_focus()
		var x := w / 2 - TAB_WIDTH + TAB_WIDTH * i
		_shape([Vector2(x, TOP), Vector2(x + (15 if i == 0 else 0), 0), Vector2(x + TAB_WIDTH - (15 if i == 1 else 0), 0), Vector2(x + TAB_WIDTH, TOP)], Color("e6d4a9" if active else "c8c5b5"), Color("847460"))
