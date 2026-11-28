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
