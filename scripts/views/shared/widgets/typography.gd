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
const Icons = preload("res://scripts/views/shared/icons/ui_icons.gd")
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
static var _level_runs: RegEx
static var _icon_runs: RegEx
static var _space_runs: RegEx
# Compact amounts and inscription names keep their suffixes attached.
const MIXED_BOUNDARY_PATTERN := (
	"(?<=[\\p{sc=Han}\\p{sc=Hiragana}\\p{sc=Katakana}])(?=[\\p{sc=Latin}0-9]|[+−×][0-9])"
	+ "|(?<=[\\p{sc=Latin}0-9%％])(?=[\\p{sc=Han}\\p{sc=Hiragana}\\p{sc=Katakana}])"
	+ "|(?<=\\p{sc=Latin})(?=[0-9])|(?<=[0-9])(?=\\p{sc=Latin})(?![KkMBTPE](?![\\p{sc=Latin}0-9]))")
static var _mixed_boundaries: RegEx
static var _inscription_suffix: RegEx
static var _inline_before: RegEx
static var _inline_after: RegEx
static var _spacing_fonts: Dictionary[int, FontFile] = {}
const KEEP_TOGETHER := "\u2060"
const MAX_CANVAS_LAYOUTS := 192
static var _canvas_layouts := {}
static var _duration: RegEx
const AMOUNT := "[+−-]?[0-9][0-9,.]*(?:[KkMBTPE%％](?![A-Za-z0-9]))?"
static var _amount_before: RegEx
static var _amount_after: RegEx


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


static func inline_gap(size: int) -> int:
	return Spacing.inline_gap(size)


static func field_gap(size: int) -> int:
	return Spacing.field_gap(size)


static func level_gap(number_size: int) -> int:
	return inline_gap(number_size)


static func _spacing_font(size: int, level_space := false) -> FontFile:
	var key := -size if level_space else size
	if not _spacing_fonts.has(key):
		var font := FontFile.new()
		# Transparent bitmap glyph advances carry precise, breakable spaces in Godot text runs.
		for space in [" ", Spacing.GAP]:
			var width := inline_gap(size) if space == " " or level_space else field_gap(size)
			var glyph: int = space.unicode_at(0)
			font.set_glyph_advance(0, size, glyph, Vector2(width, 0))
			font.set_glyph_size(0, Vector2i(size, 0), glyph, Vector2.ZERO)
		_spacing_fonts[key] = font
	return _spacing_fonts[key]


class CopyLayout extends RefCounted:
	var paragraph := TextParagraph.new()
	var images: Dictionary[int, Texture2D] = {}
	var names: Dictionary[int, String] = {}
	var icon_bounds: Dictionary[int, Rect2] = {}

	func rebuild(runs: Array[Array]) -> void:
		paragraph.clear()
		images.clear()
		names.clear()
		icon_bounds.clear()
		for run in runs:
			if run[0] is Texture2D:
				var object_id := images.size()
				paragraph.add_object(object_id, run[2], INLINE_ALIGNMENT_CENTER)
				images[object_id] = run[0]
				if run[1] is String and Glossary.RESOURCES.values().has(run[1]):
					names[object_id] = run[1]
			else:
				paragraph.add_string(run[0], run[1], run[2])

	func baseline() -> float:
		return paragraph.get_line_ascent(0) if paragraph.get_line_count() > 0 else 0.0

	func visible_line_count() -> int:
		var limit := paragraph.max_lines_visible
		return mini(paragraph.get_line_count(), limit) if limit > 0 else paragraph.get_line_count()

	func draw(canvas: CanvasItem, origin: Vector2, ink: Color) -> void:
		paragraph.draw(canvas.get_canvas_item(), origin, ink)
		if images.is_empty():
			return
		for line in visible_line_count():
			for object_id: int in paragraph.get_line_objects(line):
				var rect := paragraph.get_line_object_rect(line, object_id)
				if paragraph.width > 0 and rect.end.x > paragraph.width:
					continue
				rect.position += origin
				if names.has(object_id):
					icon_bounds[object_id] = rect
				canvas.draw_texture_rect(images[object_id], rect, false)


static func level_width(value: int, number_size: int) -> float:
	return text_width(level_font(), CopyFormat.level(value), number_size)


static func draw_level(canvas: CanvasItem, baseline: Vector2, value: int, number_size: int, ink: Color) -> void:
	draw_text(canvas, level_font(), baseline, CopyFormat.level(value), number_size, ink)


static func has_levels(value: String) -> bool:
	return value.contains(Spacing.LEVEL_PREFIX)


static func text_width(font: Font, value: String, size: int) -> float:
	return text_size(font, value, size).x


static func text_size(font: Font, value: String, size: int) -> Vector2:
	return _canvas_layout(font, value, size).paragraph.get_size()


static func icon_text_width(font: Font, value: String, size: int, icon: Texture2D) -> float:
	return _canvas_layout(font, value, size, icon).paragraph.get_size().x


static func draw_icon_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color, icon: Texture2D) -> void:
	var layout := _canvas_layout(font, value, size, icon)
	layout.draw(canvas, baseline - Vector2(0, layout.baseline()), ink)


static func draw_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color) -> float:
	var layout := _canvas_layout(font, value, size)
	if canvas != null:
		layout.draw(canvas, baseline - Vector2(0, layout.baseline()), ink)
	return layout.paragraph.get_size().x


static func _canvas_layout(font: Font, value: String, size: int, icon: Texture2D = null,
		width := -1.0, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> CopyLayout:
	var key := [font, value, size, icon, width, alignment]
	if _canvas_layouts.has(key):
		return _canvas_layouts[key]
	var layout := CopyLayout.new()
	var runs := copy_runs(value, font, size)
	if icon != null:
		runs.push_front([" ", _spacing_font(size), size])
		runs.push_front([icon, "", icon.get_size()])
	layout.rebuild(runs)
	layout.paragraph.width = width
	layout.paragraph.alignment = alignment
	if width > 0.0:
		layout.paragraph.max_lines_visible = 1
		layout.paragraph.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _canvas_layouts.size() == MAX_CANVAS_LAYOUTS:
		_canvas_layouts.erase(_canvas_layouts.keys()[0])
	_canvas_layouts[key] = layout
	return layout


static func needs_copy_layout(value: String) -> bool:
	return value.contains("[[icon:") or value.contains(" ") or value.contains("\t") or value.contains(Spacing.GAP) or _boundary_pattern().search(value) != null


static func _boundary_pattern() -> RegEx:
	if _mixed_boundaries == null:
		_mixed_boundaries = RegEx.create_from_string(MIXED_BOUNDARY_PATTERN)
	return _mixed_boundaries


## Native item lists accept plain text only. Use typographic spaces for both boundaries.
static func native_item_copy(value: String) -> String:
	var resolved := Glossary.resolve_copy(value)
	var normalized := _normalize_boundaries(resolved).replace(Spacing.LEVEL_PREFIX, Spacing.LEVEL_TAG + " ")
	return normalized.replace(" ", "\u2005").replace(Spacing.GAP, "\u2002")


static func shape_copy(paragraph: TextParagraph, value: String, font: Font, size: int) -> void:
	var layout := CopyLayout.new()
	layout.paragraph = paragraph
	layout.rebuild(copy_runs(value, font, size))


static func _prepare_copy_patterns() -> void:
	if _duration != null:
		return
	_level_runs = RegEx.create_from_string(Spacing.LEVEL_PREFIX + "(\\d+)(/\\d+|" + CopyFormat.SEP_ARROW + "\\d+)?")
	_icon_runs = RegEx.create_from_string(Glossary.COPY_ICON_PATTERN)
	_space_runs = RegEx.create_from_string("[ \t" + Spacing.GAP + "]+")
	_inscription_suffix = RegEx.create_from_string(GameText.interface("typography.regex.inscription_suffix"))
	_inline_before = RegEx.create_from_string("[\\p{L}\\p{N}%％]\\z")
	_inline_after = RegEx.create_from_string("\\A[\\p{L}\\p{N}+−×]")
	_duration = RegEx.create_from_string(GameText.interface("typography.regex.duration_unit"))
	_amount_before = RegEx.create_from_string(AMOUNT + "[ \t]*\\z")
	_amount_after = RegEx.create_from_string("\\A[ \t]*" + AMOUNT)


static func _normalize_boundaries(value: String) -> String:
	_prepare_copy_patterns()
	return _inscription_suffix.sub(_boundary_pattern().sub(value, " ", true), "$1$2", true)


static func _append_text_runs(runs: Array[Array], value: String, font: Font, size: int) -> void:
	var normalized := _duration.sub(_normalize_boundaries(value), "$1" + KEEP_TOGETHER + " " + KEEP_TOGETHER + "$2", true)
	var start := 0
	for gap in _space_runs.search_all(normalized):
		if gap.get_start() > start:
			runs.append([normalized.substr(start, gap.get_start() - start), font, size])
		var space := Spacing.GAP if gap.get_string().contains(Spacing.GAP) else " "
		runs.append([space, _spacing_font(size), size])
		start = gap.get_end()
	if start < normalized.length():
		runs.append([normalized.substr(start), font, size])


static func _append_level_runs(runs: Array[Array], value: String, font: Font, size: int) -> void:
	var pos := 0
	if has_levels(value):
		for level in _level_runs.search_all(value):
			var before := value.substr(pos, level.get_start() - pos)
			if pos > 0 and _inline_after.search(before) != null:
				before = " " + before
			if _inline_before.search(before) != null or (pos > 0 and before.is_empty()):
				before += " "
			_append_text_runs(runs, before, font, size)
			runs.append([Spacing.LEVEL_TAG + KEEP_TOGETHER, level_font(true), level_tag_size(size)])
			runs.append([Spacing.GAP, _spacing_font(size, true), size])
			var number := level.get_string(1) + level.get_string(2)
			number = number.replace("/", KEEP_TOGETHER + "/" + KEEP_TOGETHER)
			number = number.replace(" ", KEEP_TOGETHER + " " + KEEP_TOGETHER)
			_append_text_runs(runs, KEEP_TOGETHER + number, level_font(), size)
			pos = level.get_end()
	var trailing := value.substr(pos)
	if pos > 0 and _inline_after.search(trailing) != null:
		trailing = " " + trailing
	_append_text_runs(runs, trailing, font, size)


static func copy_runs(value: String, font: Font, size: int, surface: StringName = &"light", joins_next := false) -> Array[Array]:
	_prepare_copy_patterns()
	var runs: Array[Array] = []
	var index := 0
	if value.contains("[[icon:"):
		for token in _icon_runs.search_all(value):
			var before := value.substr(index, token.get_start() - index)
			var amount := _amount_before.search(before)
			if amount != null:
				var digits := amount.get_string().strip_edges()
				before = before.substr(0, amount.get_start()) + digits + KEEP_TOGETHER + " " + KEEP_TOGETHER
			elif _inline_before.search(before) != null or (before.is_empty() and index > 0):
				before += " "
			_append_level_runs(runs, before, font, size)
			var id := token.get_string(1)
			var alt := Glossary.icon_alt(id, token.get_string(2))
			var texture := Icons.text_texture(id, size, surface)
			if texture == null:
				_append_level_runs(runs, alt if not alt.is_empty() else token.get_string(), font, size)
			else:
				runs.append([texture, alt, Vector2(size, size)])
			index = token.get_end()
			var after := value.substr(index)
			if _amount_after.search(after) != null:
				index += after.length() - after.lstrip(" \t").length()
				_append_text_runs(runs, KEEP_TOGETHER + " " + KEEP_TOGETHER, font, size)
			elif joins_next:
				var name := after.strip_edges()
				var gap := KEEP_TOGETHER + " " + KEEP_TOGETHER
				_append_text_runs(runs, gap if name.is_empty() else gap + name + gap, font, size)
				index = value.length()
			elif _inline_after.search(after) != null:
				_append_text_runs(runs, " ", font, size)
	_append_level_runs(runs, value.substr(index), font, size)
	return runs


static func add_copy_runs(label: RichTextLabel, value: String, surface: StringName = &"light", joins_next := false) -> void:
	var font := label.get_theme_font("normal_font")
	var size := label.get_theme_font_size("normal_font_size")
	for run in copy_runs(value, font, size, surface, joins_next):
		if run[0] is Texture2D:
			var hint := String(run[1]) if Glossary.RESOURCES.values().has(run[1]) else ""
			if not hint.is_empty() and label.mouse_filter == Control.MOUSE_FILTER_IGNORE and label.name != &"InlineResourceTooltip":
				label.mouse_filter = Control.MOUSE_FILTER_PASS
			label.add_image(run[0], size, size, Color.WHITE, INLINE_ALIGNMENT_CENTER,
				Rect2(), null, false, hint, RichTextLabel.IMAGE_UNIT_PIXEL, RichTextLabel.IMAGE_UNIT_PIXEL, run[1])
		elif run[1] == font:
			label.add_text(run[0])
		else:
			label.push_font(run[1], run[2])
			label.add_text(run[0])
			label.pop()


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
			if children.size() == 2:
				var size := label.label_settings.font_size if label.label_settings != null else label.get_theme_font_size("font_size")
				var gap := inline_gap(size)
				if row.get_theme_constant("separation") != gap:
					row.add_theme_constant_override("separation", gap)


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
	_spacing_fonts.clear()
	_canvas_layouts.clear()


static func apply(control: Control, role: StringName, size_px := 0) -> void:
	var spec: Dictionary = ROLES[role]
	var size := size_px if size_px > 0 else int(spec.size)
	if control is RichTextLabel:
		control.add_theme_font_override("normal_font", spec.font)
		control.add_theme_font_size_override("normal_font_size", size)
		var line_sep: int = 0 if control.autowrap_mode == TextServer.AUTOWRAP_OFF else int(spec.line_spacing)
		control.add_theme_constant_override("line_separation", line_sep)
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
	draw_bounded_text(canvas, font, baseline - Vector2(max_width * 0.5, 0.0), value, HORIZONTAL_ALIGNMENT_CENTER, max_width, font_size, ink)


static func draw_bounded_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String,
		alignment: HorizontalAlignment, max_width: float, font_size: int, ink: Color) -> void:
	if max_width <= 0.0:
		return
	var layout := _canvas_layout(font, value, font_size, null, max_width, alignment)
	layout.draw(canvas, baseline - Vector2(0, layout.baseline()), ink)
