extends Control
## Map projection only: normalized locations and availability come from the PvE module.
const UI = preload("res://scripts/views/ui_theme.gd")
signal location_requested(id: String)
var background: Texture2D
var locations: Array = []
var selected_id := ""
var available := false
var markers: Array[Button] = []
var empty := Label.new()
var map_rect := Rect2()

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_PASS
	empty.text = "暂无可选关卡"
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.add_theme_color_override("font_color", UI.MUTED)
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(empty)
	resized.connect(_arrange)
	_rebuild()

func set_map(texture: Texture2D, entries: Array, selection: String) -> void:
	background = texture
	locations = entries.duplicate(true)
	selected_id = selection
	if is_node_ready():
		_rebuild()

func set_available(value: bool) -> void:
	available = value
	if is_node_ready():
		_rebuild()

func _rebuild() -> void:
	for marker in markers:
		remove_child(marker)
		marker.queue_free()
	markers.clear()
	for entry in locations:
		if not entry is Dictionary or str(entry.get("id", "")).is_empty() or not entry.get("position") is Vector2:
			continue
		var marker := Button.new()
		marker.text = str(entry.get("label", entry.id))
		marker.tooltip_text = str(entry.get("reason", marker.text))
		marker.toggle_mode = true
		marker.set_pressed_no_signal(str(entry.id) == selected_id)
		marker.disabled = not available or not bool(entry.get("available", false))
		marker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		marker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		marker.set_meta("map_position", entry.position)
		marker.set_meta("location_id", str(entry.id))
		marker.pressed.connect(_select.bind(str(entry.id)))
		add_child(marker)
		markers.append(marker)
	empty.visible = markers.is_empty() and background == null
	_arrange()

func _select(id: String) -> void:
	# Selection is confirmed by the provider; clicking a marker never starts combat.
	for marker in markers:
		marker.set_pressed_no_signal(marker.get_meta("location_id") == selected_id)
	location_requested.emit(id)

func _arrange() -> void:
	map_rect = Rect2(Vector2(12, 12), (size - Vector2(24, 24)).max(Vector2.ONE))
	if background != null:
		var factor := minf(map_rect.size.x / background.get_width(), map_rect.size.y / background.get_height())
		var extent := background.get_size() * factor
		map_rect = Rect2((size - extent) / 2, extent)
	for marker in markers:
		var point: Vector2 = marker.get_meta("map_position")
		marker.size = Vector2(minf(120, maxf(48, size.x - 16)), 34)
		var origin := map_rect.position + point.clamp(Vector2.ZERO, Vector2.ONE) * map_rect.size - marker.size / 2
		marker.position = origin.clamp(Vector2(4, 4), (size - marker.size - Vector2(4, 4)).max(Vector2(4, 4))).round()
	queue_redraw()

func _draw() -> void:
	UI.pixel_box("eee8d7", "a28e73", 8).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	if background != null:
		draw_texture_rect(background, map_rect, false)
