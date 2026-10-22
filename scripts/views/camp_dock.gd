extends Control
## Scene strip composition. Seasonal background and facility textures are replaceable.
const UI = preload("res://scripts/views/ui_theme.gd")
const Facility = preload("res://scripts/views/camp_facility.gd")
const TOP := 32.0
const RAIL := 36.0
const TAB_WIDTH := 176.0
var refs := {}
var nav := {}
var background_texture: Texture2D
var message_timer: Timer
var save_failed := false
var resource_width := 220.0
var status_width := 210.0

func _ready() -> void:
	refs.dock = self
	refs.home = _tab("CAMP")
	nav.expedition = _tab("BATTLE")
	refs.home.icon = UI.icon("home")
	refs.home.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nav.expedition.icon = UI.icon("weapon")
	refs.camp_badge = _label(12, UI.GREEN)
	refs.toast = _label(12, UI.INK)
	refs.toast.visible = false
	refs.save_status = _label(11, UI.ORANGE)
	refs.save_status.visible = false
	refs.dock_party = _label(12, UI.MUTED)
	refs.dock_party.visible = false
	refs.gold = _label(12, UI.ORANGE)
	refs.wood = _label(12, UI.GREEN)
	refs.gold_icon = _resource_icon("coin", "金币")
	refs.wood_icon = _resource_icon("wood", "木材")
	for key in {"roster": "居所", "forge": "工坊", "camp": "营火", "pvp": "竞技场"}:
		var button := Facility.new()
		button.kind = key
		button.caption = {"roster": "居所", "forge": "工坊", "camp": "营火", "pvp": "竞技场"}[key]
		button.name = key.capitalize()
		add_child(button)
		nav[key] = button
	refs.compact_dock = _tool("compact", "悬浮窗")
	refs.save = _tool("save", "保存")
	refs.hide_dock = _tool("eye", "")
	refs.dock_drag = _tool("move", "")
	nav.settings = _tool("settings", "设置")
	nav.settings.toggle_mode = true
	refs.quit = _tool("exit", "")
	message_timer = Timer.new()
	message_timer.one_shot = true
	message_timer.wait_time = 4.0
	message_timer.timeout.connect(func(): refs.toast.visible = false; _update_status())
	add_child(message_timer)
	resized.connect(arrange)
	arrange()

func _tab(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.toggle_mode = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_constant_override("h_separation", 12)
	button.add_theme_constant_override("icon_max_width", 24)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var spacing := StyleBoxEmpty.new()
		spacing.content_margin_left = 24
		spacing.content_margin_right = 24
		button.add_theme_stylebox_override(state, spacing)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)
	button.toggled.connect(func(_pressed): queue_redraw())
	add_child(button)
	return button

func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _tool(symbol: String, hint: String) -> Button:
	var button := UI.utility_button(symbol)
	button.tooltip_text = hint
	add_child(button)
	return button

func _resource_icon(symbol: String, hint: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = UI.icon(symbol)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.tooltip_text = hint
	add_child(icon)
	return icon

func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size

func arrange() -> void:
	if refs.is_empty() or size.x < 400 or size.y < 128:
		return
	var w := size.x
	var h := size.y
	status_width = minf(210, (w - TAB_WIDTH * 2) / 2 - 12)
	resource_width = minf(220, (w - TAB_WIDTH * 2) / 2 - 12)
	_place(refs.home, Rect2(w / 2 - TAB_WIDTH, 0, TAB_WIDTH, TOP))
	_place(nav.expedition, Rect2(w / 2, 0, TAB_WIDTH, TOP))
	for label in [refs.camp_badge, refs.toast, refs.save_status]:
		_place(label, Rect2(10, 9, status_width - 20, 22))
	_place(refs.gold_icon, Rect2(w - resource_width + 8, 12, 16, 16))
	_place(refs.gold, Rect2(w - resource_width + 30, 9, resource_width / 2 - 32, 22))
	_place(refs.wood_icon, Rect2(w - resource_width / 2 + 4, 12, 16, 16))
	_place(refs.wood, Rect2(w - resource_width / 2 + 26, 9, resource_width / 2 - 30, 22))
	var left_tools := [refs.compact_dock, refs.save, refs.hide_dock]
	var right_tools := [refs.dock_drag, nav.settings, refs.quit]
	for i in range(3):
		var tool_height := (h - TOP - 4) / 3.0
		_place(left_tools[i], Rect2(2, TOP + 2 + i * tool_height, 32, tool_height))
		_place(right_tools[i], Rect2(w - 34, TOP + 2 + i * tool_height, 32, tool_height))
	var scene_width := w - RAIL * 2
	var anchors := [0.22, 0.40, 0.60, 0.78]
	for i in range(4):
		var button: Button = nav[["roster", "forge", "camp", "pvp"][i]]
		var width := minf(scene_width / 4.0 * 0.82, (h - TOP) * 1.65)
		_place(button, Rect2(roundf(RAIL + scene_width * anchors[i] - width / 2), TOP + 3, floorf(width), h - TOP - 6))
	queue_redraw()

func set_background(texture: Texture2D) -> void:
	background_texture = texture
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
		draw_rect(scene, Color("dcece8"))
		for layer in range(3):
			var points := PackedVector2Array([Vector2(0, h)])
			for i in range(11):
				var x := w * i / 10.0
				var y := TOP + (h - TOP) * (0.32 + layer * 0.18) + sin(i * 1.9 + layer) * 15
				points.append(Vector2(x, y))
			points.append(Vector2(w, h))
			draw_colored_polygon(points, [Color("bbd5ce"), Color("9fbd9b"), Color("c0cf9b")][layer])
		draw_rect(Rect2(0, h - 8, w, 8), Color("b7ba86"))
		for i in range(35):
			var x := 44 + fposmod(i * 79.0, maxf(1, w - 88))
			draw_line(Vector2(x, h - 7), Vector2(x + 3, h - 14), Color("90a474"), 1.0)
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
