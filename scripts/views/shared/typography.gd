extends RefCounted
## Shared readable CJK/Latin family; six semantic sizes, real weight variations.
const CAPTION = preload("res://assets/fonts/profiles/caption.tres")
const BODY = preload("res://assets/fonts/profiles/body.tres")
const ACTION = preload("res://assets/fonts/profiles/action.tres")
const SECTION = preload("res://assets/fonts/profiles/section.tres")
const HEADING = preload("res://assets/fonts/profiles/heading.tres")
const CJK_SERIF = preload("res://assets/fonts/runtime/noto_serif_sc_550.tres")
const DISPLAY = preload("res://assets/fonts/profiles/display.tres")
const PLAQUE = preload("res://assets/fonts/profiles/plaque.tres")
const NUMERAL_SERIF = preload("res://assets/fonts/numerals/CrimsonPro-VF.ttf")
const ROLES := {
	&"caption": {"font": CAPTION, "size": 12, "line_spacing": 3},
	&"body": {"font": BODY, "size": 14, "line_spacing": 5},
	&"action": {"font": ACTION, "size": 15, "line_spacing": 4},
	&"section": {"font": SECTION, "size": 16, "line_spacing": 3},
	&"heading": {"font": HEADING, "size": 18, "line_spacing": 5},
	&"display": {"font": DISPLAY, "size": 24, "line_spacing": 3},
}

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
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width > max_width:
		var low := 0
		var high := value.length()
		while low < high:
			var middle := (low + high + 1) >> 1
			var candidate := value.left(middle) + "…"
			if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
				low = middle
			else:
				high = middle - 1
		value = value.left(low) + "…"
		width = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(font, baseline - Vector2(width * 0.5, 0.0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
