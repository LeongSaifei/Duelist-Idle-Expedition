extends Control
## Map projection only: normalized locations and availability come from the PvE module.
const UI = preload("res://scripts/views/ui_theme.gd")
# Reuse still frames from the world's art pack. Static scenery honors reduced
# motion automatically and never changes the provider's map or stage positions.
const MOUNTAIN = preload("res://assets/backgrounds/frames/far/fuji/000.png")
const SHRINE = preload("res://assets/backgrounds/frames/far/shrine_island/000.png")
const CASTLE = preload("res://assets/backgrounds/frames/far/hill_castle/000.png")
signal location_requested(id: String)
var background: Texture2D
var locations: Array = []
var selected_id := ""
var available := false
var markers: Array[Button] = []
@onready var empty: Label = $EmptyState
var map_rect := Rect2()

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_PASS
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
		var stage_label := str(entry.get("label", entry.id))
		var cleared := bool(entry.get("cleared", false))
		var current := str(entry.id) == selected_id
		var locked := not available or not bool(entry.get("available", false))
		var marker := Button.new()
		# 三种状态一眼要能分开：当前关（▶ 高亮）、已通关（✓ 绿）、没解锁（灰掉）。
		# 以前只按 disabled 换了个小锁图标，通关的和没通关的长得一模一样，
		# 玩家分不清"这关我打过没有"，也看不出现在指到的是哪一关。
		marker.text = ("▶ " if current else "") + ("✓ " if cleared else "") + stage_label
		marker.tooltip_text = str(entry.get("reason", stage_label))
		marker.toggle_mode = true
		marker.set_pressed_no_signal(current)
		marker.disabled = locked
		if locked:
			marker.add_theme_stylebox_override("disabled", UI.ornament("d8d9ca", "aaae9b", 6, "button"))
			marker.add_theme_color_override("font_disabled_color", Color("686e60"))
		if current:
			marker.add_theme_color_override("font_color", UI.ORANGE)
			# 当前关给一圈描边：只靠一个 ▶ 前缀在两三处钉子之间不够醒目。
			marker.add_theme_stylebox_override("normal", UI.pixel_box("f9e9c9", "c98a3c", 6))
			marker.add_theme_stylebox_override("hover", UI.pixel_box("f9e9c9", "c98a3c", 6))
			marker.add_theme_stylebox_override("pressed", UI.pixel_box("f9e9c9", "c98a3c", 6))
		elif cleared:
			marker.add_theme_color_override("font_color", UI.GREEN)
		UI.button_icon(marker, "lock" if locked else "map", 16)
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
	UI.ornament("e3e4d5", "b3b49e", 8).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	if background != null:
		draw_texture_rect(background, map_rect, false)
		return
	# A faded landscape gives the untextured provider map a sense of place.
	# Keep the route readable and leave the original normalized hit areas intact.
	_draw_landmark(MOUNTAIN, Vector2(0.54, 0.06), 0.73, Color(0.58, 0.66, 0.60, 0.26))
	_draw_landmark(CASTLE, Vector2(0.80, 0.28), 0.29, Color(0.58, 0.62, 0.53, 0.27))
	_draw_landmark(SHRINE, Vector2(0.15, 0.70), 0.30, Color(0.69, 0.63, 0.48, 0.28))
	# Cartographic route follows the provider's ordered locations, never inventing
	# additional stages. Dashes distinguish it from a clickable control.
	for index in range(1, markers.size()):
		var a := markers[index - 1].position + markers[index - 1].size / 2
		var b := markers[index].position + markers[index].size / 2
		var distance := a.distance_to(b)
		if distance < 1:
			continue
		var direction := (b - a) / distance
		for step in range(0, int(distance), 12):
			var from := a + direction * step
			var to := a + direction * minf(step + 5, distance)
			draw_line(from, to, Color(0.40, 0.44, 0.35, 0.46), 1.0)
	# A restrained inset rule frames the scenery without competing with nodes.
	draw_style_box(UI.ornament("00000000", "c6c7b2", 0), Rect2(Vector2(7, 7), (size - Vector2(14, 14)).max(Vector2.ONE)))

func _draw_landmark(texture: Texture2D, origin: Vector2, width_fraction: float, tint: Color) -> void:
	var width := minf(size.x * width_fraction, size.y * 1.45)
	var extent := Vector2(width, width * texture.get_height() / texture.get_width())
	var center := Vector2(size.x * origin.x, size.y * origin.y)
	var position := center - Vector2(extent.x / 2, 0)
	position.y = maxf(10, minf(position.y, size.y - extent.y - 12))
	draw_texture_rect(texture, Rect2(position, extent), false, tint)
