extends RefCounted
## Shared readable CJK/Latin family; six semantic sizes, real weight variations.
const CAPTION = preload("res://assets/fonts/profiles/caption.tres")
const BODY = preload("res://assets/fonts/profiles/body.tres")
const ACTION = preload("res://assets/fonts/profiles/action.tres")
const SECTION = preload("res://assets/fonts/profiles/section.tres")
const HEADING = preload("res://assets/fonts/profiles/heading.tres")
const CJK_SERIF = preload("res://assets/fonts/runtime/title_cjk.tres")
const DISPLAY = preload("res://assets/fonts/profiles/display.tres")
const PLAQUE = preload("res://assets/fonts/profiles/plaque.tres")
const NUMERAL_SERIF = preload("res://assets/fonts/numerals/CrimsonPro-VF.ttf")
const Spacing = preload("res://scripts/contracts/copy_spacing.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const Icons = preload("res://scripts/views/shared/ui_icons.gd")
const ROLES := {
	&"caption": {"font": CAPTION, "size": 12, "line_spacing": 3},
	&"body": {"font": BODY, "size": 14, "line_spacing": 5},
	&"action": {"font": ACTION, "size": 15, "line_spacing": 4},
	&"section": {"font": SECTION, "size": 16, "line_spacing": 3},
	&"heading": {"font": HEADING, "size": 18, "line_spacing": 5},
	&"display": {"font": DISPLAY, "size": 24, "line_spacing": 3},
}

static var _level_tag_font: FontVariation
static var _level_number_font: FontVariation
static var _level_runs := RegEx.create_from_string(Spacing.LEVEL_PREFIX + "(\\d+)(" + CopyFormat.SEP_ARROW + "\\d+)?")
static var _icon_runs := RegEx.create_from_string(Glossary.COPY_ICON_PATTERN)


static func level_font(prefix := false) -> FontVariation:
	if _level_number_font == null:
		_level_number_font = FontVariation.new()
		_level_number_font.base_font = NUMERAL_SERIF
		_level_number_font.variation_opentype = {&"wght": 720}
		_level_number_font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
		# The heading arrow sits slightly above the lining figures' optical center.
		var arrow_font := FontVariation.new()
		arrow_font.base_font = CJK_SERIF
		arrow_font.baseline_offset = 0.055
		_level_number_font.fallbacks = [arrow_font]
		_level_tag_font = FontVariation.new()
		_level_tag_font.base_font = NUMERAL_SERIF
		_level_tag_font.variation_opentype = {&"wght": 600}
		_level_tag_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.14, 1.0), Vector2.ZERO)
	return _level_tag_font if prefix else _level_number_font


static func level_tag_size(number_size: int) -> int:
	return maxi(10, roundi(number_size * 11.0 / 16.0))


static func level_gap(number_size: int) -> int:
	var font := level_font(true)
	var gap := font.get_string_size(Spacing.GAP, HORIZONTAL_ALIGNMENT_LEFT, -1, level_tag_size(number_size)).x
	return maxi(3, roundi(gap))


static func level_width(value: int, number_size: int) -> float:
	return _level_tag_width(number_size) + level_gap(number_size) \
		+ level_font().get_string_size(str(maxi(0, value)), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x


static func draw_level(canvas: CanvasItem, baseline: Vector2, value: int, number_size: int, ink: Color) -> void:
	canvas.draw_string(level_font(true), baseline, Spacing.LEVEL_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, level_tag_size(number_size), ink)
	baseline.x += _level_tag_width(number_size) + level_gap(number_size)
	canvas.draw_string(level_font(), baseline, str(maxi(0, value)), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, ink)


static func _level_tag_width(number_size: int) -> float:
	return level_font(true).get_string_size(Spacing.LEVEL_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, level_tag_size(number_size)).x


static func has_levels(value: String) -> bool:
	return value.contains(Spacing.LEVEL_PREFIX)


static func text_width(font: Font, value: String, size: int) -> float:
	return draw_text(null, font, Vector2.ZERO, value, size, Color.WHITE)


static func icon_text_width(font: Font, value: String, size: int, icon: Texture2D) -> float:
	return text_width(font, value, size) + (size + 3.0 if icon != null else 0.0)


static func draw_icon_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color, icon: Texture2D) -> void:
	if icon != null:
		var top := (font.get_descent(size) - font.get_ascent(size) - size) * 0.5
		canvas.draw_texture(icon, (baseline + Vector2(0.0, top)).round())
		baseline.x += size + 3.0
	draw_text(canvas, font, baseline.round(), value, size, ink)


static func draw_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color) -> float:
	var pos := 0
	var offset := 0.0
	if has_levels(value):
		for level in _level_runs.search_all(value):
			offset += _draw_run(canvas, font, baseline + Vector2(offset, 0), value.substr(pos, level.get_start() - pos), size, ink)
			var number := int(level.get_string(1))
			if canvas != null:
				draw_level(canvas, baseline + Vector2(offset, 0), number, size, ink)
			offset += level_width(number, size)
			offset += _draw_run(canvas, level_font(), baseline + Vector2(offset, 0), level.get_string(2), size, ink)
			pos = level.get_end()
	return offset + _draw_run(canvas, font, baseline + Vector2(offset, 0), value.substr(pos), size, ink)


static func _draw_run(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color) -> float:
	if value.is_empty():
		return 0.0
	if canvas != null:
		canvas.draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	return font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func shape_level_copy(paragraph: TextParagraph, value: String, font: Font, size: int) -> void:
	for run in _copy_runs(value, font, size):
		if run[0] is int:
			paragraph.add_object(run[1], Vector2(float(run[0]), 0.0), INLINE_ALIGNMENT_CENTER)
		elif not String(run[0]).is_empty():
			paragraph.add_string(run[0], run[1], run[2])


static func _copy_runs(value: String, font: Font, size: int) -> Array[Array]:
	var runs: Array[Array] = []
	var pos := 0
	for level in _level_runs.search_all(value):
		runs.append([value.substr(pos, level.get_start() - pos), font, size])
		runs.append([Spacing.LEVEL_TAG, level_font(true), level_tag_size(size)])
		runs.append([level_gap(size), level.get_start()])
		runs.append([level.get_string(1) + level.get_string(2), level_font(), size])
		pos = level.get_end()
	runs.append([value.substr(pos), font, size])
	return runs


static func _add_level_runs(label: RichTextLabel, value: String) -> void:
	if not has_levels(value):
		label.add_text(value)
		return
	var size := label.get_theme_font_size("normal_font_size")
	var pos := 0
	for level in _level_runs.search_all(value):
		label.add_text(value.substr(pos, level.get_start() - pos))
		label.push_font(level_font(true), level_tag_size(size))
		label.add_text(Spacing.LEVEL_TAG + Spacing.GAP)
		label.pop()
		label.push_font(level_font(), size)
		label.add_text(level.get_string(1) + level.get_string(2))
		label.pop()
		pos = level.get_end()
	label.add_text(value.substr(pos))


static func add_copy_runs(label: RichTextLabel, value: String, surface: StringName = &"light") -> void:
	if not value.contains("[[icon:"):
		_add_level_runs(label, value)
		return
	var size := label.get_theme_font_size("normal_font_size")
	var index := 0
	for token in _icon_runs.search_all(value):
		_add_level_runs(label, value.substr(index, token.get_start() - index))
		var id := token.get_string(1)
		var alt := Glossary.icon_alt(id, token.get_string(2))
		var texture := Icons.text_texture(id, size, surface)
		if texture == null:
			label.add_text(alt if not alt.is_empty() else token.get_string())
		else:
			label.add_image(texture, size, size, Color.WHITE, INLINE_ALIGNMENT_CENTER,
				Rect2(), null, false, "", RichTextLabel.IMAGE_UNIT_PIXEL, RichTextLabel.IMAGE_UNIT_PIXEL, alt)
		index = token.get_end()
	_add_level_runs(label, value.substr(index))


static func set_rich_copy(label: RichTextLabel, value: String) -> void:
	if not label.has_meta("ui_rich_copy"):
		label.theme_changed.connect(_sync_rich_copy.bind(label))
	label.set_meta("ui_rich_copy", Glossary.resolve_copy(value, true))
	_sync_rich_copy(label)


static func _sync_rich_copy(label: RichTextLabel) -> void:
	label.clear()
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_copy_runs(label, label.get_meta("ui_rich_copy"),
		StringName(label.get_meta("ui_icon_surface", &"light")))


## Bind a paragraph-wide font and the nearest registered artwork to an icon next to a label.
static func bind_icon_row(row: HBoxContainer) -> void:
	if row.has_meta("ui_text_icon_row"):
		return
	row.set_meta("ui_text_icon_row", true)
	row.sort_children.connect(_sync_icon_row.bind(row))
	_sync_icon_row.call_deferred(row)


static func _sync_icon_row(row: Variant) -> void:
	if not is_instance_valid(row):
		return
	var children: Array[Node] = row.get_children()
	for index in children.size():
		var icon := children[index] as TextureRect
		if icon == null or icon.texture == null:
			continue
		var label := children[index + 1] as Label if index + 1 < children.size() else null
		if label == null and index > 0:
			label = children[index - 1] as Label
		if label != null:
			fit_label_icon(icon, label)


static func fit_label_icon(icon: TextureRect, label: Label) -> void:
	var size := label.label_settings.font_size if label.label_settings != null else label.get_theme_font_size("font_size")
	var extent := Vector2.ONE * size
	if not _fit_control_icon(icon, &"texture", size):
		return
	icon.custom_minimum_size = extent
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED


static func fit_input_icon(input: Variant) -> void:
	if is_instance_valid(input) and _fit_control_icon(input, &"right_icon", input.get_theme_font_size("font_size")):
		input.icon_expand_mode = LineEdit.EXPAND_MODE_ORIGINAL_SIZE


static func _fit_control_icon(control: Control, property: StringName, size: int) -> bool:
	var current: Texture2D = control.get(property)
	var id := Icons.id_of(current)
	if id.is_empty():
		return false
	var variant := Icons.variant_of(current)
	if control.get_meta("ui_icon_text_sized", false) and current.get_size() == Vector2.ONE * size:
		return true
	var surface := StringName(control.get_meta("ui_icon_surface", current.get_meta("icon_surface", &"light")))
	var texture := Icons.text_texture(id, size, surface, variant)
	if texture == null:
		return false
	control.set_meta("ui_icon_id", id)
	control.set_meta("ui_icon_variant", variant)
	control.set_meta("ui_icon_size", size)
	control.set_meta("ui_icon_text_sized", true)
	control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var player = control.get_meta("ui_icon_player") if control.has_meta("ui_icon_player") else null
	var symbol := Icons.symbol_of(texture)
	if player != null and not symbol.is_empty():
		player.set_symbol(symbol, surface, size, true)
	else:
		control.set(property, texture)
	return true


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_level_tag_font = null
	_level_number_font = null


static func apply(control: Control, role: StringName, size_px := 0) -> void:
	var spec: Dictionary = ROLES[role]
	var size := size_px if size_px > 0 else int(spec.size)
	if control is RichTextLabel:
		control.add_theme_font_override("normal_font", spec.font)
		control.add_theme_font_size_override("normal_font_size", size)
		control.add_theme_constant_override("line_separation", spec.line_spacing)
		return
	control.add_theme_font_override("font", spec.font)
	control.add_theme_font_size_override("font_size", size)
	if control is Label:
		control.add_theme_constant_override("line_spacing", spec.line_spacing)

## Compatibility for the legacy drawing view: keep every requested size on-grid.
static func role_for_size(requested: int) -> StringName:
	if requested <= 12:
		return &"caption"
	if requested <= 14:
		return &"body"
	if requested == 15:
		return &"action"
	if requested == 16:
		return &"section"
	if requested <= 20:
		return &"heading"
	return &"display"

## Draw a compact caption without letting a wide item name overlap its neighbors.
static func draw_centered_caption(canvas: CanvasItem, baseline: Vector2, max_width: float, font: Font, value: String, font_size: int, ink: Color) -> void:
	var width := text_width(font, value, font_size)
	if width > max_width:
		var low := 0
		var high := value.length()
		while low < high:
			var middle := (low + high + 1) >> 1
			var candidate := value.left(middle) + "…"
			if text_width(font, candidate, font_size) <= max_width:
				low = middle
			else:
				high = middle - 1
		value = value.left(low) + "…"
		width = text_width(font, value, font_size)
	draw_text(canvas, font, baseline - Vector2(width * 0.5, 0.0), value, font_size, ink)
