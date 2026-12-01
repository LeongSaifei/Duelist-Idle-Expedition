extends RichTextLabel
## Stock rows, costs and descriptions share the paragraph compositor.
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const ResourceTooltip = preload("res://scripts/views/shared/widgets/resource_tooltip.gd")
static var NAMES: Dictionary = Glossary.RESOURCES
static var _resource_names := RegEx.create_from_string(Glossary.resource_regex_pattern())

@export var role: StringName = &"caption"
@export var show_resource_names := false
@export var icon_surface: StringName = &"light"
var source_text := ""
var _copy := ""
var _parts: Array[Array] = []
var _font_size_px := 0
var _rendered_size := 0

var max_lines_visible := 0:
	set(value):
		max_lines_visible = value
		fit_content = value <= 0
		if is_inside_tree():
			_measure.call_deferred()


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	selection_enabled = false
	context_menu_enabled = false
	hint_underlined = false
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _ready() -> void:
	var initial := text
	apply_role(role)
	resized.connect(_measure)
	theme_changed.connect(_sync_font)
	if source_text.is_empty() and not initial.is_empty():
		set_value(initial)


func apply_role(value: StringName) -> void:
	role = value
	UI.Typography.apply(self, value, _font_size_px)
	_sync_line_separation()
	if not has_theme_color_override("default_color"):
		add_theme_color_override("default_color", get_theme_color("font_color", "Label"))
	_sync_font()


func _sync_line_separation() -> void:
	var spec: Dictionary = UI.Typography.ROLES.get(role, {})
	var target: int = 0 if autowrap_mode == TextServer.AUTOWRAP_OFF else int(spec.get("line_spacing", 0))
	if get_theme_constant("line_separation") != target:
		add_theme_constant_override("line_separation", target)


func _sync_font() -> void:
	if _rendered_size != get_theme_font_size("normal_font_size") and not source_text.is_empty():
		_render()


func set_icon_surface(surface: StringName) -> void:
	var normalized := surface if surface != &"" else &"light"
	if icon_surface != normalized:
		icon_surface = normalized
		_render()


static func description_label(value: String, color: Color, font_size := 11) -> RichTextLabel:
	var label := new()
	label._font_size_px = font_size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("default_color", color)
	label.apply_role(label.role)
	label.set_description(value)
	return label


func set_value(value: String) -> void:
	if value.contains("[[icon:"):
		set_description(value)
		return
	source_text = value
	_copy = _mark_resource_names(Glossary.resolve_copy(value), show_resource_names)
	_parts.clear()
	ResourceTooltip.set_shortages(self, {})
	_render()


func set_description(value: String) -> void:
	source_text = value
	_copy = Glossary.resolve_copy(value, true)
	_parts.clear()
	ResourceTooltip.set_shortages(self, {})
	_render()


func _render() -> void:
	_sync_line_separation()
	clear()
	_rendered_size = get_theme_font_size("normal_font_size")
	if _parts.is_empty():
		UI.Typography.add_copy_runs(self, _copy, icon_surface)
	else:
		for index in _parts.size():
			var part := _parts[index]
			var ink: Color = part[1]
			if ink.a > 0.0:
				push_color(ink)
			var joins_next: bool = index + 1 < _parts.size() and part[0].begins_with("[[icon:")
			UI.Typography.add_copy_runs(self, part[0], icon_surface, joins_next)
			if ink.a > 0.0:
				pop()
	if is_inside_tree():
		_measure.call_deferred()


func _make_custom_tooltip(for_text: String) -> Control:
	return ResourceTooltip.for_owner(self, for_text)


func set_amounts(amounts: Dictionary, prefix: String = "", positive: bool = false) -> void:
	var parts := PackedStringArray()
	for key in amounts:
		if not NAMES.has(str(key)):
			push_error("Unknown resource: " + str(key))
			continue
		parts.append("%s %s%s" % [NAMES[key], "+" if positive else "", str(amounts[key])])
	set_value(prefix + CopyFormat.join_meta(parts))


func set_costs(costs: Dictionary, stock: Dictionary, shortage_color := Color.TRANSPARENT, amount_first := false) -> void:
	var hover_shortage := shortage_color.a > 0.0
	var plain := PackedStringArray()
	var parts: Array[Array] = []
	var shortages := {}
	for key in costs:
		if not NAMES.has(str(key)):
			continue
		var need := int(costs[key])
		var have := int(stock.get(key, 0))
		if need <= 0:
			continue
		var amount := CopyFormat.amount_exact(need)
		var caption := "%s %s" % [NAMES[key], amount]
		var ink := Color.TRANSPARENT
		if need > have:
			if hover_shortage:
				shortages[key] = need - have
				ink = shortage_color
			else:
				caption += GameText.interface("resource_text.set_costs") % CopyFormat.amount_exact(need - have)
		if not parts.is_empty():
			parts.append([CopyFormat.META_SPACE, Color.TRANSPARENT])
		plain.append(caption)
		if hover_shortage:
			var name_suffix: String = " " + NAMES[key] if show_resource_names else ""
			if amount_first:
				parts.append([amount, ink])
				parts.append([" " + CopyFormat.resource_icon(key) + name_suffix, Color.TRANSPARENT])
			else:
				parts.append([CopyFormat.resource_icon(key) + name_suffix + " ", Color.TRANSPARENT])
				parts.append([amount, ink])
	var caption := CopyFormat.join_meta(plain) if not plain.is_empty() else GameText.interface("resource_text.set_costs.string")
	if hover_shortage and not parts.is_empty():
		if _parts != parts:
			source_text = caption
			_parts = parts
			_render()
	elif source_text != caption or not _parts.is_empty():
		set_value(caption)
	ResourceTooltip.set_shortages(self, shortages)


func _measure() -> void:
	if max_lines_visible <= 0:
		return
	var last_line := mini(max_lines_visible, get_line_count()) - 1
	var required := 0.0
	if last_line >= 0:
		required = get_line_offset(last_line) + get_line_height(last_line)
	if not is_equal_approx(custom_minimum_size.y, ceilf(required)):
		custom_minimum_size.y = ceilf(required)


static func _mark_resource_names(value: String, show_names: bool) -> String:
	var body := value
	var matches := _resource_names.search_all(value)
	for index in range(matches.size() - 1, -1, -1):
		var term := matches[index]
		var name_text := term.get_string()
		var id: String = NAMES.find_key(name_text)
		var name_suffix := " " + name_text if show_names else ""
		body = body.substr(0, term.get_start()) + CopyFormat.resource_icon(id) + name_suffix + body.substr(term.get_end())
	return body


## Compact stock overview.
static func compact_amount(value: int) -> String:
	return CopyFormat.amount_compact(value)


static var _cost_name_pattern := _make_cost_name_pattern()


static func _make_cost_name_pattern() -> RegEx:
	var names := PackedStringArray()
	for id in Glossary.RESOURCE_ORDER:
		names.append("\\Q" + Glossary.resource_name(id).replace("\\E", "\\E\\\\E\\Q") + "\\E")
	var options := "(?:" + "|".join(names) + ")"
	return RegEx.create_from_string("(?<=\\d\\s)" + options + "|" + options + "(?=\\s*[+−]?\\d)")


## For existing prices and shortages already formatted with resource names.
static func mark_amounts(plain: String) -> String:
	var body := plain
	var matches := _cost_name_pattern.search_all(plain)
	for index in range(matches.size() - 1, -1, -1):
		var term := matches[index]
		var id: String = Glossary.RESOURCES.find_key(term.get_string())
		body = body.substr(0, term.get_start()) + "[[icon:%s]]" % id + body.substr(term.get_end())
	return body
