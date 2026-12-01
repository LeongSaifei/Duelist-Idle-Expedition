extends VBoxContainer

const UI = preload("res://scripts/views/shared/ui_theme.gd")
## Detail facts use a five-column grid followed by full-width explanatory rows.

const Typography = preload("res://scripts/views/shared/typography.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")

const RULE_COLOR := Color(0.42, 0.34, 0.24, 0.19)
const FACT_INK := Color("493c30")
const STORY_INK := Color("5e5142")
const ROW_GAP := 19

var _layout: Array = []


func set_facts(facts: Array, notes: Array = []) -> void:
	var layout := [facts, notes]
	if _layout == layout:
		return
	_layout = layout.duplicate(true)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	visible = not facts.is_empty() or not notes.is_empty()
	if not visible:
		return
	add_theme_constant_override("separation", 9)
	if not facts.is_empty():
		var grid := GridContainer.new()
		grid.name = "FactGrid"
		grid.columns = mini(5, facts.size())
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", ROW_GAP)
		grid.draw.connect(_draw_grid_rules.bind(grid))
		grid.sort_children.connect(grid.queue_redraw)
		add_child(grid)
		for fact: Array in facts:
			grid.add_child(_cell(fact))
	for note: Array in notes:
		if get_child_count() > 0:
			add_child(_rule())
		add_child(_cell(note))
	var bottom_rule := _rule()
	bottom_rule.name = "BottomRule"
	add_child(bottom_rule)


static func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = RULE_COLOR
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


static func _draw_grid_rules(grid: GridContainer) -> void:
	for index in range(grid.columns, grid.get_child_count(), grid.columns):
		var next_row := grid.get_child(index) as Control
		var gap_center := floorf(next_row.position.y - ROW_GAP * 0.5)
		grid.draw_rect(Rect2(0, gap_center, grid.size.x, 1), RULE_COLOR)


static func _cell(fact: Array) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.name = "Fact_" + String(fact[0])
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 4)
	var key := Label.new()
	key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(key, &"caption")
	key.add_theme_constant_override("line_spacing", 4)
	key.add_theme_color_override("font_color", Color("766956"))
	UI.set_copy(key, String(fact[1]))
	cell.add_child(key)
	var value := String(fact[2])
	if value.contains("[[icon:") or Typography.has_levels(value):
		var label := ResourceText.description_label(value, FACT_INK, 14)
		label.name = "Value"
		cell.add_child(label)
	else:
		var label := Label.new()
		label.name = "Value"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(label, &"body")
		label.add_theme_color_override("font_color", FACT_INK)
		UI.set_copy(label, value)
		cell.add_child(label)
	return cell


static func style_story(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(label, &"body")
	label.add_theme_constant_override("line_spacing", 7)
	label.add_theme_color_override("font_color", STORY_INK)


static func scroll_body(page: Control) -> VBoxContainer:
	var scroll := preload("res://scripts/views/shared/overlay_scroll_container.gd").new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 24)
	scroll.add_child(pad)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	pad.add_child(content)
	return content


## Shared colophon cross-volume ink link (optional 18x18 registered pixel icon).
static func create_colophon_link(
	label_text: String,
	node_name: String,
	apply_skin_fn: Callable,
	cb: Callable,
	icon_tex: Texture2D = null,
	accent := Color("6f5b46")
) -> Control:
	var btn := Button.new()
	btn.name = node_name
	UI.set_copy(btn, label_text)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(btn, &"caption")
	btn.add_theme_font_size_override("font_size", 11)
	if apply_skin_fn.is_valid():
		apply_skin_fn.call(btn, true)
	btn.add_theme_color_override("font_color", accent)
	btn.add_theme_color_override("font_hover_color", UI.SEAL)
	btn.pressed.connect(cb)
	if icon_tex == null:
		return btn
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	row.add_child(btn)
	return row


## Shared colophon non-interactive icon + caption badge (e.g. keepsake preview).
static func create_colophon_badge(
	label_text: String,
	icon_tex: Texture2D = null,
	dimmed := false
) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon_tex != null:
		var ic := TextureRect.new()
		ic.texture = icon_tex
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.custom_minimum_size = Vector2(18, 18)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.modulate = Color(0.55, 0.48, 0.38, 0.62) if dimmed else Color.WHITE
		row.add_child(ic)
	var lbl := Label.new()
	UI.set_copy(lbl, label_text)
	Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("988a75") if dimmed else Color("6f5b46"))
	row.add_child(lbl)
	return row
