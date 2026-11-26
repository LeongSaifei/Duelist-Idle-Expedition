extends "res://scripts/views/input_surface.gd"
## Dual-mode airy handmade-washi dialog:
## 1) Standard dialogs: Light handmade washi letter ("手抄和纸信笺") with hairline 2.5px semantic brow.
## 2) Offline Receipt: Full-bleed illustrated Edo campfire postcard ("归营围炉明信片") —
##    edge-to-edge living pixel painting at the crown, zero SaaS header chrome, centered wax-seal CTA.

signal drag_requested
signal close_requested

const UI = preload("res://scripts/views/ui_theme.gd")
const WindowShadow = preload("res://scripts/views/window_shadow.gd")
const WASHI_TEX := preload("res://assets/ui/samurai/textures/washi_paper.png")

const PAPER_BG := Color("f6f0e2")
const INK := Color("342b22")
const MUTED := Color("736858")
const SEAL_RED := Color("a83b2b")
const CAUTION_GOLD := Color("b8833c")
const MOSS_GREEN := Color("56734b")
const CEDAR_LINE := Color("9c8668")

var _margin: MarginContainer
var _frame: PanelContainer
var _root_col: VBoxContainer
var _postcard_slot: Control
var _postcard_close: Button
var _header_row: HBoxContainer
var _close_btn: Button
var _title_label: Label
var _body_margin: MarginContainer
var _scroll_host: Control
var _scroll: ScrollContainer
var _scroll_fade: Control
var _body_rt: RichTextLabel
var _receipt: Control
var _footer_rule: ColorRect
var _footer_margin: MarginContainer
var _actions_row: HBoxContainer
var _actions_spacer: Control
var _cancel_btn: Button
var _ok_btn: Button

var _brow_color := CEDAR_LINE
var _is_receipt := false
var _built := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_chrome()


func _build_chrome() -> void:
	if _built:
		return
	_built = true

	_margin = $MarginContainer
	_margin.add_theme_constant_override("margin_left", 15)
	_margin.add_theme_constant_override("margin_top", 11)
	_margin.add_theme_constant_override("margin_right", 15)
	_margin.add_theme_constant_override("margin_bottom", 19)
	_margin.draw.connect(_draw_dialog_shadow)

	_frame = $MarginContainer/PanelContainer
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.clip_contents = false
	var sheet_style := StyleBoxFlat.new()
	sheet_style.bg_color = PAPER_BG
	sheet_style.set_border_width_all(0)
	sheet_style.set_corner_radius_all(4)
	sheet_style.shadow_size = 0
	sheet_style.content_margin_left = 26.0
	sheet_style.content_margin_right = 26.0
	sheet_style.content_margin_top = 20.0
	sheet_style.content_margin_bottom = 18.0
	_frame.add_theme_stylebox_override("panel", sheet_style)
	_frame.draw.connect(_draw_letter_surface)
	_frame.resized.connect(func():
		if is_instance_valid(_margin):
			_margin.queue_redraw())

	_root_col = $MarginContainer/PanelContainer/VBoxContainer
	_root_col.add_theme_constant_override("separation", 12)

	_title_label = _root_col.get_node("ModalTitle")
	_scroll = _root_col.get_node("ModalScroll")
	_body_rt = _scroll.get_node("VBoxContainer/ModalBody")
	_receipt = _scroll.get_node("VBoxContainer/OfflineReceipt")
	_actions_row = _root_col.get_node("HBoxContainer")
	_actions_spacer = _actions_row.get_node_or_null("Control")
	_cancel_btn = _actions_row.get_node("ModalCancel")
	_ok_btn = _actions_row.get_node("ModalOk")

	# 0. Full-bleed illustrated postcard crown (shown ONLY for Offline Receipt!)
	_postcard_slot = Control.new()
	_postcard_slot.name = "PostcardCrown"
	_postcard_slot.visible = false
	_postcard_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_postcard_slot.clip_contents = true
	_root_col.add_child(_postcard_slot)
	_root_col.move_child(_postcard_slot, 0)

	# Mount OfflineReceipt's living CampVignette full-bleed inside _postcard_slot
	if is_instance_valid(_receipt) and _receipt.get("vignette") != null:
		var vig: Control = _receipt.vignette
		vig.reparent(_postcard_slot, false)
		vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if vig.has_signal("drag_requested"):
			vig.drag_requested.connect(func(): drag_requested.emit())

	# Whisper-quiet translucent × button floating over upper-right sky of the postcard
	_postcard_close = Button.new()
	_postcard_close.name = "PostcardCloseButton"
	_postcard_close.custom_minimum_size = Vector2(24, 24)
	_postcard_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_postcard_close.offset_left = -34.0
	_postcard_close.offset_right = -10.0
	_postcard_close.offset_top = 10.0
	_postcard_close.offset_bottom = 34.0
	_postcard_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_postcard_close.focus_mode = Control.FOCUS_NONE
	_postcard_close.text = "×"
	_postcard_close.tooltip_text = "关闭"
	_postcard_close.add_theme_font_size_override("font_size", 15)
	var pc_norm := StyleBoxFlat.new()
	pc_norm.bg_color = Color(0.11, 0.08, 0.06, 0.30)
	pc_norm.set_border_width_all(0)
	pc_norm.set_corner_radius_all(12)
	var pc_hov := pc_norm.duplicate()
	pc_hov.bg_color = Color(0.11, 0.08, 0.06, 0.56)
	_postcard_close.add_theme_stylebox_override("normal", pc_norm)
	_postcard_close.add_theme_stylebox_override("hover", pc_hov)
	_postcard_close.add_theme_stylebox_override("pressed", pc_hov)
	_postcard_close.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		_postcard_close.add_theme_color_override(st, Color("f6efe0"))
	_postcard_close.pressed.connect(func(): close_requested.emit())
	_postcard_slot.add_child(_postcard_close)

	# 1. Whisper-quiet draggable top row for standard text modals
	_header_row = HBoxContainer.new()
	_header_row.name = "HeaderRow"
	_header_row.add_theme_constant_override("separation", 8)
	_header_row.mouse_filter = Control.MOUSE_FILTER_STOP
	_header_row.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_header_row.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			drag_requested.emit())
	_root_col.add_child(_header_row)
	_root_col.move_child(_header_row, 1)

	_title_label.reparent(_header_row, false)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_color_override("font_color", INK)

	_close_btn = Button.new()
	_close_btn.name = "CloseModalButton"
	_close_btn.theme_type_variation = "QuietButton"
	_close_btn.custom_minimum_size = Vector2(26, 26)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.text = "×"
	_close_btn.tooltip_text = "关闭"
	_close_btn.add_theme_font_size_override("font_size", 16)
	_close_btn.add_theme_color_override("font_color", Color("9a8f7d"))
	_close_btn.add_theme_color_override("font_hover_color", INK)
	_close_btn.add_theme_color_override("font_pressed_color", INK)
	_close_btn.pressed.connect(func(): close_requested.emit())
	_header_row.add_child(_close_btn)

	# 2. Airy reading / ledger area wrapped in adaptive body margin (0 for standard, 24px inset for full-bleed postcard)
	_body_margin = MarginContainer.new()
	_body_margin.name = "BodyMargin"
	_body_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_col.add_child(_body_margin)
	_root_col.move_child(_body_margin, 2)

	_scroll_host = Control.new()
	_scroll_host.name = "ScrollHost"
	_scroll_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_margin.add_child(_scroll_host)

	_scroll.reparent(_scroll_host, false)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v): _queue_fade_redraw())
	_scroll.get_v_scroll_bar().changed.connect(_queue_fade_redraw)
	_body_rt.add_theme_color_override("default_color", Color("453a2f"))
	_body_rt.add_theme_constant_override("line_separation", 5)

	_scroll_fade = Control.new()
	_scroll_fade.name = "ScrollFade"
	_scroll_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_scroll_fade.offset_top = -18.0
	_scroll_fade.draw.connect(_draw_scroll_fade)
	_scroll_host.add_child(_scroll_fade)

	# 3. Barely-there hairline separator + footer action container
	_footer_rule = ColorRect.new()
	_footer_rule.name = "FooterRule"
	_footer_rule.custom_minimum_size = Vector2(0, 1)
	_footer_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer_rule.color = Color(0.55, 0.45, 0.33, 0.15)
	_root_col.add_child(_footer_rule)
	_root_col.move_child(_footer_rule, 3)

	_footer_margin = MarginContainer.new()
	_footer_margin.name = "FooterMargin"
	_footer_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_margin.draw.connect(_draw_postcard_footer_flourish)
	_root_col.add_child(_footer_margin)
	_root_col.move_child(_footer_margin, 4)

	_actions_row.reparent(_footer_margin, false)
	_actions_row.add_theme_constant_override("separation", 10)
	_cancel_btn.icon = null
	_ok_btn.icon = null
	_cancel_btn.custom_minimum_size = Vector2(88, 34)
	_ok_btn.custom_minimum_size = Vector2(96, 34)
	_cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ok_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_light_cancel_button(_cancel_btn)
	_style_seal_ok_button(_ok_btn, false)


func _style_light_cancel_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", UI.padded_ornament("ebe2ce", "8b6b49", 14.0, 5.0, "button", false))
	button.add_theme_stylebox_override("hover", UI.padded_ornament("faf4e6", "8b6b49", 14.0, 5.0, "button", false))
	button.add_theme_stylebox_override("pressed", UI.padded_ornament("dfd3b8", "5e4530", 14.0, 5.0, "button", true))
	button.add_theme_stylebox_override("hover_pressed", UI.padded_ornament("dfd3b8", "5e4530", 14.0, 5.0, "button", true))
	button.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 4, "focus"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)


func _style_seal_ok_button(button: Button, danger := false) -> void:
	var bg := "b03a2a" if danger else "9e4232"
	var hov := "c44634" if danger else "b44e3c"
	var prs := "82291d" if danger else "823325"
	button.add_theme_stylebox_override("normal", UI.padded_ornament(bg, "75261a", 16.0, 5.0, "primary", false))
	button.add_theme_stylebox_override("hover", UI.padded_ornament(hov, "8c3224", 16.0, 5.0, "primary", false))
	button.add_theme_stylebox_override("pressed", UI.padded_ornament(prs, "571c13", 16.0, 5.0, "primary", true))
	button.add_theme_stylebox_override("hover_pressed", UI.padded_ornament(prs, "571c13", 16.0, 5.0, "primary", true))
	button.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 4, "focus"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("fbf4e4"))


func configure_presentation(title: String, body: String, receipt: bool, _has_cancel: bool) -> void:
	if not _built:
		_build_chrome()
	_is_receipt = receipt

	var danger := not receipt and (title.contains("重置") or title.contains("保存失败") or title.contains("退出"))
	var caution := not receipt and (title.contains("恢复") or title.contains("导入"))
	if receipt:
		_brow_color = MOSS_GREEN
	elif danger:
		_brow_color = SEAL_RED
	elif caution:
		_brow_color = CAUTION_GOLD
	else:
		_brow_color = CEDAR_LINE

	_title_label.add_theme_color_override("font_color", SEAL_RED if danger else INK)
	UI.Typography.apply(_title_label, &"heading")
	_title_label.add_theme_font_size_override("font_size", 19)
	_style_seal_ok_button(_ok_btn, danger)

	# Switch cleanly between Full-Bleed Postcard Mode (Offline Receipt) and Handmade Letter Mode (Standard)
	_postcard_slot.visible = receipt
	_header_row.visible = not receipt
	_footer_rule.visible = not receipt

	var sheet_style: StyleBoxFlat = _frame.get_theme_stylebox("panel")
	if sheet_style != null:
		if receipt:
			sheet_style.set_corner_radius_all(2)
			sheet_style.content_margin_left = 0.0
			sheet_style.content_margin_right = 0.0
			sheet_style.content_margin_top = 0.0
			sheet_style.content_margin_bottom = 14.0
		else:
			sheet_style.set_corner_radius_all(4)
			sheet_style.content_margin_left = 26.0
			sheet_style.content_margin_right = 26.0
			sheet_style.content_margin_top = 20.0
			sheet_style.content_margin_bottom = 18.0

	if is_instance_valid(_actions_spacer):
		_actions_spacer.visible = not receipt

	if receipt:
		if is_instance_valid(_receipt) and _receipt.get("vignette") != null:
			_postcard_slot.custom_minimum_size = Vector2(0.0, _receipt.vignette.custom_minimum_size.y)
		_body_margin.add_theme_constant_override("margin_left", 24)
		_body_margin.add_theme_constant_override("margin_right", 24)
		_body_margin.add_theme_constant_override("margin_top", 4)
		_body_margin.add_theme_constant_override("margin_bottom", 0)
		_footer_margin.add_theme_constant_override("margin_left", 24)
		_footer_margin.add_theme_constant_override("margin_right", 24)
		_footer_margin.add_theme_constant_override("margin_top", 2)
		_footer_margin.add_theme_constant_override("margin_bottom", 0)
		_root_col.add_theme_constant_override("separation", 6)
		_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_ok_btn.custom_minimum_size = Vector2(138, 34)
	else:
		_body_margin.add_theme_constant_override("margin_left", 0)
		_body_margin.add_theme_constant_override("margin_right", 0)
		_body_margin.add_theme_constant_override("margin_top", 0)
		_body_margin.add_theme_constant_override("margin_bottom", 0)
		_footer_margin.add_theme_constant_override("margin_left", 0)
		_footer_margin.add_theme_constant_override("margin_right", 0)
		_footer_margin.add_theme_constant_override("margin_top", 0)
		_footer_margin.add_theme_constant_override("margin_bottom", 0)
		_root_col.add_theme_constant_override("separation", 12)
		_actions_row.alignment = BoxContainer.ALIGNMENT_END
		_ok_btn.custom_minimum_size = Vector2(96, 34)

	var line_breaks := body.count("\n")
	var compact_text := not receipt and body.length() <= 170 and line_breaks <= 4
	if compact_text:
		_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var est_h := clampf(18.0 + float(maxi(1, line_breaks + 1)) * 26.0 + float(body.length()) * 0.35, 52.0, 172.0)
		_body_margin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_scroll_host.custom_minimum_size = Vector2(0.0, est_h)
		_scroll_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	else:
		_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll_host.custom_minimum_size = Vector2.ZERO
		_scroll_host.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_margin.queue_redraw()
	_frame.queue_redraw()
	_footer_margin.queue_redraw()
	_queue_fade_redraw.call_deferred()


func _draw_dialog_shadow() -> void:
	if not is_instance_valid(_margin) or not is_instance_valid(_frame) or not _frame.visible:
		return
	var r := Rect2(_frame.position, _frame.size)
	if r.size.x < 24.0 or r.size.y < 24.0:
		return
	WindowShadow.draw_elevation(_margin, r, 2.0 if _is_receipt else 4.0, 14.0, Vector2(0.0, 5.0), 0.28, 4.0, 0.20, 0.24)


func _draw_letter_surface() -> void:
	if not is_instance_valid(_frame):
		return
	var s := _frame.size
	if s.x < 24.0 or s.y < 24.0:
		return
	# Authentic handmade washi fiber grain across the entire paper sheet
	_frame.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.95, 0.90, 0.78, 0.24))
	if not _is_receipt:
		_frame.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.96, 0.85))
		var brow_a := 0.82 if _brow_color == SEAL_RED else 0.52
		_frame.draw_rect(Rect2(1.0, 0.0, s.x - 2.0, 2.5), Color(_brow_color.r, _brow_color.g, _brow_color.b, brow_a))


func _draw_postcard_footer_flourish() -> void:
	if not _is_receipt or not is_instance_valid(_footer_margin) or not is_instance_valid(_ok_btn):
		return
	var s := _footer_margin.size
	var btn_w := maxf(_ok_btn.size.x, 138.0)
	var mid_y := floorf(s.y * 0.5)
	var gap := btn_w * 0.5 + 16.0
	var cx := s.x * 0.5
	var left_end := cx - gap
	var right_start := cx + gap
	if left_end > 36.0:
		_footer_margin.draw_rect(Rect2(28.0, mid_y, left_end - 28.0, 1.0), Color(0.55, 0.44, 0.32, 0.20))
		_footer_margin.draw_rect(Rect2(left_end - 3.0, mid_y - 1.0, 3.0, 3.0), Color(0.66, 0.24, 0.17, 0.36))
	if s.x - right_start > 36.0:
		_footer_margin.draw_rect(Rect2(right_start, mid_y, (s.x - 28.0) - right_start, 1.0), Color(0.55, 0.44, 0.32, 0.20))
		_footer_margin.draw_rect(Rect2(right_start, mid_y - 1.0, 3.0, 3.0), Color(0.66, 0.24, 0.17, 0.36))


func _queue_fade_redraw() -> void:
	if is_instance_valid(_scroll_fade):
		_scroll_fade.queue_redraw()


func _draw_scroll_fade() -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(_scroll_fade):
		return
	var bar := _scroll.get_v_scroll_bar()
	if bar == null or bar.max_value <= bar.page + 2.0 or bar.value >= bar.max_value - bar.page - 2.0:
		return
	var s := _scroll_fade.size
	if s.x < 10.0 or s.y < 4.0:
		return
	for i in range(6):
		var frac := float(i + 1) / 6.0
		var y0 := s.y * (float(i) / 6.0)
		var h0 := ceilf(s.y / 6.0) + 0.5
		_scroll_fade.draw_rect(Rect2(0.0, y0, s.x, h0), Color(PAPER_BG.r, PAPER_BG.g, PAPER_BG.b, frac * frac * 0.94))
