extends ScrollContainer
## Keep the native scrolling range and input, but lay the handles over the content.
const IDLE_SECONDS := 0.75
const FADE_SECONDS := 0.25
const HIT_WIDTH := 12
const INSET := 2

var layer: Node2D
var bars: Array[ScrollBar] = []
var remaining := 0.0
var pressed_bar: ScrollBar

func _ready() -> void:
	# ScrollContainer only arranges Control children. This layer stays fixed over the page.
	layer = Node2D.new()
	layer.name = "ScrollOverlay"
	add_child(layer, false, Node.INTERNAL_MODE_BACK)
	resized.connect(_sync_bars)
	if vertical_scroll_mode != SCROLL_MODE_DISABLED:
		vertical_scroll_mode = SCROLL_MODE_SHOW_NEVER
		_add_bar(VScrollBar.new(), get_v_scroll_bar(), true)
	if horizontal_scroll_mode != SCROLL_MODE_DISABLED:
		horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
		_add_bar(HScrollBar.new(), get_h_scroll_bar(), false)
	get_window().focus_exited.connect(_hide_bars)
	visibility_changed.connect(_hide_bars)
	_hide_bars()

func _add_bar(bar: ScrollBar, source: ScrollBar, vertical: bool) -> void:
	bars.append(bar)
	bar.name = "VerticalOverlay" if vertical else "HorizontalOverlay"
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.focus_mode = Control.FOCUS_NONE
	bar.hide()
	layer.add_child(bar)
	source.share(bar)
	if vertical:
		bar.add_theme_constant_override("padding_left", 3)
		bar.add_theme_constant_override("padding_right", 3)
	else:
		bar.add_theme_constant_override("padding_top", 3)
		bar.add_theme_constant_override("padding_bottom", 3)
	var track := StyleBoxEmpty.new()
	for state in [&"scroll", &"scroll_focus"]:
		bar.add_theme_stylebox_override(state, track)
	for state in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("454039")
		style.bg_color.a = 0.48 if state == &"grabber" else 0.72
		style.set_corner_radius_all(3)
		style.set_content_margin_all(9)
		bar.add_theme_stylebox_override(state, style)
	source.value_changed.connect(func(_value: float): _reveal())
	source.changed.connect(_sync_bars)
	bar.gui_input.connect(_bar_input.bind(bar))


func set_grabber_tint(color: Color, idle_alpha := 0.48, active_alpha := 0.72) -> void:
	for bar in bars:
		for state in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = color
			style.bg_color.a = idle_alpha if state == &"grabber" else active_alpha
			style.set_corner_radius_all(3)
			style.set_content_margin_all(9)
			bar.add_theme_stylebox_override(state, style)

func _sync_bars() -> void:
	var both := bars.size() == 2 and _overflows(bars[0]) and _overflows(bars[1])
	var end_margin := HIT_WIDTH if both else INSET
	for bar in bars:
		if bar is VScrollBar:
			bar.position = Vector2(0 if is_layout_rtl() else size.x - HIT_WIDTH, INSET)
			bar.size = Vector2(HIT_WIDTH, maxf(0, size.y - INSET - end_margin))
		else:
			bar.position = Vector2(end_margin if is_layout_rtl() else INSET, size.y - HIT_WIDTH)
			bar.size = Vector2(maxf(0, size.x - INSET - end_margin), HIT_WIDTH)
		bar.visible = remaining > 0.0 and _overflows(bar)

func _overflows(bar: ScrollBar) -> bool:
	return bar.page > 0 and bar.max_value - bar.min_value > bar.page

func _input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion or not is_visible_in_tree():
		return
	var point: Vector2 = make_input_local(event).position
	for bar in bars:
		if _overflows(bar) and bar.get_rect().has_point(point):
			var hovered := get_viewport().gui_get_hovered_control()
			if hovered == self or (hovered != null and is_ancestor_of(hovered)):
				_reveal()
			return

func _bar_input(event: InputEvent, bar: ScrollBar) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed_bar = bar if event.pressed else null
		_reveal()

func _reveal() -> void:
	if not is_visible_in_tree():
		return
	remaining = IDLE_SECONDS + FADE_SECONDS
	for bar in bars:
		bar.self_modulate.a = 1.0
	_sync_bars()
	set_process(true)

func _process(delta: float) -> void:
	if pressed_bar != null and pressed_bar.visible:
		return
	remaining = maxf(remaining - delta, 0.0)
	if remaining == 0.0:
		_hide_bars()
	elif remaining < FADE_SECONDS:
		for bar in bars:
			bar.self_modulate.a = remaining / FADE_SECONDS

func _hide_bars() -> void:
	remaining = 0.0
	pressed_bar = null
	for bar in bars:
		bar.hide()
	set_process(false)
