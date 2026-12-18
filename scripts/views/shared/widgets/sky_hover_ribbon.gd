class_name SkyHoverRibbon
extends PanelContainer
## Reusable boxless sky-ink 2nd-row hover-unfurl extension strip.
## Blends directly over a deepening sky canopy gradient (zero detached dark floating pill),
## with diagonal hover-bridge hit testing, right-aligned clamping, and reduced-motion-safe reveal.

const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const ACTION_HEIGHT := 24
const ACTION_PADDING := 7
const ACTION_GAP := 3
const FONT_SIZE := 11

var row: HBoxContainer
var row_y := 28.0
var row_height := 26.0
var min_width := 144.0
var edge_margin := 8.0
var hover_pad := 6.0


func configure(ribbon_name: String, p_row_y := 28.0, p_row_height := 26.0, p_min_width := 144.0, separation := 4) -> void:
	name = ribbon_name
	row_y = p_row_y
	row_height = p_row_height
	min_width = p_min_width
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var empty_sb := StyleBoxEmpty.new()
	empty_sb.content_margin_left = 2.0
	empty_sb.content_margin_right = 2.0
	empty_sb.content_margin_top = 0.0
	empty_sb.content_margin_bottom = 0.0
	add_theme_stylebox_override("panel", empty_sb)
	if row == null:
		row = HBoxContainer.new()
		row.name = "Row"
		add_child(row)
	row.add_theme_constant_override("separation", separation)


func arrange_in(container_width: float, anchor_right: float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var w := maxf(min_width, ceilf(get_combined_minimum_size().x))
	var x := clampf(anchor_right - w, edge_margin, maxf(edge_margin, container_width - w - edge_margin))
	position = Vector2(roundf(x), row_y)
	size = Vector2(w, row_height)

func add_action(button: Button) -> void:
	if row.get_child_count() > 0:
		row.add_child(make_hairline())
	row.add_child(button)


func contains_hover_bridge(point: Vector2, trigger_rect: Rect2) -> bool:
	if not visible:
		return false
	var r1 := trigger_rect.grow(hover_pad)
	var r2 := Rect2(position, size).grow(hover_pad)
	var bridge := r1.merge(r2)
	return r1.has_point(point) or r2.has_point(point) or bridge.has_point(point)


func contains_direct_hit(point: Vector2, trigger_rect: Rect2) -> bool:
	if not visible:
		return false
	return Rect2(position, size).has_point(point) or trigger_rect.has_point(point)


func reveal(existing_tween: Tween = null) -> Tween:
	if existing_tween != null:
		existing_tween.kill()
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless" or not is_inside_tree():
		position.y = row_y
		modulate = Color.WHITE
		return null
	position.y = row_y - 4.0
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := TweenSlots.restart_tween(self, &"entrance").set_parallel(true)
	tw.tween_property(self, "position:y", row_y, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_SINE)
	return tw


## Safe cursor shape setter that avoids Godot's affine_invert `det == 0` engine error on 1×1 boot viewports.
static func set_cursor_safe(ctrl: Control, shape: Control.CursorShape) -> void:
	if ctrl == null or ctrl.mouse_default_cursor_shape == shape:
		return
	if ctrl.is_inside_tree():
		var det := ctrl.get_global_transform_with_canvas().determinant()
		if is_zero_approx(det):
			return
	ctrl.mouse_default_cursor_shape = shape


static func make_hairline(height := 10, container_height := 24) -> Control:
	return UI.sky_hairline(height, container_height, Color(0.96, 0.92, 0.84, 0.26))


static func make_action_button(
	title: String,
	danger: bool,
	action: Callable,
	on_enter: Callable = Callable(),
	on_exit: Callable = Callable(),
	content: HBoxContainer = null
) -> Button:
	var btn := Button.new()
	UI.set_copy(btn, title)
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size.y = ACTION_HEIGHT
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var norm := StyleBoxEmpty.new()
	norm.content_margin_left = ACTION_PADDING
	norm.content_margin_right = ACTION_PADDING
	var hov := UI.sky_slip(
		Color(0.74, 0.26, 0.18, 0.36) if danger else Color(0.07, 0.065, 0.06, 0.36),
		Color(1.0, 0.96, 0.88, 0.20),
		4,
		ACTION_PADDING
	)
	var prs := UI.sky_slip(
		Color(0.62, 0.20, 0.14, 0.50) if danger else Color(0.05, 0.045, 0.04, 0.50),
		Color(1.0, 0.96, 0.88, 0.24),
		4,
		ACTION_PADDING
	)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", UI.ornament("00000000", "d9a95c", 2, "focus"))
	style_caption(btn, Color("f4b6a6") if danger else UI.SKY_INK)
	btn.add_theme_color_override("font_hover_color", Color("ffd8ce") if danger else UI.SKY_INK_HOVER)
	btn.add_theme_color_override("font_pressed_color", Color("ffe7b5"))
	if on_enter.is_valid():
		btn.mouse_entered.connect(on_enter)
	if on_exit.is_valid():
		btn.mouse_exited.connect(on_exit)
	if action.is_valid():
		btn.pressed.connect(action)
	if content != null:
		btn.add_child(content)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", UI.Typography.inline_gap(FONT_SIZE))
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = ACTION_PADDING
		content.offset_right = -ACTION_PADDING
		var fit := func(): btn.custom_minimum_size.x = content.get_combined_minimum_size().x + ACTION_PADDING * 2
		content.minimum_size_changed.connect(fit)
		fit.call()
	return btn


static func style_caption(control: Control, ink := UI.SKY_INK) -> void:
	UI.Typography.apply(control, &"caption")
	UI.apply_sky_ink(control, ink, FONT_SIZE, 0.62, 0.90)
