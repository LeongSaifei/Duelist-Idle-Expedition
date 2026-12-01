extends Control
## Codex 9.0「书斋博物志」右页拟物核心组件集：
## 1) CodexMarginSlip（自身）：可拉出半透明宣纸考据夹签——常态仅露 18px 折耳于右页边缘，
##    点击/拉出后平滑展开承载 CodexFactTable 与详录条目，翻页或轻点外侧自动收回。
## 2) HankoSeal（内部类）：手刻朱砂/青苔/赭金/素石方印，替代机械状态胶囊。
## 3) IconSummaryBar（内部类）：单行像素图标 + 等宽数字摘要，彻底取代默认阅读面的灰线报表。

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const CodexIcons = preload("res://scripts/views/codex/codex_icons.gd")
const OverlayScroll = preload("res://scripts/views/shared/overlay_scroll_container.gd")

signal slip_toggled(is_open: bool)
signal sound_requested(kind: String)

const SLIP_WIDTH := 414.0
const EAR_W := 20.0
const EAR_H := 68.0
const EAR_PEEK_HOVER := 6.0

var is_open := false
var motion_enabled := true
var whisper_show: Callable = Callable()
var whisper_hide: Callable = Callable()

var _scrim: Control
var _drawer_wrap: Control
var _ear_btn: Button
var _sheet_bg: Control
var _scroll: ScrollContainer
var _content_box: VBoxContainer
var _ear_hovered := false
var _slide_x := 0.0


class HankoSeal extends Control:
	var seal_text := ""
	var seal_color := Color("9e4232")
	var compact := false
	var _bloom := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func set_seal(text: String, tone: String = "seal") -> void:
		seal_text = text.strip_edges()
		match tone:
			"seal", "vermilion", "crimson":
				seal_color = Color("9e4232")
			"moss", "jade":
				seal_color = Color("4c6b53")
			"gold", "amber":
				seal_color = Color("9a722d")
			"muted", "stone":
				seal_color = Color("7b6d5b")
			_:
				seal_color = Color("9e4232")
		visible = not seal_text.is_empty()
		var tw := Typography.text_width(Typography.CAPTION, seal_text, 11)
		var w := maxf(32.0, ceilf(tw) + 14.0)
		custom_minimum_size = Vector2(w, 20.0)
		pivot_offset = Vector2(w * 0.5, 10.0)
		queue_redraw()

	func play_stamp_in(motion_on := true) -> void:
		if not visible or not motion_on or not is_visible_in_tree():
			scale = Vector2.ONE
			_bloom = 0.0
			queue_redraw()
			return
		pivot_offset = size * 0.5
		scale = Vector2(1.18, 1.18)
		_bloom = 1.0
		var tw := TweenSlots.restart_tween(self, &"hanko_stamp").set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "scale", Vector2.ONE, 0.16)
		tw.parallel().tween_method(func(v: float):
			_bloom = v
			queue_redraw(), 1.0, 0.0, 0.24)

	func _draw() -> void:
		if seal_text.is_empty():
			return
		var r := Rect2(Vector2.ZERO, size)
		if _bloom > 0.02:
			draw_rect(r.grow(_bloom * 3.0), Color(seal_color.r, seal_color.g, seal_color.b, 0.18 * _bloom))
		# Soft cinnabar ink wash + hand-carved inner border (authentic carved hanko stamp).
		draw_rect(r, Color(seal_color.r, seal_color.g, seal_color.b, 0.085 + 0.08 * _bloom))
		draw_rect(r.grow(-0.5), Color(seal_color.r, seal_color.g, seal_color.b, 0.68), false, 1.0)
		# Subtle carved-corner ink notches.
		draw_rect(Rect2(1.0, 1.0, 2.0, 1.0), Color(seal_color.r, seal_color.g, seal_color.b, 0.45))
		draw_rect(Rect2(r.size.x - 3.0, r.size.y - 2.0, 2.0, 1.0), Color(seal_color.r, seal_color.g, seal_color.b, 0.45))
		var f := Typography.CAPTION
		var tw := Typography.text_width(f, seal_text, 11)
		var tx := roundf((size.x - tw) * 0.5)
		var ty := roundf(size.y * 0.5 + 4.0)
		Typography.draw_text(self, f, Vector2(tx, ty), seal_text, 11, Color(seal_color.r, seal_color.g, seal_color.b, 0.92))


class IconSummaryBar extends HFlowContainer:
	var whisper_show: Callable = Callable()
	var whisper_hide: Callable = Callable()

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("h_separation", 14)
		add_theme_constant_override("v_separation", 4)

	## items: Array of { "icon": String, "value": String, "whisper": String (optional), "accent": Color (optional) }
	func set_items(items: Array) -> void:
		for child in get_children():
			child.queue_free()
		visible = not items.is_empty()
		for raw in items:
			if not (raw is Dictionary):
				continue
			var item: Dictionary = raw
			var value := String(item.get("value", "")).strip_edges()
			if value.is_empty():
				continue
			var icon_id := String(item.get("icon", "rarity"))
			var whisper := String(item.get("whisper", ""))
			var accent: Color = item.get("accent", Color("7a6953"))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			row.mouse_filter = Control.MOUSE_FILTER_PASS if not whisper.is_empty() else Control.MOUSE_FILTER_IGNORE
			var tr := TextureRect.new()
			tr.texture = CodexIcons.get_icon_12(icon_id, accent)
			tr.custom_minimum_size = Vector2(12, 12)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tr)
			var lbl := Label.new()
			UI.set_copy(lbl, value)
			Typography.apply(lbl, &"caption", true)
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", Color("3c3024"))
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(lbl)
			if not whisper.is_empty():
				row.mouse_entered.connect(func():
					if whisper_show.is_valid():
						whisper_show.call(row.get_global_rect().get_center() + Vector2(0, -16), whisper))
				row.mouse_exited.connect(func():
					if whisper_hide.is_valid():
						whisper_hide.call())
			add_child(row)


func _init() -> void:
	name = "CodexMarginSlip"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

	# Click-outside scrim (active only when slip is slid open).
	_scrim = Control.new()
	_scrim.name = "SlipScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.visible = false
	_scrim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			set_open(false, true)
			accept_event()
	)
	add_child(_scrim)

	# Sliding assembly anchored to right edge of right page.
	_drawer_wrap = Control.new()
	_drawer_wrap.name = "SlipDrawerWrap"
	_drawer_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drawer_wrap)

	# Translucent handmade washi sheet backing.
	_sheet_bg = Control.new()
	_sheet_bg.name = "SlipSheetBg"
	_sheet_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_bg.draw.connect(_draw_slip_sheet)
	_drawer_wrap.add_child(_sheet_bg)

	# Content scroll container inside the slip.
	_scroll = OverlayScroll.new()
	_scroll.name = "SlipScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_sheet_bg.add_child(_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	_scroll.add_child(pad)

	_content_box = VBoxContainer.new()
	_content_box.name = "SlipContent"
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 10)
	pad.add_child(_content_box)

	# Peeking folded washi ear button on left side of the slip.
	_ear_btn = Button.new()
	_ear_btn.name = "SlipEarButton"
	UI.set_copy(_ear_btn, "")
	_ear_btn.flat = true
	_ear_btn.set_meta("ui_custom_feedback", true)
	_ear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_ear_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_ear_btn.add_theme_stylebox_override("focus", UI.focus_ring())
	_ear_btn.draw.connect(_draw_slip_ear)
	_ear_btn.mouse_entered.connect(func():
		_ear_hovered = true
		_ear_btn.queue_redraw()
		if not is_open:
			_animate_slide(EAR_PEEK_HOVER)
			if whisper_show.is_valid():
				whisper_show.call(_ear_btn.get_global_rect().position + Vector2(-22, _ear_btn.size.y * 0.5), GameText.codex_ui("codex_v9.whisper.slip"))
	)
	_ear_btn.mouse_exited.connect(func():
		_ear_hovered = false
		_ear_btn.queue_redraw()
		if not is_open:
			_animate_slide(0.0)
		if whisper_hide.is_valid():
			whisper_hide.call()
	)
	_ear_btn.pressed.connect(func():
		if whisper_hide.is_valid():
			whisper_hide.call()
		set_open(not is_open, true)
	)
	_drawer_wrap.add_child(_ear_btn)

	resized.connect(_layout_slip)


func get_content_box() -> VBoxContainer:
	return _content_box


func get_ear_button() -> Button:
	return _ear_btn


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled


func set_open(open_now: bool, emit_audio := false) -> void:
	var changed := is_open != open_now
	is_open = open_now
	_scrim.visible = is_open
	_sheet_bg.visible = true
	_layout_slip()
	_animate_slide(SLIP_WIDTH if is_open else (EAR_PEEK_HOVER if _ear_hovered else 0.0))
	if changed:
		if emit_audio:
			sound_requested.emit("slip_slide")
		slip_toggled.emit(is_open)


func _layout_slip() -> void:
	if size.x < 40.0 or size.y < 80.0:
		return
	var slip_h := minf(size.y - 36.0, 460.0)
	var top_y := roundf((size.y - slip_h) * 0.5)
	_drawer_wrap.size = Vector2(SLIP_WIDTH + EAR_W, slip_h)
	_drawer_wrap.position = Vector2(size.x - EAR_W - _slide_x, top_y)

	_ear_btn.position = Vector2(0.0, roundf(slip_h * 0.64))
	_ear_btn.size = Vector2(EAR_W, EAR_H)

	_sheet_bg.position = Vector2(EAR_W, 0.0)
	_sheet_bg.size = Vector2(SLIP_WIDTH, slip_h)
	_sheet_bg.visible = _slide_x > 1.0
	_sheet_bg.mouse_filter = Control.MOUSE_FILTER_STOP if is_open else Control.MOUSE_FILTER_IGNORE
	_scroll.position = Vector2.ZERO
	_scroll.size = Vector2(SLIP_WIDTH, slip_h)
	_sheet_bg.queue_redraw()
	_ear_btn.queue_redraw()


func _animate_slide(target: float) -> void:
	if not motion_enabled or not is_visible_in_tree():
		_slide_x = target
		_layout_slip()
		return
	var tw := TweenSlots.restart_tween(self, &"slip_slide").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float):
		_slide_x = v
		_layout_slip(),
		_slide_x, target, 0.18)


func _draw_slip_ear() -> void:
	var s := _ear_btn.size
	if s.x < 4.0 or s.y < 10.0:
		return
	# Folded washi ear tab peeking from right edge of the folio.
	var pts := PackedVector2Array([
		Vector2(3.0, 4.0),
		Vector2(s.x, 0.0),
		Vector2(s.x, s.y),
		Vector2(3.0, s.y - 4.0),
		Vector2(0.0, s.y - 8.0),
		Vector2(0.0, 8.0),
	])
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(-2.0, 2.0))
	_ear_btn.draw_colored_polygon(sh, Color(0.14, 0.09, 0.05, 0.16))
	var fill := Color("f8f1e0") if (is_open or _ear_hovered) else Color("ede2cc")
	_ear_btn.draw_colored_polygon(pts, fill)
	# Vertical vermilion silk bookmark thread along ear spine.
	_ear_btn.draw_rect(Rect2(3.0, 10.0, 2.0, s.y - 20.0), Color("9e4232", 0.78 if (is_open or _ear_hovered) else 0.56))
	# Crisp tiny chevron / vertical seal glyph indicating pull/close.
	var cx := s.x * 0.62
	var cy := s.y * 0.5
	var col := UI.SEAL if (is_open or _ear_hovered) else Color("6e5d4a")
	if is_open:
		_ear_btn.draw_line(Vector2(cx - 2.0, cy - 4.0), Vector2(cx + 2.0, cy), col, 1.5)
		_ear_btn.draw_line(Vector2(cx + 2.0, cy), Vector2(cx - 2.0, cy + 4.0), col, 1.5)
	else:
		_ear_btn.draw_line(Vector2(cx + 2.0, cy - 4.0), Vector2(cx - 2.0, cy), col, 1.5)
		_ear_btn.draw_line(Vector2(cx - 2.0, cy), Vector2(cx + 2.0, cy + 4.0), col, 1.5)


func _draw_slip_sheet() -> void:
	var s := _sheet_bg.size
	if s.x < 10.0 or s.y < 10.0 or _slide_x <= 0.5:
		return
	var vis_alpha := clampf(_slide_x / 40.0, 0.0, 1.0)
	# Soft paper shadow cast onto the right folio page underneath.
	for i in range(4):
		var ox := -float(i + 1) * 3.0
		_sheet_bg.draw_rect(Rect2(ox, 4.0, 3.0, s.y - 6.0), Color(0.14, 0.09, 0.05, (0.14 - float(i) * 0.03) * vis_alpha))
	# Semi-translucent warm handmade washi slip.
	_sheet_bg.draw_rect(Rect2(Vector2.ZERO, s), Color("f8f1e2", 0.985 * vis_alpha))
	# Delicate vermilion fold-line along left edge & subtle paper deckle highlights.
	_sheet_bg.draw_rect(Rect2(0.0, 0.0, 2.0, s.y), Color("9e4232", 0.36 * vis_alpha))
	_sheet_bg.draw_rect(Rect2(2.0, 0.0, s.x - 2.0, 1.0), Color(1.0, 0.99, 0.95, 0.72 * vis_alpha))
	_sheet_bg.draw_rect(Rect2(2.0, s.y - 1.5, s.x - 2.0, 1.5), Color(0.24, 0.18, 0.12, 0.14 * vis_alpha))
