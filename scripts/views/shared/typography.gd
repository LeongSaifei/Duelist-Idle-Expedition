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


static func add_level_runs(label: RichTextLabel, value: String, markup := false) -> void:
	var plain := label.append_text if markup else label.add_text
	if not has_levels(value):
		plain.call(value)
		return
	var size := label.get_theme_font_size("normal_font_size")
	var pos := 0
	for level in _level_runs.search_all(value):
		plain.call(value.substr(pos, level.get_start() - pos))
		label.push_font(level_font(true), level_tag_size(size))
		label.add_text(Spacing.LEVEL_TAG + Spacing.GAP)
		label.pop()
		label.push_font(level_font(), size)
		label.add_text(level.get_string(1) + level.get_string(2))
		label.pop()
		pos = level.get_end()
	plain.call(value.substr(pos))


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_level_tag_font = null
	_level_number_font = null


static func apply(control: Control, role: StringName) -> void:
	var spec: Dictionary = ROLES[role]
	control.add_theme_font_override("font", spec.font)
	control.add_theme_font_size_override("font_size", spec.size)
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
