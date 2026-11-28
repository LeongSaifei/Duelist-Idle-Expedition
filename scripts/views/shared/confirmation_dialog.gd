extends "res://scripts/views/shared/input_surface.gd"
## Dual-mode airy handmade-washi dialog:
## 1) Standard dialogs: Light handmade washi letter ("手抄和纸信笺") with hairline 2.5px semantic brow.
## 2) Offline Receipt: Full-bleed illustrated Edo campfire postcard ("归营围炉明信片") —
##    edge-to-edge living pixel painting at the crown, zero SaaS header chrome, centered wax-seal CTA.

signal drag_requested
signal close_requested

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const WindowShadow = preload("res://scripts/views/shared/window_shadow.gd")

const PAPER_BG := Color("f6f0e2")
const INK := Color("342b22")
const MUTED := Color("736858")
const SEAL_RED := Color("a83b2b")
const CAUTION_GOLD := Color("b8833c")
const MOSS_GREEN := Color("56734b")
const CEDAR_LINE := Color("9c8668")

var _margin: MarginContainer
var _frame: PanelContainer
var _backdrop_host: Control
var _close_overlay: Control
var _scene_window_spacer: Control
var _root_col: VBoxContainer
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
	var sheet_style := UI.flat_box({
		"bg_color": PAPER_BG,
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"shadow_size": 0,
		"content_margin_left": 26.0,
		"content_margin_right": 26.0,
		"content_margin_top": 20.0,
		"content_margin_bottom": 18.0,
	}).duplicate() as StyleBoxFlat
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

	# 0. Full-bleed living courtyard backdrop (spans 100% behind _root_col ONLY for Offline Receipt!)
	_backdrop_host = Control.new()
	_backdrop_host.name = "PostcardBackdrop"
	_backdrop_host.visible = false
	_backdrop_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backdrop_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_backdrop_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_host.clip_contents = true
	_frame.add_child(_backdrop_host)
	_frame.move_child(_backdrop_host, 0)

	# Mount OfflineReceipt's living CampVignette full-bleed inside _backdrop_host
	if is_instance_valid(_receipt) and _receipt.get("vignette") != null:
		var vig: Control = _receipt.vignette
		vig.reparent(_backdrop_host, false)
		vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if vig.has_signal("drag_requested"):
			vig.drag_requested.connect(func(): drag_requested.emit())

	# Upper transparent interactive courtyard window spacer (forwards clicks to campfire/heroes/pet & drag!)
	_scene_window_spacer = Control.new()
	_scene_window_spacer.name = "CourtyardSceneWindow"
	_scene_window_spacer.visible = false
	_scene_window_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_window_spacer.mouse_filter = Control.MOUSE_FILTER_STOP
	_scene_window_spacer.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_scene_window_spacer.gui_input.connect(_on_courtyard_window_input)
	_root_col.add_child(_scene_window_spacer)
	_root_col.move_child(_scene_window_spacer, 0)

	# Overlay container inside _frame so PanelContainer doesn't stretch the top-right wood-peg close button
	_close_overlay = Control.new()
	_close_overlay.name = "PostcardCloseOverlay"
	_close_overlay.visible = false
	_close_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_close_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_close_overlay.z_index = 5
	_frame.add_child(_close_overlay)

	# Carved Edo walnut & brass corner wood-peg close button ("木榫小钮") via canonical UI primitive
	_postcard_close = Button.new()
	_postcard_close.name = "PostcardCloseButton"
	_postcard_close.custom_minimum_size = Vector2(26, 26)
	_postcard_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_postcard_close.offset_left = -36.0
	_postcard_close.offset_right = -10.0
	_postcard_close.offset_top = 10.0
	_postcard_close.offset_bottom = 36.0
	_postcard_close.text = "×"
	_postcard_close.tooltip_text = GameText.tooltips("confirmation_dialog.build_chrome.postcard_close")
	UI.style_walnut_peg_close(_postcard_close)
	_postcard_close.pressed.connect(func(): close_requested.emit())
	_close_overlay.add_child(_postcard_close)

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
	_close_btn.tooltip_text = GameText.tooltips("expedition_dual_roster.build.close_button")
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


## Bespoke Edo lacquered wooden travel pass ("通行手形 / 漆木启程札") StyleBox for Offline Receipt CTA.
class JourneyPassStyle extends StyleBox:
	var state := "normal" # "normal" | "hover" | "pressed"

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var r := Rect2(rect.position.floor(), rect.size.floor())
		if r.size.x < 36.0 or r.size.y < 18.0:
			return
		var pressed := state == "pressed"
		var hovered := state == "hover"
		var dy := 1.5 if pressed else 0.0
		var x0 := r.position.x
		var y0 := r.position.y + dy
		var w := r.size.x
		var h := r.size.y - dy
		var x1 := x0 + w
		var y1 := y0 + h
		var cut := 7.0

		# Soft layered ground shadow onto the dark timber veranda
		if not pressed:
			var sh := PackedVector2Array([
				Vector2(x0 + cut, y0 + 4.0), Vector2(x1 - cut, y0 + 4.0),
				Vector2(x1 + 1.0, y0 + cut + 4.0), Vector2(x1 + 1.0, y1 - cut + 4.0),
				Vector2(x1 - cut, y1 + 4.0), Vector2(x0 + cut, y1 + 4.0),
				Vector2(x0 - 1.0, y1 - cut + 4.0), Vector2(x0 - 1.0, y0 + cut + 4.0),
			])
			RenderingServer.canvas_item_add_polygon(to_canvas_item, sh, PackedColorArray([Color(0.03, 0.015, 0.01, 0.48)]))

		# Octagonal notched Edo wooden travel pass silhouette (通行手形)
		var base_top := Color("ba4734") if hovered else (Color("85291c") if pressed else Color("a43928"))
		var base_bot := Color("943121") if hovered else (Color("6b1e14") if pressed else Color("7e2619"))
		var poly := PackedVector2Array([
			Vector2(x0 + cut, y0), Vector2(x1 - cut, y0),
			Vector2(x1, y0 + cut), Vector2(x1, y1 - cut),
			Vector2(x1 - cut, y1), Vector2(x0 + cut, y1),
			Vector2(x0, y1 - cut), Vector2(x0, y0 + cut),
		])
		RenderingServer.canvas_item_add_polygon(to_canvas_item, poly, PackedColorArray([base_top]))

		# Lower lacquer depth shade & subtle horizontal carved wood grain
		var mid_y := floorf(y0 + h * 0.52)
		var lo_poly := PackedVector2Array([
			Vector2(x0, mid_y), Vector2(x1, mid_y),
			Vector2(x1, y1 - cut), Vector2(x1 - cut, y1),
			Vector2(x0 + cut, y1), Vector2(x0, y1 - cut),
		])
		RenderingServer.canvas_item_add_polygon(to_canvas_item, lo_poly, PackedColorArray([base_bot]))
		for g_idx in 3:
			var gy := floorf(y0 + 7.0 + float(g_idx) * ((h - 14.0) / 2.2))
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x0 + 12.0, gy, maxf(8.0, w - 24.0), 1.0), Color(0.18, 0.05, 0.03, 0.12))

		# Carved gilded inner scroll rule (top & bottom brass inlay bars, zero outer wireframe!)
		var brass := Color("f5d98e") if hovered else Color("d8b263")
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x0 + cut + 4.0, y0 + 2.0, w - (cut + 4.0) * 2.0, 1.5), Color(brass.r, brass.g, brass.b, 0.65 if not pressed else 0.30))
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x0 + cut + 4.0, y1 - 3.5, w - (cut + 4.0) * 2.0, 1.5), Color(0.24, 0.07, 0.04, 0.55))

		# Left & right decorative brass travel-pass cord eyelets & miniature gold studs (左右铜铆钉与系孔)
		var cy := floorf(y0 + h * 0.5)
		for side_x in [x0 + 14.0, x1 - 14.0]:
			# Tiny gilded diamond stud
			var dm := PackedVector2Array([
				Vector2(side_x, cy - 3.5), Vector2(side_x + 3.5, cy),
				Vector2(side_x, cy + 3.5), Vector2(side_x - 3.5, cy),
			])
			RenderingServer.canvas_item_add_polygon(to_canvas_item, dm, PackedColorArray([Color(brass.r, brass.g, brass.b, 0.88)]))
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(side_x - 1.0, cy - 1.0, 2.0, 2.0), Color("5c2015"))

		# Subtle warm sheen on top chamfer when resting/hovered; recessed top shadow on press
		if pressed:
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x0 + cut, y0, w - cut * 2.0, 2.0), Color(0.12, 0.03, 0.02, 0.45))
		else:
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x0 + cut, y0, w - cut * 2.0, 1.5), Color(1.0, 0.92, 0.74, 0.42 if hovered else 0.26))


func _style_journey_pass_button(button: Button) -> void:
	for pair in [["normal", "normal"], ["hover", "hover"], ["pressed", "pressed"], ["hover_pressed", "pressed"]]:
		var st := JourneyPassStyle.new()
		st.state = pair[1]
		st.content_margin_left = 28.0
		st.content_margin_right = 28.0
		st.content_margin_top = 7.0
		st.content_margin_bottom = 8.0
		button.add_theme_stylebox_override(pair[0], st)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	UI.Typography.apply(button, &"heading")
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("fdf3dc"))
	button.add_theme_color_override("font_hover_color", Color("fff9ea"))
	button.add_theme_color_override("font_focus_color", Color("fdf3dc"))
	button.add_theme_color_override("font_pressed_color", Color("ebd6ad"))
	button.add_theme_color_override("font_hover_pressed_color", Color("ebd6ad"))
	button.add_theme_color_override("font_outline_color", Color(0.22, 0.06, 0.03, 0.55))
	button.add_theme_constant_override("outline_size", 1)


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
	if receipt:
		_style_journey_pass_button(_ok_btn)
	else:
		_ok_btn.add_theme_constant_override("outline_size", 0)
		_style_seal_ok_button(_ok_btn, danger)

	# Switch cleanly between Full-Bleed Living Courtyard Mode (Offline Receipt) and Handmade Letter Mode (Standard)
	# Top-right × button is hidden on Offline Receipt — pure sky + Journey Pass CTA / Esc closes cleanly!
	_backdrop_host.visible = receipt
	_scene_window_spacer.visible = receipt
	_close_overlay.visible = false
	_header_row.visible = not receipt
	_footer_rule.visible = not receipt

	var sheet_style: StyleBoxFlat = _frame.get_theme_stylebox("panel")
	if sheet_style != null:
		if receipt:
			sheet_style.bg_color = Color("1f1712")
			sheet_style.set_corner_radius_all(3)
			sheet_style.content_margin_left = 0.0
			sheet_style.content_margin_right = 0.0
			sheet_style.content_margin_top = 0.0
			sheet_style.content_margin_bottom = 12.0
		else:
			sheet_style.bg_color = PAPER_BG
			sheet_style.set_corner_radius_all(4)
			sheet_style.content_margin_left = 26.0
			sheet_style.content_margin_right = 26.0
			sheet_style.content_margin_top = 20.0
			sheet_style.content_margin_bottom = 18.0

	if is_instance_valid(_actions_spacer):
		_actions_spacer.visible = not receipt

	if receipt:
		var scene_h := 162.0
		if is_instance_valid(_receipt) and _receipt.has_method("scene_crown_height"):
			scene_h = float(_receipt.scene_crown_height())
		_scene_window_spacer.custom_minimum_size = Vector2(0.0, scene_h)
		_body_margin.add_theme_constant_override("margin_left", 16)
		_body_margin.add_theme_constant_override("margin_right", 16)
		_body_margin.add_theme_constant_override("margin_top", 0)
		_body_margin.add_theme_constant_override("margin_bottom", 0)
		_footer_margin.add_theme_constant_override("margin_left", 24)
		_footer_margin.add_theme_constant_override("margin_right", 24)
		_footer_margin.add_theme_constant_override("margin_top", 2)
		_footer_margin.add_theme_constant_override("margin_bottom", 0)
		_root_col.add_theme_constant_override("separation", 4)
		_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_ok_btn.custom_minimum_size = Vector2(174, 38)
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
	WindowShadow.draw_elevation(_margin, r, 2.0 if _is_receipt else 4.0, 14.0, Vector2(0.0, 5.0), 0.28, 4.0, 0.20)


func _on_courtyard_window_input(event: InputEvent) -> void:
	if not _is_receipt or not is_instance_valid(_receipt) or _receipt.get("vignette") == null:
		return
	var vig: Control = _receipt.vignette
	if vig.has_method("handle_courtyard_input"):
		var global_pos := _scene_window_spacer.global_position
		var offset := global_pos - vig.global_position
		if vig.handle_courtyard_input(event, offset):
			_scene_window_spacer.accept_event()


func _draw_letter_surface() -> void:
	if not is_instance_valid(_frame):
		return
	var s := _frame.size
	if s.x < 24.0 or s.y < 24.0:
		return
	if _is_receipt:
		# Subtle sunlit top timber bevel along the full-bleed Edo courtyard diorama frame
		_frame.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.0), Color(0.95, 0.85, 0.66, 0.24))
		return
	# Authentic handmade washi fiber grain across the entire paper sheet
	UI.draw_washi_grain(_frame, Rect2(Vector2.ZERO, s), 0.24)
	_frame.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.96, 0.85))
	var brow_a := 0.82 if _brow_color == SEAL_RED else 0.52
	_frame.draw_rect(Rect2(1.0, 0.0, s.x - 2.0, 2.5), Color(_brow_color.r, _brow_color.g, _brow_color.b, brow_a))


func _draw_postcard_footer_flourish() -> void:
	if not _is_receipt or not is_instance_valid(_footer_margin) or not is_instance_valid(_ok_btn):
		return
	var s := _footer_margin.size
	var btn_w := maxf(_ok_btn.size.x, 148.0)
	var mid_y := floorf(s.y * 0.5)
	var gap := btn_w * 0.5 + 16.0
	var cx := s.x * 0.5
	var left_end := cx - gap
	var right_start := cx + gap
	# Warm gilded-cedar & vermilion brush flourishes over the dark hearth-lit foreground veranda
	if left_end > 36.0:
		_footer_margin.draw_rect(Rect2(24.0, mid_y, left_end - 24.0, 1.0), Color(0.86, 0.72, 0.48, 0.26))
		_footer_margin.draw_rect(Rect2(left_end - 3.0, mid_y - 1.0, 3.0, 3.0), Color(0.90, 0.44, 0.28, 0.62))
	if s.x - right_start > 36.0:
		_footer_margin.draw_rect(Rect2(right_start, mid_y, (s.x - 24.0) - right_start, 1.0), Color(0.86, 0.72, 0.48, 0.26))
		_footer_margin.draw_rect(Rect2(right_start, mid_y - 1.0, 3.0, 3.0), Color(0.90, 0.44, 0.28, 0.62))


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
	var fade_col := Color("1f1712") if _is_receipt else PAPER_BG
	for i in range(6):
		var frac := float(i + 1) / 6.0
		var y0 := s.y * (float(i) / 6.0)
		var h0 := ceilf(s.y / 6.0) + 0.5
		_scroll_fade.draw_rect(Rect2(0.0, y0, s.x, h0), Color(fade_col.r, fade_col.g, fade_col.b, frac * frac * 0.92))
