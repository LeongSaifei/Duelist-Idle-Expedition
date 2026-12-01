extends SceneTree
## Shared typography regression. No model or player save is loaded.
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = UI.Typography
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const FONT_SIZE := 14

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)


func _run() -> void:
	var panel := Control.new()
	panel.theme = UI.create()
	root.add_child(panel)
	var sample := CopyFormat.join_meta(["按 Esc", "[[icon:gold]] 1,234,567", CopyFormat.level_with_cap(10, 10), "12 秒"])
	var button := Button.new()
	button.position = Vector2(32, 32)
	Typography.apply(button, &"body")
	panel.add_child(button)
	UI.set_copy(button, sample)
	var renderer: Control = button.get_meta(&"_level_copy")
	var mixed_size := Typography.text_size(Typography.BODY, sample, FONT_SIZE)
	var padding := button.get_theme_stylebox("normal").get_minimum_size()
	_check(button.custom_minimum_size.x >= ceilf(mixed_size.x + padding.x),
		"mixed copy reserves button width as soon as the caption is set")
	_check(renderer._layout.images.size() == 1 and button.text.contains("金币"),
		"the button draws its inline icon and retains the plain accessible caption")

	var rich := RichTextLabel.new()
	rich.position = Vector2(32, 90)
	rich.size = Vector2(560, 40)
	Typography.apply(rich, &"body")
	panel.add_child(rich)
	UI.set_copy(rich, sample)
	_check(absf(rich.get_content_width() - mixed_size.x) <= 1.0,
		"rich text, a native button and canvas text share the mixed width")
	_check(renderer._layout.paragraph.get_non_wrapped_size().is_equal_approx(mixed_size)
		and renderer._layout.baseline() > 0.0, "button and canvas share glyph height and baseline")

	var canvas := Control.new()
	canvas.position = Vector2(32, 145)
	canvas.size = Vector2(560, 60)
	canvas.draw.connect(func():
		Typography.draw_text(canvas, Typography.BODY, Vector2(0, 20), sample, FONT_SIZE, UI.INK)
		Typography.draw_bounded_text(canvas, Typography.BODY, Vector2(0, 45), sample,
			HORIZONTAL_ALIGNMENT_LEFT, mixed_size.x * 0.65, FONT_SIZE, UI.INK))
	panel.add_child(canvas)
	await _verify_wrapping(panel)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await _verify_button_states(button, renderer, mixed_size.x)
	panel.free()
	print("MIXED_COPY_LAYOUT: %d checks, %d failures" % [checks, failures])
	quit(failures)


func _verify_wrapping(panel: Control) -> void:
	var prefix := "前一项 Alpha"
	for group in ["[[icon:gold]] 1,234,567", "1,234,567 [[icon:gold]]", CopyFormat.level_with_cap(10, 10), "12 秒"]:
		var value := CopyFormat.meta(prefix, group)
		var width := maxf(Typography.text_width(Typography.BODY, prefix, FONT_SIZE),
			Typography.text_width(Typography.BODY, group, FONT_SIZE)) + Typography.field_gap(FONT_SIZE)
		var layout := Typography.CopyLayout.new()
		layout.rebuild(Typography.copy_runs(value, Typography.BODY, FONT_SIZE))
		layout.paragraph.width = width
		layout.paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		_check(layout.paragraph.get_line_count() == 2
			and layout.paragraph.get_line_range(0).y <= prefix.length() + 1,
			"the paragraph moves the entire group to the next line: " + group)
		var rich := RichTextLabel.new()
		rich.size = Vector2(width, 80)
		rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(rich, &"body")
		panel.add_child(rich)
		UI.set_copy(rich, value)
		_check(rich.get_line_count() == 2 and rich.get_line_range(0).y <= prefix.length() + 1,
			"rich text keeps the same group on one line: " + group)
		rich.free()

	var oversized := Typography.CopyLayout.new()
	oversized.rebuild(Typography.copy_runs("[[icon:gold]] 12,345,678,901", Typography.BODY, FONT_SIZE))
	oversized.paragraph.width = 42
	oversized.paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	_check(oversized.paragraph.get_line_count() > 1
		and oversized.paragraph.get_size().x <= oversized.paragraph.width,
		"a group wider than an entire line uses the adaptive wrap policy")
	oversized.paragraph.max_lines_visible = 1
	oversized.paragraph.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_check(oversized.visible_line_count() == 1 and oversized.paragraph.get_size().x <= oversized.paragraph.width,
		"the bounded canvas only draws objects on visible lines")

	var label := Label.new()
	label.position = Vector2(32, 220)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.size.x = 90
	Typography.apply(label, &"body")
	panel.add_child(label)
	UI.set_copy(label, "按 Esc 返回，新获得 1,234,567 金币。")
	var renderer: Control = label.get_meta(&"_level_copy")
	_check(renderer._layout.paragraph.get_line_count() > 1
		and label.custom_minimum_size.y >= renderer._layout.paragraph.get_size().y,
		"wrapped labels reserve their actual line height before drawing")
	var narrow_height := label.custom_minimum_size.y
	label.size.x = 420
	await process_frame
	await process_frame
	_check(label.custom_minimum_size.y < narrow_height, "label height shrinks when the lines fit again")


func _verify_button_states(button: Button, renderer: Control, text_width: float) -> void:
	root.grab_focus()
	var size_at_rest := button.size
	_check(button.get_draw_mode() == BaseButton.DRAW_NORMAL, "native sample starts in the normal state")
	var position := button.get_global_rect().get_center().round()
	for attempt in 8:
		root.warp_mouse(position)
		var motion := InputEventMouseMotion.new()
		motion.window_id = root.get_window_id()
		motion.position = position
		motion.global_position = position
		root.push_input(motion, true)
		await process_frame
		if button.get_draw_mode() == BaseButton.DRAW_HOVER:
			break
	_check(button.get_draw_mode() == BaseButton.DRAW_HOVER and button.size == size_at_rest
		and renderer._layout.paragraph.width >= text_width, "hover preserves the complete caption width")
	var press := InputEventMouseButton.new()
	press.window_id = root.get_window_id()
	press.position = position
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	await process_frame
	_check(button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		and button.size == size_at_rest and renderer._layout.paragraph.width >= text_width,
		"pressed state preserves the complete caption width")
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
	await process_frame
